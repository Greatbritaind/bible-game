from PIL import Image; import json, colorsys, shutil
exec(open('recolor.py').read().split("labels=[]")[0].split("SCHEMES=")[0])   # ramps, HAIR, SKINMAP, lum
HAIR['brown']=[(110,76,50),(86,60,40),(64,44,30),(44,30,22)]
K={e['id']:e for e in json.load(open('keep28.json'))}
# per sprite: (hair, base, accent)
PLAN={'Emerald_001':('black','linen','madder'),'Emerald_002':('brown','blue','linen'),'Emerald_004':('black','madder','linen'),
      'Emerald_007':('black','olive','linen'),'Emerald_015':('grey','linen','blue'),'Emerald_025':('black','blue','madder'),
      'Emerald_042':('brown','linen','ochre'),'Emerald_045':('black','blue','linen'),'Emerald_058':('black','linen','madder'),
      'Emerald_079':('black','ochre','blue'),'Emerald_089':('black','white','madder'),'Emerald_090':('black','madder','linen'),
      'Emerald_096':('black','blue','ochre'),'Emerald_097':('grey','grey','linen')}
def lum(c): return 0.299*c[0]+0.587*c[1]+0.114*c[2]
def near_skin(c):
  best=min(SKINMAP,key=lambda k:sum((a-b)**2 for a,b in zip(c,k))); d=sum((a-b)**2 for a,b in zip(c,best))**.5
  return best if d<45 else None
def ramp_map(cols, ramp):
  cs=sorted(cols,key=lum,reverse=True); n=len(cs)
  if n==0: return {}
  if n==1: return {cs[0]:ramp[1]}
  if n==2: return {cs[0]:ramp[1],cs[1]:ramp[2]}
  return {c:ramp[round(i*3/(n-1))] for i,c in enumerate(cs)}
out=[]
SPLIT={'Emerald_089':(15,27)}
for sid,(hr,base,acc) in PLAN.items():
  e=K[sid]; src=Image.open(f'rc/{sid}_before.png').convert('RGBA'); im=src.copy(); px=im.load()
  W,Hh=im.size; fw,fh=W//4,Hh//4
  allc={}
  for y in range(Hh):
    for x in range(W):
      p=px[x,y]
      if p[3]: allc.setdefault(p[:3],0); allc[p[:3]]+=1
  # hair: colors filling the top of the back view (row 3, col 0)
  up=src.crop((0,3*fh,fw,4*fh)); upx=up.load()
  ys=[y for y in range(fh) for x in range(fw) if upx[x,y][3]]; t,b=min(ys),max(ys)
  hc={}
  for y in range(t, t+int((b-t)*0.45)):
    for x in range(fw):
      p=upx[x,y]
      if p[3]: hc[p[:3]]=hc.get(p[:3],0)+1
  mp={}; skin=[]; hair=[]; keep=[]
  for c in allc:
    h,l,s=colorsys.rgb_to_hls(*[v/255 for v in c])
    if sid not in SPLIT and l<0.22 and c!=(0,0,0) and s>0.4 and hc.get(c,0)>=20: hair.append(c); continue
    if l<0.22 or c==(255,255,255) and allc[c]<30: keep.append(c); continue
    if sid not in SPLIT and c not in SKINMAP and hc.get(c,0)>=6: hair.append(c); continue
    k=c if c in SKINMAP else near_skin(c)
    if k: mp[c]=SKINMAP[k]; continue
  mp.update(ramp_map(hair, HAIR[hr]))
  rest=[c for c in allc if c not in mp and c not in keep]
  groups={}
  for c in rest:
    h,l,s=colorsys.rgb_to_hls(*[v/255 for v in c]); key='g' if s<0.15 else int((h*360+15)//30)%12
    groups.setdefault(key,[]).append(c)
  order=sorted(groups,key=lambda k:-sum(allc[c] for c in groups[k]))
  ramps=[base,acc,'tan','linen','walnut']
  for i,k in enumerate(order): mp.update(ramp_map(groups[k],R[ramps[min(i,4)]]))
  split = SPLIT.get(sid)
  hm = ramp_map([c for c in allc if c!=(0,0,0) and c not in SKINMAP and not near_skin(c)], HAIR[hr]) if split else {}
  for y in range(Hh):
    for x in range(W):
      p=px[x,y]
      if not p[3]: continue
      fy=y%fh; row=y//fh
      col=x//fw; lim=((split[0] if row==0 else split[1])+(2 if col in (1,3) else 0)) if split else 0
      if split and fy <= lim and p[:3] in hm: px[x,y]=hm[p[:3]]+(p[3],)
      elif p[:3] in mp: px[x,y]=mp[p[:3]]+(p[3],)
  im.save(f'rc/{sid}_after2.png')
  out.append(sid)
o=Image.new('RGBA',(len(out)*70,100),(140,190,140,255))
for i,s in enumerate(out):
  a=Image.open(f'rc/{s}_after2.png')
  o.alpha_composite(a.crop((0,0,32,48)),(i*70,0)); o.alpha_composite(a.crop((32,0,64,48)),(i*70+34,0))
  o.alpha_composite(a.crop((0,144,32,192)),(i*70,50)); o.alpha_composite(a.crop((32,48,64,96)),(i*70+34,50))
o.resize((o.width*2,o.height*2),Image.NEAREST).save('redo.png'); print(out)
