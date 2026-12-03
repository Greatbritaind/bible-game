# The Gyms interior tileset (14) grows by two rows (the dock tiles, ids 5192-5207, see
# tools/sprites/gym_docks.py): walkways and landings can be walked on; the shadows and legs
# below them can't. Re-runnable.
require_relative 'stubs'
f = 'game/Data/Tilesets.rxdata'
ts = Marshal.load(File.binread(f))
t = ts[14]
abort "tileset 14 isn't Gyms interior" unless iv(t, :tileset_name) == "Gyms interior"
SIZE = 5208
PASS = (5192..5199).to_h { |i| [i, 0] }.merge((5200..5204).to_h { |i| [i, 15] }).merge((5205..5207).to_h { |i| [i, 0] })
{ passages: PASS, priorities: {}, terrain_tags: {} }.each do |k, set|
  tab = iv(t, k)
  raw = iv(tab, :d)
  vals = raw.byteslice(20..).unpack("s<*")
  vals.fill(0, vals.size...SIZE) if vals.size < SIZE
  set.each { |i, v| vals[i] = v }
  tab.instance_variable_set(:@d, [1, SIZE, 1, 1, SIZE].pack("l<5") + vals.pack("s<*"))
  %i[xsize ysize zsize].each { |a| tab.instance_variable_set(:"@#{a}", a == :xsize ? SIZE : 1) if tab.instance_variable_defined?(:"@#{a}") }
end
File.binwrite(f, Marshal.dump(ts))
puts "Gyms interior: #{SIZE} tiles"
