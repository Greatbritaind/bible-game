# Herod's palace (Britain, Dec 22): her recolored palace (tools/rmxp/art/herods_palace.png), doubled to
# the tileset's pixel size like the other Tiberias buildings, shifted so the door fills exactly one tile.
# 17 x 9 tiles. The tileset is 8 wide, so it's stored in three parts, each 9 rows tall:
#   rows 760-768 = palace columns 0-7, rows 769-777 = columns 8-15, rows 778-786 = column 16 (col 0).
# Paint them side by side. Settings: herods_palace.rb
from PIL import Image
P = "game/Graphics/Tilesets/Outside.png"; R0 = 760; COLS, ROWS = 17, 9
src = Image.open("tools/rmxp/art/herods_palace.png").convert("RGBA"); src = src.crop(src.getbbox())
big = src.resize((src.size[0] * 2, src.size[1] * 2), Image.NEAREST)
whole = Image.new("RGBA", (COLS * 32, ROWS * 32), (0, 0, 0, 0))
whole.paste(big, (20, ROWS * 32 - big.size[1]))          # door (x 236-267 doubled) lands on column 8
t = Image.open(P).convert("RGBA")
need = (R0 + 3 * ROWS) * 32
if t.size[1] < need:
    n = Image.new("RGBA", (256, need), (0, 0, 0, 0)); n.paste(t, (0, 0)); t = n
t.paste(Image.new("RGBA", (256, 3 * ROWS * 32), (0, 0, 0, 0)), (0, R0 * 32))
for i, c0 in enumerate((0, 8, 16)):
    part = whole.crop((c0 * 32, 0, min(COLS, c0 + 8) * 32, ROWS * 32))
    t.paste(part, (0, (R0 + i * ROWS) * 32), part)
t.save(P)
whole.save("/tmp/palace_whole.png")
print("palace: Outside rows %d-%d" % (R0, R0 + 3 * ROWS - 1))
