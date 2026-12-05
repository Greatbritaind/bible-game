# Hideout Cave: Britain's item list (Dec 4), placed where the item balls sit on her Mt. Moon
# pictures, matched to her own floors; level 2 gets none (its hidden items stay). Level 3's ladders
# become the four ladder tiles she drew, paired with level 2's ladders down. Re-runnable.
require_relative "stubs"
require_relative "lib"
def ld(id) = Marshal.load(File.binread(format("game/Data/Map%03d.rxdata", id)))
def sv(id, m) = File.binwrite(format("game/Data/Map%03d.rxdata", id), Marshal.dump(m))
TS = Marshal.load(File.binread("game/Data/Tilesets.rxdata"))
def floor?(m, x, y)
  w, h = iv(m, :width), iv(m, :height)
  return false unless x.between?(0, w - 1) && y.between?(0, h - 1)
  pas = iv(iv(TS[iv(m, :tileset_id)], :passages), :d).byteslice(20..).unpack("s<*")
  d = iv(iv(m, :data), :d).byteslice(20..).unpack("s<*")
  t = (0..2).map { |z| d[x + y * w + z * w * h] }
  t[1] != 1993 && t.all? { |q| q == 0 || pas[q] == 0 } && t[2] == 0
end
def spot(m, x, y, taken)
  best = nil
  (0..6).each do |r|
    (-r..r).each { |dy| (-r..r).each { |dx|
      next unless [dx.abs, dy.abs].max == r
      xx, yy = x + dx, y + dy
      next if taken.include?([xx, yy]) || !floor?(m, xx, yy)
      d = dx * dx + dy * dy
      best = [d, xx, yy] if best.nil? || d < best[0]
    } }
    return best[1..] if best
  end
  abort "no floor near #{x},#{y}"
end
def place(id, items)   # items: [[ITEM, x, y], ...] (replaces the floor's item balls)
  m = ld(id); evs = iv(m, :events)
  tmpl = evs.values.find { |e| iv(e, :name).start_with?("Item ") } || iv(ld(120), :events).values.find { |e| iv(e, :name) == "Item POTION" }
  tmpl = deep(tmpl)
  evs.delete_if { |_, e| iv(e, :name).start_with?("Item ") }
  taken = evs.values.map { |e| [iv(e, :x), iv(e, :y)] }
  items.each do |it, x, y|
    xx, yy = spot(m, x, y, taken); taken << [xx, yy]
    e = deep(tmpl); nid = (evs.keys.max || 0) + 1
    setv(e, id: nid, name: "Item #{it}", x: xx, y: yy)
    iv(iv(e, :pages)[0], :list).each { |c| iv(c, :parameters)[1] = "pbItemBall(:#{it})" if iv(c, :code) == 111 }
    evs[nid] = e
    puts "  map #{id}: #{it} at (#{xx},#{yy})#{[xx, yy] == [x, y] ? "" : " (asked #{x},#{y})"}"
  end
  sv(id, m)
end
place(145, [[:MOONSTONE, 6, 3], [:POTION, 6, 24], [:PARALYZEHEAL, 32, 30], [:RARECANDY, 51, 16], [:ESCAPEROPE, 49, 30], [:TM09, 16, 35]])
place(146, [])
place(147, [[:ANTIDOTE, 5, 10], [:ETHER, 21, 15], [:STARPIECE, 24, 6], [:TM46, 35, 5], [:MOONSTONE, 39, 11], [:REVIVE, 30, 26]])

# level 3: the two prizes go where the pair of balls is on her picture
m = ld(147); evs = iv(m, :events)
taken = evs.values.reject { |e| iv(e, :name).start_with?("Prize") }.map { |e| [iv(e, :x), iv(e, :y)] }
evs.values.select { |e| iv(e, :name).start_with?("Prize") }.sort_by { |e| iv(e, :id) }.zip([[14, 6], [15, 6]]).each do |e, (x, y)|
  xx, yy = spot(m, x, y, taken); taken << [xx, yy]; setv(e, x: xx, y: yy); puts "  prize #{iv(e, :name)} at (#{xx},#{yy})"
end
# level 3 ladders: her four ladder tiles, paired with level 2's ladders down (by where they lead)
PAIRS = { 1 => [7, 9], 2 => [31, 11], 3 => [19, 30], 4 => [26, 20] }   # level 2 "Ladder down N" -> level 3 spot
evs.delete_if { |_, e| iv(e, :name).start_with?("Ladder up") || iv(e, :name) == "Way out" }
up_t = iv(ld(146), :events).values.find { |e| iv(e, :name) == "Ladder up 1" }
m2 = ld(146)
PAIRS.each do |n, (x, y)|
  dn = iv(m2, :events).values.find { |e| iv(e, :name) == "Ladder down #{n}" }
  e = deep(up_t); nid = evs.keys.max + 1
  setv(e, id: nid, name: "Ladder up #{n}", x: x, y: y)
  iv(iv(e, :pages)[0], :list).each { |c| iv(c, :parameters).replace([0, 146, iv(dn, :x), iv(dn, :y) + 1, 2, 1]) if iv(c, :code) == 201 }
  evs[nid] = e
  iv(iv(dn, :pages)[0], :list).each { |c| iv(c, :parameters).replace([0, 147, x, y + 1, 2, 1]) if iv(c, :code) == 201 }
  puts "  level 2 ladder down #{n} (#{iv(dn, :x)},#{iv(dn, :y)}) <-> level 3 (#{x},#{y})"
end
# level 2's fifth ladder (the lone room's second one) has no partner on her level 3 yet
d5 = iv(m2, :events).values.find { |e| iv(e, :name) == "Ladder down 5" }
setv(iv(d5, :pages)[0], list: [cmd(101, 0, ["(This ladder doesn't go anywhere yet.)"]), cmd(0, 0, [])]) if d5
sv(146, m2); sv(147, m)
s = Marshal.load(File.binread("game/Data/System.rxdata"))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite("game/Data/System.rxdata", Marshal.dump(s))
