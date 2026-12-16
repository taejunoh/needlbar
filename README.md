<div align="center">

<img src="docs/images/brand/icon.png" alt="Needlbar app icon: a gauge with a needle on a blue tile" width="96" />

# Needlbar

**See how much AI coding quota you have left, from the macOS menu bar.**

Claude and Codex quota, token use and estimated cost, next to your Mac's CPU, memory, disk, network and battery.

<a href="https://github.com/taejunoh/needlbar/releases/latest/download/Needlbar-macos-arm64.zip"><img src="docs/images/readme/download.png" alt="Download for macOS" width="248" /></a>

[![Latest release](https://img.shields.io/github/v/release/taejunoh/needlbar?label=release&color=2347D9)](https://github.com/taejunoh/needlbar/releases/latest) ![macOS 14 or later](https://img.shields.io/badge/macOS-14%2B-555B66) ![Apple Silicon](https://img.shields.io/badge/Apple-Silicon-555B66) [![MIT license](https://img.shields.io/badge/license-MIT-555B66)](LICENSE)

</div>

```bash
brew install --cask taejunoh/tap/needlbar
```

<div align="center">

[What's new](https://github.com/taejunoh/needlbar/releases/latest) · [Privacy](#privacy-and-local-first-boundaries) · [Report a bug](https://github.com/taejunoh/needlbar/issues/new?labels=bug) · [Request a feature](https://github.com/taejunoh/needlbar/issues/new?labels=enhancement)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/readme/dashboard-ai-dark.png" />
  <img src="docs/images/readme/dashboard-ai-light.png" alt="Needlbar dashboard with 72% of Claude quota and 14% of Codex quota remaining, Codex marked Low, then CPU, RAM, disk, network and battery" width="320" />
</picture>

*The dashboard with AI quota first, drawn with sample data. You choose which modules show and the order of the system ones.*

</div>

## In the menu bar, on your desktop and in Settings

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/readme/menu-bar-dark.png" />
  <img src="docs/images/readme/menu-bar-light.png" alt="Two menu bar setups: CPU, RAM and Claude quota; network speed, disk use and Claude quota" width="520" />
</picture>

*The menu bar shows up to three modules of your choice: CPU, RAM, disk, network, battery or AI quota. Click it to open the dashboard.*

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/readme/widget-dark.png" />
  <img src="docs/images/readme/widget-light.png" alt="Needlbar widget: 72% of Claude quota remaining, 14% of Codex quota marked Low, reset times, and tokens and estimated cost for today" width="344" />
</picture>

*The widget keeps Claude and Codex quota on the desktop, and marks a quota Low under 20% and Critical under 10%. Both images use sample data.*

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/readme/settings-dark.png" />
  <img src="docs/images/readme/settings-light.png" alt="Needlbar Settings: a sidebar, a menu bar preview, and checkboxes that show each module in the menu bar and the dashboard" width="560" />
</picture>

*Settings has a sidebar. On **Menu Bar & Dashboard** you choose where each module shows and drag it into order. The image uses sample data.*

</div>

## What it is

Needlbar is a native macOS menu-bar monitor for Claude Code, Codex, and Cursor (now Grok Build). It shows locally aggregated token usage, estimated cost, quota windows, and reset times.

It puts system status (CPU, memory, disk, network, battery) and AI quota in one menu bar. Needlbar reads no Claude credentials, tokens, or browser cookies. Claude quota comes from the usage report of the Claude Code you installed, which Needlbar runs only when you choose Check now, unless you turn on automatic checks.

Needlbar is local-first: it has no Needlbar account, backend, hosted sync, cloud analytics service, or telemetry.

## Install

Needlbar v0.3.17 is publicly available for macOS 14 or later on Apple Silicon.

### Homebrew

Install the same public release with Homebrew Cask:

```bash
brew install --cask taejunoh/tap/needlbar
```

Needlbar has no automatic updater. Update a Homebrew installation with:

```bash
brew upgrade --cask needlbar
```

The Cask has no `zap` stanza; uninstalling it does not remove Needlbar settings or other user data.

### Download and verify the ZIP

[Download Needlbar v0.3.17 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.17/Needlbar-macos-arm64.zip)

[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.17/Needlbar-macos-arm64.zip.sha256)

The `Needlbar-macos-arm64.zip.sha256` file is the SHA-256 checksum sidecar for the ZIP. Verify both downloaded files from the same directory:

```bash
shasum -a 256 -c Needlbar-macos-arm64.zip.sha256
```

The public artifact is Developer ID-signed and notarized.

To install the public v0.3.17 release:

1. Download the ZIP and checksum sidecar from the v0.3.17 GitHub Release.
2. Run the checksum command from the directory containing both files.
3. Open the verified ZIP and drag `Needlbar.app` into `/Applications`.
4. Launch Needlbar from `/Applications`; it appears in the macOS menu bar. If Needlbar is opened from somewhere else, it shows a reminder to move it there.

`make package` creates only a local Apple-Silicon evaluation bundle. The local package is ad-hoc signed and is not a substitute for the public artifact.

Protected tagless validation is historical/pre-release evidence only and is not a public download.

Native signed macOS 14 arm64 Widget Gallery/App Group and notification-permission acceptance still require external evidence; the local macOS 26 build is not that acceptance.

## New in v0.3.18

- **A rebuilt dashboard.** AI quota is always at the top, above the system modules. Claude and Codex
  each show a large figure and a bar with the time until the limit resets (a Claude reading also shows
  its age), and the name is marked **Low** under 20% and **Critical** under 10%. Claude's **Quota
  details** lists its other limits ("Weekly 81% · resets in 4d"). CPU, RAM, Disk, Network and Battery
  take one compact row each, with bars and small graphs in place of the rings. See
  [System monitor](#system-monitor-v030).
- **One blue, and colour for warnings.** Bars and graphs use one fixed blue, not the system accent.
  Orange and red appear only for warnings. See [the brand page](docs/brand.md).
- **Panel fixes.** The dashboard has a proper shadow and rounded corners, tooltips show (hover RAM or
  Disk for the amount used), the labels beside the disclosure arrows are clickable, and its buttons
  are blue. Battery health appears on Macs where macOS keeps the capacity in a different place.
- **A new Settings window.** A sidebar of eight pages; the window is smaller, opens where you left it
  and closes with ⌘W. **Menu Bar & Dashboard** has a checkbox for the menu bar and one for the
  dashboard beside each module and AI provider, a preview of the menu bar, and the switches for local
  and public IP addresses. See [Settings](#settings-v030).
- **Reordering.** Drag a row, or select it and press ⌥⌘↑ or ⌥⌘↓. The context menu has **Move Up** and
  **Move Down**. These replace the up and down buttons.
- **System Info** replaces the five module pages. It lists facts about your Mac, such as the
  processor, memory and disk size. Live figures are on the dashboard.
- **Menu bar.** With more than three modules on, AI usage keeps its place when a provider is shown
  there. Hover over the item to see what is not shown.
- **Widget.** A last-known reading says "Last known" with its time and keeps its Low or Critical mark
  while dimmed, and Claude's Fable percent dims with it. Costs of $1,000 or more have a comma. With no
  reading at all the widget says "Nothing to show yet".

## New in v0.3.17

- **An app icon.** Needlbar has its own icon in Spotlight and Finder, with versions for the Dark,
  Tinted and Clear icon styles on macOS 26 and later. The same gauge replaces the bar-chart symbol in the
  menu bar (shown when no module is enabled or none fits), the dashboard header and the Settings
  preview. See [the brand page](docs/brand.md).
- **Claude checks show their state.** **Check now** reads **Checking…** while a check runs, the row
  shows the age of the reading ("Quota remaining · 12m ago"), and after a failed check with no
  current reading the reason is on the row, with a next step when there is one. See [Usage and quota monitoring](#usage-and-quota-monitoring).
- **Codex sign-in on the dashboard** shows its progress and says why it failed.
- **Keyboard and Quit.** The dashboard takes the keyboard while it is open: Esc or ⌘W closes it,
  ⌘, opens Settings and ⌘Q quits Needlbar. **Settings…**, **Analytics…** and
  **Quit Needlbar** are at the bottom.
- **Readable warnings.** Warning and error text has enough contrast in light and dark mode, and
  nearly all of it carries a symbol. The widget marks Claude or Codex **Low** under 20% and
  **Critical** under 10% in words, unless the reading is dimmed, and its bars are otherwise neutral
  instead of orange and blue.
- **Battery.** A Mac on power that is not charging, for example with a full battery, says
  "Plugged in", not "On battery".

## New in v0.3.16

These changes are new since the previous public release. Each is described in full in the
sections linked below.

- **Claude checks follow your actions, not a timer.** With automatic checks on, Claude Code's
  `/usage` runs at app start, when checks are turned on or Claude is shown again, after a shown
  limit resets, and when you open the dashboard (from the menu bar or the widget), at most once in
  5 minutes. There is no timed run and no automatic retry after a failure. With automatic checks
  off, only **Check now** runs it. See
  [Claude quota from the Claude Code usage report](#claude-quota-from-the-claude-code-usage-report-v0315).
- **The last reading survives a restart.** The last successful Claude and Codex quota reading is
  kept in a private local file and shown again, as last known with its original time, until a new
  reading arrives. See [Usage and quota monitoring](#usage-and-quota-monitoring).
- **Old values are labelled.** The menu bar, the dashboard and Settings show the same figure for a
  provider: the lowest limit that is still valid. A last-known figure is drawn dimmed in the menu
  bar, with "last known" and the checked time in its tooltip; a figure whose limit has reset is
  dropped, and the dashboard and Settings say **Awaiting fresh reading**. See
  [Usage and quota monitoring](#usage-and-quota-monitoring).
- **The menu bar tooltip no longer follows the pointer.** On macOS 27 the tooltip of the menu bar
  item could stay on screen beside the pointer and move with it. The tooltip now appears only when
  a provider's quota figure is last known or awaiting a fresh reading, and it names just those
  providers; it is not rewritten while the CPU or network figures change. The VoiceOver label still
  names every module.
- **Clicking the menu bar item closes the dashboard.** Where the menu bar is drawn by another
  process, as on recent macOS, a click on the Needlbar item while the dashboard was open closed it
  and opened it again; it now stays closed and starts no Claude check.
- **A shorter Claude row on the dashboard.** With a current reading the row is three lines: the
  figure, "Quota remaining" with the Fable percent beside it, and **Quota details**. **Check now**,
  a **View Claude usage** link and the optional Claude API link are inside **Quota details**.
  **Check now** is on the row itself while automatic checks are off, after a failed check, or when
  there is no reading. See [Usage and quota monitoring](#usage-and-quota-monitoring).
- **Cursor is shown as Grok.** Cursor was renamed Grok Build on 2026-11-30, so the dashboard, menu bar,
  Settings and widget say **Grok**, and the button is **Open Grok Spending**. The data does not change:
  usage still comes from the existing local Cursor cache, quota is still unavailable, and the button
  still opens `https://cursor.com/dashboard/spending`. The sections below use the released name, Cursor.
- **A Gemini row.** The dashboard shows today's tokens from Antigravity, other vendors' models
  included, read from its local conversation databases. Gemini starts on the dashboard and off in the
  menu bar, and a saved provider order is kept. The widget's Today total includes it. Remaining quota
  is not available, and Gemini is not in Analytics or the JSON export. See
  [the Gemini provider page](docs/providers/gemini.md).
- **No Anthropic logo.** Claude is shown with a generic symbol instead of Anthropic's logo. See
  [Claude Code and Anthropic's terms](#claude-code-and-anthropics-terms).

## Current features

### SYSTEM Settings information (v0.3.7)

The v0.3.7 release added read-only information cards for CPU, RAM, Disk and Network to the module pages of Settings. v0.3.18 removed those pages. **System Info** now holds the facts about your Mac as label and value rows you can select and copy: the CPU model and cores; total, compressed and wired memory, swap and memory pressure; the system volume and its total size; and the network interface names macOS reports, with the time each was sampled. Live figures such as usage and transfer rates are on the dashboard, and the local and public IP switches are on **Menu Bar & Dashboard**. RAM categories can overlap, and interface names do not identify individual contributions to aggregate Network traffic. Provider authentication and quota refresh are unchanged, and no extra collector or timer is introduced.
Native macOS 14 arm64 acceptance remains pending external evidence.

### Settings card spacing (v0.3.8)

The v0.3.8 release gives provider, system information, and general
Settings cards 24pt horizontal and 20pt vertical clearance through the shared
card shell. The cards were removed in v0.3.18, when Settings became a sidebar window of grouped forms.

### Claude refresh reliability (v0.3.9)

The v0.3.9 changes classify Claude quota freshness from the actual
successful observation time, retain last-known values when that time is
unknown, and distinguish direct quota from Claude Code status-line evidence.
Wake and network recovery signals share scheduling with periodic refreshes,
deduplicating overlapping attempts while preserving single-flight execution
and user-request ordering. Generation checks fence lifecycle callbacks and
local attempt diagnostics across stop and restart.

Open provider, Overview, dashboard, and Settings views age cached quota
readings without extra provider requests or dashboard history samples.
Credential renewal and cancellation of blocked synchronous calls are not
implemented; expired credentials may still prevent quota retrieval. Native
overnight, quota-reset, and sustained unattended acceptance remain unverified.

### Reliability fixes (v0.3.10)

The v0.3.10 changes fix two process-handling issues. The Claude Code
status-line helper now forwards interrupt, terminate, and hang-up signals from
before it starts the original status-line command, so stopping the helper
during startup no longer leaves that command running. Manual repository
analytics stops waiting on git output at its deadline, even when a git
descendant process detaches from its process group while still holding the
output pipes. Build and test hardening runs the fail-closed widget dependency
check in CI with a pinned ripgrep, fixes macOS 27 release builds, makes
release contracts independent of the shell locale, and makes process tests
more tolerant of slow first launches under load.

Signals the helper does not forward, such as SIGKILL, SIGQUIT, SIGUSR1/SIGUSR2,
or signals sent to the whole process group, can still leave the original
command running, and a detached git descendant is not itself terminated.
Credential renewal and cancellation of blocked synchronous calls are not
implemented. Native overnight, quota-reset, and sustained unattended
acceptance remain unverified.

### Expired Claude Code access explained (v0.3.11)

The v0.3.11 changes explain an expired Claude Code access instead of
a generic quota failure. When a direct Claude quota update fails because the
access the Claude Code command-line tool saved on this Mac has expired, the
Claude popover, Settings, and dashboard show
**Claude Code access on this Mac expired** instead of
**Quota access unavailable**. In the popover and Settings, a detail line says
that the Claude desktop app does not renew this access and that it updates
after Claude Code runs in Terminal. When the five-hour and seven-day windows
are still recent through the Claude Code status line, they are shown as before
and the explanation appears once, on the Fable line. The status-line helper
now restores the signal dispositions it saved exactly; it runs one command per
process, so its observable behavior is unchanged. Refresh and file-watcher
tests now wait for explicit readiness and end at a time limit instead of
stalling.

Credential renewal is not implemented, and the explanation adds no button,
link, sign-in, or other new action. The status-line bridge receives values
only from interactive terminal Claude Code sessions. Signals the helper does
not forward can still leave the original command running. Native overnight,
quota-reset, sustained unattended, and native macOS 14 acceptance remain
unverified.

### Stale Claude Code status-line values hidden (v0.3.12)

The v0.3.12 changes stop presenting a Claude Code status-line quota
value that was received more than 24 hours ago; it is treated as no value, not
as last known. When the direct Claude quota update is also failing because the
Claude Code access on this Mac has expired, the Claude popover, Settings, and
dashboard show **Quota unavailable** with the existing
**Claude Code access on this Mac expired** explanation instead of a
**Last known quota** received weeks earlier, and the menu bar Claude value
shows **—**. Direct values, status-line values received within the last 24
hours, the widget, JSON export, and quota alerts are unchanged.

Direct last-known values are kept only in memory, so they are lost when
Needlbar restarts. Credential renewal is not implemented. The status-line
bridge receives values only from interactive terminal Claude Code sessions.
Menu bar titles update at the next published snapshot, normally within 5
minutes. Native overnight, quota-reset, sustained unattended, and native
macOS 14 acceptance remain unverified.

### Claude failure diagnostics (v0.3.13)

The v0.3.13 changes add the error code of a failed direct Claude
quota attempt to the existing local diagnostic log entry, and split failures
that were all logged as `otherFailure` into closed origins: an ambiguous
Keychain match, an unrecognized saved credential format, an HTTP 5xx answer
from the usage endpoint, and an unrecognized usage response. The entry stays
in the macOS unified log on this Mac and carries no message, URL, header,
body, token, path, or HTTP status. Nothing visible changes: messages, the
popover, Settings, dashboard, menu bar, widget, JSON export, quota alerts,
and network requests are unchanged.

Credential renewal is not implemented. Direct last-known values are kept only
in memory, so they are lost when Needlbar restarts. The status-line bridge
receives values only from interactive terminal Claude Code sessions. Native
overnight, quota-reset, sustained unattended, and native macOS 14 acceptance
remain unverified.

### Claude Keychain selection and background prompts (v0.3.14)

The v0.3.14 changes make the direct Claude quota update read the
`Claude Code-credentials` Keychain item saved under the macOS login name when
more than one item with that name exists, instead of failing on every update.
Without such an item, the only matching item is still used, and an item that
cannot be identified still fails safely. Background quota updates no longer
show a macOS Keychain access dialog, which used to stop Claude, Codex and
Cursor quota updates until it was answered; when access would need
confirmation, the Claude quota shows **Credential access unavailable**. v0.3.14
has no in-app action to give that confirmation, so that state stays until access
is restored outside the app; Codex and Cursor quota updates are not affected.
Nothing else visible changes.

Credential renewal is not implemented, so expired Claude Code access still
updates only after Claude Code runs in Terminal. Direct last-known values are
kept only in memory, so they are lost when Needlbar restarts. The status-line
bridge receives values only from interactive terminal Claude Code sessions.
Native overnight, quota-reset, sustained unattended, and native macOS 14
acceptance remain unverified.

### Claude quota from the Claude Code usage report (v0.3.15)

The v0.3.15 changes replace how Needlbar gets Claude quota. Needlbar no
longer reads Claude Code's Keychain item or credentials file and no longer calls
the usage endpoint. It runs `/usage` through your installed `claude`
(`~/.local/bin/claude`, `/opt/homebrew/bin/claude` or `/usr/local/bin/claude`,
never through a shell) and reads the documented `usage_report` field, which is
marked experimental. Since 2026-11-16 automatic runs are opt-in and off by default. A run happens
on manual refresh (**Check now**, in the dashboard and in Settings) and, only with automatic checks
turned on and Claude shown, at app start, when automatic checks are turned on or Claude is shown
again, and when a displayed window's reset passes. Since 2026-11-30 there is
no timed run: v0.3.15 also ran `/usage` after 15 minutes without a run and retried 5 to 30
minutes after a failed automatic run, and both are removed. Automatic runs stay at least 5 minutes
apart, and after a failed automatic run they wait out a backoff of 5 to 30 minutes. Since
2026-11-12 a change in Claude Code's local usage records no longer starts a run: each
run makes `claude` scan its session transcripts from the last 7 days, and during use
those changes started a run every 5 minutes. With
automatic checks on, opening the dashboard, by a click on the menu bar item or a tap on the
widget, also starts a run when 5 minutes have passed since the last run started, no run is in
flight and no backoff is active. An open that is refused is dropped, not queued, so nothing
starts later unless the dashboard is opened again. The click that closes the dashboard and
opening Settings start none. A reading stays current for 20 minutes and is then shown as last known with
its checked time, unless the status-line source has a newer value. New usage appears after the
next run: **Check now**, the next app start, the next shown reset, or the next dashboard open. Dashboard opens add at most one run in 5 minutes; apart from
them, with automatic checks on,
that means a few runs a day instead of about 96 in v0.3.15 (up to 288 before 2026-11-12). With
them off, no run starts without a click. A run is
limited to 60 seconds (30 before 2026-11-12, when two runs were stopped at that limit) and 1 MiB of output, works in one fixed folder in the temporary directory that is emptied before each run,
and its output is neither logged nor stored. After any exit Needlbar ends the process group it
started; a process that moved to its own session or group is not covered. The status line remains the second
source and last-known values the third; a newer valid reading wins. A window the
report omits is hidden, not shown as zero. Without Claude Code the app shows
install guidance and the usage link; with no usage available it says it could not check
Claude Code, suggests running `claude` in Terminal to check its sign-in if that continues,
and waits for the next run; since 2026-11-30 there is no automatic retry. It offers no button. A run that reports no plan usage at all is a separate state, described below. Needlbar never runs `claude auth`
and writes no Claude configuration, though Claude Code may renew its own login
during a run, and `claude` itself may show a Keychain prompt. **Allow Keychain
access**, which an earlier unreleased build had, is not included. On one Mac, a local
ad-hoc build ran for about 38 hours to 2026-11-05: all 125 runs in the retained 17 hours of logs
succeeded, with a median of about 4.9 s and a maximum of about 19.3 s, and no Keychain
prompt appeared. One `claude` run then took about 5.2 s of CPU and 454 MB of peak memory.
Runs got slower afterwards. Logs from Developer ID builds on the same Mac showed a median of
about 6.2 s over 140 runs (read on 2026-11-09) and about 8.1 s over 104 runs (read on
2026-11-12), when the longest completed run took 23.1 s and two runs were stopped at the
30-second limit. CPU and memory were not measured again. The cost grows with the amount of
recent Claude Code transcripts, which is why usage-record changes no longer start runs and the
limit is 60 seconds.
Any rate limit on `/usage` has not been measured. Each of those two logs covers about 18
hours; a full weekday on a Developer ID build with automatic checks on was read before the release
(see `docs/STATUS.md`). How it relates to Anthropic's terms is described under
[Claude Code and Anthropic's terms](#claude-code-and-anthropics-terms).

When `/usage` finishes without plan usage, which Claude Code does when it does not consider itself
signed in with a Claude plan (signed out, an API key, usage-based billing), the app shows **Claude
Code didn't report plan usage** with "Claude Code usually shows plan usage only when it's signed in
with a Claude plan. Run claude auth login in Terminal, then choose Check now in Needlbar. API keys
and usage-billed accounts have no plan limits to show." (added 2026-11-20). Until
then such a run read as a changed format and was retried under backoff, while the widget kept the
last value with only its last checked time. Needlbar tells the two apart only when the run named
the `usage` command and returned no `usage_report` key at all; any other missing report still reads
as a changed format. Like a missing Claude Code, this state waits for the next run (**Check now**,
or with automatic checks on the next app start, shown reset or dashboard open). After an earlier reading, the Overview widget dims the
Claude figure and says "Sign in to Claude Code" with the last checked time. Needlbar still never
runs `claude auth` and offers no sign-in button.

### Usage and quota monitoring

Needlbar presents locally aggregated token usage and estimated cost together with provider quota windows and reset times. The dashboard shows the AI providers first. Claude and Codex show remaining quota as a figure and a bar with the time until it resets, and each provider can show usage, cost or connection status instead, as chosen on its Settings page. Rows also show freshness and safe recovery states. Usage and quota are independent refresh streams; a failure in one does not replace a previously valid value with zero.

The last successful Claude and Codex quota reading is kept in a private local file and shown again after Needlbar restarts, with its original checked time, until a new reading arrives. Claude and Codex show it as **Last known**, and the widget shows it dimmed as **Last known** with its checked time, and then "Awaiting fresh reading" once the shown limit has reset. There is no maximum age. With automatic Claude checks off, the Claude value stays as last known until **Check now**. Earlier releases started with no quota value. See [docs/privacy.md](docs/privacy.md) for what the file holds.

The menu bar, the dashboard and the Claude page in Settings show one quota figure for each provider, the lowest limit that is still valid. While that figure is last known, the menu bar draws it dimmed, and its tooltip and VoiceOver label say so with the checked time, for example "Claude 64%, last known, checked 14:05". The panel row and Settings say **Last known** with the time, and the Codex row now does the same. A percent whose limit has reset since it was read is no longer shown: the figure moves to the next limit that is still valid, or to "—" when there is none, and the panel row and Settings say **Awaiting fresh reading**. A lower last-known limit is shown even beside a current higher one, because what remains can only fall until the reset. The widget is unchanged by this part (the 2026-11-30 change); see the widget paragraph above for how it shows a last-known reading.

While its metric is Remaining, the dashboard's Claude row shows the figure, a bar and a caption with the window, the time until it resets and the age of the reading (for example "Session · resets in 3h · checked 12m ago", with the exact time as its tooltip). The Fable percent is at the right of the same line (for example "Fable 8%"), and the **Quota details** disclosure is below. **Quota details** lists the other windows with their own reset times (for example "Weekly 81% · resets in 4d"), then the source, the checked time and Fable's checked time. **Check now**, a **View Claude usage** link and the optional Claude API **Check balance** link are inside it. **Check now** is on the row instead while automatic checks are off (with "Automatic checks are off." and **Turn on**), after a check that failed, and when the row has no reading. While a check runs it reads **Checking…** and is disabled. After a check that failed, if no reading is current, the reason is on the row itself, under the caption, or in its place when there is no reading. A recovery step follows when there is one (Claude Code not found, could not be checked, or reported no plan usage). A reading that is only more than 20 minutes old does not bring it back, because opening the dashboard has already started a check. While the reading is not recent, or came from Claude Code's status line, the usage link is the **Usage** button on the row's action line, and is not repeated in the details. Fable takes a line of its own only when its state differs from the figure's (it carries a failure reason of its own, or only one of the two is last known) or when the caption is too long to share the line; in that last case its line shows only the percent, because the caption above already states the condition. A failed open of the usage page or the billing page shows its message under the link that failed. The earlier layout change did not touch the Claude row for any other metric, the Codex and Cursor rows, Settings, the menu bar or the widget; v0.3.18 redrew every row (see [System monitor](#system-monitor-v030)). Since v0.3.17, **Checking…** also appears in Settings and on the Claude row for every metric, and the Codex row shows sign-in progress.

Settings is a native sidebar window, described under [Settings](#settings-v030), for module and provider visibility, ordering, display metrics, and existing actions. Claude exposes an explicit **View Claude usage** link to its provider-owned usage page; Codex retains its provider-owned browser sign-in action (`codex login`). Needlbar does not implement a second OAuth flow. Cursor has no Needlbar credential or connection workflow.

### Claude passive quota recovery

Claude quota failures retain a prior successful value as **Last known**, with
its actual local **Last checked** time and one allowlisted safe reason. An
initial failure shows **Quota unavailable** without an invented value or reset.
**View Claude usage** opens only `https://claude.ai/settings/usage` after an
explicit click; Needlbar does not launch routine Claude login from this
recovery flow. Background refresh stays non-interactive and Needlbar does not
store provider credentials.

v0.3.4 keeps the same Claude quota status and safe failure reason consistent
between the popover and Settings. It also corrects decoding of the quota
source in diagnostics; it does not add a new login flow or guarantee that
future provider refreshes will always succeed.

### Claude Code status-line quota source (v0.3.5)

Claude Settings includes an explicit, off-by-default connection to Claude
Code's local status line. When connected, Needlbar preserves the configured
status-line command and can report its five-hour and seven-day values as
**Reported by Claude Code**, with the local receipt time. It receives updates
only when Claude Code emits status-line data; it adds no polling request,
login flow, or credential handling. Settings may remain at **Waiting for
Claude Code data** until an event arrives. The receipt time is not a provider
fetch time, and background refresh or continuous freshness is not guaranteed.

Fable remains direct-only, keeps independent freshness, and is never inferred
from the status-line seven-day value. Disconnecting restores the original
status-line settings entry when Needlbar still owns it.

### Compact Claude quota overview (v0.3.6)

The v0.3.6 release presents Claude quota in a compact Overview row:
it shows the current remaining value when fresh, or the retained percentage
with an explicit **Last known** label when the current quota is unavailable.
Source, observation time, unavailable state, reset
verification, and Fable's separate observation time are under a default-
collapsed **Quota details** disclosure; the failure reason was there too until
v0.3.17, which shows it on the row. Fable keeps its independent status.
Expanding the disclosure preserves the dashboard's existing layout behavior.

Refresh and authentication behavior are unchanged.

### Claude API billing link and feasibility harness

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

### System monitor (v0.3.0)

The dashboard shows AI quota first, then one compact row for each enabled system module (CPU, RAM, Disk, Network and Battery) in your saved order. It is 320 points wide, grows to fit its rows when screen space permits, and scrolls only when needed. It hides normal freshness noise and keeps stale or failed states visible without changing the underlying metrics or provider actions. v0.3.0 drew these modules as rings under section headers; v0.3.18 replaced them with the rows described here. The picture at the top of this page shows the dashboard.

AI summaries default to remaining subscription quota (the most constrained
available window), not token totals.

The dashboard uses the OpenAI Blossom for Codex and the Cursor icon. Earlier releases also used Anthropic's Claude logo; since 2026-11-30 Claude is shown with a generic speech-bubble symbol instead.

Saved metric selections are preserved;
tokens and estimated cost remain selectable in Settings. An unavailable quota
is not replaced by a token count, and Cursor retains its Spending dashboard link.

Claude quota details can show Fable weekly remaining and reset when the provider
supplies a supported Fable limit; Fable shares the plan's weekly pool and is not
additional independent capacity. The separate Fable detail appears beneath
Claude when its selected metric is Remaining. It is a percent
on the caption line (for example "Fable 8%"), and a line of its own only when
its state differs from the figure's or when the caption is too long to share
the line. It does not change the menu-bar
headline, snapshot export, or quota notifications. The widget shows the remaining Fable
percent as small text beside the big Claude number (see Widget and quota notifications).
Missing Fable data is shown as unavailable rather than estimated from tokens or the
overall weekly quota.

The dashboard can show all six modules when enabled. CPU has per-core bars. RAM and Disk have a
capacity bar, with the amount used as a tooltip; Disk and Network add a small graph of read and write or
download and upload rates, and Battery shows its state and health. Low and Critical quota use orange and
red; every bar and graph is otherwise one fixed blue, with a grey second series. Configured
visibility controls which rows appear on each surface independently; the
defaults keep CPU, RAM, and AI enabled. Module and provider order is shared
between the menu bar and dashboard, except that AI is always first on the dashboard, while each
provider's display metric is shared between those surfaces. A fixed header and footer surround
content sized for the current screen. Trends retain at most 60 samples in
memory; no system-history database is created. Missing or stale readings are
identified explicitly.

RAM excludes file-backed and purgeable cache from consumed physical memory;
Available is the complement and includes reclaimable memory. Memory uses
GiB/MiB, while storage capacity and transfer rates use decimal GB/MB and KB/s.
Swap comes from macOS, disk throughput uses native counter differences, and
battery health is full-charge capacity divided by design capacity when those
readings exist.

System metrics refresh locally once per second, including while the dashboard
is open. Transfer speed is shown by default in the dashboard. Local and public
IP display have separate settings, both off by default. Local IP shows a primary
address with additional addresses in a disclosure; public-IP lookup, when enabled,
uses only the fixed `https://api64.ipify.org?format=json` endpoint with a
two-second timeout and at least a five-minute in-memory cache. IP values never
enter exports, widgets, notifications, analytics, diagnostics, or provider
requests.

On **Menu Bar & Dashboard**, Settings independently controls menu-bar and dashboard visibility for each
system module and for Claude, Codex, Grok and Gemini. Module and provider ordering
is shared across both surfaces, and provider metrics remain shared as
Remaining, Usage, Cost, or Connection. Existing provider refresh and
browser-login ownership is unchanged.

### Settings (v0.3.0)

Needlbar v0.3.0 introduced Settings as a resizable window with a sidebar page for each module and a Menu bar, Dashboard and Alerts tab bar. v0.3.18 replaced it with a smaller native window, 720 points wide, that opens where you left it. Its sidebar has eight pages: **Menu Bar & Dashboard**; Claude, Codex, Grok and Gemini under **AI providers**; **Notifications**; **Data & Privacy**; and **System Info**. The window's title is the selected page's name. The module pages, the tab bar and the Alerts tab (which only said that system threshold alerts are not available yet) are gone.

**Menu Bar & Dashboard** has a preview of the menu bar at the top, drawn by the menu bar's own renderer, with a caption such as "Showing CPU, RAM and AI. Not shown: Disk, Network, Battery." Under it, **Modules** lists the six modules in the saved order with a checkbox for the menu bar and one for the dashboard, **AI providers** does the same for the four providers, and **Network on the dashboard** has the local and public IP switches. Drag a row to reorder it, or select it and press ⌥⌘↑ or ⌥⌘↓; the context menu has **Move Up** and **Move Down**. **Use compact defaults** resets either surface. The preview derives from the current snapshot and configuration; it does not refresh providers, collect system metrics, make network requests, or start a timer.

Each provider page has a **Value** pop-up (Remaining, Usage, Cost or Connection) and shows where the provider appears. Claude retains its provider-owned usage link, Codex its provider-owned sign-in action, and Cursor (shown as Grok) its Spending action; Data & Privacy retains snapshot export; and Notifications retains the existing global quota-alert preference.

### Local snapshot export

Settings includes **Export snapshot…**, a user-initiated JSON export of the current normalized provider snapshot. It does not refresh, authenticate, access Keychain, or upload data. The export contains only the approved normalized usage, quota, freshness, and safe status fields; it excludes credentials, account identifiers, raw paths/responses, prompts, assistant responses, source code, and raw diagnostics.

### Widget and quota notifications

The released app includes one medium Overview widget backed by a sanitized local projection. The widget does not refresh providers. Quota notifications are off by default, require explicit macOS permission, run only while Needlbar is running, and contain no credentials or raw provider data. They evaluate fresh Claude/Codex quota observations only, use conservative at-most-once local submission state, and do not apply to Cursor quota.

Beside the big Claude number, the widget also shows the remaining Fable
percent as small text, for example `Fable 71%`, when Claude Code's usage report includes a
Fable limit (added 2026-11-13 at the user's request). It has no reset time and no bar, and the
large Claude figure is still the lower of the session and weekly windows, because Fable is
part of the weekly pool. The text is hidden when there is no Fable value or the Claude quota is
unavailable, reads `Fable —` after Fable's own reset until the next reading, and is never
estimated. It sits on the figure's baseline on one line, or on two lines when the column is
narrow, and the figure never shrinks for it. For Fable, the projection carries only that
percent and its reset time. This placement was seen on an installed widget in light and dark on
2026-11-13.

## Native macOS 14 acceptance (maintainer-only)

The public v0.3.17 ZIP is the production artifact for Gallery and entitlement
acceptance checks. The
separately signed fixture-driven artifact is acceptance-only and is not a
release or notarization substitute. It uses no provider account, credential,
network, Rust/C ABI, Keychain, or export data: sanitized fixtures are supplied
externally to the acceptance host. The trusted host signs the artifact before a
read-only guest transfer; credentials and keychains are never created on the
guest.

The bounded harness is run only on a disposable macOS 14 arm64 guest, with
public and acceptance artifacts kept separate:

```bash
make native-acceptance-harness-test
./scripts/native-acceptance-run.sh \
  --public-zip /Users/taejunoh/Developer/LFG/public-artifacts/Needlbar-macos-arm64.zip \
  --acceptance-app /Users/taejunoh/Developer/LFG/native-acceptance-app/Needlbar.app \
  --fixtures-root /Users/taejunoh/Developer/LFG/native-acceptance-input \
  --evidence-root /Users/taejunoh/Developer/LFG/native-acceptance-evidence \
  --case widget-baseline-update
```

Native acceptance remains an external maintainer gate and is not claimed by
the automated local or CI test matrix.

## v0.2.2 local repository analytics

The feature is released and remains local-only; no analytics history is retained after the in-memory state is discarded.

**Analytics…** in the dashboard footer opens a manual, on-demand view over the fixed closed 30-day interval ending at capture time. It uses only automatically observed local Claude, Codex, and Cursor workspaces and reports repository totals, provider/model breakdowns, local commit rows, optional local PR-number metadata, estimated cost, coverage, and **observed active AI-session time**.

Observed active AI-session time is derived from local session timestamps. It is not human coding time, keyboard time, elapsed wall time, or a productivity measure. Commit association is deterministic local time-window metadata, not causal attribution or measured commit cost. Estimated cost is not an invoice or subscription charge. Missing evidence remains visible as partial coverage or Unattributed data rather than becoming zero.

Analytics is manual and local-only: there is no startup scan, timer, watcher, background refresh, remote Git/forge request, provider authentication, network request, backend, database, or analytics history. Analytics does not change the v0.2.0 export schema or v0.2.1 widget/notification behavior.

### Compact Analytics readability (v0.3.1)

The v0.3.1 refinement remains the historical compact-readability release
record for macOS 14 or later on Apple Silicon. The current supported public
distribution is v0.3.17 above. The refinement keeps the existing data semantics while adding:

- colored summary cards;
- full-width, aligned repository rows for name, estimated cost, and tokens;
- expandable repository details that preserve the existing qualifications and
  metrics;
- a separate Unlinked estimate with the visible “Estimated cost · not a bill”
  qualifier; and
- compact partial-status text with individually expandable diagnostics that
  retain each diagnostic’s original unit and caveat.

`make test` passed on 2026-09-10 with 464 Swift tests in 19 suites; see the
[current development status](docs/STATUS.md). Native inspection covers only
the default-light 760 × 520 view so far; the width, appearance, state,
disclosure, scrolling, keyboard, and accessibility interaction matrix remains
pending. See the approved [compact readability design](docs/superpowers/specs/2026-09-10-analytics-compact-readability-design.md).

## Provider support

The fixed provider set is Claude Code, Codex, and Cursor.

| Provider | Local usage source | Quota and recovery boundary |
| --- | --- | --- |
| Claude Code | `~/.claude/projects` and `~/.claude/transcripts` | Quota uses existing provider authentication. Failed refreshes retain a last-known result when available; **View Claude usage** opens the provider-owned usage page only on explicit click. |
| Codex | `~/.codex/sessions` and available archived sessions | Quota uses existing provider authentication and its read-only fallback. |
| Cursor | Existing compatible local cache at `~/.config/tokscale/cursor-cache/usage.csv`; Needlbar does not create or refresh this cache. | Cursor quota is unavailable in Needlbar. **Open Cursor Spending** opens the provider-owned dashboard at `https://cursor.com/dashboard/spending`. |

Provider-local details are documented in the [Claude runbook](docs/providers/claude.md), [Codex runbook](docs/providers/codex.md), and [Cursor runbook](docs/providers/cursor.md).

## Privacy and local-first boundaries

Needlbar has no Needlbar account, backend, hosted sync, cloud analytics service, or telemetry. It reads only the documented local usage sources, and Claude/Codex quota requests go directly to their providers when applicable. Needlbar displays normalized counts, estimated costs, quota percentages, reset timestamps, freshness, and safe error states—not conversation or source content.

Needlbar does not use Cursor credentials, cookies, private endpoints, or remote usage hydration.

Needlbar never uploads token history, prompts, assistant responses, source code, raw paths, account identifiers, or provider credentials. Raw provider responses and credentials stay out of Swift state, diagnostics, logs, and bridge errors. Analytics has no database.

See [the privacy policy](docs/privacy.md) for the complete data-handling policy.

### Claude Code and Anthropic's terms

Needlbar does not include, install, modify or host Claude Code. If Claude Code is installed,
Needlbar starts that copy of `claude` on the same Mac to run `/usage`. It runs the installed
binary unmodified, under the user's own sign-in, with fixed arguments (hooks and MCP servers off)
and a minimal environment. Needlbar keeps only the rate-limit rows of its usage report and
discards the rest. Needlbar has no Claude sign-in. It does not read, store or pass on Claude credentials or session tokens, and it does
not pay for, resell or route anyone's Claude usage.

Needlbar runs `claude` without a click only if you turn that on. It is off by default, including
after an update, and Needlbar asks once. While it is off, Needlbar starts `claude` only when you
click Check now. While it is on, it runs `/usage` when Needlbar starts, when you turn it
on or show Claude again, and after a shown limit resets. It
also runs when you open the dashboard, at most once in 5 minutes, and an open that comes sooner
is dropped rather than run later. Since 2026-11-30
there is no timed run and no automatic retry after a failure; earlier releases also ran about every 15
minutes and 5 to 30 minutes after a failed automatic run. Automatic runs pause while Claude is hidden from both the menu bar
and the dashboard. Turning it off stops new automatic runs; one already started is stopped at 60
seconds at the latest.

Anthropic's [legal and compliance page](https://code.claude.com/docs/en/legal-and-compliance)
requires its Commercial Terms for "preinstalling or running Claude Code in your products or
services", with hosted sandboxes and agent infrastructure as examples. As of 2026-11-15 it does
not say whether a local app starting a user's own installed CLI is covered. Our reading is that
it is not covered. If it is covered, that section requires the Commercial Terms as well as its
conditions. Needlbar meets the conditions (the binary runs unmodified, and each user signs in with
their own account). We asked Anthropic Support on 2026-11-25. On 2026-11-30 Support replied that
it cannot give a compliance ruling and pointed to the legal page's sales contact. That form does
not accept personal email addresses and serves only large deployments, so on 2026-11-30 we asked
Support to pass the question to the team that handles the terms. Support's reply is not
Anthropic's confirmation either way.

Anthropic's [Consumer Terms](https://www.anthropic.com/legal/consumer-terms) restrict access
"through automated or non-human means" unless Anthropic explicitly permits it, and its plan limits
assume ordinary, individual usage. Support's reply quoted both and did not give permission or a
recommended frequency. So, since 2026-11-30, Needlbar no longer runs `claude` on a timer: with
automatic checks on, a run follows only an event (app start, turning checks on or showing Claude
again, a shown limit resetting), which is a few runs a day rather than about 96. The run on
opening the dashboard is one more event of that kind: it follows
a person opening the panel, at most once in 5 minutes, and only with automatic checks on. We have asked
Anthropic, through Support, whether these remaining runs are within the terms. Until Anthropic answers, this
is our reading, not Anthropic's confirmation. If Anthropic objects, a later release will stop
running `claude` without a click and keep Check now, the status-line source, last-known values
and the usage link.

Needlbar no longer shows Anthropic's Claude logo (since 2026-11-30). The
legal page allows saying in plain text that a product runs Claude Code, and requires written
permission for other uses of Anthropic's names and logos; Claude is now shown with a generic
symbol.

Needlbar is an independent project. It is not made, endorsed or sponsored by Anthropic, and it
is not affiliated with Anthropic. Claude and Claude Code are trademarks of Anthropic.

## Development

Swift 6-compatible Xcode and a Rust toolchain with Cargo are required. From a checkout:

```bash
git submodule update --init --recursive
source "$HOME/.cargo/env"  # when Rust was installed with rustup
make test
make run
make package
make smoke
```

`make test` is the project-wide verification command. `make package` and `make smoke` cover a local arm64 ad-hoc evaluation bundle. Local development does not perform release signing, notarization, stapling, or GitHub publication.

## Known limitations and documentation

- The public artifact requires Apple Silicon (`arm64`) and macOS 14 or later; Intel packaging is not supported.
- Cursor quota is unavailable inside Needlbar; use **Open Cursor Spending**.
- Analytics is a manual, bounded local analysis with best-effort local Git/PR metadata and no retained history.
- Native signed macOS 14 arm64 Widget Gallery/App Group and notification-permission acceptance still require external evidence; the local macOS 26 build is not that acceptance.

Read the [architecture guide](docs/architecture.md) for layer ownership and data flow, the [privacy policy](docs/privacy.md) for local reads and redaction, and the [Claude](docs/providers/claude.md), [Codex](docs/providers/codex.md), and [Cursor](docs/providers/cursor.md) runbooks for provider-specific sources and recovery.

For project security boundaries, see [SECURITY.md](SECURITY.md). For contributor setup and implementation rules, see [CONTRIBUTING.md](CONTRIBUTING.md), [AGENTS.md](AGENTS.md), and the [current development status](docs/STATUS.md). The approved [base design specification](docs/superpowers/specs/2026-08-13-needlbar-v0.1-design.md) and [implementation plan](docs/superpowers/plans/2026-08-13-needlbar-v0.1.md) provide the product and architecture contract.

The v0.3 system-monitor design and implementation plan are [documented here](docs/superpowers/specs/2026-09-02-needlbar-v0.3-system-monitor-design.md) and [here](docs/superpowers/plans/2026-09-02-needlbar-v0.3-system-monitor.md). Native macOS 14 Widget Gallery/App Group and notification-permission acceptance remains an external maintainer gate and is not claimed by the local test matrix.

The screenshot-driven dashboard refinement is documented in its
[design amendment](docs/superpowers/specs/2026-09-02-dashboard-readability-design.md)
and [implementation plan](docs/superpowers/plans/2026-09-02-dashboard-readability.md).

## Credits and licenses

Needlbar embeds the pinned [Tokscale/tokscale-core](https://github.com/Nanako0129/tokscale-core) usage engine. `tokscale-core` is Copyright (c) 2025 Junho Yeo and is licensed under the MIT License; its complete notice is retained in [`vendor/tokscale-core/LICENSE`](vendor/tokscale-core/LICENSE) and packaged apps at [`Resources/ThirdPartyNotices.txt`](Resources/ThirdPartyNotices.txt), which is copied into `Needlbar.app/Contents/Resources/ThirdPartyNotices.txt`.

Needlbar-owned source is licensed under the MIT License; see [`LICENSE`](LICENSE).
