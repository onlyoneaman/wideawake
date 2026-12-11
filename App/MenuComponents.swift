import AppKit
import WideAwakeCore
import SwiftUI

struct ExtendRow: View {
    let model: AppModel

    var body: some View {
        HStack(spacing: 6) {
            Text("Add").font(.caption.weight(.medium)).foregroundStyle(.secondary).padding(.leading, 8)
            ForEach([15, 30, 60], id: \.self) { minutes in
                Button("+" + PresetFormatter.spoken(minutes)) { model.coordinator.extendPrimary(by: TimeInterval(minutes * 60)) }
                    .buttonStyle(ChipStyle())
            }
        }
    }
}

struct SessionList: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Sessions").font(.caption.weight(.medium)).foregroundStyle(.secondary)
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
        if let remaining = session.remaining(at: now) {
            parts.append(String(localized: "\(Localized.duration(remaining)) left"))
        } else {
            parts.append(String(localized: "since \(session.startedAt.formatted(date: .omitted, time: .shortened))"))
        }
        if session.request.source == .cli { parts.append(String(localized: "from Terminal")) }
        if session.request.source == .agent { parts.append(String(localized: "from an AI agent")) }
        return parts.joined(separator: " · ")
    }
}

struct NoticeView: View {
    let model: AppModel

    /// Apps that can undo lid-closed mode, checked only while it's asked for.
    static func conflicts(_ model: AppModel) -> [String] {
        model.coordinator.policy.lidClosed ? SleepConflicts.running() : []
    }

    static func hasContent(_ model: AppModel) -> Bool {
        if model.coordinator.lastError != nil || !conflicts(model).isEmpty { return true }
        switch model.coordinator.lidState {
        case .paused: return true
        case .unavailable: return model.lidHelper?.availability == .ready
        default: return false
        }
    }

    var body: some View {
        let coordinator = model.coordinator
        VStack(alignment: .leading, spacing: 6) {
            switch coordinator.lidState {
            case .paused(let reason):
                notice(String(localized: "\(reason.description). Closing the lid will put the Mac to sleep."), symbol: "pause.circle")
            case .unavailable(let reason) where model.lidHelper?.availability == .ready:
                notice(reason.description, symbol: "exclamationmark.triangle")
            default:
                EmptyView()
            }
            if let error = coordinator.lastError {
                notice(error, symbol: "exclamationmark.triangle")
            }
            ForEach(Self.conflicts(model), id: \.self) { app in
                notice(SleepConflicts.warning(for: app), symbol: "exclamationmark.triangle")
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

