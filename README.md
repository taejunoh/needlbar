<div align="center">

<img src="docs/images/brand/icon.png" alt="Needlbar app icon: a gauge with a needle on a blue tile" width="96" />

# Needlbar

**See how much AI coding quota you have left, from the macOS menu bar.**

Claude and Codex quota, token use and estimated cost, next to your Mac's CPU, memory, disk, network and battery.

<a href="https://github.com/taejunoh/needlbar/releases/latest/download/Needlbar-macos-arm64.zip"><img src="docs/images/readme/download.png" alt="Download for macOS" width="248" /></a>

[![Latest release](https://img.shields.io/github/v/release/taejunoh/needlbar?label=release&color=2347D9)](https://github.com/taejunoh/needlbar/releases/latest) ![macOS 14 or later](https://img.shields.io/badge/macOS-14%2B-555B66) ![Apple Silicon](https://img.shields.io/badge/Apple-Silicon-555B66) [![MIT license](https://img.shields.io/badge/license-MIT-555B66)](LICENSE)

</div>

```bash
brew install --cask taejunoh/tap/needlbar
```

<div align="center">

[What's new](https://github.com/taejunoh/needlbar/releases/latest) · [Privacy](#privacy-and-local-first-boundaries) · [Report a bug](https://github.com/taejunoh/needlbar/issues/new?labels=bug) · [Request a feature](https://github.com/taejunoh/needlbar/issues/new?labels=enhancement)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/readme/dashboard-ai-dark.png" />
  <img src="docs/images/readme/dashboard-ai-light.png" alt="Needlbar dashboard with 72% of Claude quota and 14% of Codex quota remaining, Codex marked Low, then CPU, RAM, disk, network and battery" width="320" />
</picture>

*The dashboard with AI quota first, drawn with sample data. You choose which modules show and the order of the system ones.*

</div>

## In the menu bar, on your desktop and in Settings

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/readme/menu-bar-dark.png" />
  <img src="docs/images/readme/menu-bar-light.png" alt="Two menu bar setups: CPU, RAM and Claude quota; network speed, disk use and Claude quota" width="520" />
</picture>

*The menu bar shows up to three modules of your choice: CPU, RAM, disk, network, battery or AI quota. Click it to open the dashboard.*

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/readme/widget-dark.png" />
  <img src="docs/images/readme/widget-light.png" alt="Needlbar widget: 72% of Claude quota remaining, 14% of Codex quota marked Low, reset times, and tokens and estimated cost for today" width="344" />
</picture>

*The widget keeps Claude and Codex quota on the desktop, and marks a quota Low under 20% and Critical under 10%. Both images use sample data.*

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/readme/settings-dark.png" />
  <img src="docs/images/readme/settings-light.png" alt="Needlbar Settings: a sidebar, a menu bar preview, and checkboxes that show each module in the menu bar and the dashboard" width="560" />
</picture>

*Settings has a sidebar. On **Menu Bar & Dashboard** you choose where each module shows and drag it into order. The image uses sample data.*

## What it is

Needlbar is a native macOS menu-bar monitor for AI coding tools and your Mac. It puts Claude Code and Codex quota, local token usage and estimated cost beside CPU, memory, disk, network and battery.

Needlbar reads no Claude credentials, tokens, or browser cookies. It has no account, backend, hosted sync or telemetry.

## Install

Needlbar v0.3.18 is publicly available for macOS 14 or later on Apple Silicon. It is Developer ID-signed and notarized.

### Homebrew

```bash
brew install --cask taejunoh/tap/needlbar
```

Needlbar has no automatic updater. To update:

```bash
brew upgrade --cask needlbar
```

Uninstalling with Homebrew does not remove Needlbar's settings or other user data.

### Download the ZIP

1. [Download Needlbar v0.3.18 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.18/Needlbar-macos-arm64.zip) and its [SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.18/Needlbar-macos-arm64.zip.sha256).
2. In the folder with both files, run `shasum -a 256 -c Needlbar-macos-arm64.zip.sha256`.
3. Open the ZIP, drag `Needlbar.app` into `/Applications`, and launch it from there. It appears in the menu bar. If you open it from somewhere else, Needlbar reminds you to move it.

## Features

- **AI quota first.** The dashboard shows how much Claude and Codex quota is left, with the time until it resets. Quota under 20% is marked **Low**, and under 10% **Critical**.
- **Usage and cost.** Token counts come from the records your tools already keep on this Mac. Estimated cost uses public price lists that Needlbar downloads; it is not a bill.
- **Your Mac.** CPU, RAM, disk, network and battery, updated every second.
- **Your layout.** Choose what shows in the menu bar and on the dashboard, and drag it into order.
- **Widget.** A medium widget with Claude and Codex quota, and today's tokens and estimated cost across all providers.
- **Alerts.** Optional quota notifications, off by default.
- **Analytics.** An on-demand 30-day view of tokens and estimated cost by repository, from local data only.
- **Export.** Save the current snapshot as a JSON file.

[How each feature works](docs/features.md) has the details. [Release notes](docs/releases/) list what changed in each version since v0.3.4.

## Provider support

| Provider | Usage on this Mac | Remaining quota |
| --- | --- | --- |
| [Claude Code](docs/providers/claude.md) | `~/.claude/projects` and `~/.claude/transcripts` | From `/usage`, run by the Claude Code you installed |
| [Codex](docs/providers/codex.md) | `~/.codex/sessions` and archived sessions | From OpenAI, with the sign-in Codex saved on this Mac |
| [Grok Build](docs/providers/cursor.md) (formerly Cursor) | A usage file made by the separate Tokscale tool, `~/.config/tokscale/cursor-cache/usage.csv`; Needlbar does not create or refresh it | Not available; a button opens the spending page |
| [Gemini](docs/providers/gemini.md) | Conversation databases of Google's Antigravity app | Not available |

**Automatic Claude checks are off by default.** Needlbar then starts `claude` only when you choose **Check now**. If you turn on automatic checks, it also does so at app start, when you turn checks on or show Claude again, after a shown limit resets, and when you open the dashboard, at most once in 5 minutes. There is no timer. A reading older than 20 minutes is shown as **Last known** with the time it was checked.

**Codex quota is checked automatically:** at start, about every 5 minutes, and when you open the dashboard. If the saved sign-in does not work, Needlbar asks the installed `codex` instead.

## Privacy and local-first boundaries

- Needlbar never uploads token history, prompts, assistant responses, source code or file paths.
- The only credential it sends is the access token Codex saved on this Mac, to OpenAI, to read your Codex quota.
- It shows counts, estimated costs, percentages and times and, in Analytics, repository names and short commit IDs. It never shows conversation or source content.
- Needlbar makes no Claude request itself; the installed `claude` does its own work.
- To estimate cost, Needlbar downloads public model price lists from GitHub (LiteLLM) and OpenRouter, about once an hour while it runs. The requests contain no usage data.
- Needlbar does not use Cursor credentials, cookies or private endpoints, and does not download usage from Cursor.
- Showing your public IP address is off by default. When it is on, Needlbar asks `api64.ipify.org`.

See [the privacy policy](docs/privacy.md) for everything Needlbar reads, keeps and sends.

### Claude Code and Anthropic's terms

Needlbar does not include, modify or host Claude Code. It runs the copy you installed, under your own sign-in, and keeps only the rate-limit rows of its usage report. It does not read, store or pass on Claude credentials.

Anthropic's legal page requires its Commercial Terms for products that run Claude Code. It does not say whether that covers an app that starts your own installed copy; our reading is that it does not. Its Consumer Terms also restrict automated access without permission. Needlbar therefore runs no timed checks, but whether the automatic checks you can turn on are allowed is unanswered too. We asked Anthropic in November 2026. Support gave neither a ruling nor permission, so this is our reading, not Anthropic's confirmation. If Anthropic objects, a later release will stop running `claude` without a click. [The full explanation](docs/anthropic-terms.md) has the details and dates.

Needlbar is an independent project. It is not made, endorsed or sponsored by Anthropic, and it is not affiliated with Anthropic. Claude and Claude Code are trademarks of Anthropic.

## Known limitations

- Apple Silicon and macOS 14 or later only. There is no Intel build.
- Remaining quota is not available for Grok and Gemini.
- Native macOS 14 acceptance is still pending: the widget and the notification permission have not been confirmed on a Mac running macOS 14.

## Development

You need Xcode with Swift 6 and a Rust toolchain with Cargo. From a checkout:

```bash
git submodule update --init --recursive
source "$HOME/.cargo/env"  # when Rust was installed with rustup
make test
make run
```

`make test` runs the whole test suite. `make package` builds a local, ad-hoc signed app for evaluation; it is not a substitute for the public release.

- [CONTRIBUTING.md](CONTRIBUTING.md): setup and rules for contributors
- [Architecture](docs/architecture.md): layers and data flow
- [Development status](docs/STATUS.md): the log of what was built and checked
- [Native macOS 14 acceptance](docs/native-acceptance.md): the maintainer's check on a clean Mac
- [SECURITY.md](SECURITY.md): how to report a security problem

## Credits and licenses

Needlbar embeds the pinned [Tokscale/tokscale-core](https://github.com/Nanako0129/tokscale-core) usage engine. `tokscale-core` is Copyright (c) 2025 Junho Yeo and is licensed under the MIT License; its complete notice is retained in [`vendor/tokscale-core/LICENSE`](vendor/tokscale-core/LICENSE) and packaged apps at [`Resources/ThirdPartyNotices.txt`](Resources/ThirdPartyNotices.txt), which is copied into `Needlbar.app/Contents/Resources/ThirdPartyNotices.txt`.

Needlbar-owned source is licensed under the MIT License; see [`LICENSE`](LICENSE).
