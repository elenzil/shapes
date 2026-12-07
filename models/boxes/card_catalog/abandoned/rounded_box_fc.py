"""FreeCAD build of the card catalog box (port of rounded_box.scad).

Reads its parameters from the same rounded_box.json presets as the OpenSCAD
model, builds exact (B-rep) geometry with real fillets and spline surfaces,
saves an .FCStd and exports STLs.

Usage (headless):
    PRESET="test print" OUT=out_dir \
        /Applications/FreeCAD.app/Contents/Resources/bin/freecadcmd rounded_box_fc.py
Env vars:
    PRESET  preset name in rounded_box.json   (default "resistor cards")
    OUT     output directory                   (default "fc_out")
    STL     "1" to also export <preset>_{box,lid,inlay}.stl (default "1")
"""

import json
import math
import os

import FreeCAD
import Part
from FreeCAD import Vector as V

HERE = os.path.dirname(os.path.abspath(__file__))

# ------------------------------------------------------------------ parameters

PRESET = os.environ.get("PRESET", "resistor cards")
OUT = os.environ.get("OUT", "fc_out")
WANT_STL = os.environ.get("STL", "1") == "1"


def load_params(preset):
    raw = json.load(open(os.path.join(HERE, "rounded_box.json")))["parameterSets"][preset]
    p = {}
    for k, v in raw.items():
        if v in ("true", "false"):
            p[k] = v == "true"
        else:
            try:
                p[k] = float(v)
            except ValueError:
                p[k] = v
    return p


P = load_params(PRESET)
globals().update(P)  # inner_l, wall, bump_h, ... exactly as in the .scad

# fixed constants (same as the .scad Hidden section)
e = 0.01
overcut = 1.0
bump_back = 0.5
min_ri = 0.5
min_skirt_groove = 0.4
min_bump_seam = 0.5
# OCC booleans fail silently on near-tangent contact (mesh-based OpenSCAD doesn't care).
# So features that would touch a face tangentially are lifted off it slightly, making
# every contact a clean transverse crossing; the resulting steps are far below print size.
lift = 0.01          # ridge troughs / bump & groove blend edges sit this far off their face
clip_grow = 0.02     # ridges are clipped to the cavity grown by this, so they cross the walls

# OpenSCAD text size -> FreeCAD ShapeString size (FreeCAD size = cap height)
TEXT_SCALE = 0.9555
# the Liberation Sans Bold that ships inside OpenSCAD, so glyphs match the .scad exactly
FONT = os.path.expanduser(
    "~/Applications/OpenSCAD.app/Contents/Resources/fonts/Liberation-2.00.1/ttf/LiberationSans-Bold.ttf")
if not os.path.exists(FONT):
    FONT = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"  # near-twin fallback

# derived dimensions
L = inner_l + 2 * wall
W = inner_w + 2 * wall
H = inner_h + 2 * floor_t
ri = max(r - wall, min_ri)
long_x = inner_l >= inner_w
body_h = H - lid_h
seam_h = body_h - overlap_h
bump_taper = bump_taper_k * bump_w

assert 0 < r_edge <= r, "r_edge must be between 0 and r"
assert seam_h >= floor_t + ri, "lid_h + overlap_h too tall for this box"
assert lid_h > floor_t + ri + clearance, "Lid too short above the box's tongue"
assert wall - tongue_t - clearance >= min_skirt, "lid skirt too thin"
assert not bump or bump_w >= math.pi * bump_h, "bump slopes > 45 degrees"
assert not bump or bump_z - bump_w / 2 - clearance > min_bump_seam, "bump too close to seam"
assert not bump or bump_z + bump_w / 2 + clearance < overlap_h, "bump above the tongue"
assert not bump or wall - tongue_t - clearance - bump_h > min_skirt_groove, "groove too deep"


# ------------------------------------------------------------- generic helpers

def raised_cos(t):
    """Smooth 0 -> 1 ramp for t in [0, 1], zero slope at both ends."""
    return (1 - math.cos(math.pi * t)) / 2


def slab(z0, z1):
    """Big block spanning z0..z1 (for keeping everything below/above a height)."""
    return Part.makeBox(2 * L, 2 * W, z1 - z0, V(-L, -W, z0))


def _edges_where(shape, pred):
    return [ed for ed in shape.Edges if pred([v.Point for v in ed.Vertexes])]


def rounded_block(l, w, h, rc, re, z0=0.0):
    """Block centered in XY, z0..z0+h: vertical edges radius rc, top/bottom edges re."""
    b = Part.makeBox(l, w, h, V(-l / 2, -w / 2, z0))
    if abs(rc - re) < 1e-9:
        return b.makeFillet(rc, b.Edges)      # one pass -> spherical corners
    vert = _edges_where(b, lambda ps: abs(ps[0].z - ps[-1].z) > 1e-6)
    b = b.makeFillet(rc, vert)
    flat = _edges_where(b, lambda ps: all(abs(p.z - z0) < 1e-6 for p in ps)
                        or all(abs(p.z - z0 - h) < 1e-6 for p in ps))
    return b.makeFillet(re, flat)


def rounded_prism(l, w, h, rc, z0):
    """Block centered in XY with only its vertical edges rounded (radius rc)."""
    b = Part.makeBox(l, w, h, V(-l / 2, -w / 2, z0))
    if rc <= 1e-6:
        return b
    vert = _edges_where(b, lambda ps: abs(ps[0].z - ps[-1].z) > 1e-6)
    return b.makeFillet(rc, vert)


def spline_xz(points):
    """Interpolating B-spline through (x, z) points, in the XZ plane."""
    c = Part.BSplineCurve()
    c.interpolate([V(x, 0, z) for x, z in points])
    return c.toShape()


# ----------------------------------------------------------------- base solids

def outer():
    return rounded_block(L, W, H, r, r_edge)


def cavity(dz=0.0):
    return rounded_block(inner_l, inner_w, inner_h, ri, ri, floor_t + dz)


def cavity_outline_prism(d, z0, h):
    """Cavity's vertical-wall outline grown by d, extruded z0..z0+h."""
    return rounded_prism(inner_l + 2 * d, inner_w + 2 * d, h, ri + d, z0)


# -------------------------------------------------------------------- features

def floor_ridges():
    long_ = max(inner_l, inner_w)
    short = min(inner_l, inner_w)
    n = math.ceil(long_ / (ridge_pitch / wave_steps))
    pts = [(-long_ / 2 + i * long_ / n,
            ridge_h * raised_cos(2 * (-long_ / 2 + i * long_ / n) / ridge_pitch))
           for i in range(n + 1)]
    top = spline_xz(pts)
    a, b = V(long_ / 2, 0, pts[-1][1]), V(-long_ / 2, 0, pts[0][1])
    lo_b, lo_a = V(-long_ / 2, 0, -overcut), V(long_ / 2, 0, -overcut)
    wire = Part.Wire([top, Part.makeLine(a, lo_a), Part.makeLine(lo_a, lo_b),
                      Part.makeLine(lo_b, b)])
    solid = Part.Face(wire).extrude(V(0, short + overcut, 0))
    solid.translate(V(0, -(short + overcut) / 2, floor_t + lift))
    if not long_x:
        solid.rotate(V(0, 0, 0), V(0, 0, 1), 90)
    g = clip_grow
    clip = rounded_block(inner_l + 2 * g, inner_w + 2 * g, inner_h + 2 * g, ri + g, ri + g, floor_t - g)
    return solid.common(clip)


def bump_segment(seg_len, g):
    """One bump along X, sticking out in +Y, centered at z = 0 (see .scad).
    Lofted through hill-shaped sections whose height follows the end taper."""
    w = bump_w + 2 * g
    hl = (seg_len + 2 * g) / 2
    tp = bump_taper + g
    nv = int(wave_steps)
    nt = max(6, int(math.ceil(wave_steps / 4)))
    base = g + lift                              # blend edges just off the face (see lift)
    xs = [-hl + tp * k / nt for k in range(nt + 1)] + \
         [hl - tp + tp * k / nt for k in range(nt + 1)]
    sections = []
    for x in xs:
        t = raised_cos(min(1.0, (hl - abs(x)) / tp))
        hpts = [V(x, base + bump_h * t * (1 - raised_cos(2 * v / w)), v)
                for v in (-w / 2 + w * j / nv for j in range(nv + 1))]
        c = Part.BSplineCurve()
        c.interpolate(hpts)
        p0, p1 = hpts[0], hpts[-1]
        b0, b1 = V(x, -bump_back, p0.z), V(x, -bump_back, p1.z)
        sections.append(Part.Wire([c.toShape(), Part.makeLine(p1, b1),
                                   Part.makeLine(b1, b0), Part.makeLine(b0, p0)]))
    return Part.makeLoft(sections, True, False)


def bumps(g):
    z = seam_h + bump_z
    fx = inner_l / 2 + tongue_t
    fy = inner_w / 2 + tongue_t
    parts = []
    if long_x or bump_short:
        for sy in (1, -1):
            s = bump_segment(bump_frac * inner_l, g)
            s.translate(V(0, fy, z))
            if sy < 0:
                s = s.mirror(V(0, 0, 0), V(0, 1, 0))
            parts.append(s)
    if (not long_x) or bump_short:
        for sx in (1, -1):
            s = bump_segment(bump_frac * inner_w, g)
            s.translate(V(0, fx, z))
            s.rotate(V(0, 0, 0), V(0, 0, 1), -90)
            if sx < 0:
                s = s.mirror(V(0, 0, 0), V(1, 0, 0))
            parts.append(s)
    out = parts[0]
    for s in parts[1:]:
        out = out.fuse(s)
    return out


def _text_shape(s, keep_left=False):
    import Draft
    doc = FreeCAD.ActiveDocument
    ss = Draft.make_shapestring(String=s, FontFile=FONT, Size=engrave_size * TEXT_SCALE)
    ss.KeepLeftMargin = keep_left
    doc.recompute()
    shape = ss.Shape.copy()
    doc.removeObject(ss.Name)
    return shape


def _right_bearing(ch):
    """Gap between a glyph's ink and its advance width. OpenSCAD's
    halign="right" aligns the advance, so the ink stops this far short.
    advance(ch) = right edge of ch+"I" minus right edge of "I" (left margins kept)."""
    ref = "I"
    adv = (_text_shape(ch + ref, True).BoundBox.XMax
           - _text_shape(ref, True).BoundBox.XMax)
    return adv - _text_shape(ch, True).BoundBox.XMax


def engrave_faces():
    """Text faces at z = 0, placed/mirrored like engrave_2d() in the .scad."""
    shape = _text_shape(engrave_text)
    bb = shape.BoundBox
    rsb = _right_bearing(engrave_text[-1]) if engrave_text[-1] != " " else 0.0
    # right (advance) edge / bottom edge at the inset corner, in the flipped
    # (viewer) frame, then mirrored into model coordinates
    shape.translate(V(L / 2 - engrave_inset - rsb - bb.XMax,
                      -W / 2 + engrave_inset - bb.YMin, 0))
    return shape.mirror(V(0, 0, 0), V(1, 0, 0))


def engraving():
    f = engrave_faces()
    s = f.extrude(V(0, 0, engrave_depth + e))
    s.translate(V(0, 0, -e))
    return s


def inlay():
    return engrave_faces().extrude(V(0, 0, engrave_depth))


# ----------------------------------------------------------------------- parts

def build():
    sh = outer().cut(cavity())

    # box: shell below body_h, outside of the wall cut back above the seam
    box = sh.common(slab(-e, body_h))
    ring = slab(seam_h, body_h + overcut).cut(
        cavity_outline_prism(tongue_t, seam_h - overcut, overlap_h + 3 * overcut))
    box = box.cut(ring)
    if engrave_text:
        box = box.cut(engraving())
    if ridges:
        box = box.fuse(floor_ridges())
    if bump:
        box = box.fuse(bumps(0.0))
    box = box.removeSplitter()

    # lid (assembled position): shell above the seam, inside rebate + grooves
    lid = sh.common(slab(seam_h, H + overcut))
    lid = lid.cut(cavity_outline_prism(tongue_t + clearance, seam_h - overcut,
                                       overcut + overlap_h + clearance))
    if bump:
        lid = lid.cut(bumps(clearance))
    lid = lid.removeSplitter()

    lid_print = lid.copy()
    lid_print.rotate(V(0, 0, 0), V(1, 0, 0), 180)
    lid_print.translate(V(0, 0, H))

    ink = inlay() if engrave_text else None
    return box, lid, lid_print, ink


def write_ascii_stl(shape, path, lin=0.01, ang=0.05):
    import MeshPart
    mesh = MeshPart.meshFromShape(Shape=shape, LinearDeflection=lin,
                                  AngularDeflection=ang, Relative=False)
    with open(path, "w") as f:
        f.write("solid fc\n")
        for fa in mesh.Facets:
            n = fa.Normal
            f.write(f"facet normal {n.x} {n.y} {n.z}\nouter loop\n")
            for p in fa.Points:
                f.write(f"vertex {p[0]} {p[1]} {p[2]}\n")
            f.write("endloop\nendfacet\n")
        f.write("endsolid fc\n")


def main():
    os.makedirs(OUT, exist_ok=True)
    doc = FreeCAD.newDocument("rounded_box")
    box, lid, lid_print, ink = build()
    for name, shp in (("Box", box), ("Lid", lid), ("Inlay", ink)):
        if shp is None:
            continue
        print(f"{name}: valid={shp.isValid()} solids={len(shp.Solids)} volume={shp.Volume:.2f}")
        doc.addObject("Part::Feature", name).Shape = shp
    doc.recompute()
    tag = PRESET.replace(" ", "_")
    doc.saveAs(os.path.join(os.path.abspath(OUT), f"{tag}.FCStd"))
    if WANT_STL:
        write_ascii_stl(box, os.path.join(OUT, f"{tag}_box.stl"))
        write_ascii_stl(lid_print, os.path.join(OUT, f"{tag}_lid.stl"))
        if ink is not None:
            write_ascii_stl(ink, os.path.join(OUT, f"{tag}_inlay.stl"))
    print("wrote", OUT)


if os.environ.get("FC_NO_MAIN") != "1":
    main()
