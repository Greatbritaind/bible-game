# The Tabor Trail now comes up into Arbel Forest, not Route 2 (Britain, Dec 26: on the new Galilee
# map Nain's trail no longer lines up with Route 2). Arbel Forest's south gap (x 42-45) meets the
# Tabor Trail's north gap (x 27-30). Re-runnable.
D = "game/Data"; P = "game/PBS"
NEW = [84, "S", 15, 134, "N", 0]
c = Marshal.load(File.binread("#{D}/map_connections.dat"))
c.reject! { |x| (x[0] == 85 && x[3] == 134) || (x[0] == 84 && x[3] == 134) }
c << NEW
File.binwrite("#{D}/map_connections.dat", Marshal.dump(c))
f = "#{P}/map_connections.txt"; s = File.read(f, encoding: "bom|utf-8")
s = s.gsub(/^# Route 2 \(85\) - Tabor Trail \(134\)\n/, "").gsub(/^85,South,\d+,134,North,\d+\n/, "")
s = s.rstrip + "\n#-------------------------------\n# Arbel Forest (84) - Tabor Trail (134)\n84,South,15,134,North,0\n" unless s.include?("84,South,15,134,North,0")
File.write(f, "\uFEFF" + s)
puts "Arbel Forest -> Tabor Trail"
