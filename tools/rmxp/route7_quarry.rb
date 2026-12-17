# Route 7 quarry: working Pokémon and the quarry boss (build sheet, Dec 17).
#   Machoke carry blocks between the cliff face and the stone sled, Tauros waits harnessed to the sled,
#   Numel paces in front of the kilns, and the quarry boss watches by the sled.
#   A spot left nil isn't built yet (waiting for Britain to paint/mark it).
# Usage: ruby tools/rmxp/route7_quarry.rb game      (re-runnable: replaces the events it makes; run after route7_kilns.rb)
require_relative "stubs"
D = "game/Data"; MAP = 170; SW_KILNS = 95

# ---- where things go (x, y)
NUMEL = [24, 55]          # in front of the kilns (off the chute paths, which are above them); paces 2 left and back
# The Machoke walk straight up and down a column, from the cliff face (top) to the sled (bottom).
# The big pit, east side, beside the stairs: Britain's boulders at the cliff face (18-20, 20-21), her cart
# with a boulder on it at (19-20, 28), two Tauros side by side in front of it facing south (toward Tiberias).
MACHOKES = [[20, 22, 27, :bottom], [19, 22, 27, :top]]   # [x, top y (at the cliff face), bottom y (at the cart), starts at]
TAUROS = [[20, 29, :down], [19, 29, :down]]   # in front of the cart, [x, y, facing]
BOSS = [18, 24, :right]   # near the sled, watching the Machoke, [x, y, facing]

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

m = load_map(MAP)
evs = iv(m, :events)
# (an event keeps its id when rebuilt, so saved self switches still point at it)
old_ids = evs.select { |_, e| iv(e, :name) =~ /\A(Machoke \d|Tauros( \d)?|Numel|Quarry boss)\z/ }.to_h { |id, e| [iv(e, :name), id] }
evs.delete_if { |_, e| iv(e, :name) =~ /\A(Machoke \d|Tauros( \d)?|Numel|Quarry boss)\z/ }
add = ->(name, x, y, pages) { id = old_ids[name] || ((evs.keys + old_ids.values).max || 0) + 1; evs[id] = set(dup($tmpl_event), id: id, name: name, x: x, y: y, pages: pages); id }
built = []

if NUMEL
  pace = route([:left, 2], [:wait, 40], [:turn_up], [:wait, 40], [:right, 2], [:wait, 40], [:turn_up], [:wait, 40])
  cold = cry(:NUMEL, "Numel is curled up by the cold kilns. ▸ It's waiting for a fire.")
  warm = cry(:NUMEL, "Numel is warming itself by the kiln. ▸ The fire inside its hump never goes out.")
  add.("Numel", *NUMEL, [page(cold, char: "Followers/NUMEL", dir: :up, moves: pace, speed: 2, freq: 3, step: true),
                         page(warm, char: "Followers/NUMEL", dir: :up, sw: SW_KILNS, moves: deep = pace.map { |c| dup(c) }, speed: 2, freq: 3, step: true)])
  built << "Numel #{NUMEL.join(",")}"
end

MACHOKES.each_with_index do |(x, top, bottom, start), i|
  n = bottom - top
  carry = cry(:MACHOKE, "Machoke is carrying a block ▸ bigger than you are!")
  # (they start at opposite ends, so they don't move in step)
  walk = start == :bottom ? route([:up, n], [:wait, 30], [:turn_down], [:down, n], [:wait, 30], [:turn_up])
                          : route([:down, n], [:wait, 30], [:turn_up], [:up, n], [:wait, 30], [:turn_down])
  add.("Machoke #{i + 1}", x, start == :bottom ? bottom : top,
       [page(carry, char: "Followers/MACHOKE", dir: start == :bottom ? :up : :down, moves: walk, speed: 3, freq: 4)])
  built << "Machoke #{i + 1} #{x},#{top}-#{bottom}"
end
TAUROS.each_with_index do |(x, y, dir), i|
  add.("Tauros #{i + 1}", x, y, [page(cry(:TAUROS, "Tauros is harnessed to the stone cart. ▸ It's waiting for the load."),
                                      char: "Followers/TAUROS", dir: dir, step: true, fix: true)])
  built << "Tauros #{i + 1} #{x},#{y}"
end
if BOSS
  add.("Quarry boss", BOSS[0], BOSS[1], [page(talk("Quarry boss", "Herod wants his palace done by spring. ▸ We cut stone from sunup to sundown.",
                                                     "See those wedges in the rock? ▸ We pound them in, then pour water on them.",
                                                     "The wood swells, and the stone cracks loose. ▸ Machoke does the carrying.",
                                                     "Half the men here didn't choose this work. ▸ Herod's men brought them from all over Galilee."),
                                                char: "Man 2", dir: BOSS[2])])
  built << "Quarry boss #{BOSS.first(2).join(",")}"
end
File.binwrite(mapfile(MAP), Marshal.dump(m))
sf = File.join(D, "System.rxdata"); sys = Marshal.load(File.binread(sf))
set(sys, magic_number: iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "Route 7 quarry: #{built.join("; ")}"
