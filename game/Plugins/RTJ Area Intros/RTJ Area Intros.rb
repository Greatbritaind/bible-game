#===============================================================================
# RTJ Area Intros (Dec 15): walking into certain places (a forest, a cave...) fades to black, shows a pixel
# picture of the place with its name in the top-left corner (like Viridian Forest), then fades into the map.
# The name uses the same wood-framed window as the game's location pop-up, so it matches the rest of the game. Pictures: Graphics/Pictures/Areas/<picture>.png, 512x384 (tools/sprites/area_intros.py).
# A place with no picture yet shows its name on black.
#===============================================================================
module AreaIntro
  # map id => [picture, name, maps that count as already being there (coming from them shows nothing)]
  LIST = {
    84  => ["arbel_forest",   "Arbel Forest",   [145, 146, 147]],
    120 => ["nazareth_caves", "Nazareth Caves", [118, 119]],
    132 => ["nain_tombs",     "Nain Tombs",     []],
    145 => ["zealot_hideout", "Zealot Hideout", [146, 147]],
  }
  HOLD = 100        # frames the picture stays up (a button press skips after the first 30)

  def self.wait(n)
    n.times { Graphics.update; Input.update; yield if block_given? }
  end

  def self.show(pic, name)
    vp = Viewport.new(0, 0, Graphics.width, Graphics.height); vp.z = 999_999
    black = Sprite.new(vp); black.bitmap = Bitmap.new(Graphics.width, Graphics.height)
    black.bitmap.fill_rect(0, 0, Graphics.width, Graphics.height, Color.new(0, 0, 0))
    art = Sprite.new(vp)
    art.bitmap = (RPG::Cache.picture("Areas/#{pic}") rescue nil)
    if art.bitmap
      art.zoom_x = Graphics.width / art.bitmap.width.to_f; art.zoom_y = Graphics.height / art.bitmap.height.to_f
    end
    black.z = 0; art.z = 1
    # The name box: the game's own window frame, with the name centered up and down inside it.
    probe = Bitmap.new(8, 8); pbSetSystemFont(probe); tw = probe.text_size(name).width; probe.dispose
    tag = Window_AdvancedTextPokemon.new("")
    tag.viewport = vp; tag.z = 2; tag.x = 0; tag.y = 0
    tag.width = tw + 48; tag.height = 64
    words = Sprite.new(vp); words.z = 3
    words.bitmap = Bitmap.new(tag.width, tag.height); pbSetSystemFont(words.bitmap)
    # The game font sits high in its line, so the words are drawn 6 pixels lower to look centered.
    pbDrawShadowText(words.bitmap, 0, 6, tag.width, tag.height, name,
                     MessageConfig::DARK_TEXT_MAIN_COLOR, MessageConfig::DARK_TEXT_SHADOW_COLOR, 1)
    fade = ->(o) { art.opacity = o; words.opacity = o; tag.opacity = o; tag.contents_opacity = o; tag.back_opacity = o }
    fade.(0)
    16.times { |i| fade.((i + 1) * 16); Graphics.update; tag.update }
    shown = 0
    HOLD.times do
      Graphics.update; Input.update; tag.update; shown += 1
      break if shown > 30 && (Input.trigger?(Input::USE) || Input.trigger?(Input::BACK))
    end
    16.times { |i| fade.(255 - (i + 1) * 16); Graphics.update }
    16.times { |i| black.opacity = 255 - (i + 1) * 16; Graphics.update }
  ensure
    words&.bitmap&.dispose; words&.dispose; tag&.dispose; art&.dispose
    black&.bitmap&.dispose; black&.dispose; vp&.dispose
  end

  def self.check(old_id, new_id)
    return if old_id == new_id
    entry = LIST[new_id] or return
    return if entry[2].include?(old_id)
    show(entry[0], entry[1])
  rescue StandardError => e
    echoln("AreaIntro: #{e.message}")
  end
end

class Scene_Map
  alias rtj_area_intro_transfer transfer_player unless method_defined?(:rtj_area_intro_transfer)
  def transfer_player(*args)
    old_id = $game_map&.map_id
    rtj_area_intro_transfer(*args)
    AreaIntro.check(old_id, $game_map.map_id)
  end
end
