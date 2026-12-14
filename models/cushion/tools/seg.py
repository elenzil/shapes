"""Texture/brightness segmentation experiment. seg.py name"""
import sys, os, subprocess
sys.path.insert(0, os.path.dirname(__file__))
from img import Img
name = sys.argv[1]
im = Img.load(f'img/{name}_h.bmp'); W, H = im.w, im.h
L = [0.0] * (W * H)
px = im.px
for i in range(W * H):
    L[i] = (px[3*i] + px[3*i+1] + px[3*i+2]) / 3
def integral(a):
    S = [0.0] * ((W + 1) * (H + 1))
    for y in range(H):
        run = 0.0; base = (y + 1) * (W + 1); prev = y * (W + 1); row = y * W
        for x in range(W):
            run += a[row + x]; S[base + x + 1] = S[prev + x + 1] + run
    return S
def boxmean(S, r):
    out = [0.0] * (W * H)
    for y in range(H):
        y0 = max(0, y - r); y1 = min(H, y + r + 1)
        for x in range(W):
            x0 = max(0, x - r); x1 = min(W, x + r + 1)
            s = S[y1*(W+1)+x1] - S[y0*(W+1)+x1] - S[y1*(W+1)+x0] + S[y0*(W+1)+x0]
            out[y*W+x] = s / ((y1-y0)*(x1-x0))
    return out
r = 4
m = boxmean(integral(L), r)
m2 = boxmean(integral([v*v for v in L]), r)
var = [max(0.0, b - a*a) for a, b in zip(m, m2)]
import pickle
pickle.dump((W, H, m, var), open(f'img/{name}_stats.pkl', 'wb'))
# visualise: R = mean brightness, G = sqrt(var)*8
out = Img(W, H)
for i in range(W*H):
    s = min(255, int(var[i]**0.5 * 8))
    out.px[3*i:3*i+3] = bytes((int(m[i]), s, 0))
out.save(f'img/{name}_seg.bmp')
subprocess.run(['sips','-s','format','png','-Z','1400',f'img/{name}_seg.bmp','--out',f'{name}_seg.png'],capture_output=True)
