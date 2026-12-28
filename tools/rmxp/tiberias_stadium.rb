# Tiberias stadium inside (Britain, Dec 27; project doc claude/stadium-plan.md).
# Floor 1 (map 182, hers): the concourse with the market (all of Tiberias's sellers moved here from the
#   lamp shop and the market hall) and a guard in the field tunnel: no Contestant's Token, no entry.
# Floor 2 (copy of floor 1): the stands. Four fans who battle, and the Games scribe, who gives the clue
#   (a runner from Cana with a Ponyta, who paces when he's nervous). A stadium hand keeps you off the
#   floor-3 stairs until you've talked to the scribe.
# Floor 3 (copy of floor 1): eight contestants getting ready. Each battles when you talk to them; the
#   pacing runner, after you beat him, gives you his Contestant's Token. The guard then steps aside.
# The field is not built: Mr. Dawson stands in the tunnel until it is.
# Stairs are doors in the back wall: floor 1 (up), floor 2 (down at x11, up at x19), floor 3 (down).
# Switches 98 "Stadium: token shown", 99 "Stadium: scribe's clue". Re-runnable.
require "fileutils"
abort "Already built. Floors 2 and 3 now have Britain's own edits: rerunning would wipe them. Set REBUILD=1 to force." unless ENV["REBUILD"]
require_relative "stubs"
module GameData; class Item; end; class MapMetadata; end; class Trainer; end; class TrainerType; end; end
D = "game/Data"; P = "game/PBS"; TIB = 172; F1 = 182
SW_TOKEN = 98; SW_CLUE = 99
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
def u(s) = s.to_s.dup.force_encoding("UTF-8")
$tmpl = iv(load_map(156), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
$cmd0 = iv(iv($tmpl, :pages)[0], :list)[0]; $mv0 = iv(iv(iv($tmpl, :pages)[0], :move_route), :list).last
def cmd(code, ind, prm) = set(dup($cmd0), code: code, indent: ind, parameters: prm)
def mv(code, prm = []) = set(dup($mv0), code: code, parameters: prm)
def say(name, col, boxes, ind = 0)
  boxes.each_with_index.flat_map do |b, n|
    l1, l2 = b.split("\n", 2)
    [cmd(101, ind, [(n == 0 && name ? "\\#{col}#{name}: " : "\\#{col}") + l1])] + (l2 ? [cmd(401, ind, [l2])] : [])
  end
end
DIRS = { down: 2, left: 4, right: 6, up: 8 }
def page(list, char: "", dir: :down, trigger: 0, self_a: false, sw: nil, through: false)
  pg = dup(iv($tmpl, :pages)[0])
  set(iv(pg, :condition), switch1_valid: !sw.nil?, switch1_id: sw || 1, switch2_valid: false, variable_valid: false, self_switch_valid: self_a, self_switch_ch: "A")
  set(iv(pg, :graphic), character_name: char, character_hue: 0, direction: DIRS[dir], pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  set(iv(pg, :move_route), repeat: true, skippable: false, list: [dup($mv0)])
  set(pg, move_type: 0, move_speed: 3, move_frequency: 3, walk_anime: true, step_anime: false, direction_fix: false,
          through: through, always_on_top: false, trigger: trigger, list: list + [cmd(0, 0, [])])
end
EXIT = dup(iv(load_map(161), :events).values.find { |e| iv(e, :name) == "Exit" })
def warp(name, x, y, to, tx, ty, dir, pre: [])
  e = dup(EXIT); set(e, name: name, x: x, y: y)
  iv(e, :pages).each do |pg|
    l = iv(pg, :list)
    l.each { |c| iv(c, :parameters).replace([0, to, tx, ty, DIRS[dir], 0]) if iv(c, :code) == 201 }
    l.unshift(*pre) unless pre.empty?
  end
  e
end
# a trainer you battle by talking to them (not by being seen)
def trainer(name, x, y, char, dir, type, tname, col, intro, after, win: [])
  battle = [cmd(355, 0, ["pbTrainerIntro(:#{type})"]), *say(nil, col, intro),
            cmd(111, 0, [12, "TrainerBattle.start(:#{type},\"#{tname}\")"]), *win.map { |c| set(c, indent: iv(c, :indent) + 1) },
            cmd(123, 1, ["A", 0]), cmd(0, 1, []), cmd(412, 0, []), cmd(355, 0, ["pbTrainerEnd"])]
  [name, x, y, [page(battle, char: char, dir: dir), page(say(nil, col, after), char: char, dir: dir, self_a: true)]]
end

# ---- trainer classes Runner and Wrestler (existing battle pictures, Roman Soldier settings)
tt = Marshal.load(File.binread("#{D}/trainer_types.dat"))
pbs = "#{P}/trainer_types.txt"; txt = File.read(pbs, encoding: "bom|utf-8")
base = txt[/\[ROMANSOLDIER\]\n(.*?)#-------------------------------\n/m, 1]
{ "RUNNER" => ["Runner", "APPRENTICE"], "WRESTLER" => ["Wrestler", "HIREDMAN"] }.each do |id, (nm, pic)|
  t = dup(tt[:ROMANSOLDIER]); set(t, id: id.to_sym, real_name: nm); tt[id.to_sym] = t
  FileUtils.cp("game/Graphics/Trainers/#{pic}.png", "game/Graphics/Trainers/#{id}.png")
  next if txt.include?("[#{id}]\n")
  txt = txt.sub("[ROMANSOLDIER]\n", "[#{id}]\n" + base.sub("Name = Roman Soldier", "Name = #{nm}") + "#-------------------------------\n[ROMANSOLDIER]\n")
end
File.binwrite("#{D}/trainer_types.dat", Marshal.dump(tt)); File.write(pbs, "\uFEFF" + txt)

# ---- trainers (levels: Tiberias wild 28-31, Asa's seal 31-34)
TEAMS = {
  [:TENTMAKER, "Talmai"] => ["Best seats in the house. Mine!", [[:LITLEO, 31]]],
  [:SHEPHERD, "Gilad"] => ["Baa! Even my sheep cheer louder.", [[:GROWLITHE, 31], [:RATICATE, 30]]],
  [:SPICETRADER, "Orpah"] => ["Ah, you're tougher than you look.", [[:GLOOM, 31], [:TRANQUILL, 30]]],
  [:PILGRIM, "Abital"] => ["I should have stayed in the hot springs.", [[:PIDGEOTTO, 31]]],
  [:RUNNER, "Nikon"] => ["You ran circles around me!", [[:GROWLITHE, 33], [:TRANQUILL, 32]]],
  [:WRESTLER, "Kosmas"] => ["Pinned! By a kid!", [[:MACHOKE, 34]]],
  [:RUNNER, "Philo"] => ["My legs are fine. My team isn't.", [[:RATICATE, 32], [:PIDGEOTTO, 33]]],
  [:WRESTLER, "Leon"] => ["Nobody pins me... except you.", [[:PRIMEAPE, 34]]],
  [:RUNNER, "Damon"] => ["Good thing I'm on after lunch.", [[:VULPIX, 33], [:GROWLITHE, 33]]],
  [:WRESTLER, "Theon"] => ["The crowd would have loved that.", [[:MACHOP, 33], [:MACHOKE, 34]]],
  [:RUNNER, "Ari"] => ["Fast feet. Not fast enough.", [[:TAUROS, 34]]],
  [:RUNNER, "Uzziel"] => ["You're better than me. Way better.", [[:TRANQUILL, 33], [:PONYTA, 34]]]
}
td = Marshal.load(File.binread("#{D}/trainers.dat")); proto = td.values.first
f = "#{P}/trainers.txt"; s = File.read(f, encoding: "bom|utf-8")
TEAMS.each do |(type, nm), (lose, mons)|
  t = dup(proto); set(t, id: [type, nm, 0], trainer_type: type, real_name: nm, version: 0, items: [], real_lose_text: lose,
                      pokemon: mons.map { |sp, lv| { species: sp, level: lv } })
  td[[type, nm, 0]] = t
  block = "[#{type},#{nm}]\nLoseText = #{lose}\n" + mons.map { |sp, lv| "Pokemon = #{sp},#{lv}\n" }.join
  re = /^\[#{type},#{nm}\]\n(?:(?!\[|#-).*\n?)*/
  s = s =~ re ? s.sub(re) { block } : s.rstrip + "\n#-------------------------------\n" + block
end
File.binwrite("#{D}/trainers.dat", Marshal.dump(td)); File.write(f, "\uFEFF" + s)

# ---- the Contestant's Token key item
items = Marshal.load(File.binread("#{D}/items.dat"))
desc = "A bronze token for today's games. It lets the next contestant out onto the field."
it = dup(items[:RIVERTICKET]); set(it, id: :CONTESTTOKEN, real_name: "Contestant's Token", real_name_plural: "Contestant's Tokens", real_description: desc)
items[:CONTESTTOKEN] = it; File.binwrite("#{D}/items.dat", Marshal.dump(items))
pf = "#{P}/items.txt"; raw = File.binread(pf); bom = raw.start_with?("\xEF\xBB\xBF".b)
tx = raw.force_encoding("UTF-8").sub(/\A\uFEFF/, ""); nl = tx.include?("\r\n") ? "\r\n" : "\n"
body = ["[CONTESTTOKEN]", "Name = Contestant's Token", "NamePlural = Contestant's Tokens", "Pocket = 8", "Price = 0", "Flags = KeyItem", "Description = #{desc}", ""].join(nl)
re = /^\[CONTESTTOKEN\][^\n]*\n(?:(?!\[|#-).*\n?)*/
tx = tx =~ re ? tx.sub(re) { body } : tx.rstrip + "#{nl}#-------------------------------#{nl}" + body
File.binwrite(pf, (bom ? "\xEF\xBB\xBF".b : "".b) + tx.b)
FileUtils.cp("game/Graphics/Items/RELICGOLD.png", "game/Graphics/Items/CONTESTTOKEN.png")

# ---- switches
sf = "#{D}/System.rxdata"; sys = Marshal.load(File.binread(sf))
iv(sys, :switches)[SW_TOKEN] = "Stadium: token shown"; iv(sys, :switches)[SW_CLUE] = "Stadium: scribe's clue"

# ---- the sellers leave the lamp shop (174) and the market hall (177)
moved = {}
[174, 177].each do |mid|
  m = load_map(mid); evs = iv(m, :events)
  evs.each { |k, e| moved[u(iv(e, :name))] = e unless iv(e, :name) == "Exit" }
  evs.delete_if { |_, e| iv(e, :name) != "Exit" }
  File.binwrite(mapfile(mid), Marshal.dump(m))
end
moved = Marshal.load(File.binread("tools/rmxp/stadium_sellers.dat")) if moved.empty? && File.exist?("tools/rmxp/stadium_sellers.dat")
File.binwrite("tools/rmxp/stadium_sellers.dat", Marshal.dump(moved)) unless moved.empty?

# ---- the three floors
infos = Marshal.load(File.binread("#{D}/MapInfos.rxdata"))
by_name = infos.to_h { |id, v| [u(iv(v, :name)), id] }
nxt = infos.keys.max
F2 = by_name["Stadium Floor 2"] || (nxt += 1); F3 = by_name["Stadium Floor 3"] || (nxt += 1)
set(infos[F1], name: "Stadium Inside")
f1 = load_map(F1)
[[F2, "Stadium Floor 2"], [F3, "Stadium Floor 3"]].each do |id, nm|
  mi = infos[id] || set(dup(infos[F1]), order: infos.values.map { |v| iv(v, :order) }.max + 1)
  infos[id] = set(mi, name: nm, parent_id: TIB, expanded: false)
end
md = Marshal.load(File.binread("#{D}/map_metadata.dat"))
[F1, F2, F3].each { |id| e = md[id] || dup(md[98]); set(e, id: id, real_name: u(iv(infos[id], :name)), town_map_position: [2, 17, 15]); md[id] = e }
File.binwrite("#{D}/MapInfos.rxdata", Marshal.dump(infos)); File.binwrite("#{D}/map_metadata.dat", Marshal.dump(md))
mt = "#{P}/map_metadata.txt"; t = File.read(mt, encoding: "bom|utf-8")
[F1, F2, F3].each { |id| t = t.rstrip + "\n#-------------------------------\n[#{format('%03d', id)}]   # #{u(iv(infos[id], :name))}\nMapPosition = 2,17,15\n" unless t =~ /^\[#{format('%03d', id)}\]/ }
File.write(mt, "\uFEFF" + t)

GUARD = "aHerod Guard"
# floors 2 and 3: back-wall doors moved, the field door and the entrance mat taken out
def paint(m, cells)
  t = iv(m, :data); raw = t.d.dup; hdr = raw[0, 20]; _, w, h, = hdr.unpack("l<5"); dd = raw[20..].unpack("s<*")
  cells.each { |x, y, l, id| dd[x + y * w + l * w * h] = id }
  t.d = hdr + dd.pack("s<*")
end
WALL = [5257, 5265, 5273]; DOOR = [[5232, 5233, 5234], [5240, 5241, 5242], [5248, 5249, 5250]]
def door_at(cx) = (0..2).flat_map { |r| (0..2).map { |c| [cx - 1 + c, 1 + r, 1, DOOR[r][c]] } }
def wall_at(cx, y0) = (0..2).flat_map { |r| (0..2).map { |c| [cx - 1 + c, y0 + r, 1, WALL[r]] } }
NO_MAT = [14, 15, 16].map { |x| [x, 21, 1, 0] }
TILES = { F2 => wall_at(15, 1) + door_at(11) + door_at(19) + wall_at(15, 15) + NO_MAT,
          F3 => wall_at(15, 15) + NO_MAT }
floors = {
  F1 => [
    *[14, 15, 16].map { |x| [:warp, "Exit", x, 21, TIB, 44, 23, :down] },
    [:warp, "Stairs up", 15, 3, F2, 11, 4, :down],
    ["Guard", 15, 17, [page(
      [cmd(111, 0, [12, "$bag.has?(:CONTESTTOKEN)"]),
       *say("Herod's guard", "b", ["That's the next contestant's token!", "So you're taking his place?", "Go on out. The crowd is waiting."], 1),
       cmd(121, 1, [SW_TOKEN, SW_TOKEN, 0]), cmd(0, 1, []), cmd(411, 0, []),
       *say("Herod's guard", "b", ["Halt! Only the next contestant\ngoes out on the field.", "You're not on today's program.",
                                    "And the one who is up next\nnever came down!", "If you find him, send him to me."], 1),
       cmd(0, 1, []), cmd(412, 0, [])], char: GUARD, dir: :down),
      page([], sw: SW_TOKEN, through: true)]],
    ["Guard (aside)", 13, 18, [page([], through: true), page(say("Herod's guard", "b", ["Go on. The field is through there."]), char: GUARD, dir: :right, sw: SW_TOKEN)]],
    ["Mr. Dawson (field not built)", 15, 16, [page([], through: true), page(say("Mr. Dawson", "b", ["The battlefield isn't built yet!", "Come back soon."]), char: "DAWSON", dir: :down, sw: SW_TOKEN)]],
    [:moved, "Lamp seller", 3, 11, :right], [:moved, "Apprentice", 3, 12, :right],
    [:moved, "Glass seller", 3, 14, :right], [:moved, "Perfume seller", 27, 11, :left], [:moved, "Fish seller", 27, 14, :left],
    ["Bread seller", 9, 5, [page(say("Bread seller", "r", ["Warm bread and roasted chickpeas!", "Nobody watches the races hungry."]), char: "aWoman 2", dir: :down)]],
    ["Cushion seller", 21, 5, [page(say("Cushion seller", "r", ["Cushions! The stone seats are hard.", "Your back will thank me."]), char: "NPC 22", dir: :down)]]
  ],
  F2 => [
    [:warp, "Stairs down", 11, 3, F1, 15, 4, :down],
    [:warp, "Stairs up", 19, 3, F3, 15, 4, :down,
     [cmd(111, 0, [0, SW_CLUE, 1]), *say("Stadium hand", "b", ["Contestants only up there.", "Talk to the scribe first."], 1),
      cmd(209, 1, [-1, set(dup(iv(iv($tmpl, :pages)[0], :move_route)), repeat: false, skippable: true, list: [mv(1), dup($mv0)])]),
      cmd(210, 1, []), cmd(115, 1, []), cmd(0, 1, []), cmd(412, 0, [])]],
    ["Stadium hand", 21, 4, [page(say("Stadium hand", "b", ["The stairs go up to the contestants.", "Only people on the program go up."]), char: "NPC 06", dir: :down)]],
    ["Scribe", 15, 5, [page(say("Scribe", "b", ["I keep the program for today's games.", "The next contestant still hasn't gone\ndown. The guard is not happy!",
                                                "He's a runner from Cana.\nHe brought a Ponyta.", "When he gets nervous, he can't stand\nstill. He paces back and forth.",
                                                "Go up to the top floor and find him."]) + [cmd(121, 0, [SW_CLUE, SW_CLUE, 0])], char: "NPC 15", dir: :down),
                       page(say("Scribe", "b", ["A runner from Cana with a Ponyta.", "Look for the one who can't stand still."]), char: "NPC 15", dir: :down, sw: SW_CLUE)]],
    ["Field view", 15, 17, [page(say(nil, "b", ["Down on the field, a man in orange\nwaits by the torches.", "The crowd chants a name: Menahem!"]).each { |c| iv(c, :parameters)[0] = u(iv(c, :parameters)[0]).sub("\\b", "") })]],
    trainer("Fan Talmai", 4, 11, "NPC 13", :right, :TENTMAKER, "Talmai", "b", ["Best seats in the house. You want them?\nBattle me for them!"], ["Fine, sit wherever you like."]),
    trainer("Fan Gilad", 26, 11, "NPC 07", :left, :SHEPHERD, "Gilad", "b", ["I left my sheep for this!", "Let's give the crowd a warm-up."], ["My sheep would have booed me."]),
    trainer("Fan Orpah", 8, 6, "NPC 23", :down, :SPICETRADER, "Orpah", "r", ["It's so loud in here!", "Battle me while we wait."], ["The games should start soon."]),
    trainer("Fan Abital", 22, 6, "aWoman 1", :down, :PILGRIM, "Abital", "r", ["I came for the hot springs.", "But a battle sounds fun too!"], ["Back to the springs for me."])
  ],
  F3 => [
    [:warp, "Stairs down", 15, 3, F2, 19, 4, :down],
    ["Field view", 15, 17, [page(say(nil, "b", ["From up here you can see the whole field.", "The sand is raked smooth. The torches\nare lit."]).each { |c| iv(c, :parameters)[0] = u(iv(c, :parameters)[0]).sub("\\b", "") })]],
    trainer("Runner Nikon", 5, 7, "NPC 17", :down, :RUNNER, "Nikon", "b", ["I run the long race. Can you keep up?"], ["Not me. I'm on later.", "Try someone else!"]),
    trainer("Wrestler Kosmas", 9, 5, "Man 2", :down, :WRESTLER, "Kosmas", "b", ["Warming up! You'll do."], ["Next up? Not me.", "I'm in the last match today."]),
    trainer("Runner Philo", 21, 5, "NPC 19", :down, :RUNNER, "Philo", "b", ["My legs are ready. Are yours?"], ["I'm from Sepphoris, not Cana.", "Keep looking!"]),
    trainer("Wrestler Leon", 25, 7, "NPC 21", :down, :WRESTLER, "Leon", "b", ["Nobody pins me!"], ["I'm not next. I'm in no hurry."]),
    trainer("Runner Damon", 3, 13, "NPC 24", :right, :RUNNER, "Damon", "b", ["I'm on after lunch.\nLet's practice."], ["Not me! I'm calm as a lake."]),
    trainer("Wrestler Theon", 28, 13, "NPC 04", :left, :WRESTLER, "Theon", "b", ["The crowd loves a strong man!"], ["Nervous? Me? Never.", "Try someone else."]),
    trainer("Runner Ari", 23, 19, "Man 6", :up, :RUNNER, "Ari", "b", ["Fast feet, fast Pokémon!"], ["I'm from Magdala.", "The runner from Cana is around here."]),
    ["Runner Uzziel", 11, 19, :uzziel]
  ]
}
UZZ_BATTLE = [cmd(355, 0, ["pbTrainerIntro(:RUNNER)"]), *say(nil, "b", ["Me? Is it my turn?\nI can't go out there!", "The whole city is watching...",
              "Let's see if you're any better than me."]),
              cmd(111, 0, [12, "TrainerBattle.start(:RUNNER,\"Uzziel\")"]),
              *say(nil, "b", ["You are better than me. Way better.", "Here. Take my token.\nGo out there in my place."], 1),
              cmd(355, 1, ["pbReceiveItem(:CONTESTTOKEN)"]), cmd(123, 1, ["A", 0]), cmd(0, 1, []), cmd(412, 0, []), cmd(355, 0, ["pbTrainerEnd"])]
floors.each do |mid, list|
  m = mid == F1 ? f1 : set(dup(f1), events: {})
  paint(m, TILES[mid]) if TILES[mid]
  evs = mid == F1 ? iv(m, :events) : {}
  names = list.map { |x| x[0] == :warp || x[0] == :moved ? x[1] : x[0] }
  evs.delete_if { |_, e| names.include?(u(iv(e, :name))) } if mid == F1
  list.each do |x|
    eid = (evs.keys.max || 0) + 1
    case x[0]
    when :warp then _, n, ex, ey, to, tx, ty, dir, pre = x; evs[eid] = set(warp(n, ex, ey, to, tx, ty, dir, pre: pre || []), id: eid)
    when :moved
      _, n, ex, ey, dir = x; e = moved[n == "Lamp seller" ? "Lamp maker" : n] or next
      e = dup(e); iv(e, :pages).each { |pg| set(iv(pg, :graphic), direction: DIRS[dir]) }
      if n == "Lamp seller"   # shop vendors are women: the lamp maker's stall is run by a woman
        set(e, name: n)
        iv(e, :pages).each do |pg|
          set(iv(pg, :graphic), character_name: "Women 4")
          iv(pg, :list).each { |c| pr = iv(c, :parameters); pr[0] = u(pr[0]).sub("\\bLamp maker:", "\\rLamp seller:").sub(/\A\\b/, "\\r") if iv(c, :code) == 101 }
        end
      end
      evs[eid] = set(e, id: eid, x: ex, y: ey)
    else
      n, ex, ey, pages = x
      if pages == :uzziel
        p1 = page(UZZ_BATTLE, char: "NPC 03", dir: :left)
        set(iv(p1, :move_route), repeat: true, skippable: false, list: [mv(2), mv(15, [24]), mv(3), mv(15, [10]), mv(3), mv(15, [24]), mv(2), mv(15, [10]), dup($mv0)])
        set(p1, move_type: 3, move_frequency: 4)
        pages = [p1, page(say(nil, "b", ["I'll watch from up here.", "Good luck out there!"]), char: "NPC 03", dir: :down, self_a: true)]
      end
      evs[eid] = set(dup($tmpl), id: eid, name: n, x: ex, y: ey, pages: pages)
    end
  end
  set(m, events: evs)
  File.binwrite(mapfile(mid), Marshal.dump(m))
end
# the stadium's entrance on Tiberius
tib = load_map(TIB); tevs = iv(tib, :events)
old = tevs.find { |_, e| iv(e, :name) == "Door: Stadium" }&.first
did = old || tevs.keys.max + 1
tevs[did] = set(warp("Door: Stadium", 44, 22, F1, 15, 20, :up), id: did)
File.binwrite(mapfile(TIB), Marshal.dump(tib))
set(sys, magic_number: iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "stadium: floors #{F1}, #{F2}, #{F3}; #{moved.size} sellers moved"
