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
