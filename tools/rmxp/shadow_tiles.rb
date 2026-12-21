# Shadow tile settings (see shadow_tiles.py): terrain tag 13 ("Neutral") so they never change walking:
# painted over a wall it stays a wall, over grass it stays grass. Col 0 under the player (priority 0),
# col 1 over the player (priority 2).
require_relative "stubs"
D = "game/Data"; ROW = 723
n = 384 + (ROW + 1) * 8
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  tb = {}; %i[passages priorities terrain_tags].each { |k| a = iv(ts, k).d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n; tb[k] = a }
  8.times { |c| id = 384 + ROW * 8 + c; tb[:passages][id] = 0; tb[:priorities][id] = c == 1 ? 2 : 0; tb[:terrain_tags][id] = c < 2 ? 13 : 0 }
  tb.each { |k, a| iv(ts, k).d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*") }
end
File.binwrite(f, Marshal.dump(tss))
puts "shadow tile settings: Outside row #{ROW}"
