# Clears fully transparent (blank) regular tiles from the upper layers of a map. A blank tile marked
# walkable decides passage for its spot and makes whatever is under it walkable (e.g. the round table
# on Capernaum Shore). Usage: ruby tools/rmxp/clear_blank_tiles.rb MAP_ID [MAP_ID...]
require_relative 'stubs'
tsets = Marshal.load(File.binread('game/Data/Tilesets.rxdata'))
blank_cache = {}
ARGV.each do |mid|
  f = format('game/Data/Map%03d.rxdata', mid.to_i)
  m = Marshal.load(File.binread(f))
  ts = tsets[iv(m, :tileset_id)]
  name = iv(ts, :tileset_name)
  blank = (blank_cache[name] ||= `python3 -c "
from PIL import Image
i=Image.open('game/Graphics/Tilesets/#{name}.png').convert('RGBA'); a=i.getchannel('A')
print(' '.join(str(384+k) for k in range(i.height//32*8) if a.crop((k%8*32,k//8*32,k%8*32+32,k//8*32+32)).getbbox() is None))"`.split.map(&:to_i).to_h { |t| [t, true] })
  t = iv(m, :data); d = iv(t, :d); head = d.byteslice(0, 20); v = d.byteslice(20..).unpack("s<*")
  w, h = iv(m, :width), iv(m, :height)
  n = 0
  (1..2).each { |z| (0...w * h).each { |i| k = z * w * h + i; next unless blank[v[k]]; puts "  map #{mid}: (#{i % w},#{i / w}) layer #{z + 1}: blank #{v[k]}"; v[k] = 0; n += 1 } }
  t.instance_variable_set(:@d, head + v.pack("s<*"))
  File.binwrite(f, Marshal.dump(m)) if n > 0
  puts "map #{mid}: #{n} blank tiles cleared"
end
