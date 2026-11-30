import AppKit
import Foundation
import SwiftUI
import Testing
import NeedlbarClaudeStatusLineSupport
@testable import NeedlbarApp
@testable import NeedlbarCore

// The Claude row in Settings takes its quota lines from the figure the menu bar and
// the dashboard row use (spec 2026-11-30 "label last-known quota" §7), so the three
// agree. Everything is synthetic.
@Suite("SettingsQuotaFigure")
@MainActor
struct SettingsQuotaFigureTests {
    /// 2027-01-15 08:00 UTC.
    private let checkedAt = Date(timeIntervalSince1970: 1_800_000_000)
    private var farReset: Date { checkedAt.addingTimeInterval(3 * 86_400) }
    private let noFigure = QuotaFigureTexts(
        provider: .claude, figure: ProviderQuotaFigure(reading: nil, supersededByReset: []))

    private func text(_ date: Date) -> String {
        DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .short)
    }

    /// Session 64% and Weekly 80% remaining.
    private func claude(
        sessionReset: Date? = nil,
        status: DataStatus = .fresh,
        checked: Date? = Date(timeIntervalSince1970: 1_800_000_000)
    ) throws -> ProviderSnapshot {
        ProviderSnapshot(
            provider: .claude, usage: nil,
            quota: QuotaSnapshot(windows: [
                try QuotaWindow(id: "claude.session", title: "Session", usedPercent: 36, resetsAt: sessionReset ?? farReset),
                try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 20, resetsAt: farReset),
            ]),
            usageStatus: .fresh, quotaStatus: status, updatedAt: checkedAt, quotaLastSuccessfulAt: checked
        )
    }

    /// A current Session at 80% from the status line, a minute old, beside a
    /// last-known Weekly at 30% from a direct reading an hour old. Read it at `mixedNow`.
    private func mixed() throws -> ProviderSnapshot {
        let record = StatusLineQuotaRecord(
            schemaVersion: StatusLineQuotaRecord.currentSchemaVersion, generation: UUID(),
            fiveHour: .init(
                usedPercent: 20, resetsAt: mixedNow.addingTimeInterval(3_600), receivedAt: mixedNow.addingTimeInterval(-60)),
            sevenDay: nil)
        return ProviderSnapshot(
            provider: .claude, usage: nil,
            quota: QuotaSnapshot(windows: [
                try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 70, resetsAt: farReset),
            ]),
            usageStatus: .fresh, quotaStatus: .fresh, updatedAt: checkedAt,
            quotaLastSuccessfulAt: checkedAt, claudeStatusLineQuota: record
        )
    }

    private var mixedNow: Date { checkedAt.addingTimeInterval(3_600) }

    private func combined(_ snapshot: ProviderSnapshot, at now: Date) -> CombinedUsageSnapshot {
        CombinedUsageSnapshot(system: nil, providers: [snapshot], capturedAt: now, systemAvailability: [:])
    }

    private func dashboardRow(_ snapshot: ProviderSnapshot, at now: Date) throws -> SystemDashboardPresentation.AIProvider {
        let presentation = SystemDashboardPresentation(
            snapshot: combined(snapshot, at: now),
            configuration: SystemMonitorConfiguration(aiOrder: [.claude, .codex, .cursor], dashboardVisibleModules: [.ai]),
            now: now)
        return try #require(presentation.ai.first { $0.provider == .claude })
    }

    /// The plain texts of the Settings Claude row, in order.
    private func settingsRowTexts(_ snapshot: ProviderSnapshot, at now: Date) throws -> [String] {
        let name = "SettingsQuotaFigure.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = QuotaNotificationPreferences(defaults: defaults)
        let row = SettingsView(
            configuration: ModuleConfiguration(defaults: defaults),
            actions: SettingsActions(),
            notificationPreferences: preferences,
            notificationService: QuotaNotificationService(store: ProviderSnapshotStore(), preferences: preferences),
            openCursorSpending: {},
            claudeQuotaPresentation: SettingsClaudeQuotaPresentation(snapshot: combined(snapshot, at: now), now: now)
        ).claudeUsageRowContent
        var texts: [String] = []
        try AccessibilityHostedView(row, width: 520) { hosted in texts = hosted.staticTexts }
        return texts
    }

    // MARK: - The model

    @Test func theFigureFollowsInitUpdateAndReproject() throws {
        let snapshot = try claude(sessionReset: checkedAt.addingTimeInterval(100))
        let model = SettingsClaudeQuotaPresentation(
            snapshot: combined(snapshot, at: checkedAt), now: checkedAt.addingTimeInterval(60))
        #expect(model.figure.percent == "64%")
        #expect(!model.figure.isLastKnown)
        #expect(model.figure.awaitingText == nil)
        #expect(model.figure.sourceText == "Claude usage")
        #expect(model.figure.observationLabel == "Last checked")
        #expect(model.figure.lastCheckedText == text(checkedAt))

        model.reproject(at: checkedAt.addingTimeInterval(200))
        #expect(model.figure.percent == "80%")
        #expect(!model.figure.isLastKnown)
        #expect(model.figure.awaitingText == "Session · Awaiting fresh reading")

        model.reproject(at: checkedAt.addingTimeInterval(21 * 60))
        #expect(model.figure.percent == "80%")
        #expect(model.figure.isLastKnown)

        let later = checkedAt.addingTimeInterval(4 * 86_400)
        let restored = try claude(status: .stale(lastSuccessfulAt: checkedAt))
        model.update(snapshot: combined(restored, at: later), now: later)
        #expect(model.figure.percent == nil)
        #expect(!model.figure.isLastKnown)
        #expect(model.figure.awaitingText == "Awaiting fresh reading")
        #expect(model.figure.sourceText == "Claude usage")
        #expect(model.figure.lastCheckedText == text(checkedAt))
        // `value` is still the popover presentation and keeps its own rule.
        #expect(model.value == ProviderPopoverPresentation(snapshot: restored, now: later))
        #expect(model.value.lastKnownQuotaRemaining == "64%")

        model.update(
            snapshot: CombinedUsageSnapshot(system: nil, providers: [], capturedAt: later, systemAvailability: [:]),
            now: later)
        #expect(model.figure == noFigure)
        #expect(SettingsClaudeQuotaPresentation().figure == noFigure)
    }

    @Test func settingsAndTheDashboardRowSayTheSameThing() throws {
        let fixtures: [(String, ProviderSnapshot, Date)] = [
            ("current", try claude(), checkedAt.addingTimeInterval(60)),
            ("aged", try claude(), checkedAt.addingTimeInterval(21 * 60)),
            ("restored", try claude(status: .stale(lastSuccessfulAt: checkedAt)), checkedAt.addingTimeInterval(60)),
            ("no time", try claude(checked: nil), checkedAt.addingTimeInterval(60)),
            ("session reset", try claude(sessionReset: checkedAt.addingTimeInterval(100)), checkedAt.addingTimeInterval(200)),
            ("every reset", try claude(status: .stale(lastSuccessfulAt: checkedAt)), checkedAt.addingTimeInterval(4 * 86_400)),
            ("mixed", try mixed(), mixedNow),
        ]
        for (name, snapshot, now) in fixtures {
            let figure = SettingsClaudeQuotaPresentation(snapshot: combined(snapshot, at: now), now: now).figure
            let row = try dashboardRow(snapshot, at: now)
            #expect(row.compactQuotaValue == figure.percent ?? "—", "\(name)")
            #expect(row.quotaIsLastKnown == figure.isLastKnown, "\(name)")
            #expect(row.quotaAwaitingText == figure.awaitingText, "\(name)")
            #expect(row.quotaSourceText == figure.sourceText, "\(name)")
            #expect(row.quotaObservationLabel == figure.observationLabel, "\(name)")
            #expect(row.quotaLastCheckedText == figure.lastCheckedText, "\(name)")
        }
    }

    // MARK: - All three surfaces

    @Test func aLowerLastKnownWindowBesideACurrentOneShowsOnAllThreeSurfaces() throws {
        let snapshot = try mixed()
        let now = mixedNow

        var menuConfiguration = SystemMonitorConfiguration()
        menuConfiguration.visibleModules = [.ai]
        menuConfiguration.ai[.codex] = AIProviderDisplayPreference(isVisible: false)
        menuConfiguration.ai[.cursor] = AIProviderDisplayPreference(isVisible: false)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let menuBar = MenuBarDashboardRenderer.render(
            snapshot: combined(snapshot, at: now), configuration: menuConfiguration, availableWidth: 240,
            now: now, calendar: calendar, locale: Locale(identifier: "en_GB"))
        #expect(menuBar.segments.map(\.primary)
            == [MenuBarDashboardValuePart("30%", samples: ["100%", "—"], isDimmed: true)])
        #expect(menuBar.tooltip == "AI Claude 30%, last known, checked 08:00")

        let row = try dashboardRow(snapshot, at: now)
        #expect(row.compactQuotaValue == "30%")
        #expect(row.compactQuotaLabel == "Last known")
        #expect(row.quotaIsLastKnown)
        #expect(row.quotaLastKnownRemaining == "30%")
        #expect(row.quotaSourceText == "Claude usage")
        #expect(row.quotaObservationLabel == "Last checked")
        #expect(row.quotaLastCheckedText == text(checkedAt))
        #expect(row.statusText == nil)
        #expect(row.quotaFailureReasonText == nil)
        #expect(row.quotaAwaitingText == nil)

        let settings = SettingsClaudeQuotaPresentation(snapshot: combined(snapshot, at: now), now: now)
        #expect(settings.figure.percent == "30%")
        #expect(settings.figure.isLastKnown)
        #expect(settings.figure.sourceText == "Claude usage")
        #expect(settings.figure.observationLabel == "Last checked")
        #expect(settings.figure.lastCheckedText == text(checkedAt))
        #expect(settings.figure.awaitingText == nil)
        #expect(settings.figure == QuotaFigureTexts(
            provider: .claude, figure: ProviderQuotaFigureSelector.select(snapshot: snapshot, now: now)))

        // The popover presentation is not edited: only the unused popover keeps current first.
        #expect(ProviderPopoverPresentation(snapshot: snapshot, now: now).headlineQuotaRemaining == "80%")
    }

    // MARK: - The rows on screen

    @Test func aCurrentFigureKeepsItsQuotaLine() throws {
        let texts = try settingsRowTexts(try claude(), at: checkedAt.addingTimeInterval(60))
        #expect(texts.contains("Quota 64%"), "\(texts)")
        #expect(texts.contains("Claude usage"), "\(texts)")
        #expect(texts.contains("Last checked \(text(checkedAt))"), "\(texts)")
        #expect(!texts.contains { $0.hasPrefix("Last known quota") }, "\(texts)")
        #expect(!texts.contains { $0.hasSuffix("Awaiting fresh reading") }, "\(texts)")
    }

    @Test func aLowerLastKnownWindowIsTheLineSettingsShows() throws {
        let texts = try settingsRowTexts(try mixed(), at: mixedNow)
        #expect(texts.contains("Last known quota 30%"), "\(texts)")
        #expect(texts.contains("Claude usage"), "\(texts)")
        #expect(texts.contains("Last checked \(text(checkedAt))"), "\(texts)")
        #expect(!texts.contains("Quota 80%"), "\(texts)")
        #expect(!texts.contains("Reported by Claude Code"), "\(texts)")
    }

    @Test func aSupersededWindowIsNamedUnderTheFigureThatIsLeft() throws {
        let snapshot = try claude(sessionReset: checkedAt.addingTimeInterval(100))
        let texts = try settingsRowTexts(snapshot, at: checkedAt.addingTimeInterval(21 * 60))
        let lastKnown = try #require(texts.firstIndex(of: "Last known quota 80%"), "\(texts)")
        #expect(texts.firstIndex(of: "Session · Awaiting fresh reading") == lastKnown + 1, "\(texts)")
        #expect(!texts.contains("Last known quota 64%"), "\(texts)")
    }

    @Test func afterEveryResetSettingsAwaitsAFreshReadingAndNamesNoPercent() throws {
        let texts = try settingsRowTexts(
            try claude(status: .stale(lastSuccessfulAt: checkedAt)), at: checkedAt.addingTimeInterval(4 * 86_400))
        #expect(texts.filter { $0 == "Awaiting fresh reading" }.count == 1, "\(texts)")
        #expect(texts.contains("Claude usage"), "\(texts)")
        #expect(texts.contains("Last checked \(text(checkedAt))"), "\(texts)")
        #expect(!texts.contains { $0.hasPrefix("Last known quota") }, "\(texts)")
        #expect(!texts.contains { $0.hasPrefix("Quota ") && $0.hasSuffix("%") }, "\(texts)")
        #expect(!texts.contains("Quota unavailable"), "\(texts)")
    }
}
