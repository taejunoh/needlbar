# A calmer Claude row on the dashboard — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** With a current reading, the dashboard's Claude row for the metric Remaining is three lines instead of six: the figure, "Quota remaining" with "Fable 8%" at the right of the same line, and **Quota details**. **Check now**, a new **View Claude usage** link and the Claude API **Check balance** link are inside **Quota details**; **Check now** is on the row only while automatic checks are off, after a run that left a failure reason, or without a reading. Fable takes a line of its own only when its state differs from the figure's. As approved in `docs/superpowers/specs/2026-12-01-calmer-claude-row-design.md`.

**Architecture:** Everything is in the app target. `SystemDashboardPresentation.AIProvider` gains two flags, `checkNowOnRow` and `claudeUsageLinkInDetails`, and `FableQuotaDetail` gains `placement` and `captionAccessibilityValue`; all four are computed in the presentation model, so they are tested without a view. `compactClaudeQuotaRow` in `SystemDashboardPopoverView` reads them: it shows the check controls only while `checkNowOnRow`, draws Fable beside the caption inside a `ViewThatFits` that falls back to a Fable line of its own, and moves the Claude API lines into a new action block inside the disclosure. `standardProviderRow` (Claude for every other metric, Codex, Cursor), `ProviderPopoverPresentation`, `QuotaFigureTexts`, the figure selection, Settings, the menu bar, the widget, the Claude schedule and every existing string do not change.

**Tech Stack:** Swift 6 (CI: Xcode 16.2 with Swift 6.0), Swift Testing (`@Test`, `#expect`), SwiftUI for the row, AppKit for the hosted tests. No Rust, bridge, `NeedlbarCore`, widget-extension or schema change.

## Global Constraints

Authoritative spec: `docs/superpowers/specs/2026-12-01-calmer-claude-row-design.md` (commit `675ec85`). The user approved it with the open points of its §10 accepted as drafted, so they are decisions. Approval of this plan authorizes implementation on a branch only; merge, installation, tag and release each still need the user's separate request.

- **Swift 6.0 on CI.** The local toolchain is newer and more lenient. Use the code as written: every multi-statement `switch` uses explicit `return`, and no argument list ends with a comma.
- **Environment.** Run every command from the repository root after `export PATH="$HOME/.cargo/bin:$PATH" MACOSX_DEPLOYMENT_TARGET=14.0`.
- **Narrow tests.** Use `make swift-test SWIFT_TEST_FILTER=<name>`; bare `swift test` does not link, because the tests need the bridge built with its test feature. Each run rebuilds that bridge and cleans the Swift build, so it takes about five minutes: give it a timeout of at least ten and do not interrupt it. A filter with `|` is passed as `SWIFT_TEST_FILTER='"A|B"'`. Filters are regular expressions matched against type and function names, not `@Suite` display names; `dashboard[A-Z]` below picks up the top-level test functions of `SystemDashboardPopoverTests.swift`, the top-level `dashboard…` functions of `MenuBarControllerTests.swift` and one suite, `MenuPanelPlacementTests`, through its function names. `MenuBarControllerTests` picks up the tests inside the suite type of that name.
- **Full gate.** `make test` at the end (Task 5). It needs `rg` on `PATH`; on the maintainer's Mac `$HOME/.cargo/bin` provides it. Never type a bare `rg` in an interactive shell: in the maintainer's zsh profile `rg` is a function that starts Claude Code. This plan's own searches use `/usr/bin/grep`.
- **Acceptance build.** `make acceptance-test` is for changes to acceptance code. No task touches `Sources/Needlbar/Acceptance/` or `Tests/NeedlbarTests/AcceptanceFixtureTests.swift`, so no task runs it (Decisions 16 records one run in the scratch clone).
- **Layers (AGENTS.md).** The flags live in the app target's presentation model and the layout in its view. Nothing here touches `NeedlbarCore`, Rust, the bridge or the widget extension.
- **No credential reads.** Never read `~/.claude/.credentials.json`, `~/.claude.json`, `auth.json`, Keychain items or cookies. Never read or print anything under `~/Library/Application Support/Needlbar/`. Every test uses synthetic snapshots, and the test closures only count calls.
- **Never run** `claude`, `codex`, `make package`, `make smoke`, or any built Needlbar app. Never install, push, merge, tag or release.
- **README contract.** New `README.md` text contains no version string such as `0.3.15`; `scripts/tests/notarize-app-tests.sh` aborts with `historical fixture: … text remains` otherwise. It also rejects the phrase `Prepared for the next release`. Say "prepared and not yet released" or "not yet released". The paragraph at `README.md:331-338` is pinned and is not edited.
- **STATUS contract.** New `docs/STATUS.md` text repeats no run ID, asset ID, commit hash, `releases/tag/` or `report 0.3.`; the decoys in `scripts/tests/notarize-app-tests.sh` rewrite the first occurrence.
- **Widget search guard.** `scripts/tests/widget-extension-search-guard-tests.sh` and `scripts/tests/widget-extension-tests.sh` reject `NeedlbarCore`, `CNeedlbar`, `Rust`, `Keychain` and `URLSession` in widget sources, comments included. This plan changes nothing under `Sources/NeedlbarWidgetSupport/` or `WidgetExtension/`.
- **Copy, exactly as the spec.** On the caption line: `Fable` and the percent, for example `Fable 8%`, or `Fable —`. Spoken value: `8% remaining`, `8% remaining, last known`, `unavailable`. The new link: `View Claude usage`. The disclosure keeps the label `Quota details` and gains the hint `Shows when quota was checked, Check now and links`. Every other string on the row is the one in the code today and is not retyped: `Check now`, `Turn on`, `Automatic checks are off.`, `Check balance`, `Retry`, `Couldn't open Claude usage. Try again.`, `Couldn't open billing page. Try again.`
- **Commits.** Stage only the files each commit step lists. Never `git add -A` or `git add .`: untracked local notes such as `.superpowers/` stay out. Every commit message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Line numbers** are from `675ec85`, the commit the task chain starts from. Every quoted "replace" text occurs exactly once in its file at the point its task reaches it. Where a file is changed by more than one task, the later task's text is quoted as the earlier task left it.

---

## Decisions Settled From The Code

1. **All four values are computed in the model.** `SystemDashboardPresentation` already takes `now` and `claudeAutomaticChecksOff` (`SystemDashboardModel.swift:192-197`), so the placement rules are tested at one fixed time with no view (`ClaudeRowPlacementTests`). The view only reads them.
2. **`checkNowOnRow` reads the raw failure reason.** `quotaFailureReasonText` is `nil` while a status-line window is recent (`ProviderPopoverView.swift:128`), although the `/usage` run did fail. The flag reads `providerSnapshot?.claudeQuotaFailureReason`, which the store sets on a failed run and clears on the next reading (`ProviderSnapshotStore.swift:77, 105-107`). `checkNowIsOnTheRowAfterAFailedRun` covers both cases for all eight reasons.
3. **"No reading" is `figure.reading == nil`.** That is true for a missing Claude snapshot too, because the model then builds an empty figure (`SystemDashboardModel.swift:266-267`), and after every shown limit has reset.
4. **Placement lives on `FableQuotaDetail`.** `fableDetail` is the only place that knows whether there is a Fable window at all, so it decides, and gains one parameter, `figureIsLastKnown`. A missing Fable value is `captionLine` unless it carries a reason; that is the "Fable —" the user accepted (spec §10).
5. **The row for another metric shows no Fable lines, whatever the spec says.** `fableDetail` returns `nil` unless the metric is Remaining (`SystemDashboardModel.swift:358`), and the standard row is used for Claude only when it is not (`:305`, `SystemDashboardPopoverView.swift:349-353`). The "Fable weekly" block in `standardProviderRow` (`:617-639`) is therefore never reached for any provider. The spec's §2 and §11 say that row keeps its Fable lines; there are none to keep. The block is left as it is, and `theRowForAnotherMetricKeepsItsControlsAndHasNoDisclosure` pins the controls only.
6. **`ViewThatFits` wraps two complete variants of lines 2 to 5.** The fallback moves Fable from the caption line to below the awaiting line and the usage-failure line, so the choice cannot be made inside the caption line alone. Both variants hold the same awaiting and failure texts, which fit at the panel's width, so only the caption beside Fable decides. The measuring host and the visible host are both 312 points wide, and the test measures the fallback state to show they agree.
7. **What the hosted accessibility tree shows.** Found by hosting the view in the scratch clone: a closed `DisclosureGroup` contributes no children, so "not visible while closed" is tested directly; the disclosure keeps the role `AXDisclosureTriangle` and the label "Quota details" with the hint applied; `DashboardMetricText` appears as `AXUnknown` with an empty label and value, so a Fable line of its own is recognised by its plain "Fable" text; and the caption-line element, given the static-text trait, appears as `AXStaticText` with the label "Fable" and the spoken value.
8. **Hosted fixtures are built against the wall clock.** `SystemDashboardModel.init` projects at `.now` and the open view re-projects every second, so a fixture with fixed dates is never current. The fixtures take `now`; the model tests pass a fixed one and the hosted tests pass `Date()`.
9. **A second existing test changes.** The spec's §11 lists one (`SystemDashboardPopoverTests.swift:22-49`). `dashboardBillingFailureAndRecoveryResizeThePresentedPanel` (`MenuBarControllerTests.swift:487-521`) opens the real panel with the Claude API link on and expects a billing failure to resize it. With the link inside a closed disclosure nothing resizes, so the test fails. It keeps its subject, a failure resizing the presented panel, by giving Claude the metric Usage, whose row still carries the line. The compact row's own rule, open height changes and closed height does not, is covered by `failuresInsideDetailsChangeTheOpenHeightAndNotTheClosedOne` and by the changed test at `:22-49`.
10. **One timing test gets a fixed clock.** `aPressOnTheStatusItemAgainstTheTopEdgeOfTheScreenClosesTheDashboardOnce` (`MenuBarControllerTests.swift:649-681`) sends a press, awaits it, and then performs the item's action, relying on the controller's real 0.5-second closing-press window (`MenuBarController.swift:124-126, 499`). The await resumes only after whatever else is queued on the main actor. In the scratch clone it failed in one of two whole-suite runs at `675ec85`, before any change, and in seven of nine with this plan's hosted suite added. Task 2 sets the controller's clock in that test, exactly as the test after it does (`:695-696`); with that, five whole-suite runs in a row passed. No product code changes. This is outside the spec; it is here because this plan's tests make an existing flake likely enough to block the gate.
11. **The hosted loops are kept light.** Each hosted view holds the main actor for about a tenth of a second. The two tests that walk every state yield between views, and they host two failure reasons, not all eight; the model test covers all eight.
12. **The hint is a modifier on the disclosure.** `.accessibilityHint` on the `DisclosureGroup` leaves the hosted tree as it was. Whether VoiceOver speaks it there cannot be tested without VoiceOver, so it is a manual check, and spec §8 says to drop the modifier if it is not spoken.
13. **The Claude API lines are moved, not shared.** The compact row's block (`SystemDashboardPopoverView.swift:453-473`) moves into the new `claudeDetailActions`; `standardProviderRow` keeps its own identical block (`:596-616`) untouched, so that row cannot change.
14. **The action block is a sibling of the text block.** The text block keeps `caption2` and the secondary colour on its own inner stack; the buttons sit outside it with the `caption` font and borderless style the row's buttons have today, six points below.
15. **Fable's own line moves above the check controls** (spec §4): values first, then controls. Today the controls come first (`:435-451`).
16. **The acceptance build was run once in the scratch clone,** although no acceptance code changes, because it passes no automatic-checks preference and so takes the "not off" path: `make acceptance-test` passed, 10 tests. In that build **Check now** is on the row only after a failure or without a reading.
17. **The README bullet is written for the merged state.** The section "Merged, not yet released" (`README.md:54-77`) describes `main`; the bullet becomes true when this branch is merged, as the other bullets did. The Fable sentence in the dated "System monitor" section gains "Not yet released", as the sentence about the Claude symbol in the same section already has.
18. **Two existing lines pass 120 columns after re-indenting** and are left as they are: the "Last known · … remaining" line that moves one level deeper inside the details, and the `DateFormatter` line in `fableDetail`, which is unchanged.
19. **Verified while writing this plan.** Tasks 1 to 4 were applied in order to a scratch clone of `675ec85`, built with the test bridge on Swift 6.4.2 (not CI's 6.0) and committed there with the staging lists below. Each Step 2 failed as quoted and each Step 4 passed with the counts given, run as `swift test --filter` against the test bridge; `make swift-test` was run once, with the four-name filter of Task 3 Step 4, and printed the line that step expects. After Task 4 the whole Swift suite passed (app tests 551 in 42 suites, core tests 474 in 21 suites), `make acceptance-test` passed (10 tests) and `bash scripts/tests/notarize-app-tests.sh` passed with Task 4's documents. Two deliberate breaks were caught: with the `if provider.checkNowOnRow` guard removed, five tests of `ClaudeRowLayoutTests` failed, among them `everyStateShowsExactlyOneCheckNowAndOneUsageLink`; with the `ViewThatFits` replaced by its first variant, `fableDropsToItsOwnLineWhenTheCaptionLeavesNoRoom` failed. The row was also rendered off screen to an image in nine states, and three of the images were looked at (the open details, the failed row with checks off, and the fallback): "Fable 8%" ends on the same right edge as the figure above it. `make test` was not run there, because the scratch clone holds the vendored crate as a plain copy and not as a submodule; Task 5 runs the gate in the real checkout.

---

## File Structure

| File | Role | Change |
|---|---|---|
| `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift` | `checkNowOnRow`, `claudeUsageLinkInDetails`, `FableQuotaDetail.placement`, `captionAccessibilityValue` | Modified (Task 1) |
| `Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift` | Check controls only while needed, the action block inside the disclosure (Task 2); Fable on the caption line (Task 3) | Modified (Tasks 2, 3) |
| `Sources/Needlbar/Modules/Provider/ProviderPopoverView.swift` | The translator comment on "Check now" | Modified (Task 2) |
| `Tests/NeedlbarTests/ClaudeRowPlacementTests.swift` | The four model values, and the fixtures the hosted tests share | Created (Task 1) |
| `Tests/NeedlbarTests/ClaudeRowLayoutTests.swift` | The hosted row: where the controls and Fable are, failed opens, measured heights | Created (Task 2), extended (Task 3) |
| `Tests/NeedlbarTests/SystemDashboardPopoverTests.swift` | The billing failure is measured with the disclosure open | Modified (Task 2) |
| `Tests/NeedlbarTests/MenuBarControllerTests.swift` | The panel-resize test uses the row that still carries the line; the closing-click test gets a fixed clock | Modified (Task 2) |
| `README.md`, `docs/providers/claude.md`, `docs/HANDOFF.md`, `docs/STATUS.md` | Records | Modified (Task 4) |

Every task ends with a commit, and every commit leaves the tree building and its own tests passing. Task 2 needs Task 1's flags; Task 3 needs Task 2's row. After Task 1 nothing on screen has changed. After Task 2 the controls have moved and Fable still has its own line. Run them in the order given.

---

### Task 1: The model says where Check now, the usage link and Fable go

**Files:**
- Modify: `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift:95-98, 180-182, 286-288, 305-306, 354-368, 372-374, 381-385`
- Test (create): `Tests/NeedlbarTests/ClaudeRowPlacementTests.swift`

**Interfaces:**
- Consumes: `SystemDashboardPresentation.init(snapshot:configuration:claudeAutomaticChecksOff:now:)` (`SystemDashboardModel.swift:192-197`); inside it `providerSnapshot`, `popover`, `figure`, `isClaude` and `figureIsLastKnown` (`:256-272`); `ProviderPopoverPresentation.authenticationAction` and `fableFailureReasonText` (`ProviderPopoverView.swift:66, 174-177`); `ClaudeCheckNowActionTests.allReasons` (`Tests/NeedlbarTests/ClaudeCheckNowActionTests.swift:18-22`). None of them changes.
- Produces:
  - `SystemDashboardPresentation.AIProvider.checkNowOnRow: Bool` and `claudeUsageLinkInDetails: Bool`.
  - `SystemDashboardPresentation.FableQuotaDetail.Placement` (`captionLine`, `ownLine`), `placement: Placement` and `captionAccessibilityValue: String`.
  - Test fixtures used again in Tasks 2 and 3: `ClaudeRowPlacementTests.claude(age:status:reason:fable:mainWindows:weeklyUsed:sessionResetsAt:weeklyResetsAt:statusLine:hasQuota:usageStatus:now:)`, `recentStatusLine(now:)`, `combined(_:now:)`, `configuration(metric:apiBillingLink:)`.

The rules are spec §3. `checkNowOnRow` is true for Claude while automatic checks are off, while the snapshot carries a failure reason, or while the figure has no reading. `claudeUsageLinkInDetails` is true for Claude exactly when the headline has no usage button. Fable is on the caption line unless it has a reason of its own or only one of Fable and the figure is last known; a missing Fable value without a reason is on the caption line.

- [ ] **Step 1: Write the failing tests**

Twelve tests and the fixtures. The fixture is Session 34%, Weekly 80% and Fable 8% remaining, read `age` seconds before `now`.

Create `Tests/NeedlbarTests/ClaudeRowPlacementTests.swift` with

```swift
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
```

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER=ClaudeRowPlacementTests > "${TMPDIR:-/tmp}/needlbar-row-t1.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-row-t1.log" | head -n 8
```

Expected: `exit 2` and compile errors such as `error: value of type 'ClaudeRowPlacementTests.Row' (aka 'SystemDashboardPresentation.AIProvider') has no member 'checkNowOnRow'` and `error: value of type 'SystemDashboardPresentation.FableQuotaDetail' has no member 'placement'`.

- [ ] **Step 3: Write the implementation**

Seven replacements in one file. The two new fields of `FableQuotaDetail`:

In `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift`, replace

```swift
        public let statusText: String?
        public let lastCheckedText: String?

        public var compactStatusText: String? {
```

with

```swift
        public let statusText: String?
        public let lastCheckedText: String?
        /// Where the compact Claude row shows Fable: beside the caption while its
        /// state is the main figure's, on a line of its own when the two differ.
        public let placement: Placement
        /// What VoiceOver says after "Fable" while it sits on the caption line.
        public let captionAccessibilityValue: String

        public enum Placement: Equatable, Sendable { case captionLine, ownLine }

        public var compactStatusText: String? {
```

The two new fields of `AIProvider`:

In `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift`, replace

```swift
        public let compactQuotaLabel: String
        public let showsCompactClaudeQuota: Bool
    }
```

with

```swift
        public let compactQuotaLabel: String
        public let showsCompactClaudeQuota: Bool
        /// Claude only. True: the compact row shows the check controls on the row.
        /// False: "Check now" is inside Quota details.
        public let checkNowOnRow: Bool
        /// Claude only. True: Quota details holds the "View Claude usage" link,
        /// because the headline does not.
        public let claudeUsageLinkInDetails: Bool
    }
```

The call passes whether the figure is last known:

In `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift`, replace

```swift
                fable: Self.fableDetail(
                    provider: provider, metric: preference.metric, snapshot: providerSnapshot,
                    failureReasonText: popover.fableFailureReasonText, now: now),
```

with

```swift
                fable: Self.fableDetail(
                    provider: provider, metric: preference.metric, snapshot: providerSnapshot,
                    failureReasonText: popover.fableFailureReasonText,
                    figureIsLastKnown: figureIsLastKnown, now: now),
```

The two flags, at the end of the `AIProvider(` call:

In `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift`, replace

```swift
                showsCompactClaudeQuota: provider == .claude && preference.metric == .remaining
            )
```

with

```swift
                showsCompactClaudeQuota: provider == .claude && preference.metric == .remaining,
                // Age alone does not bring the button back: with automatic checks on,
                // opening the dashboard has already started a run.
                checkNowOnRow: isClaude && (claudeAutomaticChecksOff
                    || providerSnapshot?.claudeQuotaFailureReason != nil
                    || figure.reading == nil),
                claudeUsageLinkInDetails: isClaude && popover.authenticationAction == nil
            )
```

`fableDetail` takes the new parameter, and a missing Fable value gets its placement:

In `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift`, replace

```swift
        snapshot: ProviderSnapshot?,
        failureReasonText: String?,
        now: Date
    ) -> FableQuotaDetail? {
        guard provider == .claude, metric == .remaining else { return nil }
        guard let snapshot, let window = ClaudeQuotaPresentationSelector.select(snapshot: snapshot, now: now).fable else {
            return FableQuotaDetail(
                remaining: "—",
                resetCaption: String(localized: "Reset unavailable"),
                freshness: .unavailable,
                isLastKnown: false,
                statusText: failureReasonText,
                lastCheckedText: nil
            )
        }
```

with

```swift
        snapshot: ProviderSnapshot?,
        failureReasonText: String?,
        figureIsLastKnown: Bool,
        now: Date
    ) -> FableQuotaDetail? {
        guard provider == .claude, metric == .remaining else { return nil }
        guard let snapshot, let window = ClaudeQuotaPresentationSelector.select(snapshot: snapshot, now: now).fable else {
            return FableQuotaDetail(
                remaining: "—",
                resetCaption: String(localized: "Reset unavailable"),
                freshness: .unavailable,
                isLastKnown: false,
                statusText: failureReasonText,
                lastCheckedText: nil,
                // A missing value never takes a line unless it has a reason to show.
                placement: failureReasonText == nil ? .captionLine : .ownLine,
                captionAccessibilityValue: "unavailable"
            )
        }
```

A Fable value that is there:

In `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift`, replace

```swift
        let hasSafeClaudeFallbackReason = snapshot.claudeQuotaFailureReason != nil
        return FableQuotaDetail(
            remaining: MetricFormatter.quotaRemaining(window.remainingPercent),
```

with

```swift
        let hasSafeClaudeFallbackReason = snapshot.claudeQuotaFailureReason != nil
        let remaining = MetricFormatter.quotaRemaining(window.remainingPercent)
        // On the caption line Fable borrows the caption's state, so it sits there
        // only while the two agree and it has no reason of its own.
        let sharesTheFigureState = failureReasonText == nil && window.isLastKnown == figureIsLastKnown
        return FableQuotaDetail(
            remaining: remaining,
```

In `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift`, replace

```swift
            lastCheckedText: window.isLastKnown
                ? window.observedAt.map { DateFormatter.localizedString(from: $0, dateStyle: .medium, timeStyle: .short) }
                : nil
        )
    }
```

with

```swift
            lastCheckedText: window.isLastKnown
                ? window.observedAt.map { DateFormatter.localizedString(from: $0, dateStyle: .medium, timeStyle: .short) }
                : nil,
            placement: sharesTheFigureState ? .captionLine : .ownLine,
            captionAccessibilityValue: window.isLastKnown
                ? "\(remaining) remaining, last known"
                : "\(remaining) remaining"
        )
    }
```

- [ ] **Step 4: Run the tests and see them pass**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"ClaudeRowPlacementTests|ClaudeCheckNowActionTests|ClaudeAutomaticChecksDashboardTests|DashboardQuotaFigureTests|dashboard[A-Z]"' > "${TMPDIR:-/tmp}/needlbar-row-t1.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-row-t1.log" | head -n 8
```

Expected: `exit 0` and `✔ Test run with 89 tests in 5 suites passed` (the 12 new tests and the 77 that already read these rows, which show the new fields broke nothing).

- [ ] **Step 5: Commit**

```bash
git add Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift \
  Tests/NeedlbarTests/ClaudeRowPlacementTests.swift
git commit -m "feat(dashboard): the model places Check now, the usage link and Fable in the Claude row" \
  -m "The dashboard's Claude row gains checkNowOnRow (automatic checks off, a failure reason, or no reading), claudeUsageLinkInDetails (true exactly when the headline has no usage button) and, on the Fable detail, a placement and the value VoiceOver hears on the caption line. Fable is placed on the caption line unless it has a reason of its own or only one of Fable and the figure is last known. Nothing reads the new values yet, so the row is unchanged." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Check now and the Claude API link move inside Quota details

**Files:**
- Modify: `Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift:356-360, 435-475, 485-519`
- Modify: `Sources/Needlbar/Modules/Provider/ProviderPopoverView.swift:22`
- Test (create): `Tests/NeedlbarTests/ClaudeRowLayoutTests.swift`
- Test (modify): `Tests/NeedlbarTests/SystemDashboardPopoverTests.swift:32-38`
- Test (modify): `Tests/NeedlbarTests/MenuBarControllerTests.swift:490-493, 661-671`

**Interfaces:**
- Consumes: `checkNowOnRow`, `claudeUsageLinkInDetails` and the fixtures from Task 1; in the view `claudeCheckControls(_:)` (`SystemDashboardPopoverView.swift:359-380`), `performClaudeUsageAction()` (`:652-655`), `performAPIBillingAction(_:)` (`:644-650`), `onClaudeCheckNow`, `billingState` and `claudeUsageState`; `SystemDashboardPopoverLayout.quotaDetailsExpanded` and `SystemDashboardPopoverMeasurement.naturalHeight(for:layout:billingState:claudeUsageState:)` (`SystemDashboardPopoverSizing.swift:41-70`); `AccessibilityHostedView` (`items`, `buttons`, `staticTexts`, `press`); `FakeUptime` and `MenuBarController.uptime` (`MenuBarControllerTests.swift:1510-1512`, `MenuBarController.swift:126`). None of their signatures changes.
- Produces:
  - `SystemDashboardPopoverView.claudeDetailActions(_:)`, private.
  - Test helpers used again in Task 3: `ClaudeRowLayoutTests.hosted(_:checksOff:expanded:metric:apiBillingLink:linksOpen:body:)`, `model(_:checksOff:metric:apiBillingLink:)`, `height(_:expanded:billing:usage:)`, `index(_:where:)`, `states(now:)`.

The compact row shows the check controls only while `checkNowOnRow`. Inside the disclosure, under the unchanged text lines, a new block holds whichever of **Check now** and **View Claude usage** is not on the row, the usage link's failure message, and the Claude API line with its failure message and **Retry** (spec §5 and §6). Fable keeps its own line until Task 3.

- [ ] **Step 1: Write the failing tests**

Ten tests in a new file. Two of them pass before the implementation and pin what must not change: a row that needs a check still runs it from the row, and the row for another metric keeps its controls.

Create `Tests/NeedlbarTests/ClaudeRowLayoutTests.swift` with

```swift
import AppKit
import Foundation
import SwiftUI
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// The compact Claude row as it is drawn (spec 2026-12-01 "calmer Claude row" §4
// to §6 and §9). The real SwiftUI view is hosted and read through its
// accessibility tree. The open dashboard projects at the wall clock, so every
// fixture is built against it. Everything is synthetic: nothing here runs
// `claude` or opens a page. The closures count calls and stop there.
@Suite(.serialized, .timeLimit(.minutes(1)))
@MainActor
struct ClaudeRowLayoutTests {
    typealias Fixtures = ClaudeRowPlacementTests
    typealias Row = SystemDashboardPresentation.AIProvider

    static let checkNow = "Check now"
    static let turnOn = "Turn on"
    static let usageLink = "View Claude usage"
    static let checkBalance = "Check balance in Claude API"
    static let retry = "Retry opening Claude API billing page"
    static let usageFailure = "Couldn't open Claude usage. Try again."
    static let billingFailure = "Couldn't open billing page. Try again."

    // MARK: - Where the controls are

    @Test func aCurrentRowShowsNoControlsWhileDetailsAreClosed() throws {
        try Self.hosted(try Fixtures.claude(now: Date()), expanded: false, apiBillingLink: true) { hosted, _, row in
            #expect(!row.checkNowOnRow)
            for title in [Self.checkNow, Self.turnOn, Self.usageLink, Self.checkBalance] {
                #expect(!hosted.buttons.contains(title), "\(title) \(hosted.buttons)")
            }
            #expect(!hosted.staticTexts.contains("Claude API"), "\(hosted.staticTexts)")
            #expect(Self.index(hosted) { $0.role == "AXDisclosureTriangle" && $0.label == "Quota details" } != nil)
        }
    }

    @Test func openDetailsHoldCheckNowTheUsageLinkAndTheAPILink() throws {
        try Self.hosted(try Fixtures.claude(now: Date()), expanded: true, apiBillingLink: true) { hosted, counts, _ in
            for title in [Self.checkNow, Self.usageLink, Self.checkBalance] {
                #expect(hosted.buttons.filter { $0 == title }.count == 1, "\(title) \(hosted.buttons)")
            }
            // The text lines first, then the controls in the order of spec §5.
            let lastChecked = try #require(Self.index(hosted) { $0.value.hasPrefix("Last checked ") })
            let check = try #require(Self.index(hosted) { $0.label == Self.checkNow })
            let usage = try #require(Self.index(hosted) { $0.label == Self.usageLink })
            let balance = try #require(Self.index(hosted) { $0.label == Self.checkBalance })
            #expect(lastChecked < check)
            #expect(check < usage)
            #expect(usage < balance)

            try hosted.press(Self.checkNow)
            #expect(counts.checks == 1)
            #expect(counts.usage == 0)
            try hosted.press(Self.usageLink)
            #expect(counts.usage == 1)
            try hosted.press(Self.checkBalance)
            #expect(counts.billing == 1)
            #expect(counts.checks == 1, "each control reaches its own closure only")
            #expect(counts.turnOns == 0)
            #expect(counts.others == 0)
        }
    }

    @Test func everyStateShowsExactlyOneCheckNowAndOneUsageLink() async throws {
        for state in try Self.states(now: Date()) {
            for checksOff in [false, true] {
                try Self.hosted(state.claude, checksOff: checksOff, expanded: true) { hosted, _, _ in
                    #expect(hosted.buttons.filter { $0 == Self.checkNow }.count == 1,
                            "\(state.name) off=\(checksOff) \(hosted.buttons)")
                    #expect(hosted.buttons.filter { $0 == Self.usageLink }.count == 1,
                            "\(state.name) off=\(checksOff) \(hosted.buttons)")
                }
                // Hosting holds the main actor; let tests in other suites take a turn.
                await Task.yield()
            }
        }
    }

    @Test func checkNowIsOnTheRowExactlyWhenTheModelSaysSo() async throws {
        for state in try Self.states(now: Date()) {
            for checksOff in [false, true] {
                try Self.hosted(state.claude, checksOff: checksOff, expanded: false) { hosted, _, row in
                    let name = "\(state.name) off=\(checksOff) \(hosted.buttons)"
                    #expect(hosted.buttons.contains(Self.checkNow) == row.checkNowOnRow, "\(name)")
                    #expect(hosted.buttons.contains(Self.turnOn) == checksOff, "\(name)")
                    #expect(hosted.staticTexts.contains("Automatic checks are off.") == checksOff, "\(name)")
                    // The headline keeps its usage button exactly as before.
                    #expect(hosted.buttons.contains(Self.usageLink) == !row.claudeUsageLinkInDetails, "\(name)")
                }
                await Task.yield()
            }
        }
    }

    @Test func aRowThatNeedsACheckStillRunsItFromTheRow() throws {
        let now = Date()
        let failed = try Fixtures.claude(
            age: 3_600, status: .error(message: "failed", lastSuccessfulAt: now.addingTimeInterval(-3_600)),
            reason: .couldNotUpdateQuota, now: now)
        try Self.hosted(failed, expanded: false) { hosted, counts, _ in
            try hosted.press(Self.checkNow)
            #expect(counts.checks == 1)
            #expect(counts.usage == 0)
            #expect(counts.others == 0)
        }
    }

    // MARK: - Failed opens

    @Test func aFailedUsageOpenShowsItsMessageUnderTheLinkThatFailed() throws {
        let now = Date()
        // The link is inside the details: so is the message.
        try Self.hosted(
            try Fixtures.claude(now: now), expanded: true, apiBillingLink: true, linksOpen: false
        ) { hosted, counts, _ in
            #expect(!hosted.staticTexts.contains(Self.usageFailure))
            try hosted.press(Self.usageLink)
            #expect(counts.usage == 1)
            #expect(hosted.staticTexts.filter { $0 == Self.usageFailure }.count == 1, "\(hosted.staticTexts)")
            let link = try #require(Self.index(hosted) { $0.label == Self.usageLink })
            let message = try #require(Self.index(hosted) { $0.value == Self.usageFailure })
            let api = try #require(Self.index(hosted) { $0.value == "Claude API" })
            #expect(link < message)
            #expect(message < api)
        }
        // The link is on the headline: the message stays on the row, above the disclosure.
        try Self.hosted(try Fixtures.claude(age: 3_600, now: now), expanded: true, linksOpen: false) { hosted, _, _ in
            try hosted.press(Self.usageLink)
            #expect(hosted.staticTexts.filter { $0 == Self.usageFailure }.count == 1, "\(hosted.staticTexts)")
            let message = try #require(Self.index(hosted) { $0.value == Self.usageFailure })
            let disclosure = try #require(Self.index(hosted) { $0.role == "AXDisclosureTriangle" })
            #expect(message < disclosure)
        }
    }

    @Test func aFailedBillingOpenShowsItsMessageAndRetryInsideDetails() throws {
        try Self.hosted(
            try Fixtures.claude(now: Date()), expanded: true, apiBillingLink: true, linksOpen: false
        ) { hosted, counts, _ in
            try hosted.press(Self.checkBalance)
            #expect(counts.billing == 1)
            #expect(hosted.staticTexts.filter { $0 == Self.billingFailure }.count == 1, "\(hosted.staticTexts)")
            #expect(hosted.buttons.filter { $0 == Self.retry }.count == 1, "\(hosted.buttons)")
            let disclosure = try #require(Self.index(hosted) { $0.role == "AXDisclosureTriangle" })
            let balance = try #require(Self.index(hosted) { $0.label == Self.checkBalance })
            let message = try #require(Self.index(hosted) { $0.value == Self.billingFailure })
            let retry = try #require(Self.index(hosted) { $0.label == Self.retry })
            #expect(disclosure < balance)
            #expect(balance < message)
            #expect(message < retry)
            try hosted.press(Self.retry)
            #expect(counts.billing == 2)
            #expect(counts.checks == 0)
            #expect(counts.usage == 0)
        }
    }

    // MARK: - Height

    @Test func failuresInsideDetailsChangeTheOpenHeightAndNotTheClosedOne() throws {
        let now = Date()
        var billingFailed = DashboardAPIBillingLinkState()
        billingFailed.recordOpenResult(false, for: .claude)
        var usageFailed = DashboardClaudeUsageLinkState()
        usageFailed.recordOpenResult(false)

        let current = Self.model(try Fixtures.claude(now: now), apiBillingLink: true)
        let closed = try Self.height(current, expanded: false)
        let open = try Self.height(current, expanded: true)
        #expect(open > closed)
        #expect(try Self.height(current, expanded: false, billing: billingFailed) == closed)
        #expect(try Self.height(current, expanded: false, usage: usageFailed) == closed)
        #expect(try Self.height(current, expanded: true, billing: billingFailed) > open)
        #expect(try Self.height(current, expanded: true, usage: usageFailed) > open)

        // While the headline holds the usage link its failure is on the row.
        let aged = Self.model(try Fixtures.claude(age: 3_600, now: now), apiBillingLink: true)
        let agedClosed = try Self.height(aged, expanded: false)
        #expect(try Self.height(aged, expanded: false, usage: usageFailed) > agedClosed)
        #expect(try Self.height(aged, expanded: false, billing: billingFailed) == agedClosed)
    }

    @Test func aRowThatNeedsACheckIsTallerThanOneThatDoesNot() throws {
        let now = Date()
        let aged = try Self.height(Self.model(try Fixtures.claude(age: 3_600, now: now)), expanded: false)
        let failed = try Self.height(Self.model(try Fixtures.claude(
            age: 3_600, status: .error(message: "failed", lastSuccessfulAt: now.addingTimeInterval(-3_600)),
            reason: .couldNotUpdateQuota, now: now)), expanded: false)
        let off = try Self.height(
            Self.model(try Fixtures.claude(age: 3_600, now: now), checksOff: true), expanded: false)
        #expect(failed > aged, "Check now takes a line")
        #expect(off > failed, "and the checks-off caption another")
    }

    // MARK: - Another metric

    @Test func theRowForAnotherMetricKeepsItsControlsAndHasNoDisclosure() throws {
        try Self.hosted(
            try Fixtures.claude(now: Date()), expanded: false, metric: .usage, apiBillingLink: true
        ) { hosted, counts, row in
            #expect(!row.showsCompactClaudeQuota)
            #expect(!row.checkNowOnRow, "the model says details, and this row has none")
            #expect(hosted.buttons.filter { $0 == Self.checkNow }.count == 1, "\(hosted.buttons)")
            #expect(hosted.buttons.filter { $0 == Self.checkBalance }.count == 1, "\(hosted.buttons)")
            #expect(hosted.staticTexts.contains("Claude API"))
            #expect(Self.index(hosted) { $0.role == "AXDisclosureTriangle" } == nil)
            try hosted.press(Self.checkNow)
            #expect(counts.checks == 1)
        }
    }
}

// MARK: - Fixtures

extension ClaudeRowLayoutTests {
    @MainActor
    final class Counts {
        var checks = 0
        var usage = 0
        var billing = 0
        var turnOns = 0
        var others = 0
    }

    /// The states the row can be in, built against `now`.
    static func states(now: Date) throws -> [(name: String, claude: ProviderSnapshot?)] {
        let failed = DataStatus.error(message: "failed", lastSuccessfulAt: now.addingTimeInterval(-3_600))
        var states: [(name: String, claude: ProviderSnapshot?)] = [
            ("current", try Fixtures.claude(now: now)),
            ("aged", try Fixtures.claude(age: 3_600, now: now)),
            ("status line", try Fixtures.claude(
                age: 3_600, statusLine: Fixtures.recentStatusLine(now: now), now: now)),
            ("no reading", try Fixtures.claude(hasQuota: false, now: now)),
            ("no snapshot", nil),
        ]
        // Two reasons stand for all of them here; the model test covers every one.
        for reason in [ClaudeQuotaFailureReason.couldNotUpdateQuota, .planUsageUnavailable] {
            states.append(("\(reason)", try Fixtures.claude(age: 3_600, status: failed, reason: reason, now: now)))
        }
        return states
    }

    static func model(
        _ claude: ProviderSnapshot?,
        checksOff: Bool = false,
        metric: AIProviderDisplayMetric = .remaining,
        apiBillingLink: Bool = false
    ) -> SystemDashboardModel {
        SystemDashboardModel(
            snapshot: Fixtures.combined(claude, now: Date()),
            configuration: Fixtures.configuration(metric: metric, apiBillingLink: apiBillingLink),
            claudeAutomaticChecksOff: checksOff)
    }

    static func hosted(
        _ claude: ProviderSnapshot?,
        checksOff: Bool = false,
        expanded: Bool,
        metric: AIProviderDisplayMetric = .remaining,
        apiBillingLink: Bool = false,
        linksOpen: Bool = true,
        body: (AccessibilityHostedView, Counts, Row) throws -> Void
    ) throws {
        let counts = Counts()
        let layout = SystemDashboardPopoverLayout(height: 900)
        layout.quotaDetailsExpanded = expanded
        let model = Self.model(claude, checksOff: checksOff, metric: metric, apiBillingLink: apiBillingLink)
        let row = try #require(model.presentation.ai.first { $0.provider == .claude })
        let view = SystemDashboardPopoverView(
            model: model,
            layout: layout,
            onShowSettings: { counts.others += 1 },
            onShowAnalytics: { counts.others += 1 },
            onProviderAction: { _ in counts.others += 1 },
            onAPIBillingAction: { _ in counts.billing += 1; return linksOpen },
            onClaudeUsageAction: { counts.usage += 1; return linksOpen },
            onClaudeCheckNow: { counts.checks += 1 },
            onClaudeAutomaticChecksTurnOn: { counts.turnOns += 1 })
        try AccessibilityHostedView(view, body: { try body($0, counts, row) })
    }

    static func height(
        _ model: SystemDashboardModel,
        expanded: Bool,
        billing: DashboardAPIBillingLinkState = .init(),
        usage: DashboardClaudeUsageLinkState = .init()
    ) throws -> CGFloat {
        let layout = SystemDashboardPopoverLayout(height: SystemDashboardPanelSizing.fallbackHeight)
        layout.quotaDetailsExpanded = expanded
        return try #require(SystemDashboardPopoverMeasurement.naturalHeight(
            for: model, layout: layout, billingState: billing, claudeUsageState: usage))
    }

    static func index(
        _ hosted: AccessibilityHostedView, where matches: (AccessibilityHostedView.Item) -> Bool
    ) -> Int? {
        hosted.items.firstIndex(where: matches)
    }
}
```

The existing height test measured the Claude API failure with the disclosure closed.

In `Tests/NeedlbarTests/SystemDashboardPopoverTests.swift`, replace

```swift
    let normalHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model))
    var failedBillingState = DashboardAPIBillingLinkState()
    failedBillingState.recordOpenResult(false, for: .claude)
    let failureHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(
        for: model, billingState: failedBillingState
    ))
    #expect(failureHeight > normalHeight)
```

with

```swift
    // The Claude API line and its failure are inside Quota details: they are
    // measured with the disclosure open, and closed a failure changes nothing.
    let open = SystemDashboardPopoverLayout(height: SystemDashboardPanelSizing.fallbackHeight)
    open.quotaDetailsExpanded = true
    let normalHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model, layout: open))
    var failedBillingState = DashboardAPIBillingLinkState()
    failedBillingState.recordOpenResult(false, for: .claude)
    let failureHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(
        for: model, layout: open, billingState: failedBillingState
    ))
    #expect(failureHeight > normalHeight)
    let closedHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(for: model))
    let closedFailureHeight = try #require(SystemDashboardPopoverMeasurement.naturalHeight(
        for: model, billingState: failedBillingState
    ))
    #expect(closedFailureHeight == closedHeight)
```

The controller test that expects a billing failure to resize the presented panel moves to the row that still carries the line (Decisions 9).

In `Tests/NeedlbarTests/MenuBarControllerTests.swift`, replace

```swift
    monitor.ai[.claude]?.apiBillingLinkVisible = true
    configuration.setSystemMonitor(monitor)
    let presenter = FakeMenuPanelPresenter()
    var outcomes = [false, true]
```

with

```swift
    monitor.ai[.claude]?.apiBillingLinkVisible = true
    // The row for another metric keeps the Claude API line on the row. The compact
    // row holds it inside Quota details, where a failure resizes only an open
    // disclosure (ClaudeRowLayoutTests).
    monitor.ai[.claude]?.metric = .usage
    configuration.setSystemMonitor(monitor)
    let presenter = FakeMenuPanelPresenter()
    var outcomes = [false, true]
```

The closing-click test gets a fixed clock (Decisions 10). `FakeUptime` is already in this file.

In `Tests/NeedlbarTests/MenuBarControllerTests.swift`, replace

```swift
            panelPresenter: presenter,
            onOverviewShown: { opens += 1 }
        )

        await controller.refresh()
        let overview = try #require(factory.created.first)
        overview.performAction()
        #expect(await eventually { presenter.presentCount == 1 })
        #expect(opens == 1)

        // One click on the item while the dashboard is shown. Where the menu bar
```

with

```swift
            panelPresenter: presenter,
            onOverviewShown: { opens += 1 }
        )
        // A fixed clock: the press and the action below are one click, however
        // long a busy main actor keeps this test waiting between them.
        let clock = FakeUptime()
        controller.uptime = { clock.now }

        await controller.refresh()
        let overview = try #require(factory.created.first)
        overview.performAction()
        #expect(await eventually { presenter.presentCount == 1 })
        #expect(opens == 1)

        // One click on the item while the dashboard is shown. Where the menu bar
```

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"ClaudeRowLayoutTests|dashboardBilling"' > "${TMPDIR:-/tmp}/needlbar-row-t2.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘ Test [a-zA-Z]+\(\) failed|Test run with' "${TMPDIR:-/tmp}/needlbar-row-t2.log" | head -n 12
```

Expected: `exit 2`, no `error:` line, and `✘ Test run with 12 tests in 1 suite failed`. Nine tests fail: `dashboardBillingLinkIsVisibleOnlyWhenOptedInAndMeasured`, `aCurrentRowShowsNoControlsWhileDetailsAreClosed`, `openDetailsHoldCheckNowTheUsageLinkAndTheAPILink`, `everyStateShowsExactlyOneCheckNowAndOneUsageLink`, `checkNowIsOnTheRowExactlyWhenTheModelSaysSo`, `aFailedUsageOpenShowsItsMessageUnderTheLinkThatFailed`, `aFailedBillingOpenShowsItsMessageAndRetryInsideDetails`, `failuresInsideDetailsChangeTheOpenHeightAndNotTheClosedOne` and `aRowThatNeedsACheckIsTallerThanOneThatDoesNot`. Three pass already: `aRowThatNeedsACheckStillRunsItFromTheRow`, `theRowForAnotherMetricKeepsItsControlsAndHasNoDisclosure` and `dashboardBillingFailureAndRecoveryResizeThePresentedPanel`.

- [ ] **Step 3: Write the implementation**

The comment on the check controls says when the compact row shows them:

In `Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift`, replace

```swift
    /// On its own line, so "View Claude usage" keeps its place and its width.
    /// While automatic checks are off, a neutral caption sits above it and
    /// "Turn on" beside it.
    @ViewBuilder
    private func claudeCheckControls(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
```

with

```swift
    /// On its own line, so "View Claude usage" keeps its place and its width.
    /// While automatic checks are off, a neutral caption sits above it and
    /// "Turn on" beside it. The compact Claude row shows these only while
    /// `checkNowOnRow`; otherwise its "Check now" is inside Quota details.
    @ViewBuilder
    private func claudeCheckControls(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
```

In the compact row the controls become conditional and the Claude API lines leave the row. The Fable line between them is unchanged here.

In `Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift`, replace

```swift
            claudeCheckControls(provider)

            if let fable = provider.fable {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    HStack(spacing: 4) {
                        Text("Fable")
                        if let status = fable.compactStatusText {
                            Text("· \(status)")
                                .accessibilityLabel(status)
                        }
                    }
                    .foregroundStyle(fable.statusText == nil ? Color.secondary : Color.orange)
                    Spacer(minLength: 8)
                    DashboardMetricText(value: .init("\(fable.remaining) remaining"))
                }
                .font(.caption)
            }

            if let action = provider.apiBillingAction {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(action.providerLabel)
                    Spacer(minLength: 8)
                    Button("Check balance") { performAPIBillingAction(action) }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .accessibilityLabel("Check balance in \(action.providerLabel)")
                }
                .font(.caption)
                if billingState.showsFailure(for: action.provider) {
                    Text(billingState.failureMessage)
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .accessibilityLabel(billingState.failureMessage)
                    Button("Retry") { performAPIBillingAction(action) }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .accessibilityLabel("Retry opening \(action.providerLabel) billing page")
                }
            }

            DisclosureGroup(
```

with

```swift
            if provider.checkNowOnRow {
                claudeCheckControls(provider)
            }

            if let fable = provider.fable {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    HStack(spacing: 4) {
                        Text("Fable")
                        if let status = fable.compactStatusText {
                            Text("· \(status)")
                                .accessibilityLabel(status)
                        }
                    }
                    .foregroundStyle(fable.statusText == nil ? Color.secondary : Color.orange)
                    Spacer(minLength: 8)
                    DashboardMetricText(value: .init("\(fable.remaining) remaining"))
                }
                .font(.caption)
            }

            DisclosureGroup(
```

The disclosure's content becomes the text block and, under it, the action block; the new function follows the row. The text lines themselves are the same, one level deeper.

In `Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift`, replace

```swift
            ) {
                VStack(alignment: .leading, spacing: 3) {
                    if let source = provider.quotaSourceText {
                        Text(source)
                    }
                    if provider.quotaIsLastKnown {
                        Text(provider.quotaLastKnownRemaining.map { "Last known · \($0) remaining" } ?? "Last known")
                    }
                    if provider.quotaUnavailable {
                        Text("Quota unavailable")
                    }
                    if let reason = provider.quotaFailureReasonText {
                        Text(reason)
                            .accessibilityLabel(reason)
                    }
                    if let lastChecked = provider.quotaLastCheckedText {
                        Text("\(provider.quotaObservationLabel) \(lastChecked)")
                    }
                    if let fable = provider.fable {
                        Text(fable.resetCaption)
                        if let checked = fable.lastCheckedText {
                            Text("Fable checked \(checked)")
                        }
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.top, 3)
            }
            .font(.caption2)
        }
        .accessibilityElement(children: .contain)
    }

    private func standardProviderRow(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
```

with

```swift
            ) {
                VStack(alignment: .leading, spacing: 6) {
                    VStack(alignment: .leading, spacing: 3) {
                        if let source = provider.quotaSourceText {
                            Text(source)
                        }
                        if provider.quotaIsLastKnown {
                            Text(provider.quotaLastKnownRemaining.map { "Last known · \($0) remaining" } ?? "Last known")
                        }
                        if provider.quotaUnavailable {
                            Text("Quota unavailable")
                        }
                        if let reason = provider.quotaFailureReasonText {
                            Text(reason)
                                .accessibilityLabel(reason)
                        }
                        if let lastChecked = provider.quotaLastCheckedText {
                            Text("\(provider.quotaObservationLabel) \(lastChecked)")
                        }
                        if let fable = provider.fable {
                            Text(fable.resetCaption)
                            if let checked = fable.lastCheckedText {
                                Text("Fable checked \(checked)")
                            }
                        }
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    claudeDetailActions(provider)
                }
                .padding(.top, 3)
            }
            .font(.caption2)
            .accessibilityHint("Shows when quota was checked, Check now and links")
        }
        .accessibilityElement(children: .contain)
    }

    /// The controls inside Quota details: whichever of "Check now" and "View
    /// Claude usage" is not on the row, then the Claude API link. They are outside
    /// the text block so they do not take its secondary colour. A failed open
    /// shows its message directly under the link that failed.
    @ViewBuilder
    private func claudeDetailActions(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        let checkNow = provider.checkNowOnRow ? nil : provider.checkNowAction
        if checkNow != nil || provider.claudeUsageLinkInDetails || provider.apiBillingAction != nil {
            VStack(alignment: .leading, spacing: 4) {
                if checkNow != nil || provider.claudeUsageLinkInDetails {
                    HStack(spacing: 12) {
                        if let checkNow {
                            Button(checkNow.title) { onClaudeCheckNow() }
                                .buttonStyle(.borderless)
                                .font(.caption)
                                .accessibilityLabel(checkNow.title)
                        }
                        if provider.claudeUsageLinkInDetails {
                            Button("View Claude usage") { performClaudeUsageAction() }
                                .buttonStyle(.borderless)
                                .font(.caption)
                                .accessibilityLabel("View Claude usage")
                        }
                    }
                }
                if provider.claudeUsageLinkInDetails, claudeUsageState.showsFailure {
                    Text(claudeUsageState.failureMessage)
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .accessibilityLabel(claudeUsageState.failureMessage)
                }
                if let action = provider.apiBillingAction {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(action.providerLabel)
                        Spacer(minLength: 8)
                        Button("Check balance") { performAPIBillingAction(action) }
                            .buttonStyle(.borderless)
                            .font(.caption)
                            .accessibilityLabel("Check balance in \(action.providerLabel)")
                    }
                    .font(.caption)
                    if billingState.showsFailure(for: action.provider) {
                        Text(billingState.failureMessage)
                            .font(.caption2)
                            .foregroundStyle(.orange)
                            .accessibilityLabel(billingState.failureMessage)
                        Button("Retry") { performAPIBillingAction(action) }
                            .buttonStyle(.borderless)
                            .font(.caption)
                            .accessibilityLabel("Retry opening \(action.providerLabel) billing page")
                    }
                }
            }
        }
    }

    private func standardProviderRow(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
```

The translator comment on the button's title names where it now appears. The key and the title are unchanged.

In `Sources/Needlbar/Modules/Provider/ProviderPopoverView.swift`, replace

```swift
            comment: "Button that checks Claude quota now instead of waiting for the next automatic check. Shown in the dashboard's Claude row and beside View Claude usage in Settings."
```

with

```swift
            comment: "Button that checks Claude quota now instead of waiting for the next automatic check. Shown in the dashboard's Claude row or its Quota details, and beside View Claude usage in Settings."
```

- [ ] **Step 4: Run the tests and see them pass**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"ClaudeRowLayoutTests|ClaudeCheckNowActionTests|ClaudeAutomaticChecksDashboardTests|MenuBarControllerTests|dashboard[A-Z]"' > "${TMPDIR:-/tmp}/needlbar-row-t2.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-row-t2.log" | head -n 8
```

Expected: `exit 0` and `✔ Test run with 121 tests in 5 suites passed` (the 10 new tests, and every existing test that presses or counts **Check now** on the dashboard, unchanged apart from the three edits of Step 1).

- [ ] **Step 5: Commit**

```bash
git add Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift \
  Sources/Needlbar/Modules/Provider/ProviderPopoverView.swift \
  Tests/NeedlbarTests/ClaudeRowLayoutTests.swift \
  Tests/NeedlbarTests/SystemDashboardPopoverTests.swift \
  Tests/NeedlbarTests/MenuBarControllerTests.swift
git commit -m "feat(dashboard): Check now and the Claude API link move inside Quota details" \
  -m "The compact Claude row shows Check now on the row only while automatic checks are off, after a run that left a failure reason, or without a reading. Otherwise it is inside Quota details, with a View Claude usage link for the state whose headline has none and the Claude API line with its failure message and Retry. A failed open shows its message under the link that failed. The row for another metric is unchanged." \
  -m "Two existing tests follow the move: the billing failure is measured with the disclosure open, and the panel-resize test uses the row that still carries the line. The closing-click test gets a fixed clock; with the real half-second window it failed in whole-suite runs whenever the main actor was busy, before this change as well." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Fable shares the caption line

**Files:**
- Modify: `Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift:411-451` (as Task 2 left that part of the row)
- Test (modify): `Tests/NeedlbarTests/ClaudeRowLayoutTests.swift` (created in Task 2)

**Interfaces:**
- Consumes: `FableQuotaDetail.placement` and `captionAccessibilityValue` from Task 1; the row and the test helpers from Task 2; `DashboardMetricText` (`SystemDashboardDisplayComponents.swift:144-157`), unchanged.
- Produces: `SystemDashboardPopoverView.claudeFigureLines(_:)` and `claudeFigureLines(_:fableOnCaptionLine:fableOnOwnLine:)`, both private.

The lines between the headline and the controls become one group: the caption with "Fable" and its percent at the right, the awaiting line, a failed open of the usage page, and Fable's own line when it has one (spec §4). While the model says `captionLine`, a `ViewThatFits` tries the shared line first and falls back to the own-line form. Fable's own line now comes before the check controls.

- [ ] **Step 1: Write the failing tests**

Four tests go in a new section above `// MARK: - Another metric`. One of them, the fallback when the caption leaves no room, passes before the implementation, because Fable has its own line until then; it fails if the fallback is ever removed.

In `Tests/NeedlbarTests/ClaudeRowLayoutTests.swift`, replace

```swift
    // MARK: - Another metric
```

with

```swift
    // MARK: - Fable

    @Test func fableSharesTheCaptionLineAndIsSpokenWithItsState() throws {
        let now = Date()
        let cases: [(String, ProviderSnapshot, String)] = [
            ("current", try Fixtures.claude(now: now), "8% remaining"),
            ("aged", try Fixtures.claude(age: 3_600, now: now), "8% remaining, last known"),
            ("no Fable value", try Fixtures.claude(fable: false, now: now), "unavailable"),
        ]
        for (name, snapshot, spoken) in cases {
            try Self.hosted(snapshot, expanded: false) { hosted, _, row in
                #expect(row.fable?.placement == .captionLine, "\(name)")
                let fable = hosted.items.filter { $0.label == "Fable" }
                #expect(fable.map(\.value) == [spoken], "\(name) \(hosted.items)")
                #expect(fable.first?.role == "AXStaticText", "\(name)")
                // No line of its own: that form is a plain "Fable" text.
                #expect(!hosted.staticTexts.contains("Fable"), "\(name) \(hosted.staticTexts)")
                // It sits on the caption line, above the disclosure.
                let caption = try #require(Self.index(hosted) { $0.value == row.compactQuotaLabel })
                let shared = try #require(Self.index(hosted) { $0.label == "Fable" })
                let disclosure = try #require(Self.index(hosted) { $0.role == "AXDisclosureTriangle" })
                #expect(caption < shared, "\(name)")
                #expect(shared < disclosure, "\(name)")
            }
        }
    }

    @Test func fableKeepsALineOfItsOwnWhenItsStateDiffersAndSitsAboveTheControls() throws {
        let now = Date()
        let beside = try Fixtures.claude(age: 3_600, statusLine: Fixtures.recentStatusLine(now: now), now: now)
        try Self.hosted(beside, checksOff: true, expanded: false) { hosted, _, row in
            #expect(row.fable?.placement == .ownLine)
            #expect(!hosted.items.contains { $0.label == "Fable" }, "\(hosted.items)")
            #expect(hosted.staticTexts.filter { $0 == "Fable" }.count == 1, "\(hosted.staticTexts)")
            #expect(hosted.staticTexts.contains("Last known · Stale"), "\(hosted.staticTexts)")
            // Values come before controls.
            let fable = try #require(Self.index(hosted) { $0.value == "Fable" })
            let caption = try #require(Self.index(hosted) { $0.value == "Automatic checks are off." })
            let check = try #require(Self.index(hosted) { $0.label == Self.checkNow })
            #expect(fable < caption)
            #expect(caption < check)
        }
    }

    @Test func fableDropsToItsOwnLineWhenTheCaptionLeavesNoRoom() throws {
        let now = Date()
        let long = try Fixtures.claude(
            age: 3_600, status: .requiresAuthentication, usageStatus: .stale(lastSuccessfulAt: now), now: now)
        try Self.hosted(long, expanded: false) { hosted, _, row in
            #expect(row.statusText == "Usage stale · Quota sign-in required")
            #expect(row.fable?.placement == .captionLine, "the model still asks for the caption line")
            #expect(!hosted.items.contains { $0.label == "Fable" }, "\(hosted.items)")
            #expect(hosted.staticTexts.filter { $0 == "Fable" }.count == 1, "\(hosted.staticTexts)")
        }
        // The measuring host makes the same choice, so the panel is sized for it.
        let aged = try Self.height(Self.model(try Fixtures.claude(age: 3_600, now: now)), expanded: false)
        #expect(try Self.height(Self.model(long), expanded: false) > aged)
    }

    @Test func sharingTheCaptionLineKeepsTheRowTheSameHeightAsItAges() throws {
        let now = Date()
        let current = try Self.height(Self.model(try Fixtures.claude(now: now)), expanded: false)
        let aged = try Self.height(Self.model(try Fixtures.claude(age: 3_600, now: now)), expanded: false)
        let noFable = try Self.height(Self.model(try Fixtures.claude(fable: false, now: now)), expanded: false)
        let beside = try Self.height(Self.model(try Fixtures.claude(
            age: 3_600, statusLine: Fixtures.recentStatusLine(now: now), now: now)), expanded: false)
        #expect(aged == current, "no line comes or goes when a reading turns last known")
        #expect(noFable == current)
        #expect(beside > current, "a Fable line of its own costs one line")
    }

    // MARK: - Another metric
```

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER=ClaudeRowLayoutTests > "${TMPDIR:-/tmp}/needlbar-row-t3.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘ Test [a-zA-Z]+\(\) failed|Test run with' "${TMPDIR:-/tmp}/needlbar-row-t3.log" | head -n 8
```

Expected: `exit 2`, no `error:` line, and `✘ Test run with 14 tests in 1 suite failed`. Three tests fail: `fableSharesTheCaptionLineAndIsSpokenWithItsState`, `fableKeepsALineOfItsOwnWhenItsStateDiffersAndSitsAboveTheControls` and `sharingTheCaptionLineKeepsTheRowTheSameHeightAsItAges`.

- [ ] **Step 3: Write the implementation**

In the compact row, the caption, the awaiting line, the usage-failure line and the Fable line give way to one call, and the controls follow it:

In `Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift`, replace

```swift
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(provider.compactQuotaLabel)
                    .foregroundStyle(.secondary)
                if let status = provider.statusText {
                    Text("· \(status)")
                        .foregroundStyle(.orange)
                }
            }
            .font(.caption2)
            if let awaiting = provider.quotaAwaitingText {
                Text(awaiting)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if let action = provider.action,
               case .openClaudeUsage = action,
               claudeUsageState.showsFailure {
                Text(claudeUsageState.failureMessage)
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .accessibilityLabel(claudeUsageState.failureMessage)
            }

            if provider.checkNowOnRow {
                claudeCheckControls(provider)
            }

            if let fable = provider.fable {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    HStack(spacing: 4) {
                        Text("Fable")
                        if let status = fable.compactStatusText {
                            Text("· \(status)")
                                .accessibilityLabel(status)
                        }
                    }
                    .foregroundStyle(fable.statusText == nil ? Color.secondary : Color.orange)
                    Spacer(minLength: 8)
                    DashboardMetricText(value: .init("\(fable.remaining) remaining"))
                }
                .font(.caption)
            }

            DisclosureGroup(
```

with

```swift
            claudeFigureLines(provider)

            if provider.checkNowOnRow {
                claudeCheckControls(provider)
            }

            DisclosureGroup(
```

The two new functions go above `claudeDetailActions`. The second holds the four lines exactly as they were, plus the Fable part of the caption line:

In `Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift`, replace

```swift
    /// The controls inside Quota details: whichever of "Check now" and "View
```

with

```swift
    /// The lines between the headline and the controls: the caption, the awaiting
    /// line, a failed open of the usage page, and Fable. Fable shares the caption
    /// line while its state is the caption's and the two fit side by side;
    /// otherwise it keeps a line of its own, below the others.
    @ViewBuilder
    private func claudeFigureLines(_ provider: SystemDashboardPresentation.AIProvider) -> some View {
        if let fable = provider.fable, fable.placement == .captionLine {
            ViewThatFits(in: .horizontal) {
                claudeFigureLines(provider, fableOnCaptionLine: fable, fableOnOwnLine: nil)
                claudeFigureLines(provider, fableOnCaptionLine: nil, fableOnOwnLine: fable)
            }
        } else {
            claudeFigureLines(provider, fableOnCaptionLine: nil, fableOnOwnLine: provider.fable)
        }
    }

    private func claudeFigureLines(
        _ provider: SystemDashboardPresentation.AIProvider,
        fableOnCaptionLine: SystemDashboardPresentation.FableQuotaDetail?,
        fableOnOwnLine: SystemDashboardPresentation.FableQuotaDetail?
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(provider.compactQuotaLabel)
                    .foregroundStyle(.secondary)
                if let status = provider.statusText {
                    Text("· \(status)")
                        .foregroundStyle(.orange)
                }
                if let fable = fableOnCaptionLine {
                    Spacer(minLength: 8)
                    // No status words and no orange here: on this line Fable's
                    // state is the caption's. VoiceOver is told it in the value.
                    HStack(spacing: 4) {
                        Text("Fable")
                            .foregroundStyle(.secondary)
                        Text(fable.remaining)
                            .fontWeight(.semibold)
                            .monospacedDigit()
                    }
                    .fixedSize()
                    .accessibilityElement(children: .ignore)
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityLabel("Fable")
                    .accessibilityValue(fable.captionAccessibilityValue)
                }
            }
            .font(.caption2)
            if let awaiting = provider.quotaAwaitingText {
                Text(awaiting)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if let action = provider.action,
               case .openClaudeUsage = action,
               claudeUsageState.showsFailure {
                Text(claudeUsageState.failureMessage)
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .accessibilityLabel(claudeUsageState.failureMessage)
            }

            if let fable = fableOnOwnLine {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    HStack(spacing: 4) {
                        Text("Fable")
                        if let status = fable.compactStatusText {
                            Text("· \(status)")
                                .accessibilityLabel(status)
                        }
                    }
                    .foregroundStyle(fable.statusText == nil ? Color.secondary : Color.orange)
                    Spacer(minLength: 8)
                    DashboardMetricText(value: .init("\(fable.remaining) remaining"))
                }
                .font(.caption)
            }
        }
    }

    /// The controls inside Quota details: whichever of "Check now" and "View
```

- [ ] **Step 4: Run the tests and see them pass**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"ClaudeRowLayoutTests|ClaudeRowPlacementTests|DashboardQuotaFigureTests|dashboard[A-Z]"' > "${TMPDIR:-/tmp}/needlbar-row-t3.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-row-t3.log" | head -n 8
```

Expected: `exit 0` and `✔ Test run with 85 tests in 4 suites passed` (14 in `ClaudeRowLayoutTests`, of which 4 are new, the 12 of Task 1, and the existing dashboard tests, among them `theRowsShowTheAwaitingLineAndCodexDoesNotRepeatItsFigure`, which reads the same row's texts).

- [ ] **Step 5: Commit**

```bash
git add Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift \
  Tests/NeedlbarTests/ClaudeRowLayoutTests.swift
git commit -m "feat(dashboard): Fable shares the Claude row's caption line" \
  -m "While Fable's state is the figure's, its percent sits at the right of the caption line, with no status word and no orange; VoiceOver hears the state in its value. It keeps a line of its own, in its earlier form, when it has a reason of its own, when only one of Fable and the figure is last known, or when the caption is too long to share the line. That line now comes before the check controls. With a current reading the row is three lines." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Documentation and records

**Files:**
- Modify: `README.md:76, 296-298, 383-384`
- Modify: `docs/providers/claude.md:47, 90`
- Modify: `docs/HANDOFF.md:412`
- Modify: `docs/STATUS.md:1`

**Interfaces:**
- Consumes: the behaviour as built in Tasks 1 to 3.
- Produces: documents only.

`docs/releases/` and `docs/privacy.md` do not change: nothing here is released, and nothing new is stored, sent or opened. Several of the lines below are parts of longer paragraphs; replace only the quoted text.

- [ ] **Step 1: Update `README.md`**

Three replacements. The first adds one bullet to "Merged, not yet released" (Decisions 17):

In `README.md`, replace

```markdown
- **No Anthropic logo.** Claude is shown with a generic symbol instead of Anthropic's logo. See
```

with

```markdown
- **A shorter Claude row on the dashboard.** With a current reading the row is three lines: the
  figure, "Quota remaining" with the Fable percent beside it, and **Quota details**. **Check now**,
  a **View Claude usage** link and the optional Claude API link are inside **Quota details**.
  **Check now** is on the row itself while automatic checks are off, after a failed check, or when
  there is no reading. See [Usage and quota monitoring](#usage-and-quota-monitoring).
- **No Anthropic logo.** Claude is shown with a generic symbol instead of Anthropic's logo. See
```

The second adds a paragraph to "Usage and quota monitoring", after the two that already begin "Prepared and not yet released". It is one long line, like its neighbours:

In `README.md`, replace

```markdown
because what remains can only fall until the reset. The widget is unchanged.

Settings is a native Module Studio
```

with

```markdown
because what remains can only fall until the reset. The widget is unchanged.

Prepared and not yet released: the dashboard's Claude row is shorter while its metric is Remaining. With a current reading it has three lines: the figure, "Quota remaining" with the Fable percent at the right of the same line (for example "Fable 8%"), and the **Quota details** disclosure. **Check now**, a **View Claude usage** link and the optional Claude API **Check balance** link are inside **Quota details**, under the source, the checked time and Fable's reset. **Check now** is on the row instead while automatic checks are off (with "Automatic checks are off." and **Turn on**), after a check that failed, and when the row has no reading. A reading that is only more than 20 minutes old does not bring it back, because opening the dashboard has already started a check. While the reading is not recent, or came from Claude Code's status line, the usage link is the **Usage** button beside the figure, as before, and is not repeated in the details. Fable takes a line of its own only when its state differs from the figure's: it carries a failure reason of its own, or only one of the two is last known. A failed open of the usage page or the billing page shows its message under the link that failed. The Claude row for any other metric, the Codex and Cursor rows, Settings, the menu bar and the widget are unchanged.

Settings is a native Module Studio
```

The third is the sentence about the Fable detail:

In `README.md`, replace

```markdown
additional independent capacity. The separate Fable detail appears beneath
Claude when its selected metric is Remaining. It does not change the menu-bar
```

with

```markdown
additional independent capacity. The separate Fable detail appears beneath
Claude when its selected metric is Remaining. Not yet released: it is a percent
on the caption line (for example "Fable 8%"), and a line of its own only when
its state differs from the figure's. It does not change the menu-bar
```

- [ ] **Step 2: Update `docs/providers/claude.md`**

The **When** bullet names both places the button can be:

In `docs/providers/claude.md`, replace

```markdown
- **When:** on manual refresh (**Check now**, on the dashboard's Claude row and in Settings beside **View Claude usage**) at any time.
```

with

```markdown
- **When:** on manual refresh (**Check now**, on the dashboard's Claude row or inside its **Quota details**, and in Settings beside **View Claude usage**) at any time.
```

The last sentence of the figure bullet no longer says Fable keeps a line, and a new bullet follows it:

In `docs/providers/claude.md`, replace

```markdown
  or after its reset time is kept. Fable keeps its own line and is never the figure.
```

with

```markdown
  or after its reset time is kept. Fable keeps its own value and is never the figure.
- **The dashboard row (prepared 2026-12-01, not released):** while Claude's metric is Remaining and
  the reading is current, the row is three lines: the figure, "Quota remaining" with "Fable" and
  its percent at the right, and **Quota details**. Inside the details, under the source, the
  checked time and Fable's reset, are **Check now**, a **View Claude usage** link and the optional
  Claude API link. **Check now** is on the row instead while automatic checks are off, while the
  last run left a failure reason, and while there is no reading; a reading that has only aged past
  its 20 minutes leaves it in the details. The usage link is the **Usage** button beside the
  figure while the reading is not recent or came from the status line, and inside the details
  otherwise, so there is always exactly one. Fable takes a line of its own, in its earlier form,
  when it carries a reason of its own or when only one of Fable and the figure is last known, and
  also when the caption is too long to share the line. The row for any other metric is unchanged.
```

- [ ] **Step 3: Update `docs/HANDOFF.md`**

A new section goes above "CI runners":

In `docs/HANDOFF.md`, replace

```markdown
## CI runners
```

with

```markdown
## Calmer Claude row on the dashboard (2026-12-01, prepared, not released)

Design: `docs/superpowers/specs/2026-12-01-calmer-claude-row-design.md`. Plan:
`docs/superpowers/plans/2026-12-01-calmer-claude-row.md`. The case behind it: on the installed
build the user said the Claude row "has too much stuff stuck on it", six lines against Codex's two.

- **The row.** While Claude's metric is Remaining and the reading is current: the figure,
  "Quota remaining" with "Fable 8%" at the right of the same line, and **Quota details**. Only
  `compactClaudeQuotaRow` changed; `standardProviderRow`, which draws Claude for every other
  metric and Codex and Cursor, did not.
- **Check now.** `AIProvider.checkNowOnRow` is true while automatic checks are off, while the
  snapshot carries a `claudeQuotaFailureReason`, or while the figure has no reading. Otherwise the
  button is inside **Quota details**. Age alone does not bring it back, because a reading turns
  last known after 20 minutes and an open has already started a run; a rule on age would add and
  remove a line on most opens.
- **Usage link.** `AIProvider.claudeUsageLinkInDetails` is true exactly when the headline has no
  **Usage** button, so one link exists at a time. A failed open shows its message under the link
  that failed.
- **Claude API link.** Its line, its failure message and **Retry** are inside **Quota details**.
  A failure changes the panel's height only while the disclosure is open.
- **Fable.** `FableQuotaDetail.placement` is `captionLine` unless Fable has a reason of its own or
  only one of Fable and the figure is last known. On the caption line it shows no status word and
  no orange; VoiceOver hears the state in its value ("8% remaining, last known"). A missing Fable
  value shows "Fable —" there. `ViewThatFits` moves Fable to its own line when the caption is too
  long, which with today's copy is the status naming both streams.
- **Open choices the user accepted as drafted (spec §10).** One usage link at a time; the source
  line kept in the details; "Fable —" kept; an error status with no failure reason leaves
  **Check now** in the details.
- **Found while planning.** The row for another metric never shows Fable lines: the Fable detail
  exists only for Remaining, so that part of `standardProviderRow` is not reached. The acceptance
  build passes no automatic-checks preference, so it shows **Check now** on the row only after a
  failure or without a reading.
- **Tests.** `ClaudeRowPlacementTests` (the three model flags) and `ClaudeRowLayoutTests` (the
  hosted row and its measured height). The closing-click test in `MenuBarControllerTests` has a
  fixed clock since this change: with the real 0.5 s window it failed in whole-suite runs whenever
  the main actor was busy, before this change as well.
- **Not yet seen on an installed build:** the three-line row beside the Codex row, light and dark;
  the details' contents and each button working there; **Check now** and **Turn on** on the row
  with checks off; **Check now** arriving on the row after a failed run and the panel resizing;
  Fable on its own line when its state differs; what VoiceOver says for the caption line, the
  disclosure and its hint.

## CI runners
```

- [ ] **Step 4: Add the STATUS entry**

The entry goes at the top, newest first. It repeats no run ID, asset ID or commit hash.

In `docs/STATUS.md`, replace

```markdown
# Needlbar Development Status
```

with

```markdown
# Needlbar Development Status

## 2026-12-01 Calmer Claude row on the dashboard (prepared, not released)

- **Feedback.** On the installed build the user said the dashboard's Claude row "has too much
  stuff stuck on it". With a current reading it had six lines (the figure, "Quota remaining",
  **Check now**, Fable, Claude API, **Quota details**) against two for Codex.
- **Decisions (user, 2026-12-01).** Fable moves onto the caption line, "Quota remaining" at the
  left and "Fable 8%" at the right. **Check now** and the Claude API link move inside **Quota
  details**, which also gains a **View Claude usage** link. **Check now** is on the row only while
  automatic checks are off, after a run that left a failure reason, or without a reading. Fable
  takes a line of its own only when its state differs from the figure's. The label "Quota
  details" stays, and the Claude row for another metric does not change.
- **Change.** `SystemDashboardPresentation.AIProvider` gains `checkNowOnRow` and
  `claudeUsageLinkInDetails`; `FableQuotaDetail` gains `placement` and
  `captionAccessibilityValue`. The compact row in `SystemDashboardPopoverView` reads them, and
  falls back to a Fable line of its own when the caption and Fable do not fit side by side.
  Design: `docs/superpowers/specs/2026-12-01-calmer-claude-row-design.md`; plan:
  `docs/superpowers/plans/2026-12-01-calmer-claude-row.md`.
- **Where the spec was wrong.** It says the row for another metric keeps its "Fable weekly"
  lines. That row shows none: the Fable detail exists only for the metric Remaining. It lists one
  existing test to change; a second, `dashboardBillingFailureAndRecoveryResizeThePresentedPanel`,
  measured a Claude API failure on the compact row and now uses the row for another metric.
- **A timing test given a fixed clock.**
  `aPressOnTheStatusItemAgainstTheTopEdgeOfTheScreenClosesTheDashboardOnce` used the real 0.5 s
  closing-press window between two awaits. In whole-suite runs it failed whenever the main actor
  was busy for longer than that, before this change as well, and the new hosted tests made that
  more likely. It now sets the controller's clock, as the test after it already did.
- **Not checked.** On an installed build: the three-line row in light and dark, the details'
  contents, the row with checks off, the row after a failed run, Fable on its own line, VoiceOver
  and the panel's height. Nothing was installed, tagged or released, and no `claude` was run.
```

- [ ] **Step 5: Check the documentation contracts**

Run:

```bash
git diff -U0 -- README.md | /usr/bin/grep '^+' | /usr/bin/grep -c -e '0\.3\.[0-9]'
/usr/bin/grep -c 'Prepared for the next release' README.md
git diff -- docs/STATUS.md | /usr/bin/grep '^+' | /usr/bin/grep -c -e 'releases/tag/' -e 'report 0\.3\.'
bash scripts/tests/notarize-app-tests.sh 2>&1 | tail -n 1
```

Expected: `0`, `0`, `0`, then `notarize-app shell contracts passed`. That script uses fake tools throughout; it signs, notarizes and launches nothing.

- [ ] **Step 6: Commit**

```bash
git add README.md docs/HANDOFF.md docs/STATUS.md docs/providers/claude.md
git commit -m "docs: record the calmer Claude row on the dashboard" \
  -m "README, the Claude provider document, HANDOFF and a STATUS entry describe the shorter row as prepared, not released: Fable on the caption line, Check now, the usage link and the Claude API link inside Quota details, and Check now on the row only while automatic checks are off, after a failed run or without a reading. STATUS also records where the spec was wrong about the row for another metric, the second test that had to change, and the timing test that now has a fixed clock." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Verification

**Files:** none changed.

**Interfaces:** consumes the branch after Task 4; produces logs and a list for the user.

- [ ] **Step 1: Run the full project gate**

Run:

```bash
bash -c 'command -v rg' || { echo "no rg on PATH: the search guard cannot run; stop and ask"; exit 1; }
make test > "${TMPDIR:-/tmp}/needlbar-row-make-test.log" 2>&1; echo "make exit $?"
tail -n 1 "${TMPDIR:-/tmp}/needlbar-row-make-test.log"
/usr/bin/grep -c '✘' "${TMPDIR:-/tmp}/needlbar-row-make-test.log"
/usr/bin/grep -E 'Test run with [0-9]+ tests in (42|21) suites' "${TMPDIR:-/tmp}/needlbar-row-make-test.log"
```

Expected: a path to `rg`; `make exit 0`; the last line `notarize-app shell contracts passed`; a count of `0`; and two lines, `✔ Test run with 551 tests in 42 suites passed` for the app tests and `✔ Test run with 474 tests in 21 suites passed` for the core tests. The run takes well over ten minutes; give it a timeout of at least thirty. It includes the Rust tests, the whole Swift suite, the widget search guard, `package-test` and `notarize-test`, which are script tests with fake tools. It does not run `make package` or `make smoke`, and this plan runs neither. If one test outside this plan's files fails, run it alone once with `make swift-test SWIFT_TEST_FILTER=<its name>`; if it passes alone, run `make test` again and report both runs. `RefreshCoordinatorTests.cursorProviderUnavailableQuotaIsUnavailableWhileClaudeRemainsAnError` and `cancelledWaiterDoesNotCancelSharedAnalyticsTask` are timing tests that have each failed once before in a whole-suite run. Do not change a test to make the gate pass.

- [ ] **Step 2: Check that nothing outside the plan changed**

Run:

```bash
git status --short
git diff --stat 675ec85 -- WidgetExtension crates Sources/CNeedlbar Sources/NeedlbarWidgetSupport \
  Sources/NeedlbarCore Sources/Needlbar/Acceptance Sources/Needlbar/Settings Sources/Needlbar/MenuBar \
  Tests/NeedlbarTests/AcceptanceFixtureTests.swift | tail -n 1
git diff --stat 675ec85 -- Sources | tail -n 1
git diff --stat 675ec85 -- Tests | tail -n 1
/usr/bin/grep -c 'claudeCheckControls(provider)' Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift
/usr/bin/grep -n -F '"Quota details"' Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift
ls dist 2>/dev/null; echo "dist exit $?"
```

Expected: `git status` shows no modified tracked file, only untracked paths that were there before Task 1, if any; the first `git diff --stat` prints nothing (no widget, Rust, bridge-header, core, acceptance, Settings or menu bar change); the second prints `3 files changed, 181 insertions(+), 65 deletions(-)`; the third prints `4 files changed, 654 insertions(+), 2 deletions(-)`; the first `grep` prints `2` (the compact row's guarded call and the standard row's unguarded one); the second prints one line, the disclosure's unchanged label; `dist exit 1` or `dist exit 2` (no `dist/` folder, because nothing was packaged). If `dist/` exists, it predates this plan: tell the user and do not open it.

- [ ] **Step 3: Report, and hand the user the manual checks**

Report the exact diff (`git log --oneline 675ec85..HEAD` and `git diff --stat 675ec85`) and the outputs of Steps 1 and 2. Nothing was installed. Installing a build to try this needs the user's separate request; after installing, the old widget process must be stopped by its process ID before judging the widget (STATUS, 2026-11-13), and after any packaging the repository copy must be unregistered and `dist/` deleted (AGENTS.md).

Manual checks for the user, on an installed build of this branch, with Claude's "Display value (shared)" set to Remaining in Settings, in light and in dark appearance:

1. **The normal row is three lines.** With **Check Claude quota automatically** on, open the dashboard and wait for the check to land. The Claude row reads: the figure; "Quota remaining" at the left and "Fable" with its percent at the right of the same line, ending under the figure; and **Quota details**. There is no **Check now**, no "Claude API" line and no **Usage** button. It is one line taller than the Codex row. The small Fable percent is readable.
2. **The details hold the rest.** Open **Quota details**. Top to bottom: "Claude usage", "Last checked" with the time, Fable's reset; then **Check now** and **View Claude usage** on one line; then, with "Show API billing link" on in Settings, "Claude API" with **Check balance**. **Check now** changes the checked time a few seconds later, **View Claude usage** opens the usage page and **Check balance** opens the Console's billing page. The panel grows when the disclosure opens and shrinks when it closes, and it starts closed on the next open.
3. **An aged reading adds no line.** Open the dashboard more than 20 minutes after the last check. For the seconds before the new check lands the row says "Last known · Stale" with **Usage** beside the figure and Fable still on the caption line; no line appears or disappears when the check lands, and the panel does not change height.
4. **Checks off puts the controls on the row.** Turn **Check Claude quota automatically** off. The row shows "Automatic checks are off." and, under it, **Check now** and **Turn on**, above **Quota details**. Inside the details there is no second **Check now**. **Turn on** removes the caption and itself.
5. **A failed check brings Check now to the row.** With automatic checks on, make a check fail, for example with the network off, by pressing **Check now** inside the details. **Check now** then appears on the row, the panel grows by that line, and the reason is inside **Quota details**. After the next successful check it goes back inside.
6. **Fable on a line of its own.** This needs Fable's state to differ from the figure's. With the Claude Code status line connected and automatic checks off, use Claude Code for more than 20 minutes after the last check and open the dashboard: the figure is current from the status line, and Fable is on its own line as "Fable · Last known · Stale" with its percent at the right, above "Automatic checks are off." If the status line is not connected this state is hard to reach by hand; the tests cover it.
7. **VoiceOver.** On the caption line VoiceOver says "Fable" and then "8% remaining", with "last known" after it while the caption says **Last known**. The disclosure is announced as "Quota details", collapsed or expanded; note whether the hint "Shows when quota was checked, Check now and links" is spoken. If it is not, say so: the spec has that modifier removed. Inside the open details the buttons are reached in the order of check 2 and are named "Check now", "View Claude usage" and "Check balance in Claude API".
8. **Another metric is unchanged.** In Settings set Claude's "Display value (shared)" to Usage; the menu bar follows, because the value is shared. The dashboard row is as before, with **Check now** and the Claude API line on the row and no disclosure. Set it back to Remaining.
9. **The panel's height.** With every section turned on, the panel still fits the screen, scrolls when it does not, and never shows a blank band under the last row after the Claude row changes height.

---

## Self-Review

**Spec coverage.**

| Spec | Where |
|---|---|
| §2 Fable on the caption line; three lines | Task 3 (`fableSharesTheCaptionLineAndIsSpokenWithItsState`, `sharingTheCaptionLineKeepsTheRowTheSameHeightAsItAges`); manual check 1 |
| §2 its own line only when its state differs | Task 1 (`fableTakesItsOwnLineWhenOnlyOneOfTheTwoIsLastKnown`, `fableTakesItsOwnLineWithAReasonOfItsOwn`); Task 3 (`fableKeepsALineOfItsOwnWhenItsStateDiffersAndSitsAboveTheControls`) |
| §2 Check now and the Claude API link inside the details | Task 2 (`aCurrentRowShowsNoControlsWhileDetailsAreClosed`, `openDetailsHoldCheckNowTheUsageLinkAndTheAPILink`) |
| §2 Check now on the row only when needed; exactly one | Task 1 (the five `checkNow…` tests); Task 2 (`checkNowIsOnTheRowExactlyWhenTheModelSaysSo`, `everyStateShowsExactlyOneCheckNowAndOneUsageLink`) |
| §2 a View Claude usage link in the details | Task 1 (`theUsageLinkIsInDetailsExactlyWhenTheHeadlineHasNone`); Task 2 (the same two tests) |
| §2 the label stays | No task edits it; Task 5 Step 2 greps it; Task 2's first test finds the disclosure by that label |
| §2 the row for another metric unchanged | Task 2 (`theRowForAnotherMetricKeepsItsControlsAndHasNoDisclosure`); Task 5 Step 2; manual check 8 |
| §3 the two `AIProvider` flags, each rule | Task 1 |
| §3 `placement`, rules 1 to 4, and `captionAccessibilityValue` | Task 1 (`fableSharesTheCaptionLineWhileItsStateIsTheFigures`, `aMissingFableValueStaysOnTheCaptionLine`, `fableBesideNoReadingFollowsItsOwnFreshness` and the two above) |
| §3 nothing renamed; `checkNowAction` stays | `ClaudeCheckNowActionTests` is not edited and runs in Tasks 1 and 2 |
| §4 the order of the row's lines | Task 3: caption before Fable before the disclosure; Fable's own line before the checks-off caption and **Check now**. Task 2: the usage failure before the disclosure when the headline holds the link |
| §4 the Fable part: no status, no orange, never truncated | Task 3 Step 3 (`fixedSize`, no status text); manual checks 1 and 3 |
| §4 when the two do not fit | Task 3 (`fableDropsToItsOwnLineWhenTheCaptionLeavesNoRoom`) |
| §4 line 5 in today's form | Task 3 Step 3 moves that block unchanged; the same test and `fableKeepsALineOfItsOwn…` read its texts |
| §5 text block unchanged, action block after it | Task 2 (`openDetailsHoldCheckNowTheUsageLinkAndTheAPILink`: the checked time before the controls, the controls in order) |
| §5 the action line omitted when empty | Task 2 (`everyStateShowsExactlyOneCheckNowAndOneUsageLink` with a failure reason: one of each, both outside the details) |
| §5 each control reaches its own closure | Task 2 (the same test; `aRowThatNeedsACheckStillRunsItFromTheRow`) |
| §6 billing failure and Retry inside the details | Task 2 (`aFailedBillingOpenShowsItsMessageAndRetryInsideDetails`, `failuresInsideDetailsChangeTheOpenHeightAndNotTheClosedOne`, the changed `dashboardBillingLinkIsVisibleOnlyWhenOptedInAndMeasured`) |
| §6 the usage failure follows the link | Task 2 (`aFailedUsageOpenShowsItsMessageUnderTheLinkThatFailed`, and the aged half of the height test) |
| §6 the quota failure reason stays in the details | No task moves it; manual check 5 |
| §7 transitions | Each is two states of the model, covered by Task 1; that the row follows the model is Task 2's `checkNowIsOnTheRowExactlyWhenTheModelSaysSo`; manual checks 3 to 5 |
| §8 the Fable element's label and value | Task 3 (`fableSharesTheCaptionLineAndIsSpokenWithItsState`) |
| §8 moved buttons keep their labels; one usage button | Task 2 (the labels are the constants the tests press); `everyStateShowsExactlyOneCheckNowAndOneUsageLink` |
| §8 the hint | Task 2 Step 3; manual check 7 (Decisions 12) |
| §8 order inside the details | Task 2 (`openDetailsHoldCheckNowTheUsageLinkAndTheAPILink`) |
| §9 no sizing constant changes; the height follows | No task edits `SystemDashboardPopoverSizing.swift`; Task 2 and Task 3 height tests; `dashboardBillingFailureAndRecoveryResizeThePresentedPanel` still shows the controller resizing |
| §9 measuring and showing agree | Task 3 (`fableDropsToItsOwnLineWhenTheCaptionLeavesNoRoom` measures the fallback state) |
| §10 trade-offs and the four open points | Built as drafted: one usage link at a time, the source line kept, "Fable —" kept, the failure reason alone for rule 2. Recorded in Task 4 |
| §11 changed tests | Task 2 Step 1 |
| §11 must stay green | Run unchanged in Tasks 1 to 3 Step 4, except the one test of Decisions 9 |
| §11 new tests | Tasks 1 to 3 |
| §11 manual | Task 5 Step 3 |
| §12 documentation | Task 4 |

**Where this plan differs from the spec's wording.**

- §2 and §11 say the row for another metric keeps its "Fable weekly" lines. That row shows none (Decisions 5), so the test pins **Check now**, the Claude API line and the absence of a disclosure.
- §11 lists one existing test to change. A second fails with the move and is changed too (Decisions 9), and a third, unrelated to the row, gets a fixed clock so the gate is reliable (Decisions 10).
- §11 asks for the hosted "exactly one of each" check across each failure reason. The hosted test uses two reasons; the model test uses all eight (Decisions 11).
- §11 asks that a failed usage open from the details shows its message "not on the row". The test shows it between the link and the Claude API line inside the details, and that the closed height does not change.
- §11's "closed and current is shorter than closed with checks off" is tested as aged against failed against checks off, which isolates one line at a time; current and aged are shown to be equal in Task 3.
- §4 says the fallback puts Fable on line 5. The plan does that by wrapping lines 2 to 5 in the `ViewThatFits`, not line 2 alone (Decisions 6).
- §12 names three README places. The plan also adds one bullet to "Merged, not yet released", which the spec does not mention (Decisions 17).

**Placeholders.** None: every step has its full code, text and command.

**Names and types.** `checkNowOnRow`, `claudeUsageLinkInDetails`, `FableQuotaDetail.Placement`, `placement`, `captionAccessibilityValue`, `figureIsLastKnown`, `claudeDetailActions(_:)`, `claudeFigureLines(_:)` and `claudeFigureLines(_:fableOnCaptionLine:fableOnOwnLine:)` are spelled the same in every task that defines or uses them, as are the test types `ClaudeRowPlacementTests` and `ClaudeRowLayoutTests` and their helpers `claude(…now:)`, `recentStatusLine(now:)`, `combined(_:now:)`, `configuration(metric:apiBillingLink:)`, `row(_:checksOff:metric:provider:)`, `hosted(…)`, `model(…)`, `height(…)`, `index(_:where:)` and `states(now:)`.
