# encoding: utf-8
# Wolves Among the Sheep: the hedge maze (map 144, under the wolves village), made from Britain's
# maze picture (10 x 10 rooms -> 21 x 21 tiles: "#" hedge, "." path) with the village's hedge tiles.
# Britain closed the left side; the right side (rows 8-10) joins the village's left edge (rows 12-14)
# with a map connection (walk straight across, no door). Re-runnable: it keeps Britain's tile edits
# (REBUILD_TILES=1 starts over from GRID).
require_relative 'stubs'
require_relative 'lib'
module GameData; class MapMetadata; end; end

ID = 144
VILLAGE = 137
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
f = format('game/Data/Map%03d.rxdata', ID)
if File.exist?(f) && !ENV["REBUILD_TILES"]
  old = Marshal.load(File.binread(f))
  setv(m, data: iv(old, :data), width: iv(old, :width), height: iv(old, :height))
end

# Hiding places (dead ends): each game the teacher's page hides the maze jobs (the lost lamb, the
# berries, the water jug) at some of them, so nobody can learn where things are. Move or add
# "Maze spot N" events in the editor (then MAZE_SPOTS in src/wolves.ts is how many there are).
SPOTS = [[9, 1], [19, 1], [3, 7], [13, 7], [7, 9], [19, 13], [7, 15], [1, 17], [5, 17], [13, 17], [17, 19]]
tmpl = iv(load_map(80), :events)[1]
ev = iv(m, :events)
if File.exist?(f) && !ENV["REBUILD_SPOTS"] && iv(Marshal.load(File.binread(f)), :events).values.any? { |e| iv(e, :name) =~ /\AMaze spot/ } &&
   !File.binread(f).include?("wolf_spot(")
  ev.replace(iv(Marshal.load(File.binread(f)), :events))     # (keep Britain's spots)
else
  ev.clear
  SPOTS.each_with_index do |(x, y), i|
    e = deep(tmpl)
    setv(e, id: i + 1, name: "Maze spot #{i + 1}", x: x, y: y)
    pg = iv(e, :pages)[0]
    setv(pg, trigger: 0, list: [cmd(355, 0, ["RTJMP.maze_spot(#{i + 1})"]), cmd(0, 0, [])])
    setv(iv(pg, :graphic), character_name: "", tile_id: 0)
    ev[i + 1] = e
  end
end

# joined to the village: the maze's right edge (rows 8-10) is the village's left edge (rows 12-14)
CONN = [VILLAGE, "W", 12, ID, "E", 8]
conns = Marshal.load(File.binread('game/Data/map_connections.dat'))
conns.reject! { |c| [c[0], c[3]].sort == [VILLAGE, ID].sort }
conns << CONN
File.binwrite('game/Data/map_connections.dat', Marshal.dump(conns))
cp = 'game/PBS/map_connections.txt'
ct = File.read(cp, encoding: "bom|utf-8").sub(/#-+\n# Wolves village \(137\) - Hedge Maze \(144\)\n[^\n]*\n/, "")
File.write(cp, "\uFEFF" + ct.rstrip + "\n#-------------------------------\n# Wolves village (137) - Hedge Maze (144)\n137,West,12,144,East,8\n")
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
