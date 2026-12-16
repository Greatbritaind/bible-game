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
FLIP = {"nazareth_caves"}   # mirrored left-right (Britain, Dec 15)
for f in sorted(os.listdir(SRC)):
    if not f.endswith(".png"): continue
    n = f[:-4]; side, gw, gh, colors, sample, sat = SET.get(n, ("center", 128, 96, 24, Image.BOX, 1.2))
    im = Image.open(os.path.join(SRC, f)).convert("RGB"); w, h = im.size
    if w * 3 > h * 4:
        nw = h * 4 // 3; x = 0 if side == "left" else (w - nw) // 2; im = im.crop((x, 0, x + nw, h))
    elif w * 3 < h * 4:
        nh = w * 3 // 4; y = side if isinstance(side, int) else (h - nh) // 2; im = im.crop((0, y, w, y + nh))
    im = ImageEnhance.Color(im).enhance(sat)
    small = im.resize((gw, gh), sample)
    if n == "zealot_hideout":   # keep the rebels' red cloth red (averaging turns it brown)
        px = small.load()
        for yy in range(52, 68):        # only around the cloth on its stake
            for xx in range(80, 96):
                r, g, b = px[xx, yy]
                if r - g > 28 and r - b > 22: px[xx, yy] = (min(255, int(r * 1.35)), int(g * 0.55), int(b * 0.55))
    if n == "tabor_trail":       # the red wildflowers turn brown when averaged: push them back to red
        px = small.load()
        for yy in range(gh):
            for xx in range(gw):
                r, g, b = px[xx, yy]
                if r > 120 and g < r * 0.56 and b < r * 0.5: px[xx, yy] = (min(255, int(r * 1.3)), int(g * 0.6), int(b * 0.5))   # flowers, not brown trunks
    small = small.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    if n in FLIP: small = small.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    small.resize((512, 384), Image.NEAREST).save(os.path.join(OUT, n + ".png"))
    print(n, f"{gw}x{gh} grid, {colors} colors")
