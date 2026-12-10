import Foundation

public enum PilotLightIDs {
    public static let appBundleID = "ai.amankumar.pilotlight"
    public static let helperLabel = "ai.amankumar.pilotlight.helper"
    public static let helperMachService = "ai.amankumar.pilotlight.helper"
    public static let helperPlistName = "ai.amankumar.pilotlight.helper.plist"
    public static let urlScheme = "pilotlight"
    public static let assertionPrefix = "Pilot Light"

    public static var supportDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/PilotLight", isDirectory: true)
    }

    public static var controlSocketPath: String {
        supportDirectory.appendingPathComponent("control.sock").path
    }
}
