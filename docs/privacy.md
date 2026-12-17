# Privacy and data handling

Needlbar v0.1 is local-first.

v0.3 adds a local system-monitor surface for CPU, RAM, disk, network,
battery, and AI usage. System metrics are collected in memory on the Mac and
are displayed only in the menu bar, the dashboard panel and the read-only System Info
page of Settings. They are not added to JSON export, widgets, notifications, repository analytics, or
provider requests.

Dashboard transfer trends retain at most 60 samples in memory. They contain
only timestamps and numeric readings, never IP addresses. There is no system
history database or history export.

- There is no Needlbar backend, account, hosted sync service, or telemetry.
- Needlbar does not upload token history, prompts, assistant responses, source code, or file paths.
  The only credential it sends is the Codex access token already saved on this Mac, to OpenAI, for the Codex quota request.
- It does not display prompt/response text or source-code content. The local usage engine reads known provider sources only to derive token metadata and cost information.
- Codex quota requests go directly to the provider. Since v0.3.15, Claude quota comes from `/usage` run by the user's installed `claude`, and Needlbar makes no Claude request itself. Needlbar does not proxy or relay these requests.
- Codex browser sign-in is explicit. Its button launches the installed provider CLI, which owns
  browser navigation, OAuth callbacks, refresh, and credential storage. Since v0.3.15,
  Needlbar has no Claude sign-in and never runs `claude auth`.
  Needlbar never implements a duplicate OAuth flow or silently crawls browser profiles for
  cookies.
- Cursor has no Needlbar credential integration, private endpoint, or remote usage hydration.
  Its usage is local-only, and its quota action opens the fixed provider-owned Spending
  dashboard URL.
- Network transfer speed and local interface addresses are collected from local macOS
  APIs. Local-IP display is off by default, independently of public-IP display;
  enabling it shows a primary address and an optional disclosure of other addresses.
  Public-IP display is disabled by default and can be enabled on the Menu Bar & Dashboard page of Settings; when
  enabled, Needlbar makes a bounded HTTPS request to the fixed `api64.ipify.org` endpoint,
  caches the address in memory for at least five minutes, and applies a two-second timeout.
  After a failed request it waits 60 seconds before asking again.
  The public address is never logged, exported, included in diagnostics, or sent to a
  provider. Turning the setting off removes it from the next in-memory snapshot;
  turning it on again may send a new request at once.

The App Group projection and notification ledger are local, private, and credential-free; projection bytes are bounded and written with private file permissions. Since the Gemini row added on 2026-12-03, the projection also holds Gemini's token and cost totals for today.

Since the change of 2026-11-30, the last successful quota reading of each provider is kept across restarts in `~/Library/Application Support/Needlbar/quota-last-readings-v1.json`. The file is local and private (folder mode 0700, file mode 0600), at most 16 KiB, and replaced atomically after each successful quota update. For each provider it holds the time of the reading and, for each quota window, a fixed category label (`claude.session`, `claude.weekly`, `claude.fable.weekly`, `codex.primary`, `codex.secondary`), the used percent and the reset time. It holds no credentials, account or organization identifiers, quota window titles, failure reasons or messages, status-line values, token usage, cost, paths, or any other provider output. At the next start Needlbar shows that reading again with its original time (Claude as **Last known**, Codex with the **Stale** label) until a new reading arrives, with no maximum age. The headline window's percent and reset time (and Claude's Fable window) were already in the App Group projection; the other windows are newly kept at rest in this file. Cursor has no quota reading, so it has no entry.

Notification copy uses fixed provider/category labels only and excludes credentials, account identifiers, raw titles, payloads, paths, prompts, responses, and source content.

## Local reads

The following are the documented v0.1 boundaries. Paths are examples relative to the current user's home directory; they are not emitted in diagnostics or bridge errors.

| Provider | Usage metadata | Quota/authentication evidence |
| --- | --- | --- |
| Claude | `~/.claude/projects` and `~/.claude/transcripts`, delegated to the pinned `tokscale-core` engine | None read by Needlbar since v0.3.15. Quota comes from `/usage` run by the user's installed `claude`, which uses its own login. v0.3.14 and earlier read Claude Code's Keychain item or credentials file. |
| Codex | `~/.codex/sessions` and archived sessions when available, delegated to `tokscale-core` | `$CODEX_HOME/auth.json` when `CODEX_HOME` is set; otherwise `~/.codex/auth.json` |
| Cursor | An existing compatible local cache at `~/.config/tokscale/cursor-cache/usage.csv`, read by `tokscale-core` | None. Cursor quota is unavailable inside Needlbar and is represented by the fixed Spending dashboard action. |
| Antigravity (Gemini, since 2026-12-03) | The `.db` conversation files under `~/.gemini/antigravity-acp/conversations`, `~/.gemini/antigravity/conversations` and `~/.gemini/antigravity-cli/conversations`, read by `tokscale-core` | None |

Antigravity keeps token counts in the same database values as other conversation data, so those
values, which can contain conversation text, are loaded into memory. Only token counts, model names,
response ids, times and the workspace path are decoded. Conversation text is not decoded, stored,
logged, exported or sent, and the `step_payload` column is never selected. The databases are opened
read-only, and normally without creating files in Antigravity's folder: if Antigravity closes a
conversation at the moment it is being opened, SQLite can leave its empty helper files beside it.

Needlbar does not create or refresh the Cursor cache and does not read Cursor.app credentials,
browser profiles, or browser cookies. The bridge migration may remove only the obsolete
Needlbar-owned `~/Library/Application Support/Needlbar/cursor-session.json` file without
reading it; an absent file is success, and the local usage cache is never removed. Raw
credentials are never copied into Swift or UserDefaults, and diagnostics expose fixed source
labels rather than paths.

## v0.2.2 local repository analytics

Analytics runs only when the user opens the separate **Analytics…** window or
selects its **Refresh** action. Its input is the already-local cached
`WorkspaceSession` report and its workspace keys; a workspace is eligible only
when it was automatically observed by the supported usage sources. The
analytics crate may resolve that workspace to a containing local repository and
run bounded, read-only `/usr/bin/git` discovery/log commands. It does not walk
the home directory or inspect arbitrary folders.

The process is capped at 64 repositories, 500 parsed commits per repository,
200 returned commits per repository, 1 MiB stdout, 8 KiB stderr, 2 seconds per
process, and 10 seconds total Git time. It uses no shell, remote command,
`fetch`, `push`, `ls-remote`, forge API, browser action, credential helper,
provider API, Keychain access, or authentication. No analytics database,
history file, cache write, UserDefaults record, App Group file, export field,
widget value, or notification ledger entry is created.

The exact raw data excluded from the bridge and Swift state includes full
workspace/repository paths, symlink or home roots, remote URLs, branch names,
commit messages/bodies, authors and email addresses, full commit OIDs, raw
session IDs, prompts, assistant responses, source content, subprocess stdout
and stderr, credentials, cookies, account identifiers, and provider responses.
Raw commit message text is held only temporarily while checking for one
standalone local marker (`(#<n>)` or `PR #<n>`); it is discarded immediately.
Only an abbreviated commit ID, committer timestamp, correlated normalized
usage, an optional inferred number labelled local metadata, safe repository
label, provider/model totals, observed active-session time, coverage, and fixed
error codes can reach Swift. An inferred number does not establish a pull
request, forge, title, author, state, or remote identity.

Commit correlation is a deterministic local time-window association only. It
does not attribute a commit causally to an AI session and does not measure the
commit's implementation cost.

Analytics state is in memory only. A failed refresh may leave the prior safe
snapshot marked stale; quitting or discarding that state removes it. Observed
active AI-session time is a timestamp-derived metric and is not human coding
time, keyboard time, or a productivity claim. Estimated cost retains the
existing cached/local pricing basis and is not an invoice or provider billing
statement.

## Local JSON export

The Data & Privacy page of Settings exposes one user-initiated JSON export for the current normalized snapshot. The destination is selected by the user and remains a local file; Needlbar does not upload it, refresh provider data, or authenticate while exporting. The writer creates or replaces the selected file with mode `0600`, using a private same-directory temporary file and an atomic commit.

The document contains only normalized usage and quota values, UTC timestamps, fixed non-user-specific quota category labels (`claude.session`, `claude.weekly`, `codex.primary`, and `codex.secondary`), and safe freshness/status codes. These labels are schema categories, not identity data. The export excludes credentials, account IDs, user IDs, organization IDs, device IDs, provider-generated IDs, raw local paths, raw provider responses or diagnostics, prompts, assistant responses, and source code. Quota window titles and underlying error messages are not exported.

## Network requests

Usage and quota have separate network behavior:

- Since v0.3.15, Needlbar makes no Claude network request. It starts
  the user's installed `claude` without a click only if the user turned automatic checks on. That
  setting is off by default, including after an update. While it is on, runs start at app start,
  when it is turned on or Claude is shown again, after a displayed window resets and, since
  2026-11-30, when the dashboard opens, at most once in 5
  minutes. They pause while Claude is hidden from both the menu bar and the dashboard. The
  released v0.3.15 also runs every 15 minutes and retries after a failed run; both were removed
  on 2026-11-30, so there is no timed run. While it is off, `claude` starts only on manual refresh (**Check now**),
  which is always available. Since 2026-11-12 a change in Claude Code's local usage records no
  longer starts it, because each run makes `claude` scan its own session transcripts from the last
  7 days. Claude Code may renew its own login during such a run. Each run executes
  `/usage` through the user's installed `claude`, with a fixed command, no shell, one fixed working
  folder in the temporary directory that is emptied before each run, a minimal environment and a 60-second limit (30 seconds before 2026-11-12). Any network use, login renewal, Keychain
  prompt or transcript reading during that run belongs to `claude`. Needlbar reads only the `usage_report` field, an
  error label and, since 2026-11-20, whether `local_command_run` names the `usage` command, which
  tells a run without plan usage from a changed format and is compared, never kept. It discards the rest without logging or storing it; of the report, only each window's used percent and reset time, the reading's time and a fixed window label are kept on disk, in the last-readings file described above. It reads no Claude Keychain item
  or credential file. v0.3.14 and earlier called the Anthropic usage endpoint with the token they read from
  Claude Code's Keychain item or credentials file.
  Needlbar does not bundle or modify Claude Code and has no Claude sign-in; how this relates to
  Anthropic's terms is described in [Claude Code and Anthropic's terms](anthropic-terms.md).
- Codex quota tries the provider usage API first and can use the installed Codex CLI app-server RPC fallback when the API credential route is unavailable.
- Cursor makes no authentication, usage-export, or personal-quota request. Clicking
  `Open Cursor Spending` (`Open Grok Spending` since the rename of 2026-12-03) hands only `https://cursor.com/dashboard/spending` to the macOS
  workspace URL opener.
- The optional public-IP lookup uses only `https://api64.ipify.org?format=json` when the
  user enables it. The response is bounded to an IPv4/IPv6 address, cached in memory for
  at least five minutes, and discarded on failure or shutdown. A failed request is not
  repeated for 60 seconds. It is not a provider or analytics request.
- To estimate cost, the usage engine (`tokscale-core`) downloads public model price lists from
  `raw.githubusercontent.com` (the LiteLLM project's list) and `openrouter.ai`, including
  OpenRouter's per-model price pages. It does this about once an hour while Needlbar runs and keeps
  the lists in its cache folder, normally `~/.config/tokscale/cache`. The requests name public models
  from the price lists and contain no usage, account or device data beyond what any web request shows.
  Without a connection the saved lists are used.

Requests are bounded and errors are redacted. Needlbar does not log authorization headers,
cookies, response bodies, prompt text, response text, command output, or source code. A failed request leaves the previous valid snapshot available where the
subsystem supports last-known-good behavior.

## User controls and recovery

Claude and Codex use provider-native CLI/browser sign-in. Needlbar does not own their
credentials and has no separate disconnect action; sign out or revoke access through the
provider's supported app/CLI controls, then retry in Needlbar. If the CLI is not installed,
Needlbar reports a provider-scoped failure and leaves other providers available. Needlbar does
not crawl browser cookies. Since v0.3.15, when Claude Code reports no usage, Needlbar says it
could not check Claude Code and suggests running `claude` in Terminal to check its sign-in if that
continues. When `/usage` reports no plan usage, it shows **Claude Code didn't report plan usage**
and names `claude auth login`. It offers no button and never runs `claude auth` itself.

The Cursor page of Settings (shown as Grok) contains one `Open Cursor Spending` action and no
credential field or connection controls. The dashboard row offers the same action when Cursor quota is
unavailable. The action opens exactly `https://cursor.com/dashboard/spending`; a failure to
open it is transient UI state and does not mutate usage or quota snapshots.

## What may leave the machine

Only the data needed for Codex quota requests leaves the machine: the saved Codex access token, sent
directly to OpenAI. Price-list downloads, and the public-IP lookup
when it is on, are plain web requests that carry no usage data. Since v0.3.15, Needlbar sends
nothing for Claude quota; the installed `claude` does its own work when Needlbar runs `/usage`. Opening Cursor Spending navigates the
user's browser to Cursor's provider-owned page; Needlbar sends no Cursor credential, local
usage cache, or private endpoint request. Needlbar has no destination to receive telemetry or
content uploads. The app presents normalized counts, estimated costs, quota percentages, reset
timestamps, freshness, and safe error states—not conversation or source content.
