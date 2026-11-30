# Label last-known quota in the menu bar, the Overview panel and Settings

**Date:** 2026-11-30

**Status:** Draft for the user's review. Approval authorizes an implementation plan only.
Implementation, merge, installation, tag and release each still need the user's separate request.

**Scope:** the menu bar, the Overview panel (the dashboard that opens from the menu bar) and the
Claude row in Settings stop showing a quota percent that is no longer current as if it were, and
all three take their figure from one selection. A last-known percent is drawn
dimmed in the menu bar and named in its tooltip and VoiceOver label; a percent whose limit has
reset since it was read is no longer shown; the Codex row says **Last known** and **Last checked**
as the Claude row does; both rows say **Awaiting fresh reading** after a reset; and the Claude row
shows the lowest still-valid window, as the menu bar does, instead of preferring a current one.
Settings follows the same rules in its own lines. It closes the open item "the menu bar and
Overview show last-known values unlabelled" (`docs/HANDOFF.md`) and supersedes §2 "Menu bar unchanged" and the Menu bar and Codex rows of §5 in
`2026-11-30-persist-last-quota-reading-design.md`. The widget, the snapshot export, quota alerts,
the Claude schedule, the saved last-readings file, usage and cost are unchanged.

## 1. Problem

- **Menu bar.** The live renderer, `MenuBarDashboardRenderer` (`MenuBarController.swift:345`),
  takes its quota figure from `HeadlineQuotaSelector.mostConstrained`
  (`MenuBarDashboardRenderer.swift:355-358`), which returns a bare window and drops whether the
  reading is current (`HeadlineQuotaSelector.swift:9-16`). A fresh value, a value aged past its
  20 minutes, a value restored after a relaunch and a value whose limit has since reset all show as
  the same `64%`. The tooltip and the VoiceOver label are the same unlabelled string
  (`MenuBarDashboardButtonPresenter.swift:114-116, 144-146`).
- **After a reset the percent is wrong, not only old.** The window has refilled, and because the
  figure is the lowest window, a spent session keeps the figure low. With automatic Claude checks
  off it stays until **Check now**.
- **Overview panel.** The Claude row already says **Last known** with its checked time
  (`SystemDashboardModel.swift:282-287`), but does not tell a reading from before a reset apart
  from one that is merely old. The Codex row shows a bare percent with an orange **Stale** or
  **Error** and neither **Last known** nor a time (`ProviderPopoverView.swift:151-157`).
- **The two can disagree.** The Claude row prefers current windows
  (`ProviderPopoverView.swift:113-117`); the menu bar takes the lowest of all.
- **Settings.** Its Claude row is built from the same presentation as the panel row
  (`SettingsView.swift:280-292`), so it also prefers current windows and still lists "Last known
  quota <percent>" after that limit has reset.
- **The existing test covers the wrong type.** `theMenuBarShowsTheRestoredPercentUnlabelled`
  (`RestoredQuotaReadingPresentationTests.swift:173-187`) exercises `MenuBarTitleRenderer`, which
  nothing in the app calls.

## 2. Decisions (user, 2026-11-30)

- **After a reset.** Once the shown window's reset has passed, the menu bar shows the next window
  that is still valid, dimmed if it is last known, or "—" if there is none.
- **Last known, reset still ahead.** The figure is drawn dimmed. The words go in the tooltip and
  the VoiceOver label, for example "Claude 64%, last known, checked 14:05".
- **Overview panel.** The Codex row gains **Last known** and **Last checked <time>** like the
  Claude row. Both rows say **Awaiting fresh reading** after the reset.
- **Lowest valid window, not current first.** Among the windows not superseded by a reset, the
  figure is the one with the least remaining, dimmed if it is last known. Remaining can only fall
  until the reset, so a lower last-known window is a true upper bound and must not be hidden behind
  a higher current one. The same rule applies to the Claude and Codex rows of the panel, so the
  menu bar and the panel agree.
- **Settings agrees too.** The Claude row in Settings uses the same selection: the lowest
  still-valid window, "Last known" when it is last known, no percent for a window superseded by a
  reset, and "Awaiting fresh reading" where the panel says it.
- **Not in this change.** The unused `MenuBarTitleRenderer` and `OverviewPopoverView` are not
  deleted; that becomes a backlog line (§12).

## 3. One selection: `ProviderQuotaFigureSelector`

New file `Sources/NeedlbarCore/Presentation/ProviderQuotaFigure.swift`.

```swift
public struct ProviderQuotaFigure: Equatable, Sendable {
    public enum Freshness: Equatable, Sendable { case current, lastKnown }

    public struct Reading: Equatable, Sendable {
        public let windowID: String
        public let windowTitle: String
        public let remainingPercent: Double
        public let resetsAt: Date?          // nil when absent or not finite
        public let freshness: Freshness
        public let checkedAt: Date?         // nil when the time is missing, not finite or after `now`
        public let source: ClaudeWindowSource   // `.direct` for every provider but Claude
    }

    /// The reading to show. `nil` means "—".
    public let reading: Reading?
    /// Readings left out because their limit reset after they were taken.
    public let supersededByReset: [Reading]
    public var awaitsFreshReading: Bool { !supersededByReset.isEmpty }
}

public enum ProviderQuotaFigureSelector {
    public static func select(snapshot: ProviderSnapshot, now: Date) -> ProviderQuotaFigure
    public static func checkedTimeText(
        _ checkedAt: Date, now: Date, calendar: Calendar, locale: Locale) -> String
}
```

`now` has no default, so no caller reads the wall clock by accident.

**Rules, in order.**

1. **Candidates.**
   - *Claude:* the Session and Weekly windows chosen by `ClaudeQuotaPresentationSelector.select`
     (IDs `claude.session` and `claude.weekly`, titles "Session" and "Weekly"). Their freshness is
     that selector's `isLastKnown`, their time its `observedAt`, their source its `source`. Only
     when both are absent: every other direct window except Fable, through
     `ClaudeQuotaPresentationSelector.directWindow`, with its own ID and title. Fable is never a
     candidate. This set of candidates is the one the Claude row uses today.
   - *Codex:* every window in `snapshot.quota`. Freshness is `current` when
     `snapshot.quotaStatus == .fresh`, otherwise `lastKnown`. The time is
     `snapshot.quotaLastSuccessfulAt` when it is finite and not after `now`. Codex has no age rule;
     its status alone decides, as in its row today.
   - *Cursor:* none, as `HeadlineQuotaSelector` already excludes it.
2. **Superseded by a reset.** A candidate moves to `supersededByReset`, with freshness
   `lastKnown`, when its `resetsAt` is finite and `resetsAt <= now`, and its reading time is either
   unknown or earlier than `resetsAt`. A reading taken at or after the reset time already reflects
   that reset and stays a candidate. A window with no reset time is never superseded.
3. **Lowest remaining.** `reading` is the remaining candidate with the lowest remaining percent,
   whether it is current or last known. On an equal percent a current candidate wins over a
   last-known one; if that does not settle it, the earlier candidate wins (Session before Weekly;
   snapshot order for Codex).
4. **Nothing left.** `reading` is `nil`.

**Why rule 2 compares against the reading time.** A reset can only make a reading wrong if the
reading was taken before it. The acceptance fixtures set the reset equal to the event time
(`scripts/native-acceptance-run.sh:25`), and a provider may report a reset that is already past for
an idle window; with a plain `resetsAt <= now` test both would show "—" on a reading that is
correct.

**Existing Claude rules are untouched.** `ClaudeQuotaPresentationSelector` still decides which
source wins a slot and when a window is last known: 20 minutes for a direct reading, 15 minutes for
a status-line reading, and any reset at or before `now`.

**`checkedTimeText`** returns `WidgetPresentation.lastCheckedTime(_:now:calendar:locale:)`, which
becomes `public` (`WidgetPresentation.swift:336`; an access change only): the short time when the
reading is from the same day as `now`, otherwise the short date and short time.

## 4. Who uses it

| Site | Before | After |
|---|---|---|
| `MenuBarDashboardRenderer` (live menu bar, Settings preview) | `HeadlineQuotaSelector` | `ProviderQuotaFigureSelector` (§5) |
| `SystemDashboardPresentation`, Claude and Codex rows | `ProviderPopoverPresentation` and `HeadlineQuotaSelector` | `ProviderQuotaFigureSelector` for the fields in §6 |
| Settings, Claude row (`SettingsClaudeQuotaPresentation`, `SettingsView.swift:280-306`) | the quota, source, last-known and last-checked lines from `ProviderPopoverPresentation` | those four lines from `ProviderQuotaFigureSelector` (§7) |
| `ProviderPopoverPresentation` (unused `ProviderPopoverView`; still the source of the fields §6 and §7 leave alone) | own current-first rule for Claude (`ProviderPopoverView.swift:110-117`); `HeadlineQuotaSelector` for other providers | not edited, so the unused popover keeps current first |
| `MenuBarTitleRenderer`, `OverviewPopoverPresentation` (not built into the app) | `HeadlineQuotaSelector` | unchanged |
| `HeadlineQuotaSelector` | called by the sites above | unchanged; still called by the two rows above it, and its result no longer reaches the menu bar or the panel |
| Widget (`WidgetProjectionMapper`, `WidgetPresentation`) | own headline rule | unchanged, apart from `lastCheckedTime` becoming public |
| Snapshot export, quota alerts, Claude schedule, last-readings file | never used either selector | unchanged |

**Which figure changes, besides the reset rule.**

- *Menu bar:* it already takes the lowest window, current or not, so its number is the same; it is
  now dimmed and named when that window is last known. Other Claude windows count only when Session
  and Weekly are both absent; the parsers produce only Session, Weekly and Fable for Claude, so
  that changes nothing that ships. Codex keeps the lowest window.
- *Panel, Claude row:* this is the surface that changes. Today's current-first rule lives in
  `ProviderPopoverPresentation` (`ProviderPopoverView.swift:110-117`): with a current Session at
  80% and a last-known Weekly at 30% the row shows 80%. The row now takes its figure from the
  selector and shows 30% with "Last known" and that reading's time (§6).
- *Panel, Codex row:* no change of number; all Codex windows share one status.
- *Settings, Claude row:* it changes in the same two cases as the panel row, a window superseded
  by a reset and a lower last-known window beside a current one (§7).
- *The unused `ProviderPopoverView`:* `ProviderPopoverPresentation` is not edited, so it keeps
  current first. Nothing in the app shows it.

## 5. Menu bar

`MenuBarDashboardRenderer.render` gains `now: Date = .now`, `calendar: Calendar = .current` and
`locale: Locale = .current`. `MenuBarController` and `SettingsPreviewModel` keep calling it without
them.

**What each state shows**, for a provider whose metric is **Remaining**:

| Figure | Two-line image | Plain-text fallback | Tooltip and VoiceOver |
|---|---|---|---|
| Current | `64%` | `Claude 64%` | `Claude 64%` |
| Last known, checked by Needlbar | `64%`, dimmed | `Claude 64%?` | `Claude 64%, last known, checked 14:05` |
| Last known, from the Claude Code status line | `64%`, dimmed | `Claude 64%?` | `Claude 64%, last known, received 14:05` |
| Last known, time unknown | `64%`, dimmed | `Claude 64%?` | `Claude 64%, last known` |
| No reading, a reset has passed | `—` | `Claude —` | `Claude —, awaiting fresh reading` |
| No reading otherwise | `—` | `Claude —` | `Claude —` (as today) |

Other metrics (tokens, cost, connection) are unchanged and never dimmed.

- **Dimming.** `MenuBarDashboardValuePart` gains `isDimmed: Bool` (default `false`), and
  `MenuBarDashboardTwoLineLayout.Run` carries it. `MenuBarGlyphs.line` draws a dimmed run with
  `NSColor.black.withAlphaComponent(MenuBarGlyphs.dimmedValueAlpha)`, where
  `dimmedValueAlpha = 0.55`. Font, weight, text, width samples and glyph bounds are the same, so
  the item's width does not change. The provider label above the figure stays at full strength,
  and so does "—".
- **Template image.** The image stays a template image (`MenuBarDashboardImageRenderer.swift:54`).
  A template image is tinted through its alpha, so the dimmed figure is 55% of the menu bar's own
  foreground colour in light and dark, with no colour of Needlbar's choosing.
- **Which figure dims.** The image shows the first visible provider only (the rest are counted as
  `+N` in the label), so that provider's figure is the one that dims. The other providers' states
  are in the tooltip.
- **Plain-text fallback.** When the image cannot be used, the button shows a plain title
  (`MenuBarDashboardButtonPresenter.swift:119-150`), which cannot be dimmed in part. There a
  last-known figure gets a trailing `?`, in both the expanded and compact spellings
  (`AI Claude 64%? · Codex 70%`, `AI CL 64%? +1`). It is built by the same `title` function, so
  `title` and `textCandidates` carry it and the width fit measures it.
- **Tooltip and VoiceOver.** `MenuBarDashboardRenderResult.tooltip` is built separately from the
  title, using the last column above; modules are still joined by three spaces and providers by
  " · ", for example `CPU 12%   AI Claude 64%, last known, checked 14:05 · Codex 70%`. The
  presenter keeps setting the accessibility label to the tooltip, so one string serves both; the
  icon-only fallback keeps "Needlbar". The time is `checkedTimeText` (§3).
- **"—" in VoiceOver.** The dash stays in the string. The words after it carry the meaning whether
  or not VoiceOver pronounces the dash.
- **Settings preview.** It draws from the same segments and reads the same tooltip
  (`SettingsPreviewView.swift:12-23`), so it shows the dimmed figure and the words with no change
  of its own.

## 6. Overview panel

`SystemDashboardPresentation` already takes `now`; it passes it to the selector. Below, *F* is the
provider's figure, and the *described reading* is `F.reading`, or when that is `nil` the most
recently checked entry of `F.supersededByReset`. Claude's quota texts apply for every metric, as
today. For Codex and Cursor the quota texts apply only when the row's metric is **Remaining**;
with another metric the row is unchanged. The texts are built once, by `QuotaFigureTexts` (§7),
which Settings reads as well, so the two cannot differ.

| `AIProvider` field | Claude | Codex, Cursor (metric Remaining) |
|---|---|---|
| `value` | the percent while `F.reading` is current, else "—"; the compact row does not display it for the metric Remaining | the percent of `F.reading`, else "—" |
| `caption` | unchanged | "Last known" when `F.reading` is last known, else "Quota remaining" |
| `compactQuotaValue` | the percent of `F.reading`, else "—" | the same |
| `compactQuotaLabel` | "Last known" when `F.reading` is last known, else "Quota remaining" | the same |
| `quotaIsLastKnown` | `F.reading` is last known | the same |
| `quotaLastKnownRemaining` | the percent when `quotaIsLastKnown` | `nil`, since the row's value already shows it |
| `quotaAwaitingText` (new) | see below | see below |
| `quotaLastCheckedText` | the described reading's time, medium date and short time as today; `nil` without one | the same, but only when `F.reading` is not current |
| `quotaSourceText`, `quotaObservationLabel` | from the described reading's source ("Claude usage" and "Last checked", or "Reported by Claude Code" and "Received locally"); `nil` and "Last checked" without one | `nil` and "Last checked", as today |

Every other field (`quotaStatus`, `statusText`, `action`, `quotaUnavailable`,
`quotaFailureReasonText`, `fable`, the check controls) keeps its present source,
`ProviderPopoverPresentation`. Every Claude field above equals what it is today except in two
cases: a window is superseded by a reset, or the lowest window is last known while another is
current.

- **Claude row, a lower last-known window beside a current one.** The row shows the lower percent
  with the caption "Last known", the line "Last known · <percent> remaining" in its details, and
  that reading's source and time. The fields that keep their present source still follow whether
  any window is current, so this state adds no orange status and no failure reason, as today.

- **`quotaAwaitingText`.** `nil` when nothing is superseded. "Awaiting fresh reading" when
  `F.reading` is `nil`. Otherwise the superseded windows' names and the same words, for example
  "Session · Awaiting fresh reading"; names come from `QuotaWindowTitles.title(for:provider:)`,
  joined by ", ", and if any name is missing the text is the plain "Awaiting fresh reading".
  Provider-supplied titles are never used.
- **Placement.** One line directly under the caption line, in both the compact Claude row and the
  standard row: `caption2`, secondary colour, plain text.
- **Codex row, restored or failing with a kept value.** Figure, then "Last known" with the existing
  orange status after it ("Last known · Stale", "Last known · Error"), then "Last checked <time>".
  The standard row's separate "Last known · <percent> remaining" line is shown only when
  `quotaLastKnownRemaining` is not `nil`, so Codex does not repeat its figure.
- **Either row after every shown window has reset.** "—", the caption, "Awaiting fresh reading",
  then the time of the reading that was superseded.
- **Fable.** Unchanged, including "Reset unverified".

## 7. Settings

**Shared texts.** New file `Sources/Needlbar/Modules/Provider/QuotaFigureTexts.swift`:

```swift
public struct QuotaFigureTexts: Equatable, Sendable {
    public let percent: String?          // the percent of `F.reading`; nil when there is none
    public let isLastKnown: Bool         // `F.reading` is last known
    public let awaitingText: String?     // the `quotaAwaitingText` rule of §6
    public let sourceText: String?       // Claude only, from the described reading
    public let observationLabel: String  // "Received locally" for a status-line reading, else "Last checked"
    public let lastCheckedText: String?  // the described reading's time, medium date and short time

    public init(provider: ProviderID, figure: ProviderQuotaFigure)
}
```

The panel's fields in §6 are built from these values (`compactQuotaValue` is `percent ?? "—"`,
and so on), with the Codex conditions of that table applied on top.

**Model.** `SettingsClaudeQuotaPresentation` (`SettingsView.swift:7-37`) gains
`@Published private(set) var figure: QuotaFigureTexts`. It is set beside `value` in `init`,
`update` and `reproject`, from the same Claude snapshot and the same `now`, through
`ProviderQuotaFigureSelector`. `value` stays a `ProviderPopoverPresentation` and still supplies
"Quota unavailable", the failure reason and the Fable lines.

**Rows.** In `claudeUsageRowContent` (`SettingsView.swift:280-306`), in the present order:

| Line | Today | After |
|---|---|---|
| Quota | "Quota <percent>" when a current window exists | "Quota <percent>" when `figure.percent` exists and `figure.isLastKnown` is false |
| Source | `value.quotaSourceText` | `figure.sourceText` |
| Last known | "Last known quota <percent>" when `value.quotaIsLastKnown` | "Last known quota <percent>" when `figure.isLastKnown` |
| Awaiting (new) | — | `figure.awaitingText`, directly after the last-known line |
| Quota unavailable, failure reason | from `value` | unchanged |
| Last checked | `value.quotaObservationLabel` and `value.quotaLastCheckedText` | `figure.observationLabel` and `figure.lastCheckedText` |
| Fable lines | from `value` | unchanged |

Every line keeps its present style, caption size in the secondary colour. Settings does not dim
anything; the words carry the state.

**What the "Last known quota" line becomes.**

- *Last known, reset ahead:* "Last known quota 64%", as today.
- *A lower last-known window beside a current one:* "Last known quota 30%" with that reading's
  source and time. Today Settings shows "Quota 80%" there.
- *One window superseded, another still valid:* the line for the valid one ("Quota 81%" or "Last
  known quota 81%"), then "Session · Awaiting fresh reading".
- *Every window superseded:* no percent line at all. The source, "Awaiting fresh reading", and
  "Last checked <time>" of the superseded reading. Today Settings shows "Last known quota 12%"
  there.

The view's unreachable bare "Last known" fallback (`SettingsView.swift:290`) is removed.

**Transitions.** Settings already re-projects every second while open
(`SettingsView.swift:144`) and on every snapshot (`SettingsWindowController.swift:125`); `figure`
moves with `value`.

## 8. Status-line readings (Claude)

- The newer of the direct and status-line readings still wins each slot.
- A status-line reading up to 15 minutes old with its reset ahead is current. The figure is at
  full strength when that window is the lowest still-valid one. If the other slot holds a lower
  last-known window, for example a Weekly kept from an earlier direct reading, that one is shown
  instead, dimmed.
- Older than 15 minutes it is last known: dimmed, with "received <time>" in the tooltip.
- Older than 24 hours it is absent, as today. If nothing else is left the figure is "—" with no
  "awaiting" text, because nothing was superseded by a reset.
- A status-line reading whose reset passed after it was received is superseded like any other. One
  with no reset time is never superseded; it ages out at 24 hours.

## 9. Transitions

System metrics tick once a second (`SystemMetricsService.swift:73-80`); each tick reaches
`MenuBarController.reconcile`, which renders again with the current time. The presenter redraws
only when the result differs (`MenuBarDashboardButtonPresenter.swift:76`), and `isDimmed` and the
tooltip are part of the result. So the 20-minute and 15-minute boundaries, a reset passing, the
24-hour cut-off and the change of day in the tooltip all appear within about a second, with no new
timer. The open panel already re-projects every second (`SystemDashboardPopoverView.swift:203`).

## 10. Accepted trade-offs

- **Stricter than the widget.** The widget keeps the old figure dimmed with "Awaiting fresh
  reading"; the menu bar, the panel row and Settings drop it. The menu bar has no room for the
  words, and the other two follow it so that all three agree.
- **The figure can jump.** When Session drops out, the figure moves to Weekly (say 12% to 81%).
  Both are true: Session has refilled and Weekly is at most what was read.
- **A last-known window can outrank a current one.** With a current Session at 80% and a
  last-known Weekly at 30%, all three surfaces show 30%, dimmed in the menu bar and "Last known"
  in the row and in Settings, and the current 80% is not shown on any. This reverses the present
  rule of the Claude row and of Settings.
- **No failure reason in that case.** The panel row and Settings keep `ProviderPopoverPresentation`
  for "Quota unavailable" and the failure reason, which still follow whether any window is
  current. So a last-known figure shown beside a current window carries no reason line.
- **Last known on arrival.** Under the existing Claude rule a window whose reported reset was
  already past when it was read is last known at once. If it is the lowest, the figure is dimmed
  beside a current higher window.
- **Automatic checks off.** Claude is dimmed for most of the day and "—" once its windows have
  reset, until **Check now**.
- **No reset time, no end.** A last-known reading without a reset time stays, dimmed, without
  limit (no age limit, user decision 2026-11-30).
- **Codex between refreshes.** After a Codex window resets, the figure is the other window, or "—",
  until the next quota refresh, up to five minutes.
- **A reset reported already past.** Such a reading stays shown here, while the widget says
  "Awaiting fresh reading" for it.
- **Dimming is the only cue in the image.** macOS also dims the whole bar on an inactive display,
  and Increase Contrast is not treated specially. The words are in the tooltip, VoiceOver and the
  panel.
- **Unused types.** `MenuBarTitleRenderer` and `OverviewPopoverView` still show an unlabelled
  figure, and `ProviderPopoverView` keeps current first and a superseded percent. Nothing in the
  app shows them.

## 11. Testing

**Changed.**

- `RestoredQuotaReadingPresentationTests.swift:173-187`,
  `theMenuBarShowsTheRestoredPercentUnlabelled`: replaced by a test on
  `MenuBarDashboardRenderer.render(…, now:)`. Claude first: segment text "64%", dimmed; tooltip
  contains "Claude 64%, last known, checked " and "Codex 70%, last known, checked "; the text
  candidates contain "64%?". The `MenuBarTitleRenderer` assertions are removed with it.
- `RestoredQuotaReadingPresentationTests.swift:105-126`,
  `codexShowsTheRestoredReadingWithTheStaleLabelAndNoLastKnownText`: renamed. The popover
  assertions stay. The row now has `quotaIsLastKnown`, `caption == "Last known"`,
  `compactQuotaLabel == "Last known"`, a non-nil `quotaLastCheckedText`, and still
  `statusText == "Stale"` and `value == "70%"`.
- `MenuBarDashboardRendererTests.swift:238-256`, `staleLastKnownGoodKeepsTheSameSegments`:
  inverted. A stale quota keeps the same text and width samples and sets `isDimmed` on the AI
  value only.
- `MenuBarDashboardRendererTests.swift:287-306`, the fixture: it gains a last successful time, and
  the tests pass `now`, so the tests of the current path (`:173`, `:198-200`) keep their
  expectations.
- `RestoredQuotaReadingConsumerTests.swift:89-94`,
  `theHeadlineUsesTheRestoredPercentAsItDoesAnAgedInSessionOne`: retargeted to the new selector
  (window `claude.session`, 64, last known, the restored time).
- `ClaudeQuotaFreshnessPresentationTests.swift:117-170`, the "direct reset" case (`:124`): after
  the reset the panel row has no last-known figure and has "Awaiting fresh reading", and
  `settings.figure` has no percent and the same awaiting text; the assertions on the popover and
  on `settings.value` stay.
- `RestoredQuotaReadingPresentationTests.swift:49-85`,
  `claudeShowsTheRestoredReadingAsLastKnownOnEverySurface`: `settings.value == popover` (`:71`)
  stays, and the test also expects `settings.figure` to be "64%", last known, with a checked time.
- `ClaudeStatusLineMaximumAgePresentationTests.swift:176`: also expects
  "Claude 87%, last known, received " for the 23-hour reading.

**Must stay green unchanged.** `HeadlineQuotaSelectorTests.swift:81-132`,
`MenuBarTitleRendererTests`, the widget, export and alert suites, the label-equals-tooltip pins
(`MenuBarControllerTests.swift:41-42`, `MenuBarDashboardButtonPresenterTests.swift:30, 52, 75`),
the template pins (`MenuBarDashboardButtonPresenterTests.swift:25, 63`,
`MenuBarStatusImageRendererTests.swift:19`), and
`dashboardRetainsStaleDirectClaudeValueAsSeparateLastKnownDetail`
(`SystemDashboardPopoverTests.swift:623-640`), whose reset is before its reading.

**New.**

- **Selector:** each rule in §3; the boundary `resetsAt == now`; a reset at, and before, the
  reading time; an unknown reading time with a passed reset; a non-finite reset; Fable never
  appearing; other Claude windows only without Session and Weekly; Cursor empty even with kept
  windows; Codex current, stale, error with a value, one window superseded, both superseded; every
  line of §8; `checkedTimeText` on the same day and on another day with a fixed calendar and
  locale; a current Session beside a lower last-known Weekly giving the Weekly as last known, and
  the reverse giving the Session as current; an equal percent preferring the current candidate,
  then Session before Weekly; and, across a table of Claude fixtures in which nothing is superseded
  and the lowest window is not a last-known one beside a current one, agreement with
  `ProviderPopoverPresentation`.
- **The mixed case on all three surfaces:** one Claude snapshot with a current Session at 80%
  (status-line, a minute old) and a last-known Weekly at 30% (direct, an hour old, reset ahead),
  usage fresh, at one `now`. The menu bar segment is "30%", dimmed, and the tooltip is
  "Claude 30%, last known, checked " and the time. The panel row has
  `compactQuotaValue == "30%"`, `compactQuotaLabel == "Last known"`, `quotaIsLastKnown`,
  `quotaLastKnownRemaining == "30%"`, `quotaSourceText == "Claude usage"`, the direct reading's
  time, `statusText == nil` and no awaiting text. `settings.figure` is "30%", last known, "Claude
  usage", "Last checked" and the same time, and it equals the texts the panel row was built from.
  `ProviderPopoverPresentation` on the same snapshot still gives "80%", which records that the
  unused popover is the only place left on the old rule. No existing test was found that pins this
  case.
- **Settings:** `figure` after `init`, `update` and `reproject`, for each state of §7 (current,
  last known, the mixed case, one window superseded, every window superseded, no Claude snapshot);
  `figure` equal to the panel row's texts across the same table of fixtures at the same `now`; and
  a hosted `SettingsView`, as `ClaudeCheckNowActionTests.swift:257` already builds one, showing
  "Awaiting fresh reading" and no "Last known quota" line when every window is superseded, and
  "Last known quota 30%" and no "Quota 80%" line in the mixed case.
- **Renderer:** every row of the §5 table, expanded and compact; other metrics never dimmed; width
  samples unchanged.
- **Layout and image:** a dimmed run has the same size and ink rectangle as an undimmed one; the
  rendered value is at about 55% alpha when dimmed and full alpha otherwise; the image is still a
  template.
- **Presenter:** a change from current to last known with the same text installs a new image; the
  plain-text path shows the `?` form.
- **Panel:** every cell of the §6 table; `quotaAwaitingText` with and without a remaining reading;
  a Codex row with another metric unchanged; the standard row omits the separate last-known line
  for Codex.
- **Manual, on an installed build, light and dark:** the Settings Claude row beside the panel row
  in the last-known and awaiting states; the dimmed figure is readable at its 11-point
  size and tells apart from a current one beside it, on the built-in display, an external display
  and an inactive display; the tooltip text; VoiceOver on the status item, including the "—" case;
  a relaunch with the Codex row before its startup check lands; a reset passing while the panel is
  open. If 0.55 fails by eye, the value is changed only with the user's agreement. After
  installing, restart the old widget process by its process ID first (STATUS, 2026-11-13), and
  after any `make package` or `make smoke`, unregister and delete `dist/` (AGENTS.md).

## 12. Documentation

- `README.md`, "Usage and quota monitoring": rewrite the prepared-and-not-released paragraph, which
  says the menu bar shows the percent without a label and Codex shows the **Stale** label. State
  the behaviour in §5, §6 and §7. No version string, per the README contract test.
- `docs/HANDOFF.md`: remove "the menu bar and Overview show last-known values unlabelled" from the
  open items; mark the "Next change" bullet done; correct the "Shown" bullet for Codex; add this
  change as prepared, not released, with the manual checks not yet seen.
- `docs/STATUS.md`: a dated entry, prepared and not released.
- `docs/providers/claude.md`: the Freshness and "After a restart" bullets gain the menu bar and
  panel behaviour and the Settings lines, including after a reset and that all three show the
  lowest still-valid window even when it is last known; note beside "the menu bar is unchanged" in the
  plan-usage paragraph that a last-known figure is now dimmed.
- `docs/providers/codex.md`: the restart paragraph says **Last known** with the checked time beside
  the **Stale** label, and "Awaiting fresh reading" after a reset.
- `docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md`: mark the "Next change" line done, and add
  the backlog line "Delete the unused `MenuBarTitleRenderer` and `OverviewPopoverView` with their
  tests, and `HeadlineQuotaSelector` if nothing else then needs it."
- `docs/superpowers/specs/2026-11-30-persist-last-quota-reading-design.md`: a one-line note at §2
  "Menu bar unchanged" and at the Menu bar and Codex rows of §5 that this spec supersedes them.
- `docs/privacy.md`: no change; nothing new is stored or sent.
