import Foundation
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// The caption of the compact Claude row (design review F4): what it says with and
// without a reading, the age beside a reading, and the recovery line on the row.
// Everything is synthetic and projected at one fixed time.
@Suite("ClaudeCaption")
struct ClaudeCaptionTests {
    typealias Fixtures = ClaudeRowPlacementTests
    typealias Row = SystemDashboardPresentation.AIProvider

    private static let now = Fixtures.now

    private static func row(
        _ claude: ProviderSnapshot?, inFlight: Bool = false, checksOff: Bool = false
    ) throws -> Row {
        try #require(SystemDashboardPresentation(
            snapshot: Fixtures.combined(claude), configuration: Fixtures.configuration(),
            claudeAutomaticChecksOff: checksOff, claudeCheckInFlight: inFlight, now: now
        ).ai.first { $0.provider == .claude })
    }

    private static func absolute(_ date: Date) -> String {
        DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .short)
    }

    private static func failed(_ age: TimeInterval) -> DataStatus {
        .error(message: "failed", lastSuccessfulAt: now.addingTimeInterval(-age))
    }

    // MARK: - With a reading

    @Test func aCurrentReadingNamesItsAgeAndKeepsTheLabel() throws {
        let row = try Self.row(try Fixtures.claude(age: 12 * 60))
        #expect(row.figure?.isDimmed == false)
        #expect(row.compactQuotaLabelTone == nil)
        #expect(row.rowCaption.hasSuffix("checked 12m ago"))
        // "checked" is the word the narrow form drops.
        #expect(row.rowCaptionWithoutChecked.hasSuffix(" · 12m ago"))
        #expect(!row.rowCaptionWithoutChecked.contains("checked"))
        #expect(row.rowCaptionHelp == "Last checked \(Self.absolute(Self.now.addingTimeInterval(-12 * 60)))")
        #expect(row.accessibilitySummary.hasSuffix(", checked 12 minutes ago"), "\(row.accessibilitySummary)")
        #expect(row.quotaFailureDetailText == nil)
    }

    @Test func aLastKnownReadingNamesItsAge() throws {
        let row = try Self.row(try Fixtures.claude(age: 3 * 3_600))
        #expect(row.rowCaption.hasPrefix("Last known"))
        #expect(row.compactQuotaLabelTone == nil)
        #expect(row.rowCaption == "Last known · checked 3h ago")
        #expect(row.rowCaptionHelp != nil)
        #expect(row.accessibilitySummary == "Last known, 34 percent remaining, checked 3 hours ago")
    }

    @Test func aStatusLineReadingSaysItWasReceivedLocally() throws {
        let row = try Self.row(try Fixtures.claude(
            age: 3_600, statusLine: Fixtures.recentStatusLine(now: Self.now)))
        #expect(row.rowCaption.hasSuffix("checked just now"))
        #expect(row.rowCaptionHelp?.hasPrefix("Received locally ") == true)
    }

    @Test func aFailedCheckBesideALastKnownReadingKeepsTheReadingAndShowsTheReason() throws {
        let row = try Self.row(try Fixtures.claude(
            age: 3_600, status: Self.failed(3_600), reason: .claudeCodeCheckFailed))
        #expect(row.rowCaption.hasPrefix("Last known"))
        #expect(row.compactQuotaLabelTone == nil)
        #expect(row.rowCaption.hasSuffix("checked 1h ago"))
        #expect(row.quotaFailureReasonText == ClaudeQuotaFailureReason.claudeCodeCheckFailed.displayText)
        #expect(row.quotaFailureDetailText == ClaudeQuotaFailureReason.claudeCodeCheckFailed.detailText)
        #expect(row.quotaFailureDetailText != nil)
    }

    @Test func aReasonWithoutARecoveryLineLeavesTheDetailEmpty() throws {
        let row = try Self.row(try Fixtures.claude(
            age: 3_600, status: Self.failed(3_600), reason: .connectionUnavailable))
        #expect(row.quotaFailureReasonText != nil)
        #expect(row.quotaFailureDetailText == nil)
    }

    // MARK: - Without a reading

    @Test func theFailureReasonIsTheCaptionInWarningTone() throws {
        let snapshot = try Fixtures.claude(reason: .claudeCodeNotInstalled, hasQuota: false)
        let row = try Self.row(snapshot)
        #expect(row.rowCaption == ClaudeQuotaFailureReason.claudeCodeNotInstalled.displayText)
        #expect(row.compactQuotaLabelTone == .warning)
        #expect(row.rowCaptionHelp == nil)
        #expect(row.accessibilitySummary == ClaudeQuotaFailureReason.claudeCodeNotInstalled.displayText)
        #expect(row.quotaFailureDetailText == ClaudeQuotaFailureReason.claudeCodeNotInstalled.detailText)
    }

    @Test func aSymbolOnTheCaptionAndTheUsageStatusAreOnTwoLines() throws {
        // One symbol per line: the failure caption has its own, and a status is the mark after the
        // name on the line above, so it keeps its own symbol without sharing the caption's.
        let snapshot = try Fixtures.claude(
            reason: .claudeCodeNotInstalled, hasQuota: false, usageStatus: .stale(lastSuccessfulAt: Self.now))
        let failing = try Self.row(snapshot)
        #expect(failing.compactQuotaLabelTone == .warning)
        #expect(failing.mark == .status("Stale"))
        #expect(failing.rowCaption == ClaudeQuotaFailureReason.claudeCodeNotInstalled.displayText)
        let reading = try Self.row(try Fixtures.claude(age: 60))
        #expect(reading.compactQuotaLabelTone == nil)
        #expect(reading.mark == nil)
    }

    @Test func theFailureReasonBeatsTheCheckInFlight() throws {
        let snapshot = try Fixtures.claude(reason: .claudeCodeNotInstalled, hasQuota: false)
        let row = try Self.row(snapshot, inFlight: true)
        #expect(row.rowCaption == ClaudeQuotaFailureReason.claudeCodeNotInstalled.displayText)
        #expect(row.compactQuotaLabelTone == .warning)
    }

    @Test func aCheckInFlightLeavesTheCaptionToCheckNow() throws {
        // Check now alone reads "Checking…"; the caption keeps its own words.
        let idle = try Self.row(try Fixtures.claude(hasQuota: false))
        let busy = try Self.row(try Fixtures.claude(hasQuota: false), inFlight: true)
        #expect(busy.rowCaption == idle.rowCaption)
        #expect(!busy.rowCaption.contains("Checking"))
        #expect(busy.compactQuotaLabelTone == nil)
        #expect(busy.rowCaptionHelp == nil)
        #expect(busy.checkNowAction?.isInFlight == true)
    }

    @Test func aCheckInFlightStillAwaitsAFreshReading() throws {
        let reset = Self.now.addingTimeInterval(-1_800)
        let snapshot = try Fixtures.claude(age: 7_200, sessionResetsAt: reset, weeklyResetsAt: reset)
        #expect(try Self.row(snapshot, inFlight: true).rowCaption == "Awaiting fresh reading")
    }

    @Test func aReadingThatHasResetAwaitsAFreshOne() throws {
        let reset = Self.now.addingTimeInterval(-1_800)
        let snapshot = try Fixtures.claude(age: 7_200, sessionResetsAt: reset, weeklyResetsAt: reset)
        let row = try Self.row(snapshot)
        #expect(row.compactQuotaValue == "—")
        #expect(row.rowCaption == "Awaiting fresh reading")
        #expect(row.compactQuotaLabelTone == nil)
        #expect(row.rowCaptionHelp == nil)
    }

    @Test func aRowThatNeverRanSaysNotCheckedYet() throws {
        // A snapshot with nothing in it, and no snapshot at all.
        let snapshots: [ProviderSnapshot?] = [try Fixtures.claude(hasQuota: false), nil]
        for snapshot in snapshots {
            let row = try Self.row(snapshot)
            #expect(row.rowCaption == "Not checked yet")
            #expect(row.compactQuotaLabelTone == nil)
            #expect(row.rowCaptionHelp == nil)
        }
    }

    @Test func aRowThatHasHistoryNeverSaysNotCheckedYet() throws {
        // Something succeeded once, but no reading is usable now.
        let wasChecked = ProviderSnapshot(
            provider: .claude, usage: nil, quota: nil, usageStatus: .fresh, quotaStatus: .unavailable,
            updatedAt: Self.now, quotaLastSuccessfulAt: Self.now.addingTimeInterval(-86_400 * 3))
        #expect(try Self.row(wasChecked).rowCaption == "No current reading")

        // The status is not "unavailable".
        let stale = ProviderSnapshot(
            provider: .claude, usage: nil, quota: nil, usageStatus: .fresh,
            quotaStatus: .stale(lastSuccessfulAt: Self.now.addingTimeInterval(-60)), updatedAt: Self.now)
        #expect(try Self.row(stale).rowCaption == "No current reading")

        // A status-line record exists even though it is too old to show.
        let old = Fixtures.recentStatusLine(now: Self.now.addingTimeInterval(-3 * 86_400))
        let record = ProviderSnapshot(
            provider: .claude, usage: nil, quota: nil, usageStatus: .fresh, quotaStatus: .unavailable,
            updatedAt: Self.now, claudeStatusLineQuota: old)
        #expect(try Self.row(record).rowCaption == "No current reading")
    }

    // MARK: - Another provider

    @Test func anotherProviderKeepsItsPlainCaption() throws {
        let presentation = SystemDashboardPresentation(
            snapshot: Fixtures.combined(try Fixtures.claude()), configuration: Fixtures.configuration(),
            now: Self.now)
        let codex = try #require(presentation.ai.first { $0.provider == .codex })
        #expect(codex.compactQuotaLabelTone == nil)
        #expect(codex.rowCaptionHelp == nil)
        #expect(codex.quotaFailureDetailText == nil)
    }
}

// MARK: - The age formatter

@Suite("QuotaAgeFormatter")
struct QuotaAgeFormatterTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func text(_ seconds: TimeInterval) -> String {
        QuotaAgeFormatter.text(since: now.addingTimeInterval(-seconds), now: now)
    }

    @Test func theBoundariesFallOnTheStatedUnit() {
        #expect(text(0) == "just now")
        #expect(text(59) == "just now")
        #expect(text(60) == "1m ago")
        #expect(text(59 * 60) == "59m ago")
        #expect(text(60 * 60) == "1h ago")
        #expect(text(23 * 3_600) == "23h ago")
        #expect(text(24 * 3_600) == "1d ago")
        #expect(text(3 * 86_400 + 5) == "3d ago")
    }

    @Test func justUnderEachBoundaryStaysInTheSmallerUnit() {
        #expect(text(59 * 60 + 59) == "59m ago")
        #expect(text(23 * 3_600 + 3_599) == "23h ago")
    }

    private func spoken(_ seconds: TimeInterval) -> String {
        QuotaAgeFormatter.spokenText(since: now.addingTimeInterval(-seconds), now: now)
    }

    @Test func theSpokenFormSaysTheWholeUnitWithTheRightNumber() {
        #expect(spoken(0) == "just now")
        #expect(spoken(59) == "just now")
        #expect(spoken(60) == "1 minute ago")
        #expect(spoken(12 * 60) == "12 minutes ago")
        #expect(spoken(59 * 60 + 59) == "59 minutes ago")
        #expect(spoken(60 * 60) == "1 hour ago")
        #expect(spoken(3 * 3_600) == "3 hours ago")
        #expect(spoken(23 * 3_600 + 3_599) == "23 hours ago")
        #expect(spoken(24 * 3_600) == "1 day ago")
        #expect(spoken(2 * 86_400) == "2 days ago")
    }

    @Test func theSpokenFormReadsAFutureOrNotFiniteTimeAsJustNow() {
        #expect(spoken(-30) == "just now")
        #expect(QuotaAgeFormatter.spokenText(since: Date(timeIntervalSince1970: .nan), now: now) == "just now")
    }

    @Test func aTimeInTheFutureOrNotFiniteReadsAsJustNow() {
        #expect(text(-30) == "just now")
        #expect(QuotaAgeFormatter.text(since: Date(timeIntervalSince1970: .nan), now: now) == "just now")
    }
}

// MARK: - As drawn

extension AccessibilityHostedView {
    /// How many accessibility items say `text` in their label or value: the reason must
    /// be heard once, not once on the caption and again on Fable's line.
    func mentions(_ text: String) -> Int {
        items.filter { $0.label.contains(text) || $0.value.contains(text) }.count
    }
}

@Suite(.serialized, .mainActorHangGuard)
@MainActor
struct ClaudeCaptionViewTests {
    typealias Fixtures = ClaudeRowPlacementTests

    @Test func theCaptionCarriesTheAgeAndTheHeaderHasNoLiveLabel() throws {
        let now = Date()
        try ClaudeRowLayoutTests.hosted(try Fixtures.claude(age: 12 * 60, now: now), expanded: false) { hosted, _, _ in
            // The caption is part of the row's one summary element (spec 2026-12-15, section 7).
            let summary = try #require(hosted.items.first { $0.label == "Claude" }, "\(hosted.items)")
            #expect(summary.value.hasPrefix("34 percent remaining, Session, resets in "), "\(summary.value)")
            #expect(summary.value.hasSuffix(", checked 12 minutes ago"), "\(summary.value)")
            #expect(!hosted.staticTexts.contains("Live"), "\(hosted.staticTexts)")
            #expect(!hosted.items.contains { $0.label.contains("Dashboard updates as metrics") })
        }
    }

    @Test func aLastKnownCaptionNamesItsAge() throws {
        let now = Date()
        try ClaudeRowLayoutTests.hosted(try Fixtures.claude(age: 3 * 3_600, now: now), expanded: false) { hosted, _, _ in
            let summary = try #require(hosted.items.first { $0.label == "Claude" }, "\(hosted.items)")
            #expect(summary.value == "Last known, 34 percent remaining, checked 3 hours ago", "\(summary.value)")
        }
    }

    @Test func aRowWithoutAReadingShowsItsReasonAndRecoveryLineOnTheRowNotInDetails() throws {
        let now = Date()
        let reason = ClaudeQuotaFailureReason.claudeCodeCheckFailed
        let snapshot = try Fixtures.claude(reason: reason, hasQuota: false, now: now)
        let detail = try #require(reason.detailText)
        for expanded in [false, true] {
            try ClaudeRowLayoutTests.hosted(snapshot, expanded: expanded) { hosted, _, _ in
                #expect(hosted.mentions(reason.displayText) == 1, "\(hosted.items)")
                #expect(hosted.staticTexts.filter { $0 == detail }.count == 1, "\(hosted.staticTexts)")
                let caption = try #require(ClaudeRowLayoutTests.index(hosted) { $0.value == reason.displayText || $0.label == reason.displayText })
                let disclosure = try #require(ClaudeRowLayoutTests.index(hosted) { $0.role == "AXDisclosureTriangle" })
                #expect(caption < disclosure, "the reason is on the row, above the disclosure")
            }
        }
    }

    @Test func aFailedCheckBesideALastKnownReadingShowsTheReasonAndRecoveryLineOnTheRow() throws {
        let now = Date()
        let reason = ClaudeQuotaFailureReason.claudeCodeCheckFailed
        let snapshot = try Fixtures.claude(
            age: 3_600, status: .error(message: "failed", lastSuccessfulAt: now.addingTimeInterval(-3_600)),
            reason: reason, now: now)
        let detail = try #require(reason.detailText)
        try ClaudeRowLayoutTests.hosted(snapshot, expanded: true) { hosted, _, _ in
            let summary = try #require(hosted.items.first { $0.label == "Claude" }, "\(hosted.items)")
            #expect(summary.value == "Last known, 34 percent remaining, checked 1 hour ago", "\(summary.value)")
            #expect(hosted.mentions(reason.displayText) == 1, "\(hosted.items)")
            #expect(hosted.staticTexts.filter { $0 == detail }.count == 1, "\(hosted.staticTexts)")
            let reasonAt = try #require(ClaudeRowLayoutTests.index(hosted) { $0.value == reason.displayText || $0.label == reason.displayText })
            let disclosure = try #require(ClaudeRowLayoutTests.index(hosted) { $0.role == "AXDisclosureTriangle" })
            #expect(reasonAt < disclosure)
        }
    }

    @Test func noFailureReasonIsHeardTwiceWhateverTheReadingAndStatusLine() throws {
        typealias Check = ClaudeCheckNowActionTests
        for statusLine in [nil, Check.recentStatusLine()] {
            for reason in Check.allReasons {
                let snapshot = try Check.claude(reason: reason, statusLine: statusLine)
                for expanded in [false, true] {
                    try ClaudeRowLayoutTests.hosted(snapshot, expanded: expanded) { hosted, _, _ in
                        #expect(hosted.mentions(reason.displayText) <= 1, "\(reason) \(hosted.items)")
                    }
                }
            }
        }
    }

    @Test func quotaDetailsKeepTheAbsoluteTime() throws {
        let now = Date()
        try ClaudeRowLayoutTests.hosted(try Fixtures.claude(age: 600, now: now), expanded: true) { hosted, _, _ in
            #expect(hosted.staticTexts.contains { $0.hasPrefix("Last checked ") }, "\(hosted.staticTexts)")
        }
    }
}
