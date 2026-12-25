import random
from PIL import Image, ImageDraw
random.seed(11)
A,B=(244,232,214),(124,114,107)
RAMP=[tuple(round(A[i]+(B[i]-A[i])*k/15) for i in range(3))+(255,) for k in range(16)]
O=(42,42,42,255)
def chunk(poly_top, poly_front, size=16):
    """poly_top: top face polygon, poly_front: front face polygon (1x pixel coords)"""
    m=Image.new('L',(size,size),0); d=ImageDraw.Draw(m)
    d.polygon(poly_front,fill=1); d.polygon(poly_top,fill=2)
    im=Image.new('RGBA',(size,size),(0,0,0,0)); px=im.load(); mp=m.load()
    for y in range(size):
        for x in range(size):
            if mp[x,y]==2: px[x,y]=random.choice(RAMP[:8])
            elif mp[x,y]==1: px[x,y]=random.choice(RAMP[4:])
    # outline
    out=im.copy(); op=out.load()
    for y in range(size):
        for x in range(size):
            if px[x,y][3]==0: continue
            edge=any(not(0<=x+dx<size and 0<=y+dy<size) or px[x+dx,y+dy][3]==0 for dx,dy in ((1,0),(-1,0),(0,1),(0,-1)))
            if edge: op[x,y]=O
    return out,mp
# (a) a broken block: square block with the top-right corner knocked off and a crack
a,_=chunk([(2,4),(9,4),(12,6),(13,8),(2,8)], [(2,8),(13,8),(14,9),(14,15),(1,15),(1,8)])
ap=a.load()
for x,y in [(7,9),(7,10),(8,11),(8,12),(9,13),(9,14)]: ap[x,y]=(72,67,65,255)   # crack
# (b) a smaller broken piece, tipped over
b,_=chunk([(4,8),(10,8),(12,9),(5,10)], [(4,10),(5,10),(12,9),(13,10),(12,14),(4,14),(3,12)])
# (c) chips and dust on the ground (walkable)
c=Image.new('RGBA',(16,16),(0,0,0,0)); cp=c.load()
for _ in range(9):
    x=random.randint(1,13); y=random.randint(2,13); s=random.choice((1,1,2))
    for dy in range(s):
        for dx in range(s+1): cp[x+dx,y+dy]=random.choice(RAMP[:10])
    cp[x,y+s]=(98,90,86,255)
for _ in range(10):
    cp[random.randint(0,15),random.randint(0,15)]=random.choice(RAMP[:6])
for n,im in zip('abc',(a,b,c)): im.save(f'debris_{n}.png')
pv=Image.new('RGBA',(16*3+8,16),(170,150,120,255))
for k,im in enumerate((a,b,c)): pv.alpha_composite(im,(k*20,0))
pv.resize((pv.width*10,160),Image.NEAREST).save('debris_preview.png')
