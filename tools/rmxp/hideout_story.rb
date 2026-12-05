# encoding: utf-8
# The Zealot hideout (Arbel caves, the strongbox quest), from the story chat's build sheet (Dec 4).
# Maps: 145 Hideout Cave 1F, 146 B1F, 147 B2F (Britain's floors). Re-runnable.
#  - Arbel Forest's cave mouth (84: 40,15) <-> 1F's way in.
#  - 1F: seven Zealots (Ira and Adah nearest the door).
#  - B1F: the rival, in the lone room, guarding the ladder down to Barak's floor.
#  - B2F: four Zealots; Barak and the hooded leader in the room up the west hall; the rival loses his
#    sash; Strength boulders behind Barak; the strongbox in the top-left room; the door out to the north cliff.
#  So that the rival really guards the way down, the ladders are paired like this:
#    B1F ladder 1 (from 1F's top-left ladder)  -> B2F top-right room
#    B1F ladder 2 (from 1F's right ladder)     -> B2F bottom room
#    B1F ladder 3 (from 1F's middle ladder)    -> B2F top-right room (a second ladder there)
#    B1F ladder 5 (the lone room)              -> B2F bottom room (a second ladder there)
#    B1F ladder 4 (the lone room, the rival's) -> B2F main hall: the only way to Barak
#    B2F's top-left room (past the strongbox) -> a door out to Arbel Forest's north cliff (the way out)
# Usage: ruby tools/rmxp/hideout_story.rb game
require "fileutils"
require_relative "stubs.rb"
require_relative "lib.rb"
module GameData; class Trainer; end; class TrainerType; end; class Encounter; end; class Item; end; end
G = ARGV[0] || "game"
D = File.join(G, "Data"); P = File.join(G, "PBS")
F1, B1, B2, ARBEL = 145, 146, 147, 84
GUARDS_GONE, FOUND = 66, 81
RIVAL_BEATEN, LEADER_SEEN, BARAK_BEATEN = 84, 85, 86

def pbs_put(file, key, block)
  raw = File.binread(file); bom = raw.start_with?("\xEF\xBB\xBF".b); s = raw.force_encoding("UTF-8").sub(/\A﻿/, "")
  nl = s.include?("\r\n") ? "\r\n" : "\n"
  body = block.gsub("\n", nl)
  re = /^\[#{Regexp.escape(key)}\][^\n]*\n(?:(?!\[|#-).*\n?)*/
  s = s =~ re ? s.sub(re) { body } : s.rstrip + "#{nl}#-------------------------------#{nl}" + body
  File.binwrite(file, (bom ? "\xEF\xBB\xBF".b : "".b) + s.b)
end
mp = ->(id) { File.join(D, format("Map%03d.rxdata", id)) }
ld = ->(id) { Marshal.load(File.binread(mp.(id))) }
sv = ->(id, m) { File.binwrite(mp.(id), Marshal.dump(m)) }

# ---------------------------------------------------------------- data
# key item
items = Marshal.load(File.binread(File.join(D, "items.dat")))
it = deep(items[:BICYCLE])
{ id: :GUILDSTRONGBOX, real_name: "Guild Strongbox", real_name_plural: "Guild Strongboxes", pocket: 8, price: 0, sell_price: 0,
  field_use: 0, battle_use: 0, flags: ["KeyItem"], real_description: "The Capernaum fishermen's strongbox. It's heavy with coins." }
  .each { |k, v| it.instance_variable_set(:"@#{k}", v) }
items[:GUILDSTRONGBOX] = it
File.binwrite(File.join(D, "items.dat"), Marshal.dump(items))
pbs_put(File.join(P, "items.txt"), "GUILDSTRONGBOX", "[GUILDSTRONGBOX]\nName = Guild Strongbox\nNamePlural = Guild Strongboxes\nPocket = 8\nPrice = 0\nFlags = KeyItem\nDescription = The Capernaum fishermen's strongbox. It's heavy with coins.\n")
FileUtils.cp(File.join(G, "Graphics/Items/BICYCLE.png"), File.join(G, "Graphics/Items/GUILDSTRONGBOX.png")) unless File.exist?(File.join(G, "Graphics/Items/GUILDSTRONGBOX.png")) || !File.exist?(File.join(G, "Graphics/Items/BICYCLE.png"))

# Barak's class
tt = Marshal.load(File.binread(File.join(D, "trainer_types.dat")))
t = deep(tt[:ZEALOT]); { id: :ZEALOTCAPTAIN, real_name: "Zealot Captain", base_money: 80, skill_level: 80 }.each { |k, v| t.instance_variable_set(:"@#{k}", v) }
tt[:ZEALOTCAPTAIN] = t
File.binwrite(File.join(D, "trainer_types.dat"), Marshal.dump(tt))
pbs_put(File.join(P, "trainer_types.txt"), "ZEALOTCAPTAIN", "[ZEALOTCAPTAIN]\nName = Zealot Captain\nGender = Male\nBaseMoney = 80\n")
cap = File.join(G, "Graphics/Trainers/ZEALOTCAPTAIN.png")
FileUtils.cp(File.join(G, "Graphics/Trainers/ZEALOT2.png"), cap) unless File.exist?(cap)

# teams: [type, name, version, lose text, team]
TEAMS = [
  [:ZEALOT, "Ira", 0, "Barak won't like this.", [[:MANKEY, 22], [:RATTATA, 22]]],
  [:ZEALOTW, "Adah", 0, "Bruised, but not broken.", [[:EKANS, 22], [:ZUBAT, 23]]],
  [:ZEALOT2, "Judah", 0, "Judah Maccabee never lost like that.", [[:SPEAROW, 23], [:SANDSHREW, 23]]],
  [:ZEALOTW, "Salome", 0, "Taxed again.", [[:GRIMER, 23], [:NIDORINA, 24]]],
  [:ZEALOT, "Eleazar", 0, "I'll train harder.", [[:MACHOP, 23], [:GEODUDE, 24]]],
  [:ZEALOTW2, "Rizpah", 0, "I still won't forget.", [[:ZORUA, 23], [:MURKROW, 24]]],
  [:ZEALOT, "Phinehas", 0, "My zeal wasn't enough.", [[:GROWLITHE, 24], [:RATICATE, 24]]],
  [:ZEALOT, "Ehud", 0, "I didn't see that coming.", [[:MANKEY, 25], [:NIDORINO, 25]]],
  [:ZEALOTW2, "Mariamne", 0, "You're stronger than you look.", [[:GOLBAT, 25], [:ARBOK, 26]]],
  [:ZEALOT2, "Hezekiah", 0, "Grandfather wouldn't have lost.", [[:SANDSLASH, 25], [:MACHOP, 25]]],
  [:ZEALOTW, "Michal", 0, "No... Barak is next.", [[:CROAGUNK, 26], [:ZORUA, 25]]],
  [:ZEALOTCAPTAIN, "Barak", 0, "Even lightning can miss.", [[:ARBOK, 26], [:SANDSLASH, 26], [:FLAAFFY, 27], [:PRIMEAPE, 28]]],
  [:RIVAL1, "Blue", 9, "No... I was supposed to stop you.", [[:PIDGEOTTO, 25], [:MANKEY, 26], [:IVYSAUR, 27]]],
  [:RIVAL1, "Blue", 10, "No... I was supposed to stop you.", [[:PIDGEOTTO, 25], [:MANKEY, 26], [:CHARMELEON, 27]]],
  [:RIVAL1, "Blue", 11, "No... I was supposed to stop you.", [[:PIDGEOTTO, 25], [:MANKEY, 26], [:WARTORTLE, 27]]],
]
tr = Marshal.load(File.binread(File.join(D, "trainers.dat")))
proto = tr.values.first
TEAMS.each do |type, name, ver, lose, team|
  x = deep(proto)
  { id: [type, name, ver], trainer_type: type, real_name: name, version: ver, items: [], real_lose_text: lose,
    pokemon: team.map { |sp, lv| { species: sp, level: lv } } }.each { |k, v| x.instance_variable_set(:"@#{k}", v) }
  tr[[type, name, ver]] = x
  key = ver > 0 ? "#{type},#{name},#{ver}" : "#{type},#{name}"
  pbs_put(File.join(P, "trainers.txt"), key, "[#{key}]\nLoseText = #{lose}\n" + team.map { |sp, lv| "Pokemon = #{sp},#{lv}\n" }.join)
end
File.binwrite(File.join(D, "trainers.dat"), Marshal.dump(tr))

# wild Pokemon
ENC_UP = [[30, :ZUBAT, 21, 24], [20, :GEODUDE, 21, 24], [15, :PARAS, 21, 23], [10, :TEDDIURSA, 22, 24], [10, :DIGLETT, 21, 23],
          [8, :CUBONE, 22, 24], [5, :ONIX, 23, 25], [2, :GOLBAT, 24, 25]]
ENC_DOWN = [[25, :ZUBAT, 23, 26], [10, :GOLBAT, 24, 26], [15, :GEODUDE, 23, 26], [5, :GRAVELER, 25, 26], [15, :TEDDIURSA, 23, 26],
            [10, :CUBONE, 23, 26], [10, :DIGLETT, 23, 26], [5, :ONIX, 24, 26], [5, :PARAS, 23, 25]]
en = Marshal.load(File.binread(File.join(D, "encounters.dat")))
{ F1 => ["Hideout Cave 1F", ENC_UP], B1 => ["Hideout Cave B1F", ENC_UP], B2 => ["Hideout Cave B2F", ENC_DOWN] }.each do |map, (nm, list)|
  e = deep(en[:"120_0"])
  { id: :"#{map}_0", map: map, version: 0, step_chances: { Cave: 5 }, types: { Cave: list } }.each { |k, v| e.instance_variable_set(:"@#{k}", v) }
  en[:"#{map}_0"] = e
  pbs_put(File.join(P, "encounters.txt"), format("%03d", map), format("[%03d] # %s\nCave,5\n", map, nm) + list.map { |w, sp, a, b| "    #{w},#{sp},#{a},#{b}\n" }.join)
end
File.binwrite(File.join(D, "encounters.dat"), Marshal.dump(en))

# switch names
sf = File.join(D, "System.rxdata"); sys = Marshal.load(File.binread(sf)); sw = iv(sys, :switches)
sw[RIVAL_BEATEN] = "Hideout rival beaten"; sw[LEADER_SEEN] = "Hideout leader seen"; sw[BARAK_BEATEN] = "Barak beaten"
File.binwrite(sf, Marshal.dump(sys))

# ---------------------------------------------------------------- event helpers (as on Tabor Trail)
hulda = iv(ld.(111), :events).values.find { |x| iv(x, :name).to_s.include?("Hulda") }
mvc = iv(iv(iv(hulda, :pages)[0], :move_route), :list)[0]
mv = ->(code, prm = []) { c = deep(mvc); setv(c, code: code, parameters: prm); c }
route = ->(list, repeat: false) { r = deep(iv(iv(hulda, :pages)[0], :move_route)); setv(r, list: list + [mv.(0)], repeat: repeat, skippable: true); r }
move = ->(who, *codes) { r = route.(codes.map { |c| c.is_a?(Array) ? mv.(*c) : mv.(c) }); [cmd(209, 0, [who, r])] + iv(r, :list)[0..-2].map { |c| cmd(509, 0, [c]) } }
page = lambda do |gfx: "", dir: 2, list: [], trigger: 0, sw: nil, sw2: nil, self_sw: nil, through: false|
  pg = deep(iv(hulda, :pages)[1])
  setv(iv(pg, :graphic), character_name: gfx, direction: dir, pattern: 0, tile_id: 0)
  setv(iv(pg, :condition), switch1_valid: !sw.nil?, switch1_id: sw || 1, switch2_valid: !sw2.nil?, switch2_id: sw2 || 1,
       variable_valid: false, self_switch_valid: !self_sw.nil?, self_switch_ch: self_sw || "A")
  setv(pg, list: list + [cmd(0, 0, [])], trigger: trigger, move_type: 0, through: through || gfx.empty?, step_anime: false, direction_fix: false)
  pg
end
say = ->(*boxes) { boxes.map { |b| cmd(101, 0, [b]) } }
ind = ->(n, cmds) { cmds.map { |c| c = deep(c); setv(c, indent: iv(c, :indent) + n); c } }
LOOK = { ZEALOT: "NPC Zealot", ZEALOTW: "NPC Zealot Woman", ZEALOT2: "NPC Zealot 2", ZEALOTW2: "NPC Zealot Woman 2" }
STORY = /\A(Rival watch|Trainer\(\d\) Zealot|Trainer spot|Leader spot|Prize |Rival \(hideout\)|Barak|Hooded leader|Hideout scene|StrengthBoulder|Strongbox|Way out|Rope up|Rope out|Cave mouth|Cave exit)/

# floor test and "can a trainer see this far"
TS = Marshal.load(File.binread(File.join(D, "Tilesets.rxdata")))
floor = lambda do |m, x, y|
  w, h = iv(m, :width), iv(m, :height)
  return false unless x.between?(0, w - 1) && y.between?(0, h - 1)
  t = TS[iv(m, :tileset_id)]; pas = iv(iv(t, :passages), :d).byteslice(20..).unpack("s<*"); pri = iv(iv(t, :priorities), :d).byteslice(20..).unpack("s<*")
  d = iv(iv(m, :data), :d).byteslice(20..).unpack("s<*")
  2.downto(0) { |z| q = d[x + y * w + z * w * h]; next if q == 0; next if pri[q] > 0 && pas[q] & 0x0f == 0; return pas[q] & 0x0f == 0 }
  false
end
DIRV = { 2 => [0, 1], 4 => [-1, 0], 6 => [1, 0], 8 => [0, -1] }
sight_tiles = ->(m, x, y, dir, n) { dx, dy = DIRV[dir]; (1..n).map { |k| [x + dx * k, y + dy * k] }.take_while { |a, b| floor.(m, a, b) } }

# one Zealot trainer (sees the player along its facing; beaten = self switch A)
zealot = lambda do |evs, x, y, dir, sight, type, name, c, before, after, sprite: nil|
  sprite ||= LOOK[type]
  label = "\\#{c}Zealot #{name}"
  p0 = page.(gfx: sprite, dir: dir, list: [
    cmd(355, 0, ["pbTrainerIntro(:#{type})"]), cmd(355, 0, ["pbNoticePlayer(get_self)"]),
    *say.("#{label}: #{before[0]}", "\\#{c}#{before[1]}"),
    cmd(111, 0, [12, "TrainerBattle.start(:#{type}, \"#{name}\")"]), cmd(123, 1, ["A", 0]), cmd(0, 1, []), cmd(412, 0, []),
    cmd(355, 0, ["pbTrainerEnd"])])
  setv(p0, trigger: 2)
  p1 = page.(gfx: sprite, dir: dir, list: say.("#{label}: #{after[0]}", "\\#{c}#{after[1]}"), self_sw: "A")
  e = deep(hulda); id = (evs.keys.max || 0) + 1
  setv(e, id: id, name: "Trainer(#{sight}) Zealot #{name}", x: x, y: y, pages: [p0, p1]); evs[id] = e; id
end
add = ->(evs, name, x, y, pages) { e = deep(hulda); id = (evs.keys.max || 0) + 1; setv(e, id: id, name: name, x: x, y: y, pages: pages); evs[id] = e; id }

# ladder transfer lists copied from the existing ladders (sound, fade, transfer)
lad_t = iv(ld.(B1), :events).values.find { |e| iv(e, :name) == "Ladder down 1" }
ladder_list = lambda do |map, x, y, dir = 2|
  l = deep(iv(iv(lad_t, :pages)[0], :list))
  l.each { |c| iv(c, :parameters).replace([0, map, x, y, dir, 1]) if iv(c, :code) == 201 }
  l[0..-2]
end

# ---------------------------------------------------------------- 1F
m1 = ld.(F1); e1 = iv(m1, :events)
spots = e1.values.select { |e| iv(e, :name).start_with?("Trainer spot") || iv(e, :name) =~ /\ATrainer\(\d\) Zealot/ }
spots = spots.map { |e| [iv(e, :x), iv(e, :y), iv(iv(iv(e, :pages)[0], :graphic), :direction)] }
spots = spots.sort_by { |x, y, _| (x - 23).abs + (y - 36).abs }   # nearest the door first
e1.delete_if { |_, e| iv(e, :name) =~ STORY && iv(e, :name) != "Way out" }
F1_TR = [   # (nearest the door first) type, name, colour, before, after
  [:ZEALOT, "Ira", "b", ["You followed us in here?", "Then you'll have to get past me."], ["We only take from Herod's tax men.", "That's what Barak says, anyway."]],
  [:ZEALOTW, "Adah", "r", ["The kingdom of God is coming.", "We're helping it along!"], ["Rome takes and takes.", "Someone has to take back."]],
  [:ZEALOT2, "Judah", "b", ["The Maccabees beat the Greeks.", "We'll beat Rome!"], ["Every winter we light the Hanukkah lamps.", "To remember that the Maccabees won."]],
  [:ZEALOTW, "Salome", "r", ["Herod's taxes. Rome's taxes.", "My father can't pay them both!"], ["Herod builds palaces with our money.", "We're tired of it."]],
  [:ZEALOT, "Eleazar", "b", ["I train here every day.", "The day of battle is coming."], ["When the battle comes, God will fight for us.", "That's what we believe."]],
  [:ZEALOTW2, "Rizpah", "r", ["Rome sold my grandmother as a slave.", "I will never forget."], ["Rome burned Sepphoris when she was young.", "They took everyone away."]],
  [:ZEALOT, "Phinehas", "b", ["My name is Phinehas.", "He was zealous for God. So am I!"], ["\"No king but God.\"", "Not Caesar. Not Herod. Only God."]],
]
seen = {}
pick_sight = lambda do |m, x, y, dir|
  n = 4
  n -= 1 while n > 3 && sight_tiles.(m, x, y, dir, n).any? { |p| seen[p] }
  sight_tiles.(m, x, y, dir, n).each { |p| seen[p] = true }
  n
end
F1_TR.each_with_index do |(type, name, c, before, after), i|
  x, y, dir = spots[i]
  n = pick_sight.(m1, x, y, dir)
  sprite = { "Ira" => "NPC Zealot", "Adah" => "NPC Zealot Woman" }[name]
  zealot.(e1, x, y, dir, n, type, name, c, before, after, sprite: sprite)
end
# the way in from Arbel Forest: out = back to the cave mouth
wo = e1.values.find { |e| iv(e, :name) == "Way out" }
setv(iv(wo, :pages)[0], list: ladder_list.(ARBEL, 40, 16, 2).map { |c| c } + [cmd(0, 0, [])], trigger: 1)
iv(iv(wo, :pages)[0], :list).each { |c| iv(c, :parameters)[0].instance_variable_set(:@name, "Door exit") if iv(c, :code) == 250 }
sv.(F1, m1)

# Arbel Forest: the cave mouth leads in (only once the guards have run inside)
ma = ld.(ARBEL); ea = iv(ma, :events)
ea.delete_if { |_, e| iv(e, :name) == "Cave mouth" }
inside = ladder_list.(F1, wo ? iv(wo, :x) : 23, (wo ? iv(wo, :y) : 36) - 1, 8)
inside.each { |c| iv(c, :parameters)[0].instance_variable_set(:@name, "Door exit") if iv(c, :code) == 250 }
add.(ea, "Cave mouth", 40, 15, [page.(list: []), page.(list: inside, trigger: 1, sw: GUARDS_GONE)])
sv.(ARBEL, ma)

# ---------------------------------------------------------------- B2F (before B1F: B1F's ladders need B2F's spots)
m2 = ld.(B2); e2 = iv(m2, :events)
w2, h2 = iv(m2, :width), iv(m2, :height)
d2 = iv(iv(m2, :data), :d).byteslice(20..).unpack("s<*")
# regions, to know which room a spot is in
reg = {}; nreg = 0
(0...h2).each { |y| (0...w2).each { |x|
  next if reg[[x, y]] || !floor.(m2, x, y)
  nreg += 1; q = [[x, y]]; reg[[x, y]] = nreg
  until q.empty?
    a, b = q.shift
    [[1, 0], [-1, 0], [0, 1], [0, -1]].each { |dx, dy| xx, yy = a + dx, b + dy; next if reg[[xx, yy]] || !floor.(m2, xx, yy); reg[[xx, yy]] = nreg; q << [xx, yy] }
  end } }
R_MAIN, R_TOPRIGHT, R_BOTTOM = reg[[26, 21]], reg[[31, 12]], reg[[19, 31]]
abort "B2F rooms not as expected" unless [R_MAIN, R_TOPRIGHT, R_BOTTOM].uniq.size == 3
setl2 = ->(x, y, t) { d2[x + y * w2 + 2 * w2 * h2] = t }
l2 = ->(x, y) { d2[x + y * w2 + 2 * w2 * h2] }
occupied = e2.values.reject { |e| iv(e, :name) =~ STORY || iv(e, :name).start_with?("Ladder up") }.map { |e| [iv(e, :x), iv(e, :y)] }
new_ladder = lambda do |region, near|
  cands = reg.select { |(x, y), r| r == region && reg[[x, y - 1]] == region && reg[[x, y + 1]] == region && l2.(x, y) == 0 && l2.(x, y - 1) == 0 &&
                                   occupied.none? { |a, b| (a - x).abs <= 1 && (b - y).abs <= 1 } }.keys
  x, y = cands.min_by { |a, b| (a - near[0])**2 + (b - near[1])**2 }
  setl2.(x, y - 1, 540); setl2.(x, y, 2077); occupied << [x, y]
  [x, y]
end
existing = { [31, 11] => true, [19, 30] => true, [26, 20] => true, [7, 9] => true }
# keep a ladder already drawn by an earlier run of this script
old_extra = e2.values.select { |e| iv(e, :name) =~ /\ALadder up [35]\z/ && !existing[[iv(e, :x), iv(e, :y)]] }.map { |e| [iv(e, :name)[-1].to_i, [iv(e, :x), iv(e, :y)]] }.to_h
lad3 = old_extra[3] || new_ladder.(R_TOPRIGHT, [41, 9])
lad5 = old_extra[5] || new_ladder.(R_BOTTOM, [33, 30])
iv(m2, :data).instance_variable_set(:@d, iv(iv(m2, :data), :d).byteslice(0, 20) + d2.pack("s<*"))
B2_UP = { 1 => [31, 11], 2 => [19, 30], 3 => lad3, 4 => [26, 20], 5 => lad5 }   # B1F "Ladder down N" -> B2F spot

b1m = ld.(B1); b1e = iv(b1m, :events)
b1down = ->(n) { b1e.values.find { |e| iv(e, :name) == "Ladder down #{n}" } }
e2.delete_if { |_, e| iv(e, :name) =~ STORY || iv(e, :name).start_with?("Ladder up") }
B2_UP.each do |n, (x, y)|
  dn = b1down.(n)
  add.(e2, "Ladder up #{n}", x, y, [page.(list: ladder_list.(B1, iv(dn, :x), iv(dn, :y) + 1), trigger: 1)])
end

# Zealots (Michal guards the hall up to Barak's room)
B2_TR = [
  [36, 11, 4, :ZEALOT, "Ehud", "b", ["Ehud saved Israel from a cruel king.", "I'll do the same!"], ["Ehud was left-handed.", "The king never saw him coming."]],
  [20, 26, 2, :ZEALOTW2, "Mariamne", "r", ["You got past all of them?", "You won't get past me."], ["Herod had his own wife killed. Her name was Mariamne.", "I carry her name so no one forgets."]],
  [37, 20, 6, :ZEALOT2, "Hezekiah", "b", ["My grandfather led the fight in Galilee.", "Herod killed him for it."], ["Herod was young then.", "He killed Grandfather without a trial."]],
  [11, 25, 2, :ZEALOTW, "Michal", "r", ["Barak is just ahead.", "You'll never reach him!"], ["Barak can't lose.", "...Can he?"]],
]
seen.clear
B2_TR.each do |x, y, dir, type, name, c, before, after|
  zealot.(e2, x, y, dir, pick_sight.(m2, x, y, dir), type, name, c, before, after)
end

# Barak's room: Barak in the neck of the room (14,17), rocks either side of him; the hooded leader
# facing him; the rival off to one side once he's been beaten on B1F
[[13, 17], [15, 17]].each { |x, y| setl2.(x, y, 2085) }
iv(m2, :data).instance_variable_set(:@d, iv(iv(m2, :data), :d).byteslice(0, 20) + d2.pack("s<*"))
RIVAL = "\\b\\v[12]"
HOOD = "NPC Hooded Zealot"
hood_id = add.(e2, "Hooded leader", 14, 19, [page.(gfx: HOOD, dir: 8), page.(sw: LEADER_SEEN)])
rival_id = nil
barak_id = add.(e2, "Barak", 14, 17, [page.(gfx: "NPC Zealot", dir: 2)])   # (pages filled in below)
rival_id = add.(e2, "Rival (hideout)", 17, 20, [page.(),
  page.(gfx: "trainer_RIVAL1", dir: 4, sw: RIVAL_BEATEN, list: say.("#{"\\b\\v[12]"}: ...Barak's going to be so mad at me.")),
  page.(sw: BARAK_BEATEN)])
# who's talking: the speaker hops (and turns to the one they're talking to)
hop = ->(id, turn = nil) { [*move.(id, *([turn].compact + [[14, [0, 0]]])), cmd(210, 0, [])] }
scene = [
  cmd(355, 0, ["$game_player.turn_up"]), cmd(203, 0, [8, 3, 4]), cmd(106, 0, [24]),   # (the view slides up to them)
  *hop.(barak_id), *say.("\\bBarak: The strongbox is safe here.", "\\bThe fishermen won't miss it."),
  *hop.(hood_id), *say.("\\b???: Every coin buys a sword, Barak.", "\\bWhen the true king comes, we'll be ready."),
  *move.(hood_id, 25), cmd(210, 0, []),   # the hooded figure turns to the player...
  cmd(355, 0, ["pbExclaim($game_map.events[#{hood_id}])"]), cmd(106, 0, [20]),   # ...and sees them
  *hop.(hood_id), *say.("\\b???: Who is that?"),
  *hop.(barak_id), *say.("\\bBarak: Just a courier. I'll handle it."),
  *hop.(hood_id, 19), *say.("\\b???: See that you do. Hold this cave."),
  *hop.(barak_id), *say.("\\bBarak: Yes, Son of the Father."),
  *move.(barak_id, [37], 4, 3, 17, [38]), cmd(210, 0, []),        # Barak steps aside...
  *move.(hood_id, [37], 4, 4, 4, 4, 4, 4, 4), cmd(210, 0, []),   # ...the hooded figure goes out the back...
  cmd(121, 0, [LEADER_SEEN, LEADER_SEEN, 0]),
  *move.(barak_id, [37], 2, 1, 16, [38]), cmd(210, 0, []),        # ...and Barak steps back into the gap
  cmd(203, 0, [2, 3, 4]), cmd(106, 0, [24]),
]
[9, 10, 11, 12, 13].each { |x| add.(e2, "Hideout scene", x, 22, [page.(list: scene, trigger: 1), page.(sw: LEADER_SEEN)]) }
sash = [
  cmd(355, 0, ["pbExclaim($game_map.events[#{rival_id}])"]), cmd(106, 0, [16]),
  *move.(-1, 2, 18), cmd(210, 0, []),                               # the player steps aside
  *move.(rival_id, [29, [4]], 2, 2, 2, 4, 4), cmd(210, 0, []),      # the rival comes up in front of Barak
  *hop.(barak_id, 16), *say.("\\bBarak: You! You were guarding the ladder.", "\\bYou let a courier walk right in."),
  *hop.(barak_id), *say.("\\bBarak: Give me that sash.", "\\bYou're not one of us. Not yet."),
  *move.(rival_id, [41], 13, [42]), cmd(210, 0, []),
  *say.("Barak pulls the red sash off \\v[12]."),
  *hop.(rival_id), *say.("#{RIVAL}: But I... I did everything you said..."),
  *move.(barak_id, 19, 4, 4, 4, 4, 4, 4), cmd(210, 0, []),        # Barak walks off up the room
  *hop.(rival_id, 17), *say.("#{RIVAL}: Don't look at me.", "\\b...Just don't."),
  *move.(rival_id, [29, [5]], 1, 2, 1, 1, 1, 1, 1, 1, 1), cmd(210, 0, []),   # and runs off down the hall
]
fight = [
  cmd(355, 0, ["pbTrainerIntro(:ZEALOTCAPTAIN)"]),
  *say.("\\bBarak: You came all this way for a box of coins?"),
  *say.("\\bBarak: Herod hunted our fathers in these caves.", "\\bHis soldiers came down the cliffs in boxes, on chains."),
  *say.("\\bBarak: We will not be hunted again.", "\\bMy name means \"lightning.\" Let's see if you can stand it!"),
  cmd(111, 0, [12, "TrainerBattle.start(:ZEALOTCAPTAIN, \"Barak\")"]),
  cmd(355, 1, ["pbTrainerEnd"]),
  *ind.(1, say.("\\bBarak: Fine. Take your fishermen's box.")),
  *ind.(1, say.("\\bBarak: Every coin in it goes to Herod anyway.", "\\bWe took it back for God's kingdom.")),
  cmd(111, 1, [0, RIVAL_BEATEN, 0]), *ind.(2, sash), cmd(0, 2, []), cmd(411, 1, []),
  *ind.(2, move.(barak_id, 19, 4, 4, 4, 4, 4, 4)), cmd(210, 2, []), cmd(0, 2, []), cmd(412, 1, []),
  cmd(121, 1, [BARAK_BEATEN, BARAK_BEATEN, 0]), cmd(0, 1, []),
  cmd(411, 0, []), cmd(355, 1, ["pbTrainerEnd"]), cmd(0, 1, []), cmd(412, 0, []),
]
barak = e2[barak_id]
setv(barak, pages: [page.(gfx: "NPC Zealot", dir: 2, list: say.("\\bBarak: ...")),
                    page.(gfx: "NPC Zealot", dir: 2, list: fight, sw: LEADER_SEEN),
                    page.(sw: BARAK_BEATEN)])

# the Strength boulders in the gap up to the top-left room, and the strongbox behind them
nz = iv(ld.(120), :events).values.find { |e| iv(e, :name) == "StrengthBoulder" }
[[13, 7], [14, 7], [13, 9]].each do |x, y|
  e = deep(nz); id = e2.keys.max + 1
  setv(e, id: id, x: x, y: y); setv(e, pages: [iv(e, :pages)[0]])   # (no story switch: they reset when you leave the floor)
  e2[id] = e
end
add.(e2, "Strongbox", 15, 4, [
  page.(gfx: "Object strongbox", list: [*say.("The guild's strongbox!", "It's heavy with coins."), cmd(355, 0, ["pbReceiveItem(:GUILDSTRONGBOX)"]),
                                         cmd(121, 0, [FOUND, FOUND, 0])]),
  page.(sw: FOUND)])
# the way out (Britain's door in the top-left room's south wall, 4,12) <-> the cave in Arbel Forest's
# north cliff (29,14). Going in from the forest only works once the strongbox is found, so nobody can
# sneak round the back of Barak's boulders.
out_l = ladder_list.(ARBEL, 29, 15, 2)
out_l.each { |c| iv(c, :parameters)[0].instance_variable_set(:@name, "Door exit") if iv(c, :code) == 250 }
add.(e2, "Cave exit", 4, 12, [page.(list: out_l, trigger: 1)])
ma = ld.(ARBEL); ea = iv(ma, :events)
ea.delete_if { |_, e| iv(e, :name) == "North cave" }
in_l = ladder_list.(B2, 4, 11, 8)
in_l.each { |c| iv(c, :parameters)[0].instance_variable_set(:@name, "Door exit") if iv(c, :code) == 250 }
add.(ea, "North cave", 29, 14, [page.(list: say.("The cave is dark and full of rocks.", "There's no way through from here.")),
                               page.(list: in_l, trigger: 1, sw: FOUND)])
sv.(ARBEL, ma)
sv.(B2, m2)

# ---------------------------------------------------------------- B1F: ladders down follow B2F; the rival
b1e.delete_if { |_, e| iv(e, :name) =~ STORY }
(1..5).each do |n|
  dn = b1down.(n); x, y = B2_UP[n]
  setv(iv(dn, :pages)[0], list: ladder_list.(B2, x, y + 1) + [cmd(0, 0, [])], trigger: 1)
end
d4 = b1down.(4)
rx, ry = iv(d4, :x) + 1, iv(d4, :y)
rival_fight = [
  cmd(355, 0, ["pbExclaim(get_self)"]), cmd(106, 0, [20]),
  cmd(355, 0, ["pbTrainerIntro(:RIVAL1)"]),
  *say.("#{RIVAL}: You again? Look at this.", "\\bThey gave me the red sash."),
  *say.("#{RIVAL}: I'm one of them now.", "\\bI guard this ladder. Nobody goes down."),
  cmd(111, 0, [12, "TrainerBattle.start(:RIVAL1, \"Blue\", pbGet(7) % 3 + 9)"]),
  cmd(355, 1, ["pbTrainerEnd"]),
  *ind.(1, say.("#{RIVAL}: No... I was supposed to stop you.")),
  *ind.(1, say.("#{RIVAL}: Barak will think I'm weak.", "\\bI have to warn him!")),
  *ind.(1, move.(0, 2)), cmd(210, 1, []),   # onto the ladder
  cmd(121, 1, [RIVAL_BEATEN, RIVAL_BEATEN, 0]), cmd(0, 1, []),
  cmd(411, 0, []), cmd(355, 1, ["pbTrainerEnd"]), cmd(0, 1, []), cmd(412, 0, []),
]
rival_ev = add.(b1e, "Rival (hideout)", rx, ry, [page.(gfx: "trainer_RIVAL1", dir: 6, list: rival_fight),
                                       page.(gfx: "trainer_RIVAL1", dir: 6, list: [*say.("#{RIVAL}: Back for more?"), *rival_fight[(rival_fight.index { |c| iv(c, :code) == 111 })..]], self_sw: "A"),
                                       page.(sw: RIVAL_BEATEN)])
# he sees you as you walk toward him from the ladder up at the room's east end: a line of floor
# tiles across the room a few steps from him, each starting his scene; after that you can talk to him (self switch A)
d5 = b1down.(5)
(31..34).each do |y|   # (a few steps from him, so he's on screen when he speaks)
  next unless floor.(b1m, rx + 4, y)
  add.(b1e, "Rival watch", rx + 4, y, [page.(list: [cmd(355, 0, ["$game_map.events[#{rival_ev}].start"])], trigger: 1), page.(sw: RIVAL_BEATEN)])
end
rv = b1e.values.find { |e| iv(e, :name) == "Rival (hideout)" }
iv(iv(rv, :pages)[0], :list).insert(0, cmd(355, 0, ["$game_self_switches[[#{B1}, @event_id, \"A\"]] = true"]))
sv.(B1, b1m)

s = Marshal.load(File.binread(sf)); s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1); File.binwrite(sf, Marshal.dump(s))
puts "hideout built: 1F #{e1.size} events, B1F #{b1e.size}, B2F #{e2.size}; new ladders at #{lad3.inspect} (top-right) and #{lad5.inspect} (bottom)"
