# Stadium fixes after Britain's test (Dec 29):
# - The floor 1 guard walks to his new spot (two steps left) and faces down, instead of popping there.
# - Walking out to face Menahem goes sideways first, then down/up, then turns to him (no stepping across
#   the court lines from the door).
# - Menahem's first line after the battle is no longer the same as his lose text.
# - Once Menahem is beaten (switch 102), the guard and the fans (not the sellers) talk about the win.
# Run after stadium_life.rb, tiberias_stadium.rb (REBUILD) and menahem_battle.rb. Re-runnable.
require_relative "stubs"
D = "game/Data"; F1 = 182; F2 = 184; FIELD = 187; SW_TOKEN = 98; SW_WON = 102
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
def u(s) = s.to_s.dup.force_encoding("UTF-8")
$tmpl = iv(load_map(156), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
$cmd0 = iv(iv($tmpl, :pages)[0], :list)[0]; $mv0 = iv(iv(iv($tmpl, :pages)[0], :move_route), :list).last
def cmd(code, ind, prm) = set(dup($cmd0), code: code, indent: ind, parameters: prm)
def mv(code, prm = []) = set(dup($mv0), code: code, parameters: prm)
def route(list) = set(dup(iv(iv($tmpl, :pages)[0], :move_route)), repeat: false, skippable: false, list: list + [dup($mv0)])
def say(name, col, boxes, ind = 0)
  boxes.each_with_index.flat_map do |b, n|
    l1, l2 = b.split("\n", 2)
    [cmd(101, ind, [(n == 0 && name ? "\\#{col}#{name}: " : "\\#{col}") + l1])] + (l2 ? [cmd(401, ind, [l2])] : [])
  end
end
def win_page(e, lines)
  base = iv(e, :pages).last; pg = dup(base)
  first = iv(iv(e, :pages)[0], :list).find { |c| iv(c, :code) == 101 }
  txt = first ? u(iv(first, :parameters)[0]) : "\\b"
  col = txt[1] == "r" ? "r" : "b"; name = txt[/\A\\[br]([^:]{1,24}):/, 1]
  c = iv(pg, :condition); set(c, switch1_valid: true, switch1_id: SW_WON)
  set(pg, list: say(name, col, lines) + [cmd(0, 0, [])])
  pg
end

# ---- floor 1: the guard walks aside; what he says after the win
m = load_map(F1); evs = iv(m, :events)
g = evs.values.find { |e| u(iv(e, :name)) == "Guard" }; gid = iv(g, :id)
l = iv(iv(g, :pages)[0], :list)
i = l.index { |c| iv(c, :code) == 121 && iv(c, :parameters)[0] == SW_TOKEN }
unless l[i - 1] && iv(l[i - 1], :code) == 210
  ind = iv(l[i], :indent)
  l.insert(i, cmd(209, ind, [0, route([mv(29, [3]), mv(2), mv(2), mv(16)])]), cmd(210, ind, []))
end
aside = evs.values.find { |e| u(iv(e, :name)) == "Guard (aside)" }
iv(aside, :pages).pop if iv(aside, :pages).size > 2
p2 = dup(iv(aside, :pages)[1]); set(iv(p2, :condition), switch1_id: SW_WON)
set(p2, list: say("Herod's guard", "b", ["You beat Menahem!", "The whole city heard that crowd.", "Come and go as you like, champion."]) + [cmd(0, 0, [])])
iv(aside, :pages) << p2
FANS1 = { "Crowd: Fan 1" => ["You beat Menahem!\nI saw the whole thing!"],
          "Crowd: Fan 2" => ["Nobody has ever beaten Menahem here.", "Until you!"],
          "Crowd: Boy" => ["You're my hero!", "I'm going to battle like you someday!"],
          "Crowd: Old man" => ["In all my years, I've never seen that.", "The king will hear about this."],
          "Crowd: Traveler" => ["We walked all the way from Nain.", "And we saw you beat Menahem!"],
          "Crowd: Traveler's wife" => ["My feet still hurt.", "But that battle was worth it!"],
          "Crowd: Walker" => ["Everyone in Tiberias is\ntalking about you!"],
          "Crowd: Mother" => ["My little girl hasn't stopped\ncheering for you."],
          "Crowd: Girl" => ["Mama let me watch your battle!", "It was the best one!"] }
FANS2 = { "Crowd: Cheering fan 1" => ["You beat Menahem!", "What a battle!"],
          "Crowd: Cheering fan 2" => ["The whole stadium is chanting\nyour name now!"],
          "Crowd: Orpah's friend" => ["I came for the snacks.", "I stayed for you!"],
          "Crowd: Abital's friend" => ["Wait until they hear about this\nin Capernaum!"],
          "Crowd: Boy" => ["Faster than a Ponyta!", "That was you!"],
          "Crowd: Fan 1" => ["Too Greek or not,\nthat was a great battle."],
          "Crowd: Fan 2" => ["I love the Pokémon battles.", "And that was the best one yet!"],
          "Crowd: Mother" => ["The crowd went wild!", "I could barely hold on to her!"],
          "Crowd: Girl" => ["I could see you this time!", "You won!"],
          "Crowd: Old fan" => ["Menahem never lost here...", "until today."],
          "Scribe" => ["I'll write your name in the program.", "The one who beat Menahem!"],
          "Fan Talmai" => ["Best seats in the house,\nand I saw you win!"],
          "Fan Gilad" => ["My sheep would cheer for you too!"],
          "Fan Orpah" => ["You did it!", "The games will never be the same."],
          "Fan Abital" => ["Forget the hot springs.", "That battle was better!"] }
[[m, FANS1, F1], [load_map(F2), FANS2, F2]].each do |mm, fans, mid|
  iv(mm, :events).each_value do |e|
    lines = fans[u(iv(e, :name))] or next
    iv(e, :pages).delete_if { |pg| (c = iv(pg, :condition)) && iv(c, :switch1_valid) && iv(c, :switch1_id) == SW_WON }
    iv(e, :pages) << win_page(e, lines)
  end
  File.binwrite(mapfile(mid), Marshal.dump(mm))
end

# ---- the field: sideways first, then down/up, then face Menahem; a new first line after the battle
fm = load_map(FIELD); an = iv(fm, :events).values.find { |e| u(iv(e, :name)) == "Announcer" }
men = iv(fm, :events).values.find { |e| u(iv(e, :name)) == "Master Menahem" }
fix = lambda do |list|
  list.each do |c|
    pr = iv(c, :parameters)
    if iv(c, :code) == 355 && u(pr[0]).include?("force_move_route")
      a = u(pr[0]).lines
      dy = a.find { |x| x.include?("dy.abs.times") }; dx = a.find { |x| x.include?("dx.abs.times") }
      if a.index(dy) < a.index(dx) then a[a.index(dy)], a[a.index(dx)] = dx, dy end
      pr[0] = a.join
    end
    pr[0] = u(pr[0]).sub("The crowd is cheering for you, not me!", "Well! The king will want to meet you.") if iv(c, :code) == 101
  end
end
fix.(iv(iv(an, :pages)[1], :list)); fix.(iv(iv(men, :pages)[0], :list))
File.binwrite(mapfile(FIELD), Marshal.dump(fm))
puts "guard walks aside; walk-up sideways first; new post-battle line; fans talk about the win"
