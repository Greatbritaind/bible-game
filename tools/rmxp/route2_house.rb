# Route 2 house (map 133): its own interior with the Name Scribe (renames Pokémon for a fee).
# Built from Cana House 9 (map 106). Usage: ruby tools/rmxp/route2_house.rb game/Data
require_relative "stubs.rb"
dir = ARGV[0] || "game/Data"
NEW, ROUTE2, SRC = 133, 85, 106
def cmd(code, indent, params)
  c = RPG::EventCommand.new
  { code: code, indent: indent, parameters: params }.each { |k, v| c.instance_variable_set(:"@#{k}", v) }
  c
end

m = Marshal.load(File.binread("#{dir}/Map%03d.rxdata" % SRC))
ev = iv(m, :events)
iv(iv(ev[1], :pages)[0], :list).each { |c| iv(c, :parameters).replace([0, ROUTE2, 30, 15, 2, 1]) if iv(c, :code) == 201 }
scribe = ev.delete(5)
scribe.instance_variable_set(:@name, "Name Scribe")
scribe.instance_variable_set(:@x, 11); scribe.instance_variable_set(:@y, 6)
pg = iv(scribe, :pages)[0]
scribe.instance_variable_set(:@pages, [pg])
g = iv(pg, :graphic); g.instance_variable_set(:@character_name, "NPC 12"); g.instance_variable_set(:@direction, 2)
pg.instance_variable_set(:@move_type, 0); pg.instance_variable_set(:@trigger, 0)
c = iv(pg, :condition)
%i[switch1_valid switch2_valid variable_valid self_switch_valid].each { |k| c.instance_variable_set(:"@#{k}", false) }
pg.instance_variable_set(:@list, [cmd(355, 0, ["pbNameScribe"]), cmd(0, 0, [])])
scribe.instance_variable_set(:@id, 5)
ev[5] = scribe
File.binwrite("#{dir}/Map%03d.rxdata" % NEW, Marshal.dump(m))

# Route 2's house door now opens to the new house (it used to go to the player's house).
r = Marshal.load(File.binread("#{dir}/Map%03d.rxdata" % ROUTE2))
iv(r, :events).each_value do |e|
  iv(e, :pages).each { |p| iv(p, :list).each { |k| q = iv(k, :parameters); q.replace([0, NEW, 9, 9, 8, 1]) if iv(k, :code) == 201 && [76, NEW].include?(q[1]) } }
  e.instance_variable_set(:@name, "House door") if iv(e, :name) == "Fan club door"
end
File.binwrite("#{dir}/Map%03d.rxdata" % ROUTE2, Marshal.dump(r))

infos = Marshal.load(File.binread("#{dir}/MapInfos.rxdata"))
info = infos[NEW] || Marshal.load(Marshal.dump(infos[SRC])).tap { |i| i.instance_variable_set(:@order, infos.values.map { |v| iv(v, :order) }.max + 1) }
info.instance_variable_set(:@name, "Route 2 House (Name Scribe)")
info.instance_variable_set(:@parent_id, ROUTE2)
infos[NEW] = info
File.binwrite("#{dir}/MapInfos.rxdata", Marshal.dump(infos))
puts "done"
