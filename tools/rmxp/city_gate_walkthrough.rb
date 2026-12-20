# Walk-through city gate settings (see city_gate_walkthrough.py for the pictures). Outside rows 700-707.
#  Walkable: the three openings (cols 1, 3, 5) in every row; the rest solid.
#  Priority (how the game layers a tile over the player; 2 = also over his head when he's one tile
#  further south): roof 2, 2; front 2, 2, 1 (the bottom row only covers his feet, so he isn't shaded
#  once he steps out); back 0 (under him). The front tiles let the back tile below decide walking.
require_relative "stubs"
D = "game/Data"; R0 = 700; ROWS = 8; OPEN = [1, 3, 5]
PRI = [2, 2, 2, 2, 1, 0, 0, 0]
n = 384 + (R0 + ROWS) * 8
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  tb = {}; %i[passages priorities terrain_tags].each { |k| a = iv(ts, k).d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n; tb[k] = a }
  ROWS.times do |r|
    8.times do |c|
      id = 384 + (R0 + r) * 8 + c
      tb[:passages][id] = c == 7 ? 0 : (OPEN.include?(c) ? 0 : 15)
      tb[:priorities][id] = c == 7 ? 0 : PRI[r]
      tb[:terrain_tags][id] = 0
    end
  end
  tb.each { |k, a| iv(ts, k).d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*") }
end
File.binwrite(f, Marshal.dump(tss))
puts "walk-through city gate settings: Outside rows #{R0}-#{R0 + ROWS - 1}"
