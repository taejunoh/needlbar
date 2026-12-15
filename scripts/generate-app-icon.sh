#!/usr/bin/env bash
set -euo pipefail

# Regenerate the committed app icon outputs (Assets.car, AppIcon.icns, manifest.sha256,
# actool-version.txt) from Resources/AppIcon/AppIcon.icon. Needs Xcode 26 or later: older actool
# cannot compile the .icon format. Pass --output DIR to write the outputs somewhere else, for
# example a temporary directory used by the drift test; the default is Resources/AppIcon itself.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE_DIR="$ROOT/Resources/AppIcon"
OUTPUT_DIR="$SOURCE_DIR"

fail() {
  echo "generate-app-icon: $*" >&2
  exit 1
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --output)
      [[ $# -ge 2 ]] || fail '--output needs a directory'
      OUTPUT_DIR="$2"
      shift 2
      ;;
    *) fail "unknown argument: $1" ;;
  esac
done

# actool resolved a relative path against an earlier run's directory, so pass absolute paths only.
mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"
ICON_SOURCE="$SOURCE_DIR/AppIcon.icon"
[[ -f "$ICON_SOURCE/icon.json" ]] || fail "missing $ICON_SOURCE/icon.json"

version_plist="$(xcrun actool --version --output-format xml1)"
short_version="$(printf '%s' "$version_plist" | plutil -extract 'com\.apple\.actool\.version.short-bundle-version' raw -o - -)"
bundle_version="$(printf '%s' "$version_plist" | plutil -extract 'com\.apple\.actool\.version.bundle-version' raw -o - -)"
major="${short_version%%.*}"
[[ "$major" =~ ^[0-9]+$ ]] || fail "could not read the actool version: $short_version"
(( major >= 26 )) || fail "actool $short_version is too old; the .icon format needs Xcode 26 or later"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/needlbar-app-icon.XXXXXX")"
TMP_DIR="$(cd "$TMP_DIR" && pwd)"
trap 'rm -rf -- "$TMP_DIR"' EXIT

xcrun actool "$ICON_SOURCE" \
  --compile "$TMP_DIR" \
  --app-icon AppIcon \
  --platform macosx \
  --minimum-deployment-target 14.0 \
  --target-device mac \
  --standalone-icon-behavior all \
  --output-partial-info-plist "$TMP_DIR/partial.plist" >"$TMP_DIR/actool.log" 2>&1 \
  || { cat "$TMP_DIR/actool.log" >&2; fail 'actool failed'; }

[[ -f "$TMP_DIR/Assets.car" ]] || fail 'actool did not produce Assets.car'
[[ -f "$TMP_DIR/AppIcon.icns" ]] || fail 'actool did not produce AppIcon.icns'

# Structure asserts, so a silently degraded compile never reaches a commit.
python3 -I - "$TMP_DIR/Assets.car" "$TMP_DIR/AppIcon.icns" <<'PY' || fail 'structure check failed'
import json, struct, subprocess, sys

car, icns = sys.argv[1], sys.argv[2]
info = json.loads(subprocess.run(["assetutil", "--info", car], check=True, capture_output=True, text=True).stdout)
entries = [e for e in info if isinstance(e, dict)]

stacks = {e.get("Appearance") for e in entries if e.get("AssetType") == "IconImageStack"}
missing = {"NSAppearanceNameAqua", "NSAppearanceNameDarkAqua", "ISAppearanceTintable"} - stacks
if missing:
    sys.exit(f"IconImageStack missing for: {sorted(missing)}")

images = [e for e in entries if e.get("AssetType") == "Icon Image"]
if len(images) != 7:
    sys.exit(f"expected 7 Icon Image renditions, found {len(images)}")

data = open(icns, "rb").read()
if data[:4] != b"icns":
    sys.exit("AppIcon.icns has no icns header")
types, offset = set(), 8
while offset + 8 <= len(data):
    tag, length = data[offset:offset + 4].decode("ascii"), struct.unpack(">I", data[offset + 4:offset + 8])[0]
    types.add(tag)
    offset += length
expected = {"ic04", "ic05"} | {f"ic{n:02d}" for n in range(7, 15)}
if not expected <= types:
    sys.exit(f"icns types missing: {sorted(expected - types)}")
PY

install -m 644 "$TMP_DIR/Assets.car" "$OUTPUT_DIR/Assets.car"
install -m 644 "$TMP_DIR/AppIcon.icns" "$OUTPUT_DIR/AppIcon.icns"
printf 'actool %s (bundle-version %s)\n' "$short_version" "$bundle_version" >"$OUTPUT_DIR/actool-version.txt"

# Manifest over the sources and the outputs, paths relative to the output directory. When the
# output directory is not the source directory, the sources are copied beside the outputs so that
# `shasum -c` runs from one place.
if [[ "$OUTPUT_DIR" != "$SOURCE_DIR" ]]; then
  rm -rf -- "$OUTPUT_DIR/AppIcon.icon"
  cp -R "$ICON_SOURCE" "$OUTPUT_DIR/AppIcon.icon"
fi
(
  cd "$OUTPUT_DIR"
  find AppIcon.icon -type f | LC_ALL=C sort | xargs shasum -a 256 >manifest.sha256.tmp
  shasum -a 256 Assets.car AppIcon.icns actool-version.txt >>manifest.sha256.tmp
  mv manifest.sha256.tmp manifest.sha256
)
echo "generate-app-icon: wrote outputs to $OUTPUT_DIR"
