#!/usr/bin/env bash
set -euo pipefail

# Contract tests for the committed app icon: the manifest and the outputs agree, the outputs have
# the right file types, Info.plist declares the icon, verify-app-icon.sh and the smoke rendering
# probe judge fixture bundles correctly, and (on Xcode 26 or later) a fresh compile reproduces the
# committed icns. Runs on Xcode 16.2, where the regeneration step is skipped.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ICON_DIR="$ROOT/Resources/AppIcon"
VERIFIER="$ROOT/scripts/verify-app-icon.sh"

fail() {
  echo "app-icon-tests: $*" >&2
  exit 1
}

temp_root="$(mktemp -d "${TMPDIR:-/tmp}/needlbar-app-icon-test.XXXXXX")"
temp_root="$(cd "$temp_root" && pwd)"
trap 'rm -rf -- "$temp_root"' EXIT

# --- the committed manifest ---

(cd "$ICON_DIR" && shasum -a 256 -c manifest.sha256 >/dev/null) || fail 'manifest.sha256 does not match the committed files'

present="$(cd "$ICON_DIR" && find . -type f ! -name manifest.sha256 ! -name .DS_Store | sed 's#^\./##' | LC_ALL=C sort)"
listed="$(awk '{ print $2 }' "$ICON_DIR/manifest.sha256" | LC_ALL=C sort)"
[[ "$present" == "$listed" ]] || fail "manifest lists different files than are present
present:
$present
listed:
$listed"

# --- file types and Info.plist ---

[[ "$(head -c 8 "$ICON_DIR/Assets.car")" == BOMStore ]] || fail 'Assets.car is not a BOMStore file'
[[ "$(head -c 4 "$ICON_DIR/AppIcon.icns")" == icns ]] || fail 'AppIcon.icns is not an icns file'
for key in CFBundleIconFile CFBundleIconName; do
  [[ "$(/usr/libexec/PlistBuddy -c "Print :$key" "$ROOT/Resources/Info.plist")" == AppIcon ]] || fail "Info.plist $key is not AppIcon"
done
! plutil -p "$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist" | grep -q CFBundleIcon || fail 'widget extension Info.plist declares an icon key'

# --- a one-byte change to a source file must fail the manifest ---

mutated="$temp_root/mutated"
cp -R "$ICON_DIR" "$mutated"
printf ' ' >> "$mutated/AppIcon.icon/Assets/needle.svg"
if (cd "$mutated" && shasum -a 256 -c manifest.sha256 >/dev/null 2>&1); then
  fail 'a mutated SVG still passed the manifest'
fi

# --- verify-app-icon.sh on fixture bundles ---

make_bundle() {
  local app="$1" id="$2"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/PlugIns/NeedlbarWidgetExtension.appex/Contents"
  cp "$ROOT/Resources/Info.plist" "$app/Contents/Info.plist"
  # A unique identifier keeps Launch Services from mapping the fixture onto an installed Needlbar.
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $id" "$app/Contents/Info.plist"
  printf '#!/bin/sh\n' > "$app/Contents/MacOS/Needlbar"
  chmod 755 "$app/Contents/MacOS/Needlbar"
  cp "$ICON_DIR/Assets.car" "$ICON_DIR/AppIcon.icns" "$app/Contents/Resources/"
  cp "$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist" "$app/Contents/PlugIns/NeedlbarWidgetExtension.appex/Contents/Info.plist"
}

expect_verifier_failure() {
  local description="$1" pattern="$2" app="$3" output
  if output="$("$VERIFIER" "$app" 2>&1)"; then
    fail "verify-app-icon accepted: $description"
  fi
  grep -Eq "$pattern" <<<"$output" || fail "verify-app-icon failure for '$description' did not match '$pattern': $output"
}

good_app="$temp_root/Good.app"
make_bundle "$good_app" "local.needlbar.icontest.good.$$"
"$VERIFIER" "$good_app" >/dev/null || fail 'verify-app-icon rejected a good fixture bundle'

case_app="$temp_root/Case.app"
reset_case() { rm -rf -- "$case_app"; cp -R "$good_app" "$case_app"; }

reset_case; rm "$case_app/Contents/Resources/Assets.car"
expect_verifier_failure 'missing Assets.car' 'missing Assets.car' "$case_app"
reset_case; rm "$case_app/Contents/Resources/AppIcon.icns"
expect_verifier_failure 'missing AppIcon.icns' 'missing AppIcon.icns' "$case_app"
reset_case; printf 'x' >> "$case_app/Contents/Resources/AppIcon.icns"
expect_verifier_failure 'modified AppIcon.icns' 'AppIcon.icns in the bundle differs' "$case_app"
reset_case; /usr/libexec/PlistBuddy -c 'Set :CFBundleIconName Other' "$case_app/Contents/Info.plist"
expect_verifier_failure 'wrong CFBundleIconName' "CFBundleIconName is 'Other'" "$case_app"
reset_case; /usr/libexec/PlistBuddy -c 'Delete :CFBundleIconFile' "$case_app/Contents/Info.plist"
expect_verifier_failure 'missing CFBundleIconFile' 'CFBundleIconFile is missing' "$case_app"
reset_case; /usr/libexec/PlistBuddy -c 'Add :CFBundleIconFile string AppIcon' "$case_app/Contents/PlugIns/NeedlbarWidgetExtension.appex/Contents/Info.plist"
expect_verifier_failure 'icon key in the widget extension' 'widget extension declares a CFBundleIcon key' "$case_app"

# --- the smoke rendering probe ---

render_probe() (
  source "$ROOT/scripts/smoke-app.sh"
  APP_PATH="$1"
  check_app_icon_rendering
)

render_probe "$good_app" || fail 'the rendering probe rejected the packaged icon'

plain_app="$temp_root/Plain.app"
make_bundle "$plain_app" "local.needlbar.icontest.plain.$$"
rm "$plain_app/Contents/Resources/Assets.car" "$plain_app/Contents/Resources/AppIcon.icns"
/usr/libexec/PlistBuddy -c 'Delete :CFBundleIconFile' "$plain_app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c 'Delete :CFBundleIconName' "$plain_app/Contents/Info.plist"
if render_probe "$plain_app" >/dev/null 2>&1; then
  fail 'the rendering probe accepted a bundle with no icon'
fi

# --- regenerate and compare, on Xcode 26 or later only ---

actool_major="$(xcrun actool --version --output-format xml1 2>/dev/null |
  plutil -extract 'com\.apple\.actool\.version.short-bundle-version' raw -o - - 2>/dev/null | cut -d. -f1 || true)"
if [[ "$actool_major" =~ ^[0-9]+$ ]] && (( actool_major >= 26 )); then
  "$ROOT/scripts/generate-app-icon.sh" --output "$temp_root/regenerated" >/dev/null ||
    fail 'generate-app-icon.sh failed (its own structure checks included)'
  cmp -s "$ROOT/Resources/AppIcon/AppIcon.icns" "$temp_root/regenerated/AppIcon.icns" ||
    fail 'a fresh compile does not reproduce the committed AppIcon.icns; run scripts/generate-app-icon.sh'
  echo 'app-icon: regeneration check ran'
else
  echo "app-icon: skipped the regeneration check (actool ${actool_major:-unknown}, needs 26 or later)"
fi

echo 'app-icon tests passed'
