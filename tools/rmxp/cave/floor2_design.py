# Level 2 (Mt. Moon B1F style): short separate tunnels in solid rock, each joining ladders.
# Up ladders sit right under level 1's ladders (8,7), (37,13), (24,13).
W,H=60,40
G=[['#']*W for _ in range(H)]
def fl(x0,y0,x1,y1):
    for y in range(y0,y1+1):
        for x in range(x0,x1+1): G[y][x]='.'
# A: under ladder 1, down a hall, then east to a ladder to level 3
fl(5,6,12,10); fl(6,10,8,21); fl(6,19,20,21)
# B: under ladder 2, east then south to a ladder to level 3
fl(34,12,41,16); fl(41,13,53,15); fl(51,15,53,25)
# C: under ladder 3, the long one: south, then all the way west
fl(21,12,27,16); fl(23,16,25,31); fl(5,29,25,31); fl(4,28,8,32)
# D: a room on its own with two ladders down (joins two parts of level 3)
fl(32,31,48,34); fl(31,32,32,33); fl(48,32,49,33)
feat={}
def put(c,x,y):
    assert G[y][x]=='.',(c,x,y); feat[(x,y)]=c
put('U',8,7); put('U',37,13); put('U',24,13)                 # up to level 1
put('L',19,20); put('L',52,24); put('L',5,30); put('L',34,32); put('L',46,32)   # down to level 3
put('H',7,15); put('H',15,30); put('H',40,33)                # hidden items
put('o',11,9); put('o',50,14); put('o',43,33)
put('c',22,30)
if __name__=='__main__':
    for y in range(H): print(''.join(feat.get((x,y),G[y][x]) for x in range(W)))
