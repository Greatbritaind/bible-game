# The Farmer's Field on Route 6 (map 155), from the story chat's build sheet (Dec 14): Mark 4:3-8.
# Four patches left of the sand path, top to bottom: rocky, path (sandy), good soil, thorns.
# A farmer asks which will grow a crop; wrong picks show what happens, no penalty; the right one
# earns a Miracle Seed. Switches 87 "Field quest started", 88 "Field answered". Safe to run again.
require_relative "stubs"
def setv(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) }
G = ARGV[0] || "game"; D = File.join(G, "Data"); MAP = 155; STARTED = 87; ANSWERED = 88
DX = 20   # Britain moved everything on Route 6 20 tiles right (Dec 15); the x values below are from before
ld = ->(n) { Marshal.load(File.binread(File.join(D, format("Map%03d.rxdata", n)))) }
npc = iv(ld.(43), :events)[6]                                     # a plain one-page person
cmd0 = iv(iv(npc, :pages)[0], :list)[0]
mk = ->(code, ind, prm) { c = Marshal.load(Marshal.dump(cmd0)); setv(c, code: code, indent: ind, parameters: prm); c }
# boxes: [["line", ...]] each inner array = one box (1-2 lines); c = "b"/"r"/nil (narrator)
say = ->(c, name, boxes, ind = 0) { boxes.each_with_index.flat_map { |lines, i|
  pre = c ? "\\#{c}" : ""; pre += "#{name}: " if name && i == 0
  [mk.(101, ind, [pre + lines[0]])] + lines[1..].map { |l| mk.(401, ind, [l]) } } }
page = ->(tpl, list, cond = {}, trig: 0, prio: 1, sprite: "", dir: 2) {
  pg = Marshal.load(Marshal.dump(iv(tpl, :pages)[0]))
  setv(iv(pg, :condition), switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  setv(iv(pg, :condition), cond)
  setv(iv(pg, :graphic), character_name: sprite, direction: dir, pattern: 0, tile_id: 0)
  setv(pg, list: list + [mk.(0, 0, [])], move_type: 0, trigger: trig, direction_fix: sprite == "Blank", walk_anime: true, step_anime: false, through: false, always_on_top: false)
  pg.instance_variable_set(:@priority_type, prio) if pg.instance_variable_defined?(:@priority_type)
  pg }
started = { switch1_valid: true, switch1_id: STARTED }
answered = { switch1_valid: true, switch1_id: ANSWERED }

mf = File.join(D, format("Map%03d.rxdata", MAP)); m = Marshal.load(File.binread(mf)); evs = iv(m, :events)
old_farmer = evs.find { |_, e| iv(e, :name) == "Farmer" }&.first   # keep his id: the side quest checks it
evs.delete_if { |_, e| iv(e, :name).to_s =~ /\A(Farmer|Patch: )/ }
add = ->(name, x, y, pages) { e = Marshal.load(Marshal.dump(npc)); id = name == "Farmer" && old_farmer ? old_farmer : (evs.keys.max || 0) + 1
  setv(e, id: id, name: name, x: x + DX, y: y, pages: pages); evs[id] = e; e }

# ---- the farmer, on the grass right of the patches, facing them
f = say.("b", "Farmer", [["Same seed. Same farmer."], ["Four kinds of ground."], ["Only one of them will grow a crop."], ["Can you find it?"],
                         ["Go look at each one."], ["Pick the ground you think is best."]]) + [mk.(121, 0, [STARTED, STARTED, 0])]
farmer = add.("Farmer", 5, 36, [])
fid = iv(farmer, :id)
setv(farmer, pages: [
  page.(npc, f, sprite: "aFarmer 2", dir: 4),
  page.(npc, say.("b", "Farmer", [["Which ground will grow a crop?"], ["Go look at each one."]]), started, sprite: "aFarmer 2", dir: 4),
  page.(npc, say.("b", "Farmer", [["The good soil! You found it."], ["The teacher says good soil is a person"], ["who hears God's word and holds on to it."],
                                  ["Here. Seed from my best harvest!"]]) +
             [mk.(355, 0, ["pbReceiveItem(:MIRACLESEED)"]), mk.(123, 0, ["A", 0])], answered, sprite: "aFarmer 2", dir: 4),
  page.(npc, say.("b", "Farmer", [["Thirty, sixty, a hundred times"], ["what I planted. That's good soil!"]]),
        { self_switch_valid: true, self_switch_ch: "A" }, sprite: "aFarmer 2", dir: 4)])

# ---- the patches: one event on every tile, Action Button. They use the see-through "Blank" graphic
# so they are solid (RPG Maker lets you walk through an event with no graphic).
PATCHES = [
  ["rocky", 31, "This ground is full of rocks.", [["The plants spring up fast..."], ["but they have no roots. They dry up in the sun."]], false],
  ["path", 34, "This ground is hard, like a path.", [["Birds swoop down"], ["and eat the seeds before they can grow."]], false],
  ["good", 37, "This ground is dark and soft.", [["The seeds grow tall and full of grain!"]], true],
  ["thorns", 40, "This ground is full of thorns.", [["The plants come up..."], ["but the thorns grow too, and choke them out."]], false],
]
PATCHES.each do |name, y0, desc, result, good|
  yes = say.(nil, nil, result, 1) +
        (good ? say.(nil, nil, [["That's the one. Go tell the farmer."]], 1) + [mk.(121, 1, [ANSWERED, ANSWERED, 0])]
              : say.(nil, nil, [["Not this one. Try another."]], 1))
  ask = say.(nil, nil, [[desc], ["Choose it?"]]) +
        [mk.(102, 0, [["Yes", "No"], 2]), mk.(402, 0, [0, "Yes"])] + yes + [mk.(0, 1, []), mk.(402, 0, [1, "No"]), mk.(0, 1, []), mk.(404, 0, [])]
  look = say.(nil, nil, [[desc]])
  2.times { |dy| 3.times { |dx|
    add.("Patch: #{name}", 1 + dx, y0 + dy, [page.(npc, look, sprite: "Blank"), page.(npc, ask, started, sprite: "Blank"), page.(npc, look, answered, sprite: "Blank")]) } }
end
File.binwrite(mf, Marshal.dump(m))

sys = File.join(D, "System.rxdata"); s = Marshal.load(File.binread(sys))
sw = iv(s, :switches); sw[STARTED] = "Field quest started"; sw[ANSWERED] = "Field answered"
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1); File.binwrite(sys, Marshal.dump(s))
puts "farmer event #{fid}; #{evs.count { |_, e| iv(e, :name).to_s.start_with?('Patch: ') }} patch events"
