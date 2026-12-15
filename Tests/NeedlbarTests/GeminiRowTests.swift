import AppKit
import Foundation
import SwiftUI
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// What Gemini looks like on screen: usage only, with nothing to sign in to, no quota and
// no link. Design: 2026-12-03-gemini-provider-design.md. Everything is synthetic.
@Suite(.serialized, .mainActorHangGuard)
@MainActor
struct GeminiRowTests {
    private static let now = Date(timeIntervalSince1970: 1_800_000_000)

    private static func gemini(tokens: UInt64?, status: DataStatus? = nil) -> ProviderSnapshot {
        let usage = tokens.map { tokens in
            let period = UsagePeriod(
                inputTokens: tokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
                totalTokens: tokens, estimatedCostUSD: Decimal(string: "1.25")!)
            return UsageSnapshot(
                inputTokens: tokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
                totalTokens: tokens, estimatedCostUSD: Decimal(string: "1.25")!, today: period,
                last7Days: period, last30Days: period)
        }
        return ProviderSnapshot(
            provider: .gemini, usage: usage, quota: nil,
            usageStatus: status ?? (usage == nil ? .unavailable : .fresh), quotaStatus: .unavailable, updatedAt: now)
    }

    private static func combined(_ snapshot: ProviderSnapshot) -> CombinedUsageSnapshot {
        CombinedUsageSnapshot(system: nil, providers: [snapshot], capturedAt: now, systemAvailability: [:])
    }

    private static func row(
        _ snapshot: ProviderSnapshot, metric: AIProviderDisplayMetric? = nil
    ) throws -> SystemDashboardPresentation.AIProvider {
        var configuration = SystemMonitorConfiguration(dashboardVisibleModules: [.ai])
        if let metric { configuration.ai[.gemini]?.metric = metric }
        return try #require(SystemDashboardPresentation(
            snapshot: combined(snapshot), configuration: configuration, now: now
        ).ai.first { $0.provider == .gemini })
    }

    @Test func theDashboardRowShowsTodaysTokensByDefault() throws {
        let row = try Self.row(Self.gemini(tokens: 1_234_567))
        #expect(row.value == "1.23M")
        #expect(row.figure == nil, "a plain row")
        #expect(row.rowCaption == "Tokens today")
        #expect(row.mark == nil)
        #expect(row.action == nil)
        #expect(row.apiBillingAction == nil)
        #expect(row.checkNowAction == nil)
    }

    @Test(arguments: AIProviderDisplayMetric.allCases)
    func aRowWithoutAntigravityRecordsIsQuiet(_ metric: AIProviderDisplayMetric) throws {
        let row = try Self.row(Self.gemini(tokens: nil), metric: metric)
        #expect(row.value == (metric == .connectionStatus ? "Unavailable" : "—"))
        #expect(row.mark == nil)
        #expect(row.action == nil)
        #expect(!row.quotaUnavailable)
        #expect(row.quotaFailureReasonText == nil)
        #expect(row.quotaLastCheckedText == nil)
        #expect(row.quotaAwaitingText == nil)
    }

    @Test func remainingShowsADashAndNoReason() throws {
        let row = try Self.row(Self.gemini(tokens: 10), metric: .remaining)
        #expect(row.value == "—")
        #expect(row.rowCaption == "Quota remaining")
        #expect(row.mark == nil)
        #expect(row.action == nil)
    }

    @Test func theMenuBarLeavesGeminiOutUntilItIsTurnedOn() {
        func render(_ configuration: SystemMonitorConfiguration) -> MenuBarDashboardRenderResult {
            MenuBarDashboardRenderer.render(
                snapshot: Self.combined(Self.gemini(tokens: 1_500)), configuration: configuration,
                availableWidth: 240, now: Self.now)
        }
        var configuration = SystemMonitorConfiguration(visibleModules: [.ai])
        #expect(!render(configuration).tooltip.contains("Gemini"))
        // A configuration without an entry for Gemini uses the same default.
        configuration.ai = [.claude: .init(isVisible: false), .codex: .init(isVisible: false), .cursor: .init(isVisible: false)]
        #expect(render(configuration).tooltip == "AI —")
        #expect(render(configuration).segments.first?.label == "AI")

        configuration.ai[.gemini] = AIProviderDisplayPreference(isVisible: true, metric: .usage)
        let shown = render(configuration)
        #expect(shown.title == "AI GM 1.5K")
        #expect(shown.tooltip == "AI Gemini 1.5K")
        #expect(shown.segments.first?.label == "Gemini")
        #expect(shown.segments.first?.compactLabel == "GM")
    }

    @Test func settingsSaysWhereTheUsageComesFromAndOffersNoButton() throws {
        let name = "GeminiRow.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = QuotaNotificationPreferences(defaults: defaults)
        let settings = SettingsView(
            configuration: ModuleConfiguration(defaults: defaults),
            actions: SettingsActions(),
            notificationPreferences: preferences,
            notificationService: QuotaNotificationService(store: ProviderSnapshotStore(), preferences: preferences),
            openCursorSpending: {})
        let content = settings.settingsDetailContent(page: .provider(.gemini), tab: .constant(.dashboard))
        try AccessibilityHostedView(content, width: 620) { hosted in
            #expect(hosted.staticTexts.contains(
                "Usage from Antigravity, including other models it runs. Remaining quota is not available."),
                "\(hosted.staticTexts)")
            #expect(!hosted.staticTexts.contains("API Billing"))
            let actions = hosted.buttons.filter { $0.contains("Sign in") || $0.contains("Open") || $0.contains("usage") }
            #expect(actions.isEmpty, "\(hosted.buttons)")
        }
    }
}
