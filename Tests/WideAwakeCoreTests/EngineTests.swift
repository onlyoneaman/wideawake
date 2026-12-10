import Foundation
import Testing
@testable import WideAwakeCore

final class FakeProbe: SystemProbe {
    var apps: Set<String> = []
    var files: [String: FileSnapshot] = [:]

    func isAppRunning(bundleID: String) -> Bool { apps.contains(bundleID) }
    func fileSnapshot(atPath path: String) -> FileSnapshot? { files[path] }
}

let t0 = Date(timeIntervalSince1970: 1_800_000_000)

@Suite struct SessionEngineTests {
    @Test func newPrimaryReplacesOldPrimary() {
        var engine = SessionEngine()
        let first = engine.start(.duration(3600, from: t0, source: .menu), now: t0).session
        let (second, replaced) = engine.start(SessionRequest(end: .indefinite, source: .cli), now: t0)
        #expect(replaced?.id == first.id)
        #expect(engine.sessions.map(\.id) == [second.id])
    }

    @Test func conditionalSessionsCoexistWithPrimary() {
        var engine = SessionEngine()
        engine.start(.duration(3600, from: t0, source: .menu), now: t0)
        engine.start(SessionRequest(end: .client(name: "make"), source: .cli), now: t0)
        engine.start(SessionRequest(end: .app(bundleID: "com.x", name: "X"), source: .cli), now: t0)
        #expect(engine.sessions.count == 3)
    }

    @Test func sameAppOrFileSessionReplacesTheOldOne() {
        var engine = SessionEngine()
        let first = engine.start(SessionRequest(end: .app(bundleID: "com.x", name: "X"), source: .menu), now: t0).session
        let (second, replaced) = engine.start(SessionRequest(end: .app(bundleID: "com.x", name: "X"), options: .init(keepDisplayOn: true), source: .cli), now: t0)
        #expect(replaced?.id == first.id)
        #expect(engine.sessions.map(\.id) == [second.id])
        engine.start(SessionRequest(end: .app(bundleID: "com.y", name: "Y"), source: .cli), now: t0)
        #expect(engine.sessions.count == 2)
    }

    @Test func triggerSessionsAreNotPrimaryAndDoNotDuplicate() {
        var engine = SessionEngine()
        let rule = UUID()
        engine.start(SessionRequest(end: .indefinite, source: .menu), now: t0)
        engine.start(SessionRequest(end: .trigger(ruleID: rule, name: "r"), source: .trigger), now: t0)
        engine.start(SessionRequest(end: .trigger(ruleID: rule, name: "r"), source: .trigger), now: t0)
        #expect(engine.sessions.count == 2)
        #expect(engine.primary?.request.source == .menu)
    }

    @Test func endsOnDeadlineAndAppQuitButNotClientSessions() {
        var engine = SessionEngine()
        let probe = FakeProbe()
        probe.apps = ["com.x"]
        engine.start(.duration(60, from: t0, source: .menu), now: t0)
        engine.start(SessionRequest(end: .client(name: "make"), source: .cli), now: t0)
        engine.start(SessionRequest(end: .app(bundleID: "com.x", name: "X"), source: .cli), now: t0)

        #expect(engine.evaluate(now: t0.addingTimeInterval(59), probe: probe).isEmpty)
        #expect(engine.evaluate(now: t0.addingTimeInterval(60), probe: probe).map(\.reason) == [.expired])
        probe.apps = []
        #expect(engine.evaluate(now: t0.addingTimeInterval(61), probe: probe).map(\.reason) == [.appQuit])
        #expect(engine.sessions.map(\.end) == [.client(name: "make")])
        #expect(!engine.needsPolling)
    }

    @Test func fileActivityEndsAfterIdleOrRemoval() {
        var engine = SessionEngine()
        let probe = FakeProbe()
        probe.files["/d"] = FileSnapshot(size: 1, modified: t0)
        engine.start(SessionRequest(end: .fileActivity(path: "/d", idleSeconds: 30), source: .menu), now: t0)

        #expect(engine.evaluate(now: t0, probe: probe).isEmpty)
        probe.files["/d"] = FileSnapshot(size: 2, modified: t0)
        #expect(engine.evaluate(now: t0.addingTimeInterval(25), probe: probe).isEmpty)
        #expect(engine.evaluate(now: t0.addingTimeInterval(50), probe: probe).isEmpty)
        #expect(engine.evaluate(now: t0.addingTimeInterval(55), probe: probe).map(\.reason) == [.fileIdle])

        engine.start(SessionRequest(end: .fileActivity(path: "/gone", idleSeconds: 30), source: .menu), now: t0)
        #expect(engine.evaluate(now: t0, probe: probe).map(\.reason) == [.fileIdle])
    }

    @Test func policyIsUnionOfOptions() {
        var engine = SessionEngine()
        #expect(engine.policy == .off)
        engine.start(SessionRequest(end: .indefinite, options: .init(keepDisplayOn: true), source: .menu), now: t0)
        engine.start(SessionRequest(end: .app(bundleID: "a", name: "A"), options: .init(lidClosed: true), source: .cli), now: t0)
        #expect(engine.policy == EffectivePolicy(preventSleep: true, keepDisplayOn: true, lidClosed: true))
    }

    @Test func extendMovesDeadlineFromLaterOfNowAndDeadline() {
        var engine = SessionEngine()
        engine.start(.duration(600, from: t0, source: .menu), now: t0)
        let extended = engine.extendPrimary(by: 900, now: t0.addingTimeInterval(60))
        #expect(extended?.end.deadline == t0.addingTimeInterval(1500))
        #expect(engine.nextDeadline == t0.addingTimeInterval(1500))
    }

    @Test func extendLeavesIndefiniteAlone() {
        var engine = SessionEngine()
        engine.start(SessionRequest(end: .indefinite, source: .menu), now: t0)
        #expect(engine.extendPrimary(by: 900, now: t0)?.end == .indefinite)
    }
}

@Suite struct SafetyMonitorTests {
    func battery(_ percent: Int, plugged: Bool = false) -> PowerSnapshot {
        PowerSnapshot(hasBattery: true, batteryPercent: percent, onExternalPower: plugged, isCharging: plugged)
    }

    @Test func batteryFloorEndsEverythingOnlyOnBattery() {
        var monitor = SafetyMonitor()
        #expect(monitor.evaluate(power: battery(10), thermal: .nominal).endAll == .batteryFloor(percent: 10))
        #expect(monitor.evaluate(power: battery(10, plugged: true), thermal: .nominal).endAll == nil)
        #expect(monitor.evaluate(power: battery(11), thermal: .nominal).endAll == nil)
        #expect(monitor.evaluate(power: .desktop, thermal: .nominal) == .clear)
    }

    @Test func lidBatteryPauseHasHysteresis() {
        var monitor = SafetyMonitor()
        #expect(monitor.evaluate(power: battery(21), thermal: .nominal).lidPaused == nil)
        #expect(monitor.evaluate(power: battery(20), thermal: .nominal).lidPaused == .lidBatteryFloor(percent: 20))
        #expect(monitor.evaluate(power: battery(22), thermal: .nominal).lidPaused == .lidBatteryFloor(percent: 22))
        #expect(monitor.evaluate(power: battery(23), thermal: .nominal).lidPaused == nil)
        #expect(monitor.evaluate(power: battery(20), thermal: .nominal).lidPaused != nil)
        #expect(monitor.evaluate(power: battery(20, plugged: true), thermal: .nominal).lidPaused == nil)
    }

    @Test func heatAndPowerRequirementPauseLid() {
        var monitor = SafetyMonitor()
        #expect(monitor.evaluate(power: .desktop, thermal: .fair).lidPaused == nil)
        #expect(monitor.evaluate(power: .desktop, thermal: .serious).lidPaused == .thermal(.serious))

        monitor.settings.lidRequiresPower = true
        #expect(monitor.evaluate(power: battery(90), thermal: .nominal).lidPaused == .lidNeedsPower)
        #expect(monitor.evaluate(power: battery(90, plugged: true), thermal: .nominal).lidPaused == nil)
    }

    @Test func zeroDisablesFloors() {
        var monitor = SafetyMonitor(settings: SafetySettings(batteryFloorPercent: 0, lidBatteryFloorPercent: 0, lidThermalCutoff: nil))
        #expect(monitor.evaluate(power: battery(1), thermal: .critical) == .clear)
    }
}

@Suite struct TriggerTests {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    /// 2027-01-04 is a Monday (weekday 2).
    func monday(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: hour, minute: minute))!
    }

    func context(at date: Date, apps: Set<String> = [], power: PowerSnapshot = .desktop, displays: Int = 0) -> TriggerContext {
        TriggerContext(now: date, calendar: calendar, runningBundleIDs: apps, power: power, externalDisplayCount: displays, mountedVolumeNames: ["Backup"])
    }

    @Test func scheduleWindows() {
        let weekdays = TriggerCondition.schedule(weekdays: [2, 3, 4, 5, 6], startMinute: 9 * 60, endMinute: 17 * 60)
        #expect(context(at: monday(9)).satisfies(weekdays))
        #expect(!context(at: monday(17)).satisfies(weekdays))
        #expect(!context(at: monday(8, 59)).satisfies(weekdays))

        let overnight = TriggerCondition.schedule(weekdays: [1], startMinute: 22 * 60, endMinute: 6 * 60)
        #expect(context(at: monday(5, 59)).satisfies(overnight), "Sunday night's window runs into Monday morning")
        #expect(!context(at: monday(6)).satisfies(overnight))
        #expect(!context(at: monday(23)).satisfies(overnight), "Monday is not in the set")
    }

    @Test func otherConditions() {
        let ctx = context(at: monday(12), apps: ["com.x"], power: PowerSnapshot(hasBattery: true, batteryPercent: 50, onExternalPower: true, isCharging: true), displays: 1)
        #expect(ctx.satisfies(.appRunning(bundleID: "com.x", name: "X")))
        #expect(!ctx.satisfies(.appRunning(bundleID: "com.y", name: "Y")))
        #expect(ctx.satisfies(.onPower))
        #expect(ctx.satisfies(.batteryAbove(percent: 40)))
        #expect(!ctx.satisfies(.batteryAbove(percent: 50)))
        #expect(ctx.satisfies(.externalDisplay))
        #expect(ctx.satisfies(.volumeMounted(name: "Backup")))
        #expect(!ctx.matches(TriggerRule(name: "empty", conditions: [])))
        #expect(!ctx.matches(TriggerRule(name: "off", enabled: false, conditions: [.onPower])))
    }

    @Test func manualStopSuppressesUntilRuleStopsMatching() {
        let rule = TriggerRule(name: "X open", conditions: [.appRunning(bundleID: "com.x", name: "X")])
        var engine = TriggerEngine(rules: [rule], grace: 0)
        let open = context(at: monday(12), apps: ["com.x"])
        let closed = context(at: monday(12))

        #expect(engine.decide(context: open, activeRuleIDs: []).start.map(\.id) == [rule.id])
        #expect(engine.decide(context: open, activeRuleIDs: [rule.id]) == TriggerDecision())
        engine.suppress(rule.id)
        #expect(engine.decide(context: open, activeRuleIDs: []) == TriggerDecision())
        #expect(engine.decide(context: closed, activeRuleIDs: []) == TriggerDecision())
        #expect(engine.decide(context: open, activeRuleIDs: []).start.map(\.id) == [rule.id])
        #expect(engine.decide(context: closed, activeRuleIDs: [rule.id]).stop == [rule.id])
    }

    @Test func briefDropoutsDoNotStopSessions() {
        let rule = TriggerRule(name: "Plugged in", conditions: [.onPower])
        var engine = TriggerEngine(rules: [rule], grace: 10)
        let battery = PowerSnapshot(hasBattery: true, batteryPercent: 80, onExternalPower: false, isCharging: false)
        let unplugged = { (seconds: Double) in self.context(at: self.monday(12).addingTimeInterval(seconds), power: battery) }

        #expect(engine.decide(context: unplugged(0), activeRuleIDs: [rule.id]).stop.isEmpty)
        #expect(engine.nextGraceDeadline == monday(12).addingTimeInterval(10))
        #expect(engine.decide(context: context(at: monday(12).addingTimeInterval(3)), activeRuleIDs: [rule.id]) == TriggerDecision())
        #expect(engine.nextGraceDeadline == nil, "power came back, so the clock resets")
        #expect(engine.decide(context: unplugged(4), activeRuleIDs: [rule.id]).stop.isEmpty)
        #expect(engine.decide(context: unplugged(13), activeRuleIDs: [rule.id]).stop.isEmpty)
        #expect(engine.decide(context: unplugged(14), activeRuleIDs: [rule.id]).stop == [rule.id])
    }

    @Test func deletedRuleSessionsStop() {
        var engine = TriggerEngine(rules: [])
        let orphan = UUID()
        #expect(engine.decide(context: context(at: monday(12)), activeRuleIDs: [orphan]).stop == [orphan])
    }
}

@Suite struct ScheduleParserTests {
    @Test func parses() {
        #expect(ScheduleParser.parse("weekdays 9:00-18:00") == .schedule(weekdays: [2, 3, 4, 5, 6], startMinute: 540, endMinute: 1080))
        #expect(ScheduleParser.parse("every day 22:00-6") == .schedule(weekdays: Set(1...7), startMinute: 1320, endMinute: 360))
        #expect(ScheduleParser.parse("mon,wed,friday 8:30-12:00") == .schedule(weekdays: [2, 4, 6], startMinute: 510, endMinute: 720))
        #expect(ScheduleParser.parse("someday 9-5") == nil)
        #expect(ScheduleParser.parse("weekdays 9:00") == nil)
        #expect(ScheduleParser.parse("weekdays 25:00-26:00") == nil)
    }
}
