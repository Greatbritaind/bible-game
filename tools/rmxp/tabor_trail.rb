# Nain's north forest gap (17,1)/(18,1) <-> the bottom of Tabor Trail (map 134).
# Walking onto either gap tile takes you to the open bottom of the trail, facing north; the trail's
# bottom row takes you back to Nain, just below the gap, facing south. Re-runnable.
# Usage: ruby tools/rmxp/tabor_trail.rb game/Data
require_relative "stubs.rb"
dir = ARGV[0] || "game/Data"
NAIN, TRAIL = 126, 134
path = ->(id) { File.join(dir, format("Map%03d.rxdata", id)) }
tmpl = iv(Marshal.load(File.binread(path.(113))), :events)[1] # fade out, transfer, fade in
nain = Marshal.load(File.binread(path.(NAIN)))
trail = Marshal.load(File.binread(path.(TRAIL)))
th = iv(trail, :height)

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
[17, 18].each do |x|
  place(nain, tmpl, "To Tabor Trail #{x}", x, 1, [0, TRAIL, x, th - 2, 8, 1])
  place(trail, tmpl, "To Nain #{x}", x, th - 1, [0, NAIN, x, 3, 2, 1])
end
File.binwrite(path.(NAIN), Marshal.dump(nain))
File.binwrite(path.(TRAIL), Marshal.dump(trail))
puts "done (trail #{iv(trail, :width)}x#{th})"
