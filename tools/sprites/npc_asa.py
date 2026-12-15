# Asa the Salt Master's overworld sprite (Dec 15): an older fisherman, recolored from Wattson
# (tools/sprites/orig/trainer_LEADER_Wattson.png). Brown skin, salt-white hair and beard, a weathered wool
# robe, and a plum sash for his Poison type. (Britain first sent Brawly, then picked Wattson instead.)
import os
from PIL import Image
HERE = os.path.dirname(__file__)
SRC = os.path.join(HERE, "orig/trainer_LEADER_Wattson.png")
OUT = os.path.join(HERE, "..", "..", "game/Graphics/Characters/NPC Asa.png")
MAP = {
    # skin
    (248, 216, 184): (214, 164, 120), (240, 192, 152): (198, 138, 96), (216, 152, 112): (172, 106, 70), (120, 64, 64): (96, 50, 38),
    # hair and beard: salt white, a little warm
    (255, 253, 253): (240, 236, 226), (192, 200, 216): (196, 192, 182), (136, 144, 144): (140, 136, 128), (72, 72, 88): (78, 72, 66),
    # robe: weathered wool
    (156, 99, 74): (128, 96, 70), (107, 49, 49): (92, 64, 46), (49, 0, 25): (44, 28, 22),
    # belt -> plum sash
    (222, 156, 16): (124, 66, 120), (255, 214, 33): (156, 96, 150), (107, 58, 8): (84, 40, 82),
}
im = Image.open(SRC).convert("RGBA"); px = im.load(); left = set()
for y in range(im.height):
    for x in range(im.width):
        r, g, b, a = px[x, y]
        if a == 0: continue
        n = MAP.get((r, g, b))
        if n: px[x, y] = n + (a,)
        elif (r, g, b) != (0, 0, 0): left.add((r, g, b))
im.save(OUT); print("wrote NPC Asa.png; unchanged:", sorted(left))
