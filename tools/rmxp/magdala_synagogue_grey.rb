# Magdala's synagogue inside in grey stone (Britain, Dec 15), to match its grey building outside:
# the floors and walls of Nazareth's synagogue (121 down, 122 up), which has the same layout.
# Events (Rabbi, cabinet, exits, Trader, verses) stay as they are. Re-runnable.
require_relative "stubs"
[[157, 121], [158, 122]].each do |dst, src|
  df = format("game/Data/Map%03d.rxdata", dst)
  m = Marshal.load(File.binread(df)); s = Marshal.load(File.binread(format("game/Data/Map%03d.rxdata", src)))
  iv(m, :data).instance_variable_set(:@d, iv(iv(s, :data), :d).dup)
  File.binwrite(df, Marshal.dump(m))
  puts "map #{dst}: tiles from map #{src}"
end
