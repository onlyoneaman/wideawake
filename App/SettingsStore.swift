import Foundation
import WideAwakeCore

/// Settings and saved sessions live in UserDefaults as JSON.
enum SettingsStore {
    private static let settingsKey = "settings.v1"
    private static let sessionsKey = "sessions.v1"
    private static let statsKey = "stats.v1"

    static func loadStats() -> UsageStats? {
        guard let data = UserDefaults.standard.data(forKey: statsKey) else { return nil }
        return try? JSONDecoder().decode(UsageStats.self, from: data)
    }

    static func saveStats(_ stats: UsageStats) {
        if let data = try? JSONEncoder().encode(stats) {
            UserDefaults.standard.set(data, forKey: statsKey)
        }
    }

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
