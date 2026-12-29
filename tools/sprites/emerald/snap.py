# Emerald frames use near-twin colors (e.g. 99,0,25 and 99,0,24) in some walking frames: snap each to its
# most-used twin so every frame recolors the same way.
from PIL import Image; import json, collections, sys
def snap(path):
  im=Image.open(path).convert('RGBA'); px=im.load(); W,H=im.size
  cnt=collections.Counter(px[x,y][:3] for y in range(H) for x in range(W) if px[x,y][3])
  order=[c for c,_ in cnt.most_common()]; to={}
  for i,c in enumerate(order):
    for d in order[:i]:
      if d not in to and max(abs(a-b) for a,b in zip(c,d))<=10: to[c]=d; break
  for y in range(H):
    for x in range(W):
      p=px[x,y]
      if p[3] and p[:3] in to: px[x,y]=to[p[:3]]+(p[3],)
  im.save(path); return len(to)
K=json.load(open('keep28.json')); n=0
for e in K:
  f=e['img'].split('/')[-1]; n+=snap('sheets/'+f); snap(f"rc/{e['id']}_before.png")
print('snapped', n)
