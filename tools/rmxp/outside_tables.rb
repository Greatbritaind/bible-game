# Passage, priority and terrain for the tables and stool copied onto Outside (tools/sprites/outside_tables.py):
# the same as on Interior General. Outside grows to 663 rows (5688 tiles). Re-runnable.
require_relative 'stubs'
f = 'game/Data/Tilesets.rxdata'
ts = Marshal.load(File.binread(f))
out, src = ts[1], ts[3]
abort "unexpected tilesets" unless iv(out, :tileset_name) == "Outside" && iv(src, :tileset_name) == "Interior general"
SIZE = 384 + 663 * 8
LAYOUT = [[1285, 1286, 1309, 1310, 1311, 1950, 2086, 2087], [1293, 1294, 1317, 1318, 1319, 1958, 2094, 2095]]
MAP = {}
LAYOUT.each_with_index { |row, r| row.each_with_index { |n, c| MAP[384 + (659 + r) * 8 + c] = n } }
# the long round table (rows 661-662): the middle takes the left half's settings
[[2086, 2086, 2087], [2094, 2094, 2095]].each_with_index { |row, r| row.each_with_index { |n, c| MAP[384 + (661 + r) * 8 + c] = n } }
%i[passages priorities terrain_tags].each do |k|
  from = iv(iv(src, k), :d).byteslice(20..).unpack("s<*")
  tab = iv(out, k)
  vals = iv(tab, :d).byteslice(20..).unpack("s<*")
  vals.fill(0, vals.size...SIZE) if vals.size < SIZE
  vals = vals[0, SIZE]
  MAP.each { |o, g| vals[o] = from[g] }
  tab.instance_variable_set(:@d, [1, SIZE, 1, 1, SIZE].pack("l<5") + vals.pack("s<*"))
  tab.instance_variable_set(:@xsize, SIZE) if tab.instance_variable_defined?(:@xsize)
end
File.binwrite(f, Marshal.dump(ts))
puts "Outside: tables and stool #{MAP.keys.min}-#{MAP.keys.max} (#{SIZE} tiles)"
