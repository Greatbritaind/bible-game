# Britain's new synagogue back wall (Dec 15): no stairs up, a row of small cabinets along the wall and
# the storage cabinet. She drew it in Magdala's synagogue (157); this copies it into Cana (96),
# Capernaum (81), Nazareth (121) and Nain (130), each in its own stone colour, removes the stairs
# event in all five, and deletes their upstairs rooms. Chorazin (77/83) keeps its upstairs.
# Each synagogue is the same layout in a different colour, so the colour swap for each one comes
# from comparing it with Nazareth's, tile by tile, before anything changes.
require_relative "stubs"
module GameData; class MapMetadata; end; end
D = "game/Data"; P = "game/PBS"
SRC = 157; REF = 121
TARGETS = [96, 81, 121, 130]
UP = { 157 => 158, 96 => 97, 81 => 82, 121 => 122, 130 => 131 }
X, Y = 7..15, 10..15            # the back wall area she redrew
KEEP = [1175, 1183, 1191, 1556, 1564]   # the storage cabinet and the small cabinets: never recoloured
mf = ->(n) { File.join(D, format("Map%03d.rxdata", n)) }
load = ->(n) { Marshal.load(File.binread(mf.(n))) }
cells = ->(m) { r = iv(iv(m, :data), :d); a = r.unpack("l<5"); [a[1], a[2], r.byteslice(20..).unpack("s<*")] }
w, h, src = cells.(load.(SRC))
_, _, ref = cells.(load.(REF))
TARGETS.each do |id|
  m = load.(id); tab = iv(m, :data); raw = iv(tab, :d); tw, th, d = cells.(m)
  raise "map #{id} is #{tw}x#{th}" unless [tw, th] == [w, h]
  # colour swap: for each Nazareth tile, the tile this synagogue has in the same spot
  votes = Hash.new { |hh, k| hh[k] = Hash.new(0) }
  ref.each_index { |i| votes[ref[i]][d[i]] += 1 if ref[i] != 0 && d[i] != 0 }
  swap = votes.transform_values { |v| v.max_by { |_, n| n }[0] }
  3.times { |z| Y.each { |y| X.each { |x| i = z * w * h + y * w + x; t = src[i]; d[i] = KEEP.include?(t) ? t : swap.fetch(t, t) } } }
  tab.instance_variable_set(:@d, raw.byteslice(0, 20) + d.pack("s<*"))
  File.binwrite(mf.(id), Marshal.dump(m))
  puts "map #{id}: back wall copied (#{swap.count { |k, v| k != v }} tiles recoloured)"
end
# no more stairs: remove the event that took you upstairs
UP.each do |down, upm|
  m = load.(down)
  n = iv(m, :events).reject! { |_, e| iv(e, :pages).any? { |pg| iv(pg, :list).any? { |c| iv(c, :code) == 201 && iv(c, :parameters)[1] == upm } } }
  File.binwrite(mf.(down), Marshal.dump(m))
  puts "map #{down}: stairs up removed" if n
end
# delete the upstairs rooms
infos = Marshal.load(File.binread(File.join(D, "MapInfos.rxdata")))
md = Marshal.load(File.binread(File.join(D, "map_metadata.dat"))) rescue nil
UP.each_value do |upm|
  infos.delete(upm); File.delete(mf.(upm)) if File.exist?(mf.(upm)); md&.delete(upm)
end
File.binwrite(File.join(D, "MapInfos.rxdata"), Marshal.dump(infos))
File.binwrite(File.join(D, "map_metadata.dat"), Marshal.dump(md)) if md
pf = File.join(P, "map_metadata.txt"); s = File.read(pf, encoding: "bom|utf-8")
UP.each_value { |upm| s = s.sub(/#-+\r?\n\[#{format('%03d', upm)}\][^\n]*\n(?:(?!\[|#-).*\n?)*/, "") }
File.write(pf, "﻿" + s)
puts "deleted upstairs maps #{UP.values.sort.join(', ')}"
