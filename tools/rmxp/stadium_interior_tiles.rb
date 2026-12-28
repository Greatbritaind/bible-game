# Stadium inside (Britain, Dec 27): her stone wall set (Interior General rows 263-271, cols 3-5,
# including the tops above the door)
# recoloured to the outside stadium's tans and browns, a plain wall-top tile (no black line), and the
# white grid floor set with its shadow tiles (rows 25-29) recoloured slate blue. Added as new tiles at
# the end of Interior General, so the Cana and Nain synagogues and the Bet Midrash keep their walls;
# the Stadium Inside map (182) is repainted with the new tiles. Settings copied from the originals.
#   rows 604-612: cols 0-2 stadium walls (same layout as rows 263-271), col 3 row 604 plain wall top
#   rows 613-617: slate floor (same layout as rows 25-29)
# (First version, Dec 27: walls 266-271 at rows 604-609 and floor at 610-614; maps using those are moved.)
# Re-runnable.
require "open3"
require "json"
require_relative "stubs"
D = "game/Data"; PNG = "game/Graphics/Tilesets/Interior General.png"; MAP = 182
W0 = 604; F0 = 613; TOP = [604, 3]
WALL = (263..271).flat_map { |r| (3..5).map { |c| [[r, c], [W0 + r - 263, c - 3]] } }
FLOOR = (25..29).flat_map { |r| (0..7).map { |c| [[r, c], [F0 + r - 25, c]] } }.reject { |(r, c), _| r == 29 && c > 2 }
OLDV = (266..271).flat_map { |r| (3..5).map { |c| [[604 + r - 266, c - 3], [W0 + r - 263, c - 3]] } } +
       FLOOR.map { |(r, c), d| [[610 + r - 25, c], d] }
py = <<~PY
  from PIL import Image
  im = Image.open('#{PNG}').convert('RGBA')
  rows = #{F0 + 5}
  if im.height < rows * 32:
      big = Image.new('RGBA', (256, rows * 32)); big.paste(im, (0, 0)); im = big
  RAMP = [(65,47,39),(103,76,61),(129,97,74),(144,108,83),(165,126,97),(208,174,140),(225,201,168),(247,220,184)]
  lum = lambda c: 0.299*c[0] + 0.587*c[1] + 0.114*c[2]
  RL = [lum(c) for c in RAMP]
  def ramp_at(L):
      if L <= RL[0]: return RAMP[0]
      for i in range(len(RAMP)-1):
          if RL[i] <= L <= RL[i+1]:
              t = (L-RL[i])/(RL[i+1]-RL[i]); return tuple(round(RAMP[i][k]+(RAMP[i+1][k]-RAMP[i][k])*t) for k in range(3))
      return RAMP[-1]
  LO, HI, DLO, DHI = lum((123,107,84)), lum((188,169,137)), lum((129,97,74)), lum((225,201,168))
  def wallcol(c):
      if lum(c) < 60: return (45,32,26)
      return ramp_at(DLO + (lum(c)-LO)*(DHI-DLO)/(HI-LO))
  SLATE = {(232,232,240):(136,150,160),(200,200,208):(110,123,134),(160,160,168):(84,95,106)}
  def copy(src, dst, f):
      t = im.crop((src[1]*32, src[0]*32, src[1]*32+32, src[0]*32+32)); px = t.load()
      for y in range(32):
          for x in range(32):
              p = px[x, y]
              if p[3]: px[x, y] = tuple(f(p[:3])) + (p[3],)
      im.paste(t, (dst[1]*32, dst[0]*32))
  import json
  im.paste(Image.new('RGBA', (256, (rows - 604) * 32)), (0, 604 * 32))
  for s, d in json.loads('#{WALL.to_json}'): copy(s, d, wallcol)
  for s, d in json.loads('#{FLOOR.to_json}'): copy(s, d, lambda c: SLATE.get(tuple(c), tuple(c)))
  im.paste(Image.new('RGBA', (32, 32), wallcol((172,152,123)) + (255,)), (#{TOP[1]}*32, #{TOP[0]}*32))
  im.save('#{PNG}')
PY
_, st = Open3.capture2("python3", "-c", py); raise "python failed" unless st.success?
id = ->(r, c) { 384 + r * 8 + c }
MAPS = WALL.map { |s, d| [id.(*s), id.(*d)] } + FLOOR.map { |s, d| [id.(*s), id.(*d)] }
MOVED = OLDV.map { |s, d| [id.(*s), id.(*d)] }
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name).to_s.casecmp("Interior general").zero?
  n = 384 + (F0 + 5) * 8
  %i[passages priorities terrain_tags].each do |k|
    t = iv(ts, k); a = t.d[20..].unpack("s<*")[0, 384 + 604 * 8]; a += [0] * (n - a.size)
    MAPS.each { |s, d| a[d] = a[s] }
    a[id.(*TOP)] = a[id.(268, 3)]
    t.d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*")
  end
end
File.binwrite(f, Marshal.dump(tss))
mf = File.join(D, format("Map%03d.rxdata", MAP)); m = Marshal.load(File.binread(mf))
dt = iv(m, :data); a = dt.d[20..].unpack("s<*"); n = 0
moved = MOVED.to_h; a.map! { |t| moved[t] ? (n += 1; moved[t]) : t } unless a.any? { |t| t >= id.(613, 0) }
h = MAPS.to_h
a.map! { |t| h[t] ? (n += 1; h[t]) : t }
dt.d = dt.d[0, 20] + a.pack("s<*"); File.binwrite(mf, Marshal.dump(m))
puts "stadium tiles added; #{n} tiles repainted on map #{MAP}"
