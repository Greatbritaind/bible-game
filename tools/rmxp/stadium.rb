# Tiberias stadium, outside only: Britain's reworked pieces (Dec 21), each 6 tiles tall, bottoms lined up.
# Outside rows 724-729: LEFT END (cols 0-2) + MIDDLE with the entrance and Herod's box (cols 3-6).
# Outside rows 730-735: RIGHT END (cols 0-2). Paint left end | middle | right end = 10 tiles wide.
# Top row walk-behind; the rest solid; the entrance (middle piece, bottom row, its cols 1-2) walkable.
require_relative "stubs"
R0 = 724; n = 384 + (R0 + 12) * 8
f = "game/Data/Tilesets.rxdata"; tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  tb = {}; %i[passages priorities terrain_tags].each { |k| a = iv(ts, k).d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n; tb[k] = a }
  (R0..R0 + 15).each { |r| 8.times { |c| id = 384 + r * 8 + c; tb[:passages][id] = 0; tb[:priorities][id] = 0; tb[:terrain_tags][id] = 0 } }
  [[R0, 0, 3], [R0, 3, 4], [R0 + 6, 0, 3]].each_with_index do |(top, c0, w), i|
    6.times do |r|
      w.times do |c|
        id = 384 + (top + r) * 8 + c0 + c
        pass, pri = (r == 0 ? [0, 1] : [15, 0])
        pass = 0 if i == 1 && r == 5 && [1, 2].include?(c)
        tb[:passages][id] = pass; tb[:priorities][id] = pri
      end
    end
  end
  tb.each { |k, a| iv(ts, k).d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*") }
end
File.binwrite(f, Marshal.dump(tss)); puts "stadium pieces: Outside rows #{R0}-#{R0 + 11}"
