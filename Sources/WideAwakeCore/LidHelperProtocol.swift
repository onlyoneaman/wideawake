import Foundation

/// XPC interface of the privileged helper that turns `pmset disablesleep` on and off.
/// The helper keeps lid-closed mode on only while at least one connected client asks for it,
/// so a crashed or force-quit app can never leave the Mac unable to sleep.
@objc public protocol LidHelperProtocol {
    /// Replies with nil on success or a readable error.
    func setLidAwake(_ enabled: Bool, reply: @escaping @Sendable (String?) -> Void)
    /// Replies with whether sleep is disabled system-wide and the helper's version.
    func status(reply: @escaping @Sendable (Bool, String) -> Void)
}

public enum LidAvailability: Codable, Hashable, Sendable {
    case ready
    case notInstalled
    case needsApproval
    case failed(String)

    public var message: String {
        switch self {
        case .ready: String(localized: "Ready")
        case .notInstalled: String(localized: "Not set up yet. Open Settings › Lid Closed, or run `wideawake lid install`.")
        case .needsApproval: String(localized: "Waiting for approval in System Settings › General › Login Items.")
        case .failed(let message): message
        }
    }
}

@MainActor
public protocol LidControlling: AnyObject {
    var availability: LidAvailability { get }
    func setLidAwake(_ enabled: Bool) async -> String?
}

@MainActor
public protocol PowerApplying: AnyObject {
    func apply(system: Bool, display: Bool, name: String) throws
    func release()
}

extension PowerAssertions: PowerApplying {}
