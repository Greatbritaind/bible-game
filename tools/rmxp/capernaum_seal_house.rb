# encoding: utf-8
# Build sheet: the Capernaum Seal House (seal 3, Water), inside map 135 (run capernaum_guild.rb
# first: it makes the empty hall). Re-runnable.
#  - Classes NETMENDER, HIREDMAN, BOATBUILDER and LEADER_Nahum; teams for Abel, Mahlah, Dan, Uri, Nahum.
#  - Nahum: refuses at 2 seals and starts the strongbox quest (switches 65 and 73 "Levi called");
#    asks again while it's missing; takes it back once found (81) and battles (82 returned);
#    Capernaum Seal, HM03 Surf, TM03 Water Pulse.
#  - Four guild trainers on the way in, signs inside and out.
# Usage: ruby tools/rmxp/capernaum_seal_house.rb game
require_relative "stubs.rb"
require_relative "lib.rb"
require "fileutils"
module GameData; class Trainer; end; class TrainerType; end; end
G = ARGV[0] || "game"
D = File.join(G, "Data"); P = File.join(G, "PBS")
MAP, CAP = 135, 42
QUEST, LEVI, FOUND, RETURNED = 65, 73, 81, 82

def pbs_put(file, key, block)
  raw = File.binread(file); bom = raw.start_with?("\xEF\xBB\xBF".b); s = raw.force_encoding("UTF-8").sub(/\A﻿/, "")
  nl = s.include?("\r\n") ? "\r\n" : "\n"
  body = block.gsub("\n", nl)
  re = /^\[#{Regexp.escape(key)}\][^\n]*\n(?:(?!\[|#-).*\n?)*/
  s = s =~ re ? s.sub(re) { body } : s.rstrip + "#{nl}#-------------------------------#{nl}" + body
  File.binwrite(file, (bom ? "\xEF\xBB\xBF".b : "".b) + s.b)
end

# ---- classes (placeholder battle pictures copied from existing ones)
TYPES = [[:NETMENDER, "Net Mender", 1, 48, "WEAVER"], [:HIREDMAN, "Hired Man", 0, 40, "FISHERMAN"],
         [:BOATBUILDER, "Boat Builder", 0, 52, "TENTMAKER"]]
tt = Marshal.load(File.binread(File.join(D, "trainer_types.dat")))
TYPES.each do |id, name, gender, money, pic|
  t = deep(tt[:SHEPHERD])
  { id: id, real_name: name, gender: gender, base_money: money, skill_level: money }.each { |k, v| t.instance_variable_set(:"@#{k}", v) }
  tt[id] = t
  pbs_put(File.join(P, "trainer_types.txt"), id.to_s, "[#{id}]\nName = #{name}\nGender = #{gender == 0 ? 'Male' : 'Female'}\nBaseMoney = #{money}\n")
  dst = File.join(G, "Graphics/Trainers/#{id}.png")
  FileUtils.cp(File.join(G, "Graphics/Trainers/#{pic}.png"), dst) unless File.exist?(dst)
end
lead = deep(tt[:LEADER_Jotham]); lead.instance_variable_set(:@id, :LEADER_Nahum); tt[:LEADER_Nahum] = lead
pbs_put(File.join(P, "trainer_types.txt"), "LEADER_Nahum", "[LEADER_Nahum]\nName = Master\nGender = Male\nBaseMoney = 100\nBattleBGM = Battle Gym Leader\nVictoryBGM = Battle victory leader\n")
dst = File.join(G, "Graphics/Trainers/LEADER_Nahum.png")
FileUtils.cp(File.join(G, "Graphics/Trainers/FISHERMAN.png"), dst) unless File.exist?(dst)
File.binwrite(File.join(D, "trainer_types.dat"), Marshal.dump(tt))

# ---- teams
TEAMS = [
  [:FISHERMAN, "Abel", "They all slipped through my net!", [[:MAGIKARP, 22], [:MAGIKARP, 22], [:GOLDEEN, 24]]],
  [:NETMENDER, "Mahlah", "Now I have more holes to fix.", [[:POLIWAG, 23], [:WOOPER, 24]]],
  [:HIREDMAN, "Dan", "I only get paid for fish, not losses.", [[:PSYDUCK, 24], [:BARBOACH, 25]]],
  [:BOATBUILDER, "Uri", "Sunk. Like a boat with no patches.", [[:WINGULL, 25], [:QUAGSIRE, 25]]],
  [:LEADER_Nahum, "Nahum", "You fight like a full crew.", [[:GOLDEEN, 25], [:PSYDUCK, 25], [:BARBOACH, 26], [:POLIWHIRL, 27], [:GYARADOS, 29]]],
]
tr = Marshal.load(File.binread(File.join(D, "trainers.dat")))
proto = tr.values.first
TEAMS.each do |type, name, lose, team|
  t = deep(proto)
  { id: [type, name, 0], trainer_type: type, real_name: name, version: 0, items: [], real_lose_text: lose,
    pokemon: team.map { |sp, lv| { species: sp, level: lv } } }.each { |k, v| t.instance_variable_set(:"@#{k}", v) }
  tr[[type, name, 0]] = t
  pbs_put(File.join(P, "trainers.txt"), "#{type},#{name}", "[#{type},#{name}]\nLoseText = #{lose}\n" + team.map { |sp, lv| "Pokemon = #{sp},#{lv}\n" }.join)
end
File.binwrite(File.join(D, "trainers.dat"), Marshal.dump(tr))

# ---- switch names
sf = File.join(D, "System.rxdata")
sys = Marshal.load(File.binread(sf))
sw = iv(sys, :switches); sw[FOUND] = "Strongbox found"; sw[RETURNED] = "Strongbox returned"
sys.instance_variable_set(:@magic_number, iv(sys, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(sys))

# ---- events (copied from the Cana Seal House, which works the same way)
cana = load_map(89)
tpl_tr = iv(cana, :events)[5]          # a trainer
tpl_sign = iv(cana, :events)[1]        # a sign
hannah = iv(cana, :events)[7]
m = load_map(MAP); evs = iv(m, :events)
evs.delete_if { |_, e| iv(e, :name) != "Exit" }
say = ->(*boxes) { boxes.map { |b| cmd(101, 0, [b]) } }
with = ->(o, **h) { setv(o, **h); o }   # setv, returning the object
ind = ->(list, n) { list.map { |c| with.(deep(c), indent: n) } }
add = lambda do |e, name, x, y|
  id = (evs.keys.max || 0) + 1
  setv(e, id: id, name: name, x: x, y: y); evs[id] = e
end
page = lambda do |src, gfx: nil, dir: nil, list:, trigger: 0, sw: nil, sw2: nil, self_sw: nil|
  pg = deep(src)
  setv(iv(pg, :graphic), character_name: gfx) if gfx
  setv(iv(pg, :graphic), direction: dir) if dir
  setv(iv(pg, :condition), switch1_valid: !sw.nil?, switch1_id: sw || 1, switch2_valid: !sw2.nil?, switch2_id: sw2 || 1,
       variable_valid: false, self_switch_valid: !self_sw.nil?, self_switch_ch: self_sw || "A")
  setv(pg, list: list + [cmd(0, 0, [])], trigger: trigger)
  pg
end

# trainers: [type, name, x, y, facing, sight, sprite, colour, before, after]
[[:FISHERMAN, "Abel", 10, 13, 4, 3, "Trainer_FISHERMAN", "b",
  ["Fisherman: We fish all night on this lake.", "I'm wide awake!"], ["Fisherman: We fish at night.", "The fish can't see the nets in the dark."]],
 [:NETMENDER, "Mahlah", 5, 12, 8, 3, "trainer_WEAVER", "r",
  ["Net Mender: Every morning, the nets come back torn.", "I fix them all!"], ["Net Mender: A good net takes a hundred knots.", "Miss one, and the fish get out."]],
 [:HIREDMAN, "Dan", 7, 7, 6, 4, "aFisherman2", "b",
  ["Hired Man: I don't own a boat.", "I work on someone else's!"], ["Hired Man: Boat owners hire men like me.", "We get paid by the day."]],
 [:BOATBUILDER, "Uri", 13, 5, 2, 4, "Trainer_TENTMAKER", "b",
  ["Boat Builder: I build boats and patch them.", "Let's see if you float!"], ["Boat Builder: We patch old boats with any wood we have.", "Nothing gets thrown away."]],
].each do |type, name, x, y, dir, sight, sprite, c, before, after|
  p0 = page.(iv(tpl_tr, :pages)[0], gfx: sprite, dir: dir, trigger: 2, list: [
    cmd(355, 0, ["pbTrainerIntro(:#{type})"]), cmd(355, 0, ["pbNoticePlayer(get_self)"]),
    *say.(*before.map { |b| "\\#{c}#{b}" }),
    cmd(111, 0, [12, "TrainerBattle.start(:#{type}, \"#{name}\")"]), cmd(123, 1, ["A", 0]), cmd(0, 1, []),
    cmd(412, 0, []), cmd(355, 0, ["pbTrainerEnd"])])
  p1 = page.(iv(tpl_tr, :pages)[1], gfx: sprite, dir: dir, list: say.(*after.map { |b| "\\#{c}#{b}" }), self_sw: "A")
  add.(with.(deep(tpl_tr), pages: [p0, p1]), "Trainer(#{sight}) #{name}", x, y)
end

SIGN = say.("CAPERNAUM SEAL HOUSE", "Master: Nahum the Guild Master", "\"Many hands pull the net.\"")
[[7, 16], [11, 16]].each { |x, y| add.(with.(deep(tpl_sign), pages: [page.(iv(tpl_sign, :pages)[0], list: SIGN)]), "Sign", x, y) }

# Nahum
N = "Trainer_OLD FISHERMAN"
hp = iv(hannah, :pages)[0]
refuse = [cmd(111, 0, [12, "$player.badge_count >= 2"]),
          *ind.(say.("\\bNahum: No battles today.", "\\bOur strongbox was stolen last night.",
                     "\\bIt holds the guild's money", "\\bfor Herod's fishing tax.",
                     "\\bWithout it, we lose our right to fish.", "\\bForty families will go hungry.",
                     "\\bMy dock guards saw two strangers", "\\brunning toward Arbel Forest."), 1),
          cmd(121, 1, [QUEST, QUEST, 0]), cmd(121, 1, [LEVI, LEVI, 0]), cmd(0, 1, []),
          cmd(411, 0, []), *ind.(say.("\\bNahum: Come back when you carry two seals."), 1), cmd(0, 1, []), cmd(412, 0, [])]
battle = [cmd(355, 0, ["pbTrainerIntro(:LEADER_Nahum)"]),
          cmd(111, 0, [12, "TrainerBattle.start(:LEADER_Nahum, \"Nahum\")"]),
          *ind.(say.("\\bNahum: You fight like a full crew.", "\\bHere is the Capernaum Seal."), 1),
          cmd(355, 1, ["$player.badges[2] = true"]),
          with.(deep(iv(hp, :list).find { |c| iv(c, :code) == 249 }), indent: 1),
          cmd(101, 1, ["\\PN received the Capernaum Seal!"]),
          cmd(355, 1, ["pbReceiveItem(:HM03)"]),
          *ind.(say.("\\bNahum: With Surf, your Pokémon can carry you", "\\bacross the water."), 1),
          cmd(355, 1, ["pbReceiveItem(:TM03)"]),
          cmd(123, 1, ["A", 0]), cmd(0, 1, []),
          cmd(412, 0, []), cmd(355, 0, ["pbTrainerEnd"])]
returned = [*say.("\\bNahum: You found it!", "\\bEvery coin is still here.",
                  "\\bZealots? They said they took it back from Herod?", "\\bThey took it from fishermen."),
            cmd(355, 0, ["$bag.remove(:STRONGBOX) if GameData::Item.exists?(:STRONGBOX)"]),
            cmd(121, 0, [RETURNED, RETURNED, 0]),
            *say.("\\bNahum: You've earned a real battle.", "\\bMany hands pull the net. Let's see yours!"), *battle]
again = [*say.("\\bNahum: Ready for that battle?", "\\bMany hands pull the net. Let's see yours!"), *battle]
nahum = with.(deep(hannah), pages: [
  page.(hp, gfx: N, dir: 2, list: refuse),
  page.(hp, gfx: N, dir: 2, sw: QUEST, list: say.("\\bNahum: Please, find that strongbox.", "\\bTry Arbel Forest.")),
  page.(hp, gfx: N, dir: 2, sw: FOUND, list: returned),
  page.(hp, gfx: N, dir: 2, sw: RETURNED, list: again),
  page.(hp, gfx: N, dir: 2, self_sw: "A", list: say.("\\bNahum: I lost two crews this year.", "\\bSimon's, and Zebedee's sons.",
                                                      "\\bThey left their nets to follow the teacher.", "\\bLeft them right there on the shore!")),
])
add.(nahum, "Master Nahum", 9, 4)
File.binwrite(format(File.join(D, "Map%03d.rxdata"), MAP), Marshal.dump(m))

# the sign outside (Capernaum, by the north door)
cap = load_map(CAP)
sign = iv(cap, :events).values.find { |e| iv(e, :name) == "Sign" && iv(e, :x) == 47 && iv(e, :y) == 13 }
setv(iv(sign, :pages)[0], list: SIGN + [cmd(0, 0, [])]) if sign
File.binwrite(format(File.join(D, "Map%03d.rxdata"), CAP), Marshal.dump(cap))
puts "Capernaum Seal House: #{evs.size} events"
