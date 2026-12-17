# Needlbar Agent Guide

Keep the approved architecture boundaries; do not redesign the product unless the user explicitly asks for a design change.

## Start Here

Read in this order before changing code:

1. `docs/HANDOFF.md`: current state, standing limits, open items and parked work.
2. `docs/STATUS.md`: only the latest dated entry (`grep -n '^## ' docs/STATUS.md | head -3`), not the whole file. Local-only receipts are labeled as such.
3. The spec for the task at hand, in `docs/superpowers/specs/`, and its plan in `docs/superpowers/plans/` if there is one.

`docs/superpowers/specs/2026-08-13-needlbar-v0.1-design.md` is the source for layer boundaries only; later specs and `docs/providers/` describe current behaviour.

Releasing: follow `docs/RELEASING.md`. Changing the app icon, menu-bar glyph or brand colours: read `docs/brand.md`, then `docs/app-icon.md`.

## Working Contract

- Run the narrow test while developing, then `make test` before calling a change done.
- Keep Swift/AppKit presentation, `NeedlbarCore` state, Rust usage aggregation, Cursor source hydration, quota retrieval, and the C bridge in their assigned layers.
- Usage and quota must remain independently refreshable and independently fallible.
- Add a provider or feature only through an approved spec.
- Do not move token-history parsing into `needlbar-quota`.
- Do not move subscription quota computation into `needlbar-source-sync`.
- Do not add presentation logic to `needlbar-bridge`.
- Do not change the pinned `tokscale-core` revision without the fixture cross-check required by the design.
- Prefer focused commits and avoid unrelated refactors.
- Tests and probes stay off the user's desktop: never order a window, activate an app, start a drag or post events; test a drop with a fake `NSDraggingInfo`, inject `WindowPresentation.Show`, and leave real clicks and drags to the maintainer's hand checks. `make swift-test` fails when a test puts a window on screen; a program you write yourself is not covered by it.
- After any `make package` or `make smoke`, run `make clean-dist` (or use `make verify-local`, which does both). It unregisters `dist/Needlbar.app` and deletes `dist/`; a leftover copy shares the installed app's IDs and took over the widget registration on 2026-11-18 and 2026-11-24.
- Update `docs/STATUS.md` whenever a task is completed, a blocker changes, or the next continuation point moves.

## Verification Entry Point

From a fresh checkout:

```bash
git submodule update --init --recursive
export PATH=/opt/homebrew/opt/ruby/bin:$PATH   # Homebrew Ruby first
make test
```

`make test` is the project-wide verification command.

Two facts that have cost time:

- Homebrew Ruby must come first on `PATH`. The system Ruby 2.6 fails the release-contract tests (`filter_map` is missing).
- CI compiles with Xcode 16.2 / Swift 6.0.3 on macOS 15 (the `swift-compile` job reports errors in minutes). A newer local toolchain accepts code that CI rejects; the known cases are in `CONTRIBUTING.md`.
