# Capernaum Guild (map 135): each trainer glances back and forth between the two directions
# that face the walkways (RTJ Trainer Look plugin), before and after the battle. Dan stands in
# a boat, so his name gets [boat]: he sees across water and doesn't row over. Re-runnable.
require_relative 'stubs'
f = 'game/Data/Map135.rxdata'
m = Marshal.load(File.binread(f))
LOOK = { "Abel" => [8, 6], "Mahlah" => [4, 2], "Dan" => [4, 2], "Uri" => [6, 2] }
BOAT = %w[Dan]
WAIT = 30
iv(m, :events).each_value do |e|
  key = LOOK.keys.find { |k| iv(e, :name)[/\bTrainer\(\d+\) #{k}\b/] } or next
  a, b = LOOK[key]
  name = iv(e, :name).sub(/\s*\[boat\]/i, "")
  name += " [boat]" if BOAT.include?(key)
  e.instance_variable_set(:@name, name)
  iv(e, :pages).each do |pg|
    iv(pg, :graphic).instance_variable_set(:@direction, a)
    pg.instance_variable_set(:@move_type, 3)
    route = iv(pg, :move_route)
    proto = iv(route, :list).first
    mk = ->(code, params) { c = proto.dup; c.instance_variable_set(:@code, code); c.instance_variable_set(:@parameters, params); c }
    route.instance_variable_set(:@list, [mk[45, ["rtj_glance(#{a}, #{b})"]], mk[15, [WAIT]], mk[0, []]])
    route.instance_variable_set(:@repeat, true)
    route.instance_variable_set(:@skippable, false)
  end
  puts "#{name}: looks #{a} / #{b}"
end
File.binwrite(f, Marshal.dump(m))
sf = 'game/Data/System.rxdata'
s = Marshal.load(File.binread(sf))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(s))
