# Herod's guards in the palace garden (Britain, Dec 24). Two guards ("aHerod Guard", made from the Roman
# soldier by tools/sprites/herod_guard.py) march around the lower garden in step: one loop, the two always
# on opposite sides (bottom path y 26, front of the palace y 16, sides x 6 and x 22). If either one sees
# the player (straight ahead, 4 tiles, like a trainer), the guard shows "!", says Halt, the screen fades
# and the player is put back out past the palace road guards (so they have to sneak round through the grass again).
# Also: the Girl's line about the palace pond (it's a puddle you can walk over).
# Usage: ruby tools/rmxp/herod_guards.rb      (re-runnable; keeps event ids)
require_relative "stubs"
D = "game/Data"; MAP = 172
RANGE = 4; OUT = [29, 36, 6]       # out past the palace road guards, facing the town (was the bottom of the garden stairs)
BLACK = 1.5                        # seconds the screen stays black
GUARDS = [["Herod Guard 1|march", 14, 26, :right, [[:right, 8], [:up, 10], [:left, 16], [:down, 10], [:right, 8]]],
          ["Herod Guard 2|march", 14, 16, :left,  [[:left, 8], [:down, 10], [:right, 16], [:up, 10], [:left, 8]]]]
WATCH = ["Herod Guard watch", 3, 3]

def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
$tmpl = iv(load_map(156), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
$cmd0 = iv(iv($tmpl, :pages)[0], :list)[0]
$mv0 = iv(iv(iv($tmpl, :pages)[0], :move_route), :list).last
def cmd(code, ind, prm) = set(dup($cmd0), code: code, indent: ind, parameters: prm)
def talk(name, *l) = l.each_with_index.map { |t, n| cmd(101, 0, [n == 0 ? "\\b#{name}: #{t}" : "\\b#{t}"]) }
MV = { down: 1, left: 2, right: 3, up: 4 }; DIRS = { down: 2, left: 4, right: 6, up: 8 }
def mv(code) = set(dup($mv0), code: code, parameters: [])
def page(list, char: "", dir: :down, trigger: 0, self_a: false)
  pg = dup(iv($tmpl, :pages)[0])
  set(iv(pg, :condition), switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: self_a, self_switch_ch: "A")
  set(iv(pg, :graphic), character_name: char, character_hue: 0, direction: DIRS[dir], pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  set(iv(pg, :move_route), repeat: true, skippable: false, list: [dup($mv0)])
  set(pg, move_type: 0, move_speed: 3, move_frequency: 3, walk_anime: true, step_anime: false, direction_fix: false,
          through: false, always_on_top: false, trigger: trigger, list: list + [cmd(0, 0, [])])
end

m = load_map(MAP); evs = iv(m, :events)
names = GUARDS.map(&:first) + [WATCH[0]]
old = evs.select { |_, e| names.include?(iv(e, :name)) }.to_h { |id, e| [iv(e, :name), id] }
evs.delete_if { |_, e| names.include?(iv(e, :name)) }
newid = ->(n) { old[n] || ((evs.keys + old.values).max || 0) + 1 }
add = ->(n, x, y, pages) { id = newid.(n); evs[id] = set(dup($tmpl), id: id, name: n, x: x, y: y, pages: pages); id }

ids = GUARDS.map do |name, x, y, dir, steps|
  pg = page([], char: "aHerod Guard", dir: dir)
  moves = steps.flat_map { |k, n| [mv(MV[k])] * n } + [dup($mv0)]
  set(iv(pg, :move_route), repeat: true, skippable: false, list: moves)
  # marching: always moving, no pauses, walk through anything so the two never fall out of step
  set(pg, move_type: 3, move_speed: 3, move_frequency: 6, through: true)
  add.(name, x, y, [pg])
end

sees = "[#{ids.join(',')}].map { |i| $game_map.events[i] }.compact.find { |e| pbEventCanReachPlayer?(e, $game_player, #{RANGE}) }"
watch = [cmd(111, 0, [12, "!!(#{sees})"]), cmd(123, 1, ["A", 0]), cmd(0, 1, []), cmd(412, 0, [])]
# both guards stop together while it plays out (and start again together, so they stay in step)
both = "[#{ids.join(',')}].each { |i| (e = $game_map.events[i]) && e.instance_variable_set(:@locked, %s) }"
caught = [cmd(355, 0, ["g = #{sees}"]), cmd(655, 0, [both % "true"]), cmd(655, 0, ["g&.turn_toward_player"]),
          cmd(655, 0, ["pbExclaim(g) if g"]), cmd(655, 0, ["pbSEPlay(\"GUI sel buzzer\") rescue nil"]),
          cmd(106, 0, [20]),
          *talk("Herod's guard", "Halt! This is King Herod's garden.", "No visitors allowed. Out you go!"),
          # fade to black, move the player while it's dark, stay black a moment, then fade back in
          cmd(355, 0, ["pbFadeOutIn {"]),
          cmd(655, 0, ["  t = $game_temp; t.player_new_map_id = #{MAP}; t.player_new_x = #{OUT[0]}; t.player_new_y = #{OUT[1]}; t.player_new_direction = #{OUT[2]}"]),
          cmd(655, 0, ["  $scene.transfer_player if $scene.is_a?(Scene_Map)"]),
          cmd(655, 0, ["  pbWait(#{BLACK})"]),
          cmd(655, 0, ["}"]),
          cmd(355, 0, [both % "false"]),
          cmd(123, 0, ["A", 1])]
add.(WATCH[0], WATCH[1], WATCH[2], [page(watch, trigger: 4), page(caught, trigger: 3, self_a: true)])

# the Girl: a puddle, not a pond
evs.each_value do |e|
  next unless iv(e, :name) == "Townsperson Girl"
  iv(e, :pages).each { |pg| iv(pg, :list).each { |c| pr = iv(c, :parameters)
    pr[0] = pr[0].sub("The palace has a pond with real fish!", "The palace garden has a big puddle.").sub("But the guards won't let me look.", "But the guards won't let me splash in it!") if iv(c, :code) == 101 } }
end
File.binwrite(mapfile(MAP), Marshal.dump(m))
f = "tools/rmxp/tiberias_town.rb"; s = File.read(f)
File.write(f, s.sub('"The palace has a pond with real fish!", "But the guards won\'t let me look."', '"The palace garden has a big puddle.", "But the guards won\'t let me splash in it!"'))
sf = File.join(D, "System.rxdata"); sys = Marshal.load(File.binread(sf)); set(sys, magic_number: iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "Herod's guards: events #{ids.inspect}, watch #{newid.(WATCH[0])}"
