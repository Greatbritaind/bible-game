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
}
for f in sorted(os.listdir(SRC)):
    if not f.endswith(".png"): continue
    n = f[:-4]; side, gw, gh, colors, sample, sat = SET.get(n, ("center", 128, 96, 24, Image.BOX, 1.2))
    im = Image.open(os.path.join(SRC, f)).convert("RGB"); w, h = im.size
    if w * 3 > h * 4:
        nw = h * 4 // 3; x = 0 if side == "left" else (w - nw) // 2; im = im.crop((x, 0, x + nw, h))
    elif w * 3 < h * 4:
        nh = w * 3 // 4; y = (h - nh) // 2; im = im.crop((0, y, w, y + nh))
    im = ImageEnhance.Color(im).enhance(sat)
    small = im.resize((gw, gh), sample).quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    small.resize((512, 384), Image.NEAREST).save(os.path.join(OUT, n + ".png"))
    print(n, f"{gw}x{gh} grid, {colors} colors")
