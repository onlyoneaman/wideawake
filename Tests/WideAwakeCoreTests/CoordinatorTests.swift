import Foundation
import Testing
@testable import WideAwakeCore

@MainActor
final class FakeAssertions: PowerApplying {
    var system = false
    var display = false
    var name = ""

    func apply(system: Bool, display: Bool, name: String) throws {
        self.system = system
        self.display = display
        self.name = name
    }

    func release() {
        system = false
        display = false
    }
}

@MainActor
final class FakeLid: LidControlling {
    var availability: LidAvailability = .ready
    var enabled = false
    var calls: [Bool] = []
    var failNext: String?

    func setLidAwake(_ enabled: Bool) async -> String? {
        calls.append(enabled)
        if let failNext {
            self.failNext = nil
            return failNext
        }
        self.enabled = enabled
        return nil
    }
}

@MainActor
final class Harness {
    var now = t0
    var power = PowerSnapshot.desktop
    var thermal = ThermalLevel.nominal
    var apps: Set<String> = []
    let probe = FakeProbe()
    let assertions = FakeAssertions()
    let lid = FakeLid()
    var events: [SessionEvent.Kind] = []
    lazy var coordinator: Coordinator = {
        let env = CoordinatorEnvironment(
            now: { [unowned self] in now },
            power: { [unowned self] in power },
            thermal: { [unowned self] in thermal },
            probe: probe,
            triggerContext: { [unowned self] date, power in
                TriggerContext(now: date, runningBundleIDs: apps, power: power, externalDisplayCount: 0, mountedVolumeNames: [])
            }
        )
        let coordinator = Coordinator(environment: env, assertions: assertions, lid: lid)
        coordinator.onEvent = { [unowned self] in events.append($0.kind) }
        return coordinator
    }()

    /// Lets the coordinator's lid Task finish.
    func settle() async {
        for _ in 0..<5 { await Task.yield() }
    }
}

@MainActor
@Suite struct CoordinatorTests {
    @Test func startAndStopDriveAssertions() {
        let h = Harness()
        let session = h.coordinator.start(.duration(600, from: h.now, options: .init(keepDisplayOn: true), source: .menu))
        #expect(h.assertions.system && h.assertions.display)
        #expect(h.assertions.name.contains("Until"))
        h.coordinator.stop(id: session.id)
        #expect(!h.assertions.system && !h.assertions.display)
        #expect(h.events == [.started, .ended(.stopped)])
    }

    @Test func expiryOnRefresh() {
        let h = Harness()
        h.coordinator.start(.duration(60, from: h.now, source: .menu))
        h.now = t0.addingTimeInterval(61)
        h.coordinator.refresh()
        #expect(h.coordinator.sessions.isEmpty)
        #expect(h.events.last == .ended(.expired))
    }

    @Test func toggleStopsPrimaryThenStartsAgain() {
        let h = Harness()
        let request = SessionRequest(end: .indefinite, source: .hotkey)
        #expect(h.coordinator.toggle(request) != nil)
        #expect(h.coordinator.toggle(request) == nil)
        #expect(h.coordinator.sessions.isEmpty)
    }

    @Test func toggleWithOnlyConditionalSessionsStopsThem() {
        let h = Harness()
        h.coordinator.start(SessionRequest(end: .client(name: "make"), source: .cli))
        #expect(h.coordinator.toggle(SessionRequest(end: .indefinite, source: .hotkey)) == nil)
        #expect(h.coordinator.sessions.isEmpty)
    }

    @Test func lidModeTurnsOnAndOff() async {
        let h = Harness()
        let session = h.coordinator.start(SessionRequest(end: .indefinite, options: .init(lidClosed: true), source: .menu))
        await h.settle()
        #expect(h.lid.enabled)
        #expect(h.coordinator.lidState == .active)
        h.coordinator.stop(id: session.id)
        await h.settle()
        #expect(!h.lid.enabled)
        #expect(h.coordinator.lidState == .idle)
        #expect(h.events.last == .lidReleased)
    }

    @Test func lidUnavailableWithoutHelper() async {
        let h = Harness()
        h.lid.availability = .notInstalled
        h.coordinator.start(SessionRequest(end: .indefinite, options: .init(lidClosed: true), source: .menu))
        await h.settle()
        #expect(h.lid.calls.isEmpty)
        #expect(h.coordinator.lidState == .unavailable(LidAvailability.notInstalled.message))
        #expect(h.assertions.system, "the plain session still keeps the Mac awake")
    }

    @Test func lidFailureIsNotRetriedInALoop() async {
        let h = Harness()
        h.lid.failNext = "denied"
        h.coordinator.start(SessionRequest(end: .indefinite, options: .init(lidClosed: true), source: .menu))
        await h.settle()
        h.coordinator.refresh()
        await h.settle()
        #expect(h.lid.calls == [true])
        #expect(h.events.contains(.lidFailed("denied")))
    }

    @Test func lidPausesOnHeatAndResumes() async {
        let h = Harness()
        h.coordinator.start(SessionRequest(end: .indefinite, options: .init(lidClosed: true), source: .menu))
        await h.settle()
        h.thermal = .serious
        h.coordinator.refresh()
        await h.settle()
        #expect(!h.lid.enabled)
        #expect(h.coordinator.lidState == .paused(.thermal(.serious)))
        #expect(h.coordinator.isAwake)
        h.thermal = .nominal
        h.coordinator.refresh()
        await h.settle()
        #expect(h.lid.enabled)
        #expect(h.events.contains(.lidPaused(.thermal(.serious))))
        #expect(h.events.contains(.lidResumed))
    }

    @Test func batteryFloorEndsAllSessions() {
        let h = Harness()
        h.coordinator.start(SessionRequest(end: .indefinite, source: .menu))
        h.power = PowerSnapshot(hasBattery: true, batteryPercent: 9, onExternalPower: false, isCharging: false)
        h.coordinator.refresh()
        #expect(h.coordinator.sessions.isEmpty)
        #expect(h.events.last == .ended(.safety(.batteryFloor(percent: 9))))
        #expect(!h.assertions.system)
    }

    @Test func triggersStartStopAndRespectManualStop() {
        let h = Harness()
        let rule = TriggerRule(name: "Xcode", conditions: [.appRunning(bundleID: "com.apple.dt.Xcode", name: "Xcode")])
        h.coordinator.triggerRules = [rule]
        #expect(h.coordinator.sessions.isEmpty)

        h.apps = ["com.apple.dt.Xcode"]
        h.coordinator.refresh()
        let session = try! #require(h.coordinator.sessions.first)
        #expect(session.end.triggerRuleID == rule.id)

        h.coordinator.stop(id: session.id)
        h.coordinator.refresh()
        #expect(h.coordinator.sessions.isEmpty, "a trigger session turned off by hand stays off")

        h.apps = []
        h.coordinator.refresh()
        h.apps = ["com.apple.dt.Xcode"]
        h.coordinator.refresh()
        #expect(h.coordinator.sessions.count == 1, "it comes back after the condition resets")

        h.apps = []
        h.coordinator.refresh()
        #expect(h.coordinator.sessions.count == 1, "a short dropout doesn't end it")
        h.now = h.now.addingTimeInterval(11)
        h.coordinator.refresh()
        #expect(h.coordinator.sessions.isEmpty)
        #expect(h.events.last == .ended(.triggerOff))
    }

    @Test func shutdownReleasesEverything() async {
        let h = Harness()
        h.coordinator.start(SessionRequest(end: .indefinite, options: .init(keepDisplayOn: true, lidClosed: true), source: .menu))
        await h.settle()
        await h.coordinator.shutdown()
        #expect(!h.assertions.system)
        #expect(!h.lid.enabled)
    }
}
