# encoding: utf-8
# Tabor Trail (map 134): the stairs up to the summit (9,24..26) aren't built yet. They're cliff for
# now, with two stonecutters at the bottom who say to come back later. Re-runnable.
#   ruby tools/rmxp/tabor_stairs.rb          cliff + stonecutters
#   ruby tools/rmxp/tabor_stairs.rb built    the stairs are back (the stonecutters leave, switch 83)
require_relative "stubs.rb"
require_relative "lib.rb"
MAP = 134
BUILT = 83   # "Tabor stairs built": the stonecutters are gone (and the stairs should be there)
# [x, y, [layer0, layer1, layer2]] as the stairs were, and as cliff
STAIRS = [[9, 24, [1172, 1178, 5547]], [9, 25, [1172, 5551, 5551]], [9, 26, [1172, 5551, 1170]]]
CLIFF = [1172, 1178, 0]   # the cliff edge the rest of that column uses
built = ARGV[0] == "built"
f = format("game/Data/Map%03d.rxdata", MAP)
m = Marshal.load(File.binread(f))
w, h = iv(m, :width), iv(m, :height)
t = iv(m, :data)
d = iv(t, :d)
head, cells = d.byteslice(0, 20), d.byteslice(20..).unpack("s<*")
STAIRS.each { |x, y, orig| (built ? orig : CLIFF).each_with_index { |id, z| cells[x + y * w + z * w * h] = id } }
t.instance_variable_set(:@d, head + cells.pack("s<*"))

evs = iv(m, :events)
evs.delete_if { |_, e| iv(e, :name).start_with?("Stonecutter") }
unless built
  src = evs.values.find { |e| iv(e, :name) == "Summit lookout" } or abort "no Summit lookout to copy"
  say = ->(*boxes) { boxes.map { |b| cmd(101, 0, [b]) } + [cmd(0, 0, [])] }
  [["Stonecutter", 10, 25, 4, "NPC Stonecutter",
    say.("\\bStonecutter: Hold on! These stairs aren't built yet.", "\\bWe're cutting new steps into the rock.", "\\bCome back later when they're done.")],
   ["Stonecutter (woman)", 11, 24, 2, "NPC Stonecutter Woman",
    say.("\\rStonecutter: Careful! The rock up there is loose.", "\\rThese steps will take us a while.")]].each do |name, x, y, dir, gfx, list|
    e = deep(src)
    id = evs.keys.max + 1
    pg = iv(e, :pages)[0]
    setv(iv(pg, :graphic), character_name: gfx, direction: dir, pattern: 0)
    setv(pg, list: list, trigger: 0)
    gone = deep(pg)
    setv(iv(gone, :graphic), character_name: "")
    setv(gone, list: [cmd(0, 0, [])])
    setv(iv(gone, :condition), switch1_valid: true, switch1_id: BUILT)
    setv(e, id: id, name: name, x: x, y: y, pages: [pg, gone])
    evs[id] = e
  end
end
File.binwrite(f, Marshal.dump(m))

sf = "game/Data/System.rxdata"
s = Marshal.load(File.binread(sf))
iv(s, :switches)[BUILT] = "Tabor stairs built"
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(s))
puts built ? "Tabor stairs built" : "Tabor stairs: cliff, stonecutters at (10,25) and (11,24)"
