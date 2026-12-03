# Gemini provider: design and plan

Approved by the user on 2026-12-03. Two PRs: the data first, then the provider on screen.

## Decisions (user)

1. The app may load database values that can contain conversation text, because the token counts
   are inside them. Only token counts, model names, response ids, times and the workspace path are
   decoded. Conversation text is never decoded, kept, logged, exported or sent.
2. Everything run in Antigravity counts toward the Gemini row, other vendors' models included.
   Settings says so. The other rows also count per tool, not per model.
3. The first version has no remaining quota: no source without credentials is known.

## Data source

Antigravity keeps one SQLite database per conversation. A read-only probe of the user's Mac found
them under `~/.gemini/antigravity-acp/conversations` (5) and `~/.gemini/antigravity/conversations`
(2); the pinned library scans only `~/.gemini/antigravity-cli/conversations`.

| Fact measured on 390 responses in 7 databases | Result |
|---|---|
| Token fields the library already knows | all 390 parse; output + thinking equals the total |
| Time of the response inside `gen_metadata` | absent in all 390 |
| Response id in a step's `metadata` (`#9.#11` or `#9.#7`) | 387; at most one step each |
| Step time, `steps.metadata.#1` | on every step |
| Same response id in two databases | none |
| Journal mode | WAL in all 7 |

Without a response time the library dates every response at the start of its conversation, and
conversations span up to 8 days, so "today" would be wrong.

## PR 1: data

**Library fork** (`taejunoh/tokscale-core`):

- Scan the two folders above as extra built-in roots of the `antigravity-cli` client.
- Date each response by the first of: its own time; the earliest step that names its id; the
  nearest earlier dated response, else the nearest later one; the conversation's creation; the
  file's modification time. Tokens are never dropped for want of a time.
  A time outside 2020 to tomorrow is treated as missing.
- Read `metadata` from `steps` and nothing else; `step_payload` is never selected.
- Do not add files to Antigravity's folder. Opening a closed WAL database normally can create
  `-wal` and `-shm` files. So open as `immutable` unless both a non-empty `-wal` and a `-shm`
  exist, which is the case while Antigravity is using it; then open read-only, so the newest
  responses count. All reads of one file share one transaction.

**Bridge:** usage asks for `antigravity-cli` and reports it as provider `gemini`. The library has
its own client called `gemini` (Gemini CLI); it is not requested. A missing Gemini is not an error
in the envelope: many users have no Antigravity. Analytics, diagnostics and quota keep three
providers.
A Gemini value that cannot be used (the format is undocumented) drops the Gemini figures and leaves
the other providers' alone.

The app ignores provider names it does not know, so PR 1 changes nothing on screen.

A file that cannot be read contributes nothing until the next refresh, at most 5 minutes later.

## PR 2: provider on screen

- `ProviderID.gemini`, shown as "Gemini" with a generic symbol, no Google logo.
- Default: dashboard on, menu bar off, metric Usage. No sign-in, quota or spending action.
- Saved order: a saved list that is a permutation of the old three gets `gemini` appended. Other
  malformed lists are still rejected.
- Widget file: `usageRows` and `today` stay the frozen three; an optional `additionalUsageRows`
  carries Gemini. An old widget process still reads a new file and a new one an old file. The new
  widget's Today total includes Gemini.
- Export version 1 stays at three providers, byte for byte.
- Settings: "Usage from Antigravity, including other models it runs."
- Privacy, architecture and a provider page.

## Not included

Remaining quota, Analytics, Gemini CLI, and the 18 `.pb` conversations (format unknown, up to
mid-November 2026), so earlier history is incomplete.

## Tests that guard the risks

| Risk | Test |
|---|---|
| Usage on the wrong day | a conversation over three days without response times, one row unmatched |
| Files added to Antigravity's folder | same directory listing before and after reading a closed WAL database |
| Newest usage missing | rows still in the WAL of an open writer are counted |
| A bad value costs the other providers | an unrepresentable Gemini total beside valid Cursor usage |
| Conversation text leaks | a marker in `step_payload` and undecoded fields is absent from the parsed output |
| Widget goes blank | new bytes to a frozen copy of the old decoder, and old bytes to the new one |
| Saved order lost | `[cursor, codex, claude]` keeps its order and gains `gemini` |
| Export drift | a golden version 1 file with Gemini data present |
