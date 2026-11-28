# Quest log art in the RTJ menu colors. Writes Graphics/UI/Quests/*.png
from PIL import Image, ImageDraw
OUT = '/home/claude/bible-player/game/Graphics/UI/Quests'
CREAM=(244,233,204); TAN=(186,151,107); DARK=(84,55,32); DARKER=(67,42,24); WOOD=(135,95,58); LT=(213,192,148); SEL=(232,214,170); GREEN=(40,120,50)
def panel(d, box, fill=CREAM, r=6):
    x0,y0,x1,y1 = box
    d.rounded_rectangle((x0,y0,x1,y1), radius=r, fill=DARKER)
    d.rounded_rectangle((x0+2,y0+2,x1-2,y1-2), radius=r-1, fill=fill)
bg = Image.new('RGBA', (512,384), TAN); d = ImageDraw.Draw(bg)
d.rectangle((0,0,512,44), fill=WOOD); d.rectangle((0,42,512,46), fill=DARK)
panel(d, (10,56,226,374)); panel(d, (236,56,502,374))
d.line((256,98,482,98), fill=TAN, width=2); d.line((256,300,482,300), fill=TAN, width=2)
bg.save(f'{OUT}/bg.png')
for name, fill in (('tab_on', CREAM), ('tab_off', LT)):
    t = Image.new('RGBA', (192,32)); panel(ImageDraw.Draw(t), (0,0,191,31), fill=fill); t.save(f'{OUT}/{name}.png')
r = Image.new('RGBA', (204,48)); ImageDraw.Draw(r).rounded_rectangle((0,0,203,47), radius=5, fill=SEL); r.save(f'{OUT}/row_sel.png')
for name, on in (('check_off', False), ('check_on', True)):
    c = Image.new('RGBA', (18,18)); cd = ImageDraw.Draw(c)
    cd.rectangle((0,0,17,17), outline=DARK, width=2, fill=CREAM)
    if on: cd.line((3,9,8,14), fill=GREEN, width=3); cd.line((8,14,16,3), fill=GREEN, width=3)
    c.save(f'{OUT}/{name}.png')
b = Image.new('RGBA', (260,58)); bd = ImageDraw.Draw(b)
bd.rounded_rectangle((0,0,259,57), radius=6, fill=DARKER)
bd.rounded_rectangle((2,2,257,55), radius=5, fill=WOOD)
bd.rounded_rectangle((6,6,253,51), radius=4, fill=CREAM)
b.save(f'{OUT}/banner.png')
print('quest art written')
