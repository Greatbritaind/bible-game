# Class sessions (multiplayer). Classmates who joined the same class code see each other walk around.
# They are only pictures: they walk through everything and never start events, battles or cutscenes.
# The page (mp.ts) talks to the server; this file:
#  - sends where the player is, and draws the classmates on the same map (with name tags and emotes);
#  - reads the "class inbox": teacher events (gifts, bonus time, rare swarms, Bible questions),
#    the player's own emotes, and the steps of trades;
#  - runs fair trades: walk up to a classmate and press the action button.
module RTJMP
  NAME_W = 112
  EMOTE_FRAMES = 120
  EMOTE_FILES = { 1 => "emote_exclaim", 2 => "emote_question", 3 => "emote_heart", 4 => "emote_wave", 5 => "emote_happy" }.freeze

  # A classmate on this map: a character that walks toward wherever the classmate is now.
  # Built after the game's scripts load (it needs Game_Character).
  def self.define_ghost
    return if const_defined?(:Ghost, false)
    const_set(:Ghost, Class.new(Game_Character) do
      attr_accessor :target, :tdir, :label, :uid, :emote_seq, :work
      def initialize(map)
        super(map)
        @through = true
        @walk_anime = true
        @step_anime = false
        @move_speed = 4
        @target = nil
        @tdir = 2
        @emote_seq = nil
      end

      def graphic=(name)
        @character_name = name
      end

      def name = "classmate"
      def can_move_in_direction?(*) = true
      def passable?(*) = true
      def check_event_trigger_touch(*) = false
      def increase_steps; end
      def pbCheckEventTriggerAfterTurning; end

      def update
        super
        return if moving? || !@target
        tx, ty = @target
        dx = tx - @x
        dy = ty - @y
        far = dx.abs + dy.abs
        if far > 12   # (only a real jump, like a door or a warp, puts them there at once)
          moveto(tx, ty)
          @direction = @tdir
        elsif far > 0
          # the further behind, the faster they walk to catch up (a classmate running, or with the
          # market's shoes, is seen taking every step instead of hopping)
          @move_speed = far >= 4 ? 6 : far >= 2 ? 5 : 4
          if dx.abs >= dy.abs then (dx > 0 ? move_right : move_left)
          else (dy > 0 ? move_down : move_up)
          end
        elsif @direction != @tdir
          @direction = @tdir
        end
      end
    end)
  end

  @ghosts = {}       # uid => Ghost
  @sprites = {}      # uid => [Sprite_Character, name sprite]
  @emotes = {}       # :me or uid => [sprite, frames left]
  @last = nil
  @map_id = nil
  @frame = 0
  @active = false
  @busy = false
  @inbox_last = 0
  @queue = []        # things to show when it's safe: gifts, questions, trade requests
  @trade_msgs = []   # trade steps waiting to be read by a trade in progress
  @swarm = nil
  @bonus_until = nil
  @checked_pending = false

  class << self
    attr_reader :ghosts, :ready
  end

  def self.on_map?
    defined?(Scene_Map) && $scene.is_a?(Scene_Map) && $game_map && $game_player && $player && !($game_temp && $game_temp.in_battle)
  end

  def self.now = System.uptime

  # ---------------------------------------------------------------- every frame (from Graphics.update)
  def self.update
    @frame += 1
    install_late unless @late_done
    @active = RGSSRuntime.call(:mp_active).to_i == 1 if @frame % 30 == 1
    poll_inbox   # (every frame: one number to check, and Stop / Fish again feel instant)
    update_force
    unless @active
      clear unless @ghosts.empty?
      @last = nil
    end
    return unless on_map?
    RTJBalls.check if @frame % 60 == 0
    shaymin_check
    # (class maps: the Pokémon stops following, session or not; checked again now and then in case
    # something brought it back)
    if defined?(FollowingPkmn) && class_room? && (@fol_map != $game_map.map_id || (@frame % 20 == 0 && (FollowingPkmn.active? rescue false)))
      (FollowingPkmn.refresh(false) rescue nil)
    end
    @fol_map = $game_map.map_id
    if @active
      if @map_id != $game_map.map_id
        clear
        $game_player.refresh_charset rescue nil   # (the class character on and off)
        (FollowingPkmn.refresh(false) rescue nil) if defined?(FollowingPkmn)   # (no Pokémon following in the class games)
      end
      @map_id = $game_map.map_id
      s = state
      if s != @last
        @last = s
        RGSSRuntime.call(:mp_send, s)
      end
      receive if @frame % 3 == 0
      share_profile if @frame % 200 == 7
      @ghosts.each_value(&:update)
      update_sprites
    end
    watch_update if watching?
    update_emotes
    update_zones
    update_bodies
    update_egypt
    update_dark
    update_marks
    update_maze_spots
    # the synagogue (wolves, map 143) is quiet: the music stops inside and comes back outside
    if @music_map != $game_map.map_id
      if $game_map.map_id == 143
        @quiet_bgm = $game_system.playing_bgm rescue nil
        pbBGMFade(0.6) rescue nil
      elsif @music_map == 143 && @quiet_bgm
        pbBGMPlay(@quiet_bgm) rescue nil
        @quiet_bgm = nil
      end
      @music_map = $game_map.map_id
    end
    # the class character only in the class games (and only while in class): put the player's own
    # look back as soon as that's no longer true (also after loading a save made with it on)
    want = wolf_skin
    if !@skin_checked || want != @skin_shown || @skin_map != $game_map.map_id
      @skin_checked = true
      @skin_shown = want
      @skin_map = $game_map.map_id
      $game_player.instance_variable_set(:@charsetData, nil) if want.nil?   # (makes the game work out the player's own picture again)
      $game_player.refresh_charset rescue nil
    end
    (pbDismountBike rescue nil) if $PokemonGlobal&.bicycle && class_lobby?   # (no bikes in the class game rooms)
    # nothing from the class games goes out with the player: a ghost (see-through, walks through
    # walls) or a power-up wears off as soon as they're out of those rooms
    unless wolf_here?
      unghost if @wolf_asleep
    end
    @fx_until = nil if @fx_until && $game_map.map_id != FC_MAP
    @fc_stray = 0 unless $game_map.map_id == FC_MAP
    @wolf_stray = 0 unless wolf_here?
    @fish_stray = 0 unless fish_here?
    @eg_stray = 0 unless egypt_here?
    return if @busy
    if safe?
      check_fc_room
      check_wolf_room
      check_fish_room
      check_egypt_room
    end
    fish_near_check
    if !@checked_pending && pending && safe? && (@pending_retry_at.nil? || now > @pending_retry_at)
      @checked_pending = true
      check_pending
    end
    if $__warp && !$__warp.empty? && safe?
      w = $__warp
      $__warp = nil
      @queue << { "k" => "warp", "to" => w }
    end
    run_queue if !@queue.empty? && (safe? || (urgent? && !@busy && RTJAutoSave.safe?(true)))   # (urgent moves don't wait for the player to stop walking)
    # the action button on a classmate (in Wolves: scatter, or find someone asleep), even mid-step
    return if watching?
    if @active && Input.trigger?(Input::USE) && @fish_on && fish_here? && !@fish_near.to_s.empty? && safe? && !@rod_out
      fish_use(@fish_near)
    elsif @active && Input.trigger?(Input::USE) && (safe? || (@wolf_on && wolf_here? && !@busy && RTJAutoSave.safe?(true)))
      if @eg_on && egypt_here? then egypt_meet
      elsif @wolf_on && wolf_here? then wolf_action
      else talk_to_classmate
      end
    end
  rescue StandardError => e
    puts "[mp] #{e.class}: #{e.message} #{e.backtrace&.first}" if $__debug
  end

  def self.safe?
    return false if @busy
    return false unless defined?(RTJAutoSave) && RTJAutoSave.safe?
    return false if $game_player.moving?
    true
  end

  # The player's map, tile, facing and look, sent whenever one of them changes
  def self.state
    name = $player.name.to_s.gsub(/[|\n]/, " ")[0, 16]
    place = ($game_map.name rescue "").to_s.gsub(/[|\n]/, " ")[0, 32]
    [$game_map.map_id, $game_player.x, $game_player.y, $game_player.direction,
     $game_player.character_name.to_s.gsub(/[|\n]/, ""), name, place].join("|")
  end

  # One line per classmate on this map: uid|name|x|y|direction|emoteSeq|emote|character graphic
  def self.receive
    text = RGSSRuntime.call(:mp_read).to_s
    return if text == "~"
    seen = {}
    text.each_line do |line|
      uid, name, x, y, d, es, e, gfx, work = line.chomp.split("|", 9)
      next if uid.nil? || uid.empty? || gfx.nil?
      seen[uid] = true
      g = @ghosts[uid]
      unless g
        g = Ghost.new($game_map)
        g.moveto(x.to_i, y.to_i)
        g.uid = uid
        g.emote_seq = es.to_i # don't replay an old emote
        @ghosts[uid] = g
      end
      g.graphic = gfx unless gfx.empty?
      g.target = [x.to_i, y.to_i]
      g.tdir = [2, 4, 6, 8].include?(d.to_i) ? d.to_i : 2
      g.label = name
      g.work = work.to_i
      if es.to_i != g.emote_seq
        g.emote_seq = es.to_i
        show_emote(uid, e.to_i)
      end
    end
    (@ghosts.keys - seen.keys).each { |uid| remove(uid) }
  end

  def self.update_sprites
    vp = Spriteset_Map.viewport
    @ghosts.each do |uid, g|
      sp, tag = @sprites[uid]
      if sp.nil? || sp.disposed?
        sp = Sprite_Character.new(vp, g)
        tag = Sprite.new(vp)
        tag.bitmap = Bitmap.new(NAME_W, 20)
        tag.instance_variable_set(:@label, nil)
        @sprites[uid] = [sp, tag]
      end
      sp.update
      if tag.instance_variable_get(:@label) != g.label
        tag.instance_variable_set(:@label, g.label)
        b = tag.bitmap
        b.clear
        b.font.size = 13
        b.font.bold = true
        b.font.color = Color.new(40, 40, 48)
        [[-1, 0], [1, 0], [0, -1], [0, 1]].each { |ox, oy| b.draw_text(ox, 2 + oy, NAME_W, 16, g.label.to_s, 1) }
        b.font.color = Color.new(255, 255, 255)
        b.draw_text(0, 2, NAME_W, 16, g.label.to_s, 1)
      end
      tag.x = g.screen_x - NAME_W / 2
      tag.y = g.screen_y - 68
      tag.z = 3500
      # the wolves' night: classmates out of the light are as dim as the map (the dark covers them);
      # their names only show in the light
      seen = lit(g.screen_x, g.screen_y - 16)
      tag.visible = sp.visible && seen > 0.05
      tag.opacity = (255 * seen).round
      update_work_bar(uid, g, sp, seen)
    end
  end

  # Wolves long jobs: a little bar over a classmate who's working (only in the light)
  def self.update_work_bar(uid, g, sp, seen)
    @work_bars ||= {}
    bar = @work_bars[uid]
    w = g.work.to_i
    if w <= 0 || seen <= 0.05 || !sp.visible
      bar.visible = false if bar
      return
    end
    if bar.nil? || bar.disposed?
      bar = Sprite.new(Spriteset_Map.viewport)
      bar.bitmap = Bitmap.new(36, 8)
      bar.z = 3500
      @work_bars[uid] = bar
    end
    if bar.instance_variable_get(:@w) != w
      bar.instance_variable_set(:@w, w)
      b = bar.bitmap
      b.fill_rect(0, 0, 36, 8, Color.new(27, 35, 71))
      b.fill_rect(1, 1, 34, 6, Color.new(255, 248, 230))
      b.fill_rect(1, 1, (34 * w / 100.0).round, 6, Color.new(70, 170, 90))
    end
    bar.visible = true
    bar.opacity = (255 * seen).round
    bar.x = g.screen_x - 18
    bar.y = g.screen_y - 84
  end

  def self.remove(uid)
    bar = (@work_bars ||= {}).delete(uid)
    if bar
      bar.bitmap&.dispose
      bar.dispose
    end
    @ghosts.delete(uid)
    sp, tag = @sprites.delete(uid)
    sp&.dispose
    if tag
      tag.bitmap&.dispose
      tag.dispose
    end
    hide_emote(uid)
  end

  def self.clear
    @ghosts.keys.each { |uid| remove(uid) }
  end

  # ---------------------------------------------------------------- emotes
  def self.show_emote(who, e)
    file = EMOTE_FILES[e]
    return unless file
    hide_emote(who)
    sp = Sprite.new(Spriteset_Map.viewport)
    sp.bitmap = RPG::Cache.load_bitmap("Graphics/Pictures/Emotes/", file) rescue nil
    sp.z = 3600
    @emotes[who] = [sp, EMOTE_FRAMES]
  end

  def self.hide_emote(who)
    sp, = @emotes.delete(who)
    sp&.dispose
  end

  # ---------------------------------------------------------------- Four Corners: the colored corners
  # While the teacher has a question up, each answer is a corner of the Game Corner floor (the same
  # corners the teacher's page reads: see src/host.ts CORNERS). Drawn over the map, under messages.
  # The Four Corners room (map 136, tools/rmxp/four_corners_room.rb): each quarter of the floor is an
  # answer; the middle row and column are the walkway where everyone arrives.
  FC_MAP = 136
  FC_SPOT = [9, 8]
  CORNERS = [[3, 4, 8, 7], [10, 4, 15, 7], [3, 9, 8, 12], [10, 9, 15, 12]]   # x1, y1, x2, y2
  CORNER_COLORS = [[214, 69, 59], [43, 102, 201], [46, 150, 72], [214, 160, 28]]

  def self.update_zones
    # always shown in the room (all four until a question with fewer answers is up)
    want = on_map? && $game_map.map_id == FC_MAP ? (@zones.to_i > 0 ? @zones.to_i : 4) : 0
    if want != @zones_drawn
      (@zone_sprites || []).each { |sp| sp.bitmap&.dispose; sp.dispose }
      @zone_sprites = []
      @zones_drawn = want
      if want > 0
        @zone_vp ||= Viewport.new(0, 0, Graphics.width, Graphics.height).tap { |v| v.z = 50 }
        want.times do |i|
          x1, y1, x2, y2 = CORNERS[i]
          w, h = (x2 - x1 + 1) * 32, (y2 - y1 + 1) * 32
          bm = Bitmap.new(w, h)
          c = CORNER_COLORS[i]
          bm.fill_rect(0, 0, w, h, Color.new(c[0], c[1], c[2], 70))
          4.times { |k| bm.fill_rect(k, k, w - 2 * k, 1, Color.new(*c, 230)); bm.fill_rect(k, h - 1 - k, w - 2 * k, 1, Color.new(*c, 230))
                        bm.fill_rect(k, k, 1, h - 2 * k, Color.new(*c, 230)); bm.fill_rect(w - 1 - k, k, 1, h - 2 * k, Color.new(*c, 230)) }
          bm.font.size = 40
          bm.font.bold = true
          bm.font.color = Color.new(255, 255, 255)
          bm.draw_text(8, 4, 48, 44, (i + 1).to_s)
          sp = Sprite.new(@zone_vp)
          sp.bitmap = bm
          sp.instance_variable_set(:@tile, [x1, y1])
          @zone_sprites << sp
        end
      end
    end
    (@zone_sprites || []).each do |sp|
      x, y = sp.instance_variable_get(:@tile)
      sp.x = ((x * Game_Map::REAL_RES_X - $game_map.display_x) / Game_Map::X_SUBPIXELS).round
      sp.y = ((y * Game_Map::REAL_RES_Y - $game_map.display_y) / Game_Map::Y_SUBPIXELS).round
    end
  end

  def self.update_emotes
    @emotes.keys.each do |who|
      sp, left = @emotes[who]
      ch = who == :me ? $game_player : @ghosts[who]
      if ch.nil? || left <= 0 || sp.disposed?
        hide_emote(who)
        next
      end
      @emotes[who][1] = left - 1
      w = sp.bitmap ? sp.bitmap.width : 32
      sp.x = ch.screen_x - w / 2
      bob = left > EMOTE_FRAMES - 8 ? (EMOTE_FRAMES - left) * 2 - 16 : 0
      sp.y = ch.screen_y - 84 + (who == :me ? 12 : 0) + bob
      sp.opacity = left < 16 ? left * 16 : 255
    end
  end

  # ---------------------------------------------------------------- the class inbox
  # The teacher moving everyone (to a game, a meeting, back) happens right away: any card on the page
  # closes, and open menus and message boxes close by themselves (as if the player pressed Back)
  URGENT = %w[sit go_place gc_go fc_go fc_back wolf_go wolf_back wolf_meet wolf_unmeet wolf_sleep wolf_scatter fish_go fish_back egypt_go egypt_back egypt_move].freeze
  def self.urgent? = !@queue.empty? && @queue.any? { |q| URGENT.include?(q["k"]) } && !($game_temp && $game_temp.in_battle)
  def self.rush
    # the urgent ones go first (in the order they came)
    hot, rest = @queue.partition { |q| URGENT.include?(q["k"]) }
    @queue.replace(hot + rest)
    RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "close_cards" }))
  end
  # true while menus and messages are being closed for an urgent move (every other frame, so each
  # press counts once)
  def self.forcing_back? = @force_back == true && @frame.to_i.odd?
  def self.update_force
    calm = on_map? && !@busy && !@in_card && defined?(RTJAutoSave) && RTJAutoSave.safe?(true)
    @force_back = urgent? && !calm
  end

  def self.poll_inbox
    text = RGSSRuntime.call(:mp_inbox).to_s
    return if text == "~" || text.empty?
    top = @inbox_last
    text.each_line do |line|
      m = RTJTrade::JSON_LITE.parse(line) rescue nil
      next unless m.is_a?(Hash)
      id = m["id"].to_i
      next if id <= @inbox_last
      top = id if id > top
      handle(m)
      rush if URGENT.include?(m["k"]) && urgent?
    end
    if top > @inbox_last
      @inbox_last = top
      RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "ack", "id" => top }))
    end
  end

  def self.handle(m)
    case m["k"]
    when "watch"
      @watch = m["uid"].to_s.empty? ? nil : { uid: m["uid"].to_s, map: m["map"].to_i, x: m["x"].to_i, y: m["y"].to_i }
    when "emote" then show_emote(:me, m["e"].to_i)
    when "gift", "question" then @queue << m unless done?(m["ev"])
    when "bonus"
      @bonus_until = now + m["rem"].to_i / 1000.0
      puts "[mp] bonus on: #{bonus?} expcharm=#{$bag.has?(:EXPCHARM) rescue $!}" if $__debug
    when "swarm"
      species = (GameData::Species.get(m["species"].to_s.to_sym).id rescue (GameData::Species.get(m["species"].to_s.upcase.to_sym).id rescue nil))
      map = m["map"].to_i
      if species && map > 0
        @swarm = { map: map, species: species, level: m["level"].to_i.clamp(2, 60), until: now + m["rem"].to_i / 1000.0, name: m["place"].to_s }
        @queue << { "k" => "swarm_note", "ev" => m["ev"], "species" => species, "place" => m["place"].to_s } unless done?("note-" + m["ev"].to_s)
        if $__debug
          hits = 0
          200.times { e = [:RATTATA, 3]; swarm_species(e); hits += 1 if e[0] == species }
          puts "[mp] swarm #{species} lv#{@swarm[:level]} on map #{map} (here #{$game_map&.map_id}): #{hits}/200 swapped"
        end
      end
    when "trade_ask" then @queue << m
    when "gc_go", "gc_back", "go_place"
      unless done?(m["ev"])
        # (out of any class game now, in the order things happened: a game the teacher starts after
        # this still counts, even if the move itself waits for a battle or a message to end)
        quit_games if m["k"] == "gc_back"
        @queue << m
      end
    when "fc_go"
      @fc_on = true
      @queue.reject! { |q| q["k"] == "fc_back" }
      @queue << m
    when "fc_back"
      @fc_on = false
      @queue.reject! { |q| q["k"] == "fc_go" }
      @queue << m
    when "fx" then start_fx(m["kind"].to_s, m["s"].to_f)   # Four Corners power-ups (slow, freeze)
    # Wolves Among the Sheep (src/wolves.ts)
    when "wolf_go"
      @wolf_on = true
      @wolf_over = false
      @meet_return = nil
      @wolf_map = m["map"].to_i
      @wolf_maps = (m["maps"].is_a?(Array) ? m["maps"].map(&:to_i) : []) | [@wolf_map]
      @meet_map = m["meet"].to_i > 0 ? m["meet"].to_i : @wolf_map
      $game_player&.refresh_charset rescue nil
      @queue.reject! { |q| q["k"] == "wolf_back" }
      @queue << m
    when "wolf_back"
      @wolf_on = false
      @queue.reject! { |q| %w[wolf_go wolf_meet wolf_sleep].include?(q["k"]) }
      @queue << m
    when "wolf_meet", "wolf_sleep", "wolf_scatter", "wolf_pounce", "wolf_unmeet" then @queue << m
    when "wolf_over"
      @wolf_over = true
      @queue.reject! { |q| %w[wolf_sleep wolf_meet wolf_pounce].include?(q["k"]) }
    when "wolf_freeze" then @wolf_frozen = m["on"] ? true : false
    # Fishers of Men (src/fish.ts)
    when "fish_go"
      @fish_on = true
      @fish_map = m["map"].to_i
      @queue.reject! { |q| q["k"] == "fish_back" }
      @queue << m
    when "fish_back"
      @fish_on = false
      @fish_run = false
      @queue.reject! { |q| %w[fish_go fish_travel fish_cast].include?(q["k"]) }
      @queue << m
    when "fish_travel", "fish_cast", "fish_stop" then @queue << m
    when "fish_run" then @fish_run = m["on"] ? true : false
    when "lobby_freeze" then @lobby_frozen = m["on"] ? true : false
    # Escape to Egypt (src/egypt.ts)
    when "egypt_go"
      @eg_on = true
      @eg_clock = m["now"].to_f / 1000.0 - now if m["now"].to_f > 0
      @queue.reject! { |q| q["k"] == "egypt_back" }
      @queue << m
    when "egypt_back"
      @eg_on = false
      @queue.reject! { |q| %w[egypt_go egypt_move].include?(q["k"]) }
      @queue << m
    when "egypt_state" then egypt_state(m) if @eg_on
    when "egypt_throw" then @eg_throw = true if @eg_on   # (the page's pebble button: thrown on the next frame)
    # the teacher's "Everyone to their seat" and the parchments switch (the Bet Midrash)
    when "sit"
      @sit_on = m["on"] ? true : false
      @sit_seat = m["seat"].to_i
      @queue.reject! { |q| q["k"] == "sit" || q["k"] == "unsit" }
      @queue << (@sit_on ? m : { "k" => "unsit" })   # (only sitting down is urgent)
    when "parch"
      was = @parch_closed
      @parch_closed = m["open"] == false
      # (closing them: any parchment open in the room shuts)
      if @parch_closed && !was && on_map? && $game_map.map_id == GC_MAP
        RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "close_cards" }))
      end
    when "wolf_bodies" then @wolf_bodies = (m["list"].is_a?(Array) ? m["list"] : [])
    when "wolf_skin"
      s = m["s"].to_s[0, 64]
      @wolf_skin = !s.empty? && (pbResolveBitmap("Graphics/Characters/" + s) rescue nil) ? s : nil
      $game_player&.refresh_charset rescue nil
    when "locker_get" then send_locker
    when "pack_buy" then buy_pack(m)
    when "wolf_maze" then @maze_spots = (m["spots"].is_a?(Hash) ? m["spots"].transform_keys(&:to_s).transform_values(&:to_s) : {})
    when "wolf_marks" then @wolf_marks = (m["list"].is_a?(Array) ? m["list"].map(&:to_s) : [])
    when "wolf_light"
      @wolf_light = m["r"].to_i.clamp(0, 12)
      @wolf_shoes = m["shoes"] ? true : false
      # a wolf's Blackout: flicker, then out (times from now)
      @flick_until = now + m["flick"].to_f.clamp(0, 10_000) / 1000.0
      @out_until = now + m["out"].to_f.clamp(0, 60_000) / 1000.0
      @out_r = m["outr"].to_i.clamp(0, 12)
    when "hold", "free"
      # only the latest one counts, but a "free" right behind a "hold" that hasn't run yet still
      # starts them in the Game Corner (with the door open)
      waiting = @queue.find { |q| q["k"] == "hold" }
      @queue.reject! { |q| q["k"] == "hold" || q["k"] == "free" }
      @queue << (m["k"] == "free" && waiting ? waiting.merge("free" => true) : m)
    when "gc_closed"
      if @eg_card && !@in_card
        # an Escape to Egypt card closed (the game kept going behind it): free to walk again
        @eg_card = nil
        @eg_safe_until = [@eg_safe_until.to_f, now + 2].max
      elsif @in_card
        @gc_closed = m
      else
        # a class game card that opened by itself (Feed the 5,000, Boats) closed: its coins
        add_coins(m["won"].to_i)
      end
    when "coins" then add_coins(m["n"].to_i)   # Four Corners
    when "zones" then @zones = m["on"] ? m["n"].to_i.clamp(2, 4) : 0
    when "trade_started", "trade_state", "trade_error", "team" then @trade_msgs << m
    end
  end

  def self.done_list
    g = $PokemonGlobal
    h = g.instance_variable_get(:@rtj_class_done)
    unless h.is_a?(Hash)
      h = {}
      g.instance_variable_set(:@rtj_class_done, h)
    end
    h
  end

  def self.done?(ev) = !ev.nil? && done_list.key?(ev.to_s)
  def self.mark_done(ev) = done_list[ev.to_s] = Time.now.to_i

  def self.run_queue
    m = @queue.shift
    return unless m
    @busy = true
    case m["k"]
    when "gift" then run_gift(m)
    when "question" then run_question(m)
    when "swarm_note" then run_swarm_note(m)
    when "trade_ask" then answer_trade(m)
    when "warp" then run_warp(m)
    when "gc_go" then run_gc_go(m)
    when "go_place" then run_go_place(m)
    when "gc_back" then run_gc_back(m)
    when "fc_go" then run_fc_go
    when "fc_back" then run_fc_back
    when "wolf_go" then run_wolf_go
    when "fish_go" then run_fish_go
    when "sit" then run_sit(true)
    when "unsit" then run_sit(false)
    when "fish_back" then run_fish_back
    when "fish_travel" then run_fish_travel(m["map"].to_i)
    when "fish_cast" then run_fish_cast(m["wait"].to_i, m["got"] == true)
    when "fish_stop" then fish_rod_in
    when "egypt_go" then run_egypt_go
    when "egypt_back" then run_egypt_back
    when "egypt_move" then run_egypt_move(m["to"].to_s)
    when "wolf_back" then run_wolf_back
    when "wolf_meet" then run_wolf_meet(m["i"].to_i, m["of"].to_i)
    when "wolf_scatter" then run_wolf_scatter(m["x"].to_i, m["y"].to_i)
    when "wolf_unmeet" then run_wolf_unmeet
    when "wolf_pounce" then run_wolf_pounce
    when "wolf_sleep" then run_wolf_sleep(m["body"] != false, m["last"] == true)
    when "hold" then run_hold(m["free"] == true)
    when "free" then run_free
    when "free_note" then run_free
    when "new_note"
      pbMessage(_INTL("Welcome to class!\nYour adventure starts soon."))
      waiting_note
    end
  ensure
    @busy = false
  end

  # ---------------------------------------------------------------- teacher events
  def self.run_gift(m)
    return if done?(m["ev"])
    item = (GameData::Item.get(m["item"].to_s.upcase.to_sym) rescue nil)
    qty = m["qty"].to_i.clamp(1, 99)
    mark_done(m["ev"])
    return unless item
    $bag.add(item.id, qty)
    RTJTrade.save_game
    pbMessage(_INTL("\\me[Item get]Your teacher sent everyone a gift!\\wtnp[30]"))
    name = qty > 1 ? item.name_plural : item.name
    pbMessage(_INTL("You got {1} {2}!", qty, name))
  end

  def self.run_question(m)
    return if done?(m["ev"])
    if m["rem"].to_i > 0 && @question_end.nil?
      # (timing is checked by the page; a question shows once)
    end
    mark_done(m["ev"])
    choices = Array(m["choices"]).map(&:to_s).reject(&:empty?)[0, 4]
    return if choices.length < 2
    pbMessage(_INTL("\\se[GUI sel decision]A question from your teacher!"))
    pick = pbMessage(m["q"].to_s, choices, -1)
    right = pick == m["answer"].to_i
    RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "answer", "ev" => m["ev"].to_s, "ok" => right, "n" => $player.name.to_s }))
    if right
      item = (GameData::Item.get(m["reward"].to_s.upcase.to_sym) rescue nil)
      if item
        pbMessage(_INTL("That's right!"))
        pbReceiveItem(item.id)
      else
        pbMessage(_INTL("That's right! Well done!"))
      end
    else
      pbMessage(_INTL("Not quite. The answer was: {1}", choices[m["answer"].to_i].to_s))
    end
    RTJTrade.save_game
  end

  def self.run_swarm_note(m)
    mark_done("note-" + m["ev"].to_s)
    sp = (GameData::Species.get(m["species"]).name rescue m["species"].to_s)
    place = m["place"].to_s
    pbMessage(_INTL("Your teacher says a rare {1} was seen in {2}! Hurry!", sp, place.empty? ? _INTL("the wild") : place))
  end

  def self.swarm_species(encounter)
    s = @swarm
    return unless s && encounter && now < s[:until] && $game_map && $game_map.map_id == s[:map]
    return unless rand(100) < 40
    encounter[0] = s[:species]
    encounter[1] = s[:level]
  end

  def self.bonus? = !@bonus_until.nil? && now < @bonus_until

  # ---------------------------------------------------------------- fair trades
  # The player who walks up (A) picks what to offer and asks. The other player (B) sees it, picks
  # what to give, and their Pokémon goes into the trade. A sees B's offer and agrees, and A's goes
  # in. Only then can either game read the other's Pokémon (the server enforces this). A Pokémon
  # put into a trade leaves the party and the game is saved right away, so reloading can't copy it;
  # if the trade is called off, it comes back.
  def self.pending
    $PokemonGlobal&.instance_variable_get(:@rtj_pending_trade)
  end

  def self.set_pending(v)
    $PokemonGlobal.instance_variable_set(:@rtj_pending_trade, v)
  end

  def self.talk_to_classmate
    dx = { 4 => -1, 6 => 1 }[$game_player.direction] || 0
    dy = { 8 => -1, 2 => 1 }[$game_player.direction] || 0
    fx = $game_player.x + dx
    fy = $game_player.y + dy
    return if $game_map.events.values.any? { |e| e.x == fx && e.y == fy && !e.instance_variable_get(:@erased) && !e.character_name.to_s.empty? }
    g = @ghosts.values.find { |gh| gh.x == fx && gh.y == fy && !gh.moving? }
    return unless g
    @busy = true
    # no battles in the Game Corner and the class game rooms: battle out in the game
    if class_lobby?
      pick = pbMessage(_INTL("What do you want to do with {1}?\nBattles happen outside the Bet Midrash.", g.label.to_s),
                       [_INTL("Trade"), _INTL("Cancel")], 2)
      pick = pick == 0 ? 1 : 2
    else
      pick = pbMessage(_INTL("What do you want to do with {1}?", g.label.to_s),
                       [_INTL("Battle"), _INTL("Trade"), _INTL("Cancel")], 3)
    end
    case pick
    when 0 then battle_classmate(g)
    when 1 then ask_trade(g)
    end
  ensure
    @busy = false
  end

  def self.summary(pkmn)
    { "name" => pkmn.name.to_s, "species" => pkmn.species.to_s, "level" => pkmn.level }
  end

  def self.describe(offer)
    return _INTL("a Pokémon") unless offer.is_a?(Hash)
    sp = (GameData::Species.get(offer["species"].to_s.to_sym).name rescue offer["species"].to_s)
    nm = offer["name"].to_s
    base = nm.empty? || nm == sp ? sp : "#{nm} (#{sp})"
    _INTL("{1}, level {2}", base, offer["level"].to_i)
  end

  def self.can_trade?
    if pending
      pbMessage(_INTL("You're still finishing a trade. Wait a moment."))
      return false
    end
    able = $player.party.count { |p| !p.egg? && !p.fainted? }
    if $player.party.length < 2 || able < 2
      pbMessage(_INTL("You need at least two healthy Pokémon to trade."))
      return false
    end
    true
  end

  # Returns the party index of the Pokémon to trade, or nil
  def self.choose_pokemon(text)
    pbMessage(text)
    chosen = -1
    pbFadeOutIn do
      scene = PokemonParty_Scene.new
      screen = PokemonPartyScreen.new(scene, $player.party)
      chosen = screen.pbChooseTradablePokemon(proc { |p| !p.egg? && !(p.respond_to?(:shadowPokemon?) && p.shadowPokemon?) })
    end
    return nil if chosen.nil? || chosen < 0
    others = $player.party.each_with_index.count { |p, i| i != chosen && !p.egg? && !p.fainted? }
    if others < 1
      pbMessage(_INTL("You can't trade away your last healthy Pokémon."))
      return nil
    end
    chosen
  end

  def self.send_cmd(h) = RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump(h))

  # Waits for a trade step. Returns the message, or nil if the player gave up (only when allowed).
  def self.wait_trade(text, tid: nil, ref: nil, can_cancel: true, timeout: 180)
    win = pbCreateMessageWindow
    pbMessageDisplay(win, text + (can_cancel ? "\n" + _INTL("Press Back to stop.") : "") + "\\wtnp[0]")
    start = now
    loop do
      Graphics.update
      Input.update
      win.update
      poll_inbox
      i = @trade_msgs.index { |m| (tid && m["tid"].to_s == tid) || (ref && m["ref"].to_s == ref) }
      if i
        m = @trade_msgs.delete_at(i)
        next if m["k"] == "trade_state" && %w[ask].include?(m["st"].to_s)
        return m
      end
      # Both asked each other at once: the one whose ask is newer gives way and answers the other
      if @crossed_from && tid && (j = @queue.index { |q| q["k"] == "trade_ask" && q["fromUid"].to_s == @crossed_from })
        other = @queue.delete_at(j)
        return { "k" => "crossed", "ask" => other } if other["tid"].to_s < tid
      end
      return nil if can_cancel && Input.trigger?(Input::BACK)
      return { "k" => "trade_timeout" } if now - start > timeout
    end
  ensure
    pbDisposeMessageWindow(win) if win
  end

  # Puts the Pokémon into the trade: off the party, remembered in the save, saved
  def self.escrow(idx, tid, role, partner)
    pkmn = $player.party[idx]
    packed = RTJTrade.pack(pkmn)
    $player.party.delete_at(idx)
    set_pending({ "tid" => tid, "role" => role, "mine" => packed, "name" => pkmn.name.to_s, "partner" => partner.to_s })
    RTJTrade.save_game
    RTJTrade.refresh_follower
    packed
  end

  def self.give_back(message = nil)
    p = pending
    return unless p
    pkmn = RTJTrade.unpack(p["mine"])
    puts "[mp] trade called off: #{pkmn&.name} back" if $__debug
    set_pending(nil)
    if pkmn
      RTJTrade.store(pkmn)
      pbMessage(message || _INTL("{1} came back to you.", pkmn.name))
    end
    RTJTrade.save_game
    RTJTrade.refresh_follower
  end

  def self.finish_trade(packed)
    p = pending
    pkmn = RTJTrade.unpack(packed)
    unless pkmn
      give_back(_INTL("Something went wrong with the trade, so {1} came back to you.", p ? p["name"] : "your Pokémon"))
      return
    end
    pkmn.obtain_method = 2 rescue nil
    pkmn.calc_stats rescue nil
    mine = (RTJTrade.unpack(p["mine"]) rescue nil)
    RTJTrade.store(pkmn)
    set_pending(nil)
    RTJTrade.save_game
    puts "[mp] traded: gave #{mine&.name} got #{pkmn.name} party=#{$player.party.map(&:name).join(',')}" if $__debug
    send_cmd({ "k" => "trade_done", "tid" => p["tid"].to_s, "role" => p["role"].to_s })
    RTJTrade.refresh_follower
    RTJTrade.animation(mine, true) if mine
    RTJTrade.animation(pkmn, false)
    pbMessage(_INTL("You got {1}!\\me[Pkmn get]\\wtnp[60]", pkmn.name))
    pbMessage(_INTL("Take good care of {1}.", pkmn.name))
    RTJTrade.trade_evolution(pkmn)
  end

  # After escrow: wait until the trade finishes or is called off
  def self.wait_result(partner)
    loop do
      m = wait_trade(_INTL("Trading with {1}...", partner), tid: pending["tid"].to_s, can_cancel: false, timeout: 120)
      st = m["st"].to_s
      if m["k"] == "trade_state" && st == "swap"
        finish_trade(m["pkmn"].to_s)
        return
      elsif m["k"] == "trade_state" && %w[cancel decline gone].include?(st)
        give_back(_INTL("{1} stopped the trade. Your Pokémon came back to you.", partner))
        return
      elsif m["k"] == "trade_timeout"
        if pbConfirmMessage(_INTL("{1} is taking a long time. Stop the trade?", partner))
          send_cmd({ "k" => "trade_cancel", "tid" => pending["tid"].to_s })
        end
      elsif m["k"] == "trade_error"
        pbMessage(_INTL("The connection had a problem. Trying again..."))
        send_cmd({ "k" => "trade_check", "tid" => pending["tid"].to_s, "role" => pending["role"].to_s })
      end
    end
  end

  # A: walk up and ask
  def self.ask_trade(g)
    partner = g.label.to_s
    return unless can_trade?
    idx = choose_pokemon(_INTL("Choose a Pokémon to offer {1}.", partner))
    return unless idx
    mine = $player.party[idx]
    ref = "r#{rand(1_000_000)}"
    send_cmd({ "k" => "trade_ask", "ref" => ref, "to" => g.uid, "toName" => partner, "me" => $player.name.to_s, "offer" => summary(mine) })
    m = wait_trade(_INTL("Asking {1}...", partner), ref: ref, can_cancel: false, timeout: 30)
    unless m && m["k"] == "trade_started"
      pbMessage(_INTL("Couldn't reach {1}. Try again.", partner))
      return
    end
    tid = m["tid"].to_s
    @crossed_from = g.uid.to_s
    m = wait_trade(_INTL("Waiting for {1}...", partner), tid: tid)
    @crossed_from = nil
    if m && m["k"] == "crossed"
      # They asked us at the same moment: drop our ask and answer theirs instead
      send_cmd({ "k" => "trade_cancel", "tid" => tid })
      answer_trade(m["ask"])
      return
    end
    if m.nil? || m["k"] == "trade_timeout"
      send_cmd({ "k" => "trade_cancel", "tid" => tid })
      pbMessage(_INTL("You stopped the trade."))
      return
    end
    st = m["st"].to_s
    if st == "decline"
      pbMessage(_INTL("{1} said no thanks.", partner))
      return
    elsif st != "offered"
      pbMessage(_INTL("The trade was stopped."))
      return
    end
    # B's Pokémon is in the trade now. Check A's choice is still in the party (same slot).
    unless $player.party[idx].equal?(mine)
      send_cmd({ "k" => "trade_cancel", "tid" => tid })
      pbMessage(_INTL("Your team changed, so the trade was stopped."))
      return
    end
    unless pbConfirmMessage(_INTL("{1} offers {2}.\nTrade your {3} for it?", partner, describe(m["offer"]), mine.name))
      send_cmd({ "k" => "trade_cancel", "tid" => tid })
      pbMessage(_INTL("You said no thanks. {1} gets their Pokémon back.", partner))
      return
    end
    # Did they stop it while we were deciding?
    poll_inbox
    if @trade_msgs.any? { |t| t["tid"].to_s == tid && t["k"] == "trade_state" && %w[cancel decline gone].include?(t["st"].to_s) }
      @trade_msgs.reject! { |t| t["tid"].to_s == tid }
      pbMessage(_INTL("{1} stopped the trade.", partner))
      return
    end
    packed = escrow(idx, tid, "a", partner)
    send_cmd({ "k" => "trade_confirm", "tid" => tid, "pkmn" => packed })
    wait_result(partner)
  end

  # B: someone asked
  def self.answer_trade(m)
    tid = m["tid"].to_s
    partner = m["from"].to_s
    if !@active
      send_cmd({ "k" => "trade_decline", "tid" => tid })
      return
    end
    choice = pbMessage(_INTL("{1} wants to trade! They offer {2}.", partner, describe(m["offer"])),
                       [_INTL("Trade"), _INTL("No thanks")], 2)
    unless choice == 0 && can_trade?
      send_cmd({ "k" => "trade_decline", "tid" => tid })
      return
    end
    idx = choose_pokemon(_INTL("Choose a Pokémon to give {1}.", partner))
    unless idx
      send_cmd({ "k" => "trade_decline", "tid" => tid })
      return
    end
    pk = $player.party[idx]
    unless pbConfirmMessage(_INTL("Offer your {1} for {2}?", pk.name, describe(m["offer"])))
      send_cmd({ "k" => "trade_decline", "tid" => tid })
      return
    end
    poll_inbox
    if @trade_msgs.any? { |t| t["tid"].to_s == tid && t["k"] == "trade_state" && %w[cancel decline gone].include?(t["st"].to_s) }
      @trade_msgs.reject! { |t| t["tid"].to_s == tid }
      pbMessage(_INTL("{1} stopped the trade.", partner))
      return
    end
    packed = escrow(idx, tid, "b", partner)
    send_cmd({ "k" => "trade_offer", "tid" => tid, "pkmn" => packed, "offer" => summary(pk) })
    wait_result(partner)
  end

  # After a reload or a lost connection: finish or undo a trade that was in progress
  def self.check_pending
    p = pending
    return unless p
    @busy = true
    send_cmd({ "k" => "trade_check", "tid" => p["tid"].to_s, "role" => p["role"].to_s })
    m = wait_trade(_INTL("Finishing your trade with {1}...", p["partner"]), tid: p["tid"].to_s, can_cancel: false, timeout: 20)
    st = m && m["st"].to_s
    if m && m["k"] == "trade_state" && st == "swap"
      finish_trade(m["pkmn"].to_s)
    elsif m && m["k"] == "trade_state" && %w[cancel decline gone].include?(st)
      give_back
    elsif m && m["k"] == "trade_state"
      # still waiting on the other player: call it off and take the Pokémon back
      send_cmd({ "k" => "trade_cancel", "tid" => p["tid"].to_s })
      m2 = wait_trade(_INTL("Stopping the trade..."), tid: p["tid"].to_s, can_cancel: false, timeout: 20)
      if m2 && m2["st"].to_s == "swap" then finish_trade(m2["pkmn"].to_s)
      else give_back
      end
    else
      # couldn't reach the trade: try again in a while, and after a few tries take the Pokémon back
      @pending_tries = (@pending_tries || 0) + 1
      if @pending_tries >= 3
        give_back(_INTL("Your trade with {1} couldn't finish, so {2} came back to you.", p["partner"], p["name"]))
      else
        @checked_pending = false
        @pending_retry_at = now + 30
      end
    end
  ensure
    @busy = false
  end

  # ---------------------------------------------------------------- class progress + team
  # Shared with the class: seals, Pokédex, highest level (for the teacher's list), and a short
  # summary of the team (so classmates can battle a copy of it). Sent only when it changes.
  def self.profile
    team = $player.party.reject(&:egg?).first(6).map do |pk|
      stats = main_stats
      { "s" => pk.species.to_s, "f" => pk.form.to_i, "l" => pk.level, "g" => pk.gender,
        "n" => pk.name.to_s[0, 12], "m" => pk.moves.map { |mv| mv.id.to_s },
        "a" => pk.ability_id.to_s, "i" => pk.item_id.to_s, "nt" => pk.nature_id.to_s,
        "iv" => stats.map { |st| pk.iv[st].to_i }, "ev" => stats.map { |st| pk.ev[st].to_i },
        "sh" => pk.shiny? ? 1 : 0 }
    end
    { "k" => "profile", "b" => $player.badge_count, "dx" => $player.pokedex.owned_count,
      "lv" => ($player.party.reject(&:egg?).map(&:level).max || 0),
      "tt" => $player.trainer_type.to_s, "team" => team }
  end

  def self.main_stats
    @main_stats ||= begin
      ids = []
      GameData::Stat.each_main { |st| ids << st.id }
      ids
    end
  end

  def self.share_profile
    text = RTJTrade::JSON_LITE.dump(profile)
    return if text == @profile_sent
    @profile_sent = text
    RGSSRuntime.call(:mp_cmd, text)
  rescue StandardError => e
    puts "[mp] profile: #{e.message}" if $__debug
  end

  def self.sym_if(kind, v)
    id = v.to_s
    return nil if id.empty?
    kind.try_get(id.to_sym)&.id
  end

  # One Pokémon of a classmate's team, rebuilt from the summary (every value checked)
  def self.build_pokemon(h, owner)
    return nil unless h.is_a?(Hash)
    sp = sym_if(GameData::Species, h["s"])
    return nil unless sp
    pk = Pokemon.new(sp, h["l"].to_i.clamp(1, GameData::GrowthRate.max_level), owner)
    (pk.form_simple = h["f"].to_i) rescue nil
    pk.gender = h["g"].to_i if [0, 1].include?(h["g"].to_i) && !pk.singleGendered?
    (a = sym_if(GameData::Ability, h["a"])) && pk.ability = a
    (n = sym_if(GameData::Nature, h["nt"])) && pk.nature = n
    (i = sym_if(GameData::Item, h["i"])) && pk.item = i
    moves = Array(h["m"]).filter_map { |mv| sym_if(GameData::Move, mv) }.uniq.first(4)
    unless moves.empty?
      pk.forget_all_moves
      moves.each { |mv| pk.learn_move(mv) }
    end
    stats = main_stats
    stats.each_with_index do |st, idx|
      pk.iv[st] = Array(h["iv"])[idx].to_i.clamp(0, Pokemon::IV_STAT_LIMIT) if h["iv"]
      pk.ev[st] = Array(h["ev"])[idx].to_i.clamp(0, Pokemon::EV_STAT_LIMIT) if h["ev"]
    end
    pk.shiny = h["sh"].to_i == 1
    nm = h["n"].to_s.strip
    pk.name = nm[0, 12] unless nm.empty?
    pk.calc_stats
    pk.heal
    pk
  rescue StandardError => e
    puts "[mp] team pokemon: #{e.message}" if $__debug
    nil
  end

  # Battle a copy of a classmate's team. Nothing is lost: no money taken, no EXP, everyone is
  # healed after. The first win against each classmate in a class gives prize money.
  def self.battle_classmate(g)
    partner = g.label.to_s
    if $player.able_pokemon_count == 0
      pbMessage(_INTL("Your Pokémon are too tired to battle. Heal them first."))
      return
    end
    ref = "b#{rand(1_000_000)}"
    send_cmd({ "k" => "team_get", "ref" => ref, "uid" => g.uid })
    m = wait_trade(_INTL("Getting {1}'s team...", partner), ref: ref, can_cancel: false, timeout: 15)
    tt = (m && sym_if(GameData::TrainerType, m["tt"])) || $player.trainer_type
    trainer = NPCTrainer.new(partner, tt)
    trainer.party = (m && m["k"] == "team" ? Array(m["team"]) : []).first(6).filter_map { |h| build_pokemon(h, trainer) }
    if trainer.party.empty?
      pbMessage(_INTL("Couldn't get {1}'s team. Try again in a moment.", partner))
      return
    end
    trainer.lose_text = _INTL("Good battle!")
    @beaten ||= {}
    first_win = !@beaten[g.uid]
    money = $player.money
    pbMessage(_INTL("You'll battle a copy of {1}'s team. Nobody loses anything!", partner))
    setBattleRule("canLose")
    setBattleRule("noExp")
    setBattleRule("noMoney") unless first_win
    sw = Settings::NO_MONEY_LOSS
    was = $game_switches[sw]
    $game_switches[sw] = true # no "you gave money to the winner"
    begin
      outcome = TrainerBattle.start_core(trainer)
    ensure
      $game_switches[sw] = was
    end
    won = outcome == 1
    $player.money = money unless won
    $player.heal_party
    @beaten[g.uid] = true if won
    puts "[mp] battle vs #{partner}: outcome=#{outcome} money #{money}->#{$player.money} hp=#{$player.party.map(&:hp).join(",")} map=#{$game_map.map_id}" if $__debug
    if won
      pbMessage(_INTL("You beat {1}'s team! Your Pokémon are rested.", partner))
    else
      pbMessage(_INTL("{1}'s team won this time. Your Pokémon are rested.", partner))
    end
  rescue StandardError => e
    puts "[mp] battle: #{e.class}: #{e.message} #{e.backtrace&.first}" if $__debug
    $game_temp.clear_battle_rules rescue nil
    $player.heal_party rescue nil
  end

  # ---------------------------------------------------------------- Game Corner (class quiz rounds)
  # The quiz itself is a big card on the page (src/gamecorner.ts). The game's part: the host who opens
  # it, and the teacher's "send everyone to the Game Corner / back" buttons.
  GC_MAP = 124
  GC_SPOT = [8, 12]

  # the teacher let everyone go, but they're still in the Game Corner: the door is open and takes
  # them back to where they were (gc_return)
  def self.gc_released = $PokemonGlobal.instance_variable_get(:@rtj_gc_released) == true
  def self.gc_released=(v)
    $PokemonGlobal.instance_variable_set(:@rtj_gc_released, v ? true : nil)
  end
  # Where "back" (and the Bet Midrash door) takes them. Never a class-game room: a spot saved while
  # they were still in one (two games back to back, or sent to the Bet Midrash from inside a game)
  # becomes just outside the Bet Midrash (Britain, Dec 16: "back" sent students into the wolves village).
  def self.game_room?(map) = ([FC_MAP] + WOLF_MAPS_ALL + FISH_MAPS_ALL + EGYPT_MAPS).include?(map.to_i)
  def self.safe_spot(v) = v.is_a?(Array) && game_room?(v[0]) ? GC_OUTSIDE : v
  def self.gc_return = safe_spot($PokemonGlobal.instance_variable_get(:@rtj_gc_return))
  def self.gc_return=(v)
    $PokemonGlobal.instance_variable_set(:@rtj_gc_released, nil)
    $PokemonGlobal.instance_variable_set(:@rtj_gc_return, safe_spot(v))
  end

  def self.teleport(map, x, y, dir)
    fish_rod_in   # (anywhere they're sent, the rod comes in first)
    pbCancelVehicles rescue nil
    pbFadeOutIn do
      $game_temp.player_new_map_id    = map
      $game_temp.player_new_x         = x
      $game_temp.player_new_y         = y
      $game_temp.player_new_direction = dir
      $scene.transfer_player
      $game_map.autoplay
      $game_map.refresh
    end
  end

  # The Map Editor's "Play here" (?editwarp=map,x,y): put the player on that tile once, after the save loads
  def self.run_warp(m)
    map, x, y = m["to"].to_s.split(",").map(&:to_i)
    infos = (pbLoadMapInfos rescue load_data("Data/MapInfos.rxdata"))
    return unless infos && infos[map]
    teleport(map, x, y, 2)
  end

  def self.run_gc_go(m)
    mark_done(m["ev"])
    return if $game_map.map_id == FC_MAP   # in a Four Corners game: it brings them back after
    if $game_map.map_id == GC_MAP
      self.gc_released = false if gc_return   # still here after being let go: the door locks again
      return
    end
    self.gc_return = [$game_map.map_id, $game_player.x, $game_player.y, $game_player.direction]
    pbSEPlay("GUI sel decision") rescue nil
    teleport(GC_MAP, GC_SPOT[0], GC_SPOT[1], 8)
    pbMessage(_INTL("Find a seat and read\nthe parchment on the table."))
  end

  # ---------------------------------------------------------------- Everyone to their seat
  # The teacher's page sends everyone to a seat in the Bet Midrash (one each, at the study tables),
  # facing their table, and they stay put until the teacher lets them up. (Not during the other class
  # games: those have their own rooms.)
  def self.sit_frozen? = @sit_on == true && on_map? && $game_map.map_id == GC_MAP
  # (the lobby screen of Fishers of Men / Four Corners: only in their rooms)
  def self.lobby_frozen? = @lobby_frozen == true && on_map? && (fish_here? || egypt_here? || $game_map.map_id == FC_MAP)
  def self.parch_closed? = @parch_closed == true && @active

  def self.run_sit(on)
    return if $game_map.map_id == FC_MAP || wolf_here? || fish_here? || egypt_here?
    unless on
      pbMessage(_INTL("\\se[GUI sel decision]You can get up now.\\wtnp[30]")) if $game_map.map_id == GC_MAP
      return
    end
    return unless @sit_on
    pbMessage(_INTL("\\se[GUI sel decision]Everyone to your seat!\\wtnp[40]"))
    seats = (1..18).map { |n| wolf_spot(GC_MAP, "Parchment #{n}") }
    x, y = seats[@sit_seat.to_i % seats.length]
    if $game_map.map_id != GC_MAP
      # (out in the world after being let go: back in, and the door takes them back later)
      released = gc_released
      self.gc_return = [$game_map.map_id, $game_player.x, $game_player.y, $game_player.direction] unless gc_return
      self.gc_released = released if released
    end
    teleport(GC_MAP, x, y + 1, 8)
  end

  # ---------------------------------------------------------------- Four Corners room
  # A Four Corners game moves everyone to the room; when it's over they go back to the Game Corner
  # (where the door still takes them back to where they were, as always).
  def self.run_fc_go
    @sit_on = false   # (out of their seats for the game)
    return unless @fc_on
    return if $game_map.map_id == FC_MAP
    unless $game_map.map_id == GC_MAP && gc_return
      released = gc_released
      self.gc_return = [$game_map.map_id, $game_player.x, $game_player.y, $game_player.direction] unless $game_map.map_id == GC_MAP
      self.gc_return ||= GC_OUTSIDE
      self.gc_released = released if released
    end
    pbSEPlay("GUI sel decision") rescue nil
    teleport(FC_MAP, FC_SPOT[0], FC_SPOT[1], 2)   # (the box on the page explains the rest)
  end

  def self.run_fc_back
    return if @fc_on
    return unless $game_map.map_id == FC_MAP
    keep = gc_released
    self.gc_return ||= GC_OUTSIDE
    teleport(GC_MAP, GC_SPOT[0], GC_SPOT[1], 8)
    self.gc_released = keep
    free_note_later
  end

  # someone in the room with no game on (a save from the middle of a game): back to the Game Corner
  def self.check_wolf_room
    return unless wolf_here? && !@wolf_on && @queue.empty?
    @wolf_stray = (@wolf_stray || 0) + 1
    @queue << { "k" => "wolf_back" } if @wolf_stray > 300
  end

  def self.check_fc_room
    return unless $game_map.map_id == FC_MAP && !@fc_on && @queue.empty?
    @fc_stray = (@fc_stray || 0) + 1
    @queue << { "k" => "fc_back" } if @fc_stray > 300
  end

  # ---------------------------------------------------------------- Wolves Among the Sheep
  # The page (src/wolfplay.ts) runs the game's screens; the game moves people around, freezes them
  # for meetings, makes sleeping students ghosts, draws the sleeping ones lying down, and sends the
  # action button (scatter / found someone asleep), task stations and the alarm to the page.
  # The map: an event named "Start" (where everyone appears), "Meeting" (the middle of the meeting
  # circle), "Alarm" (calls RTJMP.wolf_alarm) and task stations (call RTJMP.wolf_task("name")).
  def self.wolf_spot(map, name)
    data = load_data(format("Data/Map%03d.rxdata", map)) rescue nil
    return nil unless data
    e = data.events.values.find { |ev| ev.name.to_s.strip.casecmp?(name) }
    e ? [e.x, e.y] : [data.width / 2, data.height / 2]
  end

  # ---------------------------------------------------------------- Escape to Egypt
  # The page (src/egyptplay.ts, rules in src/egypt.ts) runs the jobs, the jail and the class points;
  # the game moves everyone, walks Herod's soldiers on their patrols (in step on every screen: the
  # page sends the class clock), sees if a soldier spots the player (like a trainer: a straight line
  # in front, or right next to him), and walks the family behind the leader on the way out.
  # Maps (tools/rmxp/egypt_town.rb): 168 Bethlehem at night, 169 the family's house.
  EGYPT_TOWN = 168
  EGYPT_HOUSE = 169
  EGYPT_MAPS = [EGYPT_TOWN, EGYPT_HOUSE].freeze
  EGYPT_FAMILY = ["NPC Stonecutter", "aWoman 2", "Followers/MUDBRAY"].freeze   # Joseph, Mary (with the baby), the donkey
  def self.egypt_here?(map = $game_map&.map_id) = !map.nil? && EGYPT_MAPS.include?(map)
  def self.egypt_phase = @eg_on && @eg ? @eg["phase"].to_s : ""
  # can't walk: the page says so (countdown, safe at the gate), or just spotted (waiting for the jail)
  def self.egypt_frozen?
    return false unless @eg_on && on_map? && egypt_here?
    (@eg && (@eg["frozen"] || @eg["safe"])) || (@eg_hold_until && now < @eg_hold_until) || egypt_carding? || !@eg_door.nil?
  end
  # a question card is up on the page: the game keeps going behind it (everyone keeps moving), only
  # this player stands still (and no soldier spots them while they read)
  def self.egypt_carding? = !@eg_card.nil? && now - @eg_card < 180
  def self.egypt_card(msg)
    @eg_card = now
    RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump(msg))
  end

  def self.egypt_state(m)
    @eg_clock = m["now"].to_f / 1000.0 - now if m["now"].to_f > 0
    was = @eg || {}
    same = was["gid"] == m["gid"]
    @eg = m
    @eg_marks = (m["marks"].is_a?(Array) ? m["marks"].map(&:to_s) : [])
    @eg_hold_until = nil if m["jailed"] || m["back"].to_i != @eg_back.to_i
    unless same
      @eg_back = m["back"].to_i
      return
    end
    # a pebble landed (anyone's): the soldiers near it look that way
    if m["noise"].is_a?(Hash) && m["noise"]["id"].to_i > (was["noise"].is_a?(Hash) ? was["noise"]["id"].to_i : 0)
      @eg_noise = { x: m["noise"]["x"].to_i, y: m["noise"]["y"].to_i, until: now + 3.5 }
    end
    # the teacher's chaos starts: a flash, a sound, a shake
    egypt_fx(m["fxk"].to_s) if m["fx"].to_i > was["fx"].to_i && m["fxk"].to_s != ""
    # to the jail and out again (the page says when: the teacher's page decides)
    if m["jailed"] && !was["jailed"]
      @queue << { "k" => "egypt_move", "to" => "Jail" }
    elsif !m["jailed"] && was["jailed"]
      @queue << { "k" => "egypt_move", "to" => "Jail out" }
    end
    # the way out: everyone from the house to the family's door
    if m["phase"] == "escape" && was["phase"] != "escape"
      @eg_trail = nil
      @queue << { "k" => "egypt_move", "to" => "Escape start #{m["house"].to_i}" }
    end
    # spotted on the way out: back to the family's door
    if m["back"].to_i > @eg_back.to_i
      @eg_back = m["back"].to_i
      @eg_trail = nil
      @queue << { "k" => "egypt_move", "to" => "Escape start #{m["house"].to_i}" }
    end
  end

  def self.egypt_fx(kind)
    return unless on_map? && egypt_here?
    case kind
    when "sprint"
      $game_screen.start_flash(Color.new(255, 40, 30, 170), 20) rescue nil
      $game_screen.start_shake(4, 8, 24) rescue nil
      pbSEPlay("Anim/Uproar", 90) rescue nil
    when "search"
      $game_screen.start_flash(Color.new(255, 220, 120, 150), 18) rescue nil
      pbSEPlay("Anim/Scary Face", 90) rescue nil
    when "cloud"
      $game_screen.start_flash(Color.new(20, 20, 40, 200), 30) rescue nil
      pbSEPlay("Anim/Thunder1", 80) rescue nil
    when "extra"
      $game_screen.start_shake(3, 6, 40) rescue nil
      pbSEPlay("Anim/Earth1", 90) rescue nil
    end
  end

  def self.run_egypt_go
    @sit_on = false
    return unless @eg_on
    return if egypt_here?
    unless [GC_MAP, FC_MAP].include?($game_map.map_id) && gc_return
      released = gc_released
      self.gc_return = [$game_map.map_id, $game_player.x, $game_player.y, $game_player.direction] unless [GC_MAP, FC_MAP].include?($game_map.map_id)
      self.gc_return ||= GC_OUTSIDE
      self.gc_released = released if released
    end
    pbSEPlay("GUI sel decision") rescue nil
    x, y = wolf_spot(EGYPT_TOWN, "Start")
    @eg_safe_until = now + 6   # (just arrived: a moment before a soldier can spot them)
    teleport(EGYPT_TOWN, x, y, 2)
  end

  def self.run_egypt_back
    return if @eg_on
    egypt_reset
    return unless egypt_here?
    keep = gc_released
    self.gc_return ||= GC_OUTSIDE
    teleport(GC_MAP, GC_SPOT[0], GC_SPOT[1], 8)
    self.gc_released = keep
    free_note_later
  end

  def self.egypt_reset
    @eg = nil
    @eg_marks = []
    @eg_hold_until = nil
    @eg_trail = nil
    @eg_near = ""
    @eg_card = nil
    @eg_sus = {}
    @eg_noise = nil
    @eg_pebble = nil
    egypt_door_reset rescue nil
    if @eg_rained
      ($game_screen.weather(:None, 0, 0) rescue nil)
      @eg_rained = false
    end
  end

  # to one of the town's spots ("Jail", "Jail out", "Escape start"): a few seconds nobody can spot them
  def self.run_egypt_move(to)
    return unless @eg_on && egypt_here?
    egypt_door_reset
    x, y = wolf_spot(EGYPT_TOWN, to)
    @eg_safe_until = now + 4
    @eg_hold_until = nil
    pbSEPlay(to == "Jail" ? "Door exit" : "GUI sel decision") rescue nil
    if $game_map.map_id == EGYPT_TOWN
      pbFadeOutIn do
        $game_player.moveto(x, y)
        $game_player.turn_down
        $game_player.center(x, y) rescue nil
      end
    else
      teleport(EGYPT_TOWN, x, y, 2)
    end
  end

  def self.check_egypt_room
    return unless egypt_here? && !@eg_on && @queue.empty?
    @eg_stray = (@eg_stray || 0) + 1
    @queue << { "k" => "egypt_back" } if @eg_stray > 300
  end

  # ---- the map's events (tools/rmxp/egypt_town.rb)
  # a short note on the page (a toast that goes away by itself): no message boxes in this game
  def self.egypt_say(text)
    RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "egypt_say", "text" => text }))
  end
  def self.egypt_task(name)
    return unless @active && @eg_on && egypt_here? && !egypt_carding?
    egypt_card({ "k" => "egypt_task", "station" => name.to_s })
  end
  def self.egypt_jail
    return unless @active && @eg_on && egypt_here? && !egypt_carding?
    egypt_card({ "k" => "egypt_jail" })
  end
  # the action button facing a classmate: a hand-off (the page decides)
  def self.egypt_meet
    return if egypt_carding? || egypt_frozen?
    d = $game_player.direction
    fx = $game_player.x + (d == 6 ? 1 : d == 4 ? -1 : 0)
    fy = $game_player.y + (d == 2 ? 1 : d == 8 ? -1 : 0)
    gh = @ghosts.values.find { |g| g.x == fx && g.y == fy }
    egypt_card({ "k" => "egypt_meet", "target" => gh.uid.to_s }) if gh
  end
  # a house door: the family's (once the jobs are done) goes inside; any other time, any door is a
  # hiding place: you step into the doorway and vanish, still watching the street
  def self.egypt_door(n = 0)
    if @eg && n.to_i == @eg["house"].to_i && egypt_phase == "gather"
      pbSEPlay("Door enter") rescue nil
      x, y = wolf_spot(EGYPT_HOUSE, "House in")
      teleport(EGYPT_HOUSE, x, y, 8)
      return
    end
    return if @eg_door || !%w[jobs gather escape].include?(egypt_phase) || @eg["jailed"]
    e = $game_map.events.values.find { |ev| ev.name.to_s == "House door #{n.to_i}" }
    return unless e && $game_player.x == e.x && $game_player.y == e.y + 1
    pbSEPlay("Door enter") rescue nil
    @eg_door = { e: e, stage: :open_in, f: 0 }
  end

  # ---- hiding: in a hay pile (standing in it) or in a doorway. Soldiers can't see you.
  DOOR_FRAMES = [2, 4, 6, 8]   # (doors10: closed ... open)
  def self.egypt_in_hay?
    return false unless on_map? && $game_map.map_id == EGYPT_TOWN
    if @eg_hay_map != $game_map.map_id
      @eg_hay_map = $game_map.map_id
      @eg_hay = $game_map.events.values.select { |e| e.name.to_s.start_with?("Hide: hay") }.map { |e| [e.x, e.y] }
    end
    @eg_hay.include?([$game_player.x, $game_player.y])
  end
  def self.egypt_hidden? = egypt_in_hay? || (@eg_door && %i[walk_in close_in in open_out].include?(@eg_door[:stage]))
  # the doorway: the door opens, you step in and vanish, it closes; press down to come out
  def self.egypt_door_step
    d = @eg_door
    return unless d
    e = d[:e]
    d[:f] += 1
    door = ->(i) { e.instance_variable_set(:@character_name, i.nil? ? "" : "doors10"); e.direction = DOOR_FRAMES[i] if i }
    case d[:stage]
    when :open_in
      door.([d[:f] / 3, 3].min)
      if d[:f] >= 12
        $game_player.through = true
        $game_player.move_up
        d[:stage], d[:f] = :walk_in, 0
      end
    when :walk_in
      $game_player.opacity = [255 - d[:f] * 30, 0].max
      unless $game_player.moving?
        $game_player.opacity = 0
        d[:stage], d[:f] = :close_in, 0
      end
    when :close_in
      door.([3 - d[:f] / 3, 0].max)
      if d[:f] >= 12
        door.(nil)
        d[:stage], d[:f] = :in, 0
        egypt_say("Hiding in the doorway. Press ↓ to come out.") if (@eg_door_tips = (@eg_door_tips || 0) + 1) <= 2
      end
    when :in
      if (Input.trigger?(Input::DOWN) || Input.press?(Input::DOWN)) && !egypt_carding?
        pbSEPlay("Door exit") rescue nil
        d[:stage], d[:f] = :open_out, 0
      end
    when :open_out
      door.([d[:f] / 3, 3].min)
      if d[:f] >= 12
        $game_player.opacity = 255
        $game_player.turn_down
        $game_player.move_down
        d[:stage], d[:f] = :walk_out, 0
      end
    when :walk_out
      unless $game_player.moving?
        $game_player.through = false
        d[:stage], d[:f] = :close_out, 0
      end
    when :close_out
      door.([3 - d[:f] / 3, 0].max)
      if d[:f] >= 12
        door.(nil)
        @eg_door = nil
      end
    end
  end
  # out of a doorway at once (moved somewhere by the game)
  def self.egypt_door_reset
    if @eg_door
      @eg_door[:e].instance_variable_set(:@character_name, "") rescue nil
      $game_player.opacity = 255
      $game_player.through = false
      @eg_door = nil
    end
  end
  # in a hay pile: you see yourself faintly (the pile is drawn over you)
  def self.update_hiding
    want = egypt_in_hay? ? 110 : nil
    if want
      $game_player.opacity = want
      @eg_dim = true
    elsif @eg_dim
      @eg_dim = false
      $game_player.opacity = 255 unless @eg_door
    end
  end

  # ---- pebbles (the D key, or the button on the page): a noise where it lands; soldiers near it look
  def self.egypt_can_throw? = @eg_on && on_map? && $game_map.map_id == EGYPT_TOWN && @eg && @eg["pebbles"].to_i > 0 &&
                              %w[jobs gather escape].include?(@eg["phase"].to_s) && !@eg["jailed"] && !egypt_frozen? && !@eg_door
  def self.egypt_throw
    return unless egypt_can_throw?
    d = $game_player.direction
    dx = d == 6 ? 1 : d == 4 ? -1 : 0
    dy = d == 2 ? 1 : d == 8 ? -1 : 0
    x, y = $game_player.x, $game_player.y
    5.times do
      nx, ny = x + dx, y + dy
      break unless $game_map.valid?(nx, ny) && ($game_map.passable?(nx, ny, 0) rescue true)
      x, y = nx, ny
    end
    pbSEPlay("Battle throw", 70) rescue nil
    @eg_pebble = { from: [$game_player.screen_x, $game_player.screen_y - 24], to: [x, y], f: 0 }
    @eg["pebbles"] = @eg["pebbles"].to_i - 1
    RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "egypt_pebble", "x" => x, "y" => y }))
  end
  # the pebble flying (a little arc), and a "*clack*" where it lands
  def self.update_pebble
    pb = @eg_pebble
    if pb.nil? || !on_map? || $game_map.map_id != EGYPT_TOWN
      @eg_pebble_sp.visible = false if @eg_pebble_sp && !@eg_pebble_sp.disposed?
      @eg_pebble = nil
      return
    end
    if @eg_pebble_sp.nil? || @eg_pebble_sp.disposed? || @eg_pebble_sp.viewport != Spriteset_Map.viewport
      @eg_pebble_sp = Sprite.new(Spriteset_Map.viewport)
      b = Bitmap.new(8, 8)
      b.fill_rect(1, 1, 6, 6, Color.new(40, 36, 32))
      b.fill_rect(2, 2, 4, 4, Color.new(170, 160, 140))
      @eg_pebble_sp.bitmap = b
      @eg_pebble_sp.z = 3485
    end
    pb[:f] += 1
    k = pb[:f] / 18.0
    tx = (pb[:to][0] * 32 - $game_map.display_x / 4) + 12   # (the landing tile on screen)
    ty = (pb[:to][1] * 32 - $game_map.display_y / 4) + 12
    fx, fy = pb[:from]
    @eg_pebble_sp.visible = true
    @eg_pebble_sp.x = fx + (tx - fx) * [k, 1].min
    @eg_pebble_sp.y = fy + (ty - fy) * [k, 1].min - (Math.sin([k, 1].min * Math::PI) * 40)
    if k >= 1
      pbSEPlay("Player bump", 100) rescue nil if pb[:f] == 18
      @eg_pebble = nil if k >= 1.6
    end
  end

  # ---- heavy rain (the teacher's switch): the soldiers see less (the page sends the shorter sight)
  def self.update_rain
    want = @eg_on && on_map? && $game_map.map_id == EGYPT_TOWN && @eg && @eg["rain"] ? :HeavyRain : nil
    cur = ($game_screen.weather_type rescue nil)
    if want && cur != want
      $game_screen.weather(:HeavyRain, 9, 0) rescue nil
      @eg_rained = true
    elsif !want && @eg_rained
      $game_screen.weather(:None, 0, 0) rescue nil
      @eg_rained = false
    end
  end
  def self.egypt_out
    if egypt_phase == "gather"
      egypt_say("Stay here with the family. Wait for everyone to come.")
    else
      x, y = wolf_spot(EGYPT_TOWN, "Escape start #{@eg ? @eg["house"].to_i : 0}")
      teleport(EGYPT_TOWN, x, y, 2)
    end
  end

  # what the action button would do here (the prompt box): a job, the jail gate, the doors
  def self.egypt_near_what
    return "" unless on_map? && @eg_on && egypt_here? && !egypt_frozen?
    d = $game_player.direction
    fx = $game_player.x + (d == 6 ? 1 : d == 4 ? -1 : 0)
    fy = $game_player.y + (d == 2 ? 1 : d == 8 ? -1 : 0)
    gh = @ghosts.values.find { |g| g.x == fx && g.y == fy }
    return "player:#{gh.uid}" if gh
    $game_map.events.each_value do |e|
      next unless e.x == fx && e.y == fy
      n = e.name.to_s.strip
      return "task:#{$1.sub(/\s*\(\d+\)\z/, "")}" if n =~ /\ATask: (.+)\z/
      return "jail" if n == "Jail door"
      return "door:#{$1}" if n =~ /\AHouse door (\d+)\z/ && !@eg_door
      return "out" if n == "House exit"
    end
    ""
  end

  # ---- Herod's soldiers
  # a patrol: one step per tick around the loop through its corners, and at each corner a look
  # around (left, ahead, right)
  def self.patrol_ticks(pts)
    out = []
    pts.each_with_index do |(x1, y1), i|
      x2, y2 = pts[(i + 1) % pts.length]
      dir = x2 > x1 ? 6 : x2 < x1 ? 4 : y2 > y1 ? 2 : 8
      left = { 2 => 6, 4 => 2, 6 => 8, 8 => 4 }[dir]
      right = { 2 => 4, 4 => 8, 6 => 2, 8 => 6 }[dir]
      back = { 2 => 8, 4 => 6, 6 => 4, 8 => 2 }[dir]
      prev = out.empty? ? back : out[-1][2]
      [prev, left, left, right, right, dir].each { |d| out << [x1, y1, d] }
      x, y = x1, y1
      until x == x2 && y == y2
        x += (x2 <=> x)
        y += (y2 <=> y) if x == x2 || y1 != y2
        out << [x, y, dir] unless x == x2 && y == y2
      end
    end
    out
  end

  def self.update_egypt
    egypt_frame
  rescue StandardError => e
    puts "[eg] #{e.class}: #{e.message} #{e.backtrace&.first(3)&.join(' < ')}" if $__debug && (@eg_err = (@eg_err || 0) + 1) % 120 == 1
  end
  def self.egypt_frame
    town = on_map? && @eg_on && $game_map.map_id == EGYPT_TOWN
    unless town
      @eg_soldiers = nil
      @eg_sus = {}
      update_family(false)
      update_alert
      update_sus_marks
      update_pebble
      update_rain
      return
    end
    if @eg_soldiers.nil? || @eg_soldiers_map != $game_map.map_id
      @eg_soldiers_map = $game_map.map_id
      @eg_soldiers = $game_map.events.values.filter_map do |e|
        next nil unless e.name.to_s =~ /\ASoldier \d+\+?\|(.+)\z/
        e.through = true
        [e, patrol_ticks($1.split(" ").map { |p| p.split(",").map(&:to_i) })]
      end
    end
    tick = (@eg ? @eg["tick"].to_i : 450).clamp(250, 1000) / 1000.0
    t = now + @eg_clock.to_f
    # the class's pace (the teacher's page: speed, sprints), the same on every screen
    pace = @eg && @eg["pace"].is_a?(Hash) ? @eg["pace"] : nil
    steps = pace ? pace["steps"].to_f + (t - pace["at"].to_f / 1000.0) * pace["rate"].to_f : t / tick
    rate = pace ? pace["rate"].to_f : 1 / tick
    extra = @eg && @eg["extra"]
    @eg_soldiers.each do |e, ticks|
      next if ticks.empty?
      # reinforcements: hidden until the teacher sends them
      if e.name.to_s =~ /\ASoldier \d+\+/
        e.opacity = extra ? 255 : 0
        e.instance_variable_set(:@eg_off, !extra)
      end
      i = steps.floor % ticks.length
      x, y, d = ticks[i]
      e.move_speed = rate > 7 ? 6 : rate > 3.6 ? 5 : rate > 2.1 ? 4 : 3
      e.through = true
      next if e.moving?
      dx, dy = x - e.x, y - e.y
      if dx.abs + dy.abs > 1
        e.moveto(x, y)
        e.instance_variable_set(:@direction, d)
      elsif dx != 0 || dy != 0
        dx > 0 ? e.move_right : dx < 0 ? e.move_left : dy > 0 ? e.move_down : e.move_up
      elsif e.direction != d
        e.instance_variable_set(:@direction, d)
      end
    end
    # a pebble's noise: the soldiers near it look that way for a few seconds (still walking)
    nz = @eg_noise
    if nz && now < nz[:until]
      @eg_soldiers.each do |e, _|
        ndx, ndy = nz[:x] - e.x, nz[:y] - e.y
        next if ndx.abs + ndy.abs > 9 || (ndx == 0 && ndy == 0)
        e.instance_variable_set(:@direction, ndx.abs >= ndy.abs ? (ndx > 0 ? 6 : 4) : (ndy > 0 ? 2 : 8))
      end
    end
    if @eg_throw
      @eg_throw = false
      egypt_throw
    end
    egypt_door_step
    update_hiding
    egypt_spot_check
    update_family(true)
    update_alert
    update_sus_marks
    update_pebble
    update_rain
  end

  # does a soldier see the player (or, on the leader's screen, the family)? Three tiles wide straight
  # ahead (walls and houses block it), and anyone in the light of his torch, walls or not.
  # A soldier who sees you first shows a "?" (Britain, Dec 15): get out of sight (or into hiding)
  # before it turns into "!" and you're caught. The beat is shorter on Hard.
  def self.egypt_spot_check
    @eg_sus ||= {}
    ok = @eg && %w[jobs gather escape].include?(@eg["phase"].to_s) && !@eg["jailed"] && !@eg["safe"] && !@eg["frozen"] && !egypt_frozen? &&
         !@in_card && !@busy && !(@eg_safe_until && now < @eg_safe_until) &&
         !($game_system.map_interpreter.running? rescue false) && !$game_temp.message_window_showing
    unless ok
      @eg_sus.clear
      return
    end
    seen = {}
    unless egypt_hidden?
      @eg_soldiers.each do |e, _|
        next if e.instance_variable_get(:@eg_off)
        seen[[e, false]] = true if egypt_sees?(e, $game_player.x, $game_player.y)
      end
    end
    # the family (only the leader's screen checks, so it counts once)
    if @eg["phase"] == "escape" && @eg["leader"].to_s == @eg["me"].to_s && @eg_family
      @eg_family.each do |_, ch|
        @eg_soldiers.each do |e, _|
          next if e.instance_variable_get(:@eg_off)
          seen[[e, true]] = true if egypt_sees?(e, ch.x, ch.y)
        end
      end
    end
    @eg_sus.delete_if { |k, _| !seen[k] }
    seen.each_key do |k|
      next if @eg_sus[k]
      @eg_sus[k] = now
      pbSEPlay("GUI sel cursor", 100, 60) rescue nil
    end
    beat = (@eg["beat"] || 0.7).to_f.clamp(0.2, 3)
    hit = @eg_sus.find { |_, t| now - t >= beat }
    return unless hit
    @eg_sus.clear
    egypt_caught(hit[0][0], hit[0][1])
  end

  # the yellow "?" over each soldier who has just noticed something
  def self.update_sus_marks
    @eg_sus_sp ||= {}
    want = on_map? && $game_map.map_id == EGYPT_TOWN ? (@eg_sus || {}).keys.map(&:first).uniq : []
    @eg_sus_sp.each { |e, sp| (sp.dispose rescue nil) unless want.include?(e) && !sp.disposed? && sp.viewport == Spriteset_Map.viewport }
    @eg_sus_sp.delete_if { |_, sp| sp.disposed? }
    want.each do |e|
      sp = @eg_sus_sp[e]
      unless sp
        sp = Sprite.new(Spriteset_Map.viewport)
        b = Bitmap.new(24, 32)
        b.font.size = 28
        b.font.bold = true
        b.font.color = Color.new(60, 40, 0)
        [[-2, 0], [2, 0], [0, -2], [0, 2]].each { |ox, oy| b.draw_text(ox, oy, 24, 32, "?", 1) }
        b.font.color = Color.new(255, 214, 40)
        b.draw_text(0, 0, 24, 32, "?", 1)
        sp.bitmap = b
        sp.z = 3488
        @eg_sus_sp[e] = sp
      end
      sp.x = e.screen_x - 12
      sp.y = e.screen_y - 70 + ((Graphics.frame_count / 6) % 2) * 2
    end
  end

  def self.egypt_sees?(e, px, py)
    near = (@eg["near"] || 2.5).to_f.clamp(1, 5)
    return true if Math.hypot(px - e.x, py - e.y) <= near
    range = @eg["range"].to_i.clamp(1, 10)
    dx = e.direction == 6 ? 1 : e.direction == 4 ? -1 : 0
    dy = e.direction == 2 ? 1 : e.direction == 8 ? -1 : 0
    (-1..1).each do |side|
      sx, sy = dy != 0 ? side : 0, dx != 0 ? side : 0   # (the lanes beside the middle one)
      (1..range).each do |k|
        tx, ty = e.x + dx * k + sx, e.y + dy * k + sy
        return true if tx == px && ty == py
        break unless $game_map.valid?(tx, ty) && ($game_map.passable?(tx, ty, 0) rescue true)
      end
    end
    false
  end

  def self.egypt_caught(e, family = false)
    @eg_hold_until = now + 4
    @eg_safe_until = now + 6
    e.turn_toward_player rescue nil
    @eg_alert = [e, 70]
    $game_screen.start_flash(Color.new(255, 70, 50, 150), 14) rescue nil
    pbSEPlay("GUI sel buzzer") rescue nil
    RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "egypt_caught", "family" => family, "by" => e.name.to_s[/\ASoldier \d+/].to_s }))
  end

  # the red "!" over the soldier who saw them
  def self.update_alert
    e, n = @eg_alert
    if e.nil? || n.to_i <= 0 || !on_map? || $game_map.map_id != EGYPT_TOWN
      @eg_alert_sp.visible = false if @eg_alert_sp && !@eg_alert_sp.disposed?
      @eg_alert = nil
      return
    end
    @eg_alert = [e, n - 1]
    if @eg_alert_sp.nil? || @eg_alert_sp.disposed? || @eg_alert_sp.viewport != Spriteset_Map.viewport
      @eg_alert_sp = Sprite.new(Spriteset_Map.viewport)
      b = Bitmap.new(24, 32)
      b.font.size = 30
      b.font.bold = true
      b.font.color = Color.new(60, 0, 0)
      [[-2, 0], [2, 0], [0, -2], [0, 2]].each { |ox, oy| b.draw_text(ox, oy, 24, 32, "!", 1) }
      b.font.color = Color.new(255, 70, 50)
      b.draw_text(0, 0, 24, 32, "!", 1)
      @eg_alert_sp.bitmap = b
      @eg_alert_sp.z = 3490
    end
    @eg_alert_sp.visible = true
    @eg_alert_sp.x = e.screen_x - 12
    @eg_alert_sp.y = e.screen_y - 70 - (n > 60 ? (70 - n) * 2 : 0)
  end

  # ---- the family (Joseph, Mary with the baby, the donkey) walks behind the leader on the way out
  def self.update_family(show)
    lead = nil
    if show && @eg && @eg["phase"] == "escape" && !@eg["over"]
      if @eg["leader"].to_s == @eg["me"].to_s
        lead = [$game_player.x, $game_player.y]
      elsif (gh = @ghosts[@eg["leader"].to_s])
        lead = gh.target || [gh.x, gh.y]
      end
    end
    unless lead
      (@eg_family || []).each { |sp, _| sp.dispose }
      @eg_family = nil
      @eg_trail = nil
      return
    end
    @eg_trail ||= [lead] * 4
    last = @eg_trail[-1]
    if (lead[0] - last[0]).abs + (lead[1] - last[1]).abs > 3   # (a jump: back at the family's door)
      @eg_trail = [lead] * 4
      (@eg_family || []).each { |_, ch| ch.moveto(*lead) }
    elsif lead != last
      @eg_trail << lead
      @eg_trail.shift while @eg_trail.length > 8
    end
    if @eg_family.nil? || @eg_family.any? { |sp, _| sp.disposed? || sp.viewport != Spriteset_Map.viewport }
      (@eg_family || []).each { |sp, _| sp.dispose rescue nil }
      @eg_family = EGYPT_FAMILY.map do |gfx|
        ch = Ghost.new($game_map)
        ch.graphic = gfx
        ch.moveto(*@eg_trail[0])
        [Sprite_Character.new(Spriteset_Map.viewport, ch), ch]
      end
    end
    @eg_family.each_with_index do |(sp, ch), i|
      spot = @eg_trail[-2 - i] || @eg_trail[0]
      ahead = @eg_trail[-1 - i] || spot
      ch.target = spot
      ch.tdir = ahead[0] > spot[0] ? 6 : ahead[0] < spot[0] ? 4 : ahead[1] < spot[1] ? 8 : 2
      ch.update
      sp.update
      sp.opacity = (255 * lit(ch.screen_x, ch.screen_y - 16)).round
    end
  end

  # ---------------------------------------------------------------- Fishers of Men
  # The page (src/fishplay.ts) runs each student's game (bait, money, the shop...); the game moves
  # them between the fishing maps, says what they're next to (for the prompt box) and plays the rod.
  # Map events (tools/rmxp/fish_maps.rb): "Start", "Fish stand", "Fish market", "Fish shop", "Fish dock".
  FISH_MAPS_ALL = (148..152).to_a
  def self.fish_here?(map = $game_map&.map_id) = !map.nil? && FISH_MAPS_ALL.include?(map)
  FISH_MARKERS = { "Fish stand" => "stand", "Fish market" => "market", "Fish shop" => "shop", "Fish dock" => "dock",
                   "Fish salter" => "salter" }.freeze

  def self.run_fish_go
    @sit_on = false   # (out of their seats for the game)
    return unless @fish_on && @fish_map.to_i > 0
    return if fish_here?
    unless [GC_MAP, FC_MAP].include?($game_map.map_id) && gc_return
      released = gc_released
      self.gc_return = [$game_map.map_id, $game_player.x, $game_player.y, $game_player.direction] unless [GC_MAP, FC_MAP].include?($game_map.map_id)
      self.gc_return ||= GC_OUTSIDE
      self.gc_released = released if released
    end
    pbSEPlay("GUI sel decision") rescue nil
    x, y = wolf_spot(@fish_map, "Start")
    teleport(@fish_map, x, y, 2)
    RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "fish_arrive", "map" => @fish_map }))
  end

  def self.run_fish_back
    return if @fish_on
    @fish_near = ""
    return unless fish_here?
    keep = gc_released
    self.gc_return ||= GC_OUTSIDE
    teleport(GC_MAP, GC_SPOT[0], GC_SPOT[1], 8)
    self.gc_released = keep
    free_note_later
  end

  # the boat to another spot
  def self.run_fish_travel(map)
    return unless @fish_on && fish_here? && FISH_MAPS_ALL.include?(map) && map != $game_map.map_id
    pbSEPlay("Door exit") rescue nil
    x, y = wolf_spot(map, "Start")
    teleport(map, x, y, 2)
    RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "fish_arrive", "map" => map }))
  end

  # the action button: casting is the page's call (bait, backpack); the stand, market, shop and dock
  # open a card on the page (the game waits until it closes)
  def self.fish_use(what)
    if what == "water"
      RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "fish_use", "what" => what }))
    else
      @busy = true
      begin
        open_card({ "k" => "fish_use", "what" => what })
      ensure
        @busy = false
      end
    end
  end

  def self.check_fish_room
    return unless fish_here? && !@fish_on && @queue.empty?
    @fish_stray = (@fish_stray || 0) + 1
    @queue << { "k" => "fish_back" } if @fish_stray > 300
  end

  # the rod: out it goes, a wait, then "!" (a bite) and it comes back in
  # Fishing (Britain, Dec 7): Enter casts (the rod animation), a wait, then the page's box says what
  # they got (no "!") with Fish again / Stop. Fish again keeps the line in the water (no new cast
  # animation); Stop reels in. They can't walk with the rod out.
  def self.rod_out? = @rod_out == true
  def self.run_fish_cast(wait_ms, _got = true)
    return unless @fish_on && fish_here?
    unless @rod_out
      pbFishingBegin rescue nil
      @rod_out = true
    end
    wait_secs(wait_ms.clamp(0, 6000) / 1000.0)
    RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "fish_landed" }))
  end
  # (like pbFishingEnd, but snappier: it starts on the next frame (the line-in-water one is already
  # showing) and goes straight to walking after the last one)
  def self.fish_rod_in
    return unless @rod_out
    @rod_out = false
    begin
      [1, 2, 3].each_with_index do |pt, i|
        $game_player.pattern = pt
        pbWait(i == 2 ? 0.03 : 0.05)
      end
      $game_player.set_movement_type($PokemonGlobal.surfing ? :surfing_stopped : :walking_stopped)
      $game_player.lock_pattern = false
      $game_player.straighten
      $PokemonGlobal.fishing = false
    rescue StandardError
      (pbFishingEnd rescue nil)
    end
  end

  # Shaymin, the Gratitude Pokémon (Britain, Dec 7): only in the tall grass of The Deep's hidden
  # forest, during a Fishers game. Its level matches their highest-level Pokémon (never under 10), it is
  # easier to catch than usual (class time is short), and once caught it never shows up for them again.
  # Losing doesn't send them out of the class game. It goes to the party, or the PC box if that's full.
  SHAYMIN_MAP = 152
  SHAYMIN_ODDS = 6          # 1 in 6 steps in the grass
  def self.shaymin_caught? = ($PokemonGlobal.instance_variable_get(:@rtj_shaymin) == true rescue false)
  def self.shaymin_check
    return unless @fish_on && $game_map.map_id == SHAYMIN_MAP && !$game_player.moving? && safe?
    pos = [$game_map.map_id, $game_player.x, $game_player.y]
    return if pos == @shay_pos
    @shay_pos = pos
    return if shaymin_caught? || @rod_out
    tag = ($game_map.terrain_tag($game_player.x, $game_player.y) rescue nil)
    return unless tag && (tag.land_wild_encounters rescue false)
    return unless rand(SHAYMIN_ODDS) == 0
    return if ($player.able_pokemon_count rescue 0) <= 0
    level = [($player.party.map(&:level).max rescue 10) || 10, 10].max.clamp(10, 100)
    @busy = true
    begin
      setBattleRule("canLose")
      outcome = WildBattle.start_core(:SHAYMIN, level)
      $PokemonGlobal.instance_variable_set(:@rtj_shaymin, true) if outcome == 4
    ensure
      @busy = false
    end
  rescue StandardError => e
    @busy = false
    puts "[mp] shaymin #{e.class}: #{e.message}" if $__debug
  end

  # the "!" without its sound (it would get old fast)
  def self.silent_exclaim
    @silent_exclaim ||= begin
      a = Marshal.load(Marshal.dump($data_animations[Settings::EXCLAMATION_ANIMATION_ID]))
      a.timings.each { |t| t.se.name = "" if t.se }
      $data_animations << a
      a.id = $data_animations.length - 1
    end
  rescue
    Settings::EXCLAMATION_ANIMATION_ID
  end

  # what the player is next to: a marker one step away (any side), or the water they're facing
  def self.fish_near_what
    return "" unless on_map? && @fish_on && fish_here?
    px, py = $game_player.x, $game_player.y
    $game_map.events.each_value do |e|
      n = e.name.to_s.strip
      # "Fish market 3x2": the marker sits on the top-left of a table or tent that size, and the box
      # shows from any side of it (one tile around it, corners too)
      sw = sh = 1
      if (sz = n.match(/\A(.*?)\s+(\d+)x(\d+)\z/))
        n, sw, sh = sz[1], sz[2].to_i, sz[3].to_i
      end
      kind = FISH_MARKERS[n] || (n.start_with?("Boat to ") ? "boat:#{n.sub("Boat to ", "")}" : nil)
      next unless kind
      return kind if px >= e.x - 1 && px <= e.x + sw && py >= e.y - 1 && py <= e.y + sh
    end
    d = $game_player.direction
    fx = px + (d == 6 ? 1 : d == 4 ? -1 : 0)
    fy = py + (d == 2 ? 1 : d == 8 ? -1 : 0)
    return "" unless $game_map.valid?(fx, fy)
    tag = ($game_map.terrain_tag(fx, fy) rescue nil)
    fishable = tag && (tag.can_fish rescue false)
    fishable && !$game_map.passable?(fx, fy, 10 - d) ? "water" : ""
  end
  def self.fish_near_check
    want = fish_near_what
    if want != @fish_near.to_s
      @fish_near = want
      RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "fish_near", "what" => want }))
    end
    want = gc_near_what
    if want != @gc_near.to_s
      @gc_near = want
      RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "gc_near", "what" => want }))
    end
    want = egypt_near_what
    if want != @eg_near.to_s
      @eg_near = want
      RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "egypt_near", "what" => want }))
    end
    want = wolf_near_what
    if want != @wolf_near.to_s
      @wolf_near = want
      RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "wolf_near", "what" => want }))
    end
  end

  # the Bet Midrash's prompt box: what's in front (across the counter too) or the door mat below
  GC_NEAR = { "Game Corner Trader" => "trader", "Tailor" => "tailor", "Storage box" => "box" }.freeze
  def self.gc_near_what
    return "" unless on_map? && $game_map.map_id == GC_MAP && !$game_temp.message_window_showing
    px, py = $game_player.x, $game_player.y
    d = $game_player.direction
    dx = d == 6 ? 1 : d == 4 ? -1 : 0
    dy = d == 2 ? 1 : d == 8 ? -1 : 0
    find = ->(x, y) { $game_map.events.values.find { |e| e.x == x && e.y == y } }
    e = find.(px + dx, py + dy)
    e ||= find.(px + 2 * dx, py + 2 * dy) if ($game_map.counter?(px + dx, py + dy) rescue false)
    return "" unless e
    n = e.name.to_s.strip
    return(parch_closed? ? "parch_closed" : (@active ? "parch" : "parch_solo")) if n.start_with?("Parchment")
    return(@active && gc_return && !gc_released ? "door_locked" : "door") if n == "Exit"
    GC_NEAR[n] || ""
  end

  # the wolves game's prompt box: what the action button would do here (like wolf_action and the
  # events: someone asleep next to you, the work spot / well / market tent in front, a classmate in front)
  def self.wolf_near_what
    return "" unless on_map? && @wolf_on && wolf_here? && !@wolf_frozen
    px, py = $game_player.x, $game_player.y
    here = (@wolf_bodies || []).select { |z| z["m"].to_i == $game_map.map_id }
    return "body" if here.any? { |z| (z["x"].to_i - px).abs <= 1 && (z["y"].to_i - py).abs <= 1 }
    d = $game_player.direction
    fx = px + (d == 6 ? 1 : d == 4 ? -1 : 0)
    fy = py + (d == 2 ? 1 : d == 8 ? -1 : 0)
    $game_map.events.each_value do |e|
      next unless e.x == fx && e.y == fy
      n = e.name.to_s.strip
      return "task:#{$1}" if n =~ /\ATask: (.+)\z/
      if n =~ /\AMaze spot (\d+)/
        job = maze_job($1)
        return "task:#{job}" if job
      end
      return "well" if n == "Well"
      return "shop" if n == "Market vendor"
    end
    return "player" if @ghosts.values.any? { |gh| gh.x == fx && gh.y == fy }
    ""
  end

  # the village and its houses (each house inside is its own map)
  WOLF_MAPS_ALL = (137..144).to_a
  def self.wolf_here?(map = $game_map&.map_id) = !map.nil? && (@wolf_maps || WOLF_MAPS_ALL).include?(map)
  # class-game rooms: never saved there (a save would put the student in them outside class)
  def self.no_save_here? = !$game_map.nil? && ([FC_MAP] + WOLF_MAPS_ALL + FISH_MAPS_ALL + EGYPT_MAPS).include?($game_map.map_id)

  def self.run_wolf_go
    @sit_on = false   # (out of their seats for the game)
    return unless @wolf_on && @wolf_map.to_i > 0
    unghost   # (a new game: nobody is a ghost any more, even when "Play again" finds them still in the village)
    return if wolf_here?
    unless [GC_MAP, FC_MAP].include?($game_map.map_id) && gc_return
      released = gc_released
      self.gc_return = [$game_map.map_id, $game_player.x, $game_player.y, $game_player.direction] unless [GC_MAP, FC_MAP].include?($game_map.map_id)
      self.gc_return ||= GC_OUTSIDE
      self.gc_released = released if released
    end
    @wolf_asleep = false
    # straight to the lobby (no message to press past: the name and character are picked there)
    pbSEPlay("GUI sel decision") rescue nil
    x, y = wolf_spot(@wolf_map, "Start")
    teleport(@wolf_map, x, y, 2)
  end

  def self.run_wolf_back
    return if @wolf_on
    wolf_wake
    return unless wolf_here?
    keep = gc_released
    self.gc_return ||= GC_OUTSIDE
    teleport(GC_MAP, GC_SPOT[0], GC_SPOT[1], 8)
    self.gc_released = keep
    free_note_later
  end

  # just the ghost look (keeps the light and the job marks the page has already sent)
  def self.unghost
    @wolf_asleep = false
    $game_player.opacity = 255
    $game_player.through = false
  end

  def self.wolf_wake
    @wolf_asleep = false
    @wolf_frozen = false
    @wolf_bodies = []
    @wolf_light = 0
    @wolf_shoes = false
    @wolf_marks = []
    $game_player.opacity = 255
    $game_player.through = false
  end

  # the game starts: fade to black, everyone to their own spot in the village (then a countdown)
  def self.run_wolf_scatter(x, y)
    return unless @wolf_on && wolf_here?
    pbSEPlay("GUI sel decision") rescue nil
    if $game_map.map_id != @wolf_map
      teleport(@wolf_map, x, y, 2)
    else
      pbFadeOutIn do
        $game_player.moveto(x, y)
        $game_player.turn_down
        $game_player.center(x, y) rescue nil
      end
    end
  end

  # everyone in a ring around the meeting spot, facing the middle
  def self.run_wolf_meet(i, of)
    return unless wolf_here?
    meet = @meet_map || @wolf_map
    cx, cy = wolf_spot(meet, "Meeting")
    of = [of, 1].max
    r = of > 14 ? 4 : of > 8 ? 3 : 2
    a = 2 * Math::PI * i / of
    spots = [[cx + (r * Math.cos(a)).round, cy + (r * Math.sin(a)).round]]
    spots += (-1..1).flat_map { |dx| (-1..1).map { |dy| [spots[0][0] + dx, spots[0][1] + dy] } }
    dx, dy = cx - spots[0][0], cy - spots[0][1]
    dir = dx.abs > dy.abs ? (dx > 0 ? 6 : 4) : (dy > 0 ? 2 : 8)
    pbSEPlay("GUI sel decision") rescue nil
    # remember where they were (they go back after the vote)
    @meet_return ||= [$game_map.map_id, $game_player.x, $game_player.y, $game_player.direction]
    # everyone to the synagogue (from a house or the village): fade out, move, fade in
    if $game_map.map_id != meet
      pbFadeOutIn do
        $game_temp.player_new_map_id    = meet
        $game_temp.player_new_x         = cx
        $game_temp.player_new_y         = cy
        $game_temp.player_new_direction = dir
        $scene.transfer_player
        $game_map.autoplay
        $game_map.refresh
        x, y = spots.find { |sx, sy| $game_map.valid?(sx, sy) && $game_map.passable?(sx, sy, 0) } || [cx, cy]
        $game_player.moveto(x, y)
        $game_player.center(x, y) rescue nil
      end
      return
    end
    x, y = spots.find { |sx, sy| $game_map.valid?(sx, sy) && $game_map.passable?(sx, sy, 0) } || [cx, cy]
    pbFadeOutIn do
      $game_player.moveto(x, y)
      $game_player.center(x, y) rescue nil
      dx, dy = cx - x, cy - y
      dx.abs > dy.abs ? (dx > 0 ? $game_player.turn_right : $game_player.turn_left) : (dy > 0 ? $game_player.turn_down : $game_player.turn_up)
    end
  end

  # after the vote: back to where they were before the meeting (fade out, move, fade in)
  def self.run_wolf_unmeet
    back = @meet_return
    @meet_return = nil
    return unless back && @wolf_on && wolf_here?
    map, x, y, dir = back
    if map == $game_map.map_id
      pbFadeOutIn do
        $game_player.moveto(x, y)
        $game_player.center(x, y) rescue nil
      end
    else
      teleport(map, x, y, dir)
    end
  end

  def self.run_wolf_sleep(body, last = false)
    return if @wolf_asleep || @wolf_over
    @wolf_asleep = true
    if body
      # knocked over: a hit, a hop, then lying flat for a moment...
      pbSEPlay("Battle damage super") rescue nil
      $game_screen.start_shake(7, 9, 16) rescue nil
      $game_screen.start_flash(Color.new(200, 0, 0, 200), 14) rescue nil
      $game_player.jump(0, 0) rescue nil
      wait_secs(0.45)
      pbSEPlay("Pkmn faint") rescue nil
      wait_secs(2.0) { lie_down(true) }
      # ...then the scare on the page, then fade to black and back as a ghost
      RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "wolf_scared" }))
      wait_secs(2.6) { lie_down(true) }
      pbFadeOutIn do
        lie_down(false)
        $game_player.opacity = 130
      end
    else
      $game_player.opacity = 130
      pbMessage(_INTL("You were sent out of the village.")) unless @wolf_over
    end
    # (no ghost talk when that was the end of the game)
    return if last || @wolf_over
    pbMessage(_INTL("You're a ghost now. Walk anywhere\nand keep doing tasks to help the sheep!"))
  end

  # the wolf's pounce (on the wolf's own screen)
  def self.run_wolf_pounce
    pbSEPlay("Battle damage normal") rescue nil
    $game_screen.start_shake(4, 9, 8) rescue nil
    $game_player.jump(0, 0) rescue nil
    wait_secs(0.4)
  end

  # wait (the map keeps moving), doing something every frame
  def self.wait_secs(s)
    t = now + s
    while now < t
      Graphics.update
      Input.update
      pbUpdateSceneMap rescue nil
      yield if block_given?
    end
  end

  # the player's own picture lying on its side (or back up)
  def self.lie_down(on)
    sp = ($scene.instance_variable_get(:@spritesetGlobal)&.playersprite rescue nil)
    return unless sp
    if on
      sp.ox = sp.src_rect.width / 2
      sp.oy = sp.src_rect.height / 2
      sp.angle = 90
      sp.y = $game_player.screen_y - 12
    else
      sp.angle = 0
    end
  end

  def self.wolf_frozen? = @wolf_frozen == true && @wolf_on == true && wolf_here?
  # the character picked from the locker (src/locker.ts): only in the class games (the Game Corner,
  # the Four Corners room, the wolves village), only while in a class
  CLASS_MAPS = [124, 136] + (137..144).to_a + (148..152).to_a + [168, 169]
  # Four Corners: no menu at all (no changing characters mid-game)
  # no pause menu (Pokémon, Bag, Options...) in the class games: Four Corners, Wolves, Fishers,
  # Escape to Egypt (Britain, Dec 16: Shift opened it mid-game and students got stuck)
  def self.no_menu? = watching? || (!$game_map.nil? && no_save_here?)

  # ---- The teacher's "Watch as a student" (?watch=CODE): an invisible player that never moves
  # itself or touches anything. The camera follows the student picked on the page (going to
  # their map when they change maps), or the arrow keys pan around.
  def self.watching? = $__watch == true
  WatchStart = Class.new do
    def main
      Graphics.transition(0)
      RTJMP.install_late unless RTJMP.instance_variable_get(:@late_done)
      $__class_hold = true
      Game.start_new
      $player.name = "Teacher" rescue nil
    end
  end
  def self.watch_update
    p = $game_player
    p.transparent = true
    p.through = true
    w = @watch
    if w
      if $game_map.map_id != w[:map]
        return if $game_temp.player_transferring || @busy || (@watch_tp_at && now - @watch_tp_at < 1.5)
        @watch_tp_at = now
        @busy = true
        begin
          teleport(w[:map], w[:x], w[:y], 2)
        ensure
          @busy = false
        end
        return
      end
      g = @ghosts[w[:uid]]
      rx, ry = g ? [g.real_x, g.real_y] : [w[:x] * Game_Map::REAL_RES_X, w[:y] * Game_Map::REAL_RES_Y]
      $game_map.display_x = rx - Game_Player::SCREEN_CENTER_X
      $game_map.display_y = ry - Game_Player::SCREEN_CENTER_Y
    else
      step = 24
      case Input.dir4
      when 2 then $game_map.display_y += step
      when 8 then $game_map.display_y -= step
      when 4 then $game_map.display_x -= step
      when 6 then $game_map.display_x += step
      end
    end
  rescue StandardError => e
    puts "[mp] watch: #{e.message}" if $__debug
  end
  def self.class_lobby? = @active == true && !$game_map.nil? && CLASS_MAPS.include?($game_map.map_id)
  # on a class-game map at all (session or not): no Surf, no Pokémon following
  def self.class_room? = !$game_map.nil? && CLASS_MAPS.include?($game_map.map_id)
  # In the Wolves game nobody plays as their own game character (it would give away who they are):
  # no class look picked = a starter one. In the Game Corner their own look is fine.
  WOLF_STARTER = ["NPC 01", "NPC 02", "NPC 05", "NPC 09"].freeze
  def self.wolf_skin
    return nil unless class_lobby?
    return nil if fish_here?   # (Fishers: their own trainer, the only look with a fishing animation)
    return @wolf_skin if @wolf_skin
    wolf_here? ? (@wolf_default ||= WOLF_STARTER.sample) : nil
  end

  # the pause menu in the class games: only Characters (the locker) and Options
  def self.open_locker
    open_card({ "k" => "locker_open" })
    $game_player.refresh_charset rescue nil
  end
  def self.wolf_shoes? = (@wolf_shoes == true && @wolf_on == true && wolf_here?) || (@fish_run == true && @fish_on == true && fish_here?)

  # a task station (map event): the page asks a question
  def self.wolf_task(name)
    return pbMessage(_INTL("A place to work.")) unless @active && @wolf_on && wolf_here?
    open_card({ "k" => "wolf_task", "station" => name.to_s })
  end

  # ---------------------------------------------------------------- the hedge maze
  # Each game the teacher's page hides the maze jobs at different "Maze spot N" events; the job
  # hidden at a spot shows its picture there (a spot with nothing is just hedge and grass).
  MAZE_PICS = { "Find the lost lamb" => ["Followers/WOOLOO", 2, true], "Pick the berries" => ["berrytree_CHERIBERRY", 8, false],
                "Fill the water jug" => ["Object jug", 2, false] }
  def self.maze_job(n) = @wolf_on && wolf_here? ? (@maze_spots || {})[n.to_s] : nil

  def self.maze_spot(n)
    st = maze_job(n)
    return wolf_task(st) if st
    pbMessage(_INTL("Just hedges and grass here."))
  end

  def self.update_maze_spots
    return unless on_map?
    key = [$game_map.map_id, @wolf_on && wolf_here? ? @maze_spots : nil, Graphics.frame_count / 120]   # (again now and then, in case the events reset)
    return if key == @maze_key
    @maze_key = key
    $game_map.events.each_value do |e|
      next unless e.name.to_s =~ /\AMaze spot (\d+)/
      pic, dir, anim = MAZE_PICS[maze_job($1).to_s]
      e.instance_variable_set(:@character_name, pic || "")
      e.instance_variable_set(:@tile_id, 0)
      e.instance_variable_set(:@direction, dir || 2)
      e.instance_variable_set(:@direction_fix, true)
      e.instance_variable_set(:@step_anime, anim ? true : false)
      e.instance_variable_set(:@through, pic.nil?)
    end
  end

  # the village well: draw water (a task) or ring the alarm
  def self.wolf_well
    return pbMessage(_INTL("A deep well. The water is cold.")) unless @active && @wolf_on && wolf_here?
    c = pbMessage(_INTL("The village well."), [_INTL("Draw water"), _INTL("Ring the alarm!"), _INTL("Leave it")], 3)
    wolf_task("Draw water") if c == 0
    wolf_alarm if c == 1
  end

  # the market tent: spend stars (the page shows the shop)
  def self.wolf_shop
    return pbMessage(_INTL("The market tent is closed tonight.")) unless @active && @wolf_on && wolf_here?
    open_card({ "k" => "wolf_shop" })
  end

  def self.wolf_alarm
    return pbMessage(_INTL("An alarm for emergencies.")) unless @active && @wolf_on
    RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "wolf_alarm" }))
  end

  # action button on the wolves map: a sleeping classmate in front (found them), or an awake one
  def self.wolf_action
    dx = { 4 => -1, 6 => 1 }[$game_player.direction] || 0
    dy = { 8 => -1, 2 => 1 }[$game_player.direction] || 0
    fx = $game_player.x + dx
    fy = $game_player.y + dy
    # (the sleeping ones don't block the way: right in front, or right where you're standing)
    here = (@wolf_bodies || []).select { |z| z["m"].to_i == $game_map.map_id }
    b = here.find { |z| z["x"].to_i == fx && z["y"].to_i == fy } ||
        here.find { |z| z["x"].to_i == $game_player.x && z["y"].to_i == $game_player.y } ||
        here.find { |z| (z["x"].to_i - $game_player.x).abs <= 1 && (z["y"].to_i - $game_player.y).abs <= 1 }
    if b
      RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "wolf_act", "target" => b["uid"].to_s, "body" => true }))
      return
    end
    # a classmate right in front (or, if nobody's there, right next to you or on your tile)
    px, py = $game_player.x, $game_player.y
    g = @ghosts.values.find { |gh| gh.x == fx && gh.y == fy } ||
        @ghosts.values.select { |gh| (gh.x - px).abs <= 1 && (gh.y - py).abs <= 1 }.min_by { |gh| (gh.x - px).abs + (gh.y - py).abs }
    # (nobody there: the page decides if that means something, like a wolf's 🎭 Play dead)
    RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "wolf_act", "target" => g ? g.uid.to_s : "", "body" => false }))
  end

  # the sleeping ones, lying down where they fell (with Zzz)
  def self.update_bodies
    want = on_map? && @wolf_on && wolf_here? ? (@wolf_bodies || []).select { |z| z["m"].to_i == $game_map.map_id } : []
    key = want.map { |z| [z["uid"], z["x"], z["y"]] }
    if key != @bodies_key
      @bodies_key = key
      (@body_sprites || []).each { |sp, zz, _| sp.dispose; zz.bitmap&.dispose; zz.dispose }
      @body_sprites = want.map do |z|
        ch = Ghost.new($game_map)
        ch.moveto(z["x"].to_i, z["y"].to_i)
        ch.graphic = z["s"].to_s
        ch.turn_down
        sp = Sprite_Character.new(Spriteset_Map.viewport, ch)
        zz = Sprite.new(Spriteset_Map.viewport)
        zz.bitmap = Bitmap.new(64, 24)
        zz.bitmap.font.size = 18
        zz.bitmap.font.bold = true
        zz.bitmap.font.color = Color.new(40, 40, 60)
        zz.bitmap.draw_text(1, 1, 64, 22, "Zzz")
        zz.bitmap.font.color = Color.new(255, 255, 255)
        zz.bitmap.draw_text(0, 0, 64, 22, "Zzz")
        [sp, zz, ch]
      end
    end
    (@body_sprites || []).each do |sp, zz, ch|
      sp.update
      # lying on their side, turned around the middle of the picture, centered on their tile
      sp.ox = sp.src_rect.width / 2
      sp.oy = sp.src_rect.height / 2
      sp.angle = 90
      sp.x = ch.screen_x
      sp.y = ch.screen_y - 12
      zz.x = ch.screen_x + 4
      zz.y = ch.screen_y - 46 + ((Graphics.frame_count / 20) % 2) * 3
      zz.z = sp.z + 1
    end
  end

  # ---------------------------------------------------------------- the wolves' night
  # A dark night on the wolves map: each student sees a soft circle around them (@wolf_light tiles,
  # set by the page: bigger with a Lantern or as a ghost). Nothing else gives light. Classmates and sleeping students outside the light are hidden. The page draws the
  # dark picture (bmp_dark in src/engine.ts: dark everywhere, soft holes for the lights).
  DARK = 246        # how dark the dark is (0..255)
  def self.dark_on? = on_map? && ((@wolf_on && wolf_here? && @wolf_light.to_i > 0) || (@eg_on && $game_map.map_id == EGYPT_TOWN && @eg && @eg["light"].to_i > 0))

  # the lights on screen: [x, y, radius in pixels]
  def self.lights
    # only your own light (no torches, no light from classmates)
    r = (@eg_on && egypt_here? ? (@eg ? @eg["light"].to_i : 3) : @wolf_light.to_i) * 32 + 16
    t = now
    if @flick_until && t < @flick_until
      # flickering: on and off, faster and faster
      @flick_next ||= 0
      if t >= @flick_next
        @flick_on = !@flick_on
        left = @flick_until - t
        @flick_next = t + (@flick_on ? 0.05 + rand * 0.25 * left / 3 : 0.04 + rand * 0.12)
      end
      r = @flick_on ? r : (@out_r.to_i > 0 ? @out_r * 32 + 16 : 14)
    elsif @out_until && t < @out_until
      r = @out_r.to_i > 0 ? @out_r * 32 + 16 : 14   # out: you can only just see yourself (wolves: a small light)
    end
    out = [[$game_player.screen_x, $game_player.screen_y - 16, r]]
    # lamps (events named "Torch N": N tiles of light; only the market has one), on even in a Blackout
    if @torch_map != $game_map.map_id
      @torch_map = $game_map.map_id
      @torches = $game_map.events.values.filter_map { |e| (n = e.name.to_s[/\ATorch\s*(\d+)/i, 1]) ? [e, n.to_i] : nil }
    end
    (@torches || []).each { |e, n| out << [e.screen_x, e.screen_y - 16, n * 32 + 16] }
    # Escape to Egypt: Herod's soldiers carry torches (seen from far off)
    # (as far as they see all around: anyone in the light is seen)
    tr = ((@eg && @eg["near"] ? @eg["near"].to_f : 2.5) * 32 + 16).round
    (@eg_soldiers || []).each { |e, _| out << [e.screen_x, e.screen_y - 16, tr] unless e.instance_variable_get(:@eg_off) } if @eg_on && $game_map.map_id == EGYPT_TOWN
    out
  end

  # ---------------------------------------------------------------- the locker
  # Looks collected from packs (src/locker.ts), kept in the save file. Packs cost Game Corner coins.
  def self.skins_owned
    g = $PokemonGlobal
    return [] unless g
    g.instance_variable_set(:@rtj_skins, []) unless g.instance_variable_get(:@rtj_skins).is_a?(Array)
    g.instance_variable_get(:@rtj_skins)
  end

  def self.send_locker(res = "")
    RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump({ "k" => "locker", "skins" => skins_owned, "coins" => ($player ? coins : 0), "res" => res }))
  end

  def self.buy_pack(m)
    price = m["price"].to_i.clamp(1, 10_000)
    return send_locker("coins") unless $player && coins >= price
    got = (m["got"].is_a?(Array) ? m["got"] : []).map(&:to_s).first(5).select { |s| (pbResolveBitmap("Graphics/Characters/" + s) rescue nil) }
    self.coins = coins - price
    list = skins_owned
    got.each { |s| list << s unless list.include?(s) }
    self.coins = coins + m["refund"].to_i.clamp(0, price)
    pbSEPlay("Mart buy item") rescue nil
    send_locker("ok")
  end

  # Wolves: a bouncing yellow ! over each work spot on this student's list (seen even in the dark)
  def self.update_marks
    want = on_map? && @wolf_on && wolf_here? ? (@wolf_marks || []) : on_map? && @eg_on && egypt_here? ? (@eg_marks || []) : []
    key = [$game_map&.map_id, want, @maze_spots]
    if key != @marks_key
      @marks_key = key
      (@mark_sprites || []).each { |sp, _| sp.dispose }
      seen = {}
      @mark_sprites = want.empty? ? [] : $game_map.events.values.filter_map do |e|
        st = e.name.to_s =~ /\ATask:\s*(.+)/ ? $1.strip.sub(/\s*\(\d+\)\z/, "") : e.name.to_s =~ /\AMaze spot (\d+)/ ? (@maze_spots || {})[$1] : e.name.to_s =~ /\AHouse door (\d+)\z/ ? "door:#{$1}" : (e.name.to_s == "Well" ? "Draw water" : nil)
        next nil unless st && want.include?(st) && !seen[st]
        seen[st] = true
        sp = Sprite.new(Spriteset_Map.viewport)
        sp.bitmap = mark_bitmap
        sp.z = 3480
        [sp, e]
      end
    end
    (@mark_sprites || []).each do |sp, e|
      sp.x = e.screen_x - 12
      sp.y = e.screen_y - 64 + (Math.sin(Graphics.frame_count / 8.0) * 4).round
    end
  end

  def self.mark_bitmap
    @mark_bmp ||= begin
      b = Bitmap.new(24, 32)
      b.font.size = 30
      b.font.bold = true
      b.font.color = Color.new(60, 40, 0)
      [[-2, 0], [2, 0], [0, -2], [0, 2]].each { |ox, oy| b.draw_text(ox, oy, 24, 32, "!", 1) }
      b.font.color = Color.new(255, 214, 40)
      b.draw_text(0, 0, 24, 32, "!", 1)
      b
    end
  end

  # how well a spot on screen can be seen: 1 in the light, fading to 0 at the edge of it
  def self.lit(x, y)
    return 1.0 unless dark_on?
    best = 0.0
    (@lights_now || lights).each do |lx, ly, r|
      d = Math.hypot(x - lx, y - ly)
      v = d < r * 0.7 ? 1.0 : d > r ? 0.0 : (r - d) / (r * 0.3)
      best = v if v > best
    end
    best
  end

  def self.update_dark
    unless dark_on?
      if @dark
        @dark.bitmap&.dispose
        @dark.dispose
        @dark = nil
        @lights_now = nil
        @dark_key = nil
      end
      return
    end
    vp = Spriteset_Map.viewport
    if @dark.nil? || @dark.disposed? || @dark.viewport != vp
      @dark = Sprite.new(vp)
      @dark.bitmap = Bitmap.new(Graphics.width, Graphics.height)
      @dark.z = 3450
      @dark_key = nil
    end
    @lights_now = lights
    key = @lights_now.map { |x, y, r| [x.round, y.round, r] }
    return if key == @dark_key
    @dark_key = key
    RGSSRuntime.call(:bmp_dark, @dark.bitmap.__id, DARK, key.map { |x, y, r| "#{x},#{y},#{r}" }.join(";"))
  end

  # Power-ups: slowed (half speed) or frozen (can't move) for a few seconds
  def self.start_fx(kind, secs)
    return unless %w[slow freeze].include?(kind)
    @fx_kind = kind
    @fx_until = now + secs.clamp(1, 10)
    $game_screen.start_flash(kind == "freeze" ? Color.new(140, 200, 255, 160) : Color.new(120, 220, 120, 120), 12) rescue nil
    pbSEPlay(kind == "freeze" ? "Mining iron" : "Battle effect message") rescue nil
  end
  def self.fx?(kind) = @fx_kind == kind && @fx_until && now < @fx_until

  # out of any class game for good (nothing pulls them back in: no meeting, no stray check)
  def self.quit_games
    if @wolf_on || wolf_here?
      @wolf_on = false
      @queue.reject! { |q| %w[wolf_go wolf_meet wolf_sleep wolf_scatter wolf_unmeet].include?(q["k"]) }
      wolf_wake rescue nil
    end
    @fc_on = false if on_map? && $game_map.map_id == FC_MAP
    if @eg_on || egypt_here?
      @eg_on = false
      @queue.reject! { |q| %w[egypt_go egypt_move].include?(q["k"]) }
      egypt_reset
    end
  end

  def self.run_gc_back(m)
    mark_done(m["ev"])
    # sent somewhere by the teacher (a town): back to where they were before that
    spot = place_return
    if spot.is_a?(Array) && spot.length == 4 && !(wolf_here? || fish_here? || egypt_here? || $game_map.map_id == FC_MAP)
      self.place_return = nil
      self.gc_return = nil if $game_map.map_id == GC_MAP
      pbSEPlay("GUI sel decision") rescue nil
      teleport(*spot)
      return
    end
    go_back_from_corner(_INTL("Your teacher is sending everyone back."))
  end

  # The teacher sends everyone to a town ("map,x,y"); "Send everyone back" takes them back to where
  # they were before the first move (kept in the save, like the Game Corner's).
  def self.place_return = safe_spot($PokemonGlobal.instance_variable_get(:@rtj_place_return))
  def self.place_return=(v)
    $PokemonGlobal.instance_variable_set(:@rtj_place_return, safe_spot(v))
  end
  def self.run_go_place(m)
    mark_done(m["ev"])
    return if wolf_here? || fish_here? || egypt_here? || $game_map.map_id == FC_MAP   # (in a class game: not now)
    map, x, y = m["to"].to_s.split(",").map(&:to_i)
    infos = (pbLoadMapInfos rescue load_data("Data/MapInfos.rxdata"))
    return unless infos && infos[map]
    return if $game_map.map_id == map && $game_player.x == x && $game_player.y == y
    # the Game Corner's own "back" spot counts as where they were
    from = $game_map.map_id == GC_MAP && gc_return.is_a?(Array) ? gc_return : [$game_map.map_id, $game_player.x, $game_player.y, $game_player.direction]
    self.place_return ||= from
    self.gc_return = nil if $game_map.map_id == GC_MAP
    pbSEPlay("GUI sel decision") rescue nil
    teleport(map, x, y, 2)
  end

  # Start of class: until the teacher releases the class, everyone waits in the Game Corner (Tailor,
  # storage box, practice parchments). A new player skips the intro and plays it once released.
  GC_OUTSIDE = [86, 37, 28, 2]   # in Cana, just outside the Bet Midrash door (the Game Corner)
  INTRO_START = -> { [$data_system.start_map_id, $data_system.start_x, $data_system.start_y, 2] }

  # free: joining a class that was already let go: start in the Game Corner with the door open
  def self.run_hold(free = false)
    # in a Four Corners or Wolves game (a late joiner is sent straight in): they go back to the Game Corner after it
    if $game_map.map_id == FC_MAP || (@wolf_on && wolf_here?) || (@fish_on && fish_here?) || (@eg_on && egypt_here?)
      self.gc_return ||= GC_OUTSIDE
      self.gc_released = free
      return
    end
    if $game_map.map_id == GC_MAP
      if gc_return   # already waiting here (or sent here by the teacher): the door locks again
        self.gc_released = false
      else
        self.gc_return = GC_OUTSIDE
      end
      run_free if free
      return
    end
    self.gc_return = [$game_map.map_id, $game_player.x, $game_player.y, $game_player.direction]
    if free
      pbMessage(_INTL("\\se[GUI sel decision]You're in class!\nEveryone starts in the Bet Midrash."))
      teleport(GC_MAP, GC_SPOT[0], GC_SPOT[1], 8)
      run_free
    else
      pbMessage(_INTL("\\se[GUI sel decision]Class is starting!\nEveryone meets in the Bet Midrash."))
      teleport(GC_MAP, GC_SPOT[0], GC_SPOT[1], 8)
      waiting_note
    end
  end

  def self.waiting_note
    pbMessage(_INTL("Wait here for your teacher.\nChange clothes, check your box,"))
    pbMessage(_INTL("or sit at a parchment\nto earn coins!"))
  end

  # Released: everyone stays put. Walking out the door takes them back to where they were.
  def self.run_free
    # still in a class game (it just ended, or is still going): open the door now, and tell them when
    # they're back in the Bet Midrash (Britain, Dec 16: "let everyone go" after a game did nothing)
    if game_room?($game_map.map_id)
      self.gc_return ||= GC_OUTSIDE
      self.gc_released = true
      @free_later = true
      return
    end
    return unless gc_return && $game_map.map_id == GC_MAP
    self.gc_released = true
    pbMessage(_INTL("\\se[GUI sel decision]Your teacher let everyone go!\nYou can leave whenever you're ready."))
    pbMessage(_INTL("Walk out the door to go\nback to where you were."))
  end

  def self.queue_note = @queue << { "k" => "new_note" }
  # let go while they were in a game room: they hear it once they're back in the Bet Midrash
  def self.free_note_later
    return unless @free_later
    @free_later = false
    @queue << { "k" => "free_note" }
  end

  # a new game while the class waits: start in the Game Corner, the intro comes after
  def self.hold_new_game? = $__class_hold == true

  def self.go_back_from_corner(note = nil)
    spot = gc_return
    return unless spot.is_a?(Array) && spot.length == 4
    self.gc_return = nil
    pbMessage(note) if note
    teleport(*spot)
  end

  # ---------------------------------------------------------------- the Cana Game Corner (map 124, the house with the Game Corner sign in Cana)
  # Seats: a quiz parchment on the table in front of each chair. In class it opens the teacher's round
  # (and the room stays locked until the teacher sends everyone back). Solo, a round costs coins and
  # good play wins coins back. The Seller sells coins; the Trader swaps coins for prizes.
  GC_MAX_WIN = 1000   # most coins one sitting can bring (a safety limit, not a goal)
  GC_COIN_DEALS = [[50, 1000], [500, 10000]]
  # [item, coins, seals needed]: better prizes open up as you earn seals (1 Cana, 2 Nazareth, 3 Capernaum)
  GC_PRIZES = [[:SUPERPOTION, 15, 0], [:FULLHEAL, 25, 0], [:GREATBALL, 30, 1], [:REVIVE, 50, 1],
               [:ULTRABALL, 80, 2], [:PPUP, 150, 2], [:RARECANDY, 200, 3], [:NUGGET, 300, 3],
               [:SHIMMERSTONE, 4000, 2]]   # makes a Pokémon shiny (RTJ Shimmer Stone plugin)
  SEAL_NAMES = ["", "the Cana Seal", "the Nazareth Seal", "the Capernaum Seal"]
  def self.seal_count = ($player.badges.count { |b| b } rescue 0)

  def self.coins = ($player.coins rescue 0).to_i
  def self.add_coins(n)
    n = n.to_i.clamp(0, GC_MAX_WIN)
    return if n <= 0 || !$player
    self.coins = coins + n
    pbSEPlay("Mart buy item") rescue nil
  end
  def self.coins=(v)
    max = (Settings::MAX_COINS rescue 99_999)
    $player.coins = v.to_i.clamp(0, max)
  end

  # the card on the page; returns what the page said when it closed
  def self.open_card(msg)
    @gc_closed = nil
    @rush_wait = nil
    @in_card = true
    RGSSRuntime.call(:mp_cmd, RTJTrade::JSON_LITE.dump(msg))
    started = now
    loop do
      Graphics.update
      poll_inbox
      break if @gc_closed
      break if urgent? && now - (@rush_wait ||= now) > 1.5   # (the page closes its card; don't wait long)
      break if msg["solo"].nil? && !@active && now - started > 2   # left the class while the card was up
    end
    Input.update
    res = @gc_closed || {}
    @gc_closed = nil
    res
  ensure
    @in_card = false
  end

  # the parchment at a seat
  # the parchment at a seat. Free to read; every right answer earns coins (kept even if you stop
  # early). In class it's the teacher's round when one is going, practice when not.
  def self.gc_seat
    if parch_closed?
      pbMessage(_INTL("The parchment is rolled up for now.\nEyes on your teacher!"))
      return
    end
    goal = defined?(RTJOutfits) ? RTJOutfits.goal_info : nil
    unless @active
      pbMessage(_INTL("A quiz parchment!\nRight answers earn coins."))
      return unless pbConfirmMessage(_INTL("Read it?\nYou have {1} coins.", coins))
    end
    msg = { "k" => "gc_open" }
    msg["solo"] = true unless @active
    msg["goal"] = goal if goal
    res = open_card(msg)
    won = res["won"].to_i.clamp(0, GC_MAX_WIN)
    if won > 0
      self.coins = coins + won
      pbMessage(_INTL("\\se[Mart buy item]You earned {1} coins!\nYou have {2} now.", won, coins))
    elsif res["played"]
      pbMessage(_INTL("No coins this time.\nKeep practicing!"))
    elsif !@active
      pbMessage(_INTL("You put the parchment down."))
    end
    go_back_from_corner if @active && res["back"] && gc_return
  end

  # the exit door: locked while the teacher has the class in the Game Corner
  # (true runs gc_locked_note in place of the door's own exit to Cana)
  def self.gc_locked? = !gc_return.nil?
  def self.gc_locked_note
    if @active && !gc_released
      pbMessage(_INTL("The door won't open yet.\nYour teacher will send everyone back."))
      $game_player.turn_up
      $game_player.move_up rescue nil
      return
    end
    pbSEPlay("Door exit") rescue nil
    go_back_from_corner
  end

  def self.gc_seller
    if @active
      pbMessage(_INTL("\\bSeller: During class, coins are free!"))
      pbMessage(_INTL("\\bFind a seat and read\nthe parchment on the table."))
      return
    end
    pbMessage(_INTL("\\bSeller: Need coins to play?\nYou have {1} coins.", coins))
    loop do
      choices = GC_COIN_DEALS.map { |n, price| _INTL("{1} coins: ${2}", n, price.to_s_formatted) } + [_INTL("No thanks")]
      pick = pbMessage(_INTL("\\bHow many would you like?\nYou have ${1}.", $player.money.to_s_formatted), choices, choices.length)
      break if pick.nil? || pick >= GC_COIN_DEALS.length
      n, price = GC_COIN_DEALS[pick]
      if $player.money < price
        pbMessage(_INTL("\\bYou don't have enough money."))
        next
      end
      $player.money -= price
      self.coins = coins + n
      pbMessage(_INTL("\\se[Mart buy item]Here you go!\nYou have {1} coins now.", coins))
      break
    end
    pbMessage(_INTL("\\bCome back anytime!"))
  end

  def self.gc_trader
    pbMessage(_INTL("\\bTrader: Trade your coins for prizes!\nYou have {1} coins.", coins))
    prizes = GC_PRIZES.select { |item, _| GameData::Item.exists?(item) }
    loop do
      seals = seal_count
      choices = prizes.map do |item, cost, need|
        name = GameData::Item.get(item).name
        seals >= need ? _INTL("{1}: {2} coins", name, cost) : (need == 1 ? _INTL("{1}: needs 1 seal", name) : _INTL("{1}: needs {2} seals", name, need))
      end + [_INTL("No thanks")]
      pick = pbMessage(_INTL("\\bWhat would you like?"), choices, choices.length)
      break if pick.nil? || pick >= prizes.length
      item, cost, need = prizes[pick]
      name = GameData::Item.get(item).name
      if seals < need
        pbMessage(_INTL("\\bThe {1} is for trainers\nwith {2}.", name, SEAL_NAMES[need] || _INTL("{1} seals", need)))
        pbMessage(_INTL("\\bEarn it at a Seal House,\nthen come back!"))
        next
      end
      if coins < cost
        pbMessage(_INTL("\\bThat one is {1} coins.\nYou have {2}.", cost, coins))
        next
      end
      # how many? (like the markets): up to what your coins and bag allow, 99 at most
      most = [coins / cost, 99].min
      most -= 1 while most > 0 && !$bag.can_add?(item, most)
      if most < 1
        pbMessage(_INTL("\\bYour bag is full."))
        next
      end
      qty = 1
      if most > 1
        params = ChooseNumberParams.new
        params.setRange(1, most)
        params.setDefaultValue(1)
        params.setCancelValue(0)
        qty = pbMessageChooseNumber(_INTL("\\b{1}? Sure.\nHow many would you like?", name), params)
        next if qty <= 0
      end
      plural = qty > 1 ? (GameData::Item.get(item).name_plural rescue name) : name
      next unless pbConfirmMessage(qty > 1 ? _INTL("\\bTrade {1} coins\nfor {2} {3}?", cost * qty, qty, plural)
                                           : _INTL("\\bTrade {1} coins\nfor a {2}?", cost, name))
      self.coins = coins - cost * qty
      pbReceiveItem(item, qty)
    end
    pbMessage(_INTL("\\bCome back anytime!"))
  end

  # old name (the host before the room had seats)
  def self.game_corner_host = gc_seat

  # ---------------------------------------------------------------- setup
  def self.install
    return unless defined?(Scene_Map) && defined?(Game_Character)
    define_ghost
    # watching: no title screen, straight into the game (Main defines pbCallTitle after this runs,
    # so the intro scene itself is the one changed)
    if watching? && defined?(Scene_Intro)
      Scene_Intro.prepend(Module.new { def main = RTJMP::WatchStart.new.main })
    end
    if defined?(EventHandlers)
      EventHandlers.add(:on_wild_species_chosen, :rtj_class_swarm, proc { |encounter| RTJMP.swarm_species(encounter) })
      # Escape Rope: walking from outside into a cave remembers the way out (any cave, no event needed)
      EventHandlers.add(:on_leave_map, :rtj_escape_point, proc { |new_id, _new_map| RTJMP.escape_point(new_id) })
    end
    @ready = true
  rescue StandardError => e
    puts "[mp] install: #{e.message}" if $__debug
  end

  def self.cave_map?(id)
    md = GameData::MapMetadata.try_get(id)
    return false if md.nil? || md.outdoor_map
    md.battle_environment == :Cave || md.battle_background.to_s =~ /cave/i || md.name.to_s =~ /cave/i
  rescue StandardError
    false
  end

  def self.outdoor_map?(id)
    !!GameData::MapMetadata.try_get(id)&.outdoor_map
  rescue StandardError
    false
  end

  def self.escape_point(new_id)
    return unless $game_map && $PokemonGlobal
    if outdoor_map?(new_id)
      pbEraseEscapePoint
    elsif cave_map?(new_id) && outdoor_map?($game_map.map_id)
      pbSetEscapePoint
    end
  rescue StandardError => e
    puts "[mp] escape point: #{e.message}" if $__debug
  end

  # Bonus time: double prize money (Happy Hour) and more EXP (like the Exp. Charm). Hooked on the
  # first frame, after the game's plugins have loaded, with aliases (like the plugins do).
  def self.install_late
    @late_done = true
    Game_Player.prepend(RTJMPFxPlayer) if defined?(Game_Player) && !(Game_Player < RTJMPFxPlayer)
    Input.singleton_class.prepend(RTJMPRush) unless Input.singleton_class < RTJMPRush
    Scene_Map.prepend(RTJMPRushMap) if defined?(Scene_Map) && !(Scene_Map < RTJMPRushMap)
    # no Pokémon following the player in the class games (checked before the plugin's own rules)
    if defined?(EventHandlers) && defined?(FollowingPkmn)
      ev = (EventHandlers.class_variable_get(:@@events)[:following_pkmn_appear] rescue nil)
      cbs = ev&.instance_variable_get(:@callbacks)
      if cbs.is_a?(Hash) && !cbs.key?(:rtj_class_games)
        mine = { rtj_class_games: proc { |_pk| RTJMP.class_room? ? false : nil } }
        cbs.replace(mine.merge(cbs))
      end
    end
    Battle.prepend(RTJShayminCatch) if defined?(Battle) && Battle.method_defined?(:pbCaptureCalc) && !(Battle < RTJShayminCatch)
    # the balls Britain retired (Dec 7): no free Premier Ball for buying 10 (tools/rmxp/kept_balls.rb)
    PokemonMartAdapter.prepend(RTJNoPremierItem) if defined?(PokemonMartAdapter) && !(PokemonMartAdapter < RTJNoPremierItem)
    PokemonMartScreen.prepend(RTJNoPremierMsg) if defined?(PokemonMartScreen) && !(PokemonMartScreen < RTJNoPremierMsg)
    # ...and whatever else asks the plugin (a step, the toggle, a map change): never on a class map
    FollowingPkmn.singleton_class.prepend(RTJMPNoFollow) if defined?(FollowingPkmn) && !(FollowingPkmn.singleton_class < RTJMPNoFollow)
    # no Surf in the class game rooms: Enter at the water is for fishing (Fishers' ponds and lake)
    if defined?(pbSurf) && !defined?(rtj_pbSurf)
      Object.class_eval do
        alias_method :rtj_pbSurf, :pbSurf
        def pbSurf(*a)
          return false if RTJMP.class_room?
          rtj_pbSurf(*a)
        end
      end
    end
    # no bike or other key items (the Ready menu) in the class game rooms
    if defined?(pbUseKeyItem) && !defined?(rtj_pbUseKeyItem)
      Object.class_eval do
        alias_method :rtj_pbUseKeyItem, :pbUseKeyItem
        def pbUseKeyItem(*a)
          return RTJMP.egypt_throw if RTJMP.egypt_can_throw?
          return if RTJMP.class_lobby?
          rtj_pbUseKeyItem(*a)
        end
      end
    end
    if defined?(MenuHandlers) && !(MenuHandlers.singleton_class < RTJMPMenu)
      MenuHandlers.singleton_class.prepend(RTJMPMenu)
      MenuHandlers.add(:pause_menu, :rtj_characters, {
        "name"      => _INTL("Characters"),
        "order"     => 5,
        "condition" => proc { next RTJMP.class_lobby? && !RTJMP.fish_here? },
        "effect"    => proc { |menu|
          pbPlayDecisionSE
          RTJMP.open_locker
          menu.pbRefresh rescue nil
          next false
        }
      })
    end
    if defined?(Battle) && Battle.method_defined?(:pbGainMoney) && !Battle.method_defined?(:__rtj_pbGainMoney)
      Battle.class_eval do
        alias_method :__rtj_pbGainMoney, :pbGainMoney
        def pbGainMoney
          (@field.effects[PBEffects::HappyHour] = true) if RTJMP.bonus? rescue nil
          __rtj_pbGainMoney
        end
      end
    end
    if defined?(PokemonBag) && PokemonBag.method_defined?(:has?) && !PokemonBag.method_defined?(:__rtj_has?)
      PokemonBag.class_eval do
        alias_method :__rtj_has?, :has?
        def has?(item, qty = 1)
          return true if item == :EXPCHARM && qty <= 1 && RTJMP.bonus?
          __rtj_has?(item, qty)
        end
      end
    end
    # New game while the class waits in the Game Corner: start there; the intro plays when released
    if defined?(Game) && Game.respond_to?(:start_new) && !Game.respond_to?(:__rtj_start_new)
      class << Game
        alias_method :__rtj_start_new, :start_new
        def start_new
          return __rtj_start_new unless RTJMP.hold_new_game?
          intro = RTJMP::INTRO_START.call
          sys = $data_system
          sys.start_map_id, sys.start_x, sys.start_y = RTJMP::GC_MAP, RTJMP::GC_SPOT[0], RTJMP::GC_SPOT[1]
          begin
            __rtj_start_new
          ensure
            sys.start_map_id, sys.start_x, sys.start_y = intro[0], intro[1], intro[2]
          end
          $__class_hold = false
          pbChangePlayer(1) if $player.character_ID < 1
          $player.name = "New player" if $player.name.to_s.empty? || $player.name == "Unnamed"
          RTJMP.gc_return = intro
          RTJMP.queue_note
          $game_player.turn_up
        end
      end
    end
  rescue StandardError => e
    puts "[mp] install_late: #{e.message}" if $__debug
  end
end

# Four Corners power-ups on the player (RTJMP.start_fx): frozen can't walk, slowed walks at half speed
# in the class games the pause menu only has Characters and Options (no Pokémon, bag, saving...)
module RTJMPMenu
  def each_available(menu, *args, &blk)
    return super unless menu == :pause_menu && RTJMP.class_lobby?
    super(menu, *args) { |option, hash, name| blk.call(option, hash, name) if [:rtj_characters, :options].include?(option) }
  end
end

# Shaymin at The Deep is easier to catch than usual (3x; its own catch rate is legendary-hard)
module RTJShayminCatch
  def pbCaptureCalc(pkmn, battler, catch_rate, ball)
    catch_rate *= 3 if pkmn.species == :SHAYMIN && $game_map && $game_map.map_id == RTJMP::SHAYMIN_MAP
    super(pkmn, battler, catch_rate, ball)
  end
end

# The retired balls (Britain, Dec 7): kept are Poké, Great, Ultra, Master, Net, Lure and Lamp (Dusk).
module RTJNoPremierItem
  def addItem(item)
    return false if item.to_s == "PREMIERBALL"
    super
  end
end
module RTJNoPremierMsg
  def pbDisplayPaused(msg, &block)
    return if msg.to_s.include?("on the house")   # (the Premier Ball bonus line)
    super
  end
end
module RTJBalls
  # any retired ball in a bag becomes a kept one (old saves, gifts from before)
  SWAP = { SAFARIBALL: :POKEBALL, SPORTBALL: :POKEBALL, PREMIERBALL: :POKEBALL, LUXURYBALL: :POKEBALL,
           HEALBALL: :POKEBALL, CHERISHBALL: :POKEBALL, LEVELBALL: :POKEBALL, MOONBALL: :POKEBALL,
           FRIENDBALL: :POKEBALL, LOVEBALL: :POKEBALL, HEAVYBALL: :POKEBALL, FASTBALL: :POKEBALL,
           DREAMBALL: :POKEBALL, BEASTBALL: :ULTRABALL, DIVEBALL: :NETBALL, NESTBALL: :GREATBALL,
           REPEATBALL: :GREATBALL, TIMERBALL: :GREATBALL, QUICKBALL: :GREATBALL }.freeze
  def self.check
    return unless $bag && @bag_id != $bag.object_id
    @bag_id = $bag.object_id
    SWAP.each do |old, kept|
      next unless GameData::Item.exists?(old)
      n = ($bag.quantity(old) rescue 0).to_i
      next if n <= 0
      $bag.remove(old, n)
      $bag.add(kept, n)
    end
  rescue StandardError
    nil
  end
end

# No Pokémon following on the class maps, whatever the plugin's own rules say
module RTJMPNoFollow
  def refresh_internal
    super
    return unless RTJMP.class_room? && FollowingPkmn.class_variable_get(:@@can_refresh)
    FollowingPkmn.class_variable_set(:@@can_refresh, false)
    $PokemonGlobal.call_refresh[1] = true if $PokemonGlobal
  end
end

module RTJMPFxPlayer
  def update
    return super unless RTJMP.watching?
    # (the teacher watching: no walking, no events; the camera is set by RTJMP.watch_update)
  end
  # no running shoes from the real game in the class game rooms (only the wolves market's shoes count)
  def can_run?
    return false if RTJMP.class_lobby?
    super
  end
  # The class character (only in the class games). Essentials remembers which picture it last gave
  # the player and skips giving it again, so when the class character comes off, forget that first
  # (or the class character would stay on outside, and into the save).
  def rtj_skin_check
    s = RTJMP.wolf_skin
    if s.nil? && @rtj_skinned
      @rtj_skinned = false
      @charsetData = nil
    end
    s
  end

  def set_movement_type(type)
    s = rtj_skin_check
    super
    if s
      @character_name = s
      @rtj_skinned = true
    end
  end

  def refresh_charset
    s = rtj_skin_check
    super
    if s
      @character_name = s
      @rtj_skinned = true
    end
  end

  def update_command_new
    return if (RTJMP.fx?("freeze") || RTJMP.wolf_frozen? || RTJMP.egypt_frozen? || RTJMP.sit_frozen? || RTJMP.lobby_frozen? || RTJMP.rod_out?) && !$PokemonGlobal.forced_movement?
    super
  end

  def move_speed=(val)
    val = [val + 1, 5].min if RTJMP.wolf_shoes? && !@move_route_forcing   # running shoes (wolves market)
    val = [val, 2].min if RTJMP.fx?("slow") && !@move_route_forcing
    super(val)
  end
end

# an urgent move (see RTJMP.rush): Back is pressed for the player until menus and messages are closed
module RTJMPRush
  def trigger?(button)
    return true if button == Input::B && RTJMP.forcing_back?
    super
  end
end
# ...and the pause menu can't open again while that's going on
module RTJMPRushMap
  def call_menu
    if RTJMP.urgent? || RTJMP.no_menu?
      $game_temp.menu_calling = false
      return
    end
    super
  end
end
