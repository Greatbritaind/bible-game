# The location box on entering each stadium floor says "1st Floor", "2nd Floor", "3rd Floor" (Britain, Dec 29).
# Sets the map metadata name and ShowArea (PBS + compiled map_metadata.dat); the editor keeps its own map names.
module GameData; class MapMetadata; end; end
NAMES = { 182 => "1st Floor", 184 => "2nd Floor", 185 => "3rd Floor" }
f = "game/Data/map_metadata.dat"; md = Marshal.load(File.binread(f))
NAMES.each { |id, n| md[id].instance_variable_set(:@real_name, n); md[id].instance_variable_set(:@announce_location, true) }
File.binwrite(f, Marshal.dump(md))
pf = "game/PBS/map_metadata.txt"; s = File.read(pf, encoding: "UTF-8")
NAMES.each do |id, n|
  s.sub!(/^(\[#{id}\][^\n]*\n)(Name = [^\n]*\n)?(ShowArea = [^\n]*\n)?/) { "#{$1}Name = #{n}\nShowArea = true\n" }
end
File.write(pf, s); puts NAMES.map { |id, n| "#{id}=#{md[id].instance_variable_get(:@real_name)}" }.join(", ")
