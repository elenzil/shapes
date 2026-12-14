"""tile.py name x0 y0 x1 y1 out.png [k] : full-res crop, grid every 50 (red) / 100 (cyan, labelled by short tick marks), optional upscale k, optional traced poly overlay from data/trace_<name>.json"""
import sys, os, subprocess, json
sys.path.insert(0, os.path.dirname(__file__))
from img import Img
name = sys.argv[1]; x0, y0, x1, y1 = map(int, sys.argv[2:6]); out = sys.argv[6]; k = int(sys.argv[7]) if len(sys.argv) > 7 else 1
im = Img.load(f'img/{name}_full.bmp').crop(x0, y0, x1, y1)
tp = os.path.join(os.path.dirname(__file__), f'../data/trace_{name}.json')
if os.path.exists(tp):
    pts = json.load(open(tp))['pts']
    for i in range(len(pts)):
        (ax, ay), (bx, by) = pts[i], pts[(i + 1) % len(pts)]
        n = int(max(abs(bx - ax), abs(by - ay))) + 1
        for t in range(n + 1):
            x = ax + (bx - ax) * t / n; y = ay + (by - ay) * t / n
            im.set(int(x - x0), int(y - y0), (0, 255, 0))
        for dx in range(-2, 3):
            for dy in range(-2, 3): im.set(int(ax - x0 + dx), int(ay - y0 + dy), (0, 255, 0))
if k > 1: im = im.scaled(k)
for g in range(((x0 + 49) // 50) * 50, x1, 50):
    c = (0, 255, 255) if g % 100 == 0 else (255, 40, 40)
    for y in range(0, im.h, 3): im.set((g - x0) * k, y, c)
for g in range(((y0 + 49) // 50) * 50, y1, 50):
    c = (0, 255, 255) if g % 100 == 0 else (255, 40, 40)
    for x in range(0, im.w, 3): im.set(x, (g - y0) * k, c)
tmp = out + '.bmp'; im.save(tmp)
subprocess.run(['sips', '-s', 'format', 'png', tmp, '--out', out], capture_output=True); os.remove(tmp)
