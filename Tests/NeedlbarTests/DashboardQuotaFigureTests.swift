import AppKit
import Foundation
import SwiftUI
import Testing
import NeedlbarClaudeStatusLineSupport
@testable import NeedlbarApp
@testable import NeedlbarCore

// The quota words of the dashboard's Claude and Codex rows
// (spec 2026-11-30 "label last-known quota" §6). Everything is synthetic.
@Suite("DashboardQuotaFigure")
@MainActor
struct DashboardQuotaFigureTests {
    private let checkedAt = Date(timeIntervalSince1970: 1_800_000_000)
    private var farReset: Date { checkedAt.addingTimeInterval(3 * 86_400) }

    private func text(_ date: Date) -> String {
        DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .short)
    }

    /// Session 64% and Weekly 80% remaining.
    private func claude(
        sessionReset: Date? = nil,
        weeklyReset: Date? = nil,
        status: DataStatus = .fresh,
        checked: Date? = Date(timeIntervalSince1970: 1_800_000_000),
        statusLine: StatusLineQuotaRecord? = nil,
        windows: [QuotaWindow]? = nil
    ) throws -> ProviderSnapshot {
        let defaultWindows = [
            try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 36, resetsAt: sessionReset ?? farReset),
            try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: weeklyReset ?? farReset),
        ]
        let quota = windows ?? defaultWindows
        return ProviderSnapshot(
            provider: .claude, usage: nil, quota: quota.isEmpty ? nil : QuotaSnapshot(windows: quota),
            usageStatus: .unavailable, quotaStatus: status, updatedAt: checkedAt,
            quotaLastSuccessfulAt: checked, claudeStatusLineQuota: statusLine
        )
    }

    /// Primary 90% and Secondary 70% remaining.
    private func codex(
        primaryReset: Date? = nil,
        secondaryReset: Date? = nil,
        status: DataStatus = .fresh,
        primaryTitle: String = "Primary",
        extra: [QuotaWindow] = []
    ) throws -> ProviderSnapshot {
        ProviderSnapshot(
            provider: .codex, usage: nil,
            quota: QuotaSnapshot(windows: [
                try QuotaWindow(id: "codex.primary", title: primaryTitle, usedPercent: 10, resetsAt: primaryReset ?? farReset),
                try QuotaWindow(id: "codex.secondary", title: "Secondary", usedPercent: 30, resetsAt: secondaryReset ?? farReset),
            ] + extra),
            usageStatus: .unavailable, quotaStatus: status, updatedAt: checkedAt, quotaLastSuccessfulAt: checkedAt
        )
    }

    private func row(
        _ snapshot: ProviderSnapshot,
        metric: AIProviderDisplayMetric = .remaining,
        after seconds: TimeInterval = 60
    ) throws -> SystemDashboardPresentation.AIProvider {
        var configuration = SystemMonitorConfiguration(
            aiOrder: [.claude, .codex, .cursor], dashboardVisibleModules: [.ai])
        configuration.ai[snapshot.provider] = AIProviderDisplayPreference(metric: metric)
        let now = checkedAt.addingTimeInterval(seconds)
        let presentation = SystemDashboardPresentation(
            snapshot: CombinedUsageSnapshot(system: nil, providers: [snapshot], capturedAt: now, systemAvailability: [:]),
            configuration: configuration, now: now)
        return try #require(presentation.ai.first { $0.provider == snapshot.provider })
    }

    // MARK: - Claude

    @Test func aCurrentClaudeFigureKeepsItsRow() throws {
        let row = try row(try claude())
        #expect(row.figure?.text == "64%")
        #expect(row.compactQuotaValue == "64%")
        #expect(row.figure?.isDimmed == false)
        #expect(!row.quotaIsLastKnown)
        #expect(row.quotaLastKnownRemaining == nil)
        #expect(row.quotaAwaitingText == nil)
        #expect(row.quotaSourceText == "Claude usage")
        #expect(row.quotaObservationLabel == "Last checked")
        #expect(row.quotaLastCheckedText == text(checkedAt))
    }

    @Test func aLastKnownClaudeFigureIsLabelledWithItsTime() throws {
        let row = try row(try claude(), after: 21 * 60)
        #expect(row.figure?.text == "64%")
        #expect(row.figure?.isDimmed == true)
        #expect(row.compactQuotaValue == "64%")
        #expect(row.rowCaption.hasPrefix("Last known"))
        #expect(row.quotaIsLastKnown)
        #expect(row.quotaLastKnownRemaining == "64%")
        #expect(row.quotaAwaitingText == nil)
        #expect(row.quotaLastCheckedText == text(checkedAt))
    }

    @Test func aSupersededSessionLeavesTheWeeklyFigureAndNamesWhatIsAwaited() throws {
        let snapshot = try claude(sessionReset: checkedAt.addingTimeInterval(100))
        let current = try row(snapshot, after: 200)
        #expect(current.compactQuotaValue == "80%")
        #expect(current.figure?.isDimmed == false)
        #expect(!current.quotaIsLastKnown)
        #expect(current.quotaAwaitingText == "Session · Awaiting fresh reading")
        #expect(current.quotaLastCheckedText == text(checkedAt))

        let aged = try row(snapshot, after: 21 * 60)
        #expect(aged.compactQuotaValue == "80%")
        #expect(aged.rowCaption.hasPrefix("Last known"))
        #expect(aged.quotaLastKnownRemaining == "80%")
        #expect(aged.quotaAwaitingText == "Session · Awaiting fresh reading")
    }

    @Test func whenEveryClaudeWindowHasResetTheRowAwaitsAFreshReading() throws {
        let row = try row(try claude(status: .stale(lastSuccessfulAt: checkedAt)), after: 4 * 86_400)
        #expect(row.figure?.text == "—")
        #expect(row.figure?.fraction == nil)
        #expect(row.compactQuotaValue == "—")
        #expect(row.rowCaption == "Awaiting fresh reading")
        #expect(row.rowCaptionHelp == nil)
        #expect(!row.quotaIsLastKnown)
        #expect(row.quotaLastKnownRemaining == nil)
        #expect(row.quotaAwaitingText == "Awaiting fresh reading")
        #expect(row.quotaSourceText == "Claude usage")
        #expect(row.quotaObservationLabel == "Last checked")
        #expect(row.quotaLastCheckedText == text(checkedAt))
        #expect(!row.quotaUnavailable)
    }

    @Test func theSupersededReadingCheckedLastIsTheOneDescribed() throws {
        let received = checkedAt.addingTimeInterval(3_600)
        let record = StatusLineQuotaRecord(
            schemaVersion: StatusLineQuotaRecord.currentSchemaVersion, generation: UUID(),
            fiveHour: .init(usedPercent: 50, resetsAt: received.addingTimeInterval(100), receivedAt: received),
            sevenDay: nil)
        let weekly = try QuotaWindow(
            id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: checkedAt.addingTimeInterval(50))
        let row = try row(try claude(statusLine: record, windows: [weekly]), after: 2 * 3_600)
        #expect(row.compactQuotaValue == "—")
        #expect(row.quotaAwaitingText == "Awaiting fresh reading")
        #expect(row.quotaSourceText == "Reported by Claude Code")
        #expect(row.quotaObservationLabel == "Received locally")
        #expect(row.quotaLastCheckedText == text(received))
    }

    @Test func claudesQuotaWordsApplyWhateverItsMetric() throws {
        let row = try row(
            try claude(sessionReset: checkedAt.addingTimeInterval(100)), metric: .usage, after: 21 * 60)
        #expect(row.figure == nil, "another metric is a plain row")
        #expect(row.rowCaption == "Tokens today")
        #expect(row.quotaIsLastKnown)
        #expect(row.quotaLastKnownRemaining == "80%")
        #expect(row.quotaAwaitingText == "Session · Awaiting fresh reading")
        #expect(row.quotaLastCheckedText == text(checkedAt))
    }

    @Test func withNothingSupersededTheClaudeRowSaysWhatThePopoverPresentationSays() throws {
        let statusLine = StatusLineQuotaRecord(
            schemaVersion: StatusLineQuotaRecord.currentSchemaVersion, generation: UUID(),
            fiveHour: .init(usedPercent: 25, resetsAt: farReset, receivedAt: checkedAt.addingTimeInterval(30)),
            sevenDay: .init(usedPercent: 4, resetsAt: farReset, receivedAt: checkedAt.addingTimeInterval(30)))
        let legacy = try QuotaWindow(id: "claude.legacy", title: "Legacy window", usedPercent: 25, resetsAt: nil)
        let fixtures: [(String, ProviderSnapshot, TimeInterval)] = [
            ("current", try claude(), 60),
            ("aged", try claude(), 21 * 60),
            ("restored", try claude(status: .stale(lastSuccessfulAt: checkedAt)), 60),
            ("failed", try claude(status: .error(message: "network", lastSuccessfulAt: checkedAt)), 60),
            ("no time", try claude(checked: nil), 60),
            ("status line", try claude(status: .requiresAuthentication, checked: nil, statusLine: statusLine, windows: []), 60),
            ("old status line", try claude(status: .requiresAuthentication, checked: nil, statusLine: statusLine, windows: []), 3_600),
            ("legacy window", try claude(windows: [legacy]), 60),
            ("nothing", try claude(status: .unavailable, checked: nil, windows: []), 60),
        ]
        for (name, snapshot, seconds) in fixtures {
            let row = try row(snapshot, after: seconds)
            let popover = ProviderPopoverPresentation(snapshot: snapshot, now: checkedAt.addingTimeInterval(seconds))
            #expect(row.compactQuotaValue
                == popover.headlineQuotaRemaining ?? popover.lastKnownQuotaRemaining ?? "—", "\(name)")
            #expect(row.figure?.text == row.compactQuotaValue, "\(name)")
            #expect(row.quotaIsLastKnown == popover.quotaIsLastKnown, "\(name)")
            #expect(row.quotaLastKnownRemaining == popover.lastKnownQuotaRemaining, "\(name)")
            #expect(row.quotaLastCheckedText == popover.quotaLastCheckedText, "\(name)")
            #expect(row.quotaSourceText == popover.quotaSourceText, "\(name)")
            #expect(row.quotaObservationLabel == popover.quotaObservationLabel, "\(name)")
            #expect(row.quotaAwaitingText == nil, "\(name)")
        }
    }

    // MARK: - Codex and Cursor

    @Test func aCurrentCodexRowIsUnchanged() throws {
        let row = try row(try codex())
        #expect(row.figure?.text == "70%")
        #expect(row.rowCaption == "Secondary · resets in 2d", "the lowest window is the figure")
        #expect(row.figure?.isDimmed == false)
        #expect(!row.quotaIsLastKnown)
        #expect(row.quotaLastKnownRemaining == nil)
        #expect(row.quotaAwaitingText == nil)
        #expect(row.quotaLastCheckedText == nil)
        #expect(row.quotaSourceText == nil)
        #expect(row.mark == nil)
    }

    @Test func aKeptCodexValueSaysLastKnownAndWhenItWasChecked() throws {
        // A stale quota is said by the dimmed figure and "Last known": no mark. A failed refresh is an Error.
        let expected: [(DataStatus, RowMark?)] = [
            (.stale(lastSuccessfulAt: checkedAt), nil),
            (.error(message: "Refresh failed.", lastSuccessfulAt: checkedAt), .status("Error")),
        ]
        for (status, mark) in expected {
            let row = try row(try codex(status: status))
            #expect(row.figure?.text == "70%")
            #expect(row.figure?.isDimmed == true)
            #expect(row.rowCaption == "Last known · checked 1m ago")
            #expect(row.quotaIsLastKnown)
            // The row's value already shows the percent, so it is not named again.
            #expect(row.quotaLastKnownRemaining == nil)
            #expect(row.mark == mark)
            #expect(row.quotaObservationLabel == "Last checked")
            #expect(row.quotaLastCheckedText == text(checkedAt))
            #expect(row.quotaSourceText == nil)
            #expect(row.quotaAwaitingText == nil)
        }
    }

    @Test func aSupersededCodexWindowIsAwaitedByItsFixedName() throws {
        let passed = checkedAt.addingTimeInterval(30)
        let one = try row(try codex(secondaryReset: passed))
        #expect(one.figure?.text == "90%")
        #expect(one.figure?.isDimmed == false)
        #expect(one.quotaAwaitingText == "Secondary · Awaiting fresh reading")
        #expect(one.quotaLastCheckedText == nil)

        let providerTitle = try row(try codex(primaryReset: passed, primaryTitle: "Provider text"))
        #expect(providerTitle.figure?.text == "70%")
        #expect(providerTitle.quotaAwaitingText == "Primary · Awaiting fresh reading")

        let unknown = try QuotaWindow(id: "codex.tertiary", title: "Provider text", usedPercent: 99, resetsAt: passed)
        let unnamed = try row(try codex(extra: [unknown]))
        #expect(unnamed.figure?.text == "70%")
        #expect(unnamed.quotaAwaitingText == "Awaiting fresh reading")

        let both = try row(try codex(
            primaryReset: passed, secondaryReset: passed, status: .stale(lastSuccessfulAt: checkedAt)))
        #expect(both.figure?.text == "—")
        #expect(both.rowCaption == "Awaiting fresh reading")
        #expect(!both.quotaIsLastKnown)
        #expect(both.quotaAwaitingText == "Awaiting fresh reading")
        #expect(both.quotaLastCheckedText == text(checkedAt))
    }

    @Test func aCodexRowWithAnotherMetricIsUnchanged() throws {
        let passed = checkedAt.addingTimeInterval(30)
        for metric in [AIProviderDisplayMetric.usage, .cost, .connectionStatus] {
            let row = try row(
                try codex(secondaryReset: passed, status: .stale(lastSuccessfulAt: checkedAt)), metric: metric)
            #expect(row.figure == nil, "another metric is a plain row")
            #expect(!row.rowCaption.hasPrefix("Last known"))
            #expect(row.compactQuotaValue == "70%")
            #expect(!row.quotaIsLastKnown)
            #expect(row.quotaLastKnownRemaining == nil)
            #expect(row.quotaAwaitingText == nil)
            #expect(row.quotaLastCheckedText == nil)
        }
    }

    @Test func cursorGainsNoQuotaWords() throws {
        let cursor = ProviderSnapshot(
            provider: .cursor, usage: nil,
            quota: QuotaSnapshot(windows: [
                try QuotaWindow(id: "cursor.monthly", title: "Monthly", usedPercent: 99, resetsAt: checkedAt.addingTimeInterval(30)),
            ]),
            usageStatus: .unavailable, quotaStatus: .stale(lastSuccessfulAt: checkedAt), updatedAt: checkedAt,
            quotaLastSuccessfulAt: checkedAt)
        let row = try row(cursor)
        #expect(row.value == "—")
        #expect(row.rowCaption == "Quota is in Grok Spending")
        #expect(!row.quotaIsLastKnown)
        #expect(row.quotaAwaitingText == nil)
        #expect(row.quotaLastCheckedText == nil)
    }

    // MARK: - The shared texts and the view

    @Test func anEmptyFigureHasNoWords() {
        let texts = QuotaFigureTexts(provider: .claude, figure: ProviderQuotaFigure(reading: nil, supersededByReset: []))
        #expect(texts == QuotaFigureTexts(provider: .codex, figure: ProviderQuotaFigure(reading: nil, supersededByReset: [])))
        #expect(texts.percent == nil)
        #expect(!texts.isLastKnown)
        #expect(texts.awaitingText == nil)
        #expect(texts.sourceText == nil)
        #expect(texts.observationLabel == "Last checked")
        #expect(texts.lastCheckedText == nil)
    }

    // The open dashboard re-projects at the wall clock, so this fixture is relative to it.
    @Test func theRowsShowTheAwaitingLineAndCodexDoesNotRepeatItsFigure() throws {
        let wallNow = Date()
        let checked = wallNow.addingTimeInterval(-2 * 86_400)
        let passed = wallNow.addingTimeInterval(-86_400)
        let ahead = wallNow.addingTimeInterval(86_400)
        let claude = ProviderSnapshot(
            provider: .claude, usage: nil,
            quota: QuotaSnapshot(windows: [
                try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 36, resetsAt: passed),
                try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: passed),
            ]),
            usageStatus: .unavailable, quotaStatus: .stale(lastSuccessfulAt: checked), updatedAt: checked,
            quotaLastSuccessfulAt: checked)
        let codex = ProviderSnapshot(
            provider: .codex, usage: nil,
            quota: QuotaSnapshot(windows: [
                try QuotaWindow(id: "codex.primary", title: "Primary", usedPercent: 10, resetsAt: ahead),
                try QuotaWindow(id: "codex.secondary", title: "Secondary", usedPercent: 30, resetsAt: passed),
            ]),
            usageStatus: .unavailable, quotaStatus: .stale(lastSuccessfulAt: checked), updatedAt: checked,
            quotaLastSuccessfulAt: checked)
        let model = SystemDashboardModel(
            snapshot: CombinedUsageSnapshot(system: nil, providers: [claude, codex], capturedAt: wallNow, systemAvailability: [:]),
            configuration: SystemMonitorConfiguration(aiOrder: [.claude, .codex, .cursor], dashboardVisibleModules: [.ai]))
        let view = SystemDashboardPopoverView(
            model: model,
            layout: SystemDashboardPopoverLayout(height: 900),
            onShowSettings: {},
            onShowAnalytics: {},
            onProviderAction: { _ in },
            onAPIBillingAction: { _ in false },
            onClaudeUsageAction: { true },
            onClaudeCheckNow: {})

        try AccessibilityHostedView(view, width: 360) { hosted in
            let shown = hosted.staticTexts
            #expect(shown.filter { $0 == "Awaiting fresh reading" }.count == 1, "\(shown)")
            #expect(shown.filter { $0 == "Secondary · Awaiting fresh reading" }.count == 1, "\(shown)")
            // Codex's last-known reading says so in its summary, with a relative age; its
            // figure is not repeated as a line of text.
            let codexSummary = try #require(hosted.items.first { $0.label == "Codex" }, "\(hosted.items)")
            #expect(codexSummary.value == "Last known, 90 percent remaining, checked 2 days ago", "\(codexSummary.value)")
            // A last-known quota no longer shows the orange "Stale" (spec 2026-12-15, section 10).
            #expect(!shown.contains("Stale"), "\(shown)")
            #expect(!hosted.items.contains { $0.value.contains("Stale") || $0.label.contains("Stale") }, "\(hosted.items)")
            #expect(!shown.contains { $0.hasPrefix("Last known ·") }, "\(shown)")
            #expect(!shown.contains { $0.contains("90% remaining") }, "\(shown)")
        }
    }
}
