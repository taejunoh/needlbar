# Keep the last quota reading across relaunches

**Date:** 2026-11-30

**Status:** Draft for the user's review. Approval authorizes an implementation plan only.
Implementation, merge, installation, tag and release each still need the user's separate request.

**Scope:** after Needlbar quits and starts again, the app rows and the Overview widget keep the last
successful quota reading, shown as last known with its original time, until a new reading arrives.
It adds to `2026-11-03-claude-usage-report-source-design.md` (states) and amends §10 of
`2026-11-20-claude-plan-usage-unavailable-design.md`. Usage, cost, the status-line source, the
widget schema, alerts and the Claude schedule are unchanged.

## 1. Problem

Quota readings live only in memory (`ProviderSnapshotStore`). At launch the widget publisher starts
before any refresh, `updates()` yields the empty store at once, and the publisher writes a
projection in which every quota row is unavailable. The last reading on disk is overwritten within
milliseconds, and the widget shows "Quota unavailable". Codex fills again from its startup refresh.
Claude fills again only if automatic checks are on; with them off (the default) it stays empty until
the user chooses Check now. The app's own Claude row also starts empty; this has been an open item
since v0.3.12.

## 2. Decisions (user, 2026-11-30)

- **App and widget.** The last reading is stored by the app and restored at launch, so app rows and
  the widget both keep it (not a widget-only carry-over).
- **No age limit.** A restored reading behaves as it would in an app that never quit: "Last checked
  <time>", then the dimmed "Awaiting fresh reading" after its reset.
- **Providers.** Claude and Codex now. The stored format is keyed by provider, so a later provider
  (Gemini and Grok were named; adding them is a separate project) needs no format change.
- **Menu bar unchanged.** It shows a restored percent unlabelled, as it already shows an aged
  in-session value. The open item "the menu bar and Overview show last-known values unlabelled"
  (`docs/HANDOFF.md`) is the next change and will cover both cases. *Superseded 2026-11-30 by
  `2026-11-30-label-last-known-quota-design.md`.*

## 3. Storage

- **File:** `~/Library/Application Support/Needlbar/quota-last-readings-v1.json`. Directory 0700,
  file 0600, written atomically with `POSIXSnapshotFileWriter`, capped at 16 KiB; the same pattern
  as `QuotaAlertLedgerStore`.
- **Format:** `{"schemaVersion":1,"providers":{"<providerID>":{"lastSuccessfulAt":<date>,
  "windows":[{"id":<string>,"usedPercent":<number>,"resetsAt":<date, optional>}]}}}`, encoded with
  sorted keys so equal content gives equal bytes. Dates are JSON numbers, seconds since 1970
  (`secondsSince1970` on both coders), so a time round-trips exactly. A later format uses a new file
  name, so an older build never overwrites it.
- **Stored:** for each provider with a successful reading, its time and every window (Claude
  session, weekly and Fable; Codex primary and secondary) with the used percent and reset time.
- **Not stored:** window titles, failure reasons or messages, status, status-line values, usage,
  cost, or anything else from `claude` output; only each window's percent and reset time, which are
  already shown and already in the App Group projection. Codex titles can be provider text and the snapshot export
  already omits titles; at restore, titles come from a fixed table per provider and window ID, the
  same names the parsers assign. A future provider adds rows to that table, not a format change.
- **Cursor:** not excluded by code; it never has a successful quota reading, so it never gets an
  entry.
- **Writes:** a new `QuotaLastReadingPersister` actor in NeedlbarCore observes `store.updates()` as
  the widget publisher does. It encodes the providers that have a quota value and a last successful
  time, and writes only when at least one provider has an entry, the bytes differ from the last
  write and they fit the cap. So an empty or unreadable file at launch is never replaced by an empty
  one. The first update after launch may rewrite identical content; otherwise it writes after each
  successful quota update and never after a failure. Write errors are ignored.
- **Loading never throws.** A missing, oversized, undecodable or other-version file gives an empty
  result. An unknown provider key is skipped. A window with an unknown ID, a percent outside 0–100 or
  not finite, a non-finite reset, or a duplicate ID is dropped. A provider whose time is not finite
  or is in the future, or that has no valid window left, is dropped. The future check matters: the
  widget mapper throws on a future time, and a throw would stop all widget updates.

## 4. Restore

- **When:** the first step of `ProductionLifecycleController.start()`, before the menu, the widget
  publisher and refresh start. Because `updates()` yields the current state on subscribe, all of
  them first see the restored state and the widget file is never blanked.
- **Store:** new `ProviderSnapshotStore.restoreQuota(_:for:lastSuccessfulAt:)`. It sets the value,
  the last successful time, `latestFailure = .stale(lastSuccessfulAt:)` (so the quota status is
  `.stale`), `updatedAt` to that time and `everUpdated = true` (so the export's `updatedAt` is not
  null beside a value). It calls `publishUpdates()` but not `publishQuotaAlertChange()` and does not
  bump the quota revision, whose only reader is the notification service. It does nothing if that
  provider's quota stream has been touched, meaning its value, last successful time or latest
  failure is non-nil, so it can never overwrite a live reading.
- **Lifecycle:** restore is awaited before `startProductionSystem`, the first subscriber. The
  persister starts and stops with the widget publisher (`AppDelegate.swift`, the publisher's start
  and both stop paths), before refresh.
- **Afterwards:** a failure keeps the restored value and time, as in-session; a success replaces
  everything.
- **Acceptance launch:** builds neither the restorer nor the persister, so fixtures never inherit a
  reading.

## 5. Consumers

| Consumer | Behaviour | Change |
|---|---|---|
| Popover, dashboard, Settings | Claude: existing "Last known" path, since status is not fresh. Codex: the existing "Stale" label with no "Last known" text, normally replaced within seconds by the startup refresh | Tests only |
| Menu bar | Restored percent shown unlabelled (§2). *Superseded 2026-11-30 by `2026-11-30-label-last-known-quota-design.md`, which also gives the Codex row above "Last known" and its checked time.* | None |
| Snapshot export | State `stale` with the original time | None |
| Quota alerts | Require a fresh value, so a restored one never fires or sets a baseline; the first live reading is baseline-only, as today | None |
| Claude schedule | Off, or paused while Claude is hidden: nothing runs. On: the startup run records its start after any reset that has already passed, so no extra run follows; a restored reset still ahead starts one reset run when it passes, only if no success replaced the reading first, under the 5-minute floor and backoff, as in-session. This holds with or without the timed 15-minute run, which a separate change removes | None |
| Status line | Newer reading wins, as today; the restored reading keeps its true time; Fable comes only from `/usage` | None |
| Widget | Stream `stale`; "Last checked <time>"; after a signed-out check, "Sign in to Claude Code · <time>" | None |
| Diagnostics log | `usageReportSuccess=` shows the restored time, which is accurate | None |

**Amendment to the 2026-11-20 spec §10:** the risk "with no `/usage` success since launch the
widget shows Quota unavailable with no reason, even after a relaunch" is resolved once a reading has
been stored: after a relaunch and a signed-out check the widget says "Sign in to Claude Code ·
<time>".

## 6. Accepted trade-offs

- A reading from a minute ago shows as last known after a relaunch, where a running app would call
  it current for 20 minutes. Restoring it as fresh would mislabel the export and let alerts treat it
  as new, so it is not done.
- Codex shows its default window title until its first refresh.
- No production path gives quota the `.stale` status today, so its rendering is first exercised
  here; it is tested, and Codex is checked by eye on an installed build.
- With automatic checks off and no age limit, the menu bar can show an old Claude percent until
  Check now (§2).
- A leftover development copy shares the file, as it already shares the alert ledger (AGENTS.md
  `dist/` rule).

## 7. Testing

- **File store:** round trip; each drop rule in §3; deterministic bytes; the size cap.
- **Snapshot store:** restore gives the value, the time and `.stale`; revision unchanged; no alert
  signal; no-op once touched; failure and success after restore.
- **Persister:** writes on a successful quota update; no write on a failure, a usage update or a
  status-line update; a write error is ignored.
- **Consumers:** the selector (restored reading is last known; status-line precedence both ways),
  popover and Settings, dashboard, export state, notification service (no observation, no ledger
  write), mapper and publisher (first write not blank, Fable kept, `staleReason`), schedule (off:
  no run).
- **App:** lifecycle order with the existing `ProductionLifecycleServing` fakes; the acceptance
  launch does not restore.
- **Manual, on an installed build:** quit and relaunch; the widget and Claude row keep the reading;
  restart the widget extension if it shows the old build.

## 8. Documentation

- `docs/privacy.md`: the new file, what it holds and what it leaves out, next to the existing
  sentence on the App Group projection and the notification ledger; and a clause on the stored values
  after the Network sentence that says the rest of the `/usage` output is discarded without logging
  or storing it.
- `README.md`: the three "Direct last-known values are kept only in memory" lines under Current
  features are versioned history and stay; add the note under "Usage and quota monitoring" (no
  version string, per the README contract test).
- `docs/providers/claude.md` and `docs/providers/codex.md`: "Last known or none" after a relaunch.
- `docs/HANDOFF.md` (including the "each launch starts with no Claude value" line), `docs/STATUS.md` (prepared, not released), the roadmap backlog line, and the
  §10 amendment note in the 2026-11-20 spec.

## Amendments (2026-11-30, during implementation)

- **Sub-second times.** A sub-second time does not round-trip exactly through seconds since 1970:
  the first encode can move it by up to about 2⁻²³ s, and it is stable afterwards. Nothing compares
  restored times for equality.
- **§3, "already in the App Group projection".** This holds only for the headline window and Fable.
  The other windows are newly kept at rest in this file.
- **§6, one more trade-off.** The first write after launch rewrites the file from the store, so
  entries the decoder skipped (a provider key from a newer build, a future-dated reading after a
  clock correction) are dropped then.
- **§5, Codex sign-in lapse.** A Codex sign-in lapse with a retained value now shows the sign-in
  action in the popover. The store reports it as the shared "Authentication is required." error, and
  the popover treats that error as a required sign-in; Claude still gets no provider sign-in.
