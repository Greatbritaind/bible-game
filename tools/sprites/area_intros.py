# Area intro pictures (Dec 15): each source picture in tools/sprites/area_src/ is cropped to 4:3, snapped to a
# pixel grid with a limited palette, then scaled up with NEAREST to 512x384 so every pixel is a crisp block.
# Output: game/Graphics/Pictures/Areas/<name>.png. Re-runnable.
#   grid 256x192 = 2x2 blocks (like the tiles); grid 128x96 = chunkier 4x4 blocks, less realistic.
import os
from PIL import Image, ImageEnhance
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "area_src"); OUT = os.path.join(HERE, "..", "..", "game/Graphics/Pictures/Areas")
# name: (crop side, grid w, grid h, colors, sampling, saturation)
SET = {
    "arbel_forest":   ("left",   256, 192, 64, Image.NEAREST, 1.0),
    "nazareth_caves": ("center", 128,  96, 24, Image.BOX,     1.25),   # Britain: "more pixelated, less realistic"
    "nain_tombs":     ("center", 128,  96, 24, Image.BOX,     1.15),   # second tomb door painted out (original in orig/)
    "tabor_trail":    ("center", 128,  96, 48, Image.BOX,     1.1),    # 48 colors keeps the white clouds and blue stream; flowers kept red below
    "zealot_hideout": (420,      128,  96, 40, Image.BOX,     1.3),    # tall picture: rows from y=420 (entrance + grass); holes painted out; 40 colors keeps the red cloth
}
# ---- Tabor Trail touch-ups (Britain, Dec 15): crisp two-tone flowers with yellow middles, and the stream
# carries on off to the right instead of stopping in the meadow.
def tabor_flowers_out(im):
    import cv2, numpy as np
    a = np.asarray(im).astype(np.int16); r, g, b = a[..., 0], a[..., 1], a[..., 2]
    red = (r > 140) & (g < 120) & (b < 100) & (r - g > 60)
    yel = (r > 200) & (g > 170) & (b < 110) & (abs(r - g) < 70)
    n, lab, stats, cent = cv2.connectedComponentsWithStats(red.astype(np.uint8), 8)
    flowers = [(cent[i][0], cent[i][1], stats[i][2]) for i in range(1, n) if stats[i][4] > 300]
    mask = (red | (yel & cv2.dilate(red.astype(np.uint8), np.ones((25, 25), np.uint8)).astype(bool))).astype(np.uint8)
    mask = cv2.dilate(mask, np.ones((9, 9), np.uint8))
    out = cv2.inpaint(np.asarray(im)[..., ::-1].copy(), mask * 255, 9, cv2.INPAINT_TELEA)[..., ::-1]
    return Image.fromarray(out), flowers

def tabor_touchup(small, flowers, w, h):
    from PIL import ImageDraw
    px = small.load()
    # the stream came out teal: make it the same blue as the extension
    for y in range(34, 68):
        for x in range(38, 72):
            c = px[x, y]
            if c == (79, 151, 166): px[x, y] = (66, 130, 210)
            elif c == (58, 124, 114): px[x, y] = (46, 96, 170)
    # carry the stream on to the right edge, a little wider as it comes closer
    path = [(55, 62), (60, 65), (67, 67), (74, 67), (81, 66), (88, 67), (95, 70), (103, 72), (111, 72), (119, 70), (127, 70)]
    d = ImageDraw.Draw(small)
    for i in range(len(path) - 1):
        (x0, y0), (x1, y1) = path[i], path[i + 1]
        wdt = 3 + i * 0.35
        d.line([(x0, y0 + 2), (x1, y1 + 2)], fill=(52, 92, 36), width=int(wdt + 2))     # dark bank
        d.line([(x0, y0), (x1, y1)], fill=(46, 96, 170), width=int(wdt))              # deep water
        d.line([(x0, y0 - 1), (x1, y1 - 1)], fill=(66, 130, 210), width=max(2, int(wdt) - 2))
    for x in range(58, 127, 7):                                                         # a few glints
        y = min(range(62, 76), key=lambda yy: 0 if px[x, yy] == (66, 130, 210) else 99)
        if px[x, y] in ((66, 130, 210), (46, 96, 170)): px[x, y] = (150, 200, 250)
    river = lambda x, y: px[x, y] in ((46, 96, 170), (66, 130, 210), (150, 200, 250), (52, 92, 36))
    # flowers: red petals, darker red edges, yellow middle
    R, D, Y = (222, 58, 48), (150, 30, 30), (250, 212, 64)
    big = [(0, -2, D), (-1, -1, D), (0, -1, R), (1, -1, D), (-2, 0, D), (-1, 0, R), (0, 0, Y), (1, 0, R), (2, 0, D),
           (-1, 1, D), (0, 1, R), (1, 1, D), (0, 2, D)]
    small_f = [(0, -1, R), (-1, 0, R), (0, 0, Y), (1, 0, R), (0, 1, D)]
    for cx, cy, fw in flowers:
        x, y = int(cx * 128 / w), int(cy * 96 / h)
        shape = big if fw > 45 else small_f
        if any(0 <= x + dx < 128 and 0 <= y + dy < 96 and river(x + dx, y + dy) for dx, dy, _ in shape): continue
        for dx, dy, c in shape:
            if 0 <= x + dx < 128 and 0 <= y + dy < 96: px[x + dx, y + dy] = c
    return small

FLIP = {"nazareth_caves"}   # mirrored left-right (Britain, Dec 15)
for f in sorted(os.listdir(SRC)):
    if not f.endswith(".png"): continue
    n = f[:-4]; side, gw, gh, colors, sample, sat = SET.get(n, ("center", 128, 96, 24, Image.BOX, 1.2))
    im = Image.open(os.path.join(SRC, f)).convert("RGB"); w, h = im.size
    if w * 3 > h * 4:
        nw = h * 4 // 3; x = 0 if side == "left" else (w - nw) // 2; im = im.crop((x, 0, x + nw, h))
    elif w * 3 < h * 4:
        nh = w * 3 // 4; y = side if isinstance(side, int) else (h - nh) // 2; im = im.crop((0, y, w, y + nh))
    flowers = []
    if n == "tabor_trail": im, flowers = tabor_flowers_out(im)
    im = ImageEnhance.Color(im).enhance(sat)
    small = im.resize((gw, gh), sample)
    if n == "zealot_hideout":   # keep the rebels' red cloth red (averaging turns it brown)
        px = small.load()
        for yy in range(52, 68):        # only around the cloth on its stake
            for xx in range(80, 96):
                r, g, b = px[xx, yy]
                if r - g > 28 and r - b > 22: px[xx, yy] = (min(255, int(r * 1.35)), int(g * 0.55), int(b * 0.55))
    small = small.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    if n == "tabor_trail": small = tabor_touchup(small, flowers, w=im.width, h=im.height)
    if n in FLIP: small = small.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    small.resize((512, 384), Image.NEAREST).save(os.path.join(OUT, n + ".png"))
    print(n, f"{gw}x{gh} grid, {colors} colors")
