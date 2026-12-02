# A storage box (the synagogues' wooden cabinet) in the Cana Game Corner, so the class can move
# Pokémon around while it waits there. Re-runnable. Usage: ruby tools/rmxp/gc_box.rb game/Data
require_relative "stubs.rb"
dir = ARGV[0] || "game/Data"
X, Y = 4, 4   # the cabinet's bottom tile (top tile is one above)
syn = Marshal.load(File.binread(File.join(dir, "Map077.rxdata")))
cab = iv(syn, :events)[10]
path = File.join(dir, "Map124.rxdata")
m = Marshal.load(File.binread(path))
t = iv(m, :data)
w, h = iv(m, :width), iv(m, :height)
head = t.d[0, 20]
cells = t.d[20..].unpack("s<*")
cells[1 * w * h + (Y - 1) * w + X] = 1175
cells[1 * w * h + Y * w + X] = 1183
t.d = head + cells.pack("s<*")
evs = iv(m, :events)
old = evs.find { |_, e| iv(e, :name) == "Storage box" }
id = old ? old[0] : evs.keys.max + 1
e = Marshal.load(Marshal.dump(cab))
e.instance_variable_set(:@id, id); e.instance_variable_set(:@name, "Storage box")
e.instance_variable_set(:@x, X); e.instance_variable_set(:@y, Y)
evs[id] = e
File.binwrite(path, Marshal.dump(m))
puts "Storage box is event #{id}"
