import Foundation
import Testing
import NeedlbarClaudeStatusLineSupport
@testable import NeedlbarCore

// The one quota figure the menu bar, the dashboard rows and Settings share
// (spec 2026-11-30 "label last-known quota" §3 and §8). Everything is synthetic.
@Suite("ProviderQuotaFigureSelector")
struct ProviderQuotaFigureSelectorTests {
    private let checkedAt = Date(timeIntervalSince1970: 1_800_000_000)
    private var now: Date { checkedAt.addingTimeInterval(60) }
    private var farReset: Date { checkedAt.addingTimeInterval(3 * 86_400) }

    private func window(_ id: String, _ title: String, used: Double, reset: Date?) throws -> QuotaWindow {
        try QuotaWindow(id: id, title: title, usedPercent: used, resetsAt: reset)
    }

    private func session(used: Double = 36, reset: Date?) throws -> QuotaWindow {
        try window("claude.session", "Session", used: used, reset: reset)
    }

    private func weekly(used: Double = 20, reset: Date?) throws -> QuotaWindow {
        try window("claude.weekly", "Weekly", used: used, reset: reset)
    }

    private func claude(
        _ windows: [QuotaWindow],
        status: DataStatus = .fresh,
        checkedAt: Date?,
        statusLine: StatusLineQuotaRecord? = nil
    ) -> ProviderSnapshot {
        ProviderSnapshot(
            provider: .claude, usage: nil,
            quota: windows.isEmpty ? nil : QuotaSnapshot(windows: windows),
            usageStatus: .unavailable, quotaStatus: status, updatedAt: self.checkedAt,
            quotaLastSuccessfulAt: checkedAt, claudeStatusLineQuota: statusLine
        )
    }

    private func codex(
        _ windows: [QuotaWindow], status: DataStatus = .fresh, checkedAt: Date?
    ) -> ProviderSnapshot {
        ProviderSnapshot(
            provider: .codex, usage: nil, quota: QuotaSnapshot(windows: windows),
            usageStatus: .unavailable, quotaStatus: status, updatedAt: self.checkedAt,
            quotaLastSuccessfulAt: checkedAt
        )
    }

    private func codexWindows(primaryReset: Date?, secondaryReset: Date?) throws -> [QuotaWindow] {
        [
            try window("codex.primary", "Primary", used: 10, reset: primaryReset),
            try window("codex.secondary", "Secondary", used: 30, reset: secondaryReset),
        ]
    }

    private func record(
        fiveHour: StatusLineWindowObservation? = nil, sevenDay: StatusLineWindowObservation? = nil
    ) -> StatusLineQuotaRecord {
        StatusLineQuotaRecord(
            schemaVersion: StatusLineQuotaRecord.currentSchemaVersion, generation: UUID(),
            fiveHour: fiveHour, sevenDay: sevenDay
        )
    }

    private func select(_ snapshot: ProviderSnapshot, at date: Date? = nil) -> ProviderQuotaFigure {
        ProviderQuotaFigureSelector.select(snapshot: snapshot, now: date ?? now)
    }

    // MARK: - Rule 1 and rule 3: candidates and the lowest one

    @Test func theLowestCurrentClaudeWindowIsTheFigure() throws {
        let figure = select(claude([try session(reset: farReset), try weekly(reset: farReset)], checkedAt: checkedAt))
        #expect(figure.reading == ProviderQuotaFigure.Reading(
            windowID: "claude.session", windowTitle: "Session", remainingPercent: 64, resetsAt: farReset,
            freshness: .current, checkedAt: checkedAt, source: .direct))
        #expect(figure.supersededByReset.isEmpty)
        #expect(!figure.awaitsFreshReading)
    }

    @Test func aDirectReadingIsLastKnownAfterTwentyMinutesAndAfterARestore() throws {
        let windows = [try session(reset: farReset), try weekly(reset: farReset)]
        let aged = select(claude(windows, checkedAt: checkedAt), at: checkedAt.addingTimeInterval(20 * 60))
        #expect(aged.reading?.remainingPercent == 64)
        #expect(aged.reading?.freshness == .lastKnown)
        #expect(aged.reading?.checkedAt == checkedAt)

        let restored = select(claude(windows, status: .stale(lastSuccessfulAt: checkedAt), checkedAt: checkedAt))
        #expect(restored.reading?.windowID == "claude.session")
        #expect(restored.reading?.freshness == .lastKnown)
        #expect(restored.reading?.checkedAt == checkedAt)
        #expect(!restored.awaitsFreshReading)
    }

    @Test func aLowerLastKnownWindowOutranksACurrentOne() throws {
        let hourAgo = now.addingTimeInterval(-3_600)
        let currentSession = record(fiveHour: .init(
            usedPercent: 20, resetsAt: now.addingTimeInterval(3_600), receivedAt: now.addingTimeInterval(-60)))
        let figure = select(claude([try weekly(used: 70, reset: farReset)], checkedAt: hourAgo, statusLine: currentSession))
        #expect(figure.reading?.windowID == "claude.weekly")
        #expect(figure.reading?.remainingPercent == 30)
        #expect(figure.reading?.freshness == .lastKnown)
        #expect(figure.reading?.checkedAt == hourAgo)
        #expect(figure.reading?.source == .direct)
        #expect(!figure.awaitsFreshReading)

        let lowSession = record(fiveHour: .init(
            usedPercent: 80, resetsAt: now.addingTimeInterval(3_600), receivedAt: now.addingTimeInterval(-60)))
        let reverse = select(claude([try weekly(used: 70, reset: farReset)], checkedAt: hourAgo, statusLine: lowSession))
        #expect(reverse.reading?.windowID == "claude.session")
        #expect(reverse.reading?.remainingPercent == 20)
        #expect(reverse.reading?.freshness == .current)
        #expect(reverse.reading?.source == .claudeCodeStatusLine)
    }

    @Test func onAnEqualPercentTheCurrentWindowWinsThenSessionBeforeWeekly() throws {
        let hourAgo = now.addingTimeInterval(-3_600)
        let currentWeekly = record(sevenDay: .init(
            usedPercent: 50, resetsAt: farReset, receivedAt: now.addingTimeInterval(-60)))
        let mixed = select(claude(
            [try session(used: 50, reset: now.addingTimeInterval(3_600))], checkedAt: hourAgo, statusLine: currentWeekly))
        #expect(mixed.reading?.windowID == "claude.weekly")
        #expect(mixed.reading?.freshness == .current)

        let bothLastKnown = select(claude(
            [try session(used: 50, reset: farReset), try weekly(used: 50, reset: farReset)], checkedAt: hourAgo))
        #expect(bothLastKnown.reading?.windowID == "claude.session")
        #expect(bothLastKnown.reading?.freshness == .lastKnown)
    }

    @Test func fableIsNeverACandidate() throws {
        let fable = try window(QuotaWindow.claudeFableWeeklyID, "Fable weekly", used: 100, reset: checkedAt.addingTimeInterval(30))
        let onlyFable = select(claude([fable], checkedAt: checkedAt))
        #expect(onlyFable.reading == nil)
        #expect(onlyFable.supersededByReset.isEmpty)

        let withSession = select(claude([try session(reset: farReset), fable], checkedAt: checkedAt))
        #expect(withSession.reading?.windowID == "claude.session")
        #expect(withSession.supersededByReset.isEmpty)
    }

    @Test func otherClaudeWindowsCountOnlyWithoutSessionAndWeekly() throws {
        let legacy = try window("claude.legacy", "Legacy window", used: 90, reset: nil)
        let beside = select(claude([try session(reset: farReset), legacy], checkedAt: checkedAt))
        #expect(beside.reading?.windowID == "claude.session")

        let alone = select(claude([legacy], checkedAt: checkedAt))
        #expect(alone.reading?.windowID == "claude.legacy")
        #expect(alone.reading?.windowTitle == "Legacy window")
        #expect(alone.reading?.remainingPercent == 10)
        #expect(alone.reading?.freshness == .current)
    }

    // MARK: - Rule 2: superseded by a reset

    @Test func aResetAfterTheReadingSupersedesItAndTheNextWindowShows() throws {
        let reset = checkedAt.addingTimeInterval(100)
        let snapshot = claude([try session(reset: reset), try weekly(reset: farReset)], checkedAt: checkedAt)

        let before = select(snapshot, at: reset.addingTimeInterval(-1))
        #expect(before.reading?.windowID == "claude.session")
        #expect(before.supersededByReset.isEmpty)

        let atReset = select(snapshot, at: reset)
        #expect(atReset.reading?.windowID == "claude.weekly")
        #expect(atReset.reading?.remainingPercent == 80)
        #expect(atReset.reading?.freshness == .current)
        #expect(atReset.supersededByReset == [ProviderQuotaFigure.Reading(
            windowID: "claude.session", windowTitle: "Session", remainingPercent: 64, resetsAt: reset,
            freshness: .lastKnown, checkedAt: checkedAt, source: .direct)])
        #expect(atReset.awaitsFreshReading)
    }

    @Test func whenEveryWindowIsSupersededThereIsNoReading() throws {
        let snapshot = claude(
            [try session(reset: checkedAt.addingTimeInterval(100)), try weekly(reset: checkedAt.addingTimeInterval(200))],
            checkedAt: checkedAt)
        let figure = select(snapshot, at: checkedAt.addingTimeInterval(86_400))
        #expect(figure.reading == nil)
        #expect(figure.supersededByReset.map(\.windowID) == ["claude.session", "claude.weekly"])
        #expect(figure.supersededByReset.allSatisfy { $0.freshness == .lastKnown && $0.checkedAt == checkedAt })
        #expect(figure.awaitsFreshReading)
    }

    @Test func aReadingTakenAtOrAfterTheResetIsKept() throws {
        for reset in [checkedAt, checkedAt.addingTimeInterval(-1)] {
            let figure = select(claude([try session(reset: reset)], checkedAt: checkedAt))
            #expect(figure.reading?.windowID == "claude.session")
            // The existing Claude rule: a reset at or before now is last known.
            #expect(figure.reading?.freshness == .lastKnown)
            #expect(figure.supersededByReset.isEmpty)
        }
    }

    @Test func anUnknownReadingTimeWithAPassedResetIsSuperseded() throws {
        let passed = now.addingTimeInterval(-1)
        for time in [nil, now.addingTimeInterval(3_600)] as [Date?] {
            let figure = select(claude([try session(reset: passed)], checkedAt: time))
            #expect(figure.reading == nil)
            #expect(figure.supersededByReset.map(\.windowID) == ["claude.session"])
            #expect(figure.supersededByReset.first?.checkedAt == nil)
        }
        let noReset = select(claude([try session(reset: nil)], checkedAt: nil))
        #expect(noReset.reading?.freshness == .lastKnown)
        #expect(noReset.supersededByReset.isEmpty)
    }

    @Test func aResetThatIsNotFiniteCountsAsNoReset() throws {
        let never = Date(timeIntervalSince1970: -.infinity)
        let figure = select(codex(try codexWindows(primaryReset: never, secondaryReset: never), checkedAt: checkedAt))
        #expect(figure.reading?.windowID == "codex.secondary")
        #expect(figure.reading?.resetsAt == nil)
        #expect(figure.reading?.freshness == .current)
        #expect(figure.supersededByReset.isEmpty)
    }

    // MARK: - Status-line readings (spec §8)

    @Test func aNewerStatusLineReadingWinsItsSlotAndIsCurrentForFifteenMinutes() throws {
        let direct = [try session(used: 90, reset: now.addingTimeInterval(3_600))]
        let received = now.addingTimeInterval(-60)
        let recent = record(fiveHour: .init(usedPercent: 25, resetsAt: now.addingTimeInterval(3_600), receivedAt: received))
        let figure = select(claude(direct, checkedAt: now.addingTimeInterval(-3_600), statusLine: recent))
        #expect(figure.reading?.remainingPercent == 75)
        #expect(figure.reading?.freshness == .current)
        #expect(figure.reading?.source == .claudeCodeStatusLine)
        #expect(figure.reading?.checkedAt == received)

        let later = select(claude(direct, checkedAt: now.addingTimeInterval(-3_600), statusLine: recent),
                           at: received.addingTimeInterval(16 * 60))
        #expect(later.reading?.remainingPercent == 75)
        #expect(later.reading?.freshness == .lastKnown)
        #expect(later.reading?.source == .claudeCodeStatusLine)
    }

    @Test func aStatusLineReadingOlderThanADayIsAbsentAndNothingAwaits() {
        let old = record(fiveHour: .init(usedPercent: 25, resetsAt: nil, receivedAt: now.addingTimeInterval(-25 * 3_600)))
        let figure = select(claude([], status: .requiresAuthentication, checkedAt: nil, statusLine: old))
        #expect(figure.reading == nil)
        #expect(figure.supersededByReset.isEmpty)
        #expect(!figure.awaitsFreshReading)
    }

    @Test func aStatusLineReadingIsSupersededByItsResetAndOneWithoutAResetNeverIs() {
        let received = checkedAt
        let withReset = record(fiveHour: .init(usedPercent: 25, resetsAt: received.addingTimeInterval(100), receivedAt: received))
        let superseded = select(claude([], status: .requiresAuthentication, checkedAt: nil, statusLine: withReset),
                                at: received.addingTimeInterval(200))
        #expect(superseded.reading == nil)
        #expect(superseded.supersededByReset.map(\.source) == [.claudeCodeStatusLine])
        #expect(superseded.supersededByReset.first?.checkedAt == received)

        let withoutReset = record(fiveHour: .init(usedPercent: 25, resetsAt: nil, receivedAt: received))
        let kept = select(claude([], status: .requiresAuthentication, checkedAt: nil, statusLine: withoutReset),
                          at: received.addingTimeInterval(23 * 3_600))
        #expect(kept.reading?.remainingPercent == 75)
        #expect(kept.reading?.freshness == .lastKnown)
        #expect(kept.supersededByReset.isEmpty)
    }

    // MARK: - Codex and Cursor

    @Test func codexShowsItsLowestWindowCurrentWhileFresh() throws {
        let figure = select(codex(try codexWindows(primaryReset: farReset, secondaryReset: farReset), checkedAt: checkedAt))
        #expect(figure.reading == ProviderQuotaFigure.Reading(
            windowID: "codex.secondary", windowTitle: "Secondary", remainingPercent: 70, resetsAt: farReset,
            freshness: .current, checkedAt: checkedAt, source: .direct))
        #expect(!figure.awaitsFreshReading)
    }

    @Test func aKeptCodexValueIsLastKnownWithItsTimeWhateverItsAge() throws {
        let windows = try codexWindows(primaryReset: farReset, secondaryReset: farReset)
        let statuses: [DataStatus] = [
            .stale(lastSuccessfulAt: checkedAt),
            .error(message: "Refresh failed.", lastSuccessfulAt: checkedAt),
            .error(message: DataStatus.authenticationRequiredMessage, lastSuccessfulAt: checkedAt),
        ]
        for status in statuses {
            let figure = select(codex(windows, status: status, checkedAt: checkedAt))
            #expect(figure.reading?.windowID == "codex.secondary")
            #expect(figure.reading?.freshness == .lastKnown)
            #expect(figure.reading?.checkedAt == checkedAt)
        }
        // No age rule: a fresh status stays current a day later.
        let dayLater = select(codex(windows, checkedAt: checkedAt), at: checkedAt.addingTimeInterval(86_400))
        #expect(dayLater.reading?.freshness == .current)
    }

    @Test func aSupersededCodexWindowLeavesTheOtherOrNothing() throws {
        let passed = checkedAt.addingTimeInterval(30)
        let one = select(codex(try codexWindows(primaryReset: farReset, secondaryReset: passed), checkedAt: checkedAt))
        #expect(one.reading?.windowID == "codex.primary")
        #expect(one.reading?.remainingPercent == 90)
        #expect(one.supersededByReset.map(\.windowID) == ["codex.secondary"])

        let both = select(codex(
            try codexWindows(primaryReset: passed, secondaryReset: passed),
            status: .stale(lastSuccessfulAt: checkedAt), checkedAt: checkedAt))
        #expect(both.reading == nil)
        #expect(both.supersededByReset.map(\.windowID) == ["codex.primary", "codex.secondary"])
    }

    @Test func aFreshCodexReadingWhoseResetWasAlreadyPastWhenReadStaysCurrent() throws {
        let earlier = checkedAt.addingTimeInterval(-3_600)
        let figure = select(codex(try codexWindows(primaryReset: earlier, secondaryReset: checkedAt), checkedAt: checkedAt))
        #expect(figure.reading?.windowID == "codex.secondary")
        #expect(figure.reading?.freshness == .current)
        #expect(figure.supersededByReset.isEmpty)
    }

    @Test func cursorNeverHasAFigureEvenWithKeptWindows() throws {
        let cursor = ProviderSnapshot(
            provider: .cursor, usage: nil,
            quota: QuotaSnapshot(windows: [try window("cursor.monthly", "Monthly", used: 99, reset: now.addingTimeInterval(-1))]),
            usageStatus: .unavailable, quotaStatus: .fresh, updatedAt: checkedAt, quotaLastSuccessfulAt: checkedAt)
        let figure = select(cursor)
        #expect(figure.reading == nil)
        #expect(figure.supersededByReset.isEmpty)
    }

    // MARK: - The checked time

    @Test func theCheckedTimeIsTheTimeOnTheSameDayAndTheDateWithItOtherwise() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let locale = Locale(identifier: "en_GB")
        // 2027-01-15 08:00 UTC.
        let sameDay = ProviderQuotaFigureSelector.checkedTimeText(
            checkedAt, now: checkedAt.addingTimeInterval(6 * 3_600), calendar: calendar, locale: locale)
        #expect(sameDay == "08:00")
        let nextDay = ProviderQuotaFigureSelector.checkedTimeText(
            checkedAt, now: checkedAt.addingTimeInterval(86_400), calendar: calendar, locale: locale)
        #expect(nextDay.contains("15/01/2027"))
        #expect(nextDay.hasSuffix("08:00"))
    }
}
