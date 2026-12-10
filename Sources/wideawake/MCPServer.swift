import ArgumentParser
import Foundation
import WideAwakeCore

struct MCP: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "mcp",
        abstract: "Run an MCP server on stdin and stdout, so AI agents can keep the Mac awake.",
        discussion: """
        Add it to Claude Code:  claude mcp add wideawake -- wideawake mcp
        Other clients: run the command `wideawake mcp` with no arguments.
        """
    )

    func run() throws {
        let server = MCPServer()
        while let line = readLine(strippingNewline: true) {
            guard !line.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
            if let reply = server.handle(line: line) {
                FileHandle.standardOutput.write(reply + Data("\n".utf8))
            }
        }
    }
}

/// A minimal stdio MCP server. It speaks both the stateless 2026-07-28 protocol (`server/discover`,
/// version in each request's `_meta`) and the earlier `initialize` handshake.
struct MCPServer {
    static let supportedVersions = ["2026-07-28", "2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
    static let instructions = """
    Keeps this Mac awake while you work. Start a timed session before a long task, extend it if the task runs over, \
    and end it when you finish. Sessions you start are labeled as coming from an AI agent in the user's menu bar. \
    Use lid only if the user asked to keep working with the lid closed.
    """

    func handle(line: String) -> Data? {
        guard let message = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else {
            return Self.encode(["jsonrpc": "2.0", "id": NSNull(), "error": ["code": -32700, "message": "Parse error"]])
        }
        guard let id = message["id"], let method = message["method"] as? String else { return nil }
        let params = message["params"] as? [String: Any] ?? [:]
        let result: [String: Any]
        do {
            result = try respond(method: method, params: params)
        } catch let error as RPCError {
            return Self.encode(["jsonrpc": "2.0", "id": id, "error": ["code": error.code, "message": error.message]])
        } catch {
            return Self.encode(["jsonrpc": "2.0", "id": id, "error": ["code": -32603, "message": "\(error)"]])
        }
        return Self.encode(["jsonrpc": "2.0", "id": id, "result": result.merging(["resultType": "complete"]) { a, _ in a }])
    }

    struct RPCError: Error {
        var code: Int
        var message: String
    }

    private var serverInfo: [String: Any] {
        ["name": "wideawake", "version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"]
    }

    private func respond(method: String, params: [String: Any]) throws -> [String: Any] {
        switch method {
        case "initialize":
            let asked = params["protocolVersion"] as? String ?? ""
            return [
                "protocolVersion": Self.supportedVersions.contains(asked) ? asked : "2025-11-25",
                "capabilities": ["tools": [String: Any]()],
                "serverInfo": serverInfo,
                "instructions": Self.instructions,
            ]
        case "server/discover":
            return [
                "supportedVersions": Self.supportedVersions,
                "capabilities": ["tools": [String: Any]()],
                "instructions": Self.instructions,
                "ttlMs": 3_600_000,
                "_meta": ["io.modelcontextprotocol/serverInfo": serverInfo],
            ]
        case "ping":
            return [:]
        case "tools/list":
            return ["tools": MCPTools.definitions, "ttlMs": 3_600_000]
        case "tools/call":
            guard let name = params["name"] as? String else { throw RPCError(code: -32602, message: "Missing tool name") }
            let arguments = params["arguments"] as? [String: Any] ?? [:]
            guard MCPTools.names.contains(name) else { throw RPCError(code: -32602, message: "Unknown tool: \(name)") }
            do {
                return ["content": [["type": "text", "text": try MCPTools.call(name, arguments)]], "isError": false]
            } catch {
                let message = (error as? CLIError)?.description ?? (error as? ControlSocketError)?.description ?? "\(error)"
                return ["content": [["type": "text", "text": message]], "isError": true]
            }
        default:
            throw RPCError(code: -32601, message: "Method not found: \(method)")
        }
    }

    static func encode(_ object: [String: Any]) -> Data? {
        try? JSONSerialization.data(withJSONObject: object, options: [.withoutEscapingSlashes])
    }
}
