#!/usr/bin/env bash
# Read-only checks of one Needlbar.app (host and widget extension).
#
# Usage: NEEDLBAR_VERSION=X.Y.Z NEEDLBAR_BUILD=N verify-bundle.sh /path/to/Needlbar.app
#
# Required environment:
#   NEEDLBAR_VERSION      expected CFBundleShortVersionString, for example 1.2.3
#   NEEDLBAR_BUILD        expected CFBundleVersion, for example 19
# Optional environment:
#   NEEDLBAR_MIN_MACOS    expected LSMinimumSystemVersion (default 14.0)
#   NEEDLBAR_TEAM_ID      expected signing team (default 3BMF4LM6TM, the public team ID)
#   NEEDLBAR_SIGNING_AUTHORITY
#                         expected leaf authority (default "Developer ID Application: Taejun Oh (<team>)")
#
# Prints CDHASH_HOST= and CDHASH_WIDGET= on success.
set -euo pipefail

usage() {
  cat >&2 <<'USAGE'
usage: NEEDLBAR_VERSION=X.Y.Z NEEDLBAR_BUILD=N verify-bundle.sh /path/to/Needlbar.app
optional: NEEDLBAR_MIN_MACOS (14.0), NEEDLBAR_TEAM_ID (3BMF4LM6TM), NEEDLBAR_SIGNING_AUTHORITY
USAGE
}
fail() { echo "verify-bundle: $*" >&2; exit 1; }

if [[ $# -ne 1 || "$1" == -h || "$1" == --help ]]; then
  usage
  [[ $# -eq 1 ]] && exit 0
  exit 2
fi
app="$1"
[[ -n "${NEEDLBAR_VERSION:-}" ]] || { usage; fail 'NEEDLBAR_VERSION is not set (the expected CFBundleShortVersionString)'; }
[[ -n "${NEEDLBAR_BUILD:-}" ]] || { usage; fail 'NEEDLBAR_BUILD is not set (the expected CFBundleVersion)'; }
version="$NEEDLBAR_VERSION"
build="$NEEDLBAR_BUILD"
min_macos="${NEEDLBAR_MIN_MACOS:-14.0}"
team="${NEEDLBAR_TEAM_ID:-3BMF4LM6TM}"
authority="${NEEDLBAR_SIGNING_AUTHORITY:-Developer ID Application: Taejun Oh ($team)}"

[[ -d "$app" ]] || fail "app bundle not found: $app"
widget="$app/Contents/PlugIns/NeedlbarWidgetExtension.appex"
[[ -d "$widget" ]] || fail "widget extension not found: $widget"

for plist in "$app/Contents/Info.plist" "$widget/Contents/Info.plist"; do
  [[ -f "$plist" ]] || fail "missing Info.plist: $plist"
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist")" == "$version" ]] || fail "$plist version is not $version"
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist")" == "$build" ]] || fail "$plist build is not $build"
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$plist")" == "$min_macos" ]] || fail "$plist minimum is not $min_macos"
done
icon_output="$("$(dirname "${BASH_SOURCE[0]}")/../verify-app-icon.sh" "$app" 2>&1)" || { echo "$icon_output" >&2; fail 'app icon check failed'; }
for exe in "$app/Contents/MacOS/Needlbar" "$app/Contents/MacOS/NeedlbarClaudeStatusLine" "$widget/Contents/MacOS/NeedlbarWidgetExtension"; do
  [[ -x "$exe" ]] || fail "$exe is not executable"
  [[ "$(lipo -archs "$exe")" == arm64 ]] || fail "$exe is not arm64 only"
done
codesign --verify --deep --strict --verbose=2 "$app" 2>&1 | grep -q 'satisfies its Designated Requirement' || fail 'strict deep signature check failed'
for bundle in "$app" "$widget"; do
  info="$(codesign -dvvv "$bundle" 2>&1)"
  grep -qx "TeamIdentifier=$team" <<<"$info" || fail "$bundle team is not $team"
  grep -q 'flags=0x10000(runtime)' <<<"$info" || fail "$bundle lacks hardened runtime"
  grep -qx "Authority=$authority" <<<"$info" || fail "$bundle is not signed by: $authority"
done
xcrun stapler validate "$app" 2>&1 | grep -q 'The validate action worked!' || fail 'stapled ticket missing'
gatekeeper="$(spctl -a -vv -t exec "$app" 2>&1)"
grep -q ': accepted$' <<<"$gatekeeper" || fail 'Gatekeeper rejected the app'
grep -qx 'source=Notarized Developer ID' <<<"$gatekeeper" || fail 'Gatekeeper source is not Notarized Developer ID'
echo "CDHASH_HOST=$(codesign -dvvv "$app" 2>&1 | sed -n 's/^CDHash=//p')"
echo "CDHASH_WIDGET=$(codesign -dvvv "$widget" 2>&1 | sed -n 's/^CDHash=//p')"
echo 'verify-bundle: all checks passed'
