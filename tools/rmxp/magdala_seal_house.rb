# encoding: utf-8
# Build sheet: the Magdala Seal House (seal 4, Poison), map 159: Britain's three brine rooms.
# Asa the Salt Master, five trainers, the guide, the signs, and the front door from Magdala.
# Differences from the sheet (Dec 15): the brine is the "Brine" autotile (terrain tag 20: slides
# like ice, normal battle background); Venoshock isn't in the game, so Asa gives TM84 Poison Jab;
# her first room has no trainers, so trainers 1-2 are in the middle room, 3-4 and 5 in the last.
# Spots and facings as Britain moved them in the editor (Dec 15). The doors between the rooms:
# tools/rmxp/seal_house_doors.rb; the crates: tools/rmxp/slide_blocks.rb.
# Usage: ruby tools/rmxp/magdala_seal_house.rb game     (re-runnable)
require_relative "stubs.rb"
require_relative "lib.rb"
require "fileutils"
module GameData; class Trainer; end; class TrainerType; end; end
G = ARGV[0] || "game"
D = File.join(G, "Data"); P = File.join(G, "PBS")
MAP, MAG = 159, 156
DOOR = [34, 29]          # the seal house door in Magdala
ENTRY = [11, 20]         # where you land inside: on the mat (the exit is the tile below it)

def pbs_put(file, key, block)
  raw = File.binread(file); bom = raw.start_with?("\xEF\xBB\xBF".b); s = raw.force_encoding("UTF-8").sub(/\A﻿/, "")
  nl = s.include?("\r\n") ? "\r\n" : "\n"
  body = block.gsub("\n", nl)
  re = /^\[#{Regexp.escape(key)}\][^\n]*\n(?:(?!\[|#-).*\n?)*/
  s = s =~ re ? s.sub(re) { body } : s.rstrip + "#{nl}#-------------------------------#{nl}" + body
  File.binwrite(file, (bom ? "\xEF\xBB\xBF".b : "".b) + s.b)
end

# ---- classes (placeholder battle pictures copied from existing ones)
TYPES = [[:FISHSALTER, "Fish Salter", 1, 52, "SPICETRADER"], [:BRINEWORKER, "Brine Worker", 0, 52, "PLOWMAN"],
         [:JARMAKER, "Jar Maker", 1, 52, "STONECUTTERF"], [:SAUCEMAKER, "Sauce Maker", 0, 56, "BAKER"],
         [:SALTHAULER, "Salt Hauler", 0, 56, "THRESHER"]]
tt = Marshal.load(File.binread(File.join(D, "trainer_types.dat")))
TYPES.each do |id, name, gender, money, pic|
  t = deep(tt[:SHEPHERD])
  { id: id, real_name: name, gender: gender, base_money: money, skill_level: money }.each { |k, v| t.instance_variable_set(:"@#{k}", v) }
  tt[id] = t
  pbs_put(File.join(P, "trainer_types.txt"), id.to_s, "[#{id}]\nName = #{name}\nGender = #{gender == 0 ? 'Male' : 'Female'}\nBaseMoney = #{money}\n")
  dst = File.join(G, "Graphics/Trainers/#{id}.png")
  FileUtils.cp(File.join(G, "Graphics/Trainers/#{pic}.png"), dst) unless File.exist?(dst)
end
lead = deep(tt[:LEADER_Nahum]); lead.instance_variable_set(:@id, :LEADER_Asa); tt[:LEADER_Asa] = lead
pbs_put(File.join(P, "trainer_types.txt"), "LEADER_Asa", "[LEADER_Asa]\nName = Master\nGender = Male\nBaseMoney = 100\nBattleBGM = Battle Gym Leader\nVictoryBGM = Battle victory leader\n")
dst = File.join(G, "Graphics/Trainers/LEADER_Asa.png")
FileUtils.cp(File.join(G, "Graphics/Trainers/ELDER.png"), dst) unless File.exist?(dst)
File.binwrite(File.join(D, "trainer_types.dat"), Marshal.dump(tt))

# ---- teams
TEAMS = [
  [:FISHSALTER, "Naamah", "I've been salted!", [[:GRIMER, 29], [:GLOOM, 29]]],
  [:BRINEWORKER, "Obed", "Slipped up.", [[:CROAGUNK, 30], [:GOLBAT, 30]]],
  [:JARMAKER, "Tikvah", "Cracked like a cheap jar.", [[:EKANS, 30], [:SKORUPI, 30]]],
  [:SAUCEMAKER, "Malachi", "That stinks. Like my sauce.", [[:GRIMER, 30], [:WEEPINBELL, 31]]],
  [:SALTHAULER, "Elam", "All that walking for nothing.", [[:NIDORINO, 31], [:ARBOK, 31]]],
  [:LEADER_Asa, "Asa", "You kept your footing.", [[:SKORUPI, 31], [:CROAGUNK, 31], [:ARBOK, 32], [:GOLBAT, 32], [:MUK, 34]]],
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

# ---- events (copied from the Cana Seal House, which works the same way)
cana = load_map(89)
tpl_tr = iv(cana, :events)[5]; tpl_sign = iv(cana, :events)[1]; hannah = iv(cana, :events)[7]; tpl_exit = iv(cana, :events)[3]
m = load_map(MAP); evs = iv(m, :events)
evs.delete_if { |_, e| iv(e, :name) != "SlideBlock" && !iv(e, :name).to_s.start_with?("Door:") }   # everything but the slide blocks comes from this script
say = ->(*boxes) { boxes.map { |b| cmd(101, 0, [b]) } }
with = ->(o, **h) { setv(o, **h); o }
ind = ->(list, n) { list.map { |c| with.(deep(c), indent: n) } }
add = lambda do |e, name, x, y|
  id = (evs.keys.max || 0) + 1
  setv(e, id: id, name: name, x: x, y: y); evs[id] = e
end
page = lambda do |src, gfx: nil, dir: nil, list:, trigger: 0, self_sw: nil|
  pg = deep(src)
  setv(iv(pg, :graphic), character_name: gfx) if gfx
  setv(iv(pg, :graphic), direction: dir) if dir
  setv(iv(pg, :condition), switch1_valid: false, switch2_valid: false, variable_valid: false,
       self_switch_valid: !self_sw.nil?, self_switch_ch: self_sw || "A")
  setv(pg, list: list + [cmd(0, 0, [])], trigger: trigger)
  pg
end

# the mat: back out to Magdala, on the steps below the door
ex = deep(tpl_exit); iv(iv(ex, :pages)[0], :list).each { |c| iv(c, :parameters)[1..4] = [MAG, DOOR[0], DOOR[1] + 1, 2] if iv(c, :code) == 201 }
add.(ex, "Exit", ENTRY[0], ENTRY[1] + 1)

# trainers: [type, name, x, y, facing, sight, sprite, colour, before, after]   sight covers dry floor only
[[:FISHSALTER, "Naamah", 28, 17, 2, 2, "aWoman 2", "r",
  ["Fish Salter Naamah: We pack the fish in salt.", "It keeps for months!"], ["Fish Salter Naamah: Salt keeps fish from going bad.", "That's why salt was worth so much.", "Sorry about the floor.", "We spill brine all day long."]],
 [:BRINEWORKER, "Obed", 37, 17, 4, 2, "aJudean Trainer 1", "b",
  ["Brine Worker Obed: Careful! The brine is slippery.", "Ha! Too late!"], ["Brine Worker Obed: Brine is just very salty water.", "We soak the fish in it for days.", "Those salt piles are too heavy to move.", "The fish crates slide, though!"]],
 [:JARMAKER, "Tikvah", 58, 14, 2, 3, "aMarket Vendor1", "r",
  ["Jar Maker Tikvah: Every fish needs a jar!", "I make a hundred a day."], ["Jar Maker Tikvah: These jars go out on ships.", "Some cross the Great Sea!", "Watch out for loose fish crates.", "They skid all over this floor."]],
 [:SAUCEMAKER, "Malachi", 51, 18, 2, 2, "Man 6", "b",
  ["Sauce Maker Malachi: Smell that? That's fish sauce.", "People pay a lot for it!"], ["Sauce Maker Malachi: We leave fish in the sun for weeks.", "Then we sell the juice. Delicious!", "Nobody mops in here.", "The brine would just come back."]],
 [:SALTHAULER, "Elam", 52, 12, 6, 2, "aFisherman2", "b",
  ["Salt Hauler Elam: I carry salt up from the Dead Sea.", "It's a long, hot walk!"], ["Salt Hauler Elam: The Dead Sea is so salty,", "nothing can live in it.", "I dump the salt wherever there's room.", "Asa hates that."]],
].each do |type, name, x, y, dir, sight, sprite, c, before, after|
  first = ->(lines) { lines.each_with_index.map { |b, i| "\\#{c}#{i.zero? ? b : b}" } }
  p0 = page.(iv(tpl_tr, :pages)[0], gfx: sprite, dir: dir, trigger: 2, list: [
    cmd(355, 0, ["pbTrainerIntro(:#{type})"]), cmd(355, 0, ["pbNoticePlayer(get_self)"]),
    *say.(*first.(before)),
    cmd(111, 0, [12, "TrainerBattle.start(:#{type}, \"#{name}\")"]), cmd(123, 1, ["A", 0]), cmd(0, 1, []),
    cmd(412, 0, []), cmd(355, 0, ["pbTrainerEnd"])])
  p1 = page.(iv(tpl_tr, :pages)[1], gfx: sprite, dir: dir, list: say.(*first.(after)), self_sw: "A")
  add.(with.(deep(tpl_tr), pages: [p0, p1]), "Trainer(#{sight}) #{name}", x, y)
end

# the guide, just inside the door (one page: what he says depends on the seal)
gp = iv(tpl_sign, :pages)[0]
guide = with.(deep(tpl_sign), pages: [page.(iv(hannah, :pages)[0], gfx: "aOld Man 1", dir: 2, list: [
  cmd(111, 0, [12, "$player.badges[3]"]),
  *ind.(say.("\\bGuide: You kept your feet on Asa's brine!", "\\bNot many can say that."), 1), cmd(0, 1, []),
  cmd(411, 0, []),
  *ind.(say.("\\bGuide: Welcome to the salt works!", "\\bWatch your step. The floor is all brine.",
             "\\bPardon the mess.", "\\bSalt piles and fish crates everywhere!",
             "\\bOnce you start sliding, you can't stop", "\\buntil you hit something.",
             "\\bBump a fish crate and it slides away.", "\\bThen you can use it to stop yourself!",
             "\\bAsa's Pokémon are Poison type.", "\\bBring Antidotes!",
             "\\bGround moves hit Poison hard.", "\\bDiglett, Sandshrew, Cubone, Wooper... any of those."), 1),
  cmd(0, 1, []), cmd(412, 0, [])])])
add.(guide, "Guide", 12, 18)

SIGN = say.("MAGDALA SEAL HOUSE", "Master: Asa the Salt Master", "\"A little salt goes a long way.\"")
[[9, 19], [13, 19]].each { |x, y| add.(with.(deep(tpl_sign), pages: [page.(gp, list: SIGN)]), "Sign", x, y) }

# Asa, on the dry strip at the top
hp = iv(hannah, :pages)[0]
ASA = "NPC Asa"
battle = [*say.("\\bAsa: You made it across the brine!", "\\bMost people end up in a salt pile.",
                "\\bEverything in Magdala runs on salt.", "\\bFish, money, even my temper.",
                "\\bLet's see if your Pokémon", "\\bcan stand a little poison!"),
          cmd(355, 0, ["pbTrainerIntro(:LEADER_Asa)"]),
          cmd(111, 0, [12, "TrainerBattle.start(:LEADER_Asa, \"Asa\")"]),
          *ind.(say.("\\bAsa: You kept your footing.", "\\bHere is the Magdala Seal."), 1),
          cmd(355, 1, ["$player.badges[3] = true"]),
          with.(deep(iv(hp, :list).find { |c| iv(c, :code) == 249 }), indent: 1),
          cmd(101, 1, ["\\PN received the Magdala Seal!"]),
          cmd(355, 1, ["pbReceiveItem(:TM84)"]),
          *ind.(say.("\\bAsa: That TM jabs with poison.", "\\bIt might poison the target, too."), 1),
          *ind.(say.("\\bSalt is no good without fish.", "\\bTake my Good Rod, too."), 1),
          cmd(355, 1, ["pbReceiveItem(:GOODROD)"]),
          cmd(123, 1, ["A", 0]), cmd(0, 1, []),
          cmd(412, 0, []), cmd(355, 0, ["pbTrainerEnd"])]
after = say.("\\bAsa: A woman from town came back from hearing that teacher.",
             "\\bHe told them, \"You are the salt of the earth.\"", "\\bSalt! Like he was talking to me.",
             "\\bHe said salt that loses its taste is good for nothing.", "\\bI can't stop thinking about it.")
# (anyone who beat Asa before he gave out the Good Rod gets it now)
after = [cmd(111, 0, [12, "!$bag.has?(:GOODROD)"]),
         *ind.(say.("\\bAsa: Wait! I never gave you my Good Rod.", "\\bSalt is no good without fish. Here!"), 1),
         cmd(355, 1, ["pbReceiveItem(:GOODROD)"]),
         cmd(0, 1, []), cmd(412, 0, []), *after]
asa =with.(deep(hannah), pages: [page.(hp, gfx: ASA, dir: 2, list: battle), page.(hp, gfx: ASA, dir: 2, self_sw: "A", list: after)])
add.(asa, "Master Asa", 56, 8)
File.binwrite(format(File.join(D, "Map%03d.rxdata"), MAP), Marshal.dump(m))

# ---- Magdala: the front door (a copy of Cana's seal house door) and the sign outside
cana_town = load_map(86)
cdoor = iv(cana_town, :events).values.find { |e| iv(e, :pages).any? { |pg| iv(pg, :list).any? { |c| iv(c, :code) == 201 && iv(c, :parameters)[1] == 89 } } }
mag = load_map(MAG); mevs = iv(mag, :events)
mevs.delete_if { |_, e| ["Seal House door", "Seal House sign"].include?(iv(e, :name)) }
door = deep(cdoor); iv(door, :pages).each { |pg| iv(pg, :list).each { |c| iv(c, :parameters)[1..4] = [MAP, ENTRY[0], ENTRY[1], 8] if iv(c, :code) == 201 } }
id = mevs.keys.max.to_i + 1; setv(door, id: id, name: "Seal House door", x: DOOR[0], y: DOOR[1]); mevs[id] = door
sign = deep(tpl_sign); setv(iv(sign, :pages)[0], list: SIGN + [cmd(0, 0, [])])
id += 1; setv(sign, id: id, name: "Seal House sign", x: DOOR[0] + 2, y: DOOR[1] + 2); mevs[id] = sign
t = iv(mag, :data); raw = iv(t, :d); w, h = raw.unpack("l<5")[1, 2]; dd = raw.byteslice(20..).unpack("s<*")
dd[w * h + (DOOR[1] + 2) * w + DOOR[0] + 2] = 1337          # a signpost (the same as Route 5's)
t.instance_variable_set(:@d, raw.byteslice(0, 20) + dd.pack("s<*"))
File.binwrite(format(File.join(D, "Map%03d.rxdata"), MAG), Marshal.dump(mag))
puts "Magdala Seal House: #{evs.size} events; door in Magdala at #{DOOR.join(',')}"
