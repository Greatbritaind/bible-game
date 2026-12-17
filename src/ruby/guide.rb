# "What to do" panel: works out the player's main quest, side quests and a few helpful reminders
# from their game, and sends them to the page every couple of seconds (only when something changed).
#
# QUESTS are in story order. Each quest has steps; a step's `done` is true once the player has done
# it. The panel shows the first main quest that isn't finished, at its first unfinished step.
# A quest with `built: false` isn't in the game yet: when the player reaches it, the panel says
# they've reached the end of the story so far. Turn it on (built: true) once it's made.
# Side quests show only once `appears` is true, until they're finished.
# Text can use {rival} and {player}. Keep it short: 12 words or fewer, 6th-grade reading level.
module RTJGuide
  def self.visited?(map_id)
    v = $PokemonGlobal.visitedMaps
    !!(v && v[map_id])
  end

  def self.self_switch?(map_id, event_id, letter = "A")
    $game_self_switches[[map_id, event_id, letter]] ? true : false
  end

  CHORAZIN = 48
  CAPERNAUM = 42
  CANA = 86
  NAZARETH = 112
  ARBEL_FOREST = 84
  EZER = 9 # Arbel Forest event that battles Ezer and Tova; self switch A is on after

  QUESTS = [
    # ---- Main quests: intro through Cana ----
    { title: "A Visit from the Scribe", type: :main, built: true, steps: [
      { text: "Talk to Mom downstairs in your house.", done: -> { $game_switches[61] } },
      { text: "Meet Ezra upstairs in the Chorazin synagogue.", done: -> { pbGet(7).to_i != 0 } },
    ] },
    { title: "The Old Scribe's Parcel", type: :main, built: true, steps: [
      { text: "Go down Route 1 to Capernaum.", done: -> { visited?(CAPERNAUM) } },
      { text: "Find the man in Capernaum who has Ezra's parcel.", done: -> { $bag.has?(:PARCEL) } },
      { text: "Bring the parcel to Ezra in the Chorazin synagogue.", done: -> { $player.has_pokedex } },
    ] },
    { title: "A Map from Next Door", type: :main, built: true, steps: [
      { text: "Visit {rival}'s mom at her house in Chorazin.", done: -> { $bag.has?(:TOWNMAP) } },
    ] },
    { title: "The Road to Cana", type: :main, built: true, steps: [
      { text: "Take Route 2 from Capernaum toward Cana.", done: -> { visited?(ARBEL_FOREST) } },
      { text: "Get past the Zealots at Arbel Forest's west gate.", done: -> { self_switch?(ARBEL_FOREST, EZER) } },
      { text: "Go west into Cana.", done: -> { visited?(CANA) } },
    ] },
    { title: "The Wedding at Cana", type: :main, built: true, steps: [
      { text: "Find the wine room at the wedding in Cana.", done: -> { pbGet(28).to_i >= 1 } },
      { text: "Fill the empty jug with water at a well in Cana.", done: -> { pbGet(28).to_i >= 2 } },
      { text: "Pour the water into the stone jars in the wine room.", done: -> { pbGet(28).to_i >= 4 } },
      { text: "Take the cup to the Master of the Feast.", done: -> { pbGet(28).to_i >= 5 } },
    ] },
    # ---- Main quests: not built yet ----
    { title: "The Cana Seal", type: :main, built: true, steps: [
      { text: "Earn the Cana Seal from Master Hannah at the Seal House.", done: -> { $player.badges[0] } },
    ] },
    { title: "South to Nazareth", type: :main, built: true, steps: [
      { text: "Go through the Nazareth Caves to reach Nazareth.", done: -> { visited?(NAZARETH) } },
      { text: "Earn the Nazareth Seal from Master Jotham at the Seal House.", done: -> { $player.badges[1] } },
    ] },
    { title: "The Quiet Town", type: :main, built: false, steps: [
      { text: "Take Route 4 east to Nain. The road is through Eli's house.", done: -> { false } },
      { text: "Walk through Nain and see what is happening.", done: -> { false } },
    ] },
    { title: "Back to Capernaum", type: :main, built: false, steps: [
      { text: "Take the Tabor road north, back to Capernaum.", done: -> { false } },
      { text: "Try the Seal House in Capernaum. You have two seals now.", done: -> { false } },
      { text: "Find the stolen strongbox. Try Arbel Forest.", done: -> { $game_switches[66] } },
      { text: "Follow the Zealots into the Arbel cave.", done: -> { visited?(145) } },
      { text: "Find the strongbox deep in the hideout.", done: -> { $game_switches[81] } },
      { text: "Take the strongbox back to Nahum in Capernaum.", done: -> { $player.badges[2] } },
    ] },
    { title: "Onto the Water", type: :main, built: true, steps: [
      { text: "Show your Capernaum Seal to the Roman guards on Route 5.", done: -> { visited?(154) } },  # past them: the Sea of Galilee
      { text: "Surf south from Capernaum Harbor to Magdala.", done: -> { visited?(156) } },
    ] },
    { title: "The Magdala Seal", type: :main, built: true, steps: [
      { text: "Explore Magdala.", done: -> { visited?(156) } },
      { text: "Earn the Magdala Seal from Asa the Salt Master.", done: -> { $player.badges[3] } },
    ] },
    # ---- Side quests (none built yet) ----
    { title: "A Letter from Father", type: :side, built: false,
      appears: -> { false }, # first time on Route 2
      steps: [
        { text: "Visit the old courier's house on Route 2.", done: -> { false } },
      ] },
    { title: "The Farmer's Field", type: :side, built: true,
      appears: -> { $game_switches[87] },  # "Field quest started" (the farmer on Route 6)
      steps: [
        { text: "Find the ground that will grow a crop.", done: -> { self_switch?(155, 1) } },  # farmer gave the Miracle Seed
      ] },
    { title: "Supplies for the Road", type: :side, built: true,
      appears: -> { $game_variables[39] >= 1 },  # Mary's servant in Magdala asked for help (Luke 8:1-3)
      steps: [
        { text: "Get bread, oil and salted fish at the Magdala market.", done: -> { $game_switches[92] && $game_switches[93] && $game_switches[94] } },
        { text: "Bring them back to Mary's servant.", done: -> { $game_variables[39] >= 2 } },
        { text: "Take Mary's Parcel to Joanna in Tiberias.", done: -> { $game_variables[39] >= 3 } },  # Chuza takes it (Tiberias, not built yet)
      ] },
    { title: "Whitewash the Graves", type: :side, built: true,
      appears: -> { $game_switches[96] },  # "Graves quest started" (the old man by the graves on Route 7)
      steps: [
        { text: "Get lime from the Kiln Master in the quarry.", done: -> { $bag.has?(:LIMEBUCKET) || $game_variables[42] >= 3 || $game_switches[97] } },
        { text: "Paint the three graves by the road.", done: -> { $game_variables[42] >= 3 } },
        { text: "Tell the old man.", done: -> { $game_switches[97] } },
      ] },
    { title: "The Witness Case", type: :side, built: true,
      appears: -> { $game_switches[70] },  # "Witness Case started"
      steps: [
        # Finishes at the ending scene with Ezra, never by count, so no one gets stuck.
        { text: "Find things people give you. Keep them in Ezra's case.", done: -> { false } },
      ] },
    # Ezra's scroll milestones. Switch on (built: true) when Ezra has something to give at each one.
    { title: "Write It All Down", type: :side, built: false,
      appears: -> { $player.has_pokedex },
      steps: [
        { text: "Find 10 kinds of Pokémon for Ezra's scroll.", done: -> { $player.pokedex.seen_count(DEX) >= 10 } },
        { text: "Find 25 kinds of Pokémon for Ezra's scroll.", done: -> { $player.pokedex.seen_count(DEX) >= 25 } },
        { text: "Find 50 kinds of Pokémon for Ezra's scroll.", done: -> { $player.pokedex.seen_count(DEX) >= 50 } },
      ] },
  ].freeze

  # The game's Quests plugin owns the list when it's there, so the panel and the in-game
  # Quests screen always agree. The list above is the fallback for older game builds.
  def self.quests = defined?(RTJQuests) ? RTJQuests::LIST : QUESTS

  END_TEXT = "You reached the end of the story so far! Catch Pokémon while more is made."

  # Index of the first unfinished step (steps.size when finished). A later step being done
  # counts the earlier ones as done too, so out-of-order play still shows the right step.
  def self.step_index(quest)
    last = quest[:steps].rindex do |st|
      begin
        st[:done].call ? true : false
      rescue StandardError
        false
      end
    end
    last ? last + 1 : 0
  end

  def self.quest_info(quest)
    i = step_index(quest)
    return nil if i >= quest[:steps].size
    { "title" => quest[:title], "text" => fill(quest[:steps][i][:text]),
      "step" => i + 1, "of" => quest[:steps].size }
  end

  # The main quest to show: the first unfinished one. nil means the end of what's built.
  def self.main_quest
    # A main quest already under way wins (older saves can skip ahead of earlier ones).
    # (or one handed to you already, marked with :started, before its first step is done)
    started = quests.select do |q|
      next false unless q[:type] == :main && q[:built] && step_index(q) < q[:steps].size
      step_index(q) > 0 || (q[:started] && (q[:started].call rescue false))
    end
    return quest_info(started.last) unless started.empty?
    quests.each do |q|
      next unless q[:type] == :main
      info = quest_info(q)
      next unless info
      return q[:built] ? info : nil
    end
    nil
  end

  def self.side_quests
    quests.select { |q| q[:type] == :side && q[:built] }.filter_map do |q|
      shown = begin
        q[:appears].call
      rescue StandardError
        false
      end
      shown ? quest_info(q) : nil
    end
  end

  DEX = 0 # the Judea Pokédex (first regional dex)
  @last = nil
  @tick = 0

  def self.fill(text)
    rival = (pbGet(12).to_s rescue "")
    rival = "your friend" if rival.empty? || rival == "0"
    text.gsub("{rival}", rival).gsub("{player}", $player.name.to_s)
  end

  def self.goal
    q = main_quest
    q ? q["text"] : END_TEXT
  end

  def self.balls
    @balls ||= GameData::Item.keys.select { |k| GameData::Item.get(k).is_poke_ball? }
  end

  def self.reminders
    list = []
    party = $player.party
    hurt = party.count { |p| !p.egg? && (p.fainted? || p.hp < p.totalhp / 2) }
    if hurt > 0
      list << (hurt == 1 ? "1 of your Pokémon is hurt." : "#{hurt} of your Pokémon are hurt.") +
              " Rest at a synagogue to heal."
    end
    list << "Your team is full. New Pokémon you catch go to the cabinet in a synagogue." if $player.party_full?
    if $player.party.length > 0 && balls.none? { |b| $bag.has?(b) }
      list << "You have no Poké Balls. Buy more at a market."
    end
    if defined?(RTJAutoSave) && RTJAutoSave.player_off?
      last = RTJAutoSave.instance_variable_get(:@last_time)
      mins = last ? ((Time.now.to_f - last) / 60).floor : 0
      list << "You haven't saved in #{mins} minutes. Save from the menu." if mins >= 15
    end
    if defined?(RTJTrade)
      RTJTrade.trades.each do |t|
        list << "#{t['name']} is waiting for a friend. Code: #{t['code']}"
      end
    end
    list
  end

  # Map name, without behind-the-scenes maps like INTRO
  def self.place
    name = pbGetMapNameFromId($game_map.map_id).to_s
    name =~ /\A(intro|debug)/i ? "" : name.sub(/\s*\((up|down)\)\z/i, "")
  rescue StandardError
    ""
  end

  def self.info
    return {} unless $player && $game_map && $bag && $game_switches && $player.respond_to?(:party)
    @dex_total ||= (pbAllRegionalSpecies(DEX).length rescue 0)
    dex_total = @dex_total
    {
      "goal" => goal.to_s,
      "quest" => main_quest,
      "sides" => side_quests,
      "reminders" => reminders,
      "badges" => $player.badge_count,
      "seen" => ($player.pokedex.seen_count(DEX) rescue 0),
      "caught" => ($player.pokedex.owned_count(DEX) rescue 0),
      "total" => dex_total,
      "hasDex" => $player.has_pokedex ? true : false,
      "place" => place,
    }
  end

  # Called twice a second from Graphics.update; works every 2 seconds
  def self.tick
    @tick += 1
    return unless @tick % 4 == 0
    data = RTJTrade::JSON_LITE.dump(info)
    return if data == @last
    @last = data
    RGSSRuntime.call(:guide, data)
  rescue StandardError => e
    puts "[guide] #{e.class}: #{e.message}" if $__debug
    nil
  end
end
