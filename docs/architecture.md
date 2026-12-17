# Needlbar architecture

Needlbar is a native macOS menu-bar application with a Swift presentation shell and Rust-owned provider integrations. The bridge is deliberately narrow: Swift receives versioned JSON snapshots, while provider credentials and raw provider responses remain on the Rust side.

The v0.3 system monitor keeps system collection and presentation in Swift. One
adaptive status item combines CPU, RAM, disk, network, battery, and AI usage.
The dashboard draws the AI zone first, whenever AI is visible there, and then
one row for each system module in the configured order that is also in
`visibleModules`; content-driven sizing clamps to the available screen space. System values
are collected on a one-second service tick and are merged with provider values
through an in-memory `CombinedSnapshotStore`.

## Runtime layers

```text
Needlbar.app
├── AppKit / NSStatusItem shell
├── SwiftUI dashboard and Settings surfaces
└── NeedlbarCore
    ├── normalized ProviderSnapshot state
    ├── independent usage and quota repositories
    ├── refresh scheduling and file watching
    ├── last-known-good and stale-state handling
    ├── in-memory AnalyticsSnapshot state and refresh serialization
    ├── system metric collection, freshness, and combined snapshots
    └── module configuration and UI-free formatting
        │
        └── narrow C ABI / UTF-8 JSON envelopes
            │
            └── needlbar-bridge
                ├── tokscale-core usage adapter
                ├── quota aggregation
                ├── panic/error boundary
                └── Rust-owned allocation/freeing
                    ├── needlbar-project-analytics
                    │   └── observed-workspace mapping, bounded local Git, correlation, sanitization
                    ├── needlbar-quota
                    │   └── Claude usage report runner, Codex quota/auth adapter; Cursor unavailable result
                    └── vendor/tokscale-core
                        └── pinned local usage discovery/parsing/aggregation
```

Needlbar's AppKit layer also owns `ProviderLoginCoordinator`. It launches only the fixed
Codex login command through the installed executable's direct path, while the provider CLI
owns browser navigation, OAuth callbacks, refresh, and credential storage. The coordinator
does not capture provider stdout or stderr and reports only safe login states to SwiftUI.

### Ownership

`tokscale-core` owns local session discovery, parsing, deduplication, aggregation, model pricing, cost estimation, and normalized usage values. Needlbar passes it the selected home and client scope; it does not duplicate provider token-history parsers.

Cursor usage has no Needlbar-owned hydration layer. The pinned `tokscale-core` engine reads an already-existing compatible cache at `~/.config/tokscale/cursor-cache/usage.csv`; Needlbar does not create or refresh that cache. A bridge-private startup migration may remove only the obsolete Needlbar-owned Cursor session file without reading it, and never touches the usage cache.

Gemini usage is what was run in Antigravity, whatever the model. The bridge asks the engine for its `antigravity-cli` client and reports it as provider `gemini`; the engine's own `gemini` client (Gemini CLI) is not requested. The app shows it as a usage-only provider: `needlbar-quota`, diagnostics and Analytics keep three providers, and Swift makes no quota request for it. The bridge sends no error when Gemini has no records, so `RefreshCoordinator` marks an earlier figure stale when it stops coming. Design: `docs/superpowers/specs/2026-12-03-gemini-provider-design.md`.

`needlbar-quota` owns provider quota retrieval, reset windows, authentication discovery, bounded provider HTTP/RPC fallbacks, and provider-specific quota parsing. It does not parse token-history files.

`needlbar-bridge` owns the C-callable ABI, JSON serialization, schema versioning, panic containment, and Rust allocation lifetime. It contains no presentation logic.

`NeedlbarCore` decodes bridge envelopes, merges usage and quota streams, records last-known-good values and failure status, schedules refreshes, and provides presentation-neutral formatting and module configuration. It never re-parses provider files or raw authentication formats.

For the v0.2.0 local JSON export, `ProviderSnapshotStore` captures one immutable export value for all providers in one actor turn. Version 1 of the document holds exactly Claude, Codex and Cursor; Gemini is left out. `NeedlbarCore` validates that value, deterministically encodes the versioned JSON document, and writes it through the private same-directory atomic writer. AppKit owns only the save panel and export UI state; it does not capture, encode, or write provider data.

`Needlbar` owns AppKit lifecycle, status items, the dashboard panel, Settings, and native window presentation.

The design values of the dashboard and Settings (type roles, the fixed `data`, `action` and grey
series colours, spacing, radii and sizes) are plain numbers in `DesignTokens`, in
`Sources/NeedlbarWidgetSupport`, because the widget extension is compiled from that folder and cannot
link the app. The app's `DesignStyle` turns them into SwiftUI `Color` and `Font`. See
[`docs/brand.md`](brand.md) for the colour rules.

Settings is a sidebar window of eight pages: Menu Bar & Dashboard; Claude, Codex, Grok and Gemini;
Notifications; Data & Privacy; and System Info. `SettingsNavigation` holds the selected page, and the
window controller sets the window title from it. Menu Bar & Dashboard edits `SystemMonitorSettingsModel`:
one module order, one provider order and visibility for each surface. A drag, ⌥⌘↑ and ⌥⌘↓, or the
Move Up and Move Down menu items all end in `moveModule(_:by:)` or `moveAIProvider(_:by:)`. Its preview
is drawn by the menu bar's own renderer from the current snapshot and starts no collection, request or
timer. System Info reads the existing presentation models and shows read-only facts about the Mac.

### v0.3 system monitor

`SystemMetricsService` owns the supervised one-second system snapshot loop. Its
`MacSystemMetricsCollector` adapts CPU, memory pressure, mounted-volume
capacity, network byte counters/interface addresses, and battery state from
macOS APIs. The service keeps system failures module-local as fresh, stale, or
unavailable values and never calls provider refresh code.

`CombinedSnapshotStore` is the in-memory merge boundary. In production,
`AppDelegate` forwards provider-store updates and system-service updates in
separate cancellation-aware tasks. `MenuBarController` observes only the
combined stream in production, so a system tick cannot amplify provider
refreshes or erase a provider's last-known-good value. Acceptance builds keep
their fixture-only lifecycle and do not construct the system service.

`MenuBarDashboardRenderer` measures text using the menu font and respects both
a conservative point budget and a three-summary limit. Explicitly saved module
selections/order survive the smaller CPU/RAM/AI defaults; overflow remains
available in the dashboard. The status item has no tooltip; its VoiceOver label carries every configured module.

`MenuBarController` updates one observable `SystemDashboardModel` from combined
snapshots. The model keeps no more than 60 memory-only trend samples and does
not duplicate them when only provider data changes. Stale/unavailable transfer
samples are gaps. `SystemDashboardPopoverView` observes that model so an open
panel updates without being re-presented or losing disclosure state. The
screen-bounded dashboard draws the AI zone first and then the system rows in configured
order, filtered by `visibleModules`, with content-driven sizing and screen clamping; existing anchoring, outside-click
dismissal, provider login, and Cursor Spending seams remain intact.

Native memory accounting excludes file-backed and purgeable cache from consumed
physical pages; Available is the complement. Swap uses `vm.swapusage`, internal
storage throughput uses cumulative IOKit counter differences, and battery
health uses compatible full-charge/design capacities. First samples and
unsupported readings remain unknown. RAM uses explicitly labeled binary units;
storage capacities and byte rates use decimal units.

Public IP is a separate opt-in `URLSession` dependency. It uses the fixed
`https://api64.ipify.org?format=json` endpoint, a two-second timeout, and a
minimum five-minute in-memory cache. The lookup runs in its own task: a system
refresh never waits for it and uses the last answer that is ready. A failed or
timed-out lookup is not repeated for 60 seconds. Turning the setting off drops
the address, the wait and any answer still on its way. The address is not included
in exports, widgets, notifications, analytics, diagnostics, or provider requests.
Local-IP display has its own off-by-default setting and does not enable any
request. Public-IP lookup failure does not invalidate local transfer-rate data.

### v0.2.2 local repository analytics

The additive cached `WorkspaceSession` report remains owned by the pinned
`tokscale-core` vendor. It preserves workspace/session, provider/model, token,
cost, timestamp, active-session, duration, and coverage provenance in Rust and
uses the established streaming, deduplication, and cached/local pricing path.
It does not run Git, infer PRs, or construct UI data.

`needlbar-project-analytics` receives that report and owns the complete local
analytics operation: only automatically observed workspaces are eligible; each
is mapped to a containing local repository; read-only Git metadata is gathered
through a direct `/usr/bin/git` process with a fixed argument vector; and the
four-hour commit correlation and local PR-marker heuristic are applied before
sanitization. It enforces the 64-repository, 500-parsed-commit, 200-returned-
commit, 1 MiB stdout, 8 KiB stderr, 2-second process, and 10-second total
budgets. Raw paths, session IDs, commit messages, full OIDs, authors, remotes,
branches, and subprocess output end at this boundary.

`needlbar-bridge` exposes the sanitized result only through the additive
`needlbar_analytics_snapshot_json()` symbol. It owns the dedicated
`needlbar.analytics.v1` envelope, panic boundary, and exactly-once Rust string
allocation/freeing; it does not make presentation decisions. `NeedlbarCore`
decodes and validates the envelope, owns one in-flight analytics refresh and
fresh/stale/unavailable in-memory state, and passes only safe labels, numeric
strings, bounded IDs, coverage, and fixed error codes to AppKit. The AppKit
layer owns the Overview **Analytics…** action and one separate resizable
Analytics window; it does not inspect Git or raw bridge data.

The flow is intentionally isolated:

```text
cached WorkspaceSession report
        -> needlbar-project-analytics (local Git + correlate + sanitize)
        -> needlbar_analytics_snapshot_json()
        -> NeedlbarCore AnalyticsSnapshot state
        -> AppKit Analytics window
```

Analytics is triggered only by opening that window or its explicit Refresh
action. It does not alter usage/quota refresh, provider authentication, Cursor
hydration, export, widget, notification, or existing menu-bar module behavior.

The main app writes the sanitized widget projection to the private App Group; the WidgetKit extension reads only that DTO and never refreshes providers.

The notification evaluator runs only in the live main app; WidgetKit timelines and notifications do not invoke Rust, the C ABI, Keychain, authentication, or provider/network paths.

The widget projection is bounded, versioned, and written atomically with private file permissions. Its `usageRows` and `today` stay at Claude, Codex and Cursor, which older widgets require; Gemini is in the optional `additionalUsageRows`, and the widget adds it to the Today total it shows. The notification ledger is likewise local and durable; neither is a provider or credential source.

## Independent refresh streams

Usage and quota are separate repository calls and separate state streams. A provider can have fresh usage with unavailable quota, or fresh quota with stale usage. A failed refresh records the latest safe failure while preserving the previous successful snapshot. The UI labels stale/error/authentication states without replacing a known value with zero or an empty payload.

Each dashboard row shows one quota figure for its provider, the lowest remaining percentage among that provider's windows that are still valid (`ProviderQuotaFigureSelector`). Claude's **Quota details** lists the other windows and their reset times rather than collapsing them into that one value.

## Provider data flow

```text
Claude local session roots ───────────────┐
Codex local session roots ────────────────┼─> tokscale-core -> usage envelope
Cursor existing local cache ──────────────┘

Codex OAuth -> OpenAI usage API -> CLI RPC fallback ┐
Cursor quota unavailable; Settings/popover open Spending dashboard ┴─> quota envelope

Installed claude -> /usage -> usage_report ───────────> Claude quota envelope
```

Quota collection runs providers independently and preserves usable partial results and provider-scoped safe errors. Cursor quota performs no credential, filesystem, or network I/O and returns a provider-scoped unavailable result. Cursor usage is a local read only; manual refresh does not imply remote synchronization.

Codex login is an explicit user action. After a successful CLI exit, `NeedlbarCore` requests a
quota-only refresh for Codex. A failed verification preserves the last-known-good quota state and
does not mark the background refresh fresh.

Since v0.3.15, Claude has no login path. `RefreshCoordinator` runs
Claude on its own slot, off the cooperative pool, under `ClaudeUsageProbeSchedule`: on manual
refresh at any time and, only while automatic runs are allowed, at app start, on being allowed again
(`automaticResumed`), when a displayed reset passes and, since v0.3.16, when the
dashboard is shown (`dashboardOpened`), at most once per 5 minutes from the start of the last run,
with backoff; a refused open is dropped, not queued, and no run is timed. Automatic runs are
allowed while the user's setting (`needlbar.claude.automaticUsageChecks.enabled`, off by default
since 2026-11-16) is on and `claudeIsShown` holds for the menu bar or the dashboard. The app computes
that on the main actor and `ClaudeAutomaticRunsRelay` sends it through one serial channel to
`RefreshCoordinator.setClaudeAutomaticRunsAllowed`. While not allowed, the schedule refuses every
non-manual trigger, queues nothing and records no backoff; turning off does not cancel a run in
flight. Since 2026-11-12 a
changed Claude total in the usage refresh no longer starts a run, because each run scans the last 7
days of Claude Code transcripts; the usage refresh still reads that total for tokens and cost. A run is stopped after 60 seconds (30 before
that date). The Codex and Cursor refresh never waits for it.
A stop cancels by run ID through `needlbar_claude_usage_report_cancel_through`, which signals the
process group before returning. After any exit the probe also sends SIGKILL to the process group it
started; a process that moved to its own session or group is not covered. A wake or a regained connection starts no Claude run; if
Codex is failing, each dashboard open retries Codex, with no dialog.

## Bridge contract

The stable C surface is:

```c
const char *needlbar_usage_snapshot_json(void);
const char *needlbar_quota_snapshot_json(void);
const char *needlbar_claude_usage_report_quota_snapshot_json(uint64_t run_id);
void needlbar_claude_usage_report_cancel_through(uint64_t run_id);
const char *needlbar_codex_quota_snapshot_json(void);
const char *needlbar_diagnostics_json(void);
const char *needlbar_analytics_snapshot_json(void);
void needlbar_free_string(const char *ptr);
```

Each snapshot is a UTF-8 JSON envelope with `schemaVersion`, `ok`, `generatedAt`, `data`, and `errors`. Rust owns each returned string; Swift frees every non-null pointer exactly once through `needlbar_free_string`. Panics do not unwind across the ABI. Errors contain provider-safe codes and messages only.

Diagnostics use fixed subsystem/provider status and source labels. They do not include credentials, cookies, account identifiers, raw local paths, provider payloads, prompts, responses, or source-code content.

## Local and network boundaries

Known local provider roots are read only for usage token metadata or authentication evidence. Provider quota calls go directly to the relevant provider endpoint; there is no Needlbar relay or backend.

The Analytics window adds a separate cached-only local path. It reads Git
metadata only for repositories reached from automatically observed workspaces;
it does not invoke remote Git, a forge API, provider authentication, Keychain,
or a network request. Its result is held in NeedlbarCore memory and is not
written to a database, export, App Group file, widget, or notification ledger.

Credential resolution and provider responses stay in Rust and are redacted before any error crosses the bridge. Needlbar holds no Claude credential, and `claude` output stays inside
`needlbar-quota`, which passes only windows and closed labels over the C ABI. Cursor
has no credential integration or private endpoint path. Its only external action is the
fixed Spending dashboard URL, and its local usage cache is never sent over a new network
boundary.

If an active provider login child cannot be reaped within the bounded cleanup policy, the
application can reject termination while the coordinator retains that exact child for
background reaping. A later termination request retries cleanup; the app does not report
successful shutdown before its provider child has been reaped.

See [`docs/privacy.md`](privacy.md) and the provider runbooks for exact documented locations and recovery behavior.
