#!/usr/bin/env python3
"""Render preview.png in a folder of STLs: every .stl in it, laid out in a
row (sorted by name) and rendered together by OpenSCAD. Flat parts (all under
3 mm tall, e.g. divider cards) are shown from straight above; anything taller
from an angle.

usage: ./make_preview.py DIR [DIR ...]
"""

import math
import os
import struct
import subprocess
import sys
import tempfile

OPENSCAD = os.environ.get(
    "OPENSCAD", os.path.expanduser("~/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD"))
GAP = 10          # mm between parts
MIN_PX = 2000     # pixels along the image's shorter side
COLORS = ["teal", "goldenrod", "indianred", "steelblue", "olivedrab", "orchid"]


def stl_bbox(path):
    """(min xyz, max xyz) of a binary or ASCII STL."""
    with open(path, "rb") as f:
        data = f.read()
    lo, hi = [float("inf")] * 3, [float("-inf")] * 3
    n = struct.unpack("<I", data[80:84])[0] if len(data) >= 84 else 0
    if len(data) == 84 + 50 * n:                              # binary
        for i in range(n):
            v = struct.unpack_from("<9f", data, 84 + 50 * i + 12)
            for k in range(9):
                a = k % 3
                lo[a] = min(lo[a], v[k]); hi[a] = max(hi[a], v[k])
    else:                                                     # ASCII
        for line in data.decode(errors="ignore").splitlines():
            parts = line.split()
            if parts[:1] == ["vertex"]:
                for a in range(3):
                    x = float(parts[a + 1])
                    lo[a] = min(lo[a], x); hi[a] = max(hi[a], x)
    return lo, hi


def preview(folder):
    stls = sorted(f for f in os.listdir(folder) if f.lower().endswith(".stl"))
    if not stls:
        return
    boxes = [stl_bbox(os.path.join(folder, f)) for f in stls]
    flat = all(hi[2] - lo[2] < 3 for lo, hi in boxes)
    lines, x, depth = [], 0.0, 0.0
    for i, (f, (lo, hi)) in enumerate(zip(stls, boxes)):
        # left edge at x, centred in y, sitting on z = 0
        dx, dy, dz = x - lo[0], -(lo[1] + hi[1]) / 2, -lo[2]
        path = os.path.abspath(os.path.join(folder, f)).replace("\\", "/")
        lines.append(f'color("{COLORS[i % len(COLORS)]}") translate([{dx:.3f}, {dy:.3f}, {dz:.3f}]) import("{path}");')
        x += hi[0] - lo[0] + GAP
        depth = max(depth, hi[1] - lo[1])
    # image shape follows the layout (top view) or a fixed 16:10 (angled view);
    # the shorter side gets MIN_PX
    width = x - GAP
    aspect = max(1.0, min(4.0, width / depth)) if flat and depth > 0 else 1.6
    size = f"{round(MIN_PX * aspect)},{MIN_PX}"
    if flat:
        # aim the top view ourselves so the parts fill the frame (viewall
        # leaves wide margins): the orthographic view shows 2*d*tan(fov/2)
        # vertically at distance d, with OpenSCAD's 22.5 degree fov
        visible_h = 1.06 * max(depth, width / aspect)
        d = visible_h / (2 * math.tan(math.radians(22.5 / 2)))
        view = [f"--camera={width / 2:.2f},0,0,0,0,0,{d:.1f}"]
    else:
        view = ["--viewall", "--autocenter", "--camera=0,0,0,55,0,25,500"]
    with tempfile.NamedTemporaryFile("w", suffix=".scad", delete=False) as t:
        t.write("\n".join(lines) + "\n")
    out = os.path.join(folder, "preview.png")
    r = subprocess.run([OPENSCAD, "-o", out, "--render", "--backend=manifold", *view,
                        "--projection=" + ("o" if flat else "p"),
                        f"--imgsize={size}", "--colorscheme=Tomorrow", t.name],
                       capture_output=True, text=True)
    os.unlink(t.name)
    bad = [l for l in (r.stdout + r.stderr).splitlines() if "WARNING:" in l or "ERROR:" in l]
    if r.returncode or bad:
        print(f"FAIL  {out}", *bad, sep="\n      ")
        return False
    print(f"ok    {os.path.relpath(out)}")
    return True


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    ok = all([preview(d) is not False for d in sys.argv[1:]])
    sys.exit(0 if ok else 1)
