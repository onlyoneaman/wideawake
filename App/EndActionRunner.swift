import AppKit
import OSLog
import WideAwakeCore

/// Runs a session's "then" action once it ends by itself and nothing else is keeping the Mac awake.
@MainActor
final class EndActionRunner {
    static let shutdownDelay: Duration = .seconds(60)

    private let notifier: Notifier
    private let log = Logger(subsystem: AppIDs.appBundleID, category: "end-action")
    private var pending: Task<Void, Never>?

    init(notifier: Notifier) {
        self.notifier = notifier
    }

    static var isAvailable: Bool {
        #if APP_STORE
        false
        #else
        true
        #endif
    }

    func handle(_ event: SessionEvent, coordinator: Coordinator) {
        if event.kind == .started, pending != nil {
            pending?.cancel()
            pending = nil
            return
        }
        guard Self.isAvailable, case .ended(let reason) = event.kind, reason.runsEndAction,
              let action = event.session?.options.then else { return }
        pending?.cancel()
        pending = Task { [weak self] in
            // The coordinator publishes its session list after it finishes the refresh that ended this one.
            await Task.yield()
            guard let self, !Task.isCancelled, coordinator.sessions.isEmpty else { return }
            if action == .shutDown {
                self.notifier.shuttingDownSoon()
                self.log.notice("Shutting down in 60 seconds unless a session starts")
                try? await Task.sleep(for: Self.shutdownDelay)
                guard !Task.isCancelled, coordinator.sessions.isEmpty else {
                    self.log.notice("Shut down canceled: a session started")
                    return
                }
            }
            self.pending = nil
            let notifier = self.notifier
            if let error = Self.perform(action, onFailure: { notifier.endActionFailed(.shutDown, $0) }) {
                self.log.error("End action \(action.rawValue, privacy: .public) failed: \(error, privacy: .public)")
                self.notifier.endActionFailed(action, error)
            }
        }
    }

    private static func perform(_ action: EndAction, onFailure: @escaping @MainActor (String) -> Void) -> String? {
        #if APP_STORE
        return nil
        #else
        switch action {
        case .sleep:
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
            process.arguments = ["sleepnow"]
            do { try process.run() } catch { return error.localizedDescription }
            return nil
        case .lock:
            return ScreenLocker.lock()
        case .shutDown:
            // osascript runs in the background, so the app stays responsive while macOS asks for permission.
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = ["-e", "tell application \"System Events\" to shut down"]
            let errors = Pipe()
            process.standardError = errors
            process.terminationHandler = { finished in
                guard finished.terminationStatus != 0 else { return }
                let message = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                Task { @MainActor in
                    Logger(subsystem: AppIDs.appBundleID, category: "end-action").error("Shut down failed: \(message, privacy: .public)")
                    onFailure(message.isEmpty ? String(localized: "macOS didn't allow Wide Awake to shut down the Mac.") : message)
                }
            }
            do { try process.run() } catch { return error.localizedDescription }
            return nil
        }
        #endif
    }
}
