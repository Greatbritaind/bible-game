# Redraw the "Water rock" autotile: every painted tile is one rock, whatever its neighbours,
# on a see-through background. The dark water round it is a Sea deep tile on layer 1 (the map
# editor puts it there when you paint a rock), so it joins other deep water with no gaps.
# Original: tools/sprites/orig/Water rock.png.
from PIL import Image
src = Image.open('tools/sprites/orig/Water rock.png').convert('RGBA')
WATER = {(48, 96, 176), (64, 120, 184)}
out = Image.new('RGBA', src.size)
for f in range(src.width // 96):
    rock = src.crop((f * 96, 0, f * 96 + 32, 32)).resize((24, 24), Image.NEAREST)
    px = rock.load()
    for y in range(24):
        for x in range(24):
            if px[x, y][:3] in WATER:
                px[x, y] = (0, 0, 0, 0)
    tile = Image.new('RGBA', (32, 32)); tile.alpha_composite(rock, (4, 4))
    for cy in range(4):
        for cx in range(3):
            out.paste(tile, (f * 96 + cx * 32, cy * 32))
out.save('game/Graphics/Autotiles/Water rock.png')
