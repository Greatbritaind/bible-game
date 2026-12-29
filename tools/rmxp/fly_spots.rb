# Fly spots for Galilee towns that didn't have one (Britain asked, Dec 29): Nazareth lands in front of the
# Seal House, Nain in front of the synagogue. Sets them in town_map.dat and PBS/town_map.txt. Re-runnable.
require_relative "stubs"
module GameData; class TownMap; end; end
SPOTS = { "Nazareth" => [112, 27, 22], "Nain" => [126, 10, 18] }
f = "game/Data/town_map.dat"; tm = Marshal.load(File.binread(f))
reg = tm[2]; pts = reg.is_a?(Hash) ? reg[:point] : iv(reg, :point)
SPOTS.each { |name, (mid, x, y)| pts.each { |p| p[4], p[5], p[6] = mid, x, y if p[2] == name } }
File.binwrite(f, Marshal.dump(tm))
pf = "game/PBS/town_map.txt"; tx = File.binread(pf).force_encoding("UTF-8")
SPOTS.each { |name, (mid, x, y)| tx.gsub!(/^Point = (\d+),(\d+),#{name}(,[^,\r\n]*)?(,[^\r\n]*)?$/) { "Point = #{$1},#{$2},#{name},,#{mid},#{x},#{y}" } }
File.binwrite(pf, tx)
puts pts.select { |p| SPOTS.key?(p[2]) }.inspect
