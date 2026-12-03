#===============================================================================
# RTJ Trainer Look
# 1) Trainers who look back and forth between two directions, now and then, at
#    random. Put this in a trainer's custom move route as a Script command,
#    followed by a short Wait:   rtj_glance(4, 2)    (4 = left, 2 = down,
#    6 = right, 8 = up). Each time it runs there's a 1 in 3 chance they turn
#    to the other direction. Turning toward the player starts the battle, the
#    same as any trainer turning.
# 2) Trainers on boats: put [boat] in the event's name, e.g. "Trainer(4) Dan [boat]".
#    They can see the player across water (they still can't see through walls
#    or other solid tiles), and they stay in the boat instead of walking over.
#===============================================================================
class Game_Character
  def rtj_glance(a, b)
    return if @direction_fix
    if @direction != a && @direction != b
      turn_generic(a)
    elsif rand(3) == 0
      turn_generic(@direction == a ? b : a)
    end
  end
end

# a tile a boat trainer can look across: water, or anything they could walk on
def rtj_see_across?(event, x, y)
  return true if event.passable?(x, y, event.direction)
  tag = $game_map.terrain_tag(x, y)
  return true if tag&.can_surf
  # a docks room's water floor has no surf tag: any tile over the same floor the
  # boat sits on counts as water (open water, or the rest of the boat)
  return false if !$game_map.valid?(x, y)
  return $game_map.data[x, y, 0] == $game_map.data[event.x, event.y, 0]
end

alias __rtj_boat__pbEventCanReachPlayer? pbEventCanReachPlayer?
def pbEventCanReachPlayer?(event, player, distance)
  return __rtj_boat__pbEventCanReachPlayer?(event, player, distance) if !event.respond_to?(:name) || !event.name[/\[boat\]/i]
  return false if event.map_id != player.map_id
  return false if !pbEventFacesPlayer?(event, player, distance)
  dx = (event.direction == 6) ? 1 : (event.direction == 4) ? -1 : 0
  dy = (event.direction == 2) ? 1 : (event.direction == 8) ? -1 : 0
  x = event.x + dx
  y = event.y + dy
  until x == player.x && y == player.y
    return false if !rtj_see_across?(event, x, y)
    x += dx
    y += dy
  end
  return true
end

# boat trainers turn to face you, but don't try to row over
alias __rtj_boat__pbMoveTowardPlayer pbMoveTowardPlayer
def pbMoveTowardPlayer(event)
  if event.respond_to?(:name) && event.name[/\[boat\]/i]
    event.turn_toward_player
    return
  end
  __rtj_boat__pbMoveTowardPlayer(event)
end
