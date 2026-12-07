# Britain's ball list (Dec 7 2026): keep Poké, Great, Ultra, Master, Net, Lure and Lamp (the Dusk Ball,
# renamed); the other balls stop turning up (shops, the apricorn maker, gift Pokémon, a trainer).
# The removed balls stay defined (old saves can have Pokémon in them); src/ruby/multiplayer.rb swaps any
# left in a bag for a kept one and drops the Premier Ball bonus. Re-runnable.
require_relative 'stubs'
require_relative 'lib'
module GameData; class Item; end; class Trainer; end; end
RETIRED = { LEVELBALL: :POKEBALL, MOONBALL: :POKEBALL, FRIENDBALL: :POKEBALL, LOVEBALL: :POKEBALL, FASTBALL: :POKEBALL,
            HEAVYBALL: :POKEBALL, LUXURYBALL: :POKEBALL, CHERISHBALL: :POKEBALL, TIMERBALL: :GREATBALL, REPEATBALL: :GREATBALL }
LAMP_DESC = "A clay ball shaped like an oil lamp. It works better at night and in dark places like caves."
# items: the Lamp Ball
pbs = 'game/PBS/items.txt'
t = File.read(pbs, encoding: "bom|utf-8")
t = t.sub(/\[DUSKBALL\]\r?\nName = [^\r\n]*\r?\nNamePlural = [^\r\n]*(\r?\n)/) { "[DUSKBALL]#{$1}Name = Lamp Ball#{$1}NamePlural = Lamp Balls#{$1}" }
t = t.sub(/(\[DUSKBALL\]\r?\n(?:.*\n)*?)Description = [^\r\n]*/) { "#{$1}Description = #{LAMP_DESC}" }
File.write(pbs, "﻿" + t)
dat = 'game/Data/items.dat'
d = Marshal.load(File.binread(dat))
it = d[:DUSKBALL]
setv(it, real_name: "Lamp Ball", real_name_plural: "Lamp Balls", real_description: LAMP_DESC)
it.instance_variable_set(:@real_portion_name, nil) if it.instance_variable_defined?(:@real_portion_name)
File.binwrite(dat, Marshal.dump(d))
puts "Dusk Ball -> Lamp Ball"
# the trainer's Onix (PBS and data)
tp = 'game/PBS/trainers.txt'
tt = File.read(tp, encoding: "bom|utf-8"); n = tt.scan(/Ball = (#{RETIRED.keys.join("|")})/).size
File.write(tp, (tt.start_with?("﻿") ? "" : "﻿") + tt.gsub(/Ball = (#{RETIRED.keys.join("|")})/) { "Ball = #{RETIRED[$1.to_sym]}" })
td = 'game/Data/trainers.dat'
tr = Marshal.load(File.binread(td)); m = 0
tr.each_value { |x| (iv(x, :pokemon) || []).each { |pk| if RETIRED.key?(pk[:poke_ball]) then pk[:poke_ball] = RETIRED[pk[:poke_ball]]; m += 1 end } }
File.binwrite(td, Marshal.dump(tr))
puts "trainers: #{n} in PBS, #{m} in data -> kept balls"
# map events: the script lines that name a removed ball
fixes = 0
Dir['game/Data/Map[0-9]*.rxdata'].each do |f|
  mp = Marshal.load(File.binread(f)); ch = false
  iv(mp, :events).each_value do |e|
    iv(e, :pages).each do |pg|
      list = iv(pg, :list)
      list.reject! do |c|
        s = iv(c, :parameters)[0]
        next false unless [355, 655].include?(iv(c, :code)) && s.is_a?(String)
        if s =~ /\AsetPrice\(:(#{RETIRED.keys.join("|")}),/ then ch = true; fixes += 1; next true end
        if s.strip =~ /\A:(TIMERBALL|REPEATBALL)[, :A-Z]*\z/ then ch = true; fixes += 1; next true end   # (a mart line with only those)
        ns = s.gsub(/:(#{RETIRED.keys.join("|")})\b/) { ":#{RETIRED[$1.to_sym]}" }
        if ns != s then iv(c, :parameters)[0] = ns; ch = true; fixes += 1 end
        false
      end
    end
  end
  File.binwrite(f, Marshal.dump(mp)) if ch
end
puts "map event lines fixed: #{fixes}"
