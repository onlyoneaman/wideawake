import Foundation
import Testing
@testable import WideAwakeCore

@Suite struct UsageStatsTests {
    @Test func countsOnlyAwakeTimeAndSkipsSleepGaps() {
        var stats = UsageStats(since: t0)
        stats.tick(elapsed: 10, awake: true, lidClosed: false)
        stats.tick(elapsed: 10, awake: true, lidClosed: true)
        stats.tick(elapsed: 10, awake: false, lidClosed: false)
        stats.tick(elapsed: 3600, awake: true, lidClosed: false)
        #expect(stats.awakeSeconds == 20)
        #expect(stats.lidClosedSeconds == 10)
    }
}

@MainActor
@Suite struct CoordinatorStatsTests {
    @Test func overlappingSessionsCountOnceAndEndingsAreCounted() {
        let h = Harness()
        let a = h.coordinator.start(SessionRequest(end: .indefinite, source: .menu))
        h.coordinator.start(SessionRequest(end: .client(name: "make"), source: .cli))
        h.now = t0.addingTimeInterval(10)
        h.coordinator.refresh()
        h.now = t0.addingTimeInterval(20)
        h.coordinator.refresh()
        #expect(h.coordinator.stats.awakeSeconds == 20)
        h.coordinator.stop(id: a.id)
        #expect(h.coordinator.stats.sessions == 1)
        #expect(h.coordinator.stats.longestSessionSeconds == 20)
        _ = h.coordinator.handle(.resetStats, appVersion: "test")
        #expect(h.coordinator.stats.sessions == 0)
        #expect(h.coordinator.stats.since == h.now)
    }
}

@Suite struct ManagedPolicyTests {
    @Test func capsTimedAndIndefiniteButNotConditionalSessions() {
        let policy = ManagedPolicy(maxSessionMinutes: 60, allowLidClosedMode: false, allowKeepScreenOn: false)
        let options = SessionOptions(keepDisplayOn: true, lidClosed: true)
        let indefinite = policy.adjust(SessionRequest(end: .indefinite, options: options, source: .cli), now: t0)
        #expect(indefinite.end == .until(t0.addingTimeInterval(3600)))
        #expect(indefinite.options == SessionOptions(keepDisplayOn: false, lidClosed: false))
        let long = policy.adjust(SessionRequest(end: .until(t0.addingTimeInterval(7200)), source: .cli), now: t0)
        #expect(long.end == .until(t0.addingTimeInterval(3600)))
        let short = policy.adjust(SessionRequest(end: .until(t0.addingTimeInterval(600)), source: .cli), now: t0)
        #expect(short.end == .until(t0.addingTimeInterval(600)))
        let app = policy.adjust(SessionRequest(end: .app(bundleID: "a", name: "A"), source: .cli), now: t0)
        #expect(app.end == .app(bundleID: "a", name: "A"))
        #expect(policy.allowedExtension(3600, deadline: t0.addingTimeInterval(1800), now: t0) == 1800)
        #expect(ManagedPolicy().allowedExtension(3600, deadline: t0, now: t0) == 3600)
    }

    @Test func readsOnlyForcedValues() {
        let defaults = UserDefaults(suiteName: "wideawake.tests.\(UUID().uuidString)")!
        defaults.set(30, forKey: "MaxSessionMinutes")
        defaults.set(false, forKey: "AllowLidClosedMode")
        #expect(ManagedPolicy.load(from: defaults).isEmpty)
    }
}

@MainActor
@Suite struct CoordinatorPolicyTests {
    @Test func policyAppliesToStartsAndRunningSessions() {
        let h = Harness()
        let running = h.coordinator.start(SessionRequest(end: .indefinite, options: .init(keepDisplayOn: true), source: .menu))
        h.coordinator.managedPolicy = ManagedPolicy(allowKeepScreenOn: false)
        #expect(h.coordinator.sessions.first { $0.id == running.id }?.options.keepDisplayOn == false)
        h.coordinator.managedPolicy = ManagedPolicy(maxSessionMinutes: 30)
        let capped = h.coordinator.start(SessionRequest(end: .indefinite, source: .cli))
        #expect(capped.end == .until(t0.addingTimeInterval(1800)))
    }
}

@Suite @MainActor struct ManagedStatusTests {
    @Test func statusCarriesTheLimits() throws {
        let h = Harness()
        #expect(h.coordinator.status(appVersion: "t").managed == nil)
        h.coordinator.managedPolicy = ManagedPolicy(maxSessionMinutes: 240, allowLidClosedMode: false)
        let data = try ControlCoding.encoder.encode(h.coordinator.status(appVersion: "t"))
        #expect(try ControlCoding.decoder.decode(ControlStatus.self, from: data).managed == ManagedPolicy(maxSessionMinutes: 240, allowLidClosedMode: false))
    }
}
