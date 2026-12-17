# Route 7 grave markers (story chat, Dec 17): Outside row 681, col 0 = plain stone grave,
# col 1 = the same grave whitewashed (for the "Whitewash the Graves" side quest). Both solid.
# Paint them on layer 2 over the ground. Re-runnable.
require_relative "stubs"
D = "game/Data"; ROW = 681
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
n = 384 + (ROW + 1) * 8
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  { passages: nil, priorities: nil, terrain_tags: nil }.each_key do |k|
    t = iv(ts, k); a = t.d[20..].unpack("s<*")
    a += [0] * (n - a.size) if a.size < n
    2.times { |c| a[384 + ROW * 8 + c] = (k == :passages ? 15 : 0) }
    t.d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*")
  end
end
File.binwrite(f, Marshal.dump(tss))
puts "graves: tile #{384 + ROW * 8} (plain), #{384 + ROW * 8 + 1} (whitewashed)"
