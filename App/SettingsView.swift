import WideAwakeCore
import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general, lid, triggers, automation, about
    var id: String { rawValue }
}

@MainActor
@Observable
final class SettingsRouter {
    var tab: SettingsTab = .general
}

struct SettingsView: View {
    let model: AppModel
    @Bindable var router: SettingsRouter

    var body: some View {
        TabView(selection: $router.tab) {
            GeneralSettings(model: model)
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(SettingsTab.general)
            if let helper = model.lidHelper {
                LidSettings(model: model, helper: helper)
                    .tabItem { Label("Lid Closed", systemImage: "laptopcomputer") }
                    .tag(SettingsTab.lid)
            }
            TriggerSettings(model: model)
                .tabItem { Label("Triggers", systemImage: "bolt") }
                .tag(SettingsTab.triggers)
            AutomationSettings(model: model)
                .tabItem { Label("Automation", systemImage: "terminal") }
                .tag(SettingsTab.automation)
            AboutView(model: model)
                .tabItem { Label("About", systemImage: "info.circle") }
                .tag(SettingsTab.about)
        }
        .frame(width: 580, height: 640)
    }
}

/// Binds a key path of the model's settings, saving on every change.
@MainActor
func setting<T>(_ model: AppModel, _ keyPath: WritableKeyPath<AppSettings, T>) -> Binding<T> {
    Binding(get: { model.settings[keyPath: keyPath] }, set: { model.settings[keyPath: keyPath] = $0 })
}

struct GeneralSettings: View {
    let model: AppModel
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        Form {
            if !model.coordinator.managedPolicy.isEmpty {
                Section {
                    Label(managedNote, systemImage: "building.2")
                        .font(.callout)
                }
            }
            Section {
                Toggle("Open at login", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
                Picker("Clicking the menu bar icon", selection: setting(model, \.clickBehavior)) {
                    ForEach(ClickBehavior.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Show time left next to the icon", isOn: setting(model, \.showCountdown))
                LabeledContent("Keyboard shortcut") {
                    HStack {
                        Button(recording ? String(localized: "Press Keys…") : (model.settings.hotKey?.display ?? String(localized: "Record Shortcut"))) { startRecording() }
                        if model.settings.hotKey != nil {
                            Button("Clear") { model.settings.hotKey = nil }
                        }
                    }
                }
            }
            Section("New sessions") {
                if model.coordinator.managedPolicy.allowKeepScreenOn {
                    Toggle("Keep the screen on by default", isOn: setting(model, \.keepDisplayOnByDefault))
                }
                if model.lidHelper != nil, model.coordinator.managedPolicy.allowLidClosedMode {
                    Toggle("Stay awake with the lid closed by default", isOn: setting(model, \.lidClosedByDefault))
                }
                LabeledContent("Durations in the menu") {
                    PresetEditor(presets: setting(model, \.presets))
                }
            }
            #if !APP_STORE
            Section("Drives") {
                Toggle("Keep external drives awake during sessions", isOn: setting(model, \.keepDrivesAwake))
                Text("Writes a tiny hidden file to each external and network drive once a minute, so they don't spin down or disconnect. The file is removed when the session ends.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            #endif
            Section("When the screen locks") {
                Picker("While locked", selection: setting(model, \.lockBehavior)) {
                    ForEach(LockBehavior.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
            }
            Section("Safety") {
                PercentPicker(title: "Turn off when battery reaches", selection: setting(model, \.safety.batteryFloorPercent), choices: [5, 10, 15, 20, 30])
                Text("Stops a forgotten session from running the battery flat.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Toggle("Resume sessions after a restart", isOn: setting(model, \.restoreSessions))
                Toggle("Notify me when a session ends on its own", isOn: setting(model, \.notifyWhenSessionsEndOnTheirOwn))
            }
        }
        .formStyle(.grouped)
        .onAppear { model.refreshLaunchAtLogin() }
        .onDisappear(perform: stopRecording)
    }

    private var managedNote: String {
        let policy = model.coordinator.managedPolicy
        var parts: [String] = []
        if let minutes = policy.maxSessionMinutes { parts.append(String(localized: "sessions last at most \(Localized.duration(TimeInterval(minutes * 60)))")) }
        if !policy.allowLidClosedMode { parts.append(String(localized: "lid-closed mode is off")) }
        if !policy.allowKeepScreenOn { parts.append(String(localized: "the screen can't be kept on")) }
        return String(localized: "Your organization manages some settings: \(parts.formatted(.list(type: .and))).", comment: "The value is a list of clauses such as “sessions last at most 2h”")
    }

    private func startRecording() {
        stopRecording()
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                stopRecording()
                return nil
            }
            if let combo = HotKey.combo(from: event) {
                model.settings.hotKey = combo
                stopRecording()
                return nil
            }
            return nil
        }
    }

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = false
    }
}

struct PresetEditor: View {
    @Binding var presets: [Int]
    @State private var text = ""

    var body: some View {
        TextField("Durations", text: $text, prompt: Text(verbatim: "15m 30m 1h 2h"))
            .labelsHidden()
            .multilineTextAlignment(.trailing)
            .frame(width: 190)
            .onAppear { text = presets.map(PresetFormatter.label).joined(separator: " ") }
            .onSubmit(apply)
            .help("Up to 8 durations separated by spaces, like 15m 30m 1h 2h 4h")
    }

    private func apply() {
        let parsed = text.split(separator: " ").compactMap { try? DurationParser.parse(String($0)) }.map { Int($0 / 60) }.filter { $0 > 0 }
        let unique = Array(NSOrderedSet(array: parsed).array as? [Int] ?? []).prefix(8)
        if !unique.isEmpty { presets = Array(unique) }
        text = presets.map(PresetFormatter.label).joined(separator: " ")
    }
}

struct PercentPicker: View {
    let title: LocalizedStringKey
    @Binding var selection: Int
    let choices: [Int]

    var body: some View {
        Picker(title, selection: $selection) {
            Text("Never").tag(0)
            ForEach(choices, id: \.self) { Text(Localized.percent($0)).tag($0) }
        }
    }
}
