# encoding: utf-8
# Escape to Egypt (src/egypt.ts): Bethlehem at night (map 168) and the family's house (map 169).
# Matthew 2:13-15: an angel tells Joseph in a dream to take the child and his mother and go to Egypt,
# and they leave by night. The class does jobs to get the family ready (review questions), meets
# in the house, then walks the family out the south road without Herod's soldiers seeing them.
#
# My own town (Britain, Dec 15: "use my maps as inspiration... I want the tan houses"): Cana's tan
# houses, well and market tents, sand streets, a log-fence jail yard, a donkey pen, trees all around
# and the road out at the bottom.
# Events the game looks for by name (src/ruby/multiplayer.rb, "Escape to Egypt"):
#   "Start" (lobby), "House door N" (every door: a hiding place; 0-6 can be the family's) +
#   "Escape start N", "Hide: hay N" (hay piles), "Jail" (inside the jail yard),
#   "Jail out", "Jail door" (RTJMP.egypt_jail), "Family door" (RTJMP.egypt_door),
#   "Task: <job>" (RTJMP.egypt_task), "Torch N" (N tiles of light),
#   "Soldier N|x,y x,y ..." (Herod's soldiers: the patrol path, a loop through those corners)
#   map 169: "House in", "House exit" (RTJMP.egypt_out), Joseph, Mary, the donkey.
# Re-runnable: rebuilds both maps (tiles and events).
require_relative 'stubs'
require_relative 'lib'
module GameData; class MapMetadata; end; end

TOWN = 168
HOUSE = 169
PARENT = 153   # (Game Maps)
W, H = 46, 40
CANA = load_map(86)
TEMPLATE = load_map(137)
SAND = 336        # the sand street (autotile)
GOODS = 1349      # a box of goods
FENCE = { tl: 1701, tr: 1702, l: 1708, r: 1707, bl: 1709, br: 1710, h: 1717, vtop: 1700, vend: 1716 }

def table(w, h)
  t = Table.new
  t.d = [3, w, h, 3, w * h * 3].pack("l<5") + ([0] * (w * h * 3)).pack("s<*")
  t
end
def cells_of(m) = iv(iv(m, :data), :d).byteslice(20..).unpack("s<*")

class Grid
  attr_reader :w, :h, :c
  def initialize(w, h) = (@w, @h, @c = w, h, Array.new(w * h * 3, 0))
  def [](x, y, z) = (x.between?(0, @w - 1) && y.between?(0, @h - 1) ? @c[x + y * @w + z * @w * @h] : nil)
  def []=(x, y, z, v)
    @c[x + y * @w + z * @w * @h] = v if x.between?(0, @w - 1) && y.between?(0, @h - 1)
  end
  def rect(x1, y1, x2, y2, z, v) = (y1..y2).each { |y| (x1..x2).each { |x| self[x, y, z] = v } }
end

# ---------------------------------------------------------------- autotiles (from fish_maps.rb)
AUTO_PAT = [[27,28,33,34],[5,28,33,34],[27,6,33,34],[5,6,33,34],[27,28,33,12],[5,28,33,12],[27,6,33,12],[5,6,33,12],[27,28,11,34],[5,28,11,34],[27,6,11,34],[5,6,11,34],[27,28,11,12],[5,28,11,12],[27,6,11,12],[5,6,11,12],[25,26,31,32],[25,6,31,32],[25,26,31,12],[25,6,31,12],[15,16,21,22],[15,16,21,12],[15,16,11,22],[15,16,11,12],[29,30,35,36],[29,30,11,36],[5,30,35,36],[5,30,11,36],[39,40,45,46],[5,40,45,46],[39,6,45,46],[5,6,45,46],[25,30,31,36],[15,16,45,46],[13,14,19,20],[13,14,19,12],[17,18,23,24],[17,18,11,24],[41,42,47,48],[5,42,47,48],[37,38,43,44],[37,6,43,44],[13,18,19,24],[13,14,43,44],[37,42,43,48],[17,18,47,48],[13,18,43,48],[13,18,43,48]]
def piece_class(n)
  r, c = (n - 1) / 6, (n - 1) % 6
  return c >= 4 ? "i" : "x" if r < 2
  tx, ty, qx, qy = c / 2, (r - 2) / 2, c % 2, r % 2
  v = qy == 0 ? ty == 0 : ty == 2
  h = qx == 0 ? tx == 0 : tx == 2
  v && h ? "o" : v ? "v" : h ? "h" : "n"
end
AUTO_LOOKUP = {}
AUTO_PAT.each_with_index { |q, i| k = q.map { |n| piece_class(n) }.join; AUTO_LOOKUP[k] ||= i }
def auto_shape(same)
  u, d, l, r = same.(0, -1), same.(0, 1), same.(-1, 0), same.(1, 0)
  q = ->(a, b, diag) { a && b ? (diag ? "n" : "i") : !a && b ? "v" : a && !b ? "h" : "o" }
  key = q.(u, l, same.(-1, -1)) + q.(u, r, same.(1, -1)) + q.(d, l, same.(-1, 1)) + q.(d, r, same.(1, 1))
  AUTO_LOOKUP[key] || 0
end
def fix_autos(g, z)
  auto = ->(id) { id && id >= 48 && id < 384 }
  shapes = {}
  g.h.times do |y|
    g.w.times do |x|
      id = g[x, y, z]
      next unless auto.(id)
      kind = id / 48
      same = ->(dx, dy) { n = g[x + dx, y + dy, z]; n.nil? || (auto.(n) && n / 48 == kind) }
      shapes[[x, y]] = kind * 48 + auto_shape(same)
    end
  end
  shapes.each { |(x, y), v| g[x, y, z] = v }
end

# ---------------------------------------------------------------- pieces
def forest(g, x1, y1, x2, y2)
  (y1..y2).each do |y|
    (x1..x2).each do |x|
      bottom = y == y2
      g[x, y, 1] = if (y - y1).even? then 800 + (x % 2) + 8
                   elsif bottom then 820 + (x % 2)
                   else 800 + (x % 2)
                   end
      g[x, y, 2] = 0
    end
  end
end
# a piece of Cana (layers 1 and 2): its tan houses, the well, the market tents
CC = cells_of(CANA)
CW, CH = iv(CANA, :width), iv(CANA, :height)
STAMPS = {
  house_a: [40, 33, 3, 4],   # a small house with a door (local 1,3)
  house_b: [37, 33, 3, 4],   # a small house, windows only
  twin:    [27, 22, 6, 4],   # two houses side by side (door local 1,3)
  big:     [45, 24, 7, 5],   # the L-shaped house (door local 2,3)
  well:    [17, 23, 3, 4],
  tent:    [14, 20, 3, 3],
}
def stamp(g, kind, x, y)
  sx, sy, w, h = STAMPS[kind]
  h.times { |dy| w.times { |dx| [1, 2].each { |z| v = CC[(sx + dx) + (sy + dy) * CW + z * CW * CH]; g[x + dx, y + dy, z] = v if v != 0 || z == 2 } } }
end
# a log fence around x1..x2, y1..y2 (gap: [x] tiles left open on the bottom side)
def fence(g, x1, y1, x2, y2, gap = [])
  g[x1, y1, 1] = FENCE[:tl]
  g[x2, y1, 1] = FENCE[:tr]
  g[x1, y2, 1] = FENCE[:bl]
  g[x2, y2, 1] = FENCE[:br]
  ((x1 + 1)..(x2 - 1)).each { |x| g[x, y1, 1] = FENCE[:h]; g[x, y2, 1] = gap.include?(x) ? 0 : FENCE[:h] }
  ((y1 + 1)..(y2 - 1)).each { |y| g[x1, y, 1] = FENCE[:l]; g[x2, y, 1] = FENCE[:r] }
end
def grass(x, y) = [385, 386, 387, 388][(x + (y % 2) * 2) % 4]

# ---------------------------------------------------------------- the town
g = Grid.new(W, H)
H.times { |y| W.times { |x| g[x, y, 0] = grass(x, y) } }
# streets (sand)
sand = ->(x1, y1, x2, y2) { g.rect(x1, y1, x2, y2, 0, SAND) }
sand.(4, 10, 41, 11)      # top street
sand.(4, 19, 41, 21)      # the main street
sand.(4, 29, 41, 30)      # the bottom street
sand.(21, 4, 24, H - 1)   # the middle street, out the south gate (the road to Egypt)
sand.(13, 10, 14, 30)     # the west lane
sand.(7, 8, 7, 9)         # the family's door to the top street
# the trees all around (the road goes out at the bottom)
forest(g, 0, 0, W - 1, 3)
forest(g, 0, 4, 3, H - 1)
forest(g, W - 4, 4, W - 1, H - 1)
forest(g, 4, H - 4, 20, H - 1)
forest(g, 25, H - 4, W - 5, H - 1)

ev = {}   # name => [x, y, sprite, opts]
# top block
stamp(g, :big, 5, 4)            # the family's house (door 7,7)
stamp(g, :house_a, 15, 6)       # (door 16,9)
stamp(g, :house_b, 18, 6)
stamp(g, :tent, 27, 6)
stamp(g, :tent, 31, 6)
stamp(g, :twin, 35, 6)
sand.(16, 9, 16, 9)
# the middle block: houses, the well, the jail yard
stamp(g, :house_a, 5, 14)
stamp(g, :house_b, 8, 14)
stamp(g, :well, 16, 13)
fence(g, 27, 12, 37, 18, [32])
# under the jail gate
sand.(32, 18, 32, 18)
# the bottom-middle block: houses, the donkey pen, the twin and a big house
stamp(g, :house_a, 5, 23)
stamp(g, :house_b, 9, 23)
fence(g, 16, 23, 20, 27)
stamp(g, :twin, 26, 23)
stamp(g, :big, 34, 22)
# the last block, by the south road
stamp(g, :house_a, 6, 31)
stamp(g, :house_b, 9, 31)
stamp(g, :tent, 16, 31)
stamp(g, :twin, 27, 31)
stamp(g, :house_a, 35, 31)
g[29, 27, 2] = GOODS            # blankets to pack
g[39, 33, 2] = GOODS            # the sandal maker's bench
g[38, 33, 2] = GOODS
fix_autos(g, 0)

# events
ev["Start"] = [19, 14]     # (off the streets: no soldier walks by)
# the family's house: a different one each game (the teacher's page picks; src/egypt.ts HOUSES has
# the same list). Each has its door and the spot outside it where the escape starts.
# Every door is also a hiding place (Britain, Dec 15): step in and you vanish in the doorway, still
# watching the street; step down to come out. The last 3 (by the south road) are never the family's.
FAMILY_DOORS = [[7, 7], [16, 9], [36, 9], [6, 17], [36, 25], [6, 26], [27, 26]]
OTHER_DOORS = [[7, 34], [28, 34], [36, 34]]
(FAMILY_DOORS + OTHER_DOORS).each_with_index do |(x, y), i|
  ev["House door #{i}"] = [x, y, nil, script: "RTJMP.egypt_door(#{i})"]
  ev["Escape start #{i}"] = [x, y + 1] if i < FAMILY_DOORS.size
end
# hay piles to hide in (walk into one: the soldiers can't see you)
HAY = [[11, 18], [25, 17], [39, 16], [15, 25], [33, 27], [13, 33], [25, 33], [13, 7], [40, 13]]
HAY.each_with_index { |(x, y), i| ev["Hide: hay #{i + 1}"] = [x, y, "Object haypile", hay: true] }
ev["Jail"] = [32, 15]
ev["Jail out"] = [25, 22]  # (off the streets too)
ev["Jail door"] = [32, 18, nil, script: "RTJMP.egypt_jail", tile: FENCE[:h]]
TASKS = {
  "Fill the waterskins" => [[16, 17], [17, 17], [18, 17]],   # (the well's front)
  "Buy bread" => [[28, 9]],
  "Buy dates and figs" => [[32, 9]],
  "Feed the donkey" => [[18, 27]],
  "Pack the blankets" => [[29, 27]],
  "Get oil for the lamp" => [[17, 34]],
  "Fix a sandal strap" => [[38, 33], [39, 33]],
  "Hide the gifts" => [[33, 34]],
}
TASKS.each { |job, spots| spots.each_with_index { |(x, y), i| ev["Task: #{job}#{i > 0 ? " (#{i + 1})" : ""}"] = [x, y, job == "Hide the gifts" ? "Object jug" : nil, script: "RTJMP.egypt_task(\"#{job}\")", job: job] } }
ev["Donkey"] = [18, 25, "Followers/MUDBRAY", step: true]
# lamps
ev["Torch 2 (well)"] = [17, 18]
ev["Torch 2 (market)"] = [30, 9]
ev["Torch 2 (jail)"] = [33, 19]
ev["Torch 2 (gate)"] = [22, 33]
# Herod's soldiers: each walks a loop through its corners (the game keeps everyone's in step)
PATROLS = [
  [[6, 10], [40, 10]],
  [[40, 20], [5, 20]],
  [[5, 29], [40, 29]],
  [[22, 5], [22, 34]],
  [[13, 11], [13, 28]],
  [[26, 12], [38, 12], [38, 19], [26, 19]],
]
PATROLS.each_with_index do |pts, i|
  x, y = pts[0]
  ev["Soldier #{i + 1}|#{pts.map { |a, b| "#{a},#{b}" }.join(" ")}"] = [x, y, "aRoman Soldier1"]
end
# reinforcements ("Soldier N+"): only out when the teacher sends them (one guards the south road)
EXTRA = [
  [[25, 5], [34, 5], [34, 9], [25, 9]],       # around the market tents
  [[25, 27], [40, 27]],                       # behind the houses, south of the main street
  [[17, 35], [28, 35]],                       # across the south road
]
EXTRA.each_with_index do |pts, i|
  x, y = pts[0]
  ev["Soldier #{PATROLS.size + i + 1}+|#{pts.map { |a, b| "#{a},#{b}" }.join(" ")}"] = [x, y, "aRoman Soldier1"]
end

# ---------------------------------------------------------------- events
def mk_event(id, name, x, y, sprite = nil, o = {})
  e = deep(iv(TEMPLATE, :events).values.find { |v| iv(v, :name) == "Start" } || iv(TEMPLATE, :events).values.first)
  setv(e, id: id, name: name, x: x, y: y)
  pg = iv(e, :pages)[0]
  iv(e, :pages).replace([pg])
  setv(iv(pg, :graphic), character_name: "", tile_id: 0, direction: 2, pattern: 0, opacity: 255)
  setv(pg, trigger: 0, list: [cmd(0, 0, [])], through: true, step_anime: false, walk_anime: true, direction_fix: false, always_on_top: false, move_type: 0)
  if sprite
    setv(iv(pg, :graphic), character_name: sprite)
    setv(pg, through: false, step_anime: !!o[:step])
  end
  if o[:hay]   # (walk into it; it's drawn over you)
    setv(pg, through: true, always_on_top: true)
  end
  if o[:tile]
    setv(iv(pg, :graphic), tile_id: o[:tile])
    setv(pg, through: false)
  end
  if o[:talk]
    list = []
    o[:talk].each { |t| list << cmd(101, 0, [t]) }
    setv(pg, list: list + [cmd(0, 0, [])])
  end
  setv(pg, list: [cmd(355, 0, [o[:script]]), cmd(0, 0, [])]) if o[:script]
  setv(pg, trigger: 1, through: false) if o[:touch]   # (bumping into the doormat's edge works, like the house's own exit)
  # task spots on the ground (a tent's front, the well) are touched from beside them; ones on a
  # prop (the goods, the jug) block it
  setv(pg, through: false) if o[:job] && (sprite || [[29, 27], [38, 33], [39, 33], [18, 27]].include?([x, y]))
  setv(iv(pg, :condition), switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  e
end

def save_map(id, g, w, h, tileset, ev, base)
  f = format('game/Data/Map%03d.rxdata', id)
  m = deep(base)
  t = table(w, h)
  t.d = t.d.byteslice(0, 20) + g.c.pack("s<*")
  setv(m, data: t, width: w, height: h, tileset_id: tileset)
  events = {}
  ev.each_with_index { |(name, (x, y, sp, o)), i| events[i + 1] = mk_event(i + 1, name, x, y, sp, o || {}) }
  setv(m, events: events, encounter_list: [], encounter_step: 30)
  # (no music change: the night is quiet)
  File.binwrite(f, Marshal.dump(m))
end
save_map(TOWN, g, W, H, 1, ev, TEMPLATE)

# ---------------------------------------------------------------- the family's house (Cana House 4, map 104)
src = load_map(104)
hw, hh = iv(src, :width), iv(src, :height)
hg = Grid.new(hw, hh)
hg.c.replace(cells_of(src))
hev = {}
hev["House in"] = [5, 6]
hev["House exit"] = [5, 7, nil, script: "RTJMP.egypt_out", touch: true]
hev["Joseph"] = [9, 4, "NPC Stonecutter", talk: [
  "\\bJoseph: An angel came to me in a dream.",
  "\\bHe said, \"Get up! Take the child and his mother. Run to Egypt.\"",
  "\\bKing Herod is looking for the child. We must go tonight.",
]]
hev["Mary"] = [6, 4, "aWoman 2", talk: [
  "\\rMary: Shh... the baby is sleeping.",
  "\\rThank you for helping us get ready. We leave when everyone is here.",
]]
hev["Donkey"] = [12, 5, "Followers/MUDBRAY", step: true]
save_map(HOUSE, hg, hw, hh, iv(src, :tileset_id), hev, src)

# ---------------------------------------------------------------- the map list, metadata
infos = Marshal.load(File.binread('game/Data/MapInfos.rxdata'))
md = Marshal.load(File.binread('game/Data/map_metadata.dat'))
order = infos.values.map { |x| iv(x, :order) }.max
NAMES = { TOWN => ["Escape: Bethlehem", "Bethlehem", PARENT, false], HOUSE => ["Escape: Family's House", "Bethlehem", TOWN, false] }
NAMES.each do |id, (list_name, name, parent, outdoor)|
  info = infos[id] || deep(infos[137]).tap { |x| setv(x, order: order += 1) }
  setv(info, name: list_name, parent_id: parent, expanded: false)
  infos[id] = info
  x = deep(md[137]); setv(x, id: id, real_name: name, outdoor_map: outdoor, announce_location: id == TOWN)
  md[id] = x
end
pbs = 'game/PBS/map_metadata.txt'
txt = File.read(pbs, encoding: "bom|utf-8")
keep = []
skip = false
txt.each_line do |l|
  if l =~ /\A\[(\d+)\]/ then skip = NAMES.key?($1.to_i)
  elsif l.start_with?("#-") then skip = false
  end
  keep << l unless skip
end
txt = keep.join.gsub(/(#-+\n)+(?=#-|\z)/, "")
NAMES.each do |id, (list_name, name, _p, outdoor)|
  txt = txt.rstrip + "\n#-------------------------------\n[#{id}]   # #{list_name}\nName = #{name}\n#{id == TOWN ? "ShowArea = true\n" : ""}BattleBack = field\n"
end
File.binwrite('game/Data/MapInfos.rxdata', Marshal.dump(infos))
File.binwrite('game/Data/map_metadata.dat', Marshal.dump(md))
File.write(pbs, "﻿" + txt + "\n")
sf = 'game/Data/System.rxdata'
sys = Marshal.load(File.binread(sf))
sys.instance_variable_set(:@magic_number, iv(sys, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(sys))
puts "Escape to Egypt maps: #{TOWN} (#{ev.size} events), #{HOUSE} (#{hev.size} events)"
