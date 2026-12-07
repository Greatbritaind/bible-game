# encoding: utf-8
# The Game Corner moves into Britain's Bet Midrash (Dec 6 2026). He drew the room as a new map (153,
# "Bet Midrash"): bookshelves, counters on both sides, six study tables with scrolls and stools.
# This puts his tiles into the Game Corner's own map (124), so everything that sends students there
# (class games, the teacher's page, Cana's door) keeps working, and moves the room's events:
#   - "Parchment 1..18": the scrolls on the six tables (sit on a stool, face the table, press A)
#   - the Game Corner Trader behind the left counter, the Tailor behind the right one
#   - the Storage box at the middle bookshelf
#   - the Exit on the door mat at the bottom (stepping on it leaves, unless the class is held here)
# Then the draft map (153) is removed, so there's one copy to edit (map 124 in the editor).
# Usage: ruby tools/rmxp/bet_midrash.rb   (only once: after that, edit map 124)
require_relative 'stubs'
require_relative 'lib'
module GameData; class MapMetadata; end; end

GCM, DRAFT, CANA = 124, 153, 86
gc = load_map(GCM)
src = load_map(DRAFT)
setv(gc, data: deep(iv(src, :data)), width: iv(src, :width), height: iv(src, :height), tileset_id: iv(src, :tileset_id))

ev = iv(gc, :events)
by = ->(name) { ev.values.find { |e| iv(e, :name) == name } }
exit_ev = by.("Exit")
trader = by.("Game Corner Trader")
tailor = by.("Tailor")
box = by.("Storage box")
parch = ev.values.select { |e| iv(e, :name) =~ /\AParchment/ }.sort_by { |e| iv(e, :id) }
raise "missing events" unless exit_ev && trader && tailor && box && parch.any?

out = {}
nid = 0
put = ->(e, name, x, y) { nid += 1; setv(e, id: nid, name: name, x: x, y: y); out[nid] = e }
# the door mat (8..10, 14): step on it to leave
[9, 8, 10].each_with_index { |x, i| put.(i.zero? ? exit_ev : deep(exit_ev), "Exit", x, 14) }
put.(trader, "Game Corner Trader", 2, 3)
put.(tailor, "Tailor", 16, 3)
put.(box, "Storage box", 9, 3)
# the scrolls on the tables (table tops at rows 6 and 9; the stools are just below)
seats = []
[6, 9].each { |y| [3, 4, 5, 8, 9, 10, 13, 14, 15].each { |x| seats << [x, y] } }
seats.each_with_index do |(x, y), i|
  e = deep(parch[i % parch.length])
  put.(e, "Parchment #{i + 1}", x, y)
end
# (NPCs face down, toward the room)
[trader, tailor].each { |e| iv(e, :pages).each { |pg| setv(iv(pg, :graphic), direction: 2) } }
setv(gc, events: out)
File.binwrite(format('game/Data/Map%03d.rxdata', GCM), Marshal.dump(gc))

# Cana's door: arrive just above the mat, facing up
cana = load_map(CANA)
iv(cana, :events).each_value do |e|
  iv(e, :pages).each do |pg|
    iv(pg, :list).each do |c|
      pr = iv(c, :parameters)
      pr[2], pr[3], pr[4] = 9, 13, 8 if iv(c, :code) == 201 && pr[0] == 0 && pr[1] == GCM
    end
  end
end
File.binwrite(format('game/Data/Map%03d.rxdata', CANA), Marshal.dump(cana))

# the draft map goes (the Game Corner is the one to edit now)
infos = Marshal.load(File.binread('game/Data/MapInfos.rxdata'))
infos.delete(DRAFT)
File.binwrite('game/Data/MapInfos.rxdata', Marshal.dump(infos))
md = Marshal.load(File.binread('game/Data/map_metadata.dat'))
md.delete(DRAFT)
File.binwrite('game/Data/map_metadata.dat', Marshal.dump(md))
File.delete(format('game/Data/Map%03d.rxdata', DRAFT)) if File.exist?(format('game/Data/Map%03d.rxdata', DRAFT))
pbs = 'game/PBS/map_metadata.txt'
txt = File.read(pbs, encoding: "bom|utf-8")
txt = txt.sub(/#-+\n\[#{DRAFT}\][^\[]*?(?=#-|\z)/m, "")
File.write(pbs, "﻿" + txt)

sf = 'game/Data/System.rxdata'
sys = Marshal.load(File.binread(sf))
sys.instance_variable_set(:@magic_number, iv(sys, :magic_number) + 1)
File.binwrite(sf, Marshal.dump(sys))
puts "Game Corner (124) is now the Bet Midrash: #{out.size} events, #{seats.size} seats"
