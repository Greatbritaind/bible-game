#===============================================================================
# Slide blocks (like the ice blocks in HeartGold's Mahogany Gym): walk or slide
# into one and it slides away in the same direction, over brine or ice, until it
# hits something solid or reaches dry floor. You stop where you are. Moved
# blocks then work as stoppers you placed yourself.
#
# An event is a slide block when its name contains "SlideBlock". Give it a tile
# graphic (it blocks like that tile), trigger Player Touch, and one command:
#   Script: pbSlideBlock(get_self)
# pbResetSlideBlocks puts every block on the map back where it started (the
# doors between rooms call it, so a room can always be tried again).
#===============================================================================
def pbSlideBlock(ev)
  return if !ev
  dir = $game_player.direction
  dx = (dir == 6) ? 1 : (dir == 4) ? -1 : 0
  dy = (dir == 2) ? 1 : (dir == 8) ? -1 : 0
  return if $game_player.x + dx != ev.x || $game_player.y + dy != ev.y   # only when bumped from beside
  return if !ev.passable?(ev.x, ev.y, dir)
  old_speed = ev.move_speed
  ev.move_speed = 5
  pbSEPlay("Strength push")
  loop do
    break if !ev.passable?(ev.x, ev.y, dir)
    ev.move_generic(dir, false)
    while ev.moving?
      Graphics.update
      Input.update
      pbUpdateSceneMap
    end
    break if !$game_map.terrain_tag(ev.x, ev.y).ice   # stops on dry floor, like you do
  end
  ev.move_speed = old_speed
end

def pbResetSlideBlocks
  return if !$game_map
  $game_map.events.each_value do |ev|
    next if !ev.name[/SlideBlock/i]
    home = ev.instance_variable_get(:@event)
    ev.moveto(home.x, home.y) if home
  end
end
