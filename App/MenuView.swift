import AppKit
import WideAwakeCore
import SwiftUI

struct MenuView: View {
    let model: AppModel
    let openSettings: (SettingsTab?) -> Void
    let openDiagnostics: () -> Void
    let close: () -> Void

    @State private var showingUntil = false
    @State private var copiedGuide = false
    @State private var untilDate = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()

    private var coordinator: Coordinator { model.coordinator }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Wide Awake").font(.system(size: 15, weight: .bold))
                Spacer()
                Text(powerText).font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
            .padding(.horizontal, 8)
            TilesRow(model: model, openLidSettings: { openSettings(.lid) })
            Divider()
            durations
            if let primary = coordinator.primary, primary.end.deadline != nil {
                ExtendRow(model: model)
            }
            if EndActionRunner.isAvailable { thenMenu }
            if showsSessionList {
                Divider()
                SessionList(model: model).padding(.horizontal, 8)
            }
            if NoticeView.hasContent(model) {
                NoticeView(model: model).padding(.horizontal, 8)
            }
            Divider()
            VStack(spacing: 0) {
                whileMenu
                Button("What's Keeping My Mac Awake…", action: openDiagnostics).buttonStyle(MenuRowStyle())
                Button(copiedGuide ? "Copied" : "Copy Instructions for AI Agents", action: copyAgentGuide)
                    .buttonStyle(MenuRowStyle())
                    .help("Copies a short guide your AI agent can follow to keep the Mac awake during long tasks")
            }
            Divider()
            VStack(spacing: 0) {
                Button("Settings…") { openSettings(nil) }
                    .buttonStyle(MenuRowStyle(shortcut: "⌘,"))
                    .keyboardShortcut(",", modifiers: .command)
                Button("About Wide Awake") { openSettings(.about) }.buttonStyle(MenuRowStyle())
            }
            Divider()
            Button("Quit", action: model.quit)
                .buttonStyle(MenuRowStyle(shortcut: "⌘Q"))
                .keyboardShortcut("q", modifiers: .command)
        }
        .padding(12)
        .frame(width: 300)
    }

    private func copyAgentGuide() {
        AgentGuideCopy.toPasteboard()
        copiedGuide = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            copiedGuide = false
        }
    }

    private var powerText: String {
        let power = coordinator.power
        var parts: [String] = []
        if power.hasBattery, let percent = power.batteryPercent {
            parts.append(power.onExternalPower
                ? (power.isCharging ? String(localized: "\(Localized.percent(percent)) charging") : String(localized: "\(Localized.percent(percent)) plugged in"))
                : Localized.percent(percent))
        }
        if coordinator.thermal >= .serious { parts.append(coordinator.thermal.description) }
        return parts.joined(separator: " · ")
    }

    private var showsSessionList: Bool {
        coordinator.sessions.count > 1 || coordinator.sessions.contains { !SessionEngine.isPrimary($0.request) }
    }

    private var durations: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Keep awake for").font(.caption.weight(.medium)).foregroundStyle(.secondary).padding(.horizontal, 8)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(model.settings.presets, id: \.self) { minutes in
                    Button(PresetFormatter.spoken(minutes)) { model.start(minutes: minutes) }
                        .buttonStyle(ChipStyle())
                        .help("Stay awake for \(PresetFormatter.spoken(minutes))")
                }
                Button { model.startIndefinite() } label: { Image(systemName: "infinity") }
                    .buttonStyle(ChipStyle())
                    .help("Stay awake until you turn it off")
                    .accessibilityLabel("Until turned off")
                Button("Until…") { withAnimation(.snappy) { showingUntil.toggle() } }
                    .buttonStyle(ChipStyle(selected: showingUntil))
                    .help("Stay awake until a time of day")
            }
            if showingUntil {
                HStack {
                    DatePicker("Until", selection: $untilDate, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .datePickerStyle(.field)
                    Spacer()
                    Button("Start") {
                        model.start(until: nextOccurrence(of: untilDate))
                        showingUntil = false
                    }
                    .keyboardShortcut(.defaultAction)
                }
                .transition(.opacity)
            }
        }
    }

    private var thenMenu: some View {
        Menu {
            Picker("When It Ends", selection: Binding(get: { model.currentThen }, set: { model.setThen($0) })) {
                Text("Do Nothing").tag(EndAction?.none)
                ForEach(EndAction.allCases) { Text($0.title).tag(EndAction?.some($0)) }
            }
            .pickerStyle(.inline)
        } label: {
            HStack {
                Text("When It Ends")
                Spacer()
                Text(model.currentThen?.title ?? String(localized: "Do Nothing")).foregroundStyle(.secondary)
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .font(.system(size: 13))
            .padding(.horizontal, 8)
            .frame(height: 26)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .help("What the Mac does when this session ends by itself and nothing else keeps it awake")
    }

    private var whileMenu: some View {
        Menu {
            Section("While an app is open") {
                ForEach(AppModel.userApps(), id: \.processIdentifier) { app in
                    Button {
                        model.start(whileAppIsOpen: app)
                    } label: {
                        if let icon = app.icon {
                            Image(nsImage: Self.menuIcon(icon))
                        }
                        Text(app.localizedName ?? app.bundleIdentifier ?? String(localized: "App"))
                    }
                }
            }
            Section("Until it finishes") {
                Button("A Download or File…") { chooseFile() }
            }
        } label: {
            HStack {
                Text("Keep Awake While")
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .font(.system(size: 13))
            .padding(.horizontal, 8)
            .frame(height: 26)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
    }

    private func chooseFile() {
        close()
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        panel.message = String(localized: "Your Mac stays awake until this stops changing for 2 minutes.")
        panel.prompt = String(localized: "Watch")
        NSApp.activate()
        if panel.runModal() == .OK, let url = panel.url {
            model.start(watching: url)
        }
    }

    private func nextOccurrence(of time: Date) -> Date {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: time)
        return Calendar.current.nextDate(after: Date(), matching: parts, matchingPolicy: .nextTime) ?? time
    }

    static func menuIcon(_ image: NSImage) -> NSImage {
        let size = NSSize(width: 16, height: 16)
        let resized = NSImage(size: size)
        resized.lockFocus()
        image.draw(in: NSRect(origin: .zero, size: size))
        resized.unlockFocus()
        return resized
    }
}

enum PresetFormatter {
    static func label(_ minutes: Int) -> String {
        minutes < 60 ? "\(minutes)m" : (minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h\(minutes % 60)m")
    }

    static func spoken(_ minutes: Int) -> String {
        Localized.duration(TimeInterval(minutes * 60))
    }
}

struct ChipStyle: ButtonStyle {
    var selected = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.medium).monospacedDigit())
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.25) : Color.primary.opacity(configuration.isPressed ? 0.16 : 0.07))
            )
            .contentShape(Rectangle())
    }
}
