import numpy as np
from PIL import Image, ImageDraw
tib = Image.open('/tmp/tib.png').convert('RGB')
x0, y0, x1, y1 = 30, 20, 50, 34
scene = tib.crop((x0 * 32, y0 * 32, x1 * 32, y1 * 32))
spots = [(33, 27), (39, 27), (45, 27)]
unlit = Image.open('unlit16.png').resize((32, 96), Image.NEAREST)
lit = Image.open('lit16_0.png').resize((32, 96), Image.NEAREST)
def place(img, spr):
    for tx, ty in spots: img.alpha_composite(spr, ((tx - x0) * 32, (ty - y0) * 32 + 32 - 96))
day = scene.convert('RGBA'); place(day, unlit)
A = np.array(scene).astype(float) * np.array([0.42, 0.45, 0.62]) + np.array([4, 6, 22])
H, W = A.shape[:2]; yy, xx = np.mgrid[0:H, 0:W]; G = np.zeros((H, W))
for tx, ty in spots:
    cx = (tx - x0) * 32 + 16; cy = (ty - y0) * 32 + 32 - 96 + 16
    d = np.sqrt((xx - cx) ** 2 + ((yy - cy - 30) * 1.25) ** 2) / 120
    G = np.maximum(G, np.clip(1 - d, 0, 1) ** 1.8)
A = A + np.array([150, 95, 30]) * G[..., None] * 0.85
nimg = Image.fromarray(np.clip(A, 0, 255).astype(np.uint8)).convert('RGBA')
for tx, ty in spots:
    arr = np.array(lit).astype(float); arr[..., :3] *= 0.75
    spr = Image.fromarray(arr.astype(np.uint8)); spr.paste(lit.crop((10, 10, 20, 22)), (10, 10))
    nimg.alpha_composite(spr, ((tx - x0) * 32, (ty - y0) * 32 + 32 - 96))
pad = 24
out = Image.new('RGB', (W * 2 + 12, H + pad), (24, 20, 18)); d = ImageDraw.Draw(out)
out.paste(day.convert('RGB'), (0, pad)); out.paste(nimg.convert('RGB'), (W + 12, pad))
d.text((6, 6), "Day: lamps unlit", fill=(255, 228, 150)); d.text((W + 18, 6), "Night: lit, with a soft glow", fill=(255, 228, 150))
out.save('street_lamp_rendering.png')
