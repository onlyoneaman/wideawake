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
            do {
                if !FileManager.default.fileExists(atPath: file.path) {
                    guard FileManager.default.createFile(atPath: file.path, contents: nil) else {
                        failures.append("\(drive.lastPathComponent): can't create \(fileName)")
                        continue
                    }
                }
                let handle = try FileHandle(forWritingTo: file)
                defer { try? handle.close() }
                try handle.truncate(atOffset: 0)
                try handle.write(contentsOf: stamp)
                try handle.synchronize()
                written.append(file)
            } catch {
                failures.append("\(drive.lastPathComponent): \(error.localizedDescription)")
            }
        }
        return (written, failures)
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
