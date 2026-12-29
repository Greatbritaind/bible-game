# Four lit braziers on the Tiberias battlefield (map 187), Britain's brazier drawing with the fire taken out
# and a 4-frame flame (tools/sprites/brazier/build.py → Graphics/Characters/Brazier.png). Solid, flicker
# in place. Britain will move them in the editor; re-running only adds any that are missing.
require_relative "stubs"
D = "game/Data"; MAP = 187
SPOTS = [[4, 6], [15, 6], [4, 10], [15, 10]]
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
f = format("#{D}/Map%03d.rxdata", MAP); m = Marshal.load(File.binread(f)); evs = iv(m, :events)
tmpl = iv(Marshal.load(File.binread("#{D}/Map156.rxdata")), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
have = evs.values.count { |e| iv(e, :name).to_s.start_with?("Brazier") }
SPOTS.drop(have).each_with_index do |(x, y), i|
  id = (evs.keys.max || 0) + 1
  e = set(dup(tmpl), id: id, name: "Brazier #{have + i + 1}", x: x, y: y)
  pg = dup(iv(tmpl, :pages)[0])
  set(iv(pg, :condition), switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  set(iv(pg, :graphic), character_name: "Brazier", character_hue: 0, direction: 2, pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  set(iv(pg, :move_route), list: [iv(iv(pg, :move_route), :list).last])
  set(pg, move_type: 0, move_speed: 3, move_frequency: 3, walk_anime: false, step_anime: true, direction_fix: true,
          through: false, always_on_top: false, trigger: 0, list: [iv(pg, :list).last])
  set(e, pages: [pg]); evs[id] = e
end
File.binwrite(f, Marshal.dump(m)); puts "braziers on #{MAP}: #{evs.values.count { |e| iv(e, :name).to_s.start_with?('Brazier') }}"
