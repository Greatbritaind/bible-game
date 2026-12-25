# Untouched marble block, same size and look as Britain's carved blocks (statue_block_full.png):
# top face rows 9-15 (lighter shades), edge line row 16, front rows 17-46 copied from her block.
import random
from PIL import Image
random.seed(3)
src=Image.open('tools/rmxp/art/statue_block_full.png').convert('RGBA')
A,B=(244,232,214),(124,114,107)
RAMP=[tuple(round(A[i]+(B[i]-A[i])*k/15) for i in range(3))+(255,) for k in range(16)]
O=src.getpixel((0,20))      # her outline colour
im=Image.new('RGBA',(22,48),(0,0,0,0)); px=im.load()
for y in range(16,48):
    for x in range(22): px[x,y]=src.getpixel((x,y))
for x in range(1,16): px[x,8]=O
for y in range(9,16):
    px[0,y]=O; px[16,y]=O
    for x in range(1,16): px[x,y]=random.choice(RAMP[:8])
im.save('tools/rmxp/art/marble_block.png')
