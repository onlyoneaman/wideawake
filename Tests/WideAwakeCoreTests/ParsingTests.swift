import Foundation
import Testing
@testable import WideAwakeCore

@Suite struct DurationParserTests {
    @Test(arguments: [
        ("90", 5400.0), ("45s", 45), ("30m", 1800), ("2h", 7200), ("1d", 86400),
        ("1h30m", 5400), ("1h 30m", 5400), ("1:30", 5400), ("0:05", 300), ("1.5h", 5400), (" 2H ", 7200),
    ])
    func parses(_ input: String, _ expected: TimeInterval) throws {
        #expect(try DurationParser.parse(input) == expected)
    }

    @Test(arguments: ["", "abc", "1x", "h", "1:5", "1:75", "10m5", "-5m"])
    func rejects(_ input: String) {
        #expect(throws: DurationParseError.self) { try DurationParser.parse(input) }
    }

    @Test func rejectsZero() {
        #expect(throws: DurationParseError.zero) { try DurationParser.parse("0m") }
    }
}

@Suite struct TimeOfDayParserTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()
    // 2026-12-10 14:00 UTC
    let now = Date(timeIntervalSince1970: 1_796_911_200)

    func hourMinute(_ date: Date?) -> [Int]? {
        date.map { calendar.dateComponents([.day, .hour, .minute], from: $0) }.map { [$0.day!, $0.hour!, $0.minute!] }
    }

    @Test func laterToday() {
        #expect(hourMinute(TimeOfDayParser.nextOccurrence(of: "18:30", after: now, calendar: calendar)) == [10, 18, 30])
        #expect(hourMinute(TimeOfDayParser.nextOccurrence(of: "6:30pm", after: now, calendar: calendar)) == [10, 18, 30])
        #expect(hourMinute(TimeOfDayParser.nextOccurrence(of: "6 PM", after: now, calendar: calendar)) == [10, 18, 0])
    }

    @Test func rollsToTomorrow() {
        #expect(hourMinute(TimeOfDayParser.nextOccurrence(of: "09:00", after: now, calendar: calendar)) == [11, 9, 0])
        #expect(hourMinute(TimeOfDayParser.nextOccurrence(of: "12am", after: now, calendar: calendar)) == [11, 0, 0])
    }

    @Test(arguments: ["18", "25:00", "13pm", "7:5", "noon", ""])
    func rejects(_ input: String) {
        #expect(TimeOfDayParser.nextOccurrence(of: input, after: now, calendar: calendar) == nil)
    }
}

@Suite struct RemainingFormatterTests {
    @Test func formats() {
        #expect(RemainingFormatter.string(for: 0) == "0s")
        #expect(RemainingFormatter.string(for: 44.2) == "45s")
        #expect(RemainingFormatter.string(for: 60) == "1m")
        #expect(RemainingFormatter.string(for: 61) == "2m")
        #expect(RemainingFormatter.string(for: 3600) == "1h")
        #expect(RemainingFormatter.string(for: 7500) == "2h 05m")
        #expect(RemainingFormatter.string(for: 90000) == "1d 1h")
        #expect(RemainingFormatter.compact(for: 7500) == "2:05")
        #expect(RemainingFormatter.compact(for: 600) == "10m")
    }
}

@Suite struct PowerRegistryTests {
    @Test func readsLiveValues() {
        #expect(PowerRegistry.sleepDisabled != nil)
        #expect(PowerRegistry.lidClosingCausesSleep != nil || PowerRegistry.lidClosed == nil, "laptops expose both clamshell keys")
    }
}

@Suite struct CodingTests {
    @Test func requestRoundTrips() throws {
        let requests: [ControlRequest] = [
            .start(SessionRequest(end: .until(Date(timeIntervalSince1970: 1_800_000_000)), options: .init(keepDisplayOn: true, lidClosed: true), source: .cli, label: "build")),
            .hold(SessionRequest(end: .client(name: "make"), source: .cli)),
            .start(SessionRequest(end: .fileActivity(path: "/tmp/x", idleSeconds: 120), source: .menu)),
            .stop(id: UUID()), .stopAll, .extend(seconds: 900), .status,
        ]
        for request in requests {
            let data = try ControlCoding.encoder.encode(request)
            let decoded = try ControlCoding.decoder.decode(ControlRequest.self, from: data)
            #expect(try ControlCoding.encoder.encode(decoded) == data)
        }
    }
}

@Suite struct URLCommandTests {
    func parse(_ string: String) throws -> ControlRequest {
        try URLCommand.parse(URL(string: string)!, now: t0)
    }

    @Test func startVariants() throws {
        guard case .start(let timed) = try parse("wideawake://on?duration=2h&display=1&lid=true&label=Render") else { Issue.record("not start"); return }
        #expect(timed.end == .until(t0.addingTimeInterval(7200)))
        #expect(timed.options == SessionOptions(keepDisplayOn: true, lidClosed: true))
        #expect(timed.label == "Render")
        #expect(timed.source == .url)

        guard case .start(let app) = try parse("wideawake://on?app=com.apple.dt.Xcode") else { Issue.record("not start"); return }
        #expect(app.end == .app(bundleID: "com.apple.dt.Xcode", name: "com.apple.dt.Xcode"))

        guard case .start(let forever) = try parse("wideawake://start") else { Issue.record("not start"); return }
        #expect(forever.end == .indefinite)
        #expect(forever.options == SessionOptions())
    }

    @Test func otherActions() throws {
        guard case .stopPrimary = try parse("wideawake://off") else { Issue.record("off"); return }
        guard case .stopAll = try parse("wideawake://off?all=1") else { Issue.record("off all"); return }
        guard case .extend(let seconds) = try parse("wideawake://extend?duration=15m") else { Issue.record("extend"); return }
        #expect(seconds == 900)
        guard case .toggle = try parse("WIDEAWAKE://Toggle") else { Issue.record("toggle"); return }
    }

    @Test func errors() throws {
        #expect(throws: URLCommandError.wrongScheme) { try parse("https://on") }
        #expect(throws: URLCommandError.unknownAction("explode")) { try parse("wideawake://explode") }
        #expect(throws: URLCommandError.badValue("duration", "soon")) { try parse("wideawake://on?duration=soon") }
        #expect(throws: URLCommandError.badValue("display", "maybe")) { try parse("wideawake://on?display=maybe") }
        #expect(throws: URLCommandError.badValue("id", "x")) { try parse("wideawake://off?id=x") }
        #expect(throws: URLCommandError.badValue("app", "x y")) { try parse("wideawake://on?app=x%20y") }
        #expect(throws: URLCommandError.badValue("app", "nodots")) { try parse("wideawake://on?app=nodots") }
        guard case .start(let spoof) = try parse("wideawake://on?app=com.apple.dt.Xcode&name=Bank") else { Issue.record("not start"); return }
        #expect(spoof.end == .app(bundleID: "com.apple.dt.Xcode", name: "com.apple.dt.Xcode"), "a name from the link is ignored")
    }
}

@Suite struct LidStrippingTests {
    @Test func stripsOnlyLid() throws {
        let request = try URLCommand.parse(URL(string: "wideawake://on?display=1&lid=1")!, now: t0).withoutLidClosed()
        guard case .start(let session) = request else { Issue.record("not start"); return }
        #expect(session.options == SessionOptions(keepDisplayOn: true, lidClosed: false))
        guard case .stopAll = ControlRequest.stopAll.withoutLidClosed() else { Issue.record("changed"); return }
    }
}

@Suite struct HotKeyParsingTests {
    @Test func parses() throws {
        let combo = try #require(HotKeyCombo.parse("ctrl+opt+cmd+a"))
        #expect(combo.keyCode == 0)
        #expect(combo.carbonModifiers == HotKeyCombo.control | HotKeyCombo.option | HotKeyCombo.command)
        #expect(combo.display == "⌃⌥⌘A")
        #expect(HotKeyCombo.parse("⌘⇧F5")?.keyCode == 96)
        #expect(HotKeyCombo.parse("shift+a") == nil, "needs ctrl, opt or cmd")
        #expect(HotKeyCombo.parse("cmd+a+b") == nil)
        #expect(HotKeyCombo.parse("cmd+§") == nil)
    }
}

@Suite struct SettingsDecodingTests {
    @Test func olderSettingsLockOnLidClose() throws {
        let settings = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"lidClosedByDefault": true}"#.utf8))
        #expect(settings.lidClosedByDefault)
        #expect(settings.lockWhenLidCloses)
    }
}

@Suite struct LidStateCodingTests {
    @Test func unavailableReasonSurvivesTheSocket() throws {
        for state in [LidState.unavailable(.helper(.failed("denied"))), .unavailable(.turningOn), .unavailable(.helper(.needsApproval))] {
            let data = try ControlCoding.encoder.encode(state)
            #expect(try ControlCoding.decoder.decode(LidState.self, from: data) == state)
        }
        #expect(LidState.unavailable(.helper(.failed("denied"))).description == "denied")
    }
}

@Suite struct EndActionTests {
    @Test func onlyEndingsTheSessionReachedRunTheAction() {
        #expect(EndReason.expired.runsEndAction)
        #expect(EndReason.clientDisconnected.runsEndAction)
        #expect(!EndReason.stopped.runsEndAction)
        #expect(!EndReason.replaced.runsEndAction)
        #expect(!EndReason.safety(.batteryFloor(percent: 10)).runsEndAction)
    }

    @Test func linksMaySleepOrLockButNotShutDown() throws {
        guard case .start(let request) = try URLCommand.parse(URL(string: "wideawake://on?duration=1h&then=sleep")!) else { Issue.record("not a start"); return }
        #expect(request.options.then == .sleep)
        #expect(throws: URLCommandError.badValue("then", "shutdown")) { try URLCommand.parse(URL(string: "wideawake://on?then=shutdown")!) }
    }

    @Test func sessionsSavedBeforeEndActionsStillLoad() throws {
        let options = try JSONDecoder().decode(SessionOptions.self, from: Data(#"{"keepDisplayOn": true, "lidClosed": false}"#.utf8))
        #expect(options == SessionOptions(keepDisplayOn: true))
        #expect(try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8)).keepDrivesAwake == false)
    }
}
