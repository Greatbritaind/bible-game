#===============================================================================
# RTJ Area Intros (Dec 15): walking into certain places (a forest, a cave...) fades to black, shows a pixel
# picture of the place with its name on a plaque in the top-left corner (like Viridian Forest), then fades
# into the map. Pictures: Graphics/Pictures/Areas/<picture>.png, 512x384 (tools/sprites/area_intros.py).
# A place with no picture yet shows its name plaque on black.
#===============================================================================
module AreaIntro
  # map id => [picture, name, maps that count as already being there (coming from them shows nothing)]
  LIST = {
    84 => ["arbel_forest", "Arbel Forest", [145, 146, 147]],
  }
  HOLD = 100        # frames the picture stays up (a button press skips after the first 30)

  def self.plate(name)
    probe = Bitmap.new(8, 8); pbSetSystemFont(probe); probe.font.size = 34
    w = probe.text_size(name).width + 40; probe.dispose
    bmp = Bitmap.new(w + 6, 56)
    bmp.fill_rect(6, 6, w, 50, Color.new(40, 40, 40, 140))             # drop shadow
    bmp.fill_rect(0, 0, w, 50, Color.new(96, 96, 96))                  # border
    bmp.fill_rect(2, 2, w - 4, 46, Color.new(236, 236, 228))           # pale stone plaque
    (2...(w - 2)).step(3) { |x| (2...48).step(4) { |y| bmp.set_pixel(x + (y % 8 == 2 ? 1 : 0), y, Color.new(214, 214, 204)) } }
    pbSetSystemFont(bmp); bmp.font.size = 34
    pbDrawTextPositions(bmp, [[name, 20, 9, :left, Color.new(48, 176, 56), Color.new(16, 72, 24), :outline]])
    bmp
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
    tag = Sprite.new(vp); tag.bitmap = plate(name); tag.x = 8; tag.y = 8
    art.opacity = 0; tag.opacity = 0
    16.times { |i| art.opacity = tag.opacity = (i + 1) * 16; Graphics.update }
    shown = 0
    HOLD.times do
      Graphics.update; Input.update; shown += 1
      break if shown > 30 && (Input.trigger?(Input::USE) || Input.trigger?(Input::BACK))
    end
    16.times { |i| art.opacity = tag.opacity = 255 - (i + 1) * 16; Graphics.update }
    16.times { |i| black.opacity = 255 - (i + 1) * 16; Graphics.update }
  ensure
    [tag, art].each { |s| s&.bitmap&.dispose if s && s != art; s&.dispose }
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
