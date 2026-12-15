#!/usr/bin/env bash
# Read-only check that a packaged Needlbar.app carries the committed app icon.
#
# Usage: verify-app-icon.sh /path/to/Needlbar.app [icon-source-dir]
#
# The host Info.plist must name AppIcon in CFBundleIconFile and CFBundleIconName, Assets.car and
# AppIcon.icns must exist in Contents/Resources and match the repository copies byte for byte, and
# the widget extension must not declare any CFBundleIcon* key. The source directory defaults to
# Resources/AppIcon in the repository this script lives in.
set -euo pipefail

fail() { echo "verify-app-icon: $*" >&2; exit 1; }

[[ $# -ge 1 && $# -le 2 ]] || { echo 'usage: verify-app-icon.sh /path/to/Needlbar.app [icon-source-dir]' >&2; exit 2; }
app="$1"
source_dir="${2:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/Resources/AppIcon}"

[[ -d "$app" ]] || fail "app bundle not found: $app"
info="$app/Contents/Info.plist"
[[ -f "$info" ]] || fail "missing Info.plist: $info"

for key in CFBundleIconFile CFBundleIconName; do
  value="$(/usr/libexec/PlistBuddy -c "Print :$key" "$info" 2>/dev/null)" || fail "$key is missing from $info"
  [[ "$value" == AppIcon ]] || fail "$key is '$value', expected AppIcon"
done

for name in Assets.car AppIcon.icns; do
  [[ -f "$source_dir/$name" ]] || fail "missing repository icon file: $source_dir/$name"
  [[ -f "$app/Contents/Resources/$name" ]] || fail "missing $name in the bundle Resources"
  cmp -s "$source_dir/$name" "$app/Contents/Resources/$name" || fail "$name in the bundle differs from $source_dir/$name"
done

for widget in "$app"/Contents/PlugIns/*.appex; do
  [[ -d "$widget" ]] || continue
  widget_info="$widget/Contents/Info.plist"
  [[ -f "$widget_info" ]] || fail "missing widget Info.plist: $widget_info"
  # Captured first: `plutil | grep -q` under pipefail can report a match as a miss (SIGPIPE).
  widget_dump="$(plutil -p "$widget_info")" || fail "cannot read widget Info.plist: $widget_info"
  if grep -q 'CFBundleIcon' <<<"$widget_dump"; then
    fail "widget extension declares a CFBundleIcon key: $widget_info"
  fi
done
echo 'verify-app-icon: icon checks passed'
