# Claude continuation handoff

Checkpoint: 2026-12-17, after v0.3.18. This file holds what a new session cannot find by looking.
History is in `docs/STATUS.md`, the specs, `docs/releases/` and `docs/providers/`, not here.

## Current state

- **Public release:** v0.3.18 (build 21), macOS 14+ on Apple Silicon, published 2026-12-17. Its record
  (run IDs, digests, CDHashes, the install) is the 2026-12-17 entry of `docs/STATUS.md`; the upgrader
  notes are `docs/releases/v0.3.18.md`. A record says what was true then, not what is installed or
  running now. To release again, follow `docs/RELEASING.md`.
- **In preparation (2026-12-17):** v0.3.19 build 22 is prepared and not released. It carries the menu bar
  tooltip removal (PR #116) and the public-IP wait (PR #115); see the 2026-12-17 v0.3.19 entry of `docs/STATUS.md`.
  Next step: `docs/RELEASING.md`, step 2, once the preparation PR is merged.
- **Primary checkout:** the directory that holds the repository's `.git` (`git rev-parse
  --git-common-dir`). Leave it alone: other sessions and the maintainer use it, it is far behind
  `origin/main`, and it carries local changes (a modified `vendor/tokscale-core` pointer, untracked
  `.superpowers/brainstorm/`). Do not pull, reset, stash, clean or switch its branch. Work in a new
  worktree from `origin/main` and initialize submodules there.
- **Install location:** `/Applications/Needlbar.app`, not under `~/Developer`. Spotlight's Search
  Privacy list excludes `~/Developer`, so an app there is not indexed and the widget plug-in is not
  found reliably. Backups go to `needlbar-runtime/backups/` beside the primary checkout. The check after
  an install expects exactly one plug-in, at
  `/Applications/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex`. The install procedure is
  `docs/RELEASING.md` step 6 (`scripts/install-local.sh`); a leftover `dist/Needlbar.app` takes over the widget (`make clean-dist`).
- **Private receipts:** local runtime receipts in STATUS are machine history. Do not copy them into
  public docs, and do not infer shipped behaviour from them or from research notes.

## Standing limits

- Never inspect credentials or Keychain items, `~/.claude*` or `~/.codex*`, and never run `claude` or
  `codex`. A run can renew a login, and runs are what the open Anthropic question is about.
- Install, merge, tag and release only when the maintainer asks. The maintainer approves the `release`
  environment in the GitHub web UI; an agent never does.
- Tests and probes stay off the desktop: no windows, no activation, no drags, no posted events
  (`AGENTS.md`). A stuck synthetic drag once blocked the maintainer's keyboard.
- No model requests, and no release or security-gate bypasses as verification.

## Claude quota today

Quota is read from `/usage`, run by the user's installed `claude`, in the `usage_report` field. The
second source is the opt-in Claude Code status-line bridge, the third is the last-known value kept in
a private file across relaunches. Needlbar reads no Claude Keychain item or credential file and calls
no Anthropic endpoint. **Check now** always runs. Automatic runs are opt-in and off by default: app
start, turning checks on or showing Claude, a passed reset and a dashboard open start one, with a
5-minute floor and a backoff after failures. A reading is current for 20 minutes, then **Last known**.
Details: `docs/providers/claude.md`; design: `docs/superpowers/specs/2026-11-03-claude-usage-report-source-design.md`.

Retired; do not bring these back:

- Reading Claude Code's Keychain item or credentials file, calling the usage endpoint, credential
  renewal, and the **Allow Keychain access** action (v0.3.14 and earlier). Claude quota specs dated
  before 2026-11-03 describe that era; only the status-line bridge spec (2026-09-25) is still live.
- Timed runs: the 15-minute `periodic` run, the `backoffRetry` and a run on every change of Claude
  Code's usage records. The timed ones were removed on 2026-11-30 after Support's reply, the records
  trigger on 2026-11-12 because each run scans seven days of transcripts.
- Anthropic's Claude logo, which needs written permission. Claude uses the `text.bubble.fill` symbol.

## Open

- **Anthropic.** The inquiry of 2026-11-25 has no ruling: Support replied on 2026-11-30 without one and
  the follow-up asked to route it to the team that handles the terms. If Anthropic objects, the
  fallback (spec 2026-11-03, section 11) is status line, last known and the usage link, with no `claude`
  run. Review the OpenAI and Cursor icons after the answer.
- **Codex.** It still reads `auth.json` and calls the undocumented `chatgpt.com/backend-api/wham/usage`
  (`crates/needlbar-quota/src/providers/codex.rs`). The planned change, the Codex app-server only, is in
  the backlog of `docs/superpowers/plans/2026-11-25-v0.3.15-roadmap.md`. The README's "reads no
  credentials" claim is limited to Claude until then.
- **Hand checks** the agent cannot do: the "Still open" list of the 2026-12-16 "v0.3.18 release
  preparation" entry in STATUS (physical drags, macOS 14 and 15, VoiceOver, Increase Contrast, light mode).
- **Native macOS 14 acceptance** needs a provisioned guest with a logged-in GUI user, the Developer ID
  acceptance build and no network, plus GUI interaction for the widget and notifications. See
  `docs/superpowers/specs/2026-09-01-needlbar-v0.2.1-native-acceptance-driver-design.md` and
  `scripts/native-acceptance-run.sh`.
- **Small backlog** (roadmap file above): delete `MenuBarTitleRenderer`, `OverviewPopoverView`,
  `ProviderPopoverView` and `HeadlineQuotaSelector`, which only reference each other and their tests; and
  the `get_usage` spike, which the maintainer runs by hand (appendix of
  `docs/superpowers/specs/2026-11-30-claude-check-on-open-design.md`). `get_usage` reads the same data as
  `/usage`, so it would not make figures fresher.

## Approved but separate

- **Claude API balance.** Only a link exists; the feasibility harness produces no production balance.
  Wording must keep local estimated token cost, subscription quota and reset, and provider billing
  apart. Read `docs/superpowers/specs/2026-09-13-claude-api-balance-design.md` and its plan of the same
  date before touching it.
- **Competitor research** (`docs/research/`) holds proposals, not requirements. Read its snapshot
  disclaimer first.

## Parked on purpose

Dashboard direction A shipped in v0.3.18 (`docs/superpowers/specs/2026-12-15-dashboard-redesign-design.md`).
B, "Menu list", and C, "Cockpit tiles", are parked in `docs/design/2026-12-dashboard-directions/` (`README.md` and
`mockups.html`, whose text is Korean). Build neither unless the maintainer picks one.
