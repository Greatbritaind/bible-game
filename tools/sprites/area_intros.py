# Area intro pictures (Dec 15): each source picture in tools/sprites/area_src/ is cropped to 4:3, snapped to a
# 256x192 pixel grid (nearest sampling keeps the art's own colors) with at most 64 colors, then doubled with NEAREST to 512x384 (crisp 2x2 pixels, like the tiles).
# Output: game/Graphics/Pictures/Areas/<name>.png. Re-runnable.
import os
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "area_src"); OUT = os.path.join(HERE, "..", "..", "game/Graphics/Pictures/Areas")
ANCHOR = {"arbel_forest": "left"}     # which side to keep when cropping a wide picture (the name goes top-left)
for f in sorted(os.listdir(SRC)):
    if not f.endswith(".png"): continue
    n = f[:-4]; im = Image.open(os.path.join(SRC, f)).convert("RGB")
    w, h = im.size
    if w * 3 > h * 4:   # too wide: crop to 4:3
        nw = h * 4 // 3; x = 0 if ANCHOR.get(n) == "left" else (w - nw) // 2
        im = im.crop((x, 0, x + nw, h))
    elif w * 3 < h * 4:
        nh = w * 3 // 4; im = im.crop((0, 0, w, nh))
    small = im.resize((256, 192), Image.NEAREST).quantize(colors=64, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).convert("RGB")
    small.resize((512, 384), Image.NEAREST).save(os.path.join(OUT, n + ".png"))
    print(n, "->", os.path.join("Graphics/Pictures/Areas", n + ".png"))
