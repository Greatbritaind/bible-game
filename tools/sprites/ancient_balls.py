# The kept Poké Balls recolored to look ancient (Britain, Dec 7 2026): same pixels, older colors.
# Every color maps to one new color (so the pixel art keeps its shading), by ball:
#   the white/gray lower half -> bone and linen, dark-brown outlines (all balls)
#   Poké Ball: terracotta clay   Great Ball: bronze with green patina   Ultra Ball: dark iron and old gold
#   Master Ball: royal (Tyrian) purple and gold   Net Ball: faded sea-blue   Lamp (Dusk) Ball: dark clay
#   and lamp flame   Lure Ball: sea-blue and faded madder red
# Usage: python3 tools/sprites/ancient_balls.py SRC_GRAPHICS_DIR OUT_GRAPHICS_DIR
import colorsys, os, sys
from PIL import Image

NEUTRAL = {  # the lower half and outline, shared by every ball
    (48, 48, 48): (54, 38, 28), (248, 248, 248): (240, 228, 200), (208, 208, 216): (214, 196, 160),
    (216, 200, 240): (228, 214, 180), (160, 160, 192): (180, 160, 124), (144, 144, 160): (158, 136, 104),
    (120, 120, 128): (126, 106, 80), (80, 80, 96): (92, 70, 52), (72, 80, 80): (84, 66, 50), (64, 64, 64): (72, 54, 40),
}
NEUTRAL_RAMP = [(40, 28, 20), (92, 70, 52), (158, 136, 104), (214, 196, 160), (242, 232, 206)]
R = {
    "terracotta": [(74, 34, 22), (132, 58, 36), (176, 86, 52), (208, 124, 82), (236, 180, 136)],
    "bronze": [(60, 40, 18), (112, 76, 32), (158, 112, 50), (198, 152, 78), (230, 200, 134)],
    "patina": [(30, 58, 52), (52, 96, 84), (80, 134, 112), (114, 166, 138), (172, 208, 180)],
    "iron": [(28, 28, 32), (52, 52, 56), (80, 78, 80), (116, 112, 108), (162, 156, 146)],
    "gold": [(84, 62, 16), (140, 104, 30), (186, 148, 54), (216, 186, 88), (238, 220, 152)],
    "purple": [(48, 18, 38), (90, 32, 66), (126, 48, 92), (160, 78, 120), (206, 140, 170)],
    "sea": [(28, 44, 62), (46, 72, 96), (72, 106, 128), (110, 142, 156), (164, 190, 192)],
    "clay": [(44, 36, 26), (76, 62, 42), (110, 92, 62), (146, 126, 86), (188, 168, 120)],
    "flame": [(110, 40, 10), (172, 76, 20), (216, 122, 36), (240, 172, 62), (250, 216, 124)],
    "madder": [(90, 30, 40), (140, 52, 58), (184, 86, 82), (214, 126, 110), (236, 178, 156)],
}
def hue_in(h, a, b): return a <= h <= b if a <= b else (h >= a or h <= b)
BALLS = {  # (hue from, hue to, ramp); hues in degrees; first match wins
    "POKEBALL": [(300, 40, "terracotta"), (41, 70, "gold")],
    "GREATBALL": [(170, 260, "bronze"), (300, 30, "patina")],
    "ULTRABALL": [(35, 80, "gold"), (180, 230, "iron")],
    "MASTERBALL": [(230, 295, "purple"), (296, 345, "gold")],
    "NETBALL": [(170, 230, "sea")],
    "DUSKBALL": [(80, 140, "clay"), (340, 70, "flame")],
    "LUREBALL": [(170, 230, "sea"), (330, 35, "madder"), (36, 60, "gold"), (260, 280, None)],
}
# grayish colors that belong to a ball's own top (not the shared lower half)
BALL_GRAYS = {"ULTRABALL": (180, 230, "iron")}
def sample(ramp, l):
    stops = [0.15, 0.35, 0.5, 0.65, 0.85]
    if l <= stops[0]: return ramp[0]
    if l >= stops[-1]: return ramp[-1]
    for i in range(4):
        if stops[i] <= l <= stops[i + 1]:
            t = (l - stops[i]) / (stops[i + 1] - stops[i])
            return tuple(round(ramp[i][k] + (ramp[i + 1][k] - ramp[i][k]) * t) for k in range(3))
def recolor(c, ball):
    if c in NEUTRAL: return NEUTRAL[c]
    h, l, s = colorsys.rgb_to_hls(*[x / 255 for x in c])
    h *= 360
    g = BALL_GRAYS.get(ball)
    if g and s < 0.25 and hue_in(h, g[0], g[1]): return sample(R[g[2]], l)
    if s >= 0.25:
        for a, b, ramp in BALLS[ball]:
            if hue_in(h, a, b): return sample(R[ramp] if ramp else NEUTRAL_RAMP, l)
    return sample(NEUTRAL_RAMP, l)
def run(src, dst):
    for ball in BALLS:
        for rel in (f"Items/{ball}.png", f"Battle animations/ball_{ball}.png", f"Battle animations/ball_{ball}_open.png"):
            im = Image.open(os.path.join(src, rel)).convert("RGBA")
            px = im.load()
            cache = {}
            for y in range(im.height):
                for x in range(im.width):
                    p = px[x, y]
                    if p[3] == 0: continue
                    if p[:3] not in cache: cache[p[:3]] = recolor(p[:3], ball)
                    px[x, y] = cache[p[:3]] + (p[3],)
            os.makedirs(os.path.dirname(os.path.join(dst, rel)), exist_ok=True)
            im.save(os.path.join(dst, rel))
if __name__ == "__main__" and sys.argv[1:2] != ["--object"]:
    run(sys.argv[1], sys.argv[2])

# The item balls lying on the maps (Characters/Object ball.png) wear the Poké Ball's colors too.
# From the untouched copy in tools/sprites/orig: python3 tools/sprites/ancient_balls.py --object
def object_ball():
    im = Image.open("tools/sprites/orig/Object ball.png").convert("RGBA")
    px = im.load()
    cache = {}
    for y in range(im.height):
        for x in range(im.width):
            p = px[x, y]
            if p[3] == 0: continue
            if p[:3] not in cache: cache[p[:3]] = recolor(p[:3], "POKEBALL")
            px[x, y] = cache[p[:3]] + (p[3],)
    im.save("game/Graphics/Characters/Object ball.png")
if len(sys.argv) > 1 and sys.argv[1] == "--object":
    object_ball()
