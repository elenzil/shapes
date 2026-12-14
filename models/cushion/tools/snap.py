"""snap.py name thr reach : densify rough trace, snap each point along normal to texture edge -> data/trace_<name>.json"""
import sys, os, json, numpy as np
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../data')
name = sys.argv[1]; thr = float(sys.argv[2]); reach = int(sys.argv[3])
sd = np.load(f'img/{name}_sd.npy')
P = np.array(json.load(open(f'{D}/trace_{name}_rough.json'))['pts'], float)
# densify
dense = []
for i in range(len(P)):
    a, b = P[i], P[(i + 1) % len(P)]
    n = max(1, int(np.linalg.norm(b - a) / 12))
    for t in range(n): dense.append(a + (b - a) * t / n)
Q = np.array(dense)
# signed area -> orientation
area = 0.5 * np.sum(Q[:, 0] * np.roll(Q[:, 1], -1) - np.roll(Q[:, 0], -1) * Q[:, 1])
out = []; moved = []
for i in range(len(Q)):
    t = Q[(i + 1) % len(Q)] - Q[i - 1]; t /= np.linalg.norm(t)
    nrm = np.array([t[1], -t[0]]) if area > 0 else np.array([-t[1], t[0]])  # outward (image y down)
    ts = np.arange(-reach, reach + 1)
    xs = (Q[i, 0] + ts * nrm[0]).round().astype(int); ys = (Q[i, 1] + ts * nrm[1]).round().astype(int)
    v = sd[ys.clip(0, sd.shape[0]-1), xs.clip(0, sd.shape[1]-1)]
    tex = v > thr
    # candidate edges: smooth at s, textured at s+1 (moving outward)
    cands = [ts[j] for j in range(len(ts) - 1) if not tex[j] and tex[j + 1]]
    if cands:
        s = min(cands, key=abs); out.append(Q[i] + nrm * (s + 0.5)); moved.append(s)
    else:
        out.append(Q[i]); moved.append(None)
# robust smoothing of offsets along contour
S = np.array([m if m is not None else 0 for m in moved], float); N = len(S)
med = np.array([np.median(S[[(i + k) % N for k in range(-4, 5)]]) for i in range(N)])
S2 = np.where(np.abs(S - med) > 6, med, S)
S3 = np.array([np.mean(S2[[(i + k) % N for k in range(-1, 2)]]) for i in range(N)])
out = []
for i in range(N):
    t = Q[(i + 1) % N] - Q[i - 1]; t /= np.linalg.norm(t)
    nrm = np.array([t[1], -t[0]]) if area > 0 else np.array([-t[1], t[0]])
    out.append(Q[i] + nrm * (S3[i] + 0.5))
json.dump({'pts': [[round(float(x), 1), round(float(y), 1)] for x, y in out]}, open(f'{D}/trace_{name}.json', 'w'))
mv = [abs(m) for m in moved if m is not None]
print(len(out), 'pts; unsnapped', sum(m is None for m in moved), '; mean |move|', round(float(np.mean(mv)), 1), 'max', max(mv))
big = [(i, moved[i], [round(float(c)) for c in Q[i]]) for i in range(len(Q)) if moved[i] is not None and abs(moved[i]) > 15]
print('big moves', big[:40])
