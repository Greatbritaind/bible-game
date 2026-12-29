# Route 7: the two guards Britain placed at the Tiberias gate (Dec 29). The first time you walk between them
# they stop you, ask if you're a Zealot (Britain's idea, to show the tension) and check your bag; after that they just say a line. (They were copies of a trainer; the
# battle is taken out.) Self switch A on "Gate check" = already checked. Re-runnable.
require_relative "stubs"
D = "game/Data"; MAP = 170
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
f = format("#{D}/Map%03d.rxdata", MAP); m = Marshal.load(File.binread(f)); evs = iv(m, :events)
TMPL = iv(Marshal.load(File.binread("#{D}/Map156.rxdata")), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
C0 = iv(iv(TMPL, :pages)[0], :list)[0]; MV0 = iv(iv(iv(TMPL, :pages)[0], :move_route), :list).last
def cmd(code, ind, prm) = set(dup(C0), code: code, indent: ind, parameters: prm)
def scr(s) = cmd(355, 0, [s])
def say(name, *lines) = lines.flat_map { |l| l.split(/\s*▸\s*/) }.each_with_index.map { |t, n| cmd(101, 0, [n == 0 ? "\\b#{name}: #{t}" : "\\b#{t}"]) }
def ind(l) = l.map { |c| set(c, indent: 1) }
def narr(t) = cmd(101, 0, [t])
def face(id, code) = [cmd(209, 0, [id, set(dup(iv(iv(TMPL, :pages)[0], :move_route)), repeat: false, skippable: true, list: [set(dup(MV0), code: code, parameters: []), dup(MV0)])])]

g1, g2 = [[22, 63], [24, 63]].map { |x, y| evs.find { |_, e| iv(e, :x) == x && iv(e, :y) == y && iv(e, :name).to_s =~ /Trainer|Gate guard/ }&.first }
abort "guards not found" unless g1 && g2
gap = [23, 63]
evs.delete_if { |_, e| iv(e, :name) == "Gate check" }
cid = evs.keys.max + 1

def page_of(ev, list, trig: 0, char: nil, ss: nil)
  pg = dup(iv(ev, :pages)[0]); c = iv(pg, :condition)
  set(c, switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: !!ss)
  set(c, self_switch_ch: ss) if ss
  set(iv(pg, :graphic), character_name: char) if char
  set(iv(pg, :move_route), list: [dup(MV0)])
  set(pg, trigger: trig, move_type: 0, direction_fix: false, list: list + [cmd(0, 0, [])])
end

# the guards: one plain page each (no battle)
{ g1 => ["Gate guard", "You've been checked. ▸ Move along."],
  g2 => ["Gate guard", "Keep your eyes open for Zealots."] }.each do |id, (nm, *lines)|
  e = evs[id]; char = iv(iv(iv(e, :pages)[0], :graphic), :character_name)
  set(e, name: nm, pages: [page_of(e, say("Guard", *lines), char: char)])
end

# the check: an invisible step-on spot in the gap between them
chk = [scr("$game_map.events[#{g1}].turn_right; $game_map.events[#{g2}].turn_left"),
  scr("pbExclaim([$game_map.events[#{g1}], $game_map.events[#{g2}]])"), cmd(106, 0, [10]),
  *say("Guard", "Halt! ▸ Everyone going in or out of Tiberias gets checked."),
  *say("Guard", "Zealots have been making trouble on this road. ▸ They want Rome and the king gone. ▸ Some of them fight with swords."),
  *say("Guard", "So tell me. Are you a Zealot?"),
  cmd(102, 0, [["No, I'm not.", "What's a Zealot?"], 0]),
  cmd(402, 0, [0, "No, I'm not."]), *ind(say("Guard", "That's what they all say. ▸ Let's see that bag.")), cmd(0, 1, []),
  cmd(402, 0, [1, "What's a Zealot?"]), *ind(say("Guard", "Ha! If you have to ask, you're not one. ▸ Still, let's see that bag.")), cmd(0, 1, []),
  cmd(404, 0, []),
  narr("The guards look through your bag."),
  *say("Guard", "No knives. No secret letters. ▸ Just Poké Balls and potions."),
  *say("Guard", "All right, you're clear. ▸ If you see any Zealots, tell a guard."),
  cmd(123, 0, ["A", 0])]
e = set(dup(TMPL), id: cid, name: "Gate check", x: gap[0], y: gap[1])
p1 = page_of(e, chk, trig: 1, char: ""); set(iv(p1, :graphic), tile_id: 0); set(p1, through: true, priority_type: 0)
p2 = page_of(e, [], trig: 0, char: "", ss: "A"); set(iv(p2, :graphic), tile_id: 0); set(p2, through: true)
set(e, pages: [p1, p2]); evs[cid] = e
File.binwrite(f, Marshal.dump(m)); puts "gate guards #{g1},#{g2}; check spot #{cid} at #{gap.join(',')}"
