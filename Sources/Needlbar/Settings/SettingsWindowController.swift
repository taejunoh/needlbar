import AppKit
import Combine
import NeedlbarCore
import SwiftUI

@MainActor
public final class SettingsWindowController: NSWindowController {
    /// The name the window's frame is saved under, so it reopens where it was left.
    public static let frameAutosaveName = "NeedlbarSettingsWindow"

    private let preview: SettingsPreviewModel
    private let claudeQuotaPresentation: SettingsClaudeQuotaPresentation
    private let cpuInformationPresentation: SettingsCPUInformationPresentation
    private let ramInformationPresentation: SettingsRAMInformationPresentation
    private let diskInformationPresentation: SettingsDiskInformationPresentation
    private let networkInformationPresentation: SettingsNetworkInformationPresentation
    private var screenObservation: SettingsScreenObservation?
    private let navigation: SettingsNavigation
    private var titleSubscription: AnyCancellable?
    private let hasSavedFrame: Bool
    /// The page the window shows; it keeps its value while the app runs.
    var selectedPage: SettingsStudioPage {
        get { navigation.page }
        set { navigation.page = newValue }
    }

    var previewResult: MenuBarDashboardRenderResult { preview.result }
    var claudeQuotaState: ProviderPopoverPresentation { claudeQuotaPresentation.value }
    var cpuInformationState: SettingsCPUInformationValue { cpuInformationPresentation.value }
    var ramInformationState: SettingsRAMInformationValue { ramInformationPresentation.value }
    var diskInformationState: SettingsDiskInformationValue { diskInformationPresentation.value }
    var networkInformationState: SettingsNetworkInformationValue { networkInformationPresentation.value }

    public init(
        configuration: ModuleConfiguration,
        actions: SettingsActions,
        notificationPreferences: QuotaNotificationPreferences,
        notificationService: QuotaNotificationService,
        openCursorSpending: @escaping () -> Void = { _ = CursorSpendingAction.open() },
        openClaudeUsage: @escaping () -> Bool = { ClaudeUsageAction.open() },
        claudeStatusLineManager: ClaudeStatusLineConnectionManager = ClaudeStatusLineConnectionManager(),
        onClaudeStatusLineDisconnected: @escaping @MainActor () -> Void = {},
        frameAutosaveName: String? = SettingsWindowController.frameAutosaveName
    ) {
        let navigation = SettingsNavigation()
        self.navigation = navigation
        let preview = SettingsPreviewModel()
        let claudeQuotaPresentation = SettingsClaudeQuotaPresentation()
        let cpuInformationPresentation = SettingsCPUInformationPresentation()
        let ramInformationPresentation = SettingsRAMInformationPresentation()
        let diskInformationPresentation = SettingsDiskInformationPresentation()
        let networkInformationPresentation = SettingsNetworkInformationPresentation()
        self.preview = preview
        self.claudeQuotaPresentation = claudeQuotaPresentation
        self.cpuInformationPresentation = cpuInformationPresentation
        self.ramInformationPresentation = ramInformationPresentation
        self.diskInformationPresentation = diskInformationPresentation
        self.networkInformationPresentation = networkInformationPresentation
        // A transparent title bar over a full-size content view lets the sidebar's material
        // run to the top of the window. Close only: no minimize, no zoom.
        let window = NSWindow(
            contentRect: NSRect(
                x: 0, y: 0,
                width: SettingsWindowMetrics.contentWidth, height: SettingsWindowMetrics.defaultHeight),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.contentMinSize = NSSize(
            width: SettingsWindowMetrics.contentWidth, height: SettingsWindowMetrics.minimumHeight)
        window.contentMaxSize = NSSize(width: SettingsWindowMetrics.contentWidth, height: .greatestFiniteMagnitude)
        window.standardWindowButton(.zoomButton)?.isEnabled = false
        window.title = navigation.page.title
        let hostingView = NSHostingView(rootView: SettingsView(
            configuration: configuration,
            actions: actions,
            notificationPreferences: notificationPreferences,
            notificationService: notificationService,
            openCursorSpending: openCursorSpending,
            openClaudeUsage: openClaudeUsage,
            claudeStatusLineManager: claudeStatusLineManager,
            onClaudeStatusLineDisconnected: onClaudeStatusLineDisconnected,
            preview: preview,
            claudeQuotaPresentation: claudeQuotaPresentation,
            cpuInformationPresentation: cpuInformationPresentation,
            ramInformationPresentation: ramInformationPresentation,
            diskInformationPresentation: diskInformationPresentation,
            networkInformationPresentation: networkInformationPresentation,
            navigation: navigation
        ))
        // AppKit owns the screen-safe limits; intrinsic SwiftUI sizing must not
        // overwrite them when a page or its content changes. The container keeps the hosting
        // view from managing the window's size limits itself.
        hostingView.sizingOptions = []
        let container = NSView(frame: NSRect(origin: .zero, size: window.contentRect(forFrameRect: window.frame).size))
        hostingView.frame = container.bounds
        hostingView.autoresizingMask = [.width, .height]
        container.addSubview(hostingView)
        window.contentView = container
        window.isReleasedWhenClosed = false
        // The position and height come back from the last launch; the width is fixed.
        if let frameAutosaveName {
            hasSavedFrame = window.setFrameUsingName(frameAutosaveName)
            window.setFrameAutosaveName(frameAutosaveName)
        } else {
            hasSavedFrame = false
        }
        super.init(window: window)
        titleSubscription = navigation.$page.sink { [weak window] page in window?.title = page.title }
        screenObservation = SettingsScreenObservation(window: window) { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.window?.isVisible == true else { return }
                self.fitToCurrentScreen()
            }
        }
    }

    public convenience init(
        configuration: ModuleConfiguration,
        loginCoordinator: ProviderLoginCoordinator,
        snapshotExportController: SnapshotExportController,
        notificationPreferences: QuotaNotificationPreferences,
        notificationService: QuotaNotificationService,
        openCursorSpending: @escaping () -> Void = { _ = CursorSpendingAction.open() },
        openClaudeUsage: @escaping () -> Bool = { ClaudeUsageAction.open() },
        claudeStatusLineManager: ClaudeStatusLineConnectionManager = ClaudeStatusLineConnectionManager(),
        onClaudeStatusLineDisconnected: @escaping @MainActor () -> Void = {},
        frameAutosaveName: String? = SettingsWindowController.frameAutosaveName
    ) {
        self.init(
            configuration: configuration,
            actions: SettingsActions(
                loginCoordinator: loginCoordinator,
                snapshotExportController: snapshotExportController
            ),
            notificationPreferences: notificationPreferences,
            notificationService: notificationService,
            openCursorSpending: openCursorSpending,
            openClaudeUsage: openClaudeUsage,
            claudeStatusLineManager: claudeStatusLineManager,
            onClaudeStatusLineDisconnected: onClaudeStatusLineDisconnected,
            frameAutosaveName: frameAutosaveName
        )
    }

    @available(*, unavailable)
    required dynamic init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func showSettings() {
        fitToCurrentScreen()
        if !hasSavedFrame, window?.isVisible != true { window?.center() }
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func update(snapshot: CombinedUsageSnapshot, configuration: SystemMonitorConfiguration) {
        preview.update(snapshot: snapshot, configuration: configuration)
        claudeQuotaPresentation.update(snapshot: snapshot)
        cpuInformationPresentation.update(snapshot: snapshot)
        ramInformationPresentation.update(snapshot: snapshot)
        diskInformationPresentation.update(snapshot: snapshot)
        networkInformationPresentation.update(snapshot: snapshot)
    }

    static func fittedFrame(_ desired: NSRect, in screen: NSRect) -> NSRect {
        let width = min(max(1, desired.width), max(1, screen.width))
        let height = min(max(1, desired.height), max(1, screen.height))
        return NSRect(
            x: min(max(desired.minX, screen.minX), screen.maxX - width),
            y: min(max(desired.minY, screen.minY), screen.maxY - height),
            width: width,
            height: height
        )
    }

    /// The width is fixed; the height runs from the minimum to the screen's visible height.
    private func fitToCurrentScreen() {
        guard let window, let screen = window.screen ?? NSScreen.main else { return }
        let available = screen.visibleFrame.insetBy(dx: 8, dy: 8)
        let chrome = window.frame.height - window.contentLayoutRect.height
        let width = min(SettingsWindowMetrics.contentWidth, available.width)
        window.contentMinSize = NSSize(
            width: width, height: min(SettingsWindowMetrics.minimumHeight, max(1, available.height - chrome)))
        window.contentMaxSize = NSSize(width: width, height: max(1, available.height - chrome))
        window.setFrame(Self.fittedFrame(window.frame, in: available), display: false)
    }
}

private final class SettingsScreenObservation {
    private let tokens: [NSObjectProtocol]

    init(window: NSWindow, _ change: @escaping @Sendable () -> Void) {
        let center = NotificationCenter.default
        tokens = [
            center.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                               object: nil, queue: .main) { _ in change() },
            center.addObserver(forName: NSWindow.didChangeScreenNotification,
                               object: window, queue: .main) { _ in change() },
        ]
    }

    deinit {
        for token in tokens { NotificationCenter.default.removeObserver(token) }
    }
}
