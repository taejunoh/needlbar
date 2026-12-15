import AppKit
import NeedlbarCore
import NeedlbarWidgetSupport
import SwiftUI

enum ProviderTitleRowVerticalRule: Equatable {
    case center
}

public struct DashboardAPIBillingLinkState: Equatable {
    private var failed: Set<ProviderID> = []

    static let failureMessage = "Couldn't open billing page. Try again."

    public init() {}

    public mutating func recordOpenResult(_ opened: Bool, for provider: ProviderID) {
        if opened {
            failed.remove(provider)
        } else {
            failed.insert(provider)
        }
    }

    mutating func performAPIBillingAction(
        _ action: ProviderAPIBillingAction,
        using opener: (ProviderAPIBillingAction) -> Bool,
        onStateChanged: (Self) -> Void
    ) {
        recordOpenResult(opener(action), for: action.provider)
        onStateChanged(self)
    }

    public func showsFailure(for provider: ProviderID) -> Bool {
        failed.contains(provider)
    }

    public var failureMessage: String {
        Self.failureMessage
    }
}

public struct DashboardClaudeUsageLinkState: Equatable {
    private var openFailed = false

    static let failureMessage = "Couldn't open Claude usage. Try again."

    public init() {}

    public mutating func recordOpenResult(_ opened: Bool) {
        openFailed = !opened
    }

    public var showsFailure: Bool { openFailed }
    public var failureMessage: String { Self.failureMessage }
}

@MainActor
enum ProviderTitleRowAlignmentPolicy {
    static let verticalRule: ProviderTitleRowVerticalRule = .center
    static let iconFrame = ProviderBrandIcon.iconFrame
    static let horizontalSpacing: CGFloat = 8

    static var swiftUIAlignment: VerticalAlignment {
        switch verticalRule {
        case .center:
            return .center
        }
    }
}

public struct SystemDashboardPopoverView: View {
    @ObservedObject private var model: SystemDashboardModel
    @ObservedObject private var layout: SystemDashboardPopoverLayout
    @State private var billingState: DashboardAPIBillingLinkState
    @State private var claudeUsageState: DashboardClaudeUsageLinkState
    @State private var additionalAddressesExpanded = false
    private let isMeasuring: Bool
    private let onShowSettings: () -> Void
    private let onShowAnalytics: () -> Void
    private let onQuitRequested: () -> Void
    private let onProviderAction: (ProviderID) -> Void
    private let onAPIBillingAction: (ProviderAPIBillingAction) -> Bool
    private let onAPIBillingStateChanged: (DashboardAPIBillingLinkState) -> Void
    private let onClaudeUsageAction: () -> Bool
    private let onClaudeUsageStateChanged: (DashboardClaudeUsageLinkState) -> Void
    private let onClaudeCheckNow: () -> Void
    private let onClaudeAutomaticChecksTurnOn: () -> Void
    private let onQuotaDetailsExpansionChanged: () -> Void

    public init(
        model: SystemDashboardModel,
        height: CGFloat = SystemDashboardPanelSizing.fallbackHeight,
        onShowSettings: @escaping () -> Void = {},
        onShowAnalytics: @escaping () -> Void = {},
        onQuitRequested: @escaping () -> Void = {},
        onProviderAction: @escaping (ProviderID) -> Void = { _ in },
        onAPIBillingAction: @escaping (ProviderAPIBillingAction) -> Bool = { _ in false },
        onAPIBillingStateChanged: @escaping (DashboardAPIBillingLinkState) -> Void = { _ in },
        onClaudeUsageAction: @escaping () -> Bool = { false },
        onClaudeUsageStateChanged: @escaping (DashboardClaudeUsageLinkState) -> Void = { _ in },
        onClaudeCheckNow: @escaping () -> Void = {},
        onClaudeAutomaticChecksTurnOn: @escaping () -> Void = {},
        onQuotaDetailsExpansionChanged: @escaping () -> Void = {}
    ) {
        _model = ObservedObject(wrappedValue: model)
        _layout = ObservedObject(wrappedValue: SystemDashboardPopoverLayout(height: height))
        _billingState = State(initialValue: .init())
        _claudeUsageState = State(initialValue: .init())
        isMeasuring = false
        self.onShowSettings = onShowSettings
        self.onShowAnalytics = onShowAnalytics
        self.onQuitRequested = onQuitRequested
        self.onProviderAction = onProviderAction
        self.onAPIBillingAction = onAPIBillingAction
        self.onAPIBillingStateChanged = onAPIBillingStateChanged
        self.onClaudeUsageAction = onClaudeUsageAction
        self.onClaudeUsageStateChanged = onClaudeUsageStateChanged
        self.onClaudeCheckNow = onClaudeCheckNow
        self.onClaudeAutomaticChecksTurnOn = onClaudeAutomaticChecksTurnOn
        self.onQuotaDetailsExpansionChanged = onQuotaDetailsExpansionChanged
    }

    init(
        model: SystemDashboardModel,
        layout: SystemDashboardPopoverLayout,
        onShowSettings: @escaping () -> Void = {},
        onShowAnalytics: @escaping () -> Void = {},
        onQuitRequested: @escaping () -> Void = {},
        onProviderAction: @escaping (ProviderID) -> Void = { _ in },
        onAPIBillingAction: @escaping (ProviderAPIBillingAction) -> Bool = { _ in false },
        onAPIBillingStateChanged: @escaping (DashboardAPIBillingLinkState) -> Void = { _ in },
        onClaudeUsageAction: @escaping () -> Bool = { false },
        onClaudeUsageStateChanged: @escaping (DashboardClaudeUsageLinkState) -> Void = { _ in },
        onClaudeCheckNow: @escaping () -> Void = {},
        onClaudeAutomaticChecksTurnOn: @escaping () -> Void = {},
        onQuotaDetailsExpansionChanged: @escaping () -> Void = {}
    ) {
        _model = ObservedObject(wrappedValue: model)
        _layout = ObservedObject(wrappedValue: layout)
        _billingState = State(initialValue: .init())
        _claudeUsageState = State(initialValue: .init())
        isMeasuring = false
        self.onShowSettings = onShowSettings
        self.onShowAnalytics = onShowAnalytics
        self.onQuitRequested = onQuitRequested
        self.onProviderAction = onProviderAction
        self.onAPIBillingAction = onAPIBillingAction
        self.onAPIBillingStateChanged = onAPIBillingStateChanged
        self.onClaudeUsageAction = onClaudeUsageAction
        self.onClaudeUsageStateChanged = onClaudeUsageStateChanged
        self.onClaudeCheckNow = onClaudeCheckNow
        self.onClaudeAutomaticChecksTurnOn = onClaudeAutomaticChecksTurnOn
        self.onQuotaDetailsExpansionChanged = onQuotaDetailsExpansionChanged
    }

    init(
        measuring model: SystemDashboardModel,
        layout: SystemDashboardPopoverLayout? = nil,
        billingState: DashboardAPIBillingLinkState = .init(),
        claudeUsageState: DashboardClaudeUsageLinkState = .init()
    ) {
        _model = ObservedObject(wrappedValue: model)
        _layout = ObservedObject(wrappedValue: layout ?? SystemDashboardPopoverLayout(height: SystemDashboardPanelSizing.fallbackHeight))
        _billingState = State(initialValue: billingState)
        _claudeUsageState = State(initialValue: claudeUsageState)
        isMeasuring = true
        onShowSettings = {}
        onShowAnalytics = {}
        onQuitRequested = {}
        onProviderAction = { _ in }
        onAPIBillingAction = { _ in false }
        onAPIBillingStateChanged = { _ in }
        onClaudeUsageAction = { false }
        onClaudeUsageStateChanged = { _ in }
        onClaudeCheckNow = {}
        onClaudeAutomaticChecksTurnOn = {}
        onQuotaDetailsExpansionChanged = {}
    }

    // Retain the previously public construction path for existing presenters.
    public init(
        snapshot: CombinedUsageSnapshot,
        configuration: ModuleConfiguration,
        onShowSettings: @escaping () -> Void = {},
        onShowAnalytics: @escaping () -> Void = {},
        onProviderAction: @escaping (ProviderID) -> Void = { _ in }
    ) {
        self.init(
            model: SystemDashboardModel(snapshot: snapshot, configuration: configuration.systemMonitor),
            height: SystemDashboardPanelSizing.fallbackHeight,
            onShowSettings: onShowSettings,
            onShowAnalytics: onShowAnalytics,
            onProviderAction: onProviderAction
        )
    }

    @ViewBuilder
    public var body: some View {
        if isMeasuring {
            dashboardChrome { dashboardSections }
                .frame(width: SystemDashboardPanelSizing.width)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            dashboardChrome {
                ScrollView { dashboardSections }
            }
            .frame(width: SystemDashboardPanelSizing.width, height: layout.height)
            .task {
                guard !isMeasuring else { return }
                await QuotaPresentationTicker.run { model.reproject(at: $0) }
            }
        }
    }

    private func dashboardChrome<Content: View>(@ViewBuilder content: @escaping () -> Content) -> some View {
        DashboardSurface {
            VStack(spacing: 0) {
                header
                Divider()
                content()
                Divider()
                footer
            }
        }
    }

    private var dashboardSections: some View {
        VStack(alignment: .leading, spacing: 0) {
            if model.presentation.showsAIZone {
                aiZone
                if !model.presentation.systemModuleIDs.isEmpty { Divider() }
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(model.presentation.systemModuleIDs, id: \.self) { module in
                    dashboardSection(module)
                    if module != model.presentation.systemModuleIDs.last {
                        Divider().padding(.leading, 18)
                    }
                }
            }
            .padding(.vertical, model.presentation.systemModuleIDs.isEmpty ? 0 : 4)
        }
        // Rows below Quota details move with it, so no change here animates: the
        // window resizes at once and an animated body would lag behind it.
        .transaction { $0.animation = nil }
    }

    @ViewBuilder
    private func dashboardSection(_ module: MonitorModuleID) -> some View {
        switch module {
        case .cpu:
            DashboardSection(title: "CPU", icon: "cpu", freshness: model.presentation.cpu.freshness) {
                HStack(alignment: .center, spacing: 16) {
                    MetricGauge(value: model.presentation.cpu.usagePercent, label: model.presentation.cpu.usage, accessibilityMetric: "CPU usage", tint: DesignStyle.data)
                    DashboardMetricGrid {
                        DashboardMetricRow(label: "Usage", value: .init(model.presentation.cpu.usage))
                        DashboardMetricRow(label: "Idle", value: .init(model.presentation.cpu.usagePercent.map { Self.percent(100 - $0) } ?? "—"))
                    }
                }
                if !model.presentation.cpu.perCorePercents.isEmpty {
                    PerCoreActivityBars(values: model.presentation.cpu.perCorePercents)
                }
            }
        case .memory:
            DashboardSection(title: "RAM", icon: "memorychip", freshness: model.presentation.memory.freshness) {
                HStack(alignment: .center, spacing: 16) {
                    MetricGauge(value: model.presentation.memory.usedPercent, label: model.presentation.memory.usedPercent.map(Self.percent) ?? "—", accessibilityMetric: "RAM used", tint: DesignStyle.data)
                    DashboardMetricGrid {
                        DashboardMetricRow(label: "Used", value: .init(model.presentation.memory.used))
                        DashboardMetricRow(label: "Available", value: .init(model.presentation.memory.available))
                        DashboardMetricRow(label: "Swap", value: .init(model.presentation.memory.swap))
                        DashboardMetricRow(label: "Pressure", value: .init(model.presentation.memory.pressure))
                    }
                }
            }
        case .disk:
            DashboardSection(title: "Disk", icon: "internaldrive", freshness: model.presentation.disk.freshness) {
                HStack(alignment: .center, spacing: 16) {
                    MetricGauge(value: model.presentation.disk.usedPercent, label: model.presentation.disk.usedPercent.map(Self.percent) ?? "—", accessibilityMetric: "Disk used", tint: DesignStyle.data)
                    DashboardMetricGrid {
                        DashboardMetricRow(label: "Name", value: .init(model.presentation.disk.name, truncation: .tail))
                        DashboardMetricRow(label: "Used", value: .init(model.presentation.disk.used))
                        DashboardMetricRow(label: "Available", value: .init(model.presentation.disk.free))
                    }
                }
                DashboardTrendMetrics(
                    firstTitle: "Read", firstValue: .init(model.presentation.disk.read),
                    secondTitle: "Write", secondValue: .init(model.presentation.disk.write),
                    samples: model.history.disk.map { ($0.readBytesPerSecond, $0.writeBytesPerSecond) },
                    accessibilityLabel: "System disk I/O, read \(model.presentation.disk.read), write \(model.presentation.disk.write)"
                )
            }
        case .network:
            DashboardSection(title: "Network", icon: "network", freshness: model.presentation.network.freshness) {
                DashboardMetricGrid {
                    DashboardMetricRow(label: "Download", value: .init(model.presentation.network.download))
                    DashboardMetricRow(label: "Upload", value: .init(model.presentation.network.upload))
                }
                DashboardTrendMetrics(
                    firstTitle: "Download", firstValue: .init(model.presentation.network.download),
                    secondTitle: "Upload", secondValue: .init(model.presentation.network.upload),
                    samples: model.history.network.map { ($0.downloadBytesPerSecond, $0.uploadBytesPerSecond) },
                    accessibilityLabel: "Recent network transfer, download \(model.presentation.network.download), upload \(model.presentation.network.upload)"
                )
                networkAddresses
            }
        case .battery:
            DashboardSection(title: "Battery", icon: "battery.75", freshness: model.presentation.battery.freshness) {
                HStack(alignment: .center, spacing: 16) {
                    MetricGauge(value: model.presentation.battery.levelPercent, label: model.presentation.battery.level, accessibilityMetric: "Battery level", tint: DesignStyle.data)
                    DashboardMetricGrid {
                        DashboardMetricRow(label: "Level", value: .init(model.presentation.battery.level))
                        DashboardMetricRow(label: "Status", value: .init(model.presentation.battery.status))
                        DashboardMetricRow(label: "Health", value: .init(model.presentation.battery.health))
                    }
                }
            }
        case .ai:
            EmptyView()
        }
    }

    @ViewBuilder
    private var networkAddresses: some View {
        if let address = model.presentation.network.primaryLocalAddress {
            DashboardMetricRow(label: "Local IP", value: .init(address, truncation: .middle))
                .padding(.top, 5)
        }
        if !model.presentation.network.additionalLocalAddresses.isEmpty {
            DisclosureGroup(isExpanded: $additionalAddressesExpanded) {
                ForEach(model.presentation.network.additionalLocalAddresses, id: \.self) { address in
                    DashboardMetricText(value: .init(address, truncation: .middle))
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .help(address)
                        .accessibilityLabel("Additional local IP, \(address)")
                }
            } label: {
                Text("Additional addresses")
                    .disclosureLabelTap { additionalAddressesExpanded.toggle() }
            }
            .font(.caption)
            .padding(.top, 4)
        }
        if let publicIP = model.presentation.network.publicIPAddress {
            DashboardMetricRow(label: "Public IP", value: .init(publicIP, truncation: .middle))
                .padding(.top, 3)
        }
    }

    // MARK: AI zone (spec 2026-12-15, section 4.2)

    private var aiZone: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The zone has no visible label; VoiceOver still gets its heading.
            Color.clear
                .frame(height: 0)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("AI usage")
                .accessibilityAddTraits(.isHeader)
            if model.presentation.ai.isEmpty {
                Text("No providers selected for the dashboard.")
                    .font(DesignStyle.label)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                    .padding(.horizontal, DesignTokens.Spacing.extraLarge)
            }
            ForEach(model.presentation.ai, id: \.provider) { provider in
                providerRow(provider)
            }
        }
        .padding(.vertical, DesignTokens.Spacing.small)
    }

    @ViewBuilder
    private func providerRow(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        if let figure = provider.figure {
            quotaRow(provider, figure: figure)
        } else {
            plainRow(provider)
        }
    }

    // MARK: Pieces shared by both rows

    private func providerName(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        Text(provider.provider.displayName)
            .font(DesignStyle.title)
            .lineLimit(1)
            .fixedSize()
    }

    /// Icon, name and the mark slot. The figure is added by the caller, right-aligned, and the
    /// name sits on the figure's baseline.
    private func titleLine<Figure: View>(
        _ provider: SystemDashboardPresentation.AIProvider, height: CGFloat, @ViewBuilder figure: () -> Figure
    ) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: DesignTokens.Spacing.medium) {
            ProviderBrandIcon(provider: provider.provider, accessibility: .decorative)
                .alignmentGuide(.lastTextBaseline) { $0.height - 4 }
            providerName(provider)
            if provider.mark != nil || provider.showsCheckingIndicator {
                HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.medium) {
                    if let mark = provider.mark { RowMarkView(mark: mark) }
                    if provider.showsCheckingIndicator { RowCheckingIndicator() }
                }
                .font(DesignStyle.label.weight(.medium))
            }
            Spacer(minLength: DesignTokens.Spacing.medium)
            figure()
        }
        .frame(minHeight: height)
    }

    /// The row's one VoiceOver stop for icon, name, mark, figure, bar and caption. Everything it
    /// reads is hidden from VoiceOver, so nothing is said twice.
    private func summaryElement(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        Color.clear
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityLabel(provider.provider.displayName)
            .accessibilityValue(provider.accessibilitySummary)
    }

    // MARK: Quota row (Claude and Codex while their metric is Remaining)

    private func quotaRow(
        _ provider: SystemDashboardPresentation.AIProvider, figure: QuotaRowFigure
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                titleLine(provider, height: 28) { QuotaFigureText(figure: figure) }
                    .accessibilityHidden(true)
                QuotaBar(figure: figure)
                    .padding(.top, DesignTokens.Spacing.small)
                QuotaCaptionLine(provider: provider)
            }
            .background { summaryElement(provider) }
            reasonLines(provider)
            actionLines(provider)
            if provider.showsCompactClaudeQuota, layout.quotaDetailsExpanded {
                quotaDetails(provider)
            }
        }
        .padding(.horizontal, DesignTokens.Spacing.extraLarge)
        .padding(.vertical, DesignTokens.Spacing.rowVertical)
        .accessibilityElement(children: .contain)
    }

    /// Between the caption and the action line: the failure reason as a warning with its recovery
    /// line, the other window still awaiting a reading, and the automatic-checks caption.
    @ViewBuilder
    private func reasonLines(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // With a reading the caption cannot hold the reason, so it has a line of its own;
            // without one the caption is the reason.
            if provider.compactQuotaLabelTone == nil, let reason = provider.quotaFailureReasonText {
                reasonLine { StatusText(reason, tone: .needsAttention) }
            }
            if let detail = provider.quotaFailureDetailText {
                reasonLine { Text(detail).foregroundStyle(.secondary) }
            }
            // The plain "Awaiting fresh reading" is already the caption.
            if let awaiting = provider.quotaAwaitingText, awaiting != provider.rowCaption {
                reasonLine { Text(awaiting).foregroundStyle(.secondary) }
            }
            if let failure = provider.loginFailureText {
                reasonLine { StatusText(failure, tone: .actionFailed) }
            }
            if let prompt = provider.automaticChecksPrompt {
                reasonLine { Text(prompt.caption).foregroundStyle(.secondary) }
            }
        }
    }

    private func reasonLine<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .font(DesignStyle.label)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 14, alignment: .leading)
            .padding(.top, DesignTokens.Spacing.small)
    }

    // MARK: Action line

    private func providerActionTitle(
        _ provider: SystemDashboardPresentation.AIProvider, _ action: ProviderAuthenticationAction
    ) -> String {
        if provider.provider == .claude { return Self.compactVisibleActionTitle(for: action) }
        return provider.loginProgressTitle ?? Self.accessibilityActionTitle(for: action)
    }

    @ViewBuilder
    private func actionLines(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        let hasDisclosure = provider.showsCompactClaudeQuota
        // The compact Claude row shows Check now only while `checkNowOnRow`; otherwise it is in
        // Quota details. The plain Claude row has no details, so it always shows it.
        let checkNow = provider.checkNowAction.flatMap { action in
            (!provider.showsCompactClaudeQuota || provider.checkNowOnRow) ? action : nil
        }
        let providerAction = provider.action
        // Claude's API link is in Quota details. Every other row has it on a line of its own.
        let apiOnRow = provider.apiBillingAction.flatMap { action in
            provider.showsCompactClaudeQuota ? nil : action
        }
        if hasDisclosure || checkNow != nil || providerAction != nil {
            HStack(spacing: DesignTokens.Spacing.extraLarge) {
                if hasDisclosure { quotaDetailsDisclosure }
                if let checkNow {
                    Button { onClaudeCheckNow() } label: { ClaudeCheckNowButtonLabel(action: checkNow) }
                        .buttonStyle(.borderless)
                        .disabled(checkNow.isInFlight)
                        .accessibilityLabel(checkNow.currentTitle)
                    if let prompt = provider.automaticChecksPrompt {
                        Button(prompt.actionTitle) { onClaudeAutomaticChecksTurnOn() }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(prompt.actionTitle)
                    }
                }
                if let action = providerAction {
                    let identityTitle = provider.loginProgressTitle ?? Self.accessibilityActionTitle(for: action)
                    Button(providerActionTitle(provider, action)) {
                        if case .openClaudeUsage = action {
                            performClaudeUsageAction()
                        } else {
                            onProviderAction(provider.provider)
                        }
                    }
                    .buttonStyle(.borderless)
                    .disabled(provider.loginProgressTitle != nil)
                    .help(identityTitle)
                    .accessibilityLabel(identityTitle)
                }
            }
            .font(DesignStyle.label)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 16, alignment: .leading)
            .padding(.top, DesignTokens.Spacing.small)
        }
        if let action = providerAction, case .openClaudeUsage = action, claudeUsageState.showsFailure {
            StatusText(claudeUsageState.failureMessage, tone: .actionFailed)
                .font(DesignStyle.label)
                .frame(maxWidth: .infinity, minHeight: 14, alignment: .leading)
                .padding(.top, DesignTokens.Spacing.small)
        }
        if let action = apiOnRow {
            apiBillingLine(action, rightAligned: false)
                .padding(.top, DesignTokens.Spacing.small)
        }
    }

    /// "› Quota details". The triangle and the label both open it; the label is the larger target.
    /// The hint belongs to the disclosure alone.
    private var quotaDetailsDisclosure: some View {
        DisclosureGroup(
            isExpanded: Binding(
                get: { layout.quotaDetailsExpanded },
                // A closure, not the method itself: Swift 6.0 (Xcode 16.2) crashes compiling that.
                set: { setQuotaDetailsExpanded($0) }
            )
        ) {
            EmptyView()
        } label: {
            Text("Quota details")
                .foregroundStyle(.secondary)
                .accessibilityHint("Shows when quota was checked, when it resets, and more actions.")
                .disclosureLabelTap { setQuotaDetailsExpanded(!layout.quotaDetailsExpanded) }
        }
        .fixedSize()
        // The disclosure row is taller than the 16 pt action line; its label is centred in it.
        .frame(height: 16)
    }

    /// "OpenAI API" in secondary and "Check balance" in the accent colour. The label is needed:
    /// under a subscription bar a bare "Check balance" reads as that subscription's balance.
    @ViewBuilder
    private func apiBillingLine(_ action: ProviderAPIBillingAction, rightAligned: Bool) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.small) {
            HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.medium) {
                Text(action.providerLabel).foregroundStyle(.secondary)
                if rightAligned { Spacer(minLength: DesignTokens.Spacing.medium) }
                Button("Check balance") { performAPIBillingAction(action) }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Check balance in \(action.providerLabel)")
            }
            .frame(maxWidth: .infinity, minHeight: 16, alignment: .leading)
            if billingState.showsFailure(for: action.provider) {
                StatusText(billingState.failureMessage, tone: .actionFailed)
                Button("Retry") { performAPIBillingAction(action) }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Retry opening \(action.providerLabel) billing page")
            }
        }
        .font(DesignStyle.label)
    }

    // MARK: Quota details (Claude, open)

    private func quotaDetails(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        let checkNow = provider.checkNowOnRow ? nil : provider.checkNowAction
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(provider.detailWindows) { window in
                    windowLine(window)
                }
                if let source = provider.quotaSourceText { detailText(source) }
                if provider.quotaIsLastKnown {
                    detailText(provider.quotaLastKnownRemaining.map { "Last known · \($0) remaining" } ?? "Last known")
                }
                if provider.quotaUnavailable { detailText("Quota unavailable") }
                if let lastChecked = provider.quotaLastCheckedText {
                    detailText("\(provider.quotaObservationLabel) \(lastChecked)")
                }
                if let fable = provider.fable, let checked = fable.lastCheckedText {
                    detailText("Fable checked \(checked)")
                }
            }
            .padding(.top, DesignTokens.Spacing.small)
            if checkNow != nil || provider.claudeUsageLinkInDetails {
                HStack(spacing: DesignTokens.Spacing.extraLarge) {
                    if let checkNow {
                        Button { onClaudeCheckNow() } label: { ClaudeCheckNowButtonLabel(action: checkNow) }
                            .buttonStyle(.borderless)
                            .disabled(checkNow.isInFlight)
                            .accessibilityLabel(checkNow.currentTitle)
                    }
                    if provider.claudeUsageLinkInDetails {
                        Button("View Claude usage") { performClaudeUsageAction() }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("View Claude usage")
                    }
                }
                .font(DesignStyle.label)
                .frame(maxWidth: .infinity, minHeight: 16, alignment: .leading)
                .padding(.top, DesignTokens.Spacing.medium)
            }
            if provider.claudeUsageLinkInDetails, claudeUsageState.showsFailure {
                StatusText(claudeUsageState.failureMessage, tone: .actionFailed)
                    .font(DesignStyle.label)
                    .frame(maxWidth: .infinity, minHeight: 14, alignment: .leading)
                    .padding(.top, DesignTokens.Spacing.small)
            }
            if let action = provider.apiBillingAction {
                apiBillingLine(action, rightAligned: true)
                    .padding(.top, DesignTokens.Spacing.small)
            }
        }
        .padding(.bottom, DesignTokens.Spacing.small)
    }

    private func detailText(_ text: String) -> some View {
        Text(verbatim: text)
            .font(DesignStyle.label)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 14, alignment: .leading)
    }

    private func windowLine(_ window: QuotaWindowLine) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(window.title).foregroundStyle(.secondary)
            Spacer(minLength: DesignTokens.Spacing.medium)
            Text(verbatim: window.value).font(DesignStyle.labelValue)
            if !window.note.isEmpty {
                Text("·").foregroundStyle(.secondary)
                Text(verbatim: window.note).foregroundStyle(.secondary)
            }
        }
        .font(DesignStyle.label)
        .frame(minHeight: 14)
        .conditionalHelp(window.help)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(window.title)
        .accessibilityValue(window.accessibilityValue)
    }

    // MARK: Plain row (another metric, or no quota: Gemini, Grok, Claude with another metric)

    private func plainRow(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                titleLine(provider, height: 22) {
                    Text(verbatim: provider.value)
                        .font(DesignStyle.value)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(height: 22)
                        .reportsFigureEdge()
                }
                .accessibilityHidden(true)
                Text(verbatim: provider.rowCaption)
                    .font(DesignStyle.label)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 14, alignment: .leading)
                    .padding(.top, DesignTokens.Spacing.hairline)
                    .accessibilityHidden(true)
            }
            .background { summaryElement(provider) }
            // Claude with another metric keeps its quota lines under the caption.
            VStack(alignment: .leading, spacing: 2) {
                if let awaiting = provider.quotaAwaitingText { plainLine(awaiting) }
                if let source = provider.quotaSourceText { plainLine(source) }
                if let remaining = provider.quotaLastKnownRemaining { plainLine("Last known · \(remaining) remaining") }
                if provider.quotaUnavailable { plainLine("Quota unavailable") }
                if let reason = provider.quotaFailureReasonText { plainLine(reason) }
                if let lastChecked = provider.quotaLastCheckedText {
                    plainLine("\(provider.quotaObservationLabel) \(lastChecked)")
                }
            }
            .padding(.top, provider.quotaAwaitingText != nil || provider.quotaSourceText != nil
                || provider.quotaLastKnownRemaining != nil || provider.quotaUnavailable
                || provider.quotaFailureReasonText != nil || provider.quotaLastCheckedText != nil
                ? DesignTokens.Spacing.small : 0)
            reasonLinesForPlain(provider)
            actionLines(provider)
            if let fable = provider.fable { plainFable(fable) }
        }
        .padding(.horizontal, DesignTokens.Spacing.extraLarge)
        .padding(.vertical, DesignTokens.Spacing.rowVertical)
        .accessibilityElement(children: .contain)
    }

    private func plainLine(_ text: String) -> some View {
        Text(verbatim: text)
            .font(DesignStyle.label)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 14, alignment: .leading)
    }

    @ViewBuilder
    private func reasonLinesForPlain(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        if let failure = provider.loginFailureText {
            reasonLine { StatusText(failure, tone: .actionFailed) }
        }
        if let prompt = provider.automaticChecksPrompt {
            reasonLine { Text(prompt.caption).foregroundStyle(.secondary) }
        }
    }

    @ViewBuilder
    private func plainFable(_ fable: SystemDashboardPresentation.FableQuotaDetail) -> some View {
        FableOwnLine(fable: fable, sharesCaptionState: fable.statusText == nil)
            .padding(.top, DesignTokens.Spacing.small)
    }

    private func performAPIBillingAction(_ action: ProviderAPIBillingAction) {
        billingState.performAPIBillingAction(
            action,
            using: onAPIBillingAction,
            onStateChanged: onAPIBillingStateChanged
        )
    }

    private func setQuotaDetailsExpanded(_ expanded: Bool) {
        if layout.setQuotaDetailsExpanded(expanded) { onQuotaDetailsExpansionChanged() }
    }

    private func performClaudeUsageAction() {
        claudeUsageState.recordOpenResult(onClaudeUsageAction())
        onClaudeUsageStateChanged(claudeUsageState)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            NeedlbarGlyphShape()
                .fill(DesignStyle.data)
                .frame(width: 20, height: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("Needlbar").font(.headline.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Text("System dashboard")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
    }

    private var footer: some View {
        HStack(spacing: 4) {
            Button("Settings…", action: onShowSettings)
                .keyboardShortcut(",", modifiers: .command)
            Button("Analytics…", action: onShowAnalytics)
            Spacer()
            Button("Quit Needlbar", action: onQuitRequested)
                .keyboardShortcut("q", modifiers: .command)
        }
        .buttonStyle(DashboardFooterButtonStyle())
        .font(.caption)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
    }

    nonisolated internal static func visibleActionTitle(for action: ProviderAuthenticationAction) -> String {
        switch action {
        case .browserLogin:
            return "Sign in"
        case let .openCursorSpending(title), let .openClaudeUsage(title):
            return title
        }
    }

    private static func compactVisibleActionTitle(for action: ProviderAuthenticationAction) -> String {
        if case .openClaudeUsage = action { return "Usage" }
        return visibleActionTitle(for: action)
    }

    nonisolated internal static func accessibilityActionTitle(for action: ProviderAuthenticationAction) -> String {
        switch action {
        case let .browserLogin(title), let .openCursorSpending(title), let .openClaudeUsage(title): title
        }
    }

    private static func percent(_ value: Double) -> String { "\(Int(value.rounded()))%" }
}
