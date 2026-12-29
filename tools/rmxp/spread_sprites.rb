# Spread look-alikes (Britain, Dec 28): generic townspeople across the game world are re-dressed from the
# kept sprites plus her 14 approved Emerald recolors, matched by man / woman / boy / girl / old man / old
# woman, so that the same sprite is as rare as possible within 12 tiles on a map. Trainers, Masters, the
# rival, story scenes (·L), Zealots, soldiers, religious leaders, job-specific looks (fishermen, shepherds,
# tentmakers, bakers...) and anyone named are left alone, except that a named person seen in two spots on
# one map keeps one look. Prints the clumps before and after. Re-runnable.
require_relative "stubs"
D = "game/Data"
def u(s) = s.to_s.dup.force_encoding("UTF-8")
POOL = {
  man: ["Man 2", "Man 6", "aMarket Vendor1", "NPC Gad", "NPC_ProfBirch", "aFarmer 2", "aJudean Trainer 1", "NPC 04", "NPC 06", "NPC 13",
        "NPC 17", "NPC 21", "NPC Stonecutter", "Em Man 1", "Em Man 2", "Em Man 3"],
  woman: ["Market Vendor2", "NPC Miriam", "NPC Tirzah", "Women 4", "aWoman 1", "aWoman 2", "NPC 22", "trainer_CHANNELER", "trainer_LASS",
          "NPC Stonecutter Woman", "trainer_VENDOR_F", "Em Woman 1"],
  boy: ["NPC 02", "trainer_TUBER_M", "trainer_BIRDKEEPER", "NPC Apprentice", "Em Boy 1"],
  girl: ["trainer_LITTLEGIRL1", "trainer_LITTLEGIRL2", "Em Girl 1", "Em Girl 2", "Em Girl 3", "Em Girl 4", "Em Girl 5", "Em Girl 6"],
  oldman: ["aOld Man 1", "Em Old Man 1", "Em Old Man 2", "Em Old Man 3"],
  oldwoman: ["trainer_ELDER_F"]
}
CAT = POOL.flat_map { |k, l| l.map { |c| [c, k] } }.to_h
CAT.delete("Em Boy 1"); CAT["Em Boy 1"] = :boy
GENERIC = /\A(Crowd: .*|Woman|Man|Boy|Girl|NPC|EV\d+|Old man|Old woman|Vendor|Seller|Merchant|Servant|Traveler.*|Neighbor|Shopper|Worker.*|Helper.*|Townsperson.*|Young man|Mother|Grandmother|Kid|Child.*|Daughter.*|Son|Guest.*|Mourner|Carrier|Messenger.*|Procession: .*|Gate: .*|Cove: .*|Beach .*|Market .*|Dock worker.*|Water woman|Rainy woman|Chasing .*|Shell girl|Tower grandma|Exit mourner.*|Feast .*|Girl \(sheet\)|.*\(sheet\)|Fan .*|Stadium hand|Ticket seller|Attendant|Scribe|Walker|.*seller|Apprentice|Clerk|Official|Freed man|Bath keeper|Basket woman|Net mender|Olive seller|Fish seller|Perfume seller|Glass seller|Bread seller|Cushion seller|Lamp seller)\z/i
SKIPNAME = /Trainer|Master|Rival|·L|Zealot|Runner|Wrestler|Jonah|Anna|Mom\b|Ezra|Baruch|Nahum|Asa|Hannah|Jotham/
real = ->(id) { [42, 43, 48].include?(id) || id >= 76 }
infos = Marshal.load(File.binread("#{D}/MapInfos.rxdata"))
maps = infos.keys.select { |id| real[id] && File.exist?(format("#{D}/Map%03d.rxdata", id)) }.sort.to_h { |id| [id, Marshal.load(File.binread(format("#{D}/Map%03d.rxdata", id)))] }
def sprite(e) = iv(e, :pages).map { |pg| u(iv(iv(pg, :graphic), :character_name)) }.find { |c| CAT[c] }
def battle?(e) = iv(e, :pages).any? { |pg| iv(pg, :list).any? { |c| iv(c, :code) == 111 && u(iv(c, :parameters)[1]).include?("TrainerBattle") } }
def clumps(maps, r = 8)
  n = 0
  maps.each_value do |m|
    ev = iv(m, :events).values.map { |e| [sprite(e), iv(e, :x), iv(e, :y), u(iv(e, :name)).sub(/ \(.*/, "")] }.select(&:first)
    ev.combination(2).each { |a, b| n += 1 if a[0] == b[0] && a[3] != b[3] && (a[1] - b[1]).abs + (a[2] - b[2]).abs <= r }
  end
  n
end
before = clumps(maps)
use = Hash.new(0); maps.each_value { |m| iv(m, :events).each_value { |e| s = sprite(e); use[s] += 1 if s } }
changed = 0
maps.each do |mid, m|
  evs = iv(m, :events).values
  units = evs.select { |e| (s = sprite(e)) && !battle?(e) && u(iv(e, :name)) !~ SKIPNAME && u(iv(e, :name)) =~ GENERIC }
             .group_by { |e| u(iv(e, :name)) =~ /\A(Crowd|Procession|Gate|Cove|Fan) / ? iv(e, :id) : u(iv(e, :name)).sub(/ \(.*/, "") }
  # forget the old looks of everyone being re-dressed, then dress them one at a time
  assigned = {}; free = units.values.flatten
  fixed = evs - free
  units.each_value do |grp|
    e = grp.first; cat = CAT[sprite(e)]; cands = POOL[cat]
    score = ->(c) {
      near = (fixed + assigned.keys).count { |o| (assigned[o] || sprite(o)) == c && grp.none?(o) && grp.any? { |g| (iv(o, :x) - iv(g, :x)).abs + (iv(o, :y) - iv(g, :y)).abs <= 12 } }
      onmap = (fixed + assigned.keys).count { |o| (assigned[o] || sprite(o)) == c }
      [near, onmap, use[c]]
    }
    pick = cands.min_by { |c| score.(c) }
    grp.each do |g|
      old = sprite(g); use[old] -= 1; use[pick] += 1; assigned[g] = pick
      iv(g, :pages).each { |pg| gr = iv(pg, :graphic); gr.instance_variable_set(:@character_name, pick) if CAT[u(iv(gr, :character_name))] }
      changed += 1 if old != pick
    end
  end
  File.binwrite(format("#{D}/Map%03d.rxdata", mid), Marshal.dump(m))
end
after = clumps(maps)
puts "re-dressed #{changed} people; same-sprite pairs within 8 tiles: #{before} before, #{after} after"
puts "new sprites now used: " + POOL.values.flatten.grep(/^Em /).map { |c| "#{c} #{use[c]}" }.join(", ")
