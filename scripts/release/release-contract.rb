# Checks that the public release record, README, STATUS, release notes, plists and release workflow
# tell one story. It compares values; the only wording it pins is the short lists below.
#
# Usage: ruby release-contract.rb [--root DIR] [--tag vX.Y.Z]
#   --root  tree to check (default: the repository this script is in)
#   --tag   also require that this tag may be pushed: it equals v<plist version>, which has no record yet
# Exit 0 passed, 1 violations (one `release contract: ...` line each), 2 usage error.
# State comes only from the plist and the newest record: settled (plist equals the public release)
# or prepared (plist is newer). It runs on Ruby 2.6, the one on a stock Mac, so no newer syntax.
require 'json'
require 'digest'

module ReleaseContract
  REPO = 'taejunoh/needlbar'.freeze
  ZIP = 'Needlbar-macos-arm64.zip'.freeze
  TEAM = '3BMF4LM6TM'.freeze
  DATA = 'docs/releases/public-releases.json'.freeze
  V = '\d+\.\d+\.\d+'.freeze
  PLISTS = ['Resources/Info.plist', 'WidgetExtension/NeedlbarWidgetExtension-Info.plist'].freeze

  # field => [evidence key, format, required]. The order is the order of the written file.
  FIELDS = {
    'version' => ['VERSION', /\A#{V}\z/, true], 'build' => ['BUILD', /\A[1-9]\d*\z/, true],
    'commit' => ['G', /\A[0-9a-f]{40}\z/, true], 'tag_object' => ['TAG_OBJECT', /\A[0-9a-f]{40}\z/, false],
    'tagless_run' => ['TAGLESS_RUN', /\A\d+\z/, true], 'tagged_run' => ['TAGGED_RUN', /\A\d+\z/, true], 'ci_run' => ['CI_RUN', /\A\d+\z/, false],
    'release_id' => ['RELEASE_ID', /\A\d+\z/, true],
    'published_at' => ['PUBLISHED_AT', /\A\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ\z/, true],
    'zip_asset_id' => ['ZIP_ASSET_ID', /\A\d+\z/, true], 'sha_asset_id' => ['SHA_ASSET_ID', /\A\d+\z/, true],
    'zip_bytes' => ['ZIP_BYTES', /\A\d+\z/, true], 'sidecar_bytes' => ['SIDECAR_BYTES', /\A\d+\z/, true],
    'zip_sha256' => ['ZIP_SHA', /\A[0-9a-f]{64}\z/, true], 'sidecar_sha256' => ['SIDECAR_SHA', /\A[0-9a-f]{64}\z/, true],
    'tagless_zip_sha256' => ['TAGLESS_ZIP_SHA', /\A[0-9a-f]{64}\z/, false],
    'host_cdhash' => ['CDHASH_HOST', /\A[0-9a-f]{40}\z/, false], 'widget_cdhash' => ['CDHASH_WIDGET', /\A[0-9a-f]{40}\z/, false],
    'cask_commit' => ['CASK_COMMIT', /\A[0-9a-f]{7,40}\z/, true]
  }.freeze
  # Two releases must never share these; a copied record is the usual mistake.
  DISTINCT = %w[commit tagless_run tagged_run release_id published_at zip_asset_id sha_asset_id
                zip_sha256 sidecar_sha256 cask_commit].freeze
  # Each names the version it is about; a stale one is a stale README. The v and Markdown emphasis
  # or backticks around the version are optional, so `1.2.1` and **v1.2.1** are still caught.
  VP = "[*_`]*v?(#{V})[*_`]*".freeze
  CLAIMS = [/Download Needlbar #{VP}/i, /Needlbar #{VP} is publicly available/i, /install the public #{VP}/i,
            /public #{VP} ZIP/i, /from the #{VP} GitHub Release/i, /distribution is #{VP}/i].freeze
  PREPARATION = /not yet released|prepared for (?:the next|public) release|describes the next release|prepared v?#{V}|v?#{V} (?:is )?prepared/i
  NEGATION = /\b(?:never|not|no|cannot|can't|without|doesn't|don't|won't|isn't)\b/i
  # Promises the README must keep making, and overclaims it and the notes must never make.
  REQUIRED = {
    'the Cursor privacy boundary' => /does not use Cursor credentials/i,
    'the Claude credentials statement' => /reads no Claude credentials/i,
    "the Anthropic terms section" => /\#{2,3} [^#]{0,60}Anthropic's terms/i,
    'the not-endorsed statement' => /not (?:made, )?endorsed\b[^.]*\bAnthropic/i,
    'the not-affiliated statement' => /not affiliated with Anthropic/i,
    'the native macOS 14 acceptance caveat' => /native[^.]{0,80}macOS 14[^.]{0,120}acceptance[^.]{0,40}(?:pending|require|unverified)/i
  }.freeze
  FORBIDDEN = {
    'Claude authentication recovery' => /Claude.{0,80}(?:auth(?:entication)? recovery|reauthentication|automatic(?:ally)? renew)|automatic(?:ally)? renews? Claude auth/i,
    'native macOS 14 acceptance passed' => /macOS 14[^.\n]{0,60}acceptance (?:passed|is complete)/i
  }.freeze

  # Values that can be swapped must sit with their own label in one sentence: [field, label, may lack any label].
  TIES = [[['tagged_run', /\btagged\b/i], ['tagless_run', /\btagless\b/i]],
          [['zip_sha256', /\bZIP\b/i], ['sidecar_sha256', /\b(?:sidecar|checksum)\b/i]],
          [['zip_sha256', /\bpublic\b/i, true], ['tagless_zip_sha256', /\btagless\b/i]],
          [['zip_asset_id', /\bZIP\b/i], ['sha_asset_id', /\b(?:sidecar|checksum)\b/i]],
          [['zip_bytes', /\bZIP\b/i], ['sidecar_bytes', /\b(?:sidecar|checksum)\b/i]],
          [['host_cdhash', /\bhost\b/i], ['widget_cdhash', /\bwidget\b/i]],
          [['commit', /\bG\b/i], ['tag_object', /\btag object\b/i]]].freeze

  class Stop < StandardError; end

  def self.ver(text)
    text.split('.').map(&:to_i)
  end

  # Rules D1 to D3. Returns messages without the `release contract: ` prefix.
  def self.data_errors(records)
    errors = []
    records.each_with_index do |r, i|
      name = "#{DATA}: record #{r['version'] || i}"
      (r.keys - FIELDS.keys).each { |k| errors << "#{name} has an unknown field #{k}" }
      FIELDS.each do |k, (_, format, required)|
        if r[k].nil? then errors << "#{name} lacks #{k}" if required
        elsif !(r[k].is_a?(String) && r[k] =~ format) then errors << "#{name} #{k} is malformed: #{r[k].inspect}"
        end
      end
    end
    return errors unless errors.empty?
    records.each do |r|
      sidecar = Digest::SHA256.hexdigest("#{r['zip_sha256']}  #{ZIP}\n")
      next if r['sidecar_sha256'] == sidecar && r['sidecar_bytes'] == (64 + 2 + ZIP.size + 1).to_s
      errors << "#{DATA}: v#{r['version']} sidecar_sha256 is not the digest of a sidecar naming zip_sha256"
    end
    return errors unless records.size == 2
    old, new = records
    errors << "#{DATA}: versions must ascend (v#{old['version']} then v#{new['version']})" unless (ver(old['version']) <=> ver(new['version'])) == -1
    errors << "#{DATA}: build #{new['build']} of v#{new['version']} is not higher than build #{old['build']} of v#{old['version']}" unless new['build'].to_i > old['build'].to_i
    DISTINCT.each { |k| errors << "#{DATA}: #{k} is the same in both records" if old[k] == new[k] }
    errors
  end

  def self.read(root, path)
    file = File.join(root, path)
    raise Stop, "missing file: #{path}" unless File.file?(file)
    File.read(file, encoding: 'UTF-8').scrub.gsub(/\r\n?/, "\n")
  end

  # Sentences and list items, whitespace collapsed; a negation or a label must sit in the same one.
  def self.sentences(text)
    text.split(/(?<=[.!?])\s+|\n\s*\n|\n[ \t]*(?:[-*+]|\d+\.|#+)[ \t]/).map { |s| s.gsub(/\s+/, ' ') }
  end

  def self.plist(root, path)
    text = read(root, path).gsub(/<!--.*?(?:-->|\z)/m, '')
    %w[CFBundleShortVersionString CFBundleVersion].map do |key|
      found = text.scan(%r{<key>#{key}</key>\s*<string>([^<]*)</string>}).flatten
      raise Stop, "#{path} has #{found.size} values for #{key}" unless found.size == 1
      found[0]
    end
  end

  # The values of one STATUS record that its section must hold as whole tokens.
  def self.status_tokens(r)
    own = ->(s) { /(?<![0-9A-Za-z])#{Regexp.escape(s)}(?![0-9A-Za-z])/ }
    tokens = {}
    (FIELDS.keys - %w[version build zip_bytes sidecar_bytes]).each { |k| tokens[k] = own.call(r[k]) if r[k] }
    %w[zip_bytes sidecar_bytes].each { |k| tokens[k] = /(?<!\d)#{r[k]} bytes\b/ }
    tokens['version and build'] = %r{(?<![\d.])#{Regexp.escape(r['version'])}\s*/\s*#{r['build']}(?!\d)}
    tokens['release URL'] = /#{Regexp.escape("https://github.com/#{REPO}/releases/tag/v#{r['version']}")}(?![\d.]*\d)/
    tokens['team ID'] = own.call(TEAM)
    tokens
  end

  def self.status_errors(status, records)
    errors = []
    heads = status.scan(/^## \d{4}-\d\d-\d\d v(#{V}) public artifact verified[ \t]*$/).flatten
    newest = heads.max_by { |v| ver(v) }
    last = records.last['version']
    errors << "STATUS records v#{newest} as public, but #{DATA} ends at v#{last}" if newest && (ver(newest) <=> ver(last)) == 1
    records.each do |r|
      v = r['version']
      count = heads.count(v)
      (errors << "STATUS has #{count.zero? ? 'no' : count} public record section#{'s' if count > 1} for v#{v}"; next) unless count == 1
      section = status[/^## \d{4}-\d\d-\d\d v#{Regexp.escape(v)} public artifact verified[ \t]*\n(.*?)(?=^## |\z)/m, 1]
      tokens = status_tokens(r)
      tokens.each do |k, re|
        errors << "STATUS record for v#{v} does not contain #{k}#{r[k] ? " #{r[k]}" : ''}" unless section =~ re
      end
      errors.concat(tie_errors(section, r, tokens))
    end
    errors
  end

  # The nearest label before a value, in its own sentence, must be its own and not its twin's.
  def self.tie_errors(section, r, tokens)
    errors = []
    TIES.each do |pair|
      pair.each_with_index do |(field, label, lenient), i|
        next unless r[field] && section =~ tokens[field]
        twin = pair[1 - i][1]
        tied = sentences(section).any? do |sentence|
          starts = []
          sentence.scan(tokens[field]) { starts << $~.begin(0) }
          starts.any? do |at|
            mine = sentence[0, at].rindex(label)
            other = sentence[0, at].rindex(twin)
            mine ? (other.nil? || mine > other) : (lenient && other.nil?)
          end
        end
        errors << "STATUS record for v#{r['version']} does not tie #{field} to its label (#{label.source.gsub('\\b', '')})" unless tied
      end
    end
    errors
  end

  # Returns [errors, summary]; the summary is nil when the data cannot be trusted.
  def self.check(root, tag)
    data = JSON.parse(read(root, DATA))
    records = data['releases'] if data.is_a?(Hash) && data['schema'] == 1
    raise Stop, "#{DATA}: schema must be 1 and releases must list one or two records" unless records.is_a?(Array) && (1..2).cover?(records.size) && records.all? { |r| r.is_a?(Hash) }
    errors = data_errors(records)
    return [errors, nil] unless errors.empty?
    pub = records.last
    pv = pub['version']
    host, widget = PLISTS.map { |p| plist(root, p) }
    errors << "host and widget plists disagree: #{host.join(' build ')} and #{widget.join(' build ')}" unless host == widget
    sv, sb = host
    raise Stop, "plist version #{sv.inspect} or build #{sb.inspect} is malformed" unless sv =~ /\A#{V}\z/ && sb =~ /\A[1-9]\d*\z/
    order = ver(sv) <=> ver(pv)
    state = %w[settled prepared invalid][order]
    errors << "plist build #{sb} differs from build #{pub['build']} of public v#{pv}" if order.zero? && sb != pub['build']
    errors << "build #{sb} is not higher than build #{pub['build']} of public v#{pv}; v#{sv} needs a new build number" if order == 1 && sb.to_i <= pub['build'].to_i
    errors << "plist version #{sv} is lower than the public release v#{pv}" if order == -1
    if tag
      errors << "tag #{tag} does not match the plist version #{sv}" unless tag == "v#{sv}"
      errors << "v#{sv} already has a public record; a tag is never moved or reused" unless state == 'prepared'
    end
    bodies = read(root, '.github/workflows/release.yml').scan(/^[ \t]*body_path:[ \t]*["']?([^\s#"']+)["']?[ \t]*(?:#.*)?$/).flatten
    notes = "docs/releases/v#{sv}.md"
    errors << "release.yml body_path is #{bodies.empty? ? 'missing' : bodies.join(', ')}; expected #{notes}" unless bodies == [notes]
    notes_text = File.file?(File.join(root, notes)) ? read(root, notes) : nil
    errors << "release notes are missing: #{notes}" if notes_text.nil?
    errors << "#{notes} is empty" if notes_text && notes_text.strip.empty?
    errors << "#{notes} still has an @@ token" if notes_text && notes_text.include?('@@')
    errors.concat(readme_errors(read(root, 'README.md'), records, state, notes, notes_text))
    errors.concat(status_errors(read(root, 'docs/STATUS.md'), records))
    [errors, "public v#{pv} build #{pub['build']}, tree v#{sv} build #{sb} (#{state})"]
  end

  def self.readme_errors(readme, records, state, notes, notes_text)
    errors = []
    pv = records.last['version']
    readme = readme.gsub(/<!--.*?(?:-->|\z)/m, '') # a link or promise in a hidden comment (even an unclosed one) does not count
    flat = readme.gsub(/\s+/, ' ')
    linked = readme.scan(%r{releases/download/v(#{V})/}).flatten.uniq.sort_by { |v| ver(v) }
    if linked.empty? then errors << 'README has no versioned download link'
    elsif linked.size > 1 then errors << "README download links name more than one version: #{linked.map { |v| "v#{v}" }.join(', ')}"
    elsif linked != [pv]
      errors << (records.any? { |r| r['version'] == linked[0] } ?
        "README download links name v#{linked[0]}; the public release is v#{pv}" :
        "README links to v#{linked[0]}, which has no public record in #{DATA} (latest is v#{pv})")
    end
    [ZIP, "#{ZIP}.sha256"].each do |asset|
      url = "https://github.com/#{REPO}/releases/download/v#{pv}/#{asset}"
      errors << "README has no download link for #{asset} at v#{pv}" unless readme =~ /#{Regexp.escape(url)}(?![.\w])/
    end
    CLAIMS.each { |re| flat.scan(re) { errors << "README says #{$~[0].inspect}; the public release is v#{pv}" unless $~[1] == pv } }
    errors << "README does not say that Needlbar v#{pv} is publicly available" unless flat.scan(CLAIMS[1]).flatten.include?(pv)
    errors << "README has preparation wording (#{$~[0].inspect}) although v#{pv} is public" if state == 'settled' && flat =~ PREPARATION
    REQUIRED.each { |name, re| errors << "README no longer has #{name} (#{re.source})" unless flat =~ re }
    { 'README' => readme, notes => notes_text.to_s }.each do |where, text|
      sentences(text).reject { |sentence| sentence =~ NEGATION }.each do |sentence|
        FORBIDDEN.each { |name, re| (m = sentence.match(re)) && errors << "#{where} claims #{name}: #{m[0].inspect}" }
      end
    end
    errors
  end

  def self.main(argv)
    root = File.expand_path('../..', __dir__)
    tag = nil
    args = argv.dup
    while (arg = args.shift)
      value = args.shift
      if arg == '--root' && value then root = value
      elsif arg == '--tag' && value then tag = value
      else
        warn 'usage: ruby release-contract.rb [--root DIR] [--tag vX.Y.Z]'
        return 2
      end
    end
    errors, summary = begin
      check(root, tag)
    rescue Stop => e
      [[e.message], nil]
    rescue JSON::ParserError => e
      [["#{DATA} is not valid JSON (#{e.message[0, 80]})"], nil]
    end
    if errors.empty?
      puts "release contract passed: #{summary}"
      return 0
    end
    errors.each { |e| warn "release contract: #{e}" }
    1
  end
end

exit(ReleaseContract.main(ARGV)) if File.expand_path($PROGRAM_NAME) == File.expand_path(__FILE__)
