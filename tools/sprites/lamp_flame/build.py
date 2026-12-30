# Flickering flame for the bronze lamp stands (Britain, Dec 29). A 4-frame character sheet: frame 16x24 art
# (32x48 in game), bottom 16 rows line up with the lamp's top tile, so the flame sits in the bowl and its
# tip can rise above the tile. Covers the little yellow point left from shrinking the drawing.
from PIL import Image
C = {'1': (196, 86, 32), '2': (238, 146, 48), '3': (255, 206, 88), '4': (255, 244, 186)}
# rows are art y = -3 .. 5 relative to the lamp tile; columns are art x = 4 .. 11
F = [["...1....", "...21...", "..1231..", "..1232..", ".123321.", ".123431.", ".124441.", "..14441.", "...44..."],
     ["....1...", "...12...", "..1321..", "..2321..", ".123321.", ".134321.", ".144421.", ".14441..", "...44..."],
     ["........", "...1....", "..121...", "..1231..", ".123321.", ".123431.", ".124441.", "..14441.", "...44..."],
     ["...1....", "..12....", "..1231..", "..1232..", ".123321.", ".124321.", ".144421.", ".14441..", "...44..."]]
frames = []
for f in F:
    im = Image.new('RGBA', (16, 24)); px = im.load()
    for r, row in enumerate(f):
        for c, ch in enumerate(row):
            if ch != '.': px[4 + c, 8 + (r - 3)] = C[ch] + (255,)
    frames.append(im)
sheet = Image.new('RGBA', (64, 96))
for r in range(4):
    for c, im in enumerate(frames): sheet.alpha_composite(im, (c * 16, r * 24))
sheet.resize((128, 192), Image.NEAREST).save('../../../game/Graphics/Characters/Lamp flame.png')
# preview over the lamp
lamp = Image.open('../furniture/furniture16.png').convert('RGBA').crop((96, 0, 112, 32))
prev = Image.new('RGBA', (4 * 20, 40), (226, 206, 170, 255))
g = []
for i, im in enumerate(frames):
    p = Image.new('RGBA', (16, 40), (226, 206, 170, 255)); p.alpha_composite(lamp, (0, 8)); p.alpha_composite(im, (0, 0))
    prev.alpha_composite(p, (i * 20 + 2, 0)); g.append(p.resize((96, 240), Image.NEAREST).convert('P'))
prev.resize((prev.width * 6, prev.height * 6), Image.NEAREST).save('/tmp/flame_prev.png')
g[0].save('/tmp/lamp_flame.gif', save_all=True, append_images=g[1:] + [g[2]], duration=140, loop=0)
