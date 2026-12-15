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
# Can a block slide onto (x, y)? Walls, people and other blocks stop it. (The game's own check
# won't let anything but the player onto ice or brine, so blocks use this one instead.)
def pbSlideBlockFree?(ev, x, y)
  map = $game_map
  return false if !map.valid?(x, y)
  return false if $game_player.x == x && $game_player.y == y
  map.events.each_value do |e|
    next if e == ev || e.through || !e.at_coordinate?(x, y)
    return false if e.character_name != "" || e.tile_id > 0
  end
  passages = map.instance_variable_get(:@passages)
  priorities = map.instance_variable_get(:@priorities)
  [2, 1, 0].each do |i|
    tile = map.data[x, y, i]
    next if tile.nil? || tile == 0
    return false if passages[tile] & 0x0f == 0x0f
    return true if priorities[tile] == 0
  end
  true
end

def pbSlideBlock(ev)
  return if !ev
  dir = $game_player.direction
  dx = (dir == 6) ? 1 : (dir == 4) ? -1 : 0
  dy = (dir == 2) ? 1 : (dir == 8) ? -1 : 0
  return if $game_player.x + dx != ev.x || $game_player.y + dy != ev.y   # only when bumped from beside
  return if !pbSlideBlockFree?(ev, ev.x + dx, ev.y + dy)
  old_speed = ev.move_speed
  old_through = ev.through
  ev.move_speed = 5
  ev.through = true          # (our own check above decides where it can go)
  pbSEPlay("Strength push")
  loop do
    break if !pbSlideBlockFree?(ev, ev.x + dx, ev.y + dy)
    ev.move_generic(dir, false)
    while ev.moving?
      Graphics.update
      Input.update
      pbUpdateSceneMap
    end
    break if !$game_map.terrain_tag(ev.x, ev.y).ice   # stops on dry floor, like you do
  end
  ev.through = old_through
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

#===============================================================================
# Sliding into a block pushes it too. A slide that ends against something is
# not a "bump" to the game (only walking into it is), so when a slide stops
# with a block right in front, start that block's push straight away.
#===============================================================================
alias __slideblock__pbSlideOnIce pbSlideOnIce unless defined?(__slideblock__pbSlideOnIce)
def pbSlideOnIce
  __slideblock__pbSlideOnIce
  return if $PokemonGlobal.ice_sliding || !$game_player.pbTerrainTag.ice
  dir = $game_player.direction
  x = $game_player.x + ((dir == 6) ? 1 : (dir == 4) ? -1 : 0)
  y = $game_player.y + ((dir == 2) ? 1 : (dir == 8) ? -1 : 0)
  block = $game_map.events.values.find { |e| e.name[/SlideBlock/i] && e.at_coordinate?(x, y) }
  block.start if block && !$game_system.map_interpreter.running?
end
