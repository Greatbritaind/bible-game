# A Roman house wall tile with no door (Britain, Dec 24): plain wall colour, with the bottom edge copied
# from the wall beside the balcony house's door (Outside 699 col 3), so a building can go on the map
# without a door or an inside. At Outside 695 col 5; walk settings copied from that wall tile. Re-runnable.
require "open3"
require_relative "stubs"
D = "game/Data"; PNG = "game/Graphics/Tilesets/Outside.png"
SRC = [699, 3]; DST = [695, 5]
py = <<~PY
  from PIL import Image
  im=Image.open('#{PNG}').convert('RGBA')
  sx,sy=#{SRC[1] * 32},#{SRC[0] * 32}; dx,dy=#{DST[1] * 32},#{DST[0] * 32}
  wall=im.getpixel((sx+2,sy+2))
  im.paste(Image.new('RGBA',(32,32),wall),(dx,dy))
  im.paste(im.crop((sx,sy+20,sx+32,sy+32)),(dx,dy+20))
  im.save('#{PNG}')
PY
_, st = Open3.capture2("python3", "-c", py); raise "python failed" unless st.success?
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  s = 384 + SRC[0] * 8 + SRC[1]; d = 384 + DST[0] * 8 + DST[1]
  %i[passages priorities terrain_tags].each { |k| t = iv(ts, k); a = t.d[20..].unpack("s<*"); a[d] = a[s]; t.d = t.d[0, 20] + a.pack("s<*") }
end
File.binwrite(f, Marshal.dump(tss))
puts "blank Roman wall at Outside #{DST.join(' col ')}"
