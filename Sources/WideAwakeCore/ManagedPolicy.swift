import Foundation

/// Limits an organization can set with a configuration profile for the `ai.amankumar.wideawake`
/// domain. Only values the profile forces count, so a user can't loosen them with `defaults write`.
public struct ManagedPolicy: Equatable, Sendable {
    /// `MaxSessionMinutes`: timed sessions are capped at this length, and sessions with no end
    /// become timed ones. Sessions tied to an app, a command, a file or a trigger are not capped.
    public var maxSessionMinutes: Int?
    /// `AllowLidClosedMode`
    public var allowLidClosedMode = true
    /// `AllowKeepScreenOn`
    public var allowKeepScreenOn = true

    public init(maxSessionMinutes: Int? = nil, allowLidClosedMode: Bool = true, allowKeepScreenOn: Bool = true) {
        self.maxSessionMinutes = maxSessionMinutes
        self.allowLidClosedMode = allowLidClosedMode
        self.allowKeepScreenOn = allowKeepScreenOn
    }

    public static func load(from defaults: UserDefaults) -> ManagedPolicy {
        var policy = ManagedPolicy()
        if defaults.objectIsForced(forKey: "MaxSessionMinutes") {
            let minutes = defaults.integer(forKey: "MaxSessionMinutes")
            policy.maxSessionMinutes = minutes > 0 ? minutes : nil
        }
        if defaults.objectIsForced(forKey: "AllowLidClosedMode") { policy.allowLidClosedMode = defaults.bool(forKey: "AllowLidClosedMode") }
        if defaults.objectIsForced(forKey: "AllowKeepScreenOn") { policy.allowKeepScreenOn = defaults.bool(forKey: "AllowKeepScreenOn") }
        return policy
    }

    public var isEmpty: Bool { self == ManagedPolicy() }

    public static let lidMessage = "Your organization has turned off lid-closed mode."

    public func adjust(_ request: SessionRequest, now: Date) -> SessionRequest {
        var request = request
        if !allowLidClosedMode { request.options.lidClosed = false }
        if !allowKeepScreenOn { request.options.keepDisplayOn = false }
        if let limit = latestEnd(now: now) {
            switch request.end {
            case .indefinite: request.end = .until(limit)
            case .until(let date) where date > limit: request.end = .until(limit)
            default: break
            }
        }
        return request
    }

    /// How much of `seconds` can be added to a session ending at `deadline`.
    public func allowedExtension(_ seconds: TimeInterval, deadline: Date, now: Date) -> TimeInterval {
        guard let limit = latestEnd(now: now) else { return seconds }
        return max(0, min(seconds, limit.timeIntervalSince(max(deadline, now))))
    }

    private func latestEnd(now: Date) -> Date? {
        maxSessionMinutes.map { now.addingTimeInterval(TimeInterval($0) * 60) }
    }
}
