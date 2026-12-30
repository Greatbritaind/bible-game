# Tiberias house furniture (Britain's ChatGPT sheet, cut to 16x16 by tools/sprites/furniture/cut.py, Dec 29)
# goes into Interior General at rows 628-635. Furniture is solid; the rug, flat mat and mosaic are floor
# (walk on them). Re-runnable: rewrites those rows.
require_relative "stubs"
D = "game/Data"; PNG = "game/Graphics/Tilesets/Interior General.png"; ROW0 = 628
SHEET = "tools/sprites/furniture/furniture16.png"
FLOOR = [[0, 4, 3, 2], [0, 6, 2, 1], [7, 3, 1, 1]]   # (col,row,w,h) in the sheet: rug, flat mat, mosaic
WALK = [5430, 5454, 5455]   # Britain made these walkable in the editor (Dec 29): bed tile, rolled mat, tools
# image: double the 16px sheet and paste it at ROW0
system("python3", "-c", <<~PY, exception: true)
  from PIL import Image
  t = Image.open("#{PNG}").convert("RGBA"); s = Image.open("#{SHEET}").convert("RGBA")
  s = s.resize((s.width * 2, s.height * 2), Image.NEAREST)
  rows = #{ROW0} + s.height // 32
  if t.height < rows * 32:
      n = Image.new("RGBA", (256, rows * 32)); n.paste(t, (0, 0)); t = n
  t.paste(Image.new("RGBA", (256, s.height)), (0, #{ROW0} * 32)); t.alpha_composite(s, (0, #{ROW0} * 32))
  t.save("#{PNG}")
  a = s.split()[3].load()
  used = [[any(a[x, y] for x in range(c * 32, c * 32 + 32) for y in range(r * 32, r * 32 + 32)) for c in range(8)] for r in range(s.height // 32)]
  open("/tmp/furn_used.txt", "w").write("\\n".join("".join("1" if u else "0" for u in row) for row in used))
PY
used = File.read("/tmp/furn_used.txt").split("\n").map { |r| r.chars.map { |c| c == "1" } }
floor = FLOOR.flat_map { |c, r, w, h| (0...w).flat_map { |dx| (0...h).map { |dy| [c + dx, r + dy] } } }
tf = File.join(D, "Tilesets.rxdata"); all = Marshal.load(File.binread(tf)); ts = all[3]
n = 384 + (ROW0 + used.size) * 8
%i[passages priorities terrain_tags].each do |k|
  t = iv(ts, k); a = t.d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n
  used.each_with_index do |row, r|
    row.each_with_index do |u, c|
      id = 384 + (ROW0 + r) * 8 + c
      a[id] = k == :passages ? (u && !floor.include?([c, r]) && !WALK.include?(id) ? 0x0F : 0) : 0
    end
  end
  t.d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*")
end
File.binwrite(tf, Marshal.dump(all))
puts "furniture in Interior General rows #{ROW0}-#{ROW0 + used.size - 1}"
