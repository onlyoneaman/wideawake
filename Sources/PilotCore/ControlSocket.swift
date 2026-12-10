import Darwin
import Foundation

public enum ControlSocketError: Error, CustomStringConvertible, Equatable {
    case appNotRunning
    case pathTooLong(String)
    case system(String, Int32)
    case badReply
    case refused(String)

    public var description: String {
        switch self {
        case .appNotRunning: "Pilot Light is not running."
        case .pathTooLong(let path): "Socket path is too long for macOS: \(path)"
        case .system(let call, let code): "\(call) failed: \(String(cString: strerror(code)))"
        case .badReply: "Pilot Light sent a reply this CLI can't read. Update both to the same version."
        case .refused(let message): message
        }
    }
}

enum UnixSocket {
    static let maxMessageBytes = 1 << 20

    static func address(_ path: String) throws -> sockaddr_un {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        let capacity = MemoryLayout.size(ofValue: address.sun_path)
        guard bytes.count < capacity else { throw ControlSocketError.pathTooLong(path) }
        withUnsafeMutableBytes(of: &address.sun_path) { raw in
            raw.copyBytes(from: bytes)
            raw[bytes.count] = 0
        }
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        return address
    }

    static func setTimeout(_ fd: Int32, seconds: Int) {
        var timeout = timeval(tv_sec: seconds, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
        var noSigPipe: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe, socklen_t(MemoryLayout<Int32>.size))
    }

    /// Reads one newline-terminated message.
    static func readLine(_ fd: Int32) throws -> Data {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 16 * 1024)
        while data.count < maxMessageBytes {
            let count = read(fd, &buffer, buffer.count)
            if count < 0 {
                if errno == EINTR { continue }
                throw ControlSocketError.system("read", errno)
            }
            if count == 0 { break }
            if let newline = buffer[0..<count].firstIndex(of: UInt8(ascii: "\n")) {
                data.append(contentsOf: buffer[0..<newline])
                return data
            }
            data.append(contentsOf: buffer[0..<count])
        }
        return data
    }

    static func writeAll(_ fd: Int32, _ data: Data) throws {
        var payload = data
        payload.append(UInt8(ascii: "\n"))
        try payload.withUnsafeBytes { raw in
            var offset = 0
            while offset < raw.count {
                let written = write(fd, raw.baseAddress! + offset, raw.count - offset)
                if written < 0 {
                    if errno == EINTR { continue }
                    throw ControlSocketError.system("write", errno)
                }
                offset += written
            }
        }
    }
}

/// Accepts one JSON request per connection from processes owned by the same user.
public final class ControlServer: @unchecked Sendable {
    public typealias Handler = @Sendable (ControlRequest) async -> ControlResponse
    public typealias HoldEnded = @Sendable (UUID) -> Void

    private let path: String
    private let handler: Handler
    private let holdEnded: HoldEnded
    private var holds: [Int32: DispatchSourceRead] = [:]
    private let queue = DispatchQueue(label: "pilotlight.control")
    private var listenFD: Int32 = -1
    private var source: DispatchSourceRead?

    public init(path: String = PilotLightIDs.controlSocketPath, handler: @escaping Handler, holdEnded: @escaping HoldEnded = { _ in }) {
        self.path = path
        self.handler = handler
        self.holdEnded = holdEnded
    }

    deinit { stop() }

    public func start() throws {
        let directory = (path as NSString).deletingLastPathComponent
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        chmod(directory, 0o700)
        unlink(path)

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw ControlSocketError.system("socket", errno) }
        var address = try UnixSocket.address(path)
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard bound == 0 else {
            let code = errno
            close(fd)
            throw ControlSocketError.system("bind", code)
        }
        chmod(path, 0o600)
        guard listen(fd, 16) == 0 else {
            let code = errno
            close(fd)
            throw ControlSocketError.system("listen", code)
        }
        _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK)
        listenFD = fd

        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        source.setEventHandler { [weak self] in self?.acceptPending() }
        source.setCancelHandler { close(fd) }
        source.resume()
        self.source = source
    }

    public func stop() {
        queue.sync {
            for hold in holds.values { hold.cancel() }
            holds.removeAll()
        }
        source?.cancel()
        source = nil
        if listenFD >= 0 { unlink(path) }
        listenFD = -1
    }

    private func acceptPending() {
        while true {
            let client = accept(listenFD, nil, nil)
            guard client >= 0 else { return }
            var uid: uid_t = 0
            var gid: gid_t = 0
            guard getpeereid(client, &uid, &gid) == 0, uid == getuid() else {
                close(client)
                continue
            }
            // BSD sockets inherit O_NONBLOCK from the listener; this connection is served with blocking reads.
            _ = fcntl(client, F_SETFL, fcntl(client, F_GETFL) & ~O_NONBLOCK)
            UnixSocket.setTimeout(client, seconds: 5)
            let handler = handler
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                self?.serve(client, handler: handler)
            }
        }
    }

    private func serve(_ client: Int32, handler: @escaping Handler) {
        let response: ControlResponse
        var isHold = false
        do {
            let data = try UnixSocket.readLine(client)
            let request = try ControlCoding.decoder.decode(ControlRequest.self, from: data)
            if case .hold = request { isHold = true }
            let box = ResponseBox()
            let done = DispatchSemaphore(value: 0)
            Task {
                box.value = await handler(request)
                done.signal()
            }
            done.wait()
            response = box.value ?? .failure("No reply")
        } catch {
            response = .failure("Bad request: \(error)")
        }
        let sent = (try? UnixSocket.writeAll(client, ControlCoding.encoder.encode(response))) != nil
        if isHold, sent, response.error == nil, let id = response.session?.id {
            queue.async { self.watchHold(client, sessionID: id) }
        } else {
            close(client)
            if isHold, let id = response.session?.id { holdEnded(id) }
        }
    }

    /// A hold ends when the client closes its end: the command finished, was killed, or crashed.
    private func watchHold(_ client: Int32, sessionID: UUID) {
        _ = fcntl(client, F_SETFL, fcntl(client, F_GETFL) | O_NONBLOCK)
        let source = DispatchSource.makeReadSource(fileDescriptor: client, queue: queue)
        let holdEnded = holdEnded
        source.setEventHandler { [weak self, weak source] in
            var byte: UInt8 = 0
            let count = read(client, &byte, 1)
            if count > 0 || (count < 0 && (errno == EAGAIN || errno == EINTR)) { return }
            source?.cancel()
            self?.holds[client] = nil
            holdEnded(sessionID)
        }
        source.setCancelHandler { close(client) }
        holds[client] = source
        source.resume()
    }
}

private final class ResponseBox: @unchecked Sendable {
    var value: ControlResponse?
}

public enum ControlClient {
    public static func send(_ request: ControlRequest, path: String = PilotLightIDs.controlSocketPath, timeoutSeconds: Int = 5) throws -> ControlResponse {
        let fd = try connect(path: path, timeoutSeconds: timeoutSeconds)
        defer { close(fd) }
        try UnixSocket.writeAll(fd, ControlCoding.encoder.encode(request))
        let reply = try UnixSocket.readLine(fd)
        guard let response = try? ControlCoding.decoder.decode(ControlResponse.self, from: reply) else {
            throw ControlSocketError.badReply
        }
        return response
    }

    static func connect(path: String, timeoutSeconds: Int) throws -> Int32 {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw ControlSocketError.system("socket", errno) }
        UnixSocket.setTimeout(fd, seconds: timeoutSeconds)
        do {
            var address = try UnixSocket.address(path)
            let connected = withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
            }
            guard connected == 0 else {
                if errno == ENOENT || errno == ECONNREFUSED { throw ControlSocketError.appNotRunning }
                throw ControlSocketError.system("connect", errno)
            }
            return fd
        } catch {
            close(fd)
            throw error
        }
    }
}

/// A session kept alive by an open connection. Releasing it, or this process exiting, ends the session.
public final class HeldSession: @unchecked Sendable {
    public let session: Session
    private let fd: Int32
    private let lock = NSLock()
    private var source: DispatchSourceRead?
    private var released = false

    init(session: Session, fd: Int32) {
        self.session = session
        self.fd = fd
    }

    deinit { release() }

    /// Calls `handler` once if the app closes the connection first, for example because it quit.
    public func onDrop(queue: DispatchQueue = .global(), _ handler: @escaping @Sendable () -> Void) {
        lock.lock()
        defer { lock.unlock() }
        guard !released, source == nil else { return }
        _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK)
        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        let fd = fd
        source.setEventHandler { [weak self, weak source] in
            var byte: UInt8 = 0
            let count = read(fd, &byte, 1)
            if count > 0 || (count < 0 && (errno == EAGAIN || errno == EINTR)) { return }
            source?.cancel()
            guard let self, !self.lock.withLock({ self.released }) else { return }
            handler()
        }
        source.setCancelHandler { close(fd) }
        self.source = source
        source.resume()
    }

    public func release() {
        lock.lock()
        guard !released else {
            lock.unlock()
            return
        }
        released = true
        let source = source
        lock.unlock()
        if let source {
            source.cancel()
        } else {
            close(fd)
        }
    }
}

extension ControlClient {
    public static func hold(_ request: SessionRequest, path: String = PilotLightIDs.controlSocketPath) throws -> HeldSession {
        let fd = try connect(path: path, timeoutSeconds: 5)
        do {
            try UnixSocket.writeAll(fd, ControlCoding.encoder.encode(ControlRequest.hold(request)))
            let reply = try UnixSocket.readLine(fd)
            guard let response = try? ControlCoding.decoder.decode(ControlResponse.self, from: reply) else { throw ControlSocketError.badReply }
            if let error = response.error { throw ControlSocketError.refused(error) }
            guard let session = response.session else { throw ControlSocketError.badReply }
            return HeldSession(session: session, fd: fd)
        } catch {
            close(fd)
            throw error
        }
    }
}
