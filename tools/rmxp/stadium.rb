# Tiberias stadium, outside only: Britain's reworked stadium (Dec 21), drawn at single size and doubled to
# match the tileset, then shifted half a tile so the entrance is centered on one tile (21x12 tiles, entrance = column 10).
# The tileset is 8 wide, so it's stored in three parts, each 12 rows tall:
#   rows 724-735 = stadium columns 0-7, rows 736-747 = columns 8-15, rows 748-759 = columns 16-20 (cols 0-4).
# Paint them side by side. Rows 0-1 draw over the player (row 0 walkable, for walking behind the top edge);
# the rest solid; the entrance tile walkable.
require_relative "stubs"
R0 = 724; n = 384 + (R0 + 36) * 8
f = "game/Data/Tilesets.rxdata"; tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  tb = {}; %i[passages priorities terrain_tags].each { |k| a = iv(ts, k).d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n; tb[k] = a }
  [[0, 8], [8, 8], [16, 5]].each_with_index do |(c0, w), i|
    12.times do |r|
      w.times do |c|
        id = 384 + (R0 + 12 * i + r) * 8 + c; sc = c0 + c
        pass = r == 0 ? 0 : 15; pri = r <= 1 ? 1 : 0
        pass = 0 if r == 11 && sc == 10
        tb[:passages][id] = pass; tb[:priorities][id] = pri; tb[:terrain_tags][id] = 0
      end
    end
  end
  tb.each { |k, a| iv(ts, k).d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*") }
end
File.binwrite(f, Marshal.dump(tss)); puts "stadium: Outside rows #{R0}-#{R0 + 35}"
