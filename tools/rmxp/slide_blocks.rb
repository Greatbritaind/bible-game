# Turn painted "pushable rock" tiles into slide blocks (plugin RTJ Slide Blocks).
# Britain paints the crate of fish at Gyms tileset column 6, row 151 (tile 1598) where something should
# be pushable; this replaces each one with a "SlideBlock" event that looks the same.
# (Dec 15: the crate replaced the round boulder, tile 1575, as the pushable marker.)
# Usage: ruby tools/rmxp/slide_blocks.rb MAP_ID...      (only converts tiles still painted; re-runnable)
require_relative "stubs"
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) }
PUSH = 1598
# the tile is solid too, so a block always blocks like a rock
f = "game/Data/Tilesets.rxdata"; ts = Marshal.load(File.binread(f)); t = ts[14]
tab = iv(t, :passages); d = iv(tab, :d); v = d.byteslice(20..).unpack("s<*"); v[PUSH] = 15
tab.instance_variable_set(:@d, d.byteslice(0, 20) + v.pack("s<*")); File.binwrite(f, Marshal.dump(ts))
npc = iv(Marshal.load(File.binread("game/Data/Map043.rxdata")), :events)[6]
cmd0 = iv(iv(npc, :pages)[0], :list)[0]
mk = ->(code, prm) { c = Marshal.load(Marshal.dump(cmd0)); set(c, code: code, indent: 0, parameters: prm); c }
ARGV.map(&:to_i).each do |id|
  mf = format("game/Data/Map%03d.rxdata", id); m = Marshal.load(File.binread(mf)); evs = iv(m, :events)
  tb = iv(m, :data); raw = iv(tb, :d); w, h = raw.unpack("l<5")[1, 2]; dd = raw.byteslice(20..).unpack("s<*")
  n = 0
  h.times { |y| w.times { |x|
    layers = (0..2).select { |z| dd[z * w * h + y * w + x] == PUSH }; next if layers.empty?
    layers.each { |z| dd[z * w * h + y * w + x] = 0 }      # (one crate per spot, even if painted twice)
    e = Marshal.load(Marshal.dump(npc)); eid = (evs.keys.max || 0) + 1
    pg = iv(e, :pages)[0]
    set(iv(pg, :graphic), character_name: "", tile_id: PUSH, direction: 2, pattern: 0)
    set(pg, trigger: 1, move_type: 0, direction_fix: true, walk_anime: false, step_anime: false, through: false,
            list: [mk.(355, ["pbSlideBlock(get_self)"]), mk.(0, [])])
    set(e, id: eid, name: "SlideBlock", x: x, y: y); evs[eid] = e; n += 1 } }
  tb.instance_variable_set(:@d, raw.byteslice(0, 20) + dd.pack("s<*"))
  File.binwrite(mf, Marshal.dump(m))
  puts "map #{id}: #{n} new slide blocks (#{evs.count { |_, e| iv(e, :name) == 'SlideBlock' }} in all)"
end
