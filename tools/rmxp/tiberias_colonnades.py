# Tiberias colonnade buildings (Britain, Dec 20): the bottom part of her Roman buildings sheet
# (tools/rmxp/art/roman_buildings.png, 16px rows 18-32), doubled to the tileset's pixel size, in Outside
# rows 708-722. Settings: tiberias_colonnades.rb
import sys
if "--force" not in sys.argv:
    sys.exit("Britain recolored these tiles in Outside.png itself (Dec 20); re-running would undo that. Use --force only on purpose.")
from PIL import Image
P = "game/Graphics/Tilesets/Outside.png"; R0 = 708; SR0, SR1 = 18, 33
# shifted down 9px (of the sheet's 16), so the upper porch's pillar bases end at the bottom of a tile and
# the roof below starts on the next one (Britain, Dec 20)
SHIFT = 9
src = Image.open("tools/rmxp/art/roman_buildings.png").convert("RGBA").crop((0, SR0 * 16, 128, SR1 * 16 - SHIFT))
art = Image.new("RGBA", (128, (SR1 - SR0) * 16), (0, 0, 0, 0)); art.paste(src, (0, SHIFT))
art = art.resize((256, (SR1 - SR0) * 32), Image.NEAREST)
t = Image.open(P).convert("RGBA")
need = (R0 + SR1 - SR0) * 32
if t.size[1] < need:
    n = Image.new("RGBA", (t.size[0], need), (0, 0, 0, 0)); n.paste(t.crop((0, 0, 256, min(t.size[1], R0 * 32))), (0, 0)); t = n
t.paste(Image.new("RGBA", (256, art.size[1]), (0, 0, 0, 0)), (0, R0 * 32))
t.paste(art, (0, R0 * 32), art)
t.save(P)
print("colonnades: Outside rows %d-%d" % (R0, R0 + SR1 - SR0 - 1))
