# Settings for the Tiberias colonnade buildings (tiberias_colonnades.py), Outside rows 708-722.
# Same rules as the other Tiberias buildings: the roof's top row is walk-behind (priority 1), the rest
# solid; blank tiles (the gaps between the columns) are left open. Re-runnable.
require_relative "stubs"
D = "game/Data"; R0 = 708; ROWS = 15
blank = `python3 -c "
from PIL import Image
t=Image.open('game/Graphics/Tilesets/Outside.png').convert('RGBA')
print(' '.join(str(r*8+c) for r in range(#{ROWS}) for c in range(8) if not t.crop((c*32,(#{R0}+r)*32,c*32+32,(#{R0}+r)*32+32)).getbbox()))"`.split.map(&:to_i)
n = 384 + (R0 + ROWS) * 8
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  tb = {}; %i[passages priorities terrain_tags].each { |k| a = iv(ts, k).d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n; a = a[0, n]; tb[k] = a }
  ROWS.times do |r|
    8.times do |c|
      id = 384 + (R0 + r) * 8 + c
      tb[:passages][id], tb[:priorities][id] = blank.include?(r * 8 + c) ? [0, 0] : (r == 0 ? [0, 1] : [15, 0])
      tb[:terrain_tags][id] = 0
    end
  end
  tb.each { |k, a| iv(ts, k).d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*") }
end
File.binwrite(f, Marshal.dump(tss))
puts "colonnade settings: Outside rows #{R0}-#{R0 + ROWS - 1} (#{blank.size} blank tiles left open)"
