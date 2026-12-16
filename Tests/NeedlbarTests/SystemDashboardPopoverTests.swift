import AppKit
import Foundation
import SwiftUI
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore
import NeedlbarClaudeStatusLineSupport
import NeedlbarWidgetSupport

@Test func dashboardPresentationUsesFactoryDefaultVisibleModules() {
    let configuration = SystemMonitorConfiguration()
    let presentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(),
        configuration: configuration
    )

    #expect(configuration.visibleModules == Set([.cpu, .memory, .ai]))
    #expect(presentation.moduleIDs == [.ai, .cpu, .memory])
    #expect(presentation.cpu.usage == "24%")
    #expect(presentation.memory.usedOfTotal == "7.5 GiB used of 9.3 GiB")
}

@Test @MainActor func dashboardBillingLinkIsVisibleOnlyWhenOptedInAndMeasured() throws {
    var configuration = SystemMonitorConfiguration()
    configuration.ai[.claude]?.apiBillingLinkVisible = true
    let model = SystemDashboardModel(snapshot: dashboardFixtureSnapshot(), configuration: configuration)

    #expect(model.presentation.ai.first { $0.provider == .claude }?.apiBillingAction == .claude)
    #expect(SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(), configuration: .init()
    ).ai.first { $0.provider == .claude }?.apiBillingAction == nil)

    // The Claude API line and its failure are inside Quota details: they are
    // measured with the disclosure open, and closed a failure changes nothing.
    let open = SystemDashboardPopoverLayout(height: SystemDashboardPanelSizing.fallbackHeight)
    open.quotaDetailsExpanded = true
    let normalHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model, layout: open))
    var failedBillingState = DashboardAPIBillingLinkState()
    failedBillingState.recordOpenResult(false, for: .claude)
    let failureHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(
        for: model, layout: open, billingState: failedBillingState
    ))
    #expect(failureHeight > normalHeight)
    let closedHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model))
    let closedFailureHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(
        for: model, billingState: failedBillingState
    ))
    #expect(closedFailureHeight == closedHeight)

    configuration.ai[.claude]?.apiBillingLinkVisible = false
    #expect(SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(), configuration: configuration
    ).ai.first { $0.provider == .claude }?.apiBillingAction == nil)

    configuration.ai[.claude]?.dashboardVisible = false
    #expect(SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(), configuration: configuration
    ).ai.contains { $0.provider == .claude } == false)
}

@Test func billingFailureClearsOnlyAfterSuccess() {
    var state = DashboardAPIBillingLinkState()
    state.recordOpenResult(false, for: .claude)

    #expect(state.showsFailure(for: .claude))
    #expect(state.failureMessage == "Couldn't open billing page. Try again.")

    state.recordOpenResult(true, for: .claude)
    #expect(!state.showsFailure(for: .claude))
}

@Test @MainActor func claudeUsageFailureClearsOnlyAfterSuccessAndResizesTheDashboard() throws {
    let model = SystemDashboardModel(snapshot: dashboardFixtureSnapshot(
        claudeQuotaStatus: .error(message: "untrusted", lastSuccessfulAt: .distantPast),
        claudeQuotaFailureReason: .temporarilyLimited
    ), configuration: .init())
    let normalHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model))
    var state = DashboardClaudeUsageLinkState()
    state.recordOpenResult(false)

    #expect(state.showsFailure)
    #expect(state.failureMessage == "Couldn't open Claude usage. Try again.")
    let failureHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(
        for: model, claudeUsageState: state
    ))
    #expect(failureHeight > normalHeight)

    state.recordOpenResult(true)
    #expect(!state.showsFailure)
}

@Test func dashboardPresentationFiltersConfiguredOrderByVisibleModules() {
    var configuration = SystemMonitorConfiguration()
    configuration.order = [.ai, .network, .cpu, .battery, .memory, .disk]
    configuration.visibleModules = Set([.disk, .ai, .cpu])

    let presentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(),
        configuration: configuration
    )

    #expect(presentation.moduleIDs == [.ai, .cpu, .disk])
}

@Test func dashboardPresentationAllowsEveryModuleToBeTurnedOff() {
    var configuration = SystemMonitorConfiguration()
    configuration.visibleModules = []

    let presentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(),
        configuration: configuration
    )

    #expect(presentation.moduleIDs.isEmpty)
}

@Test func dashboardPresentationIncludesNetworkSpeedAndOptionalIPValues() {
    var configuration = SystemMonitorConfiguration()
    configuration.publicIPEnabled = false
    configuration.localIPEnabled = true
    let presentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(),
        configuration: configuration
    )

    #expect(presentation.network.upload == "1.0 KB/s")
    #expect(presentation.network.download == "2.0 KB/s")
    #expect(presentation.network.primaryLocalAddress == "192.0.2.10")
    #expect(presentation.network.additionalLocalAddresses.isEmpty)
    #expect(presentation.network.publicIPAddress == nil)
}

@Test func dashboardPresentationWithholdsLocalIPUntilItsSeparateOptInIsEnabled() {
    var configuration = SystemMonitorConfiguration()
    configuration.localIPEnabled = false
    var presentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(),
        configuration: configuration
    )

    #expect(presentation.network.primaryLocalAddress == nil)
    #expect(presentation.network.additionalLocalAddresses.isEmpty)

    configuration.localIPEnabled = true
    presentation = SystemDashboardPresentation(snapshot: dashboardFixtureSnapshot(), configuration: configuration)
    #expect(presentation.network.primaryLocalAddress == "192.0.2.10")
}

@Test func dashboardPresentationUsesConfiguredAIDisplayMetric() {
    var configuration = SystemMonitorConfiguration()
    configuration.ai[.claude] = AIProviderDisplayPreference(isVisible: true, metric: .cost)
    configuration.ai[.codex] = AIProviderDisplayPreference(isVisible: true, metric: .remaining)
    let presentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(),
        configuration: configuration
    )

    #expect(presentation.ai.first(where: { $0.provider == .claude })?.value == "$7.81")
    #expect(presentation.ai.first(where: { $0.provider == .codex })?.value == "55%")
}

@Test func dashboardPresentationDefaultsToRemainingEvenWhenTokenUsageExists() {
    let now = Date(timeIntervalSince1970: 10_000)
    let presentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(), configuration: SystemMonitorConfiguration(), now: now
    )

    #expect(presentation.ai.first(where: { $0.provider == .claude })?.figure?.text == "32%")
    #expect(presentation.ai.first(where: { $0.provider == .claude })?.figure?.isDimmed == false)
}

@Test func dashboardPresentationKeepsNonRemainingCaptionsAndNoQuotaPlaceholder() {
    for (metric, caption) in [
        (AIProviderDisplayMetric.usage, "Tokens today"),
        (.cost, "Estimated cost today"),
        (.connectionStatus, "Connection"),
    ] {
        var configuration = SystemMonitorConfiguration()
        configuration.ai[.claude] = AIProviderDisplayPreference(metric: metric)
        let presentation = SystemDashboardPresentation(
            snapshot: dashboardFixtureSnapshot(), configuration: configuration
        )

        #expect(presentation.ai.first(where: { $0.provider == .claude })?.rowCaption == caption)
    }

    let noQuota = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(claudeHasQuota: false),
        configuration: SystemMonitorConfiguration()
    )
    #expect(noQuota.ai.first(where: { $0.provider == .claude })?.value == "—")
}

@Test func dashboardPresentationDoesNotFallBackToTokensWhenDefaultRemainingHasNoQuota() {
    let presentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(claudeHasQuota: false), configuration: SystemMonitorConfiguration()
    )

    #expect(presentation.ai.first(where: { $0.provider == .claude })?.value == "—")
}

@Test func dashboardPresentationUsesBillionsForLargeTokenCounts() {
    var configuration = SystemMonitorConfiguration()
    configuration.ai[.claude] = AIProviderDisplayPreference(metric: .usage)
    let presentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(todayTokens: 1_683_150_000), configuration: configuration
    )

    #expect(presentation.ai.first(where: { $0.provider == .claude })?.value == "1.68B")
}

@Test func dashboardPresentationOffersSafeClaudeUsageActionWithoutChangingOtherProviders() {
    let presentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(
            claudeQuotaStatus: .requiresAuthentication,
            claudeQuotaFailureReason: .quotaAccessUnavailable,
            cursorQuotaStatus: .stale(lastSuccessfulAt: Date(timeIntervalSince1970: 9_999)),
            cursorHasQuota: false
        ),
        configuration: SystemMonitorConfiguration()
    )

    #expect(presentation.ai.first(where: { $0.provider == .claude })?.action == .openClaudeUsage(title: "View Claude usage"))
    #expect(presentation.ai.first(where: { $0.provider == .cursor })?.action == .openCursorSpending(title: "Open Grok Spending"))
    #expect(presentation.ai.first(where: { $0.provider == .codex })?.action == nil)
}

@Test func dashboardProviderActionsUseTheFixedClaudeUsageTitleAndCodexIdentity() {
    let actions: [ProviderAuthenticationAction] = [
        .openClaudeUsage(title: "View Claude usage"),
        .browserLogin(title: "Sign in with ChatGPT"),
        .openCursorSpending(title: "Open Grok Spending"),
    ]

    // What the row's button says: Claude's link is the short "Usage" (VoiceOver says the full
    // title), the others say their full title.
    #expect(zip(actions, [ProviderID.claude, .codex, .cursor]).map { action, provider in
        AIActionLine.visibleTitle(for: action, provider: provider, progressTitle: nil)
    } == ["Usage", "Sign in with ChatGPT", "Open Grok Spending"])
    #expect(actions.map(SystemDashboardPopoverView.accessibilityActionTitle) == [
        "View Claude usage",
        "Sign in with ChatGPT",
        "Open Grok Spending",
    ])
}

@Test func dashboardFableDetailIsSeparateAndUsesQuotaFreshness() throws {
    let reset = Date(timeIntervalSince1970: 20_000)
    let base = try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 68, resetsAt: nil)
    let fable = try QuotaWindow(
        id: QuotaWindow.claudeFableWeeklyID,
        title: "Fable weekly",
        usedPercent: 100,
        resetsAt: reset
    )
    let presentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(claudeQuotaWindows: [base, fable]),
        configuration: SystemMonitorConfiguration(),
        now: Date(timeIntervalSince1970: 10_000)
    )
    let claude = try #require(presentation.ai.first { $0.provider == .claude })

    #expect(claude.figure?.text == "32%")
    #expect(claude.fable?.remaining == "0%")
    // Its reset is a window line under Quota details: the countdown, and the absolute time as help.
    let fableLine = try #require(claude.detailWindows.first { $0.id == QuotaWindow.claudeFableWeeklyID })
    #expect(fableLine.note == "resets in 2h")
    #expect(fableLine.help != nil)
    #expect(claude.fable?.freshness == .fresh)
    #expect(presentation.ai.filter { $0.provider != .claude }.allSatisfy { $0.fable == nil })

    let stale = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(
            claudeQuotaStatus: .stale(lastSuccessfulAt: reset),
            claudeQuotaWindows: [base, fable]
        ),
        configuration: SystemMonitorConfiguration(),
        now: Date(timeIntervalSince1970: 10_000)
    )
    #expect(stale.ai.first { $0.provider == .claude }?.fable?.freshness == .stale)
}

@Test func dashboardFableSuppressesItsSecondaryFailureForSafeClaudeFallbacks() throws {
    let reset = Date(timeIntervalSince1970: 20_000)
    let windows = [
        try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 68, resetsAt: nil),
        try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 100, resetsAt: reset),
    ]
    let cases: [(DataStatus, ClaudeQuotaFailureReason, PresentationFreshness)] = [
        (.error(message: "untrusted", lastSuccessfulAt: .distantPast), .couldNotUpdateQuota, .error),
        (.requiresAuthentication, .quotaAccessUnavailable, .requiresAuthentication),
    ]

    for (status, reason, expectedFreshness) in cases {
        let presentation = SystemDashboardPresentation(
            snapshot: dashboardFixtureSnapshot(
                claudeQuotaStatus: status,
                claudeQuotaFailureReason: reason,
                claudeQuotaWindows: windows
            ),
            configuration: SystemMonitorConfiguration(),
            now: Date(timeIntervalSince1970: 10_000)
        )
        let claude = try #require(presentation.ai.first { $0.provider == .claude })
        let fable = try #require(claude.fable)

        #expect(fable.freshness == expectedFreshness)
        #expect(fable.isLastKnown)
        let fableLine = try #require(claude.detailWindows.first { $0.id == QuotaWindow.claudeFableWeeklyID })
        #expect(fableLine.note == "Last known")
        #expect(fable.statusText == nil)
    }
}

@Test func dashboardFableDetailHandlesMissingAndResetlessWindowsWithoutActions() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let defaultPresentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(), configuration: SystemMonitorConfiguration(), now: now
    )
    let defaultClaude = try #require(defaultPresentation.ai.first { $0.provider == .claude })
    #expect(defaultClaude.fable?.remaining == "—")
    #expect(!defaultClaude.detailWindows.contains { $0.id == QuotaWindow.claudeFableWeeklyID }, "no window to list")
    #expect(defaultClaude.fable?.freshness == .unavailable)
    #expect(defaultClaude.action == nil)

    let fableOnly = try QuotaWindow(
        id: QuotaWindow.claudeFableWeeklyID,
        title: "Fable weekly",
        usedPercent: 25,
        resetsAt: nil
    )
    let resetlessPresentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(claudeQuotaWindows: [fableOnly]),
        configuration: SystemMonitorConfiguration(), now: now
    )
    let resetlessClaude = try #require(resetlessPresentation.ai.first { $0.provider == .claude })
    #expect(resetlessClaude.fable?.remaining == "75%")
    let resetlessLine = try #require(resetlessClaude.detailWindows.first { $0.id == QuotaWindow.claudeFableWeeklyID })
    #expect(resetlessLine.note.isEmpty, "no reset time, no countdown")
    #expect(resetlessLine.help == nil)

    let authenticationRequired = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(
            claudeQuotaStatus: .requiresAuthentication,
            claudeQuotaWindows: [try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 68, resetsAt: nil)]
        ),
        configuration: SystemMonitorConfiguration()
    )
    #expect(authenticationRequired.ai.first { $0.provider == .claude }?.fable?.remaining == "—")
    #expect(authenticationRequired.ai.first { $0.provider == .claude }?.fable?.freshness == .unavailable)

    let noQuotaAuthenticationRequired = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(claudeQuotaStatus: .requiresAuthentication, claudeHasQuota: false),
        configuration: SystemMonitorConfiguration()
    )
    #expect(noQuotaAuthenticationRequired.ai.first { $0.provider == .claude }?.fable?.remaining == "—")
    #expect(noQuotaAuthenticationRequired.ai.first { $0.provider == .claude }?.fable?.freshness == .unavailable)
}

@Test func dashboardFableDetailOnlyAppearsForClaudeRemainingMetric() {
    for metric in [AIProviderDisplayMetric.usage, .cost, .connectionStatus] {
        var configuration = SystemMonitorConfiguration()
        configuration.ai[.claude] = AIProviderDisplayPreference(metric: metric)
        let presentation = SystemDashboardPresentation(
            snapshot: dashboardFixtureSnapshot(), configuration: configuration
        )
        #expect(presentation.ai.first { $0.provider == .claude }?.fable == nil)
    }

    var hiddenClaudeConfiguration = SystemMonitorConfiguration()
    hiddenClaudeConfiguration.ai[.claude] = AIProviderDisplayPreference(isVisible: false, metric: .remaining)
    let hiddenClaude = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(), configuration: hiddenClaudeConfiguration
    )
    #expect(hiddenClaude.ai.contains { $0.provider == .claude } == false)
}

@Test @MainActor func dashboardModelKeepsOnlySixtyFreshSystemSamplesAndSkipsProviderOnlyUpdates() {
    let configuration = SystemMonitorConfiguration()
    let start = Date(timeIntervalSince1970: 10_000)
    let model = SystemDashboardModel(
        snapshot: dashboardFixtureSnapshot(capturedAt: start),
        configuration: configuration
    )

    model.update(
        snapshot: dashboardFixtureSnapshot(capturedAt: start, providerUpdatedAt: start.addingTimeInterval(1)),
        configuration: configuration, claudeAutomaticChecksOff: false, claudeCheckInFlight: false, loginStates: [:]
    )
    #expect(model.history.network.count == 1)

    for second in 1...60 {
        model.update(
            snapshot: dashboardFixtureSnapshot(capturedAt: start.addingTimeInterval(Double(second))),
            configuration: configuration, claudeAutomaticChecksOff: false, claudeCheckInFlight: false, loginStates: [:]
        )
    }

    #expect(model.history.network.count == 60)
    #expect(model.history.network.first?.capturedAt == start.addingTimeInterval(1))
    #expect(model.history.network.last?.uploadBytesPerSecond == 1_000)
    #expect(model.history.network.last?.downloadBytesPerSecond == 2_000)
    #expect(model.history.disk.last?.readBytesPerSecond == 10)
    #expect(model.history.disk.last?.writeBytesPerSecond == 20)
}

@Test @MainActor func dashboardModelRecordsAVisualGapForStaleSystemData() {
    let configuration = SystemMonitorConfiguration()
    let start = Date(timeIntervalSince1970: 10_000)
    let model = SystemDashboardModel(
        snapshot: dashboardFixtureSnapshot(capturedAt: start),
        configuration: configuration
    )

    model.update(
        snapshot: dashboardFixtureSnapshot(
            capturedAt: start.addingTimeInterval(1),
            networkAvailability: .stale(lastSuccessfulAt: start),
            diskAvailability: .stale(lastSuccessfulAt: start)
        ),
        configuration: configuration, claudeAutomaticChecksOff: false, claudeCheckInFlight: false, loginStates: [:]
    )

    #expect(model.history.network.count == 2)
    #expect(model.history.network.last?.uploadBytesPerSecond == nil)
    #expect(model.history.network.last?.downloadBytesPerSecond == nil)
    #expect(model.history.disk.last?.readBytesPerSecond == nil)
    #expect(model.history.disk.last?.writeBytesPerSecond == nil)
}

@Test @MainActor func dashboardNaturalHeightTracksEnabledModulesAndProviders() throws {
    let snapshot = dashboardFixtureSnapshot(
        claudeQuotaWindows: [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 68, resetsAt: nil),
            try QuotaWindow(
                id: QuotaWindow.claudeFableWeeklyID,
                title: "Fable weekly",
                usedPercent: 25,
                resetsAt: Date().addingTimeInterval(86_400)
            ),
        ],
        perCoreUsage: Array(repeating: MetricPercentage(50)!, count: 15)
    )
    var fullConfiguration = SystemMonitorConfiguration()
    fullConfiguration.visibleModules = Set(MonitorModuleID.allCases)
    let fullModel = SystemDashboardModel(snapshot: snapshot, configuration: fullConfiguration)
    #expect(fullModel.presentation.moduleIDs == [.ai, .cpu, .memory, .disk, .network, .battery])
    #expect(fullModel.presentation.ai.map(\.provider) == [.claude, .codex, .cursor, .gemini])
    let claude = try #require(fullModel.presentation.ai.first { $0.provider == .claude })
    let fable = try #require(claude.fable)
    #expect(fable.remaining == "75%")
    let fullHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: fullModel))

    var compactConfiguration = fullConfiguration
    compactConfiguration.visibleModules = Set([.cpu, .memory, .ai])
    compactConfiguration.ai[.codex] = AIProviderDisplayPreference(isVisible: false, metric: .remaining)
    compactConfiguration.ai[.cursor] = AIProviderDisplayPreference(isVisible: false, metric: .remaining)
    let compactModel = SystemDashboardModel(snapshot: snapshot, configuration: compactConfiguration)
    let compactHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: compactModel))

    #expect(fullHeight > 400)
    #expect(compactHeight < fullHeight)
}

@Test func dashboardReadabilityUsesCompactSingletonProviderStatuses() {
    #expect(DashboardReadabilityPolicy.systemStatus(.fresh) == nil)
    #expect(DashboardReadabilityPolicy.systemStatus(.stale) == "Stale")
    #expect(DashboardReadabilityPolicy.systemStatus(.unavailable) == nil)

    #expect(DashboardReadabilityPolicy.providerStatus(usage: .fresh, quota: .fresh) == nil)
    #expect(DashboardReadabilityPolicy.providerStatus(usage: .unavailable, quota: .unavailable) == nil)
    #expect(DashboardReadabilityPolicy.providerStatus(usage: .stale, quota: .fresh) == "Stale")
    #expect(DashboardReadabilityPolicy.providerStatus(usage: .fresh, quota: .error) == "Error")
    #expect(DashboardReadabilityPolicy.providerStatus(usage: .fresh, quota: .requiresAuthentication) == "Sign-in required")
}

@Test func dashboardReadabilityQualifiesTwoAbnormalProviderStreamsWithCompactPhrases() {
    #expect(DashboardReadabilityPolicy.providerStatus(usage: .stale, quota: .error) == "Usage stale · Quota error")
    #expect(DashboardReadabilityPolicy.providerStatus(usage: .error, quota: .requiresAuthentication) == "Usage error · Quota sign-in required")
    #expect(DashboardReadabilityPolicy.providerStatus(usage: .stale, quota: .stale) == "Usage stale · Quota stale")
    #expect(DashboardReadabilityPolicy.providerStatus(usage: .unavailable, quota: .fresh) == nil)
}

@Test func dashboardReadabilityKeepsFullValueForHelpAndAccessibility() {
    let address = "2600:1017:b82b:aeb6:819c:69d2:12ef:1fdd"
    let descriptor = DashboardMetricValue(address, truncation: .middle)

    #expect(descriptor.fullValue == address)
    #expect(descriptor.helpValue == address)
    #expect(descriptor.accessibilityValue == address)
    #expect(descriptor.truncation == .middle)
}

@Test func dashboardReadabilityUsesTailTruncationForOrdinaryText() {
    let descriptor = DashboardMetricValue("Authentication required", truncation: .tail)

    #expect(descriptor.truncation == .tail)
    #expect(descriptor.fullValue == "Authentication required")
}

@Test @MainActor func dashboardVisibleViewUsesMeasuredOrScreenLimitedHeight() throws {
    var configuration = SystemMonitorConfiguration()
    configuration.visibleModules = Set(MonitorModuleID.allCases)
    let model = SystemDashboardModel(
        snapshot: dashboardFixtureSnapshot(
            claudeQuotaWindows: [
                try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 68, resetsAt: nil),
                try QuotaWindow(
                    id: QuotaWindow.claudeFableWeeklyID,
                    title: "Fable weekly",
                    usedPercent: 25,
                    resetsAt: Date(timeIntervalSince1970: 20_000)
                ),
            ]
        ),
        configuration: configuration
    )
    let naturalHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model))
    let tallHeight = SystemDashboardPanelSizing.height(
        naturalContentHeight: naturalHeight,
        visibleScreenHeight: naturalHeight + SystemDashboardPanelSizing.verticalScreenAllowanceInset
    )
    let shortHeight = SystemDashboardPanelSizing.height(
        naturalContentHeight: naturalHeight,
        visibleScreenHeight: 424
    )
    let tall = NSHostingController(
        rootView: SystemDashboardPopoverView(model: model, height: tallHeight)
    )
    let short = NSHostingController(
        rootView: SystemDashboardPopoverView(model: model, height: shortHeight)
    )

    #expect(tall.view.fittingSize == NSSize(width: 320, height: tallHeight))
    #expect(tallHeight == naturalHeight)
    #expect(short.view.fittingSize == NSSize(width: 320, height: 400))
}

@Test @MainActor func dashboardMeasurementAndVisibleHostsUse320PointWidth() {
    let model = SystemDashboardModel(snapshot: dashboardFixtureSnapshot(), configuration: SystemMonitorConfiguration())
    let measuring = NSHostingController(rootView: SystemDashboardPopoverView(measuring: model))
    let visible = NSHostingController(rootView: SystemDashboardPopoverView(model: model, height: 320))
    measuring.view.layoutSubtreeIfNeeded()
    visible.view.layoutSubtreeIfNeeded()
    #expect(measuring.view.fittingSize.width == 320)
    #expect(visible.view.fittingSize == NSSize(width: 320, height: 320))
}

@Test @MainActor func dashboardReadabilityPreservesConfiguredOrderAndIPPrivacy() {
    var configuration = SystemMonitorConfiguration()
    configuration.order = [.ai, .network, .cpu, .battery, .memory, .disk]
    configuration.visibleModules = Set(MonitorModuleID.allCases)
    configuration.localIPEnabled = false
    configuration.publicIPEnabled = false

    let presentation = SystemDashboardPresentation(snapshot: dashboardFixtureSnapshot(), configuration: configuration)

    #expect(presentation.moduleIDs == configuration.order)
    #expect(presentation.network.primaryLocalAddress == nil)
    #expect(presentation.network.additionalLocalAddresses.isEmpty)
    #expect(presentation.network.publicIPAddress == nil)
}

@Test func dashboardReadabilityPreservesSeparateFableSemantics() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let windows = [
        try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 68, resetsAt: nil),
        try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 100, resetsAt: Date(timeIntervalSince1970: 20_000))
    ]
    let presentation = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(claudeQuotaWindows: windows),
        configuration: SystemMonitorConfiguration(), now: now
    )
    let claude = try #require(presentation.ai.first { $0.provider == .claude })

    #expect(claude.value == "32%")
    #expect(claude.fable?.remaining == "0%")
    #expect(presentation.ai.filter { $0.provider != .claude }.allSatisfy { $0.fable == nil })
}

@Test func dashboardRecentClaudeCodeQuotaShowsSourceWhileFableKeepsDirectTimestamp() throws {
    let received = Date(timeIntervalSince1970: 100_000)
    let directAt = received.addingTimeInterval(-3_600)
    let record = StatusLineQuotaRecord(schemaVersion: 1, generation: UUID(),
        fiveHour: .init(usedPercent: 25, resetsAt: received.addingTimeInterval(3_600), receivedAt: received),
        sevenDay: nil)
    let fable = try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 90,
                                resetsAt: received.addingTimeInterval(86_400))
    let presentation = SystemDashboardPresentation(snapshot: dashboardFixtureSnapshot(
        capturedAt: directAt, claudeQuotaStatus: .requiresAuthentication,
        claudeQuotaFailureReason: .quotaAccessUnavailable,
        claudeQuotaWindows: [fable], claudeStatusLineQuota: record),
        configuration: .init(), now: received.addingTimeInterval(60))
    let claude = try #require(presentation.ai.first { $0.provider == .claude })

    #expect(claude.figure?.text == "75%")
    #expect(claude.quotaSourceText == "Reported by Claude Code")
    #expect(claude.quotaLastCheckedText == DateFormatter.localizedString(from: received, dateStyle: .medium, timeStyle: .short))
    #expect(claude.mark == nil)
    #expect(claude.quotaFailureReasonText == nil)
    #expect(claude.fable?.remaining == "10%")
    #expect(claude.fable?.isLastKnown == true)
    #expect(claude.fable?.lastCheckedText == DateFormatter.localizedString(from: directAt, dateStyle: .medium, timeStyle: .short))
    #expect(claude.detailWindows.first { $0.id == QuotaWindow.claudeFableWeeklyID }?.note == "Last known")
}

@Test func dashboardFreshClaudeCodeQuotaKeepsIndependentFableFailureVisible() throws {
    let received = Date(timeIntervalSince1970: 100_000)
    let record = StatusLineQuotaRecord(schemaVersion: 1, generation: UUID(),
        fiveHour: .init(usedPercent: 25, resetsAt: received.addingTimeInterval(3_600), receivedAt: received),
        sevenDay: nil)
    let fable = try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly",
                                usedPercent: 90, resetsAt: received.addingTimeInterval(600))
    let presentation = SystemDashboardPresentation(snapshot: dashboardFixtureSnapshot(
        capturedAt: received.addingTimeInterval(-3_600),
        claudeQuotaStatus: .error(message: "network", lastSuccessfulAt: received.addingTimeInterval(-3_600)),
        claudeQuotaWindows: [fable],
        claudeStatusLineQuota: record
    ), configuration: .init(), now: received.addingTimeInterval(60))
    let claude = try #require(presentation.ai.first { $0.provider == .claude })

    #expect(claude.figure?.text == "75%")
    #expect(claude.fable?.isLastKnown == true)
    #expect(claude.fable?.statusText == "Error")
    #expect(claude.fable?.compactStatusText == "Last known · Error")
}

@Test func dashboardOldClaudeCodeQuotaHasNoCurrentHeadlineAndDoesNotAffectCodex() throws {
    let received = Date(timeIntervalSince1970: 100_000)
    let record = StatusLineQuotaRecord(schemaVersion: 1, generation: UUID(),
        fiveHour: .init(usedPercent: 25, resetsAt: received.addingTimeInterval(3_600), receivedAt: received),
        sevenDay: nil)
    let presentation = SystemDashboardPresentation(snapshot: dashboardFixtureSnapshot(
        claudeQuotaStatus: .requiresAuthentication, claudeHasQuota: false,
        claudeStatusLineQuota: record), configuration: .init(), now: received.addingTimeInterval(20 * 60))
    #expect(presentation.ai.first { $0.provider == .claude }?.value == "—")
    #expect(presentation.ai.first { $0.provider == .claude }?.quotaLastKnownRemaining == "75%")
    #expect(presentation.ai.first { $0.provider == .claude }?.quotaIsLastKnown == true)
    #expect(presentation.ai.first { $0.provider == .codex }?.value == "55%")
    #expect(presentation.ai.first { $0.provider == .claude }?.mark == nil)
}

@Test func dashboardRetainsStaleDirectClaudeValueAsSeparateLastKnownDetail() throws {
    let observed = Date(timeIntervalSince1970: 100_000)
    let session = try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 68,
                                  resetsAt: observed.addingTimeInterval(-1))
    let dashboard = SystemDashboardPresentation(snapshot: dashboardFixtureSnapshot(
        capturedAt: observed, claudeQuotaStatus: .error(message: "network", lastSuccessfulAt: observed),
        claudeQuotaFailureReason: .connectionUnavailable, claudeQuotaWindows: [session]),
        configuration: .init(), now: observed.addingTimeInterval(60))
    let claude = try #require(dashboard.ai.first { $0.provider == .claude })

    #expect(claude.value == "—")
    #expect(claude.quotaLastKnownRemaining == "32%")
    #expect(claude.quotaSourceText == "Claude usage")
    #expect(claude.quotaLastCheckedText == DateFormatter.localizedString(
        from: observed, dateStyle: .medium, timeStyle: .short))
    #expect(claude.compactQuotaValue == "32%")
    #expect(claude.rowCaption.hasPrefix("Last known"))
}

@Test func dashboardCompactClaudeQuotaLabelsFreshMissingAndRetainedValues() throws {
    let now = Date(timeIntervalSince1970: 10_000)
    let fresh = try #require(SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(), configuration: .init(), now: now
    ).ai.first { $0.provider == .claude })
    let missing = try #require(SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(claudeQuotaStatus: .requiresAuthentication, claudeHasQuota: false),
        configuration: .init(), now: now
    ).ai.first { $0.provider == .claude })

    #expect(fresh.compactQuotaValue == "32%")
    #expect(fresh.figure?.isDimmed == false)
    #expect(missing.compactQuotaValue == "—")
    // No reading and no reason: the row says so instead of naming a quota.
    #expect(missing.rowCaption == "No current reading")
    #expect(missing.compactQuotaLabelTone == nil)
    #expect(missing.rowCaptionHelp == nil)
    #expect(fresh.rowCaptionHelp != nil)
}

@Test @MainActor func dashboardClaudeQuotaDisclosureMeasurementKeepsExpansionState() throws {
    let model = SystemDashboardModel(snapshot: dashboardFixtureSnapshot(
        claudeQuotaStatus: .requiresAuthentication,
        claudeQuotaFailureReason: .quotaAccessUnavailable,
        claudeHasQuota: false
    ), configuration: .init())
    let layout = SystemDashboardPopoverLayout(height: 320)
    let collapsedHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model, layout: layout))

    layout.quotaDetailsExpanded = true
    let expandedHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model, layout: layout))
    let remeasuredHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model, layout: layout))

    #expect(expandedHeight > collapsedHeight)
    #expect(remeasuredHeight == expandedHeight)
}

@Test @MainActor func dashboardClaudeCompactFixturePNGIsCapturedOnlyWhenOptedIn() throws {
    guard ProcessInfo.processInfo.environment["NEEDLBAR_CAPTURE_CLAUDE_COMPACT_FIXTURES"] == "1" else { return }

    let now = Date()
    let windows = [
        try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 68, resetsAt: nil),
        try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 90,
                        resetsAt: now.addingTimeInterval(86_400))
    ]
    var configuration = SystemMonitorConfiguration(
        aiOrder: [.claude],
        dashboardVisibleModules: [.ai]
    )
    configuration.ai[.claude]?.apiBillingLinkVisible = true
    let model = SystemDashboardModel(snapshot: dashboardFixtureSnapshot(
        capturedAt: now,
        claudeQuotaStatus: .requiresAuthentication,
        claudeQuotaFailureReason: .quotaAccessUnavailable,
        claudeQuotaWindows: windows
    ), configuration: configuration)
    let outputDirectory = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        .appendingPathComponent("needlbar-claude-compact-qa-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

    let layout = SystemDashboardPopoverLayout(height: SystemDashboardPanelSizing.fallbackHeight)
    let collapsedHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model, layout: layout))
    layout.height = collapsedHeight
    let collapsed = try renderClaudeCompactFixturePNG(model: model, layout: layout)
    try collapsed.write(to: outputDirectory.appendingPathComponent("collapsed.png"), options: .atomic)

    layout.quotaDetailsExpanded = true
    let expandedHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model, layout: layout))
    layout.height = expandedHeight
    let expanded = try renderClaudeCompactFixturePNG(model: model, layout: layout)
    try expanded.write(to: outputDirectory.appendingPathComponent("expanded.png"), options: .atomic)

    #expect(collapsed.count > 64)
    let collapsedBitmap = try #require(NSBitmapImageRep(data: collapsed))
    let expandedBitmap = try #require(NSBitmapImageRep(data: expanded))
    #expect(expandedBitmap.pixelsWide == 320)
    #expect(expandedBitmap.pixelsHigh > collapsedBitmap.pixelsHigh)
    print("Claude compact fixture PNGs: \(outputDirectory.path)")
}

@Test func dashboardPassedFableResetIsNotLabeledFreshDespiteDirectSuccess() throws {
    let now = Date(timeIntervalSince1970: 100_000)
    let fable = try QuotaWindow(id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly",
                                usedPercent: 90, resetsAt: now.addingTimeInterval(-1))
    let dashboard = SystemDashboardPresentation(snapshot: dashboardFixtureSnapshot(
        claudeQuotaStatus: .fresh, claudeQuotaWindows: [fable]), configuration: .init(), now: now)
    let claude = try #require(dashboard.ai.first { $0.provider == .claude })
    let detail = try #require(claude.fable)
    // Its limit reset after it was read, so it is superseded like the other windows: "Fable —" on the
    // row and "Awaiting fresh reading" in the details, never a fresh or last-known percent.
    #expect(detail.remaining == "—")
    #expect(!detail.isLastKnown)
    #expect(detail.freshness == .unavailable)
    #expect(detail.captionAccessibilityValue == "awaiting fresh reading")
    let line = try #require(claude.detailWindows.first { $0.id == QuotaWindow.claudeFableWeeklyID })
    #expect(line.value == "—")
    #expect(line.note == "Awaiting fresh reading")
}

@Test @MainActor func dashboardReadabilityFittingIsStableAcrossLiveNumericChanges() throws {
    let configuration = SystemMonitorConfiguration()
    let first = dashboardFixtureSnapshot(capturedAt: Date(timeIntervalSince1970: 10_000))
    let second = dashboardFixtureSnapshot(capturedAt: Date(timeIntervalSince1970: 10_001), todayTokens: 1_683_150_000)
    let firstModel = SystemDashboardModel(snapshot: first, configuration: configuration)
    let secondModel = SystemDashboardModel(snapshot: second, configuration: configuration)
    let firstHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: firstModel))
    let secondHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: secondModel))
    let firstView = NSHostingController(rootView: SystemDashboardPopoverView(model: firstModel, height: firstHeight))
    let secondView = NSHostingController(rootView: SystemDashboardPopoverView(model: secondModel, height: firstHeight))

    #expect(firstHeight == secondHeight)
    #expect(firstView.view.fittingSize == secondView.view.fittingSize)
}

@Test @MainActor func providerIconKeepsItsFrameAtTheTokenSizeAndItsGapToTheName() {
    #expect(ProviderBrandIcon.iconFrame == CGSize(width: 18, height: 18))
    #expect(DesignTokens.Size.providerIcon == 18)
    #expect(DesignTokens.Spacing.medium == 8, "icon at x 0, name at x 26")
}

@Test @MainActor func dashboardReadabilityKeepsSizeStableAcrossAppearances() throws {
    let model = SystemDashboardModel(snapshot: dashboardFixtureSnapshot(), configuration: SystemMonitorConfiguration())
    let height = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model))
    let light = NSHostingController(rootView: SystemDashboardPopoverView(model: model, height: height))
    let dark = NSHostingController(rootView: SystemDashboardPopoverView(model: model, height: height))
    light.view.appearance = NSAppearance(named: .aqua)
    dark.view.appearance = NSAppearance(named: .darkAqua)

    #expect(light.view.fittingSize == dark.view.fittingSize)
    #expect(light.view.fittingSize.width == 320)
    #expect(dark.view.fittingSize.width == 320)
}

@Test func dashboardReadabilityPreservesUnavailableAndStalePresentation() {
    let stale = SystemDashboardPresentation(
        snapshot: dashboardFixtureSnapshot(
            networkAvailability: .stale(lastSuccessfulAt: Date(timeIntervalSince1970: 9_999)),
            diskAvailability: .stale(lastSuccessfulAt: Date(timeIntervalSince1970: 9_999)),
            claudeQuotaStatus: .requiresAuthentication,
            cursorQuotaStatus: .error(message: "refresh failed", lastSuccessfulAt: nil),
            cursorHasQuota: false
        ),
        configuration: SystemMonitorConfiguration()
    )

    #expect(stale.network.download == "2.0 KB/s")
    #expect(stale.disk.read == "10 B/s")
    #expect(stale.ai.first { $0.provider == .claude }?.value == "—")
    #expect(stale.ai.first { $0.provider == .cursor }?.value == "—")
    #expect(DashboardReadabilityPolicy.systemStatus(stale.network.freshness) == "Stale")
    #expect(DashboardReadabilityPolicy.providerStatus(
        usage: stale.ai.first { $0.provider == .claude }!.usageStatus,
        quota: stale.ai.first { $0.provider == .claude }!.quotaStatus
    ) == "Sign-in required")
}

@Test func dashboardClaudeFallbackSuppressesOnlyTheLegacyQuotaStatus() throws {
    let fallbackCases: [(DataStatus, ClaudeQuotaFailureReason, String)] = [
        (.requiresAuthentication, .quotaAccessUnavailable, "Quota access unavailable"),
        (.error(message: "untrusted", lastSuccessfulAt: .distantPast), .couldNotUpdateQuota, "Could not update quota"),
    ]

    for (status, reason, text) in fallbackCases {
        let presentation = SystemDashboardPresentation(snapshot: dashboardFixtureSnapshot(
            claudeQuotaStatus: status,
            claudeQuotaFailureReason: reason,
            codexQuotaStatus: .requiresAuthentication
        ), configuration: .init())
        let claude = try #require(presentation.ai.first { $0.provider == .claude })
        let codex = try #require(presentation.ai.first { $0.provider == .codex })

        #expect(claude.quotaFailureReasonText == text)
        #expect(claude.mark == nil)
        #expect(codex.mark == .status("Sign-in required"))
    }
}

@Test @MainActor func theDashboardHasTwoZoneHeadingsAndEachSystemRowIsOneElement() throws {
    var configuration = SystemMonitorConfiguration()
    configuration.visibleModules = Set(MonitorModuleID.allCases)
    let perCore = [10.0, 20, 30, 40].map { MetricPercentage($0)! }
    let model = SystemDashboardModel(
        snapshot: dashboardFixtureSnapshot(perCoreUsage: perCore), configuration: configuration)
    let view = SystemDashboardPopoverView(model: model, layout: SystemDashboardPopoverLayout(height: 2_000))
    try AccessibilityHostedView(view) { hosted in
        // "Needlbar", then the two headings that have no visible label (spec section 7).
        let headings = hosted.items.filter { $0.role == "AXHeading" }.map(\.label)
        #expect(headings == ["Needlbar", "AI quota", "System"], "\(headings)")
        // One element per system row, carrying the summary the old cores image carried.
        for title in ["CPU", "RAM", "Disk", "Network", "Battery"] {
            let rows = hosted.items.filter { $0.label == title }
            #expect(rows.count == 1, "\(title): \(rows)")
        }
        let cpu = try #require(hosted.items.first { $0.label == "CPU" })
        #expect(cpu.value == "24 percent. \(PerCoreActivitySummary.value([10, 20, 30, 40]))", "\(cpu)")
        #expect(!hosted.items.contains { $0.label == "CPU cores" })
        #expect(!hosted.items.contains { $0.label.hasPrefix("CPU core ") })
    }
}

private func dashboardFixtureSnapshot(
    capturedAt date: Date = Date(timeIntervalSince1970: 10_000),
    networkAvailability: MetricAvailability? = nil,
    diskAvailability: MetricAvailability? = nil,
    claudeQuotaStatus: DataStatus? = nil,
    claudeQuotaFailureReason: ClaudeQuotaFailureReason? = nil,
    codexQuotaStatus: DataStatus? = nil,
    claudeHasQuota: Bool = true,
    claudeQuotaWindows: [QuotaWindow]? = nil,
    cursorQuotaStatus: DataStatus? = nil,
    cursorHasQuota: Bool = true,
    providerUpdatedAt: Date? = nil,
    perCoreUsage: [MetricPercentage] = [],
    todayTokens: UInt64 = 1_420_000,
    claudeStatusLineQuota: StatusLineQuotaRecord? = nil
) -> CombinedUsageSnapshot {
    let system = SystemMetricsSnapshot(
        capturedAt: date,
        cpu: .init(totalUsage: MetricPercentage(24), perCoreUsage: perCoreUsage),
        memory: .init(usedBytes: 8_000_000_000, freeBytes: 2_000_000_000, swapUsedBytes: 0, pressure: "normal"),
        disks: [.init(name: "Macintosh HD", usedBytes: 100, freeBytes: 200, readBytesPerSecond: 10, writeBytesPerSecond: 20)],
        network: .init(uploadBytesPerSecond: 1_000, downloadBytesPerSecond: 2_000, localIPAddresses: ["192.0.2.10"], publicIPAddress: nil),
        battery: .init(level: MetricPercentage(100), isCharging: true, health: MetricPercentage(96)),
        availability: Dictionary(uniqueKeysWithValues: MonitorModuleID.allCases.map { module in
            let availability: MetricAvailability
            switch module {
            case .network:
                availability = networkAvailability ?? .fresh(capturedAt: date)
            case .disk:
                availability = diskAvailability ?? .fresh(capturedAt: date)
            default:
                availability = .fresh(capturedAt: date)
            }
            return (module, availability)
        })
    )
    let period = UsagePeriod(
        inputTokens: todayTokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
        totalTokens: todayTokens, estimatedCostUSD: Decimal(string: "7.81")!
    )
    let defaultClaudeQuota = QuotaSnapshot(windows: [
        try! QuotaWindow(id: "window", title: "Window", usedPercent: 68, resetsAt: nil)
    ])
    let providers = ProviderID.allCases.map { provider in
        let quota: QuotaSnapshot?
        if provider == .claude {
            quota = claudeHasQuota
                ? QuotaSnapshot(windows: claudeQuotaWindows ?? defaultClaudeQuota.windows)
                : nil
        } else if provider == .cursor && !cursorHasQuota {
            quota = nil
        } else {
            quota = QuotaSnapshot(windows: [
                try! QuotaWindow(id: "window", title: "Window", usedPercent: provider == .codex ? 45 : 68, resetsAt: nil)
            ])
        }
        return ProviderSnapshot(
            provider: provider,
            usage: UsageSnapshot(
                inputTokens: todayTokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
                totalTokens: todayTokens, estimatedCostUSD: Decimal(string: "7.81")!, today: period,
                last7Days: period, last30Days: period
            ),
            quota: quota,
            usageStatus: .fresh,
            quotaStatus: provider == .claude
                ? (claudeQuotaStatus ?? .fresh)
                : provider == .codex
                    ? (codexQuotaStatus ?? .fresh)
                    : provider == .cursor
                        ? (cursorQuotaStatus ?? .fresh)
                        : .fresh,
            updatedAt: providerUpdatedAt ?? date,
            claudeQuotaFailureReason: provider == .claude ? claudeQuotaFailureReason : nil,
            quotaLastSuccessfulAt: provider == .claude && quota != nil
                && (claudeQuotaFailureReason != nil || (claudeQuotaStatus ?? .fresh) == .fresh) ? date : nil,
            claudeStatusLineQuota: provider == .claude ? claudeStatusLineQuota : nil
        )
    }
    return CombinedUsageSnapshot(
        system: system,
        providers: providers,
        capturedAt: date,
        systemAvailability: system.availability
    )
}

@MainActor
private func renderClaudeCompactFixturePNG(
    model: SystemDashboardModel,
    layout: SystemDashboardPopoverLayout
) throws -> Data {
    _ = NSApplication.shared
    let frame = NSRect(x: 0, y: 0, width: 320, height: layout.height)
    let hosted = NSHostingView(rootView: SystemDashboardPopoverView(model: model, layout: layout))
    hosted.frame = frame
    let appearance = try #require(NSAppearance(named: .aqua))
    hosted.appearance = appearance
    let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.appearance = appearance
    window.contentView = hosted
    defer { window.close() }
    window.makeKeyAndOrderFront(nil)
    window.display()
    hosted.layoutSubtreeIfNeeded()

    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(frame.width),
        pixelsHigh: Int(frame.height),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw DashboardFixtureCaptureError.bitmapUnavailable
    }
    hosted.cacheDisplay(in: hosted.bounds, to: bitmap)
    guard let png = bitmap.representation(using: .png, properties: [:]) else {
        throw DashboardFixtureCaptureError.pngUnavailable
    }
    return png
}

private enum DashboardFixtureCaptureError: Error {
    case bitmapUnavailable
    case pngUnavailable
}
