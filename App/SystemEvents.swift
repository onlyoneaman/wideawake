import AppKit
import IOKit
import IOKit.ps
import IOKit.pwr_mgt

/// Turns system notifications into calls on the app model, so changes take effect at once
/// instead of waiting for the next poll.
@MainActor
final class SystemEvents {
    var onChange: () -> Void = {}
    var onLockChange: (Bool) -> Void = { _ in }
    var onLidChange: (Bool) -> Void = { _ in }
    var onPowerOff: () -> Void = {}

    private var observers: [(NotificationCenter, NSObjectProtocol)] = []
    private var powerSource: CFRunLoopSource?
    private var lidPort: IONotificationPortRef?
    private var lidNotifier: io_object_t = 0

    func start() {
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.didLaunchApplicationNotification,
                     NSWorkspace.didTerminateApplicationNotification, NSWorkspace.didMountNotification,
                     NSWorkspace.didUnmountNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            observe(workspace, name) { [weak self] in self?.onChange() }
        }
        observe(workspace, NSWorkspace.willPowerOffNotification) { [weak self] in self?.onPowerOff() }
        observe(NotificationCenter.default, NSApplication.didChangeScreenParametersNotification) { [weak self] in self?.onChange() }
        observe(NotificationCenter.default, ProcessInfo.thermalStateDidChangeNotification) { [weak self] in self?.onChange() }
        observe(NotificationCenter.default, Notification.Name.NSProcessInfoPowerStateDidChange) { [weak self] in self?.onChange() }

        // Not documented by Apple, but posted by loginwindow on every macOS release since 10.x.
        let distributed = DistributedNotificationCenter.default()
        observe(distributed, Notification.Name("com.apple.screenIsLocked")) { [weak self] in self?.onLockChange(true) }
        observe(distributed, Notification.Name("com.apple.screenIsUnlocked")) { [weak self] in self?.onLockChange(false) }

        startPowerSourceNotifications()
        startLidNotifications()
    }

    private func observe(_ center: NotificationCenter, _ name: Notification.Name, _ handler: @escaping @MainActor () -> Void) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { handler() }
        }
        observers.append((center, token))
    }

    private func startPowerSourceNotifications() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let events = Unmanaged<SystemEvents>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { events.onChange() }
        }, context)?.takeRetainedValue() else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        powerSource = source
    }

    /// IOPMrootDomain reports clamshell changes as a general-interest message.
    private func startLidNotifications() {
        let rootDomain = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard rootDomain != 0 else { return }
        defer { IOObjectRelease(rootDomain) }
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        IONotificationPortSetDispatchQueue(port, .main)
        let context = Unmanaged.passUnretained(self).toOpaque()
        let result = IOServiceAddInterestNotification(port, rootDomain, kIOGeneralInterest, { context, _, messageType, argument in
            guard let context, messageType == SystemEvents.clamshellStateChange else { return }
            let closed = (UInt(bitPattern: argument) & SystemEvents.clamshellStateBit) != 0
            let events = Unmanaged<SystemEvents>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { events.onLidChange(closed) }
        }, context, &lidNotifier)
        if result == KERN_SUCCESS {
            lidPort = port
        } else {
            IONotificationPortDestroy(port)
        }
    }

    /// iokit_family_msg(sub_iokit_powermanagement, 0x100) from IOPM.h.
    nonisolated static let clamshellStateChange: UInt32 = 0xE003_4100
    /// kClamshellStateBit from IOPM.h.
    nonisolated static let clamshellStateBit: UInt = 1 << 0

    static func isLidClosed() -> Bool {
        let rootDomain = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard rootDomain != 0 else { return false }
        defer { IOObjectRelease(rootDomain) }
        let value = IORegistryEntryCreateCFProperty(rootDomain, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        return (value as? Bool) ?? false
    }
}
