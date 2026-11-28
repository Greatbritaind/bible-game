# Passage/priority for the vine tiles in tileset 1 (Outside): top row walk-behind like tree tops,
# bottom row blocks. Back-row tops block too (they sit between stacked rows).
require_relative "stubs.rb"
path = ARGV[0]
sets = Marshal.load(File.binread(path)); t = sets[1]
pa = iv(iv(t, :passages), :d).dup; pr = iv(iv(t, :priorities), :d).dup
set = ->(id, p, q) { pa[20 + id * 2, 2] = [p].pack("s<"); pr[20 + id * 2, 2] = [q].pack("s<") }
base = ->(row, col) { 384 + row * 8 + col }
(0..7).each { |c| set.(base.(374, c), 0, 1); set.(base.(375, c), 15, 0) }   # front pieces
(0..5).each { |c| set.(base.(487, c), 15, 1); set.(base.(488, c), 15, 0) }  # back-row pieces
iv(t, :passages).instance_variable_set(:@d, pa); iv(t, :priorities).instance_variable_set(:@d, pr)
File.binwrite(path, Marshal.dump(sets))
puts "vine tiles set: front #{base.(374, 0)}.. back #{base.(487, 0)}.."
