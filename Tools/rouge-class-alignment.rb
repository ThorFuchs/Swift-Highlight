# Aligns the bundled highlight.js token fixtures with Rouge output for the
# same sources and prints, per innermost scope, the Rouge classes that cover
# its characters. Used to choose HighlightClassScheme.rouge.
#
#   gem install rouge -v 4.7.0
#   ruby Tools/rouge-class-alignment.rb Tests/HighlightKitTests/Fixtures
#
# Run with LANG=C.UTF-8. Offsets are UTF-16 units, like the fixtures.
require "rouge"; require "json"
root = ARGV[0]; counts = Hash.new { |h,k| h[k] = Hash.new(0) }; missing = []
Dir.children(root).sort.each do |lang|
  lexer = Rouge::Lexer.find(lang) || Rouge::Lexer.find({"objectivec"=>"objective_c","dos"=>"batchfile","fsharp"=>"fsharp","leaf"=>nil}[lang].to_s)
  unless lexer; missing << lang; next; end
  Dir.glob(File.join(root, lang, "*.code.txt")).each do |f|
    code = File.read(f, encoding: "UTF-8"); tj = f.sub(".code.txt", ".tokens.json")
    next unless File.exist?(tj)
    units = []  # per utf16 unit -> rouge shortname
    lexer.lex(code).each do |tok, val|
      sn = tok.shortname
      val.each_char { |ch| (ch.ord > 0xFFFF ? 2 : 1).times { units << sn } }
    end
    JSON.parse(File.read(tj))["tokens"].each do |t|
      key = t["scopes"].last
      t["length"].times { |i| s = units[t["start"] + i]; counts[key][s.to_s.empty? ? "-" : s] += 1 if s }
    end
  end
end
STDERR.puts "no rouge lexer: #{missing.join(' ')}"
counts.sort_by { |k,v| -v.values.sum }.each { |k,v| tot=v.values.sum; puts "#{k} (#{tot}): " + v.sort_by{|_,n|-n}.first(5).map{|c,n| "#{c} #{(100.0*n/tot).round}%"}.join(", ") }
