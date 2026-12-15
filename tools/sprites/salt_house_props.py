# Props for the Magdala Seal House (fish-salting works), drawn at 16x16 and doubled like the
# game's tiles, added to "Gyms interior.png" next to the rocks:
#   (6,151) a crate of fish: the Outside market crate (col 5, row 124) with fish instead of greens
#   (7,151) a salt heap: the Caves pointed rock (col 6, row 22) recoloured to salt
#   (6,152)-(6,153) a tall salt pile: the Caves tall rock (col 7, rows 21-22) recoloured
# Run on the original sheet: tools/sprites/orig/Gyms interior_before_props.png
from PIL import Image
SRC = 'tools/sprites/orig/Gyms interior_before_props.png'
OUT = 'game/Graphics/Tilesets/Gyms interior.png'
outside = Image.open('game/Graphics/Tilesets/Outside.png').convert('RGBA')
caves = Image.open('game/Graphics/Tilesets/Caves.png').convert('RGBA')
half = lambda im: im.resize((im.width // 2, im.height // 2), Image.NEAREST)
dbl = lambda im: im.resize((im.width * 2, im.height * 2), Image.NEAREST)

# ---- the fish crate
crate = half(outside.crop((5 * 32, 124 * 32, 6 * 32, 125 * 32)))
px = crate.load()
RIM, WOOD, GOLD = (88, 88, 112, 255), (184, 104, 56, 255), (248, 184, 32, 255)
for y in range(0, 7):                 # clear the greens: the crate's open top shows dark wood inside
    for x in range(2, 13):
        px[x, y] = (120, 72, 40, 255) if y > 0 else RIM
O, S, L, E, F = (64, 72, 104, 255), (168, 182, 196, 255), (228, 236, 242, 255), (32, 32, 48, 255), (120, 136, 160, 255)
fish_right = ["TT.OOOOOO.",
              ".TOLLLLLEO",
              "TT.OSSSSO."]
fish_left = [r[::-1] for r in fish_right]
def draw(fish, x0, y0):
    for j, row in enumerate(fish):
        for i, ch in enumerate(row):
            c = {"O": O, "L": L, "S": S, "E": E, "T": F}.get(ch)
            if c and 0 <= x0 + i < 16 and 0 <= y0 + j < 16:
                px[x0 + i, y0 + j] = c
draw(fish_right, 2, 1)    # two fish lying head to tail
draw(fish_left, 3, 4)

# ---- salt: the cave rocks in white and grey
SALT = {(80, 48, 64): (104, 112, 132), (112, 64, 72): (150, 158, 172), (144, 112, 104): (196, 202, 212),
        (184, 144, 136): (222, 226, 234), (200, 176, 152): (238, 240, 244), (216, 192, 184): (252, 252, 252)}
def salt(im):
    im = im.copy(); p = im.load()
    for y in range(im.height):
        for x in range(im.width):
            c = p[x, y]
            if c[3] and c[:3] in SALT:
                p[x, y] = SALT[c[:3]] + (255,)
    return im
heap = salt(half(caves.crop((6 * 32, 22 * 32, 7 * 32, 23 * 32))))
tall = salt(half(caves.crop((7 * 32, 21 * 32, 8 * 32, 23 * 32))))
for im, spots in ((heap, [(6, 4), (10, 9)]), (tall, [(7, 6), (5, 14), (10, 19)])):   # a few salt sparkles
    p = im.load()
    for x, y in spots:
        if p[x, y][3]: p[x, y] = (255, 255, 255, 255)

sheet = Image.open(SRC).convert('RGBA')
for im, (c, r) in ((crate, (6, 151)), (heap, (7, 151)), (tall, (6, 152))):
    big = dbl(im)
    sheet.paste(Image.new('RGBA', big.size), (c * 32, r * 32)); sheet.alpha_composite(big, (c * 32, r * 32))
sheet.save(OUT)
prev = Image.new('RGBA', (96, 64), (216, 208, 136, 255))
for im, (x, y) in ((crate, (0, 16)), (heap, (32, 16)), (tall, (64, 0))):
    prev.alpha_composite(dbl(im), (x, y))
prev.resize((384, 256), Image.NEAREST).save('/tmp/props.png')
print("crate (6,151), salt heap (7,151), tall salt pile (6,152-153)")
