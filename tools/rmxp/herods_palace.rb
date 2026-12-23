# Herod's palace settings (see herods_palace.py): rows 0-1 draw over the player (row 0 walkable, for
# walking behind the roof's top edge), the rest solid; the door (column 8, row 7) and the steps below it
# (columns 7-9, row 8) walkable, so a door event can go on the door. Blank tiles open.
require_relative "stubs"
R0 = 760; ROWS = 9; PARTS = [[0, 8], [8, 8], [16, 1]]
OPEN = [[8, 7], [7, 8], [8, 8], [9, 8]]
n = 384 + (R0 + 3 * ROWS) * 8
blank = `python3 -c "
from PIL import Image
t=Image.open('game/Graphics/Tilesets/Outside.png').convert('RGBA')
print(' '.join(str(r*8+c) for r in range(#{3 * ROWS}) for c in range(8) if not t.crop((c*32,(#{R0}+r)*32,c*32+32,(#{R0}+r)*32+32)).getbbox()))"`.split.map(&:to_i)
f = "game/Data/Tilesets.rxdata"; tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  tb = {}; %i[passages priorities terrain_tags].each { |k| a = iv(ts, k).d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n; tb[k] = a }
  PARTS.each_with_index do |(c0, w), i|
    ROWS.times do |r|
      8.times do |c|
        id = 384 + (R0 + ROWS * i + r) * 8 + c
        if c >= w || blank.include?((ROWS * i + r) * 8 + c)
          pass, pri = 0, 0
        else
          pass = r == 0 || OPEN.include?([c0 + c, r]) ? 0 : 15
          pri = r <= 1 ? 1 : 0
        end
        tb[:passages][id] = pass; tb[:priorities][id] = pri; tb[:terrain_tags][id] = 0
      end
    end
  end
  tb.each { |k, a| iv(ts, k).d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*") }
end
File.binwrite(f, Marshal.dump(tss)); puts "palace settings: Outside rows #{R0}-#{R0 + 3 * ROWS - 1}"
