# Project: card catalog box (OpenSCAD, FDM)

Parametric rounded box with a slip-on lid, for FDM printing; currently used as
a card catalog for envelopes ("full"). Started 2026-12-04 from a
claude.ai chat. Fully parametric, editable via the OpenSCAD Customizer.

## Files
- `rounded_box.scad` - the model. Its defaults equal the "full" preset (renamed from "resistor cards" 2026-12-13).
- `rounded_box.json` - Customizer presets: "full" (the real box,
  200 x 91 x 150 inside since 2026-12-28 - more resistors; was 140 x 91 x 140), "short full" (same footprint and full 20 mm joint,
  inside height cut to 24 - cheap full-size fit test) and "small test"
  (45 x 20 x 23 inside, for quick fit tests), "small test holes" and
  "stack test" (50 x 50 x 50 inside, stacking on). This JSON is the single list of
  presets - export_all.sh reads it. Every preset lists every parameter; keep
  them complete when adding or renaming parameters (renames break preset
  keys - migrate them).
- `export_all.sh [--all] [--out DIR] [--format F] [PRESET ...]` - exports
  box/lid/inlay/assembled (binary STL) to `out/<preset>/{box,lid,inlay,assembled}.stl`; default
  preset: full only (user: "for now just focus on Full"); --all for every
  preset in the JSON. Fails loudly on WARNING/ERROR; flags strays. Divider
  stands are NOT exported (user, 2026-12-13: think them through first).
- `make_dividers.py [--preset P] [--count N] [--seed S] [--no-stl] [--shape S] [--out DIR]` - divider
  cards with randomly packed round holes, written to `cards/` as standalone
  .scad (tracked in git: the record of each card) + .stl (ignored). Names:
  `card_<w>_<h>_<t>_<seed>_<n>`, numbers as mm with 'p' for the decimal point
  (`card_88mm_135mm_0p8mm_01234_2`). Pure Python (no numpy - user prefers
  not to install it). Never overwrites.
- `make_preview.py DIR ...` - renders DIR/preview.png: every STL in DIR laid
  out in a row (top view if all flat, else angled). With --assembled H (export_all.sh
  passes H = inner_h + 2*floor_t from the preset) it adds the box closed:
  lid.stl flipped back onto box.stl (user request, 2026-12-29). export_all.sh also
  writes out/<preset>/assembled.stl (part="assembled", the box closed; for
  viewing, not printing); the preview skips it and draws its own two-colour
  closed view. export_all.sh and
  make_dividers.py call it, so each out/ folder has a preview (user request).
- `make_obj.py H DIR` - writes DIR/assembled.obj + assembled.mtl: the closed
  box (box, lid + inlay flipped back on) as Wavefront OBJ, one `o` /
  `usemtl` per part, Y-up mm ((x, y, z) -> (x, z, -y)). Flat: shared
  vertices, a normal per face (f v//vn), `s off`. export_all.sh runs it.
  OBJ chosen (2026-12-29) as the one format Quick Look, MeshLab and Cheetah3D
  all read (DAE was the other; user knows OBJ well - worked at Wavefront).
  History: USDZ first (Apple viewers smooth uniform / faceVarying normals),
  then GLB (Quick Look can't read it) - both dropped.
- `make_jas.py H DIR` - writes DIR/assembled.jas for Cheetah3D, flat shaded
  (Cheetah smooths on import in every other format). .jas = Apple binary
  plist; `cheetah_template.jas` (tracked) is the user's own Cheetah 8.1.3
  save of the assembled box with the meshes emptied (camera, materials,
  tags kept); the script fills Box / Lid / Inlay - layout in its docstring
  (our polygons came out byte-identical to Cheetah's). normalType 2 +
  normalAngle 1 = "constraint" mode at the angle Cheetah saved. Lid / inlay
  flip baked into the vertices; coordinates as in the model (Z up).
- `scratch/` (gitignored) - throwaway renders and checks; currently absent.
- All exports go to `out/` (gitignored; user wants the folder root tidy),
  one folder per preset: `out/full/box.stl` ..., card STLs in
  `out/full/cards/` (make_dividers.py uses out/<preset>/cards/). Card .scad
  records stay in `cards/` (tracked). The user deleted `scratch/` on
  2026-12-13, so the old verify tooling (export.sh / compare.py) is gone;
  recreate it in scratch if a refactor needs proving again.
- `abandoned/rounded_box_fc.py` - FreeCAD (OCC) port, abandoned 2026-12-06 at
  the user's request; stale (predates the dots) and won't run as-is. Lesson
  learned: OCC booleans fail silently on near-tangent contact (ridge troughs,
  bump blends) - features had to be lifted ~0.01 mm off their faces.

## Command line
OpenSCAD: `~/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD` (2026 snapshot;
user also has it on PATH). Use `--backend=manifold` (fast). Example:
`OpenSCAD -o out.stl --export-format binstl --backend=manifold -p rounded_box.json -P "small test" -D 'part="box"' rounded_box.scad`
Always export user-facing STLs as binary (`--export-format binstl`); ASCII only
for throwaway comparisons.
Export user-facing prints as three separate STLs - `box.stl`, `lid.stl`,
`inlay.stl` in `out/<preset>/` - never the combined "both" (the lid
gets ironing for the signature; the box doesn't need it).
**After ANY change to rounded_box.scad or rounded_box.json, run
`./export_all.sh`** - every preset, not just the one about to be printed.
(2026-12-11: the full-size STLs sat stale through four model changes because
only the preset being printed was re-exported, and the others were only
build-checked into scratch - which looked like an export but wasn't.)
Top-level variables are evaluated in order: define before use.
-P presets only apply to the file being run: a scratch .scad that
`include`s rounded_box.scad silently gets the defaults. Pass the preset's
values with -D instead.

## Design as built
- Inputs are INSIDE dimensions (inner_l, inner_w, inner_h) plus lip_t,
  clearance, floor_t, r_in (inside corner/edge radius) and r_edge (bevel).
  Derived: wall = 2*lip_t + clearance, outer corner r = r_in + wall,
  outer = inner + 2*wall (sides) and + 2*floor_t (height). `long_x` = which
  way is long; it picks the walls that get dots and the bed layout.
- Terms: LIP = the box's thinned upper wall (inside flush with the cavity);
  SKIRT = the lid's thinned lower wall that slides over it. Both are lip_t
  thick - equal by construction, for looks (user requirement, 2026-12-11).
- Outer solid = bevel_box(): hull of two rounded-rect slabs, giving 45-degree
  bevels of size r_edge on the top/bottom (bed-side) edges - no near-flat
  overhang at the bed, hides elephant's foot. (History: 4 mm rounds curled;
  1.5 mm rounds were better; bevels since 2026-12-08; round option deleted.)
  Cavity = round_box(): hull of 8 spheres, radius r_in.
- Shell split into box (top of lip at body_h = H - lid_h) and lid. Box's top
  overlap_h of wall is cut back on the OUTSIDE to the lip; lid wall cut back
  on the INSIDE to the skirt. Outside seam at seam_h = body_h - overlap_h,
  where the lid seats on the box's shoulder. `cavity_outline(d)` gives the
  lip face (d = lip_t) and skirt face (d = lip_t + clearance).
- Snap dots: cosine domes on the lip's outer face (long walls only), matching
  dimples in the skirt (same dome lifted/grown by clearance). bump_d =
  diameter, bump_h = height; click ~ overlap = bump_h - clearance. Odd count
  (one on the crest), pitch bump_d + bump_gap, inside bump_margin from each
  end. Arch: centers rise along a raised cosine from bump_z (ends, above the
  seam) to bump_z + bump_arc (crest) - intended: the crest dots start rubbing
  early, tactile feedback before the click. Fade: dots scale (height and
  diameter together, slopes unchanged) from bump_fade at the ends to 1 at the
  crest - small dots at the stiff corners, big ones in the flexible middle.
  Built with heightfield_solid(); dot_steps points across each way.
- Detent history (overlap = bump_h - clearance): rails 0.3 too stiff, 0.15
  chosen; dots 2 mm @0.15 and 4 mm @0.2 did ~nothing; 3.5 mm @0.8 on a 1.6
  skirt (test print) was a hassle to remove; now 4 mm x 0.7 crest (0.5) fading
  to x0.6 at the ends (~0.2). Test-print walls (45 mm) are much stiffer than
  140 mm walls - judge release force on the short full. 2026-12-11: dots and
  dimples showed through a 1.0 lip and a 0.5 skirt-behind-dimple (also judged
  insufficient at 1.6 skirt), so lip = skirt = 1.7 (wall 3.6), 1.0 behind the
  crest dimple; min_skirt_groove (0.8) guards it. Stiffer walls -> firmer
  click; if it's a hassle, lower bump_h.
  2026-12-12 full box print: detents weak AND dimples still showed through
  the 1.7 skirt (1.0 behind the crest dimple). Taller dots would make that
  worse, so: bump_holes = true cuts round holes through the skirt instead
  of dimples (dot_hole(): dot base diameter + 2*clearance), so the whole dot
  drops in - nothing to show through, crisper click, dots may be up to
  clearance + lip_t - 0.2 tall. Tested via presets "small test holes 0.8/1.0/1.2"
  (test print + holes, crest bump_h 0.8/1.0/1.2); main presets keep dimples
  (bump_holes false) until a winner is picked. Delete the losing presets.
  2026-12-28: full-size round-dimple detents "don't engage at all", and the
  round test holes didn't print cleanly (top of a round hole in a vertical
  wall sags). bump_shape = "diamond": dots are cosine domes with square
  contours turned 45 degrees (bump_d = the vertical diagonal), holes /
  dimples match, so every edge is 45 degrees - self-supporting. The hole
  test presets now use diamond, bump_d 5, bump_fade 0.8; main presets keep
  round dimples until a winner. bump_aspect (2, user's pick) makes diamonds
  tall: width dot_w = bump_d / bump_aspect (2.5), steeper hole sides; dot
  pitch uses dot_w (5 dots per wall on the 45 mm test box). diamond_frame()
  stretches a unit diamond and grows it perpendicular to its sides by g.
  Bug found from the user's first diamond slicer screenshot: the hole cube
  had side 1 (diagonal sqrt 2), so holes were 41% too big and the crest hole
  ran past the top of the lip. Fixed; asserts now use dot_reach() (the grown
  extent) and keep min_bump_seam below the lip top too; test presets
  bump_arc 6 to fit.
  Holes are tapered (user asked "shouldn't they taper?"): dot_hole() = the
  dimple (dot(clearance)) plus a straight opening to the outside at half the
  dimple's size, so the skirt bears on the dot's slope, not a sharp edge.
  The outside edge gets a 45 degree bevel, bump_chamfer (0.5), so fingers
  don't catch (user request); hull of two hole_plate()s.
  2026-12-28 WINNER: the 1.0 test ("use the detents from the middle test").
  full / short full / .scad defaults now: bump_holes, diamond, bump_d 5,
  aspect 2, bump_h 1.0, fade 0.8, chamfer 0.5 (bump_arc 7, margin 15 kept).
  "small test holes 0.8/1.2" deleted; "small test holes 1.0" kept. Full
  gets 27 dots per long wall (54 total) - judge release force on short full.
  Then full went to bump_h 0.8. (An ellipse / all-walls detour on 2026-12-28
  was reverted at the user's request.)
  2026-12-29 (user): centre dot 10 mm tall (bump_d 10, 5 wide), fading to
  1.5 mm wide at the margins (bump_fade 0.3 = bump_min_w / dot_w; dots under
  bump_min_w are dropped), constant edge-to-edge gap: dot_positions() now
  walks out from the crest, each dot bump_gap past the last (dot_next()
  solves for the next centre). bump_h 1.5 keeps the slope of the old 0.8 on
  5 mm (dots may be <= clearance + lip_t - 0.2 = 1.7 with holes). bump_z 6
  so the full-size centre-height assert passes; bump_arc 7 kept (fits).
  25 dots per long wall.
  Then (user: "still too small"): bump_d 15 (7.5 wide) - about the most the
  20 mm joint takes: bump_z 5, bump_arc 5 (crest dot spans 2.1 .. 17.9 above
  the seam), bump_fade 0.2 (ends still 1.5 wide). bump_h stays 1.5 (limit
  1.7), so slopes are gentler (pi*1.5/15). 21 dots per long wall. Bigger
  needs a taller overlap_h. "small test holes" got overlap_h 20 (same joint
  as full) and inner_h 36 to fit.
  Then the user switched full / short full / defaults to bump_h 0.8 (the
  smallest test dot, same diamond / taper / bevel) - presumably gentler with
  54 dots.
- Lid window (2026-12-13; designed, not yet printed - user has no pane yet):
  window = false by default (all presets); turn on to use. A clear pane
  sealed into the lid top with a print pause (user chose this over a
  removable frame / slide-in / clear filament). Lid print coordinates
  (upside down): window_skin (1) on the bed with the see-through opening
  (pane minus window_overlap = 4 mm all round, corners window_round), a
  pocket of pane + window_clear (0.3)/side, layer-aligned height
  (window_pane_t + 0.1 rounded up to layer_h), then window_skin over it.
  The WHOLE lid top thickens to lid_top_t = that stack (lid_top_fill(): the
  cavity filled up to there) so the inside is flush - the user preferred
  that to a raised frame ring around the pane. Engraving/inlay sit at
  lid_top_t. Asserts keep it clear of the lip, the cards' tops and the
  signature. Pane size is the input (default 110 x 60 x 2). The model
  echoes "WINDOW: ... pause ... Z = 3.2 mm"; export_all.sh prints it with
  the lid. When the pane arrives: measure its thickness, set window_pane_t.
- Foot (2026-12-29, user idea): the bottom foot_h (10; user picked 10 over
  20) of the box has the lip's outline, so the upturned lid slips onto it
  (somewhere to put the lid while using the box). No dots. The shoulder above
  it is a 45 degree slope (a flat step would be an overhang on the upright
  box print); the lid's rim rests on that slope at foot_h + clearance, which
  centres it. Bed edge bevelled by r_edge. Built as box_body() intersected
  with foot_envelope(). Asserts: foot clear of the seam, and no taller than
  the skirt. foot_h 0 = off (small test presets). "short full" inner_h went
  24 -> 34 to make room for the foot below its seam.
  "small test holes 1.0" became "small test holes" (2026-12-29): full's new
  detents + foot_h 10, inner_h 32 (seam 16, room for the foot), bump_arc 2.5
  (the 10 mm dot must fit the 15 mm joint); 5 dots per long wall.
- Sloped top shoulder (2026-12-29, user: "symmetric" with the foot): at the
  seam the box steps in by a flat ledge shoulder_land (0.8) then a 45 degree
  slope (shoulder_h = lip_t + clearance - land = 1.1) up to the lip; the
  lid's rim has a matching inner bevel (shoulder(clearance) cut), so it keeps
  a 0.6 flat land on the ledge instead of a knife edge. Upturned on the foot,
  the lid's bevel rests on the foot's slope (rim at foot_h + shoulder_h +
  clearance). shoulder() builds both; dots must clear shoulder_h +
  min_bump_seam (assert checks every dot at its real size).
- Stacking (2026-12-29, stack = false by default; test preset "stack
  test" = small test holes + stack, 50 x 50 x 50 inside - user wanted a
  bigger footprint to test stacking; then "can the lid portion be
  significantly shorter?" -> overlap_h 12, lid_h 4 (lid 16 tall, was 25),
  so its detents shrank to bump_d 8, bump_z 3.5, bump_arc 3 - not the
  full box's detents). Both mating faces print on the bed
  (lid top down, box bottom down), so one of them must bridge; put that on
  the hidden box bottom. Lid top: V grooves only (45 degree sides narrowing
  upward in print - no support, tiny bridged floor) - a ring near the edge
  plus stripes along the long side. Box bottom: matching ridges, stack_h
  (1.2) tall, flat tips stack_tip (1.2) on the bed; the floor bridges the
  cells between (~4.6 mm), cut up into the floor (floor_t 2 -> 0.8 under
  cells; inside unchanged, H unchanged). Ring tip's outer edge = the box's
  bed outline, so the ring's outer side IS the foot's bottom bevel (needs
  foot_h > 0, stack_h <= r_edge). Stripes: evenly spaced, ~stack_pitch
  (8; 10 then 6 tried - see the print notes below; bridge = pitch - tip -
  2*stack_h); the ring gives the centring in both axes, stripes just hold up the
  floor. Grooves = ridges grown stack_clear*sqrt(2) sideways (stack_clear square
  to the slopes), stack_gap (0.5) shallower, so the box stands on its ridge
  tips (smooth, bed-printed) and its bridged cells never touch the lid.
  Checked: stacked, tips meet groove floors with zero overlap volume.
  Why not a waffle / pegs: any raised feature on a bed face leaves the rest
  of that face in mid-air; only full 45 degree zigzag (knurl) texture on
  BOTH faces avoids bridging entirely - kept as the fallback idea if the
  user wants no bridging, at the cost of a fully textured lid top.
  User worried the lid top will look bad - judge from the test print.
  First stack test print (2026-12-30, pitch 6, h 1, gap 0.3, clearance
  0.2): fits, but seats only ~0.25 of 0.7 (brim printed inside the lid
  grooves, came out fairly clean). Likely elephant's foot (ridge tips and
  groove mouths are both first layer; on 45 degree sides width error = lift)
  and/or sagging bridges touching the lands. User: 6 ridges (pitch 10,
  counting both ring sides) bridged too wide, 9 (pitch 6) too narrow. Now:
  stack_clear 0.4 (own parameter, was the joint's clearance 0.2), stack_gap
  0.5, stack_h 1.2 (groove still 0.7 deep, floor 0.8 under cells), pitch 8
  -> 7 ridges on the 50 box, bridges ~4.6. Suggest outer-brim-only.
  Then (user: deeper engagement, pitch a bit narrower than 8): stack_h 1.4,
  gap 0.5 -> groove 0.9 deep; needs floor_t 2.2 (floor_t - stack_h >= 0.8),
  set in "stack test" only. Depth is capped by the land between the ring
  groove and the lid's top bevel: that assert's margin went 0.5 -> 0.4
  (land ~0.43 now). Pitch 7 -> 8 ridges on the 50 box, bridges ~3.
  Print the lid with no brim (brim fills the grooves); brim ears on the box.
- Engraving: engrave_text cut engrave_depth into the lid's INSIDE ceiling,
  bottom-right corner looking into the lid, engrave_inset from the inside
  walls, size 5 (moved off the box bottom 2026-12-07 - the textured plate
  forced big text; no going back). Built in print coordinates (lid upside
  down, ceiling face at z = floor_t, an up-facing top surface - ironing
  helps), so no mirroring. `part="inlay"` is aligned with the lid part; load
  lid + inlay together. F5 preview shows it in red.
  engrave_bevel (2026-12-30, user: for leaving the inlay out): 45 degree
  chamfer round the letters' top edge: minkowski of the text outline with
  an upside-down cone ($fn 16), so the slope is a true plane (0.1 mm offset
  steps were tried first - user disliked the stair-steps). engrave_solid()
  is shared by engraving and inlay so the inlay still fits.
  Prints fine (the recess widens upward in the upside-down lid). Rendered
  0 / 0.3 / 0.45 at size 5 bold: 0.3 clean, 0.45 starts merging X/E.
  Default 0 (off); "stack test" has 0.3 (user asked to print it).
- Divider cards: (inner_w - divider_gap_w) x (inner_h - divider_gap_h) x
  divider_t (88 x 135 x 1.0 for resistor cards - 0.8 felt thin; taller than the box piece on
  purpose - they stand up under the lid like catalog tabs), corners r_in so
  the bottom ones sit in the floor fillet; print flat. Holes, by
  make_dividers.py: greedily the largest hole that fits anywhere, capped at
  hole_max_frac * min(card w, h) - now 1 (= no cap: the first hole is the
  full card width minus margins; 0.4 and 0.6 were tried 2026-12-12) (was: one huge first hole of
  min(card) - 2*hole_edge; user wanted it smaller, 2026-12-12); capped holes
  go at a random spot among all that fit (hole_edge 4 from the
  card edges, hole_gap 1.5 between holes), random among near-ties (grid search
  at 0.25 mm + hill-climb refine), until nothing >= hole_min_d (1.5; was 3 - smaller holes don't print
  cleanly with a 0.4 nozzle) fits.
  Wheels (2026-12-12): each hole gets n spokes (spoke_w 1.5; 1 and 2 also tried) from the rim to an
  inner ring; n = largest prime with arc between spoke edges at the rim >=
  spoke_gap (10; 3 tried first): n <= 2*pi*r / (spoke_gap + spoke_w). The inner ring (spoke_w
  thick, user wants it no thicker than the spokes) has outer radius
  (f + spoke_w/2) / sin(180/n) - f: where the gap between spokes just fits
  the fillet circle, so the openings end in round tips touching the ring
  (f = 0 -> where spoke edges meet). Ring
  solid if its hole would be < 1 mm (small wheels: 2-5 spokes, solid hub).
  Spoke swell (2026-12-12, chosen from renders): one smooth cosine swell,
  sin^2(180 * t^k), cresting at spoke_bulge_at (0.65, toward the rim), height
  spoke_bulge (0.08) mm per mm of spoke length beyond spoke_bulge_from (8 mm),
  capped at half the opening - big wheels get petal-like spokes (~+1.6 mm),
  5-spoke and smaller stay straight. (Tried: swell as a fixed mm - crowded
  small wheels; as a fraction of the opening - user wanted small wheels
  plain.) spoke_wiggle / spoke_waves curve spokes (swept 0.5, S 2, wavy 5);
  default 0 = straight - user found only a gentle sweep OK, chose straight.
  Each wheel's curl direction comes from Random(f"{seed}-{n}-curl"), a
  separate stream, so older seeds still reproduce.
  Polygon holes (2026-12-13, hole_shape = "polygon" - now the default):
  holes with >= 3 spokes are regular n-gons, one side per spoke (n = largest
  prime with side - spoke_w >= spoke_gap); 2-spoke and plain holes stay
  circles. Each polygon wheel randomly sends its spokes to edge midpoints or
  corners (Random(f"{seed}-{n}-style")). The inner ring is always a circle
  (user's call; an n-gon ring's corners poked into midpoint-triangle openings
  and made heart-shaped dips). The hub hole is cut after the fillet offsets
  (they used to erase hub holes narrower than 2*fillet - 5-gons came out
  solid); the smallest hub hole = hole_min_d.
  PolyPacker sizes every hole against the ACTUAL shapes (user requirement),
  not bounding circles: the clearance grid stores true distance to the
  shapes (O(1) regular-polygon distance by folding into one edge sector);
  per hole it tries the 24 best spread-out spots x 12 rotations x every
  spoke count consistent with the size (n must equal poly_spokes(R)), grows
  each by bisection against an exact fits() test (support functions vs the
  card edges; circle/polygon distance; SAT + vertex distance for polygon
  pairs), keeps the biggest (random among ties) and polishes its centre.
  ~4-5 s per card. Verified with an independent outline-sampling checker.
  make_dividers.py --shape circle|polygon overrides the preset; --out DIR
  writes elsewhere (previews). Circle mode is untouched: old seeds reproduce.
  Random spoke angle. Fillets (spoke_fillet 1.5, capped at d/12 per hole) where
  spokes meet rim and ring: offset(r=f) offset(delta=-f) on the openings.
  Python picks n and angle; the card .scad draws the wheel (module wheel()).
  Each card's header has a `// params: {json}` line with every value that
  determined it (plus GRID/TIE), so a rerun can be checked. Packing is deterministic
  per (params, seed, n). (2026-12-12: two "same seed gave different holes"
  alarms were false - my check concatenated cards via a shell glob whose
  order varied; compare per card, or order-independently. Replaced cards are
  simply deleted; the user doesn't want them kept.)
  Seed: 5 digits per run from time_ns unless --seed; card n uses
  Random(f"{seed}-{n}"). Card files are standalone on purpose (user said
  "whatever you think"): a card never changes when the box model does.
  part="divider" in rounded_box.scad is only a blank card for previewing.
- Divider stands (2026-12-12, built while the user was out; not yet printed
  or chosen): part="stand", stand_style = rail | window | clips. Hold a card
  upright, square to the long walls, anywhere along the box. No floor/wall
  features to grab, so each wall end is a bowed leaf spring (spring_t,
  relief spring_gap) standing stand_preload proud of the wall: it snaps in
  between the walls. Bottom outer edges bevelled clear of the floor fillet
  (r_in + 0.4), top outer edges bevelled as a push-in lead-in. Slot =
  divider_t + slot_clear with a top lead-in; slot bottom at card_lift (2) -
  asserted < divider_gap_h - 0.5 or the card's top hits the lid. Print as
  modelled (slot up). Styles / trade-offs:
  rail   - low (card_lift + rail_slot = 7), plain, rounded top: most rigid
           and square, cheapest full-width option, least visible.
  window - taller slot walls (13) hold the card steadier, pierced by a row of
           wheel_2d() windows (same prime-spoke + fillet rule as the cards;
           at 8 mm they get 2 spokes, like the cards' small holes). More
           plastic, more visible.
  clips  - a mirrored pair of quarter-wheels (clip_r 16, capped to fit narrow
           boxes), hub at the floor just inside the spring: least plastic and
           floor space, cute, but squareness comes from the card bridging
           them, and it's two parts per card.
  Considered and dropped: a free-standing foot (no wall contact can't keep
  the card square); interference-fit bars without springs (too fussy about
  print tolerance over 91 mm).
- `part` = both | box | lid | assembled | inlay | divider | stand (asserted). Lid prints upside
  down; in "both" it sits beside the box's long side.
- Quality: `smooth` ($fn) and `dot_steps`.
- Deleted 2026-12-11 (in git history if wanted): floor ridges (incl. climbing
  ridges), round bed-side edges, dots on the short walls, oval dots (bump_l).

## User preferences
- Commit directly on main; stage only files in this folder (the repo has lots
  of unrelated uncommitted work).
- Customizer step sizes are set by a trailing `// 0.1` comment; descriptions
  go on the line above each parameter.

## Possible next steps
- Divider stands: user to pick among rail / window / clips (see above) and
  test-print; then tune stand_preload / slot_clear from the print.
- SVG line-art inlay (import() + same engrave/inlay path) - on hold.
- Previously offered: finger notches, dividers, label recess.
