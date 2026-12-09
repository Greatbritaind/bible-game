# encoding: utf-8
# The Four Corners room (map 136): a plain copy of the Cana Game Corner (map 124) with everything
# taken out (no tables, no people, no door). The class game puts everyone here; each quarter of the
# floor is an answer (drawn by the game, see FC_ZONES in src/ruby/multiplayer.rb and
# src/classgames.ts). Walkable floor: x 3..15, y 4..12; the middle row and column (x 9, y 8) are
# the walkway between quarters, where everyone arrives. Re-runnable.
require_relative 'stubs'
require_relative 'lib'
module GameData; class MapMetadata; end; end
NEW, SRC, PARENT = 136, 124, 153   # (Game Maps)
BLACK = 542
m = load_map(SRC)
iv(m, :events).clear
w, h = iv(m, :width), iv(m, :height)
t = iv(m, :data)
d = iv(t, :d)
head, cells = d.byteslice(0, 20), d.byteslice(20..).unpack("s<*")
at = ->(x, y, z) { x + y * w + z * w * h }
(2..13).each do |y|
  (3..15).each do |x|
    cells[at.(x, y, 1)] = 0   # clear tables, carpets, wall shelves...
    cells[at.(x, y, 2)] = 0
  end
end
# close the doorway at the bottom
(3..15).each { |x| cells[at.(x, 13, 0)] = 0; cells[at.(x, 13, 1)] = BLACK; cells[at.(x, 13, 2)] = 0 }
# patch the gaps in the black border
(0...h).each { |y| (17...w).each { |x| cells[at.(x, y, 1)] = BLACK if cells[at.(x, y, 0)] == 0 && cells[at.(x, y, 1)] == 0 } }
t.instance_variable_set(:@d, head + cells.pack("s<*"))
File.binwrite(format('game/Data/Map%03d.rxdata', NEW), Marshal.dump(m))

infos = Marshal.load(File.binread('game/Data/MapInfos.rxdata'))
info = infos[NEW] || deep(infos[SRC]).tap { |i| setv(i, order: infos.values.map { |v| iv(v, :order) }.max + 1) }
setv(info, name: "Four Corners", parent_id: PARENT)
infos[NEW] = info
File.binwrite('game/Data/MapInfos.rxdata', Marshal.dump(infos))

md = Marshal.load(File.binread('game/Data/map_metadata.dat'))
x = deep(md[SRC]); setv(x, id: NEW, real_name: "Four Corners")
md[NEW] = x
File.binwrite('game/Data/map_metadata.dat', Marshal.dump(md))
pbs = 'game/PBS/map_metadata.txt'
txt = File.read(pbs, encoding: "bom|utf-8").sub(/#-+\n\[136\][^\[]*/m, "")
pos = md[NEW].instance_variable_get(:@town_map_position)
txt = txt.rstrip + "\n#-------------------------------\n[136]   # Four Corners\nName = Four Corners\n" + (pos ? "MapPosition = #{pos.join(',')}\n" : "")
File.write(pbs, "﻿" + txt)
sf = 'game/Data/System.rxdata'
s = Marshal.load(File.binread(sf))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(s))
puts "Four Corners room: map 136"
