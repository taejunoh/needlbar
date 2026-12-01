# Check Claude quota when the dashboard opens — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** With automatic Claude checks turned on, showing the dashboard starts one `/usage` run, at most once every five minutes and never during the backoff after a failed automatic run; a request that is refused is dropped, so no run ever starts later without the dashboard being opened again. With automatic checks off or Claude hidden nothing changes. As approved in `docs/superpowers/specs/2026-11-30-claude-check-on-open-design.md`.

**Architecture:** `QuotaRefreshTrigger` gains one case, `dashboardOpened`. `ClaudeUsageProbeSchedule.request` answers it with start or nothing and returns before `pendingTrigger` is set, so neither the once-a-minute check nor the end of a run can start it later. `RefreshCoordinator` gains `dashboardOpened()`, whose whole body is the existing Claude request with that trigger. `MenuBarController` gains a callback, `onOverviewShown`, called at the end of `showPanel` once the panel is on screen, and `AppDelegate` wires it to the coordinator. `onModuleActivated`, `popoverOpened()`, the command, its limits, the parser, the freshness windows, the labels, the widget, the status-line source, Codex and Cursor do not change. The Settings caption and the first-run window text each gain "when you open the dashboard".

**Tech Stack:** Swift 6 (CI: Xcode 16.2 with Swift 6.0), Swift Testing (`@Test`, `#expect`), AppKit for the panel. No Rust, bridge, widget-extension or schema change.

## Global Constraints

Authoritative spec: `docs/superpowers/specs/2026-11-30-claude-check-on-open-design.md` (commit `6ab8d4c`). Its decisions are final, including §14: a widget tap counts as an open. Approval of this plan authorizes implementation on a branch only; merge, installation, tag and release each still need the user's separate request.

- **Swift 6.0 on CI.** The local toolchain is newer and more lenient. Use the code as written: every multi-statement `switch` uses explicit `return`, and no argument list ends with a comma.
- **Environment.** Run every command from the repository root after `export PATH="$HOME/.cargo/bin:$PATH" MACOSX_DEPLOYMENT_TARGET=14.0`.
- **Narrow tests.** Use `make swift-test SWIFT_TEST_FILTER=<name>`; bare `swift test` does not link, because the tests need the bridge built with its test feature. Each run rebuilds that bridge and cleans the Swift build, so it takes about five minutes: give it a timeout of at least ten and do not interrupt it. A filter with `|` is passed as `SWIFT_TEST_FILTER='"A|B"'`. Filters are regular expressions matched against type and function names, not `@Suite` display names. `MenuBarControllerTests` picks up the tests inside the suite type of that name (41 before this plan), not the top-level test functions of the same file.
- **Full gate.** `make test` at the end (Task 6). It needs `rg` on `PATH`; on the maintainer's Mac `$HOME/.cargo/bin` provides it. Never type a bare `rg` in an interactive shell: in the maintainer's zsh profile `rg` is a function that starts Claude Code. This plan's own searches use `/usr/bin/grep`.
- **Acceptance build.** `make acceptance-test` is for changes to acceptance code. No task touches `Sources/Needlbar/Acceptance/` or `Tests/NeedlbarTests/AcceptanceFixtureTests.swift`. Task 3 edits `Sources/Needlbar/App/AppDelegate.swift`, which also holds the acceptance launch branch, so Task 6 runs `make acceptance-test` once.
- **Layers (AGENTS.md).** The trigger, the schedule rule and the coordinator method live in `NeedlbarCore`; the panel callback, the wiring and the copy live in the app target; nothing here touches Rust, the bridge or the widget extension.
- **No credential reads.** Never read `~/.claude/.credentials.json`, `~/.claude.json`, `auth.json`, Keychain items or cookies. Never read or print anything under `~/Library/Application Support/Needlbar/`. Every test uses fake repositories and a manual clock.
- **Never run** `claude`, `codex`, `make package`, `make smoke`, or any built Needlbar app. Never install, push, merge, tag or release. The timing in the spec's appendix is run by the user, by hand; no task runs it.
- **README contract.** New `README.md` text contains no version string such as `0.3.15`; `scripts/tests/notarize-app-tests.sh` aborts with `historical fixture: … text remains` otherwise. Say "prepared and not yet released". Task 5's replacements are cut so that no changed line carries one.
- **STATUS contract.** New `docs/STATUS.md` text repeats no run ID, asset ID, commit hash, `releases/tag/` or `report 0.3.`; the decoys in `scripts/tests/notarize-app-tests.sh` rewrite the first occurrence.
- **Widget search guard.** `scripts/tests/widget-extension-search-guard-tests.sh` and `scripts/tests/widget-extension-tests.sh` reject `NeedlbarCore`, `CNeedlbar`, `Rust`, `Keychain` and `URLSession` in widget sources, comments included. This plan changes nothing under `Sources/NeedlbarWidgetSupport/` or `WidgetExtension/`.
- **Copy, exactly as the spec (§9).** Settings caption: `Runs /usage in your Claude Code when Needlbar starts, when you open the dashboard and after a limit resets. Off: only when you click Check now.` First-run body: `Needlbar can run /usage in the Claude Code you installed, under your own sign-in: when Needlbar starts, when you open the dashboard and after a limit resets. Needlbar does not read your Claude sign-in. If you leave this off, it runs only when you click Check now. You can change this in Settings.` The trigger's raw value is `dashboardOpened`. `ClaudeUsageOnboarding.currentVersion` stays `1`.
- **Commits.** Stage only the files each commit step lists. Never `git add -A` or `git add .`: untracked local notes such as `.superpowers/` stay out. Every commit message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Line numbers** are from `6ab8d4c`, the commit each task chain starts from. Every quoted "replace" text occurs exactly once in its file at the point its task reaches it, except the one line in Task 3 that is said to occur twice. Where a file is changed by more than one task, the later task's text is quoted as the earlier task left it.

---

## Decisions Settled From The Code

1. **The open is reported from the end of `showPanel`, not from `onModuleActivated`.** `activate` calls `onModuleActivated` before it checks whether the panel is shown (`MenuBarController.swift:357-363`), so that callback also fires on the click that closes the panel. `showPanel` returns early for a closing toggle (`:378-381`), a missing anchor (`:386-389`) and a failed `present` (`:446-449`); a call placed after the monitor is started is reached only when the panel is on screen, from the click route and from `openOverview()` alike.
2. **Both initializers gain the parameter.** Production builds the controller through the designated initializer (`AppDelegate.swift:279`); the tests build it through the convenience one (`MenuBarControllerTests.swift:1112-1160`), which forwards. The acceptance branch (`AppDelegate.swift:314-321`) passes no callbacks and keeps the empty default.
3. **A new enum case costs one line elsewhere.** `backgroundRequestIsDue` (`RefreshCoordinator.swift:430-440`) switches over every trigger, so the new case joins its last arm in Task 1 or the package does not compile. `dashboardOpened` is never passed to `requestQuotaRefresh`, so that arm is not reached for it.
4. **The drop is one early return.** `request` sets `pendingTrigger` in one place (`ClaudeUsageProbeSchedule.swift:50-52`). Returning before it for `dashboardOpened` is the whole rule: `dueTrigger` (`:60-67`) and the end of a run (`RefreshCoordinator.swift:584-588`) only ever start what is pending. Nothing clears an already pending trigger on a refused open, and an allowed open that starts clears it through the existing `recordStart` (`:69-72`).
5. **A failed open-triggered run needs no code to count.** `recordFailure` counts every trigger but `manual` (`ClaudeUsageProbeSchedule.swift:84-89`). `aFailedOpenRunCountsTowardBackoff` pins it.
6. **"Claude hidden" is the same flag as "off" at the coordinator.** The app computes one boolean, the setting and Claude being shown (`ClaudeAutomaticRunsRelay.swift:49`), and passes it to `setClaudeAutomaticRunsAllowed`. The spec's "the same with the flag false because Claude is hidden" is therefore tested as the flag being turned off during a session (`afterAutomaticRunsAreTurnedOffAnOpenStartsNothing`); the relay and its tests do not change.
7. **The wiring is pinned by a source test.** `AppDelegate` cannot be built in a unit test without starting the production services. `ClaudeUsageReportSourceContractTests` already pins one production wiring line by reading the file (`productionInjectsTheUsageReportRepository`, `:69-74`); Task 3 adds a second test there, which also checks that `.dashboardOpened()` is called from exactly one place.
8. **Two source strings are split, not their text.** The longer caption and body are written as two concatenated literals so no source line passes 120 columns. The tests compare the joined text.
9. **Whether the longer Settings caption wraps is a manual check.** The caption is a SwiftUI `Text` with a font and a foreground style and nothing else (`SettingsView.swift:363-365`): no line limit and no fixed size. The first-run body is a wrapping label with a fixed width (`ClaudeUsageOnboardingWindowController.swift:52-53`). No automated layout test is added; Task 6 hands the check to the user.
10. **Two documents were further behind than the spec says.** `docs/providers/claude.md` still describes the 15-minute run in its **When** bullet, in the last row of its state table, in the paragraph under the table and in the plan-usage paragraph (`:51-66, 106, 108-110, 116-119, 151-153`), and `docs/privacy.md:113-116` still lists "backoff retries and every 15 minutes". Task 5 corrects all of them. `README.md` and `docs/HANDOFF.md` were already corrected on 2026-11-30.
11. **The dated trigger list in HANDOFF stays.** The list the spec's §13 points at (`docs/HANDOFF.md:183-185`) sits in the 2026-11-12 paragraph and names `backoffRetry` and `periodic`, which no longer exist. It is history. The current list goes into the "No timed Claude runs" paragraph and into the new section.
12. **Verified while writing this plan.** Tasks 1 to 5 were applied in order to a scratch clone of `6ab8d4c`, built with the test bridge on Swift 6.4.2 (not CI's 6.0) and committed there with the staging lists below. Each Step 2 failed as quoted and each Step 4 passed with the counts given, run as `swift test --filter` against the test bridge rather than through `make swift-test`. The coordinator and schedule suites passed three times in a row. After Task 5 the whole Swift suite passed (app tests 516 in 40 suites, core tests 473 in 21 suites), the whole suite passed in the acceptance build, `AcceptanceFixtureTests` passed alone (10 tests), and `bash scripts/tests/notarize-app-tests.sh` passed with Task 5's documents. Two deliberate breaks were caught: with the early return removed, three schedule tests and three coordinator tests failed, among them `anOpenInsideTheFloorStartsNoRunThenOrLater`; with the open reported from `activate` instead of the end of `showPanel`, both new controller tests that close the panel failed. `make swift-test` was run once, with the two-suite filter of Task 3, to check the command form and its quoting, and printed the two lines Task 3 Step 4 expects. `make test` was started in the scratch clone and stopped at `vendor-tokscale-test.sh`, after the Rust tests had passed, because the scratch clone holds the vendored crate as a plain copy and not as a submodule; that says nothing about the branch, and Task 6 runs the gate in the real checkout.

---

## File Structure

| File | Role | Change |
|---|---|---|
| `Sources/NeedlbarCore/Refresh/QuotaRefreshActivity.swift` | `QuotaRefreshTrigger.dashboardOpened` | Modified (Task 1) |
| `Sources/NeedlbarCore/Refresh/ClaudeUsageProbeSchedule.swift` | A refused open returns before anything is queued | Modified (Task 1) |
| `Sources/NeedlbarCore/Refresh/RefreshCoordinator.swift` | The new case in the exhaustive switch (Task 1); `dashboardOpened()` (Task 2) | Modified (Tasks 1, 2) |
| `Sources/Needlbar/MenuBar/MenuBarController.swift` | `onOverviewShown`, called at the end of `showPanel` | Modified (Task 3) |
| `Sources/Needlbar/App/AppDelegate.swift` | Wires `onOverviewShown` to `dashboardOpened()` | Modified (Task 3) |
| `Sources/Needlbar/App/ClaudeAutomaticChecksCopy.swift` | The Settings caption | Modified (Task 4) |
| `Sources/Needlbar/App/ClaudeUsageOnboarding.swift` | The first-run window body | Modified (Task 4) |
| `Tests/NeedlbarCoreTests/ClaudeUsageProbeScheduleTests.swift` | Start, floor, drop, backoff and pending rules for an open | Modified (Task 1) |
| `Tests/NeedlbarCoreTests/ClaudeUsageProbeCoordinatorTests.swift` | An open through the coordinator, including that a refused one never fires later | Modified (Task 2) |
| `Tests/NeedlbarTests/MenuBarControllerTests.swift` | When `onOverviewShown` fires and when it does not | Modified (Task 3) |
| `Tests/NeedlbarCoreTests/ClaudeUsageReportSourceContractTests.swift` | The production wiring, and that it is the only caller | Modified (Task 3) |
| `Tests/NeedlbarTests/ClaudeAutomaticChecksSettingsTests.swift` | The caption text | Modified (Task 4) |
| `Tests/NeedlbarTests/ClaudeUsageOnboardingTests.swift` | The body text | Modified (Task 4) |
| `README.md`, `docs/providers/claude.md`, `docs/privacy.md`, `docs/HANDOFF.md`, `docs/STATUS.md`, `docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md`, `docs/superpowers/specs/2026-11-16-claude-automatic-checks-opt-in-design.md`, `docs/superpowers/specs/2026-11-12-claude-usage-probe-cadence-design.md`, `docs/superpowers/specs/2026-11-03-claude-usage-report-source-design.md` | Records | Modified (Task 5) |

No file is created. Every task ends with a commit, and every commit leaves the tree building and its own tests passing. Task 2 needs Task 1; Task 3 needs Task 2; Task 4 needs nothing and is placed after Task 3 so that the copy changes in the commit right after the behaviour does. Until Task 3 nothing calls the new code, so the app behaves as before. Run them in the order given.

---

### Task 1: A dashboard-open trigger that the schedule starts or drops

**Files:**
- Modify: `Sources/NeedlbarCore/Refresh/QuotaRefreshActivity.swift:54-56`
- Modify: `Sources/NeedlbarCore/Refresh/ClaudeUsageProbeSchedule.swift:3-7, 46-47`
- Modify: `Sources/NeedlbarCore/Refresh/RefreshCoordinator.swift:437-438`
- Test (modify): `Tests/NeedlbarCoreTests/ClaudeUsageProbeScheduleTests.swift:182, 259-262`

**Interfaces:**
- Consumes: `ClaudeUsageProbeSchedule` (`Sources/NeedlbarCore/Refresh/ClaudeUsageProbeSchedule.swift:8-103`): `request(_:now:inFlight:)`, `dueTrigger(resetTimes:now:inFlight:)`, `recordStart(at:)`, `recordFailure(trigger:at:)`, `pendingTrigger`, `backoffUntil`, `consecutiveAutomaticFailures`, `minimumInterval`. None of their signatures changes.
- Produces:
  - `QuotaRefreshTrigger.dashboardOpened` (raw value `dashboardOpened`).
  - `ClaudeUsageProbeSchedule.request(.dashboardOpened, now:inFlight:)` returns `.start` or `.none` and never changes `pendingTrigger`.

The rules are spec §5: an open starts when automatic runs are enabled, no run is in flight, 300 seconds have passed since `lastStartedAt` and no backoff is active; otherwise it is dropped.

- [ ] **Step 1: Write the failing tests**

The first replacement adds the new trigger to the list of triggers that do nothing while automatic runs are off. The second appends nine tests at the end of the suite.

In `Tests/NeedlbarCoreTests/ClaudeUsageProbeScheduleTests.swift`, replace

```swift
        for trigger in [QuotaRefreshTrigger.startup, .windowReset, .automaticResumed] {
```

with

```swift
        for trigger in [QuotaRefreshTrigger.startup, .windowReset, .automaticResumed, .dashboardOpened] {
```

In `Tests/NeedlbarCoreTests/ClaudeUsageProbeScheduleTests.swift`, replace

```swift
        schedule.setAutomaticRunsEnabled(true)
        #expect(schedule == before)
    }
}
```

with

```swift
        schedule.setAutomaticRunsEnabled(true)
        #expect(schedule == before)
    }

    // MARK: - A dashboard open (spec 2026-11-30 "check on open" §5)

    @Test func anOpenStartsWhenTheFloorHasPassed() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        #expect(schedule.request(.dashboardOpened, now: start, inFlight: false) == .start, "nothing has run yet")
        schedule.recordStart(at: start)
        #expect(schedule.request(.dashboardOpened, now: at(299), inFlight: false) == .none)
        #expect(schedule.request(.dashboardOpened, now: at(300), inFlight: false) == .start)
    }

    @Test func theFloorCountsFromAnyStartIncludingAManualOne() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        #expect(schedule.request(.manual, now: at(400), inFlight: false) == .start)
        schedule.recordStart(at: at(400))
        #expect(schedule.request(.dashboardOpened, now: at(699), inFlight: false) == .none)
        #expect(schedule.request(.dashboardOpened, now: at(700), inFlight: false) == .start)
    }

    @Test func aRefusedOpenIsDroppedAndNeverBecomesDue() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        #expect(schedule.request(.dashboardOpened, now: at(60), inFlight: false) == .none)
        #expect(schedule.pendingTrigger == nil)
        for seconds: TimeInterval in [300, 301, 900, 3_600, 86_400] {
            #expect(schedule.dueTrigger(resetTimes: [], now: at(seconds), inFlight: false) == nil, "\(seconds)")
        }
    }

    @Test func anOpenDuringARunInFlightIsDropped() {
        var fresh = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        #expect(fresh.request(.dashboardOpened, now: start, inFlight: true) == .none)
        #expect(fresh.pendingTrigger == nil)
        #expect(fresh.dueTrigger(resetTimes: [], now: at(600), inFlight: false) == nil)

        var started = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        started.recordStart(at: start)
        #expect(started.request(.dashboardOpened, now: at(600), inFlight: true) == .none)
        #expect(started.pendingTrigger == nil)
        #expect(started.dueTrigger(resetTimes: [], now: at(600), inFlight: false) == nil)
    }

    @Test func anOpenDuringBackoffIsDroppedAndNothingFollowsTheBackoff() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        schedule.recordFailure(trigger: .startup, at: start)
        schedule.recordStart(at: at(300))
        schedule.recordFailure(trigger: .windowReset, at: at(300))
        #expect(schedule.backoffUntil == at(900), "the second failure waits ten minutes")
        // At 700 s the floor from the start at 300 s has passed and the backoff has not.
        #expect(schedule.request(.dashboardOpened, now: at(700), inFlight: false) == .none)
        #expect(schedule.pendingTrigger == nil)
        for seconds: TimeInterval in [899, 900, 901, 3_600, 86_400] {
            #expect(schedule.dueTrigger(resetTimes: [], now: at(seconds), inFlight: false) == nil, "\(seconds)")
        }
        #expect(schedule.request(.dashboardOpened, now: at(900), inFlight: false) == .start,
                "an open after the backoff is a new request")
    }

    @Test func aFailedOpenRunCountsTowardBackoff() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        schedule.recordFailure(trigger: .dashboardOpened, at: start)
        #expect(schedule.consecutiveAutomaticFailures == 1)
        #expect(schedule.backoffUntil == at(300))
        schedule.recordStart(at: at(300))
        schedule.recordFailure(trigger: .dashboardOpened, at: at(300))
        #expect(schedule.consecutiveAutomaticFailures == 2)
        #expect(schedule.backoffUntil == at(900))
    }

    @Test func aRefusedOpenLeavesAPendingTriggerAlone() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        #expect(schedule.request(.startup, now: at(60), inFlight: false) == .none)
        #expect(schedule.pendingTrigger == .startup)
        #expect(schedule.request(.dashboardOpened, now: at(120), inFlight: false) == .none)
        #expect(schedule.pendingTrigger == .startup)
        #expect(schedule.dueTrigger(resetTimes: [], now: at(300), inFlight: false) == .startup)
    }

    @Test func anAllowedOpenStartsWhileAnotherTriggerIsPendingAndItsStartClearsThatOne() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        #expect(schedule.request(.startup, now: at(60), inFlight: false) == .none)
        #expect(schedule.request(.dashboardOpened, now: at(300), inFlight: false) == .start)
        schedule.recordStart(at: at(300))
        #expect(schedule.pendingTrigger == nil, "one run serves both")
    }

    @Test func aPassedResetIsNotDueAfterAnOpenRunThatStartedAfterIt() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        let reset = at(400)
        #expect(schedule.request(.dashboardOpened, now: at(450), inFlight: false) == .start)
        schedule.recordStart(at: at(450))
        #expect(schedule.dueTrigger(resetTimes: [reset], now: at(750), inFlight: false) == nil)
        #expect(schedule.dueTrigger(resetTimes: [reset], now: at(9_000), inFlight: false) == nil)
    }
}
```

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER=ClaudeUsageProbeScheduleTests > "${TMPDIR:-/tmp}/needlbar-open-t1.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-open-t1.log" | head -n 8
```

Expected: `exit 2` and compile errors such as `error: type 'QuotaRefreshTrigger' has no member 'dashboardOpened'`.

- [ ] **Step 3: Write the implementation**

Four replacements: the enum case, the switch that must list it, the type's summary comment and the early return.

In `Sources/NeedlbarCore/Refresh/QuotaRefreshActivity.swift`, replace

```swift
    /// shown again, during a session. It keeps `startup` out of the middle of a log.
    case automaticResumed
}
```

with

```swift
    /// shown again, during a session. It keeps `startup` out of the middle of a log.
    case automaticResumed
    /// The dashboard panel was shown. Claude only. It is answered at once or
    /// dropped, never queued, so no run starts later without another open.
    case dashboardOpened
}
```

In `Sources/NeedlbarCore/Refresh/RefreshCoordinator.swift`, replace

```swift
        case .startup, .manual, .popover, .windowReset, .automaticResumed:
            return true
```

with

```swift
        case .startup, .manual, .popover, .windowReset, .automaticResumed, .dashboardOpened:
            return true
```

In `Sources/NeedlbarCore/Refresh/ClaudeUsageProbeSchedule.swift`, replace

```swift
/// When a `claude -p /usage` run may start. A value with no clock, process or
/// store, owned by `RefreshCoordinator`. There is no timed run and no automatic
/// retry: an automatic run starts at launch, when automatic runs are turned on
/// or Claude is shown again, and after a shown limit resets. Everything else is
/// a manual request.
```

with

```swift
/// When a `claude -p /usage` run may start. A value with no clock, process or
/// store, owned by `RefreshCoordinator`. There is no timed run and no automatic
/// retry: an automatic run starts at launch, when automatic runs are turned on
/// or Claude is shown again, when the dashboard is opened, and after a shown
/// limit resets. Everything else is a manual request.
```

In `Sources/NeedlbarCore/Refresh/ClaudeUsageProbeSchedule.swift`, replace

```swift
        guard !inFlight, automaticRunIsAllowed(now: now) else {
            // A refused resume is queued only when no run has started yet. Otherwise
```

with

```swift
        guard !inFlight, automaticRunIsAllowed(now: now) else {
            // An open is answered now or not at all. Queued, it would start later
            // with nobody looking, which is a timed run.
            if trigger == .dashboardOpened { return .none }
            // A refused resume is queued only when no run has started yet. Otherwise
```

With only the first three replacements the package compiles and `aRefusedOpenIsDroppedAndNeverBecomesDue`, `anOpenDuringARunInFlightIsDropped` and `anOpenDuringBackoffIsDroppedAndNothingFollowsTheBackoff` fail, because the open is queued like any other trigger. The fourth makes them pass.

- [ ] **Step 4: Run the tests and see them pass**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"ClaudeUsageProbeScheduleTests|ClaudeUsageProbeCoordinatorTests"' > "${TMPDIR:-/tmp}/needlbar-open-t1.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-open-t1.log" | head -n 8
```

Expected: `exit 0` and `✔ Test run with 72 tests in 2 suites passed` (34 in the schedule suite, of which 9 are new, and the 38 of `ClaudeUsageProbeCoordinatorTests`, which show the switch change broke nothing).

- [ ] **Step 5: Commit**

```bash
git add Sources/NeedlbarCore/Refresh/QuotaRefreshActivity.swift \
  Sources/NeedlbarCore/Refresh/ClaudeUsageProbeSchedule.swift \
  Sources/NeedlbarCore/Refresh/RefreshCoordinator.swift \
  Tests/NeedlbarCoreTests/ClaudeUsageProbeScheduleTests.swift
git commit -m "feat(quota): a dashboard-open trigger the Claude schedule starts or drops" \
  -m "QuotaRefreshTrigger gains dashboardOpened. ClaudeUsageProbeSchedule answers it with start or nothing: when the five-minute floor, the backoff or a run in flight refuses it, request returns before pendingTrigger is set, so neither the once-a-minute check nor the end of a run can start it later. A failed open-triggered run counts toward the backoff like any automatic run. Nothing requests the trigger yet." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: The coordinator requests a check when the dashboard opens

**Files:**
- Modify: `Sources/NeedlbarCore/Refresh/RefreshCoordinator.swift:254-257, 606-607`
- Test (modify): `Tests/NeedlbarCoreTests/ClaudeUsageProbeCoordinatorTests.swift:287-289`

**Interfaces:**
- Consumes: `RefreshCoordinator.requestClaudeUsageProbe(trigger:)` (`Sources/NeedlbarCore/Refresh/RefreshCoordinator.swift:525-529`), which already returns when the coordinator is not running or has no Claude repository; `QuotaRefreshTrigger.dashboardOpened` and the schedule rule from Task 1; the test file's own `Harness`, `ProbeRepository`, `ManualClock`, `weeklyQuota(resetsAt:)` and `providerUnavailable()` (`ClaudeUsageProbeCoordinatorTests.swift:605-949`) and `settle(watchingFor:)` (`Tests/NeedlbarCoreTests/TestWaiting.swift:63`), none of which changes.
- Produces: `public func dashboardOpened()` on `RefreshCoordinator`. `popoverOpened()` is unchanged and still starts no Claude run; `openingThePopoverAloneNeverStartsARunEvenWithOneOverdue` (`:23-41`) stays as it is.

- [ ] **Step 1: Write the failing tests**

Ten tests go in a new section above `// MARK: - Manual`.

In `Tests/NeedlbarCoreTests/ClaudeUsageProbeCoordinatorTests.swift`, replace

```swift
    // MARK: - Manual

    @Test func manualRefreshSkipsTheIntervalAndBackoff() async throws {
```

with

```swift
    // MARK: - A dashboard open (spec 2026-11-30 "check on open")

    @Test func openingTheDashboardStartsOneRunAfterTheFloor() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.advance(minutes: 5)
        await harness.other.waitUntilCallCount(2) // Codex and Cursor's own five-minute refresh.
        await harness.coordinator.dashboardOpened()
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .dashboardOpened])
        #expect(harness.probe.startTimes.map { $0.timeIntervalSince(Self.start) } == [0, 300])
        await settle(watchingFor: { harness.other.callCount > 2 })
        #expect(harness.other.callCount == 2, "an open reaches Claude only")
        // No timed run follows it.
        await harness.advance(minutes: 4)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2)
        await harness.coordinator.stop()
    }

    @Test func anOpenInsideTheFloorStartsNoRunThenOrLater() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.advance(minutes: 1)
        await harness.coordinator.dashboardOpened()
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        // Dropped, not delayed: an hour of ticks starts nothing.
        await harness.advance(minutes: 60)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])
        // The next open is a new request, and it runs.
        await harness.coordinator.dashboardOpened()
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .dashboardOpened])
        await harness.coordinator.stop()
    }

    @Test func anOpenWhileARunIsInFlightIsDroppedAndNoRunFollowsIt() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.advance(minutes: 6)
        harness.probe.holdNext()
        await harness.coordinator.manualRefresh()
        await harness.probe.waitUntilHeld()
        await harness.coordinator.dashboardOpened()
        harness.probe.release()
        await harness.waitUntilCompletedRuns(2)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2, "nothing starts when the held run ends")
        await harness.advance(minutes: 60)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .manual])
        await harness.coordinator.stop()
    }

    @Test func anOpenDuringBackoffStartsNoRunAndNoneWhenItEnds() async throws {
        let harness = Harness()
        harness.probe.script(.result(providerUnavailable()))
        harness.probe.script(.result(providerUnavailable()))
        await harness.startedAndIdle()
        // Six minutes on, the five-minute backoff and the floor have both passed.
        await harness.advance(minutes: 6)
        await harness.coordinator.dashboardOpened()
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        // That run failed too, so the backoff is now ten minutes. Six minutes
        // later the floor has passed and the backoff has not.
        await harness.advance(minutes: 6)
        await harness.coordinator.dashboardOpened()
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2)
        await harness.advance(minutes: 60)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2, "nothing starts when the backoff ends")
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .dashboardOpened])
        await harness.coordinator.stop()
    }

    @Test func withAutomaticRunsOffOpeningTheDashboardStartsNothing() async throws {
        let harness = Harness(automaticRuns: false)
        await harness.startedWithoutARun()
        await harness.coordinator.dashboardOpened()
        await harness.advance(minutes: 10)
        await harness.coordinator.dashboardOpened()
        await harness.advance(minutes: 45)
        await settle(watchingFor: { harness.probe.callCount > 0 })
        #expect(harness.probe.callCount == 0)
        #expect(harness.events.values.isEmpty)
        await harness.coordinator.stop()
    }

    // Hiding Claude from the menu bar and the dashboard turns the same flag off.
    @Test func afterAutomaticRunsAreTurnedOffAnOpenStartsNothing() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.advance(minutes: 6)
        await harness.coordinator.setClaudeAutomaticRunsAllowed(false)
        await harness.coordinator.dashboardOpened()
        await harness.advance(minutes: 45)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])
        await harness.coordinator.stop()
    }

    @Test func anOpenAfterAPassedResetReplacesTheResetRun() async throws {
        let reset = Self.start.addingTimeInterval(600)
        let harness = Harness()
        harness.probe.script(.result(try weeklyQuota(resetsAt: reset)))
        harness.probe.script(.result(try weeklyQuota(resetsAt: reset.addingTimeInterval(604_800))))
        await harness.startedAndIdle()
        // The clock passes the displayed reset without waking the tick.
        harness.clock.setNowWithoutWakingSleepers(Self.start.addingTimeInterval(700))
        await harness.coordinator.dashboardOpened()
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        #expect(harness.events.values.last?.trigger == .dashboardOpened)
        await harness.advance(minutes: 60)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2, "the run that started after the reset covered it")
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .dashboardOpened])
        await harness.coordinator.stop()
    }

    @Test func checkNowJoinsAnOpenTriggeredRunInFlight() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.advance(minutes: 6)
        harness.probe.holdNext()
        await harness.coordinator.dashboardOpened()
        await harness.probe.waitUntilHeld()
        await harness.coordinator.manualRefresh()
        harness.probe.release()
        await harness.waitUntilCompletedRuns(2)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .dashboardOpened])
        await harness.coordinator.stop()
    }

    @Test func withoutAClaudeRepositoryAnOpenDoesNothing() async throws {
        let harness = Harness(claudeRepository: false)
        await harness.coordinator.start()
        await harness.other.waitUntilCallCount(1)
        await harness.coordinator.dashboardOpened()
        await settle(watchingFor: { harness.probe.callCount > 0 })
        #expect(harness.probe.callCount == 0)
        #expect(harness.events.values.isEmpty)
        await harness.coordinator.stop()
    }

    @Test func anOpenBeforeStartDoesNothing() async throws {
        let harness = Harness()
        await harness.coordinator.dashboardOpened()
        await settle(watchingFor: { harness.probe.callCount > 0 })
        #expect(harness.probe.callCount == 0)
        await harness.startedAndIdle()
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])
        await harness.coordinator.stop()
    }

    // MARK: - Manual

    @Test func manualRefreshSkipsTheIntervalAndBackoff() async throws {
```

`anOpenInsideTheFloorStartsNoRunThenOrLater` is the test that a refused open never fires later: sixty one-minute ticks pass with no run, and the run that the second open starts shows the first was dropped and not merely delayed. `anOpenWhileARunIsInFlightIsDroppedAndNoRunFollowsIt` covers the other place a pending trigger is started, the end of a run.

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER=ClaudeUsageProbeCoordinatorTests > "${TMPDIR:-/tmp}/needlbar-open-t2.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-open-t2.log" | head -n 8
```

Expected: `exit 2` and compile errors such as `error: value of type 'RefreshCoordinator' has no member 'dashboardOpened'`.

- [ ] **Step 3: Write the implementation**

In `Sources/NeedlbarCore/Refresh/RefreshCoordinator.swift`, replace

```swift
        requestQuotaRefresh(trigger: .popover)
    }

    /// Turns automatic Claude runs on or off. Manual runs are never affected.
```

with

```swift
        requestQuotaRefresh(trigger: .popover)
    }

    /// The dashboard panel was shown. With automatic Claude runs allowed this
    /// starts one `/usage` run, under the five-minute floor and the backoff. The
    /// schedule drops a refused request, so nothing starts later. It reaches no
    /// other provider: `popoverOpened()` still serves those.
    public func dashboardOpened() {
        requestClaudeUsageProbe(trigger: .dashboardOpened)
    }

    /// Turns automatic Claude runs on or off. Manual runs are never affected.
```

The comment beside the failure path lists what the next run can be; it gains the open.

In `Sources/NeedlbarCore/Refresh/RefreshCoordinator.swift`, replace

```swift
        // no run follows it. The next run is Check now, startup, turning automatic
        // runs on or showing Claude again, or a reset.
```

with

```swift
        // no run follows it. The next run is Check now, startup, turning automatic
        // runs on or showing Claude again, opening the dashboard, or a reset.
```

- [ ] **Step 4: Run the tests and see them pass**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"ClaudeUsageProbeScheduleTests|ClaudeUsageProbeCoordinatorTests"' > "${TMPDIR:-/tmp}/needlbar-open-t2.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-open-t2.log" | head -n 8
```

Expected: `exit 0` and `✔ Test run with 82 tests in 2 suites passed` (48 in the coordinator suite, of which 10 are new, and the 34 of the schedule suite).

- [ ] **Step 5: Commit**

```bash
git add Sources/NeedlbarCore/Refresh/RefreshCoordinator.swift \
  Tests/NeedlbarCoreTests/ClaudeUsageProbeCoordinatorTests.swift
git commit -m "feat(quota): RefreshCoordinator requests a Claude check when the dashboard opens" \
  -m "dashboardOpened() requests the Claude run with the dashboardOpened trigger and nothing else: it reaches no other provider, and popoverOpened() is unchanged. The tests show one run after the five-minute floor, no run then or later for an open inside the floor, during a run in flight or during the backoff, nothing while automatic runs are off, and a passed reset covered by the open-triggered run. Nothing in the app calls it yet." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: The menu bar controller reports the dashboard being shown

**Files:**
- Modify: `Sources/Needlbar/MenuBar/MenuBarController.swift:98, 143, 160, 206, 229, 460-464`
- Modify: `Sources/Needlbar/App/AppDelegate.swift:287-289`
- Test (modify): `Tests/NeedlbarTests/MenuBarControllerTests.swift:598, 1121-1123, 1151-1153`
- Test (modify): `Tests/NeedlbarCoreTests/ClaudeUsageReportSourceContractTests.swift:76`

**Interfaces:**
- Consumes: `MenuBarController.showPanel(for:snapshot:from:)` (`Sources/Needlbar/MenuBar/MenuBarController.swift:373-462`), `activate(_:from:)` (`:357-371`) and `openOverview()` (`:307-321`); `RefreshCoordinator.dashboardOpened()` from Task 2; the test file's own `FakeStatusItemFactory`, `FakeMenuPanelPresenter`, `eventually`, `freshMenuBarDefaults()` and `testLoginCoordinator()`; `ClaudeUsageReportSourceContractTests.root` and `.swiftSources()` (`:8-20`).
- Produces: `onOverviewShown: @escaping @MainActor () -> Void = {}` on both `MenuBarController` initializers, placed after `onModuleActivated`; one call of it at the end of `showPanel`; the production wiring `onOverviewShown: { Task { await refreshCoordinator.dashboardOpened() } }`.

- [ ] **Step 1: Write the failing tests**

The test helper gains the parameter and forwards it, four tests go into the `MenuBarControllerTests` suite, and one goes into the source contract suite.

In `Tests/NeedlbarTests/MenuBarControllerTests.swift`, replace

```swift
    onModuleActivated: @escaping @MainActor (MenuModuleID) -> Void = { _ in },
    onRetryRequested: @escaping @MainActor () -> Void = {},
    onProviderLoginRequested: @escaping @MainActor (ProviderID) -> Void = { _ in },
```

with

```swift
    onModuleActivated: @escaping @MainActor (MenuModuleID) -> Void = { _ in },
    onOverviewShown: @escaping @MainActor () -> Void = {},
    onRetryRequested: @escaping @MainActor () -> Void = {},
    onProviderLoginRequested: @escaping @MainActor (ProviderID) -> Void = { _ in },
```

In `Tests/NeedlbarTests/MenuBarControllerTests.swift`, replace

```swift
        onModuleActivated: onModuleActivated,
        onRetryRequested: onRetryRequested,
        onProviderLoginRequested: onProviderLoginRequested,
```

with

```swift
        onModuleActivated: onModuleActivated,
        onOverviewShown: onOverviewShown,
        onRetryRequested: onRetryRequested,
        onProviderLoginRequested: onProviderLoginRequested,
```

In `Tests/NeedlbarTests/MenuBarControllerTests.swift`, replace

```swift
    @Test func missingAnchorRemovesTemporaryDeepLinkItemWithoutStartingAMonitor() {
```

with

```swift
    // MARK: - The dashboard was shown (spec 2026-11-30 "check on open" §3)

    @Test func aClickThatPresentsTheDashboardReportsOneOpenAndTheClosingClickNone() async throws {
        let factory = FakeStatusItemFactory()
        let presenter = FakeMenuPanelPresenter()
        var opens = 0
        var activations = 0
        let controller = makeMenuBarController(
            configuration: ModuleConfiguration(defaults: freshMenuBarDefaults()),
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            panelPresenter: presenter,
            onModuleActivated: { _ in activations += 1 },
            onOverviewShown: { opens += 1 }
        )

        await controller.refresh()
        let overview = try #require(factory.created.first)
        overview.performAction()
        #expect(await eventually { presenter.presentCount == 1 })
        #expect(opens == 1)

        // The closing click activates the module again and shows nothing.
        overview.performAction()
        for _ in 0..<10 { await Task.yield() }
        #expect(!presenter.isShown)
        #expect(presenter.presentCount == 1)
        #expect(activations == 2)
        #expect(opens == 1)

        // Opening it again is a second open.
        overview.performAction()
        #expect(await eventually { presenter.presentCount == 2 })
        #expect(opens == 2)
    }

    @Test func theOverviewLinkReportsAnOpenAndClosingThroughItReportsNone() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        configuration.overview = ModuleSettings(isEnabled: false, metric: .quotaRemaining)
        let presenter = FakeMenuPanelPresenter()
        var opens = 0
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: FakeStatusItemFactory(),
            panelPresenter: presenter,
            onOverviewShown: { opens += 1 }
        )

        let opened = OverviewDeepLink.open(URL(string: "needlbar://overview")!) {
            controller.openOverview()
        }

        #expect(opened)
        #expect(presenter.presentCount == 1)
        #expect(opens == 1)

        // The link while the dashboard is shown closes it.
        controller.openOverview()
        #expect(!presenter.isShown)
        #expect(presenter.presentCount == 1)
        #expect(opens == 1)
    }

    @Test func noOpenIsReportedWithoutAnAnchor() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        configuration.overview = ModuleSettings(isEnabled: false, metric: .quotaRemaining)
        let factory = FakeStatusItemFactory()
        factory.nextPresentationAnchor = nil
        let presenter = FakeMenuPanelPresenter()
        var opens = 0
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: factory,
            panelPresenter: presenter,
            onOverviewShown: { opens += 1 }
        )

        controller.openOverview()

        #expect(presenter.presentCount == 0)
        #expect(opens == 0)
    }

    @Test func noOpenIsReportedWhenPresentationFails() {
        let configuration = ModuleConfiguration(defaults: freshMenuBarDefaults())
        configuration.overview = ModuleSettings(isEnabled: false, metric: .quotaRemaining)
        let presenter = FakeMenuPanelPresenter(presentResult: false)
        var opens = 0
        let controller = makeMenuBarController(
            configuration: configuration,
            snapshotStore: ProviderSnapshotStore(),
            loginCoordinator: testLoginCoordinator(),
            statusItemFactory: FakeStatusItemFactory(),
            panelPresenter: presenter,
            onOverviewShown: { opens += 1 }
        )

        controller.openOverview()

        #expect(presenter.presentCount == 1)
        #expect(opens == 0)
    }

    @Test func missingAnchorRemovesTemporaryDeepLinkItemWithoutStartingAMonitor() {
```

In `Tests/NeedlbarCoreTests/ClaudeUsageReportSourceContractTests.swift`, replace

```swift
    /// A smoke run launches a built app. On a Mac with `claude` that would start a
```

with

```swift
    /// A dashboard open reaches the Claude schedule from one place, the callback
    /// that fires only after the panel is shown. The callback for a click on the
    /// menu bar item also fires on the closing click, so it must not start a run.
    @Test func productionReportsADashboardOpenOnlyFromThePanelBeingShown() throws {
        let appDelegate = Self.root.appendingPathComponent("Sources/Needlbar/App/AppDelegate.swift")
        let text = try String(contentsOf: appDelegate, encoding: .utf8)
        let compact = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        #expect(compact.contains(
            "onModuleActivated: { _ in Task { await refreshCoordinator.popoverOpened() } },"))
        #expect(compact.contains(
            "onOverviewShown: { Task { await refreshCoordinator.dashboardOpened() } },"))
        let callers = try Self.swiftSources().filter { $0.text.contains(".dashboardOpened()") }
        #expect(callers.map { URL(fileURLWithPath: $0.path).lastPathComponent } == ["AppDelegate.swift"])
        #expect(text.components(separatedBy: ".dashboardOpened()").count == 2, "called from one place")
    }

    /// A smoke run launches a built app. On a Mac with `claude` that would start a
```

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"MenuBarControllerTests|ClaudeUsageReportSourceContractTests"' > "${TMPDIR:-/tmp}/needlbar-open-t3.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-open-t3.log" | head -n 8
```

Expected: `exit 2` and the compile error `error: extra argument 'onOverviewShown' in call`.

- [ ] **Step 3: Write the implementation**

The stored property:

In `Sources/Needlbar/MenuBar/MenuBarController.swift`, replace

```swift
    private let onModuleActivated: @MainActor (MenuModuleID) -> Void
```

with

```swift
    private let onModuleActivated: @MainActor (MenuModuleID) -> Void
    private let onOverviewShown: @MainActor () -> Void
```

The parameter. This line occurs twice in `Sources/Needlbar/MenuBar/MenuBarController.swift`, at `:143` in the designated initializer and at `:206` in the convenience one. Replace both occurrences of

```swift
        onModuleActivated: @escaping @MainActor (MenuModuleID) -> Void = { _ in },
```

with

```swift
        onModuleActivated: @escaping @MainActor (MenuModuleID) -> Void = { _ in },
        onOverviewShown: @escaping @MainActor () -> Void = {},
```

The assignment in the designated initializer:

In `Sources/Needlbar/MenuBar/MenuBarController.swift`, replace

```swift
        self.onModuleActivated = onModuleActivated
```

with

```swift
        self.onModuleActivated = onModuleActivated
        self.onOverviewShown = onOverviewShown
```

The forwarding in the convenience initializer:

In `Sources/Needlbar/MenuBar/MenuBarController.swift`, replace

```swift
            onModuleActivated: onModuleActivated,
```

with

```swift
            onModuleActivated: onModuleActivated,
            onOverviewShown: onOverviewShown,
```

The call, as the last statement of `showPanel`:

In `Sources/Needlbar/MenuBar/MenuBarController.swift`, replace

```swift
            self.panelPresenter.dismiss()
        }
    }

    private func cancelGlobalMouseDownMonitoring() {
```

with

```swift
            self.panelPresenter.dismiss()
        }
        // The panel is on screen. A closing click and a failed presentation
        // return before this line, so neither is reported as an open.
        onOverviewShown()
    }

    private func cancelGlobalMouseDownMonitoring() {
```

The production wiring:

In `Sources/Needlbar/App/AppDelegate.swift`, replace

```swift
                onModuleActivated: { _ in
                    Task { await refreshCoordinator.popoverOpened() }
                },
```

with

```swift
                onModuleActivated: { _ in
                    Task { await refreshCoordinator.popoverOpened() }
                },
                onOverviewShown: {
                    Task { await refreshCoordinator.dashboardOpened() }
                },
```

- [ ] **Step 4: Run the tests and see them pass**

Run the two commands of Step 2 again.

Expected: `exit 0` and two lines, `✔ Test run with 45 tests in 1 suite passed` (the `MenuBarControllerTests` suite, of which 4 are new) and `✔ Test run with 6 tests in 1 suite passed` (the source contract suite, of which 1 is new).

- [ ] **Step 5: Commit**

```bash
git add Sources/Needlbar/MenuBar/MenuBarController.swift Sources/Needlbar/App/AppDelegate.swift \
  Tests/NeedlbarTests/MenuBarControllerTests.swift \
  Tests/NeedlbarCoreTests/ClaudeUsageReportSourceContractTests.swift
git commit -m "feat(menubar): report the dashboard being shown and start the Claude check from it" \
  -m "MenuBarController gains onOverviewShown, called at the end of showPanel once the panel is on screen: after a click on the menu bar item or through the needlbar://overview link a widget tap opens. The click that closes the panel, a missing anchor and a failed presentation report nothing. AppDelegate wires it to RefreshCoordinator.dashboardOpened(), so with automatic Claude checks on an open starts one /usage run under the five-minute floor. onModuleActivated and popoverOpened() are unchanged." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: The copy says checks run when the dashboard opens

**Files:**
- Modify: `Sources/Needlbar/App/ClaudeAutomaticChecksCopy.swift:10`
- Modify: `Sources/Needlbar/App/ClaudeUsageOnboarding.swift:24`
- Test (modify): `Tests/NeedlbarTests/ClaudeAutomaticChecksSettingsTests.swift:17`
- Test (modify): `Tests/NeedlbarTests/ClaudeUsageOnboardingTests.swift:31`

**Interfaces:**
- Consumes: `ClaudeAutomaticChecksCopy.settingsCaption` and `settingsCaption(enabled:claudeShown:)` (`Sources/Needlbar/App/ClaudeAutomaticChecksCopy.swift:9-16`); `ClaudeUsageOnboardingCopy.body` (`Sources/Needlbar/App/ClaudeUsageOnboarding.swift:23-25`).
- Produces: the two strings of spec §9, quoted under Global Constraints. No name, signature or other string changes, and `ClaudeUsageOnboarding.currentVersion` stays `1`, which `theWindowShowsOnlyWhenUnansweredWithTheProbeEnabledAndClaudeShown` already pins (`ClaudeUsageOnboardingTests.swift:13`).

- [ ] **Step 1: Change the two expectations**

In `Tests/NeedlbarTests/ClaudeAutomaticChecksSettingsTests.swift`, replace

```swift
            == "Runs /usage in your Claude Code when Needlbar starts and after a limit resets. Off: only when you click Check now.")
```

with

```swift
            == "Runs /usage in your Claude Code when Needlbar starts, when you open the dashboard and after a limit resets. Off: only when you click Check now.")
```

In `Tests/NeedlbarTests/ClaudeUsageOnboardingTests.swift`, replace

```swift
        #expect(ClaudeUsageOnboardingCopy.body == "Needlbar can run /usage in the Claude Code you installed, under your own sign-in: when Needlbar starts and after a limit resets. Needlbar does not read your Claude sign-in. If you leave this off, it runs only when you click Check now. You can change this in Settings.")
```

with

```swift
        #expect(ClaudeUsageOnboardingCopy.body == "Needlbar can run /usage in the Claude Code you installed, under your own sign-in: when Needlbar starts, when you open the dashboard and after a limit resets. Needlbar does not read your Claude sign-in. If you leave this off, it runs only when you click Check now. You can change this in Settings.")
```

- [ ] **Step 2: Run the tests and see them fail**

Run:

```bash
make swift-test SWIFT_TEST_FILTER='"ClaudeAutomaticChecksSettingsTests|ClaudeUsageOnboardingTests"' > "${TMPDIR:-/tmp}/needlbar-open-t4.log" 2>&1; echo "exit $?"
/usr/bin/grep -E 'error:|✘ Test run|Test run with' "${TMPDIR:-/tmp}/needlbar-open-t4.log" | head -n 8
```

Expected: `exit 2` and `✘ Test run with 15 tests in 2 suites failed` with 2 issues: `theCopyIsTheApprovedText` fails once in each suite.

- [ ] **Step 3: Change the two strings**

In `Sources/Needlbar/App/ClaudeAutomaticChecksCopy.swift`, replace

```swift
        "Runs /usage in your Claude Code when Needlbar starts and after a limit resets. Off: only when you click Check now."
```

with

```swift
        "Runs /usage in your Claude Code when Needlbar starts, when you open the dashboard and after a limit resets. "
        + "Off: only when you click Check now."
```

In `Sources/Needlbar/App/ClaudeUsageOnboarding.swift`, replace

```swift
        + "when Needlbar starts and after a limit resets. Needlbar does not read your Claude sign-in. "
```

with

```swift
        + "when Needlbar starts, when you open the dashboard and after a limit resets. "
        + "Needlbar does not read your Claude sign-in. "
```

- [ ] **Step 4: Run the tests and see them pass**

Run the two commands of Step 2 again.

Expected: `exit 0` and `✔ Test run with 15 tests in 2 suites passed` (6 and 9; none is new, two expectations changed).

- [ ] **Step 5: Commit**

```bash
git add Sources/Needlbar/App/ClaudeAutomaticChecksCopy.swift Sources/Needlbar/App/ClaudeUsageOnboarding.swift \
  Tests/NeedlbarTests/ClaudeAutomaticChecksSettingsTests.swift \
  Tests/NeedlbarTests/ClaudeUsageOnboardingTests.swift
git commit -m "feat(copy): say that automatic Claude checks also run when the dashboard opens" \
  -m "The Settings caption and the first-run window body list when checks run, so both gain \"when you open the dashboard\". The first-run question is not asked again: its version stays 1, because the only released wording asked about more runs than this." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Documentation and records

**Files:**
- Modify: `README.md:215-216, 218, 255, 522, 545`
- Modify: `docs/providers/claude.md:51-66, 106, 108-110, 116-119, 151-153`
- Modify: `docs/privacy.md:113-116`
- Modify: `docs/HANDOFF.md:168-170, 212-214, 358-361`
- Modify: `docs/STATUS.md:1`
- Modify: `docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md:38-39`
- Modify: `docs/superpowers/specs/2026-11-16-claude-automatic-checks-opt-in-design.md:79`
- Modify: `docs/superpowers/specs/2026-11-12-claude-usage-probe-cadence-design.md:107`
- Modify: `docs/superpowers/specs/2026-11-03-claude-usage-report-source-design.md:296`

**Interfaces:**
- Consumes: the behaviour as built in Tasks 1 to 4.
- Produces: documents only.

`docs/releases/` does not change: nothing here is released. Several of the lines below are parts of longer paragraphs; replace only the quoted text.

- [ ] **Step 1: Update `README.md`**

Five replacements. The first three are in the section for the released version, which the README contract cuts out before it looks for version strings; they are still cut so that no changed line carries one. The last two are in "Claude Code and Anthropic's terms".

In `README.md`, replace

```markdown
those changes started a run every 5 minutes. Opening the dashboard
alone starts none. A reading stays current for 20 minutes and is then shown as last known with
```

with

```markdown
those changes started a run every 5 minutes. Prepared and not yet released: with
automatic checks on, opening the dashboard, by a click on the menu bar item or a tap on the
widget, also starts a run when 5 minutes have passed since the last run started, no run is in
flight and no backoff is active. An open that is refused is dropped, not queued, so nothing
starts later unless the dashboard is opened again. The click that closes the dashboard and
opening Settings start none. A reading stays current for 20 minutes and is then shown as last known with
```

In `README.md`, replace

```markdown
next run: **Check now**, the next app start, or the next shown reset. With automatic checks on,
```

with

```markdown
next run: **Check now**, the next app start, the next shown reset, or, once that change is
released, the next dashboard open. Dashboard opens add at most one run in 5 minutes; apart from
them, with automatic checks on,
```

In `README.md`, replace

```markdown
or with automatic checks on the next app start or shown reset). After an earlier reading, the Overview widget dims the
```

with

```markdown
or with automatic checks on the next app start, shown reset or, once released, dashboard open). After an earlier reading, the Overview widget dims the
```

In `README.md`, replace

```markdown
on or show Claude again, and after a shown limit resets. Since 2026-11-30 (not yet released)
```

with

```markdown
on or show Claude again, and after a shown limit resets. Prepared and not yet released: it
also runs when you open the dashboard, at most once in 5 minutes, and an open that comes sooner
is dropped rather than run later. Since 2026-11-30 (not yet released)
```

In `README.md`, replace

```markdown
again, a shown limit resetting), which is a few runs a day rather than about 96. We have asked
```

with

```markdown
again, a shown limit resetting), which is a few runs a day rather than about 96. The run on
opening the dashboard, prepared and not yet released, is one more event of that kind: it follows
a person opening the panel, at most once in 5 minutes, and only with automatic checks on. We have asked
```

- [ ] **Step 2: Update `docs/providers/claude.md` and `docs/privacy.md`**

Both still describe the 15-minute run and the automatic retry that were removed on 2026-11-30 (Decisions 10). The first replacement rewrites the rest of the **When** bullet and the **After failures** bullet and puts the new **On opening the dashboard** bullet between them.

In `docs/providers/claude.md`, replace

```markdown
  says "Automatic checks are off." with **Turn on** beside **Check now**. Only with that on, and while
  Claude is shown on the menu bar or the dashboard, a run also starts at app start, when automatic
  checks are turned on or Claude is shown again (at once if 5 minutes have passed since the last
  start, otherwise with the next periodic run), when a
  displayed window's reset passes, and after 15 minutes without a run. The widget and notifications
  do not count as shown. Turning automatic checks off drops queued runs and backoff and does not
  stop a run already started. Automatic runs are in
  practice 15 minutes apart: the minimum of 5 minutes between them matters only after a reset or a
  failed run. Only one runs at a time. Since 2026-11-12 a change in Claude Code's local usage
  records no longer starts a run, because each run makes `claude` scan its session transcripts from
  the last 7 days and those changes started a run every 5 minutes during use. Manual refresh skips the interval and backoff but joins
  a run in flight. Opening the dashboard, waking the Mac and regaining a connection do not
  themselves start a run, but a periodic run that fell due during sleep starts within about a minute
  of waking, when the once-a-minute check finds it overdue. If Codex is failing, each dashboard open retries Codex; that starts no Claude run and no dialog.
- **After failures:** automatic runs wait 5, 10, 20, then 30 minutes. Any success resets this.
  Turning automatic checks off clears it, and while they are off no failure starts a wait or a retry.
```

with

```markdown
  says "Automatic checks are off." with **Turn on** beside **Check now**. Only with that on, and while
  Claude is shown on the menu bar or the dashboard, a run also starts at app start, when automatic
  checks are turned on or Claude is shown again (at once if 5 minutes have passed since the last
  start; otherwise none, because that reading is at most 5 minutes old), when a displayed window's
  reset passes, and, with the change prepared on 2026-11-30 (not released), when the dashboard
  opens. The widget and notifications do not count as shown. Turning automatic checks off drops
  queued runs and backoff and does not stop a run already started. Automatic runs are at least 5
  minutes apart, counted from the start of the last run of any kind, **Check now** included, and
  only one runs at a time. There is no timed run: the run after 15 minutes without one, which the
  released v0.3.15 has, was removed on 2026-11-30 (not released). Since 2026-11-12 a change in
  Claude Code's local usage records no longer starts a run, because each run makes `claude` scan
  its session transcripts from the last 7 days and those changes started a run every 5 minutes
  during use. Manual refresh skips the interval and backoff but joins a run in flight. Waking the
  Mac and regaining a connection do not themselves start a run; a reset that passed while the Mac
  slept starts one within about a minute of waking, when the once-a-minute check finds it. If
  Codex is failing, each dashboard open retries Codex; that retry starts no Claude run and no dialog.
- **On opening the dashboard (prepared 2026-11-30, not released):** an open is the Overview panel
  appearing, after a click on the menu bar item or through the `needlbar://overview` link that a
  tap on the widget opens. The click that closes the panel, opening Settings or Analytics, and a
  panel left open do not count. With automatic checks on, an open starts one run if 5 minutes have
  passed since the last run started, no run is in flight and no backoff is active. Otherwise the
  request is dropped, not queued: nothing starts later unless the dashboard is opened again. Its
  log line reads `trigger=dashboardOpened`. With automatic checks off, or Claude hidden from both
  the menu bar and the dashboard, an open starts nothing.
- **After failures:** a failed automatic run starts a wait of 5, 10, 20, then 30 minutes in which
  automatic runs, dashboard opens included, are refused. Nothing runs when the wait ends: the
  automatic retry of the released v0.3.15 was removed on 2026-11-30 (not released). Any success
  resets the wait, and **Check now** ignores it. Turning automatic checks off clears it, and while
  they are off no failure starts one.
```

The last cell of the last row of the state table (`:106`, one long line):

In `docs/providers/claude.md`, replace

```markdown
| The next periodic run when automatic checks are on (no backoff retry; the backoff time still delays it), or Check now |
```

with

```markdown
| Check now, or with automatic checks on the next automatic run, which waits out the backoff |
```

The paragraph under the table, in two places:

In `docs/providers/claude.md`, replace

```markdown
With automatic checks on, the run after 15 minutes counts as a trigger, so the first state is tried
again about every 15 minutes, further apart under backoff. With automatic checks off, the next
attempt in every row is the next **Check now**. A null `rate_limits` or null or empty `limits` is also what
```

with

```markdown
Since 2026-11-30 (not released) nothing retries by itself. "Backoff" in the table means that the
next automatic run (app start, turning checks on or showing Claude again, a shown reset, a
dashboard open) is refused until the wait ends, while **Check now** runs at once. With automatic
checks off, the next attempt in every row is the next **Check now**. A null `rate_limits` or null or empty `limits` is also what
```

In `docs/providers/claude.md`, replace

```markdown
plan usage unavailable too. With automatic checks on, usage, in Claude Code or outside it such as on the web,
appears within about 15 minutes while the app is running and the Mac is awake, or about 17 when a
run is slow. That means about 96 runs a day, plus runs after resets and retries after failures
(amended 2026-11-12: it was up to 288 a day while usage-record changes started runs). A run costs
```

with

```markdown
plan usage unavailable too. With automatic checks on, usage, in Claude Code or outside it such as on the web,
appears after the next run: **Check now**, the next app start, the next shown reset or, with the
change prepared on 2026-11-30, the next dashboard open more than 5 minutes after the last run
started. That is a few runs a day plus at most one per dashboard open, so at most 12 an hour. The
released v0.3.15 ran about every 15 minutes, about 96 runs a day plus runs after resets and
retries after failures (up to 288 a day before 2026-11-12, while usage-record changes started
runs). A run costs
```

The plan-usage paragraph:

In `docs/providers/claude.md`, replace

```markdown
`/usage` fills. There is no backoff retry, and the backoff time is still recorded, so repeated
failures can push the periodic run, when automatic checks are on, out to 20 or 30 minutes. **Check now** runs once and the same
reason returns.
```

with

```markdown
`/usage` fills. There is no backoff retry, and the backoff time is still recorded, so after repeated
failures the next automatic run, when automatic checks are on, is refused for 20 or 30 minutes. **Check now** runs once and the same
reason returns.
```

In `docs/privacy.md`, replace

```markdown
  setting is off by default, including after an update. While it is on, runs start at app start,
  when it is turned on or Claude is shown again, after a displayed window resets, on backoff
  retries and every 15 minutes, and they pause while Claude is hidden from both the menu bar and
  the dashboard. While it is off, `claude` starts only on manual refresh (**Check now**),
```

with

```markdown
  setting is off by default, including after an update. While it is on, runs start at app start,
  when it is turned on or Claude is shown again, after a displayed window resets and, with the
  change prepared on 2026-11-30 (not yet released), when the dashboard opens, at most once in 5
  minutes. They pause while Claude is hidden from both the menu bar and the dashboard. The
  released v0.3.15 also runs every 15 minutes and retries after a failed run; both were removed
  on 2026-11-30 (not yet released), so there is no timed run. While it is off, `claude` starts only on manual refresh (**Check now**),
```

Nothing new is stored or sent, so the rest of `docs/privacy.md` stays.

- [ ] **Step 3: Update `docs/HANDOFF.md`**

The first two replacements correct the two places that list when Claude runs; the third adds the new section above "CI runners". The dated 2026-11-12 paragraph and its list of log triggers stay as history (Decisions 11).

In `docs/HANDOFF.md`, replace

```markdown
on a passed reset (the backoff retry and the 15-minute run were removed on 2026-11-30); a dashboard open, waking or
regaining a connection starts none. If Codex is failing, each dashboard open
retries Codex; that starts no Claude run and no dialog.
```

with

```markdown
on a passed reset (the backoff retry and the 15-minute run were removed on 2026-11-30); waking or
regaining a connection starts none. A dashboard open starts none in the released build; with the
change prepared on 2026-11-30 it starts one under the 5-minute floor (see "Claude check when the
dashboard opens" below). If Codex is failing, each dashboard open
retries Codex; that retry starts no Claude run and no dialog.
```

In `docs/HANDOFF.md`, replace

```markdown
`ClaudeUsageProbeSchedule`. With automatic checks on, the remaining automatic triggers are
`startup`, `automaticResumed` and `windowReset`; the 5-minute floor and the backoff that refuses
automatic runs after a failed one stay.
```

with

```markdown
`ClaudeUsageProbeSchedule`. With automatic checks on, the remaining automatic triggers are
`startup`, `automaticResumed` and `windowReset` (and `dashboardOpened`, added the same day; see
"Claude check when the dashboard opens" below); the 5-minute floor and the backoff that refuses
automatic runs after a failed one stay.
```

In `docs/HANDOFF.md`, replace

```markdown
  a reset passing while the panel is open; Settings beside the panel row. If 55% is too faint or
  too close to full strength, the value changes only with the user's agreement.

## CI runners
```

with

```markdown
  a reset passing while the panel is open; Settings beside the panel row. If 55% is too faint or
  too close to full strength, the value changes only with the user's agreement.

## Claude check when the dashboard opens (2026-11-30, prepared, not released)

Design: `docs/superpowers/specs/2026-11-30-claude-check-on-open-design.md`. Plan:
`docs/superpowers/plans/2026-11-30-claude-check-on-open.md`. The case behind it: Needlbar showed
Fable at 34% remaining, checked 14:50, and claude.ai showed 25% about an hour later, because no
run had started in between.

- **What starts a run.** With automatic checks on, the Overview panel appearing starts one `/usage`
  run: after a click on the menu bar item, or through the `needlbar://overview` link that a widget
  tap opens (user decision, 2026-11-30). The closing click, Settings, Analytics and a panel left
  open start none.
- **Floor, backoff, drop.** The run starts only if 5 minutes have passed since the last run of any
  kind started, none is in flight and no backoff is active. Otherwise
  `ClaudeUsageProbeSchedule.request` returns before `pendingTrigger` is set, so the request is
  dropped and neither the once-a-minute check nor the end of a run can start it later. A failed
  open-triggered run counts toward the backoff.
- **Where.** `MenuBarController.onOverviewShown`, called at the end of `showPanel`, is wired in
  `AppDelegate` to `RefreshCoordinator.dashboardOpened()`, which requests the new trigger
  `QuotaRefreshTrigger.dashboardOpened`. `onModuleActivated` and `popoverOpened()` are unchanged
  and still fire on the closing click, for Codex, Cursor and the status-line read.
- **Copy.** The Settings caption and the first-run window list "when you open the dashboard". The
  first-run question is not asked again; its version stays 1.
- **Off, hidden, smoke.** With automatic checks off, with Claude hidden from both the menu bar and
  the dashboard, or with `NEEDLBAR_DISABLE_CLAUDE_USAGE_PROBE=1`, an open starts nothing.
- **Policy.** This is one more event-driven run while Anthropic's answer on such runs is pending
  (STATUS, 2026-11-30). It sits behind the one opt-in, and the §11 fallback (no run without a click
  on **Check now**) removes it with the other automatic triggers. Telling Support about it is the
  user's own follow-up in the same thread; nothing in the app sends anything.
- **Not swapped: `get_usage`.** The source stays `claude -p /usage`. The spec's appendix has the
  timing the user runs by hand, and the roadmap backlog line stays open until those numbers are
  read.
- **Not yet seen on an installed build:** with automatic checks on, one `trigger=dashboardOpened`
  line in the `QuotaRefreshDiagnostic` log within seconds of opening the dashboard more than 5
  minutes after the last run, and the row updating in place; no line on reopening inside 5
  minutes; the same from a widget tap; with automatic checks off, `manual` only; the longer
  Settings caption and first-run text wrapping without being cut. The triggers expected for Claude
  in the log are then `startup`, `manual`, `windowReset`, `automaticResumed` and `dashboardOpened`.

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

## 2026-11-30 Claude check when the dashboard opens (prepared, not released)

- **Problem.** Needlbar showed Fable at 34% remaining, checked 14:50, while claude.ai showed 25%
  about an hour later. The figure was labelled last known, but looking at Needlbar brought no newer
  one: after the timed run was removed earlier the same day, the only automatic runs were at app
  start, on turning checks on or showing Claude again, and after a shown reset. Fable has no other
  source, because the status-line data carries the five-hour and seven-day windows only.
- **Decisions (user, 2026-11-30).** Start a check when the dashboard opens, now, under the existing
  automatic-checks setting, the existing 5-minute floor and the existing backoff. Drop a refused
  request instead of queueing it. Count a widget tap as an open. Do not swap `/usage` for Claude
  Code's `get_usage` control request now.
- **Change.** `MenuBarController` reports the Overview panel being shown, `RefreshCoordinator`
  requests the new trigger `dashboardOpened`, and `ClaudeUsageProbeSchedule` starts it or drops it
  and never leaves it pending. The closing click, Settings and a panel left open start nothing. The
  Settings caption and the first-run window text list "when you open the dashboard". Design:
  `docs/superpowers/specs/2026-11-30-claude-check-on-open-design.md`; plan:
  `docs/superpowers/plans/2026-11-30-claude-check-on-open.md`.
- **Records corrected.** `docs/providers/claude.md` and `docs/privacy.md` still described the
  15-minute run and the automatic retry that were removed earlier on 2026-11-30. Both now describe
  the event-driven runs.
- **`get_usage`.** A static read of Claude Code 2.1.329 found that it reads the same data through
  the same fetch as `/usage`, so it would not make figures fresher; it could make a run lighter.
  The spec's appendix has the timing the user runs by hand, and the backlog line stays open.
- **Policy.** One more event-driven run while Anthropic's answer is pending: opt-in, at most once
  in 5 minutes, and removed with the other automatic runs if Anthropic objects.
- **Not checked.** On an installed build: the `dashboardOpened` log line, the row updating, no run
  on reopening within 5 minutes, the widget tap, and the wrapped copy. Nothing was installed,
  tagged or released, and no `claude` was run.
```

- [ ] **Step 5: Update the roadmap backlog and the three earlier specs**

The `get_usage` backlog line stays open and gains a dated note. Each earlier spec keeps its text and gains one dated note where this change supersedes it.

In `docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md`, replace

```markdown
  try Claude Code's `get_usage` control request (quota only, no transcript scan, marked
  experimental) instead of `/usage`; revisit the automatic-checks default after Anthropic answers.
```

with

```markdown
  try Claude Code's `get_usage` control request (quota only, no transcript scan, marked
  experimental) instead of `/usage`; revisit the automatic-checks default after Anthropic answers.
  *2026-11-30, still open:* not swapped. `get_usage` reads the same data as `/usage`, so it would
  not make figures fresher. It is spiked by the user, by hand: see the appendix of
  `docs/superpowers/specs/2026-11-30-claude-check-on-open-design.md`. For freshness, a check now
  starts when the dashboard opens (same spec; prepared, not released).
```

In `docs/superpowers/specs/2026-11-16-claude-automatic-checks-opt-in-design.md`, replace

```markdown
| popover or Settings opened | no run | no run | no run |
```

with

```markdown
| popover or Settings opened | no run | no run | no run |

*Superseded in part, 2026-11-30:* with automatic checks on and Claude shown, the dashboard opening
starts a run under the 5-minute floor (`2026-11-30-claude-check-on-open-design.md`). Opening
Settings still starts none.
```

In `docs/superpowers/specs/2026-11-12-claude-usage-probe-cadence-design.md`, replace

```markdown
that opening the dashboard, waking the Mac or regaining a connection starts no run all stay.
```

with

```markdown
that opening the dashboard, waking the Mac or regaining a connection starts no run all stay
(*superseded 2026-11-30 for the dashboard:* `2026-11-30-claude-check-on-open-design.md`).
```

In `docs/superpowers/specs/2026-11-03-claude-usage-report-source-design.md`, replace

```markdown
  from a negative age; opening the dashboard, waking, and regaining a connection start none
```

with

```markdown
  from a negative age; opening the dashboard, waking, and regaining a connection start none
  (*superseded 2026-11-30 for the dashboard:* `2026-11-30-claude-check-on-open-design.md`)
```

- [ ] **Step 6: Check the documentation contracts**

Run:

```bash
git diff -U0 -- README.md | /usr/bin/grep '^+' | /usr/bin/grep -c -e '0\.3\.1[0-9]'
git diff -- docs/STATUS.md | /usr/bin/grep '^+' | /usr/bin/grep -c -e 'releases/tag/' -e 'report 0\.3\.'
/usr/bin/grep -c -e 'every 15 minutes' -e 'after 15 minutes without a run' -e 'periodic run' docs/providers/claude.md docs/privacy.md
bash scripts/tests/notarize-app-tests.sh 2>&1 | tail -n 1
```

Expected: `0`, `0`, then `docs/providers/claude.md:1` and `docs/privacy.md:1`, then `notarize-app shell contracts passed`. The two remaining matches are the sentences that say the released version runs every 15 minutes. That script uses fake tools throughout; it signs, notarizes and launches nothing.

- [ ] **Step 7: Commit**

```bash
git add README.md docs/HANDOFF.md docs/STATUS.md docs/privacy.md docs/providers/claude.md \
  docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md \
  docs/superpowers/specs/2026-11-16-claude-automatic-checks-opt-in-design.md \
  docs/superpowers/specs/2026-11-12-claude-usage-probe-cadence-design.md \
  docs/superpowers/specs/2026-11-03-claude-usage-report-source-design.md
git commit -m "docs: record the Claude check when the dashboard opens" \
  -m "README, the Claude provider document, the privacy document, HANDOFF and a STATUS entry describe the open-triggered run as prepared, not released: under the automatic-checks opt-in, at most once in five minutes, dropped when refused. The provider and privacy documents no longer describe the 15-minute run and the automatic retry that were removed earlier on 2026-11-30. The get_usage backlog line stays open with a note that the user spikes it by hand. Three earlier specs carry a dated note where this change supersedes them." \
  -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Verification

**Files:** none changed.

**Interfaces:** consumes the branch after Task 5; produces logs and a list for the user.

- [ ] **Step 1: Run the full project gate**

Run:

```bash
bash -c 'command -v rg' || { echo "no rg on PATH: the search guard cannot run; stop and ask"; exit 1; }
make test > "${TMPDIR:-/tmp}/needlbar-open-make-test.log" 2>&1; echo "make exit $?"
tail -n 1 "${TMPDIR:-/tmp}/needlbar-open-make-test.log"
/usr/bin/grep -c '✘' "${TMPDIR:-/tmp}/needlbar-open-make-test.log"
```

Expected: a path to `rg`; `make exit 0`; the last line `notarize-app shell contracts passed`; a count of `0`. The run takes well over ten minutes; give it a timeout of at least thirty. It includes the Rust tests, the whole Swift suite, the widget search guard, `package-test` and `notarize-test`, which are script tests with fake tools. It does not run `make package` or `make smoke`, and this plan runs neither. If `cancelledWaiterDoesNotCancelSharedAnalyticsTask` is the only failure, run `make swift-test SWIFT_TEST_FILTER=cancelledWaiterDoesNotCancelSharedAnalyticsTask` once: it is a timing test outside this change that has failed once before in a whole-suite run. If it passes alone, run `make test` again and report both runs.

- [ ] **Step 2: Run the acceptance build's tests**

Run:

```bash
make acceptance-test > "${TMPDIR:-/tmp}/needlbar-open-acceptance.log" 2>&1; echo "acceptance exit $?"
/usr/bin/grep -E 'error:|✘|Test run with' "${TMPDIR:-/tmp}/needlbar-open-acceptance.log"
```

Expected: `acceptance exit 0` and `✔ Test run with 10 tests in 1 suite passed`. No acceptance code changed; this run shows that `AppDelegate.swift` and `MenuBarController.swift` still compile in the build where the acceptance branch exists, and that branch still builds the controller without the new callback.

- [ ] **Step 3: Check that nothing outside the plan changed**

Run:

```bash
git status --short
git diff --stat 6ab8d4c -- WidgetExtension crates Sources/CNeedlbar Sources/NeedlbarWidgetSupport \
  Sources/Needlbar/Acceptance Tests/NeedlbarTests/AcceptanceFixtureTests.swift | tail -n 1
git diff --stat 6ab8d4c -- Sources | tail -n 1
/usr/bin/grep -rn -F '.dashboardOpened()' Sources
/usr/bin/grep -rn -F 'popoverOpened()' Sources
/usr/bin/grep -n -F 'static let currentVersion = 1' Sources/Needlbar/App/ClaudeUsageOnboarding.swift
ls dist 2>/dev/null; echo "dist exit $?"
```

Expected: `git status` shows no modified tracked file, only untracked paths that were there before Task 1, if any; the first `git diff --stat` prints nothing (no widget, Rust, bridge-header or acceptance change); the second prints `7 files changed, 33 insertions(+), 6 deletions(-)`; the first `grep` prints one line, in `Sources/Needlbar/App/AppDelegate.swift`; the second prints three lines, the unchanged call in `AppDelegate.swift` and the definition and one comment in `RefreshCoordinator.swift`; the third prints line 9; `dist exit 1` or `dist exit 2` (no `dist/` folder, because nothing was packaged). If `dist/` exists, it predates this plan: tell the user and do not open it.

- [ ] **Step 4: Report, and hand the user the manual checks**

Report the exact diff (`git log --oneline 6ab8d4c..HEAD` and `git diff --stat 6ab8d4c`) and the outputs of Steps 1 to 3. Nothing was installed. Installing a build to try this needs the user's separate request; after installing, the old widget process must be stopped by its process ID before judging the widget (STATUS, 2026-11-13), and after any packaging the repository copy must be unregistered and `dist/` deleted (AGENTS.md).

Manual checks for the user, on an installed build of this branch. The user runs the log command in Terminal; it prints Needlbar's own diagnostic lines, which hold a trigger name, an outcome and times, and no account detail:

```bash
/usr/bin/log stream --predicate 'subsystem == "com.taejunoh.needlbar" AND category == "QuotaRefreshDiagnostic"'
```

1. **An open starts one run.** With **Check Claude quota automatically** on, wait until more than five minutes have passed since the last Claude check, then click the menu bar item. Within seconds the log shows one line with `trigger=dashboardOpened phase=started`, and a few seconds later one with `phase=completed outcome=success`. The Claude row, Fable included, changes in place to a current figure while the dashboard stays open.
2. **Reopening inside five minutes starts none.** Close the dashboard and open it again within five minutes: no new line. The click that closes it prints no line either.
3. **A widget tap counts.** More than five minutes after the last check, tap the Overview widget: the dashboard opens and the log shows one `trigger=dashboardOpened` run.
4. **Off means off.** Turn **Check Claude quota automatically** off and open the dashboard several times over more than five minutes: no line. The row says "Automatic checks are off." and **Check now** prints a line with `trigger=manual`.
5. **During a check.** Click **Check now** and, while it runs, close and reopen the dashboard: no second run starts, and that check's result lands in the open row.
6. **A dashboard left open.** Leave it open for ten minutes: no line. There is no timer.
7. **The copy.** In Settings the caption under the toggle reads "Runs /usage in your Claude Code when Needlbar starts, when you open the dashboard and after a limit resets. Off: only when you click Check now." and wraps onto further lines without being cut off. The first-run window shows only before it has been answered, so on a Mac that answered it the new body is covered by its test alone.
8. **Claude hidden.** With the toggle on, hide Claude from both the menu bar and the dashboard: the caption says "Paused while Claude is hidden." and opening the dashboard prints no line.

Separately, and not part of this change: the timing in the spec's appendix ("Manual `get_usage` timing") is the user's to run by hand. The roadmap backlog line stays open until those numbers are read.

---

## Self-Review

**Spec coverage.**

| Spec | Where |
|---|---|
| §2 a check on open, under the existing setting | Tasks 1 to 3 |
| §2 floor five minutes, backoff applies | Task 1 (`anOpenStartsWhenTheFloorHasPassed`, `anOpenDuringBackoffIsDroppedAndNothingFollowsTheBackoff`); Task 2 (`openingTheDashboardStartsOneRunAfterTheFloor`, `anOpenDuringBackoffStartsNoRunAndNoneWhenItEnds`) |
| §2 dropped, never queued | Task 1 (`aRefusedOpenIsDroppedAndNeverBecomesDue`, `anOpenDuringARunInFlightIsDropped`); Task 2 (`anOpenInsideTheFloorStartsNoRunThenOrLater`, `anOpenWhileARunIsInFlightIsDroppedAndNoRunFollowsIt`) |
| §2 no `get_usage` swap | No task changes the probe or the parser; Task 5 notes the backlog line; Task 6 Step 3 shows no Rust change |
| §2 still opt-in, no timed run | Task 2 (`withAutomaticRunsOffOpeningTheDashboardStartsNothing`, the 60-tick waits) |
| §3 the click route and the link route | Task 3 (`aClickThatPresentsTheDashboardReportsOneOpenAndTheClosingClickNone`, `theOverviewLinkReportsAnOpenAndClosingThroughItReportsNone`) |
| §3 the closing click, no anchor, failed `present` | Task 3 (the same two tests, `noOpenIsReportedWithoutAnAnchor`, `noOpenIsReportedWhenPresentationFails`) |
| §3 the panel staying open, Settings, Analytics, wake, connection | No code path raises the event: the one call is at the end of `showPanel`. Task 6 Step 3 shows the single caller; manual check 6. `wakeAndConnectivityNeverStartARunEvenWithOneOverdue` is unchanged |
| §3 no provider popover | Nothing to do; `showPanel` still returns for other modules |
| §4 the trigger name and the exhaustive switch | Task 1 |
| §4 `onOverviewShown` and the wiring | Task 3 (`productionReportsADashboardOpenOnlyFromThePanelBeingShown`) |
| §4 `dashboardOpened()`; not running; no repository | Task 2 (`anOpenBeforeStartDoesNothing`, `withoutAClaudeRepositoryAnOpenDoesNothing`) |
| §4 `popoverOpened()` unchanged | `openingThePopoverAloneNeverStartsARunEvenWithOneOverdue` is not edited; Task 2's first test shows an open reaches Claude only |
| §5 starts; 300 allowed, 299 not; floor from any start | Task 1 (`anOpenStartsWhenTheFloorHasPassed`, `theFloorCountsFromAnyStartIncludingAManualOne`) |
| §5 `pendingTrigger` bypassed; a pending trigger left alone | Task 1 (`aRefusedOpenLeavesAPendingTriggerAlone`) |
| §5 a pending trigger when an open starts | Task 1 (`anAllowedOpenStartsWhileAnotherTriggerIsPendingAndItsStartClearsThatOne`) |
| §5 a failed open-triggered run counts | Task 1 (`aFailedOpenRunCountsTowardBackoff`); Task 2 (`anOpenDuringBackoffStartsNoRunAndNoneWhenItEnds`) |
| §5 `dueTrigger` unchanged | No task edits it; `aPassedResetIsNotDueAfterAnOpenRunThatStartedAfterIt` |
| §6 off; hidden; Turn on from the panel | Task 2 (`withAutomaticRunsOffOpeningTheDashboardStartsNothing`, `afterAutomaticRunsAreTurnedOffAnOpenStartsNothing`); the existing `automaticResumed` tests, unchanged |
| §7 every row of the table | Task 2: floor after startup (`anOpenInsideTheFloorStartsNoRunThenOrLater`), after the floor (`openingTheDashboardStartsOneRunAfterTheFloor`), in flight (`anOpenWhileARunIsInFlightIsDroppedAndNoRunFollowsIt`), Check now joining (`checkNowJoinsAnOpenTriggeredRunInFlight`), reset (`anOpenAfterAPassedResetReplacesTheResetRun`), backoff. Task 1: open after a manual start (`theFloorCountsFromAnyStartIncludingAManualOne`). "Check now within five minutes after an open-triggered run" is the existing `manualRefreshSkipsTheIntervalAndBackoff`; "a `windowReset` run, then an open within five minutes" is the floor rule with another starter |
| §7 no progress indicator; freshness unchanged | No task adds or changes either |
| §8 the log line; nothing else logged | No code: the reporter prints the raw value. Manual checks 1 to 4 |
| §9 the two strings; unchanged strings; version stays 1 | Task 4 |
| §9 the caption wraps | Manual check 7 (Decisions 9) |
| §10 policy | Recorded in Task 5 (README terms section, HANDOFF, STATUS) |
| §11 trade-offs | Recorded in Task 5; manual checks 2, 5 and 6 |
| §12 schedule tests | Task 1 |
| §12 coordinator tests | Task 2 |
| §12 controller tests | Task 3 |
| §12 copy tests | Task 4 |
| §12 not automated | Task 6 Step 4 |
| §13 documentation | Task 5 |
| §14 widget tap counts; the user tells Support | Task 3 (the link test); manual check 3; Task 5 records that telling Support is the user's own follow-up |
| Appendix | Not run by any task; Task 5 points to it from the roadmap, HANDOFF and STATUS |

**Where this plan differs from the spec's wording.**

- §12 lists "the same with the flag false because Claude is hidden" as a second coordinator test. The coordinator has one flag for both, so the test turns that flag off during a session instead (Decisions 6).
- §12 names six schedule tests and eight coordinator tests. The plan has nine and ten: it adds `theFloorCountsFromAnyStartIncludingAManualOne`, `anAllowedOpenStartsWhileAnotherTriggerIsPendingAndItsStartClearsThatOne` and `aPassedResetIsNotDueAfterAnOpenRunThatStartedAfterIt` for rules §5 and §7 state, and `afterAutomaticRunsAreTurnedOffAnOpenStartsNothing` and `anOpenBeforeStartDoesNothing`.
- §12 lists six separate controller cases. The plan covers them in four tests, and adds a source test for the production wiring, which §12 does not mention (Decisions 7).
- §9 says "the plan checks that it wraps". No automated check is written; it is manual check 7 (Decisions 9).
- §13 says the provider document's **When** bullet, **After failures** bullet and the paragraph under the table are out of date. So are the last row of the table and the plan-usage paragraph, and Task 5 corrects those too (Decisions 10).
- §13 says the list of triggers expected in the unified log gains `dashboardOpened`. That list is a dated paragraph naming triggers that no longer exist; the current list is written into the new HANDOFF section instead (Decisions 11).
- §13 asks README to drop "Opening the dashboard alone starts none". The plan also updates the two places in "Claude Code and Anthropic's terms" that list when `/usage` runs, and the plan-usage sentence that lists what the next run can be.

**Placeholders.** None: every step has its full code, text and command.

**Names and types.** `QuotaRefreshTrigger.dashboardOpened`, `ClaudeUsageProbeSchedule.request(_:now:inFlight:)`, `RefreshCoordinator.dashboardOpened()`, `MenuBarController.onOverviewShown` and the `onOverviewShown:` argument of both initializers and of the test helper, `ClaudeAutomaticChecksCopy.settingsCaption` and `ClaudeUsageOnboardingCopy.body` are spelled the same in every task that defines or uses them. The trigger and the coordinator method share the name `dashboardOpened`; the source test tells them apart by the call form `.dashboardOpened()`.
