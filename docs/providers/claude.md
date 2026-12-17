# Claude provider

Needlbar treats Claude usage and Claude quota as separate sources.

## Usage source

The pinned `tokscale-core` engine reads the documented Claude local roots:

- `~/.claude/projects`
- `~/.claude/transcripts`

Needlbar delegates discovery, parsing, deduplication, aggregation, and cost estimation to that engine. It does not copy Claude transcript parsing into the application or display transcript content.

## Quota source

This is the quota source since v0.3.15. v0.3.14 and earlier read Claude Code's Keychain item or
credentials file and called the usage endpoint; everything below replaces that.

Quota comes from `/usage` run by the user's installed `claude`. Needlbar reads the
[documented](https://code.claude.com/docs/en/agent-sdk/typescript) `usage_report` field of the
assistant message, which is marked experimental. It reads no Claude Keychain item and no
credential file, and it calls no Anthropic endpoint itself.

Source order for each window: the usage report, then Claude Code status-line data the optional
bridge received, then last-known values labelled with the time they were checked. A newer valid
reading wins regardless of source, and no source invents a value.

### Running `/usage`

- **Location:** the first executable regular file, after resolving symlinks, among
  `~/.local/bin/claude`, `/opt/homebrew/bin/claude`, `/usr/local/bin/claude`. No shell and no
  `PATH` search, so shell functions and aliases never apply.
- **Command:** `claude -p /usage --no-session-persistence --strict-mcp-config --settings
  {"disableAllHooks":true} --output-format stream-json --verbose`, with no user-derived text.
- **Limits:** one fixed working directory, `<TMPDIR>/needlbar-claude-usage`, created with mode 0700,
  refused if it is a symlink or not a directory, and emptied before each run (the CLI keeps records
  per working directory, so a new folder per run could accumulate); no standard input; an
  environment of only `HOME`, `USER`, `LOGNAME`, `TMPDIR`, a fixed `PATH`, and `CLAUDE_CONFIG_DIR`
  if the app already has it; 60 seconds (30 before 2026-11-12, when two runs were stopped at that
  limit), then the process group is terminated; 1 MiB of standard
  output, then the same; standard error discarded; cancelled when the app stops. After any exit,
  including a normal one, the process group also receives SIGKILL. That covers the group Needlbar
  started; a process that moved to its own session or group is not covered.
- **Switch:** launching the app with `NEEDLBAR_DISABLE_CLAUDE_USAGE_PROBE=1` starts no run. The smoke
  script sets it, so a smoke launch never starts a real `claude` that could renew the login and outlive
  the killed app.
- **When:** on manual refresh (**Check now**, on the dashboard's Claude row or inside its **Quota details**, and in Settings beside **View Claude usage**) at any time.
  Automatic runs are opt-in since 2026-11-16 and off by default, including after an update: a
  first-run window asks once, Settings
  has the toggle **Check Claude quota automatically**, and while it is off the dashboard's Claude row
  says "Automatic checks are off." with **Turn on** beside **Check now**. Only with that on, and while
  Claude is shown on the menu bar or the dashboard, a run also starts at app start, when automatic
  checks are turned on or Claude is shown again (at once if 5 minutes have passed since the last
  start; otherwise none, because that reading is at most 5 minutes old), when a displayed window's
  reset passes, and, since 2026-11-30, when the dashboard
  opens. The widget and notifications do not count as shown. Turning automatic checks off drops
  queued runs and backoff and does not stop a run already started. Automatic runs are at least 5
  minutes apart, counted from the start of the last run of any kind, **Check now** included, and
  only one runs at a time. There is no timed run: the run after 15 minutes without one, which
  v0.3.15 had, was removed on 2026-11-30. Since 2026-11-12 a change in
  Claude Code's local usage records no longer starts a run, because each run makes `claude` scan
  its session transcripts from the last 7 days and those changes started a run every 5 minutes
  during use. Manual refresh skips the interval and backoff but joins a run in flight. Waking the
  Mac and regaining a connection do not themselves start a run; a reset that passed while the Mac
  slept starts one within about a minute of waking, when the once-a-minute check finds it. If
  Codex is failing, each dashboard open retries Codex; that retry starts no Claude run and no dialog.
- **On opening the dashboard (since 2026-11-30):** an open is the dashboard panel
  appearing, after a click on the menu bar item or through the `needlbar://overview` link that a
  tap on the widget opens. The click that closes the panel, opening Settings or Analytics, and a
  panel left open do not count. With automatic checks on, an open starts one run if 5 minutes have
  passed since the last run started, no run is in flight and no backoff is active. Otherwise the
  request is dropped, not queued: nothing starts later unless the dashboard is opened again. Its
  log line reads `trigger=dashboardOpened`. With automatic checks off, or Claude hidden from both
  the menu bar and the dashboard, an open starts nothing.
- **After failures:** a failed automatic run starts a wait of 5, 10, 20, then 30 minutes in which
  automatic runs, dashboard opens included, are refused. Nothing runs when the wait ends: the
  automatic retry of v0.3.15 was removed on 2026-11-30. Any success
  resets the wait, and **Check now** ignores it. Turning automatic checks off clears it, and while
  they are off no failure starts one.
- **Freshness:** a reading is current for 20 minutes, then **Last known**. A failed run shows **Last
  known** at once. Status-line readings keep their own 15-minute recency and 24-hour maximum age.
- **The figure shown (since 2026-11-30):** the menu bar, the dashboard row and
  Settings show one figure, the lower of Session and Weekly among the readings that are still
  valid, even when that one is last known and the other is current. A last-known figure is dimmed
  in the menu bar, whose tooltip and VoiceOver label read like "Claude 64%, last known, checked
  14:05" ("received" for a status-line reading); the row says **Last known** with the age of the
  reading, and Settings says it with the time. A reading whose limit has reset since it was taken is no longer shown as a percent: the
  figure moves to the other window or to "—", and the row and Settings say **Awaiting fresh
  reading**, with the window's name in front when the other window still shows. A reading taken at
  or after its reset time is kept. Fable keeps its own value and is never the figure.
- **The dashboard row (redrawn in v0.3.18):** while Claude's metric is Remaining, the row shows the
  figure and a bar, then a caption with the window, the time until it resets and the age of the reading
  (for example "Session · resets in 3h · checked 12m ago"), with "Fable" and its percent at the right of
  that line, and **Quota details**. Inside the details, after the other windows ("Weekly 81% · resets
  in 4d"), the source, the checked time and Fable's checked time, are **Check now**, a **View Claude
  usage** link and the optional Claude API link. The name is marked **Low** under 20% and **Critical**
  under 10% while the reading is current. **Check now** is on the row instead while automatic checks are off, while the
  last run left a failure reason, and while there is no reading; a reading that has only aged past
  its 20 minutes leaves it in the details. The usage link is the **Usage** button on the
  row's action line while the reading is not recent or came from the status line, and inside the details
  otherwise, so there are never two (with the details closed and a current reading, none is visible). Fable takes a line of its own, in its earlier form,
  when it carries a reason of its own or when only one of Fable and the figure is last known, and
  also when the caption is too long to share the line. That change left the row for any other metric as it was.
  Since v0.3.17, **Check now** reads **Checking…** and is disabled while a run is in flight. With
  the metric Remaining and no current reading, the failure reason is on the row: under the caption
  with a reading, or as the caption without one. A recovery line follows for the three reasons that
  have one (Claude Code not found, check failed, plan usage not reported). With no reading and no reason the caption is "Awaiting fresh reading",
  "Not checked yet" or "No current reading".
- **After a restart (since 2026-11-30):** the last successful reading is kept in a
  private local file and shown at once as **Last known** with its original checked time, however
  recent it is, until the next run succeeds. It has no maximum age. A newer status-line reading
  still wins for Session and Weekly. In the table below, "Last known or none" is therefore "none"
  only before the first successful run on this Mac; after a relaunch it is "Last known". The widget
  shows it dimmed as "Last known" with that time, and after a run that reports no plan usage, "Sign in to
  Claude Code" with it. `docs/privacy.md` lists what the file holds.

Needlbar never runs `claude auth`, never opens a login flow and never writes Claude configuration, except
the status-line entry if you turn on that connection (below).
Claude Code may renew its own login during a run, and `claude` itself may show a Keychain prompt.

### Reading the report

`session` is the five-hour window, `weekly_all` the seven-day window, and `weekly_scoped` is Fable
when `scope.model.display_name` equals `Fable`, ignoring case. That label is a known weak point,
because no documented identifier exists. Every row is optional: a missing row hides that field
only, an unknown kind is ignored, and a malformed row is skipped. `percent` is a used share,
clamped to 0-100. Everything else in the output is discarded without being logged or stored.

### What the user sees

| State | Shown | Values | Next attempt |
| --- | --- | --- | --- |
| Claude Code not found | **Install Claude Code to see quota** and the usage link | Last known or none | Next trigger, with backoff |
| No usage available | **Could not check Claude Code**, and "If this continues, run claude in Terminal to check its sign-in."; no launch button | Last known or none | Backoff |
| Timed out, too much output, or the process failed | **Could not check Claude Code** and the last checked time | Last known | Backoff |
| Rate limited | **Temporarily limited** and the last checked time | Last known | Backoff |
| No readable report | **Could not read Claude Code's usage report** and the last checked time | Last known | Backoff |
| Plan usage not reported (since 2026-11-20) | **Claude Code didn't report plan usage**, and "Claude Code usually shows plan usage only when it's signed in with a Claude plan. Run claude auth login in Terminal, then choose Check now in Needlbar. API keys and usage-billed accounts have no plan limits to show."; no sign-in button. The widget says "Sign in to Claude Code" with the last checked time | Last known or none | Check now, or with automatic checks on the next automatic run, which waits out the backoff |

Since 2026-11-30 nothing retries by itself. "Backoff" in the table means that the
next automatic run (app start, turning checks on or showing Claude again, a shown reset, a
dashboard open) is refused until the wait ends, while **Check now** runs at once. With automatic
checks off, the next attempt in every row is the next **Check now**. A null `rate_limits` or null or empty `limits` is also what
Claude Code's schema reports while its own usage fetch is failing (offline, 429, 5xx), so it is not
treated as signed out. A signed-out run was observed on 2026-11-20: it exits 0 with no
`usage_report`, and Needlbar recognises it from its own output and shows plan usage unavailable
(see below); a non-zero exit is still a process failure. By a static read of Claude Code (not
observed), API-key, usage-billed and `claude setup-token` sessions take the same branch and show
plan usage unavailable too. With automatic checks on, usage, in Claude Code or outside it such as on the web,
appears after the next run: **Check now**, the next app start, the next shown reset or, since
2026-11-30, the next dashboard open more than 5 minutes after the last run
started. That is a few runs a day plus at most one per dashboard open, so at most 12 an hour. The
released v0.3.15 ran about every 15 minutes, about 96 runs a day plus runs after resets and
retries after failures (up to 288 a day before 2026-11-12, while usage-record changes started
runs). A run costs
more as the recent transcripts grow: on one Mac the median run took about 4.9 s on 2026-11-05 and
about 8.1 s on 2026-11-12, and one run on 2026-11-05 took about 5.2 s of CPU and 454 MB of peak
memory. CPU and memory were not measured again.

Diagnostics record the failure reason, the run duration and the row kinds seen, never tokens, output
text or emails. The `ClaudeQuotaFailureDiagnostic` and `QuotaRefreshDiagnostic` log categories stay
on this Mac.

**View Claude usage** opens only `https://claude.ai/settings/usage` after an explicit click.

Needlbar does not own Claude credentials and therefore does not provide a Claude Disconnect button. Sign out or revoke the provider session through Claude's supported controls; Needlbar will then show the no-usage state on the next run. *Superseded 2026-11-20:* it now shows plan usage unavailable on the next run.

### Plan usage not reported (2026-11-20, v0.3.15)

A signed-out `claude` was observed on 2026-11-19: `/usage` exited 0 with `result` `subtype:
"success"`, an assistant line with `local_command_run: {"command": "usage"}`, the session cost text
and no `usage_report` key. A static read of Claude Code 2.1.325 and 2.1.328 shows the same branch
whenever Claude Code does not consider itself signed in with a Claude plan: signed out, an API key,
usage-based billing, or a token without the profile scope. This replaces three statements above:
a signed-out run is no longer unobserved, such runs no longer show the no-readable-report state,
and signing out now shows plan usage unavailable rather than the no-usage state.

Needlbar shows this state only when no assistant line has a non-null `usage_report`, none reports a
rate limit, at least one has a `local_command_run` whose `command` is `usage`, and none has a
`usage_report` key at all, not even `null`. Another command name, a `null` report, a malformed
report or no assistant line still reads as a changed format. The bridge code is
`requiresAuthentication` and the diagnostics origin `usageReportPlanUsageUnavailable`. With no
earlier reading the quota status is authentication required; after one it is an error with the
last-known values, as for a changed format. Claude still has no sign-in button, and the menu bar is
unchanged (since the change of 2026-11-30 a last-known figure is dimmed there; see
"The figure shown" above). While status-line windows are recent, the reason sits once on the Fable line, which only
`/usage` fills. There is no backoff retry, and the backoff time is still recorded, so after repeated
failures the next automatic run, when automatic checks are on, is refused for 20 or 30 minutes. **Check now** runs once and the same
reason returns.

The Overview widget's Claude row carries `staleReason: "planUsageUnavailable"` only after an earlier
reading, while the row is not fresh; the schema version stays 1, and an older widget ignores the key.
The column dims the figure and bar and says "Sign in to Claude Code · <time>", falling back to "Sign
in to Claude Code" when the full caption does not fit, and VoiceOver always speaks the time. It is set
even when a status-line reading is newer, because the widget shows only `/usage` values. With no
`/usage` success since launch the widget shows "Quota unavailable" with no reason (amended 2026-11-30: after a relaunch the restored reading is shown, and "Quota unavailable" appears only when no reading was ever stored). If Claude Code
renames `usage_report`, runs would show this state instead of a changed format; the distinct origin
keeps that visible in the log. The output of an API-key or usage-billed account has not been
observed.

With Codex also unavailable and nothing used today, the widget shows its empty state ("Nothing to show yet. Open Needlbar to check your AI quota.") instead of two empty columns (2026-12-15).

## Claude Code status line (optional, off by default)

Claude Settings can connect Needlbar to Claude Code's local status line. Needlbar keeps the configured
status-line command and shows the five-hour and seven-day values as **Reported by Claude Code**, with the
local receipt time, which is not a provider fetch time. Values arrive only when an interactive terminal
Claude Code session emits status-line data, so Settings may stay at **Waiting for Claude Code data**, and
continuous freshness is not guaranteed. The connection adds no polling request, login flow or credential
handling. Fable is never inferred from the seven-day value. Connecting edits the
`statusLine` entry in Claude Code's `settings.json`; disconnecting restores the original entry when Needlbar
still owns it. Signals the helper does not forward, such as SIGKILL or
SIGQUIT, can leave the original command running.

## Claude API billing link and feasibility harness

The optional Claude API billing action opens the official Anthropic Console
Billing page in the default browser. It is only a link: it does not retrieve,
parse, or display an API credit balance automatically.

Maintainers can review the separate, isolated native feasibility harness with
`make claude-api-balance-feasibility`. It uses a fixed harness-owned WebKit
store and the approved `https://platform.claude.com:443` main-frame origin.
Inline feedback distinguishes loading, an exact-route page load, counts-only
inspection, and a provisional failure using only a sanitized domain and
numeric code. Each `CLAUDE_API_BALANCE_FEASIBILITY` event is flushed
immediately; raw URLs, page content, credentials, and error descriptions are
not logged. Use `make claude-api-balance-feasibility-clear` only to remove that
harness store.

This review tool does not establish native authentication, session reuse, or a
resolution for the observed `NSURLErrorDomain` `-1009` result. It also does not
prove organization-qualified balance parsing or amount extraction. The
external billing link remains the supported fallback, and the harness is not
part of the public app artifact.
