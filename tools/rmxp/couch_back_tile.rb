# Back-facing couch (Britain, Dec 28) for Herod's box: Interior General rows 155-156, cols 6-7 (blank slots
# next to the couches). Drawn from the front couch at rows 159-160, cols 4-5, which also gives the new
# tiles their passability and priority. Picture: tools/sprites/couch_back.png (32x32, doubled here).
require "json"
require_relative "stubs"
D = "game/Data"; PNG = "game/Graphics/Tilesets/Interior General.png"
id = ->(r, c) { 384 + r * 8 + c }
system("python3", "-c", <<~PY, exception: true)
  from PIL import Image
  ts = Image.open('#{PNG}').convert('RGBA')
  src = Image.open('tools/sprites/couch_back.png').convert('RGBA').resize((64, 64), Image.NEAREST)
  ts.paste(Image.new('RGBA', (64, 64)), (6 * 32, 155 * 32)); ts.alpha_composite(src, (6 * 32, 155 * 32))
  ts.save('#{PNG}')
PY
PAIRS = [[[155, 6], [159, 4]], [[155, 7], [159, 5]], [[156, 6], [160, 4]], [[156, 7], [160, 5]]]
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name).to_s.casecmp("Interior general").zero?
  %i[passages priorities terrain_tags].each do |k|
    t = iv(ts, k); a = t.d[20..].unpack("s<*")
    PAIRS.each { |(dr, dc), (sr, sc)| a[id.(dr, dc)] = a[id.(sr, sc)] }
    t.d = t.d[0, 20] + a.pack("s<*")
  end
end
File.binwrite(f, Marshal.dump(tss))
puts "couch back added at Interior General rows 155-156, cols 6-7"
