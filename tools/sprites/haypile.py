# A hay pile to hide in (Escape to Egypt, Britain Dec 15): drawn at 16x24, doubled to 32x48 with
# NEAREST, as a 4x4 character sheet (every frame the same) -> Graphics/Characters/Object haypile.png
from PIL import Image
O, D, M, L, H = (74, 46, 14), (150, 101, 30), (214, 160, 50), (240, 202, 96), (251, 232, 160)
art = [
    "................",
    "................",
    "................",
    "................",
    "................",
    "................",
    "......OOOO......",
    "....OOLHHLOO....",
    "...OLHLLMLHLO...",
    "..OLLMLHLLMLLO..",
    "..OMLLMLLHLMLO..",
    ".OLMHLLMLLMLHLO.",
    ".OMLLMHLMLLMLMO.",
    "OLMLMLLMHLMLLMLO",
    "OMLDMLMLLMDLMLMO",
    "OMDLMDLMDLMLDMDO",
    "ODMDMDMDMDMDMDMO",
    "ODDMDDMDDMDDMDDO",
    "OODDDODDDODDDDOO",
    ".OOOOOOOOOOOOOO.",
    "................",
    "................",
    "................",
    "................",
]
pal = {"O": O, "D": D, "M": M, "L": L, "H": H}
im = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
for y, row in enumerate(art):
    for x, ch in enumerate(row):
        if ch in pal:
            im.putpixel((x, y), pal[ch] + (255,))
# a few loose straws
for x, y in [(3, 7), (12, 6), (1, 12), (14, 11)]:
    im.putpixel((x, y), L + (255,))
big = im.resize((32, 48), Image.NEAREST)
sheet = Image.new("RGBA", (128, 192), (0, 0, 0, 0))
for r in range(4):
    for c in range(4):
        sheet.paste(big, (c * 32, r * 48))
sheet.save("game/Graphics/Characters/Object haypile.png")
big.resize((128, 192), Image.NEAREST).save("/tmp/haypile_preview.png")
print("ok")
