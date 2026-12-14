"""crop.py src.bmp x0 y0 x1 y1 scale gridstep out.png"""
import sys, subprocess, os
sys.path.insert(0, os.path.dirname(__file__))
from img import Img
src, x0, y0, x1, y1, k, g, out = sys.argv[1:9]
x0, y0, x1, y1, k, g = map(int, (x0, y0, x1, y1, k, g))
im = Img.load(src).crop(x0, y0, x1, y1)
if k > 1: im = im.scaled(k)
if g: im.grid(g, x0, y0, k)
tmp = out + '.bmp'
im.save(tmp)
subprocess.run(['sips', '-s', 'format', 'png', tmp, '--out', out], capture_output=True)
os.remove(tmp)
