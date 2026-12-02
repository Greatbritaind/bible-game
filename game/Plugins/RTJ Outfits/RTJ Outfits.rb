#===============================================================================
# Road to Jerusalem: outfits.
# Outfits are recolored player sprites ("trainer_POKEMONTRAINER_Red_1", "boy_run_1", ...); Essentials
# picks them up from $player.outfit. Players buy outfits with Game Corner coins from the Tailor in
# the Cana Game Corner, and change clothes there (class waits there before the teacher releases it).
#===============================================================================
module RTJOutfits
  # number => [name, coins, rarity]. Legendary outfits are never sold: they're earned (nil price).
  LIST = {
    1 => ["Fisher's Blue", 150, :common],
    2 => ["Shepherd's Wool", 150, :common],
    3 => ["Vineyard Red", 300, :uncommon],
    4 => ["Desert Gold", 300, :uncommon],
    5 => ["Tentmaker's Stripes", 600, :rare],
    6 => ["Royal Purple", 1200, :epic],
    7 => ["Joseph's Coat", nil, :legendary]   # how to earn it: not decided yet (no sprites yet either)
  }
  # rarity => [word, message text colour]
  RARITY = {
    common:    ["Common", 7],
    uncommon:  ["Uncommon", 3],
    rare:      ["Rare", 1],
    epic:      ["Epic", 5],
    legendary: ["Legendary", 2]
  }
  EVERYDAY = "Everyday clothes"

  def self.owned = ($player.rtj_outfits rescue [])
  def self.owns?(n) = n == 0 || owned.include?(n)
  def self.name(n) = n == 0 ? EVERYDAY : (LIST[n] ? LIST[n][0] : EVERYDAY)
  def self.rarity(n) = RARITY[LIST[n][2]][0]
  # the outfit's name in its rarity colour, for the Tailor's lines (back to her red after)
  def self.fancy(n) = "\\c[#{RARITY[LIST[n][2]][1]}]#{LIST[n][0]}\\r"

  def self.wear(n)
    return unless owns?(n)
    $player.outfit = n
    $game_player.refresh_charset rescue nil
  end

  def self.coins = ($player.coins rescue 0).to_i

  # The Tailor (Cana Game Corner)
  def self.tailor
    pbMessage(_INTL("\\rTailor: I sew clothes for travelers.\nTrade coins for new clothes!"))
    loop do
      choices = [_INTL("Buy clothes"), _INTL("Change clothes"), _INTL("No thanks")]
      pick = pbMessage(_INTL("\\rWhat would you like?\nYou have {1} coins.", coins), choices, choices.length)
      case pick
      when 0 then buy
      when 1 then change
      else break
      end
    end
    pbMessage(_INTL("\\rCome back anytime!"))
  end

  def self.buy
    left = LIST.reject { |n, _| owns?(n) }
    if left.empty?
      pbMessage(_INTL("\\rYou have every outfit I make!"))
      return
    end
    choices = left.map do |n, (nm, cost, _)|
      cost ? _INTL("{1} ({2}): {3} coins", nm, rarity(n), cost) : _INTL("{1} ({2})", nm, rarity(n))
    end + [_INTL("Never mind")]
    pick = pbMessage(_INTL("\\rWhich one?\nYou have {1} coins.", coins), choices, choices.length)
    return if pick.nil? || pick >= left.length
    n, (_, cost, _) = left.to_a[pick]
    if cost.nil?
      pbMessage(_INTL("\\r{1} is {2}.\nIt can't be bought.", fancy(n), rarity(n)))
      pbMessage(_INTL("\\rLegendary clothes are earned.\nMaybe someday it'll be yours!"))
      return
    end
    if coins < cost
      pbMessage(_INTL("\\rThat one is {1} coins.\nPlay the quiz parchments to earn more.", cost))
      return
    end
    return unless pbConfirmMessage(_INTL("\\rBuy {1} ({2})\nfor {3} coins?", fancy(n), rarity(n), cost))
    $player.coins = coins - cost
    $player.rtj_outfits.push(n)
    pbSEPlay("Mart buy item") rescue nil
    pbMessage(_INTL("\\r{1} is yours!", fancy(n)))
    wear(n) if pbConfirmMessage(_INTL("\\rPut it on now?"))
  end

  def self.change
    mine = [0] + LIST.keys.select { |n| owns?(n) }
    if mine.length == 1
      pbMessage(_INTL("\\rYou only have your everyday clothes.\nBuy an outfit first!"))
      return
    end
    choices = mine.map { |n| (n == $player.outfit ? "• " : "") + name(n) } + [_INTL("Never mind")]
    pick = pbMessage(_INTL("\\rWhat do you want to wear?"), choices, choices.length)
    return if pick.nil? || pick >= mine.length
    pbFadeOutIn { wear(mine[pick]) }
    pbMessage(_INTL("\\rLooking good!"))
  end
end

class Player
  def rtj_outfits
    @rtj_outfits ||= []
  end
end
