# Britain's Town Map (Dec 14): the yellow-and-orange Judea map again, with Magdala (17,5) south of
# Capernaum and the Tabor Trail drawn from Route 2 down to Nain. Adds those squares. Re-runnable.
module GameData; class TownMap; end; end
f = 'game/Data/town_map.dat'
d = Marshal.load(File.binread(f))
pts = d[2].instance_variable_get(:@point)
add = [[17, 5, "Magdala"], [17, 4, "Route 5"], [15, 6, "Tabor Trail"], [15, 7, "Tabor Trail"]]
add.each do |x, y, n|
  pts.reject! { |q| q[0] == x && q[1] == y }
  pts << [x, y, n, nil, nil, nil, nil, nil]
end
File.binwrite(f, Marshal.dump(d))
pbs = 'game/PBS/town_map.txt'
t = File.read(pbs, encoding: "bom|utf-8")
add.each do |x, y, n|
  t = t.gsub(/^Point = #{x},#{y},.*\n/, "")
  t = t.sub(/(\[2\][^\[]*?)(\z|#-)/m) { "#{$1.rstrip}\nPoint = #{x},#{y},#{n}\n#{$2}" }
end
File.write(pbs, t)
puts pts.map { |q| q[0, 3].join(",") }.join(" | ")
