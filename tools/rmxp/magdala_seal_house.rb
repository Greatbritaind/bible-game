# Magdala Seal House (map 159, Asa the Salt Master, Poison): Britain's three brine rooms, laid out
# like HeartGold's Mahogany Gym. For now, stand-ins where the trainers go (from her picture), until
# the story chat writes their names, teams and lines. Room 1 (left) has none, like the picture.
# Re-runnable: replaces the events it made.
require_relative "stubs"
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) }
D = "game/Data"; MAP = 159
SPOTS = [  # [name, x, y, sprite, facing]   2 down, 4 left, 6 right, 8 up
  ["Room 2 left (woman)", 28, 16, "aWoman 2", 6],
  ["Room 2 right (man)", 36, 16, "aJudean Trainer 1", 4],
  ["Room 3 upper left (woman)", 51, 14, "aMarket Vendor1", 6],
  ["Room 3 lower left (man)", 51, 18, "Man 6", 6],
  ["Room 3 right (man)", 58, 16, "aFisherman2", 4],
  ["Asa the Salt Master", 56, 8, "aOld Man 1", 2],
]
npc = iv(Marshal.load(File.binread(File.join(D, "Map043.rxdata"))), :events)[6]
cmd0 = iv(iv(npc, :pages)[0], :list)[0]
mk = ->(code, prm) { c = Marshal.load(Marshal.dump(cmd0)); set(c, code: code, indent: 0, parameters: prm); c }
mf = File.join(D, format("Map%03d.rxdata", MAP)); m = Marshal.load(File.binread(mf)); evs = iv(m, :events)
evs.delete_if { |_, e| iv(e, :name).to_s.start_with?("Stand-in:") }
SPOTS.each do |name, x, y, sprite, dir|
  e = Marshal.load(Marshal.dump(npc)); id = (evs.keys.max || 0) + 1
  pg = iv(e, :pages)[0]
  set(iv(pg, :graphic), character_name: sprite, direction: dir, pattern: 0)
  line = name.start_with?("Asa") ? "Asa: My trainers and I aren't ready yet. Come back soon!" : "(A Seal House trainer. Coming soon!)"
  set(pg, move_type: 0, trigger: 0, direction_fix: false, list: [mk.(101, [line]), mk.(0, [])])
  set(e, id: id, name: "Stand-in: #{name}", x: x, y: y); evs[id] = e
end
File.binwrite(mf, Marshal.dump(m))
puts "#{SPOTS.size} stand-ins placed"
