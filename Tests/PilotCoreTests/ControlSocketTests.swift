import Foundation
import Testing
@testable import PilotCore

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
