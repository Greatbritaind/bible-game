# Nain, the Quiet Town (Luke 7:11-17): the funeral, the old man's house, the miracle at the gate, and the town after.
# From Britain's Nain build sheet (Nov 30). Builds on Britain's Nain map (126) and makes its insides:
#   old man's house, widow's house, feast house (copies of Cana houses), synagogue down/up (copy of Cana's),
#   and the tombs (a piece of the Nazareth Caves).
# Phases: 1 the funeral (75 off, 71 off), 2 the miracle (75 on, 71 off), 3 after (71 on).
# Safe to run again: the inside maps are rebuilt from their sources and Nain's built events are replaced.
# Usage: ruby tools/rmxp/nain_build.rb game
require_relative "stubs.rb"
module GameData; class MapMetadata; end; class Encounter; end; end
G = ARGV[0] or abort "usage: nain_build.rb GAME_DIR"
D = File.join(G, "Data"); P = File.join(G, "PBS")
NAIN = 126; ROUTE4 = 125
SW_ARRIVED = 71   # "Nain arrival seen": on at the end of the gate scene
V_TOMB = 38       # "Nain tomb": 1 the old man asked you to ready the tomb, 2 it's ready, 3 you told him
SW_MIRACLE = 75   # "Nain miracle happened": on when the old man sends you out (72 is the Zealots quest)
SW_KEEPER = 77    # "Nain tomb keeper let you in": the man at the tomb stairs stepped aside
# Britain's bier (art/bier.png -> Graphics/Characters/Bier.png, a 96x96 frame; "Bier empty" after the miracle).
# It's drawn from the bottom row of the 3x3 block so it sits over the top carriers and under the bottom ones.
SPRITE = { old: "aOld Man 1", mother: "aWoman 2", son: "Man 2" }

def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
def save_map(id, m) = File.binwrite(mapfile(id), Marshal.dump(m))
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o

# ---------------------------------------------------------------- event commands
$cmd0 = iv(iv(iv(load_map(ROUTE4), :events).values.first, :pages)[0], :list)[0]
def cmd(code, ind, prm) = set(Marshal.load(Marshal.dump($cmd0)), code: code, indent: ind, parameters: prm)
def say(t, i = 0) = cmd(101, i, [t])
def scr(s, i = 0) = cmd(355, i, [s])
def wait(f, i = 0) = cmd(106, i, [f])
def ss_on(i = 0) = cmd(123, i, ["A", 0])
def sw_on(id, i = 0) = cmd(121, i, [id, id, 0])
def erase = cmd(214, 0, [])
def move_wait = cmd(210, 0, [])
def transfer(map, x, y, dir, fade = 0) = cmd(201, 0, [0, map, x, y, dir, fade])
# Boxes: the first gets the name, the rest just the color. "*text" = narrator box (no name, no color).
def boxes(col, name, *lines)
  lines.each_with_index.map { |l, i| say(i == 0 && name ? "\\#{col}#{name}: #{l}" : "\\#{col}#{l}") }
end
def narr(*lines) = lines.map { |l| say(l) }

# ---------------------------------------------------------------- event pages
$tmpl_event = iv(load_map(NAIN), :events)[1] || iv(load_map(ROUTE4), :events).values.first
DIRS = { down: 2, left: 4, right: 6, up: 8 }
def page(list = [], char: "", dir: :down, tile: 0, trig: 0, sw: nil, sw2: nil, ss: nil, var: nil, move: 0, through: nil,
         step: false, fix: false, speed: 3, freq: 3, route: nil)
  pg = Marshal.load(Marshal.dump(iv($tmpl_event, :pages)[0]))
  c = iv(pg, :condition)
  set(c, switch1_valid: !!sw, switch2_valid: !!sw2, variable_valid: false, self_switch_valid: !!ss)
  set(c, switch1_id: sw) if sw
  set(c, switch2_id: sw2) if sw2
  set(c, self_switch_ch: ss) if ss
  set(c, variable_valid: true, variable_id: var[0], variable_value: var[1]) if var
  set(iv(pg, :graphic), character_name: char, character_hue: 0, direction: DIRS[dir] || dir, pattern: 0, tile_id: tile,
                        opacity: 255, blend_type: 0)
  through = (char.empty? && tile == 0) if through.nil?
  mr = iv(pg, :move_route); term = iv(mr, :list).last
  mk = ->(code) { set(Marshal.load(Marshal.dump(term)), code: code, parameters: []) }
  set(mr, repeat: true, skippable: false, list: (route || []).map { |c| mk.(c) } + [term])
  move = 3 if route
  set(pg, move_type: move, move_speed: speed, move_frequency: freq, walk_anime: true, step_anime: step,
          direction_fix: fix, through: through, always_on_top: false, trigger: trig, list: list + [cmd(0, 0, [])])
end
def hidden(**k) = page([], **k)
def make_event(m, name, x, y, pages)
  evs = iv(m, :events); id = (evs.keys.max || 0) + 1
  e = Marshal.load(Marshal.dump($tmpl_event))
  set(e, id: id, name: name, x: x, y: y, pages: pages)
  evs[id] = e
end
# Shown only in phase 1 / phase 2 / phase 3
def p1(*pages) = pages + [hidden(sw: SW_MIRACLE)]
def p2(pg) = [hidden, set(pg, condition: set(iv(pg, :condition), switch1_valid: true, switch1_id: SW_MIRACLE)), hidden(sw: SW_ARRIVED)]
def p3(*pages) = [hidden] + pages

# A door (sound, short fade, transfer), the same steps as Britain's doors but without a door picture.
$door_list = iv(iv(iv(load_map(86), :events)[11], :pages)[0], :list)
def door_page(map, x, y, dir, **k)
  list = Marshal.load(Marshal.dump($door_list))[0...-1]
  list.each { |c| set(c, parameters: [0, map, x, y, dir, 1]) if iv(c, :code) == 201 }
  page(list, trig: 1, **k)
end

# ---------------------------------------------------------------- inside maps
infos = Marshal.load(File.binread(File.join(D, "MapInfos.rxdata")))
def find_map(infos, name) = infos.find { |_, i| iv(i, :name) == name }&.first
def new_map(infos, name, src, parent = NAIN)
  id = find_map(infos, name) || begin
    n = infos.keys.max + 1; n += 1 while File.exist?(mapfile(n)); n
  end
  info = Marshal.load(Marshal.dump(infos[src]))
  set(info, name: name, parent_id: parent, order: infos[id] ? iv(infos[id], :order) : infos.values.map { |v| iv(v, :order) }.max + 1)
  infos[id] = info
  [id, load_map(src)]
end
def keep_events(m, *names) = iv(m, :events).delete_if { |_, e| !names.include?(iv(e, :name)) }
def ev_named(m, name) = iv(m, :events).values.find { |e| iv(e, :name) == name }
def repoint(e, map, x, y, dir)
  iv(e, :pages).each { |pg| iv(pg, :list).each { |c| (p = iv(c, :parameters))[1..4] = [map, x, y, dir] if iv(c, :code) == 201 } }
end

OLD_HOUSE, old_m = new_map(infos, "Nain Old Man's House", 98)
WIDOW_HOUSE, widow_m = new_map(infos, "Nain Widow's House", 102)
FEAST_HOUSE, feast_m = new_map(infos, "Nain Feast House", 101)
SYN_DOWN, syn_m = new_map(infos, "Nain Synagogue (Down)", 96)
SYN_UP, synup_m = new_map(infos, "Nain Synagogue (Up)", 97, nil)
TOMBS, tombs_m = new_map(infos, "Nain Tombs", 120)
set(infos[SYN_UP], parent_id: SYN_DOWN)

# --- the old man's house: he goes in first, sits you by the fire, tells about the funeral and Elisha,
# then asks you to get the tomb ready. When you come back and tell him it's ready, the shouting starts.
# The fire is the oven on the back wall at (7,4). You sit at (6,5); he sits at (8,5).
# He won't let you leave in the rain until he's given you the job.
keep_events(old_m, "Exit", "EV003", "EV004")
exit_ev = ev_named(old_m, "Exit")
repoint(exit_ev, NAIN, 9, 31, 2)
out_page = iv(exit_ev, :pages)[0]
out_page2 = Marshal.load(Marshal.dump(out_page))
set(iv(out_page, :condition), variable_valid: true, variable_id: V_TOMB, variable_value: 1)
set(iv(out_page2, :condition), switch1_valid: true, switch1_id: SW_MIRACLE)
set(exit_ev, pages: [
  page(boxes("b", "Old man", "Stay, child! It's pouring out there.", "Come, sit by the fire.") +
       [scr("pbMoveRoute($game_player, [PBMoveRoute::UP])"), move_wait], trig: 1),
  out_page, out_page2,
])
ind = ->(cmds) { cmds.map { |c| set(c, indent: c.instance_variable_get(:@indent) + 1) } }
report = boxes("b", "Old man", "You cleared the tomb? Thank you, child.", "Now she can lay him to rest.") +
  [wait(30), scr("pbSEPlay(\"Exclaim\")"), scr("$game_screen.start_shake(4, 6, 30)"), wait(20),
   scr("pbMoveRoute(get_self, [PBMoveRoute::TURN_DOWN])"), wait(10)] +
  boxes("b", "Old man", "What's all that shouting?", "Go! Go and see what's happening!") +
  [cmd(122, 0, [V_TOMB, V_TOMB, 0, 0, 3]), sw_on(SW_MIRACLE),
   scr("pbQuestBanner(\"Quest updated\", \"The Quiet Town\") if defined?(pbQuestBanner)")]
old_man = make_event(old_m, "Old man", 9, 7, [
  page([scr("$game_screen.start_tone_change(Tone.new(0, 0, 0, 0), 0)"), wait(10),
        scr("pbMoveRoute(get_self, [PBMoveRoute::TURN_DOWN])"), wait(6)] +
       boxes("b", "Old man", "Sit, sit. Dry off by the fire.") +
       [scr("pbMoveRoute(get_self, [PBMoveRoute::UP, PBMoveRoute::UP, PBMoveRoute::LEFT, PBMoveRoute::TURN_LEFT])"), move_wait, ss_on],
       char: SPRITE[:old], dir: :up, trig: 3),
  page(boxes("b", "Old man", "Come, sit by the fire.", "Warm your hands."), char: SPRITE[:old], dir: :left, ss: "A"),
  page(boxes("b", "Old man", "The tombs are up the stairs by the well.", "Please hurry, before they get there."),
       char: SPRITE[:old], dir: :down, var: [V_TOMB, 1]),
  page(report, char: SPRITE[:old], dir: :down, var: [V_TOMB, 2]),
  page(boxes("b", "Old man", "Go on! Go and see what's happening!"), char: SPRITE[:old], dir: :down, sw: SW_MIRACLE),
  page(boxes("b", "Old man", "\"No prophets anymore,\" I said.", "What a foolish old man I am.", "A great prophet has come to us!"),
       char: SPRITE[:old], dir: :down, sw: SW_ARRIVED),
])
OLD_ID = iv(old_man, :id)
# The seat by the fire: stepping next to the oven sits you down, and he starts talking.
sit = "pbMoveRoute($game_player, ($game_player.x < 6 ? [PBMoveRoute::RIGHT] : $game_player.x > 6 ? [PBMoveRoute::LEFT] : []) + [PBMoveRoute::TURN_RIGHT])"
story = [cmd(111, 0, [12, "$game_self_switches[[#{OLD_HOUSE}, #{OLD_ID}, \"A\"]]"])] +
  ind.([scr(sit), move_wait, scr("e = $game_map.events[#{OLD_ID}]; e.moveto(8, 5); e.turn_left"), wait(20)] +
       narr("You sit down by the warm fire.") +
       boxes("b", "Old man", "That crowd out there is a funeral.", "The widow's only son died this morning.") +
       boxes("b", "Old man", "Her husband died last year.", "Now her boy is gone too.") +
       boxes("b", "Old man", "They're carrying him out to the tombs.", "The flutes and mourners walk with her.") +
       boxes("b", "Old man", "The whole town goes, so she isn't alone.", "I'm too old to walk with them now.") +
       boxes("b", "Old man", "Long ago, a mother at Shunem lost her son.", "That's just over that hill.") +
       boxes("b", "Old man", "The prophet Elisha prayed,", "and God gave the boy his life back.") +
       boxes("b", "Old man", "But there are no prophets like that anymore.", "Not for a long, long time.") +
       [wait(20)] +
       boxes("b", "Old man", "They had no time to ready the tomb.", "We bury our dead the same day.") +
       boxes("b", "Old man", "Rain washed stones into it last night.", "Will you go up and clear it for her?") +
       [cmd(122, 0, [V_TOMB, V_TOMB, 0, 0, 1]),
        scr("pbQuestBanner(\"Quest updated\", \"The Quiet Town\") if defined?(pbQuestBanner)")]) +
  [cmd(0, 1, []), cmd(412, 0, [])]
[5, 6, 7].each { |x| make_event(old_m, "Fire seat", x, 5, [page(story, trig: 1), hidden(var: [V_TOMB, 1])]) }

# --- the widow's house
keep_events(widow_m, "Exit", "EV003", "EV004")
repoint(ev_named(widow_m, "Exit"), NAIN, 17, 25, 2)
make_event(widow_m, "Widow", 11, 6, [
  page(boxes("r", "Widow", "My husband died. Then my only son.", "I had no one left. And now... look at him.") +
       boxes("r", "Widow", "Please, take this.", "It helps a Pokémon grow, even resting.") +
       [scr("pbReceiveItem(:EXPSHARE)")] +
       boxes("r", "Widow", "Do you have a mother at home?", "Go see her when you can. Don't wait.") + [ss_on],
       char: SPRITE[:mother], sw: SW_ARRIVED),
  page(boxes("r", "Widow", "He's out walking. He keeps touching everything.", "Like he's seeing it all for the first time."),
       char: SPRITE[:mother], sw: SW_ARRIVED, ss: "A"),
])

# --- the feast family's house
keep_events(feast_m, "Exit", "EV003", "EV004")
repoint(ev_named(feast_m, "Exit"), NAIN, 16, 31, 2)
make_event(feast_m, "Feast woman", 5, 5, [
  page(boxes("r", "Woman", "The funeral food is still here.", "So now it's a feast! Take some.") +
       [scr("pbReceiveItem(:POTION, 2)"), ss_on], char: "aWoman 1", sw: SW_ARRIVED),
  page(boxes("r", "Woman", "Eat up! Today is a feast day."), char: "aWoman 1", sw: SW_ARRIVED, ss: "A"),
])
make_event(feast_m, "Feast man", 7, 6, [
  page(boxes("b", "Man", "We cooked all this for the mourners.", "Now it's a party!"), char: "trainer_BAKER", sw: SW_ARRIVED),
])

# --- the synagogue (the Rabbi heals; the cabinet and healing spot come with it)
keep_events(syn_m, "Exit", "EV011", "EV010", "Rabbi")
iv(syn_m, :events).each_value do |e|
  next unless iv(e, :name) == "Exit"
  iv(e, :y) > 20 ? repoint(e, NAIN, 10, 18, 2) : repoint(e, SYN_UP, 9, 10, 8)
end
keep_events(synup_m, "Exit", "Trader", "Wall sign left", "Wall sign right")
repoint(ev_named(synup_m, "Exit"), SYN_DOWN, 11, 14, 2)
{ "Wall sign left" => ["\"A father to the fatherless,", "a defender of widows, is God.\"", "Psalm 68:5"],
  "Wall sign right" => ["\"You turned my mourning", "into dancing.\"", "Psalm 30:11"] }.each do |nm, (a, b, ref)|
  e = ev_named(synup_m, nm)
  set(e, name: nm == "Wall sign left" ? "Verse left" : "Verse right")
  set(iv(e, :pages)[0], list: [say("#{a}\n#{b}"), say(ref), cmd(0, 0, [])])
end

# --- the tombs: a dark cave cut from the Nazareth Caves (its northeast room)
CROP = [4, 3, 20, 15]    # x, y, width, height in the Nazareth Caves (its northwest rooms)
cx, cy, cw, ch = CROP
src = iv(tombs_m, :data); sw, sh = iv(tombs_m, :width), iv(tombs_m, :height)
cells = iv(src, :d)[20..].unpack("s<*")
out = []
3.times { |z| ch.times { |y| cw.times { |x| out << cells[z * sw * sh + (cy + y) * sw + (cx + x)] } } }
set(src, d: [3, cw, ch, 3, cw * ch * 3].pack("l<5") + out.pack("s<*"))
set(tombs_m, width: cw, height: ch, autoplay_bgm: true)
# Britain's stone shelf on the back wall (Caves tiles 2168-2169, from tools/rmxp/cave_shelf.rb) in place of the dripping water
tc = iv(src, :d)[20..].unpack("s<*")
tc[1 * cw * ch + 8 * cw + 13] = 2168; tc[1 * cw * ch + 8 * cw + 14] = 2169
tc[1 * cw * ch + 9 * cw + 13] = 0; tc[1 * cw * ch + 9 * cw + 14] = 0
set(src, d: iv(src, :d)[0, 20] + tc.pack("s<*"))
# Britain's own tile layout for the tombs (painted in the map editor) replaces the crop when it's there.
# Refresh it after applying an editor send: tools/rmxp/art/tombs_tiles.dat is the map's raw tile table.
mine = File.join(__dir__, "art/tombs_tiles.dat")
if File.exist?(mine)
  raw = File.binread(mine); _, mw, mh = raw[0, 20].unpack("l<5")
  set(src, d: raw); set(tombs_m, width: mw, height: mh)
end
iv(tombs_m, :events).clear
# Where Britain put things in the map editor (art/tombs_events.json); the defaults are the old small cave.
require "json"
TPOS = File.exist?(File.join(__dir__, "art/tombs_events.json")) ? JSON.parse(File.read(File.join(__dir__, "art/tombs_events.json"))) : {}
tpos = ->(name, default) { TPOS.key?(name) ? TPOS[name] : default }
# You come in from the south: arrive at (20,26) facing north; (20,27) takes you back out to Nain.
# It's a dark map (map metadata DarkMap): you only see a small circle around you.
make_event(tombs_m, "Exit", 20, 27, [page([transfer(NAIN, 23, 17, 2)], trig: 1)])
# The widow's son's tomb: three short jobs once the old man has asked you (V_TOMB 1).
# 1) two fallen boulders block the passage down; push one with Strength,
# 2) a Gastly sits in front of the stone shelf (a wild battle; you can catch it),
# 3) two piles of rubble to clear. Then the shelf says it's ready (V_TOMB 2).
boulder = iv(load_map(120), :events).values.find { |e| iv(e, :name) == "StrengthBoulder" }
tpos.("StrengthBoulder", [[7, 8], [8, 8]]).each do |x, y|
  b = Marshal.load(Marshal.dump(boulder)); evs_t = iv(tombs_m, :events); id = evs_t.keys.max + 1
  set(b, id: id, x: x, y: y); evs_t[id] = b
end
# The Gastly can't be seen. Walking up toward the shelf, you feel "a presence..." and it attacks.
# Beat it or catch it and it's gone for good (the hidden "Tomb Gastly" event keeps track).
gx, gy = tpos.("Tomb Gastly", [[14, 9]])[0]
gastly = make_event(tombs_m, "Tomb Gastly", gx, gy, [hidden, hidden(ss: "A")])
GID = iv(gastly, :id)
attack = [cmd(111, 0, [12, "!$game_self_switches[[#{TOMBS}, #{GID}, \"A\"]]"])] +
  ind.([scr("$game_screen.start_flash(Color.new(120, 80, 160, 160), 20)"), wait(10)] + narr("A presence...") +
       [scr("GameData::Species.play_cry(:GASTLY)"), wait(10)] + narr("A Gastly attacks!") +
       [scr("WildBattle.start(:GASTLY, 18)\nif [1, 4].include?(pbGet(1))\n  $game_self_switches[[#{TOMBS}, #{GID}, \"A\"]] = true\n  $game_map.need_refresh = true\nend")]) +
  [cmd(0, 1, []), cmd(412, 0, [])]
tpos.("Tomb presence", (12..16).flat_map { |x| [[x, 9], [x, 10]] }).each do |x, y|
  make_event(tombs_m, "Tomb presence", x, y, [page(attack, trig: 1, var: [V_TOMB, 1]), hidden(var: [V_TOMB, 2])])
end
rubble = tpos.("Rubble", [[11, 9], [17, 10]]).map do |x, y|
  make_event(tombs_m, "Rubble", x, y, [
    page(narr("Stones and dirt from the rain."), char: "Object rock", through: false),
    page([scr("pbSEPlay(\"Rock Smash\")")] + narr("You clear away the stones.") + [ss_on], char: "Object rock", var: [V_TOMB, 1], through: false),
    hidden(ss: "A"),
    hidden(sw: SW_MIRACLE),
  ])
end
done = "$game_self_switches[[#{TOMBS}, #{iv(gastly, :id)}, \"A\"]] && " +
       rubble.map { |r| "$game_self_switches[[#{TOMBS}, #{iv(r, :id)}, \"A\"]]" }.join(" && ")
make_event(tombs_m, "Tomb ready", 1, 1, [
  hidden,
  page([cmd(111, 0, [12, done])] + ind.([wait(10)] + narr("The tomb is clear.", "The stone shelf is ready for him.") +
       [cmd(122, 0, [V_TOMB, V_TOMB, 0, 0, 2]), scr("pbQuestBanner(\"Quest updated\", \"The Quiet Town\") if defined?(pbQuestBanner)")]) +
       [cmd(0, 1, []), cmd(412, 0, [])], trig: 4, var: [V_TOMB, 1]),
  hidden(var: [V_TOMB, 2]),
])
shelf_pages = ->() { [
  page(narr("A stone shelf, cut into the rock.")),
  page([cmd(111, 0, [12, done])] + ind.(narr("A stone shelf, cut for him.", "It's ready.") +
       [cmd(122, 0, [V_TOMB, V_TOMB, 0, 0, 2]), scr("pbQuestBanner(\"Quest updated\", \"The Quiet Town\") if defined?(pbQuestBanner)")]) +
       [cmd(0, 1, []), cmd(411, 0, [])] + ind.(narr("Stones and dirt still cover the floor.", "It isn't ready yet.")) + [cmd(0, 1, []), cmd(412, 0, [])],
       var: [V_TOMB, 1]),
  page(narr("A stone shelf, cut for him.", "It's ready."), var: [V_TOMB, 2]),
  page(narr("This tomb was cut for the widow's son.", "It was never used."), sw: SW_ARRIVED),
] }
tpos.("Stone shelf", [[13, 8], [14, 8]]).each { |x, y| make_event(tombs_m, "Stone shelf", x, y, shelf_pages.()) }

tpos.("HiddenItem", [[17, 12]]).each do |x, y|
  make_event(tombs_m, "HiddenItem", x, y, [
    page([cmd(111, 0, [12, "pbItemBall(:SPELLTAG)"]), ss_on(1), cmd(0, 1, []), cmd(412, 0, [])]),
    hidden(ss: "A"),
  ])
end

[[OLD_HOUSE, old_m], [WIDOW_HOUSE, widow_m], [FEAST_HOUSE, feast_m], [SYN_DOWN, syn_m], [SYN_UP, synup_m], [TOMBS, tombs_m]].each { |id, m| save_map(id, m) }
File.binwrite(File.join(D, "MapInfos.rxdata"), Marshal.dump(infos))

# ---------------------------------------------------------------- Nain
m = load_map(NAIN)
evs = iv(m, :events)
BUILT = /\A(Tomb keeper.*|Nain weather|Gate scene|Old man trigger|Old man door|Procession: .*|Stall closed|Seller|Synagogue door|Gate: .*|Messenger \d|Carrier|Water woman|Mourner|Flute player|Son|Tomb boy|Tomb entrance|House door: .*|Mr\. Dawson .*)\z/
evs.delete_if { |_, e| iv(e, :name).to_s =~ BUILT }

# Weather: rain and a gray sky until the miracle, then the quiet town.
make_event(m, "Nain weather", 29, 39, [page([
  wait(12),
  scr("if $game_switches[#{SW_MIRACLE}]\n  $game_screen.weather(:None, 0, 0)\n  $game_screen.start_tone_change(Tone.new(0, 0, 0, 0), 0)\n" \
      "  pbBGMPlay(\"Lappet Town\") if $game_system.playing_bgm.nil? || $game_system.playing_bgm.name != \"Lappet Town\"\n" \
      "else\n  $game_screen.weather(:Rain, 5, 0)\n  $game_screen.start_tone_change(Tone.new(-20, -20, -20, 60), 0)\n  pbBGMFade(1.0)\nend"),
  erase], trig: 4)])

# ---- phase 1: the funeral
old_line = boxes("b", "Old man", "Child! Come in out of the rain.", "My legs won't carry me to the funeral.", "Sit with an old man for a while.")
find_old = "$game_map.events.values.find { |e| e.name == \"Old man door\" }"
# Walk the player to the old man's door (9,31) by the shortest open path, stopping two steps short.
# Script text that walks the player along the shortest open path to (tx,ty), keeping the last `keep` steps for later.
def walk_to(tx, ty, keep = 0) = <<~RUBY
  tx, ty = #{tx}, #{ty}
  start = [$game_player.x, $game_player.y]
  prev = { start => nil }; q = [start]
  until q.empty?
    c = q.shift
    break if c == [tx, ty]
    [[0, 1, 2], [-1, 0, 4], [1, 0, 6], [0, -1, 8]].each do |dx, dy, d|
      n = [c[0] + dx, c[1] + dy]
      next if prev.key?(n) || !$game_map.valid?(n[0], n[1]) || !$game_map.passable?(c[0], c[1], d)
      prev[n] = c; q << n
    end
  end
  path = []; c = [tx, ty]
  while prev[c]
    pr = prev[c]
    path.unshift(c[0] > pr[0] ? PBMoveRoute::RIGHT : c[0] < pr[0] ? PBMoveRoute::LEFT : c[1] > pr[1] ? PBMoveRoute::DOWN : PBMoveRoute::UP)
    c = pr
  end
  $nain_last_steps = path.last(#{keep})
  first = path[0...(path.size - #{keep})]
  pbMoveRoute($game_player, first) unless first.empty?
RUBY
walk_a = walk_to(9, 31, 2)
walk_b = "pbMoveRoute($game_player, $nain_last_steps + [PBMoveRoute::UP])"
go_in = "pbMoveRoute(#{find_old}, [PBMoveRoute::TURN_UP, PBMoveRoute::WAIT, 8, PBMoveRoute::OPACITY, 0])"
# The old man calls you in when you come near his house (in front of his door, or along its west side).
zone = (5..13).flat_map { |x| (31..33).map { |y| [x, y] } } + (5..7).flat_map { |x| (28..30).map { |y| [x, y] } }
zone.each do |x, y|
  make_event(m, "Old man trigger", x, y, [
    page([scr("pbExclaim(#{find_old})"), wait(20), scr("pbMoveRoute(#{find_old}, [PBMoveRoute::TURN_TOWARD_PLAYER])")] + old_line +
         [scr(walk_a), move_wait,
          scr(go_in), wait(6), scr("pbSEPlay(\"Door enter\")"), wait(14),
          scr(walk_b), move_wait, scr("pbSEPlay(\"Door enter\")"),
          scr("$game_screen.start_tone_change(Tone.new(-255, -255, -255, 0), 6)"), wait(8), transfer(OLD_HOUSE, 9, 9, 8, 1),
          scr("$game_screen.start_tone_change(Tone.new(0, 0, 0, 0), 0)")], trig: 1),
    hidden(var: [V_TOMB, 1]),
    hidden(sw: SW_MIRACLE),
  ])
end
# The old man stands in his doorway; after the miracle this is just his door.
make_event(m, "Old man door", 9, 30, [page(old_line, char: SPRITE[:old]), door_page(OLD_HOUSE, 9, 9, 8, var: [V_TOMB, 1]),
                                       door_page(OLD_HOUSE, 9, 9, 8, sw: SW_MIRACLE)])

# The funeral procession marches slowly around the bottom houses, past the old man's door:
# west along the main road, down the west side, east along the bottom, and back up by the widow's door.
# The casket and its six carriers move as one block (3 by 3); the mother walks ahead, the mourners follow behind.
ML, MD, MR, MU = 2, 1, 3, 4   # PBMoveRoute LEFT, DOWN, RIGHT, UP
LOOP = [ML] * 13 + [MD] * 6 + [MR] * 13 + [MU] * 6
lpath = [[19, 26]]
LOOP.each { |d| x, y = lpath.last; lpath << { ML => [x - 1, y], MR => [x + 1, y], MU => [x, y - 1], MD => [x, y + 1] }[d] }
lpath.pop
pro = ->(name, k, dx, dy, lines, look, fix: false) {
  cx, cy = lpath[k % lpath.size]
  make_event(m, name, cx + dx, cy + dy, p1(page(lines, char: look.is_a?(String) ? look : "", tile: look.is_a?(Integer) ? look : 0,
                                                dir: :left, through: true, route: LOOP.rotate(k), speed: 2, freq: 6, fix: fix)))
}
carrier = boxes("b", "Carrier", "We'll carry him out to the tombs.", "It's the last thing we can do for him.")
# The bier is made before the carriers, so the bottom-row carriers (same row) draw on top of it.
pro.("Procession: bier", 0, 0, 1, narr("A young man lies still, wrapped in cloth."), "Bier", fix: true)
# The bier's middle row has no one in it, so three invisible spaces keep you from walking into the middle.
[-1, 0, 1].each { |dx| pro.("Procession: space", 0, dx, 0, narr("A young man lies still, wrapped in cloth."), "") }
[[-1, -1, "Man 6"], [0, -1, "NPC Gad"], [1, -1, "aFarmer 2"], [-1, 1, "NPC Stonecutter"], [0, 1, "Trainer_SHEPHERD"], [1, 1, "aFisherman2"]].each do |dx, dy, look|
  pro.("Procession: carrier", 0, dx, dy, carrier, look)
end
pro.("Procession: mother", 3, 0, 0, narr("She is crying too hard to speak."), SPRITE[:mother])
man_l = boxes("b", "Man", "She buried her husband last year.", "Now her only son.")
woman_l = boxes("r", "Woman", "Who will take care of her now?")
flute = narr("A slow, sad song plays on the flute.")
[["Procession: mourner", boxes("r", "Mourner", "Oh, the poor boy!", "Oh, his poor mother!"), "NPC Tirzah"],
 ["Procession: flute", flute, "aJudean Trainer 1"], ["Procession: flute", flute, "NPC Apprentice"],
 ["Procession: man", man_l, "aOld Man 1"], ["Procession: woman", woman_l, "Women 4"],
 ["Procession: crowd", man_l, "Trainer_TENTMAKER"], ["Procession: crowd", woman_l, "NPC Stonecutter Woman"]].each_with_index do |(nm, lines, look), i|
  pro.(nm, -3 - i, 0, 0, lines, look)
end

# The market stall: closed for the funeral, open after (Britain's vendor keeps her spot and look).
vendor = evs.values.find { |e| iv(e, :name) == "Vendor" }
vx, vy, vlook = vendor ? [iv(vendor, :x), iv(vendor, :y), iv(iv(iv(vendor, :pages)[0], :graphic), :character_name)] : [22, 30, "aMarket Vendor1"]
evs.delete(iv(vendor, :id)) if vendor
make_event(m, "Seller", vx, vy, [
  page(narr("Closed. Everyone has gone to the funeral."), through: false),
  page(boxes("r", "Seller", "I couldn't sell a thing this morning.", "Now everyone wants to celebrate!") +
       [scr("pbPokemonMart([:POTION, :SUPERPOTION, :POKEBALL, :GREATBALL, :ANTIDOTE, :AWAKENING, :ESCAPEROPE, :MOOMOOMILK],\n\"Come, celebrate with us!\", false, nil, \"r\")")],
       char: vlook, sw: SW_ARRIVED),
])

# Doors
make_event(m, "Synagogue door", 10, 17, [page(narr("The doors are shut. Everyone is at the funeral."), trig: 1, through: false),
                                         door_page(SYN_DOWN, 11, 24, 8, sw: SW_MIRACLE)])
make_event(m, "House door: widow", 17, 24, [door_page(WIDOW_HOUSE, 9, 9, 8)])
make_event(m, "House door: feast", 16, 30, [door_page(FEAST_HOUSE, 9, 9, 8)])
make_event(m, "Tomb entrance", 23, 16, [page([transfer(TOMBS, 20, 26, 8)], trig: 1)])
# The tomb keeper stands at the top of the stairs: funeral family only, until the old man sends you.
# Then he says so and steps aside (switch SW_KEEPER), and the second event (him, to the side) stays there.
keeper = "NPC 03"
make_event(m, "Tomb keeper", 23, 17, [
  page(boxes("b", "Tomb keeper", "Only the funeral family may go up.", "The tomb isn't ready for him yet."), char: keeper, dir: :down, through: false),
  page(boxes("b", "Tomb keeper", "The old man sent you?", "Okay. You can go up.") +
       [scr("pbMoveRoute(get_character(0), [PBMoveRoute::RIGHT, PBMoveRoute::TURN_LEFT])"), cmd(210, 0, []), sw_on(SW_KEEPER)],
       char: keeper, dir: :down, through: false, trig: 1, var: [V_TOMB, 1]),
  hidden(sw: SW_KEEPER),
  hidden(sw: SW_MIRACLE),
])
make_event(m, "Tomb keeper (aside)", 24, 17, [
  hidden,
  page(boxes("b", "Tomb keeper", "Go on up.", "Be careful. It's dark in there."), char: keeper, dir: :left, through: false, sw: SW_KEEPER),
  page(boxes("b", "Tomb keeper", "I've seen many funerals.", "I've never seen one end like this!"), char: keeper, dir: :left, through: false, sw: SW_MIRACLE),
])

# ---- phase 2: the miracle, at the foot of the tomb stairs (where the funeral was going).
# The son sits up on the stretcher with his mother beside him; the two crowds stand around them.
make_event(m, "Gate: stretcher", 23, 22, p2(page(narr("The stretcher is empty now."), char: "Bier empty", fix: true, through: false)))
# The stretcher is 3 tiles wide and covers two rows: invisible solid spots keep you from walking under it.
[[22, 21], [23, 21], [24, 21], [24, 22]].each { |x, y| make_event(m, "Gate: stretcher edge", x, y, p2(page(narr("The stretcher is empty now."), char: "Blank", through: false))) }
make_event(m, "Gate: son", 23, 22, p2(page(boxes("b", "Son", "Mother... why is everyone crying?"), char: SPRITE[:son], dir: :down, through: true)))
make_event(m, "Gate: mother", 22, 22, p2(page(narr("She won't let go of her son."), char: SPRITE[:mother], dir: :right)))
[["Gate: man", 21, 21, "Man 6", :down], ["Gate: woman", 25, 21, "Women 4", :down], ["Gate: old man", 20, 22, "aOld Man 1", :right],
 ["Gate: woman 2", 26, 22, "NPC Miriam", :left], ["Gate: man 2", 21, 23, "NPC Gad", :right], ["Gate: crowd", 25, 23, "aFarmer 2", :left],
 ["Gate: crowd", 24, 21, "Trainer_SHEPHERD", :down], ["Gate: crowd", 22, 21, "NPC Tirzah", :down]].each do |nm, x, y, s, d|
  make_event(m, nm, x, y, p2(page(narr("Everyone is talking at once."), char: s, dir: d)))
end
# The miracle scene starts when you come near the crowd at the tombs. The screen goes black,
# the crowd changes places while it's dark, then it comes back.
gate_scene = [wait(4), scr(walk_to(23, 24)), move_wait, scr("pbMoveRoute($game_player, [PBMoveRoute::TURN_UP])"), wait(6),
              scr("pbExclaim($game_player)"), wait(16),
              scr("$game_map.events.each_value { |e| e.turn_toward_player if e.name.start_with?(\"Gate:\") }"), wait(8)] +
  boxes("b", "Man", "He was dead! We were carrying\nhim out to bury him!") +
  boxes("r", "Woman", "The teacher told her, \"Don't cry.\"", "Then he touched the stretcher,\nand we all stopped.") +
  boxes("b", "Old man", "He said, \"Young man, get up!\"\nAnd he did!") +
  boxes("r", "Woman", "A great prophet has come to us!") +
  boxes("b", "Man", "God has come to help his people!") +
  [wait(10), scr("$game_screen.start_tone_change(Tone.new(-255, -255, -255, 0), 20)"), wait(24),
   sw_on(SW_ARRIVED), scr("$game_map.refresh"), wait(50),
   scr("$game_screen.start_tone_change(Tone.new(0, 0, 0, 0), 16)"),
   scr("pbQuestBanner(\"Quest complete!\", \"The Quiet Town\") if defined?(pbQuestBanner)")]
pass_tbl = Marshal.load(File.binread(File.join(D, "Tilesets.rxdata")))[iv(m, :tileset_id)]
tp = iv(iv(pass_tbl, :passages), :d)[20..].unpack("s<*"); tr = iv(iv(pass_tbl, :priorities), :d)[20..].unpack("s<*")
md_ = iv(iv(m, :data), :d)[20..].unpack("s<*"); mw, mh = iv(m, :width), iv(m, :height)
open_tile = ->(x, y) { (0..2).reverse_each { |z| v = md_[z * mw * mh + y * mw + x]; next if v == 0; return false if tp[v] & 0x0f == 0x0f; return true if tr[v] == 0 }; true }
# Any open tile in the square around the tomb stairs, so the crowd is on screen when it starts;
# then you walk up to stand in front of the son.
crowd_tiles = [[23, 22], [22, 22], [21, 21], [25, 21], [20, 22], [26, 22], [21, 23], [25, 23], [24, 21], [22, 21]]
(18..27).each do |x|
  (18..28).each do |y|
    next if crowd_tiles.include?([x, y])
    next unless open_tile.(x, y)
    make_event(m, "Gate scene", x, y, [hidden, page(gate_scene, trig: 1, sw: SW_MIRACLE), hidden(sw: SW_ARRIVED)])
  end
end

# ---- phase 3: after
make_event(m, "Messenger 1", 4, 22, p3(page(boxes("b", "Messenger", "John the Baptist sent us. He's in prison.", "He wants to ask the teacher, \"Are you the one?\""),
                                            char: "Trainer_TENTMAKER", dir: :down, sw: SW_ARRIVED)))
make_event(m, "Messenger 2", 5, 22, p3(page(boxes("b", "Messenger", "We heard he was here.", "Did we miss him again?"), char: "NPC Stonecutter", dir: :down, sw: SW_ARRIVED)))
make_event(m, "Carrier", 6, 26, p3(page(boxes("b", "Carrier", "I was carrying him. My arms were tired.", "Then the teacher touched the stretcher,", "and we just... stopped."),
                                        char: "aFarmer 2", dir: :left, sw: SW_ARRIVED)))
make_event(m, "Water woman", 21, 26, p3(page(boxes("r", "Woman", "We were all crying an hour ago.", "Now the whole town is laughing.", "I can't stop shaking."),
                                             char: "NPC Miriam", dir: :right, sw: SW_ARRIVED)))
make_event(m, "Mourner", 25, 27, p3(page(boxes("r", "Mourner", "I was paid to cry at the funeral.", "Now there's no funeral.", "Should I give the money back?"),
                                         char: "NPC Tirzah", sw: SW_ARRIVED, move: 1, freq: 2)))
make_event(m, "Flute player", 12, 26, p3(page(boxes("b", "Flute player", "We came to play a funeral song.", "Now we're playing for dancing!"),
                                              char: "aJudean Trainer 1", sw: SW_ARRIVED, step: true)))
make_event(m, "Son", 19, 20, p3(
  page(boxes("b", "Son", "I was wrapped in this an hour ago.", "I don't need it anymore. Take it.") + [scr("pbAddWitness(:BURIALCLOTH)"), ss_on],
       char: SPRITE[:son], sw: SW_ARRIVED, move: 1, freq: 3),
  page(boxes("b", "Son", "The sun feels so warm today.", "Have you ever noticed that?"), char: SPRITE[:son], sw: SW_ARRIVED, ss: "A", move: 1, freq: 3)))
make_event(m, "Tomb boy", 22, 21, p3(page(boxes("b", "Boy", "Don't go up to the tombs!", "Something spooky lives there.", "Normal moves go right through it. I tried!"),
                                          char: "NPC Apprentice", sw: SW_ARRIVED)))
# The north road (to Tabor) isn't built yet: Mr. Dawson stands in the middle with rocks on each side.
make_event(m, "Mr. Dawson (until Tabor road)", 17, 2, [page(narr("Hello! I'm Mr. Dawson!", "I'm the creator of this game.",
  "The next area isn't ready yet...", "Check back soon!"), char: "DAWSON", dir: :down)])
nd = iv(m, :data); nc = iv(nd, :d)[20..].unpack("s<*"); nw, nh = iv(m, :width), iv(m, :height)
[16, 18, 19].each { |x| nc[1 * nw * nh + 2 * nw + x] = 1279 }   # rock tiles (same rock as Route 4's)
set(nd, d: iv(nd, :d)[0, 20] + nc.pack("s<*"))
set(m, autoplay_bgm: false)
save_map(NAIN, m)

# ---------------------------------------------------------------- Route 4: the man walking to Nain, Elkanah's new line, the way into Nain
r4 = load_map(ROUTE4); r4e = iv(r4, :events)
r4e.delete_if { |_, e| iv(e, :name).to_s =~ /\(until Nain\)|\AWalking man\z/ }
make_event(r4, "Walking man", 46, 14, [
  page(boxes("b", "Man", "Are you going to Nain too?", "The widow's son died. Her only son."), char: "aJudean Trainer 1", dir: :right, step: true, fix: true, speed: 2),
  hidden(sw: SW_ARRIVED),
])
elk = r4e.values.find { |e| iv(e, :name).to_s.end_with?("Elkanah") }
set(iv(elk, :pages)[1], list: boxes("b", "Elkanah", "Listen. Do you hear Nain?", "They're all crying.") + [cmd(0, 0, [])]) if elk
save_map(ROUTE4, r4)

# ---------------------------------------------------------------- System: switch names
s = Marshal.load(File.binread(File.join(D, "System.rxdata")))
sws = iv(s, :switches)
{ SW_ARRIVED => "Nain arrival seen", SW_MIRACLE => "Nain miracle happened", SW_KEEPER => "Nain tomb keeper let you in" }.each do |i, n|
  raise "switch #{i} is #{sws[i]}" unless sws[i].to_s.empty? || sws[i] == n
  sws[i] = n
end
vars = iv(s, :variables)
raise "variable #{V_TOMB} is #{vars[V_TOMB]}" unless vars[V_TOMB].to_s.empty? || vars[V_TOMB] == "Nain tomb"
vars[V_TOMB] = "Nain tomb"
set(s, magic_number: iv(s, :magic_number) + 1)
File.binwrite(File.join(D, "System.rxdata"), Marshal.dump(s))

# ---------------------------------------------------------------- PBS + dat: metadata, connection, tomb encounters
def pbs_put(file, key, block)
  raw = File.binread(file); bom = raw.start_with?("\xEF\xBB\xBF".b); s = raw.force_encoding("UTF-8").sub(/\A﻿/, "")
  nl = s.include?("\r\n") ? "\r\n" : "\n"
  re = /^\[#{Regexp.escape(key)}\][^\n]*\n(?:(?!\[|#-).*\n?)*/
  body = block.gsub("\n", nl)
  s = s =~ re ? s.sub(re) { body } : s.rstrip + "#{nl}#-------------------------------#{nl}" + body
  File.binwrite(file, (bom ? "\xEF\xBB\xBF".b : "".b) + s.b)
end
md = Marshal.load(File.binread(File.join(D, "map_metadata.dat")))
{ NAIN => ["Nain", true], TOMBS => ["Nain Tombs", false] }.each do |id, (name, outdoor)|
  e = Marshal.load(Marshal.dump(md[ROUTE4]))
  set(e, id: id, real_name: name, outdoor_map: outdoor, weather: nil, dark_map: id == TOMBS)
  md[id] = e
  pbs_put(File.join(P, "map_metadata.txt"), format("%03d", id), format("[%03d]   # %s\nName = %s\n", id, name, name) + (outdoor ? "Outdoor = true\n" : "") + (id == TOMBS ? "DarkMap = true\n" : ""))
end
File.binwrite(File.join(D, "map_metadata.dat"), Marshal.dump(md))

mc = Marshal.load(File.binread(File.join(D, "map_connections.dat")))
mc.reject! { |c| (c[0] == ROUTE4 && c[3] == NAIN) || (c[0] == NAIN && c[3] == ROUTE4) }
mc << [ROUTE4, "E", 14, NAIN, "W", 24]
File.binwrite(File.join(D, "map_connections.dat"), Marshal.dump(mc))
f = File.join(P, "map_connections.txt"); t = File.binread(f).force_encoding("UTF-8"); nl = t.include?("\r\n") ? "\r\n" : "\n"
unless t.include?("#{ROUTE4},East,14,#{NAIN},West,24")
  t = t.rstrip + "#{nl}#-------------------------------#{nl}# Route 4 (125) - Nain (126)#{nl}#{ROUTE4},East,14,#{NAIN},West,24#{nl}"
  File.binwrite(f, t)
end

en = Marshal.load(File.binread(File.join(D, "encounters.dat")))
cave = [[50, :GASTLY, 18, 22], [25, :ZUBAT, 18, 22], [15, :RATTATA, 18, 22], [10, :HAUNTER, 18, 22]]
e = Marshal.load(Marshal.dump(en[:"120_0"]))
set(e, id: :"#{TOMBS}_0", map: TOMBS, version: 0, step_chances: { Cave: 10 }, types: { Cave: cave })
en[:"#{TOMBS}_0"] = e
File.binwrite(File.join(D, "encounters.dat"), Marshal.dump(en))
pbs_put(File.join(P, "encounters.txt"), format("%03d", TOMBS), format("[%03d] # Nain Tombs\nCave,10\n", TOMBS) + cave.map { |w, sp, a, b| "    #{w},#{sp},#{a},#{b}\n" }.join)

puts "Nain #{NAIN}: #{iv(m, :events).size} events. Inside maps: old man #{OLD_HOUSE}, widow #{WIDOW_HOUSE}, feast #{FEAST_HOUSE}, " \
     "synagogue #{SYN_DOWN}/#{SYN_UP}, tombs #{TOMBS}"
