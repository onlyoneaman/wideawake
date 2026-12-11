import Foundation

public enum ClickBehavior: String, Codable, CaseIterable, Identifiable, Sendable {
    case openMenu, toggle
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .openMenu: String(localized: "Opens the menu")
        case .toggle: String(localized: "Turns it on or off")
        }
    }
}

public enum LockBehavior: String, Codable, CaseIterable, Identifiable, Sendable {
    case keepGoing, letScreenSleep, endSessions
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .keepGoing: String(localized: "Keep running")
        case .letScreenSleep: String(localized: "Let the screen sleep")
        case .endSessions: String(localized: "End sessions")
        }
    }
}

public struct HotKeyCombo: Codable, Equatable, Sendable {
    public var keyCode: UInt32
    public var carbonModifiers: UInt32
    public var display: String

    public init(keyCode: UInt32, carbonModifiers: UInt32, display: String) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
        self.display = display
    }

    // Carbon modifier flags (cmdKey, shiftKey, optionKey, controlKey in Events.h).
    public static let command: UInt32 = 1 << 8
    public static let shift: UInt32 = 1 << 9
    public static let option: UInt32 = 1 << 11
    public static let control: UInt32 = 1 << 12

    /// Parses "ctrl+opt+cmd+a", "cmd+shift+f5" or "⌃⌥⌘A". Needs at least one of control, option, command.
    public static func parse(_ text: String) -> HotKeyCombo? {
        var modifiers: UInt32 = 0
        var key: String?
        let symbols: [Character: UInt32] = ["⌃": control, "⌥": option, "⇧": shift, "⌘": command]
        var remaining = text.lowercased()
        for (symbol, flag) in symbols where remaining.contains(symbol) {
            modifiers |= flag
            remaining.removeAll { $0 == symbol }
        }
        for part in remaining.split(separator: "+").map({ $0.trimmingCharacters(in: .whitespaces) }) where !part.isEmpty {
            switch part {
            case "ctrl", "control": modifiers |= control
            case "opt", "option", "alt": modifiers |= option
            case "shift": modifiers |= shift
            case "cmd", "command": modifiers |= command
            default:
                guard key == nil else { return nil }
                key = part
            }
        }
        guard let key, let code = keyCodes[key], modifiers & (control | option | command) != 0 else { return nil }
        var display = ""
        if modifiers & control != 0 { display += "⌃" }
        if modifiers & option != 0 { display += "⌥" }
        if modifiers & shift != 0 { display += "⇧" }
        if modifiers & command != 0 { display += "⌘" }
        return HotKeyCombo(keyCode: code, carbonModifiers: modifiers, display: display + key.uppercased())
    }

    /// ANSI virtual key codes (kVK_* in Events.h).
    static let keyCodes: [String: UInt32] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12,
        "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23,
        "9": 25, "7": 26, "8": 28, "0": 29, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38, "k": 40,
        "n": 45, "m": 46, "space": 49, "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97,
        "f7": 98, "f8": 100, "f9": 101, "f10": 109, "f11": 103, "f12": 111,
    ]
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var presets: [Int] = [15, 30, 60, 120, 240, 480]
    public var keepDisplayOnByDefault = false
    public var lidClosedByDefault = false
    public var lockWhenLidCloses = true
    /// Touch a hidden file on each external drive every minute during a session, so drives don't spin down.
    public var keepDrivesAwake = false
    public var clickBehavior: ClickBehavior = .openMenu
    public var showCountdown = true
    public var lockBehavior: LockBehavior = .keepGoing
    /// Links can come from web pages, so they may not turn on lid-closed mode unless allowed here.
    public var allowLinksToCloseLid = false
    public var restoreSessions = true
    public var notifyWhenSessionsEndOnTheirOwn = true
    public var hotKey: HotKeyCombo?
    public var safety = SafetySettings.default
    public var triggers: [TriggerRule] = []

    public init() {}

    /// Missing keys fall back to defaults, so settings saved by an older version still load.
    public init(from decoder: Decoder) throws {
        let fallback = AppSettings()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        presets = try c.decodeIfPresent([Int].self, forKey: .presets) ?? fallback.presets
        keepDisplayOnByDefault = try c.decodeIfPresent(Bool.self, forKey: .keepDisplayOnByDefault) ?? fallback.keepDisplayOnByDefault
        lidClosedByDefault = try c.decodeIfPresent(Bool.self, forKey: .lidClosedByDefault) ?? fallback.lidClosedByDefault
        lockWhenLidCloses = try c.decodeIfPresent(Bool.self, forKey: .lockWhenLidCloses) ?? fallback.lockWhenLidCloses
        keepDrivesAwake = try c.decodeIfPresent(Bool.self, forKey: .keepDrivesAwake) ?? fallback.keepDrivesAwake
        clickBehavior = try c.decodeIfPresent(ClickBehavior.self, forKey: .clickBehavior) ?? fallback.clickBehavior
        showCountdown = try c.decodeIfPresent(Bool.self, forKey: .showCountdown) ?? fallback.showCountdown
        lockBehavior = try c.decodeIfPresent(LockBehavior.self, forKey: .lockBehavior) ?? fallback.lockBehavior
        allowLinksToCloseLid = try c.decodeIfPresent(Bool.self, forKey: .allowLinksToCloseLid) ?? fallback.allowLinksToCloseLid
        restoreSessions = try c.decodeIfPresent(Bool.self, forKey: .restoreSessions) ?? fallback.restoreSessions
        notifyWhenSessionsEndOnTheirOwn = try c.decodeIfPresent(Bool.self, forKey: .notifyWhenSessionsEndOnTheirOwn) ?? fallback.notifyWhenSessionsEndOnTheirOwn
        hotKey = try c.decodeIfPresent(HotKeyCombo.self, forKey: .hotKey)
        safety = try c.decodeIfPresent(SafetySettings.self, forKey: .safety) ?? fallback.safety
        triggers = try c.decodeIfPresent([TriggerRule].self, forKey: .triggers) ?? fallback.triggers
    }
}
