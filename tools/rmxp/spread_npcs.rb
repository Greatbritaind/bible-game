# Spread out look-alike NPCs (Dec 15). Only everyday townspeople change: seal masters, seal house trainers,
# trainers anywhere (their battle picture matches their sprite), named story people, uniforms (Zealots,
# Romans, Pharisees), story scenes (Nain's funeral), the teacher and the multiplayer maps are left alone.
# For each everyday person:
#   - a sprite Britain cut on the sort page (still modern-looking) is always replaced;
#   - a sprite already worn by someone else on the same map is replaced;
#   - a sprite used more than LIMIT times in the whole game gives up its extra uses.
# The new sprite is from the same group (man, woman, old man, old woman, boy, girl), not yet on that map,
# and the least used one. One person shown by two events ("Eli (door)" / "Eli (side)") keeps one look.
# Re-run it after a build script rebuilds a map. Usage: ruby tools/rmxp/spread_npcs.rb [--dry]
require_relative "stubs"
require "json"
D = "game/Data"; LIMIT = 10
DRY = ARGV.include?("--dry")
infos = Marshal.load(File.binread(File.join(D, "MapInfos.rxdata")))
SAMPLE = [1, 2, 3, 4, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39,
          40, 41, 43, 44, 45, 46, 47, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75]
MULTI = (137..144).to_a + (148..152).to_a + [168, 169]   # Wolves Among the Sheep, Fishers, Escape to Egypt
GYMS = [89, 118, 119, 135, 159]                     # seal houses and their lobbies
KEEP_NAMES = /Trainer\(|Leader|Master|Rival|Barak|Nahum|Jotham|Hannah|\bAsa\b|Ezra|teacher|Jesus|Zealot|Roman|Soldier|guard|Pharisee|Sadducee|
              Rabbi|Priest|Bride|Groom|Professor|Levi|\bEli\b|Jonah|Anna|Shira|Miriam|Tirzah|\bGad\b|\bIra\b|Adah|Tova|Hooded|Procession|Gate:|
              mourner|carrier|Messenger|\bAvi\b|Nadab|Keren|Lillipup|Wingull|Pidgey|Follower|Mom|Mother|Father|Widow|Son\b|Tomb boy|Flute|Baruch/xi
# Groups. Only sprites that fit the first century are offered as replacements.
GROUP = {
  man: ["Man 2", "Man 6", "aFisherman2", "Trainer_FISHERMAN", "Trainer_BIG MAN", "Trainer_SHEPHERD", "Trainer_TENTMAKER", "aFarmer 2",
        "aMarket Vendor1", "trainer_BAKER", "NPC Stonecutter", "NPC_ProfBirch", "NPC 06", "NPC 13", "NPC 17", "NPC 21", "trainer_ELITEFOUR_Bruno"],
  oldman: ["aOld Man 1", "aOld Scribe", "Trainer_OLD FISHERMAN"],
  woman: ["aWoman 1", "aWoman 2", "Women 4", "Market Vendor2", "trainer_VENDOR_F", "trainer_SPICETRADER", "trainer_WEAVER",
          "NPC Stonecutter Woman", "NPC 22", "trainer_CHANNELER", "trainer_LASS"],
  oldwoman: ["trainer_ELDER_F"],
  boy: ["trainer_TUBER_M", "NPC Apprentice", "NPC 02", "trainer_BIRDKEEPER"],
  girl: ["trainer_LITTLEGIRL1", "trainer_LITTLEGIRL2", "NPC 04"],
}
# Cut (modern) sprites still worn by someone, and the group each one's wearer belongs to.
CUT = { "NPC 03" => :man, "NPC 05" => :boy, "NPC 07" => :man, "NPC 08" => :girl, "NPC 12" => :oldman, "NPC 14" => :oldwoman,
        "NPC 18" => :man, "NPC 19" => :woman, "NPC 24" => :girl, "NPC 11" => :oldwoman, "NPC 23" => :woman, "trainer_HIKER" => :man,
        "trainer_YOUNGSTER" => :boy, "NPC 01" => :man, "NPC 09" => :man, "NPC 10" => :oldman, "NPC 15" => :man, "NPC 16" => :girl,
        "NPC 20" => :man, "NPC 25" => :woman, "NPC 26" => :man, "NPC 27" => :man, "NPC 28" => :woman, "NPC 29" => :boy }
# Approved recolors that are still waiting: their wearers keep them (they'll look right once approved).
PENDING = ["NPC 11", "NPC 23"]
# Work-clothes looks stay with the work: a fisherman stays in fisherman sprites, a shepherd in the shepherd's.
ROLES = [[/fisher|net mender|hired man|boatman|zebedee|dock/i, ["aFisherman2", "Trainer_FISHERMAN", "Trainer_OLD FISHERMAN", "Trainer_BIG MAN"]],
         [/shepherd/i, ["Trainer_SHEPHERD", "trainer_BIRDKEEPER"]], [/farmer/i, ["aFarmer 2", "NPC 06", "NPC 21"]]]
CAT = {}; GROUP.each { |g, l| l.each { |s| CAT[s] = g } }

maps = {}
infos.keys.sort.each do |id|
  next if SAMPLE.include?(id) || MULTI.include?(id)
  f = format("%s/Map%03d.rxdata", D, id); next unless File.exist?(f)
  maps[id] = Marshal.load(File.binread(f))
end
sprite_of = ->(e) { iv(e, :pages).map { |pg| iv(iv(pg, :graphic), :character_name).to_s }.reject(&:empty?).first }

# people: [map, key, [events], sprite, movable?]
people = []
maps.each do |id, m|
  evs = iv(m, :events).values.select { |e| s = sprite_of.(e); s && !s.start_with?("Object", "Followers/") }
  base = ->(e) { iv(e, :name).to_s.sub(/\s*\(.*\)\s*(·L)?\s*$/, "").strip }
  groups = evs.group_by { |e| base.(e) }
  groups.each do |b, list|
    names = list.map { |e| iv(e, :name).to_s }.uniq
    sets = names.size > 1 && list.map { |e| sprite_of.(e) }.uniq.size == 1 ? [list] : list.map { |e| [e] }
    sets.each do |set|
      e = set.first; s = sprite_of.(e)
      movable = !GYMS.include?(id) && iv(e, :name).to_s !~ KEEP_NAMES && (CAT[s] || (CUT[s] && !PENDING.include?(s)))
      people << { map: id, name: iv(e, :name).to_s, events: set, sprite: s, movable: !!movable }
    end
  end
end
count = Hash.new(0); people.each { |p| count[p[:sprite]] += 1 }
on_map = Hash.new { |h, k| h[k] = Hash.new(0) }; people.each { |p| on_map[p[:map]][p[:sprite]] += 1 }

changes = []
pick = ->(p, cat) {
  role = ROLES.find { |re, _| p[:name] =~ re }
  pool = role ? GROUP[cat] & role[1] : GROUP[cat]
  pool.reject { |s| s == p[:sprite] || on_map[p[:map]][s] > 0 }.min_by { |s| [count[s], pool.index(s)] }
}
move = ->(p, cat, why) {
  n = pick.(p, cat) or return
  count[p[:sprite]] -= 1; on_map[p[:map]][p[:sprite]] -= 1; count[n] += 1; on_map[p[:map]][n] += 1
  changes << { map: p[:map], map_name: iv(infos[p[:map]], :name), who: p[:name], from: p[:sprite], to: n, why: why }
  p[:sprite] = n
}
mov = people.select { |p| p[:movable] }
# 1. cut sprites
mov.select { |p| CUT[p[:sprite]] }.each { |p| move.(p, CUT[p[:sprite]], "modern look") }
# 2. same sprite twice on one map: move people until only one wears it (people who can't move keep theirs)
mov.each { |p| move.(p, CAT[p[:sprite]], "same look on this map") if CAT[p[:sprite]] && on_map[p[:map]][p[:sprite]] > 1 }
# 3. sprites used too often across the game
GROUP.values.flatten.sort_by { |s| -count[s] }.each do |s|
  over = mov.select { |p| p[:sprite] == s }.reverse
  over.each { |p| break if count[s] <= LIMIT; move.(p, CAT[s], "used #{count[s]} times in the game") }
end

unless DRY
  touched = {}
  people.each do |p|
    p[:events].each do |e|
      orig = sprite_of.(e)
      iv(e, :pages).each do |pg|
        g = iv(pg, :graphic); old = iv(g, :character_name).to_s
        next if old.empty? || old == p[:sprite] || old.start_with?("Object", "Followers/")
        next unless old == orig                # only the page(s) wearing the person's own look
        g.instance_variable_set(:@character_name, p[:sprite]); touched[p[:map]] = true
      end
    end
  end
  touched.each_key { |id| File.binwrite(format("%s/Map%03d.rxdata", D, id), Marshal.dump(maps[id])) }
  sy = Marshal.load(File.binread(File.join(D, "System.rxdata"))); sy.instance_variable_set(:@magic_number, iv(sy, :magic_number) + 1)
  File.binwrite(File.join(D, "System.rxdata"), Marshal.dump(sy))
end
File.write("/home/claude/work/spread_changes.json", JSON.pretty_generate(changes))
puts "#{changes.size} changes (#{people.count { |p| p[:movable] }} everyday people of #{people.size})"
changes.group_by { |c| c[:why].sub(/\d+/, "N") }.each { |w, l| puts "  #{l.size} x #{w}" }
puts "most used now:"; count.select { |s, _| CAT[s] }.sort_by { |_, n| -n }.first(12).each { |s, n| puts "  #{n.to_s.rjust(3)} #{s}" }
