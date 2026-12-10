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
        parts.append("from \(session.request.source.rawValue)")
        return "\(session.id.uuidString.prefix(8).lowercased())  " + parts.joined(separator: " · ")
    }

    static func printStatus(_ status: ControlStatus) {
        if status.sessions.isEmpty {
            print("Sleeping normally. No sessions.")
        } else {
            let what = status.policy.keepDisplayOn ? "Awake, screen on" : "Awake"
            print("\(what). \(status.sessions.count) session\(status.sessions.count == 1 ? "" : "s"):")
            for session in status.sessions { print("  " + describe(session)) }
        }
        if status.policy.lidClosed { print("Lid-closed mode: \(status.lid.description)") }
        if status.power.hasBattery, let percent = status.power.batteryPercent {
            print("Battery: \(percent)%\(status.power.onExternalPower ? ", plugged in" : "")")
        }
        if status.thermal >= .serious { print("Heat: the Mac is running \(status.thermal.description).") }
    }

    static func printError(_ message: String) {
        FileHandle.standardError.write(Data("wideawake: \(message)\n".utf8))
    }
}
