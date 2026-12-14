"""viz.py npz key out.png [scale] : colour-map a heightfield with 1 mm contours"""
import sys, os, subprocess, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from img import Img
d = np.load(sys.argv[1]); key = sys.argv[2]; out = sys.argv[3]; k = int(sys.argv[4]) if len(sys.argv) > 4 else 3
z = d[key].astype(float); fin = np.isfinite(z)
lo, hi = np.nanmin(z[fin]), np.nanmax(z[fin])
H, W = z.shape
im = Img(W * k, H * k)
for j in range(H):
    for i in range(W):
        if fin[j, i]:
            t = (z[j, i] - lo) / (hi - lo + 1e-9)
            c = (int(255 * t), int(255 * (1 - abs(2 * t - 1))), int(255 * (1 - t)))
            band = int(np.floor(z[j, i]))
            nb = [z[jj, ii] for jj, ii in ((j, i + 1), (j + 1, i)) if jj < H and ii < W and np.isfinite(z[jj, ii])]
            if any(int(np.floor(v)) != band for v in nb): c = (0, 0, 0)
        else:
            c = (235, 235, 235)
        for dy in range(k):
            for dx in range(k):
                im.set(i * k + dx, (H - 1 - j) * k + dy, c)
tmp = out + '.bmp'; im.save(tmp)
subprocess.run(['sips', '-s', 'format', 'png', tmp, '--out', out], capture_output=True); os.remove(tmp)
print(f'{key}: {lo:.2f} .. {hi:.2f}')
