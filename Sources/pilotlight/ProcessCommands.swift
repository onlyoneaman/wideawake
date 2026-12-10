import AppKit
import ArgumentParser
import Foundation
import PilotCore

/// Keeps the Mac awake for as long as this CLI process runs. The app holds the session while
/// the connection stays open; if the app is missing or quits, this process holds power
/// assertions itself and reconnects when it can.
final class CommandHold: @unchecked Sendable {
    private let request: SessionRequest
    private let lock = NSLock()
    private var held: HeldSession?
    private var local: PowerAssertions?
    private var retry: DispatchSourceTimer?
    private var ended = false

    init(name: String, flags: SessionFlags) {
        request = SessionRequest(end: .client(name: name), options: flags.options, source: .cli, label: flags.label)
        if !connect(launchIfNeeded: true) {
            holdLocally(reason: "the Pilot Light app isn't available")
        }
    }

    private func connect(launchIfNeeded: Bool) -> Bool {
        do {
            let held: HeldSession
            do {
                held = try ControlClient.hold(request)
            } catch ControlSocketError.appNotRunning where launchIfNeeded {
                try AppBridge.launchApp()
                held = try ControlClient.hold(request)
            }
            held.onDrop { [weak self] in self?.dropped() }
            lock.withLock {
                self.held = held
                self.local?.release()
                self.local = nil
                self.retry?.cancel()
                self.retry = nil
            }
            return true
        } catch ControlSocketError.refused(let message) {
            Output.printError(message)
            return false
        } catch {
            return false
        }
    }

    private func dropped() {
        guard !lock.withLock({ ended }) else { return }
        holdLocally(reason: "Pilot Light quit")
    }

    private func holdLocally(reason: String) {
        lock.lock()
        defer { lock.unlock() }
        guard !ended, local == nil else { return }
        held = nil
        Output.printError("\(reason), so this terminal is keeping the Mac awake until the command ends.")
        if request.options.lidClosed {
            Output.printError("closing the lid will still put the Mac to sleep.")
        }
        let assertions = PowerAssertions()
        try? assertions.apply(system: true, display: request.options.keepDisplayOn, name: request.label ?? request.end.clientName)
        local = assertions

        let timer = DispatchSource.makeTimerSource(queue: .global())
        timer.schedule(deadline: .now() + 3, repeating: 3)
        timer.setEventHandler { [weak self] in _ = self?.connect(launchIfNeeded: false) }
        retry = timer
        timer.resume()
    }

    func end() {
        lock.lock()
        ended = true
        let held = held, local = local, retry = retry
        self.held = nil
        self.local = nil
        self.retry = nil
        lock.unlock()
        retry?.cancel()
        held?.release()
        local?.release()
    }
}

extension EndCondition {
    var clientName: String {
        if case .client(let name) = self { return name }
        return "command"
    }
}

struct Run: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Run a command and stay awake until it exits.",
        discussion: "Exits with the command's own status. Example: pilotlight run --lid -- ./train.sh --epochs 40"
    )

    @OptionGroup var flags: SessionFlags

    @Argument(parsing: .captureForPassthrough, help: "The command to run, after `--`.")
    var command: [String] = []

    private var arguments: [String] { command.first == "--" ? Array(command.dropFirst()) : command }

    func validate() throws {
        if arguments.isEmpty { throw ValidationError("Give a command to run, for example: pilotlight run -- make build") }
    }

    func run() throws {
        let arguments = arguments
        let child = Process()
        child.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        child.arguments = arguments

        // Ctrl-C reaches the child through the terminal; this process waits for it to finish.
        signal(SIGINT, SIG_IGN)
        signal(SIGQUIT, SIG_IGN)
        let forwarded = [SIGTERM, SIGHUP].map { number -> DispatchSourceSignal in
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .global())
            source.setEventHandler { if child.isRunning { kill(child.processIdentifier, number) } }
            source.resume()
            return source
        }
        defer { forwarded.forEach { $0.cancel() } }

        let hold = CommandHold(name: arguments.joined(separator: " "), flags: flags)
        do {
            try child.run()
        } catch {
            hold.end()
            Output.printError("could not start \(arguments[0]): \(error.localizedDescription)")
            throw ExitCode(127)
        }
        child.waitUntilExit()
        hold.end()

        if child.terminationReason == .uncaughtSignal { throw ExitCode(128 + child.terminationStatus) }
        throw ExitCode(child.terminationStatus)
    }
}

struct Wait: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Stay awake until a running process exits.",
        discussion: "Runs in the foreground; add & to send it to the background. Example: pilotlight wait $(pgrep -n ffmpeg) &"
    )

    @Argument(help: "Process id to wait for.")
    var pid: Int32

    @OptionGroup var flags: SessionFlags

    func run() throws {
        guard let identity = ProcessInspector.identity(of: pid) else {
            Output.printError("no running process has pid \(pid).")
            throw ExitCode(CLIExit.failure)
        }
        let exited = DispatchSemaphore(value: 0)
        let source = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: .global())
        source.setEventHandler { exited.signal() }
        source.resume()

        let hold = CommandHold(name: "\(identity.name) (pid \(pid))", flags: flags)
        print("Awake until \(identity.name) (pid \(pid)) exits.")
        if ProcessInspector.isAlive(identity) { exited.wait() }
        source.cancel()
        hold.end()
        print("\(identity.name) exited. The Mac can sleep again.")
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
        abstract: "Stay awake while a file or folder keeps changing, like a download or an export.",
        discussion: "Ends when the path stops changing for the idle time, or disappears (a finished browser download renames its file)."
    )

    @Argument(help: "File or folder to watch.")
    var path: String

    @Option(name: .long, help: "How long it may sit unchanged before the Mac can sleep again.")
    var idle = "2m"

    @OptionGroup var flags: SessionFlags

    func run() throws {
        let absolute = URL(fileURLWithPath: (path as NSString).expandingTildeInPath).standardizedFileURL.path
        guard var last = FileActivityReader.snapshot(atPath: absolute) else {
            Output.printError("nothing at \(absolute).")
            throw ExitCode(CLIExit.failure)
        }
        let idleSeconds: TimeInterval
        do { idleSeconds = try DurationParser.parse(idle) } catch let error as DurationParseError {
            Output.printError(error.description)
            throw ExitCode(CLIExit.failure)
        }

        let name = (absolute as NSString).lastPathComponent
        let hold = CommandHold(name: "watching \(name)", flags: flags)
        print("Awake while \(name) keeps changing.")
        var changedAt = Date()
        while true {
            Thread.sleep(forTimeInterval: min(5, idleSeconds / 4))
            guard let snapshot = FileActivityReader.snapshot(atPath: absolute) else {
                print("\(name) is gone, so it finished.")
                break
            }
            if snapshot != last {
                last = snapshot
                changedAt = Date()
            } else if Date().timeIntervalSince(changedAt) >= idleSeconds {
                print("\(name) hasn't changed for \(RemainingFormatter.string(for: idleSeconds)).")
                break
            }
        }
        hold.end()
    }
}

struct Why: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show which apps are keeping the Mac or its screen awake.")

    @Flag(name: .long, help: "Print JSON.")
    var json = false

    func run() throws {
        let report = SleepDiagnostics.report(excludingPID: getpid())
        if json {
            try Output.printJSON(report)
            return
        }
        if report.sleepDisabled {
            print("Sleep is switched off system-wide (pmset disablesleep), so the Mac won't sleep even with the lid closed.")
            print("If Pilot Light's lid-closed mode isn't on, something else did this. `sudo pmset -a disablesleep 0` undoes it.\n")
        }
        if report.blockers.isEmpty {
            print(report.sleepDisabled ? "No app is holding the Mac awake." : "Nothing is keeping the Mac awake. It sleeps on its usual schedule.")
            return
        }
        print("Keeping the Mac awake:")
        for blocker in report.blockers {
            let scope = blocker.blocksDisplay ? "Mac and screen" : "Mac"
            let reasons = blocker.reasons.isEmpty ? "" : ": " + blocker.reasons.joined(separator: "; ")
            let from = blocker.parent.map { ", started by \($0)" } ?? ""
            print("  \(blocker.process) (pid \(blocker.pid)\(from)), \(scope)\(reasons)")
        }
    }
}
