import AppKit
import Foundation
import SwiftUI
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// The AI zone as it is drawn (spec 2026-12-15, sections 4.2 and 4.5, PR 2): the row heights, the
// column of figures, and the action line. The real view is measured and hosted. Everything is
// synthetic: nothing runs `claude` or opens a page.
@Suite("AIZoneLayout", .serialized, .mainActorHangGuard)
@MainActor
struct AIZoneLayoutTests {
    typealias Rows = AIZoneRowTests

    @MainActor
    final class EdgeBox { var edges: [CGFloat] = [] }

    // MARK: - Fixtures

    /// The AI zone alone, with exactly these providers shown.
    static func model(
        _ shown: [ProviderID],
        claude: ProviderSnapshot? = nil,
        codex: ProviderSnapshot? = nil,
        checksOff: Bool = false,
        inFlight: Bool = false,
        api: Bool = false
    ) throws -> SystemDashboardModel {
        let now = Date()
        var configuration = SystemMonitorConfiguration(
            aiOrder: [.claude, .codex, .gemini, .cursor], dashboardVisibleModules: [.ai])
        for provider in ProviderID.allCases { configuration.ai[provider]?.dashboardVisible = shown.contains(provider) }
        configuration.ai[.gemini]?.metric = .usage
        configuration.ai[.claude]?.apiBillingLinkVisible = api
        configuration.ai[.codex]?.apiBillingLinkVisible = api
        let tokens: UInt64 = 1_280_000
        let period = UsagePeriod(
            inputTokens: tokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0, totalTokens: tokens,
            estimatedCostUSD: 3)
        let usage = UsageSnapshot(
            inputTokens: tokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0, totalTokens: tokens,
            estimatedCostUSD: 3, today: period, last7Days: period, last30Days: period)
        let gemini = ProviderSnapshot(
            provider: .gemini, usage: usage, quota: nil, usageStatus: .fresh, quotaStatus: .unavailable, updatedAt: now)
        let grok = ProviderSnapshot(
            provider: .cursor, usage: nil, quota: nil, usageStatus: .unavailable, quotaStatus: .unavailable, updatedAt: now)
        let providers = [
            try claude ?? Rows.claude(now: now), try codex ?? Rows.codex(now: now), gemini, grok,
        ]
        return SystemDashboardModel(
            snapshot: CombinedUsageSnapshot(system: nil, providers: providers, capturedAt: now, systemAvailability: [:]),
            configuration: configuration, claudeAutomaticChecksOff: checksOff, claudeCheckInFlight: inFlight)
    }

    static func height(_ model: SystemDashboardModel, expanded: Bool = false) throws -> CGFloat {
        let layout = SystemDashboardPopoverLayout(height: SystemDashboardPanelSizing.fallbackHeight)
        layout.quotaDetailsExpanded = expanded
        return try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model, layout: layout))
    }

    /// One row's height: the zone with it, less the empty zone (40) and plus the zone's 4 + 4
    /// padding that the empty zone's 32 pt line stands in for.
    static func rowHeight(
        _ provider: ProviderID, claude: ProviderSnapshot? = nil, codex: ProviderSnapshot? = nil,
        checksOff: Bool = false, inFlight: Bool = false, api: Bool = false, expanded: Bool = false
    ) throws -> CGFloat {
        let empty = try height(model([]))
        let one = try height(
            model([provider], claude: claude, codex: codex, checksOff: checksOff, inFlight: inFlight, api: api),
            expanded: expanded)
        return one - empty + 32
    }

    // MARK: - Heights

    @Test func theNormalRowsAre92And72And54() throws {
        let claudeHeight = try Self.rowHeight(.claude)
        #expect(claudeHeight == 92, "claude \(claudeHeight)")
        #expect(try Self.rowHeight(.codex) == 72)
        #expect(try Self.rowHeight(.gemini) == 54)
    }

    @Test func aPlainRowWithAButtonIs74() throws {
        // Grok has its one button on an action line: 54 + 4 + 16.
        #expect(try Self.rowHeight(.cursor) == 74)
    }

    @Test func theCodexAPILinkAddsAnActionLine() throws {
        #expect(try Self.rowHeight(.codex, api: true) == 92)
    }

    @Test func openDetailsAdd114WithTheAPILineAnd94Without() throws {
        let closed = try Self.rowHeight(.claude, api: true)
        #expect(closed == 92, "closed \(closed)")
        let open = try Self.rowHeight(.claude, api: true, expanded: true)
        #expect(open - closed == 114, "open \(open)")
        let openNoAPI = try Self.rowHeight(.claude, expanded: true)
        #expect(openNoAPI - closed == 94, "openNoAPI \(openNoAPI)")
    }

    @Test func theCheckingIndicatorDoesNotChangeTheRowHeight() throws {
        let idle = try Self.rowHeight(.claude)
        #expect(try Self.rowHeight(.claude, inFlight: true) == idle)
        // And with Check now on the row, where the button alone says "Checking…".
        let off = try Self.rowHeight(.claude, checksOff: true)
        #expect(try Self.rowHeight(.claude, checksOff: true, inFlight: true) == off)
    }

    @Test func fourProvidersWithEveryModuleOnFitTheBudgetAtRest() throws {
        // Claude 92 + Codex 72 + Gemini 54 + Grok 74, with the zone's padding: the AI zone of a
        // four-provider panel. The 680 pt budget for the whole panel is checked in PR 3, when the
        // system zone gets its new height.
        let zone = try Self.height(Self.model([.claude, .codex, .gemini, .cursor]))
            - Self.height(Self.model([])) + 40
        #expect(abs(zone - (92 + 72 + 54 + 74 + 8)) < 0.01, "zone \(zone)")
    }

    // MARK: - Figures and the action line

    @Test func everyFigureEndsAtTheSameX() throws {
        let box = EdgeBox()
        let view = SystemDashboardPopoverView(
            model: try Self.model([.claude, .codex, .gemini, .cursor]),
            layout: SystemDashboardPopoverLayout(height: 900))
            .onPreferenceChange(DashboardFigureEdgeKey.self) { box.edges = $0 }
        try AccessibilityHostedView(view, width: 320) { _ in
            #expect(box.edges.count == 4, "\(box.edges)")
            // 16 pt of side padding: the right edge of the 288 pt content is at 304.
            #expect(box.edges.allSatisfy { abs($0 - 304) < 0.5 }, "\(box.edges)")
        }
    }

    @Test func theLongestActionLineFitsTheContentWidth() throws {
        // "› Quota details, Check now, Turn on, Usage": every control on one line.
        let model = try Self.model(
            [.claude], claude: Rows.claude(age: 7_200, now: Date()), checksOff: true)
        let layout = SystemDashboardPopoverLayout(height: 900)
        try AccessibilityHostedView(SystemDashboardPopoverView(model: model, layout: layout), width: 320) { hosted in
            let usage = try #require(hosted.frame(role: "AXButton", label: "View Claude usage"))
            let disclosure = try #require(hosted.frame(role: "AXDisclosureTriangle", label: "Quota details"))
            let turnOn = try #require(hosted.frame(role: "AXButton", label: "Turn on"))
            let check = try #require(hosted.frame(role: "AXButton", label: "Check now"))
            #expect(usage.maxX <= 304.5, "ends at \(usage.maxX)")
            // One line: the four share a top and are in reading order.
            #expect(abs(usage.minY - disclosure.minY) < 8, "\(usage) \(disclosure)")
            #expect(disclosure.maxX <= check.minX)
            #expect(check.maxX <= turnOn.minX)
            #expect(turnOn.maxX <= usage.minX)
        }
    }

    @Test func theRowButtonsAreSpokenWithTheirFullTitlesNeverUsage() throws {
        let model = try Self.model([.claude], claude: Rows.claude(age: 7_200, now: Date()), checksOff: true)
        try AccessibilityHostedView(
            SystemDashboardPopoverView(model: model, layout: SystemDashboardPopoverLayout(height: 900))
        ) { hosted in
            #expect(hosted.buttons.contains("View Claude usage"), "\(hosted.buttons)")
            #expect(!hosted.buttons.contains("Usage"), "\(hosted.buttons)")
            #expect(hosted.buttons.contains("Turn on"))
            #expect(hosted.buttons.contains("Check now"))
        }
    }

    @Test func aSignInRowHasItsButtonOnTheActionLineAndDisabledWhileItRuns() throws {
        let now = Date()
        let signedOut = try Rows.codex(status: .requiresAuthentication, hasQuota: false, now: now)
        let idle = try Self.model([.codex], codex: signedOut)
        try AccessibilityHostedView(
            SystemDashboardPopoverView(model: idle, layout: SystemDashboardPopoverLayout(height: 900))
        ) { hosted in
            #expect(hosted.isButtonEnabled("Sign in with ChatGPT") == true, "\(hosted.buttons)")
            let summary = try #require(hosted.items.first { $0.label == "Codex" })
            #expect(summary.value == "Sign-in required", "\(summary.value)")
        }
    }

    // MARK: - Quota details

    @Test func theLabelAndTheTriangleOpenTheDetailsThroughOneFunctionThatNotifiesOnce() throws {
        final class Notifications { var count = 0 }
        let notifications = Notifications()
        let model = try Self.model([.claude])
        let layout = SystemDashboardPopoverLayout(height: 900)
        let view = SystemDashboardPopoverView(
            model: model, layout: layout, onQuotaDetailsExpansionChanged: { notifications.count += 1 })
        try AccessibilityHostedView(view, width: 320) { hosted in
            #expect(!layout.quotaDetailsExpanded)
            // The triangle.
            try hosted.press(role: "AXDisclosureTriangle", label: "Quota details")
            #expect(layout.quotaDetailsExpanded)
            #expect(notifications.count == 1, "opening notifies once, not once per path")
            try hosted.press(role: "AXDisclosureTriangle", label: "Quota details")
            #expect(!layout.quotaDetailsExpanded)
            #expect(notifications.count == 2)
        }
    }

    @Test func theDetailWindowsAreOneElementEach() throws {
        let model = try Self.model([.claude])
        let layout = SystemDashboardPopoverLayout(height: 900)
        layout.quotaDetailsExpanded = true
        try AccessibilityHostedView(SystemDashboardPopoverView(model: model, layout: layout)) { hosted in
            let items = hosted.items
            let weeklyIndex = try #require(items.firstIndex { $0.label == "Weekly" }, "\(items)")
            #expect(items[weeklyIndex].role == "AXStaticText")
            #expect(items[weeklyIndex].value.hasPrefix("81 percent remaining, resets in "), "\(items[weeklyIndex].value)")
            var fableCount = 0
            for item in items where item.label == "Fable weekly" { fableCount += 1 }
            #expect(fableCount == 1)
        }
    }

    @Test func theCheckingButtonInDetailsReadsCheckingAndTheRowShowsNoButtonWhileOneRuns() throws {
        let model = try Self.model([.claude], inFlight: true)
        let layout = SystemDashboardPopoverLayout(height: 900)
        layout.quotaDetailsExpanded = true
        try AccessibilityHostedView(SystemDashboardPopoverView(model: model, layout: layout)) { hosted in
            #expect(hosted.buttons.filter { $0 == "Checking…" }.count == 1, "\(hosted.buttons)")
            #expect(!hosted.buttons.contains("Check now"))
            #expect(hosted.isButtonEnabled("Checking…") == false)
            let summary = try #require(hosted.items.first { $0.label == "Claude" })
            #expect(summary.value.hasSuffix(", checking"), "\(summary.value)")
        }
    }
}
