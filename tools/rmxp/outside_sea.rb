# Outside tileset: autotile slot 2 "Sea without shore" (7 tiles, all on sample routes) becomes "Sea",
# the water with the brown rocky edge where sand meets the sea (Britain, Dec 7 2026). Same water
# settings (passage, terrain tag) as before. Re-runnable.
require_relative 'stubs'
f = 'game/Data/Tilesets.rxdata'
ts = Marshal.load(File.binread(f))
names = iv(ts[1], :autotile_names)
names[1] = "Sea"
File.binwrite(f, Marshal.dump(ts))
puts "Outside autotiles: #{names.inspect}"
