import Foundation

/// How much Wide Awake has kept this Mac awake. Stored on the Mac only.
public struct UsageStats: Codable, Equatable, Sendable {
    public var since: Date
    /// Wall-clock time the Mac was kept awake. Overlapping sessions count once.
    public var awakeSeconds: TimeInterval = 0
    /// Part of `awakeSeconds` spent with the lid shut in lid-closed mode.
    public var lidClosedSeconds: TimeInterval = 0
    public var sessions = 0
    public var longestSessionSeconds: TimeInterval = 0

    public init(since: Date) {
        self.since = since
    }

    /// A gap longer than `maxGap` means the Mac slept or the app wasn't running, so it counts as nothing.
    public mutating func tick(elapsed: TimeInterval, awake: Bool, lidClosed: Bool, maxGap: TimeInterval = 120) {
        guard awake, elapsed > 0, elapsed <= maxGap else { return }
        awakeSeconds += elapsed
        if lidClosed { lidClosedSeconds += elapsed }
    }

    public mutating func sessionEnded(lasting duration: TimeInterval) {
        sessions += 1
        longestSessionSeconds = max(longestSessionSeconds, duration)
    }
}
