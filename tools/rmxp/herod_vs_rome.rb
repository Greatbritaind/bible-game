# Herod's land vs Rome's land (Britain's build sheet, Dec 24; project doc claude/herod-vs-rome.md).
# Galilee is King Herod's (Antipas): every guard there is Herod's guard (sprite "aHerod Guard",
# name box "Herod's guard"). Roman soldiers are for Judea later. Not done here (Britain): the class
# game modes (Bethlehem escape). Her choices: the Capernaum guild door is kept by a guild member; Herod
# stays "king", and a Tiberias old man jokes that he's really a tetrarch. Our call: the Chorazin old man
# doesn't say Rome takes Galilee's grain (debated); today's Tiberias guards get the "Herod's guard" name.
# Re-runnable.
require "fileutils"
require_relative "stubs"
module GameData; class Trainer; end; class TrainerType; end; end
D = "game/Data"; P = "game/PBS"
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def u(s) = s.to_s.dup.force_encoding("UTF-8")
$maps = {}
def map(id) = ($maps[id] ||= Marshal.load(File.binread(mapfile(id))))
def ev(m, id) = iv(map(m), :events)[id] || raise("map #{m} has no event #{id}")
$cmd0 = iv(iv(ev(48, 14), :pages)[0], :list)[0]
def cmd(code, ind, prm) = set(dup($cmd0), code: code, indent: ind, parameters: prm)
# boxes: ["line1\nline2", ...]; name on the first box; colour code on every box
def boxes(name, col, list, ind = 0)
  list.each_with_index.flat_map do |b, n|
    l1, l2 = b.split("\n", 2)
    head = n == 0 && name ? "\\#{col}#{name}: " : "\\#{col}"
    [cmd(101, ind, [head + l1])] + (l2 ? [cmd(401, ind, [l2])] : [])
  end
end
def say(m, id, name, col, list, page: 0)
  pg = iv(ev(m, id), :pages)[page]; set(pg, list: boxes(name, col, list) + [cmd(0, 0, [])])
end
def sprite(m, id, name = "aHerod Guard") = iv(ev(m, id), :pages).each { |pg| g = iv(pg, :graphic); set(g, character_name: name) unless u(iv(g, :character_name)).empty? }
def rename(m, id, from, to) = set(ev(m, id), name: u(iv(ev(m, id), :name)).sub(from, to))
def subtext(m, id, from, to)
  iv(ev(m, id), :pages).each { |pg| iv(pg, :list).each { |c| pr = iv(c, :parameters)
    pr[0] = u(pr[0]).gsub(from, to) if [101, 401].include?(iv(c, :code)) } }
end
def subscript(m, id, from, to)
  iv(ev(m, id), :pages).each { |pg| iv(pg, :list).each { |c| pr = iv(c, :parameters)
    pr[0] = u(pr[0]).gsub(from, to) if [355, 655].include?(iv(c, :code))
    pr[1] = u(pr[1]).gsub(from, to) if iv(c, :code) == 111 && pr[0] == 12 } }
end

# ---- A. trainer class Herod's Guard; Route 2's two soldiers become Dion and Zeno
tt = Marshal.load(File.binread("#{D}/trainer_types.dat"))
t = dup(tt[:PALACEGUARD]); set(t, id: :HERODGUARD, real_name: "Herod's Guard"); tt[:HERODGUARD] = t
File.binwrite("#{D}/trainer_types.dat", Marshal.dump(tt))
FileUtils.cp("game/Graphics/Trainers/PALACEGUARD.png", "game/Graphics/Trainers/HERODGUARD.png")
f = "#{P}/trainer_types.txt"; s = File.read(f, encoding: "bom|utf-8")
unless s.include?("[HERODGUARD]\n")
  base = s[/\[PALACEGUARD\]\n(.*?)#-------------------------------\n/m, 1]
  s = s.sub("[PALACEGUARD]\n", "[HERODGUARD]\n" + base.sub("Name = Palace Guard", "Name = Herod's Guard") + "#-------------------------------\n[PALACEGUARD]\n")
  File.write(f, "\uFEFF" + s)
end
td = Marshal.load(File.binread("#{D}/trainers.dat"))
{ "Marcus" => "Dion", "Lucius" => "Zeno" }.each do |old, new|
  k = [:ROMANSOLDIER, old, 0]
  if (tr = td.delete(k)) then set(tr, id: [:HERODGUARD, new, 0], trainer_type: :HERODGUARD, real_name: new); td[[:HERODGUARD, new, 0]] = tr end
end
File.binwrite("#{D}/trainers.dat", Marshal.dump(td))
f = "#{P}/trainers.txt"; s = File.read(f, encoding: "bom|utf-8")
File.write(f, "\uFEFF" + s.sub("[ROMANSOLDIER,Marcus]", "[HERODGUARD,Dion]").sub("[ROMANSOLDIER,Lucius]", "[HERODGUARD,Zeno]"))

# ---- B. Chorazin
say(48, 14, "Farmer", "b", ["Your father was a good worker.", "King Herod's men took many of us\nto build his new city, Tiberias.", "He'll come home. Keep your head up."])
say(48, 15, "Old man", "b", ["Herod takes our men for his city.", "And his tax men take our grain\nand coins.", "They say the hill men will fight back\nsoon.", "Shh. You didn't hear that from me."])

# ---- C. Ezra's lesson, once, right after the Pokedex (inside his one-time branch), before the rival's mom
pg = iv(ev(83, 3), :pages)[0]; l = iv(pg, :list)
unless l.any? { |c| iv(c, :code) == 101 && u(iv(c, :parameters)[0]).include?("Listen well") }
  i = l.index { |c| iv(c, :code) == 101 && u(iv(c, :parameters)[0]).include?("Don't forget to go see") } or raise "Ezra: no rival's mom line"
  ind = iv(l[i], :indent)
  lesson = boxes("Ezra", "b", ["One more thing. Listen well.", "Herod is king here in Galilee.\nHis guards wear bronze caps.",
                               "His men took your father to Tiberias,\nto build the king's new city.", "But Herod is not at the top.\nRome is over him. Caesar rules all.",
                               "Far south, in Judea, Rome rules\nwith its own soldiers. Red crests.", "Remember: in Galilee, the king.\nIn Judea, Rome."], ind)
  l.insert(i, *lesson)
end

# ---- D. Capernaum
sprite(42, 4); rename(42, 4, "Roman", "Herod guard")
say(42, 4, "Herod's guard", "b", ["Move along.\nThis road belongs to the king."])
sprite(42, 1, "Trainer_FISHERMAN"); subtext(42, 1, "Soldier:", "Guild member:")
subtext(42, 30, "Soldier:", "Guild member:"); rename(42, 30, "Roman", "Guild door")
sprite(42, 49); rename(42, 49, "Roman guard", "Herod guard")
say(42, 49, "Herod's guard", "b", ["This road leaves the king's land.", "Every trader pays Herod's toll.", "Pay up and move along."], page: 0)
subtext(42, 49, "Soldier:", "Herod's guard:")

# ---- E. Route 5
[2, 4, 5].each { |id| subtext(43, id, "Roman:", "Herod's guard:"); rename(43, id, "Roman", "Herod guard") }
sprite(43, 6); rename(43, 6, "Roman", "Herod guard")

# ---- F. Route 2
[3, 4].each { |id| sprite(85, id); subscript(85, id, ":ROMANSOLDIER", ":HERODGUARD") }
subscript(85, 3, '"Marcus"', '"Dion"'); subscript(85, 4, '"Lucius"', '"Zeno"')

# ---- G. two synagogue women
say(81, 6, nil, "r", ["The centurion paid to build this place.", "He isn't even a Jew! Can you believe it?"])
say(96, 5, nil, "r", ["Careful. Herod's men watch this place too."])

# ---- Tiberias: the old man's tetrarch joke; Herod's guards say so in their name box
evs = iv(map(172), :events)
evs.each_value do |e|
  n = u(iv(e, :name))
  if n == "Townsperson Old man"
    set(iv(e, :pages)[0], list: boxes("Old man", "b", ["Everyone calls Herod the king.", "Truth is, Rome never made him king.\nHe's a tetrarch. He rules one part.", "But don't say that where he can hear!"]) + [cmd(0, 0, [])])
  elsif n =~ /\AHerod Guard|\APalace road/
    iv(e, :pages).each { |pg| iv(pg, :list).each { |c| pr = iv(c, :parameters); pr[0] = u(pr[0]).sub("\\bGuard:", "\\bHerod's guard:") if iv(c, :code) == 101 } }
  end
end
$maps.each { |id, m| File.binwrite(mapfile(id), Marshal.dump(m)) }
{ "tools/rmxp/herod_guards.rb" => ['talk("Guard",', 'talk("Herod\'s guard",'], "tools/rmxp/tiberias_palace_road.rb" => ['talk("Guard",', 'talk("Herod\'s guard",'],
  "tools/rmxp/tiberias_town.rb" => ['["Old man", 57, 12, "aOld Man 1", :left, false, "b", ["I remember when this was just a lakeshore.", "Now look at all this stone!"]]',
                                    '["Old man", 57, 12, "aOld Man 1", :left, false, "b", ["Everyone calls Herod the king.", "Truth is, Rome never made him king.\\nHe\'s a tetrarch. He rules one part.", "But don\'t say that where he can hear!"]]'],
  "src/ruby/guide.rb" => ["to the Roman guards on Route 5", "to Herod's guards on Route 5"],
  "game/Plugins/RTJ Quests/RTJ Quests.rb" => ['short: "Pass the Roman guards"', 'short: "Pass Herod\'s guards"'] }.each do |file, (a, b)|
  s = File.read(file, encoding: "utf-8"); File.write(file, s.gsub(a, b)) if s.include?(a)
end
sf = File.join(D, "System.rxdata"); sys = Marshal.load(File.binread(sf))
set(sys, magic_number: iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "Herod vs Rome: done (maps #{$maps.keys.sort.join(', ')})"
