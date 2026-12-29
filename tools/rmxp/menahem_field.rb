# Menahem (Britain, Dec 29): sprite 29 (Em Old Man 3) becomes his alone, as "NPC Menahem". The two people who
# wore it get other old-man sprites. He stands on the Stadium Field (map 187) for Britain to move; his battle
# comes later. Re-runnable.
require_relative "stubs"
D = "game/Data"
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
def u(s) = s.to_s.dup.force_encoding("UTF-8")
{ 170 => "Em Old Man 2", 182 => "Em Old Man 1" }.each do |mid, new|
  m = load_map(mid)
  iv(m, :events).each_value { |e| iv(e, :pages).each { |pg| g = iv(pg, :graphic); g.instance_variable_set(:@character_name, new) if u(iv(g, :character_name)) == "Em Old Man 3" } }
  File.binwrite(mapfile(mid), Marshal.dump(m))
end
tmpl = iv(load_map(156), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
c0 = iv(iv(tmpl, :pages)[0], :list)[0]
cmd = ->(code, prm) { set(dup(c0), code: code, indent: 0, parameters: prm) }
lines = ["\\bMenahem: So you're the one who took\nthe runner's place!", "\\bI am Menahem. I run the king's palace.", "\\bThe king loves a good show.\nLet's give him one!"]
list = lines.flat_map { |b| l1, l2 = b.split("\n", 2); [cmd.(101, [l1])] + (l2 ? [cmd.(401, [l2])] : []) } + [cmd.(0, [])]
pg = dup(iv(tmpl, :pages)[0])
set(iv(pg, :condition), switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: false)
set(iv(pg, :graphic), character_name: "NPC Menahem", character_hue: 0, direction: 2, pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
set(pg, move_type: 0, trigger: 0, through: false, direction_fix: false, step_anime: false, list: list)
f = load_map(187); evs = iv(f, :events); evs.delete_if { |_, e| u(iv(e, :name)) == "Master Menahem" }
id = (evs.keys.max || 0) + 1; evs[id] = set(dup(tmpl), id: id, name: "Master Menahem", x: 9, y: 6, pages: [pg])
File.binwrite(mapfile(187), Marshal.dump(f))
puts "Menahem on the field at (9,6)"
