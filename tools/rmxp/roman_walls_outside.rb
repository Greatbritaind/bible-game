# Roman gym wall in the Outside tileset (Britain, Dec 29), for the stadium field's walls: the Seal House back
# wall from Gyms interior rows 48-49, cols 3-7 (left corner, door, panel, pillar, right corner) copied to
# Outside rows 798-799, cols 0-4, just under the battlefield lines, with the same walk settings. Re-runnable.
require_relative "stubs"
D = "game/Data"; SRC = "game/Graphics/Tilesets/Gyms interior.png"; DST = "game/Graphics/Tilesets/Outside.png"
SR, SC, DR, DC, W, H = 48, 3, 798, 0, 5, 2
system("python3", "-c", <<~PY, exception: true)
  from PIL import Image
  s = Image.open('#{SRC}').convert('RGBA').crop((#{SC} * 32, #{SR} * 32, (#{SC} + #{W}) * 32, (#{SR} + #{H}) * 32))
  t = Image.open('#{DST}').convert('RGBA')
  if t.height < (#{DR} + #{H}) * 32:
      big = Image.new('RGBA', (256, (#{DR} + #{H}) * 32)); big.paste(t, (0, 0)); t = big
  t.paste(Image.new('RGBA', s.size), (#{DC} * 32, #{DR} * 32)); t.alpha_composite(s, (#{DC} * 32, #{DR} * 32))
  t.save('#{DST}')
PY
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
gi = tss.find { |t| t && iv(t, :tileset_name).to_s == "Gyms interior" }
out = tss.find { |t| t && iv(t, :tileset_name).to_s == "Outside" }
id = ->(r, c) { 384 + r * 8 + c }
%i[passages priorities terrain_tags].each do |k|
  s = iv(gi, k).d[20..].unpack("s<*"); t = iv(out, k); a = t.d[20..].unpack("s<*")
  a += [0] * [id.(DR + H, 0) - a.size, 0].max
  H.times { |r| W.times { |c| a[id.(DR + r, DC + c)] = s[id.(SR + r, SC + c)] } }
  t.d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*")
end
File.binwrite(f, Marshal.dump(tss))
puts "Roman wall at Outside rows #{DR}-#{DR + H - 1}, cols #{DC}-#{DC + W - 1}"
