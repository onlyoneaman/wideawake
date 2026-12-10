import Foundation
import Observation

public struct SessionEvent: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case started
        case ended(EndReason)
        case lidPaused(SafetyReason)
        case lidResumed
        /// Lid-closed mode was switched off. If the lid is shut, the Mac should now sleep.
        case lidReleased
        case lidFailed(String)
    }

    public var kind: Kind
    public var session: Session?
}

/// What the coordinator reads from the outside world. Swapped for fakes in tests.
public struct CoordinatorEnvironment {
    public var now: () -> Date
    public var power: () -> PowerSnapshot
    public var thermal: () -> ThermalLevel
    public var probe: SystemProbe
    public var triggerContext: (Date, PowerSnapshot) -> TriggerContext
    public var lidClosed: () -> Bool

    public init(now: @escaping () -> Date, power: @escaping () -> PowerSnapshot, thermal: @escaping () -> ThermalLevel, probe: SystemProbe,
                triggerContext: @escaping (Date, PowerSnapshot) -> TriggerContext, lidClosed: @escaping () -> Bool = { false }) {
        self.lidClosed = lidClosed
        self.now = now
        self.power = power
        self.thermal = thermal
        self.probe = probe
        self.triggerContext = triggerContext
    }
}

/// Owns every session and keeps the Mac's power state in line with them.
/// All changes go through here, whichever surface (menu, CLI, URL, Shortcuts, trigger) asked.
@MainActor
@Observable
public final class Coordinator {
    public private(set) var sessions: [Session] = []
    public private(set) var policy: EffectivePolicy = .off
    public private(set) var lidState: LidState = .idle
    public private(set) var power: PowerSnapshot
    public private(set) var thermal: ThermalLevel
    public private(set) var lastError: String?

    public var safetySettings: SafetySettings {
        get { safety.settings }
        set { safety.settings = newValue; refresh() }
    }

    public var triggerRules: [TriggerRule] {
        get { triggers.rules }
        set { triggers.rules = newValue; refresh() }
    }

    /// While the screen is locked, let the display sleep even if a session keeps it on.
    public var displaySleepsWhenLocked = false {
        didSet { refresh() }
    }

    public var screenLocked = false {
        didSet { if oldValue != screenLocked { refresh() } }
    }

    public var stats: UsageStats

    /// Set from a configuration profile; applied to every session as it starts.
    public var managedPolicy = ManagedPolicy() {
        didSet {
            guard oldValue != managedPolicy else { return }
            let now = environment.now()
            for session in engine.sessions {
                let adjusted = managedPolicy.adjust(session.request, now: now)
                if adjusted.options != session.options { _ = engine.updateOptions(id: session.id, options: adjusted.options) }
            }
            refresh()
        }
    }

    @ObservationIgnored public var onEvent: ((SessionEvent) -> Void)?
    /// Called after every change to the session list, for persistence.
    @ObservationIgnored public var onSessionsChanged: (([Session]) -> Void)?
    @ObservationIgnored public let pollInterval: TimeInterval
    @ObservationIgnored public let idlePollInterval: TimeInterval

    @ObservationIgnored private var engine = SessionEngine()
    @ObservationIgnored private var safety: SafetyMonitor
    @ObservationIgnored private var triggers: TriggerEngine
    @ObservationIgnored private let environment: CoordinatorEnvironment
    @ObservationIgnored private let assertions: PowerApplying
    @ObservationIgnored private let lid: LidControlling?
    @ObservationIgnored private var lidApplied = false
    @ObservationIgnored private var lidRequestInFlight = false
    @ObservationIgnored private var lidEnableFailed = false
    @ObservationIgnored private var lastLidPause: SafetyReason?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastTick: Date?

    public init(environment: CoordinatorEnvironment, assertions: PowerApplying, lid: LidControlling?, safety: SafetySettings = .default, rules: [TriggerRule] = [], pollInterval: TimeInterval = 10, idlePollInterval: TimeInterval = 30) {
        self.environment = environment
        self.assertions = assertions
        self.lid = lid
        self.safety = SafetyMonitor(settings: safety)
        self.triggers = TriggerEngine(rules: rules)
        self.pollInterval = pollInterval
        self.idlePollInterval = idlePollInterval
        self.power = environment.power()
        self.thermal = environment.thermal()
        self.stats = UsageStats(since: environment.now())
    }

    public var isAwake: Bool { !sessions.isEmpty }
    public var primary: Session? { engine.primary }

    // MARK: Commands

    @discardableResult
    public func start(_ request: SessionRequest) -> Session {
        let now = environment.now()
        let (session, replaced) = engine.start(managedPolicy.adjust(request, now: now), now: now)
        if let replaced { emit(.ended(.replaced), replaced) }
        emit(.started, session)
        refresh()
        return session
    }

    public func stop(id: UUID) {
        end(id: id, reason: .stopped)
    }

    public func end(id: UUID, reason: EndReason) {
        guard let session = engine.stop(id: id) else { return }
        if let ruleID = session.end.triggerRuleID { triggers.suppress(ruleID) }
        emit(.ended(reason), session)
        refresh()
    }

    public func stopAll() {
        for session in engine.stopAll() {
            if let ruleID = session.end.triggerRuleID { triggers.suppress(ruleID) }
            emit(.ended(.stopped), session)
        }
        refresh()
    }

    /// Ends the primary session, or every session when there is no primary one; starts `request` when nothing runs.
    @discardableResult
    public func toggle(_ request: SessionRequest) -> Session? {
        if let primary = engine.primary {
            stop(id: primary.id)
            return nil
        }
        if !engine.sessions.isEmpty {
            stopAll()
            return nil
        }
        return start(request)
    }

    /// Restores sessions saved before a relaunch. Ones whose condition no longer holds end right away.
    public func restore(_ saved: [Session]) {
        let now = environment.now()
        for var session in saved where session.request.source != .trigger {
            session.request = managedPolicy.adjust(session.request, now: now)
            engine.restore(session)
        }
        refresh()
    }

    @discardableResult
    public func updateOptions(id: UUID, options: SessionOptions) -> Session? {
        var options = options
        if !managedPolicy.allowLidClosedMode { options.lidClosed = false }
        if !managedPolicy.allowKeepScreenOn { options.keepDisplayOn = false }
        let session = engine.updateOptions(id: id, options: options)
        refresh()
        return session
    }

    @discardableResult
    public func extendPrimary(by seconds: TimeInterval) -> Session? {
        let now = environment.now()
        let allowed = primary?.end.deadline.map { managedPolicy.allowedExtension(seconds, deadline: $0, now: now) } ?? seconds
        let extended = engine.extendPrimary(by: allowed, now: now)
        refresh()
        return extended
    }

    /// Ends the primary session, or the only session when there is exactly one.
    @discardableResult
    public func stopPrimary() -> Session? {
        guard let target = engine.primary ?? (engine.sessions.count == 1 ? engine.sessions.first : nil) else { return nil }
        stop(id: target.id)
        return target
    }

    public func status(appVersion: String) -> ControlStatus {
        ControlStatus(sessions: sessions, policy: policy, lid: lidState, power: power, thermal: thermal, appVersion: appVersion, stats: stats)
    }

    /// The single entry point for the CLI socket, URL scheme and Shortcuts.
    public func handle(_ request: ControlRequest, appVersion: String) -> ControlResponse {
        var response = ControlResponse()
        switch request {
        case .start(let sessionRequest):
            response.session = start(sessionRequest)
        case .hold(let sessionRequest):
            guard case .client = sessionRequest.end else {
                response.error = "Only command sessions can be held by a connection."
                break
            }
            response.session = start(sessionRequest)
        case .toggle(let sessionRequest):
            response.session = toggle(sessionRequest)
        case .stop(let id):
            if sessions.contains(where: { $0.id == id }) {
                stop(id: id)
            } else {
                response.error = "No session with id \(id.uuidString.lowercased())."
            }
        case .stopPrimary:
            if stopPrimary() == nil, !sessions.isEmpty {
                response.error = "Several sessions are running and none is the main one. Name one, or stop them all."
            }
        case .stopAll:
            stopAll()
        case .extend(let seconds):
            guard primary?.end.deadline != nil else {
                response.error = "No timed session is running."
                break
            }
            response.session = extendPrimary(by: seconds)
        case .status:
            break
        case .resetStats:
            stats = UsageStats(since: environment.now())
        case .getSettings, .setSettings, .setLaunchAtLogin, .open, .lidHelper:
            response.error = "This request is handled by the app, not the session coordinator."
        }
        response.status = status(appVersion: appVersion)
        return response
    }

    // MARK: Reconciliation

    /// Re-reads the system, ends finished sessions, runs triggers and safety rules, then applies the result.
    public func refresh() {
        let now = environment.now()
        if let lastTick {
            stats.tick(elapsed: now.timeIntervalSince(lastTick), awake: policy.preventSleep,
                       lidClosed: lidState == .active && environment.lidClosed())
        }
        lastTick = now
        power = environment.power()
        thermal = environment.thermal()

        for item in engine.evaluate(now: now, probe: environment.probe) {
            emit(.ended(item.reason), item.session)
        }

        let context = environment.triggerContext(now, power)
        let active = Set(engine.sessions.compactMap(\.end.triggerRuleID))
        let decision = triggers.decide(context: context, activeRuleIDs: active)
        for ruleID in decision.stop {
            for session in engine.stopAll(where: { $0.end.triggerRuleID == ruleID }) {
                emit(.ended(.triggerOff), session)
            }
        }
        for rule in decision.start {
            let request = SessionRequest(end: .trigger(ruleID: rule.id, name: rule.name), options: rule.options, source: .trigger)
            let (session, _) = engine.start(managedPolicy.adjust(request, now: now), now: now)
            emit(.started, session)
        }

        let verdict = safety.evaluate(power: power, thermal: thermal)
        if let reason = verdict.endAll {
            for session in engine.stopAll() {
                if let ruleID = session.end.triggerRuleID { triggers.suppress(ruleID) }
                emit(.ended(.safety(reason)), session)
            }
        }

        if sessions != engine.sessions {
            sessions = engine.sessions
            onSessionsChanged?(sessions)
        }
        policy = engine.policy
        applyAssertions()
        applyLid(pause: verdict.lidPaused)
        schedule(now: now)
    }

    private func applyAssertions() {
        do {
            if policy.preventSleep {
                let name = sessions.map(\.summary).joined(separator: ", ")
                let display = policy.keepDisplayOn && !(screenLocked && displaySleepsWhenLocked)
                try assertions.apply(system: true, display: display, name: name)
            } else {
                assertions.release()
            }
            lastError = nil
        } catch {
            lastError = "\(error)"
        }
    }

    private func applyLid(pause: SafetyReason?) {
        let activePause = policy.lidClosed ? pause : nil
        if activePause != lastLidPause {
            if let activePause, lastLidPause == nil {
                emit(.lidPaused(activePause), nil)
            } else if activePause == nil, policy.lidClosed {
                emit(.lidResumed, nil)
            }
            lastLidPause = activePause
        }
        if !policy.lidClosed { lidEnableFailed = false }

        guard let lid else {
            lidState = policy.lidClosed ? .unavailable("Lid-closed mode is not available in this build.") : .idle
            return
        }

        let wanted = policy.lidClosed && pause == nil
        if wanted, !lidApplied, lid.availability != .ready {
            lidState = .unavailable(lid.availability.message)
            return
        }

        // Switching off is always retried; switching on is not retried after a failure until the sessions change.
        if wanted != lidApplied, !lidRequestInFlight, !(wanted && lidEnableFailed) {
            lidRequestInFlight = true
            Task { [weak self] in
                let error = await lid.setLidAwake(wanted)
                guard let self else { return }
                self.lidRequestInFlight = false
                if let error {
                    if wanted { self.lidEnableFailed = true }
                    self.emit(.lidFailed(error), nil)
                } else {
                    let released = self.lidApplied && !wanted
                    self.lidApplied = wanted
                    if released { self.emit(.lidReleased, nil) }
                }
                self.refresh()
            }
        }
        updateLidState(pause: activePause)
    }

    private func updateLidState(pause: SafetyReason?) {
        guard policy.lidClosed else {
            lidState = .idle
            return
        }
        if let pause {
            lidState = .paused(pause)
        } else if lidEnableFailed {
            lidState = .unavailable("The lid helper could not turn lid-closed mode on.")
        } else {
            lidState = lidApplied ? .active : .unavailable("Turning on lid-closed mode…")
        }
    }

    /// Lid-closed mode lives in a root helper, outside this process, so it has to be switched off
    /// explicitly before quitting. Assertions are released by the kernel either way.
    public func shutdown() async {
        timer?.invalidate()
        timer = nil
        engine.stopAll()
        sessions = []
        policy = .off
        assertions.release()
        if lidApplied, let lid {
            _ = await lid.setLidAwake(false)
            lidApplied = false
        }
    }

    // MARK: Scheduling

    private func schedule(now: Date) {
        timer?.invalidate()
        var next: Date?
        if let deadline = [engine.nextDeadline, triggers.nextGraceDeadline].compactMap({ $0 }).min() { next = deadline }
        if !sessions.isEmpty || engine.needsPolling {
            next = min(next ?? .distantFuture, now.addingTimeInterval(pollInterval))
        } else if triggers.rules.contains(where: \.enabled) {
            next = min(next ?? .distantFuture, now.addingTimeInterval(idlePollInterval))
        }
        guard let next else { return }
        let interval = max(0.05, next.timeIntervalSince(now))
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        timer.tolerance = min(1, interval * 0.1)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func emit(_ kind: SessionEvent.Kind, _ session: Session?) {
        if case .ended = kind, let session {
            stats.sessionEnded(lasting: environment.now().timeIntervalSince(session.startedAt))
        }
        onEvent?(SessionEvent(kind: kind, session: session))
    }
}
