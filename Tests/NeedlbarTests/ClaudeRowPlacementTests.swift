import Foundation
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore
import NeedlbarClaudeStatusLineSupport

// Where the compact Claude row puts "Check now", the Claude usage link and the
// Fable percent (spec 2026-12-01 "calmer Claude row" §3). Model only: every
// snapshot is synthetic and projected at one fixed time.
@Suite("ClaudeRowPlacement")
struct ClaudeRowPlacementTests {
    static let now = Date(timeIntervalSince1970: 1_800_000_000)
    typealias Row = SystemDashboardPresentation.AIProvider

    // MARK: - Check now

    @Test func checkNowStaysInDetailsWhileNothingIsWrong() throws {
        for metric in [AIProviderDisplayMetric.remaining, .usage] {
            let current = try #require(Self.row(try Self.claude(), metric: metric))
            #expect(!current.checkNowOnRow, "\(metric)")
            #expect(current.checkNowAction == .checkNow, "the action itself is still offered")
            // Age alone does not bring it back: opening the dashboard has started a run.
            let aged = try #require(Self.row(try Self.claude(age: 3_600), metric: metric))
            #expect(aged.quotaIsLastKnown)
            #expect(!aged.checkNowOnRow, "\(metric)")
        }
    }

    @Test func checkNowIsOnTheRowWhileAutomaticChecksAreOff() throws {
        for age in [60.0, 3_600] {
            let row = try #require(Self.row(try Self.claude(age: age), checksOff: true))
            #expect(row.checkNowOnRow, "\(age)")
            #expect(row.automaticChecksPrompt == .turnOn)
        }
    }

    @Test func checkNowIsOnTheRowAfterAFailedRun() throws {
        for reason in ClaudeCheckNowActionTests.allReasons {
            let failed = try Self.claude(
                age: 3_600, status: .error(message: "failed", lastSuccessfulAt: Self.now.addingTimeInterval(-3_600)),
                reason: reason)
            let row = try #require(Self.row(failed))
            #expect(row.checkNowOnRow, "\(reason)")
            #expect(row.compactQuotaValue == "34%", "the reading is kept")
            // The same while status-line windows are still recent.
            let beside = try #require(Self.row(
                try Self.claude(age: 3_600, reason: reason, statusLine: Self.recentStatusLine())))
            #expect(beside.checkNowOnRow, "\(reason)")
        }
    }

    @Test func checkNowIsOnTheRowWithoutAReading() throws {
        let never = try #require(Self.row(try Self.claude(hasQuota: false)))
        #expect(never.compactQuotaValue == "—")
        #expect(never.checkNowOnRow)

        let missing = try #require(Self.row(nil))
        #expect(missing.compactQuotaValue == "—")
        #expect(missing.checkNowOnRow, "no Claude snapshot at all")

        // Both limits reset after the reading was taken, so neither is shown.
        let reset = Self.now.addingTimeInterval(-1_800)
        let superseded = try #require(Self.row(
            try Self.claude(age: 7_200, sessionResetsAt: reset, weeklyResetsAt: reset)))
        #expect(superseded.compactQuotaValue == "—")
        #expect(superseded.quotaAwaitingText == "Awaiting fresh reading")
        #expect(superseded.checkNowOnRow)
    }

    @Test func checkNowPlacementIsClaudeOnly() throws {
        for provider in [ProviderID.codex, .cursor] {
            let row = try #require(Self.row(try Self.claude(hasQuota: false), checksOff: true, provider: provider))
            #expect(!row.checkNowOnRow, "\(provider)")
            #expect(!row.claudeUsageLinkInDetails, "\(provider)")
        }
    }

    // MARK: - The Claude usage link

    @Test func theUsageLinkIsInDetailsExactlyWhenTheHeadlineHasNone() throws {
        let failed = DataStatus.error(message: "failed", lastSuccessfulAt: Self.now.addingTimeInterval(-3_600))
        let cases: [(String, ProviderSnapshot?, Bool)] = [
            ("current", try Self.claude(), true),
            ("aged", try Self.claude(age: 3_600), false),
            ("failed", try Self.claude(age: 3_600, status: failed, reason: .couldNotUpdateQuota), false),
            ("status line", try Self.claude(age: 3_600, statusLine: Self.recentStatusLine()), false),
            ("no reading", try Self.claude(hasQuota: false), false),
            ("no snapshot", nil, false),
        ]
        for (name, snapshot, inDetails) in cases {
            for checksOff in [false, true] {
                let row = try #require(Self.row(snapshot, checksOff: checksOff))
                #expect(row.claudeUsageLinkInDetails == inDetails, "\(name)")
                #expect(row.claudeUsageLinkInDetails == (row.action == nil), "\(name): one link, never two or none")
            }
        }
    }

    // MARK: - Fable

    @Test func fableSharesTheCaptionLineWhileItsStateIsTheFigures() throws {
        let current = try #require(Self.row(try Self.claude()))
        #expect(current.compactQuotaValue == "34%")
        #expect(!current.quotaIsLastKnown)
        #expect(current.fable?.remaining == "8%")
        #expect(current.fable?.placement == .captionLine)
        #expect(current.fable?.captionAccessibilityValue == "8% remaining")

        let aged = try #require(Self.row(try Self.claude(age: 3_600)))
        #expect(aged.quotaIsLastKnown)
        #expect(aged.fable?.isLastKnown == true)
        #expect(aged.fable?.placement == .captionLine)
        #expect(aged.fable?.captionAccessibilityValue == "8% remaining, last known")
    }

    @Test func fableTakesItsOwnLineWhenOnlyOneOfTheTwoIsLastKnown() throws {
        // A current status-line figure beside a Fable value from an hour ago.
        let beside = try #require(Self.row(try Self.claude(age: 3_600, statusLine: Self.recentStatusLine())))
        #expect(beside.compactQuotaValue == "65%")
        #expect(!beside.quotaIsLastKnown)
        #expect(beside.fable?.isLastKnown == true)
        #expect(beside.fable?.placement == .ownLine)

        // The reverse: Weekly was read with its reset already past, so it is last
        // known on arrival and, being lower, is the figure; Fable is current.
        let reverse = try #require(Self.row(
            try Self.claude(weeklyUsed: 90, weeklyResetsAt: Self.now.addingTimeInterval(-120))))
        #expect(reverse.compactQuotaValue == "10%")
        #expect(reverse.quotaIsLastKnown)
        #expect(reverse.fable?.isLastKnown == false)
        #expect(reverse.fable?.placement == .ownLine)
    }

    @Test func fableTakesItsOwnLineWithAReasonOfItsOwn() throws {
        for hasFable in [true, false] {
            let snapshot = try Self.claude(
                age: 3_600, reason: .planUsageUnavailable, fable: hasFable, statusLine: Self.recentStatusLine())
            let row = try #require(Self.row(snapshot))
            #expect(row.fable?.statusText == "Claude Code didn't report plan usage", "\(hasFable)")
            #expect(row.fable?.placement == .ownLine, "\(hasFable)")
        }
    }

    @Test func aMissingFableValueStaysOnTheCaptionLine() throws {
        for age in [60.0, 3_600] {
            let row = try #require(Self.row(try Self.claude(age: age, fable: false)))
            #expect(row.fable?.remaining == "—", "\(age)")
            #expect(row.fable?.placement == .captionLine, "\(age)")
            #expect(row.fable?.captionAccessibilityValue == "unavailable", "\(age)")
        }
        let never = try #require(Self.row(nil))
        #expect(never.fable?.placement == .captionLine)
        #expect(never.fable?.captionAccessibilityValue == "unavailable")
    }

    @Test func fableBesideNoReadingFollowsItsOwnFreshness() throws {
        // Only Fable was reported: the row shows "—" and is not last known.
        let current = try #require(Self.row(try Self.claude(mainWindows: false)))
        #expect(current.compactQuotaValue == "—")
        #expect(current.fable?.placement == .captionLine)
        #expect(current.fable?.captionAccessibilityValue == "8% remaining")

        let aged = try #require(Self.row(try Self.claude(age: 3_600, mainWindows: false)))
        #expect(aged.fable?.isLastKnown == true)
        #expect(aged.fable?.placement == .ownLine)
    }

    @Test func anotherMetricHasNoFableToPlace() throws {
        let row = try #require(Self.row(try Self.claude(), metric: .usage))
        #expect(row.fable == nil)
        #expect(!row.showsCompactClaudeQuota)
    }
}

// MARK: - Fixtures

extension ClaudeRowPlacementTests {
    /// Session 34%, Weekly 80% and Fable 8% remaining, read `age` seconds before
    /// `now`, with every reset ahead unless one is given.
    static func claude(
        age: TimeInterval = 60,
        status: DataStatus = .fresh,
        reason: ClaudeQuotaFailureReason? = nil,
        fable: Bool = true,
        mainWindows: Bool = true,
        weeklyUsed: Double = 20,
        sessionResetsAt: Date? = nil,
        weeklyResetsAt: Date? = nil,
        statusLine: StatusLineQuotaRecord? = nil,
        hasQuota: Bool = true,
        usageStatus: DataStatus = .fresh,
        now: Date = now
    ) throws -> ProviderSnapshot {
        let checked = now.addingTimeInterval(-age)
        var windows: [QuotaWindow] = []
        if mainWindows {
            windows.append(try QuotaWindow(
                id: "claude.session", title: "Session", usedPercent: 66,
                resetsAt: sessionResetsAt ?? now.addingTimeInterval(3_600)))
            windows.append(try QuotaWindow(
                id: "claude.weekly", title: "Weekly", usedPercent: weeklyUsed,
                resetsAt: weeklyResetsAt ?? now.addingTimeInterval(86_400)))
        }
        if fable {
            windows.append(try QuotaWindow(
                id: QuotaWindow.claudeFableWeeklyID, title: "Fable weekly", usedPercent: 92,
                resetsAt: now.addingTimeInterval(172_800)))
        }
        return ProviderSnapshot(
            provider: .claude,
            usage: nil,
            quota: hasQuota ? QuotaSnapshot(windows: windows) : nil,
            usageStatus: usageStatus,
            quotaStatus: hasQuota ? status : .unavailable,
            updatedAt: checked,
            claudeQuotaFailureReason: reason,
            quotaLastSuccessfulAt: hasQuota ? checked : nil,
            claudeStatusLineQuota: statusLine
        )
    }

    /// Session 75% and Weekly 65% remaining, received thirty seconds before `now`.
    static func recentStatusLine(now: Date = now) -> StatusLineQuotaRecord {
        StatusLineQuotaRecord(
            schemaVersion: 1, generation: UUID(uuidString: "00000000-0000-0000-0000-000000001201")!,
            fiveHour: .init(
                usedPercent: 25, resetsAt: now.addingTimeInterval(3_600), receivedAt: now.addingTimeInterval(-30)),
            sevenDay: .init(
                usedPercent: 35, resetsAt: now.addingTimeInterval(86_400), receivedAt: now.addingTimeInterval(-30)))
    }

    static func combined(_ claude: ProviderSnapshot?, now: Date = now) -> CombinedUsageSnapshot {
        let others = [ProviderID.codex, .cursor].map {
            ProviderSnapshot(
                provider: $0, usage: nil, quota: nil, usageStatus: .fresh, quotaStatus: .unavailable, updatedAt: now)
        }
        return CombinedUsageSnapshot(
            system: nil, providers: (claude.map { [$0] } ?? []) + others, capturedAt: now, systemAvailability: [:])
    }

    static func configuration(
        metric: AIProviderDisplayMetric = .remaining, apiBillingLink: Bool = false
    ) -> SystemMonitorConfiguration {
        var configuration = SystemMonitorConfiguration(
            aiOrder: [.claude, .codex, .cursor], dashboardVisibleModules: [.ai])
        configuration.ai[.claude]?.metric = metric
        configuration.ai[.claude]?.apiBillingLinkVisible = apiBillingLink
        return configuration
    }

    static func row(
        _ claude: ProviderSnapshot?,
        checksOff: Bool = false,
        metric: AIProviderDisplayMetric = .remaining,
        provider: ProviderID = .claude
    ) -> Row? {
        SystemDashboardPresentation(
            snapshot: combined(claude), configuration: configuration(metric: metric),
            claudeAutomaticChecksOff: checksOff, now: now
        ).ai.first { $0.provider == provider }
    }
}
