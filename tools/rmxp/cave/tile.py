# turn a design (G grid + features) into RMXP layers with the tiles learned from Nazareth Caves
import json, sys, importlib
S='/tmp/claude-0/-home-claude/5814e8cd-8e0d-5b58-b35b-15ab18587543/scratchpad/cave/'
sys.path.insert(0,S)
D=importlib.import_module(sys.argv[1])
W,H,G,feat=D.W,D.H,D.G,D.feat
tab={tuple(map(int,k.split(':'))):v for k,v in json.load(open(S+'table.json')).items()}
F=[[G[y][x]!='#' for x in range(W)] for y in range(H)]
N8=[(-1,-1),(0,-1),(1,-1),(-1,0),(1,0),(-1,1),(0,1),(1,1)]
WT=[1,4,1,4,4,1,4,1]
def sig(x,y):
    s=0
    for i,(dx,dy) in enumerate(N8):
        xx,yy=x+dx,y+dy
        if 0<=xx<W and 0<=yy<H and F[yy][xx]: s|=1<<i
    return s
miss=set()
def look(f,s):
    if (f,s) in tab: return tab[(f,s)]
    best=min((k for k in tab if k[0]==f), key=lambda k: sum(WT[i] for i in range(8) if ((k[1]^s)>>i)&1))
    miss.add((f,s,best[1])); return tab[best]
L=[[0]*(W*H) for _ in range(3)]
for y in range(H):
    for x in range(W):
        t=look(int(F[y][x]),sig(x,y))
        L[0][x+y*W]=t[0]; L[1][x+y*W]=t[1]
for (x,y),c in feat.items():
    i=x+y*W
    if c=='L': L[2][i]=2070
    if c=='U': L[2][i]=2077
    if c=='c':
        for dx,dy,t in [(0,0,2096),(1,0,2097),(0,1,2104),(1,1,2105)]: L[2][(x+dx)+(y+dy)*W]=t
    if c=='o':
        for dx,dy,t in [(0,0,2093),(1,0,2095),(0,1,2094)]:
            if F[y+dy][x+dx]: L[2][(x+dx)+(y+dy)*W]=t
json.dump({'w':W,'h':H,'layers':L,'feat':[[x,y,c] for (x,y),c in feat.items()]},open(S+sys.argv[1]+'.json','w'))
print('missing signatures used fallback:',len(miss))
