# Galilee town map: 3x zoom of the game map (a 320x213 crop of Britain's 960x640 blank, scaled to
# 480x320) with the Sea of Galilee right of centre; edges only lightly rounded.
from PIL import Image, ImageFilter
import numpy as np, sys
src=Image.open('blank960.png').convert('RGB')
PAL=[(231,160,64),(233,208,128),(206,222,235),(227,223,173)]
BOOST={(206,222,235):1.12}
CX=float(sys.argv[1]) if len(sys.argv)>1 else 0.66      # where the lake's centre sits, across
SIG=float(sys.argv[2]) if len(sys.argv)>2 else 1.4
LAKE=(585,88); CW,CH=320,320*2/3
x0=LAKE[0]-CW*CX; y0=max(0,LAKE[1]-CH*0.40)
box=(x0,y0,x0+CW,y0+CH)
a=np.array(src); h,w=320,480; score=np.full((h,w),-1.0); out=np.zeros((h,w,3),np.uint8)
for c in PAL:
    m=Image.fromarray(((a==c).all(-1)*255).astype(np.uint8)).crop(tuple(int(round(v)) for v in box))
    m=m.resize((w,h),Image.BILINEAR).filter(ImageFilter.GaussianBlur(SIG))
    s=np.array(m,float)*BOOST.get(c,1.0); win=s>score; score[win]=s[win]; out[win]=c
Image.fromarray(out).save('galilee_3x.png')
print('crop', [round(v) for v in box])
