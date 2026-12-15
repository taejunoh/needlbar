# Install location notice — design

Approved direction: 2026-12-09 (user: "진행해").

## Problem

Needlbar run from outside the Applications folder can be invisible to Spotlight (a folder
excluded under Spotlight Search Privacy, as the maintainer's `~/Developer` was), can run as a
macOS App Translocation copy straight from Downloads, and can leave a second copy that takes
over the widget. README already says to drag the app into `/Applications`; nothing in the app
says so.

## Decision

Guide only. Needlbar never moves, copies or deletes its own bundle.

- A one-time notice window when the app runs from a location that is not OK.
- One quiet line in Settings while the location is not OK, regardless of dismissal.

Rejected: "Move and relaunch" (finding a translocated original needs the private
`SecTranslocate` API, a partial move leaves the duplicate that hijacks the widget, replacing an
existing copy makes Needlbar an updater and desyncs Homebrew). Settings-only (people who cannot
find the app do not open Settings).

## Classification

Pure function, `InstallLocation.classify(bundleURL:homeDirectory:fileExists:)`. The bundle URL
and home are resolved for symlinks and standardized; components compare case-insensitively.

| Order | Case | Rule |
|---|---|---|
| 1 | `.notAppBundle` | last component has no `.app` extension (e.g. `swift run`) |
| 2 | `.translocated` | any path component equals `AppTranslocation` |
| 3 | `.installed` | path components start with `/Applications` or `<home>/Applications` (subfolders OK) |
| 4 | `.elsewhere(installedCopyExists: Bool)` | anything else; the flag is `fileExists` of `/Applications/Needlbar.app` or `<home>/Applications/Needlbar.app` |

Component comparison means `/ApplicationsOld/Needlbar.app` is `.elsewhere`.

## Showing the notice

`InstallLocationNotice.shouldShow(location:dismissedLocation:smokeRun:) -> Bool`:

- false on a smoke run (`ClaudeUsageProbeSwitch.isDisabled()`), for `.notAppBundle` and for `.installed`;
- otherwise true when `dismissedLocation` differs from the location key.

Location key: the case plus the standardized bundle path — `elsewhere:<path>`,
`duplicate:<path>` (for `.elsewhere(installedCopyExists: true)`) — or the constant
`translocated` (the translocated path is random per launch). Including the case means a copy
dismissed while alone shows the duplicate notice once another copy appears in Applications,
which is the widget-hijack case.

Recorded in UserDefaults `needlbar.installLocation.noticeDismissedLocation`, only on `Not Now`
or closing the window. Not on appearance, not on Quit. So: once per location, and again if the
app lands somewhere new.

The controller is built only in the production launch configuration, like
`ClaudeUsageOnboardingController`.

## Window

Same non-modal `NSWindow` pattern as `ClaudeUsageOnboardingWindowController`. The default
button (Return) is `Not Now`, because the window can appear at login.

| Case | Title | Body | Buttons |
|---|---|---|---|
| `.elsewhere(false)` | Move Needlbar to Applications | Needlbar works best from the Applications folder. From here, Spotlight and the widget may not find it. Quit, drag Needlbar into Applications, and open it from there. | `Quit and Show in Finder`, `Not Now` |
| `.elsewhere(true)` | Another Needlbar is in Applications | Open the Needlbar in the Applications folder and delete this copy. Two copies can make the widget use the wrong one. | `Quit and Show in Finder`, `Not Now` |
| `.translocated` | Move Needlbar to Applications | macOS is running a temporary copy of Needlbar. Quit, drag Needlbar into the Applications folder in Finder, and open it from there. | `Quit Needlbar`, `Not Now` |

`Quit and Show in Finder` reveals this bundle (`NSWorkspace.activateFileViewerSelecting`) and
then terminates. Before terminating, the window is closed with its answer callback cleared, so
the close is not counted as `Not Now`. If termination is denied (AppDelegate can answer
`.terminateLater` while child processes are reaped), nothing is recorded, no completion runs,
and the notice shows again next launch. `Quit Needlbar` only terminates (no reveal: the path is a read-only mount).
Reveal and terminate are injected closures.

## Order with the Claude onboarding

`presentProductionOnboarding()` returns immediately (it must not await the notice:
`ProductionLifecycleController.start()` awaits it before starting metrics and refresh). It
presents the location notice first and calls
`claudeUsageOnboarding?.presentIfNeeded()` from the notice's completion. The completion runs
exactly once: immediately when no notice shows, or on `Not Now` / close. On Quit it does not
run; the Claude question waits for the next launch.

## Settings line

On the Layout page, in `settingsDetailContent` under `page == .layout`, between the page
header and the segmented picker, when the classification is `.elsewhere` or
`.translocated`: secondary text "Needlbar is not in the Applications folder, so Spotlight may
not find it." and a `Show in Finder` button (reveals the bundle; for `.translocated` the button
is omitted). Nothing shows for `.installed` or `.notAppBundle`.

## Files

- New `Sources/Needlbar/App/InstallLocation.swift`: classifier, `shouldShow`, controller,
  presenter protocol, copy.
- New `Sources/Needlbar/App/InstallLocationNoticeWindowController.swift`.
- `Sources/Needlbar/App/AppDelegate.swift`: construct in production; sequence in
  `presentProductionOnboarding()`.
- `Sources/Needlbar/Settings/SettingsView.swift`: the Layout-page line, with the location and
  the reveal closure injected (defaults: classify `Bundle.main.bundleURL`, reveal via
  NSWorkspace). Invariant: `swift test` and `swift run` classify as `.notAppBundle`, so
  existing Settings layout tests see no new line.
- README install section: one sentence that Needlbar reminds you if it runs elsewhere.

## Tests

- Classifier table: `/Applications/Needlbar.app`, `/Applications/Utilities/Needlbar.app`,
  `~/Applications/x/Needlbar.app`, `~/Downloads/Needlbar.app`,
  `/private/var/folders/ab/T/AppTranslocation/UUID/d/Needlbar.app`, `/ApplicationsOld/Needlbar.app`,
  a non-`.app` path, `/applications/Needlbar.app` (case), elsewhere with and without an
  installed copy.
- `shouldShow`: smoke run false; installed false; not-app false; stored equals key false;
  stored differs true; translocated with `translocated` stored false; stored
  `elsewhere:<p>` and now duplicate at the same path → true.
- Controller with a fake presenter: `Not Now` and close record the key and call completion
  once; Quit records nothing, calls reveal (elsewhere only) and terminate, no completion;
  not shown calls completion once immediately.
- Sequencing: the Claude presenter is not called before the notice completes.
- Window: Return is bound to `Not Now`; the translocated variant has no reveal.

## Translocation and Homebrew (checked 2026-12-09)

Translocation is decided by quarantine flags, not location. Homebrew's cask quarantine code
ORs in `0x0100` on staged files, and real cask installs on this Mac carry `0181` / `01c1`,
which the system policy query answers "do not translocate". So cask users in `/Applications`
do not see the notice. A Gatekeeper-approved copy (`00c1`) still translocates, so
`.translocated` stays notice-worthy.

Known limit: a browser-quarantined copy moved into `/Applications` with `mv` (not Finder) can
run translocated and get the "drag into Applications" wording. Rare, and not detectable without
the private API; accepted.

## Amendment (2026-12-15): copy

The buttons use sentence case, like the rest of Needlbar's own windows, and the duplicate
case's body now says which copy to delete. The button still reveals this copy, which is the
one the text says to delete. No behaviour changes.

| Case | Body | Buttons |
|---|---|---|
| `.elsewhere(true)` | Needlbar is also in your Applications folder. Quit, delete this copy, and open the one in Applications. Two copies can make the widget use the wrong one. | `Quit and show in Finder`, `Not now` |
| `.elsewhere(false)` | unchanged | `Quit and show in Finder`, `Not now` |
| `.translocated` | unchanged | `Quit Needlbar`, `Not now` |

The titles, the other two bodies and the Settings line are unchanged. Return is still bound
to `Not now`.
