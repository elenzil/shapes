"""Find tape right edge and mm tick positions along it. usage: tape.py img.bmp xmax"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from img import Img
im = Img.load(sys.argv[1]); xmax = int(sys.argv[2])
W, H = im.w, im.h
def yellow(r, g, b): return g > 30 and b < 0.55 * g and abs(r - g) < 0.35 * r + 10
edges = []
for y in range(0, H, 4):
    last = None
    for x in range(min(xmax, W - 1), 0, -1):
        if yellow(*im.get(x, y)):
            last = x; break
    if last: edges.append((y, last))
# robust linear fit x = a*y + b using iterative trimming
pts = edges
for it in range(6):
    n = len(pts); sy = sum(p[0] for p in pts); sx = sum(p[1] for p in pts)
    syy = sum(p[0] ** 2 for p in pts); sxy = sum(p[0] * p[1] for p in pts)
    a = (n * sxy - sy * sx) / (n * syy - sy * sy); b = (sx - a * sy) / n
    res = sorted(abs(p[1] - (a * p[0] + b)) for p in pts)
    thr = max(3, res[int(len(res) * 0.7)] * 2)
    pts = [p for p in pts if abs(p[1] - (a * p[0] + b)) <= thr]
print(f"edge: x = {a:.5f}*y + {b:.1f}  (kept {len(pts)}/{len(edges)}) yrange {min(p[0] for p in pts)}..{max(p[0] for p in pts)}")
