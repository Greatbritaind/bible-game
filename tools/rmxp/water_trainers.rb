# Trainers out on the water (Britain, Dec 16):
#  - Sea of Galilee (map 154): a fisherman in each of the two boats she drew. They stay in the boat
#    ("[boat]" in the name: RTJ Trainer Look lets them see across water and battle without rowing
#    over) and look around now and then.
#  - Route 6 (map 155): two swimmers. One swims back and forth; one spins around at random.
# Trainer data goes in PBS/trainers.txt and Data/trainers.dat. Re-runnable (replaces its own events).
require_relative "stubs"
require_relative "lib"
module GameData; class Trainer; end; end

def mapfile(id) = format("game/Data/Map%03d.rxdata", id)
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
def deep(o) = Marshal.load(Marshal.dump(o))

TRAINERS = [
  { map: 154, x: 45, y: 22, type: :FISHERMAN, name: "Gideon", sight: 4, boat: true, gfx: "Trainer_FISHERMAN", dir: 4, glance: [4, 2],
    intro: ["\\bGideon: Ahoy! You can't catch fish from the shore.", "\\bLet's battle out here!"],
    after: ["\\bGideon: The fish heard us battling.", "\\bNow they all swam away."],
    lose: "You almost sank my boat!", team: [[:GOLDEEN, 25], [:POLIWAG, 25]] },
  { map: 154, x: 45, y: 37, type: :FISHERMAN, name: "Lemuel", sight: 4, boat: true, gfx: "aFisherman2", dir: 4, glance: [4, 8],
    intro: ["\\bLemuel: I fished all night and caught nothing.", "\\bMaybe I'll catch a win!"],
    after: ["\\bLemuel: Maybe I'll try the other side of the boat."],
    lose: "Nothing again!", team: [[:WOOPER, 25], [:PSYDUCK, 26]] },
  { map: 155, x: 47, y: 49, type: :SWIMMER_M, name: "Elkan", sight: 3, gfx: "trainer_TUBER_M", dir: 6, laps: 6,
    intro: ["\\bElkan: I swim laps every morning!", "\\bCan you keep up with me?"],
    after: ["\\bElkan: Ten more laps, then breakfast."],
    lose: "I'm out of breath!", team: [[:PSYDUCK, 28], [:WINGULL, 28]] },
  { map: 155, x: 62, y: 35, type: :SWIMMER_F, name: "Zuri", sight: 3, gfx: "trainer_SWIMMER2_F", dir: 2, spin: true,
    intro: ["\\rZuri: Whee! I'm spinning in the water!", "\\rNow I'm dizzy. Let's battle!"],
    after: ["\\rZuri: Everything is still spinning."],
    lose: "So... dizzy...", team: [[:GOLDEEN, 28], [:SURSKIT, 28], [:LOTAD, 29]] },
]

# ---- the events: a copy of Nadab (map 154), the Sea's swimmer
TEMPLATE = iv(load_map(154), :events).values.find { |e| iv(e, :name).to_s.include?("Nadab") } or abort "no Nadab"
def mc(code, params = []) = deep(iv(iv(iv(TEMPLATE, :pages)[0], :move_route), :list).first).tap { |c| setv(c, code: code, parameters: params) }
def text(lines, ind = 0) = lines.map { |l| cmd(101, ind, [l]) }

maps = {}
TRAINERS.each do |t|
  m = (maps[t[:map]] ||= load_map(t[:map]))
  evs = iv(m, :events)
  evs.delete_if { |_, e| iv(e, :name).to_s =~ /\ATrainer\(\d+\) #{t[:name]}\b/ }
  id = (evs.keys.max || 0) + 1
  e = deep(TEMPLATE)
  setv(e, id: id, name: "Trainer(#{t[:sight]}) #{t[:name]}#{t[:boat] ? " [boat]" : ""}", x: t[:x], y: t[:y])
  p0, p1 = iv(e, :pages)
  [p0, p1].each do |pg|
    setv(iv(pg, :graphic), character_name: t[:gfx], direction: t[:dir], pattern: 0)
  end
  # the battle page (as Nadab's)
  setv(p0, list: [
    cmd(355, 0, ["pbTrainerIntro(:#{t[:type]})"]),
    cmd(355, 0, ["pbNoticePlayer(get_self)"]),
    *text(t[:intro]),
    cmd(111, 0, [12, "TrainerBattle.start(:#{t[:type]}, \"#{t[:name]}\")"]),
    cmd(123, 1, ["A", 0]),
    cmd(0, 1, []),
    cmd(412, 0, []),
    cmd(355, 0, ["pbTrainerEnd"]),
    cmd(0, 0, []),
  ])
  setv(p1, list: [*text(t[:after]), cmd(0, 0, [])])
  # how they move: a look around (boats), laps, or spinning
  route = iv(p0, :move_route)
  list =
    if t[:glance] then [mc(45, ["rtj_glance(#{t[:glance][0]}, #{t[:glance][1]})"]), mc(15, [40])]
    elsif t[:laps] then [*Array.new(t[:laps]) { mc(3) }, mc(15, [20]), *Array.new(t[:laps]) { mc(2) }, mc(15, [20])]
    else [mc(24), mc(15, [10])]
    end
  setv(route, list: list + [mc(0)], repeat: true, skippable: true)
  setv(p0, move_type: 3, move_frequency: t[:laps] ? 4 : 3, move_speed: 3, walk_anime: true, step_anime: !!t[:laps])
  setv(p1, move_type: 0, direction_fix: false)
  evs[id] = e
  puts "map #{t[:map]}: #{iv(e, :name)} at #{t[:x]},#{t[:y]}"
end
maps.each { |id, m| File.binwrite(mapfile(id), Marshal.dump(m)) }

# ---- the trainers' teams
dat = "game/Data/trainers.dat"
td = Marshal.load(File.binread(dat))
tmpl = td[[:SWIMMER_M, "Nadab", 0]]
TRAINERS.each do |t|
  x = deep(tmpl)
  setv(x, id: [t[:type], t[:name], 0], trainer_type: t[:type], real_name: t[:name], version: 0, items: [], real_lose_text: t[:lose],
          pokemon: t[:team].map { |s, l| { species: s, level: l } })
  td[[t[:type], t[:name], 0]] = x
end
File.binwrite(dat, Marshal.dump(td))
pbs = "game/PBS/trainers.txt"
raw = File.binread(pbs)
bom = raw.start_with?("\xEF\xBB\xBF".b)
s = raw.force_encoding("UTF-8").sub(/\A﻿/, "")
nl = s.include?("\r\n") ? "\r\n" : "\n"
TRAINERS.each do |t|
  head = "[#{t[:type]},#{t[:name]}]"
  block = [head, "LoseText = #{t[:lose]}", *t[:team].map { |sp, l| "Pokemon = #{sp},#{l}" }].join(nl) + nl
  if (i = s.index(head + nl))
    nxt = s.index(/^(\[|#-)/, i + head.size) || s.size
    s = s[0...i] + block + s[nxt..]
  else
    s = s.rstrip + nl + "#-------------------------------" + nl + block
  end
end
File.binwrite(pbs, (bom ? "\xEF\xBB\xBF".b : "".b) + s.b)

sf = "game/Data/System.rxdata"
sys = Marshal.load(File.binread(sf))
sys.instance_variable_set(:@magic_number, iv(sys, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(sys))
puts "trainers: #{TRAINERS.map { |t| t[:name] }.join(', ')}"
