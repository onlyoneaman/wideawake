import Foundation
import IOKit

/// Reads power state straight from IOPMrootDomain in the I/O Registry: no subprocess,
/// no text parsing, and it works inside the App Sandbox. nil means the value couldn't be read.
public enum PowerRegistry {
    /// `pmset disablesleep` is on.
    public static var sleepDisabled: Bool? { bool("SleepDisabled") }
    /// The lid is closed.
    public static var lidClosed: Bool? { bool("AppleClamshellState") }
    /// Closing the lid would sleep the Mac (false in clamshell mode with an external display).
    public static var lidClosingCausesSleep: Bool? { bool("AppleClamshellCausesSleep") }

    static func bool(_ key: String) -> Bool? {
        let rootDomain = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard rootDomain != 0 else { return nil }
        defer { IOObjectRelease(rootDomain) }
        guard let value = IORegistryEntryCreateCFProperty(rootDomain, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() else {
            return key == "SleepDisabled" ? false : nil
        }
        return value as? Bool
    }
}
