# Britain's ChatGPT walls + floors for the ten Tiberias houses (Dec 29) -> clean 16px tiles that repeat.
# Walls: shrunk, the fake tile lines ChatGPT drew are taken out, then one 16-wide column (repeats sideways).
# Floors: the two mosaics are folded to their exact repeat; stone and dirt floors are redrawn on a
# wrap-around 32x32 grid in the colors ChatGPT used, so no seams show.
import numpy as np
from PIL import Image
from fold import fold
H = lambda s: tuple(int(s[i:i + 2], 16) for i in (1, 3, 5))
def sh(c, f): return tuple(max(0, min(255, round(v * f))) for v in c)
NAMES = ["Court official", "Chuza & Joanna", "Mint clerk", "Lamp shop", "Market hall",
         "Bath keeper", "Settler family", "Freed man", "Workers' lodging", "Garden shed"]

# ---------- walls: 32 wide (2 tiles), repeat sideways
DECOR = {1: range(0, 32), 2: range(8, 20), 4: range(7, 27), 10: range(0, 32)}   # rows kept from the drawing
def wall(k, size=32):
    a = np.array(Image.open(f'w{k}.png').convert('RGB')).astype(int)
    rng = np.random.default_rng(100 + k)
    thirds = np.stack([a[:, 0:16], a[:, 16:32], a[:, 32:48]])
    fold16 = np.median(thirds, axis=0).astype(int)          # the drawing folded to one 16-wide repeat
    inner = a[:, 3:45]
    prof = np.array([inner[r][np.argsort(inner[r].sum(1))[len(inner[r]) // 2]] for r in range(32)])   # each row's middle color
    out = np.zeros((32, size, 3), int)
    for r in range(32):
        for x in range(size):
            c = prof[r]
            if 5 <= r <= 26 and rng.random() < 0.06: c = np.array(sh(tuple(c), 0.95 if rng.random() < .6 else 1.03))
            out[r, x] = c
    rows = DECOR.get(k, [])
    for r in rows:
        line = fold16[r].copy()
        if k in (2, 4):     # the fake tile line sat on the edge columns: give them their neighbors' colors
            line[0] = line[1]; line[15] = line[14]
        for x in range(size): out[r, x] = line[x % 16]
    if k == 9:              # mud brick showing through cracked plaster, drawn on the 32-wide repeat
        brick, mortar = H('#9A6540'), H('#C49466')
        edge = sh(tuple(prof[15]), 0.82)
        hole = np.zeros((32, size), bool)
        for cx, cy, rx, ry in ((6, 19, 8, 6), (12, 23, 6, 3), (25, 14, 6, 5), (28, 20, 4, 4)):
            for y in range(8, 27):
                for x in range(-10, size + 10):
                    if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 < 1 - 0.3 * rng.random(): hole[y, x % size] = True
        for y in range(32):
            for x in range(size):
                if hole[y, x]:
                    row = y // 4; bx = (x + (4 if row % 2 else 0)) % 8
                    out[y, x] = mortar if y % 4 == 3 or bx == 7 else (sh(brick, 1.1) if y % 4 == 0 else brick)
                elif any(hole[(y + dy) % 32, (x + dx) % size] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    out[y, x] = edge
    if k == 10:             # the stone base under the planks, redrawn so it repeats
        base = stones(rng, [3, 3], 4, 7, [H('#8F8A84'), H('#A19C94'), H('#7E7A75')], H('#4E4A47'), size=size)
        out[24:30] = base[0:6]
    return Image.fromarray(out.astype(np.uint8))

# ---------- procedural floors on a torus
def stones(rng, rows, wmin, wmax, cols, mortar, size=32, light=1.06, speck=0.94):
    img = np.zeros((size, size, 3), int); y = 0
    for h in rows:
        off = rng.integers(0, size); xs = []; x = 0
        while x < size:
            w = int(rng.integers(wmin, wmax + 1))
            if size - x - w < wmin and size - x - w != 0: w = size - x
            xs.append((x, w)); x += w
        for x, w in xs:
            c = np.array(cols[rng.integers(len(cols))])
            for dy in range(h):
                for dx in range(w):
                    px = (x + dx + off) % size; py = y + dy
                    if dy == h - 1 or dx == w - 1: col = mortar
                    elif dy == 0: col = sh(c, light)
                    elif dy == h - 2 or dx == w - 2: col = sh(c, 0.97)
                    else: col = c if rng.random() > 0.06 else sh(c, speck)
                    img[py, px] = col
        y += h
    return img
def dirt(rng, shades, size=32):
    n = rng.random((size, size))
    for _ in range(2): n = (n + np.roll(n, 1, 0) + np.roll(n, -1, 0) + np.roll(n, 1, 1) + np.roll(n, -1, 1)) / 5
    q = np.digitize(n, np.quantile(n, np.linspace(0, 1, len(shades) + 1)[1:-1]))
    return np.array([[shades[v] for v in row] for row in q])
def put(img, pts, col): 
    s = img.shape[0]
    for x, y in pts: img[y % s, x % s] = col
def pebbles(rng, img, n, grey=H('#8F8A84'), hi=H('#B9B3A9'), sd=None):
    sd = sd or sh(tuple(img[0, 0]), 0.78)
    for _ in range(n):
        x, y = rng.integers(0, 32, 2)
        put(img, [(x, y), (x + 1, y)], grey); put(img, [(x, y)], hi); put(img, [(x, y + 1), (x + 1, y + 1)], sd)
def straw(rng, img, n, cols=(H('#D9A441'), H('#B98A30'))):
    for _ in range(n):
        x, y = rng.integers(0, 32, 2); c = cols[rng.integers(2)]; L = int(rng.integers(3, 5))
        d = (1, 1) if rng.random() < .5 else (1, -1)
        put(img, [(x + i * d[0], y + i * d[1]) for i in range(L)], c)
        if rng.random() < .5: put(img, [(x + i, y + L - 1 - i) for i in range(L)], c)   # crossed straws
def flat_stone(rng, img, n, c=H('#C9A97A')):
    for _ in range(n):
        x, y = rng.integers(0, 32, 2)
        for dy in range(3):
            for dx in range(5 if dy == 1 else 3):
                put(img, [(x + dx - (1 if dy == 1 else 0), y + dy)], sh(c, 1.08) if dy == 0 else c)
        put(img, [(x + i, y + 3) for i in range(3)], sh(tuple(img[(y + 4) % 32, x % 32]), 0.8))
def squares(rng, cols, line, size=32, cell=16):
    img = np.zeros((size, size, 3), int)
    for ty in range(0, size, cell):
        for tx in range(0, size, cell):
            c = cols[rng.integers(len(cols))]
            for y in range(cell):
                for x in range(cell):
                    col = line if (x == cell - 1 or y == cell - 1) else (sh(c, 1.04) if (x == 0 or y == 0) else c)
                    if col is c and rng.random() < .05: col = sh(c, .96)
                    img[ty + y, tx + x] = col
    return img
def mosaic(box, Px, Py):
    _, t = fold(*box, Px, Py)
    t = Image.fromarray(np.clip(t, 0, 255).astype(np.uint8))
    q = t.quantize(colors=5, method=Image.Quantize.MEDIANCUT).convert('RGB')
    return np.tile(np.array(q), (2, 2, 1))

def floors():
    F = {}
    dk, cr = H('#3A3634'), H('#E9DFC4')
    t = np.zeros((16, 16, 3), int)
    for y in range(16):
        for x in range(16):
            d = abs(x - 7.5) + abs(y - 7.5); dc = min(abs(x - 7.5), 8 - abs(x - 7.5) if False else 99)
            dcorner = min(abs(((x + 8) % 16) - 7.5) + abs(((y + 8) % 16) - 7.5), 99)
            t[y, x] = dk if (4.5 <= d < 6.6) or d < 2 or dcorner < 2.6 else cr
    F[1] = np.tile(t, (2, 2, 1))
    F[2] = mosaic((338, 247, 600, 472), 89.5, 97.5)
    r = np.random.default_rng(3); F[3] = stones(r, [5, 6, 5, 5, 6, 5], 5, 9, [H('#E9CFA3'), H('#EDD5AA'), H('#E3C79C')], H('#CDAE84'))
    r = np.random.default_rng(4); F[4] = stones(r, [9, 12, 11], 8, 14, [H('#CCA678'), H('#DFBC89'), H('#D0AC7C'), H('#C29E72')], H('#9E7862'))
    r = np.random.default_rng(5); F[5] = stones(r, [10, 11, 11], 11, 18, [H('#C9B090'), H('#CFB695'), H('#C6AC8D')], H('#AA897D'))
    r = np.random.default_rng(6); F[6] = squares(r, [H('#F0D9B0'), H('#F2DCB4'), H('#EDD5AC')], H('#E1C59A'))
    dshade = [H('#A57043'), H('#AD7646'), H('#B17B49'), H('#B47E4B')]
    r = np.random.default_rng(7); F[7] = dirt(r, dshade); flat_stone(r, F[7], 2); pebbles(r, F[7], 3)
    r = np.random.default_rng(8); F[8] = dirt(r, dshade); pebbles(r, F[8], 6)
    r = np.random.default_rng(9); F[9] = dirt(r, [H('#9C693E'), H('#A26F40'), H('#AC7643'), H('#B07A45')]); straw(r, F[9], 9); pebbles(r, F[9], 2)
    r = np.random.default_rng(10); F[10] = dirt(r, [H('#96653B'), H('#9C6A3E'), H('#A16C40'), H('#A57041')]); straw(r, F[10], 5); pebbles(r, F[10], 4)
    return {k: Image.fromarray(v.astype(np.uint8)) for k, v in F.items()}

W = {k: wall(k) for k in range(1, 11)}; F = floors()
# sheet: 8 tiles wide; each 2-row band holds two houses (wall column + 2x2 floor each)
sheet = Image.new('RGBA', (128, 5 * 32), (0, 0, 0, 0))
for i, k in enumerate(range(1, 11)):
    bx = (i % 2) * 64; by = (i // 2) * 32
    sheet.paste(W[k], (bx, by)); sheet.paste(F[k], (bx + 32, by))
sheet.save('walls16.png'); sheet.resize((256, 320), Image.NEAREST).save('walls_game.png')
# inspection: each house as a small room (wall 6 tiles across, floor 6x4)
rooms = Image.new('RGB', (5 * 104, 2 * 104), (40, 30, 28))
for i, k in enumerate(range(1, 11)):
    room = Image.new('RGB', (96, 96))
    for x in range(0, 96, 32): room.paste(W[k], (x, 0))
    for y in range(32, 96, 32):
        for x in range(0, 96, 32): room.paste(F[k], (x, y))
    rooms.paste(room, ((i % 5) * 104 + 4, (i // 5) * 104 + 4))
rooms.resize((rooms.width * 3, rooms.height * 3), Image.NEAREST).save('walls_rooms.png')
