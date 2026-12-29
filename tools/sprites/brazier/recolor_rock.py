# Brazier recolored to Britain's rock palette (Dec 29): purples -> the rocks' olive greys.
from PIL import Image
MAP = {(66,44,62):(56,48,39), (92,75,88):(96,96,75), (104,94,110):(120,120,91), (121,105,101):(120,120,91),
       (132,112,136):(144,144,129), (148,128,148):(178,178,163), (174,153,172):(208,208,193)}
for src, dst in (('brazier_sheet16.png','brazier_sheet16_rock.png'), ('brazier_unlit16.png','brazier_unlit16_rock.png')):
    im = Image.open(src).convert('RGBA'); px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r,g,b,a = px[x,y]
            if a == 255 and (r,g,b) in MAP: px[x,y] = MAP[(r,g,b)] + (255,)
    im.save(dst)
s = Image.open('brazier_sheet16_rock.png'); s.resize((128,128), Image.NEAREST).save('brazier_sheet32_rock.png')
fr = [s.crop((i*16,0,i*16+16,16)) for i in range(4)]
g = [Image.alpha_composite(Image.new('RGBA',(16,16),(170,140,95,255)), f).resize((128,128),Image.NEAREST).convert('P') for f in fr]
g[0].save('brazier.gif', save_all=True, append_images=g[1:], duration=150, loop=0)
prev = Image.new('RGBA',(72,16),(170,140,95,255))
for i,f in enumerate([Image.open('brazier_unlit16_rock.png')]+fr): prev.alpha_composite(f,(i*14 if i==0 else 8+i*16,0))
prev.resize((576,128),Image.NEAREST).save('preview_rock.png')
