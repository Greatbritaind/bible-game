# Britain's Herod's-box window view (Dec 29): the dark brown outside the stadium oval becomes a far-off
# crowd (random clothing/skin pixels), then the whole picture is faded toward sand dust.
import random
from PIL import Image
random.seed(29)
im = Image.open('src.png').convert('RGBA'); px = im.load()
OUT = (66, 51, 34, 255)
CLOTH = [(150, 60, 50), (170, 140, 90), (215, 205, 180), (90, 100, 130), (120, 90, 60), (140, 110, 70),
         (180, 120, 80), (100, 70, 50), (200, 170, 120), (110, 60, 70), (95, 110, 80)]
SKIN = [(170, 120, 85), (140, 95, 65), (190, 145, 105)]
for y in range(im.height):
    for x in range(im.width):
        if px[x, y] != OUT: continue
        r = random.random()
        if r < 0.30: c = random.choice(CLOTH)
        elif r < 0.45: c = random.choice(SKIN)
        elif r < 0.55: c = (52, 40, 27)      # gaps/shadow between people
        else: continue                       # keep the dark brown
        px[x, y] = c + (255,)
im.save('crowd_raw.png')
DUST, AMT = (205, 182, 140), 0.65   # Britain picked 65% (option D)
for y in range(im.height):
    for x in range(im.width):
        r, g, b, a = px[x, y]
        px[x, y] = (round(r + (DUST[0] - r) * AMT), round(g + (DUST[1] - g) * AMT), round(b + (DUST[2] - b) * AMT), a)
im.save('window16.png'); im.resize((160, 64), Image.NEAREST).save('window_game.png')
im.resize((640, 256), Image.NEAREST).save('window_view.png')
# a thinner copy of the wall's top border (2px light + 1px shadow, Britain Dec 29) on the top and sides,
# not faded, so the window sits in the wall like a frame
LIGHT, SHADE = (206, 171, 138, 255), (185, 149, 117, 255)
W, H = im.size
for y in range(H):
    for x in range(W):
        if y < 2 or x < 2 or x >= W - 2: px[x, y] = LIGHT
        elif y == 2 or x == 2 or x == W - 3: px[x, y] = SHADE
im.save('window16.png'); im.resize((160, 64), Image.NEAREST).save('window_game.png')
im.resize((640, 256), Image.NEAREST).save('window_view.png')
