import AppKit
import WideAwakeCore
import SwiftUI

struct TriggerSettings: View {
    let model: AppModel
    @State private var editing: TriggerRule?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("A trigger keeps your Mac awake whenever all of its conditions are met.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            List {
                ForEach(model.settings.triggers) { rule in
                    HStack(alignment: .top) {
                        Toggle(rule.name, isOn: enabledBinding(rule.id)).labelsHidden().toggleStyle(.switch).controlSize(.small)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.name).fontWeight(.medium)
                            Text(Self.summary(rule.conditions)).font(.caption).foregroundStyle(.secondary)
                            if rule.options.keepDisplayOn || rule.options.lidClosed {
                                Text([rule.options.keepDisplayOn ? String(localized: "screen on", comment: "Trigger option tag") : nil,
                                      rule.options.lidClosed ? String(localized: "lid closed", comment: "Trigger option tag") : nil]
                                    .compactMap { $0 }.formatted(.list(type: .and, width: .narrow)))
                                    .font(.caption).foregroundStyle(.tertiary)
                            }
                        }
                        Spacer()
                        if model.coordinator.sessions.contains(where: { $0.end.triggerRuleID == rule.id }) {
                            Text("Active").font(.caption.weight(.semibold)).foregroundStyle(.orange)
                        }
                        Button("Edit") { editing = rule }
                        Button(role: .destructive) { model.settings.triggers.removeAll { $0.id == rule.id } } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Delete \(rule.name)")
                    }
                    .padding(.vertical, 2)
                }
            }
            .overlay {
                if model.settings.triggers.isEmpty {
                    ContentUnavailableView("No Triggers", systemImage: "bolt.slash", description: Text("For example, stay awake while Final Cut Pro is open and the Mac is plugged in."))
                }
            }

            HStack {
                Button("Add Trigger…") { editing = TriggerRule(name: "", conditions: []) }
                Spacer()
            }
        }
        .padding(20)
        .sheet(item: $editing) { rule in
            TriggerEditor(rule: rule, allowsLid: model.lidHelper != nil) { saved in
                if let index = model.settings.triggers.firstIndex(where: { $0.id == saved.id }) {
                    model.settings.triggers[index] = saved
                } else {
                    model.settings.triggers.append(saved)
                }
            }
        }
    }

    static func summary(_ conditions: [TriggerCondition]) -> String {
        String(localized: "While \(conditions.map(\.localizedClause).formatted(.list(type: .and)))",
               comment: "A trigger's conditions; the value is a list of clauses such as “Final Cut Pro is open and plugged in”")
    }

    private func enabledBinding(_ id: UUID) -> Binding<Bool> {
        Binding(
            get: { model.settings.triggers.first { $0.id == id }?.enabled ?? false },
            set: { value in
                if let index = model.settings.triggers.firstIndex(where: { $0.id == id }) { model.settings.triggers[index].enabled = value }
            }
        )
    }
}

struct TriggerEditor: View {
    @State var rule: TriggerRule
    let allowsLid: Bool
    let save: (TriggerRule) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(rule.name.isEmpty ? String(localized: "New Trigger") : rule.name).font(.title3.weight(.semibold))
            Form {
                TextField("Name", text: $rule.name, prompt: Text("Editing video"))
                Section("Stay awake while") {
                    ForEach(rule.conditions.indices, id: \.self) { index in
                        ConditionRow(condition: $rule.conditions[index]) { rule.conditions.remove(at: index) }
                    }
                    Menu("Add Condition") {
                        Button("An app is open…") { chooseApp() }
                        Button("Plugged in to power") { rule.conditions.append(.onPower) }
                        Button("Battery above a level") { rule.conditions.append(.batteryAbove(percent: 50)) }
                        Button("An external display is connected") { rule.conditions.append(.externalDisplay) }
                        Menu("A drive is connected") {
                            ForEach(VolumeReader.mountedVolumeNames().sorted(), id: \.self) { name in
                                Button(name) { rule.conditions.append(.volumeMounted(name: name)) }
                            }
                        }
                        Button("During a schedule") { rule.conditions.append(.schedule(weekdays: [2, 3, 4, 5, 6], startMinute: 9 * 60, endMinute: 18 * 60)) }
                    }
                    .fixedSize()
                }
                Section("Options") {
                    Toggle("Keep the screen on", isOn: $rule.options.keepDisplayOn)
                    if allowsLid {
                        Toggle("Stay awake with the lid closed", isOn: $rule.options.lidClosed)
                    }
                }
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                Button("Save") {
                    if rule.name.trimmingCharacters(in: .whitespaces).isEmpty {
                        rule.name = rule.conditions.first?.localizedTitle ?? String(localized: "Trigger")
                    }
                    save(rule)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(rule.conditions.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 520, height: 520)
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = String(localized: "Choose")
        guard panel.runModal() == .OK, let url = panel.url, let bundle = Bundle(url: url), let id = bundle.bundleIdentifier else { return }
        let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        rule.conditions.append(.appRunning(bundleID: id, name: name))
    }
}

struct ConditionRow: View {
    @Binding var condition: TriggerCondition
    let remove: () -> Void

    var body: some View {
        HStack {
            switch condition {
            case .batteryAbove(let percent):
                Stepper(value: Binding(get: { percent }, set: { condition = .batteryAbove(percent: $0) }), in: 5...95, step: 5) {
                    Text("Battery above \(Localized.percent(percent))")
                }
            case .schedule(let days, let start, let end):
                ScheduleEditor(days: days, start: start, end: end) { condition = .schedule(weekdays: $0, startMinute: $1, endMinute: $2) }
            default:
                Text(condition.localizedTitle)
            }
            Spacer()
            Button(action: remove) { Image(systemName: "minus.circle.fill").foregroundStyle(.secondary) }
                .buttonStyle(.borderless)
                .accessibilityLabel("Remove condition")
        }
    }
}

struct ScheduleEditor: View {
    let days: Set<Int>
    let start: Int
    let end: Int
    let update: (Set<Int>, Int, Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                ForEach(1...7, id: \.self) { day in
                    let on = days.contains(day)
                    Button(Calendar.current.veryShortWeekdaySymbols[day - 1]) {
                        update(on ? days.subtracting([day]) : days.union([day]), start, end)
                    }
                    .buttonStyle(ChipStyle(selected: on))
                    .frame(width: 30)
                    .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            HStack {
                DatePicker("From", selection: time(start) { update(days, $0, end) }, displayedComponents: .hourAndMinute)
                DatePicker("to", selection: time(end) { update(days, start, $0) }, displayedComponents: .hourAndMinute)
            }
            .datePickerStyle(.field)
        }
    }

    private func time(_ minute: Int, set: @escaping (Int) -> Void) -> Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date()) ?? Date() },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                set((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
            }
        )
    }
}
