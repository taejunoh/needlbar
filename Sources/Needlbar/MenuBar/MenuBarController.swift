import AppKit
import Combine
import NeedlbarCore
import SwiftUI

@MainActor
public protocol StatusItemHandle: AnyObject {
    var title: String { get set }
    var tooltip: String { get set }
    var accessibilityLabel: String { get set }
    var usesIconFallback: Bool { get set }
    var action: (@MainActor () -> Void)? { get set }
    var availableWidth: Double { get }
    func presentDashboard(_ result: MenuBarDashboardRenderResult)
    func presentationAnchor() -> StatusItemPresentationAnchor?
    /// Shows the item as pressed while its panel is open. Visual only.
    func setPanelOpen(_ open: Bool)
}

public extension StatusItemHandle {
    /// Test doubles and non-AppKit hosts do not need to retain a tooltip.
    var tooltip: String {
        get { "" }
        set {}
    }
    var accessibilityLabel: String {
        get { "" }
        set {}
    }
    var usesIconFallback: Bool {
        get { false }
        set {}
    }
    var availableWidth: Double { 400 }
    func setPanelOpen(_ open: Bool) {}
    func presentDashboard(_ result: MenuBarDashboardRenderResult) {
        title = result.title
        tooltip = result.hoverHelp ?? ""
        accessibilityLabel = result.usesIconFallback ? "Needlbar" : result.tooltip
        usesIconFallback = result.usesIconFallback
    }
}

@MainActor
public protocol GlobalMouseDownMonitoringToken: AnyObject {
    func cancel()
}

@MainActor
public protocol GlobalMouseDownMonitoring: AnyObject {
    /// The handler receives the pointer's screen location at the mouse-down.
    func start(_ handler: @escaping @MainActor (NSPoint) -> Void) -> any GlobalMouseDownMonitoringToken
}

@MainActor
public final class AppKitGlobalMouseDownMonitor: GlobalMouseDownMonitoring {
    public init() {}

    public func start(_ handler: @escaping @MainActor (NSPoint) -> Void) -> any GlobalMouseDownMonitoringToken {
        let monitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { _ in
            // Read the pointer now; the handler runs a turn later.
            let location = NSEvent.mouseLocation
            Task { @MainActor in
                handler(location)
            }
        }
        return Token(monitor: monitor)
    }

    @MainActor
    private final class Token: GlobalMouseDownMonitoringToken {
        private var monitor: Any?

        init(monitor: Any?) {
            self.monitor = monitor
        }

        func cancel() {
            guard let monitor else { return }
            self.monitor = nil
            NSEvent.removeMonitor(monitor)
        }

    }
}

@MainActor
public protocol StatusItemFactory: AnyObject {
    func makeStatusItem() -> any StatusItemHandle
    func removeStatusItem(_ statusItem: any StatusItemHandle)
}

@MainActor
public final class MenuBarController: NSObject {
    private let configuration: ModuleConfiguration
    private let snapshotStore: ProviderSnapshotStore
    private let combinedSnapshotStore: CombinedSnapshotStore
    private let observeProviderSnapshots: Bool
    private let statusItemFactory: any StatusItemFactory
    private let globalMouseDownMonitor: any GlobalMouseDownMonitoring
    private let panelPresenter: any MenuPanelPresenting
    private let onModuleActivated: @MainActor (MenuModuleID) -> Void
    private let onOverviewShown: @MainActor () -> Void
    private let onRetryRequested: @MainActor () -> Void
    private let onProviderLoginRequested: @MainActor (ProviderID) -> Void
    private let onSettingsRequested: @MainActor () -> Void
    private let onAnalyticsRequested: @MainActor () -> Void
    private let onQuitRequested: @MainActor () -> Void
    private let openCursorSpending: @MainActor () -> Void
    private let openClaudeUsage: @MainActor () -> Bool
    private let openAPIBilling: @MainActor (ProviderAPIBillingAction) -> Bool
    private let settingsWindowController: SettingsWindowController
    private let actions: SettingsActions
    private var claudeAutomaticChecksObservation: AnyCancellable?
    private var claudeCheckInFlightObservation: AnyCancellable?
    private var loginStatesObservation: AnyCancellable?
    private var statusItem: (any StatusItemHandle)?
    private var deepLinkStatusItem: (any StatusItemHandle)?
    /// The item whose panel is open, so it can be shown pressed and released again.
    private var panelStatusItem: (any StatusItemHandle)?
    private var cachedCombinedSnapshot: CombinedUsageSnapshot
    private var configurationObserver: NSObjectProtocol?
    private var providerObservationTask: Task<Void, Never>?
    private var combinedObservationTask: Task<Void, Never>?
    private var globalMouseDownMonitoringToken: (any GlobalMouseDownMonitoringToken)?
    /// How long after a mouse-down closed the panel the status item's action is
    /// still that same click. Where another process draws the menu bar, the
    /// action followed the press by 19 ms (macOS 27.2.1); the rest is margin for
    /// a busy main thread and for an action sent on mouse-up.
    static let closingPressWindow: TimeInterval = 0.5
    /// Monotonic seconds. Tests replace it.
    var uptime: @MainActor () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
    /// Set when a mouse-down outside the panel closed it; see `activate`.
    private var closingPressDeadline: TimeInterval?
    private var panelPresentationGeneration: UInt64 = 0
    private var snapshotRequestGeneration: UInt64 = 0
    private var observationGeneration: UInt64 = 0
    private var activeMenuModule: MenuModuleID?
    private var dashboardModel: SystemDashboardModel?
    private var displayedDashboardLayout: SystemDashboardPopoverLayout?
    private var displayedDashboardAnchor: StatusItemPresentationAnchor?
    private var displayedBillingState = DashboardAPIBillingLinkState()
    private var displayedClaudeUsageState = DashboardClaudeUsageLinkState()

    var settingsPreviewResult: MenuBarDashboardRenderResult { settingsWindowController.previewResult }
    /// Whether the dashboard model currently shows Check now as in flight.
    var dashboardShowsClaudeCheckInFlight: Bool {
        dashboardModel?.presentation.ai.contains { $0.checkNowAction?.isInFlight == true } ?? false
    }
    /// The height the displayed dashboard content currently takes.
    var displayedDashboardHeight: CGFloat? { displayedDashboardLayout?.height }
    /// The provider rows the dashboard model currently carries.
    var dashboardProviderRows: [SystemDashboardPresentation.AIProvider] { dashboardModel?.presentation.ai ?? [] }
    /// Whether the dashboard model currently carries the automatic checks prompt.
    var dashboardShowsClaudeAutomaticChecksPrompt: Bool {
        dashboardModel?.presentation.ai.contains { $0.automaticChecksPrompt != nil } ?? false
    }

    public init(
        configuration: ModuleConfiguration,
        snapshotStore: ProviderSnapshotStore,
        combinedSnapshotStore: CombinedSnapshotStore = CombinedSnapshotStore(),
        observeProviderSnapshots: Bool = true,
        actions: SettingsActions,
        notificationPreferences: QuotaNotificationPreferences,
        notificationService: QuotaNotificationService,
        statusItemFactory: any StatusItemFactory = AppKitStatusItemFactory(),
        globalMouseDownMonitor: any GlobalMouseDownMonitoring = AppKitGlobalMouseDownMonitor(),
        panelPresenter: any MenuPanelPresenting = AppKitMenuPanelPresenter(),
        onModuleActivated: @escaping @MainActor (MenuModuleID) -> Void = { _ in },
        onOverviewShown: @escaping @MainActor () -> Void = {},
        onRetryRequested: @escaping @MainActor () -> Void = {},
        onProviderLoginRequested: @escaping @MainActor (ProviderID) -> Void = { _ in },
        onSettingsRequested: @escaping @MainActor () -> Void = {},
        onAnalyticsRequested: @escaping @MainActor () -> Void = {},
        onQuitRequested: @escaping @MainActor () -> Void = {},
        openCursorSpending: @escaping @MainActor () -> Void = { _ = CursorSpendingAction.open() },
        openClaudeUsage: @escaping @MainActor () -> Bool = { ClaudeUsageAction.open() },
        openAPIBilling: @escaping @MainActor (ProviderAPIBillingAction) -> Bool = { ProviderAPIBillingActionRouter.open($0) },
        claudeStatusLineManager: ClaudeStatusLineConnectionManager = ClaudeStatusLineConnectionManager()
    ) {
        self.configuration = configuration
        self.snapshotStore = snapshotStore
        self.combinedSnapshotStore = combinedSnapshotStore
        self.observeProviderSnapshots = observeProviderSnapshots
        self.statusItemFactory = statusItemFactory
        self.globalMouseDownMonitor = globalMouseDownMonitor
        self.panelPresenter = panelPresenter
        self.onModuleActivated = onModuleActivated
        self.onOverviewShown = onOverviewShown
        self.onRetryRequested = onRetryRequested
        self.onProviderLoginRequested = onProviderLoginRequested
        self.onSettingsRequested = onSettingsRequested
        self.onAnalyticsRequested = onAnalyticsRequested
        self.onQuitRequested = onQuitRequested
        self.openCursorSpending = openCursorSpending
        self.openClaudeUsage = openClaudeUsage
        self.openAPIBilling = openAPIBilling
        self.actions = actions
        self.settingsWindowController = SettingsWindowController(
            configuration: configuration,
            actions: actions,
            notificationPreferences: notificationPreferences,
            notificationService: notificationService,
            openCursorSpending: openCursorSpending,
            openClaudeUsage: openClaudeUsage,
            claudeStatusLineManager: claudeStatusLineManager,
            onClaudeStatusLineDisconnected: {
                Task {
                    await snapshotStore.reconcileClaudeStatusLineQuota(activeGeneration: {
                        ClaudeStatusLineCacheRepository().activeGeneration()
                    })
                }
            }
        )
        self.cachedCombinedSnapshot = CombinedUsageSnapshot(
            system: nil, providers: [], capturedAt: .distantPast, systemAvailability: [:]
        )
        super.init()
        panelPresenter.onDismiss = { [weak self] in
            self?.panelDidDismiss()
        }
    }

    public convenience init(
        configuration: ModuleConfiguration,
        snapshotStore: ProviderSnapshotStore,
        combinedSnapshotStore: CombinedSnapshotStore = CombinedSnapshotStore(),
        observeProviderSnapshots: Bool = true,
        loginCoordinator: ProviderLoginCoordinator,
        snapshotExportController: SnapshotExportController,
        notificationPreferences: QuotaNotificationPreferences,
        notificationService: QuotaNotificationService,
        statusItemFactory: any StatusItemFactory = AppKitStatusItemFactory(),
        globalMouseDownMonitor: any GlobalMouseDownMonitoring = AppKitGlobalMouseDownMonitor(),
        panelPresenter: any MenuPanelPresenting = AppKitMenuPanelPresenter(),
        onModuleActivated: @escaping @MainActor (MenuModuleID) -> Void = { _ in },
        onOverviewShown: @escaping @MainActor () -> Void = {},
        onRetryRequested: @escaping @MainActor () -> Void = {},
        onProviderLoginRequested: @escaping @MainActor (ProviderID) -> Void = { _ in },
        onSettingsRequested: @escaping @MainActor () -> Void = {},
        onAnalyticsRequested: @escaping @MainActor () -> Void = {},
        onQuitRequested: @escaping @MainActor () -> Void = {},
        openCursorSpending: @escaping @MainActor () -> Void = { _ = CursorSpendingAction.open() },
        openClaudeUsage: @escaping @MainActor () -> Bool = { ClaudeUsageAction.open() },
        openAPIBilling: @escaping @MainActor (ProviderAPIBillingAction) -> Bool = { ProviderAPIBillingActionRouter.open($0) }
    ) {
        self.init(
            configuration: configuration,
            snapshotStore: snapshotStore,
            combinedSnapshotStore: combinedSnapshotStore,
            observeProviderSnapshots: observeProviderSnapshots,
            actions: SettingsActions(
                loginCoordinator: loginCoordinator,
                snapshotExportController: snapshotExportController
            ),
            notificationPreferences: notificationPreferences,
            notificationService: notificationService,
            statusItemFactory: statusItemFactory,
            globalMouseDownMonitor: globalMouseDownMonitor,
            panelPresenter: panelPresenter,
            onModuleActivated: onModuleActivated,
            onOverviewShown: onOverviewShown,
            onRetryRequested: onRetryRequested,
            onProviderLoginRequested: onProviderLoginRequested,
            onSettingsRequested: onSettingsRequested,
            onAnalyticsRequested: onAnalyticsRequested,
            onQuitRequested: onQuitRequested,
            openCursorSpending: openCursorSpending,
            openClaudeUsage: openClaudeUsage,
            openAPIBilling: openAPIBilling
        )
    }

    public var activeModuleIDs: [MenuModuleID] {
        statusItem == nil ? [] : [.overview]
    }

    public func refresh() async {
        let snapshots = await snapshotStore.snapshots()
        await combinedSnapshotStore.applyProviders(snapshots)
        let combined = await combinedSnapshotStore.snapshot()
        reconcile(using: combined)
    }

    public func startObserving() async {
        guard configurationObserver == nil, providerObservationTask == nil, combinedObservationTask == nil else { return }
        observationGeneration &+= 1
        let generation = observationGeneration
        let providerUpdates = observeProviderSnapshots ? await snapshotStore.updates() : nil
        let combinedUpdates = await combinedSnapshotStore.updates()
        await refresh()
        configurationObserver = NotificationCenter.default.addObserver(
            forName: ModuleConfiguration.didChangeNotification,
            object: configuration,
            queue: nil
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.observationGeneration == generation else { return }
                self.reconcile(using: self.cachedCombinedSnapshot)
            }
        }
        // The Claude row's prompt follows the automatic checks setting.
        claudeAutomaticChecksObservation = actions.$claudeAutomaticChecksEnabled.dropFirst().sink { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.observationGeneration == generation else { return }
                self.reconcile(using: self.cachedCombinedSnapshot)
            }
        }
        // "Check now" reads "Checking…" while a Claude quota check is running.
        claudeCheckInFlightObservation = actions.$claudeCheckInFlight.dropFirst().sink { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.observationGeneration == generation else { return }
                self.reconcile(using: self.cachedCombinedSnapshot)
            }
        }
        // The Codex row's sign-in button follows the sign-in state.
        loginStatesObservation = actions.$loginStates.dropFirst().sink { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.observationGeneration == generation else { return }
                self.reconcile(using: self.cachedCombinedSnapshot)
            }
        }
        if let providerUpdates {
            providerObservationTask = Task { @MainActor [weak self] in
                for await snapshots in providerUpdates {
                    guard !Task.isCancelled else { return }
                    guard let self, self.observationGeneration == generation else { return }
                    await self.combinedSnapshotStore.applyProviders(snapshots)
                }
            }
        }
        combinedObservationTask = Task { @MainActor [weak self] in
            for await snapshot in combinedUpdates {
                guard !Task.isCancelled else { return }
                guard let self, self.observationGeneration == generation else { return }
                self.reconcile(using: snapshot)
            }
        }
    }

    public func stopObserving() {
        observationGeneration &+= 1
        dismissPanelAndCleanUp()
        providerObservationTask?.cancel()
        providerObservationTask = nil
        combinedObservationTask?.cancel()
        combinedObservationTask = nil
        claudeAutomaticChecksObservation = nil
        claudeCheckInFlightObservation = nil
        loginStatesObservation = nil
        if let configurationObserver {
            NotificationCenter.default.removeObserver(configurationObserver)
            self.configurationObserver = nil
        }
    }

    public func openOverview() {
        let item: any StatusItemHandle
        if let statusItem {
            item = statusItem
        } else if let deepLinkStatusItem {
            item = deepLinkStatusItem
        } else {
            let created = statusItemFactory.makeStatusItem()
            created.title = "Needlbar"
            // The temporary item is there only while its panel is shown, so its
            // click closes the panel. Closing removes the item, so that waits
            // until the click has been delivered.
            created.action = { [weak self, weak created] in
                Task { @MainActor [weak self, weak created] in
                    guard let self, let created, self.deepLinkStatusItem === created else { return }
                    self.panelPresenter.dismiss()
                }
            }
            deepLinkStatusItem = created
            item = created
        }
        snapshotRequestGeneration &+= 1
        showPanel(for: .overview, snapshot: cachedCombinedSnapshot, from: item)
    }

    private func reconcile(using snapshot: CombinedUsageSnapshot) {
        cachedCombinedSnapshot = snapshot
        let monitorConfiguration = configuration.systemMonitor
        settingsWindowController.update(snapshot: snapshot, configuration: monitorConfiguration)
        if let dashboardModel {
            dashboardModel.update(
                snapshot: snapshot, configuration: monitorConfiguration,
                claudeAutomaticChecksOff: claudeAutomaticChecksOff,
                claudeCheckInFlight: actions.claudeCheckInFlight,
                loginStates: actions.loginStates)
        } else {
            dashboardModel = SystemDashboardModel(
                snapshot: snapshot, configuration: monitorConfiguration,
                claudeAutomaticChecksOff: claudeAutomaticChecksOff,
                claudeCheckInFlight: actions.claudeCheckInFlight,
                loginStates: actions.loginStates)
        }
        resizeDisplayedDashboardIfNeeded()
        let item: any StatusItemHandle
        if let statusItem {
            item = statusItem
        } else {
            let created = statusItemFactory.makeStatusItem()
            statusItem = created
            item = created
        }
        let rendered = MenuBarDashboardRenderer.render(
            snapshot: snapshot,
            configuration: monitorConfiguration,
            availableWidth: item.availableWidth
        )
        item.presentDashboard(rendered)
        item.action = { [weak self, weak item] in
            guard let self, let item else { return }
            self.activate(.overview, from: item)
        }
    }

    private func activate(_ module: MenuModuleID, from item: any StatusItemHandle) {
        onModuleActivated(module)
        snapshotRequestGeneration &+= 1
        let requestGeneration = snapshotRequestGeneration
        // A press that closed the panel answers for one action, and not for long.
        let isTheClickThatClosedThePanel = closingPressDeadline.map { uptime() <= $0 } ?? false
        closingPressDeadline = nil
        if panelPresenter.isShown, activeMenuModule == module {
            panelPresenter.dismiss()
            return
        }
        guard !isTheClickThatClosedThePanel else { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            let snapshot = await self.combinedSnapshotStore.snapshot()
            guard !Task.isCancelled, self.snapshotRequestGeneration == requestGeneration else { return }
            self.showPanel(for: module, snapshot: snapshot, from: item)
        }
    }

    private func showPanel(
        for module: MenuModuleID,
        snapshot: CombinedUsageSnapshot,
        from item: any StatusItemHandle
    ) {
        if panelPresenter.isShown, activeMenuModule == module {
            panelPresenter.dismiss()
            return
        }
        guard module == .overview else { return }
        // Resolve the current anchor before constructing SwiftUI content. Besides
        // avoiding work when the status item is no longer on-screen, this keeps the
        // height budget tied to the display that owns the clicked item.
        guard let anchor = item.presentationAnchor() else {
            dismissPanelAndCleanUp()
            return
        }
        let monitorConfiguration = configuration.systemMonitor
        let model: SystemDashboardModel
        if let dashboardModel {
            model = dashboardModel
        } else {
            model = SystemDashboardModel(
                snapshot: snapshot, configuration: monitorConfiguration,
                claudeAutomaticChecksOff: claudeAutomaticChecksOff,
                claudeCheckInFlight: actions.claudeCheckInFlight,
                loginStates: actions.loginStates)
            dashboardModel = model
        }
        displayedBillingState = .init()
        displayedClaudeUsageState = .init()
        let layout = SystemDashboardPopoverLayout(height: SystemDashboardPanelSizing.fallbackHeight)
        let naturalHeight = SystemDashboardPopoverMeasurement.naturalHeight(
            for: model,
            layout: layout,
            billingState: displayedBillingState,
            claudeUsageState: displayedClaudeUsageState
        )
        let panelHeight = SystemDashboardPanelSizing.height(
            naturalContentHeight: naturalHeight,
            visibleScreenHeight: anchor.visibleFrameInScreen.height
        )
        layout.height = panelHeight
        let view = AnyView(SystemDashboardPopoverView(
            model: model,
            layout: layout,
            onShowSettings: { [weak self] in self?.performSettingsAction() },
            onShowAnalytics: { [weak self] in self?.performAnalyticsAction() },
            onQuitRequested: { [weak self] in self?.performQuitAction() },
            onProviderAction: { [weak self] provider in
                self?.performAuthenticationAction(for: provider)
            },
            onAPIBillingAction: { [weak self] action in
                self?.performAPIBillingAction(action) ?? false
            },
            onAPIBillingStateChanged: { [weak self] state in
                self?.displayedAPIBillingStateDidChange(state)
            },
            onClaudeUsageAction: { [weak self] in
                self?.openClaudeUsage() ?? false
            },
            onClaudeUsageStateChanged: { [weak self] state in
                self?.displayedClaudeUsageStateDidChange(state)
            },
            onClaudeCheckNow: { [weak self] in
                self?.performClaudeCheckNowAction()
            },
            onClaudeAutomaticChecksTurnOn: { [weak self] in
                self?.performClaudeAutomaticChecksTurnOnAction()
            },
            onQuotaDetailsExpansionChanged: { [weak self] in
                self?.resizeDisplayedDashboardIfNeeded()
            }
        ))
        cancelGlobalMouseDownMonitoring()
        let hostingController = NSHostingController(rootView: view)
        guard panelPresenter.present(hostingController, anchoredAt: anchor) else {
            dismissPanelAndCleanUp()
            return
        }
        panelStatusItem = item
        item.setPanelOpen(true)
        activeMenuModule = module
        displayedDashboardLayout = layout
        displayedDashboardAnchor = anchor
        closingPressDeadline = nil
        panelPresentationGeneration &+= 1
        let presentationGeneration = panelPresentationGeneration
        globalMouseDownMonitoringToken = globalMouseDownMonitor.start { [weak self] _ in
            guard let self,
                self.panelPresentationGeneration == presentationGeneration,
                self.panelPresenter.isShown
            else { return }
            self.panelPresenter.dismiss()
            // Where the menu bar is drawn by another process, a press on the
            // status item is a mouse-down in that process: it closes the panel
            // here, and the item's action arrives a moment later. That action
            // is the same click and must not open the panel again. Where the
            // press landed does not settle whose click it is: the item's frame
            // is known for one display only, goes stale as the item's width
            // changes, and leaves out the top edge of the screen.
            self.closingPressDeadline = self.uptime() + MenuBarController.closingPressWindow
        }
        // The panel is on screen. A closing click and a failed presentation
        // return before this line, so neither is reported as an open.
        onOverviewShown()
    }

    private func cancelGlobalMouseDownMonitoring() {
        globalMouseDownMonitoringToken?.cancel()
        globalMouseDownMonitoringToken = nil
    }

    private func panelDidDismiss() {
        panelStatusItem?.setPanelOpen(false)
        panelStatusItem = nil
        panelPresentationGeneration &+= 1
        snapshotRequestGeneration &+= 1
        cancelGlobalMouseDownMonitoring()
        activeMenuModule = nil
        displayedDashboardLayout = nil
        displayedDashboardAnchor = nil
        displayedBillingState = .init()
        displayedClaudeUsageState = .init()
        if let temporary = deepLinkStatusItem {
            statusItemFactory.removeStatusItem(temporary)
            deepLinkStatusItem = nil
        }
    }

    private func dismissPanelAndCleanUp() {
        if panelPresenter.isShown {
            panelPresenter.dismiss()
        } else {
            panelDidDismiss()
        }
    }

    private func resizeDisplayedDashboardIfNeeded() {
        guard panelPresenter.isShown,
              activeMenuModule == .overview,
              let model = dashboardModel,
              let layout = displayedDashboardLayout,
              let anchor = displayedDashboardAnchor
        else { return }

        let naturalHeight = SystemDashboardPopoverMeasurement.naturalHeight(
            for: model,
            layout: layout,
            billingState: displayedBillingState,
            claudeUsageState: displayedClaudeUsageState
        )
        let proposedHeight = SystemDashboardPanelSizing.height(
            naturalContentHeight: naturalHeight,
            visibleScreenHeight: anchor.visibleFrameInScreen.height
        )
        guard SystemDashboardPanelSizing.shouldResize(current: layout.height, proposed: proposedHeight) else { return }

        // The content takes its new height first, so it and the window change in the
        // same pass; a refused resize puts the old height back.
        // Neither assignment animates: the window snaps, so the panel's frame and
        // footer must not ease toward the new height afterwards.
        let previousHeight = layout.height
        withTransaction(Transaction(animation: nil)) {
            layout.height = proposedHeight
        }
        if !panelPresenter.resize(
            to: NSSize(width: SystemDashboardPanelSizing.width, height: proposedHeight),
            anchoredAt: anchor
        ) {
            withTransaction(Transaction(animation: nil)) {
                layout.height = previousHeight
            }
        }
    }

    func performRetryAction() {
        onRetryRequested()
    }

    /// "Check now" runs the same manual refresh as retry and leaves the panel
    /// shown, so the user can watch the value change.
    func performClaudeCheckNowAction() {
        onRetryRequested()
    }

    /// Only an explicit false shows the prompt: nil means these actions carry no
    /// preference, as in the acceptance build, whose fixtures must not depend on
    /// the developer's defaults.
    private var claudeAutomaticChecksOff: Bool {
        actions.claudeAutomaticChecksEnabled == false
    }

    /// "Turn on" sets the preference and leaves the panel shown. It starts no run
    /// here: the app observes the preference and tells the refresh coordinator.
    func performClaudeAutomaticChecksTurnOnAction() {
        actions.setClaudeAutomaticChecksEnabled(true)
    }

    func performAPIBillingAction(_ action: ProviderAPIBillingAction) -> Bool {
        openAPIBilling(action)
    }

    func displayedAPIBillingStateDidChange(_ state: DashboardAPIBillingLinkState) {
        displayedBillingState = state
        resizeDisplayedDashboardIfNeeded()
    }

    func displayedClaudeUsageStateDidChange(_ state: DashboardClaudeUsageLinkState) {
        displayedClaudeUsageState = state
        resizeDisplayedDashboardIfNeeded()
    }

    func performSettingsAction() {
        panelPresenter.dismiss()
        showSettings()
    }

    func performAnalyticsAction() {
        panelPresenter.dismiss()
        onAnalyticsRequested()
    }

    func performQuitAction() {
        panelPresenter.dismiss()
        onQuitRequested()
    }

    func performAuthenticationAction(for provider: ProviderID) {
        let action: ProviderAuthenticationAction
        switch provider {
        case .claude:
            action = .openClaudeUsage(title: "View Claude usage")
        case .codex:
            action = .browserLogin(title: "Sign in with ChatGPT")
        case .cursor:
            action = .openCursorSpending(title: "Open Grok Spending")
        case .gemini:
            return
        }
        performPresentedAuthenticationAction(action, for: provider)
    }

    @discardableResult
    func performPresentedAuthenticationAction(_ action: ProviderAuthenticationAction, for provider: ProviderID) -> Bool {
        if case .openClaudeUsage = action {
            return openClaudeUsage()
        }
        panelPresenter.dismiss()
        switch action {
        case .browserLogin:
            onProviderLoginRequested(provider)
            return true
        case .openCursorSpending:
            _ = openCursorSpending()
            return true
        case .openClaudeUsage:
            return openClaudeUsage()
        }
    }

    private func showSettings() {
        onSettingsRequested()
        settingsWindowController.showSettings()
    }
}

@MainActor
public final class AppKitStatusItemFactory: StatusItemFactory {
    private let statusBar: NSStatusBar

    public init(statusBar: NSStatusBar = .system) {
        self.statusBar = statusBar
    }

    public func makeStatusItem() -> any StatusItemHandle {
        AppKitStatusItemHandle(statusItem: statusBar.statusItem(withLength: NSStatusItem.variableLength))
    }

    public func removeStatusItem(_ statusItem: any StatusItemHandle) {
        guard let appKitStatusItem = statusItem as? AppKitStatusItemHandle else { return }
        statusBar.removeStatusItem(appKitStatusItem.statusItem)
    }
}

@MainActor
private final class AppKitStatusItemHandle: NSObject, StatusItemHandle {
    let statusItem: NSStatusItem
    private var dashboardPresenter: MenuBarDashboardButtonPresenter?
    private var isPanelOpen = false
    var action: (@MainActor () -> Void)? {
        didSet {
            statusItem.button?.target = self
            statusItem.button?.action = #selector(performAction)
        }
    }

    var title: String {
        get { statusItem.button?.title ?? "" }
        set { statusItem.button?.title = newValue }
    }

    var tooltip: String {
        get { statusItem.button?.toolTip ?? "" }
        set {
            // An empty string means no hover help. Assign only on a real change, nil first:
            // see `MenuBarDashboardButtonPresenter.applyHoverHelp`.
            guard let button = statusItem.button else { return }
            let text: String? = newValue.isEmpty ? nil : newValue
            if button.toolTip == text { return }
            button.toolTip = nil
            button.toolTip = text
        }
    }

    var accessibilityLabel: String {
        get { statusItem.button?.accessibilityLabel() ?? "" }
        set { statusItem.button?.setAccessibilityLabel(newValue) }
    }

    var usesIconFallback: Bool {
        didSet { updateIconFallbackAppearance() }
    }

    func presentDashboard(_ result: MenuBarDashboardRenderResult) {
        guard let button = statusItem.button else {
            title = result.title
            tooltip = result.hoverHelp ?? ""
            accessibilityLabel = result.usesIconFallback ? "Needlbar" : result.tooltip
            usesIconFallback = result.usesIconFallback
            return
        }
        if dashboardPresenter == nil {
            dashboardPresenter = MenuBarDashboardButtonPresenter(
                button: button,
                width: { [weak self] in self?.availableWidth ?? 240 },
                setLength: { [weak self] length in
                    guard let self, self.statusItem.length != length else { return }
                    self.statusItem.length = length
                }
            )
        }
        dashboardPresenter?.present(result)
    }

    func setPanelOpen(_ open: Bool) {
        NSObject.cancelPreviousPerformRequests(
            withTarget: self, selector: #selector(reassertHighlight), object: nil)
        isPanelOpen = open
        statusItem.button?.highlight(open)
        // A click still being tracked ends by clearing the highlight. The default run-loop
        // mode runs again only after that tracking loop, so the highlight is put back then.
        if open { perform(#selector(reassertHighlight), with: nil, afterDelay: 0, inModes: [.default]) }
    }

    @objc private func reassertHighlight() {
        guard isPanelOpen else { return }
        statusItem.button?.highlight(true)
    }

    var availableWidth: Double {
        guard let button = statusItem.button,
              let screen = button.window?.screen else { return 240 }
        // There is no public API for the width occupied by neighboring menu items.
        // Keep a conservative cap and use the notch's top-right auxiliary area when
        // AppKit exposes it, rather than treating a fraction of the whole display as
        // available to Needlbar.
        if let auxiliaryArea = screen.auxiliaryTopRightArea, auxiliaryArea.width > 0 {
            return min(240, auxiliaryArea.width)
        }
        return 240
    }

    init(statusItem: NSStatusItem) {
        self.statusItem = statusItem
        usesIconFallback = false
        statusItem.button?.font = NSFont.menuFont(ofSize: 0)
        super.init()
    }

    private func updateIconFallbackAppearance() {
        guard let button = statusItem.button else { return }
        if usesIconFallback {
            button.image = NeedlbarGlyph.templateImage()
            button.imagePosition = .imageOnly
            button.imageScaling = .scaleProportionallyDown
            button.title = ""
            button.setAccessibilityElement(true)
            button.setAccessibilityLabel("Needlbar")
            statusItem.length = 22
        } else {
            button.image = nil
            button.imagePosition = .noImage
            statusItem.length = NSStatusItem.variableLength
        }
    }

    func presentationAnchor() -> StatusItemPresentationAnchor? {
        guard let button = statusItem.button,
              let window = button.window,
              let screen = window.screen else {
            return nil
        }
        let buttonFrameInScreen = window.convertToScreen(button.convert(button.bounds, to: nil))
        return StatusItemPresentationAnchor(
            buttonFrameInScreen: buttonFrameInScreen,
            visibleFrameInScreen: screen.visibleFrame
        )
    }

    @objc private func performAction() {
        action?()
    }
}
