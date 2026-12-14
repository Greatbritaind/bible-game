# ruby tools/saves/all_badges.rb IN.rxdata OUT.rxdata
# Edits a save file directly (no game, no browser): all 8 badges, every HM item, every Fly spot.
require_relative "load"
s = load_save(ARGV[0])
s[:player].instance_variable_set(:@badges, [true] * 8)
items = load_save("game/Data/items.dat")
hms = items.values.select { |i| i.instance_variable_get(:@field_use) == 4 }.map { |i| i.instance_variable_get(:@id) }
pocket = s[:bag].instance_variable_get(:@pockets)[4]
hms.each { |h| pocket << [h, 1] unless pocket.any? { |a| a[0] == h } }
v = s[:global_metadata].instance_variable_get(:@visitedMaps)
load_save("game/Data/map_metadata.dat").each_value { |m| v[m.instance_variable_get(:@id)] = true if m.instance_variable_get(:@town_map_position) }
File.binwrite(ARGV[1], Marshal.dump(s))
puts "badges 8, HMs #{hms.join(' ')}"
