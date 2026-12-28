# Stadium crowd (Britain, Dec 27): people walk, run, cheer and talk on all three floors, and more people
# on floors 1 and 2. Only people (events) change here, never tiles: the floors carry Britain's edits.
# New people are named "Crowd: ..." so a rerun takes them out and puts them back. Re-runnable.
require_relative "stubs"
D = "game/Data"; F1 = 182; F2 = 184; F3 = 185
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
def u(s) = s.to_s.dup.force_encoding("UTF-8")
$tmpl = iv(load_map(156), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
$cmd0 = iv(iv($tmpl, :pages)[0], :list)[0]; $mv0 = iv(iv(iv($tmpl, :pages)[0], :move_route), :list).last
def cmd(code, ind, prm) = set(dup($cmd0), code: code, indent: ind, parameters: prm)
def mv(code, prm = []) = set(dup($mv0), code: code, parameters: prm)
def say(name, col, boxes)
  boxes.each_with_index.flat_map do |b, n|
    l1, l2 = b.split("\n", 2)
    [cmd(101, 0, [(n == 0 ? "\\#{col}#{name}: " : "\\#{col}") + l1])] + (l2 ? [cmd(401, 0, [l2])] : [])
  end
end
DIRS = { down: 2, left: 4, right: 6, up: 8 }
STEP = { down: 1, left: 2, right: 3, up: 4 }; TURN = { down: 16, left: 17, right: 18, up: 19 }
OPP = { down: :up, up: :down, left: :right, right: :left }
# routes
def wait(f) = mv(15, [f])
def chat(face, field) = [mv(TURN[face]), wait(100), mv(TURN[field]), wait(40), mv(TURN[face]), wait(60)]   # talking, glancing at the field
def browse(face) = [mv(TURN[face]), wait(120), mv(TURN[:down]), wait(30), mv(TURN[face]), wait(80)]
def cheer(face) = [mv(TURN[face]), mv(14, [0, 0]), wait(6), mv(14, [0, 0]), wait(90)]                  # hop, hop
def lap(dir, n, pause = 30) = [*[mv(STEP[dir])] * n, wait(pause), *[mv(STEP[OPP[dir]])] * n, wait(pause)]
def loop(a, n, b, m) = [*[mv(STEP[a])] * n, *[mv(STEP[b])] * m, *[mv(STEP[OPP[a]])] * n, *[mv(STEP[OPP[b]])] * m]
def stretch = [mv(TURN[:left]), wait(30), mv(TURN[:right]), wait(30), mv(TURN[:down]), mv(14, [0, 0]), wait(50)]
def lookaround(face) = [mv(TURN[face]), wait(90), mv(TURN[:left]), wait(30), mv(TURN[:right]), wait(30)]
def animate(pg, route, speed: 3, freq: 4, step: false)
  set(iv(pg, :move_route), repeat: true, skippable: false, list: route + [dup($mv0)])
  set(pg, move_type: 3, move_speed: speed, move_frequency: freq, step_anime: step, walk_anime: true)
end
def person(name, x, y, char, dir, col, lines, route, **o)
  pg = dup(iv($tmpl, :pages)[0])
  set(iv(pg, :condition), switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  set(iv(pg, :graphic), character_name: char, character_hue: 0, direction: DIRS[dir], pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  set(pg, through: false, always_on_top: false, direction_fix: false, trigger: 0,
          list: say(name.sub(/\ACrowd: /, "").sub(/ \d\z/, ""), col, lines) + [cmd(0, 0, [])])
  animate(pg, route, **o)
  set(dup($tmpl), name: name, x: x, y: y, pages: [pg])
end

CROWD = {
  F1 => [
    person("Crowd: Shopper", 4, 11, "aWoman 2", :left, "r", ["These lamps cost more than last year.", "Everything near the palace costs more."], browse(:left)),
    person("Crowd: Fish buyer", 26, 14, "NPC 21", :right, "b", ["Is this salted fish from Magdala?", "Magdala's salted fish is the best around."], browse(:right)),
    person("Crowd: Mother", 9, 6, "aWoman 1", :up, "r", ["One loaf, please.", "We'll eat it up in the stands."], browse(:up)),
    person("Crowd: Girl", 10, 6, "NPC 08", :up, "r", ["Mama says I can watch one battle.", "Then we go home."], lookaround(:up)),
    person("Crowd: Traveler", 12, 6, "NPC 20", :right, "b", ["We walked all the way from Nain\nfor the games!"], lap(:right, 5), freq: 4),
    person("Crowd: Traveler's wife", 12, 7, "NPC 11", :right, "r", ["My feet hurt.", "But it's worth it!"], lap(:right, 5), freq: 4),
    person("Crowd: Walker", 18, 7, "NPC 16", :right, "r", ["Have you seen the palace?", "They say the floors shine like water."], lap(:right, 4, 60)),
    person("Crowd: Boy", 6, 19, "NPC 02", :right, "b", ["I'm going to be a runner someday!", "Watch how fast I am!"], loop(:right, 5, :down, 1), speed: 4, freq: 5),
    person("Crowd: Fan 1", 19, 18, "NPC 04", :right, "b", ["Who do you think will win today?"], chat(:right, :up)),
    person("Crowd: Fan 2", 20, 18, "NPC 24", :left, "b", ["Menahem, of course.\nNobody beats him.", "I heard the next one up got scared\nand hid!"], chat(:left, :up)),
    person("Crowd: Patrol", 17, 20, "aHerod Guard", :right, "b", ["Keep moving.", "No trouble in the king's stadium."], lap(:right, 6, 50)),
    person("Crowd: Old man", 24, 19, "aOld Man 1", :left, "b", ["When I was young, there was no city here.\nJust fields and old graves.", "Then the king built Tiberias\nright on top."], lookaround(:left))
  ],
  F2 => [
    person("Crowd: Cheering fan 1", 13, 18, "NPC 05", :up, "b", ["Go, Menahem!"], cheer(:up)),
    person("Crowd: Cheering fan 2", 17, 18, "NPC 23", :up, "r", ["Menahem! Menahem! Menahem!"], cheer(:up)),
    person("Crowd: Orpah's friend", 9, 6, "NPC 11", :left, "r", ["Orpah drags me to every game.", "I just come for the snacks."], chat(:left, :down)),
    person("Crowd: Abital's friend", 21, 6, "NPC 20", :right, "b", ["We came from Capernaum.", "The city is so loud compared to home!"], chat(:right, :down)),
    person("Crowd: Snack seller", 13, 7, "Market Vendor2", :right, "b", ["Dates! Figs! Roasted nuts!", "Get them while the games are on!"], lap(:right, 5, 45)),
    person("Crowd: Boy", 7, 19, "NPC 02", :right, "b", ["Faster! Faster!", "I want to see a Ponyta race!"], loop(:right, 5, :down, 1), speed: 4, freq: 5),
    person("Crowd: Fan 1", 25, 15, "NPC 07", :right, "b", ["Some people back home say\nthese games are too Greek."], chat(:right, :left)),
    person("Crowd: Fan 2", 26, 15, "NPC 13", :left, "b", ["Maybe.", "But I just love the Pokémon battles."], chat(:left, :left)),
    person("Crowd: Mother", 5, 17, "aWoman 2", :right, "r", ["Stay close!", "There are so many people today."], chat(:right, :right)),
    person("Crowd: Girl", 6, 17, "NPC 08", :left, "r", ["I can't see! Everyone is so tall!"], cheer(:up)),
    person("Crowd: Old fan", 22, 19, "NPC 10", :up, "b", ["I've watched every game since\nthe king built this place.", "That Menahem has never lost here."], cheer(:up))
  ]
}
# people already there: what they do
MOVES = {
  F1 => { "Lamp seller" => lookaround(:right), "Glass seller" => lookaround(:right), "Perfume seller" => lookaround(:left),
          "Fish seller" => lookaround(:left), "Bread seller" => lookaround(:down), "Cushion seller" => lookaround(:down), "Apprentice" => lookaround(:right) },
  F2 => { "Fan Talmai" => cheer(:right), "Fan Gilad" => cheer(:left), "Fan Orpah" => chat(:right, :down), "Fan Abital" => chat(:left, :down),
          "Scribe" => lookaround(:down) },
  F3 => { "Runner Nikon" => [lap(:right, 4, 20), { speed: 5, freq: 6 }], "Runner Philo" => [lap(:left, 4, 20), { speed: 5, freq: 6 }],
          "Runner Damon" => [lap(:up, 3, 20), { speed: 5, freq: 6 }], "Runner Ari" => [lap(:left, 4, 20), { speed: 5, freq: 6 }],
          "Wrestler Kosmas" => [stretch, { step: true }], "Wrestler Leon" => [stretch, { step: true }], "Wrestler Theon" => [stretch, { step: true }] }
}
WARPS = { F2 => { "Stairs down" => [F1, 11, 4], "Stairs up" => [F3, 19, 4] } }   # her doors moved on floors 1 and 3

[F1, F2, F3].each do |mid|
  m = load_map(mid); evs = iv(m, :events)
  evs.delete_if { |_, e| u(iv(e, :name)).start_with?("Crowd: ") }
  (MOVES[mid] || {}).each do |nm, v|
    route, opts = v[1].is_a?(Hash) ? v : [v, {}]
    e = evs.values.find { |ev| u(iv(ev, :name)) == nm } or (warn "missing #{nm}"; next)
    iv(e, :pages).each { |pg| animate(pg, route, **opts) }
  end
  (WARPS[mid] || {}).each do |nm, (to, tx, ty)|
    e = evs.values.find { |ev| u(iv(ev, :name)) == nm }
    iv(e, :pages).each { |pg| iv(pg, :list).each { |c| (pr = iv(c, :parameters); pr[1, 3] = [to, tx, ty]) if iv(c, :code) == 201 } }
  end
  (CROWD[mid] || []).each { |e| id = (evs.keys.max || 0) + 1; evs[id] = set(e, id: id) }
  File.binwrite(mapfile(mid), Marshal.dump(m))
  puts "#{mid}: #{evs.size} events"
end
