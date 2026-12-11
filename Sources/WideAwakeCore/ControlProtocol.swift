import Foundation

public enum ControlRequest: Codable, Sendable {
    case start(SessionRequest)
    /// Starts a `.client` session that lasts as long as this connection stays open.
    case hold(SessionRequest)
    case stop(id: UUID)
    /// Ends the primary session, or the only session when there is exactly one.
    case stopPrimary
    case stopAll
    /// Ends the primary session if one is running, otherwise starts this one.
    case toggle(SessionRequest)
    case extend(seconds: TimeInterval)
    case status
    case resetStats
    case getSettings
    case setSettings(AppSettings)
    case setLaunchAtLogin(Bool)
    case open(UITarget)
    case lidHelper(LidHelperAction)
}

public enum UITarget: Codable, Sendable, Equatable {
    case menu
    case settings(tab: String?)
    case diagnostics
}

public enum LidHelperAction: String, Codable, Sendable {
    case status, install, uninstall
}

public enum LidState: Codable, Hashable, Sendable {
    /// No session asks for lid-closed mode.
    case idle
    /// A session asks for it and the Mac is set to stay awake with the lid closed.
    case active
    /// A session asks for it but a safety rule is holding it off.
    case paused(SafetyReason)
    /// A session asks for it but the helper cannot provide it.
    case unavailable(LidUnavailableReason)

    public var description: String {
        switch self {
        case .idle: String(localized: "Off")
        case .active: String(localized: "On: the Mac stays awake with the lid closed")
        case .paused(let reason): reason.description
        case .unavailable(let reason): reason.description
        }
    }
}

/// Sent as data rather than text, so the app and the CLI each show it in their own language.
public enum LidUnavailableReason: Codable, Hashable, Sendable {
    case notInThisBuild
    case helper(LidAvailability)
    case couldNotTurnOn
    case turningOn

    public var description: String {
        switch self {
        case .notInThisBuild: String(localized: "Lid-closed mode is not available in this build.")
        case .helper(let availability): availability.message
        case .couldNotTurnOn: String(localized: "The lid helper could not turn lid-closed mode on.")
        case .turningOn: String(localized: "Turning on lid-closed mode…")
        }
    }
}

public struct ControlStatus: Codable, Sendable {
    public var sessions: [Session]
    public var policy: EffectivePolicy
    public var lid: LidState
    public var power: PowerSnapshot
    public var thermal: ThermalLevel
    public var appVersion: String
    public var stats: UsageStats?
    /// Limits set by a configuration profile, or nil when there are none.
    public var managed: ManagedPolicy?

    public init(sessions: [Session], policy: EffectivePolicy, lid: LidState, power: PowerSnapshot, thermal: ThermalLevel, appVersion: String, stats: UsageStats? = nil, managed: ManagedPolicy? = nil) {
        self.stats = stats
        self.managed = managed
        self.sessions = sessions
        self.policy = policy
        self.lid = lid
        self.power = power
        self.thermal = thermal
        self.appVersion = appVersion
    }
}

public struct ControlResponse: Codable, Sendable {
    public var error: String?
    public var session: Session?
    public var status: ControlStatus?
    public var settings: AppSettings?
    public var launchAtLogin: Bool?
    /// State of the lid helper, or nil in an edition without one.
    public var lidHelper: LidAvailability?
    public var edition: String?

    public init(error: String? = nil, session: Session? = nil, status: ControlStatus? = nil) {
        self.error = error
        self.session = session
        self.status = status
    }

    public static func failure(_ message: String) -> ControlResponse { ControlResponse(error: message) }
}

public enum ControlCoding {
    public static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    public static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
