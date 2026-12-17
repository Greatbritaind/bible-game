# The Route 7 lime kiln (story chat, Dec 17): a 3x3 brown stone kiln in new Outside rows 678-680,
# cols 0-2, fire arch centered in the bottom-middle tile. All 9 tiles are solid.
# The fire flicker is a separate event graphic: Graphics/Characters/Kiln_fire.png (4 frames,
# 32x32): put the event on the kiln's bottom-middle tile, Step Anime + Direction Fix + Through ON,
# Below Characters. Re-runnable.
require_relative "stubs"
D = "game/Data"; ROW = 678
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
n = 384 + (ROW + 3) * 8
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  { passages: nil, priorities: nil, terrain_tags: nil }.each_key do |k|
    t = iv(ts, k); a = t.d[20..].unpack("s<*")
    a += [0] * (n - a.size) if a.size < n
    3.times { |r| 3.times { |c| a[384 + (ROW + r) * 8 + c] = (k == :passages ? 15 : 0) } }
    t.d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*")
  end
end
File.binwrite(f, Marshal.dump(tss))
puts "Outside tables now cover #{n} tiles; kiln tiles start at #{384 + ROW * 8} (rows #{ROW}-#{ROW + 2}, cols 0-2)"
