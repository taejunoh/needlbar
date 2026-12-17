#!/usr/bin/env bash
set -euo pipefail

# Contract tests for the release contract (scripts/release/release-contract.rb) and the pre-push hook.
# A fixture tree (previous 1.2.9, public 1.2.10, preparing 1.2.11) must pass; each row of the table
# breaks one thing and must be rejected for the intended rule. The rows run in one Ruby process, so
# the whole script takes about three seconds. No network, no private data.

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

def needle(r, k)
  k.end_with?('_bytes') ? "#{r[k]} bytes" : "`#{r[k]}`"
end

# One sentence per fact, like the real records, so a label and its value share a sentence.
def section(r)
  v = r['version']
  lines = ["## #{r['published_at'][0, 10]} v#{v} public artifact verified", '',
           "The independent tagged Release run `#{r['tagged_run']}` (push of tag `v#{v}`) completed at frozen release G `#{r['commit']}`.",
           "Tagless run `#{r['tagless_run']}` completed at the same G."]
  lines << "Its tag object is `#{r['tag_object']}`." if r['tag_object']
  lines << "Main CI at G: run `#{r['ci_run']}`." if r['ci_run']
  lines << "The tagless run's ZIP (SHA-256 `#{r['tagless_zip_sha256']}`) is not the public asset." if r['tagless_zip_sha256']
  lines += ['', "Public release: https://github.com/#{RC::REPO}/releases/tag/v#{v}", "Release ID: `#{r['release_id']}`; published `#{r['published_at']}`.",
            "Public ZIP asset ID: `#{r['zip_asset_id']}`; checksum sidecar asset ID: `#{r['sha_asset_id']}`.",
            "Public ZIP (#{r['zip_bytes']} bytes) SHA-256:", "`#{r['zip_sha256']}`.",
            "Public checksum sidecar (#{r['sidecar_bytes']} bytes) SHA-256:", "`#{r['sidecar_sha256']}`.",
            "Extracted host and widget report #{v} / #{r['build']}, team #{RC::TEAM}."]
  lines << "Code directory hashes of the public bundle: host `#{r['host_cdhash']}`, widget `#{r['widget_cdhash']}`." if r['host_cdhash']
  lines << "Homebrew tap commit `#{r['cask_commit']}`."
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
  Array(expected).each { |text| failures << "#{name}: stderr lacks #{text.inspect}: #{err[0, 300]}" unless err.include?(text) }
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
  ['data-version', :S, RD, '"version": "1.2.10"', '"version": "v1.2.10"', 'version is malformed'],
  ['data-version-same', :S, RD, '"version": "1.2.10"', '"version": "1.2.9"', 'versions must ascend'],
  ['data-build-zero', :S, RD, '"build": "30"', '"build": "0"', 'build is malformed'],
  ['data-schema', :S, RD, '"schema": 1', '"schema": 2', 'schema must be 1'],
  ['data-three', :S, RD, ->(t) { d = JSON.parse(t); d['releases'] << d['releases'].last; JSON.generate(d) }, nil, 'one or two records'],
  ['data-none', :S, RD, ->(t) { JSON.generate('schema' => 1, 'releases' => []) }, nil, 'one or two records'],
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
  ['zip-link', :S, RM, "(#{U}/v1.2.10/#{RC::ZIP})", '(https://example.invalid/x)', "no download link for #{RC::ZIP} at v1.2.10"],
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
  ['required-6b', :S, RM, 'remains pending external evidence', 'is described elsewhere', 'README no longer has the native macOS 14 acceptance caveat'],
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
  ['status-version-left', :S, ST, 'report 1.2.10 / 30', 'report 11.2.10 / 30', 'does not contain version and build'],
  ['status-build-right', :S, ST, '1.2.10 / 30', '1.2.10 / 305', 'does not contain version and build'],
  ['status-url-digit', :S, ST, 'releases/tag/v1.2.10', 'releases/tag/v1.2.100', 'does not contain release URL'],
  ['status-url-dots', :S, ST, 'releases/tag/v1.2.10', 'releases/tag/v1.2.10.1', 'does not contain release URL'],
  ['prepared-wording-ok', :P, RM, nil, 'Merged, not yet released: x.', nil],
  # plist: comments are ignored, and every key must appear exactly once
  ['plist-duplicate', :S, RC::PLISTS[0], nil, '<key>CFBundleVersion</key><string>31</string>', 'Resources/Info.plist has 2 values for CFBundleVersion'],
  ['plist-commented', :S, RC::PLISTS[0], "<key>CFBundleVersion</key>\n<string>30</string>", "<!-- <key>CFBundleVersion</key>\n<string>30</string> -->", 'Resources/Info.plist has 0 values for CFBundleVersion'],
  ['plist-comment-ok', :S, RC::PLISTS[0], nil, '<!-- <key>CFBundleVersion</key><string>99</string> -->', nil],
  # release.yml and the files themselves
  ['body-second', :S, YML, nil, '          body_path: docs/releases/v1.2.9.md', 'body_path is docs/releases/v1.2.10.md, docs/releases/v1.2.9.md'],
  ['body-none', :S, YML, /^ *body_path:.*\n/, '', 'body_path is missing; expected docs/releases/v1.2.10.md'],
  ['body-comment-ok', :S, YML, N10, "#{N10} # the notes", nil],
  ['body-commented-out-ok', :S, YML, nil, '          # body_path: docs/releases/v1.2.9.md', nil],
  ['crlf-status-ok', :S, ST, ->(t) { t.gsub("\n", "\r\n") }, nil, nil],
  ['crlf-readme-ok', :S, RM, ->(t) { t.gsub("\n", "\r\n") }, nil, nil],
  ['sidecar-size', :S, RD, '"sidecar_bytes": "91"', '"sidecar_bytes": "92"', 'sidecar_sha256 is not the digest'],
  ['status-team', :S, ST, "team #{RC::TEAM}", 'team XXXXXXXXXX', 'does not contain team ID'],
  # README: links and promises in a hidden comment do not count; v and emphasis are optional in claims
  ['links-comment', :S, RM, "[Checksum](#{U}/v1.2.10/#{RC::ZIP}.sha256)", "<!-- [Checksum](#{U}/v1.2.10/#{RC::ZIP}.sha256) -->", "no download link for #{RC::ZIP}.sha256 at v1.2.10"],
  ['links-comment-unclosed', :S, RM, "[Checksum](#{U}/v1.2.10/#{RC::ZIP}.sha256)", "<!-- [Checksum](#{U}/v1.2.10/#{RC::ZIP}.sha256)", "no download link for #{RC::ZIP}.sha256 at v1.2.10"],
  ['links-comment-ok', :S, RM, nil, "<!-- [old](#{U}/v1.2.9/#{RC::ZIP}) -->", nil],
  ['required-comment', :S, RM, 'Needlbar reads no Claude credentials, tokens, or browser cookies.', '<!-- Needlbar reads no Claude credentials, tokens, or browser cookies. -->', 'README no longer has the Claude credentials statement'],
  ['claim-bold', :S, RM, 'Needlbar v1.2.10 is publicly', 'Needlbar **1.2.9** is publicly', 'README says "Needlbar **1.2.9** is publicly available"'],
  ['claim-code', :S, RM, 'Download Needlbar v1.2.10', 'Download Needlbar `v1.2.9`', 'README says "Download Needlbar `v1.2.9`"'],
  ['claim-no-v', :S, RM, 'distribution is v1.2.10', 'distribution is 1.2.9', 'README says "distribution is 1.2.9"'],
  ['claim-no-v-prefix', :S, RM, 'install the public v1.2.10', 'install the public _1.2.1_', 'README says "install the public _1.2.1_"'],
  ['claim-missing', :S, RM, 'Needlbar v1.2.10 is publicly available for macOS 14 or later.', 'Needlbar is available for macOS 14 or later.', 'README does not say that Needlbar v1.2.10 is publicly available'],
  ['claim-missing-prepared', :P, RM, 'is publicly available', 'is out', 'README does not say that Needlbar v1.2.10 is publicly available'],
  # Claude recovery claims stop at the sentence end and allow a negation
  ['forbidden-other-sentence-ok', :S, RM, nil, 'Claude row unchanged. Codex reauthentication now shows progress.', nil],
  ['forbidden-negated-ok', :S, RM, nil, 'Needlbar never automatically renews Claude authentication.', nil],
  ['forbidden-does-not-ok', :S, RM, nil, 'Needlbar does not offer Claude authentication recovery.', nil],
  ['forbidden-list-item', :S, RM, nil, "- Needlbar does not read Claude credentials\n- Claude authentication recovery is automatic", 'README claims Claude authentication recovery'],
  ['forbidden-no-ok', :S, RM, nil, 'Needlbar has no Claude authentication recovery.', nil],
  ['forbidden-gap', :S, RM, nil, 'Claude users get automatic authentication recovery after a restart.', 'README claims Claude authentication recovery'],
  ['forbidden-reauth', :S, RM, nil, 'Claude reauthentication now shows progress.', 'README claims Claude authentication recovery'],
  ['forbidden-negation-elsewhere', :S, RM, nil, 'Not shown here. Claude authentication recovery is automatic.', 'README claims Claude authentication recovery'],
  ['forbidden-renews', :S, RM, nil, 'Needlbar automatically renews Claude authentication.', 'README claims Claude authentication recovery'],
  ['forbidden-macos14-complete', :S, N10, nil, 'Native macOS 14 acceptance is complete.', 'v1.2.10.md claims native macOS 14 acceptance passed'],
  ['tie-missing', :S, ST, 'tagged Release run', 'Release run', 'does not tie tagged_run to its label']
]
['Download Needlbar v1.2.10', 'Needlbar v1.2.10 is publicly available', 'install the public v1.2.10', 'public v1.2.10 ZIP',
 'from the v1.2.10 GitHub Release', 'distribution is v1.2.10'].each_with_index do |phrase, i|
  old = phrase.sub('1.2.10', '1.2.9')
  rows << ["claim-#{i + 1}", :S, RM, phrase, old, %(README says "#{old}"; the public release is v1.2.10)]
end
# Each preparation phrase is rejected once the release is public.
['Not yet released.', 'Prepared for the next release.', 'Prepared for public release.', 'This describes the next release.',
 'Prepared v1.2.11.', 'Prepared 1.2.11.', 'v1.2.11 is prepared.', 'v1.2.11 prepared.'].each_with_index do |text, i|
  rows << ["phrase-#{i + 1}", :S, RM, nil, text, 'README has preparation wording']
end
# Every value of the public record must be matched whole in its STATUS section: changed, extended and prefixed.
NEW.each do |k, value|
  next if %w[version build].include?(k)
  digits = value =~ /\A\d+\z/
  other = digits ? value.tr('0-9', '1-90') : value.tr('0-9a-f', '1-9a-f0')
  [other, value + (digits ? '7' : 'a'), (digits ? '7' : 'a') + value].each_with_index do |changed, i|
    rows << ["status-#{k}-#{i}", :S, ST, needle(NEW, k), needle(NEW, k).sub(value) { changed }, "STATUS record for v1.2.10 does not contain #{k}"]
  end
end
# Values of the second record that equal the first one's, field by field.
%w[commit tagless_run tagged_run release_id published_at zip_asset_id sha_asset_id zip_sha256 sidecar_sha256 cask_commit].each do |k|
  rows << ["same-#{k}", :S, RD, %("#{k}": "#{NEW[k]}"), %("#{k}": "#{OLD[k]}"), "#{k} is the same in both records"]
end
# Swapping two values that share a role pair puts each beside the other's label.
[%w[tagged_run tagless_run], %w[zip_sha256 sidecar_sha256], %w[zip_sha256 tagless_zip_sha256], %w[zip_asset_id sha_asset_id],
 %w[zip_bytes sidecar_bytes], %w[host_cdhash widget_cdhash], %w[commit tag_object]].each do |a, b|
  na = needle(NEW, a)
  nb = needle(NEW, b)
  swap_values = lambda do |text|
    raise Drift, "#{na} or #{nb} is not in STATUS" unless text.include?(na) && text.include?(nb)
    text.sub(na) { "\u0001" }.sub(nb) { "\u0002" }.sub("\u0001") { na.sub(NEW[a]) { NEW[b] } }.sub("\u0002") { nb.sub(NEW[b]) { NEW[a] } }
  end
  rows << ["tie-#{a}-#{b}", :S, ST, swap_values, nil, ["does not tie #{a} to its label", "does not tie #{b} to its label"]]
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
hook_tmp="$temp_root/hook-tmp"
zero="$(printf '0%.0s' $(seq 1 40))"
mkdir -p "$repo/scripts/release" "$hook_tmp"
ruby "$engine" "$ROOT" "$temp_root/rows" fixture "$repo"
cp "$CHECKER" "$repo/scripts/release/"
git() { env -u GIT_DIR -u GIT_WORK_TREE git -C "$repo" -c user.name=t -c user.email=t@example.invalid "$@"; }
git init -q
git symbolic-ref HEAD refs/heads/main
git add -A
git commit -qm base
git update-ref refs/remotes/origin/main "$(git rev-parse HEAD)"

# branch_commit BRANCH [FROM]: commit the work tree on a new branch, print its sha, return to main.
branch_commit() {
  git checkout -q -b "$1" "${2:-main}"
  git add -A
  git commit -qm "$1"
  git rev-parse HEAD
  git checkout -q -f main
}
# ref NAME SHA [REMOTE_SHA]: one line of the hook's stdin for a branch; tagref NAME SHA for a tag.
ref() { printf 'refs/heads/%s %s refs/heads/%s %s' "$1" "$2" "$1" "${3:-$zero}"; }
tagref() { printf 'refs/tags/%s %s refs/tags/%s %s' "$1" "$2" "$1" "$zero"; }
# hook_case NAME RC SUBSTRING STDIN...: run the hook in the repository; SUBSTRING '' means no output at all.
# HOOK_ENV holds NAME=value words for the hook and HOOK_BIN another copy of it. The hook gets its own TMPDIR,
# which must be empty afterwards.
hook_case() {
  local name="$1" want="$2" substring="$3" status=0 output
  shift 3
  # shellcheck disable=SC2086
  output="$(cd "$repo" && printf '%s\n' "$@" | env -u GIT_DIR TMPDIR="$hook_tmp" ${HOOK_ENV:-} "${HOOK_BIN:-$HOOK}" origin ssh://example.invalid/x.git 2>&1)" || status=$?
  [[ "$status" -eq "$want" ]] || fail "hook $name: exit $status, wanted $want: $output"
  [[ -z "$(ls -A "$hook_tmp")" ]] || fail "hook $name: left temporary files: $(ls -A "$hook_tmp")"
  if [[ -z "$substring" ]]; then
    [[ -z "$output" ]] || fail "hook $name: expected no output: $output"
  else
    grep -F -- "$substring" <<<"$output" >/dev/null || fail "hook $name: output lacks '$substring': $output"
  fi
}

echo 'An extra README line.' >> "$repo/README.md"
ok="$(branch_commit ok)"
hook_case 'passing contract change' 0 'release contract passed' "$(ref ok "$ok")"
[[ ! -x /usr/bin/git ]] || HOOK_ENV=PATH=/usr/bin:/bin hook_case 'minimal PATH' 0 'release contract passed' "$(ref ok "$ok")"
# A Ruby that does not run `-e 1` is passed over for the next candidate.
printf '#!/bin/sh\nexit 1\n' > "$temp_root/broken-ruby"
chmod 755 "$temp_root/broken-ruby"
HOOK_ENV="NEEDLBAR_RUBY=$temp_root/broken-ruby" hook_case 'broken Ruby candidate' 0 'release contract passed' "$(ref ok "$ok")"

sed 's#releases/download/v1.2.10/#releases/download/v1.2.9/#' "$repo/README.md" > "$temp_root/bad-readme" && cp "$temp_root/bad-readme" "$repo/README.md"
bad="$(branch_commit bad)"
hook_case 'violation' 1 'download links name v1.2.9; the public release is v1.2.10' "$(ref bad "$bad")"
hook_case 'violation names the ref' 1 "pre-push: release contract failed for refs/heads/bad (${bad:0:7}). Fix it, or skip once with git push --no-verify." "$(ref bad "$bad")"
HOOK_ENV=NEEDLBAR_SKIP_RELEASE_CONTRACT=1 hook_case 'skip variable' 0 '' "$(ref bad "$bad")"

# The checker that runs is the pushed commit's own copy, not the one in the work tree.
printf 'warn "stub checker ran"\nexit 1\n' > "$repo/scripts/release/release-contract.rb"
stub="$(branch_commit stub)"
hook_case 'checker taken from the pushed commit' 1 'stub checker ran' "$(ref stub "$stub")"

# Several refs in one push: a later success or failure never hides an earlier violation.
git tag -a v1.2.12 -m t main
mismatch="$(git rev-parse v1.2.12)"
hook_case 'violation then passing ref' 1 'failed for refs/heads/bad' "$(ref bad "$bad")" "$(ref ok "$ok")"
hook_case 'passing ref then violation' 1 'failed for refs/heads/bad' "$(ref ok "$ok")" "$(ref bad "$bad")"
hook_case 'violation then tag mismatch, first' 1 'failed for refs/heads/bad' "$(ref bad "$bad")" "$(tagref v1.2.12 "$mismatch")"
hook_case 'violation then tag mismatch, second' 1 'tag v1.2.12 does not match the plist version 1.2.10' "$(ref bad "$bad")" "$(tagref v1.2.12 "$mismatch")"
hook_case 'two passing refs' 0 'release contract passed' "$(ref ok "$ok")" "$(ref ok "$ok")"

echo 'all: ;' > "$repo/Makefile"
other="$(branch_commit other)"
hook_case 'unrelated change, new branch' 0 '' "$(ref other "$other")"
hook_case 'deleted branch' 0 '' "(delete) $zero refs/heads/other $other"
# The known remote tip is the base: a change that touches nothing the contract reads is skipped even on
# top of a violating branch, while the same commit against origin/main (which lacks the violation) is checked.
git checkout -q -b child bad
echo 'all: ;' > "$repo/Makefile"
git add -A
git commit -qm child
child="$(git rev-parse HEAD)"
git checkout -q -f main
hook_case 'known remote tip' 0 '' "$(ref child "$child" "$bad")"
hook_case 'same push without a remote tip' 1 'download links name v1.2.9' "$(ref child "$child")"
git update-ref refs/remotes/origin/HEAD "$bad"
hook_case 'new branch against origin/HEAD' 0 '' "$(ref child "$child")"
git update-ref -d refs/remotes/origin/HEAD

# A branch from before the contract is skipped; a tag at such a commit fails.
git checkout -q --orphan old
git rm -rqf .
echo old > "$repo/a.txt"
git add -A
git commit -qm old
old="$(git rev-parse HEAD)"
git checkout -q -f main
hook_case 'commit without the checker' 0 '' "$(ref old "$old")"
git tag -a v1.0.0 -m t "$old"
hook_case 'tag at a commit without the checker' 1 'cannot check refs/tags/v1.0.0' "$(tagref v1.0.0 "$(git rev-parse v1.0.0)")"

# Tags: every v* tag is checked, whatever follows the v; other tags are not.
hook_case 'tag not matching the plist' 1 'tag v1.2.12 does not match the plist version 1.2.10' "$(tagref v1.2.12 "$mismatch")"
git tag -a vnext -m t main
hook_case 'tag v followed by a letter' 1 'tag vnext does not match the plist version 1.2.10' "$(tagref vnext "$(git rev-parse vnext)")"
git tag -a scratch -m t main
hook_case 'tag that is not a version' 0 '' "$(tagref scratch "$(git rev-parse scratch)")"
hook_case 'deleted tag' 0 '' "(delete) $zero refs/tags/v1.2.12 $mismatch"
git tag v1.2.30 'main^{tree}'
hook_case 'tag that is not a commit' 1 'is not a commit' "$(tagref v1.2.30 "$(git rev-parse v1.2.30)")"

# A check that cannot run fails a tag push and only notes a branch push.
git rm -q README.md
noreadme="$(branch_commit noreadme)"
git tag -a v1.2.31 -m t "$noreadme"
hook_case 'tag whose commit cannot be archived' 1 'cannot check refs/tags/v1.2.31: could not read' "$(tagref v1.2.31 "$(git rev-parse v1.2.31)")"
hook_case 'branch whose commit cannot be archived' 0 'could not read' "$(ref noreadme "$noreadme")"
HOOK_ENV=TMPDIR=/nonexistent hook_case 'tag without a temporary directory' 1 'could not make a temporary directory' "$(tagref v1.2.12 "$mismatch")"
HOOK_ENV=TMPDIR=/nonexistent hook_case 'branch without a temporary directory' 0 'could not make a temporary directory' "$(ref ok "$ok")"
# shellcheck disable=SC2016 # the ${...} is hook source text, not ours
sed 's#^for candidate in .*; do$#for candidate in "${NEEDLBAR_RUBY:-}"; do#' "$HOOK" > "$temp_root/hook-no-ruby"
chmod 755 "$temp_root/hook-no-ruby"
HOOK_BIN="$temp_root/hook-no-ruby" hook_case 'tag without Ruby' 1 'no working ruby found' "$(tagref v1.2.12 "$mismatch")"
HOOK_BIN="$temp_root/hook-no-ruby" hook_case 'branch without Ruby' 0 'no working ruby found' "$(ref ok "$ok")"
HOOK_BIN="$temp_root/hook-no-ruby" hook_case 'unrelated branch without Ruby' 0 '' "$(ref other "$other")"

ruby "$engine" "$ROOT" "$temp_root/rows" fixture "$repo" prepared
prep="$(branch_commit prep)"
git tag -a v1.2.11 -m t "$prep"
hook_case 'matching tag on a prepared tree' 0 'release contract passed' "$(tagref v1.2.11 "$(git rev-parse v1.2.11)")"

echo 'release contract tests passed'
