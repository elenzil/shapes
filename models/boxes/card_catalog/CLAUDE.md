# Project: card catalog box (OpenSCAD, FDM)

Parametric rounded box with a slip-on lid, for FDM printing; currently used as
a card catalog for envelopes ("resistor cards"). Started 2026-12-04 from a
claude.ai chat. Fully parametric, editable via the OpenSCAD Customizer.

## Files
- `rounded_box.scad` - the model. Its defaults equal the "resistor cards" preset.
- `rounded_box.json` - Customizer presets: "resistor cards" (the real box,
  140 x 91 x 140 inside), "short full" (same footprint and full 20 mm joint,
  inside height cut to 24 - cheap full-size fit test) and "test print"
  (45 x 20 x 11 inside, for quick fit tests). Every preset lists every parameter; keep them complete when adding
  or renaming parameters (renames break preset keys - migrate them).
- `scratch/` (gitignored) - renders, test exports, and `scratch/verify/`:
  `export.sh <dir>` exports box/lid/inlay for both presets;
  `compare.py <dirA> <dirB>` reports identical / metrics / boolean
  symmetric-difference volume. Use it to prove refactors don't change output.
- STL/3MF exports are gitignored.
- `abandoned/rounded_box_fc.py` - FreeCAD (OCC) port, abandoned 2026-12-06 at
  the user's request; stale (predates the dots) and won't run as-is. Lesson
  learned: OCC booleans fail silently on near-tangent contact (ridge troughs,
  bump blends) - features had to be lifted ~0.01 mm off their faces.

## Command line
OpenSCAD: `~/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD` (2026 snapshot;
user also has it on PATH). Use `--backend=manifold` (fast). Example:
`OpenSCAD -o out.stl --export-format binstl --backend=manifold -p rounded_box.json -P "test print" -D 'part="box"' rounded_box.scad`
Always export user-facing STLs as binary (`--export-format binstl`); ASCII only
for scratch/verify (compare.py parses ASCII).
Export user-facing prints as three separate STLs - `<name>_box.stl`,
`<name>_lid.stl`, `<name>_inlay.stl` - never the combined "both" (the lid
gets ironing for the signature; the ridged box must not).
Top-level variables are evaluated in order: define before use.

## Design as built
- User sets INSIDE dimensions (inner_l, inner_w, inner_h). Outer = inner +
  2*wall (sides) and + 2*floor_t (height). `long_x` = which way is long; it
  drives ridge direction, which walls get bumps, and the bed layout.
- Outer solid = rbox2: hull of 8 torus-like corner rings. Vertical corners
  radius r (4); top/bottom edges r_edge (1.5) - small, to avoid bed-side
  overhang curl and let a brim attach at the edge (4 mm bed-side rounding
  curled/lifted). bevel = true (default since 2026-12-08) swaps
  the top/bottom rounds for 45-degree bevels of size r_edge (bbox(): hull of
  two rounded-rect slabs; the bevel is a cone at the corners) - no near-flat
  overhang at the bed, hides elephant's foot. Cavity = rbox2 with ri = max(r - wall, min_ri) everywhere.
- Shell split into box (top of tongue at body_h = H - lid_h) and lid.
- Joint (contents only touch the box): box's top overlap_h of wall thinned on
  the OUTSIDE -> tongue, tongue_t thick, inner face flush with the cavity. Lid
  wall thinned on the INSIDE -> skirt = wall - tongue_t - clearance (asserted
  >= min_skirt). All clearance comes from the skirt. Outside seam at
  seam_h = body_h - overlap_h; lid seats on the box's shoulder there.
  `cavity_outline(d)` gives the tongue face (d = tongue_t) and skirt face
  (d = tongue_t + clearance).
- Snap detent = dots (2026-12-06; were long rails): cosine domes on the
  tongue's outer face near the seam, matching dimples in the skirt (same dome
  lifted/grown by clearance). bump_w = size up the wall, bump_l = size along it
  (= bump_w -> round; longer -> oval/bar). Count scales with wall length:
  dot_positions() fits as many as possible bump_spacing apart inside
  bump_margin from each end (min 1, centered). Long walls only unless
  bump_short. Built with heightfield_solid(). Click stiffness ~ overlap =
  bump_h - clearance; rails tested at 0.5 (too stiff), 0.35 (chosen), 0.25.
  Dots: 2 mm dots at 0.35 printed on the test box (2026-12-07); then 4 mm at
  0.4 on the short full print - fit great but the click was nil. Now (2026-12-07):
  3 mm dots, bump_h 0.6 (skirt behind a dimple = 0.6 mm), bump_gap 4 (edge to
  edge; pitch = bump_l + bump_gap, replaced bump_spacing), bump_z 5, and
  bump_arc 7: dots rise along a raised-cosine arch, ends at bump_z, wall middle
  bump_arc higher. Intended: the middle dots start rubbing ~bump_arc earlier
  as the lid goes on - a bit of tactile feedback before the full click. Test print (inner_h 23, overlap_h 15)
  uses the same bump_z 5 / arc 7, so it tests the real arch.
  2026-12-09: test print at bump_h 1.0 on wall 2.8 (0.8 overlap) clicked but
  the lid was a hassle to remove; back to wall 2.4, bump_h 0.6 (0.4 overlap),
  dots 3.5 mm (gentler slopes). Small test walls are much stiffer than the
  140 mm walls, so judge release force on the short full, not the test print.
  Then bump_fade (2026-12-09): dots scale (height and diameter together, so
  slopes stay put) from bump_fade at the wall ends to 1 at the crest, on the
  same raised cosine as the arch - small dots at the stiff corners, big ones
  in the flexible middle. Middle 4 mm x 0.7 (0.5 overlap), ends x0.6
  (0.42 tall, ~0.2 overlap). Dot count forced odd so one sits on the crest
  (full: 13 per long wall; test print: 5, with bump_margin 5).
- Floor ridges: raised-cosine wave (ridge_h, ridge_pitch) running parallel to
  the short side, so envelope bottom edges sit in the troughs. With ridge_up
  > 0 they bend up the long walls: floor piece (linear_extrude), fillet piece
  (rotate_extrude angle=90 of the same profile around the floor fillet axis),
  wall piece (heightfield_solid, fading out over its top half); all clipped by
  ridge_clip() (cavity grown by e). ridge_up = 0 -> floor only (the default;
  climbing ridges were tried 2026-12-06 and the user preferred floor-only).
  2026-12-09: ridges turned off (ridges = false) in the defaults and all presets.
- Engraving (moved 2026-12-07 from the box bottom, where the textured plate
  forced big text; no going back): engrave_text cut engrave_depth into the
  lid's INSIDE ceiling, bottom-right corner looking into the lid, engrave_inset
  from the inside walls, size 5. Built in print coordinates (lid upside down,
  ceiling face at z = floor_t, an up-facing top surface - ironing helps), so
  no mirroring. `part="inlay"` exports the filler aligned with the lid-only
  part (lid_print at the origin); load lid + inlay together.
  F5 preview shows it in red.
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
- SVG line-art inlay (import() + same engrave/inlay path) - on hold.
- Previously offered: finger notches, dividers, label recess.
