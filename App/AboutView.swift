import AppKit
import SwiftUI
import WideAwakeCore

enum AgentGuideCopy {
    static func toPasteboard() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(AgentGuide.text, forType: .string)
    }
}

struct AboutView: View {
    let model: AppModel
    @State private var copied = false

    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96)
            VStack(spacing: 4) {
                Text("Wide Awake").font(.title.weight(.semibold))
                Text("Version \(model.appVersion)").foregroundStyle(.secondary)
            }
            Text("Keeps your Mac awake, then lets it sleep.\nFree and open source under the MIT license.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            HStack(spacing: 4) {
                Text("Made with")
                Image(systemName: "heart.fill").foregroundStyle(.red).accessibilityLabel("love")
                Text("in India by")
                Link("Aman", destination: URL(string: "https://amankumar.ai")!)
            }
            HStack(spacing: 16) {
                Link("amankumar.ai", destination: URL(string: "https://amankumar.ai")!)
                Link("@onlyoneaman on X", destination: URL(string: "https://x.com/onlyoneaman")!)
            }
            .font(.callout)

            Divider().frame(width: 320)

            StatsSummary(model: model)

            Divider().frame(width: 320)

            HStack(spacing: 16) {
                Link("Website", destination: URL(string: "https://builders.tinkererslabs.com/wideawake/")!)
                Link("Support", destination: URL(string: "https://builders.tinkererslabs.com/wideawake/support/")!)
                Link("Privacy", destination: URL(string: "https://builders.tinkererslabs.com/wideawake/privacy/")!)
                Link("Source Code", destination: URL(string: "https://github.com/onlyoneaman/wideawake")!)
            }
            .font(.callout)

            Button(copied ? "Copied" : "Copy Instructions for AI Agents") {
                AgentGuideCopy.toPasteboard()
                copied = true
            }
            .help("A short guide your AI agent can follow to keep the Mac awake during long tasks")

            #if !APP_STORE
            UpdateSection(current: model.appVersion)
            #endif
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
