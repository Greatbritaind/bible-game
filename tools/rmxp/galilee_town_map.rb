# The Town Map becomes Galilee (Britain, Dec 26): her zoomed map with the Sea of Galilee on the right
# (tools/rmxp/art/galilee_town_map.png -> Graphics/UI/Town Map/mapRegion2.png), region 2 renamed
# "Galilee", every square named to match her dots and routes, lake squares named "Sea of Galilee",
# fly spots kept, and every Galilee map (and the rooms inside it) moved to its new square.
# Judea (Jerusalem, Bethlehem, Bethany) comes off this map; it will be its own region later.
# Re-runnable.
require "json"
require "fileutils"
require_relative "stubs"
module GameData; class TownMap; end; class MapMetadata; end; end
D = "game/Data"; P = "game/PBS"
FileUtils.cp("tools/rmxp/art/galilee_town_map.png", "game/Graphics/UI/Town Map/mapRegion2.png")
FLY = { "Chorazin" => [48, 24, 26], "Capernaum" => [42, 14, 14], "Cana" => [86, 48, 18], "Magdala" => [156, 22, 16] }
POI = { "Capernaum" => "Sea of Galilee" }
SQ = { "Chorazin" => [[16, 3]], "Route 1" => [[16, 4], [16, 5], [16, 6]], "Capernaum" => [[16, 7]], "Route 5" => [[17, 7]],
       "Sea of Galilee" => [[18, 7], [18, 8], [18, 9], [18, 10], [17, 10], [18, 11]], "Route 6" => [[17, 11]], "Magdala" => [[17, 12]],
       "Route 7" => [[17, 13], [17, 14]], "Tiberias" => [[17, 15]],
       "Route 2" => [[16, 8], [16, 9], [15, 9], [14, 9], [12, 9]], "Arbel Forest" => [[13, 9]], "Cana" => [[11, 9]],
       "Route 3" => [[10, 9], [10, 10], [10, 11], [10, 12]], "Nazareth" => [[10, 13]], "Route 4" => [[10, 14], [11, 14], [12, 14]],
       "Nain" => [[13, 14]], "Tabor Trail" => [[13, 10], [13, 11], [13, 12], [13, 13]] }
taken = SQ.values.flatten(1)
JSON.parse(File.read("/tmp/lake.json")).each { |x, y| SQ["Sea of Galilee"] << [x, y] unless taken.include?([x, y]) }
points = SQ.flat_map { |n, sqs| sqs.map { |x, y| [x, y, n, POI[n], *(FLY[n] || [nil, nil, nil]), nil] } }
tm = Marshal.load(File.binread("#{D}/town_map.dat"))
tm[2].instance_variable_set(:@real_name, "Galilee"); tm[2].instance_variable_set(:@point, points)
File.binwrite("#{D}/town_map.dat", Marshal.dump(tm))
s = File.read("#{P}/town_map.txt", encoding: "bom|utf-8")
block = "[2]\nName = Galilee\nFilename = mapRegion2.png\n" + points.map { |q| "Point = " + q[0, 7].map(&:to_s).join(",").sub(/,+\z/, "") + "\n" }.join
s = s.sub(/^\[2\]\n.*?(?=^#-|\z)/m, block)
File.write("#{P}/town_map.txt", "\uFEFF" + s)

# every Galilee map, and everything inside it, sits on its town's or route's square
TOP = { 48 => [16, 3], 78 => [16, 5], 42 => [16, 7], 85 => [16, 8], 84 => [13, 9], 86 => [11, 9], 111 => [10, 11], 112 => [10, 13],
        125 => [11, 14], 126 => [13, 14], 134 => [13, 12], 43 => [17, 7], 154 => [18, 9], 155 => [17, 11], 156 => [17, 12],
        170 => [17, 13], 172 => [17, 15] }
OLD = { [16, 1] => [16, 3], [16, 2] => [16, 5], [16, 3] => [16, 7], [16, 4] => [16, 8], [15, 5] => [13, 9], [13, 5] => [11, 9],
        [17, 3] => [17, 7], [17, 4] => [18, 9], [17, 5] => [17, 12] }      # for the class game maps that point at a town
infos = Marshal.load(File.binread("#{D}/MapInfos.rxdata"))
parent = ->(id) { iv(infos[id], :parent_id) }
pos = {}
infos.each_key do |id|
  a = id; a = parent.(a) while a && a != 0 && !TOP[a] && a != 153
  pos[id] = TOP[a] if a && TOP[a]
end
md = Marshal.load(File.binread("#{D}/map_metadata.dat"))
md.each do |id, m|
  cur = iv(m, :town_map_position)
  if pos[id] then m.instance_variable_set(:@town_map_position, [2, *pos[id]])
  elsif cur && cur[0] == 2 && OLD[cur[1, 2]] then m.instance_variable_set(:@town_map_position, [2, *OLD[cur[1, 2]]])
  end
end
missing = pos.keys - md.keys
# rooms with no metadata yet get a plain entry (like Cana House 1's) so the Town Map knows where they are
missing.each do |id|
  e = Marshal.load(Marshal.dump(md[98]))
  { id: id, real_name: iv(infos[id], :name).to_s.dup.force_encoding("UTF-8"), town_map_position: [2, *pos[id]] }.each { |k, v| e.instance_variable_set(:"@#{k}", v) }
  md[id] = e
end
File.binwrite("#{D}/map_metadata.dat", Marshal.dump(md))
pf = "#{P}/map_metadata.txt"; t = File.read(pf, encoding: "bom|utf-8")
t = t.gsub(/^\[(\d+)\][^\n]*\n(?:(?!^\[|^#-).*\n?)*/) do |blk|
  id = $1.to_i; m = md[id]; tp = m && iv(m, :town_map_position)
  next blk unless tp && tp[0] == 2
  line = "MapPosition = #{tp.join(',')}\n"
  blk =~ /^MapPosition = .*\n/ ? blk.sub(/^MapPosition = .*\n/, line) : blk.sub(/\A([^\n]*\n(?:Name = [^\n]*\n)?)/) { $1 + line }
end
missing.sort.each do |id|
  next if t =~ /^\[#{format('%03d', id)}\]/
  t = t.rstrip + "\n#-------------------------------\n[#{format('%03d', id)}]   # #{iv(md[id], :real_name)}\nMapPosition = #{iv(md[id], :town_map_position).join(',')}\n"
end
File.write(pf, "\uFEFF" + t)
sf = "#{D}/System.rxdata"; sys = Marshal.load(File.binread(sf))
sys.instance_variable_set(:@magic_number, iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "Galilee town map: #{points.size} squares; #{pos.size} maps placed#{missing.empty? ? '' : "; new metadata for #{missing.sort.inspect}"}"
