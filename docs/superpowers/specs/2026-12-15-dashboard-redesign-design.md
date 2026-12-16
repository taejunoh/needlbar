# Dashboard and Settings redesign ("Instrument rows")

Date: 2026-12-15. Status: approved, built in the order of section 8. Code references are to
main at `1e29739`.
Mockups: `docs/design/2026-12-dashboard-directions/mockups.html` (A1 to A6, S1 to S3). The two
directions not chosen are in that folder's README.

## 0. Approved decisions (2026-12-15)

1. The "Instrument rows" dashboard.
2. AI is always first on the dashboard. The menu bar keeps the saved order.
3. The hardware facts in Settings become one read-only System Info page.
4. The dashboard marks a quota below 20% Low and below 10% Critical, as the widget does.
5. A small spinner beside the provider's name while a check runs and Check now is not on the row. This
   amends the 2026-12-01 rule that only the Check now button says "Checking…".
6. CPU Idle goes away; RAM and Disk "used" amounts move to the tooltip and the VoiceOver value. "Free"
   stays on the row.
7. Data uses one blue, with grey for a second series. Orange and red mean status only.
8. The three points in section 10.

## 1. Rules

**Panel width: 320 pt** (today 312). Side padding 16, content width 288, which splits into the
alignment the rows use (136 + 12 + 140) on a 4 pt grid. One constant changes
(`SystemDashboardPanelSizing.width`).

**Height budget.** The panel may use the screen's visible height minus 24 pt
(`verticalScreenAllowanceInset`). With the Dock showing that is about 782 pt at 1440 x 900 and about
682 pt at 1280 x 800. Rule: **every module on plus four providers, in the normal state, is at most
680 pt.** Anything taller (IP rows, open details, failure text) scrolls the middle; header and
footer stay fixed, as today.

**AI first and the saved order.**

- The AI zone is structurally first. The position of `ai` in the saved order
  (`needlbar.systemMonitor.order`) no longer affects the dashboard.
- The saved order still orders the five system modules on the dashboard (the saved order with `ai`
  removed) and the whole menu bar, AI included.
- Nothing is migrated or written. `MonitorModuleID.defaultOrder` is unchanged.
- Provider order (`aiOrder`) is honoured as saved. Rows are never re-sorted by how much is left.
- Visibility is unchanged: `dashboardVisibleModules` without `ai` hides the whole AI zone; a
  provider with `dashboardVisible` off has no row.

**Colour.**

- Warning and error colours mean status only and always come with a symbol and a word.
- Data has one colour, `data`. A second series in the same chart is `dataSecondary` and also
  differs in form: series 1 is a 1.5 pt line with a 12% area fill, series 2 a 1 pt line with no fill.
- Data colours are fixed values, not the system accent, so an orange or red accent cannot make a
  bar read as a warning.
- Providers have no colour. Identity is the monochrome icon plus the name.
- The panel's text buttons use `action`, a fixed blue. The panel opens without activating the app,
  where AppKit draws the system accent as grey, and the buttons then look like captions (seen on the
  installed build, 2026-12-16). In the Settings window the system accent appears where AppKit puts it:
  buttons, switches, the sidebar selection.

**How a quota is drawn.** A figure (whole percent remaining), a 6 pt capsule bar whose fill is the
remaining fraction, and a caption with the window name and reset countdown: the widget's
vocabulary. Below 20% is Low (`statusWarning`, `exclamationmark.triangle.fill`, "Low"); below 10% is
Critical (`statusError`, `xmark.octagon.fill`, "Critical"). The level is computed from the whole
percent shown, with `WidgetPresentation.remainingLevel(percent:)`. The figure stays in the primary
text colour; the bar fill and the mark carry the colour. As on the widget, a row states no level
when it has no figure, when its limit has reset since the reading, or while the reason is "Claude
Code didn't report plan usage".

**Reset and age.** Reset is a countdown ("resets in 3h", "resets in 6d", "resets in <1h";
`WidgetPresentation.countdown`), omitted when the reset time is unknown. Age is relative ("checked
12m ago"; `QuotaAgeFormatter`) with the absolute time as the tooltip. The window name is the fixed
name from `QuotaWindowTitles`, never a provider-supplied title; without one the caption starts at
the countdown.

**Last known.** The figure and the bar at `lastKnownOpacity`, and the caption starts "Last known".
No warning colour. This changes one rule: today a last-known quota also shows the warning word
"Stale" beside the caption (`DashboardReadabilityPolicy.providerStatus`). After this change a stale
quota stream alone produces no mark; a stale usage stream, sign-in and error still do.

**No section labels.** A full-width hairline separates the zones. VoiceOver gets two headings.

**Where each function lives.**

| Function | Where |
|---|---|
| Check now | Claude row action line when automatic checks are off, after a failure, or with no reading; otherwise inside Quota details (rule `checkNowOnRow`, unchanged) |
| Turn on | Claude row action line, beside Check now, while automatic checks are off |
| View Claude usage | Claude row action line with its existing short title "Usage" when the row has no current reading or the reading is from the status line; otherwise inside Quota details with its full title (rule `claudeUsageLinkInDetails`, unchanged) |
| Check balance, Retry | Claude: inside Quota details. Codex: on the row's action line |
| Quota details | Disclosure at the start of the Claude row's action line |
| Sign in with ChatGPT | Codex row action line; disabled with "Continue in browser…" or "Verifying…" while it runs |
| Open Grok Spending | Grok row action line |
| Local IP, Additional addresses, Public IP | Under the Network row, when turned on in Settings |
| Settings…, Analytics…, Quit Needlbar | Footer; ⌘, and ⌘Q unchanged |

Action buttons move off the figure line onto the action line, so the figures form one column.

## 2. Tokens

Values live in one new file in `Sources/NeedlbarWidgetSupport` (plain numbers, Foundation only),
because the widget is compiled from that folder and cannot link the app; `WidgetStatusPalette`
lives there for the same reason.

| Type role | Size/line | Weight | Used for |
|---|---|---|---|
| `figure` | 24/28 | semibold, tabular | Quota percent in a provider row |
| `value` | 17/22 | semibold, tabular | System readouts, a plain row's figure |
| `title` | 13/16 | semibold | Provider name, header |
| `body` | 13/16 | regular (medium for system labels) | System labels, Settings rows |
| `label` | 11/14 | regular; semibold + tabular for inline values | Captions, legends, details, footer, panel buttons |

Spacing: 2, 4, 8, 12, 16 in the panel; 20 in Settings. Row vertical padding 8.
Radii: capsule for bars; 6 for hover backgrounds and the sparkline plot; 18 for the panel (existing).
Sizes: bar 6, sparkline lines 1.5 and 1, hairline 1, provider icon 18, header glyph 16, click
target at least 24 high.

| Colour | Light | Dark | Increase Contrast | Notes |
|---|---|---|---|---|
| `data` | `#2347D9` | `#7C97FF` | same | Brand cobalt. On the panel: 5.5:1 or better light, 4.3:1 or better dark |
| `action` | `#2347D9` | `#9DB2FF` | same | Text buttons in the panel. 6.3:1 light, 5.6:1 dark |
| `dataSecondary` | black 45% | white 40% | 60% | Second series only. 3.2:1 or better |
| `track` | black 10% | white 10% | black 20% in light, white 10% in dark | Empty part of a bar. Fill against track: 4.4:1 light, 3.1:1 dark. Dark keeps 10% under Increase Contrast: a 20% white track drops the cobalt bar to 2.28:1 |
| `plot` | black 4.5% | white 4.5% | 8% | Sparkline background (existing value) |
| `statusWarning` | `#8F4400` | `#FF9F0A` | same | Existing `WidgetStatusPalette.warning`. Text and bar fill |
| `statusError` | `#A8231C` | `#FF9A90` | same | Existing `WidgetStatusPalette.error`. Text and bar fill |
| `lastKnownOpacity` | 0.55 | 0.55 | 0.70 | The menu bar's value. A 24 pt figure at 0.55 is 3.5:1 light, 3.9:1 dark |
| text, hairline, hover | system label colours, separator, primary 8% (pressed 14%) | | system | Existing |

Contrast was computed against the worst backdrops PR #100 measured (`#F2F2F2`, `#393939`).

The widget already uses `statusWarning`, `statusError`, the 20/10 thresholds and a bar. It keeps its
own 36 pt figure and its own last-known opacity (0.45); see section 10.

## 3. Sample data

For fixtures, previews and screenshots.

| Item | Value |
|---|---|
| Claude | 72%, Session, resets in 3h, checked 12m ago. Weekly 81%, resets in 4d. Fable weekly 54%, resets in 3d |
| Codex | 61%, Primary, resets in 2h |
| Gemini | 1.28M, "Tokens today" |
| Grok | no quota; "Open Grok Spending" |
| CPU | 21%. 14 cores: 44, 36, 31, 27, 38, 22, 26, 18, 14, 11, 9, 7, 6, 5 |
| RAM | 64%. 11.5 GiB free, Swap 1.2 GiB, Pressure normal. 20.5 GiB used of 32.0 GiB |
| Disk | 41%. Macintosh HD, 586.7 GB free, 407.7 GB used of 994.4 GB. Read 1.2 MB/s, Write 431.5 KB/s |
| Network | Download 142 KB/s, Upload 18 KB/s. Local IP 192.168.0.12, additional fe80::1c2a:44ff:fe10:9b3e, Public IP 203.0.113.7 |
| Battery | 100%, Plugged in, Health 96% |
| Menu bar item | "CPU / 21%", "RAM / 64%", "Claude +1 / 72%", "+3" |
| System Info | CPU: Apple M4 Pro; 14 physical, 14 logical; Performance · 10 cores, Efficiency · 4 cores. Memory: Total 32.0 GiB, Compressed 3.1 GiB, Wired 2.4 GiB, Swap 1.2 GiB, Pressure Normal. Disk: Macintosh HD, Total 994.4 GB. Network: en0 · utun3. Sampled Dec 15, 2026 at 2:05 PM |

## 4. Dashboard

Order, top to bottom: header, hairline, AI zone, hairline, system zone, hairline, footer.

### 4.1 Header (36 high)

Padding 16. Gauge glyph 16 x 16 in `data`, gap 8, "Needlbar" in `title`. The "System dashboard"
subtitle is removed.

### 4.2 AI zone

Zone padding 4 top and bottom. Rows in `aiOrder`. No dividers between rows. With no provider
shown: "No providers selected for the dashboard." in `label` secondary, zone 40 high.

**Quota row** (metric Remaining and a quota source: Claude, Codex). x is inside the 288 width.

| Part | Height | Content |
|---|---|---|
| Padding | 8 | |
| Line 1 | 28 | Icon 18 x 18 at x 0. Name in `title` at x 26. Mark slot 8 after the name, `label` medium: at most one status mark, then the checking indicator. Figure in `figure`, right-aligned at x 288, on the name's baseline |
| Gap | 4 | |
| Bar | 6 | x 0 to 288. `track`; fill from the left, width = remaining fraction, in `data` |
| Gap | 4 | |
| Line 2 | 14 | `label` secondary. Left: the caption. Right (Claude): "Fable" secondary + "54%" semibold primary, gap 4 |
| Reason lines | 4 + 14 each | Only in the states of section 5 |
| Gap | 4 | |
| Line 3 | 16 | Action line, `label`. Only when the row has a disclosure or a button |
| Padding | 8 | |

Claude, normal: 92 high. Codex, normal: 72 high (92 with the API billing link on).

Action line, left to right, 16 apart: the disclosure "› Quota details" (secondary; the whole label
is the click target), then buttons in `action`. The longest, "› Quota details, Check now,
Turn on, Usage", is about 255 wide. Codex's API billing link is "OpenAI API" in secondary, gap 8,
then "Check balance": the label is needed, because under a subscription bar a bare "Check balance"
reads as that subscription's balance.

Caption fallback when line 2 is too narrow: drop the word "checked"; then move Fable to its own
line under the caption (the existing `ViewThatFits` rule and `FableQuotaDetail.placement`).

**Plain row** (another metric, or no quota: Gemini, Grok).

| Part | Height | Content |
|---|---|---|
| Padding | 8 | |
| Line 1 | 22 | Icon and name as above. Figure in `value`, right-aligned |
| Gap | 2 | |
| Line 2 | 14 | `label` secondary caption ("Tokens today", "Estimated cost today", "Connection") |
| Line 3 (optional) | 4 + 16 | Action line |
| Padding | 8 | |

54 high, 74 with an action line. Claude with a metric other than Remaining is a plain row that
keeps today's quota lines (source, last known, reason, last checked) in `label` secondary under the
caption, and "Check now", "Turn on" and "Usage" on the action line; it has no disclosure, as today.

**Quota details, open** (Claude), under line 3:

```
gap 4
Weekly                      81% · resets in 4d   window lines: name secondary, value semibold,
Fable weekly                54% · resets in 3d   note secondary; right-aligned
Claude usage                                     source, secondary
Last checked Dec 15, 2026 at 2:05 PM             secondary
gap 8
Check now    View Claude usage                   buttons, `action`
gap 4
Claude API                        Check balance  only with "Show API billing link" on
gap 4
```

Lines are 14 high with 2 between them; the two button lines are 16. Adds 114 (94 without the API
line).

- Window lines: Session and Weekly except the window the figure shows, then Fable weekly. The note
  is the countdown for a current reading, "Last known" for a last-known one, and for a window whose
  limit has reset the value is "—" and the note "Awaiting fresh reading". The tooltip is the
  absolute reset time. This replaces today's bare "Resets <date>" line, and is the "other windows
  in details" refinement HANDOFF lists as approved and separate.
- The other existing lines stay when they apply: "Last known · 72% remaining", "Quota unavailable",
  "Received locally <time>" in place of "Last checked", "Fable checked <time>".
- Whichever of Check now and the usage link is on the row is not repeated here (unchanged).

**Checking indicator.** While a check runs and Check now is not on the row, the mark slot shows a
10 pt spinner and "Checking…" in secondary, after any status mark. The row's height does not
change. When Check now is on the row, the button alone shows it (existing).

### 4.3 System zone

Zone padding 4 top and bottom. One row per visible system module in the saved order, inset
hairlines (16 each side) between rows, row padding 8.

Line 1 columns: label at x 0 (`body` medium, 72 wide), value at x 72 (`value`, 64 wide), right
region x 148 to 288 (140 wide).

| Row | Height | Line 1 (22) | Below line 1 |
|---|---|---|---|
| CPU | 38 | "CPU", "21%". Right: per-core bars 140 x 20, gap 2, radius 2, `track`, fill from the bottom in `data` | nothing |
| RAM | 54 | "RAM", "64%". Right: capacity bar 140 x 6, fill = used | gap 2, line (14, `label` secondary): left "11.5 GiB free · Swap 1.2 GiB", right "Pressure normal" |
| Disk | 86 | "Disk", "41%". Right: capacity bar 140 x 6 | gap 2, line: "Macintosh HD · 586.7 GB free". Gap 4, I/O band |
| Network | 68 | "Network". No value | gap 2, transfer band. Then IP rows if on |
| Battery | 38 | "Battery", "100%". Right: "Plugged in · Health 96%", `label` secondary, right-aligned | nothing |

**Band** (Disk I/O, Network), 28 high. Left, x 0 to 136: two legend lines of 14, each a 6 pt dot in
the series colour, gap 6, the name in `label` secondary ("Read", "Write"; "Download", "Upload"),
the rate in `label` semibold right-aligned at x 136. Right, x 148 to 288: sparkline 140 x 28 on
`plot`, radius 6; series 1 (Read, Download) in `data`, series 2 in `dataSecondary`.

**IP rows.** Gap 4 before each, 16 high, `label`: "Local IP" secondary and the address
right-aligned, selectable; the disclosure "› Additional addresses" (open: one address per line,
monospaced, selectable); "Public IP". All three closed add 60.

**States.**

- Stale: the value at `lastKnownOpacity`; the right region of line 1 shows the warning status line
  "Stale" in place of the bar, the per-core bars or the battery text; a band's sparkline at
  `lastKnownOpacity`. The height does not change.
- No battery or no reading: "Battery", "—" in secondary, right region "Unavailable". The row is not
  hidden automatically. Health unknown: "Plugged in · Health —".
- Pressure warning or critical: the right end of the RAM line becomes the warning status line
  "Pressure warning" or "Pressure critical" (`StatusTone.memoryPressure`).
- Every system module hidden: the zone and its hairline are absent.

**What changed from today.** CPU Idle is dropped. RAM "used of total" and Disk "used of total" are
the tooltip of the whole line and part of its VoiceOver value. Download, Upload and battery Level are shown
once instead of twice. The rings and the blue, purple, cyan, green and orange are gone.

### 4.4 Footer (36 high)

Padding 8. Three text buttons in `label` medium, 24 high, 8 horizontal padding, hover and pressed
backgrounds at radius 6: "Settings…", "Analytics…", spacer, "Quit Needlbar".

### 4.5 Heights

| Configuration | Height |
|---|---|
| Claude, Codex, Gemini, five system modules | 36 + 1 + 226 + 1 + 296 + 1 + 36 = **597** |
| Plus Grok with its button | 671 |
| Four providers, IP rows on | 731 (fits 1440 x 900; scrolls at 1280 x 800) |
| First row, Quota details open with the API line | 711 |
| AI only | 300 |
| System only | 370 |
| Claude only, five system modules | 471 |

Today's panel with the first row's content is about 864.

## 5. State copy

Existing copy unless marked "new". "dim" is `lastKnownOpacity`. Reason lines sit between the
caption and the action line: the reason as a warning status line, its detail in secondary, wrapping
at 288. A failed link ("Couldn't open Claude usage. Try again.") is an error status line under the
action line. A row shows one status mark at most. A sign-in or an error wins over Critical, which wins over Low, which wins over a stale usage stream. The reason: a red or orange bar must never stand beside a word that does not explain it, and "Stale" does not explain a bar. VoiceOver speaks "low" or "critical" whenever the bar has that level, then the status, whichever of them the mark shows.

### Claude (metric Remaining)

| # | State | Figure | Bar | Mark | Caption | Fable | Reason lines | Action line |
|---|---|---|---|---|---|---|---|---|
| 1 | Current | 72% | 72%, `data` | none | Session · resets in 3h · checked 12m ago | Fable 54% | none | › Quota details |
| 2 | Last known | 72% dim | dim | none | Last known · checked 2h ago | Fable 54% | none | › Quota details, Usage |
| 3 | Awaiting reset | — | empty track | none | Awaiting fresh reading | Fable 54% | none | › Quota details, Check now, Usage |
| 4 | Low | 14% | `statusWarning` | Low | Session · resets in 1h · checked 3m ago | Fable 54% | none | › Quota details |
| 5 | Critical | 6% | `statusError` | Critical | Session · resets in <1h · checked just now | Fable 31% | none | › Quota details |
| 6 | Sign-in needed | 72% dim | dim, no level | none | Last known · checked 1d ago | Fable 54% | "Claude Code didn't report plan usage" and its existing detail text | › Quota details, Check now, Usage |
| 7a | Check running, Check now on the row | unchanged | unchanged | unchanged | unchanged | unchanged | unchanged | Check now reads "Checking…" with a spinner, disabled |
| 7b | Check running, Check now in details | unchanged | unchanged | spinner + "Checking…" (new) | unchanged | unchanged | unchanged | unchanged; the button inside open details also reads "Checking…" |
| 8 | Check failed | 72% dim | dim | none | Last known · checked 2h ago | Fable 54% | "Could not check Claude Code"; "If this continues, run claude in Terminal to check its sign-in." | › Quota details, Check now, Usage |
| 8b | Check failed, no reading | — | empty track | none | Warning: "Could not check Claude Code" (the reason is the caption) | Fable — | the detail line | › Quota details, Check now, Usage |
| 9 | Never checked | — | empty track | none | Not checked yet | Fable — | none | › Quota details, Check now, Usage |
| 9b | No reading, checked before | — | empty track | none | No current reading | Fable — | none | › Quota details, Check now, Usage |
| 10 | Automatic checks off | 72% dim | dim | none | Last known · checked 2h ago | Fable 54% | Secondary: "Automatic checks are off." | › Quota details, Check now, Turn on, Usage |

- Fable on a line of its own (its state differs from the figure's) reads "Fable · Last known" in
  secondary, with no symbol, no "Stale" and no orange, as one VoiceOver element. An error, a sign-in
  and the plan-usage reason stay warnings ("Fable · Last known · Error").
- A Fable window whose limit has reset since it was read is superseded like Session and Weekly (the
  rule of `ProviderQuotaFigureSelector.isSupersededByReset`): "Fable —" on the row and "Awaiting fresh
  reading" in the details line.
- Other reasons use row 8's slot: "Quota access unavailable", "Connection unavailable",
  "Temporarily limited", "Could not update quota", "Install Claude Code to see quota", "Could not
  read Claude Code's usage report".
- When one window has reset and another still shows, the figure is the other window's and one more
  secondary line reads "Session · Awaiting fresh reading" (existing).
- New against the 2026-12-01 row: the window name and countdown replace "Quota remaining" in the
  caption; the short usage button sits on the action line instead of the figure line.

### Codex (metric Remaining)

| # | State | Figure | Bar | Mark | Caption | Reason lines | Action line |
|---|---|---|---|---|---|---|---|
| 11 | Current | 61% | 61%, `data` | none | Primary · resets in 2h | none | none; "OpenAI API", "Check balance" when the link is on |
| 12 | Last known | 61% dim | dim | none | Last known · checked 40m ago (new: relative age; today a full date) | none | as 11 |
| 12b | Awaiting reset | — or the other window | empty track | none | Awaiting fresh reading, or "Secondary · Awaiting fresh reading" as a second line | none | as 11 |
| 12c | No reading, no sign-in, no error | — | empty track | none | No current reading | none | as 11 |
| 13 | Sign-in needed | — | empty track | Sign-in required | no caption line | none | Sign in with ChatGPT |
| 14 | Sign-in running | — | empty track | Sign-in required | no caption line | none | The button disabled: "Continue in browser…", then "Verifying…" |
| 15 | Sign-in failed | — | empty track | Sign-in required | no caption line | Error: "Login timed out." (or "CLI not found.", "Login could not start.", "Login incomplete.", "Could not verify the connection.") | Sign in with ChatGPT |
| 15b | Error | — | empty track | Error | no caption line | none | as 11 |

Low and Critical apply to Codex as rows 4 and 5.

### Others

| # | State | Row |
|---|---|---|
| 16 | Usage-only provider (Gemini) | Plain row: "1.28M", "Tokens today". Usage stale: the mark "Stale" |
| 17 | No quota (Grok) | Plain row: "—", caption "Quota is in Grok Spending" (new; today "Quota remaining" under a dash), action "Open Grok Spending" |
| 18 | Two abnormal streams | The existing compact phrase as the mark, e.g. "Usage stale · Quota error" |

## 6. Settings window

### 6.1 Pattern and window

A sidebar `List(selection:)` in the sidebar style and a grouped `Form` for the selected page, in the
existing AppKit window. A plain two-pane layout, not `NavigationSplitView`, so no sidebar toggle or
toolbar appears. Native controls only; no page eyebrow, 24 pt title or description paragraph: the
window title names the page.

| Property | Value |
|---|---|
| Size | 720 x 560 (today 960 x 720). Width fixed; height resizable from 440 to the screen |
| Sidebar | 200 wide, its material running under a transparent title bar (full-size content view) |
| Title | The selected page's name. `window.title` carries it (VoiceOver, the Window menu) and the system title is hidden (`titleVisibility = .hidden`): AppKit draws it right after the window buttons, so it started on the sidebar and ended on the page. The page draws its own in the title bar over the page pane: title-bar font, one line, from the page's 20 pt padding, centred on the window buttons, dimmed when the window is inactive, no mouse events (the strip still drags the window), not in the accessibility tree. It sits on the window's background, the canvas of every page, so a scrolled page does not run through it |
| Buttons | Close only: not minimizable, no zoom |
| Position | Remembered between launches (frame autosave) |
| Page | Opens on the first page; keeps the selection while the app runs |

### 6.2 Pages

Eight pages (today twelve). Sidebar rows 28 high: icon 16, name in `body`.

| Sidebar | Icon | Replaces |
|---|---|---|
| Menu Bar & Dashboard | `rectangle.3.group` | The layout page and the module pages' show toggles |
| section "AI providers": Claude, Codex, Grok, Gemini | provider icons | The four provider pages. Fixed order, as today |
| Notifications | `bell` | The Notifications page and every "Alerts" tab |
| Data & Privacy | `lock.shield` | Unchanged |
| System Info | `info.circle` | The hardware cards of the CPU, RAM, Disk and Network pages |

### 6.3 Page: Menu Bar & Dashboard

The preview is pinned; the groups under it scroll.

- **Install notice**, only when the app is not in Applications: existing copy and "Show in Finder".
- **Menu bar preview** (pinned, 20 padding). A strip 480 x 32, radius 6, fill black 6% (white 8%
  in dark). The status item image from the menu bar's own renderer at 240 available width sits at
  true size, 12 from the strip's right edge. Under it, in `label` secondary: "Showing CPU, RAM and
  AI. Not shown: Disk, Network, Battery." (`moduleIDs` against `configuredModuleIDs`; the second
  sentence only when something is left out). It updates on every change.
- **Group "Modules".** Six rows, 32 high, in the saved order. Each: a grip (`line.3.horizontal`,
  tertiary), the module icon, the name, and two checkboxes in 72-wide columns headed "Menu bar" and
  "Dashboard". Drag to reorder; the up and down buttons are removed. Without a mouse: ⌥⌘↑ and ⌥⌘↓
  on the selected row, "Move Up" and "Move Down" in the context menu, and the same as VoiceOver
  actions. Caption: "Drag to reorder. The menu bar shows up to three modules; AI keeps its place
  while a provider is shown, and the rest are counted as +N. On the dashboard AI is always first,
  and this order applies to the modules under it." Under it a pull-down "Use compact defaults":
  "For the menu bar", "For the dashboard".
- **Group "AI providers".** The same list with four rows in `aiOrder`. Caption: "Drag to reorder.
  The order is the same in the menu bar and on the dashboard."
- **Group "Network on the dashboard".** Switches "Show local IP addresses" and "Show public IP
  address", with the existing caption.

No storage changes: one order, one provider order, visibility per surface, as today.

### 6.4 Provider pages

| Group | Rows | From today |
|---|---|---|
| Display (all four) | "Value" pop-up: Remaining, Usage, Cost, Connection. "Shown in": "Menu bar and dashboard", one of them, or "Hidden", with "Change…" selecting the first page | "Display value (shared)"; the show toggles now live in the first page's list |
| Quota (Claude) | "Quota": "72%", "72% · Last known" or "Unavailable". "Source". "Last checked". "Fable weekly": "54%", "54% · Last known" or "Unavailable". When present: the awaiting line; the reason as a warning status line with its detail. Buttons "Check now" and "View Claude usage"; the failed-open line under them. Caption: "Quota comes from Claude Code's /usage report, run on this Mac. Sign-in stays with Claude Code." | The Claude connection row, line for line |
| Automatic checks (Claude) | Switch "Check Claude quota automatically"; the existing caption or "Paused while Claude is hidden." | Unchanged |
| Claude Code status line (Claude) | Switch "Show Claude quota from Claude Code"; "Status" with the five existing texts; the two existing paragraphs; "Reconnect" and "Disconnect bridge" when the configuration changed; the error line | Unchanged |
| Connection (Codex) | "Sign in with ChatGPT", disabled while a sign-in runs; the status line from `ProviderLoginCopy.statusLine` | Unchanged |
| Connection (Grok, Gemini) | The existing sentence; for Grok the button "Open Grok Spending" | Unchanged |
| API billing (Claude, Codex) | Switch "Show API billing link"; caption with the provider label and the address | Unchanged |

### 6.5 Other pages

- **Notifications.** Switch "Quota threshold alerts" and the existing status sentence.
- **Data & Privacy.** "Export snapshot…", the result line, the existing caption.
- **System Info.** Read-only label-and-value rows, values selectable. Disk sizes use GB as on the
  dashboard (the card uses GiB today).

  | Group | Rows | Note under the group |
  |---|---|---|
  | CPU | Model; Cores; Core groups; Sampled (or "Last known · <time>") | none |
  | Memory | Total; Compressed; Wired; Swap; Pressure; Sampled | "Compressed and Wired are part of used memory. Swap uses disk space." |
  | Disk | System volume (/); Total; Sampled | "Capacity is for the system volume." |
  | Network | Reported interface names; Traffic sampled | "Names reported by macOS. They may include loopback and VPN interfaces." |

  The notes explain only the rows the page shows: the old notes on a used share, I/O, combined traffic and the
  cached public IP went with those figures (amended after the PR 5 review).

### 6.6 Dropped or merged

| Today | Becomes |
|---|---|
| Five module pages | Show toggles in "Modules"; hardware facts in System Info; IP switches in a group on the first page |
| The cards' live figures (usage, idle, used and available with bars, rates, per-core bars, IP addresses) | Dropped from Settings; the dashboard shows them |
| "Alerts" tab on nine pages, with "System threshold alerts are not available yet." and the "Open Notifications" button | Dropped |
| "Settings surface" segmented control | Two checkbox columns |
| Up and down buttons | Keyboard shortcut, context menu, VoiceOver actions |
| "Show in menu bar" and "Show in dashboard" cards on provider pages | The "AI providers" list and the "Shown in" line |

## 7. Accessibility

**VoiceOver order in the panel.** "Needlbar" (heading); "AI quota" (heading, accessibility only);
provider rows in `aiOrder`; "System" (heading, accessibility only); system rows in the saved
order; the three footer buttons. Today's per-section headings go away with the sections.

**Provider row.** A container holding, in order:

| Element | Label | Value |
|---|---|---|
| Summary (icon, name, mark, figure, bar and caption as one element) | "Claude" | "72 percent remaining, Session, resets in 3 hours, checked 12 minutes ago". Adds ", low" or ", critical"; starts "Last known, " when it is; ", checking" in state 7b. No figure: the caption ("Not checked yet") |
| Fable | "Fable" | "54% remaining" or "54% remaining, last known" (existing `captionAccessibilityValue`) |
| Each reason line | the text | |
| Quota details | "Quota details", with the existing hint, on the disclosure only | |
| Buttons | Full titles: "Check now" or "Checking…", "Turn on", "View Claude usage" (never "Usage"), "Sign in with ChatGPT", "Check balance in OpenAI API", "Open Grok Spending" | |

Inside open details each window line is one element: "Weekly", "81 percent remaining, resets in 4
days". The bar is hidden from accessibility; its number is in the summary.

**System rows.** One element per row, so a row is one stop:

| Row | Label | Value |
|---|---|---|
| CPU | "CPU" | "21 percent. 14 cores, average 21%, highest 44%" (existing `PerCoreActivitySummary`) |
| RAM | "RAM" | "64 percent used. 20.5 GiB used of 32.0 GiB, 11.5 GiB free, swap 1.2 GiB, pressure normal" |
| Disk | "Disk" | "41 percent used. Macintosh HD, 407.7 GB used of 994.4 GB, 586.7 GB free. Read 1.2 MB/s, write 431.5 KB/s" |
| Network | "Network" | "Download 142 KB/s, upload 18 KB/s" |
| Battery | "Battery" | "100 percent, plugged in, health 96 percent" |

A stale row's value starts "Stale, ". IP rows stay separate elements ("Local IP", the address) and
"Additional addresses" a disclosure. The used-of-total amounts are in the RAM and Disk values
because their only visible home is a tooltip, which the keyboard cannot reach.

**Keyboard.** The panel is key when it opens (PR #100). Tab follows the reading order through the
disclosures and buttons; Space or Return activates; Esc closes; ⌘, and ⌘Q as today; ⌘C copies a
selected address. No new shortcut in the panel. Tab reaches text buttons only with Keyboard
navigation on in System Settings, so the hand check is made with it on. Settings: ↑ and ↓ in the
sidebar, Tab into the form, ⌥⌘↑ and ⌥⌘↓ to move a list row, and after a move VoiceOver announces
the new position ("CPU, 2 of 6"). Each checkbox is labelled in full ("Show CPU in the menu bar").

**Increase Contrast.** `colorSchemeContrast == .increased` selects the third column of the colour
table. Nothing reads this setting today. Status never rests on colour: every status has a symbol
and a word, and the two series differ in form.

**Reduce Motion.** Nothing in the panel animates except the system spinner: bars and sparklines
change without animation and the disclosure opens at once (existing rule). The Settings reorder
keeps `MotionPolicy`.

**Text that must not truncate.** Figures and system values; provider names; status marks; action-
line buttons; rates in a band; "Pressure …"; the battery text. The caption falls back as in 4.2
and never truncates; reason and detail lines wrap. Only these may truncate, in the middle, with the
full text as tooltip and VoiceOver value: the volume name and an IP address.

## 8. Build order

Each PR leaves `make test` green and updates `docs/STATUS.md`. Sizes are changed lines with tests.

| PR | Ships | Size |
|---|---|---|
| 1 | Tokens, the colour rule, two widget fixes | 350 to 500 |
| 2 | AI zone, width 320 | 1,000 to 1,300 |
| 3 | System zone, header, footer, battery health | 700 to 900 |
| 4 | Settings window and its provider, Notifications and Data pages | 900 to 1,300 |
| 5 | Menu Bar & Dashboard page, System Info, module pages deleted | 700 to 1,000 |

**Releases.** PRs 1 to 3 go out together as the dashboard release, with new README images and a
data-colour note in `docs/brand.md` in the release preparation. PR 2 without PR 3 would put the new
rows above the old ring sections, which reads as broken. PRs 4 and 5 go out together as the Settings
release; PR 4 alone would show the old layout page and module pages inside the new window. The two
releases are independent and may be one. PR 1 could ship alone (colours and widget fixes only).

### 8.1 PR 1: tokens, colour rule, widget fixes

- **Files.** New `Sources/NeedlbarWidgetSupport/DesignTokens.swift`. New
  `Sources/Needlbar/Design/DesignStyle.swift` (SwiftUI `Color` and `Font` for the tokens).
  `scripts/build-widget-extension.sh`, `scripts/tests/widget-extension-tests.sh` and
  `scripts/tests/package-app-tests.sh` name the support files one by one and each needs the new
  file. Colour sites: `SystemDashboardPopoverView.swift` (gauge tints, trend colours, header glyph),
  `SystemDashboardDisplayComponents.swift` (section icon tint, `Color.blue` core bars),
  `RecentTrendChart.swift` (the two series forms), and the four `Settings*InformationView.swift`
  files (blue, purple, cyan, orange). `WidgetExtension/NeedlbarOverviewWidget.swift` and
  `WidgetPresentation.costText`.
- **Interfaces.**

  ```swift
  public enum DesignTokens {                       // NeedlbarWidgetSupport, Foundation only
      public struct TypeRole: Sendable { public let size, lineHeight: Double; public let weight: Weight }
      public enum Weight: Sendable { case regular, medium, semibold }
      public static let figure, value, title, body, label: TypeRole
      public static func data(dark: Bool) -> WidgetStatusRGB
      public static func dataSecondaryOpacity(dark: Bool, increasedContrast: Bool) -> Double
      public static func trackOpacity(dark: Bool, increasedContrast: Bool) -> Double
      public static func lastKnownOpacity(increasedContrast: Bool) -> Double
      // spacing, radii and sizes as static constants
  }
  ```

- **Widget fixes.** (1) The Fable text takes the figure's opacity when `column.isDimmed`; today it
  stays at full strength beside a dimmed figure. (2) `costText` groups the whole part in threes
  with a comma, in the same fixed format as its "$" and ".": "$1,126.93".
- **Unchanged, and the tests that hold it.** The status palette and thresholds
  (`WidgetOverviewPresentationTests`); the panel tint's contrast (`MenuPanelChromeTests`); the
  widget's compile flags and dependency check (`widget-extension-tests.sh`).
- **Tests to add.** `data` against the two worst backdrops is at least 3:1, in the style of
  `MenuPanelChromeTests`. A source test that no `Color.blue`, `.purple`, `.cyan`, `.green` or
  `.orange` remains under `Sources/Needlbar` outside `Analytics`. `costText`: 0, 999.99, 1000,
  1126.93, 1234567.5. The build script fails closed without the token file.
- **Hand checks.** With the system accent set to orange, bars and graphs stay cobalt. The widget,
  after its process is stopped by PID: a last-known Claude column dims Fable with the figure; a cost
  over $1,000 has its comma.
- **Not in scope.** The two orange backgrounds in `AnalyticsView.swift` mark warnings and stay.

### 8.2 PR 2: AI zone

- **Files.** `SystemDashboardModel.swift`, `SystemDashboardPopoverView.swift` (`aiSection`, both
  provider rows, `dashboardSections`), `SystemDashboardDisplayComponents.swift` (bar and mark
  views), `SystemDashboardPopoverSizing.swift` (width), `SettingsStudioConfigurationPane.swift`
  (one sentence: "On the dashboard AI is always first.").
- **Interfaces.**

  ```swift
  extension SystemDashboardPresentation {
      public let showsAIZone: Bool                    // dashboardVisibleModules.contains(.ai)
      public let systemModuleIDs: [MonitorModuleID]   // saved order without .ai, visible only
      // moduleIDs stays, derived: (showsAIZone ? [.ai] : []) + systemModuleIDs
  }
  public struct QuotaRowFigure: Equatable, Sendable {
      public let text: String                 // "72%" or "—"
      public let fraction: Double?            // nil draws an empty track
      public let level: WidgetRemainingLevel? // nil: no figure, reset passed, or plan usage unavailable
      public let isDimmed: Bool               // last known
  }
  public struct QuotaWindowLine: Equatable, Sendable, Identifiable {
      public let id: String                   // window ID
      public let title, value, note: String   // "Weekly", "81%", "resets in 4d"
      public let help: String?                // absolute reset time
      public let accessibilityValue: String
  }
  public enum RowMark: Equatable, Sendable { case status(String), level(WidgetRemainingLevel) }
  // AIProvider gains:
  //   figure: QuotaRowFigure?           nil for a plain row
  //   caption, captionWithoutChecked: String
  //   mark: RowMark?
  //   showsCheckingIndicator: Bool      check in flight and !checkNowOnRow
  //   detailWindows: [QuotaWindowLine]  Claude only
  //   accessibilitySummary: String
  ```

  `compactQuotaAgeText` and its tooltip extend from Claude to every provider whose reading is not
  current. The mark's status text is today's `statusText` computed with a stale quota stream
  treated as fresh.
- **Unchanged, and the tests that hold it.**
  - Check now placement, the one usage link, Fable placement: `ClaudeRowPlacementTests`, all twelve,
    must pass without edits.
  - One Check now and one usage link in every state; failures under the link that failed; the hint
    on the disclosure only; Fable spoken with its state: the same-named cases in
    `ClaudeRowLayoutTests`, rewritten for the new layout with the same assertions.
  - The figure is the lowest valid window; awaiting text names the window; last known is labelled:
    `DashboardQuotaFigureTests`.
  - Sign-in titles, disabling and failure copy: `DashboardLoginStateTests`. The automatic-checks
    prompt and "Turn on" firing once: `ClaudeAutomaticChecksDashboardTests`.
  - Usage and quota stay independent streams in `AIProvider` (`usageStatus`, `quotaStatus`).
- **Tests that change on purpose.** `RestoredQuotaReadingPresentationTests` (`statusText ==
  "Stale"`, twice) and `DashboardQuotaFigureTests` line 336: last known no longer shows "Stale".
  `moduleIDs` order in `SystemDashboardPopoverTests` (lines 17, 436, 547) and `SettingsStudioTests`
  (485, 491): AI first. The width assertions of 312 in `MenuBarControllerTests`,
  `MenuPanelPlacementTests` and `SystemDashboardPopoverTests`.
- **Tests to add.** AI is first for three saved orders, and the system order is the saved order
  without AI. Level at 20, 19, 10 and 9, and none for rows 3 and 6. One table-driven test per row
  of section 5 for figure, caption, mark and action line. Mark priority. The checking indicator
  only without Check now on the row, and the row height equal with and without it. Detail windows
  leave out the figure's window. Hosted: every figure ends at the same x; heights 92, 72 and 54;
  open details add 114; the longest caption and the longest action line fit 288 without truncation.
- **Hand checks.** Light and dark. A relaunch showing last known without orange. Automatic checks
  off. Opening the dashboard with checks on shows the spinner, then the new figure. A Low and a
  Critical fixture. Quota details opening and the window following. VoiceOver through one row.

### 8.3 PR 3: system zone, header, footer, battery health

- **Files.** `SystemDashboardPopoverView.swift` (`dashboardSection`, `networkAddresses`, `header`,
  `footer`), `SystemDashboardDisplayComponents.swift` (`MetricGauge`, `DashboardSection` and
  `DashboardTrendMetrics` go; row, capacity bar and band views come), `RecentTrendChart.swift`,
  `SystemDashboardModel.swift` (used-of-total texts, battery detail text, row accessibility values),
  `MacSystemMetricsCollector.swift` and `SystemMetricConversions.swift` (battery health).
- **Battery health.** On macOS 27.2 `AppleRawMaxCapacity` and `DesignCapacity` are no longer
  top-level properties of `AppleSmartBattery`; they sit in its `BatteryData` dictionary, so the
  two top-level reads return nothing and Health shows "—". Fix: read each key at the top level
  first, then in `BatteryData`. Full charge is `NominalChargeCapacity` when present, else
  `AppleRawMaxCapacity`: on the Mac this was measured on (27.2.1) nominal gives 5610 / 6249 = 90%,
  the figure System Settings shows, where the raw value gives 87%.

  ```swift
  extension SystemMetricConversions {
      static func batteryCapacities(from properties: [String: Any]) -> (fullCharge: UInt64?, design: UInt64?)
  }
  ```

- **Unchanged, and the tests that hold it.** IP addresses appear only when turned on, each switch
  on its own (`dashboardPresentationWithholdsLocalIPUntilItsSeparateOptInIsEnabled`,
  `dashboardPresentationIncludesNetworkSpeedAndOptionalIPValues`,
  `dashboardReadabilityPreservesConfiguredOrderAndIPPrivacy`). Sixty samples and a gap for stale
  data (`dashboardModelKeepsOnlySixtyFreshSystemSamplesAndSkipsProviderOnlyUpdates`,
  `dashboardModelRecordsAVisualGapForStaleSystemData`). The screen-limited height
  (`dashboardVisibleViewUsesMeasuredOrScreenLimitedHeight`). Footer titles, shortcuts and 24 pt
  targets (`DashboardFooterShortcutTests`). Power state words (`BatteryPowerStateTests`). The
  existing `batteryHealth` clamp.
- **Tests that change on purpose.** `everyDashboardSectionTitleIsAHeadingAndTheCoresAreOneImage`
  becomes two headings and one element per row. Tests that look for "AI usage" or "System
  dashboard" (`SystemDashboardPopoverTests` line 831).
- **Tests to add.** Heights: the 597 configuration within 2 pt, four providers at most 680, each
  row's height. A stale row shows "Stale" at the same height. No battery. Pressure warning. RAM and
  Disk tooltips and accessibility values carry used of total. `batteryCapacities`: the old
  top-level layout, the nested layout with and without nominal, nothing found, design 0.
- **Hand checks.** Every module on at 1440 x 900 with the Dock showing: no scrolling. IP rows and
  ⌘C. Health equal to System Settings. Dark, Increase Contrast, Reduce Transparency. VoiceOver
  through the system rows.

### 8.4 PR 4: Settings window

- **Files.** `SettingsWindowController.swift`, `SettingsView.swift` (split into the shell and one
  view per page), `SettingsStudioNavigation.swift`, `SettingsStudioComponents.swift` (custom
  sidebar, card and toggle go), `Sources/NeedlbarSettingsStudioReview/main.swift` and its support
  fixtures (`make settings-native-review`). The layout page's content and the module pages stay as
  they are inside the new window until PR 5.
- **Interfaces.** `SettingsStudioPage` is unchanged in this PR (`.module` stays until PR 5);
  `SettingsStudioTab.alerts` goes. The window: style mask `[.titled, .closable, .resizable,
  .fullSizeContentView]`, transparent title bar, frame autosave name, content width fixed at 720,
  minimum height 440. `SettingsNavigation` holds the selected page; the controller sets `window.title` from it, hides the system title and hosts the page's title over the page pane (`SettingsTitleStrip.swift`: the text, and a window-background material under it).
- **Unchanged, and the tests that hold it.** The automatic-checks switch and its two captions
  (`ClaudeAutomaticChecksSettingsTests`). Settings and the dashboard draw quota words from one
  figure (`SettingsQuotaFigureTests`). Check now keeps one width (`ClaudeUsageConnectionRowLayoutTests`).
  Visibility per surface, shared order, compact defaults, the API billing switch
  (`SettingsStudioTests`, `SystemMonitorSettingsViewTests`). The status-line switch's connect,
  disconnect and error paths. One login copy table. `fittedFrame`.
- **Tests that change on purpose.** `SettingsCardSpacingLayoutTests` (the cards go) and
  `SettingsStudioNativeReviewTests`.
- **Tests to add.** The window is not minimizable, has a fixed width, an autosave name, and a title
  that follows the page, hidden system title, the page's title drawn over the page pane and not over the sidebar, its surface matching the page's, and a scrolled page leaving the strip as it was (`SettingsWindowTitleTests`, run against binaries stamped for SDK 14, 15 and 27). Every page is reachable from the sidebar. Each control in the table of 6.4
  exists exactly once.
- **Hand checks.** The sidebar under the transparent title bar on macOS 14, 15 and 27. The page title in the title bar, and a scrolled page under it. ⌘W. The
  position after a relaunch. Light and dark. VoiceOver in the sidebar.

### 8.5 PR 5: Menu Bar & Dashboard page, System Info

- **Files.** `SettingsStudioConfigurationPane.swift` (replaced), `SettingsPreviewView.swift`,
  `SystemMonitorSettingsModel.swift`, the four `Settings*InformationView.swift` files (replaced by
  one System Info view over the four existing presentation models), `SettingsStudioNavigation.swift`
  (`.module` and `SettingsStudioTab` go; `.systemInfo` comes).
- **Interfaces.**

  ```swift
  extension SystemMonitorSettingsModel {
      public func moveModule(_ module: MonitorModuleID, by offset: Int)     // -1 up, +1 down; nothing at an end
      public func moveAIProvider(_ provider: ProviderID, by offset: Int)
  }
  enum MenuBarPreviewCaption {
      static func text(shown: [MonitorModuleID], configured: [MonitorModuleID]) -> String
  }
  ```

- **Unchanged, and the tests that hold it.** Stored keys and their validity guards
  (`SettingsStudioTests`). The preview is the menu bar's own renderer at 240
  (`MenuBarDashboardRendererTests`, `MenuBarTwoLineLayoutTests`). The four information presentations
  (the model-level cases of `SettingsCPU`, `RAM`, `Disk` and `NetworkInformationTests`; their
  view-level cases are rewritten). The install notice rule.
- **Tests to add.** Moves by one step and at both ends. Each list row has the two VoiceOver actions
  and fully labelled checkboxes. The preview caption for nothing left out, three left out and the
  icon fallback. System Info shows each fact once and no live rate. No module page in the sidebar.
- **Hand checks** (required before release; no test sends an event or starts a drag). A
  physical drag of a row in both lists on macOS 14, 15 and 27, and that text or a file (a
  `.plist` too) from another app is refused without highlighting a row; one physical drag before
  merge, since no test proves what the drag item puts on the pasteboard; press Esc while dragging
  over a row and the highlight goes away. A click on a row's empty middle focuses the
  row, and ⌥⌘↑ and ⌥⌘↓ then move it, also from a checkbox in it. A VoiceOver move and its
  announcement. The preview following each change. System Info values select and copy. The up
  and down buttons are removed only after these pass.
- **As built.** A grouped form is not a list: rows are dragged with `onDrag` and `onDrop`, the
  dragged row's id stays in process (120 s, renewed while it is held over a row of its list)
  under a marker item of a declared type, and the whole row reacts. A drop refuses anything that
  carries a file URL, since a property-list file conforms to the marker's type. The focused row
  draws its own outline, dimmed when the window is not active, and is the row's accessibility
  element: name, place and the two move actions, with the checkboxes beside it and no container.

## 9. Risks

1. **Tests tied to today's views.** About 5,100 lines cover the current dashboard and Settings.
   The rule tests named in section 8 must pass unchanged or keep their assertions; only layout
   tests are rewritten.
2. **Mockups are not the panel.** HTML shows neither the popover material nor Increase Contrast,
   and macOS 14, 15 and 27 draw grouped forms differently. Dark mode, Increase Contrast and
   VoiceOver on today's panel are still unchecked (STATUS, 2026-12-15).
3. **Height at the edges.** Four providers with IP rows and open details reach about 845 and
   scroll on a 13-inch display. The 680 rule covers the normal state.
4. **Keyboard reordering in Settings.** The replacement for the up and down buttons is less
   visible than they were.
5. **Battery health** was measured on one Mac on macOS 27.2.1. Whether Intel Macs and macOS 14
   carry `NominalChargeCapacity` is unknown; the fallback keeps today's value there.

## 10. Settled with the approval (2026-12-15)

1. A last-known quota no longer shows the orange "Stale"; the dimmed figure and "Last known" say it.
   A stale usage stream, sign-in and errors keep their marks.
2. The widget's last-known opacity stays at 0.45.
3. New copy as written: "Quota is in Grok Spending"; window lines in Quota details in place of
   "Resets <date>"; "Last known · checked 40m ago" for Codex.
