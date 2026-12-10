import Foundation
import IOKit.pwr_mgt

public struct SleepBlocker: Codable, Hashable, Sendable, Identifiable {
    public var pid: Int32
    public var process: String
    public var blocksSystem: Bool
    public var blocksDisplay: Bool
    public var reasons: [String]

    public var id: Int32 { pid }
}

public struct SleepReport: Codable, Sendable {
    public var blockers: [SleepBlocker]
    /// `pmset disablesleep` is on: the Mac will not sleep at all, even with the lid closed.
    public var sleepDisabled: Bool

    public var systemCanIdleSleep: Bool { !sleepDisabled && !blockers.contains { $0.blocksSystem } }
}

/// Answers "why won't my Mac sleep?" from the same data `pmset -g assertions` prints.
public enum SleepDiagnostics {
    static let systemTypes: Set<String> = ["PreventUserIdleSystemSleep", "PreventSystemSleep", "NoIdleSleepAssertion"]
    static let displayTypes: Set<String> = ["PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion"]

    public static func report(excludingPID: Int32? = nil) -> SleepReport {
        SleepReport(blockers: blockers(excludingPID: excludingPID), sleepDisabled: isSleepDisabled())
    }

    public static func blockers(excludingPID: Int32? = nil) -> [SleepBlocker] {
        var raw: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&raw) == kIOReturnSuccess,
              let byPID = raw?.takeRetainedValue() as? [NSNumber: [[String: Any]]]
        else { return [] }

        var result: [SleepBlocker] = []
        for (pidNumber, assertions) in byPID {
            let pid = pidNumber.int32Value
            if pid == excludingPID { continue }
            var system = false
            var display = false
            var reasons: [String] = []
            for assertion in assertions {
                guard let type = assertion[kIOPMAssertionTypeKey as String] as? String,
                      (assertion[kIOPMAssertionLevelKey as String] as? Int ?? 0) != 0
                else { continue }
                let isSystem = systemTypes.contains(type)
                let isDisplay = displayTypes.contains(type)
                guard isSystem || isDisplay else { continue }
                system = system || isSystem || isDisplay
                display = display || isDisplay
                if let name = assertion[kIOPMAssertionNameKey as String] as? String, !reasons.contains(name) {
                    reasons.append(name)
                }
            }
            guard system || display else { continue }
            let name = ProcessInspector.name(of: pid) ?? "Process"
            result.append(SleepBlocker(pid: pid, process: name, blocksSystem: system, blocksDisplay: display, reasons: reasons))
        }
        return result.sorted { ($0.process.lowercased(), $0.pid) < ($1.process.lowercased(), $1.pid) }
    }

    public static func isSleepDisabled() -> Bool {
        guard let output = try? run("/usr/bin/pmset", ["-g"]) else { return false }
        return parseSleepDisabled(pmsetOutput: output)
    }

    public static func parseSleepDisabled(pmsetOutput: String) -> Bool {
        for line in pmsetOutput.split(separator: "\n") {
            let fields = line.split(whereSeparator: \.isWhitespace)
            if fields.first == "SleepDisabled", let value = fields.dropFirst().first {
                return value == "1"
            }
        }
        return false
    }

    static func run(_ path: String, _ arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}
