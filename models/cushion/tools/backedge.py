import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from img import Img
im = Img.load('img/IMG_8267_full.bmp')
a = np.frombuffer(bytes(im.px), np.uint8).reshape(im.h, im.w, 3).astype(float)
L = a.mean(2)
def box(x, r):
    c = np.cumsum(np.cumsum(np.pad(x, ((1, 0), (1, 0))), 0), 1)
    k = 2 * r + 1
    out = (c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]) / k / k
    return np.pad(out, r, mode='edge')
r = 5
m = box(L, r); sd = np.sqrt(np.maximum(box(L * L, r) - m * m, 0))
np.save('img/IMG_8267_sd.npy', sd.astype(np.float32))
for y in range(1450, 3050, 50):
    x = 980 if y > 1500 else 940
    row = sd[y]
    while x > 750 and row[x] < float(sys.argv[1]): x -= 1
    print(y, x + r, ' sd at', [round(float(v)) for v in row[x-20:x+21:5]])
