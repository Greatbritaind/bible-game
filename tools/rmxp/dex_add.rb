# Adds Pokémon to the end of the main regional Pokédex (dex 0), in PBS and Data, keeping everyone's
# numbers. Re-runnable (skips any already in it). Usage: ruby tools/rmxp/dex_add.rb SPECIES...
# (Dec 7 2026: MARACTUS NINCADA NINJASK SHEDINJA SHUPPET BANETTE)
module GameData; class Species; end; end
add = ARGV.map { |s| s.upcase.to_sym }
sp = Marshal.load(File.binread('game/Data/species.dat'))
add.each { |s| abort "#{s} isn't in the game's Pokémon data" unless sp.key?(s) }
dat = 'game/Data/regional_dexes.dat'
dexes = Marshal.load(File.binread(dat))
new = add.reject { |s| dexes[0].include?(s) }
dexes[0].concat(new)
File.binwrite(dat, Marshal.dump(dexes))
pbs = 'game/PBS/regional_dexes.txt'
t = File.read(pbs, encoding: "bom|utf-8")
sec0, rest = t.split(/^#-+\n\[1\]/, 2)
sec0 = sec0.rstrip + "\n" + new.map(&:to_s).each_slice(8).map { |l| l.join(",") }.join("\n") + "\n" unless new.empty?
File.write(pbs, "﻿" + sec0 + "#-------------------------------\n[1]" + rest)
puts "dex 0: +#{new.join(', ')} (#{dexes[0].size} Pokémon; #{new.empty? ? 'none new' : "now ##{dexes[0].size - new.size + 1}-#{dexes[0].size}"})"
