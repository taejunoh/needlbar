#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_PATH="$ROOT/dist/Needlbar.app"
INFO_PLIST="$APP_PATH/Contents/Info.plist"
EXECUTABLE="$APP_PATH/Contents/MacOS/Needlbar"
STATUS_LINE_HELPER="$APP_PATH/Contents/MacOS/NeedlbarClaudeStatusLine"
BRAND_VERIFIER="$ROOT/scripts/verify-provider-brand-assets.sh"
ICON_VERIFIER="$ROOT/scripts/verify-app-icon.sh"
BRAND_RESOURCE_BUNDLE="$APP_PATH/Contents/Resources/Needlbar_NeedlbarApp.bundle"
PLUGINS_PATH="$APP_PATH/Contents/PlugIns"
WIDGET_APP="$PLUGINS_PATH/NeedlbarWidgetExtension.appex"
WIDGET_INFO_PLIST="$WIDGET_APP/Contents/Info.plist"
WIDGET_EXECUTABLE="$WIDGET_APP/Contents/MacOS/NeedlbarWidgetExtension"
APP_PID=""
APP_LOG=""
APP_PARENT_PID="$$"
APP_IDENTITY_LSTART=""
PENDING_SIGNAL=""
PENDING_STATUS=""

fail() {
  echo "smoke-app: $*" >&2
  exit 1
}

# Draw the icon Launch Services serves for the bundle at 64 px and require the cobalt tile colour
# at (50%, 85%): b > 0.6 and b - r > 0.4. A bundle whose icon registration failed shows a generic
# or grey plate there. The probe needs an absolute path; a relative one reads the generic icon.
check_app_icon_rendering() {
  local probe_dir probe_output red green blue
  probe_dir="$(mktemp -d "${TMPDIR:-/tmp}/needlbar-icon-probe.XXXXXX")"
  cat > "$probe_dir/probe.swift" <<'SWIFT'
import AppKit

guard CommandLine.arguments.count == 2 else { exit(2) }
let side = 64
guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
), let context = NSGraphicsContext(bitmapImageRep: rep) else { exit(3) }
rep.size = NSSize(width: side, height: side)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = context
NSWorkspace.shared.icon(forFile: CommandLine.arguments[1])
    .draw(in: NSRect(x: 0, y: 0, width: side, height: side))
NSGraphicsContext.restoreGraphicsState()
guard let colour = rep.colorAt(x: side / 2, y: side * 85 / 100)?.usingColorSpace(.sRGB) else { exit(4) }
print(String(format: "%.3f %.3f %.3f", colour.redComponent, colour.greenComponent, colour.blueComponent))
SWIFT
  if ! probe_output="$(swift "$probe_dir/probe.swift" "$(cd "$APP_PATH" && pwd)" 2>"$probe_dir/probe.err")"; then
    cat "$probe_dir/probe.err" >&2 || true
    rm -rf -- "$probe_dir"
    fail "the icon probe did not run"
  fi
  rm -rf -- "$probe_dir"
  read -r red green blue <<<"$probe_output"
  [[ -n "${blue:-}" ]] || fail "the icon probe printed no colour: $probe_output"
  awk -v r="$red" -v b="$blue" 'BEGIN { exit !(b > 0.6 && b - r > 0.4) }' ||
    fail "rendered icon is not the cobalt tile at (50%, 85%): r=$red g=$green b=$blue (a Mac set to the Dark, Tinted or Clear icon style can fail this; set Icon & widget style to Default and rerun)"
}

signal_handler() {
  if [[ -z "$PENDING_STATUS" ]]; then
    PENDING_SIGNAL="$1"
    PENDING_STATUS="$2"
  fi
}

check_pending_signal() {
  if [[ -n "$PENDING_STATUS" ]]; then
    exit "$PENDING_STATUS"
  fi
}

read_child_snapshot() {
  [[ "$APP_PID" =~ ^[0-9]+$ ]] || return 1

  local snapshot
  snapshot="$(ps -o ppid= -o stat= -o lstart= -o command= -p "$APP_PID" 2>/dev/null)" || return 1
  [[ -n "$snapshot" ]] || return 1

  read -r CHILD_PPID CHILD_STATE CHILD_WEEKDAY CHILD_MONTH CHILD_DAY CHILD_TIME CHILD_YEAR CHILD_COMMAND <<<"$snapshot"
  [[ -n "${CHILD_PPID:-}" && -n "${CHILD_STATE:-}" && -n "${CHILD_COMMAND:-}" ]] || return 1
  CHILD_LSTART="$CHILD_WEEKDAY $CHILD_MONTH $CHILD_DAY $CHILD_TIME $CHILD_YEAR"
}

capture_child_identity() {
  read_child_snapshot || return 1
  [[ "$CHILD_PPID" == "$APP_PARENT_PID" ]] || return 1
  [[ "$CHILD_STATE" != Z* ]] || return 1
  [[ "$CHILD_COMMAND" == "$EXECUTABLE" ]] || return 1
  kill -0 "$APP_PID" 2>/dev/null || return 1
  APP_IDENTITY_LSTART="$CHILD_LSTART"
}

# Return 0 only for the child launched by this shell, 1 for an exited child,
# and 2 if the PID has a different identity and must never be signalled.
current_child_identity() {
  read_child_snapshot || return 1
  [[ "$CHILD_PPID" == "$APP_PARENT_PID" ]] || return 2
  # BSD ps marks a just-terminated child with E and can replace its command
  # with a parenthesized process name while it is being reaped. It is not a
  # reused PID and must not be treated as one.
  [[ "$CHILD_STATE" != Z* && "$CHILD_STATE" != *E* ]] || return 1
  [[ "$CHILD_COMMAND" == "$EXECUTABLE" ]] || return 2
  [[ "$CHILD_LSTART" == "$APP_IDENTITY_LSTART" ]] || return 2
  kill -0 "$APP_PID" 2>/dev/null || return 1
}

safe_wait_for_child() {
  [[ -n "$APP_PID" ]] || return 0
  wait "$APP_PID" 2>/dev/null || true
}

report_identity_mismatch() {
  echo "smoke-app: refusing to signal PID $APP_PID because its identity changed" >&2
}

clear_tracked_child() {
  APP_PID=""
  APP_IDENTITY_LSTART=""
}

terminate_app() {
  [[ -n "$APP_PID" ]] || return 0

  local identity_status
  if current_child_identity; then
    kill -TERM "$APP_PID" 2>/dev/null || true
  else
    identity_status=$?
    if [[ "$identity_status" -eq 2 ]]; then
      report_identity_mismatch
      clear_tracked_child
      return 1
    fi
    safe_wait_for_child
    clear_tracked_child
    return 0
  fi

  for _ in $(seq 1 20); do
    if current_child_identity; then
      sleep 0.1
      continue
    else
      identity_status=$?
      if [[ "$identity_status" -eq 2 ]]; then
        report_identity_mismatch
        clear_tracked_child
        return 1
      fi
      safe_wait_for_child
      clear_tracked_child
      return 0
    fi
  done

  # Re-check the complete identity directly before an uncatchable signal.
  if current_child_identity; then
    kill -KILL "$APP_PID" 2>/dev/null || true
  else
    identity_status=$?
    if [[ "$identity_status" -eq 2 ]]; then
      report_identity_mismatch
      clear_tracked_child
      return 1
    fi
  fi

  safe_wait_for_child
  clear_tracked_child
}

cleanup() {
  local status=$?
  local cleanup_status=0
  trap - EXIT INT TERM

  terminate_app || cleanup_status=1
  if [[ -n "$APP_LOG" ]]; then
    rm -f -- "$APP_LOG" || cleanup_status=1
  fi

  # A deferred signal keeps its conventional exit status even if the child
  # identity was lost before cleanup could safely signal it.
  if [[ "$status" -eq 130 || "$status" -eq 143 ]]; then
    exit "$status"
  fi
  if [[ "$status" -eq 0 && "$cleanup_status" -ne 0 ]]; then
    exit "$cleanup_status"
  fi
  exit "$status"
}

main() {
  trap cleanup EXIT
  trap 'signal_handler INT 130' INT
  trap 'signal_handler TERM 143' TERM

  [[ -d "$APP_PATH" ]] || fail "missing bundle: $APP_PATH (run make package first)"
  [[ -f "$INFO_PLIST" ]] || fail "missing bundle Info.plist: $INFO_PLIST"
  [[ -x "$EXECUTABLE" ]] || fail "missing executable: $EXECUTABLE"
  [[ -x "$STATUS_LINE_HELPER" ]] || fail "missing status-line helper: $STATUS_LINE_HELPER"
  [[ -x "$BRAND_VERIFIER" ]] || fail "missing provider brand verifier: $BRAND_VERIFIER"
  BRAND_DIRECTORY="$BRAND_RESOURCE_BUNDLE/ProviderBrands"
  if [[ ! -d "$BRAND_DIRECTORY" ]]; then
    BRAND_DIRECTORY="$BRAND_RESOURCE_BUNDLE/Contents/Resources/ProviderBrands"
  fi
  "$BRAND_VERIFIER" "$BRAND_DIRECTORY"

  plutil -lint "$INFO_PLIST"
  [[ -x "$ICON_VERIFIER" ]] || fail "missing app icon verifier: $ICON_VERIFIER"
  icon_output="$("$ICON_VERIFIER" "$APP_PATH" 2>&1)" || { echo "$icon_output" >&2; fail "app icon check failed"; }
  check_app_icon_rendering
  codesign --verify --deep --strict "$APP_PATH"
  file "$EXECUTABLE" | grep -q 'arm64'
  codesign --verify --strict "$STATUS_LINE_HELPER"
  file "$STATUS_LINE_HELPER" | grep -q 'arm64' || fail 'status-line helper is not arm64'
  [[ -d "$PLUGINS_PATH" ]] || fail "missing PlugIns directory: $PLUGINS_PATH"
  appex_count="$(find "$PLUGINS_PATH" -maxdepth 1 -type d -name '*.appex' -print | wc -l | tr -d '[:space:]')"
  [[ "$appex_count" == 1 ]] || fail "expected exactly one widget extension, found $appex_count"
  [[ -d "$WIDGET_APP" ]] || fail "missing widget extension: $WIDGET_APP"
  [[ -f "$WIDGET_INFO_PLIST" ]] || fail "missing widget extension Info.plist"
  [[ -x "$WIDGET_EXECUTABLE" ]] || fail "missing widget extension executable"
  plutil -lint "$WIDGET_INFO_PLIST"
  grep -F '<string>com.apple.widgetkit-extension</string>' "$WIDGET_INFO_PLIST" >/dev/null ||
    fail "widget extension point is not WidgetKit"
  codesign --verify --deep --strict "$WIDGET_APP"
  file "$WIDGET_EXECUTABLE" | grep -q 'arm64'

  APP_LOG="$(mktemp "${TMPDIR:-/tmp}/needlbar-smoke.XXXXXX")"
  # The app starts a real `claude` for its Claude quota on a Mac that has one,
  # which can renew the login, and that child would outlive the killed app. The
  # executable is started directly, so a variable prefix reaches it.
  NEEDLBAR_DISABLE_CLAUDE_USAGE_PROBE=1 "$EXECUTABLE" >"$APP_LOG" 2>&1 &
  APP_PID=$!

  # The signal handlers above only record a signal. Always assign the PID and
  # capture its full identity before honoring it, so cleanup cannot race launch.
  if ! capture_child_identity; then
    if [[ -n "$PENDING_STATUS" ]]; then
      check_pending_signal
    fi
    fail "could not capture the launched Needlbar child identity"
  fi
  check_pending_signal

  # A native accessory app should stay alive. Detect a launch failure promptly,
  # then let it run briefly enough for headless macOS CI without leaving it behind.
  for _ in $(seq 1 20); do
    sleep 0.1
    check_pending_signal
    if current_child_identity; then
      :
    else
      identity_status=$?
      if [[ "$identity_status" -eq 2 ]]; then
        report_identity_mismatch
        clear_tracked_child
        fail "Needlbar child identity changed during smoke"
      fi
      set +e
      wait "$APP_PID"
      app_status=$?
      set -e
      APP_PID=""
      cat "$APP_LOG" >&2 || true
      if [[ "$app_status" -ne 0 ]]; then
        fail "Needlbar exited immediately with status $app_status"
      fi
      fail "Needlbar exited before the smoke interval completed"
    fi
  done

  terminate_app
  echo "Needlbar app-bundle smoke passed"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
