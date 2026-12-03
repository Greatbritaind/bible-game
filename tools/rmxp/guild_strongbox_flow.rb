# encoding: utf-8
# Capernaum Guild (map 135): the strongbox story comes first, then the battles. Works on the
# events as they stand now (keeps the trainers' and Nahum's spots from the map editor). Re-runnable.
#  - While the strongbox is missing: Master Nahum meets you just inside the door (9,18) and tells
#    you about the theft (starts the quest, switches 65/73). The four trainers stand at their posts
#    and only talk about the theft: no battles.
#  - When you come back with it (81 "Strongbox found"): Nahum at the door takes it back (82
#    "Strongbox returned") and sends you through his crews. From then on the door Nahum is gone,
#    the trainers battle, and Nahum at the far end of the hall gives the leader battle.
require_relative "stubs.rb"
require_relative "lib.rb"
MAP = 135
QUEST, LEVI, FOUND, RETURNED = 65, 73, 81, 82
DOOR = [12, 16]   # up the right-hand walkway, in view of the door
f = format("game/Data/Map%03d.rxdata", MAP)
m = Marshal.load(File.binread(f))
evs = iv(m, :events)
with = ->(o, **h) { setv(o, h); o }
say = ->(*boxes) { boxes.map { |b| cmd(101, 0, [b]) } }
ind = ->(list, n) { list.map { |c| with.(deep(c), indent: iv(c, :indent) + n) } }
cond = lambda do |pg, sw: nil, self_sw: nil|
  setv(iv(pg, :condition), switch1_valid: !sw.nil?, switch1_id: sw || 1, switch2_valid: false, switch2_id: 1,
       variable_valid: false, self_switch_valid: !self_sw.nil?, self_switch_ch: self_sw || "A")
  pg
end
page = lambda do |src, list:, trigger: 0, sw: nil, self_sw: nil, gfx: :keep|
  pg = deep(src)
  setv(iv(pg, :graphic), character_name: gfx, tile_id: 0) unless gfx == :keep
  setv(pg, list: list + [cmd(0, 0, [])], trigger: trigger)
  cond.(pg, sw: sw, self_sw: self_sw)
end

hall = evs.values.find { |e| iv(e, :name) =~ /Nahum/ && iv(e, :name) !~ /door/ } or abort "no Master Nahum"
evs.delete_if { |_, e| iv(e, :name) == "Nahum (door)" }   # rebuilt below

# ---- the hall Nahum's old pages: [0 refuse/start, 1 quest, 2 found, 3 returned (battle), 4 beaten (A)]
# (the first run keeps a copy of them in tools/rmxp/data, so the script can run again)
SRC = File.join(__dir__, "data/guild_nahum_pages.bin")
hp = iv(hall, :pages)
if hp.size == 5
  old = hp.map { |pg| deep(pg) }
  File.binwrite(SRC, Marshal.dump(old))
else
  old = Marshal.load(File.binread(SRC))
end
refuse_list = iv(old[0], :list)[0...-1]
battle_list = iv(old[3], :list)[0...-1].drop(2)     # drop "Ready for that battle?" boxes
beaten_list = iv(old[4], :list)[0...-1]
found_list = iv(old[2], :list)[0...-1]
# the returned scene up to (and including) switch 82, then Nahum sends you through his crews
cut = found_list.index { |c| iv(c, :code) == 121 && iv(c, :parameters)[0] == RETURNED }
take_back = found_list[0..cut] + say.("\\bNahum: Thank you. You saved forty families.",
                                      "\\bNow my crews are back at their posts.",
                                      "\\bGet past them all.", "\\bThen find me at the end of the hall.")

# hall Nahum: not there until the strongbox is back; then the leader battle; then his after-talk
blank = page.(old[0], list: [], gfx: "")
iv(blank, :graphic).instance_variable_set(:@character_name, "")
setv(hall, pages: [
  blank,
  page.(old[3], sw: RETURNED, list: say.("\\bNahum: You made it past my crews!", "\\bMany hands pull the net. Let's see yours!") + battle_list),
  page.(old[4], self_sw: "A", list: beaten_list),
])

# door Nahum
door = deep(hall)
id = evs.keys.max + 1
setv(door, id: id, name: "Nahum (door)", x: DOOR[0], y: DOOR[1])
# when you walk in he spots you (!) and calls you over; you walk to him and talk to hear the rest
call_over = ->(sw_ch, *boxes) {
  # (a short wait first, so the ! shows after the screen fades in)
  [cmd(106, 0, [16]), cmd(355, 0, ["pbExclaim(get_self)"]), cmd(106, 0, [20])] + say.(*boxes) + [cmd(123, 0, [sw_ch, 0])]
}
setv(door, pages: [
  page.(old[0], trigger: 3, list: call_over.("B", "\\bNahum: You there! Over here!", "\\bI have bad news.")),
  page.(old[0], self_sw: "B", list: refuse_list),                          # talk to him: the theft
  page.(old[1], sw: QUEST, list: iv(old[1], :list)[0...-1]),                # "Please, find that strongbox."
  page.(old[2], sw: FOUND, trigger: 3, list: call_over.("C", "\\bNahum: You're back!", "\\bCome here. Did you find it?")),
  page.(old[2], sw: FOUND, self_sw: "C", list: take_back),                 # talk to him: takes it, sends you in
  page.(old[0], sw: RETURNED, list: [], gfx: ""),                           # gone
])
iv(door, :pages).each { |pg| setv(iv(pg, :graphic), direction: 2) }
setv(iv(iv(door, :pages)[5], :graphic), character_name: "")
evs[id] = door

# trainers: talk about the theft until it's back, then battle
QUIET = {
  "Abel" => ["Fisherman: No fishing tonight.", "Not until the strongbox is back."],
  "Mahlah" => ["Net Mender: Who would steal from fishermen?", "We work so hard for every coin."],
  "Dan" => ["Hired Man: I checked every boat twice.", "The strongbox is gone."],
  "Uri" => ["Boat Builder: Nobody battles today.", "Master Nahum says so."],
}
evs.each_value do |e|
  key = QUIET.keys.find { |k| iv(e, :name) =~ /\bTrainer\(\d+\) #{k}\b/ } or next
  pg = iv(e, :pages)
  battle, after = pg.size == 3 ? pg[1..2] : pg[0..1]
  colour = iv(iv(battle, :list).find { |c| iv(c, :code) == 101 }, :parameters)[0][/\A\\[br]/]
  quiet = page.(battle, list: say.(*QUIET[key].map { |b| colour + b }))
  setv(e, pages: [quiet, cond.(battle, sw: RETURNED), cond.(after, self_sw: "A")])
  puts "#{iv(e, :name)}: quiet until the strongbox is back"
end
File.binwrite(f, Marshal.dump(m))
sf = "game/Data/System.rxdata"
s = Marshal.load(File.binread(sf))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(s))
puts "Nahum (door) at #{DOOR.inspect}; Master Nahum waits at the end of the hall"
