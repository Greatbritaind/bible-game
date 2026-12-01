# Adds Britain's tomb shelf (2 tiles, tools/rmxp/art/tomb_shelf.png) as a new bottom row of the Caves tileset.
# The shelf tiles are solid. Safe to run again: re-pastes the art over the row if it's already there.
# Usage: ruby tools/rmxp/cave_shelf.rb game
require_relative "stubs.rb"
G = ARGV[0] or abort "usage: cave_shelf.rb GAME_DIR"
png = File.join(G, "Graphics/Tilesets/Caves.png")
h = `python3 -c "from PIL import Image; print(Image.open('#{png}').size[1])"`.to_i
if h == 7136
  system("python3", "-c", <<~PY, exception: true)
    from PIL import Image
    t = Image.open('#{png}').convert('RGBA'); s = Image.open('#{File.join(__dir__, "art/tomb_shelf.png")}').convert('RGBA')
    o = Image.new('RGBA', (t.size[0], t.size[1] + 32), (0, 0, 0, 0)); o.paste(t, (0, 0)); o.paste(s, (0, t.size[1]))
    o.save('#{png}')
  PY
else
  system("python3", "-c", <<~PY, exception: true)
    from PIL import Image
    t = Image.open('#{png}').convert('RGBA'); s = Image.open('#{File.join(__dir__, "art/tomb_shelf.png")}').convert('RGBA')
    t.paste(Image.new('RGBA', (64, 32), (0, 0, 0, 0)), (0, 7136)); t.paste(s, (0, 7136)); t.save('#{png}')
  PY
end
f = File.join(G, "Data/Tilesets.rxdata"); all = Marshal.load(File.binread(f)); ts = all[6]
%i[passages priorities terrain_tags].each do |k|
  t = iv(ts, k); vals = iv(t, :d)[20..].unpack("s<*")
  next if vals.size >= 2176
  add = Array.new(2176 - vals.size, 0)
  add[0] = add[1] = 0x0F if k == :passages   # the two shelf tiles (2168, 2169) are solid
  vals += add
  t.instance_variable_set(:@d, [1, vals.size, 1, 1, vals.size].pack("l<5") + vals.pack("s<*"))
end
File.binwrite(f, Marshal.dump(all))
# Britain's three shelf-building tiles (art/tomb_shelf_parts.png) go next to the shelf on the same row: 2170-2172, solid.
system("python3", "-c", <<~PY, exception: true)
  from PIL import Image
  t = Image.open('#{png}').convert('RGBA'); s = Image.open('#{File.join(__dir__, "art/tomb_shelf_parts.png")}').convert('RGBA')
  t.paste(Image.new('RGBA', (96, 32), (0, 0, 0, 0)), (64, 7136)); t.paste(s, (64, 7136)); t.save('#{png}')
PY
all = Marshal.load(File.binread(f)); pt = iv(all[6], :passages); v = iv(pt, :d)[20..].unpack("s<*")
[2170, 2171, 2172].each { |i| v[i] = 0x0F }
pt.instance_variable_set(:@d, [1, v.size, 1, 1, v.size].pack("l<5") + v.pack("s<*"))
File.binwrite(f, Marshal.dump(all))
puts "Caves tileset: shelf tiles 2168, 2169; shelf parts 2170-2172"
