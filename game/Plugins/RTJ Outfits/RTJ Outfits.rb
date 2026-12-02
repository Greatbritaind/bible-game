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
  # rarity => [word, message text colour, shop colour (text, shadow)]
  RARITY = {
    common:    ["Common", 7, "707070,D8D0C0"],
    uncommon:  ["Uncommon", 3, "208838,B8E0B8"],
    rare:      ["Rare", 1, "2058C8,B8C8F0"],
    epic:      ["Epic", 5, "9028B8,E0C0F0"],
    legendary: ["Legendary", 2, "D07800,F8E0A0"]
  }
  DESCRIPTIONS = {
    1 => "Blue like the Sea of Galilee. Fishermen love it.",
    2 => "Soft wool from the flock. Warm on cold hill nights.",
    3 => "Deep red, like the wine at the wedding in Cana.",
    4 => "Bright as the sun on the desert road.",
    5 => "Striped like tent cloth. Paul made tents for a living!",
    6 => "Purple dye cost more than gold. Lydia sold cloth like this.",
    7 => "A coat of many colors. It can't be bought. It must be earned."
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

  # the outfit the player is saving up for (picked at the Tailor); the quiz parchments show a bar
  def self.goal = ($player.rtj_goal rescue nil)
  def self.goal_info
    n = goal
    return nil unless n && LIST[n] && LIST[n][1] && !owns?(n)
    { "name" => LIST[n][0], "price" => LIST[n][1], "have" => coins }
  end

  # The Tailor (Cana Game Corner)
  def self.tailor
    pbMessage(_INTL("\\rTailor: I sew clothes for travelers.\nEarn coins at the parchments!"))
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

  # the shop screen (picture, price, rarity, description): see RTJTailorShop below
  def self.buy
    RTJTailorShop.new(:shop).main
  end

  # picked an outfit in the shop
  def self.try_buy(n)
    _, cost, = LIST[n]
    if owns?(n)
      pbMessage(_INTL("\\rYou already have that one.\nChange clothes to wear it."))
      return
    end
    if cost.nil?
      pbMessage(_INTL("\\r{1} is {2}.\nIt can't be bought.", fancy(n), rarity(n)))
      pbMessage(_INTL("\\rLegendary clothes are earned.\nMaybe someday it'll be yours!"))
      return
    end
    if coins < cost
      pbMessage(_INTL("\\rThat one is {1} coins.\nYou have {2}.", cost, coins))
      if goal == n
        pbMessage(_INTL("\\rYou're saving for it already.\nKeep answering parchments!"))
      elsif pbConfirmMessage(_INTL("\\rSave up for {1}?", fancy(n)))
        $player.rtj_goal = n
        pbMessage(_INTL("\\rI'll set it aside for you!\nThe parchments show how close you are."))
      end
      return
    end
    return unless pbConfirmMessage(_INTL("\\rBuy {1} ({2})\nfor {3} coins?", fancy(n), rarity(n), cost))
    $player.coins = coins - cost
    $player.rtj_outfits.push(n)
    $player.rtj_goal = nil if goal == n
    pbSEPlay("Mart buy item") rescue nil
    pbMessage(_INTL("\\r{1} is yours!", fancy(n)))
    wear(n) if pbConfirmMessage(_INTL("\\rPut it on now?"))
  end

  # the battle picture of the player in outfit n (the everyday one if it has no art yet)
  def self.picture(n)
    tt = $player.trainer_type.to_s
    return "Graphics/Trainers/#{tt}" if n == 0
    f = "Graphics/Trainers/#{tt}_#{n}"
    pbResolveBitmap(f) ? f : "Graphics/Trainers/#{tt}"
  end

  # the same picture screen, with your own outfits; picking one puts it on
  def self.change
    if LIST.keys.none? { |n| owns?(n) }
      pbMessage(_INTL("\\rYou only have your everyday clothes.\nBuy an outfit first!"))
      return
    end
    picked = RTJTailorShop.new(:wardrobe).main
    return if picked.nil?
    pbFadeOutIn { wear(picked) }
    pbMessage(_INTL("\\rLooking good!"))
  end
end

class Player
  attr_accessor :rtj_goal

  def rtj_outfits
    @rtj_outfits ||= []
  end
end

# The Tailor's screen: outfits on the right, the player wearing the chosen one on the left, rarity,
# price and a short description at the bottom. Legendary outfits you don't own show as a dark shape.
# :shop buys (stays open); :wardrobe lists your own clothes and returns the one picked (or nil).
class RTJTailorShop
  W = 512
  H = 384
  LIST_X = 232
  DESC_H = 136

  def initialize(mode = :shop)
    @mode = mode
  end

  def main
    picked = nil
    @ids = @mode == :wardrobe ? [0] + RTJOutfits::LIST.keys.select { |n| RTJOutfits.owns?(n) } : RTJOutfits::LIST.keys
    @vp = Viewport.new(0, 0, Graphics.width, Graphics.height)
    @vp.z = 99_990
    @bg = Sprite.new(@vp)
    @bg.bitmap = Bitmap.new(Graphics.width, Graphics.height)
    @bg.bitmap.fill_rect(0, 0, Graphics.width, Graphics.height, Color.new(36, 24, 16, 210))
    @frame = Window_AdvancedTextPokemon.newWithSize("", 0, 0, LIST_X, H - DESC_H, @vp)
    @pic = Sprite.new(@vp)
    @pic.z = @frame.z + 5
    @list = Window_CommandPokemon.newWithSize(commands, LIST_X, 0, W - LIST_X, H - DESC_H, @vp)
    @desc = Window_AdvancedTextPokemon.newWithSize("", 0, H - DESC_H, W, DESC_H, @vp)
    @shown = -1
    @list.index = [@ids.index($player.outfit) || 0, 0].max if @mode == :wardrobe
    refresh
    loop do
      Graphics.update
      Input.update
      @list.update
      refresh if @list.index != @shown
      if Input.trigger?(Input::BACK)
        pbPlayCancelSE
        break
      elsif Input.trigger?(Input::USE) && @mode == :wardrobe
        pbPlayDecisionSE
        picked = @ids[@list.index]
        break
      elsif Input.trigger?(Input::USE)
        pbPlayDecisionSE
        n = @ids[@list.index]
        @vp.z = 99_000   # messages on top
        RTJOutfits.try_buy(n)
        @vp.z = 99_990
        @list.commands = commands
        @shown = -1
        refresh
      end
    end
    picked
  ensure
    [@pic, @bg].each { |sp| sp&.bitmap&.dispose rescue nil; sp&.dispose }
    [@frame, @list, @desc].each { |w| w&.dispose }
    @vp&.dispose
  end

  def commands
    @ids.map do |n|
      if @mode == :wardrobe
        nm = RTJOutfits.name(n)
        next n == $player.outfit ? _INTL("{1} (wearing)", nm) : nm
      end
      nm, cost, = RTJOutfits::LIST[n]
      if RTJOutfits.owns?(n) then _INTL("{1} (yours)", nm)
      elsif RTJOutfits.goal == n then _INTL("{1}: {2} (saving)", nm, cost)
      elsif cost.nil? then _INTL("{1}: ???", nm)
      else _INTL("{1}: {2}", nm, cost)
      end
    end
  end

  def refresh
    @shown = @list.index
    n = @ids[@shown]
    if n == 0
      nm, cost, tier = RTJOutfits::EVERYDAY, 0, nil
      @desc.text = "<b>#{nm}</b>\n#{_INTL("The clothes you started your journey in.")}"
    else
      nm, cost, tier = RTJOutfits::LIST[n]
      word, _, col = RTJOutfits::RARITY[tier]
      price = cost ? _INTL("{1} coins", cost) : _INTL("Not for sale")
      price = _INTL("You own this") if RTJOutfits.owns?(n)
      price = _INTL("Wearing it now") if @mode == :wardrobe && n == $player.outfit
      @desc.text = "<c3=#{col}>#{word}</c3>  <b>#{nm}</b>  - #{price}\n#{RTJOutfits::DESCRIPTIONS[n]}"
    end
    @frame.text = @mode == :wardrobe ? _INTL("<ac>Your clothes</ac>") : _INTL("<ac>Coins: {1}</ac>", RTJOutfits.coins)
    @pic.bitmap&.dispose
    @pic.bitmap = (Bitmap.new(RTJOutfits.picture(n)) rescue Bitmap.new(1, 1))
    @pic.color = cost.nil? && !RTJOutfits.owns?(n) ? Color.new(20, 16, 24, 255) : Color.new(0, 0, 0, 0)
    @pic.zoom_x = @pic.zoom_y = 1.5
    @pic.x = (LIST_X - @pic.bitmap.width * 1.5) / 2
    @pic.y = 40 + (H - DESC_H - 40 - @pic.bitmap.height * 1.5) / 2
  end
end
