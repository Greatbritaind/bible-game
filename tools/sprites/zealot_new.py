# Two more Zealots from sprites Britain picked (Dec 4): first-century clothes, natural hair, and the
# Zealots' red headband. Pictures are drawn at 2x, so all the work is done on 2x2 blocks.
#   Anime_NPC_16 (girl) -> "NPC Zealot Woman 2": her orange band becomes Zealot red
#   Anime_NPC_25 (guy)  -> "NPC Zealot 2": goggles off; a red band drawn the way the Zealot's is
#      (straight across the front, sloping down toward the back on the sides, knotted at the back
#      with two loose ends), taken from "NPC Zealot" and moved to fit his taller head.
# Usage: python3 tools/sprites/zealot_new.py GAME_DIR
import sys, os
from PIL import Image
G = sys.argv[1] if len(sys.argv) > 1 else 'game'
SRC = os.path.join(os.path.dirname(__file__), 'zealot_src')
FW, FH = 32, 48
Z_DARK, Z_BRIGHT = (138, 26, 32), (200, 36, 43)

def blocks(im):
    """2x picture -> logical pixel grid"""
    return [[im.getpixel((x * 2, y * 2)) for x in range(im.width // 2)] for y in range(im.height // 2)]
def unblocks(g):
    h, w = len(g), len(g[0]); im = Image.new('RGBA', (w * 2, h * 2)); px = im.load()
    for y in range(h):
        for x in range(w):
            for dy in (0, 1):
                for dx in (0, 1): px[x * 2 + dx, y * 2 + dy] = g[y][x]
    return im

# ---------------- the guy
guy = blocks(Image.open(f'{SRC}/Anime_NPC_25.png').convert('RGBA'))
zz = blocks(Image.open(f'{G}/Graphics/Characters/NPC Zealot.png').convert('RGBA'))
HAIR = {(32, 40, 88): (40, 26, 18), (48, 80, 152): (80, 52, 30), (112, 144, 208): (124, 86, 52)}
GOG = {(40, 40, 40): (62, 40, 24), (56, 56, 56): (80, 52, 30)}           # goggles -> hair
PANTS = {(40, 40, 40): (84, 73, 67), (56, 56, 56): (110, 98, 90)}         # trousers -> the Zealots' grey robe
SHIRT = {(224, 96, 128): (206, 186, 148), (240, 144, 160): (232, 216, 182), (200, 48, 40): Z_BRIGHT}
SKIN = {(216, 144, 112), (240, 184, 144), (248, 208, 176)}
EYE = (16, 16, 16)
FW2, FH2 = FW // 2, FH // 2
def top_of(g, row, fr, colors):
    for y in range(FH2):
        for x in range(FW2):
            p = g[row * FH2 + y][fr * FW2 + x]
            if p[3] and p[:3] in colors: return y
    return None
ZHAIR = {(72, 48, 24), (104, 72, 32), (88, 56, 24), (56, 32, 16), (67, 44, 20), (64, 40, 24), (138, 26, 32), (200, 36, 43)}
for row in range(4):
    for fr in range(4):
        oy, ox = row * FH2, fr * FW2
        gt = top_of(guy, row, fr, set(HAIR)); zt = top_of(zz, row, fr, ZHAIR)
        # 1) colors (head = rows above the chin; goggles there, trousers below)
        for y in range(FH2):
            for x in range(FW2):
                p = guy[oy + y][ox + x]
                if not p[3]: continue
                c = p[:3]
                if c in HAIR: c = HAIR[c]
                elif c in GOG: c = GOG[c] if y < 14 else PANTS[c]
                elif c in SHIRT: c = SHIRT[c]
                guy[oy + y][ox + x] = c + (255,)
        # 2) the band, from the Zealot's picture, moved down to his forehead
        shift = (gt - zt) + (1 if row == 3 else 2)
        for y in range(FH2):
            for x in range(FW2):
                zp = zz[oy + y][ox + x]
                if not (zp[3] and zp[:3] in (Z_DARK, Z_BRIGHT)): continue
                ty = y + shift
                if not 0 <= ty < FH2: continue
                gp = guy[oy + ty][ox + x]
                if gp[3] and (gp[:3] in SKIN or (gp[:3] == EYE[:3] and ty >= 9 and row != 3)): continue   # (not over the face)
                guy[oy + ty][ox + x] = zp[:3] + (255,)

# ---------------- the girl
girl = blocks(Image.open(f'{SRC}/Anime_NPC_16.png').convert('RGBA'))
BLUES = {(56, 96, 168), (120, 152, 208), (32, 64, 112), (8, 24, 56)}
G_HAIR = {(8, 24, 56): (24, 16, 12), (32, 64, 112): (52, 32, 20), (56, 96, 168): (82, 50, 28), (120, 152, 208): (124, 82, 50)}
G_ROBE = {(8, 24, 56): (40, 34, 30), (32, 64, 112): (62, 54, 50), (56, 96, 168): (84, 73, 67), (120, 152, 208): (110, 98, 90)}   # (dark like the other Zealots)
G_TOP = {(128, 184, 144): (110, 98, 90), (88, 152, 120): (84, 73, 67), (56, 88, 72): (62, 54, 50)}   # (the Zealot grey)
G_BAND = {(232, 96, 48): Z_DARK, (240, 128, 88): Z_BRIGHT}
for row in range(4):
    for fr in range(4):
        oy, ox = row * FH2, fr * FW2
        # hair = her blue down to the waist; the blue below that is her skirt
        hair = {(x, y) for y in range(FH2) for x in range(FW2) if y <= 17}
        for y in range(FH2):
            for x in range(FW2):
                p = girl[oy + y][ox + x]
                if not p[3]: continue
                c = p[:3]
                if c in BLUES: c = G_HAIR[c] if (x, y) in hair else G_ROBE[c]
                elif c in G_TOP: c = G_TOP[c]
                elif c in G_BAND: c = G_BAND[c]
                girl[oy + y][ox + x] = c + (255,)
# both: the warm brown skin of the game's other first-century people (the Zealot's own skin colors)
SKIN_TO = {(248, 208, 176): (240, 184, 104), (240, 184, 144): (232, 168, 80), (216, 144, 112): (200, 136, 48), (120, 64, 64): (120, 72, 48)}
for g in (guy, girl):
    for y in range(len(g)):
        for x in range(len(g[0])):
            p = g[y][x]
            if p[3] and p[:3] in SKIN_TO: g[y][x] = SKIN_TO[p[:3]] + (255,)
unblocks(guy).save(f'{G}/Graphics/Characters/NPC Zealot 2.png')
unblocks(girl).save(f'{G}/Graphics/Characters/NPC Zealot Woman 2.png')
print('done')
