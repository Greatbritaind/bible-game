# Door-opening animation for doors that had none (Britain, Dec 27).
# - Tiberias Roman doors: "doors11", a copy of doors10 whose wooden door (column 3, pattern 2) is the
#   same art as the Roman door tile; only the lintel is recoloured to the Roman tans.
# - Magdala and Nain wooden doors: doors10 pattern 2, like Nazareth's.
# Open doorways (synagogues, the storeroom arch) have no door to open and are left alone. Re-runnable.
require "open3"
require_relative "stubs"
D = "game/Data"
py = <<~PY
  from PIL import Image
  im = Image.open('game/Graphics/Characters/doors10.png').convert('RGBA'); px = im.load()
  rep = {(41, 20, 1): (103, 76, 61), (146, 114, 91): (212, 176, 141)}
  for y in range(im.height):
      for x in range(im.width):
          p = px[x, y]
          if p[3] and p[:3] in rep and 64 <= x < 96: px[x, y] = rep[p[:3]] + (p[3],)
  im.save('game/Graphics/Characters/doors11.png')
PY
_, st = Open3.capture2("python3", "-c", py); raise "python failed" unless st.success?
ROMAN = [5913, 5917, 5946]; WOOD = [5228, 5265, 5310, 5394, 5474, 5492]
n = 0
[172, 156, 126].each do |mid|
  f = File.join(D, format("Map%03d.rxdata", mid)); m = Marshal.load(File.binread(f))
  s = iv(m, :data).d; _, w, h = s[0, 12].unpack("l<3"); a = s[20..].unpack("s<*")
  iv(m, :events).each_value do |e|
    pg0 = iv(e, :pages)[0]; l = iv(pg0, :list)
    next unless l.any? { |c| iv(c, :code) == 201 } && l.any? { |c| iv(c, :code) == 209 }
    x, y = iv(e, :x), iv(e, :y); t = [2, 1, 0].map { |q| a[q * w * h + y * w + x] }.find { |v| v > 0 }
    gfx = ROMAN.include?(t) ? "doors11" : WOOD.include?(t) ? "doors10" : nil
    next unless gfx
    iv(e, :pages).each do |pg|
      g = iv(pg, :graphic); g.instance_variable_set(:@character_name, gfx); g.instance_variable_set(:@pattern, 2); g.instance_variable_set(:@direction, 2)
      pg.instance_variable_set(:@walk_anime, true)
    end
    n += 1
  end
  File.binwrite(f, Marshal.dump(m))
end
puts "door animations: #{n} doors"
