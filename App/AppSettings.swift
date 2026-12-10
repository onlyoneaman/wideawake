import Foundation
import PilotCore

enum ClickBehavior: String, Codable, CaseIterable, Identifiable {
    case openMenu, toggle
    var id: String { rawValue }
    var title: String {
        switch self {
        case .openMenu: "Opens the menu"
        case .toggle: "Turns it on or off"
        }
    }
}

enum LockBehavior: String, Codable, CaseIterable, Identifiable {
    case keepGoing, letScreenSleep, endSessions
    var id: String { rawValue }
    var title: String {
        switch self {
        case .keepGoing: "Keep running"
        case .letScreenSleep: "Let the screen sleep"
        case .endSessions: "End sessions"
        }
    }
}

struct HotKeyCombo: Codable, Equatable {
    var keyCode: UInt32
    var carbonModifiers: UInt32
    var display: String
}

struct AppSettings: Codable, Equatable {
    var presets: [Int] = [15, 30, 60, 120, 240, 480]
    var keepDisplayOnByDefault = false
    var lidClosedByDefault = false
    var clickBehavior: ClickBehavior = .openMenu
    var showCountdown = true
    var lockBehavior: LockBehavior = .keepGoing
    var restoreSessions = true
    var notifyWhenSessionsEndOnTheirOwn = true
    var hotKey: HotKeyCombo?
    var safety = SafetySettings.default
    var triggers: [TriggerRule] = []

    init() {}

    /// Missing keys fall back to defaults, so settings saved by an older version still load.
    init(from decoder: Decoder) throws {
        let fallback = AppSettings()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        presets = try c.decodeIfPresent([Int].self, forKey: .presets) ?? fallback.presets
        keepDisplayOnByDefault = try c.decodeIfPresent(Bool.self, forKey: .keepDisplayOnByDefault) ?? fallback.keepDisplayOnByDefault
        lidClosedByDefault = try c.decodeIfPresent(Bool.self, forKey: .lidClosedByDefault) ?? fallback.lidClosedByDefault
        clickBehavior = try c.decodeIfPresent(ClickBehavior.self, forKey: .clickBehavior) ?? fallback.clickBehavior
        showCountdown = try c.decodeIfPresent(Bool.self, forKey: .showCountdown) ?? fallback.showCountdown
        lockBehavior = try c.decodeIfPresent(LockBehavior.self, forKey: .lockBehavior) ?? fallback.lockBehavior
        restoreSessions = try c.decodeIfPresent(Bool.self, forKey: .restoreSessions) ?? fallback.restoreSessions
        notifyWhenSessionsEndOnTheirOwn = try c.decodeIfPresent(Bool.self, forKey: .notifyWhenSessionsEndOnTheirOwn) ?? fallback.notifyWhenSessionsEndOnTheirOwn
        hotKey = try c.decodeIfPresent(HotKeyCombo.self, forKey: .hotKey)
        safety = try c.decodeIfPresent(SafetySettings.self, forKey: .safety) ?? fallback.safety
        triggers = try c.decodeIfPresent([TriggerRule].self, forKey: .triggers) ?? fallback.triggers
    }
}

/// Settings and saved sessions live in UserDefaults as JSON.
enum SettingsStore {
    private static let settingsKey = "settings.v1"
    private static let sessionsKey = "sessions.v1"

    static func load() -> AppSettings {
        guard let data = UserDefaults.standard.data(forKey: settingsKey),
              let settings = try? JSONDecoder().decode(AppSettings.self, from: data)
        else { return AppSettings() }
        return settings
    }

    static func save(_ settings: AppSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: settingsKey)
        }
    }

    static func loadSessions() -> [Session] {
        guard let data = UserDefaults.standard.data(forKey: sessionsKey) else { return [] }
        return (try? JSONDecoder().decode([Session].self, from: data)) ?? []
    }

    static func saveSessions(_ sessions: [Session]) {
        let kept = sessions.filter {
            guard $0.request.source != .trigger else { return false }
            if case .client = $0.end { return false }
            return true
        }
        if kept.isEmpty {
            UserDefaults.standard.removeObject(forKey: sessionsKey)
        } else if let data = try? JSONEncoder().encode(kept) {
            UserDefaults.standard.set(data, forKey: sessionsKey)
        }
    }
}
