# Solid dark-green tile (the top color of the forest-entrance tile, Outside 56.5) at Outside 723.2,
# for continuing the forest-entrance fade upward. Pixels and settings copied from 56.5.
require_relative "stubs"
require "open3"
SRC = 384 + 56 * 8 + 5; DST = 384 + 723 * 8 + 2
png = "game/Graphics/Tilesets/Outside.png"
Open3.capture2("python3", "-c", "from PIL import Image\nim=Image.open('#{png}').convert('RGBA')\nim.paste(Image.new('RGBA',(32,32),(56,144,48,255)),(64,723*32))\nim.save('#{png}')")
f = "game/Data/Tilesets.rxdata"; tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  %i[passages priorities terrain_tags].each { |k| t = iv(ts, k); a = t.d[20..].unpack("s<*"); a[DST] = a[SRC]; t.d = t.d[0, 20] + a.pack("s<*"); puts "#{k} #{a[DST]}" }
end
File.binwrite(f, Marshal.dump(tss))
