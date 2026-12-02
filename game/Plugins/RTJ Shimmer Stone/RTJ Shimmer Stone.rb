#===============================================================================
# Road to Jerusalem: the Shimmer Stone.
# Use it on a Pokémon and it becomes shiny. The only way to get one is the
# Game Corner Trader, for a LOT of coins (4,000) (see GC_PRIZES in multiplayer.rb).
# (Not "Shiny Stone": that's the real evolution stone, which Togetic still needs.)
#===============================================================================
module RTJShimmerStone
  ID = :SHIMMERSTONE

  def self.register
    return if GameData::Item.exists?(ID)
    GameData::Item.register({
      id: ID,
      real_name: "Shimmer Stone",
      real_name_plural: "Shimmer Stones",
      pocket: 1,
      price: 0,
      sell_price: 0,
      field_use: 1,    # used on a Pokémon
      consumable: true,
      real_description: "A rare stone that sparkles. Give it to a Pokémon to make it shiny!"
    })
  end
end

# Items load from Data/items.dat when the game starts; add the stone right after.
module GameData
  class Item
    class << self
      unless method_defined?(:__rtj_shimmer_load)
        alias_method :__rtj_shimmer_load, :load
        def load
          __rtj_shimmer_load
          RTJShimmerStone.register
        end
      end
    end
  end
end

ItemHandlers::UseOnPokemon.add(:SHIMMERSTONE, proc { |item, qty, pkmn, scene|
  if pkmn.egg?
    scene.pbDisplay(_INTL("It won't work on an Egg."))
    next false
  end
  if pkmn.shiny?
    scene.pbDisplay(_INTL("{1} is already shiny!", pkmn.name))
    next false
  end
  pkmn.shiny = true
  pbSEPlay("Anim/Shiny sparkle") rescue nil
  scene.pbRefresh
  scene.pbDisplay(_INTL("{1} is sparkling!\nIt's shiny now!", pkmn.name))
  next true
})
