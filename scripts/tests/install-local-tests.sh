#!/usr/bin/env bash
set -euo pipefail

# Contract tests for scripts/install-local.sh. Every run goes through the script's test hook,
# NEEDLBAR_INSTALL_TEST_ROOT: the install root is <temp>/install, and codesign, ditto, lsregister,
# pluginkit, open, pgrep, kill and lsof are fakes in <temp>/bin that log to <temp>/state/calls.log
# and keep a made-up process table. The script refuses a test root that is /Applications, so a run
# from here cannot touch the real app, the real Launch Services database or a real process. These
# tests never start the script without the hook.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$ROOT/scripts/install-local.sh"
PLISTBUDDY=/usr/libexec/PlistBuddy
TAB=$'\t'

fail() {
  echo "install-local-tests: $*" >&2
  if [[ -n "${OUT:-}" && -f "${OUT:-}" ]]; then
    echo '--- last script output ---' >&2
    cat "$OUT" >&2 || true
  fi
  exit 1
}

T="$(mktemp -d "${TMPDIR:-/tmp}/needlbar-install-local-test.XXXXXX")"
T="$(cd "$T" && pwd -P)"
cleanup() {
  local status=$?
  trap - EXIT INT TERM
  rm -rf -- "$T"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

OUT="$T/out.txt"
STATE="$T/state"
LOG="$STATE/calls.log"

# ---- the fake tools ---------------------------------------------------------------------------

mkdir -p "$T/bin"
cat > "$T/bin/common.sh" <<'SH'
T="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
STATE="$T/state"
log() { printf '%s\n' "$*" >> "$STATE/calls.log"; }
SH

cat > "$T/bin/codesign" <<'SH'
#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
log "codesign $*"
field() { sed -n "s/^$1=//p" "$2/Contents/fake-sign.txt" | head -n 1; }
case "$1" in
  --verify)
    path="${@: -1}"
    [[ ! -e "$path/.fake-bad-signature" ]] || { echo "$path: a sealed resource is missing" >&2; exit 1; }
    exit 0 ;;
  -dvvv)
    path="$2"
    {
      echo "Executable=$path"
      echo "Authority=$(field AUTHORITY "$path")"
      echo "TeamIdentifier=$(field TEAM "$path")"
      echo "CDHash=$(field CDHASH "$path")"
    } >&2
    exit 0 ;;
  -d)
    path="${@: -1}"
    echo '<?xml version="1.0"?><plist><dict><key>com.apple.security.application-groups</key><array>'
    echo "<string>$(field GROUP "$path")</string></array></dict></plist>"
    exit 0 ;;
esac
echo "fake codesign: unexpected arguments: $*" >&2
exit 64
SH

cat > "$T/bin/ditto" <<'SH'
#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
log "ditto $*"
if [[ "$1" == -c && -e "$STATE/bad-zip" ]]; then
  echo 'this is not a zip' > "${@: -1}"
  exit 0
fi
exec /usr/bin/ditto "$@"
SH

cat > "$T/bin/lsregister" <<'SH'
#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
log "lsregister $*"
SH

cat > "$T/bin/pluginkit" <<'SH'
#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
log "pluginkit $*"
case "$1" in
  -a)
    if [[ -e "$STATE/fail-pluginkit-a-once" ]]; then rm -f "$STATE/fail-pluginkit-a-once"; exit 1; fi
    echo "$2" > "$STATE/plugins" ;;
  -m)
    while IFS= read -r path; do
      [[ -n "$path" ]] || continue
      printf '+    com.taejunoh.needlbar.widget(0.3.18)\tAAAA-BBBB\t2026-12-17 00:00:00 +0000\t%s\n' "$path"
    done < "$STATE/plugins" ;;
esac
exit 0
SH

cat > "$T/bin/open" <<'SH'
#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
log "open $*"
if [[ -e "$STATE/hang-open-once" ]]; then
  rm -f "$STATE/hang-open-once"
  : > "$STATE/open-hanging"
  sleep 30
  exit 0
fi
app="$1"
pid=$(( $(cat "$STATE/nextpid") + 1 ))
echo "$pid" > "$STATE/nextpid"
exe="$app/Contents/MacOS/Needlbar"
printf '%s\t%s\t%s\n' "$pid" "$exe" "$(/usr/bin/stat -f %i "$exe")" >> "$STATE/procs"
if [[ -e "$STATE/spawn-widget" ]]; then
  pid=$(( pid + 1 )); echo "$pid" > "$STATE/nextpid"
  wexe="$app/Contents/PlugIns/NeedlbarWidgetExtension.appex/Contents/MacOS/NeedlbarWidgetExtension"
  printf '%s\t%s\t%s\n' "$pid" "$wexe" "$(/usr/bin/stat -f %i "$wexe")" >> "$STATE/procs"
fi
exit 0
SH

cat > "$T/bin/pgrep" <<'SH'
#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
log "pgrep $*"
regex=''
while [[ $# -gt 0 ]]; do
  case "$1" in
    -f) regex="$2"; shift 2 ;;
    -u) shift 2 ;;
    *) shift ;;
  esac
done
found=1
while IFS=$'\t' read -r pid exe inode; do
  [[ -n "$pid" ]] || continue
  if printf '%s' "$exe" | grep -Eq -- "$regex"; then echo "$pid"; found=0; fi
done < "$STATE/procs"
exit "$found"
SH

cat > "$T/bin/kill" <<'SH'
#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
log "kill $*"
pid="$2"
if grep -qx "$pid" "$STATE/unkillable" 2>/dev/null; then exit 0; fi
grep -v "^$pid"$'\t' "$STATE/procs" > "$STATE/procs.new" || true
mv "$STATE/procs.new" "$STATE/procs"
exit 0
SH

cat > "$T/bin/lsof" <<'SH'
#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
log "lsof $*"
pid=''
while [[ $# -gt 0 ]]; do
  case "$1" in
    -p) pid="$2"; shift 2 ;;
    *) shift ;;
  esac
done
while IFS=$'\t' read -r p exe inode; do
  if [[ "$p" == "$pid" ]]; then
    echo "p$p"
    echo 'ftxt'
    echo "i$inode"
    echo 'ftxt'
    echo 'i1'
    exit 0
  fi
done < "$STATE/procs"
exit 1
SH
chmod +x "$T"/bin/*

# ---- fixtures ---------------------------------------------------------------------------------

# make_app DIR VERSION MARKER HOST_CDHASH WIDGET_CDHASH [TEAM]
make_app() {
  local dir="$1" version="$2" marker="$3" host_hash="$4" widget_hash="$5" team="${6:-3BMF4LM6TM}"
  local widget="$dir/Contents/PlugIns/NeedlbarWidgetExtension.appex"
  rm -rf "$dir"
  mkdir -p "$dir/Contents/MacOS" "$dir/Contents/Resources" "$widget/Contents/MacOS"
  printf '#!/bin/sh\n# host %s\n' "$marker" > "$dir/Contents/MacOS/Needlbar"
  printf '#!/bin/sh\n# widget %s\n' "$marker" > "$widget/Contents/MacOS/NeedlbarWidgetExtension"
  chmod +x "$dir/Contents/MacOS/Needlbar" "$widget/Contents/MacOS/NeedlbarWidgetExtension"
  echo "$marker" > "$dir/Contents/Resources/marker"
  "$PLISTBUDDY" -c 'Add :CFBundleIdentifier string com.taejunoh.needlbar' \
    -c "Add :CFBundleShortVersionString string $version" -c 'Add :CFBundleVersion string 21' \
    "$dir/Contents/Info.plist" >/dev/null 2>&1
  "$PLISTBUDDY" -c 'Add :CFBundleIdentifier string com.taejunoh.needlbar.widget' \
    -c "Add :CFBundleShortVersionString string $version" -c 'Add :CFBundleVersion string 21' \
    "$widget/Contents/Info.plist" >/dev/null 2>&1
  local bundle hash
  for bundle in "$dir" "$widget"; do
    if [[ "$bundle" == "$dir" ]]; then hash="$host_hash"; else hash="$widget_hash"; fi
    {
      echo "TEAM=$team"
      echo "CDHASH=$hash"
      echo "GROUP=3BMF4LM6TM.com.taejunoh.needlbar"
      echo "AUTHORITY=Developer ID Application: Taejun Oh ($team)"
    } > "$bundle/Contents/fake-sign.txt"
  done
}

reset_world() {
  rm -rf "${T:?}/install" "$T/cand" "$T/state" "$T/backups" "$T/tmp" "$T/work" "${T:?}/home" "$T/out.txt"
  mkdir -p "$T/install" "$T/cand" "$STATE" "$T/tmp" "$T/home" "$T/work"
  make_app "$T/install/Needlbar.app" 0.3.17 old oldhost1111 oldwidget1111
  make_app "$T/cand/Needlbar.app" 0.3.18 new newhost2222 newwidget2222
  : > "$LOG"
  echo 51000 > "$STATE/nextpid"
  OLD_HOST_EXE="$T/install/Needlbar.app/Contents/MacOS/Needlbar"
  OLD_WIDGET_EXE="$T/install/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex/Contents/MacOS/NeedlbarWidgetExtension"
  OLD_HOST_INODE="$(/usr/bin/stat -f %i "$OLD_HOST_EXE")"
  OLD_WIDGET_INODE="$(/usr/bin/stat -f %i "$OLD_WIDGET_EXE")"
  {
    printf '41001\t%s\t%s\n' "$OLD_HOST_EXE" "$OLD_HOST_INODE"
    printf '41002\t%s\t%s\n' "$OLD_WIDGET_EXE" "$OLD_WIDGET_INODE"
  } > "$STATE/procs"
  echo "$T/install/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex" > "$STATE/plugins"
}

# run_script ARGS...: runs the script through the test hook; sets STATUS and leaves the output in $OUT.
run_script() {
  set +e
  env NEEDLBAR_INSTALL_TEST_ROOT="$T" NEEDLBAR_BACKUP_DIR="$T/backups" HOME="$T/home" TMPDIR="$T/tmp" \
    bash "$SCRIPT" "$@" >"$OUT" 2>&1 </dev/null
  STATUS=$?
  set -e
}

marker_of_installed() { cat "$T/install/Needlbar.app/Contents/Resources/marker"; }

assert_status() { [[ "$STATUS" -eq "$1" ]] || fail "$2: exit status $STATUS, expected $1"; }
assert_out() { grep -qF -- "$1" "$OUT" || fail "$2: output lacks '$1'"; }
assert_installed_is() { [[ "$(marker_of_installed)" == "$1" ]] || fail "$2: the installed app is '$(marker_of_installed)', expected '$1'"; }
assert_no_staging() { ! ls -d "$T"/install/.needlbar-install.* >/dev/null 2>&1 || fail "$1: a staging folder was left behind"; }
assert_no_scratch() { ! ls -d "$T"/tmp/needlbar-install-candidate.* >/dev/null 2>&1 || fail "$1: a candidate scratch folder was left behind"; }
assert_never_applications() { ! grep -q '/Applications' "$LOG" || fail "$1: a fake tool was called with an /Applications path"; }
# Calls that change the system: nothing of this kind may happen before the candidate is accepted.
assert_nothing_changed() {
  ! grep -Eq '^(kill|lsregister|open|pluginkit -a|ditto -c)' "$LOG" || fail "$1: a changing call was made: $(grep -E '^(kill|lsregister|open|pluginkit -a|ditto -c)' "$LOG" | head -3 | tr '\n' ';')"
  [[ ! -d "$T/backups" ]] || fail "$1: a backup folder was created"
  assert_installed_is old "$1"
  [[ "$(wc -l < "$STATE/procs" | tr -d ' ')" == 2 ]] || fail "$1: the process table changed"
}

# ---- 1. no --yes: prints the plan, changes nothing --------------------------------------------

reset_world
run_script --app "$T/cand/Needlbar.app"
assert_status 0 'no --yes'
assert_out 'add --yes to install' 'no --yes'
assert_out 'plan, nothing is changed' 'no --yes'
assert_out 'version 0.3.18 build 21' 'no --yes'
assert_nothing_changed 'no --yes'
assert_no_staging 'no --yes'
assert_never_applications 'no --yes'

# ---- 2. --dry-run with --yes, from an app and from a ZIP --------------------------------------

reset_world
run_script --app "$T/cand/Needlbar.app" --dry-run --yes
assert_status 0 'dry run'
assert_out 'dry run: nothing was changed' 'dry run'
assert_nothing_changed 'dry run'
assert_no_staging 'dry run'

reset_world
(cd "$T/cand" && /usr/bin/ditto -c -k --keepParent Needlbar.app "$T/cand.zip")
run_script --zip "$T/cand.zip" --dry-run --yes
assert_status 0 'dry run from a ZIP'
assert_out 'dry run: nothing was changed' 'dry run from a ZIP'
assert_nothing_changed 'dry run from a ZIP'
assert_no_scratch 'dry run from a ZIP'
rm -f "$T/cand.zip"

# ---- 3. wrong team ----------------------------------------------------------------------------

reset_world
make_app "$T/cand/Needlbar.app" 0.3.18 new newhost2222 newwidget2222 OTHERTEAM1
run_script --app "$T/cand/Needlbar.app" --yes
[[ "$STATUS" -ne 0 ]] || fail 'wrong team: the script succeeded'
assert_out 'is not signed by team 3BMF4LM6TM' 'wrong team'
assert_nothing_changed 'wrong team'
assert_no_staging 'wrong team'

# ---- 4. CDHash mismatch, and a matching file --------------------------------------------------

reset_world
printf 'CDHASH_HOST=newhost2222\nCDHASH_WIDGET=somethingelse\n' > "$T/work/cdhash.txt"
run_script --app "$T/cand/Needlbar.app" --expect-cdhash-file "$T/work/cdhash.txt" --yes
[[ "$STATUS" -ne 0 ]] || fail 'CDHash mismatch: the script succeeded'
assert_out 'widget CDHash newwidget2222 does not equal the expected somethingelse' 'CDHash mismatch'
assert_nothing_changed 'CDHash mismatch'
assert_no_staging 'CDHash mismatch'

reset_world
printf 'CDHASH_HOST=newhost2222\n' > "$T/work/cdhash.txt"
run_script --app "$T/cand/Needlbar.app" --expect-cdhash-file "$T/work/cdhash.txt" --yes
[[ "$STATUS" -ne 0 ]] || fail 'CDHash file with a missing line: the script succeeded'
assert_out 'needs CDHASH_HOST= and CDHASH_WIDGET= lines' 'CDHash file with a missing line'
assert_nothing_changed 'CDHash file with a missing line'

# ---- 5. a bad signature -----------------------------------------------------------------------

reset_world
: > "$T/cand/Needlbar.app/.fake-bad-signature"
run_script --app "$T/cand/Needlbar.app" --yes
[[ "$STATUS" -ne 0 ]] || fail 'bad signature: the script succeeded'
assert_out 'codesign --verify --deep --strict failed' 'bad signature'
assert_nothing_changed 'bad signature'

# ---- 6. bad backup ZIP ------------------------------------------------------------------------

reset_world
: > "$STATE/bad-zip"
run_script --app "$T/cand/Needlbar.app" --yes
[[ "$STATUS" -ne 0 ]] || fail 'bad backup ZIP: the script succeeded'
assert_out 'the backup ZIP failed its test' 'bad backup ZIP'
assert_installed_is old 'bad backup ZIP'
! grep -q '^kill' "$LOG" || fail 'bad backup ZIP: the host was stopped'
! grep -q '^open' "$LOG" || fail 'bad backup ZIP: something was opened'
[[ "$(wc -l < "$STATE/procs" | tr -d ' ')" == 2 ]] || fail 'bad backup ZIP: the process table changed'
assert_no_staging 'bad backup ZIP'
assert_never_applications 'bad backup ZIP'

# ---- 7. a host that will not stop -------------------------------------------------------------

reset_world
echo 41001 > "$STATE/unkillable"
run_script --app "$T/cand/Needlbar.app" --yes
[[ "$STATUS" -ne 0 ]] || fail 'host that will not stop: the script succeeded'
assert_out 'the host did not stop' 'host that will not stop'
assert_installed_is old 'host that will not stop'
! grep -q '^open' "$LOG" || fail 'host that will not stop: something was opened'
grep -q "^kill -TERM 41001" "$LOG" || fail 'host that will not stop: the host was never asked to stop'
! grep -q '^kill.* 41002' "$LOG" || fail 'host that will not stop: the widget was stopped'
assert_no_staging 'host that will not stop'
[[ -f "$T/install/Needlbar.app/Contents/MacOS/Needlbar" ]] || fail 'host that will not stop: the installed app is gone'
ls "$T"/backups/pre-local.*/Needlbar.app.zip >/dev/null 2>&1 || fail 'host that will not stop: the backup was not written first'

# ---- 8. failure after the move: restored and reopened -----------------------------------------

reset_world
: > "$STATE/fail-pluginkit-a-once"
run_script --app "$T/cand/Needlbar.app" --yes
[[ "$STATUS" -ne 0 ]] || fail 'failure after the move: the script succeeded'
assert_out 'pluginkit -a failed' 'failure after the move'
assert_out 'the previous app is back in place and reopened' 'failure after the move'
assert_installed_is old 'failure after the move'
[[ "$(grep -c '^open' "$LOG")" == 1 ]] || fail 'failure after the move: expected exactly one open (the reopen of the old app)'
grep -q "^open $T/install/Needlbar.app\$" "$LOG" || fail 'failure after the move: the installed app was not reopened'
grep -q "^$(( 51000 + 1 ))${TAB}$OLD_HOST_EXE${TAB}$OLD_HOST_INODE\$" "$STATE/procs" || fail 'failure after the move: no host process maps the restored executable'
assert_no_staging 'failure after the move'
ls "$T"/backups/pre-local.*/Needlbar.app.zip >/dev/null 2>&1 || fail 'failure after the move: the backup is missing'
assert_never_applications 'failure after the move'

# ---- 9. Ctrl-C after the move -----------------------------------------------------------------

reset_world
: > "$STATE/hang-open-once"
set -m
env NEEDLBAR_INSTALL_TEST_ROOT="$T" NEEDLBAR_BACKUP_DIR="$T/backups" HOME="$T/home" TMPDIR="$T/tmp" \
  bash "$SCRIPT" --app "$T/cand/Needlbar.app" --yes >"$OUT" 2>&1 </dev/null &
script_pid=$!
set +m
waited=0
until [[ -e "$STATE/open-hanging" ]]; do
  sleep 0.1
  waited=$((waited + 1))
  [[ $waited -lt 200 ]] || { kill -KILL -- "-$script_pid" 2>/dev/null || true; fail 'Ctrl-C: the script never reached the open step'; }
done
[[ "$(marker_of_installed)" == new ]] || fail 'Ctrl-C: the new app was not in place when the interrupt was sent'
kill -INT -- "-$script_pid" 2>/dev/null || kill -INT "$script_pid"
set +e
wait "$script_pid"
STATUS=$?
set -e
assert_status 130 'Ctrl-C after the move'
assert_installed_is old 'Ctrl-C after the move'
assert_out 'the previous app is back in place and reopened' 'Ctrl-C after the move'
[[ "$(grep -c '^open' "$LOG")" == 2 ]] || fail 'Ctrl-C after the move: expected the hung open and the reopen of the old app'
grep -q "${TAB}$OLD_HOST_EXE${TAB}$OLD_HOST_INODE\$" "$STATE/procs" || fail 'Ctrl-C after the move: no host process maps the restored executable'
assert_no_staging 'Ctrl-C after the move'
assert_never_applications 'Ctrl-C after the move'

# ---- 10. success, from an app, with a matching CDHash file ------------------------------------

reset_world
: > "$STATE/spawn-widget"
printf 'CDHASH_HOST=newhost2222\nCDHASH_WIDGET=newwidget2222\n' > "$T/work/cdhash.txt"
run_script --app "$T/cand/Needlbar.app" --expect-cdhash-file "$T/work/cdhash.txt" --backup-label v0318 --yes
assert_status 0 'success'
assert_installed_is new 'success'
assert_out 'CDHashes equal' 'success'
assert_out 'old CDHash: host oldhost1111 widget oldwidget1111' 'success'
assert_out 'new CDHash: host newhost2222 widget newwidget2222' 'success'
assert_out 'exactly one widget plug-in is registered' 'success'
backup_zip="$(ls "$T"/backups/pre-v0318.*/Needlbar.app.zip)"
assert_out "backup: $backup_zip" 'success'
/usr/bin/unzip -tq "$backup_zip" >/dev/null || fail 'success: the backup ZIP does not test clean'
grep -q "^kill -TERM 41001\$" "$LOG" || fail 'success: the old host was not stopped by PID'
grep -q "^kill -TERM 41002\$" "$LOG" || fail 'success: the old widget process was not stopped by PID'
[[ "$(grep -c '^kill' "$LOG")" == 2 ]] || fail 'success: more processes were stopped than the old host and widget'
grep -q "^lsregister -f $T/install/Needlbar.app\$" "$LOG" || fail 'success: the installed app was not registered'
grep -q "^lsregister -u .*/old/Needlbar.app\$" "$LOG" || fail 'success: the old copy was not unregistered'
grep -q "^lsregister -u .*/new/Needlbar.app\$" "$LOG" || fail 'success: the staged copy was not unregistered'
grep -q "^pluginkit -a $T/install/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex\$" "$LOG" || fail 'success: the widget was not registered'
[[ "$(grep -c '^open' "$LOG")" == 1 ]] || fail 'success: the app was opened more than once'
new_host_inode="$(/usr/bin/stat -f %i "$T/install/Needlbar.app/Contents/MacOS/Needlbar")"
[[ "$new_host_inode" != "$OLD_HOST_INODE" ]] || fail 'success: the installed host still has the old inode'
grep -q "${TAB}$T/install/Needlbar.app/Contents/MacOS/Needlbar${TAB}$new_host_inode\$" "$STATE/procs" || fail 'success: no host process maps the installed executable'
assert_no_staging 'success'
[[ -d "$T/install/Needlbar.app" ]] || fail 'success: the installed app is missing'
install_entries="$(find "$T/install" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ')"
[[ "$install_entries" == 1 ]] || fail 'success: the install folder holds more than the app'
assert_never_applications 'success'

# ---- 11. success from a ZIP, with the widget process not started yet --------------------------

reset_world
(cd "$T/cand" && /usr/bin/ditto -c -k --keepParent Needlbar.app "$T/cand.zip")
run_script --zip "$T/cand.zip" --yes
assert_status 0 'success from a ZIP'
assert_installed_is new 'success from a ZIP'
assert_out 'note: no widget process is running yet' 'success from a ZIP'
assert_no_staging 'success from a ZIP'
assert_no_scratch 'success from a ZIP'
rm -f "$T/cand.zip"

# ---- 12. a candidate from dist/ gets the clean-dist reminder, and dist/ is left alone ---------

reset_world
mkdir -p "$T/work/dist"
cp -R "$T/cand/Needlbar.app" "$T/work/dist/Needlbar.app"
run_script --app "$T/work/dist/Needlbar.app" --dry-run
assert_status 0 'dist candidate'
assert_out 'make clean-dist' 'dist candidate'
[[ -f "$T/work/dist/Needlbar.app/Contents/Resources/marker" ]] || fail 'dist candidate: dist/ was touched'

# ---- 13. the test hook refuses /Applications --------------------------------------------------

reset_world
set +e
env NEEDLBAR_INSTALL_TEST_ROOT=/Applications NEEDLBAR_BACKUP_DIR="$T/backups" HOME="$T/home" TMPDIR="$T/tmp" \
  bash "$SCRIPT" --app "$T/cand/Needlbar.app" --dry-run >"$OUT" 2>&1 </dev/null
STATUS=$?
set -e
[[ "$STATUS" -ne 0 ]] || fail 'the script accepted /Applications as a test root'
assert_out 'refusing test root /Applications' 'test root /Applications'
ln -s /Applications "$T/work/apps-link"
set +e
env NEEDLBAR_INSTALL_TEST_ROOT="$T/work/apps-link" NEEDLBAR_BACKUP_DIR="$T/backups" HOME="$T/home" TMPDIR="$T/tmp" \
  bash "$SCRIPT" --app "$T/cand/Needlbar.app" --dry-run >"$OUT" 2>&1 </dev/null
STATUS=$?
set -e
[[ "$STATUS" -ne 0 ]] || fail 'the script accepted a symlink to /Applications as a test root'
assert_out 'refusing test root /Applications' 'test root symlink to /Applications'
[[ ! -s "$LOG" ]] || fail 'a fake tool ran for a refused test root'
mkdir -p "$T/work/no-bin"
set +e
env NEEDLBAR_INSTALL_TEST_ROOT="$T/work/no-bin" NEEDLBAR_BACKUP_DIR="$T/backups" HOME="$T/home" TMPDIR="$T/tmp" \
  bash "$SCRIPT" --app "$T/cand/Needlbar.app" --dry-run >"$OUT" 2>&1 </dev/null
STATUS=$?
set -e
[[ "$STATUS" -ne 0 ]] || fail 'the script accepted a test root without fake tools'
assert_out 'no bin/ with fake tools' 'test root without bin'

# ---- 14. argument errors ----------------------------------------------------------------------

reset_world
run_script --yes
assert_status 2 'no candidate'
run_script --app "$T/cand/Needlbar.app" --zip "$T/cand.zip" --yes
assert_status 2 'both --app and --zip'
run_script --app "$T/cand/Needlbar.app" --bogus
assert_status 2 'unknown argument'
run_script --app "$T/cand/Needlbar.app" --backup-label 'a/b' --yes
assert_status 1 'bad backup label'
assert_nothing_changed 'argument errors'

echo 'install-local tests passed'
