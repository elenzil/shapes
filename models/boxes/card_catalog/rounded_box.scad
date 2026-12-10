// Parametric rounded box with slip-on lid, for FDM printing
// Open in OpenSCAD, change values in the Customizer (Window > Customizer),
// press F6 to render, then File > Export > STL.

/* [Inside size (mm) - usable space with lid on] */
inner_l = 140;    // 0.1
inner_w = 91;     // 0.1
inner_h = 140;    // 0.1

/* [Walls] */
// side wall thickness
wall      = 2.4;  // 0.1
// floor thickness (also lid top thickness)
floor_t   = 2;    // 0.1
// outer radius of the vertical (wall) corners
r         = 4;    // 0.1
// size of the top/bottom edge round or bevel (bed side when printing)
r_edge    = 1.5;  // 0.1
// 45-degree bevel (size r_edge) on the top/bottom edges instead of a round:
// no near-flat overhang at the bed, and it hides elephant's foot
bevel     = true;

/* [Lid] */
// closed height minus box height (box piece = H - lid_h tall)
lid_h     = 32;   // 0.1
// overlap: how far the lid's skirt reaches down over the box's tongue
overlap_h = 20;   // 0.1
// thickness of the box's tongue (inner part of the wall)
tongue_t  = 1;    // 0.05
// gap at each wall between tongue and lid skirt (taken from the skirt); raise if too tight
clearance = 0.2;  // 0.05
// thinnest allowed lid skirt (wall - tongue_t - clearance)
min_skirt = 0.8;  // 0.05

/* [Snap dots - click when the lid seats] */
// dots on the box tongue + matching dimples in the lid skirt
bump         = true;
// how far the middle dots stick out from the tongue (overlap with skirt = bump_h - clearance)
bump_h       = 0.7;  // 0.05
// middle dot size up/down the wall (cosine dome; >= 3.2 * bump_h keeps slopes <= 45 degrees)
bump_w       = 4;    // 0.1
// middle dot size along the wall; = bump_w for round dots, longer for ovals / short bars
bump_l       = 4;    // 0.1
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
// also put dots on the short walls
bump_short   = false;

/* [Floor ridges - keep envelopes from sliding] */
ridges      = false;
// peak-to-trough height (mm)
ridge_h     = 0.5;  // 0.1
// wavelength: distance from one peak to the next (mm); ridges run parallel to the short side
ridge_pitch = 5;    // 0.1
// how far up the long walls the ridges climb, measured from the floor (0 = floor only)
ridge_up    = 0;    // 0.5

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

/* [Output] */
// inlay = solid filler for the engraved text, in the same place as the lid
// part (load lid + inlay together), for a second colour. Export box, lid and
// inlay separately: the lid wants ironing, the ridged box doesn't
part = "both"; // [both, box, lid, assembled, inlay]
// spacing between parts on the bed
gap  = 10;     // 0.5

/* [Quality - higher is smoother but slower] */
// segments per full circle (corners, edges, text)
smooth      = 80;  // 1
// smoothness of the wavy curves (floor ridges, snap bumps): points per wave
wave_steps  = 40;  // 1

/* [Hidden] */
// Fixed constants
e         = 0.01;  // tiny overlap so coincident faces fuse / cut cleanly
overcut   = 1;     // how far cutting and clipping tools reach past what they cut
bump_back = 0.5;   // bump solids reach this far into the tongue, so they fuse
min_ri    = 0.5;   // smallest inner corner radius (when r - wall gets tiny)
min_skirt_groove = 0.4;  // thinnest lid skirt left behind a bump groove
min_bump_seam    = 0.5;  // least solid skirt between the seam and a bump groove

// Derived dimensions
$fn = smooth;
L  = inner_l + 2*wall;
W  = inner_w + 2*wall;
H  = inner_h + 2*floor_t;       // total closed height
ri = max(r - wall, min_ri);     // inner corner radius
long_x = inner_l >= inner_w;    // long walls run along X (ridges, bumps, bed layout)
body_h = H - lid_h;             // height of the box piece (top of its tongue)
seam_h = body_h - overlap_h;    // outside seam, where the lid skirt meets the box

assert(search([part], ["both", "box", "lid", "assembled", "inlay"])[0] != [],
       str("Unknown part \"", part, "\"; use both, box, lid, assembled or inlay"));
assert(r_edge > 0 && r_edge <= r, "r_edge must be between 0 and r");
assert(H >= 2*r_edge, "Box too short for this edge radius");
assert(inner_h >= 2*ri, "Inside too short for this radius");
assert(seam_h >= floor_t + ri, "lid_h + overlap_h too tall for this box");
assert(lid_h > floor_t + ri + clearance, "Lid too short above the box's tongue");
assert(!ridges || ridge_up == 0 || ridge_up >= ri + 1,
       "ridge_up must be 0 (floor only) or at least 1 mm above the floor fillet (ri)");
assert(engrave_depth < floor_t, "Engraving would cut through the lid ceiling");
assert(wall - tongue_t - clearance >= min_skirt,
       "Tongue + clearance leave the lid skirt too thin; increase wall or reduce tongue_t");
assert(!bump || bump_w >= PI*bump_h, "bump_w must be at least pi*bump_h (keeps bump slopes <= 45 degrees)");
assert(!bump || bump_l >= bump_w, "bump_l must be at least bump_w (bump_l = bump_w is a round dot)");
assert(!bump || bump_gap > 2*clearance, "bump_gap too small; dimples would merge");
assert(bump_arc >= 0, "bump_arc must be >= 0");
assert(bump_fade > 0 && bump_fade <= 1, "bump_fade must be in (0, 1]");
assert(!bump || bump_z - bump_w/2 - clearance > min_bump_seam, "Bump too close to the seam; raise bump_z");
assert(!bump || bump_z + bump_arc + bump_w/2 + clearance < overlap_h,
       "Bump above the tongue; lower bump_z / bump_arc or raise overlap_h");
assert(!bump || wall - tongue_t - clearance - bump_h > min_skirt_groove,
       "Groove would leave the lid skirt too thin; lower bump_h");


// ============================================================ generic helpers

// Smooth 0 -> 1 ramp for t in [0, 1]: zero slope at both ends.
function raised_cos(t) = (1 - cos(180 * t)) / 2;

// 2D rounded rectangle, centered
module rrect(l, w, rr) {
    rr2 = max(rr, e);
    offset(r = rr2) square([l - 2*rr2, w - 2*rr2], center = true);
}

// Solid box (z from 0 to h) with plan-view corner radius rc and top/bottom
// edge radius re: hull of 8 torus-like corner rings, each rc wide in plan and
// re in section. rc == re gives spheres, i.e. fully rounded edges.
// Rounded-corner box (plan corner radius rc) with its top and bottom edges
// cut by a 45-degree bevel of size c; the bevel wraps the corners as a cone.
module bbox(l, w, h, rc, c) {
    hull() {
        translate([0, 0, c]) linear_extrude(h - 2*c) rrect(l, w, rc);
        linear_extrude(h) rrect(l - 2*c, w - 2*c, rc - c);
    }
}

module rbox2(l, w, h, rc, re) {
    hull()
        for (x = [-1, 1], y = [-1, 1], z = [re, h - re])
            translate([x*(l/2 - rc), y*(w/2 - rc), z])
                rotate_extrude()
                    intersection() {
                        translate([rc - re, 0]) circle(re);
                        translate([0, -re]) square([rc, 2*re]);  // keep x >= 0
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

module outer()  { if (bevel) bbox(L, W, H, r, r_edge); else rbox2(L, W, H, r, r_edge); }
module cavity() { translate([0, 0, floor_t]) rbox2(inner_l, inner_w, inner_h, ri, ri); }
module shell()  { difference() { outer(); cavity(); } }

// Plan outline of the cavity's vertical walls, grown outward by d.
// d = tongue_t is the tongue's outer face; tongue_t + clearance the skirt's inner face.
module cavity_outline(d) { rrect(inner_l + 2*d, inner_w + 2*d, ri + d); }


// =================================================================== features

// Sine-wave ridges on the inside floor, running parallel to the short side
// of the box, so envelope bottom edges settle into the troughs. A trough
// sits at the center so the pattern is symmetric. With ridge_up > 0 each
// ridge bends around the floor fillet and climbs the long walls, fading out
// at ridge_up above the floor.
module floor_ridges() {
    long  = max(inner_l, inner_w);
    short = min(inner_l, inner_w);
    n     = ceil(long / (ridge_pitch / wave_steps));
    xs    = [for (i = [0:n]) -long/2 + i*long/n];
    rh    = function(x) ridge_h * raised_cos(2 * x / ridge_pitch);
    up    = ridge_up > 0;
    run   = up ? short - 2*ri : short + overcut;   // floor run (between the fillets)
    wl    = ridge_up - ri;                         // climb on the vertical wall
    tp    = wl / 2;                                // ...fading out over its top half
    nw    = max(4, ceil(wl / (ridge_pitch / wave_steps)));
    vs    = [for (j = [0:nw]) wl * j / nw];
    fade  = function(v) v <= wl - tp ? 1 : 1 - raised_cos((v - (wl - tp)) / tp);
    intersection() {
        ridge_clip();
        rotate([0, 0, long_x ? 0 : 90]) union() {
            // floor: the wave profile, extruded across the flat floor
            translate([0, 0, floor_t]) rotate([90, 0, 0])
                linear_extrude(run, center = true)
                    polygon(concat([[-long/2, -overcut]], [for (x = xs) [x, rh(x)]],
                                   [[long/2, -overcut]]));
            if (up) for (m = [0, 1]) mirror([0, m, 0]) {
                // fillet: the same profile swept 90 degrees around the cavity's
                // bottom-edge fillet (axis along X; local X -> down, Y -> wall)
                translate([0, short/2 - ri, floor_t + ri])
                    multmatrix([[0, 0, 1, 0], [0, 1, 0, 0], [-1, 0, 0, 0]])
                        rotate_extrude(angle = 90)
                            polygon(concat([for (x = xs) [ri - rh(x), x]],
                                           [[ri + overcut, long/2], [ri + overcut, -long/2]]));
                // wall: climbs to ridge_up above the floor, fading out smoothly
                translate([0, short/2, floor_t + ri]) mirror([0, 1, 0])
                    heightfield_solid(xs, vs, [for (x = xs) [for (v = vs) rh(x) * fade(v)]],
                                      -overcut);
            }
        }
    }
}

// Clip for the ridges: the cavity grown by e, so ridge pieces that lie on the
// cavity surface fuse with it and anything poking into the walls is trimmed.
module ridge_clip() {
    translate([0, 0, floor_t - e])
        rbox2(inner_l + 2*e, inner_w + 2*e, inner_h + 2*e, ri + e, ri + e);
}

// Dots along a wall of length len, as [position, lift, scale] triples: an odd
// number (so one sits on the crest) spaced bump_l + bump_gap apart inside the
// end margins (at least one), centered on the wall. With t = 0 at the end dots
// and 1 in the middle (raised cosine): lift = bump_arc * t raises them along
// an arch, scale = bump_fade .. 1 grows them toward the crest.
function dot_positions(len) =
    let(pitch = bump_l + bump_gap,
        nf = max(1, floor((len - 2*bump_margin) / pitch) + 1),
        n = nf % 2 == 1 ? nf : nf - 1,
        half = (n - 1)/2 * pitch)
    [for (k = [0:n-1]) let(x = (k - (n-1)/2) * pitch,
                           t = n == 1 ? 1 : raised_cos(1 - abs(x)/half))
        [x, bump_arc * t, bump_fade + (1 - bump_fade) * t]];

// Snap dots on the outer face of the box tongue (g = 0), or the matching
// dimples for the lid skirt (g = clearance). On the long walls (and optionally
// the short walls); the count scales with wall length via bump_gap.
module bumps(g) {
    z = seam_h + bump_z;
    fx = inner_l/2 + tongue_t;              // tongue outer faces (= cavity_outline(tongue_t))
    fy = inner_w/2 + tongue_t;
    along_x = long_x || bump_short;
    along_y = !long_x || bump_short;
    if (along_x)
        for (m = [0, 1], d = dot_positions(inner_l)) mirror([0, m, 0])
            translate([d[0], fy, z + d[1]]) dot(g, d[2]);
    if (along_y)
        for (m = [0, 1], d = dot_positions(inner_w)) mirror([m, 0, 0])
            rotate([0, 0, -90])
                translate([-d[0], fx, z + d[1]]) dot(g, d[2]);
}

// One dot, sticking out in +Y from the plane y = 0, centered at x = z = 0.
// A cosine dome around a short center line (bump_l - bump_w long, along X):
// height = bump_h * (1 - raised_cos(d / R)), d = distance to that line,
// R = bump_w / 2. Zero slope at the rim (smooth blend into the wall) and at
// the top; steepest slope pi*h/w (<= 45 deg, prints without support).
// For the dimple (g > 0) the same dome is lifted by g and grown by g, so it
// keeps ~g clearance and blends into the skirt face. s scales the dot
// (height, width and length together, so the slopes stay the same).
module dot(g, s = 1) {
    R  = s*bump_w/2 + g;
    hl = s*(bump_l - bump_w)/2;        // half length of the center line
    xe = hl + R;                       // half extent along X
    nv = wave_steps;                   // samples across (the dome is one wave)
    nx = max(nv, ceil(2*xe / (2*R) * nv));
    xs = [for (i = [0:nx]) -xe + 2*xe*i/nx];
    vs = [for (j = [0:nv]) -R + 2*R*j/nv];
    dome = function(x, v) let(dx = max(0, abs(x) - hl), d = sqrt(dx*dx + v*v))
        1 - raised_cos(min(1, d / R));
    hs = [for (x = xs) [for (v = vs) g + s*bump_h * dome(x, v)]];
    heightfield_solid(xs, vs, hs, -bump_back);
}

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

// Box: the top overlap_h of the wall is thinned on the OUTSIDE, leaving a tongue
// (tongue_t thick) whose inner face is flush with the cavity. The lid's skirt
// slides down over it, so contents only ever touch the box.
module box() {
    union() {
        difference() {
            intersection() { shell(); below(body_h); }
            translate([0, 0, seam_h])
                linear_extrude(overlap_h + overcut)
                    difference() {
                        square([2*L, 2*W], center = true);
                        cavity_outline(tongue_t);
                    }
        }
        if (ridges) floor_ridges();
        if (bump) bumps(0);
    }
}

// Lid in its assembled (closed) position. Its wall is thinned on the INSIDE
// from the seam up to just above the box's tongue, forming a skirt that
// slides over the tongue. The rebate is clearance taller than the tongue, so
// the lid seats on the box's outer shoulder at seam_h. Above the rebate the
// lid's inner wall is flush with the box's.
module lid() {
    difference() {
        intersection() { shell(); above(seam_h); }
        translate([0, 0, seam_h - overcut])
            linear_extrude(overcut + overlap_h + clearance)
                cavity_outline(tongue_t + clearance);
        if (bump) bumps(clearance);   // matching groove, grown by clearance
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

// In F5 preview, show the inlay in place (red) so the colour layout is
// visible. $preview is false for F6 / STL export, so exports stay clean.
module preview_inlay() { if ($preview) color("red") inlay(); }


// =================================================================== dispatch

if (part == "box") box();
else if (part == "lid") { lid_print(); preview_inlay(); }
else if (part == "inlay") inlay();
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
