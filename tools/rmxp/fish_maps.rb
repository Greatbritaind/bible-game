# encoding: utf-8
# Fishers of Men (src/fish.ts): the five fishing maps, all on the Sea of Galilee.
#   148 Capernaum Shore (start): 2 ponds, the lake, the question stand, the fish market, the gear shop, the dock
#   149 Bethsaida, 150 Magdala, 151 Gennesaret, 152 The Deep: the lake, a question stand and a dock
# Simple first versions (grass, trees, dirt, water, Capernaum's market stalls, a plank dock and a
# rowboat) for Britain to redo in the map editor. Events (what the game looks for by name):
#   "Start" (where you appear), "Fish stand", "Fish market", "Fish shop", "Fish dock" (empty markers:
#   stand next to one and the prompt box shows; the action button uses it). "Boat to <spot>" (a boat
#   that goes to one spot, e.g. "Boat to Magdala"; "Fish dock" lists them all).
# Re-runnable: Britain's own tile edits are kept (REBUILD_TILES=1 to draw them fresh); the events are
# always rebuilt.
require_relative 'stubs'
require_relative 'lib'
module GameData; class MapMetadata; end; end

PARENT = 153   # (Game Maps)
TEMPLATE = load_map(137)
CAP = load_map(42)
GRASS = 387
WATER = 48         # still water (autotile)
DIRT = 336         # dirt (autotile)
GOODS = 1349       # a box of goods (blocks the stall's middle)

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

# ---------------------------------------------------------------- autotiles (RPG Maker XP's 48 shapes; the map editor's code)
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
# trees: the forest pattern from Route 2 (rows of 808..811 and 800..803; the bottom edge 816/817)
def forest(g, x1, y1, x2, y2)
  (y1..y2).each do |y|
    (x1..x2).each do |x|
      bottom = y == y2
      g[x, y, 1] = if (y - y1).even? then 808 + (x % 4)
                   elsif bottom then 816 + (x % 2)
                   else 800 + (x % 4)
                   end
    end
  end
end
# one of Capernaum's market stalls (3x3, all layers), with a box of goods in the middle of the front
# so nobody walks under it
STALLS = { stand: [24, 15], market: [30, 15], shop: [24, 23] }
def stall(g, kind, x, y)
  sx, sy = STALLS[kind]
  cw, ch = iv(CAP, :width), iv(CAP, :height)
  cc = cells_of(CAP)
  3.times { |dy| 3.times { |dx| 3.times { |z| g[x + dx, y + dy, z] = cc[(sx + dx) + (sy + dy) * cw + z * cw * ch] } } }
  g[x + 1, y + 2, 2] = GOODS if g[x + 1, y + 2, 1].to_i == 0 && g[x + 1, y + 2, 2].to_i == 0
  g[x + 1, y + 3, 1] = DIRT
end
# a plank dock going down into the water (3 wide) and a rowboat tied up beside it
def dock(g, x, y, len)
  len.times do |i|
    last = i == len - 1
    3.times { |dx| g[x + dx, y + i, 2] = (last ? 1597 : 1589) + dx }
  end
  [[1661, 1662], [1669, 1670], [1677, 1678], [1685, 1686]].each_with_index { |(a, b), i| g[x + 3, y + 1 + i, 2] = a; g[x + 4, y + 1 + i, 2] = b }
end

# ---------------------------------------------------------------- the maps
# each: [name, w, h, ponds, lake top row, extras]
SPOTS = {
  148 => { name: "Capernaum Shore", w: 34, h: 26, lake: 20, ponds: [[6, 6, 10, 9], [23, 6, 27, 9]], main: true },
  149 => { name: "Bethsaida", w: 30, h: 22, lake: 14, ponds: [[5, 6, 8, 9]] },
  150 => { name: "Magdala", w: 30, h: 22, lake: 14, ponds: [[21, 6, 24, 9]] },
  151 => { name: "Gennesaret Cave", w: 30, h: 22, lake: 14, ponds: [[5, 6, 8, 9], [21, 6, 24, 9]] },
  152 => { name: "The Deep", w: 30, h: 22, lake: 12, ponds: [] },
}

# a message box per string: wrapped to short lines (the first goes in Show Text, the rest continue it)
def talk_list(boxes)
  list = []
  boxes.each do |b|
    lines = []
    b.split(" ").each { |w| lines << +"" if lines.empty? || (lines[-1] + " " + w).strip.length > 34; lines[-1] = (lines[-1] + " " + w).strip }
    list << cmd(101, 0, [lines[0]])
    lines[1..].each { |l| list << cmd(401, 0, [l]) }
  end
  list << cmd(0, 0, [])
end

def mk_event(id, name, x, y, sprite = nil, talk = nil, go = nil)
  e = deep(iv(TEMPLATE, :events).values.find { |v| iv(v, :name) == "Start" } || iv(TEMPLATE, :events).values.first)
  setv(e, id: id, name: name, x: x, y: y)
  pg = iv(e, :pages)[0]
  iv(e, :pages).replace([pg])
  setv(iv(pg, :graphic), character_name: "", tile_id: 0)
  setv(pg, trigger: 0, list: [cmd(0, 0, [])], through: true)
  if sprite   # a person standing there (no talking: the prompt box does the work)
    setv(iv(pg, :graphic), character_name: sprite, direction: 2, pattern: 0)
    setv(pg, through: false, direction_fix: false, walk_anime: true, step_anime: false, move_type: 0)
  end
  setv(pg, list: talk_list(talk)) if talk
  setv(pg, list: [cmd(250, 0, [RPG::AudioFile.allocate.tap { |a| setv(a, name: "Door exit", volume: 80, pitch: 100) }]), cmd(201, 0, go), cmd(0, 0, [])], trigger: 1) if go
  setv(iv(pg, :condition), switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  e
end

infos = Marshal.load(File.binread('game/Data/MapInfos.rxdata'))
md = Marshal.load(File.binread('game/Data/map_metadata.dat'))
order = infos.values.map { |x| iv(x, :order) }.max
SPOTS.each do |id, s|
  w, h = s[:w], s[:h]
  g = Grid.new(w, h)
  g.rect(0, 0, w - 1, h - 1, 0, GRASS)
  # the lake along the bottom, ponds
  g.rect(0, s[:lake], w - 1, h - 1, 1, WATER)
  s[:ponds].each { |x1, y1, x2, y2| g.rect(x1, y1, x2, y2, 1, WATER) }
  # trees around the top and sides
  forest(g, 0, 0, w - 1, 3)
  forest(g, 0, 4, 3, s[:lake] - 2)
  forest(g, w - 4, 4, w - 1, s[:lake] - 2)
  mid = w / 2
  ev = {}
  if s[:main]
    g.rect(8, 11, 25, 17, 1, DIRT)                 # the market square
    g.rect(15, 8, 17, 10, 1, DIRT)                 # up to the question stand
    g.rect(16, 18, 18, s[:lake] - 1, 1, DIRT)      # down to the dock
    stall(g, :stand, 15, 5)
    stall(g, :market, 9, 12)
    stall(g, :shop, 21, 12)
    dock(g, 16, s[:lake], 3)
    # (Britain's layout, Dec 7 2026: three stalls, a long dock and a boat to each other shore)
    # (Dec 7, afternoon: Britain grew the map to 54x48; everything moved 10 right, 4 down)
    # (Dec 7, later: the long table at the top is the question spot, the round table the sell
    # station, the right tent the gear shop with a vendor. "Name WxH" = the marker covers that
    # table or tent from its top-left tile, so the box shows from any side of it.)
    ev["Start"] = [27, 16]
    ev["Fish stand 3x2"] = [26, 10]
    ev["Fish market 3x2"] = [19, 16]
    ev["Fish shop 3x3"] = [32, 15]
    ev["Gear vendor"] = [33, 17, "aMarket Vendor1"]
    ev["Boat to Bethsaida"] = [25, 25]
    ev["Boat to Magdala"] = [29, 28]   # (boats on both sides of the dock)
    ev["Boat to Gennesaret Cave"] = [25, 31]
    ev["Boat to The Deep"] = [29, 34]
  else
    g.rect(10, 8, 19, s[:lake] - 1, 1, DIRT)
    stall(g, :stand, mid - 1, 4)
    dock(g, mid - 1, s[:lake], 3)
    # (Dec 7: Britain made Bethsaida an island you reach by boat, copied to the other three spots:
    # the question table at (14,8), the dock ends at (15,14), a boat below it)
    case id
    when 150   # (Britain's own Magdala, 40x35: sand, a raised green with a house, the dock bottom left)
      ev["Fish stand 3x2"] = [16, 10]
      ev["Start"] = [11, 25]
      ev["Fish dock"] = [11, 27]
    when 152   # (Britain's The Deep, 30x32: a hidden forest pond; the boat comes in at the bottom)
      ev["Start"] = [14, 23]
      ev["Fish dock"] = [14, 24]
    when 151   # (Britain's Gennesaret, 60x22, Dec 7: a cave. The boat comes into a small room with a
      # ladder down (14,9); it comes out by the ladder up (42,6-7) in the pond room on the right)
      ev["Fish stand 3x2"] = [44, 6]
      ev["Start"] = [14, 13]
      ev["Fish dock"] = [14, 15]
    else       # (the Bethsaida island)
      ev["Fish stand 3x2"] = [14, 8]
      ev["Start"] = [15, 14]
      ev["Fish dock"] = [15, 15]
    end
    case id
    when 150   # Magdala: the fish salter buys their catch on the island (for less than Capernaum pays)
      ev["Fish salter"] = [9, 10, "Market Vendor2"]
    when 151   # Gennesaret: people of the garden plain (Mark 6:53-56)
      ev["Gardener"] = [12, 8, "Man 6", [
        "\\bGardener: Welcome to Gennesaret! The garden plain is right above us. Its soil is the best around the whole lake.",
        "Fishers found this cave long ago. Climb down the ladder to find their hidden pond."]]
      ev["Leah"] = [45, 11, "trainer_ELDER_F", [
        "\\rLeah: I will never forget the day Jesus came to Gennesaret by boat.",
        "\\rPeople ran all over the plain up above. They carried the sick to him on mats.",
        "\\rThey laid the sick in the market. They begged to touch the edge of his cloak.",
        "\\rAnd everyone who touched it was healed. You can read it in Mark 6."]]
      ev["Fisherman"] = [36, 7, "aFisherman2", [
        "\\bFisherman: Shh! The fish in this cave pond have never seen a net.",
        "Some of them glow in the dark, like little lamps under the water."]]
      # the ladders (you step onto one and come out just below the other, facing down)
      ev["Ladder down"] = [14, 9, nil, nil, [0, 151, 42, 8, 2, 0]]
      ev["Ladder up"] = [42, 7, nil, nil, [0, 151, 14, 10, 2, 0]]
    end   # (between the dock's end (15,14) and the boat: its box shows from the dock)
  end
  fix_autos(g, 1)

  f = format('game/Data/Map%03d.rxdata', id)
  m = File.exist?(f) ? Marshal.load(File.binread(f)) : deep(TEMPLATE)
  if !File.exist?(f) || ENV["REBUILD_TILES"]
    t = table(w, h)
    t.d = t.d.byteslice(0, 20) + g.c.pack("s<*")
    setv(m, data: t, width: w, height: h, tileset_id: 1)
  end
  events = {}
  ev.each_with_index { |(name, (x, y, sp, talk, go)), i| events[i + 1] = mk_event(i + 1, name, x, y, sp, talk, go) }
  setv(m, events: events, encounter_list: [], encounter_step: 30)
  File.binwrite(f, Marshal.dump(m))

  info = infos[id] || deep(infos[137]).tap { |x| setv(x, order: order += 1) }
  # (the islands sit under Capernaum Shore in the map list, Britain, Dec 7)
  setv(info, name: "Fishers: #{s[:name]}", parent_id: s[:main] ? PARENT : 148, expanded: s[:main] ? true : false)
  infos[id] = info
  x = deep(md[137]); setv(x, id: id, real_name: s[:name], outdoor_map: true, announce_location: true)
  md[id] = x
end

# the PBS file too (so compiling on the PC keeps them)
pbs = 'game/PBS/map_metadata.txt'
txt = File.read(pbs, encoding: "bom|utf-8")
keep = []
skip = false
txt.each_line do |l|
  if l =~ /\A\[(\d+)\]/ then skip = SPOTS.key?($1.to_i)
  elsif l.start_with?("#-") then skip = false
  end
  keep << l unless skip
end
txt = keep.join.gsub(/(#-+\n)+(?=#-|\z)/, "")
SPOTS.each do |id, s|
  txt = txt.rstrip + "\n#-------------------------------\n[#{id}]   # Fishers of Men: #{s[:name]}\nName = #{s[:name]}\nOutdoor = true\nShowArea = true\nBattleBack = field\n"
end
File.binwrite('game/Data/MapInfos.rxdata', Marshal.dump(infos))
File.binwrite('game/Data/map_metadata.dat', Marshal.dump(md))
File.write(pbs, "﻿" + txt + "\n")
sf = 'game/Data/System.rxdata'
sys = Marshal.load(File.binread(sf))
sys.instance_variable_set(:@magic_number, iv(sys, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(sys))
puts "fishing maps: #{SPOTS.map { |id, s| "#{id} #{s[:name]}" }.join(', ')}"
