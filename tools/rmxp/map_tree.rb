# Tidies the map list (Dec 9): the Hideout Cave floors go under Arbel Forest, and a blank
# "Game Maps" folder map (153, the first map under INTRO/Road to Jerusalem) holds every map the class sessions use: the Bet Midrash, Four
# Corners, Wolves (village and houses) and Fishers (shore and islands). Re-runnable.
require_relative 'stubs'
require_relative 'lib'
GAME = 153
ARBEL = 84
infos = Marshal.load(File.binread('game/Data/MapInfos.rxdata'))
# the folder map: a small blank map (copied from Four Corners' settings, nothing on it)
unless infos[GAME]
  m = load_map(136)
  w, h = 20, 15
  t = iv(m, :data)
  t.instance_variable_set(:@d, [3, w, h, 3, w * h * 3].pack("l<5") + ([0] * (w * h * 3)).pack("s<*"))
  setv(m, width: w, height: h, events: {}, autoplay_bgm: false, autoplay_bgs: false, encounter_list: [])
  File.binwrite(format('game/Data/Map%03d.rxdata', GAME), Marshal.dump(m))
  infos[GAME] = deep(infos[136])
end
setv(infos[GAME], name: "Game Maps", parent_id: 79, expanded: true)   # (under the game's own maps, first: above Chorazin)
[145, 146, 147].each { |id| setv(infos[id], parent_id: ARBEL) }
[124, 136, 137, 148].each { |id| setv(infos[id], parent_id: GAME) }
# number the list again so every map sits right under its parent, in the old order
kids = Hash.new { |hh, k| hh[k] = [] }
infos.sort_by { |id, v| [iv(v, :order), id] }.each { |id, v| kids[iv(v, :parent_id)] << id }
kids[79].delete(GAME); kids[79].unshift(GAME)   # (the folder first)
n = 0
walk = ->(p) { kids[p].each { |id| setv(infos[id], order: n += 1); walk.(id) } }
walk.(0)
File.binwrite('game/Data/MapInfos.rxdata', Marshal.dump(infos))
infos.sort_by { |_, v| iv(v, :order) }.each { |id, v| puts "#{id} #{iv(v, :name)}" if [ARBEL, GAME, 145, 146, 147, 124, 136, 137, 148].include?(id) || [ARBEL, GAME].include?(iv(v, :parent_id)) }
