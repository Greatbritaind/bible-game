# First-century recolors, batch 2 (Dec 15): the 14 sprites Britain picked on the NPC sprite sort page.
# Brown skin, darker hair, clothes in period dyes (linen, wool browns, ochre, madder, olive, dull indigo).
# Writes previews to OUT (default /home/claude/work/rc/after); with --install, writes the approved ones
# (named on the command line) into game/Graphics/Characters, keeping the originals in tools/sprites/orig/.
import os, sys, shutil
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
CHARS = os.path.join(HERE, "..", "..", "game/Graphics/Characters")
ORIG = os.path.join(HERE, "orig")

SKIN = {(248, 216, 184): (214, 164, 120), (240, 192, 152): (198, 138, 96), (216, 152, 112): (172, 106, 70), (120, 64, 64): (96, 50, 38),
        (255, 214, 181): (214, 164, 120), (247, 189, 148): (198, 138, 96), (222, 148, 115): (172, 106, 70), (123, 66, 66): (96, 50, 38),
        (222, 148, 115): (172, 106, 70)}
DARK = {(248, 216, 184): (190, 136, 96), (240, 192, 152): (168, 112, 74), (216, 152, 112): (140, 84, 52), (120, 64, 64): (80, 40, 30),
        (255, 214, 181): (190, 136, 96), (247, 189, 148): (168, 112, 74), (222, 148, 115): (140, 84, 52), (123, 66, 66): (80, 40, 30)}
OLIVE_HAIR_BLACK = {(200, 176, 104): (84, 62, 46), (120, 112, 64): (54, 40, 32), (56, 56, 24): (30, 22, 18),
                    (123, 115, 66): (54, 40, 32), (58, 58, 25): (30, 22, 18)}
OLIVE_HAIR_BROWN = {(200, 176, 104): (122, 84, 54), (120, 112, 64): (86, 58, 38), (56, 56, 24): (48, 32, 22),
                    (123, 115, 66): (86, 58, 38), (58, 58, 25): (48, 32, 22)}
GREY_TO_BROWN = {(192, 200, 216): (168, 140, 104), (136, 144, 144): (124, 98, 70), (72, 72, 88): (70, 52, 40),
                 (197, 197, 214): (168, 140, 104), (140, 140, 148): (124, 98, 70), (74, 74, 90): (70, 52, 40)}
GREY_TO_LINEN = {(192, 200, 216): (206, 190, 156), (136, 144, 144): (160, 140, 108), (72, 72, 88): (96, 78, 58),
                 (197, 197, 214): (206, 190, 156), (140, 140, 148): (160, 140, 108), (74, 74, 90): (96, 78, 58)}
WHITE_LINEN = {(255, 255, 255): (232, 222, 196)}
RED_MADDER = {(224, 112, 80): (168, 74, 56), (144, 64, 40): (118, 48, 38), (80, 16, 0): (64, 24, 18)}
RED_OCHRE = {(224, 112, 80): (190, 142, 70), (144, 64, 40): (140, 98, 48), (80, 16, 0): (84, 56, 28)}
RED_OLIVE = {(224, 112, 80): (128, 128, 76), (144, 64, 40): (92, 94, 56), (80, 16, 0): (56, 58, 36)}

def M(*ds):
    out = {}
    for d in ds: out.update(d)
    return out

# name: (label, everywhere map, top-of-frame map, bottom-of-frame map, split row)
SPRITES = {
    "NPC 02": ("Boy: dark hair, linen tunic, brown wool", M(SKIN, OLIVE_HAIR_BLACK, WHITE_LINEN, RED_MADDER), {}, GREY_TO_BROWN, 26),
    "NPC 04": ("Girl: brown hair, madder dress, linen apron", M(SKIN, OLIVE_HAIR_BROWN, WHITE_LINEN, RED_MADDER, GREY_TO_LINEN), {}, {}, 26),
    "NPC 06": ("Man: dark hair, linen tunic, brown wool", M(DARK, OLIVE_HAIR_BLACK, WHITE_LINEN, RED_OLIVE, {(80, 16, 0): (56, 58, 36)}, GREY_TO_BROWN), {}, {}, 26),
    "NPC 11": ("Old woman: grey hair, dull indigo shawl", M(DARK, {(208, 112, 128): (88, 98, 132), (136, 64, 80): (62, 70, 100), (248, 168, 176): (120, 130, 160)}),
               {(192, 200, 216): (204, 198, 186), (136, 144, 144): (150, 144, 134), (72, 72, 88): (88, 82, 76), (56, 56, 72): (62, 56, 52)},
               {(192, 200, 216): (206, 190, 156), (136, 144, 144): (160, 140, 108), (72, 72, 88): (96, 78, 58), (56, 56, 72): (62, 56, 52)}, 22),
    "NPC 13": ("Man: black hair and beard, linen tunic, brown wool", M(DARK, WHITE_LINEN, {(58, 58, 25): (30, 22, 18)}),
               {(74, 74, 90): (36, 28, 24), (140, 140, 148): (70, 56, 46), (197, 197, 214): (110, 92, 76)}, GREY_TO_BROWN, 24),
    "NPC 17": ("Man: dark brown hair, ochre tunic", M(SKIN, OLIVE_HAIR_BROWN, RED_MADDER, {(255, 255, 255): (214, 176, 108), (192, 200, 216): (190, 142, 70),
               (136, 144, 144): (140, 98, 48), (72, 72, 88): (84, 56, 28)}), {}, {}, 26),
    "NPC 21": ("Man: black hair, olive wool", M(DARK, {(200, 176, 104): (128, 128, 76), (120, 112, 64): (92, 94, 56), (56, 56, 24): (56, 58, 36)}),
               {(72, 72, 88): (36, 28, 24), (136, 144, 144): (70, 56, 46), (192, 200, 216): (110, 92, 76)}, GREY_TO_BROWN, 24),
    "NPC 22": ("Woman: black hair, linen dress, madder trim", M(SKIN, OLIVE_HAIR_BLACK, WHITE_LINEN, RED_MADDER, GREY_TO_LINEN), {}, {}, 26),
    "NPC 23": ("Woman: auburn hair, linen headscarf, ochre dress", M(SKIN, {(224, 112, 80): (128, 62, 40), (144, 64, 40): (92, 44, 32), (80, 16, 0): (56, 26, 22)}),
               {(255, 255, 255): (232, 222, 196), (192, 200, 216): (200, 186, 156), (72, 72, 88): (96, 78, 58), (120, 112, 64): (96, 78, 58)},
               {(255, 255, 255): (214, 176, 108), (192, 200, 216): (190, 142, 70), (72, 72, 88): (84, 56, 28), (120, 112, 64): (84, 56, 28)}, 20),
    "trainer_BIRDKEEPER": ("Shepherd boy: black hair, olive tunic, leather belt", M(DARK, {(248, 224, 80): (84, 62, 46), (208, 176, 40): (54, 40, 32), (128, 96, 0): (30, 22, 18),
               (232, 120, 64): (128, 128, 76), (168, 64, 56): (92, 94, 56), (72, 48, 48): (60, 40, 28), (255, 0, 255): (96, 64, 40)}),
               {}, {(248, 224, 80): (140, 98, 48), (208, 176, 40): (110, 76, 44), (128, 96, 0): (70, 48, 30)}, 30),
    "trainer_CHANNELER": ("Woman: black hair, linen veil, madder skirt", M(SKIN, WHITE_LINEN, RED_MADDER, {(56, 56, 24): (30, 22, 18)}),
               {(72, 72, 88): (36, 28, 24), (136, 144, 144): (70, 56, 46), (192, 200, 216): (206, 190, 156)},
               {(72, 72, 88): (70, 52, 40), (136, 144, 144): (124, 98, 70), (192, 200, 216): (206, 190, 156)}, 26),
    "trainer_ELITEFOUR_Bruno": ("Strong man: black hair, brown wool, linen wrap", M(DARK, OLIVE_HAIR_BLACK, GREY_TO_BROWN, {(197, 197, 214): (206, 190, 156)}), {}, {}, 26),
    "trainer_ELITEFOUR_Lance": ("Man: near-black hair, indigo cloak, madder trim", M(SKIN, {(230, 107, 74): (72, 52, 40), (148, 58, 41): (44, 32, 26), (82, 16, 0): (24, 16, 12)},
               {(140, 140, 148): (82, 92, 120), (74, 74, 90): (52, 58, 82)}), {}, {}, 26),
    "trainer_ENGINEER": ("Old man: bald, grey beard, linen tunic", M(DARK, WHITE_LINEN, GREY_TO_BROWN, {(56, 56, 24): (120, 114, 106), (120, 112, 64): (176, 170, 160)}), {}, {}, 26),
}

def recolor(name):
    label, every, top, bot, split = SPRITES[name]
    src = os.path.join(ORIG, name + ".png")
    if not os.path.exists(src): shutil.copy(os.path.join(CHARS, name + ".png"), src)
    im = Image.open(src).convert("RGBA"); px = im.load(); fh = im.height // 4; left = set()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0: continue
            c = (r, g, b)
            n = (top if (y % fh) < split else bot).get(c) or every.get(c)
            if n: px[x, y] = n + (a,)
            elif c != (0, 0, 0): left.add(c)
    return im, label, left

if __name__ == "__main__":
    install = "--install" in sys.argv
    names = [a for a in sys.argv[1:] if not a.startswith("--")] or list(SPRITES)
    out = "/home/claude/work/rc/after"; os.makedirs(out, exist_ok=True)
    for n in names:
        im, label, left = recolor(n)
        im.save(os.path.join(CHARS if install else out, n + ".png"))
        print(n, "|", label, "| unchanged:", sorted(left))
