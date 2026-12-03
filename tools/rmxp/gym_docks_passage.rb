# The dock tiles on the Gyms interior tileset (14), rows 155-156, ids 1624-1639 (see
# tools/sprites/gym_docks.py): walkways and landings can be walked on; the shadows can't. Re-runnable.
require_relative 'stubs'
f = 'game/Data/Tilesets.rxdata'
ts = Marshal.load(File.binread(f))
t = ts[14]
abort "tileset 14 isn't Gyms interior" unless iv(t, :tileset_name) == "Gyms interior"
SIZE = 5192   # the tileset's own size (it once grew to 5208 for rows at the very end)
PASS = (1624..1636).to_h { |i| [i, 0] }.merge((1637..1639).to_h { |i| [i, 15] })
# rows 157-160 (tools/sprites/gym_boats.py): the two rowboats are solid, like on Outside;
# the plain middle dock tile (row 157, col 5 = 1645) can be walked on
BOATS = [157, 158].flat_map { |r| (0..2).map { |c| 384 + r * 8 + c } } +
        (157..160).flat_map { |r| [3, 4].map { |c| 384 + r * 8 + c } }
PASS.merge!(BOATS.to_h { |i| [i, 15] }).merge!(1645 => 0, 1646 => 0)   # 1646: left dock edge
{ passages: PASS, priorities: {}, terrain_tags: {} }.each do |k, set|
  tab = iv(t, k)
  raw = iv(tab, :d)
  vals = raw.byteslice(20..).unpack("s<*")
  vals.fill(0, vals.size...SIZE) if vals.size < SIZE
  vals = vals[0, SIZE]
  set.each { |i, v| vals[i] = v }
  tab.instance_variable_set(:@d, [1, SIZE, 1, 1, SIZE].pack("l<5") + vals.pack("s<*"))
  %i[xsize ysize zsize].each { |a| tab.instance_variable_set(:"@#{a}", a == :xsize ? SIZE : 1) if tab.instance_variable_defined?(:"@#{a}") }
end
File.binwrite(f, Marshal.dump(ts))
puts "Gyms interior: dock tiles' passage set (#{SIZE} tiles)"
