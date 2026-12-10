import Foundation

public enum AppIDs {
    public static let appBundleID = "ai.amankumar.wideawake"
    public static let helperLabel = "ai.amankumar.wideawake.helper"
    public static let helperMachService = "ai.amankumar.wideawake.helper"
    public static let helperPlistName = "ai.amankumar.wideawake.helper.plist"
    public static let urlScheme = "wideawake"
    public static let assertionPrefix = "Wide Awake"
    /// Shared by the app (sandboxed in the App Store edition) and the CLI, so both reach the same socket.
    public static let appGroupID = "2NFSJ4RCQB.ai.amankumar.wideawake"

    public static var supportDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/WideAwake", isDirectory: true)
    }

    public static var controlSocketPath: String {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) ?? supportDirectory
        return base.appendingPathComponent("control.sock").path
    }
}
