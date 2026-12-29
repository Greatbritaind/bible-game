# Back-facing couch (Britain, Dec 28) for Herod's box: Interior General rows 202-203, cols 5-7, centred on
# col 6 so a person can sit in the middle of it (the nearest free 3x2 spot to the couches at rows 159-160).
# Passability and priority come from the front couch at rows 159-160, cols 4-5. The first try (rows 155-156,
# cols 6-7) is put back to blank. Picture: tools/sprites/couch_back.png (32x32, doubled here).
require "json"
require_relative "stubs"
D = "game/Data"; PNG = "game/Graphics/Tilesets/Interior General.png"
id = ->(r, c) { 384 + r * 8 + c }
system("python3", "-c", <<~PY, exception: true)
  from PIL import Image
  ts = Image.open('#{PNG}').convert('RGBA')
  src = Image.open('tools/sprites/couch_back.png').convert('RGBA').resize((64, 64), Image.NEAREST)
  blank = ts.crop((7 * 32, 152 * 32, 8 * 32, 153 * 32))
  for r in (155, 156):
      for c in (6, 7): ts.paste(blank, (c * 32, r * 32))
  ts.paste(Image.new('RGBA', (96, 64)), (5 * 32, 202 * 32)); ts.alpha_composite(src, (5 * 32 + 16, 202 * 32))
  ts.save('#{PNG}')
PY
PAIRS = [[[202, 5], [159, 4]], [[202, 6], [159, 4]], [[202, 7], [159, 5]], [[203, 5], [160, 4]], [[203, 6], [160, 4]], [[203, 7], [160, 5]],
         [[155, 6], [152, 7]], [[155, 7], [152, 7]], [[156, 6], [152, 7]], [[156, 7], [152, 7]]]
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
puts "couch back added at Interior General rows 202-203, cols 5-7"
