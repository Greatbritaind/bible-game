# Starts "The Zealots" (Story tab) the first time Ezer and Tova stop the player at Arbel Forest.
# Usage: ruby zealots_quest.rb DATA_DIR
require_relative "stubs.rb"
dir = ARGV[0]
sys_path = File.join(dir, "System.rxdata")
sys = Marshal.load(File.binread(sys_path))
sws = iv(sys, :switches)
raise "Switch 72 in use: #{sws[72]}" unless sws[72].to_s.empty? || sws[72] == "Zealots quest"
sws[72] = "Zealots quest"
File.binwrite(sys_path, Marshal.dump(sys))
path = File.join(dir, "Map084.rxdata")
m = Marshal.load(File.binread(path))
list = iv(iv(iv(m, :events)[9], :pages)[0], :list)
unless list.any? { |c| iv(c, :code) == 355 && iv(c, :parameters)[0].to_s.include?(":ZEALOTS") }
  i = list.index { |c| iv(c, :code) == 101 && iv(c, :parameters)[0].include?("Whose side are you on") } or raise "Ezer's line not found"
  c = RPG::EventCommand.new
  { code: 355, indent: 0, parameters: ["pbQuestStart(:ZEALOTS)"] }.each { |k, v| c.instance_variable_set(:"@#{k}", v) }
  list.insert(i + 1, c)
end
File.binwrite(path, Marshal.dump(m))
puts "Zealots quest starts at Ezer and Tova (Arbel Forest)"
