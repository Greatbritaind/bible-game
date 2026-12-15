# Healing items for seal masters and bosses (Dec 15, Britain's yes). In battle the AI uses one when its
# Pokémon is low on HP; each listed item is used once. The plan, going forward:
#   seal 1 Hannah: none | seal 2 Jotham: 1 Super Potion (like Misty in FireRed) | seal 3 Nahum, Barak: 1 Super Potion
#   seal 4 Asa: 2 Super Potions | seals 5-6: 2 Hyper Potions | seals 7-8: 2 Hyper Potions or 1 Full Restore
#   final boss: 2 Full Restores | rival: 1 Potion from his 3rd battle on (versions 6-11)
# Writes both PBS/trainers.txt and Data/trainers.dat. Re-runnable.
require_relative "stubs"
module GameData; class Trainer; end; end
ITEMS = {
  [:LEADER_Jotham, "Jotham"] => %i[SUPERPOTION],
  [:LEADER_Nahum, "Nahum"] => %i[SUPERPOTION],
  [:ZEALOTCAPTAIN, "Barak"] => %i[SUPERPOTION],
  [:LEADER_Asa, "Asa"] => %i[SUPERPOTION SUPERPOTION],
}
(6..11).each { |v| ITEMS[[:RIVAL1, "Blue", v]] = %i[POTION] }

dat = "game/Data/trainers.dat"; t = Marshal.load(File.binread(dat))
ITEMS.each do |(type, name, ver), items|
  key = [type, name, ver || 0]
  abort "no trainer #{key.inspect}" unless t[key]
  t[key].instance_variable_set(:@items, items)
end
File.binwrite(dat, Marshal.dump(t))

pbs = "game/PBS/trainers.txt"; raw = File.binread(pbs); bom = raw.start_with?("\xEF\xBB\xBF".b)
s = raw.force_encoding("UTF-8").sub(/\A﻿/, ""); nl = s.include?("\r\n") ? "\r\n" : "\n"
ITEMS.each do |(type, name, ver), items|
  head = "[#{type},#{name}#{ver && ver > 0 ? ",#{ver}" : ""}]"
  i = s.index(head + nl) or abort "no #{head} in trainers.txt"
  body_start = i + head.size + nl.size
  nxt = s.index(/^(\[|#-)/, body_start) || s.size
  body = s[body_start...nxt].lines.reject { |l| l.start_with?("Items =") }.join
  s = s[0...body_start] + "Items = #{items.join(',')}#{nl}" + body + s[nxt..]
end
File.binwrite(pbs, (bom ? "\xEF\xBB\xBF".b : "".b) + s.b)
ITEMS.each { |k, v| puts "#{k.compact.join(' ')}: #{v.join(', ')}" }
