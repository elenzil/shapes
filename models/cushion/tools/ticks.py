"""ticks.py img.bmp xA yA xB yB inset  -- edge line through (xA,yA),(xB,yB); sample `inset` px left of edge.
Finds dark tick centers, fits mm spacing."""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from img import Img
im = Img.load(sys.argv[1]); xA, yA, xB, yB, inset = map(float, sys.argv[2:7])
a = (xB - xA) / (yB - yA)
prof = []
for y in range(int(yA), int(yB)):
    xe = xA + a * (y - yA) - inset
    v = 0
    for dx in range(-6, 7):
        r, g, b = im.get(int(xe + dx), y); v += r + g
    prof.append((y, v / 13))
# smooth & detect minima
vals = [p[1] for p in prof]
mins = []
for i in range(3, len(vals) - 3):
    if vals[i] == min(vals[i - 3:i + 4]):
        loc = max(vals[max(0, i - 12):i + 13])
        if loc - vals[i] > 40: mins.append(prof[i][0])
# merge close
m2 = []
for y in mins:
    if m2 and y - m2[-1] < 8: continue
    m2.append(y)
d = [m2[i + 1] - m2[i] for i in range(len(m2) - 1)]
med = sorted(d)[len(d) // 2]
# assign integer index by cumulative rounding, then least squares
idx = [0]
for i in range(1, len(m2)): idx.append(idx[-1] + max(1, round((m2[i] - m2[i - 1]) / med)))
n = len(m2); si = sum(idx); sy = sum(m2); sii = sum(i * i for i in idx); siy = sum(i * y for i, y in zip(idx, m2))
k = (n * siy - si * sy) / (n * sii - si * si); c = (sy - k * si) / n
res = [y - (k * i + c) for i, y in zip(idx, m2)]
print(f"{n} ticks, median gap {med}, fit {k:.3f} px/mm along y; along tape {k*(1+a*a)**0.5:.3f}; rms res {(sum(r*r for r in res)/n)**0.5:.2f} span idx {idx[0]}..{idx[-1]}")
print("worst residuals", sorted(res, key=abs)[-5:])
