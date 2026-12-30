# Wall torch for the poorer towns (Britain, Dec 30): her torch redrawn to fit one 16x16 tile, with a
# dark silver band around the middle of the handle. Day: unlit (charred top). Night: 4-frame flame.
from PIL import Image
P = {'O': (59, 37, 24), 'm': (120, 81, 44), 'l': (157, 108, 64), 'c': (52, 44, 40), 'C': (84, 72, 64),
     'S': (74, 78, 88), 's': (132, 136, 148), 'x': (178, 182, 192)}
HANDLE = [
"................", "................", "................", "................",
"................", "................", "................",
".....OOOOOO.....",
".....OcCcCO.....",
"......OmlO......",
"......OmlO......",
"......SsxS......",
"......SssS......",
"......OmlO......",
"......OmlO......",
".......OO.......",
]
F = {'1': (228, 91, 37), '2': (250, 159, 58), '3': (255, 214, 110), '4': (255, 244, 196)}
# flame in x 4..11, rows 0..8 (row 7-8 sit inside the cup)
FL = [["....1...", "...12...", "..1221.1", ".122321.", ".123321.", "12344321", ".134431.", "..2442..", "...33..."],
      ["...1....", "...21...", ".1.221..", ".123221.", ".123321.", "12343321", ".124431.", "..2442..", "...33..."],
      [".....1..", "....12..", "...1221.", ".1123321", ".123321.", "12344321", ".134421.", "..2442..", "...33..."],
      ["........", "...1....", "..121...", ".1232211", ".123321.", "12344321", ".134431.", "..2342..", "...33..."]]
def handle():
    im = Image.new('RGBA', (16, 16)); px = im.load()
    for y, row in enumerate(HANDLE):
        for x, ch in enumerate(row):
            if ch != '.': px[x, y] = P[ch] + (255,)
    return im
unlit = handle(); lit = []
for f in FL:
    im = handle(); px = im.load()
    for r, row in enumerate(f):
        for c, ch in enumerate(row):
            if ch != '.': px[4 + c, r] = F[ch] + (255,)
    lit.append(im)
def sheet(frames, name):
    s = Image.new('RGBA', (64, 64))
    for r in range(4):
        for c in range(4): s.alpha_composite(frames[c % len(frames)], (c * 16, r * 16))
    s.resize((128, 128), Image.NEAREST).save(name)
sheet([unlit], 'Wall torch.png'); sheet(lit, 'Wall torch lit.png')
unlit.save('unlit16.png'); [im.save(f'lit16_{i}.png') for i, im in enumerate(lit)]
prev = Image.new('RGBA', (5 * 20, 20), (170, 140, 105, 255))
for i, im in enumerate([unlit] + lit): prev.alpha_composite(im, (i * 20 + 2, 2))
prev.resize((prev.width * 8, prev.height * 8), Image.NEAREST).save('torch_preview.png')
g = []
for i in [0, 1, 2, 3, 2, 1]:
    b = Image.new('RGBA', (24, 24), (60, 52, 70, 255)); b.alpha_composite(lit[i], (4, 4)); g.append(b.resize((192, 192), Image.NEAREST).convert('P'))
g[0].save('torch_flame.gif', save_all=True, append_images=g[1:], duration=130, loop=0)
