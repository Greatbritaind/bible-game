# Map Editor data: turns the game's maps into files the browser map editor (a Claude artifact) reads.
# Usage: ruby tools/mapeditor/export.rb GAME_DIR OUT_DIR
#   OUT_DIR/data/index.json   map list (tree), tilesets, version
#   OUT_DIR/data/maps.json    every map: size, tileset, tiles (base64 Int16, 3 layers), events, version hash
#   OUT_DIR/img/...           tileset, autotile and character pictures the maps use
require "json"
require "time"
require "digest"
require "fileutils"
require "base64"
require_relative "../rmxp/stubs.rb"

game, out = ARGV
abort "usage: export.rb GAME_DIR OUT_DIR" unless game && out
data = File.join(game, "Data")
gfx = File.join(game, "Graphics")
FileUtils.mkdir_p(%w[data img/tilesets img/autotiles img/characters].map { |d| File.join(out, d) })

def table(t)
  d = iv(t, :d)
  dims, xs, ys, zs, _n = d[0, 20].unpack("l<5")
  [xs, ys, zs, d[20..]]
end

# published file names: letters, digits, dot, dash, underscore only
def safe(name) = name.gsub(/[^A-Za-z0-9._-]/, "_")

# find a picture whatever its case / extension
def find_png(dir, name)
  return nil if name.nil? || name.empty?
  hit = Dir.glob(File.join(dir, "*")).find { |f| File.basename(f, ".*").casecmp?(name) && f =~ /\.png\z/i }
  hit
end

infos = Marshal.load(File.binread(File.join(data, "MapInfos.rxdata")))
module GameData; class MapMetadata; end; end
mdata = Marshal.load(File.binread(File.join(data, "map_metadata.dat")))
tilesets = Marshal.load(File.binread(File.join(data, "Tilesets.rxdata")))
maps = {}
list = []
used_ts = {}
chars = {}

infos.keys.sort.each do |id|
  file = File.join(data, format("Map%03d.rxdata", id))
  next unless File.exist?(file)
  raw = File.binread(file)
  m = Marshal.load(raw)
  w, h, z, cells = table(iv(m, :data))
  tsid = iv(m, :tileset_id)
  used_ts[tsid] = true
  evs = iv(m, :events).values.sort_by { |e| iv(e, :id) }.map do |e|
    pages = iv(e, :pages)
    pg = pages[0]
    g = iv(pg, :graphic)
    cname = iv(g, :character_name).to_s
    chars[cname] = true unless cname.empty?
    dest = nil
    text = []
    pages.each do |p|
      iv(p, :list).each do |c|
        code = iv(c, :code)
        prm = iv(c, :parameters)
        dest ||= prm[1, 3] if code == 201 && prm[0] == 0
        text << prm[0].to_s.force_encoding("UTF-8").scrub("?") if (code == 101 || code == 401) && text.size < 40
      end
    end
    {
      id: iv(e, :id), name: iv(e, :name).to_s.force_encoding("UTF-8").scrub("?"), x: iv(e, :x), y: iv(e, :y),
      c: cname, dir: iv(g, :direction), pat: iv(g, :pattern), tile: iv(g, :tile_id), hue: iv(g, :character_hue),
      pages: pages.size, trig: iv(pg, :trigger), dest: dest, text: text
    }
  end
  v = Digest::SHA1.hexdigest(raw)[0, 12]
  info = infos[id]
  maps[id] = { w: w, h: h, ts: tsid, v: v, d: Base64.strict_encode64(cells), ev: evs }
  md = mdata[id]
  bgm = iv(m, :bgm)
  settings = {
    shown: md ? iv(md, :real_name).to_s.force_encoding("UTF-8").scrub("?") : "",
    outdoor: md ? !!iv(md, :outdoor_map) : false,
    weather: md && iv(md, :weather) ? [iv(md, :weather)[0].to_s, iv(md, :weather)[1].to_i] : nil,
    bgm: iv(m, :autoplay_bgm) && bgm ? iv(bgm, :name).to_s : "",
  }
  list << { id: id, name: iv(info, :name).to_s.force_encoding("UTF-8").scrub("?"), parent: iv(info, :parent_id), order: iv(info, :order), w: w, h: h, ts: tsid, v: v, set: settings }
end

ts_out = {}
used_ts.keys.sort.each do |tsid|
  t = tilesets[tsid]
  name = iv(t, :tileset_name).to_s
  src = find_png(File.join(gfx, "Tilesets"), name)
  FileUtils.cp(src, File.join(out, "img/tilesets", safe(File.basename(src)))) if src
  autos = iv(t, :autotile_names).map do |a|
    s = find_png(File.join(gfx, "Autotiles"), a.to_s)
    FileUtils.cp(s, File.join(out, "img/autotiles", safe(File.basename(s)))) if s
    s ? safe(File.basename(s)) : nil
  end
  ts_out[tsid] = {
    name: iv(t, :name).to_s, image: src ? safe(File.basename(src)) : nil, autotiles: autos,
    passages: Base64.strict_encode64(table(iv(t, :passages))[3]),
    priorities: Base64.strict_encode64(table(iv(t, :priorities))[3]),
    terrain: Base64.strict_encode64(table(iv(t, :terrain_tags))[3]),
  }
end

# every picture in Characters (not just the ones on maps), sorted into groups for the "how they look" picker
# story characters: there is only ONE of each in the game, so they get their own group (don't reuse them for extras)
STORY = ["DAWSON", "aBaruch", "aOld Scribe", "aPlayer's Mom", "NPC Hannah", "NPC Jotham", "Bride NPC", "Groom NPC", "Trainer_BIG MAN", "trainer_RIVAL1", "trainer_RIVAL2"]
CUSTOM_MEN = ["Man 2", "Man 6", "NPC Apprentice", "NPC Gad", "NPC Sadducee2", "NPC Stonecutter", "NPC Zealot",
              "Trainer_FISHERMAN", "Trainer_OLD FISHERMAN", "Trainer_SHEPHERD", "Trainer_TENTMAKER", "aFarmer 2", "aFisherman2", "aJudean Trainer 1",
              "aNPC Pharisee2", "aNPC Pharisee3", "aNPC Pharisee4", "aNPC Sadducee (1)", "aOld Man 1", "aRoman Soldier1",
              "trainer_BAKER", "trainer_PHARISEE", "trainer_ROMANSOLDIER", "trainer_SADDUCEE", "boat_FISHERMAN"]
CUSTOM_WOMEN = ["Market Vendor2", "aMarket Vendor1", "trainer_SPICETRADER", "NPC Miriam", "NPC Stonecutter Woman", "NPC Tirzah", "NPC Zealot Woman", "Women 4", "aWoman 1", "aWoman 2",
                "trainer_ELDER_F", "trainer_VENDOR_F", "trainer_WEAVER"]
CUSTOM_KIDS = ["trainer_LITTLEGIRL1", "trainer_LITTLEGIRL2"]
CUSTOM_THINGS = ["Jars Sprite Sheet"]
STOCK_WOMEN = %w[03 11 14 16 22 23 26 28].map { |n| "NPC #{n}" } +
              %w[AROMALADY BEAUTY CHANNELER COOLTRAINER_F CRUSHGIRL LADY LASS PAINTER PICNICKER POKEMONRANGER_F PSYCHIC_F SWIMMER_F SWIMMER2_F TEAMROCKET_F].map { |n| "trainer_#{n}" }
STOCK_KIDS = %w[02 05 08 25 29].map { |n| "NPC #{n}" } + %w[BUGCATCHER TUBER_F TUBER_M TUBER2_F TUBER2_M TWINS YOUNGSTER].map { |n| "trainer_#{n}" }
def char_group(c)
  return ["Our game", "Story characters (only one of each)"] if STORY.include?(c)
  return ["Our game", "Men"] if CUSTOM_MEN.include?(c)
  return ["Our game", "Women"] if CUSTOM_WOMEN.include?(c)
  return ["Our game", "Children"] if CUSTOM_KIDS.include?(c)
  return ["Our game", "Things"] if CUSTOM_THINGS.include?(c)
  return ["Came with Essentials", "Pokémon"] if c =~ /\APokemon /
  return ["Came with Essentials", "Player (riding, surfing…)"] if c =~ /\A(boy_|girl_|base_|fly_)/
  return ["Came with Essentials", "Famous trainers"] if c =~ /\Atrainer_(LEADER|ELITEFOUR|POKEMONTRAINER|RIVAL|CHAMPION|PROFESSOR|ROCKETBOSS)/
  return ["Came with Essentials", "Women"] if STOCK_WOMEN.include?(c)
  return ["Came with Essentials", "Children"] if STOCK_KIDS.include?(c)
  return ["Came with Essentials", "Berry trees"] if c =~ /\Aberrytree/
  return ["Came with Essentials", "Things"] if c =~ /\A(Object |doors|phone|e4wall|elevatorwall|Healing balls)/
  return ["Our game", "Other"] unless c =~ /\A(NPC \d|trainer_)/
  ["Came with Essentials", "Men"]
end
Dir.glob(File.join(gfx, "Characters", "*.png")).each { |f| chars[File.basename(f, ".*")] = true }
char_out = {}
char_groups = {}
chars.keys.sort.each do |c|
  s = find_png(File.join(gfx, "Characters"), c)
  next unless s
  FileUtils.cp(s, File.join(out, "img/characters", safe(File.basename(s))))
  char_out[c] = safe(File.basename(s))
  char_groups[c] = char_group(c)
end

# What the editor should know beyond the maps: sends already in the game, Claude's changes (the last
# one gets a "before" picture for the before/after slider), and when the PC was last saved.
repo = File.dirname(File.expand_path(game))
state_file = File.join(__dir__, "state.json")
state = File.exist?(state_file) ? JSON.parse(File.read(state_file)) : {}
changes = (state["changes"] || []).last(30)
if (last = changes.last) && last["before"]
  last["maps"].each do |mid|
    raw = `git -C #{repo} show #{last["before"]}:game/Data/#{format("Map%03d.rxdata", mid)} 2>/dev/null`
    next if raw.empty? || !maps[mid.to_i]
    w, h, _z, cells = table(iv(Marshal.load(raw), :data))
    maps[mid.to_i][:prev] = Base64.strict_encode64(cells)
    maps[mid.to_i][:prevW] = w
    maps[mid.to_i][:prevH] = h
  end
end
sha = `git -C #{repo} rev-parse --short HEAD 2>/dev/null`.strip
index = { version: "#{sha}-#{Time.now.utc.strftime('%Y%m%d%H%M')}", built: Time.now.utc.iso8601, maps: list, tilesets: ts_out, characters: char_out, charGroups: char_groups,
          musicPreview: Dir.glob(File.join(out, "music", "*.mp3")).map { |f| File.basename(f, ".mp3") },
          music: Dir.glob(File.join(gfx, "../Audio/BGM/*")).map { |f| File.basename(f, ".*") }.uniq.sort,
          applied: state["applied"] || [], changes: changes.map { |c| c.slice("at", "note", "maps") }, pcSaved: state["pcSaved"] }
File.write(File.join(out, "data/index.json"), JSON.generate(index))
File.write(File.join(out, "data/maps.json"), JSON.generate(maps))
puts "#{list.size} maps, #{ts_out.size} tilesets, #{char_out.size} characters → #{out}"
