#===============================================================================
# Nain's funeral procession (events named "Procession: ..." on map 126) walks a
# loop through town. The player can't walk through it, and if the player stands
# where any of them is about to step, the whole procession waits until the way
# is clear, so it never walks through you.
#===============================================================================
module RTJProcession
  NAIN = 126
  STEP = { 1 => [0, 1], 2 => [-1, 0], 3 => [1, 0], 4 => [0, -1] }   # move route DOWN, LEFT, RIGHT, UP

  def self.members
    return [] unless $game_map && $game_map.map_id == NAIN
    $game_map.events.values.select do |e|
      next false unless e.name.to_s.start_with?("Procession:") && !e.instance_variable_get(:@erased)
      r = e.instance_variable_get(:@move_route)
      r && r.list.size > 1   # only while it's walking (its funeral page is on)
    end
  end

  # The tile this event will step onto next (nil if its next command isn't a step)
  def self.next_tile(e)
    route = e.instance_variable_get(:@move_route)
    return nil unless route && route.list.size > 1
    i = e.instance_variable_get(:@move_route_index).to_i
    cmd = route.list[i]
    cmd = route.list[0] if cmd.nil? || cmd.code == 0
    d = STEP[cmd.code]
    d ? [e.x + d[0], e.y + d[1]] : nil
  end

  # True while the player is standing in the way (worked out once per frame)
  def self.halted?
    return @halt if @frame == Graphics.frame_count
    @frame = Graphics.frame_count
    px, py = $game_player.x, $game_player.y
    @halt = members.any? { |e| next_tile(e) == [px, py] || (e.x == px && e.y == py) }
  end

  def self.member?(e) = e.is_a?(Game_Event) && $game_map.map_id == NAIN && e.name.to_s.start_with?("Procession:")
end

class Game_Event
  alias rtj_procession_update_command_new update_command_new
  def update_command_new
    return if RTJProcession.member?(self) && RTJProcession.halted?
    rtj_procession_update_command_new
  end
end

class Game_Player
  alias rtj_procession_passable? passable?
  def passable?(x, y, d, strict = false)
    return false unless rtj_procession_passable?(x, y, d, strict)
    return true unless $game_map.map_id == RTJProcession::NAIN
    nx = x + (d == 6 ? 1 : d == 4 ? -1 : 0)
    ny = y + (d == 2 ? 1 : d == 8 ? -1 : 0)
    !RTJProcession.members.any? { |e| e.at_coordinate?(nx, ny) }
  end
end
