import Foundation

public enum EndCondition: Codable, Hashable, Sendable {
    case indefinite
    case until(Date)
    /// Held by a connected client, such as `wideawake run`; ends when that client disconnects.
    case client(name: String)
    case app(bundleID: String, name: String)
    /// Ends once the file or folder at `path` stops changing for `idleSeconds`, or disappears.
    case fileActivity(path: String, idleSeconds: TimeInterval)
    /// Owned by a trigger rule; ends when the rule stops matching.
    case trigger(ruleID: UUID, name: String)

    public var deadline: Date? {
        if case .until(let date) = self { return date }
        return nil
    }
}

/// What the Mac does when a session ends by itself and no other session is keeping it awake.
public enum EndAction: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case sleep
    case lock
    case shutDown = "shutdown"

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .sleep: String(localized: "Sleep")
        case .lock: String(localized: "Lock the Screen")
        case .shutDown: String(localized: "Shut Down")
        }
    }
}

public struct SessionOptions: Codable, Hashable, Sendable {
    /// Keep the display lit, not just the system.
    public var keepDisplayOn: Bool
    /// Stay awake with the lid closed. Needs the privileged helper.
    public var lidClosed: Bool
    public var then: EndAction?

    public init(keepDisplayOn: Bool = false, lidClosed: Bool = false, then: EndAction? = nil) {
        self.keepDisplayOn = keepDisplayOn
        self.lidClosed = lidClosed
        self.then = then
    }
}

public enum SessionSource: String, Codable, Hashable, Sendable {
    case menu, cli, url, shortcut, hotkey, trigger, agent
}

public struct SessionRequest: Codable, Hashable, Sendable {
    public var end: EndCondition
    public var options: SessionOptions
    public var source: SessionSource
    public var label: String?

    public init(end: EndCondition, options: SessionOptions = .init(), source: SessionSource, label: String? = nil) {
        self.end = end
        self.options = options
        self.source = source
        self.label = label
    }

    public static func duration(_ seconds: TimeInterval, from now: Date = Date(), options: SessionOptions = .init(), source: SessionSource, label: String? = nil) -> SessionRequest {
        SessionRequest(end: .until(now.addingTimeInterval(seconds)), options: options, source: source, label: label)
    }
}

public struct Session: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var request: SessionRequest
    public var startedAt: Date

    public init(id: UUID = UUID(), request: SessionRequest, startedAt: Date) {
        self.id = id
        self.request = request
        self.startedAt = startedAt
    }

    public var options: SessionOptions { request.options }
    public var end: EndCondition { request.end }

    public func remaining(at now: Date) -> TimeInterval? {
        end.deadline.map { max(0, $0.timeIntervalSince(now)) }
    }

    /// One line describing why this session exists, for menus, the CLI and `pmset -g assertions`.
    public var summary: String {
        if let label = request.label, !label.isEmpty { return label }
        switch end {
        case .indefinite: return String(localized: "Until turned off")
        case .until(let date): return String(localized: "Until \(date.formatted(date: .omitted, time: .shortened))")
        case .client(let name): return String(localized: "While \(name) runs")
        case .app(_, let name): return String(localized: "While \(name) is open")
        case .fileActivity(let path, _): return String(localized: "While \((path as NSString).lastPathComponent) is changing")
        case .trigger(_, let name): return String(localized: "Trigger: \(name)")
        }
    }
}

public enum EndReason: Codable, Hashable, Sendable {
    case stopped
    case expired
    case clientDisconnected
    case appQuit
    case fileIdle
    case triggerOff
    case replaced
    case safety(SafetyReason)

    public var isAutomatic: Bool {
        switch self {
        case .stopped, .replaced: false
        default: true
        }
    }

    /// The session finished what it was waiting for, as opposed to being turned off or cut short.
    public var runsEndAction: Bool {
        switch self {
        case .expired, .clientDisconnected, .appQuit, .fileIdle: true
        default: false
        }
    }

    public var description: String {
        switch self {
        case .stopped: String(localized: "Turned off")
        case .expired: String(localized: "Time is up")
        case .clientDisconnected: String(localized: "The command finished")
        case .appQuit: String(localized: "The app quit")
        case .fileIdle: String(localized: "The file stopped changing")
        case .triggerOff: String(localized: "The trigger no longer matches")
        case .replaced: String(localized: "Replaced by a new session")
        case .safety(let reason): reason.description
        }
    }
}

public enum SafetyReason: Codable, Hashable, Sendable {
    case batteryFloor(percent: Int)
    case lidBatteryFloor(percent: Int)
    case lidNeedsPower
    case thermal(ThermalLevel)

    public var description: String {
        switch self {
        case .batteryFloor(let percent): String(localized: "Battery fell to \(percent)%")
        case .lidBatteryFloor(let percent): String(localized: "Lid-closed mode paused: battery at \(percent)%")
        case .lidNeedsPower: String(localized: "Lid-closed mode paused: unplugged from power")
        case .thermal(let level):
            switch level {
            case .nominal: String(localized: "Lid-closed mode paused: Mac is running cool")
            case .fair: String(localized: "Lid-closed mode paused: Mac is running warm")
            case .serious: String(localized: "Lid-closed mode paused: Mac is running hot")
            case .critical: String(localized: "Lid-closed mode paused: Mac is running very hot")
            }
        }
    }
}

public enum ThermalLevel: Int, Codable, Comparable, Sendable, CaseIterable {
    case nominal = 0, fair, serious, critical

    public init(_ state: ProcessInfo.ThermalState) {
        switch state {
        case .nominal: self = .nominal
        case .fair: self = .fair
        case .serious: self = .serious
        case .critical: self = .critical
        @unknown default: self = .critical
        }
    }

    public static func < (lhs: ThermalLevel, rhs: ThermalLevel) -> Bool { lhs.rawValue < rhs.rawValue }

    public var description: String {
        switch self {
        case .nominal: String(localized: "cool")
        case .fair: String(localized: "warm")
        case .serious: String(localized: "hot")
        case .critical: String(localized: "very hot")
        }
    }
}
