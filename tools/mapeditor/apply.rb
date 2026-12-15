# Writes a Map Editor send into the game's map files.
# Usage: ruby tools/mapeditor/apply.rb GAME_DIR SEND.json [SEND_ID]
#   SEND.json is the send document from the editor's "sends" collection (ArtifactData get).
#   Tiles change only where the map still has the value the editor started from; anything changed
#   in the meantime (on the PC, or by Claude) is kept and reported as a clash.
# Prints a report; exits 1 if nothing could be applied.
require "json"
require "base64"
require "digest"
require_relative "../rmxp/stubs.rb"
module GameData; class MapMetadata; end; end

game, file, send_id = ARGV
abort "usage: apply.rb GAME_DIR SEND.json [SEND_ID]" unless game && file
data = File.join(game, "Data")
send = JSON.parse(File.read(file))
send = send["data"] if send["data"].is_a?(Hash) && send["data"]["maps"]

def table_parts(t)
  d = iv(t, :d)
  _dims, xs, ys, zs, _n = d[0, 20].unpack("l<5")
  [xs, ys, zs, d[20..].unpack("s<*")]
end
def make_table(t, w, h, cells)
  t.d = [3, w, h, 3, w * h * 3].pack("l<5") + cells.pack("s<*")
  t
end
mapfile = ->(id) { File.join(data, format("Map%03d.rxdata", id)) }

infos = Marshal.load(File.binread(File.join(data, "MapInfos.rxdata")))
report = []
changed_any = false
new_ids = {}
settings = []

# facing and picture: every page that looks like the first page gets the new look
relook = lambda do |e, dir, cname, tile = nil|
  pages = iv(e, :pages)
  g0 = iv(pages[0], :graphic)
  match = [iv(g0, :character_name).to_s, iv(g0, :tile_id)]
  pages.each do |pg|
    g = iv(pg, :graphic)
    next unless [iv(g, :character_name).to_s, iv(g, :tile_id)] == match
    g.instance_variable_set(:@direction, dir.to_i) if [2, 4, 6, 8].include?(dir.to_i)
    if cname && !cname.to_s.empty? && cname.to_s != match[0]
      g.instance_variable_set(:@character_name, cname.to_s)
      g.instance_variable_set(:@tile_id, 0)
      g.instance_variable_set(:@pattern, 0)
    elsif (cname.nil? || cname.to_s.empty?) && tile.to_i >= 384 && tile.to_i != match[1]
      g.instance_variable_set(:@character_name, "")
      g.instance_variable_set(:@tile_id, tile.to_i)
      g.instance_variable_set(:@pattern, 0)
    end
  end
end
# copies are taken from the maps as they were before this send (a move = copy here + remove there)
originals = {}
send["maps"].each { |m| (m["add"] || []).each { |a| fid = a["from"][0].to_i; originals[fid] ||= File.binread(mapfile.(fid)) if File.exist?(mapfile.(fid)) } }
send["maps"].each do |m|
  label = m["name"] || m["id"]
  if m["isNew"]
    src_id = m["isNew"]["copyOf"].to_i
    id = (infos.keys.max || 0) + 1
    id += 1 while File.exist?(mapfile.(id))
    map = Marshal.load(File.binread(mapfile.(src_id)))
    info = Marshal.load(Marshal.dump(infos[src_id]))
    info.instance_variable_set(:@name, m["isNew"]["name"].to_s)
    info.instance_variable_set(:@parent_id, m["isNew"]["parent"].to_i)
    info.instance_variable_set(:@order, infos.values.map { |v| iv(v, :order) }.max + 1)
    infos[id] = info
    new_ids[m["id"]] = id
    if m["isNew"]["blank"]
      # a blank map: only the setup (tileset, etc.) comes from the source; no people, no music
      iv(map, :events).clear
      map.instance_variable_set(:@autoplay_bgm, false)
      report << "NEW blank map #{id} \"#{m['isNew']['name']}\" (tiles of #{src_id}, under #{m['isNew']['parent']})"
    else
      report << "NEW map #{id} \"#{m['isNew']['name']}\" (copy of #{src_id}, under #{m['isNew']['parent']})"
    end
  else
    id = m["id"].to_i
    raw = File.binread(mapfile.(id))
    map = Marshal.load(raw)
    v = Digest::SHA1.hexdigest(raw)[0, 12]
    report << "#{label} (map #{id}): #{v == m['v'] ? 'unchanged since the editor opened it' : 'CHANGED since the editor opened it (merging tile by tile)'}"
  end
  t = iv(map, :data)
  w, h, _z, cells = table_parts(t)
  if m["full"]
    nw, nh = m["full"]["w"].to_i, m["full"]["h"].to_i
    full = Base64.decode64(m["full"]["d"]).unpack("s<*")
    if !m["isNew"] && (nw != w || nh != h)
      report << "  resized #{w}x#{h} -> #{nw}x#{nh}"
    end
    w, h, cells = nw, nh, full
  end
  ok = clash = 0
  # (tile numbers are for the size the editor had: if this map has since changed size, place each tile at
  # the same spot (x, y, layer) instead of the same position in the data)
  bw, bh = m["bw"].to_i, m["bh"].to_i
  if bw > 0 && bh > 0 && !m["full"] && (bw != w || bh != h)
    report << "  (made on the #{bw}x#{bh} map; now #{w}x#{h}: tiles placed by spot)"
    m["cells"] = (m["cells"] || []).filter_map do |i, old, nv|
      z, r = i.divmod(bw * bh); y, x = r.divmod(bw)
      [z * w * h + y * w + x, old, nv] if x < w && y < h && z < 3
    end
  end
  (m["cells"] || []).each do |i, old, nv|
    next if i >= cells.size
    if cells[i] == old || cells[i] == nv || ENV["FORCE"]   # FORCE=1: sends all from one editor, in order
      cells[i] = nv
      ok += 1
    else
      clash += 1
    end
  end
  report << "  #{ok} tiles changed" if ok > 0
  report << "  #{clash} tiles NOT changed: they were changed somewhere else since" if clash > 0
  make_table(t, w, h, cells)
  map.instance_variable_set(:@width, w)
  map.instance_variable_set(:@height, h)
  evs = iv(map, :events)
  (m["ev"] || []).each do |eid, ox, oy, x, y|
    e = evs[eid.to_i]
    unless e
      report << "  event #{eid}: not on this map any more, skipped"
      next
    end
    if [iv(e, :x), iv(e, :y)] != [ox, oy] && [iv(e, :x), iv(e, :y)] != [x, y]
      report << "  #{iv(e, :name)}: was moved somewhere else since; moved it to the editor's spot anyway"
    end
    e.instance_variable_set(:@x, x.to_i.clamp(0, w - 1))
    e.instance_variable_set(:@y, y.to_i.clamp(0, h - 1))
    report << "  moved #{iv(e, :name)} (#{ox},#{oy}) -> (#{x},#{y})"
  end
  # people and doors removed in the editor
  (m["del"] || []).each do |eid|
    e = evs.delete(eid.to_i)
    report << (e ? "  removed #{iv(e, :name)} (#{iv(e, :x)},#{iv(e, :y)})" : "  event #{eid}: already gone")
  end
  # copies: the whole event (every page, what it says and does), with a new id
  (m["add"] || []).each do |a|
    from_map, from_id = a["from"]
    src_map = originals[from_map.to_i] ? Marshal.load(originals[from_map.to_i]) : map
    src = iv(src_map, :events)[from_id.to_i]
    unless src
      report << "  copy of event #{from_id} from map #{from_map}: not found, skipped"
      next
    end
    e = Marshal.load(Marshal.dump(src))
    nid = (evs.keys.max || 0) + 1
    e.instance_variable_set(:@id, nid)
    e.instance_variable_set(:@x, a["x"].to_i.clamp(0, w - 1))
    e.instance_variable_set(:@y, a["y"].to_i.clamp(0, h - 1))
    evs[nid] = e
    if (look = a["ev"]).is_a?(Hash)
      g0 = iv(iv(e, :pages)[0], :graphic)
      same = look["dir"].to_i == iv(g0, :direction) && look["c"].to_s == iv(g0, :character_name).to_s && (look["c"].to_s != "" || look["tile"].to_i == iv(g0, :tile_id))
      relook.(e, look["dir"], look["c"], look["tile"]) unless same
      e.instance_variable_set(:@name, look["name"].to_s) if look.key?("name") && look["name"].to_s != iv(e, :name).to_s
    end
    cmds = iv(e, :pages).flat_map { |pg| iv(pg, :list) }
    flags = []
    flags << "it's a door: still leads to the same place" if cmds.any? { |c| iv(c, :code) == 201 }
    flags << "it's a trainer: same battle and lines as the original" if iv(e, :name).to_s =~ /Trainer\(/ || cmds.any? { |c| [355, 655, 111, 108].include?(iv(c, :code)) && iv(c, :parameters).join(" ") =~ /TrainerBattle|pbTrainerBattle|Battle:/ }
    flags << "it uses story switches, so it changes when the original does" if iv(e, :pages).size > 1
    report << "  copied #{iv(e, :name)} from map #{from_map} to (#{a['x']},#{a['y']}) as event #{nid}" + (flags.empty? ? "" : " — CHECK: #{flags.join('; ')}")
  end
  (m["look"] || []).each do |eid, dir, cname, tile|
    e = evs[eid.to_i]
    unless e
      report << "  event #{eid}: not on this map any more, look not changed"
      next
    end
    before = iv(iv(iv(e, :pages)[0], :graphic), :character_name).to_s
    relook.(e, dir, cname, tile)
    facing = { 2 => "down", 4 => "left", 6 => "right", 8 => "up" }[dir.to_i]
    report << "  #{iv(e, :name)}: faces #{facing}" + (cname.to_s.empty? || cname.to_s == before ? "" : ", now looks like #{cname}") + (cname.to_s.empty? && tile.to_i >= 384 ? ", now drawn as tile #{tile}" : "")
  end
  (m["names"] || []).each do |eid, nm|
    e = evs[eid.to_i]
    next report << "  event #{eid}: not on this map any more, not renamed" unless e
    report << "  renamed \"#{iv(e, :name)}\" to \"#{nm}\""
    e.instance_variable_set(:@name, nm.to_s)
  end
  evs.each_value do |e|
    next if iv(e, :x) < w && iv(e, :y) < h
    report << "  #{iv(e, :name)} was outside the new size; moved to the edge"
    e.instance_variable_set(:@x, iv(e, :x).clamp(0, w - 1))
    e.instance_variable_set(:@y, iv(e, :y).clamp(0, h - 1))
  end
  if (st = m["set"])
    settings << [id, st]
    unless st["bgm"].to_s.empty?
      bgm = iv(map, :bgm) || RPG::AudioFile.allocate
      bgm.instance_variable_set(:@name, st["bgm"].to_s)
      bgm.instance_variable_set(:@volume, iv(bgm, :volume) || 100)
      bgm.instance_variable_set(:@pitch, iv(bgm, :pitch) || 100)
      map.instance_variable_set(:@bgm, bgm)
      map.instance_variable_set(:@autoplay_bgm, true)
    end
  end
  File.binwrite(mapfile.(id), Marshal.dump(map))
  changed_any = true
end

unless new_ids.empty?
  File.binwrite(File.join(data, "MapInfos.rxdata"), Marshal.dump(infos))
  # new interiors copy their source map's metadata (town map spot), named after the new map
  dat = File.join(data, "map_metadata.dat")
  md = Marshal.load(File.binread(dat))
  send["maps"].select { |m| m["isNew"] }.each do |m|
    src = md[m["isNew"]["copyOf"].to_i] or next
    e = Marshal.load(Marshal.dump(src))
    e.instance_variable_set(:@id, new_ids[m["id"]])
    e.instance_variable_set(:@real_name, m["isNew"]["name"].to_s)
    md[new_ids[m["id"]]] = e
  end
  File.binwrite(dat, Marshal.dump(md))
end

# map settings: list name, name shown on arrival, outdoors, weather (map_metadata.dat and PBS/map_metadata.txt)
unless settings.empty?
  dat = File.join(data, "map_metadata.dat")
  md = Marshal.load(File.binread(dat))
  pbs = File.join(game, "PBS/map_metadata.txt")
  raw = File.binread(pbs).force_encoding("UTF-8")
  nl = raw.include?("\r\n") ? "\r\n" : "\n"
  settings.each do |id, st|
    infos[id].instance_variable_set(:@name, st["name"].to_s) unless st["name"].to_s.empty?
    e = md[id]
    unless e
      e = GameData::MapMetadata.allocate
      md.values.first.instance_variables.each { |v| e.instance_variable_set(v, nil) }
      e.instance_variable_set(:@id, id)
      e.instance_variable_set(:@flags, [])
      e.instance_variable_set(:@pbs_file_suffix, "")
      md[id] = e
    end
    shown = st["shown"].to_s
    weather = st["weather"] ? [st["weather"][0].to_sym, st["weather"][1].to_i] : nil
    e.instance_variable_set(:@real_name, shown.empty? ? nil : shown)
    e.instance_variable_set(:@outdoor_map, st["outdoor"] ? true : nil)
    e.instance_variable_set(:@weather, weather)
    key = format("%03d", id)
    re = /^\[#{key}\][^\n]*\n(?:(?!\[|#-).*\n)*/
    block = raw[re] || "[#{key}]   # #{st['name']}#{nl}"
    body = block.lines.drop(1).reject { |l| l =~ /^(Name|Outdoor|Weather) = / }
    head = ["[#{key}]   # #{st['name']}#{nl}"]
    head << "Name = #{shown}#{nl}" unless shown.empty?
    head << "Outdoor = true#{nl}" if st["outdoor"]
    head << "Weather = #{weather[0]},#{weather[1]}#{nl}" if weather
    nb = (head + body).join
    raw = raw[re] ? raw.sub(re) { nb } : raw.rstrip + "#{nl}#-------------------------------#{nl}" + nb
    report << "#{st['name']} (map #{id}) settings: shown \"#{shown}\", #{st['outdoor'] ? 'outdoors' : 'indoors'}, weather #{weather ? weather.join(' ') : 'none'}#{st['bgm'].to_s.empty? ? '' : ", music #{st['bgm']}"}"
  end
  File.binwrite(dat, Marshal.dump(md))
  File.binwrite(pbs, raw)
  File.binwrite(File.join(data, "MapInfos.rxdata"), Marshal.dump(infos))
end

# tile settings (they live in the tileset, so every map using it changes): on top (priority), walk, counter
unless (send["tilesets"] || []).empty?
  tsf = File.join(data, "Tilesets.rxdata")
  tilesets = Marshal.load(File.binread(tsf))
  send["tilesets"].each do |ts|
    t = tilesets[ts["id"].to_i] or next
    { "prio" => :priorities, "pass" => :passages }.each do |k, ivar|
      tab = iv(t, ivar)
      d = iv(tab, :d)
      head, vals = d[0, 20], d[20..].unpack("s<*")
      n = 0
      (ts[k] || []).each do |tid, old, nv|
        next if tid >= vals.size
        report << "  tile #{tid}: #{k} was changed somewhere else since; set it anyway" if vals[tid] != old && vals[tid] != nv
        vals[tid] = nv
        n += 1
      end
      tab.d = head + vals.pack("s<*")
      report << "Tiles \"#{iv(t, :name)}\": #{n} #{k == 'prio' ? 'on-top settings' : 'walk/counter settings'} changed" if n > 0
    end
  end
  File.binwrite(tsf, Marshal.dump(tilesets))
  changed_any = true
end

if changed_any
  sys = File.join(data, "System.rxdata")
  s = Marshal.load(File.binread(sys))
  s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
  File.binwrite(sys, Marshal.dump(s))
end

if send_id
  state_file = File.join(__dir__, "state.json")
  state = File.exist?(state_file) ? JSON.parse(File.read(state_file)) : {}
  (state["applied"] ||= []) << send_id unless (state["applied"] ||= []).include?(send_id)
  File.write(state_file, JSON.pretty_generate(state) + "\n")
end
puts report
puts "new map ids: #{new_ids.to_json}" unless new_ids.empty?
exit(changed_any ? 0 : 1)
