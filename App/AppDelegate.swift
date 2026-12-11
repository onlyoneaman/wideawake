import AppKit
import WideAwakeCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel!
    private var statusItem: StatusItemController!
    private let router = SettingsRouter()
    private var settingsWindow: NSWindow?
    private var diagnosticsWindow: NSWindow?
    private var runningCopy: NSRunningApplication?

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleURL(_:reply:)),
                                                     forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let other = NSRunningApplication.runningApplications(withBundleIdentifier: AppIDs.appBundleID).first(where: { $0 != .current }) {
            // Another copy (say, the other edition) is running. Give any link that launched this one
            // a moment to arrive and pass it to that copy, then quit.
            runningCopy = other
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { NSApp.terminate(nil) }
            return
        }

        let model = AppModel()
        AppModel.shared = model
        self.model = model
        model.openUI = { [weak self] target in
            switch target {
            case .menu: self?.statusItem?.togglePopover()
            case .settings(let tab): self?.showSettings(tab: tab.flatMap(SettingsTab.init(rawValue:)) ?? .general)
            case .diagnostics: self?.showDiagnostics()
            }
        }
        model.start()

        statusItem = StatusItemController(
            model: model,
            openSettings: { [weak self] tab in self?.showSettings(tab: tab) },
            openDiagnostics: { [weak self] in self?.showDiagnostics() }
        )
        WideAwakeShortcuts.updateAppShortcutParameters()
        DispatchQueue.main.async { LoginOffer.presentIfNeeded(model: model) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { statusItem?.togglePopover() }
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model, runningCopy == nil else { return .terminateNow }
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
            if let other = self.runningCopy, let bundleURL = other.bundleURL {
                NSWorkspace.shared.open([url], withApplicationAt: bundleURL, configuration: NSWorkspace.OpenConfiguration())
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
            window.title = String(localized: "Wide Awake Settings")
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
            window.title = String(localized: "What's Keeping Your Mac Awake")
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
