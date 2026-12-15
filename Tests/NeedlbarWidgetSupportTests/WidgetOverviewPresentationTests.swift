import Foundation
import Testing
@testable import NeedlbarWidgetSupport

@Suite
struct WidgetOverviewPresentationTests {
    // MARK: Formatting

    @Test
    func theCountdownRoundsDownToWholeDaysThenWholeHours() {
        func text(_ seconds: TimeInterval) -> String? {
            WidgetPresentation.countdown(until: referenceDate.addingTimeInterval(seconds), now: referenceDate)?.text
        }
        #expect(text(6 * day + 23 * hour + 59 * minute) == "6d")
        #expect(text(day) == "1d")
        #expect(text(day - 1) == "23h")
        #expect(text(5 * hour + 59 * minute) == "5h")
        #expect(text(hour) == "1h")
        #expect(text(hour - 1) == "<1h")
        #expect(text(1) == "<1h")
        #expect(text(0) == nil)
        #expect(text(-1) == nil)
    }

    @Test
    func theCountdownIsSpokenInWords() {
        #expect(WidgetCountdown.days(1).spokenText == "1 day")
        #expect(WidgetCountdown.days(6).spokenText == "6 days")
        #expect(WidgetCountdown.hours(1).spokenText == "1 hour")
        #expect(WidgetCountdown.hours(5).spokenText == "5 hours")
        #expect(WidgetCountdown.underOneHour.spokenText == "less than 1 hour")
    }

    @Test
    func aResetTooFarAwayHasNoCountdownInsteadOfTrapping() {
        let far = Date(timeIntervalSinceReferenceDate: 1e300)
        #expect(WidgetPresentation.countdown(until: far, now: referenceDate) == nil)
    }

    @Test
    func tokensUseOneDecimalBelowOneHundredUnitsAndRoundDown() {
        let cases: [(UInt64, String)] = [
            (0, "0"), (999, "999"), (1_000, "1.0K"), (1_250, "1.2K"), (99_999, "99.9K"),
            (100_000, "100K"), (999_999, "999K"), (1_000_000, "1.0M"), (878_000_000, "878M"),
            (1_400_000_000, "1.4B"), (999_999_999_999, "999B"), (1_000_000_000_000, "1.0T"),
            (.max, "18446744T"),
        ]
        for (value, expected) in cases {
            #expect(WidgetPresentation.compactTokens(value) == expected)
        }
    }

    @Test
    func costShowsTwoDecimalPlacesWithADollarSign() {
        let cases: [(String, String)] = [
            ("0", "$0.00"), ("1.5", "$1.50"), ("3.75", "$3.75"), ("2.345", "$2.35"),
            ("0.004", "$0.00"), ("226.27", "$226.27"),
        ]
        for (value, expected) in cases {
            #expect(WidgetPresentation.costText(Decimal(string: value)!) == expected)
        }
    }

    @Test
    func costGroupsTheWholePartInThreesWithACommaAndTheSameFixedFormat() {
        let cases: [(String, String)] = [
            ("0", "$0.00"), ("999.99", "$999.99"), ("1000", "$1,000.00"), ("1126.93", "$1,126.93"),
            ("1234567.5", "$1,234,567.50"), ("999999.995", "$1,000,000.00"), ("100000", "$100,000.00"),
        ]
        for (value, expected) in cases {
            #expect(WidgetPresentation.costText(Decimal(string: value)!) == expected)
        }
    }

    @Test
    func theColourLevelChangesBelowTwentyAndBelowTenPercent() {
        #expect(WidgetPresentation.remainingLevel(percent: 100) == .normal)
        #expect(WidgetPresentation.remainingLevel(percent: 20) == .normal)
        #expect(WidgetPresentation.remainingLevel(percent: 19) == .low)
        #expect(WidgetPresentation.remainingLevel(percent: 10) == .low)
        #expect(WidgetPresentation.remainingLevel(percent: 9) == .critical)
        #expect(WidgetPresentation.remainingLevel(percent: 0) == .critical)
    }

    // MARK: Columns

    @Test
    func aFreshColumnShowsTheWindowAndTheCountdown() throws {
        let projection = try overview(claude: quota(.claude, age: minute, headline: weekly(77, resetIn: 6 * day + 3 * hour)))
        #expect(column(.claude, projection) == WidgetQuotaColumn(
            title: "Claude",
            figure: "77%",
            fraction: 0.77,
            level: .normal,
            isDimmed: false,
            detail: "Weekly · resets in 6d",
            accessibilityLabel: "Claude, 77 percent remaining, weekly, resets in 6 days"
        ))
    }

    @Test
    func aFreshColumnWithoutAResetShowsTheWindowAlone() throws {
        let projection = try overview(codex: quota(.codex, age: minute, headline: primary(85, resetIn: nil)))
        #expect(column(.codex, projection) == WidgetQuotaColumn(
            title: "Codex",
            figure: "85%",
            fraction: 0.85,
            level: .normal,
            isDimmed: false,
            detail: "Primary",
            accessibilityLabel: "Codex, 85 percent remaining, primary"
        ))
    }

    @Test
    func aStaleColumnShowsWhenItWasLastCheckedWithTheTimeOnlyToday() throws {
        let claudeAge = 20 * minute
        let projection = try overview(
            claude: quota(.claude, age: claudeAge, headline: weekly(77, resetIn: day)),
            codex: quota(.codex, age: 15 * minute, headline: primary(85, resetIn: day))
        )
        let time = shortText(referenceDate.addingTimeInterval(-claudeAge), includingDate: false)
        #expect(column(.claude, projection) == WidgetQuotaColumn(
            title: "Claude",
            figure: "77%",
            fraction: 0.77,
            level: .normal,
            isDimmed: true,
            detail: "Last known · \(time)",
            accessibilityLabel: "Claude, 77 percent remaining, last known, checked \(time)"
        ))
        #expect(column(.codex, projection).detail.hasPrefix("Last known · "))

        let justFresh = try overview(codex: quota(.codex, age: 15 * minute - 1, headline: primary(85, resetIn: day)))
        #expect(column(.codex, justFresh).detail == "Primary · resets in 1d")

        let staleStream = try overview(claude: quota(.claude, age: minute, stream: .stale, headline: weekly(77, resetIn: day)))
        #expect(column(.claude, staleStream).detail.hasPrefix("Last known · "))
    }

    @Test
    func aStaleColumnFromAnEarlierDayShowsTheDateAndTime() throws {
        let checkedAt = referenceDate.addingTimeInterval(-9 * hour)
        let projection = try overview(claude: quota(.claude, age: 9 * hour, headline: weekly(77, resetIn: day)))
        let expected = shortText(checkedAt, includingDate: true)
        #expect(expected != shortText(checkedAt, includingDate: false))
        #expect(column(.claude, projection).detail == "Last known · \(expected)")
    }

    @Test
    func aPassedResetDimsTheFigureAndAwaitsAFreshReading() throws {
        let expected = WidgetQuotaColumn(
            title: "Claude",
            figure: "77%",
            fraction: 0.77,
            level: .normal,
            isDimmed: true,
            showsLevel: false,
            detail: "Awaiting fresh reading",
            accessibilityLabel: "Claude, 77 percent remaining, awaiting fresh reading"
        )
        let fresh = try overview(claude: quota(.claude, age: minute, headline: weekly(77, resetIn: -1)))
        #expect(column(.claude, fresh) == expected)
        let stale = try overview(claude: quota(.claude, age: hour, headline: weekly(77, resetIn: -1)))
        #expect(column(.claude, stale) == expected)
    }

    @Test
    func noDisplayableValueShowsADashNeverZero() throws {
        let expected = WidgetQuotaColumn(
            title: "Claude",
            figure: "—",
            fraction: nil,
            level: nil,
            isDimmed: false,
            detail: "Quota unavailable",
            accessibilityLabel: "Claude, quota unavailable"
        )
        #expect(column(.claude, nil) == expected)
        #expect(column(.claude, try overview()) == expected)
        let withoutHeadline = try overview(claude: quota(.claude, age: minute, headline: nil))
        #expect(column(.claude, withoutHeadline) == expected)
        let future = try overview(claude: quota(.claude, age: -minute, headline: weekly(77, resetIn: day)))
        #expect(column(.claude, future) == expected)
    }

    @Test
    func theColourLevelFollowsTheShownWholePercent() throws {
        func shown(_ remaining: Double) throws -> (String, WidgetRemainingLevel?) {
            let projection = try overview(claude: quota(.claude, age: minute, headline: weekly(remaining, resetIn: day)))
            let value = column(.claude, projection)
            return (value.figure, value.level)
        }
        #expect(try shown(19.6) == ("20%", .normal))
        #expect(try shown(19.4) == ("19%", .low))
        #expect(try shown(9.5) == ("10%", .low))
        #expect(try shown(9.4) == ("9%", .critical))
    }

    @Test
    func aLowOrCriticalColumnNamesItsLevelInWordsAndInTheSpokenLabel() throws {
        func shown(_ remaining: Double, age: TimeInterval = minute, resetIn: TimeInterval = day) throws -> WidgetQuotaColumn {
            column(.claude, try overview(claude: quota(.claude, age: age, headline: weekly(remaining, resetIn: resetIn))))
        }
        #expect(try shown(19).levelText == "Low")
        #expect(try shown(19).accessibilityLabel == "Claude, 19 percent remaining, low, weekly, resets in 1 day")
        #expect(try shown(9).levelText == "Critical")
        #expect(try shown(9).accessibilityLabel == "Claude, 9 percent remaining, critical, weekly, resets in 1 day")
        #expect(try shown(20).levelText == nil)
        #expect(try shown(20).accessibilityLabel == "Claude, 20 percent remaining, weekly, resets in 1 day")
        // A reading past its reset says nothing about the level.
        let dimmed = try shown(5, resetIn: -1)
        #expect(dimmed.isDimmed)
        #expect(dimmed.levelText == nil)
        #expect(dimmed.accessibilityLabel.contains("critical") == false)
    }

    @Test
    func theWholeColumnContentTakesOneOpacityAndTheFableTextIsNotExempt() throws {
        let fresh = try overview(claude: quota(.claude, age: minute, headline: weekly(72, resetIn: day), fable: fable(54, resetIn: day)))
        let lastKnown = try overview(claude: quota(.claude, age: 20 * minute, headline: weekly(72, resetIn: day), fable: fable(54, resetIn: day)))
        #expect(column(.claude, fresh).contentOpacity == 1)
        #expect(column(.claude, lastKnown).fable != nil)
        #expect(column(.claude, lastKnown).contentOpacity == 0.45)
        // The widget keeps its own last-known opacity; the app's menu-bar value is 0.55.
        #expect(WidgetQuotaColumn.dimmedOpacity == 0.45)
    }

    @Test
    func aLastKnownReadingIsDimmedAndStillNamesItsLevel() throws {
        let age = 20 * minute
        let projection = try overview(claude: quota(.claude, age: age, headline: weekly(15, resetIn: day)))
        let time = shortText(referenceDate.addingTimeInterval(-age), includingDate: false)
        let value = column(.claude, projection)
        #expect(value.isDimmed)
        #expect(value.showsLevel)
        #expect(value.levelText == "Low")
        #expect(value.accessibilityLabel == "Claude, 15 percent remaining, low, last known, checked \(time)")
    }

    @Test
    func aReadingAwaitingAFreshValueStaysSilentAboutItsLevel() throws {
        let projection = try overview(claude: quota(.claude, age: minute, headline: weekly(5, resetIn: -1)))
        let value = column(.claude, projection)
        #expect(value.isDimmed)
        #expect(!value.showsLevel)
        #expect(value.levelText == nil)
    }

    @Test
    func theSpokenLevelFollowsThePercentAheadOfTheWindowAndFable() throws {
        let projection = try overview(claude: quota(
            .claude, age: minute, headline: weekly(9, resetIn: day), fable: fable(71.4, resetIn: day)))
        #expect(column(.claude, projection).accessibilityLabel
            == "Claude, 9 percent remaining, critical, weekly, resets in 1 day, Fable 71 percent remaining")
        let stale = try overview(claude: quota(.claude, age: hour, headline: weekly(15, resetIn: day)))
        #expect(column(.claude, stale).accessibilityLabel.hasPrefix("Claude, 15 percent remaining, low, last known, checked "))
    }

    @Test
    func aLowOrCriticalCodexColumnNamesItsLevelToo() throws {
        func shown(_ remaining: Double) throws -> WidgetQuotaColumn {
            column(.codex, try overview(codex: quota(.codex, age: minute, headline: primary(remaining, resetIn: nil))))
        }
        #expect(try shown(19).levelText == "Low")
        #expect(try shown(19).accessibilityLabel == "Codex, 19 percent remaining, low, primary")
        #expect(try shown(9).levelText == "Critical")
        #expect(try shown(9).accessibilityLabel == "Codex, 9 percent remaining, critical, primary")
        #expect(try shown(20).levelText == nil)
        #expect(try shown(20).accessibilityLabel == "Codex, 20 percent remaining, primary")
    }

    @Test
    func aColumnWithoutAFigureHasNoLevelText() throws {
        #expect(column(.claude, try overview()).levelText == nil)
    }

    @Test
    func aNonFiniteValueIsUnavailableWithoutReachingTheConversion() throws {
        // A validated projection never carries these, so the row is built directly.
        for bad in [Double.nan, .infinity, -.infinity] {
            let row = try quota(.claude, age: minute, headline: weekly(bad, resetIn: day))
            #expect(WidgetPresentation.quotaStatus(row, now: referenceDate) == .unavailable)
        }
        let over = try quota(.claude, age: minute, headline: weekly(150, resetIn: day))
        #expect(WidgetPresentation.quotaStatus(over, now: referenceDate) == .fresh(weekly(150, resetIn: day)))
    }

    @Test
    func theShownWholePercentIsRoundedAndClampedToZeroThroughOneHundred() {
        #expect(WidgetPresentation.wholePercent(.nan) == nil)
        #expect(WidgetPresentation.wholePercent(.infinity) == nil)
        #expect(WidgetPresentation.wholePercent(-.infinity) == nil)
        #expect(WidgetPresentation.wholePercent(150) == 100)
        #expect(WidgetPresentation.wholePercent(100.4) == 100)
        #expect(WidgetPresentation.wholePercent(-5) == 0)
        #expect(WidgetPresentation.wholePercent(19.6) == 20)
        #expect(WidgetPresentation.wholePercent(9.5) == 10)
        #expect(WidgetPresentation.wholePercent(0) == 0)
    }

    // MARK: Empty state

    @Test
    func theEmptyStateShowsWithoutAProjectionOrWithNothingToShow() throws {
        let expected = WidgetEmptyState(
            title: "Nothing to show yet",
            message: "Open Needlbar to check your AI quota.",
            accessibilityLabel: "Needlbar. Nothing to show yet. Open Needlbar to check your AI quota."
        )
        #expect(WidgetPresentation.emptyState(nil, now: referenceDate) == expected)
        #expect(WidgetPresentation.emptyState(try overview(), now: referenceDate) == expected)
    }

    @Test
    func theEmptyStateStaysHiddenWhileAnythingCanBeShown() throws {
        let claudeOnly = try overview(claude: quota(.claude, age: minute, headline: weekly(77, resetIn: day)))
        #expect(WidgetPresentation.emptyState(claudeOnly, now: referenceDate) == nil)
        let codexOnly = try overview(codex: quota(.codex, age: minute, headline: primary(85, resetIn: day)))
        #expect(WidgetPresentation.emptyState(codexOnly, now: referenceDate) == nil)
        let lastKnown = try overview(claude: quota(.claude, age: hour, headline: weekly(77, resetIn: day)))
        #expect(WidgetPresentation.emptyState(lastKnown, now: referenceDate) == nil)
        let footerOnly = try footerProjection(additional: todayUsage(.gemini, tokens: 700, cost: "2.00"))
        #expect(WidgetPresentation.todayFooter(footerOnly, now: referenceDate) != nil)
        #expect(WidgetPresentation.emptyState(footerOnly, now: referenceDate) == nil)
    }

    // MARK: Fable text

    @Test
    func theFableTextShowsTheWholePercentBesideAFreshFigure() throws {
        for resetIn in [6 * day, nil] as [TimeInterval?] {
            let projection = try overview(claude: quota(
                .claude, age: minute, headline: weekly(77, resetIn: 6 * day + 3 * hour), fable: fable(71.4, resetIn: resetIn)
            ))
            #expect(column(.claude, projection) == WidgetQuotaColumn(
                title: "Claude",
                figure: "77%",
                fraction: 0.77,
                level: .normal,
                isDimmed: false,
                detail: "Weekly · resets in 6d",
                fable: WidgetFableText(text: "Fable 71%", level: .normal),
                accessibilityLabel: "Claude, 77 percent remaining, weekly, resets in 6 days, Fable 71 percent remaining"
            ))
            #expect(column(.codex, projection).fable == nil)
        }
    }

    @Test
    func theFableTextIsShownAsReportedEvenAboveTheHeadline() throws {
        let projection = try overview(claude: quota(.claude, age: minute, headline: weekly(12, resetIn: day), fable: fable(90, resetIn: day)))
        let value = column(.claude, projection)
        #expect(value.figure == "12%")
        #expect(value.level == .low)
        #expect(value.fable == WidgetFableText(text: "Fable 90%", level: .normal))
    }

    @Test
    func aStaleColumnKeepsTheFableTextAndTheCaptionCarriesTheAge() throws {
        let age = 20 * minute
        let projection = try overview(claude: quota(.claude, age: age, headline: weekly(77, resetIn: day), fable: fable(71, resetIn: day)))
        let time = shortText(referenceDate.addingTimeInterval(-age), includingDate: false)
        let value = column(.claude, projection)
        #expect(value.detail == "Last known · \(time)")
        #expect(value.fable == WidgetFableText(text: "Fable 71%", level: .normal))
        #expect(value.accessibilityLabel == "Claude, 77 percent remaining, last known, checked \(time), Fable 71 percent remaining")
    }

    @Test
    func aPassedHeadlineResetDimsTheFigureButNotTheFableText() throws {
        let projection = try overview(claude: quota(.claude, age: minute, headline: weekly(77, resetIn: -1), fable: fable(71, resetIn: day)))
        let value = column(.claude, projection)
        #expect(value.isDimmed)
        #expect(value.detail == "Awaiting fresh reading")
        #expect(value.fable == WidgetFableText(text: "Fable 71%", level: .normal))
        #expect(value.accessibilityLabel == "Claude, 77 percent remaining, awaiting fresh reading, Fable 71 percent remaining")
    }

    @Test
    func aPassedFableResetShowsADashWhateverTheHeadlineState() throws {
        let awaiting = WidgetFableText(text: "Fable —", level: nil)
        // A low value, so a colour here would mean the old percent was still judged.
        let fresh = try overview(claude: quota(.claude, age: minute, headline: weekly(77, resetIn: day), fable: fable(5, resetIn: -1)))
        #expect(column(.claude, fresh).fable == awaiting)
        #expect(column(.claude, fresh).accessibilityLabel
            == "Claude, 77 percent remaining, weekly, resets in 1 day, Fable awaiting fresh reading")

        let exactlyAtTheReset = try overview(claude: quota(.claude, age: minute, headline: weekly(77, resetIn: day), fable: fable(5, resetIn: 0)))
        #expect(column(.claude, exactlyAtTheReset).fable == awaiting)

        let stale = try overview(claude: quota(.claude, age: hour, headline: weekly(77, resetIn: day), fable: fable(5, resetIn: -1)))
        #expect(column(.claude, stale).fable == awaiting)
        #expect(column(.claude, stale).accessibilityLabel.hasSuffix(", Fable awaiting fresh reading"))

        let bothPassed = try overview(claude: quota(.claude, age: minute, headline: weekly(77, resetIn: -1), fable: fable(5, resetIn: -1)))
        #expect(column(.claude, bothPassed).fable == awaiting)
        #expect(column(.claude, bothPassed).accessibilityLabel
            == "Claude, 77 percent remaining, awaiting fresh reading, Fable awaiting fresh reading")
    }

    @Test
    func theFableTextIsHiddenWithoutAValueOrWithoutAFigure() throws {
        let withoutFable = try overview(claude: quota(.claude, age: minute, headline: weekly(77, resetIn: day)))
        #expect(column(.claude, withoutFable).fable == nil)
        #expect(column(.claude, withoutFable).accessibilityLabel == "Claude, 77 percent remaining, weekly, resets in 1 day")

        #expect(column(.claude, nil).fable == nil)

        // The column shows a dash: no headline, or a last successful time after now.
        let withoutHeadline = try overview(claude: quota(.claude, age: minute, headline: nil, fable: fable(71, resetIn: day)))
        #expect(column(.claude, withoutHeadline).figure == "—")
        #expect(column(.claude, withoutHeadline).fable == nil)
        #expect(column(.claude, withoutHeadline).accessibilityLabel == "Claude, quota unavailable")
        let future = try overview(claude: quota(.claude, age: -minute, headline: weekly(77, resetIn: day), fable: fable(71, resetIn: day)))
        #expect(column(.claude, future).figure == "—")
        #expect(column(.claude, future).fable == nil)
    }

    @Test
    func theFableColourFollowsTheShownWholePercent() throws {
        func shown(_ remaining: Double) throws -> WidgetFableText? {
            let projection = try overview(claude: quota(.claude, age: minute, headline: weekly(77, resetIn: day), fable: fable(remaining, resetIn: day)))
            return column(.claude, projection).fable
        }
        #expect(try shown(99.6) == WidgetFableText(text: "Fable 100%", level: .normal))
        #expect(try shown(19.5) == WidgetFableText(text: "Fable 20%", level: .normal))
        #expect(try shown(19.4) == WidgetFableText(text: "Fable 19%", level: .low))
        #expect(try shown(9.5) == WidgetFableText(text: "Fable 10%", level: .low))
        #expect(try shown(9.4) == WidgetFableText(text: "Fable 9%", level: .critical))
        #expect(try shown(0.4) == WidgetFableText(text: "Fable 0%", level: .critical))
    }

    // MARK: Footer

    @Test
    func theFooterSumsOnlyProvidersWhoseTodayIsCurrent() throws {
        let projection = try overview(
            usage: [
                todayUsage(.claude, tokens: 1_234, cost: "1.25"),
                todayUsage(.codex, tokens: 878, cost: "2.50"),
                todayUsage(.cursor, tokens: 5_000, cost: "9.00", on: referenceDate.addingTimeInterval(-day)),
            ],
            today: WidgetTodaySummary(completeness: .complete, totalTokens: 7_112, estimatedCostUSD: Decimal(string: "12.75"))
        )
        #expect(WidgetPresentation.todayFooter(projection, now: referenceDate)
            == WidgetTodayFooter(tokens: "Today 2.1K tokens", cost: "$3.75"))
    }

    @Test
    func aNormalAdditionalRowIsAddedToTheFooter() throws {
        let projection = try footerProjection(additional: todayUsage(.gemini, tokens: 700, cost: "2.00"))
        #expect(WidgetPresentation.todayFooter(projection, now: referenceDate)
            == WidgetTodayFooter(tokens: "Today 730 tokens", cost: "$5.00"))
    }

    @Test
    func anAdditionalRowWhoseTokensOverflowIsSkippedAndTheFooterStays() throws {
        let projection = try footerProjection(additional: todayUsage(.gemini, tokens: UInt64.max, cost: "1.00"))
        #expect(WidgetPresentation.todayFooter(projection, now: referenceDate)
            == WidgetTodayFooter(tokens: "Today 30 tokens", cost: "$3.00"))
    }

    @Test
    func anAdditionalRowWhoseCostCannotBeAddedIsSkippedAndTheFooterStays() throws {
        let projection = try footerProjection(additional: todayUsage(.gemini, tokens: 700, cost: "1e120"))
        #expect(WidgetPresentation.todayFooter(projection, now: referenceDate)
            == WidgetTodayFooter(tokens: "Today 30 tokens", cost: "$3.00"))
    }

    @Test
    func theFooterIsHiddenWithoutACurrentContributor() throws {
        #expect(WidgetPresentation.todayFooter(nil, now: referenceDate) == nil)
        #expect(WidgetPresentation.todayFooter(try overview(), now: referenceDate) == nil)
        let yesterdayOnly = try overview(
            usage: [
                todayUsage(.claude, tokens: 10, cost: "1.00", on: referenceDate.addingTimeInterval(-day)),
                noUsage(.codex),
                noUsage(.cursor),
            ],
            today: WidgetTodaySummary(completeness: .partial, totalTokens: 10, estimatedCostUSD: Decimal(string: "1.00"))
        )
        #expect(WidgetPresentation.todayFooter(yesterdayOnly, now: referenceDate) == nil)
    }

    // MARK: Reloads

    @Test
    func theNextCountdownChangeIsTheNextWholeDayOrHourBeforeTheReset() {
        func change(_ seconds: TimeInterval) -> Date? {
            WidgetPresentation.nextCountdownChange(until: referenceDate.addingTimeInterval(seconds), now: referenceDate)
        }
        #expect(change(3 * day + 5 * minute) == referenceDate.addingTimeInterval(5 * minute))
        #expect(change(2 * hour + 10 * minute) == referenceDate.addingTimeInterval(10 * minute))
        #expect(change(2 * hour) == referenceDate)
        #expect(change(59 * minute) == nil)
        #expect(change(0) == nil)
    }

    @Test
    func theNextReloadIncludesAFreshColumnsCountdownStep() throws {
        let hours = try overview(claude: quota(.claude, age: 0, headline: weekly(77, resetIn: 2 * hour + 10 * minute)))
        #expect(nextReload(hours) == referenceDate.addingTimeInterval(10 * minute))
        let days = try overview(codex: quota(.codex, age: 0, headline: primary(85, resetIn: 3 * day + 5 * minute)))
        #expect(nextReload(days) == referenceDate.addingTimeInterval(5 * minute))
    }

    @Test
    func aStaleColumnAddsNoCountdownStep() throws {
        let projection = try overview(claude: quota(.claude, age: 30 * minute, headline: weekly(77, resetIn: 2 * hour + 10 * minute)))
        #expect(nextReload(projection) == referenceDate.addingTimeInterval(2 * hour + 10 * minute))
    }

    @Test
    func aFutureFableResetIsAReloadDeadlineAndAPassedOneIsNot() throws {
        // No headline reset, so the only other deadline is the 20-minute freshness boundary.
        let ahead = try overview(claude: quota(.claude, age: 0, headline: weekly(77, resetIn: nil), fable: fable(71, resetIn: 10 * minute)))
        #expect(nextReload(ahead) == referenceDate.addingTimeInterval(10 * minute))
        let passed = try overview(claude: quota(.claude, age: 0, headline: weekly(77, resetIn: nil), fable: fable(71, resetIn: -minute)))
        #expect(nextReload(passed) == referenceDate.addingTimeInterval(20 * minute))
        let none = try overview(claude: quota(.claude, age: 0, headline: weekly(77, resetIn: nil), fable: fable(71, resetIn: nil)))
        #expect(nextReload(none) == referenceDate.addingTimeInterval(20 * minute))
    }

    @Test
    func theFableResetAddsNoCountdownStep() throws {
        // A headline reset 2 h 10 min away adds a step at 10 minutes; the same Fable reset must not.
        let projection = try overview(claude: quota(.claude, age: 0, headline: weekly(77, resetIn: nil), fable: fable(71, resetIn: 2 * hour + 10 * minute)))
        #expect(nextReload(projection) == referenceDate.addingTimeInterval(20 * minute))
    }

    @Test
    func theNextReloadIsNeverSoonerThanOneMinute() throws {
        let nearBoundary = try overview(claude: quota(.claude, age: 20 * minute - 10, headline: weekly(77, resetIn: nil)))
        #expect(nextReload(nearBoundary) == referenceDate.addingTimeInterval(minute))
        let onTheHour = try overview(claude: quota(.claude, age: 0, headline: weekly(77, resetIn: 2 * hour)))
        #expect(nextReload(onTheHour) == referenceDate.addingTimeInterval(minute))
    }

    // MARK: Plan usage unavailable

    @Test
    func planUsageUnavailableAsksToSignInWithTheLastCheckedTimeAndDims() throws {
        let age = 30 * minute
        let projection = try overview(claude: quota(
            .claude, age: age, stream: .stale, headline: weekly(77, resetIn: day), staleReason: .planUsageUnavailable
        ))
        let time = shortText(referenceDate.addingTimeInterval(-age), includingDate: false)
        #expect(column(.claude, projection) == WidgetQuotaColumn(
            title: "Claude",
            figure: "77%",
            fraction: 0.77,
            level: .normal,
            isDimmed: true,
            showsLevel: false,
            detail: "Sign in to Claude Code · \(time)",
            compactDetail: "Sign in to Claude Code",
            accessibilityLabel: "Claude, 77 percent remaining, not updating, sign in to Claude Code, last checked \(time)"
        ))
        #expect(WidgetPresentation.quotaStatus(projection.quotaRows[0], now: referenceDate)
            == .planUsageUnavailable(weekly(77, resetIn: day), lastCheckedAt: referenceDate.addingTimeInterval(-age)))
        #expect(column(.codex, projection).compactDetail == nil)
    }

    @Test
    func theSignInCaptionCarriesTheDateLikeLastChecked() throws {
        let checkedAt = referenceDate.addingTimeInterval(-9 * hour)
        let projection = try overview(claude: quota(
            .claude, age: 9 * hour, stream: .stale, headline: weekly(77, resetIn: day), staleReason: .planUsageUnavailable
        ))
        let expected = shortText(checkedAt, includingDate: true)
        #expect(expected != shortText(checkedAt, includingDate: false))
        let value = column(.claude, projection)
        #expect(value.detail == "Sign in to Claude Code · \(expected)")
        #expect(value.compactDetail == "Sign in to Claude Code")
        // The time is spoken even when the shown caption drops it.
        #expect(value.accessibilityLabel.hasSuffix("last checked \(expected)"))
    }

    @Test
    func theSignInCaptionTakesPrecedenceOverAPassedReset() throws {
        let projection = try overview(claude: quota(
            .claude, age: hour, stream: .stale, headline: weekly(77, resetIn: -1), staleReason: .planUsageUnavailable
        ))
        let value = column(.claude, projection)
        #expect(value.isDimmed)
        #expect(value.detail.hasPrefix("Sign in to Claude Code · "))
        #expect(value.compactDetail == "Sign in to Claude Code")
    }

    @Test
    func theFableTextKeepsItsOwnRulesBesideTheSignInCaption() throws {
        let age = 30 * minute
        let time = shortText(referenceDate.addingTimeInterval(-age), includingDate: false)
        let projection = try overview(claude: quota(
            .claude, age: age, stream: .stale, headline: weekly(77, resetIn: day),
            fable: fable(71, resetIn: day), staleReason: .planUsageUnavailable
        ))
        let value = column(.claude, projection)
        #expect(value.fable == WidgetFableText(text: "Fable 71%", level: .normal))
        #expect(value.accessibilityLabel
            == "Claude, 77 percent remaining, not updating, sign in to Claude Code, last checked \(time), Fable 71 percent remaining")
        let passed = try overview(claude: quota(
            .claude, age: age, stream: .stale, headline: weekly(77, resetIn: day),
            fable: fable(71, resetIn: -minute), staleReason: .planUsageUnavailable
        ))
        #expect(column(.claude, passed).fable == WidgetFableText(text: "Fable —", level: nil))
    }

    @Test
    func noOtherColumnHasACompactCaptionAndTheCopyStaysFactual() throws {
        let fresh = try overview(claude: quota(.claude, age: minute, headline: weekly(77, resetIn: day)))
        let stale = try overview(claude: quota(.claude, age: hour, stream: .stale, headline: weekly(77, resetIn: day)))
        let awaitingReset = try overview(claude: quota(.claude, age: minute, headline: weekly(77, resetIn: -1)))
        for projection in [fresh, stale, awaitingReset] {
            #expect(column(.claude, projection).compactDetail == nil)
        }
        #expect(column(.claude, nil).compactDetail == nil)

        let signIn = column(.claude, try overview(claude: quota(
            .claude, age: hour, stream: .stale, headline: weekly(77, resetIn: day), staleReason: .planUsageUnavailable
        )))
        let text = "\(signIn.detail) \(signIn.compactDetail ?? "") \(signIn.accessibilityLabel)"
        for forbidden in ["token", "signed out", "automatically"] {
            #expect(!text.localizedCaseInsensitiveContains(forbidden), "\(forbidden)")
        }
    }
}

private let referenceDate = Date(timeIntervalSince1970: 1_800_000_000)
private let minute: TimeInterval = 60
private let hour: TimeInterval = 3_600
private let day: TimeInterval = 86_400

private let posix = Locale(identifier: "en_US_POSIX")

private var utc: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}

private func weekly(_ remaining: Double, resetIn seconds: TimeInterval?) -> WidgetQuotaHeadline {
    WidgetQuotaHeadline(id: .claudeWeekly, remainingPercent: remaining, resetsAt: seconds.map { referenceDate.addingTimeInterval($0) })
}

private func primary(_ remaining: Double, resetIn seconds: TimeInterval?) -> WidgetQuotaHeadline {
    WidgetQuotaHeadline(id: .codexPrimary, remainingPercent: remaining, resetsAt: seconds.map { referenceDate.addingTimeInterval($0) })
}

private func fable(_ remaining: Double, resetIn seconds: TimeInterval?) -> WidgetFableReading {
    WidgetFableReading(remainingPercent: remaining, resetsAt: seconds.map { referenceDate.addingTimeInterval($0) })
}

private func quota(
    _ provider: WidgetProvider,
    age: TimeInterval,
    stream: WidgetStreamState = .fresh,
    headline: WidgetQuotaHeadline?,
    fable: WidgetFableReading? = nil,
    staleReason: WidgetQuotaStaleReason? = nil
) throws -> WidgetQuotaRow {
    try WidgetQuotaRow(
        provider: provider,
        stream: stream,
        lastSuccessfulAt: referenceDate.addingTimeInterval(-age),
        headline: headline,
        fable: fable,
        staleReason: staleReason
    )
}

private func noUsage(_ provider: WidgetProvider) -> WidgetUsageRow {
    WidgetUsageRow(provider: provider, stream: .unavailable, localDayKey: nil, utcOffsetSeconds: nil, lastSuccessfulAt: nil, todayTokens: nil, todayCostUSD: nil)
}

private func todayUsage(_ provider: WidgetProvider, tokens: UInt64, cost: String, on date: Date = referenceDate) -> WidgetUsageRow {
    let (dayKey, offset) = currentDayAndOffset(date)
    return WidgetUsageRow(provider: provider, stream: .fresh, localDayKey: dayKey, utcOffsetSeconds: offset, lastSuccessfulAt: referenceDate, todayTokens: tokens, todayCostUSD: Decimal(string: cost))
}

/// Claude, Codex and Cursor at 10 tokens and one dollar each, plus one additional row.
private func footerProjection(additional: WidgetUsageRow) throws -> WidgetProjection {
    let usage: [WidgetUsageRow] = [
        todayUsage(.claude, tokens: 10, cost: "1.00"),
        todayUsage(.codex, tokens: 10, cost: "1.00"),
        todayUsage(.cursor, tokens: 10, cost: "1.00"),
    ]
    let today = WidgetTodaySummary(completeness: .complete, totalTokens: 30, estimatedCostUSD: Decimal(string: "3.00"))
    let rows: [WidgetUsageRow] = [additional]
    return try WidgetProjection(
        quotaRows: [
            try WidgetQuotaRow(provider: .claude, stream: .unavailable, lastSuccessfulAt: nil, headline: nil),
            try WidgetQuotaRow(provider: .codex, stream: .unavailable, lastSuccessfulAt: nil, headline: nil),
        ],
        usageRows: usage,
        today: today,
        additionalUsageRows: rows
    )
}

private func overview(
    claude: WidgetQuotaRow? = nil,
    codex: WidgetQuotaRow? = nil,
    usage: [WidgetUsageRow]? = nil,
    today: WidgetTodaySummary? = nil
) throws -> WidgetProjection {
    try WidgetProjection(
        quotaRows: [
            try claude ?? WidgetQuotaRow(provider: .claude, stream: .unavailable, lastSuccessfulAt: nil, headline: nil),
            try codex ?? WidgetQuotaRow(provider: .codex, stream: .unavailable, lastSuccessfulAt: nil, headline: nil),
        ],
        usageRows: usage ?? [noUsage(.claude), noUsage(.codex), noUsage(.cursor)],
        today: today ?? WidgetTodaySummary(completeness: .unavailable, totalTokens: nil, estimatedCostUSD: nil)
    )
}

private func column(_ provider: WidgetProvider, _ projection: WidgetProjection?) -> WidgetQuotaColumn {
    WidgetPresentation.quotaColumn(for: provider, in: projection, now: referenceDate, calendar: utc, locale: posix)
}

private func shortText(_ date: Date, includingDate: Bool) -> String {
    let formatter = DateFormatter()
    formatter.calendar = utc
    formatter.timeZone = utc.timeZone
    formatter.locale = posix
    formatter.dateStyle = includingDate ? .short : .none
    formatter.timeStyle = .short
    return formatter.string(from: date)
}

private func currentDayAndOffset(_ date: Date) -> (String, Int) {
    let zone = TimeZone.current
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    let formatter = DateFormatter()
    formatter.calendar = calendar
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = zone
    formatter.dateFormat = "yyyy-MM-dd"
    return (formatter.string(from: date), zone.secondsFromGMT(for: date))
}

private func nextReload(_ projection: WidgetProjection) -> Date {
    WidgetPresentation.nextDeadline(after: referenceDate, projection: projection, calendar: utc)
}
