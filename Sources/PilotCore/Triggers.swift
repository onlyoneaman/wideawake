import Foundation

public enum TriggerCondition: Codable, Hashable, Sendable {
    case appRunning(bundleID: String, name: String)
    case onPower
    case batteryAbove(percent: Int)
    case externalDisplay
    case volumeMounted(name: String)
    /// Minutes from midnight. `end` before `start` means the window crosses midnight.
    /// Weekdays use Calendar numbering: 1 is Sunday, 7 is Saturday.
    case schedule(weekdays: Set<Int>, startMinute: Int, endMinute: Int)

    /// A sentence fragment that follows "while": "Final Cut Pro is open", "plugged in".
    public var description: String {
        switch self {
        case .appRunning(_, let name): "\(name) is open"
        case .onPower: "plugged in"
        case .batteryAbove(let percent): "battery is above \(percent)%"
        case .externalDisplay: "an external display is connected"
        case .volumeMounted(let name): "the drive \"\(name)\" is connected"
        case .schedule(let days, let start, let end):
            "it's \(Self.clock(start))–\(Self.clock(end)) \(Self.dayList(days))"
        }
    }

    /// The same, starting with a capital, for a row of its own.
    public var title: String {
        description.prefix(1).uppercased() + description.dropFirst()
    }

    static func clock(_ minute: Int) -> String {
        String(format: "%02d:%02d", minute / 60, minute % 60)
    }

    static func dayList(_ days: Set<Int>) -> String {
        if days.count == 7 { return "every day" }
        if days == [2, 3, 4, 5, 6] { return "on weekdays" }
        if days == [1, 7] { return "on weekends" }
        let symbols = Calendar.current.shortWeekdaySymbols
        return "on " + days.sorted().compactMap { (1...7).contains($0) ? symbols[$0 - 1] : nil }.joined(separator: ", ")
    }
}

public struct TriggerRule: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var enabled: Bool
    /// Every condition must hold for the rule to match.
    public var conditions: [TriggerCondition]
    public var options: SessionOptions

    public init(id: UUID = UUID(), name: String, enabled: Bool = true, conditions: [TriggerCondition], options: SessionOptions = .init()) {
        self.id = id
        self.name = name
        self.enabled = enabled
        self.conditions = conditions
        self.options = options
    }
}

public struct TriggerContext: Sendable {
    public var now: Date
    public var calendar: Calendar
    public var runningBundleIDs: Set<String>
    public var power: PowerSnapshot
    public var externalDisplayCount: Int
    public var mountedVolumeNames: Set<String>

    public init(now: Date, calendar: Calendar = .current, runningBundleIDs: Set<String>, power: PowerSnapshot, externalDisplayCount: Int, mountedVolumeNames: Set<String>) {
        self.now = now
        self.calendar = calendar
        self.runningBundleIDs = runningBundleIDs
        self.power = power
        self.externalDisplayCount = externalDisplayCount
        self.mountedVolumeNames = mountedVolumeNames
    }

    public func satisfies(_ condition: TriggerCondition) -> Bool {
        switch condition {
        case .appRunning(let bundleID, _):
            return runningBundleIDs.contains(bundleID)
        case .onPower:
            return power.onExternalPower
        case .batteryAbove(let percent):
            guard power.hasBattery, let current = power.batteryPercent else { return true }
            return current > percent
        case .externalDisplay:
            return externalDisplayCount > 0
        case .volumeMounted(let name):
            return mountedVolumeNames.contains(name)
        case .schedule(let weekdays, let start, let end):
            let parts = calendar.dateComponents([.weekday, .hour, .minute], from: now)
            guard let weekday = parts.weekday, let hour = parts.hour, let minute = parts.minute else { return false }
            let current = hour * 60 + minute
            if start == end { return weekdays.contains(weekday) }
            if start < end { return weekdays.contains(weekday) && current >= start && current < end }
            if current >= start { return weekdays.contains(weekday) }
            let previousDay = weekday == 1 ? 7 : weekday - 1
            return current < end && weekdays.contains(previousDay)
        }
    }

    public func matches(_ rule: TriggerRule) -> Bool {
        rule.enabled && !rule.conditions.isEmpty && rule.conditions.allSatisfy(satisfies)
    }
}

public struct TriggerDecision: Equatable, Sendable {
    public var start: [TriggerRule] = []
    public var stop: [UUID] = []
}

/// Turns rule matches into start/stop decisions. A rule the user switched off by hand stays
/// quiet until it stops matching, so turning a trigger session off actually sticks.
public struct TriggerEngine: Sendable {
    public var rules: [TriggerRule]
    public private(set) var suppressed: Set<UUID> = []
    /// How long a running rule must stop matching before its session ends. Plugging a phone into
    /// the same charger can cut the Mac's power for a moment; this keeps that from ending sessions.
    public var grace: TimeInterval
    private var unmatchedSince: [UUID: Date] = [:]

    public init(rules: [TriggerRule] = [], grace: TimeInterval = 10) {
        self.rules = rules
        self.grace = grace
    }

    /// When the next grace period runs out, so callers can re-check exactly then.
    public var nextGraceDeadline: Date? {
        unmatchedSince.values.min().map { $0.addingTimeInterval(grace) }
    }

    public mutating func suppress(_ ruleID: UUID) {
        suppressed.insert(ruleID)
    }

    public mutating func decide(context: TriggerContext, activeRuleIDs: Set<UUID>) -> TriggerDecision {
        var decision = TriggerDecision()
        let known = Set(rules.map(\.id))
        for rule in rules {
            let matching = context.matches(rule)
            if !matching { suppressed.remove(rule.id) }
            let active = activeRuleIDs.contains(rule.id)
            if matching || !active { unmatchedSince[rule.id] = nil }
            if matching, !active, !suppressed.contains(rule.id) {
                decision.start.append(rule)
            } else if !matching, active {
                let since = unmatchedSince[rule.id] ?? context.now
                unmatchedSince[rule.id] = since
                if context.now.timeIntervalSince(since) >= grace || !rule.enabled {
                    decision.stop.append(rule.id)
                    unmatchedSince[rule.id] = nil
                }
            }
        }
        unmatchedSince = unmatchedSince.filter { known.contains($0.key) }
        decision.stop += activeRuleIDs.subtracting(known).sorted { $0.uuidString < $1.uuidString }
        suppressed.formIntersection(known)
        return decision
    }
}

public enum ScheduleParser {
    /// Parses "weekdays 9:00-18:00", "weekends 10:00-14:00", "every day 22:00-6:00", "mon,wed,fri 8:30-12:00".
    public static func parse(_ text: String) -> TriggerCondition? {
        let parts = text.lowercased().split(separator: " ").map(String.init)
        guard let range = parts.last, parts.count >= 2 else { return nil }
        let dayText = parts.dropLast().joined(separator: " ")
        let days: Set<Int>
        switch dayText {
        case "weekdays": days = [2, 3, 4, 5, 6]
        case "weekends": days = [1, 7]
        case "every day", "everyday", "daily": days = Set(1...7)
        default:
            let names = ["sun": 1, "mon": 2, "tue": 3, "wed": 4, "thu": 5, "fri": 6, "sat": 7]
            let mapped = dayText.split(separator: ",").map { names[String($0.prefix(3))] }
            guard !mapped.isEmpty, mapped.allSatisfy({ $0 != nil }) else { return nil }
            days = Set(mapped.compactMap { $0 })
        }
        let times = range.split(separator: "-").map(String.init)
        guard times.count == 2, let start = minutes(times[0]), let end = minutes(times[1]) else { return nil }
        return .schedule(weekdays: days, startMinute: start, endMinute: end)
    }

    static func minutes(_ text: String) -> Int? {
        let parts = text.split(separator: ":")
        guard (1...2).contains(parts.count), let hour = Int(parts[0]), (0..<24).contains(hour) else { return nil }
        let minute = parts.count == 2 ? Int(parts[1]) : 0
        guard let minute, (0..<60).contains(minute) else { return nil }
        return hour * 60 + minute
    }
}
