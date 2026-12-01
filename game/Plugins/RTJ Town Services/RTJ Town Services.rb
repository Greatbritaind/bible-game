#===============================================================================
# Road to Jerusalem: town services.
#
# 1. Whiting out sends you to the synagogue of the last TOWN you walked into,
#    not the last synagogue you stepped inside. Walking into a town sets it.
# 2. The Name Scribe (Route 2 house) renames one of your Pokémon for a fee.
#===============================================================================
module RTJTownRespawn
  # town map => [synagogue map, x, y, direction] (just inside the door, facing up)
  TOWNS = {
    48  => [77, 11, 24, 8],    # Chorazin
    42  => [81, 11, 24, 8],    # Capernaum
    86  => [96, 11, 24, 8],    # Cana
    112 => [121, 11, 24, 8],   # Nazareth
    126 => [130, 11, 24, 8]    # Nain
  }

  def self.set_for(map_id)
    spot = TOWNS[map_id]
    return if !spot || !$PokemonGlobal
    $PokemonGlobal.pokecenterMapId     = spot[0]
    $PokemonGlobal.pokecenterX         = spot[1]
    $PokemonGlobal.pokecenterY         = spot[2]
    $PokemonGlobal.pokecenterDirection = spot[3]
  end
end

EventHandlers.add(:on_enter_map, :rtj_town_respawn,
  proc { |_old_map_id| RTJTownRespawn.set_for($game_map.map_id) if $game_map }
)

module RTJNameScribe
  FEE = 500

  def self.talk
    pbMessage(_INTL("\\bName Scribe: I write names on scrolls.\nSometimes I write NEW names."))
    pbMessage(_INTL("\\bAbram became Abraham.\nSimon became Peter."))
    unless pbConfirmMessage(_INTL("\\G\\bWant a new name for a Pokémon?\nIt costs ${1}.", FEE))
      pbMessage(_INTL("\\bCome back anytime."))
      return
    end
    if $player.money < FEE
      pbMessage(_INTL("\\G\\bYou don't have enough money.\nCome back later."))
      return
    end
    chosen = -1
    pbFadeOutIn do
      scene  = PokemonParty_Scene.new
      screen = PokemonPartyScreen.new(scene, $player.party)
      chosen = screen.pbChooseAblePokemon(proc { |pk| !pk.egg? }, false)
    end
    if chosen < 0
      pbMessage(_INTL("\\bCome back anytime."))
      return
    end
    pkmn = $player.party[chosen]
    if pkmn.foreign?
      pbMessage(_INTL("\\bSomeone else named this one.\nOnly they can change it."))
      return
    end
    old = pkmn.name
    pbMessage(_INTL("\\b{1}? What should\nthe new name be?", old))
    name = pbEnterPokemonName(_INTL("{1}'s new name?", old), 0, Pokemon::MAX_NAME_SIZE, "", pkmn)
    if name.nil? || name.strip.empty? || name == old
      pbMessage(_INTL("\\bKeeping the old name?\nThen there's no charge."))
      return
    end
    $player.money -= FEE
    pbSEPlay("Mart buy item") rescue nil
    pkmn.name = name
    pbMessage(_INTL("\\G\\bThere. It's written down.\nFrom now on, it's {1}!", name))
  end
end

def pbNameScribe
  RTJNameScribe.talk
end
