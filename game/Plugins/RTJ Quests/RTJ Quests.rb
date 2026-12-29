#===============================================================================
# RTJ Quests: a Quests screen in the pause menu (Story / Side Quests tabs) and a
# "Quest started!" banner. Quests are worked out from the game's own switches,
# variables and self switches, so nothing extra is saved and old saves just work.
#
# In events:
#   pbQuestStart(:LOST_SHEEP)      sets the quest's variable to 1, shows "Quest started!"
#   pbQuestStep(:LOST_SHEEP, 2)    sets it to 2, shows "Quest updated"
#   pbQuestComplete(:LOST_SHEEP)   sets it to its last value, shows "Quest complete!"
#   pbQuestBanner("Quest updated", "The Lost Sheep")   just the banner
#
# The web player's "What to do" panel reads the same list (RTJQuests::LIST).
# Step text (:text) is the panel's longer wording; :short is what the Quests screen shows.
#===============================================================================
module RTJQuests
  def self.visited?(map_id)
    v = $PokemonGlobal.visitedMaps
    !!(v && v[map_id])
  end

  def self.self_switch?(map_id, event_id, letter = "A")
    $game_self_switches[[map_id, event_id, letter]] ? true : false
  end

  def self.var(id) = $game_variables[id].to_i

  # Beat Ezer and Tova, or already made it to Cana (older saves)
  def self.past_zealots? = self_switch?(84, 9) || visited?(86)

  CHORAZIN = 48
  CAPERNAUM = 42
  CANA = 86
  NAZARETH = 112
  NAIN = 126
  ARBEL_FOREST = 84
  EZER = 9        # Arbel Forest event that battles Ezer and Tova; self switch A is on after
  BARUCH = [112, 15]
  DEX = 0
  # Side quest progress variables (0 = not started)
  V_SHEEP  = 31   # 1 asked, 2 found the Wooloo, 3 done
  V_COIN   = 32   # 1 asked, 2 found the coin, 3 done
  V_GRAPES = 33   # 1 asked, 2 picked all five, 3 done
  V_GRAPE_COUNT = 34

  LIST = [
    # ---------------- Main quests ----------------
    { id: :SCRIBE, title: "A Visit from the Scribe", type: :main, built: true,
      giver: "Mom", where: "Chorazin", steps: [
      { text: "Talk to Mom downstairs in your house.", short: "Talk to Mom downstairs", done: -> { $game_switches[61] } },
      { text: "Meet Ezra upstairs in the Chorazin synagogue.", short: "Meet Ezra upstairs", done: -> { pbGet(7).to_i != 0 } },
    ] },
    { id: :PARCEL, title: "The Old Scribe's Parcel", type: :main, built: true,
      giver: "Ezra", where: "Capernaum", steps: [
      { text: "Go down Route 1 to Capernaum.", short: "Go to Capernaum", done: -> { visited?(CAPERNAUM) } },
      { text: "Find the man in Capernaum who has Ezra's parcel.", short: "Get Ezra's parcel", done: -> { $bag.has?(:PARCEL) } },
      { text: "Bring the parcel to Ezra in the Chorazin synagogue.", short: "Bring it to Ezra", done: -> { $player.has_pokedex } },
    ] },
    { id: :MAP, title: "A Map from Next Door", type: :main, built: true,
      giver: "Ezra", where: "Chorazin", steps: [
      { text: "Visit {rival}'s mom at her house in Chorazin.", short: "Visit {rival}'s mom", done: -> { $bag.has?(:TOWNMAP) } },
    ] },
    { id: :ROAD_CANA, title: "The Road to Cana", type: :main, built: true,
      giver: "Ezra", where: "Route 2", steps: [
      { text: "Take Route 2 from Capernaum toward Cana.", short: "Take Route 2", done: -> { visited?(ARBEL_FOREST) } },
      { text: "Get past the Zealots at Arbel Forest's west gate.", short: "Get past the Zealots", done: -> { self_switch?(ARBEL_FOREST, EZER) } },
      { text: "Go west into Cana.", short: "Go west into Cana", done: -> { visited?(CANA) } },
    ] },
    { id: :WEDDING, title: "The Wedding at Cana", type: :main, built: true,
      giver: "The servants", where: "Cana",
      verse: ["\"You have saved the best", "wine until now.\"", "John 2:10"], steps: [
      { text: "Find the wine room at the wedding in Cana.", short: "Find the wine room", done: -> { pbGet(28).to_i >= 1 } },
      { text: "Fill the empty jug with water at a well in Cana.", short: "Fill the jug at a well", done: -> { pbGet(28).to_i >= 2 } },
      { text: "Pour the water into the stone jars in the wine room.", short: "Fill the stone jars", done: -> { pbGet(28).to_i >= 4 } },
      { text: "Take the cup to the Master of the Feast.", short: "Take the cup in", done: -> { pbGet(28).to_i >= 5 } },
    ] },
    { id: :CANA_SEAL, title: "The Cana Seal", type: :main, built: true,
      giver: "Master Hannah", where: "Cana Seal House", steps: [
      { text: "Earn the Cana Seal from Master Hannah at the Seal House.", short: "Beat Master Hannah", done: -> { $player.badges[0] } },
    ] },
    { id: :NAZARETH, title: "South to Nazareth", type: :main, built: true,
      giver: "Ezra", where: "Nazareth",
      verse: ["\"The stone the builders", "rejected has become", "the cornerstone.\"  Ps. 118:22"], steps: [
      { text: "Go through the Nazareth Caves to reach Nazareth.", short: "Go through the caves", done: -> { visited?(NAZARETH) } },
      { text: "Earn the Nazareth Seal from Master Jotham at the Seal House.", short: "Beat Master Jotham", done: -> { $player.badges[1] } },
    ] },
    { id: :NAIN, title: "The Quiet Town", type: :main, built: true, giver: "", where: "Nain",
      verse: ["\"Young man, I say", "to you, get up!\"", "Luke 7:14"], steps: [
      { text: "Take Route 4 east to Nain.", short: "Take Route 4 to Nain", done: -> { visited?(NAIN) } },
      { text: "Walk through Nain and find out what is happening.", short: "See what's happening", done: -> { var(38) >= 1 } },
      { text: "Clear the stones out of the widow's tomb, up the stairs by the well.", short: "Get the tomb ready", done: -> { var(38) >= 2 } },
      { text: "Tell the old man the tomb is ready.", short: "Tell the old man", done: -> { $game_switches[75] } },
      { text: "Go and see what the shouting is about.", short: "Go see the shouting", done: -> { $game_switches[71] } },
    ] },
    { id: :BACK_CAPERNAUM, title: "Back to Capernaum", type: :main, built: true, giver: "", where: "Capernaum", steps: [
      { text: "Take the Tabor road north to Route 2.", short: "Take the Tabor road", done: -> { $game_switches[78] } },   # 78: the flock moved (Tabor Trail)
      { text: "Head back to Capernaum.", short: "Go back to Capernaum", done: -> { $game_switches[65] } },
      { text: "Try the Seal House in Capernaum. You have two seals now.", short: "Try the Seal House", done: -> { $game_switches[65] } },   # 65: Nahum told you about the strongbox
    ] },
    # started by Master Nahum in the Capernaum Seal House (pbQuestStart(:STRONGBOX))
    { id: :STRONGBOX, title: "The Stolen Strongbox", type: :main, built: true, giver: "Master Nahum", where: "Capernaum",
      started: -> { $game_switches[65] }, steps: [
      { text: "Search Arbel Forest for the stolen strongbox. The thieves ran that way.", short: "Search Arbel Forest", done: -> { $game_switches[81] } },   # 81: strongbox found
      { text: "Bring the strongbox back to Master Nahum in the Capernaum Seal House.", short: "Bring it to Nahum", done: -> { $game_switches[82] } },   # 82: returned
      { text: "Get past Nahum's crews and earn the Capernaum Seal from him.", short: "Beat Master Nahum", done: -> { $player.badges[2] } },
    ] },
    { id: :WATER, title: "Onto the Water", type: :main, built: false, giver: "", where: "Route 5", steps: [
      { text: "Surf is ready. Show the Route 5 soldiers your Capernaum Seal.", short: "Pass Herod's guards", done: -> { false } },
      { text: "Use Surf to go out on the Sea of Galilee.", short: "Surf onto the sea", done: -> { false } },
    ] },

    # ---------------- Goals (Story tab, not part of the main quest order) ----------------
    { id: :SEALS, title: "The Eight Seals", type: :goal, built: true,
      giver: "The Seal Houses", where: "All of Galilee",
      appears: -> { $player.has_pokedex }, steps: [
        ["Cana", 0], ["Nazareth", 1], ["Capernaum", 2], ["Magdala", 3],
        ["Tiberias", 4], ["Gadara", 5], ["Bethsaida", 6], ["Jericho", 7],
      ].map { |town, i|
        { text: "Earn seal #{i + 1} in #{town}.", short: "Seal #{i + 1} \u2014 #{town}", done: -> { $player.badges[i] } }
      } },

    { id: :ZEALOTS, title: "The Zealots", type: :goal, built: true, switch: 72,
      giver: "Ezer and Tova", where: "Galilee",
      appears: -> { $game_switches[72] || RTJQuests.past_zealots? }, steps: [
      { text: "Find out what the Zealots are doing in the Nazareth Caves.", short: "Spy in the caves",
        done: -> { $game_switches[69] },
        note: ["They said, \"No king", "but God!\"  Their fathers", "followed Judas the Galilean."] },
      { text: "See what the Zealots are doing on Mount Tabor.", short: "Watch them on Tabor",
        done: -> { $game_switches[80] },   # 80: the rival ran off north on Tabor Trail
        note: ["Long ago, Deborah", "and Barak gathered", "Israel on Mount Tabor."] },
      { text: "Find out what the Zealots are doing in Arbel Forest.", short: "Look into Arbel",
        done: -> { $game_switches[81] },   # 81: the strongbox found at their hideout
        note: ["The Zealots wanted", "Rome out of Israel.", "They were ready to fight."] },
      { text: "Face Barak, the Zealots' leader.", short: "Face their leader",
        done: -> { false },
        note: ["\"Love your enemies.\"", "", "Luke 6:27"] },
    ] },

    # ---------------- Side quests ----------------
    { id: :LOST_SHEEP, title: "The Lost Sheep", type: :side, built: true, var: V_SHEEP, last: 3,
      giver: "A shepherd in Cana", where: "Route 3",
      verse: ["\"Rejoice with me!", "I found my lost sheep.\"", "Luke 15:6"],
      appears: -> { var(V_SHEEP) >= 1 }, steps: [
      { text: "Talk to the shepherd in Cana.", short: "Talk to the shepherd", done: -> { var(V_SHEEP) >= 1 } },
      { text: "Find the shepherd's lost Wooloo in Route 3's tall grass.", short: "Find the lost Wooloo", done: -> { var(V_SHEEP) >= 2 } },
      { text: "Bring the Wooloo back to the shepherd in Cana.", short: "Bring it back to Cana", done: -> { var(V_SHEEP) >= 3 } },
    ] },
    { id: :LOST_COIN, title: "The Lost Coin", type: :side, built: true, var: V_COIN, last: 3,
      giver: "Rhoda", where: "Her house in Cana",
      verse: ["\"Rejoice with me!", "I found my lost coin.\"", "Luke 15:9"],
      appears: -> { var(V_COIN) >= 1 }, steps: [
      { text: "Talk to Rhoda in her house by the Cana pond.", short: "Talk to Rhoda", done: -> { var(V_COIN) >= 1 } },
      { text: "Search Rhoda's house for her lost silver coin.", short: "Search her house", done: -> { var(V_COIN) >= 2 } },
      { text: "Give Rhoda her coin.", short: "Give Rhoda the coin", done: -> { var(V_COIN) >= 3 } },
    ] },
    { id: :GRAPES, title: "The Grape Harvest", type: :side, built: true, var: V_GRAPES, last: 3,
      giver: "Hannah's apprentice", where: "Cana vineyard",
      verse: ["\"I am the vine;", "you are the branches.\"", "John 15:5"],
      appears: -> { var(V_GRAPES) >= 1 }, steps: [
      { text: "Pick grapes at the vineyard in the middle of Cana.", short: "Talk to the apprentice", done: -> { var(V_GRAPES) >= 1 } },
      { text: "Pick 5 bunches of grapes at the Cana vineyard.", short: -> { "Pick grapes (#{[var(V_GRAPE_COUNT), 5].min}/5)" }, done: -> { var(V_GRAPES) >= 2 } },
      { text: "Bring the grapes to the apprentice by the Seal House.", short: "Tread them together", done: -> { var(V_GRAPES) >= 3 } },
    ] },
    { id: :FILL_SCROLL, title: "Fill Ezra's Scroll", type: :side, built: true,
      giver: "Ezra", where: "All of Galilee",
      verse: ["\"Whatever the man called", "each creature, that was", "its name.\"  Gen. 2:19"],
      appears: -> { $player.has_pokedex }, steps: [10, 40, 80, 153].map { |n|
        label = n == 153 ? "Catch all 153" : "Catch #{n} kinds"
        { text: "#{label} for Ezra's Scroll.", short: -> { "#{label} (#{[RTJQuests.caught, n].min}/#{n})" },
          done: -> { RTJQuests.caught >= n } }
      } },
    { id: :BARUCH, title: "Baruch the Scribe", type: :side, built: true,
      giver: "Baruch", where: "Nazareth",
      appears: -> { RTJQuests.self_switch?(*BARUCH, "B") || RTJQuests.self_switch?(*BARUCH, "A") }, steps: [
      { text: "Show Baruch your scroll in Nazareth.", short: "Meet Baruch", done: -> { RTJQuests.self_switch?(*BARUCH, "B") || RTJQuests.self_switch?(*BARUCH, "A") } },
      { text: "Catch 10 kinds of Pokémon, then see Baruch.", short: -> { "Catch 10 kinds (#{[($player.pokedex.owned_count(DEX) rescue 0), 10].min}/10)" },
        done: -> { RTJQuests.self_switch?(*BARUCH, "A") } },
    ] },
    { id: :WITNESS, title: "The Witness Case", type: :side, built: true,
      giver: "Ezra", where: "Everywhere",
      appears: -> { $game_switches[70] }, steps: [
      { text: "Get Ezra's case for keeping what people give you.", short: "Get Ezra's case", done: -> { $game_switches[70] } },
      # Finishes at the ending scene with Ezra, never by count, so no one gets stuck.
      { text: "Find things people give you. Keep them in Ezra's case.", short: -> { "Collect (#{(pbWitnessCount rescue 0)} so far)" }, done: -> { false } },
    ] },
    { id: :LEVI_DINNER, title: "Levi's Dinner", type: :side, built: true, var: 37, last: 2,
      giver: "Levi's servant", where: "Capernaum",
      verse: ["\"It's not the healthy", "who need a doctor.", "It's the sick.\"  Mark 2:17"],
      appears: -> { $game_switches[73] }, steps: [
      { text: "Go to the dinner at Levi's house in Capernaum.", short: "Go to Levi's dinner", done: -> { RTJQuests.var(37) >= 2 } },
    ] },
    # Route 7 (tools/rmxp/route7_graves.rb): switch 96 started, 97 done; variable 42 graves painted
    { id: :GRAVES, title: "Whitewash the Graves", type: :side, built: true,
      giver: "An old man", where: "Route 7",
      appears: -> { $game_switches[96] }, steps: [
      { text: "Ask the Kiln Master in the Route 7 quarry for lime. Light his kilns first!", short: "Get lime from the Kiln Master",
        done: -> { $bag.has?(:LIMEBUCKET) || RTJQuests.var(42) >= 1 || $game_switches[97] } },
      { text: "Paint the three old graves by the road white.", short: -> { "Paint the graves (#{[RTJQuests.var(42), 3].min}/3)" },
        done: -> { RTJQuests.var(42) >= 3 || $game_switches[97] } },
      { text: "Tell the old man by the graves.", short: "Tell the old man", done: -> { $game_switches[97] } },
    ] },
    { id: :FATHER, title: "A Letter from Father", type: :side, built: false, giver: "", where: "Route 2",
      appears: -> { false }, steps: [
      { text: "Visit the old courier's house on Route 2.", short: "Visit the courier's house", done: -> { false } },
    ] },
  ].freeze

  def self.get(id) = LIST.find { |q| q[:id] == id }

  # Kinds caught that are on Ezra's Scroll (the 153), so older Pokémon from earlier saves don't count.
  def self.caught = ($player.pokedex.owned_count(DEX) rescue 0)

  def self.call(x)
    x.respond_to?(:call) ? x.call : x
  rescue StandardError
    nil
  end

  def self.fill(text)
    rival = (pbGet(12).to_s rescue "")
    rival = "your friend" if rival.empty? || rival == "0"
    text.to_s.gsub("{rival}", rival).gsub("{player}", $player.name.to_s)
  end

  # Index of the first unfinished step (steps.size when finished). A later step being done
  # counts the earlier ones as done too.
  def self.step_index(quest)
    last = quest[:steps].rindex { |st| call(st[:done]) ? true : false }
    last ? last + 1 : 0
  end

  def self.done?(quest)
    return quest[:steps].all? { |st| call(st[:done]) } if quest[:type] == :goal
    step_index(quest) >= quest[:steps].size
  end

  def self.step_done?(quest, i)
    return call(quest[:steps][i][:done]) ? true : false if quest[:type] == :goal
    i < step_index(quest)
  end

  def self.short(step) = fill(call(step[:short]) || step[:text])

  # Story tab: the current main quest first, then finished ones (newest first).
  def self.story
    mains = LIST.select { |q| q[:type] == :main }
    cur = mains.index { |q| !done?(q) }
    finished = cur ? mains[0...cur] : mains
    # The first unfinished one, plus any later one already under way (older saves can skip ahead).
    # (:started lets a quest show as soon as it's handed to you, before its first step is done)
    current = mains.each_with_index.select { |q, i| q[:built] && !done?(q) && (i == cur || step_index(q) > 0 || call(q[:started])) }.map(&:first)
    goals = LIST.select { |q| q[:type] == :goal && q[:built] && call(q[:appears]) }
    current + goals + finished.reverse
  end

  # Side tab: active ones first, then finished ones.
  def self.sides
    shown = LIST.select { |q| q[:type] == :side && q[:built] && call(q[:appears]) }
    shown.reject { |q| done?(q) } + shown.select { |q| done?(q) }
  end

  #-----------------------------------------------------------------------------
  # Banner
  #-----------------------------------------------------------------------------
  class Banner
    SLIDE = 12
    HOLD = 150
    def initialize(head, title)
      @viewport = Viewport.new(0, 0, Graphics.width, Graphics.height)
      @viewport.z = 99_999
      @sprite = Sprite.new(@viewport)
      @sprite.bitmap = RPG::Cache.load_bitmap("Graphics/UI/Quests/", "banner").clone
      @sprite.x = (Graphics.width - @sprite.bitmap.width) / 2
      @sprite.y = -@sprite.bitmap.height
      bmp = @sprite.bitmap
      w = bmp.width
      pbSetSmallFont(bmp)
      pbDrawTextPositions(bmp, [[head, w / 2, 10, :center, Color.new(40, 120, 50), Color.new(213, 192, 148)]])
      pbSetSystemFont(bmp)
      pbDrawTextPositions(bmp, [[title, w / 2, 27, :center, Color.new(43, 33, 24), Color.new(213, 192, 148)]])
      @frame = 0
    end

    def update
      return if disposed?
      @frame += 1
      h = @sprite.bitmap.height
      if @frame <= SLIDE
        @sprite.y = -h + ((h + 10) * @frame / SLIDE)
      elsif @frame > SLIDE + HOLD
        t = @frame - SLIDE - HOLD
        @sprite.y = 10 - ((h + 10) * t / SLIDE)
        dispose if t >= SLIDE
      end
    end

    def disposed? = @sprite.nil? || @sprite.disposed?

    def dispose
      return if disposed?
      @sprite.bitmap&.dispose
      @sprite.dispose
      @viewport.dispose
      @sprite = nil
    end
  end

  @banners = []
  def self.banner(head, title)
    @banners.each(&:dispose)
    @banners = [Banner.new(head, title)]
    pbSEPlay("Mining found all", 80)
    ReadAloud.say("#{head} #{title}.") if defined?(ReadAloud)
  rescue StandardError
    nil
  end

  def self.update_banners
    return if @banners.empty?
    @banners.each(&:update)
    @banners.reject!(&:disposed?)
  end

  #-----------------------------------------------------------------------------
  # Quests screen
  #-----------------------------------------------------------------------------
  class Scene
    INK = Color.new(43, 33, 24)
    SHADOW = Color.new(213, 192, 148)
    SOFT = Color.new(100, 75, 50)
    FADED = Color.new(130, 110, 90)
    ROWS = 5
    ROW_H = 56
    NAME_X = 42    # quest names start just right of the arrow
    NAME_W = 172   # and stop before the list's right edge

    # Shorten to fit, ending in "..."
    def fit(bmp, s, w)
      return s if bmp.text_size(s).width <= w
      s = s[0...-1] while s.length > 1 && bmp.text_size(s + "...").width > w
      s.rstrip + "..."
    end

    # The chosen quest's long name slides left so all of it can be read, then starts over.
    def set_marquee(title, y = 0, color = INK)
      @sprites["marquee"]&.dispose
      @sprites.delete("marquee")
      return if title.nil?
      probe = Bitmap.new(8, 8); pbSetNarrowFont(probe)
      w = probe.text_size(title).width + 8
      probe.dispose
      spr = Sprite.new(@viewport)
      spr.bitmap = Bitmap.new(w, 40)
      pbSetNarrowFont(spr.bitmap)
      pbDrawTextPositions(spr.bitmap, [[title, 0, 0, :left, color, SHADOW]])
      spr.x = NAME_X
      spr.y = y
      spr.z = 10
      spr.src_rect = Rect.new(0, 0, NAME_W, 40)
      @sprites["marquee"] = spr
      @marquee_max = w - 8 - NAME_W
      @marquee_t = 0
    end

    def update_marquee
      spr = @sprites["marquee"]
      return if !spr || spr.disposed?
      @marquee_t += 1
      hold = 45
      travel = @marquee_max * 2   # 1 pixel every 2 frames
      t = @marquee_t
      x = if t < hold then 0
          elsif t < hold + travel then (t - hold) / 2
          elsif t < hold * 2 + travel then @marquee_max
          else
            @marquee_t = 0
            0
          end
      spr.src_rect.x = x
    end

    def main
      @tab = 1   # side quests first: that's what students check most
      @sel = [0, 0]
      @top = [0, 0]
      @viewport = Viewport.new(0, 0, Graphics.width, Graphics.height)
      @viewport.z = 99_999
      @sprites = {}
      @sprites["bg"] = IconSprite.new(0, 0, @viewport)
      @sprites["bg"].setBitmap("Graphics/UI/Quests/bg")
      @sprites["overlay"] = BitmapSprite.new(Graphics.width, Graphics.height, @viewport)
      @lists = [RTJQuests.story, RTJQuests.sides]
      @tab = 0 if @lists[1].empty?
      refresh
      pbFadeInAndShow(@sprites) { update_sprites }
      loop do
        Graphics.update
        Input.update
        update_sprites
        update_marquee
        if Input.trigger?(Input::BACK)
          pbPlayCloseMenuSE
          break
        elsif Input.trigger?(Input::LEFT) || Input.trigger?(Input::RIGHT)
          # left = Story, right = Side Quests; no wrapping around, so you can tell where you are
          want = Input.trigger?(Input::LEFT) ? 0 : 1
          if want != @tab
            @tab = want
            pbPlayCursorSE
            refresh
          end
        elsif Input.repeat?(Input::UP) || Input.repeat?(Input::DOWN)
          list = @lists[@tab]
          next if list.size < 2
          @sel[@tab] = (@sel[@tab] + (Input.repeat?(Input::UP) ? -1 : 1)) % list.size
          @top[@tab] = @sel[@tab] if @sel[@tab] < @top[@tab]
          @top[@tab] = @sel[@tab] - ROWS + 1 if @sel[@tab] >= @top[@tab] + ROWS
          pbPlayCursorSE
          refresh
        end
      end
      pbFadeOutAndHide(@sprites) { update_sprites }
      pbDisposeSpriteHash(@sprites)
      @viewport.dispose
    end

    def update_sprites = pbUpdateSpriteHash(@sprites)

    def text(bmp, s, x, y, color = INK, align = :center)
      pbDrawTextPositions(bmp, [[s, x, y, align, color, SHADOW]])
    end

    def blit(bmp, file, x, y)
      b = RPG::Cache.load_bitmap("Graphics/UI/Quests/", file)
      bmp.blt(x, y, b, b.rect)
    end

    def refresh
      bmp = @sprites["overlay"].bitmap
      bmp.clear
      # tabs
      [["Story", 128], ["Side Quests", 384]].each_with_index do |(label, x), i|
        on = i == @tab
        blit(bmp, on ? "tab_on" : "tab_off", x - 96, 8)
        pbSetSystemFont(bmp)
        text(bmp, label, x, 15, on ? INK : FADED)
      end
      list = @lists[@tab]
      if list.empty?
        pbSetNarrowFont(bmp)
        text(bmp, "No quests yet.", 118, 201, SOFT)
        text(bmp, "Talk to people", 369, 185, SOFT)
        text(bmp, "you meet!", 369, 213, SOFT)
        return
      end
      # list: names start at the left; long ones end in "..." and the chosen one scrolls
      pbSetNarrowFont(bmp)
      set_marquee(nil)
      list[@top[@tab], ROWS].each_with_index do |q, row|
        i = @top[@tab] + row
        y = 64 + (row * ROW_H)
        done = RTJQuests.done?(q)
        color = done ? FADED : INK
        if i == @sel[@tab]
          blit(bmp, "row_sel", 16, y)
          arrow = RPG::Cache.load_bitmap("Graphics/UI/", "sel_arrow")
          bmp.blt(22, y + 10, arrow, arrow.rect)
          if bmp.text_size(q[:title]).width > NAME_W
            set_marquee(q[:title], y + 14, color)
            next
          end
        end
        text(bmp, fit(bmp, q[:title], NAME_W), NAME_X, y + 14, color, :left)
      end
      # little arrows when the list scrolls
      blit(bmp, "more_up", 111, 58) if @top[@tab] > 0
      blit(bmp, "more_down", 111, 363) if @top[@tab] + ROWS < list.size
      draw_detail(bmp, list[@sel[@tab]])
    end

    def draw_detail(bmp, q)
      cx = 369
      pbSetSystemFont(bmp)
      text(bmp, q[:title], cx, 69)
      pbSetSmallFont(bmp)
      text(bmp, "From: #{RTJQuests.fill(q[:giver])}", cx, 107, SOFT) unless q[:giver].to_s.empty?
      text(bmp, "Where: #{q[:where]}", cx, 127, SOFT) unless q[:where].to_s.empty?
      # steps, as one centered block of checkboxes (small rows when there are more than 4)
      cur = RTJQuests.step_index(q)
      steps = q[:steps].map { |st| RTJQuests.short(st) }
      small = steps.size > 4
      small ? pbSetSmallFont(bmp) : pbSetNarrowFont(bmp)
      box = small ? 14 : 18
      row_h = small ? 19 : 36
      widest = steps.map { |s| bmp.text_size(s).width }.max || 0
      bx = cx - ((box + 10 + widest) / 2)
      shown = steps.first(small ? 8 : 4)
      top = small ? 146 : 150 + ((4 - shown.size) * 18)
      shown.each_with_index do |s, i|
        y = top + (i * row_h)
        done = RTJQuests.step_done?(q, i)
        blit(bmp, (small ? "check_s_" : "check_") + (done ? "on" : "off"), bx, y + (small ? 3 : 7))
        text(bmp, s, bx + box + 10, y + (small ? 0 : 6), done ? FADED : INK, :left)
      end
      # verse
      pbSetSmallFont(bmp)
      nxt_i = q[:steps].each_index.find { |i| !RTJQuests.step_done?(q, i) }
      foot = (nxt_i && q[:steps][nxt_i][:note]) || q[:verse] || []
      foot.each_with_index { |line, i| text(bmp, line, cx, 311 + (i * 20), SOFT) }
      nxt = steps.each_index.find { |i| !RTJQuests.step_done?(q, i) }
      say = RTJQuests.done?(q) ? "#{q[:title]}. Complete." : "#{q[:title]}. #{steps[nxt || cur]}."
      ReadAloud.say(say) if defined?(ReadAloud) && say != @last_said
      @last_said = say
    end
  end

  def self.open
    pbFadeOutIn { Scene.new.main }
  end
end

#-------------------------------------------------------------------------------
# Event helpers
#-------------------------------------------------------------------------------
def pbQuestBanner(head, title) = RTJQuests.banner(head, title)

def pbQuestStart(id)
  q = RTJQuests.get(id) or return
  return if q[:switch] && $game_switches[q[:switch]]   # already started: no second banner
  $game_variables[q[:var]] = 1 if q[:var] && $game_variables[q[:var]].to_i < 1
  $game_switches[q[:switch]] = true if q[:switch]
  $game_map.need_refresh = true
  RTJQuests.banner(_INTL("Quest started!"), q[:title])
end

def pbQuestStep(id, value)
  q = RTJQuests.get(id) or return
  $game_variables[q[:var]] = value if q[:var]
  $game_map.need_refresh = true
  RTJQuests.banner(_INTL("Quest updated"), q[:title])
end

def pbQuestComplete(id)
  q = RTJQuests.get(id) or return
  $game_variables[q[:var]] = q[:last] if q[:var] && q[:last]
  $game_map.need_refresh = true
  RTJQuests.banner(_INTL("Quest complete!"), q[:title])
end

def pbQuestVar(id) = (q = RTJQuests.get(id)) && q[:var] ? $game_variables[q[:var]].to_i : 0

# Banner keeps moving on the map and while message boxes are open.
module RTJQuestsMapHook
  def update
    super
    RTJQuests.update_banners
  end

  def miniupdate
    super
    RTJQuests.update_banners
  end
end
Scene_Map.prepend(RTJQuestsMapHook)

MenuHandlers.add(:pause_menu, :quests, {
  "name"      => _INTL("Quests"),
  "order"     => 35,
  "condition" => proc { next $player.has_pokedex || RTJQuests.sides.any? },
  "effect"    => proc { |menu|
    pbPlayDecisionSE
    RTJQuests.open
    menu.pbRefresh
    next false
  }
})
