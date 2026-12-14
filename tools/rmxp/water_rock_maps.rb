# After the Water rock redraw (tools/sprites/water_rock_auto.py) one painted tile = one rock.
# Old maps painted rocks as blocks, where a rock showed at each corner shared by 4 rock tiles.
# Keep one tile per such corner (its top-left tile) so the rock count stays the same.
# Only the given maps (default: 41 44 45). Run once.
require_relative 'stubs'
ids = ARGV.empty? ? [41, 44, 45] : ARGV.map(&:to_i)
ROCK = (288...336)
ids.each do |id|
  f = "game/Data/Map%03d.rxdata" % id
  m = Marshal.load(File.binread(f))
  tab = iv(m, :data); raw = iv(tab, :d)
  head = raw.byteslice(0, 20); w, h, zs = raw.unpack("l<5")[1, 3]
  d = raw.byteslice(20..).unpack("s<*")
  kept = removed = 0
  zs.times do |z|
    at = ->(x, y) { x < w && y < h && ROCK.cover?(d[z * w * h + y * w + x]) }
    keep = []
    h.times { |y| w.times { |x| keep << [x, y] if at[x, y] && at[x + 1, y] && at[x, y + 1] && at[x + 1, y + 1] } }
    h.times do |y|
      w.times do |x|
        i = z * w * h + y * w + x
        next unless ROCK.cover?(d[i])
        if keep.include?([x, y]) then d[i] = 288 + 46; kept += 1 else d[i] = 0; removed += 1 end
      end
    end
  end
  tab.instance_variable_set(:@d, head + d.pack("s<*"))
  File.binwrite(f, Marshal.dump(m))
  puts "map #{id}: #{kept} rocks kept, #{removed} tiles cleared"
end
