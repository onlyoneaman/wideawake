import Foundation

public struct FileSnapshot: Equatable, Sendable {
    public var size: UInt64
    public var modified: Date

    public init(size: UInt64, modified: Date) {
        self.size = size
        self.modified = modified
    }
}

/// The parts of the running system the engine needs to decide whether a session is over.
public protocol SystemProbe {
    func isAppRunning(bundleID: String) -> Bool
    func fileSnapshot(atPath path: String) -> FileSnapshot?
}

public struct EndedSession: Equatable, Sendable {
    public var session: Session
    public var reason: EndReason
}

public struct EffectivePolicy: Codable, Equatable, Sendable {
    public var preventSleep: Bool
    public var keepDisplayOn: Bool
    public var lidClosed: Bool

    public static let off = EffectivePolicy(preventSleep: false, keepDisplayOn: false, lidClosed: false)
}

/// Pure session bookkeeping. One "primary" session (a plain timer or indefinite hold started by hand)
/// plus any number of conditional ones (a process, an app, a download, a trigger), all running together.
public struct SessionEngine: Sendable {
    public private(set) var sessions: [Session] = []
    private var fileActivity: [UUID: (snapshot: FileSnapshot, changedAt: Date)] = [:]

    public init(sessions: [Session] = []) {
        self.sessions = sessions
    }

    public static func isPrimary(_ request: SessionRequest) -> Bool {
        guard request.source != .trigger else { return false }
        switch request.end {
        case .indefinite, .until: return true
        default: return false
        }
    }

    public var primary: Session? { sessions.first { Self.isPrimary($0.request) } }

    /// Starts a session. A new primary session replaces the old one; the replaced session is returned.
    @discardableResult
    public mutating func start(_ request: SessionRequest, now: Date, id: UUID = UUID()) -> (session: Session, replaced: Session?) {
        var replaced: Session?
        if Self.isPrimary(request), let index = sessions.firstIndex(where: { Self.isPrimary($0.request) }) {
            replaced = sessions.remove(at: index)
        }
        if case .trigger(let ruleID, _) = request.end {
            sessions.removeAll { $0.end.triggerRuleID == ruleID }
        }
        switch request.end {
        case .app, .fileActivity:
            if let index = sessions.firstIndex(where: { $0.end == request.end }) {
                replaced = sessions.remove(at: index)
                fileActivity[replaced!.id] = nil
            }
        default:
            break
        }
        let session = Session(id: id, request: request, startedAt: now)
        sessions.append(session)
        return (session, replaced)
    }

    /// Puts back a session saved before a relaunch, keeping its id and start time.
    public mutating func restore(_ session: Session) {
        guard !sessions.contains(where: { $0.id == session.id }) else { return }
        if Self.isPrimary(session.request), primary != nil { return }
        sessions.append(session)
    }

    @discardableResult
    public mutating func updateOptions(id: UUID, options: SessionOptions) -> Session? {
        guard let index = sessions.firstIndex(where: { $0.id == id }) else { return nil }
        sessions[index].request.options = options
        return sessions[index]
    }

    @discardableResult
    public mutating func stop(id: UUID) -> Session? {
        guard let index = sessions.firstIndex(where: { $0.id == id }) else { return nil }
        fileActivity[id] = nil
        return sessions.remove(at: index)
    }

    @discardableResult
    public mutating func stopAll(where predicate: (Session) -> Bool = { _ in true }) -> [Session] {
        let removed = sessions.filter(predicate)
        sessions.removeAll(where: predicate)
        for session in removed { fileActivity[session.id] = nil }
        return removed
    }

    public mutating func extendPrimary(by seconds: TimeInterval, now: Date) -> Session? {
        guard let index = sessions.firstIndex(where: { Self.isPrimary($0.request) }) else { return nil }
        guard case .until(let date) = sessions[index].request.end else { return sessions[index] }
        sessions[index].request.end = .until(max(date, now).addingTimeInterval(seconds))
        return sessions[index]
    }

    public mutating func evaluate(now: Date, probe: SystemProbe) -> [EndedSession] {
        var ended: [EndedSession] = []
        for session in sessions {
            if let reason = endReason(for: session, now: now, probe: probe) {
                ended.append(EndedSession(session: session, reason: reason))
            }
        }
        for item in ended { stop(id: item.session.id) }
        return ended
    }

    private mutating func endReason(for session: Session, now: Date, probe: SystemProbe) -> EndReason? {
        switch session.end {
        case .indefinite, .trigger, .client:
            return nil
        case .until(let date):
            return now >= date ? .expired : nil
        case .app(let bundleID, _):
            return probe.isAppRunning(bundleID: bundleID) ? nil : .appQuit
        case .fileActivity(let path, let idleSeconds):
            guard let snapshot = probe.fileSnapshot(atPath: path) else { return .fileIdle }
            guard let previous = fileActivity[session.id] else {
                fileActivity[session.id] = (snapshot, now)
                return nil
            }
            if snapshot != previous.snapshot {
                fileActivity[session.id] = (snapshot, now)
                return nil
            }
            return now.timeIntervalSince(previous.changedAt) >= idleSeconds ? .fileIdle : nil
        }
    }

    public var policy: EffectivePolicy {
        guard !sessions.isEmpty else { return .off }
        return EffectivePolicy(
            preventSleep: true,
            keepDisplayOn: sessions.contains { $0.options.keepDisplayOn },
            lidClosed: sessions.contains { $0.options.lidClosed }
        )
    }

    /// The earliest moment a timed session ends, so callers can wake exactly then instead of polling.
    public var nextDeadline: Date? {
        sessions.compactMap(\.end.deadline).min()
    }

    /// True when some session depends on polling the system (a process, app or file) rather than a clock.
    public var needsPolling: Bool {
        sessions.contains {
            switch $0.end {
            case .app, .fileActivity: true
            default: false
            }
        }
    }
}

extension EndCondition {
    public var triggerRuleID: UUID? {
        if case .trigger(let id, _) = self { return id }
        return nil
    }
}
