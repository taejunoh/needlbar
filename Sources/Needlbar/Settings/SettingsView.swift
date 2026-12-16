import AppKit
import Combine
import Foundation
import NeedlbarCore
import SwiftUI

@MainActor
public final class SettingsClaudeQuotaPresentation: ObservableObject {
    @Published private(set) var value: ProviderPopoverPresentation
    /// The quota figure Settings shares with the menu bar and the dashboard row. It
    /// supplies the quota, source, last-known, awaiting and last-checked lines;
    /// `value` still supplies "Quota unavailable", the failure reason and Fable.
    @Published private(set) var figure: QuotaFigureTexts
    private var latestSnapshot: CombinedUsageSnapshot?

    init(snapshot: CombinedUsageSnapshot? = nil, now: Date = .now) {
        latestSnapshot = snapshot
        value = Self.presentation(for: snapshot, now: now)
        figure = Self.figure(for: snapshot, now: now)
    }

    func update(snapshot: CombinedUsageSnapshot, now: Date = .now) {
        latestSnapshot = snapshot
        value = Self.presentation(for: snapshot, now: now)
        figure = Self.figure(for: snapshot, now: now)
    }

    func reproject(at now: Date) {
        value = Self.presentation(for: latestSnapshot, now: now)
        figure = Self.figure(for: latestSnapshot, now: now)
    }

    private static func figure(for snapshot: CombinedUsageSnapshot?, now: Date) -> QuotaFigureTexts {
        let claude = snapshot?.providers.first { $0.provider == .claude }
        let figure = claude.map { ProviderQuotaFigureSelector.select(snapshot: $0, now: now) }
            ?? ProviderQuotaFigure(reading: nil, supersededByReset: [])
        return QuotaFigureTexts(provider: .claude, figure: figure)
    }

    private static func presentation(for snapshot: CombinedUsageSnapshot?, now: Date) -> ProviderPopoverPresentation {
        ProviderPopoverPresentation(snapshot: snapshot?.providers.first { $0.provider == .claude }
            ?? ProviderSnapshot(
                provider: .claude,
                usage: nil,
                quota: nil,
                usageStatus: .unavailable,
                quotaStatus: .unavailable,
                updatedAt: .distantPast
            ), now: now)
    }
}

struct SettingsClaudeUsageRowState {
    private(set) var showsFailure = false

    mutating func openUsage(_ opener: () -> Bool) {
        showsFailure = !opener()
    }
}

@MainActor
public struct SettingsView: View {
    let configuration: ModuleConfiguration
    let openCursorSpending: () -> Void
    let openClaudeUsage: () -> Bool
    let claudeStatusLineManager: ClaudeStatusLineConnectionManager
    let onClaudeStatusLineDisconnected: @MainActor () -> Void
    /// Where this copy runs from, and how the line reveals it. Not init parameters:
    /// `InstallLocation` is internal and the inits are public. Tests set them.
    var installLocation: InstallLocation = .current()
    var revealInstalledBundle: () -> Void = { NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL]) }
    @StateObject var systemMonitorModel: SystemMonitorSettingsModel
    @ObservedObject var actions: SettingsActions
    @ObservedObject var notificationPreferences: QuotaNotificationPreferences
    let notificationService: QuotaNotificationService
    /// The selected page. The window controller owns it, so the selection outlives this view
    /// and the window title follows it.
    @ObservedObject var navigation: SettingsNavigation
    @State var selectedTab: SettingsStudioTab = .menuBar
    @State var claudeUsageState = SettingsClaudeUsageRowState()
    @State var claudeStatusLineState: ConnectionState = .disconnected
    @State var claudeStatusLineError: String?
    // Keep the publisher alive across the dashboard's per-second model updates.
    @State var claudeStatusLineTimer = Timer.publish(every: 15, on: .main, in: .common).autoconnect()
    @ObservedObject var preview: SettingsPreviewModel
    @ObservedObject var claudeQuotaPresentation: SettingsClaudeQuotaPresentation
    @ObservedObject var cpuInformationPresentation: SettingsCPUInformationPresentation
    @ObservedObject var ramInformationPresentation: SettingsRAMInformationPresentation
    @ObservedObject var diskInformationPresentation: SettingsDiskInformationPresentation
    @ObservedObject var networkInformationPresentation: SettingsNetworkInformationPresentation

    init(
        configuration: ModuleConfiguration,
        actions: SettingsActions,
        notificationPreferences: QuotaNotificationPreferences,
        notificationService: QuotaNotificationService,
        openCursorSpending: @escaping () -> Void = {},
        openClaudeUsage: @escaping () -> Bool = { true },
        claudeStatusLineManager: ClaudeStatusLineConnectionManager = ClaudeStatusLineConnectionManager(),
        onClaudeStatusLineDisconnected: @escaping @MainActor () -> Void = {},
        preview: SettingsPreviewModel? = nil,
        claudeQuotaPresentation: SettingsClaudeQuotaPresentation? = nil,
        cpuInformationPresentation: SettingsCPUInformationPresentation? = nil,
        ramInformationPresentation: SettingsRAMInformationPresentation? = nil,
        diskInformationPresentation: SettingsDiskInformationPresentation? = nil,
        networkInformationPresentation: SettingsNetworkInformationPresentation? = nil,
        navigation: SettingsNavigation,
        claudeStatusLineError: String? = nil
    ) {
        _claudeStatusLineError = State(initialValue: claudeStatusLineError)
        self.configuration = configuration
        self.openCursorSpending = openCursorSpending
        self.openClaudeUsage = openClaudeUsage
        self.claudeStatusLineManager = claudeStatusLineManager
        self.onClaudeStatusLineDisconnected = onClaudeStatusLineDisconnected
        _navigation = ObservedObject(wrappedValue: navigation)
        _preview = ObservedObject(wrappedValue: preview ?? SettingsPreviewModel())
        _claudeQuotaPresentation = ObservedObject(wrappedValue: claudeQuotaPresentation ?? SettingsClaudeQuotaPresentation())
        _cpuInformationPresentation = ObservedObject(wrappedValue: cpuInformationPresentation ?? SettingsCPUInformationPresentation())
        _ramInformationPresentation = ObservedObject(wrappedValue: ramInformationPresentation ?? SettingsRAMInformationPresentation())
        _diskInformationPresentation = ObservedObject(wrappedValue: diskInformationPresentation ?? SettingsDiskInformationPresentation())
        _networkInformationPresentation = ObservedObject(wrappedValue: networkInformationPresentation ?? SettingsNetworkInformationPresentation())
        _systemMonitorModel = StateObject(wrappedValue: SystemMonitorSettingsModel(configuration: configuration))
        _actions = ObservedObject(wrappedValue: actions)
        _notificationPreferences = ObservedObject(wrappedValue: notificationPreferences)
        self.notificationService = notificationService
    }

    public init(
        configuration: ModuleConfiguration,
        actions: SettingsActions,
        notificationPreferences: QuotaNotificationPreferences,
        notificationService: QuotaNotificationService,
        openCursorSpending: @escaping () -> Void = { _ = CursorSpendingAction.open() },
        openClaudeUsage: @escaping () -> Bool = { ClaudeUsageAction.open() },
        claudeStatusLineManager: ClaudeStatusLineConnectionManager = ClaudeStatusLineConnectionManager(),
        onClaudeStatusLineDisconnected: @escaping @MainActor () -> Void = {},
        preview: SettingsPreviewModel? = nil,
        claudeQuotaPresentation: SettingsClaudeQuotaPresentation? = nil,
        cpuInformationPresentation: SettingsCPUInformationPresentation? = nil,
        ramInformationPresentation: SettingsRAMInformationPresentation? = nil,
        diskInformationPresentation: SettingsDiskInformationPresentation? = nil,
        networkInformationPresentation: SettingsNetworkInformationPresentation? = nil
    ) {
        self.init(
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
            navigation: SettingsNavigation()
        )
    }

    public init(
        configuration: ModuleConfiguration,
        loginCoordinator: ProviderLoginCoordinator,
        snapshotExportController: SnapshotExportController,
        notificationPreferences: QuotaNotificationPreferences,
        notificationService: QuotaNotificationService,
        openCursorSpending: @escaping () -> Void = { _ = CursorSpendingAction.open() },
        openClaudeUsage: @escaping () -> Bool = { ClaudeUsageAction.open() },
        claudeStatusLineManager: ClaudeStatusLineConnectionManager = ClaudeStatusLineConnectionManager(),
        onClaudeStatusLineDisconnected: @escaping @MainActor () -> Void = {},
        preview: SettingsPreviewModel? = nil,
        claudeQuotaPresentation: SettingsClaudeQuotaPresentation? = nil,
        cpuInformationPresentation: SettingsCPUInformationPresentation? = nil,
        ramInformationPresentation: SettingsRAMInformationPresentation? = nil,
        diskInformationPresentation: SettingsDiskInformationPresentation? = nil,
        networkInformationPresentation: SettingsNetworkInformationPresentation? = nil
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
            preview: preview,
            claudeQuotaPresentation: claudeQuotaPresentation,
            cpuInformationPresentation: cpuInformationPresentation,
            ramInformationPresentation: ramInformationPresentation,
            diskInformationPresentation: diskInformationPresentation,
            networkInformationPresentation: networkInformationPresentation
        )
    }

    public var body: some View {
        settingsWindowContent(
            page: Binding(get: { navigation.page }, set: { navigation.page = $0 }),
            tab: $selectedTab)
        .task { await QuotaPresentationTicker.run { claudeQuotaPresentation.reproject(at: $0) } }
        .onReceive(NotificationCenter.default.publisher(for: ModuleConfiguration.systemMonitorDidChangeNotification)
            .receive(on: RunLoop.main)) { note in
            guard let changed = note.object as? ModuleConfiguration, changed === configuration else { return }
            systemMonitorModel.refresh()
        }
    }

    /// A plain two-pane layout, not a split view, so no sidebar toggle or toolbar appears.
    /// The sidebar's material runs under the transparent title bar; the page sits beside it.
    @ViewBuilder
    func settingsWindowContent(
        page: Binding<SettingsStudioPage>,
        tab: Binding<SettingsStudioTab>
    ) -> some View {
        HStack(spacing: 0) {
            SettingsSidebarView(selection: page)
            Divider().ignoresSafeArea()
            // The page takes the rest of the width and height whatever it draws: a page with no
            // content does not pull the sidebar across the window.
            ZStack(alignment: .topLeading) {
                Color.clear
                settingsDetailContent(page: page.wrappedValue, tab: tab)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    func settingsDetailContent(page: SettingsStudioPage, tab: Binding<SettingsStudioTab>) -> some View {
        switch page {
        case .layout, .module: legacyPage(page: page, tab: tab)
        case let .provider(provider): providerPage(provider)
        case .notifications: notificationsPage
        case .data: dataPage
        }
    }

    /// Claude counts as enabled while it is visible on the menu bar or the dashboard.
    /// The control does not depend on the quota state, so it stays through failures.
    var claudeCheckNowAction: ClaudeCheckNowAction? {
        guard let preference = configuration.systemMonitor.ai[.claude],
              preference.menuBarVisible || preference.dashboardVisible
        else { return nil }
        return .checkNow(isInFlight: actions.claudeCheckInFlight)
    }

    /// Reads the stored configuration, like `claudeCheckNowAction`, so it is
    /// current whenever the page is drawn again after a visibility change.
    func claudeAutomaticChecksCaption(enabled: Bool) -> String {
        ClaudeAutomaticChecksCopy.settingsCaption(
            enabled: enabled, claudeShown: claudeIsShown(configuration.systemMonitor))
    }

    var claudeStatusLineStatusText: String {
        switch claudeStatusLineState {
        case .disconnected: "Disconnected"
        case .waitingForData: "Waiting for Claude Code data"
        case .connected(let receivedAt): "Reported by Claude Code · \(receivedAt.formatted(date: .abbreviated, time: .shortened))"
        case .configurationChanged: "Configuration changed"
        case .unsupportedConfiguration: "This Claude Code configuration is not supported"
        }
    }

    func setClaudeStatusLineEnabled(_ enabled: Bool) {
        do {
            if enabled {
                let inspection = try claudeStatusLineManager.inspect()
                claudeStatusLineState = try claudeStatusLineManager.connect(expectedRevision: inspection.revision)
            } else {
                // Deactivation can succeed even when restoring Claude Code settings later throws.
                defer { onClaudeStatusLineDisconnected() }
                claudeStatusLineState = try claudeStatusLineManager.disconnect()
            }
            claudeStatusLineError = nil
        } catch {
            claudeStatusLineState = claudeStatusLineManager.recover()
            claudeStatusLineError = (error as? ConnectionError)?.errorDescription
                ?? ConnectionError.unsafeSettingsFile.errorDescription
        }
    }

    func exportSnapshot() {
        actions.exportSnapshot()
    }

    var isExportButtonDisabled: Bool {
        actions.isExporting
    }

    func setQuotaAlertsEnabled(_ enabled: Bool) {
        Task { await notificationService.setEnabledFromSettings(enabled) }
    }

    var notificationStatusCopy: String {
        switch notificationPreferences.state {
        case .off: "Off. Enable to request permission."
        case .enabled: "Alerts are enabled for fresh Claude and Codex quota readings."
        case .unavailable: "Notifications unavailable in macOS settings."
        }
    }

    func isLoginInFlight(for provider: ProviderID) -> Bool {
        ProviderLoginCopy.isInProgress(actions.loginState(for: provider))
    }

    func loginStatusCopy(for provider: ProviderID) -> String {
        ProviderLoginCopy.statusLine(for: actions.loginState(for: provider))
    }
}
