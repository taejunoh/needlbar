# Needlbar Agent Guide

This repository began with the approved v0.1 design and implementation plan. For current continuation state, read `docs/HANDOFF.md` first, then `docs/STATUS.md`. Keep existing approved architecture boundaries; do not redesign the product unless the user explicitly asks for a design change.

## Start Here

Read these files in order before changing code:

1. `docs/HANDOFF.md` — current continuation state, shipped scope, remaining work, and safe next action.
2. `docs/STATUS.md` — dated implementation and verification history; local-only receipts are labeled as such. Read only the latest dated entry (find it with `grep -n '^## ' docs/STATUS.md | head -3`), not the whole file.
3. `docs/superpowers/specs/2026-08-13-needlbar-v0.1-design.md` — approved v0.1 product and architecture contract.
4. `docs/superpowers/plans/2026-08-13-needlbar-v0.1.md` — task-by-task implementation plan.

When the plan is silent, the approved design spec is authoritative.

Releasing: follow `docs/RELEASING.md`.

Changing the app icon, menu-bar glyph or brand colours: read `docs/brand.md`, then `docs/app-icon.md`.

## Working Contract

- Work one numbered implementation-plan task at a time.
- Use tests first where the plan specifies test-first steps.
- Run the narrow test while developing, then run `make test` before considering a task complete.
- Keep Swift/AppKit presentation, `NeedlbarCore` state, Rust usage aggregation, Cursor source hydration, quota retrieval, and the C bridge in their assigned layers.
- Usage and quota must remain independently refreshable and independently fallible.
- Do not add providers or v0.1-excluded features opportunistically.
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
make test
```

`make test` is the project-wide verification command.
