# The south-facing forest entrance (tools/sprites/forest_path_south.py) sits in new rows 678-680 of
# Outside.png. This grows the Outside tilesets' passage/priority/terrain tables to cover those rows and
# sets the new tiles: side columns (0 and 3) are trees (blocked), the path (cols 1-2) is walkable.
# Re-runnable.
require_relative "stubs"
D = "game/Data"; ROW = 678
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
n = 384 + (ROW + 3) * 8
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  { passages: nil, priorities: nil, terrain_tags: nil }.each_key do |k|
    t = iv(ts, k); a = t.d[20..].unpack("s<*")
    a += [0] * (n - a.size) if a.size < n
    if k == :passages
      3.times { |r| 4.times { |c| a[384 + (ROW + r) * 8 + c] = [0, 3].include?(c) ? 15 : 0 } }
    end
    t.d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*")
  end
end
File.binwrite(f, Marshal.dump(tss))
puts "Outside tables now cover #{n} tiles; south entrance tiles #{384 + ROW * 8}.. (cols 0-3)"
