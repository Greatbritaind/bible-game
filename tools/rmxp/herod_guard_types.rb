# Herod's low-level guards as trainer classes (Britain, Dec 24): Palace Guard (spear and round shield)
# and Sentry (the big one with crossed arms). Battle pictures are her 64x64 art doubled to 128x128
# (tools/rmxp/art/palace_guard_battle.png, sentry_battle.png). Settings copied from the Roman Soldier.
# Re-runnable.
require "open3"
require_relative "stubs"
require_relative "lib"
module GameData; class TrainerType; end; end
D = "game/Data"
TYPES = { "PALACEGUARD" => ["Palace Guard", "palace_guard_battle.png"], "SENTRY" => ["Sentry", "sentry_battle.png"] }
tt = Marshal.load(File.binread("#{D}/trainer_types.dat"))
pbs = "game/PBS/trainer_types.txt"
txt = File.read(pbs, encoding: "bom|utf-8")
base = txt[/\[ROMANSOLDIER\]\n(.*?)#-------------------------------\n/m, 1]
TYPES.each do |id, (name, art)|
  t = deep(tt[:ROMANSOLDIER]); t.instance_variable_set(:@id, id.to_sym); t.instance_variable_set(:@real_name, name); tt[id.to_sym] = t
  Open3.capture2("python3", "-c", "from PIL import Image\nImage.open('tools/rmxp/art/#{art}').convert('RGBA').resize((128,128),Image.NEAREST).save('game/Graphics/Trainers/#{id}.png')")
  next if txt.include?("[#{id}]\n")
  txt = txt.sub("[ROMANSOLDIER]\n", "[#{id}]\n" + base.sub("Name = Roman Soldier", "Name = #{name}") + "#-------------------------------\n[ROMANSOLDIER]\n")
end
File.binwrite("#{D}/trainer_types.dat", Marshal.dump(tt))
File.write(pbs, "\uFEFF" + txt)
s = Marshal.load(File.binread("#{D}/System.rxdata"))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite("#{D}/System.rxdata", Marshal.dump(s))
puts TYPES.keys.map { |k| "#{k}: #{iv(tt[k.to_sym], :real_name)}" }
