import AppKit
import SwiftUI

#if !APP_STORE
enum CLIInstaller {
    static let linkPath = "/usr/local/bin/pilotlight"

    static var bundledPath: String {
        Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/pilotlight").path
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
        return error[NSAppleScript.errorMessage] as? String ?? "Install failed."
    }

    private static func quoted(_ path: String) -> String {
        "'" + path.replacingOccurrences(of: "'", with: "'\\\\''") + "'"
    }
}
#endif

struct AutomationSettings: View {
    let model: AppModel
    #if !APP_STORE
    @State private var installed = CLIInstaller.isInstalled
    @State private var installError: String?
    #endif

    var body: some View {
        Form {
            Section("Command line") {
                #if APP_STORE
                Text("The `pilotlight` command comes with the free download from GitHub and works with this app.")
                    .fixedSize(horizontal: false, vertical: true)
                #else
                LabeledContent("pilotlight command") {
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
                Example("pilotlight on 2h --display", "Awake for 2 hours, screen on")
                Example("pilotlight run -- npm run build", "Awake while a command runs, then back to normal")
                Example("pilotlight wait 4242 --lid", "Awake while process 4242 runs, lid closed too")
                Example("pilotlight off", "End the main session")
                Example("pilotlight why", "What is keeping the Mac awake")
                Example("pilotlight status --json", "Machine-readable state for scripts")
            }
            Section("URL scheme") {
                Example("open -g \"pilotlight://on?duration=90m&display=1\"", "Start a 90-minute session in the background")
                Example("open -g \"pilotlight://on?until=18:30&lid=1\"", "Until 6:30 pm, lid closed allowed")
                Example("open -g \"pilotlight://toggle\"", "Turn the main session on or off")
                Example("open -g \"pilotlight://extend?duration=15m\"", "Add 15 minutes")
                Example("open -g \"pilotlight://off?all=1\"", "End every session")
                if model.lidHelper != nil {
                    Toggle("Let links turn on lid-closed mode", isOn: setting(model, \.allowLinksToCloseLid))
                    Text("Off by default, because any web page can open a link.")
                        .font(.caption).foregroundStyle(.secondary)
                }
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
    let explanation: String

    init(_ command: String, _ explanation: String) {
        self.command = command
        self.explanation = explanation
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(command).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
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
