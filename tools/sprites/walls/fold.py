from PIL import Image
import numpy as np
src = np.array(Image.open('src.png').convert('RGB')).astype(float)
def fold(x0, y0, x1, y1, Px, Py, n=16, ox=0, oy=0):
    cells = [[[] for _ in range(n)] for _ in range(n)]
    for j in range(n):
        for i in range(n):
            my = 0
            while True:
                y = y0 + oy + (j + 0.5) * Py / n + my * Py
                if y >= y1 - 2: break
                mx = 0
                while True:
                    x = x0 + ox + (i + 0.5) * Px / n + mx * Px
                    if x >= x1 - 2: break
                    cells[j][i].append(src[int(y), int(x)]); mx += 1
                my += 1
    var = np.mean([np.var(np.array(c), axis=0).sum() for row in cells for c in row])
    img = np.array([[np.median(np.array(c), axis=0) for c in row] for row in cells])
    return var, img
def best(x0, y0, x1, y1):
    res = []
    for Px in np.arange(80, 100, 0.5):
        for Py in np.arange(80, 110, 0.5):
            v, _ = fold(x0, y0, x1, y1, Px, Py); res.append((v, Px, Py))
    res.sort(); return res[:3]
if __name__ == "__main__":
    print(1, best(38, 247, 300, 472))
    print(2, best(338, 247, 600, 472))
