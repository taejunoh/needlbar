import Foundation
import Testing
import NeedlbarClaudeStatusLineSupport
import NeedlbarWidgetSupport
@testable import NeedlbarApp
@testable import NeedlbarCore

// The AI zone's rows as a model (spec 2026-12-15, sections 1, 4.2 and 5, PR 2). Sample data is the
// spec's section 3: Claude Session 72% (resets in 3h), Weekly 81% (4d), Fable 54% (3d); Codex
// Primary 61% (2h). Everything is synthetic and projected at one fixed time.
@Suite("AIZoneRow")
struct AIZoneRowTests {
    typealias Row = SystemDashboardPresentation.AIProvider
    static let now = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: - Fixtures

    static func window(
        _ id: String, _ title: String, used: Double, resetsIn: TimeInterval?, now: Date = now
    ) throws -> QuotaWindow {
        try QuotaWindow(id: id, title: title, usedPercent: used, resetsAt: resetsIn.map { now.addingTimeInterval($0) })
    }

    static func claude(
        age: TimeInterval = 12 * 60,
        sessionUsed: Double = 28,
        sessionResetsIn: TimeInterval = 3 * 3_600,
        weeklyUsed: Double = 19,
        weeklyResetsIn: TimeInterval = 96 * 3_600,
        fableUsed: Double = 46,
        fableResetsIn: TimeInterval = 74 * 3_600,
        statusLine: StatusLineQuotaRecord? = nil,
        status: DataStatus = .fresh,
        reason: ClaudeQuotaFailureReason? = nil,
        hasQuota: Bool = true,
        usageStatus: DataStatus = .fresh,
        now: Date = now
    ) throws -> ProviderSnapshot {
        let checked = now.addingTimeInterval(-age)
        return ProviderSnapshot(
            provider: .claude, usage: nil,
            quota: hasQuota ? QuotaSnapshot(windows: [
                try window("claude.session", "Session", used: sessionUsed, resetsIn: sessionResetsIn, now: now),
                try window("claude.weekly", "Weekly", used: weeklyUsed, resetsIn: weeklyResetsIn, now: now),
                try window(QuotaWindow.claudeFableWeeklyID, "Fable weekly", used: fableUsed, resetsIn: fableResetsIn, now: now),
            ]) : nil,
            usageStatus: usageStatus, quotaStatus: hasQuota ? status : .unavailable, updatedAt: checked,
            claudeQuotaFailureReason: reason, quotaLastSuccessfulAt: hasQuota ? checked : nil,
            claudeStatusLineQuota: statusLine)
    }

    static func failed(_ age: TimeInterval) -> DataStatus {
        .error(message: "failed", lastSuccessfulAt: now.addingTimeInterval(-age))
    }

    static func codex(
        age: TimeInterval = 0,
        primaryUsed: Double = 39,
        primaryResetsIn: TimeInterval = 2 * 3_600,
        secondaryResetsIn: TimeInterval = 4 * 86_400,
        status: DataStatus? = nil,
        hasQuota: Bool = true,
        now: Date = now
    ) throws -> ProviderSnapshot {
        let checked = now.addingTimeInterval(-age)
        return ProviderSnapshot(
            provider: .codex, usage: nil,
            quota: hasQuota ? QuotaSnapshot(windows: [
                try window("codex.primary", "Primary", used: primaryUsed, resetsIn: primaryResetsIn, now: now),
                try window("codex.secondary", "Secondary", used: 30, resetsIn: secondaryResetsIn, now: now),
            ]) : nil,
            usageStatus: .fresh, quotaStatus: status ?? (hasQuota ? .fresh : .unavailable), updatedAt: checked,
            quotaLastSuccessfulAt: hasQuota ? checked : nil)
    }

    static func presentation(
        claude: ProviderSnapshot? = nil,
        codex: ProviderSnapshot? = nil,
        extra: [ProviderSnapshot] = [],
        checksOff: Bool = false,
        inFlight: Bool = false,
        loginStates: [ProviderID: ProviderLoginState] = [:],
        configure: (inout SystemMonitorConfiguration) -> Void = { _ in }
    ) throws -> SystemDashboardPresentation {
        var configuration = SystemMonitorConfiguration(
            aiOrder: [.claude, .codex, .gemini, .cursor], dashboardVisibleModules: [.ai])
        configure(&configuration)
        let providers = try [claude ?? Self.claude(), codex ?? Self.codex()] + extra
        return SystemDashboardPresentation(
            snapshot: CombinedUsageSnapshot(system: nil, providers: providers, capturedAt: now, systemAvailability: [:]),
            configuration: configuration, claudeAutomaticChecksOff: checksOff, claudeCheckInFlight: inFlight,
            loginStates: loginStates, now: now)
    }

    static func claudeRow(
        _ snapshot: ProviderSnapshot? = nil, checksOff: Bool = false, inFlight: Bool = false
    ) throws -> Row {
        try #require(presentation(claude: snapshot, checksOff: checksOff, inFlight: inFlight)
            .ai.first { $0.provider == .claude })
    }

    static func codexRow(_ snapshot: ProviderSnapshot? = nil, loginStates: [ProviderID: ProviderLoginState] = [:]) throws -> Row {
        try #require(presentation(codex: snapshot, loginStates: loginStates).ai.first { $0.provider == .codex })
    }

    // MARK: - AI first

    @Test(arguments: [
        [MonitorModuleID.cpu, .memory, .disk, .network, .battery, .ai],
        [.cpu, .ai, .memory, .disk, .network, .battery],
        [.ai, .battery, .network, .disk, .memory, .cpu],
    ])
    func aiIsFirstWhateverTheSavedOrderAndTheRestKeepsIt(_ saved: [MonitorModuleID]) {
        var configuration = SystemMonitorConfiguration()
        configuration.order = saved
        configuration.dashboardVisibleModules = Set(MonitorModuleID.allCases)
        let presentation = SystemDashboardPresentation(
            snapshot: CombinedUsageSnapshot(system: nil, providers: [], capturedAt: Self.now, systemAvailability: [:]),
            configuration: configuration, now: Self.now)
        #expect(presentation.showsAIZone)
        #expect(presentation.moduleIDs.first == .ai)
        #expect(presentation.systemModuleIDs == saved.filter { $0 != .ai })
        #expect(presentation.moduleIDs == [.ai] + saved.filter { $0 != .ai })
        // Nothing is written back: the saved order is what it was, and the menu bar still uses it.
        #expect(configuration.order == saved)
    }

    @Test func withoutAIVisibleOnTheDashboardTheZoneIsAbsent() {
        var configuration = SystemMonitorConfiguration()
        configuration.dashboardVisibleModules = [.cpu, .disk]
        let presentation = SystemDashboardPresentation(
            snapshot: CombinedUsageSnapshot(system: nil, providers: [], capturedAt: Self.now, systemAvailability: [:]),
            configuration: configuration, now: Self.now)
        #expect(!presentation.showsAIZone)
        #expect(presentation.moduleIDs == [.cpu, .disk])
        #expect(presentation.systemModuleIDs == [.cpu, .disk])
    }

    @Test func providerOrderIsHonouredAndNeverSortedByWhatIsLeft() throws {
        let presentation = try Self.presentation(codex: Self.codex(primaryUsed: 5)) { configuration in
            configuration.aiOrder = [.codex, .claude, .gemini, .cursor]
        }
        #expect(presentation.ai.map(\.provider) == [.codex, .claude, .gemini, .cursor])
    }

    // MARK: - Level thresholds

    @Test func theMarkAndLevelFollowTheWholePercentShown() throws {
        let cases: [(used: Double, level: WidgetRemainingLevel, mark: RowMark?)] = [
            (80, .normal, nil), (81, .low, .level(.low)), (90, .low, .level(.low)), (91, .critical, .level(.critical)),
        ]
        for (used, level, mark) in cases {
            let row = try Self.claudeRow(Self.claude(sessionUsed: used, weeklyUsed: 0))
            #expect(row.figure?.level == level, "\(used)")
            #expect(row.mark == mark, "\(used)")
            // The figure stays in the primary colour: the level is only in the bar and the mark.
            #expect(row.figure?.isDimmed == false)
        }
    }

    @Test func theBoundariesAreTwentyNineteenTenAndNine() throws {
        let cases: [(Double, WidgetRemainingLevel)] = [(20, .normal), (19, .low), (10, .low), (9, .critical)]
        for (remaining, expected) in cases {
            let row = try Self.claudeRow(Self.claude(sessionUsed: 100 - remaining, weeklyUsed: 0))
            #expect(row.figure?.text == "\(Int(remaining))%")
            #expect(row.figure?.level == expected, "\(remaining)")
        }
    }

    @Test func aLevelIsNotStatedWithoutAFigureAfterAResetOrForPlanUsage() throws {
        // Row 3: both limits reset after the reading, so there is no figure and no level.
        let reset = try Self.claude(age: 7_200, sessionResetsIn: -1_800, weeklyResetsIn: -1_800)
        let awaiting = try Self.claudeRow(reset)
        #expect(awaiting.figure?.fraction == nil)
        #expect(awaiting.figure?.level == nil)
        #expect(awaiting.mark == nil)
        // Row 6: Claude Code did not report plan usage. Low would be a claim about a reading it never made.
        let plan = try Self.claudeRow(Self.claude(
            age: 86_400, sessionUsed: 94, status: Self.failed(86_400), reason: .planUsageUnavailable))
        #expect(plan.figure?.text == "6%")
        #expect(plan.figure?.level == nil)
        #expect(plan.mark == nil)
        // A last-known reading states no level either: no warning colour.
        let lastKnown = try Self.claudeRow(Self.claude(age: 7_200, sessionUsed: 94))
        #expect(lastKnown.figure?.isDimmed == true)
        #expect(lastKnown.figure?.level == nil)
        #expect(lastKnown.mark == nil)
    }

    /// A current Claude Code status-line figure: `used` percent of Session used, received 30 s ago.
    static func statusLine(used: Double) -> StatusLineQuotaRecord {
        StatusLineQuotaRecord(
            schemaVersion: 1, generation: UUID(),
            fiveHour: .init(usedPercent: used, resetsAt: now.addingTimeInterval(3_600), receivedAt: now.addingTimeInterval(-30)),
            sevenDay: nil)
    }

    @Test func theMarkIsSignInOrErrorThenCriticalThenLowThenStale() throws {
        // A stale usage stream loses to a level: a red bar never stands beside a word that does not
        // explain it. VoiceOver says the level first, then the status.
        let staleCritical = try Self.claudeRow(Self.claude(sessionUsed: 94, usageStatus: .stale(lastSuccessfulAt: Self.now)))
        #expect(staleCritical.figure?.level == .critical)
        #expect(staleCritical.mark == .level(.critical))
        #expect(staleCritical.accessibilitySummary.hasSuffix(", critical, Stale"), "\(staleCritical.accessibilitySummary)")
        let staleLow = try Self.claudeRow(Self.claude(sessionUsed: 85, weeklyUsed: 0, usageStatus: .stale(lastSuccessfulAt: Self.now)))
        #expect(staleLow.mark == .level(.low))
        #expect(staleLow.accessibilitySummary.hasSuffix(", low, Stale"), "\(staleLow.accessibilitySummary)")
        // Stale alone is still a mark.
        let stale = try Self.claudeRow(Self.claude(usageStatus: .stale(lastSuccessfulAt: Self.now)))
        #expect(stale.mark == .status("Stale"))

        // A sign-in or an error wins over a level, and the level is still spoken, first.
        for (status, word) in [
            (DataStatus.requiresAuthentication, "Sign-in required"), (.error(message: "x", lastSuccessfulAt: Self.now), "Error"),
        ] {
            let row = try Self.claudeRow(Self.claude(statusLine: Self.statusLine(used: 94), hasQuota: false, usageStatus: status))
            #expect(row.figure?.level == .critical, "\(word)")
            #expect(row.figure?.isDimmed == false, "\(word)")
            #expect(row.mark == .status(word), "\(word)")
            #expect(row.accessibilitySummary.hasSuffix(", critical, \(word)"), "\(row.accessibilitySummary)")
        }
        // Two abnormal streams, one of them a sign-in: the compact phrase, over the level.
        let two = try Self.claudeRow(Self.claude(
            age: 3_600, status: .requiresAuthentication, usageStatus: .stale(lastSuccessfulAt: Self.now)))
        #expect(two.mark == .status("Usage stale · Quota sign-in required"))
        // Critical wins over Low; Low alone is Low.
        let critical = try Self.claudeRow(Self.claude(sessionUsed: 94, weeklyUsed: 85))
        #expect(critical.mark == .level(.critical))
        let low = try Self.claudeRow(Self.claude(sessionUsed: 20, weeklyUsed: 85))
        #expect(low.figure?.text == "15%")
        #expect(low.mark == .level(.low))
        // Codex: a sign-in with a reading is last known, so no level competes with it.
        let codex = try #require(Self.presentation(
            codex: Self.codex(primaryUsed: 94, status: .requiresAuthentication)).ai.first { $0.provider == .codex })
        #expect(codex.mark == .status("Sign-in required"))
    }

    // MARK: - Fable

    @Test func fableOnItsOwnLineSaysLastKnownWithoutStaleOrAWarning() throws {
        // Row 3: both limits have reset, so there is no figure and Fable's older reading has its own line.
        let awaiting = try Self.claudeRow(Self.claude(age: 7_200, sessionResetsIn: -1_800, weeklyResetsIn: -1_800))
        #expect(awaiting.fable?.placement == .ownLine)
        #expect(awaiting.fable?.isLastKnown == true)
        #expect(awaiting.fable?.statusText == nil)
        #expect(awaiting.fable?.compactStatusText == "Last known")
        #expect(awaiting.fable?.lineAccessibilityValue == "54% remaining, last known")
        // A current status-line figure beside an older Fable value.
        let beside = try Self.claudeRow(ClaudeRowPlacementTests.claude(
            age: 3_600, statusLine: ClaudeRowPlacementTests.recentStatusLine()))
        #expect(beside.figure?.isDimmed == false)
        #expect(beside.fable?.placement == .ownLine)
        #expect(beside.fable?.statusText == nil)
        #expect(beside.fable?.compactStatusText == "Last known")
        #expect(beside.fable?.lineAccessibilityValue == "8% remaining, last known")
        // An error, a sign-in and the plan-usage reason stay warnings.
        let cases: [(String, ProviderSnapshot, String)] = [
            ("sign-in", try ClaudeRowPlacementTests.claude(
                age: 3_600, status: .requiresAuthentication, statusLine: ClaudeRowPlacementTests.recentStatusLine()),
             "Authentication required"),
            ("error", try ClaudeRowPlacementTests.claude(
                age: 3_600, status: Self.failed(3_600), statusLine: ClaudeRowPlacementTests.recentStatusLine()),
             "Error"),
            ("plan usage", try ClaudeRowPlacementTests.claude(
                age: 3_600, reason: .planUsageUnavailable, statusLine: ClaudeRowPlacementTests.recentStatusLine()),
             "Claude Code didn't report plan usage"),
        ]
        for (name, snapshot, word) in cases {
            let row = try Self.claudeRow(snapshot)
            #expect(row.fable?.statusText == word, "\(name)")
            #expect(row.fable?.compactStatusText == "Last known · \(word)", "\(name)")
            #expect(row.fable?.lineAccessibilityValue == "8% remaining, last known, \(word)", "\(name)")
        }
    }

    @Test func aFableWindowWhoseLimitHasResetSinceItWasReadIsSupersededLikeTheOthers() throws {
        // Read two hours ago, reset half an hour ago: "Fable —" on the row, awaiting in the details.
        let superseded = try Self.claudeRow(Self.claude(age: 7_200, fableResetsIn: -1_800))
        #expect(superseded.fable?.remaining == "—")
        #expect(superseded.fable?.isLastKnown == false)
        #expect(superseded.fable?.lastCheckedText == nil)
        #expect(superseded.fable?.captionAccessibilityValue == "awaiting fresh reading")
        let line = try #require(superseded.detailWindows.first { $0.id == QuotaWindow.claudeFableWeeklyID })
        #expect(line.value == "—")
        #expect(line.note == "Awaiting fresh reading")
        #expect(line.accessibilityValue == "Awaiting fresh reading")
        #expect(line.help != nil)
        // Read after the reset: not superseded. The reading is its own, shown as last known.
        let readAfter = try Self.claudeRow(Self.claude(age: 600, fableResetsIn: -1_800))
        #expect(readAfter.fable?.remaining == "54%")
        #expect(readAfter.fable?.isLastKnown == true)
        #expect(readAfter.detailWindows.first { $0.id == QuotaWindow.claudeFableWeeklyID }?.note == "Last known")
        // The same rule the figure uses.
        let now = Self.now
        let reset = now.addingTimeInterval(-100)
        #expect(ProviderQuotaFigureSelector.isSupersededByReset(resetsAt: reset, checkedAt: now.addingTimeInterval(-200), now: now))
        #expect(!ProviderQuotaFigureSelector.isSupersededByReset(resetsAt: reset, checkedAt: now.addingTimeInterval(-50), now: now))
        #expect(!ProviderQuotaFigureSelector.isSupersededByReset(resetsAt: reset, checkedAt: reset, now: now))
        #expect(ProviderQuotaFigureSelector.isSupersededByReset(resetsAt: reset, checkedAt: nil, now: now), "an unknown time cannot show it was after")
        #expect(!ProviderQuotaFigureSelector.isSupersededByReset(resetsAt: now.addingTimeInterval(100), checkedAt: nil, now: now))
        #expect(!ProviderQuotaFigureSelector.isSupersededByReset(resetsAt: nil, checkedAt: nil, now: now))
    }

    // MARK: - Claude, one case per row of section 5

    struct ClaudeCase: Sendable {
        let name: String
        let snapshot: @Sendable () throws -> ProviderSnapshot
        var checksOff = false
        let figure: String
        let isDimmed: Bool
        let hasBar: Bool
        let caption: String
        let fable: String
        let reason: String?
        let checkNowOnRow: Bool
        let usageOnRow: Bool
        var turnOn = false
    }

    static let claudeCases: [ClaudeCase] = [
        .init(name: "1 current", snapshot: { try claude() }, figure: "72%", isDimmed: false, hasBar: true,
              caption: "Session · resets in 3h · checked 12m ago", fable: "54%", reason: nil,
              checkNowOnRow: false, usageOnRow: false),
        .init(name: "2 last known", snapshot: { try claude(age: 7_200) }, figure: "72%", isDimmed: true, hasBar: true,
              caption: "Last known · checked 2h ago", fable: "54%", reason: nil,
              checkNowOnRow: false, usageOnRow: true),
        .init(name: "3 awaiting reset",
              snapshot: { try claude(age: 7_200, sessionResetsIn: -1_800, weeklyResetsIn: -1_800) },
              figure: "—", isDimmed: false, hasBar: false, caption: "Awaiting fresh reading", fable: "54%", reason: nil,
              checkNowOnRow: true, usageOnRow: true),
        .init(name: "4 low", snapshot: { try claude(age: 180, sessionUsed: 86, sessionResetsIn: 3_900) },
              figure: "14%", isDimmed: false, hasBar: true,
              caption: "Session · resets in 1h · checked 3m ago", fable: "54%", reason: nil,
              checkNowOnRow: false, usageOnRow: false),
        .init(name: "5 critical", snapshot: { try claude(age: 0, sessionUsed: 94, sessionResetsIn: 1_800, fableUsed: 69) },
              figure: "6%", isDimmed: false, hasBar: true,
              caption: "Session · resets in <1h · checked just now", fable: "31%", reason: nil,
              checkNowOnRow: false, usageOnRow: false),
        .init(name: "6 plan usage unavailable",
              snapshot: { try claude(age: 86_400, status: failed(86_400), reason: .planUsageUnavailable) },
              figure: "72%", isDimmed: true, hasBar: true, caption: "Last known · checked 1d ago", fable: "54%",
              reason: "Claude Code didn't report plan usage", checkNowOnRow: true, usageOnRow: true),
        .init(name: "8 check failed",
              snapshot: { try claude(age: 7_200, status: failed(7_200), reason: .claudeCodeCheckFailed) },
              figure: "72%", isDimmed: true, hasBar: true, caption: "Last known · checked 2h ago", fable: "54%",
              reason: "Could not check Claude Code", checkNowOnRow: true, usageOnRow: true),
        .init(name: "8b failed, no reading",
              snapshot: { try claude(status: failed(0), reason: .claudeCodeCheckFailed, hasQuota: false) },
              figure: "—", isDimmed: false, hasBar: false, caption: "Could not check Claude Code",
              fable: "—", reason: nil, checkNowOnRow: true, usageOnRow: true),
        .init(name: "9 never checked", snapshot: { try claude(hasQuota: false) },
              figure: "—", isDimmed: false, hasBar: false, caption: "Not checked yet", fable: "—", reason: nil,
              checkNowOnRow: true, usageOnRow: true),
        .init(name: "9b no current reading",
              snapshot: {
                  ProviderSnapshot(
                      provider: .claude, usage: nil, quota: nil, usageStatus: .fresh,
                      quotaStatus: .stale(lastSuccessfulAt: now.addingTimeInterval(-60)), updatedAt: now)
              },
              figure: "—", isDimmed: false, hasBar: false, caption: "No current reading", fable: "—", reason: nil,
              checkNowOnRow: true, usageOnRow: true),
        .init(name: "10 automatic checks off", snapshot: { try claude(age: 7_200) }, checksOff: true,
              figure: "72%", isDimmed: true, hasBar: true, caption: "Last known · checked 2h ago", fable: "54%",
              reason: nil, checkNowOnRow: true, usageOnRow: true, turnOn: true),
    ]

    @Test(arguments: claudeCases)
    func eachClaudeStateOfSectionFiveHasItsFigureCaptionAndActionLine(_ state: ClaudeCase) throws {
        let row = try Self.claudeRow(state.snapshot(), checksOff: state.checksOff)
        let figure = try #require(row.figure, "\(state.name)")
        #expect(figure.text == state.figure, "\(state.name)")
        #expect(figure.isDimmed == state.isDimmed, "\(state.name)")
        #expect((figure.fraction != nil) == state.hasBar, "\(state.name)")
        #expect(row.rowCaption == state.caption, "\(state.name) \(row.rowCaption)")
        #expect(row.fable?.remaining == state.fable, "\(state.name)")
        if let reason = state.reason, row.compactQuotaLabelTone == nil {
            #expect(row.quotaFailureReasonText == reason, "\(state.name)")
        }
        #expect(row.checkNowOnRow == state.checkNowOnRow, "\(state.name)")
        // The one usage link: on the action line (as "Usage") or in the details, never both.
        #expect((row.action != nil) == state.usageOnRow, "\(state.name)")
        #expect(row.claudeUsageLinkInDetails == !state.usageOnRow, "\(state.name)")
        #expect((row.automaticChecksPrompt != nil) == state.turnOn, "\(state.name)")
        #expect(row.mark == nil || state.name.contains("low") || state.name.contains("critical"), "\(state.name)")
    }

    @Test func theLowAndCriticalRowsCarryTheirBarLevelAndMark() throws {
        let low = try Self.claudeRow(Self.claude(age: 180, sessionUsed: 86, sessionResetsIn: 3_900))
        #expect(low.figure?.level == .low)
        #expect(low.figure?.fraction == 0.14)
        #expect(low.mark == .level(.low))
        let critical = try Self.claudeRow(Self.claude(age: 0, sessionUsed: 94, sessionResetsIn: 1_800))
        #expect(critical.figure?.level == .critical)
        #expect(critical.mark == .level(.critical))
    }

    @Test func aFailureWithAReadingKeepsItsReasonAndRecoveryLineBeneathTheCaption() throws {
        let row = try Self.claudeRow(Self.claude(
            age: 7_200, status: Self.failed(7_200), reason: .claudeCodeCheckFailed))
        #expect(row.compactQuotaLabelTone == nil, "the caption is the reading's, not the reason")
        #expect(row.quotaFailureReasonText == "Could not check Claude Code")
        #expect(row.quotaFailureDetailText == "If this continues, run claude in Terminal to check its sign-in.")
        #expect(row.mark == nil, "a failed run's reason is a line of its own, not a mark")
    }

    @Test func whenOneWindowHasResetTheOtherIsTheFigureAndTheResetOneIsAwaited() throws {
        let row = try Self.claudeRow(Self.claude(age: 600, sessionResetsIn: -60))
        #expect(row.figure?.text == "81%")
        #expect(row.quotaAwaitingText == "Session · Awaiting fresh reading")
        #expect(row.rowCaption == "Weekly · resets in 4d · checked 10m ago")
    }

    // MARK: - Codex

    @Test func aCurrentCodexRowHasNoAgeAndNoActionLine() throws {
        let row = try Self.codexRow()
        #expect(row.figure?.text == "61%")
        #expect(row.figure?.fraction == 0.61)
        #expect(row.mark == nil)
        #expect(row.rowCaption == "Primary · resets in 2h")
        #expect(row.action == nil)
        #expect(row.fable == nil)
    }

    @Test func aLastKnownCodexRowNamesItsRelativeAgeAndStatesNoStale() throws {
        let row = try Self.codexRow(Self.codex(age: 40 * 60, status: .stale(lastSuccessfulAt: Self.now.addingTimeInterval(-2_400))))
        #expect(row.figure?.isDimmed == true)
        #expect(row.rowCaption == "Last known · checked 40m ago")
        #expect(row.rowCaption.hasSuffix("checked 40m ago"))
        #expect(row.rowCaptionHelp != nil, "the absolute time is the tooltip")
        #expect(row.mark == nil)
        // A failed refresh is an Error mark, even beside a kept reading.
        let failed = try Self.codexRow(Self.codex(age: 40 * 60, status: Self.failed(2_400)))
        #expect(failed.mark == .status("Error"))
        #expect(failed.figure?.level == nil)
    }

    @Test func aCodexRowThatAwaitsAResetShowsTheOtherWindowAndNamesTheAwaitedOne() throws {
        let both = try Self.codexRow(Self.codex(age: 600, primaryResetsIn: -60, secondaryResetsIn: -60))
        #expect(both.figure?.fraction == nil)
        #expect(both.rowCaption == "Awaiting fresh reading")
        let one = try Self.codexRow(Self.codex(age: 600, primaryResetsIn: -60))
        #expect(one.figure?.text == "70%")
        #expect(one.quotaAwaitingText == "Primary · Awaiting fresh reading")
        #expect(one.rowCaption == "Secondary · resets in 4d")
    }

    @Test func theCodexSignInStatesHaveAnEmptyTrackAndNoCaptionLine() throws {
        let needed = try Self.codexRow(Self.codex(status: .requiresAuthentication, hasQuota: false))
        #expect(needed.figure?.text == "—")
        #expect(needed.figure?.fraction == nil)
        #expect(needed.mark == .status("Sign-in required"))
        #expect(needed.rowCaption.isEmpty, "no caption line")
        #expect(needed.action == .browserLogin(title: "Sign in with ChatGPT"))
        #expect(needed.loginProgressTitle == nil)

        for (state, title) in [(ProviderLoginState.launching, "Continue in browser…"), (.refreshingQuota, "Verifying…")] {
            let running = try Self.codexRow(
                Self.codex(status: .requiresAuthentication, hasQuota: false), loginStates: [.codex: state])
            #expect(running.mark == .status("Sign-in required"))
            #expect(running.loginProgressTitle == title)
        }
        let timedOut = try Self.codexRow(
            Self.codex(status: .requiresAuthentication, hasQuota: false), loginStates: [.codex: .failed(.timedOut)])
        #expect(timedOut.loginFailureText == "Login timed out.")
        #expect(timedOut.action == .browserLogin(title: "Sign in with ChatGPT"))

        let error = try Self.codexRow(Self.codex(status: Self.failed(0), hasQuota: false))
        #expect(error.mark == .status("Error"))
        #expect(error.rowCaption.isEmpty)
        #expect(error.figure?.fraction == nil)
    }

    @Test func aCodexRowWithNoReadingAndNoErrorSaysNoCurrentReading() throws {
        let none = try Self.codexRow(Self.codex(hasQuota: false))
        #expect(none.figure?.fraction == nil)
        #expect(none.rowCaption == "No current reading")
        #expect(none.mark == nil)
        #expect(none.accessibilitySummary == "No current reading")
        let stale = try Self.codexRow(Self.codex(status: .stale(lastSuccessfulAt: Self.now), hasQuota: false))
        #expect(stale.rowCaption == "No current reading")
        // A sign-in or an error has its mark and no caption line.
        #expect(try Self.codexRow(Self.codex(status: .requiresAuthentication, hasQuota: false)).rowCaption.isEmpty)
        #expect(try Self.codexRow(Self.codex(status: Self.failed(0), hasQuota: false)).rowCaption.isEmpty)
    }

    // MARK: - Other rows

    @Test func geminiAndGrokAreAPlainRow() throws {
        let tokens: UInt64 = 1_280_000
        let period = UsagePeriod(
            inputTokens: tokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0, totalTokens: tokens,
            estimatedCostUSD: 3)
        let usage = UsageSnapshot(
            inputTokens: tokens, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0, totalTokens: tokens,
            estimatedCostUSD: 3, today: period, last7Days: period, last30Days: period)
        let gemini = ProviderSnapshot(
            provider: .gemini, usage: usage, quota: nil, usageStatus: .fresh, quotaStatus: .unavailable, updatedAt: Self.now)
        let grok = ProviderSnapshot(
            provider: .cursor, usage: nil, quota: nil, usageStatus: .unavailable, quotaStatus: .unavailable, updatedAt: Self.now)
        let presentation = try Self.presentation(extra: [gemini, grok]) { configuration in
            configuration.ai[.gemini]?.metric = .usage
        }
        let geminiRow = try #require(presentation.ai.first { $0.provider == .gemini })
        #expect(geminiRow.figure == nil)
        #expect(geminiRow.value == "1.28M")
        #expect(geminiRow.rowCaption == "Tokens today")
        #expect(geminiRow.mark == nil)
        // VoiceOver skips a dash the caption explains, and says a real value.
        #expect(geminiRow.accessibilitySummary == "1.28M, Tokens today")
        let grokRow = try #require(presentation.ai.first { $0.provider == .cursor })
        #expect(grokRow.accessibilitySummary == "Quota is in Grok Spending")
        #expect(grokRow.figure == nil)
        #expect(grokRow.value == "—")
        #expect(grokRow.rowCaption == "Quota is in Grok Spending")
        #expect(grokRow.action == .openCursorSpending(title: "Open Grok Spending"))

        // Usage stale: the mark "Stale".
        let stale = ProviderSnapshot(
            provider: .gemini, usage: usage, quota: nil, usageStatus: .stale(lastSuccessfulAt: Self.now),
            quotaStatus: .unavailable, updatedAt: Self.now)
        let staleRow = try #require(Self.presentation(extra: [stale]) { $0.ai[.gemini]?.metric = .usage }
            .ai.first { $0.provider == .gemini })
        #expect(staleRow.mark == .status("Stale"))
    }

    // MARK: - The checking indicator

    @Test func theCheckingIndicatorShowsOnlyWhileACheckRunsWithoutCheckNowOnTheRow() throws {
        // 7b: Check now is in the details, so the mark slot says it.
        let b = try Self.claudeRow(Self.claude(), inFlight: true)
        #expect(!b.checkNowOnRow)
        #expect(b.showsCheckingIndicator)
        #expect(b.accessibilitySummary.hasSuffix(", checking"), "\(b.accessibilitySummary)")
        // Idle: no indicator.
        #expect(try !Self.claudeRow(Self.claude()).showsCheckingIndicator)
        // 7a: with Check now on the row the button alone says "Checking…".
        for snapshot in [try Self.claude(age: 7_200, status: Self.failed(7_200), reason: .claudeCodeCheckFailed),
                         try Self.claude(hasQuota: false)] {
            let a = try Self.claudeRow(snapshot, inFlight: true)
            #expect(a.checkNowOnRow)
            #expect(!a.showsCheckingIndicator)
            #expect(a.checkNowAction?.isInFlight == true)
        }
        let off = try Self.claudeRow(Self.claude(), checksOff: true, inFlight: true)
        #expect(!off.showsCheckingIndicator)
        // Codex has no Check now and no indicator.
        let codex = try #require(Self.presentation(inFlight: true).ai.first { $0.provider == .codex })
        #expect(!codex.showsCheckingIndicator)
    }

    // MARK: - Quota details

    @Test func theDetailWindowsLeaveOutTheWindowTheFigureShows() throws {
        let session = try Self.claudeRow()
        #expect(session.figure?.text == "72%")
        #expect(session.detailWindows.map(\.id) == ["claude.weekly", QuotaWindow.claudeFableWeeklyID])
        let weekly = session.detailWindows[0]
        #expect(weekly.title == "Weekly")
        #expect(weekly.value == "81%")
        #expect(weekly.note == "resets in 4d")
        #expect(weekly.help?.hasPrefix("Resets ") == true, "the tooltip is the absolute reset time")
        #expect(weekly.accessibilityValue == "81 percent remaining, resets in 4 days")
        let fable = session.detailWindows[1]
        #expect(fable.title == "Fable weekly")
        #expect(fable.value == "54%")
        #expect(fable.note == "resets in 3d")

        // Weekly is the lower window: it is the figure, and Session is listed instead.
        let lowerWeekly = try Self.claudeRow(Self.claude(sessionUsed: 10, weeklyUsed: 60))
        #expect(lowerWeekly.figure?.text == "40%")
        #expect(lowerWeekly.detailWindows.map(\.id) == ["claude.session", QuotaWindow.claudeFableWeeklyID])
    }

    @Test func aWindowWhoseLimitHasResetIsADashAwaitingAFreshReading() throws {
        let row = try Self.claudeRow(Self.claude(age: 600, sessionResetsIn: -60))
        let session = try #require(row.detailWindows.first { $0.id == "claude.session" })
        #expect(session.value == "—")
        #expect(session.note == "Awaiting fresh reading")
        #expect(session.accessibilityValue == "Awaiting fresh reading")
        #expect(session.help != nil)
    }

    @Test func aLastKnownReadingNotesLastKnownInsteadOfACountdown() throws {
        let row = try Self.claudeRow(Self.claude(age: 7_200))
        #expect(row.detailWindows.map(\.note) == ["Last known", "Last known"])
        #expect(row.detailWindows.map(\.accessibilityValue) == [
            "81 percent remaining, last known", "54 percent remaining, last known",
        ])
    }

    @Test func onlyClaudeWithTheRemainingMetricHasDetailWindows() throws {
        let codex = try Self.codexRow()
        #expect(codex.detailWindows.isEmpty)
        let usage = try #require(Self.presentation { $0.ai[.claude]?.metric = .usage }.ai.first { $0.provider == .claude })
        #expect(usage.figure == nil)
        #expect(usage.detailWindows.isEmpty)
        #expect(!usage.showsCompactClaudeQuota)
    }

    // MARK: - VoiceOver summary

    @Test func theSummaryNamesTheFigureTheCaptionAndTheLevel() throws {
        let current = try Self.claudeRow()
        #expect(current.accessibilitySummary
            == "72 percent remaining, Session, resets in 3 hours, checked 12 minutes ago")
        let low = try Self.claudeRow(Self.claude(age: 180, sessionUsed: 86, sessionResetsIn: 3_900))
        #expect(low.accessibilitySummary
            == "14 percent remaining, Session, resets in 1 hour, checked 3 minutes ago, low")
        let critical = try Self.claudeRow(Self.claude(age: 0, sessionUsed: 94, sessionResetsIn: 1_800))
        #expect(critical.accessibilitySummary.hasSuffix(", critical"))
        let lastKnown = try Self.claudeRow(Self.claude(age: 7_200))
        #expect(lastKnown.accessibilitySummary == "Last known, 72 percent remaining, checked 2 hours ago")
        let never = try Self.claudeRow(Self.claude(hasQuota: false))
        #expect(never.accessibilitySummary == "Not checked yet")
    }
}
