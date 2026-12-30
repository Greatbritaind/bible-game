# Herod's Box window (Britain's drawing, Dec 29): the stadium seen from the box, with a far-off crowd and a
# dust fade (tools/sprites/herod_window/crowd.py). 5x2 tiles in Interior General rows 646-647 (cols 0-4),
# painted into the window gap of map 186 at (6..10, 3..4). Solid. Re-runnable.
require_relative "stubs"
D = "game/Data"; PNG = "game/Graphics/Tilesets/Interior General.png"; ROW0 = 646
system("python3", "-c", <<~PY, exception: true)
  from PIL import Image
  t = Image.open("#{PNG}").convert("RGBA"); s = Image.open("tools/sprites/herod_window/window16.png").convert("RGBA")
  s = s.resize((s.width * 2, s.height * 2), Image.NEAREST)
  if t.height < (#{ROW0} + 2) * 32:
      n = Image.new("RGBA", (256, (#{ROW0} + 2) * 32)); n.paste(t, (0, 0)); t = n
  t.paste(Image.new("RGBA", (256, 64)), (0, #{ROW0} * 32)); t.alpha_composite(s, (0, #{ROW0} * 32)); t.save("#{PNG}")
PY
tf = "#{D}/Tilesets.rxdata"; all = Marshal.load(File.binread(tf)); ts = all[3]; n = 384 + (ROW0 + 2) * 8
%i[passages priorities terrain_tags].each do |k|
  t = iv(ts, k); a = t.d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n
  2.times { |r| 5.times { |c| a[384 + (ROW0 + r) * 8 + c] = k == :passages ? 0x0F : 0 } }
  t.d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*")
end
File.binwrite(tf, Marshal.dump(all))
f = "#{D}/Map186.rxdata"; m = Marshal.load(File.binread(f)); w, h = iv(m, :width), iv(m, :height)
t = iv(m, :data); a = t.d[20..].unpack("s<*")
2.times { |r| 5.times { |c| a[(3 + r) * w + 6 + c] = 384 + (ROW0 + r) * 8 + c; [1, 2].each { |z| a[z * w * h + (3 + r) * w + 6 + c] = 0 } } }
t.d = t.d[0, 20] + a.pack("s<*"); File.binwrite(f, Marshal.dump(m))
puts "Herod's window view in"
