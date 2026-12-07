# Project: card catalog box (OpenSCAD, FDM)

Parametric rounded box with a slip-on lid, for FDM printing; currently used as
a card catalog for envelopes ("resistor cards"). Started 2026-12-04 from a
claude.ai chat. Fully parametric, editable via the OpenSCAD Customizer.

## Files
- `rounded_box.scad` - the model. Its defaults equal the "resistor cards" preset.
- `rounded_box.json` - Customizer presets: "resistor cards" (the real box,
  140 x 91 x 140 inside) and "test print" (45 x 20 x 11 inside, for quick fit
  tests). Every preset lists every parameter; keep them complete when adding
  or renaming parameters (renames break preset keys - migrate them).
- `scratch/` (gitignored) - renders, test exports, and `scratch/verify/`:
  `export.sh <dir>` exports box/lid/inlay for both presets;
  `compare.py <dirA> <dirB>` reports identical / metrics / boolean
  symmetric-difference volume. Use it to prove refactors don't change output.
- STL/3MF exports are gitignored.

## Command line
OpenSCAD: `~/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD` (2026 snapshot;
user also has it on PATH). Use `--backend=manifold` (fast). Example:
`OpenSCAD -o out.stl --backend=manifold -p rounded_box.json -P "test print" -D 'part="box"' rounded_box.scad`
Top-level variables are evaluated in order: define before use.

## Design as built
- User sets INSIDE dimensions (inner_l, inner_w, inner_h). Outer = inner +
  2*wall (sides) and + 2*floor_t (height). `long_x` = which way is long; it
  drives ridge direction, which walls get bumps, and the bed layout.
- Outer solid = rbox2: hull of 8 torus-like corner rings. Vertical corners
  radius r (4); top/bottom edges r_edge (1.5) - small, to avoid bed-side
  overhang curl and let a brim attach at the edge (4 mm bed-side rounding
  curled/lifted). Cavity = rbox2 with ri = max(r - wall, min_ri) everywhere.
- Shell split into box (top of tongue at body_h = H - lid_h) and lid.
- Joint (contents only touch the box): box's top overlap_h of wall thinned on
  the OUTSIDE -> tongue, tongue_t thick, inner face flush with the cavity. Lid
  wall thinned on the INSIDE -> skirt = wall - tongue_t - clearance (asserted
  >= min_skirt). All clearance comes from the skirt. Outside seam at
  seam_h = body_h - overlap_h; lid seats on the box's shoulder there.
  `cavity_outline(d)` gives the tongue face (d = tongue_t) and skirt face
  (d = tongue_t + clearance).
- Snap detent: cosine-hill bumps on the tongue's outer face near the seam,
  matching grooves in the skirt (same surface lifted/grown by clearance).
  Segments are bump_frac of the long walls (corners don't flex), ends taper
  over bump_taper_k * bump_w. Built with heightfield_solid() (polyhedron).
  Click stiffness ~ overlap = bump_h - clearance. 0.5 was too stiff;
  0.35 and 0.25 under test (2026-12-06).
- Floor ridges: raised-cosine wave (ridge_h, ridge_pitch) running parallel to
  the short side, so envelope bottom edges sit in the troughs.
- Engraving: engrave_text in a bottom corner, mirrored to read correctly when
  flipped. `part="inlay"` exports the matching filler (same coordinates) for
  a second filament; F5 preview shows it in red.
- `part` = both | box | lid | assembled | inlay (asserted). Lid prints upside
  down; in "both" it sits beside the box's long side.
- Quality: `smooth` ($fn) and `wave_steps` (points per cosine wave, ridges and
  bumps).

## User preferences
- Commit directly on main; stage only files in this folder (the repo has lots
  of unrelated uncommitted work).
- Customizer step sizes are set by a trailing `// 0.1` comment; descriptions
  go on the line above each parameter.

## Possible next steps
- Pick the bump height from the 0.35 / 0.25 test prints; set it in both presets.
- SVG line-art inlay (import() + same engrave/inlay path) - on hold.
- Previously offered: finger notches, dividers, label recess.
