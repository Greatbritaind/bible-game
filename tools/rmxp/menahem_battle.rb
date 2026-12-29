# Menahem's entrance and battle (Britain, Dec 29).
# Floor 1: with the Contestant's Token the guard steps aside and says to go down the hall to the battlefield;
#   Mr. Dawson is gone, and the tunnel door (15,17) takes you to the field.
# Field (187): you come out of the top-right door (12,5). The announcer calls you out, you walk to the spot
#   facing Menahem (his place mirrored across the centre line, so it follows wherever Britain puts him),
#   a "!" goes over his head, he laughs at the challenge, and you battle. Win: the Tiberias Seal (seal 5),
#   HM02 Fly and TM35 Flamethrower. Both top doors lead back to the tunnel.
# Switches 101 "Stadium: walked onto the field", 102 "Stadium: Menahem beaten". Re-runnable.
require "fileutils"
require_relative "stubs"
module GameData; class Trainer; end; class TrainerType; end; end
D = "game/Data"; P = "game/PBS"; F1 = 182; FIELD = 187
SW_TOKEN = 98; SW_IN = 101; SW_WON = 102
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
def u(s) = s.to_s.dup.force_encoding("UTF-8")
$tmpl = iv(load_map(156), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
$cmd0 = iv(iv($tmpl, :pages)[0], :list)[0]; $mv0 = iv(iv(iv($tmpl, :pages)[0], :move_route), :list).last
def cmd(code, ind, prm) = set(dup($cmd0), code: code, indent: ind, parameters: prm)
def say(name, col, boxes, ind = 0)
  boxes.each_with_index.flat_map do |b, n|
    l1, l2 = b.split("\n", 2)
    [cmd(101, ind, [(n == 0 && name ? "\\#{col}#{name}: " : "\\#{col}") + l1])] + (l2 ? [cmd(401, ind, [l2])] : [])
  end
end
def page(list, char: "", dir: 2, trigger: 0, sw: nil, self_a: false, through: false)
  pg = dup(iv($tmpl, :pages)[0])
  set(iv(pg, :condition), switch1_valid: !sw.nil?, switch1_id: sw || 1, switch2_valid: false, variable_valid: false, self_switch_valid: self_a, self_switch_ch: "A")
  set(iv(pg, :graphic), character_name: char, character_hue: 0, direction: dir, pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  set(iv(pg, :move_route), repeat: true, skippable: false, list: [dup($mv0)])
  set(pg, move_type: 0, trigger: trigger, through: through, direction_fix: false, step_anime: false, walk_anime: true, always_on_top: false, list: list + [cmd(0, 0, [])])
end
EXIT = iv(load_map(161), :events).values.find { |e| iv(e, :name) == "Exit" }
def door_cmds(to, x, y, dir, pre = [])
  l = dup(iv(iv(EXIT, :pages)[0], :list))[0..-2]
  l.each { |c| iv(c, :parameters).replace([0, to, x, y, dir, 1]) if iv(c, :code) == 201 }
  pre + l
end

# ---- trainer class and team (placeholder battle picture until Britain's arrives)
tt = Marshal.load(File.binread("#{D}/trainer_types.dat"))
t = dup(tt[:LEADER_Asa]); set(t, id: :LEADER_Menahem); tt[:LEADER_Menahem] = t
File.binwrite("#{D}/trainer_types.dat", Marshal.dump(tt))
pbs = "#{P}/trainer_types.txt"; txt = File.read(pbs, encoding: "bom|utf-8")
unless txt.include?("[LEADER_Menahem]\n")
  blk = txt[/\[LEADER_Asa\]\n(.*?)(?=#-------------------------------|\z)/m, 1]
  txt = txt.rstrip + "\n#-------------------------------\n[LEADER_Menahem]\n" + blk.rstrip + "\n"
  File.write(pbs, "\uFEFF" + txt)
end
pic = "game/Graphics/Trainers/LEADER_Menahem.png"
FileUtils.cp("game/Graphics/Trainers/LEADER_Blaine.png", pic) unless File.exist?(pic)   # placeholder until her picture arrives
TEAM = [[:NINETALES, 36], [:RAPIDASH, 36], [:PYROAR, 37], [:ARCANINE, 38]]; LOSE = "The crowd is cheering for you, not me!"
td = Marshal.load(File.binread("#{D}/trainers.dat")); proto = td.values.first
tr = dup(proto); set(tr, id: [:LEADER_Menahem, "Menahem", 0], trainer_type: :LEADER_Menahem, real_name: "Menahem", version: 0,
                     items: [:HYPERPOTION, :HYPERPOTION], real_lose_text: LOSE, pokemon: TEAM.map { |sp, lv| { species: sp, level: lv } })
td[[:LEADER_Menahem, "Menahem", 0]] = tr; File.binwrite("#{D}/trainers.dat", Marshal.dump(td))
f = "#{P}/trainers.txt"; s = File.read(f, encoding: "bom|utf-8")
block = "[LEADER_Menahem,Menahem]\nItems = HYPERPOTION,HYPERPOTION\nLoseText = #{LOSE}\n" + TEAM.map { |sp, lv| "Pokemon = #{sp},#{lv}\n" }.join
re = /^\[LEADER_Menahem,Menahem\]\n(?:(?!\[|#-).*\n?)*/
s = s =~ re ? s.sub(re) { block } : s.rstrip + "\n#-------------------------------\n" + block
File.write(f, "\uFEFF" + s)

# ---- floor 1: guard's line, no Mr. Dawson, the tunnel door
m = load_map(F1); evs = iv(m, :events)
g = evs.values.find { |e| u(iv(e, :name)) == "Guard" }
l = iv(iv(g, :pages)[0], :list)
i = l.index { |c| iv(c, :code) == 101 && u(iv(c, :parameters)[0]).include?("crowd is waiting") }
l.insert(i + 1, *say(nil, "b", ["Go down the hall to the battlefield."], 1)) if i && l[i + 1] && !u(iv(l[i + 1], :parameters)[0]).include?("down the hall")
aside = evs.values.find { |e| u(iv(e, :name)) == "Guard (aside)" }
iv(iv(aside, :pages)[1], :list).replace(say("Herod's guard", "b", ["Go down the hall to the battlefield."]) + [cmd(0, 0, [])])
evs.delete_if { |_, e| ["Mr. Dawson (field not built)", "Door: battlefield"].include?(u(iv(e, :name))) }
id = evs.keys.max + 1
evs[id] = set(dup($tmpl), id: id, name: "Door: battlefield", x: 15, y: 17,
              pages: [page([], through: true), page(door_cmds(FIELD, 12, 5, 2, [cmd(111, 0, [0, SW_WON, 1]), cmd(121, 1, [SW_IN, SW_IN, 0]), cmd(0, 1, []), cmd(412, 0, [])]), trigger: 1, sw: SW_TOKEN)])
File.binwrite(mapfile(F1), Marshal.dump(m))

# ---- the field
fm = load_map(FIELD); fe = iv(fm, :events)
men = fe.values.find { |e| u(iv(e, :name)) == "Master Menahem" }
mid = iv(men, :id)
WALK = <<~RB.strip
  m = $game_map.events[#{mid}]; tx = 19 - m.x; ty = m.y
  r = RPG::MoveRoute.new; r.repeat = false; r.skippable = true; r.list = []
  dy = ty - $game_player.y; dx = tx - $game_player.x
  dy.abs.times { r.list << RPG::MoveCommand.new(dy > 0 ? 1 : 4) }
  dx.abs.times { r.list << RPG::MoveCommand.new(dx > 0 ? 3 : 2) }
  r.list << RPG::MoveCommand.new(tx < m.x ? 18 : 17); r.list << RPG::MoveCommand.new(0)
  $game_player.force_move_route(r)
RB
FACE = "m = $game_map.events[#{mid}]; m.turn_toward_player"
taunt = say("Menahem", "b", ["Ha ha ha! A runner's token\nin a stranger's hand?", "The king's games need a real show.", "Let's see if your Pokémon\ncan stand the heat!"])
fight = [cmd(355, 0, ["pbTrainerIntro(:LEADER_Menahem)"]), cmd(111, 0, [12, "TrainerBattle.start(:LEADER_Menahem, \"Menahem\")"]),
         *say("Menahem", "b", ["The crowd is cheering for you, not me!", "You've earned this. The Tiberias Seal."], 1),
         cmd(355, 1, ["$player.badges[4] = true"]), cmd(249, 1, [set(RPG::AudioFile.allocate, name: "Badge get", volume: 100, pitch: 100)]),
         *say(nil, "b", ["\\PN received the Tiberias Seal!"], 1).each { |c| iv(c, :parameters)[0] = u(iv(c, :parameters)[0]).sub("\\b", "") },
         cmd(355, 1, ["pbReceiveItem(:HM02)"]),
         *say("Menahem", "b", ["That's Fly. With five seals,\nyour Pokémon can carry you", "to any town you've been to."], 1),
         cmd(355, 1, ["pbReceiveItem(:TM35)"]),
         *say("Menahem", "b", ["And that TM is Flamethrower.", "A little fire for the road."], 1),
         cmd(121, 1, [SW_WON, SW_WON, 0]), cmd(355, 1, ["pbSetSelfSwitch(#{mid}, \"A\", true)"]), cmd(0, 1, []), cmd(412, 0, []),
         cmd(355, 0, ["pbTrainerEnd"])]
after = say("Menahem", "b", ["The king will hear about you.", "Whether that's good news...\nwe'll see."])
iv(men, :pages).replace([page(taunt + fight, char: "NPC Menahem", dir: 2), page(after, char: "NPC Menahem", dir: 2, self_a: true)])
fe.delete_if { |_, e| ["Announcer", "Door: tunnel"].include?(u(iv(e, :name))) }
intro = [cmd(121, 0, [SW_IN, SW_IN, 1]), cmd(106, 0, [10]),
         *say("Announcer", "b", ["People of Tiberias!", "A new challenger steps out\nin the runner's place!",
                                 "Facing Menahem, keeper of\nthe king's own palace!"]),
         cmd(355, 0, [WALK]), cmd(210, 0, []), cmd(355, 0, [FACE]), cmd(106, 0, [6]),
         cmd(355, 0, ["pbExclaim($game_map.events[#{mid}])"]), cmd(106, 0, [10]),
         *taunt, *fight]
id = fe.keys.max + 1
fe[id] = set(dup($tmpl), id: id, name: "Announcer", x: 0, y: 0, pages: [page([], through: true), page(intro, trigger: 3, sw: SW_IN, through: true)])
[[7, 4], [12, 4]].each do |x, y|
  id = fe.keys.max + 1
  fe[id] = set(dup($tmpl), id: id, name: "Door: tunnel", x: x, y: y, pages: [page(door_cmds(F1, 15, 18, 2), trigger: 1)])
end
File.binwrite(mapfile(FIELD), Marshal.dump(fm))
sf = "#{D}/System.rxdata"; sys = Marshal.load(File.binread(sf))
iv(sys, :switches)[SW_IN] = "Stadium: walked onto the field"; iv(sys, :switches)[SW_WON] = "Stadium: Menahem beaten"
set(sys, magic_number: iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "Menahem's entrance and battle built"
