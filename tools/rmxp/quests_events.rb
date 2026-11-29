# Events for the first side quests. Givers are townspeople, not route trainers, so no one misses them:
# The Lost Sheep (Cana shepherd; the Wooloo is on Route 3), The Lost Coin (Rhoda, at home in Cana)
# and The Grape Harvest (Hannah's apprentice + five vines in the Cana vineyard).
# Usage: ruby quests_events.rb DATA_DIR      (safe to run again)
require_relative "stubs.rb"
dir = ARGV[0]
V_SHEEP, V_COIN, V_GRAPES, V_COUNT = 31, 32, 33, 34

def cmd(code, indent, params)
  c = RPG::EventCommand.new
  { code: code, indent: indent, parameters: params }.each { |k, v| c.instance_variable_set(:"@#{k}", v) }
  c
end
def say(t, i = 0) = cmd(101, i, [t])
def scr(s, i = 0) = cmd(355, i, [s])
def blank(i) = cmd(0, i, [])

# if / elsif / else chain on script conditions: branches = [[cond, [cmds at indent 0]], ...], last cond nil = else
def chain(branches, i = 0)
  out = []
  cond, body = branches.first
  body = Marshal.load(Marshal.dump(body))   # copies, so shared command lists keep their own indents
  if cond.nil?
    return body.map { |c| c.instance_variable_set(:@indent, iv(c, :indent) + i); c }
  end
  out << cmd(111, i, [12, cond])
  body.each { |c| c.instance_variable_set(:@indent, iv(c, :indent) + i + 1); out << c }
  out << blank(i + 1)
  if branches.size > 1
    out << cmd(411, i, [])
    out.concat(chain(branches.drop(1), i + 1))
    out << blank(i + 1)
  end
  out << cmd(412, i, [])
  out
end

def load_map(dir, n) = Marshal.load(File.binread(File.join(dir, format("Map%03d.rxdata", n))))
def save_map(dir, n, m) = File.binwrite(File.join(dir, format("Map%03d.rxdata", n)), Marshal.dump(m))

def page_like(base, list, var: nil, self_sw: nil, graphic: :keep, trigger: 0, through: nil, step: nil, move: nil)
  pg = Marshal.load(Marshal.dump(base))
  c = iv(pg, :condition)
  %i[switch1_valid switch2_valid variable_valid self_switch_valid].each { |k| c.instance_variable_set(:"@#{k}", false) }
  if var
    c.instance_variable_set(:@variable_valid, true); c.instance_variable_set(:@variable_id, var[0]); c.instance_variable_set(:@variable_value, var[1])
  end
  if self_sw
    c.instance_variable_set(:@self_switch_valid, true); c.instance_variable_set(:@self_switch_ch, self_sw)
  end
  g = iv(pg, :graphic)
  if graphic != :keep
    g.instance_variable_set(:@character_name, graphic.to_s); g.instance_variable_set(:@tile_id, 0)
    g.instance_variable_set(:@direction, 2); g.instance_variable_set(:@pattern, 0)
  end
  pg.instance_variable_set(:@through, through) unless through.nil?
  pg.instance_variable_set(:@step_anime, step) unless step.nil?
  pg.instance_variable_set(:@move_type, move) unless move.nil?
  pg.instance_variable_set(:@trigger, trigger)
  pg.instance_variable_set(:@list, list + [blank(0)])
  pg
end

def new_event(m, tmpl, name, x, y)
  evs = iv(m, :events)
  e = evs.values.find { |ev| iv(ev, :name) == name }
  unless e
    e = Marshal.load(Marshal.dump(tmpl))
    e.instance_variable_set(:@id, evs.keys.max + 1)
    e.instance_variable_set(:@name, name)
    evs[iv(e, :id)] = e
  end
  e.instance_variable_set(:@x, x); e.instance_variable_set(:@y, y)
  e
end

# ---- variable names ----
sys_path = File.join(dir, "System.rxdata")
sys = Marshal.load(File.binread(sys_path))
vars = iv(sys, :variables)
{ V_SHEEP => "Quest: Lost Sheep", V_COIN => "Quest: Lost Coin", V_GRAPES => "Quest: Grape Harvest", V_COUNT => "Grapes picked" }.each do |id, n|
  raise "Variable #{id} in use: #{vars[id]}" unless vars[id].to_s.empty? || vars[id] == n
  vars[id] = n
end
File.binwrite(sys_path, Marshal.dump(sys))

# ================= Route 3 =================
m = load_map(dir, 111)
evs = iv(m, :events)
mara  = evs.values.find { |e| iv(e, :name).to_s.include?("Mara") } or raise "no Mara"   # template only

# The lost Wooloo, hiding in the tall grass by the stone carver's house
wool = new_event(m, mara, "Lost Wooloo", 24, 9)
base = iv(mara, :pages)[0]
iv(wool, :pages).replace([
  page_like(base, [], graphic: "", through: true),
  page_like(base, [
    scr("Pokemon.play_cry(:WOOLOO)"),
    say("A Wooloo is hiding in the grass. It looks scared."),
    say("It starts following you!"),
    scr("$game_temp.followers.add_follower(get_self, \"LostWooloo\")"),
    scr("pbQuestStep(:LOST_SHEEP, 2)")], var: [V_SHEEP, 1], graphic: "Followers/WOOLOO", step: true, move: 0),
  page_like(base, [], var: [V_SHEEP, 2], graphic: "", through: true),
])

save_map(dir, 111, m)

# ================= Mara's house (Cana House 6) =================
m = load_map(dir, 103)
iv(m, :events).each_value do |e|
  pages = iv(e, :pages)
  orig = iv(pages[0], :list).reject { |c| iv(c, :code) == 0 }
  search = case iv(e, :name)
           when "EV003", "EV004" then [say("You look under the sleeping mat."), say("No coin here.")]
           when "EV005", "EV006" then [say("You check the shelf."), say("Just jars of oil.")]
           when "Nobody home", "Mara's house", "Drying grapes" then [say("You sweep the floor by the drying grapes..."),
                                       say("Something shines! A silver coin!"),
                                       scr("pbQuestStep(:LOST_COIN, 2)")]
           end
  next unless search
  if iv(e, :name) =~ /Nobody home|Mara's house|Drying grapes/
    e.instance_variable_set(:@name, "Drying grapes")   # someone lives here now: Rhoda
    orig = [say("Grapes are drying in the sun. They'll be raisins soon.")]
    iv(pages[0], :list).replace(orig + [blank(0)])
  end
  pages.replace([pages[0], page_like(pages[0], chain([["pbQuestVar(:LOST_COIN) == 1", search], [nil, orig]]), var: [V_COIN, 1])])
end
# Rhoda, who lost one of her ten coins (Luke 15:8-10)
tmpl = iv(m, :events).values.find { |e| iv(e, :name) == "Drying grapes" }
rhoda = new_event(m, tmpl, "Rhoda", 9, 7)
rbase = Marshal.load(Marshal.dump(iv(tmpl, :pages)[0]))
iv(rhoda, :pages).replace([page_like(rbase, chain([
  ["pbQuestVar(:LOST_COIN) == 0", [
    say("\\rRhoda: I had ten silver coins. Now there are nine!"),
    say("\\rI lit a lamp and swept, but I can't find it."),
    say("\\rWill you help me look around the house?"),
    scr("pbQuestStart(:LOST_COIN)")]],
  ["pbQuestVar(:LOST_COIN) == 1", [
    say("\\rRhoda: Keep looking! Check every corner.")]],
  ["pbQuestVar(:LOST_COIN) == 2", [
    say("\\rRhoda: My coin! You found it!"),
    say("\\rI'll call my friends. We have to celebrate!"),
    say("\\rYou crossed the whole pond to help me!"),
    say("\\rStay and eat with us. Rest a while."),
    scr("pbFadeOutIn { $player.heal_party }"),
    say("Your Pokémon ate with Rhoda's friends. They feel great!"),
    say("\\rRhoda: This was my grandmother's. I want you to have it."),
    scr("pbReceiveItem(:LUCKYEGG)"),
    scr("pbQuestComplete(:LOST_COIN)")]],
  [nil, [
    say("\\rRhoda: I'm still smiling about that coin."),
    say("\\rEvery lost thing matters.")]],
]), graphic: "Women 4", move: 0)])
save_map(dir, 103, m)

# ================= Hannah's apprentice (Cana House 12) =================
m = load_map(dir, 109)
app = iv(m, :events).values.find { |e| iv(e, :name) == "Apprentice" && iv(iv(iv(e, :pages)[0], :graphic), :character_name) == "trainer_SPICETRADER" } or raise "no apprentice"
ap = iv(app, :pages)
ap.replace([ap[0], page_like(ap[0], chain([
  ["pbQuestVar(:GRAPES) == 0", [
    say("\\rApprentice: It's harvest time, and I need help!"),
    say("\\rPick five bunches at the vineyard by the pond."),
    say("\\rThen bring them here. We'll tread them together."),
    scr("pbQuestStart(:GRAPES)")]],
  ["pbQuestVar(:GRAPES) == 1", [
    say("\\rApprentice: Five bunches, from the vineyard by the pond."),
    say("\\rPress A on the vines to pick them.")]],
  ["pbQuestVar(:GRAPES) == 2", [
    say("\\rApprentice: You got them all! Let's tread them."),
    scr("pbFadeOutIn { pbWait(0.5) }"),
    say("You stomp the grapes with your bare feet."),
    say("Squish! Squish! The juice runs into the jar."),
    say("\\rApprentice: Look at that! Soon it will be wine."),
    say("\\rA branch can't grow grapes by itself."),
    say("\\rIt has to stay on the vine."),
    say("\\rHere. A seed from Master Hannah's garden."),
    scr("pbReceiveItem(:MIRACLESEED)"),
    scr("pbQuestComplete(:GRAPES)")]],
  [nil, [
    say("\\rApprentice: Purple feet! Now you're a real Cana worker.")]],
]), var: [28, 5])])
save_map(dir, 109, m)

# ================= The Cana shepherd (The Lost Sheep, Luke 15:3-7) =================
m = load_map(dir, 86)
shep = iv(m, :events).values.find { |e| iv(e, :name) == "Shepherd" } or raise "no Cana shepherd"
sp = iv(shep, :pages)
hill = [say("\\bShepherd: Hill men hide in the caves to the south."),
        say("\\bTravel in daylight, and don't go alone.")]
sp.replace([page_like(sp[0], chain([
  ["pbQuestVar(:LOST_SHEEP) == 0", [
    say("\\bShepherd: I had a hundred Wooloo. Now I count ninety-nine."),
    say("\\bOne wandered off down the west road, to Route 3."),
    say("\\bI'd leave the ninety-nine to find it, but they need me."),
    say("\\bWill you go look? It loves to hide in tall grass."),
    scr("pbQuestStart(:LOST_SHEEP)")]],
  ["pbQuestVar(:LOST_SHEEP) == 1", [
    say("\\bShepherd: Any sign of my Wooloo?"),
    say("\\bIt went west, onto Route 3. Check the tall grass.")]],
  ["pbQuestVar(:LOST_SHEEP) == 2", [
    scr("$game_temp.followers.remove_follower_by_name(\"LostWooloo\")"),
    say("\\bShepherd: My Wooloo! You found it!"),
    say("\\bEveryone, come celebrate with me!"),
    say("\\bI found my lost sheep!"),
    say("\\bHere. Take this, with my thanks."),
    scr("pbReceiveItem(:RARECANDY)"),
    scr("pbQuestComplete(:LOST_SHEEP)")]],
  [nil, hill + [say("\\bAnd every one of my flock matters to me.")]],
]))])
save_map(dir, 86, m)

# ================= Five vines in the Cana vineyard =================
m = load_map(dir, 86)
evs = iv(m, :events)
farmer = evs.values.find { |e| iv(e, :name) == "Vineyard farmer" } or raise "no farmer"
fbase = iv(farmer, :pages)[0]
[[35, 26], [37, 26], [39, 26], [41, 26], [37, 28]].each_with_index do |(x, y), i|
  vine = new_event(m, farmer, "Vine #{i + 1}", x, y)
  ripe = [say("Ripe grapes hang from the vine.")]
  pick = [
    scr("$game_variables[#{V_COUNT}] += 1"),
    cmd(123, 0, ["A", 0]),
    say("You pick a big bunch of grapes!"),
    *chain([["$game_variables[#{V_COUNT}] >= 5", [
              say("That's five! Take them to the apprentice."),
              scr("pbQuestStep(:GRAPES, 2)")]],
            [nil, [say("Grapes picked: \\v[#{V_COUNT}] of 5.")]]]),
  ]
  iv(vine, :pages).replace([
    page_like(fbase, ripe, graphic: "", move: 0),
    page_like(fbase, chain([["pbQuestVar(:GRAPES) == 1", pick], [nil, ripe]]), var: [V_GRAPES, 1], graphic: "", move: 0),
    page_like(fbase, [say("You already picked this vine.")], self_sw: "A", graphic: "", move: 0),
  ])
end
save_map(dir, 86, m)
puts "Quests set: Cana shepherd ev#{iv(shep, :id)}, Wooloo ev#{iv(wool, :id)}, Rhoda ev#{iv(rhoda, :id)}, apprentice ev#{iv(app, :id)}, 5 vines"
