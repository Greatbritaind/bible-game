from PIL import Image, ImageOps; import numpy as np, json, os
src=Image.open('/mnt/user-data/uploads/a1cd4989-image.png').convert('RGBA'); a=np.array(src)
bgm=(np.abs(a[:,:,:3].astype(int)-[115,197,165]).sum(2)<40); a[bgm]=[0,0,0,0]; src=Image.fromarray(a)
L=json.load(open('all.json')); os.makedirs('sheets',exist_ok=True)
def cell(n,i):
  s,e=n['frames'][i]; fr=src.crop((s,n['bot']-24,e,n['bot']))   # 24 tall, bottom aligned
  al=np.array(fr)[:,:,3]>0; rows=np.nonzero(al.any(1))[0]
  # keep only the sprite: drop anything above the first empty row found scanning up from the feet
  y=al.shape[0]-1
  while y>0 and al[y].any(): y-=1
  fa=np.array(fr); fa[:y+1]=0; fr=Image.fromarray(fa)
  c=Image.new('RGBA',(16,24)); c.alpha_composite(fr,((16-(e-s))//2,0)); return c
for k,n in enumerate(L):
  f=[cell(n,i) for i in range(len(n['frames']))]
  if len(f)==9: D=[f[0],f[3],f[0],f[4]]; U=[f[1],f[5],f[1],f[6]]; Lf=[f[2],f[7],f[2],f[8]]
  else: D=[f[0]]*4; U=[f[1]]*4; Lf=[f[2]]*4
  Rf=[ImageOps.mirror(x) for x in Lf]
  sh=Image.new('RGBA',(64,96))
  for r,row in enumerate([D,Lf,Rf,U]):
    for c,x in enumerate(row):
      up = 1 if (c in (0,2) or len(f)==3) else 0   # standing frames sit 1px higher, so walking frames bob down 1px (like the game's own sheets)
      sh.alpha_composite(x.crop((0,up,16,24)),(c*16,r*24))
  sh=sh.resize((128,192),Image.NEAREST); sh.save(f'sheets/E{k+1:03d}.png')
print(len(L))
