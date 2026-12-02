#===============================================================================
# Road to Jerusalem: outfits.
# Outfits are recolored player sprites ("trainer_POKEMONTRAINER_Red_1", "boy_run_1", ...); Essentials
# picks them up from $player.outfit. Players buy outfits with Game Corner coins from the Tailor in
# the Cana Game Corner, and change clothes there. The start-screen lobby (web player) can also pick
# one of the outfits you own before the game opens ($__outfit).
#===============================================================================
module RTJOutfits
  # number => [name, coins]
  LIST = {
    1 => ["Fisher's Blue", 150],
    2 => ["Shepherd's Wool", 150],
    3 => ["Vineyard Red", 250],
    4 => ["Desert Gold", 250]
  }
  EVERYDAY = "Everyday clothes"

  def self.owned = ($player.rtj_outfits rescue [])
  def self.owns?(n) = n == 0 || owned.include?(n)
  def self.name(n) = n == 0 ? EVERYDAY : (LIST[n] ? LIST[n][0] : EVERYDAY)

  def self.wear(n)
    return unless owns?(n)
    $player.outfit = n
    $game_player.refresh_charset rescue nil
  end

  def self.coins = ($player.coins rescue 0).to_i

  # The Tailor (Cana Game Corner)
  def self.tailor
    pbMessage(_INTL("\\rTailor: I sew clothes for travelers.\nTrade your coins for something new!"))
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
    choices = left.map { |_, (nm, cost)| _INTL("{1}: {2} coins", nm, cost) } + [_INTL("Never mind")]
    pick = pbMessage(_INTL("\\rWhich one?\nYou have {1} coins.", coins), choices, choices.length)
    return if pick.nil? || pick >= left.length
    n, (nm, cost) = left.to_a[pick]
    if coins < cost
      pbMessage(_INTL("\\rThat one is {1} coins.\nPlay the quiz parchments to earn more.", cost))
      return
    end
    return unless pbConfirmMessage(_INTL("\\rBuy {1}\nfor {2} coins?", nm, cost))
    $player.coins = coins - cost
    $player.rtj_outfits.push(n)
    pbSEPlay("Mart buy item") rescue nil
    pbMessage(_INTL("\\rIt's yours!"))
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

  # the outfit picked in the start-screen lobby, applied once the game is loaded
  def self.apply_lobby_pick
    v = ($__outfit rescue "").to_s
    return if v.empty? || !$player
    $__outfit = ""
    wear(v.to_i) if v =~ /\A\d+\z/
  end
end

class Player
  def rtj_outfits
    @rtj_outfits ||= []
  end
end

EventHandlers.add(:on_frame_update, :rtj_outfit_lobby_pick,
  proc { RTJOutfits.apply_lobby_pick if $__outfit && !$__outfit.to_s.empty? }
)
