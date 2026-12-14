"""finalize.py name -> data-driven final mask (half-res, npy) + overlay png"""
import sys, os, json, pickle, subprocess
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from img import Img
HERE = os.path.dirname(os.path.abspath(__file__))
name = sys.argv[1]
fx = json.load(open(os.path.join(HERE, '../data/fixes.json')))[name]
W, H, m = pickle.load(open(f'img/{name}_mask.pkl', 'rb'))
mask = np.frombuffer(bytes(m), dtype=np.uint8).reshape(H, W).astype(bool)
yy, xx = np.mgrid[0:H, 0:W]
X = xx * 2 + 1.0; Y = yy * 2 + 1.0   # full-res coords of half-res pixel centres
def poly_mask(pts):
    inside = np.zeros((H, W), bool)
    n = len(pts)
    for i in range(n):
        x1, y1 = pts[i]; x2, y2 = pts[(i + 1) % n]
        if y1 == y2: continue
        cond = ((y1 > Y) != (y2 > Y))
        xint = x1 + (Y - y1) * (x2 - x1) / (y2 - y1)
        inside ^= cond & (X < xint)
    return inside
for p in fx.get('add', []):
    ox, oy = p['off']; mask |= poly_mask([(x + ox, y + oy) for x, y in p['pts']])
for p in fx.get('sub', []):
    ox, oy = p['off']; mask &= ~poly_mask([(x + ox, y + oy) for x, y in p['pts']])
np.save(f'../data/{name}_mask.npy', mask)
im = Img.load(f'img/{name}_h.bmp')
edge = mask & ~(np.roll(mask, 1, 0) & np.roll(mask, -1, 0) & np.roll(mask, 1, 1) & np.roll(mask, -1, 1))
for y, x in zip(*np.nonzero(edge)): im.set(int(x), int(y), (255, 0, 255))
im.save(f'img/{name}_fin.bmp')
ys, xs = np.nonzero(mask)
print(name, 'area', mask.sum(), 'bbox half-res x', xs.min(), xs.max(), 'y', ys.min(), ys.max())
