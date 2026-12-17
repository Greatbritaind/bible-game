# Route 7 quarry: the column yard (build sheet, Dec 17). The second quarry scene, in the open floor between
# the north stairs, the west cliff, the south-west stairs and the tall rock pillar.
#   Machop chisel blocks, Rhyhorn nudges column drums, Mudbray carries water down from the north stairs,
#   Nikias the Greek architect stands by his plans table, a stonecutter works beside the Machop.
#   The rubble by the pillar: a Rock Smash rock (wild Graveler) and a hidden Nugget.
#   Claude placed everything (Britain edits around it); the blocks and drums are painted with the boulder
#   tile she used at the cliff face (1199). The plans table is an event spot: paint a table there.
#   Not built yet: the Quarryman trainer (needs his team from the Route 7 plan).
# Usage: ruby tools/rmxp/route7_yard.rb game      (re-runnable: replaces the events it makes)
require_relative "stubs"
module GameData; class Encounter; end; end
D = "game/Data"; P = "game/PBS"; MAP = 170

# ---- where things go (x, y)
BLOCKS = [[11, 32], [12, 32], [13, 32], [11, 34], [12, 34], [13, 34]]   # two short rows of blocks being shaped
DRUMS = [[16, 38], [17, 37], [17, 39], [18, 38]]                        # round column drums, east of Rhyhorn's path
BOULDER = 1199                                                           # (layer 2)
MACHOPS = [[10, 32, :right], [14, 34, :left]]                           # each beside a block, facing it
STONECUTTER = [10, 34, :right]
MUDBRAY = [9, 30, 33]          # x, from (just below the north stairs) .. to (beside the blocks)
RHYHORN = [38, 15, 12]         # y, from x (beside the drums) .. to x (short of the south-west stairs)
ARCHITECT = [20, 32, :left]    # east of the pillar, facing the yard
PLANS = [20, 33]               # the table with his scroll (paint the table here)
SMASH = [19, 34]               # in the rubble by the pillar
HIDDEN = [16, 35]              # the Nugget, tucked in the rubble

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

m = load_map(MAP)
evs = iv(m, :events)
NAMES = /\A(Machop \d|Rhyhorn|Mudbray|Architect|Architect's plans|Stonecutter|SmashRock|HiddenItem)\z/
# (SmashRock / HiddenItem: only the ones at this script's spots; Britain has her own copies elsewhere)
mine = ->(e) { iv(e, :name) =~ NAMES && (iv(e, :name) !~ /\A(SmashRock|HiddenItem)\z/ || [SMASH, HIDDEN].include?([iv(e, :x), iv(e, :y)])) }
old_ids = evs.select { |_, e| mine.(e) }.to_h { |id, e| [iv(e, :name), id] }
evs.delete_if { |_, e| mine.(e) }
add = ->(name, x, y, pages) { id = old_ids[name] || ((evs.keys + old_ids.values).max || 0) + 1; evs[id] = set(dup($tmpl_event), id: id, name: name, x: x, y: y, pages: pages); id }
put = ->(name, x, y, e) { id = old_ids[name] || ((evs.keys + old_ids.values).max || 0) + 1; evs[id] = set(e, id: id, name: name, x: x, y: y); id }

# ---- the blocks and drums (boulder tiles on layer 2)
t = iv(m, :data); raw = t.d; w, h = raw[4, 8].unpack("l<2"); d = raw[20..].unpack("s<*")
(BLOCKS + DRUMS).each { |x, y| d[w * h + y * w + x] = BOULDER }
t.d = raw[0, 20] + d.pack("s<*")

MACHOPS.each_with_index do |(x, y, dir), i|
  add.("Machop #{i + 1}", x, y, [page(cry(:MACHOP, "Machop chips away at the stone. ▸ Tap, tap, tap. It never gets tired."),
                                      char: "Followers/MACHOP", dir: dir, step: true, fix: true)])
end
x, y0, y1 = MUDBRAY; n = y1 - y0
add.("Mudbray", x, y0, [page(cry(:MUDBRAY, "Mudbray carries two big water jars. ▸ It doesn't spill a drop."), char: "Followers/MUDBRAY",
                             moves: route([:down, n], [:wait, 30], [:turn_up], [:up, n], [:wait, 30], [:turn_down]), speed: 3, freq: 4)])
y, x0, x1 = RHYHORN; n = x0 - x1
add.("Rhyhorn", x0, y, [page(cry(:RHYHORN, "Rhyhorn nudges a round stone drum along. ▸ Slowly. Very slowly."), char: "Followers/RHYHORN", dir: :left,
                             moves: route([:left, n], [:wait, 40], [:turn_right], [:right, n], [:wait, 40], [:turn_left]), speed: 2, freq: 3)])
add.("Architect", ARCHITECT[0], ARCHITECT[1],
     [page(talk("Architect", "I'm Nikias, from Greece. ▸ Herod hired me to build his city.",
                "Columns, a palace, even a stadium. ▸ Tiberias will look just like Rome!",
                "The people here call it a city of graves. ▸ I just call it work."), char: "trainer_GENTLEMAN", dir: ARCHITECT[2])])
add.("Architect's plans", *PLANS, [page(narr("A scroll covered in drawings of columns ▸ and a grand palace by the lake."))])
add.("Stonecutter", STONECUTTER[0], STONECUTTER[1],
     [page(talk("Stonecutter", "Measure twice, cut once. ▸ My father taught me that.",
                "Herod's architect wants every block perfect. ▸ Machop helps with the rough parts."), char: "NPC Stonecutter", dir: STONECUTTER[2])])

# ---- the rubble: a Rock Smash rock (copied from Route 3) and a hidden Nugget (copied from Route 2)
put.("SmashRock", *SMASH, ev_of(31, 22))
hid = ev_of(21, 27)
iv(iv(hid, :pages)[0], :list).each { |c| iv(c, :parameters)[1] = "pbItemBall(:NUGGET)" if iv(c, :code) == 111 }
put.("HiddenItem", *HIDDEN, hid)
File.binwrite(mapfile(MAP), Marshal.dump(m))

# ---- Rock Smash finds Graveler here
en = Marshal.load(File.binread(File.join(D, "encounters.dat")))
key = :"#{MAP}_0"
e = en[key] || dup(en[:"154_0"]).tap { |x| x.instance_variable_set(:@types, {}); x.instance_variable_set(:@step_chances, {}) }
types = iv(e, :types).merge(RockSmash: [[100, :GRAVELER, 27, 29]]); chances = iv(e, :step_chances).merge(RockSmash: 50)
{ id: key, map: MAP, version: 0, types: types, step_chances: chances }.each { |k, v| e.instance_variable_set(:"@#{k}", v) }
en[key] = e
File.binwrite(File.join(D, "encounters.dat"), Marshal.dump(en))
f = File.join(P, "encounters.txt"); s = File.read(f, encoding: "bom|utf-8")
block = format("[%03d] # Route 7\n", MAP) + types.map { |ty, list| (chances[ty].to_i > 0 ? "#{ty},#{chances[ty]}\n" : "#{ty}\n") + list.map { |wt, sp, a, b| "    #{wt},#{sp},#{a},#{b}\n" }.join }.join
re = /^\[#{format('%03d', MAP)}\][^\n]*\n(?:(?!\[|#-).*\n?)*/
s = s =~ re ? s.sub(re) { block } : s.rstrip + "\n#-------------------------------\n" + block
File.write(f, "\uFEFF" + s)

sf = File.join(D, "System.rxdata"); sys = Marshal.load(File.binread(sf))
set(sys, magic_number: iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "Route 7 column yard: #{evs.values.map { |x| iv(x, :name) }.grep(NAMES).sort.join(", ")}"
