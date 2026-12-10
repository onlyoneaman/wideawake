import AppKit
import WideAwakeCore
import SwiftUI

struct HeaderView: View {
    let model: AppModel
    private var coordinator: Coordinator { model.coordinator }

    var body: some View {
        let awake = coordinator.isAwake
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(awake ? AnyShapeStyle(Color.orange.gradient) : AnyShapeStyle(Color.primary.opacity(0.08)))
                Image(systemName: coordinator.lidState == .active ? "eye.circle.fill" : (awake ? "eye.fill" : "eye.half.closed"))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(awake ? Color.white : Color.secondary)
            }
            .frame(width: 38, height: 38)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(subtitle(at: context.date))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            Toggle("Keep awake", isOn: Binding(get: { awake }, set: { _ in model.toggleMain() }))
                .toggleStyle(.switch)
                .labelsHidden()
                .help(awake ? "Turn off and let the Mac sleep normally" : "Stay awake until turned off")
        }
    }

    private var title: String {
        guard coordinator.isAwake else { return "Sleeping normally" }
        if coordinator.lidState == .active { return "Awake, even with the lid closed" }
        return coordinator.policy.keepDisplayOn ? "Awake, screen on" : "Awake"
    }

    private func subtitle(at now: Date) -> String {
        guard let session = coordinator.primary ?? coordinator.sessions.first else {
            return "Your Mac sleeps on its usual schedule."
        }
        if let remaining = session.remaining(at: now), let deadline = session.end.deadline {
            return "\(RemainingFormatter.string(for: remaining)) left, until \(deadline.formatted(date: .omitted, time: .shortened))"
        }
        return session.summary
    }
}

struct ExtendRow: View {
    let model: AppModel

    var body: some View {
        HStack(spacing: 6) {
            Text("Add").font(.subheadline).foregroundStyle(.secondary)
            ForEach([15, 30, 60], id: \.self) { minutes in
                Button("+\(PresetFormatter.label(minutes))") { model.coordinator.extendPrimary(by: TimeInterval(minutes * 60)) }
                    .buttonStyle(ChipStyle())
            }
        }
    }
}

struct OptionsSection: View {
    let model: AppModel
    let openLidSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            OptionRow(title: "Keep the screen on", symbol: "display",
                      isOn: Binding(get: { model.nextOptions.keepDisplayOn }, set: { model.setKeepDisplayOn($0) }))

            if let helper = model.lidHelper {
                OptionRow(title: "Stay awake with the lid closed", symbol: "laptopcomputer",
                          isOn: Binding(get: { model.nextOptions.lidClosed }, set: { model.setLidClosed($0) }))

                if model.nextOptions.lidClosed, helper.availability != .ready {
                    HStack(alignment: .firstTextBaseline) {
                        Text(helper.availability == .needsApproval ? "Allow the helper in Login Items to finish." : "Needs a one-time setup.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Set Up…", action: openLidSettings)
                            .controlSize(.small)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct OptionRow: View {
    let title: String
    let symbol: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .frame(width: 18)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title)
            Spacer(minLength: 8)
            Toggle(title, isOn: $isOn)
                .toggleStyle(.switch)
                .controlSize(.mini)
                .labelsHidden()
        }
    }
}

struct SessionList: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Sessions").font(.subheadline).foregroundStyle(.secondary)
            ForEach(model.coordinator.sessions) { session in
                SessionRow(session: session) { model.coordinator.stop(id: session.id) }
            }
        }
    }
}

struct SessionRow: View {
    let session: Session
    let stop: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            if let appIcon {
                Image(nsImage: appIcon).resizable().frame(width: 18, height: 18)
            } else {
                Image(systemName: icon)
                    .frame(width: 18)
                    .foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(session.summary).lineLimit(1).truncationMode(.middle)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(detail(at: context.date)).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            Spacer(minLength: 4)
            if session.options.keepDisplayOn { Image(systemName: "display").font(.caption).foregroundStyle(.secondary).help("Keeps the screen on") }
            if session.options.lidClosed { Image(systemName: "laptopcomputer").font(.caption).foregroundStyle(.secondary).help("Lid-closed mode") }
            Button(action: stop) {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("End this session")
            .accessibilityLabel("End \(session.summary)")
        }
        .font(.callout)
    }

    private var appIcon: NSImage? {
        guard case .app(let bundleID, _) = session.end,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }

    private var icon: String {
        switch session.end {
        case .indefinite: "infinity"
        case .until: "timer"
        case .client: "terminal"
        case .app: "app"
        case .fileActivity: "arrow.down.circle"
        case .trigger: "bolt"
        }
    }

    private func detail(at now: Date) -> String {
        var parts: [String] = []
        if let remaining = session.remaining(at: now) { parts.append("\(RemainingFormatter.string(for: remaining)) left") }
        parts.append("since \(session.startedAt.formatted(date: .omitted, time: .shortened))")
        if session.request.source == .cli { parts.append("from Terminal") }
        return parts.joined(separator: " · ")
    }
}

struct NoticeView: View {
    let model: AppModel

    var body: some View {
        let coordinator = model.coordinator
        VStack(alignment: .leading, spacing: 6) {
            switch coordinator.lidState {
            case .paused(let reason):
                notice(reason.description + ". Closing the lid will put the Mac to sleep.", symbol: "pause.circle")
            case .unavailable(let message) where model.lidHelper?.availability == .ready:
                notice(message, symbol: "exclamationmark.triangle")
            default:
                EmptyView()
            }
            if let error = coordinator.lastError {
                notice(error, symbol: "exclamationmark.triangle")
            }
        }
    }

    private func notice(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption)
            .foregroundStyle(.orange)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct FooterView: View {
    let model: AppModel
    let openSettings: () -> Void
    let openDiagnostics: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(powerText).font(.caption).foregroundStyle(.secondary).monospacedDigit()
            Spacer()
            Button(action: openDiagnostics) { Image(systemName: "questionmark.circle") }
                .help("What's keeping your Mac awake?")
                .accessibilityLabel("What's keeping your Mac awake?")
            Button(action: openSettings) { Image(systemName: "gearshape") }
                .help("Settings")
                .accessibilityLabel("Settings")
                .keyboardShortcut(",", modifiers: .command)
            Button(action: model.quit) { Image(systemName: "power") }
                .help("Quit Wide Awake")
                .accessibilityLabel("Quit Wide Awake")
                .keyboardShortcut("q", modifiers: .command)
        }
        .buttonStyle(.borderless)
        .imageScale(.large)
    }

    private var powerText: String {
        let power = model.coordinator.power
        var parts: [String] = []
        if power.hasBattery, let percent = power.batteryPercent {
            parts.append("\(percent)%" + (power.onExternalPower ? (power.isCharging ? ", charging" : ", plugged in") : " battery"))
        } else {
            parts.append("On power")
        }
        if model.coordinator.thermal >= .fair { parts.append("running \(model.coordinator.thermal.description)") }
        if power.lowPowerMode { parts.append("Low Power Mode") }
        return parts.joined(separator: " · ")
    }
}
