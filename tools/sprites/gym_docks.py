"""Dock tiles for the Gyms interior tileset (the Capernaum Seal House), cut pixel for pixel from
FireRed's Route 12 map (tools/sprites/ref/frlg_route12.png, 16px tiles), doubled to 32px,
recoloured into our brown wood (the browns of the brown side stairs on Outside.png), with the
water made see-through. A walkway is two tiles wide, like in FireRed.
Two rows right after the tileset's last used row (rows 155-156, ids 1624-1639):
  row 1: N-S walkway (left half, right half), E-W walkway (top half, bottom half),
         landing: top-left, top, top-right, bottom-left
  row 2: landing: bottom, bottom-right, middle; where E-W planks meet N-S boards (two kinds);
         the shadow on the water under an edge: left leg, right leg, no leg
Usage: python3 tools/sprites/gym_docks.py game"""
import os, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ref = Image.open(os.path.join(HERE, "ref", "frlg_route12.png")).convert("RGB")
X0, Y0 = 8, 24                       # the map's top-left corner in the picture

WOOD = {                              # FireRed dock colours -> our browns
    (255, 246, 189): (236, 210, 168),
    (238, 230, 156): (220, 182, 132),
    (222, 205, 131): (197, 155, 106),
    (189, 164, 90): (152, 112, 64),
    (148, 131, 49): (116, 86, 50),
    (123, 90, 24): (88, 67, 41),
    (65, 74, 106): (58, 44, 27),      # the dark gaps between boards
}
SHADOW = (24, 32, 56, 120)            # the dock's shadow on the water
WATER_DARK = (49, 98, 180)

def cut(x, y, shadow=False):
    t = ref.crop((X0 + x * 16, Y0 + y * 16, X0 + x * 16 + 16, Y0 + y * 16 + 16))
    out = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); p = out.load(); s = t.load()
    for j in range(16):
        for i in range(16):
            c = s[i, j]
            if c in WOOD: p[i, j] = WOOD[c] + (255,)
            elif c == (123, 123, 131): p[i, j] = SHADOW if shadow else (58, 44, 27, 255)
            elif shadow and c == WATER_DARK: p[i, j] = SHADOW
            # anything else is water: leave it see-through
    return out.resize((32, 32), Image.NEAREST)

ROW1 = [cut(11, 6), cut(12, 6), cut(9, 10), cut(9, 11), cut(16, 13), cut(18, 13), cut(19, 13), cut(16, 14)]
ROW2 = [cut(17, 14), cut(19, 14), cut(15, 70), cut(7, 10), cut(14, 10),
        cut(9, 12, True), cut(12, 12, True), cut(10, 12, True)]

G = os.path.join(sys.argv[1], "Graphics", "Tilesets")
path = os.path.join(G, "Gyms interior.png")
out = Image.open(path).convert("RGBA")
ROW = 155                            # the first empty row after the tiles in use (rows 155-600 are empty)
for r, row in enumerate((ROW1, ROW2)):
    out.paste(Image.new("RGBA", (256, 32), (0, 0, 0, 0)), (0, (ROW + r) * 32))
    for c, t in enumerate(row):
        out.paste(t, (c * 32, (ROW + r) * 32))
out.save(path)
print("Gyms interior: dock tiles at ids", 384 + ROW * 8, "-", 384 + (ROW + 2) * 8 - 1)
