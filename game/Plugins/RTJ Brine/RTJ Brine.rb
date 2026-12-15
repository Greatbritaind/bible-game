#===============================================================================
# Brine: the slick floor of the poison gym (fish juice and brine in a salting
# house). It works like ice: step on it and you slide until something stops
# you. Unlike ice, battles started on it use the normal background, not snow.
# The "Brine" autotile in the Gyms tileset has this terrain tag (20).
#===============================================================================
GameData::TerrainTag.register({
  :id               => :Brine,
  :id_number        => 20,
  :ice              => true,
  :must_walk_or_run => true
})

#===============================================================================
# Trainers only spot you where a slide ends, never while you slide past. The
# game already skips its sight check mid-slide; this also covers a trainer who
# happens to turn and face you while you're sliding.
#===============================================================================
class Game_Event
  alias __brine__pbCheckEventTriggerAfterTurning pbCheckEventTriggerAfterTurning unless method_defined?(:__brine__pbCheckEventTriggerAfterTurning)
  def pbCheckEventTriggerAfterTurning
    return if $PokemonGlobal&.ice_sliding
    __brine__pbCheckEventTriggerAfterTurning
  end
end
