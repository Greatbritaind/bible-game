# Tiberias Roman buildings (Britain, Dec 20): four Roman buildings and a statue, her pictures doubled to the
# tileset's pixel size (art in tools/rmxp/art/roman_buildings.png and roman_statue.png), in Outside rows
# 687-704 (where an unwanted earlier set was removed). Each building's top row is walk-behind (priority 1), the
# rest solid; the statue's top two tiles walk-behind, its base solid. Doors stay part of the walls
# (put a door event on them). Re-runnable: it only sets the tiles below.
require_relative "stubs"
D = "game/Data"; R0 = 687; ROWS = 18
# [name, first row, last row, first col, last col] in the 18 x 8 block (row 0 = Outside row 687)
ITEMS = [["townhouses with awnings", 0, 4, 0, 3], ["tiled-roof shop", 1, 4, 4, 6], ["balcony house", 5, 8, 0, 4],
         ["balcony house (open)", 9, 12, 0, 4], ["roof edge", 9, 9, 5, 5], ["city gate", 13, 17, 0, 6], ["statue", 0, 2, 7, 7]]
n = 384 + (R0 + ROWS) * 8
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  tb = {}; %i[passages priorities terrain_tags].each { |k| a = iv(ts, k).d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n; tb[k] = a }
  ITEMS.each do |name, r0, r1, c0, c1|
    (r0..r1).each do |r|
      (c0..c1).each do |c|
        id = 384 + (R0 + r) * 8 + c
        top = name == "statue" ? r < r1 : r == r0
        top = false if name == "roof edge"
        tb[:passages][id], tb[:priorities][id] = top ? [0, 1] : [15, 0]
        tb[:terrain_tags][id] = 0
      end
    end
  end
  tb.each { |k, a| iv(ts, k).d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*") }
end
File.binwrite(f, Marshal.dump(tss))
puts "Tiberias set 2: Outside rows #{R0}-#{R0 + ROWS - 1}"
