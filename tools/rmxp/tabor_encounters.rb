# Tabor Trail (map 134) wild Pokémon: Mareep in the grass (not the shepherd's flock), and wolves
# and foxes. Usage: ruby tabor_encounters.rb GAME_DIR   (re-runnable)
require_relative "stubs.rb"
module GameData; class Encounter; end; end
game = ARGV[0]
MAP = 134
LAND = [[25, :MAREEP, 19, 21], [20, :POOCHYENA, 19, 21], [20, :VULPIX, 19, 21],
        [10, :PIDGEOTTO, 19, 22], [8, :FLAAFFY, 20, 22], [12, :ZORUA, 20, 22], [5, :MIGHTYENA, 21, 22]]   # (no Nickit: the game has no pictures for it)

pbs = File.join(game, "PBS/encounters.txt")
raw = File.binread(pbs); bom = raw.start_with?("\xEF\xBB\xBF".b)
txt = File.read(pbs, encoding: "bom|utf-8")
line = ->(e) { "    #{e[0]},#{e[1]},#{e[2]},#{e[3]}" }
block = "#-------------------------------\n[#{format('%03d', MAP)}] # Tabor Trail\nLand,21\n" + LAND.map(&line).join("\n") + "\n"
txt = txt.sub(/#-+\n\[#{format('%03d', MAP)}\][^\[]*/m, "")
File.write(pbs, (bom ? "﻿" : "") + txt.rstrip + "\n" + block)

dat = File.join(game, "Data/encounters.dat")
d = Marshal.load(File.binread(dat))
e = GameData::Encounter.allocate
key = :"#{MAP}_0"
{ id: key, map: MAP, version: 0, step_chances: { Land: 21 }, types: { Land: LAND }, pbs_file_suffix: "" }
  .each { |k, v| e.instance_variable_set(:"@#{k}", v) }
d[key] = e
File.binwrite(dat, Marshal.dump(d))
puts "Tabor Trail: #{LAND.size} wild Pokémon"
