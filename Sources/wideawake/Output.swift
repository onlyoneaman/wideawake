import Foundation
import WideAwakeCore

enum Output {
    static func printJSON<T: Encodable>(_ value: T) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        print(String(decoding: try encoder.encode(value), as: UTF8.self))
    }

    static func describe(_ session: Session, now: Date = Date()) -> String {
        var parts = [session.summary]
        if let remaining = session.remaining(at: now) { parts.append("\(RemainingFormatter.string(for: remaining)) left") }
        if session.options.keepDisplayOn { parts.append("screen on") }
        if session.options.lidClosed { parts.append("lid-closed mode") }
        if let then = session.options.then { parts.append("then \(then.rawValue)") }
        parts.append("from \(session.request.source.rawValue)")
        return "\(session.id.uuidString.prefix(8).lowercased())  " + parts.joined(separator: " · ")
    }

    static func printStatus(_ status: ControlStatus) {
        print(statusText(status))
    }

    static func statusText(_ status: ControlStatus) -> String {
        var lines: [String] = []
        if status.sessions.isEmpty {
            lines.append("Sleeping normally. No sessions.")
        } else {
            let what = status.policy.keepDisplayOn ? "Awake, screen on" : "Awake"
            lines.append("\(what). \(status.sessions.count) session\(status.sessions.count == 1 ? "" : "s"):")
            for session in status.sessions { lines.append("  " + describe(session)) }
        }
        if status.policy.lidClosed { lines.append("Lid-closed mode: \(status.lid.description)") }
        if status.power.hasBattery, let percent = status.power.batteryPercent {
            lines.append("Battery: \(percent)%\(status.power.onExternalPower ? ", plugged in" : "")")
        }
        if status.thermal >= .serious { lines.append("Heat: the Mac is running \(status.thermal.description).") }
        if let note = managedNote(status) { lines.append(note) }
        return lines.joined(separator: "\n")
    }

    static func managedNote(_ status: ControlStatus?) -> String? {
        guard let managed = status?.managed else { return nil }
        var limits: [String] = []
        if let minutes = managed.maxSessionMinutes { limits.append("sessions up to \(RemainingFormatter.string(for: TimeInterval(minutes * 60)))") }
        if !managed.allowKeepScreenOn { limits.append("no keep-screen-on") }
        if !managed.allowLidClosedMode { limits.append("no lid-closed mode") }
        return "Limited by your organization: " + limits.joined(separator: ", ") + "."
    }

    static func sessionText(_ response: ControlResponse, prefix: String = "") -> String? {
        guard let session = response.session else { return nil }
        return ([prefix + describe(session)] + [managedNote(response.status)].compactMap { $0 }).joined(separator: "\n")
    }

    static func whyText(_ report: SleepReport) -> String {
        var lines = report.conflicts.map { SleepConflicts.warning(for: $0) + "\n" }
        if report.sleepDisabled {
            lines.append("Sleep is switched off system-wide (pmset disablesleep), so the Mac won't sleep even with the lid closed.")
            lines.append("If Wide Awake's lid-closed mode isn't on, something else did this. `sudo pmset -a disablesleep 0` undoes it.\n")
        }
        if report.blockers.isEmpty {
            lines.append(report.sleepDisabled ? "No app is holding the Mac awake." : "Nothing is keeping the Mac awake. It sleeps on its usual schedule.")
            return lines.joined(separator: "\n")
        }
        lines.append("Keeping the Mac awake:")
        for blocker in report.blockers {
            let scope = blocker.blocksDisplay ? "Mac and screen" : "Mac"
            let reasons = blocker.reasons.isEmpty ? "" : ": " + blocker.reasons.joined(separator: "; ")
            let from = blocker.parent.map { ", started by \($0)" } ?? ""
            lines.append("  \(blocker.process) (pid \(blocker.pid)\(from)), \(scope)\(reasons)")
        }
        return lines.joined(separator: "\n")
    }

    static func printError(_ message: String) {
        FileHandle.standardError.write(Data("wideawake: \(message)\n".utf8))
    }
}
