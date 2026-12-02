# Tabor Trail (map 134) and its neighbours. Re-runnable.
#  - Nain's north forest gap (17,1)/(18,1) <-> the trail's bottom gap (24,51)/(25,51): warps. You
#    arrive just above the trail's gap (y 50) facing north, and back in Nain below its gap (y 3).
#  - The trail's top gap (x 27-30) and the fence gap at the bottom of Route 2 (x 18-21): a map
#    connection, so you just walk from one to the other.
# Usage: ruby tools/rmxp/tabor_trail.rb game
require_relative "stubs.rb"
game = ARGV[0] || "game"
NAIN, TRAIL, ROUTE2 = 126, 134, 85
path = ->(id) { File.join(game, "Data", format("Map%03d.rxdata", id)) }
tmpl = iv(Marshal.load(File.binread(path.(113))), :events)[1] # fade out, transfer, fade in
maps = [NAIN, TRAIL, ROUTE2].to_h { |id| [id, Marshal.load(File.binread(path.(id)))] }

def place(map, tmpl, name, x, y, dest)
  evs = iv(map, :events)
  old = evs.find { |_, e| iv(e, :name) == name }
  id = old ? old[0] : (evs.keys.max || 0) + 1
  e = Marshal.load(Marshal.dump(tmpl))
  e.instance_variable_set(:@id, id); e.instance_variable_set(:@name, name)
  e.instance_variable_set(:@x, x); e.instance_variable_set(:@y, y)
  pg = iv(e, :pages)[0]
  list = iv(pg, :list).reject { |c| iv(c, :code) == 250 } # no door sound outdoors
  list.each { |c| iv(c, :parameters).replace(dest) if iv(c, :code) == 201 }
  pg.instance_variable_set(:@list, list)
  evs[id] = e
end
iv(maps[TRAIL], :events).delete_if { |_, e| iv(e, :name).to_s =~ /\ATo (Nain|Route 2)/ }
[NAIN, ROUTE2].each { |id| iv(maps[id], :events).delete_if { |_, e| iv(e, :name).to_s.start_with?("To Tabor Trail") } }
{ 17 => 24, 18 => 25 }.each do |nx, tx|
  place(maps[NAIN], tmpl, "To Tabor Trail #{nx}", nx, 1, [0, TRAIL, tx, 50, 8, 1])
  place(maps[TRAIL], tmpl, "To Nain #{tx}", tx, 51, [0, NAIN, nx, 3, 2, 1])
end
maps.each { |id, m| File.binwrite(path.(id), Marshal.dump(m)) }

# the map connection: a point just past Route 2's bottom edge is the trail's top row
CONNS = [[ROUTE2, "S", 18, TRAIL, "N", 27]]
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
puts "Tabor Trail: warps to Nain, joined to Route 2"
