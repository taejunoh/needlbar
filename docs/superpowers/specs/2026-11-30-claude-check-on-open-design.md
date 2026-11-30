# Check Claude quota when the dashboard opens

**Date:** 2026-11-30

**Status:** Draft for the user's review. Approval authorizes an implementation plan only.
Implementation, merge, installation, tag and release each still need the user's separate request.

**Scope:** with automatic Claude checks turned on, showing the dashboard (the Overview panel that
opens from the menu bar) starts one `/usage` run, at most once every five minutes and never during
the backoff after a failed automatic run. A request that is refused is dropped, not queued, so no
run ever starts later without the dashboard being opened again. With automatic checks off, or
Claude hidden, nothing changes: a run starts only on **Check now**. The Settings caption and the
first-run window say when checks run, so both change. The command, its limits, the parser, the
freshness windows, the labels, the widget, the status-line source, Codex and Cursor are unchanged.
This spec supersedes the "popover" half of the row "popover or Settings opened: no run" in §3 of
`2026-11-16-claude-automatic-checks-opt-in-design.md`, and the statements that opening the
dashboard starts no run in `2026-11-12-claude-usage-probe-cadence-design.md:107` and
`2026-11-03-claude-usage-report-source-design.md:296`. The backlog item "try Claude Code's
`get_usage` control request" is not done here; the appendix gives the manual timing that decides
whether to revisit it.

## 1. Problem

- **The observed case (user, 2026-11-30).** Needlbar showed Fable at 34% remaining, checked 14:50.
  About an hour later claude.ai showed 25%. No run had started in between: the timed 15-minute
  run was removed that day (STATUS, 2026-11-30), so with automatic checks on the only automatic
  runs are at app start, on turning checks on or showing Claude again, and after a shown reset
  (`ClaudeUsageProbeSchedule.swift:3-7`).
- **The figure was labelled, not fresh.** After 20 minutes the row says **Last known** with the
  checked time, so nothing was shown as current that was not. The gap is that looking at Needlbar
  does not bring a newer figure; the user has to click **Check now** each time.
- **Opening the dashboard starts no Claude run today.** `MenuBarController.activate` calls
  `onModuleActivated` (`MenuBarController.swift:357-358`), which `AppDelegate.swift:287-289` wires
  to `RefreshCoordinator.popoverOpened()`. That reads the status-line cache and refreshes Codex and
  Cursor (`RefreshCoordinator.swift:245-255`) and never reaches `requestClaudeUsageProbe`. The test
  `openingThePopoverAloneNeverStartsARunEvenWithOneOverdue`
  (`ClaudeUsageProbeCoordinatorTests.swift:23-41`) pins this.
- **Fable has no other source.** The status-line data Claude Code hands to the bridge carries the
  five-hour and seven-day windows only (static read of Claude Code 2.1.329, the `rate_limits` block
  of the status-line input). Only `/usage` fills the Fable line (`docs/providers/claude.md`, "Plan
  usage not reported"), so only a run can refresh it.
- **A faster run would not have helped.** `get_usage` and `/usage` read the same data through the
  same fetch in Claude Code (static read, 2.1.329). The 34% was old because no run happened, not
  because a run was slow. What decides freshness is when runs start.

## 2. Decisions (user, 2026-11-30)

- **Add the check on open now.** When the dashboard opens, Needlbar starts a Claude check, under
  the existing **Check Claude quota automatically** setting. It is not a new setting.
- **Floor and backoff.** The existing five-minute floor (`ClaudeUsageProbeSchedule.minimumInterval`)
  and the existing backoff after a failed automatic run both apply. The floor stays five minutes.
- **Dropped, never queued.** An open that is refused, for the floor, the backoff or a run in
  flight, starts nothing then and nothing later.
- **No `get_usage` swap now.** The source stays `claude -p /usage` and its documented
  `usage_report`. The user runs the timing in the appendix by hand, once, and the swap is
  reconsidered with those numbers.
- **Still opt-in, still no timed run.** Automatic checks stay off by default. Nothing in this
  change starts a run on a clock.

## 3. What counts as an open

One event: **the dashboard panel has been presented**. It is reported from
`MenuBarController.showPanel`, after `panelPresenter.present(…)` returns true
(`MenuBarController.swift:446-449`). Two routes reach it:

- a click on the menu bar item (`activate`, `MenuBarController.swift:357-371`);
- the `needlbar://overview` link (`AppDelegate.swift:351-357`, `OverviewDeepLink` at `:568-583`),
  which is what a tap on the widget opens (`WidgetExtension/NeedlbarOverviewWidget.swift:97`).

These do not count:

- **The click that closes the panel.** `activate` calls `onModuleActivated` before it checks
  whether the panel is shown (`MenuBarController.swift:358-363`), so the existing callback fires on
  the closing click too. That is why the new event is not hung on `onModuleActivated` or on
  `popoverOpened()`: a run must not start because the user closed the panel.
- **An open that shows nothing.** No anchor (`MenuBarController.swift:386-389`) or a failed
  `present` (`:446-449`).
- **The panel staying open.** Model updates, resizing, expanding quota details, and a reset passing
  while it is shown raise no open event. A panel left open for an hour gets no run from this
  change; **Check now** is in the row.
- **Settings and Analytics.** Opening Settings, from the panel's **Settings** button
  (`MenuBarController.swift:557-560`) or otherwise, starts no run, as today. Settings is where
  checks are configured and it has its own **Check now**; the route from the panel has just raised
  an open event anyway. The Analytics window shows usage, not quota.
- **Any provider popover.** None is reachable in production: `reconcile` wires the one menu bar
  item to `.overview` only (`MenuBarController.swift:351-354`), `showPanel` returns for any other
  module (`:382`), and nothing in `Sources` constructs `ProviderPopoverView`. If a per-provider
  panel is ever added, whether it counts is a new decision.
- **Wake, regained connection, a widget timeline reload, a notification.** Unchanged: none starts
  a run.

## 4. The trigger and where it enters

- **Name.** A new case `QuotaRefreshTrigger.dashboardOpened`
  (`QuotaRefreshActivity.swift:50-56`), raw value `dashboardOpened`. The existing `.popover` is not
  reused: it is the Codex and Cursor trigger, it means "the menu bar item was clicked" and fires on
  the closing click, and one name for both would make the log unable to tell them apart.
- **Menu bar controller.** `MenuBarController` gains a callback `onOverviewShown: @MainActor () ->
  Void`, default empty, called once per successful presentation at the point named in §3.
  `onModuleActivated` keeps its meaning and its one call site.
- **App.** `AppDelegate` wires it beside `onModuleActivated` (`AppDelegate.swift:287-289`):
  `onOverviewShown: { Task { await refreshCoordinator.dashboardOpened() } }`. Every other place
  that builds a `MenuBarController` keeps the empty default.
- **Coordinator.** `RefreshCoordinator` gains `public func dashboardOpened()` beside
  `popoverOpened()` (`RefreshCoordinator.swift:245`). Its whole body is
  `requestClaudeUsageProbe(trigger: .dashboardOpened)`. That function already returns when the
  coordinator is not running or has no Claude repository (`:525-529`), which covers a launch with
  `NEEDLBAR_DISABLE_CLAUDE_USAGE_PROBE=1`. `popoverOpened()` is unchanged, and still starts no
  Claude run.
- **The exhaustive switch.** `backgroundRequestIsDue` (`RefreshCoordinator.swift:430-440`) lists
  every trigger; the new case joins the arm that returns true. `dashboardOpened` is never passed to
  `requestQuotaRefresh`, so the Codex and Cursor path cannot see it.

## 5. The schedule rule

`ClaudeUsageProbeSchedule.request` (`ClaudeUsageProbeSchedule.swift:42-57`) decides. For
`dashboardOpened` it answers **start** or **nothing**, and leaves no state behind when it refuses:

```swift
guard !inFlight, automaticRunIsAllowed(now: now) else {
    // An open is answered now or not at all. Queued, it would start later with
    // nobody looking, which is a timed run.
    if trigger == .dashboardOpened { return .none }
    if trigger != .automaticResumed || lastStartedAt == nil {
        pendingTrigger = pendingTrigger ?? trigger
    }
    return .none
}
return .start
```

- **Starts** when automatic runs are enabled, no run is in flight, the floor has passed and no
  backoff is active. The coordinator then calls `beginClaudeUsageProbe(trigger: .dashboardOpened)`,
  which records the start (`RefreshCoordinator.swift:549-555`).
- **The floor is measured from `lastStartedAt`:** the moment the most recent run *started*,
  whatever started it, **Check now** included, and whether or not it succeeded
  (`ClaudeUsageProbeSchedule.swift:69-72, 91-103`). It is not measured from the last success, from
  the reading's checked time, or from a status-line reading. Exactly 300 seconds is allowed; 299 is
  not. A negative age (clock set back) does not block, as today. `lastStartedAt` lives in memory
  and a new schedule is made by `start()` (`RefreshCoordinator.swift:196`), so after a relaunch the
  startup run sets it.
- **Dropped, and how `pendingTrigger` is bypassed.** `pendingTrigger` is read in two places: the
  once-a-minute `dueTrigger` (`ClaudeUsageProbeSchedule.swift:60-67`) and the end of every run
  (`RefreshCoordinator.swift:584-588`). A refused open returns before the line that sets it, so
  neither place can ever start an open. The invariant is `pendingTrigger != .dashboardOpened`,
  always. A refused open also leaves an already pending trigger untouched.
- **A pending trigger when an open starts.** If another trigger is pending and the open is allowed,
  the run starts as `dashboardOpened` and `recordStart` clears the pending one, as it does for any
  run today. One run serves both.
- **Backoff.** A failed open-triggered run is an automatic failure: it counts toward the 5, 10, 20,
  30-minute backoff (`recordFailure`, `:84-89`), and opens during the backoff are dropped. Any
  success, including a manual one, clears the backoff, as today. So opening the dashboard
  repeatedly while Claude Code is signed out or missing gives one run, then at most one per
  backoff step.
- **`dueTrigger` is unchanged.** It still returns only a pending trigger or `windowReset`.

## 6. When automatic checks are off, or Claude is hidden

- **Off.** `request` returns nothing for every trigger but `manual` while automatic runs are
  disabled (`ClaudeUsageProbeSchedule.swift:45`), so an open starts nothing and leaves nothing
  pending. The row still says "Automatic checks are off." with **Turn on** and **Check now**.
- **Claude hidden.** The coordinator's flag is the setting *and* Claude being shown on the menu bar
  or the dashboard (`ClaudeAutomaticRunsRelay.swift:49`). Hidden from both, an open starts nothing.
  Shown on the menu bar but removed from the dashboard, an open does start a run, and the menu bar
  figure is what benefits.
- **Turn on from the panel.** The panel is already open, so there is no open event; the existing
  `automaticResumed` request runs, under the same floor (`RefreshCoordinator.swift:265-271`).

## 7. With the other triggers

| Situation | Result |
|---|---|
| Open within 5 minutes of the startup run | Dropped. The reading is at most 5 minutes old and current |
| Open more than 5 minutes after the last run started | One run, trigger `dashboardOpened` |
| Open while any run is in flight | Dropped. That run's reading lands in the open panel |
| **Check now** while an open-triggered run is in flight | Joins it, as today |
| **Check now** within 5 minutes after an open-triggered run | Runs. Manual skips the floor and the backoff, as today |
| Open within 5 minutes after **Check now** | Dropped |
| A shown reset has passed and the tick has not run yet; then an open | The open starts the run. No `windowReset` run follows, because the last start is now after the reset (`ClaudeUsageProbeSchedule.swift:63-65`) |
| A `windowReset` run, then an open within 5 minutes | Dropped |
| Open during backoff | Dropped. No run when the backoff ends |
| Open, close, open again inside 5 minutes | One run at most |

Freshness is unchanged: a reading is current for 20 minutes and then **Last known**. No progress
indicator is added. The row shows what it showed until the run ends, usually 5 to 9 seconds, then
updates in place, as it does for **Check now**. A status-line reading that is newer for Session and
Weekly does not stop the run, because Fable comes only from `/usage`.

## 8. Diagnostics

The existing attempt line of the `QuotaRefreshDiagnostic` category prints the trigger's raw value
(`QuotaRefreshDiagnosticsReporter.swift:45`), so an open-triggered run reads
`trigger=dashboardOpened`. Nothing else is added: no line for a dropped open, no count of opens, no
new field. With automatic checks on, a Developer ID build's log should then show for Claude only
`startup`, `manual`, `windowReset`, `automaticResumed` and `dashboardOpened`, automatic starts at
least five minutes apart, and no `dashboardOpened` line without a dashboard open just before it.
With automatic checks off it should show `manual` only.

## 9. Copy

Both strings list when checks run, so both gain the open. Nothing else in the two views changes.

- **Settings caption** (`ClaudeAutomaticChecksCopy.swift:9-10`), from "Runs /usage in your Claude
  Code when Needlbar starts and after a limit resets. Off: only when you click Check now." to:

  > Runs /usage in your Claude Code when Needlbar starts, when you open the dashboard and after a limit resets. Off: only when you click Check now.

- **First-run window body** (`ClaudeUsageOnboarding.swift:23-25`), to:

  > Needlbar can run /usage in the Claude Code you installed, under your own sign-in: when Needlbar starts, when you open the dashboard and after a limit resets. Needlbar does not read your Claude sign-in. If you leave this off, it runs only when you click Check now. You can change this in Settings.

- **Unchanged:** the toggle title, "Paused while Claude is hidden.", "Automatic checks are off.",
  **Turn on**, **Check now**, the window title and buttons. The first-run body is a wrapping label
  (`ClaudeUsageOnboardingWindowController.swift:52-53`). The Settings caption is a SwiftUI `Text`
  with no line limit (`SettingsView.swift:363-365`); the plan checks that it wraps at the pane's
  width, since the line grows by 29 characters.
- **The question is not asked again.** `ClaudeUsageOnboarding.currentVersion` stays 1. The only
  released wording, v0.3.15, asked about more runs than this ("when Needlbar starts, about every 15
  minutes while it is running, when a limit resets, and sooner after a failed check"); the narrower
  wording of 2026-11-30 has not been released.

## 10. Policy

- **What Anthropic has said.** Support quoted Consumer Terms §3 ("automated or non-human means")
  and gave no ruling and no accepted frequency (STATUS, 2026-11-30). The user's reply of the same
  day asks the team that handles the terms three questions, one of them about the event-driven
  runs. That answer is pending.
- **How this run reads against it.** It follows a person opening the panel, happens at most once in
  five minutes, and is on only if the user turned automatic checks on. It is closer to a click than
  the two automatic runs that already exist (app start, a shown reset), which follow no gesture.
  That is a reading, not a ruling: it is still a run the user did not ask for by name.
- **If Anthropic objects.** The §11 fallback of `2026-11-03-claude-usage-report-source-design.md`
  (no run without a click on **Check now**) removes this trigger together with the other automatic
  ones. It sits behind the same single switch so that this stays one change.
- **Dropping instead of queueing is part of the policy position,** not only a scheduling detail: a
  queued open would start minutes later with nobody looking.

## 11. Accepted trade-offs

- **The menu bar figure is still old until the dashboard is opened.** This change refreshes on
  looking at the panel, not on glancing at the bar. The figure stays dimmed as last known.
- **The first seconds show the old figure.** A run takes about 5 to 9 seconds; the row changes in
  place when it ends.
- **An open inside the floor shows a reading up to five minutes old,** and nothing fetches a newer
  one unless the user clicks **Check now**.
- **Every open-triggered run is a full `/usage` run.** It makes Claude Code scan the last seven
  days of transcripts, and on one Mac a run used about 5 seconds of CPU and 454 MB at peak
  (2026-11-05). The appendix measures whether `get_usage` would make this lighter.
- **More runs than today, bounded by use.** At most 12 an hour if the dashboard were opened every
  five minutes; in ordinary use a handful a day.
- **The link route can be opened by another program.** `needlbar://overview` is a URL, so a script
  could open the dashboard and so cause a run, at most one in five minutes and only with automatic
  checks on. Counting it keeps a tap on the widget working like a click on the bar. *Review point:*
  the alternative is to count the menu bar click only.
- **A long-open panel is not refreshed.** See §3.
- **The floor counts failed and manual starts.** After a failed **Check now**, an open within five
  minutes is dropped.
- **`popoverOpened()` still fires on the closing click** for Codex, Cursor and the status-line
  read. That is existing behaviour and is left alone.

## 12. Testing

**New, schedule** (`ClaudeUsageProbeScheduleTests.swift`).

- `anOpenStartsWhenTheFloorHasPassed`: enabled, last start at 0; `request(.dashboardOpened)` at
  300 s is `.start`, at 299 s is `.none`.
- `aRefusedOpenIsDroppedAndNeverBecomesDue`: refused at 60 s; `pendingTrigger == nil`;
  `dueTrigger(resetTimes: [], …)` is nil at 300 s, 301 s and hours later.
- `anOpenDuringARunInFlightIsDropped`: `inFlight: true` gives `.none` and no pending trigger, with
  and without an earlier start.
- `anOpenDuringBackoffIsDroppedAndNothingFollowsTheBackoff`: after two failed automatic runs the
  backoff is ten minutes; an open after the floor has passed and inside the backoff is `.none`,
  and `dueTrigger` stays nil after the backoff ends.
- `aRefusedOpenLeavesAPendingTriggerAlone`: with `startup` pending, a refused open leaves
  `pendingTrigger == .startup`.
- `aFailedOpenRunCountsTowardBackoff`: `recordFailure(trigger: .dashboardOpened, …)` sets the
  five-minute backoff and the next failure ten.
- `whileOffEveryAutomaticTriggerIsRefusedAndNothingIsLeftPending` (`:180-190`): `.dashboardOpened`
  joins its list of triggers.

**New, coordinator** (`ClaudeUsageProbeCoordinatorTests.swift`).

- `openingTheDashboardStartsOneRunAfterTheFloor`: automatic on, startup run done, six minutes
  pass, `dashboardOpened()`; the probe is called a second time and the event's trigger is
  `.dashboardOpened`.
- **`anOpenInsideTheFloorStartsNoRunThenOrLater`**, the test that a refused open never fires
  later: startup run done, one minute passes, `dashboardOpened()`; the call count stays 1 after
  settling and after 60 further one-minute ticks. A second `dashboardOpened()` then starts run 2,
  which shows the first was dropped and not merely delayed.
- `anOpenWhileARunIsInFlightIsDroppedAndNoRunFollowsIt`: six minutes after startup a **Check now**
  run is held in flight; `dashboardOpened()`; the run is released; no further run at release
  (the end-of-run path, `RefreshCoordinator.swift:584-588`) nor over the next 60 ticks.
- `anOpenDuringBackoffStartsNoRunAndNoneWhenItEnds`: a failed startup run, a failed open-triggered
  run six minutes later (backoff now ten minutes), an open six minutes after that (floor passed,
  backoff active), then 60 minutes of ticks: two calls in all.
- `withAutomaticRunsOffOpeningTheDashboardStartsNothing`, and the same with the flag false because
  Claude is hidden: no call after the open or over many ticks.
- `anOpenAfterAPassedResetReplacesTheResetRun`: the clock passes a shown reset without waking the
  tick, `dashboardOpened()` starts run 2, and the next ticks start no `windowReset` run.
- `checkNowJoinsAnOpenTriggeredRunInFlight`.
- `withoutAClaudeRepositoryAnOpenDoesNothing`.

**Kept.** `openingThePopoverAloneNeverStartsARunEvenWithOneOverdue` (`:23-41`) stays as it is:
`popoverOpened()` still starts no Claude run.

**New, menu bar controller** (`MenuBarControllerTests.swift`). `onOverviewShown` is called once
when a click presents the panel; not on the click that closes it; once when the
`needlbar://overview` link presents it; not when no anchor resolves; not when `present` fails; and
again on a second presentation. `makeMenuBarController` (`:1121`) gains the parameter.

**Changed, copy.** `ClaudeAutomaticChecksSettingsTests.swift:16-17` and
`ClaudeUsageOnboardingTests.swift:31` expect the strings in §9. A test that `currentVersion` is 1
stays or is added.

**Not automated; to be seen on a real machine before any release claim.** With automatic checks
on: opening the dashboard more than five minutes after the last run gives one
`trigger=dashboardOpened` line and the row updates; opening again inside five minutes gives none;
a tap on the widget behaves the same; with automatic checks off the log shows `manual` only.

## 13. Documentation

- `README.md`, the quota paragraph: "Opening the dashboard alone starts none" becomes the rule in
  §5 (with automatic checks on, opening the dashboard starts a run at most once in five minutes; a
  refused open is dropped); the list of what brings new usage gains "opening the dashboard"; "a few
  runs a day" gains the bound from §11. No version string, per the README contract test.
- `docs/providers/claude.md`, the **When** bullet: add the open, the floor measured from the last
  start, and dropped-not-queued; remove "Opening the dashboard … do not themselves start a run" for
  the dashboard and keep it for waking and a regained connection. The same bullet, **After
  failures**, and the paragraph under the table still describe the 15-minute run and the automatic
  retry removed on 2026-11-30; correct them in the same edit.
- `docs/privacy.md`, "Network requests": add the open to the list of automatic starts. The list
  still names "backoff retries and every 15 minutes"; remove both. Nothing new is stored or sent.
- `docs/HANDOFF.md`: the "No timed Claude runs" paragraph and the list of triggers expected in the
  unified log gain `dashboardOpened`; add this change as prepared, not released, with the manual
  checks in §12 not yet seen; keep the pending Anthropic answer as the open item.
- `docs/STATUS.md`: a dated entry, prepared and not released, citing the 14:50 case.
- `docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md`, backlog: beside the `get_usage` line,
  note the decision not to swap now and that the manual timing in this spec's appendix is pending;
  add this change.
- `docs/superpowers/specs/2026-11-16-claude-automatic-checks-opt-in-design.md` §3,
  `2026-11-12-claude-usage-probe-cadence-design.md:107` and
  `2026-11-03-claude-usage-report-source-design.md:296`: a one-line note that this spec supersedes
  "opening the dashboard starts no run".
- `docs/releases/`: nothing; this is not released.

## 14. Settled points (user, 2026-11-30)

- **The link route** (§11): a widget tap counts as an open, as drafted, under the same opt-in,
  5-minute floor and drop rule. A script opening the link can also start a run; accepted.
- **Telling Anthropic.** The user will add a short follow-up to the pending Support thread naming
  this open-triggered run and asking for per-model weekly windows (Fable) in the status-line JSON.
  The user sends it; nothing in this change sends anything.

## Appendix: Manual `get_usage` timing (run by the user)

**Purpose.** Decide whether swapping `/usage` for Claude Code's `get_usage` control request is
worth a second code path. It would not make figures fresher (§1). It could make each run lighter,
which matters more once opens start runs.

**Who runs it.** The user, by hand, in Terminal. Needlbar, its tests and its agents never run it.

**What it costs.** No model tokens: `/usage` reported zero tokens and $0 when observed
(2026-11-03, 2026-11-20), and by a static read of Claude Code 2.1.329 the `get_usage` handler sends
no model request. That second point has not been observed; the `cost_usd` printed below checks it.
Each run does make Claude Code call claude.ai's usage endpoint under your sign-in, so the six runs
below are six such calls.

**What is and is not established.** From the 2.1.329 binary: the request shape, that
`--input-format stream-json` requires `-p` and `--output-format stream-json`, that the answer
appears to be written before the next input line is read, and that an answer inside 60 seconds of another comes
from Claude Code's saved copy without asking the endpoint. Not established, and what this run
shows: whether the request is answered without an `initialize` first, whether the process exits by
itself when its input ends, and how long either command takes. `get_usage` is undocumented and its
SDK method is named `usage_EXPERIMENTAL_MAY_CHANGE_DO_NOT_RELY_ON_THIS_API_YET`.

**1. Set up** (paste once; zsh or bash):

```sh
CLAUDE="$HOME/.local/bin/claude"   # or /opt/homebrew/bin/claude, /usr/local/bin/claude
mkdir -p "${TMPDIR:-/tmp}/needlbar-timing" && cd "${TMPDIR:-/tmp}/needlbar-timing"
"$CLAUDE" --version

needlbar_summarize() {
  perl -MTime::HiRes=time -MJSON::PP -ne '
    BEGIN { $| = 1; $t = time }
    my $e = sprintf("%6.2fs", time - $t);
    my $j = eval { decode_json($_) };
    if (ref $j ne "HASH") { print "$e (not a JSON object)\n"; next }
    my @out = ("type=" . ($j->{type} // "-"));
    push @out, "subtype=$j->{subtype}" if defined $j->{subtype} && !ref $j->{subtype};
    my $pct = sub { my $w = shift; ref $w eq "HASH" && defined $w->{utilization} ? $w->{utilization} : "null" };
    if (exists $j->{usage_report}) {
      my $rl = $j->{usage_report} ? $j->{usage_report}{rate_limits} : undef;
      my $rows = $rl ? $rl->{limits} : undef;
      push @out, "usage_report=" . (!$rl ? "rate_limits:null" : !$rows ? "limits:null" :
        join(",", map { ($_->{kind} // "?") . ":" . ($_->{percent} // "null") } @$rows));
    }
    if (($j->{type} // "") eq "result") {
      push @out, "cost_usd=" . ($j->{total_cost_usd} // "-"), "duration_ms=" . ($j->{duration_ms} // "-");
    }
    if (($j->{type} // "") eq "control_response" && ref $j->{response} eq "HASH") {
      my $r = $j->{response};
      push @out, "request_id=" . ($r->{request_id} // "-"), "reply=" . ($r->{subtype} // "-");
      push @out, "error=\"$r->{error}\"" if defined $r->{error} && !ref $r->{error};
      my $u = $r->{response};
      if (ref $u eq "HASH" && exists $u->{rate_limits_available}) {
        my $rl = $u->{rate_limits};
        push @out, "keys=" . join(",", sort keys %$u),
          "rate_limits_available=" . ($u->{rate_limits_available} ? "true" : "false"),
          "behaviors=" . (defined $u->{behaviors} ? "present" : "null"),
          "cost_usd=" . (ref $u->{session} eq "HASH" ? $u->{session}{total_cost_usd} // "-" : "-");
        push @out, !$rl ? "rate_limits=null" : (
          "five_hour=" . $pct->($rl->{five_hour}), "seven_day=" . $pct->($rl->{seven_day}),
          "model_scoped=" . (ref $rl->{model_scoped} eq "ARRAY"
            ? "[" . join(",", map { ($_->{display_name} // "?") . ":" . ($_->{utilization} // "null") } @{$rl->{model_scoped}}) . "]"
            : "absent"));
      }
    }
    print "$e @out\n";
    END { printf "%6.2fs (output ended)\n", time - $t }
  '
}
```

`needlbar_summarize` prints one line per line of Claude Code's output: the seconds since the
command started, the line's type, the usage percents with their window names, and the error
sentence if Claude Code refuses a request. It prints nothing else from the output, so no path,
account detail or session text reaches the screen. The percents are used percents.

**2. Run A, `/usage` as Needlbar runs it today** (the argv of
`crates/needlbar-quota/src/providers/claude_usage_probe.rs:22-32`, no input):

```sh
"$CLAUDE" -p /usage --no-session-persistence --strict-mcp-config \
  --settings '{"disableAllHooks":true}' --output-format stream-json --verbose \
  </dev/null | needlbar_summarize
```

**3. Wait 70 seconds, then run B, `get_usage` without the transcript scan:**

```sh
printf '%s\n' '{"type":"control_request","request_id":"needlbar-usage-1","request":{"subtype":"get_usage","skip_behaviors":true}}' \
  | "$CLAUDE" -p --input-format stream-json --output-format stream-json --verbose \
      --no-session-persistence --strict-mcp-config --settings '{"disableAllHooks":true}' \
  | needlbar_summarize
```

If nothing more is printed for 60 seconds and there is no `(output ended)` line, press Ctrl-C and
note that the process did not exit by itself.

**4. Only if B printed no `control_response` line, or one with `reply=error`: run C,** the same
with an `initialize` request first:

```sh
printf '%s\n' \
  '{"type":"control_request","request_id":"needlbar-init","request":{"subtype":"initialize"}}' \
  '{"type":"control_request","request_id":"needlbar-usage-1","request":{"subtype":"get_usage","skip_behaviors":true}}' \
  | "$CLAUDE" -p --input-format stream-json --output-format stream-json --verbose \
      --no-session-persistence --strict-mcp-config --settings '{"disableAllHooks":true}' \
  | needlbar_summarize
```

**5. Repeat** A and whichever of B or C worked, alternating, until each has run three times. Wait
at least 70 seconds between any two runs; a run inside 60 seconds of another is answered from the
saved copy and looks faster than it is. Another Claude Code session in use at the same time can
refresh that copy too; note it if one was running. Stop there: no more than six runs that reach
the endpoint.

**6. What to record and send back.** Paste the printed lines of every run as they are, with:

- the Claude Code version printed in step 1;
- for each A run: the seconds on the line that has `usage_report=` and on `(output ended)`;
- for each B or C run: the seconds on the `request_id=needlbar-usage-1` line and on
  `(output ended)`, whether C was needed, and whether Ctrl-C was needed;
- any text Claude Code printed to the terminal outside those lines, such as an error about a flag.

**How the result is read.** The swap is worth a design only if the answer arrives several seconds
sooner in B or C than in A on all three pairs, the process exits by itself, `five_hour`,
`seven_day` and the Fable entry of `model_scoped` match A's `session`, `weekly_all` and
`weekly_scoped` percents, and `cost_usd` is 0. Even then one known problem needs its own answer
first: by the static read, when Claude Code's fetch fails, `get_usage` can return its saved values
up to an hour old with nothing to mark them, where `usage_report` returns no rows.
