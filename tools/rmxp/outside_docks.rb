# Passage, priority and terrain for the dock tiles copied onto Outside (tools/sprites/outside_docks.py):
# the same as on Gyms interior. Outside grows to 659 rows (5656 tiles). Re-runnable.
require_relative 'stubs'
f = 'game/Data/Tilesets.rxdata'
ts = Marshal.load(File.binread(f))
out, gym = ts[1], ts[14]
abort "unexpected tilesets" unless iv(out, :tileset_name) == "Outside" && iv(gym, :tileset_name) == "Gyms interior"
SIZE = 384 + 659 * 8
MAP = (0..15).to_h { |i| [5632 + i, 1624 + i] }.merge(5653 => 1645, 5654 => 1646)
%i[passages priorities terrain_tags].each do |k|
  src = iv(iv(gym, k), :d).byteslice(20..).unpack("s<*")
  tab = iv(out, k)
  vals = iv(tab, :d).byteslice(20..).unpack("s<*")
  vals.fill(0, vals.size...SIZE) if vals.size < SIZE
  vals = vals[0, SIZE]
  MAP.each { |o, g| vals[o] = src[g] }
  tab.instance_variable_set(:@d, [1, SIZE, 1, 1, SIZE].pack("l<5") + vals.pack("s<*"))
  tab.instance_variable_set(:@xsize, SIZE) if tab.instance_variable_defined?(:@xsize)
end
File.binwrite(f, Marshal.dump(ts))
puts "Outside: dock tiles 5632-5655 (#{SIZE} tiles)"
