# Route 6's hidden grove (Britain's map, Dec 15): three grass patches, each with its own wild
# Pokemon (Secret Grass plugin: SecretGrass / SecretGrass2 / SecretGrass3 events + Secret lists),
# and Avi the Youngster guarding the path in ("my secret patch, I found it first").
# The patches are found from the grass on the map, so repainting them only needs a re-run.
require_relative "stubs"
def setv(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) }
module GameData; class Trainer; end; class Encounter; end; end
G = ARGV[0] || "game"; D = File.join(G, "Data"); P = File.join(G, "PBS"); MAP = 155
GROVE = [8, 20, 12, 27]       # x0, x1, y0, y1: the grove (left of the beach)
LISTS = [   # [list, which patch, [weight, species, min, max]...]  mostly seen before or evolutions; one or two new each
  [:Secret,  :top_left,    [[35, :EXEGGCUTE, 24, 27], [25, :WEEPINBELL, 24, 27], [25, :CHERUBI, 24, 27], [10, :GLOOM, 26, 28], [5, :TROPIUS, 26, 28]]],   # fruit trees
  [:Secret2, :right,       [[35, :PIDGEOTTO, 24, 27], [25, :FEAROW, 25, 28], [20, :SWABLU, 25, 28], [10, :STARAVIA, 25, 28], [10, :FARFETCHD, 26, 28]]],  # birds
  [:Secret3, :bottom_left, [[35, :SKIPLOOM, 25, 28], [25, :NUZLEAF, 25, 28], [20, :SUNKERN, 25, 27], [15, :COTTONEE, 25, 28], [5, :CHIKORITA, 26, 29]]],    # seeds and leaves
]
ld = ->(n) { Marshal.load(File.binread(File.join(D, format("Map%03d.rxdata", n)))) }
mf = File.join(D, format("Map%03d.rxdata", MAP)); m = Marshal.load(File.binread(mf)); evs = iv(m, :events)
ts = Marshal.load(File.binread(File.join(D, "Tilesets.rxdata")))[iv(m, :tileset_id)]
ter = iv(iv(ts, :terrain_tags), :d).byteslice(20..).unpack("s<*")
raw = iv(iv(m, :data), :d); w, h = raw.unpack("l<5")[1, 2]; d = raw.byteslice(20..).unpack("s<*")
grass = ->(x, y) { (0..2).any? { |z| t = d[z * w * h + y * w + x]; t > 0 && ter[t] == 2 } }
x0, x1, y0, y1 = GROVE
cells = (y0..y1).flat_map { |y| (x0..x1).select { |x| grass.(x, y) }.map { |x| [x, y] } }
patches = []
until cells.empty?
  stack = [cells.shift]; pc = []
  until stack.empty?
    q = stack.pop; pc << q
    cells.select { |o| (o[0] - q[0]).abs + (o[1] - q[1]).abs == 1 }.each { |o| cells.delete(o); stack << o }
  end
  patches << pc
end
abort "expected 3 grass patches in the grove, found #{patches.size}" unless patches.size == 3
by = {}
by[:right] = patches.max_by { |pc| pc.sum(&:first).to_f / pc.size }
rest = patches - [by[:right]]
by[:top_left], by[:bottom_left] = rest.sort_by { |pc| pc.sum(&:last).to_f / pc.size }

# ---- the SecretGrass events: one per row of each patch (the plugin reads size(W,1) areas)
evs.delete_if { |_, e| iv(e, :name).to_s =~ /\ASecretGrass|Trainer\(1\) Avi/ }
tpl = iv(ld.(43), :events)[6]
cmd0 = iv(iv(tpl, :pages)[0], :list)[0]
mk = ->(code, ind, prm) { c = Marshal.load(Marshal.dump(cmd0)); setv(c, code: code, indent: ind, parameters: prm); c }
add = ->(src, name, x, y) { e = Marshal.load(Marshal.dump(src)); id = (evs.keys.max || 0) + 1
  setv(e, id: id, name: name, x: x, y: y); evs[id] = e; e }
n = 0
LISTS.each_with_index do |(list, where, _), i|
  tag = ["SecretGrass", "SecretGrass2", "SecretGrass3"][i]
  by[where].group_by(&:last).each do |y, row|
    xs = row.map(&:first).sort
    xs.slice_when { |a, b| b != a + 1 }.each do |run|
      e = add.(tpl, "#{tag} size(#{run.size},1)", run.first, y)
      pg = iv(e, :pages)[0]; setv(iv(pg, :graphic), character_name: "", tile_id: 0)
      setv(pg, list: [mk.(0, 0, [])], through: true, trigger: 0); n += 1
    end
  end
  puts "#{list} (#{where}): #{by[where].size} grass tiles"
end

# ---- Avi, on the path in, facing the other half of the path (so everyone walks past him)
hulda = iv(ld.(111), :events).values.find { |e| iv(e, :name).to_s.include?("Hulda") }
mvc = iv(iv(iv(hulda, :pages)[0], :move_route), :list)[0]
ev = add.(hulda, "Trainer(1) Avi", 17, 9)
p0, p1 = iv(ev, :pages)
[p0, p1].each { |pg| setv(iv(pg, :graphic), character_name: "trainer_YOUNGSTER", direction: 6) }
setv(p0, move_type: 0); setv(iv(p0, :move_route), list: [Marshal.load(Marshal.dump(mvc)).tap { |c| setv(c, code: 0, parameters: []) }])
setv(p0, list: [mk.(355, 0, ["pbTrainerIntro(:YOUNGSTER)"]), mk.(355, 0, ["pbNoticePlayer(get_self)"]),
  mk.(101, 0, ["\\bAvi: Hey! This is my secret patch."]), mk.(101, 0, ["\\bI found it first!"]),
  mk.(111, 0, [12, "TrainerBattle.start(:YOUNGSTER, \"Avi\")"]), mk.(123, 1, ["A", 0]), mk.(0, 1, []), mk.(412, 0, []),
  mk.(355, 0, ["pbTrainerEnd"]), mk.(0, 0, [])])
setv(p1, move_type: 0, list: [mk.(101, 0, ["\\bAvi: Fine, you can look around."]), mk.(101, 0, ["\\bEach patch has different Pokémon. Don't tell anyone!"]), mk.(0, 0, [])])
File.binwrite(mf, Marshal.dump(m))

# ---- Avi's team: one Pokemon from each patch (a hint at what's in there)
TEAM = [[:CHERUBI, 27], [:PIDGEOTTO, 27], [:COTTONEE, 28]]
tr = Marshal.load(File.binread(File.join(D, "trainers.dat"))); proto = tr.values.first
t = Marshal.load(Marshal.dump(proto))
setv(t, id: [:YOUNGSTER, "Avi", 0], trainer_type: :YOUNGSTER, real_name: "Avi", version: 0, items: [],
     real_lose_text: "Aww! Now it's not a secret.", pokemon: TEAM.map { |sp, lv| { species: sp, level: lv } })
tr[[:YOUNGSTER, "Avi", 0]] = t
File.binwrite(File.join(D, "trainers.dat"), Marshal.dump(tr))
def pbs_put(file, key, block)
  s = File.read(file, encoding: "bom|utf-8")
  re = /^\[#{Regexp.escape(key)}\][^\n]*\n(?:(?!\[|#-).*\n?)*/
  s = s =~ re ? s.sub(re) { block } : s.rstrip + "\n#-------------------------------\n" + block
  File.write(file, "﻿" + s)
end
pbs_put(File.join(P, "trainers.txt"), "YOUNGSTER,Avi", "[YOUNGSTER,Avi]\nLoseText = Aww! Now it's not a secret.\n" + TEAM.map { |sp, lv| "Pokemon = #{sp},#{lv}\n" }.join)

# ---- the three lists
en = Marshal.load(File.binread(File.join(D, "encounters.dat")))
key = :"#{MAP}_0"
e = en[key] || Marshal.load(Marshal.dump(en[:"154_0"]))
types = (en[key] ? iv(e, :types) : {}).merge(LISTS.to_h { |l, _, list| [l, list] })
chances = (en[key] ? iv(e, :step_chances) : {}).merge(LISTS.to_h { |l, _, _| [l, 21] })
setv(e, id: key, map: MAP, version: 0, types: types, step_chances: chances); en[key] = e
File.binwrite(File.join(D, "encounters.dat"), Marshal.dump(en))
pbs_put(File.join(P, "encounters.txt"), format("%03d", MAP), format("[%03d] # Route 6\n", MAP) +
  types.map { |l, list| "#{l},#{chances[l]}\n" + list.map { |wt, sp, a, b| "    #{wt},#{sp},#{a},#{b}\n" }.join }.join)
sy = Marshal.load(File.binread(File.join(D, "System.rxdata"))); sy.instance_variable_set(:@magic_number, iv(sy, :magic_number) + 1)
File.binwrite(File.join(D, "System.rxdata"), Marshal.dump(sy))
puts "#{n} SecretGrass events; Avi at 17,9"
