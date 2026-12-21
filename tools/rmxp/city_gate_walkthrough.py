# Walk-through city gate (Dec 20): Britain's Tiberias city gate (from tools/rmxp/art/roman_buildings.png),
# built so the player can walk under its three arches from north to south, shaded while underneath.
# It's the only copy of the gate in the tileset (Outside rows 700-707).
#   W0-W1  roof (rows 700-701): same picture, drawn over the player (priority 2).
#   W2-W4  arch FRONT (rows 702-704), paint on layer 3: the stone, opaque, plus a see-through dark
#          shadow over the openings. Drawn over the player, so he looks darker under the arches.
#   W5-W7  arch BACK (rows 705-707), paint on layer 2: the same arches, but the openings are lighter,
#          so with the shadow on top they look exactly like the original.
# The walkable columns are the three openings (cols 1, 3, 5). Settings: tools/rmxp/city_gate_walkthrough.rb
import sys
if "--force" not in sys.argv:
    sys.exit("Britain recolored these tiles in Outside.png itself (Dec 20); re-running would undo that. Use --force only on purpose.")
from PIL import Image
P = "game/Graphics/Tilesets/Outside.png"
DST = 700
A = 0.5; SH = (16, 24, 32)            # shadow: 50% of a dark blue-black
INSIDE = {(0x20, 0x30, 0x38), (0x38, 0x39, 0x3a), (0x4f, 0x43, 0x3b)}
t = Image.open(P).convert("RGBA")
need = (DST + 8) * 32
if t.size[1] < need:
    n = Image.new("RGBA", (t.size[0], need), (0, 0, 0, 0)); n.paste(t, (0, 0)); t = n
t.paste(Image.new("RGBA", (256, 8 * 32), (0, 0, 0, 0)), (0, DST * 32))
art = Image.open("tools/rmxp/art/roman_buildings.png").convert("RGBA").crop((0, 13 * 16, 112, 18 * 16))
art = art.resize((art.size[0] * 2, art.size[1] * 2), Image.NEAREST)   # (doubled to the tileset's pixel size)
roof = art.crop((0, 0, 224, 64))
arch = art.crop((0, 64, 224, 160)); W, H = arch.size; ap = arch.load()
# the openings: their colors, plus the floor strip below them, column by column
inside = [[ap[x, y][:3] in INSIDE for x in range(W)] for y in range(H)]
for x in range(W):
    ys = [y for y in range(H) if inside[y][x] and ap[x, y][:3] == (0x4f, 0x43, 0x3b)]
    if ys:
        for y in range(max(ys) + 1, H): inside[y][x] = True
front = Image.new("RGBA", (W, H)); fp = front.load()
back = arch.copy(); bp = back.load()
for y in range(H):
    for x in range(W):
        p = ap[x, y]
        if p[3] == 0: continue
        if inside[y][x]:
            fp[x, y] = SH + (round(255 * A),)
            bp[x, y] = tuple(max(0, min(255, round((p[i] - A * SH[i]) / (1 - A)))) for i in range(3)) + (255,)
        else:
            fp[x, y] = p
t.paste(roof, (0, DST * 32)); t.paste(front, (0, (DST + 2) * 32)); t.paste(back, (0, (DST + 5) * 32))
t.save(P)
# check: back with the shadow on top looks like the original
chk = back.copy(); chk.alpha_composite(front)
diff = max(abs(a - b) for pa, pb in zip(chk.getdata(), arch.getdata()) for a, b in zip(pa[:3], pb[:3]))
print("walk-through city gate: Outside rows %d-%d; max color difference vs original: %d" % (DST, DST + 7, diff))
