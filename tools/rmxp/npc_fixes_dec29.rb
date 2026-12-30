# Britain, Dec 29:
#  - NPC 04 is a woman: men using it get men's sprites (the Daisy's house woman keeps it).
#  - Tube/swimmer sprites are for people in the water only: the two on land get boys' sprites.
#  - Sellers are women: the few still talking as men get \r and a woman's sprite.
#  - The Lamp Shop and Market Hall in Tiberias had nobody inside: two people each.
#  - The sleeping worker lies down (NPC 21 Asleep.png, made from NPC 21 turned on his side).
require_relative "stubs"
D = "game/Data"
def u(s) = s.to_s.dup.force_encoding("UTF-8")
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def load(id) = Marshal.load(File.binread(format("#{D}/Map%03d.rxdata", id)))
def save(id, m) = File.binwrite(format("#{D}/Map%03d.rxdata", id), Marshal.dump(m))
def ev(m, name) = iv(m, :events).values.find { |e| u(iv(e, :name)) == name } || abort("no #{name}")
def look(e, char) = iv(e, :pages).each { |pg| set(iv(pg, :graphic), character_name: char) }
SWAP = { # map => { event => sprite }
  178 => { "Freed man" => "Em Man 2" }, 172 => { "Townsperson Merchant" => "NPC 06", "Townsperson Boy" => "trainer_BIRDKEEPER" },
  162 => { "Merchant" => "Man 2" }, 156 => { "Traveler 1" => "aJudean Trainer 1", "Fish seller" => "aMarket Vendor1", "Olive seller" => "trainer_VENDOR_F" },
  126 => { "Gate: man" => "NPC 13" }, 182 => { "Crowd: Fan 2" => "Em Man 1", "Fish seller" => "NPC 22", "Ticket seller" => "Em Woman 1" },
  185 => { "Wrestler Theon" => "NPC Stonecutter" }, 164 => { "Kid" => "NPC Apprentice" }, 184 => {} }
WOMEN = { 156 => ["Fish seller", "Olive seller"], 182 => ["Fish seller", "Ticket seller"], 184 => ["Crowd: Snack seller"] }
SWAP.each do |id, h|
  m = load(id)
  h.each { |n, c| look(ev(m, n), c) }
  (WOMEN[id] || []).each do |n|
    iv(ev(m, n), :pages).each { |pg| iv(pg, :list).each { |c| iv(c, :parameters)[0] = u(iv(c, :parameters)[0]).gsub("\\b", "\\r") if [101, 401].include?(iv(c, :code)) } }
  end
  save(id, m)
end
# sleeping worker lies on his mat
m = load(188); e = ev(m, "Sleeping worker"); look(e, "NPC 21 Asleep")
iv(e, :pages).each { |pg| set(pg, walk_anime: false, step_anime: false, direction_fix: true); set(iv(pg, :graphic), direction: 2, pattern: 0) }
save(188, m)
# people for the two empty houses (built like the Workers' Lodging NPCs)
tmpl = ev(load(188), "Worker")
def npc(tmpl, eid, name, x, y, char, dir, sex, lines)
  e = set(dup(tmpl), id: eid, name: name, x: x, y: y); pg = iv(e, :pages)[0]
  set(iv(pg, :graphic), character_name: char, direction: dir)
  c0 = iv(pg, :list).find { |c| iv(c, :code) == 101 }; tail = iv(pg, :list).last
  spk = name.split(" (").first
  set(pg, list: lines.each_with_index.map { |l, i| set(dup(c0), parameters: [i == 0 ? "\\#{sex}#{spk}: #{l}" : "\\#{sex}#{l}"]) } + [tail])
  set(e, pages: [pg])
end
{ 174 => [["Lamp maker", 11, 6, "Em Man 3", 2, "b", ["I make the lamps here.", "My wife sells them at the stadium.", "The palace buys a hundred a month.\nHerod likes his halls bright."]],
          ["Boy", 6, 8, "Em Boy 1", 8, "b", ["I'm learning to shape clay.", "My lamps come out lumpy.\nDad says they're fine for the stables!"]]],
  177 => [["Sweeper", 12, 7, "aJudean Trainer 1", 4, "b", ["So quiet in here today.", "The sellers took their stalls\nto the stadium.", "That's where the crowds are."]],
          ["Shopper", 9, 9, "aWoman 2", 8, "r", ["I came for glass and found\nan empty hall!", "I guess I'm going to the stadium too."]]] }.each do |id, people|
  m = load(id); evs = iv(m, :events)
  people.each do |n, *rest|
    next if evs.values.any? { |e| u(iv(e, :name)) == n }
    eid = evs.keys.max + 1; evs[eid] = npc(tmpl, eid, n, *rest)
  end
  save(id, m)
end
puts "done"
