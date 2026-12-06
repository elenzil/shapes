# Project: parametric rounded box with lid (OpenSCAD, FDM)

Context carried over from a claude.ai chat (2026-12-04).

## Goal
A fairly simple box with a slip-on lid for FDM 3D printing. Rounded corners
and edges everywhere, fully parametric, editable via the OpenSCAD Customizer.

## Current state
- `rounded_box.scad` is in this folder; it opens and works in OpenSCAD.
- User has the Customizer working (Window > Customizer).

## Design as built
- User sets INSIDE dimensions (inner_l, inner_w, inner_h; default 80x60x40 mm).
  Outer = inner + 2*wall (sides) and + 2*floor_t (height).
- Outer solid = hull of 8 torus-like corner rings (rbox2): vertical wall
  corners have radius r (4), top/bottom horizontal edges have r_edge (1.5) to
  cut bed-side overhang/curl and let a brim attach at the edge. (Was a hull of
  spheres with r everywhere; the 4 mm bed-side rounding curled/lifted.)
  Cavity = same construction, offset by wall/floor, radius ri = max(r - wall, 0.5).
- The rounded shell is split at body_h = H - lid_h into box + lid.
- Mating joint (swapped 2026-12-06 so contents only touch the box): the box's
  top lip_h of wall is thinned on the OUTSIDE, leaving a tongue lip_t thick,
  inner face flush with the cavity, top at body_h. The lid's wall is thinned on
  the INSIDE (rebate lip_t + clearance wide, from seam_h up to body_h +
  clearance), forming a skirt = wall - lip_t - clearance, asserted >= min_rim.
  Outside seam is at seam_h = body_h - lip_h; lid seats on the box shoulder
  there. Box piece height is still body_h (envelopes protrude above it).
- `part` = both | box | lid | assembled. Lid is flipped upside down for printing.
- Asserts guard against radius/height combos that break the geometry.

## Notes / possible next steps
- Bed-side rounded edges overhang slightly; fine for r <= ~4 mm. Option offered:
  switch bed-side edges to 45-degree chamfers.
- Offered: slider ranges in Customizer comments (e.g. `wall = 2; // [1:0.2:4]`),
  friction/snap bump on lid, finger notches, dividers, label recess.
