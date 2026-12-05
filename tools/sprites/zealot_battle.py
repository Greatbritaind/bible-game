# Battle pictures for the two new Zealots, from the pictures Britain made (Dec 4): shrunk onto the
# FireRed grid (about 60 pixels tall, drawn at 2x in a 128x128 picture like the other trainers),
# down to a small palette, with the reds set to the Zealot's two reds and the skin to the game's
# brown skin (Hannah/Jotham). Usage: python3 tools/sprites/zealot_battle.py GAME_DIR
import sys, os, colorsys
from PIL import Image
G = sys.argv[1] if len(sys.argv) > 1 else 'game'
SRC = os.path.join(os.path.dirname(__file__), 'zealot_src')
Z_DARK, Z_BRIGHT = (138, 26, 32), (200, 36, 43)
SKIN = [(205, 164, 102), (188, 146, 83), (158, 117, 57), (138, 90, 48)]
TALL = 60

def shrink(im):
    a = im.split()[3].point(lambda v: 255 if v > 128 else 0)
    im = im.crop(a.getbbox()); a = a.crop(a.getbbox())
    s = im.height / TALL
    w = round(im.width / s)
    out = Image.new('RGBA', (w, TALL)); px = out.load(); src = im.load(); al = a.load()
    for y in range(TALL):
        for x in range(w):
            x0, x1 = int((x + .25) * s), max(int((x + .75) * s), int((x + .25) * s) + 1)
            y0, y1 = int((y + .25) * s), max(int((y + .75) * s), int((y + .25) * s) + 1)
            cols = []; on = 0; n = 0
            for yy in range(y0, min(y1, im.height)):
                for xx in range(x0, min(x1, im.width)):
                    n += 1
                    if al[xx, yy]: on += 1; cols.append(src[xx, yy][:3])
            if n and on * 2 > n:
                cols.sort(key=lambda c: c[0] * 3 + c[1] * 6 + c[2])
                px[x, y] = cols[len(cols) // 2] + (255,)
    return out

def recolor(im, ncol=24):
    rgb = Image.new('RGB', im.size, (0, 0, 0)); rgb.paste(im, mask=im.split()[3])
    q = rgb.quantize(ncol, method=Image.Quantize.MEDIANCUT).convert('RGB')
    out = Image.new('RGBA', im.size); px = out.load(); qp = q.load(); ip = im.load()
    for y in range(im.height):
        for x in range(im.width):
            if not ip[x, y][3]: continue
            r, g, b = qp[x, y]
            h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
            lum = .3 * r + .59 * g + .11 * b
            if (h < .03 or h > .95) and s > .45 and r > 110 and g < 90:      # red cloth
                c = Z_BRIGHT if lum > 75 else Z_DARK
            elif .04 <= h <= .12 and s > .45 and l < .75 and r > 150 and r > g > b:   # skin (not the cream linen)
                c = min(SKIN, key=lambda k: abs(.3 * k[0] + .59 * k[1] + .11 * k[2] - lum))
            else:
                c = (r, g, b)
            px[x, y] = c + (255,)
    return out

for src, dst in [('battle_man.png', 'ZEALOT2'), ('battle_woman.png', 'ZEALOTW2')]:
    small = recolor(shrink(Image.open(f'{SRC}/{src}').convert('RGBA')))
    big = small.resize((small.width * 2, small.height * 2), Image.NEAREST)
    canvas = Image.new('RGBA', (128, 128))
    canvas.alpha_composite(big, ((128 - big.width) // 2 // 2 * 2, 124 - big.height))
    canvas.save(f'{SRC}/generated_{dst}.png')   # (the game uses Britain's hand-edited versions in Graphics/Trainers)
print('done')
