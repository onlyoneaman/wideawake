import Foundation
import IOKit.ps
import os
import WideAwakeCore
import Security

let log = Logger(subsystem: AppIDs.helperLabel, category: "helper")

/// Owns the system-wide `SleepDisabled` flag on behalf of connected apps.
/// The flag is on while at least one live connection asks for it. A marker file records that
/// this helper set it, so after a crash or reboot the helper turns it back off at launch, and it
/// never turns off a flag the user set by hand.
final class LidState: @unchecked Sendable {
    private let queue = DispatchQueue(label: "wideawake.helper.state")
    private var holders: Set<ObjectIdentifier> = []
    private let markerURL = URL(fileURLWithPath: "/Library/Application Support/WideAwake/helper-owns-sleepdisabled")

    func recoverAtLaunch() {
        queue.sync {
            guard FileManager.default.fileExists(atPath: markerURL.path) else { return }
            log.notice("Found marker from a previous run; turning sleep back on")
            if let error = setSleepDisabled(false) { log.error("Recovery failed: \(error, privacy: .public)") }
            try? FileManager.default.removeItem(at: markerURL)
        }
    }

    func set(_ enabled: Bool, holder: ObjectIdentifier) -> String? {
        queue.sync {
            if enabled { holders.insert(holder) } else { holders.remove(holder) }
            return reconcile()
        }
    }

    /// macOS resets SleepDisabled when the power source changes on Apple Silicon, so while
    /// anyone holds lid-closed mode, put it back whenever it has been switched off. With no
    /// holders, retry a switch-off that failed earlier, or nothing would ever undo it.
    func reassertIfNeeded() {
        queue.sync {
            guard FileManager.default.fileExists(atPath: markerURL.path) else { return }
            if holders.isEmpty {
                log.notice("Retrying a failed switch-off")
                if let error = reconcile() { log.error("Retry failed: \(error, privacy: .public)") }
                return
            }
            guard !SleepDiagnostics.isSleepDisabled() else { return }
            log.notice("SleepDisabled was reset by the system; turning it back on")
            if let error = setSleepDisabled(true) { log.error("Reassert failed: \(error, privacy: .public)") }
        }
    }

    /// An app update replaces this binary, but launchd keeps the old process running. Once nobody
    /// holds lid-closed mode, exit so launchd starts the new one on the next connection.
    func exitIfReplaced(launchedFile: FileIdentity?) {
        queue.sync {
            guard holders.isEmpty, !FileManager.default.fileExists(atPath: markerURL.path),
                  let launchedFile, FileIdentity.ofRunningExecutable() != launchedFile else { return }
            log.notice("Helper binary was replaced; exiting so launchd starts the new one")
            exit(0)
        }
    }

    func release(holder: ObjectIdentifier) {
        queue.sync {
            guard holders.remove(holder) != nil else { return }
            log.notice("Client went away; releasing its lid-closed hold")
            if let error = reconcile() {
                log.error("Release failed: \(error, privacy: .public)")
                return
            }
            // The app is gone, so nobody else will put a closed Mac to sleep.
            if holders.isEmpty, PowerRegistry.lidClosed == true, PowerRegistry.lidClosingCausesSleep == true {
                log.notice("Lid is closed; sleeping")
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
                process.arguments = ["sleepnow"]
                try? process.run()
            }
        }
    }

    private func reconcile() -> String? {
        let owned = FileManager.default.fileExists(atPath: markerURL.path)
        if !holders.isEmpty {
            if owned { return nil }
            if SleepDiagnostics.isSleepDisabled() {
                log.notice("SleepDisabled was already on, set by someone else; leaving it to them")
                return nil
            }
            do {
                try FileManager.default.createDirectory(at: markerURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data().write(to: markerURL)
            } catch {
                return "Could not record helper state: \(error.localizedDescription)"
            }
            if let error = setSleepDisabled(true) {
                // pmset may have applied it anyway; the flag was off before this, so it is ours to undo.
                if setSleepDisabled(false) == nil { try? FileManager.default.removeItem(at: markerURL) }
                return error
            }
            return nil
        }
        guard owned else { return nil }
        let error = setSleepDisabled(false)
        if error == nil { try? FileManager.default.removeItem(at: markerURL) }
        return error
    }

    private func setSleepDisabled(_ disabled: Bool) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-a", "disablesleep", disabled ? "1" : "0"]
        let pipe = Pipe()
        process.standardError = pipe
        process.standardOutput = FileHandle.nullDevice
        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        do {
            try process.run()
        } catch {
            return "pmset could not run: \(error.localizedDescription)"
        }
        // A hung pmset would otherwise block this queue, and with it every later request.
        if finished.wait(timeout: .now() + 10) == .timedOut {
            process.terminate()
            return "pmset didn't finish within 10 seconds."
        }
        guard process.terminationStatus == 0 else {
            let detail = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            return "pmset failed (\(process.terminationStatus)): \(detail.trimmingCharacters(in: .whitespacesAndNewlines))"
        }
        // The I/O Registry can lag the preference pmset just wrote.
        var settled = SleepDiagnostics.isSleepDisabled() == disabled
        for _ in 0..<20 where !settled {
            Thread.sleep(forTimeInterval: 0.1)
            settled = SleepDiagnostics.isSleepDisabled() == disabled
        }
        guard settled else {
            return "pmset ran but SleepDisabled is still \(disabled ? "off" : "on")."
        }
        log.notice("SleepDisabled is now \(disabled ? 1 : 0)")
        return nil
    }
}

/// The file behind a path, so a replaced binary at the same path reads as different.
struct FileIdentity: Equatable, Sendable {
    var inode: UInt64
    var modified: Date

    static func ofRunningExecutable() -> FileIdentity? {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        guard proc_pidpath(getpid(), &buffer, UInt32(buffer.count)) > 0 else { return nil }
        let path = String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: path),
              let inode = (attributes[.systemFileNumber] as? NSNumber)?.uint64Value,
              let modified = attributes[.modificationDate] as? Date
        else { return nil }
        return FileIdentity(inode: inode, modified: modified)
    }
}

final class LidService: NSObject, LidHelperProtocol {
    private let state: LidState
    private let holder: ObjectIdentifier

    init(state: LidState, holder: ObjectIdentifier) {
        self.state = state
        self.holder = holder
    }

    func setLidAwake(_ enabled: Bool, reply: @escaping @Sendable (String?) -> Void) {
        reply(state.set(enabled, holder: holder))
    }

    func status(reply: @escaping @Sendable (Bool, String) -> Void) {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        reply(SleepDiagnostics.isSleepDisabled(), version)
    }
}

final class ListenerDelegate: NSObject, NSXPCListenerDelegate {
    let state = LidState()
    let clientRequirement: String?

    override init() {
        clientRequirement = ListenerDelegate.makeClientRequirement()
        super.init()
    }

    /// Only the Wide Awake app signed by the same team as this helper may connect.
    static func makeClientRequirement() -> String? {
        var code: SecCode?
        var staticCode: SecStaticCode?
        var info: CFDictionary?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode,
              SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let team = (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
        else { return nil }
        return "anchor apple generic and identifier \"\(AppIDs.appBundleID)\" and certificate leaf[subject.OU] = \"\(team)\""
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        guard let clientRequirement else {
            log.error("Helper has no team identifier; refusing all clients. Sign it with a development team.")
            return false
        }
        connection.setCodeSigningRequirement(clientRequirement)
        let holder = ObjectIdentifier(connection)
        connection.exportedInterface = NSXPCInterface(with: LidHelperProtocol.self)
        connection.exportedObject = LidService(state: state, holder: holder)
        let state = state
        connection.invalidationHandler = { state.release(holder: holder) }
        connection.interruptionHandler = { state.release(holder: holder) }
        connection.resume()
        return true
    }
}

let delegate = ListenerDelegate()
delegate.state.recoverAtLaunch()

let state = delegate.state
let launchedFile = FileIdentity.ofRunningExecutable()
let watchdog = DispatchSource.makeTimerSource(queue: .global())
watchdog.schedule(deadline: .now() + 5, repeating: 5, leeway: .seconds(1))
// Top-level closures are main-actor isolated; this one runs on a global queue.
watchdog.setEventHandler { @Sendable [state] in
    state.reassertIfNeeded()
    state.exitIfReplaced(launchedFile: launchedFile)
}
watchdog.resume()

if let source = IOPSNotificationCreateRunLoopSource({ _ in
    DispatchQueue.global().asyncAfter(deadline: .now() + 0.5) { state.reassertIfNeeded() }
}, nil)?.takeRetainedValue() {
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
}
let listener = NSXPCListener(machServiceName: AppIDs.helperMachService)
listener.delegate = delegate
listener.resume()
log.notice("Wide Awake helper listening")
CFRunLoopRun()
