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
        var text = "Kept this Mac awake for \(RemainingFormatter.string(for: stats.awakeSeconds))"
        if stats.lidClosedSeconds >= 60 { text += ", \(RemainingFormatter.string(for: stats.lidClosedSeconds)) of it with the lid closed" }
        text += ", over \(stats.sessions) session\(stats.sessions == 1 ? "" : "s") since \(stats.since.formatted(date: .abbreviated, time: .omitted))."
        if stats.longestSessionSeconds >= 60 { text += "\nLongest session: \(RemainingFormatter.string(for: stats.longestSessionSeconds))." }
        return text
    }
}
