# Adds the vineyard pieces (2x2 tiles each, from ChatGPT art shrunk to 32x32 and doubled) to Outside.png.
# Row 374: single, row-left, row-middle, row-right.  Row 487: back-row left, middle, right.
# Usage: python3 vines.py PIECES_DIR Outside.png
import sys
from PIL import Image
src, ts_path = sys.argv[1], sys.argv[2]
ts = Image.open(ts_path).convert('RGBA')
GRAPE = {(0x3a,0x24,0x48),(0x5e,0x3a,0x78),(0x8e,0x5c,0xb0),(0xc8,0xa8,0xe0)}
LAYOUT = {374: ['single', 'left', 'middle', 'right'], 487: ['back_left', 'back_middle', 'back_right']}
for row, names in LAYOUT.items():
    if ts.crop((0, row*32, 256, row*32+64)).getbbox(): raise SystemExit(f'rows {row}-{row+1} not empty')
    for i, n in enumerate(names):
        im = Image.open(f'{src}/{n}_fx.png').convert('RGBA')
        px = im.load()
        for y in range(3):                 # stray grape pixels at the very top edge
            for x in range(32):
                if px[x, y][3] and px[x, y][:3] in GRAPE: px[x, y] = (0x38, 0x58, 0x10, 255)
        ts.alpha_composite(im.resize((64, 64), Image.NEAREST), (i*64, row*32))
ts.save(ts_path)
print('vines added')
