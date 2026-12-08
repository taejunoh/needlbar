import AppKit
import Foundation
import Testing
import NeedlbarClaudeStatusLineSupport
@testable import NeedlbarApp
@testable import NeedlbarCore

// What the menu bar makes of a quota figure that is current, last known or gone
// after a reset (spec 2026-11-30 "label last-known quota" §5). Everything is synthetic.
@Suite("MenuBarLastKnownQuota")
struct MenuBarLastKnownQuotaTests {
    /// 2027-01-15 08:00 UTC.
    private let checkedAt = Date(timeIntervalSince1970: 1_800_000_000)
    private var farReset: Date { checkedAt.addingTimeInterval(3 * 86_400) }
    private let locale = Locale(identifier: "en_GB")
    private let percentSamples = ["100%", "—"]

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }

    /// Session 64% and Weekly 80% remaining.
    private func claude(
        sessionReset: Date? = nil,
        weeklyReset: Date? = nil,
        status: DataStatus = .fresh,
        checked: Date? = Date(timeIntervalSince1970: 1_800_000_000),
        statusLine: StatusLineQuotaRecord? = nil,
        hasQuota: Bool = true
    ) throws -> ProviderSnapshot {
        let windows = [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 36, resetsAt: sessionReset ?? farReset),
            try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: weeklyReset ?? farReset),
        ]
        return ProviderSnapshot(
            provider: .claude, usage: nil, quota: hasQuota ? QuotaSnapshot(windows: windows) : nil,
            usageStatus: .unavailable, quotaStatus: status, updatedAt: checkedAt,
            quotaLastSuccessfulAt: checked, claudeStatusLineQuota: statusLine
        )
    }

    /// Primary 90% and Secondary 70% remaining.
    private func codex(status: DataStatus = .fresh) throws -> ProviderSnapshot {
        ProviderSnapshot(
            provider: .codex, usage: nil,
            quota: QuotaSnapshot(windows: [
                try QuotaWindow(id: "codex.primary", title: "Primary", usedPercent: 10, resetsAt: farReset),
                try QuotaWindow(id: "codex.secondary", title: "Secondary", usedPercent: 30, resetsAt: farReset),
            ]),
            usageStatus: .unavailable, quotaStatus: status, updatedAt: checkedAt, quotaLastSuccessfulAt: checkedAt
        )
    }

    private func render(
        _ providers: [ProviderSnapshot],
        showing shown: [ProviderID] = [.claude],
        metric: AIProviderDisplayMetric = .remaining,
        after seconds: TimeInterval = 60
    ) -> MenuBarDashboardRenderResult {
        var configuration = SystemMonitorConfiguration()
        configuration.visibleModules = [.ai]
        configuration.aiOrder = shown + ProviderID.allCases.filter { !shown.contains($0) }
        for provider in ProviderID.allCases {
            configuration.ai[provider] = AIProviderDisplayPreference(isVisible: shown.contains(provider), metric: metric)
        }
        let now = checkedAt.addingTimeInterval(seconds)
        return MenuBarDashboardRenderer.render(
            snapshot: CombinedUsageSnapshot(system: nil, providers: providers, capturedAt: now, systemAvailability: [:]),
            configuration: configuration, availableWidth: 240, now: now, calendar: calendar, locale: locale
        )
    }

    @Test func aCurrentFigureIsDrawnAtFullStrengthAndNamedPlainly() throws {
        let result = render([try claude()])
        #expect(result.segments.map(\.primary) == [MenuBarDashboardValuePart("64%", samples: percentSamples)])
        #expect(result.textCandidates == ["AI CL 64%", "AI Claude 64%"])
        #expect(result.textCandidates.contains(result.title))
        #expect(result.tooltip == "AI Claude 64%")
    }

    @Test func aLastKnownFigureIsDimmedMarkedInPlainTextAndNamedInTheTooltip() throws {
        let result = render([try claude()], after: 21 * 60)
        #expect(result.segments.map(\.primary)
            == [MenuBarDashboardValuePart("64%", samples: percentSamples, isDimmed: true)])
        #expect(result.textCandidates == ["AI CL 64%?", "AI Claude 64%?"])
        #expect(result.textCandidates.contains(result.title))
        #expect(result.tooltip == "AI Claude 64%, last known, checked 08:00")
    }

    @Test func aRestoredFigureIsLastKnownAtOnce() throws {
        let result = render([try claude(status: .stale(lastSuccessfulAt: checkedAt))])
        #expect(result.segments.first?.primary.isDimmed == true)
        #expect(result.tooltip == "AI Claude 64%, last known, checked 08:00")
    }

    @Test func aLastKnownStatusLineFigureSaysReceived() throws {
        let record = StatusLineQuotaRecord(
            schemaVersion: StatusLineQuotaRecord.currentSchemaVersion, generation: UUID(),
            fiveHour: .init(usedPercent: 36, resetsAt: farReset, receivedAt: checkedAt), sevenDay: nil)
        let result = render(
            [try claude(status: .requiresAuthentication, checked: nil, statusLine: record, hasQuota: false)],
            after: 16 * 60)
        #expect(result.segments.first?.primary.isDimmed == true)
        #expect(result.tooltip == "AI Claude 64%, last known, received 08:00")
    }

    @Test func aLastKnownFigureWithoutATimeSaysOnlyLastKnown() throws {
        let result = render([try claude(checked: nil)])
        #expect(result.segments.first?.primary.isDimmed == true)
        #expect(result.textCandidates == ["AI CL 64%?", "AI Claude 64%?"])
        #expect(result.tooltip == "AI Claude 64%, last known")
    }

    @Test func aFigureFromAnotherDayCarriesItsDateInTheTooltip() throws {
        let result = render([try claude(status: .stale(lastSuccessfulAt: checkedAt))], after: 86_400)
        #expect(result.tooltip.hasPrefix("AI Claude 64%, last known, checked 15/01/2027"))
        #expect(result.tooltip.hasSuffix("08:00"))
    }

    @Test func afterTheSessionResetTheWeeklyFigureShows() throws {
        let snapshot = try claude(sessionReset: checkedAt.addingTimeInterval(100))
        let current = render([snapshot], after: 200)
        #expect(current.segments.map(\.primary) == [MenuBarDashboardValuePart("80%", samples: percentSamples)])
        #expect(current.tooltip == "AI Claude 80%")

        let aged = render([snapshot], after: 21 * 60)
        #expect(aged.segments.map(\.primary)
            == [MenuBarDashboardValuePart("80%", samples: percentSamples, isDimmed: true)])
        #expect(aged.tooltip == "AI Claude 80%, last known, checked 08:00")
    }

    @Test func afterEveryResetTheFigureIsADashAndTheTooltipSaysAwaiting() throws {
        let result = render([try claude(status: .stale(lastSuccessfulAt: checkedAt))], after: 4 * 86_400)
        #expect(result.segments.map(\.primary) == [MenuBarDashboardValuePart("—", samples: percentSamples)])
        #expect(result.textCandidates == ["AI CL —", "AI Claude —"])
        #expect(result.tooltip == "AI Claude —, awaiting fresh reading")
    }

    @Test func withNoReadingAtAllTheTooltipKeepsTheBareDash() throws {
        let result = render([try claude(status: .unavailable, checked: nil, hasQuota: false)])
        #expect(result.segments.map(\.primary) == [MenuBarDashboardValuePart("—", samples: percentSamples)])
        #expect(result.tooltip == "AI Claude —")
        #expect(render([]).tooltip == "AI Claude —")
    }

    @Test func everyShownProviderIsNamedInTheTooltipAndOnlyTheFirstIsDrawn() throws {
        let claudeFirst = render([try claude(), try codex()], showing: [.claude, .codex], after: 21 * 60)
        #expect(claudeFirst.segments.map(\.label) == ["Claude"])
        #expect(claudeFirst.segments.first?.providerOverflowCount == 1)
        #expect(claudeFirst.segments.first?.primary.isDimmed == true)
        #expect(claudeFirst.textCandidates == ["AI CL 64%? +1", "AI Claude 64%? · Codex 70%"])
        #expect(claudeFirst.tooltip == "AI Claude 64%, last known, checked 08:00 · Codex 70%")

        let codexFirst = render(
            [try claude(), try codex(status: .error(message: "Refresh failed.", lastSuccessfulAt: checkedAt))],
            showing: [.codex, .claude])
        #expect(codexFirst.segments.map(\.label) == ["Codex"])
        #expect(codexFirst.segments.map(\.primary)
            == [MenuBarDashboardValuePart("70%", samples: percentSamples, isDimmed: true)])
        #expect(codexFirst.tooltip == "AI Codex 70%, last known, checked 08:00 · Claude 64%")
    }

    @Test func otherMetricsAreNeverDimmedOrMarked() throws {
        let stale = try claude(status: .stale(lastSuccessfulAt: checkedAt))
        for metric in [AIProviderDisplayMetric.usage, .cost, .connectionStatus] {
            let result = render([stale], metric: metric)
            #expect(result.segments.first?.primary.isDimmed == false)
            #expect(!result.title.contains("?"))
            #expect(!result.tooltip.contains("last known"))
        }
    }

    @Test func hoverHelpIsNilWhenEveryShownQuotaIsCurrent() throws {
        #expect(render([try claude()]).hoverHelp == nil)
        #expect(render([try claude(), try codex()], showing: [.claude, .codex]).hoverHelp == nil)
        #expect(render([try claude(status: .unavailable, checked: nil, hasQuota: false)]).hoverHelp == nil)
    }

    @Test func hoverHelpNamesAFigureThatIsLastKnown() throws {
        let result = render([try claude()], after: 21 * 60)
        #expect(result.hoverHelp == "Claude 64%, last known, checked 08:00")
    }

    @Test func hoverHelpNamesAFigureAwaitingAFreshReading() throws {
        let result = render([try claude(status: .stale(lastSuccessfulAt: checkedAt))], after: 4 * 86_400)
        #expect(result.hoverHelp == "Claude —, awaiting fresh reading")
    }

    @Test func hoverHelpLeavesOutCurrentProvidersAndJoinsTheOthersLikeTheTooltip() throws {
        let both = render(
            [try claude(), try codex(status: .stale(lastSuccessfulAt: checkedAt))],
            showing: [.claude, .codex], after: 21 * 60)
        #expect(both.hoverHelp == "Claude 64%, last known, checked 08:00 · Codex 70%, last known, checked 08:00")

        let onlyCodexOld = render(
            [try claude(), try codex(status: .error(message: "Refresh failed.", lastSuccessfulAt: checkedAt))],
            showing: [.codex, .claude])
        #expect(onlyCodexOld.hoverHelp == "Codex 70%, last known, checked 08:00")
    }

    @Test func hoverHelpIsNilForOtherMetrics() throws {
        let stale = try claude(status: .stale(lastSuccessfulAt: checkedAt))
        for metric in [AIProviderDisplayMetric.usage, .cost, .connectionStatus] {
            #expect(render([stale], metric: metric).hoverHelp == nil)
        }
    }
}
