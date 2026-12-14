#!/usr/bin/env ruby
# G1 release gate summary: Claude /usage attempt cadence from the unified log.
#
# Usage: ruby g1-summary.rb --capture-start ISO8601 file.ndjson [file2.ndjson ...]
#   --capture-start  when the log capture began (UTC or with an offset), for example 2026-12-10T02:58:00Z;
#                    or set NEEDLBAR_G1_CAPTURE_START
#   file.ndjson      `log show --style ndjson` or `log stream --style ndjson` output holding
#                    `quotaRefresh ...` event messages
# Rules (edit TRIGGERS and the constants when the gate changes): only known triggers; a non-manual
# start at least 300 s after the previous start; after a non-manual completion with an outcome other
# than success, the next non-manual start at least 300 s after it; at least 8 h of coverage that
# includes one clock hour with zero starts.
# Exit: 0 rules hold and coverage met, 2 bad input, 3 rule violation, 4 rules hold but coverage short.
require 'json'
require 'time'
require 'set'

TRIGGERS = %w[startup manual windowReset automaticResumed dashboardOpened].freeze
MIN_GAP = 300
MIN_COVERAGE_H = 8.0
USAGE = 'usage: ruby g1-summary.rb --capture-start ISO8601 file.ndjson [file2.ndjson ...]'

def bad_input(message)
  warn USAGE
  warn "g1-summary: #{message}"
  exit 2
end

args = ARGV.dup
if args.include?('-h') || args.include?('--help')
  puts USAGE
  exit 0
end
start_text = ENV['NEEDLBAR_G1_CAPTURE_START']
if (i = args.index('--capture-start'))
  start_text = args[i + 1]
  bad_input('--capture-start needs a value') if start_text.nil?
  args.slice!(i, 2)
end
bad_input('--capture-start (or NEEDLBAR_G1_CAPTURE_START) is required') if start_text.nil? || start_text.empty?
capture_start = begin
  Time.iso8601(start_text).utc
rescue ArgumentError
  bad_input("--capture-start #{start_text.inspect} is not an ISO 8601 time like 2026-12-10T02:58:00Z")
end
bad_input('no ndjson files given') if args.empty?
args.each { |path| bad_input("file not found: #{path}") unless File.file?(path) }

seen = Set.new
events = []
file_times = [capture_start]
args.each do |path|
  file_times << File.mtime(path).utc
  File.foreach(path) do |line|
    line = line.strip
    next unless line.start_with?('{')
    obj = begin JSON.parse(line) rescue next end
    next unless obj.is_a?(Hash)
    msg = obj['eventMessage']
    ts = obj['timestamp']
    next unless msg.is_a?(String) && ts.is_a?(String) && msg.start_with?('quotaRefresh ')
    next unless seen.add?([ts, msg])
    kv = msg.split(' ')[1..].map { |t| t.split('=', 2) }.select { |p| p.size == 2 }.to_h
    time = begin Time.strptime(ts, '%Y-%m-%d %H:%M:%S.%N%z').utc rescue (Time.parse(ts).utc rescue next) end
    events << { time: time, kv: kv }
  end
end
events.sort_by! { |e| e[:time] }

violations = []
starts = events.select { |e| e[:kv]['phase'] == 'started' }
completions = events.select { |e| e[:kv]['phase'] == 'completed' }
fmt = ->(t) { t.utc.strftime('%Y-%m-%dT%H:%M:%SZ') }

starts.each do |e|
  t = e[:kv]['trigger']
  violations << "unknown trigger #{t.inspect} at #{fmt.(e[:time])}" unless TRIGGERS.include?(t)
end

prev_start = nil
last_bad_completion = nil
starts.each do |e|
  t = e[:kv]['trigger']
  nonmanual = t != 'manual'
  if nonmanual
    if prev_start && (e[:time] - prev_start[:time]) < MIN_GAP
      violations << format('non-manual start %s trigger=%s only %.1fs after previous start %s (%s)',
                           fmt.(e[:time]), t, e[:time] - prev_start[:time], fmt.(prev_start[:time]), prev_start[:kv]['trigger'])
    end
    # most recent non-manual non-success completion that finished before this start
    bad = completions.select do |c|
      c[:kv]['trigger'] != 'manual' && c[:kv]['outcome'] != 'success' && c[:time] <= e[:time]
    end.last
    if bad && (e[:time] - bad[:time]) < MIN_GAP
      violations << format('non-manual start %s trigger=%s only %.1fs after non-success completion %s (%s outcome=%s)',
                           fmt.(e[:time]), t, e[:time] - bad[:time], fmt.(bad[:time]), bad[:kv]['trigger'], bad[:kv]['outcome'])
    end
  end
  prev_start = e
end

all_times = events.map { |e| e[:time] } + file_times
first_t = all_times.min
last_t = all_times.max
coverage_h = (last_t - first_t) / 3600.0

# Clock hours (UTC) fully inside the span that have zero starts.
start_hours = starts.map { |e| e[:time].utc.strftime('%Y-%m-%dT%H') }.to_set
empty_hours = []
h = Time.utc(first_t.year, first_t.month, first_t.day, first_t.hour)
h += 3600 if h < first_t
while h + 3600 <= last_t
  empty_hours << h unless start_hours.include?(h.strftime('%Y-%m-%dT%H'))
  h += 3600
end

TRIGGERS.each { |t| puts "G1_STARTS_#{t.upcase}=#{starts.count { |e| e[:kv]['trigger'] == t }}" }
puts "G1_STARTS_TOTAL=#{starts.size}"
completions.group_by { |e| e[:kv]['outcome'].to_s }.map { |o, list| [o, list.size] }.sort.each { |o, n| puts "G1_COMPLETIONS_#{o.upcase}=#{n}" }
puts "G1_COMPLETIONS_TOTAL=#{completions.size}"
puts "G1_FIRST=#{fmt.(first_t)}"
puts "G1_LAST=#{fmt.(last_t)}"
puts format('G1_COVERAGE_HOURS=%.2f', coverage_h)
puts "G1_ZERO_START_HOURS=#{empty_hours.size}#{empty_hours.empty? ? '' : ' (' + empty_hours.map { |t| t.strftime('%H:00Z') }.join(',') + ')'}"
puts "G1_VIOLATIONS=#{violations.size}"
violations.each { |v| puts "GATE: #{v}" }

coverage_ok = coverage_h >= MIN_COVERAGE_H && !empty_hours.empty?
if coverage_h < MIN_COVERAGE_H
  puts "GATE: coverage #{format('%.2f', coverage_h)} h < #{MIN_COVERAGE_H} h" if violations.empty?
end
puts 'GATE: no clock hour with zero starts yet' if violations.empty? && coverage_h >= MIN_COVERAGE_H && empty_hours.empty?
exit(3) unless violations.empty?
exit(coverage_ok ? 0 : 4)
