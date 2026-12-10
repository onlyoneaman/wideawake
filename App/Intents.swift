import AppIntents
import PilotCore

struct KeepAwakeIntent: AppIntent {
    static let title: LocalizedStringResource = "Keep Mac Awake"
    static let description = IntentDescription("Keeps the Mac awake for a while, or until turned off.")
    static let openAppWhenRun = false

    @Parameter(title: "Minutes", description: "Leave empty to stay awake until turned off.", inclusiveRange: (1, 10080))
    var minutes: Int?

    @Parameter(title: "Keep Screen On", default: false)
    var keepScreenOn: Bool

    @Parameter(title: "Lid Closed", description: "Stay awake with the lid closed. Needs the lid helper.", default: false)
    var lidClosed: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("Keep Mac awake for \(\.$minutes) minutes") {
            \.$keepScreenOn
            \.$lidClosed
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let model = AppModel.shared else { throw PilotIntentError.notReady }
        let options = SessionOptions(keepDisplayOn: keepScreenOn, lidClosed: lidClosed)
        let request: SessionRequest = if let minutes {
            .duration(TimeInterval(minutes * 60), options: options, source: .shortcut)
        } else {
            SessionRequest(end: .indefinite, options: options, source: .shortcut)
        }
        let session = model.coordinator.start(request)
        return .result(dialog: "Awake. \(session.summary).")
    }
}

struct LetSleepIntent: AppIntent {
    static let title: LocalizedStringResource = "Let Mac Sleep"
    static let description = IntentDescription("Ends Pilot Light sessions so the Mac can sleep normally.")
    static let openAppWhenRun = false

    @Parameter(title: "End All Sessions", description: "Also end sessions started by commands, apps and triggers.", default: false)
    var all: Bool

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let model = AppModel.shared else { throw PilotIntentError.notReady }
        if all { model.coordinator.stopAll() } else { model.coordinator.stopPrimary() }
        return .result()
    }
}

struct IsAwakeIntent: AppIntent {
    static let title: LocalizedStringResource = "Is Mac Kept Awake"
    static let description = IntentDescription("Returns whether any Pilot Light session is keeping the Mac awake.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        guard let model = AppModel.shared else { throw PilotIntentError.notReady }
        return .result(value: model.coordinator.isAwake)
    }
}

enum PilotIntentError: Error, CustomLocalizedStringResourceConvertible {
    case notReady
    var localizedStringResource: LocalizedStringResource { "Pilot Light is still starting. Try again in a moment." }
}

struct PilotLightShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: KeepAwakeIntent(), phrases: ["Keep my Mac awake with \(.applicationName)"], shortTitle: "Keep Awake", systemImageName: "flame.fill")
        AppShortcut(intent: LetSleepIntent(), phrases: ["Let my Mac sleep with \(.applicationName)"], shortTitle: "Let Sleep", systemImageName: "moon.zzz")
    }
}
