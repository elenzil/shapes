#!/usr/bin/env python3
"""Make divider cards for the card catalog box, each with a random packing of
wheel-shaped holes.

The card size and hole rules come from a preset in rounded_box.json (the
single source of parameters):
    card   = (inner_w - divider_gap_w) x (inner_h - divider_gap_h) x divider_t,
             corners rounded to r_in
    holes  = greedy packing: repeatedly the largest hole that still fits
             anywhere, capped at hole_max_frac * min(card w, h), keeping
             hole_edge from the card edges and hole_gap from every other hole,
             at a random spot among (nearly) equally good ones. Stops when
             nothing of hole_min_d fits.
             hole_shape = circle: every hole is a circle (Packer).
             hole_shape = polygon: holes with >= 3 spokes are regular n-gons,
             one side per spoke, sized against the actual shapes already
             placed (PolyPacker); 2-spoke and plain holes stay circles.
    spokes = each hole is a wheel: n spokes (spoke_w wide) from the rim to a
             circular inner ring, n = the largest prime keeping >= spoke_gap
             between neighbouring spokes at the rim (along the arc for
             circles, along the side for polygons). The ring sits where the
             gap between spokes just fits a spoke_fillet circle, so each
             opening ends in a round tip touching it; its hole is cut only if
             at least hole_min_d. Polygon wheels send their spokes to the edge
             midpoints or the corners, at random. spoke_wiggle > 0 curves the
             spokes (sideways offset = wiggle * length * sin(180 * waves * t),
             t = 0 at the ring, 1 at the rim; each wheel curls either way at
             random). spoke_bulge swells each spoke in one cosine bump cresting
             at t = spoke_bulge_at, spoke_bulge mm per mm of spoke length
             beyond spoke_bulge_from, so small wheels stay straight.

Each card is written to cards/ as a standalone .scad (the record: outline +
hole list, no dependency on rounded_box.scad, so it never changes later),
and the .stl exported from it goes to out/<preset>/cards/ (plus preview.png):
    cards/card_<w>_<h>_<t>_<seed>_<n>.scad, out/full/cards/card_..._<n>.stl
    e.g. card_88mm_135mm_1mm_01234_2.scad  ('p' = decimal point: 0p8mm)

One 5-digit seed per run (drawn from the clock unless --seed is given); card n
of the run uses its own RNGs seeded from (seed, n), so any card can be remade
with --seed and the same count. Existing files are never overwritten.

usage: ./make_dividers.py [--preset NAME] [--count N] [--seed S] [--no-stl]
                          [--shape circle|polygon] [--out DIR]
"""

import argparse
import json
import math
import os
import random
import subprocess
import sys
import time
from array import array
from collections import namedtuple

HERE = os.path.dirname(os.path.abspath(__file__))
CARDS = os.path.join(HERE, "cards")              # card .scad files (the records, tracked)
OUT = os.path.join(HERE, "out")                  # exports (ignored): out/<preset>/cards/
OPENSCAD_DEFAULT = os.path.expanduser("~/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD")

GRID = 0.25   # mm: coarse search grid for the next hole's center
TIE = 0.15    # mm: grid spots within this of the best radius count as ties

# preset values this script uses (numbers, plus the hole_shape string)
NUMERIC_KEYS = ("inner_w", "inner_h", "r_in", "divider_gap_w", "divider_gap_h",
                "divider_t", "hole_gap", "hole_edge", "hole_min_d", "hole_max_frac",
                "spoke_w", "spoke_gap", "spoke_fillet", "spoke_wiggle", "spoke_waves",
                "spoke_bulge", "spoke_bulge_at", "spoke_bulge_from")
TEXT_KEYS = ("hole_shape",)

PRIMES = [n for n in range(2, 200) if all(n % f for f in range(2, int(n ** 0.5) + 1))]
POLY_PRIMES = PRIMES[1:]      # 3, 5, 7, ...: polygon side counts

# One hole as written to the card: centre, radius (corners, for polygons),
# spoke count, spoke angle (degrees), curl direction, kind (0 circle,
# 1 polygon with spokes to edge midpoints, 2 polygon with spokes to corners)
Wheel = namedtuple("Wheel", "x y r spokes angle curl kind")


def load_preset(name):
    with open(os.path.join(HERE, "rounded_box.json")) as f:
        sets = json.load(f)["parameterSets"]
    if name not in sets:
        sys.exit(f"No preset {name!r} in rounded_box.json; have: {', '.join(sets)}")
    ps = sets[name]
    return ({k: float(ps[k]) for k in NUMERIC_KEYS if k in ps} |
            {k: ps[k] for k in TEXT_KEYS if k in ps})


def largest_prime_at_most(k):
    return max((n for n in PRIMES if n <= k), default=0)


def spokes(r, p):
    """Spoke count for a hole of radius r: the largest prime n with
    2*pi*r/n - spoke_w >= spoke_gap (arc between spoke edges at the rim);
    0 (plain hole) if not even 2 fit."""
    return largest_prime_at_most(2 * math.pi * r / (p["spoke_gap"] + p["spoke_w"]) + 1e-9)


def mm(v):
    """88 -> '88mm', 87.5 -> '87p5mm', 0.8 -> '0p8mm'"""
    s = f"{v:.2f}".rstrip("0").rstrip(".")
    return s.replace(".", "p") + "mm"


class Packer:
    """Greedy largest-empty-circle packing on a w x h card."""

    def __init__(self, w, h, edge, gap, rng):
        self.w, self.h, self.edge, self.gap, self.rng = w, h, edge, gap, rng
        self.holes = []                       # [x, y, r]
        self.nx = int(w / GRID) + 1
        self.ny = int(h / GRID) + 1
        # clearance[i]: radius of the largest hole centered at grid point i
        self.clear = array("d", (self.edge_clear(ix * GRID, iy * GRID)
                                 for iy in range(self.ny) for ix in range(self.nx)))

    def edge_clear(self, x, y):
        return min(x, self.w - x, y, self.h - y) - self.edge

    def clearance(self, x, y):
        """Exact radius available for a hole centered at (x, y)."""
        c = self.edge_clear(x, y)
        for hx, hy, hr in self.holes:
            c = min(c, math.hypot(x - hx, y - hy) - hr - self.gap)
        return c

    def lower_clearance(self, x, y, reach, new_clear):
        """After placing a hole centred at (x, y): lower the clearance of every
        grid point within reach to new_clear(px, py) where that is smaller.
        Only points within (hole size + gap + largest current clearance) can
        drop, so callers pass that as reach."""
        x0, x1 = max(0, int((x - reach) / GRID)), min(self.nx - 1, int((x + reach) / GRID) + 1)
        y0, y1 = max(0, int((y - reach) / GRID)), min(self.ny - 1, int((y + reach) / GRID) + 1)
        clear, nx = self.clear, self.nx
        for iy in range(y0, y1 + 1):
            py, row = iy * GRID, iy * nx
            for ix in range(x0, x1 + 1):
                i = row + ix
                c = new_clear(ix * GRID, py)
                if c < clear[i]:
                    clear[i] = c

    def add(self, x, y, r):
        reach = r + self.gap + max(self.clear)
        self.holes.append([x, y, r])
        lim = r + self.gap
        self.lower_clearance(x, y, reach, lambda px, py: math.hypot(px - x, py - y) - lim)

    def refine(self, x, y):
        """Hill-climb from a grid spot to the locally best exact center."""
        best = self.clearance(x, y)
        step = GRID
        while step > 0.002:
            moved = False
            for dx, dy in ((step, 0), (-step, 0), (0, step), (0, -step),
                           (step, step), (step, -step), (-step, step), (-step, -step)):
                c = self.clearance(x + dx, y + dy)
                if c > best + 1e-9:
                    x, y, best, moved = x + dx, y + dy, c, True
                    break
            if not moved:
                step /= 2
        return x, y, best

    def next_hole(self, r_min, r_max):
        clear = self.clear
        best = max(clear)
        if best < r_min:
            return False
        if best >= r_max:
            # a full-size hole fits: any spot where it fits, at random
            spots = [i for i, c in enumerate(clear) if c >= r_max]
            i = self.rng.choice(spots)
            self.add((i % self.nx) * GRID, (i // self.nx) * GRID, r_max)
            return True
        cut = best - TIE
        spots = [i for i, c in enumerate(clear) if c >= cut]
        i = self.rng.choice(spots)
        x, y, r = self.refine((i % self.nx) * GRID, (i // self.nx) * GRID)
        if r < r_min:
            clear[i] = -1   # grid overestimated this spot; skip it
            return True
        self.add(x, y, r)
        return True

    def pack(self, r_min, r_max):
        while self.next_hole(r_min, r_max):
            pass
        return self.placed()

    def placed(self):
        return self.holes


# ------------------------------------------------------------------ polygons
#
# Regular polygon (n sides, circumradius R, centre (cx, cy)), oriented by th:
# the direction from the centre to the middle of its first edge. Everything
# below is O(1) per query by folding a direction into one edge's sector.


def poly_dist(px, py, cx, cy, R, n, th):
    """Signed distance from a point to a regular polygon (negative inside)."""
    dx, dy = px - cx, py - cy
    r = math.hypot(dx, dy)
    if r == 0:
        return -R * math.cos(math.pi / n)
    sector = 2 * math.pi / n
    phi = (math.atan2(dy, dx) - th + math.pi / n) % sector - math.pi / n
    x, y = r * math.cos(phi), abs(r * math.sin(phi))
    a, hs = R * math.cos(math.pi / n), R * math.sin(math.pi / n)
    if y <= hs:
        return x - a                  # nearest feature is this sector's edge (inside: < 0)
    return math.hypot(x - a, y - hs)  # beyond the end of the edge: nearest is the corner (always outside)


def poly_support(R, n, th, ux, uy):
    """max over the polygon (centred at 0) of p . u, for unit u."""
    sector = 2 * math.pi / n
    # vertices sit at th + pi/n + k*sector; fold u's angle to the nearest one
    psi = (math.atan2(uy, ux) - th - math.pi / n + sector / 2) % sector - sector / 2
    return R * math.cos(psi)


def poly_vertices(cx, cy, R, n, th):
    return [(cx + R * math.cos(th + math.pi / n + 2 * math.pi * k / n),
             cy + R * math.sin(th + math.pi / n + 2 * math.pi * k / n)) for k in range(n)]


class Shape:
    """A placed hole: a circle (n < 3) or a regular polygon (n >= 3)."""
    __slots__ = ("x", "y", "R", "n", "th")

    def __init__(self, x, y, R, n, th):
        self.x, self.y, self.R, self.n, self.th = x, y, R, n, th

    def is_poly(self):
        return self.n >= 3

    def dist(self, px, py):
        if self.is_poly():
            return poly_dist(px, py, self.x, self.y, self.R, self.n, self.th)
        return math.hypot(px - self.x, py - self.y) - self.R

    def support(self, ux, uy):
        s = self.x * ux + self.y * uy
        return s + (poly_support(self.R, self.n, self.th, ux, uy) if self.is_poly() else self.R)

    def normals(self):
        return [(math.cos(self.th + 2 * math.pi * k / self.n),
                 math.sin(self.th + 2 * math.pi * k / self.n)) for k in range(self.n)]


def shapes_clear(a, b, gap):
    """True if shapes a and b are at least gap apart (exact for circles and
    convex polygons)."""
    d = math.hypot(a.x - b.x, a.y - b.y)
    if d - a.R - b.R >= gap:                       # bounding circles already clear
        return True
    if not a.is_poly() and not b.is_poly():
        return d - a.R - b.R >= gap
    if not a.is_poly():
        a, b = b, a                                # a is the polygon
    if not b.is_poly():
        return a.dist(b.x, b.y) - b.R >= gap
    # two polygons: separated (SAT on both shapes' edge normals)?
    for ux, uy in a.normals() + b.normals():
        if a.support(ux, uy) < -b.support(-ux, -uy) or b.support(ux, uy) < -a.support(-ux, -uy):
            break
    else:
        return False                               # overlapping
    # disjoint convex polygons: the distance is from a vertex of one to the other
    m = min(min(b.dist(vx, vy) for vx, vy in poly_vertices(a.x, a.y, a.R, a.n, a.th)),
            min(a.dist(vx, vy) for vx, vy in poly_vertices(b.x, b.y, b.R, b.n, b.th)))
    return m >= gap


def poly_spokes(R, p):
    """Spokes (= sides) for a polygon hole of circumradius R: the largest prime
    n >= 3 whose side leaves >= spoke_gap between spokes (side - spoke_w);
    0 if not even a triangle qualifies."""
    best = 0
    for n in POLY_PRIMES:
        if 2 * R * math.sin(math.pi / n) - p["spoke_w"] >= p["spoke_gap"]:
            best = n
        else:
            break
    return best


def poly_R_range(n, p):
    """Circumradii for which poly_spokes() gives exactly n: [lo, hi)."""
    nxt = POLY_PRIMES[POLY_PRIMES.index(n) + 1]
    g = p["spoke_gap"] + p["spoke_w"]
    lo = g / (2 * math.sin(math.pi / n))
    hi = g / (2 * math.sin(math.pi / nxt))
    return lo, hi


class PolyPacker(Packer):
    """Greedy packing where holes with >= 3 spokes are regular polygons (one
    side per spoke) and smaller ones circles. Each new hole is the largest
    that fits against the real shapes already placed - not their bounding
    circles: the clearance grid holds the distance to the actual shapes, and
    each candidate spot tries several rotations and the spoke counts its size
    could have, growing the polygon until it touches something."""

    CANDIDATES = 24     # spots tried per hole
    ROTATIONS = 12      # rotations tried per spot (within one sector)

    def __init__(self, w, h, edge, gap, rng, p):
        super().__init__(w, h, edge, gap, rng)
        self.p = p
        self.shapes = []

    def clearance(self, x, y):
        c = self.edge_clear(x, y)
        for s in self.shapes:
            c = min(c, s.dist(x, y) - self.gap)
        return c

    def add_shape(self, s):
        reach = s.R + self.gap + max(self.clear)
        self.shapes.append(s)
        gap = self.gap
        self.lower_clearance(s.x, s.y, reach, lambda px, py: s.dist(px, py) - gap)

    def fits(self, cand):
        e = self.edge
        if (cand.support(1, 0) > self.w - e or -cand.support(-1, 0) < e or
                cand.support(0, 1) > self.h - e or -cand.support(0, -1) < e):
            return False
        return all(shapes_clear(cand, s, self.gap) for s in self.shapes)

    def grow(self, x, y, n, th, lo, hi):
        """Largest circumradius in [lo, hi] for an n-gon at (x, y), rotation th."""
        if not self.fits(Shape(x, y, lo, n, th)):
            return None
        for _ in range(14):
            mid = (lo + hi) / 2
            if self.fits(Shape(x, y, mid, n, th)):
                lo = mid
            else:
                hi = mid
        return lo

    def best_at(self, x, y):
        """Largest consistent hole centred at (x, y): (R, n, th) or None."""
        c = self.clearance(x, y)
        if c <= 0:
            return None
        best = None
        if poly_spokes(c, self.p) < 3:              # a circle can sit here
            best = (c, 0, 0.0)
        for n in POLY_PRIMES:
            lo_n, hi_n = poly_R_range(n, self.p)
            if lo_n > c / math.cos(math.pi / n):     # can't be this big here
                break
            hi = min(c / math.cos(math.pi / n), hi_n - 1e-6)
            lo = max(c, lo_n)
            if lo > hi:
                continue
            sector = 2 * math.pi / n
            for k in range(self.ROTATIONS):
                th = sector * (k + self.rng.random() * 0.5) / self.ROTATIONS
                R = self.grow(x, y, n, th, lo, hi)
                if R is not None and (best is None or R > best[0] + 1e-9):
                    best = (R, n, th)
        return best

    def next_hole(self, r_min, r_max):
        clear = self.clear
        top = max(clear)
        if top < r_min:
            return False
        # candidate spots: highest clearance first, spread out (no two closer
        # than a third of the best clearance), down to half the best - a
        # polygon can be up to twice its incircle-limited clearance
        order = sorted(range(len(clear)), key=clear.__getitem__, reverse=True)
        spots, sep2 = [], (top / 3) ** 2
        for i in order:
            if clear[i] < top / 2 or len(spots) >= self.CANDIDATES:
                break
            x, y = (i % self.nx) * GRID, (i // self.nx) * GRID
            if all((x - sx) ** 2 + (y - sy) ** 2 >= sep2 for sx, sy in spots):
                spots.append((x, y))
        results = []
        for x, y in spots:
            b = self.best_at(x, y)
            if b:
                results.append((b[0], x, y, b[1], b[2]))
        if not results:
            clear[order[0]] = -1
            return True
        R_best = max(r[0] for r in results)
        R, x, y, n, th = self.rng.choice([r for r in results if r[0] >= R_best - TIE])
        R, x, y, n, th = self.polish(R, x, y, n, th)
        if R < r_min:
            clear[(int(round(y / GRID))) * self.nx + int(round(x / GRID))] = -1
            return True
        # cap: a circle at r_max, a polygon whose incircle is r_max
        cap = r_max / math.cos(math.pi / n) if n else r_max
        self.add_shape(Shape(x, y, min(R, cap), n, th))
        return True

    def polish(self, R, x, y, n, th):
        """Nudge the winner's centre to grow it a little more."""
        step = GRID / 2
        while step > 0.01:
            moved = False
            for dx, dy in ((step, 0), (-step, 0), (0, step), (0, -step)):
                b = self.best_at(x + dx, y + dy)
                if b and b[0] > R + 1e-6:
                    R, n, th = b
                    x, y, moved = x + dx, y + dy, True
                    break
            if not moved:
                step /= 2
        return R, x, y, n, th

    def placed(self):
        return self.shapes


def make_wheels(p, w, h, r_max, seed, n):
    """Pack card n of run seed and turn its holes into Wheels."""
    rng = random.Random(f"{seed}-{n}")
    curl_rng = random.Random(f"{seed}-{n}-curl")     # separate streams: older
    wheels = []                                      # cards still reproduce
    if p["hole_shape"] == "polygon":
        style_rng = random.Random(f"{seed}-{n}-style")
        for sh in PolyPacker(w, h, p["hole_edge"], p["hole_gap"], rng, p).pack(p["hole_min_d"] / 2, r_max):
            if sh.is_poly():                        # spokes to edge midpoints (1) or corners (2), at random
                kind, k, ang = style_rng.choice((1, 2)), sh.n, math.degrees(sh.th)
            else:                                   # small holes stay circles: 2 spokes or none
                kind, k = 0, (2 if spokes(sh.R, p) >= 2 else 0)
                ang = rng.uniform(0, 180) if k else 0
            wheels.append(Wheel(sh.x, sh.y, sh.R, k, ang, curl_rng.choice((1, -1)), kind))
    else:
        for x, y, r in Packer(w, h, p["hole_edge"], p["hole_gap"], rng).pack(p["hole_min_d"] / 2, r_max):
            k = spokes(r, p)
            wheels.append(Wheel(x, y, r, k, rng.uniform(0, 360 / k) if k else 0,
                                curl_rng.choice((1, -1)), 0))
    return wheels


def card_scad(p, preset, seed, n, w, h, wheels):
    # diameters rounded DOWN to the written precision, so rounding never eats
    # into the gaps
    rows = ",\n".join(f"    [{wh.x:8.3f}, {wh.y:8.3f}, {math.floor(2*wh.r*1000 - 2)/1000:7.3f}, "
                      f"{wh.spokes:3d}, {wh.angle:7.3f}, {wh.curl:2d}, {wh.kind}]"
                      for wh in wheels)
    return f"""// Divider card for the card catalog box - generated by make_dividers.py.
// Standalone: edit or re-export freely; it does not read rounded_box.scad.
// preset "{preset}", seed {seed:05d}, card {n}, {time.strftime('%Y-%m-%d %H:%M')}
// Everything that determined this card (rerun with the same values and
// `--seed {seed:05d}` to reproduce it):
// params: {json.dumps(dict(sorted(p.items())) | {"GRID": GRID, "TIE": TIE}, sort_keys=False)}
// Prints lying flat.

card_w  = {w:g};
card_h  = {h:g};
card_t  = {p['divider_t']:g};
corner  = {p['r_in']:g};   // = the box's inside corner radius
spoke_w = {p['spoke_w']:g};
fillet  = {p['spoke_fillet']:g};   // radius where spokes blend into the rim and the inner ring
wiggle  = {p['spoke_wiggle']:g};   // spoke curve: sideways offset as a fraction of spoke length (0 = straight)
waves   = {p['spoke_waves']:g};   // half-waves... 0.5 = swept, 1 = bowed, 2 = S, more = wavy
bulge   = {p['spoke_bulge']:g};   // swell at the crest, in mm per mm of spoke length beyond bulge_from
bulge_from = {p['spoke_bulge_from']:g};   // spokes shorter than this (mm) don't swell
bulge_at = {p['spoke_bulge_at']:g};   // where the swell crests along the spoke (0 = ring, 1 = rim)
min_hub_hole = {p['hole_min_d']:g};   // inner ring is solid if its hole would be smaller than this (= hole_min_d)

// [x, y, diameter, spokes, angle, curl, kind]: x/y from the card's lower-left
// corner, spokes = a prime (0 = plain hole), angle = rotation of the spokes,
// curl = +1 / -1 direction of the spoke curve, kind = 0 circle, 1 polygon
// with spokes to its edge midpoints, 2 polygon with spokes to its corners
// (polygons: one side per spoke, diameter across the corners, angle = the
// direction of the first edge's midpoint); largest first
holes = [
{rows}
];

$fa = 2; $fs = 0.3;

// The open part of one wheel-shaped hole: the disc, minus n spokes running
// from the rim in to an inner ring (spoke_w thick, open in the middle).
// Shrinking the openings and growing them back by a round offset rounds
// their corners, so every spoke blends into the rim and the ring with a
// fillet f (capped at d/12 so small holes' openings don't vanish).
// The ring sits where the gap between neighbouring spokes is just wide
// enough for a fillet circle: there each opening ends in a round tip that
// touches the ring. (With f = 0 that is where the spoke edges meet.)
// Curved spokes leave the ring at an angle phi, which narrows the gap
// between them there by cos(phi), so the ring moves out to match.
// Polygon wheels (kind 1, 2) have n sides; spokes run to the edge midpoints
// (1) or the corners (2). The inner ring is always a circle.
module wheel(d, n, a, curl, kind = 0) {{
    if (n < 2) circle(d = d);
    else {{
        f   = min(fillet, d / 12);
        phi = atan(wiggle * PI * waves);           // spoke angle off radial, at the ring
        rh  = (f + spoke_w/2) / (sin(180 / n) * cos(phi)) - f;   // where the ring meets the spokes
        sa  = kind == 2 ? a + 180 / n : a;         // spoke directions start here
        r1  = kind == 1 ? d/2 * cos(180 / n) : d/2;   // spoke length: to the edge midpoint or corner/rim
        // the openings get their fillets; the hub hole is a plain circle cut
        // separately, so a small one isn't erased by the rounding offsets
        offset(r = f) offset(delta = -f) difference() {{
            outline(d, n, a, kind);
            rotate(sa) for (i = [0:n-1]) rotate(i * 360 / n)
                if (wiggle == 0 && bulge == 0) translate([rh - spoke_w/2, -spoke_w/2]) square([d, spoke_w]);
                else spoke(rh - spoke_w/2, r1, curl, n);
            circle(r = rh);
        }}
        if (2 * (rh - spoke_w) >= min_hub_hole) circle(r = rh - spoke_w);
    }}
}}

// Hole outline: a circle (kind 0) or a regular n-gon with corners on the
// circle of diameter d, first edge's midpoint at angle a.
module outline(d, n, a, kind) {{
    if (kind == 0) circle(d = d);
    else rotate(a + 180 / n) circle(d = d, $fn = n);
}}


// One spoke along +x, from radius r0 (inside the ring) to just past the rim
// r1 (one of n), curved by wiggle/waves and widened by bulge: a chain of
// hulled circles. The swell is sin^2(180 * t^k), with k chosen so it crests
// at t = bulge_at; its height is bulge * (L - bulge_from), never more than
// half the opening beside the spoke at the crest.
module spoke(r0, r1, curl, n) {{
    L = r1 - r0;
    m = 24;
    t_end = (L + 1) / L;                       // run 1 mm past the rim
    k  = ln(0.5) / ln(bulge_at);
    rc = r0 + bulge_at * L;                    // crest radius
    extra = min(bulge * max(0, L - bulge_from), 0.5 * max(0, 2 * PI * rc / n - spoke_w));
    pts = [for (i = [0:m]) let(t = t_end * i / m)
              [r0 + t * L, curl * wiggle * L * sin(180 * waves * t),
               spoke_w + (t <= 1 ? extra * pow(sin(180 * pow(t, k)), 2) : 0)]];
    for (i = [0:m-1]) hull() {{
        translate([pts[i][0], pts[i][1]])         circle(d = pts[i][2], $fn = 16);
        translate([pts[i+1][0], pts[i+1][1]])     circle(d = pts[i+1][2], $fn = 16);
    }}
}}

linear_extrude(card_t)
    difference() {{
        translate([corner, corner]) offset(r = corner)
            square([card_w - 2*corner, card_h - 2*corner]);
        for (c = holes) translate([c[0], c[1]]) wheel(c[2], c[3], c[4], c[5], c[6]);
    }}
"""


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--preset", default="full")
    ap.add_argument("--count", type=int, default=1)
    ap.add_argument("--seed", type=int, help="5-digit run seed (default: from the clock)")
    ap.add_argument("--no-stl", action="store_true", help="write only the .scad files")
    ap.add_argument("--out", help="write .scad and .stl here instead of cards/ and out/<preset>/cards/")
    ap.add_argument("--shape", choices=("circle", "polygon"),
                    help="override the preset's hole_shape")
    a = ap.parse_args()

    p = load_preset(a.preset)
    if a.shape:
        p["hole_shape"] = a.shape
    w = p["inner_w"] - p["divider_gap_w"]
    h = p["inner_h"] - p["divider_gap_h"]
    seed = a.seed if a.seed is not None else random.Random(time.time_ns()).randrange(100000)
    if not 0 <= seed < 100000:
        sys.exit("--seed must be 0..99999")
    r_max = min(p["hole_max_frac"] * min(w, h), min(w, h) - 2 * p["hole_edge"]) / 2
    if 2 * r_max < p["hole_min_d"]:
        sys.exit("Card too small for even one hole with these margins")

    slug = "".join(ch if ch.isalnum() else "_" for ch in a.preset.lower()).strip("_")
    scad_dir, stl_dir = (a.out, a.out) if a.out else (CARDS, os.path.join(OUT, slug, "cards"))
    os.makedirs(scad_dir, exist_ok=True)
    os.makedirs(stl_dir, exist_ok=True)
    base = f"card_{mm(w)}_{mm(h)}_{mm(p['divider_t'])}_{seed:05d}"
    names = [f"{base}_{n}" for n in range(1, a.count + 1)]
    clash = [path for nm in names
             for path in (os.path.join(scad_dir, nm + ".scad"), os.path.join(stl_dir, nm + ".stl"))
             if os.path.exists(path)]
    if clash:
        sys.exit(f"Refusing to overwrite: {', '.join(clash)} (try another --seed)")

    openscad = os.environ.get("OPENSCAD", OPENSCAD_DEFAULT)
    print(f"preset {a.preset!r}: card {w:g} x {h:g} x {p['divider_t']:g} mm, seed {seed:05d}")
    for n, nm in enumerate(names, 1):
        t0 = time.time()
        wheels = make_wheels(p, w, h, r_max, seed, n)
        scad = os.path.join(scad_dir, nm + ".scad")
        with open(scad, "w") as f:
            f.write(card_scad(p, a.preset, seed, n, w, h, wheels))
        msg = f"{nm}: {len(wheels)} holes, {time.time() - t0:.1f} s"
        if not a.no_stl:
            r = subprocess.run([openscad, "-o", os.path.join(stl_dir, nm + ".stl"),
                                "--export-format", "binstl", "--backend=manifold", scad],
                               capture_output=True, text=True)
            bad = [l for l in (r.stdout + r.stderr).splitlines() if "WARNING:" in l or "ERROR:" in l]
            if r.returncode or bad:
                print(msg, "- STL export FAILED", *bad, sep="\n  ")
                sys.exit(1)
            msg += " + stl"
        print(msg)
    if not a.no_stl:
        sys.stdout.flush()
        subprocess.run([sys.executable, os.path.join(HERE, "make_preview.py"), stl_dir])


if __name__ == "__main__":
    main()
