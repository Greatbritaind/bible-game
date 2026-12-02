# encoding: utf-8
# For now, Tabor Trail is closed (Britain: "I don't want students there yet"). Re-runnable.
#  - Mr. Dawson stands in Nain's north gap (17,2), always, and the gap's warps to the trail do nothing.
#  - The two mourners move over: one beside him (18,2), one just below (19,3). They still leave after
#    the miracle.
#  - On Route 2, Mr. Dawson stands in the fence gap (19,42) and the map connection to the trail is
#    taken out, so the gap just ends at the map's edge.
# To open the trail again: ruby tools/rmxp/tabor_trail.rb game && ruby tools/rmxp/tabor_nain.rb
#   (warps, mourners and the Route 2 connection come back), then delete "Mr. Dawson (until Tabor
#   road)" from Route 2 (map 85).
require_relative 'stubs'
require_relative 'lib'
m = load_map(126)
evs = iv(m, :events)
mourners = evs.values.select { |e| iv(e, :name).to_s.start_with?("Exit mourner") }.sort_by { |e| iv(e, :name) }
abort "no mourners (run tabor_nain.rb first)" if mourners.size < 2
setv(mourners[0], x: 18, y: 2)
setv(mourners[1], x: 19, y: 3)

old = evs.values.find { |e| iv(e, :name).to_s.start_with?("Mr. Dawson") }
dawson = deep(mourners[0])
id = old ? iv(old, :id) : evs.keys.max + 1
setv(dawson, id: id, name: "Mr. Dawson (until Tabor road)", x: 17, y: 2)
pg = deep(iv(mourners[0], :pages)[0])
setv(iv(pg, :graphic), character_name: "DAWSON", direction: 2)
setv(pg, list: ["Hello! I'm Mr. Dawson!", "I'm the creator of this game.", "The next area isn't ready yet...", "Check back soon!"]
                 .map { |t| cmd(101, 0, [t]) } + [cmd(0, 0, [])])
setv(dawson, pages: [pg])
evs[id] = dawson

evs.values.select { |e| iv(e, :name).to_s.start_with?("To Tabor Trail") }.each do |e|
  iv(e, :pages).each { |p| setv(p, list: [cmd(0, 0, [])]) }
end
File.binwrite('game/Data/Map126.rxdata', Marshal.dump(m))

# Route 2: Mr. Dawson in the fence gap, and no map connection to the trail
r2 = load_map(85)
r2evs = iv(r2, :events)
r2evs.delete_if { |_, e| iv(e, :name).to_s.start_with?("Mr. Dawson") }
d2 = deep(dawson)
id2 = r2evs.keys.max + 1
setv(d2, id: id2, x: 19, y: 42)
r2evs[id2] = d2
File.binwrite('game/Data/Map085.rxdata', Marshal.dump(r2))
conn = Marshal.load(File.binread('game/Data/map_connections.dat'))
conn.reject! { |c| [c[0], c[3]].include?(134) }
File.binwrite('game/Data/map_connections.dat', Marshal.dump(conn))
pbs = 'game/PBS/map_connections.txt'
File.write(pbs, File.read(pbs, encoding: "bom|utf-8").lines.reject { |l| l =~ /\A\s*(134,|\d+,\w+,\d+,134,)/ }.join.then { |t| "\uFEFF" + t })
puts "Tabor Trail closed: Mr. Dawson in Nain (17,2) and on Route 2 (19,42); Route 2 connection out"
