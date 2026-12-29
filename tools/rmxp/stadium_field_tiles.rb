# Stadium battlefield (Britain, Dec 29): her drawing of the field (12 x 9 tiles at 16px) doubled and added
# to the end of Gyms interior: columns 0-7 at rows 602-610, columns 8-11 at rows 611-619 (cols 0-3), and a
# blank solid tile at row 611 col 4 for the space around it. Map 187 "Stadium Field" switches to Gyms interior
# and is painted with the field at x4-15, y3-11. Walls and see-through corners block; sand and grass walk.
require "json"
require_relative "stubs"
D = "game/Data"; PNG = "game/Graphics/Tilesets/Gyms interior.png"; SRC = "tools/sprites/stadium_field_src.png"
R1 = 602; R2 = 611; MAP = 187; X0 = 4; Y0 = 3
kinds = JSON.parse(`python3 - <<'PY'
from PIL import Image; import numpy as np, json
src = Image.open('#{SRC}').convert('RGBA').resize((384, 288), Image.NEAREST); a = np.array(src)
ts = Image.open('#{PNG}').convert('RGBA')
need = (#{R2} + 9) * 32
if ts.height < need:
    big = Image.new('RGBA', (256, need)); big.paste(ts, (0, 0)); ts = big
ts.paste(Image.new('RGBA', (256, (#{R2} + 9 - #{R1}) * 32)), (0, #{R1} * 32))
ts.paste(src.crop((0, 0, 256, 288)), (0, #{R1} * 32)); ts.paste(src.crop((256, 0, 384, 288)), (0, #{R2} * 32))
ts.save('#{PNG}')
kinds = []
for r in range(9):
    row = []
    for c in range(12):
        t = a[r*32:(r+1)*32, c*32:(c+1)*32]; vis = t[:, :, 3] > 0
        if vis.mean() < 0.5 or r < 2: row.append('solid'); continue
        m = t[:, :, :3][vis].mean(0)
        row.append('walk' if (m[1] > m[0] + 5 or m[0] > 150) else 'solid')
    kinds.append(row)
print(json.dumps(kinds))
PY`)
tid = ->(r, c) { c < 8 ? 384 + (R1 + r) * 8 + c : 384 + (R2 + r) * 8 + (c - 8) }
BLANK = 384 + R2 * 8 + 4
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f)); ts = tss[14]
n = 384 + (R2 + 9) * 8
%i[passages priorities terrain_tags].each do |k|
  t = iv(ts, k); a = t.d[20..].unpack("s<*"); a += [0] * [n - a.size, 0].max
  (384 + R1 * 8...n).each { |i| a[i] = 0 }
  if k == :passages
    9.times { |r| 12.times { |c| a[tid.(r, c)] = kinds[r][c] == "solid" ? 15 : 0 } }
    a[BLANK] = 15
  end
  t.d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*")
end
File.binwrite(f, Marshal.dump(tss))
exit puts("tiles rebuilt; map #{MAP} left alone (it has Britain's edits; PAINT=1 repaints it)") unless ENV["PAINT"]
mf = format("#{D}/Map%03d.rxdata", MAP); m = Marshal.load(File.binread(mf))
dt = iv(m, :data); _, w, h, z = dt.d[0, 20].unpack("l<5"); arr = Array.new(w * h * z, 0)
h.times { |y| w.times { |x| arr[x + y * w] = BLANK } }
9.times { |r| 12.times { |c| arr[(X0 + c) + (Y0 + r) * w] = tid.(r, c) } }
dt.d = dt.d[0, 20] + arr.pack("s<*"); m.instance_variable_set(:@tileset_id, 14)
File.binwrite(mf, Marshal.dump(m))
puts "field in Gyms interior rows #{R1}-#{R2 + 8}; map #{MAP} now uses it"; puts kinds.map(&:join).join("\n").tr("solidwak", "#.....").gsub(/#+/) { |s| "#" * (s.size / 5) }.gsub(/\.+/) { |s| "." * (s.size / 4) }
