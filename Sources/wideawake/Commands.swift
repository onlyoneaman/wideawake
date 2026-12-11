import ArgumentParser
import Foundation
import WideAwakeCore

@main
struct WideAwakeCLI: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "wideawake",
        abstract: "Keep your Mac awake from the terminal. Works with the Wide Awake menu bar app.",
        discussion: """
        Examples:
          wideawake on                 stay awake until you turn it off
          wideawake on 2h --display    stay awake for 2 hours and keep the screen on
          wideawake on --until 18:30   stay awake until 6:30 pm
          wideawake run -- make build  stay awake while a command runs
          wideawake wait 4242          stay awake while process 4242 runs
          wideawake off                turn the current session off
          wideawake why                show what is keeping the Mac awake
          wideawake triggers           list triggers; `triggers add --help` to make one
          wideawake settings           list settings; `settings set countdown off`
          wideawake agents             instructions for AI agents
        """,
        subcommands: [
            On.self, Off.self, Toggle.self, Extend.self, Status.self,
            Run.self, Wait.self, WhileApp.self, Watch.self,
            Triggers.self, SettingsCommand.self, Open.self, Lid.self, Why.self, Stats.self, Agents.self, MCP.self, Version.self,
        ],
        defaultSubcommand: Status.self
    )
}

struct SessionFlags: ParsableArguments {
    @Flag(name: [.customShort("d"), .long], help: "Keep the screen on too, not just the system.")
    var display = false

    @Flag(name: .long, help: "Stay awake with the lid closed (needs the lid helper).")
    var lid = false

    @Option(name: .long, help: "A label shown in the menu and in `pmset -g assertions`.")
    var label: String?

    @Option(name: .long, help: "When the session ends by itself and nothing else keeps the Mac awake: sleep, lock or shutdown.",
            transform: { text in
                guard let action = EndAction(rawValue: text.lowercased()) else { throw ValidationError("Use sleep, lock or shutdown.") }
                return action
            })
    var then: EndAction?

    var options: SessionOptions { SessionOptions(keepDisplayOn: display, lidClosed: lid, then: then) }
}

func reportingErrors(_ body: () throws -> Void) throws {
    do {
        try body()
    } catch let error as CLIError {
        Output.printError(error.description)
        throw ExitCode(error.code)
    } catch let error as ControlSocketError {
        Output.printError(error.description)
        throw ExitCode(CLIExit.unavailable)
    }
}

struct On: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Start a session: indefinite, for a duration, or until a time.")

    @Argument(help: "How long: 45m, 2h, 1h30m, 1:30, or plain minutes. Omit to stay awake until turned off.")
    var duration: String?

    @Option(name: .long, help: "Clock time to stop at, like 18:30 or 6:30pm.")
    var until: String?

    @OptionGroup var flags: SessionFlags

    func validate() throws {
        if duration != nil, until != nil { throw ValidationError("Give a duration or --until, not both.") }
    }

    func run() throws {
        try reportingErrors {
            let request = try makeRequest()
            let response = try AppBridge.sendChecked(.start(request))
            if let text = Output.sessionText(response, prefix: "Awake. ") { print(text) }
        }
    }

    func makeRequest() throws -> SessionRequest {
        try Self.request(duration: duration, until: until, options: flags.options, label: flags.label, source: .cli)
    }

    static func request(duration: String?, until: String?, options: SessionOptions, label: String?, source: SessionSource) throws -> SessionRequest {
        let now = Date()
        let end: EndCondition
        if let until {
            guard let date = TimeOfDayParser.nextOccurrence(of: until, after: now) else {
                throw CLIError(description: "Can't read \"\(until)\" as a time. Try 18:30 or 6:30pm.")
            }
            end = .until(date)
        } else if let duration {
            do {
                end = .until(now.addingTimeInterval(try DurationParser.parse(duration)))
            } catch let error as DurationParseError {
                throw CLIError(description: error.description)
            }
        } else {
            end = .indefinite
        }
        return SessionRequest(end: end, options: options, source: source, label: label)
    }
}

struct Off: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "End the current session, one session by id, or all of them.")

    @Argument(help: "Session id (the first few characters are enough). Omit to end the main session.")
    var id: String?

    @Flag(name: .shortAndLong, help: "End every session, including ones started by commands and triggers.")
    var all = false

    func run() throws {
        try reportingErrors {
            let status = try AppBridge.sendChecked(.status).status
            let sessions = status?.sessions ?? []
            if all {
                _ = try AppBridge.sendChecked(.stopAll)
                print(sessions.isEmpty ? "Nothing was running." : "Ended \(sessions.count) session\(sessions.count == 1 ? "" : "s"). The Mac can sleep again.")
                return
            }
            let target: Session?
            if let id {
                let matches = sessions.filter { $0.id.uuidString.lowercased().hasPrefix(id.lowercased()) }
                guard matches.count <= 1 else { throw CLIError(description: "\"\(id)\" matches more than one session. Use more characters.") }
                target = matches.first
                guard target != nil else { throw CLIError(description: "No session starts with \"\(id)\". See `wideawake status`.") }
            } else {
                target = sessions.first { SessionEngine.isPrimary($0.request) } ?? (sessions.count == 1 ? sessions.first : nil)
            }
            guard let target else {
                if sessions.isEmpty {
                    print("Nothing was running.")
                } else {
                    print("No main session. Other sessions keep the Mac awake:")
                    for session in sessions { print("  " + Output.describe(session)) }
                    print("End one with `wideawake off <id>` or all with `wideawake off --all`.")
                }
                return
            }
            _ = try AppBridge.sendChecked(.stop(id: target.id))
            let others = sessions.count - 1
            print("Ended: \(target.summary)." + (others > 0 ? " \(others) other session\(others == 1 ? " is" : "s are") still running." : " The Mac can sleep again."))
        }
    }
}

struct Toggle: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Turn the main session on or off.")

    @Argument(help: "Duration to use when turning on. Omit for indefinite.")
    var duration: String?

    @OptionGroup var flags: SessionFlags

    func run() throws {
        try reportingErrors {
            var on = On()
            on.duration = duration
            on.flags = flags
            let response = try AppBridge.sendChecked(.toggle(try on.makeRequest()))
            if let text = Output.sessionText(response, prefix: "Awake. ") {
                print(text)
            } else {
                print("Turned off.")
            }
        }
    }
}

struct Extend: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Add time to the running timed session.")

    @Argument(help: "How much to add: 15m, 1h, ...")
    var duration: String

    func run() throws {
        try reportingErrors {
            let seconds: TimeInterval
            do { seconds = try DurationParser.parse(duration) } catch let error as DurationParseError { throw CLIError(description: error.description) }
            let response = try AppBridge.sendChecked(.extend(seconds: seconds))
            guard let text = Output.sessionText(response) else { throw CLIError(description: "No main session is running. Start one with `wideawake on`.") }
            print(text)
        }
    }
}

struct Status: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show running sessions, lid-closed mode, battery and heat.")

    @Flag(name: .long, help: "Print JSON.")
    var json = false

    func run() throws {
        try reportingErrors {
            let response: ControlResponse
            do {
                response = try AppBridge.send(.status, launchIfNeeded: false)
            } catch ControlSocketError.appNotRunning {
                if json {
                    try Output.printJSON(["running": false])
                } else {
                    print("Wide Awake is not running. `wideawake on` starts it.")
                }
                return
            }
            guard let status = response.status else { throw CLIError(description: response.error ?? "No status in reply.") }
            if json { try Output.printJSON(status) } else { Output.printStatus(status) }
        }
    }
}
