# "Whitewash the Graves" shows in the Quests screen (RTJ Quests :GRAVES) with banners (Britain, Dec 29):
# "Quest started!" from the old man, "Quest updated" when the Kiln Master hands over the lime and when the
# third grave is painted, "Quest complete!" back at the old man. Patches the Route 7 events in place
# (they carry Britain's sprite choices). Re-runnable.
require_relative "stubs"
D = "game/Data"; MAP = 170; T = "Whitewash the Graves"
def u(s) = s.to_s.dup.force_encoding("UTF-8")
f = format("#{D}/Map%03d.rxdata", MAP); m = Marshal.load(File.binread(f)); evs = iv(m, :events).values
c0 = iv(iv(evs.first, :pages)[0], :list)[0]
def ban(c0, head, ind) = Marshal.load(Marshal.dump(c0)).tap { |c| c.instance_variable_set(:@code, 355); c.instance_variable_set(:@indent, ind); c.instance_variable_set(:@parameters, ["pbQuestBanner(\"#{head}\", \"#{T}\")"]) }
def has_ban?(l, head) = l.any? { |c| iv(c, :code) == 355 && u(iv(c, :parameters)[0]).include?(head) && u(iv(c, :parameters)[0]).include?(T) }
put = lambda do |list, head, &where|
  next if has_ban?(list, head)
  i = list.index { |c| where.(c) } or next
  list.insert(i + 1, ban(c0, head, iv(list[i], :indent)))
end
evs.each do |e|
  n = u(iv(e, :name))
  iv(e, :pages).each do |pg|
    l = iv(pg, :list)
    case n
    when "Old man"
      put.(l, "Quest started!") { |c| iv(c, :code) == 121 && iv(c, :parameters)[0] == 96 }
      put.(l, "Quest complete!") { |c| iv(c, :code) == 121 && iv(c, :parameters)[0] == 97 }
    when "Kiln Master"
      put.(l, "Quest updated") { |c| iv(c, :code) == 355 && u(iv(c, :parameters)[0]).include?("pbReceiveItem(:LIMEBUCKET)") }
    when /\AGrave \d\z/
      put.(l, "Quest updated") { |c| iv(c, :code) == 101 && u(iv(c, :parameters)[0]).include?("Go tell the old man") }
    end
  end
end
File.binwrite(f, Marshal.dump(m)); puts "graves quest banners in"
