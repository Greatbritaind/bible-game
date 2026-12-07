# Passage, priority and terrain for the ladders copied onto Outside (tools/sprites/outside_ladders.py):
# the same as on Caves. Re-runnable.
require_relative 'stubs'
f = 'game/Data/Tilesets.rxdata'
ts = Marshal.load(File.binread(f))
src = ts[6]
abort "unexpected tileset" unless iv(src, :tileset_name) == "Caves"
CAVE = { up_top: 540, up_bot: 548, hole_top: 541, hole_bot: 549 }
MAP = {}
[[101, 104], [111, 114]].each do |up, hole|
  MAP[384 + up * 8 + 4] = CAVE[:up_top]; MAP[384 + (up + 1) * 8 + 4] = CAVE[:up_bot]
  MAP[384 + hole * 8 + 3] = CAVE[:hole_top]; MAP[384 + (hole + 1) * 8 + 3] = CAVE[:hole_bot]
end
ts.each_with_index do |out, i|
  next unless out && iv(out, :tileset_name) == "Outside"
  %i[passages priorities terrain_tags].each do |k|
    from = iv(iv(src, k), :d).byteslice(20..).unpack("s<*")
    tab = iv(out, k); d = iv(tab, :d)
    vals = d.byteslice(20..).unpack("s<*")
    MAP.each { |o, g| vals[o] = from[g] if o < vals.size }
    tab.instance_variable_set(:@d, d.byteslice(0, 20) + vals.pack("s<*"))
  end
  puts "tileset #{i} Outside: ladders #{MAP.keys.sort.join(' ')}"
end
File.binwrite(f, Marshal.dump(ts))
