import Foundation
import NeedlbarWidgetSupport
import Testing
@testable import NeedlbarCore

// What a fourth provider must not break: saved settings, the widget file in both
// directions, and what is asked about quota. Design: 2026-12-03-gemini-provider-design.md.
// The version 1 export is guarded in SnapshotExporterTests.
@Suite(.timeLimit(.minutes(1)))
struct GeminiProviderTests {
    private static let now = Date(timeIntervalSince1970: 1_800_000_000)
    private static let orderKey = "needlbar.systemMonitor.ai.order"
    private static let orderV2Key = "needlbar.systemMonitor.ai.order.v2"

    // MARK: - Saved settings

    @Test(arguments: [
        (["cursor", "codex", "claude"], ["cursor", "codex", "claude", "gemini"]),
        (["codex", "claude", "cursor"], ["codex", "claude", "cursor", "gemini"]),
        (["gemini", "cursor", "codex", "claude"], ["gemini", "cursor", "codex", "claude"]),
    ])
    func aSavedOrderIsKeptAndGainsGemini(saved: [String], expected: [String]) throws {
        try Self.withDefaults { defaults in
            defaults.set(saved, forKey: "needlbar.systemMonitor.ai.order")
            let configuration = ModuleConfiguration(defaults: defaults)
            #expect(configuration.systemMonitor.aiOrder.map(\.rawValue) == expected)
            #expect(defaults.stringArray(forKey: Self.orderV2Key) == nil, "nothing is written on read")
            // Changing anything else writes the whole configuration back.
            var value = configuration.systemMonitor
            value.localIPEnabled = true
            configuration.setSystemMonitor(value)
            #expect(defaults.stringArray(forKey: Self.orderKey) == expected.filter { $0 != "gemini" })
            #expect(defaults.stringArray(forKey: Self.orderV2Key) == expected)
            #expect(ModuleConfiguration(defaults: defaults).systemMonitor.aiOrder.map(\.rawValue) == expected)
        }
    }

    @Test func theOrderIsSavedWhereAnOlderAppStillReadsIt() throws {
        try Self.withDefaults { defaults in
            let chosen: [ProviderID] = [.gemini, .cursor, .codex, .claude]
            let configuration = ModuleConfiguration(defaults: defaults)
            configuration.setSystemMonitor(SystemMonitorConfiguration(aiOrder: chosen))
            #expect(defaults.stringArray(forKey: Self.orderKey) == ["cursor", "codex", "claude"])
            #expect(defaults.stringArray(forKey: Self.orderV2Key) == ["gemini", "cursor", "codex", "claude"])
            #expect(ModuleConfiguration(defaults: defaults).systemMonitor.aiOrder == chosen)

            let saved = try #require(defaults.stringArray(forKey: Self.orderKey))
            #expect(FrozenAIOrderReader.read(saved) == ["cursor", "codex", "claude"])
        }
    }

    @Test func anOrderChangedInAnOlderAppWinsAndGeminiGoesLast() throws {
        try Self.withDefaults { defaults in
            let configuration = ModuleConfiguration(defaults: defaults)
            configuration.setSystemMonitor(SystemMonitorConfiguration(aiOrder: [.gemini, .cursor, .codex, .claude]))
            defaults.set(["codex", "claude", "cursor"], forKey: Self.orderKey)
            let read = ModuleConfiguration(defaults: defaults).systemMonitor.aiOrder
            #expect(read == [.codex, .claude, .cursor, .gemini])
            #expect(defaults.stringArray(forKey: Self.orderV2Key) == ["gemini", "cursor", "codex", "claude"],
                    "nothing is written on read")
        }
    }

    @Test func aFourEntryLegacyValueWithoutTheNewKeyIsReadUnchanged() throws {
        try Self.withDefaults { defaults in
            defaults.set(["claude", "gemini", "cursor", "codex"], forKey: Self.orderKey)
            #expect(ModuleConfiguration(defaults: defaults).systemMonitor.aiOrder == [.claude, .gemini, .cursor, .codex])
            #expect(defaults.stringArray(forKey: Self.orderV2Key) == nil)
        }
    }

    @Test(arguments: [
        ["gemini", "gemini", "codex", "claude"], ["gemini", "cursor", "codex", "unknown"],
        ["gemini", "cursor", "codex"], ["gemini", "cursor", "codex", "claude", "claude"], [],
    ])
    func aMalformedNewKeyIsIgnoredAndTheLegacyOrderIsUsed(v2: [String]) throws {
        try Self.withDefaults { defaults in
            defaults.set(["cursor", "codex", "claude"], forKey: Self.orderKey)
            defaults.set(v2, forKey: Self.orderV2Key)
            #expect(ModuleConfiguration(defaults: defaults).systemMonitor.aiOrder == [.cursor, .codex, .claude, .gemini])
        }
    }

    @Test func aNewKeyOfTheWrongTypeIsIgnoredAndTheLegacyOrderIsUsed() throws {
        try Self.withDefaults { defaults in
            defaults.set(["cursor", "codex", "claude"], forKey: Self.orderKey)
            for wrong: Any in ["gemini", 7, ["gemini": 1], [1, 2, 3, 4]] {
                defaults.set(wrong, forKey: Self.orderV2Key)
                #expect(ModuleConfiguration(defaults: defaults).systemMonitor.aiOrder == [.cursor, .codex, .claude, .gemini])
            }
        }
    }

    @Test(arguments: [
        ["claude", "codex"], ["claude", "claude", "codex"], ["claude", "codex", "gemini"],
        ["claude", "codex", "cursor", "unknown"], ["cursor", "codex", "claude", "claude"],
        ["cursor", "codex", "claude", "gemini", "unknown"],
    ])
    func anyOtherSavedOrderIsRejected(saved: [String]) throws {
        try Self.withDefaults { defaults in
            defaults.set(saved, forKey: "needlbar.systemMonitor.ai.order")
            #expect(ModuleConfiguration(defaults: defaults).systemMonitor.aiOrder == ProviderID.allCases)
        }
    }

    @Test func settingsSavedBeforeGeminiGiveItItsOwnDefaultsAndKeepTheRest() throws {
        try Self.withDefaults { defaults in
            for provider in ["claude", "codex", "cursor"] {
                let base = "needlbar.systemMonitor.ai.\(provider)"
                defaults.set(true, forKey: "\(base).menuBar.visible")
                defaults.set(false, forKey: "\(base).dashboard.visible")
                defaults.set("cost", forKey: "\(base).metric")
            }
            let configuration = ModuleConfiguration(defaults: defaults)
            func check(_ value: SystemMonitorConfiguration) {
                #expect(value.ai[.gemini] == AIProviderDisplayPreference(
                    isVisible: false, metric: .usage, dashboardVisible: true))
                for provider in [ProviderID.claude, .codex, .cursor] {
                    #expect(value.ai[provider] == AIProviderDisplayPreference(
                        isVisible: true, metric: .cost, dashboardVisible: false))
                }
            }
            check(configuration.systemMonitor)
            configuration.setSystemMonitor(configuration.systemMonitor)
            check(ModuleConfiguration(defaults: defaults).systemMonitor)
        }
    }

    @Test func aChosenGeminiPreferenceIsKept() throws {
        try Self.withDefaults { defaults in
            let configuration = ModuleConfiguration(defaults: defaults)
            var value = configuration.systemMonitor
            let chosen = AIProviderDisplayPreference(isVisible: true, metric: .cost, dashboardVisible: false)
            value.ai[.gemini] = chosen
            configuration.setSystemMonitor(value)
            #expect(ModuleConfiguration(defaults: defaults).systemMonitor.ai[.gemini] == chosen)
        }
    }

    @Test func aConfigurationWithoutAGeminiEntryStillUsesItsDefaults() throws {
        try Self.withDefaults { defaults in
            #expect(SystemMonitorConfiguration().ai[.gemini]?.menuBarVisible == false)
            let configuration = ModuleConfiguration(defaults: defaults)
            configuration.setSystemMonitor(SystemMonitorConfiguration(ai: [:]))
            let value = configuration.systemMonitor
            #expect(value.ai[.gemini]?.menuBarVisible == false)
            #expect(value.ai[.gemini]?.dashboardVisible == true)
            #expect(value.ai[.gemini]?.metric == .usage)
            #expect(value.ai[.codex] == AIProviderDisplayPreference())
        }
    }

    @Test func aConfigurationWithoutGeminiDecodesWithItAtTheEnd() throws {
        let value = try JSONDecoder().decode(
            SystemMonitorConfiguration.self, from: Data(#"{"aiOrder":["cursor","codex","claude"]}"#.utf8))
        #expect(value.aiOrder == [.cursor, .codex, .claude, .gemini])
        #expect(value.ai[.gemini] == AIProviderDisplayPreference.defaults(for: .gemini))
        #expect(value.ai[.gemini]?.menuBarVisible == false)
        #expect(value.ai[.gemini]?.dashboardVisible == true)
        #expect(value.ai[.gemini]?.metric == .usage)
    }

    @Test func aDecodedAIDictionaryWithoutGeminiIsFilledAndTheRestIsKept() throws {
        var source = SystemMonitorConfiguration()
        let chosen = AIProviderDisplayPreference(isVisible: true, metric: .cost, dashboardVisible: false)
        source.ai[.claude] = chosen
        source.ai[.gemini] = nil
        let data = try JSONEncoder().encode(source)
        let value = try JSONDecoder().decode(SystemMonitorConfiguration.self, from: data)
        #expect(value.ai[.gemini] == AIProviderDisplayPreference.defaults(for: .gemini))
        #expect(value.ai[.claude] == chosen)
        #expect(value.ai[.codex] == source.ai[.codex])
        #expect(value.ai[.cursor] == source.ai[.cursor])
        #expect(value.ai.count == ProviderID.allCases.count)
    }

    // MARK: - Widget file

    @Test func anOldWidgetReadsAFileWithGemini() throws {
        let bytes = try WidgetProjection.encode(WidgetProjectionMapper(now: Self.now).map(Self.capture(gemini: 700)))
        #expect(String(decoding: bytes, as: UTF8.self).contains(#""provider":"gemini""#))

        let old = try FrozenWidgetProjection.WidgetProjection.decode(bytes, referenceDate: Self.now)
        #expect(old.schemaVersion == 1)
        #expect(old.usageRows.map(\.provider) == [.claude, .codex, .cursor])
        #expect(old.usageRows.map(\.todayTokens) == [10, 20, 30])
        // The old widget checks this sum against its three rows.
        #expect(old.today.totalTokens == 60)
        #expect(old.today.completeness == .complete)
        #expect(old.quotaRows.map(\.provider) == [.claude, .codex])
    }

    @Test func aNewWidgetReadsAnOldFile() throws {
        let rows = try Self.capture(gemini: nil).providers
        let old = try FrozenWidgetProjection.WidgetProjection(
            quotaRows: [
                .init(provider: .claude, stream: .unavailable, lastSuccessfulAt: nil, headline: nil),
                .init(provider: .codex, stream: .unavailable, lastSuccessfulAt: nil, headline: nil),
            ],
            usageRows: zip([FrozenWidgetProjection.WidgetProvider.claude, .codex, .cursor], rows).map { provider, row in
                .init(
                    provider: provider, stream: .fresh, localDayKey: "2027-01-15", utcOffsetSeconds: 0,
                    lastSuccessfulAt: Self.now, todayTokens: row.usage?.today.totalTokens, todayCostUSD: 1)
            },
            today: .init(completeness: .complete, totalTokens: 60, estimatedCostUSD: 3))
        let bytes = try FrozenWidgetProjection.WidgetProjection.encode(old)

        let new = try WidgetProjection.decode(bytes, referenceDate: Self.now)
        #expect(new.usageRows.map(\.todayTokens) == [10, 20, 30])
        #expect(new.additionalUsageRows == nil)
        #expect(try WidgetProjection.encode(new) == bytes, "a file without Gemini has the old bytes")
    }

    @Test func theMapperPutsGeminiBesideTheThreeRowsAndOnlyWithAUsableFigure() throws {
        let mapper = WidgetProjectionMapper(now: Self.now)
        let without = try mapper.map(Self.capture(gemini: nil))
        #expect(without.additionalUsageRows == nil)

        let with = try mapper.map(Self.capture(gemini: 700))
        let row = try #require(with.additionalUsageRows?.first)
        #expect(with.additionalUsageRows?.count == 1)
        #expect(row.provider == .gemini)
        #expect(row.todayTokens == 700)
        #expect(row.localDayKey == "2027-01-15")
        #expect(with.usageRows == without.usageRows)
        #expect(with.today == without.today)
        #expect(with.quotaRows == without.quotaRows)

        // A bad Gemini figure leaves Gemini out; it never stops the file.
        for capture in [
            try Self.capture(gemini: 700, cost: .nan),
            try Self.capture(gemini: 700, cost: -1),
            try Self.capture(gemini: 700, at: Self.now.addingTimeInterval(60)),
            try Self.capture(gemini: 700, provenDay: false),
        ] {
            #expect(try mapper.map(capture) == without)
        }
    }

    // MARK: - Quota and refresh

    @Test func geminiHasNoQuotaRequestAndNoErrorText() async throws {
        let result = try RustQuotaRepository().refresh(intent: .userInitiated(provider: .gemini))
        #expect(result.snapshots.isEmpty)
        #expect(result.errors.isEmpty)

        let usage = UsageSequence([.success(.init(snapshots: [:], errors: [:]))])
        let quota = FailingQuotaRepository()
        let store = ProviderSnapshotStore()
        let coordinator = RefreshCoordinator(
            usageRepository: usage, quotaRepository: quota, claudeAutomaticRunsAllowed: false, store: store)
        await coordinator.start()
        await pollUntil { if case .error = await store.snapshot(for: .cursor).quotaStatus { true } else { false } }
        #expect(await store.snapshot(for: .gemini).quotaStatus == .unavailable)
        #expect(await coordinator.refreshQuota(afterUserAuthenticationFor: .gemini) == false)
        #expect(quota.intents == [.backgroundAll])
        await coordinator.stop()
    }

    /// No provider error names Gemini, so the app has to notice that its figure stopped coming.
    @Test func aGeminiFigureThatStopsComingIsStaleAndNeverErrorsWithoutOne() async throws {
        let figure = Self.usage(700, cost: 1)
        let failure = BridgeFailure.bridgeFailed([])
        let usage = UsageSequence([
            .failure(failure),
            .success(.init(snapshots: [.claude: figure], errors: [:])),
            .success(.init(snapshots: [.claude: figure, .gemini: figure], errors: [:])),
            .success(.init(snapshots: [.claude: figure], errors: [:])),
        ])
        let store = ProviderSnapshotStore()
        let coordinator = RefreshCoordinator(
            usageRepository: usage, quotaRepository: FailingQuotaRepository(),
            claudeAutomaticRunsAllowed: false, store: store)

        await coordinator.start()
        await pollUntil { if case .error = await store.snapshot(for: .cursor).usageStatus { true } else { false } }
        #expect(await store.snapshot(for: .gemini).usageStatus == .unavailable, "nothing says Antigravity is in use")

        await coordinator.requestUsageRefresh()
        await pollUntil { await store.snapshot(for: .claude).usageStatus == .fresh }
        #expect(await store.snapshot(for: .gemini).usageStatus == .unavailable)

        await coordinator.requestUsageRefresh()
        await pollUntil { await store.snapshot(for: .gemini).usage != nil }
        #expect(await store.snapshot(for: .gemini).usageStatus == .fresh)

        await coordinator.requestUsageRefresh()
        await pollUntil { usage.callCount == 4 }
        await pollUntil { await store.snapshot(for: .gemini).usageStatus != .fresh }
        let kept = await store.snapshot(for: .gemini)
        #expect(kept.usage == figure)
        if case .stale = kept.usageStatus {} else { Issue.record("\(kept.usageStatus)") }
        await coordinator.stop()
    }
}

// MARK: - Fixtures

private extension GeminiProviderTests {
    static func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let name = "GeminiProvider.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        try body(defaults)
    }

    static func usage(_ tokens: UInt64, cost: Decimal) -> UsageSnapshot {
        let period = UsagePeriod(
            inputTokens: tokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
            totalTokens: tokens, estimatedCostUSD: cost)
        return UsageSnapshot(
            inputTokens: tokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
            totalTokens: tokens, estimatedCostUSD: cost, today: period, last7Days: period,
            last7DaysDaily: [.init(date: "2027-01-15", totalTokens: tokens)], last30Days: period)
    }

    /// Claude 10, Codex 20 and Cursor 30 tokens at one dollar each, and Gemini as given.
    static func capture(
        gemini: UInt64?, cost: Decimal = 1, at date: Date = now, provenDay: Bool = true
    ) throws -> WidgetStoreCapture {
        let context = WidgetUsageDayContext(dayKey: "2027-01-15", timeZoneIdentifier: "GMT", utcOffsetSeconds: 0)
        let proof = WidgetUsageDayProvenance(
            startedAt: now, startedContext: context, endedAt: now, endedContext: context)
        func provider(_ id: ProviderID, _ usage: UsageSnapshot?, at date: Date = now, proven: Bool = true) -> WidgetProviderCapture {
            .init(
                provider: id, usage: usage, quota: nil, usageStatus: usage == nil ? .unavailable : .fresh,
                quotaStatus: .unavailable, usageLastSuccessfulAt: usage == nil ? nil : date,
                quotaLastSuccessfulAt: nil, usageDayProvenance: proven ? proof : nil)
        }
        return .init(exportedAt: now, providers: [
            provider(.claude, usage(10, cost: 1)), provider(.codex, usage(20, cost: 1)),
            provider(.cursor, usage(30, cost: 1)),
            provider(.gemini, gemini.map { usage($0, cost: cost) }, at: date, proven: provenDay),
        ])
    }
}

/// A copy of the order rule the last release applies to the legacy key: exactly three raw
/// values, all distinct and all among claude, codex and cursor; anything else is the default.
private enum FrozenAIOrderReader {
    static func read(_ rawValues: [String]?) -> [String] {
        let fallback: [String] = ["claude", "codex", "cursor"]
        guard let rawValues, rawValues.count == 3 else { return fallback }
        let allowed: Set<String> = ["claude", "codex", "cursor"]
        guard Set(rawValues).count == 3, Set(rawValues).isSubset(of: allowed) else { return fallback }
        return rawValues
    }
}

/// Returns each result in turn, then the last one again.
private final class UsageSequence: UsageRepository, @unchecked Sendable {
    private let lock = NSLock()
    private let results: [Result<UsageRefreshResult, BridgeFailure>]
    private var calls = 0

    init(_ results: [Result<UsageRefreshResult, BridgeFailure>]) { self.results = results }

    var callCount: Int { lock.withLock { calls } }

    func refresh() throws -> UsageRefreshResult {
        let index = lock.withLock { () -> Int in
            calls += 1
            return min(calls, results.count) - 1
        }
        return try results[index].get()
    }
}

private final class FailingQuotaRepository: QuotaRepository, @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [QuotaRefreshIntent] = []
    var intents: [QuotaRefreshIntent] { lock.withLock { recorded } }

    func refresh(intent: QuotaRefreshIntent) throws -> QuotaRefreshResult {
        lock.withLock { recorded.append(intent) }
        throw BridgeFailure.bridgeFailed([])
    }
}
