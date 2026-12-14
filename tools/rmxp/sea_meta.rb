# Metadata for the Sea of Galilee (map 154): outdoor, shows its name, Town Map square 17,4.
require_relative "stubs"
require_relative "lib"
module GameData; class MapMetadata; end; end
md = Marshal.load(File.binread('game/Data/map_metadata.dat'))
x = deep(md[43]); setv(x, id: 154, real_name: "Sea of Galilee", outdoor_map: true, announce_location: true, town_map_position: [2, 17, 4])
md[154] = x
File.binwrite('game/Data/map_metadata.dat', Marshal.dump(md))
pbs = 'game/PBS/map_metadata.txt'
txt = File.read(pbs, encoding: "bom|utf-8")
unless txt =~ /^\[154\]/
  txt = txt.rstrip + "\n#-------------------------------\n[154]   # Sea of Galilee\nName = Sea of Galilee\nOutdoor = true\nShowArea = true\nMapPosition = 2,17,4\n"
  File.write(pbs, "﻿" + txt + "\n")
end
p md[154].instance_variables.map { |v| [v, md[154].instance_variable_get(v)] }
