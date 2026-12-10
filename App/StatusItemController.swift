import AppKit
import Observation
import WideAwakeCore
import SwiftUI

@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let model: AppModel
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private var countdownTimer: Timer?

    init(model: AppModel, openSettings: @escaping (SettingsTab?) -> Void, openDiagnostics: @escaping () -> Void) {
        self.model = model
        super.init()

        let content = MenuView(
            model: model,
            openSettings: { [weak self] tab in self?.closeThen { openSettings(tab) } },
            openDiagnostics: { [weak self] in self?.closeThen(openDiagnostics) },
            close: { [weak self] in self?.popover.performClose(nil) }
        )
        let hosting = NSHostingController(rootView: content)
        hosting.sizingOptions = .preferredContentSize
        popover.contentViewController = hosting
        popover.behavior = .transient
        popover.animates = false
        popover.delegate = self

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(clicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageLeading
            button.setAccessibilityLabel("Wide Awake")
        }
        statusItem.behavior = []
        render()
        track()
    }

    @objc private func clicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        let wantsMenu = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true || event?.modifierFlags.contains(.option) == true
        if model.settings.clickBehavior == .toggle, !wantsMenu {
            model.toggleMain()
            return
        }
        togglePopover()
    }

    func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
        } else if let button = statusItem.button {
            model.coordinator.refresh()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate()
            popover.contentViewController?.view.window?.makeKeyAndOrderFront(nil)
        }
    }

    private func closeThen(_ action: @escaping () -> Void) {
        popover.performClose(nil)
        action()
    }

    /// Re-renders whenever anything the icon depends on changes.
    private func track() {
        withObservationTracking {
            render()
        } onChange: { [weak self] in
            Task { @MainActor in self?.track() }
        }
    }

    private func render() {
        guard let button = statusItem.button else { return }
        let coordinator = model.coordinator
        let awake = coordinator.isAwake
        let lidActive = coordinator.lidState == .active

        let symbol = lidActive ? "eye.circle.fill" : (awake ? "eye.fill" : "eye.half.closed")
        let description = lidActive ? String(localized: "Awake, lid-closed mode on") : (awake ? String(localized: "Awake") : String(localized: "Sleeping normally"))
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: description)?
            .withSymbolConfiguration(.init(pointSize: 14, weight: .medium))
        image?.isTemplate = true
        button.image = image
        button.appearsDisabled = !awake
        button.toolTip = String(localized: "Wide Awake: \(description)")

        let deadline = coordinator.primary?.end.deadline ?? (coordinator.sessions.count == 1 ? coordinator.sessions.first?.end.deadline : nil)
        if model.settings.showCountdown, let deadline {
            let remaining = deadline.timeIntervalSinceNow
            button.title = " " + Localized.compactDuration(remaining)
            button.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize - 1, weight: .regular)
            scheduleCountdown(remaining: remaining)
        } else {
            button.title = ""
            countdownTimer?.invalidate()
            countdownTimer = nil
        }
    }

    /// Ticks once a second in the last two minutes, otherwise every 15 seconds.
    private func scheduleCountdown(remaining: TimeInterval) {
        countdownTimer?.invalidate()
        let interval: TimeInterval = remaining < 120 ? 1 : 15
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.render() }
        }
        timer.tolerance = interval * 0.2
        RunLoop.main.add(timer, forMode: .common)
        countdownTimer = timer
    }
}
