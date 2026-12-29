#!/usr/bin/env python3
"""Write DIR/assembled.obj + DIR/assembled.mtl: the box closed, as Wavefront
OBJ - box.stl, lid.stl and inlay.stl from the same folder, the lid and inlay
(printed upside down) flipped back over onto the box, one object and
material (colour) each. For previews: Quick Look, MeshLab, Cheetah3D...

Flat shading: vertices are shared, but every face points at its own normal
(f v//vn) and smoothing groups are off (s off).

OBJ is conventionally Y-up; the model is Z-up, so points go through
(x, y, z) -> (x, z, -y). Units: mm.

usage: ./make_obj.py H DIR      (H = the closed box's total height, mm)
"""

import os
import struct
import sys

# part -> (RGB colour, flipped onto the box like the lid?)
PARTS = {"box": ((0.0, 0.5, 0.5), False),
         "lid": ((0.8, 0.36, 0.36), True),
         "inlay": ((0.85, 0.65, 0.13), True)}


def stl_triangles(path):
    with open(path, "rb") as f:
        data = f.read()
    n = struct.unpack("<I", data[80:84])[0] if len(data) >= 84 else 0
    if len(data) == 84 + 50 * n:
        return [(v[0:3], v[3:6], v[6:9])
                for v in (struct.unpack_from("<9f", data, 84 + 50 * i + 12) for i in range(n))]
    verts = [tuple(map(float, l.split()[1:4]))
             for l in data.decode(errors="ignore").splitlines() if l.split()[:1] == ["vertex"]]
    return [tuple(verts[i:i + 3]) for i in range(0, len(verts) - 2, 3)]


def face_normal(a, b, c):
    u = [b[k] - a[k] for k in range(3)]
    v = [c[k] - a[k] for k in range(3)]
    n = (u[1]*v[2] - u[2]*v[1], u[2]*v[0] - u[0]*v[2], u[0]*v[1] - u[1]*v[0])
    m = (n[0]**2 + n[1]**2 + n[2]**2) ** 0.5
    return tuple(x / m for x in n) if m else (0.0, 1.0, 0.0)


def main(h, folder):
    parts = [p for p in PARTS if os.path.exists(os.path.join(folder, p + ".stl"))]
    if "box" not in parts or "lid" not in parts:
        return True
    obj = ["# card catalog box, closed - written by make_obj.py (units mm, Y up)",
           "mtllib assembled.mtl"]
    mtl = ["# colours for assembled.obj"]
    vi, ni = {}, {}           # OBJ indices are global and 1-based
    for name in parts:
        colour, flip = PARTS[name]
        obj += [f"o {name}", f"usemtl {name}"]     # its own v / vn lines follow
        faces = []
        for t in stl_triangles(os.path.join(folder, name + ".stl")):
            if flip:   # rotate 180 about X, top at z = H
                t = tuple((x, -y, h - z) for x, y, z in t)
            t = tuple((x, z, -y) for x, y, z in t)                 # Z up -> Y up
            nk = "vn %.5f %.5f %.5f" % face_normal(*t)
            if nk not in ni:
                ni[nk] = len(ni) + 1
                obj.append(nk)
            ids = []
            for p in t:
                vk = "v %.4f %.4f %.4f" % p
                if vk not in vi:
                    vi[vk] = len(vi) + 1
                    obj.append(vk)
                ids.append(vi[vk])
            faces.append("f %d//%d %d//%d %d//%d" % (ids[0], ni[nk], ids[1], ni[nk], ids[2], ni[nk]))
        obj += ["s off", *faces]
        mtl += [f"newmtl {name}", "Ka 0 0 0", "Kd %.3f %.3f %.3f" % colour,
                "Ks 0.2 0.2 0.2", "Ns 30", "d 1", "illum 2", ""]
    out = os.path.join(folder, "assembled.obj")
    with open(out, "w") as f:
        f.write("\n".join(obj) + "\n")
    with open(os.path.join(folder, "assembled.mtl"), "w") as f:
        f.write("\n".join(mtl))
    print(f"ok    {os.path.relpath(out)} (+ .mtl)")
    return True


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(0 if main(float(sys.argv[1]), sys.argv[2]) else 1)
