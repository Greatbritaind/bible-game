# Magdala town (Dec 15), from the story chat's "Magdala (town), final layout" sheet, placed on Britain's map.
#   Insides (all new maps under Magdala, MapPosition 2,17,5):
#     ritual bath house (copy of Nazareth House 3 + the pool drawn by tools/sprites/magdala_props.py)
#     Mary's house (Nazareth House 5 + rug and lamps), the tower (ground floor + top room, grey stone like the synagogue),
#     the salt merchant's house (upstairs door) and his storeroom (the arch under the stairs),
#     a fisherman's family (Nazareth House 4), the jar maker's workshop (Nazareth House 3 + jars).
#   Outside: arrival lines, dock worker, fisherman, two travelers, tower sign, Mary's neighbor, six market sellers.
#   Synagogue (157): the Magdala Stone and an attendant.
#   Map: rain 10%. The jar maker's house had no door; a copy of the middle house's door is painted at (51,30).
#   The outside stairs to the salt merchant's door are made walkable (tiles 5481, 5489, only used here).
# Re-runnable: inside maps are rebuilt from their sources, and the events this script makes are replaced.
require_relative "stubs"
module GameData; class MapMetadata; end; end
D = "game/Data"; P = "game/PBS"; MAG = 156; SYN = 157
SW_ARRIVED = 91   # "Magdala arrival seen"
# "Supplies for the Road" (Luke 8:1-3): variable 39 = 1 asked, 2 parcel packed, 3 given to Chuza in Tiberias (not built yet)
V_SUPPLIES = 39; SW_BREAD = 92; SW_OIL = 93; SW_FISH = 94
def setvar(v, i = 0) = cmd(122, i, [V_SUPPLIES, V_SUPPLIES, 0, 0, v])
def banner(t, i = 0) = scr("pbQuestBanner(\"#{t}\", \"Supplies for the Road\") if defined?(pbQuestBanner)", i)

def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
def save_map(id, m) = File.binwrite(mapfile(id), Marshal.dump(m))
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))

mag = load_map(MAG)
$tmpl_event = iv(mag, :events).values.find { |e| iv(e, :name) == "Seal House sign" }
$cmd0 = iv(iv($tmpl_event, :pages)[0], :list)[0]
def cmd(code, ind, prm) = set(dup($cmd0), code: code, indent: ind, parameters: prm)
def say(t, i = 0) = cmd(101, i, [t])
def scr(s, i = 0) = cmd(355, i, [s])
# "a ▸ b" lines become boxes; the name goes on the very first box only.
def talk(col, name, *lines)
  bx = lines.flat_map { |l| l.split(/\s*▸\s*/) }
  bx.each_with_index.map { |t, i| say(i == 0 ? "\\#{col}#{name}: #{t}" : "\\#{col}#{t}") }
end
def more(col, *lines) = lines.flat_map { |l| l.split(/\s*▸\s*/) }.map { |t| say("\\#{col}#{t}") }
def narr(*lines) = lines.flat_map { |l| l.split(/\s*▸\s*/) }.map { |t| say(t) }

DIRS = { down: 2, left: 4, right: 6, up: 8 }
def page(list = [], char: "", dir: :down, trig: 0, sw: nil, ss: nil, var: nil, move: 0, through: nil, fix: false)
  pg = dup(iv($tmpl_event, :pages)[0])
  c = iv(pg, :condition)
  set(c, switch1_valid: !!sw, switch2_valid: false, variable_valid: false, self_switch_valid: !!ss)
  set(c, switch1_id: sw) if sw
  set(c, self_switch_ch: ss) if ss
  set(c, variable_valid: true, variable_id: var[0], variable_value: var[1]) if var
  set(iv(pg, :graphic), character_name: char, character_hue: 0, direction: DIRS[dir], pattern: 0, tile_id: 0,
                        opacity: 255, blend_type: 0)
  through = false if through.nil?
  mr = iv(pg, :move_route); term = iv(mr, :list).last
  set(mr, repeat: true, skippable: false, list: [term])
  set(pg, move_type: move, move_speed: 3, move_frequency: 3, walk_anime: true, step_anime: false,
          direction_fix: fix, through: through, always_on_top: false, trigger: trig, list: list + [cmd(0, 0, [])])
end
def npc(m, name, x, y, char, dir, list, **k) = make_event(m, name, x, y, [page(list, char: char, dir: dir, **k)])
def make_event(m, name, x, y, pages)
  evs = iv(m, :events); id = (evs.keys.max || 0) + 1
  e = dup($tmpl_event); set(e, id: id, name: name, x: x, y: y, pages: pages); evs[id] = e
end
def repoint(e, map, x, y, dir)
  iv(e, :pages).each { |pg| iv(pg, :list).each { |c| iv(c, :parameters)[1..4] = [map, x, y, dir] if iv(c, :code) == 201 } }
end
def ev_named(m, name) = iv(m, :events).values.find { |e| iv(e, :name) == name }

# ---- tile helpers
def tiles(m) = (s = iv(m, :data).d; [s[0, 20], s[20..].unpack("s<*"), *s[4, 12].unpack("l<3")])
def put_tiles(m, hdr, a) = iv(m, :data).d = hdr + a.pack("s<*")
def edit(m)
  hdr, a, w, h, _z = tiles(m)
  yield(->(x, y, l) { a[l * w * h + y * w + x] }, ->(x, y, l, t) { a[l * w * h + y * w + x] = t })
  put_tiles(m, hdr, a)
end
T = ->(row, col) { 384 + row * 8 + col }

# ---- maps
infos = Marshal.load(File.binread(File.join(D, "MapInfos.rxdata")))
def new_map(infos, name, src, parent = MAG)
  id = infos.find { |_, i| iv(i, :name) == name }&.first || begin
    n = [infos.keys.max + 1, 160].max; n += 1 while File.exist?(mapfile(n)) || infos[n]; n
  end
  info = dup(infos[src])
  set(info, name: name, parent_id: parent, expanded: false,
            order: infos[id] ? iv(infos[id], :order) : infos.values.map { |v| iv(v, :order) }.max + 1)
  infos[id] = info
  m = load_map(src)
  [id, m]
end
# Houses keep only their Exit (at 9,10); the Exit leads back out below the Magdala door.
def house(infos, name, src, door)
  id, m = new_map(infos, name, src)
  iv(m, :events).delete_if { |_, e| iv(e, :name) != "Exit" }
  repoint(ev_named(m, "Exit"), MAG, door[0], door[1] + 1, 2)
  [id, m]
end

DOORS = { bath: [23, 7], mary: [30, 7], tower: [52, 23], salt: [46, 28], store: [46, 30], fisher: [48, 30], jar: [51, 30] }
BATH,   bath   = house(infos, "Magdala Ritual Bath", 115, DOORS[:bath])
MARY,   mary   = house(infos, "Magdala Mary's House", 117, DOORS[:mary])
SALT,   salt   = house(infos, "Magdala Salt Merchant's House", 116, DOORS[:salt])
STORE,  store  = house(infos, "Magdala Salt Storeroom", 115, DOORS[:store])
FISHER, fisher = house(infos, "Magdala Fisherman's House", 117, DOORS[:fisher])
JAR,    jar    = house(infos, "Magdala Jar Maker's Workshop", 115, DOORS[:jar])
exit_tmpl = dup(ev_named(load_map(115), "Exit"))
TOWER,  tower  = new_map(infos, "Magdala Tower", 83)
TOP,    top    = new_map(infos, "Magdala Tower (Top)", 83, nil)
set(infos[TOP], parent_id: TOWER)
File.binwrite(File.join(D, "MapInfos.rxdata"), Marshal.dump(infos))

# ---------------------------------------------------------------- the tower: grey stone like the synagogue
# Room x 6..12, walls y 3..5, floor y 6..10; a dark doorway in the back wall (x 8..10) is the stairs.
WALL = [2612, 2620, 2628]; FLOOR = 1013; VOID = 542
DOORWAY = [[2587, 2588, 2589], [2595, 2596, 2597], [2603, 2604, 2605]]
[[tower, true], [top, false]].each do |m, ground|
  iv(m, :events).clear
  edit(m) do |_g, s|
    20.times { |x| 15.times { |y| s.(x, y, 0, VOID); s.(x, y, 1, 0); s.(x, y, 2, 0) } }
    (6..12).each do |x|
      (3..5).each { |y| s.(x, y, 0, FLOOR); s.(x, y, 1, WALL[y - 3]) }
      (6..10).each { |y| s.(x, y, 0, FLOOR) }
    end
    3.times { |r| 3.times { |c| s.(8 + c, 3 + r, 1, DOORWAY[r][c]) } }
    if ground
      [[8, 10, 1245], [9, 10, 1246], [10, 10, 1247], [8, 11, 1253], [9, 11, 1254], [10, 11, 1255]].each { |x, y, t| s.(x, y, 1, t) }
      s.(6, 6, 1, T[251, 0]); s.(6, 7, 1, T[252, 0])          # tall basket
      s.(12, 6, 1, T[252, 3]); s.(11, 6, 1, T[252, 4])        # jar, pots
    else
      s.(6, 6, 1, T[252, 2]); s.(7, 6, 1, T[252, 3])          # basket, jar
    end
  end
end
ex = dup(exit_tmpl); set(ex, id: 1, x: 9, y: 11); repoint(ex, MAG, DOORS[:tower][0], DOORS[:tower][1] + 1, 2)
iv(tower, :events)[1] = ex
stair = ->(m, name, to, x, y, dir) {
  e = dup(exit_tmpl); id = (iv(m, :events).keys.max || 0) + 1
  set(e, id: id, name: name, x: 9, y: 5); repoint(e, to, x, y, dir)
  iv(m, :events)[id] = e }
stair.(tower, "Stairs up", TOP, 9, 6, 2)
stair.(top, "Stairs down", TOWER, 9, 6, 2)
make_event(top, "Lookout", 12, 6, [
  page(talk("b", "Lookout", "I watch every boat that comes in. ▸ I saw yours too!",
            "Yesterday a boat came from Capernaum, ▸ full of people following the teacher.",
            "You climbed all the way up here? ▸ Take this.") +
       [scr("pbReceiveItem(:GREATBALL)"), cmd(123, 0, ["A", 0])], char: "aOld Man 1", dir: :up),
  page(talk("b", "Lookout", "From up here, you can see the whole lake. ▸ Even Tiberias, to the south."),
       char: "aOld Man 1", dir: :up, ss: "A"),
])

# ---------------------------------------------------------------- the ritual bath: a stone pool with steps
# Pool (4x3) at x 10..13, y 6..8: tiles at Interior General rows 294-296, cols 0-3.
edit(bath) do |_g, s|
  (3..6).each { |y| (11..14).each { |x| s.(x, y, 2, 0) } }      # wall hangings and the plant over the pool
  3.times { |r| 4.times { |c| s.(10 + c, 6 + r, 1, T[294 + r, c]); s.(10 + c, 6 + r, 2, 0) } }
end
pool_text = narr("Stone steps lead down into the water. ▸ People washed here before worship.")
3.times { |r| 4.times { |c| make_event(bath, "Bath pool", 10 + c, 6 + r, [page(dup(pool_text))]) } }
npc(bath, "Bath woman", 9, 7, "aWoman 2", :right,
    talk("r", "Woman", "This is our ritual bath. ▸ We wash here before going to the synagogue.",
         "It's how we get ready to worship God."))

# ---------------------------------------------------------------- Mary's house: a little nicer (rug, lamps)
edit(mary) do |_g, s|
  3.times { |r| 3.times { |c| s.(10 + c, 6 + r, 1, T[95 + r, c]) } }   # rug
  s.(5, 4, 2, T[228, 3]); s.(5, 5, 1, T[229, 3])                         # lamp stands
  s.(13, 6, 2, T[228, 3]); s.(13, 7, 1, T[229, 3])
end
make_event(mary, "Servant", 11, 5, [
  # Only after the Magdala Seal does she trust you with the supplies (keeps the order Asa -> parcel -> Tiberias).
  page([cmd(111, 0, [12, "$player.badges[3]"])] +
       talk("r", "Servant", "My mistress Mary left this morning. ▸ She went with the teacher and his friends.",
            "She was so sick for so long. ▸ Then he healed her. Now she won't leave his side.",
            "You're the one who beat Asa? ▸ Then you can be trusted with this.",
            "Mary left so fast, she forgot the supplies! ▸ You're a courier, aren't you?",
            "Get bread, oil and salted fish from the market. ▸ Here's her money.").map { |c| set(c, indent: 1) } +
       [setvar(1, 1), banner("Quest started", 1), cmd(0, 1, []), cmd(411, 0, [])] +
       talk("r", "Servant", "My mistress Mary left this morning. ▸ She went with the teacher and his friends.",
            "She was so sick for so long. ▸ Then he healed her. Now she won't leave his side.").map { |c| set(c, indent: 1) } +
       [cmd(0, 1, []), cmd(412, 0, [])], char: "Women 4", dir: :up),
  page([cmd(111, 0, [12, "$game_switches[#{SW_BREAD}] && $game_switches[#{SW_OIL}] && $game_switches[#{SW_FISH}]"])] +
       talk("r", "Servant", "You got it all! Thank you. ▸ Let me pack it up for the road.").map { |c| set(c, indent: 1) } +
       [scr("pbReceiveItem(:MARYSPARCEL)", 1)] +
       more("r", "They were heading south, to Tiberias. ▸ Joanna's husband works in Herod's palace there.",
            "Find Joanna. She'll know where they are.").map { |c| set(c, indent: 1) } +
       [setvar(2, 1), banner("Quest updated", 1), cmd(0, 1, []), cmd(411, 0, [])] +
       talk("r", "Servant", "Bread, oil and salted fish. ▸ The market is just down the hill.").map { |c| set(c, indent: 1) } +
       [cmd(0, 1, []), cmd(412, 0, [])], char: "Women 4", dir: :up, var: [V_SUPPLIES, 1]),
  page(talk("r", "Servant", "Find Joanna in Tiberias. ▸ She'll know where Mary and the others are."),
       char: "Women 4", dir: :up, var: [V_SUPPLIES, 2]),
  page(talk("r", "Servant", "You got Mary's supplies to them? ▸ You're a good courier!"),
       char: "Women 4", dir: :up, var: [V_SUPPLIES, 3]),
])

# ---------------------------------------------------------------- the salt merchant (upstairs) and his storeroom
edit(salt) do |_g, s|
  s.(4, 7, 1, T[251, 0]); s.(4, 8, 1, T[252, 0])              # sacks
  s.(5, 8, 1, T[252, 2]); s.(12, 8, 1, T[252, 3]); s.(13, 8, 1, T[252, 3]); s.(13, 7, 1, T[252, 4])
end
npc(salt, "Merchant", 10, 6, "Man 2", :down,
    talk("b", "Merchant", "Our salted fish goes everywhere. ▸ Across the Great Sea, even!",
         "Magdala's Greek name means ▸ \"fish-salting town.\""))
edit(store) do |g, s|
  (5..14).each { |x| (3..9).each { |y| s.(x, y, 2, 0); s.(x, y, 1, 0) if g.(x, y, 1) != VOID && y.between?(4, 8) } }
  [[5, 7], [6, 7], [13, 7]].each { |x, y| s.(x, y, 1, T[251, 0]); s.(x, y + 1, 1, T[252, 0]) }   # sacks
  [[5, 5], [6, 5], [7, 5], [11, 5], [12, 5], [13, 5]].each_with_index { |(x, y), i| s.(x, y, 1, T[252, i.even? ? 3 : 4]) }
  s.(12, 8, 1, T[252, 2])
end
ball = make_event(store, "Item SUPERPOTION", 11, 6, [
  page([cmd(111, 0, [12, "pbItemBall(:SUPERPOTION)"]), cmd(123, 1, ["A", 0]), cmd(0, 1, []), cmd(412, 0, [])], char: "Object ball"),
  page([], ss: "A", through: true),
])

# ---------------------------------------------------------------- the fisherman's family
npc(fisher, "Salter's wife", 5, 6, "aWoman 1", :right,
    talk("r", "Woman", "My husband smells like fish. ▸ Every day. Forever."))
npc(fisher, "Kid", 11, 7, "trainer_TUBER_M", :down,
    talk("b", "Boy", "Have you been to the Seal House? ▸ The floor is SO slippery!"), move: 1)
npc(fisher, "Grandmother", 8, 7, "trainer_ELDER_F", :left,
    talk("r", "Old woman", "Magdala was named for a tower. ▸ I've lived in its shadow my whole life."))

# ---------------------------------------------------------------- the jar maker's workshop
edit(jar) do |_g, s|
  (3..6).each { |y| (11..14).each { |x| s.(x, y, 2, 0) } }
  s.(10, 4, 1, T[251, 6]); s.(11, 4, 1, T[251, 7]); s.(10, 5, 1, T[252, 6]); s.(11, 5, 1, T[252, 7])  # another pot shelf
  (7..8).each { |y| s.(5, y, 2, 0) }                                                                # the tall basket
  [[5, 7], [5, 8], [6, 8], [7, 8], [12, 7], [13, 7], [13, 8], [12, 8], [11, 8]].each_with_index { |(x, y), i| s.(x, y, 1, T[252, i % 3 == 1 ? 4 : 3]) }
end
make_event(jar, "Jar maker", 9, 6, [
  page(talk("b", "Jar maker", "Need a jar? ▸ Every fish in Magdala needs one!",
            "Take one of my jars! ▸ ...Fine, take a Potion instead.") +
       [scr("pbReceiveItem(:POTION)"), cmd(123, 0, ["A", 0])], char: "Trainer_TENTMAKER", dir: :down),
  page(talk("b", "Jar maker", "A hundred jars a day. ▸ And the fishermen still want more!"),
       char: "Trainer_TENTMAKER", dir: :down, ss: "A"),
])

[[BATH, bath], [MARY, mary], [SALT, salt], [STORE, store], [FISHER, fisher], [JAR, jar], [TOWER, tower], [TOP, top]].each { |id, m| save_map(id, m) }

# ---------------------------------------------------------------- Magdala itself
MADE = ["Door: Ritual bath", "Door: Mary's house", "Door: Tower", "Door: Salt merchant", "Door: Storeroom",
        "Door: Fisherman", "Door: Jar maker", "Arrival trigger", "Dock worker", "Fisherman", "Traveler 1", "Traveler 2",
        "Tower sign", "Neighbor", "Mart", "Fish seller", "Salt seller", "Olive seller", "Bread seller", "Perfume seller"]
evs = iv(mag, :events)
evs.delete_if { |_, e| MADE.include?(iv(e, :name)) }
syn_door = ev_named(mag, "Synagogue door")
{ "Door: Ritual bath" => [:bath, BATH, 9, 9], "Door: Mary's house" => [:mary, MARY, 9, 9], "Door: Tower" => [:tower, TOWER, 9, 10],
  "Door: Salt merchant" => [:salt, SALT, 9, 9], "Door: Storeroom" => [:store, STORE, 9, 9],
  "Door: Fisherman" => [:fisher, FISHER, 9, 9], "Door: Jar maker" => [:jar, JAR, 9, 9] }.each do |name, (k, to, x, y)|
  d = dup(syn_door); id = evs.keys.max + 1
  set(d, id: id, name: name, x: DOORS[k][0], y: DOORS[k][1]); repoint(d, to, x, y, 8); evs[id] = d
end

edit(mag) do |g, s|
  3.times { |l| s.(51, 30, l, g.(48, 30, l)) }   # the jar maker's door, copied from the middle house
  s.(51, 24, 1, g.(36, 31, 1))                    # a sign by the tower door, like the Seal House sign
end

# Arrival: the first time you surf in through the channel (Route 6 comes in from the north).
make_event(mag, "Arrival trigger", 45, 1, [
  page([cmd(111, 0, [12, "$game_player.y >= 3 && $game_player.y <= 8 && $game_player.x >= 37 && $game_player.x <= 53"])] +
       narr("You can smell the salted fish from here.", "Welcome to Magdala.").map { |c| set(c, indent: 1) } +
       [cmd(121, 1, [SW_ARRIVED, SW_ARRIVED, 0]), cmd(0, 1, []), cmd(412, 0, []), cmd(106, 0, [4])], trig: 4, through: true),
  page([], sw: SW_ARRIVED, through: true),
])
npc(mag, "Dock worker", 42, 12, "Trainer_BIG MAN", :up,
    talk("b", "Dock worker", "Unload, salt, pack, ship. ▸ That's every day in Magdala."))
npc(mag, "Fisherman", 34, 18, "aFisherman2", :down,
    talk("b", "Fisherman", "The teacher's crowds come through here now. ▸ Thousands of people!",
         "Bread prices have doubled. ▸ Good for bakers, I guess."))
npc(mag, "Traveler 1", 42, 20, "Man 6", :right,
    talk("b", "Traveler", "The teacher sent us out two by two. ▸ We're heading to the next town."))
npc(mag, "Traveler 2", 43, 20, "aFarmer 2", :left,
    talk("b", "Traveler", "He told us to take nothing for the trip. ▸ No bread, no bag, no money!"))
npc(mag, "Tower sign", 51, 24, "", :down, narr("The tower of Magdala. ▸ The town is named after it."))
npc(mag, "Neighbor", 31, 8, "aWoman 1", :down,
    talk("r", "Neighbor", "Mary's paying for their food out of her own purse. ▸ Joanna and Susanna too!",
         "Joanna's husband works for Herod, ▸ over in Tiberias. Imagine that!"))
# every stall is a shop for its own trade (Britain, Dec 16): the general goods, then the fish seller's
# fishing balls, the salt seller's cures, the olive seller's "refills" (oil for lamps), the bread
# seller's food and drink, and the perfume seller's costly incense
MART = "pbPokemonMart([:POKEBALL, :GREATBALL, :POTION, :SUPERPOTION, :HYPERPOTION, :REVIVE, :AWAKENING, :ESCAPEROPE, :SUPERREPEL])"
FISH_MART = "pbPokemonMart([:NETBALL, :DIVEBALL])"
SALT_MART = "pbPokemonMart([:ANTIDOTE, :FULLHEAL, :BURNHEAL, :PARALYZEHEAL])"
OLIVE_MART = "pbPokemonMart([:ETHER, :ELIXIR])"
BREAD_MART = "pbPokemonMart([:FRESHWATER, :MOOMOOMILK, :ORANBERRY, :SITRUSBERRY])"
PERFUME_MART = "pbPokemonMart([:SEAINCENSE, :ROSEINCENSE, :ROCKINCENSE, :ODDINCENSE, :LUCKINCENSE, :PUREINCENSE])"
npc(mag, "Mart", 18, 21, "aWoman 2", :down, talk("r", "Seller", "Welcome! Everything a traveler needs.") + [scr(MART)])
make_event(mag, "Fish seller", 21, 21, [
  page(talk("b", "Fish seller", "Salted fish! Fresh salted fish! ▸ ...Well, salted, anyway.") + [scr(FISH_MART)], char: "aMarket Vendor1"),
  page(talk("b", "Fish seller", "For Mary's trip? Here's my best fish. ▸ No charge. Tell her Magdala is proud of her.") + narr("You got the salted fish.") + [cmd(121, 0, [SW_FISH, SW_FISH, 0])], char: "aMarket Vendor1", var: [V_SUPPLIES, 1]),
  page(talk("b", "Fish seller", "Salted fish! Fresh salted fish! ▸ ...Well, salted, anyway.") + [scr(FISH_MART)], char: "aMarket Vendor1", sw: SW_FISH),
])
npc(mag, "Salt seller", 24, 21, "Market Vendor2", :down,
    talk("r", "Salt seller", "Salt from the Dead Sea. ▸ A pinch of it makes anything taste better.") + [scr(SALT_MART)])
make_event(mag, "Olive seller", 18, 25, [
  page(talk("b", "Olive seller", "Olives and olive oil! ▸ For lamps, for cooking, for everything.") + [scr(OLIVE_MART)], char: "Man 2"),
  page(talk("b", "Olive seller", "Oil for Mary? Take it, no charge. ▸ She'd do the same for anyone.") + narr("You got a jar of olive oil.") + [cmd(121, 0, [SW_OIL, SW_OIL, 0])], char: "Man 2", var: [V_SUPPLIES, 1]),
  page(talk("b", "Olive seller", "Olives and olive oil! ▸ For lamps, for cooking, for everything.") + [scr(OLIVE_MART)], char: "Man 2", sw: SW_OIL),
])
make_event(mag, "Bread seller", 21, 25, [
  page(talk("r", "Bread seller", "Bread's twice the price today. ▸ Blame the teacher's crowds. They eat a lot!") + [scr(BREAD_MART)], char: "Women 4"),
  page(talk("r", "Bread seller", "For Mary? No charge. ▸ She fed half this town when times were hard.") + narr("You got the bread.") + [cmd(121, 0, [SW_BREAD, SW_BREAD, 0])], char: "Women 4", var: [V_SUPPLIES, 1]),
  page(talk("r", "Bread seller", "Bread's twice the price today. ▸ Blame the teacher's crowds. They eat a lot!") + [scr(BREAD_MART)], char: "Women 4", sw: SW_BREAD),
])
npc(mag, "Perfume seller", 24, 25, "trainer_SPICETRADER", :down,
    talk("r", "Perfume seller", "Spices and perfume, from far away. ▸ Some women buy them to anoint the dead.") + [scr(PERFUME_MART)])

# ---------------------------------------------------------------- a busier town (Dec 15): people walking around
# [name, x, y, sprite, facing, color, speaker, lines, walks?]
BUSY = [
  # the market
  ["Shopper", 20, 23, "trainer_VENDOR_F", :down, "r", "Shopper", ["Fish, salt, bread... ▸ I always forget something!"], true],
  ["Market boy", 24, 23, "NPC Apprentice", :left, "b", "Boy", ["Mom said to stay close. ▸ But the market is so big!"], true],
  ["Basket woman", 22, 27, "trainer_WEAVER", :up, "r", "Woman", ["The crowds bought all the bread. ▸ I'll try again tomorrow."], true],
  ["Tyre merchant", 27, 22, "Trainer_TENTMAKER", :left, "b", "Merchant", ["I came all the way from Tyre. ▸ Magdala fish sells well there!"], true],
  ["Lillipup", 19, 27, "Followers/LILLIPUP", :down, nil, "Lillipup", ["Yip! Yip!"], true],
  # the docks and the beach
  ["Dock worker 2", 39, 13, "NPC_ProfBirch", :right, "b", "Dock worker", ["Heavy jars, heavy nets. ▸ My back hurts already!"], true],
  ["Pier fisherman", 44, 16, "Trainer_FISHERMAN", :down, "b", "Fisherman", ["The fish are biting today. ▸ Too bad I'm stuck unloading."], true],
  ["Boatman", 49, 10, "Trainer_OLD FISHERMAN", :up, "b", "Boatman", ["Need a ride? ▸ Sorry, my boat is full of fish."], true],
  ["Shell girl", 33, 14, "trainer_LASS", :down, "r", "Girl", ["I'm looking for shells. ▸ I found a fish bone instead."], true],
  ["Wingull", 39, 21, "Followers/WINGULL", :left, nil, "Wingull", ["Wiiing!"], true],
  ["Beach woman 1", 34, 20, "NPC Stonecutter Woman", :right, "r", "Woman", ["Mary was sick for years. Now she's well! ▸ Everyone is talking about it."], false],
  ["Beach woman 2", 35, 20, "Market Vendor2", :left, "r", "Woman", ["My cousin walked here from Capernaum ▸ just to hear the teacher."], false],
  # around town
  ["Rainy woman", 26, 14, "NPC Tirzah", :down, "r", "Woman", ["Rain makes the salt clump. ▸ Everyone's grumpy on rainy days."], true],
  ["Seal House fan", 28, 25, "trainer_BAKER", :down, "b", "Man", ["I tried the Seal House floor once. ▸ I slid right out the door!"], true],
  ["Chasing boy", 41, 26, "trainer_TUBER_M", :right, "b", "Boy", ["You can't catch me!"], true],
  ["Chasing girl", 39, 27, "trainer_LITTLEGIRL1", :right, "r", "Girl", ["He always runs away! ▸ No fair!"], true],
  ["Tower grandma", 48, 25, "trainer_ELDER_F", :down, "r", "Old woman", ["My grandson keeps watch in the tower. ▸ He sees every boat come home."], true],
]
# Taken out Dec 15 (too crowded): the market old man, the salt hauler, the shepherd.
iv(mag, :events).delete_if { |_, e| ["Market old man", "Salt hauler", "Shepherd"].include?(iv(e, :name)) }
BUSY.each do |name, x, y, char, dir, col, who, lines, walks|
  iv(mag, :events).delete_if { |_, e| iv(e, :name) == name }
  list = col ? talk(col, who, *lines) : narr(*lines.map { |l| "#{who}: #{l}" })
  npc(mag, name, x, y, char, dir, list, move: walks ? 1 : 0)
end
# The net mender on the dock (the Good Rod now comes from Asa, after the Magdala Seal).
iv(mag, :events).delete_if { |_, e| iv(e, :name) == "Net mender" }
make_event(mag, "Net mender", 47, 12, [
  page(talk("b", "Fisherman", "We brought in two boats full this morning. ▸ The salters will be busy!") +
       [cmd(111, 0, [12, "$bag.has?(:GOODROD)"])] +
       more("b", "Wooper love the shallow water by the docks. ▸ Keep your line in close!").map { |c| set(c, indent: 1) } +
       [cmd(0, 1, []), cmd(411, 0, [])] +
       more("b", "Asa at the Seal House has the best rod in town. ▸ Beat him, and maybe he'll share it!").map { |c| set(c, indent: 1) } +
       [cmd(0, 1, []), cmd(412, 0, [])], char: "aFisherman2", dir: :up),
])
save_map(MAG, mag)

# ---------------------------------------------------------------- the synagogue: the Magdala Stone and an attendant
syn = load_map(SYN)
iv(syn, :events).delete_if { |_, e| ["Magdala Stone", "Attendant"].include?(iv(e, :name)) }
edit(syn) { |_g, s| s.(11, 20, 1, T[294, 5]) }
npc(syn, "Magdala Stone", 11, 20, "", :down,
    narr("A carved stone with a seven-branched lampstand. ▸ Like the great lampstand in the Temple.",
         "A stone just like this was found here in Magdala in 2009."))
npc(syn, "Attendant", 13, 21, "aOld Scribe", :left,
    talk("b", "Attendant", "The teacher taught in synagogues ▸ all over Galilee.",
         "Maybe even in this one. ▸ Wouldn't that be something?"))
save_map(SYN, syn)

# ---------------------------------------------------------------- tilesets: the new props are solid; the outside stairs walk
tsf = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(tsf))
fix = ->(ts, ids, v) {
  t = iv(ts, :passages); hdr = t.d[0, 20]; a = t.d[20..].unpack("s<*"); ids.each { |i| a[i] = v }; t.d = hdr + a.pack("s<*") }
fix.(tss[3], (0..2).flat_map { |r| (0..3).map { |c| T[294 + r, c] } } + [T[294, 5]], 15)
fix.(tss[1], [5481, 5489], 0)
File.binwrite(tsf, Marshal.dump(tss))

# ---------------------------------------------------------------- switch name, metadata (rain, map positions)
sy = Marshal.load(File.binread(File.join(D, "System.rxdata")))
iv(sy, :switches)[SW_ARRIVED] = "Magdala arrival seen"
{ SW_BREAD => "Mary's bread", SW_OIL => "Mary's oil", SW_FISH => "Mary's fish" }.each { |k, v| iv(sy, :switches)[k] = v }
iv(sy, :variables)[V_SUPPLIES] = "Quest: Supplies for the Road"
set(sy, magic_number: iv(sy, :magic_number) + 1)
File.binwrite(File.join(D, "System.rxdata"), Marshal.dump(sy))

md = Marshal.load(File.binread(File.join(D, "map_metadata.dat")))
set(md[MAG], weather: [:Rain, 10])
NEW = [[BATH, "Magdala Ritual Bath"], [MARY, "Magdala Mary's House"], [SALT, "Magdala Salt Merchant's House"],
       [STORE, "Magdala Salt Storeroom"], [FISHER, "Magdala Fisherman's House"], [JAR, "Magdala Jar Maker's Workshop"],
       [TOWER, "Magdala Tower"], [TOP, "Magdala Tower (Top)"]]
NEW.each { |id, name| md[id] = set(dup(md[SYN]), id: id, real_name: name) }
File.binwrite(File.join(D, "map_metadata.dat"), Marshal.dump(md))
pf = File.join(P, "map_metadata.txt"); bom = File.binread(pf, 3) == "\xEF\xBB\xBF".b
s = File.read(pf, encoding: "bom|utf-8")
put = ->(key, body) { re = /^\[#{key}\][^\n]*\r?\n(?:(?!\[|#-).*\n?)*/; s = s =~ re ? s.sub(re) { body } : s.rstrip + "\n#-------------------------------\n" + body }
put.("156", "[156]   # Magdala\nName = Magdala\nMapPosition = 2,17,5\nOutdoor = true\nShowArea = true\nWeather = Rain,10\nBattleBack = field\n")
NEW.each { |id, name| put.(format("%03d", id), format("[%03d]   # %s\nMapPosition = 2,17,5\n", id, name)) }
File.write(pf, (bom ? "﻿" : "") + s)

puts NEW.map { |id, n| "#{id} #{n}" }

# ---------------------------------------------------------------- Mary's Parcel (key item; the Parcel's picture for now)
module GameData; class Item; end; end
items = Marshal.load(File.binread(File.join(D, "items.dat")))
it = dup(items[:PARCEL])
{ id: :MARYSPARCEL, real_name: "Mary's Parcel", real_name_plural: "Mary's Parcels",
  real_description: "Bread, oil and salted fish, packed for the teacher's group." }.each { |k, v| it.instance_variable_set(:"@#{k}", v) }
items[:MARYSPARCEL] = it
File.binwrite(File.join(D, "items.dat"), Marshal.dump(items))
pf = File.join(P, "items.txt"); raw = File.binread(pf); bom = raw.start_with?("\xEF\xBB\xBF".b)
t = raw.force_encoding("UTF-8").sub(/\A\uFEFF/, ""); nl = t.include?("\r\n") ? "\r\n" : "\n"
body = ["[MARYSPARCEL]", "Name = Mary's Parcel", "NamePlural = Mary's Parcels", "Pocket = 8", "Price = 0", "Flags = KeyItem",
        "Description = Bread, oil and salted fish, packed for the teacher's group.", ""].join(nl)
re = /^\[MARYSPARCEL\][^\n]*\n(?:(?!\[|#-).*\n?)*/
t = t =~ re ? t.sub(re) { body } : t.rstrip + "#{nl}#-------------------------------#{nl}" + body
File.binwrite(pf, (bom ? "\xEF\xBB\xBF".b : "".b) + t.b)
icon = "game/Graphics/Items/MARYSPARCEL.png"
File.binwrite(icon, File.binread("game/Graphics/Items/PARCEL.png")) unless File.exist?(icon)
