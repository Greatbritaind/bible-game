# One Tiberias street lamp (Britain, Dec 30) for her to copy around town in the map editor. Page 1:
# unlit by day. Page 2 (switch 15 "s:PBDayNight.isNight?"): lit, flame flickering; at night the
# Lamplight plugin gives each lit lamp a warm glow. Solid at its base tile; you walk behind the top.
require_relative "stubs"
D = "game/Data"; MAP = 172; SPOT = [33, 27]
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
f = format("#{D}/Map%03d.rxdata", MAP); m = Marshal.load(File.binread(f)); evs = iv(m, :events)
abort "a street lamp is already placed" if evs.values.any? { |e| iv(e, :name).to_s.start_with?("Street lamp") }
tmpl = iv(Marshal.load(File.binread("#{D}/Map156.rxdata")), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
mk = lambda do |char, night|
  pg = dup(iv(tmpl, :pages)[0])
  set(iv(pg, :condition), switch1_valid: night, switch1_id: 15, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  set(iv(pg, :graphic), character_name: char, direction: 2, pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  set(iv(pg, :move_route), list: [iv(iv(pg, :move_route), :list).last])
  set(pg, trigger: 0, move_type: 0, move_speed: 3, move_frequency: 3, walk_anime: false, step_anime: night,
          direction_fix: true, through: false, always_on_top: false, list: [iv(pg, :list).last])
end
eid = evs.keys.max + 1
evs[eid] = set(dup(tmpl), id: eid, name: "Street lamp", x: SPOT[0], y: SPOT[1], pages: [mk.("Street lamp", false), mk.("Street lamp lit", true)])
File.binwrite(f, Marshal.dump(m)); puts "street lamp #{eid} at #{SPOT.join(',')}"
