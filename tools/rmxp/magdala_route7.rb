# Magdala (156) <-> Route 7 (170): warps through two forest gaps (Britain, Dec 17), like Nain <-> Tabor Trail.
#  - Magdala's south forest notch (41,36)/(42,36): step in and you arrive just below Route 7's north
#    notch (27,10)/(28,10) facing south.
#  - Route 7's north notch (27,9)/(28,9): back to Magdala just above its notch (y 35), facing north.
# Usage: ruby tools/rmxp/magdala_route7.rb game      (re-runnable)
require_relative "stubs.rb"
game = ARGV[0] || "game"
MAG, R7 = 156, 170
path = ->(id) { File.join(game, "Data", format("Map%03d.rxdata", id)) }
tmpl = iv(Marshal.load(File.binread(path.(113))), :events)[1] # fade out, transfer, fade in
maps = [MAG, R7].to_h { |id| [id, Marshal.load(File.binread(path.(id)))] }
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
{ 41 => 27, 42 => 28 }.each do |mx, rx|
  place(maps[MAG], tmpl, "To Route 7 #{mx}", mx, 36, [0, R7, rx, 10, 2, 1])
  place(maps[R7], tmpl, "To Magdala #{rx}", rx, 9, [0, MAG, mx, 35, 8, 1])
end
maps.each { |id, m| File.binwrite(path.(id), Marshal.dump(m)) }
sf = File.join(game, "Data", "System.rxdata"); sys = Marshal.load(File.binread(sf))
sys.instance_variable_set(:@magic_number, iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "Magdala (41-42,36) <-> Route 7 (27-28,9)"
