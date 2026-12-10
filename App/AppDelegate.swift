import AppKit
import PilotCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel!
    private var statusItem: StatusItemController!
    private let router = SettingsRouter()
    private var settingsWindow: NSWindow?
    private var diagnosticsWindow: NSWindow?
    private var isDuplicate = false
    private static let forwardedURL = Notification.Name("ai.amankumar.pilotlight.forwardedURL")

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleURL(_:reply:)),
                                                     forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if NSRunningApplication.runningApplications(withBundleIdentifier: PilotLightIDs.appBundleID).contains(where: { $0 != .current }) {
            // Another copy (say, the other edition) is running. Give any link that launched us a moment
            // to arrive, hand it over, then quit.
            isDuplicate = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { NSApp.terminate(nil) }
            return
        }
        DistributedNotificationCenter.default().addObserver(forName: Self.forwardedURL, object: nil, queue: .main) { [weak self] note in
            guard let string = note.object as? String, let url = URL(string: string) else { return }
            MainActor.assumeIsolated { self?.route(url) }
        }

        let model = AppModel()
        AppModel.shared = model
        self.model = model
        model.start()

        statusItem = StatusItemController(
            model: model,
            openSettings: { [weak self] tab in self?.showSettings(tab: tab) },
            openDiagnostics: { [weak self] in self?.showDiagnostics() }
        )
        PilotLightShortcuts.updateAppShortcutParameters()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { statusItem?.togglePopover() }
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model, !isDuplicate else { return .terminateNow }
        Task {
            await model.prepareForTermination()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    @objc private func handleURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let string = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue, let url = URL(string: string) else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.isDuplicate {
                DistributedNotificationCenter.default().postNotificationName(Self.forwardedURL, object: url.absoluteString, userInfo: nil, deliverImmediately: true)
            } else {
                self.route(url)
            }
        }
    }

    private func route(_ url: URL) {
        if url.host?.lowercased() == "settings" {
            showSettings(tab: SettingsTab(rawValue: url.lastPathComponent.lowercased()) ?? .general)
        } else if url.host?.lowercased() == "diagnostics" {
            showDiagnostics()
        } else {
            model?.handle(url: url)
        }
    }

    func showSettings(tab: SettingsTab?) {
        if let tab { router.tab = tab }
        if settingsWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model, router: router)))
            window.title = "Pilot Light Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        present(settingsWindow)
        settingsWindow?.makeFirstResponder(nil)
    }

    func showDiagnostics() {
        if diagnosticsWindow == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: DiagnosticsView()))
            window.title = "What's Keeping Your Mac Awake"
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.isReleasedWhenClosed = false
            window.center()
            diagnosticsWindow = window
        }
        present(diagnosticsWindow)
    }

    private func present(_ window: NSWindow?) {
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}
