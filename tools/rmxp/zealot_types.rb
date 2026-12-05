# Two more Zealot trainer classes (walking pictures: tools/sprites/zealot_new.py), plus every person on
# the Hideout Cave floors becomes a Zealot (it's their guarded hideout). Re-runnable.
require "fileutils"
require_relative "stubs"
require_relative "lib"
module GameData; class TrainerType; end; end
D = "game/Data"
tt = Marshal.load(File.binread("#{D}/trainer_types.dat"))
pbs = "game/PBS/trainer_types.txt"
txt = File.read(pbs, encoding: "bom|utf-8")
{ "ZEALOT2" => [:ZEALOT, "Male"], "ZEALOTW2" => [:ZEALOTW, "Female"] }.each do |id, (base, gender)|
  t = deep(tt[base]); t.instance_variable_set(:@id, id.to_sym); tt[id.to_sym] = t
  pic = "game/Graphics/Trainers/#{id}.png"
  FileUtils.cp("game/Graphics/Trainers/#{base}.png", pic) unless File.exist?(pic)   # (battle picture: the Zealot's until there's one of their own)
  next if txt.include?("[#{id}]\n")
  txt = txt.sub("[LEADER_Hannah]\n", "[#{id}]\nName = Zealot\nGender = #{gender}\nBaseMoney = 40\n#-------------------------------\n[LEADER_Hannah]\n")
end
File.binwrite("#{D}/trainer_types.dat", Marshal.dump(tt))
File.write(pbs, "﻿" + txt)
LOOKS = ["NPC Zealot", "NPC Zealot Woman 2", "NPC Zealot 2", "NPC Zealot Woman"]
[145, 147].each do |id|
  f = format("#{D}/Map%03d.rxdata", id); m = Marshal.load(File.binread(f)); n = 0
  iv(m, :events).values.sort_by { |e| iv(e, :id) }.each do |e|
    name = iv(e, :name)
    next unless name.start_with?("Trainer spot") || name == "Leader spot"
    look = name == "Leader spot" ? "NPC Zealot" : LOOKS[n % LOOKS.size]; n += 1 unless name == "Leader spot"
    iv(e, :pages).each { |pg| setv(iv(pg, :graphic), character_name: look) }
    puts "map #{id} #{name}: #{look}"
  end
  File.binwrite(f, Marshal.dump(m))
end
s = Marshal.load(File.binread("#{D}/System.rxdata"))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite("#{D}/System.rxdata", Marshal.dump(s))
