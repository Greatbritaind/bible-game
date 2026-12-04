# Nickit: Britain's FireRed-style sheet (64x64 frames: front, front shiny, back, back shiny; row 2 =
# the fronts' second frame) and her icon picture. Thievul (what it evolves into): PokeAPI art, the
# same way as tools/sprites/newmons.py. Usage: python3 tools/sprites/nickit.py SRC_DIR GAME_DIR
import sys, os
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
SRC, GAME = sys.argv[1], sys.argv[2]
P = f'{GAME}/Graphics/Pokemon'
BG = (152, 216, 232)

def clear(im, bg):
    im = im.convert('RGBA')
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][:3] == bg: px[x, y] = (0, 0, 0, 0)
    return im

def flood_clear(im):
    # the icon picture is on white: clear only the white touching the edges (keeps white eyes)
    im = im.convert('RGBA'); px = im.load(); w, h = im.size
    todo = [(x, 0) for x in range(w)] + [(x, h - 1) for x in range(w)] + [(0, y) for y in range(h)] + [(w - 1, y) for y in range(h)]
    seen = set()
    while todo:
        x, y = todo.pop()
        if (x, y) in seen or not (0 <= x < w and 0 <= y < h): continue
        seen.add((x, y))
        r, g, b, a = px[x, y]
        if r > 240 and g > 240 and b > 240:
            px[x, y] = (0, 0, 0, 0)
            todo += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    return im

sheet = clear(Image.open(f'{SRC}/sheet.png'), BG)
cell = lambda c, r: sheet.crop((c * 64, r * 64, c * 64 + 64, r * 64 + 64))

def front(c):
    # like the game's FireRed-style fronts (Vulpix): an 80x80 picture, doubled; feet at y=62
    out = Image.new('RGBA', (80, 80))
    out.alpha_composite(cell(c, 0), (8, 10))
    return out.resize((160, 160), Image.NEAREST)

def back(c):
    # backs sit on the bottom edge (like Vulpix's)
    f = cell(c, 0); bb = f.getbbox()
    out = Image.new('RGBA', (80, 80))
    out.alpha_composite(f, (8, 80 - bb[3]))
    return out.resize((160, 160), Image.NEAREST)

for d in ['Front', 'Back', 'Front shiny', 'Back shiny', 'Icons']: os.makedirs(f'{P}/{d}', exist_ok=True)
front(0).save(f'{P}/Front/NICKIT.png'); front(1).save(f'{P}/Front shiny/NICKIT.png')
back(2).save(f'{P}/Back/NICKIT.png'); back(3).save(f'{P}/Back shiny/NICKIT.png')

def icon_from(im):
    im = im.crop(im.getbbox())
    if im.width > 64 or im.height > 60: im.thumbnail((64, 60), Image.NEAREST)
    out = Image.new('RGBA', (128, 64))
    x = (64 - im.width) // 2
    out.alpha_composite(im, (x, 58 - im.height)); out.alpha_composite(im, (64 + x, 56 - im.height))
    return out
icon_from(flood_clear(Image.open(f'{SRC}/icon.png'))).save(f'{P}/Icons/NICKIT.png')

# Thievul (PokeAPI art: 2x fronts into 192x192, backs cropped into 160x160, like newmons.py)
def t_front(im): return im.resize((192, 192), Image.NEAREST)
def t_back(im):
    bb = im.getbbox(); w, h = bb[2] - bb[0], bb[3] - bb[1]
    s = 2   # (Britain: twice the size it came out at; a pixel or two off each side is fine)
    big = im.resize((96 * s, 96 * s), Image.NEAREST)
    cx = (bb[0] + bb[2]) * s // 2; top = bb[1] * s; vis = int(h * s * 0.68)
    out = Image.new('RGBA', (160, 160)); y0 = top + vis - 160
    out.alpha_composite(big.crop((cx - 80, y0, cx + 80, y0 + 160)))
    return out
L = lambda f: Image.open(f'{SRC}/{f}').convert('RGBA')
t_front(L('t_front.png')).save(f'{P}/Front/THIEVUL.png'); t_front(L('t_front_shiny.png')).save(f'{P}/Front shiny/THIEVUL.png')
t_back(L('t_back.png')).save(f'{P}/Back/THIEVUL.png'); t_back(L('t_back_shiny.png')).save(f'{P}/Back shiny/THIEVUL.png')
ic = L('t_icon.png'); ic = ic.crop(ic.getbbox()); ic = ic.resize((ic.width * 2, ic.height * 2), Image.NEAREST)
icon_from(ic).save(f'{P}/Icons/THIEVUL.png')
os.makedirs(f'{GAME}/Audio/SE/Cries', exist_ok=True)
for n in ('NICKIT', 'THIEVUL'):
    if os.path.exists(f'{SRC}/{n.lower()}.ogg'): os.system(f'cp "{SRC}/{n.lower()}.ogg" "{GAME}/Audio/SE/Cries/{n}.ogg"')
print('done')
