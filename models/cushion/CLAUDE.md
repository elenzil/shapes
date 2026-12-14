# cushion — TPU cradle for a porcelain figurine

See README.md for general working rules (carried over from card_catalog).

## Goal
3D-printable storage container that cradles a small porcelain figurine
(hat, eyes, long body, holds a creature; a long thin tail runs across the
front, sticks out ~30 mm to the figure's right as a cantilever, and ends in a
curl on the other side). Focus now: the **bottom** cradle. Box merge TBD.

## User decisions (2026-12-13)
- Figurine lies **on its back** in the cradle.
- Cradle in **TPU** as a separate drop-in insert; box (later) in PLA.
  (PLA+TPU layered in one print rejected: the pocket surface spans many Z.)
- **Only the three photos** in `originals/` — no more photos or measurements.
- numpy is installed (system python3 3.9, numpy 2.0.2). No Pillow; use
  `scratch/tools/img.py` (stdlib BMP) + `sips` for conversions.

## Photos (iPhone 14 Pro, 132 mm-equiv tele, ~60 cm away)
- IMG_8266 front (lying on back), IMG_8267 side (lying on its side, front to
  image-right), IMG_8268 back (lying face down; ~mirror of front, unused).
- Tape-plane scale (fit to mm ticks, rms <1 px): 8266 24.87 px/mm,
  8267 26.55, 8268 26.35. Camera distance ≈ f_px/scale ≈ 620 / 580 / 590 mm,
  so figure surfaces (up to ~28 mm above table) are magnified up to ~4%.
- Height: front 2112 px (hat top 1408 → sole 3520), side 2294 px
  (1178 → 3472). Raw ≈ 84–86 mm; reconcile to a common height.
- Figure lies tilted ~7° on its back (rests on hat-brim back + bum).

## Silhouettes (data/)
- Front: texture/brightness auto-mask (`tools/seg.py`, `mask.py`, run from scratch/)
  + hand polygon fixes in `data/fixes.json` → `data/IMG_8266_mask.npy`
  (half-res).
- Side: auto-mask failed (white cord runs along the back). Hand rough trace
  `data/trace_IMG_8267_rough.json`, snapped to texture edges by
  `tools/snap.py` → `data/trace_IMG_8267.json` (full-res px). Verified
  visually. 1x hand readings were off up to ~1 mm; always snap or zoom 2x.
- Side-view features: brim back sticks out ~6 mm behind neck; curl seen
  edge-on as a block ~7 mm deep in front of the neck; creature snout is the
  front-most point (~27 mm from back).

## Pipeline (run `./export_all.sh` after ANY change to data/ or tools/)
1. `tools/model.py` (+ `data/model_params.json`) → `out/envelope.npz`:
   frame X across, Y up the figure (sole 0, hat top 85), Z depth from the
   back. Per row: X-extent from the front mask (`front_clamps` cut off
   curl/tail merges), Z-extent from the side trace (`side_front_override`
   drops curl/creature from the body's front edge between the neck and the hips).
   Rows smoothed (median 7 + mean 5). The cross-section is a superellipse,
   n = 3 for the body (boxier, so conservative at the back corners) and
   n = 2 for the brim. zlow = min Z per (X, Y). Curl and tail are flat
   bottoms at `z_bottom_mm`. Unexplained footprint cells get the deepest
   value within 3 mm.
2. `tools/cradle.py <preset> out/<preset>` (+ `data/cradle_presets.json`) →
   a standalone heightfield `cradle.scad` (generated, ~6 MB, not tracked;
   the tracked record is data/ + tools/), which is then exported to STL.
3. `tools/proxy.py` → `scratch/figure_proxy.stl`, a rough figure used only
   in previews.

## Cradle as built (preset "default")
- 64 × 95 × 18 mm TPU block, rounded corners r4, printed flat with the pocket
  up (heightfield, so no overhangs).
- Rim at Z 10 (body is ~15 deep). Lateral clearance 0.8 mm (min-filter).
  Floor clearance 0.5 mm. 1 mm 45° rim chamfer. Base ≥ 2 mm under the
  deepest point (the hat brim, Z −6).
- Back profile (zlow min): Y5 5.7 (heels lift), Y15 1.6, Y25 0.3,
  Y35 −0.2, Y45 0.5, Y55 1.2, Y65 0.8, Y75 −4.0, Y80 −5.5 (brim).
- Curl recess floor at Z 4.5, ~2 mm below the side-view estimate.
- Tail groove floor at Z 8.0 (est. tail bottom ~11): 2 mm deep, so the
  tail floats ~3 mm above it. This is deliberately conservative: a pad that is
  too high would lift the body off its seat.
- Two paraboloid finger scoops beside the legs (X ±14.5, Y 18) down to Z 1.5.

## Known uncertainties
- Overall scale ±1% (heights from the two photos disagree by ~1.5 mm, so
  H = 85 is used).
- Body cross-section roundness is assumed, not measured.
- Tail and curl depth come from an ambiguous side view; both are 2 mm
  conservative.
