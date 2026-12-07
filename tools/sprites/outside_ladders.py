"""Ladders for the Outside tileset, from the Caves tileset (brown cave set, rows 19-20):
  the ladder leaning up (2 tiles tall) and the ladder going down into a hole (hole with ladder top, then plain hole).
The holes' cave floor is cut away so they sit on grass, sand or rock, with a thin dark rim kept.
Put in the open spots beside the cave pieces, once for the brown cave set and once for the gray one:
  brown: ladder up col 4 rows 101-102 (ids 1196, 1204); hole col 3 rows 104-105 (ids 1219, 1227)
  gray:  ladder up col 4 rows 111-112 (ids 1276, 1284); hole col 3 rows 114-115 (ids 1299, 1307)
Then run tools/rmxp/outside_ladders.rb for passage. Re-runnable."""
from PIL import Image
T = "game/Graphics/Tilesets/"
caves = Image.open(T + "Caves.png").convert("RGBA")
out = Image.open(T + "Outside.png").convert("RGBA")
def tile(col, row):
    return caves.crop((col * 32, row * 32, col * 32 + 32, row * 32 + 32))
FLOOR = {(72, 72, 56), (120, 112, 88), (144, 136, 112), (168, 168, 136)}
def cut_floor(t):
    t = t.copy(); px = t.load()
    seen = set(); stack = [(x, y) for x in range(32) for y in (0, 31)] + [(x, y) for y in range(32) for x in (0, 31)]
    while stack:
        x, y = stack.pop()
        if (x, y) in seen or not (0 <= x < 32 and 0 <= y < 32): continue
        seen.add((x, y))
        if px[x, y][:3] in FLOOR:
            px[x, y] = (0, 0, 0, 0)
            stack += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    # a thin dark rim (2 px, the tiles' pixel size) round what is left
    src = t.copy(); sp = src.load()
    for y in range(0, 32, 2):
        for x in range(0, 32, 2):
            if sp[x, y][3]: continue
            if any(0 <= x + dx < 32 and 0 <= y + dy < 32 and sp[x + dx, y + dy][3] for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2))):
                for a in (0, 1):
                    for b in (0, 1): px[x + a, y + b] = (48, 40, 32, 255)
    return t
up_top, up_bot = tile(4, 19), tile(4, 20)
hole_top, hole_bot = cut_floor(tile(5, 19)), cut_floor(tile(5, 20))
def put(t, col, row):
    out.paste((0, 0, 0, 0), (col * 32, row * 32, col * 32 + 32, row * 32 + 32))
    out.paste(t, (col * 32, row * 32))
for base_up, base_hole in ((101, 104), (111, 114)):
    put(up_top, 4, base_up); put(up_bot, 4, base_up + 1)
    put(hole_top, 3, base_hole); put(hole_bot, 3, base_hole + 1)
out.save(T + "Outside.png")
print("Outside.png: ladders added")
