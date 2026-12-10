import Foundation
import Observation
import os
import WideAwakeCore
import ServiceManagement

/// Installs the root helper with SMAppService and talks to it over XPC.
/// The XPC connection itself is the "hold": if this app dies, launchd tears the connection
/// down and the helper turns sleep back on.
@MainActor
@Observable
final class LidHelperClient: LidControlling {
    private(set) var availability: LidAvailability = .notInstalled
    private(set) var helperVersion: String?

    @ObservationIgnored private let service = SMAppService.daemon(plistName: AppIDs.helperPlistName)
    @ObservationIgnored private var connection: NSXPCConnection?
    @ObservationIgnored private var wantsLidAwake = false
    @ObservationIgnored private let log = Logger(subsystem: AppIDs.appBundleID, category: "lid")

    init() {
        refreshAvailability()
    }

    func refreshAvailability() {
        switch service.status {
        case .enabled: availability = .ready
        case .requiresApproval: availability = .needsApproval
        case .notRegistered, .notFound: availability = .notInstalled
        @unknown default: availability = .failed(String(localized: "Unknown helper state."))
        }
    }

    func install() {
        do {
            try service.register()
        } catch {
            log.error("Helper register failed: \(error.localizedDescription, privacy: .public)")
            refreshAvailability()
            if availability != .needsApproval {
                availability = .failed(String(localized: "Couldn't install the helper: \(error.localizedDescription)"))
            }
        }
        refreshAvailability()
        if availability == .needsApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    func uninstall() async {
        if wantsLidAwake { _ = await setLidAwake(false) }
        connection?.invalidate()
        connection = nil
        do {
            try await service.unregister()
        } catch {
            log.error("Helper unregister failed: \(error.localizedDescription, privacy: .public)")
        }
        refreshAvailability()
    }

    func openApprovalSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    func setLidAwake(_ enabled: Bool) async -> String? {
        refreshAvailability()
        if enabled, availability != .ready { return availability.message }
        wantsLidAwake = enabled
        return await send(enabled)
    }

    func fetchStatus() async -> (sleepDisabled: Bool, version: String)? {
        guard availability == .ready else { return nil }
        return await withCheckedContinuation { continuation in
            let once = Once()
            let proxy = proxy { _ in once.run { continuation.resume(returning: nil) } }
            proxy?.status { disabled, version in
                once.run { continuation.resume(returning: (disabled, version)) }
            }
            if proxy == nil { once.run { continuation.resume(returning: nil) } }
        }
    }

    private func send(_ enabled: Bool) async -> String? {
        await withCheckedContinuation { continuation in
            let once = Once()
            let proxy = proxy { error in
                once.run { continuation.resume(returning: String(localized: "Lost contact with the helper: \(error.localizedDescription)")) }
            }
            guard let proxy else {
                once.run { continuation.resume(returning: String(localized: "Couldn't reach the helper.")) }
                return
            }
            proxy.setLidAwake(enabled) { error in
                once.run { continuation.resume(returning: error) }
            }
        }
    }

    private func proxy(onError: @escaping @Sendable (Error) -> Void) -> LidHelperProtocol? {
        let connection = currentConnection()
        return connection.remoteObjectProxyWithErrorHandler(onError) as? LidHelperProtocol
    }

    private func currentConnection() -> NSXPCConnection {
        if let connection { return connection }
        let connection = NSXPCConnection(machServiceName: AppIDs.helperMachService, options: .privileged)
        connection.remoteObjectInterface = NSXPCInterface(with: LidHelperProtocol.self)
        if let requirement = Self.helperRequirement() { connection.setCodeSigningRequirement(requirement) }
        connection.interruptionHandler = { [weak self] in
            Task { @MainActor in self?.helperRestarted() }
        }
        connection.invalidationHandler = { [weak self] in
            Task { @MainActor in self?.connection = nil }
        }
        connection.resume()
        self.connection = connection
        return connection
    }

    /// The helper forgets its holders when it restarts, so ask again if lid-closed mode should be on.
    private func helperRestarted() {
        log.notice("Helper connection interrupted")
        guard wantsLidAwake else { return }
        Task { _ = await send(true) }
    }

    /// The helper must be signed by the same team as this app.
    private static func helperRequirement() -> String? {
        var code: SecCode?
        var staticCode: SecStaticCode?
        var info: CFDictionary?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode,
              SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let team = (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
        else { return nil }
        return "anchor apple generic and identifier \"\(AppIDs.helperLabel)\" and certificate leaf[subject.OU] = \"\(team)\""
    }
}

/// Makes sure a continuation resumes exactly once when XPC may call both the reply and the error handler.
final class Once: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false

    func run(_ body: () -> Void) {
        lock.lock()
        defer { lock.unlock() }
        guard !done else { return }
        done = true
        body()
    }
}
