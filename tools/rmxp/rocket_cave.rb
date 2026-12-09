# encoding: utf-8
# The new cave (Britain: "like Mt. Moon"), one floor at a time. Tiles come from
# tools/rmxp/cave/<floor>.json (made by tools/rmxp/cave/tile.py from a design file: rock, floor,
# ladders, craters, rock clusters), drawn with the Nazareth Caves tiles. Events: the way in, ladders
# (not joined up yet), trainer spots (stand-ins until the teams are written) and item balls.
# Usage: ruby tools/rmxp/rocket_cave.rb 1     (re-runnable; keeps Britain's tile edits unless REBUILD_TILES=1)
require "json"
require_relative "stubs"
require_relative "lib"
module GameData; class MapMetadata; end; end

FLOOR = (ARGV[0] || "1").to_i
IDS = { 1 => 145, 2 => 146, 3 => 147 }
NAMES = { 1 => "Hideout Cave 1F", 2 => "Hideout Cave B1F", 3 => "Hideout Cave B2F" }
ID = IDS[FLOOR] or abort "no map id for floor #{FLOOR}"
NAME = NAMES[FLOOR]
src = JSON.parse(File.read(File.join(__dir__, "cave", "floor#{FLOOR}.json")))
W, H = src["w"], src["h"]
base = load_map(120)                      # Nazareth Caves: same tiles, music and settings
m = deep(base)
f = format("game/Data/Map%03d.rxdata", ID)
if File.exist?(f) && !ENV["REBUILD_TILES"]
  old = Marshal.load(File.binread(f))
  setv(m, data: iv(old, :data), width: iv(old, :width), height: iv(old, :height))
else
  cells = src["layers"].flatten
  t = iv(m, :data)
  t.instance_variable_set(:@d, [3, W, H, 3, W * H * 3].pack("l<5") + cells.pack("s<*"))
  setv(m, width: W, height: H)
end

b = iv(base, :events)
item_t = b.values.find { |e| iv(e, :name) == "Item POTION" }
exit_t = b.values.find { |e| iv(e, :name) == "Exit to Route 3" }   # sound, fade, transfer
evs = iv(m, :events)
evs.clear
add = lambda do |tmpl, name, x, y|
  e = deep(tmpl); id = evs.size + 1
  setv(e, id: id, name: name, x: x, y: y)
  evs[id] = e
  e
end
plain = lambda do |name, x, y, graphic, dir, lines, trigger = 0|
  e = add.(item_t, name, x, y)
  pg = iv(e, :pages)[0]
  list = lines.map { |l| cmd(101, 0, [l]) } + [cmd(0, 0, [])]
  setv(pg, trigger: trigger, list: list)
  setv(iv(pg, :graphic), character_name: graphic, direction: dir, pattern: 0)
  e
end

ITEMS = %i[POTION ESCAPEROPE SUPERPOTION REPEL ETHER MOONSTONE]
HIDDEN = %i[ETHER TINYMUSHROOM BIGMUSHROOM]   # (Mt. Moon's B1F has hidden mushrooms)
LOOKS = FLOOR == 3 ? ["NPC Zealot", "NPC Zealot Woman", "NPC Zealot", "NPC Zealot Woman"] : ["trainer_HIKER", "NPC Stonecutter", "trainer_RUINMANIAC", "NPC Apprentice", "Trainer_SHEPHERD", "NPC Stonecutter Woman", "trainer_BAKER"]
n_item = n_tr = n_lad = n_up = n_hid = 0
src["feat"].sort_by { |x, y, _| [y, x] }.each do |x, y, c|
  case c
  when "I"
    it = ITEMS[n_item % ITEMS.size]; n_item += 1
    e = add.(item_t, "Item #{it}", x, y)
    iv(iv(e, :pages)[0], :list).each { |cm| iv(cm, :parameters)[1] = "pbItemBall(:#{it})" if iv(cm, :code) == 111 }
  when "T"
    n_tr += 1
    plain.("Trainer spot #{n_tr}", x, y, LOOKS[(n_tr - 1) % LOOKS.size], [2, 4, 6, 8][n_tr % 4], [])
  when "L"
    n_lad += 1
    plain.("Ladder down #{n_lad}", x, y, "", 2, ["(This ladder goes down to the next floor. Not built yet.)"], 1)
  when "B"
    plain.("Leader spot", x, y, "Trainer_BIG MAN", 4, [])
  when "P"
    it = (@prize ||= %i[RARECANDY NUGGET]).shift
    e = add.(item_t, "Prize #{it}", x, y)
    iv(iv(e, :pages)[0], :list).each { |cm| iv(cm, :parameters)[1] = "pbItemBall(:#{it})" if iv(cm, :code) == 111 }
  when "U"
    n_up += 1
    plain.("Ladder up #{n_up}", x, y, "", 2, ["(Up)"], 1)
  when "H"
    it = HIDDEN[n_hid % HIDDEN.size]; n_hid += 1
    e = add.(item_t, "HiddenItem", x, y)
    iv(iv(e, :pages)[0], :list).each { |cm| iv(cm, :parameters)[1] = "pbItemBall(:#{it})" if iv(cm, :code) == 111 }
    iv(e, :pages).each { |pg| setv(iv(pg, :graphic), character_name: ""); setv(pg, through: true) }
  when "E"
    (FLOOR == 1 ? [x, x + 1] : [x]).each { |xx| plain.("Way out", xx, y, "", 2, ["(The way out. Not joined to a map yet.)"], 1) }
  end
end
# (keep Britain's moved events: only REBUILD_EVENTS=1 places them again from the design)
if File.exist?(f) && !ENV["REBUILD_EVENTS"]
  evs.replace(iv(Marshal.load(File.binread(f)), :events))
end
File.binwrite(f, Marshal.dump(m))

# ladders: a ladder down on one floor and the ladder up at the same spot on the floor below are a
# pair; you come out on the tile just below the other ladder, facing down
def go_to(ev, tmpl, map, x, y)
  list = deep(iv(iv(tmpl, :pages)[0], :list))
  list.each { |c| iv(c, :parameters).replace([0, map, x, y, 2, 1]) if iv(c, :code) == 201 }
  iv(c = list.find { |cc| iv(cc, :code) == 250 }, :parameters)[0].instance_variable_set(:@name, "Stairs") if list.find { |cc| iv(cc, :code) == 250 }
  pg = iv(ev, :pages)[0]
  setv(pg, list: list, trigger: 1)
end
IDS.each_cons(2) do |(fa, upper), (fb, lower)|
  fu = format("game/Data/Map%03d.rxdata", upper); fl = format("game/Data/Map%03d.rxdata", lower)
  next unless File.exist?(fu) && File.exist?(fl)
  mu = Marshal.load(File.binread(fu)); ml = Marshal.load(File.binread(fl))
  downs = iv(mu, :events).values.select { |e| iv(e, :name).start_with?("Ladder down") }
  ups = iv(ml, :events).values.select { |e| iv(e, :name).start_with?("Ladder up") }
  downs.each do |d|
    u = ups.min_by { |e| (iv(e, :x) - iv(d, :x)).abs + (iv(e, :y) - iv(d, :y)).abs }
    next unless u && (iv(u, :x) - iv(d, :x)).abs + (iv(u, :y) - iv(d, :y)).abs <= 2
    go_to(d, exit_t, lower, iv(u, :x), iv(u, :y) + 1)
    go_to(u, exit_t, upper, iv(d, :x), iv(d, :y) + 1)
  end
  File.binwrite(fu, Marshal.dump(mu)); File.binwrite(fl, Marshal.dump(ml))
end

infos = Marshal.load(File.binread("game/Data/MapInfos.rxdata"))
info = infos[ID] || deep(infos[120]).tap { |x| setv(x, order: infos.values.map { |i| iv(i, :order) }.max + 1) }
setv(info, name: NAME, parent_id: 84, expanded: false)   # (under Arbel Forest)
infos[ID] = info
File.binwrite("game/Data/MapInfos.rxdata", Marshal.dump(infos))
md = Marshal.load(File.binread("game/Data/map_metadata.dat"))
x = deep(md[120]); setv(x, id: ID, real_name: NAME)
md[ID] = x
File.binwrite("game/Data/map_metadata.dat", Marshal.dump(md))
pbs = "game/PBS/map_metadata.txt"
txt = File.read(pbs, encoding: "bom|utf-8")
txt = txt.gsub(/#-+\n\[#{ID}\][^\[]*/m, "").rstrip
blk = File.read(pbs, encoding: "bom|utf-8")[/\[120\][^\[]*/m].to_s.sub(/\A\[120\][^\n]*\n/, "").sub(/#-+\s*\z/, "").sub(/^Name = .*$/, "Name = #{NAME}").rstrip
File.write(pbs, "﻿" + txt + "\n#-------------------------------\n[#{ID}]   # #{NAME}\n" + blk + "\n")
s = Marshal.load(File.binread("game/Data/System.rxdata"))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite("game/Data/System.rxdata", Marshal.dump(s))
puts "#{NAME}: map #{ID} (#{W}x#{H}), #{n_tr} trainer spots, #{n_item} items, #{n_lad} ladders"
