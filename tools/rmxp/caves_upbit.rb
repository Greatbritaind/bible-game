# Caves tileset: a tile that only blocks walking up (passage 8) and always sits right under a wall gets
# that bit cleared. The wall already stops you, and Strength pushes treat any blocked direction as solid, so
# boulders couldn't be pushed along those wall-bottom rows (Route 7 Cave, Dec 20). Re-runnable.
require_relative "stubs"
f = "game/Data/Tilesets.rxdata"; tss = Marshal.load(File.binread(f)); cid = 6
t = iv(tss[cid], :passages); pas = t.d[20..].unpack("s<*")
cands = (0...pas.size).select { |i| pas[i] == 8 }
safe = cands.to_h { |i| [i, true] }; used = Hash.new(0)
Dir["game/Data/Map[0-9]*.rxdata"].each do |mf|
  m = Marshal.load(File.binread(mf)); next unless iv(m, :tileset_id) == cid
  s = iv(m, :data).d; _, w, h = s[0, 12].unpack("l<3"); a = s[20..].unpack("s<*")
  (0...h).each { |y| (0...w).each { |x| (0..2).each { |l| i = a[l * w * h + y * w + x]; next unless safe.key?(i)
    used[i] += 1
    above = y == 0 ? [15] : (0..2).map { |k| pas[a[k * w * h + (y - 1) * w + x]] }
    safe[i] = false unless above.any? { |v| v & 15 == 15 } } } }
end
fix = safe.select { |i, ok| ok && used[i] > 0 }.keys
fix.each { |i| pas[i] = 0 }
t.d = t.d[0, 20] + pas.pack("s<*"); File.binwrite(f, Marshal.dump(tss))
puts "up-only tiles: #{cands.size}; used: #{used.size}; cleared (wall always above): #{fix.inspect}; kept: #{safe.reject { |i, ok| ok || used[i] == 0 }.keys.inspect}"
