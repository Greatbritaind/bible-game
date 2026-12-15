# Good Rod fishing (Dec 15): Wooper is catchable with the Good Rod at Capernaum Harbor (154) and Magdala (156).
# Magdala also gets the Old Rod list, so both rods work there. The Good Rod comes from the net mender on
# Magdala's dock (tools/rmxp/magdala_town.rb). Writes encounters.dat and encounters.txt. Re-runnable.
require_relative "stubs"
module GameData; class Encounter; end; end
D = "game/Data"; P = "game/PBS"
LISTS = {
  154 => ["Capernaum Harbor (Sea of Galilee)", { GoodRod: [[45, :POLIWAG, 20, 24], [30, :GOLDEEN, 20, 24], [25, :WOOPER, 20, 24]] }],
  156 => ["Magdala", { OldRod: [[70, :MAGIKARP, 15, 20], [30, :GOLDEEN, 15, 20]],
                       GoodRod: [[40, :WOOPER, 22, 25], [35, :POLIWAG, 22, 25], [25, :GOLDEEN, 22, 25]] }],
}
en = Marshal.load(File.binread(File.join(D, "encounters.dat")))
f = File.join(P, "encounters.txt"); s = File.read(f, encoding: "bom|utf-8")
LISTS.each do |map, (name, add)|
  key = :"#{map}_0"
  e = en[key] || Marshal.load(Marshal.dump(en[:"154_0"])).tap { |x| x.instance_variable_set(:@types, {}); x.instance_variable_set(:@step_chances, {}) }
  types = iv(e, :types).merge(add); chances = iv(e, :step_chances).merge(add.keys.to_h { |k| [k, 0] })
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
