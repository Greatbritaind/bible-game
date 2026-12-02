# Route 3 cave mouth (map 111, event 9 at 15,37) and its way back from the Nazareth Caves (map 120).
# The mouth has no door graphic, so the player steps onto it, and the door-style "walk one step up"
# then put them on top of the cliff (15,36). The way back also landed there, walled in.
# Fix: no extra step on the way in; come back out just below the mouth, facing down.
require_relative 'stubs'
require_relative 'lib'
r3 = load_map(111)
ev = iv(r3, :events)[9]
list = iv(iv(ev, :pages)[0], :list)
i = list.index { |c| iv(c, :code) == 209 && iv(c, :parameters)[0] == -1 }
if i
  j = i + 1
  j += 1 while iv(list[j], :code) == 509
  list.slice!(i, j - i)
  puts "removed the step up (#{j - i} commands)"
end
File.binwrite('game/Data/Map111.rxdata', Marshal.dump(r3))

cave = load_map(120)
iv(cave, :events).each_value do |e|
  next unless iv(e, :name) == "Exit to Route 3"
  iv(e, :pages).each do |pg|
    iv(pg, :list).each do |c|
      next unless iv(c, :code) == 201
      ps = iv(c, :parameters)
      ps[2], ps[3], ps[4] = 15, 38, 2
      puts "exit now #{ps.inspect}"
    end
  end
end
File.binwrite('game/Data/Map120.rxdata', Marshal.dump(cave))
