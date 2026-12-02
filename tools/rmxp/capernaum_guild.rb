# encoding: utf-8
# Capernaum's fishing guild (3rd seal), for now a copy of the Cana Seal House (map 89) with no one
# inside: map 135, "Capernaum Guild". Capernaum's north door (44,12) leads in; its exit leads back
# out to just below that door. Re-runnable (rebuilds map 135 from map 89).
require_relative 'stubs'
require_relative 'lib'
module GameData; class MapMetadata; end; end
NEW, SRC, CAP = 135, 89, 42
m = load_map(SRC)
evs = iv(m, :events)
exit_ev = evs.values.find { |e| iv(e, :name) == "Exit" } or abort "no exit"
evs.clear
iv(iv(exit_ev, :pages)[0], :list).each { |c| iv(c, :parameters).replace([0, CAP, 44, 13, 2, 1]) if iv(c, :code) == 201 }
setv(exit_ev, id: 1)
evs[1] = exit_ev
File.binwrite(format('game/Data/Map%03d.rxdata', NEW), Marshal.dump(m))

cap = load_map(CAP)
door = iv(cap, :events).values.find { |e| iv(e, :name) == "North door left" } or abort "no door"
src_door = iv(load_map(86), :events).values.find { |e| iv(iv(e, :pages)[0], :list).any? { |c| iv(c, :code) == 201 && iv(c, :parameters)[1] == SRC } }
pg = deep(iv(src_door, :pages)[0])   # Cana's door into its Seal House: door sound, fade, in
iv(pg, :list).each { |c| iv(c, :parameters).replace([0, NEW, 9, 19, 8, 1]) if iv(c, :code) == 201 }
iv(door, :pages)[0] = pg
File.binwrite(format('game/Data/Map%03d.rxdata', CAP), Marshal.dump(cap))

infos = Marshal.load(File.binread('game/Data/MapInfos.rxdata'))
info = infos[NEW] || deep(infos[SRC]).tap { |i| setv(i, order: infos.values.map { |v| iv(v, :order) }.max + 1) }
setv(info, name: "Capernaum Guild", parent_id: CAP)
infos[NEW] = info
File.binwrite('game/Data/MapInfos.rxdata', Marshal.dump(infos))

md = Marshal.load(File.binread('game/Data/map_metadata.dat'))
x = deep(md[SRC]); setv(x, id: NEW, real_name: "Capernaum Guild")
x.instance_variable_set(:@town_map_position, md[CAP].instance_variable_get(:@town_map_position)) if md[CAP]
md[NEW] = x
File.binwrite('game/Data/map_metadata.dat', Marshal.dump(md))
pbs = 'game/PBS/map_metadata.txt'
t = File.read(pbs, encoding: "bom|utf-8").sub(/#-+\n\[135\][^\[]*/m, "")
pos = md[NEW].instance_variable_get(:@town_map_position)
t = t.rstrip + "\n#-------------------------------\n[135]   # Capernaum Guild\n" + (pos ? "MapPosition = #{pos.join(',')}\n" : "")
File.write(pbs, "﻿" + t)
puts "Capernaum Guild (map 135): empty copy of the Cana Seal House, linked to Capernaum's north door"
