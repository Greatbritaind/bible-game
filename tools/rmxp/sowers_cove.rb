# The Sower's Cove on Route 6 (map 155), from the story chat's build sheet (Dec 14): Mark 4:1-32.
# A teacher speaks from a boat in the cove; a crowd on three beaches listens. The teacher is only seen
# from behind, facing the crowd (Britain, Dec 14); "aJudean Trainer 1" stands in until she draws him. The scene plays once (switch 89),
# the first time the player comes into the cove by land or water. Safe to run again.
require_relative "stubs"
def setv(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) }
G = ARGV[0] || "game"; D = File.join(G, "Data"); MAP = 155; SEEN = 89
DX = 20   # Britain moved everything on Route 6 20 tiles right (Dec 15); the x values below are from before
npc = iv(Marshal.load(File.binread(File.join(D, "Map043.rxdata"))), :events)[6]
cmd0 = iv(iv(npc, :pages)[0], :list)[0]
mk = ->(code, ind, prm) { c = Marshal.load(Marshal.dump(cmd0)); setv(c, code: code, indent: ind, parameters: prm); c }
# a line like "\\rWoman: one ▸ two ▸ three" (▸ = new box); the colour code goes on every box
say = ->(text, ind = 0) {
  col = text[/\A\\[br]/] || ""; boxes = text.sub(/\A\\[br]/, "").split(" ▸ ")
  boxes.map { |b| mk.(101, ind, [col + b]) } }
page = ->(list, cond: {}, trig: 0, sprite: "", dir: 2, fix: true) {
  pg = Marshal.load(Marshal.dump(iv(npc, :pages)[0]))
  setv(iv(pg, :condition), switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  setv(iv(pg, :condition), cond)
  setv(iv(pg, :graphic), character_name: sprite, direction: dir, pattern: 0, tile_id: 0)
  setv(pg, list: list + [mk.(0, 0, [])], move_type: 0, trigger: trig, direction_fix: fix, walk_anime: true, step_anime: false, through: false, always_on_top: false)
  pg }
mf = File.join(D, format("Map%03d.rxdata", MAP)); m = Marshal.load(File.binread(mf)); evs = iv(m, :events)
evs.delete_if { |_, e| iv(e, :name).to_s.start_with?("Cove:") }
add = ->(name, x, y, pages) { e = Marshal.load(Marshal.dump(npc)); id = (evs.keys.max || 0) + 1
  setv(e, id: id, name: "Cove: #{name}", x: x + DX, y: y, pages: pages); evs[id] = e; e }

# ---- the scene: plays once, the first time the player is in the cove (by land or by water).
# A background check notices the player (switch 90 on); the scene itself then runs as an autorun
# cutscene, so the camera can glide over to the boat (pbCameraTo/pbCameraBack, in Cutscene Fixes).
PLAYING = 90
inside = "!$game_switches[#{SEEN}] && !$game_switches[#{PLAYING}] && $game_player.x.between?(#{DX}, #{24 + DX}) && $game_player.y.between?(9, 27)"
detect = [mk.(111, 0, [12, inside]), mk.(121, 1, [PLAYING, PLAYING, 0]), mk.(0, 1, []), mk.(412, 0, [])]
scene = [mk.(355, 0, ["pbCameraTo(#{14 + DX}, 15)"]), mk.(106, 0, [10])] +
  say.("A teacher sits in a boat, ▸ speaking to the crowd on the shore.") +
  say.("His voice carries across the water.") +
  say.("\"Listen! A farmer went out ▸ to plant some seed.\"") +
  [mk.(355, 0, ["pbCameraBack"]), mk.(121, 0, [SEEN, SEEN, 0]), mk.(121, 0, [PLAYING, PLAYING, 1])]
add.("scene", 0, 0, [page.(detect, trig: 4), page.(scene, cond: { switch1_valid: true, switch1_id: PLAYING }, trig: 3),
                     page.([], cond: { switch1_valid: true, switch1_id: SEEN })])

# ---- the teacher, in the boat, his back to the player (facing up, toward the top-beach crowd)
TEACHER = "aJudean Trainer 1"   # stand-in sprite until Britain makes his
add.("teacher", 14, 15, [page.(say.("Better not interrupt the teacher. ▸ Everyone is listening."), sprite: TEACHER, dir: 8)])

# ---- named listeners: [name, x, y, sprite, facing, line]   (2 down, 4 left, 6 right, 8 up)
NAMED = [
  # top beach, facing down (the boat)
  ["lamp", 12, 12, "NPC 08", 2, "\\rGirl: He said you don't hide a lamp under a bowl! ▸ You put it up high, so everyone can see."],
  ["seed", 14, 12, "aWoman 1", 2, "\\rWoman: He told a story about a farmer ▸ who scattered seed. ▸ Some fell on rocks. Some fell in thorns. ▸ Some fell on good soil and grew!"],
  ["ears", 15, 12, "Man 6", 2, "\\bMan: Then he said, \"Whoever has ears, ▸ let them hear!\" ▸ I have ears. I'm still figuring out what he meant."],
  ["Anna", 17, 11, "NPC 23", 2, "\\rAnna: I told Jonah I wanted to hear this teacher again. ▸ So here we are!"],
  ["Jonah", 18, 11, "NPC 07", 2, "\\bJonah: He talks about seeds and soil. ▸ He sounds like a farmer! ▸ No talk of swords. Just seeds."],
  # left beach, facing right
  ["mother", 8, 17, "Women 4", 6, "\\rMother: Shh! I can finally hear him. ▸ The baby's asleep. Please don't wake her."],
  ["growing", 8, 18, "aOld Man 1", 6, "\\bOld farmer: He said a seed grows ▸ while the farmer sleeps. ▸ The farmer doesn't even know how! ▸ Fifty years I've farmed. He's right."],
  ["mustard", 8, 20, "aWoman 2", 6, "\\rWoman: The mustard seed is the smallest seed. ▸ But it grows so big that birds nest in it. ▸ He said God's kingdom is like that."],
  ["boy", 9, 22, "NPC 05", 6, "\\bBoy: I was going to be a fisherman. ▸ Now I want to be a farmer."],
  # right peninsula, facing left
  ["Rabbi", 18, 15, "aNPC Pharisee3", 4, "\\bRabbi: He teaches with stories. ▸ The prophets did that too. ▸ Nathan told King David a story about a lamb. ▸ It changed the king's heart."],
  ["fisherman", 19, 16, "aFisherman2", 4, "\\bFisherman: I only came to mend my nets. ▸ That was two hours ago."],
  ["sleeper", 21, 15, "Man 2 lying", 2, "This man is fast asleep. ▸ He must have come a long way."],
]
NAMED.each { |n, x, y, spr, dir, line| add.(n, x, y, [page.(say.(line), sprite: spr, dir: dir)]) }
# the man by the path south points to the Farmer's Field (not part of the crowd, so he turns to talk)
add.("field", 11, 26, [page.(say.("\\bMan: There's a farmer's field just down the shore. ▸ Rocks, thorns, good soil. Just like the story!"), sprite: "Man 2", dir: 2, fix: false)])

# ---- crowd extras: each kind has two lines, swapped so neighbours say different things
LINES = {
  man: ["\\bMan: Shh! I'm listening.", "He leans forward, listening."],
  woman: ["\\rWoman: Not now. ▸ I want to hear this part.", "She's listening too closely to answer."],
  old: ["\\rOld woman: I walked all morning to hear him. ▸ Let me listen.", "\\rOld woman: I walked all morning to hear him. ▸ Let me listen."],
  boy: ["\\bBoy: (He doesn't even look up.)", "\\bBoy: (He doesn't even look up.)"],
}
CROWD = [
  [11, 12, "NPC 19", :woman, 2], [13, 12, "NPC 03", :man, 2], [16, 12, "NPC 14", :old, 2], [18, 12, "NPC 02", :boy, 2],
  [13, 11, "NPC 13", :man, 2], [14, 11, "NPC 04", :woman, 2], [15, 11, "NPC 03", :man, 2], [16, 11, "NPC 22", :woman, 2], [19, 11, "NPC 21", :man, 2],
  [9, 15, "aMarket Vendor1", :woman, 6], [8, 19, "NPC 17", :man, 6], [7, 19, "NPC 11", :old, 6], [8, 21, "NPC 18", :man, 6],
  [17, 13, "NPC 24", :man, 4], [18, 14, "NPC 04", :woman, 4], [21, 17, "Market Vendor2", :man, 4],
]
count = Hash.new(0)
CROWD.each { |x, y, spr, kind, dir| line = LINES[kind][count[kind] % 2]; count[kind] += 1
  add.("crowd", x, y, [page.(say.(line), sprite: spr, dir: dir)]) }
File.binwrite(mf, Marshal.dump(m))
sys = File.join(D, "System.rxdata"); s = Marshal.load(File.binread(sys)); iv(s, :switches)[SEEN] = "Cove scene seen"; iv(s, :switches)[PLAYING] = "Cove scene playing"
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1); File.binwrite(sys, Marshal.dump(s))
puts "#{evs.count { |_, e| iv(e, :name).to_s.start_with?('Cove:') }} cove events"
