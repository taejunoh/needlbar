# How Needlbar's features work

This page describes the current release. [Release notes](releases/) list what changed in each version,
and each provider has its own page: [Claude](providers/claude.md), [Codex](providers/codex.md),
[Cursor, shown as Grok](providers/cursor.md) and [Gemini](providers/gemini.md).

## Dashboard

Click the menu bar item to open the dashboard. Esc, ⌘W, or a click on the item or anywhere outside closes it, ⌘, opens
Settings and ⌘Q quits Needlbar. It is 320 points wide, grows to fit its rows, and scrolls only when the
screen is too short. **Settings…**, **Analytics…** and **Quit Needlbar** are at the bottom.

AI providers are always at the top. CPU, RAM, Disk, Network and Battery follow, one compact row each, in
your saved order. CPU has per-core bars. RAM and Disk have a capacity bar with the amount used as a
tooltip. Disk and Network add a small graph of their rates, and Battery shows its state and health. Bars and
graphs use one fixed blue, with a grey second series; orange and red appear only for warnings.

## Quota figures

Claude and Codex show remaining quota by default: a large figure, a bar, and the time until the limit
resets. A Claude reading also shows its age. Each provider can show usage, cost or connection status
instead.

- **One figure everywhere.** The menu bar, the dashboard and Settings show the same figure for a provider:
  the lowest limit that is still valid. A lower last-known limit is shown even beside a higher current one,
  because what remains can only fall until the reset.
- **Low and Critical.** The name is marked **Low** under 20% and **Critical** under 10%. On the
  dashboard only a current reading is marked; the widget also marks a last-known one.
- **Last known.** When a check fails or a reading gets old, the last value stays, with the time it was
  checked. The menu bar draws it dimmed, its VoiceOver label says so, and the dashboard shows the time. There is no maximum age.
- **Awaiting fresh reading.** In the menu bar, the dashboard and Settings, a percent whose limit has reset
  since it was read is dropped, and the figure moves to the next valid limit, or to "—". The widget keeps the
  old percent, dimmed, with this label.
- **After a restart.** The last successful Claude and Codex readings are kept in a private local file and
  shown again as last known. [Privacy](privacy.md) says what the file holds.
- **Never guessed.** Missing quota is shown as unavailable, not as zero and not as a token count. Usage and
  quota refresh separately, so a failure in one does not clear the other.

**Quota details** under Claude lists its other limits, the source and the checked time. Fable is a
Claude model with its own weekly limit; when Claude reports one, its percent is beside the main figure. Fable
shares the weekly pool, so it is not extra capacity.
When and how Claude is checked is on the [Claude page](providers/claude.md#running-usage).

## System readings

System readings refresh once a second, on this Mac only. Graphs keep at most 60 samples in memory, and no
history is saved. Missing or old readings say so.

- **RAM** used excludes file-backed and purgeable cache. Available includes memory macOS can reclaim.
- **Units:** memory uses GiB and MiB; storage and transfer rates use decimal GB, MB and KB/s.
- **Battery health** is full-charge capacity divided by design capacity, when the Mac reports both.
- **IP addresses** are off by default. Local and public IP have separate switches. The public address comes
  only from `https://api64.ipify.org?format=json`, with a two-second timeout. An answer is kept
  for at least five minutes; after a failed request Needlbar waits 60 seconds before it tries again. A slow
  answer does not delay the other readings. IP addresses never enter exports, widgets, notifications,
  analytics, diagnostics or provider requests.

## Settings

The window has eight pages: **Menu Bar & Dashboard**; Claude, Codex, Grok and Gemini; **Notifications**;
**Data & Privacy**; and **System Info**.

- **Menu Bar & Dashboard** has a preview of the menu bar, and a checkbox for the menu bar and one for the
  dashboard beside each module and provider. CPU, RAM and AI are on by default. Drag a row to reorder it, or
  select it and press ⌥⌘↑ or ⌥⌘↓; the context menu has **Move Up** and **Move Down**. The order is shared by
  both places, except that AI is always first on the dashboard. **Use compact defaults** resets either one.
- **Provider pages** have a **Value** pop-up: Remaining, Usage, Cost or Connection.
- **System Info** lists facts about your Mac, such as the processor, memory, disk size and network
  interface names. You can select and copy them.

The menu bar shows up to three modules, fewer when space is short. AI keeps its place when a provider is shown
there. The caption under the preview in Settings names what is not shown.

## Widget

There is one medium widget, with Claude and Codex quota, and today's tokens and estimated cost across all
four providers. It shows
what the app last read and does not refresh providers itself. Last-known values are dimmed, with their time.
Tapping the widget opens the dashboard, which can start a Claude check when automatic checks are on.

Fable's percent is small text beside the Claude figure, without a reset time or a bar. It is hidden when there
is no Fable value or Claude quota is unavailable, and reads "Fable —" after Fable's own reset until the next
reading.

## Notifications

Quota notifications are off by default and need macOS permission. You get one when a Claude or Codex limit
falls to 20% or less, and again at 10% or less. Fable has no alert. They run only while Needlbar is running,
use fresh Claude and Codex readings only, and hold no credentials or raw provider data.

## Analytics

**Analytics…** opens a separate window with the last 30 days of local Claude, Codex and Cursor sessions:
totals by repository, provider and model, local commits, pull request numbers found in commit messages,
estimated cost, and observed active AI-session time. It runs only when you open it or choose **Refresh**. It
reads local Git data only, makes no network request, and keeps no history.

- **Active AI-session time** comes from session timestamps. It is not coding time or a productivity measure.
- **Commits** are matched to sessions by time. That does not show that a session produced a commit, or what
  the commit cost.
- **Estimated cost** uses the price lists already saved on this Mac. It is not an invoice or a subscription charge.
- **Missing evidence** stays visible as partial coverage or Unattributed, not as zero.

## Snapshot export

**Export snapshot…** on the **Data & Privacy** page saves the current usage, quota and status values as a JSON
file where you choose. It does not refresh, sign in or upload anything. Gemini and Claude's Fable limit are not included. The file holds no
credentials, account identifiers, file paths, prompts, responses or source code.
