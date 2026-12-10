#if !APP_STORE
import Darwin

/// macOS has no public call that locks the screen. `SACLockScreenImmediate` in loginwindow's
/// private login.framework does it, so a missing framework or symbol is reported, never ignored.
enum ScreenLocker {
    static func lock() -> String? {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_LAZY) else {
            return "macOS didn't load login.framework."
        }
        guard let symbol = dlsym(handle, "SACLockScreenImmediate") else {
            return "This version of macOS has no SACLockScreenImmediate."
        }
        typealias Lock = @convention(c) () -> Int32
        let status = unsafeBitCast(symbol, to: Lock.self)()
        return status == 0 ? nil : "SACLockScreenImmediate returned \(status)."
    }
}
#endif
