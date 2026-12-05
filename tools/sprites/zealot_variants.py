# Two more Zealot looks (Britain, Dec 4) made from the Zealot's own pictures by swapping colors:
#   "NPC Zealot 2" / ZEALOT2: green headband and sash, tan robe
#   "NPC Zealot 3" / ZEALOT3: black headband and sash, deep blue robe
# Both the walking picture and the battle picture. Usage: python3 tools/sprites/zealot_variants.py GAME_DIR
import sys
from PIL import Image
G = sys.argv[1] if len(sys.argv) > 1 else 'game'
RED = {(138, 26, 32): 0, (139, 26, 30): 0, (200, 36, 43): 1, (201, 35, 45): 1, (98, 20, 23): 2}
GREY = {(84, 73, 67): 0, (65, 57, 53): 0, (110, 98, 90): 1, (110, 99, 92): 1, (62, 54, 50): 2}
SCHEMES = {
    '2': {'red': [(56, 100, 44), (88, 150, 62), (38, 70, 30)], 'grey': [(132, 104, 68), (170, 140, 96), (98, 76, 48)]},
    '3': {'red': [(44, 44, 52), (74, 74, 88), (28, 28, 34)], 'grey': [(52, 64, 112), (78, 94, 152), (38, 46, 82)]},
}
for k, sc in SCHEMES.items():
    for src, dst in [('Characters/NPC Zealot.png', f'Characters/NPC Zealot {k}.png'), ('Trainers/ZEALOT.png', f'Trainers/ZEALOT{k}.png')]:
        im = Image.open(f'{G}/Graphics/{src}').convert('RGBA')
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a == 0: continue
                if (r, g, b) in RED: px[x, y] = sc['red'][RED[(r, g, b)]] + (a,)
                elif (r, g, b) in GREY: px[x, y] = sc['grey'][GREY[(r, g, b)]] + (a,)
        im.save(f'{G}/Graphics/{dst}')
print('done')
