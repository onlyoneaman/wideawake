import Darwin
import Foundation

public enum ControlSocketError: Error, CustomStringConvertible, Equatable {
    case appNotRunning
    case pathTooLong(String)
    case system(String, Int32)
    case badReply

    public var description: String {
        switch self {
        case .appNotRunning: "Pilot Light is not running."
        case .pathTooLong(let path): "Socket path is too long for macOS: \(path)"
        case .system(let call, let code): "\(call) failed: \(String(cString: strerror(code)))"
        case .badReply: "Pilot Light sent a reply this CLI can't read. Update both to the same version."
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

    private let path: String
    private let handler: Handler
    private let queue = DispatchQueue(label: "pilotlight.control")
    private var listenFD: Int32 = -1
    private var source: DispatchSourceRead?

    public init(path: String = PilotLightIDs.controlSocketPath, handler: @escaping Handler) {
        self.path = path
        self.handler = handler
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
            UnixSocket.setTimeout(client, seconds: 5)
            let handler = handler
            DispatchQueue.global(qos: .userInitiated).async {
                Self.serve(client, handler: handler)
            }
        }
    }

    private static func serve(_ client: Int32, handler: @escaping Handler) {
        let response: ControlResponse
        do {
            let data = try UnixSocket.readLine(client)
            let request = try ControlCoding.decoder.decode(ControlRequest.self, from: data)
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
        if let data = try? ControlCoding.encoder.encode(response) {
            try? UnixSocket.writeAll(client, data)
        }
        close(client)
    }
}

private final class ResponseBox: @unchecked Sendable {
    var value: ControlResponse?
}

public enum ControlClient {
    public static func send(_ request: ControlRequest, path: String = PilotLightIDs.controlSocketPath, timeoutSeconds: Int = 5) throws -> ControlResponse {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw ControlSocketError.system("socket", errno) }
        defer { close(fd) }
        UnixSocket.setTimeout(fd, seconds: timeoutSeconds)
        var address = try UnixSocket.address(path)
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard connected == 0 else {
            if errno == ENOENT || errno == ECONNREFUSED { throw ControlSocketError.appNotRunning }
            throw ControlSocketError.system("connect", errno)
        }
        try UnixSocket.writeAll(fd, ControlCoding.encoder.encode(request))
        let reply = try UnixSocket.readLine(fd)
        guard let response = try? ControlCoding.decoder.decode(ControlResponse.self, from: reply) else {
            throw ControlSocketError.badReply
        }
        return response
    }
}
