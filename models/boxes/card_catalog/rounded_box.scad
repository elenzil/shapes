// Parametric rounded box with slip-on lid, for FDM printing
// Open in OpenSCAD, change values in the Customizer (Window > Customizer),
// press F6 to render, then File > Export > STL.
//
// Joint: the top of the box wall is thinned on the outside into a LIP; the
// lid wall is thinned on the inside into a SKIRT that slides down over it.
// Snap dots on the lip click into dimples in the skirt.

/* [Inside size (mm) - usable space with lid on] */
inner_l = 140;    // 0.1
inner_w = 91;     // 0.1
inner_h = 140;    // 0.1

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

/* [Lid] */
// closed height minus box height (box piece = H - lid_h tall)
lid_h     = 32;   // 0.1
// overlap: how far the lid's skirt reaches down over the box's lip
overlap_h = 20;   // 0.1

/* [Snap dots - click when the lid seats] */
// dots on the long sides of the box lip + matching dimples in the lid skirt
bump         = true;
// how far the middle dots stick out from the lip (overlap with skirt = bump_h - clearance)
bump_h       = 0.7;  // 0.05
// middle dot diameter (cosine dome; >= 3.2 * bump_h keeps slopes <= 45 degrees)
bump_d       = 4;    // 0.1
// size of the end dots relative to the middle ones (height and diameter), fading
// along the same cosine as the arch; 1 = all the same. Small dots at the stiff
// corners keep the lid easy to pull off.
bump_fade    = 0.6;  // 0.05
// dot center height above the outside seam (for the end dots of a wall)
bump_z       = 5;    // 0.1
// dots rise along a cosine arch: the middle of each wall is this much higher than the ends
bump_arc     = 7;    // 0.5
// gap between neighbouring dots (edge to edge); bigger boxes get more dots
bump_gap     = 4;    // 0.5
// keep dots at least this far from each end of a wall (corners don't flex)
bump_margin  = 15;   // 0.5

/* [Lid engraving - signature on the inside ceiling of the lid] */
// leave empty for none
engrave_text  = "OXE 2026";
// letter height (mm)
engrave_size  = 5;    // 0.1
// distance from the inside walls to the text (keep it clear of the ceiling fillet)
engrave_inset = 5;    // 0.1
// how deep into the lid ceiling
engrave_depth = 0.6;  // 0.05
engrave_font  = "Liberation Sans:style=Bold";

/* [Divider cards - make_dividers.py packs the holes; part = divider previews a blank card] */
// card is this much narrower than inner_w
divider_gap_w = 3;    // 0.5
// card is this much shorter than inner_h
divider_gap_h = 5;    // 0.5
// card thickness (a multiple of the layer height)
divider_t     = 0.8;  // 0.05
// solid web between neighbouring holes
hole_gap      = 1.5;  // 0.5
// solid border between holes and the card edges
hole_edge     = 4;    // 0.5
// largest hole diameter, as a fraction of the card's smaller side
hole_max_frac = 1;    // 0.05
// smallest hole diameter; packing stops when nothing this big fits
hole_min_d    = 3;    // 0.5
// each hole is a wheel: spokes this wide run from the rim to an inner ring
spoke_w       = 1.5;  // 0.1
// arc length between neighbouring spokes at the rim (at least); spoke count = largest prime that keeps it
spoke_gap     = 10;   // 0.5
// fillet radius where each spoke blends into the rim and the inner ring
spoke_fillet  = 1.5;  // 0.1

/* [Output] */
// box, lid, inlay: the three print files (export_all.sh makes them for every
// preset). inlay = filler for the engraved text, positioned to match the lid
// part, for a second colour. both / assembled / divider are for looking at.
part = "both"; // [both, box, lid, assembled, inlay, divider]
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
ri   = r_in;
L  = inner_l + 2*wall;
W  = inner_w + 2*wall;
H  = inner_h + 2*floor_t;       // total closed height
long_x = inner_l >= inner_w;    // long walls run along X (dots, bed layout)
body_h = H - lid_h;             // height of the box piece (top of its lip)
seam_h = body_h - overlap_h;    // outside seam, where the lid skirt meets the box

assert(search([part], ["both", "box", "lid", "assembled", "inlay", "divider"])[0] != [],
       str("Unknown part \"", part, "\"; use both, box, lid, assembled, inlay or divider"));
assert(divider_gap_w > 0 && divider_gap_h > 0 && divider_t > 0, "Divider gaps and thickness must be > 0");
assert(r_in > 0, "r_in must be > 0");
assert(r_edge > 0 && r_edge < r, "r_edge must be between 0 and the outer corner radius");
assert(H >= 2*r_edge, "Box too short for this edge bevel");
assert(inner_h >= 2*ri, "Inside too short for this radius");
assert(seam_h >= floor_t + ri, "lid_h + overlap_h too tall for this box");
assert(lid_h > floor_t + ri + clearance, "Lid too short above the box's lip");
assert(engrave_depth < floor_t, "Engraving would cut through the lid ceiling");
assert(!bump || bump_d >= PI*bump_h, "bump_d must be at least pi*bump_h (keeps dot slopes <= 45 degrees)");
assert(!bump || bump_gap > 2*clearance, "bump_gap too small; dimples would merge");
assert(bump_arc >= 0, "bump_arc must be >= 0");
assert(bump_fade > 0 && bump_fade <= 1, "bump_fade must be in (0, 1]");
assert(!bump || bump_z - bump_d/2 - clearance > min_bump_seam, "Dots too close to the seam; raise bump_z");
assert(!bump || bump_z + bump_arc + bump_d/2 + clearance < overlap_h,
       "Dots above the lip; lower bump_z / bump_arc or raise overlap_h");
assert(!bump || lip_t - bump_h >= min_skirt_groove,
       "Dimples would leave the lid skirt too thin; lower bump_h or raise lip_t");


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
module cavity() { translate([0, 0, floor_t]) round_box(inner_l, inner_w, inner_h, ri); }
module shell()  { difference() { outer(); cavity(); } }

// Plan outline of the cavity's vertical walls, grown outward by d.
// d = lip_t is the lip's outer face; lip_t + clearance the skirt's inner face.
module cavity_outline(d) { rrect(inner_l + 2*d, inner_w + 2*d, ri + d); }


// ================================================================== snap dots

// Dots along a wall of length len, as [position, lift, scale] triples: an odd
// number (so one sits on the crest) spaced bump_d + bump_gap apart inside the
// end margins (at least one), centered on the wall. With t = 0 at the end dots
// and 1 in the middle (raised cosine): lift = bump_arc * t raises them along
// an arch, scale = bump_fade .. 1 grows them toward the crest.
function dot_positions(len) =
    let(pitch = bump_d + bump_gap,
        nf = max(1, floor((len - 2*bump_margin) / pitch) + 1),
        n = nf % 2 == 1 ? nf : nf - 1,
        half = (n - 1)/2 * pitch)
    [for (k = [0:n-1]) let(x = (k - (n-1)/2) * pitch,
                           t = n == 1 ? 1 : raised_cos(1 - abs(x)/half))
        [x, bump_arc * t, bump_fade + (1 - bump_fade) * t]];

// Snap dots on the outer face of the box lip (g = 0), or the matching dimples
// for the lid skirt (g = clearance), on both long walls.
module bumps(g) {
    len = long_x ? inner_l : inner_w;
    f   = (long_x ? inner_w : inner_l)/2 + lip_t;   // lip outer face (= cavity_outline(lip_t))
    rotate([0, 0, long_x ? 0 : 90])
        for (m = [0, 1], d = dot_positions(len)) mirror([0, m, 0])
            translate([d[0], f, seam_h + bump_z + d[1]]) dot(g, d[2]);
}

// One dot, sticking out in +Y from the plane y = 0, centered at x = z = 0:
// a cosine dome, height = s*bump_h * (1 - raised_cos(d / R)), d = distance from
// the center, R = s*bump_d/2. Zero slope at the rim (smooth blend into the
// wall) and at the top; steepest slope pi*h/d (<= 45 deg, prints without
// support). s scales height and diameter together, so the slopes stay put.
// For the dimple (g > 0) the same dome is lifted by g and grown by g, so it
// keeps ~g clearance and blends into the skirt face.
module dot(g, s = 1) {
    R  = s*bump_d/2 + g;
    n  = dot_steps;
    xs = [for (i = [0:n]) -R + 2*R*i/n];
    dome = function(x, v) 1 - raised_cos(min(1, sqrt(x*x + v*v) / R));
    hs = [for (x = xs) [for (v = xs) g + s*bump_h * dome(x, v)]];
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

// Text cut down into the inside ceiling (print coordinates; the ceiling's
// inner face is at z = floor_t)
module engraving() {
    if (engrave_text != "")
        translate([0, 0, floor_t - engrave_depth])
            linear_extrude(engrave_depth + e)
                engrave_2d();
}

// Positive filler for the engraving: exactly fills the text cavity
// (z = floor_t - engrave_depth to floor_t), for a second filament.
module inlay() {
    if (engrave_text != "")
        translate([0, 0, floor_t - engrave_depth])
            linear_extrude(engrave_depth)
                engrave_2d();
}


// ====================================================================== parts

// Box: the top overlap_h of the wall is thinned on the OUTSIDE, leaving a lip
// (lip_t thick) whose inner face is flush with the cavity. The lid's skirt
// slides down over it, so contents only ever touch the box.
module box() {
    union() {
        difference() {
            intersection() { shell(); below(body_h); }
            translate([0, 0, seam_h])
                linear_extrude(overlap_h + overcut)
                    difference() {
                        square([2*L, 2*W], center = true);
                        cavity_outline(lip_t);
                    }
        }
        if (bump) bumps(0);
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
        if (bump) bumps(clearance);   // matching dimples, grown by clearance
    }
}

// Lid flipped top-down for printing, sitting on z = 0, with the signature
// cut into its inside ceiling
module lid_print() {
    difference() {
        translate([0, 0, H]) rotate([180, 0, 0]) lid();
        engraving();
    }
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

// In F5 preview, show the inlay in place (red) so the colour layout is
// visible. $preview is false for F6 / STL export, so exports stay clean.
module preview_inlay() { if ($preview) color("red") inlay(); }


// =================================================================== dispatch

if (part == "box") box();
else if (part == "lid") { lid_print(); preview_inlay(); }
else if (part == "inlay") inlay();
else if (part == "divider") divider();
else if (part == "assembled") {
    box();
    color("orange", 0.6)
        difference() {
            lid();
            translate([0, 0, H]) rotate([180, 0, 0]) engraving();
        }
}
else {
    box();
    lid_place() { lid_print(); preview_inlay(); }
}
