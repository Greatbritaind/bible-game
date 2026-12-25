# Tiberius, the road up to Herod's palace (Britain, Dec 24):
#  - the two guards she placed at the start of the palace road (27,35) and (27,37) stand still facing right.
#    Walking west between or past them (onto (27,34) or (27,36), facing left): both turn to the player,
#    "!", Halt, the player is walked 2 steps back to the right, and both face right again.
#  - (a guard copied by mistake to the top of the garden stairs (15,28) is removed.)
#  - wild Pokemon in the grass (the way around the guards), and surfing and fishing at the docks.
#  - the Builder talks about carving the statues.
# Re-runnable (finds the guards by position the first time, by name after).
require_relative "stubs"
module GameData; class Encounter; end; end
D = "game/Data"; P = "game/PBS"; MAP = 172
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
$tmpl = iv(load_map(156), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
$cmd0 = iv(iv($tmpl, :pages)[0], :list)[0]
$mv0 = iv(iv(iv($tmpl, :pages)[0], :move_route), :list).last
def cmd(code, ind, prm) = set(dup($cmd0), code: code, indent: ind, parameters: prm)
def talk(name, *l, ind: 0) = l.each_with_index.map { |t, n| cmd(101, ind, [n == 0 ? "\\b#{name}: #{t}" : "\\b#{t}"]) }
DIRS = { down: 2, left: 4, right: 6, up: 8 }
def mv(code) = set(dup($mv0), code: code, parameters: [])
def page(list, char: "", dir: :down, trigger: 0)
  pg = dup(iv($tmpl, :pages)[0])
  set(iv(pg, :condition), switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  set(iv(pg, :graphic), character_name: char, character_hue: 0, direction: DIRS[dir], pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  set(iv(pg, :move_route), repeat: true, skippable: false, list: [dup($mv0)])
  set(pg, move_type: 0, move_speed: 3, move_frequency: 3, walk_anime: true, step_anime: false, direction_fix: false,
          through: false, always_on_top: false, trigger: trigger, list: list + [cmd(0, 0, [])])
end

m = load_map(MAP); evs = iv(m, :events)
GUARDS = { "Palace road guard 1" => [27, 35, :right], "Palace road guard 2" => [27, 37, :right] }
evs.delete_if { |_, e| iv(e, :name) == "Garden stairs guard" || (iv(e, :name) == "Herod Guard 1|march" && iv(e, :x) == 15 && iv(e, :y) == 28) }
TRIG = { "Palace road stop 1" => [27, 34], "Palace road stop 2" => [27, 36] }
at = ->(x, y) { evs.find { |_, e| iv(e, :x) == x && iv(e, :y) == y }&.first }
ids = {}
GUARDS.each do |name, (x, y, dir)|
  id = evs.find { |_, e| iv(e, :name) == name }&.first || at.(x, y) or raise "no guard at #{x},#{y}"
  lines = talk("Herod's guard", "Move along. King Herod's palace is closed to visitors.")
  set(evs[id], name: name, pages: [page(lines, char: "aHerod Guard", dir: dir)])
  ids[name] = id
end
road = [ids["Palace road guard 1"], ids["Palace road guard 2"]]
both = "[#{road.join(',')}].map { |i| $game_map.events[i] }.compact"
back = dup(iv(iv($tmpl, :pages)[0], :move_route)); set(back, repeat: false, skippable: false, list: [mv(3), mv(3), dup($mv0)])
stop = [cmd(111, 0, [12, "$game_player.direction == 4"]),
        cmd(355, 1, ["g = #{both}; g.each { |e| e.turn_toward_player }"]), cmd(655, 1, ["pbExclaim(g)"]),
        cmd(106, 1, [20]),
        *talk("Herod's guard", "Halt! This road goes up to King Herod's palace.", "No visitors without the king's permission. Go back!", ind: 1),
        cmd(209, 1, [-1, back]), cmd(210, 1, []),
        cmd(355, 1, ["#{both}.each { |e| e.turn_right }"]),
        cmd(0, 1, []), cmd(412, 0, [])]
TRIG.each do |name, (x, y)|
  id = evs.find { |_, e| iv(e, :name) == name }&.first || (evs.keys.max + 1)
  pg = page(stop, trigger: 1)
  evs[id] = set(dup($tmpl), id: id, name: name, x: x, y: y, pages: [pg])
end
evs.each_value do |e|
  next unless iv(e, :name) == "Townsperson Builder"
  pg = iv(e, :pages)[0]
  set(pg, list: talk("Builder", "Tap, tap, tap. I'm carving statues of the emperor for King Herod.",
                     "Inside every block of marble there's a statue. I just chip away the rest.",
                     "Watch your step! Those marble chips are sharp.") + [cmd(0, 0, [])])
end
File.binwrite(mapfile(MAP), Marshal.dump(m))

# wild Pokemon in Tiberius's grass (Route 7 is 27-29), and on the lake at the docks (Route 6 water is 22-28)
LAND = [[25, :TRANQUILL, 28, 30], [20, :RATICATE, 28, 30], [20, :GROWLITHE, 28, 30], [15, :GLOOM, 28, 30], [10, :PONYTA, 29, 31], [10, :LITLEO, 29, 31]]
en = Marshal.load(File.binread(File.join(D, "encounters.dat")))
key = :"#{MAP}_0"
e = en[key] || dup(en[:"154_0"]).tap { |x| x.instance_variable_set(:@types, {}); x.instance_variable_set(:@step_chances, {}) }
WATER = [[30, :PSYDUCK, 26, 29], [25, :WINGULL, 26, 29], [20, :POLIWHIRL, 27, 30], [5, :MAGIKARP, 25, 28], [10, :PELIPPER, 28, 30], [10, :GYARADOS, 29, 31]]
OLDROD = [[70, :MAGIKARP, 15, 20], [30, :GOLDEEN, 15, 20]]
GOODROD = [[25, :BARBOACH, 26, 29], [25, :GOLDEEN, 26, 29], [20, :QUAGSIRE, 27, 30], [15, :SEAKING, 28, 30], [5, :FEEBAS, 25, 28], [10, :GYARADOS, 29, 31]]
types = iv(e, :types).merge(Land: LAND, Water: WATER, OldRod: OLDROD, GoodRod: GOODROD)
chances = iv(e, :step_chances).merge(Land: 21, Water: 2, OldRod: 0, GoodRod: 0)
{ id: key, map: MAP, version: 0, types: types, step_chances: chances }.each { |k, v| e.instance_variable_set(:"@#{k}", v) }
en[key] = e
File.binwrite(File.join(D, "encounters.dat"), Marshal.dump(en))
f = File.join(P, "encounters.txt"); s = File.read(f, encoding: "bom|utf-8")
block = format("[%03d] # Tiberius\n", MAP) + types.map { |ty, list| (chances[ty].to_i > 0 ? "#{ty},#{chances[ty]}\n" : "#{ty}\n") + list.map { |wt, sp, a, b| "    #{wt},#{sp},#{a},#{b}\n" }.join }.join
re = /^\[#{format('%03d', MAP)}\][^\n]*\n(?:(?!\[|#-).*\n?)*/
s = s =~ re ? s.sub(re) { block } : s.rstrip + "\n#-------------------------------\n" + block
File.write(f, "\uFEFF" + s)
sf = File.join(D, "System.rxdata"); sys = Marshal.load(File.binread(sf))
set(sys, magic_number: iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "palace road: guards #{ids.inspect}"
