# Redraw the "Water rock" autotile like FireRed's sea routes: every painted tile is one rock
# in a rounded patch of deep water, whatever its neighbours. The corners are see-through, so
# paint it on layer 2 over Sea (light) or Sea deep. Each of the 8 frames uses the same frame
# of Sea deep, so the waves move together. Original: tools/sprites/orig/Water rock.png.
from PIL import Image, ImageDraw
src = Image.open('tools/sprites/orig/Water rock.png').convert('RGBA')
deep = Image.open('game/Graphics/Autotiles/Sea deep.png').convert('RGBA')
WATER = {(48, 96, 176), (64, 120, 184)}
mask = Image.new('L', (32, 32)); ImageDraw.Draw(mask).rounded_rectangle((1, 1, 30, 30), radius=9, fill=255)
out = Image.new('RGBA', src.size)
for f in range(src.width // 96):
    rock = src.crop((f * 96, 0, f * 96 + 32, 32)).resize((24, 24), Image.NEAREST)
    px = rock.load()
    for y in range(24):
        for x in range(24):
            if px[x, y][:3] in WATER:
                px[x, y] = (0, 0, 0, 0)
    tile = Image.new('RGBA', (32, 32))
    tile.paste(deep.crop((f * 96 + 32, 64, f * 96 + 64, 96)), (0, 0), mask)
    tile.alpha_composite(rock, (4, 4))
    for cy in range(4):
        for cx in range(3):
            out.paste(tile, (f * 96 + cx * 32, cy * 32))
out.save('game/Graphics/Autotiles/Water rock.png')
