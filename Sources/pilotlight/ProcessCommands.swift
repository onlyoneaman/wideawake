import AppKit
import ArgumentParser
import Foundation
import PilotCore

struct Run: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Run a command and stay awake until it exits.",
        discussion: "Exits with the command's own exit status. Example: pilotlight run --lid -- ./train.sh --epochs 40"
    )

    @OptionGroup var flags: SessionFlags

    @Argument(parsing: .captureForPassthrough, help: "The command to run, after `--`.")
    var command: [String] = []

    private var arguments: [String] { command.first == "--" ? Array(command.dropFirst()) : command }

    func validate() throws {
        if arguments.isEmpty { throw ValidationError("Give a command to run, for example: pilotlight run -- make build") }
    }

    func run() throws {
        let child = Process()
        child.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        child.arguments = arguments

        signal(SIGINT, SIG_IGN)
        signal(SIGQUIT, SIG_IGN)
        let forwarded = [SIGTERM, SIGHUP].map { number -> DispatchSourceSignal in
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { if child.isRunning { kill(child.processIdentifier, number) } }
            source.resume()
            return source
        }
        defer { forwarded.forEach { $0.cancel() } }

        do {
            try child.run()
        } catch {
            Output.printError("could not start \(arguments[0]): \(error.localizedDescription)")
            throw ExitCode(127)
        }

        let label = flags.label ?? arguments.joined(separator: " ")
        let hold = SessionHold(label: label, flags: flags, pid: child.processIdentifier)

        child.waitUntilExit()
        hold.end()

        if child.terminationReason == .uncaughtSignal {
            throw ExitCode(128 + child.terminationStatus)
        }
        throw ExitCode(child.terminationStatus)
    }
}

/// Keeps the Mac awake for a process: through the app when possible, otherwise with
/// assertions held by this CLI process (no lid-closed mode, nothing shown in the menu bar).
final class SessionHold {
    private var sessionID: UUID?
    private var local: PowerAssertions?

    init(label: String, flags: SessionFlags, pid: Int32) {
        guard let identity = ProcessInspector.identity(of: pid) else { return }
        var named = identity
        named.name = label
        let request = SessionRequest(end: .process(named), options: flags.options, source: .cli, label: label)
        do {
            let response = try AppBridge.send(.start(request))
            if let error = response.error { throw CLIError(description: error) }
            sessionID = response.session?.id
        } catch {
            let reason = (error as? CLIError)?.code == CLIExit.unavailable ? "the Pilot Light app isn't available" : "\(error)"
            Output.printError("\(reason), so this terminal is keeping the Mac awake instead.")
            if flags.lid { Output.printError("lid-closed mode needs the Pilot Light app; the Mac will sleep if you close the lid.") }
            let assertions = PowerAssertions()
            try? assertions.apply(system: true, display: flags.display, name: label)
            local = assertions
        }
    }

    func end() {
        if let sessionID { _ = try? ControlClient.send(.stop(id: sessionID)) }
        local?.release()
    }
}

struct Wait: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Stay awake while an existing process runs.")

    @Argument(help: "Process id to wait for.")
    var pid: Int32

    @OptionGroup var flags: SessionFlags

    func run() throws {
        try reportingErrors {
            guard let identity = ProcessInspector.identity(of: pid) else {
                throw CLIError(description: "No running process has pid \(pid).")
            }
            let label = flags.label ?? "\(identity.name) (pid \(pid))"
            let request = SessionRequest(end: .process(identity), options: flags.options, source: .cli, label: label)
            let response = try AppBridge.sendChecked(.start(request))
            if let session = response.session { print("Awake while \(identity.name) runs. " + Output.describe(session)) }
        }
    }
}

struct WhileApp: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "app", abstract: "Stay awake while an app is open.")

    @Argument(help: "App name (\"Final Cut Pro\") or bundle id (com.apple.FinalCut).")
    var app: String

    @OptionGroup var flags: SessionFlags

    func run() throws {
        try reportingErrors {
            let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
            let match = running.first { $0.bundleIdentifier == app }
                ?? running.first { $0.localizedName?.caseInsensitiveCompare(app) == .orderedSame }
            guard let match, let bundleID = match.bundleIdentifier else {
                throw CLIError(description: "\(app) is not open. Open it first, then run this again.")
            }
            let name = match.localizedName ?? bundleID
            let request = SessionRequest(end: .app(bundleID: bundleID, name: name), options: flags.options, source: .cli, label: flags.label)
            let response = try AppBridge.sendChecked(.start(request))
            if let session = response.session { print("Awake while \(name) is open. " + Output.describe(session)) }
        }
    }
}

struct Watch: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Stay awake while a file or folder keeps changing, such as a download or an export.",
        discussion: "The session ends when the path stops changing for the idle time, or disappears (a finished browser download renames its file)."
    )

    @Argument(help: "File or folder to watch.")
    var path: String

    @Option(name: .long, help: "How long it may sit unchanged before the session ends.")
    var idle = "2m"

    @OptionGroup var flags: SessionFlags

    func run() throws {
        try reportingErrors {
            let absolute = URL(fileURLWithPath: (path as NSString).expandingTildeInPath).standardizedFileURL.path
            guard FileManager.default.fileExists(atPath: absolute) else { throw CLIError(description: "Nothing at \(absolute).") }
            let idleSeconds: TimeInterval
            do { idleSeconds = try DurationParser.parse(idle) } catch let error as DurationParseError { throw CLIError(description: error.description) }
            let request = SessionRequest(end: .fileActivity(path: absolute, idleSeconds: idleSeconds), options: flags.options, source: .cli, label: flags.label)
            let response = try AppBridge.sendChecked(.start(request))
            if let session = response.session { print("Awake while it changes. " + Output.describe(session)) }
        }
    }
}

struct Why: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show which processes are keeping the Mac (or its screen) awake.")

    @Flag(name: .long, help: "Print JSON.")
    var json = false

    func run() throws {
        let report = SleepDiagnostics.report(excludingPID: getpid())
        if json {
            try Output.printJSON(report)
            return
        }
        if report.sleepDisabled {
            print("Sleep is turned off system-wide (pmset disablesleep 1). The Mac will not sleep, even with the lid closed.")
            print("If Pilot Light's lid-closed mode is not on, something else set this. `sudo pmset -a disablesleep 0` turns sleep back on.\n")
        }
        if report.blockers.isEmpty {
            print(report.sleepDisabled ? "No app is holding the Mac awake." : "Nothing is keeping the Mac awake. It will sleep on its normal schedule.")
            return
        }
        print("Keeping the Mac awake:")
        for blocker in report.blockers {
            let scope = blocker.blocksDisplay ? "system + screen" : "system"
            let reasons = blocker.reasons.isEmpty ? "" : ": " + blocker.reasons.joined(separator: "; ")
            print("  \(blocker.process) (pid \(blocker.pid)), \(scope)\(reasons)")
        }
    }
}
