# Tileset data for the parable dirt (tools/sprites/parable_dirt.py): every good-dirt piece
# (Outside.png cols 0-4, rows 77-81) has a rocky, thorny and sandy copy, each a 5x5 block at the
# bottom of the sheet: rocky rows 663-667, thorny 668-672, sandy 673-677. Rocky and sandy are
# walkable; thorny is blocked. Then Route 6: top patch rocky, middle thorny (bottom stays good dirt).
# Safe to run again.
require_relative "stubs"
SETS = { rocky: [663, 0x00], thorny: [668, 0x0f], sandy: [673, 0x00] }
nid = ->(set, oid) { r, c = (oid - 384).divmod(8); 384 + (SETS[set][0] + r - 77) * 8 + c }
SRC = [77, 78, 79, 80, 81].product([0, 1, 2, 3, 4]).map { |r, c| 384 + r * 8 + c }
f = "game/Data/Tilesets.rxdata"; ts = Marshal.load(File.binread(f))
need = 384 + 678 * 8
ts.each_with_index do |t, i|
  next unless t && iv(t, :tileset_name) == "Outside"
  %i[passages priorities terrain_tags].each do |k|
    tab = iv(t, k); d = iv(tab, :d); head = d.byteslice(0, 20).unpack("l<5"); vals = d.byteslice(20..).unpack("s<*")
    vals = vals[0, 384 + 663 * 8]; vals.fill(0, vals.size...need)       # (clears an older layout too)
    SETS.each { |set, (_, pass)| SRC.each { |o| vals[nid.(set, o)] = k == :passages ? pass : vals[o] } }
    head[1] = vals.size; head[4] = vals.size
    tab.instance_variable_set(:@d, head.pack("l<5") + vals.pack("s<*"))
  end
  puts "tileset #{i} (Outside): #{need} tiles"
end
File.binwrite(f, Marshal.dump(ts))
mf = "game/Data/Map155.rxdata"; m = Marshal.load(File.binread(mf)); tab = iv(m, :data); raw = iv(tab, :d)
w, h = raw.unpack("l<5")[1, 2]; d = raw.byteslice(20..).unpack("s<*")
PATCH = [[1003, 1004], [1019, 1020], [1035, 1036]]                   # the good-dirt patch, top to bottom
{ 31 => :rocky, 35 => :thorny }.each do |y0, set|
  PATCH.each_with_index { |row, dy| row.each_with_index { |o, dx| d[w * h + (y0 + dy) * w + 1 + dx] = nid.(set, o) } }
end
tab.instance_variable_set(:@d, raw.byteslice(0, 20) + d.pack("s<*")); File.binwrite(mf, Marshal.dump(m))
puts "Route 6: rocky at 1-2,31-33; thorny at 1-2,35-37"
