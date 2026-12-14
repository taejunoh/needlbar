#!/usr/bin/env bash
set -euo pipefail

# Contract tests for `make clean-dist` and `make verify-local`. Both run against a temporary copy of
# the Makefile with stub scripts and a stub lsregister, so nothing touches the real dist/ or
# Launch Services.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

fail() {
  echo "clean-dist-tests: $*" >&2
  exit 1
}

temp_root="$(mktemp -d "${TMPDIR:-/tmp}/needlbar-clean-dist-test.XXXXXX")"
temp_root="$(cd "$temp_root" && pwd)"
cleanup() {
  local status=$?
  trap - EXIT INT TERM
  rm -rf -- "$temp_root"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

work="$temp_root/work"
mkdir -p "$work/scripts"
cp "$ROOT/Makefile" "$work/Makefile"
lsreg_log="$temp_root/lsregister.log"
cat > "$temp_root/lsregister" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$lsreg_log"
STUB
chmod +x "$temp_root/lsregister"

run_make() {
  (cd "$work" && make --no-print-directory LSREGISTER="$temp_root/lsregister" "$@")
}

# 1. No dist/: succeeds and does not call lsregister.
[[ ! -e "$work/dist" ]] || fail 'fixture unexpectedly has dist/'
run_make clean-dist >/dev/null || fail 'clean-dist failed with no dist/'
[[ ! -e "$lsreg_log" ]] || fail 'clean-dist called lsregister with no dist/'

# 2. A fake dist/ is unregistered by absolute path, then removed.
mkdir -p "$work/dist/Needlbar.app/Contents" "$work/dist/other"
echo x > "$work/dist/Needlbar-macos-arm64.zip"
run_make clean-dist >/dev/null || fail 'clean-dist failed with a fake dist/'
[[ ! -e "$work/dist" ]] || fail 'clean-dist left dist/ behind'
work_physical="$(cd "$work" && pwd -P)"
grep -Fx -- "-u $work_physical/dist/Needlbar.app" "$lsreg_log" >/dev/null ||
  fail "lsregister was not asked to unregister the app by absolute path; log: $(cat "$lsreg_log" 2>/dev/null || true)"

# 3. dist/ without an app is removed without calling lsregister again.
: > "$lsreg_log"
mkdir -p "$work/dist"
echo x > "$work/dist/leftover"
run_make clean-dist >/dev/null || fail 'clean-dist failed on a dist/ without an app'
[[ ! -e "$work/dist" ]] || fail 'clean-dist left an app-less dist/ behind'
[[ ! -s "$lsreg_log" ]] || fail 'clean-dist called lsregister for an app-less dist/'

# 4. A failing lsregister does not stop the removal.
cat > "$temp_root/lsregister-fails" <<'STUB'
#!/usr/bin/env bash
exit 9
STUB
chmod +x "$temp_root/lsregister-fails"
mkdir -p "$work/dist/Needlbar.app"
(cd "$work" && make --no-print-directory LSREGISTER="$temp_root/lsregister-fails" clean-dist >/dev/null 2>&1) ||
  fail 'clean-dist failed when lsregister failed'
[[ ! -e "$work/dist" ]] || fail 'clean-dist left dist/ behind after an lsregister failure'

# 5. An exported DIST_DIR (or DIST_DIR on the make command line) has no effect: the sentinel survives
# and dist/ next to the Makefile is what gets removed.
sentinel="$temp_root/sentinel"
mkdir -p "$sentinel" "$work/dist"
echo keep > "$sentinel/keep"
(cd "$work" && DIST_DIR="$sentinel" make --no-print-directory LSREGISTER="$temp_root/lsregister" clean-dist >/dev/null) ||
  fail 'clean-dist failed with DIST_DIR in the environment'
[[ -f "$sentinel/keep" ]] || fail 'an exported DIST_DIR made clean-dist remove its directory'
[[ ! -e "$work/dist" ]] || fail 'clean-dist did not remove dist/ when DIST_DIR was exported'
mkdir -p "$work/dist"
(cd "$work" && make --no-print-directory DIST_DIR="$sentinel" LSREGISTER="$temp_root/lsregister" clean-dist >/dev/null) ||
  fail 'clean-dist failed with DIST_DIR on the command line'
[[ -f "$sentinel/keep" ]] || fail 'DIST_DIR on the make command line made clean-dist remove its directory'
[[ ! -e "$work/dist" ]] || fail 'clean-dist did not remove dist/ when DIST_DIR was on the command line'

# verify-local: stub package and smoke scripts; $STUB_PACKAGE_EXIT and $STUB_SMOKE_EXIT set their codes.
cat > "$work/scripts/package-app.sh" <<'STUB'
#!/usr/bin/env bash
mkdir -p dist/Needlbar.app
echo package >> "$STUB_ORDER_LOG"
exit "${STUB_PACKAGE_EXIT:-0}"
STUB
cat > "$work/scripts/smoke-app.sh" <<'STUB'
#!/usr/bin/env bash
echo smoke >> "$STUB_ORDER_LOG"
exit "${STUB_SMOKE_EXIT:-0}"
STUB
chmod +x "$work/scripts/package-app.sh" "$work/scripts/smoke-app.sh"
export STUB_ORDER_LOG="$temp_root/order.log"

# 6. Success: package, smoke, clean-dist; dist/ is gone.
: > "$STUB_ORDER_LOG"; : > "$lsreg_log"
(cd "$work" && NEEDLBAR_TEAM_ID=TESTTEAM1 make --no-print-directory LSREGISTER="$temp_root/lsregister" verify-local >/dev/null) ||
  fail 'verify-local failed when package and smoke succeed'
[[ "$(tr '\n' ' ' < "$STUB_ORDER_LOG")" == 'package smoke ' ]] || fail "verify-local order was: $(tr '\n' ' ' < "$STUB_ORDER_LOG")"
[[ ! -e "$work/dist" ]] || fail 'verify-local left dist/ behind'
grep -F -- '-u ' "$lsreg_log" >/dev/null || fail 'verify-local did not unregister dist/Needlbar.app'

# 7. package fails: smoke is skipped, clean-dist still runs, make fails.
: > "$STUB_ORDER_LOG"
status=0
(cd "$work" && STUB_PACKAGE_EXIT=7 make --no-print-directory LSREGISTER="$temp_root/lsregister" verify-local >/dev/null 2>&1) || status=$?
[[ "$status" -ne 0 ]] || fail 'verify-local succeeded although package failed'
[[ "$(tr '\n' ' ' < "$STUB_ORDER_LOG")" == 'package ' ]] || fail 'verify-local ran smoke after a failed package'
[[ ! -e "$work/dist" ]] || fail 'verify-local left dist/ behind after a package failure'

# 8. smoke fails with a distinctive code: clean-dist still runs and make fails (make reports 2 for a failed recipe).
: > "$STUB_ORDER_LOG"
status=0
(cd "$work" && STUB_SMOKE_EXIT=5 make --no-print-directory LSREGISTER="$temp_root/lsregister" verify-local >/dev/null 2>&1) || status=$?
[[ "$status" -ne 0 ]] || fail 'verify-local succeeded although smoke failed'
[[ "$(tr '\n' ' ' < "$STUB_ORDER_LOG")" == 'package smoke ' ]] || fail 'verify-local order wrong on smoke failure'
[[ ! -e "$work/dist" ]] || fail 'verify-local left dist/ behind after a smoke failure'

# 9. NEEDLBAR_TEAM_ID passes through to the package script unchanged (observed by a stub that keeps its env).
cat > "$work/scripts/package-app.sh" <<STUB
#!/usr/bin/env bash
mkdir -p dist/Needlbar.app
echo "\${NEEDLBAR_TEAM_ID:-unset}" > "$temp_root/team-seen"
exit 0
STUB
(cd "$work" && NEEDLBAR_TEAM_ID=TESTTEAM1 make --no-print-directory LSREGISTER="$temp_root/lsregister" verify-local >/dev/null) ||
  fail 'verify-local failed in the environment pass-through case'
[[ "$(cat "$temp_root/team-seen")" == TESTTEAM1 ]] || fail 'verify-local did not pass NEEDLBAR_TEAM_ID to package'

echo 'clean-dist and verify-local contracts passed'
