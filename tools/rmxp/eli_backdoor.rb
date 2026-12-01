# Eli's house back door: inside (map 113, 9,4) -> behind the house in Nazareth (112, 26,7), facing north,
# on the back path toward the east road to Nain. Walking onto the spot right behind the house (26,8)
# goes back in. Re-runnable. Usage: ruby tools/rmxp/eli_backdoor.rb game/Data
require_relative "stubs.rb"
dir = ARGV[0] || "game/Data"
ELI, NAZ = 113, 112
path = ->(id) { File.join(dir, format("Map%03d.rxdata", id)) }
house = Marshal.load(File.binread(path.(ELI)))
naz = Marshal.load(File.binread(path.(NAZ)))
tmpl = iv(house, :events)[1] # front exit: sound, fade, transfer, fade in

def place(map, tmpl, name, x, y, dest, sound)
  evs = iv(map, :events)
  old = evs.find { |_, e| iv(e, :name) == name }
  id = old ? old[0] : evs.keys.max + 1
  e = Marshal.load(Marshal.dump(tmpl))
  e.instance_variable_set(:@id, id); e.instance_variable_set(:@name, name)
  e.instance_variable_set(:@x, x); e.instance_variable_set(:@y, y)
  iv(iv(e, :pages)[0], :list).each do |c|
    iv(c, :parameters).replace(dest) if iv(c, :code) == 201
    iv(iv(c, :parameters)[0], :name).replace(sound) if iv(c, :code) == 250
  end
  evs[id] = e
end
place(house, tmpl, "Back door", 9, 4, [0, NAZ, 26, 7, 8, 1], "Door exit")
place(naz, tmpl, "Eli back door", 26, 8, [0, ELI, 9, 5, 2, 1], "Door enter")
File.binwrite(path.(ELI), Marshal.dump(house))
File.binwrite(path.(NAZ), Marshal.dump(naz))
puts "done"
