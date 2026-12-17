# "Update maps" in one step (Dec 17). Takes the editor's "sends" (a db_query as_file dump, one JSON doc
# per line), applies every new one in order, re-exports the editor data, commits and pushes the game.
# Then prints exactly what's left for the two artifact calls (publish_files + db_write).
#
#   The whole routine (Claude):
#   1. db_query slug=afcb3c65-… collection=sends where={status:"sent"} as_file=true
#   2. ruby tools/mapeditor/update.rb <that file>
#   3. In parallel: publish_files (the FILES it prints, base_version = the artifact's live version),
#      db_write (the OPS it prints), and `gh run watch` on the deploy.
#
# Skips sends already applied (state.json "applied") and ones on hold (state.json "held": old Magdala /
# Tabor Trail sends waiting for Britain to say whether she still wants them).
require "json"; require "open3"; require "fileutils"
Encoding.default_external = Encoding::UTF_8; Encoding.default_internal = Encoding::UTF_8
ROOT = File.expand_path("../..", __dir__); Dir.chdir(ROOT)
OUT = "/home/claude/work/editor_out"
state = JSON.parse(File.read("tools/mapeditor/state.json"))
skip = (state["applied"] || []) + (state["held"] || [])
docs = File.readlines(ARGV[0] || abort("usage: update.rb <sends dump>")).filter_map { |l| JSON.parse(l) rescue nil }
todo = docs.select { |d| d.dig("data", "status") == "sent" && !skip.include?(d["id"]) }.sort_by { |d| d["updatedAt"] }
sh = ->(cmd) { out, st = Open3.capture2e(cmd); abort("FAILED: #{cmd}\n#{out}") unless st.success?; out }
# (applied earlier but never marked done, e.g. a run that stopped half way: mark them now too)
stale = docs.select { |d| d.dig("data", "status") == "sent" && (state["applied"] || []).include?(d["id"]) }
dirty = !`git status --porcelain game tools`.strip.empty?
if todo.empty? && stale.empty? && !dirty
  puts "NOTHING NEW (#{docs.size} sends marked sent: all on hold)"
  exit
end
FileUtils.mkdir_p("/tmp/sends_up")
todo.each do |d|
  f = "/tmp/sends_up/#{d["id"]}.json"; File.write(f, JSON.generate(d["data"]))
  puts "== #{d["data"]["summary"].to_s.gsub("\n", " / ")}"
  puts sh.("ruby tools/mapeditor/apply.rb game #{f} #{d["id"]}").lines.reject { |l| l =~ /unchanged since|merging tile by tile/ }.map { |l| "   #{l}" }.join
end
# the game: commit + push (merging anything another chat pushed first), always ending on nazareth
before = sh.("git rev-parse HEAD").strip
sh.("git fetch -q && git merge -q --no-edit origin/main")
sh.("git add -A game tools src host.html")
msg = "Map editor sends: " + (todo + stale).map { |d| d["data"]["summary"].to_s.lines.first.strip }.join("; ")[0, 400]
sh.("git commit -q -F - <<'MSG'\n#{msg}\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>\nClaude-Session: https://claude.ai/code/session_015yFPQnTH1gcZGyLoD9jsTD\nMSG")
sh.("git push -q origin nazareth && git checkout -q main && git merge -q --ff-only nazareth && git push -q && git checkout -q nazareth")
# the editor's data
sh.("ruby -r time tools/mapeditor/export.rb game #{OUT}")
changed = sh.("git diff --name-only #{before} HEAD").lines.map(&:strip)
files = %w[data/maps.json data/index.json]
changed.grep(%r{\Agame/Graphics/(Tilesets|Characters|Autotiles)/}).each do |g|
  kind = g[%r{Graphics/(\w+)/}, 1].downcase
  name = File.basename(g).tr(" ", "_")
  files << "img/#{kind}/#{name}" if File.exist?("#{OUT}/img/#{kind}/#{name}")
end
puts "\nFILES " + JSON.generate(files.map { |p| { as: p, path: "#{OUT}/#{p}" } })
puts "OPS " + JSON.generate((todo + stale).map { |d| { op: "update", path: "sends/#{d["id"]}", ifVersion: d["version"], data: { status: "published" } } })
puts "BRANCH #{sh.("git branch --show-current").strip}"
