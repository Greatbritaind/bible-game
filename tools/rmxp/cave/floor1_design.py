# Level 1 (Mt. Moon 1F style, original shapes): 48x40, one big cave room broken up by rock islands
W,H=48,40
G=[['#']*W for _ in range(H)]
def floor_rect(x0,y0,x1,y1):
    for y in range(y0,y1+1):
        for x in range(x0,x1+1): G[y][x]='.'
def rock_rect(x0,y0,x1,y1, round_=True):
    for y in range(y0,y1+1):
        for x in range(x0,x1+1):
            if round_ and (x in (x0,x1)) and (y in (y0,y1)) and x1-x0>=3 and y1-y0>=3: continue  # rounded corners
            G[y][x]='#'
# the big room, with stepped corners
floor_rect(3,3,44,35)
steps=[(3,3,7,4),(3,5,4,6),(41,3,44,4),(43,5,44,6),(3,33,5,35),(3,31,3,32),(41,34,44,35),(43,32,44,33)]
for r in steps: rock_rect(*r, round_=False)
# a rock spur from the top wall (like Mt. Moon's long wall), and islands
rock_rect(16,2,18,16,False)          # long spur down from the top
rock_rect(15,14,19,16)               # its rounded foot
rock_rect(23,7,30,9); rock_rect(33,7,40,9)   # two long ridges, top middle
rock_rect(25,11,27,22)               # tall pillar
rock_rect(4,18,11,20); rock_rect(9,18,11,24)  # L-shaped ridge, left
rock_rect(14,23,23,25)               # long low ridge, middle left
rock_rect(31,16,33,27)               # tall pillar, middle
rock_rect(38,14,40,21); rock_rect(38,23,40,30)  # two pillars, right
rock_rect(20,28,22,35,False); rock_rect(19,28,23,30)  # pillar from the bottom wall
rock_rect(26,27,33,29)               # low ridge, bottom middle
rock_rect(35,28,37,33)               # short pillar, bottom right
rock_rect(12,30,14,35,False)         # stub from the bottom wall, left
# entrance: a gap in the bottom wall
for y in (36,37): G[y][24]='.'; G[y][25]='.'
feat={}
def put(c,x,y):
    assert G[y][x]=='.', (c,x,y,G[y][x]); feat[(x,y)]=c
# ladders down (3), trainers (7), items (6), rock clusters, craters
for x,y in [(8,7),(36,12),(22,20)]: put('L',x,y)
for x,y in [(10,11),(29,4),(36,19),(7,26),(28,24),(42,31),(17,33)]: put('T',x,y)
for x,y in [(5,9),(29,13),(42,11),(6,32),(35,24),(15,21)]: put('I',x,y)
for x,y in [(13,8),(22,11),(41,24),(4,27),(30,32)]: put('o',x,y)
for x,y in [(10,5),(34,5),(5,15),(23,31),(43,17)]: put('c',x,y)
put('E',24,37)
if __name__=='__main__':
    for y in range(H): print(''.join(feat.get((x,y),G[y][x]) for x in range(W)))
