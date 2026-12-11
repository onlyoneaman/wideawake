import AppKit
import Observation
import os
import WideAwakeCore
import ServiceManagement

@MainActor
@Observable
final class AppModel {
    /// For App Intents, which run inside this process but are created by the system.
    static var shared: AppModel?

    let coordinator: Coordinator
    /// nil in the App Store edition, which may not install a root helper.
    let lidHelper: LidHelperClient?
    let appVersion: String

    var settings: AppSettings {
        didSet {
            guard settings != oldValue else { return }
            SettingsStore.save(settings)
            applySettings(previous: oldValue)
        }
    }

    /// Options for the next session started from the menu. Changing them also updates the running main session.
    private(set) var nextOptions: SessionOptions
    private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled

    /// Opens a window or the menu; set by the app delegate.
    @ObservationIgnored var openUI: (UITarget) -> Void = { _ in }
    @ObservationIgnored private let notifier = Notifier()
    @ObservationIgnored private lazy var endActions = EndActionRunner(notifier: notifier)
    #if !APP_STORE
    @ObservationIgnored private let driveKeeper = DriveKeeper()
    #endif
    @ObservationIgnored private var policyObserver: NSObjectProtocol?
    @ObservationIgnored private let hotKey = HotKey()
    @ObservationIgnored private let events = SystemEvents()
    @ObservationIgnored private var controlServer: ControlServer?
    @ObservationIgnored private var keepSavedSessionsOnQuit = true
    @ObservationIgnored private let log = Logger(subsystem: AppIDs.appBundleID, category: "app")

    init() {
        let settings = SettingsStore.load()
        self.settings = settings
        self.nextOptions = SessionOptions(keepDisplayOn: settings.keepDisplayOnByDefault, lidClosed: settings.lidClosedByDefault)
        self.appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        #if APP_STORE
        let lidHelper: LidHelperClient? = nil
        #else
        let lidHelper: LidHelperClient? = LidHelperClient()
        #endif
        self.lidHelper = lidHelper

        let probe = LiveSystemProbe(runningBundleIDs: AppModel.runningBundleIDs)
        let environment = CoordinatorEnvironment(
            now: Date.init,
            power: PowerSourceReader.snapshot,
            thermal: { ThermalLevel(ProcessInfo.processInfo.thermalState) },
            probe: probe,
            triggerContext: { now, power in
                TriggerContext(now: now, runningBundleIDs: AppModel.runningBundleIDs(), power: power,
                               externalDisplayCount: DisplayReader.externalDisplayCount(),
                               mountedVolumeNames: VolumeReader.mountedVolumeNames())
            },
            lidClosed: { PowerRegistry.lidClosed == true }
        )
        coordinator = Coordinator(environment: environment, assertions: PowerAssertions(), lid: lidHelper,
                                  safety: settings.safety, rules: settings.triggers)
        coordinator.displaySleepsWhenLocked = settings.lockBehavior == .letScreenSleep
        if let stats = SettingsStore.loadStats() { coordinator.stats = stats }
        coordinator.managedPolicy = ManagedPolicy.load(from: .standard)
    }

    func start() {
        coordinator.onEvent = { [weak self] event in
            guard let self else { return }
            if event.kind == .lidReleased { self.sleepIfLidIsClosed() }
            self.endActions.handle(event, coordinator: self.coordinator)
            if case .ended = event.kind, event.session?.options.then != nil { self.nextOptions.then = nil }
            if self.settings.notifyWhenSessionsEndOnTheirOwn { self.notifier.handle(event) }
        }
        coordinator.onSessionsChanged = { [weak self] sessions in
            SettingsStore.saveSessions(sessions)
            if let self {
                SettingsStore.saveStats(self.coordinator.stats)
                self.updateDriveKeeper()
            }
        }
        if lidHelper == nil { nextOptions.lidClosed = false }

        if settings.restoreSessions {
            coordinator.restore(SettingsStore.loadSessions())
        } else {
            SettingsStore.saveSessions([])
            coordinator.refresh()
        }

        events.onChange = { [weak self] in self?.coordinator.refresh() }
        events.onLockChange = { [weak self] locked in self?.screenLockChanged(locked) }
        events.onLidChange = { [weak self] closed in self?.lidChanged(closed: closed) }
        events.onPowerOff = { [weak self] in
            guard let self else { return }
            self.keepSavedSessionsOnQuit = true
            SettingsStore.saveStats(self.coordinator.stats)
        }
        events.start()
        policyObserver = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let policy = ManagedPolicy.load(from: .standard)
                if policy != self.coordinator.managedPolicy { self.coordinator.managedPolicy = policy }
            }
        }

        registerHotKey()
        startControlServer()
    }

    // MARK: Menu actions

    func start(minutes: Int) {
        coordinator.start(.duration(TimeInterval(minutes * 60), options: nextOptions, source: .menu))
    }

    func startIndefinite() {
        coordinator.start(SessionRequest(end: .indefinite, options: nextOptions, source: .menu))
    }

    func start(until date: Date) {
        coordinator.start(SessionRequest(end: .until(date), options: nextOptions, source: .menu))
    }

    func start(whileAppIsOpen app: NSRunningApplication) {
        guard let bundleID = app.bundleIdentifier else { return }
        let name = app.localizedName ?? bundleID
        coordinator.start(SessionRequest(end: .app(bundleID: bundleID, name: name), options: nextOptions, source: .menu))
    }

    func start(watching url: URL, idleMinutes: Int = 2) {
        coordinator.start(SessionRequest(end: .fileActivity(path: url.path, idleSeconds: TimeInterval(idleMinutes * 60)), options: nextOptions, source: .menu))
    }

    func toggleMain() {
        coordinator.toggle(SessionRequest(end: .indefinite, options: nextOptions, source: .menu))
    }

    func setKeepDisplayOn(_ on: Bool) {
        nextOptions.keepDisplayOn = on
        updateMainSessionOptions()
    }

    func setLidClosed(_ on: Bool) {
        nextOptions.lidClosed = on
        updateMainSessionOptions()
    }

    /// The running main session's end action, or the one the next session will get.
    var currentThen: EndAction? {
        coordinator.primary.map(\.options.then) ?? nextOptions.then
    }

    func setThen(_ action: EndAction?) {
        nextOptions.then = action
        guard let primary = coordinator.primary else { return }
        var options = primary.options
        options.then = action
        coordinator.updateOptions(id: primary.id, options: options)
    }

    private func updateMainSessionOptions() {
        guard let primary = coordinator.primary else { return }
        coordinator.updateOptions(id: primary.id, options: nextOptions)
    }

    @ObservationIgnored private var focusSessionID: UUID?

    /// Called by the Focus filter when a Focus that uses it turns on or off.
    func setFocusSession(active: Bool, keepScreenOn: Bool) {
        if let focusSessionID {
            coordinator.stop(id: focusSessionID)
            self.focusSessionID = nil
        }
        guard active else { return }
        let request = SessionRequest(end: .client(name: "Focus"), options: SessionOptions(keepDisplayOn: keepScreenOn), source: .shortcut, label: String(localized: "While Focus is on"))
        focusSessionID = coordinator.start(request).id
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            log.error("Launch at login change failed: \(error.localizedDescription, privacy: .public)")
        }
        if enabled, SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        refreshLaunchAtLogin()
    }

    /// The user can also change this in System Settings › General › Login Items.
    func refreshLaunchAtLogin() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func quit() {
        keepSavedSessionsOnQuit = false
        NSApp.terminate(nil)
    }

    func prepareForTermination() async {
        SettingsStore.saveStats(coordinator.stats)
        if !keepSavedSessionsOnQuit { SettingsStore.saveSessions([]) }
        controlServer?.stop()
        updateDriveKeeper(stopping: true)
        await coordinator.shutdown()
    }

    // MARK: Automation

    func handle(url: URL) {
        do {
            var request = try URLCommand.parse(url)
            if !settings.allowLinksToCloseLid { request = request.withoutLidClosed() }
            if case .start(var session) = request, case .app(let bundleID, _) = session.end {
                guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
                    log.notice("Link names an app that isn't installed: \(bundleID, privacy: .public)")
                    return
                }
                let display = FileManager.default.displayName(atPath: appURL.path).replacingOccurrences(of: ".app", with: "")
                session.end = .app(bundleID: bundleID, name: display)
                request = .start(session)
            }
            let response = handleControl(request)
            if let error = response.error { log.notice("URL command refused: \(error, privacy: .public)") }
        } catch {
            log.error("Bad URL \(url.absoluteString, privacy: .public): \(String(describing: error), privacy: .public)")
        }
    }

    private func startControlServer() {
        let server = ControlServer(handler: { request in
            await MainActor.run {
                guard let model = AppModel.shared else { return .failure("Wide Awake is starting up.") }
                return model.handleControl(request)
            }
        }, holdEnded: { id in
            Task { @MainActor in AppModel.shared?.coordinator.end(id: id, reason: .clientDisconnected) }
        })
        do {
            try server.start()
            controlServer = server
        } catch {
            log.error("Control socket failed: \(String(describing: error), privacy: .public)")
        }
    }

    static var edition: String {
        #if APP_STORE
        "App Store"
        #else
        "Direct"
        #endif
    }

    /// Everything the CLI can ask for. Session requests go to the coordinator; the rest is app-level.
    func handleControl(_ request: ControlRequest) -> ControlResponse {
        var response: ControlResponse
        if !EndActionRunner.isAvailable, request.sessionRequest?.options.then != nil {
            return .failure("Actions after a session ends aren't available in the \(Self.edition) edition.")
        }
        switch request {
        case .getSettings:
            response = ControlResponse()
        case .setSettings(let new):
            if new.lidClosedByDefault || new.allowLinksToCloseLid, lidHelper == nil {
                return .failure("Lid-closed mode isn't available in the \(Self.edition) edition.")
            }
            settings = new
            response = ControlResponse()
        case .setLaunchAtLogin(let enabled):
            setLaunchAtLogin(enabled)
            response = ControlResponse()
            if launchAtLogin != enabled { response.error = "macOS didn't allow that change. Check System Settings › General › Login Items." }
        case .open(let target):
            openUI(target)
            response = ControlResponse()
        case .lidHelper(let action):
            guard let lidHelper else { return .failure("Lid-closed mode isn't available in the \(Self.edition) edition.") }
            switch action {
            case .status: lidHelper.refreshAvailability()
            case .install: lidHelper.install()
            case .uninstall: Task { await lidHelper.uninstall() }
            }
            response = ControlResponse()
        default:
            response = coordinator.handle(request, appVersion: appVersion)
        }
        response.settings = settings
        response.launchAtLogin = launchAtLogin
        response.lidHelper = lidHelper?.availability
        response.edition = Self.edition
        if response.status == nil { response.status = coordinator.status(appVersion: appVersion) }
        return response
    }

    private func registerHotKey() {
        hotKey.register(settings.hotKey) { [weak self] in
            guard let self else { return }
            self.coordinator.toggle(SessionRequest(end: .indefinite, options: self.nextOptions, source: .hotkey))
        }
    }

    // MARK: System events

    private func screenLockChanged(_ locked: Bool) {
        coordinator.screenLocked = locked
        if locked, settings.lockBehavior == .endSessions { coordinator.stopAll() }
    }

    /// With the lid shut the built-in screen can stay lit, which wastes battery and heats the Mac.
    /// macOS locks on sleep, and with sleep switched off nothing locks a closed Mac, so lock it here.
    private func lidChanged(closed: Bool) {
        coordinator.refresh()
        guard closed, coordinator.lidState == .active, DisplayReader.externalDisplayCount() == 0 else { return }
        #if !APP_STORE
        if settings.lockWhenLidCloses, let error = ScreenLocker.lock() {
            log.error("Locking on lid close failed: \(error, privacy: .public)")
            notifier.lockFailed(error)
        }
        #endif
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["displaysleepnow"]
        try? process.run()
    }

    private func updateDriveKeeper(stopping: Bool = false) {
        #if !APP_STORE
        driveKeeper.update(active: !stopping && settings.keepDrivesAwake && !coordinator.sessions.isEmpty)
        #endif
    }

    private func applySettings(previous: AppSettings) {
        if settings.keepDrivesAwake != previous.keepDrivesAwake { updateDriveKeeper() }
        if settings.safety != previous.safety { coordinator.safetySettings = settings.safety }
        if settings.triggers != previous.triggers { coordinator.triggerRules = settings.triggers }
        if settings.lockBehavior != previous.lockBehavior {
            coordinator.displaySleepsWhenLocked = settings.lockBehavior == .letScreenSleep
        }
        if settings.hotKey != previous.hotKey { registerHotKey() }
        if settings.keepDisplayOnByDefault != previous.keepDisplayOnByDefault, coordinator.primary == nil {
            nextOptions.keepDisplayOn = settings.keepDisplayOnByDefault
        }
        if settings.lidClosedByDefault != previous.lidClosedByDefault, coordinator.primary == nil {
            nextOptions.lidClosed = settings.lidClosedByDefault
        }
    }

    /// Switching sleep back on doesn't make macOS look at a lid that is already shut,
    /// so a Mac whose lid-closed session ended would otherwise stay awake in the bag.
    private func sleepIfLidIsClosed() {
        guard PowerRegistry.lidClosed == true, PowerRegistry.lidClosingCausesSleep != false else { return }
        log.notice("Lid-closed session ended with the lid shut; sleeping")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["sleepnow"]
        try? process.run()
    }

    nonisolated static func runningBundleIDs() -> Set<String> {
        Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
    }

    static func userApps() -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != AppIDs.appBundleID }
            .sorted { ($0.localizedName ?? "").localizedCaseInsensitiveCompare($1.localizedName ?? "") == .orderedAscending }
    }
}
