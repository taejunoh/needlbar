#!/usr/bin/env bash
set -euo pipefail

# Contract tests for the release contract (scripts/release/release-contract.rb) and the pre-push hook.
# A fixture tree (previous 1.2.9, public 1.2.10, preparing 1.2.11) must pass; each row of the table
# breaks one thing and must be rejected for the intended rule. The rows run in one Ruby process, so
# the whole script takes about two seconds. No network, no private data.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CHECKER="$ROOT/scripts/release/release-contract.rb"
HOOK="$ROOT/.githooks/pre-push"

fail() {
  echo "release-contract-tests: $*" >&2
  exit 1
}

temp_root="$(mktemp -d "${TMPDIR:-/tmp}/needlbar-release-contract-test.XXXXXX")"
cleanup() {
  local status=$?
  trap - EXIT INT TERM
  rm -rf -- "$temp_root"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# --- the real tree passes, with each Ruby and without a locale ---

check_real() {
  local output
  output="$("$@" "$CHECKER" 2>&1)" || fail "the release contract fails on this repository ($1): $output"
  grep -F 'release contract passed' <<<"$output" >/dev/null || fail "unexpected output ($1): $output"
}
check_real ruby
[[ ! -x /usr/bin/ruby ]] || check_real /usr/bin/ruby  # Ruby 2.6, what a bare macos-15 runner has
check_real env -u LANG -u LC_ALL -u LC_CTYPE ruby

# --- fixtures and the table ---

engine="$temp_root/engine.rb"
cat > "$engine" <<'RUBY'
require 'json'
require 'digest'
require 'fileutils'
require 'stringio'
root, work, mode, target, state = ARGV
require File.join(root, 'scripts/release/release-contract.rb')
RC = ReleaseContract
Drift = Class.new(StandardError)

def record(version, build, n)
  h = ->(label, len = 64) { Digest::SHA256.hexdigest("#{label}#{n}")[0, len] }
  zip = h.call('zip')
  r = { 'version' => version, 'build' => build, 'commit' => h.call('commit', 40), 'tag_object' => h.call('tag', 40),
        'tagless_run' => "70#{n}1", 'tagged_run' => "70#{n}2", 'release_id' => "80#{n}",
        'published_at' => "2030-01-0#{n}T01:02:03Z", 'zip_asset_id' => "90#{n}1", 'sha_asset_id' => "90#{n}2",
        'zip_bytes' => "5#{n}0007", 'sidecar_bytes' => '91', 'zip_sha256' => zip,
        'sidecar_sha256' => Digest::SHA256.hexdigest("#{zip}  #{RC::ZIP}\n"), 'tagless_zip_sha256' => h.call('tagless'),
        'host_cdhash' => h.call('host', 40), 'widget_cdhash' => h.call('widget', 40), 'cask_commit' => h.call('cask', 7) }
  r['ci_run'] = "70#{n}3" if n == 2
  RC::FIELDS.keys.each_with_object({}) { |k, out| out[k] = r[k] if r[k] }
end
OLD = record('1.2.9', '29', 1)
NEW = record('1.2.10', '30', 2)

def section(r)
  values = r.keys.reject { |k| %w[version build zip_bytes sidecar_bytes].include?(k) }.map { |k| "- #{k}: `#{r[k]}`" }
  ["## #{r['published_at'][0, 10]} v#{r['version']} public artifact verified", '',
   "Extracted host and widget report #{r['version']} / #{r['build']}, team #{RC::TEAM}.",
   "Release https://github.com/#{RC::REPO}/releases/tag/v#{r['version']}.",
   "Sizes: #{r['zip_bytes']} bytes and #{r['sidecar_bytes']} bytes.", ''] + values
end

U = "https://github.com/#{RC::REPO}/releases/download"
README = <<~TEXT
  # Fixture
  [Download Needlbar v1.2.10 for macOS](#{U}/v1.2.10/#{RC::ZIP})
  [Checksum](#{U}/v1.2.10/#{RC::ZIP}.sha256)
  Needlbar v1.2.10 is publicly available for macOS 14 or later.
  To install the public v1.2.10 release, use the ZIP from the v1.2.10 GitHub Release.
  The public v1.2.10 ZIP is the production artifact; the distribution is v1.2.10 above.
  Needlbar reads no Claude credentials, tokens, or browser cookies.
  Needlbar does not use Cursor credentials or cookies.
  ### Claude Code and Anthropic's terms
  Needlbar is an independent project. It is not made, endorsed or sponsored by Anthropic, and it
  is not affiliated with Anthropic.
  Native macOS 14 arm64 acceptance remains pending external evidence.
TEXT

def put(dir, path, text)
  FileUtils.mkdir_p(File.dirname(File.join(dir, path)))
  File.write(File.join(dir, path), text)
end

def plist(version, build)
  "<plist version=\"1.0\"><dict>\n<key>CFBundleShortVersionString</key>\n<string>#{version}</string>\n" \
    "<key>CFBundleVersion</key>\n<string>#{build}</string>\n</dict></plist>\n"
end

def tree(dir, version, build)
  RC::PLISTS.each { |p| put(dir, p, plist(version, build)) }
  put(dir, '.github/workflows/release.yml', "jobs:\n  publish:\n    steps:\n      - with:\n          body_path: docs/releases/v#{version}.md\n")
  put(dir, "docs/releases/v#{version}.md", "Notes for #{version}\n")
end

def fixture(dir, prepared = false)
  tree(dir, '1.2.10', '30')
  put(dir, 'docs/releases/v1.2.9.md', "Notes for 1.2.9\n")
  put(dir, RC::DATA, JSON.pretty_generate('schema' => 1, 'releases' => [OLD, NEW]) + "\n")
  put(dir, 'docs/STATUS.md', "# Status\n\n#{section(NEW).join("\n")}\n\n#{section(OLD).join("\n")}\n")
  put(dir, 'README.md', README)
  tree(dir, '1.2.11', '31') if prepared
end

def mutate(dir, file, from, to)
  Array(file).each do |f|
    path = File.join(dir, f)
    raise Drift, "#{f} does not exist" unless File.file?(path)
    next File.delete(path) if to == :delete
    text = File.read(path, encoding: 'UTF-8')
    if to == :empty then text = ''
    elsif from.nil? then text += "#{to}\n"
    elsif from.respond_to?(:call) then text = from.call(text)
    elsif from.is_a?(Regexp)
      raise Drift, "#{from.inspect} not in #{f}" unless text =~ from
      text = text.gsub(from, to)
    else
      Array(from).zip(Array(to)).each do |a, b|
        raise Drift, "#{a.inspect} not in #{f}" unless text.include?(a)
        text = text.sub(a) { b }
      end
    end
    File.write(path, text)
  end
end

def run(*args)
  out = $stdout
  err = $stderr
  $stdout = StringIO.new
  $stderr = StringIO.new
  [RC.main(args), $stderr.string]
ensure
  $stdout = out
  $stderr = err
end

if mode == 'fixture'
  fixture(target, state == 'prepared')
  exit 0
end

base = { S: File.join(work, 'S'), P: File.join(work, 'P') }
fixture(base[:S])
fixture(base[:P], true)
failures = []
check = lambda do |name, tree_dir, args, code, expected|
  status, err = run('--root', tree_dir, *args)
  failures << "#{name}: exit #{status}, wanted #{code}: #{err[0, 300]}" unless status == code
  failures << "#{name}: stderr lacks #{expected.inspect}: #{err[0, 300]}" if expected && !err.include?(expected)
end

check.call('fixture settled', base[:S], [], 0, nil)
check.call('fixture prepared', base[:P], [], 0, nil)
check.call('tag on a prepared tree', base[:P], ['--tag', 'v1.2.11'], 0, nil)
check.call('tag already public', base[:S], ['--tag', 'v1.2.10'], 1, 'already has a public record')
check.call('tag differs from plist', base[:P], ['--tag', 'v1.2.12'], 1, 'tag v1.2.12 does not match the plist version 1.2.11')
failures << 'usage: a bad option must exit 2' unless run('--bogus')[0] == 2

RD = RC::DATA; RM = 'README.md'; ST = 'docs/STATUS.md'; YML = '.github/workflows/release.yml'; N10 = 'docs/releases/v1.2.10.md'
swap = ->(text) { JSON.pretty_generate('schema' => 1, 'releases' => JSON.parse(text)['releases'].reverse) + "\n" }
rows = [
  ['data-malformed', :S, RD, %("commit": "#{NEW['commit']}"), %("commit": "#{NEW['commit'][0, 7]}"), 'commit is malformed'],
  ['data-missing', :S, RD, %(      "zip_sha256": "#{NEW['zip_sha256']}",\n), '', 'lacks zip_sha256'],
  ['data-unknown', :S, RD, '"ci_run"', '"ci_runs"', 'unknown field ci_runs'],
  ['data-order', :S, RD, swap, nil, 'versions must ascend'],
  ['data-build', :S, RD, '"build": "30"', '"build": "29"', 'is not higher than build'],
  ['data-copied', :S, RD, %("release_id": "#{NEW['release_id']}"), %("release_id": "#{OLD['release_id']}"), 'release_id is the same in both records'],
  ['data-zip-typo', :S, RD, %("zip_sha256": "#{NEW['zip_sha256']}"), %("zip_sha256": "0#{NEW['zip_sha256'][1..-1]}"), 'sidecar_sha256 is not the digest'],
  ['plist-split', :S, RC::PLISTS[1], '<string>30</string>', '<string>31</string>', 'host and widget plists disagree'],
  ['build-differs', :S, RC::PLISTS, '<string>30</string>', '<string>31</string>', 'plist build 31 differs from build 30 of public v1.2.10'],
  ['build-reused', :P, RC::PLISTS, '<string>31</string>', '<string>30</string>', 'needs a new build number'],
  ['plist-lower', :S, RC::PLISTS, ['<string>1.2.10</string>', '<string>30</string>'], ['<string>1.2.9</string>', '<string>29</string>'], 'plist version 1.2.9 is lower'],
  ['plist-prefix', :S, RC::PLISTS, '<string>1.2.10</string>', '<string>1.2.1</string>', 'plist version 1.2.1 is lower'],
  ['body-stale', :S, YML, N10, 'docs/releases/v1.2.9.md', 'release.yml body_path is'],
  ['body-prefix', :S, YML, N10, 'docs/releases/v1.2.1.md', 'release.yml body_path is'],
  ['notes-missing', :S, N10, nil, :delete, 'release notes are missing'],
  ['notes-empty', :S, N10, nil, :empty, 'is empty'],
  ['notes-token', :S, N10, nil, '@@ZIP_SHA@@', 'still has an @@ token'],
  ['links-none', :S, RM, %r{releases/download/v1\.2\.10/}, 'releases/x/', 'README has no versioned download link'],
  ['links-two', :S, RM, nil, "[old](#{U}/v1.2.9/#{RC::ZIP})", 'more than one version: v1.2.9, v1.2.10'],
  ['links-previous', :S, RM, %r{releases/download/v1\.2\.10/}, 'releases/download/v1.2.9/', 'download links name v1.2.9; the public release is v1.2.10'],
  ['links-prefix', :S, RM, %r{releases/download/v1\.2\.10/}, 'releases/download/v1.2.1/', 'links to v1.2.1, which has no public record'],
  ['links-ahead', :P, RM, %r{releases/download/v1\.2\.10/}, 'releases/download/v1.2.11/', 'links to v1.2.11, which has no public record'],
  ['sidecar-link', :S, RM, "[Checksum](#{U}/v1.2.10/#{RC::ZIP}.sha256)\n", '', "no download link for #{RC::ZIP}.sha256 at v1.2.10"],
  ['claim-prefix', :S, RM, 'Needlbar v1.2.10 is publicly', 'Needlbar v1.2.1 is publicly', 'README says "Needlbar v1.2.1 is publicly available"'],
  ['claim-ahead', :P, RM, 'Needlbar v1.2.10 is publicly', 'Needlbar v1.2.11 is publicly', 'README says "Needlbar v1.2.11 is publicly available"'],
  ['wording-1', :S, RM, nil, 'Not yet released: x.', 'README has preparation wording'],
  ['wording-2', :S, RM, nil, 'Prepared for the next release: x.', 'README has preparation wording'],
  ['wording-3', :S, RM, 'is publicly available', 'is prepared for public release', 'README has preparation wording'],
  ['required-1', :S, RM, 'Needlbar does not use Cursor credentials or cookies.', '', 'README no longer has the Cursor privacy boundary'],
  ['required-2', :S, RM, 'Needlbar reads no Claude credentials, tokens, or browser cookies.', '', 'README no longer has the Claude credentials statement'],
  ['required-3', :S, RM, "### Claude Code and Anthropic's terms", '### Terms', 'README no longer has the Anthropic terms section'],
  ['required-4', :S, RM, 'It is not made, endorsed or sponsored by Anthropic, and it', 'It is unrelated, and it', 'README no longer has the not-endorsed statement'],
  ['required-5', :S, RM, 'is not affiliated with Anthropic.', 'has no ties.', 'README no longer has the not-affiliated statement'],
  ['required-6', :S, RM, 'Native macOS 14 arm64 acceptance remains pending external evidence.', '', 'README no longer has the native macOS 14 acceptance caveat'],
  ['forbidden-1', :S, RM, nil, 'Claude authentication recovery is automatic.', 'README claims Claude authentication recovery'],
  ['forbidden-2', :S, RM, nil, 'Native macOS 14 arm64 acceptance passed.', 'README claims native macOS 14 acceptance passed'],
  ['forbidden-notes', :S, N10, nil, 'automatically renews Claude authentication', 'v1.2.10.md claims'],
  ['status-heading', :S, ST, 'v1.2.10 public artifact verified', 'v1.2.10 public artifact', 'no public record section for v1.2.10'],
  ['status-twice', :S, ST, nil, '## 2030-01-09 v1.2.10 public artifact verified', '2 public record sections'],
  ['status-previous', :S, ST, 'v1.2.9 public artifact verified', 'v1.2.9 public artifact', 'no public record section for v1.2.9'],
  ['status-ahead', :P, ST, nil, '## 2030-02-01 v1.2.11 public artifact verified', 'STATUS records v1.2.11 as public'],
  ['status-url-prefix', :S, ST, 'releases/tag/v1.2.10', 'releases/tag/v1.2.1', 'does not contain release URL'],
  ['status-build', :S, ST, '1.2.10 / 30', '1.2.1 / 30', 'does not contain version and build'],
  ['prepared-wording-ok', :P, RM, nil, 'Merged, not yet released: x.', nil]
]
['Download Needlbar v1.2.10', 'Needlbar v1.2.10 is publicly available', 'install the public v1.2.10', 'public v1.2.10 ZIP',
 'from the v1.2.10 GitHub Release', 'distribution is v1.2.10'].each_with_index do |phrase, i|
  old = phrase.sub('1.2.10', '1.2.9')
  rows << ["claim-#{i + 1}", :S, RM, phrase, old, %(README says "#{old}"; the public release is v1.2.10)]
end
# Every value of the public record must be matched whole in its STATUS section.
NEW.each do |k, value|
  next if %w[version build].include?(k)
  needle = k.end_with?('_bytes') ? "#{value} bytes" : "`#{value}`"
  other = value =~ /\A\d+\z/ ? value.tr('0-9', '1-90') : value.tr('0-9a-f', '1-9a-f0')
  [other, value + (value =~ /\A\d+\z/ ? '7' : 'a')].each_with_index do |changed, i|
    rows << ["status-#{k}-#{i}", :S, ST, needle, needle.sub(value) { changed }, "STATUS record for v1.2.10 does not contain #{k}"]
  end
end

rows.each do |name, from_state, file, from, to, expected|
  dir = File.join(work, "row-#{name}")
  FileUtils.cp_r(base[from_state], dir)
  mutate(dir, file, from, to)
  check.call(name, dir, [], expected ? 1 : 0, expected)
rescue Drift => e
  failures << "#{name}: the fixture drifted: #{e.message}"
end

abort failures.map { |f| "release-contract-tests: #{f}" }.join("\n") unless failures.empty?
puts "release-contract-tests: #{rows.size + 5} fixture cases ok"
RUBY
ruby "$engine" "$ROOT" "$temp_root/rows" table || fail 'a fixture case failed (lines above)'

# --- the pre-push hook, in a scratch repository ---

repo="$temp_root/hook-repo"
zero="$(printf '0%.0s' $(seq 1 40))"
mkdir -p "$repo/scripts/release"
ruby "$engine" "$ROOT" "$temp_root/rows" fixture "$repo"
cp "$CHECKER" "$repo/scripts/release/"
git() { env -u GIT_DIR -u GIT_WORK_TREE git -C "$repo" -c user.name=t -c user.email=t@example.invalid "$@"; }
git init -q
git symbolic-ref HEAD refs/heads/main
git add -A
git commit -qm base
git update-ref refs/remotes/origin/main "$(git rev-parse HEAD)"

# branch_commit BRANCH: commit what is in the work tree on a new branch from main, print its sha.
branch_commit() {
  git checkout -q -b "$1" main
  git add -A
  git commit -qm "$1"
  git rev-parse HEAD
  git checkout -q main
}
# hook_case NAME RC SUBSTRING STDIN...: run the hook in the repository; SUBSTRING '' means no output at all.
hook_case() {
  local name="$1" want="$2" substring="$3" status=0 output
  shift 3
  # HOOK_ENV, when set, is one NAME=value for the hook (word splitting is intended).
  # shellcheck disable=SC2086
  output="$(cd "$repo" && printf '%s\n' "$@" | env -u GIT_DIR ${HOOK_ENV:-} "$HOOK" origin ssh://example.invalid/x.git 2>&1)" || status=$?
  [[ "$status" -eq "$want" ]] || fail "hook $name: exit $status, wanted $want: $output"
  if [[ -z "$substring" ]]; then
    [[ -z "$output" ]] || fail "hook $name: expected no output: $output"
  else
    grep -F -- "$substring" <<<"$output" >/dev/null || fail "hook $name: output lacks '$substring': $output"
  fi
}

echo 'An extra README line.' >> "$repo/README.md"
ok="$(branch_commit ok)"
hook_case 'passing contract change' 0 'release contract passed' "refs/heads/ok $ok refs/heads/ok $zero"
[[ ! -x /usr/bin/git ]] || HOOK_ENV=PATH=/usr/bin:/bin hook_case 'minimal PATH' 0 'release contract passed' "refs/heads/ok $ok refs/heads/ok $zero"

sed 's#releases/download/v1.2.10/#releases/download/v1.2.9/#' "$repo/README.md" > "$temp_root/bad-readme" && cp "$temp_root/bad-readme" "$repo/README.md"
bad="$(branch_commit bad)"
hook_case 'violation' 1 'download links name v1.2.9; the public release is v1.2.10' "refs/heads/bad $bad refs/heads/bad $zero"
hook_case 'violation names the ref' 1 "pre-push: release contract failed for refs/heads/bad (${bad:0:7}). Fix it, or skip once with git push --no-verify." "refs/heads/bad $bad refs/heads/bad $zero"
HOOK_ENV=NEEDLBAR_SKIP_RELEASE_CONTRACT=1 hook_case 'skip variable' 0 '' "refs/heads/bad $bad refs/heads/bad $zero"

echo 'all: ;' > "$repo/Makefile"
other="$(branch_commit other)"
hook_case 'unrelated change, new branch' 0 '' "refs/heads/other $other refs/heads/other $zero"
hook_case 'deleted ref' 0 '' "(delete) $zero refs/heads/other $other"

git checkout -q --orphan old
git rm -rqf .
echo old > "$repo/a.txt"
git add -A
git commit -qm old
old="$(git rev-parse HEAD)"
git checkout -q -f main
hook_case 'commit without the checker' 0 '' "refs/heads/old $old refs/heads/old $zero"

git tag -a v1.2.12 -m t main
hook_case 'tag not matching the plist' 1 'tag v1.2.12 does not match the plist version 1.2.10' "refs/tags/v1.2.12 $(git rev-parse v1.2.12) refs/tags/v1.2.12 $zero"

ruby "$engine" "$ROOT" "$temp_root/rows" fixture "$repo" prepared
prep="$(branch_commit prep)"
git checkout -q -f main
git tag -a v1.2.11 -m t "$prep"
hook_case 'matching tag on a prepared tree' 0 'release contract passed' "refs/tags/v1.2.11 $(git rev-parse v1.2.11) refs/tags/v1.2.11 $zero"

echo 'release contract tests passed'
