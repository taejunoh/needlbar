# Gemini provider

Gemini support was added on 2026-12-03. The row shows what was run in
Antigravity on this Mac. It has usage only: no remaining quota, sign-in or spending page.

## What counts

Everything run in Antigravity counts, other vendors' models included. The other rows also count per
tool, not per model. Gemini CLI is not read.

## Usage source and local storage

Needlbar reads the `.db` conversation files in:

```text
~/.gemini/antigravity-acp/conversations
~/.gemini/antigravity/conversations
~/.gemini/antigravity-cli/conversations
```

The pinned `tokscale-core` engine owns discovery, parsing, aggregation and cost estimation. Each
response is dated by the conversation step that names it, because the responses carry no time of
their own. The format is undocumented. A value that cannot be used drops the Gemini figures and
leaves the other providers alone.

Older `.pb` conversations are not read, so earlier history is incomplete.

Usage refreshes at start, on manual refresh and at least every 5 minutes. Without Antigravity
records the row shows "—" and no error. If records were read before and stop coming, the last
figure stays and is marked **Stale**.

## Where it appears

Gemini starts on the dashboard and off in the menu bar, with **Usage** as its value. The Menu Bar & Dashboard page and the Gemini page of Settings can
change each of these. **Remaining** shows "—". The widget's Today total includes Gemini. Analytics,
diagnostics and the version 1 JSON export do not.

## Privacy boundary

The databases are opened read-only. Values that hold the token counts can also hold conversation
text, so that text can be loaded into memory, but only token counts, model names, response ids,
times and the workspace path are decoded. Needlbar reads no Google or Antigravity credentials and
makes no request to Google. See [Privacy and data handling](../privacy.md).
