#if !APP_STORE
import Foundation
import OSLog
import WideAwakeCore

/// While a session runs, writes a tiny hidden file to every external and network drive once a minute,
/// so drives don't spin down or get dropped for being idle. Removes the files when the session ends.
@MainActor
final class DriveKeeper {
    static let interval: Duration = .seconds(60)
    nonisolated static let fileName = ".wideawake-keepalive"

    private let log = Logger(subsystem: AppIDs.appBundleID, category: "drives")
    private var task: Task<Void, Never>?
    private var written: Set<URL> = []

    func update(active: Bool) {
        if active, task == nil {
            task = Task { [weak self] in
                while !Task.isCancelled {
                    let result = await Task.detached { Self.touchAll() }.value
                    guard let self, !Task.isCancelled else { return }
                    self.written.formUnion(result.written)
                    for failure in result.failures { self.log.notice("Couldn't keep a drive awake: \(failure, privacy: .public)") }
                    try? await Task.sleep(for: Self.interval)
                }
            }
        } else if !active, let task {
            task.cancel()
            self.task = nil
            Self.remove(written)
            written = []
        }
    }

    nonisolated static func drives() -> [URL] {
        let keys: [URLResourceKey] = [.volumeIsInternalKey, .volumeIsLocalKey, .volumeIsReadOnlyKey, .volumeIsRootFileSystemKey]
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        return volumes.filter { volume in
            guard let values = try? volume.resourceValues(forKeys: Set(keys)) else { return false }
            if values.volumeIsRootFileSystem == true || values.volumeIsReadOnly == true { return false }
            return values.volumeIsInternal != true || values.volumeIsLocal == false
        }
    }

    nonisolated private static func touchAll() -> (written: [URL], failures: [String]) {
        var written: [URL] = []
        var failures: [String] = []
        let stamp = Data(Date().ISO8601Format().utf8)
        for drive in drives() {
            let file = drive.appendingPathComponent(fileName)
            if let problem = write(stamp, to: file) {
                failures.append("\(drive.lastPathComponent): \(problem)")
            } else {
                written.append(file)
            }
        }
        return (written, failures)
    }

    /// A drive can hold anything at this path, including a link to one of the user's files,
    /// so this never follows a symlink and only writes to a plain file with no other names.
    nonisolated private static func write(_ data: Data, to file: URL) -> String? {
        let fd = open(file.path, O_WRONLY | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0o644)
        guard fd >= 0 else { return String(cString: strerror(errno)) }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_nlink == 1 else {
            return "\(fileName) exists and isn't a plain file, so it was left alone"
        }
        guard ftruncate(fd, 0) == 0 else { return String(cString: strerror(errno)) }
        let wrote = data.withUnsafeBytes { Darwin.write(fd, $0.baseAddress, $0.count) }
        guard wrote == data.count, fsync(fd) == 0 else { return String(cString: strerror(errno)) }
        return nil
    }

    nonisolated private static func remove(_ files: Set<URL>) {
        for file in files where FileManager.default.fileExists(atPath: file.path) {
            do { try FileManager.default.removeItem(at: file) } catch {
                Logger(subsystem: AppIDs.appBundleID, category: "drives").notice("Couldn't remove \(file.path, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}
#endif
