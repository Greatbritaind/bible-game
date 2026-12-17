# Route 7 Cave (map 171, Britain's map) and the trapped miner (Dec 17).
#  - Left quarry cave door (8,24) <-> the cave's left mat (5,18); right quarry door (24,27) <-> the right
#    mat (23,21). You arrive one step out from the door / mat, facing away from it.
#  - The right door opens onto a closed-in ledge on the quarry's east side, so the only way there is
#    through the cave (past its Strength boulders). A miner trapped there gives you a Metal Coat, then
#    runs into the cave and is gone for good (self switch A).
# Usage: ruby tools/rmxp/route7_cave.rb game      (re-runnable)
require_relative "stubs"
D = "game/Data"; MAP = 170; CAVE = 171
DOORS = [[[8, 24], [5, 18]], [[24, 27], [23, 21]]]   # [quarry door, cave mat]
MINER = [24, 30]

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

def place(evs, tmpl, name, x, y, dest)
  old = evs.find { |_, e| iv(e, :name) == name }
  id = old ? old[0] : (evs.keys.max || 0) + 1
  e = dup(tmpl); set(e, id: id, name: name, x: x, y: y)
  pg = iv(e, :pages)[0]
  list = iv(pg, :list).reject { |c| iv(c, :code) == 250 }   # (no door sound)
  list.each { |c| iv(c, :parameters).replace(dest) if iv(c, :code) == 201 }
  set(pg, list: list)
  evs[id] = e
end
warp = iv(load_map(113), :events)[1]   # fade out, transfer, fade in
q = load_map(MAP); c = load_map(CAVE)
DOORS.each_with_index do |((qx, qy), (cx, cy)), i|
  side = i == 0 ? "left" : "right"
  place(iv(q, :events), warp, "To Route 7 Cave (#{side})", qx, qy, [0, CAVE, cx, cy - 1, 8, 1])
  place(iv(c, :events), warp, "To Route 7 (#{side})", cx, cy, [0, MAP, qx, qy + 1, 2, 1])
end
# (the right mat sat on a wall tile, so you couldn't step on it: wall off the bottom layer there)
t = iv(c, :data); raw = t.d; w, h = raw[4, 8].unpack("l<2"); d = raw[20..].unpack("s<*")
cx, cy = DOORS[1][1]; d[cy * w + cx] = 0 if d[cy * w + cx] == 513
t.d = raw[0, 20] + d.pack("s<*")

# ---- the miner on the ledge
evs = iv(q, :events)
old = evs.find { |_, e| iv(e, :name) == "Trapped miner" }
evs.delete(old[0]) if old
N = "Miner"
gx, gy = DOORS[1][0]
run = [mv(:up), mv(:up), mv(:up)]   # (to the cave door)
list = talk(N, "You made it through! ▸ I've been stuck on this ledge for two days.",
            "Rocks fell and blocked the tunnel. ▸ And you moved them all?",
            "Here, take this. ▸ I found it deep in the cave.") +
       [scr("pbReceiveItem(:METALCOAT)")] +
       boxes(["Now I'm going home, before it falls again! ▸ Bye!"]).map { |t| cmd(101, 0, ["\\b#{t}"]) }
# step the player aside (if there's room), then he runs up into the cave and is gone
pr = set(dup(iv(iv($tmpl_event, :pages)[0], :move_route)), repeat: false, skippable: true, list: [mv(:left), dup($mv0)])
mr = set(dup(iv(iv($tmpl_event, :pages)[0], :move_route)), repeat: false, skippable: true,
         list: [set(dup($mv0), code: 29, parameters: [5]), set(dup($mv0), code: 37, parameters: []), *run, dup($mv0)])  # (speed 5, through on)
list += [cmd(209, 0, [-1, pr]), cmd(210, 0, []), cmd(209, 0, [0, mr]), cmd(210, 0, []),
         scr("pbSEPlay(\"Door exit\")"), cmd(123, 0, ["A", 0])]
id = old ? old[0] : (evs.keys.max || 0) + 1
evs[id] = set(dup($tmpl_event), id: id, name: "Trapped miner", x: MINER[0], y: MINER[1],
              pages: [page(list, char: "trainer_RUINMANIAC", dir: :up), (pg = page([]); set(iv(pg, :condition), self_switch_valid: true, self_switch_ch: "A"); pg)])
File.binwrite(mapfile(MAP), Marshal.dump(q)); File.binwrite(mapfile(CAVE), Marshal.dump(c))
sf = File.join(D, "System.rxdata"); sys = Marshal.load(File.binread(sf))
set(sys, magic_number: iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "Route 7 cave: doors #{DOORS.inspect}; miner #{MINER.join(",")}"
