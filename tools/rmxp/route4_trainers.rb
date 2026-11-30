# Route 4 (map 125): trainer classes, teams, wild Pokemon and the 10 trainer events (west to east).
# From Britain's build sheet (Nov 30). Trainers stand where FireRed's Route 4 has them, turn at random,
# and see 4 tiles (Elkanah 5); spots are checked so no two trainers can see the same tile.
# Safe to run again. Usage: ruby tools/rmxp/route4_trainers.rb game
require "fileutils"
require_relative "stubs.rb"
module GameData; class Trainer; end; class TrainerType; end; class Encounter; end; end
G = ARGV[0] or abort "usage: route4_trainers.rb GAME_DIR"
D = File.join(G, "Data"); P = File.join(G, "PBS")
MAP = 125
TYPES = [  # id, name, gender (0 male, 1 female), money, placeholder battle picture
  [:GOATHERD, "Goatherd", 0, 36, "SHEPHERD"], [:HARVESTER, "Harvester", 1, 36, "WEAVER"],
  [:PLOWMAN, "Plowman", 0, 40, "BAKER"], [:PILGRIM, "Pilgrim", 1, 44, "ELDER_F"],
  [:BEEKEEPER, "Beekeeper", 1, 44, "SPICETRADER"], [:THRESHER, "Thresher", 0, 40, "TENTMAKER"],
]
# type, name, lose text, team, x, y, sight, overworld sprite, color, before (2 boxes), after (2 boxes)
TRAINERS = [
  [:SHEPHERD, "Elon", "Even my flock ran off.", [[:WOOLOO, 17], [:MAREEP, 18]], 8, 21, 4, "Trainer_SHEPHERD", "b",
   ["My sheep know my voice.", "Do your Pokémon know yours?"], ["A good shepherd counts every sheep.", "If one goes missing, he goes looking."]],
  [:GOATHERD, "Seth", "Baa. That's goat for \"ouch.\"", [[:SKIDDO, 19]], 11, 12, 4, "NPC Gad", "b",
   ["My goat can climb anything.", "Even you!"], ["Goats eat everything.", "Even my sandals, once."]],
  [:HARVESTER, "Judith", "I dropped my whole bundle!", [[:ODDISH, 18], [:BELLSPROUT, 19]], 18, 14, 4, "NPC Miriam", "r",
   ["It's barley harvest.", "No time to rest!"], ["Barley comes first, then wheat.", "Barley is ready around Passover."]],
  [:SPICETRADER, "Keziah", "That cost me more than cinnamon.", [[:PETILIL, 19], [:NIDORANfE, 20]], 23, 12, 4, "trainer_SPICETRADER", "r",
   ["Caravans use this road every day.", "Want to trade?"], ["Traders go from Egypt to Damascus.", "They all pass through this valley."]],
  [:PLOWMAN, "Jesse", "I looked back and lost my row.", [[:TAUROS, 20]], 24, 22, 4, "aFarmer 2", "b",
   ["Plowing is hard work.", "Battling is easy!"], ["If you look back while you plow,", "your row goes crooked. Eyes ahead!"]],
  [:PILGRIM, "Tamar", "My feet hurt, and now this.", [[:PIDOVE, 19], [:LILLIPUP, 19], [:MUDBRAY, 20]], 30, 19, 4, "Women 4", "r",
   ["We're walking to Jerusalem", "for Passover!"], ["The whole village walks together.", "It takes about three days."]],
  [:BEEKEEPER, "Deborah", "Buzz off... I mean, well done.", [[:COMBEE, 19], [:COMBEE, 20], [:COMBEE, 21]], 34, 12, 4, "trainer_VENDOR_F", "r",
   ["My name means \"bee.\"", "Want to get stung?"], ["God promised a land of milk and honey.", "I make the honey part."]],
  [:TENTMAKER, "Shimei", "You tore right through me.", [[:SPEAROW, 20], [:RATTATA, 20], [:NIDORANmA, 21]], 42, 8, 4, "Trainer_TENTMAKER", "b",
   ["I sew tents for travelers.", "Let's see if you hold up!"], ["Good tents are made of goat hair.", "The rain runs right off."]],
  [:THRESHER, "Micah", "Blown away like chaff.", [[:SANDSHREW, 20], [:PIDGEOTTO, 21]], 42, 18, 4, "aJudean Trainer 1", "b",
   ["The wind takes the chaff.", "Watch out!"], ["We toss the grain up into the wind.", "The grain falls. The chaff blows away."]],
  [:ELDER, "Elkanah", "My old bones are tired now.", [[:NIDORINO, 21], [:PONYTA, 22]], 49, 20, 5, "aOld Man 1", "b",
   ["I've walked this valley for seventy years.", "Show me what you've got."], ["Listen. Do you hear Nain?", "This morning they were all crying."]],
]
ENC = [[20, :MAREEP, 17, 20], [15, :ODDISH, 17, 20], [13, :SPEAROW, 17, 20], [10, :NIDORANfE, 17, 20], [10, :NIDORANmA, 17, 20],
       [10, :PONYTA, 18, 21], [8, :COMBEE, 17, 20], [8, :DEERLING, 18, 21], [4, :MUDBRAY, 19, 21], [2, :TAUROS, 20, 21]]

def pbs_put(file, key, block)   # replace or add a [key] block in a PBS file
  raw = File.binread(file); bom = raw.start_with?("\xEF\xBB\xBF".b); s = raw.force_encoding("UTF-8").sub(/\A﻿/, "")
  nl = s.include?("\r\n") ? "\r\n" : "\n"
  body = block.gsub("\n", nl)
  re = /^\[#{Regexp.escape(key)}\][^\n]*\n(?:(?!\[|#-).*\n?)*/
  s = s =~ re ? s.sub(re) { body } : s.rstrip + "#{nl}#-------------------------------#{nl}" + body
  File.binwrite(file, (bom ? "\xEF\xBB\xBF".b : "".b) + s.b)
end

# ---- trainer classes
tt = Marshal.load(File.binread(File.join(D, "trainer_types.dat")))
TYPES.each do |id, name, gender, money, pic|
  t = Marshal.load(Marshal.dump(tt[:SHEPHERD]))
  { id: id, real_name: name, gender: gender, base_money: money, skill_level: money }.each { |k, v| t.instance_variable_set(:"@#{k}", v) }
  tt[id] = t
  pbs_put(File.join(P, "trainer_types.txt"), id.to_s, "[#{id}]\nName = #{name}\nGender = #{gender == 0 ? 'Male' : 'Female'}\nBaseMoney = #{money}\n")
  dst = File.join(G, "Graphics/Trainers/#{id}.png")
  FileUtils.cp(File.join(G, "Graphics/Trainers/#{pic}.png"), dst) unless File.exist?(dst)
end
File.binwrite(File.join(D, "trainer_types.dat"), Marshal.dump(tt))

# ---- teams
tr = Marshal.load(File.binread(File.join(D, "trainers.dat")))
proto = tr.values.first
TRAINERS.each do |type, name, lose, team|
  t = Marshal.load(Marshal.dump(proto))
  { id: [type, name, 0], trainer_type: type, real_name: name, version: 0, items: [], real_lose_text: lose,
    pokemon: team.map { |sp, lv| { species: sp, level: lv } } }.each { |k, v| t.instance_variable_set(:"@#{k}", v) }
  tr[[type, name, 0]] = t
  pbs_put(File.join(P, "trainers.txt"), "#{type},#{name}", "[#{type},#{name}]\nLoseText = #{lose}\n" + team.map { |sp, lv| "Pokemon = #{sp},#{lv}\n" }.join)
end
File.binwrite(File.join(D, "trainers.dat"), Marshal.dump(tr))

# ---- wild Pokemon
en = Marshal.load(File.binread(File.join(D, "encounters.dat")))
e = en[:"#{MAP}_0"] || Marshal.load(Marshal.dump(en[:"111_0"]))
{ id: :"#{MAP}_0", map: MAP, version: 0, step_chances: { Land: 21 }, types: { Land: ENC } }.each { |k, v| e.instance_variable_set(:"@#{k}", v) }
en[:"#{MAP}_0"] = e
File.binwrite(File.join(D, "encounters.dat"), Marshal.dump(en))
pbs_put(File.join(P, "encounters.txt"), format("%03d", MAP), format("[%03d] # Route 4\nLand,21\n", MAP) + ENC.map { |w, sp, a, b| "    #{w},#{sp},#{a},#{b}\n" }.join)

# ---- trainer events (copied from Hulda on Route 3, which works the same way)
r3 = Marshal.load(File.binread(File.join(D, "Map111.rxdata")))
hulda = iv(r3, :events).values.find { |x| iv(x, :name).to_s.include?("Hulda") }
mf = File.join(D, format("Map%03d.rxdata", MAP))
m = Marshal.load(File.binread(mf)); evs = iv(m, :events)
evs.delete_if { |_, x| iv(x, :name).to_s =~ /\ATrainer\(\d\) / }
cmd0 = iv(iv(hulda, :pages)[0], :list)[0]
mk = ->(code, ind, prm) { c = Marshal.load(Marshal.dump(cmd0)); c.instance_variable_set(:@code, code); c.instance_variable_set(:@indent, ind); c.instance_variable_set(:@parameters, prm); c }
mvc = iv(iv(iv(hulda, :pages)[0], :move_route), :list)[0]
mv = ->(code, prm = []) { c = Marshal.load(Marshal.dump(mvc)); c.instance_variable_set(:@code, code); c.instance_variable_set(:@parameters, prm); c }
srand(125)
TRAINERS.each do |type, name, _lose, _team, x, y, sight, sprite, col, before, after|
  ev = Marshal.load(Marshal.dump(hulda))
  id = (evs.keys.max || 0) + 1
  ev.instance_variable_set(:@id, id); ev.instance_variable_set(:@name, "Trainer(#{sight}) #{name}")
  ev.instance_variable_set(:@x, x); ev.instance_variable_set(:@y, y)
  p0, p1 = iv(ev, :pages)
  [p0, p1].each { |pg| iv(pg, :graphic).instance_variable_set(:@character_name, sprite) }
  iv(p0, :graphic).instance_variable_set(:@direction, [2, 4, 6, 8].sample)
  # turning at random, never walking: wait, turn, wait, turn (different waits so they don't turn together)
  p0.instance_variable_set(:@move_type, 3); p0.instance_variable_set(:@move_frequency, 4)
  route = iv(p0, :move_route)
  route.instance_variable_set(:@list, [mv.(15, [40 + rand(50)]), mv.(24), mv.(15, [30 + rand(60)]), mv.(24), mv.(0)])
  route.instance_variable_set(:@repeat, true); route.instance_variable_set(:@skippable, true)
  c = "\\#{col}"
  p0.instance_variable_set(:@list, [
    mk.(355, 0, ["pbTrainerIntro(:#{type})"]), mk.(355, 0, ["pbNoticePlayer(get_self)"]),
    mk.(101, 0, ["#{c}#{name}: #{before[0]}"]), mk.(101, 0, ["#{c}#{before[1]}"]),
    mk.(111, 0, [12, "TrainerBattle.start(:#{type}, \"#{name}\")"]), mk.(123, 1, ["A", 0]), mk.(0, 1, []), mk.(412, 0, []),
    mk.(355, 0, ["pbTrainerEnd"]), mk.(0, 0, [])])
  p1.instance_variable_set(:@move_type, 0)
  p1.instance_variable_set(:@list, [mk.(101, 0, ["#{c}#{name}: #{after[0]}"]), mk.(101, 0, ["#{c}#{after[1]}"]), mk.(0, 0, [])])
  evs[id] = ev
end
File.binwrite(mf, Marshal.dump(m))
s = Marshal.load(File.binread(File.join(D, "System.rxdata"))); s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite(File.join(D, "System.rxdata"), Marshal.dump(s))
puts "#{TYPES.size} classes, #{TRAINERS.size} trainers, #{ENC.size} wild Pokemon, #{evs.size} events on Route 4"
