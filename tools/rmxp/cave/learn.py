# learn which tiles go where from Britain's Nazareth Caves (map 120): floor = L1 empty or passable (not the rock fill)
import json, collections
S='/tmp/claude-0/-home-claude/5814e8cd-8e0d-5b58-b35b-15ab18587543/scratchpad/cave/'
T=json.load(open(S+'train.json')); pas=T['pas']
ROCK=1993
def grid(m):
    w,h,d=m['w'],m['h'],m['d']
    L=lambda z,x,y: d[x+y*w+z*w*h]
    F=[[False]*w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            l1=L(1,x,y)
            F[y][x]= l1==0 or (pas[l1]==0 and l1!=ROCK)
    return w,h,L,F
N8=[(-1,-1),(0,-1),(1,-1),(-1,0),(1,0),(-1,1),(0,1),(1,1)]
def sig(F,w,h,x,y):
    s=0
    for i,(dx,dy) in enumerate(N8):
        xx,yy=x+dx,y+dy
        if 0<=xx<w and 0<=yy<h and F[yy][xx]: s|=1<<i
    return s
tab=collections.defaultdict(collections.Counter)
for key in ['120']:
    w,h,L,F=grid(T[key])
    for y in range(h):
        for x in range(w):
            k=(F[y][x],sig(F,w,h,x,y))
            tab[k][(L(0,x,y),L(1,x,y),L(2,x,y))]+=1
out={f"{int(f)}:{s}":c.most_common(1)[0][0] for (f,s),c in tab.items()}
json.dump(out,open(S+'table.json','w'))
print(len(out))
