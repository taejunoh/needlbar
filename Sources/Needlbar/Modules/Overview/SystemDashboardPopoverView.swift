import AppKit
import NeedlbarCore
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
            ForEach(model.presentation.moduleIDs, id: \.self) { module in
                dashboardSection(module)
                if module != model.presentation.moduleIDs.last {
                    Divider().padding(.leading, 18)
                }
            }
        }
        .padding(.vertical, 4)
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
                    firstTitle: "Read", firstValue: .init(model.presentation.disk.read), firstColor: DesignStyle.data,
                    secondTitle: "Write", secondValue: .init(model.presentation.disk.write), secondColor: DesignStyle.dataSecondary,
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
                    firstTitle: "Download", firstValue: .init(model.presentation.network.download), firstColor: DesignStyle.data,
                    secondTitle: "Upload", secondValue: .init(model.presentation.network.upload), secondColor: DesignStyle.dataSecondary,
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
            aiSection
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

    @ViewBuilder
    private var aiSection: some View {
        DashboardSection(title: "AI usage", icon: "sparkles", freshness: nil) {
            if model.presentation.ai.isEmpty {
                Text("No providers selected for the dashboard.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(model.presentation.ai, id: \.provider) { provider in
                providerRow(provider)
            }
        }
    }

    @ViewBuilder
    private func providerRow(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        if provider.showsCompactClaudeQuota {
            compactClaudeQuotaRow(provider)
        } else {
            standardProviderRow(provider)
        }
    }

    /// On its own line, so "View Claude usage" keeps its place and its width.
    /// While automatic checks are off, a neutral caption sits above it and
    /// "Turn on" beside it. The compact Claude row shows these only while
    /// `checkNowOnRow`; otherwise its "Check now" is inside Quota details.
    @ViewBuilder
    private func claudeCheckControls(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        if let prompt = provider.automaticChecksPrompt {
            Text(prompt.caption)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        if let action = provider.checkNowAction {
            HStack(spacing: 12) {
                Button { onClaudeCheckNow() } label: { ClaudeCheckNowButtonLabel(action: action) }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .disabled(action.isInFlight)
                    .accessibilityLabel(action.currentTitle)
                if let prompt = provider.automaticChecksPrompt {
                    Button(prompt.actionTitle) { onClaudeAutomaticChecksTurnOn() }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .accessibilityLabel(prompt.actionTitle)
                }
            }
        }
    }

    private func compactClaudeQuotaRow(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(
                alignment: ProviderTitleRowAlignmentPolicy.swiftUIAlignment,
                spacing: ProviderTitleRowAlignmentPolicy.horizontalSpacing
            ) {
                ProviderBrandIcon(provider: provider.provider, accessibility: .decorative)
                Text(provider.provider.displayName)
                    .fontWeight(.medium)
                    .layoutPriority(1)
                Spacer(minLength: 8)
                DashboardMetricText(value: .init(provider.compactQuotaValue))
                if let action = provider.action {
                    let visibleTitle = Self.compactVisibleActionTitle(for: action)
                    let identityTitle = Self.accessibilityActionTitle(for: action)
                    Button(visibleTitle) {
                        if case .openClaudeUsage = action {
                            performClaudeUsageAction()
                        } else {
                            onProviderAction(provider.provider)
                        }
                    }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .help(identityTitle)
                    .accessibilityLabel(identityTitle)
                }
            }

            claudeFigureLines(provider)

            if provider.checkNowOnRow {
                claudeCheckControls(provider)
            }

            DisclosureGroup(
                isExpanded: Binding(
                    get: { layout.quotaDetailsExpanded },
                    // A closure, not the method itself: Swift 6.0 (Xcode 16.2) crashes compiling that.
                    set: { setQuotaDetailsExpanded($0) }
                )
            ) {
                VStack(alignment: .leading, spacing: 6) {
                    VStack(alignment: .leading, spacing: 3) {
                        if let source = provider.quotaSourceText {
                            Text(source)
                        }
                        if provider.quotaIsLastKnown {
                            Text(provider.quotaLastKnownRemaining.map { "Last known · \($0) remaining" } ?? "Last known")
                        }
                        if provider.quotaUnavailable {
                            Text("Quota unavailable")
                        }
                        if let lastChecked = provider.quotaLastCheckedText {
                            Text("\(provider.quotaObservationLabel) \(lastChecked)")
                        }
                        if let fable = provider.fable {
                            Text(fable.resetCaption)
                            if let checked = fable.lastCheckedText {
                                Text("Fable checked \(checked)")
                            }
                        }
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    claudeDetailActions(provider)
                }
                .padding(.top, 3)
                // Room between the last detail line and the next provider's row.
                .padding(.bottom, 6)
            } label: {
                // The hint belongs to the disclosure alone: on the group it would be
                // spoken again by every line and control inside it.
                Text("Quota details")
                    .accessibilityHint("Shows when quota was checked, when it resets, and more actions.")
                    .disclosureLabelTap { setQuotaDetailsExpanded(!layout.quotaDetailsExpanded) }
            }
            .font(.caption2)
        }
        .accessibilityElement(children: .contain)
    }

    /// The lines between the headline and the controls: the caption, the awaiting
    /// line, a failed open of the usage page, and Fable. Fable shares the caption
    /// line while its state is the caption's and the two fit side by side;
    /// otherwise it keeps a line of its own, below the others.
    @ViewBuilder
    private func claudeFigureLines(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        if let fable = provider.fable, fable.placement == .captionLine {
            ViewThatFits(in: .horizontal) {
                claudeFigureLines(provider, fableOnCaptionLine: fable, fableOnOwnLine: nil)
                // Dropped only for want of room: its state is still the caption's,
                // so the line carries no status words of its own.
                claudeFigureLines(
                    provider, fableOnCaptionLine: nil, fableOnOwnLine: fable, fableSharesCaptionState: true)
            }
        } else {
            claudeFigureLines(provider, fableOnCaptionLine: nil, fableOnOwnLine: provider.fable)
        }
    }

    private func claudeFigureLines(
        _ provider: SystemDashboardPresentation.AIProvider,
        fableOnCaptionLine: SystemDashboardPresentation.FableQuotaDetail?,
        fableOnOwnLine: SystemDashboardPresentation.FableQuotaDetail?,
        fableSharesCaptionState: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                claudeCaption(provider)
                if let status = provider.statusText {
                    if !provider.statusShowsSymbolBesideCaption {
                        // The caption's own symbol leads this line; the dot keeps the
                        // status from running into the reason.
                        Text("·")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    StatusText(status, tone: .needsAttention, showsSymbol: provider.statusShowsSymbolBesideCaption)
                }
                if let fable = fableOnCaptionLine {
                    Spacer(minLength: 8)
                    // No status words and no orange here: on this line Fable's
                    // state is the caption's. VoiceOver is told it in the value.
                    HStack(spacing: 4) {
                        Text("Fable")
                            .foregroundStyle(.secondary)
                        Text(fable.remaining)
                            .fontWeight(.semibold)
                            .monospacedDigit()
                    }
                    .fixedSize()
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityLabel("Fable")
                    .accessibilityValue(fable.captionAccessibilityValue)
                }
            }
            .font(.caption2)
            // With a reading the caption cannot hold the reason, so it has a line of its
            // own; without one the caption is the reason.
            if provider.compactQuotaLabelTone == nil, let reason = provider.quotaFailureReasonText {
                StatusText(reason, tone: .needsAttention)
                    .font(.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let detail = provider.quotaFailureDetailText {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // The plain "Awaiting fresh reading" is already the caption.
            if let awaiting = provider.quotaAwaitingText, awaiting != provider.compactQuotaLabel {
                Text(awaiting)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if let action = provider.action,
               case .openClaudeUsage = action,
               claudeUsageState.showsFailure {
                StatusText(claudeUsageState.failureMessage, tone: .actionFailed)
                    .font(.caption2)
            }

            if let fable = fableOnOwnLine {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    HStack(spacing: 4) {
                        Text("Fable")
                        if !fableSharesCaptionState, let status = fable.compactStatusText {
                            Text("·")
                                .accessibilityHidden(true)
                            StatusText(status, tone: .needsAttention)
                        }
                    }
                    .foregroundStyle(
                        fableSharesCaptionState || fable.statusText == nil ? Color.secondary : Color.statusText(.warning))
                    Spacer(minLength: 8)
                    DashboardMetricText(value: .init("\(fable.remaining) remaining"))
                }
                .font(.caption)
            }
        }
    }

    /// "Quota remaining · 12m ago" with a reading (the absolute time is the tooltip);
    /// without one, the failure reason in the warning style or the plain caption.
    @ViewBuilder
    private func claudeCaption(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        if let tone = provider.compactQuotaLabelTone {
            StatusText(provider.compactQuotaLabel, tone: tone)
                .fixedSize(horizontal: false, vertical: true)
        } else if let age = provider.compactQuotaAgeText {
            Text("\(provider.compactQuotaLabel) · \(age)")
                .foregroundStyle(.secondary)
                .accessibilityLabel(provider.compactQuotaAgeAccessibilityLabel ?? "\(provider.compactQuotaLabel) · \(age)")
                .conditionalHelp(provider.compactQuotaAgeHelp)
        } else {
            Text(provider.compactQuotaLabel)
                .foregroundStyle(.secondary)
        }
    }

    /// The controls inside Quota details: whichever of "Check now" and "View
    /// Claude usage" is not on the row, then the Claude API link. They are outside
    /// the text block so they do not take its secondary colour. A failed open
    /// shows its message directly under the link that failed.
    @ViewBuilder
    private func claudeDetailActions(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        let checkNow = provider.checkNowOnRow ? nil : provider.checkNowAction
        if checkNow != nil || provider.claudeUsageLinkInDetails || provider.apiBillingAction != nil {
            VStack(alignment: .leading, spacing: 4) {
                if checkNow != nil || provider.claudeUsageLinkInDetails {
                    HStack(spacing: 12) {
                        if let checkNow {
                            Button { onClaudeCheckNow() } label: { ClaudeCheckNowButtonLabel(action: checkNow) }
                                .buttonStyle(.borderless)
                                .font(.caption)
                                .disabled(checkNow.isInFlight)
                                .accessibilityLabel(checkNow.currentTitle)
                        }
                        if provider.claudeUsageLinkInDetails {
                            Button("View Claude usage") { performClaudeUsageAction() }
                                .buttonStyle(.borderless)
                                .font(.caption)
                                .accessibilityLabel("View Claude usage")
                        }
                    }
                }
                if provider.claudeUsageLinkInDetails, claudeUsageState.showsFailure {
                    StatusText(claudeUsageState.failureMessage, tone: .actionFailed)
                        .font(.caption2)
                }
                if let action = provider.apiBillingAction {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        // Secondary like the detail lines above; the button is the
                        // only bright thing on this line.
                        Text(action.providerLabel)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        Button("Check balance") { performAPIBillingAction(action) }
                            .buttonStyle(.borderless)
                            .font(.caption)
                            .accessibilityLabel("Check balance in \(action.providerLabel)")
                    }
                    .font(.caption)
                    if billingState.showsFailure(for: action.provider) {
                        StatusText(billingState.failureMessage, tone: .actionFailed)
                            .font(.caption2)
                        Button("Retry") { performAPIBillingAction(action) }
                            .buttonStyle(.borderless)
                            .font(.caption)
                            .accessibilityLabel("Retry opening \(action.providerLabel) billing page")
                    }
                }
            }
        }
    }

    private func standardProviderRow(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(
                alignment: ProviderTitleRowAlignmentPolicy.swiftUIAlignment,
                spacing: ProviderTitleRowAlignmentPolicy.horizontalSpacing
            ) {
                ProviderBrandIcon(provider: provider.provider, accessibility: .decorative)
                Text(provider.provider.displayName)
                    .fontWeight(.medium)
                    .layoutPriority(1)
                Spacer(minLength: 8)
                DashboardMetricText(value: .init(provider.value))
                if let action = provider.action {
                    let progressTitle = provider.loginProgressTitle
                    let visibleTitle = progressTitle ?? Self.visibleActionTitle(for: action)
                    let identityTitle = progressTitle ?? Self.accessibilityActionTitle(for: action)
                    Button(visibleTitle) {
                        if case .openClaudeUsage = action {
                            performClaudeUsageAction()
                        } else {
                            onProviderAction(provider.provider)
                        }
                    }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .disabled(progressTitle != nil)
                        .help(identityTitle)
                        .accessibilityLabel(identityTitle)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(provider.caption)
                    .foregroundStyle(.secondary)
                if let status = provider.statusText {
                    StatusText(status, tone: .needsAttention)
                }
            }
            .font(.caption2)
            if let failure = provider.loginFailureText {
                StatusText(failure, tone: .actionFailed)
                    .font(.caption2)
            }
            if let awaiting = provider.quotaAwaitingText {
                Text(awaiting)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if let source = provider.quotaSourceText {
                Text(source)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if let remaining = provider.quotaLastKnownRemaining {
                Text("Last known · \(remaining) remaining")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if provider.quotaUnavailable {
                Text("Quota unavailable")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if let reason = provider.quotaFailureReasonText {
                Text(reason)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(reason)
            }
            if let lastChecked = provider.quotaLastCheckedText {
                Text("\(provider.quotaObservationLabel) \(lastChecked)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if let action = provider.action,
               case .openClaudeUsage = action,
               claudeUsageState.showsFailure {
                StatusText(claudeUsageState.failureMessage, tone: .actionFailed)
                    .font(.caption2)
            }
            claudeCheckControls(provider)
            if let action = provider.apiBillingAction {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(action.providerLabel)
                    Spacer(minLength: 8)
                    Button("Check balance") { performAPIBillingAction(action) }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .accessibilityLabel("Check balance in \(action.providerLabel)")
                }
                .font(.caption)
                if billingState.showsFailure(for: action.provider) {
                    StatusText(billingState.failureMessage, tone: .actionFailed)
                        .font(.caption2)
                    Button("Retry") { performAPIBillingAction(action) }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .accessibilityLabel("Retry opening \(action.providerLabel) billing page")
                }
            }
            if let fable = provider.fable {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Fable weekly")
                    Spacer(minLength: 8)
                    DashboardMetricText(value: .init("\(fable.remaining) remaining"))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                if let status = fable.statusText {
                    StatusText(
                        "\(fable.isLastKnown ? "Last known · " : "")\(fable.resetCaption) · \(status)",
                        tone: .needsAttention
                    )
                    .font(.caption2)
                } else {
                    Text("\(fable.isLastKnown ? "Last known · " : "")\(fable.resetCaption)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                if let checked = fable.lastCheckedText {
                    Text("Fable last checked \(checked)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .contain)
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

private extension View {
    /// A tooltip only when there is one: `.help("")` still makes an empty tooltip.
    @ViewBuilder
    func conditionalHelp(_ text: String?) -> some View {
        if let text { help(text) } else { self }
    }
}
