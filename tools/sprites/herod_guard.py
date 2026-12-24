from PIL import Image
SRC='/home/claude/bible-player/game/Graphics/Characters/aRoman Soldier1.png'
big=Image.open(SRC).convert('RGBA')
im=big.resize((64,96),Image.NEAREST)  # art is drawn at 2x
W,H=16,24
RED={(171,40,39):(214,162,70),(161,38,35):(204,152,64),(122,25,26):(170,116,44),(135,28,29):(184,128,50),(109,22,23):(150,100,38),(50,28,26):(98,62,26)}
PURP={(137,137,142):(176,116,212),(108,108,113):(138,76,182),(97,97,101):(120,64,164),(93,93,97):(120,64,164),(69,70,72):(94,48,132),(54,54,56):(76,38,110),(42,44,46):(62,30,92),(22,24,24):(40,20,60)}
GRAY={(137,137,142):(248,216,128),(108,108,113):(214,162,70),(97,97,101):(190,136,52),(93,93,97):(190,136,52),
      (69,70,72):(150,98,38),(54,54,56):(118,76,30),(42,44,46):(98,62,26),(22,24,24):(62,38,18)}
BLK=(0,0,0,255); T=(0,0,0,0)
SH_OUT=(40,24,10,255); SH_RIM=(214,162,70,255); SH_RIMD=(150,98,38,255); SH_HI=(248,216,128,255)
SH_FIELD=(104,52,148,255); SH_FIELD2=(140,76,186,255); BOSS=(248,216,128,255)
SHAFT=(96,66,40,255); TIP=(232,200,120,255); TIPD=(160,110,44,255)

def frame(fx,fy):
    return im.crop((fx*W,fy*H,fx*W+W,fy*H+H))

def decrest(f):
    px=f.load()
    red=lambda p: p[3] and p[:3] in RED
    solid=lambda p: p[3] and p[:3] not in RED
    was=set()
    for y in range(12):
        for x in range(W):
            if red(px[x,y]): was.add((x,y))
    new={}
    for (x,y) in was:
        L=[px[i,y] for i in range(x) if solid(px[i,y])]
        R=[px[i,y] for i in range(x+1,W) if solid(px[i,y])]
        below=any(solid(px[x,j]) and (x,j) not in was for j in range(y+1,13))
        if L and R and below:
            # nearest non-red neighbour colour on this row
            for d in range(1,W):
                for i in (x-d,x+d):
                    if 0<=i<W and solid(px[i,y]): new[(x,y)]=px[i,y]; break
                if (x,y) in new: break
        else: new[(x,y)]=T
    for k,v in new.items(): px[k]=v
    # outline where crest was cut away
    for (x,y) in was:
        if px[x,y][3]==0:
            for dx,dy in ((0,1),(1,0),(-1,0)):
                i,j=x+dx,y+dy
                if 0<=i<W and 0<=j<H and px[i,j][3] and px[i,j][:3]!=(0,0,0):
                    px[x,y]=BLK; break
    return f

def recolor(f):
    px=f.load()
    for y in range(H):
        for x in range(W):
            p=px[x,y]
            if p[3]:
                c=p[:3]
                if c in RED: px[x,y]=RED[c]+(255,)
                elif c in GRAY: px[x,y]=(GRAY[c] if y<=13 else PURP[c])+(255,)
    return f

def shield(cx,cy,back=False):
    s=Image.new('RGBA',(W,H),T); px=s.load()
    for y in range(H):
        for x in range(W):
            d=((x-cx)**2+(y-cy)**2)**.5
            if d<=4.6:
                if d>3.9: c=SH_OUT
                elif back: c=SH_RIMD if d>3.0 else (118,76,30,255)
                elif d>3.0: c=SH_HI if (x<cx and y<cy) else (SH_RIM if y<=cy else SH_RIMD)
                elif d<=0.75: c=BOSS
                else: c=SH_FIELD2 if (x<cx and y<cy) else SH_FIELD
                px[x,y]=c
    return s

def spear(x,y0,y1):
    s=Image.new('RGBA',(W,H),T); px=s.load()
    # leaf-shaped tip with outline
    tip={(x,y0):TIP,(x-1,y0+1):TIP,(x,y0+1):TIP,(x+1,y0+1):TIPD,(x-1,y0+2):TIPD,(x,y0+2):TIP,(x+1,y0+2):TIPD,(x,y0+3):TIPD}
    for (i,j),c in tip.items():
        for dx,dy in ((0,-1),(0,1),(-1,0),(1,0)):
            a,b=i+dx,j+dy
            if 0<=a<W and 0<=b<H and (a,b) not in tip: px[a,b]=BLK
    for (i,j),c in tip.items():
        if 0<=i<W and 0<=j<H: px[i,j]=c
    for j in range(y0+4,y1+1):
        if 0<=j<H: px[x,j]=SHAFT
    return s

# pull in the back of the helmet in side views (the crest left a bulge there)
BACK={2:10,3:11,4:12,5:12,6:12,7:12,8:12,9:12,10:11,11:11,12:10}  # row from top -> outline x (facing left)
def trimback(f,mirror):
    from PIL import ImageOps
    if mirror: f=ImageOps.mirror(f)
    px=f.load(); t=top(f)
    for r,ox in BACK.items():
        y=t+r
        for x in range(ox,W):
            if x==ox:
                if px[x,y][3]: px[x,y]=BLK
            else: px[x,y]=T
    if mirror: f=ImageOps.mirror(f)
    return f

def top(f):
    a=f.getchannel('A'); bb=a.getbbox(); return bb[1]

out=Image.new('RGBA',(64,96),T)
# per direction: (spear x, behind?), (shield cx, cy, behind?)
cfg={0:((1,False),(12.5,16.5,False)),   # down
     1:((10,True),(9.5,16.5,False)),       # left
     2:((5,False),(6.5,16.5,True)),      # right
     3:((14,False),(2.5,15.5,True))}    # up
SK=[(239,211,169),(223,186,142)]
def hands(f):
    px=f.load()
    return [(x,y) for y in range(16,H) for x in range(W) if px[x,y][3] and px[x,y][:3] in SK]
def centre(pts):
    xs=[p[0] for p in pts]; ys=[p[1] for p in pts]
    import math
    return min(xs),min(ys),math.floor(sum(xs)/len(xs))+.5,math.floor(sum(ys)/len(ys))+.5
def overlay(dst,src,pts):
    d=dst.load(); s_=src.load()
    for p in pts: d[p]=s_[p]
OPP={0:0,1:3,2:2,3:1}   # the far hand swings opposite the near hand
for fy in range(4):
    for fx in range(4):
        raw=frame(fx,fy); f=recolor(decrest(raw.copy()))
        if fy in (1,2): f=trimback(f,fy==2)
        t=top(raw); hp=hands(raw)
        c=Image.new('RGBA',(W,H),T)
        head=[(x,y) for y in range(0,t+14) for x in range(W) if f.getpixel((x,y))[3]]
        if fy in (0,3):
            L=[p for p in hp if p[0]<4] or [(1,17)]; R=[p for p in hp if p[0]>11] or [(13,17)]
            if fy==0: sp_h,sh_h=L,R
            else: sp_h,sh_h=R,L
            sx,sy,_,_=centre(sp_h); _,_,cx,cy=centre(sh_h)
            sp=spear(sx,sy-17,sy+4); 
            if fy==0:
                c.alpha_composite(f); c.alpha_composite(sp); overlay(c,f,sp_h)
                c.alpha_composite(shield(min(cx,12.5),cy))
            else:
                c.alpha_composite(shield(cx-1,cy-1,back=True)); c.alpha_composite(f); c.alpha_composite(sp); overlay(c,f,sp_h)
        else:
            near=hp; far=hands(frame(OPP[fx],fy))
            if fy==1:   # facing left: shield on the near hand, spear in the far hand (behind)
                sx,sy,_,_=centre(far); _,_,cx,cy=centre(near)
                c.alpha_composite(spear(sx,sy-17,sy+4)); c.alpha_composite(f); c.alpha_composite(shield(cx,cy))
            else:       # facing right: spear in the near hand (in front, behind the head), shield on the far hand (behind)
                sx,sy,_,_=centre(near); _,_,cx,cy=centre(far)
                c.alpha_composite(shield(cx,cy-1,back=True)); c.alpha_composite(f)
                c.alpha_composite(spear(sx,sy-17,sy+4)); overlay(c,f,near)
        out.paste(c,(fx*W,fy*H))
sheet=out.resize((128,192),Image.NEAREST)
sheet.save('aHerod Guard.png')
# preview: Roman vs Herod's guard, 4 directions, on grass, 3x
G=(112,200,160,255)
pv=Image.new('RGBA',(4*32*2+48,48*2+40),(70,70,70,255))
row=[]
for k,src in enumerate([big,sheet]):
    for d in range(4):
        tile=Image.new('RGBA',(32,48),G); tile.alpha_composite(src.crop((0,d*48,32,d*48+48)))
        pv.paste(tile,(16+d*32+k*(4*32+16),20))
    for d in range(4):
        tile=Image.new('RGBA',(32,48),G); tile.alpha_composite(src.crop((32,d*48,64,d*48+48)))
        pv.paste(tile,(16+d*32+k*(4*32+16),20+48+8))
pv=pv.resize((pv.width*3,pv.height*3),Image.NEAREST); pv.save('preview.png')
sheet.resize((384,576),Image.NEAREST).save('sheet3x.png')
