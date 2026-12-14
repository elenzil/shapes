"""mask.py name seedx seedy sdthr minbright [erode] -> img/name_mask.pkl + overlay png (half-res coords)"""
import sys, os, subprocess, pickle
from collections import deque
sys.path.insert(0, os.path.dirname(__file__))
from img import Img
name = sys.argv[1]; sx, sy = int(sys.argv[2]), int(sys.argv[3]); sdt = float(sys.argv[4]); mb = float(sys.argv[5])
er = int(sys.argv[6]) if len(sys.argv) > 6 else 2
HOLEMAX = 3000
W, H, m, var = pickle.load(open(f'img/{name}_stats.pkl', 'rb'))
cand = bytearray(W * H)
for i in range(W * H):
    if var[i] < sdt * sdt and m[i] > mb: cand[i] = 1
def morph(a, r, val):  # val=0 erode, val=1 dilate (square, separable)
    b = bytearray(a)
    for _ in range(r):
        c = bytearray(b)
        for y in range(H):
            row = y * W
            for x in range(1, W - 1):
                i = row + x
                if val == 0:
                    if b[i] and not (b[i-1] and b[i+1]): c[i] = 0
                else:
                    if not b[i] and (b[i-1] or b[i+1]): c[i] = 1
        d = bytearray(c)
        for y in range(1, H - 1):
            row = y * W
            for x in range(W):
                i = row + x
                if val == 0:
                    if c[i] and not (c[i-W] and c[i+W]): d[i] = 0
                else:
                    if not c[i] and (c[i-W] or c[i+W]): d[i] = 1
        b = d
    return b
def flood(a, seeds, target=1):
    out = bytearray(W * H); q = deque()
    for s in seeds:
        if a[s] == target: out[s] = 1; q.append(s)
    while q:
        i = q.popleft(); x = i % W
        for j in ((i-1) if x > 0 else -1, (i+1) if x < W-1 else -1, i-W, i+W):
            if 0 <= j < W*H and not out[j] and a[j] == target:
                out[j] = 1; q.append(j)
    return out
e = morph(cand, er, 0)
comp = flood(e, [sy * W + sx])
comp = morph(comp, er, 1)
CL = int(os.environ.get('CLOSE', '4'))
comp = morph(morph(comp, CL, 1), CL, 0)
comp = bytearray(a & b for a, b in zip(comp, cand)) if False else comp
# fill holes: background = flood from border over 0s
border = [x for x in range(W)] + [(H-1)*W + x for x in range(W)] + [y*W for y in range(H)] + [y*W+W-1 for y in range(H)]
bg = flood(comp, border, 0)
# fill only small holes
mask = bytearray(comp)
seen = bytearray(W*H)
for i in range(W*H):
    if not comp[i] and not bg[i] and not seen[i]:
        reg = flood(comp, [i], 0)
        idx = [j for j in range(W*H) if reg[j]]
        for j in idx: seen[j] = 1
        if len(idx) < HOLEMAX:
            for j in idx: mask[j] = 1
        else: print('kept hole', len(idx))
pickle.dump((W, H, mask), open(f'img/{name}_mask.pkl', 'wb'))
im = Img.load(f'img/{name}_h.bmp')
for y in range(1, H-1):
    for x in range(1, W-1):
        i = y*W+x
        if mask[i] and not (mask[i-1] and mask[i+1] and mask[i-W] and mask[i+W]):
            im.set(x, y, (255, 0, 255))
im.save(f'img/{name}_ov.bmp')
subprocess.run(['sips','-s','format','png','-Z','1400',f'img/{name}_ov.bmp','--out',f'{name}_ov.png'],capture_output=True)
print('area', sum(mask))
