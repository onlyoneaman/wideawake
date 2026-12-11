import Darwin

/// Apps known to switch sleep back on behind another app's back, which puts a Mac in lid-closed mode to sleep.
public enum SleepConflicts {
    /// AlDente 1.40 re-enables sleep after power changes without checking who disabled it:
    /// https://github.com/AppHouseKitchen/AlDente-Battery_Care_and_Monitoring/issues/1867
    static let knownApps = ["AlDente"]

    /// Names of the known apps that are running now.
    public static func running() -> [String] {
        let count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }
        var pids = [pid_t](repeating: 0, count: Int(count) + 32)
        let filled = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        guard filled > 0 else { return [] }
        var found: Set<String> = []
        var buffer = [UInt8](repeating: 0, count: Int(MAXPATHLEN) * 4)
        for pid in pids.prefix(Int(filled)) where pid > 0 {
            let length = Int(proc_pidpath(pid, &buffer, UInt32(buffer.count)))
            guard length > 0 else { continue }
            let path = String(decoding: buffer.prefix(length), as: UTF8.self)
            for app in knownApps where path.contains("/\(app).app/Contents/MacOS/") { found.insert(app) }
        }
        return knownApps.filter(found.contains)
    }

    public static func warning(for app: String) -> String {
        String(localized: "\(app) can switch sleep back on, which puts the Mac to sleep with the lid closed. If that happens, update \(app) or quit it while the lid is closed.")
    }
}
