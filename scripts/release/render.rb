# Fills a template from an evidence file.
#
# Usage: ruby render.rb EVIDENCE_ENV TEMPLATE OUTPUT
#   EVIDENCE_ENV  KEY=value lines (blank lines and # comments are ignored; a later line wins)
#   TEMPLATE      any text file; every @@KEY@@ in it must have a value in EVIDENCE_ENV
#   OUTPUT        file to write; it is written only when every token is filled
# Missing inputs and missing keys are reported by name. Fix the evidence file, never the template.

def usage_abort(message)
  warn 'usage: ruby render.rb EVIDENCE_ENV TEMPLATE OUTPUT'
  abort "render: #{message}"
end

usage_abort('expected 3 arguments (EVIDENCE_ENV TEMPLATE OUTPUT)') unless ARGV.size == 3
env_path, template_path, output_path = ARGV
usage_abort("evidence file not found: #{env_path}") unless File.file?(env_path)
usage_abort("template not found: #{template_path}") unless File.file?(template_path)

values = {}
File.readlines(env_path, chomp: true).each_with_index do |line, index|
  next if line.strip.empty? || line.start_with?('#')
  key, value = line.split('=', 2)
  abort "render: #{env_path}:#{index + 1} is not a KEY=value line" if value.nil?
  values[key] = value
end

template = File.read(template_path)
missing = template.scan(/@@([A-Z0-9_]+)@@/).flatten.uniq.reject { |key| values.key?(key) }
abort "render: no value for #{missing.join(', ')} in #{env_path}" unless missing.empty?

text = template.gsub(/@@([A-Z0-9_]+)@@/) { values.fetch(Regexp.last_match(1)) }
abort "render: an @@ token remains in #{template_path}" if text.include?('@@')
File.write(output_path, text)
