# Route 7 quarry: the kiln puzzle (Britain, Dec 17).
#   The Kiln Master (on the grass above the kilns) gives a Bag of Coal (key item). Standing at the bottom
#   of each grass notch above a kiln, the player drops coal down the chute. The right order lights each
#   fire; a wrong one puts every fire out. All three lit: he gives a Fire Stone.
#   Order: middle, right ("where the sun comes up"), left ("where the sun goes down").
#   Kilns are Outside tiles rows 678-680 (tools/rmxp/lime_kiln.rb); the arch tile is painted cold, and
#   a Kiln_fire event on it shows the flames once lit (self switch A).
#   Variable 40 = how many are lit in a row; variable 41 = times asked since the challenge (the hint
#   comes on the 2nd time back); switch 95 = all three lit.
# Usage: ruby tools/rmxp/route7_kilns.rb game      (re-runnable: replaces the events it makes)
require_relative "stubs"
module GameData; class Item; end; end
D = "game/Data"; P = "game/PBS"; MAP = 170
V_KILN = 40; V_TALKS = 41; SW_KILNS = 95
KILNS = { 1 => 20, 2 => 23, 3 => 26 }   # kiln number (left to right) => its middle column
ORDER = [2, 3, 1]
CHUTE_Y = 51; FIRE_Y = 54; MASTER = [24, 45]

def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
$tmpl_event = iv(load_map(156), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
$cmd0 = iv(iv($tmpl_event, :pages)[0], :list)[0]
def cmd(code, ind, prm) = set(dup($cmd0), code: code, indent: ind, parameters: prm)
def scr(s, i = 0) = cmd(355, i, [s])
def boxes(lines) = lines.flat_map { |l| l.split(/\s*▸\s*/) }
# the name on the first box only
def talk(i, name, *lines) = boxes(lines).each_with_index.map { |t, n| cmd(101, i, [n == 0 ? "\\b#{name}: #{t}" : "\\b#{t}"]) }
def more(i, *lines) = boxes(lines).map { |t| cmd(101, i, ["\\b#{t}"]) }
def narr(i, *lines) = boxes(lines).map { |t| cmd(101, i, [t]) }
# if/else: the branches are lambdas taking their indent
def iff(i, cond, yes, no = nil)
  [cmd(111, i, [12, cond]), *yes.(i + 1), cmd(0, i + 1, [])] +
    (no ? [cmd(411, i, []), *no.(i + 1), cmd(0, i + 1, [])] : []) + [cmd(412, i, [])]
end

DIRS = { down: 2, left: 4, right: 6, up: 8 }
def page(list, char: "", dir: :down, trig: 0, ss: nil, step: false, fix: false, through: false)
  pg = dup(iv($tmpl_event, :pages)[0])
  c = iv(pg, :condition)
  set(c, switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: !!ss)
  set(c, self_switch_ch: ss) if ss
  set(iv(pg, :graphic), character_name: char, character_hue: 0, direction: DIRS[dir], pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  mr = iv(pg, :move_route); set(mr, repeat: true, skippable: false, list: [iv(mr, :list).last])
  set(pg, move_type: 0, move_speed: 3, move_frequency: 3, walk_anime: true, step_anime: step, direction_fix: fix,
          through: through, always_on_top: false, trigger: trig, list: list + [cmd(0, 0, [])])
end

m = load_map(MAP)
evs = iv(m, :events)
# (an event keeps its id when rebuilt, so saved self switches still point at it)
old_ids = evs.select { |_, e| iv(e, :name) =~ /\AKiln (fire|chute) \d\z|\AKiln Master\z/ }.to_h { |id, e| [iv(e, :name), id] }
evs.delete_if { |_, e| iv(e, :name) =~ /\AKiln (fire|chute) \d\z|\AKiln Master\z/ }
add = ->(name, x, y, pages) { id = old_ids[name] || ((evs.keys + old_ids.values).max || 0) + 1; evs[id] = set(dup($tmpl_event), id: id, name: name, x: x, y: y, pages: pages); id }

# ---- the fires (nothing until lit)
fire = KILNS.to_h { |n, x| [n, add.("Kiln fire #{n}", x, FIRE_Y, [page([]), page([], char: "Kiln_fire", ss: "A", step: true, fix: true, through: true)])] }
all_out = fire.values.map { |e| "$game_self_switches[[#{MAP}, #{e}, \"A\"]] = false" }.join("; ")

# ---- the chutes (just below the bottom of each notch, right above the kiln; face down and press the button)
KILNS.each do |n, x|
  lit = "$game_self_switches[[#{MAP}, #{fire[n]}, \"A\"]]"
  right = ->(i) {
    [scr("#{lit} = true; $game_variables[#{V_KILN}] += 1; $game_map.need_refresh = true; pbSEPlay(\"Anim/Fire2\")", i)] +
      iff(i, "$game_variables[#{V_KILN}] >= 3",
          ->(j) { [scr("$game_switches[#{SW_KILNS}] = true; $game_map.need_refresh = true", j), *narr(j, "WHOOSH! The fire caught! ▸ All three kilns are roaring!")] },
          ->(j) { narr(j, "WHOOSH! The fire caught!") })
  }
  wrong = ->(i) {
    iff(i, "$game_variables[#{V_KILN}] > 0",
        ->(j) { [scr("#{all_out}; $game_variables[#{V_KILN}] = 0; $game_map.need_refresh = true; pbSEPlay(\"Anim/Smokescreen\")", j),
                 *narr(j, "Hiss... Black smoke puffs up the chutes. ▸ All the fires went out!")] },
        ->(j) { [scr("pbSEPlay(\"Anim/Smokescreen\")", j), *narr(j, "The coal smokes a little... ▸ Then it goes dark. Wrong kiln!")] })
  }
  drop = ->(i) {
    iff(i, "pbConfirmMessage(\"Drop a piece of coal down the chute?\")",
        ->(j) { [scr("pbSEPlay(\"Battle ball drop\")", j), cmd(106, j, [16]), *iff(j, "#{ORDER}[$game_variables[#{V_KILN}]] == #{n}", right, wrong)] })
  }
  list = iff(0, "!$bag.has?(:COALBAG)",
             ->(i) { narr(i, "A deep, dark chute. ▸ It drops down into the kiln below.") },
             ->(i) { iff(i, "$game_switches[#{SW_KILNS}]",
                         ->(j) { narr(j, "Heat pours up the chute. ▸ The kiln below is roaring!") },
                         ->(j) { iff(j, lit, ->(k) { narr(k, "Fire is already burning down there.") }, drop) }) })
  add.("Kiln chute #{n}", x, CHUTE_Y, [page(list)])
end

# ---- the Kiln Master (one page; self switch A = gave the coal, B = gave the prize)
#   "Whitewash the Graves" (tools/rmxp/route7_graves.rb): while that quest is on (switch 96 on, 97 off) he
#   mentions the lime, and once the kilns are lit he hands over the Lime Bucket.
NAME = "Kiln Master"
SW_GRAVES = 96; SW_GRAVES_DONE = 97
QUEST = "$game_switches[#{SW_GRAVES}] && !$game_switches[#{SW_GRAVES_DONE}]"
say = ->(i, named, *lines) { named ? talk(i, NAME, *lines) : more(i, *lines) }
hint = ["Start in the middle. ▸ Next, the side where the sun comes up. ▸ Last, the side where the sun goes down."]
# (for the graves: cold kilns first)
cold = ->(i, rest) { iff(i, QUEST, ->(j) { talk(j, NAME, "Lime? My kilns are cold! ▸ Help me light them, and I'll give you all you want.") + rest.(j, false) },
                                   ->(j) { rest.(j, true) }) }
first = ->(i, named) {
  say.(i, named, "Welcome to the quarry! ▸ We bake limestone in these kilns.",
       "The heat turns it into lime. ▸ Builders mix lime into plaster.",
       "But my fires keep going out. ▸ There's a trick to starting them.", "Here, take this bag of coal.") +
    [scr("pbReceiveItem(:COALBAG)", i)] +
    more(i, "Walk down to the ledges above the kilns. ▸ Drop the coal down the chutes.",
         "But the order matters! ▸ One wrong kiln, and every fire goes out.",
         "Figure out the trick. ▸ Light all three, and I'll give you a prize!") +
    [cmd(123, i, ["A", 0])] }
stuck = ->(i, named) {
  [cmd(122, i, [V_TALKS, V_TALKS, 1, 0, 1])] +   # (one more time asked; the hint from the 2nd time back)
    iff(i, "$game_variables[#{V_TALKS}] >= 2",
        ->(j) { say.(j, named, "Still stuck? All right, here's a hint.", *hint) },
        ->(j) { say.(j, named, "Still cold? Keep trying! ▸ Watch which fires catch.") }) }
bucket = ->(i, named) {
  iff(i, "!$bag.has?(:LIMEBUCKET)",
      ->(j) { say.(j, named, "For the graves by the road? ▸ Good. Someone should mark them.", "Here. Fresh lime, still warm.") +
              [scr("pbReceiveItem(:LIMEBUCKET)", j)] },
      ->(j) { say.(j, named, "That's plenty of lime. ▸ Paint those graves!") }) }
prize = ->(i) {
  talk(i, NAME, "You did it! Listen to them roar! ▸ Here's your prize, just like I promised.") +
    [scr("pbReceiveItem(:FIRESTONE)", i)] +
    more(i, "A Fire Stone can make some Pokémon evolve. ▸ Use it well!") + [cmd(123, i, ["B", 0])] +
    iff(i, QUEST, ->(j) { bucket.(j, false) }) }
after = ->(i) {
  iff(i, QUEST, ->(j) { bucket.(j, true) },
      ->(j) { talk(j, NAME, "Those fires will burn for days. ▸ Thanks to you, the builders get their lime.",
                   "The teacher came by here once. ▸ He said a wise man builds his house on rock.",
                   "My Numel keeps the coals hot all night. ▸ Better than any bellows.") }) }
master = [cmd(111, 0, [2, "A", 1])] + cold.(1, first) + [cmd(0, 1, []), cmd(411, 0, [])] +   # (self switch A off)
         iff(1, "!$game_switches[#{SW_KILNS}]", ->(i) { cold.(i, stuck) },
             ->(i) { [cmd(111, i, [2, "B", 1]), *prize.(i + 1), cmd(0, i + 1, []), cmd(411, i, []), *after.(i + 1), cmd(0, i + 1, []), cmd(412, i, [])] }) +
         [cmd(0, 1, []), cmd(412, 0, [])]
add.(NAME, *MASTER, [page(master, char: "trainer_HIKER")])
File.binwrite(mapfile(MAP), Marshal.dump(m))

# ---- names for the variable and switch
sf = File.join(D, "System.rxdata"); sys = Marshal.load(File.binread(sf))
iv(sys, :variables)[V_KILN] = "Kiln fires lit"; iv(sys, :variables)[V_TALKS] = "Kiln hint asks"; iv(sys, :switches)[SW_KILNS] = "Kilns all lit"
set(sys, magic_number: iv(sys, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(sys))

# ---- the Bag of Coal (key item; Charcoal's picture)
items = Marshal.load(File.binread(File.join(D, "items.dat")))
it = dup(items[:MARYSPARCEL])
{ id: :COALBAG, real_name: "Bag of Coal", real_name_plural: "Bags of Coal",
  real_description: "Coal from the Kiln Master. Drop it down a kiln's chute to start the fire." }.each { |k, v| it.instance_variable_set(:"@#{k}", v) }
items[:COALBAG] = it
File.binwrite(File.join(D, "items.dat"), Marshal.dump(items))
pf = File.join(P, "items.txt"); raw = File.binread(pf); bom = raw.start_with?("\xEF\xBB\xBF".b)
t = raw.force_encoding("UTF-8").sub(/\A\uFEFF/, ""); nl = t.include?("\r\n") ? "\r\n" : "\n"
body = ["[COALBAG]", "Name = Bag of Coal", "NamePlural = Bags of Coal", "Pocket = 8", "Price = 0", "Flags = KeyItem",
        "Description = Coal from the Kiln Master. Drop it down a kiln's chute to start the fire.", ""].join(nl)
re = /^\[COALBAG\][^\n]*\n(?:(?!\[|#-).*\n?)*/
t = t =~ re ? t.sub(re) { body } : t.rstrip + "#{nl}#-------------------------------#{nl}" + body
File.binwrite(pf, (bom ? "\xEF\xBB\xBF".b : "".b) + t.b)
icon = "game/Graphics/Items/COALBAG.png"
File.binwrite(icon, File.binread("game/Graphics/Items/CHARCOAL.png")) unless File.exist?(icon)
puts "Route 7 kilns: fires #{fire.values.inspect}, chutes at y=#{CHUTE_Y}, Kiln Master at #{MASTER.join(",")}"
