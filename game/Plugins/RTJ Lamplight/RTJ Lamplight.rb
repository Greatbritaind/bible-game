#===============================================================================
# Lamp-lit rooms (Britain, Dec 29), and Tiberias street lamps and wall torches glowing at night (Dec 30). Any map with "Lamp flame" events (the flickering flames on the
# bronze lamp stands, tools/rmxp/tiberias_lamp_flames.rb) is a little dim and warm, and each lamp
# lights the area around it with a soft glow. No hard circle: the light fades smoothly and never
# goes fully dark. The lit areas sway side to side and swell a little, like the flames moving.
# Drawn by bmp_lamps in src/engine.ts (the web player); does nothing where that isn't there.
#===============================================================================
module RTJLamplight
  FLAME   = "Lamp flame"
  STREET  = "Street lamp lit"   # Tiberias street lamps at night (outdoors: glow only, no dim)
  TORCH   = "Wall torch lit"    # torches on buildings in the poorer towns, at night
  TORCH_R = 96
  STREET_R = 136
  STREET_GLOW = 255   # stronger outdoors: the night shading dims the glow too
  DIM     = 77      # how dim the room is (0..255): about 30%
  GLOW    = 140     # how strong the warm glow is (0..255)
  LIGHT_R = 130     # how far each lamp lights (pixels)
  GLOW_R  = 64      # how far the warm glow reaches (pixels)

  def self.ok? = defined?(RGSSRuntime)

  # [x, y, light radius, glow radius] for each lamp on screen, swaying with time
  def self.lights(lamps)
    t = Graphics.frame_count / 40.0
    lamps.map do |e|
      if e.character_name == TORCH
        ph = e.id * 1.9; s = 1 + 0.06 * Math.sin(t * 4.7 + ph) + 0.03 * Math.sin(t * 10.1 + ph)
        next [(e.screen_x + 2.0 * Math.sin(t * 2.6 + ph)).round, e.screen_y - 22, 0, (TORCH_R * s).round]
      end
      if e.character_name == STREET
        ph = e.id * 1.3; s = 1 + 0.04 * Math.sin(t * 4.1 + ph) + 0.02 * Math.sin(t * 9.3 + ph)
        next [(e.screen_x + 2.0 * Math.sin(t * 2.1 + ph)).round, e.screen_y - 64, 0, (STREET_R * s).round]
      end
      ph = e.id * 1.7
      dx = 3.0 * Math.sin(t * 2.3 + ph) + 2.0 * Math.sin(t * 5.1 + ph * 1.3)
      dy = 1.0 * Math.sin(t * 3.1 + ph)
      s  = 1 + 0.05 * Math.sin(t * 4.3 + ph) + 0.03 * Math.sin(t * 9.7 + ph * 2.1)
      [(e.screen_x + dx).round, (e.screen_y - 28 + dy).round, (LIGHT_R * s).round, (GLOW_R * s).round]
    end
  end
end

class Spriteset_Map
  alias rtj_lamplight_update update unless method_defined?(:rtj_lamplight_update)
  alias rtj_lamplight_dispose dispose unless method_defined?(:rtj_lamplight_dispose)

  def update
    rtj_lamplight_update
    rtj_lamplight_tick
  end

  def dispose
    rtj_lamplight_free
    rtj_lamplight_dispose
  end

  def rtj_lamplight_free
    [@rtj_dim, @rtj_glow].each { |s| next unless s && !s.disposed?; s.bitmap&.dispose; s.dispose }
    @rtj_dim = @rtj_glow = nil
  end

  def rtj_lamplight_tick
    return unless RTJLamplight.ok?
    return if @map && @map != $game_map
    if @rtj_lamp_map != $game_map.map_id
      @rtj_lamp_map = $game_map.map_id
      @rtj_lamps = $game_map.events.values.select { |e| e.character_name == RTJLamplight::FLAME }
      @rtj_streets = $game_map.events.values.select { |e| e.name.to_s =~ /\A(Street lamp|Wall torch)/ }
    end
    lit_streets = (@rtj_streets || []).select { |e| [RTJLamplight::STREET, RTJLamplight::TORCH].include?(e.character_name) }
    if @rtj_lamps.empty? && lit_streets.any?
      @rtj_lamps_all = lit_streets; @rtj_no_dim = true
    else
      @rtj_lamps_all = @rtj_lamps; @rtj_no_dim = false
    end
    if @rtj_lamps_all.nil? || @rtj_lamps_all.empty?
      rtj_lamplight_free if @rtj_dim
      return
    end
    vp = Spriteset_Map.viewport
    if @rtj_dim.nil? || @rtj_dim.disposed?
      @rtj_dim = Sprite.new(vp); @rtj_dim.bitmap = Bitmap.new(Graphics.width, Graphics.height); @rtj_dim.z = 3440
      @rtj_glow = Sprite.new(vp); @rtj_glow.bitmap = Bitmap.new(Graphics.width, Graphics.height); @rtj_glow.z = 3441
      @rtj_glow.blend_type = 1     # adds its light to the room
      @rtj_lamp_frame = nil
    end
    return if @rtj_lamp_frame && Graphics.frame_count - @rtj_lamp_frame < 2   # redraw 30 times a second
    @rtj_lamp_frame = Graphics.frame_count
    ls = RTJLamplight.lights(@rtj_lamps_all)
    @rtj_dim.visible = !@rtj_no_dim
    RGSSRuntime.call(:bmp_lamps, @rtj_dim.bitmap.__id, 0, RTJLamplight::DIM, ls.map { |x, y, r, _| "#{x},#{y},#{r}" }.join(";")) unless @rtj_no_dim
    RGSSRuntime.call(:bmp_lamps, @rtj_glow.bitmap.__id, 1, @rtj_no_dim ? RTJLamplight::STREET_GLOW : RTJLamplight::GLOW, ls.map { |x, y, _, g| "#{x},#{y},#{g}" }.join(";"))
  end
end
