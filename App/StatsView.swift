import SwiftUI
import WideAwakeCore

struct StatsSummary: View {
    let model: AppModel

    var body: some View {
        let stats = model.coordinator.stats
        VStack(spacing: 6) {
            if stats.sessions == 0, stats.awakeSeconds < 60 {
                Text("No sessions yet since \(stats.since.formatted(date: .abbreviated, time: .omitted)).")
            } else {
                Text(summary(stats))
                    .multilineTextAlignment(.center)
            }
            Button("Reset") { _ = model.coordinator.handle(.resetStats, appVersion: model.appVersion) }
                .controlSize(.small)
                .disabled(stats.sessions == 0 && stats.awakeSeconds < 60)
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }

    private func summary(_ stats: UsageStats) -> String {
        let awake = Localized.duration(stats.awakeSeconds)
        let since = stats.since.formatted(date: .abbreviated, time: .omitted)
        var text = if stats.lidClosedSeconds >= 60 {
            String(localized: "Kept this Mac awake for \(awake), \(Localized.duration(stats.lidClosedSeconds)) of it with the lid closed, over \(stats.sessions) sessions since \(since).")
        } else {
            String(localized: "Kept this Mac awake for \(awake), over \(stats.sessions) sessions since \(since).")
        }
        if stats.longestSessionSeconds >= 60 { text += "\n" + String(localized: "Longest session: \(Localized.duration(stats.longestSessionSeconds)).") }
        return text
    }
}
