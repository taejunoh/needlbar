# Dashboard directions from December 2026: B and C, kept for later

Status: parked on 2026-12-15. Direction A, "Instrument rows", was chosen for the redesign; its spec is
`docs/superpowers/specs/2026-12-15-dashboard-redesign-design.md`. B and C were liked too and are kept
here so either can be picked up again without starting over.

- `mockups.html` in this folder draws today's panel, A, B, C and the Settings window at true point
  size, light and dark, with their failure states. Open it in a browser. B's rows open and close on
  click. Every number in it is a sample. Its page text is Korean.
- The shared decisions, tokens, sample data and state copy that B and C rely on are in the A spec.
- Both put AI first, use the same quota bar and colours, and keep every function of the panel.

When picking one up again: B fits someone who wants the shortest panel and opens a row when needed. C
has the largest figures and looks most like the widget. Found while drawing C: "Codex" with
"Sign-in required" does not fit the first line of a 138 pt tile, and neither does "Swap 1.2 GiB ·
Pressure normal" under RAM; the mockup moves the first and cuts the second.

## Direction B, "Menu list"

**Purpose.** The panel as a native menu: one short row per thing, the way the Wi-Fi and Battery
menus read. The collapsed list answers "how much is left" in the least space; a row opens in place
for its detail and its full graph. Keyboard first.

**Order.** Header (as A, 36), hairline, AI rows, hairline, system rows, hairline, footer (as A, 36).

### B.1 Rows

Each row has a highlight shape from x 6 to 314 of the panel, radius 6, `hover` fill when the
pointer or the keyboard selection is on it. Content sits in the 288 width. Columns from the right:
chevron 8 wide (`chevron.right`, tertiary, turns down when open), gap 8, value column 48
(right-aligned), gap 8, mini chart column 64.

| Row | Height | Content |
|---|---|---|
| Quota provider (Claude, Codex) | 46 | Padding 6. Line 1 (18): icon 16, gap 8, name in `body` medium; mini bar 64 x 4 (track + fill, same colours and levels as A); "72%" in `body` semibold tabular. Gap 2. Line 2 (14), starting at x 24: the caption in `label` secondary; "Fable 54%" right-aligned at the value column's right edge. Padding 6 |
| Plain provider (Gemini, Grok) | 30 | Icon, name; "Tokens today" in `label` secondary right-aligned in the chart column; "1.28M" in the value column |
| CPU | 30 | SF Symbol `cpu` 16 in secondary, "CPU" in `body`; per-core bars 64 x 14; "21%" |
| RAM | 30 | `memorychip`; capacity bar 64 x 4; "64%" |
| Disk | 30 | `internaldrive`; capacity bar 64 x 4; "41%" |
| Network | 30 | `network`; sparkline 64 x 14, two series; "↓ 142 KB/s" in `label` semibold (the value column widens to 72 for this row and the chart column moves left) |
| Battery | 30 | `battery.100`; no chart; "100%" |

Zone padding 4 top and bottom for each zone. No dividers inside a zone.

### B.2 Open row

One row is open at a time. Click anywhere on the row, or Return, Space or → with the row selected;
← closes; ↑ and ↓ move the selection. The detail sits under the row from x 24 to 288 (264 wide),
8 below it, `label` text, key on the left in secondary and value right-aligned:

| Row | Open content | Adds |
|---|---|---|
| Claude | The Quota details content of A (section 4.2) | 98 |
| Codex | "Last checked <time>"; the API billing line and "Check balance" when turned on | 24 to 44 |
| Gemini | Nothing to open: no chevron | 0 |
| Grok | "Open Grok Spending" | 24 |
| CPU | Per-core bars 264 x 28 | 44 |
| RAM | Capacity bar 264 x 6; Used, Available, Swap, Pressure, one per line (16 each) | 90 |
| Disk | Name, Used, Available; the band of A with a 116 x 28 sparkline | 100 |
| Network | The band of A; Local IP, Additional addresses, Public IP when turned on | 44 to 104 |
| Battery | Status, Health | 40 |

A row that needs the user (sign in, a failed check, never checked, automatic checks off) is drawn
open when the panel opens, so its button is visible without a click.

### B.3 States in B

Same copy as section 7. The mark sits after the name on line 1. A reason replaces the caption on
line 2 as a warning status line; its detail and the buttons are in the open content. Last known:
value and mini bar at `lastKnownOpacity`. Stale system row: value at `lastKnownOpacity`, and the
warning status line "Stale" in place of the mini chart.

### B.4 Heights

| Configuration | Height |
|---|---|
| Everyday setup, all closed | 36 + 1 + 130 + 1 + 158 + 1 + 36 = **363** |
| Plus Grok | 393 |
| Everyday setup, Disk open | 463 |
| Everyday setup, Claude open | 461 |

### B.5 Trade-offs

- For: shortest by far; the most native; nothing to learn; full keyboard path; nothing is dropped,
  because every value of today has a place in an open row.
- Against: the graphs are 64 x 14 until a row is opened,, and disk and network graphs are wanted in view; every open and close resizes the window (today only
  Quota details does, and that already needed the no-animation rule); selection and focus inside a
  non-activating panel are new work; twice as many layouts to build and test (closed and open for
  every row).

## Direction C, "Cockpit tiles"

**Purpose.** The widget, grown up. Claude and Codex side by side with large figures, and the system
modules as a two-column grid of small instruments, each with its own graph. The strongest glance
and the densest picture.

**Order.** Header (as A), hairline, AI zone, hairline, system grid, hairline, footer (as A).

Two columns of 138 with a 12 gap. No card backgrounds or borders: tiles are separated by space and,
between grid rows, a hairline across the content width.

### C.1 AI zone

Padding 12 top, 8 bottom.

**Quota tile** (138 wide, 104 high):

| Part | Height | Content |
|---|---|---|
| Line 1 | 18 | Icon 16, gap 6, name in `title`. The status mark right-aligned |
| Gap | 2 | |
| Figure line | 40 | "72%" in `figureLarge` (34/40 bold, tabular). Claude: "Fable 54%" in `label`, right-aligned, on the figure's baseline |
| Gap | 4 | |
| Bar | 6 | 138 wide; colours and levels as A |
| Gap | 6 | |
| Caption | 14 | "Session · resets in 3h", `label` secondary |
| Caption 2 | 14 | "checked 12m ago", `label` secondary (empty for a current Codex reading) |

Under the pair, full width: gap 4, the action line (16) with "› Quota details" and any buttons, as
in A. Then gap 4 and one row of 30 per plain provider: icon, name, then right-aligned "Tokens today"
in `label` secondary and "1.28M" in `body` semibold.

- One quota provider: its tile spans 288; the bar is 288 wide.
- Two is the most today (only Claude and Codex have a quota). A third would need a second row.
- A reason line goes inside the tile under the caption and wraps at 138 (about 24 characters a
  line). The detail line and the buttons go in a full-width strip under the pair, because the plan
  usage detail text (about 200 characters) would be nine lines inside a tile.

### C.2 System grid

Padding 8 top, 4 bottom. Grid rows: CPU | RAM, then Disk | Network, then Battery across the full
width. Modules fill the grid in the saved order; Battery, or whichever module is left over when the
count is odd, takes a full-width row of 38 drawn like A's Battery row.

**System tile** (138 wide; grid row 104 high = padding 8, label 16, value 22, gap 4, graphic 28,
gap 4, detail 14, padding 8):

| Tile | Label (`label` medium secondary) | Value (`value`) | Graphic (138 x 28) | Detail (`label` secondary) |
|---|---|---|---|---|
| CPU | "CPU" | "21%" | Per-core bars | empty |
| RAM | "RAM" | "64%" | Capacity bar 138 x 6, then "11.5 GiB free" | "Swap 1.2 GiB · Pressure normal" |
| Disk | "Disk" | "41%", and "586.7 GB free" in `label` secondary right-aligned on the same line | I/O sparkline | A `data` dot and "1.2 MB/s", a `dataSecondary` dot and "431.5 KB/s" |
| Network | "Network" | "↓ 142 KB/s" | Transfer sparkline | "↑ 18 KB/s" |

Moved to tooltips in C: the volume name, the words Read and Write, used GiB and GB, CPU Idle.
IP rows, when on, are full-width rows of 20 under the Disk | Network row.

### C.3 States in C

Same copy as section 7. Last known: figure and bar at `lastKnownOpacity`, caption "Last known",
caption 2 "checked 2h ago". No reading: "—" and an empty track. Stale tile: value at
`lastKnownOpacity`, the warning status line "Stale" right-aligned on the label line.

### C.4 Heights

| Configuration | Height |
|---|---|
| Everyday setup | 36 + 1 + 178 + 1 + 260 + 1 + 36 = **513** |
| Plus Grok | 543 |
| With Quota details open | 611 |

### C.5 Trade-offs

- For: the largest figures; one-to-one with the widget; every module has a graph in view; the
  richest screenshot.
- Against: half-width tiles cannot hold the long states, so a failure moves text out of the tile
  and the layout shifts on the day something is wrong; four more values go to tooltips than in A;
  a grid of tiles is the "system monitor template" look the December review called generic; the
  pair only works while exactly two providers have a quota.
