# Capernaum Guild (map 135): you come in standing on the doormat (10,20), like every other
# building, and leave by stepping down off it (exit at 10,21). Re-runnable.
require_relative "stubs.rb"
cap_f = "game/Data/Map042.rxdata"
cap = Marshal.load(File.binread(cap_f))
iv(cap, :events).each_value do |e|
  iv(e, :pages).each do |pg|
    iv(pg, :list).each do |c|
      next unless iv(c, :code) == 201 && iv(c, :parameters)[1] == 135
      iv(c, :parameters)[2, 2] = [10, 20]
    end
  end
end
File.binwrite(cap_f, Marshal.dump(cap))
f = "game/Data/Map135.rxdata"
m = Marshal.load(File.binread(f))
ex = iv(m, :events).values.find { |e| iv(e, :name) == "Exit" }
ex.instance_variable_set(:@x, 10)
ex.instance_variable_set(:@y, 21)
File.binwrite(f, Marshal.dump(m))
puts "Capernaum north door -> 135 (10,20); guild exit at (10,21)"
