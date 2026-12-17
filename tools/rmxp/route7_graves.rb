# Route 7: "Whitewash the Graves" (build sheet, Dec 17). Old graves turned up beside the road while Herod's
# builders dug; an old man asks for lime to paint them white so no one steps on them (Numbers 19:16;
# Matthew 23:27). The lime comes from the Kiln Master once his kilns are lit (tools/rmxp/route7_kilns.rb).
#   Switch 96 "Graves quest started", 97 "Graves done"; variable 42 "Graves painted"; key item LIMEBUCKET.
#   The three graves Britain painted (Outside row 681 col 0) become events, so each can turn white (col 1).
# Usage: ruby tools/rmxp/route7_graves.rb game      (re-runnable)
require_relative "stubs"
module GameData; class Item; end; end
D = "game/Data"; P = "game/PBS"; MAP = 170
SW_START = 96; SW_DONE = 97; V_PAINTED = 42
GRAVE = 384 + 681 * 8; WHITE = GRAVE + 1
GRAVES = [[36, 26], [34, 28], [39, 29]]
OLD_MAN = [37, 28, :down]

def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
$tmpl_event = iv(load_map(156), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
$cmd0 = iv(iv($tmpl_event, :pages)[0], :list)[0]
$mv0 = iv(iv(iv($tmpl_event, :pages)[0], :move_route), :list).last
def cmd(code, ind, prm) = set(dup($cmd0), code: code, indent: ind, parameters: prm)
def scr(s, i = 0) = cmd(355, i, [s])
def boxes(lines) = lines.flat_map { |l| l.split(/\s*▸\s*/) }
def talk(name, *lines) = boxes(lines).each_with_index.map { |t, n| cmd(101, 0, [n == 0 ? "\\b#{name}: #{t}" : "\\b#{t}"]) }
def narr(*lines) = boxes(lines).map { |t| cmd(101, 0, [t]) }
def cry(sp, *lines) = [scr("Pokemon.play_cry(:#{sp})"), *narr(*lines)]
MV = { down: 1, left: 2, right: 3, up: 4, wait: 15, turn_down: 16, turn_left: 17, turn_right: 18, turn_up: 19 }
def mv(k, *prm) = set(dup($mv0), code: MV[k], parameters: prm)
def route(*steps) = steps.flat_map { |k, n| %i[wait].include?(k) ? [mv(k, n)] : [mv(k)] * (n || 1) } + [dup($mv0)]

DIRS = { down: 2, left: 4, right: 6, up: 8 }
def page(list, char: "", dir: :down, sw: nil, moves: nil, speed: 3, freq: 3, step: false, fix: false)
  pg = dup(iv($tmpl_event, :pages)[0])
  c = iv(pg, :condition)
  set(c, switch1_valid: !!sw, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  set(c, switch1_id: sw) if sw
  set(iv(pg, :graphic), character_name: char, character_hue: 0, direction: DIRS[dir], pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  mr = iv(pg, :move_route); set(mr, repeat: true, skippable: true, list: moves || [dup($mv0)])
  set(pg, move_type: moves ? 3 : 0, move_speed: speed, move_frequency: freq, walk_anime: true, step_anime: step,
          direction_fix: fix, through: false, always_on_top: false, trigger: 0, list: list + [cmd(0, 0, [])])
end

def ev_of(map, id) = dup(iv(load_map(map), :events)[id])
def tile_page(pg, tile) = (set(iv(pg, :graphic), tile_id: tile, character_name: ""); pg)
def ss_page(pg, ch) = (set(iv(pg, :condition), self_switch_valid: true, self_switch_ch: ch); pg)
def sw_page(pg, sw) = (set(iv(pg, :condition), switch1_valid: true, switch1_id: sw); pg)
def boxes_in(i, list) = list.map { |c| set(c, indent: i) }
def iff(i, cond, yes, no = nil)
  [cmd(111, i, [12, cond]), *yes.(i + 1), cmd(0, i + 1, [])] +
    (no ? [cmd(411, i, []), *no.(i + 1), cmd(0, i + 1, [])] : []) + [cmd(412, i, [])]
end
def talk_i(i, name, *lines) = boxes_in(i, talk(name, *lines))
def narr_i(i, *lines) = boxes_in(i, narr(*lines))

m = load_map(MAP)
evs = iv(m, :events)
NAMES = /\A(Grave \d|Old man)\z/
old_ids = evs.select { |_, e| iv(e, :name) =~ NAMES }.to_h { |id, e| [iv(e, :name), id] }
evs.delete_if { |_, e| iv(e, :name) =~ NAMES }
add = ->(name, x, y, pages) { id = old_ids[name] || ((evs.keys + old_ids.values).max || 0) + 1; evs[id] = set(dup($tmpl_event), id: id, name: name, x: x, y: y, pages: pages); id }

# ---- the graves: the painted tile comes off the map; the event shows it (and is solid, like the tile)
t = iv(m, :data); raw = t.d; w, h = raw[4, 8].unpack("l<2"); d = raw[20..].unpack("s<*")
GRAVES.each { |x, y| 3.times { |l| d[l * w * h + y * w + x] = 0 if d[l * w * h + y * w + x] == GRAVE } }
t.d = raw[0, 20] + d.pack("s<*")
paint = iff(0, "$bag.has?(:LIMEBUCKET) && $game_switches[#{SW_START}]",
            ->(i) { [scr("pbSEPlay(\"Mining reveal\")", i), *narr_i(i, "You paint the stone white."),
                     cmd(122, i, [V_PAINTED, V_PAINTED, 1, 0, 1]), cmd(123, i, ["A", 0]),
                     *iff(i, "$game_variables[#{V_PAINTED}] >= 3", ->(j) { narr_i(j, "That's all three. ▸ Go tell the old man.") })] },
            ->(i) { narr_i(i, "An old grave, almost hidden in the dirt.") })
GRAVES.each_with_index do |(x, y), i|
  add.("Grave #{i + 1}", x, y, [tile_page(page(paint), GRAVE),
                                ss_page(tile_page(page(narr("A freshly whitewashed grave. ▸ No one will step on it now.")), WHITE), "A")])
end

# ---- the old man
N = "Old man"
p1 = talk(N, "Careful where you step! ▸ There are graves right here.",
          "The builders dug them up making Herod's road. ▸ Now people walk right over them.",
          "Touching a grave makes a person unclean. ▸ Then they can't go to worship until they're made clean.",
          "Every spring before Passover, we paint graves white. ▸ So pilgrims can see them and step around.",
          "Could you bring me lime from the kilns? ▸ Then we can paint these three.") +
     [cmd(121, 0, [SW_START, SW_START, 0])]
p2 = iff(0, "$game_variables[#{V_PAINTED}] >= 3",
         ->(i) { talk_i(i, N, "White as snow! Now no one will stumble on them.",
                        "Thank you. Take this. ▸ It's said to help against restless spirits.") +
                 [scr("pbReceiveItem(:SPELLTAG)", i), scr("$bag.remove(:LIMEBUCKET)", i), cmd(121, i, [SW_DONE, SW_DONE, 0])] },
         ->(i) { iff(i, "$bag.has?(:LIMEBUCKET)",
                     ->(j) { talk_i(j, N, "Good, you have the lime! ▸ Paint all three, please.") },
                     ->(j) { talk_i(j, N, "The kilns are just over there, in the quarry. ▸ Ask the Kiln Master for some lime.") }) })
p3 = talk(N, "White graves, so no one gets hurt by accident. ▸ A small thing, but it matters.")
x, y, dir = OLD_MAN
add.(N, x, y, [page(p1, char: "aOld Man 1", dir: dir), sw_page(page(p2, char: "aOld Man 1", dir: dir), SW_START),
               sw_page(page(p3, char: "aOld Man 1", dir: dir), SW_DONE)])
File.binwrite(mapfile(MAP), Marshal.dump(m))

# ---- names for the switches and variable
sf = File.join(D, "System.rxdata"); sys = Marshal.load(File.binread(sf))
iv(sys, :switches)[SW_START] = "Graves quest started"; iv(sys, :switches)[SW_DONE] = "Graves done"
iv(sys, :variables)[V_PAINTED] = "Graves painted"
set(sys, magic_number: iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))

# ---- the Lime Bucket (key item)
items = Marshal.load(File.binread(File.join(D, "items.dat")))
it = dup(items[:MARYSPARCEL])
desc = "A bucket of white lime from the kilns. Used to paint graves so no one steps on them."
{ id: :LIMEBUCKET, real_name: "Lime Bucket", real_name_plural: "Lime Buckets", real_description: desc }.each { |k, v| it.instance_variable_set(:"@#{k}", v) }
items[:LIMEBUCKET] = it
File.binwrite(File.join(D, "items.dat"), Marshal.dump(items))
pf = File.join(P, "items.txt"); raw = File.binread(pf); bom = raw.start_with?("\xEF\xBB\xBF".b)
tx = raw.force_encoding("UTF-8").sub(/\A\uFEFF/, ""); nl = tx.include?("\r\n") ? "\r\n" : "\n"
body = ["[LIMEBUCKET]", "Name = Lime Bucket", "NamePlural = Lime Buckets", "Pocket = 8", "Price = 0", "Flags = KeyItem", "Description = #{desc}", ""].join(nl)
re = /^\[LIMEBUCKET\][^\n]*\n(?:(?!\[|#-).*\n?)*/
tx = tx =~ re ? tx.sub(re) { body } : tx.rstrip + "#{nl}#-------------------------------#{nl}" + body
File.binwrite(pf, (bom ? "\xEF\xBB\xBF".b : "".b) + tx.b)
puts "Route 7 graves: #{GRAVES.map { |g| g.join(",") }.join("  ")}; old man #{OLD_MAN.first(2).join(",")}"
icon = "game/Graphics/Items/LIMEBUCKET.png"
File.binwrite(icon, File.binread("game/Graphics/Items/WAILMERPAIL.png")) unless File.exist?(icon)   # (a pail, for now)
