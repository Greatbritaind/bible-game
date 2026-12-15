# The small cabinet (Interior General, column 4, rows 146-147) recoloured in place to the warm wood
# of the Pokemon storage cabinet (column 7, rows 98-100), so the synagogue back walls match (Dec 15).
# Original sheet: tools/sprites/orig/Interior General_before_cabinet.png
from PIL import Image
SRC = 'tools/sprites/orig/Interior General_before_cabinet.png'
OUT = 'game/Graphics/Tilesets/Interior General.png'
MAP = {
    (80, 80, 104): (82, 50, 26),      # blue-grey frame -> dark wood
    (103, 70, 44): (171, 106, 51),    # drawer fronts -> the storage cabinet's orange wood
    (130, 84, 54): (137, 83, 40),     # shading -> its shading
    (179, 117, 70): (224, 166, 106),  # top -> its light top
    (120, 120, 120): (60, 36, 18),    # grey base -> dark base
    (248, 248, 248): (236, 190, 130), # white glints -> warm glints
}
im = Image.open(SRC).convert('RGBA')
px = im.load()
for y in range(146 * 32, 148 * 32):
    for x in range(4 * 32, 5 * 32):
        c = px[x, y]
        if c[3] and c[:3] in MAP:
            px[x, y] = MAP[c[:3]] + (c[3],)
im.save(OUT)
