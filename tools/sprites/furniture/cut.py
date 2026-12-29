# Britain's ChatGPT furniture sheet (Dec 29) -> 16px-art objects on a 16x16 grid, then doubled to game scale.
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
src = Image.open('src.png').convert('RGB'); im = np.array(src).astype(int)
r, g, b = im[:, :, 0], im[:, :, 1], im[:, :, 2]
bg = (r > 150) & (b > 150) & (r - g > 90) & (b - g > 90)   # magenta, and edge pixels blended with it
# fill the background with the nearest drawn color so shrinking never mixes in magenta
# edge pixels ChatGPT blended with the magenta (dark purple with almost no green) take the nearest clean color
mn = np.minimum(r, b)
tainted = ~bg & (g < 0.45 * mn) & (mn > 45)
_, (iy, ix) = ndimage.distance_transform_edt(bg | tainted, return_indices=True)
src = Image.fromarray(np.array(src)[iy, ix])
lab, n = ndimage.label(ndimage.binary_dilation(~bg, iterations=12))
boxes = []
for s in ndimage.find_objects(lab):
    if (s[0].stop - s[0].start) * (s[1].stop - s[1].start) < 800: continue
    boxes.append((s[1].start + 12, s[0].start + 12, s[1].stop - 12, s[0].stop - 12))
rows = [[], [], [], []]
for b in boxes: rows[min(3, int(((b[1] + b[3]) / 2) // 280))].append(b)
order = [b for r in rows for b in sorted(r)]
# name, art width (the drawing is scaled so its width is this many pixels)
ITEMS = [("dining couch", 32), ("corner couch", 32), ("dining table", 32), ("bronze lamp stand", 14), ("clay lamp", 12), ("stone water jar", 16),
         ("amphora", 16), ("dish shelf", 30), ("clothes chest", 30), ("bed", 28), ("rug", 48), ("mosaic tile", 16),
         ("stool", 13), ("floor cushion", 16), ("loom", 32), ("grinding stone", 15), ("basket", 15), ("rolled mat", 16),
         ("flat mat", 32), ("tools", 16), ("potted plant", 16), ("scroll jar", 12)]
assert len(order) == len(ITEMS), len(order)
def shrink(box, w):
    x0, y0, x1, y1 = box
    crop = src.crop(box); mask = Image.fromarray((~bg[y0:y1, x0:x1]).astype(np.uint8) * 255)
    h = max(1, round((y1 - y0) * w / (x1 - x0)))
    if w == 16 and h in (15, 16, 17): h = 16
    # colors from the drawing itself, so the small version keeps its palette
    q = crop.quantize(colors=20, method=Image.Quantize.MEDIANCUT)
    small = crop.resize((w, h), Image.BOX).quantize(palette=q, dither=Image.Dither.NONE).convert('RGBA')
    a = mask.resize((w, h), Image.BOX).point(lambda v: 255 if v > 110 else 0)
    small.putalpha(a)
    return small
objs = []
for (name, w), box in zip(ITEMS, order):
    o = shrink(box, w)
    tw, th = -(-o.width // 16), -(-o.height // 16)
    cell = Image.new('RGBA', (tw * 16, th * 16), (0, 0, 0, 0))
    cell.alpha_composite(o, ((tw * 16 - o.width) // 2, th * 16 - o.height))   # bottom-centered in its tiles
    objs.append((name, cell))
# pack into 8 tiles across (shelf packing, in the drawing's order)
W = 8; grid = []; placed = []
def fits(x, y, tw, th): return x + tw <= W and all((gx, gy) not in grid for gx in range(x, x + tw) for gy in range(y, y + th))
for name, c in objs:
    tw, th = c.width // 16, c.height // 16; y = 0
    while True:
        spot = next((x for x in range(W) if fits(x, y, tw, th)), None)
        if spot is not None: break
        y += 1
    grid += [(gx, gy) for gx in range(spot, spot + tw) for gy in range(y, y + th)]
    placed.append((name, c, spot, y))
H = max(gy for _, gy in grid) + 1
sheet = Image.new('RGBA', (W * 16, H * 16), (0, 0, 0, 0))
for name, c, x, y in placed: sheet.alpha_composite(c, (x * 16, y * 16))
sheet.save('furniture16.png'); sheet.resize((W * 32, H * 32), Image.NEAREST).save('furniture_game.png')
# inspection view: 4x, checker background, tile grid, numbers
Z = 4; v = Image.new('RGBA', (W * 16 * Z, H * 16 * Z))
d = ImageDraw.Draw(v)
for ty in range(H * 2):
    for tx in range(W * 2): d.rectangle((tx * 8 * Z, ty * 8 * Z, tx * 8 * Z + 8 * Z - 1, ty * 8 * Z + 8 * Z - 1), fill=(200, 190, 160) if (tx + ty) % 2 else (215, 205, 175))
v.alpha_composite(sheet.resize(v.size, Image.NEAREST))
for gx in range(W + 1): d.line((gx * 16 * Z, 0, gx * 16 * Z, H * 16 * Z), fill=(90, 70, 60), width=1)
for gy in range(H + 1): d.line((0, gy * 16 * Z, W * 16 * Z, gy * 16 * Z), fill=(90, 70, 60), width=1)
for i, (name, c, x, y) in enumerate(placed):
    d.rectangle((x * 16 * Z + 1, y * 16 * Z + 1, x * 16 * Z + 15, y * 16 * Z + 11), fill=(0, 0, 0)); d.text((x * 16 * Z + 3, y * 16 * Z), str(i + 1), fill=(255, 255, 0))
v.save('furniture_inspect.png')
for i, (name, c, x, y) in enumerate(placed): print(i + 1, name, f"{c.width}x{c.height}", "tile", x, y)
print("sheet", sheet.size)
