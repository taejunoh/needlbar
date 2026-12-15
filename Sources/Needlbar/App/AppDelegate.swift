import AppKit
import NeedlbarCore
import WidgetKit

@MainActor
protocol ProductionLifecycleServing: AnyObject {
    /// Puts the saved last quota readings back before anything observes the store.
    /// The acceptance lifecycle has no such step, so fixtures never inherit a reading.
    func restoreProductionQuota() async
    func startProductionMenu() async
    /// The first-run question about automatic Claude checks. The acceptance
    /// lifecycle has no such step, so acceptance runs never show it.
    func presentProductionOnboarding() async
    func startProductionSystem() async
    func startProductionNotifications() async
    func startProductionPublisher() async
    func startProductionRefresh() async
    func startProductionRecovery() async
    func stopProductionRecovery()
    func stopProductionRefresh() async
    func stopProductionPublisher() async
    func stopProductionNotifications() async
    func stopProductionSystem() async
    func stopProductionMenu() async
}

@MainActor
final class QuotaRecoveryLifecycleController {
    private let monitor: any QuotaRecoveryMonitoring
    private let requestToken: @MainActor () async -> QuotaRecoveryRequestToken
    private var generation: UInt64 = 0

    init(monitor: any QuotaRecoveryMonitoring,
         requestToken: @escaping @MainActor () async -> QuotaRecoveryRequestToken) {
        self.monitor = monitor
        self.requestToken = requestToken
    }

    func start() async {
        guard !Task.isCancelled else { return }
        let generation = generation
        let token = await requestToken()
        guard generation == self.generation, !Task.isCancelled else { return }
        monitor.start(using: token)
    }

    func stop() {
        generation &+= 1
        monitor.stop()
    }
}

@MainActor
final class ProductionLifecycleController {
    private let services: any ProductionLifecycleServing
    private var running = false
    private var generation: UInt64 = 0

    init(services: any ProductionLifecycleServing) {
        self.services = services
    }

    func start() async {
        guard !running else { return }
        running = true
        generation &+= 1
        let generation = generation
        await services.restoreProductionQuota()
        guard running, generation == self.generation else { return }
        await services.startProductionMenu()
        guard running, generation == self.generation else { return }
        await services.presentProductionOnboarding()
        guard running, generation == self.generation else { return }
        await services.startProductionSystem()
        guard running, generation == self.generation else { return }
        await services.startProductionNotifications()
        guard running, generation == self.generation else { return }
        await services.startProductionPublisher()
        guard running, generation == self.generation else { return }
        await services.startProductionRefresh()
        guard running, generation == self.generation else { return }
        await services.startProductionRecovery()
    }

    func stop() async {
        guard running else { return }
        generation &+= 1
        running = false
        services.stopProductionRecovery()
        await services.stopProductionRefresh()
        await services.stopProductionPublisher()
        await services.stopProductionNotifications()
        await services.stopProductionSystem()
        await services.stopProductionMenu()
    }

    func cancelStart() {
        generation &+= 1
        running = false
    }
}

#if NEEDLBAR_ACCEPTANCE_DRIVER
@MainActor
protocol AcceptanceLifecycleServing: AnyObject {
    func startMenu() async
    func startNotifications() async
    func startPublisher() async
    func startDriver() async
    func stopDriver() async
    func stopPublisher() async
    func stopNotifications()
    func stopMenu()
}

@MainActor
final class AcceptanceLifecycleController {
    private let services: any AcceptanceLifecycleServing
    private var running = false

    init(services: any AcceptanceLifecycleServing) {
        self.services = services
    }

    func start() async {
        guard !running else { return }
        running = true
        await services.startMenu()
        guard running else { return }
        await services.startNotifications()
        guard running else { return }
        await services.startPublisher()
        guard running else { return }
        await services.startDriver()
    }

    func stop() async {
        guard running else { return }
        running = false
        await services.stopDriver()
        await services.stopPublisher()
        services.stopNotifications()
        services.stopMenu()
    }
}
#endif

/// Smoke runs launch a built app. On a Mac with `claude` that would start a real
/// `/usage`, which can renew the login, and the child would outlive the killed app.
/// `scripts/smoke-app.sh` sets this variable so no run starts.
enum ClaudeUsageProbeSwitch {
    static let disableEnvironmentName = "NEEDLBAR_DISABLE_CLAUDE_USAGE_PROBE"

    static func isDisabled(environment: [String: String] = ProcessInfo.processInfo.environment) -> Bool {
        environment[disableEnvironmentName] == "1"
    }
}

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate, ApplicationMenuActions {
    private let snapshotStore: ProviderSnapshotStore
    private let combinedSnapshotStore: CombinedSnapshotStore
    private let moduleConfiguration: ModuleConfiguration
    private let notificationPreferences: QuotaNotificationPreferences
    private let notificationService: QuotaNotificationService
    private let claudeAutomaticChecks: ClaudeAutomaticChecksPreferences
    private var claudeAutomaticRunsRelay: ClaudeAutomaticRunsRelay?
    private var claudeUsageOnboarding: ClaudeUsageOnboardingController?
    private var installLocationNotice: InstallLocationNoticeController?
    private let widgetPublisher: WidgetProjectionPublisher?
    private let quotaLastReadings: QuotaLastReadingPersistence?
    private let systemMetricsService: SystemMetricsService?
    private let menuBarController: MenuBarController
    private let terminationController = AccessoryTerminationController()
    private let launch: AppLaunchConfiguration
    private var refreshCoordinator: RefreshCoordinator?
    private var quotaRecoveryLifecycle: QuotaRecoveryLifecycleController?
    private var quotaRefreshDiagnosticsReporter: QuotaRefreshDiagnosticsReporter?
    private var loginCoordinator: ProviderLoginCoordinator?
    private var snapshotExportController: SnapshotExportController?
    private var analyticsSnapshotStore: AnalyticsSnapshotStore?
    private var analyticsRepository: RustAnalyticsRepository?
    private var analyticsWindowController: AnalyticsWindowController?
    private var productionLifecycle: ProductionLifecycleController?
#if NEEDLBAR_ACCEPTANCE_DRIVER
    private var acceptanceDriver: AcceptanceFixtureDriver?
    private var acceptanceLifecycle: AcceptanceLifecycleController?
#endif
    private var lifecycleTask: Task<Void, Never>?
    private var providerSnapshotForwardingTask: Task<Void, Never>?
    private var systemMetricsForwardingTask: Task<Void, Never>?
    private var systemMonitorConfigurationObserver: NSObjectProtocol?

    public init(launch: AppLaunchConfiguration = .production) {
        let snapshotStore = ProviderSnapshotStore()
        let combinedSnapshotStore = CombinedSnapshotStore()
        let moduleConfiguration = ModuleConfiguration()
        let notificationPreferences = QuotaNotificationPreferences()
        let claudeAutomaticChecks = ClaudeAutomaticChecksPreferences()
        self.claudeAutomaticChecks = claudeAutomaticChecks
        self.snapshotStore = snapshotStore
        self.combinedSnapshotStore = combinedSnapshotStore
        self.moduleConfiguration = moduleConfiguration
        self.notificationPreferences = notificationPreferences
        self.notificationService = QuotaNotificationService(
            store: snapshotStore,
            preferences: notificationPreferences
        )
        self.widgetPublisher = makeWidgetPublisher()
        self.quotaLastReadings = QuotaLastReadingPersistence.make(for: launch)
        self.launch = launch

        switch launch {
        case .production:
            let systemMetricsService = SystemMetricsService(collector: MacSystemMetricsCollector())
            let usageFileWatcher = UsageFileWatcher()
            let bridge = RustBridge()
            let claudeFailureDiagnosticsReporter = ClaudeQuotaFailureDiagnosticsReporter(bridge: bridge)
            let quotaRefreshDiagnosticsReporter = QuotaRefreshDiagnosticsReporter()
            // Created before the coordinator so no attempt event is missed. `yield`
            // is safe under the ledger's lock and keeps the events in order.
            let (claudeCheckEvents, claudeCheckEventsContinuation) = AsyncStream<QuotaAttemptEvent>.makeStream()
            let refreshCoordinator = RefreshCoordinator(
                usageRepository: RustUsageRepository(bridge: bridge),
                quotaRepository: RustQuotaRepository(bridge: bridge),
                claudeUsageRepository: ClaudeUsageProbeSwitch.isDisabled() ? nil : RustQuotaRepository(bridge: bridge),
                // Off unless the user turned automatic checks on, and paused while
                // Claude is hidden.
                claudeAutomaticRunsAllowed: claudeAutomaticChecks.isEnabled
                    && claudeIsShown(moduleConfiguration.systemMonitor),
                store: snapshotStore,
                usageFileWatcher: usageFileWatcher,
                statusLineRepository: ClaudeStatusLineCacheRepository(),
                claudeQuotaDiagnostics: claudeFailureDiagnosticsReporter.completionDiagnostics,
                quotaAttemptObserver: {
                    quotaRefreshDiagnosticsReporter.record($0)
                    claudeCheckEventsContinuation.yield($0)
                }
            )
            let loginCoordinator = ProviderLoginCoordinator(
                refreshQuota: { provider in
                    await refreshCoordinator.refreshQuota(afterUserAuthenticationFor: provider)
                }
            )
            let snapshotExportController = SnapshotExportController(
                captureSource: snapshotStore,
                savePanelPresenter: NSSavePanelPresenter(),
                coreExportAction: DefaultCoreExportAction(),
                captureClock: Date.init
            )
            let analyticsSnapshotStore = AnalyticsSnapshotStore()
            let analyticsRepository = RustAnalyticsRepository()
            let analyticsWindowController = AnalyticsWindowController(
                store: analyticsSnapshotStore,
                repository: analyticsRepository
            )
            let actions = SettingsActions(
                loginCoordinator: loginCoordinator,
                snapshotExportController: snapshotExportController,
                claudeCheckNow: { Task { await refreshCoordinator.manualRefresh() } },
                claudeAutomaticChecks: claudeAutomaticChecks,
                claudeCheckEvents: claudeCheckEvents
            )
            // Sends every later change of `claudeAutomaticRunsAllowed` (setting on and Claude shown) to the coordinator, in order.
            self.claudeAutomaticRunsRelay = ClaudeAutomaticRunsRelay(
                preferences: claudeAutomaticChecks,
                configuration: moduleConfiguration,
                apply: { await refreshCoordinator.setClaudeAutomaticRunsAllowed($0) }
            )
            self.claudeUsageOnboarding = ClaudeUsageOnboardingController(
                defaults: .standard,
                preferences: claudeAutomaticChecks,
                presenter: ClaudeUsageOnboardingWindowController(),
                probeDisabled: { ClaudeUsageProbeSwitch.isDisabled() },
                claudeShown: { claudeIsShown(moduleConfiguration.systemMonitor) }
            )
            self.installLocationNotice = InstallLocationNoticeController(
                defaults: .standard,
                bundleURL: Bundle.main.bundleURL,
                homeDirectory: FileManager.default.homeDirectoryForCurrentUser,
                fileExists: { FileManager.default.fileExists(atPath: $0) },
                presenter: InstallLocationNoticeWindowController(),
                smokeRun: { ClaudeUsageProbeSwitch.isDisabled() },
                reveal: { NSWorkspace.shared.activateFileViewerSelecting([$0]) },
                terminate: { NSApp.terminate(nil) }
            )
            self.refreshCoordinator = refreshCoordinator
            self.quotaRecoveryLifecycle = QuotaRecoveryLifecycleController(
                monitor: QuotaRecoveryMonitor(), requestToken: { await refreshCoordinator.recoveryRequestToken() })
            self.quotaRefreshDiagnosticsReporter = quotaRefreshDiagnosticsReporter
            self.loginCoordinator = loginCoordinator
            self.snapshotExportController = snapshotExportController
            self.analyticsSnapshotStore = analyticsSnapshotStore
            self.analyticsRepository = analyticsRepository
            self.analyticsWindowController = analyticsWindowController
            self.systemMetricsService = systemMetricsService
            self.menuBarController = MenuBarController(
                configuration: moduleConfiguration,
                snapshotStore: snapshotStore,
                combinedSnapshotStore: combinedSnapshotStore,
                observeProviderSnapshots: false,
                actions: actions,
                notificationPreferences: self.notificationPreferences,
                notificationService: self.notificationService,
                onModuleActivated: { _ in
                    Task { await refreshCoordinator.popoverOpened() }
                },
                onOverviewShown: {
                    Task { await refreshCoordinator.dashboardOpened() }
                },
                onRetryRequested: {
                    Task { await refreshCoordinator.manualRefresh() }
                },
                onProviderLoginRequested: { provider in
                    _ = loginCoordinator.connect(provider)
                },
                onAnalyticsRequested: { [weak analyticsWindowController] in
                    analyticsWindowController?.showAnalytics()
                },
                onQuitRequested: { NSApp.terminate(nil) }
            )
#if NEEDLBAR_ACCEPTANCE_DRIVER
            self.acceptanceDriver = nil
#endif
#if NEEDLBAR_ACCEPTANCE_DRIVER
        case .acceptance(let fixture):
            let actions = SettingsActions()
            self.systemMetricsService = nil
            self.refreshCoordinator = nil
            self.loginCoordinator = nil
            self.snapshotExportController = nil
            self.analyticsSnapshotStore = nil
            self.analyticsRepository = nil
            self.analyticsWindowController = nil
            self.acceptanceDriver = AcceptanceFixtureDriver(fixture: fixture, store: snapshotStore)
            self.menuBarController = MenuBarController(
                configuration: moduleConfiguration,
                snapshotStore: snapshotStore,
                combinedSnapshotStore: combinedSnapshotStore,
                actions: actions,
                notificationPreferences: self.notificationPreferences,
                notificationService: self.notificationService
            )
#endif
        }
        super.init()
        if case .production = launch {
            productionLifecycle = ProductionLifecycleController(services: self)
        }
#if NEEDLBAR_ACCEPTANCE_DRIVER
        if case .acceptance = launch {
            acceptanceLifecycle = AcceptanceLifecycleController(services: self)
        }
#endif
    }

    @objc func showNeedlbarSettings(_ sender: Any?) {
        menuBarController.performSettingsAction()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        ApplicationMenuInstaller.install(in: NSApp)
        lifecycleTask = Task { [weak self] in
            guard let self else { return }
            switch self.launch {
            case .production:
                await self.productionLifecycle?.start()
#if NEEDLBAR_ACCEPTANCE_DRIVER
            case .acceptance:
                await self.acceptanceLifecycle?.start()
#endif
            }
        }
    }

    public func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            _ = OverviewDeepLink.open(url) { [weak self] in
                self?.menuBarController.openOverview()
            }
        }
    }

    public func applicationWillTerminate(_ notification: Notification) {
#if NEEDLBAR_ACCEPTANCE_DRIVER
        if case .acceptance = launch {
            cancelLifecycleTask()
            return
        }
#endif
        terminationController.performSynchronousSafetyCleanup(
            cancelStartup: { [weak self] in self?.cancelLifecycleTask() },
            stopNotifications: { [weak self] in self?.notificationService.stop() },
            stopMenuBarObservation: { [weak self] in self?.menuBarController.stopObserving() },
            stopSystemMetrics: { [weak self] in self?.stopSystemMetricsSynchronously() }
        )
    }

    public func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
#if NEEDLBAR_ACCEPTANCE_DRIVER
        if case .acceptance = launch {
            cancelLifecycleTask()
            lifecycleTask = Task { [weak self] in
                await self?.acceptanceLifecycle?.stop()
                sender.reply(toApplicationShouldTerminate: true)
                self?.lifecycleTask = nil
            }
            return .terminateLater
        }
#endif
        return terminationController.requestTermination(
            cancelStartup: { [weak self] in self?.cancelLifecycleTask() },
            stopNotifications: { [weak self] in self?.notificationService.stop() },
            stopMenuBarObservation: { [weak self] in self?.menuBarController.stopObserving() },
            stopLoginCoordinator: { [weak self] in
                guard let coordinator = self?.loginCoordinator else { return .complete }
                return await coordinator.stop()
            },
            stopRefreshCoordinator: { [weak self] in
                guard let self else { return }
                self.stopProductionRecovery()
                await self.widgetPublisher?.stop()
                await self.quotaLastReadings?.persister.stop()
                await self.refreshCoordinator?.stop()
            },
            reply: { shouldTerminate in
                sender.reply(toApplicationShouldTerminate: shouldTerminate)
            },
            resumeLoginAdmission: { [weak self] in
                self?.loginCoordinator?.resumeAfterDeniedTermination()
            },
            resumeNotifications: { [weak self] in
                Task { await self?.notificationService.start() }
            },
            stopSystemMetrics: { [weak self] in self?.stopSystemMetricsSynchronously() }
        )
    }

    private func cancelLifecycleTask() {
        lifecycleTask?.cancel()
        lifecycleTask = nil
        productionLifecycle?.cancelStart()
    }

    private func stopSystemMetricsSynchronously() {
        removeSystemMonitorConfigurationObserver()
        providerSnapshotForwardingTask?.cancel()
        providerSnapshotForwardingTask = nil
        systemMetricsForwardingTask?.cancel()
        systemMetricsForwardingTask = nil
        guard let systemMetricsService else { return }
        Task { await systemMetricsService.stop() }
    }
}

@MainActor
extension AppDelegate: ProductionLifecycleServing {
    func restoreProductionQuota() async {
        await quotaLastReadings?.restore(into: snapshotStore)
    }

    func startProductionMenu() async {
        // Replacing the private binary is safe only when the existing Claude
        // settings entry still belongs to the active connection.
        _ = try? ClaudeStatusLineConnectionManager().refreshEnabledHelper()
        await menuBarController.startObserving()
    }

    /// Returns at once: `ProductionLifecycleController.start()` awaits this before
    /// metrics and refresh. The install-location notice goes first and the Claude
    /// question follows from its completion, which does not run on Quit.
    func presentProductionOnboarding() async {
        let claudeOnboarding = claudeUsageOnboarding
        let presentClaudeOnboarding: @MainActor () -> Void = { claudeOnboarding?.presentIfNeeded() }
        if let installLocationNotice {
            installLocationNotice.presentIfNeeded(completion: presentClaudeOnboarding)
        } else {
            presentClaudeOnboarding()
        }
    }

    func startProductionSystem() async {
        guard providerSnapshotForwardingTask == nil, systemMetricsForwardingTask == nil else { return }
        let providerUpdates = await snapshotStore.updates()
        providerSnapshotForwardingTask = Task { [combinedSnapshotStore] in
            for await snapshots in providerUpdates {
                guard !Task.isCancelled else { return }
                await combinedSnapshotStore.applyProviders(snapshots)
            }
        }
        guard let systemMetricsService else { return }
        let systemUpdates = await systemMetricsService.updates()
        systemMetricsForwardingTask = Task { [combinedSnapshotStore] in
            for await snapshot in systemUpdates {
                guard !Task.isCancelled else { return }
                await combinedSnapshotStore.applySystem(snapshot)
            }
        }
        systemMonitorConfigurationObserver = NotificationCenter.default.addObserver(
            forName: ModuleConfiguration.systemMonitorDidChangeNotification,
            object: moduleConfiguration,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let systemMetricsService = self.systemMetricsService else { return }
                await systemMetricsService.setPublicIPEnabled(self.moduleConfiguration.systemMonitor.publicIPEnabled)
            }
        }
        await systemMetricsService.start(publicIPEnabled: moduleConfiguration.systemMonitor.publicIPEnabled)
    }

    func startProductionNotifications() async {
        await notificationService.start()
    }

    func startProductionPublisher() async {
        await widgetPublisher?.start(observing: snapshotStore)
        await quotaLastReadings?.persister.start(observing: snapshotStore)
    }

    func startProductionRefresh() async {
        await refreshCoordinator?.start()
    }

    func startProductionRecovery() async {
        await quotaRecoveryLifecycle?.start()
    }

    func stopProductionRecovery() { quotaRecoveryLifecycle?.stop() }

    func stopProductionRefresh() async {
        await refreshCoordinator?.stop()
    }

    func stopProductionPublisher() async {
        await widgetPublisher?.stop()
        await quotaLastReadings?.persister.stop()
    }

    func stopProductionNotifications() async {
        notificationService.stop()
    }

    func stopProductionSystem() async {
        removeSystemMonitorConfigurationObserver()
        providerSnapshotForwardingTask?.cancel()
        providerSnapshotForwardingTask = nil
        systemMetricsForwardingTask?.cancel()
        systemMetricsForwardingTask = nil
        await systemMetricsService?.stop()
    }

    func stopProductionMenu() async {
        menuBarController.stopObserving()
    }

    private func removeSystemMonitorConfigurationObserver() {
        guard let observer = systemMonitorConfigurationObserver else { return }
        NotificationCenter.default.removeObserver(observer)
        systemMonitorConfigurationObserver = nil
    }
}

#if NEEDLBAR_ACCEPTANCE_DRIVER
@MainActor
extension AppDelegate: AcceptanceLifecycleServing {
    func startMenu() async {
        await menuBarController.startObserving()
    }

    func startNotifications() async {
        await notificationService.start()
    }

    func startPublisher() async {
        await widgetPublisher?.start(observing: snapshotStore)
    }

    func startDriver() async {
        await acceptanceDriver?.start()
    }

    func stopDriver() async {
        await acceptanceDriver?.stop()
    }

    func stopPublisher() async {
        await widgetPublisher?.stop()
    }

    func stopNotifications() {
        notificationService.stop()
    }

    func stopMenu() {
        menuBarController.stopObserving()
    }
}
#endif

@MainActor
enum OverviewDeepLink {
    static func open(_ url: URL, showOverview: () -> Void) -> Bool {
        guard url.scheme == "needlbar",
              url.host == "overview",
              url.port == nil,
              url.user == nil,
              url.password == nil,
              url.path.isEmpty,
              url.query == nil,
              url.fragment == nil else {
            return false
        }
        showOverview()
        return true
    }
}

struct WidgetKitTimelineReloader: WidgetTimelineReloading {
    func reloadOverview() async {
        WidgetCenter.shared.reloadTimelines(ofKind: "NeedlbarOverview")
    }
}

private func makeWidgetPublisher() -> WidgetProjectionPublisher? {
    guard let id = Bundle.main.object(forInfoDictionaryKey: "NeedlbarAppGroupIdentifier") as? String,
          let directory = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) else { return nil }
    return WidgetProjectionPublisher(
        reloader: WidgetKitTimelineReloader(),
        destination: directory.appendingPathComponent("NeedlbarWidgetProjection.json")
    )
}

@MainActor
final class AccessoryTerminationController {
    private var terminationTask: Task<Void, Never>?
    private var isTerminating = false
    private var didPerformSynchronousSafetyCleanup = false

    func requestTermination(
        cancelStartup: @escaping @MainActor () -> Void,
        stopNotifications: @escaping @MainActor () -> Void,
        stopMenuBarObservation: @escaping @MainActor () -> Void,
        stopLoginCoordinator: @escaping @MainActor () async -> ProviderLoginCleanupResult,
        stopRefreshCoordinator: @escaping @MainActor () async -> Void,
        reply: @escaping @MainActor (Bool) -> Void,
        resumeLoginAdmission: @escaping @MainActor () -> Void,
        resumeNotifications: @escaping @MainActor () -> Void,
        stopSystemMetrics: @escaping @MainActor () -> Void = {}
    ) -> NSApplication.TerminateReply {
        guard !isTerminating else { return .terminateLater }
        isTerminating = true
        performSynchronousSafetyCleanup(
            cancelStartup: cancelStartup,
            stopNotifications: stopNotifications,
            stopMenuBarObservation: stopMenuBarObservation,
            stopSystemMetrics: stopSystemMetrics
        )
        terminationTask = Task { [weak self] in
            let loginCleanup = await stopLoginCoordinator()
            guard let self, self.isTerminating else { return }
            switch loginCleanup {
            case .complete:
                await stopRefreshCoordinator()
                guard self.isTerminating else { return }
                reply(true)
                self.terminationTask = nil
            case .pendingReap:
                reply(false)
                resumeLoginAdmission()
                resumeNotifications()
                self.isTerminating = false
                self.didPerformSynchronousSafetyCleanup = false
                self.terminationTask = nil
            }
        }
        return .terminateLater
    }

    func performSynchronousSafetyCleanup(
        cancelStartup: @escaping @MainActor () -> Void,
        stopNotifications: @escaping @MainActor () -> Void,
        stopMenuBarObservation: @escaping @MainActor () -> Void,
        stopSystemMetrics: @escaping @MainActor () -> Void = {}
    ) {
        guard !didPerformSynchronousSafetyCleanup else { return }
        didPerformSynchronousSafetyCleanup = true
        cancelStartup()
        stopNotifications()
        stopSystemMetrics()
        stopMenuBarObservation()
    }
}
