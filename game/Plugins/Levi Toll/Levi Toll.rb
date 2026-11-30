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

  # "Pay the toll?" with your money showing. Returns true if the player goes through.
  def self.ask_and_charge
    t = toll
    unless pbConfirmMessage(_INTL("\\GPay the toll?\n{1} coins.", t))
      pbMessage(_INTL("\\bThen you're not going through."))
      return false
    end
    if $player.money >= t
      $player.money -= t
      $game_variables[V_OVERPAID] = $game_variables[V_OVERPAID].to_i + (t - FAIR)
      $game_variables[V_COUNT] = count + 1
      pbSEPlay("Mart buy item") rescue nil
      pbMessage(_INTL("\\G\\bPleasure doing business."))
    else
      pbMessage(_INTL("\\G\\bNo money? I'll add it\nto your mother's account."))
      $game_switches[S_FAMILY] = true
      $game_variables[V_COUNT] = count + 1
    end
    true
  end
end

# The booth stands in the middle of Capernaum's south road. The four gap tiles beside it (two on each
# side) call this. Leaving (walking south) or coming in (walking north), the player is walked to the
# booth window ("Hey!"), Levi asks for the toll with your money showing. Pay and you go on through;
# say no and you're walked back to the side you came from.
module LeviToll
  BOOTH_X = 28      # the booth window (Levi) is at (28,35); the player stands below it at (28,36)
  FRONT_Y = 36

  def self.wait_walk
    loop do
      Graphics.update
      Input.update
      pbUpdateSceneMap
      break unless $game_player.moving?
    end
  end

  def self.walk(dir, n = 1)
    n.times do
      $game_player.through = true
      case dir
      when 2 then $game_player.move_down
      when 4 then $game_player.move_left
      when 6 then $game_player.move_right
      when 8 then $game_player.move_up
      end
      wait_walk
      $game_player.through = false
    end
  end

  def self.busy? = (@busy_until || 0) > Graphics.frame_count
end

def pbLeviToll
  return if $game_switches[LeviToll::S_CALLED]
  return if LeviToll.busy?
  return unless LeviToll.carrying_goods?
  leaving = $game_player.direction == 2
  gap_x = $game_player.x
  LeviToll.instance_variable_set(:@busy_until, Graphics.frame_count + 100_000)
  # Levi spots you
  levi = $game_map.events.values.find { |e| e.name.to_s.start_with?("Levi (booth window)") }
  pbExclaim(levi) if levi
  pbWait(0.3)
  pbMessage(_INTL("\\bLevi: Hey!"))
  pbExclaim($game_player, 4)          # a question mark over you
  pbWait(0.2)
  # down off the gap, then along the road to the window
  LeviToll.walk(2)
  dx = LeviToll::BOOTH_X - gap_x
  LeviToll.walk(dx > 0 ? 6 : 4, dx.abs)
  $game_player.turn_up
  LeviToll.say_toll
  passed = LeviToll.ask_and_charge
  back = -> { LeviToll.walk(dx > 0 ? 4 : 6, dx.abs) }   # along the road to the gap you came by
  if leaving && passed
    LeviToll.walk(2)                      # paid: on your way south
  elsif leaving
    back.(); LeviToll.walk(8, 2)          # wouldn't pay: back up into town
  elsif passed
    back.(); LeviToll.walk(8, 2)          # paid: up into town
  else
    back.(); LeviToll.walk(2)             # wouldn't pay: stay south of the booth
  end
  LeviToll.instance_variable_set(:@busy_until, Graphics.frame_count + 20)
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
