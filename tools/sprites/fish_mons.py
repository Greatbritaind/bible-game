# The Pokémon pictures for Fishers of Men: public/fishmons.png, 64x64 each (the first frame of each
# icon), in the order of ALL_MONS in src/fish.ts (every Pokémon in SPOTS, first time each shows up).
# Re-run after changing SPOTS. Usage: python3 tools/sprites/fish_mons.py
import re
from PIL import Image
src = open('src/fish.ts').read()
spots = src[src.index('export const SPOTS'):src.index('export const spotOf')]
ids = []
for i in re.findall(r'm\("([A-Z]+)"', spots):
    if i not in ids: ids.append(i)
out = Image.new('RGBA', (64 * len(ids), 64), (0, 0, 0, 0))
for k, i in enumerate(ids):
    ic = Image.open(f'game/Graphics/Pokemon/Icons/{i}.png').convert('RGBA')
    out.paste(ic.crop((0, 0, 64, 64)), (k * 64, 0))
out.save('public/fishmons.png')
print(len(ids), 'pictures:', ' '.join(ids))
