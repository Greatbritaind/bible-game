# Tiberias town (Britain, Dec 23): the synagogue inside, the docks (sign + boatman), the River Ticket,
# and twelve townspeople.
#  - Synagogue: map 173, a copy of the one-floor synagogue (Nazareth's, map 121) with only the Rabbi and
#    the usual helpers; its stone walls and benches use new Roman-colored copies of those tiles
#    (Interior General rows 601-604). Door: the Roman synagogue's doorway at (52,8) in Tiberius.
#  - Docks: a sign on the pier and the boatman at the end by the boat. He takes you down the Jordan with
#    a River Ticket (key item RIVERTICKET; who hands it out isn't decided yet). The next town isn't
#    built, so for now he says the river is too high.
# Usage: ruby tools/rmxp/tiberias_town.rb game      (re-runnable)
require_relative "stubs"
module GameData; class Item; end; end
D = "game/Data"; P = "game/PBS"; MAP = 172; SYN = 173; SRC_SYN = 121
DOOR = [52, 8]; SIGN = [64, 22]; BOATMAN = [72, 27, :left]
INT_ROW = 601   # first new row in Interior General
INT_TILES = [[278, 4], [279, 4], [280, 4], [280, 5], [281, 5]] + (2..7).map { |c| [273, c] } + (0..7).map { |c| [274, c] } + (0..2).map { |c| [275, c] }

def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
$tmpl_event = iv(load_map(156), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
$cmd0 = iv(iv($tmpl_event, :pages)[0], :list)[0]
$mv0 = iv(iv(iv($tmpl_event, :pages)[0], :move_route), :list).last
def cmd(code, ind, prm) = set(dup($cmd0), code: code, indent: ind, parameters: prm)
def scr(s, i = 0) = cmd(355, i, [s])
def boxes(lines) = lines.flat_map { |l| l.split(/\s*▸\s*/) }
def talk(name, *lines) = boxes(lines).each_with_index.map { |t, n| cmd(101, 0, [n == 0 ? "\\b#{name}: #{t}" : "\\b#{t}"]) }
def narr(*lines) = boxes(lines).map { |t| cmd(101, 0, [t]) }
def cry(sp, *lines) = [scr("Pokemon.play_cry(:#{sp})"), *narr(*lines)]
MV = { down: 1, left: 2, right: 3, up: 4, wait: 15, turn_down: 16, turn_left: 17, turn_right: 18, turn_up: 19 }
def mv(k, *prm) = set(dup($mv0), code: MV[k], parameters: prm)
def route(*steps) = steps.flat_map { |k, n| %i[wait].include?(k) ? [mv(k, n)] : [mv(k)] * (n || 1) } + [dup($mv0)]

DIRS = { down: 2, left: 4, right: 6, up: 8 }
def page(list, char: "", dir: :down, sw: nil, moves: nil, speed: 3, freq: 3, step: false, fix: false)
  pg = dup(iv($tmpl_event, :pages)[0])
  c = iv(pg, :condition)
  set(c, switch1_valid: !!sw, switch2_valid: false, variable_valid: false, self_switch_valid: false)
  set(c, switch1_id: sw) if sw
  set(iv(pg, :graphic), character_name: char, character_hue: 0, direction: DIRS[dir], pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
  mr = iv(pg, :move_route); set(mr, repeat: true, skippable: true, list: moves || [dup($mv0)])
  set(pg, move_type: moves ? 3 : 0, move_speed: speed, move_frequency: freq, walk_anime: true, step_anime: step,
          direction_fix: fix, through: false, always_on_top: false, trigger: 0, list: list + [cmd(0, 0, [])])
end

def ev_of(map, id) = dup(iv(load_map(map), :events)[id])
def boxes_i(i, cmds) = cmds.map { |c| set(c, indent: i) }
def say(name, color, *lines) = boxes(lines).each_with_index.map { |t, n| cmd(101, 0, [n == 0 ? "\\#{color}#{name}: #{t}" : "\\#{color}#{t}"]) }

# ---- A. Roman-colored copies of the synagogue's wall and bench tiles
system("python3", "-c", <<~PY) or abort("tile picture step failed")
  from PIL import Image
  p = "game/Graphics/Tilesets/Interior General.png"; t = Image.open(p).convert("RGBA")
  tiles = #{INT_TILES.inspect}; R0 = #{INT_ROW}
  need = (R0 + (len(tiles) + 7) // 8) * 32
  if t.size[1] < need:
      n = Image.new("RGBA", (256, need), (0, 0, 0, 0)); n.paste(t, (0, 0)); t = n
  hx = lambda s: tuple(int(s[i:i + 2], 16) for i in (1, 3, 5))
  RAMP = [hx(c) for c in ["#2d140e", "#48352a", "#584133", "#674c3d", "#81604b", "#906c53", "#9a765b", "#a57e61", "#b08868", "#c59774", "#d4b08d", "#ddcaac"]]
  lum = lambda c: 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]
  # grey brightness -> Roman color (the walls' main grey, about 111, becomes her main tan)
  ANCH = [(20, 0), (48, 1), (60, 2), (80, 3), (95, 5), (104, 6), (111, 7), (119, 8), (128, 9), (140, 10), (160, 11)]
  def pick(c):
      l = lum(c)
      for (l0, i0), (l1, i1) in zip(ANCH, ANCH[1:]):
          if l <= l1:
              f = 0 if l <= l0 else (l - l0) / (l1 - l0)
              return RAMP[round(i0 + f * (i1 - i0))]
      return RAMP[-1]
  for n, (r, c) in enumerate(tiles):
      src = t.crop((c * 32, r * 32, c * 32 + 32, r * 32 + 32)); px = src.load()
      for y in range(32):
          for x in range(32):
              q = px[x, y]
              if q[3]: px[x, y] = pick(q[:3]) + (q[3],)
      dr, dc = R0 + n // 8, n % 8
      t.paste(Image.new("RGBA", (32, 32), (0, 0, 0, 0)), (dc * 32, dr * 32)); t.paste(src, (dc * 32, dr * 32))
  t.save(p)
PY
NEWID = INT_TILES.each_with_index.to_h { |(r, c), n| [384 + r * 8 + c, 384 + (INT_ROW + n / 8) * 8 + n % 8] }
tf = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(tf))
n = 384 + (INT_ROW + (INT_TILES.size + 7) / 8) * 8
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name).to_s.casecmp?("Interior General")
  %i[passages priorities terrain_tags].each do |k|
    t = iv(ts, k); a = t.d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n
    NEWID.each { |o, nw| a[nw] = a[o] }
    t.d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*")
  end
end
File.binwrite(tf, Marshal.dump(tss))

# ---- B. the synagogue map
syn = load_map(SRC_SYN)
t = iv(syn, :data); raw = t.d; d = raw[20..].unpack("s<*").map { |x| NEWID[x] || x }; t.d = raw[0, 20] + d.pack("s<*")
iv(syn, :events).select! { |_, e| iv(e, :name) =~ /\A(Rabbi|EV\d+|Exit)\z/ }
iv(syn, :events).each_value do |e|
  iv(e, :pages).each { |pg| iv(pg, :list).each { |c| iv(c, :parameters).replace([0, MAP, DOOR[0], DOOR[1] + 1, 2, iv(c, :parameters)[5]]) if iv(c, :code) == 201 } }
end
File.binwrite(mapfile(SYN), Marshal.dump(syn))
inf = File.join(D, "MapInfos.rxdata"); infos = Marshal.load(File.binread(inf))
mi = dup(infos[SRC_SYN]); set(mi, name: "Tiberias Synagogue", parent_id: MAP, order: infos.values.map { |v| iv(v, :order) }.max + 1) unless infos[SYN]
infos[SYN] ||= mi; set(infos[SYN], name: "Tiberias Synagogue", parent_id: MAP)
File.binwrite(inf, Marshal.dump(infos))

# ---- C..G: Tiberius
m = load_map(MAP); evs = iv(m, :events)
NAMES = /\A(Synagogue door|Docks sign|Boatman|Townsperson .+)\z/
old_ids = evs.select { |_, e| iv(e, :name) =~ NAMES }.to_h { |id, e| [iv(e, :name), id] }
evs.delete_if { |_, e| iv(e, :name) =~ NAMES }
newid = ->(name) { old_ids[name] || ((evs.keys + old_ids.values).max || 0) + 1 }
add = ->(name, x, y, pages) { id = newid.(name); evs[id] = set(dup($tmpl_event), id: id, name: name, x: x, y: y, pages: pages); id }
# C. the synagogue door (Nazareth's synagogue door: door animation, then in)
door = ev_of(112, 2)
iv(door, :pages).each { |pg| iv(pg, :list).each { |c| iv(c, :parameters)[1] = SYN if iv(c, :code) == 201 } }
id = newid.("Synagogue door"); evs[id] = set(door, id: id, name: "Synagogue door", x: DOOR[0], y: DOOR[1])
# E. the sign (Magdala's Seal House sign, new words)
sg = dup($tmpl_event); pg = iv(sg, :pages)[0]
set(pg, list: narr("TIBERIAS DOCKS", "Boats leave here to go down the Jordan River.", "Show your River Ticket to the boatman.") + [cmd(0, 0, [])])
id = newid.("Docks sign"); evs[id] = set(sg, id: id, name: "Docks sign", x: SIGN[0], y: SIGN[1])
# F. the boatman
iff = ->(i, cond, yes, no) { [cmd(111, i, [12, cond]), *yes.(i + 1), cmd(0, i + 1, []), cmd(411, i, []), *no.(i + 1), cmd(0, i + 1, []), cmd(412, i, [])] }
boat = iff.(0, "$bag.has?(:RIVERTICKET)",
            ->(i) { boxes_i(i, say("Boatman", "b", "Ah, you have a River Ticket!")) +
                    iff.(i, "pbConfirmMessage(\"Ride the boat down the Jordan River?\")",
                         ->(j) { boxes_i(j, say("Boatman", "b", "Hmm... the river is too high today.", "Come back soon, and we'll set off!")) },
                         ->(j) { boxes_i(j, say("Boatman", "b", "Suit yourself. I'll be here.")) }) },
            ->(i) { boxes_i(i, say("Boatman", "b", "This boat goes down the Jordan River.", "Sorry, no ticket, no ride.")) })
add.("Boatman", BOATMAN[0], BOATMAN[1], [page(boat, char: "Trainer_FISHERMAN", dir: BOATMAN[2])])
# G. twelve townspeople [name, x, y, sprite, facing, walks?, color, lines]
TOWN = [
  ["Townswoman", 31, 11, "aWoman 1", :down, true, "r", ["Tiberias is brand new!", "Herod named it after the emperor in Rome."]],
  ["Merchant", 44, 12, "aMarket Vendor1", :down, false, "b", ["Some people won't come here.", "They say the city sits on old graves."]],
  ["Old man", 57, 12, "aOld Man 1", :left, false, "b", ["Everyone calls Herod the king.", "Truth is, Rome never made him king.\nHe's a tetrarch. He rules one part.", "But don't say that where he can hear!"]],
  ["Boy", 32, 24, "NPC Apprentice", :down, true, "b", ["Have you seen the stadium?", "I want to race there someday!"]],
  ["Stonecutter's wife", 42, 24, "Women 4", :down, false, "r", ["My husband cuts stone in the quarry.", "Herod wants everything finished fast."]],
  ["Fisherman", 58, 22, "aFisherman2", :right, false, "b", ["Boats go down the Jordan River from here.", "You'll need a ticket, though."]],
  ["Girl", 36, 29, "trainer_LITTLEGIRL1", :down, true, "r", ["The palace garden has a big puddle.", "But the guards won't let me splash in it!"]],
  ["Townsman", 50, 29, "Man 6", :down, false, "b", ["Herod brought people from all over to live here.", "Some of them didn't want to come."]],
  ["Grandmother", 45, 36, "trainer_WEAVER", :up, false, "r", ["The lake looks so calm today.", "It can change in a moment, though."]],
  ["Shopper", 55, 36, "trainer_SPICETRADER", :left, true, "r", ["The market here sells things from Rome.", "Glass, oil lamps, even perfume!"]],
  ["Gardener", 14, 21, "aFarmer 2", :down, true, "b", ["Herod wants these flowers perfect.", "One wilted petal, and I'm in trouble!"]],
  ["Builder", 19, 34, "NPC Stonecutter", :right, false, "b", ["Tap, tap, tap. I'm carving statues of the emperor for King Herod.", "Inside every block of marble there's a statue. I just chip away the rest.", "Watch your step! Those marble chips are sharp."]],
]
TOWN.each do |name, x, y, char, dir, walks, color, lines|
  pg = page(say(name, color, *lines), char: char, dir: dir)
  set(pg, move_type: walks ? 1 : 0, move_frequency: 2) # (random walk, slow)
  add.("Townsperson #{name}", x, y, [pg])
end
File.binwrite(mapfile(MAP), Marshal.dump(m))

# ---- D. the River Ticket (key item; the Aurora Ticket picture)
items = Marshal.load(File.binread(File.join(D, "items.dat")))
it = dup(items[:MARYSPARCEL]); desc = "A ticket for the boat down the Jordan River. Show it to the boatman in Tiberias."
{ id: :RIVERTICKET, real_name: "River Ticket", real_name_plural: "River Tickets", real_description: desc }.each { |k, v| it.instance_variable_set(:"@#{k}", v) }
items[:RIVERTICKET] = it; File.binwrite(File.join(D, "items.dat"), Marshal.dump(items))
pf = File.join(P, "items.txt"); raw = File.binread(pf); bom = raw.start_with?("\xEF\xBB\xBF".b)
tx = raw.force_encoding("UTF-8").sub(/\A\uFEFF/, ""); nl = tx.include?("\r\n") ? "\r\n" : "\n"
body = ["[RIVERTICKET]", "Name = River Ticket", "NamePlural = River Tickets", "Pocket = 8", "Price = 0", "Flags = KeyItem", "Description = #{desc}", ""].join(nl)
re = /^\[RIVERTICKET\][^\n]*\n(?:(?!\[|#-).*\n?)*/
tx = tx =~ re ? tx.sub(re) { body } : tx.rstrip + "#{nl}#-------------------------------#{nl}" + body
File.binwrite(pf, (bom ? "\xEF\xBB\xBF".b : "".b) + tx.b)
icon = "game/Graphics/Items/RIVERTICKET.png"
File.binwrite(icon, File.binread("game/Graphics/Items/AURORATICKET.png")) unless File.exist?(icon)

sf = File.join(D, "System.rxdata"); sys = Marshal.load(File.binread(sf))
set(sys, magic_number: iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "Tiberias: synagogue map #{SYN}, docks sign + boatman, River Ticket, #{TOWN.size} townspeople"
