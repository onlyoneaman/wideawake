import Foundation

public enum PilotLightIDs {
    public static let appBundleID = "ai.amankumar.pilotlight"
    public static let helperLabel = "ai.amankumar.pilotlight.helper"
    public static let helperMachService = "ai.amankumar.pilotlight.helper"
    public static let helperPlistName = "ai.amankumar.pilotlight.helper.plist"
    public static let urlScheme = "pilotlight"
    public static let assertionPrefix = "Pilot Light"
    /// Shared by the app (sandboxed in the App Store edition) and the CLI, so both reach the same socket.
    public static let appGroupID = "2NFSJ4RCQB.ai.amankumar.pilotlight"

    public static var supportDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/PilotLight", isDirectory: true)
    }

    public static var controlSocketPath: String {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) ?? supportDirectory
        return base.appendingPathComponent("control.sock").path
    }
}
