# Roman-colored synagogue (Britain, Dec 23): the stone synagogue (Outside rows 569-574, cols 0-4)
# recolored to her Roman buildings' colors (tools/rmxp/art/synagogue_roman.png), in Outside rows 787-792,
# cols 0-4. Walk and on-top settings copied from the original synagogue. Re-runnable.
require_relative "stubs"
SRC = 569; R0 = 787; ROWS = 6; COLS = 5
system("python3", "-c", <<~PY) or abort("picture step failed")
  from PIL import Image
  p = "game/Graphics/Tilesets/Outside.png"; t = Image.open(p).convert("RGBA")
  need = (#{R0} + #{ROWS}) * 32
  if t.size[1] < need:
      n = Image.new("RGBA", (256, need), (0, 0, 0, 0)); n.paste(t, (0, 0)); t = n
  t.paste(Image.new("RGBA", (256, #{ROWS} * 32), (0, 0, 0, 0)), (0, #{R0} * 32))
  s = Image.open("tools/rmxp/art/synagogue_roman.png").convert("RGBA")
  t.paste(s, (0, #{R0} * 32), s); t.save(p)
PY
n = 384 + (R0 + ROWS) * 8
f = "game/Data/Tilesets.rxdata"; tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  tb = {}; %i[passages priorities terrain_tags].each { |k| a = iv(ts, k).d[20..].unpack("s<*"); a += [0] * (n - a.size) if a.size < n; tb[k] = a }
  ROWS.times { |r| 8.times { |c| d = 384 + (R0 + r) * 8 + c; s = 384 + (SRC + r) * 8 + c
    tb.each_key { |k| tb[k][d] = c < COLS ? tb[k][s] : 0 } } }
  tb.each { |k, a| iv(ts, k).d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*") }
end
File.binwrite(f, Marshal.dump(tss)); puts "Roman synagogue: Outside rows #{R0}-#{R0 + ROWS - 1}, cols 0-#{COLS - 1}"
