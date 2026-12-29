# Stadium fixes (Britain, Dec 28): no scribe needed to go up to floor 3 (the scribe only gives the clue),
# and Herod's Box Seat (186) joins floor 3's south door (15,16). Box: in at (8,8) facing up, out at (8,9).
require_relative "stubs"
D = "game/Data"; F2 = 184; F3 = 185; BOX = 186
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
def mapfile(id) = File.join(D, format("Map%03d.rxdata", id))
def load_map(id) = Marshal.load(File.binread(mapfile(id)))
def u(s) = s.to_s.dup.force_encoding("UTF-8")
# floor 2: the up stairs just go up; the stadium hand no longer turns people back
m = load_map(F2); evs = iv(m, :events)
EXIT = iv(load_map(161), :events).values.find { |e| iv(e, :name) == "Exit" }
up = evs.values.find { |e| u(iv(e, :name)) == "Stairs up" }
l = dup(iv(iv(EXIT, :pages)[0], :list)); l.each { |c| iv(c, :parameters).replace([0, F3, 19, 4, 2, 1]) if iv(c, :code) == 201 }
iv(up, :pages).each { |pg| set(pg, list: dup(l)) }
hand = evs.values.find { |e| u(iv(e, :name)) == "Stadium hand" }
iv(hand, :pages).each { |pg| iv(pg, :list).each { |c| pr = iv(c, :parameters); pr[0] = u(pr[0]).sub("Only people on the program go up.", "That's where the contestants get ready.") if [101, 401].include?(iv(c, :code)) } }
File.binwrite(mapfile(F2), Marshal.dump(m))
# the box seat door
exit_ev = EXIT
def warp(tmpl, name, x, y, to, tx, ty, dir)
  e = dup(tmpl); set(e, name: name, x: x, y: y)
  iv(e, :pages).each { |pg| iv(pg, :list).each { |c| iv(c, :parameters).replace([0, to, tx, ty, dir, 0]) if iv(c, :code) == 201 } }
  e
end
[[F3, "Door: Herod's box", 15, 16, BOX, 8, 8, 8], [BOX, "Exit", 8, 9, F3, 15, 17, 2]].each do |mid, n, x, y, to, tx, ty, dir|
  mm = load_map(mid); ev = iv(mm, :events); ev.delete_if { |_, e| u(iv(e, :name)) == n }
  id = (ev.keys.max || 0) + 1; ev[id] = set(warp(exit_ev, n, x, y, to, tx, ty, dir), id: id)
  File.binwrite(mapfile(mid), Marshal.dump(mm))
end
puts "stairs open; box seat door joined"
