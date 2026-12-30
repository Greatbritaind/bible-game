# Britain, Dec 30: people in Tiberias and Magdala (towns and houses) move slowly instead of standing
# still, and don't all face south. Each gets a small pattern that fits the open floor around them:
# pacing side to side or up and down, a small square, or (no room) looking around. Important people
# stay put (story, shops, gifts, guards, the dock fishermen and boatmen). Re-runnable.
require_relative "stubs"
D = "game/Data"
def u(s) = s.to_s.dup.force_encoding("UTF-8")
def set(o, h) = h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } && o
def dup(o) = Marshal.load(Marshal.dump(o))
KEEP = {
  172 => ["Boatman", "Townsperson Fisherman", "Palace road guard 1", "Palace road guard 2"],
  173 => ["Rabbi"], 175 => ["Clerk"], 176 => ["Servant"], 179 => ["Bath keeper"],
  156 => ["Fisherman", "Net mender", "Boatman", "Mart", "Fish seller", "Salt seller", "Olive seller", "Bread seller", "Perfume seller"],
  157 => ["Rabbi"], 161 => ["Servant"], 165 => ["Jar maker"], 167 => ["Lookout"] }
MAPS = [172, 173, 174, 175, 176, 177, 178, 179, 180, 188, 156, 157, 160, 161, 162, 163, 164, 165, 166, 167]
tss = Marshal.load(File.binread("#{D}/Tilesets.rxdata"))
MV0 = iv(iv(iv(Marshal.load(File.binread("#{D}/Map156.rxdata")), :events).values.find { |e| iv(e, :name) == "Seal House sign" }, :pages)[0], :move_route)
def mc(code, *p) = set(dup(iv(MV0, :list).last), code: code, parameters: p)
DIRS = { 2 => [0, 1, 1, 16], 4 => [-1, 0, 2, 17], 6 => [1, 0, 3, 18], 8 => [0, -1, 4, 19] }   # dx, dy, move, turn
BACK = { 2 => 8, 8 => 2, 4 => 6, 6 => 4 }
report = []
MAPS.each do |id|
  f = format("#{D}/Map%03d.rxdata", id); m = Marshal.load(File.binread(f)); w, h = iv(m, :width), iv(m, :height)
  a = iv(m, :data).d[20..].unpack("s<*"); ts = tss[iv(m, :tileset_id)]
  pa = iv(ts, :passages).d[20..].unpack("s<*"); pr = iv(ts, :priorities).d[20..].unpack("s<*")
  walk = lambda do |x, y|
    next false if x < 0 || y < 0 || x >= w || y >= h
    r = nil
    2.downto(0) { |l| t = a[l * w * h + y * w + x]; next if t == 0; (r = false; break) if pa[t] & 15 == 15; (r = true; break) if pr[t] == 0 }
    r != false
  end
  evs = iv(m, :events)
  taken = {}
  evs.each_value do |e|
    pg = iv(e, :pages)[0]; x, y = iv(e, :x), iv(e, :y)
    taken[[x, y]] = true unless iv(pg, :through) && u(iv(iv(pg, :graphic), :character_name)).empty?
    door = iv(e, :pages).any? { |p| iv(p, :list).any? { |c| iv(c, :code) == 201 } }
    if door then (-1..1).each { |dx| (-1..2).each { |dy| taken[[x + dx, y + dy]] = true } } end
  end
  keep = KEEP[id] || []
  evs.keys.sort.each do |eid|
    e = evs[eid]; n = u(iv(e, :name)); pg = iv(e, :pages)[0]; g = iv(pg, :graphic); c = u(iv(g, :character_name))
    next if c.empty? || c =~ /\Adoors|Lamp flame|Brazier|Object ball|Asleep/ || keep.include?(n)
    next if iv(e, :pages).any? { |p| iv(p, :list).any? { |cm| iv(cm, :code) == 201 } }
    next if iv(pg, :move_type) == 3 || iv(pg, :trigger) == 2   # already has its own route / trainers
    next if iv(pg, :move_type) == 1 && id == 172 || iv(pg, :move_type) == 1 && id == 156   # already wandering in town
    x, y = iv(e, :x), iv(e, :y)
    free = ->(tx, ty) { walk.(tx, ty) && !taken[[tx, ty]] }
    opts = []
    [[4, 6], [8, 2]].each do |d1, d2|
      dx1, dy1 = DIRS[d1]; dx2, dy2 = DIRS[d2]
      if free.(x + dx1, y + dy1) && free.(x + dx2, y + dy2) then opts << [:pace2, d1, d2]
      elsif free.(x + dx1, y + dy1) then opts << [:pace1, d1]
      elsif free.(x + dx2, y + dy2) then opts << [:pace1, d2] end
    end
    [[6, 2], [4, 2], [6, 8], [4, 8]].each do |hd, vd|
      hx, hy = DIRS[hd]; vx, vy = DIRS[vd]
      opts << [:square, hd, vd] if free.(x + hx, y + hy) && free.(x + vx, y + vy) && free.(x + hx + vx, y + hy + vy)
    end
    town = [172, 156].include?(id)
    opts.reject! { |o| o[0] == :square } unless town
    pick = opts.empty? ? [:look] : opts[eid % opts.size]
    wait = ->(f) { mc(15, f) }
    list = [mc(29, 2)]
    tiles = []
    case pick[0]
    when :pace2
      d1, d2 = pick[1], pick[2]
      list += [mc(DIRS[d1][2]), wait.(90), mc(DIRS[d2][2]), wait.(60), mc(DIRS[d2][2]), wait.(90), mc(DIRS[d1][2]), wait.(60)]
      tiles = [d1, d2].map { |d| [x + DIRS[d][0], y + DIRS[d][1]] }; face = d1
    when :pace1
      d1 = pick[1]
      list += [mc(DIRS[d1][2]), wait.(100), mc(DIRS[BACK[d1]][2]), wait.(60), mc(DIRS[BACK[d1]][3]), wait.(80)]
      tiles = [[x + DIRS[d1][0], y + DIRS[d1][1]]]; face = d1
    when :square
      hd, vd = pick[1], pick[2]
      list += [mc(DIRS[hd][2]), wait.(60), mc(DIRS[vd][2]), wait.(60), mc(DIRS[BACK[hd]][2]), wait.(60), mc(DIRS[BACK[vd]][2]), wait.(90)]
      tiles = [[x + DIRS[hd][0], y + DIRS[hd][1]], [x + DIRS[vd][0], y + DIRS[vd][1]], [x + DIRS[hd][0] + DIRS[vd][0], y + DIRS[hd][1] + DIRS[vd][1]]]; face = hd
    when :look
      seq = [[4, 6, 8, 6], [6, 8, 4, 8], [8, 4, 6, 4]][eid % 3]
      seq.each { |d| list += [mc(DIRS[d][3]), wait.(100 + 20 * (eid % 3))] }
      face = seq.last
    end
    list << mc(0)
    tiles.each { |t| taken[t] = true }
    route = set(dup(iv(pg, :move_route)), repeat: true, skippable: false, list: list)   # blocked: wait, so the pattern keeps its shape
    iv(e, :pages).each do |p|
      next if iv(p, :move_type) == 3
      set(p, move_type: 3, move_speed: 2, move_frequency: 3, move_route: dup(route), walk_anime: true, direction_fix: false)
      set(iv(p, :graphic), direction: face) if iv(iv(p, :graphic), :direction) == 2 || pick[0] != :look
    end
    report << "#{id} #{n}: #{pick[0]}"
  end
  File.binwrite(f, Marshal.dump(m))
end
puts report
puts "#{report.size} people moving"
