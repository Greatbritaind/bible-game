# Tiberias buildings (story chat, Dec 17): Britain's Roman-style houses and city gate, fitted to the
# 16px grid and toned to the ancient Poké Ball colors (terracotta roofs, cream walls). Doors are NOT
# in the buildings: the door spot is plain wall, and the door is its own 1x1 tile to paint on layer 2.
# Rows from tools/rmxp/tiberias_meta.json. Top row of each building: walk-behind (priority 1);
# the rest solid; the door tile and the gate's two open arch tiles walkable. Re-runnable.
require_relative "stubs"; require "json"
D = "game/Data"; M = JSON.parse(File.read(File.join(__dir__, "tiberias_meta.json")))
last = M["R0"] + M["rows"]; n = 384 + last * 8
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  tb = {}; %i[passages priorities terrain_tags].each { |k| a = iv(ts, k).d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n; tb[k] = a }
  M["items"].each do |it|
    it["h"].times do |r|
      it["w"].times do |c|
        id = 384 + (it["row"] + r) * 8 + it["col"] + c
        pass, pri = (r == 0 ? [0, 1] : [15, 0])
        pass, pri = 0, 0 if it["name"] == "door"
        pass = 0 if it["name"] == "G" && r == it["h"] - 1 && [3, 4].include?(c)
        tb[:passages][id] = pass; tb[:priorities][id] = pri; tb[:terrain_tags][id] = 0
      end
    end
  end
  tb.each { |k, a| iv(ts, k).d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*") }
end
File.binwrite(f, Marshal.dump(tss))
puts "Tiberias buildings: Outside rows #{M['R0']}-#{last - 1}"
