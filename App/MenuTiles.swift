import SwiftUI
import WideAwakeCore

extension Color {
    /// The warm amber from the app icon, used for anything that is on.
    static let awake = Color(red: 1.0, green: 0.62, blue: 0.18)
}

/// A round Control Center style toggle with its name, state and an optional shortcut below.
struct ToggleTile: View {
    let title: LocalizedStringKey
    let state: String
    let symbol: String
    let isOn: Bool
    var shortcut: String?
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(isOn ? AnyShapeStyle(Color.awake.gradient) : AnyShapeStyle(Color.primary.opacity(hovering ? 0.14 : 0.09)))
                    Image(systemName: symbol)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(isOn ? Color.white : Color.primary.opacity(0.8))
                        .contentTransition(.symbolEffect(.replace))
                }
                .frame(width: 50, height: 50)
                VStack(spacing: 1) {
                    Text(title).font(.system(size: 12, weight: .semibold))
                    Text(state).font(.system(size: 11)).foregroundStyle(.secondary).monospacedDigit()
                    if let shortcut {
                        Text(shortcut).font(.system(size: 10)).foregroundStyle(.tertiary)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.snappy(duration: 0.2), value: isOn)
        .accessibilityLabel(title)
        .accessibilityValue(state)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct TilesRow: View {
    let model: AppModel
    let openLidSettings: () -> Void

    private var coordinator: Coordinator { model.coordinator }

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                ToggleTile(title: "Keep Awake", state: awakeState(at: context.date), symbol: coordinator.isAwake ? "eye.fill" : "eye.half.closed",
                           isOn: coordinator.isAwake, shortcut: model.settings.hotKey?.display, action: model.toggleMain)
            }
            if coordinator.managedPolicy.allowKeepScreenOn {
                ToggleTile(title: "Screen On", state: model.nextOptions.keepDisplayOn ? String(localized: "On") : String(localized: "Off"), symbol: "display",
                           isOn: model.nextOptions.keepDisplayOn) { model.setKeepDisplayOn(!model.nextOptions.keepDisplayOn) }
            }
            if let helper = model.lidHelper, coordinator.managedPolicy.allowLidClosedMode {
                ToggleTile(title: "Lid Closed", state: lidState(helper), symbol: "laptopcomputer",
                           isOn: model.nextOptions.lidClosed && helper.availability == .ready) {
                    if helper.availability == .ready {
                        model.setLidClosed(!model.nextOptions.lidClosed)
                    } else {
                        openLidSettings()
                    }
                }
            }
        }
    }

    private func awakeState(at now: Date) -> String {
        guard let session = coordinator.primary ?? coordinator.sessions.first else { return String(localized: "Off") }
        if let remaining = session.remaining(at: now) { return Localized.duration(remaining) }
        return String(localized: "On")
    }

    private func lidState(_ helper: LidHelperClient) -> String {
        switch helper.availability {
        case .ready:
            if case .paused = coordinator.lidState { return String(localized: "Paused") }
            return model.nextOptions.lidClosed ? String(localized: "On") : String(localized: "Off")
        case .needsApproval: return String(localized: "Approve")
        case .notInstalled, .failed: return String(localized: "Set Up")
        }
    }
}

/// A plain row that looks and highlights like a menu item.
struct MenuRowStyle: ButtonStyle {
    var shortcut: String?

    func makeBody(configuration: Configuration) -> some View {
        MenuRowBody(configuration: configuration, shortcut: shortcut)
    }

    private struct MenuRowBody: View {
        let configuration: ButtonStyle.Configuration
        let shortcut: String?
        @State private var hovering = false

        var body: some View {
            HStack {
                configuration.label
                Spacer()
                if let shortcut { Text(shortcut).foregroundStyle(.tertiary) }
            }
            .font(.system(size: 13))
            .padding(.horizontal, 8)
            .frame(height: 26)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.14 : (hovering ? 0.08 : 0)))
            )
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
        }
    }
}
