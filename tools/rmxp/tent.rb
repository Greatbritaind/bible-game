# Workers' camp tent (Britain, Dec 17): a canvas tent, 7 x 5 tiles, in Outside rows 682-686, cols 0-6.
# Her picture recolored to the game's warmer browns with a dark outline (#2c1a0e), doubled to the tileset's
# pixel size (so its door is one tile wide), bottom-aligned, with the
# door in the middle column (3). All 35 tiles are solid. Paint it on layer 2. Re-runnable (tables only; the
# picture was pasted into Graphics/Tilesets/Outside.png).
require_relative "stubs"
D = "game/Data"; ROW = 682; ROWS = 5; COLS = 7
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
n = 384 + (ROW + ROWS) * 8
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  { passages: nil, priorities: nil, terrain_tags: nil }.each_key do |k|
    t = iv(ts, k); a = t.d[20..].unpack("s<*")
    next if a.size >= n   # (already there: keep Britain's own walk / on-top settings from the editor)
    a += [0] * (n - a.size)
    ROWS.times { |r| COLS.times { |c| a[384 + (ROW + r) * 8 + c] = (k == :passages ? 15 : 0) } }
    t.d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*")
  end
end
File.binwrite(f, Marshal.dump(tss))
puts "tent: tiles #{384 + ROW * 8}.. (rows #{ROW}-#{ROW + ROWS - 1}, cols 0-#{COLS - 1})"
