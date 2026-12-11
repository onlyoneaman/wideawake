import AppKit
import WideAwakeCore
import SwiftUI

/// "What is keeping my Mac awake?", refreshed every two seconds while open.
struct DiagnosticsView: View {
    @State private var report = SleepDiagnostics.report()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            summary
            if report.blockers.isEmpty {
                ContentUnavailableView("Nothing Is Keeping Your Mac Awake", systemImage: "moon.zzz", description: Text("It will sleep on its normal schedule."))
            } else {
                Table(report.blockers) {
                    TableColumn("App or process") { blocker in
                        HStack(spacing: 6) {
                            if let icon = NSRunningApplication(processIdentifier: blocker.pid)?.icon {
                                Image(nsImage: icon).resizable().frame(width: 16, height: 16)
                            }
                            Text(blocker.process)
                            if blocker.pid == getpid() {
                                Text("(this app)").foregroundStyle(.secondary)
                            } else if let parent = blocker.parent {
                                Text("from \(parent)").foregroundStyle(.secondary)
                            }
                        }
                    }
                    .width(min: 160, ideal: 220)
                    TableColumn("Keeps awake") { blocker in
                        Text(blocker.blocksDisplay ? "Mac and screen" : "Mac")
                    }
                    .width(min: 110, ideal: 150)
                    TableColumn("Reason") { blocker in
                        Text(blocker.reasons.joined(separator: "; ")).foregroundStyle(.secondary).help(blocker.reasons.joined(separator: "\n"))
                    }
                }
            }
            Text(Self.lidNote).font(.caption).foregroundStyle(.secondary)
            #if !APP_STORE
            ForEach(report.conflicts, id: \.self) { app in
                Label(SleepConflicts.warning(for: app), systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
            }
            #endif
        }
        .padding(20)
        .frame(minWidth: 620, minHeight: 360)
        .task {
            while !Task.isCancelled {
                report = SleepDiagnostics.report()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    #if APP_STORE
    static let lidNote = String(localized: "Closing the lid still puts the Mac to sleep, unless it's connected to power and an external display.")
    #else
    static let lidNote = String(localized: "Closing the lid still puts the Mac to sleep, unless lid-closed mode is on or it's connected to power and an external display.")
    #endif

    @ViewBuilder private var summary: some View {
        if report.sleepDisabled {
            Label("Sleep is switched off system-wide, so the Mac will not sleep at all, even with the lid closed.", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        } else if report.systemCanIdleSleep {
            Label("Your Mac can sleep when idle.", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        } else {
            let count = report.blockers.filter(\.blocksSystem).count
            Label("\(count) apps are keeping your Mac from sleeping when idle.", systemImage: "cup.and.saucer.fill")
        }
    }
}
