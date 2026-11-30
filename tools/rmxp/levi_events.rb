# Levi's toll booth story: events in Capernaum (map 42) and Levi's house (Upper Left House, map 94),
# plus switch/variable names. Safe to run again: it replaces the events it made (names ending " ·L").
# Usage: ruby tools/rmxp/levi_events.rb game
require_relative "stubs.rb"
game = ARGV[0] or abort "usage: levi_events.rb GAME_DIR"
D = File.join(game, "Data")
mf = ->(id) { format("#{D}/Map%03d.rxdata", id) }
TAG = " ·L"
S_CALLED = 73

cap = Marshal.load(File.binread(mf.(42)))
proto_ev = iv(cap, :events).values.find { |e| iv(e, :name) == "Sign" }      # a plain one-page event to copy
proto_page = iv(proto_ev, :pages)[0]
proto_cmd = iv(proto_page, :list)[0]

def cmd(proto, code, indent, params)
  c = Marshal.load(Marshal.dump(proto))
  c.instance_variable_set(:@code, code); c.instance_variable_set(:@indent, indent); c.instance_variable_set(:@parameters, params)
  c
end
# a page: graphic (character name or tile id), direction, trigger, condition switch / self switch, commands
make_page = lambda do |gfx: nil, tile: 0, dir: 2, trigger: 0, switch: nil, self_sw: nil, through: false, list: []|
  pg = Marshal.load(Marshal.dump(proto_page))
  c = iv(pg, :condition)
  c.instance_variable_set(:@switch1_valid, !switch.nil?); c.instance_variable_set(:@switch1_id, switch || 1)
  c.instance_variable_set(:@switch2_valid, false); c.instance_variable_set(:@variable_valid, false)
  c.instance_variable_set(:@self_switch_valid, !self_sw.nil?); c.instance_variable_set(:@self_switch_ch, self_sw || "A")
  g = iv(pg, :graphic)
  g.instance_variable_set(:@character_name, gfx.to_s); g.instance_variable_set(:@tile_id, tile)
  g.instance_variable_set(:@direction, dir); g.instance_variable_set(:@pattern, 0); g.instance_variable_set(:@character_hue, 0)
  pg.instance_variable_set(:@trigger, trigger); pg.instance_variable_set(:@through, through)
  pg.instance_variable_set(:@move_type, 0); pg.instance_variable_set(:@walk_anime, true); pg.instance_variable_set(:@step_anime, false)
  pg.instance_variable_set(:@direction_fix, !tile.zero? || gfx.nil?); pg.instance_variable_set(:@always_on_top, false)
  pg.instance_variable_set(:@list, list.map { |code, ind, prm| cmd(proto_cmd, code, ind, prm) } + [cmd(proto_cmd, 0, 0, [])])
  pg
end
say = ->(*lines) { lines.map { |l| [101, 0, [l]] } }
script = ->(s) { [[355, 0, [s]]] }
add_event = lambda do |map, name, x, y, pages|
  evs = iv(map, :events)
  e = Marshal.load(Marshal.dump(proto_ev))
  id = (evs.keys.max || 0) + 1
  e.instance_variable_set(:@id, id); e.instance_variable_set(:@name, name + TAG)
  e.instance_variable_set(:@x, x); e.instance_variable_set(:@y, y); e.instance_variable_set(:@pages, pages)
  evs[id] = e
  id
end
clear = ->(map) { iv(map, :events).delete_if { |_, e| iv(e, :name).to_s.end_with?(TAG) } }

# ---------------------------------------------------------------- Capernaum
clear.(cap)
blank = -> { make_page.(switch: S_CALLED, through: true) }
# the toll: the booth stands in the middle of the south road; the two gaps on each side (y 35) pull
# travelers with goods to the window, either way
[25, 26, 30, 31].each do |x|
  add_event.(cap, "Toll tile", x, 35, [make_page.(trigger: 1, through: true, list: script.("pbLeviToll")), blank.()])
end
# Levi in the booth window (the booth art shows him; this is who you talk to). Drag onto the booth window tile.
BX, BY = 28, 35          # the booth window (Matthew's tile 4503); the top tile is just above
add_event.(cap, "Levi (booth window)", BX, BY, [make_page.(list: script.("pbLeviTalk")), blank.()])
# the empty booth: covers the booth tiles once Levi has gone (tiles 4494 top / 4502 window, coins + open ledger)
add_event.(cap, "Empty booth (top)", BX, BY - 1, [make_page.(through: true), make_page.(tile: 4494, switch: S_CALLED, through: true)])
add_event.(cap, "Empty booth", BX, BY, [make_page.(through: true), make_page.(tile: 4502, switch: S_CALLED, list: script.("pbLeviLedger"))])
add_event.(cap, "Fisherman (Levi)", 31, 37, [make_page.(through: true),
  make_page.(gfx: "aFisherman2", switch: S_CALLED, list: say.("\\bFisherman: You missed it! The teacher walked by\nand said, \"Follow me.\"", "\\bAnd Levi just got up and went.\nLeft the money right there!"))])
add_event.(cap, "Servant (Levi)", 25, 37, [make_page.(through: true),
  make_page.(gfx: "Man 6", switch: S_CALLED, list: script.("pbLeviServant"))])
# a Roman soldier guarding the booth: in the grass in front of the left fence, facing the booth
add_event.(cap, "Roman guard (Levi)", 24, 36, [
  make_page.(gfx: "trainer_ROMANSOLDIER", dir: 6, list: say.("\\bSoldier: Pay the toll and move along.\nNo trouble today.")),
  make_page.(gfx: "trainer_ROMANSOLDIER", dir: 6, switch: S_CALLED, list: say.("\\bSoldier: The tax man walked off.\nNow what am I guarding?"))])
add_event.(cap, "Woman (Levi talk)", 14, 30, [
  make_page.(gfx: "aWoman 1", list: say.("\\rWoman: Levi charges whatever he wants.\nHerod backs him up.")),
  make_page.(gfx: "aWoman 1", switch: S_CALLED, list: say.("\\rWoman: Levi left his booth?\nI'll believe it when I see it."))])
add_event.(cap, "Old man (Levi talk)", 38, 31, [
  make_page.(gfx: "aOld Man 1", list: say.("\\bOld man: John the Baptist told men like him,\n\"Don't collect more than you're owed.\"", "\\bLevi didn't listen.")),
  make_page.(gfx: "aOld Man 1", switch: S_CALLED, list: say.("\\bOld man: A tax man, following a teacher.\nNow I've seen everything."))])
File.binwrite(mf.(42), Marshal.dump(cap))

# ---------------------------------------------------------------- Levi's house (Upper Left House, map 94)
house = Marshal.load(File.binread(mf.(94)))
clear.(house)
add_event.(house, "Levi (dinner)", 13, 4, [
  make_page.(through: true),
  make_page.(gfx: "aNPC Sadducee (1)", dir: 6, switch: S_CALLED, list: script.("pbLeviDinner") + [[123, 0, ["A", 0]]]),
  make_page.(gfx: "aNPC Sadducee (1)", dir: 6, switch: S_CALLED, self_sw: "A",
    list: say.("\\bLevi: People call me Matthew now, some of them.\nEither way, I'm not going back to that booth."))])
add_event.(house, "Guest (dinner)", 16, 4, [make_page.(through: true),
  make_page.(gfx: "aJudean Trainer 1", dir: 4, switch: S_CALLED,
    list: say.("\\bGuest: Some people complained\nhe eats with people like us.", "\\bHe said, \"It's not the healthy\nwho need a doctor. It's the sick.\""))])
add_event.(house, "Guest 2 (dinner)", 14, 6, [make_page.(through: true),
  make_page.(gfx: "aWoman 2", dir: 8, switch: S_CALLED,
    list: say.("\\rGuest: Levi invited all of us.\nI've never been invited anywhere!"))])
File.binwrite(mf.(94), Marshal.dump(house))

# ---------------------------------------------------------------- names, so RPG Maker shows them
sysf = File.join(D, "System.rxdata")
s = Marshal.load(File.binread(sysf))
iv(s, :switches)[73] = "Levi called"; iv(s, :switches)[74] = "Toll on family account"
iv(s, :variables)[35] = "Toll count"; iv(s, :variables)[36] = "Toll overpaid"; iv(s, :variables)[37] = "Quest: Levi's Dinner"
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite(sysf, Marshal.dump(s))
puts "Capernaum: #{iv(cap, :events).values.count { |e| iv(e, :name).end_with?(TAG) }} events; Levi's house: #{iv(house, :events).values.count { |e| iv(e, :name).end_with?(TAG) }}"
