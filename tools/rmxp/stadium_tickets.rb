# Stadium tickets and Herod's box attendant (Britain, Dec 28).
# Tickets: a seller stands on the left of her counter by the front door (182: counter at x12, y20-21).
# Coming in from Tiberius without a ticket for today, he calls you over: you're walked to the right side of
# the counter (13,20) and offered a ticket for 100. Yes: in you go, for the rest of the day (variable 43
# holds the date, from the same clock as day and night). No, or not enough money: back out to Tiberius.
# Talking to him across the counter later says your ticket is good (or sells you one).
# Herod's Box Seat (186): an attendant sweeps around the empty seat. Herod only comes for the big games.
# Only events change, never tiles. Re-runnable.
require_relative "stubs"
D = "game/Data"; F1 = 182; BOX = 186; TIB = 172
SW = 100; VAR = 43; PRICE = 100
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
def u(s) = s.to_s.dup.force_encoding("UTF-8")
$tmpl = iv(load_map(156), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
$cmd0 = iv(iv($tmpl, :pages)[0], :list)[0]; $mv0 = iv(iv(iv($tmpl, :pages)[0], :move_route), :list).last
def cmd(code, ind, prm) = set(dup($cmd0), code: code, indent: ind, parameters: prm)
def mv(code, prm = []) = set(dup($mv0), code: code, parameters: prm)
def route(list, repeat: false) = set(dup(iv(iv($tmpl, :pages)[0], :move_route)), repeat: repeat, skippable: false, list: list + [dup($mv0)])
def say(name, col, boxes, ind = 0)
  boxes.each_with_index.flat_map do |b, n|
    l1, l2 = b.split("\n", 2)
    [cmd(101, ind, [(n == 0 && name ? "\\#{col}#{name}: " : "\\#{col}") + l1])] + (l2 ? [cmd(401, ind, [l2])] : [])
  end
end
def page(list, char: "", dir: 2, trigger: 0, sw: nil)
  pg = dup(iv($tmpl, :pages)[0])
  set(iv(pg, :condition), switch1_valid: !sw.nil?, switch1_id: sw || 1, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  set(iv(pg, :graphic), character_name: char, character_hue: 0, direction: dir, pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  set(iv(pg, :move_route), repeat: true, skippable: false, list: [dup($mv0)])
  set(pg, move_type: 0, move_speed: 3, move_frequency: 3, walk_anime: true, step_anime: false, direction_fix: false,
          through: false, always_on_top: false, trigger: trigger, list: list + [cmd(0, 0, [])])
end
TODAY = 'pbGetTimeNow.strftime("%Y%m%d").to_i'
HAS = "$game_variables[#{VAR}] == #{TODAY}"
SELLER = "aMarket Vendor1"; NAME = "Ticket seller"
# offer a ticket at indent i; on no/no money run `out` (list of commands at indent i+1/i+2)
def offer(i, out)
  [*say(nil, "b", ["A ticket is 100. It's good all day.\\G", "Want one?"], i),
   cmd(102, i, [["Yes", "No"], 2]),
   cmd(402, i, [0, "Yes"]),
   cmd(111, i + 1, [12, "$player.money >= #{PRICE}"]),
   cmd(355, i + 2, ["$player.money -= #{PRICE}"]), cmd(355, i + 2, ["$game_variables[#{VAR}] = #{TODAY}"]),
   cmd(250, i + 2, [set(Object.const_get(:RPG)::AudioFile.allocate, name: "Mart buy item", volume: 80, pitch: 100)]),
   *say(nil, "b", ["Here's your ticket!", "Come and go as much as you like today."], i + 2),
   cmd(0, i + 2, []), cmd(411, i + 1, []),
   *say(nil, "b", ["Oh no. You don't have enough money."], i + 2), *out.map { |c| set(dup(c), indent: iv(c, :indent) + i + 2) },
   cmd(0, i + 2, []), cmd(412, i + 1, []), cmd(0, i + 1, []),
   cmd(402, i, [1, "No"]),
   *say(nil, "b", ["Okay. Come back when you want\nto see the games."], i + 1), *out.map { |c| set(dup(c), indent: iv(c, :indent) + i + 1) },
   cmd(0, i + 1, []), cmd(404, i, [])]
end
OUT = dup(iv(iv(iv(load_map(161), :events).values.find { |e| iv(e, :name) == "Exit" }, :pages)[0], :list))[0..-2]
OUT.each { |c| iv(c, :parameters).replace([0, TIB, 44, 23, 2, 1]) if iv(c, :code) == 201 }
LEAVE = [cmd(209, 0, [-1, route([mv(3), mv(3), mv(1)])]), cmd(210, 0, []), *OUT]   # turn round and walk out the door

# --- floor 1: the seller, and the check when you walk in
m = load_map(F1); evs = iv(m, :events)
evs.delete_if { |_, e| ["Ticket seller", "Ticket check"].include?(u(iv(e, :name))) }
talk = [cmd(111, 0, [12, HAS]), *say(NAME, "b", ["Your ticket is good for today.", "Enjoy the games!"], 1), cmd(0, 1, []), cmd(411, 0, []),
        *say(NAME, "b", ["Welcome to the king's stadium!"], 1), *offer(1, []), cmd(0, 1, []), cmd(412, 0, [])]
check = [cmd(355, 0, ["pbExclaim($game_player)"]), cmd(106, 0, [8]),
         cmd(209, 0, [-1, route([mv(29, [4]), mv(2), mv(2), mv(17)])]), cmd(210, 0, []),
         *say(NAME, "b", ["Welcome to the king's stadium!", "You'll need a ticket to go in."]),
         *offer(0, LEAVE), cmd(121, 0, [SW, SW, 1])]
[["Ticket seller", 11, 20, [page(talk, char: SELLER, dir: 6)]],
 ["Ticket check", 0, 0, [page([], dir: 2), page(check, sw: SW, trigger: 3)]]].each do |n, x, y, pages|
  id = evs.keys.max + 1; evs[id] = set(dup($tmpl), id: id, name: n, x: x, y: y, pages: pages)
end
File.binwrite(mapfile(F1), Marshal.dump(m))
# the front door turns the check on when you have no ticket for today
t = load_map(TIB); door = iv(t, :events).values.find { |e| iv(e, :name) == "Door: Stadium" }
iv(door, :pages).each do |pg|
  l = iv(pg, :list); l.reject! { |c| iv(c, :code) == 355 && u(iv(c, :parameters)[0]).include?("$game_switches[#{SW}]") }
  i = l.index { |c| iv(c, :code) == 201 }
  l.insert(i, cmd(355, iv(l[i], :indent), ["$game_switches[#{SW}] = !(#{HAS})"]))
end
File.binwrite(mapfile(TIB), Marshal.dump(t))
# --- Herod's box: the attendant sweeps around the seat (walkable ring x4-12, y6-9; the seat is x7-9, y7)
b = load_map(BOX); bevs = iv(b, :events)
bevs.delete_if { |_, e| u(iv(e, :name)) == "Attendant" }
sweep = ->(dir, n) { (1..n).flat_map { [mv(dir), mv(15, [24])] } }   # a step, then sweeping on the spot (step animation)
pg = page(say("Attendant", "r", ["The king isn't here today.", "He only comes for the big games.", "I keep his seat clean for when he does."]), char: "NPC 16", dir: 6)
set(iv(pg, :move_route), repeat: true, skippable: false, list: sweep.(3, 8) + sweep.(1, 3) + sweep.(2, 8) + sweep.(4, 3) + [dup($mv0)])
set(pg, move_type: 3, move_speed: 3, move_frequency: 4, step_anime: true)
id = (bevs.keys.max || 0) + 1; bevs[id] = set(dup($tmpl), id: id, name: "Attendant", x: 4, y: 6, pages: [pg])
File.binwrite(mapfile(BOX), Marshal.dump(b))
sf = "#{D}/System.rxdata"; sys = Marshal.load(File.binread(sf))
iv(sys, :switches)[SW] = "Stadium: ticket check"; iv(sys, :variables)[VAR] = "Stadium ticket (date)"
set(sys, magic_number: iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "tickets and attendant added"
