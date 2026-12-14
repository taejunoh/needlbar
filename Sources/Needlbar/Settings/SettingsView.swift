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
    private let configuration: ModuleConfiguration
    private let openCursorSpending: () -> Void
    private let openClaudeUsage: () -> Bool
    private let claudeStatusLineManager: ClaudeStatusLineConnectionManager
    private let onClaudeStatusLineDisconnected: @MainActor () -> Void
    /// Where this copy runs from, and how the line reveals it. Not init parameters:
    /// `InstallLocation` is internal and the inits are public. Tests set them.
    var installLocation: InstallLocation = .current()
    var revealInstalledBundle: () -> Void = { NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL]) }
    @StateObject private var systemMonitorModel: SystemMonitorSettingsModel
    @ObservedObject private var actions: SettingsActions
    @ObservedObject private var notificationPreferences: QuotaNotificationPreferences
    private let notificationService: QuotaNotificationService
    @State private var selectedPage: SettingsStudioPage = .layout
    @State private var selectedTab: SettingsStudioTab = .menuBar
    @State private var claudeUsageState = SettingsClaudeUsageRowState()
    @State private var claudeStatusLineState: ConnectionState = .disconnected
    @State private var claudeStatusLineError: String?
    // Keep the publisher alive across the dashboard's per-second model updates.
    @State private var claudeStatusLineTimer = Timer.publish(every: 15, on: .main, in: .common).autoconnect()
    @ObservedObject private var preview: SettingsPreviewModel
    @ObservedObject private var claudeQuotaPresentation: SettingsClaudeQuotaPresentation
    @ObservedObject private var cpuInformationPresentation: SettingsCPUInformationPresentation
    @ObservedObject private var ramInformationPresentation: SettingsRAMInformationPresentation
    @ObservedObject private var diskInformationPresentation: SettingsDiskInformationPresentation
    @ObservedObject private var networkInformationPresentation: SettingsNetworkInformationPresentation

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
        self.configuration = configuration
        self.openCursorSpending = openCursorSpending
        self.openClaudeUsage = openClaudeUsage
        self.claudeStatusLineManager = claudeStatusLineManager
        self.onClaudeStatusLineDisconnected = onClaudeStatusLineDisconnected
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
        settingsWindowContent(page: $selectedPage, tab: $selectedTab)
        .task { await QuotaPresentationTicker.run { claudeQuotaPresentation.reproject(at: $0) } }
        .onChange(of: selectedPage) { _, page in
            if !page.tabs.contains(selectedTab) { selectedTab = page.tabs.first ?? .menuBar }
        }
        .onReceive(NotificationCenter.default.publisher(for: ModuleConfiguration.systemMonitorDidChangeNotification)
            .receive(on: RunLoop.main)) { note in
            guard let changed = note.object as? ModuleConfiguration, changed === configuration else { return }
            systemMonitorModel.refresh()
        }
    }

    @ViewBuilder
    func settingsWindowContent(
        page: Binding<SettingsStudioPage>,
        tab: Binding<SettingsStudioTab>
    ) -> some View {
        let selectedPage = page.wrappedValue
        HStack(spacing: 0) {
            SettingsStudioSidebar(selection: page)
            Divider()
            ScrollView { settingsDetailContent(page: selectedPage, tab: tab) }
        }
    }

    @ViewBuilder
    func settingsDetailContent(page: SettingsStudioPage, tab: Binding<SettingsStudioTab>) -> some View {
        let selectedTab = tab.wrappedValue
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                Text(pageEyebrow(for: page)).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(page.title).font(.system(size: 24, weight: .bold))
                Text(pageDescription(for: page)).font(.callout).foregroundStyle(.secondary)
            }
            if page == .layout, let line = InstallLocationSettingsLine(location: installLocation) {
                installLocationLine(line)
            }
            if !page.tabs.isEmpty {
                Picker("Settings surface", selection: tab) {
                    ForEach(page.tabs) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
            }
            if page == .module(.cpu) {
                SettingsCPUInformationView(presentation: cpuInformationPresentation)
            }
            if page == .module(.memory) {
                SettingsRAMInformationView(presentation: ramInformationPresentation)
            }
            if page == .module(.disk) {
                SettingsDiskInformationView(presentation: diskInformationPresentation)
            }
            if page == .module(.network) {
                SettingsNetworkInformationView(
                    presentation: networkInformationPresentation,
                    ipVisibility: SettingsNetworkIPVisibility(
                        tab: selectedTab,
                        localEnabled: systemMonitorModel.value.localIPEnabled,
                        publicEnabled: systemMonitorModel.value.publicIPEnabled
                    )
                )
            }
            if page == .layout { SettingsPreviewView(model: preview) }
            detailPane(page: page, tab: selectedTab)
            Spacer(minLength: 0)
        }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func installLocationLine(_ line: InstallLocationSettingsLine) -> some View {
        HStack(spacing: 8) {
            Text(line.text).font(.callout).foregroundStyle(.secondary)
            if line.showsReveal {
                Button(InstallLocationSettingsLine.revealTitle, action: revealInstalledBundle)
            }
        }
    }

    @ViewBuilder private func detailPane(page: SettingsStudioPage, tab: SettingsStudioTab) -> some View {
        switch page {
        case .notifications:
            SettingsStudioSection(title: "Quota reminders") {
                SettingsStudioToggle(title: "Quota threshold alerts", value: Binding(
                    get: { notificationPreferences.isEnabled }, set: { setQuotaAlertsEnabled($0) }))
            }
            Text(notificationStatusCopy).foregroundStyle(.secondary)
        case .data:
            SettingsStudioSection(title: "Snapshot export") {
                Button("Export snapshot…", action: exportSnapshot)
                    .disabled(isExportButtonDisabled).frame(minHeight: 54)
                if actions.exportState == .exported { Text("Exported") }
                if actions.exportState == .failed { Text("Could not export snapshot.") }
            }
            Text("IP addresses and credentials are not included in snapshot exports.").foregroundStyle(.secondary)
        case .layout, .module, .provider:
            if let surface = tab.surface {
                SettingsStudioConfigurationPane(model: systemMonitorModel, page: page, surface: surface)
                if case let .provider(provider) = page {
                    connectionPane(provider)
                    if provider == .claude { claudeStatusLinePane }
                    apiBillingPane(provider)
                }
            } else if case .module = page {
                Text("System threshold alerts are not available yet.").foregroundStyle(.secondary)
            } else if case .provider = page {
                Text("Quota reminders use the global Notifications setting.").foregroundStyle(.secondary)
                Button("Open Notifications") { selectedPage = .notifications }
            }
        }
    }

    @ViewBuilder private func connectionPane(_ provider: ProviderID) -> some View {
        SettingsStudioSection(title: "Connection") {
            switch provider {
            case .claude:
                claudeUsageRow
                claudeAutomaticChecksRows
            case .codex: providerLoginRow(provider: .codex, title: "Codex", actionTitle: "Sign in with ChatGPT")
            case .cursor:
                HStack(alignment: .top, spacing: 8) {
                    ProviderBrandIcon(provider: .cursor, accessibility: .decorative)
                    Text("Grok Build, formerly Cursor. Usage comes from an existing local Cursor cache. Quota is available in Grok Spending.")
                    Spacer()
                    Button("Open Grok Spending", action: openCursorSpending)
                }
            case .gemini:
                HStack(alignment: .top, spacing: 8) {
                    ProviderBrandIcon(provider: .gemini, accessibility: .decorative)
                    Text("Usage from Antigravity, including other models it runs. Remaining quota is not available.")
                    Spacer()
                }
            }
        }
    }

    var claudeUsageRow: some View {
        claudeUsageRowContent
    }

    /// Claude counts as enabled while it is visible on the menu bar or the dashboard.
    /// The control does not depend on the quota state, so it stays through failures.
    private var claudeCheckNowAction: ClaudeCheckNowAction? {
        guard let preference = configuration.systemMonitor.ai[.claude],
              preference.menuBarVisible || preference.dashboardVisible
        else { return nil }
        return .checkNow(isInFlight: actions.claudeCheckInFlight)
    }

    var claudeUsageRowContent: some View {
        HStack(alignment: .top, spacing: 8) {
            ProviderBrandIcon(provider: .claude, accessibility: .decorative)
            VStack(alignment: .leading, spacing: 2) {
                Text("Claude")
                Text("Quota comes from Claude Code's /usage report, run on this Mac. Sign-in stays with Claude Code.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 6)
                if let remaining = claudeQuotaPresentation.figure.percent, !claudeQuotaPresentation.figure.isLastKnown {
                    Text("Quota \(remaining)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let source = claudeQuotaPresentation.figure.sourceText {
                    Text(source).font(.caption).foregroundStyle(.secondary)
                }
                if let remaining = claudeQuotaPresentation.figure.percent, claudeQuotaPresentation.figure.isLastKnown {
                    Text("Last known quota \(remaining)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let awaiting = claudeQuotaPresentation.figure.awaitingText {
                    Text(awaiting)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if claudeQuotaPresentation.value.quotaUnavailable {
                    Text("Quota unavailable")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let reason = claudeQuotaPresentation.value.quotaFailureReasonText {
                    ClaudeQuotaReasonLines(reason: reason, detail: claudeQuotaPresentation.value.quotaFailureDetailText)
                }
                if let lastChecked = claudeQuotaPresentation.figure.lastCheckedText {
                    Text("\(claudeQuotaPresentation.figure.observationLabel) \(lastChecked)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let fable = claudeQuotaPresentation.value.claudeFable {
                    Text("Fable weekly \(fable.remaining) · \(fable.isLastKnown ? "Last known" : "Claude usage")")
                        .font(.caption).foregroundStyle(.secondary)
                    if let checked = claudeQuotaPresentation.value.fableLastCheckedText {
                        Text("Fable last checked \(checked)").font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    Text("Fable weekly unavailable").font(.caption).foregroundStyle(.secondary)
                }
                if let reason = claudeQuotaPresentation.value.fableFailureReasonText {
                    ClaudeQuotaReasonLines(reason: reason, detail: claudeQuotaPresentation.value.quotaFailureDetailText)
                }
                if claudeUsageState.showsFailure {
                    StatusText("Couldn't open Claude usage. Try again.", tone: .error)
                        .font(.caption)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                Button("View Claude usage") { claudeUsageState.openUsage(openClaudeUsage) }
                if let checkNow = claudeCheckNowAction {
                    Button { actions.checkClaudeNow() } label: { ClaudeCheckNowButtonLabel(action: checkNow, alignment: .center) }
                        .disabled(checkNow.isInFlight)
                        .accessibilityLabel(checkNow.currentTitle)
                }
            }
        }
        .frame(minHeight: 54)
    }

    /// The opt-in for automatic `/usage` runs, under the Claude connection row.
    /// Absent when the actions carry no preference, as in the acceptance build.
    @ViewBuilder var claudeAutomaticChecksRows: some View {
        if let enabled = actions.claudeAutomaticChecksEnabled {
            Divider().padding(.top, 12)
            SettingsStudioToggle(title: ClaudeAutomaticChecksCopy.settingsToggle, value: Binding(
                get: { actions.claudeAutomaticChecksEnabled ?? false },
                set: { actions.setClaudeAutomaticChecksEnabled($0) }))
            Text(claudeAutomaticChecksCaption(enabled: enabled))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    /// Reads the stored configuration, like `claudeCheckNowAction`, so it is
    /// current whenever the pane is drawn again after a visibility change.
    func claudeAutomaticChecksCaption(enabled: Bool) -> String {
        ClaudeAutomaticChecksCopy.settingsCaption(
            enabled: enabled, claudeShown: claudeIsShown(configuration.systemMonitor))
    }

    private var claudeStatusLinePane: some View {
        SettingsStudioSection(title: "Claude Code status line") {
            SettingsStudioToggle(title: "Show Claude quota from Claude Code", value: Binding(
                get: {
                    switch claudeStatusLineState {
                    case .waitingForData, .connected: true
                    default: false
                    }
                },
                set: { setClaudeStatusLineEnabled($0) }
            ))
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                Text(claudeStatusLineStatusText)
                    .font(.callout.weight(.medium))
                Text("Updates arrive when an active Claude Code session emits status-line data. The first value may take time to appear.")
                    .font(.caption).foregroundStyle(.secondary)
                Text("Your existing status-line command is kept in a private local copy, including after disconnect, so delayed invocations can finish.")
                    .font(.caption).foregroundStyle(.secondary)
                if claudeStatusLineState == .configurationChanged {
                    HStack {
                        Button("Reconnect") { setClaudeStatusLineEnabled(true) }
                        Button("Disconnect bridge") { setClaudeStatusLineEnabled(false) }
                    }
                }
                if let claudeStatusLineError {
                    StatusText(claudeStatusLineError, tone: .error)
                        .font(.caption)
                }
            }
            .padding(.top, 12)
        }
        .onAppear { claudeStatusLineState = claudeStatusLineManager.recover() }
        .onReceive(claudeStatusLineTimer) { _ in
            claudeStatusLineState = claudeStatusLineManager.recover()
        }
    }

    private var claudeStatusLineStatusText: String {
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

    @ViewBuilder private func apiBillingPane(_ provider: ProviderID) -> some View {
        if let action = ProviderAPIBillingAction(provider: provider) {
            SettingsStudioSection(title: "API Billing") {
                SettingsStudioToggle(title: "Show API billing link", value: Binding(
                    get: { systemMonitorModel.value.ai[provider]?.apiBillingLinkVisible ?? false },
                    set: { systemMonitorModel.setAPIBillingLinkVisible($0, for: provider) }))
                Divider()
                Text("\(action.providerLabel) · \(action.destination.absoluteString)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 12)
            }
        }
    }

    private func pageEyebrow(for page: SettingsStudioPage) -> String {
        switch page {
        case .layout: "LAYOUT"
        case .module: "SYSTEM"
        case .provider: "AI PROVIDERS"
        case .notifications, .data: "PREFERENCES"
        }
    }

    private func pageDescription(for page: SettingsStudioPage) -> String {
        switch page {
        case .layout: "Choose what appears on each surface and arrange the shared display order."
        case .module: "Control visibility without interrupting background collection."
        case .provider: "Choose where this provider appears and manage its existing connection."
        case .notifications: "Manage reminders for fresh provider quota readings."
        case .data: "Export a local snapshot without credentials or IP addresses."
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

    @ViewBuilder
    private func providerLoginRow(provider: ProviderID, title: String, actionTitle: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            ProviderBrandIcon(provider: provider, accessibility: .decorative)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(loginStatusCopy(for: provider))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(actionTitle) {
                actions.connect(provider)
            }
            .disabled(isLoginInFlight(for: provider))
        }.frame(minHeight: 54)
    }

    private func isLoginInFlight(for provider: ProviderID) -> Bool {
        switch actions.loginState(for: provider) {
        case .launching, .awaitingBrowser, .refreshingQuota:
            true
        case .idle, .connected, .failed:
            false
        }
    }

    private func loginStatusCopy(for provider: ProviderID) -> String {
        switch actions.loginState(for: provider) {
        case .idle:
            "Sign in opens the provider's browser flow."
        case .launching:
            "Starting sign-in…"
        case .awaitingBrowser:
            "Continue sign-in in your browser."
        case .refreshingQuota:
            "Verifying quota…"
        case .connected:
            "Connected."
        case let .failed(failure):
            switch failure {
            case .cliNotInstalled: "CLI not found."
            case .launchFailed: "Login could not start."
            case .cancelled: "Login cancelled."
            case .timedOut: "Login timed out."
            case .providerRejected, .unsupportedProvider: "Login incomplete."
            case .verificationFailed: "Could not verify the connection."
            }
        }
    }

}

private extension MenuModuleID {
    var title: String {
        switch self {
        case .overview: "Overview"
        case .claude: "Claude"
        case .codex: "Codex"
        case .cursor: "Grok"
        case .gemini: "Gemini"
        }
    }
}

private extension MenuBarMetric {
    var title: String {
        switch self {
        case .quotaRemaining: "Quota remaining"
        case .tokensToday: "Tokens today"
        case .costToday: "Cost today"
        }
    }
}
