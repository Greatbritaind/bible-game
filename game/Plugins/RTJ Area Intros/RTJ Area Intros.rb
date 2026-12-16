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
    134 => ["tabor_trail",    "Tabor Trail",    []],   # from Nain (Route 2 joins it by walking, no intro)
    145 => ["zealot_hideout", "Zealot Hideout", [146, 147]],
  }
  HOLD = 100        # frames the picture stays up (a button press skips after the first 30)

  # The name box: drawn from the game's own window frame (rtj_menu, 48x48 with 16px corners), the same look as
  # the location pop-up. The words are centered by where their letters really are, not by the font's line box.
  def self.name_box(name)
    skin = RPG::Cache.load_bitmap("Graphics/Windowskins/", "rtj_menu")
    probe = Bitmap.new(480, 80); pbSetSystemFont(probe)
    tw = probe.text_size(name).width
    probe.font.color = Color.new(0, 0, 0); probe.draw_text(0, 0, 480, 80, name)
    rows = (0...80).select { |y| (0...[tw + 2, 480].min).any? { |x| probe.get_pixel(x, y).alpha > 0 } }
    ink_top = rows.first || 0; ink_h = rows.empty? ? 32 : rows.last - rows.first + 1
    probe.dispose
    w = tw + 48; h = 64; c = 16; s = skin.width
    bmp = Bitmap.new(w, h)
    blit = ->(dx, dy, dw, dh, sx, sy, sw, sh) { bmp.stretch_blt(Rect.new(dx, dy, dw, dh), skin, Rect.new(sx, sy, sw, sh)) }
    blit.(0, 0, c, c, 0, 0, c, c);                 blit.(w - c, 0, c, c, s - c, 0, c, c)
    blit.(0, h - c, c, c, 0, s - c, c, c);         blit.(w - c, h - c, c, c, s - c, s - c, c, c)
    blit.(c, 0, w - 2 * c, c, c, 0, s - 2 * c, c); blit.(c, h - c, w - 2 * c, c, c, s - c, s - 2 * c, c)
    blit.(0, c, c, h - 2 * c, 0, c, c, s - 2 * c); blit.(w - c, c, c, h - 2 * c, s - c, c, c, s - 2 * c)
    blit.(c, c, w - 2 * c, h - 2 * c, c, c, s - 2 * c, s - 2 * c)
    pbSetSystemFont(bmp)
    y = (h - ink_h) / 2 - ink_top - 1   # (-1: the shadow adds 2px below the letters)
    pbDrawShadowText(bmp, (w - tw) / 2, y, tw + 4, 80, name,
                     MessageConfig::DARK_TEXT_MAIN_COLOR, MessageConfig::DARK_TEXT_SHADOW_COLOR)
    bmp
  rescue StandardError => e
    echoln("AreaIntro name box: #{e.message}")
    nil
  end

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
    tag = Sprite.new(vp); tag.z = 2; tag.bitmap = name_box(name)
    fade = ->(o) { art.opacity = o; tag.opacity = o }
    fade.(0)
    16.times { |i| fade.((i + 1) * 16); Graphics.update }
    shown = 0
    HOLD.times do
      Graphics.update; Input.update; shown += 1
      break if shown > 30 && (Input.trigger?(Input::USE) || Input.trigger?(Input::BACK))
    end
    16.times { |i| fade.(255 - (i + 1) * 16); Graphics.update }
    16.times { |i| black.opacity = 255 - (i + 1) * 16; Graphics.update }
  ensure
    tag&.bitmap&.dispose; tag&.dispose; art&.dispose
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
