# Battle positions for Nickit, Thievul and Sylveon (they had none): PBS and the compiled species_metrics.dat.
# Usage: ruby tools/sprites/nickit_metrics.rb GAME_DIR   (re-runnable)
class Object; def self.const_missing(n) = const_set(n, Class.new); end
module GameData; class SpeciesMetrics; end; end
game = ARGV[0] || "game"
NEW = { NICKIT: [[0, 0], [0, 19], 2], THIEVUL: [[0, 0], [0, 18], 3], SYLVEON: [[0, 0], [0, 21], 2] }
dat = File.join(game, "Data/species_metrics.dat")
d = Marshal.load(File.binread(dat))
tmpl = d[:VULPIX]
NEW.each do |sp, (bk, fr, sh)|
  m = Marshal.load(Marshal.dump(tmpl))
  { id: sp, species: sp, form: 0, back_sprite: bk, front_sprite: fr, front_sprite_altitude: 0, shadow_x: 0, shadow_size: sh, pbs_file_suffix: "" }
    .each { |k, v| m.instance_variable_set(:"@#{k}", v) }
  d[sp] = m
end
File.binwrite(dat, Marshal.dump(d))
pbs = File.join(game, "PBS/pokemon_metrics.txt")
txt = File.read(pbs, encoding: "bom|utf-8")
bom = File.binread(pbs).start_with?("\xEF\xBB\xBF".b)
NEW.each do |sp, (bk, fr, sh)|
  txt = txt.sub(/#-+\n\[#{sp}\]\n[^\[]*/m, "")
  txt = txt.rstrip + "\n#-------------------------------\n[#{sp}]\nBackSprite = #{bk.join(',')}\nFrontSprite = #{fr.join(',')}\nShadowX = 0\nShadowSize = #{sh}\n"
end
File.write(pbs, (bom ? "﻿" : "") + txt)
puts "done"
