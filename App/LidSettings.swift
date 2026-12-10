import WideAwakeCore
import SwiftUI

struct LidSettings: View {
    let model: AppModel
    @State private var sleepDisabled = SleepDiagnostics.isSleepDisabled()
    @State private var busy = false

    let helper: LidHelperClient

    var body: some View {
        Form {
            Section {
                Text("Closing the lid puts a Mac to sleep, whatever apps ask for. Lid-closed mode uses a small helper to switch sleep off while a session needs it. If Wide Awake quits or crashes, the helper switches sleep back on.")
                    .fixedSize(horizontal: false, vertical: true)
                LabeledContent("Helper") {
                    HStack(spacing: 8) {
                        statusBadge
                        switch helper.availability {
                        case .ready:
                            Button("Uninstall") { Task { busy = true; await helper.uninstall(); busy = false } }
                        case .needsApproval:
                            Button("Open Login Items") { helper.openApprovalSettings() }
                        case .notInstalled, .failed:
                            Button("Install…") { helper.install() }.buttonStyle(.borderedProminent)
                        }
                    }
                    .disabled(busy)
                }
                if helper.availability == .needsApproval {
                    Text("Turn on Wide Awake in System Settings › General › Login Items & Extensions.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if sleepDisabled, model.coordinator.lidState != .active {
                    Label("Another app has switched sleep off for the whole Mac. `sudo pmset -a disablesleep 0` in Terminal switches it back on.", systemImage: "exclamationmark.triangle")
                        .font(.caption).foregroundStyle(.orange)
                }
            }

            Section("Safety while the lid is closed") {
                Toggle("Lock the Mac when the lid closes", isOn: setting(model, \.lockWhenLidCloses))
                Text("Sleep normally locks a Mac, and lid-closed mode stops sleep. Apps keep running while locked, but screen sharing and agents that use the screen see the lock screen until you sign in.")
                    .font(.caption).foregroundStyle(.secondary)
                Toggle("Only while plugged in", isOn: setting(model, \.safety.lidRequiresPower))
                PercentPicker(title: "Pause when battery reaches", selection: setting(model, \.safety.lidBatteryFloorPercent), choices: [10, 20, 30, 40, 50])
                    .disabled(model.settings.safety.lidRequiresPower)
                Picker("Pause when the Mac runs", selection: setting(model, \.safety.lidThermalCutoff)) {
                    Text("Warm").tag(ThermalLevel?.some(.fair))
                    Text("Hot (recommended)").tag(ThermalLevel?.some(.serious))
                    Text("Very hot").tag(ThermalLevel?.some(.critical))
                    Text("Never pause for heat").tag(ThermalLevel?.none)
                }
                Text("A closed MacBook in a bag can't cool down. While paused, closing the lid puts the Mac to sleep. With no external display, the built-in screen turns off when the lid closes.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .task {
            while !Task.isCancelled {
                helper.refreshAvailability()
                sleepDisabled = SleepDiagnostics.isSleepDisabled()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    @ViewBuilder private var statusBadge: some View {
        switch helper.availability {
        case .ready: Label("Installed", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        case .needsApproval: Label("Waiting for approval", systemImage: "clock").foregroundStyle(.orange)
        case .notInstalled: Label("Not installed", systemImage: "circle.dashed").foregroundStyle(.secondary)
        case .failed(let message): Label(message, systemImage: "xmark.octagon").foregroundStyle(.red).lineLimit(2)
        }
    }
}
