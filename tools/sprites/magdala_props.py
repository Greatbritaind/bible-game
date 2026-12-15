# Magdala interior props (Dec 15), drawn at 16x16 and doubled with NEAREST, pasted into
# Interior General (tileset 3) in empty rows:
#   ritual bath pool, 4 wide x 3 tall: cols 0-3, rows 294-296 (ids 2736..2739, 2744.., 2752..)
#   the Magdala Stone (block with a carved seven-branched lampstand): col 5, row 294 (id 2741)
# Re-runnable: always starts from tools/sprites/orig/Interior General_before_magdala.png.
import os, shutil
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
TS = os.path.join(ROOT, "game/Graphics/Tilesets/Interior General.png")
ORIG = os.path.join(os.path.dirname(__file__), "orig/Interior General_before_magdala.png")
if not os.path.exists(ORIG):
    shutil.copy(TS, ORIG)

O = (52, 50, 48, 255)        # outline
RL = (190, 186, 178, 255)    # rim light
RM = (160, 156, 148, 255)    # rim mid
RD = (122, 118, 112, 255)    # rim shadow
S1 = (176, 172, 164, 255)    # top step (dry)
S2 = (150, 146, 140, 255)    # second step
S3 = (112, 132, 146, 255)    # third step, under water
SE = (96, 92, 88, 255)       # step edge shadow
W1 = (70, 116, 160, 255)     # water deep
W2 = (92, 140, 184, 255)     # water
W3 = (150, 190, 218, 255)    # ripple light

# ---- pool, 64 x 48 at 16px
pool = Image.new("RGBA", (64, 48), (0, 0, 0, 0))
px = pool.load()
for y in range(48):
    for x in range(64):
        if x == 0 or y == 0 or x == 63 or y == 47:
            px[x, y] = O
        elif x <= 3 or y <= 3 or x >= 60 or y >= 44:
            c = RL if (y <= 3 or x <= 3) else RD
            if (x + y) % 7 == 0: c = RM
            px[x, y] = c
        elif x == 4 or y == 4 or x == 59 or y == 43:
            px[x, y] = O
        else:
            if y <= 10:   c = S1 if y < 10 else SE
            elif y <= 16: c = S2 if y < 16 else SE
            elif y <= 21: c = S3 if y < 21 else (60, 96, 130, 255)
            else:
                c = W1 if y >= 36 else W2
                if (y in (26, 33, 40)) and ((x + y * 3) % 11) < 4: c = W3
            px[x, y] = c

# ---- the Magdala Stone, 16 x 16
G = {".": None, "#": O, "T": (182, 176, 162, 255), "t": (150, 144, 132, 255),
     "F": (160, 154, 140, 255), "d": (86, 80, 72, 255)}
rows = [
    "................",
    "................",
    "################",
    "#TTTTTTTTTTTTTT#",
    "#TTTTTTTTTTTTTT#",
    "#tttttttttttttt#",
    "#FFFFFFFFFFFFFF#",
    "#FdFdFdFdFdFdFd#",
    "#FdFdFdFdFdFdFd#",
    "#FdFdFdddddFdFd#",
    "#FdFdddddddddFd#",
    "#Fddddddddddddd#",
    "#FFFFFFFdFFFFFF#",
    "#FFFFFdddddFFFF#",
    "#FFFFFFFFFFFFFF#",
    "################",
]
stone = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
for y, r in enumerate(rows):
    for x, ch in enumerate(r):
        if G[ch]: stone.putpixel((x, y), G[ch])

ts = Image.open(ORIG).convert("RGBA")
up = lambda im: im.resize((im.width * 2, im.height * 2), Image.NEAREST)
def put(im, col, row):
    ts.paste(Image.new("RGBA", im.size, (0, 0, 0, 0)), (col * 32, row * 32))
    ts.alpha_composite(im, (col * 32, row * 32))
put(up(pool), 0, 294)
put(up(stone), 5, 294)
ts.save(TS)
print("pool at cols 0-3 rows 294-296; stone at col 5 row 294")
