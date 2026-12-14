# cushion

New project (started 2026-12-13). Nothing designed yet.

These notes carry over what was learned on the card-catalog box
(`models/boxes/card_catalog/`, see its CLAUDE.md) that applies to any
OpenSCAD + Python + FDM project. None of it is box-specific.

## Working together

- **Talk before building.** For anything non-trivial, lay out the plan,
  open questions and trade-offs, then wait for a go-ahead. Say "wdyt" back
  when an idea has a catch.
- **Git:** commit directly on `main`. Stage only files in this folder,
  because the repo has lots of unrelated uncommitted work, so never use
  `git add -A` or `git commit -a`. Push only when asked.
- **Keep the folder root tidy.** Generated files go in `out/` (gitignored),
  with one subfolder per preset or variant. Throwaway renders and checks go in
  `scratch/` (gitignored). Track sources, and track the records needed to
  reproduce a generated part.
- **Never silently overwrite** generated records the user may want to keep.
  When replacing things, ask or name what is being deleted. The user deletes
  freely and sometimes undoes work, so check `git status` before assuming
  files are where they were.
- **Every output folder with STLs gets a `preview.png`.** It is a composite
  of all the parts, 2000 px on the short side, so a glance in Finder shows
  what is there.
- **Python:** pure stdlib. No numpy; the user prefers not to install it.
- Keep a project `CLAUDE.md` with the design as built, the history of what
  was tried and why it was rejected, and the user's decisions. It is what
  survives context resets.

## OpenSCAD

- **Binary:** `~/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD` (a 2026
  snapshot; also on PATH).
- **Always use `--backend=manifold`**, which is orders of magnitude faster
  than CGAL.
- **Export user-facing STLs as binary:** `--export-format binstl`. Use ASCII
  only for throwaway diffing.
- **Export example:**
  `OpenSCAD -o out.stl --export-format binstl --backend=manifold -p presets.json -P "name" -D 'part="lid"' model.scad`
- **Check for problems:** the exit code is 0 even with warnings. Grep the log
  for `WARNING:` or `ERROR:` and treat any hit as a failure.
- **Customizer presets (`-p file.json -P name`):**
  - Presets apply only to the file being run. A scratch .scad that
    `include`s the model silently gets the defaults instead, so pass values
    with `-D` there.
  - Make the JSON the single list of presets and have scripts read it.
  - Every preset should list every parameter. Renaming a parameter silently
    breaks preset keys, so migrate them.
  - Keep the .scad defaults equal to the main preset.
- **Customizer conventions:**
  - Put the description comment on the line above each parameter and the
    step size as a trailing comment (`foo = 1.5; // 0.1`).
  - Group parameters with `/* [Section] */`.
  - Hide derived values with `/* [Hidden] */`.
- **Top-level variables evaluate in order:** define before use, or the value
  is silently `undef`.
- **Use `assert()`s for geometric constraints**, so bad parameter combinations
  fail loudly instead of printing wrong. For example: a wall too thin behind a
  groove, or a part that collides with another.
- **Use `echo()` for print instructions.** For example, the pause height for
  an insert. Have the export script print the ECHO lines.
- **A `part` parameter selects what to render:** `part = "a" | "b" | "assembled" | ...`,
  checked with an assert. Export separate STLs per part rather than one
  combined plate, so the slicer can give each object its own settings.
- **Useful tricks:**
  - **Fillets on 2D shapes:** `offset(r=f) offset(delta=-f)` rounds inside
    corners and `offset(r=-f) offset(delta=f)` rounds outside corners. Cut
    small features *after* the offsets, or the offsets erase them.
  - **Bevelled solids:** `hull()` of two slightly different slabs.
  - **Small smooth bumps or textures:** build a heightfield as a `polyhedron`
    (a grid of z values over a footprint), so you can shape them with any
    function, such as cosine domes.
  - **Overcut by a small epsilon** (`e = 0.01`) on through-cuts to avoid
    coincident faces.
  - **Tessellation:** `$fn` (expose it as a `smooth` parameter) and the
    resolution of your own polyhedra. Don't crank it up globally; it is slow.
- **Rendering PNGs:**
  - **Options:** `-o x.png --render --imgsize=W,H --colorscheme=Tomorrow --projection=o|p`.
  - **Camera:** `--camera=tx,ty,tz,rx,ry,rz,dist` (gimbal) or
    `--viewall --autocenter`. viewall leaves wide margins. For a tight ortho
    top view, aim it yourself: the visible height is `2*d*tan(11.25°)`
    (fov 22.5°).
  - **Previews:** use `color()` per part and `import()` existing STLs into a
    temp .scad to lay out a composite.
  - **Cross-sections:** a section render (`intersection` with a half-space
    cube) is the fastest way to check internal geometry.
- **FreeCAD/OCC was tried and abandoned:** its booleans fail silently on
  near-tangent contact. Stay in OpenSCAD.

## Python + OpenSCAD

- **Generator split:** let Python do the hard decisions (packing,
  optimisation, randomness) and write a **standalone .scad** per generated
  part: data rows plus a small drawing module. The .scad file is the durable,
  tracked record; the STL is regenerated. A generated part never changes when
  the main model changes.
- **Reproducibility:**
  - Write every parameter that determined the part into a
    `// params: {json}` header line.
  - Seed per run (5 digits from `time_ns` unless `--seed`) and per item with
    `random.Random(f"{seed}-{n}")`.
  - Give each new random choice its **own stream** (`f"{seed}-{n}-style"`),
    so old seeds still reproduce after features are added.
- **Naming:** encode the key dimensions with `p` for the decimal point, for
  example `card_88mm_135mm_1mm_01234_2`.
- **Geometry in pure Python:** grids of clearance distances, bisection for
  "largest that fits", support functions and SAT for convex polygons, and
  O(1) regular-polygon distance by folding into one edge sector. Verify any
  clever packer with an independent, dumb checker (sample outlines, measure
  gaps).
- **Comparing outputs:** never trust a shell glob's order when comparing
  outputs. Compare per item or order-independently. This produced two false
  "not reproducible" alarms.
- **Read STL bounding boxes yourself:** binary is an 84-byte header, then 50
  bytes per triangle. Detect it by `len == 84 + 50*n`; otherwise it's ASCII.

## Scripts and discipline

- **One export script** (`export_all.sh`) that:
  - reads the preset list from the JSON
  - writes `out/<preset_slug>/<part>.stl`
  - fails on WARNING/ERROR
  - prints the model's ECHO instructions
  - makes the preview
  - flags stray files it didn't make

  **Run it after ANY model or preset change.** On the box, the STLs once sat
  stale through four model changes because only one preset was re-exported.
  The user caught it.
- **Refactors: prove "no change".** Snapshot the exports before, re-export
  after, and compare: a canonical triangle hash, then metrics (volume,
  bounding box), then the boolean symmetric-difference volume. Keep the kit in
  `scratch/verify/`.
- **zsh quirks:** unquoted `$vars` don't word-split, and a glob with no matches
  aborts the command (use `setopt nullglob`, or bash with
  `shopt -s nullglob` in scripts).

## FDM lessons (Bambu printer, 0.4 nozzle)

- **Bed edges:**
  - Small 45° bevels beat rounds on bed-side edges. Rounds leave a near-flat
    overhang at the bed.
  - Bevels also hide elephant's foot.
  - Big rounds (4 mm) curled.
- **Minimum hole:** about 1.5 mm. Smaller holes don't print cleanly.
- **Thin parts:** 0.8 mm plates felt thin, so use 1.0 mm.
- **Show-through:** features on one side of a thin wall show through on the
  other face. Bumps and dimples showed through 1.0–1.7 mm walls. Prefer
  through-holes over shallow dimples when that's an option.
- **Snap fits:** long, thin walls flex a lot more than short test pieces.
  Judge the feel on a full-size print, or a full-footprint but short one,
  which is cheap. Small test prints are much stiffer.
- **Text:** engrave on an up-facing top surface in print orientation, so
  ironing helps. Separate inlay STLs allow multi-colour.
- **Slicer (Bambu Studio):**
  - Separate objects get separate settings, such as ironing only on the
    object that needs it (per-object mode in the process panel).
  - "Print by object" adds a switch between objects.
- **Inserts sealed in with a print pause:** make the pocket height a whole
  number of layers and report the pause Z.
- **Material:** watch filament use on big prints. A large print ran out of
  filament once.
