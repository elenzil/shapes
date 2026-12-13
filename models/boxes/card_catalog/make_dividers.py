#!/usr/bin/env python3
"""Make divider cards for the card catalog box, each with a random packing of
round holes.

The card size and hole rules come from a preset in rounded_box.json (the
single source of parameters):
    card   = (inner_w - divider_gap_w) x (inner_h - divider_gap_h) x divider_t,
             corners rounded to r_in
    holes  = greedy circle packing: repeatedly the largest hole that still
             fits anywhere, capped at hole_max_frac * min(card w, h), keeping
             hole_edge from the card edges and hole_gap from every other hole.
             While capped-size holes still fit, each goes at a random spot
             among all that fit; after that, at a random spot among those
             giving (nearly) the biggest hole. Stops when nothing of
             hole_min_d fits.
    spokes = each hole is a wheel: n spokes (spoke_w wide) from the rim to
             an inner ring, n = the largest prime keeping >= spoke_gap of arc
             between neighbouring spokes at the rim. The inner ring sits where
             the spokes' edges meet, r = spoke_w / (2 sin(180/n)), and is
             spoke_w thick (solid if that leaves almost no hole inside).
             Each wheel is turned by a random angle. spoke_wiggle > 0 curves
             the spokes: sideways offset = wiggle * length * sin(180 * waves * t)
             along the spoke (t = 0 at the ring, 1 at the rim): waves 0.5 =
             swept (pinwheel), 1 = bowed, 2 = S, more = wavy; each wheel
             curls clockwise or anticlockwise at random. spoke_bulge widens
             each spoke in one smooth cosine swell, cresting at t =
             spoke_bulge_at and back to spoke_w at the ring and rim. The
             swell grows with spoke length: spoke_bulge (mm per mm) times
             the length beyond spoke_bulge_from, so short spokes (small
             wheels) stay straight and the big wheels swell most.

Each card is written to cards/ as a standalone .scad (the record: outline +
hole list, no dependency on rounded_box.scad, so it never changes later) and
the .stl exported from it:
    cards/card_<w>_<h>_<t>_<seed>_<n>.scad / .stl
    e.g. card_88mm_135mm_0p8mm_01234_2.scad  ('p' = decimal point)

One 5-digit seed per run (drawn from the clock unless --seed is given); card n
of the run uses its own RNG seeded from (seed, n), so any card can be remade
with --seed and the same count. Existing files are never overwritten.

usage: ./make_dividers.py [--preset NAME] [--count N] [--seed S] [--no-stl]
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

HERE = os.path.dirname(os.path.abspath(__file__))
CARDS = os.path.join(HERE, "cards")
OPENSCAD_DEFAULT = os.path.expanduser("~/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD")

GRID = 0.25   # mm: coarse search grid for the next hole's center
TIE = 0.15    # mm: grid spots within this of the best radius count as ties


def load_preset(name):
    with open(os.path.join(HERE, "rounded_box.json")) as f:
        sets = json.load(f)["parameterSets"]
    if name not in sets:
        sys.exit(f"No preset {name!r} in rounded_box.json; have: {', '.join(sets)}")
    return {k: float(v) for k, v in sets[name].items()
            if k in ("inner_w", "inner_h", "r_in", "divider_gap_w", "divider_gap_h",
                     "divider_t", "hole_gap", "hole_edge", "hole_min_d", "hole_max_frac",
                     "spoke_w", "spoke_gap", "spoke_fillet",
                     "spoke_wiggle", "spoke_waves", "spoke_bulge", "spoke_bulge_at",
                     "spoke_bulge_from")}


def largest_prime_at_most(k):
    for n in range(int(k), 1, -1):
        if all(n % f for f in range(2, int(n ** 0.5) + 1)):
            return n
    return 0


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

    def add(self, x, y, r):
        # Only grid points whose clearance can drop are updated: those within
        # r + gap + (largest current clearance) of the new hole's center.
        reach = r + self.gap + max(self.clear)
        self.holes.append([x, y, r])
        x0, x1 = max(0, int((x - reach) / GRID)), min(self.nx - 1, int((x + reach) / GRID) + 1)
        y0, y1 = max(0, int((y - reach) / GRID)), min(self.ny - 1, int((y + reach) / GRID) + 1)
        clear, nx, lim = self.clear, self.nx, r + self.gap
        for iy in range(y0, y1 + 1):
            py, row = iy * GRID, iy * nx
            for ix in range(x0, x1 + 1):
                i = row + ix
                c = math.hypot(ix * GRID - x, py - y) - lim
                if c < clear[i]:
                    clear[i] = c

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
        return self.holes


def card_scad(p, preset, seed, n, w, h, wheels):
    # diameters rounded DOWN to the written precision, so rounding never eats
    # into the gaps
    rows = ",\n".join(f"    [{x:8.3f}, {y:8.3f}, {math.floor(2*r*1000 - 2)/1000:7.3f}, {k:3d}, {a:7.3f}, {c:2d}]"
                      for x, y, r, k, a, c in wheels)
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
min_hub_hole = 1;   // inner ring is solid if its hole would be smaller than this

// [x, y, diameter, spokes, angle, curl]: x/y from the card's lower-left corner,
// spokes = a prime (0 = plain hole), angle = rotation of the spokes,
// curl = +1 / -1 direction of the spoke curve; largest first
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
module wheel(d, n, a, curl) {{
    if (n < 2) circle(d = d);
    else {{
        f   = min(fillet, d / 12);
        phi = atan(wiggle * PI * waves);           // spoke angle off radial, at the ring
        rh  = (f + spoke_w/2) / (sin(180 / n) * cos(phi)) - f;   // outer radius of the ring
        offset(r = f) offset(delta = -f) difference() {{
            circle(d = d);
            rotate(a) for (i = [0:n-1]) rotate(i * 360 / n)
                if (wiggle == 0 && bulge == 0) translate([rh - spoke_w/2, -spoke_w/2]) square([d, spoke_w]);
                else spoke(rh - spoke_w/2, d/2, curl, n);
            difference() {{
                circle(r = rh);
                if (2 * (rh - spoke_w) >= min_hub_hole) circle(r = rh - spoke_w);
            }}
        }}
    }}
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
        for (c = holes) translate([c[0], c[1]]) wheel(c[2], c[3], c[4], c[5]);
    }}
"""


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--preset", default="resistor cards")
    ap.add_argument("--count", type=int, default=1)
    ap.add_argument("--seed", type=int, help="5-digit run seed (default: from the clock)")
    ap.add_argument("--no-stl", action="store_true", help="write only the .scad files")
    a = ap.parse_args()

    p = load_preset(a.preset)
    w = p["inner_w"] - p["divider_gap_w"]
    h = p["inner_h"] - p["divider_gap_h"]
    seed = a.seed if a.seed is not None else random.Random(time.time_ns()).randrange(100000)
    if not 0 <= seed < 100000:
        sys.exit("--seed must be 0..99999")
    r_max = min(p["hole_max_frac"] * min(w, h), min(w, h) - 2 * p["hole_edge"]) / 2
    if 2 * r_max < p["hole_min_d"]:
        sys.exit("Card too small for even one hole with these margins")

    os.makedirs(CARDS, exist_ok=True)
    base = f"card_{mm(w)}_{mm(h)}_{mm(p['divider_t'])}_{seed:05d}"
    names = [f"{base}_{n}" for n in range(1, a.count + 1)]
    clash = [f for nm in names for f in (nm + ".scad", nm + ".stl")
             if os.path.exists(os.path.join(CARDS, f))]
    if clash:
        sys.exit(f"Refusing to overwrite: {', '.join(clash)} (try another --seed)")

    openscad = os.environ.get("OPENSCAD", OPENSCAD_DEFAULT)
    print(f"preset {a.preset!r}: card {w:g} x {h:g} x {p['divider_t']:g} mm, seed {seed:05d}")
    for n, nm in enumerate(names, 1):
        t0 = time.time()
        rng = random.Random(f"{seed}-{n}")
        holes = Packer(w, h, p["hole_edge"], p["hole_gap"], rng).pack(p["hole_min_d"] / 2, r_max)
        curl_rng = random.Random(f"{seed}-{n}-curl")   # separate stream: older cards still reproduce
        wheels = []
        for x, y, r in holes:
            k = spokes(r, p)
            wheels.append((x, y, r, k, rng.uniform(0, 360 / k) if k else 0,
                           curl_rng.choice((1, -1))))
        scad = os.path.join(CARDS, nm + ".scad")
        with open(scad, "w") as f:
            f.write(card_scad(p, a.preset, seed, n, w, h, wheels))
        msg = f"{nm}: {len(holes)} holes, {time.time() - t0:.1f} s"
        if not a.no_stl:
            r = subprocess.run([openscad, "-o", os.path.join(CARDS, nm + ".stl"),
                                "--export-format", "binstl", "--backend=manifold", scad],
                               capture_output=True, text=True)
            bad = [l for l in (r.stdout + r.stderr).splitlines() if "WARNING:" in l or "ERROR:" in l]
            if r.returncode or bad:
                print(msg, "- STL export FAILED", *bad, sep="\n  ")
                sys.exit(1)
            msg += " + stl"
        print(msg)


if __name__ == "__main__":
    main()
