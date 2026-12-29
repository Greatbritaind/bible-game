from PIL import Image
import numpy as np, json
src = Image.open('src.png').convert('RGB')
X0 = [33, 332, 631, 931, 1231]; W = 274
ROWS = [(46, 233, 242, 477), (548, 735, 737, 975)]
def shrink(box, w, h, ncol=12):
    c = src.crop(box)
    q = c.quantize(colors=ncol, method=Image.Quantize.MEDIANCUT)
    return c.resize((w, h), Image.BOX).quantize(palette=q, dither=Image.Dither.NONE).convert('RGB')
out = {}
k = 0
for wy0, wy1, fy0, fy1 in ROWS:
    for x0 in X0:
        k += 1
        wall = shrink((x0, wy0, x0 + W, wy1), 48, 32)
        floor = shrink((x0, fy0, x0 + W, fy1), 48, round((fy1 - fy0) / W * 48))
        wall.save(f'w{k}.png'); floor.save(f'f{k}.png')
prev = Image.new('RGB', (5 * 52, 2 * 80), (255, 0, 255))
for k in range(1, 11):
    x = ((k - 1) % 5) * 52; y = ((k - 1) // 5) * 80
    prev.paste(Image.open(f'w{k}.png'), (x, y)); prev.paste(Image.open(f'f{k}.png'), (x, y + 33))
prev.resize((prev.width * 4, prev.height * 4), Image.NEAREST).save('down_prev.png')
