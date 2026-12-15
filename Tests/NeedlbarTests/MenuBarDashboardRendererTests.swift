import AppKit
import Foundation
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

@Test func rendererUsesCompactLayoutWhenTheMeasuredBudgetIsSmall() {
    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(),
        configuration: fixtureMonitorConfiguration(),
        availableWidth: 120
    )

    #expect(value.layout == .compact)
    // On a budget this narrow only one module fits, and AI is the last one left out.
    #expect(value.moduleIDs == [.ai])
    #expect(value.title.hasPrefix("AI "))
}

@Test func rendererUsesCompactLayoutWhenAWideCallerBudgetIsCappedConservatively() {
    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(),
        configuration: fixtureMonitorConfiguration(),
        availableWidth: 400
    )

    #expect(value.layout == .compact)
    #expect(value.title.contains("CPU 24%"))
    #expect(value.title.contains("RAM 80%"))
    #expect(value.title.contains("AI"))
}

@Test func rendererFitsEveryPositiveWidthBudgetAndReportsRenderedModules() {
    var configuration = fixtureMonitorConfiguration()
    configuration.visibleModules = Set(MonitorModuleID.allCases)

    for width in [1.0, 80.0, 120.0, 240.0, 300.0] {
        let value = MenuBarDashboardRenderer.render(
            snapshot: fixtureCombinedSnapshot(), configuration: configuration, availableWidth: width
        )
        let measured = Double((value.title as NSString).size(withAttributes: [.font: NSFont.menuFont(ofSize: 0)]).width)
        #expect(measured <= width + 0.01)
        #expect(value.moduleIDs.count <= 3)
        #expect(value.configuredModuleIDs == MonitorModuleID.allCases)
        if width < 22 {
            #expect(value.usesIconFallback)
            #expect(!value.title.contains("+"))
        }
    }
}

@Test func rendererKeepsTypicalCompactDefaultsTogetherAtTheConservativeCap() {
    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(),
        configuration: fixtureMonitorConfiguration(),
        availableWidth: 240
    )

    #expect(value.moduleIDs == [.cpu, .memory, .ai])
    #expect(value.title.contains("CPU 24%"))
    #expect(value.title.contains("RAM 80%"))
    #expect(value.title.contains("AI"))
}

@Test func fableDoesNotChangeAdaptiveMenuTitleOrTooltip() throws {
    var configuration = fixtureMonitorConfiguration()
    configuration.visibleModules = [.ai]
    configuration.ai[.claude] = AIProviderDisplayPreference(isVisible: true, metric: .remaining)
    let baseline = fixtureCombinedSnapshot()
    let claude = try #require(baseline.providers.first(where: { $0.provider == .claude }))
    let fable = try QuotaWindow(
        id: QuotaWindow.claudeFableWeeklyID,
        title: "Fable weekly",
        usedPercent: 100,
        resetsAt: baseline.capturedAt.addingTimeInterval(3600)
    )
    let augmentedClaude = ProviderSnapshot(
        provider: claude.provider,
        usage: claude.usage,
        quota: QuotaSnapshot(windows: (claude.quota?.windows ?? []) + [fable]),
        usageStatus: claude.usageStatus,
        quotaStatus: claude.quotaStatus,
        updatedAt: claude.updatedAt,
        quotaLastSuccessfulAt: claude.quotaLastSuccessfulAt
    )
    let augmented = CombinedUsageSnapshot(
        system: baseline.system,
        providers: baseline.providers.map { $0.provider == .claude ? augmentedClaude : $0 },
        capturedAt: baseline.capturedAt,
        systemAvailability: baseline.systemAvailability
    )

    let before = MenuBarDashboardRenderer.render(snapshot: baseline, configuration: configuration, availableWidth: 240)
    let after = MenuBarDashboardRenderer.render(snapshot: augmented, configuration: configuration, availableWidth: 240)

    #expect(after.title == before.title)
    #expect(after.tooltip == before.tooltip)
    #expect(after.segments == before.segments)
    #expect(after.textCandidates == before.textCandidates)
}

@Test func rendererUsesBillionsAndOverflowForLargeProviderValues() {
    var configuration = fixtureMonitorConfiguration()
    configuration.visibleModules = [.ai]
    configuration.ai[.claude] = AIProviderDisplayPreference(metric: .usage)
    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(tokens: 4_200_000_000),
        configuration: configuration,
        availableWidth: 240
    )

    #expect(value.title.contains("B"))
    #expect(value.tooltip.contains("Claude"))
}

@Test func rendererPreservesConfiguredOrderAndOmitsHiddenModules() {
    var configuration = fixtureMonitorConfiguration()
    configuration.order = [.network, .cpu, .ai, .memory, .disk, .battery]
    configuration.visibleModules = [.network, .ai]

    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(), configuration: configuration, availableWidth: 400
    )

    #expect(value.configuredModuleIDs == [.network, .ai])
    #expect(!value.moduleIDs.isEmpty)
    #expect(value.moduleIDs == Array([.network, .ai].prefix(value.moduleIDs.count)))
    #expect(value.title.hasPrefix("NET"))
    #expect(!value.title.contains("CPU"))
}

@Test func rendererKeepsUnavailableModulesAsStableSlots() {
    var configuration = fixtureMonitorConfiguration()
    configuration.visibleModules = [.cpu, .battery]
    let unavailable = CombinedUsageSnapshot(
        system: nil,
        providers: [],
        capturedAt: Date(timeIntervalSince1970: 10_000),
        systemAvailability: [:]
    )

    let value = MenuBarDashboardRenderer.render(
        snapshot: unavailable, configuration: configuration, availableWidth: 400
    )

    #expect(value.moduleIDs == [.cpu, .battery])
    #expect(value.title.contains("CPU —"))
    #expect(value.title.contains("BAT —"))
}

@Test func rendererUsesEachVisibleAIProviderPreference() throws {
    var configuration = fixtureMonitorConfiguration()
    configuration.visibleModules = [.ai]
    configuration.ai[.claude] = AIProviderDisplayPreference(isVisible: false, metric: .cost)
    configuration.ai[.codex] = AIProviderDisplayPreference(isVisible: true, metric: .remaining)

    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(), configuration: configuration, availableWidth: 400
    )

    #expect(value.moduleIDs == [.ai])
    #expect(!value.title.contains("Claude"))
    #expect(value.title.contains("CX"))
    #expect(value.title.contains("55%"))
}

@Test func rendererDefaultsToRemainingEvenWhenTokenUsageExists() {
    var configuration = fixtureMonitorConfiguration()
    configuration.visibleModules = [.ai]

    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(), configuration: configuration, availableWidth: 400, now: fixtureNow
    )

    #expect(value.title.contains("AI CL 32%"))
    #expect(!value.title.contains("?"))
    #expect(!value.title.contains("1.42M"))
}

@Test func rendererDoesNotFallBackToTokensWhenDefaultRemainingHasNoQuota() {
    var configuration = fixtureMonitorConfiguration()
    configuration.visibleModules = [.ai]

    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(hasQuota: false), configuration: configuration, availableWidth: 400
    )

    #expect(value.title.contains("AI CL —"))
    #expect(!value.title.contains("1.42M"))
}

@Test func typedSegmentsPreserveValuesAndProviderOverflow() {
    let r = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(),
        configuration: fixtureMonitorConfiguration(),
        availableWidth: 240,
        now: fixtureNow
    )

    #expect(r.segments.map(\.moduleID) == [.cpu, .memory, .ai])
    #expect(r.segments.map(\.label) == ["CPU", "RAM", "Claude"])
    #expect(r.segments.map(\.primary.text) == ["24%", "80%", "32%"])
    #expect(r.segments.map(\.primary.isDimmed) == [false, false, false])
    #expect(r.segments[2].providerOverflowCount == 2)
    #expect(r.tooltip.contains("AI Claude 32% · Codex 55%"))
    #expect(r.textCandidates.contains(r.title))
}

@Test func rawNetworkPartsSurviveLegacyWidthFailure() {
    var c = fixtureMonitorConfiguration()
    c.visibleModules = [.network]
    let r = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(), configuration: c, availableWidth: 1
    )

    #expect(r.usesIconFallback)
    #expect(r.segments[0].primary.text == "↑1K")
    #expect(r.segments[0].secondary?.text == "↓2K")
    #expect(r.segments[0].primary.widthSamples == ["↑999B", "↑999.9K", "↑999.9M", "↑999.9G", "↑—"])
}

@Test func unknownProviderRetainsItsSelectedFamily() {
    for metric in [AIProviderDisplayMetric.remaining, .usage, .cost, .connectionStatus] {
        var c = fixtureMonitorConfiguration()
        c.visibleModules = [.ai]
        c.ai[.claude] = .init(metric: metric)
        let fresh = MenuBarDashboardRenderer.render(
            snapshot: fixtureCombinedSnapshot(), configuration: c, availableWidth: 240
        )
        let empty = CombinedUsageSnapshot(
            system: nil, providers: [], capturedAt: .distantPast, systemAvailability: [:]
        )
        let missing = MenuBarDashboardRenderer.render(
            snapshot: empty, configuration: c, availableWidth: 240
        )

        #expect(fresh.segments[0].primary.widthSamples == missing.segments[0].primary.widthSamples)
        #expect(missing.segments[0].primary.text == "—")
        #expect(missing.segments[0].label == "Claude")
    }
}

@Test func staleQuotaDimsTheFigureAndKeepsItsTextAndWidth() {
    let base = fixtureCombinedSnapshot()
    let providers = base.providers.map { p in
        ProviderSnapshot(
            provider: p.provider, usage: p.usage, quota: p.quota,
            usageStatus: .stale(lastSuccessfulAt: base.capturedAt),
            quotaStatus: .stale(lastSuccessfulAt: base.capturedAt), updatedAt: p.updatedAt
        )
    }
    let stale = CombinedUsageSnapshot(
        system: base.system, providers: providers,
        capturedAt: base.capturedAt, systemAvailability: base.systemAvailability
    )
    let c = fixtureMonitorConfiguration()
    let fresh = MenuBarDashboardRenderer.render(
        snapshot: base, configuration: c, availableWidth: 240, now: fixtureNow
    ).segments
    let dimmed = MenuBarDashboardRenderer.render(
        snapshot: stale, configuration: c, availableWidth: 240, now: fixtureNow
    ).segments

    #expect(dimmed.map(\.primary.text) == fresh.map(\.primary.text))
    #expect(dimmed.map(\.primary.widthSamples) == fresh.map(\.primary.widthSamples))
    #expect(fresh.map(\.primary.isDimmed) == [false, false, false])
    #expect(dimmed.map(\.primary.isDimmed) == [false, false, true])
}

@Test func hoverHelpIgnoresLiveSystemFiguresAndKeepsTheQuotaPhrase() throws {
    var configuration = fixtureMonitorConfiguration()
    configuration.visibleModules = [.cpu, .memory, .network, .battery, .ai]
    configuration.ai[.claude] = AIProviderDisplayPreference(isVisible: true, metric: .remaining)
    let first = fixtureCombinedSnapshot()
    let second = try changingSystemFigures(of: first)
    // Old enough that the shown quota reading is last known.
    let now = fixtureNow.addingTimeInterval(21 * 60)

    let before = MenuBarDashboardRenderer.render(
        snapshot: first, configuration: configuration, availableWidth: 240, now: now)
    let after = MenuBarDashboardRenderer.render(
        snapshot: second, configuration: configuration, availableWidth: 240, now: now)

    #expect(before.tooltip != after.tooltip)
    #expect(before.hoverHelp != nil)
    #expect(after.hoverHelp == before.hoverHelp)
    #expect(before.hoverHelp?.contains("CPU") == false)
    #expect(before.hoverHelp?.contains("last known") == true)

    let current = MenuBarDashboardRenderer.render(
        snapshot: first, configuration: configuration, availableWidth: 240, now: fixtureNow)
    #expect(current.hoverHelp == nil)
}

private func changingSystemFigures(of snapshot: CombinedUsageSnapshot) throws -> CombinedUsageSnapshot {
    let system = try #require(snapshot.system)
    let changed = SystemMetricsSnapshot(
        capturedAt: system.capturedAt,
        cpu: .init(totalUsage: MetricPercentage(97), perCoreUsage: [MetricPercentage(97)!]),
        memory: .init(usedBytes: UInt64(9 * 1_024 * 1_024 * 1_024), freeBytes: UInt64(1 * 1_024 * 1_024 * 1_024), swapUsedBytes: 0, pressure: "normal"),
        disks: system.disks,
        network: .init(uploadBytesPerSecond: 7_000_000, downloadBytesPerSecond: 9_000_000, localIPAddresses: ["192.0.2.10"], publicIPAddress: nil),
        battery: .init(level: MetricPercentage(41), isCharging: false, health: MetricPercentage(96)),
        availability: system.availability
    )
    return CombinedUsageSnapshot(
        system: changed,
        providers: snapshot.providers,
        capturedAt: snapshot.capturedAt,
        systemAvailability: snapshot.systemAvailability
    )
}

private func fixtureMonitorConfiguration() -> SystemMonitorConfiguration {
    SystemMonitorConfiguration()
}

/// The time of the fixture's quota reading. Rendering at this time keeps it current.
private let fixtureNow = Date(timeIntervalSince1970: 10_000)

private func fixtureCombinedSnapshot(tokens: UInt64 = 1_420_000, hasQuota: Bool = true) -> CombinedUsageSnapshot {
    let date = Date(timeIntervalSince1970: 10_000)
    let system = SystemMetricsSnapshot(
        capturedAt: date,
        cpu: .init(totalUsage: MetricPercentage(24), perCoreUsage: [MetricPercentage(24)!]),
        memory: .init(usedBytes: UInt64(8 * 1_024 * 1_024 * 1_024), freeBytes: UInt64(2 * 1_024 * 1_024 * 1_024), swapUsedBytes: 0, pressure: "normal"),
        disks: [.init(name: "Macintosh HD", usedBytes: 100, freeBytes: 200, readBytesPerSecond: 10, writeBytesPerSecond: 20)],
        network: .init(uploadBytesPerSecond: 1_000, downloadBytesPerSecond: 2_000, localIPAddresses: ["192.0.2.10"], publicIPAddress: nil),
        battery: .init(level: MetricPercentage(100), isCharging: true, health: MetricPercentage(96)),
        availability: Dictionary(uniqueKeysWithValues: MonitorModuleID.allCases.map {
            ($0, .fresh(capturedAt: date))
        })
    )
    return CombinedUsageSnapshot(
        system: system,
        providers: [
            rendererProviderSnapshot(provider: .claude, usedPercent: 68, tokens: tokens, hasQuota: hasQuota),
            rendererProviderSnapshot(provider: .codex, usedPercent: 45, tokens: 500, hasQuota: hasQuota),
        ],
        capturedAt: date,
        systemAvailability: system.availability
    )
}

private func rendererProviderSnapshot(provider: ProviderID, usedPercent: Double, tokens: UInt64, hasQuota: Bool) -> ProviderSnapshot {
    let period = UsagePeriod(
        inputTokens: tokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
        totalTokens: tokens, estimatedCostUSD: Decimal(string: "7.81")!
    )
    return ProviderSnapshot(
        provider: provider,
        usage: UsageSnapshot(
            inputTokens: tokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
            totalTokens: tokens, estimatedCostUSD: Decimal(string: "7.81")!, today: period,
            last7Days: period, last30Days: period
        ),
        quota: hasQuota
            ? QuotaSnapshot(windows: [try! QuotaWindow(id: "window", title: "Window", usedPercent: usedPercent, resetsAt: nil)])
            : nil,
        usageStatus: .fresh,
        quotaStatus: .fresh,
        updatedAt: fixtureNow,
        quotaLastSuccessfulAt: fixtureNow
    )
}

// MARK: AI keeps its place in a crowded menu bar

private func crowdedConfiguration(providers: Set<ProviderID>) -> SystemMonitorConfiguration {
    var configuration = SystemMonitorConfiguration()
    configuration.visibleModules = Set(MonitorModuleID.allCases)
    for provider in ProviderID.allCases {
        var preference = configuration.ai[provider] ?? .defaults(for: provider)
        preference.menuBarVisible = providers.contains(provider)
        configuration.ai[provider] = preference
    }
    return configuration
}

@Test func aiIsTheLastModuleLeftOutWhenMoreModulesAreOnThanFit() {
    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(),
        configuration: crowdedConfiguration(providers: [.claude]),
        availableWidth: 240,
        now: fixtureNow
    )

    #expect(value.moduleIDs.last == .ai)
    #expect(value.moduleIDs.count == 3)
    #expect(value.title.hasSuffix("+3"))
    #expect(value.configuredModuleIDs == MonitorModuleID.allCases)
    #expect(value.segments.first { $0.moduleID == .ai }?.isKeptWhenCrowded == true)
    #expect(value.segments.filter(\.isKeptWhenCrowded).count == 1)
}

@Test func aPlaceholderAIDoesNotDisplaceARealModule() {
    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(),
        configuration: crowdedConfiguration(providers: []),
        availableWidth: 240,
        now: fixtureNow
    )

    #expect(value.moduleIDs == [.cpu, .memory, .disk])
    #expect(value.segments.contains { $0.isKeptWhenCrowded } == false)
    #expect(value.overflowProviderNames.isEmpty)
}

@Test func theProvidersTheAIColumnNeverShowsAreNamedInOrder() {
    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(),
        configuration: crowdedConfiguration(providers: [.claude, .codex]),
        availableWidth: 240,
        now: fixtureNow
    )
    #expect(value.overflowProviderNames == ["Codex"])

    var withoutAI = crowdedConfiguration(providers: [.claude, .codex])
    withoutAI.visibleModules = [.cpu, .memory]
    let hidden = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(), configuration: withoutAI, availableWidth: 240, now: fixtureNow
    )
    #expect(hidden.overflowProviderNames.isEmpty)
}

@Test func theHoverHelpIsNotChangedByTheOverflowRule() {
    let crowded = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(),
        configuration: crowdedConfiguration(providers: [.claude, .codex]),
        availableWidth: 240,
        now: fixtureNow
    )
    #expect(crowded.hoverHelp == nil)
}

@Test func theTextFallbackKeepsAIAtEveryCountAndCountsTheRest() {
    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(),
        configuration: crowdedConfiguration(providers: [.claude]),
        availableWidth: 240,
        now: fixtureNow
    )

    // Compact then expanded at each count: 3, 2 and 1 modules shown.
    #expect(value.textCandidates.count == 6)
    for (index, omitted) in [3, 3, 4, 4, 5, 5].enumerated() {
        let candidate = value.textCandidates[index]
        #expect(candidate.hasSuffix("+\(omitted)"), "\(candidate)")
        #expect(candidate.contains(index % 2 == 0 ? "CL" : "Claude"), "\(candidate)")
    }
}

@Test @MainActor func anAIColumnWithNoProviderIsNamedAmongTheModulesLeftOut() {
    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(),
        configuration: crowdedConfiguration(providers: []),
        availableWidth: 240,
        now: fixtureNow
    )
    #expect(value.moduleIDs == [.cpu, .memory, .disk])

    let button = NSButton(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
    button.isBordered = false
    let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 240 }, setLength: { _ in })
    presenter.present(value)

    #expect(button.image != nil)
    #expect(button.toolTip == "Not shown: Network, Battery, AI usage")
}
