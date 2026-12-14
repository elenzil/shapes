"""Generate the bottom cradle as a standalone heightfield .scad.

cradle.py preset outdir   (presets in data/cradle_presets.json)

Cradle frame = figure frame: X across, Y along (sole at 0), Z up (= depth from
the figure's back). The cradle's top surface T(x, y):
  pocket floor  = (figure back envelope, min-filtered by the lateral clearance)
                  - floor clearance
  rim           = flat at rim_z, 45 deg chamfer into the pocket
  tail pad      = support under the cantilevered tail, may rise above the rim
  finger scoops = paraboloid bowls beside the legs
"""
import json, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, '..', 'data')
preset = sys.argv[1]; outdir = sys.argv[2]
allp = json.load(open(os.path.join(D, 'cradle_presets.json')))
P = dict(allp['defaults']); P.update(allp['presets'][preset])
env = np.load(os.path.join(HERE, '..', 'out', 'envelope.npz'))
Xs, Ys, zlow, part, foot = env['Xs'], env['Ys'], env['zlow'], env['part'], env['foot']
res = float(Xs[1] - Xs[0])
ny, nx = zlow.shape
GX, GY = np.meshgrid(Xs, Ys)

def shifted(a, dj, di, fill):
    out = np.full_like(a, fill)
    sj = slice(max(0, dj), ny + min(0, dj)); tj = slice(max(0, -dj), ny + min(0, -dj))
    si = slice(max(0, di), nx + min(0, di)); ti = slice(max(0, -di), nx + min(0, -di))
    out[tj, ti] = a[sj, si]
    return out

def disk_offsets(r):
    k = int(np.ceil(r / res))
    return [(j, i, np.hypot(j, i) * res) for j in range(-k, k + 1) for i in range(-k, k + 1) if np.hypot(j, i) * res <= r + 1e-9]

# --- floor: lateral clearance = min-filter over a disk, then drop by floor clearance
z = zlow.copy()
fig_part = part.copy()
if not P['tail_pad']:
    z[part == 4] = np.inf      # no tail support: tail region just becomes rim/pocket edge
fl = np.full_like(z, np.inf)
for dj, di, _ in disk_offsets(P['clear_lat']):
    fl = np.minimum(fl, shifted(z, dj, di, np.inf))
fl = fl - P['clear_floor']
# tail pad: lowered by its own extra gap; everything else capped at rim
tail_cells = np.zeros_like(z, bool)
if P['tail_pad']:
    tz = np.full_like(z, np.inf)
    tz[part == 4] = zlow[part == 4]
    tl = np.full_like(z, np.inf)
    for dj, di, _ in disk_offsets(P['tail_pad_grow']):
        tl = np.minimum(tl, shifted(tz, dj, di, np.inf))
    tail_cells = np.isfinite(tl)
    pad = tl - P['clear_floor'] - P['tail_pad_gap']

top = np.minimum(fl, P['rim_z'])
pocket = fl < P['rim_z'] - 1e-6
# rim chamfer: T <= rim - ch + dist(pocket)
if P['chamfer'] > 0:
    dist = np.full_like(z, np.inf)
    for dj, di, d in disk_offsets(P['chamfer'] + res):
        dist = np.minimum(dist, np.where(shifted(pocket, dj, di, False), d, np.inf))
    top = np.minimum(top, P['rim_z'] - P['chamfer'] + dist)
if P['tail_pad']:
    # tail pad (outside the main pocket): sits just under the tail, may rise above the rim
    sel = tail_cells & ~pocket
    top[sel] = np.minimum(pad[sel], P['rim_z'] + P['tail_pad_max'])
# finger scoops
for s in P['scoops']:
    d2 = ((GX - s['x']) / s['rx']) ** 2 + ((GY - s['y']) / s['ry']) ** 2
    bowl = s['z_bottom'] + (P['rim_z'] + 1 - s['z_bottom']) * d2
    top = np.where(d2 < 1.2, np.minimum(top, bowl), top)

# --- block plan: rounded rectangle around the footprint (+ tail pad)
fx = Xs[foot.any(0)]; fy = Ys[foot.any(1)]
m = P['margin']
x0, x1 = fx.min() - P['clear_lat'] - m, fx.max() + P['clear_lat'] + m
y0, y1 = fy.min() - P['clear_lat'] - m, fy.max() + P['clear_lat'] + m
zbot = float(np.nanmin(np.where(pocket, top, np.inf))) - P['base']
i0, i1 = np.searchsorted(Xs, x0) - 1, np.searchsorted(Xs, x1) + 1
j0, j1 = np.searchsorted(Ys, y0) - 1, np.searchsorted(Ys, y1) + 1
assert i0 >= 0 and j0 >= 0 and i1 < nx and j1 < ny, 'envelope grid too small for margins'
T = top[j0:j1 + 1, i0:i1 + 1]
assert np.isfinite(T).all()
sx, sy = Xs[i0:i1 + 1], Ys[j0:j1 + 1]

# report
inner_floor = top[pocket]
print(f'[{preset}] block {x1-x0:.1f} x {y1-y0:.1f} mm, z {zbot:.2f}..{T.max():.2f} (height {T.max()-zbot:.1f}); '
      f'rim {P["rim_z"]}, floor min {inner_floor.min():.2f}, pocket area {pocket.sum()*res*res:.0f} mm2')
if P['tail_pad']:
    tp = top[tail_cells & ~pocket]
    print(f'  tail pad top {tp.min():.2f}..{tp.max():.2f} (tail bottom est. {zlow[part==4].min():.2f} + conservative margin in model_params)')

# --- write standalone scad: heightfield polyhedron intersected with rounded block
os.makedirs(outdir, exist_ok=True)
NY, NX = T.shape
pts = []
for j in range(NY):
    for i in range(NX):
        pts.append((sx[i], sy[j], T[j, i]))
base_idx = len(pts)
# bottom perimeter vertices (same ring order as top perimeter)
ring = [(0, i) for i in range(NX)] + [(j, NX - 1) for j in range(1, NY)] + \
       [(NY - 1, i) for i in range(NX - 2, -1, -1)] + [(j, 0) for j in range(NY - 2, 0, -1)]
for j, i in ring:
    pts.append((sx[i], sy[j], zbot))
faces = []
idx = lambda j, i: j * NX + i
for j in range(NY - 1):
    for i in range(NX - 1):
        a, b, c, d = idx(j, i), idx(j, i + 1), idx(j + 1, i + 1), idx(j + 1, i)
        # top faces, outward normal +z: OpenSCAD wants clockwise seen from outside
        faces.append((a, d, c)); faces.append((a, c, b))
R = len(ring)
for k in range(R):
    t1 = idx(*ring[k]); t2 = idx(*ring[(k + 1) % R])
    b1 = base_idx + k; b2 = base_idx + (k + 1) % R
    faces.append((t1, t2, b2, b1))
faces.append(tuple(base_idx + k for k in range(R)))  # bottom (ring is ccw from above -> cw from below)

params = dict(P, preset=preset, x0=x0, x1=x1, y0=y0, y1=y1, zbot=zbot)
scad = os.path.join(outdir, 'cradle.scad')
with open(scad, 'w') as f:
    f.write('// generated by tools/cradle.py -- do not edit\n')
    f.write('// params: ' + json.dumps(params) + '\n')
    f.write(f'corner_r = {P["corner_r"]};\n')
    f.write(f'module hf() polyhedron(points=[' + ','.join(f'[{x:.3f},{y:.3f},{zz:.3f}]' for x, y, zz in pts) + '],\n')
    f.write('  faces=[' + ','.join('[' + ','.join(map(str, fc)) + ']' for fc in faces) + ']);\n')
    f.write(f'module plan() offset(r=corner_r) offset(delta=-corner_r) translate([{x0:.3f},{y0:.3f}]) square([{x1-x0:.3f},{y1-y0:.3f}]);\n')
    f.write(f'intersection() {{ hf(); translate([0,0,{zbot-1:.3f}]) linear_extrude({T.max()-zbot+2:.3f}) plan(); }}\n')
print('  wrote', scad, f'({len(pts)} pts, {len(faces)} faces)')
