# Copies the two rowboats from Outside.png into "Gyms interior.png", just below the docks
# (tools/sprites/gym_docks.py, rows 155-156). Pixel-for-pixel, transparency kept.
#   horizontal boat: Outside rows 161-162, cols 2-4  -> Gyms rows 157-158, cols 0-2
#   vertical boat:   Outside rows 159-162, cols 5-6  -> Gyms rows 157-160, cols 3-4
from PIL import Image
T = "game/Graphics/Tilesets/"
src = Image.open(T + "Outside.png").convert("RGBA")
dst = Image.open(T + "Gyms interior.png").convert("RGBA")
def move(r0, c0, w, h, R0, C0):
    box = src.crop((c0 * 32, r0 * 32, (c0 + w) * 32, (r0 + h) * 32))
    dst.paste(Image.new("RGBA", box.size, (0, 0, 0, 0)), (C0 * 32, R0 * 32))
    dst.paste(box, (C0 * 32, R0 * 32))
move(161, 2, 3, 2, 157, 0)
move(159, 5, 2, 4, 157, 3)
dst.save(T + "Gyms interior.png")
print("boats copied to Gyms interior rows 157-160")

# A plain middle dock tile (no border) for wide docks: the top-middle dock tile (row 155, col 5)
# with its top border replaced by the plank pattern (it repeats every 16 px). -> row 157, col 5
mid = dst.crop((5 * 32, 155 * 32, 6 * 32, 156 * 32))
mid.paste(mid.crop((0, 16, 32, 24)), (0, 0))
dst.paste(mid, (5 * 32, 157 * 32))
dst.save(T + "Gyms interior.png")
print("middle dock tile at row 157, col 5")

# The left dock edge (there was none): the middle tile with the top-left corner's left border
# (its first 8 px columns, the same on every row below the corner) down its left side. -> row 157, col 6
left = dst.crop((5 * 32, 157 * 32, 6 * 32, 158 * 32))
strip = dst.crop((4 * 32, 155 * 32 + 31, 4 * 32 + 8, 155 * 32 + 32))
for y in range(32):
    left.paste(strip, (0, y))
dst.paste(left, (6 * 32, 157 * 32))
dst.save(T + "Gyms interior.png")
print("left dock edge at row 157, col 6")
