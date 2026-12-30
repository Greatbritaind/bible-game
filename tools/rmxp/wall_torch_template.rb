# One wall torch (Britain, Dec 30) beside a Nazareth house door, for her to copy onto buildings in the
# poorer towns. Page 1: unlit by day. Page 2 (switch 15 "s:PBDayNight.isNight?"): lit, flame
# flickering, with a warm glow from the Lamplight plugin. "Through", so it never blocks anyone.
require_relative "stubs"
D = "game/Data"; MAP = 112; SPOT = [12, 19]
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
f = format("#{D}/Map%03d.rxdata", MAP); m = Marshal.load(File.binread(f)); evs = iv(m, :events)
abort "a wall torch is already placed" if evs.values.any? { |e| iv(e, :name).to_s.start_with?("Wall torch") }
tmpl = iv(Marshal.load(File.binread("#{D}/Map156.rxdata")), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
mk = lambda do |char, night|
  pg = dup(iv(tmpl, :pages)[0])
  set(iv(pg, :condition), switch1_valid: night, switch1_id: 15, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  set(iv(pg, :graphic), character_name: char, direction: 2, pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  set(iv(pg, :move_route), list: [iv(iv(pg, :move_route), :list).last])
  set(pg, trigger: 0, move_type: 0, move_speed: 3, move_frequency: 3, walk_anime: false, step_anime: night,
          direction_fix: true, through: true, always_on_top: false, list: [iv(pg, :list).last])
end
eid = evs.keys.max + 1
evs[eid] = set(dup(tmpl), id: eid, name: "Wall torch", x: SPOT[0], y: SPOT[1], pages: [mk.("Wall torch", false), mk.("Wall torch lit", true)])
File.binwrite(f, Marshal.dump(m)); puts "wall torch #{eid} at Nazareth #{SPOT.join(',')}"
