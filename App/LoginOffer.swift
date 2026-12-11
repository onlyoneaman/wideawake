import AppKit

/// Asks once whether Wide Awake should open at login. Mac apps may not start at login without
/// the user's consent (App Review Guidelines 2.4.5(iii)), so it is off until the user says yes.
@MainActor
enum LoginOffer {
    private static let askedKey = "askedAboutLogin.v1"

    static func presentIfNeeded(model: AppModel) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: askedKey) else { return }
        defaults.set(true, forKey: askedKey)
        guard !model.launchAtLogin else { return }

        let alert = NSAlert()
        alert.messageText = String(localized: "Open Wide Awake when you log in?")
        alert.informativeText = String(localized: "Wide Awake lives in the menu bar. Opening it at login keeps your triggers working and brings back a session that was running before a restart. You can change this in Settings › General.")
        alert.addButton(withTitle: String(localized: "Open at Login"))
        alert.addButton(withTitle: String(localized: "Not Now"))
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn { model.setLaunchAtLogin(true) }
    }
}
