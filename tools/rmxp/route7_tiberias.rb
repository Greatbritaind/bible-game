# Route 7 (170) <-> Tiberius (172) through the arcade (Britain, Dec 20).
#  - Route 7: walk down onto any tile of the arcade's top row (x 20-26, y 64) and you come out of the
#    center arch in Tiberius, at (23,6), facing south.
#  - Tiberius: walk up into any of the three arches (x 21, 23, 25 at y 5) and you're back on Route 7,
#    just north of the building (same column, y 63), facing north.
# Usage: ruby tools/rmxp/route7_tiberias.rb game      (re-runnable)
require_relative "stubs.rb"
game = ARGV[0] || "game"
R7, TIB = 170, 172
ROOF = (20..26).to_a; ROOF_Y = 64
ARCHES = [21, 23, 25]; ARCH_Y = 5; CENTER = 23   # (Britain moved the arcade down; the arch spots are at y 5)
path = ->(id) { File.join(game, "Data", format("Map%03d.rxdata", id)) }
tmpl = iv(Marshal.load(File.binread(path.(113))), :events)[1] # fade out, transfer, fade in
maps = [R7, TIB].to_h { |id| [id, Marshal.load(File.binread(path.(id)))] }
def place(map, tmpl, name, x, y, dest)
  evs = iv(map, :events)
  old = evs.find { |_, e| iv(e, :name) == name }
  id = old ? old[0] : (evs.keys.max || 0) + 1
  e = Marshal.load(Marshal.dump(tmpl))
  e.instance_variable_set(:@id, id); e.instance_variable_set(:@name, name)
  e.instance_variable_set(:@x, x); e.instance_variable_set(:@y, y)
  pg = iv(e, :pages)[0]
  list = iv(pg, :list).reject { |c| iv(c, :code) == 250 } # (no door sound)
  list.each { |c| iv(c, :parameters).replace(dest) if iv(c, :code) == 201 }
  pg.instance_variable_set(:@list, list)
  evs[id] = e
end
ROOF.each { |x| place(maps[R7], tmpl, "To Tiberius #{x}", x, ROOF_Y, [0, TIB, CENTER, ARCH_Y + 1, 2, 1]) }
ARCHES.each { |x| place(maps[TIB], tmpl, "To Route 7 #{x}", x, ARCH_Y, [0, R7, x, ROOF_Y - 1, 8, 1]) }
maps.each { |id, m| File.binwrite(path.(id), Marshal.dump(m)) }
sf = File.join(game, "Data", "System.rxdata"); sys = Marshal.load(File.binread(sf))
sys.instance_variable_set(:@magic_number, iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "Route 7 arcade roof (20-26,64) -> Tiberius (23,#{ARCH_Y + 1}); Tiberius arches #{ARCHES.inspect} -> Route 7 (x,63)"
