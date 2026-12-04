# encoding: utf-8
# Wolves Among the Sheep: the village (map 137, drawn by Britain) gets its events, and its houses get
# insides (new maps 138..143, copied from houses already in the game):
#   138 West house   (top left, L-shaped): Capernaum's Lower Left House (80) turned left-to-right
#   139 East house   (top right, L-shaped): Capernaum's Lower Left House (80)
#   140 Stair house  (bottom left, downstairs): Capernaum's Middle Left House (92)
#   141 Stair house upstairs (the door at the top of the outside stairs): Capernaum's Upper Right House (93)
#   142 Long house   (bottom right, two doors): built from the pieces of house 80
#   143 Synagogue    (the meeting place): Capernaum's synagogue (81) without the benches
# Events: "Start" (everyone appears), "Meeting" (in the synagogue), the well (draw water or ring the
# alarm), the market (the star shop), "Torch" lights, task stations (RTJMP.wolf_task("name")), the
# doors both ways and the outside stairs (walk into them and you climb, like Cana and Capernaum).
# Re-runnable: it rebuilds 138..143 and replaces the village's events.
require_relative 'stubs'
require_relative 'lib'
module GameData; class MapMetadata; end; end

VILLAGE = 137
BLACK = 542
FLOOR = 2408
OUT = load_map(80)                          # templates
EXIT_T = iv(OUT, :events)[1]                # interior exit (touch -> transfer)
DOOR_T = iv(load_map(42), :events)[14]      # outside door (with the arrival step)
STAIR_T = iv(load_map(86), :events)[24]     # side stairs

def cells_of(m) = iv(iv(m, :data), :d).byteslice(20..).unpack("s<*")
def put_cells(m, c)
  t = iv(m, :data)
  t.instance_variable_set(:@d, iv(t, :d).byteslice(0, 20) + c.pack("s<*"))
end
ROUTE_T = iv(iv(iv(STAIR_T, :pages)[0], :list)[1], :parameters)[1]
def mc(code, params = []) = deep(iv(ROUTE_T, :list)[0]).tap { |c| setv(c, code: code, parameters: params) }
# a move route command (209) and its editor lines (509)
def route(who, codes, indent = 0)
  r = deep(ROUTE_T)
  setv(r, list: codes.map { |c, p| mc(c, p || []) } + [mc(0)], repeat: false, skippable: false)
  [cmd(209, indent, [who, r])] + codes.map { |c, p| cmd(509, indent, [mc(c, p || [])]) }
end
def script(s, indent = 0) = cmd(355, indent, [s])
def text(s, indent = 0) = cmd(101, indent, [s])

# a fresh event from a template: one page, the commands given
def mk(id, name, x, y, list, trigger: 0, graphic: "", dir: 2, tmpl: EXIT_T, step: false, dirfix: false)
  e = deep(tmpl)
  setv(e, id: id, name: name, x: x, y: y)
  pg = iv(e, :pages)[0]
  iv(e, :pages).replace([pg])
  g = iv(pg, :graphic)
  setv(g, character_name: graphic, tile_id: 0, direction: dir, pattern: 0, character_hue: 0, opacity: 255)
  setv(pg, trigger: trigger, list: list + [cmd(0, 0, [])], step_anime: step, direction_fix: dirfix, through: false, always_on_top: false, walk_anime: true)
  c = iv(pg, :condition)
  setv(c, switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  e
end

# the way out of a house: back to the village door (the door's arrival page steps you out)
def exit_ev(id, x, y, to_x, to_y)
  e = deep(EXIT_T)
  setv(e, id: id, name: "Exit", x: x, y: y)
  iv(iv(e, :pages)[0], :list).each { |c| setv(c, parameters: [0, VILLAGE, to_x, to_y, 2, 1]) if iv(c, :code) == 201 }
  e
end

# a village door: walk up into it and you go inside (the door is part of the picture)
def door_ev(id, name, x, y, map, to_x, to_y)
  e = deep(DOOR_T)
  setv(e, id: id, name: name, x: x, y: y)
  iv(e, :pages).each do |pg|
    # the door picture (the same brown door as the one drawn on the house) so it swings open; the
    # synagogue is an open doorway: no door picture there
    setv(iv(pg, :graphic), character_name: name.include?("Synagogue") ? "" : "doors10", tile_id: 0)
    iv(pg, :list).each { |c| setv(c, parameters: [0, map, to_x, to_y, 8, 1]) if iv(c, :code) == 201 }
  end
  # coming out: the door tile can't be walked off, so the step out goes "through"
  step = iv(iv(e, :pages)[1], :list).find { |c| iv(c, :code) == 209 && iv(c, :parameters)[0] == -1 }
  setv(iv(step, :parameters)[1], list: [mc(37), mc(1), mc(38), mc(0)])
  e
end

def task_ev(id, x, y, station) = mk(id, "Task: #{station}", x, y, [script("RTJMP.wolf_task(\"#{station}\")")])
# (no torches: Britain wants only your own light in the dark)

# ------------------------------------------------------------------ the insides
MAPS = {}
def new_map(id, src, name)
  m = load_map(src)
  iv(m, :events).clear
  MAPS[id] = [m, src, name]
  m
end
def at(m, x, y, z) = x + y * iv(m, :width) + z * iv(m, :width) * iv(m, :height)

# 139 East house: house 80 as it is (its leg is on the right, like the building)
m = new_map(139, 80, "Wolves: East House")
ev = iv(m, :events)
ev[1] = exit_ev(1, 5, 7, 20, 8)
ev[2] = task_ev(2, 4, 1, "Put away the dishes")
ev[3] = task_ev(3, 5, 1, "Put away the dishes")
EAST = m

# 138 West house: house 80 turned left-to-right (x -> 12 - x; furniture keeps its own picture)
m = new_map(138, 80, "Wolves: West House")
c = cells_of(OUT)
n = c.dup
w, h = iv(m, :width), iv(m, :height)
STRUCT = [0, FLOOR, 1399, 1407, BLACK]
SWAP = { 1682 => 1683, 1683 => 1682 }   # chairs face the other way
3.times do |z|
  (0...h).each do |y|
    row = (0..12).map { |x| c[x + y * w + z * w * h] }
    out = Array.new(13, 0)
    # structure (floor, walls, black) mirrors tile by tile
    row.each_with_index { |v, x| out[12 - x] = v if STRUCT.include?(v) }
    # everything else in runs, so a two-tile table keeps its left and right halves
    x = 0
    while x < 13
      if STRUCT.include?(row[x]) then x += 1; next; end
      s = x
      x += 1 while x < 13 && !STRUCT.include?(row[x])
      run = row[s...x]
      ns = 12 - (x - 1)
      run.each_with_index { |v, i| out[ns + i] = SWAP[v] || v }
    end
    out.each_with_index { |v, x2| n[x2 + y * w + z * w * h] = v }
  end
end
# the door mat is one picture: put it back the right way round under the new exit (x 6..8)
[[6, 1245], [7, 1246], [8, 1247]].each { |x, v| n[x + 6 * w + 1 * w * h] = v; n[x + 7 * w + 1 * w * h] = v + 8 }
put_cells(m, n)
ev = iv(m, :events)
ev[1] = exit_ev(1, 7, 7, 8, 8)
ev[2] = task_ev(2, 2, 4, "Set the table")
ev[3] = task_ev(3, 3, 4, "Set the table")

# Back doors for the two top houses (the same doorway as Eli's back door in Nazareth): on the back
# wall where the windows were. They let out onto the path behind the houses.
ELI_BACK = iv(load_map(113), :events)[6]
def back_door(m, x0, ev, id, out_x, out_dir)
  c = cells_of(m)
  w, h = iv(m, :width), iv(m, :height)
  [[389, 390, 391], [397, 398, 399]].each_with_index do |row, y|
    row.each_with_index do |v, i|
      x = x0 + i
      c[x + y * w] = y == 0 ? 1399 : 1407          # the wall under it
      c[x + y * w + w * h] = v
      c[x + y * w + 2 * w * h] = 0                 # (the windows go)
    end
  end
  put_cells(m, c)
  e = deep(ELI_BACK)
  setv(e, id: id, name: "Back door", x: x0 + 1, y: 1)
  iv(iv(e, :pages)[0], :list).each { |cm| setv(cm, parameters: [0, VILLAGE, out_x, 5, out_dir, 1]) if iv(cm, :code) == 201 }
  ev[id] = e
end
back_door(m, 3, ev, 5, 7, 8)

back_door(EAST, 7, iv(EAST, :events), 5, 21, 8)

# 140 Stair house (downstairs): house 92
m = new_map(140, 92, "Wolves: Stair House")
ev = iv(m, :events)
ev[1] = exit_ev(1, 9, 10, 5, 24)
ev[2] = task_ev(2, 7, 4, "Light the fire")

# 141 Stair house (upstairs): house 93
m = new_map(141, 93, "Wolves: Stair House Upstairs")
ev = iv(m, :events)
ev[1] = exit_ev(1, 9, 10, 7, 22)
ev[2] = task_ev(2, 12, 4, "Grind the grain")
ev[3] = task_ev(3, 13, 4, "Grind the grain")

# 142 Long house: one long room with two doors, furnished with house 80's pieces
m = new_map(142, 80, "Wolves: Long House")
c = cells_of(OUT)
n = Array.new(c.size, 0)
w, h = iv(m, :width), iv(m, :height)
(0...h).each { |y| (0...w).each { |x| n[x + y * w + w * h] = BLACK } }
(0..8).each { |y| (1..18).each { |x| n[x + y * w] = FLOOR; n[x + y * w + w * h] = y == 0 ? 1399 : y == 1 ? 1407 : 0 } }
paste = lambda do |sx0, sy0, sx1, sy1, dx, dy, zs = [1, 2]|
  zs.each { |z| (sy0..sy1).each { |y| (sx0..sx1).each { |x| v = c[x + y * w + z * w * h]; n[(dx + x - sx0) + (dy + y - sy0) * w + z * w * h] = v if v != 0 && !STRUCT.include?(v) } } }
end
paste.(0, 1, 5, 2, 1, 1)          # shelves (pots, dishes)
paste.(12, 1, 12, 2, 18, 1)       # big jar
paste.(8, 0, 9, 1, 8, 0)          # the windows
paste.(8, 2, 11, 4, 8, 2)         # table and chairs
paste.(11, 7, 12, 8, 16, 4)       # beds
(0..8).each { |y| n[0 + y * w + w * h] = BLACK; n[19 + y * w + w * h] = BLACK }
# two door mats (x 3..5 and 13..15), with plants beside them
[3, 13].each do |mx|
  [[0, 1245], [1, 1246], [2, 1247]].each { |i, v| n[(mx + i) + 8 * w + w * h] = v; n[(mx + i) + 9 * w + w * h] = v + 8 }
end
[[2, 7], [6, 7], [12, 7], [16, 7]].each { |x, y| n[x + y * w + 2 * w * h] = 1772; n[x + (y + 1) * w + 2 * w * h] = 1780 }
put_cells(m, n)
ev = iv(m, :events)
ev[1] = exit_ev(1, 4, 9, 18, 24)
ev[2] = exit_ev(2, 14, 9, 23, 24)
ev[3] = task_ev(3, 3, 1, "Stack the pots")
ev[4] = task_ev(4, 4, 1, "Stack the pots")
ev[5] = task_ev(5, 9, 4, "Wipe the table")
ev[6] = task_ev(6, 10, 4, "Wipe the table")

# 143 Synagogue: Capernaum's synagogue without the benches (more room for meetings)
m = new_map(143, 81, "Wolves: Synagogue")
setv(m, autoplay_bgm: false)   # (quiet inside: multiplayer.rb stops the music and starts it again outside)
n = cells_of(m)
[7, 8, 14, 15].each { |x| (17..23).each { |y| n[at(m, x, y, 1)] = 0 } }
n[at(m, 7, 16, 2)] = 0
n[at(m, 15, 16, 2)] = 0
put_cells(m, n)
ev = iv(m, :events)
ev[1] = exit_ev(1, 11, 25, 14, 15)
ev[2] = mk(2, "Meeting", 11, 20, [])
ev[3] = task_ev(3, 12, 14, "Put away the scrolls")

# ------------------------------------------------------------------ the village
v = load_map(VILLAGE)
ev = iv(v, :events)
ev.clear
i = 0
add = ->(e) { i += 1; setv(e, id: i); ev[i] = e }
add.(mk(0, "Start", 14, 17, []))
add.(door_ev(0, "Door West house", 8, 8, 138, 7, 6))
add.(door_ev(0, "Door East house", 20, 8, 139, 5, 6))
add.(door_ev(0, "Door Stair house", 5, 24, 140, 9, 9))
add.(door_ev(0, "Door Stair house upstairs", 7, 22, 141, 9, 9))
add.(door_ev(0, "Door Long house left", 18, 24, 142, 4, 8))
add.(door_ev(0, "Door Long house right", 23, 24, 142, 14, 8))
add.(door_ev(0, "Door Synagogue", 14, 15, 143, 11, 24))
# the back doors (no door picture outside, like Eli's): on the back wall of the house; walk down
# into it from the path behind the houses
[["Back door West house", 7, 138, 4], ["Back door East house", 21, 139, 8]].each do |nm, x, map, ix|
  e = deep(iv(load_map(112), :events)[31])
  setv(e, name: nm, x: x, y: 6)
  iv(iv(e, :pages)[0], :list).each { |cm| setv(cm, parameters: [0, map, ix, 2, 2, 1]) if iv(cm, :code) == 201 }
  add.(e)
end
# the outside stairs: walk into them and you climb up (or down) to the upstairs door
up = mk(0, "Stairs up", 8, 24, [], trigger: 1, tmpl: STAIR_T)
setv(iv(up, :pages)[0], list: [
  cmd(111, 0, [6, -1, 4]), *route(-1, [[37], [39], [2], [7], [38], [40]], 1), cmd(0, 1, []),
  cmd(411, 0, []), cmd(111, 1, [6, -1, 8]), *route(-1, [[37], [39], [4], [7], [38], [40]], 2), cmd(0, 2, []), cmd(412, 1, []),
  cmd(0, 1, []), cmd(412, 0, []), cmd(0, 0, [])
])
add.(up)
down = mk(0, "Stairs down", 8, 23, [], trigger: 1, tmpl: STAIR_T)
setv(iv(down, :pages)[0], list: [
  cmd(111, 0, [6, -1, 6]), *route(-1, [[37], [39], [3], [6], [38], [40]], 1), cmd(0, 1, []), cmd(412, 0, []), cmd(0, 0, [])
])
add.(down)
# the well: draw water (a task) or ring the alarm
add.(mk(0, "Well", 21, 16, [script("RTJMP.wolf_well")]))
add.(mk(0, "Well", 20, 16, [script("RTJMP.wolf_well")]))
add.(mk(0, "Well", 22, 16, [script("RTJMP.wolf_well")]))
[19, 20, 22, 23].each { |x| add.(task_ev(0, x, 12, "Sweep the benches")) }
# (the lost lamb is hidden in the hedge maze now, somewhere different every game: hedge_maze.rb)
add.(mk(0, "Torch 3", 14, 5, []))   # a lamp at the market tent (the only light in the village)
add.(mk(0, "Market vendor", 14, 5, [script("RTJMP.wolf_shop")], graphic: "aMarket Vendor1"))   # (like the market tents in the towns)
File.binwrite(format('game/Data/Map%03d.rxdata', VILLAGE), Marshal.dump(v))

# ------------------------------------------------------------------ save the insides
infos = Marshal.load(File.binread('game/Data/MapInfos.rxdata'))
md = Marshal.load(File.binread('game/Data/map_metadata.dat'))
pbs = 'game/PBS/map_metadata.txt'
txt = File.read(pbs, encoding: "bom|utf-8")
order = infos.values.map { |x| iv(x, :order) }.max
MAPS.each do |id, (m, src, name)|
  # Britain's own edits to a house's tiles (from the map editor) are kept: only the events are rebuilt
  f = format('game/Data/Map%03d.rxdata', id)
  if File.exist?(f) && !ENV["REBUILD_TILES"]
    old = Marshal.load(File.binread(f))
    setv(m, data: iv(old, :data), width: iv(old, :width), height: iv(old, :height))
  end
  File.binwrite(format('game/Data/Map%03d.rxdata', id), Marshal.dump(m))
  info = infos[id] || deep(infos[src]).tap { |x| setv(x, order: order += 1) }
  setv(info, name: name, parent_id: VILLAGE, expanded: false)
  infos[id] = info
  x = deep(md[src]); setv(x, id: id, real_name: "Wolves village")
  md[id] = x
end
# the village keeps its own entry (also in the PBS file, so compiling on the PC keeps it)
# (take out every old entry for these maps, then write each one once)
ours = [VILLAGE] + MAPS.keys
keep = []
skip = false
txt.each_line do |l|
  if l =~ /\A\[(\d+)\]/ then skip = ours.include?($1.to_i)
  elsif l.start_with?("#-") then skip = false
  end
  keep << l unless skip
end
txt = keep.join.gsub(/(#-+\n)+(?=#-|\z)/, "")
ours.each do |id|
  e = md[id]
  pos = iv(e, :town_map_position)
  txt = txt.rstrip + "\n#-------------------------------\n[#{id}]   # #{id == VILLAGE ? 'Wolves village' : MAPS[id][2]}\nName = #{iv(e, :real_name)}\n" +
        (iv(e, :outdoor_map) ? "Outdoor = true\n" : "") + (pos ? "MapPosition = #{pos.join(',')}\n" : "") +
        (iv(e, :battle_background) ? "BattleBack = #{iv(e, :battle_background)}\n" : "")
end
File.binwrite('game/Data/MapInfos.rxdata', Marshal.dump(infos))
File.binwrite('game/Data/map_metadata.dat', Marshal.dump(md))
File.write(pbs, "﻿" + txt + "\n")
sf = 'game/Data/System.rxdata'
s = Marshal.load(File.binread(sf))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(s))
puts "Wolves village: map #{VILLAGE} events #{ev.size}, insides #{MAPS.keys.join(', ')}"
