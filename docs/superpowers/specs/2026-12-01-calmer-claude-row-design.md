# A calmer Claude row in the Overview panel

**Date:** 2026-12-01

**Status:** Draft for the user's review. Approval authorizes an implementation plan only.
Implementation, merge, installation, tag and release each still need the user's separate request.

**Scope:** the compact Claude row of the Overview panel (the dashboard that opens from the menu
bar), which is the row shown while Claude's metric is **Remaining**. In its normal state it goes
from six lines to three: the Fable percent moves onto the caption line, and **Check now** and the
Claude API **Check balance** link move inside **Quota details**. **Check now** returns to the row
only when it is needed. **Quota details** gains a **View Claude usage** link for the state that
has none on the dashboard today. Every control stays reachable. The Claude row for any other
metric, the Codex and Cursor rows, Settings, the menu bar, the widget, the Claude schedule, the
quota figure and every piece of copy that exists today are unchanged.

## 1. Problem

User feedback with a screenshot of the installed build (2026-12-01): "the Claude row has too much
stuff stuck on it". The screenshot shows, top to bottom:

```
[Claude] Claude                                   34%
Quota remaining
Check now
Fable                                    8% remaining
Claude API                              Check balance
› Quota details
[Codex]  Codex                                    25%
Quota remaining
```

- **Six lines against Codex's two.** The compact row
  (`SystemDashboardPopoverView.swift:382-517`) always shows the headline (`:384-409`), the
  caption (`:411-419`), **Check now** (`:366-379`, set for every Claude row at
  `SystemDashboardModel.swift:283`), the Fable line (`:437-451`) and the **Quota details**
  disclosure (`:475-514`), plus the Claude API line (`:453-473`) when the user has turned on
  "Show API billing link".
- **More lines in other states.** "Awaiting fresh reading" (`:420-424`), "Couldn't open Claude
  usage. Try again." (`:426-433`), "Automatic checks are off." with **Turn on** (`:361-378`), and
  "Couldn't open billing page. Try again." with **Retry** (`:463-472`): up to eleven lines with
  the disclosure closed.
- **Check now is on the row when it is least needed.** With automatic checks on, opening the
  dashboard already starts a run when five minutes have passed since the last one
  (`docs/HANDOFF.md`, "Claude check when the dashboard opens"). The button is needed when checks
  are off, when the last run failed, or when the row has no figure.
- **The normal state has no usage link.** The headline's **Usage** button appears only while the
  reading is not recent or came from the status line (`ProviderPopoverView.swift:174-177`). The
  "Claude usage" line inside **Quota details** is plain text naming the source
  (`SystemDashboardPopoverView.swift:487-489`), not a link. With a current reading the link is in
  Settings only (`SettingsView.swift:346`).
- **A rule that looks obvious would make the row jump.** A direct reading turns last known 20
  minutes after it was taken (`ClaudeQuotaPresentationSelector.swift:35, 99`), so most opens show
  "Last known" for the seconds until the open-triggered run lands. Showing **Check now** whenever
  the figure is not current would add a line and remove it again on most opens. There is no
  "checking" state to hide it behind.

## 2. Decisions (user, 2026-12-01)

Made after reviewing a mockup of the three layouts considered.

- **Fable on the caption line.** The normal row is three lines: the headline, "Quota remaining"
  with "Fable 8%" at the right, and **Quota details**.
- **Fable gets its own line only when its state differs from the main figure's:** it has a
  failure reason of its own, or one of the two is last known and the other is not.
- **Check now and the Claude API link move inside Quota details.**
- **Check now is on the row only when** automatic checks are off, the last run left a failure
  reason, or there is no reading. Exactly one **Check now** is visible at a time.
- **Quota details gains a View Claude usage link.**
- **The label stays "Quota details"**, which `README.md:331-338` names and
  `scripts/tests/notarize-app-tests.sh:3441` pins.
- **The Claude row for any other metric is unchanged** (`standardProviderRow`,
  `SystemDashboardPopoverView.swift:519-642`). It has no disclosure, so its **Check now**, Claude
  API line and Fable lines stay where they are.

Choices this spec makes that the user has not decided are listed in §10 and marked **(open)**.

## 3. Model

All in `SystemDashboardModel.swift`. Nothing that exists is renamed or removed, and
`checkNowAction` stays `.checkNow` for every Claude row, as
`ClaudeCheckNowActionTests.swift:40-48` expects.

```swift
public struct FableQuotaDetail: Equatable, Sendable {
    // existing fields unchanged
    public enum Placement: Equatable, Sendable { case captionLine, ownLine }
    /// Where the compact Claude row shows Fable.
    public let placement: Placement
    /// What VoiceOver says after "Fable" while it is on the caption line.
    public let captionAccessibilityValue: String
}

public struct AIProvider: Equatable, Sendable {
    // existing fields unchanged
    /// Claude only. True: the compact row shows the check controls on the row.
    /// False: Check now is inside Quota details.
    public let checkNowOnRow: Bool
    /// Claude only. True: Quota details holds the View Claude usage link,
    /// because the headline does not.
    public let claudeUsageLinkInDetails: Bool
}
```

**`checkNowOnRow`.** False for Codex and Cursor. For Claude, true when any of these holds:

1. automatic checks are off (`claudeAutomaticChecksOff`, the same input that sets
   `automaticChecksPrompt`, `SystemDashboardModel.swift:284`);
2. the snapshot carries a failure reason (`providerSnapshot?.claudeQuotaFailureReason != nil`).
   The store sets it on a failed run and clears it on the next reading
   (`ProviderSnapshotStore.swift:77, 105-107`);
3. the figure has no reading (`figure.reading == nil`, the case in which the row shows "—"), which
   includes a missing Claude snapshot.

Age alone does not set it: a last-known figure with checks on and no failure reason leaves
**Check now** inside the details. The value does not depend on the metric; the standard row does
not read it.

**`claudeUsageLinkInDetails`.** True for Claude when `popover.authenticationAction` is `nil`,
otherwise false. So one usage link exists at a time: the headline's **Usage** button exactly as
today, or the link in the details.

**`FableQuotaDetail.placement`**, decided in `fableDetail` (`SystemDashboardModel.swift:351-385`),
which gains the parameter `figureIsLastKnown`. In order:

1. `failureReasonText != nil` (Fable carries a reason of its own) → `ownLine`.
2. There is no Fable window (the "—" detail, `:360-367`) → `captionLine`.
3. `window.isLastKnown == figureIsLastKnown` → `captionLine`.
4. Otherwise → `ownLine`.

**`captionAccessibilityValue`.** "unavailable" when there is no Fable window; otherwise
"<percent> remaining", with ", last known" after it when the window is last known. For example
"8% remaining" and "8% remaining, last known".

## 4. The row, line by line

The compact row shows these lines in this order. A line whose condition is false takes no space.

| # | Line | Shown when |
|---|---|---|
| 1 | Icon, "Claude", the figure, and the **Usage** button | always; the button as today (`provider.action`) |
| 2 | Caption and status at the left; "Fable <percent>" at the right | always; the Fable part when `fable?.placement == .captionLine` |
| 3 | "Awaiting fresh reading", with the window's name in front as today | `quotaAwaitingText != nil` |
| 4 | "Couldn't open Claude usage. Try again." | the headline holds the usage link and its last open failed, as today |
| 5 | The Fable line in today's form | `fable?.placement == .ownLine` |
| 6 | "Automatic checks are off." | `checkNowOnRow` and `automaticChecksPrompt != nil` |
| 7 | **Check now**, with **Turn on** beside it while checks are off | `checkNowOnRow` |
| 8 | **Quota details** | always |

Against today, three things change above the disclosure: Fable usually shares line 2, lines 6 and
7 are conditional, and the Fable line sits above the check controls instead of below them, so
that values come before controls. The Claude API line is no longer on the row.

**Line 2, the Fable part.** One `HStack` on the first text baseline: the existing caption and
status group, `Spacer(minLength: 8)`, then "Fable" in the secondary colour and the percent
(`fable.remaining`, so "8%" or "—") in the primary colour, semibold with monospaced digits. The
whole line is `caption2`, as the caption is today. The Fable part is never orange and carries no
status words: on this line its state is the caption's. It is not a button and has no tooltip.

**When the two do not fit.** If the caption group and the Fable part do not fit on one line at
the panel's width, the row falls back to the caption alone on line 2 and the Fable line in today's
form on line 5 (`ViewThatFits`, available on the macOS 14 target). With the English copy this
happens only for the status that names both streams, such as "Usage stale · Quota sign-in
required" (`SystemDashboardDisplayComponents.swift:11-40`). The Fable part is never truncated.

**Line 5, today's form.** "Fable", then "· Last known", "· Stale", "· Error" or the failure
reason as `compactStatusText` gives them, orange when `statusText` is set, and "<percent>
remaining" at the right (`SystemDashboardPopoverView.swift:437-451`), unchanged.

**States.** "Usage" below is the headline button.

Normal: a current reading, checks on, no failure.

```
[Claude] Claude                                   34%
Quota remaining                              Fable 8%
› Quota details
```

Aged past 20 minutes, checks on, no failure. This is what an open shows until its run lands.

```
[Claude] Claude                            34%  Usage
Last known · Stale                           Fable 8%
› Quota details
```

The last run failed and a reading is kept.

```
[Claude] Claude                            34%  Usage
Last known                                   Fable 8%
Check now
› Quota details
```

No reading yet.

```
[Claude] Claude                             —   Usage
Quota remaining                               Fable —
Check now
› Quota details
```

Automatic checks off, with a kept reading.

```
[Claude] Claude                            34%  Usage
Last known · Stale                           Fable 8%
Automatic checks are off.
Check now   Turn on
› Quota details
```

A current status-line figure beside a Fable value that is last known.

```
[Claude] Claude                            75%  Usage
Quota remaining
Fable · Last known · Stale              10% remaining
› Quota details
```

The longest row: a lower last-known window beside a current one, a limit reset, a failed open of
the usage page, Fable with its own reason, and checks off. Eight lines, against eleven today.

```
[Claude] Claude                            34%  Usage
Last known
Session · Awaiting fresh reading
Couldn't open Claude usage. Try again.
Fable · Claude Code didn't report plan usage  — remaining
Automatic checks are off.
Check now   Turn on
› Quota details
```

## 5. Quota details

The disclosure, its label, its binding to `layout.quotaDetailsExpanded` and its closed default are
unchanged (`SystemDashboardPopoverView.swift:475-485`). Its content becomes two blocks.

**Text block, unchanged** (`:486-512`): `caption2`, secondary colour, in today's order.

1. The source: "Claude usage" or "Reported by Claude Code".
2. "Last known · <percent> remaining", while the figure is last known.
3. "Quota unavailable".
4. The failure reason.
5. "Last checked <time>" or "Received locally <time>".
6. Fable's reset caption: "Resets <time>", "Reset unverified" or "Reset unavailable".
7. "Fable checked <time>", while Fable is last known.

**Action block, new.** It is a sibling of the text block, not inside it, so its buttons do not
take the secondary colour. Six points separate the two. The buttons are borderless and `caption`,
the same as the row's buttons today.

8. One line, `HStack(spacing: 12)` with no separator character, holding whichever of these is not
   on the row: **Check now** (when `checkNowOnRow` is false) and **View Claude usage** (when
   `claudeUsageLinkInDetails`). **Check now** comes first. The line is omitted when it would be
   empty.
9. "Couldn't open Claude usage. Try again.", orange `caption2`, when
   `claudeUsageLinkInDetails` and the last open failed.
10. "Claude API" at the left and **Check balance** at the right, when `apiBillingAction` is set:
    today's line (`:453-462`), moved.
11. "Couldn't open billing page. Try again.", orange `caption2`, and
12. **Retry**, when the last open of the billing page failed: today's lines (`:463-472`), moved.

Expanded, in the normal state with the API link turned on:

```
⌄ Quota details
  Claude usage
  Last checked Dec 1, 2026 at 3:37 PM
  Resets 12/3/26, 5:00 AM
  Check now   View Claude usage
  Claude API                            Check balance
```

**Actions.** **Check now** calls `onClaudeCheckNow`, **View Claude usage** calls
`performClaudeUsageAction()` (`:652-655`), **Check balance** and **Retry** call
`performAPIBillingAction` (`:644-650`): the closures the row uses today. None of them closes the
panel or the disclosure.

## 6. Failure messages after the move

- **Billing.** The message and **Retry** sit directly under the Claude API line, inside the
  details. The link can be pressed only while the details are open, so the message appears where
  the user is looking. Closing the disclosure hides them with the rest; the failure is not
  cleared, and reopening shows it again. It clears on the next successful open
  (`DashboardAPIBillingLinkState`, `:9-40`) and when the panel closes
  (`MenuBarController.swift:430, 518`), as today. Nothing about a billing failure is shown on the
  row.
- **Claude usage.** The message follows the link. While the headline holds the **Usage** button
  it is line 4 of the row, as today. While the link is in the details it is line 9 there. Only one
  of the two can show. If the reading ages while a failure is showing, the link moves to the
  headline and the message moves to the row with it.
- **The quota failure reason** stays inside the details (line 4 of the text block), and on the
  Fable line when it is Fable's own, as today. What changes is that **Check now** is then on the
  row.

## 7. Transitions

- **A run succeeds.** The failure reason clears, so **Check now** leaves the row for the details;
  a direct reading is current, so **Usage** leaves the headline and **View Claude usage** appears
  in the details (a status-line figure keeps **Usage** on the headline, as today). With checks
  off, **Check now** stays on the row.
- **A run fails.** **Check now** appears on the row and leaves the details.
- **A reading ages past 20 minutes.** The caption turns to "Last known", **Usage** appears on the
  headline and the details lose the usage link. No line is added or removed above the disclosure
  when Fable aged with it, which is the usual case because one run fills both.
- **Automatic checks are turned on from the row.** The caption line and **Turn on** go; **Check
  now** stays on the row only if rule 2 or 3 of §3 still holds.
- **The panel is reopened.** The disclosure starts closed, because each open builds a new layout
  (`MenuBarController.swift:432`), as today.

## 8. Accessibility

- **Fable on the caption line** is one accessibility element with the label "Fable" and the value
  `captionAccessibilityValue`: "8% remaining", "8% remaining, last known" or "unavailable". The
  spoken form carries the state that the visible form leaves to the caption.
- **Fable on its own line** is spoken as today.
- **Moved buttons keep their labels:** "Check now" (`ClaudeCheckNowAction.title`), "Check balance
  in Claude API" and "Retry opening Claude API billing page". The new link's visible title and
  label are both "View Claude usage", which is also the label of the headline's **Usage** button
  (`:705-709`). Only one of those two exists at a time, so VoiceOver never meets two buttons with
  that label in the row.
- **The disclosure** keeps its label and the collapsed and expanded states SwiftUI reports. It
  gains the hint "Shows when quota was checked, Check now and links". If the manual check finds
  that VoiceOver does not speak a hint on the disclosure control, the hint is dropped and
  nothing replaces it.
- **Order.** Within the details VoiceOver and the Tab key reach the text lines and then the
  buttons in the order of §5. While the disclosure is closed its buttons are not reachable, by
  design.
- **Colour.** No state is carried by colour alone: the orange status keeps its words, and the
  Fable part on the caption line has none to carry.

## 9. Sizing

No constant in `SystemDashboardPopoverSizing.swift` changes: width 312, minimum height 180,
fallback height 680. The panel's height is still the measured natural height of the same view
(`SystemDashboardPopoverMeasurement.naturalHeight`, `:51-70`), built with the live layout, billing
state and usage state, so it follows the new row without new code.

- **Closed, normal state:** three lines shorter than today with the API link on, two without.
- **Open:** the details hold up to two more lines than today, the action line and the Claude API
  line, plus the failure lines of §6 while they show.
- **Resizes** already happen where the row's height can change: on every snapshot or preference
  update (`MenuBarController.swift:362`), when the disclosure opens or closes (`:471`), and when
  the billing or usage failure state changes (`:589-597`). A **Check now** that moves between
  the row and the details after a run arrives through the first of these.
- **Measuring and showing must agree.** The `ViewThatFits` fallback of §4 depends on width. Both
  the measuring host and the visible host are 312 points wide
  (`SystemDashboardPopoverTests.swift:519`), so they choose the same form.

## 10. Accepted trade-offs

- **Check now is two clicks away in the normal state,** on every open, since the disclosure
  starts closed. Opening the dashboard has usually just started a run, and Settings has the button
  too.
- **Check now is not under "Quota details" by name.** A user who does not open the disclosure
  will not find it there. The label stays for the README pin; the states in which the button is
  needed put it on the row.
- **Check now can appear for a few seconds at first launch** and after every shown limit has
  reset, while the automatic run for that moment is in flight, and then move into the details.
  The row has no figure in those states, so it is short either way.
- **A failure with no reason recorded does not bring Check now to the row (open).** Rule 2 reads
  the failure reason only. An error status that arrives without one and keeps a reading shows
  "Last known · Error" with **Check now** in the details.
- **One usage link at a time (open).** The headline's **Usage** button stays exactly as today,
  and the details hold **View Claude usage** only when the headline does not. The alternative,
  removing the headline button and always using the details, would keep the headline the same in
  every state but put the link two clicks away when the figure is last known or has failed.
- **The source line stays in the details (open).** The reviewed mockup did not show it. It is
  kept because it tells "Claude usage" from "Reported by Claude Code" and `README.md:331-338`
  says the source is there.
- **"Fable —" stays, on the caption line (open).** A plan without a Fable limit shows "Fable —"
  at the right of the caption permanently, where today it has a line of its own. The widget hides
  Fable in that case; hiding it here too would be a separate decision.
- **Fable's own status word is dropped when it shares the caption line.** When both are last
  known the caption's "Last known" stands for both. In the one case where the main figure is last
  known beside a current window, the caption has no "· Stale" and Fable's is not shown either.
- **Fable's reset line in the details is still unlabelled.** "Resets <time>" there is Fable's
  reset, as today. Not in this change.
- **The row for other metrics keeps every line it has today.**
- **No "checking" state.** Pressing **Check now** inside the details gives the same feedback as
  on the row today: the checked time and the figure change when the run lands.

## 11. Testing

Hosted views project at the wall clock (`SystemDashboardModel.init`), and
`ClaudeCheckNowActionTests.now` is `Date()` (`:16`). A fixture that must be current needs a
reading under 20 minutes old with its resets ahead of `Date()`, as
`DashboardQuotaFigureTests.swift:296-299` builds one.

**Changed.**

- `dashboardBillingLinkIsVisibleOnlyWhenOptedInAndMeasured`
  (`SystemDashboardPopoverTests.swift:22-49`): at `:32-38` both heights are measured with the
  disclosure closed, and the failure line is now inside it. Measure both with a layout whose
  `quotaDetailsExpanded` is true, and add that the closed heights with and without a billing
  failure are equal.
- The comment on `ClaudeCheckNowAction.checkNow` (`ProviderPopoverView.swift:22`) says the button
  is "in the dashboard's Claude row"; it becomes "in the dashboard's Claude row or its Quota
  details". The string and its key are unchanged, so `ClaudeCheckNowActionTests.swift:28` stays
  green.

**Must stay green unchanged.**

- `theDashboardRendersOneButtonInEveryStateAndNoneWhenClaudeIsDisabled`
  (`ClaudeCheckNowActionTests.swift:73-90`): its helper opens the disclosure (`:224`), so the
  count of one holds wherever the button sits. Its fixture is an hour old, so the headline still
  holds the usage button.
- `aDashboardClickReachesTheRefreshClosureOnceAndNothingElse` (`:92-103`): a failure reason, so
  the button is on the row.
- `bothLayoutsShowOneTurnOnButtonBesideCheckNowOnlyWhileOff` and
  `turnOnReachesItsClosureOnceAndNothingElse` (`ClaudeAutomaticChecksDashboardTests.swift:83-109`):
  the fixture has no reading, so the button is on the row with the disclosure closed.
- `theDashboardCheckNowButtonRunsTheManualRefreshOnceAndLeavesThePanelShown`
  (`MenuBarControllerTests.swift:1183-1216`): an empty store, so no reading.
- `claudeUsageFailureClearsOnlyAfterSuccessAndResizesTheDashboard`
  (`SystemDashboardPopoverTests.swift:62-80`): the headline holds the link, so the message is on
  the row.
- `dashboardClaudeQuotaDisclosureMeasurementKeepsExpansionState` (`:658-673`),
  `dashboardNaturalHeightTracksEnabledModulesAndProviders` (`:411-442`),
  `theRowsShowTheAwaitingLineAndCodexDoesNotRepeatItsFigure`
  (`DashboardQuotaFigureTests.swift:296-338`), and every model pin on Fable and the compact
  labels (`SystemDashboardPopoverTests.swift:236-340, 544-605, 623-655, 719-729`).

**New.**

- **`checkNowOnRow`:** false for a current reading and for a last-known reading with checks on
  and no reason; true for checks off with a current reading, for each failure reason with a kept
  reading, for no reading, and for a missing Claude snapshot; false for Codex and Cursor; the
  same for the metric Usage.
- **`claudeUsageLinkInDetails`:** true exactly when `action` is `nil`, across current, aged,
  failed, status-line and no-reading fixtures; false for Codex and Cursor.
- **`placement` and `captionAccessibilityValue`:** every rule of §3 — both current, both last
  known, Fable last known beside a current status-line figure, Fable current beside a last-known
  figure, Fable with its own reason, no Fable window with and without a reason, no reading with a
  current Fable.
- **Hosted, disclosure closed, current fixture:** no "Check now", no "View Claude usage" and no
  "Check balance" button; one static text with the value "<percent> remaining" for Fable and no
  separate Fable line. The first of these tests also settles whether a closed disclosure's
  content is absent from the hosted accessibility tree; if it is not, the closed-state checks use
  the model flags and the measured height instead.
- **Hosted, disclosure open, current fixture, API link on:** exactly one "Check now", one "View
  Claude usage" and one "Check balance in Claude API"; pressing each reaches its own closure once
  and no other.
- **Hosted, exactly one of each in every state:** across current, aged, each failure reason, no
  reading, and checks off, with the disclosure open, the buttons labelled "Check now" and "View
  Claude usage" each number one.
- **Hosted, failures:** a failed usage open from the details shows the message under the action
  line and not on the row; a failed billing open shows the message and **Retry** inside the
  details, and **Retry** reaches the billing closure.
- **Height:** closed and current is shorter than closed with checks off; a billing failure
  changes the open height and not the closed one; open is taller than closed in every state.
- **Other metrics:** with the metric Usage the hosted Claude row still shows **Check now**, the
  Claude API line and the "Fable weekly" lines on the row, with no disclosure.
- **Manual, on an installed build, light and dark:** the normal row beside the Codex row; "Fable
  8%" readable at its size and aligned with the figure above it; the aged state for the seconds
  after an open, with no line added or removed when the run lands; a failed run bringing **Check
  now** to the row and the panel resizing; checks off; every button inside the details doing what
  it did on the row; VoiceOver on the caption line, the disclosure and its buttons, including the
  hint. After installing, restart the old widget process by its process ID first, and after any
  `make package` or `make smoke`, unregister and delete `dist/` (AGENTS.md).

## 12. Documentation

- `README.md`, "Usage and quota monitoring": a prepared-and-not-released paragraph after the two
  at `:294-296`, stating the three-line row, where **Check now**, **View Claude usage** and the
  Claude API link now are, and when **Check now** is on the row. No version string, per the README
  contract test. The sentence "The separate Fable detail appears beneath Claude when its selected
  metric is Remaining" (`:383-384`) gains that it is on the caption line unless its state differs.
  The v0.3.6 paragraph at `:331-338` is pinned and is not edited.
- `docs/HANDOFF.md`: a section "Calmer Claude row (2026-12-01, prepared, not released)" with the
  rules of §3 and §4, the open choices of §10, and the manual checks not yet seen.
- `docs/STATUS.md`: a dated entry, prepared and not released.
- `docs/providers/claude.md`: `:47` says **Check now** is "on the dashboard's Claude row"; it
  becomes the row or its **Quota details**, with the three conditions. `:90` says "Fable keeps
  its own line"; it becomes the caption line, or its own line when its state differs. `:167`,
  the reason on the Fable line, stays true and unchanged.
- `docs/privacy.md`: no change; nothing new is stored, sent or opened.
