# encoding: utf-8
# Capernaum's north building (the fishing guild, the 3rd seal) isn't built inside yet. Its door
# (map 42, event "North door left" at 44,12) used to send players to a placeholder spot on a Cana
# roof. Now it's locked: a short message and the player steps back. Re-runnable.
# When the guild's inside exists, point this door's page 1 at it again.
require_relative 'stubs'
require_relative 'lib'
m = load_map(42)
door = iv(m, :events).values.find { |e| iv(e, :name) == "North door left" } or abort "no door"
pg = iv(door, :pages)[0]
setv(pg, list: [cmd(101, 0, ["The doors are locked."]), cmd(101, 0, ["The fishing guild isn't open yet."]),
                 cmd(355, 0, ["$game_player.turn_down; $game_player.move_down"]), cmd(0, 0, [])])
soldier = iv(m, :events)[1]
iv(iv(soldier, :pages)[0], :list).each do |c|
  ps = iv(c, :parameters)
  ps[0] = "\\bSoldier: The guild hall is still closed." if iv(c, :code) == 101 && ps[0].to_s.include?("ready for you")
end
File.binwrite('game/Data/Map042.rxdata', Marshal.dump(m))
puts "Capernaum guild door locked"
