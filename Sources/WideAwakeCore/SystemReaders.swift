import CoreGraphics
import Darwin
import Foundation
import IOKit.ps

public enum PowerSourceReader {
    public static func snapshot() -> PowerSnapshot {
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return PowerSnapshot(hasBattery: false, batteryPercent: nil, onExternalPower: true, isCharging: false, lowPowerMode: lowPower) }

        let providing = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String?
        let onAC = providing.map { $0 == kIOPMACPowerKey } ?? true

        for source in list {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
            else { continue }
            let current = description[kIOPSCurrentCapacityKey] as? Int
            let max = description[kIOPSMaxCapacityKey] as? Int
            var percent: Int?
            if let current, let max, max > 0 { percent = Int((Double(current) / Double(max) * 100).rounded()) }
            let charging = description[kIOPSIsChargingKey] as? Bool ?? false
            return PowerSnapshot(hasBattery: true, batteryPercent: percent, onExternalPower: onAC, isCharging: charging, lowPowerMode: lowPower)
        }
        return PowerSnapshot(hasBattery: false, batteryPercent: nil, onExternalPower: true, isCharging: false, lowPowerMode: lowPower)
    }
}

/// A process pinned by pid and start time, so a recycled pid is never mistaken for it.
public struct ProcessIdentity: Codable, Hashable, Sendable {
    public var pid: Int32
    public var startTime: TimeInterval
    public var name: String

    public init(pid: Int32, startTime: TimeInterval, name: String) {
        self.pid = pid
        self.startTime = startTime
        self.name = name
    }
}

public enum ProcessInspector {
    public static func identity(of pid: Int32) -> ProcessIdentity? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.stride)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        let start = TimeInterval(info.pbi_start_tvsec) + TimeInterval(info.pbi_start_tvusec) / 1_000_000
        let name = withUnsafeBytes(of: info.pbi_name) { raw -> String in
            let bytes = raw.prefix { $0 != 0 }
            return String(decoding: bytes, as: UTF8.self)
        }
        let fallback = withUnsafeBytes(of: info.pbi_comm) { raw -> String in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
        return ProcessIdentity(pid: pid, startTime: start, name: name.isEmpty ? fallback : name)
    }

    /// Works for processes owned by other users too, where `identity(of:)` is refused.
    public static func name(of pid: Int32) -> String? {
        if let identity = identity(of: pid), !identity.name.isEmpty { return identity.name }
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0, size > 0 else { return nil }
        let name = withUnsafeBytes(of: info.kp_proc.p_comm) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
        return name.isEmpty ? nil : name
    }

    /// A name a person would recognise: the app for anything inside an .app bundle, otherwise the
    /// executable, skipping path parts like version numbers ("…/claude/versions/2.1.3" is "claude").
    public static func displayName(of pid: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return name(of: pid) }
        let path = String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
        return displayName(forExecutableAt: path) ?? name(of: pid)
    }

    static func displayName(forExecutableAt path: String) -> String? {
        let parts = path.split(separator: "/").map(String.init)
        if let app = parts.first(where: { $0.hasSuffix(".app") }) { return String(app.dropLast(4)) }
        let noise: Set<String> = ["bin", "sbin", "versions", "libexec", "current", "Contents", "MacOS"]
        return parts.reversed().first { part in
            !noise.contains(part) && !part.allSatisfy { $0.isNumber || $0 == "." }
        }
    }

    public static func parentPID(of pid: Int32) -> Int32? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0, size > 0 else { return nil }
        return info.kp_eproc.e_ppid
    }

    public static func isAlive(_ process: ProcessIdentity) -> Bool {
        guard let current = identity(of: process.pid) else { return false }
        return abs(current.startTime - process.startTime) < 0.001
    }
}

public enum FileActivityReader {
    /// Size and newest modification time of a file, or of everything inside a folder (capped).
    public static func snapshot(atPath path: String, entryLimit: Int = 20_000) -> FileSnapshot? {
        let url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .totalFileAllocatedSizeKey, .fileSizeKey, .contentModificationDateKey]
        guard let values = try? url.resourceValues(forKeys: keys) else { return nil }
        guard values.isDirectory == true else {
            return FileSnapshot(size: UInt64(values.fileSize ?? 0), modified: values.contentModificationDate ?? .distantPast)
        }
        var size: UInt64 = 0
        var newest = values.contentModificationDate ?? .distantPast
        let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys))
        var seen = 0
        while let item = enumerator?.nextObject() as? URL, seen < entryLimit {
            seen += 1
            guard let itemValues = try? item.resourceValues(forKeys: keys) else { continue }
            size += UInt64(itemValues.totalFileAllocatedSize ?? itemValues.fileSize ?? 0)
            if let modified = itemValues.contentModificationDate, modified > newest { newest = modified }
        }
        return FileSnapshot(size: size, modified: newest)
    }
}

public enum DisplayReader {
    public static func externalDisplayCount() -> Int {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else { return 0 }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &displays, &count) == .success else { return 0 }
        // An external display mirroring the built-in one still counts: it's a screen in use.
        return displays.prefix(Int(count)).filter { CGDisplayIsBuiltin($0) == 0 }.count
    }
}

public enum VolumeReader {
    public static func mountedVolumeNames() -> Set<String> {
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: [.volumeNameKey], options: [.skipHiddenVolumes]) ?? []
        return Set(urls.compactMap { try? $0.resourceValues(forKeys: [.volumeNameKey]).volumeName })
    }
}

/// The live system, read through the readers above. Apps are checked through a closure
/// so the core does not depend on AppKit.
public struct LiveSystemProbe: SystemProbe {
    public var runningBundleIDs: () -> Set<String>

    public init(runningBundleIDs: @escaping () -> Set<String>) {
        self.runningBundleIDs = runningBundleIDs
    }

    public func isAppRunning(bundleID: String) -> Bool { runningBundleIDs().contains(bundleID) }
    public func fileSnapshot(atPath path: String) -> FileSnapshot? { FileActivityReader.snapshot(atPath: path) }
}
