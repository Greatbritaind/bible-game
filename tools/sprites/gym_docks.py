"""Dock tiles for the Gyms interior tileset (the Capernaum Seal House), redrawn from Britain's
reference picture in our brown wood (the same browns as the brown side stairs on Outside.png).
Drawn at 16x16 and doubled to 32x32, transparent where the water shows through.
Two new rows at the end of the tileset (tile ids 5192-5207):
  row 1: walkway E-W (middle, left end, right end), walkway N-S (middle, top end, bottom end),
         crate landing, crate landing with legs
  row 2: shadow under an E-W walkway (middle, left leg, right leg, both legs), shadow under a
         N-S walkway's end, and three spares (blank)
Usage: python3 tools/sprites/gym_docks.py game"""
import os, sys
from PIL import Image

GAP, DARK, MID, FACE, LIGHT, HI, NAIL = (58, 44, 27), (88, 67, 41), (116, 86, 50), (152, 112, 64), (197, 155, 106), (220, 182, 132), (236, 210, 168)
SHADOW = (40, 48, 72, 150)
T = 16

def blank():
    return Image.new("RGBA", (T, T), (0, 0, 0, 0))

def ew(left=False, right=False):
    """walkway running east-west: four planks side by side"""
    t = blank(); p = t.load()
    for x in range(T):
        k = x % 4
        col = [GAP, HI, LIGHT, FACE][k]
        for y in range(1, T - 1):
            p[x, y] = col + (255,)
        p[x, 0] = DARK + (255,)
        p[x, T - 1] = GAP + (255,)
    for x0 in range(0, T, 4):      # nails near each end of every plank
        p[x0 + 2, 2] = NAIL + (255,); p[x0 + 2, T - 3] = NAIL + (255,)
    if left:
        for y in range(T): p[0, y] = DARK + (255,)
    if right:
        for y in range(T): p[T - 1, y] = DARK + (255,)
    return t

def ns(top=False, bottom=False):
    """walkway running north-south: planks across, with the posts showing at the sides"""
    t = blank(); p = t.load()
    for y in range(T):
        k = y % 4
        col = [GAP, HI, LIGHT, FACE][k]
        for x in range(1, T - 1):
            p[x, y] = col + (255,)
        if k == 0:                       # posts peeking out between the planks
            p[0, y] = DARK + (255,); p[T - 1, y] = DARK + (255,)
        else:
            p[0, y] = (0, 0, 0, 0); p[T - 1, y] = (0, 0, 0, 0)
    for y0 in range(0, T, 4):
        p[2, y0 + 2] = NAIL + (255,); p[T - 3, y0 + 2] = NAIL + (255,)
    if top:
        for x in range(1, T - 1): p[x, 0] = DARK + (255,)
    if bottom:
        for x in range(1, T - 1): p[x, T - 1] = GAP + (255,)
    return t

def crate():
    """the square landing where walkways meet: a framed box with diagonal boards"""
    t = blank(); p = t.load()
    for y in range(T):
        for x in range(T):
            if x in (0, T - 1) or y in (0, T - 1):
                c = DARK
            elif x in (1, T - 2) or y in (1, T - 2):
                c = MID if (x == T - 2 or y == T - 2) else HI
            else:
                c = FACE if (x + y) % 4 == 0 else LIGHT
            p[x, y] = c + (255,)
    for x, y in ((2, 2), (T - 3, 2), (2, T - 3), (T - 3, T - 3)):
        p[x, y] = NAIL + (255,)
    return t

def shadow(left_leg=False, right_leg=False, posts=False):
    """what shows below a walkway: its shadow on the water, and the legs at the ends"""
    t = blank(); p = t.load()
    for x in range(T):
        for y in range(0, 2):
            p[x, y] = SHADOW
    def leg(x0):
        for y in range(0, 3):
            for x in (x0, x0 + 1):
                p[x, y] = (DARK if y < 2 else GAP) + (255,)
    if left_leg: leg(1)
    if right_leg: leg(T - 3)
    return t

def with_legs(tile):
    t = tile.copy()
    return t

tiles_row1 = [ew(), ew(left=True), ew(right=True), ns(), ns(top=True), ns(bottom=True), crate(), crate()]
tiles_row2 = [shadow(), shadow(left_leg=True), shadow(right_leg=True), shadow(True, True), shadow(True, True), blank(), blank(), blank()]

G = os.path.join(sys.argv[1], "Graphics", "Tilesets")
path = os.path.join(G, "Gyms interior.png")
src = Image.open(path).convert("RGBA")
ROW = 601                       # the first row after the tileset's last full row (ids 5192+)
out = Image.new("RGBA", (256, (ROW + 2) * 32), (0, 0, 0, 0))
out.paste(src.crop((0, 0, 256, ROW * 32)), (0, 0))
for r, row in enumerate((tiles_row1, tiles_row2)):
    for c, t in enumerate(row):
        out.paste(t.resize((32, 32), Image.NEAREST), (c * 32, (ROW + r) * 32))
out.save(path)
print("Gyms interior: dock tiles at ids", 384 + ROW * 8, "-", 384 + (ROW + 2) * 8 - 1)
