# Wolves village (map 137): the house doors get the door picture back so they swing open when you
# go in (the sound played but nothing moved). Same as door_ev in wolves_village.rb, for the map as it
# is now (without rebuilding the village). Re-runnable. Usage: ruby tools/rmxp/wolves_door_pics.rb game/Data
require_relative "stubs.rb"
dir = ARGV[0] || "game/Data"
path = File.join(dir, "Map137.rxdata")
m = Marshal.load(File.binread(path))
n = 0
iv(m, :events).each_value do |e|
  name = iv(e, :name).to_s
  next unless name.start_with?("Door ") && !name.include?("Synagogue")
  iv(e, :pages).each { |pg| iv(pg, :graphic).instance_variable_set(:@character_name, "doors10"); n += 1 }
end
File.binwrite(path, Marshal.dump(m))
sys = Marshal.load(File.binread(File.join(dir, "System.rxdata")))
sys.instance_variable_set(:@magic_number, iv(sys, :magic_number) + 1)
File.binwrite(File.join(dir, "System.rxdata"), Marshal.dump(sys))
puts "door pages: #{n}"
