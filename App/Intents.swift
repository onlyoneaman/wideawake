import AppIntents
import PilotCore

enum AwakeDuration: String, AppEnum {
    case fifteenMinutes, thirtyMinutes, oneHour, twoHours, fourHours, eightHours, untilTurnedOff

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Duration"
    static let caseDisplayRepresentations: [AwakeDuration: DisplayRepresentation] = [
        .fifteenMinutes: "15 minutes", .thirtyMinutes: "30 minutes", .oneHour: "an hour", .twoHours: "2 hours",
        .fourHours: "4 hours", .eightHours: "8 hours", .untilTurnedOff: "until turned off",
    ]

    var seconds: TimeInterval? {
        switch self {
        case .fifteenMinutes: 900
        case .thirtyMinutes: 1800
        case .oneHour: 3600
        case .twoHours: 7200
        case .fourHours: 14400
        case .eightHours: 28800
        case .untilTurnedOff: nil
        }
    }
}

@MainActor
private func model() throws -> AppModel {
    guard let model = AppModel.shared else { throw PilotIntentError.notReady }
    return model
}

struct KeepAwakeIntent: AppIntent {
    static let title: LocalizedStringResource = "Keep Mac Awake"
    static let description = IntentDescription("Keeps the Mac from sleeping for a while, or until you turn it off.", categoryName: "Sessions", searchKeywords: ["keep awake", "stay awake", "prevent sleep", "no sleep", "caffeine", "caffeinate", "insomnia", "coffee"])
    static let openAppWhenRun = false

    @Parameter(title: "Duration", default: .untilTurnedOff)
    var duration: AwakeDuration

    @Parameter(title: "Keep Screen On", default: false)
    var keepScreenOn: Bool

    @Parameter(title: "Lid Closed", description: "Stay awake with the lid closed. Direct download only.", default: false)
    var lidClosed: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("Keep Mac awake for \(\.$duration)") {
            \.$keepScreenOn
            \.$lidClosed
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = try model()
        let options = SessionOptions(keepDisplayOn: keepScreenOn, lidClosed: lidClosed && model.lidHelper != nil)
        let request: SessionRequest = if let seconds = duration.seconds {
            .duration(seconds, options: options, source: .shortcut)
        } else {
            SessionRequest(end: .indefinite, options: options, source: .shortcut)
        }
        let session = model.coordinator.start(request)
        if let remaining = session.remaining(at: Date()) {
            return .result(dialog: "Your Mac will stay awake for \(RemainingFormatter.string(for: remaining)).")
        }
        return .result(dialog: "Your Mac will stay awake until you turn it off.")
    }
}

struct KeepAwakeUntilIntent: AppIntent {
    static let title: LocalizedStringResource = "Keep Mac Awake Until"
    static let description = IntentDescription("Keeps the Mac awake until a time of day.", categoryName: "Sessions", searchKeywords: ["keep awake", "stay awake", "prevent sleep", "no sleep", "caffeine", "caffeinate", "insomnia", "coffee"])
    static let openAppWhenRun = false

    @Parameter(title: "Time", kind: .time)
    var time: Date

    @Parameter(title: "Keep Screen On", default: false)
    var keepScreenOn: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("Keep Mac awake until \(\.$time)") { \.$keepScreenOn }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
        let end = Calendar.current.nextDate(after: Date(), matching: parts, matchingPolicy: .nextTime) ?? time
        try model().coordinator.start(SessionRequest(end: .until(end), options: SessionOptions(keepDisplayOn: keepScreenOn), source: .shortcut))
        return .result(dialog: "Your Mac will stay awake until \(end.formatted(date: .omitted, time: .shortened)).")
    }
}

struct ToggleAwakeIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Keep Awake"
    static let description = IntentDescription("Turns Pilot Light on until you turn it off, or turns it off if it's on.", categoryName: "Sessions", searchKeywords: ["keep awake", "stay awake", "prevent sleep", "no sleep", "caffeine", "caffeinate", "insomnia", "coffee"])
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = try model()
        model.toggleMain()
        return .result(dialog: model.coordinator.isAwake ? "Your Mac will stay awake." : "Your Mac can sleep again.")
    }
}

struct AddTimeIntent: AppIntent {
    static let title: LocalizedStringResource = "Add Time"
    static let description = IntentDescription("Adds time to the running timed session.", categoryName: "Sessions", searchKeywords: ["keep awake", "stay awake", "prevent sleep", "no sleep", "caffeine", "caffeinate", "insomnia", "coffee"])
    static let openAppWhenRun = false

    @Parameter(title: "Minutes", default: 30, inclusiveRange: (1, 1440))
    var minutes: Int

    static var parameterSummary: some ParameterSummary { Summary("Add \(\.$minutes) minutes") }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = try model()
        guard model.coordinator.primary?.end.deadline != nil,
              let session = model.coordinator.extendPrimary(by: TimeInterval(minutes * 60)),
              let remaining = session.remaining(at: Date())
        else { return .result(dialog: "There's no timed session to add time to.") }
        return .result(dialog: "\(RemainingFormatter.string(for: remaining)) left.")
    }
}

struct LetSleepIntent: AppIntent {
    static let title: LocalizedStringResource = "Let Mac Sleep"
    static let description = IntentDescription("Turns Pilot Light off so the Mac sleeps on its usual schedule.", categoryName: "Sessions", searchKeywords: ["keep awake", "stay awake", "prevent sleep", "no sleep", "caffeine", "caffeinate", "insomnia", "coffee"])
    static let openAppWhenRun = false

    @Parameter(title: "End All Sessions", description: "Also end sessions started by Terminal commands, apps and triggers.", default: false)
    var all: Bool

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let model = try model()
        if all { model.coordinator.stopAll() } else { model.coordinator.stopPrimary() }
        return .result(dialog: model.coordinator.isAwake ? "Other sessions are still keeping your Mac awake." : "Your Mac can sleep again.")
    }
}

struct AwakeStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "Is Mac Kept Awake"
    static let description = IntentDescription("Tells you whether Pilot Light is keeping the Mac awake, and for how long.", categoryName: "Status", searchKeywords: ["keep awake", "stay awake", "prevent sleep", "no sleep", "caffeine", "caffeinate", "insomnia", "coffee"])
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
        let coordinator = try model().coordinator
        guard let session = coordinator.primary ?? coordinator.sessions.first else {
            return .result(value: false, dialog: "No. Your Mac sleeps on its usual schedule.")
        }
        if let remaining = session.remaining(at: Date()) {
            return .result(value: true, dialog: "Yes, for \(RemainingFormatter.string(for: remaining)) more.")
        }
        return .result(value: true, dialog: "Yes. \(session.summary).")
    }
}

struct ShowSleepActivityIntent: AppIntent {
    static let title: LocalizedStringResource = "What's Keeping My Mac Awake"
    static let description = IntentDescription("Shows every app that is keeping the Mac or its screen awake.", categoryName: "Status", searchKeywords: ["won't sleep", "not sleeping", "sleep problems", "insomnia", "prevent sleep"])
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        try model().openUI(.diagnostics)
        return .result()
    }
}

/// Lets a Focus (Work, Do Not Disturb, a custom one) keep the Mac awake while it's on.
struct PilotLightFocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "Keep Mac Awake"
    static let description: IntentDescription? = "Keeps the Mac awake while this Focus is on."

    @Parameter(title: "Keep Mac Awake", default: true)
    var keepAwake: Bool

    @Parameter(title: "Keep Screen On", default: false)
    var keepScreenOn: Bool

    var displayRepresentation: DisplayRepresentation {
        guard keepAwake else { return "Off" }
        return DisplayRepresentation(title: keepScreenOn ? "Mac and screen stay awake" : "Mac stays awake")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        try model().setFocusSession(active: keepAwake, keepScreenOn: keepScreenOn)
        return .result()
    }
}

enum PilotIntentError: Error, CustomLocalizedStringResourceConvertible {
    case notReady
    var localizedStringResource: LocalizedStringResource { "Pilot Light is still starting. Try again in a moment." }
}

struct PilotLightShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: KeepAwakeIntent(), phrases: [
            "Keep my Mac awake with \(.applicationName)",
            "Keep my Mac awake for \(\.$duration) with \(.applicationName)",
            "Turn on \(.applicationName)",
            "Start \(.applicationName) for \(\.$duration)",
        ], shortTitle: "Keep Awake", systemImageName: "flame.fill")
        AppShortcut(intent: LetSleepIntent(), phrases: [
            "Let my Mac sleep with \(.applicationName)",
            "Turn off \(.applicationName)",
        ], shortTitle: "Let Sleep", systemImageName: "moon.zzz")
        AppShortcut(intent: ToggleAwakeIntent(), phrases: ["Toggle \(.applicationName)"], shortTitle: "Toggle", systemImageName: "flame")
        AppShortcut(intent: AddTimeIntent(), phrases: ["Add time to \(.applicationName)"], shortTitle: "Add Time", systemImageName: "plus.circle")
        AppShortcut(intent: AwakeStatusIntent(), phrases: ["Is \(.applicationName) on", "How long is \(.applicationName) on"], shortTitle: "Status", systemImageName: "timer")
        AppShortcut(intent: ShowSleepActivityIntent(), phrases: ["What's keeping my Mac awake in \(.applicationName)"], shortTitle: "Sleep Activity", systemImageName: "list.bullet")
    }
}
