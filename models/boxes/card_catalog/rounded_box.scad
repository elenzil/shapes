// Parametric rounded box with slip-on lid, for FDM printing
// Open in OpenSCAD, change values in the Customizer (Window > Customizer),
// press F6 to render, then File > Export > STL.
//
// Joint: the top of the box wall is thinned on the outside into a LIP; the
// lid wall is thinned on the inside into a SKIRT that slides down over it.
// Snap dots on the lip click into dimples in the skirt (or, with bump_holes,
// into holes through it).

/* [Inside size (mm) - usable space with lid on] */
inner_l = 200;    // 0.1
inner_w = 91;     // 0.1
inner_h = 150;    // 0.1

/* [Walls - side wall = lip + clearance + skirt = 2*lip_t + clearance] */
// thickness of the box's lip and the lid's skirt (equal, so the joint looks even)
lip_t     = 1.7;  // 0.05
// gap at each wall between lip and lid skirt; raise if too tight
clearance = 0.2;  // 0.05
// floor thickness (also lid top thickness)
floor_t   = 2;    // 0.1
// radius of the inside corners and edges (outer corners = this + wall)
r_in      = 1.5;  // 0.1
// size of the 45-degree bevel on the top/bottom edges (bed side when printing):
// no near-flat overhang at the bed, and it hides elephant's foot
r_edge    = 1.5;  // 0.1
// the box's shoulder under the lid is a 45 degree slope up to the lip (like
// the foot's), after a flat ledge this wide at the outside where the lid's
// rim sits; the lid's rim is bevelled to match. The ledge keeps the rim from
// ending in a knife edge.
shoulder_land = 0.8;  // 0.1

/* [Lid] */
// closed height minus box height (box piece = H - lid_h tall)
lid_h     = 32;   // 0.1
// overlap: how far the lid's skirt reaches down over the box's lip
overlap_h = 20;   // 0.1

/* [Snap dots - click when the lid seats] */
// dots on the long sides of the box lip + matching dimples in the lid skirt
bump         = true;
// how far the middle dots stick out from the lip (overlap with skirt = bump_h - clearance)
bump_h       = 1.5;  // 0.05
// middle dot size: diameter (round) or top-to-bottom diagonal (diamond); a
// cosine dome either way; >= 3.2 * bump_h keeps slopes <= 45 degrees
bump_d       = 15;    // 0.1
// dot outline. diamond = a square on its corner: its holes / dimples have 45
// degree sides that print cleanly in the upright skirt (round holes sag on top)
bump_shape   = "diamond";  // [round, diamond]
// diamond only: height / width (2 = twice as tall as wide; steeper sides)
bump_aspect  = 2;    // 0.1
// size of the end dots relative to the middle ones (height and diameter), fading
// along the same cosine as the arch; 1 = all the same, 0 = fade to nothing at
// the margins. Small dots at the stiff corners keep the lid easy to pull off.
bump_fade    = 0.2;  // 0.05
// dots narrower than this are left out (too small to print or to click)
bump_min_w   = 1.5;  // 0.1
// dot center height above the outside seam (for the end dots of a wall)
bump_z       = 5;    // 0.1
// dots rise along a cosine arch: the middle of each wall is this much higher than the ends
bump_arc     = 5;    // 0.5
// gap between neighbouring dots, edge to edge - constant, so dots that shrink
// toward the ends also sit closer together; bigger boxes get more dots
bump_gap     = 4;    // 0.5
// keep dots at least this far from each end of a wall (corners don't flex)
bump_margin  = 15;   // 0.5
// lid gets tapered holes (dot-shaped) through the skirt instead of dimples: no thin skin to
// show through, a crisper click, and room for taller dots
bump_holes   = true;
// 45 degree bevel on the outside edge of each hole, so nothing sharp catches a finger
bump_chamfer = 0.5;  // 0.1

/* [Foot - the upturned lid fits over it, so it has somewhere to go] */
// height of a foot at the bottom of the box with the lip's outline (no dots):
// the lid, turned over, slips onto it. 0 = no foot. Its shoulder is a 45
// degree slope (prints without support; centers the lid).
foot_h = 10;  // 0.5

/* [Stacking - the box's bottom keys into the lid top of the box below] */
// ridges on the box's bottom (a ring round the edge plus stripes along the
// long side) drop into matching V grooves in the lid top. Every slope is
// 45 degrees, so the grooves print clean on the bed; the box's floor
// bridges the short cells between its ridges (hidden underneath).
stack = false;
// ridge height (cut up into the floor; also how far the grooves reach down, less stack_gap)
stack_h = 1.4;        // 0.1
// width of each ridge's flat tip (what the box stands on)
stack_tip = 1.2;      // 0.1
// stripe spacing, about (evened out across the box)
stack_pitch = 7;      // 0.5
// grooves are this much shallower than the ridges, so the box rests on its
// ridge tips, not on its bridged cells (which sag a little)
stack_gap = 0.5;      // 0.05
// gap between ridge and groove, square to their 45 degree sides. Both are
// first-layer features, so elephant's foot eats into it (0.2 seated only
// ~0.25 of 0.7 on the first print)
stack_clear = 0.4;    // 0.05

/* [Lid window - a clear pane sealed into the lid top during a print pause] */
// lid top gets a window: a pocket holds a clear pane, printed in (pause, drop it in, resume);
// the whole lid top thickens to hold it, so the inside stays flat
window         = false;
// pane size to cut or buy (along the lid's long side, across it, thickness)
window_pane_l  = 110;  // 0.5
window_pane_w  = 60;   // 0.5
window_pane_t  = 2;    // 0.1
// how far the frame overlaps each edge of the pane (the opening is the pane minus this all round)
window_overlap = 4;    // 0.5
// plastic under the pane (outer face) and over it (inner face)
window_skin    = 1;    // 0.2
// pocket clearance around the pane (per side)
window_clear   = 0.3;  // 0.05
// rounding of the see-through opening's corners
window_round   = 3;    // 0.5
// slicer layer height, so the pause falls on a layer boundary
layer_h        = 0.2;  // 0.04

/* [Lid engraving - signature on the inside ceiling of the lid] */
// leave empty for none
engrave_text  = "OXE 2026";
// letter height (mm)
engrave_size  = 5;    // 0.1
// distance from the inside walls to the text (keep it clear of the ceiling fillet)
engrave_inset = 5;    // 0.1
// how deep into the lid ceiling
engrave_depth = 0.6;  // 0.05
// 45 degree bevel round the top edge of the letters (the recess is this much
// wider at the surface); 0 = sharp. Keep small: letters merge at the surface
// if it's over about half the gap between them. The inlay matches.
engrave_bevel = 0;    // 0.05
engrave_font  = "Liberation Sans:style=Bold";

/* [Divider cards - make_dividers.py packs the holes; part = divider previews a blank card] */
// card is this much narrower than inner_w
divider_gap_w = 3;    // 0.5
// card is this much shorter than inner_h
divider_gap_h = 5;    // 0.5
// card thickness (a multiple of the layer height)
divider_t     = 1;    // 0.05
// solid web between neighbouring holes
hole_gap      = 1.5;  // 0.5
// solid border between holes and the card edges
hole_edge     = 4;    // 0.5
// largest hole diameter, as a fraction of the card's smaller side
hole_max_frac = 1;    // 0.05
// hole outlines: circles, or regular polygons (one side per spoke; spokes to
// edge midpoints or corners at random; 2-spoke and plain holes stay circles)
hole_shape    = "polygon"; // [circle, polygon]
// smallest hole diameter; packing stops when nothing this big fits
hole_min_d    = 1.5;  // 0.5
// each hole is a wheel: spokes this wide run from the rim to an inner ring
spoke_w       = 1.5;  // 0.1
// arc length between neighbouring spokes at the rim (at least); spoke count = largest prime that keeps it
spoke_gap     = 10;   // 0.5
// fillet radius where each spoke blends into the rim and the inner ring
spoke_fillet  = 1.5;  // 0.1
// curve the spokes: sideways offset as a fraction of spoke length (0 = straight)
spoke_wiggle  = 0;    // 0.01
// spoke curve shape: 0.5 = swept (pinwheel), 1 = bowed, 2 = S, more = wavy
spoke_waves   = 0.5;  // 0.5
// spoke swell at its crest, in mm per mm of spoke length beyond spoke_bulge_from (0 = none)
spoke_bulge   = 0.08; // 0.01
// spokes shorter than this (mm) don't swell, so small wheels stay straight
spoke_bulge_from = 8; // 0.5
// where along the spoke the swell crests (0 = inner ring, 1 = rim)
spoke_bulge_at = 0.65; // 0.05

/* [Divider stands - hold a card upright; springs press on the long walls] */
// rail: low bar across the box; window: taller bar with wheel windows; clips: a pair of quarter-wheels, one per wall
stand_style   = "rail"; // [rail, window, clips]
// height of the card's bottom edge above the floor (the card's top must stay under the lid)
card_lift     = 2;    // 0.5
// front-to-back depth of the stand
stand_d       = 12;   // 0.5
// slot depth of the rail (rail height = card_lift + this)
rail_slot     = 5;    // 0.5
// slot depth of the window stand (its height = card_lift + this)
window_slot   = 11;   // 0.5
// radius of each clip's quarter-wheel
clip_r        = 16;   // 0.5
// slot width = divider_t + slot_clear (smaller grips the card harder)
slot_clear    = 0.2;  // 0.05
// how far each spring stands proud of its wall before the stand is pushed in
stand_preload = 0.4;  // 0.05
// spring leaf thickness
spring_t      = 1.2;  // 0.1
// relief behind each spring (room for it to flex)
spring_gap    = 1.2;  // 0.1
// rounding of the stand's top edges
stand_round   = 1.5;  // 0.1

/* [Output] */
// box, lid, inlay: the three print files (export_all.sh makes them, into
// out/<preset>/). inlay = filler for the engraved text, positioned to match
// the lid part, for a second colour. both / assembled / divider / stand are
// for looking at.
part = "both"; // [both, box, lid, assembled, inlay, divider, stand]
// spacing between parts on the bed
gap  = 10;     // 0.5

/* [Quality - higher is smoother but slower] */
// segments per full circle (corners, edges, text)
smooth    = 80;  // 1
// points across each snap dot (each way)
dot_steps = 20;  // 1

/* [Hidden] */
// Fixed constants
e         = 0.01;  // tiny overlap so coincident faces fuse / cut cleanly
overcut   = 1;     // how far cutting tools reach past what they cut
bump_back = 0.5;   // dot solids reach this far into the lip, so they fuse
min_skirt_groove = 0.8;  // thinnest lid skirt left behind a dimple (thinner shows through)
min_bump_seam    = 0.5;  // least solid skirt between the seam and a dimple

// Derived dimensions
$fn = smooth;
wall = 2*lip_t + clearance;     // side wall: lip + clearance + skirt
r    = r_in + wall;             // outer corner radius
L  = inner_l + 2*wall;
W  = inner_w + 2*wall;
H  = inner_h + 2*floor_t;       // total closed height
long_x = inner_l >= inner_w;    // long walls run along X (dots, bed layout)
body_h = H - lid_h;             // height of the box piece (top of its lip)
seam_h = body_h - overlap_h;    // outside seam, where the lid skirt meets the box
shoulder_h = lip_t + clearance - shoulder_land;   // height of the 45 degree shoulder slope
dot_w  = bump_shape == "diamond" ? bump_d / bump_aspect : bump_d;   // middle dot width

// Lid window, in lid print coordinates (lid upside down, z up from its outer
// face). Plan sizes are [along X, along Y].
win_pane   = long_x ? [window_pane_l, window_pane_w] : [window_pane_w, window_pane_l];
win_open   = win_pane - 2*[window_overlap, window_overlap];          // see-through opening
win_pocket = win_pane + 2*[window_clear, window_clear];
win_pocket_h = ceil((window_pane_t + 0.1) / layer_h) * layer_h;     // layer-aligned
win_pause_z  = window_skin + win_pocket_h;                         // pocket top: pause here
// lid top thickness: floor_t, or the whole window stack (skin, pocket, skin)
lid_top_t = window ? max(floor_t, win_pause_z + window_skin) : floor_t;
win_boss  = lid_top_t - floor_t;

// Stacking: d0 = cavity_outline() offset of the box's bottom (bed) outline,
// which is the ring ridge's outer tip edge; stripes are spaced evenly between
// the ring's centrelines across the box.
stack_d0 = (foot_h > 0 ? lip_t : wall) - r_edge;
stack_yc = (long_x ? inner_w : inner_l)/2 + stack_d0 - stack_tip/2;
stack_cells = max(1, round(2*stack_yc / stack_pitch));                                  // how much lower the lid's ceiling sits

assert(search([part], ["both", "box", "lid", "assembled", "inlay", "divider", "stand"])[0] != [],
       str("Unknown part \"", part, "\"; use both, box, lid, assembled, inlay, divider or stand"));
assert(search([bump_shape], ["round", "diamond"])[0] != [],
       str("Unknown bump_shape \"", bump_shape, "\"; use round or diamond"));
assert(bump_chamfer >= 0 && bump_chamfer < lip_t - 0.4, "bump_chamfer must be >= 0 and well under lip_t");
assert(bump_aspect >= 1, "bump_aspect must be >= 1 (tall diamonds)");
assert(search([stand_style], ["rail", "window", "clips"])[0] != [],
       str("Unknown stand_style \"", stand_style, "\"; use rail, window or clips"));
assert(card_lift >= 0 && card_lift < divider_gap_h - 0.5,
       "card_lift would push the card's top into the lid; keep it under divider_gap_h - 0.5");
assert(stand_preload > 0 && spring_gap > stand_preload, "spring_gap must exceed stand_preload (room to flex)");
assert(divider_gap_w > 0 && divider_gap_h > 0 && divider_t > 0, "Divider gaps and thickness must be > 0");
assert(r_in > 0, "r_in must be > 0");
assert(r_edge > 0 && r_edge < r, "r_edge must be between 0 and the outer corner radius");
assert(H >= 2*r_edge, "Box too short for this edge bevel");
assert(inner_h >= 2*r_in, "Inside too short for this radius");
assert(seam_h >= floor_t + r_in, "lid_h + overlap_h too tall for this box");
assert(lid_h > floor_t + r_in + clearance, "Lid too short above the box's lip");
assert(engrave_depth < floor_t, "Engraving would cut through the lid ceiling");
assert(engrave_bevel >= 0 && engrave_bevel <= engrave_depth, "engrave_bevel must be between 0 and engrave_depth");
assert(!window || engrave_text == "" ||
       (long_x ? inner_w : inner_l)/2 - engrave_inset - engrave_size - 1 > win_pocket[long_x ? 1 : 0]/2,
       "Window pane runs under the signature; use a narrower pane or move the engraving");
assert(!bump || bump_d >= PI*bump_h, "bump_d must be at least pi*bump_h (keeps dot slopes <= 45 degrees)");
assert(!bump || bump_gap > 2*clearance, "bump_gap too small; dimples would merge");
assert(bump_arc >= 0, "bump_arc must be >= 0");
assert(bump_fade >= 0 && bump_fade <= 1, "bump_fade must be in [0, 1]");
assert(!bump || bump_min_w > 0, "bump_min_w must be > 0");
assert(foot_h == 0 || foot_h > r_edge, "foot_h must be 0 or taller than r_edge");
assert(foot_h == 0 || foot_h + lip_t + clearance + 1 <= seam_h,
       "Foot runs into the lid seam; lower foot_h (or 0) or make the box taller");
assert(foot_h + clearance < overlap_h, "Foot taller than the lid's skirt can take; lower foot_h");
assert(!stack || foot_h > 0, "Stacking needs the foot (foot_h > 0): the ring groove must clear the lid's edge bevel");
assert(!stack || !window, "Stacking grooves and the lid window don't mix; turn one off");
assert(!stack || (stack_h > 0 && stack_h <= r_edge), "stack_h must be > 0 and <= r_edge (the ring's outer side is the bottom bevel)");
assert(!stack || floor_t - stack_h >= 0.8, "Stacking ridges leave the box floor too thin; lower stack_h or raise floor_t");
assert(!stack || stack_clear >= 0, "stack_clear must be >= 0");
assert(!stack || (stack_gap > 0 && stack_gap < stack_h - 0.3), "stack_gap must be between 0 and stack_h - 0.3");
assert(!stack || floor_t - (stack_h - stack_gap) - engrave_depth >= 0.5,
       "Stacking grooves come too close to the signature engraving; lower stack_h or engrave_depth");
assert(!stack || stack_d0 + stack_h - stack_gap + stack_clear*sqrt(2) <= wall - r_edge - 0.4,
       "Ring groove runs into the lid's top bevel");
assert(shoulder_land > clearance && shoulder_land < lip_t + clearance - 0.5,
       "shoulder_land must be between clearance and lip_t + clearance - 0.5");
assert(!bump || min([for (p = dot_positions(long_x ? inner_l : inner_w))
                     bump_z + p[1] - p[2]*dot_reach(clearance)]) > shoulder_h + min_bump_seam,
       "Dots too close to the seam / shoulder slope; raise bump_z");
assert(!bump || bump_z + bump_arc + dot_reach(clearance) + min_bump_seam < overlap_h,
       "Dots above the lip; lower bump_z / bump_arc or raise overlap_h");
assert(!bump || bump_holes || lip_t - bump_h >= min_skirt_groove,
       "Dimples would leave the lid skirt too thin; lower bump_h, raise lip_t or use bump_holes");
assert(!bump || !bump_holes || bump_h <= clearance + lip_t - 0.2,
       "Dots would stick out past the lid's outer surface; lower bump_h");
assert(!window || (win_open[0] > 0 && win_open[1] > 0), "Window pane smaller than twice its overlap");
assert(!window || (win_pocket[0] <= inner_l - 2*(r_in + 1) && win_pocket[1] <= inner_w - 2*(r_in + 1)),
       "Window pane doesn't fit inside the lid; use a smaller pane");
assert(!window || lid_top_t < lid_h - clearance,
       "Thickened lid top would hit the box's lip; raise lid_h or use a thinner pane / skin");
assert(!window || win_boss < divider_gap_h - 1,
       "Thickened lid top would hit the divider cards' tops; use a thinner pane / skin or a bigger divider_gap_h");
if (window)
    echo(str("WINDOW: pane ", window_pane_l, " x ", window_pane_w, " x ", window_pane_t,
             " mm; pause the lid print when it reaches Z = ", win_pause_z,
             " mm (before the layer that starts there), drop the pane in, resume"));


// ============================================================ generic helpers

// Smooth 0 -> 1 ramp for t in [0, 1]: zero slope at both ends.
function raised_cos(t) = (1 - cos(180 * t)) / 2;

// 2D rounded rectangle, centered
module rrect(l, w, rr) {
    rr2 = max(rr, e);
    offset(r = rr2) square([l - 2*rr2, w - 2*rr2], center = true);
}

// Solid box (z from 0 to h) with every edge rounded to radius rr: hull of 8
// spheres (built as rotate_extruded half circles).
module round_box(l, w, h, rr) {
    hull()
        for (x = [-1, 1], y = [-1, 1], z = [rr, h - rr])
            translate([x*(l/2 - rr), y*(w/2 - rr), z])
                rotate_extrude()
                    intersection() {
                        circle(rr);
                        translate([0, -rr]) square([rr, 2*rr]);  // keep x >= 0
                    }
}

// Solid box (z from 0 to h) with plan corner radius rc and its top and bottom
// edges cut by a 45-degree bevel of size c; the bevel wraps the corners as a cone.
module bevel_box(l, w, h, rc, c) {
    hull() {
        translate([0, 0, c]) linear_extrude(h - 2*c) rrect(l, w, rc);
        linear_extrude(h) rrect(l - 2*c, w - 2*c, rc - c);
    }
}

// Closed solid under a height field: surface points [xs[i], hs[i][j], vs[j]]
// (height measured in +Y), with a flat back at y = back. xs runs along X,
// vs along Z; both must be increasing.
module heightfield_solid(xs, vs, hs, back) {
    ns = len(xs) - 1;
    nv = len(vs) - 1;
    m  = nv + 1;
    N  = (ns + 1) * m;
    T  = function(i, j) i*m + j;       // surface point index
    B  = function(i, j) N + i*m + j;   // back point index
    pts = concat(
        [for (i = [0:ns], j = [0:nv]) [xs[i], hs[i][j], vs[j]]],
        [for (i = [0:ns], j = [0:nv]) [xs[i], back,     vs[j]]]);
    faces = concat(
        [for (i = [0:ns-1], j = [0:nv-1], f = [[T(i,j), T(i+1,j), T(i+1,j+1)],
                                                [T(i,j), T(i+1,j+1), T(i,j+1)]]) f],
        [for (i = [0:ns-1], j = [0:nv-1], f = [[B(i,j), B(i+1,j+1), B(i+1,j)],
                                                [B(i,j), B(i,j+1), B(i+1,j+1)]]) f],
        [for (i = [0:ns-1], f = [[T(i,0), B(i,0), T(i+1,0)],
                                 [T(i+1,0), B(i,0), B(i+1,0)]]) f],
        [for (i = [0:ns-1], f = [[T(i,nv), T(i+1,nv), B(i,nv)],
                                 [T(i+1,nv), B(i+1,nv), B(i,nv)]]) f],
        [for (j = [0:nv-1], f = [[T(0,j), T(0,j+1), B(0,j)],
                                 [T(0,j+1), B(0,j+1), B(0,j)]]) f],
        [for (j = [0:nv-1], f = [[T(ns,j), B(ns,j), T(ns,j+1)],
                                 [T(ns,j+1), B(ns,j), B(ns,j+1)]]) f]);
    polyhedron(pts, faces, convexity = 4);
}

// Slabs keeping everything below / above height z
module below(z) { translate([-L, -W, -e]) cube([2*L, 2*W, z + e]); }
module above(z) { translate([-L, -W, z])  cube([2*L, 2*W, H]); }


// ================================================================ base solids

module outer()  { bevel_box(L, W, H, r, r_edge); }
module cavity() { translate([0, 0, floor_t]) round_box(inner_l, inner_w, inner_h, r_in); }
module shell()  { difference() { outer(); cavity(); } }

// Plan outline of the cavity's vertical walls, grown outward by d.
// d = lip_t is the lip's outer face; lip_t + clearance the skirt's inner face.
module cavity_outline(d) { rrect(inner_l + 2*d, inner_w + 2*d, r_in + d); }


// ================================================================== snap dots

// Dots along a wall of length len, as [position, lift, scale] triples. With
// t = raised cosine from 1 at the middle to 0 at the end margins: lift =
// bump_arc * t raises them along an arch, scale = bump_fade .. 1 grows them
// toward the crest. One dot sits on the crest; the rest go outward from it,
// each bump_gap (edge to edge) past the last, until they would be narrower
// than bump_min_w or past the margin.
function dot_t(x, half) = half <= 0 ? 1 : raised_cos(max(0, 1 - abs(x)/half));
function dot_scale(x, half) = bump_fade + (1 - bump_fade) * dot_t(x, half);
function dot_width(x, half) = dot_scale(x, half) * dot_w;
// center of the next dot out from one at x: y = x + w(x)/2 + gap + w(y)/2,
// solved by iteration (w changes slowly, so it converges fast)
function dot_next(x, half, y, i = 0) =
    let(y2 = x + dot_width(x, half)/2 + bump_gap + dot_width(y, half)/2)
    i >= 12 ? y2 : dot_next(x, half, y2, i + 1);
function dot_side(x, half) =
    let(y = dot_next(x, half, x + dot_w + bump_gap))
    (y > half || dot_width(y, half) < bump_min_w) ? [] : concat([y], dot_side(y, half));
function dot_positions(len) =
    let(half = len/2 - bump_margin,
        side = dot_side(0, half),
        xs = concat([for (i = [len(side)-1:-1:0]) -side[i]], [0], side))
    [for (x = xs) [x, bump_arc * dot_t(x, half), dot_scale(x, half)]];

// Snap dots on the outer face of the box lip (g = 0), or the matching dimples
// for the lid skirt (g = clearance), on both long walls.
module bumps(g) {
    len = long_x ? inner_l : inner_w;
    f   = (long_x ? inner_w : inner_l)/2 + lip_t;   // lip outer face (= cavity_outline(lip_t))
    rotate([0, 0, long_x ? 0 : 90])
        for (m = [0, 1], d = dot_positions(len)) mirror([0, m, 0])
            translate([d[0], f, seam_h + bump_z + d[1]])
                if (g > 0 && bump_holes) dot_hole(d[2]); else dot(g, d[2]);
}

// Hole through the lid skirt for one dot (scale s), axis along +Y from the
// lip face. Tapered: its inner part is the dimple (the dot's own dome, lifted
// and grown by clearance), so the skirt bears on the dot's slope over a
// surface rather than on a sharp edge; the middle opens straight through to
// the outside at half the dimple's size (where the dome is at half height),
// matching the part of the dot that shows. Its outside edge is bevelled 45
// degrees by bump_chamfer.
module dot_hole(s) {
    depth = lip_t + clearance + 2*overcut;
    yo = lip_t + clearance;                 // skirt outer face
    c  = bump_chamfer;
    dot(clearance, s);
    if (c > 0) hull() {
        hole_plate(s, 0, yo - c);
        hole_plate(s, c + overcut, yo + overcut);
    }
    translate([0, -overcut, 0])
        if (bump_shape == "diamond") {
            diamond_frame(s, clearance)
                rotate([0, 45, 0]) translate([-0.25, 0, -0.25]/sqrt(2)) cube([0.5/sqrt(2), depth, 0.5/sqrt(2)]);
        } else
            rotate([-90, 0, 0]) cylinder(d = (s*bump_d + 2*clearance)/2, h = depth);
}

// A thin plate (e thick, at y) the shape of a dot's straight-through hole
// opening, grown by g perpendicular to its edges; hulled for the bevel.
module hole_plate(s, g, y) {
    translate([0, y, 0]) rotate([-90, 0, 0]) linear_extrude(e)
        if (bump_shape == "diamond") {
            k  = dot_grow(s, clearance);
            hw = s*dot_w/4 * k;              // opening = half the grown dot
            hv = s*bump_d/4 * k;
            k2 = 1 + g*sqrt(1/(hw*hw) + 1/(hv*hv));
            polygon([[hw*k2, 0], [0, hv*k2], [-hw*k2, 0], [0, -hv*k2]]);
        } else
            circle(d = (s*bump_d + 2*clearance)/2 + 2*g);
}

// Diamond dots: a unit-diagonal square turned 45 degrees (in X-Z), stretched
// to half-diagonals [width, height] = s*[dot_w, bump_d]/2, then grown by g
// perpendicular to its sides (which scales both diagonals by the same k).
function dot_grow(s, g) = 1 + g*sqrt(1/pow(s*dot_w/2, 2) + 1/pow(s*bump_d/2, 2));
// half the height of a dot (scale 1) grown by g: how far above / below its
// center it, or its hole / dimple, reaches
function dot_reach(g) = bump_shape == "diamond" ? bump_d/2 * dot_grow(1, g) : bump_d/2 + g;
module diamond_frame(s, g) {
    hw = s*dot_w/2;
    hv = s*bump_d/2;
    k  = dot_grow(s, g);
    scale([2*hw*k, 1, 2*hv*k]) children();
}

// One dot, sticking out in +Y from the plane y = 0, centered at x = z = 0:
// a cosine dome, height = s*bump_h * (1 - raised_cos(d / R)), d = distance from
// the center, R = s*bump_d/2. Zero slope at the rim (smooth blend into the
// wall) and at the top; steepest slope pi*h/d (<= 45 deg, prints without
// support). s scales height and diameter together, so the slopes stay put.
// For the dimple (g > 0) the same dome is lifted by g and grown by g, so it
// keeps ~g clearance and blends into the skirt face.
// Diamond: the same profile with square contours (distance = the larger of
// the two coordinates), built on a grid aligned with its sides, turned 45
// degrees and stretched bump_aspect tall (diamond_frame). The steepest
// downward slope stays pi*h/bump_d, as for the round dot.
module dot(g, s = 1) {
    diamond = bump_shape == "diamond";
    R  = diamond ? 1/(2*sqrt(2)) : s*bump_d/2 + g;   // diamond: unit diagonal
    n  = dot_steps;
    xs = [for (i = [0:n]) -R + 2*R*i/n];
    dist = function(x, v) diamond ? max(abs(x), abs(v)) : sqrt(x*x + v*v);
    dome = function(x, v) 1 - raised_cos(min(1, dist(x, v) / R));
    hs = [for (x = xs) [for (v = xs) g + s*bump_h * dome(x, v)]];
    if (diamond)
        diamond_frame(s, g) rotate([0, 45, 0]) heightfield_solid(xs, xs, hs, -bump_back);
    else
        heightfield_solid(xs, xs, hs, -bump_back);
}


// ================================================================= engraving

// 2D text for the lid engraving, in print coordinates (lid upside down on the
// bed): bottom-right corner of the inside ceiling as seen looking down into
// the lid, which is also how it is seen when the lid is held open side up.
module engrave_2d() {
    translate([inner_l/2 - engrave_inset, -inner_w/2 + engrave_inset])
        text(engrave_text, size = engrave_size, font = engrave_font,
             halign = "right", valign = "bottom");
}

// The text cavity, from z = lid_top_t - engrave_depth up to lid_top_t + up:
// straight sides, plus the bevel round the top - a true 45 degree slope,
// swept by an upside-down cone (minkowski) along the letter outlines.
module engrave_solid(up) {
    translate([0, 0, lid_top_t - engrave_depth])
        linear_extrude(engrave_depth + up) engrave_2d();
    if (engrave_bevel > 0)
        minkowski() {
            translate([0, 0, lid_top_t - engrave_bevel])
                linear_extrude(e) engrave_2d();
            cylinder(h = engrave_bevel + up, r1 = 0, r2 = engrave_bevel + up, $fn = 16);
        }
}

// Text cut down into the inside ceiling (print coordinates; the ceiling's
// inner face is at z = lid_top_t)
module engraving() {
    if (engrave_text != "") engrave_solid(e);
}

// Positive filler for the engraving: exactly fills the text cavity
// (z = lid_top_t - engrave_depth to lid_top_t), for a second filament.
module inlay() {
    if (engrave_text != "") engrave_solid(0);
}


// ====================================================================== parts

// Box: the top overlap_h of the wall is thinned on the OUTSIDE, leaving a lip
// (lip_t thick) whose inner face is flush with the cavity. The lid's skirt
// slides down over it, so contents only ever touch the box.
module box() {
    difference() {
        if (foot_h > 0) intersection() { box_body(); foot_envelope(); }
        else box_body();
        if (stack) difference() {           // cells between the stacking ridges
            below(stack_h);
            stack_ridges(0, stack_h + e, false);
        }
    }
}

// Stacking ridges (box bottom, tip on the bed at z = 0, 45 degree sides up to
// z = top), grown sideways by g. g = stack_clear*sqrt(2) (clearance square to
// the slopes), lowered into the lid top, makes the lid's grooves. With
// outer = false the ring has no outside slope (the box's bottom bevel is it).
module stack_outline(d) { offset(r = d) cavity_outline(0); }
module stack_ridges(g, top, outer = true) {
    d0 = stack_d0 + g;            // ring tip's outer edge
    di = stack_d0 - stack_tip - g; // ring tip's inner edge
    xl = (long_x ? inner_l : inner_w)/2 + stack_d0 - stack_tip/2;   // stripes end on the ring
    s = 2*stack_yc / stack_cells;
    rot = long_x ? 0 : 90;
    difference() {
        hull() {
            linear_extrude(e) stack_outline(outer ? d0 : d0 + 5);
            translate([0, 0, top]) linear_extrude(e) stack_outline((outer ? d0 : d0 + 5) + top);
        }
        difference() {
            hull() {
                translate([0, 0, -e]) linear_extrude(e) stack_outline(di);
                translate([0, 0, top + e]) linear_extrude(e) stack_outline(di - top - e);
            }
            for (k = [1 : stack_cells - 1]) rotate(rot) hull() {
                translate([0, -stack_yc + k*s, e/2])
                    cube([2*xl, stack_tip + 2*g, e], center = true);
                translate([0, -stack_yc + k*s, top + e])
                    cube([2*xl, stack_tip + 2*g + 2*top, e], center = true);
            }
        }
    }
}

module box_body() {
    union() {
        difference() {
            intersection() { shell(); below(body_h); }
            difference() {
                translate([0, 0, seam_h]) linear_extrude(overlap_h + overcut)
                    square([2*L, 2*W], center = true);
                shoulder(0);
            }
        }
        if (bump) bumps(0);
    }
}

// Everything the box may occupy when it has a foot: up to foot_h, the lip's
// outline (bed edge bevelled by r_edge); then a 45 degree shoulder out to the
// full outline; then everything.
module foot_envelope() {
    d = lip_t + clearance;                       // how far the foot is set in
    hull() {
        linear_extrude(e) cavity_outline(lip_t - r_edge);
        translate([0, 0, r_edge]) linear_extrude(foot_h - r_edge) cavity_outline(lip_t);
    }
    hull() {
        translate([0, 0, foot_h - e]) linear_extrude(e) cavity_outline(lip_t);
        translate([0, 0, foot_h + d]) linear_extrude(e) cavity_outline(lip_t + d);
    }
    translate([0, 0, foot_h + d]) linear_extrude(H) square([2*L, 2*W], center = true);
}

// The box above the seam, grown outward by g: its lip, plus the shoulder - a
// flat ledge shoulder_land wide at the outside, then a 45 degree slope up to
// the lip. g = 0 keeps it on the box; g = clearance (with down = overcut, to
// reach below the seam) is what the lid's rim is cut to.
module shoulder(g, down = e) {
    translate([0, 0, seam_h - e]) linear_extrude(overlap_h + overcut) cavity_outline(lip_t + g);
    hull() {
        translate([0, 0, seam_h - down]) linear_extrude(down) cavity_outline(wall - shoulder_land + g);
        translate([0, 0, seam_h + shoulder_h]) linear_extrude(e) cavity_outline(lip_t + g);
    }
}

// Lid in its assembled (closed) position. Its wall is thinned on the INSIDE
// from the seam up to just above the box's lip, forming a skirt that slides
// over the lip. The rebate is clearance taller than the lip, so the lid seats
// on the box's outer shoulder at seam_h. Above the rebate the lid's inner
// wall is flush with the box's.
module lid() {
    difference() {
        intersection() { shell(); above(seam_h); }
        translate([0, 0, seam_h - overcut])
            linear_extrude(overcut + overlap_h + clearance)
                cavity_outline(lip_t + clearance);
        shoulder(clearance, overcut);   // rim bevel, clear of the box's slope
        if (bump) bumps(clearance);   // matching dimples, grown by clearance
        if (stack)                    // grooves for the ridges of a box stacked on top
            translate([0, 0, H + stack_gap - stack_h])
                stack_ridges(stack_clear*sqrt(2), stack_h + overcut);
    }
}

// Lid flipped top-down for printing, sitting on z = 0, with the signature
// cut into its inside ceiling and (optionally) the window
module lid_print() {
    difference() {
        union() {
            translate([0, 0, H]) rotate([180, 0, 0]) lid();
            if (window) lid_top_fill();
        }
        engraving();
        if (window) window_cuts();
    }
}

// Window, in lid print coordinates. The lid top is thickened to lid_top_t
// across the whole inside (filling the cavity up to there), so the plastic
// over the pane is flush with the ceiling. Sharp-cornered pocket (the pane is
// a plain rectangle); the see-through opening's corners are rounded.
module lid_top_fill() {
    intersection() {
        translate([0, 0, H]) rotate([180, 0, 0]) cavity();
        translate([-L, -W, floor_t - e]) cube([2*L, 2*W, lid_top_t - floor_t + e]);
    }
}
module window_cuts() {
    translate([0, 0, window_skin]) linear_extrude(win_pocket_h)
        square(win_pocket, center = true);
    translate([0, 0, -overcut]) linear_extrude(lid_top_t + 2*overcut)
        rrect(win_open[0], win_open[1], window_round);
}

// Where the lid sits in "both": beside the box's long side, for a squarer
// footprint
module lid_place() {
    translate(long_x ? [0, W + gap, 0] : [L + gap, 0, 0]) children();
}

// Blank divider card, lying flat (corners = the cavity's inside radius, so
// the bottom corners sit in the floor fillet). make_dividers.py writes the
// real, holed cards as standalone files in cards/.
module divider() {
    linear_extrude(divider_t)
        rrect(inner_w - divider_gap_w, inner_h - divider_gap_h, r_in);
}


// ============================================================ divider stands
//
// Coordinates as in the box: X = front-to-back (the card's normal), Y = across
// the box between the long walls, Z = up. Stands print in this orientation,
// slot open at the top. Each end that meets a wall is a bowed leaf spring,
// stand_preload proud of the wall, so the stand snaps in between the walls
// and holds the card square to them, anywhere along the box.

// Largest prime <= k (0 if none): spoke counts, as on the cards
function is_prime(n, f = 2) = n < 2 ? false : f*f > n ? true : n % f == 0 ? false : is_prime(n, f + 1);
function prime_at_most(k) = k < 2 ? 0 : is_prime(floor(k)) ? floor(k) : prime_at_most(floor(k) - 1);

// Opening of a wheel-shaped hole, the same as on the divider cards: n spokes
// (largest prime keeping spoke_gap of rim arc between them) to a spoke_w
// ring, with spoke_fillet fillets. a = spoke angle.
module wheel_2d(d, a = 0) {
    n = prime_at_most(PI*d / (spoke_gap + spoke_w));
    if (n < 2) circle(d = d);
    else {
        f  = min(spoke_fillet, d / 12);
        rh = (f + spoke_w/2) / sin(180 / n) - f;
        offset(r = f) offset(delta = -f) difference() {
            circle(d = d);
            rotate(a) for (i = [0:n-1]) rotate(i * 360 / n)
                translate([rh - spoke_w/2, -spoke_w/2]) square([d, spoke_w]);
            difference() {
                circle(r = rh);
                if (rh - spoke_w >= 0.5) circle(r = rh - spoke_w);
            }
        }
    }
}

// Top view (2D x = X, y = Y) of the +Y spring end and the body behind it,
// from y = y0 outward. The end is a shallow arc whose middle stands
// stand_preload past the wall (its corners 0.6 mm inside it); a relief
// behind the arc leaves a spring_t leaf, fixed at both corners, that flexes
// flat against the wall.
function spring_yo() = inner_w/2 + stand_preload;        // leaf crest
function spring_yb() = spring_yo() - spring_t - spring_gap;   // body face behind the relief
module spring_end_2d(y0) {
    c  = stand_d/2;
    yo = spring_yo();
    s  = stand_preload + 0.6;
    R  = (c*c + s*s) / (2*s);
    yc = yo - R;
    difference() {
        union() {
            translate([-c, y0]) square([2*c, yo - s - y0]);          // body
            intersection() {                                         // bowed end
                translate([-c, yo - s - e]) square([2*c, s + 1]);
                translate([0, yc]) circle(R, $fn = 8*smooth);
            }
        }
        intersection() {
            translate([0, yc]) circle(R - spring_t, $fn = 8*smooth);
            translate([-(c - spring_t), spring_yb()]) square([2*(c - spring_t), R]);
        }
    }
}

// Across-the-box profile (2D x = Y, y = Z), h tall: bevels its bottom outer
// corners clear of the box's floor fillet, and its top outer corners as a
// lead-in for pushing the stand down between the walls.
module across_profile(h) {
    w2 = inner_w/2;
    cb = r_in + 0.4;                   // bottom bevel, measured in from the wall
    ct = 1;                            // top lead-in
    big = w2 + 5;
    intersection() {
        polygon([[-w2 + cb, 0], [w2 - cb, 0], [big, big - w2 + cb],
                 [big, h + 1], [-big, h + 1], [-big, big - w2 + cb]]);
        polygon([[-big, -1], [big, -1], [big, h - ct - (big - w2)],
                 [w2 - ct, h], [-w2 + ct, h], [-big, h - ct - (big - w2)]]);
    }
}

// Front-to-back profile (2D x = X, y = Z): top corners rounded
module depth_profile(h) {
    c  = stand_d/2;
    rr = min(stand_round, c, h/2);
    hull() {
        translate([-c, 0]) square([2*c, e]);
        for (sx = [-1, 1]) translate([sx*(c - rr), h - rr]) circle(rr);
    }
}

// Extrude an across-the-box (Y, Z) profile through the stand's depth
module along_x(len) { rotate([90, 0, 90]) linear_extrude(len, center = true) children(); }
// Extrude a front-to-back (X, Z) profile across the box
module along_y(len) { rotate([90, 0, 0]) linear_extrude(len, center = true) children(); }

// The card slot (with a lead-in at the top), card_lift above the floor
module stand_slot(h) {
    sw = divider_t + slot_clear;
    big = 2*inner_w;
    translate([-sw/2, -big/2, card_lift]) cube([sw, big, h]);
    hull() {
        translate([-sw/2, -big/2, h - 0.6]) cube([sw, big, e]);
        translate([-sw/2 - 0.6, -big/2, h]) cube([sw + 1.2, big, 1]);
    }
}

// Full-width bar, h tall, with spring ends
module bar(h) {
    intersection() {
        linear_extrude(h) { spring_end_2d(0); mirror([0, 1]) spring_end_2d(0); }
        along_x(stand_d + 2) across_profile(h);
        along_y(2*inner_w) depth_profile(h);
    }
}

// rail: the low, plain one - most plastic-efficient full-width hold
module stand_rail() {
    h = card_lift + rail_slot;
    difference() { bar(h); stand_slot(h); }
}

// window: taller slot walls (steadier card) pierced by a row of wheel-shaped
// windows like the card's small holes
module stand_window() {
    h  = card_lift + window_slot;
    wd = window_slot - 3;                         // window diameter
    z  = card_lift + 1.5 + wd/2;
    span = 2*(spring_yb() - 1.5);                 // keep clear of the springs
    nw = max(1, floor((span + hole_gap) / (wd + hole_gap)));
    difference() {
        bar(h);
        stand_slot(h);
        for (i = [0:nw-1])
            translate([0, (i - (nw-1)/2) * (wd + hole_gap), z])
                along_x(stand_d + 2) wheel_2d(wd, 90);
    }
}

// clips: one quarter-wheel per wall (a mirrored pair per card). The card
// spans between them; least plastic, but squareness comes from the card.
// The wheel's hub sits at the floor, just inside the spring.
module clip() {
    yb  = spring_yb();
    r   = min(clip_r, yb - 3);           // the two clips of a pair must not meet in a narrow box
    k   = max(1, floor((PI/2 * r) / (spoke_gap + spoke_w)));   // sectors in the quarter
    f   = min(spoke_fillet, r / 12);
    rh  = (f + spoke_w/2) / sin(45 / k) - f;                  // as wheel_2d, for 4k spokes
    band = card_lift + spoke_w;                               // solid floor strip (joins the slot halves)
    difference() {
        intersection() {
            union() {
                along_x(stand_d)                              // the quarter-wheel
                    intersection() {
                        translate([yb - r, 0]) square([r, r]);
                        translate([yb, 0]) circle(r);
                    }
                intersection() {                              // the spring block
                    linear_extrude(r) spring_end_2d(yb - e);
                    along_x(stand_d) translate([yb - e, 0]) square([spring_yo() - yb + 2, r]);
                }
            }
            along_x(stand_d + 2) across_profile(r);
        }
        along_x(stand_d + 2)                                  // wheel openings
            offset(r = f) offset(delta = -f) difference() {
                intersection() {
                    translate([yb, 0]) circle(r - spoke_w);
                    translate([yb - r, 0]) square([r, r]);
                }
                translate([yb, 0]) for (i = [0:k]) rotate(90 + i * 90 / k)
                    translate([rh - spoke_w, -spoke_w/2]) square([r, spoke_w]);
                translate([yb, 0]) difference() { circle(rh); circle(max(0, rh - spoke_w)); }
                translate([yb - spoke_w, 0]) square([spoke_w + 1, r]);   // wall-side spoke
                translate([yb - r - 1, 0]) square([r + 2, band]);        // floor band
            }
        stand_slot(r);
    }
}

module stand() {
    if (stand_style == "rail") stand_rail();
    else if (stand_style == "window") stand_window();
    else { clip(); mirror([0, 1, 0]) clip(); }
}

// In F5 preview, show the inlay in place (red) so the colour layout is
// visible. $preview is false for F6 / STL export, so exports stay clean.
module preview_inlay() { if ($preview) color("red") inlay(); }


// =================================================================== dispatch

if (part == "box") box();
else if (part == "lid") { lid_print(); preview_inlay(); }
else if (part == "inlay") inlay();
else if (part == "divider") divider();
else if (part == "stand") stand();
else if (part == "assembled") {
    box();
    // flipping the print-ready lid back over puts it in place, window and all
    color("orange", 0.6) translate([0, 0, H]) rotate([180, 0, 0]) lid_print();
}
else {
    box();
    lid_place() { lid_print(); preview_inlay(); }
}
