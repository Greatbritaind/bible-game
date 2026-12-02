"""Side stairs (going left and right) for the Outside tileset, from the Caves tileset's side stair,
in the outside stairs' silver and in their brown. Placed in the empty row at y=20640 (tile ids
5544-5547): silver up-right, silver up-left, brown up-right, brown up-left. Then (5548-5551) the
same four as full tiles: just the stripes, no slanted top, to make the stairs wider. Re-runnable.
Usage: python3 tools/sprites/outside_side_stairs.py game"""
import os, sys
from PIL import Image

G = os.path.join(sys.argv[1], "Graphics", "Tilesets")
caves = Image.open(os.path.join(G, "Caves.png")).convert("RGBA")
up_right = caves.crop((128, 6496, 160, 6528))   # steps rise to the right
up_left = caves.crop((128, 6528, 160, 6560))    # the mirrored one

# the cave stair already uses the outside silver stairs' colours; brown = the outside brown stairs
BROWN = {
    (120, 120, 128): (58, 44, 27),     # gaps between steps
    (240, 240, 248): (197, 155, 106),  # step tops (light)
    (200, 216, 232): (152, 112, 64),   # step faces
    (168, 184, 200): (152, 112, 64),
    (144, 160, 176): (116, 86, 50),
    (100, 114, 150): (88, 67, 41),     # top edge
}
def brown(t):
    t = t.copy()
    px = t.load()
    for y in range(t.height):
        for x in range(t.width):
            r, g, b, a = px[x, y]
            if a and (r, g, b) in BROWN:
                px[x, y] = BROWN[(r, g, b)] + (a,)
    return t

path = os.path.join(G, "Outside.png")
out = Image.open(path).convert("RGBA")
Y = 20640
def full(t):
    """the stripes with no slant: the tile's bottom row, all the way up"""
    row = t.crop((0, t.height - 1, t.width, t.height))
    f = Image.new("RGBA", t.size)
    for y in range(t.height):
        f.paste(row, (0, y))
    return f

tiles = [up_right, up_left, brown(up_right), brown(up_left)]
for i, tile in enumerate(tiles + [full(t) for t in tiles]):
    out.paste(Image.new("RGBA", (32, 32), (0, 0, 0, 0)), (i * 32, Y))
    out.paste(tile, (i * 32, Y))
out.save(path)
print("ids", [384 + (Y // 32) * 8 + i for i in range(8)])
