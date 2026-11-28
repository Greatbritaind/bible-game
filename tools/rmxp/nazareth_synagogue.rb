# Nazareth synagogue people (map 121) and wall verses (map 122), after the crowd scene in Luke 4.
# Usage: ruby nazareth_synagogue.rb DATA_DIR
require_relative "stubs.rb"
dir = ARGV[0]

def cmd(code, indent, params)
  c = RPG::EventCommand.new
  { code: code, indent: indent, parameters: params }.each { |k, v| c.instance_variable_set(:"@#{k}", v) }
  c
end
def say(t, i = 0) = cmd(101, i, [t])
def load_map(dir, n) = Marshal.load(File.binread(File.join(dir, format("Map%03d.rxdata", n))))
def save_map(dir, n, m) = File.binwrite(File.join(dir, format("Map%03d.rxdata", n)), Marshal.dump(m))
DIR = { down: 2, left: 4, right: 6, up: 8 }

# One talker page on an event, with its own sprite and facing. Standing still, turns to face the player.
def person(ev, name, sprite, face, pages)
  base = iv(ev, :pages)[0]
  ev.instance_variable_set(:@name, name)
  ev.instance_variable_set(:@pages, pages.map do |lines, self_sw|
    pg = Marshal.load(Marshal.dump(base))
    c = iv(pg, :condition)
    %i[switch1_valid switch2_valid variable_valid self_switch_valid].each { |k| c.instance_variable_set(:"@#{k}", false) }
    if self_sw
      c.instance_variable_set(:@self_switch_valid, true); c.instance_variable_set(:@self_switch_ch, self_sw)
    end
    g = iv(pg, :graphic)
    g.instance_variable_set(:@character_name, sprite); g.instance_variable_set(:@character_hue, 0)
    g.instance_variable_set(:@direction, DIR[face]); g.instance_variable_set(:@pattern, 0)
    { move_type: 0, trigger: 0, walk_anime: true, step_anime: false, direction_fix: false, through: false,
      list: lines + [cmd(0, 0, [])] }.each { |k, v| pg.instance_variable_set(:"@#{k}", v) }
    pg
  end)
end

def add_event(m, tmpl_id, x, y)
  evs = iv(m, :events)
  e = Marshal.load(Marshal.dump(evs[tmpl_id]))
  id = evs.keys.max + 1
  { id: id, x: x, y: y }.each { |k, v| e.instance_variable_set(:"@#{k}", v) }
  evs[id] = e
end

m = load_map(dir, 121)
evs = iv(m, :events)

# 1. Rabbi: heals the party. New greeting; name only on the first box.
rabbi = iv(iv(evs[1], :pages)[0], :list)
i = rabbi.index { |c| iv(c, :code) == 101 && iv(c, :parameters)[0].include?("You look weary") }
iv(rabbi[i], :parameters)[0] = "\\bRabbi: Peace be with you. It has been a hard day here."
rabbi.each do |c|
  next unless iv(c, :code) == 101
  t = iv(c, :parameters)[0]
  t.sub!("\\bRABBI: There.", "\\bThere.")
  t.sub!("\\bRabbi: Go in peace.", "\\bGo in peace.")
end

# Reuse the three old Capernaum talkers, add the attendant and the girl.
name_of = ->(e) { iv(e, :name) }
old_ids = evs.select { |_, e| %w[NPC\ Fisherman NPC\ Woman Old\ man Young\ man Woman Attendant Girl].include?(name_of.(e)) }.keys.sort
young, oldman, woman = old_ids.find { |id| id == 4 } || old_ids[0], old_ids.find { |id| id == 5 } || old_ids[1], old_ids.find { |id| id == 6 } || old_ids[2]
attendant = evs.values.find { |e| name_of.(e) == "Attendant" } || add_event(m, 6, 9, 15)
girl      = evs.values.find { |e| name_of.(e) == "Girl" }      || add_event(m, 6, 15, 20)

# 2. The attendant (Luke 4:17, 4:20). Gives the Scroll Cloth once.
person(attendant, "Attendant", "aNPC Pharisee4", :down, [
  [[say("\\bAttendant: I handed him the scroll of Isaiah myself."),
    say("\\bHe found the place and read it. Good news for the poor."),
    say("\\bThen he rolled it up, gave it back to me, and sat down."),
    say("\\bEvery eye in the room was on him."),
    say("\\bHe said, \"Today this has come true, as you listen.\""),
    say("\\bHere. The cloth that wrapped the scroll."),
    say("\\bI can't look at it today. You keep it."),
    cmd(355, 0, ["pbAddWitness(:SCROLLCLOTH)"]),
    cmd(123, 0, ["A", 0])], nil],
  [[say("\\bAttendant: I keep thinking about how quiet it was."),
    say("\\bRight before everyone started shouting.")], "A"],
])
attendant.instance_variable_set(:@x, 9); attendant.instance_variable_set(:@y, 15)

# 3. Old man having second thoughts.
person(evs[oldman], "Old man", "aOld Man 1", :right, [
  [[say("\\bOld man: He read it so well. Better than any of us."),
    say("\\bSo why were we so angry?"),
    say("\\bI think we just didn't want it to be him.")], nil],
])

# 4. Woman teaching her daughter how the Sabbath service works (Luke 4:16-20).
person(evs[woman], "Woman", "aWoman 2", :left, [
  [[say("\\rWoman: On the Sabbath, we read from the Law first."),
    say("\\rThen someone reads from the Prophets."),
    say("\\rThe reader stands to read, then sits down to teach."),
    say("\\rToday, he sat down... and everything changed.")], nil],
])
person(girl, "Girl", "trainer_LITTLEGIRL1", :up, [
  [[say("\\rGirl: Shh. I'm listening to Mama.")], nil],
])
girl.instance_variable_set(:@x, 15); girl.instance_variable_set(:@y, 20)

# 5. Young man with a tip for Master Jotham's Rock gym.
person(evs[young], "Young man", "aJudean Trainer 1", :right, [
  [[say("\\bYoung man: Going to fight Master Jotham?"),
    say("\\bHis Pokémon are made of stone."),
    say("\\bWater and Grass moves wear stone down.")], nil],
])
save_map(dir, 121, m)

# Upstairs: the passage he read, and the cornerstone verse.
m = load_map(dir, 122)
iv(m, :events).each_value do |e|
  list = iv(iv(e, :pages)[0], :list)
  case iv(e, :name)
  when "Wall sign left"
    list.replace([cmd(101, 0, ["\"The Spirit of the Lord is on me... to bring good"]),
                  cmd(401, 0, ["news to the poor.\" (Isaiah 61:1)"]), cmd(0, 0, [])])
  when "Wall sign right"
    list.replace([cmd(101, 0, ["\"The stone the builders rejected has become the"]),
                  cmd(401, 0, ["cornerstone.\" (Psalm 118:22)"]), cmd(0, 0, [])])
  end
end
save_map(dir, 122, m)
puts "Nazareth synagogue: rabbi, attendant ev#{iv(attendant, :id)}, old man ev#{oldman}, woman ev#{woman}, girl ev#{iv(girl, :id)}, young man ev#{young}; wall verses set"
