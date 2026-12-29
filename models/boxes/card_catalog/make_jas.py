#!/usr/bin/env python3
"""Write DIR/assembled.jas: the box closed, as a Cheetah3D scene - box.stl,
lid.stl and inlay.stl from the same folder, the lid and inlay (printed upside
down) flipped back over onto the box. Flat shaded: Cheetah ignores the normals
in every format it imports and smooths, so this writes its own format with
the "constraint" normal mode at 1 degree, as Cheetah saves it.

A .jas file is an Apple binary property list. cheetah_template.jas (next to
this script) is a scene saved by Cheetah 8.1.3 - camera, render settings, a
material, colour and shader tag per part - with the meshes emptied; this
fills them in. Mesh layout, as Cheetah writes it:
  vertex            big-endian float32 x, y, z, 0 per vertex
  polygons          big-endian int32: -n, then n vertex indices, per polygon;
                    Cheetah winds them the other way round from STL
  uvcoords          16 zero bytes per polygon corner
  colors            per vertex: A, B, G, R bytes (A = ff)
  edgeselection     one byte (2) per polygon corner
  polygonselection  big-endian int32 1 per polygon
  pointArray track  little-endian int32 count, 3, 1, 0, then float32 x, y, z
                    per vertex

usage: ./make_jas.py H DIR      (H = the closed box's total height, mm)
"""

import os
import plistlib
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
TEMPLATE = os.path.join(HERE, "cheetah_template.jas")
# part -> (colour, flipped onto the box like the lid?)
PARTS = {"Box": ((0.0, 0.5, 0.5), False),
         "Lid": ((0.8, 0.36, 0.36), True),
         "Inlay": ((0.85, 0.65, 0.13), True)}
NORMAL_TYPE, NORMAL_ANGLE = 2, 1.0     # Cheetah's "constraint" mode, 1 degree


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


def fill(obj, tris, colour, flip, h):
    if flip:   # printed upside down: rotate 180 about X, top at z = H
        tris = [tuple((x, -y, h - z) for x, y, z in t) for t in tris]
    verts, index, polys = [], {}, []
    for t in tris:
        ids = []
        for p in t:
            if p not in index:
                index[p] = len(verts)
                verts.append(p)
            ids.append(index[p])
        polys += [-3, ids[0], ids[2], ids[1]]          # Cheetah's winding
    nv, nt = len(verts), len(tris)
    r, g, b = (int(c * 255) for c in colour)
    obj["vertexcount"], obj["polygoncount"] = nv, nt
    obj["vertex"] = b"".join(struct.pack(">4f", *p, 0.0) for p in verts)
    obj["polygons"] = struct.pack(">%di" % len(polys), *polys)
    obj["uvcoords"] = bytes(16 * 3 * nt)
    obj["colors"] = bytes([255, b, g, r]) * nv
    obj["edgeselection"] = b"\x02" * (3 * nt)
    obj["polygonselection"] = struct.pack(">i", 1) * nt
    obj["normalType"], obj["normalAngle"] = NORMAL_TYPE, NORMAL_ANGLE
    obj["position"], obj["rotation"], obj["scale"] = [0.0] * 3, [0.0] * 3, [1.0] * 3
    for tr in obj["tracks2"]:
        p = tr["parameter"]
        if p == "pointArray":
            tr["value"] = struct.pack("<4i", nv, 3, 1, 0) + b"".join(struct.pack("<3f", *v) for v in verts)
        elif p in ("position", "rotation"):
            tr["value"] = [0.0] * 3
        elif p == "scale":
            tr["value"] = [1.0] * 3
        elif p == "normalType":
            tr["value"] = NORMAL_TYPE
        elif p == "normalAngle":
            tr["value"] = NORMAL_ANGLE


def main(h, folder):
    with open(TEMPLATE, "rb") as f:
        scene = plistlib.load(f)
    meshes = {o["name"]: o for o in scene["Objects"] if o.get("type") == "NGON"}
    if not os.path.exists(os.path.join(folder, "box.stl")):
        return True
    for name, (colour, flip) in PARTS.items():
        stl = os.path.join(folder, name.lower() + ".stl")
        if os.path.exists(stl):
            fill(meshes[name], stl_triangles(stl), colour, flip, h)
        else:   # no such part (e.g. no signature): drop its object
            scene["Objects"].remove(meshes[name])
    out = os.path.join(folder, "assembled.jas")
    with open(out, "wb") as f:
        plistlib.dump(scene, f, fmt=plistlib.FMT_BINARY)
    print(f"ok    {os.path.relpath(out)}")
    return True


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(0 if main(float(sys.argv[1]), sys.argv[2]) else 1)
