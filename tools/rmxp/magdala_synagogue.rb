# Magdala's synagogue (Dec 15): a copy of Nain's (the Rabbi who heals, the resting cabinet, the
# Trader upstairs), wired to the door on Britain's building at (22,14). Also: Magdala's Fly spot
# (lands in front of the synagogue) and its Town Map square for the town and the synagogue.
# Re-runnable.
require_relative "stubs"
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) }
module GameData; class MapMetadata; end; class TownMap; end; end
D = "game/Data"; P = "game/PBS"; MAG = 156; DOOR = [22, 14]
mapfile = ->(n) { File.join(D, format("Map%03d.rxdata", n)) }
load_map = ->(n) { Marshal.load(File.binread(mapfile.(n))) }
infos = Marshal.load(File.binread(File.join(D, "MapInfos.rxdata")))
find_map = ->(name) { infos.find { |_, i| iv(i, :name) == name }&.first }
new_map = ->(name, src, parent) {
  id = find_map.(name) || begin n = infos.keys.max + 1; n += 1 while File.exist?(mapfile.(n)); n end
  info = Marshal.load(Marshal.dump(infos[src]))
  set(info, name: name, parent_id: parent, order: infos[id] ? iv(infos[id], :order) : infos.values.map { |v| iv(v, :order) }.max + 1)
  infos[id] = info
  [id, load_map.(src)] }
repoint = ->(e, map, x, y, dir) { iv(e, :pages).each { |pg| iv(pg, :list).each { |c| (iv(c, :parameters))[1..4] = [map, x, y, dir] if iv(c, :code) == 201 } } }
named = ->(m, n) { iv(m, :events).values.select { |e| iv(e, :name) == n } }

DOWN, down = new_map.("Magdala Synagogue (Down)", 130, MAG)
UP, up = new_map.("Magdala Synagogue (Up)", 131, DOWN)
named.(down, "Exit").each { |e| iv(e, :y) > 20 ? repoint.(e, MAG, DOOR[0], DOOR[1] + 1, 2) : repoint.(e, UP, 9, 10, 8) }
named.(up, "Exit").each { |e| repoint.(e, DOWN, 11, 14, 2) }
cmd0 = iv(iv(named.(up, "Verse left")[0], :pages)[0], :list)[0]
say = ->(t) { c = Marshal.load(Marshal.dump(cmd0)); set(c, code: 101, indent: 0, parameters: [t]); c }
fin = Marshal.load(Marshal.dump(cmd0)); set(fin, code: 0, indent: 0, parameters: [])
{ "Verse left" => ["\"He calmed the storm to a whisper.\nThe waves of the sea were still.\"", "Psalm 107:29"],
  "Verse right" => ["\"There is the sea, so big and wide.\nIt is full of living things.\"", "Psalm 104:25"] }.each do |n, (a, ref)|
  set(iv(named.(up, n)[0], :pages)[0], list: [say.(a), say.(ref), Marshal.load(Marshal.dump(fin))])
end
File.binwrite(mapfile.(DOWN), Marshal.dump(down)); File.binwrite(mapfile.(UP), Marshal.dump(up))
File.binwrite(File.join(D, "MapInfos.rxdata"), Marshal.dump(infos))

# ---- the door on Magdala: a copy of Cana's synagogue door (sound, door, fade, walk in)
cana_door = iv(load_map.(86), :events).values.find { |e| iv(e, :x) == 48 && iv(e, :y) == 16 }
m = load_map.(MAG); evs = iv(m, :events)
evs.delete_if { |_, e| iv(e, :name) == "Synagogue door" }
door = Marshal.load(Marshal.dump(cana_door)); id = (evs.keys.max || 0) + 1
set(door, id: id, name: "Synagogue door", x: DOOR[0], y: DOOR[1]); repoint.(door, DOWN, 11, 24, 8); evs[id] = door
File.binwrite(mapfile.(MAG), Marshal.dump(m))

# ---- metadata: Magdala and both floors sit on the Town Map's Magdala square (17,5)
md = Marshal.load(File.binread(File.join(D, "map_metadata.dat")))
set(md[MAG], town_map_position: [2, 17, 5])
[[DOWN, "Magdala Synagogue (Down)", 130], [UP, "Magdala Synagogue (Up)", 131]].each do |mid, name, src|
  e = Marshal.load(Marshal.dump(md[src] || md[96])); set(e, id: mid, real_name: name, town_map_position: [2, 17, 5]); md[mid] = e
end
File.binwrite(File.join(D, "map_metadata.dat"), Marshal.dump(md))
pf = File.join(P, "map_metadata.txt"); s = File.read(pf, encoding: "bom|utf-8")
put = ->(key, body) { re = /^\[#{key}\][^\n]*\n(?:(?!\[|#-).*\n?)*/; s = s =~ re ? s.sub(re) { body } : s.rstrip + "\n#-------------------------------\n" + body }
put.("156", "[156]   # Magdala\nName = Magdala\nMapPosition = 2,17,5\nOutdoor = true\nShowArea = true\nBattleBack = field\n")
put.(format("%03d", DOWN), format("[%03d]   # Magdala Synagogue (Down)\nMapPosition = 2,17,5\n", DOWN))
put.(format("%03d", UP), format("[%03d]   # Magdala Synagogue (Up)\nMapPosition = 2,17,5\n", UP))
File.write(pf, "﻿" + s)

# ---- Fly: land in front of the synagogue, like Cana (two steps below the door)
tf = File.join(D, "town_map.dat"); tm = Marshal.load(File.binread(tf))
pts = iv(tm[2], :point); pt = pts.find { |q| q[0] == 17 && q[1] == 5 }
pt[4], pt[5], pt[6] = MAG, DOOR[0], DOOR[1] + 2
File.binwrite(tf, Marshal.dump(tm))
tp = File.join(P, "town_map.txt"); t = File.read(tp, encoding: "bom|utf-8")
t = t.sub(/^Point = 17,5,Magdala.*$/, "Point = 17,5,Magdala,,#{MAG},#{DOOR[0]},#{DOOR[1] + 2}")
File.write(tp, t)   # (this file has no BOM)

sy = Marshal.load(File.binread(File.join(D, "System.rxdata"))); sy.instance_variable_set(:@magic_number, iv(sy, :magic_number) + 1)
File.binwrite(File.join(D, "System.rxdata"), Marshal.dump(sy))
puts "synagogue down #{DOWN}, up #{UP}; door at #{DOOR.join(',')}; fly to #{DOOR[0]},#{DOOR[1] + 2}"
