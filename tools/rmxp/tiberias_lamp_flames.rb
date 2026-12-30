# A flickering flame (Graphics/Characters/Lamp flame.png) on every bronze lamp stand in the Tiberias houses
# (Britain, Dec 29). Finds the lamp's top tile (Interior General 5414) on each map, so lamps she moves or
# adds get a flame when this is run again. Re-runnable: old "Lamp flame" events are replaced.
require_relative "stubs"
D = "game/Data"; TOP = 5414
MAPS = [173, 174, 175, 176, 177, 178, 179, 180, 188]
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
tmpl = iv(Marshal.load(File.binread("#{D}/Map156.rxdata")), :events).values.find { |e| iv(e, :name) == "Seal House sign" }
total = 0
MAPS.each do |id|
  f = format("#{D}/Map%03d.rxdata", id); m = Marshal.load(File.binread(f)); w, h = iv(m, :width), iv(m, :height)
  a = iv(m, :data).d[20..].unpack("s<*")
  spots = []
  (0...w * h * 3).each { |i| spots << [i % (w * h) % w, i % (w * h) / w] if a[i] == TOP }
  spots.uniq!
  evs = iv(m, :events); evs.delete_if { |_, e| iv(e, :name) == "Lamp flame" }
  spots.each do |x, y|
    eid = (evs.keys.max || 0) + 1
    e = set(dup(tmpl), id: eid, name: "Lamp flame", x: x, y: y); pg = dup(iv(tmpl, :pages)[0])
    set(iv(pg, :condition), switch1_valid: false, switch2_valid: false, variable_valid: false, self_switch_valid: false)
    set(iv(pg, :graphic), character_name: "Lamp flame", direction: 2, pattern: 0, tile_id: 0, opacity: 255, blend_type: 0)
    set(pg, trigger: 0, move_type: 0, move_speed: 3, move_frequency: 3, walk_anime: false, step_anime: true,
            direction_fix: true, through: true, always_on_top: false, list: [iv(pg, :list).last])
    set(e, pages: [pg]); evs[eid] = e
  end
  File.binwrite(f, Marshal.dump(m)); total += spots.size
  puts "#{id}: #{spots.size} flames" if spots.any?
end
puts "#{total} flames"
