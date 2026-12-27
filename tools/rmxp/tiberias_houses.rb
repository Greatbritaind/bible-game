# Tiberias house interiors and the Magdala additions (Britain's build sheet, Dec 26; project doc
# claude/tiberias-magdala-houses.md). Each Tiberias room is a copy of a Magdala room (20x15, Interior
# tileset, exit at 9,10) for her to redecorate: houses copy the salt merchant's/Mary's/fisherman's
# rooms, shops copy the jar maker's workshop, the garden shed copies the salt storeroom. Doors use
# Magdala's door event (door animation). Not built: T1 settler family and T6 workers' lodging, whose
# houses she gave blank walls (no door). Re-runnable: keeps map and event ids.
require_relative "stubs"
module GameData; class Item; end; class MapMetadata; end; end
D = "game/Data"; P = "game/PBS"; TIB = 172
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
def u(s) = s.to_s.dup.force_encoding("UTF-8")
$tmpl = iv(load_map(156), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
$cmd0 = iv(iv($tmpl, :pages)[0], :list)[0]; $mv0 = iv(iv(iv($tmpl, :pages)[0], :move_route), :list).last
def cmd(code, ind, prm) = set(dup($cmd0), code: code, indent: ind, parameters: prm)
# boxes: "line1\nline2" per box; name on the first box, colour code on every box
def say(name, col, boxes, ind = 0)
  boxes.each_with_index.flat_map do |b, n|
    l1, l2 = b.split("\n", 2)
    [cmd(101, ind, [(n == 0 && name ? "\\#{col}#{name}: " : "\\#{col}") + l1])] + (l2 ? [cmd(401, ind, [l2])] : [])
  end
end
DIRS = { down: 2, left: 4, right: 6, up: 8 }
def page(list, char: "", dir: :down, trigger: 0, self_a: false)
  pg = dup(iv($tmpl, :pages)[0])
  set(iv(pg, :condition), switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: self_a, self_switch_ch: "A")
  set(iv(pg, :graphic), character_name: char, character_hue: 0, direction: DIRS[dir], pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  set(iv(pg, :move_route), repeat: true, skippable: false, list: [dup($mv0)])
  set(pg, move_type: 0, move_speed: 3, move_frequency: 3, walk_anime: true, step_anime: false, direction_fix: false,
          through: false, always_on_top: false, trigger: trigger, list: list + [cmd(0, 0, [])])
end
def npc(name, x, y, char, dir, list) = [name, x, y, [page(list, char: char, dir: dir)]]
def gift_npc(name, x, y, char, dir, first, item, after)
  [name, x, y, [page(first + [cmd(355, 0, ["pbReceiveItem(:#{item})"]), cmd(123, 0, ["A", 0])], char: char, dir: dir),
                page(after, char: char, dir: dir, self_a: true)]]
end
ITEMBALL = iv(load_map(163), :events).values.find { |e| u(iv(e, :name)) =~ /\AItem / }

# ---- the HERODCOIN key item (Relic Copper picture)
items = Marshal.load(File.binread("#{D}/items.dat"))
desc = "A small coin made in Tiberias. It shows a reed, not a face."
it = dup(items[:RIVERTICKET]); set(it, id: :HERODCOIN, real_name: "Herod's Coin", real_name_plural: "Herod's Coins", real_description: desc)
items[:HERODCOIN] = it; File.binwrite("#{D}/items.dat", Marshal.dump(items))
pf = "#{P}/items.txt"; raw = File.binread(pf); bom = raw.start_with?("\xEF\xBB\xBF".b)
tx = raw.force_encoding("UTF-8").sub(/\A\uFEFF/, ""); nl = tx.include?("\r\n") ? "\r\n" : "\n"
body = ["[HERODCOIN]", "Name = Herod's Coin", "NamePlural = Herod's Coins", "Pocket = 8", "Price = 0", "Flags = KeyItem", "Description = #{desc}", ""].join(nl)
re = /^\[HERODCOIN\][^\n]*\n(?:(?!\[|#-).*\n?)*/
tx = tx =~ re ? tx.sub(re) { body } : tx.rstrip + "#{nl}#-------------------------------#{nl}" + body
File.binwrite(pf, (bom ? "\xEF\xBB\xBF".b : "".b) + tx.b)
File.binwrite("game/Graphics/Items/HERODCOIN.png", File.binread("game/Graphics/Items/RELICCOPPER.png"))

# ---- the Tiberias rooms: [name, door on Tiberius, Magdala room to copy, people]
ROOMS = [
  ["Tiberias Lamp Shop", [33, 9], 165, [
    npc("Lamp maker", 9, 6, "Man 6", :down,
        say("Lamp maker", "b", ["Oil lamps! Clay ones, bronze ones.", "The palace buys a hundred a month.\nHerod likes his halls bright."]) +
        [cmd(355, 0, ["pbPokemonMart([:SUPERPOTION, :HYPERPOTION, :BURNHEAL, :FULLHEAL, :SUPERREPEL, :FIRESTONE])"])]),
    npc("Apprentice", 12, 7, "NPC 08", :left, say("Apprentice", "r", ["I trim the wicks all day.", "My fingers smell like olive oil!"]))]],
  ["Tiberias Mint Clerk's House", [36, 9], 162, [
    gift_npc("Clerk", 10, 6, "NPC 17", :down,
             say("Clerk", "b", ["I count coins for the king's mint.", "Herod's coins have a reed on them.\nNo faces. No people.",
                                "Our Law says not to make images.\nSo Herod keeps his coins plain.", "Here. Keep one. Every traveler\nshould carry a coin from Tiberias."]),
             "HERODCOIN", say("Clerk", "b", ["Caesar's coins have his face.\nYou'll see those down south."]))]],
  ["Tiberias Chuza's House", [58, 9], 161, [
    npc("Servant", 11, 5, "NPC 22", :down, say("Servant", "r", ["My master is Chuza.\nHe runs King Herod's household.", "Lady Joanna? She isn't home."]))]],
  ["Tiberias Market Hall", [35, 33], 165, [
    npc("Glass seller", 6, 6, "aMarket Vendor1", :down, say("Glass seller", "r", ["Glass from across the Great Sea!", "Hold it up. You can see right through it!"])),
    npc("Perfume seller", 9, 6, "NPC 21", :down, say("Perfume seller", "b", ["Nard, all the way from India.", "One jar costs a whole year of wages."])),
    npc("Fish seller", 12, 6, "aFisherman2", :down, say("Fish seller", "b", ["Salted fish from Magdala!", "Fresh up the road every week."]))]],
  ["Tiberias Freed Man's House", [44, 33], 164, [
    npc("Freed man", 11, 7, "NPC 13", :down, say("Freed man", "b", ["I was a slave once.", "Herod set me free, if I promised\nto live here in Tiberias.", "A free man in a new city.\nI'll take it."])),
    npc("Wife", 5, 6, "aWoman 1", :right, say("Wife", "r", ["We have our own door now.", "I open it ten times a day, just because."]))]],
  ["Tiberias Bath Keeper's House", [50, 35], 162, [
    gift_npc("Bath keeper", 10, 6, "NPC 10", :down,
             say("Bath keeper", "b", ["Hot water comes out of the ground\njust south of here, at Hammath.", "People soak in it to feel better.\nSore backs, stiff knees, all of it.", "Take this. It's good for what ails you."]),
             "FULLHEAL", say("Bath keeper", "b", ["You can see steam on the shore\non cold mornings!"])),
    npc("Girl", 5, 7, "NPC 05", :right, say("Girl", "r", ["Grandpa smells like eggs.", "He says that's the spring water."]))]],
  ["Tiberias Court Official's House", [58, 35], 161, [
    npc("Official", 11, 5, "NPC 19", :down, say("Official", "b", ["I serve at the king's court.", "Tiberias will be the finest city\nin all of Galilee.", "Sepphoris? Old news."])),
    npc("Daughter", 5, 7, "NPC 26", :right, say("Daughter", "r", ["Papa says I'll marry someone important.", "I'd rather catch Pokémon."])),
    npc("Servant boy", 13, 8, "NPC 02", :left, say("Servant", "b", ["Shh! The master is resting.", "Tiptoe, please."]))]],
  ["Tiberias Garden Shed", [37, 40], 163, [
    [:itemball, 11, 6, "HYPERPOTION"],
    ["Shed sign", 9, 4, [page(say(nil, "b", ["Rakes, shovels and one broken pot."]).each { |c| iv(c, :parameters)[0] = u(iv(c, :parameters)[0]).sub("\\b", "") })]]]]
]
infos = Marshal.load(File.binread("#{D}/MapInfos.rxdata"))
by_name = infos.to_h { |id, v| [u(iv(v, :name)), id] }
md = Marshal.load(File.binread("#{D}/map_metadata.dat"))
tib = load_map(TIB); tevs = iv(tib, :events)
door_tmpl = iv(load_map(156), :events)[315]
next_map = infos.keys.max
ROOMS.each do |name, (dx, dy), src, people|
  id = by_name[name] || (next_map += 1)
  room = load_map(src)
  exit_ev = dup(iv(room, :events).values.find { |e| iv(e, :name) == "Exit" })
  iv(exit_ev, :pages).each { |pg| iv(pg, :list).each { |c| iv(c, :parameters).replace([0, TIB, dx, dy + 1, 2, 1]) if iv(c, :code) == 201 } }
  evs = { 1 => set(exit_ev, id: 1) }
  people.each do |p|
    eid = evs.keys.max + 1
    if p[0] == :itemball
      e = dup(ITEMBALL); iv(iv(e, :pages)[0], :list).each { |c| iv(c, :parameters)[1] = "pbItemBall(:#{p[3]})" if iv(c, :code) == 111 }
      evs[eid] = set(e, id: eid, name: "Item #{p[3]}", x: p[1], y: p[2])
    else
      n, x, y, pages = p; evs[eid] = set(dup($tmpl), id: eid, name: n, x: x, y: y, pages: pages)
    end
  end
  set(room, events: evs)
  File.binwrite(mapfile(id), Marshal.dump(room))
  mi = infos[id] || set(dup(infos[173]), order: infos.values.map { |v| iv(v, :order) }.max + 1)
  infos[id] = set(mi, name: name, parent_id: TIB, expanded: false)
  e = dup(md[98]); set(e, id: id, real_name: name, town_map_position: [2, 17, 15]); md[id] = e
  # the door on Tiberius
  dn = "Door: #{name.sub('Tiberias ', '')}"
  old = tevs.find { |_, ev| iv(ev, :name) == dn }&.first
  did = old || tevs.keys.max + 1
  d = dup(door_tmpl); iv(d, :pages).each { |pg| iv(pg, :list).each { |c| iv(c, :parameters).replace([0, id, 9, 9, 8, 1]) if iv(c, :code) == 201 }
                                         set(iv(pg, :graphic), character_name: "doors11", pattern: 2, direction: 2) }   # Roman door opening (door_anims.rb)
  tevs[did] = set(d, id: did, name: dn, x: dx, y: dy)
  puts "#{id} #{name}: door #{dx},#{dy}, #{people.size} inside"
end
File.binwrite(mapfile(TIB), Marshal.dump(tib))
File.binwrite("#{D}/MapInfos.rxdata", Marshal.dump(infos))
File.binwrite("#{D}/map_metadata.dat", Marshal.dump(md))
pf = "#{P}/map_metadata.txt"; t = File.read(pf, encoding: "bom|utf-8")
ROOMS.each do |name, *|
  id = infos.find { |_, v| u(iv(v, :name)) == name }[0]
  next if t =~ /^\[#{format('%03d', id)}\]/
  t = t.rstrip + "\n#-------------------------------\n[#{format('%03d', id)}]   # #{name}\nMapPosition = 2,17,15\n"
end
File.write(pf, "\uFEFF" + t)

# ---- Magdala: one more person in five rooms (everyone already there stays)
MAG = { 157 => npc("Girl", 9, 20, "NPC 08", :right, say("Girl", "r", ["Look at the painted walls!", "Red, yellow and green.\nLike a garden inside!"])),
        162 => npc("Daughter", 5, 7, "NPC 23", :right, say("Daughter", "r", ["Papa weighs the salt twice.", "Salt is worth a lot of money!"])),
        163 => npc("Worker", 7, 8, "NPC 06", :up, say("Worker", "b", ["Forty jars... forty-one...", "Don't talk to me! I'll lose count!"])),
        165 => npc("Apprentice", 12, 8, "NPC 04", :up, say("Apprentice", "b", ["My first jars all cracked in the kiln.", "Now only half of them do!"])),
        166 => npc("Woman", 8, 6, "Women 4", :right, say("Woman", "r", ["So many stairs!", "The lookout says the view is worth it."])) }
MAG.each do |mid, (n, x, y, pages)|
  m = load_map(mid); evs = iv(m, :events)
  eid = evs.find { |_, e| u(iv(e, :name)) == "#{n} (sheet)" }&.first || evs.keys.max + 1
  evs[eid] = set(dup($tmpl), id: eid, name: "#{n} (sheet)", x: x, y: y, pages: pages)
  File.binwrite(mapfile(mid), Marshal.dump(m))
end
sf = "#{D}/System.rxdata"; sys = Marshal.load(File.binread(sf))
set(sys, magic_number: iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "Magdala: #{MAG.size} people added"
