# NOTE: historical. The Game Corner later moved to Cana (door ev13 on map 86, the old Cana House 5 door); do not run again.
# Capernaum Game Corner (class quiz rounds). A copy of the Upper Left House (Capernaum) for Britain to
# decorate, opened from the empty house by the market (door at 31,13), with a host by the back wall.
# Usage: ruby game_corner.rb GAME_DIR      (safe to run again)
require_relative "stubs.rb"
module GameData; class MapMetadata; end; end
game = ARGV[0]
dir = File.join(game, "Data")
NEW = 124
DOOR = [31, 13]          # outside, in Capernaum (map 42)
INSIDE = [10, 8]         # where you stand after walking in (same spot as the house it was copied from)

def cmd(code, indent, params)
  c = RPG::EventCommand.new
  { code: code, indent: indent, parameters: params }.each { |k, v| c.instance_variable_set(:"@#{k}", v) }
  c
end
def say(t, i = 0) = cmd(101, i, [t])
def scr(s, i = 0) = cmd(355, i, [s])
def load_map(dir, n) = Marshal.load(File.binread(File.join(dir, format("Map%03d.rxdata", n))))
def save_map(dir, n, m) = File.binwrite(File.join(dir, format("Map%03d.rxdata", n)), Marshal.dump(m))

# ---------------------------------------------------------------- the room
m = load_map(dir, 94)
ev = iv(m, :events)
girl = ev[3]
[3, 4, 7, 8].each { |i| ev.delete(i) }          # the two girls and the bed
# exit: back out in front of the Game Corner door
iv(iv(ev[1], :pages)[0], :list).each { |c| iv(c, :parameters).replace([0, 42, DOOR[0], DOOR[1] + 1, 2, 1]) if iv(c, :code) == 201 }

host = Marshal.load(Marshal.dump(girl))
host.instance_variable_set(:@id, 2)
host.instance_variable_set(:@name, "Game Corner host")
host.instance_variable_set(:@x, 10)
host.instance_variable_set(:@y, 4)
pg = iv(host, :pages)[0]
iv(host, :pages).replace([pg])
g = iv(pg, :graphic)
g.instance_variable_set(:@character_name, "Man 2")
g.instance_variable_set(:@direction, 2)
pg.instance_variable_set(:@move_type, 0)
pg.instance_variable_set(:@trigger, 0)
c = iv(pg, :condition)
%i[switch1_valid switch2_valid variable_valid self_switch_valid].each { |k| c.instance_variable_set(:"@#{k}", false) }
pg.instance_variable_set(:@list, [scr("RTJMP.game_corner_host"), cmd(0, 0, [])])
ev[2] = host
m.instance_variable_set(:@autoplay_bgm, false)
save_map(dir, NEW, m)

# ---------------------------------------------------------------- the door in Capernaum
cap = load_map(dir, 42)
cev = iv(cap, :events)
door_id = cev.find { |_, e| [iv(e, :x), iv(e, :y)] == DOOR }&.first || (cev.keys.max + 1)
door = Marshal.load(Marshal.dump(cev[9]))     # a Capernaum house door (opens, walks you in)
door.instance_variable_set(:@id, door_id)
door.instance_variable_set(:@name, "Game Corner door")
door.instance_variable_set(:@x, DOOR[0])
door.instance_variable_set(:@y, DOOR[1])
iv(door, :pages).each { |p| iv(p, :list).each { |c| iv(c, :parameters).replace([0, NEW, INSIDE[0], INSIDE[1], 8, 1]) if iv(c, :code) == 201 } }
cev[door_id] = door
save_map(dir, 42, cap)

# ---------------------------------------------------------------- map list and metadata
infos = Marshal.load(File.binread(File.join(dir, "MapInfos.rxdata")))
info = Marshal.load(Marshal.dump(infos[94]))
info.instance_variable_set(:@name, "Capernaum Game Corner")
info.instance_variable_set(:@parent_id, 42)
info.instance_variable_set(:@order, infos[NEW] ? iv(infos[NEW], :order) : infos.values.map { |v| iv(v, :order) }.max + 1)
infos[NEW] = info
File.binwrite(File.join(dir, "MapInfos.rxdata"), Marshal.dump(infos))

dat = File.join(dir, "map_metadata.dat")
d = Marshal.load(File.binread(dat))
e = Marshal.load(Marshal.dump(d[94]))
e.instance_variable_set(:@id, NEW)
e.instance_variable_set(:@real_name, "Capernaum Game Corner")
d[NEW] = e
File.binwrite(dat, Marshal.dump(d))
pbs = File.join(game, "PBS/map_metadata.txt")
raw = File.binread(pbs).force_encoding("UTF-8")
unless raw.include?("[#{NEW}]")
  nl = raw.include?("\r\n") ? "\r\n" : "\n"
  raw = raw.rstrip + "#{nl}#-------------------------------#{nl}[#{NEW}]   # Capernaum Game Corner#{nl}Name = Capernaum Game Corner#{nl}MapPosition = 2,16,3#{nl}"
  File.binwrite(pbs, raw)
end

# saves reload their map after this change
sys = File.join(dir, "System.rxdata")
s = Marshal.load(File.binread(sys))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite(sys, Marshal.dump(s))
puts "Game Corner = map #{NEW}; Capernaum door ev#{door_id} at #{DOOR.inspect}"
