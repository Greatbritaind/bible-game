# Tabor Trail (map 134) joins its neighbours seamlessly (map connections, no warps). Re-runnable.
#  - Nain's north forest gap (x 17-18) <-> the trail's bottom gap (x 24-25): the trees under the
#    trail's gap are cleared down to the edge, and Nain's top row in its gap is opened.
#  - The trail's top gap (x 27-30) <-> the fence gap at the bottom of Route 2 (x 18-21).
# Usage: ruby tools/rmxp/tabor_trail.rb game
require_relative "stubs.rb"
game = ARGV[0] || "game"
NAIN, TRAIL, ROUTE2 = 126, 134, 85
path = ->(id) { File.join(game, "Data", format("Map%03d.rxdata", id)) }
maps = [NAIN, TRAIL, ROUTE2].to_h { |id| [id, Marshal.load(File.binread(path.(id)))] }

# the old warps
maps[TRAIL].then { |m| iv(m, :events).delete_if { |_, e| iv(e, :name).to_s =~ /\ATo (Nain|Route 2)/ } }
[NAIN, ROUTE2].each { |id| iv(maps[id], :events).delete_if { |_, e| iv(e, :name).to_s.start_with?("To Tabor Trail") } }

def cells(map)
  t = iv(map, :data); raw = iv(t, :d)
  head = raw.byteslice(0, 20); vals = raw.byteslice(20..).unpack("s<*")
  [t, head, vals, iv(map, :width), iv(map, :height)]
end
def save_cells(t, head, vals) = t.instance_variable_set(:@d, head + vals.pack("s<*"))
# trail: clear the trees (layers 2 and 3) under the bottom gap, x 24-25 from y 52 to the edge
t, head, v, w, h = cells(maps[TRAIL])
(52...h).each { |y| [24, 25].each { |x| [1, 2].each { |z| v[x + y * w + z * w * h] = 0 } } }
save_cells(t, head, v)
# Nain: its gap's middle tiles (row 1) on the top row too, so the gap runs to the edge
t, head, v, w, h = cells(maps[NAIN])
[17, 18].each { |x| v[x + 0 * w + 1 * w * h] = v[x + 1 * w + 1 * w * h] }
save_cells(t, head, v)
maps.each { |id, m| File.binwrite(path.(id), Marshal.dump(m)) }

# map connections: a point on the first map's edge lines up with a point on the second's
CONNS = [[ROUTE2, "S", 18, TRAIL, "N", 27], [TRAIL, "S", 24, NAIN, "N", 17]]
dat = File.join(game, "Data/map_connections.dat")
d = Marshal.load(File.binread(dat))
d.reject! { |c| [c[0], c[3]].include?(TRAIL) }
d.concat(CONNS)
File.binwrite(dat, Marshal.dump(d))
pbs = File.join(game, "PBS/map_connections.txt")
names = { "N" => "North", "S" => "South", "E" => "East", "W" => "West" }
lines = File.read(pbs, encoding: "bom|utf-8").lines.reject { |l| l =~ /\A\s*(#{TRAIL},|\d+,\w+,\d+,#{TRAIL},)/ }
lines << "\n" unless lines.last.to_s.end_with?("\n")
CONNS.each { |a, ea, oa, b, eb, ob| lines << "#{a},#{names[ea]},#{oa},#{b},#{names[eb]},#{ob}\n" }
File.write(pbs, "﻿" + lines.join.sub(/\A﻿/, ""))
puts "Tabor Trail: connected to Route 2 and Nain"
