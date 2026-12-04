# encoding: utf-8
# Wolves Among the Sheep: the hedge maze (map 144, under the wolves village), made from Britain's
# maze picture (10 x 10 rooms -> 21 x 21 tiles: "#" hedge, "." path) with the village's hedge tiles.
# The way in is on the left (row 11) and the way out on the right (row 9): both lead back to the
# village (MAZE_IN / MAZE_OUT below, until Britain puts the entrance on the village map).
# Re-runnable: it rebuilds map 144.
require_relative 'stubs'
require_relative 'lib'
module GameData; class MapMetadata; end; end

ID = 144
VILLAGE = 137
MAZE_IN = [3, 14]     # where the left way out puts you in the village
MAZE_OUT = [3, 14]    # where the right way out puts you
GRID = <<~M.split("\n")
  #####################
  #.......#.#...#...#.#
  #.#####.#.#.#.#.#.#.#
  #.#...#...#.#.#.#...#
  #.#.#.###.#.#.#.#####
  #.#.#.#...#.#.......#
  #.#.#.#.###.#######.#
  #.#.#.#...#.#.#.....#
  #.###.###.#.#.#.#.###
  #...#.#.#...#...#.#..
  ###.#.#.#.#########.#
  ......#...#.....#...#
  #######.###.###.#.###
  #.....#...#...#...#.#
  #.###.###.###.#####.#
  #...#...#.#...#.....#
  ###.#.###.#.###.#####
  #.#.#.#...#.#.......#
  #.#.###.#.#.###.###.#
  #.......#.......#...#
  #####################
M
W = GRID[0].size
H = GRID.size
wall = ->(x, y) { x >= 0 && y >= 0 && x < W && y < H && GRID[y][x] == "#" }

# the hedge pieces (Outside tileset, like the village maze)
def hedge(n, s, e, w)
  return 1053 if e && s && !n && !w      # corners
  return 1054 if w && s && !n && !e
  return 1061 if n && e && !s && !w
  return 1062 if n && w && !s && !e
  if e || w                               # straight across (also where a hedge branches off)
    return 1070 if e && w
    return 1060 if n && s                 # a branch to one side of a hedge going up and down
    return e ? 1069 : 1071
  end
  return 1060 if n && s
  return 1052 if s
  return 1068 if n
  1052
end

v = load_map(VILLAGE)
m = deep(v)
iv(m, :events).clear
cells = Array.new(W * H * 3, 0)
grass = [385, 386, 387, 388]
H.times do |y|
  W.times do |x|
    cells[x + y * W] = grass[(x * 7 + y * 3 + (x * y) % 5) % 4]
    next unless wall.(x, y)
    cells[x + y * W + W * H] = hedge(wall.(x, y - 1), wall.(x, y + 1), wall.(x + 1, y), wall.(x - 1, y))
  end
end
t = iv(m, :data)
t.instance_variable_set(:@d, [3, W, H, 3, W * H * 3].pack("l<5") + cells.pack("s<*"))
setv(m, width: W, height: H)

# the ways out (walk off the edge of the maze)
door = iv(load_map(80), :events)[1]    # a plain touch -> transfer event
ev = iv(m, :events)
[[1, "Way out (left)", 0, 11, MAZE_IN, 4], [2, "Way out (right)", W - 1, 9, MAZE_OUT, 6]].each do |id, nm, x, y, to, dir|
  e = deep(door)
  setv(e, id: id, name: nm, x: x, y: y)
  iv(iv(e, :pages)[0], :list).each { |c| setv(c, parameters: [0, VILLAGE, to[0], to[1], dir, 1]) if iv(c, :code) == 201 }
  ev[id] = e
end
File.binwrite(format('game/Data/Map%03d.rxdata', ID), Marshal.dump(m))

infos = Marshal.load(File.binread('game/Data/MapInfos.rxdata'))
info = infos[ID] || deep(infos[VILLAGE]).tap { |x| setv(x, order: infos.values.map { |i| iv(i, :order) }.max + 1) }
setv(info, name: "Wolves: Hedge Maze", parent_id: VILLAGE, expanded: false)
infos[ID] = info
File.binwrite('game/Data/MapInfos.rxdata', Marshal.dump(infos))
md = Marshal.load(File.binread('game/Data/map_metadata.dat'))
x = deep(md[VILLAGE]); setv(x, id: ID, real_name: "Hedge Maze")
md[ID] = x
File.binwrite('game/Data/map_metadata.dat', Marshal.dump(md))
pbs = 'game/PBS/map_metadata.txt'
txt = File.read(pbs, encoding: "bom|utf-8")
unless txt =~ /^\[#{ID}\]/
  pos = iv(x, :town_map_position)
  txt = txt.rstrip + "\n#-------------------------------\n[#{ID}]   # Wolves: Hedge Maze\nName = Hedge Maze\n" +
        (iv(x, :outdoor_map) ? "Outdoor = true\n" : "") + (pos ? "MapPosition = #{pos.join(',')}\n" : "")
  File.write(pbs, "﻿" + txt + "\n")
end
sf = 'game/Data/System.rxdata'
s = Marshal.load(File.binread(sf))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(s))
puts "Hedge maze: map #{ID} (#{W}x#{H})"
