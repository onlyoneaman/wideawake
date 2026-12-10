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
