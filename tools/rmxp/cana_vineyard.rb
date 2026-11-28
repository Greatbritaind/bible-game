# Cana vineyard: two rows of vines inside the fenced plot (x34-41), a path between them (y27),
# and the vineyard farmer standing in the path. Usage: ruby cana_vineyard.rb DATA_DIR
require_relative "stubs.rb"
path = File.join(ARGV[0], "Map086.rxdata")
m = Marshal.load(File.binread(path))
tab = iv(m, :data); d = iv(tab, :d)
w, h, = d[4, 12].unpack("l<3"); v = d[20..].unpack("s<*")
T = ->(r, c) { 384 + r * 8 + c }
COL = { "left" => 2, "middle" => 4, "right" => 6 }   # row 374-375 in Outside.png
[25, 28].each do |y|
  %w[left middle middle right].each_with_index do |kind, i|
    x = 34 + i * 2
    2.times { |dy| 2.times { |dx| v[2 * w * h + (y + dy) * w + x + dx] = T.(374 + dy, COL[kind] + dx) } }
  end
end
tab.instance_variable_set(:@d, d[0, 20] + v.pack("s<*"))
ev = iv(m, :events).values.find { |e| iv(e, :name) =~ /Vineyard (keeper|farmer)/ } or raise "no vineyard keeper"
ev.instance_variable_set(:@name, "Vineyard farmer")
ev.instance_variable_set(:@x, 37); ev.instance_variable_set(:@y, 27)
iv(ev, :pages).each do |pg|
  iv(iv(pg, :graphic), :character_name).replace("aFarmer 2")
  iv(pg, :list).each { |c| t = iv(c, :parameters)[0]; t.sub!("Vineyard keeper:", "Farmer:") if iv(c, :code) == 101 && t.is_a?(String) }
end
File.binwrite(path, Marshal.dump(m))
puts "vineyard rows at y25 and y28; farmer ev#{iv(ev, :id)} at (37,27)"
