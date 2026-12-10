import Foundation
import Testing
@testable import WideAwakeCore

@Suite struct ControlSocketTests {
    func temporarySocketPath() -> String {
        let directory = URL(fileURLWithPath: "/tmp").appendingPathComponent("pl-\(UUID().uuidString.prefix(8))")
        return directory.appendingPathComponent("c.sock").path
    }

    @Test func requestReplyRoundTrip() throws {
        let path = temporarySocketPath()
        let server = ControlServer(path: path) { request in
            switch request {
            case .status:
                return ControlResponse(status: ControlStatus(sessions: [], policy: .off, lid: .idle, power: .desktop, thermal: .nominal, appVersion: "test"))
            case .start(let request):
                return ControlResponse(session: Session(request: request, startedAt: t0))
            default:
                return .failure("unsupported")
            }
        }
        try server.start()
        defer { server.stop() }

        let status = try ControlClient.send(.status, path: path)
        #expect(status.status?.appVersion == "test")

        let started = try ControlClient.send(.start(SessionRequest(end: .indefinite, source: .cli, label: "hi")), path: path)
        #expect(started.session?.request.label == "hi")

        #expect(try ControlClient.send(.stopAll, path: path).error == "unsupported")

        for _ in 0..<50 {
            #expect(try ControlClient.send(.status, path: path).status != nil)
        }

        let attributes = try FileManager.default.attributesOfItem(atPath: path)
        #expect((attributes[.posixPermissions] as? Int) == 0o600)
    }

    @Test func missingServerReportsNotRunning() {
        #expect(throws: ControlSocketError.appNotRunning) {
            try ControlClient.send(.status, path: temporarySocketPath())
        }
    }

    @Test func malformedRequestGetsError() throws {
        let path = temporarySocketPath()
        let server = ControlServer(path: path) { _ in ControlResponse() }
        try server.start()
        defer { server.stop() }

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        defer { close(fd) }
        var address = try UnixSocket.address(path)
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        #expect(connected == 0)
        try UnixSocket.writeAll(fd, Data("not json".utf8))
        let reply = try ControlCoding.decoder.decode(ControlResponse.self, from: UnixSocket.readLine(fd))
        #expect(reply.error?.hasPrefix("Bad request") == true)
    }
}

@Suite struct ProcessInspectorTests {
    @Test func identifiesSelfAndRejectsStaleStartTime() throws {
        let me = try #require(ProcessInspector.identity(of: getpid()))
        #expect(ProcessInspector.isAlive(me))
        var stale = me
        stale.startTime -= 10
        #expect(!ProcessInspector.isAlive(stale))
        #expect(ProcessInspector.identity(of: 999_999) == nil)
    }

    @Test func namesRootProcesses() {
        #expect(ProcessInspector.name(of: 1) == "launchd")
    }
}

@Suite struct HoldTests {
    final class Ended: @unchecked Sendable {
        private let lock = NSLock()
        private var ids: [UUID] = []
        func add(_ id: UUID) { lock.withLock { ids.append(id) } }
        var all: [UUID] { lock.withLock { ids } }
    }

    func waitUntil(_ condition: () -> Bool) {
        let deadline = Date().addingTimeInterval(2)
        while !condition(), Date() < deadline { Thread.sleep(forTimeInterval: 0.01) }
    }

    @Test func sessionEndsWhenClientReleasesOrServerStops() throws {
        let path = "/tmp/pl-\(UUID().uuidString.prefix(8))/c.sock"
        let ended = Ended()
        let server = ControlServer(path: path, handler: { request in
            guard case .hold(let request) = request else { return .failure("hold only") }
            return ControlResponse(session: Session(request: request, startedAt: t0))
        }, holdEnded: { ended.add($0) })
        try server.start()

        let first = try ControlClient.hold(SessionRequest(end: .client(name: "a"), source: .cli), path: path)
        let second = try ControlClient.hold(SessionRequest(end: .client(name: "b"), source: .cli), path: path)
        #expect(ended.all.isEmpty)

        first.release()
        waitUntil { ended.all.count == 1 }
        #expect(ended.all == [first.session.id])

        let dropped = DispatchSemaphore(value: 0)
        second.onDrop { dropped.signal() }
        server.stop()
        #expect(dropped.wait(timeout: .now() + 2) == .success)
        second.release()
    }

    @Test func refusedHoldThrows() throws {
        let path = "/tmp/pl-\(UUID().uuidString.prefix(8))/c.sock"
        let server = ControlServer(path: path) { _ in .failure("nope") }
        try server.start()
        defer { server.stop() }
        #expect(throws: ControlSocketError.refused("nope")) {
            try ControlClient.hold(SessionRequest(end: .client(name: "a"), source: .cli), path: path)
        }
    }
}

@Suite struct DisplayNameTests {
    @Test(arguments: [
        ("/Applications/Visual Studio Code.app/Contents/Frameworks/Code Helper.app/Contents/MacOS/Code Helper", "Visual Studio Code"),
        ("/Users/me/.local/share/claude/versions/2.1.340", "claude"),
        ("/bin/zsh", "zsh"),
        ("/opt/homebrew/Cellar/node/22.1.0/bin/node", "node"),
    ])
    func names(_ path: String, _ expected: String) {
        #expect(ProcessInspector.displayName(forExecutableAt: path) == expected)
    }
}
