import AppKit
import SwiftUI

#if !APP_STORE
enum CLIInstaller {
    static let linkPath = "/usr/local/bin/wideawake"

    static var bundledPath: String {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/wideawake").path
    }

    static var isInstalled: Bool {
        guard let destination = try? FileManager.default.destinationOfSymbolicLink(atPath: linkPath) else { return false }
        return destination == bundledPath
    }

    /// Links the bundled CLI into /usr/local/bin, asking for an administrator password through macOS.
    static func install() -> String? {
        let script = "do shell script \"mkdir -p /usr/local/bin && ln -sf \(quoted(bundledPath)) \(quoted(linkPath))\" with administrator privileges"
        var error: NSDictionary?
        NSAppleScript(source: script)?.executeAndReturnError(&error)
        guard let error else { return nil }
        if (error[NSAppleScript.errorNumber] as? Int) == -128 { return nil }
        return error[NSAppleScript.errorMessage] as? String ?? String(localized: "Install failed.")
    }

    private static func quoted(_ path: String) -> String {
        "'" + path.replacingOccurrences(of: "'", with: "'\\\\''") + "'"
    }
}
#endif

struct AutomationSettings: View {
    let model: AppModel
    @State private var copiedGuide = false
    #if !APP_STORE
    @State private var installed = CLIInstaller.isInstalled
    @State private var installError: String?
    #endif

    var body: some View {
        Form {
            Section("Command line") {
                #if APP_STORE
                Text("The `wideawake` command comes with the free download from GitHub and works with this app.")
                    .fixedSize(horizontal: false, vertical: true)
                #else
                LabeledContent("wideawake command") {
                    if installed {
                        Label("Installed in /usr/local/bin", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button("Install…") {
                            installError = CLIInstaller.install()
                            installed = CLIInstaller.isInstalled
                        }
                    }
                }
                if let installError { Text(installError).font(.caption).foregroundStyle(.red) }
                #endif
                Example("wideawake on 2h --display", "Awake for 2 hours, screen on")
                Example("wideawake run -- npm run build", "Awake while a command runs, then back to normal")
                Example("wideawake wait 4242 --lid", "Awake while process 4242 runs, lid closed too")
                Example("wideawake off", "End the main session")
                Example("wideawake why", "What is keeping the Mac awake")
                Example("wideawake status --json", "Machine-readable state for scripts")
            }
            Section("URL scheme") {
                Example("open -g \"wideawake://on?duration=90m&display=1\"", "Start a 90-minute session in the background")
                Example("open -g \"wideawake://on?until=18:30&lid=1\"", "Until 6:30 pm, lid closed allowed")
                Example("open -g \"wideawake://toggle\"", "Turn the main session on or off")
                Example("open -g \"wideawake://extend?duration=15m\"", "Add 15 minutes")
                Example("open -g \"wideawake://off?all=1\"", "End every session")
                if model.lidHelper != nil {
                    Toggle("Let links turn on lid-closed mode", isOn: setting(model, \.allowLinksToCloseLid))
                    Text("Off by default, because any web page can open a link.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("AI agents") {
                Text("Claude Code, Codex, Cursor and other agents can keep the Mac awake during long tasks with `wideawake run`. Give your agent the instructions, or tell it to run `wideawake agents`.")
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button(copiedGuide ? "Copied" : "Copy Instructions for AI Agents") {
                        AgentGuideCopy.toPasteboard()
                        copiedGuide = true
                    }
                    Spacer()
                }
                Example("wideawake agents", "Prints the same instructions, so an agent can find them on its own")
            }
            Section("Shortcuts") {
                Text("Use the Keep Mac Awake, Let Mac Sleep and Is Mac Kept Awake actions in Shortcuts and Focus automations.")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
    }
}

private struct Example: View {
    let command: String
    let explanation: LocalizedStringKey

    init(_ command: String, _ explanation: LocalizedStringKey) {
        self.command = command
        self.explanation = explanation
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: command).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
                Text(explanation).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(command, forType: .string)
            } label: { Image(systemName: "doc.on.doc") }
                .buttonStyle(.borderless)
                .help("Copy")
                .accessibilityLabel("Copy \(command)")
        }
    }
}
