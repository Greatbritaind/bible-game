# Stadium door signs (Britain placed them, Dec 29): a brown copy of the white plaque (Interior General
# rows 648-649, cols 0-1) replaces it on the three stadium floors, and each sign can be read (face it and
# press the button) to say where the door goes. Re-runnable.
require_relative "stubs"
D = "game/Data"; PNG = "game/Graphics/Tilesets/Interior General.png"; ROW0 = 648
OLD = [1460, 1461, 1468, 1469]; NEW = [0, 1, 8, 9].map { |o| 384 + ROW0 * 8 + o }
system("python3", "-c", <<~PY, exception: true)
  from PIL import Image
  t = Image.open("#{PNG}").convert("RGBA")
  if t.height < (#{ROW0} + 2) * 32:
      n = Image.new("RGBA", (256, (#{ROW0} + 2) * 32)); n.paste(t, (0, 0)); t = n
  s = t.crop((4 * 32, 134 * 32, 6 * 32, 136 * 32)); px = s.load()
  M = {(216, 208, 224): (214, 194, 164), (248, 248, 248): (236, 222, 196), (176, 176, 160): (158, 134, 104),
       (120, 120, 120): (122, 98, 76), (80, 80, 104): (88, 66, 50)}
  for y in range(s.height):
      for x in range(s.width):
          r, g, b, a = px[x, y]
          if a and (r, g, b) in M: px[x, y] = M[(r, g, b)] + (a,)
  t.paste(Image.new("RGBA", (64, 64)), (0, #{ROW0} * 32)); t.alpha_composite(s, (0, #{ROW0} * 32)); t.save("#{PNG}")
PY
tf = "#{D}/Tilesets.rxdata"; all = Marshal.load(File.binread(tf)); ts = all[3]; n = 384 + (ROW0 + 2) * 8
%i[passages priorities terrain_tags].each do |k|
  t = iv(ts, k); a = t.d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n
  OLD.zip(NEW).each { |o, nw| a[nw] = a[o] }
  t.d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*")
end
File.binwrite(tf, Marshal.dump(all))
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
tmpl = iv(Marshal.load(File.binread("#{D}/Map156.rxdata")), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
c0 = iv(iv(tmpl, :pages)[0], :list).find { |c| iv(c, :code) == 101 }; tail = iv(iv(tmpl, :pages)[0], :list).last
# sign = [x of left tile, y of bottom tile, text]
SIGNS = { 182 => [[9, 3, "Stairs up to Stadium F2."], [16, 17, "To the battlefield."]],
          184 => [[9, 3, "Stairs down to Stadium F1."], [20, 3, "Stairs up to Stadium F3."]],
          185 => [[20, 3, "Stairs down to Stadium F2."], [16, 17, "Herod's Box.\nThe king's seat."]] }
SIGNS.each do |id, signs|
  f = format("#{D}/Map%03d.rxdata", id); m = Marshal.load(File.binread(f)); w, h = iv(m, :width), iv(m, :height)
  t = iv(m, :data); a = t.d[20..].unpack("s<*"); a.map! { |v| (i = OLD.index(v)) ? NEW[i] : v }; t.d = t.d[0, 20] + a.pack("s<*")
  evs = iv(m, :events); evs.delete_if { |_, e| iv(e, :name).to_s.start_with?("Sign: ") }
  signs.each do |x0, y, text|
    [x0, x0 + 1].each do |x|
      eid = evs.keys.max + 1; e = set(dup(tmpl), id: eid, name: "Sign: #{text.lines.first.strip}", x: x, y: y)
      pg = iv(e, :pages)[0]; set(pg, list: [set(dup(c0), parameters: [text]), dup(tail)])
      set(e, pages: [pg]); evs[eid] = e
    end
  end
  File.binwrite(f, Marshal.dump(m))
end
puts "stadium signs done"
