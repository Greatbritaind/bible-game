# The Brine autotile (tools/sprites/brine_autotile.py) in the Gyms tileset's first autotile slot:
# walkable, under characters, terrain tag 20 (Brine: slide like ice; plugin RTJ Brine). Re-runnable.
require_relative "stubs"
f = "game/Data/Tilesets.rxdata"; ts = Marshal.load(File.binread(f))
t = ts.each_with_index.find { |x, _| x && iv(x, :name) == "Gyms" }&.first or abort "no Gyms tileset"
names = iv(t, :autotile_names); names[0] = "Brine"
{ passages: 0, priorities: 0, terrain_tags: 20 }.each do |k, v|
  tab = iv(t, k); d = iv(tab, :d); vals = d.byteslice(20..).unpack("s<*")
  (48...96).each { |i| vals[i] = v }
  tab.instance_variable_set(:@d, d.byteslice(0, 20) + vals.pack("s<*"))
end
File.binwrite(f, Marshal.dump(ts))
puts "Gyms autotiles: #{names.inspect}"
