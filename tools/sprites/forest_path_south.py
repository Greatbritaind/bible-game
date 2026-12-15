# South-facing forest entrance (Dec 15). Britain's north entrance is Outside cols 4-7, rows 55-57
# (light at the bottom, dark under the trees at the top). This makes the same opening for walking SOUTH:
# light grass at the top, getting darker toward the bottom, with tree tops closing it off at the bottom.
# Side trees are kept upright; only the path inside is flipped. Worked at 16px (the art is 2x2 blocks),
# then doubled with NEAREST. Appended as new rows 678-680, cols 0-3 of Outside.png (re-runnable: it
# rebuilds from the original block and overwrites those rows).
import os
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
TS = os.path.join(ROOT, "game/Graphics/Tilesets/Outside.png")
ROW = 678

ts = Image.open(TS).convert("RGBA")
O = np.asarray(ts.crop((4 * 32, 55 * 32, 8 * 32, 58 * 32)))[::2, ::2].copy()   # 48 x 64 at 16px
H, W = O.shape[:2]
S = O[::-1].copy()
TREE = {(128, 208, 96), (184, 248, 136), (56, 88, 16), (112, 96, 96), (64, 56, 48), (56, 144, 48)}
C = lambda a: tuple(int(v) for v in a[:3])
for y in range(H):
    for x in range(W):
        if (x < 18 or x >= 46) and C(O[y, x]) in TREE and not (y < 10 and 14 <= x < 50):
            S[y, x] = O[y, x]                     # the side trees stay upright
DARK, SHADOW = (56, 144, 48), (56, 88, 16)
for y in range(H):
    for x in range(W):
        c = C(S[y, x])
        if y > 30 and 14 <= x < 50 and c in {(112, 96, 96), (64, 56, 48)}:
            S[y, x, :3] = SHADOW                  # no upside-down trunk
        if y > 34 and c in {(160, 224, 192), (112, 200, 160)}:
            S[y, x, :3] = DARK                    # no light spots down in the shade
# the little grass tuft near the top: flip it back right side up
LT, BASE = (160, 224, 192), (112, 200, 160)
pts = [(y, x) for y in range(0, 12) for x in range(14, 50) if C(S[y, x]) == LT]
if pts:
    y0, y1 = min(p[0] for p in pts), max(p[0] for p in pts)
    for y, x in pts: S[y, x, :3] = BASE
    for y, x in pts: S[y0 + y1 - y, x, :3] = LT
# the light glows (teal) that ended up down in the shade at the bottom
for y in range(36, H):
    for x in range(W):
        if C(S[y, x]) in {(24, 160, 104), (64, 176, 136), (112, 200, 160), (160, 224, 192)}:
            S[y, x, :3] = DARK

big = Image.fromarray(S).resize((W * 2, H * 2), Image.NEAREST)
rows_needed = ROW + 3
if ts.height < rows_needed * 32:
    grown = Image.new("RGBA", (ts.width, rows_needed * 32), (0, 0, 0, 0))
    grown.paste(ts, (0, 0)); ts = grown
ts.paste(Image.new("RGBA", (128, 96), (0, 0, 0, 0)), (0, ROW * 32))
ts.alpha_composite(big, (0, ROW * 32))
ts.save(TS)
print(f"south forest entrance at Outside rows {ROW}-{ROW + 2}, cols 0-3")
