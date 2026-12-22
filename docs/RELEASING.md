# Releasing Needlbar

The procedure for a public release. It follows `docs/superpowers/plans/2026-12-09-v0.3.16-release.md`
(the last run; STATUS 2026-12-10 holds its record). Steps marked **USER** wait for the maintainer.
Each step ends with a completion check; do not start the next step until it holds.

Rules for every step: never run `claude`; never read Keychain items, `~/.claude/.credentials.json`,
`~/.claude.json` or `~/.codex/auth.json`; no product code changes in a release; never move a tag.
The tools in `scripts/release/` take their inputs as arguments or environment variables and name the
input they miss.

## Setup

```bash
REPO=taejunoh/needlbar; VERSION=X.Y.Z; BUILD=N          # the release, and its CFBundleVersion
TAG="v$VERSION"; PREV_VERSION=A.B.C; PREV_TAG="v$PREV_VERSION"   # the previous public release
PARENT=$(dirname "$(cd "$(git rev-parse --git-common-dir)/.." && pwd)")   # the folder holding the primary checkout
WORK="$PARENT/needlbar-runtime/release-$VERSION"; mkdir "$WORK"   # evidence and downloads; no credentials
EVID="$WORK/evidence.env"; TOOLS="$PWD/scripts/release"       # run from a worktree of origin/main
LSREG=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
printf 'VERSION=%s\nBUILD=%s\n' "$VERSION" "$BUILD" >> "$EVID"
```

Keep `$EVID` as `KEY=value` lines (`G=`, `TAGLESS_RUN=`, `ZIP_SHA=` ...); `render.rb` fills templates
from it and `record.rb` writes `docs/releases/public-releases.json` from it. `record.rb` needs `VERSION`,
`BUILD`, `G`, `TAGLESS_RUN`, `TAGGED_RUN`, `RELEASE_ID`, `PUBLISHED_AT`, `ZIP_ASSET_ID`, `SHA_ASSET_ID`,
`ZIP_BYTES`, `SIDECAR_BYTES`, `ZIP_DIGEST`, `SIDECAR_DIGEST`, `ZIP_SHA`, `SIDECAR_SHA` and `CASK_COMMIT`, and
takes `TAG_OBJECT`, `CI_RUN`, `TAGLESS_ZIP_SHA`, `CDHASH_HOST` and `CDHASH_WIDGET` when they exist.
`$WORK` sits beside the backups, so the evidence outlives a reboot and has the same path inside and
outside a sandbox; `mkdir` fails if a run for this version already left one (read it before reusing it).
Do release work in a new worktree from `origin/main`, never in the primary checkout. Give
`git worktree add` an absolute path: a relative one is resolved against `git -C`'s directory and can land
inside the primary checkout:
`git worktree add -b "claude/release-$VERSION" "$PARENT/needlbar-release-$VERSION" origin/main`.

## 0. Preconditions

- Everything to ship is merged and `main` CI is green. List it: `git log --merges $PREV_TAG..origin/main`.
- Gates the plan names (log check, manual UI checks, wording) have recorded results.
- Every CI failure since `$PREV_TAG` is read, and a test that failed and then passed on a rerun is fixed
  before the preparation PR: a fix after G means a new tagless run. A rerun shows as `attempt` above 1:

  ```bash
  gh run list --repo "$REPO" --workflow ci.yml --limit 200 \
    --created ">=$(gh release view "$PREV_TAG" --repo "$REPO" --json publishedAt --jq .publishedAt)" \
    --json databaseId,headSha,headBranch,attempt,conclusion,displayTitle \
    --jq '.[] | select(.attempt > 1 or .conclusion == "failure") | "\(.databaseId) \(.headSha[0:7]) \(.headBranch) attempt \(.attempt) \(.conclusion) \(.displayTitle)"'
  ```

  For each listed run, the lines before its first error usually name the cause (a test's own message
  comes a few lines above `make: *** ... Error`):
  `gh run view <databaseId> --repo "$REPO" --log-failed | cut -f3- | grep -m1 -B12 '##\[error\]'`.

- `git status --porcelain` is clean in the worktree and `make clean-dist` leaves no `dist/`.

Done when: CI on `main` is green, every CI failure since `$PREV_TAG` is explained or fixed, and the gate
results are in `$EVID`.

## 1. Preparation PR

1. Bump `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist` and
   `WidgetExtension/NeedlbarWidgetExtension-Info.plist` (a build already public needs a new number).
2. Point `body_path` in `.github/workflows/release.yml` at `docs/releases/v$VERSION.md`. This PR
   leaves the README download links and `docs/releases/public-releases.json` alone: they name the
   public release until step 7.
3. Write `docs/releases/v$VERSION.md` for upgraders from `$PREV_TAG`: every item shipped, nothing
   unmeasured. The tag publishes this file as the release body.
4. Add the STATUS entry and update HANDOFF; delete the "prepared, not released" markers.
   `ruby "$TOOLS/render.rb" "$EVID" TEMPLATE OUTPUT` fills a template from the evidence file.
5. Open the PR. **USER** merges. Freeze `main`, then record G, the merge commit.

Done when: `make release-contract` ends with `(prepared)` and names the new version,
`make release-contract-test` prints `release contract tests passed` (also with
`env -u LANG -u LC_ALL -u LC_CTYPE`), `bash scripts/tests/notarize-app-tests.sh` prints
`notarize-app shell contracts passed`, `git diff --check` is empty, PR checks end with `test pass`, and
`git rev-parse origin/main` equals G (`echo "G=<sha>" >> "$EVID"`). If the main CI run at G is the one the
release relies on, `gh run list --repo "$REPO" --workflow ci.yml --commit "$G" --json databaseId,attempt,conclusion`
finds it; record it with `echo "CI_RUN=<databaseId>" >> "$EVID"` (optional).

## 2. Tagless protected run at G

```bash
gh workflow run release.yml --repo "$REPO" --ref main
gh run list --repo "$REPO" --workflow release.yml --event workflow_dispatch --limit 1 \
  --json databaseId,headSha --jq '.[0] | "\(.databaseId) \(.headSha)"'
```

The SHA must be G. Keep the run's `databaseId` in the shell and in the evidence:
`TAGLESS_RUN=<databaseId>; echo "TAGLESS_RUN=$TAGLESS_RUN" >> "$EVID"`. **USER** approves the `release`
deployment in the GitHub web UI. Then
`gh run watch "$TAGLESS_RUN" --repo "$REPO" --exit-status` (background). Download the artifact
`Needlbar-macos-arm64-notarized`, record the digest of its ZIP
(`echo "TAGLESS_ZIP_SHA=$(shasum -a 256 <artifact dir>/Needlbar-macos-arm64.zip | cut -d' ' -f1)" >> "$EVID"`),
extract it to a scratch directory and run
`NEEDLBAR_VERSION=$VERSION NEEDLBAR_BUILD=$BUILD "$TOOLS/verify-bundle.sh" <dir>/Needlbar.app`.
Unregister the extracted copy with `"$LSREG" -u` and delete it; never install it.

Done when: the jobs read `validate success` and `publish skipped`, the validate log has a line ending
`Xcode 16.2` and one with `Image: macos-15`, `shasum -a 256 -c` on the sidecar says `OK`, and
verify-bundle prints `verify-bundle: all checks passed`.

## 3. Tag and the tagged run

1. The tag is absent: `git fetch origin --tags; git ls-remote --tags origin "refs/tags/$TAG*"`,
   `git tag -l "$TAG*"` print nothing and `gh release view "$TAG" --repo "$REPO"` says not found.
2. `git tag -a "$TAG" "$G" -m "Needlbar $TAG"`; check `git rev-parse "$TAG^{commit}"` equals G, then
   `echo "TAG_OBJECT=$(git rev-parse "$TAG")" >> "$EVID"`. Before pushing the tag, in a worktree checked
   out at G, `ruby "$TOOLS/release-contract.rb" --root "$PWD" --tag "$TAG"` exits 0 (without `--root` it
   checks the repository the script is in; a pushed tag cannot be undone).
3. Push only the tag: `git push origin "refs/tags/$TAG"`. Find its run with
   `gh run list ... --event push --limit 1`; the head SHA is G; record it with
   `echo "TAGGED_RUN=<databaseId>" >> "$EVID"`. The run's first step repeats the contract check for the tag.
   **USER** approves the deployment.
4. If a job fails for a runner reason, `gh run rerun "$TAGGED_RUN" --repo "$REPO" --failed` (the
   user approves again) and note the attempt. If it fails for a code reason, stop: the tag is never
   moved; the user decides on the next version.

Done when: `gh run watch --exit-status` exits 0 and the jobs read `validate success`,
`publish success`.

## 4. Verify the public release

```bash
gh api "repos/$REPO/releases/tags/$TAG" > "$WORK/public-release.json"
ruby "$TOOLS/release-evidence.rb" "$WORK/public-release.json" "$TAG" | tee -a "$EVID"
mkdir "$WORK/public" && gh release download "$TAG" --repo "$REPO" -D "$WORK/public"
(cd "$WORK/public" && shasum -a 256 -c Needlbar-macos-arm64.zip.sha256)
```

Compare the measured SHA-256 and byte size of both files with `ZIP_DIGEST`, `SIDECAR_DIGEST` and
`ZIP_BYTES`; save `ZIP_SHA` and `SIDECAR_SHA` to `$EVID` (`echo "ZIP_SHA=$(shasum -a 256 "$WORK/public/Needlbar-macos-arm64.zip" | cut -d' ' -f1)" >> "$EVID"`, and the same for `SIDECAR_SHA` with the `.sha256` file). Compare the body with
`diff -B <(git show "$G:docs/releases/v$VERSION.md") <(gh release view "$TAG" --repo "$REPO" --json body --jq .body)`;
no output means they match (`-B` ignores the blank line `gh` adds at the end). Extract the ZIP into a
scratch root, run verify-bundle on it (save its `CDHASH_` lines to `$WORK/public-cdhash.txt` and append its
`CDHASH_HOST=` and `CDHASH_WIDGET=` lines to `$EVID`), run
that root's `scripts/smoke-app.sh`, then `"$LSREG" -u` the extracted app and delete the root. The
smoke script resolves paths from its own location, so lay the root out as `<scratch root>/dist/`
(the ZIP extracted there, giving `dist/Needlbar.app`) and `<scratch root>/scripts/` holding copies of
`scripts/smoke-app.sh`, `scripts/verify-provider-brand-assets.sh` and `scripts/verify-app-icon.sh`, plus
`<scratch root>/Resources/AppIcon/` holding `Assets.car` and `AppIcon.icns` (the repository copies the
icon check compares against). Nothing else is needed.

verify-bundle and verify-app-icon compare the app against the icon files of the checkout they run
from, so verify a release with the tools from that release's own commit (G), not a newer checkout.

Done when: `release-evidence.rb` printed nine `KEY=` lines (it aborts on a draft, a prerelease or
other assets), both digests and the size match, the body matches, verify-bundle and
`Needlbar app-bundle smoke passed` succeed, and
`pluginkit -m -v -i com.taejunoh.needlbar.widget` lists one plug-in.

## 5. Homebrew Cask

In the tap clone (`TAP=$(brew --repository taejunoh/tap)`): `git status --porcelain` is empty,
`git fetch origin && git merge --ff-only origin/main`. Read the pair being replaced
(`PREV_SHA=$(sed -n 's/^  sha256 "\(.*\)"$/\1/p' "$TAP/Casks/needlbar.rb")`; `PREV_VERSION` is the
previous release). The script refuses to edit unless the Cask has that version and sha256. Then:

```bash
python3 -I "$TOOLS/cask-edit.py" "$TAP/Casks/needlbar.rb" "$VERSION" "$ZIP_SHA" "$PREV_VERSION" "$PREV_SHA"
ruby -c "$TAP/Casks/needlbar.rb"
HOMEBREW_NO_AUTO_UPDATE=1 brew style --cask taejunoh/tap/needlbar
HOMEBREW_NO_AUTO_UPDATE=1 brew audit --cask --strict --online taejunoh/tap/needlbar
HOMEBREW_NO_AUTO_UPDATE=1 brew fetch --cask --force taejunoh/tap/needlbar
```

Commit `needlbar $VERSION` and push to the tap's `main` (its practice; no tap PRs), then
`echo "CASK_COMMIT=$(git -C "$TAP" rev-parse HEAD)" >> "$EVID"`. Do not
`brew install`: it collides with `/Applications/Needlbar.app`.

Done when: style and audit pass, the SHA-256 of `brew --cache --cask taejunoh/tap/needlbar` equals
`ZIP_SHA`, and `gh api "repos/taejunoh/homebrew-tap/contents/Casks/needlbar.rb?ref=main" --jq .content | base64 -d | grep -E '^  (version|sha256) '`
shows the new pair.

## 6. Install the released build

The canonical install is `/Applications/Needlbar.app` (Spotlight skips `~/Developer`). Run the script
with `--dry-run` first, then with `--yes` once the maintainer says to install:

```bash
scripts/install-local.sh --zip "$WORK/public/Needlbar-macos-arm64.zip" \
  --expect-cdhash-file "$WORK/public-cdhash.txt" --backup-label "$TAG" --dry-run
```

It checks the build (strict deep signature, team `3BMF4LM6TM`, bundle IDs, widget and App Group, the
CDHash file), backs up the installed app to `needlbar-runtime/backups/pre-<label>.XXXXXX/` and tests the
ZIP, stops the host by PID, swaps the apps, registers the new one, stops the old widget process, opens
the app and waits up to 60 s for the host and widget to map the installed executables and for one
plug-in to be registered. A failure after the swap, or Ctrl-C, puts the old app back and reopens it.
It builds nothing and only reads `dist/`; `make clean-dist` after installing a build from there.

Not done by the script:

- **USER** re-adds the widget if it does not redraw.
- Within 2 minutes the unified log (`/usr/bin/log show`, not zsh's `log`) shows a
  `quotaRefresh trigger=startup phase=completed outcome=success` line, if automatic checks are on.
- Rolling back after a successful install is by hand: stop the new PID, move it aside, extract the
  backup ZIP into `/Applications/`, open it, restart the widget, tell the user.

Done when: the script exits 0, its printed new CDHashes equal the ones in `$WORK/public-cdhash.txt`,
and `pluginkit -m -v -i com.taejunoh.needlbar.widget` lists exactly one plug-in at
`/Applications/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex`.

## 7. Public-record PR

New worktree from `origin/main`. Update the README download links, `docs/privacy.md` and
`docs/providers/*.md` wording that still says "next release", and add the STATUS record (release
URL, IDs, digests, run attempt, tap commit, install receipt) and HANDOFF. Render recorded values
with `render.rb`. Write the data record with `ruby "$TOOLS/record.rb" "$EVID" docs/releases/public-releases.json`
(it refuses a digest mismatch and keeps the newest two releases); no test code changes.

The STATUS section is `## <date> v$VERSION public artifact verified`, `<date>` being the first ten characters of
`PUBLISHED_AT`. Start from the newest section. Every value below is written whole (in backticks or between
spaces, never touching a letter or digit); the checker also ties the pairs that could be swapped to a label in
the same sentence, whatever the case:

- the tagged run (`TAGGED_RUN`) near the word "tagged" and the tagless run (`TAGLESS_RUN`) near "tagless";
  `CI_RUN` when recorded;
- G (40 hex) after "G", and the tag object (`TAG_OBJECT`) after "tag object";
- the release ID, the publish time (`YYYY-MM-DDTHH:MM:SSZ`) and `https://github.com/taejunoh/needlbar/releases/tag/v$VERSION`;
- the ZIP asset ID after "ZIP" and the sidecar asset ID after "sidecar" or "checksum";
- sizes as `<n> bytes`, digits only without separators, the ZIP's after "ZIP" and the sidecar's after "sidecar";
- the ZIP SHA-256 after "ZIP", the sidecar SHA-256 after "sidecar" or "checksum", the tagless ZIP SHA-256 after "tagless";
- the host and widget CDHash after "host" and "widget" (when recorded);
- `$VERSION / $BUILD`, the team ID `3BMF4LM6TM` and the full tap commit (`CASK_COMMIT`, not a short one).

Open the PR; **USER** merges.

Done when: `make release-contract` ends with `(settled)` and names the new version,
`make release-contract-test` and `make notarize-test` pass (also with the locale unset), `grep -c '@@'`
is 0 in the edited files, and PR checks end with `test pass`.

## 8. Closing checks

- `brew update && brew info --cask taejunoh/tap/needlbar | head -1` shows the new version.
- `make clean-dist` in every worktree that ran `make package`/`make smoke` (or use `make verify-local`).
- `"$LSREG" -dump | grep -E '^path: .*Needlbar\.app' | sort -u` lists no stray copies, and
  `pluginkit -m -v -i com.taejunoh.needlbar.widget` shows one plug-in.
- Report to the user: release URL, tap commit, install receipt, and what stays open.

## Local checks without a release

`make verify-local` runs `make package`, `make smoke`, then always `make clean-dist`. Local package
builds need `NEEDLBAR_TEAM_ID=3BMF4LM6TM` (public) or the widget App Group is `TESTTEAMID`. To install
a local build, run `make package`, then `scripts/install-local.sh --app dist/Needlbar.app --dry-run`
(and with `--yes` when told to), then `make clean-dist`. The G1
log gate uses `ruby "$TOOLS/g1-summary.rb" --capture-start ISO8601 file.ndjson...`
(exit 0 pass, 2 bad input, 3 violation, 4 coverage short).

## Gotchas

- Inside Claude Code's sandbox, `gh` fails TLS verification (`OSStatus -26276`), `$TMPDIR` is a different
  folder than outside it, and Launch Services, other processes and `/Applications` are out of reach. Run the
  `gh`, `brew`, `lsregister`, `pluginkit` and `install-local.sh` steps outside the sandbox.
- The release job timeout is 90 minutes (`release.yml`) because notarytool can wait 25 minutes or more.
- `gh api .../contents/...` can return a cached cask after a push: add `?ref=main`.
- `git show <rev>:path > file` drops the exec bit: `chmod +x`, or use `git checkout <rev> -- path`.
- `make hooks` turns on a pre-push hook that runs the contract on the pushed commit when a push touches what
  it reads, and on every `v*` tag push, where a check that cannot run (no Ruby, unreadable commit) fails the
  push. `git push --no-verify` skips it once. CI does not depend on it: `make test` runs the contract on every
  pull request, and the first `validate` step of a tag run runs it with `--tag`.
- Worktrees with submodules need `git worktree remove --force`, only after checking they are clean.
- The protected `release` environment is approved by the user in the GitHub web UI, never by the agent.
- Local package and smoke builds must be cleaned with `make clean-dist`; a leftover `dist/Needlbar.app`
  opened from Spotlight takes over the widget registration.
