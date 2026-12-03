# encoding: utf-8
# Build sheet: the Zealots on Mount Tabor (map 134, the cliffs west of the trail). Re-runnable.
#  - Bottom stairs (13,35) -> first ledge: Zealot Jehu (13,31) watches the top of the stairs.
#  - Middle stairs (12,30) -> second ledge: the Barak stone, Zealot Jael (12,26) watching the top of
#    the stairs, and the rival, training. Beating Jael (switch 79) starts the rival scene; when he
#    runs off north, switch 80. The ledge goes on north and down the stairs at (18,8)/(21,8).
#  - Far-left stairs (9,24)/(9,25) up to the summit: a lookout and a second Zealot block them.
# Usage: ruby tools/rmxp/tabor_zealots.rb game
require_relative "stubs.rb"
require_relative "lib.rb"
module GameData; class Trainer; end; end
G = ARGV[0] || "game"
D = File.join(G, "Data"); P = File.join(G, "PBS")
MAP = 134
JAEL_BEATEN, RIVAL_DONE = 79, 80

def pbs_put(file, key, block)   # replace or add a [key] block in a PBS file
  raw = File.binread(file); bom = raw.start_with?("\xEF\xBB\xBF".b); s = raw.force_encoding("UTF-8").sub(/\A﻿/, "")
  nl = s.include?("\r\n") ? "\r\n" : "\n"
  body = block.gsub("\n", nl)
  re = /^\[#{Regexp.escape(key)}\][^\n]*\n(?:(?!\[|#-).*\n?)*/
  s = s =~ re ? s.sub(re) { body } : s.rstrip + "#{nl}#-------------------------------#{nl}" + body
  File.binwrite(file, (bom ? "\xEF\xBB\xBF".b : "".b) + s.b)
end

# ---- teams
TEAMS = [
  [:ZEALOT, "Jehu", 0, "You fight like one of Barak's men.", [[:MANKEY, 23], [:EKANS, 23]]],
  [:ZEALOTW, "Jael", 0, "The day is still coming.", [[:SANDSHREW, 24], [:ZORUA, 25]]],
  [:RIVAL1, "Blue", 6, "You got lucky. The Zealots will see what I can do.", [[:PIDGEOTTO, 23], [:MANKEY, 24], [:IVYSAUR, 26]]],
  [:RIVAL1, "Blue", 7, "You got lucky. The Zealots will see what I can do.", [[:PIDGEOTTO, 23], [:MANKEY, 24], [:CHARMELEON, 26]]],
  [:RIVAL1, "Blue", 8, "You got lucky. The Zealots will see what I can do.", [[:PIDGEOTTO, 23], [:MANKEY, 24], [:WARTORTLE, 26]]],
]
tr = Marshal.load(File.binread(File.join(D, "trainers.dat")))
proto = tr.values.first
TEAMS.each do |type, name, ver, lose, team|
  t = Marshal.load(Marshal.dump(proto))
  { id: [type, name, ver], trainer_type: type, real_name: name, version: ver, items: [], real_lose_text: lose,
    pokemon: team.map { |sp, lv| { species: sp, level: lv } } }.each { |k, v| t.instance_variable_set(:"@#{k}", v) }
  tr[[type, name, ver]] = t
  key = ver > 0 ? "#{type},#{name},#{ver}" : "#{type},#{name}"
  pbs_put(File.join(P, "trainers.txt"), key, "[#{key}]\nLoseText = #{lose}\n" + team.map { |sp, lv| "Pokemon = #{sp},#{lv}\n" }.join)
end
File.binwrite(File.join(D, "trainers.dat"), Marshal.dump(tr))

# ---- switch names
sf = File.join(D, "System.rxdata")
sys = Marshal.load(File.binread(sf))
sw = iv(sys, :switches); sw[JAEL_BEATEN] = "Tabor Jael beaten"; sw[RIVAL_DONE] = "Tabor rival done"
sys.instance_variable_set(:@magic_number, iv(sys, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(sys))

# ---- events (trainers copied from Hulda on Route 3, which works the same way)
r3 = Marshal.load(File.binread(File.join(D, "Map111.rxdata")))
hulda = iv(r3, :events).values.find { |x| iv(x, :name).to_s.include?("Hulda") }
mf = File.join(D, format("Map%03d.rxdata", MAP))
m = Marshal.load(File.binread(mf)); evs = iv(m, :events)
evs.delete_if { |_, x| iv(x, :name).to_s =~ /\A(Trainer\(\d\) Zealot|Barak stone|Rival \(Tabor\)|Summit )/ }
mvc = iv(iv(iv(hulda, :pages)[0], :move_route), :list)[0]
mv = ->(code, prm = []) { c = deep(mvc); setv(c, code: code, parameters: prm); c }
route = ->(list, repeat: false) { r = deep(iv(iv(hulda, :pages)[0], :move_route)); setv(r, list: list + [mv.(0)], repeat: repeat, skippable: true); r }
move = ->(who, *codes) { r = route.(codes.map { |c| c.is_a?(Array) ? mv.(*c) : mv.(c) }); [cmd(209, 0, [who, r])] + iv(r, :list)[0..-2].map { |c| cmd(509, 0, [c]) } }
add = lambda do |name, x, y, pages|
  e = deep(hulda); id = (evs.keys.max || 0) + 1
  setv(e, id: id, name: name, x: x, y: y, pages: pages); evs[id] = e; id
end
page = lambda do |gfx: "", dir: 2, list: [], trigger: 0, sw: nil, sw2: nil, self_sw: nil, through: false|
  pg = deep(iv(hulda, :pages)[1])
  setv(iv(pg, :graphic), character_name: gfx, direction: dir, pattern: 0, tile_id: 0)
  setv(iv(pg, :condition), switch1_valid: !sw.nil?, switch1_id: sw || 1, switch2_valid: !sw2.nil?, switch2_id: sw2 || 1,
       variable_valid: false, self_switch_valid: !self_sw.nil?, self_switch_ch: self_sw || "A")
  setv(pg, list: list + [cmd(0, 0, [])], trigger: trigger, move_type: 0, through: through || gfx.empty?, step_anime: false, direction_fix: false)
  pg
end
say = ->(*boxes) { boxes.map { |b| cmd(101, 0, [b]) } }

# a Zealot trainer: [x, y, facing, sight, type, name, sprite, colour, before, after, extra commands after a win]
trainer = lambda do |x, y, dir, sight, type, name, sprite, c, before, after, won = []|
  p0 = page.(gfx: sprite, dir: dir, list: [
    cmd(355, 0, ["pbTrainerIntro(:#{type})"]), cmd(355, 0, ["pbNoticePlayer(get_self)"]),
    *say.(*before),
    cmd(111, 0, [12, "TrainerBattle.start(:#{type}, \"#{name}\")"]), cmd(123, 1, ["A", 0]), *won.map { |w| deep(w).tap { |q| setv(q, indent: 1) } },
    cmd(0, 1, []), cmd(412, 0, []), cmd(355, 0, ["pbTrainerEnd"])])
  setv(p0, trigger: 2)   # Event Touch: Essentials trainers see the player along their facing
  p1 = page.(gfx: sprite, dir: dir, list: say.(*after), self_sw: "A")
  add.("Trainer(#{sight}) Zealot #{name}", x, y, [p0, p1])
end
trainer.(13, 31, 2, 3, :ZEALOT, "Jehu", "NPC Zealot", "b",
         ["\\bZealot: Halt! This hill belongs to Israel's army now.", "\\bA courier? Spying for Rome, are you?"],
         ["\\bZealot: We drill up here, where Rome can't see us.", "\\bKeep walking."])
trainer.(12, 26, 2, 3, :ZEALOTW, "Jael", "NPC Zealot Woman", "r",
         ["\\rZealot: Barak came down this mountain and won.", "\\rSo will we."],
         ["\\rZealot: The Son of the Father says", "\\rthe day is almost here."],
         [cmd(121, 1, [JAEL_BEATEN, JAEL_BEATEN, 0])])

add.("Barak stone", 10, 28, [page.(gfx: "Object rock grey", list: say.("Barak led ten thousand men", "down from Mount Tabor. (Judges 4:14)"))])

# the rival: training by the stone; after Jael, he comes over and battles (once you've won, he's gone)
RIVAL = "\\b\\v[12]"
scene = [
  cmd(355, 0, ["$game_self_switches[[#{MAP}, @event_id, \"A\"]] = true"]),
  *move.(0, 25), cmd(210, 0, []),             # turn toward the player
  cmd(355, 0, ["pbExclaim(get_self)"]), cmd(106, 0, [20]),
  *move.(0, 10, 10, 10, 25), cmd(210, 0, []), # walk up to the player (skips steps it can't take)
  cmd(355, 0, ["pbTrainerIntro(:RIVAL1)"]),
  *say.("#{RIVAL}: Barak came down this mountain", "\\bwith ten thousand men.", "\\bThe Zealots will do it again.", "\\bWatch me."),
  cmd(111, 0, [12, "TrainerBattle.start(:RIVAL1, \"Blue\", pbGet(7) % 3 + 6)"]),
  cmd(355, 1, ["pbTrainerEnd"]),
  *say.("#{RIVAL}: His own town threw him out.", "\\bSome Messiah.", "\\bI'm following someone who fights.").map { |c| setv(c, indent: 1); c },
  *move.(0, [37], 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4).map { |c| setv(c, indent: 1); c },
  cmd(210, 1, []),
  cmd(121, 1, [RIVAL_DONE, RIVAL_DONE, 0]), cmd(0, 1, []),
  cmd(411, 0, []), cmd(355, 1, ["pbTrainerEnd"]), cmd(0, 1, []), cmd(412, 0, []),
]
again = [  # lost to him earlier: talk to him to battle again
  cmd(355, 0, ["pbTrainerIntro(:RIVAL1)"]), *say.("#{RIVAL}: Back for more?"),
  *scene[(scene.index { |c| iv(c, :code) == 111 })..]]
add.("Rival (Tabor)", 11, 27, [
  page.(gfx: "trainer_RIVAL1", dir: 4, list: say.("#{RIVAL}: Not now. I'm training.")),
  page.(gfx: "trainer_RIVAL1", dir: 4, list: scene, trigger: 3, sw: JAEL_BEATEN),
  page.(gfx: "trainer_RIVAL1", dir: 2, list: again, sw: JAEL_BEATEN, self_sw: "A"),
  page.(sw: RIVAL_DONE)])

# the summit: two Zealots on the stairs (a story switch opens it later)
LOOK = say.("\\bZealot: The top of the mountain is our camp.", "\\bNo one goes up. Move along.")
add.("Summit lookout", 9, 24, [page.(gfx: "NPC Zealot", dir: 6, list: LOOK)])
add.("Summit guard", 9, 25, [page.(gfx: "NPC Zealot Woman", dir: 6, list: say.("\\rZealot: You heard him.", "\\rMove along."))])
File.binwrite(mf, Marshal.dump(m))
puts "Tabor Zealots: #{evs.size} events on Tabor Trail"
