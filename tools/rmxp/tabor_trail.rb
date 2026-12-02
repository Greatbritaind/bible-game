# Tabor Trail (map 134) connections, both ways. Re-runnable.
#  - Nain's north forest gap (17,1)/(18,1) <-> the trail's bottom gap (24,51)/(25,51); you arrive just
#    above the gap (y 50) facing north, and back in Nain just below its gap (y 3) facing south.
#  - The trail's top gap (27..30, y 0) <-> the fence gap at the bottom of Route 2 (18..21, y 43); you
#    arrive one tile in from the edge (trail y 1 facing south, Route 2 y 42 facing north).
# Usage: ruby tools/rmxp/tabor_trail.rb game/Data
require_relative "stubs.rb"
dir = ARGV[0] || "game/Data"
NAIN, TRAIL, ROUTE2 = 126, 134, 85
path = ->(id) { File.join(dir, format("Map%03d.rxdata", id)) }
tmpl = iv(Marshal.load(File.binread(path.(113))), :events)[1] # fade out, transfer, fade in
maps = { NAIN => nil, TRAIL => nil, ROUTE2 => nil }.to_h { |id, _| [id, Marshal.load(File.binread(path.(id)))] }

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
clear = ->(map, prefix) { iv(map, :events).delete_if { |_, e| iv(e, :name).to_s.start_with?(prefix) } }
clear.(maps[TRAIL], "To Nain"); clear.(maps[TRAIL], "To Route 2"); clear.(maps[ROUTE2], "To Tabor Trail")
{ 17 => 24, 18 => 25 }.each do |nx, tx|
  place(maps[NAIN], tmpl, "To Tabor Trail #{nx}", nx, 1, [0, TRAIL, tx, 50, 8, 1])
  place(maps[TRAIL], tmpl, "To Nain #{tx}", tx, 51, [0, NAIN, nx, 3, 2, 1])
end
{ 27 => 18, 28 => 19, 29 => 20, 30 => 21 }.each do |tx, rx|
  place(maps[TRAIL], tmpl, "To Route 2 #{tx}", tx, 0, [0, ROUTE2, rx, 42, 8, 1])
  place(maps[ROUTE2], tmpl, "To Tabor Trail #{rx}", rx, 43, [0, TRAIL, tx, 1, 2, 1])
end
maps.each { |id, m| File.binwrite(path.(id), Marshal.dump(m)) }
puts "done (trail #{iv(maps[TRAIL], :width)}x#{iv(maps[TRAIL], :height)})"
