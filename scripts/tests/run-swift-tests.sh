#!/usr/bin/env bash
# Runs a command (normally `swift test ...`) as a child and fails when a window owned by that
# child's process tree was on screen while it ran. See scripts/tests/window-watch.swift for what is
# counted and what it can miss (a window shown for less than one 50 ms poll).
#
#   run-swift-tests.sh <command> [args...]
#
# The exit status is the command's own when it fails; otherwise 1 if a window was seen, else 0.
# Test hooks: NEEDLBAR_WINDOW_WATCH_BIN uses a ready-made watcher instead of compiling one.
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WATCHER_SOURCE="$ROOT/scripts/tests/window-watch.swift"

if [[ $# -eq 0 ]]; then
  echo "usage: run-swift-tests.sh <command> [args...]" >&2
  exit 2
fi

# Opt-in fixtures show windows on purpose.
if [[ -n "${NEEDLBAR_SETTINGS_NATIVE_REVIEW+x}" || -n "${NEEDLBAR_ANALYTICS_FIXTURE_CAPTURE_DIRECTORY+x}" ]]; then
  echo "run-swift-tests: window check skipped (an opt-in fixture that shows windows is enabled)" >&2
  exec "$@"
fi

work="$(mktemp -d "${TMPDIR:-/tmp}/needlbar-window-watch.XXXXXX")" || exit 1
report="$work/report.txt"
child=''
watcher=''

group_alive() { kill -0 -- "-$1" 2>/dev/null || kill -0 "$1" 2>/dev/null; }

# Signal a whole process group, then escalate to KILL if it is still there after ~10 s.
stop_group() {
  local pid="$1" signal="${2:-TERM}" waited=0
  [[ -n "$pid" ]] || return 0
  kill "-$signal" -- "-$pid" 2>/dev/null || kill "-$signal" "$pid" 2>/dev/null || return 0
  while group_alive "$pid" && [[ $waited -lt 200 ]]; do
    sleep 0.05
    waited=$((waited + 1))
  done
  if group_alive "$pid"; then
    kill -KILL -- "-$pid" 2>/dev/null || kill -KILL "$pid" 2>/dev/null || true
  fi
  wait "$pid" 2>/dev/null || true
}

cleanup() {
  trap - EXIT INT TERM
  stop_group "$child"
  stop_group "$watcher"
  rm -rf -- "$work"
}
on_signal() {
  local status="$1" signal="$2"
  trap - EXIT INT TERM
  stop_group "$child" "$signal"
  child=''
  cleanup
  exit "$status"
}
trap cleanup EXIT
trap 'on_signal 130 INT' INT
trap 'on_signal 143 TERM' TERM

watcher_bin="${NEEDLBAR_WINDOW_WATCH_BIN:-}"
if [[ -z "$watcher_bin" ]]; then
  watcher_bin="$work/window-watch"
  if ! swiftc -o "$watcher_bin" "$WATCHER_SOURCE" 2>"$work/swiftc.log"; then
    cat "$work/swiftc.log" >&2
    echo "run-swift-tests: could not compile the window watcher ($WATCHER_SOURCE)" >&2
    exit 1
  fi
fi

# Job control gives the child and the watcher their own process groups, so a signal for this script
# is forwarded to the child's group and a terminal Ctrl-C does not reach them behind our back.
set -m
"$@" </dev/null &
child=$!
"$watcher_bin" "$child" "$report" &
watcher=$!
set +m

wait "$child"
test_status=$?
# Nothing the tests started may outlive them.
stop_group "$child"
child=''

# The watcher stops by itself once the child is gone; give it a moment, then stop it.
waited=0
while kill -0 "$watcher" 2>/dev/null && [[ $waited -lt 100 ]]; do
  sleep 0.05
  waited=$((waited + 1))
done
if kill -0 "$watcher" 2>/dev/null; then
  kill -TERM "$watcher" 2>/dev/null || true
fi
wait "$watcher" 2>/dev/null
watcher_status=$?
watcher=''

seen=0
[[ -s "$report" ]] && seen=$(grep -c '^WINDOW ' "$report")

if [[ $seen -gt 0 ]]; then
  {
    echo "run-swift-tests: the tests put $seen window(s) on the screen:"
    sed 's/^/  /' "$report"
    echo "Tests and probes must stay off the user's desktop: never order a window, activate an app,"
    echo "start a drag or post events. See \"Working Contract\" in AGENTS.md."
  } >&2
fi

if [[ $test_status -ne 0 ]]; then
  exit "$test_status"
fi
if [[ $seen -gt 0 ]]; then
  exit 1
fi
if [[ $watcher_status -ne 0 ]]; then
  echo "run-swift-tests: the window watcher itself failed (status $watcher_status); the window check did not run" >&2
  exit 1
fi
exit 0
