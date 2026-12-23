# Needlbar Development Status

## 2026-12-23 v0.3.20 public artifact verified

The independent tagged Release run `51423995842` (push of tag `v0.3.20`) completed with both validate and publish
SUCCESS at frozen release G `a42e374e4d257cc371ae88ffdca4b73a796f27b9`, the PR #121 merge commit. Tagless run
`51396651050` previously completed validation SUCCESS with publish SKIPPED at the same G. Tag `v0.3.20` was created
at G and must never be retargeted. Its tag object is `5c2cedb01e2f2551cacf2228a8d2e537092d0b82`. Both runs succeeded
on attempt 1. Main CI run `51396630421` at G passed on attempt 1.
The tagless run's ZIP (SHA-256 `a42d2f9442eb1eaf13ed8d732a5e66d2415b11a2bbc4b861db6d355d465026d4`) is not the public asset: its host CDHash
is `515260cb5167472a6dd4407f79ee30cead02f453`, which differs from the public host's below, while the widget CDHash
is the same.

Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.20
Release ID: `495177336`; published `2026-12-23T20:17:53Z`.
The release has exactly two assets. Public ZIP asset ID: `930230182`; checksum sidecar asset ID: `930230180`.
Public ZIP (9988880 bytes) SHA-256:
`4f65dc5575b14bfc5bc3b88b759786f0ba0b7756d57a65f849e23aa5da702bf1`.
Public checksum sidecar (91 bytes) SHA-256:
`06e23933f32675a4363b7d067ecb3e6b6917a7e21383dd636de242d0c0a965ba`.

A fresh download of the public ZIP and its checksum sidecar passed the checksum check, and both file hashes and sizes
match the GitHub asset digests. The release body equals `docs/releases/v0.3.20.md` at G. `verify-bundle.sh` passed on
the extracted bundle: host and widget report 0.3.20 / 23, team `3BMF4LM6TM`, strict deep Developer ID signature,
stapled ticket and Gatekeeper acceptance. Code directory hashes of the public bundle: host
`bd974a5a258f8dba123a856e961695b889ecebe4`, widget `88130aab8005b1b41b1583d47bd9dbb16966660c`. The app-bundle smoke
ran against the public bundle in an isolated temporary root and passed. Public verification does not establish native
macOS 14, overnight/reset, authentication renewal or sustained unattended recovery acceptance.

v0.3.20 ships one fix over v0.3.19: the disclosure arrows in the dashboard are readable in light mode (PR #120),
prepared in PR #121. Quota reading, the timing of Claude checks and stored data did not change. The README's dashboard
pictures, light and dark, were rendered again with the new arrow; nothing else in them changed.

Homebrew: `taejunoh/homebrew-tap` commit `f836664a579f4ebd6b8c861efde7fc6976ebbaa2` ("needlbar 0.3.20") updates the
Cask to the measured public ZIP SHA-256 above. `cask-edit.py`, `ruby -c`, `brew style`, strict online
`brew audit --cask` and `brew fetch --cask --force` passed, and the fetched cache file's SHA-256 matched. The Cask was
not installed.

Installed: the public v0.3.20 build was installed to `/Applications` on 2026-12-23 at 20:30Z with
`scripts/install-local.sh`. The new CDHashes equalled the public ones above, the host and widget processes mapped the
installed executables, one plug-in registered, and the startup `quotaRefresh` completed with success at 20:30:30Z. The
backup is `needlbar-runtime/backups/pre-v0.3.20.6Y3dvc` (a local build of `67d8c89`, the same app code, showing
v0.3.19).

## 2026-12-23 v0.3.20 release preparation

- **Version.** 0.3.20 build 23 in both Info.plist files, because build 22 is public.
  `.github/workflows/release.yml` selects `docs/releases/v0.3.20.md`.
- **Scope.** One app fix merged since v0.3.19: the disclosure arrows are readable in light mode (PR #120). PRs #118
  and #119 changed only documentation.
- **Installed check.** A local Developer ID build of `67d8c89` has been in `/Applications` since 2026-12-22: signature
  and CDHash checked, host and widget running the installed files, one widget plug-in, and a startup quota check that
  completed with success. The maintainer looked at the arrows in it and found them right.
- **CI failures since v0.3.19.** None, and no run was rerun.
- **Hand checks.** On 2026-12-22 the maintainer decided that VoiceOver and macOS 14 and 15 need no check by hand; they
  stay listed as unverified in the release notes. Drops from other apps are still unchecked.
- **README pictures.** The dashboard pictures with the new arrow went into the public-record PR.
- Nothing was tagged or released by this change; the release is the entry above.

## 2026-12-22 Disclosure arrows readable in light mode (merged, PR #120)

Shipped in v0.3.20.

- **Fault.** The arrow beside "Quota details" and "Additional addresses" was 1.8:1 on white in light mode. It is
  the system's, and ignores `foregroundStyle` and `tint`.
- **Fix.** Both lines are now `DashboardDisclosure`, whose `DisclosureGroupStyle` draws the arrow in the caption's
  grey. VoiceOver still finds an `AXDisclosureTriangle` with its state, hint and press. An
  `accessibilityRepresentation` was tried first and rejected: its press did nothing.
- **How it was found.** An offscreen look check of the dashboard on 2026-12-22, in light mode, with Increase Contrast
  and with always-visible scroll bars, found no clipping or overlap. Not covered by it: the real window's material and
  shadow, a drawn scroll bar, and Settings with Increase Contrast.
- **Tests.** `DashboardDisclosureTests` compares the drawn strength of arrow and caption in light and dark, open and
  closed, and presses the triangle. The maintainer confirmed the arrows by eye on an installed build of `67d8c89`.

## 2026-12-18 v0.3.19 public artifact verified

The independent tagged Release run `50253008525` (push of tag `v0.3.19`) completed with both validate and publish
SUCCESS at frozen release G `f5e3ef199445c487ea829eb5ac04b26ef97c0282`, the PR #117 merge commit. Tagless run
`50249290089` previously completed validation SUCCESS with publish SKIPPED at the same G. Tag `v0.3.19` was created
at G and must never be retargeted. Its tag object is `79b0f24c8bd1d8395e03cc6f700f8a066607e410`. Both runs succeeded
on attempt 1. Main CI run `50190124163` at G passed on attempt 1.
The tagless run's ZIP (SHA-256 `e85f3f0760c8453057f7e5f6082d2771d8e9dc0c3d6c9656b9eb56aca1ebd7c4`) is not the public asset: its host CDHash
is `ca4da182de69fab44bd0398fe4f9b7a55ed34059`, which differs from the public host's below, while the widget CDHash
is the same.

Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.19
Release ID: `487593885`; published `2026-12-18T08:31:10Z`.
The release has exactly two assets. Public ZIP asset ID: `900130502`; checksum sidecar asset ID: `900130493`.
Public ZIP (9989429 bytes) SHA-256:
`e0bac326ce2fb62e2f128cf2795a46d02a71123f427e31cda43ff45fad1747b4`.
Public checksum sidecar (91 bytes) SHA-256:
`d7d5295dcb9cbb2e66bf7a55e29c12ceb8ef2d6d0f4fadd41b9e3e2ad74441b0`.

A fresh download of the public ZIP and its checksum sidecar passed the checksum check, and both file hashes and sizes
match the GitHub asset digests. The release body equals `docs/releases/v0.3.19.md` at G. `verify-bundle.sh` passed on
the extracted bundle: host and widget report 0.3.19 / 22, team `3BMF4LM6TM`, strict deep Developer ID signature,
stapled ticket and Gatekeeper acceptance. Code directory hashes of the public bundle: host
`526364333a87a8dfb3643f5fa1b37aa22b7a41c1`, widget `7825426b0046f366ecd663c28eb1229a952d5b0c`. The app-bundle smoke
ran against the public bundle in an isolated temporary root and passed. Public verification does not establish native
macOS 14, overnight/reset, authentication renewal or sustained unattended recovery acceptance.

v0.3.19 ships two fixes over v0.3.18: the menu bar item has no tooltip (PR #116) and the public-IP lookup waits
60 seconds after a failure and no longer delays readings (PR #115), prepared in PR #117. Quota reading, the timing of
Claude checks and stored data did not change.

Homebrew: `taejunoh/homebrew-tap` commit `20d7ceffc86ccfd92026057d8ea19d21aaaea8f0` ("needlbar 0.3.19") updates the
Cask to the measured public ZIP SHA-256 above. `cask-edit.py`, `ruby -c`, `brew style`, strict online
`brew audit --cask` and `brew fetch --cask --force` passed, and the fetched cache file's SHA-256 matched. The Cask was
not installed.

Installed: the public v0.3.19 build was installed to `/Applications` on 2026-12-18 at 14:11Z with
`scripts/install-local.sh`. The new CDHashes equalled the public ones above, the host mapped the installed executable,
the widget process started from the installed plug-in, one plug-in registered, and the startup `quotaRefresh`
completed with success at 14:12:01Z. The backup is `needlbar-runtime/backups/pre-v0.3.19.abpImx` (a local build of
`68a757a`, the same app code, showing v0.3.18).

Still open: the hand checks listed in the preparation entry below; whether the stray menu bar tooltip stays away in
daily use; Anthropic's answer to the 2026-11-25 inquiry; native macOS 14 acceptance; the Codex move off `auth.json`.

## 2026-12-17 v0.3.19 release preparation (released 2026-12-18 as v0.3.19)

- **Version.** 0.3.19 build 22 in both Info.plist files, because build 21 is public.
  `.github/workflows/release.yml` selects `docs/releases/v0.3.19.md`.
- **Scope.** Two app fixes merged since v0.3.18: the menu bar item has no tooltip (PR #116) and the public-IP lookup
  waits 60 seconds after a failure and no longer delays readings (PR #115). PRs #109 to #114 changed only
  documentation, images, release tooling, tests or the install script, not the app.
- **Installed check.** A local Developer ID build of `68a757a` has been in `/Applications` since 2026-12-17: signature
  and CDHash checked, host and widget running the installed files, one widget plug-in, and a startup quota check that
  completed with success. The stray tooltip was not reproduced before or after, so the fix is checked by its test
  (no `toolTip` assignment), not by hand.
- **CI failures since v0.3.18.** Main run 50093634598 (`3ceb6e3`, PR #113) failed in `window-watch-tests.sh` with
  "SIGTERM: the stray script never started its sleep": the test signalled the runner before the background script had
  written its pid. This change makes the test wait for that pid, and the stray-process run wait for it before exiting.
  Runs 49953271766 and 49966571431 failed on their branches before merge (a v0.3.18 record sentence, and the
  window check while it was being written) and were fixed there. No run was rerun.
- **Still open:** the same hand checks as v0.3.18 (VoiceOver, Increase Contrast, always-visible scroll bars, drops from
  other apps, the dashboard in light mode, macOS 14 and 15 by hand).
- Nothing was tagged or released by this change.

## 2026-12-17 The menu bar item has no tooltip (merged, PR #116)

Released in v0.3.19. The status item's button never gets a `toolTip`.

- **What was seen.** On 2026-12-17, in v0.3.18, a tooltip ("Claude 92%, last known, checked 11:06 AM / Not shown:
  Disk, Codex") appeared over another app, away from the menu bar.
- **Cause (inferred, not reproduced).** On macOS 27 AppKit can miss the pointer leaving the remotely hosted status
  item and keep its tooltip as showing; any later assignment to `button.toolTip` then shows it at the pointer.
  This comes from the code, the 2026-12-07 diagnosis and where the tooltip window appeared. v0.3.16 reduced the
  assignments to real text changes but did not remove them.
- **Why v0.3.18 made it likelier.** Its "Not shown" line gave the item a tooltip most of the time, so one could be left
  as showing when the text next changed. Before, only a last-known or awaiting figure had one.
- **Removed.** `applyHoverHelp`, `MenuBarHoverHelp`, `MenuBarDashboardRenderResult.hoverHelp` and its renderer
  code, `overflowProviderNames` (nothing else used it) and `StatusItemHandle.tooltip`. The presenter has a comment
  saying why the button must not get a `toolTip`. The image, the dimming, the fitting and overflow rules are
  unchanged. `MenuBarDashboardRenderResult.tooltip` is now `accessibilityText`, the VoiceOver label and the
  Settings preview's accessibility value. Dashboard and Settings tooltips are untouched.
- **Where the information is.** Last-known and awaiting wording: the VoiceOver label and the dashboard row. What
  the image leaves out: the caption under the Settings preview ("Not shown: ...").
- **Tests.** The presenter test with a recording button presents a last-known, a changed, a crowded and the text
  and icon fallback results and expects no `toolTip` assignment and a nil `toolTip`, with the last-known wording
  still in the accessibility label. Hover-help tests were deleted; the spoken-text, dimming and fitting
  assertions stay, and the hidden-module list is asserted through the layout's `moduleIDs`.

## 2026-12-17 Public-IP lookup waits after a failure and no longer delays readings (merged, PR #115)

Released in v0.3.19. Only `SystemMetricsService` changed; showing the public IP stays off by default.

- **Problem.** Only successful lookups were cached, so after a failure every one-second refresh asked
  `api64.ipify.org` again, and every reading waited for the answer, up to the two-second timeout.
- **Fix.** The lookup runs in its own task, one at a time. A refresh uses the answer that is ready, so a new
  address appears in the first snapshot after it arrives. A failed or timed-out lookup is not repeated for
  60 seconds. A success is still kept for five minutes; the expired address stays visible while its
  replacement is fetched and is dropped if that fails.
- **Setting.** Turning it off removes the address from the next snapshot, cancels the running lookup and
  ignores its late answer. Turning it on again asks at once. Other settings changes do not shorten the wait.
- **Tests.** `SystemMetricsServiceTests` covers these rules with an injected clock and provider. The failure,
  timeout, slow-lookup, refresh and late-answer tests failed on the old code first. No real lookup was made.
- **Known effect.** If a lookup fails right after the Mac wakes, before the network is back, the address
  stays blank for about a minute.

## 2026-12-17 README shortened, details moved to docs (merged, PR #113)

No product code changed. `README.md` went from 735 to about 160 lines and describes only the current release.

- **Moved.** Feature behaviour is in the new `docs/features.md`, rewritten for the current release. The full
  Anthropic terms text is in `docs/anthropic-terms.md`, unchanged; the README keeps a short version under the
  same heading. The maintainer acceptance procedure is in `docs/native-acceptance.md`, with example paths in
  place of local ones. The status-line source and the billing feasibility harness are in
  `docs/providers/claude.md`.
- **Removed.** The "New in" sections and the per-version sections. `docs/releases/` holds v0.3.4 and later;
  GitHub Releases and this file hold the earlier ones. A release no longer adds a "New in" section to the README.
- **Corrected.** The provider table said Claude quota uses existing provider authentication and named only
  three providers. It now says `/usage` through the installed Claude Code, and includes Gemini.
- **Disclosed.** The README and `docs/privacy.md` now say that `tokscale-core` downloads public price lists
  (LiteLLM on GitHub, OpenRouter) about once an hour, and that the Codex access token is sent to OpenAI for the
  quota request. Both were already true and were missing from the documents.
- **Picture.** One README picture shows the open dashboard under a menu bar at its real size, in light and dark.
  It replaces the separate dashboard picture and the enlarged menu bar strips. It is composed from the app's own
  renders with sample data; the bar, the system icons, the clock and the background are drawn.
- **Open, not fixed here.** After a failed public-IP lookup `SystemMetricsService` tries again at the next
  one-second refresh, because only successes are cached. Fixed in the entry above.

## 2026-12-17 Release contract trimmed to a data file, a checker and an opt-in hook

No product code changed. The release metadata contract in `scripts/tests/notarize-app-tests.sh` (4,241 of its
5,400 lines, almost all of its run time) pinned STATUS history, old release notes and README wording through a
chain of rewritten copies of the same checks. It is replaced by:

- **Data.** `docs/releases/public-releases.json` holds the last two public releases (seeded from the v0.3.17 and
  v0.3.18 records below). `scripts/release/record.rb EVIDENCE_ENV DATA_JSON` writes a record from the evidence file
  (RELEASING step 7) and refuses a ZIP or sidecar digest that disagrees with the measured one.
- **Checker.** `scripts/release/release-contract.rb` (`make release-contract`, Ruby 2.6 and newer, 0.06 s) compares
  values: plists, `body_path`, release notes, README download links and claims, and every value of the two newest
  STATUS records against the data file. The state (prepared or settled) comes only from the plist and that file.
  Wording is pinned only for six README statements, two overclaim patterns, the claim and preparation phrases;
  values that could be swapped (the two run IDs, ZIP and sidecar digests, asset IDs and sizes, host and widget
  CDHashes, G and the tag object) must sit beside their own label in one sentence.
  `make release-contract-test` proves each rule on a fixture tree, and the pre-push hook in a scratch repository.
- **Hook and CI.** `.githooks/pre-push` runs the checker on the pushed commit, never the working tree, and on every
  `v*` tag push, where a check that cannot run (no Ruby, unreadable commit) fails the push. Opt in with
  `make hooks`; `git push --no-verify` skips it. The `validate` job of `release.yml` runs the checker with
  `--tag "$GITHUB_REF_NAME"` right after checkout on tag pushes, so CI does not rely on the hook.
- **Dropped on purpose.** Twelve old pins that guarded copy, not facts: section titles such as "New in v0.3.18",
  the "maintainer gate" and "routine Claude login" sentences, STATUS headings older than the previous release,
  frozen v0.3.5 notes, and README line 212 while lines 114 and 719 stay. While a release is prepared, the README may
  say "not yet released". New rejections: missing not-endorsed sentences, empty notes, a changed tag object, and
  a README or notes claiming macOS 14 acceptance passed or Claude authentication recovery.
- **Size.** `notarize-app-tests.sh` went from 5,400 to 1,167 lines; `make notarize-test` plus
  `make release-contract-test` take about 9 s together (the old script alone took 25 to 43 s).

## 2026-12-17 Steering documents trimmed, local install script (merged, PR #111)

No product code changed.

- **HANDOFF.** `docs/HANDOFF.md` went from about 6,500 to about 850 words. It keeps the current state, the
  standing limits, how Claude quota works today (and the approaches that are retired), the open items, the
  approved separate work and the parked dashboard directions B and C. The per-release sections (v0.3.9 to
  v0.3.15, the 2026-11-30 and 2026-12-01 Claude changes), the PR list, the source file list and the old
  open items about the direct token path are gone; STATUS, the specs, `docs/releases/` and
  `docs/providers/claude.md` hold them. Open items were checked against this file and the source: kept
  are the Anthropic answer, the Codex move off `auth.json` (`codex.rs` still reads it), the hand checks,
  native macOS 14 acceptance and the roadmap backlog. Dropped as done or gone: the compact Claude overview
  refinement (the redrawn row names the window and keeps the others in the details), every item about the
  Keychain lookup, the usage endpoint and credential renewal, and the v0.3.15 observation checks.
- **AGENTS.md.** The reading order is HANDOFF, the latest STATUS entry, then the spec for the task. The
  v0.1 spec stays as the source for layer boundaries. The rules that served only the v0.1 plan are gone
  (one numbered task at a time, test-first where the plan says so, "v0.1-excluded features"). It now says
  that Homebrew Ruby must come first on `PATH` (the system Ruby 2.6 fails `notarize-app-tests.sh` on
  `filter_map`) and that CI compiles with Xcode 16.2 / Swift 6.0.3 on macOS 15.
- **CONTRIBUTING.md.** The v0.1 opening line and the plan-based rules are corrected, and the Swift traps
  that differ between CI and newer local toolchains are listed.
- **Moved from HANDOFF.** One fact was in no other file: `make smoke` (and so `make verify-local`) starts
  the app with the real home folder, so its launch restores from and rewrites the real
  `~/Library/Application Support/Needlbar/quota-last-readings-v1.json` and the alert ledger, although it
  starts no `claude`.
- **`scripts/install-local.sh`.** It replaces the 40-line command of `docs/RELEASING.md` step 6:
  `--app PATH | --zip PATH [--expect-cdhash-file FILE] [--backup-label TEXT] [--dry-run] --yes`. Without
  `--yes` it prints the plan and changes nothing. It checks the candidate (strict deep signature, team
  `3BMF4LM6TM`, bundle IDs, widget and App Group, the CDHash file), stages a copy next to the installed app,
  backs up the installed app and tests the ZIP, stops the host by PID, swaps the apps, registers the new
  one, stops the old widget process by PID, opens the app and waits up to 60 s for the host and widget to
  map the installed inodes and for one plug-in. A failure after the swap, or Ctrl-C, restores and reopens
  the old app; what was moved is read from the file system, not from flags, and the staging folder is never
  deleted while it holds the old app unless the install succeeded. A signal after success is ignored. Backups go to `needlbar-runtime/backups/` beside the primary checkout, or
  `NEEDLBAR_BACKUP_DIR`. `scripts/tests/install-local-tests.sh` (`make install-local-test`, part of
  `make test`) runs it through the hook `NEEDLBAR_INSTALL_TEST_ROOT` with fake system tools and an install
  root in a temp folder; the script refuses a hook root that is or is inside `/Applications`. The script
  was never run against the real app, Launch Services or a real widget process; those paths are covered by
  the fakes only, so the first real install should start with `--dry-run`.

## 2026-12-16 Retro guards: window check in `make swift-test`, early Swift compile job

Two checks that earlier runs showed were missing, and a few documentation lines. No product code changed.

- **Window check.** `make swift-test` now runs `swift test` through `scripts/tests/run-swift-tests.sh`. It compiles
  `scripts/tests/window-watch.swift` once into a temporary directory, runs the tests as a child and watches that
  child's process tree: every 50 ms it reads the window list and reports any on-screen window the tree owns (owner, size,
  layer, time). It reads only; windows of other processes are never printed or stored. The target fails with a message
  that names the windows and points to AGENTS.md; a test failure's own status wins. Opt-in fixtures
  (`NEEDLBAR_SETTINGS_NATIVE_REVIEW`, `NEEDLBAR_ANALYTICS_FIXTURE_CAPTURE_DIRECTORY`) skip it, and a session whose window
  list cannot be read says so on stderr and continues. It can miss a window shown for less than one poll. A slower look
  (250 ms) also fails on a tree-owned window at the status window level (25), which does not show in the on-screen list;
  that was checked only on made-up lists and on earlier logs where every unordered render window sat at level 0, not
  against a real status item.
- **Contract tests.** `scripts/tests/window-watch-tests.sh` (`make window-watch-test`, part of `make test`) covers the
  classification on made-up lists, exit codes, the message, the opt-in skip, a test failure winning, SIGINT and SIGTERM
  leaving no process behind, all with stubs in place of `swift test`. Its one end-to-end proof, with a real tiny window,
  runs only when `CI=true` and is skipped locally.
- **CI.** A second job, `swift-compile`, runs beside `test` on macos-15 with Xcode 16.2: the bridge with
  `bridge-test-runtime`, then `swift build --build-tests`, 20 minute timeout. Three of the last eleven CI failures were
  compile errors that only the pinned Swift 6.0.3 reports, found after about 8 minutes of Rust steps. The release
  workflow contract in `scripts/tests/notarize-app-tests.sh` now pins both CI jobs.
- **Documentation.** AGENTS.md (tests stay off the desktop), `docs/RELEASING.md` step 0 (read every CI failure since the
  previous release; fix a rerun-passed test before the preparation PR), CONTRIBUTING.md (the `tokscale-core` pin is read
  with `git submodule status`, and the window check), and the v0.3.18 record below, which now says the public build was
  installed to `/Applications` (its pinned sentence moved with it; `docs/HANDOFF.md` said the same stale thing).

## 2026-12-17 v0.3.18 public artifact verified

The independent tagged Release run `49946685590` (push of tag `v0.3.18`)
completed with both validate and publish SUCCESS at frozen release G
`6a36b5704add7737583c52d41b00a29eef323bc5`, the PR #108 merge commit. Tagless run `49934372024` previously completed
validation SUCCESS with publish SKIPPED at the same G. Tag `v0.3.18` was created at G and must never be retargeted.
Its tag object is `a4bcb4847d85cd7064337951f92b31ded949e623`. Both runs succeeded on attempt 1.
The tagless run's ZIP (SHA-256 `4172748203fd1c630d5bc02aa31af352f732aa29cf8ec2fab3c15b867d43cca7`) is not the public asset: its host CDHash
is `846ee1e05a145534667cb74406a349fb77bdd330`, which differs from the public host's below, while the widget CDHash
is the same.

Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.18
Release ID: `485697271`; published `2026-12-17T01:30:45Z`.
The release has exactly two assets. Public ZIP asset ID: `893383404`; checksum sidecar asset ID: `893383401`.
Public ZIP (9993028 bytes) SHA-256:
`fabd6baa4bf3369188c2db27b672170694530034980d18d5c4e73b609a4aea94`.
Public checksum sidecar (91 bytes) SHA-256:
`191cfa9f13fe9abbb55bc7885391c86c25adcd37ff400b88159bc9a177135289`.

A fresh download of the public ZIP and its checksum sidecar passed the
checksum check, and both file hashes match the GitHub asset digests.
Extracted host and widget report 0.3.18 / 21, with minimum macOS 14.0, and
are arm64 executables. Strict deep Developer ID signature (`codesign --verify
--deep --strict`), team `3BMF4LM6TM`, hardened runtime, stapled ticket, and
Gatekeeper acceptance passed; Gatekeeper assessed the source as Notarized
Developer ID. Code directory hashes of the public bundle: host
`7823af09e27078aafd0005d67d708966bedb26c5`, widget `f51918d79945f7b1ef1c29cea6cbe80b3da9eeb3`.
The app-bundle smoke ran against the public bundle in an isolated
temporary root; smoke passed. Public verification does not establish native macOS 14,
overnight/reset, authentication renewal or sustained unattended recovery
acceptance.

v0.3.18 ships the native panel behaviour (PR #100), the redesign tokens and widget fixes (PR #102),
the AI zone (PR #103), the system zone, header, footer and battery health (PR #104), the panel
fixes (PR #105), the Settings window and its provider, Notifications and Data pages (PR #106), and
the Menu Bar & Dashboard page with System Info (PR #107), prepared in PR #108. Quota reading, the timing of Claude
checks and stored data did not change. Automatic Claude checks stay opt-in.

Homebrew: `taejunoh/homebrew-tap` commit `90e612ece962b98365c6906bcc7180537ea8d58b` ("needlbar 0.3.18")
updates the Cask to the measured public ZIP SHA-256 above. `cask-edit.py`, `ruby -c`, `brew style`,
strict online `brew audit --cask` and `brew fetch --cask --force` passed, and
the fetched cache file's SHA-256 matched. The Cask was not installed.

Main CI at G: run `49934369817` failed on attempt 1 in one test, `RefreshCoordinatorTests.swift:852`
(`cursorProviderUnavailableQuotaIsUnavailableWhileClaudeRemainsAnError`). The test polled for Cursor and then
asserted Claude at once, while the coordinator records failures one provider at a time; the app code had not changed
since v0.3.17. Attempt 2 passed. The test now polls until both providers hold (a test-only change after this release).

Installed: the public v0.3.18 build was installed to `/Applications` on 2026-12-16 US Eastern
(2026-12-17T01:55Z). The staged CDHashes equalled the public ones above, the host and widget processes
mapped the installed executables, one plug-in registered, and the startup `quotaRefresh` completed with
success. The backup is `needlbar-runtime/backups/pre-v0318-78c35f2.wlkNs5`. The maintainer saw the widget
with the last-known Claude reading dimmed, "Last known" with its time, the Critical mark kept and Fable dimmed.

Still open: the hand checks listed in the preparation entry below; Anthropic's answer to the
2026-11-25 inquiry; native macOS 14 acceptance; the Codex move off `auth.json`.

## 2026-12-16 v0.3.18 release preparation (released 2026-12-17 as v0.3.18)

- **Version.** 0.3.18 build 21 in both Info.plist files, because build 20 is public.
  `.github/workflows/release.yml` selects `docs/releases/v0.3.18.md`, and the release metadata
  contract test is now `test_v0318_release_metadata_contract`; the v0.3.17 one runs on a fixture.
- **Scope.** What merged since v0.3.17: the native panel behaviour (PR #100), the redesign tokens and
  widget fixes (PR #102), the AI zone (PR #103), the system zone, header, footer and battery health
  (PR #104), the panel fixes (PR #105), the Settings window and its provider, Notifications and Data
  pages (PR #106), and the Menu Bar & Dashboard page with System Info (PR #107). PRs #96 to #99 and
  #101 changed only documentation, images, release tooling or the funding file, not the app.
- **Notes and docs.** The release notes are for upgraders from v0.3.17. The README has a **New in
  v0.3.18** section, and its dashboard and Settings descriptions, `docs/brand.md` (colour inside the
  app), `docs/architecture.md`, `docs/privacy.md` and the provider pages now describe the redesigned
  surfaces. Download links and "publicly available" lines stay on v0.3.17 until the public-record change.
- **Checked by hand** on the installed build `78c35f2`, macOS 27, light mode, 2026-12-16, by the
  maintainer: the Settings window with its title beside the sidebar and a readable selection; a
  physical drag of Disk onto CPU with the preview following; Esc during a drag; ⌥⌘↓ twice; ⌘W; and the
  window position, height and module order after a relaunch.
- **Still open** (the hand checks of the PR 5 entry that are not above, and the rest): a physical
  drag in the AI providers list, and in both lists on macOS 14 and 15; a drop of text or a file from
  another app; a click on a row's empty middle, ⌥⌘↑, and the keys with a checkbox focused; a real right
  click on a row; the preview's place under the title strip with the page scrolled; System Info values
  selecting and copying, with Pressure at warning and critical; the Settings sidebar and a scrolled
  page under the title strip on macOS 14 and 15; VoiceOver (moving a row, the sidebar, the AI rows and
  the system rows); Increase Contrast; always-visible scroll bars; the dashboard in light mode; and the
  dashboard on macOS 14 and 15 by hand.
- Nothing was tagged or released by this change.

## 2026-12-16 Redesign PR 5: Menu Bar & Dashboard page, System Info, module pages deleted (merged, PR #107)

Spec: `docs/superpowers/specs/2026-12-15-dashboard-redesign-design.md`, sections 6.3, 6.5 and 8.5. PRs 4 and 5 go out
together as the Settings release. Eight pages now: Menu Bar & Dashboard; Claude, Codex, Grok, Gemini; Notifications;
Data & Privacy; System Info. `SettingsStudioPage` is `.layout`, `.provider`, `.notifications`, `.data`, `.systemInfo`:
`.module` and `SettingsStudioTab` (the "Settings surface" picker) are gone.

- Menu Bar & Dashboard: the install notice (only outside Applications) and the menu bar preview stay put; the groups
  under them scroll. Preview: a 480 x 32 strip (radius 6, black 6%, white 8% in dark; `DesignStyle.previewStrip`) with the
  status item drawn by the menu bar's own renderer at 240, at true size, 12 from the right edge. Caption under it
  (`MenuBarPreviewCaption`): "Showing CPU, RAM and AI. Not shown: Disk, Network, Battery."; with nothing drawn "Showing
  the Needlbar icon." (new copy). `shown` is what the two-line image draws (`MenuBarDashboardTwoLineLayout.moduleIDs`, the
  same list the status item's own "Not shown" help uses), not `MenuBarDashboardRenderResult.moduleIDs`, which is the
  one-line title's fit and can leave out a module the image draws.
- Groups: "Modules" (six rows in the saved order: grip, icon, name and one checkbox each for the menu bar and the
  dashboard, every checkbox labelled in full, "Show CPU in the menu bar"; the caption; the pull-down "Use compact
  defaults" with "For the menu bar" and "For the dashboard"), "AI providers" (four rows in `aiOrder`, the same row, the
  spec's caption) and "Network on the dashboard" (the two IP switches, each on its own, and the existing caption).
  Storage is unchanged: one order, one provider order, visibility per surface; nothing is migrated.
- Reordering without a mouse, all ending in one `SystemMonitorSettingsModel.moveModule(_:by:)` or `moveAIProvider(_:by:)`
  (-1 up, +1 down, nothing at an end): ⌥⌘↑ and ⌥⌘↓ while a row, or a checkbox in it, has the focus (`onKeyPress` on the
  row), "Move Up" and "Move Down" in the row's context menu (dimmed at the ends), and the same two as VoiceOver actions. A
  row's value is its place ("2 of 6"), and a move is announced ("CPU, 2 of 6"). The row's tooltip says "Drag to reorder, or
  press ⌥⌘↑ or ⌥⌘↓." It is on the part of the row that has no checkbox, so it is not a checkbox's help; VoiceOver gets the
  same words as the row's hint. The up and down buttons are removed.
- VoiceOver structure of a row: no container. The row's focus target (the clear view behind the checkboxes, the thing the
  keyboard focus lands on) is the one element that carries the name, the place as its value and the two move actions, and
  the two checkboxes follow it, each with its full label. A container with the name as well would be read twice, and
  without the name the focus target was an unlabelled element. Not checked with VoiceOver itself (hand check 3).
- Dragging: a grouped form is not a list, so `onMove` does nothing there; a row uses `onDrag` and `onDrop`. A dragged row
  puts a marker of a declared type (a property list, own process only: nothing readable reaches another app) on the
  pasteboard, and its list and id stay in process (`SettingsDragState`, 120 s). A type of our own that the system does not
  declare comes back from the pasteboard with nothing in it, which a test showed and an Info.plist entry would cure but a
  test process does not have. A drop accepts only the marker while a row of the same list is being dragged and nothing
  dragged is a file, and highlights only then, so text, a file, a row of the other list or a stale marker are refused and
  nothing lights up. A `.plist` or `.entitlements` file conforms to the marker's type, so the file check is what refuses it
  after a cancelled row drag, whose state outlives it (nothing tells the app a drag was cancelled). Every update of a drag
  held over a row of its list renews the 120 s and sets the highlight from the same check, so a slow drag does not run out
  and a stale one is not left lit. Dragged down a row lands after the one it is dropped on, dragged up before it.
- The whole row reacts: the 32 pt content and the gap above and below it up to the next row, the whole width, empty middle
  included (checkboxes keep their own clicks). The focused row is drawn by the row (an outline and a quiet fill, 4.6:1 and
  4.7:1 on the worst backdrops in the active window, 3:1 needed; half as strong when the window is not active), not by the
  system ring, which landed on a checkbox. The row's focus target sits behind the checkboxes and a tap on the row focuses it.
  The column heads use the row's own spacing (8 pt), so they sit over their checkboxes.
- Row height: the list rows ask for 32 and come out at about 36 to 37. A grouped form adds 10 pt above and below and keeps a
  row at 36 pt or more (measured on SDK 14, 15 and 27: a padded 32 row was 52); `settingsListRowHeight` reports the content
  shorter so a row is at the form's minimum, not 52. The pinned preview starts 20 pt under the title bar, which the
  window's own title strip fills, and the list scrolls under neither.
- System Info: read-only label and value rows over the four presentation models (`SystemInfoContent`, values selectable):
  CPU (Model, Cores, Core groups, Sampled), Memory (Total, Compressed, Wired, Swap, Pressure, Sampled; GiB), Disk (System
  volume (/), Total in GB as on the dashboard, Sampled), Network (Reported interface names, Traffic sampled), with the notes
  under the groups (Memory: "Compressed and Wired are part of used memory. Swap uses disk space."; Disk: "Capacity is for
  the system volume."; Network: "Names reported by macOS. They may include loopback and VPN interfaces."; the spec's table
  is amended: the old notes explained figures that are no longer on the page). Stale says "Last known · <time>"; nothing read says "—" (VoiceOver "Unavailable") and why in the sampled
  row. Pressure at warning or critical is a `StatusText`. Only the volume name may truncate (middle, tooltip). No rate,
  percentage or address.
- Deleted with their last reader: the four `Settings*InformationView` files, `SettingsStudioConfigurationPane`,
  `SettingsStudioCard`, `SettingsStudioSection`, `SettingsStudioToggle` (`SettingsStudioComponents.swift`), the surface
  picker, `SettingsNetworkIPVisibility`, the per-view `freshnessText`/`stateLabel` (now `sampledText` and
  `trafficSampledText` on the values). `PerCoreActivityBars` stays: the dashboard draws it. The presentation models keep
  their live fields (usage, idle, per core, rates, addresses): their model-level tests are the rule tests of 8.5.
- `SystemMonitorSettingsModel.move(_:before:)` and `moveAIProvider(_:before:)` are gone (only tests called them).
- Tests: nothing here posts or sends an event, orders a window, activates the app or starts a drag session. They run on the
  real Settings window, built and laid out and never ordered (`SettingsOffscreenHost`): accessibility frames, the menu a
  point would open (`menu(for:)`), the drag-destination methods with a fake `NSDraggingInfo` on a private, uniquely named
  pasteboard, accessibility actions and presses, and bitmaps. `SettingsOrderRowWiringTests` covers the reaction at the
  edges, the empty middle and beside the checkboxes, drops (down, up, own list, refusals), the context menu items and their
  ends, the announcement, the refusal of `.plist` and `.entitlements` files, the renewal and the highlight of a held drag,
  the focus target's name, place and actions, the column heads over their checkboxes, both IP switches, the compact
  defaults and the preview; `SettingsOrderRowLookTests` the focus outline (3:1 active, dimmed inactive) and the tooltip; `SettingsMenuBarDashboardPageTests`, `SettingsSystemInfoTests`,
  `SettingsWindowLayoutTests`; the four information suites keep their model cases. `SettingsReviewPicturesTests` draws
  the review pictures when `NEEDLBAR_REVIEW_PICTURES` names a folder.
- Hand checks, required before the Settings release (nothing above can do them without a mouse or a keyboard):
  1. A physical drag of a row, in both lists, on macOS 14, 15 and 27: it starts, the target row highlights, a drop
     reorders, a drop of text or a file (a `.plist` too) from another app does nothing and highlights nothing. Press Esc
     while dragging over a row: the highlight goes away. One physical drag before merge is required: no test proves what
     the drag item puts on the pasteboard, and the fake drag the tests use is built by hand.
  2. A click on a row's empty middle focuses the row (outline drawn, no ring on a checkbox), and ⌥⌘↑ and ⌥⌘↓ then move it,
     also while a checkbox in the row has the focus (Keyboard navigation on).
  3. A VoiceOver move: "Move Up" or "Move Down" from the actions menu and the announcement ("CPU, 2 of 6").
  4. The preview following each change, and its place below the title strip with the page scrolled.
  5. System Info values select and copy, including Pressure at warning and critical.
  6. The sidebar selection on macOS 27 (it draws black offscreen), and a real right click on a row.
- Follow-up: the presentation models still carry fields nothing reads any more (usage, idle and per-core percentages of
  `SettingsCPUInformationValue`; used and available bytes and the used percent of `SettingsRAMInformationValue`; the same and
  the read and write rates of `SettingsDiskInformationValue`; the rates, local and public addresses of
  `SettingsNetworkInformationValue`). Their model-level tests are the rule tests of 8.5; remove the fields and those cases
  together when the spec says so.

## 2026-12-16 Redesign PR 4: Settings window and its provider, Notifications and Data pages (merged, PR #106)

Spec: `docs/superpowers/specs/2026-12-15-dashboard-redesign-design.md`, section 8.4. PRs 4 and 5 go out together as
the Settings release: until PR 5 the layout page and the five module pages are the old content inside the new window.

- Window: 720 x 560 (was 960 x 720), style mask `[.titled, .closable, .resizable, .fullSizeContentView]`, transparent
  title bar, no minimize, zoom disabled. Width fixed at 720 (content min and max), height 440 up to the screen's visible
  height (the content view is full size, so the limits are the visible height less 8 pt, nothing for the title bar).
  Frame autosave name `NeedlbarSettingsWindow` (a review window and the tests pass none); the first show centres a
  window that came back with no saved frame, once. The title is the selected page's
  name: `SettingsNavigation` (owned by the controller, read and written by `SettingsView`) holds the page, the controller
  sets `window.title` from it, and the page is kept while the app runs. `fittedFrame` is unchanged.
- Shell: a plain two-pane layout, a sidebar `List(selection:)` in the sidebar style (200 wide, the system's medium row,
  16 pt icon, name in `body`) beside the page. Sections: Menu Bar & Dashboard; System (the five module pages, until
  PR 5); AI providers (Claude, Codex, Grok, Gemini, fixed order); Notifications; Data & Privacy. No page eyebrow, 24 pt
  title or description.
- Provider pages are grouped forms. Display (all four): "Value" pop-up (Remaining, Usage, Cost, Connection) and "Shown in"
  ("Menu bar and dashboard", "Menu bar", "Dashboard" or "Hidden") with "Change…" going to the first page. Claude: Quota
  (Quota, awaiting line, reason as a warning status line with detail, Source, Last checked or Received locally, Fable
  weekly, Fable last checked, Check now, View Claude usage, the failed-open line; the old connection caption is the
  group's last row), Automatic checks (switch, the caption as the group's last row), Claude Code status line (switch, Status with the five
  texts, Reconnect and Disconnect bridge, the error line, the two paragraphs as the group's last row), API billing. Codex: Connection
  (the `ProviderLoginCopy.statusLine`, a failure as a status line, "Sign in with ChatGPT" disabled while a sign-in runs),
  API billing. Grok: the sentence and "Open Grok Spending". Gemini: the sentence. Notifications: the switch and the status
  sentence. Data & Privacy: "Export snapshot…", the result and the caption. "Alerts" is gone (the tab, "System threshold
  alerts are not available yet." and "Open Notifications").
- Captions are the last row of their group (`SettingsFootnote`), not the system footer: the footer is body size,
  primary and right-aligned when the binary is linked against SDK 14 or 15 (what `swift build` and CI produce) and
  small, grey and left-aligned against SDK 27, and its left edge differs too. A row takes the row labels' inset under
  every stamp. Group titles use `SettingsGroupTitle` and the forms the explicit grouped form and bordered button
  style. Left to the system on purpose: the page canvas (grey for 14 and 15, white for 27), the sidebar selection,
  the pop-up's value weight and the button chrome.
- Kept for PR 5: `SettingsStudioCard`, `SettingsStudioSection` and `SettingsStudioToggle` (the layout page, the preview and
  the hardware cards still draw with them), `SettingsStudioPage.module`, the "Settings surface" picker (now Menu bar and
  Dashboard only) and the up and down buttons. Only the custom sidebar left the components file.
- Deleted: `SettingsStudioSidebar`, `SettingsStudioTab.alerts`, the Claude connection card (`claudeUsageRow`), the two
  private title extensions in `SettingsView.swift` that nothing read.
- Tests changed on purpose: `SettingsCardSpacingLayoutTests` became `SettingsWindowLayoutTests`;
  `SettingsStudioNativeReviewTests` (sizes, no autosave); the view-level cases of `SettingsQuotaFigureTests` (label and
  value rows in place of one-line texts); `ClaudeUsageConnectionRowLayoutTests` (the card clearance became Check now
  keeping one width, the group drawing in every state, and a reason with a detail line wrapping whole);
  `tabsCannotRouteAlertsIntoVisibility`; the API billing source check, the window minimum check;
  `ProviderBrandSurfaceContractTests` (the sidebar replaces the card and the connection rows, which no longer carry an
  icon); `DesignStyleTests` (the sidebar's accent allowance left with the sidebar); `AccessibilityHostedView` (a node
  that does not answer an accessibility key is skipped, as a source list's outline rows raise otherwise; numeric
  values and frames by value). New: `SettingsWindowTests` (style mask, limits and the full-size content height,
  autosave name, title following the page, centring once, a saved frame kept), `SettingsProviderPagesTests` (each
  control and text of 6.4 once, the Value pop-up through its title element, the sign-in through a failure, the bridge in
  each of its five states and its error line, Source, Last checked, Fable rows, reason and detail lines, a failed
  open), `SettingsWindowLayoutTests` (every page in both appearances and heights: ink in the page area only, and one
  known text per page and state; the layout and module pages with long data taller than with ordinary data),
  `SettingsFormHosting`, `SettingsRendering`. A blank Data or provider page fails the matrix (checked by mutation).
- Test counts on macOS 27.2 with Ruby on PATH first: `make test` exit 0; Swift Testing runs of 818 tests in 68 suites,
  509 in 23, 85 in 4, 39 and 5; Cargo all ok.
- Looks: judged from `swift build` binaries (LC_BUILD_VERSION minos 14.0, sdk 14.0), re-stamped copies for 15.0 and 27.2
  compared on the same pages; every page drawn light and dark with synthetic data (Claude last known, fresh, failed,
  the bridge disconnected, waiting, connected, changed and unsupported; Codex idle, signing in, failed; Grok, Gemini,
  Notifications, Data in each result state; layout and module pages). The page background is the window's, painted
  under the views. Under sdk 27 the offscreen picture draws the selected sidebar row solid black (no material); the
  sdk 14 and 15 pictures draw it grey. Hand checks still due: the sidebar under the transparent title bar on macOS 14,
  15 and 27, the 27 selection, ⌘W, the position after a relaunch, VoiceOver in the sidebar. The sidebar row pitch is
  28 linked against 14 or 15 and 32 against 27 (the system's).
- Window title: AppKit's own title started right after the window buttons, so "Menu Bar & Dashboard" began on the sidebar and
  ended on the page. `window.title` still follows the page (VoiceOver, the Window menu) and `titleVisibility` is `.hidden`;
  the page's name is drawn over the page pane only (`SettingsTitleStrip.swift`): the title-bar font, one line, from the
  page's 20 pt padding, centred on the window buttons, dimmed when the window is inactive (`controlActiveState`), no mouse
  events (`hitTest` is nil, so the strip drags the window), not an accessibility element. The controller hosts it above the
  page because a SwiftUI scroll view is an AppKit view that extends under the title bar and is drawn over anything SwiftUI
  puts beside it; under the text is a `.windowBackground` visual effect view, which is the canvas of every page (the window
  paints that material; `NSColor.windowBackgroundColor` is a different grey under SDK 14 and 15, and an empty `ScrollView` or
  `Form` does not paint it), so a scrolled page is hidden under the title bar and the strip matches the page. The longest
  title is 150 pt in a 519 pt pane. Tests: `SettingsWindowTitleTests`, whole window offscreen in both appearances: no ink
  right of the buttons over the sidebar, the title over the page from the padding and centred on the buttons for every page,
  no seam to the page, the strip unchanged when the page is scrolled, hit testing and accessibility. Mutation-checked:
  restoring the visible title, taking the sidebar spacer out, letting the strip take hits and dropping the surface each fail.
  Run also under copies of the test helper stamped for SDK 14.0 and 15.0 (`vtool`), where the page canvas is grey. Hand check
  still due: a scrolled page under the strip in a real window on 14, 15 and 27 (an offscreen drawing cannot show how the material
  composites, so the tests prove the picture and not the compositor).
- Tests no longer show windows or status items (`MenuBarController`'s Settings action reached
  `SettingsWindowController.showSettings()`, which orders the window front and activates the app). `WindowPresentation.onScreen`
  is the app's way to show a window controller's window; `SettingsWindowController`, `AnalyticsWindowController` and
  `MenuBarController` take it as `show` / `showSettingsWindow` and tests pass a `WindowPresentationRecorder`. The render helpers
  no longer order their windows front, the `MenuBarController` test helper defaults to the fake status item factory, and the
  Analytics shell fixture host orders its window front only for the opt-in capture. Opt-in fixtures that still show windows:
  `settingsStudioNativeReview` (`NEEDLBAR_SETTINGS_NATIVE_REVIEW=1`) and the Analytics fixture capture
  (`NEEDLBAR_ANALYTICS_FIXTURE_CAPTURE_DIRECTORY`). A read-only `CGWindowListCopyWindowInfo` poll every 50 ms during the
  suites found no window owned by the test process. `make swift-test SWIFT_TEST_FILTER=NeedlbarTests` after both changes:
  828 tests in 69 suites passed.

## 2026-12-16 Dashboard redesign: installed check and two panel fixes (merged, PR #105)

PRs #102 to #104 are merged. A local build of `859faa0` replaced the app in `/Applications` (backup
`needlbar-runtime/backups/pre-redesign-4143f73.qXD9Rs`).

Seen on macOS 27 in dark mode: the AI rows first with Low marked, the system rows and graphs,
battery health 90% as in System Settings, Quota details growing the panel, and "Checking…" beside
the name. Two faults, both because the panel opens without activating the app:

- **Tooltips never showed.** AppKit shows them only in an active app. The panel now sets
  `allowsToolTipsWhenApplicationIsInactive`, and RAM and Disk show theirs anywhere on the line.
- **Action buttons were grey** and read as captions. They now use the fixed blue `action` token, at
  least 4.5:1 on the panel.

Tests: `make swift-test` passes (796 app tests). Still to check: both fixes on an installed build,
light mode, Increase Contrast, always-visible scroll bars, VoiceOver, and the widget.

## 2026-12-15 Redesign PR 3: system zone, header, footer, battery health (merged, PR #104)

Spec: `docs/superpowers/specs/2026-12-15-dashboard-redesign-design.md`, section 8.3. With PR 2 this
completes the dashboard half of the redesign; PRs 1 to 3 go out together.

- System zone: one row per visible module in the saved order, inset hairlines, columns 72 + 64 + 12 + 140.
  CPU 38 high (per-core bars 140 x 20), RAM 54 (capacity bar, free and swap, pressure), Disk 86 (capacity
  bar, volume and free, I/O band), Network 68 (transfer band; the three address lines add 60 when on), Battery
  38 ("Plugged in · Health 96%"). A band is two legends and a 140 x 28 sparkline (`data`, `dataSecondary`).
  Stale: the value at the last-known opacity and the warning "Stale" in place of the bar, cores or battery
  text; the height does not change. No battery: "—" and "Unavailable". Pressure warning or critical replaces
  "Pressure normal" with a status line. The rings, section headers, trend metrics and CPU Idle are gone; RAM
  and Disk "used of total" are the value's tooltip and part of its VoiceOver value.
- Header 36 (16 pt glyph, "Needlbar", no subtitle) and footer 36 (three 24 pt text buttons, titles and
  shortcuts unchanged). Heights: everyday setup 597, four providers 671, with the three address lines 731,
  AI only 300, system only 370, Claude only 471.
- VoiceOver: headings "Needlbar", "AI quota" and "System" (the last two have no visible label); each system
  row is one element (label and the spec's value, starting "Stale, " when stale); address lines stay
  separate elements and "Additional addresses" a disclosure.
- Battery health: `SystemMetricConversions.batteryCapacities(from:)` reads each key at the top level, then in
  `BatteryData`, and takes `NominalChargeCapacity` before `AppleRawMaxCapacity`. On the Mac this was
  measured on (macOS 27.2.1) that is 5621 / 6249, 90%; the top-level keys are absent there.
- The sparkline keeps its lines 3 pt (2 pt under 20 pt high) inside the plot, so a peak is not half cut off;
  data that is all zero draws a baseline, one sample between gaps draws a dot, no data stays blank.
- Review fixes: the system rows' right region and sparkline take the width that is left (140 at 288, about
  123 with always-visible scroll bars, where the content is 271), so rows start at x 16 either way; the RAM
  line never ends in an ellipsis (spacing 0, and whole-number amounts when the full text does not fit);
  "Additional addresses" is part of `SystemDashboardPopoverLayout` and resizes the panel like Quota details;
  a rate or amount moves to the next unit when its rounded value reaches the divisor ("1.0 MB/s", never
  "1000.0 KB/s"); Network with no reading says "Unavailable"; battery capacities read only the keys they
  need and treat a full-charge capacity of 0 as missing. Presentation fields no view reads are deleted.
- Tests changed on purpose: `everyDashboardSectionTitleIsAHeadingAndTheCoresAreOneImage` became
  `theDashboardHasTwoZoneHeadingsAndEachSystemRowIsOneElement`. New: `SystemZoneTests` (presentation texts and
  spoken values, row and panel heights, stale, no battery, pressure, address lines, column ink),
  `batteryCapacities` cases, the sparkline inset and its edge cases, `SystemZoneDrawnTests` (columns at both
  content widths, the RAM line at its longest, hover tooltips, the stale mark on all five rows, the
  dimming of value and sparkline by pixel, the panel growing with the addresses, the single per-core image).
- Test counts on macOS 27.2 with Ruby 4.0 first on PATH: `make test` exit 0; Swift Testing 85 tests in 4
  suites (widget support), 794 in 66 (app), 509 in 23 (core), 39 in 1 (status line), 5 in 0.
- Not done (hand checks): every module on at 1440 x 900 with the Dock showing, with no scrolling; IP rows and
  ⌘C; Health equal to System Settings; dark, Increase Contrast and Reduce Transparency on the real panel;
  VoiceOver through the system rows; the click on "Additional addresses" (the AX press is tested, the 24 pt
  click area is not).

## 2026-12-15 Redesign PR 2: AI zone, width 320 (merged, PR #103)

Spec: `docs/superpowers/specs/2026-12-15-dashboard-redesign-design.md`, section 8.2. Not shippable
alone: the new rows sit above the old ring sections until PR 3.

- Panel width 320 (`SystemDashboardPanelSizing.width`). AI is always the first zone:
  `SystemDashboardPresentation.showsAIZone` and `systemModuleIDs` (the saved order without AI);
  `moduleIDs` is derived from them. Nothing is migrated or written, and the menu bar keeps the saved order.
- Quota rows (Claude, Codex): figure in the `figure` type, a 6 pt capsule bar (`data`, or the status colour
  at Low and Critical), a caption with the fixed window name, countdown and age, and Fable on the right of
  that line. Plain rows (Gemini, Grok, Claude with another metric) use the `value` figure. Heights: Claude
  92, Codex 72 (92 with the API link), plain 54 (74 with a button), Quota details open +114 (+94 without
  the API line). Action buttons moved to an action line, so the figures form one column.
- One status mark after the name: a stream status, else Critical, else Low. A stale quota stream alone no
  longer marks a row ("Stale" stays for usage; `statusText` itself is unchanged, the new `mark` is what the
  row draws). The checking indicator (spinner and "Checking…") shows only while a check runs with Check now
  not on the row; the row's height does not change.
- Quota details lists the other windows (`QuotaWindowLine`: "Weekly 81% · resets in 4d", a reset window is
  "—" and "Awaiting fresh reading"), replacing the bare "Resets <date>" line. Codex's last-known caption
  names a relative age; Grok's caption is "Quota is in Grok Spending".
- VoiceOver: each row is one summary element (name, figure, mark, bar and caption), then Fable, the reason
  lines, the disclosure (hint on it alone) and the buttons with their full titles. The AI zone has no visible
  label; its accessibility heading is still "AI usage" until PR 3 renames both headings (the PR 3 test
  `everyDashboardSectionTitleIsAHeadingAndTheCoresAreOneImage` is where that changes).
- Settings: the layout page says "On the dashboard AI is always first." on the dashboard surface.
- Tests changed on purpose: `moduleIDs` order (3 places), the 312 width assertions, the hosted Claude and
  Codex row assertions that read caption words (they read the row's summary now), the usage-failure order in
  `ClaudeRowLayoutTests` (under the action line, not above the disclosure), `RestoredQuotaReadingPresentationTests`
  (added `mark == nil`; `statusText` is unchanged). New: `AIZoneRowTests` (AI first, levels, one case per
  row of section 5, marks, details), `AIZoneLayoutTests` (heights, one column of figures, the action line,
  the disclosure notifying once).
- Test counts on macOS 27.2 with Ruby 4.0 first on PATH: `make test` exit 0; Swift Testing 85 tests in 4
  suites (widget support), 756 in 63 (app), 502 in 23 (core), 39 in 1 (status line), 5 in 0.
- Review fixes (same branch): the figure-edge preference key is gone (a bitmap test reads the figures'
  right edge); Fable on its own line is one VoiceOver element reading "Fable · Last known" in secondary
  (a stale quota has no "Stale" and no orange; errors, sign-in and the plan-usage reason stay warnings);
  a Fable window whose limit reset since it was read is superseded like the other windows ("Fable —",
  "Awaiting fresh reading"; the rule is `ProviderQuotaFigureSelector.isSupersededByReset`); mark priority
  is sign-in or error, Critical, Low, stale usage, and VoiceOver always says low or critical first
  (spec section 5 amended); a Codex row with no reading and no error says "No current reading";
  VoiceOver skips a dash the caption explains. The action line is its own view (`AIActionLine`): the Check
  now label cannot wrap, spacing drops from 16 to 8 when only 271 pt are left, and the disclosure's click
  target is 24 pt high over the chevron, the gap and the label without changing the row height.
- Fields with no reader left were removed from `AIProvider` and `FableQuotaDetail` (`caption`,
  `statusText`, `compactQuotaLabel`, `compactQuotaAge*`, `statusShowsSymbolBesideCaption`,
  `FableQuotaDetail.resetCaption`) together with `ProviderTitleRowAlignmentPolicy`; their assertions
  moved to what is drawn (`mark`, `figure`, `rowCaption`, `rowCaptionHelp`, `accessibilitySummary`,
  `detailWindows`). `compactQuotaValue` stays: it feeds the figure, and `ClaudeRowPlacementTests` reads it.
- Not yet hand-checked: a mouse click on the Quota details label and the 24 pt area around it (no automated
  test: SwiftUI's tap gesture does not fire from synthetic events), light and dark on a real panel (the
  offscreen render shows accent buttons grey), a
  relaunch showing last known without orange, automatic checks off, opening the dashboard with checks on
  (spinner, then the new figure), Quota details opening with the window following, VoiceOver through one row.

## 2026-12-15 Redesign PR 1: tokens, colour rule, widget fixes (merged, PR #102)

Spec: `docs/superpowers/specs/2026-12-15-dashboard-redesign-design.md`, section 8.1. The layout
does not change; rings, sections and order stay.

- Tokens: `DesignTokens` (`Sources/NeedlbarWidgetSupport`, plain numbers) and `DesignStyle`
  (`Sources/Needlbar/Design`, `Color` and `Font`). The three scripts that list the support files
  one by one name the new file; the widget builder fails closed without it.
- Colour rule: rings, per-core bars, trend series, the header glyph and the section icons use
  the fixed cobalt `data` colour (not the system accent). Series 2 is a grey that also differs
  in form (1 pt line, no fill; series 1 is 1.5 pt over a 12% fill). The four Settings
  information views lose blue, purple, cyan and orange (RAM "Pressure: Normal" is now secondary
  instead of green). A source test keeps those hues out of `Sources/Needlbar` outside
  `Analytics`.
- Widget: the Fable text dims with the figure and the bar (`WidgetQuotaColumn.contentOpacity`,
  0.45, unchanged); `costText` groups thousands: "$1,126.93".
- Tests changed: `costShowsTwoDecimalPlacesWithADollarSign` lost its "$1234.50" case, which the
  comma replaces. After the review fixes (below) `trackOpacity` takes `dark:` and its test and the
  spec's colour table say why.
- Review fixes: the greys (second series, track, plot) are `ShapeStyle`s that read `colorScheme` and
  `colorSchemeContrast` where they are drawn (a `Canvas` uses `context.environment`), so nothing
  reads `NSWorkspace`; SwiftUI's contrast is read-only, so tests and previews set
  `designContrastOverride`. Dark keeps a 10% track under Increase Contrast (20% white left the
  cobalt bar 2.28:1). The hue scan also flags `.tint`, `accentColor`, red, yellow, teal, indigo,
  mint, pink and brown, with an allowlist of two uses (sidebar selection, the unused
  `SevenDayUsageChart`). Settings Upload rate is primary text with a series dot; RAM pressure
  warning and critical use `StatusText`.
- Test counts on macOS 27.2 with Ruby 4.0 first on PATH (the system Ruby 2.6 cannot run
  `notarize-test`): `make test` exit 0; Swift Testing 85 tests in 4 suites (widget support), 716 in
  61 (app), 502 in 23 (core), 39 in 1 (status line), 5 in 0.
- Pending for release preparation: the data-colour note in `docs/brand.md` (cobalt `data`, grey
  second series, status colours only for status) is not written yet.
- Not yet hand-checked: bars and graphs stay cobalt with the system accent set to orange; Increase
  Contrast on and off, in light and dark; the widget after its process is stopped by PID
  (last-known Claude column dims Fable; a cost over $1,000 shows its comma).

## 2026-12-15 Native panel behaviour (merged, PR #100)

Spec: PR 2 section 2 of the 2026-12 UI review. Not released. A local build was
installed and checked by hand on 2026-12-15; see the end of this entry.

Items by P-number
- P1 panel surface: one `.popover` material under one window-colour tint at 0.85 (was a
  material plus a second material plus 0.94), the window shadow on, and a stretchable rounded
  `maskImage` so the shadow follows the corners. `invalidateShadow()` after each `setFrame`
  (not needed on macOS 27, kept for 14 and 15, which could not be measured). AppKit turns
  `masksToBounds` on itself when the corner radius is set; the spec's "masksToBounds is false"
  assertion was dropped for that reason.
- P1c status item highlight: no effect on the remotely hosted menu bar, deferred. It was built,
  installed and reverted: on macOS 27 the item stayed plain black with the panel open.
- P2 menu bar: AI keeps its place when more than three modules are on (only when a provider is
  shown on the menu bar), and the hover help adds "Not shown: <names>" only when a module is
  hidden. Settings sentence updated. No saved or default order changes.
- P3a click target on the Quota details and Additional addresses labels; P3b footer buttons
  as 24 pt targets with hover and pressed backgrounds.
- P4 widget: last-known reading dimmed with "Last known · <time>" and its level word kept; empty
  state "Nothing to show yet" (not for WidgetKit's redacted placeholder).
- P5 VoiceOver: section titles and Settings titles are headings; the per-core bars are one
  "CPU cores" image with a summary value.
- P6 window copy: install notice duplicate-case wording and sentence-case buttons; onboarding
  text split into three paragraphs with the same words.

Tests: `make test` exit 0 on macOS 27.2 before two later fixes and the P1c revert; after each of
those the app tests were rerun and pass (701 in 59 suites after the revert). The macOS 15 runner
passed at `4143f73`, so the AXHeading and AXImage role assertions hold there too.

Two fixes came from review and CI: the panel mask's drawing handler is `@Sendable`, because AppKit
may draw it off the main thread (a test crashed without it), and the Quota details binding passes a
closure, because Swift 6.0 (Xcode 16.2) crashes compiling the method reference.

Hand checks on the installed build (local-only receipt): commit `4143f73`, Developer ID signed,
replaced public v0.3.17 in `/Applications` (backup `needlbar-runtime/backups/pre-pr100-v0317.1JdF4e`).
Seen on macOS 27 in light mode: shadow and rounded corners; text legible; Esc, an outside click, the
item and Settings… close the panel; Quota details toggles from its label and the empty row, and the
window follows; footer buttons react to hover; with all six modules on, Claude stays and the rest
read "+3"; "Not shown: …" appears on hover and does not follow the pointer; the widget marks Claude
at 18% as Low with a symbol.

Not checked: dark mode, Reduce Transparency and Increase Contrast, footer Tab focus, VoiceOver, the
tooltip while a figure is last known, every provider hidden from the menu bar, the dimmed last-known
widget and its tinted style. Covered by tests only: the widget empty state, the install notice and
the onboarding window.

## 2026-12-15 v0.3.17 public artifact verified

The independent tagged Release run `49536683425` (push of tag `v0.3.17`)
completed with both validate and publish SUCCESS at frozen release G
`ada4d61283a107b75d0318fe5bd421212a8cc90e`, the PR #95 merge commit. Tagless run `49533901350` previously completed
validation SUCCESS with publish SKIPPED at the same G. Annotated tag object
`a6d22eceb4081083c6f61e9a5bcca571cc3d0d08` peels exactly to G and must never be retargeted.

Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.17
Release ID: `483188062`; published `2026-12-15T12:25:35Z`.
The release has exactly two assets. Public ZIP asset ID: `885004700`; checksum sidecar asset ID: `885004696`.
Public ZIP (9833435 bytes) SHA-256:
`8599da5fe431b02d583ddfc4f9f7bf97b803d6284842d0b14962c5e25e4e5d0a`.
Public checksum sidecar (91 bytes) SHA-256:
`34211a4ce00c8f2a2c57f09ac48ca94a415f0661298c7fc1ed46d5a4815524c3`.

A fresh download of the public ZIP and its checksum sidecar passed the
checksum check, and both file hashes match the GitHub asset digests.
Extracted host and widget report 0.3.17 / 20, with minimum macOS 14.0, and
are arm64 executables. Strict deep Developer ID signature (`codesign --verify
--deep --strict`), team `3BMF4LM6TM`, hardened runtime, stapled ticket, and
Gatekeeper acceptance passed; Gatekeeper assessed the source as Notarized
Developer ID. The app-bundle smoke ran against the public bundle in an isolated
temporary root, which was then unregistered from Launch Services and deleted;
smoke passed. Public verification does not establish native macOS 14,
overnight/reset, authentication renewal or sustained unattended recovery
acceptance.

v0.3.17 ships the design-review fixes (PR #92), the app icon and the gauge glyph (PR #93)
and the brand page (PR #94). Quota reading, the timing of Claude checks and stored data did not
change. Automatic Claude checks stay opt-in.

Homebrew: `taejunoh/homebrew-tap` commit `27b2a31` ("needlbar 0.3.17")
updates the Cask to the measured public ZIP SHA-256 above. `brew style`,
strict online `brew audit --cask` and `brew fetch --cask --force` passed, and
the fetched cache file's SHA-256 matched. The Cask was not installed.

Local install: the build previously installed at `/Applications/Needlbar.app` (a local PR #93 build)
was backed up under `needlbar-runtime/backups/pre-v0317-public.P3hMWc` and replaced
with the public v0.3.17 bundle. The running host and widget extension map the
installed executables (inode checked), and their code directory hashes match
the public bundle's. One widget registration remains, at the canonical path
`/Applications/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex`. The startup
quota refresh completed with outcome success 18 seconds after launch.

Both runs passed on attempt 1. `release-evidence.rb` stopped on the non-ASCII release notes in a
shell without a UTF-8 locale; it now reads its input as UTF-8 whatever the locale.

Still open: the hand checks listed in the preparation entry below; Anthropic's answer to the
2026-11-25 inquiry; native macOS 14 acceptance; the Codex move off `auth.json`.

## 2026-12-15 v0.3.17 release preparation (not released)

- **Version.** 0.3.17 build 20 in both Info.plist files, because build 19 is public.
  `.github/workflows/release.yml` selects `docs/releases/v0.3.17.md`, and the release metadata
  contract test is now `test_v0317_release_metadata_contract`; the v0.3.16 one runs on a fixture.
- **Scope.** What merged since v0.3.16: the design-review fixes (PR #92), the app icon and glyph
  (PR #93), the brand page (PR #94), and release tooling that does not ship in the app (PRs #90, #91).
- **Notes and docs.** The release notes are for upgraders from v0.3.16. The README has a
  **New in v0.3.17** section, and the README and `docs/providers/claude.md` now say that the age and
  the failure reason are on the Claude row. Download links stay on v0.3.16 until the public-record change.
- **Not checked by hand:** Dark, Tinted and Clear icon styles as macOS draws them, the icon in
  notifications and the widget gallery, the menu-bar glyph with all modules hidden, the widget's Low
  and Critical marks, VoiceOver and Reduce Motion.
- Nothing was tagged or released by this change.

## 2026-12-14 App icon and menu-bar glyph (merged, PR #93)

- New app icon (D1, cobalt tile with a gauge arc and needle) from `Resources/AppIcon/AppIcon.icon`.
  `Assets.car` and `AppIcon.icns` are committed; `package-app.sh` and `package-acceptance-app.sh`
  copy them and Info.plist names `AppIcon`. See `docs/app-icon.md`.
- New code-drawn menu-bar glyph (`NeedlbarGlyph`) replaces `chart.bar.fill` at all four sites.
- `scripts/verify-app-icon.sh` is used by `smoke-app.sh` and `verify-bundle.sh`; `smoke-app.sh` also
  draws the icon at 64 px and requires the cobalt tile colour.
- Tests: `make test` (new `app-icon-test`, glyph and presenter tests). Installed
  locally on 2026-12-15: Spotlight, the dashboard header and the widget look right, and the widget
  runs the new binary. Still unchecked: notification, About, dark/tinted/clear styles, widget
  gallery, and the menu bar with all modules hidden.
- Brand meaning, colours, usage rules and the decision record are in `docs/brand.md`.

## 2026-12-14 Design review fixes (merged, PR #92)

- **F1** Warning and error text use fixed accessible colours with a symbol (`StatusText`); error is only for a failed user action.
- **F2** The widget marks low and critical quota with a word and symbol, drops provider accents, and speaks the level right after the percent.
- **F3** Check now shows "Checking…" while a Claude run is in flight, derived from attempt events.
- **F4** The Claude row shows its quota age ("12m ago", spoken in full) and the failure reason with its recovery line.
- **F5** The menu panel becomes key when it opens, so Esc and typing work.
- **F6** Battery distinguishes plugged in from charging.
- **F7** Standard app menu, plus Settings… (⌘,) and Quit Needlbar (⌘Q) in the dashboard footer.
- **F8** The static "Live" label is gone from the dashboard header.
- **F9** The Codex row shows sign-in progress and failure on the dashboard.
- **M1** The Quota details disclosure no longer lags the panel resize.
- **M2, M3** The Analytics scroll and the Settings reorder chevrons honour Reduce Motion.

While the dashboard panel is open it is key, so ⌘Q / ⌘, / ⌘W act on Needlbar.

Tests: full `make swift-test` passed (73 + 659 + 502 + 39 + 5); `make test` exited 0.

Local install (local-only receipt): head `f8c2ffa` was packaged with the Developer ID identity and
team `3BMF4LM6TM`, installed to `/Applications/Needlbar.app` (previous v0.3.16 zipped under
`needlbar-runtime/backups/pre-pr92-v0316.*`), and `dist/` was removed with `make clean-dist`.
Checked on the installed app: battery reads "Plugged in" on AC at 100%; no "Live" label; the Claude
caption shows "Quota remaining · just now"; footer shows Settings…, Analytics… and Quit Needlbar;
light and dark render; Esc closes the panel while the frontmost app stays frontmost; ⌘W closes the
panel and ⌘, opens Settings; ⌘Q quits Needlbar only; Check now shows Checking… disabled with no
width shift and returns after about 10 s; Quota details expands with the window and footer together;
the re-added widget runs the installed extension (inode checked) and shows neutral bars; CPU with
the panel open and idle is about 1–2 %. Not checked: VoiceOver and Reduce Motion passes, and the
widget's Low/Critical marks (no quota under 20 % at the time).

## 2026-12-10 v0.3.16 public artifact verified

The independent tagged Release run `48664844352` (push of tag `v0.3.16`)
completed with both validate and publish SUCCESS at frozen release G
`1e42b32e7e38dbfcabacbbf0ec3e9ef7a824773c`, the PR #88 merge commit. Tagless run `48609870042` previously completed
validation SUCCESS with publish SKIPPED at the same G. Annotated tag object
`c6bfb18b22a312d0615e61309e802648b6a9bdc8` peels exactly to G and must never be retargeted.

Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.16
Release ID: `477474836`; published `2026-12-10T23:49:51Z`.
The release has exactly two assets. Public ZIP asset ID: `862874979`; checksum sidecar asset ID: `862874980`.
Public ZIP (7305681 bytes) SHA-256:
`e85c0f51ab9a22c32ddf056d0bc30470de14e9f5372d88a6cbc3db3633fddbc7`.
Public checksum sidecar (91 bytes) SHA-256:
`df02557a3f2b0669274d766155042ae7ddcde772a77daf2ae8a03233023b7c3c`.

A fresh download of the public ZIP and its checksum sidecar passed the
checksum check, and both file hashes match the GitHub asset digests.
Extracted host and widget report 0.3.16 / 19, with minimum macOS 14.0, and
are arm64 executables. Strict deep Developer ID signature (`codesign --verify
--deep --strict`), team `3BMF4LM6TM`, hardened runtime, stapled ticket, and
Gatekeeper acceptance passed; Gatekeeper assessed the source as Notarized
Developer ID. The app-bundle smoke ran against the public bundle in an isolated
temporary root, which was then unregistered from Launch Services and deleted;
smoke passed. Public verification does not establish native macOS 14,
overnight/reset, authentication renewal or sustained unattended recovery
acceptance.

v0.3.16 ships no timed Claude runs and no automatic retry (PR #67), the last
Claude quota reading kept across relaunches and labelled Last known (PRs #68
and #71), a Claude check when the dashboard opens (PR #73), a click on the
status item that closes the dashboard instead of re-opening it (PRs #75 and
#76), a calmer Claude row (PRs #79 and #80), Cursor shown as Grok (PR #81), a
Gemini usage row read from Antigravity's local conversation databases
(read-only; values that can hold conversation text are never decoded, stored
or sent; PRs #82, #83 and #84), a menu bar tooltip that no longer follows the
pointer (PR #85), and a one-time notice when Needlbar runs outside the
Applications folder (PR #86). The Claude logo is replaced by a generic symbol.
Automatic Claude checks stay opt-in. Needlbar reads no Claude credentials;
Codex still reads `auth.json`. The dated entries below marked prepared, not
released, were written before the release and are not edited.

Homebrew: `taejunoh/homebrew-tap` commit `15a00c8` ("needlbar 0.3.16")
updates the Cask to the measured public ZIP SHA-256 above. `brew style`,
strict online `brew audit --cask` and `brew fetch --cask --force` passed, and
the fetched cache file's SHA-256 matched. The Cask was not installed.

Local install: the build previously installed at `/Applications/Needlbar.app`
was backed up under `needlbar-runtime/backups/pre-v0316-public.dyUIMcc2` and replaced
with the public v0.3.16 bundle. The running host and widget extension map the
installed executables (inode checked), and their code directory hashes match
the public bundle's. One widget registration remains, at the canonical path
`/Applications/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex`.

Release run history: attempt 1 of the tagged run `48664844352` was cancelled by the
45-minute job timeout while notarytool waited 26 minutes (23:00-23:26Z), and attempt 2
published at 2026-12-10T23:49:51Z. Gate G1 passed: an 8 h log window (2026-12-10 02:58Z to
11:00Z) held 3 Claude runs (startup, dashboardOpened and windowReset at the 10:00Z weekly
reset), all successful, with 0 violations. Gate G4 screenshots of the installed build's
dashboard and Settings Layout were taken on 2026-12-10 in light and dark.

Still open: Anthropic's answer to the 2026-11-25 inquiry (Support replied
2026-11-30 without a ruling); native macOS 14 acceptance; the Codex move off
`auth.json` (roadmap backlog).

## 2026-12-10 v0.3.16 release preparation (not released)

- **Plan.** `docs/superpowers/plans/2026-12-09-v0.3.16-release.md`, Task 1. The version is 0.3.16
  build 19 in both Info.plist files, because build 18 is public. `.github/workflows/release.yml`
  selects `docs/releases/v0.3.16.md`, and the release metadata contract test is now
  `test_v0316_release_metadata_contract`; the v0.3.15 one runs on a fixture of the old values.
- **Notes.** `docs/releases/v0.3.16.md` is written for upgraders from v0.3.15: no timed Claude runs
  and no automatic retry (automatic checks stay opt-in and event-driven), the last-known reading
  kept across relaunches, Cursor shown as Grok, a Gemini row from Antigravity, the menu bar tooltip
  fix, the Applications-folder notice and the generic symbol in place of the Claude logo. The Gemini
  sentence matches `docs/privacy.md`. Codex still reads `auth.json`. The notes do not claim
  Anthropic's agreement.
- **Records.** The "prepared, not yet released" markers for PRs #63 to #86 are removed from the
  README, `docs/privacy.md`, `docs/providers/*.md` and `docs/HANDOFF.md`, and the README summary
  section is retitled **New in v0.3.16**. The README download links stay on v0.3.15 until the
  public-record change. `docs/HANDOFF.md` names `/Applications/Needlbar.app` as the canonical local
  install (moved 2026-12-09 because Spotlight's Search Privacy list excludes `~/Developer`).
- **Gates.** G1 (log check on the installed build), G4 (light and dark screenshots) and the user's
  merge of this change are still pending. No installer, app or `claude` run was part of this change.
- Nothing was tagged or released by this change.

## 2026-12-07 Menu bar tooltip no longer follows the pointer (prepared, not released)

- **Cause.** On macOS 27 AppKit can miss the pointer leaving the remotely hosted status item and
  keep its tooltip as showing; every later assignment to `button.toolTip`, even of an unchanged
  string, shows it again at the pointer. Needlbar assigned it twice on every refresh.
- **Change.** `MenuBarDashboardRenderResult` has a separate `hoverHelp`: the phrases for AI
  providers whose figure is dimmed as last known or awaiting a fresh reading, nil otherwise.
  The presenter and the status item handle assign `toolTip` only when it changes, nil first.
  `tooltip` keeps the full text and stays the accessibility label.
- **Tests.** A recording button checks that no assignment happens while `hoverHelp` is unchanged,
  that a change records nil then the new value, and that nil stays nil. Renderer tests cover equal
  `hoverHelp` across CPU, RAM, network and battery changes, nil for fresh quotas, and the
  last-known and awaiting wording.

## 2026-12-03 Gemini follow-ups (prepared, not released)

- **Order kept in an older app.** The legacy `needlbar.systemMonitor.ai.order` key now holds the
  order without Gemini, which an older app accepts. The full four-provider order is saved under
  `needlbar.systemMonitor.ai.order.v2`. The new version uses it only when it matches the legacy
  order apart from Gemini, so an order changed in an older app wins and Gemini goes last. Nothing
  is written on read.
- **Widget Today line.** A Gemini figure that cannot be added (token or cost overflow) is left out
  of the Today line; it no longer hides the line. The three version 1 rows decide as before.
- **Settings decoding.** A saved configuration without Gemini gains it at the end of the order and
  gets Gemini's own defaults.

## 2026-12-03 Gemini row on screen (prepared, not released)

- **Change.** Gemini is a fourth provider in the dashboard, menu bar (compact label "GM"), Settings
  and the widget's Today total, with a generic symbol. It starts on the dashboard, off in the menu
  bar, showing usage, for existing users too. Page: `docs/providers/gemini.md`.
- **Saved data.** An order saved with the old three providers is kept and gains Gemini at the end.
  The widget file stays at schema 1 with an optional `additionalUsageRows`; tests read it with a
  frozen copy of the old decoder, and an old file with the new one. The version 1 export keeps its
  bytes.
- **No quota.** No request, sign-in, notification or spending button. **Remaining** shows "—".
- **Added to the design.** The bridge reports no error for a missing Gemini, so a figure that stops
  coming would have stayed fresh. The refresh now marks it stale. Without any figure the row shows
  "—" and no error, even when the whole usage refresh fails.
- **Checked.** Offscreen renders in light and dark of the dashboard with and without Gemini data,
  the Settings pages and the medium widget. They showed the provider order list cutting off the
  fourth row; the list is now taller.
- **Not checked.** An installed build, real Antigravity data on screen, VoiceOver, and a running old
  widget process beside the new app. An older app keeps a custom order; see the follow-ups above.

## 2026-12-03 Gemini usage data from Antigravity (prepared, not released, not on screen)

- **Change.** The usage bridge reports a fourth provider, `gemini`, from Antigravity's local
  conversation databases. The app ignores it until the second change adds the row, so nothing on
  screen differs. Design: `docs/superpowers/specs/2026-12-03-gemini-provider-design.md`.
- **Engine.** The fork branch `needlbar-antigravity-databases` adds the two folders Antigravity uses
  now, dates each response by the step that names it (the responses carry no time of their own),
  and opens the databases without adding files to Antigravity's folder.
- **Checked on the user's Mac.** Totals for all time and for each of the last seven days equal an
  independent count of the same databases, and the folders were unchanged by the read.
- **Privacy.** The values that hold the token counts can also hold conversation text. The user
  accepted loading them; only the counts, model, ids, times and workspace path are decoded.
- **Not included.** Remaining quota, Analytics, Gemini CLI, and Antigravity's `.pb` conversations.

## 2026-12-03 Cursor is shown as Grok (prepared, not released)

- **Why.** Cursor was renamed Grok Build on 2026-11-30 (announced on its official forum). The user
  chose the short name "Grok" on one row, not a second row beside Cursor.
- **Change.** The dashboard, menu bar (compact label "GR"), Settings and widget say "Grok"; the
  button is **Open Grok Spending**; Settings names "Grok Build, formerly Cursor" once.
- **Unchanged.** The internal id `cursor`, saved settings, the widget projection, the cache path,
  the dashboard URL, and the cube icon, which the brand page still offered on 2026-12-03.
- **Not done.** Reading Grok Build terminal sessions, and a Gemini provider, are separate work.

## 2026-12-01 Calmer Claude row on the dashboard (prepared, not released)

- **Feedback.** On the installed build the user said the dashboard's Claude row "has too much
  stuff stuck on it". With a current reading it had six lines (the figure, "Quota remaining",
  **Check now**, Fable, Claude API, **Quota details**) against two for Codex.
- **Decisions (user, 2026-12-01).** Fable moves onto the caption line, "Quota remaining" at the
  left and "Fable 8%" at the right. **Check now** and the Claude API link move inside **Quota
  details**, which also gains a **View Claude usage** link. **Check now** is on the row only while
  automatic checks are off, after a run that left a failure reason, or without a reading. Fable
  takes a line of its own only when its state differs from the figure's. The label "Quota
  details" stays, and the Claude row for another metric does not change.
- **Change.** `SystemDashboardPresentation.AIProvider` gains `checkNowOnRow` and
  `claudeUsageLinkInDetails`; `FableQuotaDetail` gains `placement` and
  `captionAccessibilityValue`. The compact row in `SystemDashboardPopoverView` reads them, and
  falls back to a Fable line of its own when the caption and Fable do not fit side by side.
  Design: `docs/superpowers/specs/2026-12-01-calmer-claude-row-design.md`; plan:
  `docs/superpowers/plans/2026-12-01-calmer-claude-row.md`.
- **Where the spec was wrong.** It says the row for another metric keeps its "Fable weekly"
  lines. That row shows none: the Fable detail exists only for the metric Remaining. It lists one
  existing test to change; a second, `dashboardBillingFailureAndRecoveryResizeThePresentedPanel`,
  measured a Claude API failure on the compact row and now uses the row for another metric.
- **A timing test given a fixed clock.**
  `aPressOnTheStatusItemAgainstTheTopEdgeOfTheScreenClosesTheDashboardOnce` used the real 0.5 s
  closing-press window between two awaits. In whole-suite runs it failed whenever the main actor
  was busy for longer than that, before this change as well, and the new hosted tests made that
  more likely. It now sets the controller's clock, as the test after it already did.
- **Not checked.** On an installed build: the three-line row in light and dark, the details'
  contents, the row with checks off, the row after a failed run, Fable on its own line, VoiceOver
  and the panel's height. Nothing was installed, tagged or released, and no `claude` was run.

## 2026-12-01 Closing click on the status item fixed and seen; local installs of main 9a8a2c3 and e338465 (local only, not released)

- **Found on the installed build.** With the dashboard open, a click on the Needlbar status item
  closed the panel and opened it again, and the re-open started a `dashboardOpened` Claude run
  (10:32:42 on main `521c955`). The close-then-reopen dates from August; the dashboard-open check
  turned it into a Claude run.
- **Cause.** On macOS 27 the menu bar is drawn by `MenuBarAgent`, so a press on the item is a
  mouse-down in another process. The controller's global mouse-down monitor dismissed the panel
  about 20 ms before the item's action arrived, and the action then found the panel closed and
  presented it again.
- **First fix, PR #75, did not hold.** It ignored a press inside the item's screen frame. On the
  installed build (main `9a8a2c3`, 12:16:25) the closing click came with the pointer against the top
  edge of the external display; WindowServer logged the press at the screen's top row, one point
  outside the frame, so the panel still re-opened with a run. `MenuBarAgent` also draws the item on
  both displays, and the item's position moved as its width changed, so geometry cannot identify the
  click on this path.
- **Second fix, PR #76.** The global monitor dismisses as before and arms a one-shot 0.5 s window;
  the first item action inside it is the same click and does not re-open. Keyboard and VoiceOver
  activations never arm it; a double-click closes then opens; a right-click on the item closes the
  panel. CI attempt 1 of #76 crashed with signal 11 in the parallel Swift run (no test named);
  attempt 2 at the same head passed, so it is recorded as a flaky crash.
- **Installed and seen.** Developer ID packages of `main` at `9a8a2c3` and then `e338465` were
  installed as before (team ID set, App Group `3BMF4LM6TM.com.taejunoh.needlbar` on host and widget,
  one widget registration, `dist/` removed; backups under `needlbar-runtime/backups/pre-main-*`).
  On `e338465` the user opened the dashboard from the external display's status item (one
  `dashboardOpened` run) and closed it with a click on the item twice: each time the log shows the
  panel closing, the item's action arriving about 30 ms later, and no re-open and no run.
- **Also seen this session.** Opening `needlbar://overview` (the widget tap's route) more than 5
  minutes after the last run started one run; with automatic checks off and the app relaunched, the
  dashboard showed the restored Claude figure as "Last known · Stale" with "Automatic checks are
  off.", Fable "Last known · Stale", and no run; over 45 idle minutes no Claude run started.
- **Flaky tests noted.** `RefreshCoordinatorTests.cursorProviderUnavailableQuotaIsUnavailableWhileClaudeRemainsAnError`
  failed once in a full local run and once on `main` CI and passed on rerun.
- **Not yet seen.** The dimmed figure in a light menu bar; Settings while a reading is last known; a
  shown reset passing; VoiceOver.

## 2026-12-01 Local install of main 521c955: last reading kept, last-known labelled, check on open (local only, not released)

- **Installed.** A Developer ID-signed package of `main` at `521c955` (PRs #68, #71 and #73 on top
  of the earlier local install; version string still 0.3.15 / 18) replaced the running app at
  `/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app`. The previous app is
  zipped under `needlbar-runtime/backups/pre-main-521c955.TD3NV9Va`. Not notarized.
- **Team ID matters for the package.** The first package was built with only
  `NEEDLBAR_CODESIGN_IDENTITY` set; `scripts/build-widget-extension.sh` then printed "widget
  extension built with synthetic App Group identity" and both host and widget carried the App Group
  `TESTTEAMID.com.taejunoh.needlbar`, which would have left the widget on grey placeholders. It was
  not installed. The installed package was built with `NEEDLBAR_TEAM_ID=3BMF4LM6TM` as well, and
  host and widget carry `3BMF4LM6TM.com.taejunoh.needlbar`.
- **Checks.** `codesign --verify --deep --strict` passed. The old host was stopped by its process
  ID and the old widget process, which still mapped the previous binary, was stopped too. The new
  host and widget map the installed executables (inode checked), `pluginkit` lists one
  `com.taejunoh.needlbar.widget` at the installed path, and Launch Services lists only the installed
  app. `dist/` was unregistered and deleted. The automatic-checks setting stayed on, the startup run
  succeeded, and the last-readings file exists with mode 0600.
- **Seen by the user.**
  - Opening the dashboard more than 5 minutes after the last run logged one
    `trigger=dashboardOpened` run that succeeded in about 9 seconds.
  - With automatic checks turned off and Needlbar quit and reopened, the restored Claude figure was
    drawn dimmed in a dark menu bar and stayed readable beside a full-strength CPU figure; the tooltip
    read "AI Claude 40%, last known, checked 7:54 AM · Codex 42%" (Codex had refreshed at start).
  - Turning automatic checks back on started a run; Settings then showed the current figure without
    "Last known", and the longer caption wrapped onto two lines without being cut.
  - For this check Claude was moved up in the menu bar modules, because with CPU, RAM and Disk first
    it sat inside the "+3" overflow and its figure was not drawn at all.
- **Not yet seen.** The dimmed figure in a light menu bar, on an inactive display and with Increase
  Contrast; the dashboard and Settings rows while a reading is last known; a reset passing; closing
  the panel by clicking the menu-bar icon; a widget tap starting a run; VoiceOver.

## 2026-11-30 Claude check when the dashboard opens (prepared, not released)

- **Problem.** Needlbar showed Fable at 34% remaining, checked 14:50, while claude.ai showed 25%
  about an hour later. The figure was labelled last known, but looking at Needlbar brought no newer
  one: after the timed run was removed earlier the same day, the only automatic runs were at app
  start, on turning checks on or showing Claude again, and after a shown reset. Fable has no other
  source, because the status-line data carries the five-hour and seven-day windows only.
- **Decisions (user, 2026-11-30).** Start a check when the dashboard opens, now, under the existing
  automatic-checks setting, the existing 5-minute floor and the existing backoff. Drop a refused
  request instead of queueing it. Count a widget tap as an open. Do not swap `/usage` for Claude
  Code's `get_usage` control request now.
- **Change.** `MenuBarController` reports the Overview panel being shown, `RefreshCoordinator`
  requests the new trigger `dashboardOpened`, and `ClaudeUsageProbeSchedule` starts it or drops it
  and never leaves it pending. The closing click, Settings and a panel left open start nothing. The
  Settings caption and the first-run window text list "when you open the dashboard". Design:
  `docs/superpowers/specs/2026-11-30-claude-check-on-open-design.md`; plan:
  `docs/superpowers/plans/2026-11-30-claude-check-on-open.md`.
- **Records corrected.** `docs/providers/claude.md`, `docs/privacy.md` and `docs/architecture.md`
  still described the 15-minute run and the automatic retry that were removed earlier on
  2026-11-30. All three now describe the event-driven runs.
- **`get_usage`.** A static read of Claude Code 2.1.329 found that it reads the same data through
  the same fetch as `/usage`, so it would not make figures fresher; it could make a run lighter.
  The spec's appendix has the timing the user runs by hand, and the backlog line stays open.
- **Policy.** One more event-driven run while Anthropic's answer is pending: opt-in, at most once
  in 5 minutes, and removed with the other automatic runs if Anthropic objects.
- **Not checked.** On an installed build: the `dashboardOpened` log line, the row updating, no run
  on reopening within 5 minutes, the widget tap, and the wrapped copy. Nothing was installed,
  tagged or released, and no `claude` was run.

## 2026-11-30 Last-known quota labelled in the menu bar, dashboard and Settings (prepared, not released)

- **Problem.** The menu bar showed a current percent, one past its 20 minutes, one restored after a
  relaunch and one whose limit had since reset as the same figure, in the tooltip and to VoiceOver
  as well. The Codex row said neither **Last known** nor when the value was checked. No surface told
  a reading from before a reset apart from one that was only old.
- **Decisions (user, 2026-11-30).** After the shown limit resets, show the next limit that is still
  valid, or "—". Draw a last-known figure dimmed in the menu bar and put the words in the tooltip
  and the VoiceOver label. Give the Codex row **Last known** and **Last checked**, and both rows
  **Awaiting fresh reading** after a reset. Show the lowest valid limit even when it is last known
  and a higher one is current. Settings follows the same figure.
- **Change.** One selection in NeedlbarCore, `ProviderQuotaFigureSelector`, now feeds the live menu
  bar renderer, the dashboard's Claude and Codex rows and the Claude row in Settings. The menu bar
  image draws a last-known figure at 55% strength and stays a template image; the plain-text title
  marks it with "?". Design:
  `docs/superpowers/specs/2026-11-30-label-last-known-quota-design.md`; plan:
  `docs/superpowers/plans/2026-11-30-label-last-known-quota.md`.
- **Found while planning.** A reading is dropped only when its limit reset after it was taken. A
  plain "the reset has passed" test would have blanked the acceptance fixtures, which set the reset
  to the event time, and any idle window whose provider reports a reset already in the past.
- **Unchanged.** The widget, the snapshot export, alerts, the Claude schedule and the saved
  last-readings file. The types nothing in the app shows keep the old rule; deleting them is a
  backlog line.
- **Not checked.** On an installed build: whether the dimmed figure is readable in a light and a
  dark menu bar, the tooltip and VoiceOver wording, the Codex row and Settings. Nothing was
  installed, tagged or released.

## 2026-11-30 Local install of main d916727: icons on the dashboard and widget (local only, not released)

- **Installed.** A Developer ID-signed package of `main` at `d916727` (PRs #67, #68 and #69; team
  `3BMF4LM6TM`, version string still 0.3.15 / 18) replaced the running v0.3.15 at
  `/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app`. The previous app is at
  `/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/pre-icon-polish.YYUHrt/Needlbar.app`.
  `codesign --verify --deep --strict` passed and the widget's App Group is
  `3BMF4LM6TM.com.taejunoh.needlbar`. Host SHA-256
  `8df80bc1d09f9d0adccdd3e34c6eec252192f0b0e1b5c428f4d853a0e85eb242`; widget extension SHA-256
  `860b76216c03c46ac4b34f774b268f284710865b2af1f56811ae5cef543b98a5`. Not notarized.
- **Processes.** The old host was quit and the app relaunched (host PID 91356). `pluginkit` lists
  one `com.taejunoh.needlbar.widget`, at the installed path, and the widget extension (PID 91591)
  maps the installed binary by inode. `dist/` was unregistered and deleted.
- **Dashboard.** In light and dark mode the AI usage section shows Claude with `text.bubble.fill`
  and Codex with the Blossom at the same visual size; the section heading keeps the blue
  `sparkles`. Dark mode was seen with the system appearance switched to Dark and back to Light;
  launching the app with `-AppleInterfaceStyle Dark` did not change the dashboard, which follows the
  system appearance.
- **Widget.** The Overview widget shows provider names as text with no icons, so the icon change
  does not reach it. It showed Claude 55% (Fable 34%) and Codex 70% with today's tokens and cost.
- **Not checked.** The unified log for the remaining triggers (`startup`, `automaticResumed`,
  `windowReset`, `manual`) over a day, and a quit and relaunch keeping the last reading (#68).

## 2026-11-30 Provider icon polish (prepared, not released)

- **Claude.** The provider icon is the SF Symbol `text.bubble.fill` instead of `sparkles`, which the
  app also uses for its "AI" module and section, and whose light outline looked thin beside the
  solid Cursor and Codex marks. Chosen by the user from rendered candidates in light and dark; the
  four-point `sparkle` was rejected because it resembles another company's logo.
- **Codex.** OpenAI's Blossom file is 716 px square with the mark in the middle 356 px, so it drew
  at half the size of the Cursor mark. `ProviderBrandIcon.CatalogueEntry.imageScale` (2 for Codex)
  enlarges the bundled image inside the 18 pt frame; the file and its manifest hash are unchanged,
  and a fallback symbol is never scaled.
- **Seen.** Settings sidebar via `NeedlbarSettingsStudioReview`, light and dark. The dashboard and
  widget were not seen. Nothing was installed, tagged or released.

## 2026-11-30 Last quota reading kept across relaunches (prepared, not released)

- **Problem.** Quota readings lived only in memory. At launch the widget publisher wrote an empty
  projection before any check ran, so the widget showed "Quota unavailable" and the app's Claude row
  started empty. With automatic Claude checks off, the default, both stayed empty until **Check now**.
- **Decisions (user, 2026-11-30).** Keep the reading for the app rows and the widget, not the widget
  alone. No age limit: a restored reading behaves as in an app that never quit. Claude and Codex now,
  in a format keyed by provider. The menu bar stays as it is and shows a restored percent unlabelled;
  labelling last-known values in the menu bar and Overview is the next change.
- **Change.** A private file, `~/Library/Application Support/Needlbar/quota-last-readings-v1.json`
  (0600, 16 KiB cap), holds each provider's last successful reading: its time and each window's ID,
  used percent and reset time, and nothing else. A new first lifecycle step restores it into the
  store as a stale value with its original time before anything observes the store; a writer that
  starts and stops with the widget publisher saves each new successful reading. Claude shows **Last
  known**, Codex **Stale**, the widget "Last checked"; the export says `stale`; alerts ignore it.
  Design: `docs/superpowers/specs/2026-11-30-persist-last-quota-reading-design.md`; plan:
  `docs/superpowers/plans/2026-11-30-persist-last-quota-reading.md`.
- **Found while planning.** A time does not always survive seconds since 1970 exactly: about half
  of sub-second times come back less than a microsecond away. It is stable after that first trip,
  so the bytes on disk do not churn, and nothing compares the restored time for equality.
- **Not checked.** On an installed build: a quit and relaunch with the widget and the Claude row
  keeping the reading, and Codex's **Stale** label before its startup check. Nothing was installed,
  tagged or released.

## 2026-11-30 Anthropic Support reply; timed Claude runs and the Claude logo removed (prepared, not released)

- **Reply.** On 2026-11-30 a human Support agent answered the 2026-11-25 inquiry. Support gave no
  compliance ruling and no legal contact. It quoted the legal page: the Commercial Terms apply to
  running Claude Code "in your products or services" (binary unmodified, each user signs in with
  their own credentials), with no free or open-source exception, and Support cannot say whether a
  local app starting the user's own CLI is covered. It quoted Consumer Terms §3 ("automated or
  non-human means", allowed with an API key or explicit permission) and the "ordinary, individual
  usage" line, and gave no recommended frequency. On logos: plain text saying a product runs Claude
  Code is allowed; other use of Anthropic's names or logos needs written permission under the
  Trademark Guidelines, which Support cannot grant. It said the support AI's earlier answer was only
  an interpretation. For a definitive answer it pointed to the Contact Sales form.
- **Decision (user, 2026-11-30).** Keep automatic checks opt-in but remove the timed runs, stop
  shipping the Claude Spark logo, and ask again for a definitive answer. The §11 fallback (no runs without a
  click) applies if Anthropic objects.
- **Change.** `ClaudeUsageProbeSchedule` no longer has the 15-minute periodic run or the automatic
  retry after a failed run. With automatic checks on, runs follow app start, turning checks on or
  showing Claude again, and a shown reset; the 5-minute floor and the backoff that refuses automatic
  runs after a failure stay. The Settings caption and the first-run window say so. Freshness windows
  are unchanged, so a Claude reading shows as last known 20 minutes after a run unless the status
  line has a newer value. Claude's provider icon is a generic symbol (`sparkles`, then `text.bubble.fill` from the follow-up below);
  `provider-brand-claude.png` is removed.
- **Follow-up sent 2026-11-30.** The Contact Sales form rejects gmail.com addresses and says Sales
  serves only complex deals (500+ seats, BAAs), so it was not submitted. Instead the user replied
  to the Support agent in the same conversation: it notes the logo and timer removal, explains why
  the form does not fit, and asks Support to pass the three questions (Commercial Terms coverage,
  the event-driven runs, an accepted frequency or supported route) to the team that handles the
  terms. The text is not in this repository. Nothing was installed, tagged or released.

## 2026-11-29 v0.3.15 public artifact verified

The independent tagged Release run `46197032735` (push of tag `v0.3.15`)
completed with both validate and publish SUCCESS at frozen release G
`39b9728220a29ee090ac736145020ce6894542fd`, the PR #62 merge commit. Tagless run `46195337697` previously completed
validation SUCCESS with publish SKIPPED at the same G. Annotated tag object
`0f11058747f986c6e92f1c7146bac279fe175a6b` peels exactly to G and must never be retargeted.

Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.15
Release ID: `462712724`; published `2026-11-29T22:23:56Z`.
The release has exactly two assets. Public ZIP asset ID: `810114328`; checksum sidecar asset ID: `810114327`.
Public ZIP (7217835 bytes) SHA-256:
`c41c23e05d7d3b12fe28b7968b959cb76574ef3d514db35b90d47ab798903e4a`.
Public checksum sidecar (91 bytes) SHA-256:
`4f59626f0a126816ec136fb53ef8cb256af6596c7e9450930c37ea1cd586f997`.

A fresh download of the public ZIP and its checksum sidecar passed the
checksum check, and both file hashes match the GitHub asset digests.
Extracted host and widget report 0.3.15 / 18, with minimum macOS 14.0, and
are arm64 executables. Strict deep Developer ID signature (`codesign --verify
--deep --strict`), team `3BMF4LM6TM`, hardened runtime, stapled ticket, and
Gatekeeper acceptance passed; Gatekeeper assessed the source as Notarized
Developer ID. The app-bundle smoke ran against the public bundle in an isolated
temporary root, which was then unregistered from Launch Services and deleted;
smoke passed. Public verification does not establish native macOS 14,
overnight/reset, authentication renewal or sustained unattended recovery
acceptance.

v0.3.15 ships the Claude usage report source (PR #44), the `/usage` cadence and
60-second deadline (PR #49), opt-in automatic Claude checks with the first-run
window (PRs #55 and #56), the plan usage unavailable state (PR #57), and the
glanceable Overview widget with its bar shape and the Fable percent (PRs #45,
#46, #48, #50 and #51). Automatic Claude checks are off by default. Needlbar
reads no Claude credentials; Codex still reads `auth.json`. The dated entries
below marked prepared, not released, were written before the release and are
not edited.

Homebrew: `taejunoh/homebrew-tap` commit `42b4786` ("needlbar 0.3.15")
updates the Cask to the measured public ZIP SHA-256 above. `brew style`,
strict online `brew audit --cask` and `brew fetch --cask --force` passed, and
the fetched cache file's SHA-256 matched.

Local install: the tagless build installed in roadmap step 3 was backed up
under `needlbar-runtime/backups/pre-v0315-public.KthMnuWm` and the canonical app was
replaced with the public v0.3.15 bundle. The running host and widget extension
map the installed executables (inode checked), and their code directory hashes
match the public bundle's. One widget registration remains, at the canonical path.

Still open: Anthropic's answer to the 2026-11-25 inquiry; native macOS 14
acceptance; the Codex move off `auth.json` (roadmap backlog).

## 2026-11-28 v0.3.15 release preparation (not released)

- **Plan.** `docs/superpowers/plans/2026-11-25-v0.3.15-release.md`, roadmap step 6. The version
  stays 0.3.15 build 18: that number was never published, and the tagless validation builds that
  carried it were installed only on the maintainer's Mac.
- **Notes.** `docs/releases/v0.3.15.md` is rewritten for upgraders from v0.3.14: Claude Code must
  be installed and signed in with a Claude plan, automatic checks are off by default, Codex still
  reads `auth.json`, and the widget changes and the plan usage unavailable state are listed.
- **Weekday log check.** For 2026-11-26, on the installed Developer ID tagless build (run
  `45663037494` at `69d9ceb`) with automatic checks on: 96 completed `/usage` runs from
  2026-11-26T05:08:08Z to 2026-11-27T04:47:43Z, triggers periodic 95, windowReset 1, outcomes success 96, median
  7805 ms, longest 28516 ms, shortest gap before a periodic start
  900 s, failure origins none. No trigger outside the allowed set appeared.
- **Other gates.** Signed-out `claude`: done 2026-11-20. Anthropic inquiry: sent 2026-11-25, no
  answer yet; the release does not wait for it, per the reading stated in the README. Manual checks
  on the installed build: the user chose **Turn on** in the first-run window on 2026-11-25.
  On 2026-11-25 screenshots taken at the user's request showed the Settings toggle and its caption, and the dashboard Claude row, in light and dark (automatic checks were on, so the row's off-state prompt was not shown); the first-run window was answered with **Turn on** but not photographed. The widget's **Sign in to Claude Code** caption was not seen, because it needs a signed-out `claude`.
- **Turn-on trigger.** The log showed `automaticResumed` at 17:35:34 UTC on 2026-11-25 (success, 11.8 s) and then `periodic` after **Turn on**.
- Nothing was tagged or released by this change.

## 2026-11-20 Claude plan usage unavailable state (prepared, not released)

- **Observed.** On 2026-11-19 the terminal `claude` on the maintainer's Mac became signed out.
  Every `/usage` run then exited 0 with the session cost summary and no `usage_report`; Needlbar
  showed a changed format, retried under backoff, and the widget kept the last value with only its
  last checked time for about a day. After `claude auth login` the next **Check now** succeeded.
- **Change.** A run that names the `usage` command and returns no `usage_report` key is its own
  state: "Claude Code didn't report plan usage", with a line naming `claude auth login` in Terminal
  and **Check now**. Bridge code `requiresAuthentication`, origin `usageReportPlanUsageUnavailable`.
  No backoff retry; the next periodic run when automatic checks are on, or **Check now**, tries again. The widget's Claude column dims and
  says "Sign in to Claude Code" with the last checked time. Design:
  `docs/superpowers/specs/2026-11-20-claude-plan-usage-unavailable-design.md`; plan:
  `docs/superpowers/plans/2026-11-20-claude-plan-usage-unavailable.md`.
- **Fixture.** `Fixtures/quota/claude/usage-report-signed-out.jsonl` keeps only the assistant line
  and the result line of the 2026-11-20 output, with every identifier removed and numbers zeroed.
- **Not checked.** The widget caption on an installed build in light and dark and its fallback when
  narrow; the output of an API-key or usage-billed account. Nothing was tagged or released.

## 2026-11-16 Automatic Claude checks become opt-in (prepared, not released)

- **Change.** Needlbar starts `claude` without a click only if the user turned automatic checks on.
  It is off by default, for new installs and after an update. Design:
  `docs/superpowers/specs/2026-11-16-claude-automatic-checks-opt-in-design.md`; plan:
  `docs/superpowers/plans/2026-11-16-claude-automatic-checks-opt-in.md`.
- **Why.** The prepared build ran `/usage` about 96 times a day without the user choosing it, and
  Anthropic's Consumer Terms §3 restrict access "through automated or non-human means" unless
  Anthropic explicitly permits it. A schedule the user turned on is the position Needlbar takes
  while it asks Anthropic.
- **Built.** The gate in `ClaudeUsageProbeSchedule` and `RefreshCoordinator`, the `automaticResumed`
  trigger, the pause while Claude is hidden from both the menu bar and the dashboard, the stored
  setting, the Settings toggle, and the dashboard row prompt with its neutral off state. The
  cadence, the limits and the parser are unchanged.
- **First-run window.** Built in the plan's second part: a non-modal window shown once after the
  menu bar has started, with **Not now** as the default button. The answer is recorded when the
  user answers or closes the window. It is not shown on smoke or acceptance runs or while Claude is
  hidden. Its layout, in light and dark, has not been seen on a real machine.
- **Verification.** Automated tests only. Nothing was installed and no real `claude` was run. Not
  yet seen on a real machine: the log with the setting off, `automaticResumed` then `periodic` after
  turning on, and the toggle and the row prompt in light and dark.
- **Still open before release.** A weekday log check, the signed-out `claude` check, the inquiry
  sent (its draft is not in this repository and must say automatic runs are off until the user
  turns them on), a new release plan and the user's separate request.

## 2026-11-15 Terms question decided: stated reading plus inquiry (prepared, not released)

- **Decision.** The user chose to ship on a stated reading of Anthropic's terms and ask Anthropic to
  confirm it at the same time (spec 2026-11-03 §11, amended). Nothing was tagged or released.
- **Reading.** Added to the README as "Claude Code and Anthropic's terms": Needlbar does not
  include, modify or host Claude Code, runs the user's own installed `claude`, has no Claude sign-in
  and handles no credentials or billing. The legal page, read again on 2026-11-15, now lists
  conditions for running Claude Code in a product (unmodified binary, each user's own sign-in),
  which Needlbar meets.
- **Inquiry.** Drafted for Anthropic's contact-sales form, not yet sent; the user sends it. It also
  asks about about 96 `/usage` runs a day and the Claude icon in the app.
- **Still open before release.** A weekday log check, the signed-out `claude` check, a new release
  plan and the user's separate request.

## 2026-11-13 Overview widget seen on the installed build (local receipt, not released)

Observed by the user on 2026-11-13 from screenshots. Local receipt only: nothing tagged or released.

- **Build.** A Developer ID tagless validation build of `main` at `fef7cf7` (release run
  43474631096), installed on the maintainer's Mac. The app and widget extension processes were
  restarted and the widget process was confirmed to run the installed executable.
- **Light, desktop in front.** The Claude column showed `64%` with `Fable 50%` beside it on one
  line, on the figure's baseline, with no truncation. It read as Claude's. Codex showed `69%`.
  The bars, captions and footer were unchanged.
- **Dark, desktop in front.** Same layout. The Fable text tone matched the caption, and the
  orange and blue bars and the thin track were distinct.
- **Earlier the same day on `0a8f430`** (Fable on the name line, desktop not in front, faded
  rendering): the Fable tone matched the caption and the bar-shape fix (#48) read correctly (thick
  fill = remaining). That placement read as Codex's, which is why it moved.
- **Still not checked.** The two-line form (Claude at `100%`, or a two-digit figure beside
  `Fable 100%`) and the low colours (orange below 20%, red below 10%), since those states have
  not occurred.

## 2026-11-13 Fable percent moved beside the Claude figure (prepared, not released)

- **Seen installed.** The Developer ID build of 0a8f430 showed `Fable 57%` on the Claude name
  line on one line, with no truncation. In the faded rendering (desktop not in front) its tone
  matched the caption, and the earlier bar-shape fix (#48) also read correctly there.
- **Why it moved.** At the end of the name line the text sat closer to the **Codex** title and
  could read as Codex's. It now sits beside the big Claude figure, on the figure's baseline.
- **Ladder.** One line, then two lines (`Fable` over the value) when the one-line form does not
  fit, then hidden. The figure never shrinks for it and the row keeps the figure's height. At a
  column of about 141 points, two lines are used when Claude is at `100%`, and for a two-digit
  figure beside `Fable 100%`.
- **Not yet verified.** The installed widget with the new placement, and CI's Xcode 16.2 build.

## 2026-11-13 Fable percent on the Overview widget (prepared, not released)

Implements `docs/superpowers/specs/2026-11-13-widget-fable-percent-design.md` through
`docs/superpowers/plans/2026-11-13-widget-fable-percent.md`. Not merged, installed, tagged or
released, and not yet seen on a real widget.

- **Change.** The Claude column's name line ends with the remaining Fable percent as small text,
  for example `Fable 71%` (user decision, 2026-11-13; on 2026-11-06 the user had left Fable out).
  It has no reset time, no bar and no added height. The large Claude figure stays the headline,
  the lower of session and weekly, even when Fable is lower, because Fable is part of the weekly
  pool and not separate capacity.
- **States.** The text shows only when the Claude column shows a figure and the projection has a
  Fable value. It reads `Fable —` once Fable's own reset has passed, and is hidden when there is
  no value or the column shows `—`. It is system orange below 20 percent and system red below 10,
  judged on the whole percent shown, and is not dimmed with the figure. VoiceOver reads it at the
  end of the column's label. A missing value is never shown as zero or estimated.
- **Projection.** The Claude quota row gains an optional `fable` reading: the remaining percent
  and an optional reset time. The schema version stays 1, because a reader ignores a key it does
  not know: on a scratch copy, the code before this change decoded a file with the new key, and a
  projection without Fable encodes byte for byte as before. The mapper takes the value from the
  `claude.fable.weekly` window and drops it without failing when it cannot be carried, so a
  problem with Fable never stops widget updates. The headline allowlist is unchanged.
- **Reloads.** Fable's reset time is one more reload deadline while it is in the future. Fable
  adds no countdown step and no reload from the app.
- **Risks.** A widget process left from before installation shows no Fable text, which looks like
  a missing value: stop it by its process ID and check its executable after installing. Fable is
  found in the usage report by its display name, so a rename removes the text without notice. A
  report without Fable removes the text at once; there is no last-known Fable. Whether an account
  that has not used Fable receives a row, which would show `Fable 100%`, is not verified.
- **Verified.** Projection, mapper and presentation tests; a real compile of the widget
  extension; the widget build and search-guard checks; and `make test`.

Not established: the text has not been seen on a real widget. After a build and an installation,
each the user's separate request, the user checks light and dark appearance, that `Fable 100%`
fits on one line, that the text reads as part of the Claude column, and the low colour when it
occurs. The tests ran locally on Swift 6.4; CI's Xcode 16.2 has not built this yet.

## 2026-11-12 Claude usage probe cadence and deadline (prepared, not released)

Implements `docs/superpowers/specs/2026-11-12-claude-usage-probe-cadence-design.md` through
`docs/superpowers/plans/2026-11-12-claude-usage-probe-cadence.md`. Not merged, installed, tagged or
released, and not yet run on a real machine.

- **Change.** A change in Claude Code's local usage records no longer starts a `/usage` run, and
  the run deadline is 60 seconds, up from 30 (user decisions, 2026-11-12). App start, **Check now**,
  a passed reset, the backoff retry and the 15-minute periodic run are unchanged. So are the
  5-minute minimum interval, the backoff steps, the command, parsing and the 20-minute freshness
  window. The `usageRecordsChanged` trigger is removed from the code. Needlbar still reads Claude
  Code's usage records for token totals and cost.
- **Measurements.** Local-only receipts from the maintainer's Mac, read from Needlbar's unified log
  (`QuotaRefreshDiagnostic`, `durationMs`) on the date given:

  | Logs covering | Read on | Build | Claude Code CLI | Runs | Median | Longest completed | Over 20 s |
  |---|---|---|---|---|---|---|---|
  | 17 h to 2026-11-05 | 2026-11-05 | local ad-hoc | 2.1.292 | 125 | 4.9 s | 19.3 s | 0 |
  | 2026-11-08 12:42 to 11-09 07:18 | 2026-11-09 | Developer ID | 2.1.292 | 140 | 6.2 s | 22.5 s | 1 |
  | 2026-11-11 23:31 to 11-12 17:12 | 2026-11-12 | Developer ID, `8cd964c` | 2.1.321 | 104 | 8.1 s | 23.1 s | 5 |

  The CLI version per row follows from the install dates: 2.1.292 on 2026-10-07 and 2.1.321 on
  2026-11-09 at 17:09 local. The second row was a session receipt and is recorded here for the
  first time. Two runs on 2026-11-12 were stopped at the 30-second deadline (`usageProbeTimedOut`);
  their real lengths are unknown. The first started at 16:26 local (30.5 s with the stop grace),
  and the next two runs succeeded in 17.3 s and 10.8 s. The second started at 17:52 local (30.6 s
  with the stop grace), after the window the table covers, which ends at 17:12; it was seen in the
  log afterwards, and the next run succeeded in 11.1 s. Nine of the ten slowest runs that day fell
  between 12:11 and 16:32, almost all started by usage-record changes while Claude Code was in use.
- **Cause, observed.** Text extracted from the installed CLI 2.1.321 shows `/usage` in
  non-interactive mode scanning the transcripts under `~/.claude/projects` whose modification time
  is within a 7-day constant (604,800,000 ms), to build its usage breakdown. No flag, environment
  variable or setting that turns this off was found. On 2026-11-12 the files in that window were
  1,665 transcripts, about 4.93 GB (sizes only; no content was read). About 0.7 GB of transcripts
  last modified on 2026-11-05 at 06:42 left the window on 2026-11-12 at 06:42, and quiet-time runs
  went from 7.56 s (06:36) to 6.0 s (06:51) after three hours at 7.6 to 7.7 s. That is one event:
  it shows that the volume in the window matters, not a rate per gigabyte.
- **Cause, inferred.** Each run reads those files in full, and no cache between runs was found.
  The second and third rows suggest 2.1.321 costs more per gigabyte than 2.1.292, because the
  median rose while the window shrank; no run of both versions on the same data was made. The 15 to
  30-second runs come from contention during heavy use: at the time of the investigation the Mac
  had about 15.9 GB of swap in use, a load average of 8 to 11, and `fseventsd` near 100 percent CPU
  after 41 days of uptime. Needlbar's own share is small: it logs completion 20 to 30 ms after the
  child exits.
- **Cost.** A run takes about 8 seconds of wall time at the median. CPU was last measured on
  2026-11-05, at 5.2 seconds for a 4.3-second run; the bytes actually read were not measured. While
  Claude Code was in use, usage-record changes started a run every 5 minutes, up to 12 an hour. On
  2026-11-05 they were 90 of 125 runs.
- **What the user sees.** Automatic runs are in practice 15 minutes apart, so a reading can be about
  17 minutes old before the next one lands: 15 minutes, one 60-second check, and a run of up to 60
  seconds with the stop grace, 1,021 seconds in all. That is 2 minutes 59 seconds inside the
  20-minute freshness window. During continuous use the age was typically 6 to 7 minutes before. A
  check that runs late under load can briefly show **Last known**. After a failed run the retry
  comes 5 minutes later, so the next reading is about 21 to 24 minutes old. The five-hour and
  seven-day alerts can arrive up to about 17 minutes after the change. **Check now** still reads at
  once, or joins a run in flight, which can now take about 60 seconds.
- **Options not taken.** A usage-record trigger held to 15 minutes after the last start, which
  differs from the periodic run by at most one once-a-minute check. A 15-minute minimum for every
  automatic run, which delays the run after a reset and the retry after a failure. A 45-second
  deadline, because the cost grows with transcript volume. Pointing `CLAUDE_CONFIG_DIR` at a smaller
  folder, which was not tested because it is expected to change where Claude Code finds its login.
- **Not in scope.** The periodic run still makes about 96 runs a day, each scanning up to the whole
  7-day window. A way to skip the scan, or a cache, would have to come from Claude Code. Revisit if
  runs approach 60 seconds, rather than raising the deadline again, or if a later CLI version
  changes the cost. The cause is specific to CLI 2.1.321 and to this Mac's data and load.
- **Verified.** A new test that a changed usage total starts no run; the rewritten schedule,
  coordinator and freshness tests; a Rust test that fixes the default deadline at 60 seconds;
  `make test`; and the `cargo test --workspace` and `cargo clippy` commands that CI runs. Every
  process test used a fake `claude`.

Not established: the change has not run on a real machine. After installation, the unified log
should show only the triggers `startup`, `manual`, `windowReset`, `backoffRetry` and `periodic`;
automatic starts at least 15 minutes apart except after a reset or a failure; and no
`usageProbeTimedOut` with `durationMs` under 60,000. No agent ran `claude` for this change, and the
implementation read no credential file and no Keychain item.

## 2026-11-08 Overview widget bar shape (prepared, not released)

The glanceable widget was seen on a real desktop for the first time, from a Developer ID build of
`main` at `7fa927b`. In full colour it matched the design. With the desktop not in front, macOS
removed the colour and the bar fill rendered darker than its track, so the bar read backwards.

- **First attempt.** Branching on `widgetRenderingMode` (`486053b`) changed nothing on the real
  widget: the Claude and Codex fills were still two different greys. The likely reading, not
  confirmed, is that the widget still reports full colour and macOS processes the result afterwards.
  The branch is removed.
- **Change.** The track is now a 2-point line and the fill a 6-point bar in every appearance, so the
  amount reads from shape rather than colour.
- **Limit.** The low-remaining colours do not survive that state. The percent is the signal.
- **Not yet verified.** Compile and existing tests cover this build; only a real widget with the
  desktop not in front can confirm the drawing. Not merged, installed, tagged or released.

## 2026-11-06 Glanceable Overview widget (prepared, not released)

Implements `docs/superpowers/specs/2026-11-06-glanceable-overview-widget-design.md` through
`docs/superpowers/plans/2026-11-06-glanceable-overview-widget.md`. Not merged, installed, tagged or
released, and not yet seen on a real widget.

- **Layout.** Claude and Codex each get a column with the remaining percent of the headline window,
  a bar, and one line: `<window> · resets in <time>`, **Last checked** when stale, **Awaiting fresh
  reading** after a passed reset, or `—` with **Quota unavailable**. A footer shows today's tokens and
  estimated cost from providers whose today total is current, and is hidden when there are none. The
  title row, the Fresh/Stale and Partial/Complete words, the Cursor row and the Today updated line are
  gone.
- **Colour.** Below 20 percent the figure and bar use system orange, below 10 percent system red,
  judged on the whole percent shown. Bar accents are system orange for Claude and system blue for
  Codex.
- **Reloads.** The timeline also reloads when a fresh column's countdown text changes, and never
  sooner than one minute after the current entry.
- **Unchanged.** The projection, App Group contract, refresh behaviour, widget family and
  `needlbar://overview` tap target.
- **Verified.** Pure presentation tests, a real compile of the widget extension, the widget build and
  search-guard checks, and `make test`. Light and dark appearance on an installed widget is the user's
  manual check and has not been done.

## 2026-11-05 Claude usage report source: local observation (not released)

Local-only receipt from the maintainer's Mac. The build was made with `make package` at `059e01c`
on `claude/claude-usage-report-source`: ad-hoc signed, without hardened runtime, with a synthetic
App Group, and not notarized. It was installed in place of the unreleased v0.3.15 candidate on
2026-11-04 and left running for about 38 hours under normal use. Nothing was merged, tagged or
released.

- **Runs.** Needlbar's unified log kept about the last 17 hours (from 2026-11-05 07:54 UTC). In that
  window 125 runs completed and all succeeded: 90 after usage-record changes, 34 periodic and 1
  after the weekly reset. The first runs after install (app start, a usage-record change and
  **Check now**) also succeeded. No failure origin was logged.
- **Values.** Every run returned `weeklyAll` and `weeklyScoped` (Fable). This account sends no
  session row, and no five-hour value was shown or invented.
- **Schedule.** Automatic runs were never less than 300 seconds apart.
- **Duration.** Median about 4.9 s, 95th percentile about 6.1 s, maximum about 19.3 s, against the
  30-second deadline. The 19.3 s run is close to the plan's 20-second review threshold; the deadline
  stays at 30 seconds.
- **Cost.** One user-run `/usr/bin/time -l` measurement: 4.32 s real, about 5.2 s of CPU, about
  454 MB peak memory for the `claude` process, zero tokens. The app's own memory was about 85 MB
  after 38 hours.
- **Dialogs.** securityd logged no Keychain prompt for the whole period. The two `SecurityAgent`
  processes in the log belonged to unlocking the screen and opening the lid.
- **Leftovers.** No `/usage` process was left running, the fixed working folder was empty, and
  Claude Code keeps one project entry for that folder. No token, email or path appeared in
  Needlbar's diagnostics.
- **Not verified.** A login renewal by Claude Code during the run is inferred from the length of
  the period, not observed. Signed-out output, a Developer ID build, the widget's Claude row and the
  first 21 hours of logs were not checked.

## 2026-11-04 Check now (prepared, not released)

Adds a **Check now** button for Claude quota, on its own line in the dashboard's Claude row and beside
**View Claude usage** in Settings. It calls the existing manual refresh and leaves the panel open. Both
surfaces show it whenever Claude is visible, including in failure states. Tests use closures only; no
`claude` ran, and it has not been run on a real machine.

## 2026-11-03 Claude usage report source (prepared, not released)

Implements `docs/superpowers/specs/2026-11-03-claude-usage-report-source-design.md` through
`docs/superpowers/plans/2026-11-03-claude-usage-report-source.md`. Not merged, tagged or released.

- **Source.** Claude quota now comes from `/usage` run by the installed `claude`, read through the
  documented `usage_report` field. The status line is second and last-known values third. A newer
  valid reading wins. Claude left the all-provider refresh, so Codex and Cursor never wait for it.
- **Removed.** Claude's Keychain read, credential-file read and direct endpoint; the
  **Allow Keychain access** action, which never shipped; the keychain sequencing; the Claude login,
  preflight and verification paths; the two matching C exports; and the Keychain crates as direct
  dependencies. Codex code is unchanged and its tests run in every gate.
- **Runs.** App start, manual refresh, a changed Claude total in the usage refresh, a passed reset of
  a displayed window, and 15 minutes since the last run (user decision, 2026-11-03), at most once every
  5 minutes, with backoff of 5, 10, 20, then 30 minutes. The popover, wake, connectivity and the
  five-minute timer start none. After any exit the probe also sends SIGKILL to the process group it
  started; a process that moved to its own session or group is not covered. If Codex is failing, each dashboard open retries Codex; that starts no
  Claude run and no dialog.
- **Freshness.** A report reading is current for 20 minutes, because a refresh due at 15 can finish
  about a minute and a half later. The widget's Claude quota row follows it; Codex, usage and the
  status line keep their windows.
- **Change detection.** The usage file watcher fires only for a root directory's own entries, for
  every provider, so it cannot see an append to a session file. The Claude total from the existing
  usage refresh serves instead, at most 5 minutes late. No new watcher was added.
- **Deviation from the design, reported to the user.** The design reads only `usage_report`, but that
  field has no rate-limit signal, so the parser also reads the documented closed `error` value on the
  same line, only when no report arrived. API-key, usage-billed and setup-token sessions produce no
  report and show the no-readable-report state.

Not established: no run on a real machine. A 24-hour run across a login renewal, how a signed-out
`claude` reports itself, duration, memory, CPU, any rate limit on `/usage`, and the 30-second deadline
are all user-run and open. So are the cost of up to 288 runs a day and whether the label stays steady
across them. **Release gate:** no public build until the user resolves the
terms question in spec §3. No Keychain item, credential file or cookie was read for this work, and no
agent ran `claude`.

Local verification on this branch: `make test` and `cargo test --workspace` passed (827 Swift and 159 Rust workspace tests with the fixture feature, 140 without it, plus 1401 vendored tokscale-core tests in `make test`). All process tests used a fake `claude`. `make package`, `scripts/smoke-app.sh` and the CI-only `cargo clippy` step were not run.

## 2026-11-02 Claude Keychain access action

Defect: v0.3.14 disables legacy Keychain interaction for background reads, so
a background refresh can no longer show the SecurityAgent dialog. When reading
the `Claude Code-credentials` item needs confirmation, the quota shows
"Credential access unavailable" with origin `credentialAccessDenied`. The
documents written with that fix said Sign in with Claude recovers this state,
but that button was removed on 2026-09-15 by the passive recovery change
(commit `114f42f`). So the app had no way to grant access.

Public notes corrected: the published v0.3.14 release body was corrected on
2026-11-02 and `docs/releases/v0.3.14.md` now matches it byte for byte. The
README states what v0.3.14 does. The 2026-10-30 entry on background reads below
keeps the wrong sentence as history; the 2026-08-25 design carries a dated
correction.

Field evidence (local-only, maintainer's Mac): after the user ran
`claude -p "hi"`, background refreshes went from `keychainCredentialExpired` to
`credentialAccessDenied` in under a second, with no SecurityAgent activity. The
cause, an access-list change when Claude Code rewrites the item, is inferred,
not verified. No Keychain item was inspected, for that observation or this work.

Decision (user, 2026-11-02): add an explicit user-initiated action on that state
that performs the UI-allowed read. The background no-UI rule stays exactly as it
is. This deliberately amends the passive recovery design; the expired-access
reason still offers no action, and credential renewal is not implemented.

- **Action.** `Allow Keychain access`, beside `View Claude usage`, for Claude
  only and only while the reason is `credentialAccessUnavailable`: the dashboard
  and the Settings Connection row, which the app presents, and the provider
  popover view, which only the uninstantiated `LegacyMenuBarController` hosts.
  With recent status-line windows the reason moves once to the Fable line, like
  the expired reason.
- **Read.** One click, one `UserInitiatedAllowUI` read through the existing
  bridge export. Nothing automatic reaches it (tested for timer, wake,
  connectivity, popover, manual refresh and restart). Further clicks while it
  runs do nothing, including after a restart with the old dialog still open.
- **Outcomes.** Success clears the failure. `Cancelled`, like permission denied,
  already mapped to `permissionDenied` and `credentialAccessDenied`, so cancel
  or deny keeps the reason and the action, with no retry. An expired credential
  after the read shows the existing expired reason.

Concurrency finding, for the dialog left open: the Keychain lock was not the
first thing to stall. The coordinator runs one quota task at a time, so
a read in that slot queues every later refresh, and Codex and Cursor stop until
the dialog is answered (reproduced by a test against that path). Below it,
`KEYCHAIN_SEQUENCE` would then stall them again: `claude.fetch()` blocks
synchronously inside `tokio::join!` on a single-threaded runtime, so the other
two futures are never polled. Both are fixed:

- The explicit read has its own in-flight flag instead of the quota slot, and
  runs on a dispatch thread rather than the cooperative pool. Background
  refreshes run beside it. Any attempt that overlapped it has its Claude part
  dropped, so an older answer cannot overwrite the user's.
- A background read only tries the lock. If it is held the read returns
  `KeychainBusy`, the collection omits Claude, and Claude's diagnostics record
  is preserved. It never reaches the interaction setting, so it cannot disable
  interaction while the dialog is showing (tested with the fake interaction).
  A user-initiated read still waits, briefly, for a background sequence.

Not verified: nothing here ran against a real Keychain dialog, and the installed
app was not replaced. Which status macOS 27 returns for Cancel or Deny, whether
exactly one dialog appears, and what each macOS choice leaves for later
background reads are open, including after Claude Code rewrites the item. The
guidance beside the button only suggests Always Allow ("Choose Always Allow to
let background updates read this Keychain item."); it does not say that choice
keeps background reads working, and that stays unverified. Whether a one-time
allow leaves the reason returning at the next background read (a scheduled
refresh, or a popover open that triggers one) is expected from the behavior
above but not observed. The explicit read has no entry in
the quota attempt log; its failures still reach `ClaudeQuotaFailureDiagnostic`.

Next: review and merge. It is prepared for v0.3.15; the release candidate is a
separate later PR, and no version, plist or `release.yml` changed here.

## 2026-11-02 v0.3.14 public artifact verified

The independent tagged Release run `41080111388` (push of tag `v0.3.14`)
completed with both validate and publish SUCCESS at frozen release G
`59be993ef3240632887f9ed341519a1c6d036d59`, the PR #39 merge commit. It
succeeded on attempt 4. Attempts 1 to 3 were cancelled by the `macos-14`
runner brownout. Attempt 4 ran on `macos-14` on 2026-11-02, the announced
retirement date, and got a runner; that is recorded as observed and says
nothing about GitHub's retirement timing.
Tagless run `41077881862` previously completed validation SUCCESS with publish
SKIPPED. Annotated tag object
`776bcc4d6f616f75dbfd9dc30cb632e17af37785` peels exactly to G and must never
be retargeted.

Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.14
Release ID: `431636180`; published `2026-11-02T15:34:41Z`.
The release has exactly two assets. Public ZIP asset ID: `702228999`; checksum sidecar asset ID: `702228993`.
Public ZIP (7058759 bytes) SHA-256:
`801f00ca5984be261ee0142b18c22a7e81d2b1f4bbab0794b4f5d91d888ec100`.
Public checksum sidecar (91 bytes) SHA-256:
`36d6b5550ddc69d589847b9f1577268b32e49dcffa2b88af00f52d562ca8d4ed`.

A fresh download of the public ZIP and its checksum sidecar passed the
checksum check. Extracted host and widget report 0.3.14 / 17,
with minimum macOS 14.0, and are arm64 executables. Strict deep Developer ID
signature (`codesign --verify --deep --strict`), team `3BMF4LM6TM`, hardened
runtime, stapled ticket, and Gatekeeper acceptance passed; Gatekeeper
assessed the source as Notarized Developer ID. The app-bundle smoke ran
against the public bundle in an isolated temporary root; smoke passed.
Public verification does not establish native macOS 14, overnight/reset,
authentication renewal or sustained unattended recovery acceptance.
Credential renewal is still not implemented.

v0.3.14 ships the Claude Keychain account match (the lookup prefers the item
saved under the macOS login name) and the background no-UI rule (background
reads disable the legacy-keychain interaction setting around the read) from
PR #38. The 2026-10-30 entries below were written before the release and
are not edited. The `macos-15` runner move (PR #40) merged after the tagged
commit and is not part of this release.

Homebrew: `taejunoh/homebrew-tap` commit `4b0773d` ("needlbar 0.3.14")
updates the Cask to the measured public ZIP SHA-256 above. `brew style`,
strict online `brew audit --cask` and `brew fetch --cask --force` passed, and
the fetched cache file's SHA-256 matched.

Local-only receipt: the maintainer's installed v0.3.13 was backed up and the
canonical app was replaced with v0.3.14. Three refreshes (startup and two
scheduled, over about 12 minutes) each finished within a second, and no
SecurityAgent process or log entry appeared. Each reported
`keychainCredentialExpired`, so the background read returned the item without
UI and the stored credential had expired; the renewal gap below applies.
This item's access list did not need a prompt, so the receipt does not
exercise the prompting case. Whether `SecKeychainSetUserInteractionAllowed(false)`
suppresses a dialog on macOS 27, and which status it returns, stays unverified.

Still open: credential renewal is not implemented; native macOS 14 acceptance
remains unverified.

Next: review/test/merge these public documentation contracts.

## 2026-10-30 CI and release runners moved to macos-15

GitHub retires the `macos-14` runner image on 2026-11-02, and scheduled
brownouts fail `macos-14` jobs from 14:00 to 24:00 UTC on 2026-10-30,
2026-10-31 and 2026-11-01. The brownouts cancelled attempts 1 and 2 of the
v0.3.14 tagged release run on 2026-10-30.

Decision (2026-10-30, migration requested by the user): `ci.yml` and `release.yml` now use
`runs-on: macos-15`. The explicit `sudo xcode-select --switch
/Applications/Xcode_16.2.app` step stays: the `macos-15` arm64 image
(20261028.0489.1) ships Xcode 16.2 (build 16C5032a) but defaults to 16.4.
The app's minimum macOS stays 14; only the build host changes.

- **v0.3.14.** The rerun of the tagged release uses the existing tag's
  workflow, which still names `macos-14`, so it must run outside the
  brownout windows. The runner change applies to the next release and to CI.
- **Coverage.** CI smoke now runs on a macOS 15 host. macOS 14 runtime
  coverage depends on native macOS 14 acceptance, which is still an open
  item.
- **Docs.** A dated amendment in the 2026-08-27 release-validation design
  and a note in its plan. The earlier `macos-14` entries in this file are
  historical.

Verification: `grep -rn macos-14 .github` returns nothing, and `make test`,
`scripts/tests/notarize-app-tests.sh` and
`scripts/tests/acceptance-build-isolation-tests.sh` pass locally. The change
lands through PR #40; its CI run is the first on `macos-15`.

## 2026-10-30 Background Claude Keychain reads cannot show UI

Field incident: after the user deleted the item with account `unknown`, the
next background refresh on the maintainer's Mac displayed a macOS Keychain
access dialog. The Keychain call blocked while the dialog was open, which
also held up Codex and Cursor quota, because the quota run joins all three
providers on one thread. A background refresh must never display Keychain
UI (§3.3 of the 2026-08-25 provider-managed browser login design). Agents
did not inspect the Keychain, credentials or the installed app for this
entry.

Cause: the UI keys in a SecItem query cover only Data Protection keychain
items. SecItem.h says legacy keychain items "will still activate UI if
needed", and `kSecUseAuthenticationUIFail` did not stop the dialog. Claude
Code saves its item with the `security` tool into the legacy login
keychain. Prompts for legacy items follow the process-wide
`SecKeychainSetUserInteractionAllowed` setting.

Decision (user, 2026-10-30): disable that setting around background reads.
This change is on branch `codex/claude-keychain-account-match`, after the
account match below. It is not merged, released, or installed. The account
match must not ship without it.

- **Background.** `BackgroundNoUI` reads the current setting, disables
  interaction, runs the reference lookup and the data read, and restores
  the value it read. A drop guard does the restore, so it also runs after
  an error and while unwinding. If the setting cannot be read or disabled,
  no query runs and the attempt fails as interaction not allowed.
- **User-initiated.** `UserInitiatedAllowUI` never reads or changes the
  setting.
- **Serialization.** One process-wide lock (recovered if poisoned) holds the
  whole sequence in both modes.
- **Query keys.** `kSecUseAuthenticationUIFail` stays on background queries
  for Data Protection items.
- **Guard choice.** security-framework's `KeychainUserInteractionLock`
  re-enables interaction unconditionally on drop. The resolver therefore
  calls the security-framework-sys get and set bindings itself, so it
  restores the previous value.
- **Errors.** errSecInteractionRequired (-25315) now maps to interaction not
  allowed, beside errSecInteractionNotAllowed (-25308). errSecAuthFailed
  (-25293) stays permission denied. None becomes not found, so none falls
  back to the service-only query or the credentials file. All three
  surface as `permissionDenied` with origin `credentialAccessDenied`
  ("Credential access unavailable"). Recovery is unchanged: Sign in with
  Claude classifies `permissionDenied` as Keychain permission required
  (`RefreshCoordinator`) and then runs the user-initiated read, which may
  prompt (`ProviderLoginCoordinator`). Which status macOS 27 returns when a
  legacy item would need UI has not been observed.
- **Risks.** Both functions have been deprecated since macOS 10.10 but are
  still exported by the macOS 27 SDK; removal would fail the link, not
  silently drop the guard. The setting is process-wide. A search of
  Sources, WidgetExtension, Tests, the crates and the vendored engine found
  no other SecItem, SecKeychain, kSec or LAContext use, and the widget runs
  in its own process. A background sequence waits while a user-initiated
  one holds the lock, including while a prompt is open.
- **Unchanged.** Error codes, failure origins, messages, presentation,
  credential precedence, network requests, the C ABI and Swift.
- **Design record.** A dated 2026-10-30 (background Keychain UI) amendment
  at the end of §3.3 of the 2026-08-25 design, with a marker on the
  `BackgroundNoUI` bullet.

Verification: test-first, using an injected interaction setting next to the
injected `SecItemCopyMatching`. No test reads or changes the real setting
or reaches the real Keychain.

- **RED.** With the setting passed in but ignored and no lock, 13 of 33
  credential tests failed. Seven were new: the background order (read,
  disable, queries, restore), the restore of a previously disabled value,
  the restore after a query error and after a panic, no query after a
  failed read or disable, and serialization of concurrent resolutions. Six
  were existing flow tests that now also check that every background query
  runs with interaction disabled. The new user-initiated test already
  passed. The errSecInteractionRequired mapping failed on its own
  (permission denied where interaction not allowed was expected).
- **GREEN.** All 33 credential tests passed, five times in a row.

Gates:

- `cargo test --workspace`: 165 passed, the 8 new credential tests above
  the account-match count.
- Clippy with `--workspace --all-targets --all-features -- -D warnings`: clean.
- rustfmt: clean on the changed Rust file.
- `make test` with `MACOSX_DEPLOYMENT_TARGET=14.0`: Rust 1584 passed with 1
  ignored, Swift 782 passed (unchanged), and the public bridge surface and
  every script contract passed.
- `make notarize-test` and `git diff --check`: passed.

Next: review and merge together with the account match. The field effect
needs a release and an install that include both changes.

## 2026-10-30 Claude Keychain lookup prefers the login user's item

Field symptom: on the maintainer's Mac, the installed v0.3.13 logs
`claudeQuotaFailure origin=credentialStoreAmbiguous code=schemaChanged` on
every direct Claude quota refresh. The user then looked in Keychain Access
and saw two generic-password items whose service is exactly
`Claude Code-credentials`: one with account `unknown`, modified 2026-10-27,
and one modified 2026-10-29 whose account was not visible. Items whose
service is `Claude Code-credentials-` plus a suffix also exist; they do not
match the exact service and are irrelevant. The lookup required exactly one
match for the service, so two items fail closed on every refresh. Agents did
not inspect the Keychain, credentials or the installed app for this entry.

Decision (user, 2026-10-30): a product fix. Needlbar selects the item Claude
Code itself uses, by the current macOS login user's account, and still fails
closed otherwise. This change is on branch
`codex/claude-keychain-account-match`; it is not merged, released, or
installed.

- **Selection.** The reference-only query first carries `kSecAttrAccount`
  set to the login user's short name. Exactly one match is read by
  persistent reference as before; several matches stay ambiguous. Only
  errSecItemNotFound or no result runs the unchanged service-only query,
  which still requires exactly one match. Interaction not allowed,
  cancellation, authorization failures and errSecParam are final, keep their
  mapping and issue no further query.
- **Account name.** `getpwuid_r` for the process's user ID reads the local
  user database, not the environment or the Keychain. An empty, non-UTF-8 or
  unreadable name skips the narrowing. `libc` was already a workspace
  dependency and already in this crate's build graph; only the lockfile
  edge is new.
- **Boundaries.** The query is narrowed, never broadened: the same class,
  exact service, UI setting, match-all and persistent-reference return, plus
  the account. No other service is queried, nothing is enumerated, and
  nothing is chosen by date. Two items under the login user's account stay
  ambiguous, as do two or more other items when none has that account.
- **Keychain UI.** Both reference queries use the access mode's UI setting,
  so background access still cannot allow Keychain UI. Reference queries
  return no item data; the data is still read once, by persistent
  reference. A cancelled or refused first query ends the attempt, so a
  user-initiated refresh cannot reach a second prompt-capable query after a
  refusal. This reasoning is from the query shapes and was not observed
  against a real Keychain.
- **Basis and assumption.** The installed Claude Code command-line tool's
  program text reads and writes the item with `security
  find-generic-password` and `add-generic-password` using `-a <account> -s
  <service>`, the account taken from `USER`, else the operating-system user
  name. That was read as program text; no Keychain item was opened. That the
  second item's account is the login name is still an assumption. If it is
  not, the account query finds nothing and the service-only rule fails
  closed as before. Where the item with account `unknown` comes from is not
  known.
- **Unchanged.** Error codes, failure origins (`credentialStoreAmbiguous`
  keeps `schemaChanged`), messages, presentation, credential precedence
  (Keychain, then the file only on NotFound), network requests, the C ABI and
  Swift.
- **Design record.** Dated 2026-10-30 amendments in §3.4 of the 2026-08-25
  provider-managed browser login design (with a marker in §3.3) and in the
  2026-09-16 failure-origin design.

Verification: test-first, using synthetic values only. The one
`SecItemCopyMatching` call is injected, and no test reaches the real
Keychain.

- **Seam.** A preparatory commit routed that call through the injected
  function with no behavior change. Its three in-memory Keychain tests pinned
  today's one-item, several-item and missing results.
- **RED.** With legacy stubs in place (the selection ignored the login name,
  the query builder ignored the account, the name resolver returned nothing
  and accepted any name), 12 of 25 credential tests failed. They showed
  `KeychainAmbiguous` where the login user's item was expected, a fallback
  after interaction not allowed, cancellation or errSecParam, no account in
  the query, an empty name accepted, and no resolved name. The legacy-path
  test without a login name already passed.
- **GREEN.** All 25 credential tests passed.

Gates:

- `cargo test --workspace`: 157 passed, 17 more than the 2026-10-29
  record, all of them new credential tests.
- Clippy with `--workspace --all-targets --all-features -- -D warnings`: clean.
- rustfmt: clean on the changed Rust file. A workspace-wide
  `cargo fmt --all --check` already fails on origin/main in untouched files;
  this change leaves them as they are.
- `make test` with `MACOSX_DEPLOYMENT_TARGET=14.0`: Rust 1576 passed with 1
  ignored, Swift 782 passed (unchanged), and the public bridge surface and
  every script contract passed.
- `git diff --check`: passed.

Next: review and merge. The field effect needs a release and an install that
include this change. It must not ship without the background no-UI fix
recorded above.

## 2026-10-29 v0.3.13 public artifact verified

The independent tagged Release run `40961442547` (push of tag `v0.3.13`)
completed with both validate and publish SUCCESS at frozen release G
`9a2c7c4800ac6a650b36b460d9911da89f9c586f`, the PR #36 merge commit.
Tagless run `40958747972` previously completed validation SUCCESS with publish
SKIPPED; it was a `workflow_dispatch` run at G. Annotated tag object
`01818639c0338c01344ca6e828a3cb1c62a862ac` peels exactly to G and must never
be retargeted. Only that tag was pushed.

Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.13
Release ID: `428493788`; published `2026-10-29T23:24:12Z`, not draft or prerelease.
The release has exactly two assets. Public ZIP asset ID: `690239478`; checksum sidecar asset ID: `690239474`.
Public ZIP (7058391 bytes) SHA-256:
`848dea045d3f6772764c09c79440e0f026d7e347fbfe37df537b421024f0efa2`.
Public checksum sidecar (91 bytes) SHA-256:
`d456c7ce56b15025966a2608316df5f81d995d557538131dd9e83c7e15de577e`.
The tagless validation run's ZIP and sidecar passed checksum, host/widget
0.3.13 build 16, arm64, strict deep signature, Developer ID team 3BMF4LM6TM,
hardened runtime, staple and Gatekeeper checks; they were not installed or
distributed.

A fresh `gh release download v0.3.13` fetched exactly the public ZIP and its
single-record checksum sidecar. The sidecar check passed, and both
measured file hashes match the GitHub asset digests. The sidecar names
`Needlbar-macos-arm64.zip` exactly.
Extracted host and widget report 0.3.13 / 16; the host and widget are arm64
executables and the `NeedlbarClaudeStatusLine` helper is an executable.
Strict deep Developer ID signature, team `3BMF4LM6TM`, hardened runtime,
stapled ticket, and Gatekeeper acceptance passed; Gatekeeper assessed the
source as Notarized Developer ID.

Unchanged smoke and brand-verifier scripts ran against the exact public bundle
in an isolated temporary root; smoke passed. The strict signature passed again
afterward. Public verification does not establish native macOS 14,
overnight/reset, authentication renewal or sustained unattended recovery
acceptance. Credential renewal is still not implemented.

v0.3.13 ships the Claude failure diagnostics from PR #35: the local
`ClaudeQuotaFailureDiagnostic` event adds `code=`, and `otherFailure` is split
into `credentialStoreAmbiguous`, `credentialFormatUnrecognized`,
`usageEndpointServerError` and `usageResponseUnrecognized`. Nothing visible
changes. The 2026-10-29 diagnostic entry below was written before that PR
merged and is not edited. The other change since v0.3.12 is documentation
(PR #34).

Homebrew: `taejunoh/homebrew-tap` commit `8ebb2a9` ("needlbar 0.3.13")
changes only `Casks/needlbar.rb`: version 0.3.12 to 0.3.13 and the sha256 to
the measured public ZIP SHA-256 above. Ruby syntax, `brew style` (no
offenses), strict online `brew audit --cask` and `brew fetch --cask --force`
passed, and the fetched cache file's SHA-256 matched. The maintainer's laptop
was updated to v0.3.13; per the handoff policy its machine-specific receipt is
kept out of public docs.

Next: review/test/merge these public documentation contracts.

## 2026-10-29 Claude quota failure diagnostic: error code and split origins

Field symptom: on the maintainer's Mac, installed v0.3.12 has failed every
direct Claude quota attempt since at least 2026-10-28 07:33 local time. Each
failure logs `claudeQuotaFailure origin=otherFailure`, and Settings shows
"Quota unavailable" with the reason "Could not update quota". The failures
continued after the maintainer refreshed Claude Code's saved access by running
Claude Code in Terminal, so this is not local expiry, which would log
`keychainCredentialExpired`. Credentials, the Keychain and the installed app
were not inspected for this entry.

From the source, `otherFailure` with "Could not update quota" on v0.3.12 is
one of: a Keychain lookup that did not return exactly one usable item, a
Keychain credential payload in an unrecognized format, an unparseable,
oversized or non-UTF-8 usage response (all three with code `schemaChanged`),
HTTP 5xx from the usage endpoint (`providerUnavailable`), or an internal
bridge failure (no code). The v0.3.12 line logged none of this.

Decisions (user, 2026-10-29): log the allowlisted error code with the origin,
and split `otherFailure` into closed origins at its producers, both in one
change so one release can settle the cause. This change is PR #35 on branch
`codex/claude-failure-code-diagnostic`; it is not merged, released, or
installed.

- **Line.** `claudeQuotaFailure origin=<origin> code=<code>
  attempt=<RFC 3339 second>`, one public OSLog string built only from two
  closed values and the timestamp. Subsystem, category and the existing
  fields are unchanged; nothing in the repository parses the old line.
- **Code.** The `quotaErrorCode` of the same Claude entry of the bridge
  diagnostics record the reporter already reads once per completed
  operation, so code, origin and attempt time always describe the same
  attempt. Allowlist: `notInstalled`, `requiresAuthentication`,
  `authenticationExpired`, `permissionDenied`, `rateLimited`,
  `networkUnavailable`, `providerUnavailable`, `schemaChanged`, and
  `unknown` for an absent or non-quota record code.
- **New origins.**
  - `credentialStoreAmbiguous` (code `schemaChanged`): the Keychain lookup
    returned an empty or multi-item match list, a result of the wrong type,
    or errSecParam.
  - `credentialFormatUnrecognized`: the credential payload is not JSON, lacks
    `claudeAiOauth`, or has a missing or invalid access token or an
    unparseable `expiresAt`. The code is `schemaChanged` from the Keychain and
    `requiresAuthentication` from the fallback file.
  - `usageEndpointServerError` (`providerUnavailable`): HTTP 5xx.
  - `usageResponseUnrecognized` (`schemaChanged`): the body is over 64 KiB,
    is not UTF-8, or does not parse or validate as a usage document.

  `otherFailure` remains for an unreadable fallback file, transport failures
  and timeouts, an unreadable body, HTTP 429 and other unexpected statuses,
  and an internal bridge failure.
- **Contracts.** The new origins extend only the closed string vocabulary of
  the existing optional `claudeQuotaFailureOrigin` field. There is no new
  field and no C ABI change, and Swift decodes the origin strictly. No golden
  fixture or public bridge surface needed an update.
- **Not logged.** Messages, URLs, headers, bodies, tokens, paths, HTTP status
  and payloads.
- **Unchanged.** Error codes, messages, presentation (only the two
  local-expiry origins change the reason), credential precedence, network
  behavior and request count. The 2026-09-16 failure-origin design carries a
  dated 2026-10-29 amendment covering both parts.

Reading a field line from a build with this change, when Settings shows
"Could not update quota": `credentialStoreAmbiguous` or
`credentialFormatUnrecognized` means the Keychain credential, and
`usageResponseUnrecognized` means the usage response. `usageEndpointServerError`
means HTTP 5xx, and `otherFailure` with `code=unknown` means an internal bridge
failure.

Verification: test-first in both parts.

- **Part 1.** After the old line moved into `message` unchanged, the five new
  format expectations failed. With the change they passed.
- **Part 2, Rust.** With only the new variants in place and the producers
  unchanged, 12 assertions failed across the quota unit, quota integration
  and bridge tests. Each showed `otherFailure` (or `Malformed`) where a split
  value was expected. The tests that pin unchanged paths already passed: 429,
  404 and 302, a truncated body, and origin serialization.
- **Part 2, Swift.** Four Swift tests that use raw origin strings failed,
  because the strict decoder rejected `credentialStoreAmbiguous`.
- **After the change.** 112 quota and bridge tests passed, and the focused
  Swift run passed 84 tests.

Gates:

- `cargo test --workspace`: 140 passed.
- Clippy with `--workspace --all-targets --all-features -- -D warnings`: clean.
- rustfmt: clean on every changed Rust file. A workspace-wide
  `cargo fmt --all --check` already fails on origin/main in two untouched
  bridge test files and the vendored `tokscale-core`; this change leaves them
  as they are.
- `make test` with `MACOSX_DEPLOYMENT_TARGET=14.0`: Rust 1559 passed with 1
  ignored, Swift 782 passed, and the public bridge surface and every script
  contract passed.
- The locale-free `notarize-app-tests.sh` run and `git diff --check`: passed.

Next: review and merge. The field line names the stage only after a release
(planned v0.3.13) and an install that include this change.

## 2026-10-23 v0.3.12 public artifact verified

The human approved the protected `release` environment for the independent
tagged Release run `39995392318` (push of tag `v0.3.12`). Both validate and
publish completed SUCCESS at frozen release G
`dad7c344724119a7ddad5e74e1c9fc7defde5b8e`, the PR #33 merge commit.
Tagless run `39964310968` previously completed validation SUCCESS with publish
SKIPPED; it was a `workflow_dispatch` run at G, and its `release` approval was
also the human's. Annotated tag object
`74638bb5866e9e6f68b02d591d33470e18ce1685` peels exactly to G and must never
be retargeted.

Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.12
Release ID: `422151283`; published `2026-10-23T17:57:23Z`, not draft or prerelease.
Public ZIP asset ID: `669929400`; checksum sidecar asset ID: `669929399`.
Public ZIP SHA-256:
`f352a0622492357cde078f943d8d9ca720ade4b09538db61bee0d38af49abcba`.
Public checksum sidecar SHA-256:
`23425a4f0563815f2cb772e35f2a3010589804e13d91725a1ede7ca1537b165f`.
The public ZIP checksum is distinct from the tagless validation ZIP SHA-256
`7e36e3fd08296eda359e49a28025ae305b7d01dee37d689dbbfa5785864b7852`. That
validation ZIP passed checksum, host/widget 0.3.12 build 15, arm64, strict
signature, team, hardened runtime, staple and Gatekeeper checks; it was not
distributed or installed.

Root downloaded exactly the public ZIP and its single-record checksum sidecar.
Both measured file hashes match the GitHub asset digests. The sidecar names
`Needlbar-macos-arm64.zip` exactly.
Extracted host and widget report 0.3.12 / 15; host, status-line helper, and
widget are arm64 executables.
Strict deep Developer ID signature, team `3BMF4LM6TM`, hardened runtime,
stapled ticket, and Gatekeeper acceptance passed; Gatekeeper assessed the
source as Notarized Developer ID. The archive contains no acceptance or
fixture payloads.

Unchanged smoke and brand-verifier scripts, identical to the tagged source,
ran against the exact public bundle in an isolated `dist/Needlbar.app`
layout; smoke passed. Strict signature and public ZIP checksum passed again
afterward. The canonical installed app was still v0.3.11 at that time; this
record does not claim installation.

Candidate PR #33 exact-head CI `39884257374` passed at `292340e`, whose tree
equals G's tree. v0.3.12 ships the status-line maximum age from PR #32; the
2026-10-22 maximum-age entry below was written before that PR merged. Public
verification does not establish native macOS 14, overnight/reset,
authentication renewal or sustained unattended recovery acceptance.
Credential renewal is still not implemented.

Homebrew: `taejunoh/homebrew-tap` commit `ed873b8` sets the Cask to 0.3.12
with the measured public ZIP SHA-256 above. Ruby syntax, `brew style`, strict
online `brew audit` and `brew fetch` passed, and the fetched cache file's
SHA-256 matched. The canonical laptop replacement with a compressed rollback
backup was completed and verified on 2026-10-23; per the handoff policy its
machine-specific receipt is kept out of public docs. Existing settings and
authentication were not inspected or changed.

Next: review/test/merge these public documentation contracts.

## 2026-10-22 Claude status-line quota maximum age

On v0.3.11 the Settings Claude connection card showed "Reported by Claude
Code", "Last known quota 13%" and "Received locally Oct 7, 2026 at 10:21 AM",
then the access-expired reason and its detail line: a value received 15 days
earlier. Direct quota success is kept only in memory, so after a restart the
persisted status-line cache was the only value. The bridge has received
nothing since 2026-10-07 because the user runs Claude Code from the desktop
app, and status-line commands run only in interactive terminal sessions.

Decision (user, 2026-10-22): hide status-line values older than a fixed age,
24 hours. This change is PR #32 on branch `codex/statusline-max-age`; it is
not merged, released, or installed.

- **Choke point.** `ClaudeQuotaPresentationSelector` drops a status-line
  window whose usable receipt time is more than 24 hours old
  (`now - receivedAt > 24 h`), exactly as if the window were missing. At
  exactly 24 hours it is still last known. Each window ages by its own receipt
  time. A future or non-finite receipt time has no usable age and keeps its
  existing handling: last known, undated, ranked behind dated values (the
  private store already rejects non-finite times on read). Direct values have
  no maximum age. The cache file is neither deleted nor rewritten.
- **Consumers.** The provider popover, the Settings connection card, the
  dashboard (compact and full) and the overview popover rows use
  `ProviderPopoverPresentation`; the menu bar titles, the menu-bar dashboard
  AI value and the overview headline use `HeadlineQuotaSelector`. Both call
  the selector, so all of them change together. The attempt diagnostics'
  per-window source also uses it, so such a window now logs `unavailable`
  while its receipt time is still recorded. The widget projection, the JSON
  export and quota alerts never read status-line data (the store's captures
  are direct-only) and are unchanged. The Settings bridge connection status
  reports the last receipt time, not a quota value, and is unchanged.
- **Reported state after the change.** The card shows "Quota unavailable",
  then "Claude Code access on this Mac expired" and its detail line in the
  normal reason slot, with no "Reported by Claude Code", "Last known quota" or
  "Received locally" line. The Claude menu bar title shows "Claude —".
- **Specifications.** Dated 2026-10-22 amendments were added to the 2026-10-07
  refresh-reliability design and the 2026-09-25 status-line bridge design.

Verification: 20 new Swift test functions (10 core, 10 app) use injected
clocks at 24 hours minus one second, exactly 24 hours and 24 hours plus one
second. The hosted SwiftUI popover, Settings and dashboard are read through
their accessibility tree; the menu bar renderers read the wall clock, so
their tests use one-hour margins. Before the fix 12 failed on assertions, all
in cases older than 24 hours, and 8 guard tests passed; after it all 20 pass.
Full local `make test` exited 0 with Rust 1552 passed / 1 ignored and
Swift 774. The notarize contract tests passed with the locale variables
unset, and `git diff --check` passed. No credential, Keychain item,
authentication file, cookie, Claude settings file or status-line data file
was read; `claude` was not run; the installed app was not touched.

Lesson: never repeat a run ID, asset ID or hash from an older STATUS record in
a newer entry. The notarize-app contract tests build decoys by rewriting the
first occurrence of each such value, and a newer entry comes first, so a
repeat there takes the rewrite and the decoy no longer tests the record it
targets.

Next: review the pull request. Merge, release and installation need separate
approval.

## 2026-10-22 v0.3.11 public artifact verified

The human approved the protected `release` environment for the independent
tagged Release run `39848035065` (push of tag `v0.3.11`). Both validate and
publish completed SUCCESS at frozen release G
`4c433627685aa8bfb94686a3105ac1eb2921a007`, the PR #30 merge commit.
Tagless run `39845486384` previously completed validation SUCCESS with publish
SKIPPED; it was a `workflow_dispatch` run at G, and its `release` approval was
also the human's. Annotated tag object
`74983538abbaf904a51019349a57c5ea820b8d07` peels exactly to G and must never
be retargeted.

Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.11
Release ID: `421264023`; published `2026-10-22T22:28:00Z`, not draft or prerelease.
Public ZIP asset ID: `667266534`; checksum sidecar asset ID: `667266532`.
Public ZIP SHA-256:
`1d4f2adb595a786a9ee916edcd36ca49eda5c5e439d57baf65f8f1e3eebb1e99`.
Public checksum sidecar SHA-256:
`a38a6b45d07634f1db4b0c36af66301a2f0020f1f31934f996986cfe01633f41`.
The public ZIP checksum is distinct from the tagless validation ZIP SHA-256
`68cc13def602516e6cab2b781aa7c57658ad992e61f7cbc77ba7853d5df50f61`. That
validation ZIP passed checksum, host/widget 0.3.11 build 14, arm64, strict
signature, team, hardened runtime, staple and Gatekeeper checks; it was not
distributed or installed.

Root downloaded exactly the public ZIP and its single-record checksum sidecar.
Both measured file hashes match the GitHub asset digests. The sidecar names
`Needlbar-macos-arm64.zip` exactly.
Extracted host and widget report 0.3.11 / 14; host, status-line helper, and
widget are arm64 executables.
Strict deep Developer ID signature, team `3BMF4LM6TM`, hardened runtime,
stapled ticket, and Gatekeeper acceptance passed; Gatekeeper assessed the
source as Notarized Developer ID. The archive contains no acceptance or
fixture payloads.

Unchanged smoke and brand-verifier scripts, identical to the tagged source,
ran against the exact public bundle in an isolated `dist/Needlbar.app`
layout; smoke passed. Strict signature and public ZIP checksum passed again
afterward. The canonical installed app was still v0.3.10 at that time; this
record does not claim installation.

Candidate PR #30 exact-head CI `39842061884` passed at `2dc4700`, whose tree
equals G's tree. Public verification does not establish native macOS 14,
overnight/reset, authentication renewal or sustained unattended recovery
acceptance. Credential renewal is still not implemented.

Homebrew: `taejunoh/homebrew-tap` commit `d69f16b` sets the Cask to 0.3.11
with the measured public ZIP SHA-256 above. Ruby syntax, `brew style`, strict
online `brew audit` and `brew fetch` passed, and the fetched cache file's
SHA-256 matched. The canonical laptop replacement with a compressed rollback
backup was completed and verified on 2026-10-22; per the handoff policy its
machine-specific receipt is kept out of public docs. Existing settings and
authentication were not inspected or changed.

Next: review/test/merge these public documentation contracts.

## 2026-10-22 Claude access-expired copy and status-line finding

The user runs Claude Code mostly from the Claude desktop app's Code tab. Two
read-only log aggregates (no credentials, Keychain items, or auth files were
read) shaped the copy for `ClaudeQuotaFailureReason.claudeCodeAccessExpired`:

- **Access lifetime.** Direct Claude quota succeeded from 23:04 to 06:56 local
  after a one-off terminal Claude Code session, then failed again from 07:01
  with origin `keychainCredentialExpired`. The saved access therefore lasts
  about eight hours, and desktop-app use did not renew it.
- **Status-line bridge.** The bridge has received nothing since 2026-10-07,
  even though `~/.claude/settings.json` points `statusLine` at the Needlbar
  helper. Status-line commands run only in interactive terminal Claude Code
  sessions, so the bridge does not help desktop-app use.

Decision (user, 2026-10-22): replace the increment-1 copy with a factual,
non-imperative text. Short: "Claude Code access on this Mac expired". Detail,
in the popover and Settings only: "Needlbar reads the access the Claude Code
command-line tool saves on this Mac. The Claude desktop app does not renew it,
so it updates after Claude Code runs in Terminal." The detail states a fact. It
adds no sign-in wording, instruction to open Terminal or run a command, button,
or action, and it narrowly relaxes the earlier "no Terminal mention" guidance.
Localization keys are unchanged. The renewal design's Q2 and Q4 are recorded
as answered; Q7 stays open and credential renewal is still not implemented.
The core and app tests now assert the new strings, and their forbidden-copy
checks reject instructions (Open Terminal, Run, Sign in, Log in) rather than
any mention of Terminal. This change is not merged, released, or installed.

## 2026-10-22 Claude access-expired reason (credential renewal increment 1)

The user approved
`docs/superpowers/specs/2026-10-22-claude-credential-renewal-design.md`
(PR #26) for option A, narrowed, and increment 1 only. This change
implements that increment on branch `codex/claude-access-expired-reason`,
stacked on PR #26; it is not merged, released, or installed. Credential
renewal is still not implemented and is not approved.

- **Reason.** New `ClaudeQuotaFailureReason.claudeCodeAccessExpired`, stored
  only when the completed attempt's Claude error code is
  `authenticationExpired` and its associated origin is
  `keychainCredentialExpired` or `fileCredentialExpired`. HTTP 401/403 and
  every other origin keep the code-based reasons.
- **Copy.** Short: "Waiting for Claude Code to renew access". Detail, in the
  provider popover and Settings only: "Needlbar reads the access Claude Code
  saves on this Mac. It has expired. Needlbar updates automatically after
  Claude Code renews it." Both are localizable keys with accessibility labels.
  No action, link, sign-in, Terminal, or command text was added.
- **One read.** The refresh coordinator reads the existing bridge diagnostics
  record once per completed Claude operation, before storing the reason, and
  hands the same read to the unchanged OSLog reporter. Production no longer
  reads it a second time. The origin counts only when the record's attempt
  time is not earlier than the attempt start truncated to whole seconds, the
  attempt is in the current run generation, and its Claude result failed.
- **Placement.** With no recent value the reason uses the existing slot. When
  the 5-hour and 7-day windows are recent through the status line, it appears
  once, on the direct-only Fable line of the popover, Settings, and dashboard.
  The dashboard compact headline, the menu bar, the widget, the JSON export,
  notifications, cadence, and recovery triggers are unchanged; the export and
  widget bytes match fixtures produced by the pre-change code.
- **Specifications.** Dated amendment notes were added to the 2026-09-15
  passive-recovery design (reason list and placement) and the 2026-09-16
  failure-origin design (presentation sentence), for local-expiry origins only.

Verification: 24 new Swift tests (15 core, 9 app; the app tests host the real
SwiftUI surfaces and read their accessibility tree). Against compile-only
scaffolding 16 failed on assertions and 8 regression guards passed; all 24
pass with the implementation. Full local `make test` exited 0 with Rust
1552 passed / 1 ignored and Swift 753. The notarize contract tests passed with
the locale variables unset, and `git diff --check` passed. No credential,
Keychain item, authentication file, or cookie was read; `claude` was not run;
no model or network request was made. Passing source tests establish mapping
and presentation only, not native behaviour, renewal, or unattended recovery.

## 2026-10-21 Status-line signal restore fix

The side finding from PR #25 is confirmed and fixed on branch
`codex/signal-restore`. `SignalForwarder` saved the previous SIGINT, SIGTERM
and SIGHUP dispositions as `[(Int32, sig_t?)]`. Swift treats low addresses as
invalid C function pointers and uses them to encode enum cases, so an
`Optional<(Int32, sig_t?)>` stores nil as a `sig_t?` field holding 1, which
is `SIG_IGN`. In debug builds the restore loop's iterator read a saved
`SIG_IGN` as the end of the array, and every later signal stayed ignored:
with SIGINT ignored at start, as a non-interactive shell starts background
jobs, SIGTERM and SIGHUP stayed ignored after one in-process `run()`.
Optimized builds happen not to build that Optional in the loop, though the
same value still reads as nil elsewhere. This is our code holding a value
outside Swift's function-pointer contract, not a compiler fault. Separately,
restoring with `signal()` replaced a caught handler's mask and flags
(SA_SIGINFO dropped, SA_RESTART added) in every build.

The forwarder now saves and restores whole `sigaction` records, which have no
spare bit patterns. Sources are still registered before `SIG_IGN` and before
spawn; the original command still gets default dispositions; forwarding and
exit codes are unchanged. The shipped helper runs once per process, so its
observable behavior is unchanged.

New serialized in-process tests start from each mix of ignored and default
dispositions, and from a caught SA_SIGINFO handler with a mask, and require
all three dispositions to read back exactly after one run. Before the fix,
the debug test run failed the cases starting with SIGINT or SIGTERM ignored
and the caught case. An optimized build of the same runner source failed only
the caught case. After the fix both pass.

Verification (local, macOS 27.0.1, Xcode 27.1, Swift 6.4): the
`NeedlbarClaudeStatusLineSupportTests` bundle passed 10 of 10 runs (39 tests
each). Full `make test` with cargo and an existing non-installed `rg` on
`PATH` and `MACOSX_DEPLOYMENT_TARGET=14.0` exited 0: Rust 1552 passed / 1
ignored, Swift 731.

## 2026-10-21 Test reliability follow-ups

PR #24 fixed the lost wakeup in
`RefreshCoordinatorTests.safetyCadenceRefreshesUsageAndQuotaEveryFiveMinutes`
that stalled candidate CI: it now waits for both startup calls and both
registered safety sleepers before advancing the manual clock. Under 60 CPU
burners the old test hung 3 times in 351 runs; the fixed test passed 600/600.
Merged main CI passed.

PR #25 (this change) is test-only:

- Readiness waits that silently gave up after 100 yields now wait for explicit
  signals (call counts, attempt events, registered sleepers) in
  `RefreshCoordinatorTests` and `UsageFileWatcherTests`; the ProviderLogin
  `eventually` helper is time-bounded and its last unchecked use is asserted.
- Every test wait ends on cancellation, so `.timeLimit` can end a stuck test.
- The blocking repository fakes cap each hold at 30 s instead of deadlocking a
  one-thread cooperative pool.
- In-process `StatusLineCommandRunner` tests are serialized; in parallel they
  overlapped and could leave the test process ignoring SIGTERM/SIGHUP.

Local loops (200 runs per variant, 30 and 60 CPU burners): old core suites 12
failures, new 0, no hangs. Full local `make test` exited 0 with Rust 1552
passed / 1 ignored and Swift 729. No product code changed.

Separately, a read-only look at the app's unified-log diagnostics on the
maintainer's machine showed scheduled quota attempts every 5 minutes, with
every direct Claude attempt failing as `keychainCredentialExpired` and the
display falling back to status-line values. This is the known unresolved
credential limitation, not a v0.3.10 regression.

## 2026-10-21 v0.3.10 public artifact verified

The human approved the protected `release` environment for the independent
tagged Release run `39659662330` (push of tag `v0.3.10`). Both validate and
publish completed SUCCESS at frozen release G
`9a41c1ef0265d987be001a63743e64548cce9319`, the PR #22 merge commit.
Tagless run `39632982690` previously completed validation SUCCESS with publish
SKIPPED; its `release` approval was also the human's. Annotated tag object
`5a1ed576396f6c0174fb5e03e6b7a8be231d38eb` peels exactly to G and must never
be retargeted.

Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.10
Release ID: `419970091`; published `2026-10-21T19:29:11Z`, not draft or prerelease.
Public ZIP asset ID: `663566048`; checksum sidecar asset ID: `663566051`.
Public ZIP SHA-256:
`40e8a3727e7eed2c7194188a9402a6c846f9aeef7243d688e47ea3e4cca8ee47`.
Public checksum sidecar SHA-256:
`126e35d8900cb22e6536edd3ffe2fac57e821052ed5ee3970ee8f3e151f69214`.
The public checksum is distinct from the tagless validation ZIP SHA-256
`687859344bb23bda7f3b54ceaf45b095b10a26d12a77dd7eae0cf0c8afac5615`. That
validation ZIP passed checksum, host/widget 0.3.10 build 13, arm64, strict
signature, team, hardened runtime, staple and Gatekeeper checks; it was not
distributed or installed.

Root downloaded exactly the public ZIP and its single-record checksum sidecar.
Both measured file hashes match the GitHub asset digests. The sidecar names
`Needlbar-macos-arm64.zip` exactly.
Extracted host and widget report 0.3.10 / 13; host, status-line helper, and
widget are arm64 executables.
Strict deep Developer ID signature, team `3BMF4LM6TM`, hardened runtime,
stapled ticket, and Gatekeeper acceptance passed; Gatekeeper assessed the
source as Notarized Developer ID. The archive contains no review, acceptance,
or fixture payloads.

Unchanged smoke and brand-verifier scripts, identical to the tagged source,
ran against the exact public bundle in an isolated `dist/Needlbar.app`
layout; smoke passed. Strict signature and public ZIP checksum passed again
afterward. The canonical installed app was still v0.3.9 at that time; this
record does not claim installation.

Candidate PR #22 exact-head CI `39620848868` passed at `456be24`, whose tree
equals G's tree. The earlier candidate CI run `39536994003` at `827ddab`
stalled in the Swift test bundle and was cancelled at GitHub's 6-hour job
limit. It was diagnosed as a lost wakeup in the test-only
`RefreshCoordinatorTests.safetyCadenceRefreshesUsageAndQuotaEveryFiveMinutes`;
the test fix is pending on a separate branch, and CI now bounds the test job
at 45 minutes. Public verification does not establish native macOS 14,
overnight/reset, authentication renewal or sustained unattended recovery
acceptance.

Homebrew: `taejunoh/homebrew-tap` commit `5794c24` sets the Cask to 0.3.10
with the measured public ZIP SHA-256 above. Ruby syntax, `brew style`, strict
online `brew audit` and `brew fetch` passed, and the fetched cache file's
SHA-256 matched. The canonical laptop replacement with a compressed rollback
backup was completed and verified on 2026-10-21; per the handoff policy its
machine-specific receipt is kept out of public docs. Existing settings and
authentication were not inspected or changed.

Next: fix the `RefreshCoordinatorTests` lost wakeup that stalled the first
candidate CI attempt (test-only), then continue from `docs/HANDOFF.md`.

## 2026-10-20 Claude continuation — test gate hardening and two runner fixes

Local commits on `codex/claude-handoff-2026-10-20`; nothing has been pushed,
merged, released, or installed. No authentication state, credentials, or
installed bundle were inspected or changed.

- **Fail-closed widget lexical check.** The negated `rg` search accepted a
  missing tool (127) or tool error (2) as "no forbidden match"; CI run
  `39470502625` and the v0.3.9 tagged Release run both logged
  `rg: command not found` and then passed. The check now requires `rg` and
  accepts only exit 1. `widget-extension-search-guard-tests.sh` covers missing
  `rg`, `rg` error, and forbidden match (RED on the old script, GREEN now).
- **CI ripgrep.** `scripts/install-ci-ripgrep.sh` runs before `make test` in
  `ci.yml` and `release.yml`: pinned ripgrep 14.1.1 arm64 verified against the
  upstream SHA-256; Homebrew (unpinned) only when the download itself fails; a
  checksum mismatch fails without fallback. Covered by
  `install-ci-ripgrep-tests.sh`. Not yet exercised on a real runner.
- **Release build on macOS 27.** rustc 1.97's bundled `rust-objcopy` strips
  release proc-macro dylibs with a misaligned `__LINKEDIT` string pool that
  macOS 27 dyld rejects (rust-lang/rust#157750; LLVM fix pulled into 1.98 via
  rust-lang/rust#158410). `[profile.release.build-override] strip = false`
  keeps host-only build units unstripped; `rust-release-profile-tests.sh`
  guards it. The shipped bridge archive is functionally equivalent (same
  members and C exports) but its symbol hashes differ from v0.3.9 because
  crate metadata changes. Drop the override once the toolchain is ≥ 1.98.
- **Locale-independent notarize contracts.** Inline Ruby runs with `-Ku`, with
  a guard that the unset-locale path parses UTF-8 source and reads UTF-8 files.
- **Load-sensitive process tests.** macOS can hold the first exec of a freshly
  written executable for ~1–3 s after spawn returns, exhausting fixed
  1–3 s budgets. Fixtures in `git.rs`, `codex.rs`,
  `StatusLineCommandRunnerTests` and `ProviderLoginCoordinatorTests` are now
  prewarmed outside timed paths, waits use complete-line handshakes, and the
  Rust fixture guard recovers from poisoning. Two tests that previously passed
  vacuously now require recorded pids. Repo-wide sweep found no other site.
- **Product fix: bounded git reader joins.** `BoundedGitRunner` joined its
  pipe readers without a bound after the deadline kill; a descendant that left
  the process group while holding the pipes kept `run()` blocked ~35 s past the
  2 s deadline. Readers now poll with a stop flag and close their pipes within
  ~10 ms of the deadline path. Real-world trigger is unconfirmed.
- **Product fix: status-line signal window.** The helper installed its signal
  forwarder after spawning the original command; SIGTERM in that window killed
  the helper and orphaned the command (184/200 in a spawn-timed race before,
  0/200 after). Sources are now registered before `SIG_IGN` and before spawn,
  and a signal caught before forwarding is still delivered to the child's
  group. A DEBUG-only gate supports the regression test.
- **ProviderLogin fixture cleanup.** Fixture processes are killed by
  executable path on every test exit, so failures no longer leak loops.

Verification (local, macOS 27.0.1, Xcode 27.0, rustc 1.97.1): `make test`
with `PATH` including cargo and an existing non-installed `rg`,
`MACOSX_DEPLOYMENT_TARGET=14.0`, no locale and no strip override, exited 0:
Rust 1552 passed / 1 ignored; Swift 728 (14 + 395 + 277 + 37 + 5); bridge,
release-profile, brand, ripgrep-installer, widget, package and notarize
contracts passed. Not verified: a real CI runner, native macOS 14,
overnight/reset or sustained unattended recovery. Known remaining limits:
unforwarded signals (SIGKILL/SIGQUIT/SIGUSR, group-wide signals) still orphan
the status-line command; an escaped git descendant cannot be killed. The
`docs/HANDOFF.md` "Current bounded follow-up" is now complete.

Next: push the branch and confirm CI (first real run of the pinned ripgrep
install), then review and merge only with the user's approval.

## 2026-10-20 continuation checkpoint

Current Claude continuation guidance is in [docs/HANDOFF.md](HANDOFF.md).
Public v0.3.9/build 12 release evidence below is dated October 7. Any
machine-specific installation/runtime receipts retained in this local working
copy are historical private notes, are not current-state claims, and are not
included in the public handoff. No fresh runtime or installation check is
claimed here. The known narrow follow-up is a fail-closed missing-`rg` guard
and regression for `scripts/tests/widget-extension-tests.sh`.

## 2026-10-07 v0.3.9 public artifact verified

The human approved the independent tagged Release run `37673671189`.
Both validate and publish completed SUCCESS at frozen release G
`8eed3c5ffd1c554edf26498b91d3f806d10a9255`. Tagless run `37670706751`
previously completed validation SUCCESS with publish SKIPPED. No agent
submitted either protected approval or changed the environment policy.
Annotated tag object `53fbfbc43fdcb94d4c66486d16d7ba566343c120`
peels exactly to G and must never be retargeted.

Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.9
Release ID: `406099202`; published `2026-10-07T19:38:12Z`, not draft or prerelease.
Public ZIP asset ID: `619616780`; checksum sidecar asset ID: `619616774`.
Public ZIP SHA-256:
`fc0ce3a9bb7f01ba52b9054120b47539ea0a9176529767ed98b355f12b857047`.
Public checksum sidecar SHA-256:
`357f4fafb82cd3e5efacbcf16da2d28ee6c7112b8abe45ecfb6f15eccd130b9d`.
The public checksum is distinct from the earlier tagless validation ZIP.

Root downloaded exactly the ZIP and its single-record checksum sidecar to
`/tmp/needlbar-v039-public.sEcPSN4T`. Both measured file hashes match the
GitHub asset digests. The sidecar names `Needlbar-macos-arm64.zip` exactly.
Extracted host and widget report 0.3.9 / 12; host, status-line helper, and
widget are arm64. Strict deep Developer ID signature, team `3BMF4LM6TM`,
hardened runtime, stapled ticket, and Gatekeeper acceptance passed. Archive
inventory contains the production host/helper/widget/resources only, with no
review, feasibility, acceptance, or fixture files.

Unchanged smoke and brand-verifier scripts ran against the public download in
`/tmp/needlbar-v039-public-smoke.F0u92rKg/dist/Needlbar.app`; smoke passed.
Strict signature and public ZIP checksum passed again afterward. The smoke
child exited; the sole canonical host remained the existing v0.3.8 app.
The tagged workflow used same-run artifact `11506073489` (container digest
`60e45499483c3031eb0b376f4b1f6f585f34f390c50180011acf56828c201998`).
Its 726 Swift tests passed in 57.281 seconds; checkout and recursive vendor
revision match G. The pre-existing missing-`rg` lexical-check limitation was
independently completed against G as recorded below, not credited to CI.
Public verification does not establish native macOS 14, overnight/reset,
authentication renewal or sustained unattended recovery acceptance.

Next: review/test/merge current public documentation and contracts, update the
Homebrew Cask to this measured public SHA, then replace the canonical laptop
bundle with rollback backup. Existing settings/authentication remain intact.

## 2026-10-07 v0.3.9 release — tagged-run approval checkpoint (19:23 UTC)

PR #18 merged after exact-head CI `37660771426` passed. Candidate PR #19
merged at `8eed3c5ffd1c554edf26498b91d3f806d10a9255` after CI
`37663392220` attempt 2 passed every test, package and smoke gate; Swift
726 tests passed in 60.980 seconds. Attempt 1 was cancelled after its test
log stopped progressing for about 14 minutes, with no assertion/crash failure
recorded. One unchanged-head retry was approved after independent diagnosis;
the original stall's cause remains unproven and both logs are retained locally.

Frozen source G is `8eed3c5ffd1c554edf26498b91d3f806d10a9255`. Its committed
tree equals the tested candidate's tree `9634827d4c24edf11adb14a0aaff4bfa47b03c49`.
Tagless Release run `37670706751` completed successfully at exact G; its fresh
artifact passed checksum, host/widget 0.3.9/build 12, arm64, strict signature,
staple and Gatekeeper checks. That artifact is not a public distribution.
Annotated tag `v0.3.9`, object `53fbfbc43fdcb94d4c66486d16d7ba566343c120`,
was pushed and its remote peeled commit equals G. Tagged push run `37673671189`
has exact G; its separate human `release` environment approval was received
and validation resumed at 19:23:45 UTC.
At this checkpoint, no approval was automated; public artifact, tap update or
laptop replacement was not yet claimed. The canonical laptop app remained v0.3.8.
The next gate was tagged validation/publication success and fresh public asset
verification before documentation/tap advancement and installation.
Existing dirty runtime notes, research, settings and authentication are preserved.

Validation limitation: the runner lacks `rg`, and the existing widget contract's
negated search incorrectly accepts a tool error. That CI lexical-exclusion
subcheck is not credited. An independent fresh check of G's three widget/support
Git blobs used the identical forbidden-dependency pattern: each Git read
succeeded and each `rg` returned 1 (no matches). Those sources are unchanged
from the locally tested candidate. Independent review accepted this narrow
source-invariant completion; signing, notarization and archive gates are not
replaced. Follow-up maintenance must add a fail-closed search-tool guard and a
missing-`rg` regression. Original CI/log and exact-G check evidence are retained.

## 2026-10-07 v0.3.9 preparation — product CI repair pushed

The user authorized merge, release, and canonical laptop replacement. The
release plan is `docs/superpowers/plans/2026-10-07-v0.3.9-release.md`.
Candidate `c773f61` prepares host/widget 0.3.9 build 12, release notes and
historical metadata contracts; public README distribution remains v0.3.8.
Local full tests, packaging, smoke and independent candidate security/spec/
quality reviews passed. No new public release or installed-app replacement
has occurred.

PR #18 CI `37656463453` failed a callback-count assertion because its test-only
fixed-yield waiter could return before callbacks arrived. Independent diagnosis
reproduced the premature return; completion-based test repair `f325c0b` passed
deterministic RED/GREEN, focused 4/4 and full `make test` (726 Swift tests and
all required contracts). Independent focused review approved it; product logic
was unchanged. The identical test-only diff was backported and pushed as PR
head `b5d502adb2e33ce30e7d48447e16c9f845e062cb`; exact-head CI
`37660771426` is pending. Merge remains gated on success. Continuation:
merge this reviewed green head, integrate the candidate, then require separate
protected tagless and tagged workflow approvals and public artifact validation
before documentation/tap changes or installation. Existing dirty runtime notes
and research are preserved. Overnight/reset acceptance and credential renewal
remain unverified/out of scope respectively.

## 2026-10-07 Claude refresh reliability — implementation verified

The user approved pursuing Claude refresh reliability, compact presentation,
and clearer AI cost/quota distinctions, selecting option A: name the single
most-constrained quota window in the summary and retain other windows in details.
Work is separated into sequential specification/plan/implementation increments.
The first written specification is
`docs/superpowers/specs/2026-10-07-claude-refresh-reliability-design.md`;
the user approved the written specification. The implementation plan is committed
at `d86d042`, and Task 1 is complete at `e79eadc` on
`codex/claude-refresh-reliability` in the existing linked worktree. Source-aware
freshness now uses actual success time, preserves unknown-time last-known
values, and shares policy across legacy/popover/dashboard/Settings paths.
Focused tests, the full `make test` gate, and `git diff --check` passed;
independent spec/quality review is approved. Existing synthetic fresh fixtures
were corrected without relaxing the production rule. Task 2 is complete at
`3fa634a`: actual background-attempt timing, generation-fenced recovery inputs,
periodic/recovery deduplication, and drain-time rechecking retain the existing
physical single-flight and user-waiter ordering. The 47-test coordinator suite,
full `make test` (702 Swift tests and all required contracts), and diff check
passed; independent concurrency/spec/quality review is approved. Task 3 is
complete at `57506d0`/`c47ed94`: production wake/path signals, typed local attempt
evidence, and stop/restart claim fencing are implemented. Review caught delayed
monitor startup after normal teardown; a gated regression and host-generation
fix closed it. Scoped re-review is approved and the root full amended-tree gate
exited 0 (718 Swift tests and all required contracts). No live wake/network or
real blocked-Keychain claim is made. Task 4 is complete at `4338b81`: open
provider, overview, dashboard, and Settings views age cached quota without
additional provider requests or dashboard history samples. Cancellation,
disconnection, source changes, and direct/bridge boundaries are covered.
Independent Task 4 review is approved. Root final `make test` exited 0 with
725 Swift tests, 1549 Rust tests passed / 1 ignored, and all required bridge,
brand, widget, package, and notarization contracts. Whole-increment review of
`b7ef436..cc5f488` is approved with no actionable findings. Integration awaits
the user's choice; compact presentation and cost/quota workflows remain later
increments. Installation, overnight/reset behavior, and sustained unattended
recovery are unverified; credential renewal and blocked-call cancellation remain
outside this increment.
The pre-change baseline `env PATH=/Users/taejunoh/.cargo/bin:"$PATH"
MACOSX_DEPLOYMENT_TARGET=14.0 make test` completed with exit 0, including the
widget metadata contract. An earlier environment-only run omitted `rg` from
PATH and is not the accepted baseline. Existing Swift unused-variable/result
and unnecessary-await warnings remain; no new warnings are claimed resolved.
Product changes remain local. No authentication state,
installed bundle, or release was changed.
The observed expired-credential failure remains unresolved; freshness
and lifecycle improvements must not be presented as credential renewal.

## 2026-10-05 v0.3.8 release continuation — canonical laptop replacement verified

Documentation PR #17 passed macOS 14 CI run `37359896437` at reviewed
head `927c9d6c8ef1f0b9892ee83ba3c1bbbbad9e7a07` and was merged with an
exact head match at `a1f6c78cb553628c0548f41375172e06c00f8124`.
The local complete `make test` also exited 0; narrow public-distribution
contracts passed after the intended RED against the old README. Independent
specification and quality/security reviews found no blocking issues. Current
README public download/install references are v0.3.8; older release evidence
and fixtures are preserved. Release tag and frozen commit remain unchanged.

Homebrew Cask main was updated at
`ef69168d6e1cff7b41d25dffd5decae1baf028b3` with only the version and verified
public ZIP checksum changed. Editable and registered tap checkouts are clean
at that commit. Ruby syntax, named-Cask style (no offenses), and fetch passed;
the actual Homebrew cache download matched the measured public ZIP digest.
Strict online audit exited 1 because the installed Command Line Tools do not
support macOS 27. No CLT deletion, compatibility override, OS spoofing, or
security-policy bypass was attempted. Online audit remains unverified.

Canonical installed bundle:
`/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app`.
Host and widget report 0.3.8 / 11. The verified public bundle was staged and
rechecked for arm64 host/helper/widget, exact Developer ID/team, hardened
runtime, strict deep signature, stapled ticket, and Gatekeeper acceptance.
The same checks passed at the canonical path after replacement. One stable
host process, PID `1656` at this checkpoint, runs from the exact canonical
executable; no second host is running. Preferences, keychain entries, Claude
configuration and unrelated runtime/source directories were not modified by
the deployment operations.

Recoverable old-app backup:
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/pre-v038.1jk3wHML/Needlbar-v0.3.7.zip`.
Backup SHA-256:
`2bf4f79f834c4d75adc541cb09fc64d6aecdcbda6c8591e1d6c233744ecdc6bf`.
The ZIP was extracted and its 0.3.7 / 10 metadata, signature, identity,
architecture, staple, and Gatekeeper acceptance were verified before relying
on it. Initial shutdown waiting observed a process-exit race and stopped
before any bundle rename. Read-only checks confirmed the old host had exited
and the canonical old bundle was intact; guarded replacement then succeeded.
No rollback was needed. The two verified transient old-app copies were moved
to `/Users/taejunoh/.Trash/needlbar-v038-staging.3bJR76J3`, not permanently
deleted. Empty staging directories were removed. Runtime now contains only
the canonical `.app`; the compressed backup is retained.

The known cache-only Overview URL was opened, but computer-use found no
accessibility window for the running app. Actual installed Settings pixels
were therefore not inspected; no screenshot or live-layout success is claimed.
Manual macOS 14 native acceptance and live Claude quota recovery remain
separate, unverified work. The authorized v0.3.8 publication, current README
merge, tap update and canonical replacement are complete. This machine-local
receipt is maintained separately from the immutable release commit/tag.

## 2026-10-05 v0.3.8 public artifact verified

The human approved the independent tagged Release run `37354386798`.
Both validate and publish completed SUCCESS at frozen release G
`be944ed2bf689925071959d2489a8a90ef33c746`. Tagless run `37351518970`
previously completed validation SUCCESS with publish SKIPPED. No agent
submitted either protected approval or changed the environment policy.
Annotated tag object `15fae729dc9c18e9e68b23025712cbfacb5e25e4`
peels exactly to G and must never be retargeted.

Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.8
Release ID: `404011606`; published `2026-10-05T18:34:25Z`, not draft or prerelease.
Public ZIP asset ID: `613362571`; checksum sidecar asset ID: `613362574`.
Public ZIP SHA-256:
`e2278209aaceeabe42cc8e21cdc4f8de24d6dadec1b8bfbdf5e08c50b7571102`.
Public checksum sidecar SHA-256:
`16ac71cff06b14cd058679ffc1c804d26a4da22e60c7e6b7e23b291c51892dbd`.
The public checksum is distinct from the earlier tagless validation ZIP.

Root downloaded exactly the ZIP and its single-record checksum sidecar to
`/tmp/needlbar-v038-public.vVSkFl`. Both measured file hashes match the
GitHub asset digests. The sidecar names `Needlbar-macos-arm64.zip` exactly.
Extracted host and widget report 0.3.8 / 11; host, status-line helper, and
widget are arm64. Strict deep Developer ID signature, team `3BMF4LM6TM`,
hardened runtime, stapled ticket, and Gatekeeper acceptance passed. No
review, feasibility, acceptance, or fixture files were bundled.

The unchanged smoke and brand-verifier scripts ran against this actual
public download in an isolated `smoke-layout/dist/Needlbar.app`; smoke
passed. The signature and public ZIP checksum passed again afterward.
This is public-distribution validation, not manual macOS 14 native acceptance
or a Claude authentication/quota recovery claim.

Next: update current README and public-distribution contracts with this
measured evidence, review/test/merge them, update the Homebrew Cask using
the public SHA above, then replace the canonical laptop bundle. The laptop
still has 0.3.7 build 10 at this checkpoint; settings/authentication are intact.

## 2026-10-05 v0.3.8 release — tagged publication approval pending

The human approved tagless validation run `37351518970`. It completed
SUCCESS at frozen G `be944ed2bf689925071959d2489a8a90ef33c746`;
validation passed complete tests, package, smoke, Developer ID signing,
notarization, staple, extracted-archive checks, and upload. Publish was
SKIPPED, as required for workflow_dispatch.

Root independently downloaded Actions artifact `11362944124` to
`/tmp/needlbar-v038-tagless.3ovK9h` and verified its single-record checksum
sidecar and ZIP SHA-256:
`84c16a64aba63350b83469232051a0629e31a602720b796e91484f50cdcded0c`.
Extracted host/widget are 0.3.8 / 11; host/helper/widget slices are arm64.
Strict deep signature, exact Developer ID/team `3BMF4LM6TM`, hardened
runtime, stapled ticket, and Gatekeeper acceptance passed. No review,
feasibility or acceptance fixture was bundled. This is validation evidence
only, not the future public ZIP or its checksum; it was not installed.

After confirming local/remote tag and public release absence and a clean
checkout at G, root created and pushed annotated tag `v0.3.8`.
Tag object: `15fae729dc9c18e9e68b23025712cbfacb5e25e4`.
The remote tag peels exactly to G. Independent tagged Release run:
https://github.com/taejunoh/needlbar/actions/runs/37354386798
Its event is push, ref v0.3.8, and headSha exactly G. It is waiting for the
human's second protected `release` environment approval; no approval was
submitted by the agent and no protection policy was changed.

Next: approve this tagged run, require fresh validation and publication,
then download and independently verify the actual public ZIP before current
README/tap references or the canonical laptop bundle change. The canonical
installed app remains v0.3.7 build 10. Settings/authentication data is intact.
The frozen release branch/tag must remain at G; evidence commits on this
separate branch must never replace or retarget the release commit.

## 2026-10-05 v0.3.8 release — first protected validation pending

Candidate PR #16 is merged at frozen release commit
`be944ed2bf689925071959d2489a8a90ef33c746` (G).
Its reviewed head `b4b6812868098cf9fff0d45e3899b11c7d3ec97b` passed
macOS 14 CI run `37348820664`, including complete tests, package, smoke-cleanup
regression, packaged-app smoke, and artifact upload. Merge tree matches the
tested candidate exactly. Frozen checkout `codex/v038-frozen-release` is
preserved; this continuation evidence lives separately on
`codex/v038-release-evidence` and must not replace G for tagging.

Tagless protected Release validation was dispatched once on `main`:
https://github.com/taejunoh/needlbar/actions/runs/37351518970
Its headSha is exactly G. The protected environment allows only branch
`main` and tags `v*`, so the plan's initial arbitrary-SHA dispatch command was
corrected to main dispatch plus an exact G check. No environment policy was
changed and no approval was submitted by the agent.

Next is the human's first `release` environment approval. Require this run's
validation SUCCESS and publish skipped before creating the annotated v0.3.8
tag at G. The tagged run needs separate approval and fresh validation before
public distribution. No v0.3.8 tag/public asset, README public-link update,
tap update, or laptop replacement has occurred. Canonical app remains
v0.3.7 build 10. Settings and authentication data remain untouched.

The smoke script's target is fixed to `dist/Needlbar.app`; passing a path
argument does not select another bundle. Task 1 tested the actual local dist
bundle. Future public smoke must use an isolated scratch dist layout with
the measured public app, never claim a path argument tested that download.

## 2026-10-05 v0.3.8 release — candidate locally verified

The user authorized continuing after PR #15 merged. Settings card-spacing
changes are on main at `36a10720785b684c1b81678ac54ba3c4fb3fed82`;
PR CI run `37332382122` and main CI run `37345852634` both succeeded.

The continuation plan is
`docs/superpowers/plans/2026-10-05-v0.3.8-release.md`. Reuse the attached
isolated checkout on `codex/v038-settings-spacing-release`. Prepare host and
widget v0.3.8 build 11, preserving the two protected release runs and fresh
public-artifact verification. Public README/tap distribution remains v0.3.7
until publication is verified. The canonical installed app remains v0.3.7
build 10; settings and authentication data must be preserved. No new release,
tag, signing run, or laptop replacement has occurred at this checkpoint.

Task 1 is locally verified: unchanged notarization-contract baseline passed;
the new current metadata test failed against the old host version (0.3.7,
expected 0.3.8), then passed with both host/widget at 0.3.8 / 11 and the
v0.3.8 notes path. Wrong host-version, widget-build and notes-path decoys are
rejected. v0.3.7 metadata tests now use explicit historical fixtures; the
v0.3.7 public-distribution and older historical contracts remain intact.
README adds only prepared feature scope; new release notes describe spacing,
not provider recovery. Workflow protection/signing/publish behavior is intact.

`PATH=/Users/taejunoh/.cargo/bin:$PATH make test` exited 0: 677 Swift tests,
Rust workspace, 1,379 vendor tests (1 ignored), and shell contracts passed.
`make package` without that PATH first failed because Cargo was not found;
the same target with the test PATH exited 0. Packaged host/widget report
0.3.8 / 11. Packaged-app smoke and `git diff --check` passed. Logs:
`/tmp/needlbar-v038-task1-{baseline,red,green,make-test,package-with-path,smoke}.log`.
Independent specification and quality/security reviews found no issues.
Existing compiler/linker warnings remain. These local checks are not
Developer ID/notarization or manual native acceptance evidence.

Next: push the candidate PR, require its CI, merge with exact head match,
freeze the final main commit, and begin protected tagless Release validation.

The earlier local-only audit entries below are historical checkpoints:
PR #15 now supersedes their then-pending push/merge continuation.

## 2026-10-05 Settings-wide card spacing audit — locally verified

The user requested inspection and correction of the other Settings screens.
The chosen repair extends the previously approved 24pt horizontal / 20pt
vertical Claude card clearance to the shared shell, removing duplicated child
gutters while preserving internal row spacing and all behavior. The design and
one-task plan are `docs/superpowers/specs/2026-10-05-settings-card-spacing-audit-design.md`
and `docs/superpowers/plans/2026-10-05-settings-card-spacing-audit.md`.

The unchanged baseline `PATH=/Users/taejunoh/.cargo/bin:$PATH make test` exited 0
(`/tmp/needlbar-settings-spacing-baseline.log`): 673 Swift tests, Rust workspace,
1,379 vendor tests (1 ignored), and shell contracts passed. Existing linker and
Swift variable warnings remain. A first draft layout assertion incorrectly
included the external section title/gap; it was corrected before the fix.
The isolated production-used card surface RED now correctly shows 32pt total
horizontal / 0pt vertical clearance versus required 48pt / 40pt.

The shared production-used card shell now owns 24pt horizontal / 20pt vertical
gutters. Claude, Cursor and CPU/RAM/Disk/Network content no longer duplicate
outer padding; caption 6pt, separator-following 12pt and control minimum 54pt
remain. Export success/failure did not reproduce a spacing problem, so no extra
feedback gap was added. Page selection remains internal, with real bindings,
actions and timer ownership preserved.

Synthetic hosting produced 112 viewport captures (28 page/tab states at
960×720 and 760×560, in aqua and dark aqua), four contact sheets, and 29 focused
full-height/long/missing/export captures. Root inspected all four contact sheets
and representative full-resolution bodies, including lower Claude status-line
and billing cards, Codex/Cursor, system metrics, IP controls, long CPU/disk/
network labels, missing data, ordering lists and export feedback. Artifacts:
`/tmp/needlbar-settings-spacing-review/{baseline,final}/`. These are synthetic
production-view renders, not screenshots of the installed app; automated
geometry assertions do not independently prove every pixel is unclipped.

Independent specification and quality reviews passed after strengthening the
Claude total-clearance test's raw-content baseline and fully isolating the
render fixture's config/private store/helper/environment with cleanup. An
initial capture-background defect and unescaped filter-pipe invocation were
corrected before using their results. No live provider action or credential
read was requested. A temporary config path alone initially allowed recovery
to consult the real private status-line store; the final harness no longer
falls back to that store.

Final `PATH=/Users/taejunoh/.cargo/bin:$PATH make test` exited 0 on the final
isolated harness: 677 Swift tests, Rust workspace, 1,379 vendor tests (1 ignored),
and shell contracts passed. Log:
`/tmp/needlbar-settings-spacing-isolated-final-test.log`. Related GREEN was 63
tests / 7 suites; a separate strengthened Claude regression recheck passed
3 tests. `git diff --check` passed. Existing linker/Swift warnings remain;
the introduced unused-local warning was removed. Live interaction, VoiceOver
and native macOS 14 acceptance are not claimed.

Changes remain local on `codex/claude-connection-card-padding`; next is a
separate integration/deployment choice. The canonical installed app remains
v0.3.7 build 10. No install, push, merge, tag or release was performed. The
primary checkout's existing STATUS change and `.logs/` were preserved.

## 2026-10-05 Claude Settings connection-card padding — locally verified

The user approved 20pt vertical and total 24pt horizontal card clearance.
Only the Claude connection row changes: it adds 8pt horizontal padding to
the section's existing 16pt, 20pt vertical padding, and 6pt below its
explanatory caption. All quota/Fable metadata, action/state ownership,
authentication, collection, and unrelated card layouts remain unchanged.
The row/content split is internal and used by real SwiftUI hosting tests.
Design and plan are `docs/superpowers/specs/2026-10-05-claude-connection-card-padding-design.md`
and `docs/superpowers/plans/2026-10-05-claude-connection-card-padding.md`.

Focused layout RED/GREEN used `make swift-test
SWIFT_TEST_FILTER=ClaudeUsageConnectionRowLayoutTests`: before padding,
real hosted card clearance deltas were 0 instead of the required 16pt width
and 40pt height; after padding all three tests passed. Root visually inspected
synthetic fresh/light and last-known/dark cards. The minimum-window 491pt
card and a 390pt narrow card retain the full button and metadata. The separate
320pt stress render retains the existing button-title ellipsis limitation;
no supported-window redesign or live provider recovery is claimed.
Images are in `/tmp/needlbar-claude-connection-card-review/`, with RED/GREEN
logs `/tmp/needlbar-claude-connection-card-red.log` and
`/tmp/needlbar-claude-connection-card-green.log`.

Initial unchanged baseline `make test` failed in
`processRunnerSignalsOnlyTheDirectFixtureWhenItHasADescendant` with
`.readyTimedOut`; read-only diagnosis identified a fixture ready-file
publication race before production signaling. Its untouched focused rerun
passed. The two leaked, exact test-owned fixture PIDs were terminated; the
running installed Needlbar was not touched. Baseline and recheck logs are
`/tmp/needlbar-connection-card-baseline-test.log` and
`/tmp/needlbar-connection-card-baseline-timeout-recheck.log`.

Final `PATH=/Users/taejunoh/.cargo/bin:$PATH make test` exited 0:
673 Swift tests, Rust workspace, 1,379 vendor tests (1 ignored), and shell
contracts passed. Final log: `/tmp/needlbar-connection-card-final-test.log`.
`git diff --check` and independent scope/quality reviews passed. Existing
macOS 27-object/macOS 14 linker and Swift variable warnings remain. Geometry
tests protect aggregate clearance; individual-edge and caption-gap pixel
assertions are not added. Native macOS 14 acceptance remains unverified.

Changes are local on `codex/claude-connection-card-padding`. No push, merge,
release, user preference/authentication change, or installed-app replacement
was performed. Next: separately choose integration and local deployment.

## 2026-10-01 v0.3.7 remote distribution checkpoint

Public v0.3.7 verification is complete. The immutable tag still points to
frozen candidate G=`b63ecabf150490d07b38ffa5d39daab12f01b94d`; public ZIP and
sidecar asset IDs are `603492595` and `603492597`, and the verified ZIP SHA-256
is recorded below. The source documentation checkpoint is remotely published
on both `main` and `codex/v037-system-settings-release` at
`5263f92554eaebec65f54c09d24706282a327973`. Homebrew tap `main` is remotely
published at `49d847d5099d9ed714e18a600b402caada87c2c6`.

The Homebrew strict online audit remains unverified because the installed
Command Line Tools do not support macOS 27; no setting or security check was
bypassed. Native macOS 14 arm64 acceptance and the listed VoiceOver, contrast,
scroll, long-name, and query-failure checks remain pending. The canonical
installed Needlbar app was not replaced. Frozen G, the tag, and release assets
were not changed by the documentation publication.

## 2026-10-01 v0.3.7 public release

Tag: `v0.3.7`
Candidate commit: `b63ecabf150490d07b38ffa5d39daab12f01b94d`
Public release URL: <https://github.com/taejunoh/needlbar/releases/tag/v0.3.7>
Public ZIP SHA-256: `0dfd3365181a60fe5fd428020105c6c21d69bf72e4b1ba5d1885ebbde4660537`
Tagless validation run: [36850134338](https://github.com/taejunoh/needlbar/actions/runs/36850134338)
Tag-triggered validation/publication run: [36875103808](https://github.com/taejunoh/needlbar/actions/runs/36875103808)

Both validation runs succeeded at the exact candidate above. The public Release
contains exactly the ZIP and checksum sidecar. A fresh public download matched
the one-record, exact-filename sidecar and GitHub asset digest. Host and widget
identify as v0.3.7/build 10; host, helper, and widget are arm64 and signed by
Developer ID Application: Taejun Oh, team `3BMF4LM6TM`, with hardened runtime.
Strict deep code-signature verification, fixture/review-host exclusion, stapler
validation, Gatekeeper assessment, and smoke against that downloaded app passed.
The ZIP checksum and extracted app signature were rechecked after smoke; the
canonical installed app/process was preserved. Public verification evidence:
`/tmp/needlbar-v037-public.iOrTR3/verification.log` and `release.json`.

Native macOS 14 arm64 acceptance remains pending external evidence. Widget
Gallery/App Group, notification permission, actual VoiceOver, measured contrast,
scroll-gesture acceptance, full-window long-name injection, and native query
failure injection remain unverified as previously recorded. Public distribution
does not establish these interaction checks or provider compatibility guarantees.

Homebrew Cask update is published at
`49d847d5099d9ed714e18a600b402caada87c2c6`, changing only version and measured
public ZIP SHA. Ruby syntax and Homebrew style passed. Strict online audit
could not run because the installed CLT does not support macOS 27; no security,
privacy, or Gatekeeper setting was changed to bypass it.

Homebrew 7 rejected an absolute local Cask path, so the committed Cask was
cloned into the temporary `needlbar-verification/local` tap. Its actual install
into `/tmp/needlbar-v037-brew-install.xUmLyE` succeeded. Installed metadata
confirmed the immutable public URL/SHA, arm64, macOS 14, isolated appdir and
no zap; the app payload matched the fresh public bundle recursively and passed
signature, staple and Gatekeeper checks. The test app and receipt were removed
without zap. Normal untap failed while loading the temporary tap's unrelated
ClaudeBeat Cask, whose token matches an existing installed Cask. The exact
clean, owned temporary tap checkout was moved recoverably to
`/tmp/needlbar-v037-public.iOrTR3/removed-verification-tap`; it is absent from
`brew tap`. The existing ClaudeBeat receipt, actual taejunoh/tap checkout and
canonical running Needlbar PID 45384 remained intact.

Public contracts passed RED/GREEN with prepared wording, stale ZIP/sidecar,
stale install-source and wrong-SHA decoys; v0.3.6 historical records/notes and
decoys remain checked via an explicit historical distribution fixture.
Sequential `PATH=/Users/taejunoh/.cargo/bin:$PATH make test` exited 0: 670 Swift
tests, Rust workspace, 1,379 vendor tests (1 ignored), and shell contracts.
Logs: `/tmp/needlbar-v037-task2-red.log`, `/tmp/needlbar-v037-task2-green.log`,
`/tmp/needlbar-v037-task2-test.log`, `/tmp/needlbar-v037-tap-style.log`,
`/tmp/needlbar-v037-tap-audit.log`, and
`/tmp/needlbar-v037-public.iOrTR3/brew-verification.log`.
The existing macOS 27 Rust-object/macOS 14 linker and Swift variable warnings
remain. Remote verification confirms the documentation source at commit
`5263f92554eaebec65f54c09d24706282a327973` on both `main` and
`codex/v037-system-settings-release`, and tap commit
`49d847d5099d9ed714e18a600b402caada87c2c6` on tap `main`. The tag remains on
frozen G, independently of later documentation commits.

## 2026-10-01 v0.3.7 tag-triggered validation awaiting approval — prior checkpoint

Frozen candidate G=`b63ecabf150490d07b38ffa5d39daab12f01b94d` passed tagless
Release workflow-dispatch run
[36850134338](https://github.com/taejunoh/needlbar/actions/runs/36850134338)
with event `workflow_dispatch` and head SHA G. Its test, package, smoke,
signing, notarization, stapling, Gatekeeper, and validation-artifact steps all
succeeded. Publication was correctly skipped for the tagless event.

Annotated tag `v0.3.7` now points to G; remote tag object
`0278740c8725e9b32854c81f4bcbe1a5457aceb7` peels to G. Its distinct tag-push
run [36875103808](https://github.com/taejunoh/needlbar/actions/runs/36875103808)
has event `push`, branch `v0.3.7`, and head SHA G. The `validate` job is
waiting for protected `release` environment approval. No public release asset
has been verified or tapped; README download/install references and Homebrew
remain at v0.3.6, and no app installation has occurred. Public asset
verification and tap update remain pending.

## 2026-10-01 v0.3.7 tagless validation awaiting approval — prior checkpoint

Candidate PR #14 was merged after independent candidate reviews and successful
CI run [36847874615](https://github.com/taejunoh/needlbar/actions/runs/36847874615).
The frozen release candidate is G=`b63ecabf150490d07b38ffa5d39daab12f01b94d`;
its tree is identical to pre-merge candidate `6df275c9b6998c4a6d6d3ce9a2aafa4995cd5ed9`.
At this checkpoint, tagless Release workflow-dispatch run
[36850134338](https://github.com/taejunoh/needlbar/actions/runs/36850134338)
has event `workflow_dispatch` and head SHA G. Its `validate` job is waiting for
the protected `release` environment approval. This is a documentation-only
checkpoint after frozen G and does not advance or redefine that candidate.

At that point, no tag had been created. This checkpoint was documentation-only
and did not advance or redefine G.

## 2026-10-01 v0.3.7 SYSTEM Settings release candidate prepared

CPU #10, RAM #11, Disk #12, and Network #13 are merged into main, respectively
at `30ba00e`, `e7dde79`, `4fedc3c`, and `f73e58e`. The release plan is recorded
at `c974309`. Candidate branch `codex/v037-system-settings-release` prepares
host and widget version `0.3.7`, build `10`, and version-specific notes at
`docs/releases/v0.3.7.md`. Historical release notes and verification evidence
below are retained; earlier open-PR statements describe their recorded time.

The scope is the approved read-only CPU, RAM, Disk, and Network Settings cards,
with Dashboard-only independently opted-in Network IP rows. It reuses existing
snapshots and preserves provider authentication/quota refresh, collection
timers, privacy, macOS 14 arm64 packaging, identifiers, and signing boundaries.
Public download/install references and the Homebrew artifact remain v0.3.6.
No v0.3.7 publication, protected validation, tag, tap update, or installed-app
replacement is claimed. Native macOS 14 arm64 acceptance and the previously
recorded native interaction limitations remain pending external evidence.

Local Task 1 verification passed sequentially: notarization shell contracts,
`PATH=/Users/taejunoh/.cargo/bin:$PATH make test`, `make package`, `make smoke`,
and `git diff --check` each exited 0. The full suite passed 670 Swift tests,
the Rust workspace, 1,379 vendor tests (1 ignored), and all shell contracts.
Logs: `/tmp/needlbar-v037-task1-contracts.log`,
`/tmp/needlbar-v037-task1-test.log`, `/tmp/needlbar-v037-task1-package.log`, and
`/tmp/needlbar-v037-task1-smoke.log`. The packaged host/widget both read back
`0.3.7`/`10`. Packaging is local ad-hoc signing with a synthetic App Group;
it is not protected signing or public-artifact evidence. Existing macOS 27
Rust-object/macOS 14 linker and unused/nonmutated-variable warnings remain.

Next: complete the pending protected-environment approval for tag-triggered run
36875103808, then verify its public artifact and proceed with the distribution
gates in `docs/superpowers/plans/2026-10-01-v0.3.7-release.md`.

## 2026-10-01 Network Settings PR published

The user selected push and PR creation. Branch
`codex/network-settings-information` was pushed and PR
<https://github.com/taejunoh/needlbar/pull/13> was created and attached to this
chat. Its base is `codex/disk-settings-information` at `b138836`, isolating
Network changes from Disk #12, RAM #11 and CPU #10. Disk CI was SUCCESS when
checked; all three dependency PRs remain OPEN and unchanged. Merge CPU, RAM,
then Disk before retargeting Network to main and verifying the combined checks.
No merge, installation, release or worktree cleanup was performed.

Fresh pre-PR `make test` on `8276c75` exited 0 (`MAKE_TEST_EXIT=0`): 670 Swift
tests, Rust workspace, 1,379 vendor tests (1 ignored), all contracts. Log:
`/tmp/needlbar-network-settings-pre-pr-test.log`. Diff check passed; the tested
tree was clean. This publication record is documentation-only and does not
change the tested implementation. Local test success does not establish
Network remote CI completion. Next: PR review/CI and a separately authorized
integration or installation decision. The existing attached worktree remains.

## 2026-09-30 Network Settings information — implementation verified

The user approved speeds + reported interface list + opted-in IP display,
excluding cumulative traffic and per-interface speeds. Written design:
`docs/superpowers/specs/2026-09-30-network-settings-information-design.md`.
It preserves the existing all-interface rate semantics, adds only optional
name retention from the existing native set and service IP reconstruction,
and separates usable traffic timestamps from interface/address metadata.
IP rows are a narrow user-approved exception to phase-1 Settings restrictions:
Network Dashboard only, independently gated by current existing options,
immediately hidden on opt-out, never logged/exported or sent to providers.
No extra collector, lookup, timer, endpoint or permission is introduced.

Local `codex/network-settings-information` branches from Disk `b138836` in
the same attached worktree. CPU #10, RAM #11 and Disk #12 are unchanged
dependencies. Read-only UI/privacy and native semantic analyses informed the
spec. The user approved the written specification. Implementation plan:
`docs/superpowers/plans/2026-09-30-network-settings-information.md`.
Pre-implementation `make test` exited 0 (`MAKE_TEST_EXIT=0`), log:
`/tmp/needlbar-network-settings-baseline-test.log`. No push, installation or
release occurred in this implementation step.
Existing counter-width/wrap, empty-source-set, shared rate-boundary and stale
fallback limitations are recorded, not repaired. Core Task 1 committed at
`1144484`: compatible optional names, existing collector-set forwarding and
service preservation. Model/IP/conversion focused tests and full `make test`
exited 0; log `/tmp/needlbar-network-core-task1-test.log` (658 Swift tests,
1,379 vendor tests with 1 ignored, Rust workspace and contracts).
Independent spec and quality reviews approved without Critical/Important
findings. Native getifaddrs failures/interface changes are not injected.
Settings Task 2 committed at `da08144`: independent optional Download/Upload,
bounded reported names and validated numeric IP metadata, traffic-specific
successful dates, explicit Last known and render-time Dashboard-only IP gates.
Network 11, Settings Studio 34 across two suites, CPU 10, RAM 8 and Disk 9
focused tests passed. Full Task 2 `make test` exited 0; log
`/tmp/needlbar-network-settings-task2-test.log` (670 Swift tests).
Spec review found and repaired stale rate accessibility wording and an unused
review fixture. The guarded launcher now selects the populated inert Network
fixture while preserving CPU/RAM/Disk data. Spec re-review and cumulative
quality review approved without remaining Critical/Important findings.

Root inspected supplemental light 677px, dark 477px with 16 long names/IPv6,
and unavailable card PNGs under `/tmp/needlbar-network-settings-review`.
The isolated native review host displayed light 960×720 and dark 760×560
content windows. Both themes retained the Network card on all three tabs;
with both address flags on, Menu bar and Alerts displayed no addresses.
In the dark window, each IP flag was toggled independently: current flags
read back and only the matching address appeared/disappeared immediately
with the same inert snapshot. Both Network surface-visibility switches were
cycled on/off and the card retained rates/names. CPU/RAM/Disk showed their
own cards and no Network card. Alerts' unsupported-threshold text remained.
Native accessibility output included labeled rates, names and full test
addresses. Review windows closed and process exited 0 before final tests.
The final close returned an accessibility-tool error after the process exited;
this did not establish a missing user permission. Synthetic scroll commands
did not provide a changed scroll-offset read-back, so scroll-gesture acceptance
is not claimed. Full-window long-name injection, actual VoiceOver, measured
contrast, macOS 14 hardware and native query-failure injection are unverified;
long-name layout and stale/unavailable semantics have card-fixture/test evidence.
No real user IP was read/captured. Installed app, public releases and existing
PRs are unchanged. Root final `make test` on `da08144` exited 0 with explicit
`MAKE_TEST_EXIT=0`: 670 Swift tests, Rust workspace, 1,379 vendor tests
(1 ignored), brand/widget/package/notarization contracts. Log:
`/tmp/needlbar-network-settings-final-test.log`. `git diff --check` passed.
Next: user integration choice — local merge into the Disk branch, push with
stacked PR based on Disk, or retain this local branch. No push, PR, merge,
installation or release is authorized yet.

## 2026-09-30 Disk Settings PR published

The user chose push and PR creation. Branch
`codex/disk-settings-information` was pushed and PR
<https://github.com/taejunoh/needlbar/pull/12> was created and attached to this
chat. Its base is `codex/ram-settings-information`, isolating Disk changes
from RAM #11 and CPU #10. Merge CPU, then RAM before retargeting Disk to main
and verifying combined checks. Those prerequisite PRs are unchanged.
No merge, installation or release was performed; the worktree is retained.

Fresh pre-PR `make test` on `ef38fac` exited 0 (`MAKE_TEST_EXIT=0`):
656 Swift tests, Rust workspace, 1,379 vendor tests (1 ignored), all contracts.
Log: `/tmp/needlbar-disk-settings-pre-pr-test.log`. Local test success does
not establish remote CI completion. Next: PR review/CI and a separately
authorized integration choice.

## 2026-09-30 Disk Settings information — implementation verified

The user selected approach 1: system-volume capacity plus backing-device
read/write activity, following CPU and RAM's read-only information cards.
Written design: `docs/superpowers/specs/2026-09-30-disk-settings-information-design.md`.
It reuses the existing root-volume URL resource read and IORegistry counters;
only optional actual Total retention and bounded capacity normalization are
added. It distinguishes volume capacity from physical SSD size, backing
device I/O from volume-only I/O, real zero from missing/clamped values, and
successful sample dates from failed attempts. No SMART, lifetime, external
selection, extra collector/timer/permissions, or provider changes are included.

Local branch `codex/disk-settings-information` starts at RAM head `7546602`
in the existing attached worktree. CPU PR #10 and RAM PR #11,
installed v0.3.6, and public releases are unchanged. No push, merge,
release, installation or new persistent app bundle was performed.
The user approved the written spec. Implementation plan:
`docs/superpowers/plans/2026-09-30-disk-settings-information.md`.
Pre-implementation `make test` exited 0; log:
`/tmp/needlbar-disk-settings-baseline-test.log`. Core Task 1 committed at
`3016a75`: actual optional Total, pure bounded signed-capacity builder,
collector forwarding without clamping, full stale record retention tests.
Focused Builder/model/conversion/service tests passed. Confirmed full
`make test` exited 0 in `/tmp/needlbar-disk-core-task1-test-confirmed.log`
(`MAKE_TEST_EXIT=0`): 646 Swift tests, Rust workspace, 1,379 vendor tests
(1 ignored), all contracts. First run's shell exit was not retained, so only
the explicit-marker repeat is claimed. Independent spec and quality reviews
approved Task 1; native query failure injection remains unverified.
Settings Task 2 committed at `b33d033`: cyan Used/Available capacity card,
actual Total, independently optional blue Read/orange Write, full successful
sample date/time, explicit Last known, and truthful unavailable states.
The card appears only on Disk above controls on all three tabs and uses the
existing snapshot stream. No extra collector, timer, cache or provider access.
Focused Disk 9, Settings Studio 33, CPU 10 and RAM 8 tests passed. All Swift
tests passed 656/656 (`SWIFT_TEST_EXIT=0`), and full Task 2 `make test` exited 0
in `/tmp/needlbar-disk-settings-task2-test.log` (`MAKE_TEST_EXIT=0`).
Independent Task 2 spec review and cumulative quality review approved with no
outstanding Critical/Important findings.

Root inspected attached native card PNGs at 677px light and 477px dark,
including long-name wrapping, stale and unavailable states, under
`/tmp/needlbar-disk-settings-review`. Then the existing opt-in Settings review
executable displayed inert fixtures with isolated defaults in light 960×720
and dark minimum 760×560 content windows. Disk card retained its values on
Menu bar, Dashboard and Alerts; both visibility toggles were cycled on/off,
and their read-back values plus unchanged card confirmed retention. Alerts'
unsupported-threshold explanation remained. CPU and RAM showed their own
cards and no Disk card. Review windows were closed; process exited 0 before
final tests. The last close action reported a tool accessibility error after
the process had exited, not an unresolved permission prerequisite.

Orca's accessibility tree exposed Disk's volume name, percent, date and scope
help but not individual byte/rate values. Source labels/values were reviewed;
actual VoiceOver, Increase Contrast, quantitative contrast and macOS 14
hardware execution remain unverified. Pure builder tests do not inject native
URL/IORegistry failures. Existing macOS 27 Rust-link warnings remain; target
stays macOS 14. No live collection or installed-app verification is claimed.
Root final full `source /Users/taejunoh/.cargo/env && make test` on the
committed implementation tree exited 0 (`MAKE_TEST_EXIT=0`). Log:
`/tmp/needlbar-disk-settings-final-test.log`. It passed 656 Swift tests, the
Rust workspace, 1,379 vendor tests (1 ignored), and all public bridge, brand,
widget, package and notarization contracts. `git diff --check` passed.
Next: user's integration choice against `codex/ram-settings-information`.
Do not silently merge CPU/RAM prerequisites or retarget their open PRs.

Read-only design analysis also noted existing shared transfer-rate rounding
and fallback stale-date limitations. These are not newly caused or repaired
by this documentation. Disk presentation will guard data-less stale dates;
broader counter conversion/identity and service changes remain out of scope.

## 2026-09-30 RAM Settings PR published

The user chose push and PR creation. RAM branch
`codex/ram-settings-information` was pushed and PR
<https://github.com/taejunoh/needlbar/pull/11> was created and attached to this
chat. Its base is `codex/cpu-settings-information`, isolating RAM changes from
the still-open CPU PR #10. Merge CPU #10 first, then retarget RAM #11 to main
and verify the combined checks before considering a merge. No merge,
installation, or release was performed. The worktree is retained for review.

Fresh pre-PR `make test` on `6556945` exited 0 (`MAKE_TEST_EXIT=0`), again
covering 641 Swift tests, the Rust workspace, 1,379 vendor tests (1 ignored),
and all contracts. Log: `/tmp/needlbar-ram-settings-pre-pr-test.log`.
Next continuation is PR review/CI and a separately authorized integration
choice; local verification does not establish remote CI completion.

## 2026-09-30 RAM Settings information — implementation verified

The user approved the recommended RAM summary, including compressed and
Wired fields already available in the existing VM statistics read, and
excluding per-app/process memory. The written spec is
`docs/superpowers/specs/2026-09-30-ram-settings-information-design.md`.
It preserves aggregate memory semantics and distinguishes pressure from
usage percentage, overlapping categories from additive slices, and physical
capacity from dynamic availability. The written spec was approved. The
test-first implementation plan is
`docs/superpowers/plans/2026-09-30-ram-settings-information.md`.
Core Task 1 is committed at `c1f9476`: optional physical Total, Compressed,
and Wired fields; a pure bounded builder reusing the original aggregate
conversion; and memory-only native wiring preserving Total on dynamic
failures. Focused suites passed 7/6/8/7 tests and full `make test` exited 0
in `/tmp/needlbar-ram-core-task1-test-confirmed.log` (`MAKE_TEST_EXIT=0`).
Independent spec and quality reviews approved Task 1. Native Mach/page-size
failure injection remains unverified; pure builder tests cover those fallback
inputs. Quality review's nonblocking request to distinguish success/failure
times in the existing stale-memory test is assigned to Task 2.
Settings Task 2 is committed at `94a2d86`. The RAM page now shows a compact
purple Used/Available capacity bar, independently known Total, Compressed,
Wired, Swap, OS pressure, and full successful sample date/time above existing
controls on all three tabs. Missing availability or unusable activity clears
dynamic values without erasing known Total. Stale values are explicitly Last
known; zero, unknown, inconsistent capacity, and arithmetic overflow remain
distinct. No extra collector, timer, cache, process scan, or provider request
was introduced. Task 1's stale-test clock follow-up is now resolved.

Task 2 RED reproduced missing presentation/view symbols before implementation.
Final focused verification passed RAM 8/8, RAM plus Settings Studio 72/72,
service 1/1, system-surface 5/5, and dashboard 43/43 tests. One initial combined
filter command failed from shell pipe interpretation, not product behavior;
corrected commands and the full Swift run covered the intended tests. Full
Task 2 `make test` exited 0 in `/tmp/needlbar-ram-settings-task2-test.log`.
Two subsequent test-only assertions were strengthened and RAM 8/8 reran green.
Independent Task 2 spec review and cumulative Core/Settings quality review
approved the implementation with no outstanding findings.

Parent final `source /Users/taejunoh/.cargo/env && make test` on the committed
implementation tree exited 0 (`MAKE_TEST_EXIT=0`). It passed the Rust workspace,
1,379 vendor tests (1 ignored), 641 Swift tests including widget projection,
and bridge, brand, widget, package, and notarization contracts. Full log:
`/tmp/needlbar-ram-settings-final-test.log`. `git diff --check` passed.

Native checks used only the existing guarded Settings review executable with
isolated defaults and inert fixtures, not the installed app. Light 960×720
and dark minimum 760×560 content windows displayed the RAM card without
clipping on Menu bar, Dashboard, and Alerts. Disabling both visibility toggles
kept RAM information intact; the Alerts unsupported-threshold copy remained.
CPU still showed its correct card and no RAM card. Attached native card PNGs
at 677px light and 477px dark, including stale Critical and unavailable states,
were inspected in `/tmp/needlbar-ram-settings-review`. Native ProgressView tint
initially rendered gray; the final compact bar renders purple as approved.
The review windows were closed and their process exited 0 before final tests.

Orca's accessibility tree exposed the RAM container's percentage, pressure,
date, and help but did not expose individual byte values. Those explicit
labels/values were statically reviewed; neither a VoiceOver pass nor a proven
tool-flattening explanation is claimed. Actual VoiceOver, Increase Contrast,
quantitative contrast, and macOS 14 hardware execution remain unverified.
Pure builder fallback tests do not inject real Mach failures. Existing local
macOS 27 Rust-link warnings remain; the deployment target is still macOS 14.
Next is the user's integration choice. No push, merge, release, installation,
or new persistent app bundle was performed by this RAM task.

Branch `codex/ram-settings-information` reuses the current worktree from CPU
commit `524e05c`. CPU work was pushed separately in
<https://github.com/taejunoh/needlbar/pull/10> against main; this new RAM work
does not alter that PR. RAM Core and Settings changes exist only on this
branch; the installed v0.3.6 app and public release are unchanged. CPU PR #10
must remain an explicit dependency when choosing RAM integration.

Initial pre-implementation `make test` exited 2 with one existing
`cancelledWaiterDoesNotCancelSharedAnalyticsTask` issue. The focused Analytics
suite subsequently passed 3/3. Read-only diagnosis identified missing overlap
synchronization in that existing test as a plausible ordering race; the failed
execution's exact schedule was not recorded. No unrelated fix was made.
The initial log is `/tmp/needlbar-ram-settings-baseline-test.log`; the full
baseline repeat exited 0 before RAM production edits began. Its log is
`/tmp/needlbar-ram-settings-baseline-repeat-test.log`. The initial failure
remains a pre-existing test-stability limitation, not a repaired defect.

## 2026-09-30 CPU Settings information — implementation verified

Branch `codex/cpu-settings-information` implements the approved CPU-only spec
and plan in `docs/superpowers/specs/2026-09-30-cpu-settings-information-design.md`
and `docs/superpowers/plans/2026-09-30-cpu-settings-information.md`.
CPU Settings now shows detected chip name, independently validated physical
and logical counts and native core groups, total Usage/Idle, per-core activity,
and successful sample date/time above the existing controls on all three tabs.
Warmup, unavailable, and Last known are distinct; unavailable or missing
availability clears orphan activity values without hiding known hardware.
Metadata discovery is bounded and cached once per collector lifetime. The
existing update stream and one-second collection loop are reused; there are
no new timers, collectors, provider requests, or authentication changes.

Core implementation is at `8d0302d` with additional fixture coverage at
`d0bc13d`; Settings implementation is at `32c46c5`, with review fixes at
`e99299b`. Test-first work reproduced missing hardware/presentation behavior
before implementation. A later cross-day stale-render regression failed
before the date fix and passed after it; missing availability/state transitions
and long group names also have focused coverage. Independent spec and quality
reviews approved the implementation after those fixes.

Final `source /Users/taejunoh/.cargo/env && make test` exited 0 on the final
implementation tree. It passed the Rust workspace, 1,379 vendor tests
(1 ignored), 624 Swift tests, and public bridge, brand, widget, package, and
notarization contracts. Full output: `/tmp/needlbar-cpu-settings-final-test.log`.
`git diff --check` passed. Focused Swift verification used `make swift-test`
to supply the fixture bridge; direct `swift test` against a restored production
archive cannot link the test-only ABI and is not a feature failure.

Native visual checks used the existing opt-in Settings review executable with
isolated defaults and inert deterministic CPU/provider fixtures, not the
installed app. Light 960×720 and dark 760×560 windows displayed the CPU card
without clipping. The dark window retained the card across Menu bar,
Dashboard, and Alerts tabs and after visibility was disabled; RAM did not
show the CPU card. Updated 677px light and 477px dark card captures, including
wrapped long groups, were inspected under `/tmp/needlbar-cpu-settings-review`.
Initial detached bitmap captures were invalid; attaching a real native window
corrected the test-only rendering helper without changing production layout.

Actual VoiceOver reading of individual core labels, Increase Contrast,
quantitative contrast, and macOS 14 hardware execution remain unverified.
Existing per-core accessibility labels were statically reviewed; the native
inspection tool did not expose them, so runtime accessibility is not claimed.
The deployment target remains macOS 14. The installed v0.3.6 app and public
release are unchanged; no new app bundle was installed. Next continuation:
choose branch integration, then separately authorize packaged installation or
release work. Other SYSTEM pages remain outside this step.

## 2026-09-29 v0.3.6 public release

Tag: `v0.3.6`
Candidate commit: `53db9d628ef12636e277d03b97e7652831032c3c`
Public release URL: <https://github.com/taejunoh/needlbar/releases/tag/v0.3.6>
Public ZIP SHA-256: `e9fa5255918043622e0e4f386a0cceda9a4eb523bf10ac3b6b6f7120a949df79`
Tagless validation run: [36633733896](https://github.com/taejunoh/needlbar/actions/runs/36633733896)
Tag-triggered validation/publication run: [36636138147](https://github.com/taejunoh/needlbar/actions/runs/36636138147)
Homebrew tap commit: `39048d4179cbc57427ba30aa349e7e98d4befdb8`

Both validation runs succeeded at the exact candidate above. A fresh public
Apple Silicon ZIP and checksum sidecar matched the SHA-256 above and the GitHub
asset digest. Host and widget identify as v0.3.6/build 9; host, helper, and
widget are arm64 and signed by Developer ID team `3BMF4LM6TM`. Strict deep
signature verification, stapler validation, and Gatekeeper assessment passed.
The public app was installed at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app`; its host
executable SHA-256 `15d0635f042cc96dc85ad1b142557672fc7929a623331acd99ac3e941e49a62f`
matched the fresh public ZIP payload. One canonical process (PID 13893) was
observed. Independent static checks confirmed arm64 architecture, expected
bundle/team/App Group identity, hardened runtime, fixture exclusion, stapling,
and Gatekeeper acceptance. The prior v0.3.5/build 8 app was preserved at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/pre-v036-public-run-36636138147/Needlbar.app`
and its host executable hash was confirmed as
`82d26b01bb98ee6d2c6adcc1aab4517b7ec7720b837451274ebcd24dfdbbf631`.

The Homebrew Cask was updated at tap commit
`39048d4179cbc57427ba30aa349e7e98d4befdb8` to v0.3.6 and the public ZIP hash.
Ruby syntax, style, and fetch checks passed. Online Homebrew audit remains
unverified because the installed Command Line Tools do not support macOS 27.

The public README and current/historical release contracts passed focused
notarization tests and the full `source /Users/taejunoh/.cargo/env && make test`
run (exit 0; captured output: `/tmp/needlbar-v036-public-docs-make-test.log`).
Independent review passed.

Native macOS 14 Gallery, entitlement, and notification-permission acceptance
remain pending; public artifact and local installation verification do not
establish those checks.

## 2026-09-29 installed local compact Claude candidate

Commit `10ee0eb` was packaged and installed locally with the same Developer ID
identity, team, designated requirement, and App Group entitlement as the prior
installed app. `NEEDLBAR_TEAM_ID=3BMF4LM6TM`,
`NEEDLBAR_APP_GROUP_IDENTIFIER=3BMF4LM6TM.com.taejunoh.needlbar`, and the
matching `Developer ID Application: Taejun Oh (3BMF4LM6TM)` identity were used.
`make package` and `make smoke` both exited 0. The candidate passed deep/strict
signature verification and fixture exclusion checks before installation.

The exact prior app was preserved at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/compact-claude-20260929-164957/Needlbar.app`.
At this checkpoint, the local candidate was version 0.3.5/build 8, with host executable SHA-256
`82d26b01bb98ee6d2c6adcc1aab4517b7ec7720b837451274ebcd24dfdbbf631`.
After replacement, deep/strict signature verification passed and one runtime
process (PID 7872) was observed at the canonical `latest/Needlbar.app` path.
Native visual acceptance of the compact Overview is still pending: the
available native computer-control surface cannot inspect menu bar content,
menus, or dialogs. No settings, authentication, cache, or account data was
read or changed. This records the local installed candidate at that historical
checkpoint; it was superseded by the verified v0.3.6 public installation above.
No release, tag, push, PR, or Homebrew change had occurred at that checkpoint.

## 2026-09-29 Claude compact overview dashboard

The Overview now presents Claude quota in a compact row: the current remaining
value when fresh, or the retained percentage with an explicit `Last known`
label when the current quota is unavailable. Fable remains a separate row and
keeps its own stale/authentication/error indication. Source, failure reason,
observation time, unavailable state, reset verification, and Fable's separate
observation time are in a default-collapsed `Quota details` disclosure. The
disclosure uses the shared dashboard layout state so height remeasurement
preserves its expansion and the existing screen-height clamp.

The configured Claude API balance action and Claude usage action remain
available; action failures stay visible. Usage/quota selection, refresh,
credential access, provider freshness, and all non-Claude row presentations
are unchanged.

Verification: `source /Users/taejunoh/.cargo/env && make test` exited 0. It
passed the Rust workspace, 1,379 vendor tests (1 ignored), 601 Swift tests
across 22 suites, and bridge, brand, widget, package, and notarization
contracts. Captured full-suite output is `/tmp/needlbar-claude-compact-make-test.log`.
The focused
`make swift-test SWIFT_TEST_FILTER=SystemDashboardPopoverTests` passed all 43
tests, including retained headline semantics, fresh local Claude data with an
independent Fable error, and collapsed/expanded remeasurement. The explicit
opt-in `NEEDLBAR_CAPTURE_CLAUDE_COMPACT_FIXTURES=1` capture produced sanitized
312 px wide collapsed (221 px high) and expanded (317 px high) fixture images
under the system temporary directory; both were inspected. `git diff --check`
passed. Independent spec-compliance and code-quality reviews approved the
change after preserving Fable's independent status alongside `Last known`.
This is local presentation verification only; CI and native account acceptance
remain unverified. The installed app and public release are unchanged. Next
continuation: integrate the verified compact presentation branch and perform
packaged native acceptance before updating the installed app or a release.

## 2026-09-28 v0.3.5 public release

The approved v0.3.5 tag dereferences to release source commit
`907db37fb6b0b291bd5c90d2a96e3be57d509354`. GitHub Release/publish run
[36491912963](https://github.com/taejunoh/needlbar/actions/runs/36491912963)
succeeded, and the public release is
<https://github.com/taejunoh/needlbar/releases/tag/v0.3.5>. The published
Apple Silicon ZIP SHA-256 is
`0e39f6d5c7587369b549be316ef8ca703cacf7d0a77d4206bdaaf0f0c85ab992`.

The release is now public; the earlier candidate, CI, and acceptance entries
below are historical records of the state at their respective checkpoints.

## 2026-09-28 numeric fallback and visual acceptance

PR #7 is green at `43ec8ca` (CI run `36453608287`). The installed local
v0.3.5/build 8 Developer ID candidate was tested while the direct quota path
was blocked by HTTPS connectivity. Needlbar showed Claude at 64% remaining,
reported by Claude Code; a genuine Claude CLI `/usage` observation and the
validated private record agreed on five-hour usage of 100% and seven-day
usage of 36%. Fable remained direct-only.

After disconnect, the settings file matched its private backup byte-for-byte
and remained mode 0644; the quota cache was removed and the normal installed
app was restored. The fresh `make test` at `43ec8ca` exited 0; testing was on
the exact PR candidate SHA.

Visual acceptance was attempted on September 28 with the original bridge-off
command in both the isolated worktree and trusted main repository. No custom
status line was visible in the actual Claude Code UI, even though one
explicitly approved small model prompt returned `OK` in the worktree. Visual
compatibility is therefore unverified; PR #7 has not been merged and no tag or
release was made. A `/statusline` diagnostic unintentionally opened Claude's
setup agent; it was immediately canceled with Exit and stop-tasks. The settings
hash still matched backup `a0076cea67a2cbfc240bde286231f1e6a75fbada2b855cf09fec731b83c9fe25`,
with no configuration change. No private command or payload was retained.

## Claude Code status-line quota bridge candidate — 2026-09-25

Written design for a reversible, opt-in Claude Code status-line bridge is at
`docs/superpowers/specs/2026-09-25-claude-statusline-quota-bridge-design.md`.
It proposes reading provider-emitted five-hour and seven-day quota fields
without Needlbar acquiring or rotating credentials, while preserving the
user's existing status-line command. Fable remains an independent direct-source
value and cannot be inferred from status-line data. The document explicitly
distinguishes local receipt time from a provider fetch and records the retained
direct token-reading path as an unresolved provider-policy concern.

The user approved the written design. Implementation plan:
`docs/superpowers/plans/2026-09-25-claude-statusline-quota-bridge.md`.
The isolated worktree baseline `PATH=/Users/taejunoh/.cargo/bin:$PATH make test`
exited 0 before implementation. Tasks 1–5 implement the parser, private
generation-fenced record, reversible opt-in settings edit, separate Core
state, and source/freshness presentation. Task 6 now packages the arm64
status-line helper inside the app and signs it before the host. An explicit
connection installs an atomic mode-0700 copy at a stable private path; app
startup refreshes that copy only when the active settings entry still belongs
to Needlbar, without editing Claude Code settings.

Task 6 verification: synthetic package and notarization contracts passed;
`make package` built a local ad-hoc signed arm64 app and ZIP; `make smoke`
passed with Claude configuration access disabled for that run. The extracted
local ZIP's helper reports arm64 and passed independent strict signature
verification; the extracted app passed deep/strict verification. The final
`PATH=/Users/taejunoh/.cargo/bin:$PATH make test` exited 0, including
Rust/vendor, Swift, package, and notarization contract tests. This is local
packaging evidence, not Developer ID notarization or live quota acceptance.

Whole-branch review then found and corrected a disconnect/read ordering race:
an old asynchronous cache read could otherwise restore a disconnected quota.
The final active-generation check and snapshot mutation now run together on
one actor; disconnect reconciliation also runs if settings restoration fails.
Deterministic disconnect/reconnect and missing-cache regressions passed, and
`PATH=/Users/taejunoh/.cargo/bin:$PATH make test` was rerun at `c21339e`
with exit 0. Independent whole-branch code review is clean.

Native preflight exposed one additional settings transaction defect: replacing
an existing `settings.json` changed its POSIX mode from 0644 to 0600. A
synthetic connect/disconnect test reproduced the change before the fix. The
transaction now keeps the temporary file private while writing, then restores
the existing file mode before atomic replacement; a newly created file still
uses 0600. All 20 focused connection-manager tests, the full
`PATH=/Users/taejunoh/.cargo/bin:$PATH make test`, `make package`, `make smoke`,
strict/deep app signature verification, and `git diff --check` passed after
this correction. The package remains local and ad-hoc signed.

An earlier native acceptance on 2026-09-26 used the user's explicit opt-in and
the isolated diagnostic app, without replacing the installed app. Settings
changed from Disconnected to Waiting for Claude Code data. A genuine Claude
Code response produced a private validated record with 4% five-hour and 26%
seven-day usage; Claude Code's `/usage` display independently showed those
figures and reset windows at that observation. No original command or raw
status-line payload was printed or saved as evidence. Reselecting the Claude
Settings pane displayed Reported by Claude Code with the local receipt time.
The initially visible Waiting state did not update during that observation.

During this check the direct quota path also recovered, so Settings selected
its newer direct reading (73% headline remaining, Fable 98% remaining), not
the status-line fallback. Actual fallback selection in a native popover and
visual compatibility of the original status line remain unverified. The
bridge was disconnected through Settings; `cmp` confirmed byte-identical
restoration of the original settings file, its mode remained 0644, and the
quota cache was removed. Both diagnostic Claude CLI sessions and the temporary
Needlbar process were stopped; only the original installed app remains running.
No app replacement, push, public release, or restored unattended refresh is
claimed. Fable remains direct-only, and the pre-existing credential path
retains its separate provider-policy concern. README now describes the
demonstrated status-line source and the unverified in-place refresh and visual
compatibility limits. CI for this branch is unverified.

2026-09-26 follow-up: The Developer ID `latest` app and bundled helper were
verified with strict signature/hash checks; one canonical process (PID 93951)
was running. With explicit opt-in approved, Claude Settings changed from
Disconnected to Waiting. A genuine status-line response produced a validated
record with 8% five-hour and 28% seven-day usage, received at 3:44 PM. Returning
to the Claude Settings pane immediately showed `Reported by Claude Code` with
that receipt time. The same pane remained at Waiting after 17 seconds and again
after more than three minutes, so automatic in-place refresh is not established.

A later Claude Code `/usage` check showed 9% five-hour, 28% seven-day, and 2%
Fable usage. Because that check happened later, it is not an exact point-in-time
comparison with the 3:44 PM sample. Fable remains direct-only; the status-line
sample provides no Fable data. The UI was disconnected afterward; `cmp`
confirmed byte-identical settings restoration with mode 0644, the quota cache
was absent, and both diagnostic CLI sessions were stopped. The installed app
was left running; no replacement occurred. The existing status-line's visible
output and status-line fallback selection during a direct quota failure remain
unverified.

The Settings timer publisher is now retained as view state so ordinary view
recomputation does not create a replacement publisher. A native refresh check
after this correction is still pending; the earlier CUA observation predates
the correction. An earlier full test run also failed while a native harness
edit was in flight. The final `PATH=/Users/taejunoh/.cargo/bin:$PATH make test`
on the current candidate exited 0: Rust workspace (1,379 passed, 1 ignored),
vendor tests, 596 Swift tests across 21 suites, package/widget/brand contracts,
and the v0.3.5 notarization/release metadata contracts passed. The focused
`make notarize-test` also passed. Private full-suite log:
`/tmp/needlbar-v035-full.xeaShB/make-test.log`. No push or public release has
occurred. The 2026-09-28 Settings observation below verifies in-place refresh
after the timer correction. The original status-line's visible output and
status-line fallback selection during a direct quota failure remain
unverified. Fable remains direct-only.
Release metadata is prepared as v0.3.5/build 8; publication remains gated on
the pending native acceptance checks.

2026-09-26 signed-candidate launch: The v0.3.5/build 8 Developer ID-signed
candidate is installed at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app`; the
previous app is preserved at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/local-developer-id.2kdGoQ/Needlbar.app`.
The installed host SHA-256 is
`9b349155ba6d559adb2c00ed2d9225a6259639170085d40bf37faec28377ef5c`; the
bundled helper SHA-256 is
`f3bee66ffd72998da3705151c21c41a1f7b0ebe3648d9aee332619a6ee88911b`.
CUA launched Needlbar and `pgrep` found one process (PID 24911), but no Settings
window was opened: `cua.getApp` timed out with `-10005` while the app remained
running. That check did not establish a post-fix native timer result; the later
acceptance observation is recorded below. No public notarized release, commit,
or push occurred.

2026-09-28 native Settings acceptance: With the installed v0.3.5/build 8
Developer ID-signed candidate (PID 24911), Claude Settings initially showed
the bridge off. After explicit opt-in, and without a new model request, Claude
Code startup and `/usage` emitted a genuine validated schema-1 cache record:
6% five-hour usage (reset epoch 812301000) and 34% seven-day usage (reset epoch
812541600), received at 11:05 AM ET (epoch 812300721.697509). The Claude pane
remained selected and changed from Waiting to `Reported by Claude Code`
without reselection. This verifies the Settings in-place refresh after the
timer correction.

The separate direct source was unavailable at that time and still showed its
September 26 last-known values (68% Claude remaining and 98% Fable remaining).
This does not verify status-line fallback selection or numeric popover
presentation. Fable remains direct-only. The bridge was explicitly turned
off; `cmp` confirmed the settings file matched its private backup byte-for-byte
and remained mode 0644, the quota cache was absent, and diagnostic Claude CLI
PID 54196 had exited. No raw status-line payload or user command was retained.
This is local signed-candidate acceptance, not a public notarized release;
CI and official release remain pending. No commit or push occurred.

2026-09-28 PR #7 validation follow-up: Branch `codex/claude-statusline-hybrid`
was pushed at `2c4f963`; CI run `36441779704` failed during Swift 6.0.3 / Xcode
16.2 compilation at `StatusLineCommandRunner.swift:147` because the
`shell.path` method reference was ambiguous. Rust, vendor, and lint checks
passed, but the Swift suite was not reached. The runner call site now uses an
explicit `String` binding for the shell path, reused for argv and process
launch; the local target build passed. A focused synthetic fallback integration
test also passed, exercising the real coordinator/store cache import when the
direct source fails (headline Claude remaining 66%, Fable 98%, last-known
values). This verifies the integration path in the test, not native status-line
selection or numeric popover presentation. The direct source later recovered
to a fresh 65% Claude remaining in Settings, so the earlier direct-source error
alone does not establish fallback behavior. PR CI re-run, merge, and official
release remain pending.

2026-09-28 CI run `36445139335` hit a second Swift 6.0.3 compile error at
`StatusLineCommandRunner.swift:148`: `[shellPath, "-c", command].map` inferred
pointer elements. This is the same type-inference issue; the supported next
fix is to declare `argumentStrings: [String]` before mapping, consistent with
the working `environmentStrings` pattern. That fix allowed compilation to
complete on CI run `36447582840`, but its Swift harness timed out while FIFO
and runner-disconnect tests waited on work submitted to the shared global
queue. The timeout paths then removed fixture paths and closed handles while
workers or the child process could still be pending, causing an uncaught
`NSFileHandleOperationException`.

The harness-only repair in `StatusLinePrivateStoreTests.swift` and
`StatusLineCommandRunnerTests.swift` uses dedicated threads, keeps finite
failure bounds, and avoids fixture cleanup until workers and children finish.
The local `PATH=/Users/taejunoh/.cargo/bin:$PATH make test` now exits 0 across
Rust/vendor, Swift (including all 35 Claude status-line tests), and package
contract checks; `git diff --check` also passes.

2026-09-28 CI run `36450774927` passed in 21m46s, including Swift, package,
smoke, and artifact jobs. PR #7 remains open and CLEAN at `e836fc3`; no merge
or release has occurred. Remaining release gates are native numeric fallback
presentation during an actual direct-quota failure and visual compatibility
with the original Claude Code status-line output, neither of which is verified.
The next continuation is completing those native acceptance checks before
considering merge or release.

## v0.3.4 Public Release Record — 2026-09-22/23

PR #5 passed CI run `35801922708` and merged as
`49b53a697f2e4390462fddc2a045fd8f024f544a`. Protected tagless Release
validation `35802972250` and tag-triggered Release/publish `35804287520`
both succeeded at that exact commit. Annotated tag `v0.3.4` dereferences to
the same SHA; the public release is
<https://github.com/taejunoh/needlbar/releases/tag/v0.3.4>.

The downloaded public ZIP and its checksum sidecar agree on SHA-256
`1d5846bde7c256fb7f5673aec194ba6f29dfea63fb5cb5018a3f4027e49ddf29`.
ZIP integrity passed. The extracted host and widget report version/build
0.3.4/7. The host is arm64 with macOS 14.0 minimum, Developer ID team
`3BMF4LM6TM`, hardened runtime, valid strict/deep signatures, stapled
notarization ticket, and Gatekeeper acceptance. Public verification evidence
was collected under
`/var/folders/9d/mc7wd6fd443cxj3ypgtz4x1m0000gn/T/needlbar-v034-public.XXXXXX.NyV4VpvIyX`.
The Homebrew Cask was pushed at tap commit `585cb01` with the measured public
ZIP hash. Ruby syntax and `brew style` passed. No local app reinstall or new
native UI acceptance was performed for the public artifact.

The next continuation is documentation integration (README and this status
record), then optional user-requested public-app installation/visual check.
Documentation PR #6 first CI run `35806230674` exposed a scheduling-dependent
Swift test: its quota-error assertion polled 100 yields after repository call
start, without waiting for store application. The test now waits for the
existing post-application completion callback before asserting. The focused
test and full `PATH=/Users/taejunoh/.cargo/bin:$PATH make test` now pass
locally; PR CI re-verification remains required.

## v0.3.4 release candidate — 2026-09-22

The Claude quota display recovery and status-consistency changes are prepared
for an official v0.3.4 release. The local diagnostic app demonstrated a fresh
backend success and a user-provided popover screenshot showed the quota values;
this is one observed startup, not a guarantee of future refreshes. The release
source removes temporary lifecycle notices, retains only allowlisted failure
origin/timestamp diagnostics, and includes the `oauth`/legacy `oAuth` bridge
compatibility fix. Rust test-state isolation and credential-file error
classification were corrected during release verification.

Version/build metadata is 0.3.4/7 for the host and widget. Release notes and
release workflow point to `docs/releases/v0.3.4.md`. The final candidate tree
passed `PATH=/Users/taejunoh/.cargo/bin:$PATH make test` twice; the most recent
run exited 0 after the release-note correction. `git diff --check` passed.
PR #5 CI first passed the Rust workspace and vendored tests, then failed at
Clippy on one needless explicit lifetime in the diagnostics helper. The
lifetime was elided without changing behavior; local
`cargo clippy --workspace --all-targets --all-features -- -D warnings` now
exits 0. PR CI must rerun on the correction before merge.
No v0.3.4 public artifact, tag, Homebrew update, or public reinstall exists
yet. The next continuation is PR/CI, merge, protected release validation,
tag-triggered publishing, and public artifact verification before updating
Homebrew. The currently installed local app remains a diagnostic 0.3.3 build.

## Claude quota startup observation — 2026-09-22

The installed diagnostic app's ordinary startup quota request completed
successfully in Rust. The exact PID 69037 recorded, in order,
`reporterReady`, `quotaOperationStarted`, `quotaOperationReturned`,
`observerInvoked`, `diagnosticsReadStarted`, and `resultSuccess` under the
`ClaudeQuotaFailureDiagnostic` OSLog category. There was no failure-origin
event. This establishes fresh backend quota success on this startup; it does
not by itself prove that Swift rendered the values in the popover. A code
comparison found no deterministic mismatch in the regular quota envelope.
The user-provided post-install dark-mode popover screenshot confirms that the
UI now renders Claude quota remaining as `0%`, Fable weekly as `38% remaining`,
and its reset as September 24, 2026 at 6:00 AM. The prior `Quota unavailable`
and `Quota access unavailable` placeholders are absent. This confirms the
backend-to-popover path on the installed local build. The `0%` headline is a
reported quota value, not a rendering failure; continued availability across
future refreshes is not yet established.

The previous silent diagnostic path was caused by Rust serializing the OAuth
quota source as `oAuth` while Swift accepted only `oauth`. Rust now emits
`oauth`; Swift accepts both spellings. A regression with the actual Rust
spelling failed before the correction and passed after it. A second bounded
lifecycle diagnostic pass logs only fixed phase names and allowlisted origin
and timestamp values, so start, return, callback, and read can be distinguished
without logging credentials or responses. The project-wide `make test` passed
after each change; the final pass included 513 Swift tests plus Rust/vendor
and packaging contracts. Focused reporter and coordinator suites passed (7
and 35 tests); independent code review found no blocker.

The current signed local app is
`/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app`.
Its installed host SHA-256 is
`c2fc910edfa3add8ff0066e00b90ace1e9fa590515cb9c6df3c10bdfb72f8205`,
and strict signature verification passed. It runs as one canonical PID 69037
at verification. The prior installation is recoverable at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/claude-quota-boundary.jFBYrz/Needlbar.app`.
No login, manual refresh, credential change, push, or release was performed.

## Claude failure-origin diagnosis — 2026-09-16

The user approved adding non-secret failure-stage diagnostics to the ordinary
quota refresh and installing a diagnostic build to establish the actual cause.
Written design: `docs/superpowers/specs/2026-09-16-claude-quota-failure-origin-design.md`
(commit `8373c79`). Written-spec review is approved. Implementation is locally verified
using `docs/superpowers/plans/2026-09-16-claude-quota-failure-origin.md`.
Fresh pre-implementation `make test` passed (`/tmp/needlbar-origin-baseline.log`).
Final full `make test` passed (`/tmp/needlbar-origin-verified.log`), after correcting
stale-origin carryover, panic diagnostic association, malformed-file classification,
and adding the required resolver/HTTP, timestamp transition, C-string ownership,
single-flight observer, and safe reporter tests. Spec and code quality reviews
passed. Local diagnostic installation is complete at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app`.
Strict signature verification passed and built/installed host SHA-256 matches
`96f2cd256c785731e3e3993d33e3acd7a6af64ed0574e01ec790faa01b1e9ae2`.
The canonical process remains running (PID 7516 at verification). Previous app:
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/claude-quota-origin.YsYpF9/Needlbar.app`.
No failure diagnostic event was observed in the initial scoped log check. Success
also emits no failure event, so this does not establish either recovery or an
unexecuted refresh. Native UI inspection found no open accessibility window;
next step is to inspect the user's opened popover and correlate ordinary-refresh
diagnostics. No actual runtime origin or restored quota has yet been claimed.
Existing CLI status reports logged in; the default Keychain item exists and no
custom configuration directory is active. Expired fallback-file metadata alone
does not explain the current error. Preserve the preceding uncommitted UI fixes.

## Claude quota status consistency correction — 2026-09-16

After the user-requested local installation of v0.3.3/build 6, screenshots
showed `Sign-in required` alongside the typed Claude quota failure reason,
while Settings displayed only static connection copy. The installed executable
matches the public artifact (SHA-256
`1ca8d03ed30c92f66e20164065a5592b1e6b5ca3493159b7631804325cd3314b`).
This is a presentation regression, not evidence of browser logout.

Correction is implemented and locally verified on `codex/claude-quota-status-consistency`, based on
`cc8b2a6`. The existing approved passive-recovery contract remains authoritative:
use one safe quota reason across dashboard, provider popover and Settings;
preserve independent local-usage state and never initiate login automatically.
Fresh baseline `make test` exited 0 (`/tmp/needlbar-consistency-baseline.log`).

Dashboard and provider popover now suppress the legacy generic quota label only
when a typed Claude reason is displayed, retaining independent usage errors and
other providers' authentication labels. Settings observes controller snapshots
and shows the same quota state, safe reason, and last successful check time.
Fresh quota recovery clears the fallback across these surfaces.

Verification: a semantic RED reproduced `Sign-in required` where no duplicate
quota label was expected, then passed after the correction. Focused presentation
and Settings snapshot/recovery tests passed. Final `make test` exited 0 with
`/Users/taejunoh/.cargo/bin` on PATH (`/tmp/needlbar-consistency-final.log`);
the initial bare invocation could not find cargo. Independent read-only review
found no Critical/Important/Minor issues. Changes are not yet pushed or released.

User-requested screenshot build is now installed at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app`, retaining
version 0.3.3/build 6 and Developer ID team `3BMF4LM6TM`. Local strict signature
verification passed, and built/installed executable SHA-256 matches
`07a82d31bc99d5955e680ba72bed6ae7d42dbc0ab3840bc2ebf8ecbf0eba5234`.
This is a locally signed, not newly notarized public release. LaunchServices
launch was independently verified as a single canonical-path process (PID
38367); a prior direct-executable launch did not remain running. Previous app
is recoverable at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/pre-claude-consistency.GVrfJg/Needlbar.app`.
User settings and authentication data were preserved.

Read-only source tracing also confirmed that credential absence, local expiry,
and endpoint 401/403 collapse into the same safe quota-access reason. No current
runtime sub-cause is established, and UI consistency must not be reported as
restored quota fetching. No live credential read or authentication change is
part of this correction. A possible official Claude Code statusline data source
is separate, unapproved integration work with missing Fable coverage.

Follow-up diagnosis: existing bridge diagnostics retain only the normalized
quota error and success time in process memory, with no Swift diagnostic
consumer or quota OSLog path. The current failure cannot therefore be split
into missing credentials, local expiry, or HTTP 401/403 from existing safe
logs. Next diagnostic work should preserve a closed, non-secret failure-origin
enum and last-attempt time through the existing refresh, without extra requests,
credential output, or authentication renewal. This is not implemented yet.

## v0.3.3 Public Release Record — 2026-09-16

Tag: `v0.3.3`
Candidate commit: `2d9b79623f82c990e5e17ed676a307ffc9546a3a`
Public release URL: <https://github.com/taejunoh/needlbar/releases/tag/v0.3.3>
Public ZIP SHA-256: `79ac52b74972e51eac9c603f62cc6dc8b695a11b333ea92ecbe43e17a7ff7f0f`

Protected tagless validation `35084971102` and tag-triggered publication
`35086637114` succeeded at the exact candidate above.

User authorized PR #4 merge and release, including the previously unpushed
Claude feasibility work. Version 0.3.3/build 6 metadata and release notes are
prepared and independently reviewed. Local full `make test` exited 0 on the
release metadata candidate (`/tmp/needlbar-v033-candidate-tests.log`).
PR #4 CI run `35083289053` passed; PR #4 merged as `a732e0a`.
Release metadata was rebased onto that merge with an identical tested tree.
Tagless protected validation `35084971102` and tag publication `35086637114`
both succeeded for candidate `2d9b79623f82c990e5e17ed676a307ffc9546a3a`.
Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.3.
Downloaded public ZIP SHA-256:
`79ac52b74972e51eac9c603f62cc6dc8b695a11b333ea92ecbe43e17a7ff7f0f`.
Host/widget 0.3.3/6, arm64, macOS 14.0, Developer ID team `3BMF4LM6TM`,
hardened runtime, strict signatures, stapled ticket and Gatekeeper acceptance
were verified. Public evidence is retained in `/tmp/needlbar-v033-public.5Xs9CD`.
No local app installation or launch was performed. Homebrew tap update
`60aaa30` was pushed with the measured public checksum. Ruby syntax and brew
style passed; online cask audit was blocked before analysis because the local
Command Line Tools does not support macOS 27. No system tooling was changed.
Main checkout's pre-existing document edits and logs are preserved separately.

## Claude passive quota recovery — 2026-09-15

The user approved `docs/superpowers/specs/2026-09-15-claude-passive-quota-recovery-design.md`.
Implementation is in `.worktrees/claude-passive-quota-recovery` on
`codex/claude-passive-quota-recovery`, following the same-named implementation
plan. The clean baseline `make test` passed before production edits.

Scope: remove routine Claude re-login CTAs, retain explicitly last-known quota
and the actual successful observation timestamp, present only typed safe reasons,
and offer an explicit fixed official usage-page link. Existing refresh cadence,
credential ownership, Codex/Cursor, and API billing remain unchanged. This does
not add authentication renewal or resolve the unbounded Keychain-call boundary.
Implementation is complete through `c764206`, with task and whole-branch review
findings resolved and scoped re-reviews passing. The final exact-commit
`make test` exited 0: 497 Swift tests plus Rust/vendor and packaging contracts
passed. `git diff --check` passed. Verification log:
`/tmp/needlbar-passive-final-c764206.log`.

Claude surfaces now show last-known quota, actual successful check time, and a
safe reason instead of routine re-login controls. Fable preserves last-known
reset context without repeating the parent failure. README/provider docs and
regression coverage are updated. This work was subsequently merged through PR #4
and publicly released in v0.3.3 as recorded above. No local installation or live
authentication was performed; live runtime UI was not tested.

## Active design follow-up — Claude API balance — 2026-09-13

The user requested in-popover API prepaid balance and approved keeping a
Claude API login session in a Needlbar-owned persistent store, cleared on
disconnect. The written specification is
`docs/superpowers/specs/2026-09-13-claude-api-balance-design.md` and was approved
by the user on 2026-09-13. The initial native feasibility plan is
`docs/superpowers/plans/2026-09-13-claude-api-balance.md`; execution is in
`.worktrees/claude-api-balance` on `codex/claude-api-balance`.

Task 1's isolated launch/origin boundary is implemented at `a5d8989`, with
review approved. Task 2's isolated native review host is committed at
`b0d7859` and reviewed with no Critical or Important findings.
The native clear path now constructs and discards the fixed feasibility
`WKWebsiteDataStore` before removing that same identifier. Its opt-in bounded
regression reached the removal completion and emitted only
`storeDelete=succeeded`; it does not construct the default store, enumerate
identifiers, run a provider URL, or access credentials. Full `make test`
passed: vendor `tokscale_core` 1,379 passed / 0 failed / 1 ignored, Swift 482
tests in 19 suites, and the public-bridge, provider-brand, widget-extension,
package-app, and notarization contracts.

The retained WebKit diagnosis explains the narrow ordering correction: direct
static persistent-store calls previously crashed before their callbacks on
this macOS/Xcode host, while constructing the same dedicated store first made
the isolated callbacks complete. That differential excludes the tested
bundle/main-thread/lifecycle alternatives but does not assert an installed
WebKit private root cause. Detailed evidence remains in
`.superpowers/sdd/2026-09-13-claude-api-balance/task-2-report.md` and
`.superpowers/sdd/2026-09-13-claude-api-balance/webkit-isolation-report.md`.

The initial Task 3 trial was stopped at its required navigation-origin gate. After the user
gracefully closed the visible harness window, its sanitized output recorded
`mainFrameOrigin=https://platform.claude.com:443`,
`billingRouteLoaded=true`, and four occurrences of
`blockedMainFrameOrigin=https://accounts.google.com`. The Google origin was
not an approved/reviewed main-frame origin, so the harness cancelled it as
designed. This is not a finding that provider or embedded authentication is
unsupported, nor evidence that a Google credential flow completed. The loaded
route alone also does not establish billing contents. No approved DOM-count
output, visible selected-organization identification, session-reuse result,
or balance-refresh/extraction feasibility was obtained. The separately run
clear command exited 0 and emitted `storeDelete=succeeded`: only the
harness-owned fixed store was removed. Existing app state and credentials were
not accessed or changed. The existing external billing link remains the
fallback.

No production implementation, installation, package, release, or external
credential import changed in this follow-up. The initial scope remains
Claude-only, explicit connect/refresh, isolated WebKit storage, and no
background polling.

The later user-directed, email-only attempt reused that same fixed isolated
store and reached the exact billing route. Seven user-triggered probes each
reported `creditBalanceSectionCount=1` and `remainingBalanceLabelCount=1`; the
user could recognize their own account, but the selected organization was not
confirmed. Those counts establish only the reviewed page shape, not native
authentication, organization qualification, session persistence, amount
extraction, or refresh feasibility. The user-authorized reuse attempt then
allowed the platform origin but failed its provisional navigation with
`NSURLErrorDomain` code `-1009`, leaving a blank window with no billing-route or
DOM-count evidence. Session reuse is therefore inconclusive and the harness
store was not cleared. A later unauthenticated public `HEAD` receiving `200`
establishes only public shell-route reachability; it does not explain or solve
the native `-1009` result.

The narrow feedback specification
`docs/superpowers/specs/2026-09-13-claude-api-feasibility-feedback-design.md`
was approved for implementation before the host integration. It confines the
work to review-harness loading,
page-loaded, inspection, and sanitized failure feedback; it adds no production
code, retry, polling, origin, credential, session, installation, package,
release, or external-credential-import change. The historical initial trial is
retained above as such. The external billing link remains the fallback.

The approved feedback host integration is recorded in commits `7e098b2`
and `e610708`, with documentation corrections through `370f837`.
It binds loading, exact-route completion, inspection, and sanitized provisional
failure output to the current `WKNavigation` and feedback callback while
preserving the fixed store UUID and unchanged origin policy. A window close
invalidates pending callbacks; the JavaScript completion retains and rechecks
its original navigation plus the current exact route. The provisional-failure
path intentionally does not require a URL. Focused support verification passed
5 tests. Root's session-backed
`PATH=/Users/taejunoh/.cargo/bin:$PATH make test` exited 0: the Rust workspace
had no test failures, vendor `tokscale-core` had 1,379 passed / 0 failed / 1
ignored, Swift had 485 tests in 19 suites, and the provider-brand-assets,
widget-extension, package-app, and notarize-app shell contracts passed. This
is synthetic/compile verification only; it does not establish native
authentication, session reuse, page contents, network diagnosis, the cause or
resolution of `NSURLErrorDomain (-1009)`, amount parsing, balance refresh, or
native visual acceptance. No harness, live URL, login, or store-clear action
was run for this integration.

On 2026-09-14, the user-approved local integration fast-forwarded `main`
through `e729338`, including the README explanation of the billing link and
review-only harness. A fresh merged-tree `make test` exited 0 (Swift 485 tests
in 19 suites; vendor 1,379 passed, 1 ignored; Rust and shell contracts passed).
No push, installation, release, live login, or store clearing was performed.
The feature worktree is retained because the earlier native-feasibility
milestone still holds local review evidence and unresolved session-reuse work.

**Updated:** 2026-09-13
**Branch:** `main` at commit `b5b957c`, pushed and verified via `ls-remote`.
**Current phase:** The historical v0.3.2 release remains publicly released and
independently verified from candidate
`787865d1f22e1ec4a70daed5264f10740a38726a`. The API Billing Links
implementation is pushed on `main` at `b5b957c` and freshly verified via
`ls-remote`. A locally signed v0.3.2/build 5 app is installed at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app` and is
running as PID `94416`. The public v0.3.2 release remains unchanged; this
local build is not a new notarized release. The public arm64 ZIP and checksum
sidecar remain available from the v0.3.2 GitHub Release. Native visual and
button acceptance is not claimed, and Settings remain untouched.
**Next action:** Continue separately scoped native authentication and visual
acceptance when requested. No release or Homebrew publication step remains.
The Homebrew Cask update was committed and pushed to the tap as
`6531e116833591d091b0bbda5409d899115b711b`. The
canonical local installation is the locally signed v0.3.2/build 5 app at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app` (PID
`94416`), not the public v0.3.2 artifact. It uses Developer ID team
`3BMF4LM6TM`, the matching App Group, designated requirement, and hardened runtime;
deep/strict codesign verification passed, as did `make package` and the smoke
check. Its backup is at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/pre-api-billing.ZKrDtR/Needlbar.app`.
Existing-login
Claude behavior is user-confirmed; other authentication branches remain
synthetic-only. The unrelated cancellation-test admission timing fix and native
visual/interaction acceptance remain separate follow-ups.

## Scoped design — API billing links — 2026-09-13

Written specification: `docs/superpowers/specs/2026-09-13-api-billing-links-design.md`.
The user approved this specification on 2026-09-13. The implementation plan is
`docs/superpowers/plans/2026-09-13-api-billing-links.md`. Implementation and
Task 5 verification are complete at `e1969e2`; the verified code is pushed on
`main` as `b5b957c`, and a locally signed v0.3.2/build 5 app is installed at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app`. Its host
executable SHA-256 is
`73cbee25396968ccbfd53d4a3bab1bf9f194a72bc4b8ff593096aa6ff3f22a7b`.
Native visual and interaction acceptance is not claimed; validation is
synthetic/test-only. Fresh `make test`
passed with Rust/vendor 1,537 passed, 0 failed, 1 ignored and Swift 480 tests
in 19 suites, followed by the bridge, provider-brand-assets, widget-extension,
package-app, and notarize-app shell contracts.
The implemented scope is two opt-in, per-provider external billing
links—Claude API and OpenAI API—kept separate from subscription quota, local
usage, and estimated cost. The links use fixed official HTTPS destinations,
open only on an explicit click in the default browser, perform no
account/balance lookup, and preserve current provider visibility and
authentication behavior. Cursor, automatic balance retrieval, admin keys,
manual budgets, and cost reports remain out of scope. The Anthropic URL was
verified against the official Console Billing page on 2026-09-13.

Implementation verification: the opt-in Claude API and OpenAI API billing links are false by default, shown only for their visible dashboard provider rows, and open fixed official HTTPS URLs only after an explicit click. Failure retains an accessible retry and participates in dashboard height measurement. Focused Swift coverage and make test passed. No balance/account lookup, credential access, background work, quota/usage/estimated-cost behavior, Cursor behavior, menu-bar action, widget, Analytics, Rust bridge, or refresh behavior changed.

## v0.3.2 Public Release Record — 2026-09-12

Tag: `v0.3.2`
Candidate commit: `787865d1f22e1ec4a70daed5264f10740a38726a`
Public release URL: <https://github.com/taejunoh/needlbar/releases/tag/v0.3.2>
Public ZIP SHA-256: `3db2e6bb7aadf7eb1bb26de29139b95073a866428d706f4fc08b6314e4b741c3`

Protected tagless validation [34707625771](https://github.com/taejunoh/needlbar/actions/runs/34707625771)
and tag-triggered publication [34708964704](https://github.com/taejunoh/needlbar/actions/runs/34708964704)
succeeded at the exact candidate above. Independent public verification recorded
host executable SHA-256 `72b1b98b420f39985d6ebbce2702f2576f1cc899a6ca31f1c5d6d50b4d167b1d`
and widget executable SHA-256
`f1c3a82e225e0382bbb59e6059eb3cb5f941f26c4a13a5e4e3721542e8f41953`.
Both host and widget are arm64, version/build 0.3.2/5, and declare macOS 14.0
as their minimum target. The artifact uses Developer ID team `3BMF4LM6TM`,
hardened runtime, strict deep signature verification, a stapled host ticket,
and Gatekeeper acceptance. The public ZIP contains no fixture, review-host,
test, or credential resources.

The Homebrew Cask is updated locally to version 0.3.2 and the exact public ZIP
checksum while preserving arm64, macOS Sonoma-or-later, and no-`zap` behavior.
The tap update was committed and pushed as
`6531e116833591d091b0bbda5409d899115b711b` after `brew style` and
`brew audit --cask --online` both exited 0. The successful workflow logs include
the known GitHub Actions Node 20 action-deprecation warning; it did not affect
either run's successful result.

Post-publication documentation verification: the historical v0.3.1 source
contract now uses its own local fixture instead of requiring old download copy
in the current README. A v0.3.2 public-source contract and stale/prepared decoys
cover the new documentation. Independent review and fresh `make test` passed
(Swift 473 tests / 19 suites plus Rust/vendor/shell contracts). No production
artifact, tag, or signing policy was changed by this documentation-only follow-up.

## Claude Connection Preflight — 2026-09-12 (implemented and locally installed)

User acceptance: the user confirmed that an existing valid Claude login skipped
browser login on the installed build. The user then explicitly requested a new
public release. v0.3.2 (build 5) is now public; the publication evidence is
recorded above and the continuation plan remains
`docs/superpowers/plans/2026-09-12-v0.3.2-release.md`.

v0.3.2 release candidate preparation completed with host/widget metadata at
0.3.2/build 5; release notes and historical/current contract fixtures were
independently reviewed. Fresh `make test` passed before publication, including
Swift 473 tests / 19 suites and Rust/vendor/shell contracts. Protected tagless
validation and tag-triggered publication both passed at the exact candidate
recorded above.

The user approved reducing redundant Claude browser login after observing the
macOS `Claude Code-credentials` permission prompt. The approved implementation
plan is `docs/superpowers/plans/2026-09-12-claude-connection-preflight.md`.
An explicit connection click now first checks Claude quota without Keychain UI:
fresh quota connects directly; missing/expired authentication runs the existing
provider CLI; a permission-only failure uses explicit interactive verification
without rerunning login. Other errors must not trigger login. Background access
stays non-interactive and no credentials are copied into Needlbar storage.

Implementation and synthetic verification are complete in the isolated worktree.
Independent review found no Critical/Important code issues; two minor copy/doc
inaccuracies were corrected. Final `make test` exited 0, including Swift 473 tests
in 19 suites, Rust workspace/vendor/bridge contracts, widget/package/notarization
shell contracts. `git diff --check` passed. An earlier run reproduced the known
unrelated Analytics cancellation admission timing flake; its test was not changed.
Existing collector/linker warnings remain outside this scope.

Verification covers fresh/no-CLI, missing/expired-auth login, permission-only
verification/no-CLI, current failure over cached quota, duplicate/malformed errors,
serialized requests, and stop/generation safety. The test-only Settings Studio
login fixture now explicitly supplies its simulated authentication-required result.
Report and captured final log are retained under
`.superpowers/sdd/2026-09-12-claude-connection-preflight/`.

Local installation completed after the user's follow-up approval. A fresh
`make package` with `/Users/taejunoh/.cargo/bin` on PATH rebuilt Rust and relinked
Swift; host and widget were signed with the existing Developer ID team
`3BMF4LM6TM`, matching installed designated requirements and App Group, with
hardened runtime. Deep/strict verification and fixture exclusion passed.
The first packaging attempt's reused-archive artifact was rejected and not installed.

Canonical runtime: `/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app`.
Verified host SHA-256:
`4e67b88ecfc24592af064ddf7fe959a9a7c126e39c5521b59e48cb4e4c76f19c`.
The new canonical process was verified alive as PID `54617`; old canonical PID
`19828` was terminated only after exact-path verification. The previous public
app is recoverable at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/pre-claude-preflight.50QyoD/Needlbar.app`.
This is a locally signed build, still version/build 0.3.1/4, not a new notarized
release. The canonical installation was not replaced with public v0.3.2 during
publication-doc preparation. No provider login or live credential acceptance
check was performed here. The first macOS permission grant remains controlled
by the OS. Old development PID `45288` was terminated at the user's request.

Release preparation evidence (2026-09-10): existing implementation through
`3199665` is fast-forwarded into local main. The pinned vendor commit
`3c427e0558932e9c6d36948146059c9ca62cd525` is published and remotely verified on
`taejunoh/tokscale-core` branch `codex/needlbar-v031-time-bounds`. Fresh local
`make test` passed (Swift 464 tests / 19 suites, Rust and shell contracts), and
`make package` plus `make smoke` passed. Final release-contract review and
protected remote validation then preceded tagging, publication, and reinstall.

## v0.3.1 Public Release Record — 2026-09-12

Tag: `v0.3.1`
Candidate commit: `80484319137e704446c4fac1435c4d3c77d26d77`
Public release URL: `https://github.com/taejunoh/needlbar/releases/tag/v0.3.1`
Public ZIP verification: passed
Public checksum sidecar verification: passed

Tagless validation `34543014465` and tag-run publication `34691288922`
succeeded at the candidate above. A fresh ZIP and checksum sidecar matched
SHA-256
`7e77884da7542cb05cdc15104a4f31e278f0ec8d771a21eca2fc4866d3e6203d`.
Artifact verification confirmed arm64 host/widget version 0.3.1 and build 4,
Developer ID team `3BMF4LM6TM`, hardened runtime with deep signature
verification, valid stapling, and Gatekeeper acceptance. The Homebrew Cask
update was checked, online-audited, and pushed as
commit `01c158ed087eecb3aabae578c51d73fd3ed14cbd` on `taejunoh/homebrew-tap`.

Canonical installation verification (2026-09-12): the verified public artifact
was installed at `/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app`.
The host process PID was `19828`; version/build was 0.3.1/4, and the executable
SHA-256 `565cf8fc2120cdaec3053101953bc50d0d381d898457d46ee2ad792aca2d7f79`
matched the public artifact. Deep strict signature verification, stapling,
Gatekeeper acceptance, public smoke, and fixture exclusion passed. The exact
recoverable pre-v0.3.1 backup is
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/pre-v031.KyEBC0/Needlbar.app`;
separate development process PID `45288` was later terminated at the user's
request.

A post-release full `make test` rerun on 2026-09-12 exited 2 at the unrelated
`cancelledWaiterDoesNotCancelSharedAnalyticsTask` timing assertion (line 73).
The prior candidate's full local gates and protected CI validation passed; this
follow-up test-harness timing result does not change the verified release
artifact or installation evidence above.

Remote release validation `34539844781` at candidate `c3ea7e0` failed before
packaging/signing: macOS 14.8.9 / Swift 6.0.3 reported one expanded Analytics
fixture bottom-scroll failure among 464 Swift tests. The fixture measured its
document before deferred layout completed and scrolled only once. Local macOS
26.6.2 / Swift 6.3.3 did not reproduce that failure. A test-only bounded
layout/scroll convergence correction and deferred-height regression were
verified; product code and release security gates remained unchanged. No tag
or public artifact was created from the failed candidate. The corrected tree
passed fresh `make test` (465 Swift tests / 19 suites), `make package`, and
`make smoke`; independent review approved the fixture-only change. A new
protected remote validation subsequently passed as recorded above.
Native visual/accessibility acceptance remains explicitly partial, and the
unresolved menu-bar visibility and attribution/timing issues remain separate
from this presentation work.

## Push preparation — 2026-09-10

Development-branch push is authorized. Fresh `make test` completed successfully;
Swift ran 464 tests in 19 suites in 15.260s, and the final notarize-app shell
contracts passed. Output is retained locally in `needlbar-prepush-20260910.log`.
Merge, public release, and production installation remain outside this request;
native acceptance remains partial.

## Compact readability implementation and final verification — 2026-09-10

Tasks 1–3 added the compact presentation policy, individually expandable
diagnostics, aligned repository comparison rows, compact status copy, and the
nearby estimated-cost qualifier. Existing Core/Rust/source semantics,
formatters, refresh ownership, disclosure detail, and cost-bucket separation
remain unchanged. Focused verification passed with 33
`AnalyticsWindowControllerTests` and 12 `AnalyticsPresentationTests`.

Root's final `make test` exited 0 in the locally retained
`needlbar-compact-readability-test.log`:
Swift reported 464 tests in 19 suites, with Rust/vendor, provider-brand-assets,
widget-extension, package-app, and notarize-app contract gates passing.
`git diff --check` also exited 0. The integrated review found no source
correctness or scope issue, marked the increment ready for provenance-aware
handoff, and recorded two Important native QA gaps below.

Native evidence includes a successful, locally retained external compositor
capture of the default-light, partial/populated shell at 760×520 after the
four-point inset correction; it is not a public linked artifact.
Root and the auditor verified header/row alignment, readable contrast, and no
viewport overlap; the isolated fixture test passed once (exit 0). The AX helper
could not expose a native window despite permissions reported as granted.
Minimum/wide widths, dark appearance, empty/long/maximum fixtures,
loading/updating/stale/unavailable states, disclosure/scroll/keyboard/focus,
and accessible-label interactions remain unverified as native acceptance.
Transparent `cacheDisplay` PNGs and HTML/source tests are not substituted for
that evidence. No production installation, refresh, permission change,
menu-bar fix, push, merge, or release occurred in this task.

## Analytics visual redesign — 2026-09-09

### Compact readability design — 2026-09-10

Root observed installed PID78417/window56105 at760×520: colored summary cards,
full-width repositories and Unattributed beneath them. Scrolled native content
and inspected screenshots/AX, without triggering Refresh. This verifies the
single-column arrangement, not all appearance/state scenarios. User subsequently
found the text hierarchy insufficient and selected A in the private comparison.
The new compact-readability spec preserves data semantics while aligning rows,
reducing repeated prose and providing individual diagnostic explanations.
Mockup only; the installed runtime is unchanged by this design step.

### Single-column evidence layout — 2026-09-10

User approved replacing the wide two-column Repositories/Unattributed layout
with a full-width vertical sequence. The balanced-dashboard spec's Evidence
panels section records this amendment. Summary cards and960pt content maximum
remain unchanged. Evidence uses the existing grid with one flexible track at
every width; Unattributed lays its unchanged amount/count/explanatory content
out horizontally when it fits, otherwise vertically. Warnings wrap; disclosures
remain below. No data/formatting/source/schema or refresh behavior changes.

Focused breakpoint RED observed the old wide count2 instead of1; GREEN and
AnalyticsWindowControllerTests30 passed. Independent review passed. Root review
reconnected the actual grid to the tested one-column policy rather than leaving
an unused policy helper after a VStack replacement. Fullmake passed before that
container-only followup; final-tree `make test` also exited0, including Swift461
in19 suites and all script contracts. Final log:
`/Users/taejunoh/Developer/LFG/needlbar-analytics-single-column-full-test.log`.
`git diff --check` passed.

User subsequently authorized deployment. Packaged and signed host/widget with
the existing Developer ID identity, Team3BMF4LM6TM and unchanged App Group;
root independently verified deep/strict signature and stable designated
requirements. Staged the bundle, stopped the exact previous host/widget PIDs,
backed up the old app to
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/pre-single-column.nJqHVa/Needlbar.app`,
then installed at the canonical `needlbar-runtime/latest/Needlbar.app` path and
launched once. New host PID78417; installed host SHA256
`9e3222f45190d6a99a5ee963c105a219104b901920cb38ebb7c4f983005d9921`.
Widget SHA256 `6b54b9a4047256b151ebe65330519102053058ddb7d1a33721ecc1435818575c`.
Settings and permission stores were not changed. Native visual acceptance is
not yet claimed. No push/merge/release or README screenshot change.

### Producer/consumer correction — 2026-09-10

Native observation after user opened Analytics: PID81564/window55360,760x520,
shows a completed capture at4:49PM, Refresh Ready, linkage4 repositories,
populated repository rows and the colored summary cards. No Analytics unavailable
or Capture pending state. Root inspected both native AX and app-window screenshot;
no Refresh, restart, permission change or additional diagnostic scan was triggered.
Partial coverage warning and268 unlinked fragments remain, as does displayed0s
observed activity with timing-partial context. This verifies successful native
result rendering, not complete attribution/timing evidence or every disclosure,
scroll/dark-mode scenario. Capture stays temporary/private, not a README asset.

User approved proceeding after diagnosis. Corrective plan:
`docs/superpowers/plans/2026-09-10-analytics-producer-consumer-contract.md`.
Rust now explicitly emits the approved repositoryID/commitID names. A new
Swift test exercises actual Rust-generated populated repository and commit
fixtures through RustBridge and the strict decoder. Feature-only controls are
not public header/API additions. Staged RED proved each ID mismatch; GREEN and
independent review passed. Commit selection now excludes C>generatedAt while
retaining inclusive capture-time/four-hour boundaries, totals and pending state;
RED->GREEN plus24 correlation tests and independent review passed.

Full verification initially caught old commitId lookups in two Rust tests and
the saved golden JSON. Only those key expectations were corrected; no numerical
expectations or privacy checks were weakened. Final `make test` exited0,
including Swift461/19 suites, vendor tests, normal public-bridge-surface gate,
and package/notarization script contracts. Final log:
`/Users/taejunoh/Developer/LFG/needlbar-contract-correction-full-test.log`.

Fresh Core/scratch compilation against the corrected normal archive followed
the full gate. A single bounded21.9s live FFI call passed the exact Swift decoder
using the same returned bytes: success, repositories4, model rows12, commits74,
attributed fragments245, unattributed268. The snapshot retains4 analytics partial
errors; success does not mean complete attribution. No raw payload persisted.
Sanitized result: `/Users/taejunoh/Developer/LFG/needlbar-analytics-boundary-20260910.json`.
No test/probe markers were found in the normal archive. A scratch compile first
missed the CNeedlbar include path; corrected before the sole scan invocation.
This proves the real producer/consumer boundary, not installed native UI yet.

Signed packaging and extension-first/host-second signing completed, using the
existing Developer ID/Team3BMF4LM6TM, same App Group, hardened runtime and no
timestamp. Strict verification and normal marker scans passed. Host hash:
`4b012f80773542402641583f82a5734df68bf89f543e3edb02ab7019611db27b`.
Package log: `/Users/taejunoh/Developer/LFG/needlbar-contract-correction-package.log`.
Root independently verified staged signature/hash/entitlements before stopping
exact old host9164/widget9177, confirmed both exited, then preserved old bundle at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/pre-contract.ON1Evc/Needlbar.app`.
Replacement installed at canonical runtime/latest, strict verification passed,
launched once as sole host81564, installed hash matches dist. No preferences,
permissions, Keychain ACL, provider login, push, merge or public release changed.

Explicit supported Overview URL was sent once to canonical installed app. Orca
reported no windows; CUA getApp timed out. Do not confuse this UI observation
limitation with an analytics decoder failure or claim native acceptance. No
extra scan/refresh/relaunch was used to force a window. Next actual user window
open is the remaining native observation point. The one corrected scratch scan
already passed, so avoid repeating diagnostics or reinstalling speculatively.

### Consolidated failure-boundary diagnosis — 2026-09-10

User requested multi-angle root-cause investigation before further attempts.
Independent producer and decoder audits agree: Rust camelCase serialization
emits `repositoryId` and `commitId`; Swift exact-field validation requires
`repositoryID` and `commitID`. A populated repository therefore fails, whereas
the earlier empty repositories array bypassed this boundary. Hand-authored Swift
fixtures used the expected spelling; Rust tests did not feed actual emitted
populated payloads through Swift. AnalyticsSnapshotStore discards the thrown
reason, collapsing distinct failures into the same Unavailable presentation.

One bounded external scratch FFI scan completed in 16.5 seconds, exit0. The
unchanged normal Rust archive returned envelope ok=true and 4 repositories.
The identical in-memory bytes failed the exact current Swift decoder with
dataCorrupted at root; a separate structural DTO accepted them. Fixed-key audit
confirmed producer Id spellings present and required ID spellings absent.
Repository/model/commit count-limit violations were all zero, as were reported
known and unknown producer error codes. No raw payload or stderr was retained.
Sanitized evidence: `/private/tmp/needlbar-analytics-boundary.4XyHzO/sanitized-result.json`.
This scratch boundary reproduction is not a claim of native UI acceptance.

Read-only installation checks found one canonical runtime host PID9164,
deep/strict signature verification exit0, and identical installed/dist host
SHA256 `8b19c9fc602b4aecf497c10148de9a9e951a73d0cca7076861033ca4412d0fbc`.
No production source, package, runtime, permissions, preferences, or credentials
were changed. No additional native refresh/relaunch, push, merge, or release.
The user needs no new permission grant, login, or reinstall for this defect.

Secondary contract risks are separately recorded, not asserted as this failure:
Rust may include a commit after capture time while Swift rejects it (including
a commit made during the scan); Rust lacks Swift's per-repository 256-model cap.
Next corrective work must align both ID keys to the approved contract, add a
real Rust-produced populated-payload-to-Swift regression, cover those boundary
risks, and preserve safe fixed failure categories before another native install.

### Observed timestamp bounds correction — 2026-09-10

Post-install native observation: user opened Analytics; PID9164/window54462 shows
Capture pending / Analytics unavailable / Refresh Ready. Root verified the
installed hash and deep/strict signature unchanged and correct. One AX Refresh
changed to disabled Loading, then returned to the same Unavailable state. No
second retry, restart, permission change or deployment was performed. Synthetic
time-bound regression success is not end-to-end live acceptance.
Read-only review found a candidate producer/decoder bound mismatch: Swift limits
providerModels to256 per repository while Rust can aggregate more distinct model
rows. This is not established as the live cause; do not implement a guessed fix.
Next investigation must distinguish collection/envelope/Swift semantic rejection
with fixed non-sensitive failure categories and a targeted synthetic regression.

User subsequently approved installation. Source5bbd021/vendor3c427e0 was packaged
and extension-first/host-second re-signed with the existing Developer ID/Team
3BMF4LM6TM and same App Group, hardened runtime and no timestamp. A worker's first
package invocation used an invalid identity prefix and failed; corrected exact
identity invocation and signing/strict verification exited0. Root independently
verified entitlements, stable designated requirements, strict signature and hash.
Host SHA256: `8b19c9fc602b4aecf497c10148de9a9e951a73d0cca7076861033ca4412d0fbc`.
Stopped exact old host62349/widget91207 before moving any running bundle; backed
up prior signed app at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/pre-time-bounds.xvVaxP/Needlbar.app`.
Verified staged replacement installed to canonical runtime/latest and launched
once; PID9164 is the new sole host. No permissions or preferences changed, no
public release/push/merge. Explicit Overview URL dispatch targeted the canonical
app, but subsequent CUA observation timed out and window listing returned empty.
Do not claim post-install Analytics linkage improvement; user opening Analytics
is the next UI observation point. Do not relaunch to force acceptance.

Code tracing identified a separate producer defect: the global 8192 timing sample
cap could erase bounds for later positive-timestamp detailed fragments or leave
an earlier fragment's end stale. Synthetic RED reproduced expected timestamp
1780000100000 versus actual 0 (exit 101). Reviewed technical amendment:
`docs/superpowers/specs/2026-09-10-analytics-observed-time-bounds-amendment.md`.
Local vendor commit `3c427e0558932e9c6d36948146059c9ca62cd525` preserves observed
positive min/max independently of timing samples. Active-time calculation, caps,
anonymous overflow, range/dedup, pricing and public ABI remain unchanged.
Parent regression checks actual-end commit association with a zero-time control.
Read-only review passed; a requested explicit partial-flag assertion was added
and its focused test passed. No runtime install or external push occurred.

Verification so far: focused vendor workspace unit8 and integration7 pass;
direct changed-vendor suite 1401 passed /1 ignored, exit0; parent focused
correlation1 pass; full parent Rust workspace/provider fixture checks exit0.
Full `make test` passed with exit0, including Swift460 in19 suites and all shell
contracts. It tested the committed corrected vendor: its helper checks out HEAD
and would otherwise omit uncommitted vendor edits.
Logs are `/Users/taejunoh/Developer/LFG/needlbar-time-bounds-{vendor-test,parity,full-test}.log`.
Vendor-wide fmt check reported pre-existing unrelated formatting differences;
no bulk formatting was applied. Whitespace diff checks passed.
This is a synthetic defect correction, not proof that live linkage is repaired:
absent workspaces, real missing metadata and detail-cap pressure remain separate.

### Repository linkage diagnosis — 2026-09-10

Follow-up explicit one-shot probe completed with exit 0 on September 10. Existing
feature-gated instrumentation already supplied the requested error categories, so
the proposed new instrumentation was cancelled before any source/test edits.
The exact ignored bridge test produced one validated allowlisted numeric JSON
object; 32 other stdout lines were discarded and stderr discarded, never retained.
Current aggregates: canonicalization pathAbsent 12, pathInaccessible/pathMalformed/
pathOther 0; discovery unavailableStageUnknown 12 and all other discovery counts 0;
mapped 0, unmapped 513. Normalized timestamp-unavailable: Claude 41, Codex 459,
Other 1 (total 501). Timing overflow 180115, fragment overflow 566, model overflow
0, recordLimitFlag 1. These are a new capture, not the earlier UI snapshot.
The repeated absent-path/discovery-failure pattern strongly supports stale or
removed observed workspace paths; it is not paired runner-internal stage proof.
Zero inaccessible outcomes do not establish all future runtime reads permitted.
Timestamp unavailability and current fragment cap are separate unresolved issues;
do not fabricate timestamps, reassign missing workspaces or raise limits blindly.
Next: evidence-based technical amendment for source timestamp/cap investigation
and conservative handling of missing workspaces, preserving existing contracts.
No runtime reinstall/restart, permission change, source change, or vendor change.
PID62349 remained the sole installed Needlbar process during the probe.

User requested continuation on zero linked repositories. Read-only investigation
excludes a universal Git launcher/environment failure: exact production sanitized
environment and discovery/log arguments on the known implementation worktree
both exited 0 (74 and 52,514 stdout bytes respectively; stderr empty). Raw Git
output was not exposed. A focused real Git runner integration test passed (1 test),
including symlink, dotdot and linked-worktree discovery.
Commit-log parsing cannot by itself cause zero repository rows: successful
discovery inserts a repository before commit inspection; later read failure keeps
that row. The remaining investigation is actual report workspace eligibility and
runtime discovery failure. The precise cause is not established. Existing
gitUnavailable coverage also predates the dashboard (September 1 handoff).
No provider source scan, runtime restart, settings/permission change, source fix,
vendor change or deployment was performed. Next diagnostic must classify failing
runtime discovery without exposing workspace paths, raw output or session data;
do not treat aggregate counters as a proven disjoint partition.

### Signed runtime native inspection — 2026-09-10

User opened Analytics in the existing signed runtime PID62349 (window53704).
No rebuild, restart, permission grant or settings change was performed.
At 760x520, actual screen capture confirms colored summary cards, equal card
heights and bordered sections. Zoomed-window inspection confirms bounded,
centered content and top-aligned two-column evidence panels. View diagnostics
expands and scrolls without changing the displayed capture time (09:55 AM).
Both diagnostic and estimate-definition disclosure children expose their real
text, rather than the former repeated Expanded value. At the original size,
scrollbar readback 1 and the screenshot confirm the final definition sentence
is reachable. Restored original size, both disclosures collapsed, scroll 0.
This validates the current dark, partial/unlinked-data state only; light mode,
minimum-size/keyboard and populated-state native acceptance remain open.
No permission prompt was observed during this inspection, which does not prove
future prompt recurrence eliminated. Existing source/test results unchanged.

### Approved stable local deployment

The user approved local signing and runtime replacement. Source `0d93476` was
packaged, then extension-first/host-second signed with the existing Developer ID
Application identity, Team `3BMF4LM6TM`, hardened runtime, and no timestamp or
notarization. Both designated requirements now use identifiers and Developer ID
certificate identity rather than cdhash-only requirements. Both plist and signed
entitlement App Groups are `3BMF4LM6TM.com.taejunoh.needlbar`; host remains
unsandboxed and widget sandboxed. Package, re-sign, final strict verification and
exact entitlement checks exited 0. An initial verification probe exited 1 because
it queried a nonexistent custom entitlement key; corrected exact checks passed.

Root independently verified signatures, requirements, groups and executable hash,
copied to separate staging, then stopped only the verified old runtime PID39190.
The old app is recoverable at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/pre-stable-signing.PQ6eBk/Needlbar.app`.
The verified replacement was launched once from
`/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app`; PID62349 was the
sole Needlbar process afterward. Installed host SHA256:
`79007169b2d6dc4d79505925469444b66fdaf41b414e8d3e119505e7a6b7b637`.
Installed deep/strict signature verification passed. The pre-re-sign ZIP was not
deployed. No preferences, credentials, permission grants, TCC or Keychain ACLs
were changed. Initial consent after identity migration may remain necessary;
future prompt recurrence has not yet been tested. No native UI acceptance,
notarization, public release, push or merge is claimed by this operation.

Earlier execution history follows (the subsequent approval/deployment above
supersedes earlier paused/identity-not-used statements).

Final correction `0d93476` top-aligns both grids and makes only summary cards
fill their row height. Scoped final rereview resolves the sole P1; focused30 and
full460 Swift tests passed, with numeric exit0 in durable
`logs/final-alignment-{focused,full}.log`. No new app launch was performed.

The user then reported repeated macOS "access data from other apps" prompts.
Root found two instances: its worktree preview21742 and runtime/latest39190.
Both disk bundles were ad-hoc signed, had no Team ID and distinct cdhash-only
designated requirements. The package script recreates the same dist bundle,
including while the older preview process was running. This unstable identity
is the strongest evidenced explanation for repeated permission recognition;
the precise protected read for this dialog was not traced.
Root stopped only its preview21742; runtime/latest39190 was preserved. No
permission was granted/reset and no security setting changed. Further package,
preview launch and native acceptance are paused. Existing Developer ID and Apple
Development signing identities are available, but were only enumerated, not used.
The minimal next proposal is one consistent Developer ID-signed runtime bundle,
never overwritten while running. Initial permission after identity migration may
still be necessary. Separately, UI provider hiding does not disable source reads;
an explicit local-data opt-in would require a product behavior change.

Balanced Task 4 automated fixtures: `42e3971`; focused27 and full457 Swift
tests passed with `make test` exit0. The generated cache-display PNGs were
inspected and rejected as visual-acceptance evidence because SwiftUI compositing
omitted text/backgrounds. A bounded mounted test-window experiment also lacked
an externally readable AX window despite granted permissions. Native visual,
keyboard and AX acceptance is still open. Test-code review found stale release
marker and error-path continuation-cleanup issues; `5f33e25` fixes both with
regressions (focused29/full459 exit0), and scoped spec review passed.

Root `make package` and `make smoke` exited0 on `42e3971`; logs are in the
execution ledger's `logs/native-package.log` and `logs/native-smoke.log`.
For normal-app QA only, the old preview process was stopped and the new app
was launched directly from this worktree's `dist/Needlbar.app` (PID21742).
Its executable SHA256 is
`85d9beb933e1a1681ad19646752a58e5775a4c171561a0b4b3984e4a494cc3b3`.
No runtime bundle was replaced and no push, merge or release was performed.
The user opened the normal Analytics route. Root inspected the actual packaged
window (PID21742/window52323), dark appearance at760×520: semantic card colors,
panel borders and text render correctly; View diagnostics expands and scrolls
to diagnostics; the final expanded estimate-definition text is reachable with
the native scrollbar at1.0. Evidence is retained in the execution ledger's
`native-evidence/dark-760-{summary,expanded-end}.png`.
External AX exposed repeated `Expanded` instead of diagnostic text. Commit
`dd82902` removes unsafe container AX metadata from all four disclosures and
enforces test-host attachment checks; focused29 and full459 Swift tests passed
with a retained numeric exit0 on the second full gate. The first full attempt's
numeric status was lost and is not accepted. Rebuilt-app AX confirmation remains
pending. Task4's original test-code findings are resolved after scoped reviews.
CUA independently confirms proper Refresh/View diagnostics button descriptions;
their absence in Orca's simplified tree was not an application defect.
CUA zoom also allowed wide dark-window inspection: bounded columns work, but
natural-height cards/panels have offset top edges (centered grid alignment).
This is included in final branch review. Keyboard Tab did not establish control
focus; minimum width and light appearance remain unverified.

Final whole-branch review (`2977c2a..dd82902`) found one P1: shared grid tracks
vertically center natural-height cards/panels, causing ragged top edges in a wide
window. A single bounded correction is in progress: top-align tracks and fill
row height only for summary cards, never evidence panels. No further
correctness, layer, ABI, privacy or attribution issue was found. The older50ms
test attachment wait remains a deferred nonblocking CI-flake risk. Root package
and smoke also exited0 on `dd82902`; that build was not relaunched pending the
alignment fix, so the currently observed process still runs `42e3971`.

Balanced Task 3: `0865495` adds canonical status and no-fetch diagnostics
navigation; the existing partial predicate is reused via internal access only.
Focused23 and full453 Swift tests passed with `make test` exit0; durable logs
and report are in the execution ledger directory (`task-3-report.md`). Spec and
quality reviews passed. Interaction-spy evidence is not native scroll/AX acceptance.

Balanced Task 2: `16dc349` connects the width-owned content, summary cards and
evidence panels, preserving repository details. Focused21 and full451 Swift
tests passed; `make test` exit0 reported at
`/Users/taejunoh/Developer/LFG/needlbar-analytics-balanced-task2-make-test-20260909.log`.
Spec and quality reviews passed. The native scroll test requires a mounted
NSWindow lifecycle; its50ms attachment bound is a nonblocking CI-stability
review note for final triage. Native pixel/AX acceptance is still pending.

Balanced Task 1: `4feb769` adds view-owned geometry/card primitives and focused
tests (20 passed). Spec and code-quality reviews passed. The implementer's full
gate lacked a captured numeric exit, so root reran it: `make test` exited 0,
evidence `/Users/taejunoh/Developer/LFG/needlbar-balanced-task1-verified-20260909.log`.
Actual view consumption is Task 2; this does not yet change the installed app.

Execution was approved after plan commit `0957fa1`. The first baseline could
not locate Cargo; sourcing `/Users/taejunoh/.cargo/env` resolved PATH without
source edits. The full `make test` then exited 0; evidence:
`/Users/taejunoh/Developer/LFG/needlbar-balanced-baseline-20260909.log`.
The baseline passed 448 Swift tests but retained pre-existing collector-variable
and native-archive deployment-target linker warnings; it does not establish
macOS 14 runtime acceptance. No native acceptance or new installation is
claimed. Execution ledger: `.superpowers/sdd/2026-09-09-analytics-balanced-dashboard/progress.md`.

The user approved carrying the system dashboard's semantic colors and icons into
Analytics. A visual-only comparison of balanced dashboard (recommended) and
compact report layouts is retained at
`.superpowers/brainstorm/92301-1788996568/content/analytics-visual-directions.html`
in the main checkout. Browser light/wide and dark/compact layouts were inspected;
this is mockup evidence, not native app acceptance. The mockup uses a centered
bounded content width, equal colored summary cards, separate evidence panels,
one warning area and collapsed nonduplicated diagnostics/definitions. It keeps
unavailable values unavailable and explicitly qualifies uncertain-period cost.
No new native presentation code or installed bundle change accompanied this
brainstorming step. The user subsequently selected recommended A in chat. The
written amendment makes the accent edges/tints, equal-column layout, centered
960 pt content bound, readable type, nonduplicated diagnostics and native
acceptance mandatory. Main self-review clarified exact insets/breakpoints,
refresh-with-data state, and the positive timestamp-count (not cost) predicate.
The user approved the written specification on 2026-09-09. The revised four-task
plan is written and self-reviewed. It separates layout/card styling, actual
content composition, canonical status/local diagnostics navigation, and native
acceptance. Self-review corrected outer-width ownership, staged dependencies,
action-test coverage, duplicate status text, and deterministic fixture versus
live-app evidence. At that design-document checkpoint, no new implementation
or installation had occurred; subsequent execution evidence is recorded above.

## Analytics preview installed — 2026-09-09

The user explicitly requested installation/execution after a screenshot showed
the old Analytics UI. `make package` and `make smoke` exited 0 on `4bc0137`
(application source through `e9e1ccb`); log:
`/Users/taejunoh/Developer/LFG/needlbar-analytics-preview-build-20260909.log`.
This is an ad-hoc development preview retaining version/build `0.3.0 (3)`, not
a new signed public release. Strict deep signature verification passed.

Two old Needlbar instances were identified and terminated after checking exact
executable paths: PID 55662 from `needlbar-v030-final-tag/dist`, and PID 82733
from `needlbar-runtime/latest`. The old runtime bundle was moved recoverably to
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/analytics-20260909.DdDenR/Needlbar.app`.
The new bundle was staged and moved to
`/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app` without
resetting preferences or credentials. Source, staged and installed executable
SHA-256 all match:
`7c6cb246b0086b6be6293b6a8606aac35847874600a57c5cb27768306ae8e1ce`.

CUA selection of the exact installed app launched it, but its UI observation
timed out (`-10005`). A subsequent process check found only PID 75598 running
from the new runtime path. This proves replacement/startup, not visual or AX
acceptance. The rendered native inspection blocker remains. No push, merge,
public tag, release asset or Homebrew change was performed.

## Analytics Task 3 — review in progress

`8f767dc` adds the summary-first view. The full `make test` run exited 0
(447 Swift tests), before a bounded final formatter/assertion delta; the final
focused Analytics suite passed 18 tests. Evidence:
`/Users/taejunoh/Developer/LFG/needlbar-analytics-task3-make-test-20260909.log`.
Spec review found that the timestamp caveat inferred incomplete dates from
unrelated reasons, and hosted assertions checked geometry/scroll-view presence
rather than the required rendered accessibility and scroll behavior. These are
not accepted as complete. A minimal Core predicate/test extension is authorized
to retain layer ownership; DTO, ABI, parsing and source behavior remain unchanged.
Native pixel, keyboard and VoiceOver acceptance has not yet been performed.

Correction commits `23978cf` and `e9e1ccb` move the timestamp predicate to Core
and consume it in the view. Only a positive `missingTimestamp` count establishes
incomplete timestamp coverage; pricing/Git/workspace errors do not. Core focused
tests passed 13/13 and the final controller focused run passed 18/18. These are
not final-tree full-suite or rendered-accessibility acceptance evidence.

Two bounded test-only native AX probes failed to expose rendered labels/values.
The refined attempt used `NSApplication`, an `NSHostingController` mounted in a
real `NSWindow`, front/display/layout, a main-run-loop drain, and unignored AX
traversal; all returned rendered strings were empty. Evidence:
`/Users/taejunoh/Developer/LFG/needlbar-task3-ax-red-5.log` and
`/Users/taejunoh/Developer/LFG/needlbar-task3-ax-refined-20260909.log`.
Temporary failing probes were removed, not replaced by formatter proxies.
Existing hosting tests prove geometry and scroll-view composition only, not
rendered AX content, keyboard behavior, or last-disclosure reachability. Task 3
remains unaccepted; Tasks 4–5 are pending. CUA queries of the existing runtime
Needlbar by exact app path and name both timed out (`-10005 timeoutReached`),
while the general surface inventory worked. The user was asked to open the
Analytics window so native inspection connectivity can be checked. No new app
was installed, no release asset changed, and nothing was pushed.

## Analytics Task 2 — Core presentation semantics

`9f9a76b` implements pure summary/diagnostic projection and 11 focused tests.
Empty repository evidence yields unavailable cost/activity, valid zero stays zero,
Decimal/UInt64 calculations fail closed, and diagnostic keys are allowlisted.
`make test` exited 0 with 444 Swift tests; log:
`/Users/taejunoh/Developer/LFG/needlbar-analytics-task2-make-test-20260909.log`.
Spec review required the planned public model names; rename-only `dd4486b`
exports `AnalyticsPresentationSummary` and `AnalyticsPresentationDiagnostic`,
with typed-test RED/GREEN and 11 focused tests passing afterward. Both spec and
quality review passed. The full suite predates only that naming delta; Task 5
will verify the full final tree. Quality noted a nonblocking direct-test gap for
the two legacy cap known-subtotal predicates; implementation exactly preserves
the existing predicate. No UI, DTO, ABI or provider change occurred in Task 2.

## Analytics execution baseline — 2026-09-09

The user approved subagent-driven execution. Worktree:
`/Users/taejunoh/Developer/LFG/needlbar/.worktrees/analytics-summary-first`.
The pinned vendor is `ecfb69497307b3bfbb5d9c25fc7d2fcc5c6dfefc`; its official
remote was retained after a command-scoped local object clone. Main's dirty vendor
and unrelated local artifacts were not modified. Before any implementation edits,
`make test` exited 0. Evidence:
`/Users/taejunoh/Developer/LFG/needlbar-analytics-baseline-20260909.log`.
The baseline is not evidence of an attribution fix.

### Task 1 interim aggregate evidence

One explicit live probe ran, with stdout validated in memory and stderr discarded.
Only one allowlisted numeric JSON object was retained; 32 non-JSON/untrusted stdout
lines were counted, not stored. Discarded stderr means absence of upstream errors
cannot be claimed. Evidence:
`/Users/taejunoh/Developer/LFG/needlbar-analytics-probe-20260909.log`.

This capture reported 434 normalized-timestamp-unavailable fragments (Claude 37,
Codex 397), 12 absent-path canonicalization outcomes, 12 stage-unknown discovery
failures and 0 mapped / 446 unmapped fragments. Timing observations overflowed by
161,414; fragment/model overflow and the vendor record-limit flag were zero.
These values are a later capture than the user's screenshot, not a discrepancy
against a fixed fixture. Source-level timestamp loss and generic discovery stage
are not resolved; no parser or attribution correction has been made.

Task 1 commits: `d8eca27` (probe) and `464011c` (automatic normal-build surface
guard). Spec and quality review both passed after correcting a missing automated
nonshipping check. Probe full `make test` exited 0; the guard's full suite also
exited 0 before the final generic-marker-only change, which passed fresh focused
behavior tests and normal build. Final-tree full verification is retained in Task 5.
Root independently reran `make bridge-archive-test` successfully and verified the
normal archive contains neither diagnostic nor test markers. Apple `nm` cannot
decode the Rust LLVM 22 objects; binary-safe marker checks and the gated/private
source contract are the explicitly documented substitute, not an nm success claim.

## Analytics summary-first design — 2026-09-08

The user approved the written design. The implementation plan separates the
one-shot Rust diagnostic, UI-free Core semantics, adaptive native layout, native
acceptance, and final serial gates. Main self-review corrected API/test routing,
layer ownership, mixed diagnostic units and fixture-versus-live evidence labels.
Planned commands are not evidence of completed implementation tests. Attribution
corrections still require evidence and a reviewed technical amendment.

User selected A (summary first), approved the detailed display rules and authorized
investigating the zero-repository result. The new design preserves the v0.2.2
local-only/manual-refresh contract and separates presentation improvements from
evidence-dependent attribution corrections. Read-only tracing explains the
repository-only summary, 418 missing-timestamp plus 12 discovery-unavailable
fragments, and conflated timing-overflow diagnostics. Provider-level timestamp
causes and discovery failure stages are not yet proven. A bounded aggregate-only
probe is the next technical investigation, after written design/plan review.

The earlier v0.3.0 documentation contract passed at committed `ca712d3`, and main
was pushed. That release/distribution task is complete; historical evidence below
describes the sequence leading to it.

## v0.3.0 final source verification — 2026-09-08

In a separate detached worktree at the immutable public tag, `make test`,
`make package`, and `make smoke` each exited 0. Swift reported 433 passing tests.
Log: `/Users/taejunoh/Developer/LFG/needlbar-v030-final-tag-gates.log` records
`TEST_EXIT=0`, `PACKAGE_EXIT=0`, `SMOKE_EXIT=0`. This ad-hoc local package was
not substituted for the independently verified public signed ZIP. The pinned
submodule was reused through a command-scoped local object-store clone; its
stored remote and gitlink were unchanged. The validation worktree is retained
at `/Users/taejunoh/Developer/LFG/needlbar-v030-final-tag` with its local build.

Public README and release-contract follow-up `0f5d935` passed its focused
contract gate and spec review. The public record uses the actual publication
date, 2026-09-08, rather than the plan's earlier anticipated date. No product
code, release tag or public assets changed in this documentation follow-up.
Final independent review found no distribution or contract regression; its
remaining condition is committing the coherent README/STATUS state and checking
that exact documentation tree before push. The existing non-fatal Swift warning
about `matching` being immutable is deferred, not changed in the public tag.

## v0.3.0 Homebrew Cask — 2026-09-08

Tap commit `ab144e7` adds only `Casks/needlbar.rb` to `taejunoh/homebrew-tap`.
It fixes version `0.3.0`, the verified public ZIP SHA below, macOS 14 minimum
and arm64, with no zap/trash, updater or script hooks. Spec and independent
quality reviews passed. Existing `claudebeat.rb` was unchanged.

Homebrew `6.0.18-113-gecbeb2e` style and online audit passed. This version
rejects audit-by-file-path, so a temporary local validation tap was used.
Installation with `--require-sha` and normal quarantine into
`/Users/taejunoh/Developer/LFG/needlbar-cask-apps.BCB2Nl` passed; host/widget
bytes matched the fresh public download. Version/build, architecture,
Developer ID/team/hardened runtime, strict signature, staple and Gatekeeper
checks passed on that installed app. The test Cask was uninstalled without
zap and the empty test app directory removed. User apps/settings were preserved.

`brew untap` hit Homebrew's `uninitialized constant Cask::CaskLoader` bug.
Only the newly created temporary tap checkout was moved out of Homebrew to
`/Users/taejunoh/Developer/LFG/needlbar-validation-tap-backup-20260908` for
recoverable cleanup; no other tap or installed Cask was removed. Official
`taejunoh/tap` was fast-forwarded, and `brew info --cask --json=v2
taejunoh/tap/needlbar` confirmed the published version, SHA and requirements.

Install: `brew install --cask taejunoh/tap/needlbar`.
Update: `brew upgrade --cask needlbar`. No in-app updater is implied.

## v0.3.0 Public Release Record — 2026-09-08

Tag: `v0.3.0`
Candidate commit: `32f6258f8b13db3d950c9bb74370a1b3da7c7290`
Public release URL: `https://github.com/taejunoh/needlbar/releases/tag/v0.3.0`
Public ZIP verification: passed
Public checksum sidecar verification: passed

ZIP SHA-256: `83949a1334cd49070ac2c33189b295c1f3949c5cd511dcf5faaf0f7f4f1f8ebc`.
CI `34130879665` and tagless validation `34167381950` succeeded at the exact
candidate. Distinct tag-push run `34168306068` independently rebuilt, signed,
notarized, stapled, validated and published its own ZIP plus checksum sidecar.
The annotated tag is fixed; failed earlier candidates were never tagged.

A fresh public download in
`/Users/taejunoh/Developer/LFG/needlbar-v030-public.RX0el1` passed the single
ZIP/sidecar record check, host/widget arm64-only and `0.3.0`/build `3`, one
embedded extension, and review/acceptance-fixture exclusion checks. Developer
ID team `3BMF4LM6TM` matches the previous public artifact. Host/widget strict
signature and hardened runtime, staple, Gatekeeper and isolated downloaded-app
smoke checks passed. The initial log wrapper had a zsh substitution error;
the affected assertion was rerun explicitly and passed, as did an independent
review's security checks. No whole-wrapper success is inferred from that error.
Evidence: `verification.log` in the download directory. Temporary smoke harness
was removed; user runtime, settings and credentials were preserved.

The signed release does not establish the still-pending native macOS 14 arm64
Widget Gallery/App Group or notification-permission acceptance. Settings
keyboard/drag/display/VoiceOver and Codex verifying-state acceptance remain
partial. Historical v0.2.2 records below remain unchanged.

## v0.3.0 local watcher-test synchronization — 2026-09-07

`b150e38` explicitly types the two fixture byte values as UInt64 and passed
focused review. The subsequent full local run compiled Swift successfully but
failed the existing `threeEventsInsideDebounceIntervalRequestOneUsageRefresh`
test (expected one refresh, observed zero). Log:
`/Users/taejunoh/Developer/LFG/needlbar-v030-fixture-candidate-test.log`.
The test waited for one active sleeper, which did not acknowledge all three
asynchronously delivered events before advancing its fake clock. The bounded
test-only correction acknowledges each debounce registration before sending
the next event, at unchanged virtual time. Production debounce is unchanged.

## v0.3.0 second candidate CI — 2026-09-07

CI `34112744059` at `66a82ae` passed both Rust Clippy checks and compiled
past the prior Darwin error. Its complete-project step then found two Swift
6.0.3 test-fixture errors in `MenuBarDashboardRendererTests.swift`: arithmetic
inferred as Int where optional UInt64 bytes were required. The bounded fix
explicitly converts those two fixture values; no production behavior changes.
Tagless run `34112751661` remained approval-pending and must not be used to
validate corrected sources. No successful candidate validation is claimed.

## v0.3.0 remote validation blockers — 2026-09-07

Candidate `31d1e9e9cbd3b7cec78d5b8d8aee0edf923c1f9e` was fast-forwarded to
main, passed the clean post-integration local full gate, and was pushed.
The user approved the protected release environment, but remote checks found
two pre-existing toolchain compatibility issues:

- CI run `34073610340` failed Rust 1.98 Clippy's
  `chunks_exact_to_as_chunks` lint in project analytics `correlation.rs`.
- Tagless release run `34073619635` failed Swift 6.0.3 compilation on
  `mach_task_self_` imported from Darwin in `MacSystemMetricsCollector.swift`.

Neither failure involves release credentials. The tagless run did not reach
packaging, signing, notarization or artifact upload. Local success did not
establish compatibility with the remote toolchains. The candidate is rejected;
the minimal source corrections require a new commit and independent validation.
No tag has been created. Existing main-worktree changes remain preserved.

Corrections: `ba36c4a` scopes legacy Darwin interoperability with
`@preconcurrency import Darwin`; `8f9a42b` replaces only the validated
three-field iteration with `as_chunks::<3>().0`. Swift parsing and targeted
Rust tests (40), project formatting and the CI Clippy command passed locally.
The local Clippy version is not the remote Rust 1.98 version; remote reruns
remain mandatory. No vendor formatting changes were made. Full local and
remote verification of the corrected candidate are not yet claimed here.

## v0.3.0 Task 2 — release source prepared — 2026-09-06

Commit `a789001` adds fixed v0.3.0 release notes, changes only the workflow's
release-notes body path, and describes v0.3.0 as prepared in README while
retaining the working public v0.2.2 ZIP and sidecar. Historical release records,
security boundaries and vendor revision remain unchanged. Full `make test`
passed (433 Swift tests), and package/smoke/narrow checks each explicitly exited
0. Logs: `/Users/taejunoh/Developer/LFG/needlbar-v030-task2-` followed by
`make-test.log`, `make-package.log`, `make-smoke.log`, `green-narrow.log`.

Spec review passed. Quality review identified future-public-state false passes:
bare record headings, retained old current links, prepared feature headings,
and stale install instructions. Test-only follow-ups `7a30668` and `52f03b8`
require bounded observed public evidence and state-specific README wording.
Targeted negative fixtures and restored narrow checks passed. Spec re-review
and final quality re-review approved the corrections with no remaining findings.
The post-integration full gate is still required, not an inferred success.
Follow-up logs use the same prefix with `followup-` and `rereview-` suffixes.
These documentation fields do not replace actual public artifact verification.

## v0.3.0 Task 1 — version contract verified — 2026-09-06

Commits `ee17562` and `7e8b072` set host/widget to `0.3.0` / build `3` and
separate current-version assertions from historical v0.2.2 README fixtures.
The real STATUS preparation/public-record checks remain enforced independently
of README. Spec review found their initial omission; the follow-up restored
them with negative missing-section/heading evidence. Spec re-review and
independent quality review both passed with no remaining findings.

RED version assertion and each of four independently changed plist fields
exited 1 with the expected mismatch; restored narrow checks exited 0. Fresh
post-review `make test` exited 0 (433 Swift tests and all standard gates).
Logs use `/Users/taejunoh/Developer/LFG/needlbar-v030-task1-` with suffixes
`red-version.log`, `mutation-host-version.log`, `mutation-host-build.log`,
`mutation-widget-version.log`, `mutation-widget-build.log`,
`status-contract-red.log`, `status-contract-final.log`, and
`full-reviewed.log`. No external distribution action occurred.

## v0.3.0 execution baseline — 2026-09-06

The user approved subagent-driven execution. Created branch
`codex/v030-release-homebrew` at `da2dc3e` in the corresponding isolated worktree.
Remote submodule cloning failed twice; a command-scoped URL rewrite cloned the
same pinned commit from the existing verified Settings worktree's object store.
The stored origin remains the original GitHub URL, and the gitlink remains
`ecfb69497307b3bfbb5d9c25fc7d2fcc5c6dfefc`. Main's dirty vendor was not changed.
Fresh baseline `make test` exited 0, including all standard Rust/vendor/Swift/
asset/widget/package/notarization-shell gates. Log:
`/Users/taejunoh/Developer/LFG/needlbar-v030-baseline.log`.

## v0.3.0 release implementation plan — 2026-09-06

The user approved the written design. The six-task plan covers version/history
contracts, release source, exact-candidate tagless validation, independent tag
publication and public-download verification, the external Cask, and final
evidence. Self-review corrected document/code formatting, task dependencies,
candidate branch naming, prepared/public wording, runtime-derived checksums,
and preservation of production Settings preview versus test-host exclusion.
No implementation or external distribution action was run while planning.

## v0.3.0 release and Homebrew design — 2026-09-06

The user selected current-feature v0.3.0 distribution rather than adding the
existing v0.2.2 artifact to Homebrew, then approved tagless signed validation
followed by public release and Homebrew. The written design freezes current
features and reuses the protected release pipeline. No implementation, version
bump, workflow run, public tag or external tap write occurs in this checkpoint.
The latest existing public artifact remains v0.2.2. The intended command is
`brew install --cask taejunoh/tap/needlbar`, available only after the verified
v0.3.0 artifact and Cask have actually been published.

## README and local reinstall — 2026-09-06

The README now describes the merged Module Studio sidebar, independent surface
visibility, shared order/metrics and passive preview. Old Settings screenshots
are no longer presented as the current interface; the dashboard image remains.
No new Settings screenshot or expanded native acceptance is claimed.

`make package` and `make smoke` both exited 0 from the clean Settings worktree
at `7417c14` (the same application sources as main). Logs are
`/Users/taejunoh/Developer/LFG/needlbar-reinstall-package-20260906.log` and
`needlbar-reinstall-smoke-20260906.log`. This is an ad-hoc development build,
not a replacement public release. Smoke briefly runs production refresh paths.
The existing runtime app was backed up at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/reinstall-20260906.4rhUGV/Needlbar.app`.
The exact old runtime PID was checked before TERM, then the app at
`/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app` was replaced
and relaunched. Source and installed executable SHA-256 both equal
`206315ddd374b7eb8a0c6e09cea9ee97b0f572aea2c0261322a57167d1d8fbdc`;
strict signature verification passed. No defaults or credentials were reset.
The user also authorized pushing main; remote synchronization is checked after
this documentation commit, not inferred from the local commit.

## Local integration — 2026-09-06

The user requested merge. `main` fast-forwarded to `7417c14` without conflicts.
The pre-merge full log completed all gates (433 Swift tests in 19 suites), but
its shell wrapper errored afterward on zsh's read-only `status` variable; that
wrapper exit is not recorded as a clean verification exit. A fresh post-merge
`make test` exited 0: 433 Swift tests in 19 suites plus all Rust/vendor/asset/
widget/package/notarization shell gates. It ran against the identical committed tree in the clean
Settings worktree, because main's pre-existing vendor checkout differs from
the pinned submodule. No vendor checkout/reset was performed. Existing `.logs/`
and brainstorming files are preserved. No push or installation was performed.
Log: `/Users/taejunoh/Developer/LFG/needlbar-settings-postmerge-20260906.log`.
Normal worktree cleanup was refused because the worktree contains submodules;
no forced removal was attempted. The merged feature branch and its worktree
are retained. This retention is not an incomplete merge.

## Task 7 — standalone review host and action-state observations — 2026-09-06

Starting checkpoint: `40b295c`. The user approved the separate normal-AppKit
executable. Its bounded implementation/verification contract is recorded in
`docs/superpowers/plans/2026-09-06-settings-native-review-host.md`.
Fresh baseline `make swift-test SWIFT_TEST_FILTER=settingsStudioActionFixtures`
passed (exit 0, one test, 0.038 seconds;
`/Users/taejunoh/Developer/LFG/needlbar-settings-review-host-baseline.log`).
Architecture review selected a review-only support target and opt-in executable
using existing public APIs, with no product visibility changes or production
side effects. The review-only support/executable targets are implemented; the
production executable dependencies and installed application are unchanged.
`make settings-native-review` explicitly starts the bounded review app. Normal
AppKit `application.run()` owns its loop, outside Swift Testing, so asynchronous
login/export state updates now progress while the windows remain open.

The launch-validation test first failed because the validator did not exist.
After implementation, `make swift-test SWIFT_TEST_FILTER=settingsStudio` passed
(4 tests, including the default-skipped native test), the product build passed,
and direct invocation without arguments exited 64. Root independently confirmed
the refusal. Spec review passed after adding the Make target to `.PHONY`;
independent code-quality review found no findings. Both review targets use only
public product APIs and remain outside the packaged production executable.

Native host PID 91483 opened light/default and dark/minimum real Settings windows.
In the dark minimum window, Claude idle, launching, awaiting-browser, verifying,
connected and rejected states were observed. Codex idle, launching,
awaiting-browser, connected and rejected states were observed; its verifying
transition is in the state log but its UI was not captured during that phase.
In-flight login buttons were disabled and became enabled on completion/failure.
Export busy (disabled button), Exported, and Could not export snapshot states
were observed. No external login, account, save panel or file writer ran.
Both owned windows were closed; the process exited 0 and PID 91483 was absent.
The close tool's post-action AX error was not treated as a failed close or retried
after process completion. Keyboard/drag, display changes, VoiceOver and the
remaining page/tab matrix are still not accepted; no system preferences changed.

Native log: `/Users/taejunoh/Developer/LFG/needlbar-settings-review-host-native.log`.
Window-only captures: `/Users/taejunoh/Developer/LFG/needlbar-settings-review-native-qa.WOl5Is/`
(`claude-launching/awaiting/verifying/connected/failed.png`,
`codex-launching/awaiting/connected/failed.png`, and
`export-busy/success/failed.png`). These are fixture observations, not real-account
or installed-app acceptance. An independent six-image success/failure review
found no clipping, overlap or important readability issue.

Fresh final gates completed serially with exit 0:

- `make test`: 433 Swift tests in 19 suites (the opt-in native test remains
  skipped by default), plus Rust/vendor, provider assets, widget, packaging and
  notarization shell contracts. Log: `needlbar-settings-review-host-full.log`.
- `make acceptance-test`: 9 tests in 1 suite; this is not macOS 14 native
  evidence. Log: `needlbar-settings-review-host-acceptance.log`.
- `git diff --check`: exit 0. Logs are under `/Users/taejunoh/Developer/LFG/`.

No production installation, integration or release action was taken. Main's
dirty vendor and unrelated untracked directories were preserved.

## Task 7 follow-up — action fixtures and native-host boundary — 2026-09-06

Starting checkpoint: `8610153`. Added test-only external-boundary doubles for
the real ProviderLoginCoordinator, SnapshotExportController and SettingsActions.
Both providers traverse idle → launching → connected, then retry → rejected;
export traverses exporting → exported, then exporting → failed. The helper
returns empty captures, uses an inert command runner/destination presenter and
an inert export action: no executable, browser, save panel, credentials or files
are accessed. The focused state-propagation test passed (exit 0, one test,
0.035 seconds; `needlbar-settings-studio-action-fixtures-unit.log` in LFG).

The inert native review was rerun and closed normally (exit 0, one test,
119.430 seconds; `needlbar-settings-studio-native-interaction.log`). Tab moved
focus between lists after a restore attempt, but keyboard button activation was
not established. A synthetic drag did not produce a configuration/order change;
this is not a drag pass or sufficient evidence of a product defect. A requested
manual focus assist was superseded when the temporary windows were closed.

Injecting real asynchronous coordinators into that host exposed a test-harness
limitation: the UI remained at Starting sign-in with a disabled button until
the AppKit loop ended. Queued state changes then ran. The combined run also
starved the new automated test and exited 2 (`native-actions.log`). A yielding
manual event-pump experiment exited 0 without a Swift Testing completion footer
(`native-actions-yielding.log`); that is **not** a pass. Both experiments were
reverted, and the committed inert native host is unchanged. All temporary
review processes/windows have ended. Do not reuse these failed experiments as
connected/failure/export-state native acceptance evidence.

Repeated event-loop experiments are stopped at this checkpoint. A separate
native review executable with a normal AppKit main loop is the proposed next
approach; it must retain isolated defaults, passive snapshots and the inert
external boundaries. No production code, installation, push or release changed.
The previous native matrix remains partial. The first full gate run
(`needlbar-settings-studio-actions-full.log`) exited 2: only the new fixture test
failed, because its two-second wall-clock budget expired behind concurrent
MainActor layout tests. Other UI tests took over five seconds in that same log.
Its bounded wait now counts observation opportunities and stops on a required
assertion instead of continuing into dependent checks after a timeout.

Fresh final verification completed serially with exit 0:

- `make test`: 432 Swift tests in 19 suites, including the opt-in native review
  skipped by default; all standard Rust/vendor/asset/shell gates passed.
  Log: `needlbar-settings-studio-actions-full-confirmed.log` in LFG.
- `make acceptance-test`: 9 tests in 1 suite, not macOS 14 native evidence.
  Log: `needlbar-settings-studio-actions-acceptance.log` in LFG.
- `git diff --check`: exit 0. Existing linker warnings remain.

Do not use the initial full log as a passing gate. Only the new action-fixture
test file and this status record changed; the native host and product code are
unchanged from `8610153`. Main's dirty vendor and unrelated untracked directories
were preserved.

## Settings Module Studio — Task 7 regression/native checkpoint — 2026-09-06

Task 6 commit: `80ac292`. Expanded isolated migration cases for missing,
malformed, empty and valid surface values, non-Boolean provider values, old
enabled flags, saved usage/cost metrics, noncanonical/invalid orders and read-only
getters (zero notifications). Both compact-reset directions are covered.

The matrix found an existing order-validation gap: a complete reordered array
plus an unknown identifier incorrectly retained its order. Two RED assertions
failed; raw-count validation now enforces the approved canonical fallback.
Native inspection then found collapsed settings rows and SwiftUI overwriting
the AppKit window minimum. Reproducible layout tests failed before correction.
Settings now uses full-width rows/right-aligned controls, an explicit sidebar
accessibility label and an AppKit content container around the hosting view.
The container keeps SwiftUI from rewriting window size bounds, consistent with
[Apple's hosting-view sizing contract](https://developer.apple.com/documentation/swiftui/nshostingview/sizingoptions).
These are deliberate small production corrections discovered in Task 7, beyond
the plan's expected tests/documentation-only file set; no new feature was added.

Fresh serial verification (Cargo environment sourced):

- `make swift-test SWIFT_TEST_FILTER=SettingsStudio`: exit 0; 22 declared tests
  in 2 suites, including the opt-in native review test skipped by default.
- `make test`: exit 0; Swift Testing reported 431 tests in 19 suites (the same
  single opt-in skip), plus Rust, vendor, assets and packaging shell gates.
- `make acceptance-test`: exit 0; 9 tests in 1 suite. This is fixture coverage,
  not macOS 14 native acceptance.
- `git diff --check`: exit 0. Existing deployment-target linker warnings remain.

Final gate logs use prefix
`/Users/taejunoh/Developer/LFG/needlbar-settings-studio-task7-` and suffixes
`focused-final.log`, `full.log`, `acceptance.log`. RED evidence is `red.log`
(two invalid-order issues) and `layout-red-final.log` (row width/window minimum).
Earlier layout-probe attempts (`layout-red.log`, `layout-red-attached.log`) were
unsuccessful test scaffolding, including a signal 11 during temporary window
teardown, not production crash evidence. They are superseded by the measured
Layout probe and `layout-green-final.log`.

### Native evidence and remaining boundary

The opt-in `settingsStudioNativeReview` test creates two real Settings windows
with one generated UserDefaults suite, empty/passive snapshots, inert
`SettingsActions`, and a denied fake notification client. It does not start
AppDelegate, collection, provider refresh, the notification service, export
writers or external links. Both windows close and the suite is removed at exit.
The native host is skipped in ordinary gates; a timeout is a failure, not a pass.

Initial AX inspection failed despite granted permissions because the test host
lacked an AppKit event loop. Only that exact temporary test process was stopped.
The review host now runs a bounded AppKit loop; no permission toggle was changed.
The first working review exposed the above layout defects. The corrected run
(`needlbar-settings-studio-native-review-final.log`) exited 0, one opt-in test,
and recorded content/minimum sizes 960×720/760×560 and 760×560/760×560.
Actions were evaluated from returned state/screenshots, not merely tool success.
After the final picker/connection-row alignment adjustment, the opt-in host ran
again (`needlbar-settings-studio-native-review-polish.log`): exit 0, one test,
73.094 seconds. The minimum-size Claude pane was inspected with the picker
right-aligned and connection row padded. Closing the last fixture window ended
the host normally; the tool's subsequent AX read sometimes reported no window,
so no close action was repeated after the process/test had finished.

| Acceptance item | Observed result / remaining work |
| --- | --- |
| Default/minimum window | Light 960×720 and dark 760×560 content captured; full-width CPU/Network rows and unclipped controls observed. Automated minimum retention passed. |
| Screen changes | Pure geometry covers small/offset screens; real drag/resize across displays remains unobserved. |
| Navigation | All 11 sidebar pages opened; Menu bar/Dashboard and system/provider Alerts content changes observed. Preferences had no duplicate tabs. Not every page/tab combination was manually exercised. |
| Typography/appearance | Light Layout and dark minimum module/provider pages inspected with official marks. VoiceOver and full keyboard traversal remain unobserved; the tool omitted labels for some SwiftUI controls, so source labels alone are not an accessibility pass. |
| Visibility | CPU menu off/dashboard on observed before layout correction; Claude dashboard off/menu on observed after correction. Automated consumer/editor isolation also passes. |
| Order/reset | CPU down moved RAM first in both the editor and the other window's passive preview; recorded configuration confirms shared order. Compact reset is covered automatically; keyboard reorder and drag remain unobserved. |
| Provider state | Standalone follow-up above adds Claude/Codex in-flight, connected and rejected fixture observations. Codex verifying UI phase remains unobserved. Cursor Spending-only pane inspected. These are not real sign-in acceptance. |
| Data/privacy | Data pane and privacy copy inspected; no credential/IP/source-path data displayed. Standalone follow-up adds busy/success/failure with an inert exporter; no real file was exported. |
| Notifications | Global-only preference and provider Alerts navigation inspected; no system threshold controls. Permission requests/notification submission were not invoked. |
| Preview | Neutral missing values and cross-window order update observed. No fixture percentages or proposed style controls shipped. |
| Dashboard regression | Existing automated panel identity/resize/anchor/scroll/dismissal coverage passed. No production dashboard was opened for this Settings review. |

Safe window-only captures are retained outside the repository at
`/Users/taejunoh/Developer/LFG/needlbar-settings-studio-qa.DfiRG1/`:
`layout-default-light.png` (1920×1504), `cpu-minimum-dark.png`,
`network-minimum-dark.png`, `data-scrolled-minimum-dark.png`, and
`claude-minimum-dark.png` (each 1520×1184).
The native captures are fixture-state observations, not installed-app or account
acceptance. CI, push, merge, installation, signing, release and macOS 14 native
acceptance remain unperformed. Main's dirty vendor and unrelated untracked
directories were preserved. Do not claim full Phase 1 native acceptance or
Stats feature parity from this checkpoint.

## Settings Module Studio — Task 6 — 2026-09-06

Task 5 commit: `c49dbfa`. Settings now receives passive snapshots from the existing
MenuBarController reconciliation path. The resizable window starts at 960×720
content points, uses a screen-bounded 760×560 minimum, and fits its frame to the
usable screen. In addition to the plan's display-topology observer, it observes
its own screen changes so moving between existing displays also updates bounds.
No refresh stream, timer, login, or system collector was added.

Geometry and controller RED commands exited 2 for the absent APIs. GREEN
SettingsStudio passed 11 tests in 2 suites; MenuBarController passed 34 tests.
The first complete full log records all gates passing; its command completion
handle was unavailable after context continuation, so `make test` was rerun
serially for a directly observed exit 0: 420 Swift tests in 19 suites, plus all
standard gates. `git diff --check`: exit 0. Logs use prefix
`/Users/taejunoh/Developer/LFG/needlbar-settings-studio-task6-`, including
`red.log`, `integration-red.log`, `green.log`, `controller.log`, `full.log`, and
`full-confirmed.log` (authoritative full exit). Native inspection and CI remain
unverified; no install, push, merge, signing or release occurred.

## Settings Module Studio — Task 5 — 2026-09-06

Task 4 commit: `f0c55b1`. Replaced the grouped Form/fixed-width Settings root
with the approved sidebar, page headings, per-page tabs and configuration panes.
Preserved connection/export/notification action helpers and top-aligned provider
marks. The extracted editor is StateObject-owned. Configuration notifications
refresh it on the main run loop. Added the passive existing-renderer preview;
controller delivery is still Task 6. Removed only the retired legacy view and
updated existing brand/appearance hosting coverage for the new components.

RED exited 2 for the missing preview type. Focused SettingsStudio GREEN exited 0
(10 tests in 2 suites); Settings filter exited 0 (17 tests in 3 suites);
`make test` exited 0 (418 Swift tests in 19 suites and standard gates).
`git diff --check`: exit 0. Log prefix:
`/Users/taejunoh/Developer/LFG/needlbar-settings-studio-task5-`, suffixes `red.log`,
`green.log`, `settings.log`, `full.log`. Native visual inspection, installation,
push, merge and release remain unperformed.

## Settings Module Studio — Task 4 — 2026-09-06

Added page/tab policy, native sidebar/sections/toggles, and configuration panes
with surface-specific visibility, shared order/metric, explicit reorder buttons,
and existing Network IP switches. Moved shared Settings labels out of the legacy
view. Unsupported style/threshold controls are absent. Shell wiring remains Task 5.

RED exited 2 for missing navigation types. The first GREEN attempt hit a Swift
6.3.3 IRGen compiler crash in the configuration pane's direct Boolean setter
references. Replacing just those references with explicit closures (the existing
view's pattern) resolved it; no toolchain or deployment setting changed.
Final focused `make swift-test SWIFT_TEST_FILTER=SettingsStudio`: exit 0, 9 tests
in 2 suites. `make test`: exit 0, 417 Swift tests in 19 suites and all standard
gates. `git diff --check`: exit 0. Log prefix:
`/Users/taejunoh/Developer/LFG/needlbar-settings-studio-task4-`, suffixes `red.log`,
`green.log` (compiler crash), `green-final.log`, `full.log`.
No native visual/interaction acceptance, install, push, or release is claimed.

## Settings Module Studio — Task 3 — 2026-09-06

Task 2 is committed as `6445fe5`. Extracted `SystemMonitorSettingsModel` into
its own file. Visibility and compact-default edits target one explicit surface;
module/provider order, provider metric and IP flags retain their existing scope.
The old view remains temporarily in place until the Task 5 shell replacement;
this intermediate branch is not ready for installation or native UI acceptance.

RED: new editor tests failed on missing surface arguments before the change.
GREEN: `make swift-test SWIFT_TEST_FILTER=SettingsStudio` exited 0 (8 tests in
2 suites); `make swift-test SWIFT_TEST_FILTER=Settings` exited 0 (15 tests in
3 suites). `make test` exited 0 (416 Swift tests in 19 suites and all standard
gates), and `git diff --check` exited 0. Logs have prefix
`/Users/taejunoh/Developer/LFG/needlbar-settings-studio-task3-` and suffixes
`red.log`, `green.log`, `settings.log`, and `full.log`.

Root reviewed the scoped changes under the approved execution exception;
independent agent review remains unavailable due usage limits and is not claimed.
No background scheduler, login, notification, export, Rust or ABI code changed.
Tasks 4–7, native UI inspection, and all integration/release decisions remain.

## Settings Module Studio — Task 2 — 2026-09-06

Task 1 is committed as `f304eb8`. Menu-bar text and segment rendering now read
menu visibility, while dashboard module/provider rows read dashboard visibility.
The new test first failed with three expected cross-surface assertions, then
passed after the focused consumer changes. Existing formatting, provider order,
empty-state handling and panel behavior remain unchanged.

Serial verification: `make swift-test SWIFT_TEST_FILTER=SettingsStudio` (7 tests),
`make swift-test SWIFT_TEST_FILTER=renderer` (10),
`make swift-test SWIFT_TEST_FILTER=dashboard` (33), and `make test` (415 Swift
tests in 19 suites plus all standard gates) each exited 0. `git diff --check`
exited 0. Logs: `/Users/taejunoh/Developer/LFG/needlbar-settings-studio-task2-`
with `red.log`, `green.log`, `renderer.log`, `dashboard.log`, and `full.log` suffixes.
Native Settings and installed application are unchanged; this is not UI acceptance.

## Settings Module Studio — Task 1 — 2026-09-06

Created the isolated worktree at `.worktrees/settings-module-studio` from
`9f1fefa` and initialized its submodule at the committed `ecfb694` pin. The main
checkout's vendor state and unrelated files were not changed. No reset credit
was used. Root execution follows the user's explicit role-rule exception.

Core now persists separate menu/dashboard module sets and provider flags.
Legacy getters remain read-only, explicit writes leave legacy keys untouched,
and source-compatible shared setters plus legacy JSON decoding remain available.
Malformed numeric/string provider flags fall through to valid legacy Booleans.
No renderer or native Settings layout change is included in Task 1.

Verification (Cargo sourced before each Make invocation):

- Baseline `make test`: exit 0; Swift 408 tests in 17 suites.
- Task 1 RED `make swift-test SWIFT_TEST_FILTER=SettingsStudioConfiguration`:
  exit 2, expected missing new visibility members before implementation.
- Same focused GREEN: exit 0; 6 tests in 1 suite.
- Task 1 `make test`: exit 0; Swift 414 tests in 18 suites, plus Rust, vendor,
  provider assets, widget, packaging and notarization-shell contract gates.
- `git diff --check`: exit 0.

Logs are `/Users/taejunoh/Developer/LFG/needlbar-settings-studio-baseline.log`
and sibling `needlbar-settings-studio-task1-{red,green,full}.log` files.
Existing macOS 26.5-object/macOS 14-link warnings remain; this is current-host
automated evidence, not macOS 14 or native Settings acceptance. No installation,
production preference change, push, merge or release was performed.

## Settings Module Studio — Phase 1 plan — 2026-09-05

The user approved the written specification. The implementation plan contains
seven ordered tasks: value/migration, surface consumers, Settings editor,
native components, shell/actions/preview, controller/window integration, and
regression/native verification. The root completed planning after both
configured subagents hit usage limits. Application files were read only to
resolve actual symbols and test dependencies; no application code was edited.

Self-review covered specification mapping, source symbol consistency, retained
brand-surface tests, existing fixed-width test updates, passive snapshot delivery,
and the existing macOS-14-only acceptance harness boundary. Test commands and
code blocks in the plan are intended implementation steps, not executed results.
Execution must obtain fresh baseline and RED/GREEN evidence. If native Settings
interaction cannot be safely observed, its gate remains pending rather than
being inferred from test-host layout results.

## Settings Module Studio — visual approval — 2026-09-05

The user approved the revised module-oriented Settings mockup after comparing
Stats screens. The design uses a sidebar, larger headings and aligned setting
rows, display-style previews, and context-specific Menu bar / Dashboard / Alerts
tabs. Independent module and AI-provider visibility for menu bar and dashboard
was also approved; order and provider display metrics remain shared.

The approved visual artifact is archived at
`docs/superpowers/mockups/2026-09-05-settings-module-studio.html`; research and
existing-capability boundaries are recorded in
`docs/research/2026-09-05-settings-ui-review.md`.

Browser-only checks observed CPU style selection, distinct tab contents,
threshold-input enablement, Network navigation, and Layout's two surface tabs.
These are mockup observations, not native app or implemented-feature evidence.
The mockup uses example data and does not modify preferences, accounts,
permissions, or collection schedules. `NEW` proposals are not shipped features.

This checkpoint is documentation/design only. No application build, installation,
runtime configuration change, or release is part of it. Historical verification
records below retain their original limitations.

## Provider brand icons Task 5 — full verification and bounded native evidence — 2026-09-04

Provider brand icon work is recorded in `1f816ed`, `f3c7134`, `ee60557`, `8ef51d3`, `bd68273`, `0240be9`, `70521cb`, and `c8c9c69` (with design/documentation commits `fe21f95` and `3b3880b`). Fresh serial gates ran from `/Users/taejunoh/Developer/LFG/needlbar/.worktrees/provider-brand-icons`, sourcing `/Users/taejunoh/.cargo/env` before every Make invocation. Complete unredacted command logs are retained outside the repository at `/Users/taejunoh/Developer/LFG/needlbar-provider-brand-icons-task5-20260904/`:

- Focused `swift-test` with the literal filter `providerBrand|dashboard|overview|authentication|providerVisibility|providerReorder`: exit 0; Swift Testing reported 55 tests in 6 suites (the XCTest compatibility footer reported 0 tests). Log: `02-focused-swift-final.log`. An earlier malformed unescaped-pipe attempt is retained separately as non-gate diagnostic `01-focused-swift.log` and is not evidence.
- `make test`: exit 0; Swift Testing reported 405 tests in 17 suites, the vendor tokscale run reported 1,376 passed, 0 failed, and 1 ignored, and the Rust workspace, provider-brand asset, widget-extension, package, and notarization-shell contracts completed. Log: `03-make-test.log`.
- `make package`: exit 0; provider assets were verified in the exact packaged bundle, and the build-stage `.build/widget-extension/NeedlbarWidgetExtension.appex` signature was valid on disk and satisfied its designated requirement. Log: `04-make-package.log`. This is intentionally distinct from the later final embedded-widget check below.
- `make smoke`: exit 0; both exact app and embedded-widget `Info.plist` checks passed. Log: `05-make-smoke.log`.
- `git diff --check`: exit 0. Log: `06-git-diff-check.log`. `git status --short`: exit 0 and empty before this documentation-only change. Log: `07-git-status-short-pre-docs.log`.

The exact production-configured development bundle considered for bounded native inspection was `/Users/taejunoh/Developer/LFG/needlbar/.worktrees/provider-brand-icons/dist/Needlbar.app`; its executable is `/Users/taejunoh/Developer/LFG/needlbar/.worktrees/provider-brand-icons/dist/Needlbar.app/Contents/MacOS/Needlbar`, SHA-256 `3d2983e7b4584b92f41a6f1c43db069eb4fcb7bc2709ddbdea79800a222a0d9b`. At the exact-PID inspection time, it had zero live PIDs and therefore zero exact-PID CoreGraphics on-screen windows. The sanitized capture set is empty (no capture paths or dimensions): a full-desktop capture was never used, and no app-window-only capture can exist without an exact target window. Exact-PID/CoreGraphics evidence is retained in `09-native-exact-pid-coregraphics-final.log`; the superseded string-syntax diagnostic `08-native-exact-pid-inspection.log` is retained for audit only and is not evidence. The final embedded widget at `dist/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex` was separately checked after packaging: `codesign --verify --deep --strict` and `codesign -d -r-` both exited 0. That final-bundle evidence, including the designated requirement CDHash, is `13-final-embedded-widget-signature.log`.

Automated packaging evidence confirms that the exact bundle carries `provider-brand-claude.png` (937×937 px), `provider-brand-openai-blossom.png` (716×716 px), and `provider-brand-cursor-2d.png` (1401×1597 px); the final packaged PNG metadata command and its exit 0 are retained in `15-final-packaged-brand-png-metadata-final.log`. This is static bundle evidence, not a native visual observation. The safe native scope observed no dashboard, Overview, provider-detail, Settings/provider-display, or Connections window. Accordingly, orange Claude, monochrome OpenAI Blossom/Codex, monochrome Cursor, 18-point optical alignment, 312-point width, content-height/anchor behavior, scrolling, outside-click dismissal, and both light/dark native appearances are all explicitly unobserved. No login, Cursor Spending, external action, or account/credential action was clicked or invoked.

The required smoke gate briefly launches and terminates the exact production-configured development bundle. Its production lifecycle schedules usage and quota refreshes, so this checkpoint cannot truthfully assert that no runtime fetch occurred during that mandatory smoke interval; no separate manual production launch or UI interaction was performed. This is the retained concern and the reason native visual acceptance is not claimed. No public/release app or widget, persisted provider/display setting, credential, push, merge, notarization, or release was changed; packaging only rebuilt the scoped development bundle and its embedded development widget. Native macOS 14 acceptance remains unobserved. Documentation-follow-up diff/status evidence is sequenced as `16-git-diff-check-pre-followup-commit.log`, then post-commit `17-git-diff-check-post-followup-commit.log` and `18-git-status-short-post-followup-commit.log`; each records command, CWD, HEAD, start/end, and exit status.

## Adaptive system-dashboard sizing Task 6 — documentation checkpoint — 2026-09-03

Adaptive sizing implementation and verification commits are `9a00c5b`, `7571846`, `3326d6b`, `6cbb50b`, `7d2d005`, `defe6dc`, and `46d9f0c`, followed by documentation commits `eb29706` and `7e50ca5`. The final implementation fix `46d9f0c` aligns the Settings copy with dashboard visibility. Scoped implementation/review work retained the approved visibility, measurement, frame-only resize, and presentation boundaries.

Final gates ran serially from `/Users/taejunoh/Developer/LFG/needlbar/.worktrees/adaptive-dashboard-sizing`, with Cargo sourced before every Make command:

- Focused `swift-test` (`dashboard|SystemDashboard|MenuPanel|MenuBarController|Fable|Popover|AcceptanceFixture`): exit 0, 97 tests in 5 suites. Log: `/Users/taejunoh/Developer/LFG/needlbar-adaptive-dashboard-sizing-qa/01-swift-test-final.log`.
- `acceptance-test`: exit 0, 9 tests in 1 suite. Log: `/Users/taejunoh/Developer/LFG/needlbar-adaptive-dashboard-sizing-qa/02-acceptance-test-final.log`.
- `make test`: exit 0, Swift 389 tests in 15 suites; the vendor tokscale run reported 1,376 passed, 0 failed, and 1 ignored; the Rust workspace, contract suites, widget, package, and notarization shell contracts passed. Log: `/Users/taejunoh/Developer/LFG/needlbar-adaptive-dashboard-sizing-qa/03-make-test-final.log`.
- `make package`: exit 0; the packaged widget signature was valid on disk and satisfied its designated requirement. Log: `/Users/taejunoh/Developer/LFG/needlbar-adaptive-dashboard-sizing-qa/04-make-package-final.log`.
- `make smoke`: exit 0; both app and widget `Info.plist` checks passed. Log: `/Users/taejunoh/Developer/LFG/needlbar-adaptive-dashboard-sizing-qa/05-make-smoke-final.log`.
- `git diff --check`: exit 0. Log: `/Users/taejunoh/Developer/LFG/needlbar-adaptive-dashboard-sizing-qa/06-git-diff-check-final.log`.
- `git status --short`: exit 0 and empty. Log: `/Users/taejunoh/Developer/LFG/needlbar-adaptive-dashboard-sizing-qa/07-git-status-short-final.log`.

The exact packaged development executable inspected was PID `58200` at `/Users/taejunoh/Developer/LFG/needlbar/.worktrees/adaptive-dashboard-sizing/dist/Needlbar.app/Contents/MacOS/Needlbar`. The sanitized native captures are `/Users/taejunoh/Developer/LFG/needlbar-adaptive-dashboard-sizing-qa/native/all-enabled-dark.png` (680×1736 px = 340×868 pt; SHA-256 `2c299350c34157801c1784fe9aa56cd83e04083985aee32ceee8238d88c431b3`), `/Users/taejunoh/Developer/LFG/needlbar-adaptive-dashboard-sizing-qa/native/restored-compact-dark.png` (680×874 px = 340×437 pt), and `/Users/taejunoh/Developer/LFG/needlbar-adaptive-dashboard-sizing-qa/native/settings-copy-and-controls.png` (1040×1504 px). The all-enabled capture shows every CPU, RAM, disk, network, battery, and AI row plus the complete Claude/Codex/Cursor and Fable content at the 340-point width. The captured configuration-state transition and resulting geometries show the compact restored state without empty trailing space; direct Settings UI toggle interaction remains unobserved because the accessory-app focus prevented a reliable control interaction check.

Native evidence confirms the stable bottom edge and panel anchor, ordinary numeric updates without width movement, and outside-click dismissal. The dark all-enabled capture is sanitized and contains no credentials, account identifiers, IP addresses, raw provider payloads, or full-desktop content. The complete pre-acceptance configuration snapshot—including system visibility/order, provider visibility/metric/order, and both IP toggles—was restored. The public release app, old development apps, widgets, credentials, persisted defaults, push, merge, and release state were left untouched.

Limitations are explicit: Settings UI toggle interaction due the accessory-app focus limitation, short-screen scrolling, provider external actions (including browser login and Cursor Spending), forced native stale/error/authentication states, tooltip/accessibility interaction, and native macOS 14 acceptance were not observed. Automated short-screen and accessibility coverage must not be presented as native evidence. The exact continuation point is parent-agent review/integration of this documentation commit; macOS 14 acceptance remains a separate deferred maintainer gate.

## Menu-bar implementation baseline — 2026-09-03

The user approved execution of all four tasks through the subagent workflow.
The existing isolated worktree and branch were retained. Before application
edits, plain `make test` returned exit 0: Swift 345 tests / 12 suites and the
Rust, vendor, widget, package, and notarization shell contracts passed.
Log: `/Users/taejunoh/Developer/LFG/needlbar-menubar-baseline-20260903.log`.
Submodule initialization returned exit 0 without changing the pinned revision.
Existing macOS 26.5 object / macOS 14 link warnings remain; this current-host
baseline is not native macOS 14 acceptance. Task 1 implementation is next.

## Menu-bar Task 1 — raw segments

Commit `488ef94` adds typed raw label/value segments and cached text candidates,
with existing legacy rendering unchanged. Missing-member RED was captured
before production changes; focused GREEN passed 15 tests. Plain `make test`
returned exit 0 (Swift 349 tests / 12 suites plus the normal contracts).
Logs are under `/Users/taejunoh/Developer/LFG/needlbar-menubar-task1-` with
suffixes `red.log`, `focused.log`, and `full.log`. A duplicate focused invocation
was canceled while waiting for the SwiftPM lock; the reported GREEN and full
gates subsequently ran serially. Independent spec and quality reviews passed
with no actionable findings. Task 2 measured fitting/drawing is next.

## Menu-bar Task 2 — measured layout and image

Commit `66e7ccd` adds measured CoreText layout and transparent template bitmap
drawing. The starting 7.5-point regular / 11-point semibold monospaced-digit
fonts fit a 22-point height on this host without tuning. Native installation
is still pending Task 3. Raw segment/legacy/provider behavior is unchanged.

Missing-API RED was captured by compiling both new test files in one target.
Focused GREEN passed layout 7 tests, image 1 test with 2 scale arguments, and
renderer 15 tests. Plain `make test` returned exit 0 (Swift 357 tests / 14
suites and the normal contracts). Logs: `/Users/taejunoh/Developer/LFG/` prefix
`needlbar-menubar-task2-`, suffixes `red-layout.log`, `layout.log`, `image.log`,
`renderer.log`, `full.log`. Two faulty fixture expectations were corrected:
the oversized value must actually be 100 digits, and compact-label testing
must establish a genuine narrower compact candidate. No clipping assertion
was relaxed. Initial spec review found that the common fixed glyph repertoire
was missing from both vertical bands. A new behavioral RED reproduced changing
baseline Y with different glyphs. The correction now passes layout 8 tests and
the 1x/2x image checks, including 22-point height; repeat full verification and
independent re-review completed with no remaining findings. Commit `da513fd`
stabilizes both role bands and returns Task 2 helpers to internal visibility.
Fresh final focused checks passed layout 8 tests and image 1 test / 2 scales;
plain `make test` returned exit 0 with Swift 358 tests / 14 suites and all
normal contracts. Final log: `needlbar-menubar-task2-revision-full.log` under
`/Users/taejunoh/Developer/LFG/`. Task 3 native button integration is next.

## Menu-bar Task 3 — existing status button integration

Commit `cfee2d4` installs the measured image through the existing status-bar
button and retains bounded text/icon fallbacks. No status item, timer, provider
behavior, or settings surface was added. Missing-presenter RED was captured.
Focused GREEN passed presenter 9, controller 29, placement 9, and panel 9 tests.
Fresh plain `make test` returned exit 0 with Swift 368 tests / 15 suites and the
normal contracts. Logs: `/Users/taejunoh/Developer/LFG/` prefix
`needlbar-menubar-task3-`. Existing macOS 26.5 object / macOS 14 link-target
warnings remain unchanged. Independent spec/quality review is in progress;
native package/relaunch evidence is not yet claimed. Independent spec and
quality reviews passed with no remaining findings. The spec reviewer initially
questioned appearance observation and injected dependencies, then withdrew both
findings after checking the approved plan and local AppKit headers.

## Menu-bar Task 4 — earlier current-host native overflow blocker — 2026-09-03

Tasks 1–3 are committed (`488ef94`, `da513fd`, and `cfee2d4`, with the
measured-image follow-up recorded at `bcb8afa`); this section does not mark Task
4 complete. The serial Task 4 automated gates passed: `make test` exited 0 with
Swift 368 tests in 15 suites and the normal Rust, vendor, widget, package, and
notarization contracts; `make package`, `make smoke`, and `git diff --check`
also passed. The exact gate logs are
`/Users/taejunoh/Developer/LFG/needlbar-menubar-native-qa-20260903/task4-full.log`,
`task4-package.log`, and `task4-smoke.log`. A later diagnostic TDD experiment
was reverted; it made no production-code change.

Current-host native inspection did not establish the approved A-style
two-line menu item. The renderer internally reported a valid cell with
`image=(126,22)`, `button=(134,22)`, and requested length 134 points. Its
screen rect was x=662..796 while the available left safe area ended at x=663
and the right safe area began at x=848, leaving only one point in the left
safe area; the remaining content was hidden by the camera housing. A forced
22-point chart-bar icon reported x=774..796 and remained wholly within that
camera-housing region. The explicit `isVisible` experiment did not expose the
item and was reverted. These observations establish an overflow/order issue
with no public placement API; they do not establish a renderer or value-format
root cause.

The throwaway diagnostics and sanitized captures are retained at
`/Users/taejunoh/Developer/LFG/needlbar-menubar-native-qa-20260903/`, including
`statusitem-diagnostics.log`, `statusitem-diagnostics-menu-strip.png`,
`statusitem-force-icon.log`, `statusitem-force-icon-menu-strip-1.png`,
`statusitem-force-icon-menu-strip-2.png`, and
`statusitem-force-icon-menu-region.png`. All diagnostic source changes were
reverted; no diagnostic instrumentation remains in the worktree. The exact
public v0.2.2 Needlbar and `/Applications/Stats.app` were restored after each
run; the final observed main-process identities were public PID 70515 and Stats
PID 70512. The public app and widgets were left untouched by the diagnostics.

At that earlier checkpoint menu-bar Task 4 therefore remained
`BLOCKED/PARTIAL`: README and the 2026-09-03 plan could not claim native
A-style menu-bar acceptance. The menu-bar overflow/order issue remains outside
the later System-dashboard readability scope and unresolved; the later
dashboard evidence below does not resolve menu-bar placement. macOS 14
acceptance remains deferred; no push, merge, or release was performed.

## System-dashboard readability Task 4 — verified documentation checkpoint — 2026-09-03

Tasks 1–3 are implemented and committed as `e5f021a`, `719a405`, and
`5223e93`; independent scoped reviews found no actionable findings. Review fix
`43d7863` preserves independent provider status provenance: qualified
non-normal Usage and Quota states retain their stream labels while normal
`Fresh` and unavailable statuses remain suppressed. The final automated
checkpoint ran serially from this worktree with Cargo sourced before each Make
command. The original focused Swift gate passed with exit 0 (`210 tests` in 11
suites), and the review-fix focused suite subsequently passed exit 0 (`20
tests`). The acceptance fixture suite passed with exit 0 (`9 tests` in 1
suite). The latest worker-reported `make test` passed with exit 0:
Rust/vendor reported `1530 passed`, `0 failed`, `1 ignored`, Swift reported
`378 tests` in 15 suites, and the widget, package, and notarization contracts
passed. `make package`, `make smoke`, and `git diff --check` each exited 0.
Exact outputs and exit records are retained under
`/Users/taejunoh/Developer/LFG/needlbar-dashboard-readability-task4/`.
The focused and acceptance logs include the legacy XCTest compatibility
summary of zero tests; the Swift Testing summaries above are the nonzero test
counts used for this gate. The current full-run warning counts match the fresh
baseline exactly: 524 total, including 434 macOS 26.5-object/macOS 14-link
warnings and the existing Swift warnings.

The exact development executable inspected was PID `31354` at
`/Users/taejunoh/Developer/LFG/needlbar/.worktrees/integration-main.d16P79/dist/Needlbar.app/Contents/MacOS/Needlbar`.
The sanitized identity was recorded separately with bundle identifier
`com.taejunoh.needlbar`, version/build `0.2.2 (2)`, and the executable SHA-256.
The stable sanitized native capture is
`/Users/taejunoh/Developer/LFG/needlbar-dashboard-readability-task4/native-live-private-stable.png`
at 360×680 points. It showed the bright high-contrast adaptive shell, aligned
semibold monospaced values, stable live values, fixed header/footer, a scroll
body, no normal `Fresh` label, and the Claude/Fable rows in the earlier safe
capture. Outside-click dismissal was confirmed by clicking Chrome; the
development process remained running and did not appear in the CG on-screen-only
window list afterward. The public v0.2.2 app and widgets remained untouched.

This is bounded partial native evidence, not complete native acceptance.
Native dark mode, a 360×400 short screen, tooltip and accessibility completion,
Settings/Analytics/provider actions, and forced stale, error, or authentication
states were not observed and are not inferred from automated tests. Native
macOS 14 acceptance remains deferred. No credentials, account identifiers, IP
addresses, raw provider payloads, or full-desktop screenshots were recorded;
no push, merge, or release was performed.

## Menu-bar implementation plan — 2026-09-03

The four-task plan covers raw segments/legacy compatibility, measured native
two-line layout and bitmap drawing, existing-button lifecycle integration,
then full/current-host native verification and README documentation. Main-agent
self-review corrected legacy-first fitting, provider/network overflow loss,
font/baseline/scale assumptions, incomplete code examples, and geometry-loop
risks before handoff. The plan preserves current metric/authentication behavior.

Only spec/plan/STATUS documentation changed. Documentation whitespace and
placeholder/type-reference checks were performed; proposed code was not compiled
or installed. No fresh application test, native UI, CI, push, merge, or release
result is claimed for this planning checkpoint. Execution starts with plain
`make test`; earlier Fable results are separate historical evidence.

## Menu-bar written-spec approval — 2026-09-03

The user approved the written two-line specification after visual A selection.
Planning retains one native button, presentation-only changes, measured
geometry and stable finite value reservations, existing fallback semantics,
and the prior provider/Fable boundaries. Code and native verification remain
pending; the earlier Fable test evidence is not evidence for this new layout.

## Menu-bar two-line design — 2026-09-03

The user compared Needlbar's single-line menu title with Stats and approved
visual option A: small labels above prominent numbers, stable value slots,
spacing instead of dot separators, and an explicit Claude label. The written
spec preserves one status item, configured selection/order, the existing
240-point ceiling and narrow-space fallback, metric/freshness semantics, and
Fable's exact headline exclusion. Native drawing is planned on the existing
button so clicking, accessibility, tooltip, and panel anchoring stay intact.

Only documentation changed at this checkpoint. The local browser comparison
contains synthetic values and is not native acceptance evidence. Application
code, preferences, running apps, authentication, builds, and test results were
not changed by this design step. Review/implementation planning is next.

## Claude Fable Task 4 — downstream and native evidence — 2026-09-03

Commit `2d74ff4` adds six scoped compatibility regressions. Widgets, notification
keys/delivery, legacy and adaptive menu titles/tooltips, and the separate
acceptance fixture allowlist retain their prior contract. No allowlist was
broadened. README documents the development-only Fable detail and shared pool.

Worker verification captured exit 0 for focused Swift (146 tests / 8 suites),
`make acceptance-test` (9 tests / 1 suite), plain `make test` (Swift 345 tests /
12 suites plus Rust/vendor/widget/package/notarize), `make package`, `make smoke`,
and `git diff --check`. Logs are in `/Users/taejunoh/Developer/LFG/` with prefix
`needlbar-fable-task4-`: `focused.log`, `acceptance-final.log`, `full.log`,
`package.log`, and `smoke.log`. The primary agent's final repeat plain `make test`
directly returned exit 0, with Swift 345 tests in 12 suites and all final shell
contracts passing; log `needlbar-fable-final-root-verification.log`. Final scoped
spec and independent whole-feature quality reviews approved the changes with
no actionable findings.

After exact identity verification, the old development PID 60153 was stopped
with TERM and the newly packaged exact worktree `dist/Needlbar.app` launched as
PID 81456. The separate v0.2.2 release process was left untouched. The package
contains the Task 3 production code; Task 4 changes only tests/documentation.

Native evidence was captured using the bundled Mac accessibility tool after
Orca omitted the nonactivating panel from its window list. An empty Orca list
was therefore not proof that the panel failed to open. The native screenshot
at 11:37:54 EDT is 360×680 pixels and shows the separate Fable child, reset and
freshness, with all sections and the footer visible. It is retained at
`/Users/taejunoh/Developer/LFG/needlbar-fable-native-qa-20260903/dashboard.jpeg`.
No account identifier, IP, credential, or raw response appears in the capture.

A single bounded BackgroundNoUI provider comparison at
`2026-09-03T15:38:30.958602Z` returned HTTP 200 in 418 ms. Session used 84 gave
16% remaining, matching the native Claude headline. Exact Fable used 22 gave
78% remaining, matching the child; reset `2026-09-10T09:59:59.903500Z` matched
the localized Sep 10, 5:59 AM EDT display. Values are capture-time evidence,
not permanently current values. The helper returned to Trash without auth UI,
credential changes, raw-body retention, or retry.

Native Settings/Overview round-trips verified that Usage and Cost omit the
Fable child and hiding Claude removes both rows. The original visible Claude
Remaining preference was restored and read back; other providers stayed hidden,
CPU/RAM/AI visibility and local/public IP-off settings were preserved. The AX
tree contains Fable's label, remaining, reset and freshness outside the existing
header label; Settings is reachable. The restored live view subsequently
refreshed normally (77% Fable at the later observation).

Limitations: the AX scroll-to-bottom action timed out and is not claimed as a
verified native scroll movement. This screen already fit all content at 680
points; the smaller 400-point layout is covered by automated AppKit fitting
tests, not a native short-display observation. No spoken VoiceOver session,
native macOS 14 run, CI run, push, merge, or release is claimed.

## Claude Fable Task 3 — presentation verification — 2026-09-03

Commit `0714bb8` implements the separate Claude Remaining child with Fable weekly remaining,
localized absolute reset, and quota freshness. Missing data remains unavailable;
other display metrics do not show the child. Store, generic bridge, and fixed
360-point/short-screen layout regressions are included.

Focused RED failed on the absent presentation API, then focused display,
store, bridge, and layout checks passed. The original full log recorded Swift
343 tests and final notarization contracts passing, but the worker session
failed with a transport 404 before its final exit report. The primary agent
therefore reran plain `make test` and directly captured exit 0, with all normal
gates passing, at
`/Users/taejunoh/Developer/LFG/needlbar-task3-root-verification.log`.
The spec review passed (a proposed extra explicit child accessibility label
was withdrawn because the approved combined sibling structure is implemented).
An existing worker recovered the checkpoint without code changes after new
worker sessions also returned 404. Existing workers may be reused as a bounded
workflow recovery while independent reviews remain required. Code-quality
review passed; native UI verification remains pending.

## Claude Fable Task 2 — optional source normalization — 2026-09-03

Commit `fd5da82` appends at most one exact `claude.fable.weekly` window through
the existing Claude parser and generic bridge. Its synthetic fixture and
regressions cover optional/malformed/ambiguous data, opaque inactive metadata,
unknown resets, unchanged required base validation, and additive serialization.
No authentication, transport, domain, bridge implementation, or schema changes
were made. Vendor formatting introduced during verification was removed; the
submodule is clean.

RED captured the two expected additive-window failures. GREEN passed quota
21/21 and bridge 7/7, Clippy with `-D warnings`, and plain `make test` (Swift
338 tests in 12 suites plus Rust/vendor/widget/package/notarize contracts).
Logs are `/Users/taejunoh/Developer/LFG/needlbar-task2-green.log`,
`needlbar-task2-clippy.log`, and `needlbar-task2-make.log` in the same directory.
Scoped spec and independent quality reviews passed; the dashboard child is
still pending Task 3.

## Claude Fable Task 1 — projection compatibility — 2026-09-03

Commit `a383d33` adds the exact Claude Fable window identifier and excludes only
that Claude window from existing headline and v1 export projections. Other
unknown headline IDs remain eligible; other unknown export IDs still fail
closed. The handwritten export golden remains byte-identical.

Behavioral RED runs failed on the expected three headline assertions and
`invalidQuotaWindow` export error. The focused GREEN run passed 22 tests, and
plain `make test` exited 0 with Swift 338 tests in 12 suites plus Rust/vendor,
widget, package, and notarization contracts. Full log:
`/Users/taejunoh/Developer/LFG/needlbar-fable-full.log`.
The existing Makefile expands filter text into a shell recipe, so pipe-based
Swift filter alternatives must be escaped; no-test runs are not RED evidence.
The scoped spec and independent code-quality reviews passed. This task
does not yet parse or display Fable. No CI, release, or native macOS 14 result
is implied.

## Claude Fable implementation baseline — 2026-09-03

Before application edits, plain `make test` exited 0: Rust workspace and vendor
tests, Swift 336 tests in 12 suites, widget-extension, package, and notarization
contracts passed. Log:
`/Users/taejunoh/Developer/LFG/needlbar-fable-baseline.lmjRU9`.
This is fresh normal full-gate evidence on unchanged application code, not
serial-only evidence; it supersedes the earlier local baseline failures for
this run without deleting their history. Task 1 test-first implementation is
in progress. CI, release publication, and native macOS 14 acceptance are not
implied by this local result.

## Claude Fable source semantics verified — 2026-09-03

After the user reported sign-in complete, one fresh `BackgroundNoUI` request
resolved credentials and returned HTTP 200 in 3.902 seconds. Sanitized evidence
at `2026-09-03T14:16:43.832932Z`:

- Session `limits[].percent = 59` exactly matched `five_hour.utilization = 59`;
  both resets were `2026-09-03T16:59:59.792118Z`.
- Weekly-all `limits[].percent = 12` exactly matched `seven_day.utilization = 12`;
  both resets were `2026-09-10T09:59:59.792142Z`.
- Exactly one Fable entry matched `weekly_scoped`, `group=weekly`, model display
  name `Fable`, and explicit null surface. Its `percent = 14`, with reset
  `2026-09-10T09:59:59.792368Z`; `is_active = false` remained opaque metadata.

The same-response non-50 percent and exact reset matches satisfy the approved
semantic comparison gate: normalize source percent as used/utilization and
derive remaining in presentation. Fable was therefore 86% remaining at that
capture, not a guaranteed current value. No raw body, credential, account ID,
or real fixture was retained; no extra login, prompt, refresh, or retry occurred.
The external diagnostic helper was returned recoverably to its existing Trash
location. This is source-data evidence, not yet a native Needlbar Fable UI check.

## Claude Fable explicit-access diagnostic — 2026-09-03

The user approved one exact-item Keychain read that could display macOS's
permission prompt. The diagnostic reused the production resolver in
`UserInitiatedAllowUI` mode, with a 90-second outer deadline to allow time for
the user's system permission choice. It returned in 4.868 seconds:

```text
phase=parent_watchdog;status=user_initiated_started
phase=credential_resolution;status=started;mode=user_initiated_allow_ui
phase=credential_resolution;status=expired
phase=parent_watchdog;status=child_exited;elapsed_ms=4868
```

This is a typed expired-credential result, not a generic unavailable result or
proof that the user's account itself is signed out. No HTTP request, Fable
value, reset value, or source-semantics comparison occurred. No permission
dialog was reported, and no dialog choice was automated. The single-request
authorization has been consumed; no retry, provider login/refresh, credential
mutation, or app implementation was performed.

The main agent reran synthetic percent/reset-identity and exact-child watchdog
checks successfully. The helper was moved recoverably back to
`/Users/taejunoh/.Trash/needlbar-fable-limits-probe-Y8R2N`.
Task 0 remains blocked until provider-native authentication is refreshed and
actual response semantics are corroborated. The next user action is **Sign in
with Claude** in Needlbar Settings, not another diagnostic permission approval.

## Claude Fable bounded diagnostic checkpoint — 2026-09-03

One newly authorized non-interactive diagnostic ran with flushed phase markers
and a 20-second parent watchdog around the exact child, covering both resolver
and transport. It returned:

```text
phase=credential_resolution;status=started
phase=credential_resolution;status=unavailable
phase=parent_watchdog;status=child_exited;elapsed_ms=6849
```

No HTTP request occurred. This locates the current blocker at credential
resolution, but does not identify the underlying resolver error or explain
the earlier greater-than-30-second stall. Do not claim the account is signed
out or that macOS permission denial is proven. There was no live retry,
permission prompt, credential change, or app implementation.

The diagnostic also corrected two observation defects: compare actual parsed
reset timestamps instead of timestamp shapes, and drain final child output
after joining the reader. Synthetic checks for percent extraction, unequal
reset timestamps, forced child termination, and immediate-exit output all
passed. The main agent reran those synthetic checks successfully; they are
not live semantics evidence. The exact helper was returned recoverably to
`/Users/taejunoh/.Trash/needlbar-fable-limits-probe-Y8R2N`; no live probe remains.

Public first-party documentation confirms a shared weekly pool but does not
document the source field mapping. Native Claude UI inspection did not obtain
the Fable usage panel or numeric/reset evidence, and further UI interaction
was stopped. Task 0 remains open. Explicit user permission for a one-off
diagnostic read of the exact `Claude Code-credentials` Keychain item with a
macOS authorization prompt has been requested, not granted. No raw credential
or HTTP body may be printed or retained if that permission is later granted.

The user subsequently approved that one-off Keychain prompt on 2026-09-03.
This approval is limited to the diagnostic's exact-item user-initiated read;
it does not authorize automating the system permission choice, storing a
credential, changing Keychain access policy, retrying a denied request, or
changing Needlbar's background-authentication behavior.

## Claude Fable implementation-plan checkpoint — 2026-09-03

The user approved the written design. The plan now specifies the source
semantics gate, exact Swift compatibility projections, optional Rust parsing,
dashboard detail/freshness, consumer regressions, and integrated/native checks.
No application or fixture files changed during planning.

The corrected diagnostic passed a synthetic extraction test only. Its single
live follow-up emitted no output and remained alive beyond 30 seconds despite
the 15-second HTTP timeout. Exact process 48962 was terminated and confirmed
gone; the helper was returned to Trash and was not retried. There is no new
live numeric evidence and no established cause for the delay. Future diagnosis
needs an outer bound covering credential resolution as well as transport.
Task 0 remains blocked; the plan must not be mistaken for a verified mapping
from source `percent` to used/utilization. Existing full-test caveats below
remain unchanged; no product test result is claimed for this documentation step.

## Claude Fable quota design checkpoint — 2026-09-02

The user approved a separate Fable weekly remaining/reset row beneath the
existing Claude quota presentation; the menu-bar title and headline remain
unchanged. The review-ready design is
`docs/superpowers/specs/2026-09-02-claude-fable-quota-design.md`.

Two bounded non-interactive Rust requests returned HTTP 200 through the current
production resolver/background path and confirmed the exact `weekly_scoped`
Fable identity (`group=weekly`, model display name `Fable`, null model ID and
surface), plus `is_active`, numeric `percent`, and RFC3339 `resets_at`. The
agent output did not emit the actual Fable numeric value, and `percent` is not
yet proven to mean used/utilization. No live current remaining percentage is
claimed. Implementation is blocked until first-party semantics evidence closes
that gate; no app code changed in this step.

## v0.3 Local integration checkpoint — 2026-09-02

The approved dashboard refinement and Settings documentation were fast-forward
merged into `main` at `d719402` from `95d08c9`. This is an integration
checkpoint; no assertion of remote publication is made here. The README
now includes the inspected native dashboard and Settings screenshots; the
Settings captures show upper/lower scroll positions of one window, no IP or
account secrets, and unchanged current settings.

Verification evidence:

- Plain `make test` at `00fd6a3` exited 2 with six unchanged analytics
  process-fixture failures. `exited_parent_pipe_cleanup_returns_timeout_and_runner_is_reusable`
  first reported `ENOENT`; the remaining five reported guard poisoning. Log:
  `/Users/taejunoh/Developer/LFG/needlbar-make-test.XXXXXX.log`.
- A complete `RUST_TEST_THREADS=1 make test` in the same production tree
  exited 0, covering Rust, vendored tests, Swift (336 tests in 12 suites),
  widget, package, and notarization contracts. Log:
  `/Users/taejunoh/Developer/LFG/needlbar-merge-serial.tAvpVA`.
- A second `source /Users/taejunoh/.cargo/env && RUST_TEST_THREADS=1 make test`
  on merged HEAD `d719402` also exited 0 with the same Swift, Rust/vendor, and
  contract coverage. Log:
  `/Users/taejunoh/Developer/LFG/needlbar-merged-test.Hnd3Fy`.
- The serial success does not make the default parallel `make test` or CI gate
  green. Release publication remains unauthorized, and native macOS 14
  acceptance remains unperformed.

## AI remaining-quota default — 2026-09-02

The user approved making remaining subscription quota the default AI value in
the menu bar and dashboard. The scoped plan is
`docs/superpowers/plans/2026-09-02-ai-remaining-default.md`. The code is applied:
fresh/default and invalid persisted metric paths
use `.remaining`, while explicit saved Usage/Cost choices remain valid. Existing
quota selection, missing-value behavior, and provider actions are reused.

The current Mac's three provider metric keys were explicitly changed from
`usage` to `remaining` after gracefully stopping the exact development bundle;
visibility, order, IP preferences, and other settings were not changed. Native
picker automation exposed a non-settable AXValue, so this approved local update
used only the corresponding `com.taejunoh.needlbar` UserDefaults keys.

Regression evidence: RED reproduced the old `.usage` fallback; all 66 focused
configuration/model/menu/dashboard/controller/settings tests then passed.
Independent spec and quality reviews passed with no scoped issues. The current
`make test` attempt still fails two unchanged Codex shell-process tests
(`app_server_stderr_limit_fails_before_the_process_deadline` and
`app_server_transport_uses_the_documented_order_and_reaps_the_child`) with the
previously documented timeout behavior. No timeout, Rust code, or test assertion
was weakened. Logs: `ai-default-red.log`, `ai-default-green.log`, and
`ai-default-make-test.log` in the verification directory below. `make package`
and `make smoke` passed. The exact rebuilt development bundle was relaunched;
native Settings confirmed all three provider pickers read Remaining, with the
existing Claude-only visibility and IP settings unchanged. The live dashboard
confirmed the remaining-quota caption and displayed `—` while Claude quota was
Unavailable, even though token usage was Fresh (no token fallback). A live
numeric quota percentage is not claimed for that capture; fixture tests verify
the available-quota percentage path. Screenshot: `ai-remaining-native.png` in
the verification directory. The user explicitly authorized committing and
publishing this development checkpoint; it is merged into `main` at `d719402`.
This does not make the default full gate green or authorize release publication.

After the user completed Claude browser sign-in, a fresh native capture of the
same development app confirmed **22% remaining**, with both Usage and Quota
Fresh and no sign-in action. This completes the live numeric remaining-quota
check without changing authentication code. Evidence:
`ai-remaining-authenticated.png` in the verification directory. The existing
branch-wide process-test gate remains unchanged.

## v0.3 Dashboard Readability Follow-up — 2026-09-02

The user compared the running development build with Stats and approved the
recommended improvement direction. The design amendment is
`docs/superpowers/specs/2026-09-02-dashboard-readability-design.md`; the
implementation plan is `docs/superpowers/plans/2026-09-02-dashboard-readability.md`.

Confirmed source-level causes before implementation:

- Compact menu mode did not actually fit titles to a measured width.
- The open dashboard retained its initial snapshot instead of observing updates.
- Local IP always dumped all interface addresses without an opt-in setting.
- RAM included file-backed/purgeable cache; swap and disk I/O were hardcoded nil.
- Battery health mapped the qualitative Good state to an invented 100%.

Implemented on `codex/v03-dashboard-polish` in
`.worktrees/integration-main.d16P79` and fast-forward merged into `main` at
`d719402` (remote publication is not asserted here):

- Menu titles are measured using the menu font, capped at 240 points and three
  summaries, with a genuine icon-only fallback. CPU/RAM/AI are the defaults;
  existing saved preferences are preserved.
- One observable model updates the open dashboard without recreating its panel.
  CPU core bars occupy one row; gauges and bounded disk/network trends replace
  raw tables. The dashboard is 360 points wide, at most 680 points tall, with
  fixed header/footer and scrolling for additional content. Native inspection
  caught and corrected both excessive height and intrinsic gauge-size overlap.
- RAM excludes reclaimable cache, swap uses `vm.swapusage`, disk I/O follows
  the root volume's native storage counters, and battery health uses actual
  full-charge/design capacities. Memory pressure uses the sysctl's public
  flags (1 normal, 2 warning, 4 critical), not XNU's internal enum.
- Local IP is separately opt-in; public IP remains independently off by
  default. Transfer history is limited to 60 memory-only numeric samples, with
  gaps for missing/stale data and no IP addresses or persistence.
- README, architecture, and privacy documents describe these development-only
  changes. The public v0.2.2 artifact is unchanged.

Verification evidence:

- Independent spec/quality reviews were completed; identified regressions
  (counter-reset handling, numeric conversion, width fallback, accessibility)
  were addressed.
- The complete Swift suite passed 326 tests before the final native-driven
  layout and pressure additions. A later 329-test run passed the new tests but
  failed four unchanged `ProviderLoginProcessRunnerTests` with `readyTimedOut`.
- The final density/layout regression run
  `make swift-test SWIFT_TEST_FILTER=SystemDashboardPopoverTests` passed all 10
  tests. The subsequent gauge-only drawing adjustment was rebuilt and checked
  in the native screenshot; no claim of a final full-suite pass is made.
- `make package` and `make smoke` passed after the final gauge adjustment.
- Current-host native inspection confirmed a 360 x 680 panel with all six
  sections visible for the saved one-provider configuration, no overlapping
  gauges, no IP dump, RAM 36.6 GiB, swap 710.8 MiB, battery health 93%, and real
  disk/network rates. Two captures of the same open panel showed changing
  CPU/rates without window recreation. Settings opened correctly; local-IP
  on/off round-trip was checked and restored off, with public IP left off.
- Earlier plain `make test` passed on an intermediate revision. Final-candidate
  retries intermittently failed unchanged Rust analytics or Codex shell
  fixtures; `RUST_TEST_THREADS=1 make test` passed Rust/vendor tests but then
  encountered the Swift readiness timeouts above. These tests use short real
  process deadlines and are scheduling-sensitive; no production timeout or
  Rust source was changed to hide the failures.

Local verification logs and the final screenshot are outside the checkout in
`/Users/taejunoh/Developer/LFG/needlbar-dashboard-validation-aW4dTC/`
(`dashboard-final-native.png`). The exact locally running bundle is
`.worktrees/integration-main.d16P79/dist/Needlbar.app`. Expanded-IP disclosure,
an explicit final outside-click action, and native macOS 14 acceptance are not
claimed as completed by this inspection. Nothing here claims release readiness.

## v0.3 System Monitor — Approved Design and Implementation — 2026-09-02

The approved brainstorming direction is to make Needlbar a configurable Stats
replacement: CPU, RAM, disk, network, battery, and AI usage are combined in one
menu-bar item and popover. Menu-bar module visibility/order and AI display values
are configurable; the renderer automatically switches between expanded text and
compact icon/value layouts for available space and notched displays. System
metrics refresh every second, while provider refresh ownership remains
unchanged. Transfer speed is shown by default; local/public IP display is
optional, with public-IP lookup disabled unless explicitly enabled.

The approved design is in
`docs/superpowers/specs/2026-09-02-needlbar-v0.3-system-monitor-design.md`.
The ordered implementation plan is in
`docs/superpowers/plans/2026-09-02-needlbar-v0.3-system-monitor.md`.

### Task 1 — Models and persisted configuration

Task 1 is complete at commit `6d4a8a9`. It adds bounded system metric models,
canonical module ordering, AI display preferences, and UserDefaults-backed
monitor configuration with legacy provider visibility migration. Focused model
and configuration tests passed.

### Task 2 — Native collectors and supervised service

Task 2 is complete at commit `4b85745`. Swift now collects CPU, memory, disk,
network, and battery values through macOS APIs, publishes a one-second system
snapshot stream, isolates collector failures with stale/unavailable states, and
supports opt-in public-IP lookup at the pinned endpoint with a five-minute
cache and two-second timeout. Focused service tests, `swift build`, formatting,
and `git diff --check` passed.

The next continuation point is Task 3, `CombinedSnapshotStore`. Native macOS 14
Widget Gallery/App Group, WidgetKit, and notification-permission acceptance
remain deferred and unperformed.

### Task 3 — Combined snapshot store

Task 3 is complete at commit `dd6fae6`. The actor-backed
`CombinedSnapshotStore` merges provider and system streams independently,
preserves per-module system availability and provider failures, keeps a stable
provider order, and delivers the current combined value to new subscribers
with newest-only buffering. Focused merge tests passed.

The next continuation point is Task 4, the single adaptive menu-bar dashboard
item and deterministic compact/expanded renderer.

### Task 4 — Adaptive single-item menu bar dashboard

Task 4 is complete in the current worktree. The menu bar now owns one retained
status item, renders configured modules in expanded or compact layouts from an
injected width budget, and subscribes to the combined snapshot stream without
starting provider refreshes. Existing panel anchoring, outside-click/Escape
dismissal, settings, analytics, Claude/Codex browser login, and Cursor Spending
actions remain routed through their existing seams. Renderer and controller
tests passed.

### Task 5 — Complete six-section system dashboard popover

Task 5 is complete in the current worktree. The combined dashboard popover now
renders configured-order rows filtered by visible module selections from one
immutable snapshot. Network transfer rates remain visible by default, public IP
is redacted unless explicitly enabled, provider values are formatted from their
per-provider preferences, and provider connection actions route through the
existing login and Cursor Spending seams. Existing anchor, outside-click, and
generation-safe dismissal behavior is preserved. Focused dashboard, controller,
and placement tests passed.

The next continuation point is Task 6, module and AI display controls in
Settings. Native macOS 14 acceptance remains deferred and unperformed.

### Task 6 — Settings controls for system modules and AI display

Task 6 is complete in the current worktree. Settings now provides menu-bar
visibility toggles and drag-to-reorder controls for CPU, RAM, disk, network,
battery, and AI usage. Public-IP display is opt-in with the fixed endpoint and
privacy explanation. Claude, Codex, and Cursor each have independent
visibility, ordering, and display-metric preferences; changes persist through
`ModuleConfiguration` and update the existing configuration-change
notification without restarting the app. The complete dashboard continues to
show all six modules regardless of menu-bar visibility.

Verification recorded for the completed task:

- `make swift-test SWIFT_TEST_FILTER=SystemMonitorSettingsViewTests`: 4 tests passed.
- `make swift-test SWIFT_TEST_FILTER=ModuleConfigurationTests`: 5 tests passed.
- `make swift-test SWIFT_TEST_FILTER=MenuBarDashboardRendererTests`: 5 tests passed.
- `make swift-test SWIFT_TEST_FILTER=SystemDashboardPopoverTests`: 3 tests passed.
- Settings and dashboard targets compiled successfully; existing linker and
  unused-await warnings remain unchanged.

The next continuation point is Task 7, production lifecycle wiring,
documentation, and full verification. Native macOS 14 acceptance remains
deferred and unperformed.

### Task 7 — Production lifecycle, documentation, and verification

Task 7 is complete in the current worktree. Production now constructs one
`CombinedSnapshotStore` and one `SystemMetricsService` backed by the native
collector. AppDelegate forwards provider and system streams through separate
cancellation-aware tasks, starts system monitoring immediately after menu
observation, and keeps the acceptance build on its fixture-only construction
path. Termination cancels forwarding tasks and stops system monitoring after
notifications but before menu observation teardown. The architecture guide,
privacy policy, and README document the six modules, adaptive title, one-second
refresh, opt-in public-IP request/cache boundary, and deferred native macOS 14
acceptance.

Verification recorded for the completed task:

- `make swift-test`: 310 tests in 12 suites passed.
- `make acceptance-test`: 9 acceptance fixture tests passed with the acceptance
  compiler define.
- `git diff --check`: exit 0.

The next continuation point is final v0.3 review and release-readiness
verification. Native macOS 14 Widget Gallery/App Group and
notification-permission acceptance remains deferred and unperformed.

## v0.2.2 Public Release Preparation — 2026-09-01

Release preparation updates the host and widget to version 0.2.2 (build 2),
adds the reviewed future-download copy, and prepares validated ZIP and checksum
release artifacts. This records preparation only: no v0.2.2 tag, GitHub Release,
public download, or public notarization claim has been made. The signed tagless RC
run 33524771615 at `15c229f` and docs CI run 33526409582 remain pre-release
evidence only; a later exact green `main` commit is required for public release.

## v0.2.2 Public Release Record — 2026-09-01

Public release source commit: `299c1a9eec04573d16469d5b6a7b6aab8fb559e8`.
The tag-triggered public Release workflow [33554577457](https://github.com/taejunoh/needlbar/actions/runs/33554577457)
completed successfully and published [v0.2.2](https://github.com/taejunoh/needlbar/releases/tag/v0.2.2).
Fresh downloads from that GitHub Release contained exactly the ZIP and its
SHA-256 sidecar. The sidecar verified `Needlbar-macos-arm64.zip` with digest
`cf2b8b0eb1c3afeee34f9ee29efbedc8eec1c1d5d7844376864da370cf7cf086`.

Downloaded-asset verification passed: both executables were arm64; host and
widget bundle values were `0.2.2`/`2`; deep strict code-signature validation,
Developer ID authority presence, hardened-runtime presence, stapler validation,
Gatekeeper assessment, and smoke testing of the extracted downloaded app all
passed. Only safe command outcomes are recorded here; certificate, account,
team, token, keychain, and app-specific-password values are not recorded.

This public release is distinct from the signed tagless RC [33524771615](https://github.com/taejunoh/needlbar/actions/runs/33524771615).
The unresolved v0.2.1 native macOS 14 Widget Gallery/App Group and
notification-permission acceptance caveat remains unchanged; this record does
not claim native macOS 14 acceptance.

## Source of Truth

The active Needlbar work is governed by:

- `docs/superpowers/specs/2026-08-13-needlbar-v0.1-design.md` — approved architecture and product scope.
- `docs/superpowers/plans/2026-08-13-needlbar-v0.1.md` — ordered implementation plan.
- `docs/superpowers/specs/2026-08-25-provider-managed-browser-login-design.md` — approved authentication UX amendment.
- `docs/superpowers/plans/2026-08-25-provider-managed-browser-login.md` — ordered follow-up implementation plan.
- `docs/superpowers/specs/2026-08-29-needlbar-v0.2.0-local-json-export-design.md` — approved v0.2.0 local JSON export contract; implementation and acceptance are recorded below.
- `docs/superpowers/plans/2026-08-29-needlbar-v0.2.0-local-json-export.md` — approved v0.2.0 local JSON export implementation plan; all tasks are implemented and documented below.
- `docs/superpowers/specs/2026-08-31-needlbar-v0.2.1-widgets-notifications-design.md` — user-approved v0.2.1 widgets/notifications written design; W1–W4, Notification Tasks N1–N4, and automated Integration Task 1 verification are complete on the code path, with native acceptance still pending.
- `docs/superpowers/plans/2026-08-31-needlbar-v0.2.1-widgets-notifications.md` — reviewed v0.2.1 implementation index: four widget tasks, four notification tasks, then combined acceptance.
- `docs/superpowers/specs/2026-09-01-needlbar-v0.2.2-local-repository-cost-analytics-design.md` — approved v0.2.2 local repository cost analytics design; its implementation plan is recorded below.
- `docs/superpowers/plans/2026-09-01-needlbar-v0.2.2-local-repository-cost-analytics.md` — approved v0.2.2 implementation plan; Tasks 1–6 and final verification are complete and recorded below.
- `docs/superpowers/specs/2026-09-02-needlbar-v0.3-system-monitor-design.md` — approved v0.3 system-monitor product, privacy, and layer-ownership contract.
- `docs/superpowers/plans/2026-09-02-needlbar-v0.3-system-monitor.md` — ordered v0.3 implementation plan; Tasks 1–7 are complete in this worktree.
- `docs/superpowers/plans/2026-08-31-needlbar-v0.2.1-widget.md` — W1–W4, including Swift-only day provenance, sanitized projection, and medium Overview presentation.
- `docs/superpowers/plans/2026-08-31-needlbar-v0.2.1-widget-packaging.md` — W3/W4 packaging and real-Team extension-first signing appendix; not an additional task.
- `docs/superpowers/plans/2026-08-31-needlbar-v0.2.1-notifications.md` — N1–N4, including fresh quota observation, durable policy, explicit permission, and lifecycle tests.
- `AGENTS.md` — continuation rules for Codex/agentic workers.

## v0.2.1 Native Acceptance Driver Task 3 — Lifecycle isolation — 2026-09-02

Task 3 is complete at commit `e000679`. The acceptance-only launch parser now
requires exactly `--acceptance-fixture <absolute-path>` beneath the configured
input root. Acceptance startup constructs only the shared snapshot, projection,
notification, inert Settings, and fixture-driver services; production retains
its existing provider, Rust, login, export, and analytics construction path.
The ordered acceptance lifecycle starts menu observation, notifications,
widget projection, and fixture driving, and stops them in reverse order through
the real service seams. No fixture parser or acceptance argument is exposed in
the normal build.

Verification recorded for the task:

- `make swift-test`: 278 tests in 12 suites passed.
- `make acceptance-test`: 9 acceptance fixture tests passed, including the
  lifecycle ordering and launch-boundary contracts.
- `git diff --check`: exit 0.

The next continuation point is Task 4, public/acceptance artifact boundary
scripts and isolation contracts. The real macOS 14 Widget Gallery/App Group,
WidgetKit, and notification-permission acceptance caveat remains open. No
push, tag, release, signing, or native acceptance run was performed.

## v0.2.1 Native Acceptance Driver Task 4 — Artifact boundary — 2026-09-02

Task 4 is complete at commit `c102a43`. Public packaging now rejects the
acceptance compiler define and scans the production bundle for fixture files or
the acceptance argument. The separate acceptance package path builds the host
with `NEEDLBAR_ACCEPTANCE_DRIVER`, embeds the unchanged extension, signs the
extension before the host with hardened runtime, verifies the host-only parser,
and emits no ZIP, checksum, notarization, or release artifact.

Verification recorded for the task:

- `make acceptance-build-test`: acceptance build isolation contract passed.
- `make package-test`, `make widget-extension-test`, and `make notarize-test`:
  all passed.
- `make test`: all Rust, vendor, Swift (278 tests in 12 suites), widget,
  packaging, and notarization contracts passed.
- `git diff --check`: exit 0.

The next continuation point is Task 5, the bounded native macOS 14 acceptance
harness. The real macOS 14 Widget Gallery/App Group, WidgetKit, and
notification-permission acceptance caveat remains open. No push, tag, release,
signing, or native acceptance run was performed.

## v0.2.1 Native Acceptance Driver Task 5 — Native harness — 2026-09-02

Task 5 is complete in the local worktree. `scripts/native-acceptance-run.sh`
accepts only the five bounded absolute-path options, keeps all resolved paths
under `/Users/taejunoh/Developer/LFG`, enforces the macOS 14 arm64 and disabled
network preflight, materializes only allowlisted sanitized case templates, and
caps parser/runtime evidence. Parser failures are recorded with stable codes;
the acceptance PID and generated runtime fixture are the only cleanup targets.
The checked-in parser, widget, and notification templates contain no provider
credentials, account identifiers, paths, prompts, responses, or raw payloads.

Verification recorded for the task:

- `make native-acceptance-harness-test`: native harness contract passed.
- `make acceptance-build-test`: acceptance build isolation contract passed.
- `make test`: all Rust, vendor, Swift (278 tests in 12 suites), widget,
  packaging, and notarization contracts passed.
- `git diff --check`: exit 0.

The next continuation point is Task 6, the maintainer-only macOS 14 execution
matrix. The real Widget Gallery/App Group, WidgetKit, and notification-
permission acceptance remains unperformed and is not claimed here. No push,
tag, release, signing, or native acceptance run was performed.

## v0.2.2 Design Checkpoint — 2026-09-01

The v0.2.2 local repository cost analytics design and implementation plan are finalized under the user's pre-approval of the recommended three-hour option. The bounded scope is a 30-day on-demand analysis using automatically observed local Git workspaces, local Git metadata, and best-effort local PR-number metadata. It has no network or provider-authentication activity, no database, and no raw path crossing the sanitization boundary. Execution is pre-approved as subagent-driven (recommended); push, tag, and release actions remain unauthorized.

Baseline verification from fresh HEAD `d1b13d1` passed with `make test` exit 0: Rust workspace tests passed (72), pinned vendor tests reported 1372 passed / 1 ignored, Swift reported 245 tests in 11 suites passed, and the widget-extension, package relink, and notarization shell contracts passed. Existing warnings remain (Swift unused-await/result diagnostics and macOS deployment-target linker warnings). No push, tag, or release was performed or authorized.

### v0.2.1 status preserved

The v0.2.1 native macOS 14 arm64 and remaining acceptance gates are still incomplete; this v0.2.2 checkpoint does not change that outcome.

## v0.2.2 Task 1 — Cached WorkspaceSession Report — 2026-09-01

Task 1 is complete. The pinned vendor now provides the additive cached-only
streaming/cross-file-dedup `WorkspaceSession` report, including explicit missing
timestamp/workspace coverage and provider-specific token/date/model-cost/dedup
parity. The implementation records bounded caps `512/8192/32` and exact
Unattributed overflow behavior without changing existing report consumers.

Vendor commits:

- `95e200c`, `dae421b`, `f9484d0`, `f763ea8` — additive WorkspaceSession report,
  tests, and vendor ledger updates.

Parent gitlink commits:

- `e7ba0a8`, `020f357`, `09b1368`, `cd9a60d` — corresponding superproject pin
  updates.

Verification recorded for the completed task:

- Focused WorkspaceSession suite: 10/10 passed.
- `cargo clippy -D warnings`: passed.
- Final isolated vendor suite: core 1376 passed / 1 ignored, plus 20 integration
  tests passed.
- Spec and quality reviews: approved.
- Worktree status: clean.

The next continuation point is Task 2 `needlbar-project-analytics` TDD. The
v0.2.1 native acceptance caveats remain unchanged. No push, tag, or release was
performed or authorized.

## v0.2.2 Task 2 — Local Repository Analytics Core — 2026-09-01

Task 2 is complete through final parent head `26f95d4` (implementation range
`3760e76` through `26f95d4`). The new `needlbar-project-analytics` crate accepts
only automatically observed workspaces and applies canonical symlink, `..`, and
worktree handling. Repository inspection uses closed, absolute `/usr/bin/git`
commands with strict NUL-delimited parsing and no remote/authentication path.

The bounded execution contract is enforced for 64 repositories, the 501-to-500
parsed-record sentinel, 200 returned rows, 1 MiB stdout, 8 KiB stderr, 2-second
per-process timeout, and 10-second total deadline. Process-group termination,
reaping, lifecycle reuse, and poisoned-runner behavior are covered. Correlation
uses the inclusive four-hour window, full-OID tie breaking, pending-window state,
and the local unambiguous PR marker rule. Canonical cost formatting, partial
coverage, Task 1 overflow propagation, and privacy/debug redaction are covered.

Verification recorded for the completed task:

- 35 tests passed.
- Formatting and `clippy -D warnings` passed.
- Prohibited-command/privacy scan and `git diff --check` passed.
- Spec and quality reviews: approved.
- Worktree status: clean.

The next continuation point is Task 3 sanitized analytics ABI. The v0.2.1
native acceptance caveats remain unchanged. No push, tag, or release was
performed or authorized.

## v0.2.2 Task 3 — Sanitized Analytics Bridge — 2026-09-01

Task 3 is complete. Commits `083a1fb`, `82deeae`, `f71e4ea`, and `90b23b7`
introduce the `needlbar_analytics_snapshot_json` bridge symbol and the dedicated
`needlbar.analytics.v1` envelope with exact 30-day/millisecond semantics, a
256 KiB bound, and a safe fallback. Cache, provider, and Git paths remain
isolated; pre-sanitization raw canary rows are redacted, with zero quota/auth
or Cursor mutation. Synthetic bridge fixtures are cleaned up after use.

Verification recorded for the completed task:

- Analytics contract: 8 tests passed.
- Redaction contract: 9 tests passed.
- FFI contract: 3 tests passed.
- Existing usage contract: 1 test passed.
- Existing quota contract: 6 tests passed.
- Formatting, clippy, `make rust`, and release-symbol (`nm`) checks passed.
- Spec and quality reviews: approved.
- Worktree status: clean.

The next continuation point is Task 4 Swift Core. The v0.2.1 native
acceptance caveats remain unchanged. No push, tag, or release was performed or
authorized.

## v0.2.2 Task 4 — Swift Core Analytics State — 2026-09-01

Task 4 is complete. Commits `7c926a9`, `2f42976`, and `17d512e` add the strict
analytics DTO/decoder with the actual allowlisted enums and enforce the 256 KiB
input bound, exact timestamp round trips, canonical number strings, ordering,
duplicate rejection, and control-character rejection. `RustBridge` owns each
analytics pointer exactly once; the repository is detached from production
sources, and the actor provides one in-flight operation with cancellation
isolation plus fresh, stale, and unavailable states.

Verification recorded for the completed task:

- `make swift-test` Analytics suites: 259 tests in 11 suites passed.
- Spec and quality reviews: approved.
- Worktree status: clean.

The next continuation point is Task 5 Analytics window. The v0.2.1 native
acceptance caveats remain unchanged. No push, tag, or release was performed or
authorized.

## v0.2.2 Task 5 — Analytics Window — 2026-09-01

Task 5 is complete. Commits `e931a54`, `cbd42f9`, `1f056b7`, and `d621c3d`
add one retained `760x520` resizable Analytics window, dismiss-before-open
Overview wiring, exactly-once initial/manual refresh behavior, truthful
unavailable/partial/coverage/Unattributed/about copy, lazy bounded `64x200`
layout, bounded formatting/reason IDs, and disclosure accessibility.

Verification recorded for the completed task:

- 275 Swift tests passed, including 15 Analytics tests.
- Build and `git diff --check` passed.
- Spec and quality reviews: approved.
- Worktree status: clean.

The next continuation point is Task 6 synthetic acceptance/docs/full matrix. The
v0.2.1 native acceptance caveats remain unchanged. No push, tag, or release was
performed or authorized.

## v0.2.2 Task 6 — Synthetic acceptance, documentation, and final matrix — 2026-09-01

Task 6 implementation and automated acceptance are complete on this worktree.
The fixture-only acceptance uses no provider, user, repository, remote, Git
checkout, network, credential, or authentication data. It loads
`Fixtures/analytics/workspace-session-fixture.json` and the escaped-NUL
`git-log-fixture.nul`, builds a `WorkspaceSessionReport`, feeds a queued fake
`GitRunner`, and exact-compares the deterministic sanitized golden payload.
The test proves valid/missing/non-repository workspaces, repository totals and
provider/model order, Task-1 overflow/timing/model partial counters, the
inclusive four-hour boundary, full-OID earliest tie break, pending and
no-eligible windows, `(#42)` only, multiple invalid PR markers, fake-only
read-only Git request kinds, and absence of every listed privacy canary from
JSON, Debug output, and errors.

The user-facing boundary is documented in `README.md`, `docs/architecture.md`,
and `docs/privacy.md`: Analytics is an unreleased manual **Analytics…** window
over 30 days of automatically observed local workspaces, with repository/model
totals, observed active AI-session time terminology, local four-hour commit
correlation, best-effort local PR metadata, and explicit partial/coverage
states. No remote forge/authentication/network/backend/database/export/widget/
notification behavior was added.

### Fresh verification evidence

- TDD RED: the new acceptance test failed with `No such file or directory` for
  the absent synthetic fixture (exit 101), then GREEN: the exact golden test
  passed (1/1).
- `cargo fmt --check`: exit 0.
- `cargo clippy --workspace --all-targets --all-features -- -D warnings`:
  exit 0.
- `cargo test --workspace --features bridge-test-runtime`: exit 0; Needlbar
  Rust workspace tests 121 passed. The workspace excludes `vendor/tokscale-core`;
  its tests are counted only under the dedicated vendor shell command below.
- `bash scripts/tests/vendor-tokscale-test.sh`: exit 0; vendor core 1,376
  passed/1 ignored plus 20 integration tests passed.
- `make test` after sourcing `/Users/taejunoh/.cargo/env`: exit 0; Swift 275
  tests in 12 suites passed and widget/package/notarization shell contracts
  passed. An initial unsourced `make test` was an environment-only exit 2
  (`cargo: No such file or directory`) and was not treated as product failure.
- `make package`: exit 0; local arm64 ad-hoc package assembled and relinked.
- `make smoke`: exit 0; bundle metadata, architecture, signature, launch, and
  cleanup smoke checks passed.
- `git diff --check`: exit 0.

Known warnings remain pre-existing: Swift unused-await/result diagnostics,
macOS deployment-target linker warnings from the local macOS 26/Xcode 26
toolchain, and benign lifecycle-test `kill: No such process` diagnostics. This
matrix does not claim native signed macOS 14 arm64, Widget Gallery/App Group,
or live visual acceptance.

Task 6 files are committed as `docs: record local repository analytics
acceptance` at the handoff commit recorded by `git rev-parse HEAD`; no push,
tag, release, notarization, credentialed provider action, or remote Git action
was performed or authorized.

The independent final whole-branch review and native current-host check are
recorded in the final completion handoff below. The outstanding v0.2.1
macOS 14/installed-widget and related native acceptance caveats remain open
and are not satisfied by this synthetic local matrix.

## v0.2.2 Final Completion Handoff — 2026-09-01

An independent whole-branch review is **APPROVED**. Final review findings were
resolved in the exact-instant-window fixes (`926a249` parent / `ecfb694` vendor),
Git-read coverage fix (`c1be106`), payload and cost bounds (`2ab598c`), production
ABI casing fix (`65d83c0`), and golden update (`0572bd1`). The pinned vendor
revision is `ecfb694`.

Fresh final verification at HEAD `0572bd1` passed: `cargo fmt --check` exit 0;
workspace all-targets/all-features `clippy -D warnings` exit 0; `make test` exit 0
with all Needlbar Rust suites passing (including acceptance/privacy), vendor
1,396 passed / 1 ignored (1,376 core plus 20 integrations), Swift 277 tests in
12 suites, and the widget/package/notarization shell contracts passing;
`make package` exit 0; `make smoke` exit 0; and `git diff --check` exit 0. The
parent worktree and vendor submodule are clean.

On the current macOS 26 host, the exact fresh `dist` app visually showed the
Overview **Analytics…** button, a separate `760x520` window, initial and manual
Refresh transitions from Loading to Ready, and safe partial
`gitUnavailable`/Unattributed states rather than a fatal error after the ABI
fix. A generic `needlbar://overview` initially opened the stale
`runtime/latest` registration because duplicate bundle/URL handlers were
present; acceptance was retargeted to the exact fresh package, and the stale
screenshot is invalid evidence.

The v0.2.2 implementation is complete. Native signed macOS 14 arm64,
Widget Gallery, and live App Group acceptance were not established on this
macOS 26 host. No push, tag, release, notarization, or credentialed provider
action was performed or authorized. The next continuation is optional local
integration/release only with explicit user authorization, not additional
feature implementation.

## v0.2.2 Local Integration Completion — 2026-09-01

`main` was fast-forwarded locally from `d1b13d1` to `28af5dd`, incorporating
the former `codex/v022-project-cost-analytics` branch. The former v0.2.2
worktree and branch were cleaned after the merged-result `make test` passed:
all Needlbar Rust suites passed, vendor reported 1,396 passed / 1 ignored,
Swift reported 277 tests in 12 suites, and the widget/package/notarization
shell contracts passed.

The initial `git submodule update --init --recursive` from the fresh main
worktree failed because pinned vendor revision `ecfb694` was local-only and was
not advertised by `https://github.com/Nanako0129/tokscale-core.git`. The main
worktree obtained that exact commit through a local fetch from the former
feature worktree, after which the merged-result tests passed.

With explicit user authorization, `taejunoh/tokscale-core` was created as a
fork and the exact pinned commit was published on branch
`needlbar-v0.2.2-workspace-session-report`. The superproject submodule URL now
uses that authorized fork so a fresh checkout can retrieve `ecfb694`. A clean
`--no-local` clone then initialized the public submodule at that exact SHA and
passed `make test`: all Needlbar Rust suites passed, vendor reported 1,396
passed / 1 ignored, Swift reported 277 tests in 12 suites, and the
widget/package/notarization shell contracts passed. The known macOS 26.5 object
version versus macOS 14.0 link-target warnings remained non-blocking.

The vendor-publication blocker is resolved. The next continuation is the
separately authorized superproject push and CI confirmation, followed by a
signed RC only with explicit authorization. No tag, release, notarization, or
credentialed provider action was performed.

## v0.2.2 Push and CI Verification — 2026-09-01

The initial CI run [33515294154](https://github.com/taejunoh/needlbar/actions/runs/33515294154)
failed because `analytics_contract` imported bridge runtime symbols without the
required feature. Commit `c8972d5` gates those imports behind that feature.

A local high-parallel test exposed a process-fixture timing flake. Commit
`193dd8a` serializes only the test process fixtures; production behavior is
unchanged.

Rerun [33517179792](https://github.com/taejunoh/needlbar/actions/runs/33517179792)
passed the Rust tests, lints, and vendor suite, but the Xcode 16.2 full
`make test` failed on an actor-isolated `Optional.map` call. Commit `ad02662`
uses a direct actor-isolated call. Final code run
[33519496485](https://github.com/taejunoh/needlbar/actions/runs/33519496485)
succeeded through all CI stages.

A fresh local full `make test` at `ad02662` passed: all Needlbar Rust suites,
vendor 1,396 passed / 1 ignored, Swift 277 tests in 12 suites, and the
widget/package/notarization contracts. The vendor-publication blocker is
resolved. No tag or public release was performed at this stage. The next
continuation is the signed tagless RC validation recorded below.

## v0.2.2 Signed Tagless RC Validation — 2026-09-01

Remote and local `main` are at HEAD
`15c229f19a8c74417e11092873b947e8ca368e7d`. Release workflow dispatch run
[33524771615](https://github.com/taejunoh/needlbar/actions/runs/33524771615)
succeeded. Its validation stages passed: **Verify complete project**,
**Package arm64 app**, **Smoke-test packaged app**,
**Sign/notarize/staple/validate**, and **Upload**; **Publish** was skipped.

The `Needlbar-macos-arm64-notarized` artifact was 5,930,415 bytes through the
Actions API and expires at `2026-11-30T15:17:00Z`. The downloaded inner archive
is retained at
`/Users/taejunoh/Developer/LFG/needlbar-release-artifacts/33524771615/Needlbar-macos-arm64.zip`;
it is 5,949,772 bytes with SHA-256
`dc2b624922935338b6d9ce7eb6bb57c4736bbd590c3287519cb6844ee732ff15`.

Independent host checks on macOS 26.6.2 arm64 passed: deep strict
`codesign` verification, Developer ID identity presence, hardened-runtime
presence, stapler validation, Gatekeeper assessment, and extracted-bundle
smoke launch. Identity, team, and account details are intentionally not
recorded.

Repository tag count is 0 and public release count is 0. This validates a
tagless notarized RC artifact only; it does not claim exact macOS 14 native
acceptance, Widget Gallery acceptance, or App Group acceptance. No tag or
public release was created. The next action is a separately authorized
tag/public release if desired, while preserving the outstanding v0.2.1 exact
macOS 14 Widget Gallery/App Group acceptance caveat.

## v0.2.1 Widgets and Notifications — Design Continuation

The user-approved v0.2.1 scope and reviewed implementation plans are limited to:

- One medium Overview-first macOS widget, centered on quota/reset information with tokens and cost as secondary values. Cursor contributes usage only; its quota remains unavailable. Clicking the widget opens Needlbar.
- Alerts default to off and require explicit permission when enabled. While the main app is running, fresh Claude/Codex readings crossing downward thresholds of 20%/10% may alert once per cycle stage. The first fresh reading establishes a baseline; one jump to at most 10% emits only the 10% alert. Restart deduplication is durable, and reset-date drift alone does not re-arm alerts.
- The main app remains the only provider-fetching process and publishes a sanitized local widget projection. The projection preserves last-good/stale state, timestamps, and the last value at app quit; it does not expose credentials or raw provider data.

**Planning-only checkpoint, before W1 implementation:**

Written design approval and implementation-plan review are complete. The current machine is macOS 26.6.2 with Xcode 26.6; actual signed macOS 14 arm64 Widget Gallery/App Group acceptance must be recorded separately before v0.2.1 completion. The known historical green CI result for baseline main commit `1ba620b` is [run 33284608349](https://github.com/taejunoh/needlbar/actions/runs/33284608349), recorded from the previous turn. Docs-only verification: `git diff --check`, Markdown fence validation, and Bash code-block syntax checks passed. `make test` and native compilation/signing were not run because product/build/test sources were unchanged; no new CI run was made. This planning checkpoint predates the W1–W4, N1–N4, and Integration Task 1 verification records below.

Notification Task 1 complete: ProviderSnapshotStore now provides a coalesced quota-alert wake-up and authoritative per-provider quota revisions.

Notification Task 2 complete: allowlisted per-window threshold policy and private durable reservation ledger are covered by synthetic tests; next: Notification Task 3 permission/lifecycle service.

Notification Task 3 complete: serialized opt-in authorization, admission revalidation, durable reservation, and immediate no-retry submission are implemented; next: Notification Task 4 Settings and lifecycle wiring.

Notification Task 4 complete: Settings and main-app lifecycle own the explicit quota-alert preference; notifications implementation awaits combined v0.2.1 acceptance.

## v0.2.1 Widgets and Notifications — Integration Task 1 Automated Verification — 2026-08-31

W1–W4 and Notification Tasks N1–N4 are implemented on source HEAD `9de686e`
(`fix: preserve widget freshness and deduplicate alerts`). The controller's prescribed
final pipeline ran on the frozen five-file tree in session `4025` and exited 0; the exact
command/output record is retained in the ignored
`.superpowers/sdd/2026-08-31-needlbar-v0.2.1-widgets-notifications/final-fix-controller-gates.log`.
No gate was rerun during this documentation bookkeeping pass.

Recorded automated command outcomes:

- `source /Users/taejunoh/.cargo/env && make test` — exit 0; Rust and package suites passed,
  pinned `tokscale-core` reported 1372 passed/0 failed/1 ignored, and Swift reported 213
  tests in 9 suites passed. The widget-extension, package relink, and notarization shell
  contracts also passed.
- `cargo fmt --check` — exit 0.
- `cargo clippy --workspace --all-targets --all-features -- -D warnings` — exit 0.
- `make package` — exit 0; local arm64/macOS 14 package produced.
- `make smoke` — exit 0; `Needlbar app-bundle smoke passed`.
- `./scripts/tests/package-app-tests.sh` — exit 0; `package-app relink regression passed`.
- `./scripts/tests/notarize-app-tests.sh` — exit 0; `notarize-app shell contracts passed`.

Read-only checks on the produced `dist/Needlbar.app` found arm64 host and extension
executables, `14.0` minimum-system metadata, one `com.apple.widgetkit-extension`, and matching
synthetic `TESTTEAMID.com.taejunoh.needlbar` host/extension App Group metadata. The local
ad-hoc signature verifies with `codesign --verify --deep --strict`; the extension declares
App Sandbox and no network/Keychain entitlement. `swift package dump-package` reports external
`dependencies: []` and a dependency-free `NeedlbarWidgetSupport` target. The checked-in widget
source scan, extension entitlement scan, and extension `otool -L`/`nm -u` boundary checks found
no `NeedlbarCore`, `CNeedlbar`, Rust, provider, credential, Keychain, URLSession, or network
dependency. These are structural/ad-hoc checks only and do not establish a real Team ID,
provisioned entitlements, Widget Gallery discovery, or App Group runtime behavior.

Actual signed macOS 14 arm64 Widget Gallery/App Group/deep-link/quit/reset/midnight acceptance
is unavailable on the current macOS 26.6.2/Xcode 26.6 host. Current-host notification
authorization/enable-disable testing is possible. Live-data launch is now approved and underway,
but Settings/permission UI access remains pending as recorded in the runtime continuation below.
These checks remain the next action;
v0.2.1 is implemented but not accepted. Final whole-branch review and scoped final-fix re-review accepted the code,
specification, and quality for `9de686e`; Integration Task 1 overall remains incomplete until
the external native gates are satisfied. No new CI run was made, and no tag or release action is
authorized.

## v0.2.1 Widgets and Notifications — Current macOS 26 Native Preflight — 2026-08-31

This is the historical pre-launch checkpoint; the runtime continuation below supersedes its
launch-consent and registration pending states.

The controller completed local signing and a native preflight on the current macOS 26.6.2
arm64 host without changing product source. No Needlbar process was running. An existing local Developer ID identity was valid;
the original `dist/Needlbar.app` remains unchanged and was copied to the isolated candidate
`.superpowers/native-validation/macos26.YDT1Bc/Needlbar.app` without rebuilding. The candidate
was based on checkout HEAD `df51dbd` (docs-only after source `9de686e`).

- Candidate `Info.plist` and copied entitlements were resolved to
  `3BMF4LM6TM.com.taejunoh.needlbar`. The extension was signed before the host with
  `--force --options runtime --timestamp=none --sign 4C6503D0A78A9F51C86CC7C9683115E74A4902A7`;
  `codesign --verify --deep --strict --verbose=2` exited 0.
- Both binaries are arm64, carry the real Developer ID TeamIdentifier and hardened-runtime
  flag. Host entitlements are unsandboxed with only the App Group; the widget is sandboxed with
  the same group and has no network or Keychain entitlement.
- This is local signing only: no trusted timestamp, notarization/stapling, Gatekeeper
  acceptance, upload, Apple portal mutation, credential export/import, tag, release, or push was
  performed.
- `pluginkit -a` for the exact candidate extension exited 0, but
  `pluginkit -m -Av -i com.taejunoh.needlbar.widget` listed only the old `dist` extension; no
  candidate-discovery claim is made.
- Native launch was not performed. Read-only review found no preview/fixture-only app path, and
  production launch always starts normal provider refresh. The controller is awaiting approval
  for real-data launch under the synthetic-only acceptance constraint, or a separately scoped
  synthetic harness. Widget Gallery/show, App Group runtime, widget data/deep-link behavior,
  quit/reset/midnight behavior, and notifications remain unverified. Current-host notification
  permission testing can proceed after launch approval; only macOS 14-specific compatibility
  remains impossible to establish on this host.

The detailed local evidence is retained in
`.superpowers/native-validation/macos26.YDT1Bc/preflight.md`. This preflight does not change the
macOS 14 minimum target or authorize any tag/release action.

## v0.2.1 Widgets and Notifications — macOS 26 Runtime Continuation — 2026-08-31

Following explicit approval for a live connected-data normal-app launch, the signed candidate was
started with `open -n` at `16:17:26 EDT` (PID `72814`). Initial candidate
`codesign --verify --deep --strict --verbose=2` exited 0. The real App Group container
`3BMF4LM6TM.com.taejunoh.needlbar` was auto-created; `NeedlbarWidgetProjection.json` appeared with mode `0600`,
size `815` bytes, and mtime `16:17:43`. At `16:22`, `pluginkit` listed the signed candidate
extension only.

A later controller `stat` observed mode `0600`, size `817` bytes, and mtime `16:22:33 EDT`,
confirming a subsequent host publication during the running session. This is not evidence that
WidgetKit rendered or read back the projection.

- A read-only responsiveness sample recorded 2,588 samples over 3 seconds. The main thread was
  in `NSApplication.run`/normal `mach_msg` idle with CPU at 0% range; no hang was observed.
- `open -a` for the candidate with `needlbar://overview` exited 0, but the UI was not observable,
  so no deep-link visual pass is claimed. A separate old Task 5 fresh-app process (PID `72970`,
  started `16:17:56`) appeared during those attempts; its exact-path start was checked and it was
  terminated with `SIGTERM`, while candidate PID `72814` remained alive.
- Registration cleanup was narrow: `lsregister -u` targeted only the worktree
  `dist/Needlbar.app`, then `lsregister -f` targeted the exact candidate. No files were deleted.
  Existing desktop widgets were observed enabled. System Settings did not list Needlbar under
  notifications.
- Orca could not expose Needlbar's status-item popover despite granted UI-automation access;
  System Settings was accessible, while Needlbar background-state reads timed out. No persistent
  Settings surface, alert toggle, OS permission change, or authorization request was visually
  verified at that initial checkpoint. The user subsequently opened Settings. The controller
  observed the signed candidate's persistent `Needlbar Settings` window using native UI
  automation and scrolled to Notifications: `Quota threshold alerts` was off, with
  `Off. Enable to request permission.` visible at that checkpoint.

After action-time approval, the controller enabled the quota-alert switch. The first request
returned an error (`didGrant: 0 hasError: 1` in the bounded native log), and the app showed
`Notifications unavailable in macOS settings.` The exact error was not retained by the client.
The user then confirmed personally granting OS permission; System Settings showed Needlbar's
allow-notifications switch on. Re-enabling the already-approved app option re-read authorization
and visibly changed `Quota threshold alerts` to on with
`Alerts are enabled for fresh Claude and Codex quota readings.` No OS permission switch was
changed by the controller, no permission database was reset, and no product source was changed.
This verifies current-host opt-in activation after permission was granted, not notification
delivery, revocation, restart de-duplication, or macOS 14 behavior.

At approximately `16:51 EDT`, the user opened Widget Gallery and the controller inspected its
native UI without requiring a chat reply while the modal editor was open. Searching `Needlbar`
produced only `All Widgets` with an empty previews collection, confirmed in a second UI read.
The signed candidate still appeared as the sole entry in `pluginkit -m -ADv`, so plugin
registration alone has not established WidgetKit discovery. The empty-result screenshot is
retained locally at `.superpowers/native-validation/macos26.YDT1Bc/gallery-needlbar-empty.jpeg`.
The editor was closed afterward so the user could return to chat; no widget was added and no
existing desktop widget was changed. Gallery discovery failed this native check.

Bounded native logs subsequently narrowed the failure to extension startup: at `16:49:50`,
macOS launched the exact candidate, initialized its sandbox, and entered `WidgetBundle.main`,
but the process then exited voluntarily before replying to the descriptor request. `chronod`
reported an invalidated connection (`NSCocoaErrorDomain 4099`). An earlier `16:21` containing-bundle
registration warning is therefore not sufficient to explain the current failure. Binary
comparison found that Needlbar enters its synthesized Swift `main` and lacks the Foundation
`_NSExtensionMain` entry used by three working WidgetKit extensions. A narrowly scoped linker
entrypoint regression test first failed with the missing linker argument, then passed after adding
`-Xlinker -e -Xlinker _NSExtensionMain` to the extension build. The actual rebuilt binary imports
Foundation's `_NSExtensionMain`; its `LC_MAIN` entry (`211172`) points to that symbol's trampoline.
The scoped read-only review accepted the two-script change without findings. No widget source,
plist template, data schema, provider, or permission behavior changed.

The controller preserved the original signed and ad-hoc bundles, copied the signed candidate to
`.superpowers/native-validation/entrypoint.nW5gTb/Needlbar.app`, embedded the rebuilt extension,
resolved its group to the existing real Team ID, and signed the extension before the host with
the same local runtime/no-timestamp signing recipe. Strict nested verification exited 0.
After checking the old candidate's exact process path, only PID `72814` was terminated; its
registration was narrowly replaced with the new candidate. The new host started at `17:01:14`
as PID `80226`, with one registered extension. No files or system caches were deleted.
At `17:01:14–15`, `chronod` received the `NeedlbarOverview` medium-widget descriptor and the
extension successfully completed its placeholder request.

At `17:02:54`, the controller opened Gallery through the existing widget context menu and searched
`Needlbar`. Both the native accessibility tree and screenshot showed the Needlbar category and
one medium `Overview` preview with rendered provider rows. The screenshot is retained locally at
`.superpowers/native-validation/entrypoint.nW5gTb/gallery-needlbar-visible.jpeg`. The controller
clicked Done and verified the editor was closed. No widget was added or removed. This passes
current-host Gallery discovery and preview rendering, but is not installed-widget acceptance.

Fresh verification on the two-script fix: `source /Users/taejunoh/.cargo/env && make test` exited 0
(controller session `3404`); Rust/vendor, 213 Swift tests in 9 suites, widget-extension, package
relink, and notarization shell contracts passed. Output is retained at
`.superpowers/native-validation/entrypoint.nW5gTb/make-test.log`. The host test link still reports
newer-macOS object-file deployment warnings (26.5 objects against the 14.0 target); this successful
current-host run does not establish macOS 14 compatibility. The original `dist` and earlier signed
candidate remain preserved; no commit, push, release upload, or native cache reset was performed.

The user then reproduced a separate native popover problem: clicking an ordinary other-app view
or the desktop did not dismiss the `.transient` popover. The existing code had no close veto or
re-show path, so a narrowly scoped global left/right/other mouse-down fallback was added without
changing the popover edge, activation policy, panel type, or SwiftUI layout. TDD first failed on
the missing monitor seam; a review wave then added RED cases for a hidden popover incorrectly
installing a monitor and a queued old-presentation callback closing a newly presented popover.
The final implementation installs only after a successful show, guards delayed callbacks with a
monotonic presentation generation, and cancels on replacement, close, and both application
termination paths. The final scoped review accepted the implementation with no Critical or
Important findings; the public test seam remains a nonblocking Minor in this executable target.

Focused `MenuBarControllerTests` passed 19 tests in one suite, full Swift verification passed 221
tests in 9 suites, and a fresh `source /Users/taejunoh/.cargo/env && make test` exited 0 with all
Rust/vendor, Swift, widget-extension, package, and notarization contracts passing. `make package`
also exited 0. The candidate `.superpowers/native-validation/dismiss.Pyfdbi/Needlbar.app` was
resolved to the existing real Team ID, signed extension-first with the existing local
runtime/no-timestamp recipe, and passed strict nested verification. After exact-path validation,
only the prior candidate PID `80226` was terminated and its registration was narrowly replaced.
The new candidate started as PID `20555` at `17:31:44 EDT`. The user then confirmed that clicking
outside the displayed popover closes it. Popover positioning remains separately unverified and
unchanged; no tag, push, release upload, portal change, or cache reset occurred.

Installed-widget rendering/readback, App Group lifecycle behavior, deep-link visual behavior,
quit/reset/midnight behavior, remaining notification-permission cases, and threshold-crossing acceptance remain
unverified. No artificial usage, login change, provider record overwrite, notarization/upload,
portal mutation, tag, or push occurred. The current-host notification checks are no longer blocked
by launch consent, Settings access, or initial authorization; macOS 14 arm64
compatibility remains a separate final gate.

## v0.2.1 Final Review Fix Wave — 2026-08-31

The final whole-branch review found two important code defects and this single scoped fix wave
addresses them without changing the shared quota domain, provider/bridge/export contracts, or
widget schema. Projection dates now use a paired fractional RFC3339 codec while preserving
legacy whole-second decoding; notification observation construction omits every row for an
ambiguous duplicated allowlisted window ID rather than selecting one arbitrarily.

Focused RED/GREEN evidence from this worktree:

- RED: `source /Users/taejunoh/.cargo/env && make swift-test SWIFT_TEST_FILTER=WidgetProjectionTests` exited 2 with 28 tests in 2 suites and 3 expected issues: default ISO-8601 encoding lost fractional `lastSuccessfulAt` and `resetsAt`, making the just-below-900-second reading stale.
- GREEN: the same `WidgetProjectionTests` command exited 0 with 28 tests in 2 suites. The fixture uses non-millisecond successful/reset dates, preserves both through encode/decode, is fresh just below 900 seconds, and stale exactly at 900 seconds. Existing whole-second document fixtures continue to decode.
- RED: `source /Users/taejunoh/.cargo/env && make swift-test SWIFT_TEST_FILTER=QuotaNotificationServiceTests` exited 2 with 14 tests in 1 suite and 3 expected issues: an initial duplicate `claude.session` 80%/20% sample submitted a false alert and contaminated the later unique baseline/crossing assertions.
- GREEN: the same `QuotaNotificationServiceTests` command exited 0 with 14 tests in 1 suite. Both duplicate orders submit nothing; a later unique 80% sample baselines and its later unique 20% sample submits one alert. The existing distinct-window independence fixture remains green.
- `bash scripts/build-widget-extension.sh && bash scripts/tests/widget-extension-tests.sh` — exit 0; the native extension built with the synthetic App Group identity and the fake build/metadata contract passed.
- Controller full pipeline, session `4025`, on the frozen five-file fix tree — actual exit 0: `source /Users/taejunoh/.cargo/env && make test` passed with 213 Swift tests in 9 suites plus Rust/vendor and all widget/package/notarization contracts; `cargo fmt --check`, strict `cargo clippy --workspace --all-targets --all-features -- -D warnings`, `make package`, `make smoke`, `./scripts/tests/package-app-tests.sh`, and `./scripts/tests/notarize-app-tests.sh` also passed. The exact output is retained in the ignored `final-fix-controller-gates.log`.

The controller-owned full integration pipeline has completed. Final whole-branch review and
scoped final-fix re-review accepted the code, specification, and quality with no new findings.
The external signed macOS 14 arm64 Widget Gallery/App Group and native notification-permission
acceptance gates remain separate and unsatisfied. The final review's Minor coverage groups are
nonblocking future test debt for fresh-checkout continuation: decoder/reader failure fixtures;
container failure; package argv/sandbox assertions; usage-only no-wake; throwing-writer/0700;
uncertain-save/initial-freshness; and permission-after-start. No production or test source
changes are requested by these debt items.

## Widget W4 Verification — 2026-08-31

W4 host packaging, extension embedding, signing, smoke contracts, and release-path signing assertions are implemented. The host remains unsandboxed with only the TeamID-prefixed App Group; the extension is sandboxed with the same group. The automated package contract embeds exactly one `.appex` and records extension signing before host signing. The Developer ID notarization path retains the six existing secret inputs, temporary-keychain import/cleanup, hardened runtime, timestamp, deep verification, stapling, Gatekeeper, and candidate ZIP replacement semantics while resolving the production group from `APPLE_TEAM_ID` and signing the extension before the host without `--deep` signing.

Verification evidence:

- RED: `bash scripts/tests/package-app-tests.sh` and `bash scripts/tests/notarize-app-tests.sh` exited 1 on the expected missing `Resources/NeedlbarHostWidget.entitlements`; `bash scripts/tests/smoke-app-tests.sh` exited 1 because no packaged `dist/Needlbar.app` existed yet.
- GREEN: `bash scripts/tests/widget-extension-tests.sh` exited 0 with `widget extension build/metadata contract passed`; `bash scripts/tests/package-app-tests.sh` exited 0 with `package-app relink regression passed`; `bash scripts/tests/notarize-app-tests.sh` exited 0 with `notarize-app shell contracts passed`.
- GREEN after `source /Users/taejunoh/.cargo/env && make package`: `bash scripts/tests/smoke-app-tests.sh` exited 0 with `smoke-app cleanup regressions passed`; `make package` exited 0; and `make smoke` exited 0 with `Needlbar app-bundle smoke passed`.
- Full project verification `source /Users/taejunoh/.cargo/env && make test` exited 0: Rust workspace tests passed; pinned `tokscale-core` reported 1372 passed, 0 failed, 1 ignored; Swift reported 187 tests in 5 suites passed; widget-extension, package relink, and notarization shell contracts passed.
- `git diff --check` and Bash syntax checks for all six changed scripts exited 0.

The package and smoke checks are structural/ad-hoc evidence only. This macOS 26.6.2/Xcode 26.6 environment does not establish provisioned entitlements, Widget Gallery discovery, App Group access, or signed macOS 14 arm64 acceptance. Those remain Integration Task 1 and do not block N1 after the automated W4 checks pass. No credentialed notarization, Apple portal action, tag, or release action was performed.

## What Is Already Implemented

Task 1 bootstrap files exist on `main`, including:

- SwiftPM package with `Needlbar`, `NeedlbarApp`, `NeedlbarCore`, and `CNeedlbar` targets.
- Rust workspace with `needlbar-bridge`, `needlbar-source-sync`, and `needlbar-quota` crates.
- Pinned `vendor/tokscale-core` submodule.
- Root `Makefile` and `scripts/build-rust.sh`.
- Tracked `Cargo.lock` for deterministic Rust dependency resolution.
- Minimal Swift and Rust bootstrap sources/tests.
- GitHub Actions CI on `macos-14` running `make test`.

Task 1 continuation commits on `main`:

- `dea34b2` — select Xcode 16.2 for Swift tests on CI.
- `a7ca67a` — track `Cargo.lock`.

Task 2 implementation commits on `main`:

- `29a0b71` — add the versioned Rust/Swift bridge contract.
- `c46c4f8` — format the bridge ABI contract with scoped `rustfmt`.

Task 3 implementation commit on `main`:

- `37846c3` — aggregate Claude and Codex usage with `tokscale-core`.

Task 4 implementation commits on `main`:

- `066e985` — hydrate Cursor usage before aggregation.
- `96e49e7` — harden Cursor cache synchronization and validate exports.
- `e8f0953` — close Cursor cache path races and support v1 CSV compatibility.
- `1cef31c` — separate mechanical source-sync Clippy hygiene.

Task 5 implementation commits on `main`:

- `cf25a5f` — add the shared quota domain and Claude adapter.
- `7526171` — harden Claude quota/auth/HTTP boundaries.

Task 6 implementation commits on `main`:

- `c77ed8d` — add the Codex quota adapter with RPC fallback.
- `86f374f` — harden Codex RPC fallback transport and cleanup.
- `37b8aaf` — validate Codex RPC request and response contracts.

Task 7 implementation commits on `main`:

- `ecf6d32` — add Cursor quota and explicit connection flow.
- `20e02b6` — harden Cursor session import and source sync.

Task 8 implementation commit on `main`:

- `8fd1e21` — expose partial quota results through the bridge.

Task 9 implementation commit on `main`:

- `f078ff7` — add Swift bridge models and stale state.

## Current CI State

Task 1 is verified green.

- Local `make test` passed on Swift 6.3.3 and Rust 1.97.1.
- `Cargo.lock` is tracked for deterministic Rust dependency resolution.
- GitHub Actions run [31837456920](https://github.com/taejunoh/needlbar/actions/runs/31837456920) succeeded in 3m49s.
- CI retains `runs-on: macos-14` and deliberately selects `/Applications/Xcode_16.2.app` before running tests.
- `Package.swift` remains on Swift tools version 6.0 with a macOS 14 deployment target.
- No approved-baseline deviation was made.

## v0.2.0 Local JSON Export — Task 5 Acceptance and Completion

The v0.2.0 implementation plan was completed only after the acceptance evidence for all five numbered tasks was recorded. The pre-integration implementation head `2eafbdb` (`fix: expose pending snapshot cleanup safely`) included sanitized `cleanupPending` and the `requiresAuthentication` regression. Task 5 adds the public documentation and acceptance record without changing implementation code. The v0.1 release authorization gate remains separate and unchanged.

Final focused and full acceptance on pre-integration head `2eafbdb` passed:

- `swift test --filter SnapshotFileWriterTests` — exit 0.
- `swift test --filter SnapshotExporterTests` — exit 0.
- `source /Users/taejunoh/.cargo/env && make test` — exit 0; the Rust workspace, pinned `tokscale-core` suite, Swift tests, package relink regression, and notarization shell contracts passed.

Release-like checks run at pre-integration head `2eafbdb` also passed:

- `swift build -c release` — exit 0.
- `make package` — exit 0; the local arm64/macOS 14 bundle was produced.
- `make smoke` — exit 0; bundle metadata, signature, executable identity, launch, and bounded cleanup passed.

The bounded live Settings/save-panel export and cancellation acceptance is explicitly evidence from the initial implementation head `718748e`; it remains the recorded live UI run and was not rerun on `2eafbdb` or the final feature commit. No Foundation `JSONSerialization` re-encode byte-equality claim is made; the exact sorted-key/golden behavior remains covered by `SnapshotExporter` automation.

Bounded live UI acceptance completed through the accessibility fallback: the exact packaged app from this worktree was running, Settings opened from its status-item popover, and the Data Export button opened the production save panel. The panel default was `Needlbar-Snapshot-20260829T233601572Z`; selecting the harmless LFG destination produced `/Users/taejunoh/Developer/LFG/Needlbar-Snapshot-20260829T233601572Z.json` (with the OS-appended `.json` extension). `stat` reported mode `600` and size `3055`; `file` reported JSON data; the final byte was `0a`. Parsed data reported `schemaVersion: 1`, provider order `claude,codex,cursor`, `cursor.quota.data == null`, and an empty forbidden-key intersection for `title`, `message`, `path`, `accountId`, `prompt`, `response`, `sourceCode`, `cookie`, and `credential`. Object keys followed the `SnapshotExporter`/`JSONEncoder` sorted-key contract; exact full golden behavior remains covered by automation. No Foundation `JSONSerialization` re-encode byte-equality claim is made because its numeric-key ordering differs for `last7Days` and `last30Days`. A second export click opened the panel again; Cancel returned to Settings and the only matching file remained the first saved file, proving cancellation created nothing. No credentials, account identifiers, prompts, responses, cookies, or source content were inspected.

No Rust/C/provider/auth/network changes, extra export entry points, raw error/title fields, tag, or release action were introduced. No tag or public GitHub Release was created; until explicit authorization is given, no tag or release action is authorized.

Final whole-branch review and the scoped fix re-review were clean with `Ready to merge: Yes`; PR #3 integration and green main CI are recorded below.

## v0.2.0 Integration Completion — 2026-08-30

Pull request [#3](https://github.com/taejunoh/needlbar/pull/3) merged at `2026-08-30T00:42:48Z` via merge commit `181e41d07d9c2dfe41edb37d9257e697dd5840d7`. The local `main` worktree was fast-forwarded to that merge commit before this documentation update. The final feature commit `6f39ec6917db92a6566b545aab0eef80cfd4540f` (`fix: canonicalize snapshot JSON key order`) replaced the cross-Xcode-sensitive encoder ordering with an internal UTF-8 lexical canonical writer after PR CI run [33282531973](https://github.com/taejunoh/needlbar/actions/runs/33282531973) failed on the Xcode 16.2 golden-byte test.

Corrected PR CI run [33283518126](https://github.com/taejunoh/needlbar/actions/runs/33283518126) passed. Main CI run [33283963156](https://github.com/taejunoh/needlbar/actions/runs/33283963156) passed all Rust, vendored, lint, `make test`, package, smoke, and artifact steps. The prior release build/package/smoke evidence and the live Settings save/cancel evidence remain recorded above with their exact head boundaries; the live UI run was on initial head `718748e`, not rerun after `6f39ec6`.

V0.2.0 is complete. The next continuation point is the separately scoped v0.2.1 widgets/notifications design and implementation, only after explicit user authorization. No tag or public GitHub Release was created; until explicit authorization is given, no tag or release action is authorized.

## Task 2 Verification

Task 2 is complete. The bridge now provides:

- `needlbar_usage_snapshot_json`, `needlbar_quota_snapshot_json`, and `needlbar_diagnostics_json` C exports.
- `needlbar_free_string` with null acceptance and Rust-owned `CString` exact-once release semantics.
- Versioned JSON envelopes with `schemaVersion`, `ok`, `generatedAt`, `data`, and `errors` fields.
- The typed `BridgeError { provider: Option<String>, code: String, message: String }` contract.
- Panic containment at every exported snapshot/free boundary, returning a versioned `internalError` envelope when needed.

Verification evidence:

- RED: `source /Users/taejunoh/.cargo/env && cargo test -p needlbar-bridge --test ffi_contract` exited 101 with the expected missing `needlbar_diagnostics_json` and `needlbar_free_string` symbols.
- GREEN: `cargo test -p needlbar-bridge` passed with 3 tests and `make test` exited 0; Rust passed including `tokscale-core` (1372 passed, 0 failed, 1 ignored) and Swift passed 2 tests.
- Scoped formatting: `cargo fmt -p needlbar-bridge -- --check` exited 0 after formatting only Task 2-owned Rust files.
- No approved-baseline deviation was made.

## Task 2 Contract (Complete)

The completed Task 2 bridge contract is:

Primary files from the approved plan:

- `Sources/CNeedlbar/include/needlbar.h`
- `crates/needlbar-bridge/src/envelope.rs`
- `crates/needlbar-bridge/src/lib.rs`
- Task 2 bridge contract tests described in the implementation plan

Required exported C ABI:

```c
const char *needlbar_usage_snapshot_json(void);
const char *needlbar_quota_snapshot_json(void);
const char *needlbar_diagnostics_json(void);
void needlbar_free_string(const char *ptr);
```

Required JSON envelope fields:

- `schemaVersion`
- `ok`
- `generatedAt`
- `data`
- `errors`

The bridge must contain panic boundaries and clear Rust-owned string lifetime/freeing semantics. Do not add presentation logic to the bridge.

## Task 3 Verification

Task 3 is complete. The usage adapter owns only the bridge-facing aggregation and delegates discovery/parsing to the pinned `tokscale-core` public graph-report API:

- Builds `tokscale_core::ReportOptions` and calls `tokscale_core::generate_local_graph_report` through a short-lived Tokio runtime.
- Consumes `GraphResult.contributions[] -> DailyContribution.clients[]`; no Claude/Codex parser copies were added to Needlbar.
- Aggregates the exact upstream client IDs `claude` and `codex` into all-time, today, rolling 7-day, and rolling 30-day periods.
- Rejects negative/corrupt signed counters and invalid costs before converting to normalized unsigned bridge values.

Fixture totals are deterministic and sanitized:

| Provider | Input | Output | Cache read | Cache write | Total |
| --- | ---: | ---: | ---: | ---: | ---: |
| Claude | 1000 | 250 | 400 | 100 | 1750 |
| Codex | 800 | 200 | 300 | 0 | 1300 |

Partial provider behavior is explicit: when one provider has no usage source, usable provider data remains in `data`, the envelope remains `ok: true`, and a provider-scoped `noUsageData` error is appended. When no providers have data, the envelope is `ok: false` with `noUsageData` errors.

Verification evidence:

- RED: `source /Users/taejunoh/.cargo/env && cargo test -p needlbar-bridge --test usage_contract` exited 101 before the adapter existed with the expected missing `usage::collect_usage_from_home` symbol (the partial-envelope test also intentionally exited 101 before extraction).
- GREEN: `cargo fmt -p needlbar-bridge -- --check`, `cargo test -p needlbar-bridge --test usage_contract`, `cargo test -p needlbar-bridge`, and `cargo test --manifest-path vendor/tokscale-core/Cargo.toml` all exited 0; the pinned engine reported 1372 passed, 0 failed, 1 ignored.
- GREEN project verification: `source /Users/taejunoh/.cargo/env && make test` exited 0; Rust passed including the pinned engine and Swift passed 2 tests.
- Task 2 CI run [31838440815](https://github.com/taejunoh/needlbar/actions/runs/31838440815) is green.
- No approved-baseline deviation was made; no vendor revision was changed.

## Task 4 Verification

Task 4 is complete. Needlbar now hydrates the pinned Tokscale-compatible Cursor usage cache before usage aggregation without adding a Cursor transcript/parser source or changing the pinned core revision.

Implementation and contract evidence:

- Credentials are resolved only from `~/Library/Application Support/Needlbar/cursor-session.json`, with private `0700` session directory and `0600` session/cache/marker/temp files on Unix. The session token is never logged or copied into bridge errors.
- The fixed request target is Cursor's proven Tokscale export endpoint, `https://cursor.com/api/dashboard/export-usage-events-csv?strategy=tokens`, with a bounded 15-second HTTP timeout and the `WorkosCursorSessionToken` cookie only.
- The five-minute freshness gate skips transport calls for fresh cache/attempt markers; `force=true` bypasses it. Every attempt touches `usage.last-sync-attempt`.
- Cache writes are same-directory temporary-file `write_all`/`sync_all` followed by rename and parent-directory `sync_all`, preserving the previous cache on transport, malformed-response, or durability failure.
- CSV validation accepts the pinned parser's v1, v2, and v3 layouts, requires parser-valid rows, and rejects malformed or unsupported responses before replacement.
- Unix path handling is descriptor-relative and no-follow: intermediate directories use `openat`/`mkdirat` with `O_DIRECTORY | O_NOFOLLOW`, leaves reject symlinks/non-regular files, and rename/cleanup/fsync remain descriptor-relative.
- The bridge places `usage.csv` at `<fixture-home>/.config/tokscale/cursor-cache/usage.csv` and relies on the pinned core's normal `ReportOptions.home_dir` discovery; no custom cache-root fork was added.
- Production refresh calls `sync_cursor_cache(false)` before scanning Claude, Codex, and Cursor. A sync failure becomes a provider-scoped `cursorSyncFailed` warning while valid prior Cursor cache data remains usable.

Verification evidence:

- Original RED: `source /Users/taejunoh/.cargo/env && cargo test -p needlbar-source-sync --test cursor_sync` and `cargo test -p needlbar-bridge --test cursor_usage_contract` exited 101 with the expected missing source-sync API/imports and missing Cursor snapshot assertion.
- Original GREEN: `cargo fmt -p needlbar-source-sync -p needlbar-bridge -- --check`, `cargo test -p needlbar-source-sync`, `cargo test -p needlbar-bridge --test cursor_usage_contract`, `cargo test -p needlbar-bridge`, `cargo test --manifest-path vendor/tokscale-core/Cargo.toml`, and `source /Users/taejunoh/.cargo/env && make test` exited 0; the pinned engine reported 1372 passed, 0 failed, 1 ignored, and Swift passed 2 tests.
- Hardening GREEN: source-sync tests passed 4 tests after malformed-response/no-follow validation and 5 tests after descriptor-relative traversal/v1 compatibility; bridge cursor contract passed 1 test; scoped rustfmt and `make test` passed with the pinned engine at 1372 passed, 0 failed, 1 ignored and Swift at 2 passed.
- Task 3 CI run [31839252018](https://github.com/taejunoh/needlbar/actions/runs/31839252018) is green.
- No approved-baseline deviation was made and the `tokscale-core` vendor revision was not changed.

## Task 5 Verification

Task 5 is complete and review-approved. The shared quota domain and Claude adapter are implemented without Codex/Cursor quota code, browser scraping, Keychain access, login prompts, token-history parsing, bridge changes, or presentation changes.

Implementation and contract evidence:

- The quota domain provides `ProviderId`, checked `QuotaWindow`, `ProviderQuotaSnapshot`, `QuotaErrorCode`, `QuotaError`, and the async `QuotaProvider` trait. Percentages are finite and normalized to `0...100`; invalid values return `schemaChanged` without clamping.
- Claude credential precedence is exact: `CLAUDE_CONFIG_DIR/.credentials.json` when configured, otherwise `~/.claude/.credentials.json`. Background refresh uses existing file OAuth only, never Keychain/browser scraping; missing or unusable credentials return `requiresAuthentication`, and known expired evidence returns `authenticationExpired`.
- The bounded/redacting HTTP client uses the Anthropic OAuth usage endpoint with a 15-second timeout, validates the allowed HTTPS host before attaching bearer authorization, does not follow redirects, limits response bodies to 64 KiB, bounds `Retry-After`, and never exposes fixture tokens or response bodies in errors.
- Sanitized Claude fixtures produce stable `claude.session` and `claude.weekly` windows; malformed, missing-reset, and out-of-range payloads fail safely as `schemaChanged`.

Verification evidence:

- Claude integration suite: `cargo test -p needlbar-quota --test claude` — 11 passed, 0 failed.
- Quota package: `cargo test -p needlbar-quota` — 7 unit tests and 11 Claude integration tests passed.
- Scoped lint: `cargo clippy -p needlbar-quota --all-targets -- -D warnings` passed after preserving the separate Task 4 hygiene commit `1cef31c`.
- Full project gate: `PATH="$HOME/.cargo/bin:$PATH" make test` passed; Rust workspace including pinned `tokscale-core` had 1372 passed, 0 failed, 1 ignored, and Swift had 2 passed.
- Formatting and `git diff --check` passed.
- Task 5/documented head `e0d3da0` is pushed and green in [run 31841873719](https://github.com/taejunoh/needlbar/actions/runs/31841873719).
- No approved-design deviation was made; the pinned `tokscale-core` revision and all prior v0.1 constraints are unchanged.

## Task 6 Verification

Task 6 is complete, review-approved, and has no open findings. Codex quota uses the authenticated primary source first and a bounded exact app-server fallback without launching an interactive TUI or login flow.

Implementation and contract evidence:

- Primary auth resolves `$CODEX_HOME/auth.json`, falling back to `~/.codex/auth.json`; OAuth evidence remains Rust-only and never enters presentation data or debug output.
- The primary source calls the allowlisted `https://chatgpt.com/backend-api/wham/usage` endpoint through the bounded redacting HTTP client. The fallback runs `codex -s read-only -a untrusted app-server` with a 20-second deadline, capped stdout/stderr, request-ID correlation, `kill_on_drop`, explicit kill/wait/reap, and stderr-task cleanup.
- The JSON-RPC transcript is exact: initialize → initialized → `account/read` with `params: {}` → `account/rateLimits/read` without params; matched responses require JSON-RPC 2.0 and tolerate notifications/mismatched IDs safely.
- Primary and secondary windows plus reset fields accept absent/null provider values; available windows are preserved, both missing windows produce a valid empty snapshot, and malformed present values or contradictory percentages fail closed as `schemaChanged`.
- Stable window IDs remain `codex.primary` and `codex.secondary`; executable-missing, authentication, deadline, and malformed-RPC cases map to the documented safe error categories.

Verification evidence:

- Transport unit tests: `cargo test -p needlbar-quota --lib providers::codex::tests` — 6 passed.
- Codex integration tests: `cargo test -p needlbar-quota --test codex` — 6 passed.
- Quota package: `cargo test -p needlbar-quota` — 30 passed.
- `cargo check -p needlbar-quota` and `cargo clippy -p needlbar-quota --all-targets -- -D warnings` passed.
- Full project gate: `make test` passed; Rust workspace including pinned `tokscale-core` had 1372 passed, 0 failed, 1 ignored, and Swift tests passed.
- Task 6/documented head `7aada1a` is pushed and green in [run 31843385394](https://github.com/taejunoh/needlbar/actions/runs/31843385394).
- No approved-design deviation was made; all prior v0.1 constraints and the pinned `tokscale-core` revision remain unchanged.

## Task 7 Verification

Task 7 is complete and review-approved. The review has no open findings; the only deferred minor is logger-capture coverage, which is non-blocking because the bridge has no logging path.

Implementation and contract evidence:

- `CursorSessionStore` is shared by source sync and quota, remains Rust-owned, preserves descriptor-relative no-follow handling, and performs atomic durable saves with private `0600` permissions and safe clear/load behavior.
- Cursor quota uses the bounded `https://cursor.com/api/usage-summary` request with HTTPS/host validation, redirects disabled, a 15-second timeout, the session cookie only, and the existing 64 KiB response cap. Usage-source transport is likewise bounded and preserves the last valid cache on failure.
- Cursor windows are stable `cursor.plan` and `cursor.onDemand`; absent billing-cycle end remains `resetsAt: null`, while malformed/contradictory values fail closed as `schemaChanged`.
- Missing/invalid sessions and 401/403 errors carry structured serialized `action: "connectCursor"`; `BridgeError { provider, code, message }` remains unchanged.
- `needlbar_cursor_import_session_json` validates null/UTF-8/empty/whitespace/control input, verifies before saving, contains panics, returns only `{ "connected": true }`, and the ABI/redaction tests prove the token is absent from JSON/debug/captured-log surfaces.

Verification evidence:

- Source-sync suite: `cargo test -p needlbar-source-sync` — 12 tests passed (2 unit + 10 integration).
- Cursor quota suite: `cargo test -p needlbar-quota --test cursor` — 7 passed.
- Bridge suite: `cargo test -p needlbar-bridge` — 9 passed across unit and integration targets.
- Affected strict lint: `cargo clippy -p needlbar-source-sync -p needlbar-quota -p needlbar-bridge --all-targets -- -D warnings` passed; formatting checks passed.
- Full project gate: `make test` passed; Rust workspace including pinned `tokscale-core` had 1372 passed, 0 failed, 1 ignored, and Swift tests passed.
- `vendor/tokscale-core` is clean and remains pinned at `53f9eefffd3278fd430076531548f7b1f5861f9a`.
- Task 7/documented head `fcc5d22` is pushed and green in [run 31845316146](https://github.com/taejunoh/needlbar/actions/runs/31845316146).
- No approved-design deviation was made; all prior v0.1 constraints remain unchanged.

## Task 8 Verification

Task 8 is complete and review-approved with no Critical or Important findings. One minor delayed-provider test remains deferred and is non-blocking.

Implementation and contract evidence:

- `quota::collect_quota()` runs Claude, Codex, and Cursor adapters concurrently with bounded provider-owned timeouts while preserving deterministic provider/error order: Claude, Codex, Cursor.
- Partial and all-provider failures preserve usable `data.providers` and provider-scoped errors with `ok: true`; only bridge-wide runtime, panic, or serialization failures return `ok: false`.
- Synchronous quota C ABI calls execute collection on a dedicated Rust thread with a short-lived Tokio runtime, preventing nested-runtime panics when the embedding process already runs Tokio.
- The additive structured `BridgeError.action` field propagates Cursor's `connectCursor` action without changing the required `provider`, `code`, and `message` fields. Usage and diagnostics ABI behavior remains compatible.

Verification evidence:

- Focused bridge contract: `cargo test -p needlbar-bridge --test quota_contract` — 2 passed.
- Full bridge suite: `cargo test -p needlbar-bridge` — 11 passed.
- `cargo fmt -p needlbar-bridge -- --check`, `cargo check -p needlbar-bridge`, and `cargo clippy -p needlbar-bridge --all-targets -- -D warnings` passed.
- Full project gate: `make test` passed; Rust workspace including pinned `tokscale-core` had 1372 passed, 0 failed, 1 ignored, and Swift tests passed.
- Task 8/documented head `dc9f6d1` is pushed and green in [run 31846072025](https://github.com/taejunoh/needlbar/actions/runs/31846072025).
- No approved-design deviation was made; all prior v0.1 constraints and the pinned `tokscale-core` revision remain unchanged.

## Task 9 Verification

Task 9 is complete and review-approved with no Critical or Important findings. Three test-only minors are deferred: successful/null-pointer bridge coverage, successful quota live-shape coverage, and generic pre-success/partial routing coverage.

Implementation and contract evidence:

- Added normalized Swift provider, usage, quota, status, and merged snapshot models with additive/live wire decoding that tolerates unknown fields, providers, and actions without installing unknown providers.
- Decimal costs decode exactly from decimal strings and the existing Rust numeric representation, without a `Double` round-trip.
- The Rust bridge wrapper copies C bytes into Swift-owned data and frees every non-null Rust string exactly once on all decode paths, including decoding errors.
- Usage and quota repositories retain partial successes and provider-scoped errors independently. The actor-isolated snapshot store keeps independent usage/quota values and last-success timestamps, preserving prior values on refresh failures and applying authentication status only before any valid value exists.

Verification evidence:

- Focused Swift verification: `swift test --filter NeedlbarCoreTests` — 7 independently focused tests passed after the final decoding-error free-path regression.
- Full project gate: `source /Users/taejunoh/.cargo/env && make test` exited 0; Swift reported 8 tests passed, Rust workspace including pinned `tokscale-core` had 1372 passed, 0 failed, 1 ignored.
- `source /Users/taejunoh/.cargo/env && make rust` exited 0.
- Remote CI remains green through Task 8 at [run 31846072025](https://github.com/taejunoh/needlbar/actions/runs/31846072025); Task 9 commit `f078ff7` is local and its CI push is pending.
- No approved-design deviation was made; all prior v0.1 constraints and the pinned `tokscale-core` revision remain unchanged.

## Task 10 Verification

Task 10 is complete and final concurrency/spec review-approved with no findings. Refresh coordination, file-system triggers, and the production forced Cursor synchronization path are implemented across the assigned Swift, Rust, and C bridge layers.

Implementation and contract evidence:

- Manual and scheduled refreshes coordinate bounded usage and quota work independently. Usage keeps the approved five-minute cadence, file changes debounce for one second, and popover-triggered retries use the approved 60-second retry window.
- The forced usage ABI reaches production `sync_cursor_cache(true)` through the Rust bridge and Swift `UsageRepository`, so a manual refresh actually bypasses the Cursor freshness gate while preserving the existing repository path and pinned `tokscale-core` discovery layout.
- Refresh effects are guarded by run generation, manual bursts coalesce, watcher startup/stop ownership is lifecycle-safe, and descriptor/file-descriptor leases remain safe across asynchronous callbacks and cancellation.
- Usage and quota remain independently refreshable and independently fallible; one side's failure does not erase the other's valid last-known-good state.

Task 10 implementation commits on `main`:

- `cba429c` — coordinate bounded usage and quota refresh.
- `4675a40` — force Cursor sync through the production refresh bridge.
- `06aff57` — guard refresh effects by run generation.
- `8a873e4` — coalesce forced refresh requests.
- `f37eb2a` — close refresh lifecycle races.
- `ae2d70b` — isolate stale watcher startup.
- `916a29d` — await quota refresh completion in the synchronization regression test.
- `7e345d5` — serialize semaphore-based refresh race suites to prevent CI executor starvation.

Verification evidence:

- `cargo fmt -p needlbar-bridge -- --check` and `cargo clippy -p needlbar-bridge --all-targets -- -D warnings` passed.
- `swift test --filter RefreshCoordinatorTests` — 8 tests passed.
- `swift test --filter UsageFileWatcherTests` — 5 tests passed.
- `source /Users/taejunoh/.cargo/env && make test` passed: Swift 21 tests, Rust including pinned `tokscale-core` 1372 passed, 0 failed, 1 ignored.
- `git diff --check` passed and `git -C vendor/tokscale-core status --short` was clean.
- Final independent review approved with no Critical, Important, or Minor findings. A test-only synchronization defect was diagnosed as a wait-condition issue; production behavior was verified correct, and `916a29d` now waits for the first quota refresh to finish before issuing the retry.
- The first Task 10 CI run [31852585168](https://github.com/taejunoh/needlbar/actions/runs/31852585168) was cancelled after more than 16 minutes in the Test workspace. Its log ended after Swift Build completed with an orphan `swiftpm-testing` process, matching the diagnosed test-only cooperative-executor starvation from three concurrent semaphore-based race tests rather than a production defect. Commit `7e345d5` adds `@Suite(.serialized)` to preserve the assertions and contracts; the reviewer approved the correction with no findings.
- Root verification passed: `RefreshCoordinatorTests` ran 10 times with `--parallel --num-workers 2`; `make test` passed with Swift 21 tests and pinned `tokscale-core` 1372 passed, 0 failed, 1 ignored; `git diff --check` and the vendor status check were clean.
- No approved-design deviation was made; the pinned `tokscale-core` revision and all v0.1 constraints remain unchanged.

- Remote verification is complete: Task 10 CI run [31853771074](https://github.com/taejunoh/needlbar/actions/runs/31853771074) passed in 7m1s at head `6b7b969`. This confirms the Task 10 retry containing `7e345d5`; Task 11 remains the next implementation task.

## Task 11 Verification

Task 11 is complete and rereview-approved with no findings. Module configuration and menu-bar title rendering now follow the approved v0.1 defaults and presentation boundary.

Implementation and contract evidence:

- The approved defaults are Overview enabled, all providers disabled, and `quotaRemaining` as the quota headline mode.
- Only non-secret UI preferences are stored in injected `UserDefaults`; credentials and provider session data remain outside the configuration layer.
- The enabled-provider quota headline selects the most constrained available Overview quota, while Overview token and cost totals aggregate every available usage snapshot.
- The pure menu-bar renderer uses a neutral unavailable state, deterministic number/cost formatting, deterministic reset formatting including `nil`, and checked `UInt64` aggregation without overflow wrapping.

Task 11 implementation commits on `main`:

- `5a00c3c` — implement module configuration and menu-bar title logic.
- `6dbd4a9` — resolve review findings and harden configuration/rendering behavior.

Verification evidence:

- Review round 1 found 2 Important and 1 Minor findings; all were resolved in `6dbd4a9`, and rereview approved with no findings.
- Root fresh verification passed: `ModuleConfigurationTests` — 2; `HeadlineQuotaSelectorTests` — 4; `MenuBarTitleRendererTests` — 5.
- `source /Users/taejunoh/.cargo/env && make test` passed with Swift 32 tests and pinned `tokscale-core` 1372 passed, 0 failed, 1 ignored.
- `git diff --check` passed and `git -C vendor/tokscale-core status --short` was clean.
- No approved-design deviation was made; the pinned `tokscale-core` revision and all v0.1 constraints remain unchanged.
- Remote verification is complete: Task 11 CI run [31854765005](https://github.com/taejunoh/needlbar/actions/runs/31854765005) passed in 4m40s at head `84a1d7c`. Task 12 remains the next implementation task.

## Task 12 Verification

Task 12 is complete and rereview-approved with no findings. The native accessory runner and hybrid status-item shell now own lifecycle coordination while keeping normalized state and presentation logic in their assigned layers.

Implementation and contract evidence:

- The thin AppKit runner/accessory shell is wired to the existing `LSUIElement` application configuration; `Info.plist` already had `LSUIElement`, so no manifest churn was needed.
- `AppDelegate` owns one long-lived snapshot store, module configuration, refresh coordinator, Rust-backed repositories, watcher, and menu-bar controller for the application lifetime.
- Menu-bar handles reconcile incrementally. Snapshot and configuration observations are installed with explicit cleanup, avoiding duplicate observers and stale handles.
- Titles remain neutral when data is unavailable. `terminateLater` performs exactly-once awaited shutdown of the owned lifecycle resources.

Task 12 implementation commits on `main`:

- `b3cb0ca` — build the native accessory app and hybrid status items.
- `b491f32` — resolve lifecycle/shutdown review findings.

Verification evidence:

- Review round 1 found 1 Important shutdown finding; it was resolved in `b491f32`, and rereview approved with no findings.
- Root fresh verification passed: `MenuBarControllerTests` — 7; `AppDelegateLifecycleTests` — 1.
- `source /Users/taejunoh/.cargo/env && make test` passed with Swift 40 tests and pinned `tokscale-core` 1372 passed, 0 failed, 1 ignored.
- `git diff --check` passed and `git -C vendor/tokscale-core status --short` was clean.
- Smoke verification initially hit the expected local-PATH-only failure when `make run` was invoked without the Cargo environment. After `source /Users/taejunoh/.cargo/env`, `make run` built and launched Needlbar; the foreground process group was interrupted and `pgrep` confirmed no Needlbar process remained.
- No approved-design deviation was made; the pinned `tokscale-core` revision, existing `LSUIElement` setting, and all v0.1 constraints remain unchanged.
- Remote verification is complete: Task 12 CI run [31855885744](https://github.com/taejunoh/needlbar/actions/runs/31855885744) passed in 4m39s at head `4988d10230c30c347d5ab2d92af1155a9aec684d`. Task 13 remains the next implementation task.

## Task 13 Verification

Task 13 is complete and the final reviewer approved it after three rounds. Overview, provider popovers, and Settings now cover partial data, provider connections, and the approved UI preferences without moving secrets into Swift persistence.

Implementation and contract evidence:

- `Overview`, provider popovers, and Settings use shared presentation models for partial usage/quota states, neutral unavailable rendering, provider rows, quota windows, resets, stale/error indicators, and the Settings action.
- The existing aggregate bridge/Core contract now has the additive `last7DaysDaily` field: exactly seven chronological dated `{date,totalTokens}` points, including legitimate zero days, with checked token aggregation. Swift treats an absent additive field as `[]` for compatibility.
- The Cursor Settings path adds the safe, idempotent `needlbar_cursor_clear_session_json` ABI backed by Rust-owned session clearing. It returns only the disconnect result, releases its response, and preserves token redaction.
- Cursor input remains transient `@State`; import/clear run off-main, clear the input before work completes, and serialize connect/reconnect/disconnect operations so rejected actions retain no token and cannot race an accepted action.

Task 13 implementation commits on `main`:

- `e10cad3` — add AI usage popovers and Settings.
- `0a9cda1` — harden enabled-provider quota selection and off-main secret handling.
- `7720c81` — serialize Cursor connection actions.

Verification evidence:

- TDD RED coverage first caught the missing presentation models, additive `last7DaysDaily` bridge/Core field, and missing `needlbar_cursor_clear_session_json`; subsequent RED regressions covered enabled-provider headline selection, transient-input clearing, and serialized slow Cursor actions.
- Final review completed three rounds and approved with no findings.
- Root fresh verification passed: `cargo test -p needlbar-bridge` — 8 unit plus 7 integration/contract tests (15 total); `swift test --filter PopoverPresentationTests` — 10 tests.
- `source /Users/taejunoh/.cargo/env && make test` passed with Swift 51 tests and pinned `tokscale-core` 1372 passed, 0 failed, 1 ignored.
- `git diff --check` passed and `git -C vendor/tokscale-core status --short` was clean at pinned revision `53f9eefffd3278fd430076531548f7b1f5861f9a`.
- Bounded `make run` built and launched Needlbar; Ctrl-C stopped the foreground process group and a follow-up process check found no lingering Needlbar process.
- Live interactive menu-bar clicks and a real Cursor-session smoke were not performed in the noninteractive environment; automated seams cover secret clearing and connection ordering.
- The daily series and Cursor disconnect are deliberate additive bridge-contract extensions required by the Task 13 plan, not a product redesign or scope deviation. No other approved-design deviation was made.
- Remote verification is complete: Task 13 CI run [31857311990](https://github.com/taejunoh/needlbar/actions/runs/31857311990) passed in 4m49s at tested head `0d73338aa9d79f40de42192d5715a60a824c15a6`. Task 14 remains the next implementation task.

## Task 14 Verification

Task 14 is complete and the final reviewer approved the implementation in review round 2. Diagnostics, privacy guardrails, public documentation, and the full feature-only integration seam now enforce the approved v0.1 boundaries.

Implementation and contract evidence:

- Rust diagnostics use safe DTOs with fixed provider, subsystem-status, source, and error-code enums. Swift uses a strict diagnostics decoder. The bounded observation store records only actual usage/quota ABI statuses, timestamps, and safe codes; it performs no extra source, credential, or provider-response scans.
- Redaction coverage exercises the real exported C usage, quota, diagnostics, and free functions plus safe `BridgeError` serialization. `CLAUDE-CANARY-SECRET`, `CODEX-CANARY-SECRET`, and `CURSOR-CANARY-SECRET`, a raw path, and an email are absent while safe provider/code/action fields remain available.
- The feature-only fixture runtime drives the real C ABI through `RustBridge`, the usage/quota repositories, and `ProviderSnapshotStore` end to end. It covers usage and quota for all three providers, deterministic constrained Cursor selection, and partial Codex failure isolation without erasing other providers.
- Eight public documents lock the architecture, privacy, provider boundaries, security, contribution, and project usage contracts. Diagnostics and privacy surfaces exclude tokens, cookies, emails, raw paths, prompts, responses, and source code.
- The integration work discovered and fixed the `estimatedCostUsd` versus approved `estimatedCostUSD` wire mismatch with an explicit Rust serialization rename.
- The test harness feature is absent from the production C header and default bridge archive. `make swift-test` uses an exit/signal trap to restore the production bridge and clean SwiftPM artifacts, including after interrupted or failed test runs; archive/header checks found no `needlbar_test_*` markers.

Task 14 implementation commits on `main`:

- `5c0e339` — add diagnostics, privacy guardrails, public documentation, and feature-only integration coverage.
- `9e56abc` — harden ABI redaction, wire compatibility, and test artifact hygiene.

Verification evidence:

- TDD RED coverage first caught the absent diagnostics module/decoder and outcome mapper; follow-up RED coverage caught the real ABI `estimatedCostUSD` mismatch and stale SwiftPM static-library reuse.
- Root fresh `make test` exited 0 with Swift 54 tests and pinned `tokscale-core` 1372 passed, 0 failed, 1 ignored.
- `cargo clippy --workspace --all-targets --all-features -- -D warnings` passed.
- `swift build -c release` exited 0. It emitted pre-existing, non-blocking macOS object-version/Apple linker warnings; the release build succeeded.
- `git diff --check` passed and `git -C vendor/tokscale-core status --short` was clean at pinned revision `53f9eefffd3278fd430076531548f7b1f5861f9a`.
- Strings checks over the release archive and production header found no `needlbar_test` markers.
- The feature-only test harness is a deliberate test-only integration seam required by the Task 14 plan, not a production feature or design deviation. No other approved-design deviation was made.
- The first Task 14 CI run [31859272045](https://github.com/taejunoh/needlbar/actions/runs/31859272045) failed only after the builds because the Makefile symbol audit invoked unavailable `rg`; no test or build failed. Systematic diagnosis produced follow-up commits `c27b3b5` (portable `strings`/`grep` audit), `bd8b439` (trap-before-`mktemp` and signal cleanup), and `8e24654` (restoration-failure priority). Reviewers approved the fixes, and restricted-PATH local `make test` passed with Swift 54 and pinned core 1372 passed/1 ignored.
- Remote verification is complete: Task 14 CI run [31859898712](https://github.com/taejunoh/needlbar/actions/runs/31859898712) passed in 4m52s at tested head `8e246543ef89bc789582e646d81c2cc7a6807492`. Task 15 remains the next implementation task.

## Task 15 Verification

Task 15 completes the approved v0.1 implementation plan. The final independent reviewer approved the packaging, smoke, cleanup, and release-workflow implementation after the review rounds.

Implementation and artifact evidence:

- The production build is an arm64 macOS 14 Rust/Swift accessory app with no test-only runtime feature. Packaging produces `dist/Needlbar.app` and `dist/Needlbar-macos-arm64.zip`; the app bundle contains `Contents/Info.plist`, the arm64 `Contents/MacOS/Needlbar` executable, and `Contents/Resources/ThirdPartyNotices.txt`. The zip has `Needlbar.app` at its archive root.
- `make package` applies an ad-hoc signature accepted by strict `codesign` verification. `scripts/smoke-app.sh` validates plist, signature, and arm64 executable identity, launches the exact bundle executable, and performs bounded cleanup.
- Smoke cleanup captures the launched PID, parent PID, exact executable command, and `ps lstart` identity before signaling. PID reuse/identity mismatch, deferred `INT`/`TERM`, bounded mismatch return, fixture-directory cleanup, and exact-PID regressions are covered; cleanup never signals an unverified process.
- CI gates run workspace Cargo tests/strict Clippy, `make test`, package, packaged-app smoke, and arm64 artifact upload. The tag release workflow hard-gates stable publication on Developer ID certificate/keychain setup, Apple ID/team/app-specific-password secrets, then signs, notarizes, staples, re-verifies, and publishes the zip.
- README install/privacy requirements, MIT licensing, Tokscale attribution, and third-party notices are included. `MACOSX_DEPLOYMENT_TARGET=14.0` preserves the approved macOS 14 floor and removes the locally observed Rust object-version linker warning.

Task 15 implementation commits on `main`:

- `d120264` — package and verify the Needlbar macOS release.
- `6d1c240` — harden PID identity and deferred-signal cleanup.
- `fecb08c` — bound identity-mismatch cleanup without synchronous waiting.
- `5adaa7f` — close the fixture cleanup window around temporary directories and signals.
- `a8e82fc` — harden fixture child identity capture and exact cleanup.

Final acceptance evidence:

- From the initialized submodule checkout, the pinned revision check, `cargo test --workspace`, `cargo clippy --workspace --all-targets --all-features -- -D warnings`, `make test`, `make package`, `./scripts/smoke-app.sh`, and `git diff --check` all passed.
- Root final gate reported Swift 54 tests, pinned `tokscale-core` 1372 passed with 1 ignored, strict workspace Clippy success, clean vendor state at `53f9eefffd3278fd430076531548f7b1f5861f9a`, and clean plist/codesign/file/unzip/artifact checks. Focused smoke cleanup regressions passed repeatedly with no lingering Needlbar process or fixture directories.
- The first production `make run`/packaged-app smoke launched and terminated cleanly; the exact PID was cleaned and no Needlbar process remained.
- No implementation or approved-design deviation was made. The macOS 14 deployment-target setting is an explicit build correction that preserves the approved platform floor.

- Hosted Task 15 verification is complete: CI run [31861693135](https://github.com/taejunoh/needlbar/actions/runs/31861693135) passed in 8m33s at tested head `98203636d5c8a5d5dd99cc2e575f18fb2ae7cea7`. Rust workspace tests, strict Clippy, `make test`, package, cleanup regression, packaged smoke, and arm64 artifact upload all passed.
- Uploaded artifact `Needlbar-macos-arm64` has API id `9240875960`, size `5,139,200` bytes, was created `2026-08-15T03:32:10Z`, is not expired, and expires `2026-11-13T03:23:36Z`. Its downloaded `Needlbar-macos-arm64.zip` is 5,151,078 bytes with SHA-256 `1358d46f0c0ec29474e43d458a6b0c3751931df6ca9236d56a75a218ab7dccbe`; unzip integrity passed with `Needlbar.app` at the root, correct `Contents`, and no `dist` prefix, `__MACOSX`, or AppleDouble files.

Release acceptance intentionally not claimed:

- No git tag or GitHub Release was created.
- Local Developer ID signing, strict verification, and hardened-runtime checks passed. Notarization, stapling, and publication were not run because the required secrets were not provided; the release workflow refuses to publish an ad-hoc stable artifact when they are absent.
- Manual Accessibility click-through and partial live smoke were performed on 2026-08-15; the full provider matrix remains incomplete for Claude quota/auth fallback, Cursor usage/quota with an explicit session, and the Codex CLI fallback.

## Credentialed/Manual Release Acceptance — 2026-08-15

- On a supported Mac, the packaged app launched as an accessory/menu-bar app with Overview as the only initial item. macOS Accessibility click-through opened the Overview popover, Settings window, and Codex provider popover. Enabling Codex added a second menu item; disabling it restored the single Overview item. An immediately-read `AXValue` can be stale after a press, but defaults, menu state, and rendered state agreed; no product bug was found.
- A one-process ABI run returned usage successfully for Claude and Codex, with seven daily points each; Cursor returned `noUsageData`. Quota returned one successful Codex window; Claude observed `authenticationExpired` followed by `rateLimited`; Cursor returned `requiresAuthentication`/`connectCursor` because no session was available. Diagnostics reflected these statuses safely. The Codex CLI fallback was not forced because its primary source succeeded.
- A standalone usage scan completed in approximately 89 seconds on the large local history during the second controlled run. The UI stayed responsive and displayed last-known-good data; this is a non-blocking performance observation unless the approved specification changes.
- Gatekeeper rejected an unstapled/unnotarized copy as expected after the local Developer ID sign/strict-verification/hardened-runtime check. The GitHub repository secret list is empty, so the stable notarization workflow cannot run. No Cursor session was available.

Remaining release acceptance: retry Cursor explicit-session connection once with a fresh current session token obtained through the documented supported route, without broadening to browser crawling; then configure the required GitHub notarization/release secrets and run the notarize/staple/Gatekeeper gate. The Codex CLI fallback remains unforced. Only after those gates may the user authorize a v0.1 tag/release.

## Final v0.1 Continuation

The original fifteen-task implementation plan and hosted CI/artifact verification are complete. Release acceptance is now paused by the approved authentication amendment below; complete its separate follow-up plan and verification before returning to credentialed/manual release acceptance and a user-authorized v0.1 tag/release.

## Approved Authentication Amendment — 2026-08-25

> The provider-managed browser-login and Cursor-paste records below are historical records
> from before the approved 2026-08-26 Cursor local-usage/dashboard amendment. Their Claude
> and Codex requirements remain active; every Cursor session-token, private-endpoint, and
> connection requirement is superseded by the amendment and is not an active instruction.

The user approved a deliberate post-plan design change before release acceptance:

- Claude gains `Sign in with Claude`, launching `claude auth login --claudeai` as an explicit user action.
- Codex gains `Sign in with ChatGPT`, launching `codex login` as an explicit user action.
- The provider CLIs continue to own browser navigation, OAuth callbacks, token refresh, and credential storage.
- Needlbar does not add an OAuth client, persist or expose Claude/Codex tokens, read browser profiles, or retain child-process output.
- The user explicitly approved access to Claude Code's exact provider-owned macOS Keychain item after clicking Connect. Raw credentials remain ephemeral inside Rust quota code and never cross the C ABI; background refresh uses interaction-forbidden access and never displays Keychain UI.
- Cursor retains the current explicit validated session-token Connect/Reconnect/Disconnect path. Cursor's documented CLI browser login does not expose the personal usage/quota handoff required by Needlbar.
- AppKit owns login-process lifecycle; `NeedlbarCore` gains typed background/user-initiated quota intents; Rust adds dedicated Claude-only and Codex-only post-authentication quota exports but no login/OAuth callback API.

The approved delta spec is `docs/superpowers/specs/2026-08-25-provider-managed-browser-login-design.md`. The test-first execution plan is `docs/superpowers/plans/2026-08-25-provider-managed-browser-login.md`.

### Task 1 Follow-Up Verification

Task 1 of the provider-managed browser-login follow-up is complete and review-approved. The implementation was delivered in focused commits:

- `6611ac0` — add prompt-safe Claude credential resolution.
- `35cecf0` — cover Claude bearer canary redaction.
- `57331fa` — confine the Claude test endpoint seam.

TDD RED was observed for the missing credential-access API and the follow-up test seams before implementation. Final verification passed: Claude integration — 16 tests; full `needlbar-quota` — 46 tests; formatting check; Clippy with `-D warnings`; default Cargo check; and `git diff --check`.

No real Keychain access, UI interaction, or external provider call was performed. The spec-compliance review passed, and the code-quality review passed with no issues. The pre-existing Task 15 verification remains valid for the current code, but release acceptance remains paused; the full authentication amendment is not complete.

### Task 2 Follow-Up Verification

Task 2 of the provider-managed browser-login follow-up is complete and review-approved. The implementation was delivered in focused commits:

- `fc76d64` — map `PermissionDenied` through the bridge integration path, restoring the full workspace green after Task 1.
- `ca80091` — add provider-specific Claude/Codex quota ABI exports.
- `8b6fd5c` — resolve diagnostics/runtime review fixes.
- `09112dc` — scope fixture sessions and remove production fallback behavior.
- `7adc458` — harden zero-session handling.

The provider-specific exports are `needlbar_claude_user_initiated_quota_snapshot_json` and `needlbar_codex_quota_snapshot_json`. Claude's explicit login path uses `UserInitiatedAllowUI`; the all-provider path remains `BackgroundNoUI`; and the Codex-only path does not invoke unrelated providers.

Verification evidence:

- FFI contract — 3 tests; quota contract — 6 tests; redaction contract — 6 tests; full bridge suite passed.
- Clippy with `-D warnings` passed; full `make test` exited 0 with Swift 55 tests and pinned `tokscale-core` 1372 passed, 0 failed, 1 ignored.
- No real Keychain, network, or UI interaction was performed; only pre-existing linker warnings remain.
- Final spec-compliance and code-quality reviews approved with no Critical, Important, or Minor findings.

Release acceptance remains paused, and the full authentication amendment is not complete.

### Task 3 Follow-Up Verification

Task 3 of the provider-managed browser-login follow-up is complete and review-approved. Typed quota refresh intents, dedicated provider calls, and generation-scoped coordinator fairness are implemented without browser, Keychain, or network interaction.

Implementation and contract evidence:

- Typed background and user-initiated quota intents are carried through the bridge/repository/coordinator path; Claude and Codex use dedicated provider calls, while Cursor is explicitly unsupported for typed provider refresh.
- Rust-owned C strings are freed exactly once by exact pointer, and generation-scoped waiters complete exactly once. Requested-provider failures remain scoped to the requested provider.
- Background freshness gates and ticket fairness preserve the approved refresh behavior, and quota refresh has no usage side effects.

Task 3 implementation commits:

- `843d588` — initial typed quota refresh implementation.
- `0095163` — fix waiter generation and protocol behavior.
- `f910e9a` — add dedicated validation and fairness coverage.

Verification evidence:

- Final Bridge suite: 15 tests passed.
- Final coordinator suite: 23 tests passed.
- Final Swift suite: 80 tests passed.
- `make swift-test` and `make test` exited 0.
- The implementation is spec-compliant; the quality review found no Critical, Important, or Minor findings.
- No browser, Keychain, or network interaction was performed, and no provider login command was launched.

Release acceptance remains paused. Task 4's non-TTY manual gate is complete; continue with Task 5 before returning to the remaining release-acceptance checks.

### Task 4 Automated Verification

Task 4's automated implementation is complete and final spec-compliance and code-quality reviews passed with no open Critical or Important findings. The separate user-authorized non-TTY provider compatibility gate also passed, so Task 4 is accepted as complete.

Implementation commits through the current head `3364c3c` include the provider login coordinator, direct POSIX runner, bounded termination/reaping hardening, deterministic syscall seams, admission lifetime fixes, and the documented gate result. No provider credentials, account identifiers, or login URLs are recorded here.

Verification evidence:

- `make swift-test` passed in five consecutive runs, with 113 Swift tests each run.
- `make test` passed cleanly after the final Task 4 implementation and test hardening.
- `git diff --check` passed and the working tree is clean.
- The final automated review evidence covers process lifecycle, signal/reap races, exact executable/argv/env/fd/CLOEXEC contract, cancellation/timeout/stop coalescing, descendant isolation, and failure-path bounds.

### Task 4 Non-TTY Provider Compatibility Gate

The user-authorized non-TTY compatibility gate passed on 2026-08-25 using the implementation runner's exact contract: direct `posix_spawn`, exact executable path and fixed argv, stdin from `/dev/null`, stdout/stderr from `/dev/null`, allowlisted environment, and no shell, PTY, output parsing, or credential capture.

- Claude Code 2.1.238: the resolver selected `/Users/taejunoh/.local/bin/claude`; `auth login --claudeai` opened the provider-owned browser and exited with status 0 after 207.856 seconds. The sanitized status was `loggedIn: true`, `authMethod: claude.ai`.
- Codex CLI 0.142.5: the resolver selected `/opt/homebrew/bin/codex`; `login` opened the provider-owned browser and exited with status 0 after 17.626 seconds. The sanitized status was `Logged in` / `ChatGPT`.

No provider login child remained after either run. The production Rust archive was restored without test symbols, the temporary manual test was removed, and the worktree remained clean. No account identifiers, URLs, credentials, or provider CLI output were persisted in project files.

### Task 4 approved implementation deviation — direct POSIX spawn

The approved Task 4 implementation keeps AppKit as the application/lifecycle owner but replaces the planned Foundation transport with direct macOS `posix_spawn` and parent-owned nonblocking `waitpid`. Foundation Process was rejected because it can reap asynchronously and exposes only a numeric PID; direct spawn/waitpid preserves PID identity until Needlbar itself reaps the child.

The single session actor is the sole waitpid owner. The runner resolves an exact executable URL/path (never `posix_spawnp`), validates NUL-free executable/argv/envp values, passes the executable path as `argv[0]` followed by fixed arguments, builds an allowlisted `envp`, connects stdin to `/dev/null` read and stdout/stderr to `/dev/null` write through spawn file actions, and sets `POSIX_SPAWN_CLOEXEC_DEFAULT`. It polls `waitpid(WNOHANG)`, retries `EINTR`, treats `ECHILD` as an invariant violation with no further signal, switches to reap confirmation after `ESRCH`, and bounds other signal failures. Timeout, cancellation, and app stop coalesce into TERM, bounded grace, KILL, and final reap of the direct PID only; descendants are never targeted.

Task 4 verification included harmless real-child normal and TERM-only exits, TERM-to-KILL, cancellation, timeout, cancel-plus-stop coalescing, pre/post-spawn cancellation, syscall-seam `WNOHANG`/exit/`EINTR`/`ECHILD`/`ESRCH`/KILL-failure cases, exact argv/env/fd/CLOEXEC assertions, descendant isolation, and the user-authorized non-TTY provider command compatibility gate.

### Task 5 Verification

Task 5 is complete and final spec-compliance and code-quality reviews passed with no open findings. Settings and provider popovers expose the approved Claude/Codex browser-login actions, and app termination now preserves the required direct-child cleanup and retry semantics.

Implementation commits:

- `6f0a5fc` — expose Claude and Codex browser login.
- `fd5935c` — document the approved degraded termination behavior.
- `12cacf8` — report bounded login cleanup state.
- `a308b29` — keep the app alive while a login child is reaped.
- `675a713` — revalidate login process ownership.
- `c14cc39` — close login admission during termination.
- `3fdff59` — reopen login admission after a negative termination reply.
- `4eca8b5` — avoid nested task polling in the login runner.

Behavior and contract evidence:

- Login cleanup reports either `allChildrenReaped` or `backgroundReaping`. A persistent signal or `waitpid` failure sends exactly one negative AppKit reply, does not stop refresh, keeps the app/coordinator and affected provider admission alive while the actor reaps the exact child, and permits a later termination request to retry cleanup.
- Successful termination remains conditional on all login children being reaped before refresh shutdown. Concurrent termination requests coalesce, and admission closes during cleanup so no new login can race termination.
- The coordinator retains exact PID ownership through background reaping and resumes admission only after a denied termination decision; no credentials, account identifiers, or provider output are persisted.

Verification evidence:

- Repeated `make swift-test` runs were green, and the latest agent-reported `make test` completed successfully; final root verification remains the next verification step.
- Final Task 5 spec-compliance and code-quality reviews passed with no Critical, Important, or Minor findings.
- The Task 4 non-TTY compatibility gate remains accepted for Claude Code and Codex; no additional provider login was run during Task 5 implementation.

### Task 6 Final Verification and Claude Credentialed Acceptance — 2026-08-26

Task 6 implementation and Claude credentialed acceptance are complete for the exercised path. The following focused fixes were applied and reviewed:

- `3202474` — split the Claude Keychain lookup into reference and data phases while retaining the exact `Claude Code-credentials` service.
- `fe88442` — select the single accepted macOS Keychain item from the returned item list.
- `61e2d5f` — force the Swift release executable to relink during packaging without clearing SwiftPM caches.
- `226bda5` — accept explicit `null` Claude reset timestamps.
- `7d43804` — run the packaging relink regression through the default `make test` path.

Credentialed acceptance evidence:

- With Claude Code 2.1.238, the user-authorized `/Users/taejunoh/.local/bin/claude auth login --claudeai` flow completed successfully through the provider-owned browser.
- The exact Keychain service returned exactly one parseable item. No Keychain UI prompt appeared because access was already allowed; a prompt is not required when exact-item access succeeds.
- The live packaged app produced fresh Claude quota and fresh Codex quota. Claude Settings showed `Connected.` directly. The first Codex button attempt showed `Login incomplete.` because a new provider-auth tab was left incomplete and an already-successful tab was mistakenly treated as the current flow; this was an acceptance procedure error, not a product change.
- The exact `/opt/homebrew/bin/codex login` non-TTY revalidation completed the current provider flow for the account/workspace and exited 0. The Needlbar Codex button was then run again through a newly completed provider flow; Settings showed Codex `Connected.` and fresh Codex quota. Login-child completion was observed.
- Raw credentials and account data were never printed, persisted, or copied.

Fresh verification evidence:

- Claude integration: 17 tests passed; FFI contract: 3 passed; quota contract: 6 passed; redaction contract: 6 passed.
- Strict workspace Clippy passed. `make test` passed with the pinned `tokscale-core` suite at 1372 passed, 0 failed, 1 ignored, and Swift at 124 passed.
- The packaging regression passed through `make test`; codesign verification, zip creation, and packaged-app smoke passed. `vendor/tokscale-core` remained clean at the approved pinned revision.
- Specification and code-quality reviews were approved after the `package-test` CI linkage was added.
- Open PR #1 ([github.com/taejunoh/needlbar/pull/1](https://github.com/taejunoh/needlbar/pull/1)) remains open, unmerged, and currently `MERGEABLE`.
- The provider implementation/status head validated by hosted CI is `b3d116071d0ed3200b4ea431e2d65657329987ab`; run [32987657091](https://github.com/taejunoh/needlbar/actions/runs/32987657091) for that exact head completed `SUCCESS` at `2026-08-26T16:26:20Z`; the `test` job passed.
- The following status update is docs-only and changes no product code.
- Historical outage evidence: hosted CI run [32984248738](https://github.com/taejunoh/needlbar/actions/runs/32984248738) was queued with zero jobs while GitHub's official Actions status reported `major_outage` at `2026-08-26T15:11:58Z`.

### Cursor Explicit-Session Acceptance — 2026-08-26

- Packaged-app Settings showed Claude and Codex `Connected`; the Cursor session store was absent before the attempt.
- After the user's approved Connect action, the secure field was not read or exposed. The UI returned exactly the safe generic message `Cursor could not be connected.`, and the Cursor session store remained absent.
- This result does not establish a product bug or prove remote verification failure: input validation, network/provider verification, ABI/runtime, and post-verification save failures converge to the same safe generic UI, and success is returned only after save.
- The Settings secure field initially accepted typed input but not `Command-V` because the programmatic accessory app did not install a native Edit/Paste command. `ApplicationMenuInstaller` now installs or repairs `NSText.paste(_:)` with a `nil` target and the Command-`V` key equivalent so AppKit routes paste through the current first responder. Repeated installation does not create app-owned duplicates, and pre-existing external menu content is not deleted.
- TDD covered the missing installer, native selector/target/key contract, normal-path idempotence, malformed Paste repair, and preservation of pre-existing same-title menu content. The focused suite passed 3 tests; specification and code-quality reviews approved the final contract and implementation.
- Fresh root verification passed: `swift test --filter ApplicationMenuInstallerTests` ran 3 tests with 0 failures; `make test` exited 0 with the pinned `tokscale-core` suite at 1372 passed, 0 failed, 1 ignored and Swift at 127 passed; the package-app relink regression passed; `make package` produced the packaged app successfully.
- A packaged-app manual smoke copied only the harmless fixture `NEEDLBAR-PASTE-SMOKE`, focused the Cursor secure field, and pressed `Command-V`. Masked input appeared. The field and clipboard were immediately cleared, and Connect was not pressed. No provider token or clipboard contents were printed, logged, persisted, or exposed.
- Hosted CI run [32996703404](https://github.com/taejunoh/needlbar/actions/runs/32996703404) passed at Cursor paste implementation head `6c6f494d1fc66c0772dbae2ea4905dc245291bc8`: Rust tests and strict lint, complete project tests, arm64 packaging, cleanup regression, packaged-app smoke, and artifact upload all completed successfully.
- Blocker/next action: the user must paste a fresh current Cursor session token obtained through the documented supported route, without whitespace or newlines, and retry Connect once. Do not broaden the flow to browser crawling, and do not record or request the token in project documentation or chat.

Release remains unreleased: no tag or GitHub Release was created, and notarization/stapling/publication were not run.

## Required Next Action

Cursor amendment Tasks 1–5 are complete, the final whole-branch review is clean, and PR #1
remains open and `MERGEABLE`. The next external gate is the notarization/release-secrets
gate. Preserve the unreleased and unmerged status; no merge, tag, or release action is
authorized here, and never request or record a Cursor session token.

## Cursor Local Usage and Dashboard Amendment — 2026-08-26

The approved amendment replaces Cursor session-token authentication, remote usage hydration,
and personal quota retrieval with local-cache usage and a fixed Spending dashboard action.
The implementation is complete through Task 4; this section records the Task 5 acceptance
state and deliberately supersedes the older Cursor records above.

### Task 1–4 implementation commits

- `ec18fcd` — retire Cursor personal quota integration.
- `ebc6175` — make Cursor usage local-cache only and add the no-read cleanup migration.
- `b6251f5` — remove forced Cursor refresh state.
- `4b38fc7` — exclude retained Cursor quota windows from headlines.
- `5c79f49` — link Cursor quota-unavailable actions to the Spending dashboard.

### Task 1–4 verification summary

- Task 1 RED: the Cursor provider returned `RequiresAuthentication` with the old session
  path; GREEN: the provider and bridge contracts returned Cursor-scoped
  `providerUnavailable` with no action, and strict quota/bridge tests passed.
- Task 2 RED: the cleanup module was absent; GREEN: local-cache usage, no-read descriptor-
  relative cleanup, ABI removal, diagnostics, redaction, workspace Clippy, and bridge
  contracts passed.
- Task 3 RED: Swift still referenced the removed forced usage export and integration still
  expected a Cursor quota window; GREEN: one normal usage path, local Cursor usage, and
  unavailable Cursor quota passed the focused Core/presentation and full project gates.
- Task 4 RED: the typed Spending action and opener seam were absent; GREEN: popover,
  Settings, routing, packaging, smoke, and full project tests passed.

### Task 5 acceptance state

- Active documentation states that Cursor usage reads only an existing compatible
  `~/.config/tokscale/cursor-cache/usage.csv`; Needlbar does not create, refresh, or claim
  freshness for it.
- Cursor quota is unavailable inside Needlbar. Settings and the Cursor popover expose one
  typed `Open Cursor Spending` action to exactly `https://cursor.com/dashboard/spending`.
- Needlbar does not use Cursor credentials, browser cookies, private endpoints, or remote
  usage hydration. The one-shot migration removes only the obsolete Needlbar-owned
  `cursor-session.json` file without reading it and preserves the local usage cache.
- Safe existence-only preflight found no obsolete session file and no local cache in the
  acceptance home (`legacy_session_exists=false`, `cursor_cache_exists=false`). No file
  contents, clipboard, cookies, browser storage, or credential material were inspected.
- Fresh `cargo clippy --workspace --all-targets --all-features -- -D warnings`, `make test`,
  `make package`, `make smoke`, and `git diff --check` exited 0. `make test` reported 1372
  pinned-core tests passed with 1 ignored, 128 Swift tests passed, and package-test passed.
- The initial Task 5 run, before `dc7e29a`, recorded the required exact `cargo fmt --check`
  exiting 1 solely on pre-existing formatting differences throughout the non-owned
  `vendor/tokscale-core` submodule. The owned packages passed
  `cargo fmt -p needlbar-bridge -p needlbar-quota -- --check`; the submodule was not changed
  or reverted.
- Packaged-app launch was confirmed. In this GUI session, the LSUIElement status item had no
  Orca-accessible window and the status-bar surface is unavailable to the computer-use
  provider, so a live Settings/popover click-through could not be completed. Structural
  Swift tests passed for Claude/Codex login rows, the Cursor local-cache explanation, the
  single Spending action, no credential controls, both routes, and the exact URL.
- Existence-only post-launch checks remained `legacy_session_exists=false` and
  `cursor_cache_exists=false`; no file contents, clipboard, cookies, browser storage, or
  credential material were inspected. The packaged process was only inspected by exact path
  and was terminated after the smoke attempt.

Task 5's fix round replaces a stale positive `connectCursor` decoding fixture with a generic
future-action unknown-value assertion, so the retired action appears only in approved
historical or redaction-negative records. The workspace formatting boundary now excludes
the vendored path dependency, so literal stable `cargo fmt --check` covers the owned
workspace and passes; tokscale-core remains a pinned transitive dependency and is explicitly
tested and linted through its manifest in Makefile/CI, with no vendor source or revision
change. The live packaged UI was then verified on display 2: Settings showed Claude and Codex rows,
the Cursor local-cache explanation, one Spending button, and no Cursor credential controls;
the Settings action and Cursor popover action each opened the exact
`https://cursor.com/dashboard/spending` URL. Evidence is retained only as the
local-only cropped/redacted `local-only/task5-settings-connections.png` and
`local-only/task5-cursor-popover.png` under the Task 5 SDD directory. Fix-round commit
`dc7e29a44b521fa417b0ca20e5036e9afc2df7e`
passed exact-head CI run [33018740992](https://github.com/taejunoh/needlbar/actions/runs/33018740992),
including owned workspace tests, explicit vendored tokscale-core test and clippy, full
Swift/package verification, and packaged-app smoke checks. The follow-up cleanup restores the
existing CI workspace test's original feature scope while retaining bridge-test runtime
coverage in Makefile and the explicit vendor checks. The live-acceptance commit
`4ec1081ae982e3b03759230ace6ccc38d7e32934` passed exact-head CI run
[33019798610](https://github.com/taejunoh/needlbar/actions/runs/33019798610), with every step
successful, including the packaged visual-acceptance build path. This status-only update
records that completed run/head; any exact-head CI generated for this status-only commit will
be recorded only in the untracked Task 5 report, not through another STATUS commit, with no
tag or release action authorized here.

The follow-up nested-worktree review fix `893309a` excludes the `.worktrees` prefix
from Cargo workspace discovery and verifies the pinned vendor through a portable
detached-worktree helper; no vendor source or revision changed.

### Final whole-branch review and closeout

The final review is clean. Fix `bed1037` makes Cursor `providerUnavailable` render as
unavailable in NeedlbarCore and the bridge, and removes the stale controller copy. Exact-head
CI run [33025188508](https://github.com/taejunoh/needlbar/actions/runs/33025188508) completed
successfully. Independent verification also passed: `cargo fmt --check`, workspace Clippy,
`make test`, `make package`, `make smoke`, and `git diff --check`; the pinned
`tokscale-core` revision remains `53f9eefffd3278fd430076531548f7b1f5861f9a`. A direct
pre-merge vendor-Clippy invocation from this nested worktree can discover the outer Cargo
workspace; fresh-checkout CI vendor Clippy passed, and the portable detached-worktree helper
preserves local verification without changing the vendor.

## Release Validation Continuation — 2026-08-27

Task 5 of tagless release validation is documented and contract-checked. The reusable
fake-tested `scripts/notarize-app.sh` and split `.github/workflows/release.yml`
validate/publish workflow are implemented. Manual dispatch is tagless and produces only an
Actions artifact; `validate` is read-only, while `publish` is write-enabled only for future
`v*` push tags. This implementation did not configure or read a protected GitHub Environment
secret. No real notarization, stapling, Gatekeeper acceptance, merge to `main`, tag, public
GitHub Release, or distribution is claimed here.

The next gate is merge to `main`, authorized protected Environment setup outside chat, then
tagless manual validation. No tag or release action is authorized here. The older credentialed
release and Cursor-session records above remain historical; the active Cursor contract is
local-cache-only and never requests or records a Cursor session token.

## Credentialed Tagless Release Validation — 2026-08-29

This section supersedes the preceding continuation point while preserving it as historical
record. Credentialed tagless release validation is complete against remote `main` head
`eec51a57f9acd23ab238f1d02d546e2e6d568966` (merge commit `eec51a5`, PR #2).

- GitHub Actions Release run [33272883313](https://github.com/taejunoh/needlbar/actions/runs/33272883313)
  was dispatched with `workflow_dispatch` on `main`; it completed successfully, created at
  `2026-08-29T20:12:49Z`, and updated at `2026-08-29T20:24:01Z`.
- The `validate` job succeeded through Swift 6 toolchain selection, complete project
  verification, arm64 packaging, packaged-app smoke, Developer ID signing, Apple
  notarization, stapling, validation/Gatekeeper checks, and artifact upload. The `publish`
  job was skipped as required for tagless dispatch.
- At post-run API verification, artifact `Needlbar-macos-arm64-notarized` was present at
  5,180,723 bytes, was not expired, and was set to expire `2026-11-27T20:12:50Z`. API
  verification after the run reported zero GitHub releases and zero tags.
- Protected GitHub Environment `release` was configured with the six required secret names
  (`DEVELOPER_ID_APPLICATION`, `DEVELOPER_ID_APPLICATION_CERTIFICATE`,
  `DEVELOPER_ID_APPLICATION_CERTIFICATE_PASSWORD`, `APPLE_ID`, `APPLE_TEAM_ID`, and
  `APPLE_APP_SPECIFIC_PASSWORD`), without recording values. Required reviewer is `taejunoh`;
  `prevent_self_review` is false, admin bypass is disabled, and deployment policies are
  `main` and `v*`.
- The temporary exported local P12 was deleted after secret setup; the macOS Keychain source
  certificate was retained. No password, certificate bytes, Apple ID, or secret value is
  recorded. No Cursor credential was requested, inspected, or recorded.
- Before this documentation edit, the isolated-worktree baseline
  `source /Users/taejunoh/.cargo/env && cargo build && make test` exited 0: Needlbar Rust
  suites passed, pinned `tokscale-core` reported 1372 passed/0 failed/1 ignored, Swift
  reported 129 passed, and the package relink regression and notarize shell contracts passed.

No tag or public GitHub Release was created. Await explicit user authorization for any
version tag/public GitHub Release; until then do not create/push a tag or publish a release.

## v0.2.1 Widgets and Notifications — W1 Verification — 2026-08-31

Task W1 is complete on the isolated execution branch
`codex/v021-widgets-notifications`. The pure `NeedlbarWidgetSupport` SwiftPM target
contains only Foundation DTOs, the validated 64 KiB projection codec, and the
fixed freshness/current-day/reset display policy. It has no dependency on
`NeedlbarCore` or `CNeedlbar`. Document decoding performs its own nested provider
and allowlisted quota-window validation before aggregate checks.

Focused verification passed:

- `source /Users/taejunoh/.cargo/env && make swift-test SWIFT_TEST_FILTER=WidgetProjectionTests`
  — exit 0; named `WidgetProjectionTests` suite ran 12 tests with 0 failures.

Full verification passed:

- `source /Users/taejunoh/.cargo/env && make test` — exit 0; Rust workspace
  suites passed, pinned `tokscale-core` reported 1372 passed/0 failed/1 ignored,
  Swift reported 169 tests in 3 suites with 0 failures, package relink and
  notarization shell contracts passed.

The native signed macOS 14 arm64 widget acceptance remains an external final
gate. The next continuation point is Task W3: extension target and widget
presentation packaging.

## v0.2.1 Widgets and Notifications — W3 Verification — 2026-08-31

Task W3 is complete on the isolated execution branch
`codex/v021-widgets-notifications`. It adds one separately compiled, sandboxed
`NeedlbarOverview` system-medium WidgetKit extension and a synthetic command
contract that verifies its arm64/macOS 14, Swift 6, WidgetKit, source-boundary,
metadata, and entitlement inputs. The extension reads only the bounded
App-Group `NeedlbarWidgetProjection.json` cache and renders malformed,
unsupported, partial-file, or absent projections as unavailable; it performs no
provider, authentication, bridge, or network work. Today explicitly presents
both completeness and freshness, and lists each displayed contributor's own
timestamp so a newer value cannot hide an older stale contributor.

The host registers only `needlbar://overview`. Its strict handler rejects a
query, path, credentials, port, or fragment and opens the cached Overview
without module activation, refresh, bridge access, or login. If Overview is
disabled, a temporary status item is removed on popover close. No W4 host
embedding or packaging change has been made.

Focused verification passed:

- `bash scripts/tests/widget-extension-tests.sh` — exit 0; exact output
  `widget-extension build/metadata contract passed`.
- `source /Users/taejunoh/.cargo/env && make swift-test SWIFT_TEST_FILTER=MenuBarControllerTests`
  — exit 0; named `MenuBarControllerTests` suite and its selected file ran 11
  tests in 1 suite with 0 failures, including strict deep-link acceptance and
  rejection cases.
- `bash scripts/build-widget-extension.sh` — exit 0; an actual Swift 6.3.3
  compiler invocation used explicit `-swift-version 6` and
  `-target arm64-apple-macosx14.0`, produced an arm64 executable, and ad-hoc
  signed/verified it. The output plist reports minimum system version `14.0`.

Full verification passed:

- `source /Users/taejunoh/.cargo/env && make test` — exit 0; Rust workspace
  suites passed, pinned `tokscale-core` reported 1372 passed/0 failed/1
  ignored, Swift reported 186 tests in 5 suites with 0 failures, and the widget,
  package relink, and notarization shell contracts passed.

This ad-hoc native build and synthetic metadata contract do not prove signed
macOS 14 Widget Gallery or App Group acceptance; that remains Integration Task
1's external gate. The next continuation point is Task W4.

## v0.2.1 Widgets and Notifications — W2 Verification — 2026-08-31

Task W2 is complete on the isolated execution branch
`codex/v021-widgets-notifications`. `NeedlbarCore` now captures bounded,
Gregorian local-day provenance around the existing single usage repository call,
keeps that evidence separate from export capture, and preserves independently
stale last-good usage and quota state. It maps only the sanitized widget DTO,
publishes changed accepted bytes atomically through the existing writer, and
reloads the Overview timeline only after a successful changed write. The host
resolves only its configured App Group identifier and owns publisher start/stop;
the widget support target remains WidgetKit-free. No Rust, C bridge, or v0.2.0
export behavior changed.

Focused verification passed:

- `source /Users/taejunoh/.cargo/env && make swift-test SWIFT_TEST_FILTER=WidgetProjectionTests`
  — exit 0; named Core `WidgetProjectionTests` suite ran 24 tests with 0 failures.
- `source /Users/taejunoh/.cargo/env && make swift-test SWIFT_TEST_FILTER=RefreshCoordinatorTests`
  — exit 0; `RefreshCoordinatorTests` ran 26 tests with 0 failures.
- `source /Users/taejunoh/.cargo/env && make swift-test SWIFT_TEST_FILTER=UsageFileWatcherTests`
  — exit 0; `UsageFileWatcherTests` ran 5 tests with 0 failures after replacing
  bounded-yield fixture polling with deterministic completion evidence.

Full verification passed:

- `source /Users/taejunoh/.cargo/env && make test` — exit 0; Rust workspace and
  package contracts passed, pinned `tokscale-core` reported 1372 passed/0 failed/
  1 ignored, Swift reported 182 tests in 3 suites with 0 failures, and package
  relink and notarization shell contracts passed.

The native signed macOS 14 arm64 widget acceptance remains an external final
gate. The next continuation point is Task W3: extension target and widget
presentation packaging.

## v0.2.1 Widgets and Notifications — Task 4 Native Popover Acceptance — 2026-08-31

Task 4's current-host native acceptance was run by the primary agent against the exact
Developer ID-signed candidate
`.superpowers/native-validation/menu-panel.x6vzf2n2yv/Needlbar.app`, with host PID `32737`
confirmed healthy and running from that exact executable path. The candidate had already
passed the fresh full gates and strict nested code-signature verification recorded in the
Task 4 evidence report.

The AppKit display evidence recorded:

- Primary screen frame `(0, 0, 1512, 982)` and visible frame `(0, 0, 1512, 949)`.
- Secondary screen frame `(-503, 982, 2560, 1440)` and the same visible frame.
- On the secondary display, custom panel CoreGraphics bounds `X=1019, Y=-1410, W=300,
  H=353`; converted placement stayed within the visible frame and was centered under the
  clicked status-item anchor when not edge-clamped.
- The retained crop
  `.superpowers/native-validation/menu-panel.x6vzf2n2yv/panel-position-crop.png` shows the
  menu bar ending at approximately 60 px at 2x scale, the panel beginning near y=61, centered
  under the second AI status icon, with no native popover arrow/glass overlap.

Direct native interactions verified:

- Clicking Settings dismissed the panel and opened the Needlbar Settings window.
- Clicking the external SecurityAgent Deny control dismissed the panel.
- A same-app outside interaction dismissed once, but its synthetic click reported
  `unverified/window_not_focused`; no stronger same-app outside-click claim is made.
- Direct native Escape injection was not possible because the nonactivating panel could not be
  focused. Escape behavior remains covered by automated tests only and is not claimed as a
  native result.

This evidence disproves the prior hypothesis that the panel's native popover behavior was
accepted without an outside-click dismissal path. It confirms current-host positioning and
selected dismissal behavior, but does not establish installed-widget rendering/readback,
WidgetKit App Group lifecycle, deep-link/quit/reset/midnight behavior, notification delivery or
remaining permission cases, same-app outside-click behavior beyond the bounded observation,
native Escape, or macOS 14 arm64 compatibility. No tag, push, release upload, or Apple portal
mutation was performed.

The exact command exits, test counts, signing identity hash, bundle/executable paths, and
candidate evidence are retained in
`.superpowers/sdd/2026-08-31-needlbar-v0.2.1-popover-anchor-fix/task-4-report.md`.

## v0.2.1 Widgets and Notifications — Task 4 Final Review Follow-up — 2026-08-31

The final read-only review closed the P1/P3 findings with focused fix commit `dd426ab`
(`fix: guard stale menu panel dismissals`). `AppKitMenuPanelPresenter` now owns a monotonically
increasing presentation generation and captures it in each locally queued dismissal callback;
callbacks from an older presentation cannot dismiss or invoke `onDismiss` for a newer panel.
`StatusItemPresentationAnchor` derives `Equatable`, preserving a direct value-equality contract
for its button and visible-screen frames. The read-only re-review found no new P0–P2 findings.

The previously noted P2 deinit concern is withdrawn as an open finding. Explicit
`MenuBarController.stopObserving` teardown is invoked from both application termination paths and
cancels the presenter token on the main actor. A direct ordinary `deinit` cancellation probe was
rejected by Swift 6's actor isolation (`@MainActor` token cancellation from a synchronous
nonisolated deinitializer), so no `nonisolated(unsafe)` or compiler-baseline-risky workaround was
introduced.

Fresh final verification recorded by the primary agent:

- `source /Users/taejunoh/.cargo/env && make test` — exit 0; Rust workspace green, pinned
  `tokscale-core` 1372 passed / 0 failed / 1 ignored, Swift 245 tests in 11 suites passed, and
  widget-extension, package relink, and notarization shell contracts passed.
- Known linker warnings only: Rust objects built for macOS 26.5 were linked against the macOS
  14.0 deployment target; no test or gate failure resulted.
- `git diff --check` is the root agent's final verification step for this documentation pass.

Native caveats remain truthful: macOS 14 arm64 acceptance is unavailable on this macOS 26 host,
and direct native Escape injection was not accepted because the nonactivating panel could not be
focused. Automated Escape coverage remains green; it is not a native Escape claim.

## v0.2.1 Widgets and Notifications — Final Exact-Source Native Candidate — 2026-08-31

The final native evidence supersedes the earlier candidate path: source HEAD `dd426ab` was
packaged and signed as
`.superpowers/native-validation/final.Nb2q75/Needlbar.app`. PID `54409` remained alive from the
exact host executable path. The candidate uses App Group
`3BMF4LM6TM.com.taejunoh.needlbar`, extension-first Developer ID hardened-runtime signing with
`--timestamp=none`, and strict nested code-signature verification exited 0. The exact widget
extension registration listed one plug-in at the final candidate path. `open needlbar://overview`
exited 0; this command result does not claim a visual deep-link outcome.

The primary agent directly inspected the final screenshot
`.superpowers/native-validation/final.Nb2q75/panel-position-crop.png`. On the secondary display,
the AppKit screen frame was `(-503, 982, 2560, 1440)` and the custom panel CoreGraphics bounds
were `X=972, Y=-1410, W=300, H=353`. The visual evidence shows the menu bar bottom at 60 px and
the panel beginning immediately below near y=61 px at 2x scale, horizontally centered beneath the
second `AI —` status item, with no native arrow/glass overlap.

This final exact-source evidence confirms the bounded current-host panel placement and final
candidate signature/registration. macOS 14 arm64 acceptance remains unavailable. Final native
Escape and outside-click behavior are not newly claimed here; earlier external-system dismissal
evidence remains labeled only at its previously verified scope.

## Compact Dashboard Width and Auth Copy — 2026-09-04

Implementation commits for this bounded change are `925b149` (compact dashboard
width), `0cbc7da` (quota/status copy), and `f402628` (login control). The exact
implemented behavior is: the shared dashboard width constant is 312 points;
the remaining caption is `Quota remaining`; the singleton authentication state
is `Sign-in required`; and the browser-visible login control is `Sign in`, with
the full provider help text and accessibility behavior retained. Fable/data,
authentication, refresh, and menu-bar behavior are unchanged. These are source
and automated-contract facts, not claims of native visual observation.

The corrected focused filter command was
`source /Users/taejunoh/.cargo/env && make swift-test SWIFT_TEST_FILTER='dashboard\|SystemDashboard\|MenuBarController\|MenuPanel\|PopoverPresentation\|AcceptanceFixture'`
— exit 0, Swift Testing 95 tests in 3 suites (XCTest 0 selected/0 failures).
The raw unescaped plan spelling first failed because recipe-shell pipes were
interpreted; this was a command-invocation issue, not a product failure. The
acceptance command was
`source /Users/taejunoh/.cargo/env && make acceptance-test` — exit 0,
AcceptanceFixtureTests 9 tests (XCTest 0 selected/0 failures). The authoritative
serial `make test` rerun exited 0: project Rust reported 132 passing tests; vendored
tokScale reported 1,398 passed, 0 failed, and 1 ignored; Swift reported 392
tests in 15 suites; and the widget, package, and notarization contracts passed.
`make package`, `make smoke`, `git diff --check`, and `git status --short` all
exited 0, with the final status clean.

CI state: this local unpushed branch/documentation commit has not triggered or
verified CI. No CI link or result is claimed.

Known warnings remain: the existing `matching` variable warning; Rust objects
built on macOS 26.5 linked for the macOS 14.0 deployment target; and three
benign test-cleanup messages, `kill: PID: No such process`. All gates still
passed.

The exact source executable was
`/Users/taejunoh/Developer/LFG/needlbar/.worktrees/compact-dashboard-width-copy/dist/Needlbar.app/Contents/MacOS/Needlbar`.
The runtime executable was
`/Users/taejunoh/Developer/LFG/needlbar-runtime/latest/Needlbar.app/Contents/MacOS/Needlbar`.
Both were verified for strict code signing and plist identity, with SHA-256
`182f371aa9e518dc1e5405a328bbd2461b553f22f9ff5999b067dd1124b75f3c`. The
recovery backup
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/Needlbar.app.20260904-080502`
was retained. The old exact runtime PID `42725` received TERM. The source
development PID `45614` command was revalidated as the exact source executable
immediately before TERM to avoid same-bundle ambiguity. The target was copied
via `ditto` and launched as the exact runtime PID `66586`. No atomic replacement
was performed or claimed.

Package/process identity and relaunch were verified; native visual acceptance is
not verified. The Orca macOS provider lacks menu-bar/menu surfaces; both source
and runtime exposed zero accessibility windows and returned `window_not_found`.
No app-only capture exists, so capture path, dimensions, SHA, and sanitization
are all `none`/not applicable. `README.md` and `docs/images/system-dashboard.png`
were deliberately left unchanged.

The following remain unobserved: visual 312-point width, anchor, and bottom
edge; all-enabled content and Fable; compact-height and configuration
restoration; scrolling with fixed chrome; light/dark mode; CPU alignment; no
motion; Settings, Analytics, provider actions, and outside-click behavior; and
the one-line `Sign-in required`/`Sign in` presentation. No configuration was
changed, so no restoration was needed. No provider login, Cursor Spending,
network refresh, credential access, fixture, browser, or full-desktop capture
was used. macOS 14 native acceptance is deferred.

The next continuation is user/manual or future menu-bar-capable native
app-only inspection of the exact installed runtime. Only if a sanitized
312-point capture qualifies should `README.md` or the dashboard image be
updated. Keep the recovery backup until explicit cleanup authorization. No
push, merge, or release is claimed.

## Provider icon alignment verification — 2026-09-04

The approved provider icon/title alignment change is implemented in commits
`630cc34` and `abccf66`. The dashboard provider title row now vertically
centers the official provider icon and title while preserving the existing
caption and Fable baseline semantics.

The focused verification command
`source /Users/taejunoh/.cargo/env && make swift-test SWIFT_TEST_FILTER='providerTitleRowAlignmentPolicy\|dashboardReadabilityKeepsSizeStableAcrossAppearances\|dashboardNaturalHeightTracksEnabledModulesAndProviders\|dashboardVisibleViewUsesMeasuredOrScreenLimitedHeight\|dashboardMeasurementAndVisibleHostsUse312PointWidth\|dashboardReadabilityPreservesSeparateFableSemantics'`
passed 6 tests. The full `make test` gate exited 0 with Swift 408 tests in 17
suites and all full contracts passing. `make package`, `make smoke`, strict
code-signing verification, and `git diff --check` also passed.

The packaged/runtime executable SHA-256 is
`9b3b59b93c86188bb7563a6b41ce8c66c9a4cb673edbd56d3f24df92f0f58251`, with
CDHash `b338b7d337378115d1d3cb4cdee61eace80387ec`. The runtime was installed
with the recoverable backup
`/Users/taejunoh/Developer/LFG/needlbar-runtime/backups/Needlbar.app.pre-alignment-20260904`;
the current normal-launch PID is `47861`.

The sanitized native Aqua app-window-only capture is
`/Users/taejunoh/Developer/LFG/needlbar-native-verification/provider-icon-alignment-abccf66/aqua.png`,
624×876 px (312×438 pt), SHA-256
`ca9478c594701242656c6b66d15825f0a28b897725af45b873460f0d1d215953`.
Direct visual observation confirms that the official Claude icon and title are
vertically centered. Title/value/action content is unchanged, and caption and
Fable baseline/wrapping behavior is unchanged. The 312-point width and
content-driven 438-point height were observed. The current user configuration
displayed only Claude, so native Codex/Cursor rows were not observed.

A safe per-process Dark Aqua override was unavailable, so a packaged Dark
native capture was not obtained; the light/dark hosted fitting-size regression
passed. Compact/full alternate configuration, scrolling, outside-click
dismissal, and anchor behavior are not newly claimed here. No provider login,
Cursor Spending, credential action, asset fallback, configuration change,
public/release app, or full-desktop capture was used. The app was returned to
normal launch after an unsuccessful nonpersistent `-AppleInterfaceStyle Dark`
attempt. CI is unverified and the work is unpushed.

The next continuation point is parent-agent review/integration. macOS 14
acceptance remains deferred.

## v0.1 Constraints to Preserve

- macOS 14+.
- Apple Silicon first.
- Exactly Claude Code, Codex, and Cursor.
- Swift/AppKit owns the shell and presentation.
- `NeedlbarCore` owns normalized state, refresh scheduling, and last-known-good behavior.
- `tokscale-core` owns usage discovery/parsing/deduplication/aggregation/pricing.
- Cursor usage has no Needlbar-owned hydration layer; the pinned engine reads an existing
  local compatible cache only.
- `needlbar-quota` owns quota/auth/reset logic only.
- Usage and quota failures must not erase each other's valid last-known-good values.
- No backend/account system/telemetry or prompt/response/source-code upload.
- No extra v0.1 providers or opportunistic feature expansion.

## Status Update Rule

Whenever work moves forward, update this file with:

- completed task/step,
- verification commands and result,
- current CI state,
- any deliberate deviation from the approved plan,
- exact next continuation point.
