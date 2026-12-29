from PIL import Image; import numpy as np, json
im=Image.open('/mnt/user-data/uploads/a1cd4989-image.png').convert('RGB'); a=np.array(im).astype(int)
fg=(np.abs(a-[115,197,165]).sum(2)!=0)
from scipy import ndimage
lab,n=ndimage.label(fg); sl=ndimage.find_objects(lab)
comps=[(s[0].start,s[1].start,s[0].stop,s[1].stop) for s in sl if 12<=s[0].stop-s[0].start<=24 and 8<=s[1].stop-s[1].start<=20]
BLK=[(0,62,165,348),(170,70,335,348),(336,70,500,348),(500,70,662,348),(664,70,830,352),
     (0,350,170,600),(172,350,335,690),(336,350,500,690),(500,350,662,520)]
out=[]
for bi,(X0,Y0,X1,Y1) in enumerate(BLK):
  bots=sorted(set(c[2] for c in comps if X0<=c[1]<X1 and Y0<=c[0]<Y1))
  rows=[]
  for b in bots:
    if rows and b-rows[-1][-1]<=2: rows[-1].append(b)
    else: rows.append([b])
  for r in rows:
    bot=max(r); top=bot-22
    band=fg[top:bot, X0:X1]
    occ=band.any(0); runs=[]; x=0
    while x<occ.size:
      if occ[x]:
        s=x
        while x<occ.size and occ[x]: x+=1
        runs.append([s+X0,x+X0])
      else: x+=1
    rr=[]
    for s,e in runs:
      w=e-s
      if 26<=w<=36: rr+=[[s,s+w//2],[s+w//2,e]]
      elif 8<=w<=20: rr.append([s,e])
    groups=[]
    for q in rr:
      if groups and q[0]-groups[-1][-1][1]<8: groups[-1].append(q)
      else: groups.append([q])
    for g in groups:
      if len(g) in (9,3):
        # real top: first fg row in band among frames
        tops=[top+np.nonzero(fg[top:bot,s:e].any(1))[0].min() for s,e in g]
        out.append({'blk':bi,'top':int(min(tops)),'bot':int(bot),'frames':[[int(s),int(e)] for s,e in g]})
print(len(out)); import collections; print(collections.Counter(len(n['frames']) for n in out))
json.dump(out,open('all.json','w'))
from PIL import ImageDraw
d=ImageDraw.Draw(im)
for n in out: d.rectangle((n['frames'][0][0]-1,n['top']-1,n['frames'][-1][1],n['bot']),outline=(255,0,0))
im.resize((im.width*2,im.height*2),Image.NEAREST).save('cover.png')
