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
LSREGISTER="${LSREGISTER:-/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister}"
# The rendering probe registers the fixture bundles with Launch Services; unregister them before
# the directory goes away. A failure here is tolerated.
cleanup() {
  local app
  for app in "$temp_root/Good.app" "$temp_root/Plain.app"; do
    if [[ -d "$app" && -x "$LSREGISTER" ]]; then
      "$LSREGISTER" -u "$app" >/dev/null 2>&1 || true
    fi
  done
  rm -rf -- "$temp_root"
}
trap cleanup EXIT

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
widget_dump="$(plutil -p "$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist")" || fail 'cannot read the widget extension Info.plist'
! grep -q CFBundleIcon <<<"$widget_dump" || fail 'widget extension Info.plist declares an icon key'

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
# Same case with a plutil that is still writing after the key has been printed. Piping it into
# `grep -q` under pipefail would kill it with SIGPIPE and turn the match into a miss.
slow_bin="$temp_root/slow-bin"
mkdir "$slow_bin"
printf '#!/bin/sh\n/usr/bin/plutil "$@" || exit\nsleep 0.2\n/usr/bin/plutil "$@"\n' > "$slow_bin/plutil"
chmod 755 "$slow_bin/plutil"
(PATH="$slow_bin:$PATH"; expect_verifier_failure 'icon key in the widget extension (slow plutil)' 'widget extension declares a CFBundleIcon key' "$case_app")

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

# --- regenerate, on Xcode 26 or later only ---
# The generator runs its own structure asserts. The icns is compared byte for byte only when this
# actool is the version that produced the committed files; another version may legitimately differ.

actool_version_plist="$(xcrun actool --version --output-format xml1 2>/dev/null || true)"
actool_short="$(plutil -extract 'com\.apple\.actool\.version.short-bundle-version' raw -o - - <<<"$actool_version_plist" 2>/dev/null || true)"
actool_build="$(plutil -extract 'com\.apple\.actool\.version.bundle-version' raw -o - - <<<"$actool_version_plist" 2>/dev/null || true)"
actool_major="${actool_short%%.*}"
if [[ "$actool_major" =~ ^[0-9]+$ ]] && (( actool_major >= 26 )); then
  "$ROOT/scripts/generate-app-icon.sh" --output "$temp_root/regenerated" >/dev/null ||
    fail 'generate-app-icon.sh failed (its own structure checks included)'
  if [[ "actool $actool_short (bundle-version $actool_build)" == "$(<"$ICON_DIR/actool-version.txt")" ]]; then
    cmp -s "$ICON_DIR/AppIcon.icns" "$temp_root/regenerated/AppIcon.icns" ||
      fail 'a fresh compile does not reproduce the committed AppIcon.icns; run scripts/generate-app-icon.sh'
    echo 'app-icon: regeneration check ran (structure and byte-identical icns)'
  else
    echo "app-icon: regeneration ran structure checks only (actool $actool_short differs from $(<"$ICON_DIR/actool-version.txt"))"
  fi
else
  echo "app-icon: skipped the regeneration check (actool ${actool_major:-unknown}, needs 26 or later)"
fi

echo 'app-icon tests passed'
