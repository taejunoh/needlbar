#!/usr/bin/env bash
# Install a Needlbar build you already have over /Applications/Needlbar.app.
# This is docs/RELEASING.md step 6. It builds nothing: use `make package` for a local build, or
# download the public ZIP.
#
# Usage:
#   scripts/install-local.sh --app PATH | --zip PATH [--expect-cdhash-file FILE]
#                            [--backup-label TEXT] [--dry-run] --yes
#
#   --app PATH               a Needlbar.app directory
#   --zip PATH               a ZIP that holds Needlbar.app
#   --expect-cdhash-file F   lines CDHASH_HOST=... and CDHASH_WIDGET=... (verify-bundle.sh output);
#                            the candidate's CDHashes must equal them
#   --backup-label TEXT      names the backup folder pre-TEXT.XXXXXX (default: local)
#   --dry-run                check the candidate and print the plan; change nothing
#   --yes                    do it. Without --yes the script behaves like --dry-run.
#
# Environment:
#   NEEDLBAR_BACKUP_DIR      where backups go (default: ../needlbar-runtime/backups beside the
#                            primary checkout, found with `git rev-parse --git-common-dir`)
#
# Test hook (used only by scripts/tests/install-local-tests.sh):
#   NEEDLBAR_INSTALL_TEST_ROOT=DIR   installs into DIR/install and takes every system tool
#                                    (codesign ditto lsregister pluginkit open pgrep kill lsof mv)
#                                    from DIR/bin, with short waits. A DIR that is, or is inside,
#                                    /Applications is refused.
#
# Steps: check the candidate, stage a copy, back up the installed app, stop the host by PID, move
# the old app aside, put the new one in place, verify, register, restart the widget, open the app,
# and confirm. Any failure after the old app was moved (and Ctrl-C) puts the old app back and
# reopens it. The staging folder and the old copy are deleted only after success.
#
# It never touches dist/ beyond reading from it, and it matches processes by full executable path,
# never by name. Run `make clean-dist` afterwards when the candidate came from dist/.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

TEAM_ID=3BMF4LM6TM
HOST_ID=com.taejunoh.needlbar
WIDGET_ID=com.taejunoh.needlbar.widget
GROUP_ID="$TEAM_ID.com.taejunoh.needlbar"
APP_NAME=Needlbar.app

say() { printf 'install-local: %s\n' "$*"; }
warn() { printf 'install-local: warning: %s\n' "$*" >&2; }
fail() { printf 'install-local: %s\n' "$*" >&2; exit 1; }
usage_error() { printf 'install-local: %s\n' "$*" >&2; usage >&2; exit 2; }

usage() {
  cat <<'USAGE'
usage: scripts/install-local.sh --app PATH | --zip PATH [--expect-cdhash-file FILE]
                                [--backup-label TEXT] [--dry-run] --yes
Without --yes it prints what it would do and changes nothing. See the header of the script.
USAGE
}

# ---- arguments -------------------------------------------------------------------------------

APP_ARG=''
ZIP_ARG=''
CDHASH_FILE=''
LABEL=local
DRY_RUN=0
YES=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --app) [[ $# -ge 2 ]] || usage_error '--app needs a path'; APP_ARG="$2"; shift 2 ;;
    --zip) [[ $# -ge 2 ]] || usage_error '--zip needs a path'; ZIP_ARG="$2"; shift 2 ;;
    --expect-cdhash-file) [[ $# -ge 2 ]] || usage_error '--expect-cdhash-file needs a path'; CDHASH_FILE="$2"; shift 2 ;;
    --backup-label) [[ $# -ge 2 ]] || usage_error '--backup-label needs text'; LABEL="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --yes) YES=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) usage_error "unknown argument: $1" ;;
  esac
done
if [[ -n "$APP_ARG" && -n "$ZIP_ARG" ]]; then usage_error 'give --app or --zip, not both'; fi
if [[ -z "$APP_ARG" && -z "$ZIP_ARG" ]]; then usage_error 'give --app PATH or --zip PATH'; fi
if [[ ! "$LABEL" =~ ^[A-Za-z0-9._-]+$ ]]; then fail "--backup-label may hold only letters, digits, dot, dash and underscore: $LABEL"; fi
if [[ -n "$CDHASH_FILE" && ! -f "$CDHASH_FILE" ]]; then fail "CDHash file not found: $CDHASH_FILE"; fi
if [[ -n "$APP_ARG" && ! -d "$APP_ARG" ]]; then fail "app not found: $APP_ARG"; fi
if [[ -n "$ZIP_ARG" && ! -f "$ZIP_ARG" ]]; then fail "ZIP not found: $ZIP_ARG"; fi

# ---- environment: production or test hook ----------------------------------------------------

PRODUCTION_ROOT=/Applications
TEST_ROOT="${NEEDLBAR_INSTALL_TEST_ROOT:-}"
if [[ -n "$TEST_ROOT" ]]; then
  [[ -d "$TEST_ROOT" ]] || fail "test root is not a directory: $TEST_ROOT"
  TEST_ROOT="$(cd "$TEST_ROOT" && pwd -P)"
  case "$TEST_ROOT" in
    /|/Applications|/Applications/*|/System/Volumes/Data/Applications|/System/Volumes/Data/Applications/*|/System|/System/*|/Library|/Library/*|/usr|/usr/*|/bin|/sbin)
      fail "refusing test root $TEST_ROOT: it is or contains a system location, /Applications included" ;;
  esac
  [[ -d "$TEST_ROOT/bin" ]] || fail "test root has no bin/ with fake tools: $TEST_ROOT/bin"
  INSTALL_ROOT="$TEST_ROOT/install"
  mkdir -p "$INSTALL_ROOT"
  TOOLS="$TEST_ROOT/bin"
  for tool in codesign ditto lsregister pluginkit open pgrep kill lsof mv; do
    [[ -x "$TOOLS/$tool" ]] || fail "test root lacks the fake tool: $TOOLS/$tool"
  done
  CODESIGN="$TOOLS/codesign"; DITTO="$TOOLS/ditto"; LSREGISTER="$TOOLS/lsregister"
  PLUGINKIT="$TOOLS/pluginkit"; OPEN="$TOOLS/open"; PGREP="$TOOLS/pgrep"; KILL="$TOOLS/kill"; LSOF="$TOOLS/lsof"; MV="$TOOLS/mv"
  STOP_WAIT=2; CONFIRM_WAIT=4; POLL=0.1; PER_SECOND=10
else
  [[ "$(uname -s)" == Darwin ]] || fail 'this script installs a macOS app and runs only on macOS'
  INSTALL_ROOT="$PRODUCTION_ROOT"
  CODESIGN=/usr/bin/codesign; DITTO=/usr/bin/ditto
  LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
  PLUGINKIT=/usr/bin/pluginkit; OPEN=/usr/bin/open; PGREP=/usr/bin/pgrep; KILL=/bin/kill; LSOF=/usr/sbin/lsof; MV=/bin/mv
  STOP_WAIT=20; CONFIRM_WAIT=60; POLL=0.5; PER_SECOND=2
  for tool in "$CODESIGN" "$DITTO" "$LSREGISTER" "$PLUGINKIT" "$OPEN" "$PGREP" "$KILL" "$LSOF" "$MV"; do
    [[ -x "$tool" ]] || fail "required tool not found: $tool"
  done
fi
UNZIP=/usr/bin/unzip
STAT=/usr/bin/stat
PLISTBUDDY=/usr/libexec/PlistBuddy
for tool in "$UNZIP" "$STAT" "$PLISTBUDDY"; do
  [[ -x "$tool" ]] || fail "required tool not found: $tool"
done

INSTALLED="$INSTALL_ROOT/$APP_NAME"
INSTALLED_HOST_EXE="$INSTALLED/Contents/MacOS/Needlbar"
INSTALLED_WIDGET="$INSTALLED/Contents/PlugIns/NeedlbarWidgetExtension.appex"
INSTALLED_WIDGET_EXE="$INSTALLED_WIDGET/Contents/MacOS/NeedlbarWidgetExtension"

# Backups: beside the primary checkout, which holds the repository's .git directory.
if [[ -n "${NEEDLBAR_BACKUP_DIR:-}" ]]; then
  BACKUP_DIR="$NEEDLBAR_BACKUP_DIR"
else
  git_common=''
  git_common="$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null)" ||
    fail 'cannot find the primary checkout; set NEEDLBAR_BACKUP_DIR'
  git_common="$(cd "$ROOT" && cd "$git_common" && pwd -P)"
  primary="$(dirname "$git_common")"
  BACKUP_DIR="$(dirname "$primary")/needlbar-runtime/backups"
fi
case "$BACKUP_DIR" in
  /*) ;;
  *) fail "the backup folder must be an absolute path: $BACKUP_DIR" ;;
esac

# ---- helpers ---------------------------------------------------------------------------------

plist_value() { "$PLISTBUDDY" -c "Print :$2" "$1" 2>/dev/null; }

cdhash_of() {
  local out
  out="$("$CODESIGN" -dvvv "$1" 2>&1)" || return 1
  sed -n 's/^CDHash=//p' <<<"$out" | head -n 1
}

# A pattern that matches a process whose command line is this executable, with or without arguments.
exe_pattern() {
  local escaped
  escaped="$(printf '%s' "$1" | sed 's#[][\\.*^$+?(){}|]#\\&#g')"
  printf '^%s( |$)' "$escaped"
}

pids_of() {
  "$PGREP" -u "$(id -u)" -f "$(exe_pattern "$1")" 2>/dev/null || true
}

# True when process $1 maps the file whose inode is $2.
maps_inode() {
  local pid="$1" inode="$2" out
  out="$("$LSOF" -nP -a -p "$pid" -d txt -Fi 2>/dev/null)" || true
  grep -qx "i$inode" <<<"$out"
}

inode_of() { "$STAT" -f %i "$1"; }

# Send TERM to every process running this executable and wait for them to go. Returns 1 if one stays.
stop_procs() {
  local exe="$1" pids pid n
  pids="$(pids_of "$exe")"
  [[ -n "$pids" ]] || return 0
  for pid in $pids; do "$KILL" -TERM "$pid" 2>/dev/null || true; done
  n=$((STOP_WAIT * PER_SECOND))
  while [[ $n -gt 0 ]]; do
    [[ -z "$(pids_of "$exe")" ]] && return 0
    sleep "$POLL"
    n=$((n - 1))
  done
  [[ -z "$(pids_of "$exe")" ]]
}

# Stop widget extension processes that do not map the installed executable (the old build).
stop_stale_widgets() {
  local inode pids pid stale=''
  [[ -x "$INSTALLED_WIDGET_EXE" ]] || return 0
  inode="$(inode_of "$INSTALLED_WIDGET_EXE")"
  pids="$(pids_of "$INSTALLED_WIDGET_EXE")"
  for pid in $pids; do
    if ! maps_inode "$pid" "$inode"; then
      say "stopping the old widget process $pid"
      "$KILL" -TERM "$pid" 2>/dev/null || true
      stale="$stale $pid"
    fi
  done
  [[ -n "$stale" ]] || return 0
  local n=$((STOP_WAIT * PER_SECOND))
  while [[ $n -gt 0 ]]; do
    local alive=''
    for pid in $stale; do
      if grep -qx "$pid" <<<"$(pids_of "$INSTALLED_WIDGET_EXE")"; then alive=1; fi
    done
    [[ -z "$alive" ]] && return 0
    sleep "$POLL"
    n=$((n - 1))
  done
  return 1
}

# Checks one app bundle and prints what it found. Sets CHECK_VERSION, CHECK_BUILD, CHECK_HOST_CDHASH
# and CHECK_WIDGET_CDHASH. Exits through fail on the first problem.
check_app() {
  local app="$1" widget info bundle id appex_count ents
  widget="$app/Contents/PlugIns/NeedlbarWidgetExtension.appex"
  [[ -f "$app/Contents/Info.plist" ]] || fail "not a Needlbar app (no Info.plist): $app"
  [[ -x "$app/Contents/MacOS/Needlbar" ]] || fail "the host executable is missing: $app"
  [[ -d "$widget" ]] || fail "the widget extension is missing: $widget"
  appex_count="$(find "$app/Contents/PlugIns" -maxdepth 1 -name '*.appex' | wc -l | tr -d '[:space:]')"
  [[ "$appex_count" == 1 ]] || fail "expected exactly one widget extension, found $appex_count"
  [[ -x "$widget/Contents/MacOS/NeedlbarWidgetExtension" ]] || fail "the widget executable is missing: $widget"

  "$CODESIGN" --verify --deep --strict "$app" >/dev/null 2>&1 || fail "codesign --verify --deep --strict failed: $app"
  say "ok: signature verifies"

  id="$(plist_value "$app/Contents/Info.plist" CFBundleIdentifier)" || id=''
  [[ "$id" == "$HOST_ID" ]] || fail "host bundle id is '$id', expected $HOST_ID"
  id="$(plist_value "$widget/Contents/Info.plist" CFBundleIdentifier)" || id=''
  [[ "$id" == "$WIDGET_ID" ]] || fail "widget bundle id is '$id', expected $WIDGET_ID"
  say "ok: bundle ids $HOST_ID and $WIDGET_ID"

  for bundle in "$app" "$widget"; do
    info="$("$CODESIGN" -dvvv "$bundle" 2>&1)" || fail "codesign -dvvv failed: $bundle"
    grep -qx "TeamIdentifier=$TEAM_ID" <<<"$info" || fail "$bundle is not signed by team $TEAM_ID"
    grep -q '^Authority=Developer ID Application: ' <<<"$info" || fail "$bundle has no Developer ID Application signature"
    ents="$("$CODESIGN" -d --entitlements :- "$bundle" 2>/dev/null)" || ents=''
    grep -qF "<string>$GROUP_ID</string>" <<<"$ents" || fail "$bundle lacks the App Group $GROUP_ID"
  done
  say "ok: Developer ID team $TEAM_ID, App Group $GROUP_ID on the host and the widget"

  CHECK_VERSION="$(plist_value "$app/Contents/Info.plist" CFBundleShortVersionString)" || CHECK_VERSION='?'
  CHECK_BUILD="$(plist_value "$app/Contents/Info.plist" CFBundleVersion)" || CHECK_BUILD='?'
  CHECK_HOST_CDHASH="$(cdhash_of "$app")" || CHECK_HOST_CDHASH=''
  CHECK_WIDGET_CDHASH="$(cdhash_of "$widget")" || CHECK_WIDGET_CDHASH=''
  [[ -n "$CHECK_HOST_CDHASH" && -n "$CHECK_WIDGET_CDHASH" ]] || fail "could not read the CDHashes of $app"
  say "ok: version $CHECK_VERSION build $CHECK_BUILD, CDHash host $CHECK_HOST_CDHASH widget $CHECK_WIDGET_CDHASH"
}

compare_cdhash_file() {
  local want_host want_widget
  want_host="$(sed -n 's/^CDHASH_HOST=//p' "$CDHASH_FILE" | head -n 1)"
  want_widget="$(sed -n 's/^CDHASH_WIDGET=//p' "$CDHASH_FILE" | head -n 1)"
  [[ -n "$want_host" && -n "$want_widget" ]] || fail "$CDHASH_FILE needs CDHASH_HOST= and CDHASH_WIDGET= lines"
  [[ "$CHECK_HOST_CDHASH" == "$want_host" ]] || fail "host CDHash $CHECK_HOST_CDHASH does not equal the expected $want_host"
  [[ "$CHECK_WIDGET_CDHASH" == "$want_widget" ]] || fail "widget CDHash $CHECK_WIDGET_CDHASH does not equal the expected $want_widget"
  say "ok: CDHashes equal $CDHASH_FILE"
}

# ---- state for the rollback ------------------------------------------------------------------

SCRATCH=''        # a temporary folder for an extracted --zip, removed on every exit
STAGE=''          # the staging folder inside the install root
BK=''             # this run's backup folder
STOPPED=0         # set before the first TERM is sent to the host, so a failure reopens the app
SWAP_STARTED=0    # set before the first mv; the rollback reads the file system, not later flags
ROLLBACK_FAILED=0
RECOVERY_PRINTED=0
SUCCEEDED=0
FROM_DIST=0

reopen_installed() {
  "$LSREGISTER" -f "$INSTALLED" >/dev/null 2>&1 || warn 'lsregister -f failed while restoring'
  "$PLUGINKIT" -a "$INSTALLED_WIDGET" >/dev/null 2>&1 || warn 'pluginkit -a failed while restoring'
  stop_stale_widgets || warn 'a widget process did not stop while restoring'
  "$OPEN" "$INSTALLED" >/dev/null 2>&1 || warn "could not open $INSTALLED; open it by hand"
}

print_recovery() {
  [[ $RECOVERY_PRINTED -eq 0 ]] || return 0
  RECOVERY_PRINTED=1
  printf 'install-local: %s\n' "$1" >&2
  printf '  old app: %s\n  backup zip: %s\n  restore by hand: stop Needlbar, move the old app to %s, then open it.\n' \
    "$STAGE/old/$APP_NAME" "${BK:+$BK/Needlbar.app.zip}" "$INSTALLED" >&2
}

# Puts the old app back. What was moved is read from the file system: a signal can arrive between a
# mv and the next statement, so no variable set after a mv can be trusted.
#   $STAGE/old/Needlbar.app exists  -> the old app was moved aside
#   ... and $INSTALLED exists       -> the new app is in place and goes to $STAGE/rejected first
rollback() {
  if [[ $SWAP_STARTED -eq 1 ]]; then say 'restoring the previous app'; else say 'reopening the app'; fi
  if [[ $SWAP_STARTED -eq 1 && -n "$STAGE" ]]; then
    if [[ -d "$STAGE/old/$APP_NAME" && -e "$INSTALLED" ]]; then
      stop_procs "$INSTALLED_HOST_EXE" || warn 'the new host did not stop'
      stop_procs "$INSTALLED_WIDGET_EXE" || warn 'a new widget process did not stop'
      mkdir -p "$STAGE/rejected"
      if "$MV" "$INSTALLED" "$STAGE/rejected/$APP_NAME"; then
        "$LSREGISTER" -u "$STAGE/rejected/$APP_NAME" >/dev/null 2>&1 || true
      else
        ROLLBACK_FAILED=1
      fi
    fi
    if [[ -d "$STAGE/old/$APP_NAME" && $ROLLBACK_FAILED -eq 0 ]]; then
      "$MV" "$STAGE/old/$APP_NAME" "$INSTALLED" || ROLLBACK_FAILED=1
    fi
  fi
  if [[ $ROLLBACK_FAILED -eq 1 ]]; then
    print_recovery 'the old app could not be put back.'
    return 0
  fi
  reopen_installed
  if [[ $SWAP_STARTED -eq 1 ]]; then say 'the previous app is back in place and reopened'; else say 'the app was reopened'; fi
}

on_exit() {
  local status=$?
  trap '' INT TERM HUP
  set +e
  if [[ $SUCCEEDED -ne 1 && ( $STOPPED -eq 1 || $SWAP_STARTED -eq 1 ) ]]; then
    rollback
  fi
  if [[ -n "$SCRATCH" ]]; then rm -rf -- "$SCRATCH"; fi
  if [[ -n "$STAGE" ]]; then
    # Never delete the staging folder while it holds the old app, unless the install succeeded.
    if [[ $SUCCEEDED -ne 1 && ( $ROLLBACK_FAILED -eq 1 || -e "$STAGE/old/$APP_NAME" ) ]]; then
      print_recovery 'the old app is still in the staging folder.'
      printf 'install-local: left %s in place for recovery\n' "$STAGE" >&2
    else
      "$LSREGISTER" -u "$STAGE/new/$APP_NAME" >/dev/null 2>&1
      "$LSREGISTER" -u "$STAGE/old/$APP_NAME" >/dev/null 2>&1
      rm -rf -- "$STAGE"
    fi
  fi
  if [[ $FROM_DIST -eq 1 ]]; then
    say 'the candidate came from dist/: run "make clean-dist" (it unregisters dist/Needlbar.app and deletes dist/)'
  fi
  if [[ $status -ne 0 && $SUCCEEDED -ne 1 ]]; then
    say "failed (exit $status)"
  fi
  exit "$status"
}
trap on_exit EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

# ---- 1. the candidate ------------------------------------------------------------------------

SOURCE="${APP_ARG:-$ZIP_ARG}"
SOURCE="$(cd "$(dirname "$SOURCE")" && pwd -P)/$(basename "$SOURCE")"
case "$SOURCE" in
  */dist/*) FROM_DIST=1 ;;
esac
case "$SOURCE" in
  "$INSTALL_ROOT"/*) fail "the candidate is inside the install folder: $SOURCE" ;;
esac

if [[ -n "$ZIP_ARG" ]]; then
  SCRATCH="$(mktemp -d "${TMPDIR:-/tmp}/needlbar-install-candidate.XXXXXX")"
  say "extracting $SOURCE"
  "$DITTO" -x -k "$SOURCE" "$SCRATCH" || fail "could not extract $SOURCE"
  [[ -d "$SCRATCH/$APP_NAME" ]] || fail "the ZIP does not hold $APP_NAME at its top level"
  CANDIDATE="$SCRATCH/$APP_NAME"
else
  CANDIDATE="$SOURCE"
fi

say "candidate: $SOURCE"
check_app "$CANDIDATE"
CAND_VERSION="$CHECK_VERSION"; CAND_BUILD="$CHECK_BUILD"
CAND_HOST_CDHASH="$CHECK_HOST_CDHASH"; CAND_WIDGET_CDHASH="$CHECK_WIDGET_CDHASH"
if [[ -n "$CDHASH_FILE" ]]; then compare_cdhash_file; fi

# ---- 2. what is installed --------------------------------------------------------------------

[[ -d "$INSTALLED" ]] || fail "nothing is installed at $INSTALLED; this script replaces an installed app (copy the app there by hand for a first install)"
[[ -w "$INSTALL_ROOT" ]] || fail "$INSTALL_ROOT is not writable by this user"
OLD_VERSION="$(plist_value "$INSTALLED/Contents/Info.plist" CFBundleShortVersionString)" || OLD_VERSION='?'
OLD_BUILD="$(plist_value "$INSTALLED/Contents/Info.plist" CFBundleVersion)" || OLD_BUILD='?'
OLD_HOST_CDHASH="$(cdhash_of "$INSTALLED")" || OLD_HOST_CDHASH='unreadable'
OLD_WIDGET_CDHASH="$(cdhash_of "$INSTALLED_WIDGET")" || OLD_WIDGET_CDHASH='unreadable'
HOST_PIDS="$(pids_of "$INSTALLED_HOST_EXE")"
say "installed: $INSTALLED version $OLD_VERSION build $OLD_BUILD, CDHash host $OLD_HOST_CDHASH widget $OLD_WIDGET_CDHASH"
if [[ -n "$HOST_PIDS" ]]; then say "the host is running as PID $(tr '\n' ' ' <<<"$HOST_PIDS" | sed 's/ $//')"; else say 'the host is not running'; fi

BACKUP_PLAN="$BACKUP_DIR/pre-$LABEL.XXXXXX/Needlbar.app.zip"
if [[ $DRY_RUN -eq 1 || $YES -ne 1 ]]; then
  cat <<PLAN
install-local: plan, nothing is changed:
  1. copy the candidate into a staging folder inside $INSTALL_ROOT and verify the copy
  2. back up $INSTALLED to $BACKUP_PLAN and test the ZIP
  3. stop the host by PID and wait for it to exit
  4. move the old app into the staging folder, put the new app at $INSTALLED, verify its signature
  5. lsregister -u the staged and old copies, lsregister -f the installed app, pluginkit -a the widget
  6. stop an old widget process by PID, open the app
  7. within ${CONFIRM_WAIT}s confirm that the host and widget processes map the installed executables
     and that exactly one widget plug-in is registered
  8. delete the staging folder and the old copy
  any failure after step 4, or Ctrl-C, restores the old app and reopens it
PLAN
  if [[ $DRY_RUN -eq 1 ]]; then
    say 'dry run: nothing was changed'
  else
    say 'nothing was changed: add --yes to install'
  fi
  exit 0
fi

# ---- 3. stage a copy -------------------------------------------------------------------------

STAGE="$(mktemp -d "$INSTALL_ROOT/.needlbar-install.XXXXXX")"
mkdir -p "$STAGE/new" "$STAGE/old"
say "staging in $STAGE"
"$DITTO" "$CANDIDATE" "$STAGE/new/$APP_NAME" || fail 'could not copy the candidate into the staging folder'
check_app "$STAGE/new/$APP_NAME"
[[ "$CHECK_HOST_CDHASH" == "$CAND_HOST_CDHASH" && "$CHECK_WIDGET_CDHASH" == "$CAND_WIDGET_CDHASH" ]] ||
  fail 'the staged copy has different CDHashes from the candidate'

# ---- 4. back up the installed app ------------------------------------------------------------

mkdir -p "$BACKUP_DIR"
BK="$(mktemp -d "$BACKUP_DIR/pre-$LABEL.XXXXXX")"
say "backing up to $BK/Needlbar.app.zip"
"$DITTO" -c -k --sequesterRsrc --keepParent "$INSTALLED" "$BK/Needlbar.app.zip" || fail 'the backup could not be written'
"$UNZIP" -tq "$BK/Needlbar.app.zip" >/dev/null 2>&1 || fail "the backup ZIP failed its test: $BK/Needlbar.app.zip"
zip_listing="$("$UNZIP" -l "$BK/Needlbar.app.zip" 2>/dev/null)" || zip_listing=''
grep -q 'Needlbar.app/Contents/MacOS/Needlbar$' <<<"$zip_listing" ||
  fail "the backup ZIP does not hold the host executable: $BK/Needlbar.app.zip"
say 'ok: backup written and tested'

# ---- 5. stop the host, swap ------------------------------------------------------------------

if [[ -n "$(pids_of "$INSTALLED_HOST_EXE")" ]]; then
  say 'stopping the host'
  STOPPED=1   # before the first TERM: a signal or a late exit during the wait must reopen the app
  if ! stop_procs "$INSTALLED_HOST_EXE"; then
    fail "the host did not stop within ${STOP_WAIT}s; the installed app was not changed"
  fi
fi

say 'moving the old app aside and putting the new one in place'
SWAP_STARTED=1   # before the first mv; the rollback looks at the file system from here on
"$MV" "$INSTALLED" "$STAGE/old/$APP_NAME" || fail 'could not move the old app aside'
"$MV" "$STAGE/new/$APP_NAME" "$INSTALLED" || fail 'could not move the new app into place'

"$CODESIGN" --verify --deep --strict "$INSTALLED" >/dev/null 2>&1 || fail "the installed app fails codesign --verify --deep --strict"
NEW_HOST_CDHASH="$(cdhash_of "$INSTALLED")" || NEW_HOST_CDHASH=''
NEW_WIDGET_CDHASH="$(cdhash_of "$INSTALLED_WIDGET")" || NEW_WIDGET_CDHASH=''
[[ "$NEW_HOST_CDHASH" == "$CAND_HOST_CDHASH" && "$NEW_WIDGET_CDHASH" == "$CAND_WIDGET_CDHASH" ]] ||
  fail 'the installed app has different CDHashes from the candidate'
say 'ok: installed signature verifies'

# ---- 6. register, restart the widget, open ---------------------------------------------------

"$LSREGISTER" -u "$STAGE/new/$APP_NAME" >/dev/null 2>&1 || warn 'lsregister -u failed for the staged copy'
"$LSREGISTER" -u "$STAGE/old/$APP_NAME" >/dev/null 2>&1 || warn 'lsregister -u failed for the old copy'
"$LSREGISTER" -f "$INSTALLED" || fail 'lsregister -f failed'
"$PLUGINKIT" -a "$INSTALLED_WIDGET" || fail 'pluginkit -a failed'
stop_stale_widgets || fail 'the old widget process did not stop'
say 'opening the app'
"$OPEN" "$INSTALLED" || fail "could not open $INSTALLED"

# ---- 7. confirm ------------------------------------------------------------------------------

confirm_installed() {
  local host_inode widget_inode n pid ok_host ok_widget widget_pids host_pids plugin_lines
  host_inode="$(inode_of "$INSTALLED_HOST_EXE")"
  widget_inode="$(inode_of "$INSTALLED_WIDGET_EXE")"
  n=$((CONFIRM_WAIT * PER_SECOND))
  while :; do
    ok_host=0; ok_widget=1
    host_pids="$(pids_of "$INSTALLED_HOST_EXE")"
    if [[ -n "$host_pids" ]]; then
      ok_host=1
      for pid in $host_pids; do maps_inode "$pid" "$host_inode" || ok_host=0; done
    fi
    widget_pids="$(pids_of "$INSTALLED_WIDGET_EXE")"
    for pid in $widget_pids; do maps_inode "$pid" "$widget_inode" || ok_widget=0; done
    plugin_lines="$("$PLUGINKIT" -m -v -i "$WIDGET_ID" 2>/dev/null | grep -F "$WIDGET_ID" || true)"
    if [[ $ok_host -eq 1 && $ok_widget -eq 1 ]] &&
       [[ -n "$plugin_lines" && "$(wc -l <<<"$plugin_lines" | tr -d '[:space:]')" == 1 ]] &&
       grep -qF "$INSTALLED_WIDGET" <<<"$plugin_lines"; then
      say "ok: the host maps the installed executable (PID $(tr '\n' ' ' <<<"$host_pids" | sed 's/ $//'))"
      if [[ -n "$widget_pids" ]]; then
        say "ok: the widget maps the installed executable (PID $(tr '\n' ' ' <<<"$widget_pids" | sed 's/ $//'))"
      else
        say 'note: no widget process is running yet; it starts when the widget is shown'
      fi
      say "ok: exactly one widget plug-in is registered, at $INSTALLED_WIDGET"
      return 0
    fi
    n=$((n - 1))
    if [[ $n -le 0 ]]; then
      [[ $ok_host -eq 1 ]] || warn 'the host is not running from the installed executable'
      [[ $ok_widget -eq 1 ]] || warn 'a widget process still maps an older executable'
      warn "plug-in registry: ${plugin_lines:-none listed}"
      return 1
    fi
    sleep "$POLL"
  done
}
confirm_installed || fail "the install could not be confirmed within ${CONFIRM_WAIT}s"

# ---- 8. done ---------------------------------------------------------------------------------

# From here a signal must not undo a confirmed install: ignore them, then record the success.
trap '' INT TERM HUP
SUCCEEDED=1
say "installed: version $CAND_VERSION build $CAND_BUILD at $INSTALLED"
say "old CDHash: host $OLD_HOST_CDHASH widget $OLD_WIDGET_CDHASH (version $OLD_VERSION build $OLD_BUILD)"
say "new CDHash: host $NEW_HOST_CDHASH widget $NEW_WIDGET_CDHASH"
say "backup: $BK/Needlbar.app.zip"
say 'next: if the widget does not redraw, re-add it; check the log for quotaRefresh trigger=startup'
