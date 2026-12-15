# Good Rod fishing (Dec 15): Wooper is catchable with the Good Rod at Capernaum Harbor (154) and Magdala (156).
# Route 6 (155) gets surfing, Old Rod and Good Rod lists (Barboach, a catfish: no scales, so the Law says
# throw it back, Leviticus 11:9-12), plus a fisherman on the shore who says so.
# Magdala also gets the Old Rod list, so both rods work there. The Good Rod comes from the net mender on
# Magdala's dock (tools/rmxp/magdala_town.rb). Writes encounters.dat and encounters.txt. Re-runnable.
require_relative "stubs"
module GameData; class Encounter; end; end
D = "game/Data"; P = "game/PBS"
LISTS = {
  86 => ["Cana", { OldRod: [[60, :MAGIKARP, 15, 20], [40, :POLIWAG, 15, 20]],
                   GoodRod: [[45, :POLIWAG, 18, 22], [30, :LOTAD, 18, 22], [25, :SURSKIT, 18, 22]] }],   # the town pool
  154 => ["Capernaum Harbor (Sea of Galilee)", { GoodRod: [[45, :POLIWAG, 20, 24], [30, :GOLDEEN, 20, 24], [25, :WOOPER, 20, 24]] }],
  155 => ["Route 6", { Water: [[40, :MAGIKARP, 22, 26], [25, :PSYDUCK, 23, 26], [20, :POLIWAG, 23, 26], [15, :WINGULL, 24, 26]],
                       OldRod: [[70, :MAGIKARP, 15, 20], [30, :GOLDEEN, 15, 20]],
                       GoodRod: [[40, :BARBOACH, 24, 27], [25, :POLIWAG, 24, 27], [20, :WOOPER, 24, 27], [15, :GOLDEEN, 24, 27]] }],
  156 => ["Magdala", { OldRod: [[70, :MAGIKARP, 15, 20], [30, :GOLDEEN, 15, 20]],
                       GoodRod: [[40, :WOOPER, 22, 25], [35, :POLIWAG, 22, 25], [25, :GOLDEEN, 22, 25]] }],
}
en = Marshal.load(File.binread(File.join(D, "encounters.dat")))
f = File.join(P, "encounters.txt"); s = File.read(f, encoding: "bom|utf-8")
LISTS.each do |map, (name, add)|
  key = :"#{map}_0"
  e = en[key] || Marshal.load(Marshal.dump(en[:"154_0"])).tap { |x| x.instance_variable_set(:@types, {}); x.instance_variable_set(:@step_chances, {}) }
  types = iv(e, :types).merge(add); chances = iv(e, :step_chances).merge(add.keys.to_h { |k| [k, k == :Water ? 2 : 0] })
  { id: key, map: map, version: 0, types: types, step_chances: chances }.each { |k, v| e.instance_variable_set(:"@#{k}", v) }
  en[key] = e
  block = format("[%03d] # %s\n", map, name) + types.map { |t, list|
    (chances[t].to_i > 0 ? "#{t},#{chances[t]}\n" : "#{t}\n") + list.map { |w, sp, a, b| "    #{w},#{sp},#{a},#{b}\n" }.join }.join
  re = /^\[#{format('%03d', map)}\][^\n]*\n(?:(?!\[|#-).*\n?)*/
  s = s =~ re ? s.sub(re) { block } : s.rstrip + "\n#-------------------------------\n" + block
end
File.binwrite(File.join(D, "encounters.dat"), Marshal.dump(en))
File.write(f, "﻿" + s)
LISTS.each { |m, (n, _)| puts "#{m} #{n}: #{iv(en[:"#{m}_0"], :types).keys.join(', ')}" }

# ---- the Route 6 fisherman, on the sand by the water below the cove
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
mf = File.join(D, "Map155.rxdata"); m = Marshal.load(File.binread(mf)); evs = iv(m, :events)
evs.delete_if { |_, e| iv(e, :name) == "Fisherman (Barboach)" }
tmpl = evs.values.find { |e| iv(e, :name) == "Cove: field" }
e = Marshal.load(Marshal.dump(tmpl)); id = evs.keys.max + 1
pg = iv(e, :pages)[0]; c0 = iv(pg, :list)[0]
say = ->(t) { set(Marshal.load(Marshal.dump(c0)), code: 101, indent: 0, parameters: [t]) }
fin = set(Marshal.load(Marshal.dump(c0)), code: 0, indent: 0, parameters: [])
set(iv(pg, :graphic), character_name: "Trainer_FISHERMAN", direction: 6)
set(pg, move_type: 0, list: ["\\bFisherman: Barboach? Throw it back.", "\\bNo scales!",
                              "\\bThe Law says we only eat fish", "\\bwith fins and scales."].map(&say) + [fin])
set(e, id: id, name: "Fisherman (Barboach)", x: 30, y: 25, pages: [pg]); evs[id] = e
File.binwrite(mf, Marshal.dump(m))
sy = Marshal.load(File.binread(File.join(D, "System.rxdata"))); sy.instance_variable_set(:@magic_number, iv(sy, :magic_number) + 1)
File.binwrite(File.join(D, "System.rxdata"), Marshal.dump(sy))
