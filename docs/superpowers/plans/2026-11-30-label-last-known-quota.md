# Label last-known quota in the menu bar, dashboard and Settings — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The menu bar, the dashboard's Claude and Codex rows and the Claude row in Settings stop showing a quota percent that is no longer current as if it were: a last-known figure is dimmed in the menu bar and named in its tooltip and VoiceOver label, a percent whose limit has reset since it was read is no longer shown, and all three surfaces take the figure from one selection, as approved in `docs/superpowers/specs/2026-11-30-label-last-known-quota-design.md`.

**Architecture:** `NeedlbarCore` gains one selection, `ProviderQuotaFigureSelector` (`Sources/NeedlbarCore/Presentation`), which gives a provider the lowest window that is still valid, says whether it is current or last known, and lists the readings a reset has superseded. The live menu bar renderer reads it directly: it marks the value part as dimmed, writes the words into the tooltip and a trailing "?" into the plain title, and takes `now`, `calendar` and `locale` as parameters. The two-line image draws a dimmed value at 55% alpha and stays a template image. The app target gains `QuotaFigureTexts`, the words built once from the figure; the dashboard rows and Settings both read it. `HeadlineQuotaSelector`, `ProviderPopoverPresentation`, `MenuBarTitleRenderer`, `OverviewPopoverView`, the widget, the snapshot export, alerts, the Claude schedule and the saved last-readings file do not change.

**Tech Stack:** Swift 6 (CI: Xcode 16.2 with Swift 6.0), Swift Testing (`@Test`, `#expect`), AppKit and CoreText for the menu bar image, SwiftUI for the dashboard and Settings rows. No Rust, bridge, widget-extension or schema change.

## Global Constraints

Authoritative spec: `docs/superpowers/specs/2026-11-30-label-last-known-quota-design.md` (commit `f770075`). Its decisions are final. Approval of this plan authorizes implementation on a branch only; merge, installation, tag and release each still need the user's separate request.

- **Swift 6.0 on CI.** The local toolchain is newer and more lenient. Use the code as written: every multi-statement `switch` uses explicit `return`, and no argument list ends with a comma.
- **Environment.** Run every command from the repository root after `export PATH="$HOME/.cargo/bin:$PATH" MACOSX_DEPLOYMENT_TARGET=14.0`.
- **Narrow tests.** Use `make swift-test SWIFT_TEST_FILTER=<name>`; bare `swift test` does not link, because the tests need the bridge built with its test feature. Each run rebuilds that bridge and cleans the Swift build, so it takes about five minutes: give it a timeout of at least ten and do not interrupt it. A filter with `|` is passed as `SWIFT_TEST_FILTER='"A|B"'`. Filters are regular expressions matched against type and function names, not `@Suite` display names; `renderer[A-Z]` and `dashboard[A-Z]` below pick up the top-level test functions of `MenuBarDashboardRendererTests.swift` and `SystemDashboardPopoverTests.swift`, which have no suite type.
- **Full gate.** `make test` at the end (Task 7). It needs `rg` on `PATH`; on the maintainer's Mac `$HOME/.cargo/bin` provides it. Never type a bare `rg` in an interactive shell: in the maintainer's zsh profile `rg` is a function that starts Claude Code. This plan's own searches use `/usr/bin/grep`.
- **Acceptance build.** `make acceptance-test` is for changes to acceptance code. No task touches `Sources/Needlbar/Acceptance/` or `Tests/NeedlbarTests/AcceptanceFixtureTests.swift`, so no task runs it; Task 7 runs it once, because rule 2 of the selection was shaped by what the acceptance fixtures look like.
- **Layers (AGENTS.md).** The selection lives in `NeedlbarCore`; words, drawing and views live in the app target; nothing here touches Rust, the bridge or the widget extension.
- **No credential reads.** Never read `~/.claude/.credentials.json`, `~/.claude.json`, `auth.json`, Keychain items or cookies. Never read or print anything under `~/Library/Application Support/Needlbar/`. Every test uses synthetic snapshots.
- **Never run** `claude`, `codex`, `make package`, `make smoke`, or any built Needlbar app. Never install, push, merge, tag or release.
- **README contract.** New `README.md` text contains no version string such as `0.3.15`; `scripts/tests/notarize-app-tests.sh` aborts with `historical fixture: … text remains` otherwise. Say "prepared and not yet released".
- **STATUS contract.** New `docs/STATUS.md` text repeats no run ID, asset ID, commit hash, `releases/tag/` or `report 0.3.`; the decoys in `scripts/tests/notarize-app-tests.sh` rewrite the first occurrence.
- **Widget search guard.** `scripts/tests/widget-extension-search-guard-tests.sh` and `scripts/tests/widget-extension-tests.sh` reject `NeedlbarCore`, `CNeedlbar`, `Rust`, `Keychain` and `URLSession` in widget sources, comments included. This plan changes exactly one word under `Sources/NeedlbarWidgetSupport/` (Task 1 adds `public` to `lastCheckedTime`, as spec §3 requires) and nothing under `WidgetExtension/`. Add no comment there.
- **Copy, exactly as the spec.** Tooltip and VoiceOver: `Claude 64%`, `Claude 64%, last known, checked 14:05`, `Claude 64%, last known, received 14:05`, `Claude 64%, last known`, `Claude —, awaiting fresh reading`, `Claude —`. Plain title: `Claude 64%?`. Dashboard and Settings: `Last known`, `Last checked <time>`, `Awaiting fresh reading`, `Session · Awaiting fresh reading`, `Last known quota 64%`. The dimmed alpha is `0.55`.
- **Commits.** Stage only the files each commit step lists. Never `git add -A` or `git add .`: untracked local notes such as `.superpowers/` stay out. Every commit message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Line numbers** are from `f770075`, the commit each task chain starts from. Every quoted "replace" text occurs exactly once in its file at the point its task reaches it. Where a file is changed by more than one task, the later task's text is quoted as the earlier task left it.

---

## Decisions Settled From The Code

1. **The time is threaded, not defaulted, inside the renderer.** `render` keeps a default `now: .now` so `MenuBarController` and `SettingsPreviewModel` do not change, but every private function takes the time as a required parameter, so none can read the wall clock by accident.
2. **"The row is unchanged" is literal for another provider's other metrics.** For Codex or Cursor with a metric other than Remaining, every quota field of `AIProvider` keeps its present source, so the value is equal to today's. `aCodexRowWithAnotherMetricIsUnchanged` pins it.
3. **Claude's `value` field keeps its rule.** It names the percent only while the figure is current, and "—" otherwise. The compact Claude row shows `compactQuotaValue`, not `value`, so with a lower last-known window beside a current one `value` is "—" where it is the current percent today, and nothing on screen changes because of it.
4. **The agreement test with `ProviderPopoverPresentation` is an app test.** That type is in the app target, so `withNothingSupersededTheClaudeRowSaysWhatThePopoverPresentationSays` lives in Task 4, not beside the selector's tests.
5. **`AccessibilityHostedView` learns to read plain text.** A SwiftUI `Text` carries its words in its accessibility value, and the helper read labels only. Task 4 adds `staticTexts`; the hosted dashboard and Settings tests need it.
6. **The hosted dashboard test is relative to the wall clock.** The open dashboard re-projects every second at the real time, so a fixture with fixed dates would change under it. The Settings row is hosted without that ticker and uses fixed dates.
7. **Two existing fixtures gain a reading time.** `MenuBarDashboardRendererTests`' provider fixture had none, which made its Claude figure last known under any clock; it now has one and the tests of the current path pass `now`. `fableDoesNotChangeAdaptiveMenuTitleOrTooltip` builds a second Claude snapshot by hand and must copy that time, or its two tooltips differ.
8. **Among superseded readings, the one checked last is described**, and on equal times the earlier candidate. The spec says "most recently checked" and names no tie rule.
9. **Verified while writing this plan.** Every task was applied in order to a scratch clone of `f770075`, built with the test bridge on Swift 6.4.2 (not CI's 6.0) and committed there with the staging lists below: each Step 2 failed to compile with the errors quoted, each Step 4 passed with the counts given, the whole Swift suite passed after Task 6 (app tests 511 in 40 suites, core tests 453 in 21 suites), the whole suite also passed in the acceptance build, and `bash scripts/tests/notarize-app-tests.sh` passed with Task 6's documents. Four deliberate breaks were caught by the tests: treating any passed reset as superseding, preferring a current window, drawing without the dimmed flag, and repeating a bare "Last known" line in the Codex row. One unrelated test, `cancelledWaiterDoesNotCancelSharedAnalyticsTask`, failed once in a whole-suite run and passed three times alone; it does not touch this code. `make test` as a whole and `make swift-test` were not run; Task 7 does that.

---

## File Structure

| File | Role | Change |
|---|---|---|
| `Sources/NeedlbarCore/Presentation/ProviderQuotaFigure.swift` | `ProviderQuotaFigure`, `ProviderQuotaFigureSelector`: the one selection and the checked-time text | New (Task 1) |
| `Sources/NeedlbarWidgetSupport/WidgetPresentation.swift` | `lastCheckedTime` becomes `public` | Modified (Task 1) |
| `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift` | `isDimmed` on the value part; tooltip words; "?" in the plain title; `now`, `calendar`, `locale` | Modified (Task 2) |
| `Sources/Needlbar/MenuBar/MenuBarDashboardTwoLineLayout.swift` | `Run.isDimmed`; `MenuBarGlyphs.dimmedValueAlpha`; a dimmed glyph line | Modified (Task 3) |
| `Sources/Needlbar/MenuBar/MenuBarDashboardImageRenderer.swift` | Draws a dimmed run lighter | Modified (Task 3) |
| `Sources/Needlbar/Modules/Provider/QuotaFigureTexts.swift` | The words the dashboard row and Settings share | New (Task 4) |
| `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift` | `AIProvider` quota fields from the figure; `quotaAwaitingText` | Modified (Task 4) |
| `Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift` | The awaiting line in both rows; the standard row's last-known line only with a percent | Modified (Task 4) |
| `Sources/Needlbar/Settings/SettingsView.swift` | `SettingsClaudeQuotaPresentation.figure`; the Claude row's quota lines | Modified (Task 5) |
| `Tests/NeedlbarCoreTests/ProviderQuotaFigureSelectorTests.swift` | Every selection rule | New (Task 1) |
| `Tests/NeedlbarCoreTests/RestoredQuotaReadingConsumerTests.swift` | The restored reading through the new selection | Modified (Task 1) |
| `Tests/NeedlbarTests/MenuBarLastKnownQuotaTests.swift` | Every row of the spec's menu bar table | New (Task 2) |
| `Tests/NeedlbarTests/MenuBarDashboardRendererTests.swift` | Fixture time; the stale test inverted | Modified (Task 2) |
| `Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift` | The restored reading in the live menu bar (Task 2), the Codex row (Task 4), Settings (Task 5) | Modified (Tasks 2, 4, 5) |
| `Tests/NeedlbarTests/ClaudeStatusLineMaximumAgePresentationTests.swift` | The 23-hour status-line reading says "received" | Modified (Task 2) |
| `Tests/NeedlbarTests/MenuBarDimmedFigureDrawingTests.swift` | Dimmed run geometry, alpha, template, presenter | New (Task 3) |
| `Tests/NeedlbarTests/DashboardQuotaFigureTests.swift` | Every cell of the spec's dashboard table; the hosted rows | New (Task 4) |
| `Tests/NeedlbarTests/AccessibilityHostedView.swift` | `staticTexts` | Modified (Task 4) |
| `Tests/NeedlbarTests/ClaudeQuotaFreshnessPresentationTests.swift` | The "direct reset" case on the dashboard (Task 4) and in Settings (Task 5) | Modified (Tasks 4, 5) |
| `Tests/NeedlbarTests/SettingsQuotaFigureTests.swift` | The Settings model and rows; all three surfaces on one snapshot | New (Task 5) |
| `README.md`, `docs/HANDOFF.md`, `docs/STATUS.md`, `docs/providers/claude.md`, `docs/providers/codex.md`, `docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md`, `docs/superpowers/specs/2026-11-30-persist-last-quota-reading-design.md` | Records | Modified (Task 6) |

Every task ends with a commit, and every commit leaves the tree building and its own tests passing. Task 1 touches only `NeedlbarCore` and the one widget-support word. Tasks 2 and 4 each need only Task 1; Task 3 needs Task 2; Task 5 needs Tasks 2 and 4. Run them in the order given.

---

### Task 1: One quota figure per provider

**Files:**
- Create: `Sources/NeedlbarCore/Presentation/ProviderQuotaFigure.swift`
- Modify: `Sources/NeedlbarWidgetSupport/WidgetPresentation.swift:336`
- Test (new): `Tests/NeedlbarCoreTests/ProviderQuotaFigureSelectorTests.swift`
- Test (modify): `Tests/NeedlbarCoreTests/RestoredQuotaReadingConsumerTests.swift:87-94`

**Interfaces:**
- Consumes: `ProviderSnapshot` (`Sources/NeedlbarCore/Models/ProviderSnapshot.swift:4-37`); `ClaudeQuotaPresentationSelector.select(snapshot:now:)`, `.directWindow(_:snapshot:now:)`, `DisplayedClaudeWindow` and `ClaudeWindowSource` (`Sources/NeedlbarCore/Presentation/ClaudeQuotaPresentationSelector.swift:4-101`), none of which changes; `WidgetPresentation.lastCheckedTime(_:now:calendar:locale:)` (`Sources/NeedlbarWidgetSupport/WidgetPresentation.swift:336-344`).
- Produces:
  - `public struct ProviderQuotaFigure: Equatable, Sendable { public enum Freshness: Equatable, Sendable { case current, lastKnown }; public struct Reading: Equatable, Sendable { public let windowID: String; public let windowTitle: String; public let remainingPercent: Double; public let resetsAt: Date?; public let freshness: Freshness; public let checkedAt: Date?; public let source: ClaudeWindowSource; public init(windowID:windowTitle:remainingPercent:resetsAt:freshness:checkedAt:source:) }; public let reading: Reading?; public let supersededByReset: [Reading]; public var awaitsFreshReading: Bool; public init(reading: Reading?, supersededByReset: [Reading]) }`
  - `public enum ProviderQuotaFigureSelector { public static func select(snapshot: ProviderSnapshot, now: Date) -> ProviderQuotaFigure; public static func checkedTimeText(_ checkedAt: Date, now: Date, calendar: Calendar, locale: Locale) -> String }`
  - `WidgetPresentation.lastCheckedTime` is `public`.

The rules are spec §3: candidates (Claude's Session and Weekly as `ClaudeQuotaPresentationSelector` chooses them, other Claude windows only when both are absent, never Fable; every Codex window; nothing for Cursor), then readings superseded by a reset that came after them, then the lowest remaining with a current reading winning an equal percent.


- [ ] **Step 1: Write the failing tests**

Create `Tests/NeedlbarCoreTests/ProviderQuotaFigureSelectorTests.swift`:

```swift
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
```

In `Tests/NeedlbarCoreTests/RestoredQuotaReadingConsumerTests.swift`, replace

```swift
    // MARK: - Menu bar headline (spec §2: unchanged)

    @Test func theHeadlineUsesTheRestoredPercentAsItDoesAnAgedInSessionOne() async throws {
        let store = try await restoredStore(now: now)
        let headline = HeadlineQuotaSelector.mostConstrained(await store.snapshots(), now: now)
        #expect(headline?.id == "claude.session")
        #expect(headline?.remainingPercent == 64)
    }
```

with

```swift
    // MARK: - The quota figure (spec 2026-11-30 "label last-known quota" §3)

    @Test func theFigureIsTheRestoredPercentMarkedLastKnown() async throws {
        let store = try await restoredStore(now: now)
        let claude = ProviderQuotaFigureSelector.select(snapshot: await store.snapshot(for: .claude), now: now)
        #expect(claude.reading?.windowID == "claude.session")
        #expect(claude.reading?.remainingPercent == 64)
        #expect(claude.reading?.freshness == .lastKnown)
        #expect(claude.reading?.checkedAt == restoredAt)
        #expect(!claude.awaitsFreshReading)

        let codex = ProviderQuotaFigureSelector.select(snapshot: await store.snapshot(for: .codex), now: now)
        #expect(codex.reading?.windowID == "codex.secondary")
        #expect(codex.reading?.remainingPercent == 70)
        #expect(codex.reading?.freshness == .lastKnown)
        #expect(codex.reading?.checkedAt == restoredAt)

        // Once the session reset has passed, the restored session percent is gone.
        let later = sessionReset.addingTimeInterval(1)
        let afterReset = ProviderQuotaFigureSelector.select(snapshot: await store.snapshot(for: .claude), now: later)
        #expect(afterReset.reading?.windowID == "claude.weekly")
        #expect(afterReset.reading?.remainingPercent == 80)
        #expect(afterReset.supersededByReset.map(\.windowID) == ["claude.session"])
    }
```

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"ProviderQuotaFigureSelectorTests|RestoredQuotaReadingConsumerTests"' > "${TMPDIR:-/tmp}/needlbar-label-t1.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-label-t1.log" | head -n 8
```

Expected: `exit 2` and compile errors such as `error: cannot find type 'ProviderQuotaFigure' in scope`.

- [ ] **Step 3: Write the implementation**

Create `Sources/NeedlbarCore/Presentation/ProviderQuotaFigure.swift`:

```swift
import Foundation
import NeedlbarWidgetSupport

/// The one quota figure a provider shows in the menu bar, the dashboard row and
/// Settings: the lowest window that is still valid, and whether it is current.
public struct ProviderQuotaFigure: Equatable, Sendable {
    public enum Freshness: Equatable, Sendable {
        case current
        case lastKnown
    }

    public struct Reading: Equatable, Sendable {
        public let windowID: String
        public let windowTitle: String
        public let remainingPercent: Double
        /// `nil` when the window has no reset time or the time is not finite.
        public let resetsAt: Date?
        public let freshness: Freshness
        /// `nil` when the time is missing, not finite or after `now`.
        public let checkedAt: Date?
        /// `.direct` for every provider but Claude.
        public let source: ClaudeWindowSource

        public init(
            windowID: String,
            windowTitle: String,
            remainingPercent: Double,
            resetsAt: Date?,
            freshness: Freshness,
            checkedAt: Date?,
            source: ClaudeWindowSource
        ) {
            self.windowID = windowID
            self.windowTitle = windowTitle
            self.remainingPercent = remainingPercent
            self.resetsAt = resetsAt
            self.freshness = freshness
            self.checkedAt = checkedAt
            self.source = source
        }
    }

    /// The reading to show. `nil` means "—".
    public let reading: Reading?
    /// Readings left out because their limit reset after they were taken.
    public let supersededByReset: [Reading]

    public var awaitsFreshReading: Bool { !supersededByReset.isEmpty }

    public init(reading: Reading?, supersededByReset: [Reading]) {
        self.reading = reading
        self.supersededByReset = supersededByReset
    }
}

public enum ProviderQuotaFigureSelector {
    public static func select(snapshot: ProviderSnapshot, now: Date) -> ProviderQuotaFigure {
        var valid: [ProviderQuotaFigure.Reading] = []
        var superseded: [ProviderQuotaFigure.Reading] = []
        for candidate in candidates(snapshot: snapshot, now: now) {
            if isSupersededByReset(candidate, now: now) {
                superseded.append(lastKnown(candidate))
            } else {
                valid.append(candidate)
            }
        }
        var lowest: ProviderQuotaFigure.Reading?
        for candidate in valid {
            guard let best = lowest else {
                lowest = candidate
                continue
            }
            let isLower = candidate.remainingPercent < best.remainingPercent
            let isCurrentTie = candidate.remainingPercent == best.remainingPercent
                && candidate.freshness == .current && best.freshness == .lastKnown
            if isLower || isCurrentTie {
                lowest = candidate
            }
        }
        return ProviderQuotaFigure(reading: lowest, supersededByReset: superseded)
    }

    /// The short time on the day of `now`, otherwise the short date and time: the
    /// widget's "Last checked" format.
    public static func checkedTimeText(
        _ checkedAt: Date, now: Date, calendar: Calendar, locale: Locale
    ) -> String {
        WidgetPresentation.lastCheckedTime(checkedAt, now: now, calendar: calendar, locale: locale)
    }

    private static let claudeMainWindowIDs = ["claude.session", "claude.weekly"]

    private static func candidates(snapshot: ProviderSnapshot, now: Date) -> [ProviderQuotaFigure.Reading] {
        switch snapshot.provider {
        case .claude:
            return claudeCandidates(snapshot: snapshot, now: now)
        case .codex:
            return codexCandidates(snapshot: snapshot, now: now)
        case .cursor:
            return []
        }
    }

    private static func claudeCandidates(snapshot: ProviderSnapshot, now: Date) -> [ProviderQuotaFigure.Reading] {
        let selected = ClaudeQuotaPresentationSelector.select(snapshot: snapshot, now: now)
        var main: [ProviderQuotaFigure.Reading] = []
        if let window = selected.fiveHour {
            main.append(reading(id: "claude.session", title: "Session", window: window))
        }
        if let window = selected.sevenDay {
            main.append(reading(id: "claude.weekly", title: "Weekly", window: window))
        }
        if !main.isEmpty {
            return main.filter { $0.remainingPercent.isFinite }
        }
        let others = (snapshot.quota?.windows ?? []).filter { window in
            !claudeMainWindowIDs.contains(window.id) && window.id != QuotaWindow.claudeFableWeeklyID
        }
        return others.map { window in
            reading(
                id: window.id,
                title: window.title,
                window: ClaudeQuotaPresentationSelector.directWindow(window, snapshot: snapshot, now: now)
            )
        }.filter { $0.remainingPercent.isFinite }
    }

    private static func reading(
        id: String, title: String, window: DisplayedClaudeWindow
    ) -> ProviderQuotaFigure.Reading {
        ProviderQuotaFigure.Reading(
            windowID: id,
            windowTitle: title,
            remainingPercent: window.remainingPercent,
            resetsAt: window.resetsAt,
            freshness: window.isLastKnown ? .lastKnown : .current,
            checkedAt: window.observedAt,
            source: window.source
        )
    }

    private static func codexCandidates(snapshot: ProviderSnapshot, now: Date) -> [ProviderQuotaFigure.Reading] {
        let freshness: ProviderQuotaFigure.Freshness = snapshot.quotaStatus == .fresh ? .current : .lastKnown
        let checkedAt = usableTime(snapshot.quotaLastSuccessfulAt, now: now)
        return (snapshot.quota?.windows ?? []).filter { $0.remainingPercent.isFinite }.map { window in
            ProviderQuotaFigure.Reading(
                windowID: window.id,
                windowTitle: window.title,
                remainingPercent: window.remainingPercent,
                resetsAt: window.resetsAt.flatMap { $0.timeIntervalSince1970.isFinite ? $0 : nil },
                freshness: freshness,
                checkedAt: checkedAt,
                source: .direct
            )
        }
    }

    private static func usableTime(_ date: Date?, now: Date) -> Date? {
        guard now.timeIntervalSince1970.isFinite, let date,
              date.timeIntervalSince1970.isFinite, date <= now else { return nil }
        return date
    }

    /// A reset makes a reading wrong only when the reading was taken before it. An
    /// unknown reading time cannot show that it was taken after.
    private static func isSupersededByReset(_ reading: ProviderQuotaFigure.Reading, now: Date) -> Bool {
        guard let reset = reading.resetsAt, reset <= now else { return false }
        guard let checkedAt = reading.checkedAt else { return true }
        return checkedAt < reset
    }

    private static func lastKnown(_ reading: ProviderQuotaFigure.Reading) -> ProviderQuotaFigure.Reading {
        ProviderQuotaFigure.Reading(
            windowID: reading.windowID,
            windowTitle: reading.windowTitle,
            remainingPercent: reading.remainingPercent,
            resetsAt: reading.resetsAt,
            freshness: .lastKnown,
            checkedAt: reading.checkedAt,
            source: reading.source
        )
    }
}
```

In `Sources/NeedlbarWidgetSupport/WidgetPresentation.swift`, replace

```swift
    static func lastCheckedTime(_ checkedAt: Date, now: Date, calendar: Calendar, locale: Locale) -> String {
```

with

```swift
    public static func lastCheckedTime(_ checkedAt: Date, now: Date, calendar: Calendar, locale: Locale) -> String {
```

The second replacement adds one word and no comment, so the widget search guard has nothing new to read.

- [ ] **Step 4: Run the tests and see them pass**

Run the two commands of Step 2 again.

Expected: `exit 0` and `✔ Test run with 30 tests in 2 suites passed` (20 in the new suite and the 10 of `RestoredQuotaReadingConsumerTests`).

- [ ] **Step 5: Commit**

```bash
git add Sources/NeedlbarCore/Presentation/ProviderQuotaFigure.swift \
  Sources/NeedlbarWidgetSupport/WidgetPresentation.swift \
  Tests/NeedlbarCoreTests/ProviderQuotaFigureSelectorTests.swift \
  Tests/NeedlbarCoreTests/RestoredQuotaReadingConsumerTests.swift
git commit -m "feat(quota): one quota figure per provider, with its freshness" \
  -m "ProviderQuotaFigureSelector gives a provider the lowest quota window that is still valid and says whether it is current or last known. A reading whose limit reset after it was taken is left out and listed; one taken at or after its reset time is kept. A lower last-known window outranks a current higher one. The widget's last-checked time formatter becomes public so the tooltip can reuse it." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```


---

### Task 2: The menu bar names a last-known figure and drops a superseded one

**Files:**
- Modify: `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift:5-13, 52-53, 83-88, 94-105, 115-122, 126-130, 199-211, 215-232, 238-240, 256-262, 278-283, 305-309, 327-359`
- Test (new): `Tests/NeedlbarTests/MenuBarLastKnownQuotaTests.swift`
- Test (modify): `Tests/NeedlbarTests/MenuBarDashboardRendererTests.swift:81-83, 169-174, 190-200, 238, 251-257, 259-261, 302-306`
- Test (modify): `Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift:173-188`
- Test (modify): `Tests/NeedlbarTests/ClaudeStatusLineMaximumAgePresentationTests.swift:177`

**Interfaces:**
- Consumes: `ProviderQuotaFigureSelector.select(snapshot:now:)` and `.checkedTimeText(_:now:calendar:locale:)` (Task 1); `MetricFormatter.quotaRemaining(_:)` (`Sources/NeedlbarCore/Presentation/MetricFormatter.swift:24`).
- Produces:
  - `MenuBarDashboardValuePart.isDimmed: Bool` and `public init(_ text: String, samples: [String], isDimmed: Bool = false)`
  - `MenuBarDashboardRenderer.render(snapshot: CombinedUsageSnapshot, configuration: SystemMonitorConfiguration, availableWidth: Double, now: Date = .now, calendar: Calendar = .current, locale: Locale = .current) -> MenuBarDashboardRenderResult`
  - `MenuBarDashboardRenderResult.tooltip` carries the words; `title` and `textCandidates` carry the trailing "?".

This task changes what the renderer says. The image still draws every figure at full strength until Task 3; `isDimmed` is set here and drawn there. `HeadlineQuotaSelector` is not edited: the renderer simply stops calling it.


- [ ] **Step 1: Write the failing tests**

Create `Tests/NeedlbarTests/MenuBarLastKnownQuotaTests.swift`:

```swift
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
}
```

In `Tests/NeedlbarTests/MenuBarDashboardRendererTests.swift`, replace

```swift
        usageStatus: .fresh,
        quotaStatus: .fresh,
        updatedAt: Date(timeIntervalSince1970: 10_000)
    )
}
```

with

```swift
        usageStatus: .fresh,
        quotaStatus: .fresh,
        updatedAt: fixtureNow,
        quotaLastSuccessfulAt: fixtureNow
    )
}
```

In `Tests/NeedlbarTests/MenuBarDashboardRendererTests.swift`, replace

```swift
private func fixtureMonitorConfiguration() -> SystemMonitorConfiguration {
    SystemMonitorConfiguration()
}
```

with

```swift
private func fixtureMonitorConfiguration() -> SystemMonitorConfiguration {
    SystemMonitorConfiguration()
}

/// The time of the fixture's quota reading. Rendering at this time keeps it current.
private let fixtureNow = Date(timeIntervalSince1970: 10_000)
```

In `Tests/NeedlbarTests/MenuBarDashboardRendererTests.swift`, replace

```swift
    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(), configuration: configuration, availableWidth: 400
    )

    #expect(value.title.contains("AI CL 32%"))
    #expect(!value.title.contains("1.42M"))
```

with

```swift
    let value = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(), configuration: configuration, availableWidth: 400, now: fixtureNow
    )

    #expect(value.title.contains("AI CL 32%"))
    #expect(!value.title.contains("?"))
    #expect(!value.title.contains("1.42M"))
```

In `Tests/NeedlbarTests/MenuBarDashboardRendererTests.swift`, replace

```swift
    let r = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(),
        configuration: fixtureMonitorConfiguration(),
        availableWidth: 240
    )

    #expect(r.segments.map(\.moduleID) == [.cpu, .memory, .ai])
    #expect(r.segments.map(\.label) == ["CPU", "RAM", "Claude"])
    #expect(r.segments.map(\.primary.text) == ["24%", "80%", "32%"])
    #expect(r.segments[2].providerOverflowCount == 2)
    #expect(r.tooltip.contains("AI Claude 32%"))
```

with

```swift
    let r = MenuBarDashboardRenderer.render(
        snapshot: fixtureCombinedSnapshot(),
        configuration: fixtureMonitorConfiguration(),
        availableWidth: 240,
        now: fixtureNow
    )

    #expect(r.segments.map(\.moduleID) == [.cpu, .memory, .ai])
    #expect(r.segments.map(\.label) == ["CPU", "RAM", "Claude"])
    #expect(r.segments.map(\.primary.text) == ["24%", "80%", "32%"])
    #expect(r.segments.map(\.primary.isDimmed) == [false, false, false])
    #expect(r.segments[2].providerOverflowCount == 2)
    #expect(r.tooltip.contains("AI Claude 32% · Codex 55%"))
```

In `Tests/NeedlbarTests/MenuBarDashboardRendererTests.swift`, replace

```swift
@Test func staleLastKnownGoodKeepsTheSameSegments() {
```

with

```swift
@Test func staleQuotaDimsTheFigureAndKeepsItsTextAndWidth() {
```

In `Tests/NeedlbarTests/MenuBarDashboardRendererTests.swift`, replace

```swift
    let c = fixtureMonitorConfiguration()

    #expect(
        MenuBarDashboardRenderer.render(snapshot: base, configuration: c, availableWidth: 240).segments
            == MenuBarDashboardRenderer.render(snapshot: stale, configuration: c, availableWidth: 240).segments
    )
}
```

with

```swift
    let c = fixtureMonitorConfiguration()
    let fresh = MenuBarDashboardRenderer.render(
        snapshot: base, configuration: c, availableWidth: 240, now: fixtureNow
    ).segments
    let dimmed = MenuBarDashboardRenderer.render(
        snapshot: stale, configuration: c, availableWidth: 240, now: fixtureNow
    ).segments

    #expect(dimmed.map(\.primary.text) == fresh.map(\.primary.text))
    #expect(dimmed.map(\.primary.widthSamples) == fresh.map(\.primary.widthSamples))
    #expect(fresh.map(\.primary.isDimmed) == [false, false, false])
    #expect(dimmed.map(\.primary.isDimmed) == [false, false, true])
}
```

In `Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift`, replace

```swift
    // Spec §2: the menu bar is unchanged. It shows the restored percent with no
    // label, as it already shows an aged in-session value.
    @Test func theMenuBarShowsTheRestoredPercentUnlabelled() async throws {
        let claude = await restored(.claude, try claudeQuota())
        let codex = await restored(.codex, try codexQuota())
        let configuration = ModuleConfiguration(defaults: try freshDefaults())
        configuration.claude = ModuleSettings(isEnabled: true, metric: .quotaRemaining)
        configuration.codex = ModuleSettings(isEnabled: true, metric: .quotaRemaining)

        #expect(MenuBarTitleRenderer.render(
            module: .claude, snapshot: claude, allSnapshots: [claude, codex], configuration: configuration) == "Claude 64%")
        #expect(MenuBarTitleRenderer.render(
            module: .codex, snapshot: codex, allSnapshots: [claude, codex], configuration: configuration) == "Codex 70%")
        #expect(MenuBarTitleRenderer.render(
            module: .overview, snapshot: nil, allSnapshots: [claude, codex], configuration: configuration) == "AI 64%")
    }
```

with

```swift
    // The live menu bar (spec 2026-11-30 "label last-known quota" §5): a restored
    // percent is dimmed, marked in the plain title and named in the tooltip.
    @Test func theMenuBarDimsTheRestoredPercentAndNamesItLastKnown() async throws {
        let claude = await restored(.claude, try claudeQuota())
        let codex = await restored(.codex, try codexQuota())
        var configuration = SystemMonitorConfiguration()
        configuration.visibleModules = [.ai]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))

        let rendered = MenuBarDashboardRenderer.render(
            snapshot: CombinedUsageSnapshot(system: nil, providers: [claude, codex], capturedAt: now, systemAvailability: [:]),
            configuration: configuration, availableWidth: 240,
            now: now, calendar: calendar, locale: Locale(identifier: "en_GB"))

        #expect(rendered.segments.map(\.label) == ["Claude"])
        #expect(rendered.segments.map(\.primary.text) == ["64%"])
        #expect(rendered.segments.map(\.primary.isDimmed) == [true])
        #expect(rendered.tooltip.contains("Claude 64%, last known, checked 08:00"))
        #expect(rendered.tooltip.contains("Codex 70%, last known, checked 08:00"))
        #expect(rendered.textCandidates.contains { $0.contains("64%?") })
    }
```

In `Tests/NeedlbarTests/ClaudeStatusLineMaximumAgePresentationTests.swift`, replace

```swift
        #expect(rendered.tooltip.contains(older ? "Claude —" : "Claude 87%"))
```

with

```swift
        #expect(rendered.tooltip.contains(older ? "Claude —" : "Claude 87%, last known, received "))
```

In `Tests/NeedlbarTests/MenuBarDashboardRendererTests.swift`, replace

```swift
        quotaStatus: claude.quotaStatus,
        updatedAt: claude.updatedAt
    )
```

with

```swift
        quotaStatus: claude.quotaStatus,
        updatedAt: claude.updatedAt,
        quotaLastSuccessfulAt: claude.quotaLastSuccessfulAt
    )
```

The fixture now carries the time of its reading, and the two tests of the current path render at that time. The last replacement in `MenuBarDashboardRendererTests.swift` is the hand-built snapshot of `fableDoesNotChangeAdaptiveMenuTitleOrTooltip`; without the time its tooltip would lack "checked" and differ from the baseline's.

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"MenuBarLastKnownQuotaTests|RestoredQuotaReadingPresentationTests|ClaudeStatusLineMaximumAgePresentationTests|renderer[A-Z]|typedSegments|rawNetworkParts|unknownProvider|staleQuota|fableDoesNotChangeAdaptive"' > "${TMPDIR:-/tmp}/needlbar-label-t2.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-label-t2.log" | head -n 8
```

Expected: `exit 2` and compile errors such as `error: value of type 'MenuBarDashboardValuePart' has no member 'isDimmed'`, `error: extra argument 'isDimmed' in call` and `error: extra arguments at positions #4, #5, #6 in call`.

- [ ] **Step 3: Write the implementation**

In `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift`, replace

```swift
public struct MenuBarDashboardValuePart: Equatable, Sendable {
    public let text: String
    public let widthSamples: [String]

    public init(_ text: String, samples: [String]) {
        self.text = text
        self.widthSamples = samples
    }
}
```

with

```swift
public struct MenuBarDashboardValuePart: Equatable, Sendable {
    public let text: String
    public let widthSamples: [String]
    /// True for a last-known quota figure, which the two-line image draws lighter.
    public let isDimmed: Bool

    public init(_ text: String, samples: [String], isDimmed: Bool = false) {
        self.text = text
        self.widthSamples = samples
        self.isDimmed = isDimmed
    }
}
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift`, replace

```swift
    /// The complete, uncropped title shown by the status item tooltip.
    public let tooltip: String
```

with

```swift
    /// Every configured module, uncropped, with a last-known quota figure named in
    /// words. It is the status item's tooltip and its accessibility label.
    public let tooltip: String
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift`, replace

```swift
    public static func render(
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        availableWidth: Double
    ) -> MenuBarDashboardRenderResult {
        let configuredModuleIDs = orderedVisibleModules(configuration)
```

with

```swift
    /// When a quota figure is read, and how its checked time is written.
    private struct QuotaTime {
        let now: Date
        let calendar: Calendar
        let locale: Locale
    }

    /// How a quota figure that is last known is written.
    private enum QuotaStyle {
        /// The percent alone, for the two-line image, which dims it instead.
        case figure
        /// The percent with a trailing "?", for the plain title, which cannot dim.
        case marked
        /// The percent and the words, for the tooltip and VoiceOver.
        case described
    }

    public static func render(
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        availableWidth: Double,
        now: Date = .now,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> MenuBarDashboardRenderResult {
        let time = QuotaTime(now: now, calendar: calendar, locale: locale)
        let configuredModuleIDs = orderedVisibleModules(configuration)
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift`, replace

```swift
        let completeTitle = configuredModuleIDs
            .map { renderModule($0, snapshot: snapshot, configuration: configuration, layout: .expanded) }
            .joined(separator: "   ")
        let tooltip = completeTitle.isEmpty ? "Needlbar" : completeTitle

        let fitted = fit(
            configuredModuleIDs,
            snapshot: snapshot,
            configuration: configuration,
            layout: layout,
            availableWidth: availableWidth
        )
```

with

```swift
        let completeTitle = configuredModuleIDs
            .map {
                renderModule(
                    $0, snapshot: snapshot, configuration: configuration,
                    layout: .expanded, style: .described, time: time
                )
            }
            .joined(separator: "   ")
        let tooltip = completeTitle.isEmpty ? "Needlbar" : completeTitle

        let fitted = fit(
            configuredModuleIDs,
            snapshot: snapshot,
            configuration: configuration,
            layout: layout,
            availableWidth: availableWidth,
            time: time
        )
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift`, replace

```swift
            segments: configuredModuleIDs.map {
                segment($0, snapshot: snapshot, configuration: configuration)
            },
            textCandidates: textCandidates(
                configuredModuleIDs, snapshot: snapshot, configuration: configuration
            )
        )
    }
```

with

```swift
            segments: configuredModuleIDs.map {
                segment($0, snapshot: snapshot, configuration: configuration, time: time)
            },
            textCandidates: textCandidates(
                configuredModuleIDs, snapshot: snapshot, configuration: configuration, time: time
            )
        )
    }
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift`, replace

```swift
    private static func segment(
        _ id: MonitorModuleID,
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration
    ) -> MenuBarDashboardSegment {
```

with

```swift
    private static func segment(
        _ id: MonitorModuleID,
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        time: QuotaTime
    ) -> MenuBarDashboardSegment {
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift`, replace

```swift
            return .init(
                id,
                label: providerLabel(provider),
                primary: .init(
                    providerValue(
                        preference.metric,
                        snapshot: snapshot.providers.first { $0.provider == provider }
                    ),
                    samples: samples
                ),
                providerOverflowCount: max(0, providers.count - 1),
                compactLabel: compactProviderLabel(provider)
            )
```

with

```swift
            let providerSnapshot = snapshot.providers.first { $0.provider == provider }
            let isLastKnown = preference.metric == .remaining
                && providerSnapshot.map { quotaFigure($0, time: time).reading?.freshness == .lastKnown } == true
            return .init(
                id,
                label: providerLabel(provider),
                primary: .init(
                    providerValue(preference.metric, snapshot: providerSnapshot, style: .figure, time: time),
                    samples: samples,
                    isDimmed: isLastKnown
                ),
                providerOverflowCount: max(0, providers.count - 1),
                compactLabel: compactProviderLabel(provider)
            )
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift`, replace

```swift
    private static func textCandidates(
        _ ids: [MonitorModuleID],
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration
    ) -> [String] {
        guard !ids.isEmpty else { return [] }
        return stride(from: min(3, ids.count), through: 1, by: -1).flatMap { count in
            [MenuBarDashboardRenderResult.Layout.compact, .expanded].map { layout in
                title(
                    modules: Array(ids.prefix(count)),
                    omittedCount: ids.count - count,
                    snapshot: snapshot,
                    configuration: configuration,
                    layout: layout
                )
            }
        }
    }
```

with

```swift
    private static func textCandidates(
        _ ids: [MonitorModuleID],
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        time: QuotaTime
    ) -> [String] {
        guard !ids.isEmpty else { return [] }
        return stride(from: min(3, ids.count), through: 1, by: -1).flatMap { count in
            [MenuBarDashboardRenderResult.Layout.compact, .expanded].map { layout in
                title(
                    modules: Array(ids.prefix(count)),
                    omittedCount: ids.count - count,
                    snapshot: snapshot,
                    configuration: configuration,
                    layout: layout,
                    time: time
                )
            }
        }
    }
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift`, replace

```swift
        layout: MenuBarDashboardRenderResult.Layout,
        availableWidth: Double
    ) -> (title: String, layout: MenuBarDashboardRenderResult.Layout, moduleIDs: [MonitorModuleID], usesIconFallback: Bool) {
```

with

```swift
        layout: MenuBarDashboardRenderResult.Layout,
        availableWidth: Double,
        time: QuotaTime
    ) -> (title: String, layout: MenuBarDashboardRenderResult.Layout, moduleIDs: [MonitorModuleID], usesIconFallback: Bool) {
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift`, replace

```swift
                let candidate = title(
                    modules: shown,
                    omittedCount: omittedCount,
                    snapshot: snapshot,
                    configuration: configuration,
                    layout: candidateLayout
                )
```

with

```swift
                let candidate = title(
                    modules: shown,
                    omittedCount: omittedCount,
                    snapshot: snapshot,
                    configuration: configuration,
                    layout: candidateLayout,
                    time: time
                )
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift`, replace

```swift
        configuration: SystemMonitorConfiguration,
        layout: MenuBarDashboardRenderResult.Layout
    ) -> String {
        var values = modules.map {
            renderModule($0, snapshot: snapshot, configuration: configuration, layout: layout)
        }
```

with

```swift
        configuration: SystemMonitorConfiguration,
        layout: MenuBarDashboardRenderResult.Layout,
        time: QuotaTime
    ) -> String {
        var values = modules.map {
            renderModule(
                $0, snapshot: snapshot, configuration: configuration,
                layout: layout, style: .marked, time: time
            )
        }
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift`, replace

```swift
        configuration: SystemMonitorConfiguration,
        layout: MenuBarDashboardRenderResult.Layout
    ) -> String {
        switch id {
        case .cpu:
```

with

```swift
        configuration: SystemMonitorConfiguration,
        layout: MenuBarDashboardRenderResult.Layout,
        style: QuotaStyle,
        time: QuotaTime
    ) -> String {
        switch id {
        case .cpu:
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift`, replace

```swift
        case .ai:
            return renderAI(snapshot: snapshot, configuration: configuration, compact: layout == .compact)
        }
    }

    private static func renderAI(
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        compact: Bool
    ) -> String {
        let providers = configuration.aiOrder.filter { configuration.ai[$0]?.menuBarVisible ?? true }
        let values = providers.prefix(compact ? 1 : providers.count).compactMap { provider -> String? in
            let preference = configuration.ai[provider] ?? AIProviderDisplayPreference()
            let providerSnapshot = snapshot.providers.first { $0.provider == provider }
            let value = providerValue(preference.metric, snapshot: providerSnapshot)
            let label = compact ? compactProviderLabel(provider) : providerLabel(provider)
            return "\(label) \(value)"
        }
        guard !values.isEmpty else { return "AI —" }
        let remaining = compact ? providers.count - values.count : 0
        return "AI \(values.joined(separator: " · "))\(remaining > 0 ? " +\(remaining)" : "")"
    }

    private static func providerValue(_ metric: AIProviderDisplayMetric, snapshot: ProviderSnapshot?) -> String {
        guard let snapshot else { return "—" }
        switch metric {
        case .usage:
            return snapshot.usage.map { tokens($0.today.totalTokens) } ?? "—"
        case .remaining:
            return HeadlineQuotaSelector.mostConstrained([snapshot]).map {
                MetricFormatter.quotaRemaining($0.remainingPercent)
            } ?? "—"
        case .cost:
```

with

```swift
        case .ai:
            return renderAI(
                snapshot: snapshot, configuration: configuration,
                compact: layout == .compact, style: style, time: time
            )
        }
    }

    private static func renderAI(
        snapshot: CombinedUsageSnapshot,
        configuration: SystemMonitorConfiguration,
        compact: Bool,
        style: QuotaStyle,
        time: QuotaTime
    ) -> String {
        let providers = configuration.aiOrder.filter { configuration.ai[$0]?.menuBarVisible ?? true }
        let values = providers.prefix(compact ? 1 : providers.count).compactMap { provider -> String? in
            let preference = configuration.ai[provider] ?? AIProviderDisplayPreference()
            let providerSnapshot = snapshot.providers.first { $0.provider == provider }
            let value = providerValue(preference.metric, snapshot: providerSnapshot, style: style, time: time)
            let label = compact ? compactProviderLabel(provider) : providerLabel(provider)
            return "\(label) \(value)"
        }
        guard !values.isEmpty else { return "AI —" }
        let remaining = compact ? providers.count - values.count : 0
        return "AI \(values.joined(separator: " · "))\(remaining > 0 ? " +\(remaining)" : "")"
    }

    private static func quotaFigure(_ snapshot: ProviderSnapshot, time: QuotaTime) -> ProviderQuotaFigure {
        ProviderQuotaFigureSelector.select(snapshot: snapshot, now: time.now)
    }

    /// The lowest window that is still valid. A last-known one is written as `style` says.
    private static func remainingValue(_ snapshot: ProviderSnapshot, style: QuotaStyle, time: QuotaTime) -> String {
        let figure = quotaFigure(snapshot, time: time)
        guard let reading = figure.reading else {
            return style == .described && figure.awaitsFreshReading ? "—, awaiting fresh reading" : "—"
        }
        let percent = MetricFormatter.quotaRemaining(reading.remainingPercent)
        guard reading.freshness == .lastKnown else { return percent }
        switch style {
        case .figure:
            return percent
        case .marked:
            return "\(percent)?"
        case .described:
            guard let checkedAt = reading.checkedAt else { return "\(percent), last known" }
            let verb = reading.source == .claudeCodeStatusLine ? "received" : "checked"
            let checked = ProviderQuotaFigureSelector.checkedTimeText(
                checkedAt, now: time.now, calendar: time.calendar, locale: time.locale
            )
            return "\(percent), last known, \(verb) \(checked)"
        }
    }

    private static func providerValue(
        _ metric: AIProviderDisplayMetric,
        snapshot: ProviderSnapshot?,
        style: QuotaStyle,
        time: QuotaTime
    ) -> String {
        guard let snapshot else { return "—" }
        switch metric {
        case .usage:
            return snapshot.usage.map { tokens($0.today.totalTokens) } ?? "—"
        case .remaining:
            return remainingValue(snapshot, style: style, time: time)
        case .cost:
```

`MenuBarTitleRenderer` and `HeadlineQuotaSelector` are untouched and their own tests stay as they are.

- [ ] **Step 4: Run the tests and see them pass**

Run the two commands of Step 2 again.

Expected: `exit 0` and `✔ Test run with 39 tests in 3 suites passed` (11 in the new suite, the two edited suites, and the renderer file's top-level tests).

- [ ] **Step 5: Commit**

```bash
git add Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift \
  Tests/NeedlbarTests/ClaudeStatusLineMaximumAgePresentationTests.swift \
  Tests/NeedlbarTests/MenuBarDashboardRendererTests.swift Tests/NeedlbarTests/MenuBarLastKnownQuotaTests.swift \
  Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift
git commit -m "feat(menu-bar): name a last-known quota figure and drop one its reset has superseded" \
  -m "The live renderer takes its quota figure from ProviderQuotaFigureSelector. A last-known figure is flagged for dimming, marked with a trailing question mark in the plain title, and named in the tooltip, which is also the VoiceOver label: last known, checked or received, and the time. After every shown limit has reset the figure is a dash and the tooltip says awaiting fresh reading. The renderer takes now, calendar and locale. The pin that covered the unused title renderer now covers the live one." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```


---

### Task 3: The two-line image draws a last-known figure dimmed

**Files:**
- Modify: `Sources/Needlbar/MenuBar/MenuBarDashboardTwoLineLayout.swift:21-30, 54-63, 176-180, 199-206`
- Modify: `Sources/Needlbar/MenuBar/MenuBarDashboardImageRenderer.swift:48`
- Test (new): `Tests/NeedlbarTests/MenuBarDimmedFigureDrawingTests.swift`

**Interfaces:**
- Consumes: `MenuBarDashboardValuePart.isDimmed` (Task 2); `MenuBarDashboardTwoLineLayout.fit(segments:width:height:scale:)` (`Sources/Needlbar/MenuBar/MenuBarDashboardTwoLineLayout.swift:82`); `MenuBarDashboardImageRenderer.render(layout:scale:)` (`Sources/Needlbar/MenuBar/MenuBarDashboardImageRenderer.swift:6`).
- Produces:
  - `MenuBarGlyphs.dimmedValueAlpha: CGFloat` (`0.55`) and `MenuBarGlyphs.line(_ text: String, role: MenuBarTextRole, isDimmed: Bool = false) -> CTLine`
  - `MenuBarDashboardTwoLineLayout.Run.isDimmed: Bool`, with `init(text:role:baseline:inkRect:isDimmed: Bool = false)`

Only the colour's alpha changes. `advance` and `bounds` keep calling `line` without the flag, so every measurement, and with it the item's width, is the same. The image stays a template, so the alpha is a share of the menu bar's own foreground colour in light and dark. The presenter needs no change: `Run` and the value part are part of what it compares, so a change of `isDimmed` alone installs a new image.


- [ ] **Step 1: Write the failing tests**

Create `Tests/NeedlbarTests/MenuBarDimmedFigureDrawingTests.swift`:

```swift
import AppKit
import Testing
@testable import NeedlbarApp
@testable import NeedlbarCore

// How a last-known quota figure is drawn in the menu bar's two-line image
// (spec 2026-11-30 "label last-known quota" §5): lighter, the same size, still a template.
@Suite("MenuBarDimmedFigureDrawingTests", .serialized)
@MainActor
struct MenuBarDimmedFigureDrawingTests {
    private func segment(isDimmed: Bool) -> MenuBarDashboardSegment {
        .init(.ai, label: "Claude", primary: .init("64%", samples: ["100%", "—"], isDimmed: isDimmed))
    }

    private func layout(isDimmed: Bool, scale: CGFloat = 2) throws -> MenuBarDashboardTwoLineLayout {
        try #require(MenuBarDashboardTwoLineLayout.fit(
            segments: [segment(isDimmed: isDimmed)], width: 240, height: 22, scale: scale
        ))
    }

    /// The strongest alpha in the top half (the label) and in the bottom half (the figure).
    private func strongestAlpha(isDimmed: Bool, scale: CGFloat) throws -> (label: Int, figure: Int, isTemplate: Bool) {
        let image = try #require(MenuBarDashboardImageRenderer.render(
            layout: try layout(isDimmed: isDimmed, scale: scale), scale: scale
        ))
        let representation = try #require(image.representations.compactMap { $0 as? NSBitmapImageRep }.first)
        let bytes = try #require(representation.bitmapData)
        var label = 0
        var figure = 0
        for row in 0..<representation.pixelsHigh {
            for column in 0..<representation.pixelsWide {
                let alpha = Int(bytes[row * representation.bytesPerRow + column * 4 + 3])
                if row < representation.pixelsHigh / 2 {
                    label = max(label, alpha)
                } else {
                    figure = max(figure, alpha)
                }
            }
        }
        return (label, figure, image.isTemplate)
    }

    private func result(isDimmed: Bool, title: String = "AI CL 64%") -> MenuBarDashboardRenderResult {
        .init(
            layout: .compact,
            title: title,
            moduleIDs: [.ai],
            tooltip: "AI Claude 64%, last known, checked 08:00",
            segments: [segment(isDimmed: isDimmed)],
            textCandidates: [title]
        )
    }

    private func button(height: CGFloat) -> NSButton {
        let button = NSButton(frame: NSRect(x: 0, y: 0, width: 240, height: height))
        button.isBordered = false
        return button
    }

    @Test func theDimmedStrengthIsFiftyFivePercent() {
        #expect(MenuBarGlyphs.dimmedValueAlpha == 0.55)
    }

    @Test func aDimmedRunKeepsTheSizeAndInkOfAnUndimmedOne() throws {
        let plain = try layout(isDimmed: false)
        let dimmed = try layout(isDimmed: true)

        #expect(dimmed.size == plain.size)
        #expect(dimmed.columnOrigins == plain.columnOrigins)
        #expect(dimmed.runs.map(\.text) == ["Claude", "64%"])
        #expect(dimmed.runs.map(\.inkRect) == plain.runs.map(\.inkRect))
        #expect(dimmed.runs.map(\.baseline) == plain.runs.map(\.baseline))
        #expect(plain.runs.map(\.isDimmed) == [false, false])
        #expect(dimmed.runs.map(\.isDimmed) == [false, true])
        #expect(dimmed != plain)
    }

    @Test(arguments: [CGFloat(1), 2]) func theDimmedFigureIsDrawnLighterInATemplateImage(_ scale: CGFloat) throws {
        let plain = try strongestAlpha(isDimmed: false, scale: scale)
        let dimmed = try strongestAlpha(isDimmed: true, scale: scale)

        #expect(plain.isTemplate)
        #expect(dimmed.isTemplate)
        #expect(plain.figure > 0)
        // The label above the figure keeps its full strength.
        #expect(dimmed.label == plain.label)
        let ratio = Double(dimmed.figure) / Double(plain.figure)
        #expect(abs(ratio - 0.55) < 0.03)
    }

    @Test func aChangeToLastKnownWithTheSameTextInstallsANewImage() throws {
        let button = button(height: 24)
        let geometry = MenuBarDashboardButtonPresenter.Geometry(
            bounds: button.bounds.size, budget: 240, scale: 2, appearance: .aqua
        )
        let presenter = MenuBarDashboardButtonPresenter(
            button: button, width: { 240 }, setLength: { _ in }, geometry: { geometry }
        )

        presenter.present(result(isDimmed: false))
        let original = try #require(button.image)
        presenter.present(result(isDimmed: false))
        #expect(button.image === original)

        presenter.present(result(isDimmed: true))
        #expect(button.image !== original)
        #expect(button.image?.isTemplate == true)
        #expect(button.title.isEmpty)
        #expect(button.toolTip == "AI Claude 64%, last known, checked 08:00")
        #expect(button.accessibilityLabel() == "AI Claude 64%, last known, checked 08:00")
    }

    @Test func thePlainTitleShowsTheMarkedFigureWhenTheImageCannotBeUsed() {
        let button = button(height: 12)
        let presenter = MenuBarDashboardButtonPresenter(button: button, width: { 240 }, setLength: { _ in })

        presenter.present(result(isDimmed: true, title: "AI CL 64%?"))

        #expect(button.image == nil)
        #expect(button.title == "AI CL 64%?")
        #expect(button.accessibilityLabel() == "AI Claude 64%, last known, checked 08:00")
    }
}
```

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"MenuBarDimmedFigureDrawingTests|MenuBarTwoLineLayoutTests|MenuBarStatusImageRendererTests|MenuBarDashboardButtonPresenterTests"' > "${TMPDIR:-/tmp}/needlbar-label-t3.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-label-t3.log" | head -n 8
```

Expected: `exit 2` and compile errors such as `error: type 'MenuBarGlyphs' has no member 'dimmedValueAlpha'` and `error: value of type 'MenuBarDashboardTwoLineLayout.Run' has no member 'isDimmed'`.

- [ ] **Step 3: Write the implementation**

In `Sources/Needlbar/MenuBar/MenuBarDashboardTwoLineLayout.swift`, replace

```swift
    static func line(_ text: String, role: MenuBarTextRole) -> CTLine {
        let string = NSAttributedString(
            string: text,
            attributes: [
                .font: font(for: role),
                .foregroundColor: NSColor.black,
            ]
        )
        return CTLineCreateWithAttributedString(string as CFAttributedString)
    }
```

with

```swift
    /// The strength of a last-known quota figure. The image is a template, so this
    /// is a share of the menu bar's own foreground colour in light and dark.
    static let dimmedValueAlpha: CGFloat = 0.55

    static func line(_ text: String, role: MenuBarTextRole, isDimmed: Bool = false) -> CTLine {
        let string = NSAttributedString(
            string: text,
            attributes: [
                .font: font(for: role),
                .foregroundColor: NSColor.black.withAlphaComponent(isDimmed ? dimmedValueAlpha : 1),
            ]
        )
        return CTLineCreateWithAttributedString(string as CFAttributedString)
    }
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardTwoLineLayout.swift`, replace

```swift
        let baseline: CGPoint
        let inkRect: CGRect

        init(text: String, role: MenuBarTextRole, baseline: CGPoint, inkRect: CGRect) {
            self.text = text
            self.role = role
            self.baseline = baseline
            self.inkRect = inkRect
        }
    }
```

with

```swift
        let baseline: CGPoint
        let inkRect: CGRect
        let isDimmed: Bool

        init(text: String, role: MenuBarTextRole, baseline: CGPoint, inkRect: CGRect, isDimmed: Bool = false) {
            self.text = text
            self.role = role
            self.baseline = baseline
            self.inkRect = inkRect
            self.isDimmed = isDimmed
        }
    }
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardTwoLineLayout.swift`, replace

```swift
                appendRun(segment.primary.text, role: .value, leadingX: x, baselineY: valueBaseline, runs: &runs)
                if let secondary = segment.secondary {
                    let secondaryX = x + partWidth(segment.primary, scale: scale) + partGap
                    appendRun(secondary.text, role: .value, leadingX: secondaryX, baselineY: valueBaseline, runs: &runs)
                }
```

with

```swift
                appendRun(
                    segment.primary.text, role: .value, leadingX: x, baselineY: valueBaseline,
                    isDimmed: segment.primary.isDimmed, runs: &runs
                )
                if let secondary = segment.secondary {
                    let secondaryX = x + partWidth(segment.primary, scale: scale) + partGap
                    appendRun(
                        secondary.text, role: .value, leadingX: secondaryX, baselineY: valueBaseline,
                        isDimmed: secondary.isDimmed, runs: &runs
                    )
                }
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardTwoLineLayout.swift`, replace

```swift
        leadingX: CGFloat,
        baselineY: CGFloat,
        runs: inout [Run]
    ) {
        let glyphBounds = MenuBarGlyphs.bounds(text, role: role)
        let baseline = CGPoint(x: leadingX - glyphBounds.minX, y: baselineY)
        runs.append(.init(text: text, role: role, baseline: baseline, inkRect: glyphBounds.offsetBy(dx: baseline.x, dy: baseline.y)))
    }
```

with

```swift
        leadingX: CGFloat,
        baselineY: CGFloat,
        isDimmed: Bool = false,
        runs: inout [Run]
    ) {
        let glyphBounds = MenuBarGlyphs.bounds(text, role: role)
        let baseline = CGPoint(x: leadingX - glyphBounds.minX, y: baselineY)
        runs.append(.init(
            text: text, role: role, baseline: baseline,
            inkRect: glyphBounds.offsetBy(dx: baseline.x, dy: baseline.y), isDimmed: isDimmed
        ))
    }
```

In `Sources/Needlbar/MenuBar/MenuBarDashboardImageRenderer.swift`, replace

```swift
            CTLineDraw(MenuBarGlyphs.line(run.text, role: run.role), graphics)
```

with

```swift
            CTLineDraw(MenuBarGlyphs.line(run.text, role: run.role, isDimmed: run.isDimmed), graphics)
```

- [ ] **Step 4: Run the tests and see them pass**

Run the two commands of Step 2 again.

Expected: `exit 0` and `✔ Test run with 23 tests in 4 suites passed` (5 in the new suite and the three existing menu bar drawing suites).

- [ ] **Step 5: Commit**

```bash
git add Sources/Needlbar/MenuBar/MenuBarDashboardImageRenderer.swift \
  Sources/Needlbar/MenuBar/MenuBarDashboardTwoLineLayout.swift \
  Tests/NeedlbarTests/MenuBarDimmedFigureDrawingTests.swift
git commit -m "feat(menu-bar): draw a last-known quota figure dimmed" \
  -m "A dimmed value run is drawn with black at 55 percent alpha inside the template image, so it is a share of the menu bar's own colour in light and dark. Font, weight, glyph bounds and width are unchanged. The label above the figure and the dash keep full strength." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```


---

### Task 4: The dashboard rows say Last known and Awaiting fresh reading

**Files:**
- Create: `Sources/Needlbar/Modules/Provider/QuotaFigureTexts.swift`
- Modify: `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift:169-171, 259-264, 275-289, 300-312`
- Modify: `Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift:411-419, 550-560`
- Test (new): `Tests/NeedlbarTests/DashboardQuotaFigureTests.swift`
- Test (modify): `Tests/NeedlbarTests/AccessibilityHostedView.swift:10-14, 62, 82`
- Test (modify): `Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift:105, 121-126`
- Test (modify): `Tests/NeedlbarTests/ClaudeQuotaFreshnessPresentationTests.swift:157-158`

**Interfaces:**
- Consumes: `ProviderQuotaFigureSelector.select(snapshot:now:)` and `ProviderQuotaFigure` (Task 1); `QuotaWindowTitles.title(for:provider:)` (`Sources/NeedlbarCore/State/QuotaLastReading.swift:17-33`); `MetricFormatter.quotaRemaining(_:)`; `ProviderPopoverPresentation` (`Sources/Needlbar/Modules/Provider/ProviderPopoverView.swift:49-201`), which is not edited and still supplies `quotaStatus`, `statusText`, `action`, `quotaUnavailable`, `quotaFailureReasonText` and Fable.
- Produces:
  - `public struct QuotaFigureTexts: Equatable, Sendable { public let percent: String?; public let isLastKnown: Bool; public let awaitingText: String?; public let sourceText: String?; public let observationLabel: String; public let lastCheckedText: String?; public init(provider: ProviderID, figure: ProviderQuotaFigure) }`
  - `SystemDashboardPresentation.AIProvider.quotaAwaitingText: String?`
  - `AccessibilityHostedView.staticTexts: [String]` (test helper)

The field-by-field rules are the table in spec §6. Claude's quota words apply for every metric, as today. Another provider's apply only while its row's metric is Remaining; with another metric every field keeps its present source (Decisions 2).


- [ ] **Step 1: Write the failing tests**

Create `Tests/NeedlbarTests/DashboardQuotaFigureTests.swift`:

```swift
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
        #expect(row.value == "64%")
        #expect(row.compactQuotaValue == "64%")
        #expect(row.compactQuotaLabel == "Quota remaining")
        #expect(!row.quotaIsLastKnown)
        #expect(row.quotaLastKnownRemaining == nil)
        #expect(row.quotaAwaitingText == nil)
        #expect(row.quotaSourceText == "Claude usage")
        #expect(row.quotaObservationLabel == "Last checked")
        #expect(row.quotaLastCheckedText == text(checkedAt))
    }

    @Test func aLastKnownClaudeFigureIsLabelledWithItsTime() throws {
        let row = try row(try claude(), after: 21 * 60)
        #expect(row.value == "—")
        #expect(row.compactQuotaValue == "64%")
        #expect(row.compactQuotaLabel == "Last known")
        #expect(row.quotaIsLastKnown)
        #expect(row.quotaLastKnownRemaining == "64%")
        #expect(row.quotaAwaitingText == nil)
        #expect(row.quotaLastCheckedText == text(checkedAt))
    }

    @Test func aSupersededSessionLeavesTheWeeklyFigureAndNamesWhatIsAwaited() throws {
        let snapshot = try claude(sessionReset: checkedAt.addingTimeInterval(100))
        let current = try row(snapshot, after: 200)
        #expect(current.compactQuotaValue == "80%")
        #expect(current.compactQuotaLabel == "Quota remaining")
        #expect(!current.quotaIsLastKnown)
        #expect(current.quotaAwaitingText == "Session · Awaiting fresh reading")
        #expect(current.quotaLastCheckedText == text(checkedAt))

        let aged = try row(snapshot, after: 21 * 60)
        #expect(aged.compactQuotaValue == "80%")
        #expect(aged.compactQuotaLabel == "Last known")
        #expect(aged.quotaLastKnownRemaining == "80%")
        #expect(aged.quotaAwaitingText == "Session · Awaiting fresh reading")
    }

    @Test func whenEveryClaudeWindowHasResetTheRowAwaitsAFreshReading() throws {
        let row = try row(try claude(status: .stale(lastSuccessfulAt: checkedAt)), after: 4 * 86_400)
        #expect(row.value == "—")
        #expect(row.compactQuotaValue == "—")
        #expect(row.compactQuotaLabel == "Quota remaining")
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
        #expect(row.caption == "Tokens today")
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
            #expect(row.value == popover.headlineQuotaRemaining ?? "—", "\(name)")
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
        #expect(row.value == "70%")
        #expect(row.caption == "Quota remaining")
        #expect(row.compactQuotaLabel == "Quota remaining")
        #expect(!row.quotaIsLastKnown)
        #expect(row.quotaLastKnownRemaining == nil)
        #expect(row.quotaAwaitingText == nil)
        #expect(row.quotaLastCheckedText == nil)
        #expect(row.quotaSourceText == nil)
        #expect(row.statusText == nil)
    }

    @Test func aKeptCodexValueSaysLastKnownAndWhenItWasChecked() throws {
        let expected: [(DataStatus, String)] = [
            (.stale(lastSuccessfulAt: checkedAt), "Stale"),
            (.error(message: "Refresh failed.", lastSuccessfulAt: checkedAt), "Error"),
        ]
        for (status, statusText) in expected {
            let row = try row(try codex(status: status))
            #expect(row.value == "70%")
            #expect(row.caption == "Last known")
            #expect(row.compactQuotaLabel == "Last known")
            #expect(row.quotaIsLastKnown)
            // The row's value already shows the percent, so it is not named again.
            #expect(row.quotaLastKnownRemaining == nil)
            #expect(row.statusText == statusText)
            #expect(row.quotaObservationLabel == "Last checked")
            #expect(row.quotaLastCheckedText == text(checkedAt))
            #expect(row.quotaSourceText == nil)
            #expect(row.quotaAwaitingText == nil)
        }
    }

    @Test func aSupersededCodexWindowIsAwaitedByItsFixedName() throws {
        let passed = checkedAt.addingTimeInterval(30)
        let one = try row(try codex(secondaryReset: passed))
        #expect(one.value == "90%")
        #expect(one.caption == "Quota remaining")
        #expect(one.quotaAwaitingText == "Secondary · Awaiting fresh reading")
        #expect(one.quotaLastCheckedText == nil)

        let providerTitle = try row(try codex(primaryReset: passed, primaryTitle: "Provider text"))
        #expect(providerTitle.value == "70%")
        #expect(providerTitle.quotaAwaitingText == "Primary · Awaiting fresh reading")

        let unknown = try QuotaWindow(id: "codex.tertiary", title: "Provider text", usedPercent: 99, resetsAt: passed)
        let unnamed = try row(try codex(extra: [unknown]))
        #expect(unnamed.value == "70%")
        #expect(unnamed.quotaAwaitingText == "Awaiting fresh reading")

        let both = try row(try codex(
            primaryReset: passed, secondaryReset: passed, status: .stale(lastSuccessfulAt: checkedAt)))
        #expect(both.value == "—")
        #expect(both.caption == "Quota remaining")
        #expect(!both.quotaIsLastKnown)
        #expect(both.quotaAwaitingText == "Awaiting fresh reading")
        #expect(both.quotaLastCheckedText == text(checkedAt))
    }

    @Test func aCodexRowWithAnotherMetricIsUnchanged() throws {
        let passed = checkedAt.addingTimeInterval(30)
        for metric in [AIProviderDisplayMetric.usage, .cost, .connectionStatus] {
            let row = try row(
                try codex(secondaryReset: passed, status: .stale(lastSuccessfulAt: checkedAt)), metric: metric)
            #expect(row.caption != "Last known")
            #expect(row.compactQuotaLabel == "Quota remaining")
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
        #expect(row.caption == "Quota remaining")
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
            #expect(shown.filter { $0 == "Last known" }.count == 1, "\(shown)")
            #expect(shown.contains("· Stale"), "\(shown)")
            #expect(shown.contains("Last checked \(text(checked))"), "\(shown)")
            #expect(!shown.contains { $0.hasPrefix("Last known ·") }, "\(shown)")
        }
    }
}
```

In `Tests/NeedlbarTests/AccessibilityHostedView.swift`, replace

```swift
    struct Item: CustomStringConvertible {
        let role: String
        let label: String
        var description: String { "\(role)|\(label)" }
    }
```

with

```swift
    struct Item: CustomStringConvertible {
        let role: String
        let label: String
        /// A plain `Text` carries its words here, not in its label.
        var value = ""
        var description: String { "\(role)|\(label)" }
    }
```

In `Tests/NeedlbarTests/AccessibilityHostedView.swift`, replace

```swift
    var buttons: [String] { items.filter { $0.role == "AXButton" }.map(\.label) }
```

with

```swift
    var buttons: [String] { items.filter { $0.role == "AXButton" }.map(\.label) }

    /// The words of every plain text on screen, in order.
    var staticTexts: [String] { items.filter { $0.role == "AXStaticText" }.map(\.value) }
```

In `Tests/NeedlbarTests/AccessibilityHostedView.swift`, replace

```swift
        if !(node is NSView) { items.append((Item(role: role, label: label), node)) }
```

with

```swift
        let value = (node.value(forKey: "accessibilityValue") as? String) ?? ""
        if !(node is NSView) { items.append((Item(role: role, label: label, value: value), node)) }
```

In `Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift`, replace

```swift
    @Test func codexShowsTheRestoredReadingWithTheStaleLabelAndNoLastKnownText() async throws {
```

with

```swift
    @Test func codexShowsTheRestoredReadingAsLastKnownWithItsCheckedTime() async throws {
```

In `Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift`, replace

```swift
        #expect(row.value == "70%")
        #expect(row.quotaStatus == .stale)
        #expect(row.statusText == "Stale")
        #expect(!row.quotaIsLastKnown)
        #expect(row.compactQuotaLabel == "Quota remaining")
    }
```

with

```swift
        #expect(row.value == "70%")
        #expect(row.quotaStatus == .stale)
        #expect(row.statusText == "Stale")
        #expect(row.quotaIsLastKnown)
        #expect(row.caption == "Last known")
        #expect(row.compactQuotaLabel == "Last known")
        #expect(row.quotaLastKnownRemaining == nil)
        #expect(row.quotaLastCheckedText
            == DateFormatter.localizedString(from: restoredAt, dateStyle: .medium, timeStyle: .short))
        #expect(row.quotaAwaitingText == nil)
    }
```

In `Tests/NeedlbarTests/ClaudeQuotaFreshnessPresentationTests.swift`, replace

```swift
                #expect([dashboardClaude?.quotaIsLastKnown ?? false,
                         dashboardClaude?.fable?.isLastKnown ?? false] == state, "\(name)")
```

with

```swift
                // The dashboard row drops a reading that its reset has superseded
                // (spec 2026-11-30 "label last-known quota" §6); the popover does not.
                let superseded = name == "direct reset" && state[0]
                #expect([dashboardClaude?.quotaIsLastKnown ?? false,
                         dashboardClaude?.fable?.isLastKnown ?? false]
                    == (superseded ? [false, state[1]] : state), "\(name)")
                #expect(dashboardClaude?.quotaAwaitingText == (superseded ? "Awaiting fresh reading" : nil), "\(name)")
                #expect(dashboardClaude?.compactQuotaValue
                    == (superseded ? "—" : popover.headlineQuotaRemaining ?? popover.lastKnownQuotaRemaining ?? "—"), "\(name)")
```

`codexShowsTheRestoredReadingWithTheStaleLabelAndNoLastKnownText` is renamed because its subject changed; its popover assertions stay, since `ProviderPopoverPresentation` is not edited. In `ClaudeQuotaFreshnessPresentationTests`, only the "direct reset" case changes: after the reset the dashboard row drops the reading while the popover presentation still calls it last known.

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"DashboardQuotaFigureTests|RestoredQuotaReadingPresentationTests|ClaudeQuotaFreshnessPresentationTests|ClaudeStatusLineMaximumAgePresentationTests|ClaudeStatusLineFallbackIntegrationTests|ClaudeCheckNowActionTests|ClaudeAutomaticChecksDashboardTests|dashboard[A-Z]"' > "${TMPDIR:-/tmp}/needlbar-label-t4.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-label-t4.log" | head -n 8
```

Expected: `exit 2` and compile errors such as `error: value of type 'SystemDashboardPresentation.AIProvider' has no member 'quotaAwaitingText'` and `error: cannot find 'QuotaFigureTexts' in scope`.

- [ ] **Step 3: Write the implementation**

Create `Sources/Needlbar/Modules/Provider/QuotaFigureTexts.swift`:

```swift
import Foundation
import NeedlbarCore

/// The words the dashboard row and Settings show for one provider's quota figure.
/// Both build them here, so they cannot differ.
public struct QuotaFigureTexts: Equatable, Sendable {
    /// The percent of the figure's reading; `nil` when there is none.
    public let percent: String?
    /// True when the figure's reading is last known.
    public let isLastKnown: Bool
    /// Set when a reading was left out because its limit reset after it was taken.
    public let awaitingText: String?
    /// Claude only: where the described reading came from.
    public let sourceText: String?
    /// "Received locally" for a status-line reading, otherwise "Last checked".
    public let observationLabel: String
    /// The described reading's time, medium date and short time.
    public let lastCheckedText: String?

    public init(provider: ProviderID, figure: ProviderQuotaFigure) {
        percent = figure.reading.map { MetricFormatter.quotaRemaining($0.remainingPercent) }
        isLastKnown = figure.reading?.freshness == .lastKnown
        awaitingText = Self.awaitingText(provider: provider, figure: figure)
        // The reading shown, or when there is none the superseded one checked last.
        let described = figure.reading ?? Self.mostRecentlyChecked(figure.supersededByReset)
        if provider == .claude, let described {
            sourceText = described.source == .claudeCodeStatusLine ? "Reported by Claude Code" : "Claude usage"
        } else {
            sourceText = nil
        }
        observationLabel = described?.source == .claudeCodeStatusLine ? "Received locally" : "Last checked"
        lastCheckedText = described?.checkedAt.map {
            DateFormatter.localizedString(from: $0, dateStyle: .medium, timeStyle: .short)
        }
    }

    private static func awaitingText(provider: ProviderID, figure: ProviderQuotaFigure) -> String? {
        guard figure.awaitsFreshReading else { return nil }
        let plain = "Awaiting fresh reading"
        guard figure.reading != nil else { return plain }
        var names: [String] = []
        for reading in figure.supersededByReset {
            // Only the fixed names: a provider-supplied title is never shown here.
            guard let name = QuotaWindowTitles.title(for: reading.windowID, provider: provider) else { return plain }
            names.append(name)
        }
        return "\(names.joined(separator: ", ")) · \(plain)"
    }

    private static func mostRecentlyChecked(_ readings: [ProviderQuotaFigure.Reading]) -> ProviderQuotaFigure.Reading? {
        var latest: ProviderQuotaFigure.Reading?
        for reading in readings {
            guard let best = latest else {
                latest = reading
                continue
            }
            if let checkedAt = reading.checkedAt, checkedAt > (best.checkedAt ?? .distantPast) {
                latest = reading
            }
        }
        return latest
    }
}
```

In `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift`, replace

```swift
        public let quotaIsLastKnown: Bool
        public let quotaLastKnownRemaining: String?
        public let quotaUnavailable: Bool
```

with

```swift
        public let quotaIsLastKnown: Bool
        public let quotaLastKnownRemaining: String?
        /// "Awaiting fresh reading", with the window's name in front when another
        /// window still shows, once a reading's limit has reset since it was taken.
        public let quotaAwaitingText: String?
        public let quotaUnavailable: Bool
```

In `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift`, replace

```swift
                ? DashboardReadabilityPolicy.providerStatus(usage: usageStatus, quota: .fresh)
                : DashboardReadabilityPolicy.providerStatus(usage: usageStatus, quota: quotaStatus)
            return AIProvider(
                provider: provider,
                value: Self.providerValue(preference.metric, snapshot: providerSnapshot, popover: popover),
                caption: Self.providerCaption(preference.metric),
```

with

```swift
                ? DashboardReadabilityPolicy.providerStatus(usage: usageStatus, quota: .fresh)
                : DashboardReadabilityPolicy.providerStatus(usage: usageStatus, quota: quotaStatus)
            // One figure for the menu bar, this row and Settings. Claude's quota texts
            // apply for every metric; another provider's only while its row shows quota.
            let figure = providerSnapshot.map { ProviderQuotaFigureSelector.select(snapshot: $0, now: now) }
                ?? ProviderQuotaFigure(reading: nil, supersededByReset: [])
            let texts = QuotaFigureTexts(provider: provider, figure: figure)
            let isClaude = provider == .claude
            let showsQuotaTexts = isClaude || preference.metric == .remaining
            let figureIsLastKnown = showsQuotaTexts && texts.isLastKnown
            let figureIsCurrent = figure.reading?.freshness == .current
            return AIProvider(
                provider: provider,
                value: Self.providerValue(preference.metric, snapshot: providerSnapshot, texts: texts),
                caption: !isClaude && figureIsLastKnown
                    ? String(localized: "Last known")
                    : Self.providerCaption(preference.metric),
```

In `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift`, replace

```swift
                quotaIsLastKnown: popover.quotaIsLastKnown,
                quotaLastKnownRemaining: popover.lastKnownQuotaRemaining,
                quotaUnavailable: popover.quotaUnavailable,
                quotaFailureReasonText: popover.quotaFailureReasonText,
                quotaLastCheckedText: popover.quotaLastCheckedText,
                quotaSourceText: popover.quotaSourceText,
                quotaObservationLabel: popover.quotaObservationLabel,
                compactQuotaValue: popover.headlineQuotaRemaining
                    ?? (popover.quotaIsLastKnown ? popover.lastKnownQuotaRemaining : nil)
                    ?? "—",
                compactQuotaLabel: popover.quotaIsLastKnown
                    ? String(localized: "Last known")
                    : String(localized: "Quota remaining"),
                showsCompactClaudeQuota: provider == .claude && preference.metric == .remaining
            )
```

with

```swift
                quotaIsLastKnown: figureIsLastKnown,
                // Claude's row names the percent again in its own line; another
                // provider's row already shows it as the row's value.
                quotaLastKnownRemaining: isClaude && figureIsLastKnown ? texts.percent : nil,
                quotaAwaitingText: showsQuotaTexts ? texts.awaitingText : nil,
                quotaUnavailable: popover.quotaUnavailable,
                quotaFailureReasonText: popover.quotaFailureReasonText,
                quotaLastCheckedText: isClaude || (showsQuotaTexts && !figureIsCurrent) ? texts.lastCheckedText : nil,
                quotaSourceText: texts.sourceText,
                quotaObservationLabel: isClaude ? texts.observationLabel : popover.quotaObservationLabel,
                compactQuotaValue: showsQuotaTexts
                    ? texts.percent ?? "—"
                    : popover.headlineQuotaRemaining ?? "—",
                compactQuotaLabel: figureIsLastKnown
                    ? String(localized: "Last known")
                    : String(localized: "Quota remaining"),
                showsCompactClaudeQuota: provider == .claude && preference.metric == .remaining
            )
```

In `Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift`, replace

```swift
    private static func providerValue(
        _ metric: AIProviderDisplayMetric, snapshot: ProviderSnapshot?, popover: ProviderPopoverPresentation
    ) -> String {
        guard let snapshot else { return "—" }
        switch metric {
        case .usage:
            return snapshot.usage.map { Self.dashboardTokens($0.today.totalTokens) } ?? "—"
        case .remaining:
            if snapshot.provider == .claude { return popover.headlineQuotaRemaining ?? "—" }
            return HeadlineQuotaSelector.mostConstrained([snapshot]).map {
                MetricFormatter.quotaRemaining($0.remainingPercent)
            } ?? "—"
        case .cost:
```

with

```swift
    private static func providerValue(
        _ metric: AIProviderDisplayMetric, snapshot: ProviderSnapshot?, texts: QuotaFigureTexts
    ) -> String {
        guard let snapshot else { return "—" }
        switch metric {
        case .usage:
            return snapshot.usage.map { Self.dashboardTokens($0.today.totalTokens) } ?? "—"
        case .remaining:
            // Claude's own row shows `compactQuotaValue`; this field keeps its rule
            // of naming the percent only while it is current.
            if snapshot.provider == .claude, texts.isLastKnown { return "—" }
            return texts.percent ?? "—"
        case .cost:
```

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
```

with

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
```

In `Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift`, replace

```swift
            .font(.caption2)
            if let source = provider.quotaSourceText {
                Text(source)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if provider.quotaIsLastKnown {
                Text(provider.quotaLastKnownRemaining.map { "Last known · \($0) remaining" } ?? "Last known")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
```

with

```swift
            .font(.caption2)
            if let awaiting = provider.quotaAwaitingText {
                Text(awaiting)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if let source = provider.quotaSourceText {
                Text(source)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if let remaining = provider.quotaLastKnownRemaining {
                Text("Last known · \(remaining) remaining")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
```

The compact Claude row's own "Last known · <percent> remaining" line, inside its details, is not touched: Claude always has the percent when it is last known.

- [ ] **Step 4: Run the tests and see them pass**

Run the two commands of Step 2 again.

Expected: `exit 0` and `✔ Test run with 100 tests in 8 suites passed` (14 in the new suite; the rest are the existing dashboard, Claude freshness, status-line and Check now tests, which must stay green).

- [ ] **Step 5: Commit**

```bash
git add Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift \
  Sources/Needlbar/Modules/Overview/SystemDashboardPopoverView.swift \
  Sources/Needlbar/Modules/Provider/QuotaFigureTexts.swift Tests/NeedlbarTests/AccessibilityHostedView.swift \
  Tests/NeedlbarTests/ClaudeQuotaFreshnessPresentationTests.swift \
  Tests/NeedlbarTests/DashboardQuotaFigureTests.swift \
  Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift
git commit -m "feat(dashboard): label last-known quota in the Claude and Codex rows" \
  -m "QuotaFigureTexts turns a provider's quota figure into the words a row shows. The dashboard's Claude and Codex rows read it: the Codex row says Last known in place of Quota remaining, with Last checked and the time; both rows say Awaiting fresh reading once a reading's limit has reset since it was taken, with the window's fixed name in front when another window still shows; and the Claude row shows the lowest valid window instead of preferring a current one. A provider-supplied window title is never shown. The fields ProviderPopoverPresentation supplied for status, reasons and Fable are unchanged." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```


---

### Task 5: Settings follows the same figure

**Files:**
- Modify: `Sources/Needlbar/Settings/SettingsView.swift:8-23, 280-293, 302-303`
- Test (new): `Tests/NeedlbarTests/SettingsQuotaFigureTests.swift`
- Test (modify): `Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift:70-71`
- Test (modify): `Tests/NeedlbarTests/ClaudeQuotaFreshnessPresentationTests.swift` (the text Task 4 added there)

**Interfaces:**
- Consumes: `ProviderQuotaFigureSelector.select(snapshot:now:)` (Task 1); `QuotaFigureTexts` and `AccessibilityHostedView.staticTexts` (Task 4); `MenuBarDashboardRenderer.render(…now:calendar:locale:)` (Task 2) in the three-surface test; `SettingsClaudeQuotaPresentation` (`Sources/Needlbar/Settings/SettingsView.swift:6-37`) and `claudeUsageRowContent` (`Sources/Needlbar/Settings/SettingsView.swift:271`).
- Produces: `SettingsClaudeQuotaPresentation.figure: QuotaFigureTexts` (`@Published private(set)`), set beside `value` in `init`, `update(snapshot:now:)` and `reproject(at:)`.

`value` stays a `ProviderPopoverPresentation` and still supplies "Quota unavailable", the failure reason and the Fable lines. The quota, source, last-known and last-checked lines read `figure`, and a new awaiting line follows the last-known line. Settings dims nothing: every line is already caption text in the secondary colour.


- [ ] **Step 1: Write the failing tests**

Create `Tests/NeedlbarTests/SettingsQuotaFigureTests.swift`:

```swift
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
```

In `Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift`, replace

```swift
        let settings = SettingsClaudeQuotaPresentation(snapshot: combined(snapshot, at: now), now: now)
        #expect(settings.value == popover)
```

with

```swift
        let settings = SettingsClaudeQuotaPresentation(snapshot: combined(snapshot, at: now), now: now)
        #expect(settings.value == popover)
        #expect(settings.figure.percent == "64%")
        #expect(settings.figure.isLastKnown)
        #expect(settings.figure.sourceText == "Claude usage")
        #expect(settings.figure.lastCheckedText == popover.quotaLastCheckedText)
        #expect(settings.figure.awaitingText == nil)
```

In `Tests/NeedlbarTests/ClaudeQuotaFreshnessPresentationTests.swift`, replace

```swift
                #expect(dashboardClaude?.quotaAwaitingText == (superseded ? "Awaiting fresh reading" : nil), "\(name)")
```

with

```swift
                #expect(dashboardClaude?.quotaAwaitingText == (superseded ? "Awaiting fresh reading" : nil), "\(name)")
                #expect(settings.figure.awaitingText == (superseded ? "Awaiting fresh reading" : nil), "\(name)")
                #expect(settings.figure.percent
                    == (superseded ? nil : popover.headlineQuotaRemaining ?? popover.lastKnownQuotaRemaining), "\(name)")
```

`aLowerLastKnownWindowBesideACurrentOneShowsOnAllThreeSurfaces` is the spec's mixed case: it asserts the menu bar, the dashboard row and Settings on one snapshot at one time, and records that `ProviderPopoverPresentation`, which only the unused popover still shows, keeps the current-first answer.

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"SettingsQuotaFigureTests|RestoredQuotaReadingPresentationTests|ClaudeQuotaFreshnessPresentationTests|ClaudeCheckNowActionTests|ClaudeAutomaticChecksSettingsTests|SettingsCardSpacingLayoutTests|ClaudeUsageConnectionRowLayoutTests"' > "${TMPDIR:-/tmp}/needlbar-label-t5.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-label-t5.log" | head -n 8
```

Expected: `exit 2` and compile errors such as `error: value of type 'SettingsClaudeQuotaPresentation' has no member 'figure'`.

- [ ] **Step 3: Write the implementation**

In `Sources/Needlbar/Settings/SettingsView.swift`, replace

```swift
    @Published private(set) var value: ProviderPopoverPresentation
    private var latestSnapshot: CombinedUsageSnapshot?

    init(snapshot: CombinedUsageSnapshot? = nil, now: Date = .now) {
        latestSnapshot = snapshot
        value = Self.presentation(for: snapshot, now: now)
    }

    func update(snapshot: CombinedUsageSnapshot, now: Date = .now) {
        latestSnapshot = snapshot
        value = Self.presentation(for: snapshot, now: now)
    }

    func reproject(at now: Date) {
        value = Self.presentation(for: latestSnapshot, now: now)
    }
```

with

```swift
    @Published private(set) var value: ProviderPopoverPresentation
    /// The quota figure Settings shares with the menu bar and the dashboard row. It
    /// supplies the quota, source, last-known, awaiting and last-checked lines;
    /// `value` still supplies "Quota unavailable", the failure reason and Fable.
    @Published private(set) var figure: QuotaFigureTexts
    private var latestSnapshot: CombinedUsageSnapshot?

    init(snapshot: CombinedUsageSnapshot? = nil, now: Date = .now) {
        latestSnapshot = snapshot
        value = Self.presentation(for: snapshot, now: now)
        figure = Self.figure(for: snapshot, now: now)
    }

    func update(snapshot: CombinedUsageSnapshot, now: Date = .now) {
        latestSnapshot = snapshot
        value = Self.presentation(for: snapshot, now: now)
        figure = Self.figure(for: snapshot, now: now)
    }

    func reproject(at now: Date) {
        value = Self.presentation(for: latestSnapshot, now: now)
        figure = Self.figure(for: latestSnapshot, now: now)
    }

    private static func figure(for snapshot: CombinedUsageSnapshot?, now: Date) -> QuotaFigureTexts {
        let claude = snapshot?.providers.first { $0.provider == .claude }
        let figure = claude.map { ProviderQuotaFigureSelector.select(snapshot: $0, now: now) }
            ?? ProviderQuotaFigure(reading: nil, supersededByReset: [])
        return QuotaFigureTexts(provider: .claude, figure: figure)
    }
```

In `Sources/Needlbar/Settings/SettingsView.swift`, replace

```swift
                if let remaining = claudeQuotaPresentation.value.headlineQuotaRemaining {
                    Text("Quota \(remaining)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let source = claudeQuotaPresentation.value.quotaSourceText {
                    Text(source).font(.caption).foregroundStyle(.secondary)
                }
                if claudeQuotaPresentation.value.quotaIsLastKnown {
                    Text(claudeQuotaPresentation.value.lastKnownQuotaRemaining.map { "Last known quota \($0)" }
                        ?? "Last known")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
```

with

```swift
                if let remaining = claudeQuotaPresentation.figure.percent, !claudeQuotaPresentation.figure.isLastKnown {
                    Text("Quota \(remaining)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let source = claudeQuotaPresentation.figure.sourceText {
                    Text(source).font(.caption).foregroundStyle(.secondary)
                }
                if let remaining = claudeQuotaPresentation.figure.percent, claudeQuotaPresentation.figure.isLastKnown {
                    Text("Last known quota \(remaining)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let awaiting = claudeQuotaPresentation.figure.awaitingText {
                    Text(awaiting)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
```

In `Sources/Needlbar/Settings/SettingsView.swift`, replace

```swift
                if let lastChecked = claudeQuotaPresentation.value.quotaLastCheckedText {
                    Text("\(claudeQuotaPresentation.value.quotaObservationLabel) \(lastChecked)")
```

with

```swift
                if let lastChecked = claudeQuotaPresentation.figure.lastCheckedText {
                    Text("\(claudeQuotaPresentation.figure.observationLabel) \(lastChecked)")
```

- [ ] **Step 4: Run the tests and see them pass**

Run the two commands of Step 2 again.

Expected: `exit 0` and `✔ Test run with 47 tests in 7 suites passed` (7 in the new suite; the rest are the existing Settings, Check now and Claude freshness suites, which must stay green).

- [ ] **Step 5: Commit**

```bash
git add Sources/Needlbar/Settings/SettingsView.swift \
  Tests/NeedlbarTests/ClaudeQuotaFreshnessPresentationTests.swift \
  Tests/NeedlbarTests/RestoredQuotaReadingPresentationTests.swift \
  Tests/NeedlbarTests/SettingsQuotaFigureTests.swift
git commit -m "feat(settings): the Claude row follows the shared quota figure" \
  -m "SettingsClaudeQuotaPresentation publishes the quota figure beside its popover presentation, from the same snapshot and time. The Claude row's quota, source, last-known and last-checked lines read it, and an Awaiting fresh reading line follows the last-known line. A lower last-known window now shows even beside a current one, and a percent whose limit has reset is no longer listed as Last known quota. Quota unavailable, the failure reason and Fable are unchanged. One test asserts the menu bar, the dashboard row and Settings on a single snapshot." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```


---

### Task 6: Documentation and records

**Files:**
- Modify: `README.md:263`
- Modify: `docs/providers/claude.md:67-68, 139-140`
- Modify: `docs/providers/codex.md:46-47`
- Modify: `docs/HANDOFF.md:261-263, 308, 316-317, 322-325`
- Modify: `docs/STATUS.md:1-2`
- Modify: `docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md:44-45`
- Modify: `docs/superpowers/specs/2026-11-30-persist-last-quota-reading-design.md:33-34, 92`

**Interfaces:**
- Consumes: the behaviour as built in Tasks 1 to 5.
- Produces: documents only.

`docs/privacy.md` does not change: nothing new is stored or sent. The versioned sections of `README.md` and `docs/HANDOFF.md` are history and stay as they are.


- [ ] **Step 1: Update `README.md`**

The paragraph is one long line; replace only the quoted part, which runs to the end of the line.

In `README.md`, replace

```markdown
Claude shows it as **Last known**, Codex with the **Stale** label, and the widget with "Last checked" and then "Awaiting fresh reading" once the shown limit has reset. There is no maximum age. The menu bar shows the restored percent without a label, as it does for any last-known value. With automatic Claude checks off, the Claude value stays as last known until **Check now**. The released build still starts with no quota value. See [docs/privacy.md](docs/privacy.md) for what the file holds.
```

with

```markdown
Claude and Codex show it as **Last known**, and the widget with "Last checked" and then "Awaiting fresh reading" once the shown limit has reset. There is no maximum age. With automatic Claude checks off, the Claude value stays as last known until **Check now**. The released build still starts with no quota value. See [docs/privacy.md](docs/privacy.md) for what the file holds.

Prepared and not yet released: the menu bar, the Overview panel and the Claude row in Settings show one quota figure for each provider, the lowest limit that is still valid. While that figure is last known, the menu bar draws it dimmed, and its tooltip and VoiceOver label say so with the checked time, for example "Claude 64%, last known, checked 14:05". The panel row and Settings say **Last known** with the time, and the Codex row now does the same. A percent whose limit has reset since it was read is no longer shown: the figure moves to the next limit that is still valid, or to "—" when there is none, and the panel row and Settings say **Awaiting fresh reading**. A lower last-known limit is shown even beside a current higher one, because what remains can only fall until the reset. The widget is unchanged.
```

- [ ] **Step 2: Update the provider documents**

The second `claude.md` replacement and the `codex.md` one are parts of longer paragraphs; replace only the quoted text.

In `docs/providers/claude.md`, replace

```markdown
- **Freshness:** a reading is current for 20 minutes, then **Last known**. A failed run shows **Last
  known** at once. Status-line readings keep their own 15-minute recency and 24-hour maximum age.
```

with

```markdown
- **Freshness:** a reading is current for 20 minutes, then **Last known**. A failed run shows **Last
  known** at once. Status-line readings keep their own 15-minute recency and 24-hour maximum age.
- **The figure shown (prepared 2026-11-30, not released):** the menu bar, the dashboard row and
  Settings show one figure, the lower of Session and Weekly among the readings that are still
  valid, even when that one is last known and the other is current. A last-known figure is dimmed
  in the menu bar, whose tooltip and VoiceOver label read like "Claude 64%, last known, checked
  14:05" ("received" for a status-line reading); the row and Settings say **Last known** with the
  time. A reading whose limit has reset since it was taken is no longer shown as a percent: the
  figure moves to the other window or to "—", and the row and Settings say **Awaiting fresh
  reading**, with the window's name in front when the other window still shows. A reading taken at
  or after its reset time is kept. Fable keeps its own line and is never the figure.
```

In `docs/providers/claude.md`, replace

```markdown
Claude still has no sign-in button, and the menu bar is
unchanged.
```

with

```markdown
Claude still has no sign-in button, and the menu bar is
unchanged (since the change prepared on 2026-11-30 a last-known figure is dimmed there; see
"The figure shown" above).
```

In `docs/providers/codex.md`, replace

```markdown
reading from its private last-readings file, with the **Stale** label, until the quota check at
startup replaces it, normally within seconds.
```

with

```markdown
reading from its private last-readings file, with the **Stale** label, until the quota check at
startup replaces it, normally within seconds. In the change prepared on 2026-11-30 and not released,
the dashboard row also says **Last known** and **Last checked** with the reading's time whenever it
shows a kept value, after a restart or a failed check, and the menu bar draws that figure dimmed
with "last known, checked" and the time in its tooltip and VoiceOver label. A window whose limit
has reset since the reading is no longer shown as a percent: the figure is the other window or "—",
and the row says **Awaiting fresh reading**.
```

- [ ] **Step 3: Update `docs/HANDOFF.md`**

The first three replacements close the open item where it is written; the fourth adds the new section above "CI runners".

In `docs/HANDOFF.md`, replace

```markdown
an observed login renewal. Also open: when Codex is failing, each dashboard open retries Codex; the
menu bar and Overview show last-known values unlabelled; and only the three fixed install paths are
found.
```

with

```markdown
an observed login renewal. Also open: when Codex is failing, each dashboard open retries Codex; and
only the three fixed install paths are found. *Closed 2026-11-30 (prepared, not released):* "the
menu bar and Overview show last-known values unlabelled"; see "Last-known quota labelled" below.
```

In `docs/HANDOFF.md`, replace

```markdown
  minute old. Codex: the **Stale** label until its startup check. Widget: "Last checked", then
```

with

```markdown
  minute old. Codex: the **Stale** label until its startup check (*superseded 2026-11-30, prepared,
  not released:* **Last known** with its checked time beside it; see the next section). Widget: "Last checked", then
```

In `docs/HANDOFF.md`, replace

```markdown
  last-known values unlabelled", which now also covers a restored value: with automatic checks off
  the menu bar can show an old Claude percent until **Check now**.
```

with

```markdown
  last-known values unlabelled", which now also covers a restored value: with automatic checks off
  the menu bar can show an old Claude percent until **Check now**. *Done 2026-11-30 (prepared, not
  released):* see the next section.
```

In `docs/HANDOFF.md`, replace

```markdown
- **Smoke runs.** A `make smoke` run restores from and rewrites the real last-readings file, as it
  already does the alert ledger.

## CI runners
```

with

```markdown
- **Smoke runs.** A `make smoke` run restores from and rewrites the real last-readings file, as it
  already does the alert ledger.

## Last-known quota labelled in the menu bar, dashboard and Settings (2026-11-30, prepared, not released)

Design: `docs/superpowers/specs/2026-11-30-label-last-known-quota-design.md`. Plan:
`docs/superpowers/plans/2026-11-30-label-last-known-quota.md`. Before this change the menu bar
showed a fresh, an aged, a restored and a since-reset percent as the same figure.

- **One figure.** `ProviderQuotaFigureSelector` (`Sources/NeedlbarCore/Presentation`) gives each
  provider the lowest window that is still valid and says whether it is current or last known. A
  reading whose limit reset after it was taken is left out; one taken at or after its reset time is
  kept. A lower last-known window outranks a current higher one (user decision, 2026-11-30).
  `QuotaFigureTexts` (app target) turns the figure into the words the dashboard row and Settings
  share.
- **Menu bar.** A last-known figure is drawn at 55% strength inside the template image, with no
  change of width. The tooltip, which is also the VoiceOver label, reads like "Claude 64%, last
  known, checked 14:05", or "Claude —, awaiting fresh reading" after every shown limit has reset.
  The rare plain-text title marks the figure with a trailing "?".
- **Dashboard.** The Codex row says **Last known** in place of "Quota remaining", with **Last
  checked** and the time. Both rows gain an **Awaiting fresh reading** line under the caption, with
  the window's name in front when another window still shows. The Claude row now shows the lowest
  valid window instead of preferring a current one.
- **Settings.** The Claude row's quota, source, last-known and last-checked lines come from the
  same figure, with the same awaiting line. "Quota unavailable", the failure reason and Fable still
  come from `ProviderPopoverPresentation`, so a last-known figure shown beside a current window
  carries no reason line.
- **Unchanged.** The widget (its time formatter became public and nothing else), the snapshot
  export, alerts, the Claude schedule and the saved file. `HeadlineQuotaSelector`,
  `MenuBarTitleRenderer`, `OverviewPopoverView` and `ProviderPopoverView` keep the old rule; nothing
  in the app shows the last three, and deleting them is a backlog line in the roadmap.
- **Not yet seen on an installed build:** whether the dimmed figure is readable at its 11-point
  size in a light and a dark menu bar, on an inactive display and with Increase Contrast on; the
  tooltip and what VoiceOver says, including for "—"; the Codex row before its startup check lands;
  a reset passing while the panel is open; Settings beside the panel row. If 55% is too faint or
  too close to full strength, the value changes only with the user's agreement.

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

## 2026-11-30 Last-known quota labelled in the menu bar, dashboard and Settings (prepared, not released)

- **Problem.** The menu bar showed a current percent, one past its 20 minutes, one restored after a
  relaunch and one whose limit had since reset as the same figure, in the tooltip and to VoiceOver
  as well. The Codex row said neither **Last known** nor when the value was checked. No surface told
  a reading from before a reset apart from one that was only old.
- **Decisions (user, 2026-11-30).** After the shown limit resets, show the next limit that is still
  valid, or "—". Draw a last-known figure dimmed in the menu bar and put the words in the tooltip
  and the VoiceOver label. Give the Codex row **Last known** and **Last checked**, and both rows
  **Awaiting fresh reading** after a reset. Show the lowest valid limit even when it is last known
  and a higher one is current. Settings follows the same figure.
- **Change.** One selection in NeedlbarCore, `ProviderQuotaFigureSelector`, now feeds the live menu
  bar renderer, the dashboard's Claude and Codex rows and the Claude row in Settings. The menu bar
  image draws a last-known figure at 55% strength and stays a template image; the plain-text title
  marks it with "?". Design:
  `docs/superpowers/specs/2026-11-30-label-last-known-quota-design.md`; plan:
  `docs/superpowers/plans/2026-11-30-label-last-known-quota.md`.
- **Found while planning.** A reading is dropped only when its limit reset after it was taken. A
  plain "the reset has passed" test would have blanked the acceptance fixtures, which set the reset
  to the event time, and any idle window whose provider reports a reset already in the past.
- **Unchanged.** The widget, the snapshot export, alerts, the Claude schedule and the saved
  last-readings file. The types nothing in the app shows keep the old rule; deleting them is a
  backlog line.
- **Not checked.** On an installed build: whether the dimmed figure is readable in a light and a
  dark menu bar, the tooltip and VoiceOver wording, the Codex row and Settings. Nothing was
  installed, tagged or released.
```

- [ ] **Step 5: Update the roadmap backlog and the earlier spec**

The roadmap gains the backlog line for the unused types. The earlier spec keeps its text and gains two dated notes.

In `docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md`, replace

```markdown
- Next change (user decision, 2026-11-30): label last-known values in the menu bar and Overview,
  which show them unlabelled, including a value restored after a relaunch.
```

with

```markdown
- Next change (user decision, 2026-11-30): label last-known values in the menu bar and Overview,
  which show them unlabelled, including a value restored after a relaunch. *Done 2026-11-30
  (prepared, not released):* the menu bar, the dashboard rows and Settings share one figure
  (`docs/superpowers/specs/2026-11-30-label-last-known-quota-design.md`).
- Delete the unused `MenuBarTitleRenderer` and `OverviewPopoverView` with their tests, and
  `HeadlineQuotaSelector` if nothing else then needs it.
```

In `docs/superpowers/specs/2026-11-30-persist-last-quota-reading-design.md`, replace

```markdown
  in-session value. The open item "the menu bar and Overview show last-known values unlabelled"
  (`docs/HANDOFF.md`) is the next change and will cover both cases.
```

with

```markdown
  in-session value. The open item "the menu bar and Overview show last-known values unlabelled"
  (`docs/HANDOFF.md`) is the next change and will cover both cases. *Superseded 2026-11-30 by
  `2026-11-30-label-last-known-quota-design.md`.*
```

In `docs/superpowers/specs/2026-11-30-persist-last-quota-reading-design.md`, replace

```markdown
| Menu bar | Restored percent shown unlabelled (§2) | None |
```

with

```markdown
| Menu bar | Restored percent shown unlabelled (§2). *Superseded 2026-11-30 by `2026-11-30-label-last-known-quota-design.md`, which also gives the Codex row above "Last known" and its checked time.* | None |
```

- [ ] **Step 6: Check the documentation contracts**

Run:

```bash
git diff -U0 -- README.md | /usr/bin/grep '^+' | /usr/bin/grep -c -e '0\.3\.1[0-9]'
git diff -- docs/STATUS.md | /usr/bin/grep '^+' | /usr/bin/grep -c -e 'releases/tag/' -e 'report 0\.3\.'
bash scripts/tests/notarize-app-tests.sh 2>&1 | tail -n 1
```

Expected: `0`, `0`, then `notarize-app shell contracts passed`. That script uses fake tools throughout; it signs, notarizes and launches nothing.

- [ ] **Step 7: Commit**

```bash
git add README.md docs/HANDOFF.md docs/STATUS.md docs/providers/claude.md docs/providers/codex.md \
  docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md \
  docs/superpowers/specs/2026-11-30-persist-last-quota-reading-design.md
git commit -m "docs: record last-known quota labelled in the menu bar, dashboard and Settings" \
  -m "README, the provider documents, HANDOFF and a STATUS entry describe the shared quota figure as prepared, not released. The open item about unlabelled last-known values is closed where it was written. The roadmap marks the change done and gains a backlog line for deleting the unused title renderer and overview popover. The earlier spec carries two dated notes where this change supersedes it." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: Verification

**Files:** none changed.

**Interfaces:** consumes the branch after Task 6; produces logs and a list for the user.

- [ ] **Step 1: Run the full project gate**

Run:

```bash
bash -c 'command -v rg' || { echo "no rg on PATH: the search guard cannot run; stop and ask"; exit 1; }
make test > "${TMPDIR:-/tmp}/needlbar-label-make-test.log" 2>&1; echo "make exit $?"
tail -n 1 "${TMPDIR:-/tmp}/needlbar-label-make-test.log"
/usr/bin/grep -c '✘' "${TMPDIR:-/tmp}/needlbar-label-make-test.log"
```

Expected: a path to `rg`; `make exit 0`; the last line `notarize-app shell contracts passed`; a count of `0`. The run takes well over ten minutes; give it a timeout of at least thirty. It includes the Rust tests, the whole Swift suite, the widget search guard, `package-test` and `notarize-test`, which are script tests with fake tools. It does not run `make package` or `make smoke`, and this plan runs neither. If `cancelledWaiterDoesNotCancelSharedAnalyticsTask` is the only failure, run `make swift-test SWIFT_TEST_FILTER=cancelledWaiterDoesNotCancelSharedAnalyticsTask` once: it is a timing test outside this change (Decisions 9). If it passes alone, run `make test` again and report both runs.

- [ ] **Step 2: Run the acceptance build's tests**

Run:

```bash
make acceptance-test > "${TMPDIR:-/tmp}/needlbar-label-acceptance.log" 2>&1; echo "acceptance exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-label-acceptance.log"
```

Expected: `acceptance exit 0` and `✔ Test run with 10 tests in 1 suite passed`. No acceptance code changed; this run shows the new code compiles and the fixtures still load in the build where `.acceptance` exists. The acceptance fixtures set each reset to the event time, which is the shape `aReadingTakenAtOrAfterTheResetIsKept` (Task 1) pins.

- [ ] **Step 3: Check that nothing outside the plan changed**

Run:

```bash
git status --short
git diff --stat f770075 -- WidgetExtension crates Sources/CNeedlbar Sources/Needlbar/Acceptance | tail -n 1
git diff f770075 -- Sources/NeedlbarWidgetSupport | /usr/bin/grep -E '^[+-][^+-]'
git diff --stat f770075 -- Sources/NeedlbarCore/Presentation/HeadlineQuotaSelector.swift \
  Sources/NeedlbarCore/Presentation/ClaudeQuotaPresentationSelector.swift \
  Sources/Needlbar/MenuBar/MenuBarTitleRenderer.swift Sources/Needlbar/Modules/Overview/OverviewPopoverView.swift \
  Sources/Needlbar/Modules/Provider/ProviderPopoverView.swift | tail -n 1
/usr/bin/grep -rn 'HeadlineQuotaSelector' Sources/Needlbar/MenuBar/MenuBarDashboardRenderer.swift \
  Sources/Needlbar/Modules/Overview/SystemDashboardModel.swift
ls dist 2>/dev/null; echo "dist exit $?"
```

Expected: `git status` shows no modified tracked file, only untracked paths that were there before Task 1, if any; the first `git diff --stat` prints nothing (no widget-extension, Rust, bridge-header or acceptance change); the widget-support diff prints exactly two lines, the removed `static func lastCheckedTime` line and the added `public static func lastCheckedTime` line; the second `git diff --stat` prints nothing (the selectors and unused types the spec leaves alone are untouched); the `grep` prints nothing (the live menu bar and the dashboard no longer call the old selector); `dist exit 1` or `dist exit 2` (no `dist/` folder, because nothing was packaged). If `dist/` exists, it predates this plan: tell the user and do not open it.

- [ ] **Step 4: Report, and hand the user the manual checks**

Report the exact diff (`git log --oneline f770075..HEAD` and `git diff --stat f770075`) and the outputs of Steps 1 to 3. Nothing was installed. Installing a build to try this needs the user's separate request; after installing, the old widget process must be stopped by its process ID before judging the widget (STATUS, 2026-11-13), and after any packaging the repository copy must be unregistered and `dist/` deleted (AGENTS.md).

Manual checks for the user, on an installed build of this branch:

1. **The dimmed figure can be read.** With automatic Claude checks off, choose **Check now** and wait a little over twenty minutes, or quit and relaunch: the Claude figure in the menu bar is lighter than the CPU and RAM figures beside it and still readable at its 11-point size. Check it over a light and a dark menu bar (change the wallpaper or the appearance), on an external display, and on a display that is not the active one, where macOS dims the whole bar. If it is too faint or too hard to tell from full strength, say so: the 55% value changes only with the user's agreement.
2. **The preview agrees.** Settings shows the same dimmed figure in the menu bar preview.
3. **Tooltip.** Hovering the menu bar item shows, for example, "AI Claude 64%, last known, checked 14:05", with a date in front of the time when the reading is from another day.
4. **VoiceOver.** With VoiceOver on, the menu bar item reads the same words. After every shown limit has reset it reads "Claude", with or without the dash, then "awaiting fresh reading".
5. **After a reset.** Leave a reading until its session reset has passed: the figure moves to the weekly percent, dimmed, within a second or two of the reset. After the weekly reset as well it is "—". **Check now** brings a current figure back at full strength.
6. **Dashboard, Claude row.** While last known it says "Last known" under the percent and "Last checked" with the time in Quota details. After the session reset, a line "Session · Awaiting fresh reading" sits under the caption. After every reset the row shows "—", "Awaiting fresh reading" and the last checked time.
7. **Dashboard, Codex row.** Relaunch with Wi-Fi off so the startup check cannot land: the row shows the percent, "Last known · Stale" (or "· Error" after the check fails) and "Last checked" with the time, and no second "Last known" line. Turn Wi-Fi on: it returns to "Quota remaining" with no time.
8. **Settings.** The Claude row in Settings says the same as the dashboard row in each of those states: "Last known quota" with the percent, then "Session · Awaiting fresh reading", and after every reset "Awaiting fresh reading" with no percent.
9. **The widget is unchanged.** It still says "Last checked" and, after the reset, shows its dimmed figure with "Awaiting fresh reading".

---

## Self-Review

**Spec coverage.**

| Spec | Where |
|---|---|
| §2 after a reset: next valid window, or "—" | Task 1 (`aResetAfterTheReadingSupersedesItAndTheNextWindowShows`, `whenEveryWindowIsSupersededThereIsNoReading`); Task 2 (`afterTheSessionResetTheWeeklyFigureShows`, `afterEveryResetTheFigureIsADashAndTheTooltipSaysAwaiting`) |
| §2 last known: dimmed, words in tooltip and VoiceOver | Tasks 2 and 3 |
| §2 Codex row: Last known and Last checked; both rows: Awaiting fresh reading | Task 4 |
| §2 lowest valid window, not current first | Task 1 (`aLowerLastKnownWindowOutranksACurrentOne`, `onAnEqualPercentTheCurrentWindowWinsThenSessionBeforeWeekly`); Task 5 (`aLowerLastKnownWindowBesideACurrentOneShowsOnAllThreeSurfaces`) |
| §2 Settings agrees | Task 5 |
| §2 unused types not deleted | No task edits them; Task 6 adds the backlog line; Task 7 Step 3 checks |
| §3 types, signatures, `now` without a default | Task 1 |
| §3 rule 1 candidates | Task 1 (`fableIsNeverACandidate`, `otherClaudeWindowsCountOnlyWithoutSessionAndWeekly`, the Codex and Cursor tests) |
| §3 rule 2, including a reset at or before the reading, an unknown time and a non-finite reset | Task 1 (`aReadingTakenAtOrAfterTheResetIsKept`, `anUnknownReadingTimeWithAPassedResetIsSuperseded`, `aResetThatIsNotFiniteCountsAsNoReset`, `aFreshCodexReadingWhoseResetWasAlreadyPastWhenReadStaysCurrent`) |
| §3 rules 3 and 4 | Task 1 |
| §3 `checkedTimeText`, `lastCheckedTime` public | Task 1 (`theCheckedTimeIsTheTimeOnTheSameDayAndTheDateWithItOtherwise`) |
| §4 who uses it; what does not change | Tasks 2, 4, 5; Task 7 Step 3 |
| §5 every row of the table, both spellings | Task 2 (`MenuBarLastKnownQuotaTests`) |
| §5 dimming, template image, width unchanged | Task 3 |
| §5 plain-text fallback | Task 2 (text candidates); Task 3 (`thePlainTitleShowsTheMarkedFigureWhenTheImageCannotBeUsed`) |
| §5 tooltip is the VoiceOver label; the "—" wording | Task 2; Task 3 (`aChangeToLastKnownWithTheSameTextInstallsANewImage`); the existing label-equals-tooltip tests, unchanged |
| §5 Settings preview | No code: it draws from the same segments; manual check 2 |
| §6 every cell of the table | Task 4 (`DashboardQuotaFigureTests`) |
| §6 `quotaAwaitingText`, fixed names only, placement | Task 4 (`aSupersededCodexWindowIsAwaitedByItsFixedName`, the hosted test) |
| §6 Codex does not repeat its figure | Task 4 (the hosted test) |
| §6 Claude equals today unless superseded or mixed | Task 4 (`withNothingSupersededTheClaudeRowSaysWhatThePopoverPresentationSays`) |
| §7 `QuotaFigureTexts`, the model, the rows, what "Last known quota" becomes | Tasks 4 and 5 |
| §8 status-line readings | Task 1 (the three status-line tests); Task 2 (`aLastKnownStatusLineFigureSaysReceived`) |
| §9 transitions | No new code: the renderer is called every second with the current time and now has the time as a parameter; the presenter test in Task 3 shows a changed flag redraws |
| §10 trade-offs | Recorded in Task 6; manual checks 1, 5 and 7 |
| §11 changed tests | Task 1 (`RestoredQuotaReadingConsumerTests`), Task 2 (the #68 pin moved to the live renderer, the stale test inverted, the fixture, the 23-hour reading), Task 4 (the Codex test, the "direct reset" case), Task 5 (Settings in both) |
| §11 must stay green unchanged | Task 7 Step 1; `HeadlineQuotaSelectorTests`, `MenuBarTitleRendererTests`, the widget, export and alert suites are not edited |
| §11 new tests | Tasks 1 to 5 |
| §11 manual checks | Task 7 Step 4 |
| §12 documentation | Task 6 |

**Where this plan differs from the spec's wording.**

- §11 says `staleLastKnownGoodKeepsTheSameSegments` is "inverted". It would not have failed on its own: its fixture had no reading time, so its Claude figure was last known in both halves of the comparison. The plan gives the fixture a time and then inverts the test, so it tests what the spec means.
- §11 lists the renderer fixture as the only fixture change. `fableDoesNotChangeAdaptiveMenuTitleOrTooltip` also needs the reading time copied into the snapshot it builds by hand (Decisions 7).
- §11 points to the existing hosted Settings row. That helper could not read plain text, so Task 4 adds `staticTexts` (Decisions 5).
- §7 says the panel's fields "are built from" `QuotaFigureTexts`. For Codex or Cursor with another metric they keep their present source instead, which is what "the row is unchanged" in §6 requires (Decisions 2).

**Placeholders.** None: every step has its full code, text and command. `<time>` and `<percent>` appear only where the spec's copy has them.

**Names and types.** `ProviderQuotaFigure`, `ProviderQuotaFigure.Reading`, `ProviderQuotaFigure.Freshness`, `ProviderQuotaFigureSelector.select(snapshot:now:)` and `.checkedTimeText(_:now:calendar:locale:)`, `MenuBarDashboardValuePart.isDimmed`, `MenuBarDashboardRenderer.render(snapshot:configuration:availableWidth:now:calendar:locale:)`, `MenuBarGlyphs.dimmedValueAlpha` and `.line(_:role:isDimmed:)`, `MenuBarDashboardTwoLineLayout.Run.isDimmed`, `QuotaFigureTexts` and its six fields, `AIProvider.quotaAwaitingText`, `AccessibilityHostedView.staticTexts` and `SettingsClaudeQuotaPresentation.figure` are spelled the same in every task that defines or uses them.
