#===============================================================================
# Road to Jerusalem: Zealot battle intro (like FireRed's Team Rocket logo).
# After a Zealot finishes talking: two flashes, the Zealot sign appears over the
# map, black spreads over the screen around it, then the sign shrinks away and
# the battle opens as usual. Plays for any battle with a Zealot in it.
# Art: Graphics/Transitions/zealot_logo.png
#===============================================================================
module ZealotIntro
  TRAINER_TYPES = [:ZEALOT, :ZEALOTW]

  def self.zealot?(foe)
    foe.any? { |f| f.respond_to?(:trainer_type) && TRAINER_TYPES.include?(f.trainer_type) }
  end

  # Moves t from 0 to 1 over `secs`, running the map and the given block each frame.
  def self.tween(secs)
    start = System.uptime
    loop do
      t = [(System.uptime - start) / secs, 1.0].min
      yield t
      Graphics.update
      pbUpdateSceneMap
      break if t >= 1
    end
  end

  def self.play(viewport, location)
    # 1. Two quick flashes, like every trainer battle
    c = (location == 2 || PBDayNight.isNight?) ? 0 : 255
    viewport.color = Color.new(c, c, c, 0)
    2.times do
      tween(0.2) { |t| viewport.color.alpha = 255 * t }
      tween(0.2) { |t| viewport.color.alpha = 255 * (1 - t) }
    end
    viewport.color = Color.new(0, 0, 0, 0)
    # 2. The sign pops in over the map
    black = Sprite.new(viewport)
    black.bitmap = Bitmap.new(Graphics.width, Graphics.height)
    black.bitmap.fill_rect(0, 0, Graphics.width, Graphics.height, Color.black)
    black.opacity = 0
    logo = Sprite.new(viewport)
    logo.bitmap = RPG::Cache.transition("zealot_logo")
    logo.ox = logo.bitmap.width / 2
    logo.oy = logo.bitmap.height / 2
    logo.x = Graphics.width / 2
    logo.y = Graphics.height / 2
    logo.z = 1
    logo.opacity = 0
    tween(0.25) do |t|
      logo.opacity = 255 * t
      logo.zoom_x = logo.zoom_y = 1.3 - 0.3 * t
    end
    tween(0.35) {}
    # 3. Black spreads over everything around it
    tween(0.5) { |t| black.opacity = 255 * t }
    tween(0.25) {}
    # 4. The sign shrinks away to nothing
    tween(0.3) do |t|
      logo.zoom_y = [1 - t * 1.4, 0.04].max
      logo.zoom_x = 1 - t
      logo.opacity = 255 * (1 - t * t)
    end
    viewport.color = Color.black
    logo.dispose
    black.bitmap.dispose
    black.dispose
    pbWait(0.1)
  end
end

SpecialBattleIntroAnimations.register("rtj_zealot_animation", 45,   # Before the plain trainer intro
  proc { |battle_type, foe, location|
    next false unless [1, 3].include?(battle_type)   # Trainer battles only
    next ZealotIntro.zealot?(foe)
  },
  proc { |viewport, battle_type, foe, location|
    ZealotIntro.play(viewport, location)
  }
)
