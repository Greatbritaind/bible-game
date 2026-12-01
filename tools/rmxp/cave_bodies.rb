# Adds the wrapped bodies for the Nain tombs (art/tomb_bodies.png: Britain's 4 bodies, plus 3 recolored sets
# with other skin and linen colors) as 4 new rows at the bottom of the Caves tileset: tiles 2176-2207.
# Each body is 2 tiles wide. They're solid. Safe to run again (re-pastes the art).
# Usage: ruby tools/rmxp/cave_bodies.rb game   (run after cave_shelf.rb)
require_relative "stubs.rb"
G = ARGV[0] or abort "usage: cave_bodies.rb GAME_DIR"
png = File.join(G, "Graphics/Tilesets/Caves.png")
art = File.join(__dir__, "art/tomb_bodies.png")
system("python3", "-c", <<~PY, exception: true)
  from PIL import Image
  t = Image.open('#{png}').convert('RGBA'); s = Image.open('#{art}').convert('RGBA')
  top = 7168
  if t.size[1] < top + 128:
      o = Image.new('RGBA', (t.size[0], top + 128), (0, 0, 0, 0)); o.paste(t.crop((0, 0, t.size[0], min(t.size[1], top))), (0, 0)); t = o
  t.paste(Image.new('RGBA', (256, 128), (0, 0, 0, 0)), (0, top)); t.paste(s, (0, top)); t.save('#{png}')
PY
f = File.join(G, "Data/Tilesets.rxdata"); all = Marshal.load(File.binread(f)); ts = all[6]
%i[passages priorities terrain_tags].each do |k|
  t = iv(ts, k); vals = iv(t, :d)[20..].unpack("s<*")
  vals += Array.new(2208 - vals.size, 0) if vals.size < 2208
  (2176...2208).each { |i| vals[i] = 0x0F } if k == :passages
  t.instance_variable_set(:@d, [1, vals.size, 1, 1, vals.size].pack("l<5") + vals.pack("s<*"))
end
File.binwrite(f, Marshal.dump(all))
puts "Caves tileset: tomb bodies 2176-2207"
