# encoding: utf-8
# Tabor road build sheet: the shepherd, his helper and the Mareep flock at the top of Tabor Trail
# (map 134), where the trail's top gap (27..30, y 0..3) leads to Route 2. Re-runnable.
#  - Until the miracle in Nain (switch 71) the flock and the shepherd block the gap.
#  - After it, the helper (the Carrier from Nain) is back; talking to either starts the scene:
#    a TM for Shock Wave, then the flock moves (switch 78 "Flock moved").
#  - After that, the shepherd, the helper and the flock graze in the field east of the gap.
require_relative 'stubs'
require_relative 'lib'
MIRACLE, MOVED = 71, 78
m = load_map(134)
evs = iv(m, :events)
evs.delete_if { |_, e| iv(e, :name).to_s =~ /\A(Flock|Shepherd|Helper)/ }
proto_ev = evs.values.first or abort "no event to copy"   # a warp: we only borrow its shape
proto_pg = iv(proto_ev, :pages)[0]

def text(*boxes) = boxes.map { |b| cmd(101, 0, [b]) }
def page(proto, gfx: "", dir: 2, sw: nil, list: [], move: 0, speed: 3, freq: 3, step: false, through: false, trigger: 0)
  pg = deep(proto)
  setv(iv(pg, :graphic), character_name: gfx, character_hue: 0, direction: dir, pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  setv(iv(pg, :condition), switch1_valid: !sw.nil?, switch1_id: sw || 1, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  setv(pg, list: list + [cmd(0, 0, [])], move_type: move, move_speed: speed, move_frequency: freq, step_anime: step,
           walk_anime: true, direction_fix: false, through: through || gfx.empty?, always_on_top: false, trigger: trigger)
  pg
end
blank = ->(sw = nil) { page(proto_pg, sw: sw) }
add = lambda do |name, x, y, pages|
  e = deep(proto_ev)
  id = (evs.keys.max || 0) + 1
  setv(e, id: id, name: name, x: x, y: y, pages: pages)
  evs[id] = e
end

ZAP = text("Zap! Its wool is full of static.", "It won't budge.")
SCENE = text("\\bHelper: I was carrying my friend to his tomb.", "\\bNow he's walking around town!",
             "\\bShepherd: I didn't believe him at first.", "\\bBut look at him. He's still shaking.",
             "\\bYou came from Nain too?", "\\bThen you saw it. Here, take this.") +
        [cmd(355, 0, ["pbReceiveItem(:TM34)"])] +
        text("\\bCome on. Let's move these sheep.") +
        [cmd(355, 0, ["pbFadeOutIn { $game_switches[#{MOVED}] = true; $game_map.need_refresh = true }"])]

# the flock in the gap (gone once it has moved)
[[27, 2, "MAREEP"], [29, 2, "MAREEP"], [30, 2, "FLAAFFY"], [27, 3, "MAREEP"], [30, 3, "MAREEP"]].each_with_index do |(x, y, sp), i|
  add.("Flock #{i + 1} (gap)", x, y, [page(proto_pg, gfx: "Followers/#{sp}", dir: 2, list: ZAP, step: true), blank.(MOVED)])
end
# the shepherd in the gap: reachable from Route 2 (28,1) and from the trail (28,3)
add.("Shepherd (gap)", 28, 2, [
  page(proto_pg, gfx: "Trainer_SHEPHERD", list: text("\\bShepherd: My helper went home to Nain.", "\\bHis friend there is dying.",
                                                     "\\bI can't move this flock alone.", "\\bWe're stuck here until he comes back.")),
  page(proto_pg, gfx: "Trainer_SHEPHERD", sw: MIRACLE, list: SCENE),
  blank.(MOVED)])
add.("Helper (gap)", 29, 3, [blank.(), page(proto_pg, gfx: "aFarmer 2", dir: 4, sw: MIRACLE, list: SCENE), blank.(MOVED)])

# after: grazing in the field east of the gap
[[33, 6, "MAREEP"], [36, 8, "MAREEP"], [38, 5, "FLAAFFY"], [34, 10, "MAREEP"], [39, 10, "MAREEP"]].each_with_index do |(x, y, sp), i|
  add.("Flock #{i + 1} (field)", x, y, [blank.(), page(proto_pg, gfx: "Followers/#{sp}", sw: MOVED, list: text("Zap! Its wool is full of static."),
                                                        move: 1, speed: 2, freq: 2, step: true)])
end
add.("Shepherd (field)", 35, 6, [blank.(), page(proto_pg, gfx: "Trainer_SHEPHERD", sw: MOVED,
                                                  list: text("\\bShepherd: Good to have my helper back.", "\\bThe road's all yours."))])
add.("Helper (field)", 37, 11, [blank.(), page(proto_pg, gfx: "aFarmer 2", sw: MOVED, move: 1, speed: 2, freq: 1,
                                                list: text("\\bHelper: Wait till the whole town hears.", "\\bI'm telling everyone I meet!"))])
File.binwrite('game/Data/Map134.rxdata', Marshal.dump(m))
puts "Tabor Trail: #{evs.size} events"
