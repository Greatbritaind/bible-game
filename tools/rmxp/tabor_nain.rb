# encoding: utf-8
# Tabor road build sheet, the Nain part (map 126). Re-runnable.
#  - The Carrier (west entrance, after the miracle) adds that he's going back to the flock.
#  - Mr. Dawson ("until Tabor road") at the north exit becomes two mourners who stand in the way
#    until the miracle (switch 71); then they're gone and the road north to Tabor Trail is open.
require_relative 'stubs'
require_relative 'lib'
MIRACLE = 71
m = load_map(126)
evs = iv(m, :events)

carrier = evs[155] or abort "no Carrier"
list = iv(iv(carrier, :pages)[1], :list)
list.reject! { |c| iv(c, :parameters).to_s =~ /back to the flock|shepherd hears this/ }
list.insert(list.size - 1, cmd(101, 0, ["\\bI should get back to the flock."]), cmd(101, 0, ["\\bWait till the shepherd hears this!"]))
puts "Carrier: flock lines"

dawson = evs.values.find { |e| iv(e, :name).to_s.start_with?("Mr. Dawson") }
spots = [[17, 2, "aWoman 1"], [18, 2, "aWoman 2"]]
old = evs.values.select { |e| iv(e, :name).to_s.start_with?("Exit mourner") }
base = dawson || old.first or abort "no Mr. Dawson or mourners to start from"
proto = base
evs.delete(iv(dawson, :id)) if dawson
old.each { |e| evs.delete(iv(e, :id)) }
spots.each_with_index do |(x, y, gfx), i|
  e = deep(proto)
  id = dawson && i == 0 ? iv(dawson, :id) : (evs.keys.max + 1)
  setv(e, id: id, name: "Exit mourner #{i + 1}", x: x, y: y)
  p0 = deep(iv(proto, :pages)[0])
  setv(iv(p0, :graphic), character_name: gfx, character_hue: 0, direction: 2, pattern: 0, tile_id: 0)
  setv(p0, trigger: 0, move_type: 0, through: false, always_on_top: false, step_anime: false, walk_anime: true, direction_fix: false)
  setv(p0, list: [cmd(101, 0, ["\\rWoman: We're waiting to walk with her."]), cmd(101, 0, ["\\rPlease, not now."]), cmd(0, 0, [])])
  setv(iv(p0, :condition), switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  p1 = deep(p0)   # after the miracle: gone
  setv(iv(p1, :graphic), character_name: "")
  setv(p1, list: [cmd(0, 0, [])], through: true)
  setv(iv(p1, :condition), switch1_valid: true, switch1_id: MIRACLE)
  setv(e, pages: [p0, p1])
  evs[id] = e
  puts "#{iv(e, :name)} at #{x},#{y} (event #{id})"
end
File.binwrite('game/Data/Map126.rxdata', Marshal.dump(m))
