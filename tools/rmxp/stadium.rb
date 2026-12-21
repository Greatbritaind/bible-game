# Tiberias stadium, outside only (story chat, Dec 21): Britain's arched stadium with a canvas awning,
# 14x8 tiles, fitted to the grid and snapped to her building palette. The tileset is only 8 wide, so
# it's stored as two halves: LEFT half (cols 0-6) in the first 8 rows, RIGHT half (cols 0-6) in the
# next 8. Paint them side by side. Top row walk-behind; the rest solid; the entrance (bottom row,
# left half col 6 + right half col 0) walkable. Re-runnable.
require_relative "stubs"; require "json"
R0 = JSON.parse(File.read(File.join(__dir__, "stadium_meta.json")))["R0"]
n = 384 + (R0 + 16) * 8
f = "game/Data/Tilesets.rxdata"; tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  tb = {}; %i[passages priorities terrain_tags].each { |k| a = iv(ts, k).d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n; tb[k] = a }
  [[R0, 6], [R0 + 8, 0]].each do |top, door_col|
    8.times do |r|
      7.times do |c|
        id = 384 + (top + r) * 8 + c
        pass, pri = (r == 0 ? [0, 1] : [15, 0])
        pass = 0 if r == 7 && c == door_col
        tb[:passages][id] = pass; tb[:priorities][id] = pri; tb[:terrain_tags][id] = 0
      end
    end
  end
  tb.each { |k, a| iv(ts, k).d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*") }
end
File.binwrite(f, Marshal.dump(tss)); puts "stadium: Outside rows #{R0}-#{R0 + 15}"
