# encoding: utf-8
# Tabor Trail (map 134): you walk up on the Zealots and your friend talking. Re-runnable; works on the
# events where the map editor put them: Zealot Jehu (7,7), Zealot Jael (8,7), your friend (8,8),
# the Barak stone (7,8). Stepping on (7,13) or (8,13) on the way north starts it:
#   they talk (each turns to whoever they're talking to) -> Jehu spots you (!) -> your friend calls
#   you over and you walk up -> battle your friend -> he steps aside -> Jael battles you (79) ->
#   Jehu sees soldiers on the road (!) -> they all run east down the stairs and out of sight ->
#   Jael dropped something (item ball) -> switch 80, quest banner.
# Losing a battle stops the scene; walking back up starts it again, skipping battles already won.
require_relative "stubs.rb"
require_relative "lib.rb"
MAP = 134
JAEL_BEATEN, DONE = 79, 80
TRIGGERS = [[7, 13], [8, 13]]
DROP = :REVIVE     # what Jael leaves behind
RIVAL = "\\b\\v[12]"
f = format("game/Data/Map%03d.rxdata", MAP)
m = Marshal.load(File.binread(f))
evs = iv(m, :events)
find = ->(re) { evs.values.find { |e| iv(e, :name) =~ re } or abort "no event #{re}" }
jehu, jael, rival = find.(/Jehu/), find.(/Jael/), find.(/\ARival \(Tabor\)/)
setv(jehu, name: "Zealot Jehu")
setv(jael, name: "Zealot Jael")
JEHU, JAEL, RIV = iv(jehu, :id), iv(jael, :id), iv(rival, :id)
evs.delete_if { |_, e| iv(e, :name) =~ /\A(Tabor scene|Jael's drop)/ }

base_pg = iv(rival, :pages)[0]
mvc = iv(iv(base_pg, :move_route), :list)[0]
mv = ->(code, prm = []) { c = deep(mvc); setv(c, code: code, parameters: prm); c }
# a move route for event `who` (0 = this event, -1 = the player); wait: wait for it to finish
move = lambda do |who, *codes, wait: true, ind: 0|
  r = deep(iv(base_pg, :move_route))
  list = codes.map { |c| c.is_a?(Array) ? mv.(*c) : mv.(c) }
  setv(r, list: list + [mv.(0)], repeat: false, skippable: true)
  [cmd(209, ind, [who, r])] + list.map { |c| cmd(509, ind, [c]) } + (wait ? [cmd(210, ind, [])] : [])
end
say = ->(*boxes, ind: 0) { boxes.map { |b| cmd(101, ind, [b]) } }
exclaim = ->(who, ind: 0) { [cmd(355, ind, ["pbExclaim($game_map.events[#{who}])"]), cmd(106, ind, [20])] }
huh = ->(who) { [cmd(355, 0, ["pbExclaim($game_map.events[#{who}], 4)"]), cmd(106, 0, [20])] }   # ? bubble
hop = ->(who, n = 1) { move.(who, *([[14, [0, 0]]] * n)) }   # a little jump in place
indent = ->(list, n) { list.map { |c| c = deep(c); setv(c, indent: iv(c, :indent) + n); c } }
page = lambda do |src, gfx: nil, dir: nil, list: [], trigger: 0, sw: nil, self_sw: nil, through: false|
  pg = deep(src)
  setv(iv(pg, :graphic), character_name: gfx) unless gfx.nil?
  setv(iv(pg, :graphic), direction: dir, pattern: 0) unless dir.nil?
  setv(iv(pg, :condition), switch1_valid: !sw.nil?, switch1_id: sw || 1, switch2_valid: false,
       variable_valid: false, self_switch_valid: !self_sw.nil?, self_switch_ch: self_sw || "A")
  setv(pg, list: list + [cmd(0, 0, [])], trigger: trigger, move_type: 0, through: through, direction_fix: false, step_anime: false)
  setv(pg, move_route: deep(iv(base_pg, :move_route)).tap { |r| setv(r, list: [mv.(0)]) })
  pg
end
blank = ->(src, sw) { page.(src, gfx: "", sw: sw, through: true) }
ss = ->(id, ch = "A") { "$game_self_switches[[#{MAP}, #{id}, \"#{ch}\"]]" }
battle = lambda do |call, won|   # battle; lose = the scene stops here
  [cmd(111, 0, [12, call]), *indent.(won, 1), cmd(0, 1, []), cmd(411, 0, []), cmd(115, 1, []), cmd(0, 1, []), cmd(412, 0, [])]
end
cond = ->(script, list) { [cmd(111, 0, [12, script]), *indent.(list, 1), cmd(0, 1, []), cmd(412, 0, [])] }

# ---- the scene
talk = [
  *move.(RIV, 19), *move.(JAEL, 16), *move.(JEHU, 18),
  *hop.(RIV),
  *say.("#{RIVAL}: Let me join you. I'm the best trainer in Nazareth."),
  *huh.(JEHU),
  *say.("\\rJael: Barak came down this mountain with ten thousand men.", "\\rThey beat a whole army with iron chariots."),
  *say.("\\bJehu: We need real fighters, Jael.", "\\bNot boys who brag."),
  *hop.(RIV, 2),
  *say.("#{RIVAL}: Hey! Then watch me fight!"),
  *move.(JEHU, 16), *exclaim.(JEHU), *hop.(JEHU),
  *say.("\\bJehu: Wait. Someone's coming up the trail!"),
  *move.(JAEL, 16), *move.(RIV, 16), *exclaim.(RIV), *hop.(RIV, 2),
  *say.("#{RIVAL}: \\PN! Perfect timing.", "\\bCome here! I'll show them what I can do."),
]
# you walk up the middle path to stand in front of your friend (8,9)
walk_up = [
  *cond.("$game_player.x == 7", move.(-1, 3)),
  *move.(-1, 4, 4, 4, 4, 19),
]
rival_fight = [
  cmd(355, 0, ["pbTrainerIntro(:RIVAL1)"]),
  *say.("#{RIVAL}: Watch this, Jehu!"),
  *battle.("TrainerBattle.start(:RIVAL1, \"Blue\", pbGet(7) % 3 + 6)", [
    cmd(355, 0, ["pbTrainerEnd"]), cmd(355, 0, ["#{ss.(RIV)} = true"]),
    *hop.(RIV, 3),
    *say.("#{RIVAL}: That doesn't count!", "\\bMy Pokémon were tired from training."),
    *huh.(JEHU),
  ]),
]
aside = move.(RIV, 3, 17)   # your friend steps aside (to 9,8) and watches
jael_fight = [
  *move.(JAEL, 1, 16),       # Jael steps down in front of you
  *say.("\\rJael: Jehu, stay back. I'll test this one myself."),
  cmd(355, 0, ["pbTrainerIntro(:ZEALOTW)"]),
  *battle.("TrainerBattle.start(:ZEALOTW, \"Jael\")", [
    cmd(355, 0, ["pbTrainerEnd"]), cmd(121, 0, [JAEL_BEATEN, JAEL_BEATEN, 0]),
    *exclaim.(JEHU),
    *say.("\\rJael: You fight well, courier.", "\\rIsrael needs people like you."),
    *move.(RIV, 18), *hop.(RIV),
    *say.("#{RIVAL}: What about me?!"),
  ]),
]
run_off = [
  *move.(JEHU, 18), *exclaim.(JEHU), *hop.(JEHU, 2),
  *say.("\\bJehu: Jael! Roman soldiers on the road below!", "\\bThey must have heard the battles."),
  *move.(JAEL, 19), *exclaim.(JAEL), *hop.(JAEL), *exclaim.(RIV),
  *say.("\\rJael: Back to the hideout. Go!"),
  # Jael and Jehu run east, down the stairs and out of sight; your friend follows
  *move.(JAEL, [29, [5]], [37], 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, wait: false),
  *move.(JEHU, [29, [5]], [37], 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 1, 3, 3, 3, 3, 3, 3, 3, 3, 3, wait: false),
  cmd(106, 0, [12]),
  *move.(RIV, 16), *hop.(RIV, 2),
  *say.("#{RIVAL}: Hey! Wait for me!"),
  *move.(RIV, [29, [5]], [37], 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, wait: false),
  cmd(106, 0, [50]),
  *move.(-1, 19),
  cmd(121, 0, [DONE, DONE, 0]),
  *say.("Jael dropped something in her hurry!"),
  cmd(355, 0, ["pbQuestBanner(\"Quest updated\", \"The Zealots\") if defined?(pbQuestBanner)"]),
]
scene = [
  cmd(106, 0, [6]),
  # the camera looks up the trail at them (it follows you again as you walk up)
  cmd(203, 0, [8, 3, 4]),
  # the first time (or after losing to your friend): the whole talk
  *cond.("!#{ss.(RIV)}", talk),
  *cond.("#{ss.(RIV)}", say.("\\rJael: You're back. Good. Come here.")),
  *walk_up,
  *cond.("!#{ss.(RIV)}", rival_fight),
  *aside,
  *cond.("!$game_switches[#{JAEL_BEATEN}]", jael_fight),
  *run_off,
]
trig_src = page.(base_pg, gfx: "", list: scene, trigger: 1, through: true)
TRIGGERS.each do |x, y|
  e = deep(rival)
  id = evs.keys.max + 1
  setv(e, id: id, name: "Tabor scene", x: x, y: y, pages: [trig_src, blank.(base_pg, DONE)])
  evs[id] = e
end

# ---- the people: talk to them (coming from the north), gone once they've run off
setv(jehu, pages: [page.(base_pg, gfx: "NPC Zealot", dir: 6, list: say.("\\bZealot: This mountain is ours now.", "\\bKeep walking.")), blank.(base_pg, DONE)])
setv(jael, pages: [page.(base_pg, gfx: "NPC Zealot Woman", dir: 2, list: say.("\\rZealot: Barak came down this mountain and won.", "\\rSo will we.")),
                   blank.(base_pg, DONE)])
setv(rival, pages: [page.(base_pg, gfx: "trainer_RIVAL1", dir: 8, list: say.("#{RIVAL}: Not now. I'm busy.")), blank.(base_pg, DONE)])

# the Barak stone's picture (it pointed at a file that doesn't exist, so it was invisible)
stone = find.(/\ABarak stone/)
iv(stone, :pages).each { |pg| setv(iv(pg, :graphic), character_name: "Object rock grey") }

# the rubble on the summit stairs (copied from Nain's tomb rubble, which clears with the Nain
# quest): here it stays until the stairs are built (switch 83)
STAIRS_BUILT = 83
evs.values.select { |e| iv(e, :name) == "Rubble" }.each do |e|
  pg = iv(e, :pages)[0]
  setv(e, pages: [page.(pg, list: say.("Loose rocks from the new stairs.", "The stonecutters haven't cleared them yet.")),
                  page.(pg, gfx: "", sw: STAIRS_BUILT, through: true)])
end

# ---- what Jael dropped: in front of you, where she stood (8,8)
e = deep(rival)
id = evs.keys.max + 1
ball = page.(base_pg, gfx: "Object ball", dir: 2, sw: DONE,
             list: [cmd(111, 0, [12, "pbItemBall(:#{DROP})"]), cmd(123, 1, ["A", 0]), cmd(0, 1, []), cmd(412, 0, [])])
setv(e, id: id, name: "Jael's drop", x: 8, y: 8, pages: [blank.(base_pg, nil), ball, page.(base_pg, gfx: "", self_sw: "A", through: true)])
evs[id] = e
File.binwrite(f, Marshal.dump(m))

sf = "game/Data/System.rxdata"
s = Marshal.load(File.binread(sf))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(s))
puts "Tabor scene: triggers at #{TRIGGERS.inspect}; Jehu #{JEHU}, Jael #{JAEL}, friend #{RIV}; drop #{DROP}"
