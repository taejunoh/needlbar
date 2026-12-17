# Writes the public release record into docs/releases/public-releases.json from an evidence file.
#
# Usage: ruby record.rb EVIDENCE_ENV DATA_JSON
#   EVIDENCE_ENV  KEY=value lines, read like render.rb does (a later line wins)
#   DATA_JSON     the data file; the new record replaces the newest one when VERSION equals it (a
#                 rerun), is appended when VERSION is higher, and the newest two are kept
# The result must pass the data rules of release-contract.rb (D1 to D3) before anything is written.
# Fix the evidence file, never the data file.
require 'json'
require_relative 'release-contract'

def usage_abort(message)
  warn 'usage: ruby record.rb EVIDENCE_ENV DATA_JSON'
  abort "record: #{message}"
end

usage_abort('expected 2 arguments (EVIDENCE_ENV DATA_JSON)') unless ARGV.size == 2
env_path, data_path = ARGV
usage_abort("evidence file not found: #{env_path}") unless File.file?(env_path)
usage_abort("data file not found: #{data_path}") unless File.file?(data_path)

values = {}
File.readlines(env_path, chomp: true, encoding: 'UTF-8').each_with_index do |line, index|
  next if line.strip.empty? || line.start_with?('#')
  key, value = line.split('=', 2)
  abort "record: #{env_path}:#{index + 1} is not a KEY=value line" if value.nil?
  values[key] = value
end

fields = ReleaseContract::FIELDS
needed = fields.values.select { |_, _, required| required }.map(&:first) + %w[ZIP_DIGEST SIDECAR_DIGEST]
missing = needed.reject { |key| values.key?(key) && !values[key].empty? }
abort "record: no value for #{missing.join(', ')} in #{env_path}" unless missing.empty?
# release-evidence.rb prints the digests the registry reported; the measured ones must agree.
{ 'ZIP' => 'ZIP_SHA', 'SIDECAR' => 'SIDECAR_SHA' }.each do |name, sha|
  abort "record: #{sha} does not match #{name}_DIGEST" unless values["#{name}_DIGEST"] == "sha256:#{values[sha]}"
end

record = {}
fields.each { |name, (key, _, _)| record[name] = values[key] if values[key] && !values[key].empty? }
skipped = fields.reject { |name, (_, _, required)| required || record.key?(name) }.values.map(&:first)
data = begin
  JSON.parse(File.read(data_path, encoding: 'UTF-8'))
rescue JSON::ParserError => e
  abort "record: #{data_path} is not valid JSON (#{e.message[0, 80]})"
end
abort "record: #{data_path} is not a release data file (schema 1)" unless data.is_a?(Hash) && data['schema'] == 1 && data['releases'].is_a?(Array)

releases = data['releases']
latest = releases.last
if latest
  order = ReleaseContract.ver(record['version']) <=> ReleaseContract.ver(latest['version'])
  abort "record: VERSION #{record['version']} is not newer than v#{latest['version']}" if order == -1
  if order.zero?
    # A rerun may correct values, but G (a tag is never moved) and the release itself stay.
    %w[commit release_id].each do |name|
      abort "record: v#{record['version']} is already recorded with a different #{fields[name][0]}; a rerun keeps it" unless latest[name] == record[name]
    end
    releases.pop
  end
end
releases = (releases + [record]).last(2)
problems = ReleaseContract.data_errors(releases)
abort(problems.map { |problem| "record: #{problem}" }.join("\n")) unless problems.empty?

# Write beside the file and rename, so an interrupted run cannot leave half a data file.
temporary = "#{data_path}.tmp#{Process.pid}"
File.write(temporary, JSON.pretty_generate('schema' => 1, 'releases' => releases) + "\n")
File.rename(temporary, data_path)
puts "record: wrote v#{record['version']} build #{record['build']} to #{data_path}"
puts "record: left out #{skipped.join(', ')} (no value in #{env_path})" unless skipped.empty?
