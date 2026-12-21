# Shadow tiles (Britain, Dec 20): see-through dark tiles to paint shade under porches, roofs, trees...
# Outside row 723: col 0 = ground shadow (drawn under the player), col 1 = overhead shadow (drawn over
# the player too, so he looks darker while standing in it). Same color as the city gate's shade:
# a dark blue-black at 50%. Settings: shadow_tiles.rb
from PIL import Image
P = "game/Graphics/Tilesets/Outside.png"; ROW = 723
SH = (16, 24, 32, 128)
t = Image.open(P).convert("RGBA")
if t.size[1] < (ROW + 1) * 32:
    n = Image.new("RGBA", (t.size[0], (ROW + 1) * 32), (0, 0, 0, 0)); n.paste(t, (0, 0)); t = n
t.paste(Image.new("RGBA", (256, 32), (0, 0, 0, 0)), (0, ROW * 32))
for c in (0, 1):
    t.paste(Image.new("RGBA", (32, 32), SH), (c * 32, ROW * 32))
t.save(P)
print("shadow tiles: Outside row %d, cols 0-1" % ROW)
