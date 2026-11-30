#===============================================================================
# Levi's toll booth (Capernaum, south road) and Levi's dinner.
# Mark 2:13-17, Luke 5:27-32, Luke 3:12-13, Matthew 9:9.
#
# Events call:
#   pbLeviToll      the invisible tiles across the south road (Player Touch)
#   pbLeviTalk      Levi at the booth (Action Button)
#   pbLeviLedger    the empty booth after Levi leaves (Action Button)
#   pbLeviServant   the servant by the empty booth
#   pbLeviDinner    Levi at his house, the night of the dinner
#   pbLeviCalled    turn this on when the player leaves the Capernaum Seal House after
#                   Nahum's strongbox talk (same moment as switch 65 "Strongbox quest")
#===============================================================================
module LeviToll
  V_COUNT    = 35   # "Toll count": tolls charged so far
  V_OVERPAID = 36   # "Toll overpaid": paid above the fair 10, for the refund
  V_DINNER   = 37   # "Quest: Levi's Dinner": 1 started, 2 done
  S_CALLED   = 73   # "Levi called"
  S_FAMILY   = 74   # "Toll on family account"
  FAIR = 10

  def self.count = $game_variables[V_COUNT].to_i
  def self.toll = [FAIR * (count + 1), 50].min

  # Only travelers with goods pay: from the moment the player has Ezra's parcel (and ever after).
  def self.carrying_goods? = $bag.has?(:PARCEL) || $player.has_pokedex

  # Levi's line for the next toll
  def self.say_toll
    t = toll
    case count
    when 0
      pbMessage(_INTL("\\bLevi: Hold it. Goods passing through?\nThat's Herod's toll."))
      pbMessage(_INTL("\\b{1} coins. Don't look at me like that.\nEveryone does.", t))
    when 1
      pbMessage(_INTL("\\bLevi: The toll went up.\nHerod needs a new palace."))
      pbMessage(_INTL("\\b{1} coins.", t))
    when 2
      pbMessage(_INTL("\\bLevi: You again? Toll's {1} now.\nBusiness is slow.", t))
    else
      pbMessage(_INTL("\\bLevi: Everyone's off chasing that teacher.\nSomebody has to pay."))
      pbMessage(_INTL("\\b{1} coins.", t))
    end
  end

  def self.charge
    t = toll
    if $player.money >= t
      $player.money -= t
      $game_variables[V_OVERPAID] = $game_variables[V_OVERPAID].to_i + (t - FAIR)
      $game_variables[V_COUNT] = count + 1
      pbSEPlay("Mart buy item") rescue nil
      pbMessage(_INTL("\\bPleasure doing business."))
    else
      pbMessage(_INTL("\\bNo money? I'll add it\nto your mother's account."))
      $game_switches[S_FAMILY] = true
      $game_variables[V_COUNT] = count + 1
    end
  end
end

# The tiles across the south road: charge travelers heading out of town (walking south).
def pbLeviToll
  return if $game_switches[LeviToll::S_CALLED]
  return unless $game_player.direction == 2
  return unless LeviToll.carrying_goods?
  LeviToll.say_toll
  LeviToll.charge
  # The player keeps walking: never blocked.
end

# Talking to Levi at the booth: the same lines, nothing charged.
def pbLeviTalk
  LeviToll.say_toll
end

def pbLeviLedger
  pbMessage(_INTL("The ledger is still open.\nThe ink is still wet."))
end

def pbLeviServant
  pbMessage(_INTL("\\bServant: Levi's throwing a dinner tonight.\nEveryone's invited."))
  pbMessage(_INTL("\\bEven people nobody else invites.\nCome by his house!"))
  pbQuestStart(:LEVI_DINNER) if $game_variables[LeviToll::V_DINNER].to_i < 1
end

# Levi at his house. Returns true when the dinner talk is done (the event then sets Self Switch A).
def pbLeviDinner
  if $game_variables[LeviToll::V_COUNT].to_i > 0
    back = $game_variables[LeviToll::V_OVERPAID].to_i
    pbMessage(_INTL("\\bLevi: The fair toll was {1} coins.\nI charged you more.", LeviToll::FAIR))
    pbMessage(_INTL("\\bHere's the rest.\nI'm done with that ledger."))
    if back > 0
      $player.money += back
      pbSEPlay("Mart buy item") rescue nil
      pbMessage(_INTL("Levi gave you ${1}.", back.to_s_formatted))
      $game_variables[LeviToll::V_OVERPAID] = 0
    end
    if $game_switches[LeviToll::S_FAMILY]
      pbMessage(_INTL("\\bAnd this. Your family's page\nfrom my ledger."))
      pbMessage(_INTL("Levi tears it out\nand hands it to you."))
    end
  else
    pbMessage(_INTL("\\bLevi: You never paid my toll.\nGood. I'm done with that ledger."))
  end
  pbQuestComplete(:LEVI_DINNER)
  true
end

def pbLeviCalled
  $game_switches[LeviToll::S_CALLED] = true
  $game_map.need_refresh = true
end
