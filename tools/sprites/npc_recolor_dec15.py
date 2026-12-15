# First-century recolor of four NPC sheets Britain sent (Dec 15): brown skin, darker hair (one dark auburn,
# one dark red-brown), and clothes in dyes people had then (undyed linen and wool, ochre, madder red,
# olive, dull indigo). Same names as she sent them, written to game/Graphics/Characters.
# Originals are kept in tools/sprites/orig/ (taken from her uploads the first time). Re-runnable.
import os, shutil
from PIL import Image

HERE = os.path.dirname(__file__)
OUT = os.path.join(HERE, "..", "..", "game/Graphics/Characters")
ORIG = os.path.join(HERE, "orig")

SKIN = {(248, 216, 184): (214, 164, 120), (240, 192, 152): (198, 138, 96), (216, 152, 112): (172, 106, 70),
        (222, 148, 115): (176, 108, 72), (224, 176, 128): (198, 138, 96), (192, 128, 104): (160, 98, 66),
        (120, 64, 64): (96, 50, 38), (123, 66, 66): (96, 50, 38)}

SHEETS = {
    "trainer_LASS": {   # near-black hair, ochre dress, linen
        (152, 96, 56): (70, 46, 34), (208, 136, 72): (104, 70, 48), (72, 48, 40): (38, 26, 22),
        (64, 168, 208): (184, 140, 70), (128, 200, 224): (214, 176, 108), (64, 104, 160): (140, 100, 50),
        (64, 72, 112): (92, 64, 36), (168, 176, 192): (200, 186, 156), (248, 248, 248): (232, 222, 196)},
    "trainer_SWIMMER2_F": {   # dark auburn hair, linen tunic, madder trim
        (208, 152, 72): (128, 62, 40), (232, 200, 120): (160, 88, 56), (144, 96, 72): (92, 44, 32),
        (80, 40, 40): (56, 26, 22), (232, 232, 248): (214, 200, 168), (232, 104, 104): (176, 76, 60),
        (168, 80, 88): (128, 52, 44), (64, 96, 176): (110, 90, 64), (56, 64, 112): (76, 60, 44)},
    "trainer_TUBER_M": {   # dark brown hair, olive wool tunic
        (128, 96, 64): (74, 52, 38), (88, 64, 64): (46, 32, 28), (104, 128, 208): (120, 128, 80),
        (56, 88, 152): (88, 96, 58), (40, 48, 96): (58, 62, 40), (255, 255, 255): (196, 190, 154)},
    "NPC_ProfBirch": {   # dark red-brown hair, linen cloak over a madder-red tunic
        (148, 58, 41): (104, 48, 32), (206, 99, 74): (140, 72, 48), (82, 16, 0): (58, 22, 12),
        (255, 253, 253): (236, 226, 200), (206, 206, 222): (206, 190, 160), (156, 156, 189): (160, 140, 110),
        (74, 74, 123): (98, 80, 60), (136, 144, 144): (150, 70, 50), (214, 214, 214): (190, 110, 80),
        (72, 72, 88): (90, 40, 30), (255, 255, 255): (236, 226, 200)},
}
UPLOADS = {"trainer_LASS": "f01e8a5b-image.png", "trainer_SWIMMER2_F": "75d24b68-image.png",
           "trainer_TUBER_M": "582edaf8-image.png", "NPC_ProfBirch": "015eb2cb-image.png"}

for name, cmap in SHEETS.items():
    src = os.path.join(ORIG, name + ".png")
    if not os.path.exists(src):
        shutil.copy(os.path.join("/mnt/user-data/uploads", UPLOADS[name]), src)
    im = Image.open(src).convert("RGBA")
    px = im.load(); left = set()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0: continue
            c = (r, g, b)
            n = cmap.get(c) or SKIN.get(c)
            if n: px[x, y] = n + (a,)
            elif c not in {(0, 0, 0), (16, 16, 16)}: left.add(c)
    im.save(os.path.join(OUT, name + ".png"))
    print(name, "unchanged colors:", sorted(left))
