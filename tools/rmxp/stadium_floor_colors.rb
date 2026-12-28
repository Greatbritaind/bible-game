# Stadium floor colours (Britain, Dec 28): floor 1 keeps the slate set (Interior General rows 613-617);
# floor 2 gets a warm sandstone copy (rows 618-622), floor 3 a terracotta copy (rows 623-627).
# Every slate tile on floors 2 and 3 is swapped for the tile in the same place of its new set.
# Only floor tiles change: everything else on the maps (her edits) is left alone. Re-runnable.
require "json"
require_relative "stubs"
D = "game/Data"; PNG = "game/Graphics/Tilesets/Interior General.png"
SLATE = [[136, 150, 160], [110, 123, 134], [84, 95, 106]]
SETS = { 618 => [[226, 204, 164], [198, 174, 134], [160, 136, 100]],   # sandstone (floor 2)
         623 => [[188, 112, 82], [158, 90, 66], [122, 66, 50]] }        # terracotta (floor 3)
MAPS = { 184 => 618, 185 => 623 }
id = ->(r, c) { 384 + r * 8 + c }
system("python3", "-c", <<~PY, exception: true)
  from PIL import Image
  im = Image.open('#{PNG}').convert('RGBA')
  sets = #{SETS.to_json}; slate = [tuple(c) for c in #{SLATE.to_json}]
  rows = max(int(k) for k in sets) + 5
  if im.height < rows * 32:
      big = Image.new('RGBA', (256, rows * 32)); big.paste(im, (0, 0)); im = big
  src = im.crop((0, 613 * 32, 256, 618 * 32))
  for row, cols in sets.items():
      m = {s + (255,): tuple(c) + (255,) for s, c in zip(slate, cols)}
      out = src.copy(); px = out.load()
      for y in range(out.height):
          for x in range(out.width):
              if px[x, y] in m: px[x, y] = m[px[x, y]]
      im.paste(Image.new('RGBA', (256, 160)), (0, int(row) * 32)); im.paste(out, (0, int(row) * 32))
  im.save('#{PNG}')
PY
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name).to_s.casecmp("Interior general").zero?
  n = id.(628, 0)
  %i[passages priorities terrain_tags].each do |k|
    t = iv(ts, k); a = t.d[20..].unpack("s<*")[0, id.(618, 0)]; a += [0] * (n - a.size)
    SETS.each_key { |row| (0...40).each { |i| a[id.(row, 0) + i] = a[id.(613, 0) + i] } }
    t.d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*")
  end
end
File.binwrite(f, Marshal.dump(tss))
MAPS.each do |mid, row|
  mf = File.join(D, format("Map%03d.rxdata", mid)); m = Marshal.load(File.binread(mf))
  dt = iv(m, :data); a = dt.d[20..].unpack("s<*"); n = 0
  lo = id.(613, 0); hi = lo + 39; shift = id.(row, 0) - lo
  a.map! { |t| t.between?(lo, hi) ? (n += 1; t + shift) : t }
  dt.d = dt.d[0, 20] + a.pack("s<*"); File.binwrite(mf, Marshal.dump(m))
  puts "map #{mid}: #{n} floor tiles recoloured"
end
