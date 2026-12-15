# Turns the GitHub release JSON into KEY=value evidence lines.
#
# Usage: ruby release-evidence.rb RELEASE_JSON [TAG]
#   RELEASE_JSON  output of: gh api repos/OWNER/REPO/releases/tags/TAG > RELEASE_JSON
#   TAG           optional (or env NEEDLBAR_RELEASE_TAG); when given, tag_name must equal it
# Exits non-zero, naming the problem, if the release is a draft or prerelease, does not have exactly
# the two expected assets, or a field is missing.
EXPECTED_ASSETS = %w[Needlbar-macos-arm64.zip Needlbar-macos-arm64.zip.sha256].freeze

def usage_abort(message)
  warn 'usage: ruby release-evidence.rb RELEASE_JSON [TAG]'
  abort "release-evidence: #{message}"
end

require 'json'
usage_abort('expected RELEASE_JSON as the first argument') if ARGV.empty? || ARGV.size > 2
path = ARGV[0]
tag = ARGV[1] || ENV['NEEDLBAR_RELEASE_TAG']
usage_abort("file not found: #{path}") unless File.file?(path)

release = begin
  JSON.parse(File.read(path, encoding: 'UTF-8'))
rescue JSON::ParserError => e
  abort "release-evidence: #{path} is not valid JSON (#{e.message[0, 80]})"
end
abort "release-evidence: #{path} is not a release object (is it the output of gh api .../releases/tags/TAG?)" unless release.is_a?(Hash)

def field(hash, key, where)
  value = hash[key]
  abort "release-evidence: missing field #{key.inspect} in #{where}" if value.nil?
  value
end

if tag && field(release, 'tag_name', 'the release') != tag
  abort "release-evidence: release tag_name is #{release['tag_name'].inspect}, expected #{tag.inspect}"
end
abort 'release-evidence: release is a draft or prerelease' if release['draft'] || release['prerelease']
list = field(release, 'assets', 'the release')
abort 'release-evidence: assets is not a list' unless list.is_a?(Array)
assets = list.to_h { |asset| [field(asset, 'name', 'an asset'), asset] }
unless assets.keys.sort == EXPECTED_ASSETS
  abort "release-evidence: unexpected assets #{assets.keys.sort} (expected #{EXPECTED_ASSETS})"
end
zip = assets.fetch(EXPECTED_ASSETS[0])
sidecar = assets.fetch(EXPECTED_ASSETS[1])
published = field(release, 'published_at', 'the release')
puts "RELEASE_ID=#{field(release, 'id', 'the release')}"
puts "PUBLISHED_AT=#{published}"
puts "RELEASE_DATE=#{published[0, 10]}"
puts "ZIP_ASSET_ID=#{field(zip, 'id', EXPECTED_ASSETS[0])}"
puts "SHA_ASSET_ID=#{field(sidecar, 'id', EXPECTED_ASSETS[1])}"
puts "ZIP_BYTES=#{field(zip, 'size', EXPECTED_ASSETS[0])}"
puts "SIDECAR_BYTES=#{field(sidecar, 'size', EXPECTED_ASSETS[1])}"
puts "ZIP_DIGEST=#{field(zip, 'digest', EXPECTED_ASSETS[0])}"
puts "SIDECAR_DIGEST=#{field(sidecar, 'digest', EXPECTED_ASSETS[1])}"
