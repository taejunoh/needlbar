# Claude continuation handoff

**Checkpoint:** 2026-12-15, after the v0.3.17 release (build 20; see the 2026-12-15
`docs/STATUS.md` entries). It ships the design-review fixes (PR #92), the app icon and gauge glyph
(PR #93) and the brand page (PR #94). The checkpoint before it, 2026-12-10, was after the v0.3.16
release (build 19; `docs/superpowers/plans/2026-12-09-v0.3.16-release.md`), which shipped what
merged since v0.3.15 (PRs #63 to #86): no timed Claude runs, the last-known quota
kept across relaunches, a Gemini row from Antigravity, Cursor shown as Grok, the generic symbol
in place of the Claude logo, and the menu bar and install-location fixes. The
checkpoint of 2026-11-29 was after the v0.3.15 release, which shipped the Claude usage report
source, its `/usage` cadence and deadline, opt-in automatic Claude checks, the Fable percent on
the Overview widget and the plan usage unavailable state (see the 2026-11-29 `docs/STATUS.md`
entry). Earlier checkpoints: 2026-11-16, 2026-11-13, 2026-11-12, 2026-11-05 and 2026-11-02
(all for work that shipped in v0.3.15 or was dropped), and 2026-10-20 through 2026-10-30 for
v0.3.10 to v0.3.14.
This is a documentation handoff, not a new product approval or a claim of
fresh installation/runtime verification.

**In preparation (2026-12-16):** v0.3.18 build 21 is prepared and not released. The public release is
still v0.3.17. It carries the native panel behaviour (PR #100) and the dashboard and Settings
redesign (PRs #102 to #107). See the 2026-12-16 `docs/STATUS.md` entry for the version, the hand
checks done on the installed build `78c35f2` and the ones still open. Next step: `docs/RELEASING.md`,
step 2, once the preparation PR is merged.

**Install location (2026-12-09):** the canonical local install is `/Applications/Needlbar.app`.
It moved from `needlbar-runtime/latest/Needlbar.app` because Spotlight's Search Privacy list
excludes `~/Developer`, so an app under it is not indexed and the widget plug-in is not found
reliably. Backups still go to `needlbar-runtime/backups/`. After installing, the widget check
expects exactly one plug-in, at `/Applications/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex`.

**Current roadmap (2026-11-25):** [v0.3.15 roadmap](superpowers/plans/2026-11-25-v0.3.15-roadmap.md),
approved by the user, lists the steps to a public v0.3.15 and a backlog of work deliberately left
for later. The competitor checkpoint behind it is
[docs/research/2026-11-25-competitor-checkpoint.md](research/2026-11-25-competitor-checkpoint.md).

## Repository state

- Work from `main`. The 2026-10-20 handoff branch merged in PR #21, the
  v0.3.10 candidate in PR #22 and its public record in PR #23, the v0.3.11
  candidate in PR #30 and its public record in PR #31, the status-line maximum
  age in PR #32, the v0.3.12 candidate in PR #33 and its public record in
  PR #34, the Claude failure diagnostics in PR #35, the v0.3.13 candidate
  in PR #36 and its public record in PR #37, the Claude Keychain account match
  and background no-UI fix in PR #38, the v0.3.14 candidate in PR #39, the
  `macos-15` runner move in PR #40, and the v0.3.14 public record in PR #41.
  The Claude Keychain access action is in PR #42 and the v0.3.15 release
  candidate in PR #43. The v0.3.15 release preparation merged in PR #62, and v0.3.15
  was tagged at `39b9728`. The v0.3.16 release preparation merged in PR #88, and v0.3.16
  was tagged at `1e42b32`. The v0.3.17 release preparation merged in PR #95, and v0.3.17 was
  tagged at `ada4d61`. Do not assume other old branches have been merged.
- For an isolated continuation, clone `main` into a new directory and
  initialize submodules as part of the clone:

  ```bash
  git clone --recurse-submodules https://github.com/taejunoh/needlbar.git \
    needlbar-continuation
  ```

  Keep the existing primary checkout (stale `main` at `7ab113d`, with local
  notes) untouched. Do not pull, reset, stash, or clean it as part of handoff.
- The public release is v0.3.17, build 20, for macOS 14+ on Apple Silicon,
  published 2026-12-15. Its release and distribution checks are evidence
  recorded in `docs/STATUS.md`; they do not establish what is installed or
  running later. The Homebrew Cask (`taejunoh/homebrew-tap` commit `27b2a31`)
  points at v0.3.17. To release again, follow `docs/RELEASING.md`.
- Treat prior local runtime receipts in STATUS as private machine history.
  They are not part of this handoff and must not be copied into public docs.

## What v0.3.9 contains

The approved Claude refresh reliability increment shipped with source-aware
quota freshness, wake/connectivity recovery coordination, and safe local
attempt diagnostics. Open Claude/provider, Overview, dashboard, and Settings
surfaces age cached values without issuing additional provider requests. The
opt-in Claude Code status-line bridge reports only emitted five-hour and
seven-day quota windows; it does not poll while Claude Code is inactive or
provide Fable quota. One direct quota recovery was observed historically, but
there is no evidence of durable unattended recovery.

Credential renewal, Keychain repair, and cancellation/deadline bounds for a
blocked synchronous Keychain call are not implemented. Overnight/wake/network,
quota-reset, and sustained unattended acceptance remain unverified. The
status-line values are not Fable, and a status-line receipt is not proof of a
direct provider fetch. Keep these distinctions in any docs or claims.

## What v0.3.10 adds

v0.3.10 contains no new product features. The status-line helper registers
its signal forwarding before it spawns the original command, so a terminate
during startup no longer orphans that command. The git analytics runner's pipe
readers stop at the deadline even if a descendant leaves the process group
while holding the pipes. Build and test gates were hardened: a fail-closed
widget dependency check with pinned CI ripgrep, unstripped host build units
for macOS 27 release builds, locale-independent release contracts, and
load-robust process fixtures. Signals the helper does not forward can still
orphan the command, and an escaped git descendant is not itself killed.

## What v0.3.11 adds

v0.3.11 explains expired Claude Code access instead of a generic quota failure
(PR #28, copy made factual for desktop-app users in PR #29): the Claude
popover, Settings and dashboard show "Claude Code access on this Mac expired",
with a factual detail line in the popover and Settings, or once on the Fable
line while status-line windows are recent. The status-line helper restores
whole saved signal dispositions (PR #27); it runs one command per process, so
its observable behavior is unchanged. The rest is test reliability: the
`RefreshCoordinatorTests` lost wakeup (PR #24) and explicit, time-bounded test
waits (PR #25). Credential renewal is not implemented, and the explanation
adds no button, link, sign-in or other action.

## What v0.3.12 adds

v0.3.12 hides Claude Code status-line values received more than 24 hours ago
(PR #32; user decision 2026-10-22). On v0.3.11 Settings could show such a
value received weeks earlier as "Last known", because direct values are kept
only in memory and the saved status-line value was all that remained after a
restart. `ClaudeQuotaPresentationSelector` now treats such a window exactly
like a missing one, so the popover, Settings, dashboard, overview and menu bar
drop the value and its "Reported by Claude Code" / "Received locally" lines,
and the access-expired reason uses its normal slot. Exactly 24 hours is still
last known; future or non-finite receipt times keep the undated last-known
handling; direct values have no maximum age. The widget, JSON export and
alerts never read status-line data, and the cache file is not touched. The
2026-10-07 refresh-reliability and 2026-09-25 bridge designs carry dated
amendments. Direct last-known values are still lost on restart, and credential
renewal is not implemented.

## What v0.3.13 adds

v0.3.13 adds diagnostics only (PR #35; user decisions 2026-10-29); nothing
visible changes. The local `ClaudeQuotaFailureDiagnostic` event now carries
`code=`, the allowlisted Claude quota error code of the same attempt, and the
failures that were all logged as `otherFailure` are split into
`credentialStoreAmbiguous`, `credentialFormatUnrecognized`,
`usageEndpointServerError` and `usageResponseUnrecognized`. `otherFailure`
remains for an unreadable fallback file, transport failures and timeouts, an
unreadable body, HTTP 429 and other unexpected statuses, and an internal
bridge failure. The entry stays in the macOS unified log on this Mac and
carries no message, URL, header, body, token, path or HTTP status. Messages,
presentation, credential precedence, network requests and the C interface are
unchanged, and credential renewal is not implemented. The origin names in this
paragraph are retired in the prepared usage report source (see below); they
describe v0.3.13 only.

## What v0.3.14 adds

v0.3.14 fixes two ways the direct Claude quota update could stop working when
Claude Code saves its access in the login keychain (PR #38; user decisions
2026-10-30). When more than one `Claude Code-credentials` item exists, the
lookup first narrows to the item saved under the macOS login name and only
then applies the unchanged single-match rule; it still fails closed on
ambiguity. Background quota updates no longer show a macOS Keychain access
dialog: they disable the process-wide legacy-keychain interaction setting
around the read and restore it, user-initiated reads never change it, and the
Claude quota shows **Credential access unavailable** when access would need
confirmation. v0.3.14 has no in-app way to give that confirmation; its release
notes first named a button that no longer existed and were corrected on
2026-11-02. Nothing else visible changes, and credential renewal is not
implemented. Whether the dialog stays suppressed in the field is only what the
local observation in STATUS 2026-11-02 shows; no Keychain item was inspected.

## What v0.3.15 adds: Claude usage report source

*Released 2026-11-29 in v0.3.15* (STATUS, 2026-11-29). The items below marked prepared,
not released, shipped in it: the usage report source, the cadence and deadline, opt-in automatic
checks, the Fable percent on the widget and the plan usage unavailable state.

Design: `docs/superpowers/specs/2026-11-03-claude-usage-report-source-design.md`. Plan:
`docs/superpowers/plans/2026-11-03-claude-usage-report-source.md`. Needlbar no longer reads
Claude's Keychain item or credentials file and no longer calls the usage endpoint. It runs `/usage`
through the installed `claude` and reads `usage_report`, with the status line second and last-known
values third. **Allow Keychain access** and `requestClaudeKeychainAccess` are removed; that action
never shipped. Runs have their own slot and schedule in `RefreshCoordinator`, so Codex and Cursor
never wait for them, and the popover, wake and connectivity start none. A reading stays current
for 20 minutes, including on the widget's Claude row. The periodic run after 15 minutes without one
(user decision, 2026-11-03) was removed on 2026-11-30; see "No timed Claude runs" below.

The failure origins in that source are `claudeCliNotFound`, `usageReportNoUsage`,
`usageProbeTimedOut`, `usageProbeOutputTooLarge`, `usageProbeFailed`,
`usageReportRateLimited`, `usageReportFormatChanged` and `otherFailure`. Every origin
name the v0.3.13, v0.3.14 and 2026-10 sections below mention for the credential
lookup, credential format or usage endpoint is retired there; those sections are
history for the public v0.3.14.

The probe sends SIGKILL to its process group after any exit. That covers the group it
started; a process that moved to its own session or group is not covered. Claude runs on manual refresh and, only with
automatic checks on (see below), on app start, on turning checks on or showing Claude again, and
on a passed reset (the backoff retry and the 15-minute run were removed on 2026-11-30); waking or
regaining a connection starts none. In v0.3.15 a dashboard open started none; since
2026-11-30 it starts one under the 5-minute floor (see "Claude check when the
dashboard opens" below). If Codex is failing, each dashboard open
retries Codex; that retry starts no Claude run and no dialog.

**Cadence and deadline (2026-11-12, prepared, not released).** Design:
`docs/superpowers/specs/2026-11-12-claude-usage-probe-cadence-design.md`. Plan:
`docs/superpowers/plans/2026-11-12-claude-usage-probe-cadence.md`. A change in Claude Code's local
usage records no longer starts a run, and the run deadline is 60 seconds, up from 30. Claude Code
CLI 2.1.321 scans the last 7 days of transcripts on every `/usage` run; runs slowed to a median of
about 8.1 s and two were stopped at 30 seconds, while usage-record changes started a run every 5
minutes during use (STATUS, 2026-11-12). Automatic runs are now in practice 15 minutes apart, so a
reading can be about 17 minutes old before the next one lands, 2 minutes 59 seconds inside the
20-minute window. The `usageRecordsChanged` trigger no longer exists; Needlbar still reads the usage
records for tokens and cost. Revisit if runs approach 60 seconds, rather than raising the deadline
again, or if a later CLI version changes the cost. Not yet checked on a real machine: after
installation the unified log should show only the triggers `startup`, `manual`, `windowReset`,
`backoffRetry`, `periodic` and, since 2026-11-16, `automaticResumed`, automatic starts at least 15 minutes apart except after a reset or a
failure, and no `usageProbeTimedOut` with `durationMs` under 60,000.

**Automatic checks are opt-in (2026-11-16, prepared, not released).** Design:
`docs/superpowers/specs/2026-11-16-claude-automatic-checks-opt-in-design.md`. Plan:
`docs/superpowers/plans/2026-11-16-claude-automatic-checks-opt-in.md`. Needlbar starts `claude`
without a click only if the user turned that on. The setting is
`needlbar.claude.automaticUsageChecks.enabled`; a missing value means off, so it is off for new
installs and after an update. While off, only a manual refresh starts a run, and the schedule keeps
no pending run, retry or backoff. While on, automatic runs still pause while Claude is hidden from
both the menu bar and the dashboard (`claudeIsShown`); the widget and notifications do not count.
Turning on, or showing Claude again, requests one run with the new trigger `automaticResumed`, which
respects the 5-minute minimum; turning off never cancels a run in flight. Settings has the toggle
**Check Claude quota automatically** in the Claude pane, and while off the dashboard's Claude row
shows "Automatic checks are off." with **Turn on** beside **Check now**. The acceptance build shows
neither. A first-run window asks once, "Check Claude quota automatically?", after the menu bar has
started: it is non-modal, **Not now** is its default button, and closing it counts as **Not now**.
The answer is stored as `needlbar.onboarding.claudeUsage.answeredVersion` when the user answers or
closes the window, not when it appears. It is not shown with
`NEEDLBAR_DISABLE_CLAUDE_USAGE_PROBE=1`, in the acceptance build, or while Claude is hidden. If the setting is already on it is not shown and the answer is recorded, and it
closes when the setting is turned on elsewhere. Its layout has not been seen on a real machine. With automatic checks off,
each launch starts with no Claude value until **Check now** (*superseded 2026-11-30:* it starts with the last reading shown as last known; see "Last quota reading kept across relaunches" below), and Claude quota alerts fire only from
manual readings. `docs/releases/v0.3.15.md` describes opt-in automatic runs
(2026-11-16); the new release plan still reviews it. Not yet checked on a real machine: with the setting off the unified log shows no
automatic trigger, and after turning on it shows `automaticResumed` and then `periodic`.

**No timed Claude runs (2026-11-30).** After Anthropic Support's reply
(STATUS, 2026-11-30) the user removed the `periodic` and `backoffRetry` triggers from
`ClaudeUsageProbeSchedule`. With automatic checks on, the remaining automatic triggers are
`startup`, `automaticResumed` and `windowReset` (and `dashboardOpened`, added the same day; see
"Claude check when the dashboard opens" below); the 5-minute floor and the backoff that refuses
automatic runs after a failed one stay. A failed run, a missing Claude Code and plan usage
unavailable all wait for the next run. The 20-minute freshness window is unchanged, so without the
status line the Claude row usually shows last known with its checked time. The Settings caption and
the first-run window text changed; the earlier paragraphs on cadence describe v0.3.15. Claude's
provider icon is now the generic `text.bubble.fill` symbol (chosen 2026-11-30 over `sparkles`, which the app also uses for "AI") and the Claude Spark PNG is removed, because the
logo needs Anthropic's written permission. Not yet checked on a real machine.

**Fable on the widget (2026-11-13, prepared, not released).** Design:
`docs/superpowers/specs/2026-11-13-widget-fable-percent-design.md`. Plan:
`docs/superpowers/plans/2026-11-13-widget-fable-percent.md`. The Overview widget's Claude column
shows the remaining Fable percent as small text beside the big Claude figure (moved there on
2026-11-13 from the name line, where it read as Codex's), with no reset time, because the
user asked to see that limit at a glance. The large figure is still the lower of session and
weekly. The projection's Claude quota row carries an optional `fable` reading and the schema
version stays 1. The text is hidden without a Fable value or when the column shows `—`, and reads
`Fable —` after Fable's own reset. Seen installed on 2026-11-13 on the Developer ID build of `fef7cf7` (light and dark, desktop in
front): `Fable 50%` beside the Claude `64%` on one line and on the figure's baseline, with no
truncation, reading as Claude's, and the tone matching the caption. The two-line form and the low
colours (orange below 20%, red below 10%) remain unobserved. After installing, stop the old
widget process by its process ID and check its executable, or the missing text looks like a
missing value (STATUS, 2026-11-13). Fable is found in the usage report by its display name, so a
rename removes the text without notice.

**Plan usage unavailable (2026-11-20, prepared, not released).** Design:
`docs/superpowers/specs/2026-11-20-claude-plan-usage-unavailable-design.md`. Plan:
`docs/superpowers/plans/2026-11-20-claude-plan-usage-unavailable.md`. This answers the open check of
how a signed-out `claude` reports itself (STATUS, 2026-11-20): `/usage` exits 0 with
`local_command_run` naming `usage` and no `usage_report` key. The parser returns
`PlanUsageUnavailable` for exactly that shape; the provider sends `requiresAuthentication` with the
origin `usageReportPlanUsageUnavailable`; Swift maps the code to
`ClaudeQuotaFailureReason.planUsageUnavailable` (`authenticationExpired` stays
`quotaAccessUnavailable`). The app shows "Claude Code didn't report plan usage" and its detail, on
the Fable line while status-line windows are recent. `RefreshCoordinator` does not retry it under
backoff, as for `notInstalled`; a thrown bridge failure with either code now also waits (no
production path throws one). The widget row carries
`staleReason` only after an earlier reading and only while not fresh, and the column says "Sign in to
Claude Code · <time>" with a shorter fallback. Not yet seen on an installed widget: the caption in
light and dark and its fallback when narrow; after installing, restart the old widget process, which
ignores the new key.

A local ad-hoc build ran for about 38 hours on the maintainer's Mac (STATUS, 2026-11-05): every
logged run succeeded, no Keychain prompt appeared, and runs took about 5 s (maximum about 19.3 s).
Logs from Developer ID builds were read on 2026-11-09 and 2026-11-12 for run counts, triggers and
durations (STATUS, 2026-11-12): the median rose to about 8.1 s and two runs were stopped at 30 seconds.
*Superseded 2026-11-20:* how a signed-out `claude` reports itself in this mode is no longer open;
see "Plan usage unavailable" above. Still open: the same observation on a
Developer ID build including the widget's Claude row, whether `/usage` has its own rate limit, and
an observed login renewal. Also open: when Codex is failing, each dashboard open retries Codex; and
only the three fixed install paths are found. *Closed 2026-11-30:* "the
menu bar and Overview show last-known values unlabelled"; see "Last-known quota labelled" below.

**Release gate (spec §11):** on 2026-11-15 the user decided the terms question in spec §3: ship on
a stated reading and ask Anthropic at the same time. The reading is in the README section "Claude
Code and Anthropic's terms". *Sent 2026-11-25:* the inquiry went through the Claude support messenger (Anthropic's
contact-sales chat pointed there) and was escalated to a human agent; the reply comes to the
maintainer's Claude account email. It says automatic runs are off until the user turns them on and
that `/usage` reported zero tokens. The support AI's first answer, not authoritative, was that the
approach aligns with the credentials rule, that logo use needs written permission, and that the
legal team must answer the rest. If Anthropic objects, the §11 fallback applies. A public release
still needs a weekday log check, the signed-out `claude`
check (*done 2026-11-20:* observed and handled by the plan usage unavailable state), the inquiry sent (*done 2026-11-25*), a new release plan (*done:*
`docs/superpowers/plans/2026-11-25-v0.3.15-release.md`) and the user's separate request (*given
2026-11-25* with the roadmap). The weekday log check is recorded in STATUS. The user chose to
release without waiting for Anthropic's answer, on the stated reading. The v0.3.15 release plan of
2026-11-02 is superseded. *Released 2026-11-29:* v0.3.15 was tagged and published without
waiting for Anthropic's answer. *Reply 2026-11-30:* Support gave no ruling, quoted the
Commercial Terms, Consumer Terms §3 and logo rules, could not approve the Claude logo, and pointed
to the Contact Sales form (STATUS, 2026-11-30). The user then chose to remove the timed runs and
the automatic retry (automatic checks stay opt-in and event-driven: start, turn on or show again,
shown reset), replace the Claude logo with a generic symbol (now `text.bubble.fill`), and ask again. Those changes are in
PR #67. The Contact Sales form rejects gmail.com and serves only large deals, so on
2026-11-30 the user instead replied to the Support agent asking that the questions go to the team
that handles the terms; that answer is pending. If Anthropic objects, the §11 fallback applies.

## Last quota reading kept across relaunches (2026-11-30)

Design: `docs/superpowers/specs/2026-11-30-persist-last-quota-reading-design.md`. Plan:
`docs/superpowers/plans/2026-11-30-persist-last-quota-reading.md`. Before this change every launch
started with no quota value, and the widget publisher's first write blanked the widget's last
reading within milliseconds.

- **Saved.** `QuotaLastReadingPersister` (`Sources/NeedlbarCore/State`) watches the store as the
  widget publisher does and writes each provider's last successful quota reading to
  `~/Library/Application Support/Needlbar/quota-last-readings-v1.json` (folder 0700, file 0600,
  16 KiB cap, atomic). It holds the reading's time and each window's ID, used percent and reset
  time; no titles, reasons, status or status-line values. It writes only when a provider has a
  reading and the bytes changed, so a failure never writes and an empty file never replaces a
  saved one.
- **Restored.** The production lifecycle's first step, `restoreProductionQuota`, loads the file and
  calls `ProviderSnapshotStore.restoreQuota` before anything observes the store. The value keeps its
  time and reads as `.stale`; the alert revision does not move. A later failure keeps it and a
  success replaces it. Loading never throws: a missing, broken, oversized or other-version file, an
  unknown provider or window, and a time in the future are dropped.
- **Shown.** Claude: **Last known** in the popover, dashboard and Settings, even for a reading a
  minute old. Codex: the **Stale** label until its startup check (*superseded 2026-11-30:*
  **Last known** with its checked time beside it; see the next section). Widget: the reading dimmed as "Last known" with its checked time, then
  "Awaiting fresh reading" after the reset, and "Sign in to Claude Code" after a signed-out check.
  Export: state `stale`. Alerts ignore it. The Claude schedule treats a restored reset like any
  shown reset, and while automatic checks are off nothing runs. No age limit (user decision,
  2026-11-30).
- **Not included.** The acceptance launch has neither the file nor the writer. Window titles are
  not saved, so a restored Codex window shows its default title until the next check.
- **Next change (user decision, 2026-11-30).** The open item above, "the menu bar and Overview show
  last-known values unlabelled", which now also covers a restored value: with automatic checks off
  the menu bar can show an old Claude percent until **Check now**. *Done 2026-11-30:* see the next section.
- **Seen on an installed build (2026-12-01, STATUS):** a quit and relaunch keeping the reading,
  shown dimmed in the menu bar with a last-known tooltip.
- **Not yet seen on an installed build:** the widget and the dashboard Claude row after a relaunch; the Codex row's **Last known · Stale** before its startup check lands. After installing,
  stop the old widget process by its process ID first (STATUS, 2026-11-13). `.stale` is a quota
  status no production path produced before, so its rendering is first exercised here.
- **Smoke runs.** A `make smoke` run restores from and rewrites the real last-readings file, as it
  already does the alert ledger.

## Last-known quota labelled in the menu bar, dashboard and Settings (2026-11-30)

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
  change of width. The hover help reads like "Claude 64%, last known, checked 14:05", or
  "Claude —, awaiting fresh reading" after every shown limit has reset. It is not the VoiceOver
  label: the label is the separate full tooltip text, which lists every module (2026-12-15: the hover
  help also gains a "Not shown: …" line naming what the two-line image leaves out, only when
  something is left out).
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
- **Seen on an installed build (2026-12-01, STATUS):** the dimmed figure is readable in a dark menu
  bar, and the tooltip reads "AI Claude 40%, last known, checked 7:54 AM · Codex 42%".
- **Not yet seen on an installed build:** whether the dimmed figure is readable at its 11-point
  size in a light menu bar, on an inactive display and with Increase Contrast on; the
  tooltip and what VoiceOver says, including for "—"; the Codex row before its startup check lands;
  a reset passing while the panel is open; Settings beside the panel row. If 55% is too faint or
  too close to full strength, the value changes only with the user's agreement.

## Claude check when the dashboard opens (2026-11-30)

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
- **Seen on an installed build (2026-12-01, STATUS):** opening the dashboard more than 5 minutes
  after the last run logged one `dashboardOpened` run that succeeded; the Settings caption wraps
  without being cut.
- **Not yet seen on an installed build:** with automatic checks on, one `trigger=dashboardOpened`
  line in the `QuotaRefreshDiagnostic` log within seconds of opening the dashboard more than 5
  minutes after the last run, and the row updating in place; no line on reopening inside 5
  minutes; the same from a widget tap; with automatic checks off, `manual` only; the longer
  Settings caption and first-run text wrapping without being cut. The triggers expected for Claude
  in the log are then `startup`, `manual`, `windowReset`, `automaticResumed` and `dashboardOpened`.
  Seen on 2026-12-01 (STATUS): a click on the status item closes the panel with no re-open and no
  run, after PR #76; a `needlbar://overview` open starts one run; 45 idle minutes start none.
- **Widget tap versus popover open.** A widget tap starts the Claude check but not the
  Codex/Cursor/status-line refresh that a popover open does (existing behaviour).

## Calmer Claude row on the dashboard (2026-12-01)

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

CI and release workflows run on `macos-15` (Xcode 16.2 still pinned) because
GitHub retires `macos-14` on 2026-11-02 (PR #40). v0.3.14 was released from
the tag's `macos-14` workflow, so the next release is the first notarized
build from `macos-15` and needs a fresh tagless validation run first. See
the 2026-10-30 entry in `docs/STATUS.md`.

## Current bounded follow-up

The `rg` fail-closed follow-up (PR #21), the `RefreshCoordinatorTests` lost
wakeup (PR #24) and the follow-up test hygiene (PR #25: explicit readiness and
cancellation-aware waits, 30 s caps on the blocking fakes, serialized
in-process status-line runner tests) and the status-line signal restore fix
(PR #27: `SignalForwarder` keeps whole `sigaction` records, so a saved
`SIG_IGN` no longer ends the restore early) are complete; PRs #24, #25 and
#27 shipped in v0.3.11. The status-line maximum age (PR #32) is complete and
shipped in v0.3.12. The Claude failure diagnostics (PR #35) are complete and
shipped in v0.3.13. The Claude Keychain account match and background no-UI
fix (PR #38) are complete and shipped in v0.3.14.

Known open items:

- The Claude usage report source passed local observation and still needs the open checks above and a
  decision on the release gate. The items below describe v0.3.14 and earlier and are kept as history.
- History, v0.3.14 and earlier; every origin name in the next two items is retired in the
  prepared source. Direct Claude quota retrieval on the maintainer's machine failed on every
  attempt with origin `otherFailure` from at least 2026-10-28 on installed
  v0.3.12 (Settings shows "Could not update quota"). It continued after Claude
  Code's saved access was refreshed, so it is not local expiry. The
  diagnostic shipped in v0.3.13 (PR #35; dated amendment in the 2026-09-16
  failure-origin design) now names the failing stage in the log line: the
  Keychain lookup (`credentialStoreAmbiguous`), the Keychain credential format
  (`credentialFormatUnrecognized`), the usage response
  (`usageResponseUnrecognized`), HTTP 5xx (`usageEndpointServerError`), or
  `otherFailure` with `code=unknown` for an internal bridge failure. See
  STATUS 2026-10-29.
  Observation (2026-10-29, not a root cause): on the maintainer's Mac the
  installed v0.3.13 logged `claudeQuotaFailure origin=credentialStoreAmbiguous
  code=schemaChanged` on its first refreshes. That origin means the Keychain
  lookup for `Claude Code-credentials` returned zero or several items, a
  result of an unexpected type, or errSecParam. The cause is not yet
  narrowed, and no Keychain item was inspected. Any next step needs the user's
  agreement; do not inspect credentials as part of it.
  Update (2026-10-30): the user looked in Keychain Access and saw two
  generic-password items whose service is exactly `Claude Code-credentials`,
  one with account `unknown`; the other's account was not visible. Items with
  a `-<suffix>` service name do not match the exact service. The approved
  product fix was implemented in PR #38 and shipped in v0.3.14: the lookup first narrows the exact-service query to
  the current macOS login user's account (name from the local user database),
  and only when that finds nothing applies the unchanged service-only
  single-match rule. It still fails closed on ambiguity and never broadens
  the query. That the second item's account is the login name is an
  assumption; the field effect needs the v0.3.14 install and is recorded in
  STATUS 2026-11-02 only as the local observation shown there. See STATUS
  2026-10-30 and the dated amendment in §3.4 of
  `docs/superpowers/specs/2026-08-25-provider-managed-browser-login-design.md`.
  Field incident (2026-10-30): after the user deleted the `unknown` item, a
  background refresh displayed a Keychain access dialog and blocked the
  Keychain call, holding up Codex and Cursor quota too. Query UI keys cover
  only Data Protection items, not Claude Code's legacy login-keychain item.
  The approved fix, in the same PR: background reads disable the
  process-wide legacy-keychain interaction setting and restore the previous
  value, user-initiated reads never change it, and one lock serializes both.
  Both fixes shipped together in v0.3.14 (the account match must not ship
  without the no-UI fix). See the
  background Keychain UI amendment at the end of §3.3 of the same design.
- Direct Claude quota retrieval on the maintainer's machine failed for over
  a day with origin `keychainCredentialExpired` while the display fell back to
  status-line values; it recovered on 2026-10-21 after Claude Code was used
  and renewed its own credential. The approved
  `docs/superpowers/specs/2026-10-22-claude-credential-renewal-design.md`
  (PR #26) authorizes option A, narrowed, and increment 1 only. Increment 1
  is implemented in PR #28, which follows PR #26, and shipped with its PR #29
  copy in v0.3.11: a local-expiry origin reads in the existing reason slot, or
  once on the Fable line while status-line windows are recent, with a detail
  line in the popover and Settings. The
  increment-1 copy was reworded on 2026-10-22 to be factual for desktop-app
  users: short "Claude Code access on this Mac expired"; detail "Needlbar reads
  the access the Claude Code command-line tool saves on this Mac. The Claude
  desktop app does not renew it, so it updates after Claude Code runs in
  Terminal." It names Terminal only as a fact, with no instruction, button, or
  action. Q4 is answered: the maintainer mostly uses the Claude desktop app's
  Code tab. Read-only log aggregates showed the saved access lasts about eight
  hours and desktop-app use does not renew it. The status-line bridge has
  received nothing since 2026-10-07 even though `~/.claude/settings.json`
  points `statusLine` at the Needlbar helper, because status-line commands run
  only in interactive terminal sessions, so the bridge helps only those
  sessions. Credential renewal is still not implemented and is not approved.
  The expired-credential notification (option D) is deferred; Q7
  (provider-policy review of the direct token path) stays open. See the plan
  `docs/superpowers/plans/2026-10-22-claude-access-expired-reason.md`.
- Native macOS 14 acceptance is not agent-automatable end to end. It needs a
  provisioned macOS 14 guest with a logged-in GUI user, the Developer ID
  acceptance build, network disabled in the guest, and GUI interaction for the
  widget and notification cases (see the 2026-09-01 native acceptance driver
  spec and `scripts/native-acceptance-run.sh`).

Useful verified source locations:

- `Sources/NeedlbarCore/Presentation/ClaudeQuotaPresentationSelector.swift`
- `Sources/NeedlbarCore/Refresh/RefreshCoordinator.swift`
- `Sources/Needlbar/App/QuotaRecoveryMonitor.swift`
- `Sources/NeedlbarCore/Repositories/ClaudeStatusLineCacheRepository.swift`
- `Sources/Needlbar/Diagnostics/ClaudeQuotaFailureDiagnosticsReporter.swift`
- `Sources/NeedlbarCore/Diagnostics/ClaudeQuotaCompletionDiagnostics.swift`
- `Sources/NeedlbarCore/Models/ClaudeQuotaFailureReason.swift`
- `crates/needlbar-quota/src/providers/claude_usage_provider.rs`
- `crates/needlbar-quota/src/providers/claude_usage_probe.rs`
- `crates/needlbar-quota/src/providers/claude_usage_report.rs`
- `Sources/NeedlbarCore/Refresh/ClaudeUsageProbeSchedule.swift`
- `Sources/NeedlbarCore/Configuration/ClaudeVisibility.swift`
- `Sources/Needlbar/App/ClaudeAutomaticChecksPreferences.swift`
- `Sources/Needlbar/App/ClaudeAutomaticRunsRelay.swift`
- `Sources/Needlbar/App/ClaudeUsageOnboarding.swift`
- `Sources/Needlbar/App/ClaudeUsageOnboardingWindowController.swift`
- `Sources/NeedlbarCore/Widget/WidgetProjectionMapper.swift`
- `Sources/NeedlbarWidgetSupport/WidgetProjection.swift`
- `WidgetExtension/NeedlbarOverviewWidget.swift`
- `scripts/tests/widget-extension-tests.sh`

## Approved work that is still separate

- The compact Claude quota overview released in v0.3.6 is existing behavior.
  The later refinement is only to name the most-constrained window explicitly
  and retain the other windows in details; it is not part of v0.3.9,
  v0.3.10, v0.3.11, v0.3.12, v0.3.13 or v0.3.14. Use
  `docs/superpowers/specs/2026-10-07-claude-refresh-reliability-design.md`
  and `docs/superpowers/plans/2026-09-29-claude-compact-presentation.md` before
  touching it.
- AI cost/quota wording must keep local estimated token cost, subscription
  quota/reset, and provider billing separate. The Claude API billing link is
  only a link; the feasibility harness does not produce a production balance.
  See `docs/superpowers/specs/2026-09-13-claude-api-balance-design.md` and
  `docs/superpowers/plans/2026-09-13-claude-api-balance.md`.
- The October 7 competitor comparison contains research proposals, not approved
  implementation requirements. Read its snapshot disclaimer before relying on
  product comparisons.

## Read and verify

Read these before implementation:

1. `AGENTS.md`
2. `docs/STATUS.md`, the latest dated entry only (`grep -n '^## ' docs/STATUS.md | head -3`)
3. `docs/superpowers/specs/2026-10-07-claude-refresh-reliability-design.md`
4. `docs/superpowers/plans/2026-10-07-claude-refresh-reliability.md`
5. `docs/superpowers/specs/2026-09-25-claude-statusline-quota-bridge-design.md`
6. `docs/superpowers/specs/2026-09-15-claude-passive-quota-recovery-design.md`

For a fresh checkout, initialize submodules, then run the project gate:

```bash
git submodule update --init --recursive
env PATH="$HOME/.cargo/bin:$PATH" MACOSX_DEPLOYMENT_TARGET=14.0 make test
```

Preserve the existing toolchain and macOS 14 deployment target. Historical
reports of 726 Swift and 1549 Rust tests are not a current test run; one Rust
test was ignored in that recorded run. Do not use authentication inspection,
credential renewal, model requests, or release/security-gate bypasses as
verification.

## Ready-to-use continuation prompt

> Continue from `docs/HANDOFF.md` and obey `AGENTS.md`. Pick one known open
> item only with the user's agreement. Keep fixes narrow and test-first, run
> `make test` with the documented PATH and macOS 14 target, and report the
> exact diff and verification. Do not inspect credentials, make model
> requests, install the app, or publish a release.
