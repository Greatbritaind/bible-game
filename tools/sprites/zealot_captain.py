# "NPC Zealot Captain" (Barak) from Britain's Hoenn_NPC_02 sheet: dark hair, the player's skin, a gray
# tunic with red trousers like the other Zealots, a bronze badge, and the red Zealot headband.
# The sheet is 16x24 art drawn at 2x, so all the work is done at 1x and scaled back up (no half pixels).
# Usage: python3 tools/sprites/zealot_captain.py
from PIL import Image
import os
here = os.path.dirname(__file__)
big = Image.open(os.path.join(here, "captain_src", "Hoenn_NPC_02.png")).convert("RGBA")
out = big.resize((big.width // 2, big.height // 2), Image.NEAREST); px = out.load()
HAIR = {(248,224,80):(104,72,32), (208,176,40):(72,48,24), (128,96,0):(44,30,16)}
BADGE = {(248,224,80):(224,168,80), (208,176,40):(176,120,48), (128,96,0):(104,64,24)}
SHOE = {(248,224,80):(104,72,32), (208,176,40):(88,56,24), (128,96,0):(56,32,16)}
SKIN = {(248,216,184):(166,108,68), (240,192,152):(154,97,60), (216,152,112):(128,80,50),
        (156,99,74):(97,59,36), (120,64,64):(97,59,36), (107,49,49):(97,59,36)}
CLOTH = {(120,64,64):(110,98,90), (107,49,49):(84,73,67), (49,0,25):(40,32,30), (156,99,74):(132,118,106),
         (197,0,49):(200,36,43), (99,0,25):(138,26,32), (216,152,112):(154,97,60), (240,192,152):(166,108,68),
         (248,216,184):(166,108,68)}
DK, BR = (138,26,32,255), (200,36,43,255)
W, H = 16, 24
for fy in range(4):
    for fx in range(4):
        x0, y0 = fx * W, fy * H
        top = min(y for y in range(H) for x in range(W) if px[x0 + x, y0 + y][3])
        for y in range(H):
            for x in range(W):
                p = px[x0 + x, y0 + y]
                if not p[3]: continue
                c = p[:3]; ry = y - top
                if ry < 12 and c in HAIR: n = HAIR[c]
                elif ry < 11 and c in SKIN: n = SKIN[c]
                elif ry >= 17 and c in SHOE: n = SHOE[c]
                elif c in BADGE: n = BADGE[c]
                else: n = CLOTH.get(c, c)
                px[x0 + x, y0 + y] = n + (255,)
        # the headband: across the hair just above the face, with a lighter stripe
        b = top + 4
        cols = [x for x in range(W) if px[x0 + x, y0 + b][3] or px[x0 + x, y0 + b + 1][3]]
        lo, hi = min(cols), max(cols)
        for y in (b, b + 1):
            for x in range(lo, hi + 1):
                p = px[x0 + x, y0 + y]
                if not p[3]: continue
                if fy != 3 and p[:3] in SKIN.values(): continue     # (it sits above the face)
                px[x0 + x, y0 + y] = BR if (y == b and (x - lo) % 3 == 1) else DK
        # the tails hang behind his head when he faces sideways; a knot when he faces away
        if fy in (1, 2):
            s = 1 if fy == 1 else -1; back = hi + 1 if fy == 1 else lo - 1
            for dx, dy in [(0, 0), (0, 1), (s, 1), (s, 2), (2 * s, 3)]:
                xx = back + dx
                if 0 <= xx < W: px[x0 + xx, y0 + b + dy] = BR if (dx, dy) == (0, 0) else DK
        if fy == 3:
            mid = (lo + hi) // 2
            for dx, dy, c in [(0, 2, BR), (1, 2, BR), (-1, 3, DK), (2, 3, DK)]:
                px[x0 + mid + dx, y0 + b + dy] = c
out = out.resize(big.size, Image.NEAREST)
out.save(os.path.join(here, "..", "..", "game", "Graphics", "Characters", "NPC Zealot Captain.png"))
print("wrote NPC Zealot Captain.png")
