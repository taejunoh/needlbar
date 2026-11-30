# Codex provider

Needlbar treats Codex local usage and Codex quota as independent streams.

## Usage source

The pinned `tokscale-core` engine reads the documented Codex local roots:

- `~/.codex/sessions`
- archived Codex sessions when available

Discovery, parsing, deduplication, aggregation, and pricing remain in `tokscale-core`. Needlbar presents normalized counts and cost, not session text or source-code content.

## Authentication source and precedence

For the primary quota request, existing Codex OAuth/auth evidence is resolved in this order:

1. `$CODEX_HOME/auth.json` when `CODEX_HOME` is set and non-empty.
2. `~/.codex/auth.json` otherwise.

Credential material remains in the Rust adapter. It is not copied into Swift state, diagnostics, logs, or bridge errors. Needlbar does not persist a replacement Codex credential or crawl browser cookies.

## Quota and fallback

The Settings **Sign in with ChatGPT** button launches the installed provider command
`codex login`; Codex owns the browser flow, OAuth callback, refresh, and credential storage.
After a successful provider login, Needlbar performs a Codex-only quota verification. It
first calls the direct Codex/OpenAI quota endpoint over bounded HTTPS using valid existing
auth evidence. When the API route reports missing or expired authentication, and the
installed CLI is available, it uses the read-only Codex app-server RPC fallback. The
fallback is bounded, uses no interactive TUI or login flow, and asks only for account/rate-
limit data. If neither route is viable, the provider reports `requiresAuthentication` or a
safe provider-unavailable state.

Usage remains available if quota retrieval fails, and quota remains independently refreshable from usage.

## Recovery and disconnect

If the Codex CLI is missing or cannot be launched, install or repair the provider-supported
Codex CLI and retry. Otherwise click **Sign in with ChatGPT**, complete the provider-owned
browser flow, and let Needlbar verify the provider quota. Ensure the intended `CODEX_HOME`
is selected. The app-server fallback also requires the `codex` executable to be installed
and discoverable. A quota verification failure does not erase a previous valid snapshot.

After a restart (prepared 2026-11-30, not released), Needlbar shows the last successful Codex quota
reading from its private last-readings file, with the **Stale** label, until the quota check at
startup replaces it, normally within seconds. In the change prepared on 2026-11-30 and not released,
the dashboard row also says **Last known** and **Last checked** with the reading's time whenever it
shows a kept value, after a restart or a failed check, and the menu bar draws that figure dimmed
with "last known, checked" and the time in its tooltip and VoiceOver label. A window whose limit
has reset since the reading is no longer shown as a percent: the figure is the other window or "—",
and the row says **Awaiting fresh reading**. If that check fails, the reading stays as the last
valid snapshot, as in a running app; no reading shows only before the first successful check on
this Mac. The file keeps each window's used percent and reset time and no title, so a
restored window shows its default title (**Primary**, **Secondary**) until the next successful
check. `docs/privacy.md` lists what the file holds.

Needlbar does not own Codex credentials and has no Codex Disconnect button. Sign out or revoke the provider session through Codex/OpenAI-supported controls; the next Needlbar refresh will reflect the resulting authentication state.
