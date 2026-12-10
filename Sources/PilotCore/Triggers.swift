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

    public var description: String {
        switch self {
        case .appRunning(_, let name): "\(name) is open"
        case .onPower: "Plugged in to power"
        case .batteryAbove(let percent): "Battery above \(percent)%"
        case .externalDisplay: "An external display is connected"
        case .volumeMounted(let name): "Drive \"\(name)\" is connected"
        case .schedule(let days, let start, let end):
            "\(Self.dayList(days)) \(Self.clock(start))–\(Self.clock(end))"
        }
    }

    static func clock(_ minute: Int) -> String {
        String(format: "%02d:%02d", minute / 60, minute % 60)
    }

    static func dayList(_ days: Set<Int>) -> String {
        if days.count == 7 { return "Every day" }
        if days == [2, 3, 4, 5, 6] { return "Weekdays" }
        if days == [1, 7] { return "Weekends" }
        let symbols = Calendar.current.shortWeekdaySymbols
        return days.sorted().compactMap { (1...7).contains($0) ? symbols[$0 - 1] : nil }.joined(separator: ", ")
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

    public init(rules: [TriggerRule] = []) {
        self.rules = rules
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
            if matching, !active, !suppressed.contains(rule.id) {
                decision.start.append(rule)
            } else if !matching, active {
                decision.stop.append(rule.id)
            }
        }
        decision.stop += activeRuleIDs.subtracting(known).sorted { $0.uuidString < $1.uuidString }
        suppressed.formIntersection(known)
        return decision
    }
}
