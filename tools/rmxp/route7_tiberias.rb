# Route 7 (170) <-> Tiberius (172): a seamless map connection through the city gate (Britain, Dec 20).
# (This replaced the old warps on the city gate's roof and arches; it removes them if they're still there.)
#  - Route 7 ends at row 64 (the top half of the tree line and the city gate's roof edge); Tiberius row 0
#    carries on right under it. Rows below 64 on Route 7 were blank and are cut off.
#  - The city gate uses the walk-through tiles (city gate_walkthrough.py): roof drawn over the player, arch
#    backs on layer 2, arch fronts with the shadow on layer 3. You walk through the three openings.
#  - Connection: "170,South,0,172,North,0" in PBS/map_connections.txt and Data/map_connections.dat.
# Usage: ruby tools/rmxp/route7_tiberias.rb game      (re-runnable)
require_relative "stubs"
game = ARGV[0] || "game"
R7, TIB, R7_H = 170, 172, 65
OLD = 384 + 700 * 8; WT = 384 + 705 * 8          # first tile of the city gate / the walk-through city gate
path = ->(id) { File.join(game, "Data", format("Map%03d.rxdata", id)) }
grid = ->(m) { t = iv(m, :data); raw = t.d; w, h, z = raw[4, 12].unpack("l<3"); [t, w, h, z, raw[20..].unpack("s<*")] }
put = ->(t, w, h, z, d) { t.d = [3, w, h, z, w * h * z].pack("l<5") + d.pack("s<*") }
old_rc = ->(id) { id >= OLD && id < OLD + 5 * 8 && (id - OLD) % 8 < 7 ? [(id - OLD) / 8, (id - OLD) % 8] : nil }

# ---- Route 7: cut to 65 rows, roof edge -> walk-through roof top
r7 = Marshal.load(File.binread(path.(R7)))
t, w, h, z, d = grid.(r7)
if h > R7_H
  nd = []; z.times { |l| R7_H.times { |y| nd.concat(d[l * w * h + y * w, w]) } }
  d = nd; h = R7_H; r7.instance_variable_set(:@height, h)
end
d.map! { |id| (rc = old_rc.(id)) && rc[0] == 0 ? WT + rc[1] : id }
put.(t, w, h, z, d)
iv(r7, :events).delete_if { |_, e| iv(e, :name) =~ /\ATo Tiberius \d+\z/ || iv(e, :y) >= h }
File.binwrite(path.(R7), Marshal.dump(r7))

# ---- Tiberius: roof -> walk-through roof; arches -> back (layer 2) + front (layer 3)
tb = Marshal.load(File.binread(path.(TIB)))
t, w, h, z, d = grid.(tb)
h.times do |y|
  w.times do |x|
    z.times do |l|
      rc = old_rc.(d[l * w * h + y * w + x]) or next
      r, c = rc
      if r <= 1
        d[l * w * h + y * w + x] = WT + 8 + c                       # roof
      else
        d[l * w * h + y * w + x] = 0
        d[1 * w * h + y * w + x] = WT + (5 + r - 2) * 8 + c          # back
        d[2 * w * h + y * w + x] = WT + (2 + r - 2) * 8 + c          # front + shadow
      end
    end
  end
end
put.(t, w, h, z, d)
iv(tb, :events).delete_if { |_, e| iv(e, :name) =~ /\ATo Route 7 \d+\z/ }
File.binwrite(path.(TIB), Marshal.dump(tb))

# ---- the connection
cf = File.join(game, "Data", "map_connections.dat"); con = Marshal.load(File.binread(cf))
con.reject! { |c| [c[0], c[3]].sort == [R7, TIB].sort }
con << [R7, "S", 0, TIB, "N", 0]
File.binwrite(cf, Marshal.dump(con))
pf = File.join(game, "PBS", "map_connections.txt"); s = File.binread(pf).force_encoding("UTF-8")
nl = s.include?("\r\n") ? "\r\n" : "\n"
s = s.gsub(/^# Route 7 \(170\) - Tiberius \(172\)\r?\n170,South,0,172,North,0\r?\n/, "")
s = s.rstrip + nl + "#-------------------------------" + nl + "# Route 7 (170) - Tiberius (172)" + nl + "170,South,0,172,North,0" + nl
File.binwrite(pf, s)
sf = File.join(game, "Data", "System.rxdata"); sys = Marshal.load(File.binread(sf))
sys.instance_variable_set(:@magic_number, iv(sys, :magic_number) + 1); File.binwrite(sf, Marshal.dump(sys))
puts "Route 7 (now #{R7_H} rows) connects south to Tiberius; city gate is walk-through"
