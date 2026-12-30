# Kids playing in the open grass east of the Tiberias market row (Britain, Dec 30): two boys chasing
# each other around a loop (tag), a girl hopping, and a girl at the statue counting for hide-and-seek.
# Re-runnable: replaces the "Kid: ..." events (keeping where they stand). Blocked kids wait instead of
# skipping a step, so their patterns stay in shape.
require_relative "stubs"
D = "game/Data"; MAP = 172
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
f = format("#{D}/Map%03d.rxdata", MAP); m = Marshal.load(File.binread(f)); evs = iv(m, :events)
tmpl = evs.values.find { |e| iv(e, :name) == "Townsperson Girl" }
pg0 = iv(tmpl, :pages)[0]; c0 = iv(pg0, :list).find { |c| iv(c, :code) == 101 }; tail = iv(pg0, :list).last
MV0 = iv(iv(pg0, :move_route), :list).last
def mc(code, *p) = set(dup(MV0), code: code, parameters: p)
def kid(tmpl, c0, tail, eid, name, x, y, char, dir, sex, lines, route, speed: 3, freq: 4)
  e = set(dup(tmpl), id: eid, name: "Kid: #{name}", x: x, y: y); pg = dup(iv(tmpl, :pages)[0])
  set(iv(pg, :graphic), character_name: char, direction: dir, pattern: 0)
  txt = lines.map { |l| set(dup(c0), parameters: ["\\#{sex}#{l}"]) }
  mr = set(dup(iv(pg, :move_route)), repeat: true, skippable: false, list: route.map { |c| c } + [mc(0)])
  set(pg, list: txt + [dup(tail)], move_type: route.empty? ? 0 : 3, move_speed: speed, move_frequency: freq,
          move_route: mr, walk_anime: true, step_anime: false, direction_fix: false, through: false)
  set(e, pages: [pg])
end
# keep the spots Britain moved them to in the editor
was = evs.values.select { |e| iv(e, :name).to_s.start_with?("Kid: ") }.to_h { |e| [iv(e, :name).to_s.sub("Kid: ", ""), [iv(e, :x), iv(e, :y)]] }
evs.delete_if { |_, e| iv(e, :name).to_s.start_with?("Kid: ") }
nid = -> { evs.keys.max + 1 }
loop_a = [3, 3, 3, 1, 1, 2, 2, 2, 4, 4].map { |d| mc(d) }        # right 3, down 2, left 3, up 2
loop_b = [2, 2, 2, 4, 4, 3, 3, 3, 1, 1].map { |d| mc(d) }        # the same loop from the far corner
hop = [mc(14, 0, 0), mc(15, 12), mc(14, 0, 0), mc(15, 80)]
[[nid.(), "Tag runner", 53, 24, "NPC 02", 6, "b", ["Boy: We're playing tag!", "Eli is it. Don't let him catch you!"], loop_a, 4, 6],
 [nil, "Eli", 56, 26, "NPC Apprentice", 4, "b", ["Eli: I'm it again!", "I'm always it. He's too fast!"], loop_b, 4, 6],
 [nil, "Hopping girl", 57, 29, "Em Girl 3", 4, "r", ["Girl: I can jump over a whole puddle!", "Watch! ...See?"], hop, 3, 4],
 [nil, "Counting girl", 49, 26, "trainer_LITTLEGIRL1", 4, "r", ["Girl: ...eight, nine, ten!", "Ready or not, here I come!"], [], 3, 3]].each do |eid, n, x, y, ch, d, s, lines, route, sp, fq|
  eid ||= nid.()
  x, y = was[n] if was[n]
  evs[eid] = kid(tmpl, c0, tail, eid, n, x, y, ch, d, s, lines, route, speed: sp, freq: fq)
end
File.binwrite(f, Marshal.dump(m)); puts "kids in"
