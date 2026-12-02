# Cana Game Corner (map 124; door ev11 on Cana, the house with the sign; built as the Capernaum Game Corner): a quiz parchment at each seat, the Seller and the Trader behind the
# counter, and the exit door that stays shut while the teacher has the class there.
# Usage: ruby tools/rmxp/game_corner_seats.rb game   (safe to run again: it replaces its own parchments)
require_relative "stubs.rb"
game = ARGV[0] or abort "usage: game_corner_seats.rb GAME_DIR"
f = File.join(game, "Data/Map124.rxdata")
m = Marshal.load(File.binread(f))
evs = iv(m, :events)

cmd = lambda do |proto, code, indent, params|
  c = Marshal.load(Marshal.dump(proto))
  c.instance_variable_set(:@code, code)
  c.instance_variable_set(:@indent, indent)
  c.instance_variable_set(:@parameters, params)
  c
end
seller = evs.values.find { |e| iv(e, :name) =~ /Seller/ }   # gone since the Tailor took his spot (tools/rmxp/tailor.rb)
trader = evs.values.find { |e| iv(e, :name) =~ /Trader/ } or abort "no Trader"
exit_ev = evs.values.find { |e| iv(e, :name) == "Exit" } or abort "no Exit"
proto = iv(iv(seller, :pages)[0], :list)[0]

set_script = lambda do |e, script|
  iv(e, :pages).each { |pg| pg.instance_variable_set(:@list, [cmd.(proto, 355, 0, [script]), cmd.(proto, 0, 0, [])]) }
end
set_script.(seller, "RTJMP.gc_seller") if seller
set_script.(trader, "RTJMP.gc_trader")

# the door: if the class is locked in, say so and step back; otherwise leave as before
list = iv(iv(exit_ev, :pages)[0], :list)
unless iv(list[0], :code) == 111 && iv(list[0], :parameters)[1].to_s.include?("gc_locked")
  head = [
    cmd.(proto, 111, 0, [12, "RTJMP.gc_locked?"]),
    cmd.(proto, 355, 1, ["RTJMP.gc_locked_note"]),
    cmd.(proto, 115, 1, []),
    cmd.(proto, 0, 1, []),
    cmd.(proto, 412, 0, []),
  ]
  list.unshift(*head)
end

# parchments: one on the table in front of each chair (tables along both walls)
evs.delete_if { |_, e| iv(e, :name).to_s.start_with?("Parchment") }
seats = (4..10).map { |y| [2, y, "left"] } + (4..10).map { |y| [16, y, "right"] }
seats.each_with_index do |(x, y, side), i|
  e = Marshal.load(Marshal.dump(seller))
  id = (evs.keys.max || 0) + 1
  e.instance_variable_set(:@id, id)
  e.instance_variable_set(:@name, "Parchment #{i + 1} (#{side})")
  e.instance_variable_set(:@x, x)
  e.instance_variable_set(:@y, y)
  pg = Marshal.load(Marshal.dump(iv(e, :pages)[0]))
  g = iv(pg, :graphic)
  g.instance_variable_set(:@character_name, "")
  g.instance_variable_set(:@tile_id, 0)
  pg.instance_variable_set(:@move_type, 0)
  pg.instance_variable_set(:@step_anime, false)
  pg.instance_variable_set(:@direction_fix, true)
  pg.instance_variable_set(:@through, false)
  pg.instance_variable_set(:@trigger, 0)
  pg.instance_variable_set(:@list, [cmd.(proto, 355, 0, ["RTJMP.gc_seat"]), cmd.(proto, 0, 0, [])])
  e.instance_variable_set(:@pages, [pg])
  evs[id] = e
end
File.binwrite(f, Marshal.dump(m))
sysf = File.join(game, "Data/System.rxdata")
s = Marshal.load(File.binread(sysf))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite(sysf, Marshal.dump(s))
puts "Seller ev#{seller && iv(seller, :id)}, Trader ev#{iv(trader, :id)}, door ev#{iv(exit_ev, :id)}, #{seats.size} parchments"
