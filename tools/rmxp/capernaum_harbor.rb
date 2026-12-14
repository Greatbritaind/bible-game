# Capernaum Harbor = the Sea of Galilee map (154), from Britain's build sheet (Dec 14).
# NPCs on the docks, 2 swimmers, items, wild Pokemon, rain. Route 6 comes later.
# Safe to run again (removes what it added first). Usage: ruby tools/rmxp/capernaum_harbor.rb game
require_relative "stubs"
def setv(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) }
module GameData; class Trainer; end; class TrainerType; end; class Encounter; end; class MapMetadata; end; end
G = ARGV[0] or abort "usage: capernaum_harbor.rb GAME_DIR"
D = File.join(G, "Data"); P = File.join(G, "PBS"); MAP = 154
def pbs_put(file, key, block)
  raw = File.binread(file); bom = raw.start_with?("\xEF\xBB\xBF".b); s = raw.force_encoding("UTF-8").sub(/\A﻿/, "")
  nl = s.include?("\r\n") ? "\r\n" : "\n"
  re = /^\[#{Regexp.escape(key)}\][^\n]*\n(?:(?!\[|#-).*\n?)*/
  body = block.gsub("\n", nl)
  s = s =~ re ? s.sub(re) { body } : s.rstrip + "#{nl}#-------------------------------#{nl}" + body
  File.binwrite(file, (bom ? "\xEF\xBB\xBF".b : "".b) + s.b)
end
ld = ->(n) { Marshal.load(File.binread(File.join(D, format("Map%03d.rxdata", n)))) }
find = ->(m, &b) { iv(m, :events).values.find(&b) }
# templates
hulda = find.(ld.(111)) { |e| iv(e, :name).to_s.include?("Hulda") }
m21 = ld.(21)
ball = find.(m21) { |e| iv(e, :name) == "Item" }
hidden = find.(m21) { |e| iv(e, :name) == "HiddenItem" }
npc = find.(ld.(43)) { |e| iv(e, :id) == 6 }          # a plain one-page person (Route 5's soldier)
cmd0 = iv(iv(hulda, :pages)[0], :list)[0]
mk = ->(code, ind, prm) { c = Marshal.load(Marshal.dump(cmd0)); setv(c, code: code, indent: ind, parameters: prm); c }
mvc = iv(iv(iv(hulda, :pages)[0], :move_route), :list)[0]
mv = ->(code, prm = []) { c = Marshal.load(Marshal.dump(mvc)); setv(c, code: code, parameters: prm); c }
# text: boxes = [[first line, second line], ...]; c = "b"/"r"/nil (narrator); name on the first box only
talk = ->(c, name, boxes, ind = 0) {
  boxes.each_with_index.flat_map { |(a, b), i|
    pre = c ? "\\#{c}" : ""; pre += "#{name}: " if name && i == 0
    [mk.(101, ind, [pre + a])] + (b ? [mk.(401, ind, [b])] : []) } }

mf = File.join(D, format("Map%03d.rxdata", MAP)); m = Marshal.load(File.binread(mf)); evs = iv(m, :events)
evs.delete_if { |_, e| iv(e, :name).to_s.start_with?("H:") }
add = ->(tpl, name, x, y) {
  e = Marshal.load(Marshal.dump(tpl)); id = (evs.keys.max || 0) + 1
  setv(e, id: id, name: "H:#{name}", x: x, y: y); evs[id] = e; e }
person = ->(name, x, y, sprite, dir, list, still: true) {
  e = add.(npc, name, x, y); pg = iv(e, :pages)[0]
  setv(iv(pg, :graphic), character_name: sprite, direction: dir, pattern: 0)
  setv(pg, list: list + [mk.(0, 0, [])], move_type: 0, trigger: 0, direction_fix: false, walk_anime: true, step_anime: false)
  e }

# ---- Zebedee and his hired men, on the left dock
person.("Zebedee", 15, 28, "aOld Man 1", 2, talk.("b", "Zebedee", [["My sons left me with the nets.", nil], ["Just got up and followed him.", nil],
  ["Good thing I have hired men.", nil], ["These nets won't fix themselves.", nil]]))
[[14, 29], [16, 29]].each { |x, y| person.("Hired man", x, y, "aFisherman2", 8,
  talk.("b", "Hired man", [["The boss's sons, James and John?", nil], ["Gone. Now we do all the rowing.", nil]])) }

# ---- the fishing guru at the end of the top dock: gives the Old Rod
g = person.("Fishing guru", 24, 24, "Trainer_OLD FISHERMAN", 6,
  talk.("b", "Fisherman", [["You have to be patient to fish.", nil], ["Here, try this.", nil]]) +
  [mk.(355, 0, ["pbReceiveItem(:OLDROD)"])] +
  talk.("b", nil, [["Face the water and use it.", nil], ["Something always bites!", nil]]) + [mk.(123, 0, ["A", 0])])
p2 = Marshal.load(Marshal.dump(iv(g, :pages)[0]))
setv(iv(p2, :condition), self_switch_valid: true, self_switch_ch: "A")
setv(p2, list: talk.("b", "Fisherman", [["The best fishing is at the Seven Springs.", nil], ["Just south of here.", nil]]) + [mk.(0, 0, [])])
iv(g, :pages) << p2

# ---- Simon's boat (the boat by the top dock) and the harbor sign
person.("Simon's boat", 23, 26, "", 2, talk.(nil, nil, [["An empty boat.", nil], ["The nets are piled up inside.", nil]]))
person.("Harbor sign", 11, 23, "", 2, [mk.(101, 0, ["CAPERNAUM HARBOR"]), mk.(101, 0, ["South: Route 6 to Magdala"])])
t = iv(m, :data); raw = iv(t, :d); w, h = raw.unpack("l<5")[1, 2]; d = raw.byteslice(20..).unpack("s<*")
d[w * h + 23 * w + 11] = 1337                    # the signpost tile (same as Route 5's)
t.instance_variable_set(:@d, raw.byteslice(0, 20) + d.pack("s<*"))

# ---- items: Super Potion on a harbor rock, a Pearl hidden in the sand
e = add.(ball, "Super Potion", 25, 43); iv(iv(e, :pages)[0], :list)[0].instance_variable_set(:@parameters, [12, "pbItemBall(:SUPERPOTION)"])
e = add.(hidden, "Pearl", 5, 31); iv(iv(e, :pages)[0], :list)[0].instance_variable_set(:@parameters, [12, "pbItemBall(:PEARL)"])

# ---- swimmers in the light water inside the harbor (sight 3; nothing they see overlaps)
TRAINERS = [
  [:SWIMMER_M, "Nadab", "I swallowed half the lake!", [[:POLIWAG, 24], [:MAGIKARP, 24]], 27, 37, "trainer_SWIMMER_M", "b",
   ["First time on the water?", "Let's battle!"], ["Fishermen's kids swim before they can walk.", "Almost!"]],
  [:SWIMMER_F, "Keren", "Splash! You win.", [[:WINGULL, 25]], 34, 28, "trainer_SWIMMER_F", "r",
   ["The harbor is safe.", "Out on the lake, watch the wind!"], ["Storms come fast on this lake.", "The wind rushes down from the hills."]],
]
tr = Marshal.load(File.binread(File.join(D, "trainers.dat"))); proto = tr.values.first
srand(154)
TRAINERS.each do |type, name, lose, team, x, y, sprite, col, before, after|
  tt = Marshal.load(Marshal.dump(proto))
  setv(tt, id: [type, name, 0], trainer_type: type, real_name: name, version: 0, items: [], real_lose_text: lose,
       pokemon: team.map { |sp, lv| { species: sp, level: lv } })
  tr[[type, name, 0]] = tt
  pbs_put(File.join(P, "trainers.txt"), "#{type},#{name}", "[#{type},#{name}]\nLoseText = #{lose}\n" + team.map { |sp, lv| "Pokemon = #{sp},#{lv}\n" }.join)
  ev = add.(hulda, "x", x, y); setv(ev, name: "Trainer(3) #{name}")
  p0, p1 = iv(ev, :pages)
  [p0, p1].each { |pg| setv(iv(pg, :graphic), character_name: sprite) }
  setv(iv(p0, :graphic), direction: [2, 4, 6, 8].sample)
  setv(p0, move_type: 3, move_frequency: 4)
  setv(iv(p0, :move_route), list: [mv.(15, [40 + rand(50)]), mv.(24), mv.(15, [30 + rand(60)]), mv.(24), mv.(0)], repeat: true, skippable: true)
  c = "\\#{col}"
  setv(p0, list: [mk.(355, 0, ["pbTrainerIntro(:#{type})"]), mk.(355, 0, ["pbNoticePlayer(get_self)"]),
    mk.(101, 0, ["#{c}#{name}: #{before[0]}"]), mk.(101, 0, ["#{c}#{before[1]}"]),
    mk.(111, 0, [12, "TrainerBattle.start(:#{type}, \"#{name}\")"]), mk.(123, 1, ["A", 0]), mk.(0, 1, []), mk.(412, 0, []),
    mk.(355, 0, ["pbTrainerEnd"]), mk.(0, 0, [])])
  setv(p1, move_type: 0, list: [mk.(101, 0, ["#{c}#{name}: #{after[0]}"]), mk.(101, 0, ["#{c}#{after[1]}"]), mk.(0, 0, [])])
end
# (the trainer events are named "Trainer(3) ...", not "H:", so clear old ones by name on a re-run)
names = TRAINERS.map { |a| "Trainer(3) #{a[1]}" }
dups = evs.select { |_, e| names.include?(iv(e, :name)) }.group_by { |_, e| iv(e, :name) }
dups.each_value { |list| list[0...-1].each { |k, _| evs.delete(k) } }
File.binwrite(File.join(D, "trainers.dat"), Marshal.dump(tr))
File.binwrite(mf, Marshal.dump(m))

# ---- wild Pokemon
ENC = { Water: [[40, :MAGIKARP, 20, 24], [25, :PSYDUCK, 21, 25], [20, :POLIWAG, 21, 25], [15, :WINGULL, 22, 25]],
        OldRod: [[70, :MAGIKARP, 15, 20], [30, :GOLDEEN, 15, 20]] }
en = Marshal.load(File.binread(File.join(D, "encounters.dat")))
e = en[:"#{MAP}_0"] || Marshal.load(Marshal.dump(en[:"111_0"]))
setv(e, id: :"#{MAP}_0", map: MAP, version: 0, step_chances: { Water: 2, OldRod: 0 }, types: ENC)
en[:"#{MAP}_0"] = e
File.binwrite(File.join(D, "encounters.dat"), Marshal.dump(en))
pbs_put(File.join(P, "encounters.txt"), format("%03d", MAP), format("[%03d] # Capernaum Harbor (Sea of Galilee)\nWater,2\n", MAP) +
  ENC[:Water].map { |w, sp, a, b| "    #{w},#{sp},#{a},#{b}\n" }.join + "OldRod\n" + ENC[:OldRod].map { |w, sp, a, b| "    #{w},#{sp},#{a},#{b}\n" }.join)

# ---- rain 25%
md = Marshal.load(File.binread(File.join(D, "map_metadata.dat"))); md[MAP].instance_variable_set(:@weather, [:Rain, 25])
File.binwrite(File.join(D, "map_metadata.dat"), Marshal.dump(md))
pf = File.join(P, "map_metadata.txt"); s = File.read(pf, encoding: "bom|utf-8")
s = s.sub(/(\[154\][^\[]*?)(?:Weather = .*\n)?(MapPosition = .*\n)/) { "#{$1}Weather = Rain,25\n#{$2}" }
File.write(pf, "﻿" + s)

sy = Marshal.load(File.binread(File.join(D, "System.rxdata"))); sy.instance_variable_set(:@magic_number, iv(sy, :magic_number) + 1)
File.binwrite(File.join(D, "System.rxdata"), Marshal.dump(sy))
puts "#{evs.size} events on map #{MAP}: " + evs.values.map { |e| "#{iv(e, :name)}@#{iv(e, :x)},#{iv(e, :y)}" }.join("  ")
