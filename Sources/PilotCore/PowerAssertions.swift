import Foundation
import IOKit.pwr_mgt

public enum PowerAssertionError: Error, CustomStringConvertible {
    case createFailed(type: String, code: IOReturn)

    public var description: String {
        switch self {
        case .createFailed(let type, let code):
            "macOS refused the \(type) power assertion (IOReturn \(String(format: "0x%08x", code)))."
        }
    }
}

/// Holds the IOKit assertions that keep the system (and optionally the display) awake.
/// Assertions die with the process, so a crash can never leave the Mac unable to idle-sleep.
public final class PowerAssertions {
    private var systemID: IOPMAssertionID?
    private var displayID: IOPMAssertionID?
    private var currentName = ""

    public init() {}

    deinit { release() }

    public var isHoldingSystem: Bool { systemID != nil }
    public var isHoldingDisplay: Bool { displayID != nil }

    public func apply(system: Bool, display: Bool, name: String) throws {
        let fullName = "\(PilotLightIDs.assertionPrefix): \(name)"
        if fullName != currentName {
            release()
            currentName = fullName
        }
        systemID = try update(systemID, wanted: system || display, type: kIOPMAssertPreventUserIdleSystemSleep as String, name: fullName)
        displayID = try update(displayID, wanted: display, type: kIOPMAssertPreventUserIdleDisplaySleep as String, name: fullName)
    }

    public func release() {
        if let systemID { IOPMAssertionRelease(systemID) }
        if let displayID { IOPMAssertionRelease(displayID) }
        systemID = nil
        displayID = nil
        currentName = ""
    }

    private func update(_ existing: IOPMAssertionID?, wanted: Bool, type: String, name: String) throws -> IOPMAssertionID? {
        if wanted {
            if let existing { return existing }
            var id = IOPMAssertionID(0)
            let result = IOPMAssertionCreateWithName(type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), name as CFString, &id)
            guard result == kIOReturnSuccess else { throw PowerAssertionError.createFailed(type: type, code: result) }
            return id
        }
        if let existing { IOPMAssertionRelease(existing) }
        return nil
    }
}
