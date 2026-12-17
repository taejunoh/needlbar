#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
SCRIPT_UNDER_TEST="$ROOT/scripts/notarize-app.sh"
temp_root="$(mktemp -d "${TMPDIR:-/tmp}/needlbar-notarize-test.XXXXXX")"
fake_bin="$temp_root/fake-bin"

cleanup() {
  local status=$?
  trap - EXIT INT TERM
  rm -rf -- "$temp_root"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

[[ -x "$SCRIPT_UNDER_TEST" ]] || {
  echo "notarize-app-tests: missing executable script: $SCRIPT_UNDER_TEST" >&2
  exit 1
}

for forbidden in NEEDLBAR_ACCEPTANCE_DRIVER package-acceptance-app.sh Fixtures/acceptance --acceptance-fixture; do
  ! grep -F -- "$forbidden" "$ROOT/.github/workflows/release.yml" >/dev/null ||
    fail "release workflow contains acceptance-only marker: $forbidden"
done

fail() {
  echo "notarize-app-tests: $*" >&2
  exit 1
}

# Inline Ruby programs contain non-ASCII text (for example an em dash) and read
# UTF-8 documents. Without a UTF-8 locale Ruby parses stdin scripts as US-ASCII,
# so pin source and external encodings to UTF-8 for every invocation (-Ku).
ruby() {
  command ruby -Ku "$@"
}

# Regression guard: the same invocation path must work with the locale unset.
(
  unset LANG LC_ALL LC_CTYPE
  ruby - "$ROOT/README.md" <<'RUBY'
abort 'ruby must parse non-ASCII source as UTF-8' unless "\u2014" == "—"
abort 'ruby must read external files as UTF-8' unless File.read(ARGV.fetch(0)).encoding == Encoding::UTF_8
RUBY
) || fail "ruby does not use UTF-8 source and external encodings when the locale is unset"

mkdir -p "$fake_bin"

cat > "$fake_bin/security" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

record_stage() {
  printf '%s\n' "$1" >> "$FAKE_COMMAND_LOG"
}

case "$1" in
  list-keychains)
    if [[ "${FAKE_EMPTY_KEYCHAIN_LIST:-}" == 1 ]]; then exit 0; fi
    if [[ " $* " == *' -s '* && " $* " == *'signing.keychain-db'* ]]; then record_stage security:set-list
    elif [[ " $* " == *' -s '* ]]; then record_stage security:restore-list
    else
      printf '    "/fake/original.keychain-db"\n'
      [[ "${FAKE_MALFORMED_KEYCHAIN_LIST:-}" != 1 ]] || printf 'malformed keychain record\n'
    fi ;;
  create-keychain) record_stage security:create-keychain ;;
  import) record_stage security:import ;;
  delete-keychain) record_stage security:delete-keychain ;;
  find-identity)
    printf '  1) ABCDEF0123456789 "%s"\n' \
      "${FAKE_SECURITY_IDENTITIES:-Developer ID Application: Test Signer (3BMF4LM6TM)}" ;;
  set-keychain-settings|unlock-keychain|set-key-partition-list) : ;;
  *) exit 64 ;;
esac
EOF

cat > "$fake_bin/codesign" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

record_stage() { printf '%s\n' "$1" >> "$FAKE_COMMAND_LOG"; }
if [[ "${1:-}" == --force ]]; then
  [[ "$*" == *'--options runtime --timestamp'* ]] || exit 81
  target="${@: -1}"
  entitlements=''
  previous=''
  for argument in "$@"; do
    if [[ "$previous" == --entitlements ]]; then entitlements="$argument"; fi
    previous="$argument"
  done
  if [[ "$target" == *NeedlbarClaudeStatusLine ]]; then
    [[ -z "$entitlements" ]] || exit 85
  else
    [[ -f "$entitlements" ]] || exit 83
  fi
  record_stage codesign:sign
  record_stage "codesign:sign:$target"
  if [[ "$target" == *NeedlbarWidgetExtension.appex ]]; then
    cp "$entitlements" "$FAKE_STATE_DIR/widget-entitlements"
  elif [[ "$target" == *NeedlbarClaudeStatusLine ]]; then
    [[ -x "$target" ]] || exit 86
  elif [[ "$target" == *Needlbar.app ]]; then
    cp "$entitlements" "$FAKE_STATE_DIR/host-entitlements"
  else
    exit 84
  fi
elif [[ "${1:-}" == --verify ]]; then
  record_stage codesign:verify
  record_stage "codesign:verify:${@: -1}"
elif [[ "${1:-}" == --display ]]; then
  record_stage codesign:display
  printf 'Authority=Developer ID Application: Test Signer (3BMF4LM6TM)\n'
  printf 'TeamIdentifier=%s\n' "${FAKE_CODESIGN_TEAM_ID-3BMF4LM6TM}"
  printf 'Runtime Version=%s\n' "${FAKE_CODESIGN_RUNTIME-14.0.0}"
else
  exit 64
fi
EOF

cat > "$fake_bin/xcrun" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

record_stage() {
  printf '%s\n' "$1" >> "$FAKE_COMMAND_LOG"
}

case "$1" in
  notarytool)
    [[ "$2" == submit && -f "$3" ]] || exit 64
    record_stage xcrun:notarytool-submit
    [[ "${FAKE_NOTARY_STDERR_CANARY:-}" == '' ]] || printf '%s\n' "$FAKE_NOTARY_STDERR_CANARY" >&2
    [[ "${FAKE_NOTARY_FAIL:-}" != 1 ]] || exit 71
    if [[ -n "${FAKE_NOTARY_SIGNAL:-}" ]]; then
      case "$FAKE_NOTARY_SIGNAL" in
        INT|TERM) kill "-$FAKE_NOTARY_SIGNAL" "$PPID" ;;
        *) exit 64 ;;
      esac
    fi ;;
  stapler)
    if [[ "$2" == staple ]]; then record_stage xcrun:stapler-staple; [[ "${FAKE_STAPLE_FAIL:-}" != 1 ]] || exit 72
    elif [[ "$2" == validate ]]; then record_stage xcrun:stapler-validate; [[ "${FAKE_STAPLER_VALIDATE_FAIL:-}" != 1 ]] || exit 73
    else exit 64; fi ;;
  *) exit 64 ;;
esac
EOF

cat > "$fake_bin/spctl" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

record_stage() {
  printf '%s\n' "$1" >> "$FAKE_COMMAND_LOG"
}

count=0; [[ ! -f "$FAKE_STATE_DIR/spctl-count" ]] || count="$(<"$FAKE_STATE_DIR/spctl-count")"
count=$((count + 1)); printf '%s\n' "$count" > "$FAKE_STATE_DIR/spctl-count"
record_stage spctl:assess
if [[ "${FAKE_SPCTL_FAIL:-}" == 1 ]] || { [[ "${FAKE_EXTRACTED_SPCTL_FAIL:-}" == 1 ]] && [[ "$count" -eq 2 ]]; }; then
  exit 74
fi
EOF

cat > "$fake_bin/zip" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

record_stage() {
  printf '%s\n' "$1" >> "$FAKE_COMMAND_LOG"
}

[[ "$1" == '-qryX' && "$3" == 'Needlbar.app' ]] || exit 64
output_path="$2"
case "$output_path" in
  */notarization-submission.zip) record_stage zip:submission ;;
  */.needlbar-final.*.zip)
    record_stage zip:final
    printf '%s\n' "$output_path" > "$FAKE_STATE_DIR/candidate-path" ;;
  *) exit 64 ;;
esac
printf '%s\n' "$PWD/Needlbar.app" > "$output_path"
EOF

cat > "$fake_bin/ditto" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

record_stage() {
  printf '%s\n' "$1" >> "$FAKE_COMMAND_LOG"
}

[[ "$1" == '-x' && "$2" == '-k' ]] || exit 64
archive_path="$3"
destination="$4"
record_stage ditto:extract
source_app="$(<"$archive_path")"
mkdir -p "$destination"
cp -R "$source_app" "$destination/Needlbar.app"
EOF

cat > "$fake_bin/base64" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

record_stage() {
  printf '%s\n' "$1" >> "$FAKE_COMMAND_LOG"
}

cat
EOF

cat > "$fake_bin/uuidgen" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

record_stage() {
  printf '%s\n' "$1" >> "$FAKE_COMMAND_LOG"
}

printf '%s\n' '00000000-0000-0000-0000-000000000000'
EOF

cat > "$fake_bin/shasum" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

record_stage() {
  printf '%s\n' "$1" >> "$FAKE_COMMAND_LOG"
}

[[ "${1:-}" == '-a' && "${2:-}" == '256' ]] || exit 64
if [[ "${3:-}" == '-c' ]]; then
  check_file="${4:-}"
  [[ -f "$check_file" ]] || exit 64
  line="$(cat "$check_file")"
  [[ "$line" =~ ^([[:xdigit:]]{64})[[:space:]][[:space:]](.+)$ ]] || exit 65
  [[ "${BASH_REMATCH[1],,}" == "$(printf '%064x' 0)" ]] || exit 66
  checked_archive="$(dirname "$check_file")/${BASH_REMATCH[2]}"
  [[ -f "$checked_archive" ]] || exit 67
  [[ -f "${FAKE_STATE_DIR:-}/shasum-input" ]] || exit 69
  cmp -s "$checked_archive" "$FAKE_STATE_DIR/shasum-input" || exit 70
  record_stage shasum:check
  printf '%s: OK\n' "${BASH_REMATCH[2]}"
else
  archive_path="${3:-}"
  [[ -f "$archive_path" ]] || exit 64
  [[ "$archive_path" != */Needlbar-macos-arm64.zip ]] || exit 68
  [[ -d "${FAKE_STATE_DIR:-}" ]] || exit 71
  cp "$archive_path" "$FAKE_STATE_DIR/shasum-input"
  record_stage shasum:sha256
  printf '%064x  %s\n' 0 "$(basename "$archive_path")"
fi
EOF

cat > "$fake_bin/mv" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

record_stage() {
  printf '%s\n' "$1" >> "$FAKE_COMMAND_LOG"
}

destination="${@: -1}"
case "$destination" in
  */Needlbar-macos-arm64.zip) record_stage install:zip ;;
  */Needlbar-macos-arm64.zip.sha256) record_stage install:checksum ;;
esac
exec /bin/mv "$@"
EOF

chmod 755 "$fake_bin/security" "$fake_bin/codesign" "$fake_bin/xcrun" \
  "$fake_bin/spctl" "$fake_bin/zip" "$fake_bin/ditto" "$fake_bin/base64" "$fake_bin/uuidgen" \
  "$fake_bin/shasum" "$fake_bin/mv"

for fake_tool in "$fake_bin"/*; do
  bash -n "$fake_tool" || fail "generated fake tool failed syntax check: $fake_tool"
done

fake_bin_without_shasum="$temp_root/fake-bin-without-shasum"
mkdir -p "$fake_bin_without_shasum"
for fake_tool in "$fake_bin"/*; do
  [[ "$(basename "$fake_tool")" == shasum ]] && continue
  ln -s "$fake_tool" "$fake_bin_without_shasum/$(basename "$fake_tool")"
done
ln -s /usr/bin/mktemp "$fake_bin_without_shasum/mktemp"
ln -s "$(command -v bash)" "$fake_bin_without_shasum/bash"
ln -s "$(command -v dirname)" "$fake_bin_without_shasum/dirname"
ln -s "$(command -v rm)" "$fake_bin_without_shasum/rm"
for real_tool in cat cp chmod sed grep awk basename mkdir; do
  ln -s "$(command -v "$real_tool")" "$fake_bin_without_shasum/$real_tool"
done

PATH="$fake_bin_without_shasum" /usr/bin/env bash -c '[[ -n "$BASH_VERSION" ]]' ||
  fail 'hermetic PATH could not start bash through /usr/bin/env'

fake_checksum_input="$temp_root/fake.zip"
fake_checksum_sidecar="$temp_root/fake.zip.sha256"
fake_checksum_log="$temp_root/fake-shasum.log"
fake_checksum_state="$temp_root/fake-shasum-state"
printf '%s\n' fake-archive > "$fake_checksum_input"
mkdir -p "$fake_checksum_state"
: > "$fake_checksum_log"
generated_checksum="$(FAKE_COMMAND_LOG="$fake_checksum_log" FAKE_STATE_DIR="$fake_checksum_state" "$fake_bin/shasum" -a 256 "$fake_checksum_input" | awk '{print $1}')"
[[ "$generated_checksum" =~ ^[[:xdigit:]]{64}$ ]] || fail 'fake shasum did not generate a 64-hex digest'
printf '%s  fake.zip\n' "$generated_checksum" > "$fake_checksum_sidecar"
FAKE_COMMAND_LOG="$fake_checksum_log" FAKE_STATE_DIR="$fake_checksum_state" "$fake_bin/shasum" -a 256 -c "$fake_checksum_sidecar" >/dev/null ||
  fail 'fake shasum checksum verification fixture failed'
printf '%s\n' mutated-archive > "$fake_checksum_input"
if FAKE_COMMAND_LOG="$fake_checksum_log" FAKE_STATE_DIR="$fake_checksum_state" "$fake_bin/shasum" -a 256 -c "$fake_checksum_sidecar" >/dev/null 2>&1; then
  fail 'fake shasum accepted a mutated archive'
fi
printf '%s\n' replacement-archive > "$fake_checksum_input.replacement"
mv "$fake_checksum_input.replacement" "$fake_checksum_input"
if FAKE_COMMAND_LOG="$fake_checksum_log" FAKE_STATE_DIR="$fake_checksum_state" "$fake_bin/shasum" -a 256 -c "$fake_checksum_sidecar" >/dev/null 2>&1; then
  fail 'fake shasum accepted a replacement archive'
fi
printf '%s\n' fake-archive > "$fake_checksum_input"
FAKE_COMMAND_LOG="$fake_checksum_log" FAKE_STATE_DIR="$fake_checksum_state" "$fake_bin/shasum" -a 256 -c "$fake_checksum_sidecar" >/dev/null ||
  fail 'fake shasum did not recover after restoring the archive'
grep -Fx shasum:sha256 "$fake_checksum_log" >/dev/null || fail 'fake shasum generation stage was not logged'
grep -Fx shasum:check "$fake_checksum_log" >/dev/null || fail 'fake shasum check stage was not logged'

new_case() {
  case_root="$(mktemp -d "$temp_root/case.XXXXXX")"
  mkdir -p "$case_root/repo/scripts" "$case_root/repo/dist/Needlbar.app/Contents/MacOS" \
    "$case_root/repo/Resources" \
    "$case_root/repo/WidgetExtension" \
    "$case_root/repo/dist/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex/Contents/MacOS" \
    "$case_root/private-temp" "$case_root/state"
  cp "$SCRIPT_UNDER_TEST" "$case_root/repo/scripts/notarize-app.sh"
  cp "$ROOT/Resources/NeedlbarHostWidget.entitlements" "$case_root/repo/Resources/NeedlbarHostWidget.entitlements"
  cp "$ROOT/WidgetExtension/NeedlbarWidgetExtension.entitlements" "$case_root/repo/WidgetExtension/NeedlbarWidgetExtension.entitlements"
  chmod 755 "$case_root/repo/scripts/notarize-app.sh"
  : > "$case_root/repo/dist/Needlbar.app/Contents/MacOS/Needlbar"
  printf '%s\n' synthetic-helper > "$case_root/repo/dist/Needlbar.app/Contents/MacOS/NeedlbarClaudeStatusLine"
  chmod 755 "$case_root/repo/dist/Needlbar.app/Contents/MacOS/NeedlbarClaudeStatusLine"
  cat > "$case_root/repo/dist/Needlbar.app/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>NeedlbarAppGroupIdentifier</key><string>TESTTEAMID.com.taejunoh.needlbar</string>
</dict></plist>
EOF
  cat > "$case_root/repo/dist/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>NeedlbarAppGroupIdentifier</key><string>TESTTEAMID.com.taejunoh.needlbar</string>
</dict></plist>
EOF
  printf '%s\n' synthetic-widget > "$case_root/repo/dist/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex/Contents/MacOS/NeedlbarWidgetExtension"
  chmod 755 "$case_root/repo/dist/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex/Contents/MacOS/NeedlbarWidgetExtension"
  printf '%s\n' 'original-ad-hoc-zip' > "$case_root/repo/dist/Needlbar-macos-arm64.zip"
  : > "$case_root/commands.log"
}

run_case_exec() {
  local omitted_name="${1:-}"
  cd "$ROOT"
  export PATH="$fake_bin:$PATH"
  if [[ "${OMIT_FAKE_SHASUM:-}" == 1 ]]; then
    export PATH="$fake_bin_without_shasum"
  fi
  export FAKE_COMMAND_LOG="$case_root/commands.log"
  export FAKE_STATE_DIR="$case_root/state"
  export NEEDLBAR_NOTARIZE_APP_PATH="$case_root/repo/dist/Needlbar.app"
  export NEEDLBAR_NOTARIZE_ZIP_PATH="$case_root/repo/dist/Needlbar-macos-arm64.zip"
  export NEEDLBAR_NOTARIZE_TEMP_PARENT="$case_root/private-temp"
  export DEVELOPER_ID_APPLICATION='Developer ID Application: Test Signer (3BMF4LM6TM)'
  export DEVELOPER_ID_APPLICATION_CERTIFICATE='P12-CANARY-DO-NOT-LOG'
  export DEVELOPER_ID_APPLICATION_CERTIFICATE_PASSWORD='P12-PASSWORD-CANARY-DO-NOT-LOG'
  export APPLE_ID='APPLE-ID-CANARY-DO-NOT-LOG'
  export APPLE_TEAM_ID='3BMF4LM6TM'
  export APPLE_APP_SPECIFIC_PASSWORD='NOTARY-PASSWORD-CANARY-DO-NOT-LOG'
  if [[ -n "$omitted_name" ]]; then unset "$omitted_name"; fi
  exec "$case_root/repo/scripts/notarize-app.sh"
}

invoke_case() {
  local omitted_name="${1:-}"
  set +e
  ( run_case_exec "$omitted_name" ) > "$case_root/output.txt" 2>&1
  status=$?
  set -e
  return "$status"
}

assert_no_canary() {
  local scan_root="$1"
  local canary
  for canary in \
    'P12-CANARY-DO-NOT-LOG' \
    'P12-PASSWORD-CANARY-DO-NOT-LOG' \
    'APPLE-ID-CANARY-DO-NOT-LOG' \
    'NOTARY-PASSWORD-CANARY-DO-NOT-LOG'; do
    ! grep -R -F -- "$canary" "$scan_root" >/dev/null 2>&1 ||
      fail "credential canary surfaced: $canary"
  done
}

assert_private_cleanup() {
  local case_root="$1"
  local final_zip="$case_root/repo/dist/Needlbar-macos-arm64.zip"
  ! find "$case_root/private-temp" -mindepth 1 -maxdepth 1 -print -quit | grep -q . ||
    fail "temporary notarization paths remained for $case_root"
  grep -Fx 'security:restore-list' "$case_root/commands.log" >/dev/null || fail 'keychain list was not restored'
  grep -Fx 'security:delete-keychain' "$case_root/commands.log" >/dev/null || fail 'temporary keychain was not deleted'
  if [[ -f "$case_root/state/candidate-path" ]]; then
    candidate_path="$(<"$case_root/state/candidate-path")"
    [[ ! -e "$candidate_path" ]] || fail "candidate ZIP remained: $candidate_path"
  fi
  ! find "$(dirname "$final_zip")" -maxdepth 1 -name '.needlbar-final.*.zip' -print -quit | grep -q . ||
    fail 'same-directory candidate ZIP remained'
}

assert_original_zip() {
  local zip_parent
  zip_parent="$(dirname "$case_root/repo/dist/Needlbar-macos-arm64.zip")"
  [[ "$(<"$case_root/repo/dist/Needlbar-macos-arm64.zip")" == original-ad-hoc-zip ]] ||
    fail 'final ZIP was replaced before validation completed'
  [[ ! -e "$case_root/repo/dist/Needlbar-macos-arm64.zip.sha256" ]] ||
    fail 'failure case created checksum sidecar'
  ! find "$zip_parent" -maxdepth 1 -name '.needlbar-checksum.*.sha256' -print -quit | grep -q . ||
    fail 'failure case left checksum candidate'
}

assert_stage_present() {
  grep -Fx "$2" "$1/commands.log" >/dev/null || fail "missing command stage: $2"
}

assert_stage_absent() {
  ! grep -Fx "$2" "$1/commands.log" >/dev/null || fail "unexpected command stage: $2"
}

assert_stage_subsequence() {
  local case_root="$1"
  local stage expected_index=0
  local expected_stages=(
    security:create-keychain
    security:import
    codesign:sign
    codesign:verify
    codesign:display
    zip:submission
    xcrun:notarytool-submit
    xcrun:stapler-staple
    xcrun:stapler-validate
    spctl:assess
    zip:final
    ditto:extract
    codesign:verify
    xcrun:stapler-validate
    spctl:assess
    shasum:sha256
    install:zip
    install:checksum
    security:restore-list
    security:delete-keychain
  )

  while IFS= read -r stage; do
    if [[ "$stage" == "${expected_stages[$expected_index]}" ]]; then
      expected_index=$((expected_index + 1))
      [[ "$expected_index" -lt "${#expected_stages[@]}" ]] || return 0
    fi
  done < "$case_root/commands.log"

  fail "safe command sequence did not include: ${expected_stages[$expected_index]}"
}

assert_no_value() {
  local scan_root="$1"
  local value="$2"
  ! grep -R -F -- "$value" "$scan_root" >/dev/null 2>&1 ||
    fail "sensitive value surfaced: $value"
}

release_validation_status_contract_is_valid() {
  local status_file="$1"
  ruby - "$status_file" <<'RUBY'
status_path = ARGV.fetch(0)
document = File.read(status_path)
match = document.match(/^## Release Validation Continuation — 2026-08-27\n(.*?)(?=^## |\z)/m)
abort 'documentation contract: missing release validation continuation section' unless match

section = match[1].gsub(/\s+/, ' ').strip
required_facts = [
  'The reusable fake-tested `scripts/notarize-app.sh` and split `.github/workflows/release.yml` validate/publish workflow are implemented.',
  'Manual dispatch is tagless and produces only an Actions artifact',
  '`validate` is read-only, while `publish` is write-enabled only for future `v*` push tags',
  'This implementation did not configure or read a protected GitHub Environment secret.',
  'No real notarization, stapling, Gatekeeper acceptance, merge to `main`, tag, public GitHub Release, or distribution is claimed here.',
  'The next gate is merge to `main`, authorized protected Environment setup outside chat, then tagless manual validation.'
]

required_facts.each do |fact|
  abort "documentation contract: continuation is missing #{fact.inspect}" unless section.include?(fact)
end
RUBY
}

release_preparation_status_contract_is_valid() {
  local status_file="$1"
  ruby - "$status_file" <<'RUBY'
status_path = ARGV.fetch(0)
document = File.read(status_path)
match = document.match(/^## v0.2.2 Public Release Preparation — 2026-09-01\n(.*?)(?=^## |\z)/m)
abort 'documentation contract: missing v0.2.2 public release preparation section' unless match

section = match[1].gsub(/\s+/, ' ').strip
required_facts = [
  'This records preparation only: no v0.2.2 tag, GitHub Release, public download, or public notarization claim has been made.',
  'adds the reviewed future-download copy'
]
required_facts.each do |fact|
  abort "documentation contract: preparation is missing #{fact.inspect}" unless section.include?(fact)
end
RUBY
}

published_state_contract_is_valid() {
  local readme_file="$1"
  local status_file="$2"

  if grep -F 'Needlbar is currently unreleased.' "$readme_file" >/dev/null; then
    echo 'documentation contract: README contains stale unreleased availability claim' >&2
    return 1
  fi
  if grep -F 'No public GitHub Release or notarized download is available yet.' "$readme_file" >/dev/null; then
    echo 'documentation contract: README contains stale no-public-download claim' >&2
    return 1
  fi

  grep -F '[Download Needlbar v0.2.2 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.2.2/Needlbar-macos-arm64.zip)' "$readme_file" >/dev/null ||
    { echo 'documentation contract: README missing exact v0.2.2 download link' >&2; return 1; }
  grep -F 'ad-hoc signed and is not a substitute' "$readme_file" >/dev/null ||
    { echo 'documentation contract: README missing ad-hoc package caveat' >&2; return 1; }
  grep -F 'Native signed macOS 14 arm64 Widget Gallery/App Group and notification-permission acceptance still require external evidence; the local macOS 26 build is not that acceptance.' "$readme_file" >/dev/null ||
    { echo 'documentation contract: README missing native macOS 14 acceptance caveat' >&2; return 1; }
  grep -F 'Needlbar does not use Cursor credentials, cookies, private endpoints, or remote usage hydration.' "$readme_file" >/dev/null ||
    { echo 'documentation contract: README missing Cursor privacy boundary' >&2; return 1; }

  if grep -Fx '## v0.2.2 Public Release Record — 2026-09-01' "$status_file" >/dev/null; then
    if grep -F 'The future public artifact will be Developer ID-signed and notarized.' "$readme_file" >/dev/null; then
      echo 'documentation contract: post-public README contains future signing wording' >&2
      return 1
    fi
    grep -F 'The public artifact is Developer ID-signed and notarized.' "$readme_file" >/dev/null ||
      { echo 'documentation contract: README missing public signing wording' >&2; return 1; }
    if grep -F 'Needlbar v0.2.2 is prepared for public release for macOS 14 or later on Apple Silicon.' "$readme_file" >/dev/null; then
      echo 'documentation contract: post-public README contains preparation availability claim' >&2
      return 1
    fi
    grep -F 'Needlbar v0.2.2 is publicly available for macOS 14 or later on Apple Silicon.' "$readme_file" >/dev/null ||
      { echo 'documentation contract: README missing published availability statement' >&2; return 1; }
    if grep -Fx '## v0.2.2 local repository analytics (prepared for public release)' "$readme_file" >/dev/null; then
      echo 'documentation contract: post-public README contains prepared analytics heading' >&2
      return 1
    fi
    if grep -F 'The feature is prepared for public release and remains local-only; no analytics history is retained after the in-memory state is discarded.' "$readme_file" >/dev/null; then
      echo 'documentation contract: post-public README contains prepared analytics copy' >&2
      return 1
    fi
    grep -Fx '## v0.2.2 local repository analytics' "$readme_file" >/dev/null ||
      { echo 'documentation contract: README missing public analytics heading' >&2; return 1; }
    grep -F 'The feature is released and remains local-only; no analytics history is retained after the in-memory state is discarded.' "$readme_file" >/dev/null ||
      { echo 'documentation contract: README missing public analytics copy' >&2; return 1; }
  else
    if grep -F 'The public artifact is Developer ID-signed and notarized' "$readme_file" >/dev/null; then
      echo 'documentation contract: pre-public README contains present public signing wording' >&2
      return 1
    fi
    grep -F 'The future public artifact will be Developer ID-signed and notarized.' "$readme_file" >/dev/null ||
      { echo 'documentation contract: README missing future signing wording' >&2; return 1; }
    if grep -F 'Needlbar v0.2.2 is publicly available for macOS 14 or later on Apple Silicon.' "$readme_file" >/dev/null; then
      echo 'documentation contract: pre-public README contains public availability claim' >&2
      return 1
    fi
    grep -F 'Needlbar v0.2.2 is prepared for public release for macOS 14 or later on Apple Silicon.' "$readme_file" >/dev/null ||
      { echo 'documentation contract: README missing prepared availability statement' >&2; return 1; }
    if grep -Fx '## v0.2.2 local repository analytics' "$readme_file" >/dev/null; then
      echo 'documentation contract: pre-public README contains public analytics heading' >&2
      return 1
    fi
    if grep -F 'The feature is released and remains local-only; no analytics history is retained after the in-memory state is discarded.' "$readme_file" >/dev/null; then
      echo 'documentation contract: pre-public README contains released analytics copy' >&2
      return 1
    fi
    grep -Fx '## v0.2.2 local repository analytics (prepared for public release)' "$readme_file" >/dev/null ||
      { echo 'documentation contract: README missing prepared analytics heading' >&2; return 1; }
    grep -F 'The feature is prepared for public release and remains local-only; no analytics history is retained after the in-memory state is discarded.' "$readme_file" >/dev/null ||
      { echo 'documentation contract: README missing prepared analytics copy' >&2; return 1; }
  fi

  release_preparation_status_contract_is_valid "$status_file"
}

v030_release_source_contract_is_valid() {
  local readme_file="$1"
  local status_file="$2"
  local release_notes_file="$3"

  ruby - "$readme_file" "$status_file" "$release_notes_file" <<'RUBY'
readme_path, status_path, notes_path = ARGV
abort 'documentation contract: missing v0.3.0 release notes' unless File.file?(notes_path)

readme = File.read(readme_path)
status = File.read(status_path)
notes = File.read(notes_path)

v022_zip = '[Download Needlbar v0.2.2 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.2.2/Needlbar-macos-arm64.zip)'
v022_sidecar = '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.2.2/Needlbar-macos-arm64.zip.sha256)'
v030_zip = '[Download Needlbar v0.3.0 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.0/Needlbar-macos-arm64.zip)'
v030_sidecar = '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.0/Needlbar-macos-arm64.zip.sha256)'

[
  'ad-hoc signed and is not a substitute',
  'Needlbar does not use Cursor credentials, cookies, private endpoints, or remote usage hydration.',
  'Native signed macOS 14 arm64 Widget Gallery/App Group and notification-permission acceptance still require external evidence; the local macOS 26 build is not that acceptance.'
].each do |fact|
  abort "documentation contract: v0.3 README is missing #{fact.inspect}" unless readme.include?(fact)
end

[
  'CPU, RAM, disk, network, battery, and AI',
  'two-line menu-bar composition',
  'official Claude, OpenAI Blossom/Codex, and Cursor icons',
  'Fable weekly remaining',
  'Module Studio Phase 1',
  'independently controls menu-bar and dashboard visibility',
  'shared across both surfaces',
  'No telemetry, cloud service, new provider, Cursor quota, updater, or Phase 2 feature is included.',
  'keyboard navigation, drag reordering, display changes, VoiceOver, and the Codex verifying state remain partial'
].each do |fact|
  abort "documentation contract: v0.3.0 release notes are missing #{fact.inspect}" unless notes.include?(fact)
end

public_record = status.match(/^## v0\.3\.0 Public Release Record — 2026-09-08\n(.*?)(?=^## |\z)/m)
if public_record
  evidence = public_record[1]
  {
    'Tag' => /^Tag: `v0\.3\.0`$/,
    'Candidate commit' => /^Candidate commit: `32f6258f8b13db3d950c9bb74370a1b3da7c7290`$/,
    'Public release URL' => /^Public release URL: `https:\/\/github\.com\/taejunoh\/needlbar\/releases\/tag\/v0\.3\.0`$/,
    'Public ZIP verification' => /^Public ZIP verification: passed$/,
    'Public checksum sidecar verification' => /^Public checksum sidecar verification: passed$/
  }.each do |field, pattern|
    abort "documentation contract: public v0.3 release record is missing #{field} evidence" unless evidence.match?(pattern)
  end
  abort 'documentation contract: public v0.3 README contains preparation availability claim' if readme.include?('Needlbar v0.3.0 is prepared for public release')
  abort 'documentation contract: public v0.3 README is missing public availability statement' unless readme.include?('Needlbar v0.3.0 is publicly available for macOS 14 or later on Apple Silicon.')
  abort 'documentation contract: public v0.3 README is missing exact ZIP download link' unless readme.include?(v030_zip)
  abort 'documentation contract: public v0.3 README is missing exact checksum download link' unless readme.include?(v030_sidecar)
  abort 'documentation contract: public v0.3 README is missing v0.3 install wording' unless readme.include?('To install the public v0.3.0 release:')
  abort 'documentation contract: public v0.3 README retains v0.2.2 install source wording' if readme.include?('from the v0.2.2 GitHub Release.')
  abort 'documentation contract: public v0.3 README is missing v0.3 install source wording' unless readme.include?('from the v0.3.0 GitHub Release.')
  abort 'documentation contract: public v0.3 README is missing public system-monitor heading' unless readme.include?('### System monitor (v0.3.0)')
  abort 'documentation contract: public v0.3 README is missing public Settings heading' unless readme.include?('### Settings (v0.3.0)')
  abort 'documentation contract: public v0.3 README retains v0.2.2 as current' if readme.include?('The current public release remains Needlbar v0.2.2')
  abort 'documentation contract: public v0.3 README retains v0.2.2 download URLs' if readme.include?(v022_zip) || readme.include?(v022_sidecar)
else
  abort 'documentation contract: prepared v0.3 README contains public availability claim' if readme.include?('Needlbar v0.3.0 is publicly available for macOS 14 or later on Apple Silicon.')
  abort 'documentation contract: prepared v0.3 README is missing prepared availability statement' unless readme.include?('Needlbar v0.3.0 is prepared for public release for macOS 14 or later on Apple Silicon.')
  abort 'documentation contract: prepared v0.3 README is missing current v0.2.2 ZIP download link' unless readme.include?(v022_zip)
  abort 'documentation contract: prepared v0.3 README is missing current v0.2.2 checksum download link' unless readme.include?(v022_sidecar)
  abort 'documentation contract: prepared v0.3 README is missing prepared system-monitor heading' unless readme.include?('### System monitor (v0.3.0 prepared for public release)')
  abort 'documentation contract: prepared v0.3 README is missing prepared Settings heading' unless readme.include?('### Settings (v0.3.0 prepared for public release)')
  abort 'documentation contract: prepared v0.3 README advertises a nonexistent v0.3.0 download' if readme.include?('/releases/download/v0.3.0/')
end
RUBY
}

assert_plist_value() {
  local plist_path="$1" key="$2" expected="$3" actual
  actual="$(/usr/libexec/PlistBuddy -c "Print :$key" "$plist_path")"
  [[ "$actual" == "$expected" ]] ||
    fail "$plist_path $key must be $expected, got $actual"
}

test_documentation_contract() {
  local readme_file="$ROOT/README.md"
  local status_file="$ROOT/docs/STATUS.md"
  local published_readme="$temp_root/readme-pre-public-fixture.md"
  local published_status="$temp_root/status-pre-public-fixture.md"
  local post_public_readme="$temp_root/readme-post-public-fixture.md"
  local post_public_status="$temp_root/status-post-public-fixture.md"
  local phase_decoy_pre_public="$temp_root/readme-pre-public-wrongly-public.md"
  local phase_decoy_post_prepared="$temp_root/readme-post-public-still-prepared.md"
  local phase_decoy_pre_public_signing="$temp_root/readme-pre-public-present-signing.md"
  local phase_decoy_post_future_signing="$temp_root/readme-post-public-future-signing.md"
  local phase_decoy_pre_public_analytics="$temp_root/readme-pre-public-released-analytics.md"
  local phase_decoy_post_prepared_analytics="$temp_root/readme-post-public-prepared-analytics.md"
  local status_heading_mention="$temp_root/status-heading-mention.md"
  local decoy_readme_url="$temp_root/readme-wrong-release-url.md"
  local decoy_readme_cursor="$temp_root/readme-missing-cursor-sentence.md"
  local decoy_readme_native="$temp_root/readme-missing-native-caveat.md"
  local decoy_readme_unreleased="$temp_root/readme-stale-unreleased-claim.md"
  local decoy_readme_no_download="$temp_root/readme-stale-no-download-claim.md"
  local decoy_status="$temp_root/status-release-preparation-decoy.md"
  local decoy_output decoy_rc

  grep -F 'tagless' "$readme_file" >/dev/null ||
    fail 'README must describe bounded tagless validation'
  grep -F 'Needlbar does not use Cursor credentials, cookies, private endpoints, or remote usage hydration.' "$readme_file" >/dev/null ||
    fail 'README must retain Cursor privacy boundary'
  grep -F 'Cursor usage has no Needlbar-owned hydration layer' "$status_file" >/dev/null ||
    fail 'STATUS must retain Cursor local-cache boundary'

  release_validation_status_contract_is_valid "$status_file" ||
    fail 'STATUS release-validation continuation contract is invalid'
  grep -F 'no tag or release action is authorized' "$status_file" >/dev/null ||
    fail 'STATUS must state that no tag or release action is authorized'
  release_preparation_status_contract_is_valid "$status_file" ||
    fail 'STATUS release-preparation contract is invalid'
  grep -Fx '## v0.2.2 Public Release Record — 2026-09-01' "$status_file" >/dev/null ||
    fail 'STATUS must retain exact v0.2.2 Public Release Record heading'

  ruby - "$published_readme" <<'RUBY'
destination = ARGV.fetch(0)
File.write(destination, <<~'MARKDOWN')
  Needlbar v0.2.2 is prepared for public release for macOS 14 or later on Apple Silicon.
  [Download Needlbar v0.2.2 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.2.2/Needlbar-macos-arm64.zip)
  The future public artifact will be Developer ID-signed and notarized.
  The local package is ad-hoc signed and is not a substitute for the public artifact.
  Native signed macOS 14 arm64 Widget Gallery/App Group and notification-permission acceptance still require external evidence; the local macOS 26 build is not that acceptance.
  Needlbar does not use Cursor credentials, cookies, private endpoints, or remote usage hydration.

  ## v0.2.2 local repository analytics (prepared for public release)

  The feature is prepared for public release and remains local-only; no analytics history is retained after the in-memory state is discarded.
MARKDOWN
RUBY
  ruby - "$published_readme" "$post_public_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
prepared = 'Needlbar v0.2.2 is prepared for public release for macOS 14 or later on Apple Silicon.'
public = 'Needlbar v0.2.2 is publicly available for macOS 14 or later on Apple Silicon.'
future_signing = 'The future public artifact will be Developer ID-signed and notarized.'
public_signing = 'The public artifact is Developer ID-signed and notarized.'
prepared_heading = '## v0.2.2 local repository analytics (prepared for public release)'
public_heading = '## v0.2.2 local repository analytics'
prepared_copy = 'The feature is prepared for public release and remains local-only; no analytics history is retained after the in-memory state is discarded.'
public_copy = 'The feature is released and remains local-only; no analytics history is retained after the in-memory state is discarded.'
abort 'fixture setup: expected prepared availability statement was not found' unless document.sub!(prepared, public)
abort 'fixture setup: expected future signing wording was not found' unless document.sub!(future_signing, public_signing)
abort 'fixture setup: expected prepared analytics heading was not found' unless document.sub!(prepared_heading, public_heading)
abort 'fixture setup: expected prepared analytics copy was not found' unless document.sub!(prepared_copy, public_copy)
File.write(destination, document)
RUBY
  ruby - "$published_status" <<'RUBY'
destination = ARGV.fetch(0)
File.write(destination, <<~'MARKDOWN')
  ## Release Validation Continuation — 2026-08-27

  The reusable fake-tested `scripts/notarize-app.sh` and split `.github/workflows/release.yml` validate/publish workflow are implemented.
  Manual dispatch is tagless and produces only an Actions artifact
  `validate` is read-only, while `publish` is write-enabled only for future `v*` push tags
  This implementation did not configure or read a protected GitHub Environment secret.
  No real notarization, stapling, Gatekeeper acceptance, merge to `main`, tag, public GitHub Release, or distribution is claimed here.
  The next gate is merge to `main`, authorized protected Environment setup outside chat, then tagless manual validation.

  ## v0.2.2 Public Release Preparation — 2026-09-01

  Release preparation updates the host and widget to version 0.2.2 (build 2),
  adds the reviewed future-download copy, and prepares validated ZIP and checksum
  release artifacts. This records preparation only: no v0.2.2 tag, GitHub Release,
  public download, or public notarization claim has been made. The signed tagless RC
  run 33524771615 at `15c229f` and docs CI run 33526409582 remain pre-release
  evidence only; a later exact green `main` commit is required for public release.
MARKDOWN
RUBY
  ruby - "$published_status" "$post_public_status" <<'RUBY'
source, destination = ARGV
document = File.read(source)
document << <<~'MARKDOWN'

  ## v0.2.2 Public Release Record — 2026-09-01

  The public release record is selected only by this exact heading.
MARKDOWN
File.write(destination, document)
RUBY

  published_state_contract_is_valid "$published_readme" "$published_status" ||
    fail 'published-state fixture is unexpectedly invalid'
  published_state_contract_is_valid "$post_public_readme" "$post_public_status" ||
    fail 'post-public-state fixture is unexpectedly invalid'

  ruby - "$post_public_readme" "$phase_decoy_pre_public" <<'RUBY'
source, destination = ARGV
document = File.read(source)
public = 'Needlbar v0.2.2 is publicly available for macOS 14 or later on Apple Silicon.'
prepared = 'Needlbar v0.2.2 is prepared for public release for macOS 14 or later on Apple Silicon.'
abort 'fixture setup: expected public availability statement was not found' unless document.sub!(public, prepared)
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(published_state_contract_is_valid "$phase_decoy_pre_public" "$post_public_status" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'post-public prepared-claim decoy was accepted'
  [[ "$decoy_output" == *'post-public README contains preparation availability claim'* ]] ||
    fail 'post-public prepared-claim decoy failed for an unexpected reason'

  ruby - "$published_readme" "$phase_decoy_post_prepared" <<'RUBY'
source, destination = ARGV
document = File.read(source)
prepared = 'Needlbar v0.2.2 is prepared for public release for macOS 14 or later on Apple Silicon.'
public = 'Needlbar v0.2.2 is publicly available for macOS 14 or later on Apple Silicon.'
abort 'fixture setup: expected prepared availability statement was not found' unless document.sub!(prepared, public)
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(published_state_contract_is_valid "$phase_decoy_post_prepared" "$published_status" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'pre-public public-claim decoy was accepted'
  [[ "$decoy_output" == *'pre-public README contains public availability claim'* ]] ||
    fail 'pre-public public-claim decoy failed for an unexpected reason'

  ruby - "$published_readme" "$phase_decoy_pre_public_signing" <<'RUBY'
source, destination = ARGV
document = File.read(source)
document << "\nThe public artifact is Developer ID-signed and notarized.\n"
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(published_state_contract_is_valid "$phase_decoy_pre_public_signing" "$published_status" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'pre-public signing decoy was accepted'
  [[ "$decoy_output" == *'pre-public README contains present public signing wording'* ]] ||
    fail 'pre-public signing decoy failed for an unexpected reason'

  ruby - "$post_public_readme" "$phase_decoy_post_future_signing" <<'RUBY'
source, destination = ARGV
document = File.read(source)
document << "\nThe future public artifact will be Developer ID-signed and notarized.\n"
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(published_state_contract_is_valid "$phase_decoy_post_future_signing" "$post_public_status" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'post-public signing decoy was accepted'
  [[ "$decoy_output" == *'post-public README contains future signing wording'* ]] ||
    fail 'post-public signing decoy failed for an unexpected reason'

  ruby - "$published_readme" "$phase_decoy_pre_public_analytics" <<'RUBY'
source, destination = ARGV
document = File.read(source)
document << <<~'MARKDOWN'

  ## v0.2.2 local repository analytics

  The feature is released and remains local-only; no analytics history is retained after the in-memory state is discarded.
MARKDOWN
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(published_state_contract_is_valid "$phase_decoy_pre_public_analytics" "$published_status" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'pre-public analytics decoy was accepted'
  [[ "$decoy_output" == *'pre-public README contains public analytics heading'* ]] ||
    fail 'pre-public analytics decoy failed for an unexpected reason'

  ruby - "$post_public_readme" "$phase_decoy_post_prepared_analytics" <<'RUBY'
source, destination = ARGV
document = File.read(source)
document << <<~'MARKDOWN'

  ## v0.2.2 local repository analytics (prepared for public release)

  The feature is prepared for public release and remains local-only; no analytics history is retained after the in-memory state is discarded.
MARKDOWN
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(published_state_contract_is_valid "$phase_decoy_post_prepared_analytics" "$post_public_status" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'post-public analytics decoy was accepted'
  [[ "$decoy_output" == *'post-public README contains prepared analytics heading'* ]] ||
    fail 'post-public analytics decoy failed for an unexpected reason'

  ruby - "$published_status" "$status_heading_mention" <<'RUBY'
source, destination = ARGV
document = File.read(source)
document << "\nThe prose mention `## v0.2.2 Public Release Record — 2026-09-01` is not an exact heading.\n"
File.write(destination, document)
RUBY
  published_state_contract_is_valid "$published_readme" "$status_heading_mention" ||
    fail 'non-heading Public Release Record mention changed the pre-public phase'

  ruby - "$published_readme" "$decoy_readme_unreleased" <<'RUBY'
source, destination = ARGV
document = File.read(source)
document << "\nNeedlbar is currently unreleased.\n"
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(published_state_contract_is_valid "$decoy_readme_unreleased" "$published_status" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'README stale-unreleased decoy was accepted'
  [[ "$decoy_output" == *'README contains stale unreleased availability claim'* ]] ||
    fail 'README stale-unreleased decoy failed for an unexpected reason'

  ruby - "$published_readme" "$decoy_readme_no_download" <<'RUBY'
source, destination = ARGV
document = File.read(source)
document << "\nNo public GitHub Release or notarized download is available yet.\n"
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(published_state_contract_is_valid "$decoy_readme_no_download" "$published_status" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'README stale-no-download decoy was accepted'
  [[ "$decoy_output" == *'README contains stale no-public-download claim'* ]] ||
    fail 'README stale-no-download decoy failed for an unexpected reason'

  ruby - "$published_readme" "$decoy_readme_url" <<'RUBY'
source, destination = ARGV
document = File.read(source)
old_link = '[Download Needlbar v0.2.2 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.2.2/Needlbar-macos-arm64.zip)'
new_link = '[Download Needlbar v0.2.2 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.2.2/wrong.zip)'
abort 'fixture setup: expected download link was not found' unless document.sub!(old_link, new_link)
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(published_state_contract_is_valid "$decoy_readme_url" "$published_status" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'README URL decoy was accepted'
  [[ "$decoy_output" == *'README missing exact v0.2.2 download link'* ]] ||
    fail 'README URL decoy failed for an unexpected reason'

  ruby - "$published_readme" "$decoy_readme_cursor" <<'RUBY'
source, destination = ARGV
document = File.read(source)
sentence = 'Needlbar does not use Cursor credentials, cookies, private endpoints, or remote usage hydration.'
abort 'fixture setup: expected Cursor sentence was not found' unless document.sub!(sentence, '')
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(published_state_contract_is_valid "$decoy_readme_cursor" "$published_status" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'README Cursor decoy was accepted'
  [[ "$decoy_output" == *'README missing Cursor privacy boundary'* ]] ||
    fail 'README Cursor decoy failed for an unexpected reason'

  ruby - "$published_readme" "$decoy_readme_native" <<'RUBY'
source, destination = ARGV
document = File.read(source)
sentence = 'Native signed macOS 14 arm64 Widget Gallery/App Group and notification-permission acceptance still require external evidence; the local macOS 26 build is not that acceptance.'
abort 'fixture setup: expected native acceptance caveat was not found' unless document.sub!(sentence, '')
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(published_state_contract_is_valid "$decoy_readme_native" "$published_status" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'README native caveat decoy was accepted'
  [[ "$decoy_output" == *'README missing native macOS 14 acceptance caveat'* ]] ||
    fail 'README native caveat decoy failed for an unexpected reason'

  ruby - "$published_status" "$decoy_status" <<'RUBY'
source, destination = ARGV
document = File.read(source)
unless document.sub!(/^## v0.2.2 Public Release Preparation — 2026-09-01\n.*?(?=^## |\z)/m, '')
  abort 'fixture setup: expected public release preparation section was not found'
end
File.write(destination, document)
RUBY
  release_validation_status_contract_is_valid "$decoy_status" ||
    fail 'STATUS preparation decoy altered the historical release-validation section'
  set +e
  decoy_output="$(published_state_contract_is_valid "$published_readme" "$decoy_status" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'STATUS preparation decoy was accepted'
  [[ "$decoy_output" == *'missing v0.2.2 public release preparation section'* ]] ||
    fail 'STATUS preparation decoy failed for an unexpected reason'

}

test_documentation_contract

test_v030_release_source_contract() {
  local readme_file="$temp_root/v030-historical-readme.md"
  local actual_status_file="$ROOT/docs/STATUS.md"
  local status_file="$temp_root/v030-historical-status.md"
  local release_notes_file="$ROOT/.github/release-notes/v0.3.0.md"
  local prepared_readme="$temp_root/v030-prepared-readme.md"
  local prepared_status="$temp_root/v030-prepared-status.md"
  local public_readme="$temp_root/v030-public-readme.md"
  local public_status="$temp_root/v030-public-status.md"
  local bare_heading_status="$temp_root/v030-bare-heading-status.md"
  local contradictory_public_readme="$temp_root/v030-contradictory-public-readme.md"
  local stale_public_heading_readme="$temp_root/v030-stale-public-heading-readme.md"
  local old_install_readme="$temp_root/v030-old-install-readme.md"
  local stale_url_readme="$temp_root/v030-stale-url-readme.md"
  local premature_public_readme="$temp_root/v030-premature-public-readme.md"
  local missing_privacy_readme="$temp_root/v030-missing-privacy-readme.md"
  local missing_native_readme="$temp_root/v030-missing-native-readme.md"
  local decoy_output decoy_rc

  ruby - "$readme_file" "$status_file" <<'RUBY'
readme_path, status_path = ARGV
File.write(readme_path, <<~MARKDOWN)
  Needlbar v0.3.0 is publicly available for macOS 14 or later on Apple Silicon.
  [Download Needlbar v0.3.0 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.0/Needlbar-macos-arm64.zip)
  [Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.0/Needlbar-macos-arm64.zip.sha256)
  To install the public v0.3.0 release:
  Download the ZIP and checksum sidecar from the v0.3.0 GitHub Release.
  The public artifact is Developer ID-signed and notarized.
  The local package is ad-hoc signed and is not a substitute for the public artifact.
  Needlbar does not use Cursor credentials, cookies, private endpoints, or remote usage hydration.
  Native signed macOS 14 arm64 Widget Gallery/App Group and notification-permission acceptance still require external evidence; the local macOS 26 build is not that acceptance.
  ### System monitor (v0.3.0)
  ### Settings (v0.3.0)
MARKDOWN
File.write(status_path, <<~MARKDOWN)
  ## v0.3.0 Public Release Record — 2026-09-08

  Tag: `v0.3.0`
  Candidate commit: `32f6258f8b13db3d950c9bb74370a1b3da7c7290`
  Public release URL: `https://github.com/taejunoh/needlbar/releases/tag/v0.3.0`
  Public ZIP verification: passed
  Public checksum sidecar verification: passed
MARKDOWN
RUBY

  v030_release_source_contract_is_valid "$readme_file" "$actual_status_file" "$release_notes_file" ||
    fail 'actual v0.3.0 STATUS release record is invalid'

  v030_release_source_contract_is_valid "$readme_file" "$status_file" "$release_notes_file" ||
    fail 'historical v0.3.0 release-source contract is invalid'

  ruby - "$readme_file" "$status_file" "$prepared_readme" "$prepared_status" "$public_readme" "$public_status" "$bare_heading_status" \
    "$contradictory_public_readme" "$stale_public_heading_readme" "$old_install_readme" "$stale_url_readme" "$premature_public_readme" "$missing_privacy_readme" "$missing_native_readme" <<'RUBY'
source_readme, source_status, prepared_readme, prepared_status, public_readme, public_status, bare_heading_status, contradictory_public, stale_heading, old_install, stale_url, premature_public, missing_privacy, missing_native = ARGV
public = File.read(source_readme)
prepared = public.sub('Needlbar v0.3.0 is publicly available for macOS 14 or later on Apple Silicon.', 'Needlbar v0.3.0 is prepared for public release for macOS 14 or later on Apple Silicon. It is not publicly available yet.')
abort 'fixture setup: v0.3 public availability missing' if prepared == public
prepared = prepared.sub('[Download Needlbar v0.3.0 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.0/Needlbar-macos-arm64.zip)', '[Download Needlbar v0.2.2 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.2.2/Needlbar-macos-arm64.zip)')
prepared = prepared.sub('[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.0/Needlbar-macos-arm64.zip.sha256)', '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.2.2/Needlbar-macos-arm64.zip.sha256)')
prepared = prepared.sub('To install the public v0.3.0 release:', 'To install the public release:').sub('from the v0.3.0 GitHub Release.', 'from the v0.2.2 GitHub Release.')
prepared = prepared.sub('### System monitor (v0.3.0)', '### System monitor (v0.3.0 prepared for public release)').sub('### Settings (v0.3.0)', '### Settings (v0.3.0 prepared for public release)')
File.write(prepared_readme, prepared)
prepared_status_document = File.read(source_status)
prepared_record = /^## v0\.3\.0 Public Release Record — 2026-09-08\n.*?(?=^## |\z)/m
abort 'fixture setup: v0.3 public release record missing' unless prepared_status_document.sub!(prepared_record, '')
File.write(prepared_status, prepared_status_document)
File.write(public_readme, public)
File.write(public_status, File.read(source_status))
File.write(contradictory_public, public.sub('Needlbar v0.3.0 is publicly available for macOS 14 or later on Apple Silicon.', "Needlbar v0.3.0 is publicly available for macOS 14 or later on Apple Silicon.\n\nThe current public release remains Needlbar v0.2.2 for macOS 14 or later on Apple Silicon."))
File.write(stale_heading, public.sub('### System monitor (v0.3.0)', '### System monitor (v0.3.0 prepared for public release)'))
File.write(old_install, public.sub('from the v0.3.0 GitHub Release.', 'from the v0.2.2 GitHub Release.'))
File.write(bare_heading_status, prepared_status_document + "\n## v0.3.0 Public Release Record — 2026-09-08\n")
File.write(stale_url, public.sub('/releases/download/v0.3.0/Needlbar-macos-arm64.zip', '/releases/download/v0.2.2/Needlbar-macos-arm64.zip'))
File.write(premature_public, prepared.sub('Needlbar v0.3.0 is prepared for public release for macOS 14 or later on Apple Silicon.', 'Needlbar v0.3.0 is publicly available for macOS 14 or later on Apple Silicon.'))
File.write(missing_privacy, prepared.sub('Needlbar does not use Cursor credentials, cookies, private endpoints, or remote usage hydration.', ''))
File.write(missing_native, prepared.gsub('Native signed macOS 14 arm64 Widget Gallery/App Group and notification-permission acceptance still require external evidence; the local macOS 26 build is not that acceptance.', ''))
RUBY
  v030_release_source_contract_is_valid "$prepared_readme" "$prepared_status" "$release_notes_file" ||
    fail 'prepared v0.3.0 fixture is unexpectedly invalid'
  v030_release_source_contract_is_valid "$public_readme" "$public_status" "$release_notes_file" ||
    fail 'public v0.3.0 fixture is unexpectedly invalid'

  set +e
  decoy_output="$(v030_release_source_contract_is_valid "$stale_public_heading_readme" "$public_status" "$release_notes_file" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'prepared public-heading decoy was accepted'
  [[ "$decoy_output" == *'public v0.3 README is missing public system-monitor heading'* ]] ||
    fail 'prepared public-heading decoy failed for an unexpected reason'

  set +e
  decoy_output="$(v030_release_source_contract_is_valid "$old_install_readme" "$public_status" "$release_notes_file" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'v0.2.2 public-install-source decoy was accepted'
  [[ "$decoy_output" == *'public v0.3 README retains v0.2.2 install source wording'* ]] ||
    fail 'v0.2.2 public-install-source decoy failed for an unexpected reason'

  set +e
  decoy_output="$(v030_release_source_contract_is_valid "$public_readme" "$bare_heading_status" "$release_notes_file" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'bare v0.3 public-record heading decoy was accepted'
  [[ "$decoy_output" == *'public v0.3 release record is missing Tag evidence'* ]] ||
    fail 'bare v0.3 public-record heading decoy failed for an unexpected reason'

  set +e
  decoy_output="$(v030_release_source_contract_is_valid "$contradictory_public_readme" "$public_status" "$release_notes_file" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'contradictory v0.2.2-current public README decoy was accepted'
  [[ "$decoy_output" == *'public v0.3 README retains v0.2.2 as current'* ]] ||
    fail 'contradictory v0.2.2-current public README decoy failed for an unexpected reason'

  set +e
  decoy_output="$(v030_release_source_contract_is_valid "$stale_url_readme" "$public_status" "$release_notes_file" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'cross-version v0.3 ZIP URL decoy was accepted'
  [[ "$decoy_output" == *'public v0.3 README is missing exact ZIP download link'* ]] ||
    fail 'cross-version v0.3 ZIP URL decoy failed for an unexpected reason'

  set +e
  decoy_output="$(v030_release_source_contract_is_valid "$premature_public_readme" "$prepared_status" "$release_notes_file" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'premature v0.3 public-claim decoy was accepted'
  [[ "$decoy_output" == *'prepared v0.3 README contains public availability claim'* ]] ||
    fail 'premature v0.3 public-claim decoy failed for an unexpected reason'

  set +e
  decoy_output="$(v030_release_source_contract_is_valid "$missing_privacy_readme" "$prepared_status" "$release_notes_file" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'v0.3 Cursor privacy decoy was accepted'
  [[ "$decoy_output" == *'Needlbar does not use Cursor credentials'* ]] ||
    fail 'v0.3 Cursor privacy decoy failed for an unexpected reason'

  set +e
  decoy_output="$(v030_release_source_contract_is_valid "$missing_native_readme" "$prepared_status" "$release_notes_file" 2>&1)"
  decoy_rc=$?
  set -e
  [[ "$decoy_rc" -ne 0 ]] || fail 'v0.3 native caveat decoy was accepted'
  [[ "$decoy_output" == *'Native signed macOS 14 arm64 Widget Gallery/App Group'* ]] ||
    fail 'v0.3 native caveat decoy failed for an unexpected reason'
}

test_v030_release_source_contract

v031_release_metadata_contract_is_valid() {
  local host_plist="$1"
  local widget_plist="$2"
  local release_workflow="$3"

  assert_plist_value "$host_plist" CFBundleShortVersionString 0.3.1
  assert_plist_value "$host_plist" CFBundleVersion 4
  assert_plist_value "$widget_plist" CFBundleShortVersionString 0.3.1
  assert_plist_value "$widget_plist" CFBundleVersion 4

  grep -Fx '          body_path: .github/release-notes/v0.3.1.md' "$release_workflow" >/dev/null ||
    fail 'v0.3.1 release workflow body_path must select v0.3.1 notes'
}

test_v031_release_metadata_contract() {
  local host_plist="$ROOT/Resources/Info.plist"
  local widget_plist="$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist"
  local release_workflow="$ROOT/.github/workflows/release.yml"
  local valid_host="$temp_root/v031-valid-host.plist"
  local valid_widget="$temp_root/v031-valid-widget.plist"
  local valid_workflow="$temp_root/v031-valid-release.yml"
  local wrong_host_version="$temp_root/v031-wrong-host-version.plist"
  local wrong_widget_build="$temp_root/v031-wrong-widget-build.plist"
  local wrong_notes_path="$temp_root/v031-wrong-notes-path.yml"
  local decoy_output decoy_status

  cp "$host_plist" "$valid_host"
  cp "$widget_plist" "$valid_widget"
  sed 's#body_path: .*#body_path: .github/release-notes/v0.3.1.md#' "$release_workflow" > "$valid_workflow"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.1' "$valid_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 4' "$valid_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.1' "$valid_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 4' "$valid_widget"

  v031_release_metadata_contract_is_valid "$valid_host" "$valid_widget" "$valid_workflow" ||
    fail 'historical v0.3.1 release metadata fixture is invalid'

  cp "$valid_host" "$wrong_host_version"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.0' "$wrong_host_version"
  set +e
  decoy_output="$(v031_release_metadata_contract_is_valid "$wrong_host_version" "$valid_widget" "$valid_workflow" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'wrong host version decoy was accepted'
  [[ "$decoy_output" == *'CFBundleShortVersionString must be 0.3.1'* ]] || fail 'wrong host version decoy failed unexpectedly'

  cp "$valid_widget" "$wrong_widget_build"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 3' "$wrong_widget_build"
  set +e
  decoy_output="$(v031_release_metadata_contract_is_valid "$valid_host" "$wrong_widget_build" "$valid_workflow" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'wrong widget build decoy was accepted'
  [[ "$decoy_output" == *'CFBundleVersion must be 4'* ]] || fail 'wrong widget build decoy failed unexpectedly'

  sed 's#\.github/release-notes/v0\.3\.1\.md#\.github/release-notes/v0.3.0.md#' "$valid_workflow" > "$wrong_notes_path"
  set +e
  decoy_output="$(v031_release_metadata_contract_is_valid "$valid_host" "$valid_widget" "$wrong_notes_path" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'wrong release-notes body_path decoy was accepted'
  [[ "$decoy_output" == *'body_path must select v0.3.1 notes'* ]] || fail 'wrong release-notes body_path decoy failed unexpectedly'
}

test_v031_release_metadata_contract

v032_release_metadata_contract_is_valid() {
  local host_plist="$1"
  local widget_plist="$2"
  local release_workflow="$3"
  local release_notes="$4"

  assert_plist_value "$host_plist" CFBundleShortVersionString 0.3.2
  assert_plist_value "$host_plist" CFBundleVersion 5
  assert_plist_value "$widget_plist" CFBundleShortVersionString 0.3.2
  assert_plist_value "$widget_plist" CFBundleVersion 5

  grep -Fx '          body_path: .github/release-notes/v0.3.2.md' "$release_workflow" >/dev/null ||
    fail 'v0.3.2 release workflow body_path must select v0.3.2 notes'
  [[ -f "$release_notes" ]] || fail 'v0.3.2 release notes file is missing'

  ruby - "$release_notes" <<'RUBY'
notes = File.read(ARGV.fetch(0))
[
  'reuses a valid existing Claude login and skips browser login',
  'permission-only verification',
  'Authentication errors may start the provider-owned CLI login, while network errors stop safely without login',
  'Settings explains upfront that the existing sign-in is checked first and macOS may request access',
  'The first macOS permission grant remains controlled by macOS and is not claimed gone or avoidable.'
].each do |fact|
  abort "v0.3.2 release notes are missing #{fact.inspect}" unless notes.include?(fact)
end
[
  'The first macOS permission grant is gone.',
  'The first macOS permission grant is removed.',
  'The first macOS permission grant is no longer required.',
  'The first macOS permission grant is avoidable.'
].each do |claim|
  abort "v0.3.2 release notes claim #{claim.inspect}" if notes.include?(claim)
end
RUBY
}

test_v032_release_metadata_contract() {
  local host_plist="$ROOT/Resources/Info.plist"
  local widget_plist="$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist"
  local release_workflow="$ROOT/.github/workflows/release.yml"
  local release_notes="$ROOT/.github/release-notes/v0.3.2.md"
  local valid_host="$temp_root/v032-valid-host.plist"
  local valid_widget="$temp_root/v032-valid-widget.plist"
  local valid_workflow="$temp_root/v032-valid-release.yml"
  local valid_notes="$temp_root/v032-valid-notes.md"
  local wrong_host_version="$temp_root/v032-wrong-host-version.plist"
  local wrong_widget_build="$temp_root/v032-wrong-widget-build.plist"
  local wrong_notes_path="$temp_root/v032-wrong-notes-path.yml"
  local missing_note="$temp_root/v032-missing-note.md"
  local decoy_output decoy_status

  cp "$host_plist" "$valid_host"
  cp "$widget_plist" "$valid_widget"
  sed 's#body_path: .*#body_path: .github/release-notes/v0.3.2.md#' "$release_workflow" > "$valid_workflow"
  cp "$release_notes" "$valid_notes"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.2' "$valid_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 5' "$valid_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.2' "$valid_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 5' "$valid_widget"
  v032_release_metadata_contract_is_valid "$valid_host" "$valid_widget" "$valid_workflow" "$valid_notes" ||
    fail 'valid v0.3.2 release metadata fixture was rejected'

  cp "$valid_host" "$wrong_host_version"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.1' "$wrong_host_version"
  set +e
  decoy_output="$(v032_release_metadata_contract_is_valid "$wrong_host_version" "$valid_widget" "$valid_workflow" "$valid_notes" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'wrong v0.3.2 host version decoy was accepted'
  [[ "$decoy_output" == *'CFBundleShortVersionString must be 0.3.2'* ]] || fail 'wrong v0.3.2 host version decoy failed unexpectedly'

  cp "$valid_widget" "$wrong_widget_build"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 4' "$wrong_widget_build"
  set +e
  decoy_output="$(v032_release_metadata_contract_is_valid "$valid_host" "$wrong_widget_build" "$valid_workflow" "$valid_notes" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'wrong v0.3.2 widget build decoy was accepted'
  [[ "$decoy_output" == *'CFBundleVersion must be 5'* ]] || fail 'wrong v0.3.2 widget build decoy failed unexpectedly'

  sed 's#\.github/release-notes/v0\.3\.2\.md#\.github/release-notes/v0.3.1.md#' "$valid_workflow" > "$wrong_notes_path"
  set +e
  decoy_output="$(v032_release_metadata_contract_is_valid "$valid_host" "$valid_widget" "$wrong_notes_path" "$valid_notes" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'wrong v0.3.2 release-notes body_path decoy was accepted'
  [[ "$decoy_output" == *'body_path must select v0.3.2 notes'* ]] || fail 'wrong v0.3.2 release-notes body_path decoy failed unexpectedly'

  sed '/permission-only verification/d' "$valid_notes" > "$missing_note"
  set +e
  decoy_output="$(v032_release_metadata_contract_is_valid "$valid_host" "$valid_widget" "$valid_workflow" "$missing_note" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'incomplete v0.3.2 release-notes decoy was accepted'
  [[ "$decoy_output" == *'permission-only verification'* ]] || fail 'incomplete v0.3.2 release-notes decoy failed unexpectedly'
}

test_v032_release_metadata_contract

v035_historical_release_metadata_contract_is_valid() {
  local host_plist="$1"
  local widget_plist="$2"
  local release_workflow="$3"
  local release_notes="$4"

  assert_plist_value "$host_plist" CFBundleShortVersionString 0.3.5
  assert_plist_value "$host_plist" CFBundleVersion 8
  assert_plist_value "$widget_plist" CFBundleShortVersionString 0.3.5
  assert_plist_value "$widget_plist" CFBundleVersion 8
  grep -Fx '          body_path: docs/releases/v0.3.5.md' "$release_workflow" >/dev/null ||
    fail 'historical v0.3.5 release workflow must select v0.3.5 notes'

  ruby - "$release_notes" <<'RUBY'
notes = File.read(ARGV.fetch(0))
[
  'Needlbar v0.3.5 adds an optional Claude Code status-line quota source.',
  'off by default',
  'five-hour and seven-day quota windows',
  'not a timestamped provider fetch',
  'Fable remains an independent direct-source value',
  'not inferred from the status-line seven-day window',
  'does not guarantee future provider refresh availability'
].each do |fact|
  abort "historical v0.3.5 release notes are missing #{fact.inspect}" unless notes.include?(fact)
end
[
  'Fable is inferred from the status-line seven-day window',
  'guarantees future provider refresh availability',
  'automatically renews Claude authentication',
  'always reflects the current provider quota'
].each do |claim|
  abort "historical v0.3.5 release notes contain forbidden claim #{claim.inspect}" if notes.include?(claim)
end
RUBY
}

test_v035_historical_release_metadata_contract() {
  local current_host="$ROOT/Resources/Info.plist"
  local current_widget="$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist"
  local current_workflow="$ROOT/.github/workflows/release.yml"
  local release_notes="$ROOT/docs/releases/v0.3.5.md"
  local host="$temp_root/v035-historical-host.plist"
  local widget="$temp_root/v035-historical-widget.plist"
  local workflow="$temp_root/v035-historical-release.yml"
  local bad_notes="$temp_root/v035-historical-incomplete-notes.md"
  local output status

  cp "$current_host" "$host"
  cp "$current_widget" "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.5' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 8' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.5' "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 8' "$widget"
  sed 's#body_path: .*#body_path: docs/releases/v0.3.5.md#' "$current_workflow" > "$workflow"
  v035_historical_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$release_notes" ||
    fail 'valid historical v0.3.5 release fixture was rejected'

  sed '/off by default/d' "$release_notes" > "$bad_notes"
  set +e
  output="$(v035_historical_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$bad_notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 ]] || fail 'incomplete historical v0.3.5 release-notes fixture was accepted'
  [[ "$output" == *'off by default'* ]] || fail 'incomplete historical v0.3.5 notes failed unexpectedly'
}

test_v035_historical_release_metadata_contract

v036_release_metadata_contract_is_valid() {
  local host_plist="$1"
  local widget_plist="$2"
  local release_workflow="$3"
  local release_notes="$4"

  assert_plist_value "$host_plist" CFBundleShortVersionString 0.3.6
  assert_plist_value "$host_plist" CFBundleVersion 9
  assert_plist_value "$widget_plist" CFBundleShortVersionString 0.3.6
  assert_plist_value "$widget_plist" CFBundleVersion 9

  grep -Fx '          body_path: docs/releases/v0.3.6.md' "$release_workflow" >/dev/null ||
    fail 'v0.3.6 release workflow body_path must select v0.3.6 notes'
  [[ -f "$release_notes" ]] || fail 'v0.3.6 release notes file is missing'

  ruby - "$release_notes" <<'RUBY'
notes = File.read(ARGV.fetch(0))
[
  'Needlbar v0.3.6 presents Claude quota more compactly in the Overview.',
  'retained percentage labeled **Last known**',
  'default-collapsed **Quota details** disclosure',
  "Fable's separate observation time",
  'Fable keeps its independent status',
  'Quota refresh, authentication, and provider selection behavior are unchanged.'
].each do |fact|
  abort "v0.3.6 release notes are missing #{fact.inspect}" unless notes.include?(fact)
end
[
  'Fable is inferred from the status-line seven-day window',
  'automatically renews Claude authentication',
  'always reflects the current provider quota'
].each do |claim|
  abort "v0.3.6 release notes contain forbidden claim #{claim.inspect}" if notes.include?(claim)
end
RUBY
}

test_v036_release_metadata_contract() {
  local host_plist="$ROOT/Resources/Info.plist"
  local widget_plist="$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist"
  local release_workflow="$ROOT/.github/workflows/release.yml"
  local release_notes="$ROOT/docs/releases/v0.3.6.md"
  local valid_host="$temp_root/v036-valid-host.plist"
  local valid_widget="$temp_root/v036-valid-widget.plist"
  local valid_workflow="$temp_root/v036-valid-release.yml"
  local valid_notes="$temp_root/v036-valid-notes.md"
  local wrong_host_version="$temp_root/v036-wrong-host-version.plist"
  local wrong_widget_build="$temp_root/v036-wrong-widget-build.plist"
  local wrong_notes_path="$temp_root/v036-wrong-notes-path.yml"
  local missing_note="$temp_root/v036-missing-note.md"
  local decoy_output decoy_status

  cp "$host_plist" "$valid_host"
  cp "$widget_plist" "$valid_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.6' "$valid_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 9' "$valid_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.6' "$valid_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 9' "$valid_widget"
  sed 's#body_path: .*#body_path: docs/releases/v0.3.6.md#' "$release_workflow" > "$valid_workflow"
  cp "$release_notes" "$valid_notes"
  v036_release_metadata_contract_is_valid "$valid_host" "$valid_widget" "$valid_workflow" "$valid_notes" ||
    fail 'valid v0.3.6 release metadata fixture was rejected'

  cp "$valid_host" "$wrong_host_version"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.5' "$wrong_host_version"
  set +e
  decoy_output="$(v036_release_metadata_contract_is_valid "$wrong_host_version" "$valid_widget" "$valid_workflow" "$valid_notes" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'wrong v0.3.6 host version decoy was accepted'
  [[ "$decoy_output" == *'CFBundleShortVersionString must be 0.3.6'* ]] || fail 'wrong v0.3.6 host version decoy failed unexpectedly'

  cp "$valid_widget" "$wrong_widget_build"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 8' "$wrong_widget_build"
  set +e
  decoy_output="$(v036_release_metadata_contract_is_valid "$valid_host" "$wrong_widget_build" "$valid_workflow" "$valid_notes" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'wrong v0.3.6 widget build decoy was accepted'
  [[ "$decoy_output" == *'CFBundleVersion must be 9'* ]] || fail 'wrong v0.3.6 widget build decoy failed unexpectedly'

  sed 's#docs/releases/v0\.3\.6\.md#docs/releases/v0.3.5.md#' "$valid_workflow" > "$wrong_notes_path"
  set +e
  decoy_output="$(v036_release_metadata_contract_is_valid "$valid_host" "$valid_widget" "$wrong_notes_path" "$valid_notes" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'wrong v0.3.6 release-notes body_path decoy was accepted'
  [[ "$decoy_output" == *'body_path must select v0.3.6 notes'* ]] || fail 'wrong v0.3.6 release-notes body_path decoy failed unexpectedly'

  sed '/Quota refresh, authentication, and provider selection behavior are unchanged/d' "$valid_notes" > "$missing_note"
  set +e
  decoy_output="$(v036_release_metadata_contract_is_valid "$valid_host" "$valid_widget" "$valid_workflow" "$missing_note" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'incomplete v0.3.6 release-notes decoy was accepted'
  [[ "$decoy_output" == *'Quota refresh, authentication, and provider selection behavior are unchanged.'* ]] || fail 'incomplete v0.3.6 release-notes decoy failed unexpectedly'
}

test_v036_release_metadata_contract

v0318_release_metadata_contract_is_valid() {
  assert_plist_value "$1" CFBundleShortVersionString 0.3.18
  assert_plist_value "$1" CFBundleVersion 21
  assert_plist_value "$2" CFBundleShortVersionString 0.3.18
  assert_plist_value "$2" CFBundleVersion 21
  grep -Fx '          body_path: docs/releases/v0.3.18.md' "$3" >/dev/null ||
    fail 'v0.3.18 release workflow body_path must select v0.3.18 notes'
  [[ -f "$4" ]] || fail 'v0.3.18 release notes file is missing'
}

test_v0318_release_metadata_contract() {
  local host="$ROOT/Resources/Info.plist"
  local widget="$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist"
  local workflow="$ROOT/.github/workflows/release.yml"
  local notes="$ROOT/docs/releases/v0.3.18.md"
  local wrong_host="$temp_root/v0318-wrong-host.plist"
  local wrong_widget="$temp_root/v0318-wrong-widget.plist"
  local wrong_workflow="$temp_root/v0318-wrong-workflow.yml"
  local prefix_host="$temp_root/v0318-prefix-host.plist"
  local prefix_widget="$temp_root/v0318-prefix-widget.plist"
  local prefix_workflow="$temp_root/v0318-prefix-workflow.yml"
  local output status

  v0318_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$notes"

  cp "$host" "$wrong_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.17' "$wrong_host"
  set +e
  output="$(v0318_release_metadata_contract_is_valid "$wrong_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.18, got 0.3.17' ]] ||
    fail 'wrong v0.3.18 host-version decoy was not rejected as expected'

  cp "$widget" "$wrong_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 20' "$wrong_widget"
  set +e
  output="$(v0318_release_metadata_contract_is_valid "$host" "$wrong_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 21, got 20' ]] ||
    fail 'wrong v0.3.18 widget-build decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.18\.md#docs/releases/v0.3.17.md#' "$workflow" > "$wrong_workflow"
  set +e
  output="$(v0318_release_metadata_contract_is_valid "$host" "$widget" "$wrong_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.18 notes'* ]] ||
    fail 'old v0.3.17 notes-path decoy was not rejected as expected'

  # 0.3.18 is the ninth two-digit patch: a value that is only a prefix of the
  # expected one (0.3.1, build 1, v0.3.1 notes) must never satisfy the contract.
  cp "$host" "$prefix_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.1' "$prefix_host"
  set +e
  output="$(v0318_release_metadata_contract_is_valid "$prefix_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.18, got 0.3.1' ]] ||
    fail 'prefix v0.3.1 host-version decoy was not rejected as expected'

  cp "$widget" "$prefix_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 1' "$prefix_widget"
  set +e
  output="$(v0318_release_metadata_contract_is_valid "$host" "$prefix_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 21, got 1' ]] ||
    fail 'prefix build-1 widget decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.18\.md#docs/releases/v0.3.1.md#' "$workflow" > "$prefix_workflow"
  set +e
  output="$(v0318_release_metadata_contract_is_valid "$host" "$widget" "$prefix_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.18 notes'* ]] ||
    fail 'prefix v0.3.1 notes-path decoy was not rejected as expected'
}

test_v0318_release_metadata_contract

v0317_release_metadata_contract_is_valid() {
  assert_plist_value "$1" CFBundleShortVersionString 0.3.17
  assert_plist_value "$1" CFBundleVersion 20
  assert_plist_value "$2" CFBundleShortVersionString 0.3.17
  assert_plist_value "$2" CFBundleVersion 20
  grep -Fx '          body_path: docs/releases/v0.3.17.md' "$3" >/dev/null ||
    fail 'v0.3.17 release workflow body_path must select v0.3.17 notes'
  [[ -f "$4" ]] || fail 'v0.3.17 release notes file is missing'
}

test_v0317_release_metadata_contract() {
  local host="$temp_root/v0317-valid-host.plist"
  local widget="$temp_root/v0317-valid-widget.plist"
  local workflow="$temp_root/v0317-valid-workflow.yml"
  local notes="$ROOT/docs/releases/v0.3.17.md"
  local wrong_host="$temp_root/v0317-wrong-host.plist"
  local wrong_widget="$temp_root/v0317-wrong-widget.plist"
  local wrong_workflow="$temp_root/v0317-wrong-workflow.yml"
  local prefix_host="$temp_root/v0317-prefix-host.plist"
  local prefix_widget="$temp_root/v0317-prefix-widget.plist"
  local prefix_workflow="$temp_root/v0317-prefix-workflow.yml"
  local output status

  cp "$ROOT/Resources/Info.plist" "$host"
  cp "$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist" "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.17' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 20' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.17' "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 20' "$widget"
  sed 's#body_path: .*#body_path: docs/releases/v0.3.17.md#' "$ROOT/.github/workflows/release.yml" > "$workflow"
  v0317_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$notes"

  cp "$host" "$wrong_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.16' "$wrong_host"
  set +e
  output="$(v0317_release_metadata_contract_is_valid "$wrong_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.17, got 0.3.16' ]] ||
    fail 'wrong v0.3.17 host-version decoy was not rejected as expected'

  cp "$widget" "$wrong_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 19' "$wrong_widget"
  set +e
  output="$(v0317_release_metadata_contract_is_valid "$host" "$wrong_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 20, got 19' ]] ||
    fail 'wrong v0.3.17 widget-build decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.17\.md#docs/releases/v0.3.16.md#' "$workflow" > "$wrong_workflow"
  set +e
  output="$(v0317_release_metadata_contract_is_valid "$host" "$widget" "$wrong_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.17 notes'* ]] ||
    fail 'old v0.3.16 notes-path decoy was not rejected as expected'

  # 0.3.17 is the eighth two-digit patch: a value that is only a prefix of the
  # expected one (0.3.1, build 1, v0.3.1 notes) must never satisfy the contract.
  cp "$host" "$prefix_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.1' "$prefix_host"
  set +e
  output="$(v0317_release_metadata_contract_is_valid "$prefix_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.17, got 0.3.1' ]] ||
    fail 'prefix v0.3.1 host-version decoy was not rejected as expected'

  cp "$widget" "$prefix_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 1' "$prefix_widget"
  set +e
  output="$(v0317_release_metadata_contract_is_valid "$host" "$prefix_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 20, got 1' ]] ||
    fail 'prefix build-1 widget decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.17\.md#docs/releases/v0.3.1.md#' "$workflow" > "$prefix_workflow"
  set +e
  output="$(v0317_release_metadata_contract_is_valid "$host" "$widget" "$prefix_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.17 notes'* ]] ||
    fail 'prefix v0.3.1 notes-path decoy was not rejected as expected'
}

test_v0317_release_metadata_contract

v0316_release_metadata_contract_is_valid() {
  assert_plist_value "$1" CFBundleShortVersionString 0.3.16
  assert_plist_value "$1" CFBundleVersion 19
  assert_plist_value "$2" CFBundleShortVersionString 0.3.16
  assert_plist_value "$2" CFBundleVersion 19
  grep -Fx '          body_path: docs/releases/v0.3.16.md' "$3" >/dev/null ||
    fail 'v0.3.16 release workflow body_path must select v0.3.16 notes'
  [[ -f "$4" ]] || fail 'v0.3.16 release notes file is missing'
}

test_v0316_release_metadata_contract() {
  local host="$temp_root/v0316-valid-host.plist"
  local widget="$temp_root/v0316-valid-widget.plist"
  local workflow="$temp_root/v0316-valid-workflow.yml"
  local notes="$ROOT/docs/releases/v0.3.16.md"
  local wrong_host="$temp_root/v0316-wrong-host.plist"
  local wrong_widget="$temp_root/v0316-wrong-widget.plist"
  local wrong_workflow="$temp_root/v0316-wrong-workflow.yml"
  local prefix_host="$temp_root/v0316-prefix-host.plist"
  local prefix_widget="$temp_root/v0316-prefix-widget.plist"
  local prefix_workflow="$temp_root/v0316-prefix-workflow.yml"
  local output status

  cp "$ROOT/Resources/Info.plist" "$host"
  cp "$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist" "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.16' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 19' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.16' "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 19' "$widget"
  sed 's#body_path: .*#body_path: docs/releases/v0.3.16.md#' "$ROOT/.github/workflows/release.yml" > "$workflow"
  v0316_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$notes"

  cp "$host" "$wrong_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.15' "$wrong_host"
  set +e
  output="$(v0316_release_metadata_contract_is_valid "$wrong_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.16, got 0.3.15' ]] ||
    fail 'wrong v0.3.16 host-version decoy was not rejected as expected'

  cp "$widget" "$wrong_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 18' "$wrong_widget"
  set +e
  output="$(v0316_release_metadata_contract_is_valid "$host" "$wrong_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 19, got 18' ]] ||
    fail 'wrong v0.3.16 widget-build decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.16\.md#docs/releases/v0.3.15.md#' "$workflow" > "$wrong_workflow"
  set +e
  output="$(v0316_release_metadata_contract_is_valid "$host" "$widget" "$wrong_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.16 notes'* ]] ||
    fail 'old v0.3.15 notes-path decoy was not rejected as expected'

  # 0.3.16 is the seventh two-digit patch: a value that is only a prefix of the
  # expected one (0.3.1, build 1, v0.3.1 notes) must never satisfy the contract.
  cp "$host" "$prefix_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.1' "$prefix_host"
  set +e
  output="$(v0316_release_metadata_contract_is_valid "$prefix_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.16, got 0.3.1' ]] ||
    fail 'prefix v0.3.1 host-version decoy was not rejected as expected'

  cp "$widget" "$prefix_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 1' "$prefix_widget"
  set +e
  output="$(v0316_release_metadata_contract_is_valid "$host" "$prefix_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 19, got 1' ]] ||
    fail 'prefix build-1 widget decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.16\.md#docs/releases/v0.3.1.md#' "$workflow" > "$prefix_workflow"
  set +e
  output="$(v0316_release_metadata_contract_is_valid "$host" "$widget" "$prefix_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.16 notes'* ]] ||
    fail 'prefix v0.3.1 notes-path decoy was not rejected as expected'
}

test_v0316_release_metadata_contract

v0315_release_metadata_contract_is_valid() {
  assert_plist_value "$1" CFBundleShortVersionString 0.3.15
  assert_plist_value "$1" CFBundleVersion 18
  assert_plist_value "$2" CFBundleShortVersionString 0.3.15
  assert_plist_value "$2" CFBundleVersion 18
  grep -Fx '          body_path: docs/releases/v0.3.15.md' "$3" >/dev/null ||
    fail 'v0.3.15 release workflow body_path must select v0.3.15 notes'
  [[ -f "$4" ]] || fail 'v0.3.15 release notes file is missing'
}

test_v0315_release_metadata_contract() {
  local host="$temp_root/v0315-valid-host.plist"
  local widget="$temp_root/v0315-valid-widget.plist"
  local workflow="$temp_root/v0315-valid-workflow.yml"
  local notes="$ROOT/docs/releases/v0.3.15.md"
  local wrong_host="$temp_root/v0315-wrong-host.plist"
  local wrong_widget="$temp_root/v0315-wrong-widget.plist"
  local wrong_workflow="$temp_root/v0315-wrong-workflow.yml"
  local prefix_host="$temp_root/v0315-prefix-host.plist"
  local prefix_widget="$temp_root/v0315-prefix-widget.plist"
  local prefix_workflow="$temp_root/v0315-prefix-workflow.yml"
  local output status

  cp "$ROOT/Resources/Info.plist" "$host"
  cp "$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist" "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.15' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 18' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.15' "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 18' "$widget"
  sed 's#body_path: .*#body_path: docs/releases/v0.3.15.md#' "$ROOT/.github/workflows/release.yml" > "$workflow"
  v0315_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$notes"

  cp "$host" "$wrong_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.14' "$wrong_host"
  set +e
  output="$(v0315_release_metadata_contract_is_valid "$wrong_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.15, got 0.3.14' ]] ||
    fail 'wrong v0.3.15 host-version decoy was not rejected as expected'

  cp "$widget" "$wrong_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 17' "$wrong_widget"
  set +e
  output="$(v0315_release_metadata_contract_is_valid "$host" "$wrong_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 18, got 17' ]] ||
    fail 'wrong v0.3.15 widget-build decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.15\.md#docs/releases/v0.3.14.md#' "$workflow" > "$wrong_workflow"
  set +e
  output="$(v0315_release_metadata_contract_is_valid "$host" "$widget" "$wrong_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.15 notes'* ]] ||
    fail 'old v0.3.14 notes-path decoy was not rejected as expected'

  # 0.3.15 is the sixth two-digit patch: a value that is only a prefix of the
  # expected one (0.3.1, build 1, v0.3.1 notes) must never satisfy the contract.
  cp "$host" "$prefix_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.1' "$prefix_host"
  set +e
  output="$(v0315_release_metadata_contract_is_valid "$prefix_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.15, got 0.3.1' ]] ||
    fail 'prefix v0.3.1 host-version decoy was not rejected as expected'

  cp "$widget" "$prefix_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 1' "$prefix_widget"
  set +e
  output="$(v0315_release_metadata_contract_is_valid "$host" "$prefix_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 18, got 1' ]] ||
    fail 'prefix build-1 widget decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.15\.md#docs/releases/v0.3.1.md#' "$workflow" > "$prefix_workflow"
  set +e
  output="$(v0315_release_metadata_contract_is_valid "$host" "$widget" "$prefix_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.15 notes'* ]] ||
    fail 'prefix v0.3.1 notes-path decoy was not rejected as expected'
}

test_v0315_release_metadata_contract

v0314_release_metadata_contract_is_valid() {
  assert_plist_value "$1" CFBundleShortVersionString 0.3.14
  assert_plist_value "$1" CFBundleVersion 17
  assert_plist_value "$2" CFBundleShortVersionString 0.3.14
  assert_plist_value "$2" CFBundleVersion 17
  grep -Fx '          body_path: docs/releases/v0.3.14.md' "$3" >/dev/null ||
    fail 'v0.3.14 release workflow body_path must select v0.3.14 notes'
  [[ -f "$4" ]] || fail 'v0.3.14 release notes file is missing'
}

test_v0314_release_metadata_contract() {
  local host="$temp_root/v0314-valid-host.plist"
  local widget="$temp_root/v0314-valid-widget.plist"
  local workflow="$temp_root/v0314-valid-workflow.yml"
  local notes="$ROOT/docs/releases/v0.3.14.md"
  local wrong_host="$temp_root/v0314-wrong-host.plist"
  local wrong_widget="$temp_root/v0314-wrong-widget.plist"
  local wrong_workflow="$temp_root/v0314-wrong-workflow.yml"
  local prefix_host="$temp_root/v0314-prefix-host.plist"
  local prefix_widget="$temp_root/v0314-prefix-widget.plist"
  local prefix_workflow="$temp_root/v0314-prefix-workflow.yml"
  local output status

  cp "$ROOT/Resources/Info.plist" "$host"
  cp "$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist" "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.14' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 17' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.14' "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 17' "$widget"
  sed 's#body_path: .*#body_path: docs/releases/v0.3.14.md#' "$ROOT/.github/workflows/release.yml" > "$workflow"
  v0314_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$notes"

  cp "$host" "$wrong_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.13' "$wrong_host"
  set +e
  output="$(v0314_release_metadata_contract_is_valid "$wrong_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.14, got 0.3.13' ]] ||
    fail 'wrong v0.3.14 host-version decoy was not rejected as expected'

  cp "$widget" "$wrong_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 16' "$wrong_widget"
  set +e
  output="$(v0314_release_metadata_contract_is_valid "$host" "$wrong_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 17, got 16' ]] ||
    fail 'wrong v0.3.14 widget-build decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.14\.md#docs/releases/v0.3.13.md#' "$workflow" > "$wrong_workflow"
  set +e
  output="$(v0314_release_metadata_contract_is_valid "$host" "$widget" "$wrong_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.14 notes'* ]] ||
    fail 'old v0.3.13 notes-path decoy was not rejected as expected'

  # 0.3.14 is the fifth two-digit patch: a value that is only a prefix of the
  # expected one (0.3.1, build 1, v0.3.1 notes) must never satisfy the contract.
  cp "$host" "$prefix_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.1' "$prefix_host"
  set +e
  output="$(v0314_release_metadata_contract_is_valid "$prefix_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.14, got 0.3.1' ]] ||
    fail 'prefix v0.3.1 host-version decoy was not rejected as expected'

  cp "$widget" "$prefix_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 1' "$prefix_widget"
  set +e
  output="$(v0314_release_metadata_contract_is_valid "$host" "$prefix_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 17, got 1' ]] ||
    fail 'prefix build-1 widget decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.14\.md#docs/releases/v0.3.1.md#' "$workflow" > "$prefix_workflow"
  set +e
  output="$(v0314_release_metadata_contract_is_valid "$host" "$widget" "$prefix_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.14 notes'* ]] ||
    fail 'prefix v0.3.1 notes-path decoy was not rejected as expected'
}

test_v0314_release_metadata_contract

v0313_release_metadata_contract_is_valid() {
  assert_plist_value "$1" CFBundleShortVersionString 0.3.13
  assert_plist_value "$1" CFBundleVersion 16
  assert_plist_value "$2" CFBundleShortVersionString 0.3.13
  assert_plist_value "$2" CFBundleVersion 16
  grep -Fx '          body_path: docs/releases/v0.3.13.md' "$3" >/dev/null ||
    fail 'v0.3.13 release workflow body_path must select v0.3.13 notes'
  [[ -f "$4" ]] || fail 'v0.3.13 release notes file is missing'
}

test_v0313_release_metadata_contract() {
  local host="$temp_root/v0313-valid-host.plist"
  local widget="$temp_root/v0313-valid-widget.plist"
  local workflow="$temp_root/v0313-valid-workflow.yml"
  local notes="$ROOT/docs/releases/v0.3.13.md"
  local wrong_host="$temp_root/v0313-wrong-host.plist"
  local wrong_widget="$temp_root/v0313-wrong-widget.plist"
  local wrong_workflow="$temp_root/v0313-wrong-workflow.yml"
  local prefix_host="$temp_root/v0313-prefix-host.plist"
  local prefix_widget="$temp_root/v0313-prefix-widget.plist"
  local prefix_workflow="$temp_root/v0313-prefix-workflow.yml"
  local output status

  cp "$ROOT/Resources/Info.plist" "$host"
  cp "$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist" "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.13' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 16' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.13' "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 16' "$widget"
  sed 's#body_path: .*#body_path: docs/releases/v0.3.13.md#' "$ROOT/.github/workflows/release.yml" > "$workflow"
  v0313_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$notes"

  cp "$host" "$wrong_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.12' "$wrong_host"
  set +e
  output="$(v0313_release_metadata_contract_is_valid "$wrong_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.13, got 0.3.12' ]] ||
    fail 'wrong v0.3.13 host-version decoy was not rejected as expected'

  cp "$widget" "$wrong_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 15' "$wrong_widget"
  set +e
  output="$(v0313_release_metadata_contract_is_valid "$host" "$wrong_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 16, got 15' ]] ||
    fail 'wrong v0.3.13 widget-build decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.13\.md#docs/releases/v0.3.12.md#' "$workflow" > "$wrong_workflow"
  set +e
  output="$(v0313_release_metadata_contract_is_valid "$host" "$widget" "$wrong_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.13 notes'* ]] ||
    fail 'old v0.3.12 notes-path decoy was not rejected as expected'

  # 0.3.13 is the fourth two-digit patch: a value that is only a prefix of the
  # expected one (0.3.1, build 1, v0.3.1 notes) must never satisfy the contract.
  cp "$host" "$prefix_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.1' "$prefix_host"
  set +e
  output="$(v0313_release_metadata_contract_is_valid "$prefix_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.13, got 0.3.1' ]] ||
    fail 'prefix v0.3.1 host-version decoy was not rejected as expected'

  cp "$widget" "$prefix_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 1' "$prefix_widget"
  set +e
  output="$(v0313_release_metadata_contract_is_valid "$host" "$prefix_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 16, got 1' ]] ||
    fail 'prefix build-1 widget decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.13\.md#docs/releases/v0.3.1.md#' "$workflow" > "$prefix_workflow"
  set +e
  output="$(v0313_release_metadata_contract_is_valid "$host" "$widget" "$prefix_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.13 notes'* ]] ||
    fail 'prefix v0.3.1 notes-path decoy was not rejected as expected'
}

test_v0313_release_metadata_contract

v0312_release_metadata_contract_is_valid() {
  assert_plist_value "$1" CFBundleShortVersionString 0.3.12
  assert_plist_value "$1" CFBundleVersion 15
  assert_plist_value "$2" CFBundleShortVersionString 0.3.12
  assert_plist_value "$2" CFBundleVersion 15
  grep -Fx '          body_path: docs/releases/v0.3.12.md' "$3" >/dev/null ||
    fail 'v0.3.12 release workflow body_path must select v0.3.12 notes'
  [[ -f "$4" ]] || fail 'v0.3.12 release notes file is missing'
}

test_v0312_release_metadata_contract() {
  local host="$temp_root/v0312-valid-host.plist"
  local widget="$temp_root/v0312-valid-widget.plist"
  local workflow="$temp_root/v0312-valid-workflow.yml"
  local notes="$ROOT/docs/releases/v0.3.12.md"
  local wrong_host="$temp_root/v0312-wrong-host.plist"
  local wrong_widget="$temp_root/v0312-wrong-widget.plist"
  local wrong_workflow="$temp_root/v0312-wrong-workflow.yml"
  local prefix_host="$temp_root/v0312-prefix-host.plist"
  local prefix_widget="$temp_root/v0312-prefix-widget.plist"
  local prefix_workflow="$temp_root/v0312-prefix-workflow.yml"
  local output status

  cp "$ROOT/Resources/Info.plist" "$host"
  cp "$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist" "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.12' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 15' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.12' "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 15' "$widget"
  sed 's#body_path: .*#body_path: docs/releases/v0.3.12.md#' "$ROOT/.github/workflows/release.yml" > "$workflow"
  v0312_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$notes"

  cp "$host" "$wrong_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.11' "$wrong_host"
  set +e
  output="$(v0312_release_metadata_contract_is_valid "$wrong_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.12, got 0.3.11' ]] ||
    fail 'wrong v0.3.12 host-version decoy was not rejected as expected'

  cp "$widget" "$wrong_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 14' "$wrong_widget"
  set +e
  output="$(v0312_release_metadata_contract_is_valid "$host" "$wrong_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 15, got 14' ]] ||
    fail 'wrong v0.3.12 widget-build decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.12\.md#docs/releases/v0.3.11.md#' "$workflow" > "$wrong_workflow"
  set +e
  output="$(v0312_release_metadata_contract_is_valid "$host" "$widget" "$wrong_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.12 notes'* ]] ||
    fail 'old v0.3.11 notes-path decoy was not rejected as expected'

  # 0.3.12 is the third two-digit patch: a value that is only a prefix of the
  # expected one (0.3.1, build 1, v0.3.1 notes) must never satisfy the contract.
  cp "$host" "$prefix_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.1' "$prefix_host"
  set +e
  output="$(v0312_release_metadata_contract_is_valid "$prefix_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.12, got 0.3.1' ]] ||
    fail 'prefix v0.3.1 host-version decoy was not rejected as expected'

  cp "$widget" "$prefix_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 1' "$prefix_widget"
  set +e
  output="$(v0312_release_metadata_contract_is_valid "$host" "$prefix_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 15, got 1' ]] ||
    fail 'prefix build-1 widget decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.12\.md#docs/releases/v0.3.1.md#' "$workflow" > "$prefix_workflow"
  set +e
  output="$(v0312_release_metadata_contract_is_valid "$host" "$widget" "$prefix_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.12 notes'* ]] ||
    fail 'prefix v0.3.1 notes-path decoy was not rejected as expected'
}

test_v0312_release_metadata_contract

v0311_release_metadata_contract_is_valid() {
  assert_plist_value "$1" CFBundleShortVersionString 0.3.11
  assert_plist_value "$1" CFBundleVersion 14
  assert_plist_value "$2" CFBundleShortVersionString 0.3.11
  assert_plist_value "$2" CFBundleVersion 14
  grep -Fx '          body_path: docs/releases/v0.3.11.md' "$3" >/dev/null ||
    fail 'v0.3.11 release workflow body_path must select v0.3.11 notes'
  [[ -f "$4" ]] || fail 'v0.3.11 release notes file is missing'
}

test_v0311_release_metadata_contract() {
  local host="$temp_root/v0311-valid-host.plist"
  local widget="$temp_root/v0311-valid-widget.plist"
  local workflow="$temp_root/v0311-valid-workflow.yml"
  local notes="$ROOT/docs/releases/v0.3.11.md"
  local wrong_host="$temp_root/v0311-wrong-host.plist"
  local wrong_widget="$temp_root/v0311-wrong-widget.plist"
  local wrong_workflow="$temp_root/v0311-wrong-workflow.yml"
  local prefix_host="$temp_root/v0311-prefix-host.plist"
  local prefix_widget="$temp_root/v0311-prefix-widget.plist"
  local prefix_workflow="$temp_root/v0311-prefix-workflow.yml"
  local output status

  cp "$ROOT/Resources/Info.plist" "$host"
  cp "$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist" "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.11' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 14' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.11' "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 14' "$widget"
  sed 's#body_path: .*#body_path: docs/releases/v0.3.11.md#' "$ROOT/.github/workflows/release.yml" > "$workflow"
  v0311_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$notes"

  cp "$host" "$wrong_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.10' "$wrong_host"
  set +e
  output="$(v0311_release_metadata_contract_is_valid "$wrong_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.11, got 0.3.10' ]] ||
    fail 'wrong v0.3.11 host-version decoy was not rejected as expected'

  cp "$widget" "$wrong_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 13' "$wrong_widget"
  set +e
  output="$(v0311_release_metadata_contract_is_valid "$host" "$wrong_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 14, got 13' ]] ||
    fail 'wrong v0.3.11 widget-build decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.11\.md#docs/releases/v0.3.10.md#' "$workflow" > "$wrong_workflow"
  set +e
  output="$(v0311_release_metadata_contract_is_valid "$host" "$widget" "$wrong_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.11 notes'* ]] ||
    fail 'old v0.3.10 notes-path decoy was not rejected as expected'

  # 0.3.11 is the second two-digit patch: a value that is only a prefix of the
  # expected one (0.3.1, build 1, v0.3.1 notes) must never satisfy the contract.
  cp "$host" "$prefix_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.1' "$prefix_host"
  set +e
  output="$(v0311_release_metadata_contract_is_valid "$prefix_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.11, got 0.3.1' ]] ||
    fail 'prefix v0.3.1 host-version decoy was not rejected as expected'

  cp "$widget" "$prefix_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 1' "$prefix_widget"
  set +e
  output="$(v0311_release_metadata_contract_is_valid "$host" "$prefix_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 14, got 1' ]] ||
    fail 'prefix build-1 widget decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.11\.md#docs/releases/v0.3.1.md#' "$workflow" > "$prefix_workflow"
  set +e
  output="$(v0311_release_metadata_contract_is_valid "$host" "$widget" "$prefix_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.11 notes'* ]] ||
    fail 'prefix v0.3.1 notes-path decoy was not rejected as expected'
}

test_v0311_release_metadata_contract

v0310_release_metadata_contract_is_valid() {
  assert_plist_value "$1" CFBundleShortVersionString 0.3.10
  assert_plist_value "$1" CFBundleVersion 13
  assert_plist_value "$2" CFBundleShortVersionString 0.3.10
  assert_plist_value "$2" CFBundleVersion 13
  grep -Fx '          body_path: docs/releases/v0.3.10.md' "$3" >/dev/null ||
    fail 'v0.3.10 release workflow body_path must select v0.3.10 notes'
  [[ -f "$4" ]] || fail 'v0.3.10 release notes file is missing'
}

test_v0310_release_metadata_contract() {
  local host="$temp_root/v0310-valid-host.plist"
  local widget="$temp_root/v0310-valid-widget.plist"
  local workflow="$temp_root/v0310-valid-workflow.yml"
  local notes="$ROOT/docs/releases/v0.3.10.md"
  local wrong_host="$temp_root/v0310-wrong-host.plist"
  local wrong_widget="$temp_root/v0310-wrong-widget.plist"
  local wrong_workflow="$temp_root/v0310-wrong-workflow.yml"
  local prefix_host="$temp_root/v0310-prefix-host.plist"
  local prefix_widget="$temp_root/v0310-prefix-widget.plist"
  local prefix_workflow="$temp_root/v0310-prefix-workflow.yml"
  local output status

  cp "$ROOT/Resources/Info.plist" "$host"
  cp "$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist" "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.10' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 13' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.10' "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 13' "$widget"
  sed 's#body_path: .*#body_path: docs/releases/v0.3.10.md#' "$ROOT/.github/workflows/release.yml" > "$workflow"
  v0310_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$notes"

  cp "$host" "$wrong_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.9' "$wrong_host"
  set +e
  output="$(v0310_release_metadata_contract_is_valid "$wrong_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.10'* ]] ||
    fail 'wrong v0.3.10 host-version decoy was not rejected as expected'

  cp "$widget" "$wrong_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 12' "$wrong_widget"
  set +e
  output="$(v0310_release_metadata_contract_is_valid "$host" "$wrong_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 13'* ]] ||
    fail 'wrong v0.3.10 widget-build decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.10\.md#docs/releases/v0.3.9.md#' "$workflow" > "$wrong_workflow"
  set +e
  output="$(v0310_release_metadata_contract_is_valid "$host" "$widget" "$wrong_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.10 notes'* ]] ||
    fail 'wrong v0.3.10 notes-path decoy was not rejected as expected'

  # 0.3.10 is the first two-digit patch: a value that is only a prefix of the
  # expected one (0.3.1, build 1, v0.3.1 notes) must never satisfy the contract.
  cp "$host" "$prefix_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.1' "$prefix_host"
  set +e
  output="$(v0310_release_metadata_contract_is_valid "$prefix_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.10, got 0.3.1' ]] ||
    fail 'prefix v0.3.1 host-version decoy was not rejected as expected'

  cp "$widget" "$prefix_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 1' "$prefix_widget"
  set +e
  output="$(v0310_release_metadata_contract_is_valid "$host" "$prefix_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 13, got 1' ]] ||
    fail 'prefix build-1 widget decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.10\.md#docs/releases/v0.3.1.md#' "$workflow" > "$prefix_workflow"
  set +e
  output="$(v0310_release_metadata_contract_is_valid "$host" "$widget" "$prefix_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.10 notes'* ]] ||
    fail 'prefix v0.3.1 notes-path decoy was not rejected as expected'
}

test_v0310_release_metadata_contract

v039_release_metadata_contract_is_valid() {
  assert_plist_value "$1" CFBundleShortVersionString 0.3.9
  assert_plist_value "$1" CFBundleVersion 12
  assert_plist_value "$2" CFBundleShortVersionString 0.3.9
  assert_plist_value "$2" CFBundleVersion 12
  grep -Fx '          body_path: docs/releases/v0.3.9.md' "$3" >/dev/null ||
    fail 'v0.3.9 release workflow body_path must select v0.3.9 notes'
  [[ -f "$4" ]] || fail 'v0.3.9 release notes file is missing'
}

test_v039_release_metadata_contract() {
  local host="$temp_root/v039-valid-host.plist"
  local widget="$temp_root/v039-valid-widget.plist"
  local workflow="$temp_root/v039-valid-workflow.yml"
  local notes="$ROOT/docs/releases/v0.3.9.md"
  local wrong_host="$temp_root/v039-wrong-host.plist"
  local wrong_widget="$temp_root/v039-wrong-widget.plist"
  local wrong_workflow="$temp_root/v039-wrong-workflow.yml"
  local output status

  cp "$ROOT/Resources/Info.plist" "$host"
  cp "$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist" "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.9' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 12' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.9' "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 12' "$widget"
  sed 's#body_path: .*#body_path: docs/releases/v0.3.9.md#' "$ROOT/.github/workflows/release.yml" > "$workflow"
  v039_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$notes"

  cp "$host" "$wrong_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.8' "$wrong_host"
  set +e
  output="$(v039_release_metadata_contract_is_valid "$wrong_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.9'* ]] ||
    fail 'wrong v0.3.9 host-version decoy was not rejected as expected'

  cp "$widget" "$wrong_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 11' "$wrong_widget"
  set +e
  output="$(v039_release_metadata_contract_is_valid "$host" "$wrong_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 12'* ]] ||
    fail 'wrong v0.3.9 widget-build decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.9\.md#docs/releases/v0.3.8.md#' "$workflow" > "$wrong_workflow"
  set +e
  output="$(v039_release_metadata_contract_is_valid "$host" "$widget" "$wrong_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.9 notes'* ]] ||
    fail 'wrong v0.3.9 notes-path decoy was not rejected as expected'
}

test_v039_release_metadata_contract

v038_release_metadata_contract_is_valid() {
  assert_plist_value "$1" CFBundleShortVersionString 0.3.8
  assert_plist_value "$1" CFBundleVersion 11
  assert_plist_value "$2" CFBundleShortVersionString 0.3.8
  assert_plist_value "$2" CFBundleVersion 11
  grep -Fx '          body_path: docs/releases/v0.3.8.md' "$3" >/dev/null ||
    fail 'v0.3.8 release workflow body_path must select v0.3.8 notes'
  [[ -f "$4" ]] || fail 'v0.3.8 release notes file is missing'
}

test_v038_release_metadata_contract() {
  local host="$temp_root/v038-valid-host.plist"
  local widget="$temp_root/v038-valid-widget.plist"
  local workflow="$temp_root/v038-valid-workflow.yml"
  local notes="$ROOT/docs/releases/v0.3.8.md"
  local wrong_host="$temp_root/v038-wrong-host.plist"
  local wrong_widget="$temp_root/v038-wrong-widget.plist"
  local wrong_workflow="$temp_root/v038-wrong-workflow.yml"
  local output status

  cp "$ROOT/Resources/Info.plist" "$host"
  cp "$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist" "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.8' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 11' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.8' "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 11' "$widget"
  sed 's#body_path: .*#body_path: docs/releases/v0.3.8.md#' "$ROOT/.github/workflows/release.yml" > "$workflow"
  v038_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$notes"

  cp "$host" "$wrong_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.7' "$wrong_host"
  set +e
  output="$(v038_release_metadata_contract_is_valid "$wrong_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.8'* ]] ||
    fail 'wrong v0.3.8 host-version decoy was not rejected as expected'

  cp "$widget" "$wrong_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 10' "$wrong_widget"
  set +e
  output="$(v038_release_metadata_contract_is_valid "$host" "$wrong_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 11'* ]] ||
    fail 'wrong v0.3.8 widget-build decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.8\.md#docs/releases/v0.3.7.md#' "$workflow" > "$wrong_workflow"
  set +e
  output="$(v038_release_metadata_contract_is_valid "$host" "$widget" "$wrong_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.8 notes'* ]] ||
    fail 'wrong v0.3.8 notes-path decoy was not rejected as expected'
}

test_v038_release_metadata_contract

v0318_public_release_contract_is_valid() {
  ruby - "$1" "$2" <<'RUBY'
readme, status = ARGV.map { |path| File.read(path) }
[
  'Needlbar v0.3.18 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.18 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.18/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.18/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.18 release:',
  'from the v0.3.18 GitHub Release.',
  'The public v0.3.18 ZIP is the production artifact',
  'distribution is v0.3.18 above.',
  '## New in v0.3.18'
].each { |fact| abort "v0.3.18 README missing #{fact.inspect}" unless readme.include?(fact) }
abort 'v0.3.18 README retains preparation wording' if readme.match?(/prepared v0\.3\.18|v0\.3\.18 prepared|v0\.3\.18 is prepared for public release|Prepared for the next release|This describes the next release|Merged, not yet released|not yet released/i)
abort 'v0.3.18 README retains stale distribution' if readme.match?(/releases\/download\/v0\.3\.17\/|install the public v0\.3\.17 release|from the v0\.3\.17 GitHub Release|Needlbar v0\.3\.17 is publicly available|The public v0\.3\.17 ZIP|distribution is v0\.3\.17 above/)

record = status.match(/^## 2026-12-17 v0\.3\.18 public artifact verified\n(.*?)(?=^## |\z)/m)
abort 'v0.3.18 public record missing' unless record
evidence = record[1].gsub(/\s+/, ' ')
[
  'completed with both validate and publish SUCCESS at frozen release G `6a36b5704add7737583c52d41b00a29eef323bc5`',
  'Tag `v0.3.18` was created at G and must never be retargeted.',
  'Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.18',
  'Release ID: `485697271`; published `2026-12-17T01:30:45Z`.',
  'The release has exactly two assets.',
  'Public ZIP asset ID: `893383404`; checksum sidecar asset ID: `893383401`.',
  'Public ZIP (9993028 bytes) SHA-256: `fabd6baa4bf3369188c2db27b672170694530034980d18d5c4e73b609a4aea94`.',
  'Public checksum sidecar (91 bytes) SHA-256: `191cfa9f13fe9abbb55bc7885391c86c25adcd37ff400b88159bc9a177135289`.',
  'independent tagged Release run `49946685590`',
  'Tagless run `49934372024` previously completed validation SUCCESS with publish SKIPPED',
  'Extracted host and widget report 0.3.18 / 21, with minimum macOS 14.0, and are arm64 executables.',
  'Strict deep Developer ID signature (`codesign --verify --deep --strict`), team `3BMF4LM6TM`, hardened runtime, stapled ticket, and Gatekeeper acceptance passed',
  'Gatekeeper assessed the source as Notarized Developer ID.',
  'smoke passed.',
  'Public verification does not establish native macOS 14, overnight/reset, authentication renewal or sustained unattended recovery acceptance.',
  'v0.3.18 ships the native panel behaviour (PR #100), the redesign tokens and widget fixes (PR #102)',
  'the Menu Bar & Dashboard page with System Info (PR #107), prepared in PR #108.',
  'Homebrew: `taejunoh/homebrew-tap` commit `90e612ece962b98365c6906bcc7180537ea8d58b`',
  'Automatic Claude checks stay opt-in.',
  'host `7823af09e27078aafd0005d67d708966bedb26c5`, widget `f51918d79945f7b1ef1c29cea6cbe80b3da9eeb3`',
  'The tagless run\'s ZIP (SHA-256 `4172748203fd1c630d5bc02aa31af352f732aa29cf8ec2fab3c15b867d43cca7`) is not the public asset',
  '`cask-edit.py`, `ruby -c`, `brew style`, strict online `brew audit --cask` and `brew fetch --cask --force` passed, and the fetched cache file\'s SHA-256 matched.',
  'Main CI at G: run `49934369817` failed on attempt 1 in one test, `RefreshCoordinatorTests.swift:852`',
  'Attempt 2 passed.',
  'the public v0.3.18 build was installed to `/Applications` on 2026-12-16 US Eastern (2026-12-17T01:55Z).',
  'The staged CDHashes equalled the public ones above',
  'The backup is `needlbar-runtime/backups/pre-v0318-78c35f2.wlkNs5`.',
  'with the last-known Claude reading dimmed, "Last known" with its time, the Critical mark kept and Fable dimmed.'
].each { |fact| abort "v0.3.18 public record missing #{fact.inspect}" unless evidence.include?(fact) }
RUBY
}

test_v0318_public_release_contract() {
  local readme="$ROOT/README.md" status="$ROOT/docs/STATUS.md"
  local decoy_readme="$temp_root/v0318-public-readme-decoy.md"
  local decoy_status="$temp_root/v0318-public-status-decoy.md"
  local output rc mutation

  v0318_public_release_contract_is_valid "$readme" "$status" || fail 'current v0.3.18 public contract is invalid'
  # 0.3.18 is the ninth two-digit patch: besides stale v0.3.17 text, a v0.3.1
  # value that is only a prefix of the expected one must never satisfy it, and
  # "not yet released" wording in any case must be rejected.
  for mutation in stale-availability stale-zip stale-sidecar stale-install-heading stale-install stale-production-zip stale-distribution \
    prepared prepared-heading prepared-positioning prepared-terms not-yet-released merged-not-yet-released \
    prefix-availability prefix-zip prefix-sidecar prefix-install-heading prefix-install prefix-production-zip prefix-distribution prefix-heading; do
    ruby - "$readme" "$decoy_readme" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
terms = "### Claude Code and Anthropic's terms\n\n"
from, to = case mutation
when 'stale-availability' then ['Needlbar v0.3.18 is publicly available', 'Needlbar v0.3.17 is publicly available']
when 'stale-zip' then ['download/v0.3.18/Needlbar-macos-arm64.zip)', 'download/v0.3.17/Needlbar-macos-arm64.zip)']
when 'stale-sidecar' then ['download/v0.3.18/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.17/Needlbar-macos-arm64.zip.sha256)']
when 'stale-install-heading' then ['To install the public v0.3.18 release:', 'To install the public v0.3.17 release:']
when 'stale-install' then ['from the v0.3.18 GitHub Release.', 'from the v0.3.17 GitHub Release.']
when 'stale-production-zip' then ['The public v0.3.18 ZIP', 'The public v0.3.17 ZIP']
when 'stale-distribution' then ['distribution is v0.3.18 above.', 'distribution is v0.3.17 above.']
when 'prepared' then ['v0.3.18 is publicly available', 'v0.3.18 is prepared for public release']
when 'prepared-heading' then ['## New in v0.3.18', '## New in v0.3.18 prepared']
when 'prepared-positioning' then ['in one menu bar. Needlbar reads no Claude credentials', 'in one menu bar. Prepared for the next release: Needlbar reads no Claude credentials']
when 'prepared-terms' then [terms, "#{terms}This describes the next release, prepared but not yet released.\n\n"]
when 'not-yet-released' then [terms, "#{terms}Not yet released: this changes the Claude checks.\n\n"]
when 'merged-not-yet-released' then [terms, "#{terms}Merged, not yet released.\n\n"]
when 'prefix-availability' then ['Needlbar v0.3.18 is publicly available', 'Needlbar v0.3.1 is publicly available']
when 'prefix-zip' then ['download/v0.3.18/Needlbar-macos-arm64.zip)', 'download/v0.3.1/Needlbar-macos-arm64.zip)']
when 'prefix-sidecar' then ['download/v0.3.18/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.1/Needlbar-macos-arm64.zip.sha256)']
when 'prefix-install-heading' then ['To install the public v0.3.18 release:', 'To install the public v0.3.1 release:']
when 'prefix-install' then ['from the v0.3.18 GitHub Release.', 'from the v0.3.1 GitHub Release.']
when 'prefix-production-zip' then ['The public v0.3.18 ZIP', 'The public v0.3.1 ZIP']
when 'prefix-distribution' then ['distribution is v0.3.18 above.', 'distribution is v0.3.1 above.']
when 'prefix-heading' then ['## New in v0.3.18', '## New in v0.3.1']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0318_public_release_contract_is_valid "$decoy_readme" "$status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.18 README'* ]] || fail "v0.3.18 $mutation README decoy was not rejected correctly"
  done

  # Each decoy rewrites the first occurrence, so these values must first
  # appear in the v0.3.18 record (keep them unique in STATUS).
  for mutation in zip-sha sidecar-sha tagged-run tagless-run frozen-g tagless-zip host-cdhash tap-commit ci-run prefix-release prefix-version; do
    ruby - "$status" "$decoy_status" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'zip-sha' then ['fabd6baa4bf3369188c2db27b672170694530034980d18d5c4e73b609a4aea94', '0' * 64]
when 'sidecar-sha' then ['191cfa9f13fe9abbb55bc7885391c86c25adcd37ff400b88159bc9a177135289', '0' * 64]
when 'tagged-run' then ['49946685590', '49946685590'.succ]
when 'tagless-run' then ['49934372024', '49934372024'.succ]
when 'frozen-g' then ['6a36b5704add7737583c52d41b00a29eef323bc5', '0' * 40]
when 'tagless-zip' then ['4172748203fd1c630d5bc02aa31af352f732aa29cf8ec2fab3c15b867d43cca7', '0' * 64]
when 'host-cdhash' then ['7823af09e27078aafd0005d67d708966bedb26c5', '0' * 40]
when 'tap-commit' then ['90e612ece962b98365c6906bcc7180537ea8d58b', '0' * 40]
when 'ci-run' then ['49934369817', '49934369817'.succ]
when 'prefix-release' then ['releases/tag/v0.3.18', 'releases/tag/v0.3.1']
when 'prefix-version' then ['report 0.3.18 / 21,', 'report 0.3.1 / 21,']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0318_public_release_contract_is_valid "$readme" "$decoy_status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.18 public record missing'* ]] || fail "v0.3.18 incorrect $mutation decoy was not rejected correctly"
  done
}

test_v0318_public_release_contract

historical_v0317_readme="$temp_root/v0317-historical-public-readme.md"
ruby - "$ROOT/README.md" "$historical_v0317_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'historical fixture: v0.3.18 section missing' unless document.sub!(/^## New in v0\.3\.18\n.*?(?=^## |\z)/m, '')
{
  'Needlbar v0.3.18 is publicly available' => 'Needlbar v0.3.17 is publicly available',
  '[Download Needlbar v0.3.18 for Apple Silicon]' => '[Download Needlbar v0.3.17 for Apple Silicon]',
  'releases/download/v0.3.18/' => 'releases/download/v0.3.17/',
  'To install the public v0.3.18 release:' => 'To install the public v0.3.17 release:',
  'from the v0.3.18 GitHub Release.' => 'from the v0.3.17 GitHub Release.',
  'The public v0.3.18 ZIP' => 'The public v0.3.17 ZIP',
  'distribution is v0.3.18 above.' => 'distribution is v0.3.17 above.'
}.each do |from, to|
  abort "historical fixture: missing #{from.inspect}" unless document.include?(from)
  document = document.gsub(from, to)
end
# Body text may say "since v0.3.18"; the older fixtures must not name the version.
document = document.gsub('v0.3.18', 'a later release')
abort 'historical fixture: v0.3.18 text remains' if document.include?('0.3.18')
File.write(destination, document)
RUBY

v0317_public_release_contract_is_valid() {
  ruby - "$1" "$2" <<'RUBY'
readme, status = ARGV.map { |path| File.read(path) }
[
  'Needlbar v0.3.17 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.17 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.17/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.17/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.17 release:',
  'from the v0.3.17 GitHub Release.',
  'The public v0.3.17 ZIP is the production artifact',
  'distribution is v0.3.17 above.',
  '## New in v0.3.17'
].each { |fact| abort "v0.3.17 README missing #{fact.inspect}" unless readme.include?(fact) }
abort 'v0.3.17 README retains preparation wording' if readme.match?(/prepared v0\.3\.17|v0\.3\.17 prepared|v0\.3\.17 is prepared for public release|Prepared for the next release|This describes the next release|Merged, not yet released|not yet released/i)
abort 'v0.3.17 README retains stale distribution' if readme.match?(/releases\/download\/v0\.3\.16\/|install the public v0\.3\.16 release|from the v0\.3\.16 GitHub Release|Needlbar v0\.3\.16 is publicly available|The public v0\.3\.16 ZIP|distribution is v0\.3\.16 above/)

record = status.match(/^## 2026-12-15 v0\.3\.17 public artifact verified\n(.*?)(?=^## |\z)/m)
abort 'v0.3.17 public record missing' unless record
evidence = record[1].gsub(/\s+/, ' ')
[
  'completed with both validate and publish SUCCESS at frozen release G `ada4d61283a107b75d0318fe5bd421212a8cc90e`',
  'Annotated tag object `a6d22eceb4081083c6f61e9a5bcca571cc3d0d08` peels exactly to G',
  'Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.17',
  'Release ID: `483188062`; published `2026-12-15T12:25:35Z`.',
  'The release has exactly two assets.',
  'Public ZIP asset ID: `885004700`; checksum sidecar asset ID: `885004696`.',
  'Public ZIP (9833435 bytes) SHA-256: `8599da5fe431b02d583ddfc4f9f7bf97b803d6284842d0b14962c5e25e4e5d0a`.',
  'Public checksum sidecar (91 bytes) SHA-256: `34211a4ce00c8f2a2c57f09ac48ca94a415f0661298c7fc1ed46d5a4815524c3`.',
  'independent tagged Release run `49536683425`',
  'Tagless run `49533901350` previously completed validation SUCCESS with publish SKIPPED',
  'Extracted host and widget report 0.3.17 / 20, with minimum macOS 14.0, and are arm64 executables.',
  'Strict deep Developer ID signature (`codesign --verify --deep --strict`), team `3BMF4LM6TM`, hardened runtime, stapled ticket, and Gatekeeper acceptance passed',
  'Gatekeeper assessed the source as Notarized Developer ID.',
  'smoke passed.',
  'Public verification does not establish native macOS 14, overnight/reset, authentication renewal or sustained unattended recovery acceptance.',
  'v0.3.17 ships the design-review fixes (PR #92), the app icon and the gauge glyph (PR #93)',
  'Homebrew: `taejunoh/homebrew-tap` commit `27b2a31`',
  'Automatic Claude checks stay opt-in.'
].each { |fact| abort "v0.3.17 public record missing #{fact.inspect}" unless evidence.include?(fact) }
RUBY
}

test_v0317_public_release_contract() {
  local readme="$historical_v0317_readme" status="$ROOT/docs/STATUS.md"
  local decoy_readme="$temp_root/v0317-public-readme-decoy.md"
  local decoy_status="$temp_root/v0317-public-status-decoy.md"
  local output rc mutation

  v0317_public_release_contract_is_valid "$readme" "$status" || fail 'historical v0.3.17 public contract is invalid'
  # 0.3.17 is the eighth two-digit patch: besides stale v0.3.16 text, a v0.3.1
  # value that is only a prefix of the expected one must never satisfy it, and
  # "not yet released" wording in any case must be rejected.
  for mutation in stale-availability stale-zip stale-sidecar stale-install-heading stale-install stale-production-zip stale-distribution \
    prepared prepared-heading prepared-positioning prepared-terms not-yet-released merged-not-yet-released \
    prefix-availability prefix-zip prefix-sidecar prefix-install-heading prefix-install prefix-production-zip prefix-distribution prefix-heading; do
    ruby - "$readme" "$decoy_readme" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
terms = "### Claude Code and Anthropic's terms\n\n"
from, to = case mutation
when 'stale-availability' then ['Needlbar v0.3.17 is publicly available', 'Needlbar v0.3.16 is publicly available']
when 'stale-zip' then ['download/v0.3.17/Needlbar-macos-arm64.zip)', 'download/v0.3.16/Needlbar-macos-arm64.zip)']
when 'stale-sidecar' then ['download/v0.3.17/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.16/Needlbar-macos-arm64.zip.sha256)']
when 'stale-install-heading' then ['To install the public v0.3.17 release:', 'To install the public v0.3.16 release:']
when 'stale-install' then ['from the v0.3.17 GitHub Release.', 'from the v0.3.16 GitHub Release.']
when 'stale-production-zip' then ['The public v0.3.17 ZIP', 'The public v0.3.16 ZIP']
when 'stale-distribution' then ['distribution is v0.3.17 above.', 'distribution is v0.3.16 above.']
when 'prepared' then ['v0.3.17 is publicly available', 'v0.3.17 is prepared for public release']
when 'prepared-heading' then ['## New in v0.3.17', '## New in v0.3.17 prepared']
when 'prepared-positioning' then ['in one menu bar. Needlbar reads no Claude credentials', 'in one menu bar. Prepared for the next release: Needlbar reads no Claude credentials']
when 'prepared-terms' then [terms, "#{terms}This describes the next release, prepared but not yet released.\n\n"]
when 'not-yet-released' then [terms, "#{terms}Not yet released: this changes the Claude checks.\n\n"]
when 'merged-not-yet-released' then [terms, "#{terms}Merged, not yet released.\n\n"]
when 'prefix-availability' then ['Needlbar v0.3.17 is publicly available', 'Needlbar v0.3.1 is publicly available']
when 'prefix-zip' then ['download/v0.3.17/Needlbar-macos-arm64.zip)', 'download/v0.3.1/Needlbar-macos-arm64.zip)']
when 'prefix-sidecar' then ['download/v0.3.17/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.1/Needlbar-macos-arm64.zip.sha256)']
when 'prefix-install-heading' then ['To install the public v0.3.17 release:', 'To install the public v0.3.1 release:']
when 'prefix-install' then ['from the v0.3.17 GitHub Release.', 'from the v0.3.1 GitHub Release.']
when 'prefix-production-zip' then ['The public v0.3.17 ZIP', 'The public v0.3.1 ZIP']
when 'prefix-distribution' then ['distribution is v0.3.17 above.', 'distribution is v0.3.1 above.']
when 'prefix-heading' then ['## New in v0.3.17', '## New in v0.3.1']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0317_public_release_contract_is_valid "$decoy_readme" "$status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.17 README'* ]] || fail "v0.3.17 $mutation README decoy was not rejected correctly"
  done

  # Each decoy rewrites the first occurrence, so these values must first
  # appear in the v0.3.17 record (keep them unique in STATUS).
  for mutation in zip-sha sidecar-sha tagged-run tagless-run tag-object prefix-release prefix-version; do
    ruby - "$status" "$decoy_status" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'zip-sha' then ['8599da5fe431b02d583ddfc4f9f7bf97b803d6284842d0b14962c5e25e4e5d0a', '0' * 64]
when 'sidecar-sha' then ['34211a4ce00c8f2a2c57f09ac48ca94a415f0661298c7fc1ed46d5a4815524c3', '0' * 64]
when 'tagged-run' then ['49536683425', '49536683425'.succ]
when 'tagless-run' then ['49533901350', '49533901350'.succ]
when 'tag-object' then ['a6d22eceb4081083c6f61e9a5bcca571cc3d0d08', '0' * 40]
when 'prefix-release' then ['releases/tag/v0.3.17', 'releases/tag/v0.3.1']
when 'prefix-version' then ['report 0.3.17 / 20,', 'report 0.3.1 / 20,']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0317_public_release_contract_is_valid "$readme" "$decoy_status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.17 public record missing'* ]] || fail "v0.3.17 incorrect $mutation decoy was not rejected correctly"
  done
}

test_v0317_public_release_contract

historical_v0316_readme="$temp_root/v0316-historical-public-readme.md"
ruby - "$historical_v0317_readme" "$historical_v0316_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'historical fixture: v0.3.17 section missing' unless document.sub!(/^## New in v0\.3\.17\n.*?(?=^## |\z)/m, '')
{
  'Needlbar v0.3.17 is publicly available' => 'Needlbar v0.3.16 is publicly available',
  '[Download Needlbar v0.3.17 for Apple Silicon]' => '[Download Needlbar v0.3.16 for Apple Silicon]',
  'releases/download/v0.3.17/' => 'releases/download/v0.3.16/',
  'To install the public v0.3.17 release:' => 'To install the public v0.3.16 release:',
  'from the v0.3.17 GitHub Release.' => 'from the v0.3.16 GitHub Release.',
  'The public v0.3.17 ZIP' => 'The public v0.3.16 ZIP',
  'distribution is v0.3.17 above.' => 'distribution is v0.3.16 above.'
}.each do |from, to|
  abort "historical fixture: missing #{from.inspect}" unless document.include?(from)
  document = document.gsub(from, to)
end
# Body text may say "since v0.3.17"; the older fixtures must not name the version.
document = document.gsub('v0.3.17', 'a later release')
abort 'historical fixture: v0.3.17 text remains' if document.include?('0.3.17')
File.write(destination, document)
RUBY

v0316_public_release_contract_is_valid() {
  ruby - "$1" "$2" <<'RUBY'
readme, status = ARGV.map { |path| File.read(path) }
[
  'Needlbar v0.3.16 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.16 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.16/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.16/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.16 release:',
  'from the v0.3.16 GitHub Release.',
  'The public v0.3.16 ZIP is the production artifact',
  'distribution is v0.3.16 above.',
  '## New in v0.3.16'
].each { |fact| abort "v0.3.16 README missing #{fact.inspect}" unless readme.include?(fact) }
abort 'v0.3.16 README retains preparation wording' if readme.match?(/prepared v0\.3\.16|v0\.3\.16 prepared|v0\.3\.16 is prepared for public release|Prepared for the next release|This describes the next release|Merged, not yet released|not yet released/i)
abort 'v0.3.16 README retains stale distribution' if readme.match?(/releases\/download\/v0\.3\.15\/|install the public v0\.3\.15 release|from the v0\.3\.15 GitHub Release|Needlbar v0\.3\.15 is publicly available|The public v0\.3\.15 ZIP|distribution is v0\.3\.15 above/)

record = status.match(/^## 2026-12-10 v0\.3\.16 public artifact verified\n(.*?)(?=^## |\z)/m)
abort 'v0.3.16 public record missing' unless record
evidence = record[1].gsub(/\s+/, ' ')
[
  'completed with both validate and publish SUCCESS at frozen release G `1e42b32e7e38dbfcabacbbf0ec3e9ef7a824773c`',
  'Annotated tag object `c6bfb18b22a312d0615e61309e802648b6a9bdc8` peels exactly to G',
  'Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.16',
  'Release ID: `477474836`; published `2026-12-10T23:49:51Z`.',
  'The release has exactly two assets.',
  'Public ZIP asset ID: `862874979`; checksum sidecar asset ID: `862874980`.',
  'Public ZIP (7305681 bytes) SHA-256: `e85c0f51ab9a22c32ddf056d0bc30470de14e9f5372d88a6cbc3db3633fddbc7`.',
  'Public checksum sidecar (91 bytes) SHA-256: `df02557a3f2b0669274d766155042ae7ddcde772a77daf2ae8a03233023b7c3c`.',
  'independent tagged Release run `48664844352`',
  'Tagless run `48609870042` previously completed validation SUCCESS with publish SKIPPED',
  'Extracted host and widget report 0.3.16 / 19, with minimum macOS 14.0, and are arm64 executables.',
  'Strict deep Developer ID signature (`codesign --verify --deep --strict`), team `3BMF4LM6TM`, hardened runtime, stapled ticket, and Gatekeeper acceptance passed',
  'Gatekeeper assessed the source as Notarized Developer ID.',
  'smoke passed.',
  'Public verification does not establish native macOS 14, overnight/reset, authentication renewal or sustained unattended recovery acceptance.',
  'v0.3.16 ships no timed Claude runs and no automatic retry (PR #67)',
  'Homebrew: `taejunoh/homebrew-tap` commit `15a00c8`',
  'Automatic Claude checks stay opt-in.'
].each { |fact| abort "v0.3.16 public record missing #{fact.inspect}" unless evidence.include?(fact) }
RUBY
}

test_v0316_public_release_contract() {
  local readme="$historical_v0316_readme" status="$ROOT/docs/STATUS.md"
  local decoy_readme="$temp_root/v0316-public-readme-decoy.md"
  local decoy_status="$temp_root/v0316-public-status-decoy.md"
  local output rc mutation

  v0316_public_release_contract_is_valid "$readme" "$status" || fail 'historical v0.3.16 public contract is invalid'
  # 0.3.16 is the seventh two-digit patch: besides stale v0.3.15 text, a v0.3.1
  # value that is only a prefix of the expected one must never satisfy it, and
  # "not yet released" wording in any case must be rejected.
  for mutation in stale-availability stale-zip stale-sidecar stale-install-heading stale-install stale-production-zip stale-distribution \
    prepared prepared-heading prepared-positioning prepared-terms not-yet-released merged-not-yet-released \
    prefix-availability prefix-zip prefix-sidecar prefix-install-heading prefix-install prefix-production-zip prefix-distribution prefix-heading; do
    ruby - "$readme" "$decoy_readme" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
terms = "### Claude Code and Anthropic's terms\n\n"
from, to = case mutation
when 'stale-availability' then ['Needlbar v0.3.16 is publicly available', 'Needlbar v0.3.15 is publicly available']
when 'stale-zip' then ['download/v0.3.16/Needlbar-macos-arm64.zip)', 'download/v0.3.15/Needlbar-macos-arm64.zip)']
when 'stale-sidecar' then ['download/v0.3.16/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.15/Needlbar-macos-arm64.zip.sha256)']
when 'stale-install-heading' then ['To install the public v0.3.16 release:', 'To install the public v0.3.15 release:']
when 'stale-install' then ['from the v0.3.16 GitHub Release.', 'from the v0.3.15 GitHub Release.']
when 'stale-production-zip' then ['The public v0.3.16 ZIP', 'The public v0.3.15 ZIP']
when 'stale-distribution' then ['distribution is v0.3.16 above.', 'distribution is v0.3.15 above.']
when 'prepared' then ['v0.3.16 is publicly available', 'v0.3.16 is prepared for public release']
when 'prepared-heading' then ['## New in v0.3.16', '## New in v0.3.16 prepared']
when 'prepared-positioning' then ['in one menu bar. Needlbar reads no Claude credentials', 'in one menu bar. Prepared for the next release: Needlbar reads no Claude credentials']
when 'prepared-terms' then [terms, "#{terms}This describes the next release, prepared but not yet released.\n\n"]
when 'not-yet-released' then [terms, "#{terms}Not yet released: this changes the Claude checks.\n\n"]
when 'merged-not-yet-released' then [terms, "#{terms}Merged, not yet released.\n\n"]
when 'prefix-availability' then ['Needlbar v0.3.16 is publicly available', 'Needlbar v0.3.1 is publicly available']
when 'prefix-zip' then ['download/v0.3.16/Needlbar-macos-arm64.zip)', 'download/v0.3.1/Needlbar-macos-arm64.zip)']
when 'prefix-sidecar' then ['download/v0.3.16/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.1/Needlbar-macos-arm64.zip.sha256)']
when 'prefix-install-heading' then ['To install the public v0.3.16 release:', 'To install the public v0.3.1 release:']
when 'prefix-install' then ['from the v0.3.16 GitHub Release.', 'from the v0.3.1 GitHub Release.']
when 'prefix-production-zip' then ['The public v0.3.16 ZIP', 'The public v0.3.1 ZIP']
when 'prefix-distribution' then ['distribution is v0.3.16 above.', 'distribution is v0.3.1 above.']
when 'prefix-heading' then ['## New in v0.3.16', '## New in v0.3.1']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0316_public_release_contract_is_valid "$decoy_readme" "$status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.16 README'* ]] || fail "v0.3.16 $mutation README decoy was not rejected correctly"
  done

  # Each decoy rewrites the first occurrence, so these values must first
  # appear in the v0.3.16 record (keep them unique in STATUS).
  for mutation in zip-sha sidecar-sha tagged-run tagless-run tag-object prefix-release prefix-version; do
    ruby - "$status" "$decoy_status" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'zip-sha' then ['e85c0f51ab9a22c32ddf056d0bc30470de14e9f5372d88a6cbc3db3633fddbc7', '0' * 64]
when 'sidecar-sha' then ['df02557a3f2b0669274d766155042ae7ddcde772a77daf2ae8a03233023b7c3c', '0' * 64]
when 'tagged-run' then ['48664844352', '48664844352'.succ]
when 'tagless-run' then ['48609870042', '48609870042'.succ]
when 'tag-object' then ['c6bfb18b22a312d0615e61309e802648b6a9bdc8', '0' * 40]
when 'prefix-release' then ['releases/tag/v0.3.16', 'releases/tag/v0.3.1']
when 'prefix-version' then ['report 0.3.16 / 19,', 'report 0.3.1 / 19,']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0316_public_release_contract_is_valid "$readme" "$decoy_status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.16 public record missing'* ]] || fail "v0.3.16 incorrect $mutation decoy was not rejected correctly"
  done
}

test_v0316_public_release_contract

historical_v0315_readme="$temp_root/v0315-historical-public-readme.md"
ruby - "$historical_v0316_readme" "$historical_v0315_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'historical fixture: v0.3.16 section missing' unless document.sub!(/^## New in v0\.3\.16\n.*?(?=^## |\z)/m, '')
{
  'Needlbar v0.3.16 is publicly available' => 'Needlbar v0.3.15 is publicly available',
  '[Download Needlbar v0.3.16 for Apple Silicon]' => '[Download Needlbar v0.3.15 for Apple Silicon]',
  'releases/download/v0.3.16/' => 'releases/download/v0.3.15/',
  'To install the public v0.3.16 release:' => 'To install the public v0.3.15 release:',
  'from the v0.3.16 GitHub Release.' => 'from the v0.3.15 GitHub Release.',
  'The public v0.3.16 ZIP' => 'The public v0.3.15 ZIP',
  'distribution is v0.3.16 above.' => 'distribution is v0.3.15 above.'
}.each do |from, to|
  abort "historical fixture: missing #{from.inspect}" unless document.include?(from)
  document = document.gsub(from, to)
end
# The v0.3.15 fixture must carry no v0.3.16 text.
abort 'historical fixture: v0.3.16 text remains' if document.include?('0.3.16')
File.write(destination, document)
RUBY

v0315_public_release_contract_is_valid() {
  ruby - "$1" "$2" <<'RUBY'
readme, status = ARGV.map { |path| File.read(path) }
[
  'Needlbar v0.3.15 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.15 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.15/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.15/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.15 release:',
  'from the v0.3.15 GitHub Release.',
  'The public v0.3.15 ZIP is the production artifact',
  'distribution is v0.3.15 above.',
  '### Claude quota from the Claude Code usage report (v0.3.15)'
].each { |fact| abort "v0.3.15 README missing #{fact.inspect}" unless readme.include?(fact) }
abort 'v0.3.15 README retains preparation wording' if readme.match?(/prepared v0\.3\.15|v0\.3\.15 prepared|v0\.3\.15 is prepared for public release|Prepared for the next release|This describes the next release/)
abort 'v0.3.15 README retains stale distribution' if readme.match?(/releases\/download\/v0\.3\.14\/|install the public v0\.3\.14 release|from the v0\.3\.14 GitHub Release|Needlbar v0\.3\.14 is publicly available|The public v0\.3\.14 ZIP|distribution is v0\.3\.14 above/)

record = status.match(/^## 2026-11-29 v0\.3\.15 public artifact verified\n(.*?)(?=^## |\z)/m)
abort 'v0.3.15 public record missing' unless record
evidence = record[1].gsub(/\s+/, ' ')
[
  'completed with both validate and publish SUCCESS at frozen release G `39b9728220a29ee090ac736145020ce6894542fd`',
  'Annotated tag object `0f11058747f986c6e92f1c7146bac279fe175a6b` peels exactly to G',
  'Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.15',
  'Release ID: `462712724`; published `2026-11-29T22:23:56Z`.',
  'The release has exactly two assets.',
  'Public ZIP asset ID: `810114328`; checksum sidecar asset ID: `810114327`.',
  'Public ZIP (7217835 bytes) SHA-256: `c41c23e05d7d3b12fe28b7968b959cb76574ef3d514db35b90d47ab798903e4a`.',
  'Public checksum sidecar (91 bytes) SHA-256: `4f59626f0a126816ec136fb53ef8cb256af6596c7e9450930c37ea1cd586f997`.',
  'independent tagged Release run `46197032735`',
  'Tagless run `46195337697` previously completed validation SUCCESS with publish SKIPPED',
  'Extracted host and widget report 0.3.15 / 18, with minimum macOS 14.0, and are arm64 executables.',
  'Strict deep Developer ID signature (`codesign --verify --deep --strict`), team `3BMF4LM6TM`, hardened runtime, stapled ticket, and Gatekeeper acceptance passed',
  'Gatekeeper assessed the source as Notarized Developer ID.',
  'smoke passed.',
  'Public verification does not establish native macOS 14, overnight/reset, authentication renewal or sustained unattended recovery acceptance.',
  'Homebrew: `taejunoh/homebrew-tap` commit `42b4786`',
  'Automatic Claude checks are off by default.'
].each { |fact| abort "v0.3.15 public record missing #{fact.inspect}" unless evidence.include?(fact) }
RUBY
}

test_v0315_public_release_contract() {
  local readme="$historical_v0315_readme" status="$ROOT/docs/STATUS.md"
  local decoy_readme="$temp_root/v0315-public-readme-decoy.md"
  local decoy_status="$temp_root/v0315-public-status-decoy.md"
  local output rc mutation

  v0315_public_release_contract_is_valid "$readme" "$status" || fail 'historical v0.3.15 public contract is invalid'
  # 0.3.15 is the sixth two-digit patch: besides stale v0.3.14 text, a v0.3.1
  # value that is only a prefix of the expected one must never satisfy it.
  for mutation in stale-availability stale-zip stale-sidecar stale-install-heading stale-install stale-production-zip stale-distribution \
    prepared prepared-heading prepared-copy prepared-positioning prepared-terms \
    prefix-availability prefix-zip prefix-sidecar prefix-install-heading prefix-install prefix-production-zip prefix-distribution prefix-heading; do
    ruby - "$readme" "$decoy_readme" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'stale-availability' then ['Needlbar v0.3.15 is publicly available', 'Needlbar v0.3.14 is publicly available']
when 'stale-zip' then ['download/v0.3.15/Needlbar-macos-arm64.zip)', 'download/v0.3.14/Needlbar-macos-arm64.zip)']
when 'stale-sidecar' then ['download/v0.3.15/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.14/Needlbar-macos-arm64.zip.sha256)']
when 'stale-install-heading' then ['To install the public v0.3.15 release:', 'To install the public v0.3.14 release:']
when 'stale-install' then ['from the v0.3.15 GitHub Release.', 'from the v0.3.14 GitHub Release.']
when 'stale-production-zip' then ['The public v0.3.15 ZIP', 'The public v0.3.14 ZIP']
when 'stale-distribution' then ['distribution is v0.3.15 above.', 'distribution is v0.3.14 above.']
when 'prepared' then ['v0.3.15 is publicly available', 'v0.3.15 is prepared for public release']
when 'prepared-heading' then ['### Claude quota from the Claude Code usage report (v0.3.15)', '### Claude quota from the Claude Code usage report (v0.3.15 prepared)']
when 'prepared-copy' then ['The v0.3.15 changes replace how', 'The prepared v0.3.15 changes replace how']
when 'prepared-positioning' then ['in one menu bar. Needlbar reads no Claude credentials', 'in one menu bar. Prepared for the next release: Needlbar reads no Claude credentials']
when 'prepared-terms' then ["### Claude Code and Anthropic's terms\n\n", "### Claude Code and Anthropic's terms\n\nThis describes the next release, prepared but not yet released.\n\n"]
when 'prefix-availability' then ['Needlbar v0.3.15 is publicly available', 'Needlbar v0.3.1 is publicly available']
when 'prefix-zip' then ['download/v0.3.15/Needlbar-macos-arm64.zip)', 'download/v0.3.1/Needlbar-macos-arm64.zip)']
when 'prefix-sidecar' then ['download/v0.3.15/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.1/Needlbar-macos-arm64.zip.sha256)']
when 'prefix-install-heading' then ['To install the public v0.3.15 release:', 'To install the public v0.3.1 release:']
when 'prefix-install' then ['from the v0.3.15 GitHub Release.', 'from the v0.3.1 GitHub Release.']
when 'prefix-production-zip' then ['The public v0.3.15 ZIP', 'The public v0.3.1 ZIP']
when 'prefix-distribution' then ['distribution is v0.3.15 above.', 'distribution is v0.3.1 above.']
when 'prefix-heading' then ['### Claude quota from the Claude Code usage report (v0.3.15)', '### Claude quota from the Claude Code usage report (v0.3.1)']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0315_public_release_contract_is_valid "$decoy_readme" "$status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.15 README'* ]] || fail "v0.3.15 $mutation README decoy was not rejected correctly"
  done

  # Each decoy rewrites the first occurrence, so these values must first
  # appear in the v0.3.15 record (keep them unique in STATUS).
  for mutation in zip-sha sidecar-sha tagged-run tagless-run tag-object prefix-release prefix-version; do
    ruby - "$status" "$decoy_status" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'zip-sha' then ['c41c23e05d7d3b12fe28b7968b959cb76574ef3d514db35b90d47ab798903e4a', '0' * 64]
when 'sidecar-sha' then ['4f59626f0a126816ec136fb53ef8cb256af6596c7e9450930c37ea1cd586f997', '0' * 64]
when 'tagged-run' then ['46197032735', '46197032735'.succ]
when 'tagless-run' then ['46195337697', '46195337697'.succ]
when 'tag-object' then ['0f11058747f986c6e92f1c7146bac279fe175a6b', '0' * 40]
when 'prefix-release' then ['releases/tag/v0.3.15', 'releases/tag/v0.3.1']
when 'prefix-version' then ['report 0.3.15 / 18,', 'report 0.3.1 / 18,']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0315_public_release_contract_is_valid "$readme" "$decoy_status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.15 public record missing'* ]] || fail "v0.3.15 incorrect $mutation decoy was not rejected correctly"
  done
}

test_v0315_public_release_contract

historical_v0314_readme="$temp_root/v0314-historical-public-readme.md"
ruby - "$historical_v0315_readme" "$historical_v0314_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'historical fixture: v0.3.15 section missing' unless document.sub!(/^### Claude quota from the Claude Code usage report \(v0\.3\.15\)\n.*?(?=^### |\z)/m, '')
{
  'Needlbar v0.3.15 is publicly available' => 'Needlbar v0.3.14 is publicly available',
  '[Download Needlbar v0.3.15 for Apple Silicon]' => '[Download Needlbar v0.3.14 for Apple Silicon]',
  'releases/download/v0.3.15/' => 'releases/download/v0.3.14/',
  'To install the public v0.3.15 release:' => 'To install the public v0.3.14 release:',
  'from the v0.3.15 GitHub Release.' => 'from the v0.3.14 GitHub Release.',
  'The public v0.3.15 ZIP' => 'The public v0.3.14 ZIP',
  'distribution is v0.3.15 above.' => 'distribution is v0.3.14 above.'
}.each do |from, to|
  abort "historical fixture: missing #{from.inspect}" unless document.include?(from)
  document = document.gsub(from, to)
end
# The v0.3.14 fixture must carry no v0.3.15 text.
abort 'historical fixture: v0.3.15 text remains' if document.include?('0.3.15')
File.write(destination, document)
RUBY

v0314_public_release_contract_is_valid() {
  ruby - "$1" "$2" <<'RUBY'
readme, status = ARGV.map { |path| File.read(path) }
[
  'Needlbar v0.3.14 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.14 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.14/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.14/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.14 release:',
  'from the v0.3.14 GitHub Release.',
  'The public v0.3.14 ZIP is the production artifact',
  'distribution is v0.3.14 above.',
  '### Claude Keychain selection and background prompts (v0.3.14)'
].each { |fact| abort "v0.3.14 README missing #{fact.inspect}" unless readme.include?(fact) }
abort 'v0.3.14 README retains preparation wording' if readme.match?(/prepared v0\.3\.14|v0\.3\.14 prepared|v0\.3\.14 is prepared for public release/)
abort 'v0.3.14 README retains stale distribution' if readme.match?(/releases\/download\/v0\.3\.13\/|install the public v0\.3\.13 release|from the v0\.3\.13 GitHub Release|Needlbar v0\.3\.13 is publicly available|The public v0\.3\.13 ZIP|distribution is v0\.3\.13 above/)

record = status.match(/^## 2026-11-02 v0\.3\.14 public artifact verified\n(.*?)(?=^## |\z)/m)
abort 'v0.3.14 public record missing' unless record
evidence = record[1].gsub(/\s+/, ' ')
[
  'completed with both validate and publish SUCCESS at frozen release G `59be993ef3240632887f9ed341519a1c6d036d59`',
  'Annotated tag object `776bcc4d6f616f75dbfd9dc30cb632e17af37785` peels exactly to G',
  'Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.14',
  'Release ID: `431636180`; published `2026-11-02T15:34:41Z`.',
  'The release has exactly two assets.',
  'Public ZIP asset ID: `702228999`; checksum sidecar asset ID: `702228993`.',
  'Public ZIP (7058759 bytes) SHA-256: `801f00ca5984be261ee0142b18c22a7e81d2b1f4bbab0794b4f5d91d888ec100`.',
  'Public checksum sidecar (91 bytes) SHA-256: `36d6b5550ddc69d589847b9f1577268b32e49dcffa2b88af00f52d562ca8d4ed`.',
  'independent tagged Release run `41080111388`',
  'succeeded on attempt 4.',
  'Attempts 1 to 3 were cancelled by the `macos-14` runner brownout.',
  'Tagless run `41077881862` previously completed validation SUCCESS with publish SKIPPED',
  'Extracted host and widget report 0.3.14 / 17, with minimum macOS 14.0, and are arm64 executables.',
  'Strict deep Developer ID signature (`codesign --verify --deep --strict`), team `3BMF4LM6TM`, hardened runtime, stapled ticket, and Gatekeeper acceptance passed',
  'Gatekeeper assessed the source as Notarized Developer ID.',
  'smoke passed.',
  'Public verification does not establish native macOS 14, overnight/reset, authentication renewal or sustained unattended recovery acceptance.',
  'Homebrew: `taejunoh/homebrew-tap` commit `4b0773d`',
  'Credential renewal is still not implemented.'
].each { |fact| abort "v0.3.14 public record missing #{fact.inspect}" unless evidence.include?(fact) }
RUBY
}

test_v0314_public_release_contract() {
  local readme="$historical_v0314_readme" status="$ROOT/docs/STATUS.md"
  local decoy_readme="$temp_root/v0314-public-readme-decoy.md"
  local decoy_status="$temp_root/v0314-public-status-decoy.md"
  local output rc mutation

  v0314_public_release_contract_is_valid "$readme" "$status" || fail 'historical v0.3.14 public contract is invalid'
  # 0.3.14 is the fifth two-digit patch: besides stale v0.3.13 text, a v0.3.1
  # value that is only a prefix of the expected one must never satisfy it.
  for mutation in stale-availability stale-zip stale-sidecar stale-install-heading stale-install stale-production-zip stale-distribution \
    prepared prepared-heading prepared-copy \
    prefix-availability prefix-zip prefix-sidecar prefix-install-heading prefix-install prefix-production-zip prefix-distribution prefix-heading; do
    ruby - "$readme" "$decoy_readme" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'stale-availability' then ['Needlbar v0.3.14 is publicly available', 'Needlbar v0.3.13 is publicly available']
when 'stale-zip' then ['download/v0.3.14/Needlbar-macos-arm64.zip)', 'download/v0.3.13/Needlbar-macos-arm64.zip)']
when 'stale-sidecar' then ['download/v0.3.14/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.13/Needlbar-macos-arm64.zip.sha256)']
when 'stale-install-heading' then ['To install the public v0.3.14 release:', 'To install the public v0.3.13 release:']
when 'stale-install' then ['from the v0.3.14 GitHub Release.', 'from the v0.3.13 GitHub Release.']
when 'stale-production-zip' then ['The public v0.3.14 ZIP', 'The public v0.3.13 ZIP']
when 'stale-distribution' then ['distribution is v0.3.14 above.', 'distribution is v0.3.13 above.']
when 'prepared' then ['v0.3.14 is publicly available', 'v0.3.14 is prepared for public release']
when 'prepared-heading' then ['### Claude Keychain selection and background prompts (v0.3.14)', '### Claude Keychain selection and background prompts (v0.3.14 prepared)']
when 'prepared-copy' then ['The v0.3.14 changes make the direct', 'The prepared v0.3.14 changes make the direct']
when 'prefix-availability' then ['Needlbar v0.3.14 is publicly available', 'Needlbar v0.3.1 is publicly available']
when 'prefix-zip' then ['download/v0.3.14/Needlbar-macos-arm64.zip)', 'download/v0.3.1/Needlbar-macos-arm64.zip)']
when 'prefix-sidecar' then ['download/v0.3.14/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.1/Needlbar-macos-arm64.zip.sha256)']
when 'prefix-install-heading' then ['To install the public v0.3.14 release:', 'To install the public v0.3.1 release:']
when 'prefix-install' then ['from the v0.3.14 GitHub Release.', 'from the v0.3.1 GitHub Release.']
when 'prefix-production-zip' then ['The public v0.3.14 ZIP', 'The public v0.3.1 ZIP']
when 'prefix-distribution' then ['distribution is v0.3.14 above.', 'distribution is v0.3.1 above.']
when 'prefix-heading' then ['### Claude Keychain selection and background prompts (v0.3.14)', '### Claude Keychain selection and background prompts (v0.3.1)']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0314_public_release_contract_is_valid "$decoy_readme" "$status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.14 README'* ]] || fail "v0.3.14 $mutation README decoy was not rejected correctly"
  done

  # Each decoy rewrites the first occurrence, so these values must first
  # appear in the v0.3.14 record (keep them unique in STATUS).
  for mutation in zip-sha sidecar-sha tagged-run tagless-run tag-object prefix-release prefix-version; do
    ruby - "$status" "$decoy_status" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'zip-sha' then ['801f00ca5984be261ee0142b18c22a7e81d2b1f4bbab0794b4f5d91d888ec100', '0' * 64]
when 'sidecar-sha' then ['36d6b5550ddc69d589847b9f1577268b32e49dcffa2b88af00f52d562ca8d4ed', '0' * 64]
when 'tagged-run' then ['41080111388', '41080111389']
when 'tagless-run' then ['41077881862', '41077881863']
when 'tag-object' then ['776bcc4d6f616f75dbfd9dc30cb632e17af37785', '0' * 40]
when 'prefix-release' then ['releases/tag/v0.3.14', 'releases/tag/v0.3.1']
when 'prefix-version' then ['report 0.3.14 / 17,', 'report 0.3.1 / 17,']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0314_public_release_contract_is_valid "$readme" "$decoy_status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.14 public record missing'* ]] || fail "v0.3.14 incorrect $mutation decoy was not rejected correctly"
  done
}

test_v0314_public_release_contract

historical_v0313_readme="$temp_root/v0313-historical-public-readme.md"
ruby - "$historical_v0314_readme" "$historical_v0313_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'historical fixture: v0.3.14 section missing' unless document.sub!(/^### Claude Keychain selection and background prompts \(v0\.3\.14\)\n.*?(?=^### |\z)/m, '')
{
  'Needlbar v0.3.14 is publicly available' => 'Needlbar v0.3.13 is publicly available',
  '[Download Needlbar v0.3.14 for Apple Silicon]' => '[Download Needlbar v0.3.13 for Apple Silicon]',
  'releases/download/v0.3.14/' => 'releases/download/v0.3.13/',
  'To install the public v0.3.14 release:' => 'To install the public v0.3.13 release:',
  'from the v0.3.14 GitHub Release.' => 'from the v0.3.13 GitHub Release.',
  'The public v0.3.14 ZIP' => 'The public v0.3.13 ZIP',
  'distribution is v0.3.14 above.' => 'distribution is v0.3.13 above.'
}.each do |from, to|
  abort "historical fixture: missing #{from.inspect}" unless document.include?(from)
  document = document.gsub(from, to)
end
# The v0.3.13 fixture must carry no v0.3.14 or v0.3.15 text.
abort 'historical fixture: v0.3.14 text remains' if document.include?('0.3.14')
abort 'historical fixture: v0.3.15 text remains' if document.include?('0.3.15')
File.write(destination, document)
RUBY

v0313_public_release_contract_is_valid() {
  ruby - "$1" "$2" <<'RUBY'
readme, status = ARGV.map { |path| File.read(path) }
[
  'Needlbar v0.3.13 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.13 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.13/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.13/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.13 release:',
  'from the v0.3.13 GitHub Release.',
  'The public v0.3.13 ZIP is the production artifact',
  'distribution is v0.3.13 above.',
  '### Claude failure diagnostics (v0.3.13)'
].each { |fact| abort "v0.3.13 README missing #{fact.inspect}" unless readme.include?(fact) }
abort 'v0.3.13 README retains preparation wording' if readme.match?(/prepared v0\.3\.13|v0\.3\.13 prepared|v0\.3\.13 is prepared for public release/)
abort 'v0.3.13 README retains stale distribution' if readme.match?(/releases\/download\/v0\.3\.12\/|install the public v0\.3\.12 release|from the v0\.3\.12 GitHub Release|Needlbar v0\.3\.12 is publicly available|The public v0\.3\.12 ZIP|distribution is v0\.3\.12 above/)

record = status.match(/^## 2026-10-29 v0\.3\.13 public artifact verified\n(.*?)(?=^## |\z)/m)
abort 'v0.3.13 public record missing' unless record
evidence = record[1].gsub(/\s+/, ' ')
[
  'completed with both validate and publish SUCCESS at frozen release G `9a2c7c4800ac6a650b36b460d9911da89f9c586f`',
  'Annotated tag object `01818639c0338c01344ca6e828a3cb1c62a862ac` peels exactly to G',
  'Only that tag was pushed.',
  'Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.13',
  'Release ID: `428493788`; published `2026-10-29T23:24:12Z`, not draft or prerelease.',
  'The release has exactly two assets.',
  'Public ZIP asset ID: `690239478`; checksum sidecar asset ID: `690239474`.',
  'Public ZIP (7058391 bytes) SHA-256: `848dea045d3f6772764c09c79440e0f026d7e347fbfe37df537b421024f0efa2`.',
  'Public checksum sidecar (91 bytes) SHA-256: `d456c7ce56b15025966a2608316df5f81d995d557538131dd9e83c7e15de577e`.',
  'independent tagged Release run `40961442547`',
  'Tagless run `40958747972` previously completed validation SUCCESS with publish SKIPPED',
  'both measured file hashes match the GitHub asset digests.',
  'The sidecar names `Needlbar-macos-arm64.zip` exactly.',
  'Extracted host and widget report 0.3.13 / 16;',
  'the host and widget are arm64 executables',
  'Strict deep Developer ID signature, team `3BMF4LM6TM`, hardened runtime, stapled ticket, and Gatekeeper acceptance passed',
  'Gatekeeper assessed the source as Notarized Developer ID.',
  'smoke passed.',
  'Public verification does not establish native macOS 14, overnight/reset, authentication renewal or sustained unattended recovery acceptance.',
  'Homebrew: `taejunoh/homebrew-tap` commit `8ebb2a9`'
].each { |fact| abort "v0.3.13 public record missing #{fact.inspect}" unless evidence.include?(fact) }
RUBY
}

test_v0313_public_release_contract() {
  local readme="$historical_v0313_readme" status="$ROOT/docs/STATUS.md"
  local decoy_readme="$temp_root/v0313-public-readme-decoy.md"
  local decoy_status="$temp_root/v0313-public-status-decoy.md"
  local output rc mutation

  v0313_public_release_contract_is_valid "$readme" "$status" || fail 'historical v0.3.13 public contract is invalid'
  # 0.3.13 is the fourth two-digit patch: besides stale v0.3.12 text, a v0.3.1
  # value that is only a prefix of the expected one must never satisfy it.
  for mutation in stale-availability stale-zip stale-sidecar stale-install-heading stale-install stale-production-zip stale-distribution \
    prepared prepared-heading prepared-copy \
    prefix-availability prefix-zip prefix-sidecar prefix-install-heading prefix-install prefix-production-zip prefix-distribution prefix-heading; do
    ruby - "$readme" "$decoy_readme" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'stale-availability' then ['Needlbar v0.3.13 is publicly available', 'Needlbar v0.3.12 is publicly available']
when 'stale-zip' then ['download/v0.3.13/Needlbar-macos-arm64.zip)', 'download/v0.3.12/Needlbar-macos-arm64.zip)']
when 'stale-sidecar' then ['download/v0.3.13/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.12/Needlbar-macos-arm64.zip.sha256)']
when 'stale-install-heading' then ['To install the public v0.3.13 release:', 'To install the public v0.3.12 release:']
when 'stale-install' then ['from the v0.3.13 GitHub Release.', 'from the v0.3.12 GitHub Release.']
when 'stale-production-zip' then ['The public v0.3.13 ZIP', 'The public v0.3.12 ZIP']
when 'stale-distribution' then ['distribution is v0.3.13 above.', 'distribution is v0.3.12 above.']
when 'prepared' then ['v0.3.13 is publicly available', 'v0.3.13 is prepared for public release']
when 'prepared-heading' then ['### Claude failure diagnostics (v0.3.13)', '### Claude failure diagnostics (v0.3.13 prepared)']
when 'prepared-copy' then ['The v0.3.13 changes add the error code', 'The prepared v0.3.13 changes add the error code']
when 'prefix-availability' then ['Needlbar v0.3.13 is publicly available', 'Needlbar v0.3.1 is publicly available']
when 'prefix-zip' then ['download/v0.3.13/Needlbar-macos-arm64.zip)', 'download/v0.3.1/Needlbar-macos-arm64.zip)']
when 'prefix-sidecar' then ['download/v0.3.13/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.1/Needlbar-macos-arm64.zip.sha256)']
when 'prefix-install-heading' then ['To install the public v0.3.13 release:', 'To install the public v0.3.1 release:']
when 'prefix-install' then ['from the v0.3.13 GitHub Release.', 'from the v0.3.1 GitHub Release.']
when 'prefix-production-zip' then ['The public v0.3.13 ZIP', 'The public v0.3.1 ZIP']
when 'prefix-distribution' then ['distribution is v0.3.13 above.', 'distribution is v0.3.1 above.']
when 'prefix-heading' then ['### Claude failure diagnostics (v0.3.13)', '### Claude failure diagnostics (v0.3.1)']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0313_public_release_contract_is_valid "$decoy_readme" "$status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.13 README'* ]] || fail "v0.3.13 $mutation README decoy was not rejected correctly"
  done

  # Each decoy rewrites the first occurrence, so these values must first
  # appear in the v0.3.13 record (keep them unique in STATUS).
  for mutation in zip-sha sidecar-sha tagged-run prefix-release prefix-version; do
    ruby - "$status" "$decoy_status" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'zip-sha' then ['848dea045d3f6772764c09c79440e0f026d7e347fbfe37df537b421024f0efa2', '0' * 64]
when 'sidecar-sha' then ['d456c7ce56b15025966a2608316df5f81d995d557538131dd9e83c7e15de577e', '0' * 64]
when 'tagged-run' then ['40961442547', '40961442548']
when 'prefix-release' then ['releases/tag/v0.3.13', 'releases/tag/v0.3.1']
when 'prefix-version' then ['report 0.3.13 / 16;', 'report 0.3.1 / 16;']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0313_public_release_contract_is_valid "$readme" "$decoy_status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.13 public record missing'* ]] || fail "v0.3.13 incorrect $mutation decoy was not rejected correctly"
  done
}

test_v0313_public_release_contract

v0312_public_release_contract_is_valid() {
  ruby - "$1" "$2" <<'RUBY'
readme, status = ARGV.map { |path| File.read(path) }
[
  'Needlbar v0.3.12 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.12 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.12/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.12/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.12 release:',
  'from the v0.3.12 GitHub Release.',
  'The public v0.3.12 ZIP is the production artifact',
  'distribution is v0.3.12 above.',
  '### Stale Claude Code status-line values hidden (v0.3.12)'
].each { |fact| abort "v0.3.12 README missing #{fact.inspect}" unless readme.include?(fact) }
abort 'v0.3.12 README retains preparation wording' if readme.match?(/prepared v0\.3\.12|v0\.3\.12 prepared|v0\.3\.12 is prepared for public release/)
abort 'v0.3.12 README retains stale distribution' if readme.match?(/releases\/download\/v0\.3\.11\/|install the public v0\.3\.11 release|from the v0\.3\.11 GitHub Release|Needlbar v0\.3\.11 is publicly available|The public v0\.3\.11 ZIP|distribution is v0\.3\.11 above/)

record = status.match(/^## 2026-10-23 v0\.3\.12 public artifact verified\n(.*?)(?=^## |\z)/m)
abort 'v0.3.12 public record missing' unless record
evidence = record[1].gsub(/\s+/, ' ')
[
  'Both validate and publish completed SUCCESS at frozen release G `dad7c344724119a7ddad5e74e1c9fc7defde5b8e`',
  'Annotated tag object `74638bb5866e9e6f68b02d591d33470e18ce1685` peels exactly to G',
  'Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.12',
  'Release ID: `422151283`; published `2026-10-23T17:57:23Z`, not draft or prerelease.',
  'Public ZIP asset ID: `669929400`; checksum sidecar asset ID: `669929399`.',
  'Public ZIP SHA-256: `f352a0622492357cde078f943d8d9ca720ade4b09538db61bee0d38af49abcba`.',
  'Public checksum sidecar SHA-256: `23425a4f0563815f2cb772e35f2a3010589804e13d91725a1ede7ca1537b165f`.',
  'distinct from the tagless validation ZIP SHA-256 `7e36e3fd08296eda359e49a28025ae305b7d01dee37d689dbbfa5785864b7852`.',
  'tagged Release run `39995392318`',
  'Tagless run `39964310968` previously completed validation SUCCESS with publish SKIPPED',
  'Both measured file hashes match the GitHub asset digests.',
  'The sidecar names `Needlbar-macos-arm64.zip` exactly.',
  'Extracted host and widget report 0.3.12 / 15;',
  'host, status-line helper, and widget are arm64',
  'Strict deep Developer ID signature, team `3BMF4LM6TM`, hardened runtime, stapled ticket, and Gatekeeper acceptance passed',
  'Gatekeeper assessed the source as Notarized Developer ID.',
  'The archive contains no acceptance or fixture payloads.',
  'smoke passed.',
  'this record does not claim installation.',
  'Candidate PR #33 exact-head CI `39884257374` passed at `292340e`, whose tree equals G\'s tree.',
  'Public verification does not establish native macOS 14, overnight/reset, authentication renewal or sustained unattended recovery acceptance.'
].each { |fact| abort "v0.3.12 public record missing #{fact.inspect}" unless evidence.include?(fact) }
RUBY
}

test_v0312_public_release_contract() {
  local readme="$historical_v0312_readme" status="$ROOT/docs/STATUS.md"
  local decoy_readme="$temp_root/v0312-public-readme-decoy.md"
  local decoy_status="$temp_root/v0312-public-status-decoy.md"
  local output rc mutation

  v0312_public_release_contract_is_valid "$readme" "$status" || fail 'historical v0.3.12 public contract is invalid'
  # 0.3.12 is the third two-digit patch: besides stale v0.3.11 text, a v0.3.1
  # value that is only a prefix of the expected one must never satisfy it.
  for mutation in stale-availability stale-zip stale-sidecar stale-install-heading stale-install stale-production-zip stale-distribution \
    prepared prepared-heading prepared-copy \
    prefix-availability prefix-zip prefix-sidecar prefix-install-heading prefix-install prefix-production-zip prefix-distribution prefix-heading; do
    ruby - "$readme" "$decoy_readme" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'stale-availability' then ['Needlbar v0.3.12 is publicly available', 'Needlbar v0.3.11 is publicly available']
when 'stale-zip' then ['download/v0.3.12/Needlbar-macos-arm64.zip)', 'download/v0.3.11/Needlbar-macos-arm64.zip)']
when 'stale-sidecar' then ['download/v0.3.12/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.11/Needlbar-macos-arm64.zip.sha256)']
when 'stale-install-heading' then ['To install the public v0.3.12 release:', 'To install the public v0.3.11 release:']
when 'stale-install' then ['from the v0.3.12 GitHub Release.', 'from the v0.3.11 GitHub Release.']
when 'stale-production-zip' then ['The public v0.3.12 ZIP', 'The public v0.3.11 ZIP']
when 'stale-distribution' then ['distribution is v0.3.12 above.', 'distribution is v0.3.11 above.']
when 'prepared' then ['v0.3.12 is publicly available', 'v0.3.12 is prepared for public release']
when 'prepared-heading' then ['### Stale Claude Code status-line values hidden (v0.3.12)', '### Stale Claude Code status-line values hidden (v0.3.12 prepared)']
when 'prepared-copy' then ['The v0.3.12 changes stop presenting', 'The prepared v0.3.12 changes stop presenting']
when 'prefix-availability' then ['Needlbar v0.3.12 is publicly available', 'Needlbar v0.3.1 is publicly available']
when 'prefix-zip' then ['download/v0.3.12/Needlbar-macos-arm64.zip)', 'download/v0.3.1/Needlbar-macos-arm64.zip)']
when 'prefix-sidecar' then ['download/v0.3.12/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.1/Needlbar-macos-arm64.zip.sha256)']
when 'prefix-install-heading' then ['To install the public v0.3.12 release:', 'To install the public v0.3.1 release:']
when 'prefix-install' then ['from the v0.3.12 GitHub Release.', 'from the v0.3.1 GitHub Release.']
when 'prefix-production-zip' then ['The public v0.3.12 ZIP', 'The public v0.3.1 ZIP']
when 'prefix-distribution' then ['distribution is v0.3.12 above.', 'distribution is v0.3.1 above.']
when 'prefix-heading' then ['### Stale Claude Code status-line values hidden (v0.3.12)', '### Stale Claude Code status-line values hidden (v0.3.1)']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0312_public_release_contract_is_valid "$decoy_readme" "$status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.12 README'* ]] || fail "v0.3.12 $mutation README decoy was not rejected correctly"
  done

  # Each decoy rewrites the first occurrence, so these values must first
  # appear in the v0.3.12 record (keep them unique in STATUS).
  for mutation in zip-sha sidecar-sha tagged-run prefix-release prefix-version; do
    ruby - "$status" "$decoy_status" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'zip-sha' then ['f352a0622492357cde078f943d8d9ca720ade4b09538db61bee0d38af49abcba', '0' * 64]
when 'sidecar-sha' then ['23425a4f0563815f2cb772e35f2a3010589804e13d91725a1ede7ca1537b165f', '0' * 64]
when 'tagged-run' then ['39995392318', '39995392319']
when 'prefix-release' then ['releases/tag/v0.3.12', 'releases/tag/v0.3.1']
when 'prefix-version' then ['report 0.3.12 / 15;', 'report 0.3.1 / 15;']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0312_public_release_contract_is_valid "$readme" "$decoy_status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.12 public record missing'* ]] || fail "v0.3.12 incorrect $mutation decoy was not rejected correctly"
  done
}

historical_v0312_readme="$temp_root/v0312-historical-public-readme.md"
ruby - "$historical_v0313_readme" "$historical_v0312_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'historical fixture: v0.3.13 diagnostics section missing' unless document.sub!(/^### Claude failure diagnostics \(v0\.3\.13\)\n.*?(?=^### |\z)/m, '')
{
  'Needlbar v0.3.13 is publicly available' => 'Needlbar v0.3.12 is publicly available',
  '[Download Needlbar v0.3.13 for Apple Silicon]' => '[Download Needlbar v0.3.12 for Apple Silicon]',
  'releases/download/v0.3.13/' => 'releases/download/v0.3.12/',
  'To install the public v0.3.13 release:' => 'To install the public v0.3.12 release:',
  'from the v0.3.13 GitHub Release.' => 'from the v0.3.12 GitHub Release.',
  'The public v0.3.13 ZIP' => 'The public v0.3.12 ZIP',
  'distribution is v0.3.13 above.' => 'distribution is v0.3.12 above.'
}.each do |from, to|
  abort "historical fixture: missing #{from.inspect}" unless document.include?(from)
  document = document.gsub(from, to)
end
# Older fixtures rewrite v0.3.1-era text; no two-digit v0.3.13, v0.3.14 or v0.3.15 text may reach them.
abort 'historical fixture: v0.3.13 text remains' if document.include?('0.3.13')
abort 'historical fixture: v0.3.14 text remains' if document.include?('0.3.14')
abort 'historical fixture: v0.3.15 text remains' if document.include?('0.3.15')
File.write(destination, document)
RUBY

test_v0312_public_release_contract

v0311_public_release_contract_is_valid() {
  ruby - "$1" "$2" <<'RUBY'
readme, status = ARGV.map { |path| File.read(path) }
[
  'Needlbar v0.3.11 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.11 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.11/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.11/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.11 release:',
  'from the v0.3.11 GitHub Release.',
  'The public v0.3.11 ZIP is the production artifact',
  'distribution is v0.3.11 above.',
  '### Expired Claude Code access explained (v0.3.11)'
].each { |fact| abort "v0.3.11 README missing #{fact.inspect}" unless readme.include?(fact) }
abort 'v0.3.11 README retains preparation wording' if readme.match?(/prepared v0\.3\.11|v0\.3\.11 prepared|v0\.3\.11 is prepared for public release/)
abort 'v0.3.11 README retains stale distribution' if readme.match?(/releases\/download\/v0\.3\.10\/|install the public v0\.3\.10 release|from the v0\.3\.10 GitHub Release|Needlbar v0\.3\.10 is publicly available|The public v0\.3\.10 ZIP|distribution is v0\.3\.10 above/)

record = status.match(/^## 2026-10-22 v0\.3\.11 public artifact verified\n(.*?)(?=^## |\z)/m)
abort 'v0.3.11 public record missing' unless record
evidence = record[1].gsub(/\s+/, ' ')
[
  'Both validate and publish completed SUCCESS at frozen release G `4c433627685aa8bfb94686a3105ac1eb2921a007`',
  'Annotated tag object `74983538abbaf904a51019349a57c5ea820b8d07` peels exactly to G',
  'Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.11',
  'Release ID: `421264023`; published `2026-10-22T22:28:00Z`, not draft or prerelease.',
  'Public ZIP asset ID: `667266534`; checksum sidecar asset ID: `667266532`.',
  'Public ZIP SHA-256: `1d4f2adb595a786a9ee916edcd36ca49eda5c5e439d57baf65f8f1e3eebb1e99`.',
  'Public checksum sidecar SHA-256: `a38a6b45d07634f1db4b0c36af66301a2f0020f1f31934f996986cfe01633f41`.',
  'distinct from the tagless validation ZIP SHA-256 `68cc13def602516e6cab2b781aa7c57658ad992e61f7cbc77ba7853d5df50f61`.',
  'tagged Release run `39848035065`',
  'Tagless run `39845486384` previously completed validation SUCCESS with publish SKIPPED',
  'Both measured file hashes match the GitHub asset digests.',
  'The sidecar names `Needlbar-macos-arm64.zip` exactly.',
  'Extracted host and widget report 0.3.11 / 14;',
  'host, status-line helper, and widget are arm64',
  'Strict deep Developer ID signature, team `3BMF4LM6TM`, hardened runtime, stapled ticket, and Gatekeeper acceptance passed',
  'smoke passed.',
  'this record does not claim installation.',
  'Public verification does not establish native macOS 14, overnight/reset, authentication renewal or sustained unattended recovery acceptance.'
].each { |fact| abort "v0.3.11 public record missing #{fact.inspect}" unless evidence.include?(fact) }
RUBY
}

test_v0311_public_release_contract() {
  local readme="$historical_v0311_readme" status="$ROOT/docs/STATUS.md"
  local decoy_readme="$temp_root/v0311-public-readme-decoy.md"
  local decoy_status="$temp_root/v0311-public-status-decoy.md"
  local output rc mutation

  v0311_public_release_contract_is_valid "$readme" "$status" || fail 'historical v0.3.11 public contract is invalid'
  # 0.3.11 is the second two-digit patch: besides stale v0.3.10 text, a v0.3.1
  # value that is only a prefix of the expected one must never satisfy it.
  for mutation in stale-availability stale-zip stale-sidecar stale-install-heading stale-install stale-production-zip stale-distribution \
    prepared prepared-heading prepared-copy \
    prefix-availability prefix-zip prefix-sidecar prefix-install-heading prefix-install prefix-production-zip prefix-distribution prefix-heading; do
    ruby - "$readme" "$decoy_readme" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'stale-availability' then ['Needlbar v0.3.11 is publicly available', 'Needlbar v0.3.10 is publicly available']
when 'stale-zip' then ['download/v0.3.11/Needlbar-macos-arm64.zip)', 'download/v0.3.10/Needlbar-macos-arm64.zip)']
when 'stale-sidecar' then ['download/v0.3.11/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.10/Needlbar-macos-arm64.zip.sha256)']
when 'stale-install-heading' then ['To install the public v0.3.11 release:', 'To install the public v0.3.10 release:']
when 'stale-install' then ['from the v0.3.11 GitHub Release.', 'from the v0.3.10 GitHub Release.']
when 'stale-production-zip' then ['The public v0.3.11 ZIP', 'The public v0.3.10 ZIP']
when 'stale-distribution' then ['distribution is v0.3.11 above.', 'distribution is v0.3.10 above.']
when 'prepared' then ['v0.3.11 is publicly available', 'v0.3.11 is prepared for public release']
when 'prepared-heading' then ['### Expired Claude Code access explained (v0.3.11)', '### Expired Claude Code access explained (v0.3.11 prepared)']
when 'prepared-copy' then ['The v0.3.11 changes explain', 'The prepared v0.3.11 changes explain']
when 'prefix-availability' then ['Needlbar v0.3.11 is publicly available', 'Needlbar v0.3.1 is publicly available']
when 'prefix-zip' then ['download/v0.3.11/Needlbar-macos-arm64.zip)', 'download/v0.3.1/Needlbar-macos-arm64.zip)']
when 'prefix-sidecar' then ['download/v0.3.11/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.1/Needlbar-macos-arm64.zip.sha256)']
when 'prefix-install-heading' then ['To install the public v0.3.11 release:', 'To install the public v0.3.1 release:']
when 'prefix-install' then ['from the v0.3.11 GitHub Release.', 'from the v0.3.1 GitHub Release.']
when 'prefix-production-zip' then ['The public v0.3.11 ZIP', 'The public v0.3.1 ZIP']
when 'prefix-distribution' then ['distribution is v0.3.11 above.', 'distribution is v0.3.1 above.']
when 'prefix-heading' then ['### Expired Claude Code access explained (v0.3.11)', '### Expired Claude Code access explained (v0.3.1)']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0311_public_release_contract_is_valid "$decoy_readme" "$status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.11 README'* ]] || fail "v0.3.11 $mutation README decoy was not rejected correctly"
  done

  # Each decoy rewrites the first occurrence, so these values must first
  # appear in the v0.3.11 record (keep them unique in STATUS).
  for mutation in zip-sha sidecar-sha tagged-run prefix-release prefix-version; do
    ruby - "$status" "$decoy_status" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'zip-sha' then ['1d4f2adb595a786a9ee916edcd36ca49eda5c5e439d57baf65f8f1e3eebb1e99', '0' * 64]
when 'sidecar-sha' then ['a38a6b45d07634f1db4b0c36af66301a2f0020f1f31934f996986cfe01633f41', '0' * 64]
when 'tagged-run' then ['39848035065', '39848035066']
when 'prefix-release' then ['releases/tag/v0.3.11', 'releases/tag/v0.3.1']
when 'prefix-version' then ['report 0.3.11 / 14;', 'report 0.3.1 / 14;']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0311_public_release_contract_is_valid "$readme" "$decoy_status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.11 public record missing'* ]] || fail "v0.3.11 incorrect $mutation decoy was not rejected correctly"
  done
}

historical_v0311_readme="$temp_root/v0311-historical-public-readme.md"
ruby - "$historical_v0312_readme" "$historical_v0311_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'historical fixture: v0.3.12 status-line section missing' unless document.sub!(/^### Stale Claude Code status-line values hidden \(v0\.3\.12\)\n.*?(?=^### |\z)/m, '')
{
  'Needlbar v0.3.12 is publicly available' => 'Needlbar v0.3.11 is publicly available',
  '[Download Needlbar v0.3.12 for Apple Silicon]' => '[Download Needlbar v0.3.11 for Apple Silicon]',
  'releases/download/v0.3.12/' => 'releases/download/v0.3.11/',
  'To install the public v0.3.12 release:' => 'To install the public v0.3.11 release:',
  'from the v0.3.12 GitHub Release.' => 'from the v0.3.11 GitHub Release.',
  'The public v0.3.12 ZIP' => 'The public v0.3.11 ZIP',
  'distribution is v0.3.12 above.' => 'distribution is v0.3.11 above.'
}.each do |from, to|
  abort "historical fixture: missing #{from.inspect}" unless document.include?(from)
  document = document.gsub(from, to)
end
# Older fixtures rewrite v0.3.1-era text; no two-digit v0.3.12, v0.3.13, v0.3.14 or v0.3.15 text may reach them.
abort 'historical fixture: v0.3.12 text remains' if document.include?('0.3.12')
abort 'historical fixture: v0.3.13 text remains' if document.include?('0.3.13')
abort 'historical fixture: v0.3.14 text remains' if document.include?('0.3.14')
abort 'historical fixture: v0.3.15 text remains' if document.include?('0.3.15')
File.write(destination, document)
RUBY

test_v0311_public_release_contract

v0310_public_release_contract_is_valid() {
  ruby - "$1" "$2" <<'RUBY'
readme, status = ARGV.map { |path| File.read(path) }
[
  'Needlbar v0.3.10 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.10 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.10/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.10/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.10 release:',
  'from the v0.3.10 GitHub Release.',
  'The public v0.3.10 ZIP is the production artifact',
  'distribution is v0.3.10 above.',
  '### Reliability fixes (v0.3.10)'
].each { |fact| abort "v0.3.10 README missing #{fact.inspect}" unless readme.include?(fact) }
abort 'v0.3.10 README retains preparation wording' if readme.match?(/prepared v0\.3\.10|v0\.3\.10 prepared|v0\.3\.10 is prepared for public release/)
abort 'v0.3.10 README retains stale distribution' if readme.match?(/releases\/download\/v0\.3\.9\/|install the public v0\.3\.9 release|from the v0\.3\.9 GitHub Release|Needlbar v0\.3\.9 is publicly available|The public v0\.3\.9 ZIP|distribution is v0\.3\.9 above/)

record = status.match(/^## 2026-10-21 v0\.3\.10 public artifact verified\n(.*?)(?=^## |\z)/m)
abort 'v0.3.10 public record missing' unless record
evidence = record[1].gsub(/\s+/, ' ')
[
  'Both validate and publish completed SUCCESS at frozen release G `9a41c1ef0265d987be001a63743e64548cce9319`',
  'Annotated tag object `5a1ed576396f6c0174fb5e03e6b7a8be231d38eb` peels exactly to G',
  'Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.10',
  'Release ID: `419970091`; published `2026-10-21T19:29:11Z`, not draft or prerelease.',
  'Public ZIP asset ID: `663566048`; checksum sidecar asset ID: `663566051`.',
  'Public ZIP SHA-256: `40e8a3727e7eed2c7194188a9402a6c846f9aeef7243d688e47ea3e4cca8ee47`.',
  'Public checksum sidecar SHA-256: `126e35d8900cb22e6536edd3ffe2fac57e821052ed5ee3970ee8f3e151f69214`.',
  'distinct from the tagless validation ZIP SHA-256 `687859344bb23bda7f3b54ceaf45b095b10a26d12a77dd7eae0cf0c8afac5615`.',
  'tagged Release run `39659662330`',
  'Tagless run `39632982690` previously completed validation SUCCESS with publish SKIPPED',
  'Both measured file hashes match the GitHub asset digests.',
  'The sidecar names `Needlbar-macos-arm64.zip` exactly.',
  'Extracted host and widget report 0.3.10 / 13;',
  'host, status-line helper, and widget are arm64',
  'Strict deep Developer ID signature, team `3BMF4LM6TM`, hardened runtime, stapled ticket, and Gatekeeper acceptance passed',
  'smoke passed.',
  'this record does not claim installation.',
  'Public verification does not establish native macOS 14, overnight/reset, authentication renewal or sustained unattended recovery acceptance.'
].each { |fact| abort "v0.3.10 public record missing #{fact.inspect}" unless evidence.include?(fact) }
RUBY
}

test_v0310_public_release_contract() {
  local readme="$historical_v0310_readme" status="$ROOT/docs/STATUS.md"
  local decoy_readme="$temp_root/v0310-public-readme-decoy.md"
  local decoy_status="$temp_root/v0310-public-status-decoy.md"
  local output rc mutation

  v0310_public_release_contract_is_valid "$readme" "$status" || fail 'historical v0.3.10 public contract is invalid'
  # 0.3.10 is the first two-digit patch: besides stale v0.3.9 text, a v0.3.1
  # value that is only a prefix of the expected one must never satisfy it.
  for mutation in stale-availability stale-zip stale-sidecar stale-install-heading stale-install stale-production-zip stale-distribution \
    prepared prepared-heading prepared-copy \
    prefix-availability prefix-zip prefix-sidecar prefix-install-heading prefix-install prefix-production-zip prefix-distribution prefix-heading; do
    ruby - "$readme" "$decoy_readme" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'stale-availability' then ['Needlbar v0.3.10 is publicly available', 'Needlbar v0.3.9 is publicly available']
when 'stale-zip' then ['download/v0.3.10/Needlbar-macos-arm64.zip)', 'download/v0.3.9/Needlbar-macos-arm64.zip)']
when 'stale-sidecar' then ['download/v0.3.10/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.9/Needlbar-macos-arm64.zip.sha256)']
when 'stale-install-heading' then ['To install the public v0.3.10 release:', 'To install the public v0.3.9 release:']
when 'stale-install' then ['from the v0.3.10 GitHub Release.', 'from the v0.3.9 GitHub Release.']
when 'stale-production-zip' then ['The public v0.3.10 ZIP', 'The public v0.3.9 ZIP']
when 'stale-distribution' then ['distribution is v0.3.10 above.', 'distribution is v0.3.9 above.']
when 'prepared' then ['v0.3.10 is publicly available', 'v0.3.10 is prepared for public release']
when 'prepared-heading' then ['### Reliability fixes (v0.3.10)', '### Reliability fixes (v0.3.10 prepared)']
when 'prepared-copy' then ['The v0.3.10 changes fix', 'The prepared v0.3.10 changes fix']
when 'prefix-availability' then ['Needlbar v0.3.10 is publicly available', 'Needlbar v0.3.1 is publicly available']
when 'prefix-zip' then ['download/v0.3.10/Needlbar-macos-arm64.zip)', 'download/v0.3.1/Needlbar-macos-arm64.zip)']
when 'prefix-sidecar' then ['download/v0.3.10/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.1/Needlbar-macos-arm64.zip.sha256)']
when 'prefix-install-heading' then ['To install the public v0.3.10 release:', 'To install the public v0.3.1 release:']
when 'prefix-install' then ['from the v0.3.10 GitHub Release.', 'from the v0.3.1 GitHub Release.']
when 'prefix-production-zip' then ['The public v0.3.10 ZIP', 'The public v0.3.1 ZIP']
when 'prefix-distribution' then ['distribution is v0.3.10 above.', 'distribution is v0.3.1 above.']
when 'prefix-heading' then ['### Reliability fixes (v0.3.10)', '### Reliability fixes (v0.3.1)']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0310_public_release_contract_is_valid "$decoy_readme" "$status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.10 README'* ]] || fail "v0.3.10 $mutation README decoy was not rejected correctly"
  done

  # Each decoy rewrites the first occurrence, so these values must first
  # appear in the v0.3.10 record (keep them unique in STATUS).
  for mutation in zip-sha sidecar-sha tagged-run prefix-release prefix-version; do
    ruby - "$status" "$decoy_status" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'zip-sha' then ['40e8a3727e7eed2c7194188a9402a6c846f9aeef7243d688e47ea3e4cca8ee47', '0' * 64]
when 'sidecar-sha' then ['126e35d8900cb22e6536edd3ffe2fac57e821052ed5ee3970ee8f3e151f69214', '0' * 64]
when 'tagged-run' then ['39659662330', '39659662331']
when 'prefix-release' then ['releases/tag/v0.3.10', 'releases/tag/v0.3.1']
when 'prefix-version' then ['report 0.3.10 / 13;', 'report 0.3.1 / 13;']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v0310_public_release_contract_is_valid "$readme" "$decoy_status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.10 public record missing'* ]] || fail "v0.3.10 incorrect $mutation decoy was not rejected correctly"
  done
}

historical_v0310_readme="$temp_root/v0310-historical-public-readme.md"
ruby - "$historical_v0311_readme" "$historical_v0310_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'historical fixture: v0.3.11 expired-access section missing' unless document.sub!(/^### Expired Claude Code access explained \(v0\.3\.11\)\n.*?(?=^### |\z)/m, '')
{
  'Needlbar v0.3.11 is publicly available' => 'Needlbar v0.3.10 is publicly available',
  '[Download Needlbar v0.3.11 for Apple Silicon]' => '[Download Needlbar v0.3.10 for Apple Silicon]',
  'releases/download/v0.3.11/' => 'releases/download/v0.3.10/',
  'To install the public v0.3.11 release:' => 'To install the public v0.3.10 release:',
  'from the v0.3.11 GitHub Release.' => 'from the v0.3.10 GitHub Release.',
  'The public v0.3.11 ZIP' => 'The public v0.3.10 ZIP',
  'distribution is v0.3.11 above.' => 'distribution is v0.3.10 above.'
}.each do |from, to|
  abort "historical fixture: missing #{from.inspect}" unless document.include?(from)
  document = document.gsub(from, to)
end
# Older fixtures rewrite v0.3.1-era text; no two-digit v0.3.11, v0.3.12, v0.3.13, v0.3.14 or v0.3.15 text may reach them.
abort 'historical fixture: v0.3.11 text remains' if document.include?('0.3.11')
abort 'historical fixture: v0.3.12 text remains' if document.include?('0.3.12')
abort 'historical fixture: v0.3.13 text remains' if document.include?('0.3.13')
abort 'historical fixture: v0.3.14 text remains' if document.include?('0.3.14')
abort 'historical fixture: v0.3.15 text remains' if document.include?('0.3.15')
File.write(destination, document)
RUBY

test_v0310_public_release_contract

v039_public_release_contract_is_valid() {
  ruby - "$1" "$2" <<'RUBY'
readme, status = ARGV.map { |path| File.read(path) }
[
  'Needlbar v0.3.9 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.9 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.9/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.9/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.9 release:',
  'from the v0.3.9 GitHub Release.',
  'The public v0.3.9 ZIP is the production artifact',
  'distribution is v0.3.9 above.'
].each { |fact| abort "v0.3.9 README missing #{fact.inspect}" unless readme.include?(fact) }
abort 'v0.3.9 README retains preparation wording' if readme.match?(/prepared v0\.3\.9|v0\.3\.9 prepared|v0\.3\.9 is prepared for public release/)
abort 'v0.3.9 README retains stale distribution' if readme.match?(/releases\/download\/v0\.3\.8\/|install the public v0\.3\.8|from the v0\.3\.8 GitHub Release|Needlbar v0\.3\.8 is publicly available|The public v0\.3\.8 ZIP|distribution is v0\.3\.8 above/)

record = status.match(/^## 2026-10-07 v0\.3\.9 public artifact verified\n(.*?)(?=^## |\z)/m)
abort 'v0.3.9 public record missing' unless record
evidence = record[1].gsub(/\s+/, ' ')
[
  'Both validate and publish completed SUCCESS at frozen release G `8eed3c5ffd1c554edf26498b91d3f806d10a9255`.',
  'Annotated tag object `53fbfbc43fdcb94d4c66486d16d7ba566343c120`',
  'Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.9',
  'Release ID: `406099202`; published `2026-10-07T19:38:12Z`, not draft or prerelease.',
  'Public ZIP asset ID: `619616780`; checksum sidecar asset ID: `619616774`.',
  'Public ZIP SHA-256: `fc0ce3a9bb7f01ba52b9054120b47539ea0a9176529767ed98b355f12b857047`.',
  'Public checksum sidecar SHA-256: `357f4fafb82cd3e5efacbcf16da2d28ee6c7112b8abe45ecfb6f15eccd130b9d`.',
  'tagged Release run `37673671189`',
  'Tagless run `37670706751` previously completed validation SUCCESS with publish SKIPPED.',
  'Both measured file hashes match the GitHub asset digests.',
  'The sidecar names `Needlbar-macos-arm64.zip` exactly.',
  'Extracted host and widget report 0.3.9 / 12;',
  'host, status-line helper, and widget are arm64.',
  'Strict deep Developer ID signature, team `3BMF4LM6TM`, hardened runtime, stapled ticket, and Gatekeeper acceptance passed.'
].each { |fact| abort "v0.3.9 public record missing #{fact.inspect}" unless evidence.include?(fact) }
RUBY
}

test_v039_public_release_contract() {
  local readme="$historical_v039_readme" status="$ROOT/docs/STATUS.md"
  local decoy_readme="$temp_root/v039-public-readme-decoy.md"
  local decoy_status="$temp_root/v039-public-status-decoy.md"
  local output rc mutation

  v039_public_release_contract_is_valid "$readme" "$status" || fail 'historical v0.3.9 public contract is invalid'
  for mutation in stale-availability stale-zip stale-sidecar stale-install-heading stale-install stale-production-zip stale-distribution prepared; do
    ruby - "$readme" "$decoy_readme" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'stale-availability' then ['Needlbar v0.3.9 is publicly available', 'Needlbar v0.3.8 is publicly available']
when 'stale-zip' then ['download/v0.3.9/Needlbar-macos-arm64.zip)', 'download/v0.3.8/Needlbar-macos-arm64.zip)']
when 'stale-sidecar' then ['download/v0.3.9/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.8/Needlbar-macos-arm64.zip.sha256)']
when 'stale-install-heading' then ['To install the public v0.3.9 release:', 'To install the public v0.3.8 release:']
when 'stale-install' then ['from the v0.3.9 GitHub Release.', 'from the v0.3.8 GitHub Release.']
when 'stale-production-zip' then ['The public v0.3.9 ZIP', 'The public v0.3.8 ZIP']
when 'stale-distribution' then ['distribution is v0.3.9 above.', 'distribution is v0.3.8 above.']
when 'prepared' then ['v0.3.9 is publicly available', 'v0.3.9 is prepared for public release']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v039_public_release_contract_is_valid "$decoy_readme" "$status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.9 README'* ]] || fail "v0.3.9 $mutation README decoy was not rejected correctly"
  done

  for mutation in zip-sha sidecar-sha tagged-run; do
    ruby - "$status" "$decoy_status" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'zip-sha' then ['fc0ce3a9bb7f01ba52b9054120b47539ea0a9176529767ed98b355f12b857047', '0' * 64]
when 'sidecar-sha' then ['357f4fafb82cd3e5efacbcf16da2d28ee6c7112b8abe45ecfb6f15eccd130b9d', '0' * 64]
when 'tagged-run' then ['37673671189', '37673671188']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v039_public_release_contract_is_valid "$readme" "$decoy_status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.9 public record missing'* ]] || fail "v0.3.9 incorrect $mutation decoy was not rejected correctly"
  done
}

historical_v039_readme="$temp_root/v039-historical-public-readme.md"
ruby - "$historical_v0310_readme" "$historical_v039_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'historical fixture: v0.3.10 reliability section missing' unless document.sub!(/^### Reliability fixes \(v0\.3\.10\)\n.*?(?=^### |\z)/m, '')
{
  'Needlbar v0.3.10 is publicly available' => 'Needlbar v0.3.9 is publicly available',
  '[Download Needlbar v0.3.10 for Apple Silicon]' => '[Download Needlbar v0.3.9 for Apple Silicon]',
  'releases/download/v0.3.10/' => 'releases/download/v0.3.9/',
  'To install the public v0.3.10 release:' => 'To install the public v0.3.9 release:',
  'from the v0.3.10 GitHub Release.' => 'from the v0.3.9 GitHub Release.',
  'The public v0.3.10 ZIP' => 'The public v0.3.9 ZIP',
  'distribution is v0.3.10 above.' => 'distribution is v0.3.9 above.'
}.each do |from, to|
  abort "historical fixture: missing #{from.inspect}" unless document.include?(from)
  document = document.gsub(from, to)
end
# Older fixtures rewrite v0.3.1-era text; no two-digit v0.3.10 or v0.3.11 text may reach them.
abort 'historical fixture: v0.3.10 text remains' if document.include?('0.3.10')
abort 'historical fixture: v0.3.11 text remains' if document.include?('0.3.11')
File.write(destination, document)
RUBY

test_v039_public_release_contract

v038_public_release_contract_is_valid() {
  ruby - "$1" "$2" <<'RUBY'
readme, status = ARGV.map { |path| File.read(path) }
[
  'Needlbar v0.3.8 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.8 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.8/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.8/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.8 release:',
  'from the v0.3.8 GitHub Release.',
  'distribution is v0.3.8 above.',
  '### Settings card spacing (v0.3.8)',
  'The v0.3.8 release gives provider, system information, and general',
  '24pt horizontal and 20pt vertical clearance through the shared',
  'Native macOS 14',
  'arm64 acceptance remains pending external evidence.'
].each { |fact| abort "v0.3.8 README missing #{fact.inspect}" unless readme.include?(fact) }
abort 'v0.3.8 README retains preparation wording' if readme.match?(/prepared v0\.3\.8|v0\.3\.8 is prepared for public release|remain at v0\.3\.7 until publication/)
abort 'v0.3.8 README retains stale distribution' if readme.match?(/releases\/download\/v0\.3\.7\/|install the public v0\.3\.7|from the v0\.3\.7 GitHub Release|Needlbar v0\.3\.7 is publicly available|distribution is v0\.3\.7 above/)
abort 'v0.3.8 README claims Claude authentication recovery' if readme.match?(/Claude.{0,80}(?:auth(?:entication)? recovery|reauthentication|automatic(?:ally)? renew)/i)

record = status.match(/^## 2026-10-05 v0\.3\.8 public artifact verified\n(.*?)(?=^## |\z)/m)
abort 'v0.3.8 public record missing' unless record
evidence = record[1].gsub(/\s+/, ' ')
[
  'Both validate and publish completed SUCCESS at frozen release G `be944ed2bf689925071959d2489a8a90ef33c746`.',
  'Annotated tag object `15fae729dc9c18e9e68b23025712cbfacb5e25e4`',
  'Public release: https://github.com/taejunoh/needlbar/releases/tag/v0.3.8',
  'Release ID: `404011606`',
  'Public ZIP asset ID: `613362571`; checksum sidecar asset ID: `613362574`.',
  'e2278209aaceeabe42cc8e21cdc4f8de24d6dadec1b8bfbdf5e08c50b7571102',
  '16ac71cff06b14cd058679ffc1c804d26a4da22e60c7e6b7e23b291c51892dbd',
  'tagged Release run `37354386798`',
  'Tagless run `37351518970` previously completed validation SUCCESS with publish SKIPPED.',
  'Both measured file hashes match the GitHub asset digests.',
  'The sidecar names `Needlbar-macos-arm64.zip` exactly.',
  'host, status-line helper, and widget are arm64.',
  'Strict deep Developer ID signature, team `3BMF4LM6TM`, hardened runtime, stapled ticket, and Gatekeeper acceptance passed.'
].each { |fact| abort "v0.3.8 public record missing #{fact.inspect}" unless evidence.include?(fact) }
RUBY
}

test_v038_public_release_contract() {
  local readme="$historical_v038_readme" status="$ROOT/docs/STATUS.md"
  local decoy_readme="$temp_root/v038-public-readme-decoy.md"
  local decoy_status="$temp_root/v038-public-status-decoy.md"
  local output rc mutation

  v038_public_release_contract_is_valid "$readme" "$status" || fail 'historical v0.3.8 public contract is invalid'
  for mutation in stale-zip stale-sidecar stale-install prepared; do
    ruby - "$readme" "$decoy_readme" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'stale-zip' then ['download/v0.3.8/Needlbar-macos-arm64.zip)', 'download/v0.3.7/Needlbar-macos-arm64.zip)']
when 'stale-sidecar' then ['download/v0.3.8/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.7/Needlbar-macos-arm64.zip.sha256)']
when 'stale-install' then ['from the v0.3.8 GitHub Release.', 'from the v0.3.7 GitHub Release.']
when 'prepared' then ['The v0.3.8 release gives', 'The prepared v0.3.8 release gives']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v038_public_release_contract_is_valid "$decoy_readme" "$status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.8 README'* ]] || fail "v0.3.8 $mutation README decoy was not rejected correctly"
  done

  ruby - "$status" "$decoy_status" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'public SHA missing' unless document.sub!('e2278209aaceeabe42cc8e21cdc4f8de24d6dadec1b8bfbdf5e08c50b7571102', '0' * 64)
File.write(destination, document)
RUBY
  set +e
  output="$(v038_public_release_contract_is_valid "$readme" "$decoy_status" 2>&1)"; rc=$?
  set -e
  [[ "$rc" -ne 0 && "$output" == *'v0.3.8 public record missing'* ]] || fail 'v0.3.8 incorrect public ZIP SHA decoy was not rejected correctly'

  ruby - "$status" "$decoy_status" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'sidecar SHA missing' unless document.sub!('16ac71cff06b14cd058679ffc1c804d26a4da22e60c7e6b7e23b291c51892dbd', '0' * 64)
File.write(destination, document)
RUBY
  set +e
  output="$(v038_public_release_contract_is_valid "$readme" "$decoy_status" 2>&1)"; rc=$?
  set -e
  [[ "$rc" -ne 0 && "$output" == *'v0.3.8 public record missing'* ]] || fail 'v0.3.8 incorrect checksum-sidecar SHA decoy was not rejected correctly'

  ruby - "$status" "$decoy_status" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'tagged run missing' unless document.sub!('37354386798', '37354386797')
File.write(destination, document)
RUBY
  set +e
  output="$(v038_public_release_contract_is_valid "$readme" "$decoy_status" 2>&1)"; rc=$?
  set -e
  [[ "$rc" -ne 0 && "$output" == *'v0.3.8 public record missing'* ]] || fail 'v0.3.8 incorrect tagged-run decoy was not rejected correctly'
}

historical_v038_readme="$temp_root/v038-historical-public-readme.md"
ruby - "$historical_v039_readme" "$historical_v038_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'historical fixture: v0.3.9 reliability section missing' unless document.sub!(/^### Claude refresh reliability \(v0\.3\.9\)\n.*?(?=^### |\z)/m, '')
{
  'Needlbar v0.3.9 is publicly available' => 'Needlbar v0.3.8 is publicly available',
  '[Download Needlbar v0.3.9 for Apple Silicon]' => '[Download Needlbar v0.3.8 for Apple Silicon]',
  'releases/download/v0.3.9/' => 'releases/download/v0.3.8/',
  'To install the public v0.3.9 release:' => 'To install the public v0.3.8 release:',
  'from the v0.3.9 GitHub Release.' => 'from the v0.3.8 GitHub Release.',
  'The public v0.3.9 ZIP' => 'The public v0.3.8 ZIP',
  'distribution is v0.3.9 above.' => 'distribution is v0.3.8 above.'
}.each do |from, to|
  abort "historical fixture: missing #{from.inspect}" unless document.include?(from)
  document = document.gsub(from, to)
end
File.write(destination, document)
RUBY

test_v038_public_release_contract

v037_release_metadata_contract_is_valid() {
  assert_plist_value "$1" CFBundleShortVersionString 0.3.7
  assert_plist_value "$1" CFBundleVersion 10
  assert_plist_value "$2" CFBundleShortVersionString 0.3.7
  assert_plist_value "$2" CFBundleVersion 10
  grep -Fx '          body_path: docs/releases/v0.3.7.md' "$3" >/dev/null ||
    fail 'v0.3.7 release workflow body_path must select v0.3.7 notes'
  [[ -f "$4" ]] || fail 'v0.3.7 release notes file is missing'
  ruby - "$4" <<'RUBY'
notes = File.read(ARGV.fetch(0))
[
  'Needlbar v0.3.7 adds read-only CPU, RAM, Disk, and Network information in Settings.',
  'CPU hardware and live utilization',
  'RAM Used, Available, Total, Compressed, Wired, Swap, and OS pressure',
  'root-volume capacity',
  'backing-device read/write I/O',
  'aggregate Network download/upload rates and reported interface names',
  'Dashboard-only, independently opted-in local and public IP display',
  'Provider authentication and quota refresh behavior are unchanged.',
  'No extra collector or timer is introduced.',
  'Native macOS 14 arm64 acceptance remains pending external evidence.'
].each do |fact|
  abort "v0.3.7 release notes are missing #{fact.inspect}" unless notes.include?(fact)
end
[
  'Native macOS 14 arm64 acceptance passed',
  'automatically renews Claude authentication',
  'per-interface Network rates',
  'physical SSD capacity'
].each do |claim|
  abort "v0.3.7 release notes contain forbidden claim #{claim.inspect}" if notes.include?(claim)
end
RUBY
}

test_v037_release_metadata_contract() {
  local current_host="$ROOT/Resources/Info.plist"
  local current_widget="$ROOT/WidgetExtension/NeedlbarWidgetExtension-Info.plist"
  local current_workflow="$ROOT/.github/workflows/release.yml"
  local host="$temp_root/v037-valid-host.plist"
  local widget="$temp_root/v037-valid-widget.plist"
  local workflow="$temp_root/v037-valid-workflow.yml"
  local notes="$ROOT/docs/releases/v0.3.7.md"
  local wrong_host="$temp_root/v037-wrong-host.plist"
  local wrong_widget="$temp_root/v037-wrong-widget.plist"
  local wrong_workflow="$temp_root/v037-wrong-workflow.yml"
  local missing_scope="$temp_root/v037-missing-scope.md"
  local output status

  cp "$current_host" "$host"
  cp "$current_widget" "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.7' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 10' "$host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.7' "$widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 10' "$widget"
  sed 's#body_path: .*#body_path: docs/releases/v0.3.7.md#' "$current_workflow" > "$workflow"
  v037_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$notes"

  cp "$host" "$wrong_host"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleShortVersionString 0.3.6' "$wrong_host"
  set +e
  output="$(v037_release_metadata_contract_is_valid "$wrong_host" "$widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleShortVersionString must be 0.3.7'* ]] ||
    fail 'wrong v0.3.7 host-version decoy was not rejected as expected'

  cp "$widget" "$wrong_widget"
  /usr/libexec/PlistBuddy -c 'Set :CFBundleVersion 9' "$wrong_widget"
  set +e
  output="$(v037_release_metadata_contract_is_valid "$host" "$wrong_widget" "$workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'CFBundleVersion must be 10'* ]] ||
    fail 'wrong v0.3.7 widget-build decoy was not rejected as expected'

  sed 's#docs/releases/v0\.3\.7\.md#docs/releases/v0.3.6.md#' "$workflow" > "$wrong_workflow"
  set +e
  output="$(v037_release_metadata_contract_is_valid "$host" "$widget" "$wrong_workflow" "$notes" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'body_path must select v0.3.7 notes'* ]] ||
    fail 'wrong v0.3.7 notes-path decoy was not rejected as expected'

  sed '/aggregate Network download\/upload rates and reported interface names/d' "$notes" > "$missing_scope"
  set +e
  output="$(v037_release_metadata_contract_is_valid "$host" "$widget" "$workflow" "$missing_scope" 2>&1)"
  status=$?
  set -e
  [[ "$status" -ne 0 && "$output" == *'aggregate Network download/upload rates and reported interface names'* ]] ||
    fail 'missing v0.3.7 scope decoy was not rejected as expected'
}

test_v037_release_metadata_contract

v037_public_release_contract_is_valid() {
  ruby - "$1" "$2" <<'RUBY'
readme, status = ARGV.map { |path| File.read(path) }
[
  'Needlbar v0.3.7 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.7 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.7/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.7/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.7 release:',
  'from the v0.3.7 GitHub Release.',
  '### SYSTEM Settings information (v0.3.7)',
  'Native macOS 14',
  'arm64 acceptance remains pending external evidence.'
].each { |fact| abort "v0.3.7 README missing #{fact.inspect}" unless readme.include?(fact) }
abort 'v0.3.7 README retains preparation wording' if readme.match?(/prepared v0\.3\.7|v0\.3\.7 is prepared for public release/)
abort 'v0.3.7 README retains stale distribution' if readme.match?(/releases\/download\/v0\.3\.6\/|install the public v0\.3\.6|from the v0\.3\.6 GitHub Release|Needlbar v0\.3\.6 is publicly available/)
record = status.match(/^## 2026-10-01 v0\.3\.7 public release\n(.*?)(?=^## |\z)/m)
abort 'v0.3.7 public record missing' unless record
[
  'Candidate commit: `b63ecabf150490d07b38ffa5d39daab12f01b94d`',
  'Public ZIP SHA-256: `0dfd3365181a60fe5fd428020105c6c21d69bf72e4b1ba5d1885ebbde4660537`',
  'https://github.com/taejunoh/needlbar/actions/runs/36850134338',
  'https://github.com/taejunoh/needlbar/actions/runs/36875103808',
  'Both validation runs succeeded at the exact candidate above.',
  'Native macOS 14 arm64 acceptance remains pending external evidence.'
].each { |fact| abort "v0.3.7 public record missing #{fact.inspect}" unless record[1].include?(fact) }
RUBY
}

test_v037_public_release_contract() {
  local readme="$historical_v037_readme" status="$ROOT/docs/STATUS.md"
  local decoy="$temp_root/v037-public-decoy.md" output rc mutation
  v037_public_release_contract_is_valid "$readme" "$status" || fail 'current v0.3.7 public contract invalid'
  for mutation in prepared stale-zip stale-sidecar stale-install; do
    ruby - "$readme" "$decoy" "$mutation" <<'RUBY'
source, destination, mutation = ARGV
document = File.read(source)
from, to = case mutation
when 'prepared' then ['v0.3.7 is publicly available', 'v0.3.7 is prepared for public release']
when 'stale-zip' then ['download/v0.3.7/Needlbar-macos-arm64.zip)', 'download/v0.3.6/Needlbar-macos-arm64.zip)']
when 'stale-sidecar' then ['download/v0.3.7/Needlbar-macos-arm64.zip.sha256)', 'download/v0.3.6/Needlbar-macos-arm64.zip.sha256)']
when 'stale-install' then ['from the v0.3.7 GitHub Release.', 'from the v0.3.6 GitHub Release.']
end
abort 'decoy source missing' unless document.sub!(from, to)
File.write(destination, document)
RUBY
    set +e
    output="$(v037_public_release_contract_is_valid "$decoy" "$status" 2>&1)"; rc=$?
    set -e
    [[ "$rc" -ne 0 && "$output" == *'v0.3.7 README missing'* ]] || fail "v0.3.7 $mutation decoy was not rejected correctly"
  done
  ruby - "$status" "$decoy" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'public SHA missing' unless document.sub!('0dfd3365181a60fe5fd428020105c6c21d69bf72e4b1ba5d1885ebbde4660537', '0' * 64)
File.write(destination, document)
RUBY
  set +e
  output="$(v037_public_release_contract_is_valid "$readme" "$decoy" 2>&1)"; rc=$?
  set -e
  [[ "$rc" -ne 0 && "$output" == *'Public ZIP SHA-256'* ]] || fail 'v0.3.7 wrong SHA decoy was not rejected correctly'
}

historical_v037_readme="$temp_root/v037-historical-public-readme.md"
ruby - "$historical_v038_readme" "$historical_v037_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
{
  'Needlbar v0.3.8 is publicly available' => 'Needlbar v0.3.7 is publicly available',
  '[Download Needlbar v0.3.8 for Apple Silicon]' => '[Download Needlbar v0.3.7 for Apple Silicon]',
  'releases/download/v0.3.8/' => 'releases/download/v0.3.7/',
  'To install the public v0.3.8 release:' => 'To install the public v0.3.7 release:',
  'from the v0.3.8 GitHub Release.' => 'from the v0.3.7 GitHub Release.',
  'distribution is v0.3.8 above.' => 'distribution is v0.3.7 above.'
}.each do |from, to|
  abort "historical fixture: missing #{from.inspect}" unless document.include?(from)
  document = document.gsub(from, to)
end
abort 'historical fixture: v0.3.8 spacing section missing' unless document.sub!(/^### Settings card spacing \(v0\.3\.8\)\n.*?(?=^### |\z)/m, '')
abort 'historical fixture: public ZIP reference missing' unless document.sub!('The public v0.3.8 ZIP', 'The public v0.3.7 ZIP')
File.write(destination, document)
RUBY

test_v037_public_release_contract

# Historical contracts consume an explicit v0.3.7 distribution fixture; they
# continue checking the original version-specific notes and STATUS records.
historical_v036_readme="$temp_root/v036-historical-public-readme.md"
ruby - "$historical_v037_readme" "$historical_v036_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
{
  'Needlbar v0.3.7 is publicly available' => 'Needlbar v0.3.6 is publicly available',
  '[Download Needlbar v0.3.7 for Apple Silicon]' => '[Download Needlbar v0.3.6 for Apple Silicon]',
  'releases/download/v0.3.7/' => 'releases/download/v0.3.6/',
  'To install the public v0.3.7 release:' => 'To install the public v0.3.6 release:',
  'from the v0.3.7 GitHub Release.' => 'from the v0.3.6 GitHub Release.'
}.each do |from, to|
  abort "historical fixture: missing #{from.inspect}" unless document.include?(from)
  document = document.gsub(from, to)
end
abort 'historical fixture: SYSTEM section missing' unless document.sub!(/^### SYSTEM Settings information \(v0\.3\.7\)\n.*?(?=^### |\z)/m, '')
File.write(destination, document)
RUBY

v035_historical_readme_contract_is_valid() {
  local readme_file="$1"

  ruby - "$readme_file" <<'RUBY'
readme = File.read(ARGV.fetch(0))
[
  'Needlbar v0.3.5 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.5 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.5/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.5/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.5 release:',
  'from the v0.3.5 GitHub Release.',
  'Claude quota failures retain a prior successful value as **Last known**',
  'v0.3.4 keeps the same Claude quota status and safe failure reason consistent',
  'Claude Settings includes an explicit, off-by-default connection to Claude',
  "five-hour and seven-day values as\n**Reported by Claude Code**",
  'Fable remains direct-only, keeps independent freshness',
  'background refresh or continuous freshness is not guaranteed'
].each do |fact|
  abort "historical v0.3.5 README is missing #{fact.inspect}" unless readme.include?(fact)
end
[
  'Needlbar v0.3.4 is publicly available for macOS 14 or later on Apple Silicon.',
  'Needlbar v0.3.6 is publicly available for macOS 14 or later on Apple Silicon.',
  'v0.3.5 is prepared for public release',
  'Needlbar v0.3.6 is prepared for public release',
  '8% five-hour usage',
  '3:44 PM',
  '2% Fable usage'
].each do |claim|
  abort "historical v0.3.5 README contains stale claim #{claim.inspect}" if readme.include?(claim)
end
RUBY
}

test_v035_historical_readme_contract() {
  local readme_file="$historical_v036_readme"
  local stale_readme="$temp_root/v035-stale-readme.md"
  local historical_readme="$temp_root/v035-historical-readme.md"
  local decoy_output decoy_status

  ruby - "$readme_file" "$historical_readme" <<'RUBY'
source, destination = ARGV
readme = File.read(source)
{
  'Needlbar v0.3.6 is publicly available for macOS 14 or later on Apple Silicon.' => 'Needlbar v0.3.5 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.6 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.6/Needlbar-macos-arm64.zip)' => '[Download Needlbar v0.3.5 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.5/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.6/Needlbar-macos-arm64.zip.sha256)' => '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.5/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.6 release:' => 'To install the public v0.3.5 release:',
  'from the v0.3.6 GitHub Release.' => 'from the v0.3.5 GitHub Release.'
}.each do |from, to|
  abort "fixture setup: missing #{from.inspect}" unless readme.sub!(from, to)
end
readme.sub!(/^### Compact Claude quota overview \(v0\.3\.6\)\n.*?(?=^### |\z)/m, '') or
  abort 'fixture setup: current compact Claude section missing'
File.write(destination, readme)
RUBY

  v035_historical_readme_contract_is_valid "$historical_readme" ||
    fail 'historical v0.3.5 README fixture was rejected'

  ruby - "$historical_readme" "$stale_readme" <<'RUBY'
source, destination = ARGV
readme = File.read(source)
readme << "\nNeedlbar v0.3.4 is publicly available for macOS 14 or later on Apple Silicon.\n"
File.write(destination, readme)
RUBY
  set +e
  decoy_output="$(v035_historical_readme_contract_is_valid "$stale_readme" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'stale v0.3.4 README claim decoy was accepted'
  [[ "$decoy_output" == *'contains stale claim'* ]] || fail 'stale v0.3.4 README claim decoy failed unexpectedly'
}

test_v035_historical_readme_contract

v036_public_readme_contract_is_valid() {
  local readme_file="$1"

  ruby - "$readme_file" <<'RUBY'
readme = File.read(ARGV.fetch(0))
[
  'Needlbar v0.3.6 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.6 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.6/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.6/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.6 release:',
  'from the v0.3.6 GitHub Release.',
  '### Compact Claude quota overview (v0.3.6)',
  'current remaining value when fresh',
  'explicit **Last known** label when the current quota is unavailable',
  "default-\ncollapsed **Quota details** disclosure",
  'Fable keeps its independent status',
  'Refresh and authentication behavior are unchanged.'
].each do |fact|
  abort "v0.3.6 README is missing #{fact.inspect}" unless readme.include?(fact)
end
[
  'Needlbar v0.3.5 is publicly available for macOS 14 or later on Apple Silicon.',
  'releases/download/v0.3.5/Needlbar-macos-arm64.zip',
  'v0.3.6 candidate',
  'v0.3.6 release candidate',
  'v0.3.6 is not publicly available'
].each do |claim|
  abort "v0.3.6 README contains stale claim #{claim.inspect}" if readme.include?(claim)
end
RUBY
}

test_v036_public_readme_contract() {
  local readme_file="$historical_v036_readme"
  local stale_readme="$temp_root/v036-stale-v035-readme.md"
  local candidate_readme="$temp_root/v036-candidate-readme.md"
  local decoy_output decoy_status

  v036_public_readme_contract_is_valid "$readme_file" ||
    fail 'current v0.3.6 public README contract is invalid'

  ruby - "$readme_file" "$stale_readme" "$candidate_readme" <<'RUBY'
source, stale_path, candidate_path = ARGV
readme = File.read(source)
File.write(stale_path, readme + "\nNeedlbar v0.3.5 is publicly available for macOS 14 or later on Apple Silicon.\n")
candidate = readme + "\nThis v0.3.6 candidate is not yet public.\n"
File.write(candidate_path, candidate)
RUBY

  set +e
  decoy_output="$(v036_public_readme_contract_is_valid "$stale_readme" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'stale v0.3.5 public README claim was accepted'
  [[ "$decoy_output" == *'contains stale claim'* ]] || fail 'stale v0.3.5 public README claim failed unexpectedly'

  set +e
  decoy_output="$(v036_public_readme_contract_is_valid "$candidate_readme" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'candidate-only v0.3.6 README was accepted as public'
  [[ "$decoy_output" == *'contains stale claim'* ]] || fail 'candidate v0.3.6 README decoy failed unexpectedly'
}

test_v036_public_readme_contract

v031_release_source_contract_is_valid() {
  local readme_file="$1"
  local status_file="$2"
  local release_notes_file="$3"

  ruby - "$readme_file" "$status_file" "$release_notes_file" <<'RUBY'
readme_path, status_path, notes_path = ARGV
abort 'v0.3.1 release notes are missing' unless File.file?(notes_path)

readme = File.read(readme_path)
status = File.read(status_path)
notes = File.read(notes_path)

v030_zip = '[Download Needlbar v0.3.0 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.0/Needlbar-macos-arm64.zip)'
v030_sidecar = '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.0/Needlbar-macos-arm64.zip.sha256)'
v031_zip = '[Download Needlbar v0.3.1 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.1/Needlbar-macos-arm64.zip)'
v031_sidecar = '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.1/Needlbar-macos-arm64.zip.sha256)'

[
  'Analytics summary/comparison readability updates',
  'expandable diagnostics',
  'observed timestamp bounds',
  'Rust/Swift bridge decoding corrections',
  'Native macOS 14 arm64 Widget Gallery/App Group and notification-permission acceptance remains pending external evidence.'
].each do |fact|
  abort "v0.3.1 release notes are missing #{fact.inspect}" unless notes.include?(fact)
end

public_record = status.match(/^## v0\.3\.1 Public Release Record — \d{4}-\d{2}-\d{2}\n(.*?)(?=^## |\z)/m)
if public_record
  evidence = public_record[1]
  {
    'Tag' => /^Tag: `v0\.3\.1`$/,
    'Candidate commit' => /^Candidate commit: `[0-9a-f]{40}`$/,
    'Public release URL' => /^Public release URL: `https:\/\/github\.com\/taejunoh\/needlbar\/releases\/tag\/v0\.3\.1`$/,
    'Public ZIP verification' => /^Public ZIP verification: passed$/,
    'Public checksum sidecar verification' => /^Public checksum sidecar verification: passed$/
  }.each do |field, pattern|
    abort "v0.3.1 public release record is missing #{field} evidence" unless evidence.match?(pattern)
  end
  abort 'v0.3.1 public README contains preparation wording' if readme.include?('v0.3.1 is prepared for public release')
  abort 'v0.3.1 public README is missing public availability statement' unless readme.include?('Needlbar v0.3.1 is publicly available for macOS 14 or later on Apple Silicon.')
  abort 'v0.3.1 public README is missing exact ZIP download link' unless readme.include?(v031_zip)
  abort 'v0.3.1 public README is missing exact checksum download link' unless readme.include?(v031_sidecar)
  abort 'v0.3.1 public README is missing v0.3.1 install wording' unless readme.include?('To install the public v0.3.1 release:')
  abort 'v0.3.1 public README retains v0.3.0 install wording' if readme.include?('To install the public v0.3.0 release:')
  abort 'v0.3.1 public README is missing v0.3.1 install source wording' unless readme.include?('from the v0.3.1 GitHub Release.')
  abort 'v0.3.1 public README retains v0.3.0 install source wording' if readme.include?('from the v0.3.0 GitHub Release.')
  abort 'v0.3.1 public README is missing public analytics heading' unless readme.include?('### Compact Analytics readability (v0.3.1)')
  abort 'v0.3.1 public README retains prepared analytics heading' if readme.include?('### Compact Analytics readability (v0.3.1 prepared for public release)')
  abort 'v0.3.1 public README retains v0.3.0 availability claim' if readme.include?('Needlbar v0.3.0 is publicly available for macOS 14 or later on Apple Silicon.')
  abort 'v0.3.1 public README retains v0.3.0 download links' if readme.include?(v030_zip) || readme.include?(v030_sidecar)
else
  abort 'v0.3.1 prepared README contains public availability claim' if readme.include?('Needlbar v0.3.1 is publicly available for macOS 14 or later on Apple Silicon.')
  abort 'v0.3.1 prepared README is missing prepared availability statement' unless readme.include?('Needlbar v0.3.1 is prepared for public release for macOS 14 or later on Apple Silicon.')
  abort 'v0.3.1 prepared README is missing current v0.3.0 ZIP download link' unless readme.include?(v030_zip)
  abort 'v0.3.1 prepared README is missing current v0.3.0 checksum download link' unless readme.include?(v030_sidecar)
  abort 'v0.3.1 prepared README is missing prepared analytics heading' unless readme.include?('### Compact Analytics readability (v0.3.1 prepared for public release)')
  abort 'v0.3.1 prepared README advertises a nonexistent v0.3.1 download' if readme.include?('/releases/download/v0.3.1/')
end
RUBY
}

test_v031_release_source_contract() {
  local readme_file="$historical_v036_readme"
  local status_file="$ROOT/docs/STATUS.md"
  local release_notes_file="$ROOT/.github/release-notes/v0.3.1.md"
  local historical_readme="$temp_root/v031-historical-public-readme.md"
  local prepared_readme="$temp_root/v031-prepared-readme.md"
  local prepared_status="$temp_root/v031-prepared-status.md"
  local public_readme="$temp_root/v031-public-readme.md"
  local public_status="$temp_root/v031-public-status.md"
  local prepared_with_public_claim="$temp_root/v031-prepared-with-public-claim.md"
  local public_with_prepared_claim="$temp_root/v031-public-with-prepared-claim.md"
  local public_with_stale_v030_link="$temp_root/v031-public-with-stale-v030-link.md"
  local public_with_stale_v030_install="$temp_root/v031-public-with-stale-v030-install.md"
  local decoy_output decoy_status

  ruby - "$readme_file" "$historical_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
replacements = {
  'Needlbar v0.3.6 is publicly available for macOS 14 or later on Apple Silicon.' => 'Needlbar v0.3.1 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.6 for Apple Silicon]' => '[Download Needlbar v0.3.1 for Apple Silicon]',
  'https://github.com/taejunoh/needlbar/releases/download/v0.3.6/Needlbar-macos-arm64.zip' => 'https://github.com/taejunoh/needlbar/releases/download/v0.3.1/Needlbar-macos-arm64.zip',
  'https://github.com/taejunoh/needlbar/releases/download/v0.3.6/Needlbar-macos-arm64.zip.sha256' => 'https://github.com/taejunoh/needlbar/releases/download/v0.3.1/Needlbar-macos-arm64.zip.sha256',
  'To install the public v0.3.6 release:' => 'To install the public v0.3.1 release:',
  'from the v0.3.6 GitHub Release.' => 'from the v0.3.1 GitHub Release.'
}
replacements.each { |from, to| abort "fixture setup: missing #{from.inspect}" unless document.sub!(from, to) }
anchor = 'The v0.3.1 refinement remains the historical compact-readability release'
insert = "Needlbar v0.3.1 is publicly available for macOS 14 or later on Apple Silicon.\n\nThe public v0.3.1 download is verified and is now the supported distribution.\n\n"
abort 'fixture setup: historical analytics anchor is missing' unless document.sub!(anchor, insert + anchor)
File.write(destination, document)
RUBY

  v031_release_source_contract_is_valid "$historical_readme" "$status_file" "$release_notes_file" ||
    fail 'synthetic historical v0.3.1 release-source fixture is invalid'

  ruby - "$historical_readme" "$status_file" "$prepared_readme" "$prepared_status" "$public_readme" "$public_status" <<'RUBY'
readme_path, status_path, prepared_readme_path, prepared_status_path, public_readme_path, public_status_path = ARGV
source_readme = File.read(readme_path)
source_status = File.read(status_path)
prepared = 'Needlbar v0.3.1 is prepared for public release for macOS 14 or later on Apple Silicon.'
public = 'Needlbar v0.3.1 is publicly available for macOS 14 or later on Apple Silicon.'
def replace_all(document, from, to, label)
  abort "fixture setup: #{label} missing" unless document.include?(from)
  document.gsub(from, to)
end

def replace_first(document, from, to, label)
  abort "fixture setup: #{label} missing" unless document.sub!(from, to)
  document
end

prepared_readme = source_readme.dup
if prepared_readme.include?(public)
  prepared_readme = replace_first(prepared_readme, public, 'Needlbar v0.3.0 is publicly available for macOS 14 or later on Apple Silicon.', 'public top availability statement')
  prepared_readme = replace_all(prepared_readme, public, prepared, 'public analytics availability statement')
  prepared_readme = replace_all(prepared_readme, '[Download Needlbar v0.3.1 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.1/Needlbar-macos-arm64.zip)', '[Download Needlbar v0.3.0 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.0/Needlbar-macos-arm64.zip)', 'v0.3.1 ZIP link')
  prepared_readme = replace_all(prepared_readme, '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.1/Needlbar-macos-arm64.zip.sha256)', '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.0/Needlbar-macos-arm64.zip.sha256)', 'v0.3.1 checksum link')
  prepared_readme = replace_all(prepared_readme, 'To install the public v0.3.1 release:', 'To install the public v0.3.0 release:', 'v0.3.1 install heading')
  prepared_readme = replace_all(prepared_readme, 'from the v0.3.1 GitHub Release.', 'from the v0.3.0 GitHub Release.', 'v0.3.1 install source')
  prepared_readme = replace_all(prepared_readme, 'The public v0.3.1 download is verified and is now the supported distribution.', 'It is not publicly available yet; the existing public v0.3.0 download and Homebrew Cask remain the supported distribution until fresh v0.3.1 public verification completes.', 'public distribution statement')
  prepared_readme = replace_all(prepared_readme, '### Compact Analytics readability (v0.3.1)', '### Compact Analytics readability (v0.3.1 prepared for public release)', 'public analytics heading')
elsif !prepared_readme.include?(prepared)
  abort 'fixture setup: v0.3.1 prepared/public availability statement missing'
end

public_readme = prepared_readme.dup
public_readme = replace_all(public_readme, prepared, public, 'prepared availability statement')
public_readme = replace_all(public_readme, '[Download Needlbar v0.3.0 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.0/Needlbar-macos-arm64.zip)', '[Download Needlbar v0.3.1 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.1/Needlbar-macos-arm64.zip)', 'v0.3.0 ZIP link')
public_readme = replace_all(public_readme, '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.0/Needlbar-macos-arm64.zip.sha256)', '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.1/Needlbar-macos-arm64.zip.sha256)', 'v0.3.0 checksum link')
public_readme = replace_all(public_readme, 'Needlbar v0.3.0 is publicly available for macOS 14 or later on Apple Silicon.', public, 'v0.3.0 availability statement')
public_readme = replace_all(public_readme, 'To install the public v0.3.0 release:', 'To install the public v0.3.1 release:', 'v0.3.0 install heading')
public_readme = replace_all(public_readme, 'from the v0.3.0 GitHub Release.', 'from the v0.3.1 GitHub Release.', 'v0.3.0 install source')
public_readme = replace_all(public_readme, 'It is not publicly available yet; the existing public v0.3.0 download and Homebrew Cask remain the supported distribution until fresh v0.3.1 public verification completes.', 'The public v0.3.1 download is verified and is now the supported distribution.', 'prepared distribution statement')
public_readme = replace_all(public_readme, '### Compact Analytics readability (v0.3.1 prepared for public release)', '### Compact Analytics readability (v0.3.1)', 'prepared analytics heading')

record_pattern = /^## v0\.3\.1 Public Release Record — \d{4}-\d{2}-\d{2}\n.*?(?=^## |\z)/m
prepared_status = source_status.dup
public_status = source_status.dup
if source_status.match?(record_pattern)
  prepared_status = public_status.sub(record_pattern, '')
else
  public_status << <<~MARKDOWN

    ## v0.3.1 Public Release Record — 2026-09-10

    Tag: `v0.3.1`
    Candidate commit: `32f6258f8b13db3d950c9bb74370a1b3da7c7290`
    Public release URL: `https://github.com/taejunoh/needlbar/releases/tag/v0.3.1`
    Public ZIP verification: passed
    Public checksum sidecar verification: passed
  MARKDOWN
end
File.write(prepared_readme_path, prepared_readme)
File.write(prepared_status_path, prepared_status)
File.write(public_readme_path, public_readme)
File.write(public_status_path, public_status)
RUBY

  v031_release_source_contract_is_valid "$prepared_readme" "$prepared_status" "$release_notes_file" ||
    fail 'prepared v0.3.1 fixture is unexpectedly invalid'
  v031_release_source_contract_is_valid "$public_readme" "$public_status" "$release_notes_file" ||
    fail 'public v0.3.1 fixture is unexpectedly invalid'

  ruby - "$prepared_readme" "$prepared_with_public_claim" <<'RUBY'
source, destination = ARGV
document = File.read(source)
prepared = 'Needlbar v0.3.1 is prepared for public release for macOS 14 or later on Apple Silicon.'
public = 'Needlbar v0.3.1 is publicly available for macOS 14 or later on Apple Silicon.'
abort 'fixture setup: v0.3.1 prepared availability statement missing' unless document.include?(prepared)
document = document.gsub(prepared, public)
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(v031_release_source_contract_is_valid "$prepared_with_public_claim" "$prepared_status" "$release_notes_file" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'prepared v0.3.1 public-claim decoy was accepted'
  [[ "$decoy_output" == *'prepared README contains public availability claim'* ]] || fail 'prepared v0.3.1 public-claim decoy failed unexpectedly'

  ruby - "$public_readme" "$public_with_prepared_claim" <<'RUBY'
source, destination = ARGV
document = File.read(source)
public = 'Needlbar v0.3.1 is publicly available for macOS 14 or later on Apple Silicon.'
prepared = 'Needlbar v0.3.1 is prepared for public release for macOS 14 or later on Apple Silicon.'
abort 'fixture setup: v0.3.1 public availability statement missing' unless document.include?(public)
document = document.gsub(public, prepared)
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(v031_release_source_contract_is_valid "$public_with_prepared_claim" "$public_status" "$release_notes_file" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'public v0.3.1 prepared-claim decoy was accepted'
  [[ "$decoy_output" == *'public README contains preparation wording'* ]] || fail 'public v0.3.1 prepared-claim decoy failed unexpectedly'

  ruby -e 'readme = File.read(ARGV.fetch(0)); readme << "\n[Download Needlbar v0.3.0 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.0/Needlbar-macos-arm64.zip)\n"; File.write(ARGV.fetch(1), readme)' "$public_readme" "$public_with_stale_v030_link"
  set +e
  decoy_output="$(v031_release_source_contract_is_valid "$public_with_stale_v030_link" "$public_status" "$release_notes_file" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'public v0.3.1 stale v0.3.0 link decoy was accepted'
  [[ "$decoy_output" == *'retains v0.3.0 download links'* ]] || fail 'public v0.3.1 stale v0.3.0 link decoy failed unexpectedly'

  ruby -e 'readme = File.read(ARGV.fetch(0)); readme << "\nTo install the public v0.3.0 release:\nfrom the v0.3.0 GitHub Release.\n"; File.write(ARGV.fetch(1), readme)' "$public_readme" "$public_with_stale_v030_install"
  set +e
  decoy_output="$(v031_release_source_contract_is_valid "$public_with_stale_v030_install" "$public_status" "$release_notes_file" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'public v0.3.1 stale v0.3.0 install decoy was accepted'
  [[ "$decoy_output" == *'retains v0.3.0 install wording'* || "$decoy_output" == *'retains v0.3.0 install source wording'* ]] || fail 'public v0.3.1 stale v0.3.0 install decoy failed unexpectedly'
}

test_v031_release_source_contract

v032_release_source_contract_is_valid() {
  local readme_file="$1"
  local status_file="$2"
  local release_notes_file="$3"

  ruby - "$readme_file" "$status_file" "$release_notes_file" <<'RUBY'
readme_path, status_path, notes_path = ARGV
abort 'v0.3.2 release notes are missing' unless File.file?(notes_path)

readme = File.read(readme_path)
status = File.read(status_path)
notes = File.read(notes_path)

v032_zip = '[Download Needlbar v0.3.2 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.2/Needlbar-macos-arm64.zip)'
v032_sidecar = '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.2/Needlbar-macos-arm64.zip.sha256)'
readme_text = readme.gsub(/\s+/, ' ')

[
  'reuses a valid existing Claude login and skips browser login',
  'permission-only verification',
  'Authentication errors may start the provider-owned CLI login, while network errors stop safely without login',
  'Settings explains upfront that the existing sign-in is checked first and macOS may request access',
  'The first macOS permission grant remains controlled by macOS and is not claimed gone or avoidable.'
].each do |fact|
  abort "v0.3.2 release notes are missing #{fact.inspect}" unless notes.include?(fact)
end

abort 'v0.3.2 README contains preparation wording' if readme.include?('v0.3.2 is prepared for public release')
abort 'v0.3.2 README is missing public availability statement' unless readme.include?('Needlbar v0.3.2 is publicly available for macOS 14 or later on Apple Silicon.')
abort 'v0.3.2 README is missing exact ZIP download link' unless readme.include?(v032_zip)
abort 'v0.3.2 README is missing exact checksum download link' unless readme.include?(v032_sidecar)
abort 'v0.3.2 README is missing install heading' unless readme.include?('To install the public v0.3.2 release:')
abort 'v0.3.2 README is missing install source wording' unless readme.include?('from the v0.3.2 GitHub Release.')
abort 'v0.3.2 README retains v0.3.1 public availability claim' if readme.include?('Needlbar v0.3.1 is publicly available for macOS 14 or later on Apple Silicon.')
abort 'README is missing Claude passive recovery limitation' unless readme_text.include?('Needlbar does not launch routine Claude login from this recovery flow.')

public_record = status.match(/^## v0\.3\.2 Public Release Record — \d{4}-\d{2}-\d{2}\n(.*?)(?=^## |\z)/m)
abort 'v0.3.2 STATUS is missing public release record' unless public_record
evidence = public_record[1]
evidence_text = evidence.gsub(/\s+/, ' ')
{
  'Tag' => /^Tag: `v0\.3\.2`$/,
  'Candidate commit' => /^Candidate commit: `[0-9a-f]{40}`$/,
  'Public release URL' => /^Public release URL: <https:\/\/github\.com\/taejunoh\/needlbar\/releases\/tag\/v0\.3\.2>$/,
  'Public ZIP SHA-256' => /^Public ZIP SHA-256: `[0-9a-f]{64}`$/,
  'tagless/publication evidence' => /Protected tagless validation .* and tag-triggered publication .* succeeded at the exact candidate above\./
}.each do |field, pattern|
  value = field == 'tagless/publication evidence' ? evidence_text : evidence
  abort "v0.3.2 public release record is missing #{field} evidence" unless value.match?(pattern)
end
RUBY
}

test_v032_release_source_contract() {
  local readme_file="$historical_v036_readme"
  local status_file="$ROOT/docs/STATUS.md"
  local release_notes_file="$ROOT/.github/release-notes/v0.3.2.md"
  local historical_readme="$temp_root/v032-historical-public-readme.md"
  local stale_public_readme="$temp_root/v032-stale-v031-public-readme.md"
  local prepared_readme="$temp_root/v032-prepared-readme.md"
  local validation_readme="$readme_file"
  local decoy_output decoy_status

  ruby - "$readme_file" "$historical_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
replacements = {
  'Needlbar v0.3.6 is publicly available for macOS 14 or later on Apple Silicon.' => 'Needlbar v0.3.2 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.6 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.6/Needlbar-macos-arm64.zip)' => '[Download Needlbar v0.3.2 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.2/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.6/Needlbar-macos-arm64.zip.sha256)' => '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.2/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.6 release:' => 'To install the public v0.3.2 release:',
  'from the v0.3.6 GitHub Release.' => 'from the v0.3.2 GitHub Release.'
}
replacements.each do |from, to|
  abort "fixture setup: missing #{from.inspect}" unless document.include?(from)
  document = document.gsub(from, to)
end
File.write(destination, document)
RUBY
  validation_readme="$historical_readme"

  v032_release_source_contract_is_valid "$validation_readme" "$status_file" "$release_notes_file" ||
    fail 'live v0.3.2 release-source contract is invalid'

  ruby - "$validation_readme" "$stale_public_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
document << "\nNeedlbar v0.3.1 is publicly available for macOS 14 or later on Apple Silicon.\n"
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(v032_release_source_contract_is_valid "$stale_public_readme" "$status_file" "$release_notes_file" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'v0.3.2 stale v0.3.1 public-claim decoy was accepted'
  [[ "$decoy_output" == *'retains v0.3.1 public availability claim'* ]] || fail 'v0.3.2 stale v0.3.1 public-claim decoy failed unexpectedly'

  ruby - "$validation_readme" "$prepared_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
public = 'Needlbar v0.3.2 is publicly available for macOS 14 or later on Apple Silicon.'
prepared = 'Needlbar v0.3.2 is prepared for public release for macOS 14 or later on Apple Silicon.'
abort 'fixture setup: v0.3.2 public availability statement is missing' unless document.sub!(public, prepared)
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(v032_release_source_contract_is_valid "$prepared_readme" "$status_file" "$release_notes_file" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'v0.3.2 prepared-claim decoy was accepted'
  [[ "$decoy_output" == *'contains preparation wording'* ]] || fail 'v0.3.2 prepared-claim decoy failed unexpectedly'
}

test_v032_release_source_contract

v033_release_source_contract_is_valid() {
  local readme_file="$1"
  local status_file="$2"
  local release_notes_file="$3"

  ruby - "$readme_file" "$status_file" "$release_notes_file" <<'RUBY'
readme_path, status_path, notes_path = ARGV
abort 'v0.3.3 release notes are missing' unless File.file?(notes_path)

readme = File.read(readme_path)
status = File.read(status_path)
notes = File.read(notes_path)

v033_zip = '[Download Needlbar v0.3.3 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.3/Needlbar-macos-arm64.zip)'
v033_sidecar = '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.3/Needlbar-macos-arm64.zip.sha256)'
readme_text = readme.gsub(/\s+/, ' ')

abort 'v0.3.3 README contains preparation wording' if readme.include?('v0.3.3 is prepared for public release')
abort 'v0.3.3 README is missing public availability statement' unless readme.include?('Needlbar v0.3.3 is publicly available for macOS 14 or later on Apple Silicon.')
abort 'v0.3.3 README is missing exact ZIP download link' unless readme.include?(v033_zip)
abort 'v0.3.3 README is missing exact checksum download link' unless readme.include?(v033_sidecar)
abort 'v0.3.3 README is missing install heading' unless readme.include?('To install the public v0.3.3 release:')
abort 'v0.3.3 README is missing install source wording' unless readme.include?('from the v0.3.3 GitHub Release.')
abort 'v0.3.3 README retains v0.3.2 public availability claim' if readme.include?('Needlbar v0.3.2 is publicly available for macOS 14 or later on Apple Silicon.')
abort 'README is missing Claude passive recovery limitation' unless readme_text.include?('Needlbar does not launch routine Claude login from this recovery flow.')

[
  'last-known quota',
  'actual successful observation time',
  'typed, allowlisted safe reasons',
  'View Claude usage',
  'automatic authentication renewal',
  'Claude API and OpenAI API billing links',
  'isolated Claude API balance feasibility tooling',
  'not production balance integration'
].each do |fact|
  abort "v0.3.3 release notes are missing #{fact.inspect}" unless notes.include?(fact)
end

public_record = status.match(/^## v0\.3\.3 Public Release Record — \d{4}-\d{2}-\d{2}\n(.*?)(?=^## |\z)/m)
abort 'v0.3.3 STATUS is missing public release record' unless public_record
evidence = public_record[1]
evidence_text = evidence.gsub(/\s+/, ' ')
{
  'Tag' => /^Tag: `v0\.3\.3`$/,
  'Candidate commit' => /^Candidate commit: `[0-9a-f]{40}`$/,
  'Public release URL' => /^Public release URL: <https:\/\/github\.com\/taejunoh\/needlbar\/releases\/tag\/v0\.3\.3>$/,
  'Public ZIP SHA-256' => /^Public ZIP SHA-256: `[0-9a-f]{64}`$/,
  'tagless/publication evidence' => /Protected tagless validation .* and tag-triggered publication .* succeeded at the exact candidate above\./
}.each do |field, pattern|
  value = field == 'tagless/publication evidence' ? evidence_text : evidence
  abort "v0.3.3 public release record is missing #{field} evidence" unless value.match?(pattern)
end
RUBY
}

test_v033_release_source_contract() {
  local readme_file="$historical_v036_readme"
  local historical_readme="$temp_root/v033-historical-public-readme.md"
  local status_file="$ROOT/docs/STATUS.md"
  local release_notes_file="$ROOT/.github/release-notes/v0.3.3.md"

  ruby - "$readme_file" "$historical_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
replacements = {
  'Needlbar v0.3.6 is publicly available for macOS 14 or later on Apple Silicon.' => 'Needlbar v0.3.3 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.6 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.6/Needlbar-macos-arm64.zip)' => '[Download Needlbar v0.3.3 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.3/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.6/Needlbar-macos-arm64.zip.sha256)' => '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.3/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.6 release:' => 'To install the public v0.3.3 release:',
  'from the v0.3.6 GitHub Release.' => 'from the v0.3.3 GitHub Release.'
}
replacements.each { |from, to| abort "fixture setup: missing #{from.inspect}" unless document.sub!(from, to) }
File.write(destination, document)
RUBY

  v033_release_source_contract_is_valid "$historical_readme" "$status_file" "$release_notes_file" ||
    fail 'live v0.3.3 release-source contract is invalid'
}

test_v033_release_source_contract

v036_public_release_source_contract_is_valid() {
  local readme_file="$1"
  local status_file="$2"
  local release_notes_file="$3"

  ruby - "$readme_file" "$status_file" "$release_notes_file" <<'RUBY'
readme_path, status_path, notes_path = ARGV
abort 'v0.3.6 release notes are missing' unless File.file?(notes_path)

readme = File.read(readme_path)
status = File.read(status_path)
notes = File.read(notes_path)
readme_text = readme.gsub(/\s+/, ' ')

[
  'Needlbar v0.3.6 is publicly available for macOS 14 or later on Apple Silicon.',
  '[Download Needlbar v0.3.6 for Apple Silicon](https://github.com/taejunoh/needlbar/releases/download/v0.3.6/Needlbar-macos-arm64.zip)',
  '[Download the SHA-256 checksum](https://github.com/taejunoh/needlbar/releases/download/v0.3.6/Needlbar-macos-arm64.zip.sha256)',
  'To install the public v0.3.6 release:',
  'from the v0.3.6 GitHub Release.',
  '### Compact Claude quota overview (v0.3.6)',
  'Refresh and authentication behavior are unchanged.'
].each do |fact|
  abort "v0.3.6 README is missing #{fact.inspect}" unless readme.include?(fact)
end
[
  'Needlbar v0.3.6 is prepared for public release',
  'Needlbar v0.3.6 release candidate',
  'Needlbar v0.3.5 is publicly available for macOS 14 or later on Apple Silicon.',
  'releases/download/v0.3.5/Needlbar-macos-arm64.zip'
].each do |claim|
  abort "v0.3.6 README contains stale claim #{claim.inspect}" if readme.include?(claim)
end
abort 'v0.3.6 README is missing pending native macOS 14 acceptance' unless readme_text.include?('Native acceptance remains an external maintainer gate')

[
  'Needlbar v0.3.6 presents Claude quota more compactly in the Overview.',
  'retained percentage labeled **Last known**',
  'default-collapsed **Quota details** disclosure',
  "Fable's separate observation time",
  'Fable keeps its independent status',
  'Quota refresh, authentication, and provider selection behavior are unchanged.'
].each do |fact|
  abort "v0.3.6 release notes are missing #{fact.inspect}" unless notes.include?(fact)
end

public_record = status.match(/^## 2026-09-29 v0\.3\.6 public release\n(.*?)(?=^## |\z)/m)
abort 'v0.3.6 STATUS is missing public release record' unless public_record
evidence = public_record[1]
evidence_text = evidence.gsub(/\s+/, ' ')
{
  'Tag' => /^Tag: `v0\.3\.6`$/,
  'Candidate commit' => /^Candidate commit: `53db9d628ef12636e277d03b97e7652831032c3c`$/,
  'Public release URL' => /^Public release URL: <https:\/\/github\.com\/taejunoh\/needlbar\/releases\/tag\/v0\.3\.6>$/,
  'Public ZIP SHA-256' => /^Public ZIP SHA-256: `e9fa5255918043622e0e4f386a0cceda9a4eb523bf10ac3b6b6f7120a949df79`$/,
  'Tagless validation run' => /^Tagless validation run: \[36633733896\]\(https:\/\/github\.com\/taejunoh\/needlbar\/actions\/runs\/36633733896\)$/,
  'Tag-triggered validation/publication run' => /^Tag-triggered validation\/publication run: \[36636138147\]\(https:\/\/github\.com\/taejunoh\/needlbar\/actions\/runs\/36636138147\)$/,
  'Homebrew tap commit' => /^Homebrew tap commit: `39048d4179cbc57427ba30aa349e7e98d4befdb8`$/
}.each do |field, pattern|
  abort "v0.3.6 public release record is missing #{field} evidence" unless evidence.match?(pattern)
end
abort 'v0.3.6 STATUS is missing successful exact-candidate run evidence' unless evidence_text.include?('Both validation runs succeeded at the exact candidate above.')
abort 'v0.3.6 STATUS is missing pending native macOS 14 acceptance' unless evidence_text.include?('Native macOS 14 Gallery, entitlement, and notification-permission acceptance remain pending')
abort 'v0.3.6 STATUS is missing public install verification' unless evidence_text.include?('matched the fresh public ZIP payload')
abort 'v0.3.6 STATUS claims unverified public fixture exclusion' if evidence_text.include?('public fixture-exclusion checks passed')
RUBY
}

test_v036_public_release_source_contract() {
  local readme_file="$historical_v036_readme"
  local status_file="$ROOT/docs/STATUS.md"
  local release_notes_file="$ROOT/docs/releases/v0.3.6.md"
  local prepared_readme="$temp_root/v036-prepared-public-readme.md"
  local decoy_status="$temp_root/v036-bad-public-status.md"
  local decoy_output decoy_status_code

  v036_public_release_source_contract_is_valid "$readme_file" "$status_file" "$release_notes_file" ||
    fail 'current v0.3.6 public release-source contract is invalid'

  ruby - "$readme_file" "$prepared_readme" <<'RUBY'
source, destination = ARGV
document = File.read(source)
public = 'Needlbar v0.3.6 is publicly available for macOS 14 or later on Apple Silicon.'
prepared = 'Needlbar v0.3.6 is prepared for public release for macOS 14 or later on Apple Silicon.'
abort 'fixture setup: v0.3.6 public availability line missing' unless document.sub!(public, prepared)
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(v036_public_release_source_contract_is_valid "$prepared_readme" "$status_file" "$release_notes_file" 2>&1)"
  decoy_status_code=$?
  set -e
  [[ "$decoy_status_code" -ne 0 ]] || fail 'prepared v0.3.6 README was accepted as public'
  [[ "$decoy_output" == *'is missing'* ]] || fail 'prepared v0.3.6 README failed unexpectedly'

  ruby - "$status_file" "$decoy_status" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'fixture setup: v0.3.6 public hash missing' unless document.sub!('e9fa5255918043622e0e4f386a0cceda9a4eb523bf10ac3b6b6f7120a949df79', '0000000000000000000000000000000000000000000000000000000000000000')
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(v036_public_release_source_contract_is_valid "$readme_file" "$decoy_status" "$release_notes_file" 2>&1)"
  decoy_status_code=$?
  set -e
  [[ "$decoy_status_code" -ne 0 ]] || fail 'incorrect v0.3.6 public SHA decoy was accepted'
  [[ "$decoy_output" == *'Public ZIP SHA-256'* ]] || fail 'incorrect v0.3.6 public SHA decoy failed unexpectedly'
}

test_v036_public_release_source_contract

release_workflow_contract_is_valid() {
  local release_workflow="$1"
  local ci_workflow="$2"
  ruby - "$release_workflow" "$ci_workflow" <<'RUBY'
require 'yaml'

release_path, ci_path = ARGV

def assert_contract(condition, message)
  abort "release workflow contract: #{message}" unless condition
end

def mapping(value, label)
  assert_contract(value.is_a?(Hash), "#{label} must be a mapping")
  value
end

def sequence(value, label)
  assert_contract(value.is_a?(Array), "#{label} must be a sequence")
  value
end

def scalar_strings(value)
  case value
  when Hash then value.values.flat_map { |child| scalar_strings(child) }
  when Array then value.flat_map { |child| scalar_strings(child) }
  when String then [value]
  else []
  end
end

def exact_artifact_paths(value, label)
  expected = [
    'dist/Needlbar-macos-arm64.zip',
    'dist/Needlbar-macos-arm64.zip.sha256'
  ]
  paths = case value
          when String
            lines = value.lines.map(&:chomp)
            lines.pop if lines.last == ''
            lines
          when Array
            value
          else
            nil
          end
  assert_contract(paths == expected, "#{label} must list ZIP and checksum exactly")
  paths
end

def uses_values(value)
  case value
  when Hash
    value.flat_map do |key, child|
      (key == 'uses' ? [child] : []) + uses_values(child)
    end
  when Array then value.flat_map { |child| uses_values(child) }
  else []
  end
end

release = mapping(YAML.safe_load(File.read(release_path), aliases: false), 'release workflow')
ci = mapping(YAML.safe_load(File.read(ci_path), aliases: false), 'CI workflow')
events = release['on'] || release[true]
events = mapping(events, 'release on')
assert_contract(events.key?('workflow_dispatch'), 'workflow_dispatch is missing')
assert_contract(!mapping(events['workflow_dispatch'] || {}, 'workflow_dispatch').key?('inputs'), 'workflow_dispatch must not define inputs')
push = mapping(events['push'], 'push trigger')
assert_contract(push['tags'] == ['v*'], 'push trigger must be exactly v* tags')

concurrency = mapping(release['concurrency'], 'concurrency')
assert_contract(concurrency['group'] == 'release-${{ github.workflow }}-${{ github.ref }}', 'concurrency group is wrong')
assert_contract(concurrency['cancel-in-progress'] == false, 'concurrency must preserve in-progress validation')
assert_contract(mapping(release['permissions'], 'workflow permissions')['contents'] == 'read', 'workflow contents permission must be read')

jobs = mapping(release['jobs'], 'jobs')
assert_contract(jobs.keys.sort == %w[publish validate], 'release must contain exactly validate and publish jobs')
validate = mapping(jobs['validate'], 'validate job')
publish = mapping(jobs['publish'], 'publish job')
assert_contract(validate['environment'] == 'release', 'validate must use the release environment')
assert_contract(jobs.all? { |name, job| name == 'validate' ? job['environment'] == 'release' : !job.key?('environment') }, 'release environment belongs only to validate')
assert_contract(mapping(validate['permissions'], 'validate permissions')['contents'] == 'read', 'validate contents permission must be read')
assert_contract(publish['needs'] == 'validate', 'publish must need validate')
assert_contract(publish['if'] == "github.event_name == 'push' && startsWith(github.ref, 'refs/tags/v')", 'publish condition is wrong')
assert_contract(mapping(publish['permissions'], 'publish permissions')['contents'] == 'write', 'publish contents permission must be write')

jobs.each do |name, job|
  permissions = job['permissions']
  next unless permissions

  contents = mapping(permissions, "#{name} permissions")['contents']
  assert_contract(contents != 'write' || name == 'publish', 'contents write is outside publish')
end

validate_steps = sequence(validate['steps'], 'validate steps').map { |step| mapping(step, 'validate step') }
publish_steps = sequence(publish['steps'], 'publish steps').map { |step| mapping(step, 'publish step') }
publish_checkouts = publish_steps.select { |step| step['uses'].to_s.start_with?('actions/checkout@') }
assert_contract(publish_checkouts.length == 1, 'publish must contain exactly one actions/checkout step')
publish_checkout = publish_checkouts.first
assert_contract(publish_checkout['uses'] == 'actions/checkout@11d5960a326750d5838078e36cf38b85af677262', 'publish checkout must use the pinned actions/checkout')
publish_checkout_with = mapping(publish_checkout['with'], 'publish checkout settings')
assert_contract(publish_checkout_with['persist-credentials'] == false, 'publish checkout must disable credential persistence')
publish_checkout_index = publish_steps.index(publish_checkout)
assert_contract(publish_steps.none? { |step| step.key?('run') }, 'publish must not contain run steps')
required_runs = ['make test', 'make package', 'make smoke', './scripts/notarize-app.sh']
run_indices = required_runs.map do |command|
  indices = validate_steps.each_index.select { |index| validate_steps[index]['run'] == command }
  assert_contract(indices.length == 1, "validate must run #{command} exactly once")
  indices.first
end
assert_contract(run_indices == run_indices.sort, 'validate commands must run test, package, smoke, then notarize in order')
notarize_index = run_indices.last
notarize_step = validate_steps[notarize_index]

expected_secret_names = %w[
  DEVELOPER_ID_APPLICATION
  DEVELOPER_ID_APPLICATION_CERTIFICATE
  DEVELOPER_ID_APPLICATION_CERTIFICATE_PASSWORD
  APPLE_ID
  APPLE_TEAM_ID
  APPLE_APP_SPECIFIC_PASSWORD
]
expected_secrets = expected_secret_names.to_h { |name| [name, "${{ secrets.#{name} }}"] }
assert_contract(mapping(notarize_step['env'], 'notarize env') == expected_secrets, 'notarize step must receive exactly the six expected secrets')
secret_strings = scalar_strings(release).select { |value| value.include?('secrets.') }
assert_contract(secret_strings.sort == expected_secrets.values.sort, 'secret references must exist exactly once and only on the notarize step')

all_steps = jobs.flat_map do |job_name, job|
  sequence(job['steps'], "#{job_name} steps").each_with_index.map do |step, index|
    [job_name, index, mapping(step, "#{job_name} step")]
  end
end
uploads = all_steps.select { |_, _, step| step['uses'].to_s.start_with?('actions/upload-artifact@') }
assert_contract(uploads.length == 1 && uploads.first[0] == 'validate', 'only validate may upload the artifact')
upload_index = uploads.first[1]
upload = uploads.first[2]
upload_with = mapping(upload['with'], 'upload artifact settings')
assert_contract(upload_index > notarize_index, 'upload must follow notarization')
assert_contract(upload_with['name'] == 'Needlbar-macos-arm64-notarized', 'upload artifact name is wrong')
exact_artifact_paths(upload_with['path'], 'upload artifact path')
assert_contract(upload_with['if-no-files-found'] == 'error', 'upload must fail for a missing artifact')

downloads = all_steps.select { |_, _, step| step['uses'].to_s.start_with?('actions/download-artifact@') }
assert_contract(downloads.length == 1 && downloads.first[0] == 'publish', 'only publish may download the validated artifact')
download_index = publish_steps.index { |step| step['uses'].to_s.start_with?('actions/download-artifact@') }
assert_contract(publish_checkout_index < download_index, 'publish checkout must precede artifact download')
download_with = mapping(downloads.first[2]['with'], 'download artifact settings')
assert_contract(download_with['name'] == 'Needlbar-macos-arm64-notarized', 'download artifact name is wrong')
assert_contract(download_with['path'] == 'dist', 'download artifact path is wrong')

publish_steps.each do |step|
  command = step['run'].to_s
  assert_contract(command !~ /(?:make (?:package|smoke)|notarize-app\.sh|codesign|notarytool|xcrun|security)/, 'publish must not package, sign, or notarize')
end
publish_uses = publish_steps.filter_map { |step| step['uses'] }
assert_contract(publish_uses.length == 3 && publish_uses.count { |value| value.start_with?('actions/checkout@') } == 1 && publish_uses.count { |value| value.start_with?('actions/download-artifact@') } == 1 && publish_uses.count { |value| value.start_with?('softprops/action-gh-release@') } == 1, 'publish may only checkout, download, and release the validated artifact')
assert_contract(publish_steps.all? { |step| step.keys == ['name', 'uses', 'with'] || step.keys == ['name', 'uses'] }, 'publish steps must be actions only')
release_actions = publish_steps.select { |step| step['uses'].to_s.start_with?('softprops/action-gh-release@') }
assert_contract(release_actions.length == 1, 'publish must contain exactly one GitHub Release action')
release_index = publish_steps.index(release_actions.first)
assert_contract(download_index < release_index, 'publish artifact download must precede release')
release_with = mapping(release_actions.first['with'], 'release action settings')
exact_artifact_paths(release_with['files'], 'release action files')
assert_contract(release_with['body_path'] == 'docs/releases/v0.3.18.md', 'release action body_path is wrong')
assert_contract(release_with['generate_release_notes'] == false, 'release action generate_release_notes must be false')

all_runs = all_steps.map { |_, _, step| step['run'].to_s }
assert_contract(all_runs.none? { |command| command.match?(/(?:^|\s)(?:git\s+(?:tag|push)|gh\s+(?:release|api))/) }, 'workflow must not create tags or releases directly')
assert_contract(scalar_strings(release).none? { |value| value.include?('Documents') }, 'workflow must not use Documents paths')

# CI keeps its two jobs: `test` (the full gate) and `swift-compile` (an early report of compile errors
# from the pinned Xcode 16.2 / Swift 6 compiler, next to the Rust steps of `test`).
ci_jobs = mapping(ci['jobs'], 'CI jobs')
assert_contract(ci_jobs.keys.sort == %w[swift-compile test], 'CI must contain exactly the test and swift-compile jobs')
compile_job = mapping(ci_jobs['swift-compile'], 'swift-compile job')
assert_contract(compile_job['runs-on'] == 'macos-15', 'swift-compile must run on macos-15')
assert_contract(compile_job['timeout-minutes'] == 20, 'swift-compile timeout must be 20 minutes')
assert_contract(!compile_job.key?('needs') && !mapping(ci_jobs['test'], 'test job').key?('needs'), 'swift-compile and test must run side by side')
compile_steps = compile_job['steps']
assert_contract(compile_steps.is_a?(Array), 'swift-compile steps are missing')
compile_checkout = compile_steps.find { |step| step['uses'].to_s.start_with?('actions/checkout@') }
assert_contract(compile_checkout && mapping(compile_checkout['with'], 'swift-compile checkout')['submodules'] == 'recursive', 'swift-compile must check out submodules recursively')
compile_runs = compile_steps.map { |step| step['run'].to_s }
xcode_index = compile_runs.index { |command| command.include?('xcode-select --switch /Applications/Xcode_16.2.app') }
bridge_index = compile_runs.index { |command| command.strip == './scripts/build-rust.sh --features bridge-test-runtime' }
build_index = compile_runs.index { |command| command.strip == 'swift build --build-tests' }
assert_contract(xcode_index && bridge_index && build_index && xcode_index < bridge_index && bridge_index < build_index, 'swift-compile must select Xcode 16.2, build the bridge, then swift build --build-tests, in that order')
test_job_runs = mapping(ci_jobs['test'], 'test job')['steps'].map { |step| step['run'].to_s }
assert_contract(test_job_runs.include?('make test'), 'the test job must still run make test')

uses_values(release).concat(uses_values(ci)).each do |uses|
  assert_contract(uses.is_a?(String) && uses.match?(/\A[^@\s]+@[0-9a-f]{40}\z/), "action is not commit pinned: #{uses}")
end
RUBY
}

test_release_workflow_contract() {
  # This regression is intentionally malformed: the required predicate and
  # environment survive only as comments while write permission moves to a
  # post-publish job. A correct contract checker must reject it.
  local release_workflow="$ROOT/.github/workflows/release.yml"
  local ci_workflow="$ROOT/.github/workflows/ci.yml"
  local valid_workflow="$temp_root/release-valid-baseline.yml"
  local decoy_workflow="$temp_root/release-scope-decoy.yml"
  local decoy_missing_upload_checksum="$temp_root/release-missing-upload-checksum.yml"
  local decoy_zip_only_release_files="$temp_root/release-zip-only-files.yml"
  local decoy_missing_body_path="$temp_root/release-missing-body-path.yml"
  local decoy_prefix_body_path="$temp_root/release-prefix-body-path.yml"
  local decoy_stale_body_path="$temp_root/release-stale-body-path.yml"
  local decoy_generated_notes="$temp_root/release-generated-notes.yml"
  local decoy_missing_publish_checkout="$temp_root/release-missing-publish-checkout.yml"
  local decoy_persisted_publish_credentials="$temp_root/release-persisted-publish-credentials.yml"
  local decoy_reordered_publish_steps="$temp_root/release-reordered-publish-steps.yml"
  local decoy_output decoy_status

  set +e
  decoy_output="$(release_workflow_contract_is_valid "$release_workflow" "$ci_workflow" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -eq 0 ]] ||
    fail "current release workflow contract is invalid: $decoy_output"

  ruby - "$release_workflow" "$valid_workflow" <<'RUBY'
source, destination = ARGV
document = File.read(source)
upload_paths = "          path: |\n            dist/Needlbar-macos-arm64.zip\n            dist/Needlbar-macos-arm64.zip.sha256\n"
unless document.sub!(/          path: (?:dist\/Needlbar-macos-arm64\.zip\n|\|\n            dist\/Needlbar-macos-arm64\.zip\n            dist\/Needlbar-macos-arm64\.zip\.sha256\n)/, upload_paths)
  abort 'fixture setup: could not normalize artifact upload path'
end
release_fields = "          files: |\n            dist/Needlbar-macos-arm64.zip\n            dist/Needlbar-macos-arm64.zip.sha256\n          body_path: docs/releases/v0.3.18.md\n          generate_release_notes: false\n"
unless document.sub!(/          files: dist\/Needlbar-macos-arm64\.zip\n|          files: \|\n            dist\/Needlbar-macos-arm64\.zip\n            dist\/Needlbar-macos-arm64\.zip\.sha256\n          body_path: [^\n]+\n          generate_release_notes: (?:true|false)\n/, release_fields)
  abort 'fixture setup: could not normalize release action settings'
end
checkout_step = "      - name: Checkout release notes\n        uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262\n        with:\n          persist-credentials: false\n"
unless document.include?(checkout_step)
  needle = "    steps:\n      - name: Download validated release artifact\n"
  unless document.sub!(needle, "    steps:\n#{checkout_step}      - name: Download validated release artifact\n")
    abort 'fixture setup: could not add publish release-notes checkout'
  end
end
File.write(destination, document)
RUBY
  release_workflow_contract_is_valid "$valid_workflow" "$ci_workflow" ||
    fail 'normalized valid release workflow fixture was rejected'

  ruby - "$release_workflow" "$decoy_workflow" <<'RUBY'
source, destination = ARGV
document = File.read(source)
document.sub!(/    environment: release\n/, '')
document.sub!(
  "    if: github.event_name == 'push' && startsWith(github.ref, 'refs/tags/v')\n",
  "    if: always()\n",
)
document.sub!(/      contents: write\n/, "      contents: read\n")
document << <<~YAML

  postpublish:
    runs-on: ubuntu-latest
    permissions:
      contents: write
    # environment: release
    # github.event_name == 'push' && startsWith(github.ref, 'refs/tags/v')
YAML
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(release_workflow_contract_is_valid "$decoy_workflow" "$ci_workflow" 2>&1)"
  decoy_status=$?
  set -e
  if [[ "$decoy_status" -eq 0 ]]; then
    fail 'release workflow contract accepts a scoped-field decoy'
  fi
  [[ "$decoy_output" == *'validate must use the release environment'* ]] ||
    fail 'scoped-field decoy failed for an unexpected reason'

  ruby - "$valid_workflow" "$decoy_missing_upload_checksum" <<'RUBY'
source, destination = ARGV
document = File.read(source)
old_paths = "          path: |\n            dist/Needlbar-macos-arm64.zip\n            dist/Needlbar-macos-arm64.zip.sha256\n"
new_paths = "          path: dist/Needlbar-macos-arm64.zip\n"
abort 'fixture setup: valid upload path was not found' unless document.sub!(old_paths, new_paths)
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(release_workflow_contract_is_valid "$decoy_missing_upload_checksum" "$ci_workflow" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'missing-upload-checksum decoy was accepted'
  [[ "$decoy_output" == *'upload artifact path must list ZIP and checksum exactly'* ]] ||
    fail 'missing-upload-checksum decoy failed for an unexpected reason'

  ruby - "$valid_workflow" "$decoy_zip_only_release_files" <<'RUBY'
source, destination = ARGV
document = File.read(source)
old_files = "          files: |\n            dist/Needlbar-macos-arm64.zip\n            dist/Needlbar-macos-arm64.zip.sha256\n"
new_files = "          files: dist/Needlbar-macos-arm64.zip\n"
abort 'fixture setup: valid release files were not found' unless document.sub!(old_files, new_files)
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(release_workflow_contract_is_valid "$decoy_zip_only_release_files" "$ci_workflow" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'ZIP-only release-files decoy was accepted'
  [[ "$decoy_output" == *'release action files must list ZIP and checksum exactly'* ]] ||
    fail 'ZIP-only release-files decoy failed for an unexpected reason'

  ruby - "$valid_workflow" "$decoy_missing_body_path" <<'RUBY'
source, destination = ARGV
document = File.read(source)
  abort 'fixture setup: valid body_path was not found' unless document.sub!("          body_path: docs/releases/v0.3.18.md\n", '')
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(release_workflow_contract_is_valid "$decoy_missing_body_path" "$ci_workflow" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'missing-body-path decoy was accepted'
  [[ "$decoy_output" == *'release action body_path is wrong'* ]] ||
    fail 'missing-body-path decoy failed for an unexpected reason'

  ruby - "$valid_workflow" "$decoy_prefix_body_path" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'fixture setup: valid body_path was not found' unless document.sub!("          body_path: docs/releases/v0.3.18.md\n", "          body_path: docs/releases/v0.3.1.md\n")
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(release_workflow_contract_is_valid "$decoy_prefix_body_path" "$ci_workflow" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'prefix v0.3.1 body-path decoy was accepted'
  [[ "$decoy_output" == *'release action body_path is wrong'* ]] ||
    fail 'prefix v0.3.1 body-path decoy failed for an unexpected reason'

  # The previous two-digit patch must not satisfy the v0.3.18 selection either.
  ruby - "$valid_workflow" "$decoy_stale_body_path" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'fixture setup: valid body_path was not found' unless document.sub!("          body_path: docs/releases/v0.3.18.md\n", "          body_path: docs/releases/v0.3.17.md\n")
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(release_workflow_contract_is_valid "$decoy_stale_body_path" "$ci_workflow" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'stale v0.3.17 body-path decoy was accepted'
  [[ "$decoy_output" == *'release action body_path is wrong'* ]] ||
    fail 'stale v0.3.17 body-path decoy failed for an unexpected reason'

  ruby - "$valid_workflow" "$decoy_generated_notes" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'fixture setup: valid generated-notes setting was not found' unless document.sub!("          generate_release_notes: false\n", "          generate_release_notes: true\n")
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(release_workflow_contract_is_valid "$decoy_generated_notes" "$ci_workflow" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'generated-notes decoy was accepted'
  [[ "$decoy_output" == *'release action generate_release_notes must be false'* ]] ||
    fail 'generated-notes decoy failed for an unexpected reason'

  ruby - "$valid_workflow" "$decoy_missing_publish_checkout" <<'RUBY'
source, destination = ARGV
document = File.read(source)
checkout_step = "      - name: Checkout release notes\n        uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262\n        with:\n          persist-credentials: false\n"
abort 'fixture setup: publish checkout was not found' unless document.sub!(checkout_step, '')
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(release_workflow_contract_is_valid "$decoy_missing_publish_checkout" "$ci_workflow" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'missing-publish-checkout decoy was accepted'
  [[ "$decoy_output" == *'publish must contain exactly one actions/checkout step'* ]] ||
    fail 'missing-publish-checkout decoy failed for an unexpected reason'

  ruby - "$valid_workflow" "$decoy_persisted_publish_credentials" <<'RUBY'
source, destination = ARGV
document = File.read(source)
abort 'fixture setup: publish checkout credential setting was not found' unless document.sub!("          persist-credentials: false\n", "          persist-credentials: true\n")
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(release_workflow_contract_is_valid "$decoy_persisted_publish_credentials" "$ci_workflow" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'persisted-publish-credentials decoy was accepted'
  [[ "$decoy_output" == *'publish checkout must disable credential persistence'* ]] ||
    fail 'persisted-publish-credentials decoy failed for an unexpected reason'

  ruby - "$valid_workflow" "$decoy_reordered_publish_steps" <<'RUBY'
source, destination = ARGV
document = File.read(source)
checkout = "      - name: Checkout release notes\n        uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262\n        with:\n          persist-credentials: false\n\n"
download = "      - name: Download validated release artifact\n        uses: actions/download-artifact@d3f86a106a0bac45b974a628896c90dbdf5c8093\n        with:\n          name: Needlbar-macos-arm64-notarized\n          path: dist\n\n"
release = "      - name: Publish notarized GitHub Release\n        uses: softprops/action-gh-release@3bb12739c298aeb8a4eeaf626c5b8d85266b0e65\n        with:\n          files: |\n            dist/Needlbar-macos-arm64.zip\n            dist/Needlbar-macos-arm64.zip.sha256\n          body_path: docs/releases/v0.3.18.md\n          generate_release_notes: false\n"
abort 'fixture setup: publish step order was not found' unless document.sub!(checkout + download + release, checkout + release + download)
File.write(destination, document)
RUBY
  set +e
  decoy_output="$(release_workflow_contract_is_valid "$decoy_reordered_publish_steps" "$ci_workflow" 2>&1)"
  decoy_status=$?
  set -e
  [[ "$decoy_status" -ne 0 ]] || fail 'reordered-publish-steps decoy was accepted'
  [[ "$decoy_output" == *'publish artifact download must precede release'* ]] ||
    fail 'reordered-publish-steps decoy failed for an unexpected reason'
}

test_checksum_directory_contract() {
  local checksum_directory

  new_case
  checksum_directory="$case_root/repo/dist/checksum-target"
  mkdir "$checksum_directory"
  export NEEDLBAR_NOTARIZE_CHECKSUM_PATH="$checksum_directory"
  if invoke_case; then
    fail 'directory checksum target case unexpectedly succeeded'
  fi
  unset NEEDLBAR_NOTARIZE_CHECKSUM_PATH
  [[ "$status" -ne 0 ]] || fail 'directory checksum target case must fail'
  grep -F 'checksum path must not be an existing directory' "$case_root/output.txt" >/dev/null ||
    fail 'directory checksum target was not rejected with the intended diagnostic'
  assert_stage_absent "$case_root" security:create-keychain
  assert_stage_absent "$case_root" zip:final
  assert_stage_absent "$case_root" install:zip
  assert_stage_absent "$case_root" install:checksum
  assert_original_zip
  ! find "$checksum_directory" -mindepth 1 -maxdepth 1 -print -quit | grep -q . ||
    fail 'directory checksum target retained a candidate sidecar'
  ! find "$(dirname "$case_root/repo/dist/Needlbar-macos-arm64.zip")" -maxdepth 1 \
    -name '.needlbar-checksum.*.sha256' -print -quit | grep -q . ||
    fail 'directory checksum target left a checksum candidate'
  ! find "$case_root/private-temp" -mindepth 1 -print -quit | grep -q . ||
    fail 'directory checksum target left private temp state'
  assert_no_canary "$case_root"
}

test_checksum_directory_contract
test_release_workflow_contract

new_case
export OMIT_FAKE_SHASUM=1
if PATH="$fake_bin_without_shasum" command -v shasum >/dev/null 2>&1; then
  fail 'missing shasum fixture unexpectedly resolved a fallback command'
fi
if invoke_case; then
  fail 'missing shasum prerequisite case unexpectedly succeeded'
fi
unset OMIT_FAKE_SHASUM
[[ "$status" -ne 0 ]] || fail 'missing shasum prerequisite case must fail'
grep -F 'required command not found: shasum' "$case_root/output.txt" >/dev/null ||
  fail 'missing shasum prerequisite was not reported during preflight'
assert_stage_absent "$case_root" security:create-keychain
assert_original_zip
! find "$case_root/private-temp" -mindepth 1 -print -quit | grep -q . ||
  fail 'missing shasum preflight left private temp child'
! find "$case_root/repo/dist" -maxdepth 1 -name '.needlbar-final.*.zip' -print -quit | grep -q . ||
  fail 'missing shasum preflight left candidate ZIP'

for missing_name in \
  DEVELOPER_ID_APPLICATION \
  DEVELOPER_ID_APPLICATION_CERTIFICATE \
  DEVELOPER_ID_APPLICATION_CERTIFICATE_PASSWORD \
  APPLE_ID \
  APPLE_TEAM_ID \
  APPLE_APP_SPECIFIC_PASSWORD; do
  new_case
  command_log="$case_root/commands.log"
  final_zip="$case_root/repo/dist/Needlbar-macos-arm64.zip"
  output_file="$case_root/output.txt"

  if invoke_case "$missing_name"; then
    fail "missing $missing_name unexpectedly succeeded"
  fi
  [[ "$status" -ne 0 ]] || fail "missing $missing_name must fail"
  grep -F "$missing_name" "$output_file" >/dev/null || fail "missing name not reported"
  ! grep -Fx 'security:create-keychain' "$command_log" >/dev/null || fail 'keychain created before preflight'
  assert_original_zip
  assert_no_canary "$case_root"
  ! find "$case_root/private-temp" -mindepth 1 -print -quit | grep -q . ||
    fail 'missing-secret preflight left private temp child'
  ! find "$(dirname "$final_zip")" -maxdepth 1 -name '.needlbar-final.*.zip' -print -quit | grep -q . ||
    fail 'missing-secret preflight left candidate ZIP'
done

run_signing_check_case() {
  local variable_name="$1"
  local variable_value="$2"
  local expected_copy="$3"

  new_case
  export "$variable_name=$variable_value"
  if invoke_case; then
    fail "$variable_name case unexpectedly succeeded"
  fi
  unset "$variable_name"
  [[ "$status" -ne 0 ]] || fail "$variable_name case must fail"
  grep -F "$expected_copy" "$case_root/output.txt" >/dev/null ||
    fail "$variable_name failure did not identify the safe validation phase"
  assert_stage_absent "$case_root" xcrun:notarytool-submit
  assert_original_zip
  assert_private_cleanup "$case_root"
  assert_no_canary "$case_root"
}

run_signing_check_case \
  FAKE_SECURITY_IDENTITIES \
  'Developer ID Application: Different Signer (3BMF4LM6TM)' \
  identity
run_signing_check_case FAKE_CODESIGN_TEAM_ID WRONGTEAMID team
run_signing_check_case FAKE_CODESIGN_RUNTIME '' 'hardened runtime'

new_case
export FAKE_EMPTY_KEYCHAIN_LIST=1
if invoke_case; then
  fail 'empty keychain list case unexpectedly succeeded'
fi
unset FAKE_EMPTY_KEYCHAIN_LIST
[[ "$status" -ne 0 ]] || fail 'empty keychain list case must fail'
grep -F 'could not capture caller keychain search list' "$case_root/output.txt" >/dev/null ||
  fail 'empty keychain list was not rejected safely'
assert_stage_absent "$case_root" security:create-keychain
assert_stage_absent "$case_root" security:set-list
assert_stage_absent "$case_root" security:restore-list
assert_original_zip
! find "$case_root/private-temp" -mindepth 1 -print -quit | grep -q . ||
  fail 'empty keychain list preflight left private temp child'
! find "$(dirname "$case_root/repo/dist/Needlbar-macos-arm64.zip")" -maxdepth 1 \
  -name '.needlbar-final.*.zip' -print -quit | grep -q . ||
  fail 'empty keychain list preflight left candidate ZIP'
assert_no_canary "$case_root"

new_case
export FAKE_MALFORMED_KEYCHAIN_LIST=1
if invoke_case; then
  fail 'malformed keychain list case unexpectedly succeeded'
fi
unset FAKE_MALFORMED_KEYCHAIN_LIST
[[ "$status" -ne 0 ]] || fail 'malformed keychain list case must fail'
grep -F 'could not parse caller keychain search list' "$case_root/output.txt" >/dev/null ||
  fail 'malformed keychain list was not rejected safely'
assert_stage_absent "$case_root" security:create-keychain
assert_stage_absent "$case_root" security:set-list
assert_stage_absent "$case_root" security:restore-list
assert_stage_absent "$case_root" codesign:sign
assert_stage_absent "$case_root" xcrun:notarytool-submit
assert_original_zip
! find "$case_root/private-temp" -mindepth 1 -print -quit | grep -q . ||
  fail 'malformed keychain list preflight left private temp child'
! find "$(dirname "$case_root/repo/dist/Needlbar-macos-arm64.zip")" -maxdepth 1 \
  -name '.needlbar-final.*.zip' -print -quit | grep -q . ||
  fail 'malformed keychain list preflight left candidate ZIP'
assert_no_canary "$case_root"

run_notary_failure_case() {
  local variable_name="$1"
  local variable_value="$2"
  local required_stage="$3"
  local forbidden_stage="$4"

  new_case
  export "$variable_name=$variable_value"
  if invoke_case; then
    fail "$variable_name case unexpectedly succeeded"
  fi
  unset "$variable_name"
  [[ "$status" -ne 0 ]] || fail "$variable_name case must fail"
  assert_stage_present "$case_root" "$required_stage"
  assert_stage_absent "$case_root" "$forbidden_stage"
  assert_stage_absent "$case_root" zip:final
  assert_original_zip
  assert_private_cleanup "$case_root"
  assert_no_canary "$case_root"
}

new_case
export FAKE_NOTARY_FAIL=1
export FAKE_NOTARY_STDERR_CANARY='NOTARY-STDERR-CANARY-DO-NOT-LOG'
if invoke_case; then
  fail 'notary failure case unexpectedly succeeded'
fi
unset FAKE_NOTARY_FAIL
unset FAKE_NOTARY_STDERR_CANARY
[[ "$status" -ne 0 ]] || fail 'notary failure case must fail'
assert_stage_present "$case_root" zip:submission
assert_stage_present "$case_root" xcrun:notarytool-submit
assert_stage_absent "$case_root" xcrun:stapler-staple
assert_stage_absent "$case_root" zip:final
assert_original_zip
assert_private_cleanup "$case_root"
assert_no_canary "$case_root"
assert_no_value "$case_root" NOTARY-STDERR-CANARY-DO-NOT-LOG

run_notary_failure_case \
  FAKE_STAPLE_FAIL 1 xcrun:stapler-staple xcrun:stapler-validate
run_notary_failure_case \
  FAKE_STAPLER_VALIDATE_FAIL 1 xcrun:stapler-validate spctl:assess

new_case
export FAKE_SPCTL_FAIL=1
if invoke_case; then
  fail 'spctl failure case unexpectedly succeeded'
fi
unset FAKE_SPCTL_FAIL
[[ "$status" -ne 0 ]] || fail 'spctl failure case must fail'
assert_stage_present "$case_root" xcrun:stapler-validate
assert_stage_present "$case_root" spctl:assess
assert_stage_absent "$case_root" zip:final
assert_original_zip
assert_private_cleanup "$case_root"
assert_no_canary "$case_root"

new_case
export FAKE_EXTRACTED_SPCTL_FAIL=1
if invoke_case; then
  fail 'extracted spctl failure case unexpectedly succeeded'
fi
unset FAKE_EXTRACTED_SPCTL_FAIL
[[ "$status" -ne 0 ]] || fail 'extracted spctl failure case must fail'
assert_stage_present "$case_root" zip:final
assert_stage_present "$case_root" ditto:extract
assert_stage_present "$case_root" spctl:assess
assert_original_zip
assert_private_cleanup "$case_root"
assert_no_canary "$case_root"

run_signal_case() {
  local signal_name="$1"
  local expected_status="$2"
  new_case
  export FAKE_NOTARY_SIGNAL="$signal_name"
  if invoke_case; then
    fail "signal case unexpectedly succeeded: $signal_name"
  fi
  unset FAKE_NOTARY_SIGNAL
  [[ "$status" -eq "$expected_status" ]] || fail "unexpected $signal_name status: $status"
  assert_original_zip
  assert_private_cleanup "$case_root"
  assert_no_canary "$case_root"
}
run_signal_case INT 130
run_signal_case TERM 143

new_case
if ! invoke_case; then
  fail "success case failed with status $status"
fi
[[ "$(<"$case_root/repo/dist/Needlbar-macos-arm64.zip")" != original-ad-hoc-zip ]] ||
  fail 'success case did not replace final ZIP'
checksum_sidecar="$case_root/repo/dist/Needlbar-macos-arm64.zip.sha256"
[[ -f "$checksum_sidecar" ]] || fail 'success case did not create checksum sidecar'
[[ "$(wc -l < "$checksum_sidecar")" -eq 1 ]] || fail 'checksum sidecar must contain one line'
grep -Eq '^[0-9a-f]{64}  Needlbar-macos-arm64\.zip$' "$checksum_sidecar" ||
  fail 'checksum sidecar must name only the final ZIP'
assert_stage_subsequence "$case_root"
FAKE_COMMAND_LOG="$case_root/commands.log" FAKE_STATE_DIR="$case_root/state" PATH="$fake_bin:$PATH" shasum -a 256 -c "$checksum_sidecar" > "$case_root/checksum-output.txt" ||
  fail 'checksum sidecar failed shasum verification'
assert_private_cleanup "$case_root"
assert_no_canary "$case_root"

release_group='3BMF4LM6TM.com.taejunoh.needlbar'
grep -F "$release_group" "$case_root/repo/dist/Needlbar.app/Contents/Info.plist" >/dev/null || fail 'host group was not resolved from APPLE_TEAM_ID'
grep -F "$release_group" "$case_root/repo/dist/Needlbar.app/Contents/PlugIns/NeedlbarWidgetExtension.appex/Contents/Info.plist" >/dev/null || fail 'extension group was not resolved from APPLE_TEAM_ID'
grep -F "$release_group" "$case_root/state/host-entitlements" >/dev/null || fail 'host signing entitlement group mismatch'
grep -F "$release_group" "$case_root/state/widget-entitlements" >/dev/null || fail 'extension signing entitlement group mismatch'
extension_sign_line="$(grep -n 'NeedlbarWidgetExtension.appex' "$case_root/commands.log" | head -n 1 | cut -d: -f1)"
helper_sign_line="$(grep -n 'codesign:sign:.*NeedlbarClaudeStatusLine$' "$case_root/commands.log" | head -n 1 | cut -d: -f1)"
host_sign_line="$(grep -n 'codesign:sign:.*Needlbar\.app$' "$case_root/commands.log" | head -n 1 | cut -d: -f1)"
[[ "$extension_sign_line" =~ ^[0-9]+$ && "$host_sign_line" =~ ^[0-9]+$ && "$helper_sign_line" =~ ^[0-9]+$ ]] || fail 'Developer ID sign records missing'
(( extension_sign_line < host_sign_line )) || fail 'Developer ID host signing preceded extension signing'
(( helper_sign_line < host_sign_line )) || fail 'Developer ID host signing preceded status-line helper signing'
grep -F "codesign:verify:$case_root/repo/dist/Needlbar.app/Contents/MacOS/NeedlbarClaudeStatusLine" "$case_root/commands.log" >/dev/null ||
  fail 'packaged status-line helper was not independently verified'
grep -E 'codesign:verify:.*/extracted/Needlbar\.app/Contents/MacOS/NeedlbarClaudeStatusLine$' "$case_root/commands.log" >/dev/null ||
  fail 'notarized ZIP status-line helper was not independently verified'

echo 'notarize-app shell contracts passed'
