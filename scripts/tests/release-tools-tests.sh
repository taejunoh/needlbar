#!/usr/bin/env bash
set -euo pipefail

# Contract tests for scripts/release/*: each tool prints usage and fails non-zero on missing input,
# names the missing input, and works on a tiny fixture. No network, no signed bundle, no private data.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TOOLS="$ROOT/scripts/release"

fail() {
  echo "release-tools-tests: $*" >&2
  exit 1
}

temp_root="$(mktemp -d "${TMPDIR:-/tmp}/needlbar-release-tools-test.XXXXXX")"
cleanup() {
  local status=$?
  trap - EXIT INT TERM
  rm -rf -- "$temp_root"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Ruby parses UTF-8 documents; pin the encoding like the other script tests do.
ruby() {
  command ruby -Ku "$@"
}

# expect_fail NAME PATTERN CMD...: CMD exits non-zero and its output mentions PATTERN.
expect_fail() {
  local name="$1" pattern="$2" output status=0
  shift 2
  output="$("$@" 2>&1)" || status=$?
  [[ "$status" -ne 0 ]] || fail "$name: expected a non-zero exit"
  grep -F -- "$pattern" <<<"$output" >/dev/null || fail "$name: output does not mention '$pattern': $output"
  if grep -E 'KeyError|key not found|NoMethodError|Traceback|backtrace' <<<"$output" >/dev/null; then
    fail "$name: a raw exception leaked: $output"
  fi
}

# --- the files exist, the shell tool is executable, nothing is version- or machine-specific ---

[[ -x "$TOOLS/verify-bundle.sh" ]] || fail 'scripts/release/verify-bundle.sh is not executable'
for tool in render.rb release-evidence.rb cask-edit.py g1-summary.rb release-contract.rb record.rb; do
  [[ -f "$TOOLS/$tool" ]] || fail "missing scripts/release/$tool"
done
if grep -nE '0\.3\.[0-9]+|/Users/|release-v0|\.credentials|Keychain' "$TOOLS"/*; then
  fail 'scripts/release holds a hard-coded version, user path or credential name (lines above)'
fi

# --- verify-bundle.sh ---

expect_fail 'verify-bundle no args' 'usage:' "$TOOLS/verify-bundle.sh"
expect_fail 'verify-bundle no version' 'NEEDLBAR_VERSION' env -u NEEDLBAR_VERSION -u NEEDLBAR_BUILD "$TOOLS/verify-bundle.sh" "$temp_root"
expect_fail 'verify-bundle no build' 'NEEDLBAR_BUILD' env -u NEEDLBAR_BUILD NEEDLBAR_VERSION=9.9.9 "$TOOLS/verify-bundle.sh" "$temp_root"
expect_fail 'verify-bundle missing app' 'app bundle not found' env NEEDLBAR_VERSION=9.9.9 NEEDLBAR_BUILD=1 "$TOOLS/verify-bundle.sh" "$temp_root/Missing.app"
mkdir -p "$temp_root/Empty.app"
expect_fail 'verify-bundle no widget' 'widget extension not found' env NEEDLBAR_VERSION=9.9.9 NEEDLBAR_BUILD=1 "$TOOLS/verify-bundle.sh" "$temp_root/Empty.app"

# A bundle with matching versions but no icon files fails the icon check before any signature check.
icon_app="$temp_root/NoIcon.app"
mkdir -p "$icon_app/Contents/PlugIns/NeedlbarWidgetExtension.appex/Contents/MacOS" "$icon_app/Contents/MacOS"
for plist in "$icon_app/Contents/Info.plist" "$icon_app/Contents/PlugIns/NeedlbarWidgetExtension.appex/Contents/Info.plist"; do
  printf '<?xml version="1.0"?><plist version="1.0"><dict><key>CFBundleShortVersionString</key><string>9.9.9</string><key>CFBundleVersion</key><string>1</string><key>LSMinimumSystemVersion</key><string>14.0</string></dict></plist>' > "$plist"
done
printf 'int main(void) { return 0; }\n' | cc -arch arm64 -x c - -o "$temp_root/arm64-stub"
for exe in "$icon_app/Contents/MacOS/Needlbar" "$icon_app/Contents/MacOS/NeedlbarClaudeStatusLine" "$icon_app/Contents/PlugIns/NeedlbarWidgetExtension.appex/Contents/MacOS/NeedlbarWidgetExtension"; do
  install -m 755 "$temp_root/arm64-stub" "$exe"
done
expect_fail 'verify-bundle no icon' 'app icon check failed' env NEEDLBAR_VERSION=9.9.9 NEEDLBAR_BUILD=1 "$TOOLS/verify-bundle.sh" "$icon_app"

# --- render.rb ---

printf '%s\n' '# comment' 'ONE=first' '' 'TWO=a=b' > "$temp_root/evidence.env"
printf 'x @@ONE@@ y @@TWO@@ z @@ONE@@\n' > "$temp_root/template.txt"
ruby "$TOOLS/render.rb" "$temp_root/evidence.env" "$temp_root/template.txt" "$temp_root/out.txt"
[[ "$(cat "$temp_root/out.txt")" == 'x first y a=b z first' ]] || fail "render.rb output was: $(cat "$temp_root/out.txt")"

printf 'x @@ONE@@ @@G_SHORT@@ @@PREP_PR@@\n' > "$temp_root/template-missing.txt"
expect_fail 'render missing key' 'G_SHORT, PREP_PR' ruby "$TOOLS/render.rb" "$temp_root/evidence.env" "$temp_root/template-missing.txt" "$temp_root/out2.txt"
expect_fail 'render names evidence file' "$temp_root/evidence.env" ruby "$TOOLS/render.rb" "$temp_root/evidence.env" "$temp_root/template-missing.txt" "$temp_root/out2.txt"
[[ ! -e "$temp_root/out2.txt" ]] || fail 'render.rb wrote an output although a key was missing'
expect_fail 'render no args' 'usage:' ruby "$TOOLS/render.rb"
expect_fail 'render missing evidence file' 'evidence file not found' ruby "$TOOLS/render.rb" "$temp_root/none.env" "$temp_root/template.txt" "$temp_root/out3.txt"
printf 'NOEQUALS\n' > "$temp_root/bad.env"
expect_fail 'render bad line' 'KEY=value' ruby "$TOOLS/render.rb" "$temp_root/bad.env" "$temp_root/template.txt" "$temp_root/out3.txt"

# --- release-evidence.rb ---

cat > "$temp_root/release.json" <<'JSON'
{"id": 11, "tag_name": "v9.9.9", "draft": false, "prerelease": false, "published_at": "2030-01-02T03:04:05Z",
 "assets": [
  {"name": "Needlbar-macos-arm64.zip", "id": 21, "size": 1000, "digest": "sha256:aa"},
  {"name": "Needlbar-macos-arm64.zip.sha256", "id": 22, "size": 91, "digest": "sha256:bb"}]}
JSON
evidence="$(ruby "$TOOLS/release-evidence.rb" "$temp_root/release.json" v9.9.9)"
for expected in RELEASE_ID=11 PUBLISHED_AT=2030-01-02T03:04:05Z RELEASE_DATE=2030-01-02 ZIP_ASSET_ID=21 SHA_ASSET_ID=22 ZIP_BYTES=1000 SIDECAR_BYTES=91 ZIP_DIGEST=sha256:aa SIDECAR_DIGEST=sha256:bb; do
  grep -Fx -- "$expected" <<<"$evidence" >/dev/null || fail "release-evidence.rb did not print $expected"
done
# Release notes hold non-ASCII text; a shell without a UTF-8 locale must not stop the tool.
ruby -rjson -e 'r = JSON.parse(File.read(ARGV[0])); r["body"] = "\u2318Q \u2026"; File.binwrite(ARGV[1], JSON.generate(r))' \
  "$temp_root/release.json" "$temp_root/release-unicode.json"
[[ "$(env -u LANG -u LC_CTYPE LC_ALL=C ruby "$TOOLS/release-evidence.rb" "$temp_root/release-unicode.json" v9.9.9)" == "$evidence" ]] ||
  fail 'release-evidence.rb failed on non-ASCII notes in the C locale'
expect_fail 'release-evidence no args' 'usage:' ruby "$TOOLS/release-evidence.rb"
expect_fail 'release-evidence missing file' 'file not found' ruby "$TOOLS/release-evidence.rb" "$temp_root/none.json"
expect_fail 'release-evidence wrong tag' 'expected "v1.0.0"' ruby "$TOOLS/release-evidence.rb" "$temp_root/release.json" v1.0.0
sed 's/"published_at": "[^"]*",//' "$temp_root/release.json" > "$temp_root/release-missing.json"
expect_fail 'release-evidence missing field' 'published_at' ruby "$TOOLS/release-evidence.rb" "$temp_root/release-missing.json"
printf 'not json\n' > "$temp_root/release-bad.json"
expect_fail 'release-evidence bad json' 'not valid JSON' ruby "$TOOLS/release-evidence.rb" "$temp_root/release-bad.json"
sed 's/"draft": false/"draft": true/' "$temp_root/release.json" > "$temp_root/release-draft.json"
expect_fail 'release-evidence draft' 'draft or prerelease' ruby "$TOOLS/release-evidence.rb" "$temp_root/release-draft.json"
sed 's/zip.sha256/zip.sig/' "$temp_root/release.json" > "$temp_root/release-assets.json"
expect_fail 'release-evidence assets' 'unexpected assets' ruby "$TOOLS/release-evidence.rb" "$temp_root/release-assets.json"

# --- cask-edit.py ---

old_sha="$(printf '%064d' 0)"
new_sha="$(printf 'a%.0s' $(seq 1 64))"
cat > "$temp_root/needlbar.rb" <<CASK
cask "needlbar" do
  version "1.2.3"
  sha256 "$old_sha"

  url "https://example.invalid/Needlbar-macos-arm64.zip"
end
CASK
cp "$temp_root/needlbar.rb" "$temp_root/needlbar.orig"
python3 -I "$TOOLS/cask-edit.py" "$temp_root/needlbar.rb" 1.2.4 "$new_sha" 1.2.3 "$old_sha" >/dev/null
grep -Fx '  version "1.2.4"' "$temp_root/needlbar.rb" >/dev/null || fail 'cask-edit.py did not set the version'
grep -Fx "  sha256 \"$new_sha\"" "$temp_root/needlbar.rb" >/dev/null || fail 'cask-edit.py did not set the sha256'
[[ "$(diff "$temp_root/needlbar.orig" "$temp_root/needlbar.rb" | grep -c '^[<>]')" -eq 4 ]] || fail 'cask-edit.py changed more than the two lines'
expect_fail 'cask-edit no args' 'usage:' python3 -I "$TOOLS/cask-edit.py"
expect_fail 'cask-edit bad version' 'NEW_VERSION' python3 -I "$TOOLS/cask-edit.py" "$temp_root/needlbar.rb" nope "$new_sha"
expect_fail 'cask-edit bad sha' 'ZIP_SHA' python3 -I "$TOOLS/cask-edit.py" "$temp_root/needlbar.rb" 1.2.5 abc
expect_fail 'cask-edit missing file' 'Cask file not found' python3 -I "$TOOLS/cask-edit.py" "$temp_root/none.rb" 1.2.5 "$new_sha"
expect_fail 'cask-edit old version guard' 'not 1.0.0' python3 -I "$TOOLS/cask-edit.py" "$temp_root/needlbar.rb" 1.2.5 "$new_sha" 1.0.0 "$new_sha"
expect_fail 'cask-edit old sha guard' 'has sha256' python3 -I "$TOOLS/cask-edit.py" "$temp_root/needlbar.rb" 1.2.5 "$new_sha" 1.2.4 "$old_sha"
expect_fail 'cask-edit old version without sha' 'expected 3 arguments' python3 -I "$TOOLS/cask-edit.py" "$temp_root/needlbar.rb" 1.2.5 "$new_sha" 1.2.4

# --- record.rb ---

# write_evidence FILE N VERSION BUILD: a complete evidence file whose values differ for every N.
write_evidence() {
  local file="$1" n="$2" version="$3" build="$4" c zip sidecar
  c="$(printf '%s' abcdef | cut -c "$n")"
  zip="$(printf "$c%.0s" $(seq 1 64))"
  sidecar="$(printf '%s  Needlbar-macos-arm64.zip\n' "$zip" | shasum -a 256 | cut -d' ' -f1)"
  cat > "$file" <<EVIDENCE
VERSION=$version
BUILD=$build
G=$(printf "$c%.0s" $(seq 1 40))
TAGLESS_RUN=100$n
TAGGED_RUN=200$n
RELEASE_ID=300$n
PUBLISHED_AT=2030-01-0${n}T01:02:03Z
ZIP_ASSET_ID=400$n
SHA_ASSET_ID=500$n
ZIP_BYTES=6000$n
SIDECAR_BYTES=91
ZIP_DIGEST=sha256:$zip
SIDECAR_DIGEST=sha256:$sidecar
ZIP_SHA=$zip
SIDECAR_SHA=$sidecar
CASK_COMMIT=$(printf "$c%.0s" $(seq 1 7))
EVIDENCE
}
record_versions() {
  ruby -rjson -e 'puts JSON.parse(File.read(ARGV[0]))["releases"].map { |r| r["version"] }.join(" ")' "$1"
}
data="$temp_root/data.json"
printf '{"schema": 1, "releases": []}\n' > "$data"
expect_fail 'record no args' 'usage:' ruby "$TOOLS/record.rb"
expect_fail 'record missing evidence' 'evidence file not found' ruby "$TOOLS/record.rb" "$temp_root/none.env" "$data"
write_evidence "$temp_root/r1.env" 1 1.2.9 29
expect_fail 'record missing data file' 'data file not found' ruby "$TOOLS/record.rb" "$temp_root/r1.env" "$temp_root/none.json"
grep -vE '^(G|ZIP_SHA)=' "$temp_root/r1.env" > "$temp_root/r1-missing.env"
expect_fail 'record missing keys' 'no value for G, ZIP_SHA' ruby "$TOOLS/record.rb" "$temp_root/r1-missing.env" "$data"
sed 's/^ZIP_DIGEST=sha256:./ZIP_DIGEST=sha256:0/' "$temp_root/r1.env" > "$temp_root/r1-digest.env"
expect_fail 'record digest mismatch' 'ZIP_SHA does not match ZIP_DIGEST' ruby "$TOOLS/record.rb" "$temp_root/r1-digest.env" "$data"
sed 's/^BUILD=.*/BUILD=0/' "$temp_root/r1.env" > "$temp_root/r1-build.env"
expect_fail 'record malformed build' 'build is malformed' ruby "$TOOLS/record.rb" "$temp_root/r1-build.env" "$data"
[[ "$(record_versions "$data")" == '' ]] || fail 'record.rb wrote the data file although it refused'

output="$(ruby "$TOOLS/record.rb" "$temp_root/r1.env" "$data")"
grep -F 'left out TAG_OBJECT, CI_RUN, TAGLESS_ZIP_SHA, CDHASH_HOST, CDHASH_WIDGET' <<<"$output" >/dev/null ||
  fail "record.rb did not name the optional keys it left out: $output"
write_evidence "$temp_root/r2.env" 2 1.2.10 30
ruby "$TOOLS/record.rb" "$temp_root/r2.env" "$data" >/dev/null
[[ "$(record_versions "$data")" == '1.2.9 1.2.10' ]] || fail "record.rb did not append: $(record_versions "$data")"
[[ "$(tail -c 2 "$data" | od -An -c | tr -d ' ')" == '}\n' ]] || fail 'record.rb did not end the file with a newline'
grep -Fx '      "version": "1.2.10",' "$data" >/dev/null || fail 'record.rb did not write 2-space JSON'
expect_fail 'record lower version' 'VERSION 1.2.9 is not newer than v1.2.10' ruby "$TOOLS/record.rb" "$temp_root/r1.env" "$data"
sed 's/^G=.*/G=0123456789012345678901234567890123456789/' "$temp_root/r2.env" > "$temp_root/r2-g.env"
expect_fail 'record rerun with another G' 'different G' ruby "$TOOLS/record.rb" "$temp_root/r2-g.env" "$data"
sed 's/^RELEASE_ID=.*/RELEASE_ID=1/' "$temp_root/r2.env" > "$temp_root/r2-id.env"
expect_fail 'record rerun with another release' 'different RELEASE_ID' ruby "$TOOLS/record.rb" "$temp_root/r2-id.env" "$data"
sed 's/^ZIP_BYTES=.*/ZIP_BYTES=777/' "$temp_root/r2.env" > "$temp_root/r2-again.env"
ruby "$TOOLS/record.rb" "$temp_root/r2-again.env" "$data" >/dev/null
[[ "$(record_versions "$data")" == '1.2.9 1.2.10' ]] || fail "record.rb rerun did not replace: $(record_versions "$data")"
grep -Fx '      "zip_bytes": "777",' "$data" >/dev/null || fail 'record.rb rerun did not write the new value'
! compgen -G "$temp_root/data.json.tmp*" >/dev/null || fail 'record.rb left a temporary file beside the data file'
write_evidence "$temp_root/r3.env" 3 1.2.11 31
ruby "$TOOLS/record.rb" "$temp_root/r3.env" "$data" >/dev/null
[[ "$(record_versions "$data")" == '1.2.10 1.2.11' ]] || fail "record.rb kept more than the newest two: $(record_versions "$data")"

# --- g1-summary.rb ---

expect_fail 'g1-summary no args' 'usage:' ruby "$TOOLS/g1-summary.rb"
expect_fail 'g1-summary no capture start' '--capture-start' env -u NEEDLBAR_G1_CAPTURE_START ruby "$TOOLS/g1-summary.rb" "$temp_root/none.ndjson"
expect_fail 'g1-summary bad capture start' 'ISO 8601' ruby "$TOOLS/g1-summary.rb" --capture-start yesterday "$temp_root/none.ndjson"
expect_fail 'g1-summary missing file' 'file not found' ruby "$TOOLS/g1-summary.rb" --capture-start 2030-01-01T00:00:00Z "$temp_root/none.ndjson"
cat > "$temp_root/g1.ndjson" <<'NDJSON'
{"timestamp":"2030-01-01 00:05:00.000000+0000","eventMessage":"quotaRefresh trigger=startup phase=started"}
{"timestamp":"2030-01-01 00:05:09.000000+0000","eventMessage":"quotaRefresh trigger=startup phase=completed outcome=success"}
not json
NDJSON
# g1-summary counts a file's mtime as capture time, so pin it next to the events.
TZ=UTC touch -t 203001010100 "$temp_root/g1.ndjson"
status=0
output="$(ruby "$TOOLS/g1-summary.rb" --capture-start 2030-01-01T00:00:00Z "$temp_root/g1.ndjson" 2>&1)" || status=$?
[[ "$status" -eq 4 ]] || fail "g1-summary.rb on a short capture should exit 4, got $status: ${output:0:400}"
grep -Fx 'G1_STARTS_STARTUP=1' <<<"$output" >/dev/null || fail "g1-summary.rb did not count the startup run: ${output:0:400}"
grep -Fx 'G1_VIOLATIONS=0' <<<"$output" >/dev/null || fail "g1-summary.rb reported violations: ${output:0:400}"

echo 'release tools contracts passed'
