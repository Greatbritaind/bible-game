# The Tailor in the Cana Game Corner (map 124), behind the counter where the coin Seller stood (the
# Seller is gone: coins only come from answering parchments). Sells outfits for coins and changes
# clothes (game/Plugins/RTJ Outfits). Re-runnable.
# Usage: ruby tools/rmxp/tailor.rb game/Data
require_relative "stubs.rb"
dir = ARGV[0] || "game/Data"
path = File.join(dir, "Map124.rxdata")
m = Marshal.load(File.binread(path))
evs = iv(m, :events)
trader = evs.values.find { |e| iv(e, :name) == "Game Corner Trader" }
evs.delete_if { |_, e| iv(e, :name) == "Game Corner Seller" }
old = evs.find { |_, e| iv(e, :name) == "Tailor" }
id = old ? old[0] : evs.keys.max + 1
e = Marshal.load(Marshal.dump(trader))
e.instance_variable_set(:@id, id); e.instance_variable_set(:@name, "Tailor")
e.instance_variable_set(:@x, 8); e.instance_variable_set(:@y, 4)
pg = iv(e, :pages)[0]
iv(pg, :graphic).instance_variable_set(:@character_name, "NPC 22")
iv(pg, :list).each { |c| iv(c, :parameters).replace(["RTJOutfits.tailor"]) if iv(c, :code) == 355 }
evs[id] = e
File.binwrite(path, Marshal.dump(m))
puts "Tailor is event #{id}"
