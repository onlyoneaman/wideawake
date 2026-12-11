import Foundation
import WideAwakeCore
import UserNotifications

/// Posts a notification only when something happens that the user did not do themselves:
/// a timer running out, a watched app quitting, a safety rule stepping in.
@MainActor
final class Notifier {
    private var authorized: Bool?

    func handle(_ event: SessionEvent) {
        switch event.kind {
        case .ended(let reason):
            guard let session = event.session, let body = Self.endedMessage(reason, session) else { return }
            post(title: String(localized: "Your Mac can sleep again"), body: body)
        case .lidPaused(let reason):
            post(title: String(localized: "Lid-closed mode paused"), body: String(localized: "\(Self.pauseCause(reason)) Closing the lid will put the Mac to sleep."))
        case .lidFailed(let message):
            post(title: String(localized: "Lid-closed mode didn't turn on"), body: message)
        case .started, .lidResumed, .lidReleased:
            return
        }
    }

    func lockFailed(_ message: String) {
        post(title: String(localized: "Your Mac didn't lock when the lid closed"), body: message)
    }

    func shuttingDownSoon() {
        post(title: String(localized: "Shutting down in 1 minute"), body: String(localized: "The session ended. Start a new one to cancel."))
    }

    func endActionFailed(_ action: EndAction, _ message: String) {
        let title = switch action {
        case .sleep: String(localized: "Your Mac didn't go to sleep")
        case .lock: String(localized: "Your Mac didn't lock")
        case .shutDown: String(localized: "Your Mac didn't shut down")
        }
        post(title: title, body: message)
    }

    /// Only for endings the user didn't cause and wouldn't otherwise notice.
    static func endedMessage(_ reason: EndReason, _ session: Session) -> String? {
        guard session.request.source != .trigger else { return nil }
        if case .client = session.end { return nil }
        switch reason {
        case .expired:
            let length = Localized.duration(session.end.deadline.map { $0.timeIntervalSince(session.startedAt) } ?? 0)
            return String(localized: "Your \(length) session ended.")
        case .appQuit:
            if case .app(_, let name) = session.end { return String(localized: "\(name) quit.") }
            return nil
        case .fileIdle:
            if case .fileActivity(let path, _) = session.end { return String(localized: "\((path as NSString).lastPathComponent) stopped changing.") }
            return nil
        case .safety(.batteryFloor(let percent)):
            return String(localized: "Battery is at \(Localized.percent(percent)), so sessions were turned off to save it.")
        default:
            return nil
        }
    }

    static func pauseCause(_ reason: SafetyReason) -> String {
        switch reason {
        case .batteryFloor(let percent), .lidBatteryFloor(let percent): String(localized: "Battery is at \(Localized.percent(percent)).")
        case .lidNeedsPower: String(localized: "The Mac was unplugged.")
        case .thermal(let level): Localized.thermal(level)
        }
    }

    private func post(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        Task {
            let center = UNUserNotificationCenter.current()
            if authorized == nil {
                authorized = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            }
            guard authorized == true else { return }
            try? await center.add(request)
        }
    }
}
