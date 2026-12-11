import ArgumentParser
import Foundation
import WideAwakeCore

/// One user-facing setting, readable and writable as text.
struct SettingKey: Sendable {
    let name: String
    let help: String
    let values: String
    let get: @Sendable (AppSettings) -> String
    let set: @Sendable (inout AppSettings, String) throws -> Void

    static func bool(_ name: String, _ help: String, _ path: WritableKeyPath<AppSettings, Bool> & Sendable) -> SettingKey {
        SettingKey(name: name, help: help, values: "on | off", get: { $0[keyPath: path] ? "on" : "off" }, set: { settings, text in
            settings[keyPath: path] = try parseBool(text)
        })
    }

    static func percent(_ name: String, _ help: String, _ path: WritableKeyPath<AppSettings, Int> & Sendable, range: ClosedRange<Int>) -> SettingKey {
        SettingKey(name: name, help: help, values: "\(range.lowerBound)-\(range.upperBound) | off", get: { $0[keyPath: path] == 0 ? "off" : "\($0[keyPath: path])%" }, set: { settings, text in
            let trimmed = text.replacingOccurrences(of: "%", with: "")
            if ["off", "never", "0"].contains(trimmed.lowercased()) {
                settings[keyPath: path] = 0
                return
            }
            guard let value = Int(trimmed), range.contains(value) else { throw CLIError(description: "Use a number from \(range.lowerBound) to \(range.upperBound), or off.") }
            settings[keyPath: path] = value
        })
    }

    static func parseBool(_ text: String) throws -> Bool {
        switch text.lowercased() {
        case "on", "true", "yes", "1": return true
        case "off", "false", "no", "0": return false
        default: throw CLIError(description: "Use on or off.")
        }
    }

    static let all: [SettingKey] = [
        SettingKey(name: "click", help: "What clicking the menu bar icon does", values: "menu | toggle",
                   get: { $0.clickBehavior == .openMenu ? "menu" : "toggle" },
                   set: { settings, text in
                       switch text.lowercased() {
                       case "menu": settings.clickBehavior = .openMenu
                       case "toggle": settings.clickBehavior = .toggle
                       default: throw CLIError(description: "Use menu or toggle.")
                       }
                   }),
        .bool("countdown", "Show time left next to the menu bar icon", \.showCountdown),
        SettingKey(name: "presets", help: "Durations in the menu", values: "\"15m 30m 1h 2h\"",
                   get: { $0.presets.map { RemainingFormatter.string(for: TimeInterval($0 * 60)) }.joined(separator: " ") },
                   set: { settings, text in
                       let minutes = try text.split(whereSeparator: { $0 == " " || $0 == "," }).map { Int(try DurationParser.parse(String($0)) / 60) }
                       guard (1...8).contains(minutes.count), minutes.allSatisfy({ $0 > 0 }) else { throw CLIError(description: "Give 1 to 8 durations of a minute or more.") }
                       settings.presets = minutes
                   }),
        SettingKey(name: "shortcut", help: "Keyboard shortcut that turns the main session on or off", values: "ctrl+opt+cmd+a | none",
                   get: { $0.hotKey?.display ?? "none" },
                   set: { settings, text in
                       if ["none", "off", ""].contains(text.lowercased()) {
                           settings.hotKey = nil
                           return
                       }
                       guard let combo = HotKeyCombo.parse(text) else { throw CLIError(description: "Use something like ctrl+opt+cmd+a. It needs ctrl, opt or cmd.") }
                       settings.hotKey = combo
                   }),
        .bool("screen-default", "New sessions keep the screen on", \.keepDisplayOnByDefault),
        .bool("lid-default", "New sessions stay awake with the lid closed", \.lidClosedByDefault),
        .bool("lid-lock", "Lock the Mac when the lid closes in lid-closed mode", \.lockWhenLidCloses),
        .bool("drives", "Keep external drives from spinning down during sessions", \.keepDrivesAwake),
        SettingKey(name: "when-locked", help: "What happens when the screen locks", values: "keep | screen-sleeps | end",
                   get: {
                       switch $0.lockBehavior {
                       case .keepGoing: "keep"
                       case .letScreenSleep: "screen-sleeps"
                       case .endSessions: "end"
                       }
                   },
                   set: { settings, text in
                       switch text.lowercased() {
                       case "keep": settings.lockBehavior = .keepGoing
                       case "screen-sleeps": settings.lockBehavior = .letScreenSleep
                       case "end": settings.lockBehavior = .endSessions
                       default: throw CLIError(description: "Use keep, screen-sleeps or end.")
                       }
                   }),
        .percent("battery-floor", "On battery, turn everything off at this level", \.safety.batteryFloorPercent, range: 1...50),
        .percent("lid-battery-floor", "On battery, pause lid-closed mode at this level", \.safety.lidBatteryFloorPercent, range: 1...60),
        .bool("lid-needs-power", "Lid-closed mode only while plugged in", \.safety.lidRequiresPower),
        SettingKey(name: "lid-heat", help: "Pause lid-closed mode when the Mac runs this hot", values: "warm | hot | very-hot | off",
                   get: {
                       switch $0.safety.lidThermalCutoff {
                       case .fair: "warm"
                       case .serious: "hot"
                       case .critical: "very-hot"
                       case .nominal, nil: "off"
                       }
                   },
                   set: { settings, text in
                       switch text.lowercased() {
                       case "warm": settings.safety.lidThermalCutoff = .fair
                       case "hot": settings.safety.lidThermalCutoff = .serious
                       case "very-hot": settings.safety.lidThermalCutoff = .critical
                       case "off": settings.safety.lidThermalCutoff = nil
                       default: throw CLIError(description: "Use warm, hot, very-hot or off.")
                       }
                   }),
        .bool("links-close-lid", "Let wideawake:// links turn on lid-closed mode", \.allowLinksToCloseLid),
        .bool("resume", "Resume sessions after a restart", \.restoreSessions),
        .bool("notify", "Notify when a session ends on its own", \.notifyWhenSessionsEndOnTheirOwn),
    ]

    static func named(_ name: String) throws -> SettingKey {
        guard let key = all.first(where: { $0.name == name.lowercased() }) else {
            throw CLIError(description: "No setting called \"\(name)\". `wideawake settings` lists them.")
        }
        return key
    }
}

struct SettingsCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "settings",
        abstract: "Show or change settings.",
        discussion: "Examples:\n  wideawake settings\n  wideawake settings set countdown off\n  wideawake settings set shortcut ctrl+opt+cmd+a\n  wideawake settings set login on",
        subcommands: [List.self, Get.self, Set.self, Reset.self],
        defaultSubcommand: List.self
    )

    struct List: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "List every setting and its value.")
        @Flag(name: .long, help: "Print JSON.") var json = false

        func run() throws {
            try reportingErrors {
                let response = try AppBridge.sendChecked(.getSettings)
                guard let settings = response.settings else { throw CLIError(description: "No settings in reply.") }
                if json {
                    try Output.printJSON(settings)
                    return
                }
                let width = (SettingKey.all.map(\.name) + ["login"]).map(\.count).max() ?? 0
                let valueWidth = max(8, SettingKey.all.map { $0.get(settings).count }.max() ?? 0)
                func line(_ name: String, _ value: String, _ help: String) {
                    print(name.padding(toLength: width + 2, withPad: " ", startingAt: 0) + value.padding(toLength: valueWidth + 2, withPad: " ", startingAt: 0) + help)
                }
                line("login", response.launchAtLogin == true ? "on" : "off", "Open Wide Awake at login")
                let lidKeys: Swift.Set<String> = ["lid-default", "lid-lock", "lid-battery-floor", "lid-needs-power", "lid-heat", "links-close-lid"]
                let directOnly: Swift.Set<String> = ["drives"]
                for key in SettingKey.all where (response.lidHelper != nil || !lidKeys.contains(key.name))
                    && (response.edition != "App Store" || !directOnly.contains(key.name)) {
                    line(key.name, key.get(settings), key.help)
                }
                print("\nTriggers: \(settings.triggers.count). See `wideawake triggers`.")
            }
        }
    }

    struct Get: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Print one setting.")
        @Argument(help: "Setting name, as listed by `wideawake settings`.") var name: String

        func run() throws {
            try reportingErrors {
                let response = try AppBridge.sendChecked(.getSettings)
                if name == "login" {
                    print(response.launchAtLogin == true ? "on" : "off")
                    return
                }
                guard let settings = response.settings else { throw CLIError(description: "No settings in reply.") }
                print(try SettingKey.named(name).get(settings))
            }
        }
    }

    struct Set: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Change one setting.")
        @Argument(help: "Setting name, as listed by `wideawake settings`.") var name: String
        @Argument(help: "New value.") var value: String

        func run() throws {
            try reportingErrors {
                if name == "login" {
                    _ = try AppBridge.sendChecked(.setLaunchAtLogin(try SettingKey.parseBool(value)))
                    print("login: \(value.lowercased())")
                    return
                }
                let key = try SettingKey.named(name)
                guard var settings = try AppBridge.sendChecked(.getSettings).settings else { throw CLIError(description: "No settings in reply.") }
                try key.set(&settings, value)
                let saved = try AppBridge.sendChecked(.setSettings(settings)).settings ?? settings
                print("\(key.name): \(key.get(saved))")
            }
        }
    }

    struct Reset: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Put every setting back to its default. Triggers are kept.")

        func run() throws {
            try reportingErrors {
                guard let current = try AppBridge.sendChecked(.getSettings).settings else { throw CLIError(description: "No settings in reply.") }
                var fresh = AppSettings()
                fresh.triggers = current.triggers
                _ = try AppBridge.sendChecked(.setSettings(fresh))
                print("Settings are back to their defaults.")
            }
        }
    }
}

struct Open: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Open the menu, Settings or the diagnostics window.")

    enum Target: String, ExpressibleByArgument, CaseIterable {
        case menu, settings, diagnostics
    }

    @Argument(help: "menu, settings or diagnostics.") var target: Target = .menu
    @Argument(help: "Settings tab: general, lid, triggers, automation or about.") var tab: String?

    func run() throws {
        try reportingErrors {
            let ui: UITarget = switch target {
            case .menu: .menu
            case .settings: .settings(tab: tab)
            case .diagnostics: .diagnostics
            }
            _ = try AppBridge.sendChecked(.open(ui))
        }
    }
}

struct Lid: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Check or set up the helper that lets the Mac stay awake with the lid closed.",
        discussion: "Direct download only. `install` asks macOS to add the helper; approve it in System Settings › General › Login Items."
    )

    enum Action: String, ExpressibleByArgument, CaseIterable {
        case status, install, uninstall
    }

    @Argument(help: "status, install or uninstall.") var action: Action = .status

    func run() throws {
        try reportingErrors {
            let response = try AppBridge.sendChecked(.lidHelper(LidHelperAction(rawValue: action.rawValue)!))
            switch action {
            case .status: print("Lid helper: \(Self.describe(response.lidHelper))")
            case .install: print("Asked macOS to add the helper. \(Self.describe(response.lidHelper))")
            case .uninstall: print("Removing the helper.")
            }
            if let lid = response.status?.lid, lid != .idle { print("Lid-closed mode: \(lid.description)") }
        }
    }

    static func describe(_ availability: LidAvailability?) -> String {
        guard let availability else { return "not available" }
        return availability == .ready ? "Installed" : availability.message
    }
}

struct Version: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show the CLI and app versions.")

    func run() throws {
        let cli = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        print("wideawake \(cli)")
        if let response = try? AppBridge.send(.status, launchIfNeeded: false), let status = response.status {
            print("Wide Awake \(status.appVersion) (\(response.edition ?? "?") edition)")
        } else {
            print("Wide Awake app: not running")
        }
    }
}

struct Agents: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Print instructions for AI agents (Claude Code, Codex, Cursor and others).",
        discussion: "Paste the output into an agent's instructions file, or let the agent run this command itself."
    )

    func run() throws {
        print(AgentGuide.text)
    }
}
