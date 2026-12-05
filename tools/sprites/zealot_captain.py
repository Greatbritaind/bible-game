# "NPC Zealot Captain" (Barak) from Britain's Hoenn_NPC_02 sheet: dark hair, the player's skin, a gray
# tunic with red trousers like the other Zealots, a bronze badge, and the red Zealot headband.
# Usage: python3 tools/sprites/zealot_captain.py
from PIL import Image
import os
here = os.path.dirname(__file__)
src = Image.open(os.path.join(here, "captain_src", "Hoenn_NPC_02.png")).convert("RGBA")
out = src.copy(); px = out.load()
HAIR = {(248,224,80):(104,72,32), (208,176,40):(72,48,24), (128,96,0):(44,30,16)}
BADGE = {(248,224,80):(224,168,80), (208,176,40):(176,120,48), (128,96,0):(104,64,24)}
SHOE = {(248,224,80):(104,72,32), (208,176,40):(88,56,24), (128,96,0):(56,32,16)}
SKIN = {(248,216,184):(166,108,68), (240,192,152):(154,97,60), (216,152,112):(128,80,50),
        (156,99,74):(97,59,36), (120,64,64):(97,59,36), (107,49,49):(97,59,36)}
CLOTH = {(120,64,64):(110,98,90), (107,49,49):(84,73,67), (49,0,25):(40,32,30), (156,99,74):(132,118,106),
         (197,0,49):(200,36,43), (99,0,25):(138,26,32), (216,152,112):(154,97,60), (240,192,152):(166,108,68),
         (248,216,184):(166,108,68)}
DK, BR = (138,26,32,255), (200,36,43,255)
W, H = 32, 48
for fy in range(4):
    for fx in range(4):
        x0, y0 = fx * W, fy * H
        top = min(y for y in range(H) for x in range(W) if px[x0 + x, y0 + y][3])
        # first the colours (by height in the frame: head, body, feet)
        for y in range(H):
            for x in range(W):
                p = px[x0 + x, y0 + y]
                if not p[3]: continue
                c = p[:3]; ry = y - top
                if ry < 24 and c in HAIR: n = HAIR[c]
                elif ry < 22 and c in SKIN: n = SKIN[c]
                elif ry >= 34 and c in SHOE: n = SHOE[c]
                elif c in BADGE: n = BADGE[c]
                else: n = CLOTH.get(c, c)
                px[x0 + x, y0 + y] = n + (255,)
        # the headband: two rows across the hair, a third of the way down the head
        b = top + 9
        cols = [x for x in range(W) if any(px[x0 + x, y0 + y][3] for y in (b, b + 1, b + 2))]
        lo, hi = min(cols), max(cols)
        for y in (b, b + 1, b + 2):
            for x in range(lo, hi + 1):
                p = px[x0 + x, y0 + y]
                if not p[3]: continue
                if p[:3] in SKIN.values() and fy != 3: continue      # (the band sits above the face)
                px[x0 + x, y0 + y] = BR if (y == b + 1 and (x - lo) % 4 == 1) or (y == b and (x - lo) % 4 == 3) else DK
        # tails: behind the head when he faces sideways, a knot when he faces away
        if fy in (1, 2):
            back = hi + 1 if fy == 1 else lo - 1; s = 1 if fy == 1 else -1
            tail = [(0, 0), (0, 1), (0, 2), (s, 0), (s, 1), (s, 2), (s, 3), (2 * s, 2), (2 * s, 3), (2 * s, 4), (3 * s, 4), (3 * s, 5), (2 * s, 5), (3 * s, 6)]
            for dx, dy in tail:
                xx = back + dx
                if 0 <= xx < W: px[x0 + xx, y0 + b + dy] = BR if (dx, dy) in ((0, 0), (s, 1), (2 * s, 3), (3 * s, 5)) else DK
        if fy == 3:
            mid = (lo + hi) // 2
            for dx, dy in [(-1, 3), (0, 3), (1, 3), (2, 3), (-1, 4), (0, 4), (1, 4), (2, 4), (-2, 5), (-1, 5), (2, 5), (3, 5), (-2, 6), (3, 6)]:
                px[x0 + mid + dx, y0 + b + dy] = BR if (dy == 3 and dx in (0, 1)) or dy == 5 and dx in (-1, 2) else DK
out.save(os.path.join(here, "..", "..", "game", "Graphics", "Characters", "NPC Zealot Captain.png"))
print("wrote NPC Zealot Captain.png")
