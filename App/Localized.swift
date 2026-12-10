import Foundation
import WideAwakeCore

/// Text for the app in the user's language and number formats. The CLI keeps the fixed
/// English forms in WideAwakeCore, so scripts that read its output don't break.
enum Localized {
    /// "2h 5m", "12m", "45s". Rounds up like RemainingFormatter, so a running session never shows 0m.
    static func duration(_ interval: TimeInterval) -> String {
        let seconds = max(0, Int(interval.rounded(.up)))
        if seconds < 60 { return Duration.seconds(seconds).formatted(.units(allowed: [.seconds], width: .narrow)) }
        let minutes = (seconds + 59) / 60
        let shown = minutes < 24 * 60 ? minutes : minutes / 60 * 60
        return Duration.seconds(shown * 60).formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 2))
    }

    /// Short form for the menu bar: "2:05", "12m", "45s".
    static func compactDuration(_ interval: TimeInterval) -> String {
        let seconds = max(0, Int(interval.rounded(.up)))
        if seconds < 60 || (seconds + 59) / 60 < 60 { return duration(interval) }
        return RemainingFormatter.compact(for: interval)
    }

    static func percent(_ value: Int) -> String {
        (Double(value) / 100).formatted(.percent)
    }

    static func time(minuteOfDay minute: Int) -> String {
        let date = Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date()) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    static func thermal(_ level: ThermalLevel) -> String {
        switch level {
        case .nominal: String(localized: "The Mac is running cool.")
        case .fair: String(localized: "The Mac is running warm.")
        case .serious: String(localized: "The Mac is running hot.")
        case .critical: String(localized: "The Mac is running very hot.")
        }
    }
}

extension TriggerCondition {
    /// A whole label for a row of its own: "Final Cut Pro is open", "Plugged in".
    var localizedTitle: String {
        switch self {
        case .appRunning(_, let name): String(localized: "\(name) is open", comment: "Trigger condition shown on its own row")
        case .onPower: String(localized: "Plugged in", comment: "Trigger condition shown on its own row")
        case .batteryAbove(let percent): String(localized: "Battery is above \(Localized.percent(percent))", comment: "Trigger condition shown on its own row")
        case .externalDisplay: String(localized: "An external display is connected", comment: "Trigger condition shown on its own row")
        case .volumeMounted(let name): String(localized: "The drive \"\(name)\" is connected", comment: "Trigger condition shown on its own row")
        case .schedule(let days, let start, let end):
            Self.schedule(days, from: Localized.time(minuteOfDay: start), to: Localized.time(minuteOfDay: end), clause: false)
        }
    }

    /// A clause that completes "While …", listed with the rule's other conditions.
    var localizedClause: String {
        switch self {
        case .appRunning(_, let name): String(localized: "trigger.clause.app", defaultValue: "\(name) is open", comment: "Clause that completes “While …”; several are joined into a list")
        case .onPower: String(localized: "trigger.clause.power", defaultValue: "plugged in", comment: "Clause that completes “While …”; several are joined into a list")
        case .batteryAbove(let percent): String(localized: "trigger.clause.battery", defaultValue: "battery is above \(Localized.percent(percent))", comment: "Clause that completes “While …”; several are joined into a list")
        case .externalDisplay: String(localized: "trigger.clause.display", defaultValue: "an external display is connected", comment: "Clause that completes “While …”; several are joined into a list")
        case .volumeMounted(let name): String(localized: "trigger.clause.drive", defaultValue: "the drive \"\(name)\" is connected", comment: "Clause that completes “While …”; several are joined into a list")
        case .schedule(let days, let start, let end):
            Self.schedule(days, from: Localized.time(minuteOfDay: start), to: Localized.time(minuteOfDay: end), clause: true)
        }
    }

    private static func schedule(_ days: Set<Int>, from start: String, to end: String, clause: Bool) -> String {
        if days.count == 7 {
            return clause ? String(localized: "it's \(start)–\(end) every day", comment: "Clause that completes “While …”")
                : String(localized: "It's \(start)–\(end) every day", comment: "Schedule condition shown on its own row")
        }
        if days == [2, 3, 4, 5, 6] {
            return clause ? String(localized: "it's \(start)–\(end) on weekdays", comment: "Clause that completes “While …”")
                : String(localized: "It's \(start)–\(end) on weekdays", comment: "Schedule condition shown on its own row")
        }
        if days == [1, 7] {
            return clause ? String(localized: "it's \(start)–\(end) on weekends", comment: "Clause that completes “While …”")
                : String(localized: "It's \(start)–\(end) on weekends", comment: "Schedule condition shown on its own row")
        }
        let symbols = Calendar.current.shortWeekdaySymbols
        let names = days.sorted().compactMap { (1...7).contains($0) ? symbols[$0 - 1] : nil }.formatted(.list(type: .and))
        return clause ? String(localized: "it's \(start)–\(end) on \(names)", comment: "Clause that completes “While …”; the last value is a list of weekday names")
            : String(localized: "It's \(start)–\(end) on \(names)", comment: "Schedule condition shown on its own row; the last value is a list of weekday names")
    }
}
