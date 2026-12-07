# The study tables and stools from Interior General copied onto Outside.png, in 2 new rows after the
# docks (rows 659-660, ids 5656-5671), same layout as on Interior General:
#   cols 0-1: the small table (Interior 1285-1286 over 1293-1294)
#   cols 2-4: the long table   (Interior 1309-1311 over 1317-1319)
#   col 5:    the stool        (Interior 1950 over 1958)
#   cols 6-7: the round table  (Interior 2086-2087 over 2094-2095)
# and rows 661-662 (ids 5672-5674 over 5680-5682): the long round table -- left end, middle (repeat it), right end.
# Then run tools/rmxp/outside_tables.rb for passage.
from PIL import Image
T = "game/Graphics/Tilesets/"
out = Image.open(T + "Outside.png").convert("RGBA")
src = Image.open(T + "Interior General.png").convert("RGBA")
ROWS = 659
def tile(n):
    t = n - 384
    return src.crop(((t % 8) * 32, (t // 8) * 32, (t % 8) * 32 + 32, (t // 8) * 32 + 32))
out = out.crop((0, 0, 256, ROWS * 32))   # (re-runnable: start again from the docks' size)
new = Image.new("RGBA", (256, (ROWS + 4) * 32), (0, 0, 0, 0))
new.paste(out, (0, 0))
LAYOUT = [[1285, 1286, 1309, 1310, 1311, 1950, 2086, 2087], [1293, 1294, 1317, 1318, 1319, 1958, 2094, 2095]]
for r, row in enumerate(LAYOUT):
    for c, n in enumerate(row):
        new.paste(tile(n), (c * 32, (ROWS + r) * 32))
# Rows 661-662: the round table that stretches -- left end, a middle that repeats, right end.
# The middle is made from the round table's own columns: its edges copy the seam columns (31 and 32)
# so it joins either half or another middle; its centre keeps the real wood grain.
full = Image.new("RGBA", (64, 64))
for (x, y, n) in [(0, 0, 2086), (32, 0, 2087), (0, 32, 2094), (32, 32, 2095)]:
    full.paste(tile(n), (x, y))
mid = Image.new("RGBA", (32, 64))
for i in range(32):
    c = 31 if i < 8 else (32 if i >= 24 else 16 + i)
    mid.paste(full.crop((c, 0, c + 1, 64)), (i, 0))
new.paste(full.crop((0, 0, 32, 64)), (0, (ROWS + 2) * 32))
new.paste(mid, (32, (ROWS + 2) * 32))
new.paste(full.crop((32, 0, 64, 64)), (64, (ROWS + 2) * 32))
new.save(T + "Outside.png")
print("Outside.png: tables and stool in rows 659-660")
