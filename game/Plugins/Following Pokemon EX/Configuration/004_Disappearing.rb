#-------------------------------------------------------------------------------
# These are used to define whether the follower should appear or disappear when
# refreshing it. "next true" will let it stay and "next false" will make it
# disappear
#-------------------------------------------------------------------------------
EventHandlers.add(:following_pkmn_appear, :vehicles, proc { |_pkmn|
  # Don't follow if on bicyle
  next false if $PokemonGlobal.bicycle
  # Don't follow if on Pokeride
  next false if $PokemonGlobal.respond_to?(:mount) && $PokemonGlobal.mount
})
#-------------------------------------------------------------------------------
EventHandlers.add(:following_pkmn_appear, :map_flag_keep, proc { |pkmn|
  metadata = $game_map.metadata
  # Always follow if map has the approriate flag to hide
  next true if metadata && metadata.has_flag?("ShowFollowingPkmn")
})
#-------------------------------------------------------------------------------
EventHandlers.add(:following_pkmn_appear, :height, proc { |pkmn|
  metadata = $game_map.metadata
  if metadata && metadata.outdoor_map != true && $PokemonEncounters
    # Don't follow if the Pokemon's height is greater than 3 meters and there are no encounters ie a building or something
    height =  GameData::Species.get_species_form(pkmn.species, pkmn.form).height
    next false if (height / 10.0) > 3.0 && !$PokemonEncounters.encounter_possible_here?
  end
})
#-------------------------------------------------------------------------------
EventHandlers.add(:following_pkmn_appear, :map_flag_remove, proc { |pkmn|
  metadata = $game_map.metadata
  # Don't follow if map has the approriate flag to show
  next true if metadata && metadata.has_flag?("HideFollowingPkmn")
})
#-------------------------------------------------------------------------------
EventHandlers.add(:following_pkmn_appear, :surfing, proc { |pkmn|
  # Road to Jerusalem: no Pokémon follows while you're surfing (Britain's call).
  # (No exception for the moment you jump off: that flag can stay set and let it swim along.)
  next false if $PokemonGlobal.surfing || $PokemonGlobal.diving ||
                FollowingPkmn.get_event&.terrain_tag&.can_surf
})
#-------------------------------------------------------------------------------
EventHandlers.add(:following_pkmn_appear, :diving, proc { |pkmn|
  if $PokemonGlobal.diving
    # Don't follow if this is the Pokemon currently being ridden
    next false if pkmn == $PokemonGlobal.current_diving
    # Follow if the Pokemon is water type
    next true if pkmn.hasType?(:WATER)
    # Don't Follow
    next false
  end
})
#-------------------------------------------------------------------------------
#-------------------------------------------------------------------------------
# Road to Jerusalem: if a follower is still showing once you're on the water,
# hide it on your next step.
#-------------------------------------------------------------------------------
EventHandlers.add(:on_step_taken, :rtj_no_surf_follower, proc { |event|
  next if event != $game_player || !$PokemonGlobal.surfing
  next if !FollowingPkmn.can_check? || !FollowingPkmn.active?
  FollowingPkmn.refresh(false)
})
