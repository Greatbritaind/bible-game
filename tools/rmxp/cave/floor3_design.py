# Level 3 (Mt. Moon B2F style): one big floor split into walled rooms; grunts stand in the gaps.
# Up ladders sit under level 2's ladders down: (19,20) (52,24) (5,30) (34,32) (46,32).
# (46,32) is the only way into the leader's pocket (bottom right): go up at (34,32) into level 2's
# lone room, walk across it, and come down at (46,32).
W,H=60,40
G=[['#']*W for _ in range(H)]
def fl(x0,y0,x1,y1,c='.'):
    for y in range(y0,y1+1):
        for x in range(x0,x1+1): G[y][x]=c
rk=lambda *a: fl(*a,c='#')
fl(3,3,56,36)                                   # the whole floor (54x34 inside a thick border)
rk(3,3,5,4); rk(54,3,56,4); rk(3,35,4,36)       # stepped corners
# top-left room (gap x 11-12)
rk(3,12,20,13); rk(19,3,20,13); fl(11,12,12,13)
# top-right room (gap x 46-47)
rk(38,3,39,13); rk(38,12,56,13); fl(46,12,47,13)
# a ridge across the middle (gap x 27-29; open past x 50)
rk(3,22,26,23); rk(30,22,50,23)
# the leader's pocket, bottom right: closed on every side
rk(38,27,39,36); rk(38,27,56,28)
# islands
rk(24,6,31,8); rk(8,16,13,18); rk(32,16,36,18); rk(42,17,46,19); rk(14,28,18,31); rk(26,27,29,32)
feat={}
def put(c,x,y):
    assert G[y][x]=='.',(c,x,y,G[y][x]); feat[(x,y)]=c
for x,y in [(19,20),(52,24),(5,30),(34,32),(46,32)]: put('U',x,y)
# grunts at the gaps and choke points; the leader in the pocket with two prizes behind him
for x,y in [(11,14),(46,14),(28,21),(36,25)]: put('T',x,y)
put('B',50,31)
put('P',53,30); put('P',53,32)                  # the two prizes (pick one, like Mt. Moon's fossils)
for x,y in [(5,6),(54,6),(30,4),(8,26)]: put('I',x,y)
for x,y in [(16,6),(44,34)]: put('H',x,y)
for x,y in [(13,8),(48,8),(21,33),(4,20)]: put('o',x,y)
for x,y in [(26,13),(9,33),(47,21)]: put('c',x,y)
put('E',55,34)                                  # the way out (not joined yet)
if __name__=='__main__':
    for y in range(H): print(''.join(feat.get((x,y),G[y][x]) for x in range(W)))
