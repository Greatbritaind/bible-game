# The doors between the Magdala Seal House rooms (map 159), on Britain's door tiles, and its mats.
# Each one puts the crates back (pbResetSlideBlocks) so a room can always be tried again.
# Also points Magdala's front door at the first room's mat. Re-runnable (replaces "Door:" events).
require_relative "stubs.rb"
require_relative "lib.rb"
MAP, MAG = 159, 156
DOORS = [   # [name, event x, y, to x, y, facing]
  ["Door: room 1 up", 11, 6, 32, 20, 8],
  ["Door: room 2 back", 32, 21, 11, 7, 2],
  ["Door: room 2 up", 32, 8, 54, 20, 8],
  ["Door: room 3 back", 54, 21, 32, 9, 2],
]
tpl = iv(load_map(89), :events)[3]       # the Cana Seal House mat (sound, fade, transfer)
m = load_map(MAP); evs = iv(m, :events)
evs.delete_if { |_, e| iv(e, :name).to_s.start_with?("Door:") }
DOORS.each do |name, x, y, tx, ty, dir|
  e = deep(tpl); id = (evs.keys.max || 0) + 1
  list = iv(iv(e, :pages)[0], :list)
  list.each { |c| iv(c, :parameters)[1..4] = [MAP, tx, ty, dir] if iv(c, :code) == 201 }
  list.unshift(cmd(355, 0, ["pbResetSlideBlocks"]))
  setv(e, id: id, name: name, x: x, y: y); evs[id] = e
end
File.binwrite(format("game/Data/Map%03d.rxdata", MAP), Marshal.dump(m))
mag = load_map(MAG)
door = iv(mag, :events).values.find { |e| iv(e, :name) == "Seal House door" }
iv(door, :pages).each { |pg| iv(pg, :list).each { |c| iv(c, :parameters)[1..4] = [MAP, 11, 20, 8] if iv(c, :code) == 201 } }
File.binwrite(format("game/Data/Map%03d.rxdata", MAG), Marshal.dump(mag))
puts "#{DOORS.size} doors; Magdala's door now lands on the first room's mat"
