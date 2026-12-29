from PIL import Image; import json, colorsys, os
K=json.load(open('keep28.json'))
R={ # 4 stops: highlight, light, mid, dark
 'linen':[(240,232,212),(222,210,182),(186,170,138),(128,112,86)],
 'walnut':[(176,138,98),(150,112,76),(118,86,56),(80,58,38)],
 'blue':[(160,176,190),(124,142,160),(90,108,128),(58,72,90)],
 'tan':[(222,204,164),(198,178,136),(164,144,104),(112,96,68)],
 'grey':[(170,164,154),(136,130,120),(98,92,84),(62,58,54)],
 'madder':[(212,138,114),(184,100,80),(146,68,54),(102,44,36)],
 'ochre':[(232,206,128),(212,178,98),(176,140,64),(124,96,42)],
 'olive':[(184,186,140),(150,152,106),(114,116,76),(78,80,52)],
 'white':[(250,248,240),(232,226,212),(204,196,180),(160,152,136)],
}
HAIR={'black':[(84,70,60),(58,46,40),(40,32,28),(28,22,20)],'brown':[(132,96,66),(104,74,50),(78,54,36),(54,38,26)],
      'grey':[(214,210,202),(178,172,162),(138,132,122),(96,90,84)]}
SKINMAP={(255,214,181):(214,164,120),(255,197,148):(198,138,96),(222,148,115):(172,106,70),(222,150,115):(172,106,70),(222,154,115):(172,106,70),(123,66,66):(96,50,38),(123,65,66):(96,50,38)}
SCHEMES=[('linen','madder'),('walnut','linen'),('blue','linen'),('tan','ochre'),('linen','blue'),('grey','madder'),
         ('linen','olive'),('walnut','ochre'),('tan','blue'),('linen','walnut')]
def lum(c): return 0.299*c[0]+0.587*c[1]+0.114*c[2]
def ramp_map(cols, ramp):
  cs=sorted(cols,key=lum,reverse=True); n=len(cs); out={}
  for i,c in enumerate(cs):
    j=round(i*(len(ramp)-1)/max(1,n-1)) if n>1 else 1
    out[c]=ramp[min(j+ (1 if n<=2 else 0),3)] if n<=2 else ramp[j]
  return out
labels=[]; os.makedirs('rc',exist_ok=True)
for idx,e in enumerate(K):
  im=Image.open('sheets/'+e['img'].split('/')[-1]).convert('RGBA'); px=im.load()
  fr=im.crop((0,0,32,48)); fp=fr.load()
  info={}
  for y in range(48):
    for x in range(32):
      r,g,b,a=fp[x,y]
      if a: info.setdefault((r,g,b),[]).append(y)
  ys=[y for v in info.values() for y in v]; top,bot=min(ys),max(ys); H=bot-top+1
  groups={}; skin=[]; keep=set()
  for c,yl in info.items():
    h,l,s=colorsys.rgb_to_hls(*[v/255 for v in c])
    if l<0.16: keep.add(c); continue
    if c in SKINMAP: skin.append(c); continue
    key='grey' if s<0.15 else int((h*360+15)//30)%12
    groups.setdefault(key,[]).append(c)
  # hair = group sitting highest
  gy={k:sum(sum(info[c]) for c in v)/sum(len(info[c]) for c in v) for k,v in groups.items()}
  gn={k:sum(len(info[c]) for c in v) for k,v in groups.items()}
  hair=min(gy,key=gy.get) if gy and gy[min(gy,key=gy.get)]<top+H*0.35 else None
  cat=e['cat']; base,acc=SCHEMES[idx%len(SCHEMES)]
  hairramp='grey' if cat=='Elders' else ('brown' if idx%3==1 else 'black')
  mp={}
  mp.update({c:SKINMAP[c] for c in skin})
  if hair is not None: mp.update(ramp_map(groups[hair],HAIR[hairramp]))
  cloth=sorted([k for k in groups if k!=hair],key=lambda k:-gn[k])
  ramps=[base,acc,'walnut','linen','tan']
  for i,k in enumerate(cloth): mp.update(ramp_map(groups[k],R[ramps[min(i,len(ramps)-1)]]))
  for y in range(im.height):
    for x in range(im.width):
      r,g,b,a=px[x,y]
      if a and (r,g,b) in mp: px[x,y]=mp[(r,g,b)]+(a,)
  name=e['id']; im.save(f'rc/{name}_after.png')
  shutil=__import__('shutil'); shutil.copy('sheets/'+e['img'].split('/')[-1], f'rc/{name}_before.png')
  desc={'linen':'linen','walnut':'brown wool','blue':'faded blue','tan':'undyed tan','grey':'grey wool','madder':'madder red','ochre':'ochre','olive':'olive','white':'white linen'}
  labels.append({'id':name,'name':e['name'],'label':f"{e['name']}: {hairramp} hair, {desc[base]}, {desc[acc]} accent",'before':f'rc/{name}_before.png','after':f'rc/{name}_after.png'})
json.dump(labels,open('rc_labels.json','w'),indent=0)
o=Image.new('RGBA',(14*72,4*100),(140,190,140,255))
for i,l in enumerate(labels):
  b=Image.open(l['before']).crop((0,0,32,48)); a=Image.open(l['after']).crop((0,0,32,48))
  x=(i%14)*72; y=(i//14)*200
  o.alpha_composite(b,(x,y)); o.alpha_composite(a,(x+34,y)); o.alpha_composite(Image.open(l['after']).crop((0,144,32,192)),(x+34,y+50)); o.alpha_composite(Image.open(l['after']).crop((0,48,32,96)),(x,y+50))
o=o.resize((o.width*2//1,o.height*2//1),Image.NEAREST); o.save('rc_contact.png'); print(len(labels))
