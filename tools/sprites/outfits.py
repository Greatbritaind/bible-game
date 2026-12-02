"""Player outfits: recolors of the boy's and girl's sprites (walk, run, surf, battle front and back).
Essentials picks "<file>_<outfit>" automatically when the player wears outfit <outfit>.
Usage: python3 tools/sprites/outfits.py game [preview.png]
Garment pixels are found by hue (boy: olive tunic + red sash; girl: lavender dress) and recolored,
keeping each pixel's shading."""
import colorsys, os, sys
from PIL import Image

game = sys.argv[1]
G = os.path.join(game, "Graphics")

# id: (name, main colour, accent colour[, stripe colour]) -- accent is the boy's sash; a stripe colour
# turns the main garment into horizontal bands (main / stripe)
OUTFITS = {
    1: ("Fisher's Blue", "#3c6ea6", "#c9a66b"),          # Common
    2: ("Shepherd's Wool", "#d9cdaa", "#7a5232"),        # Common
    3: ("Vineyard Red", "#8c2d3c", "#d9a93a"),           # Uncommon
    4: ("Desert Gold", "#c4943a", "#5a3a8a"),            # Uncommon
    5: ("Tentmaker's Stripes", "#d8c7a0", "#6b3f26", "#7a4a2c"),  # Rare
    6: ("Royal Purple", "#4e2378", "#d6a92c"),           # Epic
}
# band height in pixels for striped outfits (walking sprites are small; battle sprites are big)
STRIPE = {"Characters": 2, "Trainers": 6}

SETS = {
    "boy": {
        "files": ["Characters/trainer_POKEMONTRAINER_Red", "Characters/boy_run", "Characters/boy_surf",
                  "Trainers/POKEMONTRAINER_Red", "Trainers/POKEMONTRAINER_Red_back"],
        "main": lambda h, s, v: 38 <= h <= 80 and s > 0.3 and v > 0.12,      # olive tunic
        "main_ref": "#6b5e31",
        "accent": lambda h, s, v: (h <= 12 or h >= 335) and s > 0.45 and v > 0.2,  # red sash / undertunic
        "accent_ref": "#a14535",
    },
    "girl": {
        "files": ["Characters/trainer_POKEMONTRAINER_Leaf", "Characters/girl_run", "Characters/girl_surf",
                  "Trainers/POKEMONTRAINER_Leaf", "Trainers/POKEMONTRAINER_Leaf_back"],
        "main": lambda h, s, v: 255 <= h <= 320 and s > 0.18 and v > 0.3,    # lavender dress
        "main_ref": "#b48ec4",
        "accent": lambda h, s, v: False,
        "accent_ref": "#000000",
    },
}

def hsv(hexc):
    r, g, b = (int(hexc[i:i + 2], 16) / 255 for i in (1, 3, 5))
    return colorsys.rgb_to_hsv(r, g, b)

def mapper(ref, target):
    _, rs, rv = hsv(ref)
    th, ts, tv = hsv(target)
    def f(s, v):
        ns = min(1.0, ts * (s / rs if rs else 1))
        nv = min(1.0, v * (tv / rv if rv else 1))
        return colorsys.hsv_to_rgb(th, ns, nv)
    return f

# the boy's battle front sprite: his open mouth is red too, so only recolor red below the face
ACCENT_MIN_Y = {"Trainers/POKEMONTRAINER_Red": 48}

def recolor(im, kind, main, accent, min_y=0, stripe=None, band=2):
    cfg = SETS[kind]
    fm, fa = mapper(cfg["main_ref"], main), mapper(cfg["accent_ref"], accent)
    fs = mapper(cfg["main_ref"], stripe) if stripe else None
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            hd = h * 360
            if cfg["main"](hd, s, v):
                nr, ng, nb = (fs if fs and (y // band) % 2 else fm)(s, v)
            elif y >= min_y and cfg["accent"](hd, s, v):
                nr, ng, nb = fa(s, v)
            else:
                continue
            px[x, y] = (round(nr * 255), round(ng * 255), round(nb * 255), a)
    return im

made = []
for n, (name, main, accent, *rest) in OUTFITS.items():
    stripe = rest[0] if rest else None
    for kind, cfg in SETS.items():
        for f in cfg["files"]:
            src = os.path.join(G, f + ".png")
            if not os.path.exists(src):
                continue
            base = f[:-5] + f"_{n}_back" if f.endswith("_back") else f + f"_{n}"
            out = os.path.join(G, base + ".png")
            recolor(Image.open(src).convert("RGBA"), kind, main, accent, ACCENT_MIN_Y.get(f, 0), stripe, STRIPE[f.split("/")[0]]).save(out)
            made.append(out)
print(len(made), "files")


if len(sys.argv) > 2:
    # preview: walk frame facing down + battle front for each outfit, boy then girl
    tiles = []
    for kind, walk, front in [("boy", "Characters/trainer_POKEMONTRAINER_Red", "Trainers/POKEMONTRAINER_Red"),
                              ("girl", "Characters/trainer_POKEMONTRAINER_Leaf", "Trainers/POKEMONTRAINER_Leaf")]:
        for n in [0] + list(OUTFITS):
            suf = "" if n == 0 else f"_{n}"
            w = Image.open(os.path.join(G, walk + suf + ".png")).convert("RGBA")
            fr = Image.open(os.path.join(G, front + suf + ".png")).convert("RGBA")
            t = Image.new("RGBA", (128 + 40, 128), (235, 225, 200, 255))
            t.paste(fr, (40, 0), fr)
            cell = w.crop((0, 0, w.width // 4, w.height // 4))
            t.paste(cell, (4, 128 - cell.height - 4), cell)
            tiles.append(t)
    cols = len(OUTFITS) + 1
    sheet = Image.new("RGBA", (cols * 172, 2 * 132), (255, 255, 255, 255))
    for i, t in enumerate(tiles):
        sheet.paste(t, ((i % cols) * 172, (i // cols) * 132))
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(sys.argv[2])
