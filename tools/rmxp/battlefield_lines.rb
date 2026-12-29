# Battlefield lines (Britain, Dec 29): her stadium field drawing with the sand made see-through, so only the
# lines are left (recoloured dark dirt, 143,127,99, picked Dec 29) to lay over sand tiles. Doubled to the game's size (8 x 5 tiles) and added to the end of
# the Outside tileset (rows 793-797). Passable, no priority. Picture: tools/sprites/battlefield_lines_src.png.
require_relative "stubs"
D = "game/Data"; PNG = "game/Graphics/Tilesets/Outside.png"; ROW = 793
system("python3", "-c", <<~PY, exception: true)
  from PIL import Image
  src = Image.open('tools/sprites/battlefield_lines_src.png').convert('RGBA').crop((0, 0, 128, 80))
  px = src.load()
  for y in range(src.height):
      for x in range(src.width):
          px[x, y] = (143, 127, 99, 255) if px[x, y][:3] == (169, 169, 169) else (0, 0, 0, 0)
  lines = src.resize((256, 160), Image.NEAREST)
  ts = Image.open('#{PNG}').convert('RGBA')
  if ts.height < (#{ROW} + 5) * 32:
      big = Image.new('RGBA', (256, (#{ROW} + 5) * 32)); big.paste(ts, (0, 0)); ts = big
  ts.paste(Image.new('RGBA', (256, 160)), (0, #{ROW} * 32)); ts.alpha_composite(lines, (0, #{ROW} * 32))
  ts.save('#{PNG}')
PY
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
n = 384 + (ROW + 5) * 8
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name).to_s == "Outside"
  %i[passages priorities terrain_tags].each do |k|
    t = iv(ts, k); a = t.d[20..].unpack("s<*"); a += [0] * [n - a.size, 0].max
    (0...40).each { |i| a[384 + ROW * 8 + i] = 0 }
    t.d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*")
  end
end
File.binwrite(f, Marshal.dump(tss))
puts "battlefield lines at Outside rows #{ROW}-#{ROW + 4}"
