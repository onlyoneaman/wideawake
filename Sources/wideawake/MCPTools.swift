import Foundation
import WideAwakeCore

/// The tools `wideawake mcp` offers. Each one goes through the running app, like the CLI.
enum MCPTools {
    static let names: Set<String> = ["keep_awake", "extend_awake", "let_sleep", "awake_status", "why_awake"]

    static var definitions: [[String: Any]] { [
        [
            "name": "keep_awake",
            "title": "Keep the Mac awake",
            "description": "Keeps the Mac from sleeping for a duration or until a clock time. Give exactly one of duration or until. Returns the session id.",
            "inputSchema": [
                "type": "object",
                "properties": [
                    "duration": ["type": "string", "description": "How long, like 45m, 2h or 1h30m."],
                    "until": ["type": "string", "description": "Clock time to stop at, like 18:30 or 6:30pm."],
                    "display": ["type": "boolean", "description": "Keep the screen on too. Default false."],
                    "lid": ["type": "boolean", "description": "Stay awake with the lid closed. Only if the user asked. Default false."],
                    "label": ["type": "string", "description": "Shown in the menu bar, like the task name."],
                    "then": ["type": "string", "enum": EndAction.allCases.map(\.rawValue),
                             "description": "What the Mac does when the time runs out, if nothing else keeps it awake. Only if the user asked. Not run when let_sleep ends the session."],
                ],
                "additionalProperties": false,
            ],
        ],
        [
            "name": "extend_awake",
            "title": "Add time",
            "description": "Adds time to the main timed session.",
            "inputSchema": [
                "type": "object",
                "properties": ["duration": ["type": "string", "description": "How much to add, like 30m."]],
                "required": ["duration"],
                "additionalProperties": false,
            ],
        ],
        [
            "name": "let_sleep",
            "title": "Let the Mac sleep",
            "description": "Ends a session by id. Without an id, ends every session started by an AI agent and leaves the user's own sessions running.",
            "inputSchema": [
                "type": "object",
                "properties": ["id": ["type": "string", "description": "Session id from keep_awake or awake_status."]],
                "additionalProperties": false,
            ],
        ],
        [
            "name": "awake_status",
            "title": "Awake status",
            "description": "Lists running sessions with time left, lid-closed mode, battery and heat.",
            "inputSchema": ["type": "object", "properties": [String: Any](), "additionalProperties": false],
            "annotations": ["readOnlyHint": true],
        ],
        [
            "name": "why_awake",
            "title": "What's keeping the Mac awake",
            "description": "Lists every app and process holding the Mac or its screen awake.",
            "inputSchema": ["type": "object", "properties": [String: Any](), "additionalProperties": false],
            "annotations": ["readOnlyHint": true],
        ],
    ] }

    static func call(_ name: String, _ arguments: [String: Any]) throws -> String {
        switch name {
        case "keep_awake":
            let duration = arguments["duration"] as? String
            let until = arguments["until"] as? String
            guard (duration == nil) != (until == nil) else { throw CLIError(description: "Give exactly one of duration or until.") }
            var then: EndAction?
            if let value = arguments["then"] as? String {
                guard let action = EndAction(rawValue: value) else { throw CLIError(description: "then must be sleep, lock or shutdown.") }
                then = action
            }
            let options = SessionOptions(keepDisplayOn: arguments["display"] as? Bool ?? false, lidClosed: arguments["lid"] as? Bool ?? false, then: then)
            let request = try On.request(duration: duration, until: until, options: options, label: arguments["label"] as? String, source: .agent)
            guard let text = Output.sessionText(try AppBridge.sendChecked(.start(request)), prefix: "Awake. ") else { throw CLIError(description: "The app didn't start a session.") }
            return text
        case "extend_awake":
            let text = arguments["duration"] as? String ?? ""
            let seconds: TimeInterval
            do { seconds = try DurationParser.parse(text) } catch let error as DurationParseError { throw CLIError(description: error.description) }
            guard let text = Output.sessionText(try AppBridge.sendChecked(.extend(seconds: seconds))) else {
                throw CLIError(description: "No main timed session is running. Start one with keep_awake.")
            }
            return text
        case "let_sleep":
            let sessions = try AppBridge.sendChecked(.status).status?.sessions ?? []
            let targets: [Session]
            if let id = arguments["id"] as? String, !id.isEmpty {
                targets = sessions.filter { $0.id.uuidString.lowercased().hasPrefix(id.lowercased()) }
                guard targets.count == 1 else {
                    throw CLIError(description: targets.isEmpty ? "No session starts with \"\(id)\"." : "\"\(id)\" matches more than one session.")
                }
            } else {
                targets = sessions.filter { $0.request.source == .agent }
            }
            for session in targets { _ = try AppBridge.sendChecked(.stop(id: session.id)) }
            let left = sessions.count - targets.count
            return "Ended \(targets.count) session\(targets.count == 1 ? "" : "s")." + (left > 0 ? " \(left) other\(left == 1 ? " is" : "s are") still running." : " The Mac can sleep again.")
        case "awake_status":
            guard let status = try AppBridge.sendChecked(.status).status else { throw CLIError(description: "No status in reply.") }
            return Output.statusText(status)
        case "why_awake":
            return Output.whyText(SleepDiagnostics.report(excludingPID: getpid()))
        default:
            throw CLIError(description: "Unknown tool: \(name)")
        }
    }
}
