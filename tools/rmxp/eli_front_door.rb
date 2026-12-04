# Eli's front door in Nazareth (map 112). The house's door is drawn in the tiles at (26,11). Eli stood
# in front of it at (26,12), and once he stepped aside (switch 68) his event turned into a door there,
# so a second door showed one tile below the real one. Now Eli's event (26,12) just goes empty, and a
# "Eli front door" event sits on the real door at (26,11). Inside, the front exit lands there too.
# Re-runnable. Usage: ruby tools/rmxp/eli_front_door.rb game/Data
require_relative "stubs.rb"
dir = ARGV[0] || "game/Data"
NAZ, ELI = 112, 113
path = ->(id) { File.join(dir, format("Map%03d.rxdata", id)) }
naz = Marshal.load(File.binread(path.(NAZ)))
evs = iv(naz, :events)
eli = evs.values.find { |e| iv(e, :name) == "Eli (door)" }
door = evs.values.find { |e| iv(e, :name) == "Eli front door" }
pages = iv(eli, :pages)
if pages.size == 3 # not done yet: move the door pages onto a new event
  door = Marshal.load(Marshal.dump(eli))
  id = evs.keys.max + 1
  setv = ->(o, h) { h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } }
  setv.(door, id: id, name: "Eli front door", x: 26, y: 11)
  blank = Marshal.load(Marshal.dump(pages[1]))
  setv.(iv(blank, :graphic), character_name: "", pattern: 0)
  setv.(blank, trigger: 0)
  blank.instance_variable_set(:@list, [iv(pages[0], :list).last])
  door_pages = iv(door, :pages)
  first = Marshal.load(Marshal.dump(blank))
  setv.(iv(first, :condition), switch1_valid: false)
  door_pages[0] = first # nothing until Eli moves
  # step out of the door: the door tile is blocked, so the step uses "through"
  iv(door_pages[2], :list).each do |c|
    next unless iv(c, :code) == 209 && iv(c, :parameters)[0] == -1
    r = iv(c, :parameters)[1]
    mr = iv(r, :list)
    next if mr.any? { |m| iv(m, :code) == 37 }
    mk = ->(code) { Marshal.load(Marshal.dump(mr[0])).tap { |m| m.instance_variable_set(:@code, code); m.instance_variable_set(:@parameters, []) } }
    mr.insert(0, mk.(37)); mr.insert(mr.size - 1, mk.(38))
  end
  evs[id] = door
  pages.replace([pages[0], blank]) # Eli, then nothing once he has moved
end
# inside, the front exit puts you on the real door
house = Marshal.load(File.binread(path.(ELI)))
iv(house, :events).each_value do |e|
  iv(e, :pages).each { |pg| iv(pg, :list).each { |c| p = iv(c, :parameters); p.replace([0, NAZ, 26, 11, 2, 1]) if iv(c, :code) == 201 && p[1] == NAZ && p[2] == 26 && p[3] == 12 } }
end
File.binwrite(path.(NAZ), Marshal.dump(naz))
File.binwrite(path.(ELI), Marshal.dump(house))
sys = Marshal.load(File.binread(File.join(dir, "System.rxdata")))
sys.instance_variable_set(:@magic_number, iv(sys, :magic_number) + 1)
File.binwrite(File.join(dir, "System.rxdata"), Marshal.dump(sys))
puts "done"
