# encoding: utf-8
# Britain swapped Cana's vineyard and the Game Corner (now the Bet Midrash) in the map editor (Dec 6 2026).
# This fixes what the move left behind:
#   - the signs: "CANA BET MIDRASH" by its new door (37,27), "CANA VINEYARD" by the vines
#   - the Bet Midrash's exit (map 124) comes out at the new door
#   - "Vine" events at the foot of each new row of vines (the old ones went with the old vineyard)
#   - the Game Corner map is called "Cana Bet Midrash"
# Re-runnable. Usage: ruby tools/rmxp/cana_swap.rb
require_relative 'stubs'
require_relative 'lib'
module GameData; class MapMetadata; end; end
CANA, BM = 86, 124
DOOR_OUT = [37, 28, 2]

cana = load_map(CANA)
ev = iv(cana, :events)
sign_text = ->(e, text) {
  iv(e, :pages).each do |pg|
    iv(pg, :list).each { |c| iv(c, :parameters)[0] = text if iv(c, :code) == 101 }
    iv(pg, :list).reject! { |c| iv(c, :code) == 401 }
  end
}
signs = ev.values.select { |e| iv(e, :name) == "Sign" }
bm_sign = signs.find { |e| [iv(e, :x), iv(e, :y)] == [35, 28] }
vine_sign = signs.find { |e| [iv(e, :x), iv(e, :y)] == [21, 15] }
raise "signs not found" unless bm_sign && vine_sign
sign_text.(bm_sign, "CANA BET MIDRASH\\nSit, read, and win coins!")
sign_text.(vine_sign, "CANA VINEYARD\\nThe grapes for Hannah's wine grow here.")

# vines: one at the foot of each column of vines (face it and press the action button)
# (only the first time: Britain then copied them onto every vine tile himself)
nid = ev.keys.max
(ev.values.any? { |e| iv(e, :name) =~ /\AVine/ } ? [] : [[11, 14], [12, 14], [14, 13], [15, 13], [17, 13], [18, 13], [20, 13], [21, 13]]).each_with_index do |(x, y), i|
  e = deep(vine_sign)
  nid += 1
  setv(e, id: nid, name: "Vine #{i + 1}", x: x, y: y)
  iv(e, :pages).each { |pg| setv(iv(pg, :graphic), tile_id: 0, character_name: "") }
  sign_text.(e, "Ripe grapes hang from the vine.")
  ev[nid] = e
end
File.binwrite(format('game/Data/Map%03d.rxdata', CANA), Marshal.dump(cana))

# the Bet Midrash's door mat leads out to the new door
bm = load_map(BM)
iv(bm, :events).each_value do |e|
  iv(e, :pages).each do |pg|
    iv(pg, :list).each do |c|
      pr = iv(c, :parameters)
      pr[2], pr[3], pr[4] = *DOOR_OUT if iv(c, :code) == 201 && pr[0] == 0 && pr[1] == CANA
    end
  end
end
File.binwrite(format('game/Data/Map%03d.rxdata', BM), Marshal.dump(bm))

# its name
infos = Marshal.load(File.binread('game/Data/MapInfos.rxdata'))
setv(infos[BM], name: "Cana Bet Midrash")
File.binwrite('game/Data/MapInfos.rxdata', Marshal.dump(infos))
md = Marshal.load(File.binread('game/Data/map_metadata.dat'))
setv(md[BM], real_name: "Cana Bet Midrash")
File.binwrite('game/Data/map_metadata.dat', Marshal.dump(md))
pbs = 'game/PBS/map_metadata.txt'
txt = File.read(pbs, encoding: "bom|utf-8")
txt = txt.sub(/(\[#{BM}\][^\n]*\n(?:(?!\[|#-).*\n)*?)Name = .*\n/) { "#{$1}Name = Cana Bet Midrash\n" }
File.write(pbs, "﻿" + txt)
sf = 'game/Data/System.rxdata'
sys = Marshal.load(File.binread(sf))
sys.instance_variable_set(:@magic_number, iv(sys, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(sys))
puts "Cana: signs, vines and the Bet Midrash door fixed"
