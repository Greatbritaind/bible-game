# Redraw the "Water rock" autotile so every painted tile shows one whole rock, whatever its
# neighbours (the original only showed rocks between tiles, in 2x2 blocks). Each of the 8
# animation frames is filled with that frame's own preview rock. Original: tools/sprites/orig/.
from PIL import Image
src = Image.open('tools/sprites/orig/Water rock.png').convert('RGBA')
out = Image.new('RGBA', src.size)
for f in range(src.width // 96):
    rock = src.crop((f * 96, 0, f * 96 + 32, 32))
    for cy in range(4):
        for cx in range(3):
            out.paste(rock, (f * 96 + cx * 32, cy * 32))
out.save('game/Graphics/Autotiles/Water rock.png')
