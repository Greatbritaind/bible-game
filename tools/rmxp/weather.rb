# Map weather (Galilee's winter rains). No Storm anywhere: it flashes the screen.
# Usage: ruby weather.rb GAME_DIR
module GameData; class MapMetadata; end; end
game = ARGV[0]
WEATHER = {
  78 => [:Rain, 10], 85 => [:Rain, 10], 111 => [:Rain, 10],          # Routes 1-3
  42 => [:Rain, 10], 48 => [:Rain, 10], 86 => [:Rain, 10], 112 => [:Rain, 10],   # Capernaum, Chorazin, Cana, Nazareth
  # Arbel Forest (84) keeps Britain's Fog,100.
}
pbs = File.join(game, "PBS/map_metadata.txt")
raw = File.binread(pbs).force_encoding("UTF-8")
dat = File.join(game, "Data/map_metadata.dat")
d = Marshal.load(File.binread(dat))
WEATHER.each do |id, (type, chance)|
  key = format("%03d", id)
  re = /^\[#{key}\][^\n]*\n(?:(?!\[|#).*\n)*/
  names = { 111 => "Route 3", 112 => "Nazareth" }
  unless raw[re]
    # No metadata yet (Route 3, Nazareth): add a block with just its name and weather.
    raw = raw.rstrip + "\n#-------------------------------\n[#{key}]   # #{names[id]}\nName = #{names[id]}\nOutdoor = true\n"
    e = GameData::MapMetadata.allocate
    d.values.first.instance_variables.each { |v| e.instance_variable_set(v, nil) }
    { id: id, real_name: names[id], outdoor_map: true, flags: [], pbs_file_suffix: "" }.each { |k, v| e.instance_variable_set(:"@#{k}", v) }
    d[id] = e
  end
  block = raw[re]
  nl = block.include?("\r\n") ? "\r\n" : "\n"
  nb = block.gsub(/^Weather = .*\r?\n/, "")
  nb = nb.sub(/(^Outdoor = .*\r?\n)/) { $1 + "Weather = #{type},#{chance}#{nl}" }
  nb = nb.sub(/\A([^\n]*\n(?:Name = .*\r?\n)?)/) { $1 + "Weather = #{type},#{chance}#{nl}" } unless nb.include?("Weather =")
  raw = raw.sub(block) { nb }
  d[id] or raise "map #{id} not in map_metadata.dat"
  d[id].instance_variable_set(:@weather, [type, chance])
end
File.binwrite(pbs, raw)
File.binwrite(dat, Marshal.dump(d))
puts WEATHER.map { |k, v| "#{k}:#{v.join(',')}" }.join("  ")
