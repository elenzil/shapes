"""Build the figurine's "back envelope" from the front mask + side trace.

Frame (mm): X across (front-photo image right = +X), Y up the figure (sole = 0),
Z depth from the back (back-most body point ~0, front = +Z). Lying on its back
in the cradle, +Z is up and the top view equals the front photo.

Output: out/envelope.npz with grid axes, footprint mask and zlow (min Z of
the figure at each X,Y; +inf where nothing).
"""
import json, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, '..', 'data')
P = json.load(open(os.path.join(D, 'model_params.json')))

# ---------- photo -> mm mappings ----------
F = P['front']; S = P['side']
H = P['height_mm']
sF = (F['sole_y'] - F['top_y']) / H          # px per mm, front
sS = (S['sole_y'] - S['top_y']) / H          # px per mm, side
def fY(y): return (F['sole_y'] - y) / sF
def fX(x): return (x - F['center_x']) / sF
def sY(y): return (S['sole_y'] - y) / sS
def sZ(x): return (x - S['back_x']) / sS

# ---------- front mask (half-res) ----------
mask = np.load(os.path.join(D, 'IMG_8266_mask.npy'))
mh, mw = mask.shape

# ---------- side trace -> per-row back/front ----------
tr = np.array(json.load(open(os.path.join(D, 'trace_IMG_8267.json')))['pts'])
def side_extent(yp):
    """min/max x of the side polygon at full-res row yp"""
    xs = []
    n = len(tr)
    for i in range(n):
        (x1, y1), (x2, y2) = tr[i], tr[(i + 1) % n]
        if (y1 <= yp < y2) or (y2 <= yp < y1):
            xs.append(x1 + (yp - y1) * (x2 - x1) / (y2 - y1))
    return (min(xs), max(xs)) if xs else None

res = P['grid_mm']
Ys = np.arange(-8, H + 8, res)
Xs = np.arange(-44, 32, res)
GX, GY = np.meshgrid(Xs, Ys)

# footprint: sample the front mask at each grid point (full-res px -> half-res)
fx_px = F['center_x'] + GX * sF
fy_px = F['sole_y'] - GY * sF
ix = np.clip((fx_px / 2).astype(int), 0, mw - 1); iy = np.clip((fy_px / 2).astype(int), 0, mh - 1)
inside = (fx_px >= 0) & (fx_px < 2 * mw) & (fy_px >= 0) & (fy_px < 2 * mh)
foot = mask[iy, ix] & inside

zlow = np.full(GX.shape, np.inf)
part = np.zeros(GX.shape, np.uint8)   # 1 body, 2 brim, 3 curl, 4 tail, 9 unexplained

# ---------- body / head / brim: per-row superellipse ----------
def interp_override(table, y):
    """table: list of [y_px, value_px]; linear interpolation, None outside"""
    t = sorted(table)
    if y < t[0][0] or y > t[-1][0]: return None
    for (y1, v1), (y2, v2) in zip(t, t[1:]):
        if y1 <= y <= y2: return v1 + (v2 - v1) * (y - y1) / (y2 - y1) if y2 > y1 else v1
    return None

rows = []
raw = []
for j, Y in enumerate(Ys):
    yf = F['sole_y'] - Y * sF                 # front px row
    ys = S['sole_y'] - Y * sS                 # side px row
    if yf < F['top_y'] or yf > F['sole_y'] or ys < S['top_y'] or ys > S['sole_y']:
        continue
    # front: run containing body centre column
    r = mask[min(mh - 1, int(yf / 2))]
    c = int(F['center_x'] / 2)
    if not r[c]:
        # brim top rows etc: nearest set pixel
        on = np.nonzero(r)[0]
        if len(on) == 0: continue
        c = on[np.argmin(abs(on - c))]
    l = c
    while l > 0 and r[l - 1]: l -= 1
    rr = c
    while rr < mw - 1 and r[rr + 1]: rr += 1
    xl, xr = 2 * l, 2 * rr + 2
    for lo, hi, xmin, xmax in P['front_clamps']:
        if lo <= yf <= hi:
            if xmin is not None: xl = max(xl, xmin)
            if xmax is not None: xr = min(xr, xmax)
    ext = side_extent(ys)
    if ext is None: continue
    zb, zf = ext
    ov = interp_override(P['side_front_override'], ys)
    if ov is not None: zf = min(zf, ov)
    brim = P['brim_rows_side'][0] <= ys <= P['brim_rows_side'][1]
    raw.append([j, Y, fX(xl), fX(xr), sZ(zb), sZ(zf), brim])

# ---------- smooth row profiles (median kills jaggies, keeps steps; then short mean) ----------
def smooth(v, seg, mw_, aw):
    out = v.copy()
    for sg in np.unique(seg):
        idx = np.nonzero(seg == sg)[0]
        a = v[idx]
        h = mw_ // 2
        med = np.array([np.median(a[max(0, k - h):k + h + 1]) for k in range(len(a))])
        h2 = aw // 2
        out[idx] = [med[max(0, k - h2):k + h2 + 1].mean() for k in range(len(a))]
    return out
R = np.array([r[:6] for r in raw], float); brims = np.array([r[6] for r in raw])
seg = brims.astype(int)
mwin, awin = P['smooth_rows']
for c in (2, 3, 4, 5):
    R[:, c] = smooth(R[:, c], seg, mwin, awin)
for (j, Y, xl_, xr_, zb_, zf_), brim in zip(R, brims):
    j = int(j)
    n = P['n_brim'] if brim else P['n_body']
    a = (xr_ - xl_) / 2; xc = (xl_ + xr_) / 2
    b = (zf_ - zb_) / 2; zc = (zb_ + zf_) / 2
    rows.append((Y, xc, a, zc, b, brim))
    u = np.abs((Xs - xc) / a)
    ok = u < 1
    z = np.full(Xs.shape, np.inf)
    z[ok] = zc - b * (1 - u[ok] ** n) ** (1 / n)
    better = z < zlow[j]
    zlow[j][better] = z[better]
    part[j][better] = 2 if brim else 1

# ---------- curl & tail: flat-bottomed blobs at an estimated depth ----------
for name, code in (('curl', 3), ('tail', 4)):
    q = P[name]
    reg = foot & (GY >= q['y_mm'][0]) & (GY <= q['y_mm'][1]) & (GX >= q['x_mm'][0]) & (GX <= q['x_mm'][1])
    reg &= ~np.isfinite(zlow) | (zlow > q['z_bottom_mm'])
    zlow[reg] = q['z_bottom_mm']
    part[reg] = code

# anything in the footprint still unexplained
unexp = foot & ~np.isfinite(zlow)
part[unexp] = 9
# conservative fill: deepest model value within 3 mm (else global deepest)
k = int(3 / res)
ny_, nx_ = zlow.shape
for j, i in zip(*np.nonzero(unexp)):
    win = zlow[max(0, j - k):j + k + 1, max(0, i - k):i + k + 1]
    fw = win[np.isfinite(win)]
    zlow[j, i] = fw.min() if len(fw) else np.nanmin(zlow[np.isfinite(zlow)])

os.makedirs(os.path.join(HERE, '..', 'out'), exist_ok=True)
np.savez(os.path.join(HERE, '..', 'out', 'envelope.npz'), Xs=Xs, Ys=Ys, foot=foot, zlow=zlow, part=part,
         rows=np.array([r[:5] for r in rows]))
fin = np.isfinite(zlow)
print(f'sF {sF:.2f} sS {sS:.2f} px/mm; grid {GX.shape}; footprint {foot.sum()*res*res:.0f} mm2; '
      f'unexplained {unexp.sum()*res*res:.1f} mm2; model outside footprint {(fin & ~foot).sum()*res*res:.1f} mm2')
xsF = Xs[foot.any(0)]; ysF = Ys[foot.any(1)]
print(f'footprint X {xsF.min():.1f}..{xsF.max():.1f}  Y {ysF.min():.1f}..{ysF.max():.1f}; zlow range {zlow[fin].min():.2f}..{zlow[fin].max():.2f}')
