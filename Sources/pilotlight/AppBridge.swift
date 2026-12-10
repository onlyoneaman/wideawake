import AppKit
import Foundation
import PilotCore

enum CLIExit {
    static let failure: Int32 = 1
    static let unavailable: Int32 = 69
}

struct CLIError: Error, CustomStringConvertible {
    var description: String
    var code: Int32 = CLIExit.failure
}

/// Talks to the menu bar app, launching it in the background when it is installed but not running.
enum AppBridge {
    static func send(_ request: ControlRequest, launchIfNeeded: Bool = true) throws -> ControlResponse {
        do {
            return try ControlClient.send(request)
        } catch ControlSocketError.appNotRunning where launchIfNeeded {
            try launchApp()
            return try ControlClient.send(request)
        }
    }

    static func sendChecked(_ request: ControlRequest) throws -> ControlResponse {
        let response = try send(request)
        if let error = response.error { throw CLIError(description: error) }
        return response
    }

    static var appURL: URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: PilotLightIDs.appBundleID)
    }

    static func launchApp() throws {
        guard let url = appURL else {
            throw CLIError(description: "Pilot Light.app is not installed, and the CLI needs it for this command.", code: CLIExit.unavailable)
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-g", "-j", url.path]
        try process.run()
        process.waitUntilExit()

        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline {
            if (try? ControlClient.send(.status)) != nil { return }
            Thread.sleep(forTimeInterval: 0.2)
        }
        throw CLIError(description: "Pilot Light did not start in time.", code: CLIExit.unavailable)
    }
}
