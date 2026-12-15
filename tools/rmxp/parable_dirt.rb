# Tileset data for the parable dirt (tools/sprites/parable_dirt.py: Outside.png rows 663-667),
# then paint Route 6's top patch rocky and middle patch thorny (bottom stays good dirt).
# Rocky and sandy are walkable; thorny is blocked. Safe to run again.
require_relative "stubs"
ROW0 = 663; SETS = { rocky: [0, 0x00], thorny: [3, 0x0f], sandy: [6, 0x00] }
nid = ->(set, oid) { o = oid - 384; r, c = o.divmod(8); 384 + (ROW0 + r - 77) * 8 + SETS[set][0] + (c - 3) }
f = "game/Data/Tilesets.rxdata"; ts = Marshal.load(File.binread(f))
need = 384 + (ROW0 + 5) * 8
ts.each_with_index do |t, i|
  next unless t && iv(t, :tileset_name) == "Outside"
  %i[passages priorities terrain_tags].each do |k|
    tab = iv(t, k); d = iv(tab, :d); head = d.byteslice(0, 20).unpack("l<5"); vals = d.byteslice(20..).unpack("s<*")
    vals.fill(0, vals.size...need) if vals.size < need
    SETS.each do |set, (_, pass)|
      [77, 78, 79, 80, 81].each { |r| [3, 4].each { |c| o = 384 + r * 8 + c; n = nid.(set, o)
        vals[n] = k == :passages ? pass : vals[o] } }
    end
    head[1] = vals.size; head[4] = vals.size
    tab.instance_variable_set(:@d, head.pack("l<5") + vals.pack("s<*"))
  end
  puts "tileset #{i} (Outside): #{need} tiles"
end
File.binwrite(f, Marshal.dump(ts))
# Route 6: top patch (rows 31-33) rocky, middle (35-37) thorny, at x 1-2 on layer 2
mf = "game/Data/Map155.rxdata"; m = Marshal.load(File.binread(mf)); tab = iv(m, :data); raw = iv(tab, :d)
w, h = raw.unpack("l<5")[1, 2]; d = raw.byteslice(20..).unpack("s<*")
base = ->(v) { v >= 384 + 663 * 8 ? nil : v }        # (a re-run: find the original piece again)
orig = { }; [[77, 0], [79, 1], [81, 2]].each { |r, k| [3, 4].each { |c| orig[384 + r * 8 + c] = true } }
{ 31 => :rocky, 35 => :thorny }.each do |y0, set|
  3.times { |dy| [1, 2].each { |x| i = w * h + (y0 + dy) * w + x; v = d[i]
    if v >= 384 + ROW0 * 8 then o = v - 384 - ROW0 * 8; r, c = o.divmod(8); v = 384 + (77 + r) * 8 + 3 + c % 3 end
    raise "unexpected tile #{v} at #{x},#{y0 + dy}" unless orig[v]
    d[i] = nid.(set, v) } }
end
tab.instance_variable_set(:@d, raw.byteslice(0, 20) + d.pack("s<*")); File.binwrite(mf, Marshal.dump(m))
puts "Route 6: rocky at 1-2,31-33; thorny at 1-2,35-37"
