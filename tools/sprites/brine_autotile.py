# "Brine" autotile for the poison gym (Gyms tileset): a slick film of fish brine on the plank floor.
# Drawn at 16x16 per tile (8x8 quarter pieces), then doubled, like the game's own tiles.
# The film is see-through so the planks show under it; paint it on layer 2 over the floor.
# RPG Maker autotile layout (in tiles): (0,0) a lone puddle, (2,0) inner corners, (0,1)-(2,3) a 3x3
# puddle (corners, edges, middle). Every piece uses the same texture by tile position, so it tiles.
# Writes game/Graphics/Autotiles/Brine.png (96x128).
from PIL import Image
T = 16
RIM = (98, 116, 44, 255)          # the dark edge of the puddle
FILM = (138, 168, 60, 120)        # see-through green-yellow brine
DEEP = (112, 140, 48, 150)        # a little darker in streaks
SHINE = (226, 238, 170, 255)      # glossy highlight
BUB = (104, 128, 44, 255)         # bubble ring
BUBHI = (244, 250, 214, 255)      # bubble shine

def texture(x, y):
    """the film at tile position (x, y), 0..15: the same for every piece, so it tiles"""
    if (x, y) in {(4, 4), (5, 4), (6, 4), (5, 3)}:      # one glossy shine
        return SHINE
    if (x, y) in {(11, 11), (12, 11)}:                  # one small bubble
        return BUB
    if (x, y) == (11, 10):
        return BUBHI
    if y == 13 and 2 <= x <= 5:                         # a faint darker streak
        return DEEP
    return FILM

def blob(w, h, inside):
    """draw a w x h area; inside(x, y) -> 'in' / 'rim' / None"""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        for x in range(w):
            k = inside(x, y)
            if k == "rim":
                px[x, y] = RIM
            elif k == "in":
                px[x, y] = texture(x % T, y % T)
    return img

R = 4   # how round the outer corners are

def rounded(w, h):
    """a rounded rectangle filling w x h, with a 1px rim"""
    def dist_out(x, y):
        # how far inside the rounded shape (x, y) is (0 = outside)
        cx = min(max(x, R), w - 1 - R); cy = min(max(y, R), h - 1 - R)
        if (x, y) == (cx, cy) or x == cx or y == cy:
            return min(x, y, w - 1 - x, h - 1 - y) + 1
        d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
        return R + 1 - d
    def f(x, y):
        d = dist_out(x, y)
        if d <= 0.5: return None
        return "rim" if d < 1.5 else "in"
    return f

def inner_corners(x, y):
    """a full tile with a dark pixel in each corner (where the puddle turns in around a gap)"""
    if x in (0, T - 1) and y in (0, T - 1):
        return "rim"
    return "in"

small = Image.new("RGBA", (3 * T, 4 * T), (0, 0, 0, 0))
small.alpha_composite(blob(T, T, rounded(T, T)), (0, 0))                 # a lone puddle
small.alpha_composite(blob(T, T, inner_corners), (2 * T, 0))            # inner corners
small.alpha_composite(blob(3 * T, 3 * T, rounded(3 * T, 3 * T)), (0, T))  # 3x3 puddle
small.resize((6 * T, 8 * T), Image.NEAREST).save("game/Graphics/Autotiles/Brine.png")
print("Brine.png", small.size, "->", (6 * T, 8 * T))
