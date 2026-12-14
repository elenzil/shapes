"""ovcrop.py name x0 y0 x1 y1 grid out.png  (full-res coords; draws half-res mask outline + optional polygons file)"""
import sys, os, subprocess, pickle, json
sys.path.insert(0, os.path.dirname(__file__))
from img import Img
name, x0, y0, x1, y1, g, out = sys.argv[1], *map(int, sys.argv[2:7]), sys.argv[7]
W, H, mask = pickle.load(open(f'img/{name}_mask.pkl', 'rb'))
im = Img.load(f'img/{name}_full.bmp').crop(x0, y0, x1, y1)
for y in range(y0, y1):
    for x in range(x0, x1):
        hx, hy = x // 2, y // 2
        if 0 < hx < W-1 and 0 < hy < H-1:
            i = hy * W + hx
            if mask[i] and not (mask[i-1] and mask[i+1] and mask[i-W] and mask[i+W]) and x % 2 == 0 and y % 2 == 0:
                im.set(x - x0, y - y0, (255, 0, 255))
if g: im.grid(g, x0, y0, 1, (255, 60, 60))
# label grid coords along top/left via tick marks every 100
for gx in range(((x0 + 99)//100)*100, x1, 100):
    for d in range(12): im.set(gx - x0, d, (0, 0, 255))
tmp = out + '.bmp'; im.save(tmp)
subprocess.run(['sips', '-s', 'format', 'png', tmp, '--out', out], capture_output=True); os.remove(tmp)
