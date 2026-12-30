# Tiberias Workers' Lodging (Britain, Dec 29): the small house right of the market had no inside. Made
# from the Freed Man's House layout (map 178) with the workers' mud-brick wall and straw floor, straw mats,
# a few tools, and the three workers from the build sheet. Door at Tiberias (41,33). Aborts if it exists.
require_relative "stubs"
D = "game/Data"; NAME = "Tiberias Workers' Lodging"; DOOR = [41, 33]
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def u(s) = s.to_s.dup.force_encoding("UTF-8")
infos = Marshal.load(File.binread("#{D}/MapInfos.rxdata"))
abort "#{NAME} already exists" if infos.values.any? { |i| u(iv(i, :name)) == NAME }
id = infos.keys.max + 1
m = Marshal.load(File.binread("#{D}/Map178.rxdata")); w, h = iv(m, :width), iv(m, :height)
t = iv(m, :data); a = t.d[20..].unpack("s<*")
at = ->(x, y, z) { z * w * h + y * w + x }
WALL = [[5536, 5537], [5544, 5545]]; FLOOR = [[5538, 5539], [5546, 5547]]   # Interior General rows 644-645
(5..13).each do |x|
  [3, 4].each { |y| a[at.(x, y, 0)] = WALL[y - 3][(x - 5) % 2] }
  (5..9).each { |y| a[at.(x, y, 0)] = FLOOR[(y - 5) % 2][(x - 5) % 2] }
  (3..9).each { |y| a[at.(x, y, 1)] = 0 unless y == 9 && (8..10).include?(x); a[at.(x, y, 2)] = 0 }
end
F = ->(r, c) { 384 + r * 8 + c }      # furniture rows 628-635
MAT = [F.(634, 0), F.(634, 1)]
[[5, 6], [5, 8], [11, 6], [11, 8], [8, 7]].each { |x, y| a[at.(x, y, 1)] = MAT[0]; a[at.(x + 1, y, 1)] = MAT[1] }
{ [7, 5] => F.(633, 6), [10, 5] => F.(633, 6), [13, 5] => F.(633, 7), [12, 5] => F.(633, 5), [13, 8] => F.(630, 7), [13, 7] => F.(629, 7) }.each { |(x, y), v| a[at.(x, y, 1)] = v }
t.d = t.d[0, 20] + a.pack("s<*")
evs = iv(m, :events); exit_ev = evs.values.find { |e| iv(e, :name) == "Exit" }
tmpl = evs.values.find { |e| iv(e, :name) == "Freed man" }
iv(exit_ev, :pages).each { |pg| iv(pg, :list).each { |c| iv(c, :parameters)[2, 2] = [DOOR[0], DOOR[1] + 1] if iv(c, :code) == 201 } }
def say(name, lines) = lines.each_with_index.map { |l, i| [101, i == 0 ? "\\b#{name}: #{l}" : "\\b#{l}"] }
def npc(tmpl, eid, name, x, y, char, dir, text, anim: true)
  e = set(dup(tmpl), id: eid, name: name, x: x, y: y); pg = iv(e, :pages)[0]
  set(iv(pg, :graphic), character_name: char, direction: dir)
  set(pg, move_type: 0, walk_anime: anim, step_anime: false, direction_fix: !anim)
  c0 = iv(pg, :list).find { |c| iv(c, :code) == 101 } || iv(pg, :list)[0]; tail = iv(pg, :list).last
  set(pg, list: text.map { |code, s| set(dup(c0), code: code, indent: 0, parameters: [s]) } + [tail])
  set(e, pages: [pg])
end
new = { 1 => exit_ev }
new[2] = npc(tmpl, 2, "Worker", 10, 6, "Em Man 1", 2, say("Worker", ["Ten men sleep in this one room.", "We build all day for Herod.\nThen we sleep. Then we build."]))
new[3] = npc(tmpl, 3, "Worker from Chorazin", 9, 8, "NPC 17", 6, say("Worker", ["I'm from Chorazin. Black stone town.", "Herod's men took a lot of us.", "Some work on the palace.\nSome work on the stadium."]))
new[4] = npc(tmpl, 4, "Sleeping worker", 5, 8, "NPC 21", 2, say("Worker", ["Zzz... one more stone... zzz..."]), anim: false)
set(exit_ev, id: 1); set(m, events: new)
File.binwrite(format("#{D}/Map%03d.rxdata", id), Marshal.dump(m))
info = dup(infos[178]); set(info, name: NAME, order: iv(infos[178], :order) + 1); infos[id] = info
File.binwrite("#{D}/MapInfos.rxdata", Marshal.dump(infos))
# door in Tiberias, copied from the Freed Man's House door
tib = Marshal.load(File.binread("#{D}/Map172.rxdata")); tev = iv(tib, :events)
fd = tev.values.find { |e| u(iv(e, :name)) == "Door: Freed Man's House" }
nd = set(dup(fd), id: tev.keys.max + 1, name: "Door: Workers' Lodging", x: DOOR[0], y: DOOR[1])
iv(nd, :pages).each { |pg| iv(pg, :list).each { |c| iv(c, :parameters)[1] = id if iv(c, :code) == 201 } }
tev[iv(nd, :id)] = nd; File.binwrite("#{D}/Map172.rxdata", Marshal.dump(tib))
# metadata (same as the other Tiberias houses)
pf = "game/PBS/map_metadata.txt"; s = File.read(pf, encoding: "UTF-8")
s.sub!("[182]   # Stadium Inside", "[#{id}]   # #{NAME}\nMapPosition = 2,17,15\n#-------------------------------\n[182]   # Stadium Inside") unless s.include?("[#{id}]")
File.write(pf, s)
module GameData; class MapMetadata; end; end
mf = "#{D}/map_metadata.dat"; md = Marshal.load(File.binread(mf)); n = dup(md[178]); n.instance_variable_set(:@id, id)
n.instance_variable_set(:@real_name, NAME) if n.instance_variable_defined?(:@real_name); md[id] = n; File.binwrite(mf, Marshal.dump(md))
puts "#{NAME} = map #{id}; door at Tiberias #{DOOR.join(',')}"
