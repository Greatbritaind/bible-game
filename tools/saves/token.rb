# ruby tools/saves/token.rb IN.rxdata OUT.rxdata
# Adds the Contestant's Token (stadium, Tiberias) to a save's key items, for testing the guard and the field.
require_relative "load"
s = load_save(ARGV[0])
keys = s[:bag].instance_variable_get(:@pockets)[8]
keys << [:CONTESTTOKEN, 1] unless keys.any? { |a| a[0] == :CONTESTTOKEN }
File.binwrite(ARGV[1], Marshal.dump(s))
puts "key items: #{keys.map(&:first).join(' ')}"
