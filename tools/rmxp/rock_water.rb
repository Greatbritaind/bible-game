# ruby tools/rmxp/rock_water.rb MAPID...  Put Sea deep on layer 1 under every Water rock (and lift
# a rock off layer 1), then reshape Sea deep so it joins up - what the map editor does when painting.
require_relative "stubs"
AUTO_PAT = [[27,28,33,34],[5,28,33,34],[27,6,33,34],[5,6,33,34],[27,28,33,12],[5,28,33,12],[27,6,33,12],[5,6,33,12],[27,28,11,34],[5,28,11,34],[27,6,11,34],[5,6,11,34],[27,28,11,12],[5,28,11,12],[27,6,11,12],[5,6,11,12],[25,26,31,32],[25,6,31,32],[25,26,31,12],[25,6,31,12],[15,16,21,22],[15,16,21,12],[15,16,11,22],[15,16,11,12],[29,30,35,36],[29,30,11,36],[5,30,35,36],[5,30,11,36],[39,40,45,46],[5,40,45,46],[39,6,45,46],[5,6,45,46],[25,30,31,36],[15,16,45,46],[13,14,19,20],[13,14,19,12],[17,18,23,24],[17,18,11,24],[41,42,47,48],[5,42,47,48],[37,38,43,44],[37,6,43,44],[13,18,19,24],[13,14,43,44],[37,42,43,48],[17,18,47,48],[13,18,43,48],[13,18,43,48]]
def piece_class(n)
  r, c = (n - 1) / 6, (n - 1) % 6
  return c >= 4 ? "i" : "x" if r < 2
  tx, ty, qx, qy = c / 2, (r - 2) / 2, c % 2, r % 2
  v = qy == 0 ? ty == 0 : ty == 2; h = qx == 0 ? tx == 0 : tx == 2
  v && h ? "o" : v ? "v" : h ? "h" : "n"
end
LOOKUP = {}
AUTO_PAT.each_with_index { |q, i| LOOKUP[q.map { |n| piece_class(n) }.join] ||= i }
def shape(&same)
  u, d, l, r = same[0, -1], same[0, 1], same[-1, 0], same[1, 0]
  q = ->(a, b, diag) { a && b ? (diag ? "n" : "i") : !a && b ? "v" : a && !b ? "h" : "o" }
  LOOKUP[q[u, l, same[-1, -1]] + q[u, r, same[1, -1]] + q[d, l, same[-1, 1]] + q[d, r, same[1, 1]]] || 0
end
tsets = Marshal.load(File.binread("game/Data/Tilesets.rxdata"))
ARGV.map(&:to_i).each do |id|
  f = "game/Data/Map%03d.rxdata" % id
  m = Marshal.load(File.binread(f)); tab = iv(m, :data); raw = iv(tab, :d)
  w, h = raw.unpack("l<5")[1, 2]; d = raw.byteslice(20..).unpack("s<*")
  names = iv(tsets[iv(m, :tileset_id)], :autotile_names)
  rock = names.index("Water rock") + 1; deep = names.index("Sea deep") + 1
  kind = ->(v) { v >= 48 && v < 384 ? v / 48 : nil }
  n = 0
  h.times { |y| w.times { |x|
    [0, 1, 2].each { |z| next unless kind[d[z * w * h + y * w + x]] == rock
      if z == 0 then d[w * h + y * w + x] = rock * 48 end
      d[y * w + x] = deep * 48; n += 1 } } }
  h.times { |y| w.times { |x|
    next unless kind[d[y * w + x]] == deep
    d[y * w + x] = deep * 48 + shape { |dx, dy| nx, ny = x + dx, y + dy; nx < 0 || ny < 0 || nx >= w || ny >= h || kind[d[ny * w + nx]] == deep } } }
  tab.instance_variable_set(:@d, raw.byteslice(0, 20) + d.pack("s<*"))
  File.binwrite(f, Marshal.dump(m)); puts "map #{id}: Sea deep under #{n} rocks"
end
