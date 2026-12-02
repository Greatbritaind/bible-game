"""Pictures for quiz answers. An answer written as [name] (or [name|label]) shows the picture with its
label under it (and read aloud). Builds public/gcpics/<name>.png + public/gcpics/index.json from game art.
Usage: python3 tools/sprites/gc_pictures.py game public"""
import json, os, sys
from PIL import Image

game, pub = sys.argv[1], sys.argv[2]
G = os.path.join(game, "Graphics")
out = os.path.join(pub, "gcpics")
os.makedirs(out, exist_ok=True)

# name: (label, source file under Graphics, kind)
PICS = {
    # people
    "fisherman":  ("Fisherman", "Trainers/FISHERMAN", "big"),
    "shepherd":   ("Shepherd", "Trainers/SHEPHERD", "big"),
    "soldier":    ("Roman soldier", "Trainers/ROMANSOLDIER", "big"),
    "pharisee":   ("Pharisee", "Trainers/PHARISEE", "big"),
    "baker":      ("Baker", "Trainers/BAKER", "big"),
    "builder":    ("Builder", "Trainers/STONECUTTER", "big"),
    "tentmaker":  ("Tentmaker", "Trainers/TENTMAKER", "big"),
    "elder":      ("Elder", "Trainers/ELDER", "big"),
    "zealot":     ("Zealot", "Trainers/ZEALOT", "big"),
    "farmer":     ("Farmer", "Trainers/HARVESTER", "big"),
    # things
    "bread":      ("Bread", "Items/BREAD", "item"),
    "wine":       ("Wine", "Items/CUPOFWINE", "item"),
    "water":      ("Water", "Items/WATERJUG", "item"),
    "jar":        ("Empty jar", "Items/EMPTYJUG", "item"),
    "net":        ("Fishing net", "Items/FISHINGNET", "item"),
    "honey":      ("Honey", "Items/HONEY", "item"),
    "pearl":      ("Pearl", "Items/PEARL", "item"),
    "salt":       ("Salt", "Items/SHOALSALT", "item"),
    "seed":       ("Seed", "Items/MIRACLESEED", "item"),
    "sandals":    ("Sandals", "Items/RUNNINGSANDALS", "item"),
    # animals
    "sheep":      ("Sheep", "Pokemon/Front/WOOLOO", "mon"),
    "fish":       ("Fish", "Pokemon/Front/GOLDEEN", "mon"),
    "dove":       ("Dove", "Pokemon/Front/PIDOVE", "mon"),
}

def trim(im):
    box = im.getbbox()
    return im.crop(box) if box else im

index = {}
for name, (label, src, kind) in PICS.items():
    im = Image.open(os.path.join(G, src + ".png")).convert("RGBA")
    if kind == "mon" and im.width > im.height:   # animated strip: first frame
        im = im.crop((0, 0, im.height, im.height))
    im = trim(im)
    # same pixel scale for a family of pictures, sized to fit 96x96
    scale = max(1, min(96 // im.width, 96 // im.height)) if kind == "item" else 1
    if kind != "item" and max(im.size) > 96:
        f = 96 / max(im.size)
        im = im.resize((max(1, round(im.width * f)), max(1, round(im.height * f))), Image.NEAREST)
    elif scale > 1:
        im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
    canvas = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
    canvas.paste(im, ((96 - im.width) // 2, (96 - im.height) // 2), im)
    canvas.save(os.path.join(out, name + ".png"))
    index[name] = label
with open(os.path.join(out, "index.json"), "w") as f:
    json.dump(index, f, indent=1)
print(len(index), "pictures")
