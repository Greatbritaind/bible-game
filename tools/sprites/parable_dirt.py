# Parable of the sower (Mark 4:3-8): three versions of every good-dirt piece (Outside.png cols 0-4,
# rows 77-81: the patch pieces plus the half-tile-shifted set) added at the bottom of Outside.png,
# each a 5x5 block in the same layout: rocky rows 663-667, thorny 668-672, sandy 673-677.
# Only the inside of the patch changes; the edge and shape stay pixel-for-pixel the same.
# Each decoration stays inside one 32x32 piece, so any top/middle/bottom mix still lines up.
# Run on the ORIGINAL sheet (tools/sprites/orig/Outside_before_parable.png); writes Outside.png.
import random
from PIL import Image
SRC = 'tools/sprites/orig/Outside_before_parable.png'
im = Image.open(SRC).convert('RGBA')
block = im.crop((0, 77 * 32, 5 * 32, 82 * 32))            # 160 x 160
BASE, DARK, OUT, LIGHT = (131, 87, 52), (105, 66, 39), (70, 38, 13), (158, 105, 63)
SOIL = {BASE, DARK, LIGHT}

def inner(img):
    """pixels of soil that are at least 2 px from the patch edge and 1 px from a piece edge"""
    px = img.load(); W, H = img.size; ok = set()
    for y in range(H):
        for x in range(W):
            if px[x, y][3] and px[x, y][:3] in SOIL:
                if all(0 <= x + dx < W and 0 <= y + dy < H and px[x + dx, y + dy][3] and px[x + dx, y + dy][:3] != OUT
                       for dx in (-2, -1, 0, 1, 2) for dy in (-2, -1, 0, 1, 2)):
                    ok.add((x, y))
    return ok

def fits(ok, x0, y0, cells):
    tx, ty = x0 // 32, y0 // 32
    for dx, dy in cells:
        x, y = x0 + dx, y0 + dy
        if (x, y) not in ok or x // 32 != tx or y // 32 != ty or x % 32 in (0, 31) or y % 32 in (0, 31):
            return False
    return True

def stamp(img, ok, rnd, shape, tries, count):
    """shape: list of (dx, dy, color); placed count times where it fits, not overlapping"""
    px = img.load(); used = set(); placed = 0
    cells = [(dx, dy) for dx, dy, _ in shape]
    for _ in range(tries):
        if placed >= count: break
        x0, y0 = rnd.randrange(img.width), rnd.randrange(img.height)
        if not fits(ok, x0, y0, cells): continue
        ring = {(x0 + dx + a, y0 + dy + b) for dx, dy in cells for a in (-1, 0, 1) for b in (-1, 0, 1)}
        if ring & used: continue
        for dx, dy, c in shape:
            px[x0 + dx, y0 + dy] = c + (255,)
        used |= ring; placed += 1
    return placed

def recolor(img, mapping):
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            c = px[x, y]
            if c[3] and c[:3] in mapping: px[x, y] = mapping[c[:3]] + (255,)

# ---- hand-drawn pixel stamps ("." = leave the dirt)
def grid(rows, pal):
    return [(x, y, pal[ch]) for y, r in enumerate(rows) for x, ch in enumerate(r) if ch != "."]
STONE = {"L": (184, 180, 172), "M": (140, 136, 128), "D": (92, 88, 84), "s": DARK}
stone_big = grid([".LLM.", "LLMMD", "MMMDD", ".DDD.", "..ss."], STONE)
stone_mid = grid([".LM.", "LMMD", ".DD.", ".ss."], STONE)
stone_small = grid(["LM", "MD", "s."], STONE)
WILT = {"w": (172, 160, 76), "W": (122, 110, 50)}
wilted = grid(["ww.", "..w", ".W.", ".W."], WILT)
wilted2 = grid([".ww", "w..", ".W.", ".W."], WILT)
BR = {"B": (58, 42, 22), "b": (96, 72, 34), "t": (160, 132, 78)}
bramble = grid(["t...t...t", ".B.bB.B..", "..BBbBB.t", "tbB.B.bB.", "..BbBBb..", ".B..B..Bt", "t...b...."], BR)
bramble2 = grid([".t..t.", "tBbB..", ".bBBbt", "tB.bB.", ".B..Bt", "t..t.."], BR)
WEED = {"y": (182, 158, 90), "Y": (140, 118, 62)}
weed = grid(["y.y.y", ".yYy.", "..Y..", "..Y.."], WEED)
GR = {"g": (126, 168, 74), "G": (84, 124, 50)}
sprout = grid(["g.g", ".G.", ".G."], GR)
SEED = {"S": (98, 64, 30), "s": (150, 108, 58)}
seed = grid(["Ss"], SEED)
seed2 = grid(["S", "s"], SEED)

def rocky():
    img = block.copy(); rnd = random.Random(4)
    recolor(img, {DARK: BASE})                       # a thin layer of soil: the dark clods are gone
    ok = inner(img)
    stamp(img, ok, rnd, stone_big, 15000, 30)
    stamp(img, ok, rnd, stone_mid, 15000, 30)
    stamp(img, ok, rnd, stone_small, 15000, 30)
    stamp(img, ok, rnd, wilted, 15000, 8)
    stamp(img, ok, rnd, wilted2, 15000, 7)
    return img

def thorny():
    img = block.copy(); rnd = random.Random(7)
    ok = inner(img)
    stamp(img, ok, rnd, sprout, 15000, 12)             # sprouts first, then thorns crowd round them
    stamp(img, ok, rnd, bramble, 20000, 25)
    stamp(img, ok, rnd, bramble2, 20000, 25)
    stamp(img, ok, rnd, weed, 20000, 20)
    return img

def sandy():
    img = block.copy(); rnd = random.Random(3)
    ok = inner(img)                                  # (found before the recolor)
    recolor(img, {BASE: (196, 160, 104), DARK: (176, 140, 88), LIGHT: (214, 182, 126), OUT: (122, 86, 46)})
    stamp(img, ok, rnd, seed, 15000, 30)
    stamp(img, ok, rnd, seed2, 15000, 25)
    return img

ROW0 = im.height // 32
out = Image.new('RGBA', (im.width, im.height + 15 * 32)); out.paste(im, (0, 0))
for k, make in enumerate([rocky, thorny, sandy]):
    out.paste(make(), (0, (ROW0 + 5 * k) * 32))
out.save('game/Graphics/Tilesets/Outside.png')
print("rocky rows", ROW0, "| thorny", ROW0 + 5, "| sandy", ROW0 + 10, "(cols 0-4 each)")
