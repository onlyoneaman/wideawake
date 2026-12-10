import AppKit
import ArgumentParser
import Foundation
import WideAwakeCore

struct Triggers: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "List, add or remove triggers that keep the Mac awake on their own.",
        discussion: """
        Examples:
          wideawake triggers add --name "Editing" --app "Final Cut Pro" --on-power
          wideawake triggers add --name "Work hours" --schedule "weekdays 9:00-18:00" --display
          wideawake triggers disable Editing
        """,
        subcommands: [List.self, Add.self, Remove.self, Enable.self, Disable.self],
        defaultSubcommand: List.self
    )

    static func load() throws -> (AppSettings, [Session]) {
        let response = try AppBridge.sendChecked(.getSettings)
        guard let settings = response.settings else { throw CLIError(description: "No settings in reply.") }
        return (settings, response.status?.sessions ?? [])
    }

    static func save(_ settings: AppSettings) throws {
        _ = try AppBridge.sendChecked(.setSettings(settings))
    }

    static func index(of query: String, in rules: [TriggerRule]) throws -> Int {
        let matches = rules.indices.filter {
            rules[$0].id.uuidString.lowercased().hasPrefix(query.lowercased()) || rules[$0].name.caseInsensitiveCompare(query) == .orderedSame
        }
        guard matches.count == 1 else {
            throw CLIError(description: matches.isEmpty ? "No trigger called \"\(query)\"." : "\"\(query)\" matches more than one trigger. Use its id.")
        }
        return matches[0]
    }

    struct List: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "List triggers.")
        @Flag(name: .long, help: "Print JSON.") var json = false

        func run() throws {
            try reportingErrors {
                let (settings, sessions) = try Triggers.load()
                if json {
                    try Output.printJSON(settings.triggers)
                    return
                }
                guard !settings.triggers.isEmpty else {
                    print("No triggers. Add one with `wideawake triggers add`.")
                    return
                }
                for rule in settings.triggers {
                    let active = sessions.contains { $0.end.triggerRuleID == rule.id }
                    var flags = [rule.enabled ? (active ? "active" : "on") : "off"]
                    if rule.options.keepDisplayOn { flags.append("screen on") }
                    if rule.options.lidClosed { flags.append("lid-closed mode") }
                    print("\(rule.id.uuidString.prefix(8).lowercased())  \(rule.name) [\(flags.joined(separator: ", "))]")
                    print("          while " + rule.conditions.map(\.description).joined(separator: " and "))
                }
            }
        }
    }

    struct Add: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Add a trigger. Every condition you give must hold.")

        @Option(name: .long, help: "Name shown in the menu.") var name: String?
        @Option(name: .long, help: "While this app is open (name or bundle id).") var app: [String] = []
        @Flag(name: .long, help: "While plugged in.") var onPower = false
        @Option(name: .long, help: "While the battery is above this percentage.") var batteryAbove: Int?
        @Flag(name: .long, help: "While an external display is connected.") var externalDisplay = false
        @Option(name: .long, help: "While this drive is connected (its name in Finder).") var drive: [String] = []
        @Option(name: .long, help: "During a schedule, like \"weekdays 9:00-18:00\" or \"mon,thu 20:00-23:30\".") var schedule: String?
        @OptionGroup var flags: SessionFlags
        @Flag(name: .long, help: "Add it switched off.") var disabled = false

        func run() throws {
            try reportingErrors {
                var conditions: [TriggerCondition] = []
                for app in app { conditions.append(try Self.appCondition(app)) }
                if onPower { conditions.append(.onPower) }
                if let batteryAbove {
                    guard (1...99).contains(batteryAbove) else { throw CLIError(description: "Battery level must be 1 to 99.") }
                    conditions.append(.batteryAbove(percent: batteryAbove))
                }
                if externalDisplay { conditions.append(.externalDisplay) }
                for drive in drive { conditions.append(.volumeMounted(name: drive)) }
                if let schedule {
                    guard let condition = ScheduleParser.parse(schedule) else {
                        throw CLIError(description: "Can't read \"\(schedule)\". Try \"weekdays 9:00-18:00\".")
                    }
                    conditions.append(condition)
                }
                guard !conditions.isEmpty else { throw CLIError(description: "Give at least one condition, like --app or --schedule. See --help.") }

                var (settings, _) = try Triggers.load()
                let rule = TriggerRule(name: name ?? conditions[0].title, enabled: !disabled, conditions: conditions, options: flags.options)
                settings.triggers.append(rule)
                try Triggers.save(settings)
                print("Added \(rule.id.uuidString.prefix(8).lowercased())  \(rule.name): while " + conditions.map(\.description).joined(separator: " and "))
            }
        }

        static func appCondition(_ query: String) throws -> TriggerCondition {
            let workspace = NSWorkspace.shared
            if let url = workspace.urlForApplication(withBundleIdentifier: query) {
                return .appRunning(bundleID: query, name: displayName(url))
            }
            if let running = workspace.runningApplications.first(where: { $0.localizedName?.caseInsensitiveCompare(query) == .orderedSame }),
               let id = running.bundleIdentifier {
                return .appRunning(bundleID: id, name: running.localizedName ?? query)
            }
            for folder in ["/Applications", "/System/Applications", NSHomeDirectory() + "/Applications"] {
                let url = URL(fileURLWithPath: folder).appendingPathComponent(query.hasSuffix(".app") ? query : query + ".app")
                if let id = Bundle(url: url)?.bundleIdentifier { return .appRunning(bundleID: id, name: displayName(url)) }
            }
            throw CLIError(description: "Can't find an app called \"\(query)\". Use its bundle id, like com.apple.FinalCut.")
        }

        static func displayName(_ url: URL) -> String {
            FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        }
    }

    struct Remove: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Delete a trigger.")
        @Argument(help: "Trigger name or id.") var trigger: String

        func run() throws {
            try reportingErrors {
                var (settings, _) = try Triggers.load()
                let removed = settings.triggers.remove(at: try Triggers.index(of: trigger, in: settings.triggers))
                try Triggers.save(settings)
                print("Removed \(removed.name).")
            }
        }
    }

    struct Enable: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Switch a trigger on.")
        @Argument(help: "Trigger name or id.") var trigger: String
        func run() throws { try Triggers.setEnabled(trigger, true) }
    }

    struct Disable: ParsableCommand {
        static let configuration = CommandConfiguration(abstract: "Switch a trigger off.")
        @Argument(help: "Trigger name or id.") var trigger: String
        func run() throws { try Triggers.setEnabled(trigger, false) }
    }

    static func setEnabled(_ query: String, _ enabled: Bool) throws {
        try reportingErrors {
            var (settings, _) = try load()
            let index = try index(of: query, in: settings.triggers)
            settings.triggers[index].enabled = enabled
            try save(settings)
            print("\(settings.triggers[index].name) is \(enabled ? "on" : "off").")
        }
    }
}
