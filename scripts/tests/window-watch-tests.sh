#!/usr/bin/env bash
set -euo pipefail

# Contract tests for the window check that `make swift-test` runs (scripts/tests/window-watch.swift
# and scripts/tests/run-swift-tests.sh). Nothing here shows a window, activates an app, starts a
# drag or posts events: the classification runs on made-up window lists, the runner runs stubs in
# place of `swift test`, and the watcher only reads the window list. The one test that puts a real
# tiny window on screen runs only when CI=true (GitHub sets it) and is skipped everywhere else.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RUNNER="$ROOT/scripts/tests/run-swift-tests.sh"
WATCHER_SOURCE="$ROOT/scripts/tests/window-watch.swift"

fail() {
  echo "window-watch-tests: $*" >&2
  exit 1
}

temp_root="$(mktemp -d "${TMPDIR:-/tmp}/needlbar-window-watch-test.XXXXXX")"
temp_root="$(cd "$temp_root" && pwd -P)"
mkdir -p "$temp_root/bin" "$temp_root/tmp"
cleanup() {
  local status=$?
  trap - EXIT INT TERM
  # Anything still running from this test lives under the temporary directory.
  pkill -KILL -f "$temp_root/" 2>/dev/null || true
  rm -rf -- "$temp_root"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

[[ -x "$RUNNER" ]] || fail "missing executable script: $RUNNER"
[[ -f "$WATCHER_SOURCE" ]] || fail "missing watcher source: $WATCHER_SOURCE"

# The runner and its children use the test's own TMPDIR, so leftovers are easy to find.
export TMPDIR="$temp_root/tmp"
unset NEEDLBAR_SETTINGS_NATIVE_REVIEW NEEDLBAR_ANALYTICS_FIXTURE_CAPTURE_DIRECTORY \
  NEEDLBAR_WINDOW_WATCH_BIN NEEDLBAR_WINDOW_WATCH_SIMULATE_UNREADABLE 2>/dev/null || true

bin="$temp_root/bin/window-watch"
swiftc -o "$bin" "$WATCHER_SOURCE" 2>"$temp_root/swiftc.log" ||
  { cat "$temp_root/swiftc.log" >&2; fail 'the watcher does not compile'; }

# 0. The Makefile wires the runner around `swift test`, and only there.
grep -F -- './scripts/tests/run-swift-tests.sh swift test' "$ROOT/Makefile" >/dev/null ||
  fail 'make swift-test does not run swift test through run-swift-tests.sh'
swift_test_recipe="$(sed -n '/^swift-test:/,/^acceptance-test:/p' "$ROOT/Makefile")"
! grep -E '^[[:space:]]+swift test( |$)' <<<"$swift_test_recipe" >/dev/null ||
  fail 'the swift-test recipe runs a bare `swift test` line outside the runner'
grep -F -- 'window-watch-test' "$ROOT/Makefile" >/dev/null || fail 'make test does not run the window watch contract tests'

# 1. Classification of made-up window lists. Lines are pid|owner|width|height|layer|onscreen.
classify() { # classify <tree> <stdin lines>; sets out and status
  set +e
  out="$("$bin" --classify "$1" 2>&1)"
  status=$?
  set -e
}

classify 100,101 </dev/null
[[ $status -eq 0 && -z "$out" ]] || fail "an empty list was not clean: $status $out"

classify 100,101 <<'LIST'
100|Needlbar|300|200|0|1
LIST
[[ $status -eq 1 ]] || fail "an owned on-screen window was not reported (status $status)"
for needle in 'owner=Needlbar' 'size=300x200' 'layer=0' 'kind=on-screen' 'pid=100'; do
  [[ "$out" == *"$needle"* ]] || fail "report is missing $needle: $out"
done

classify 100,101 <<'LIST'
999|OtherApp|300|200|0|1
LIST
[[ $status -eq 0 && -z "$out" ]] || fail "a window of another process was reported: $status $out"

classify 100,101 <<'LIST'
101|Needlbar|300|200|0|0
101|Needlbar|0|0|0|0
LIST
[[ $status -eq 0 && -z "$out" ]] || fail "an owned window that is not on screen was reported: $status $out"

classify 100,101 <<'LIST'
999|OtherApp|300|200|0|1
101|Needlbar|24|24|25|0
LIST
[[ $status -eq 1 && "$out" == *'kind=status-item'* && "$out" == *'size=24x24'* ]] ||
  fail "an owned status item window was not reported: $status $out"
[[ "$out" != *OtherApp* ]] || fail "the report names a window of another process: $out"

classify 100,101 <<'LIST'
999|OtherApp|24|24|25|0
999|OtherApp|300|200|0|1
LIST
[[ $status -eq 0 && -z "$out" ]] || fail "another process's status item or window was reported: $status $out"

# 2. Exit codes for bad usage.
for args in '' 'only-one' '--classify' '--classify abc' 'abc report' '0 report' 'a b c'; do
  set +e
  # shellcheck disable=SC2086
  "$bin" $args </dev/null >/dev/null 2>&1
  status=$?
  set -e
  [[ $status -eq 2 ]] || fail "usage '$args' exited $status instead of 2"
done
set +e
printf 'not a window line\n' | "$bin" --classify 100 >/dev/null 2>&1
status=$?
set -e
[[ $status -eq 2 ]] || fail "a malformed line exited $status instead of 2"

# 3. The live watcher reads the real window list and sees nothing from a process that has no window.
sleep 1 &
sleeper=$!
set +e
"$bin" "$sleeper" "$temp_root/live-report.txt" >/dev/null 2>"$temp_root/live-err.txt"
status=$?
set -e
wait "$sleeper" 2>/dev/null || true
[[ $status -eq 0 ]] || fail "the live watcher failed for a process without windows: $status $(cat "$temp_root/live-err.txt")"
[[ -f "$temp_root/live-report.txt" && ! -s "$temp_root/live-report.txt" ]] || fail 'the live watcher reported a window for a process without one'

# 4. The runner, with stubs in place of `swift test`.
cat > "$temp_root/bin/pass-stub" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" > "$STUB_LOG"
exit 0
STUB
cat > "$temp_root/bin/fail-stub" <<'STUB'
#!/usr/bin/env bash
exit 7
STUB
# A fake watcher: reports one window and exits 1, like the real one would.
cat > "$temp_root/bin/finding-watcher" <<'STUB'
#!/usr/bin/env bash
echo started > "$STUB_WATCHER_MARK"
echo 'WINDOW kind=on-screen owner=FakeApp pid=1234 size=300x200 layer=0 at=made-up' > "$2"
# Like the real watcher: run until the root exits.
while kill -0 "$1" 2>/dev/null; do sleep 0.05; done
exit 1
STUB
cat > "$temp_root/bin/broken-watcher" <<'STUB'
#!/usr/bin/env bash
exit 2
STUB
chmod +x "$temp_root/bin/"*

run_runner() { # run_runner <watcher> <command...>; sets out, status
  local watcher="$1"
  shift
  rm -f "$temp_root/stub.log" "$temp_root/watcher.mark"
  set +e
  # Output goes to a file, not a pipe, so a stray process that holds the pipe cannot hang the test.
  STUB_LOG="$temp_root/stub.log" STUB_WATCHER_MARK="$temp_root/watcher.mark" \
    NEEDLBAR_WINDOW_WATCH_BIN="$watcher" "$RUNNER" "$@" >"$temp_root/runner-out.txt" 2>&1 </dev/null
  status=$?
  set -e
  out="$(cat "$temp_root/runner-out.txt")"
}

# 4a. Passing tests and no window: exit 0, and the command got its arguments.
run_runner "$bin" "$temp_root/bin/pass-stub" test --filter Something
[[ $status -eq 0 ]] || fail "a clean run failed: $status $out"
[[ "$(cat "$temp_root/stub.log")" == 'test --filter Something' ]] || fail 'the command did not get its arguments'

# 4b. A test failure's own status is kept.
run_runner "$bin" "$temp_root/bin/fail-stub"
[[ $status -eq 7 ]] || fail "the test status was not kept: $status"

# 4c. A window fails the run and the message names it and points to AGENTS.md.
run_runner "$temp_root/bin/finding-watcher" "$temp_root/bin/pass-stub"
[[ $status -eq 1 ]] || fail "a window did not fail the run: $status $out"
for needle in 'FakeApp' '300x200' 'AGENTS.md' 'put 1 window'; do
  [[ "$out" == *"$needle"* ]] || fail "failure message is missing '$needle': $out"
done
[[ "$out" != *'watcher itself failed'* ]] || fail "a window was reported as a watcher failure: $out"

# 4d. A test failure still wins over a window, and the window is still named.
run_runner "$temp_root/bin/finding-watcher" "$temp_root/bin/fail-stub"
[[ $status -eq 7 ]] || fail "the test failure did not win over a window: $status"
[[ "$out" == *FakeApp* ]] || fail "the window was not named when tests failed: $out"

# 4e. Opt-in fixtures skip the watcher (and the command still runs).
for variable in NEEDLBAR_SETTINGS_NATIVE_REVIEW=1 NEEDLBAR_ANALYTICS_FIXTURE_CAPTURE_DIRECTORY=/somewhere; do
  rm -f "$temp_root/stub.log" "$temp_root/watcher.mark"
  set +e
  out="$(env "$variable" STUB_LOG="$temp_root/stub.log" STUB_WATCHER_MARK="$temp_root/watcher.mark" \
    NEEDLBAR_WINDOW_WATCH_BIN="$temp_root/bin/finding-watcher" "$RUNNER" "$temp_root/bin/pass-stub" 2>&1 </dev/null)"
  status=$?
  set -e
  [[ $status -eq 0 ]] || fail "$variable did not skip the watcher: $status $out"
  [[ ! -e "$temp_root/watcher.mark" ]] || fail "$variable still started the watcher"
  [[ -f "$temp_root/stub.log" ]] || fail "$variable did not run the command"
  [[ "$out" == *skipped* ]] || fail "$variable skipped without saying so: $out"
done

# 4f. A watcher that itself fails does not pass silently, but a test failure still wins.
run_runner "$temp_root/bin/broken-watcher" "$temp_root/bin/pass-stub"
[[ $status -eq 1 && "$out" == *'watcher itself failed'* ]] || fail "a broken watcher passed silently: $status $out"
run_runner "$temp_root/bin/broken-watcher" "$temp_root/bin/fail-stub"
[[ $status -eq 7 ]] || fail "a broken watcher hid the test failure: $status"

# 4g. A session without a readable window list says so on stderr and continues.
set +e
out="$(NEEDLBAR_WINDOW_WATCH_SIMULATE_UNREADABLE=1 STUB_LOG="$temp_root/stub.log" \
  NEEDLBAR_WINDOW_WATCH_BIN="$bin" "$RUNNER" "$temp_root/bin/pass-stub" 2>&1 </dev/null)"
status=$?
set -e
[[ $status -eq 0 ]] || fail "an unreadable window list failed the run: $status $out"
[[ "$out" == *'cannot be read'* ]] || fail "an unreadable window list was not announced: $out"

# 4h. Without a ready-made watcher the runner compiles one with swiftc and runs it.
set +e
out="$(STUB_LOG="$temp_root/stub.log" "$RUNNER" "$temp_root/bin/pass-stub" 2>&1 </dev/null)"
status=$?
set -e
[[ $status -eq 0 ]] || fail "a run that compiles its own watcher failed: $status $out"
[[ -z "$(find "$TMPDIR" -mindepth 1 -maxdepth 1 2>/dev/null)" ]] || fail 'the runner left files in TMPDIR'

assert_strays_gone() { # every `sleep 300` the stray script started must be dead
  local pid
  [[ -s "$temp_root/stray-sleep.pids" ]] || fail "$1: the stray script never started its sleep"
  while read -r pid; do
    ! kill -0 "$pid" 2>/dev/null || fail "$1: a stray process ($pid) is still running"
  done < "$temp_root/stray-sleep.pids"
  rm -f "$temp_root/stray-sleep.pids"
}

# 5. Nothing outlives the run: a stray background process of the tests is stopped when they end.
cat > "$temp_root/bin/stray.sh" <<'STUB'
#!/usr/bin/env bash
sleep 300 &
echo $! >> "$(dirname "$0")/../stray-sleep.pids"
wait
STUB
cat > "$temp_root/bin/stray-stub" <<STUB
#!/usr/bin/env bash
"$temp_root/bin/stray.sh" &
# Exit only once the stray sleep has started, so a slow runner cannot end the run before it exists.
for _ in \$(seq 200); do [[ -s "$temp_root/stray-sleep.pids" ]] && break; sleep 0.05; done
exit 0
STUB
chmod +x "$temp_root/bin/stray.sh" "$temp_root/bin/stray-stub"
run_runner "$bin" "$temp_root/bin/stray-stub"
[[ $status -eq 0 ]] || fail "the stray-process run failed: $status $out"
sleep 0.3
if pgrep -f "$temp_root/" >/dev/null; then
  pgrep -fl "$temp_root/" >&2 || true
  fail 'a process of the run outlived it'
fi
assert_strays_gone "the stray-process run"

# 6. Ctrl-C and TERM: the signal goes to the runner only (as it would to make's process group), and
# the test command and the watcher are both gone afterwards.
cat > "$temp_root/bin/long-stub" <<STUB
#!/usr/bin/env bash
echo \$\$ > "$temp_root/long-stub.pid"
"$temp_root/bin/stray.sh" &
while true; do sleep 1; done
STUB
chmod +x "$temp_root/bin/long-stub"
for signal in INT TERM; do
  rm -f "$temp_root/long-stub.pid"
  set -m
  NEEDLBAR_WINDOW_WATCH_BIN="$bin" "$RUNNER" "$temp_root/bin/long-stub" >"$temp_root/signal-out.txt" 2>&1 </dev/null &
  runner_pid=$!
  set +m
  waited=0
  # Wait for the stray sleep too: signalling before it starts leaves nothing to check (a CI flake).
  until [[ -s "$temp_root/long-stub.pid" && -s "$temp_root/stray-sleep.pids" ]] && pgrep -f "$bin " >/dev/null; do
    sleep 0.1
    waited=$((waited + 1))
    [[ $waited -lt 200 ]] || fail "SIG$signal test: the stub or the watcher never started"
  done
  stub_pid="$(cat "$temp_root/long-stub.pid")"
  kill -"$signal" -- "-$runner_pid"
  set +e
  wait "$runner_pid"
  status=$?
  set -e
  expected=130
  [[ $signal == TERM ]] && expected=143
  [[ $status -eq $expected ]] || fail "SIG$signal: the runner exited $status instead of $expected"
  ! kill -0 "$stub_pid" 2>/dev/null || fail "SIG$signal left the test command running"
  if pgrep -f "$temp_root/" >/dev/null; then
    pgrep -fl "$temp_root/" >&2 || true
    fail "SIG$signal left a process behind"
  fi
  assert_strays_gone "SIG$signal"
done

# 7. End to end: a real tiny window must be caught. It runs only on CI (GitHub sets CI=true); it is
# never run on a developer's Mac, where it would put a window on the desktop.
if [[ "${CI:-}" != "true" ]]; then
  echo "window-watch-tests: end-to-end window proof skipped (CI is not true)"
else
  mkdir -p "$temp_root/e2e"
  cat > "$temp_root/e2e/main.swift" <<'SWIFT'
import AppKit
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let window = NSWindow(contentRect: NSRect(x: 40, y: 40, width: 123, height: 77), styleMask: [.borderless], backing: .buffered, defer: false)
window.orderFrontRegardless()
RunLoop.current.run(until: Date(timeIntervalSinceNow: 2))
SWIFT
  swiftc -swift-version 5 -o "$temp_root/bin/e2e-window" "$temp_root/e2e/main.swift" 2>"$temp_root/e2e/swiftc.log" ||
    { cat "$temp_root/e2e/swiftc.log" >&2; fail 'the end-to-end window program does not compile'; }
  run_runner "$bin" "$temp_root/bin/e2e-window"
  if [[ "$out" == *'cannot be read'* ]]; then
    echo "::warning::window-watch end-to-end proof skipped: this runner has no readable window list"
    echo "window-watch-tests: end-to-end window proof skipped (the window list cannot be read here)"
  else
    [[ $status -eq 1 ]] || fail "end to end: a real window was not caught (status $status): $out"
    [[ "$out" == *'owner=e2e-window'* && "$out" == *'size=123x77'* && "$out" == *AGENTS.md* ]] ||
      fail "end to end: the failure does not name the window: $out"
    echo "window-watch-tests: end-to-end window proof passed"
  fi
fi

echo "window-watch contract tests passed"
