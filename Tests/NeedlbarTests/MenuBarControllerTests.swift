import AppKit
import Foundation
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

@MainActor
@Test func defaultConfigurationCreatesOnlyTheOverviewStatusItem() async {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    let factory = FakeStatusItemFactory()
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: factory
    )

    await controller.refresh()

    #expect(controller.activeModuleIDs == [.overview])
    #expect(factory.created.count == 1)
    #expect(factory.created[0].title.contains("CPU —"))
}

@MainActor
@Test func controllerPassesStructuredDashboardWithoutReplacingHandle() async throws {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    let factory = FakeStatusItemFactory()
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: factory
    )

    await controller.refresh()
    let item = try #require(factory.created.last)
    let result = try #require(item.dashboardResults.last)

    #expect(!result.segments.isEmpty)
    #expect(item.tooltip == (result.hoverHelp ?? ""))
    #expect(item.accessibilityLabel == result.tooltip)
    #expect(item.action != nil)
    #expect(item.presentationAnchor() == FakeStatusItemHandle.literalAnchor)

    await controller.refresh()

    #expect(factory.created.count == 1)
    #expect(factory.created[0] === item)
}

@MainActor
@Test func enablingClaudeAddsItWithoutRecreatingOverview() async throws {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    let factory = FakeStatusItemFactory()
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: factory
    )
    await controller.refresh()
    let overview = try #require(factory.created.first)

    configuration.claude = ModuleSettings(isEnabled: true, metric: .quotaRemaining)
    await controller.refresh()

    #expect(controller.activeModuleIDs == [.overview])
    #expect(factory.created.count == 1)
    #expect(factory.created[0] === overview)
    #expect(factory.removed.isEmpty)
}

@MainActor
@Test func disablingAModuleRemovesOnlyThatStatusItem() async throws {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    configuration.claude = ModuleSettings(isEnabled: true, metric: .quotaRemaining)
    let factory = FakeStatusItemFactory()
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: factory
    )
    await controller.refresh()
    let overview = try #require(factory.created.first)
    let claude = try #require(factory.created.last)

    configuration.claude = ModuleSettings(isEnabled: false, metric: .quotaRemaining)
    await controller.refresh()

    #expect(controller.activeModuleIDs == [.overview])
    #expect(factory.created.count == 1)
    #expect(factory.removed.isEmpty)
    #expect(factory.created[0] === overview)
}

@MainActor
@Test func anExistingModuleUpdatesItsTitleAndActionWithoutReplacement() async throws {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    configuration.overview = ModuleSettings(isEnabled: true, metric: .tokensToday)
    var monitor = configuration.systemMonitor
    monitor.ai[.claude] = AIProviderDisplayPreference(metric: .usage)
    configuration.setSystemMonitor(monitor)
    let store = ProviderSnapshotStore()
    let factory = FakeStatusItemFactory()
    var activatedModules: [MenuModuleID] = []
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: store,
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: factory,
        onModuleActivated: { activatedModules.append($0) }
    )
    await controller.refresh()
    let overview = try #require(factory.created.first)
    let initialActionAssignments = overview.actionAssignmentCount

    await store.applyUsage(menuBarUsage(totalTokens: 1_420), for: .claude)
    await controller.refresh()
    overview.performAction()

    #expect(factory.created.count == 1)
    #expect(factory.removed.isEmpty)
    #expect(overview.title.contains("AI CL 1.42K"))
    #expect(overview.actionAssignmentCount > initialActionAssignments)
    #expect(activatedModules == [.overview])
}

@MainActor
@Test func observingConfigurationChangesReconcilesEnabledModules() async {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    let factory = FakeStatusItemFactory()
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: factory
    )
    await controller.startObserving()
    defer { controller.stopObserving() }

    var monitor = configuration.systemMonitor
    monitor.visibleModules = [.cpu]
    configuration.setSystemMonitor(monitor)

    let observedChange = await eventually {
        controller.activeModuleIDs == [.overview] && factory.created.count == 1
    }
    #expect(observedChange)
}

@MainActor
@Test func observingSnapshotChangesRendersTheUpdatedTitle() async throws {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    configuration.overview = ModuleSettings(isEnabled: true, metric: .tokensToday)
    var monitor = configuration.systemMonitor
    monitor.ai[.claude] = AIProviderDisplayPreference(metric: .usage)
    configuration.setSystemMonitor(monitor)
    let store = ProviderSnapshotStore()
    let factory = FakeStatusItemFactory()
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: store,
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: factory
    )
    await controller.startObserving()
    defer { controller.stopObserving() }
    let overview = try #require(factory.created.first)

    await store.applyUsage(menuBarUsage(totalTokens: 1_420), for: .claude)

    #expect(await eventually { overview.title.contains("AI CL 1.42K") })
}

@MainActor
@Test func observingCombinedSystemSnapshotRendersCPUInTheSingleDashboardItem() async throws {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    let combinedStore = CombinedSnapshotStore()
    let factory = FakeStatusItemFactory()
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        combinedSnapshotStore: combinedStore,
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: factory
    )
    await controller.startObserving()
    defer { controller.stopObserving() }
    let item = try #require(factory.created.first)

    await combinedStore.applySystem(
        SystemMetricsSnapshot(
            capturedAt: Date(timeIntervalSince1970: 10_000),
            cpu: .init(totalUsage: MetricPercentage(24), perCoreUsage: []),
            memory: .init(usedBytes: nil, freeBytes: nil, swapUsedBytes: nil, pressure: nil),
            disks: [],
            network: .init(
                uploadBytesPerSecond: nil, downloadBytesPerSecond: nil,
                localIPAddresses: [], publicIPAddress: nil
            ),
            battery: .init(level: nil, isCharging: nil, health: nil),
            availability: [.cpu: .fresh(capturedAt: Date(timeIntervalSince1970: 10_000))]
        ),
        at: Date(timeIntervalSince1970: 10_000)
    )

    #expect(await eventually { item.title.contains("CPU 24%") })
}

@MainActor
@Test func liveCombinedUpdatesRefreshTheDashboardModelWithoutRepresentingThePanel() async throws {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    let combinedStore = CombinedSnapshotStore()
    let factory = FakeStatusItemFactory()
    let presenter = FakeMenuPanelPresenter()
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        combinedSnapshotStore: combinedStore,
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: factory,
        panelPresenter: presenter
    )
    await controller.startObserving()
    defer { controller.stopObserving() }
    let item = try #require(factory.created.first)
    item.performAction()
    #expect(await eventually { presenter.presentCount == 1 && presenter.isShown })

    let firstDate = Date(timeIntervalSince1970: 10_000)
    await combinedStore.applySystem(
        SystemMetricsSnapshot(
            capturedAt: firstDate,
            cpu: .init(totalUsage: MetricPercentage(24), perCoreUsage: []),
            memory: .init(usedBytes: nil, freeBytes: nil, swapUsedBytes: nil, pressure: nil),
            disks: [],
            network: .init(uploadBytesPerSecond: nil, downloadBytesPerSecond: nil, localIPAddresses: [], publicIPAddress: nil),
            battery: .init(level: nil, isCharging: nil, health: nil),
            availability: [.cpu: .fresh(capturedAt: firstDate)]
        ),
        at: firstDate
    )

    #expect(await eventually { item.title.contains("CPU 24%") })
    #expect(presenter.presentCount == 1)
    #expect(presenter.isShown)
    #expect(presenter.resizedSizes.isEmpty)
}

@MainActor
@Test func overviewUsesMeasured312PointContentBeforeFirstPresentation() async throws {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    let combinedStore = CombinedSnapshotStore(now: Date(timeIntervalSince1970: 10_000))
    let presenter = FakeMenuPanelPresenter()
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        combinedSnapshotStore: combinedStore,
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: FakeStatusItemFactory(),
        panelPresenter: presenter
    )
    await controller.refresh()
    let snapshot = await combinedStore.snapshot()
    let expectedModel = SystemDashboardModel(snapshot: snapshot, configuration: configuration.systemMonitor)
    let naturalHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: expectedModel))
    let expectedHeight = SystemDashboardPanelSizing.height(
        naturalContentHeight: naturalHeight,
        visibleScreenHeight: FakeStatusItemHandle.literalAnchor.visibleFrameInScreen.height
    )

    controller.openOverview()

    #expect(presenter.presentCount == 1)
    #expect(presenter.presentedContentSizes.first == NSSize(width: 312, height: expectedHeight))
}

@MainActor
@Test func visibleModuleChangeResizesWithoutRepresentingAndKeepsAnchor() async throws {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    let factory = FakeStatusItemFactory()
    let presenter = FakeMenuPanelPresenter()
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: factory,
        panelPresenter: presenter
    )
    await controller.startObserving()
    defer { controller.stopObserving() }
    let item = try #require(factory.created.first)
    item.performAction()
    #expect(await eventually { presenter.presentCount == 1 && presenter.isShown })

    var monitor = configuration.systemMonitor
    monitor.visibleModules.insert(.disk)
    configuration.setSystemMonitor(monitor)

    #expect(await eventually { presenter.resizedSizes.count == 1 })
    #expect(presenter.presentCount == 1)
    #expect(presenter.resizedSizes.first?.width == 312)
    #expect(presenter.resizedAnchors == presenter.presentedAnchors)
    let installedController = try #require(presenter.presentedContentViewControllers.first)
    let resizedHeight = try #require(presenter.resizedSizes.first?.height)
    #expect(await eventually {
        installedController.view.layoutSubtreeIfNeeded()
        return installedController.view.fittingSize.height == resizedHeight
    })
    #expect(presenter.presentedContentViewControllers.count == 1)
}

@MainActor
@Test func settingsStudioEditsResizeOnlyDashboardAndRefreshPreview() async throws {
    let name = "SettingsStudio.controller.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }
    let configuration = ModuleConfiguration(defaults: defaults)
    let combinedStore = CombinedSnapshotStore()
    let factory = FakeStatusItemFactory()
    let presenter = FakeMenuPanelPresenter()
    let controller = makeMenuBarController(configuration: configuration,
        snapshotStore: ProviderSnapshotStore(), combinedSnapshotStore: combinedStore,
        loginCoordinator: testLoginCoordinator(), statusItemFactory: factory, panelPresenter: presenter)
    await controller.startObserving()
    defer { controller.stopObserving() }
    let item = try #require(factory.created.first)
    item.performAction()
    #expect(await eventually { presenter.presentCount == 1 && presenter.isShown })
    var value = configuration.systemMonitor
    value.menuBarVisibleModules = [.cpu]
    configuration.setSystemMonitor(value)
    #expect(await eventually { controller.settingsPreviewResult.configuredModuleIDs == [.cpu] })
    #expect(presenter.resizedSizes.isEmpty)
    value.dashboardVisibleModules.insert(.disk)
    configuration.setSystemMonitor(value)
    #expect(await eventually { presenter.resizedSizes.count == 1 })
    #expect(presenter.presentCount == 1)
    #expect(presenter.resizedAnchors == presenter.presentedAnchors)
    #expect(presenter.presentedContentViewControllers.count == 1)
    let combined = await combinedStore.snapshot()
    #expect(controller.settingsPreviewResult == MenuBarDashboardRenderer.render(
        snapshot: combined, configuration: configuration.systemMonitor, availableWidth: 240))
}

@MainActor
@Test func visibleAIProviderChangeResizesWithoutRepresentingAndKeepsAnchor() async throws {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    let factory = FakeStatusItemFactory()
    let presenter = FakeMenuPanelPresenter()
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: factory,
        panelPresenter: presenter
    )
    await controller.startObserving()
    defer { controller.stopObserving() }
    let item = try #require(factory.created.first)
    item.performAction()
    #expect(await eventually { presenter.presentCount == 1 && presenter.isShown })

    var monitor = configuration.systemMonitor
    monitor.ai[.cursor]?.isVisible = false
    configuration.setSystemMonitor(monitor)

    #expect(await eventually { presenter.resizedSizes.count == 1 })
    #expect(presenter.presentCount == 1)
    #expect(presenter.resizedAnchors == presenter.presentedAnchors)
    let installedController = try #require(presenter.presentedContentViewControllers.first)
    let resizedHeight = try #require(presenter.resizedSizes.first?.height)
    #expect(await eventually {
        installedController.view.layoutSubtreeIfNeeded()
        return installedController.view.fittingSize.height == resizedHeight
    })
    #expect(presenter.presentedContentViewControllers.count == 1)
}

@MainActor
@Test func failedResizeKeepsTheInstalledDashboardLayoutUnchanged() async throws {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    let factory = FakeStatusItemFactory()
    let presenter = FakeMenuPanelPresenter()
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: factory,
        panelPresenter: presenter
    )
    await controller.startObserving()
    defer { controller.stopObserving() }
    let item = try #require(factory.created.first)
    item.performAction()
    #expect(await eventually { presenter.presentCount == 1 && presenter.isShown })
    let installedController = try #require(presenter.presentedContentViewControllers.first)
    installedController.view.layoutSubtreeIfNeeded()
    let initialHeight = installedController.view.fittingSize.height

    presenter.resizeResult = false
    var monitor = configuration.systemMonitor
    monitor.visibleModules.insert(.disk)
    configuration.setSystemMonitor(monitor)

    #expect(await eventually { !presenter.resizedSizes.isEmpty })
    #expect(presenter.presentCount == 1)
    #expect(presenter.presentedContentViewControllers.count == 1)
    #expect(presenter.presentedContentViewControllers.first === installedController)
    installedController.view.layoutSubtreeIfNeeded()
    #expect(installedController.view.fittingSize.height == initialHeight)
}

@MainActor
@Test func theDashboardHeightChangesBeforeThePanelResizesAndRollsBackWhenItFails() async throws {
    for succeeds in [true, false] {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        let factory = FakeStatusItemFactory()
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            panelPresenter: presenter
        )
        await controller.startObserving()
        defer { controller.stopObserving() }
        let item = try #require(factory.created.first)
        item.performAction()
        #expect(await eventually { presenter.presentCount == 1 && presenter.isShown })
        let initialHeight = try #require(controller.displayedDashboardHeight)

        var heightWhileResizing: CGFloat?
        presenter.resizeResult = succeeds
        presenter.onResize = { heightWhileResizing = controller.displayedDashboardHeight }
        var monitor = configuration.systemMonitor
        monitor.visibleModules.insert(.disk)
        configuration.setSystemMonitor(monitor)
        #expect(await eventually { !presenter.resizedSizes.isEmpty })

        let proposed = try #require(presenter.resizedSizes.first?.height)
        #expect(proposed != initialHeight)
        #expect(heightWhileResizing == proposed, "content and window must change together: the layout moves first")
        #expect(controller.displayedDashboardHeight == (succeeds ? proposed : initialHeight))
    }
}

@MainActor
@Test func stoppingObservationIgnoresAnAlreadyQueuedConfigurationUpdate() async {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    let factory = FakeStatusItemFactory()
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        loginCoordinator: testLoginCoordinator(),
        statusItemFactory: factory
    )
    await controller.startObserving()

    configuration.claude = ModuleSettings(isEnabled: true, metric: .quotaRemaining)
    controller.stopObserving()
    for _ in 0..<10 { await Task.yield() }

    #expect(controller.activeModuleIDs == [.overview])
    #expect(factory.created.count == 1)
}

@MainActor
@Test func ClaudeUsageAndCodexLoginActionsRemainSeparated() {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    var requestedProviders: [ProviderID] = []
    var openedURLs: [URL] = []
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        loginCoordinator: testLoginCoordinator(),
        onProviderLoginRequested: { requestedProviders.append($0) },
        openClaudeUsage: {
            _ = ClaudeUsageAction.open { url in
                openedURLs.append(url)
                return true
            }
            return true
        }
    )

    controller.performAuthenticationAction(for: .claude)
    controller.performAuthenticationAction(for: .codex)

    #expect(requestedProviders == [.codex])
    #expect(openedURLs == [URL(string: "https://claude.ai/settings/usage")!])
}

@MainActor
@Test func apiBillingActionKeepsPanelOpenWithoutLoginOrRefresh() {
    let presenter = FakeMenuPanelPresenter()
    var opened: [URL] = []
    var logins = 0
    let controller = makeMenuBarController(
        configuration: ModuleConfiguration(defaults: freshMenuBarDefaults()),
        snapshotStore: ProviderSnapshotStore(),
        loginCoordinator: testLoginCoordinator(),
        panelPresenter: presenter,
        onProviderLoginRequested: { _ in logins += 1 },
        openAPIBilling: { action in
            opened.append(action.destination)
            return true
        }
    )

    presenter.markShownForTesting()
    #expect(controller.performAPIBillingAction(.claude))
    #expect(presenter.isShown)
    #expect(logins == 0)
    #expect(opened == [URL(string: "https://platform.claude.com/settings/billing")!])
}

@MainActor
@Test func dashboardBillingFailureAndRecoveryResizeThePresentedPanel() throws {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    var monitor = configuration.systemMonitor
    monitor.ai[.claude]?.apiBillingLinkVisible = true
    // The row for another metric keeps the Claude API line on the row. The compact
    // row holds it inside Quota details, where a failure resizes only an open
    // disclosure (ClaudeRowLayoutTests).
    monitor.ai[.claude]?.metric = .usage
    configuration.setSystemMonitor(monitor)
    let presenter = FakeMenuPanelPresenter()
    var outcomes = [false, true]
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        loginCoordinator: testLoginCoordinator(),
        panelPresenter: presenter,
        openAPIBilling: { _ in outcomes.removeFirst() }
    )

    controller.openOverview()
    let initialHeight = try #require(presenter.presentedContentSizes.first?.height)
    var billingState = DashboardAPIBillingLinkState()
    billingState.performAPIBillingAction(
        .claude,
        using: { controller.performAPIBillingAction($0) },
        onStateChanged: { controller.displayedAPIBillingStateDidChange($0) }
    )
    let failureHeight = try #require(presenter.resizedSizes.last?.height)

    billingState.performAPIBillingAction(
        .claude,
        using: { controller.performAPIBillingAction($0) },
        onStateChanged: { controller.displayedAPIBillingStateDidChange($0) }
    )
    let recoveredHeight = try #require(presenter.resizedSizes.last?.height)

    #expect(failureHeight > initialHeight)
    #expect(recoveredHeight == initialHeight)
    #expect(outcomes.isEmpty)
}

@MainActor
@Test func cursorSpendingActionOpensFixedDashboardWithoutLoginOrSettings() {
    let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
    var requestedProviders: [ProviderID] = []
    var settingsRequests = 0
    var openedURLs: [URL] = []
    let controller = makeMenuBarController(
        configuration: configuration,
        snapshotStore: ProviderSnapshotStore(),
        loginCoordinator: testLoginCoordinator(),
        onProviderLoginRequested: { requestedProviders.append($0) },
        onSettingsRequested: { settingsRequests += 1 },
        openCursorSpending: {
            _ = CursorSpendingAction.open { url in
                openedURLs.append(url)
                return true
            }
        }
    )

    controller.performAuthenticationAction(for: .cursor)

    #expect(requestedProviders.isEmpty)
    #expect(settingsRequests == 0)
    #expect(openedURLs == [URL(string: "https://cursor.com/dashboard/spending")!])
}

@Suite("MenuBarControllerTests")
@MainActor
struct MenuBarControllerTests {
    @Test func clickedStatusItemAnchorIsPassedToThePanelPresenter() async throws {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        let factory = FakeStatusItemFactory()
        let presenter = FakeMenuPanelPresenter()
        let monitor = FakeGlobalMouseDownMonitor()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            globalMouseDownMonitor: monitor,
            panelPresenter: presenter
        )

        await controller.refresh()
        let overview = try #require(factory.created.first)
        overview.performAction()

        #expect(await eventually { presenter.presentedAnchors.count == 1 })
        let anchor = try #require(presenter.presentedAnchors.first)
        #expect(anchor.buttonFrameInScreen == FakeStatusItemHandle.literalAnchor.buttonFrameInScreen)
        #expect(anchor.visibleFrameInScreen == FakeStatusItemHandle.literalAnchor.visibleFrameInScreen)
    }

    @Test func globalMonitorStartsOnlyAfterThePanelIsPresented() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        let eventLog = FakeEventLog()
        let presenter = FakeMenuPanelPresenter(eventLog: eventLog)
        let monitor = FakeGlobalMouseDownMonitor(eventLog: eventLog)
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: FakeStatusItemFactory(),
            globalMouseDownMonitor: monitor,
            panelPresenter: presenter
        )

        controller.openOverview()

        #expect(eventLog.events == ["present", "monitor"])
        #expect(monitor.startCount == 1)
    }

    // MARK: - The dashboard was shown (spec 2026-11-30 "check on open" §3)

    @Test func aClickThatPresentsTheDashboardReportsOneOpenAndTheClosingClickNone() async throws {
        let factory = FakeStatusItemFactory()
        let presenter = FakeMenuPanelPresenter()
        var opens = 0
        var activations = 0
        let controller = makeMenuBarController(
            configuration: ModuleConfiguration(defaults: freshMenuBarDefaults()),
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            panelPresenter: presenter,
            onModuleActivated: { _ in activations += 1 },
            onOverviewShown: { opens += 1 }
        )

        await controller.refresh()
        let overview = try #require(factory.created.first)
        overview.performAction()
        #expect(await eventually { presenter.presentCount == 1 })
        #expect(opens == 1)

        // The closing click activates the module again and shows nothing.
        overview.performAction()
        for _ in 0..<10 { await Task.yield() }
        #expect(!presenter.isShown)
        #expect(presenter.presentCount == 1)
        #expect(activations == 2)
        #expect(opens == 1)

        // Opening it again is a second open.
        overview.performAction()
        #expect(await eventually { presenter.presentCount == 2 })
        #expect(opens == 2)
    }

    // MARK: - The click that closes the dashboard (2026-12-01)

    /// Measured on macOS 27.2.1, where MenuBarAgent draws the menu bar: the
    /// item's frame as the app sees it on a display arranged above the main
    /// one, and that display's visible frame under its 30-point menu bar.
    private static let hostedMenuBarAnchor = StatusItemPresentationAnchor(
        buttonFrameInScreen: NSRect(x: 1_083, y: 2_250.5, width: 160, height: 24),
        visibleFrameInScreen: NSRect(x: -503, y: 982, width: 2_304, height: 1_266)
    )
    /// The press WindowServer logged for a closing click that re-opened the
    /// panel: the pointer against the top edge of that display, which reports
    /// the screen's maxY itself.
    private static let pressAgainstTheTopEdge = NSPoint(x: 1_148.43359375, y: 2_278)

    @Test func aPressOnTheStatusItemAgainstTheTopEdgeOfTheScreenClosesTheDashboardOnce() async throws {
        let factory = FakeStatusItemFactory()
        factory.nextPresentationAnchor = Self.hostedMenuBarAnchor
        let monitor = FakeGlobalMouseDownMonitor()
        let presenter = FakeMenuPanelPresenter()
        var opens = 0
        let controller = makeMenuBarController(
            configuration: ModuleConfiguration(defaults: freshMenuBarDefaults()),
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            globalMouseDownMonitor: monitor,
            panelPresenter: presenter,
            onOverviewShown: { opens += 1 }
        )
        // A fixed clock: the press and the action below are one click, however
        // long a busy main actor keeps this test waiting between them.
        let clock = FakeUptime()
        controller.uptime = { clock.now }

        await controller.refresh()
        let overview = try #require(factory.created.first)
        overview.performAction()
        #expect(await eventually { presenter.presentCount == 1 })
        #expect(opens == 1)

        // One click on the item while the dashboard is shown. Where the menu bar
        // is drawn by another process, the press reaches the global monitor
        // first and the item's action follows.
        await monitor.sendMouseDown(location: Self.pressAgainstTheTopEdge)
        overview.performAction()
        for _ in 0..<10 { await Task.yield() }

        #expect(!presenter.isShown)
        #expect(presenter.presentCount == 1)
        #expect(opens == 1)
    }

    @Test func theClosingPressAnswersForOneActionAndOnlyForAMoment() async throws {
        let factory = FakeStatusItemFactory()
        let monitor = FakeGlobalMouseDownMonitor()
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: ModuleConfiguration(defaults: freshMenuBarDefaults()),
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            globalMouseDownMonitor: monitor,
            panelPresenter: presenter
        )
        let clock = FakeUptime()
        controller.uptime = { clock.now }

        await controller.refresh()
        let overview = try #require(factory.created.first)
        overview.performAction()
        #expect(await eventually { presenter.presentCount == 1 })

        // A press elsewhere closes the panel. An action after the window has
        // passed is a new click, or the keyboard, and opens it.
        await monitor.sendMouseDown(at: 0)
        #expect(!presenter.isShown)
        clock.now += MenuBarController.closingPressWindow + 0.001
        overview.performAction()
        #expect(await eventually { presenter.presentCount == 2 })

        // A double-click on the item: the first click closes, the second opens.
        await monitor.sendMouseDown(at: 1)
        overview.performAction()
        for _ in 0..<10 { await Task.yield() }
        #expect(!presenter.isShown)
        #expect(presenter.presentCount == 2)
        overview.performAction()
        #expect(await eventually { presenter.presentCount == 3 })
    }

    @Test func aPressElsewhereSeenByTheGlobalMonitorStillDismissesThePanel() async {
        let monitor = FakeGlobalMouseDownMonitor()
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: ModuleConfiguration(defaults: freshMenuBarDefaults()),
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: FakeStatusItemFactory(),
            globalMouseDownMonitor: monitor,
            panelPresenter: presenter
        )

        controller.openOverview()
        #expect(presenter.isShown)
        // Beside the 24-point item, in the menu bar item next to it.
        await monitor.sendMouseDown(location: NSPoint(x: 30, y: 12))

        #expect(!presenter.isShown)
        #expect(presenter.dismissCount == 1)
    }

    @Test func clickingTheTemporaryLinkItemClosesItsPanelAndRemovesTheItem() async throws {
        let factory = FakeStatusItemFactory()
        let presenter = FakeMenuPanelPresenter()
        var opens = 0
        let controller = makeMenuBarController(
            configuration: ModuleConfiguration(defaults: freshMenuBarDefaults()),
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            panelPresenter: presenter,
            onOverviewShown: { opens += 1 }
        )

        // No refresh yet, so the link makes a temporary item to hang the panel from.
        controller.openOverview()
        let temporary = try #require(factory.created.first)
        #expect(presenter.isShown)

        temporary.performAction()

        #expect(await eventually { !presenter.isShown })
        #expect(presenter.presentCount == 1)
        #expect(factory.removed.count == 1)
        #expect(factory.removed.first === temporary)
        #expect(opens == 1)
    }

    @Test func theOverviewLinkReportsAnOpenAndClosingThroughItReportsNone() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        configuration.overview = ModuleSettings(isEnabled: false, metric: .quotaRemaining)
        let presenter = FakeMenuPanelPresenter()
        var opens = 0
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: FakeStatusItemFactory(),
            panelPresenter: presenter,
            onOverviewShown: { opens += 1 }
        )

        let opened = OverviewDeepLink.open(URL(string: "needlbar://overview")!) {
            controller.openOverview()
        }

        #expect(opened)
        #expect(presenter.presentCount == 1)
        #expect(opens == 1)

        // The link while the dashboard is shown closes it.
        controller.openOverview()
        #expect(!presenter.isShown)
        #expect(presenter.presentCount == 1)
        #expect(opens == 1)
    }

    @Test func noOpenIsReportedWithoutAnAnchor() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        configuration.overview = ModuleSettings(isEnabled: false, metric: .quotaRemaining)
        let factory = FakeStatusItemFactory()
        factory.nextPresentationAnchor = nil
        let presenter = FakeMenuPanelPresenter()
        var opens = 0
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            panelPresenter: presenter,
            onOverviewShown: { opens += 1 }
        )

        controller.openOverview()

        #expect(presenter.presentCount == 0)
        #expect(opens == 0)
    }

    @Test func noOpenIsReportedWhenPresentationFails() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        configuration.overview = ModuleSettings(isEnabled: false, metric: .quotaRemaining)
        let presenter = FakeMenuPanelPresenter(presentResult: false)
        var opens = 0
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: FakeStatusItemFactory(),
            panelPresenter: presenter,
            onOverviewShown: { opens += 1 }
        )

        controller.openOverview()

        #expect(presenter.presentCount == 1)
        #expect(opens == 0)
    }

    @Test func missingAnchorRemovesTemporaryDeepLinkItemWithoutStartingAMonitor() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        configuration.overview = ModuleSettings(isEnabled: false, metric: .quotaRemaining)
        let factory = FakeStatusItemFactory()
        factory.nextPresentationAnchor = nil
        let monitor = FakeGlobalMouseDownMonitor()
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            globalMouseDownMonitor: monitor,
            panelPresenter: presenter
        )

        controller.openOverview()

        #expect(presenter.presentedAnchors.isEmpty)
        #expect(monitor.startCount == 0)
        #expect(factory.removed.count == 1)
    }

    @Test func failedPresentationRemovesTemporaryDeepLinkItemWithoutStartingAMonitor() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        configuration.overview = ModuleSettings(isEnabled: false, metric: .quotaRemaining)
        let factory = FakeStatusItemFactory()
        let monitor = FakeGlobalMouseDownMonitor()
        let presenter = FakeMenuPanelPresenter(presentResult: false)
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            globalMouseDownMonitor: monitor,
            panelPresenter: presenter
        )

        controller.openOverview()

        #expect(presenter.presentedAnchors.count == 1)
        #expect(monitor.startCount == 0)
        #expect(factory.removed.count == 1)
    }

    @Test func panelDismissalCancelsMonitoringAndRemovesTemporaryItemOnlyOnce() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        configuration.overview = ModuleSettings(isEnabled: false, metric: .quotaRemaining)
        let factory = FakeStatusItemFactory()
        let monitor = FakeGlobalMouseDownMonitor()
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            globalMouseDownMonitor: monitor,
            panelPresenter: presenter
        )

        controller.openOverview()
        presenter.dismiss()
        presenter.dismiss()

        #expect(monitor.cancelCount == 1)
        #expect(factory.removed.count == 1)
    }

    @Test func staleGlobalCallbackCannotDismissANewerPresentation() async {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        let monitor = FakeGlobalMouseDownMonitor()
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: FakeStatusItemFactory(),
            globalMouseDownMonitor: monitor,
            panelPresenter: presenter
        )

        controller.openOverview()
        let staleCallback = monitor.scheduleMouseDown(at: 0)
        controller.openOverview()
        controller.openOverview()
        await staleCallback.value

        #expect(monitor.startCount == 2)
        #expect(presenter.dismissCount == 1)
        #expect(presenter.isShown)
    }

    @Test func clickingTheShownModuleTogglesThePanelClosedWithoutAnotherPresentation() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: FakeStatusItemFactory(),
            panelPresenter: presenter
        )

        controller.openOverview()
        controller.openOverview()

        #expect(presenter.presentCount == 1)
        #expect(presenter.dismissCount == 1)
        #expect(!presenter.isShown)
    }

    @Test func singleDashboardItemUsesItsCurrentAnchorForTheDashboard() async throws {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        let factory = FakeStatusItemFactory()
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            panelPresenter: presenter
        )

        await controller.refresh()
        controller.openOverview()
        let item = try #require(factory.created.first)
        item.anchorForPresentation = StatusItemPresentationAnchor(
            buttonFrameInScreen: NSRect(x: 200, y: 500, width: 24, height: 24),
            visibleFrameInScreen: NSRect(x: 0, y: 0, width: 1_024, height: 768)
        )
        presenter.dismiss()
        item.performAction()

        #expect(await eventually { presenter.presentCount == 2 })
        #expect(presenter.dismissCount == 1)
        let anchor = try #require(presenter.presentedAnchors.last)
        #expect(anchor.buttonFrameInScreen == item.anchorForPresentation?.buttonFrameInScreen)
    }

    @Test func staleSnapshotFetchCannotReopenAPanelAfterItIsToggledClosed() async throws {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        let factory = FakeStatusItemFactory()
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            panelPresenter: presenter
        )

        await controller.refresh()
        let overview = try #require(factory.created.first)
        overview.performAction()
        controller.openOverview()
        controller.openOverview()
        for _ in 0..<10 { await Task.yield() }

        #expect(presenter.presentCount == 1)
        #expect(!presenter.isShown)
    }

    @Test func dismissingTheCurrentPanelInvalidatesAnInFlightDifferentModuleSnapshotFetch() async throws {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        configuration.claude = ModuleSettings(isEnabled: true, metric: .quotaRemaining)
        let store = ProviderSnapshotStore()
        await store.applyUsage(menuBarUsage(totalTokens: 1), for: .claude)
        let factory = FakeStatusItemFactory()
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: store,
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            panelPresenter: presenter
        )

        await controller.refresh()
        controller.openOverview()
        let item = try #require(factory.created.first)
        item.performAction()
        presenter.dismiss()
        for _ in 0..<10 { await Task.yield() }

        #expect(presenter.presentCount == 1)
        #expect(!presenter.isShown)
    }

    @Test func overviewDeepLinkPresentsCachedOverviewAndRemovesItsTemporaryItemOnDismissal() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        configuration.overview = ModuleSettings(isEnabled: false, metric: .quotaRemaining)
        let factory = FakeStatusItemFactory()
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            panelPresenter: presenter
        )

        let opened = OverviewDeepLink.open(URL(string: "needlbar://overview")!) {
            controller.openOverview()
        }
        presenter.dismiss()

        #expect(opened)
        #expect(presenter.presentCount == 1)
        #expect(factory.removed.count == 1)
        #expect(factory.removed.first === factory.created.first)
    }

    @Test func invalidOverviewDeepLinksDoNotPresentOrCreateStatusItems() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        configuration.overview = ModuleSettings(isEnabled: false, metric: .quotaRemaining)
        let factory = FakeStatusItemFactory()
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            panelPresenter: presenter
        )

        for value in [
            "needlbar://overview?refresh=1",
            "needlbar://overview/",
            "needlbar://user@overview",
            "needlbar://overview:1",
        ] {
            let opened = OverviewDeepLink.open(URL(string: value)!) {
                controller.openOverview()
            }
            #expect(!opened)
        }

        #expect(factory.created.isEmpty)
        #expect(presenter.presentCount == 0)
    }

    @Test func settingsDismissesThePanelBeforeInvokingTheCallback() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        let eventLog = FakeEventLog()
        let presenter = FakeMenuPanelPresenter(eventLog: eventLog)
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            panelPresenter: presenter,
            onSettingsRequested: { eventLog.events.append("settings") }
        )

        controller.openOverview()
        controller.performSettingsAction()

        #expect(eventLog.events.suffix(2) == ["dismiss", "settings"])
    }

    @Test func quitDismissesThePanelBeforeInvokingItsCallbackExactlyOnce() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        let eventLog = FakeEventLog()
        let presenter = FakeMenuPanelPresenter(eventLog: eventLog)
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            panelPresenter: presenter,
            onQuitRequested: { eventLog.events.append("quit") }
        )

        controller.openOverview()
        controller.performQuitAction()

        #expect(eventLog.events == ["present", "dismiss", "quit"])
    }

    @Test func analyticsDismissesThePanelBeforeInvokingItsCallbackExactlyOnce() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        let eventLog = FakeEventLog()
        let presenter = FakeMenuPanelPresenter(eventLog: eventLog)
        var analyticsRequests = 0
        var retries = 0
        var loginRequests = 0
        var cursorRequests = 0
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            panelPresenter: presenter,
            onRetryRequested: { retries += 1 },
            onProviderLoginRequested: { _ in loginRequests += 1 },
            onAnalyticsRequested: {
                analyticsRequests += 1
                eventLog.events.append("analytics")
            },
            openCursorSpending: { cursorRequests += 1 }
        )

        controller.openOverview()
        controller.performAnalyticsAction()

        #expect(eventLog.events == ["present", "dismiss", "analytics"])
        #expect(analyticsRequests == 1)
        #expect(retries == 0)
        #expect(loginRequests == 0)
        #expect(cursorRequests == 0)
    }

    @Test func claudeUsageActionKeepsThePopoverVisibleAndNeverCallsTheLoginCallback() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        let eventLog = FakeEventLog()
        let presenter = FakeMenuPanelPresenter(eventLog: eventLog)
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            panelPresenter: presenter,
            onProviderLoginRequested: { provider in eventLog.events.append("login-\(provider.rawValue)") },
            openCursorSpending: { eventLog.events.append("cursor") },
            openClaudeUsage: {
                eventLog.events.append("claude-usage")
                return false
            }
        )

        for (provider, action) in [
            (ProviderID.claude, ProviderAuthenticationAction.openClaudeUsage(title: "View Claude usage")),
            (.codex, .browserLogin(title: "Sign in with ChatGPT")),
            (.cursor, .openCursorSpending(title: "Open Grok Spending")),
        ] {
            presenter.markShownForTesting()
            controller.performPresentedAuthenticationAction(action, for: provider)
        }

        #expect(eventLog.events == [
            "claude-usage",
            "dismiss", "login-codex",
            "dismiss", "cursor",
        ])
    }

    @Test func retryLeavesThePanelShown() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        var retries = 0
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            panelPresenter: presenter,
            onRetryRequested: { retries += 1 }
        )

        controller.openOverview()
        controller.performRetryAction()

        #expect(retries == 1)
        #expect(presenter.isShown)
        #expect(presenter.dismissCount == 0)
    }

    @Test func theDashboardCheckNowButtonRunsTheManualRefreshOnceAndLeavesThePanelShown() throws {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        var refreshes = 0
        var logins = 0
        var settingsShown = 0
        var usageOpens = 0
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            panelPresenter: presenter,
            onRetryRequested: { refreshes += 1 },
            onProviderLoginRequested: { _ in logins += 1 },
            onSettingsRequested: { settingsShown += 1 },
            openClaudeUsage: {
                usageOpens += 1
                return true
            }
        )

        controller.openOverview()
        let shown = try #require(presenter.presentedContentViewControllers.last)
        #expect(refreshes == 0, "opening the dashboard must not refresh")

        try AccessibilityHostedView(view: shown.view, width: 360) { hosted in
            #expect(hosted.buttons.filter { $0 == "Check now" }.count == 1, "\(hosted.buttons)")
            try hosted.press("Check now")
        }

        #expect(refreshes == 1)
        #expect(presenter.isShown)
        #expect(presenter.dismissCount == 0)
        #expect(logins == 0)
        #expect(settingsShown == 0)
        #expect(usageOpens == 0)
    }

    @Test func claudeCheckNowActionLeavesThePanelShown() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        var refreshes = 0
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            panelPresenter: presenter,
            onRetryRequested: { refreshes += 1 }
        )

        controller.openOverview()
        controller.performClaudeCheckNowAction()

        #expect(refreshes == 1)
        #expect(presenter.isShown)
        #expect(presenter.dismissCount == 0)
    }

    @Test func theDashboardTurnOnButtonSetsThePreferenceRunsNothingAndLeavesThePanelShown() throws {
        let defaults = freshMenuBarDefaults()
        let preferences = ClaudeAutomaticChecksPreferences(defaults: defaults)
        var checks = 0
        var refreshes = 0
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            defaults: defaults,
            actions: SettingsActions(claudeCheckNow: { checks += 1 }, claudeAutomaticChecks: preferences),
            panelPresenter: presenter,
            onRetryRequested: { refreshes += 1 }
        )

        controller.openOverview()
        let shown = try #require(presenter.presentedContentViewControllers.last)
        try AccessibilityHostedView(view: shown.view, width: 360) { hosted in
            #expect(hosted.buttons.filter { $0 == "Turn on" }.count == 1, "\(hosted.buttons)")
            try hosted.press("Turn on")
        }

        #expect(preferences.isEnabled)
        #expect(checks == 0)
        #expect(refreshes == 0, "turning on is not a manual refresh")
        #expect(presenter.isShown)
        #expect(presenter.dismissCount == 0)
    }

    @Test func theDashboardPromptFollowsThePreferenceWhileObserving() async {
        let defaults = freshMenuBarDefaults()
        let preferences = ClaudeAutomaticChecksPreferences(defaults: defaults)
        let controller = makeMenuBarController(
            defaults: defaults,
            actions: SettingsActions(claudeAutomaticChecks: preferences)
        )
        await controller.startObserving()
        #expect(controller.dashboardShowsClaudeAutomaticChecksPrompt, "off by default")

        preferences.setEnabled(true)
        #expect(await eventually { !controller.dashboardShowsClaudeAutomaticChecksPrompt })
        preferences.setEnabled(false)
        #expect(await eventually { controller.dashboardShowsClaudeAutomaticChecksPrompt })
        controller.stopObserving()
    }

    @Test func theDashboardCheckNowFollowsTheInFlightStateWhileObserving() async {
        let actions = SettingsActions()
        let controller = makeMenuBarController(defaults: freshMenuBarDefaults(), actions: actions)
        await controller.startObserving()
        #expect(!controller.dashboardShowsClaudeCheckInFlight)

        let id = UUID()
        actions.recordClaudeCheckEvent(ClaudeCheckInFlightTests.event(id, .started))
        #expect(await eventually { controller.dashboardShowsClaudeCheckInFlight })
        actions.recordClaudeCheckEvent(ClaudeCheckInFlightTests.event(id, .completed))
        #expect(await eventually { !controller.dashboardShowsClaudeCheckInFlight })
        controller.stopObserving()
    }

    @Test func openingTheOverviewWithoutObservingReadsTheCurrentInFlightFlag() {
        let actions = SettingsActions()
        actions.recordClaudeCheckEvent(ClaudeCheckInFlightTests.event(UUID(), .started))
        let controller = makeMenuBarController(defaults: freshMenuBarDefaults(), actions: actions)
        controller.openOverview()
        #expect(controller.dashboardShowsClaudeCheckInFlight, "the first model is built from the actions' flag")
    }

    @Test func theDashboardSignInRowFollowsTheLoginStatesWhileObserving() async {
        let defaults = freshMenuBarDefaults()
        let store = ProviderSnapshotStore()
        await store.markQuotaFailure(for: .codex, status: .requiresAuthentication)
        // A resolver that finds no CLI fails the sign-in at once, so nothing is launched.
        let coordinator = ProviderLoginCoordinator(resolver: NoCLIResolver(), refreshQuota: { _ in false })
        let actions = SettingsActions(
            loginCoordinator: coordinator,
            snapshotExportController: SnapshotExportController(
                captureSource: ProviderSnapshotStore(), savePanelPresenter: NoSavePanelPresenter(),
                coreExportAction: DefaultCoreExportAction(), captureClock: Date.init))
        let preferences = QuotaNotificationPreferences(defaults: defaults)
        let controller = MenuBarController(
            configuration: ModuleConfiguration(defaults: defaults),
            snapshotStore: store,
            actions: actions,
            notificationPreferences: preferences,
            notificationService: QuotaNotificationService(store: store, preferences: preferences),
            statusItemFactory: FakeStatusItemFactory(),
            globalMouseDownMonitor: FakeGlobalMouseDownMonitor(),
            panelPresenter: FakeMenuPanelPresenter())
        await controller.startObserving()
        defer { controller.stopObserving() }
        func codexRow() -> SystemDashboardPresentation.AIProvider? {
            controller.dashboardProviderRows.first { $0.provider == .codex }
        }
        func codexFailure() -> String? { codexRow()?.loginFailureText }
        #expect(codexRow() != nil, "the dashboard model exists once observing starts")
        #expect(codexFailure() == nil)
        actions.connect(.codex)
        #expect(await eventually { codexFailure() == "CLI not found." })
    }

    @Test func withoutAPreferenceTheDashboardShowsNoPrompt() async throws {
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            defaults: freshMenuBarDefaults(), actions: SettingsActions(), panelPresenter: presenter)
        controller.openOverview()
        #expect(!controller.dashboardShowsClaudeAutomaticChecksPrompt)
        let shown = try #require(presenter.presentedContentViewControllers.last)
        try AccessibilityHostedView(view: shown.view, width: 360) { hosted in
            #expect(!hosted.buttons.contains("Turn on"), "\(hosted.buttons)")
        }
    }

    @Test func stopObservingDismissesShownPanelAndCancelsMonitoringOnlyOnce() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        let monitor = FakeGlobalMouseDownMonitor()
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            globalMouseDownMonitor: monitor,
            panelPresenter: presenter
        )

        controller.openOverview()
        controller.stopObserving()
        controller.stopObserving()

        #expect(presenter.dismissCount == 1)
        #expect(monitor.cancelCount == 1)
    }

    // MARK: - The item is shown pressed while its panel is open (spec 2026-12-15 P1c)

    @Test func openingThePanelHighlightsTheItemAndEveryCloseReleasesIt() async throws {
        // The panel closes by its own dismissal (Esc, Settings, Quit and the like).
        do {
            let factory = FakeStatusItemFactory()
            let presenter = FakeMenuPanelPresenter()
            let controller = makeMenuBarController(
                configuration: ModuleConfiguration(defaults: freshMenuBarDefaults()),
                snapshotStore: ProviderSnapshotStore(), loginCoordinator: testLoginCoordinator(),
                statusItemFactory: factory, panelPresenter: presenter)
            controller.openOverview()
            let item = try #require(factory.created.first)
            #expect(item.panelOpenCalls == [true])
            presenter.dismiss()
            #expect(item.panelOpenCalls == [true, false])
        }
        // The panel is closed by a click on the item itself.
        do {
            let factory = FakeStatusItemFactory()
            let presenter = FakeMenuPanelPresenter()
            let controller = makeMenuBarController(
                configuration: ModuleConfiguration(defaults: freshMenuBarDefaults()),
                snapshotStore: ProviderSnapshotStore(), loginCoordinator: testLoginCoordinator(),
                statusItemFactory: factory, panelPresenter: presenter)
            await controller.refresh()
            let item = try #require(factory.created.first)
            item.performAction()
            #expect(await eventually { item.panelOpenCalls == [true] })
            item.performAction()
            #expect(await eventually { item.panelOpenCalls == [true, false] })
        }
        // The controller stops observing while the panel is open.
        do {
            let factory = FakeStatusItemFactory()
            let controller = makeMenuBarController(
                configuration: ModuleConfiguration(defaults: freshMenuBarDefaults()),
                snapshotStore: ProviderSnapshotStore(), loginCoordinator: testLoginCoordinator(),
                statusItemFactory: factory, panelPresenter: FakeMenuPanelPresenter())
            controller.openOverview()
            let item = try #require(factory.created.first)
            controller.stopObserving()
            #expect(item.panelOpenCalls == [true, false])
        }
        // A press elsewhere, seen by the global monitor.
        do {
            let factory = FakeStatusItemFactory()
            let monitor = FakeGlobalMouseDownMonitor()
            let controller = makeMenuBarController(
                configuration: ModuleConfiguration(defaults: freshMenuBarDefaults()),
                snapshotStore: ProviderSnapshotStore(), loginCoordinator: testLoginCoordinator(),
                statusItemFactory: factory, globalMouseDownMonitor: monitor, panelPresenter: FakeMenuPanelPresenter())
            controller.openOverview()
            let item = try #require(factory.created.first)
            await monitor.sendMouseDown()
            #expect(item.panelOpenCalls == [true, false])
        }
    }

    @Test func aFailedPresentationNeverHighlightsTheItem() async throws {
        let factory = FakeStatusItemFactory()
        let presenter = FakeMenuPanelPresenter(presentResult: false)
        let controller = makeMenuBarController(
            configuration: ModuleConfiguration(defaults: freshMenuBarDefaults()),
            snapshotStore: ProviderSnapshotStore(), loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory, panelPresenter: presenter)
        await controller.refresh()
        let item = try #require(factory.created.first)
        item.performAction()
        #expect(await eventually { presenter.presentCount == 1 })
        for _ in 0..<10 { await Task.yield() }
        #expect(item.panelOpenCalls.isEmpty)
    }

    @Test func theClickThatClosedThePanelDoesNotTouchTheHighlightAgain() async throws {
        let factory = FakeStatusItemFactory()
        let monitor = FakeGlobalMouseDownMonitor()
        let presenter = FakeMenuPanelPresenter()
        let controller = makeMenuBarController(
            configuration: ModuleConfiguration(defaults: freshMenuBarDefaults()),
            snapshotStore: ProviderSnapshotStore(), loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory, globalMouseDownMonitor: monitor, panelPresenter: presenter)
        let clock = FakeUptime()
        controller.uptime = { clock.now }
        await controller.refresh()
        let item = try #require(factory.created.first)
        item.performAction()
        #expect(await eventually { presenter.presentCount == 1 })

        // The press closes the panel; the item's action of the same click arrives inside the window.
        await monitor.sendMouseDown(location: Self.pressAgainstTheTopEdge)
        item.performAction()
        for _ in 0..<10 { await Task.yield() }
        #expect(presenter.presentCount == 1)
        #expect(item.panelOpenCalls == [true, false])
    }

    @Test func theTemporaryLinkItemIsReleasedBeforeItIsRemoved() throws {
        let factory = FakeStatusItemFactory()
        let presenter = FakeMenuPanelPresenter()
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        configuration.overview = ModuleSettings(isEnabled: false, metric: .quotaRemaining)
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(), loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory, panelPresenter: presenter)
        controller.openOverview()
        let temporary = try #require(factory.created.first)
        #expect(temporary.panelOpenCalls == [true])
        #expect(factory.removed.isEmpty)
        presenter.dismiss()
        #expect(temporary.panelOpenCalls == [true, false])
        #expect(factory.removed.count == 1)
        #expect(factory.panelOpenCallsAtRemoval == [[true, false]])
    }
}

private func freshMenuBarDefaults() -> UserDefaults {
    let suiteName = "MenuBarControllerTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
}

private struct NoCLIResolver: ProviderLoginCommandResolving {
    func command(for provider: ProviderID) throws -> ProviderLoginCommand {
        throw ProviderLoginCommandResolutionError.cliNotInstalled
    }
}

@MainActor
private final class NoSavePanelPresenter: SavePanelPresenter {
    func selectDestination(defaultFilename _: String) -> URL? { nil }
}

@MainActor
private func testLoginCoordinator() -> ProviderLoginCoordinator {
    ProviderLoginCoordinator(refreshQuota: { _ in false })
}

/// A controller built from explicit actions, for the automatic checks prompt.
@MainActor
private func makeMenuBarController(
    defaults: UserDefaults,
    actions: SettingsActions,
    panelPresenter: any MenuPanelPresenting = FakeMenuPanelPresenter(),
    onRetryRequested: @escaping @MainActor () -> Void = {}
) -> MenuBarController {
    let snapshotStore = ProviderSnapshotStore()
    let notificationPreferences = QuotaNotificationPreferences(defaults: defaults)
    return MenuBarController(
        configuration: ModuleConfiguration(defaults: defaults),
        snapshotStore: snapshotStore,
        actions: actions,
        notificationPreferences: notificationPreferences,
        notificationService: QuotaNotificationService(store: snapshotStore, preferences: notificationPreferences),
        statusItemFactory: FakeStatusItemFactory(),
        globalMouseDownMonitor: FakeGlobalMouseDownMonitor(),
        panelPresenter: panelPresenter,
        onRetryRequested: onRetryRequested
    )
}

@MainActor
private func makeMenuBarController(
    configuration: ModuleConfiguration,
    snapshotStore: ProviderSnapshotStore,
    combinedSnapshotStore: CombinedSnapshotStore? = nil,
    loginCoordinator: ProviderLoginCoordinator,
    statusItemFactory: any StatusItemFactory = AppKitStatusItemFactory(),
    globalMouseDownMonitor: any GlobalMouseDownMonitoring = FakeGlobalMouseDownMonitor(),
    panelPresenter: any MenuPanelPresenting = FakeMenuPanelPresenter(),
    onModuleActivated: @escaping @MainActor (MenuModuleID) -> Void = { _ in },
    onOverviewShown: @escaping @MainActor () -> Void = {},
    onRetryRequested: @escaping @MainActor () -> Void = {},
    onProviderLoginRequested: @escaping @MainActor (ProviderID) -> Void = { _ in },
    onSettingsRequested: @escaping @MainActor () -> Void = {},
    onAnalyticsRequested: @escaping @MainActor () -> Void = {},
    onQuitRequested: @escaping @MainActor () -> Void = {},
    openCursorSpending: @escaping @MainActor () -> Void = {},
    openClaudeUsage: @escaping @MainActor () -> Bool = { false },
    openAPIBilling: @escaping @MainActor (ProviderAPIBillingAction) -> Bool = { _ in false }
) -> MenuBarController {
    let notificationPreferences = QuotaNotificationPreferences(defaults: freshMenuBarDefaults())
    let notificationService = QuotaNotificationService(
        store: snapshotStore,
        preferences: notificationPreferences
    )
    return MenuBarController(
        configuration: configuration,
        snapshotStore: snapshotStore,
        combinedSnapshotStore: combinedSnapshotStore ?? CombinedSnapshotStore(),
        loginCoordinator: loginCoordinator,
        snapshotExportController: SnapshotExportController(
            captureSource: ProviderSnapshotStore(),
            savePanelPresenter: CancellingSavePanelPresenter(),
            coreExportAction: FailingCoreExportAction(),
            captureClock: Date.init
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

@MainActor
private final class CancellingSavePanelPresenter: SavePanelPresenter {
    func selectDestination(defaultFilename _: String) -> URL? {
        nil
    }
}

private struct FailingCoreExportAction: CoreExportAction {
    func export(_ capture: ExportCapture, to destination: URL) async throws -> AtomicWriteResult {
        throw SnapshotFileWriteError.writeFailed
    }
}

private func menuBarUsage(totalTokens: UInt64) -> UsageSnapshot {
    let today = UsagePeriod(
        inputTokens: totalTokens,
        outputTokens: 0,
        cacheReadTokens: 0,
        cacheWriteTokens: 0,
        totalTokens: totalTokens,
        estimatedCostUSD: 0
    )
    return UsageSnapshot(
        inputTokens: totalTokens,
        outputTokens: 0,
        cacheReadTokens: 0,
        cacheWriteTokens: 0,
        totalTokens: totalTokens,
        estimatedCostUSD: 0,
        today: today,
        last7Days: today,
        last30Days: today
    )
}

@MainActor
private func eventually(_ condition: @MainActor () -> Bool) async -> Bool {
    for _ in 0..<100 {
        if condition() { return true }
        await Task.yield()
    }
    return false
}

@MainActor
private final class FakeStatusItemFactory: StatusItemFactory {
    var created: [FakeStatusItemHandle] = []
    var removed: [FakeStatusItemHandle] = []
    /// What each removed item had been told about its panel by the time it was removed.
    var panelOpenCallsAtRemoval: [[Bool]] = []
    var nextPresentationAnchor: StatusItemPresentationAnchor? = FakeStatusItemHandle.literalAnchor

    func makeStatusItem() -> any StatusItemHandle {
        let handle = FakeStatusItemHandle(presentationAnchor: nextPresentationAnchor)
        created.append(handle)
        return handle
    }

    func removeStatusItem(_ statusItem: any StatusItemHandle) {
        let handle = statusItem as! FakeStatusItemHandle
        removed.append(handle)
        panelOpenCallsAtRemoval.append(handle.panelOpenCalls)
    }
}

@MainActor
private final class FakeStatusItemHandle: StatusItemHandle {
    static let literalAnchor = StatusItemPresentationAnchor(
        buttonFrameInScreen: NSRect(x: 0, y: 0, width: 24, height: 24),
        visibleFrameInScreen: NSRect(x: 0, y: 0, width: 1_024, height: 768)
    )
    var anchorForPresentation: StatusItemPresentationAnchor?
    var title = ""
    var tooltip = ""
    var accessibilityLabel = ""
    var usesIconFallback = false
    private(set) var dashboardResults: [MenuBarDashboardRenderResult] = []
    private(set) var panelOpenCalls: [Bool] = []
    var action: (@MainActor () -> Void)? {
        didSet { actionAssignmentCount += 1 }
    }
    private(set) var actionAssignmentCount = 0

    init(presentationAnchor: StatusItemPresentationAnchor?) {
        anchorForPresentation = presentationAnchor
    }

    func performAction() {
        action?()
    }

    func presentationAnchor() -> StatusItemPresentationAnchor? {
        anchorForPresentation
    }

    func setPanelOpen(_ open: Bool) {
        panelOpenCalls.append(open)
    }

    func presentDashboard(_ result: MenuBarDashboardRenderResult) {
        title = result.title
        tooltip = result.hoverHelp ?? ""
        accessibilityLabel = result.usesIconFallback ? "Needlbar" : result.tooltip
        usesIconFallback = result.usesIconFallback
        dashboardResults.append(result)
    }
}

@MainActor
private final class FakeUptime {
    var now: TimeInterval = 1_000
}

@MainActor
private final class FakeEventLog {
    var events: [String] = []
}

@MainActor
private final class FakeMenuPanelPresenter: MenuPanelPresenting {
    private let presentResult: Bool
    private let eventLog: FakeEventLog?
    private(set) var presentCount = 0
    private(set) var dismissCount = 0
    private(set) var presentedAnchors: [StatusItemPresentationAnchor] = []
    private(set) var presentedContentSizes: [NSSize] = []
    private(set) var presentedContentViewControllers: [NSViewController] = []
    private(set) var resizedSizes: [NSSize] = []
    private(set) var resizedAnchors: [StatusItemPresentationAnchor] = []
    private(set) var isShown = false
    var resizeResult = true
    /// Called as a resize begins, before it reports its result.
    var onResize: (@MainActor () -> Void)?
    var onDismiss: (@MainActor () -> Void)?

    init(presentResult: Bool = true, eventLog: FakeEventLog? = nil) {
        self.presentResult = presentResult
        self.eventLog = eventLog
    }

    func present(
        _ contentViewController: NSViewController,
        anchoredAt anchor: StatusItemPresentationAnchor
    ) -> Bool {
        presentCount += 1
        presentedAnchors.append(anchor)
        contentViewController.view.layoutSubtreeIfNeeded()
        presentedContentSizes.append(contentViewController.view.fittingSize)
        presentedContentViewControllers.append(contentViewController)
        eventLog?.events.append("present")
        guard presentResult else { return false }
        isShown = true
        return true
    }

    func dismiss() {
        guard isShown else { return }
        dismissCount += 1
        isShown = false
        eventLog?.events.append("dismiss")
        onDismiss?()
    }

    func resize(to contentSize: NSSize, anchoredAt anchor: StatusItemPresentationAnchor) -> Bool {
        guard isShown else { return false }
        resizedSizes.append(contentSize)
        resizedAnchors.append(anchor)
        onResize?()
        return resizeResult
    }

    func markShownForTesting() {
        isShown = true
    }
}

@MainActor
private final class FakeGlobalMouseDownMonitor: GlobalMouseDownMonitoring {
    private let eventLog: FakeEventLog?
    private(set) var startCount = 0
    private(set) var cancelCount = 0
    private(set) var callbackInvocationCount = 0
    private var callbacks: [(@MainActor (NSPoint) -> Void)?] = []

    init(eventLog: FakeEventLog? = nil) {
        self.eventLog = eventLog
    }

    func start(_ callback: @escaping @MainActor (NSPoint) -> Void) -> any GlobalMouseDownMonitoringToken {
        startCount += 1
        eventLog?.events.append("monitor")
        callbacks.append { [weak self] location in
            self?.callbackInvocationCount += 1
            callback(location)
        }
        return Token { [weak self] in
            self?.cancelCount += 1
        }
    }

    /// The default location is away from `FakeStatusItemHandle.literalAnchor`.
    func sendMouseDown(at index: Int = 0, location: NSPoint = NSPoint(x: 600, y: 300)) async {
        await scheduleMouseDown(at: index, location: location).value
    }

    func scheduleMouseDown(at index: Int, location: NSPoint = NSPoint(x: 600, y: 300)) -> Task<Void, Never> {
        Task { @MainActor [callbacks] in
            callbacks[index]?(location)
        }
    }

    private final class Token: GlobalMouseDownMonitoringToken {
        private let onCancel: () -> Void
        private var isCancelled = false

        init(onCancel: @escaping () -> Void) {
            self.onCancel = onCancel
        }

        func cancel() {
            guard !isCancelled else { return }
            isCancelled = true
            onCancel()
        }
    }
}
