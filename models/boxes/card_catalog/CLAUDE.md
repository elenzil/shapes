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
- Outer solid = hull of 8 spheres (radius r) -> all edges/corners rounded.
  Cavity = same construction, offset by wall/floor, radius ri = max(r - wall, 0.5).
- The rounded shell is split at body_h = H - lid_h into box + lid.
- Lid has a lip (lip_h deep, lip_t thick) whose inner face is flush with the
  cavity wall, so the inside is smooth when closed. The box's top wall has an
  inside rebate (lip_t + clearance wide, lip_h + clearance deep) the lip sits
  in; remaining rim = wall - lip_t - clearance, asserted >= min_rim (0.8).
  Lid seats on the box rim at body_h, not on the rebate floor.
- `part` = both | box | lid | assembled. Lid is flipped upside down for printing.
- Asserts guard against radius/height combos that break the geometry.

## Notes / possible next steps
- Bed-side rounded edges overhang slightly; fine for r <= ~4 mm. Option offered:
  switch bed-side edges to 45-degree chamfers.
- Offered: slider ranges in Customizer comments (e.g. `wall = 2; // [1:0.2:4]`),
  friction/snap bump on lid, finger notches, dividers, label recess.
