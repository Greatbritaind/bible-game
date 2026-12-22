# Tiberias stadium, outside only: Britain's reworked stadium (Dec 21), 11x6 tiles, shifted half a tile so
# the entrance fills exactly one tile (column 5 of 0-10). The tileset is 8 wide, so it's stored in two parts:
# Outside rows 724-729, cols 0-5 = the LEFT part (stadium columns 0-5, entrance in its last column);
# Outside rows 730-735, cols 0-4 = the RIGHT part (stadium columns 6-10). Paint them side by side.
# Top row walk-behind; the rest solid; the entrance tile walkable.
require_relative "stubs"
R0 = 724; n = 384 + (R0 + 12) * 8
f = "game/Data/Tilesets.rxdata"; tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  tb = {}; %i[passages priorities terrain_tags].each { |k| a = iv(ts, k).d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n; tb[k] = a }
  (R0...R0 + 12).each { |r| 8.times { |c| id = 384 + r * 8 + c; tb[:passages][id] = 0; tb[:priorities][id] = 0; tb[:terrain_tags][id] = 0 } }
  [[R0, 6, 5], [R0 + 6, 5, nil]].each do |top, w, door|
    6.times do |r|
      w.times do |c|
        id = 384 + (top + r) * 8 + c
        pass, pri = (r == 0 ? [0, 1] : [15, 0])
        pass = 0 if door && r == 5 && c == door
        tb[:passages][id] = pass; tb[:priorities][id] = pri
      end
    end
  end
  tb.each { |k, a| iv(ts, k).d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*") }
end
File.binwrite(f, Marshal.dump(tss)); puts "stadium: Outside rows #{R0}-#{R0 + 11}"
