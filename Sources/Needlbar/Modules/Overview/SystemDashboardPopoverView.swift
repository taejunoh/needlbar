import AppKit
import NeedlbarCore
import NeedlbarWidgetSupport
import SwiftUI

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

public struct SystemDashboardPopoverView: View {
    @ObservedObject private var model: SystemDashboardModel
    @ObservedObject private var layout: SystemDashboardPopoverLayout
    @State private var billingState: DashboardAPIBillingLinkState
    @State private var claudeUsageState: DashboardClaudeUsageLinkState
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
    /// Called after Quota details or the additional addresses opened or closed, so the panel resizes.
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
            systemZone
        }
        // Rows below Quota details move with it, so no change here animates: the
        // window resizes at once and an animated body would lag behind it.
        .transaction { $0.animation = nil }
    }

    // MARK: System zone (spec 2026-12-15, section 4.3)

    @ViewBuilder
    private var systemZone: some View {
        let modules = model.presentation.systemModuleIDs
        if !modules.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                // The zone has no visible label; VoiceOver still gets its heading.
                Color.clear
                    .frame(height: 0)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("System")
                    .accessibilityAddTraits(.isHeader)
                ForEach(modules, id: \.self) { module in
                    systemRow(module)
                    if module != modules.last {
                        Divider().padding(.horizontal, DesignTokens.Spacing.extraLarge)
                    }
                }
            }
            .padding(.vertical, DesignTokens.Spacing.small)
        }
    }

    /// The row's one VoiceOver stop: its label and a value that carries what the row shows and the
    /// amounts that only a tooltip shows.
    private func systemRowContent<Content: View>(
        label: String, value: String, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }

    private func systemRowFrame<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) { content() }
            .padding(.horizontal, DesignTokens.Spacing.extraLarge)
            .padding(.vertical, DesignTokens.Spacing.rowVertical)
    }

    private func percentText(_ value: Double?) -> String { value.map(Self.percent) ?? "—" }

    @ViewBuilder
    private func systemRow(_ module: MonitorModuleID) -> some View {
        switch module {
        case .cpu:
            let cpu = model.presentation.cpu
            let isStale = cpu.freshness == .stale
            systemRowFrame {
                systemRowContent(label: "CPU", value: cpu.accessibilityValue) {
                    SystemRowLine(
                        label: "CPU", value: cpu.usage, isPlaceholder: cpu.usagePercent == nil, isStale: isStale
                    ) {
                        if isStale {
                            SystemStaleMark()
                        } else if !cpu.perCorePercents.isEmpty {
                            PerCoreActivityBars(
                                values: cpu.perCorePercents, height: SystemRowMetrics.coreBarHeight,
                                spacing: DesignTokens.Spacing.hairline, cornerRadius: 2)
                        }
                    }
                }
            }
        case .memory:
            let memory = model.presentation.memory
            let isStale = memory.freshness == .stale
            systemRowFrame {
                systemRowContent(label: "RAM", value: memory.accessibilityValue) {
                    SystemRowLine(
                        label: "RAM", value: percentText(memory.usedPercent), isPlaceholder: memory.usedPercent == nil,
                        isStale: isStale, lineHelp: memory.usedOfTotal
                    ) {
                        if isStale { SystemStaleMark() } else { CapacityBar(percent: memory.usedPercent) }
                    }
                    // Free and swap, then the pressure word, which never gives way. Short of room the
                    // amounts lose their decimals; nothing ends in an ellipsis.
                    ViewThatFits(in: .horizontal) {
                        ramDetailLine(memory, memory.detail)
                        ramDetailLine(memory, memory.detailWhole)
                    }
                    .padding(.top, DesignTokens.Spacing.hairline)
                }
            }
        case .disk:
            let disk = model.presentation.disk
            let isStale = disk.freshness == .stale
            systemRowFrame {
                systemRowContent(label: "Disk", value: disk.accessibilityValue) {
                    SystemRowLine(
                        label: "Disk", value: percentText(disk.usedPercent), isPlaceholder: disk.usedPercent == nil,
                        isStale: isStale, lineHelp: disk.usedOfTotal
                    ) {
                        if isStale { SystemStaleMark() } else { CapacityBar(percent: disk.usedPercent) }
                    }
                    SystemDetailLine {
                        HStack(spacing: 0) {
                            DashboardTruncatingText(value: .init(disk.name, truncation: .middle))
                            if disk.free != "—" { Text(verbatim: " · \(disk.free) free").fixedSize() }
                        }
                    } right: {
                        EmptyView()
                    }
                    .padding(.top, DesignTokens.Spacing.hairline)
                    SystemBand(
                        first: .init(name: "Read", rate: disk.read, series: TrendSeriesStyle.first.series),
                        second: .init(name: "Write", rate: disk.write, series: TrendSeriesStyle.second.series),
                        samples: model.history.disk.map { ($0.readBytesPerSecond, $0.writeBytesPerSecond) },
                        isStale: isStale
                    )
                    .padding(.top, DesignTokens.Spacing.small)
                }
            }
        case .network:
            let network = model.presentation.network
            let isStale = network.freshness == .stale
            systemRowFrame {
                systemRowContent(label: "Network", value: network.accessibilityValue) {
                    SystemRowLine(label: "Network", value: nil) {
                        if isStale { SystemStaleMark() }
                    }
                    SystemBand(
                        first: .init(name: "Download", rate: network.download, series: TrendSeriesStyle.first.series),
                        second: .init(name: "Upload", rate: network.upload, series: TrendSeriesStyle.second.series),
                        samples: model.history.network.map { ($0.downloadBytesPerSecond, $0.uploadBytesPerSecond) },
                        isStale: isStale
                    )
                    .padding(.top, DesignTokens.Spacing.hairline)
                }
                networkAddresses
            }
        case .battery:
            let battery = model.presentation.battery
            let isStale = battery.freshness == .stale
            systemRowFrame {
                systemRowContent(label: "Battery", value: battery.accessibilityValue) {
                    SystemRowLine(
                        label: "Battery", value: battery.level, isPlaceholder: battery.isUnavailable, isStale: isStale
                    ) {
                        if isStale {
                            SystemStaleMark()
                        } else {
                            Text(verbatim: battery.isUnavailable ? SystemDashboardPresentation.unavailableText : battery.detail)
                                .font(DesignStyle.label)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .fixedSize()
                        }
                    }
                }
            }
        case .ai:
            EmptyView()
        }
    }

    private func ramDetailLine(_ memory: SystemDashboardPresentation.Memory, _ detail: String) -> some View {
        SystemDetailLine {
            Text(verbatim: detail).fixedSize()
        } right: {
            if let tone = StatusTone.memoryPressure(memory.pressureWord) {
                StatusText(memory.pressureText, tone: tone)
                    .font(DesignStyle.label.weight(.medium))
                    .fixedSize()
            } else {
                Text(verbatim: memory.pressureText).fixedSize()
            }
        }
    }

    /// Under the Network row, each only when its own switch is on in Settings: the local address,
    /// the other local addresses (a disclosure) and the public address. A line is 16 high, 4 below
    /// the one before.
    @ViewBuilder
    private var networkAddresses: some View {
        if let address = model.presentation.network.primaryLocalAddress {
            addressLine("Local IP", address)
        }
        if !model.presentation.network.additionalLocalAddresses.isEmpty {
            additionalAddresses
        }
        if let publicIP = model.presentation.network.publicIPAddress {
            addressLine("Public IP", publicIP)
        }
    }

    private func addressLine(_ title: String, _ address: String) -> some View {
        let value = DashboardMetricValue(address, truncation: .middle)
        return HStack(spacing: DesignTokens.Spacing.medium) {
            Text(title).foregroundStyle(.secondary).lineLimit(1).fixedSize()
            Spacer(minLength: DesignTokens.Spacing.medium)
            DashboardTruncatingText(value: value)
                .textSelection(.enabled)
        }
        .font(DesignStyle.label)
        .frame(height: SystemRowMetrics.ipLineHeight)
        .padding(.top, DesignTokens.Spacing.small)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(title)
        .accessibilityValue(value.accessibilityValue)
    }

    /// "› Additional addresses": the triangle opens it, and so does a 24 pt tall area over the
    /// triangle and the label, while the line stays 16 high. Open, it lists one address per line,
    /// monospaced and selectable.
    private var additionalAddresses: some View {
        VStack(alignment: .leading, spacing: 0) {
            DisclosureGroup(
                isExpanded: Binding(
                    get: { layout.additionalAddressesExpanded },
                    // A closure, not the method itself: Swift 6.0 (Xcode 16.2) crashes compiling that.
                    set: { setAdditionalAddressesExpanded($0) }
                )
            ) {
                EmptyView()
            } label: {
                Text("Additional addresses").foregroundStyle(.secondary)
            }
            .font(DesignStyle.label)
            .fixedSize()
            .frame(height: SystemRowMetrics.ipLineHeight)
            .overlay {
                Color.clear
                    .frame(height: DesignTokens.Size.minimumClickTargetHeight)
                    .contentShape(Rectangle())
                    .onTapGesture { setAdditionalAddressesExpanded(!layout.additionalAddressesExpanded) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if layout.additionalAddressesExpanded {
                ForEach(model.presentation.network.additionalLocalAddresses, id: \.self) { address in
                    let value = DashboardMetricValue(address, truncation: .middle)
                    HStack(spacing: 0) {
                        DashboardTruncatingText(value: value)
                            .font(DesignStyle.label.monospaced())
                            .textSelection(.enabled)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: SystemRowMetrics.detailLineHeight)
                    .padding(.leading, DesignTokens.Spacing.extraLarge)
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityLabel("Additional local IP")
                    .accessibilityValue(value.accessibilityValue)
                }
            }
        }
        .padding(.top, DesignTokens.Spacing.small)
    }

    // MARK: AI zone (spec 2026-12-15, section 4.2)

    private var aiZone: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The zone has no visible label; VoiceOver still gets its heading.
            Color.clear
                .frame(height: 0)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("AI quota")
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

    @ViewBuilder
    private func actionLines(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        // Claude's API link is in Quota details. Every other row has it on a line of its own.
        let apiOnRow = provider.apiBillingAction.flatMap { action in
            provider.showsCompactClaudeQuota ? nil : action
        }
        AIActionLine(
            provider: provider,
            isExpanded: layout.quotaDetailsExpanded,
            setExpanded: { setQuotaDetailsExpanded($0) },
            onCheckNow: { onClaudeCheckNow() },
            onTurnOn: { onClaudeAutomaticChecksTurnOn() },
            onUsage: { performClaudeUsageAction() },
            onProviderAction: { onProviderAction($0) }
        )
        if let action = provider.action, case .openClaudeUsage = action, claudeUsageState.showsFailure {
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

    /// "OpenAI API" in secondary and "Check balance" in the accent colour. The label is needed:
    /// under a subscription bar a bare "Check balance" reads as that subscription's balance.
    @ViewBuilder
    private func apiBillingLine(_ action: ProviderAPIBillingAction, rightAligned: Bool) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.Spacing.small) {
            HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Spacing.medium) {
                Text(action.providerLabel).foregroundStyle(.secondary)
                if rightAligned { Spacer(minLength: DesignTokens.Spacing.medium) }
                Button("Check balance") { performAPIBillingAction(action) }
                    .buttonStyle(DashboardActionButtonStyle())
                    .accessibilityLabel("Check balance in \(action.providerLabel)")
            }
            .frame(maxWidth: .infinity, minHeight: 16, alignment: .leading)
            if billingState.showsFailure(for: action.provider) {
                StatusText(billingState.failureMessage, tone: .actionFailed)
                Button("Retry") { performAPIBillingAction(action) }
                    .buttonStyle(DashboardActionButtonStyle())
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
                            .buttonStyle(DashboardActionButtonStyle())
                            .disabled(checkNow.isInFlight)
                            .accessibilityLabel(checkNow.currentTitle)
                    }
                    if provider.claudeUsageLinkInDetails {
                        Button("View Claude usage") { performClaudeUsageAction() }
                            .buttonStyle(DashboardActionButtonStyle())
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

    private func setAdditionalAddressesExpanded(_ expanded: Bool) {
        if layout.setAdditionalAddressesExpanded(expanded) { onQuotaDetailsExpansionChanged() }
    }

    private func performClaudeUsageAction() {
        claudeUsageState.recordOpenResult(onClaudeUsageAction())
        onClaudeUsageStateChanged(claudeUsageState)
    }

    private var header: some View {
        HStack(spacing: DesignTokens.Spacing.medium) {
            NeedlbarGlyphShape()
                .fill(DesignStyle.data)
                .frame(width: DesignTokens.Size.headerGlyph, height: DesignTokens.Size.headerGlyph)
                .accessibilityHidden(true)
            Text("Needlbar")
                .font(DesignStyle.title)
                .accessibilityAddTraits(.isHeader)
            Spacer()
        }
        .padding(.horizontal, DesignTokens.Spacing.extraLarge)
        .frame(height: Self.headerHeight)
    }

    private var footer: some View {
        HStack(spacing: 0) {
            Button("Settings…", action: onShowSettings)
                .keyboardShortcut(",", modifiers: .command)
            Button("Analytics…", action: onShowAnalytics)
            Spacer()
            Button("Quit Needlbar", action: onQuitRequested)
                .keyboardShortcut("q", modifiers: .command)
        }
        .buttonStyle(DashboardFooterButtonStyle())
        .font(DesignStyle.label.weight(.medium))
        .padding(.horizontal, DesignTokens.Spacing.medium)
        .frame(height: Self.footerHeight)
    }

    static let headerHeight: CGFloat = 36
    static let footerHeight: CGFloat = 36

    nonisolated internal static func accessibilityActionTitle(for action: ProviderAuthenticationAction) -> String {
        switch action {
        case let .browserLogin(title), let .openCursorSpending(title), let .openClaudeUsage(title): title
        }
    }

    private static func percent(_ value: Double) -> String { "\(Int(value.rounded()))%" }
}
