# The looks students can pick for Wolves Among the Sheep: one picture of each (standing, facing down)
# in public/wolfskins.png, and the list in src/wolfskins.ts (same order). Re-run after changing PICK.
from PIL import Image
import json, os
G = 'game/Graphics/Characters/'
PICK = ['Bride NPC', 'Groom NPC', 'Man 2', 'Man 6', 'Market Vendor2'] + [f'NPC {i:02d}' for i in range(1, 29)] + [
    'NPC Apprentice', 'NPC Gad', 'NPC Hannah', 'NPC Jotham', 'NPC Miriam', 'NPC Stonecutter Woman', 'NPC Stonecutter',
    'NPC Tirzah', 'NPC Zealot Woman', 'NPC Zealot', 'Trainer_BIG MAN', 'Trainer_FISHERMAN', 'Trainer_OLD FISHERMAN',
    'Trainer_SHEPHERD', 'Trainer_TENTMAKER', 'Women 4', 'aFarmer 2', 'aFisherman2', 'aJudean Trainer 1',
    'aMarket Vendor1', 'aOld Man 1', 'aWoman 1', 'aWoman 2', 'aRoman Soldier1', 'trainer_AROMALADY', 'trainer_BAKER',
    'trainer_ELDER_F', 'trainer_GENTLEMAN', 'trainer_HIKER', 'trainer_POKEMONBREEDER', 'trainer_RUINMANIAC',
    'trainer_SPICETRADER', 'trainer_WEAVER', 'trainer_YOUNGCOUPLE', 'trainer_YOUNGCOUPLE_2', 'trainer_POKEMONTRAINER_Leaf']
# only looks that really walk: a picture whose walking frames are all the same just slides along
def walks(n):
    im = Image.open(G + n + '.png').convert('RGBA')
    fw, fh = im.width // 4, im.height // 4
    for r in range(4):
        fr = [im.crop((c * fw, r * fh, (c + 1) * fw, (r + 1) * fh)).tobytes() for c in range(4)]
        if all(f == fr[0] for f in fr): return False
    return True
PICK = [n for n in PICK if walks(n)]
out = Image.new('RGBA', (32 * len(PICK), 48))
for i, n in enumerate(PICK):
    im = Image.open(G + n + '.png').convert('RGBA')
    fw, fh = im.width // 4, im.height // 4
    out.paste(im.crop((0, 0, fw, fh)).resize((32, 48)), (i * 32, 0))
out.save('public/wolfskins.png')
open('src/wolfskins.ts', 'w').write('// made by tools/sprites/wolf_skins.py: the looks in public/wolfskins.png (32x48 each, in this order)\nexport const WOLF_SKINS: string[] = ' + json.dumps(PICK, indent=0).replace('\n', ' ') + ';\n')
print(len(PICK))
