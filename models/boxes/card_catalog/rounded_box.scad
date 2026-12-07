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
// outer radius of the top/bottom edges (bed side when printing)
r_edge    = 1.5;  // 0.1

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

/* [Snap bump - click when the lid seats] */
// bump on the box tongue + matching groove in the lid skirt
bump       = true;
// how far the bump sticks out from the tongue (overlap with skirt = bump_h - clearance)
bump_h     = 0.5;  // 0.05
// bump height along the wall, at its base (cosine hill; >= 3.2 * bump_h keeps slopes <= 45 degrees)
bump_w     = 2;    // 0.1
// bump center height above the outside seam
bump_z     = 2;    // 0.1
// bump length as a fraction of each wall (centered; corners don't flex)
bump_frac  = 0.4;  // 0.05
// length of each rounded end, as a multiple of bump_w (0.75 -> 1.5 mm at bump_w 2),
// so the ends keep the same plan shape relative to the bump's width
bump_taper_k = 0.75;  // 0.05
// also put bumps on the short walls
bump_short = false;

/* [Floor ridges - keep envelopes from sliding] */
ridges      = true;
// peak-to-trough height (mm)
ridge_h     = 0.5;  // 0.1
// wavelength: distance from one peak to the next (mm); ridges run parallel to the short side
ridge_pitch = 5;    // 0.1

/* [Bottom engraving] */
// leave empty for none
engrave_text  = "OXE 2026";
// letter height (mm)
engrave_size  = 6;    // 0.1
// distance from the outer edges to the text (keep it past r_edge, and clear of the r corner)
engrave_inset = 6;    // 0.1
// how deep into the floor
engrave_depth = 0.6;  // 0.05
engrave_font  = "Liberation Sans:style=Bold";

/* [Output] */
// inlay = solid filler for the engraved text, same coordinates as box/both,
// for printing the signature in a second colour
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
bump_taper = bump_taper_k * bump_w;   // length of each rounded bump end

assert(search([part], ["both", "box", "lid", "assembled", "inlay"])[0] != [],
       str("Unknown part \"", part, "\"; use both, box, lid, assembled or inlay"));
assert(r_edge > 0 && r_edge <= r, "r_edge must be between 0 and r");
assert(H >= 2*r_edge, "Box too short for this edge radius");
assert(inner_h >= 2*ri, "Inside too short for this radius");
assert(seam_h >= floor_t + ri, "lid_h + overlap_h too tall for this box");
assert(lid_h > floor_t + ri + clearance, "Lid too short above the box's tongue");
assert(engrave_depth < floor_t, "Engraving would cut through the floor");
assert(wall - tongue_t - clearance >= min_skirt,
       "Tongue + clearance leave the lid skirt too thin; increase wall or reduce tongue_t");
assert(!bump || bump_w >= PI*bump_h, "bump_w must be at least pi*bump_h (keeps bump slopes <= 45 degrees)");
assert(!bump || bump_frac * max(inner_l, inner_w) > 2*bump_taper,
       "Bump too short for its rounded ends; raise bump_frac or lower bump_taper_k");
assert(!bump || !bump_short || bump_frac * min(inner_l, inner_w) > 2*bump_taper,
       "Short-wall bumps too short for their rounded ends");
assert(!bump || bump_z - bump_w/2 - clearance > min_bump_seam, "Bump too close to the seam; raise bump_z");
assert(!bump || bump_z + bump_w/2 + clearance < overlap_h, "Bump above the tongue; lower bump_z or raise overlap_h");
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

module outer()  { rbox2(L, W, H, r, r_edge); }
module cavity() { translate([0, 0, floor_t]) rbox2(inner_l, inner_w, inner_h, ri, ri); }
module shell()  { difference() { outer(); cavity(); } }

// Plan outline of the cavity's vertical walls, grown outward by d.
// d = tongue_t is the tongue's outer face; tongue_t + clearance the skirt's inner face.
module cavity_outline(d) { rrect(inner_l + 2*d, inner_w + 2*d, ri + d); }


// =================================================================== features

// Sine-wave ridges on the inside floor, running parallel to the short side
// of the box, so envelope bottom edges settle into the troughs. A trough
// sits at the center so the pattern is symmetric. Clipped to the cavity so
// the ridges follow the rounded floor edges.
module floor_ridges() {
    long  = max(inner_l, inner_w);
    short = min(inner_l, inner_w);
    n     = ceil(long / (ridge_pitch / wave_steps));
    prof  = concat(
        [[-long/2, -overcut]],
        [for (i = [0:n]) let(x = -long/2 + i*long/n)
            [x, ridge_h * raised_cos(2 * x / ridge_pitch)]],
        [[long/2, -overcut]]);
    intersection() {
        translate([0, 0, -e]) cavity();
        translate([0, 0, floor_t])
            rotate([0, 0, long_x ? 0 : 90])
                rotate([90, 0, 0])
                    linear_extrude(short + overcut, center = true)
                        polygon(prof);
    }
}

// Snap bumps on the outer face of the box tongue (g = 0), or the matching
// grooves for the lid skirt (g = clearance). Short segments centered on the
// long walls (and optionally the short walls), where the skirt can flex.
module bumps(g) {
    z = seam_h + bump_z;
    fx = inner_l/2 + tongue_t;              // tongue outer faces (= cavity_outline(tongue_t))
    fy = inner_w/2 + tongue_t;
    lx = bump_frac * inner_l;               // segment on the walls along X
    ly = bump_frac * inner_w;               // segment on the walls along Y
    along_x = long_x || bump_short;
    along_y = !long_x || bump_short;
    if (along_x)
        for (m = [0, 1]) mirror([0, m, 0])
            translate([0, fy, z]) bump_segment(lx, g);
    if (along_y)
        for (m = [0, 1]) mirror([m, 0, 0])
            rotate([0, 0, -90])
                translate([0, fx, z]) bump_segment(ly, g);
}

// One bump segment along X, sticking out in +Y, centered at z = 0.
// Surface height = bump_h * hill(z) * taper(x):
//   hill  = raised cosine across the bump; leaves the wall with zero slope
//           (smooth blend), steepest slope pi*h/w (<= 45 deg, no supports).
//   taper = raised cosine over bump_taper at each end, so the ends round off
//           smoothly into the wall instead of stopping abruptly.
// For the groove (g > 0) the same surface is lifted by g and grown by g in
// width/length, so it keeps ~g clearance and blends into the skirt face.
module bump_segment(seg_len, g) {
    w  = bump_w + 2*g;
    hl = (seg_len + 2*g) / 2;          // half length
    tp = bump_taper + g;
    nv = wave_steps;                   // samples across (the hill is one wave)
    nt = ceil(wave_steps / 2);         // samples per rounded end (half a wave)
    xs = concat([for (k = [0:nt]) -hl + tp*k/nt],
                [for (k = [0:nt]) hl - tp + tp*k/nt]);
    vs = [for (j = [0:nv]) -w/2 + w*j/nv];
    hill  = function(v) 1 - raised_cos(2 * v / w);
    taper = function(x) raised_cos(min(1, (hl - abs(x)) / tp));
    hs = [for (x = xs) [for (v = vs) g + bump_h * hill(v) * taper(x)]];
    heightfield_solid(xs, vs, hs, -bump_back);
}

// 2D text for the bottom engraving, in the bottom-right corner as seen when
// the box is turned over: laid out in that upside-down view, then mirrored
// into model coordinates.
module engrave_2d() {
    mirror([1, 0, 0])
        translate([L/2 - engrave_inset, -W/2 + engrave_inset])
            text(engrave_text, size = engrave_size, font = engrave_font,
                 halign = "right", valign = "bottom");
}

// Text cut into the outside bottom
module engraving() {
    if (engrave_text != "")
        translate([0, 0, -e])
            linear_extrude(engrave_depth + e)
                engrave_2d();
}

// Positive filler for the engraving: exactly fills the text cavity
// (z = 0 to engrave_depth), for a second filament.
module inlay() {
    if (engrave_text != "")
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
            engraving();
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

// Lid flipped top-down for printing, sitting on z = 0
module lid_print() {
    translate([0, 0, H]) rotate([180, 0, 0]) lid();
}

// In F5 preview, show the inlay in place (red) so the colour layout is
// visible. $preview is false for F6 / STL export, so exports stay clean.
module preview_inlay() { if ($preview) color("red") inlay(); }


// =================================================================== dispatch

if (part == "box") { box(); preview_inlay(); }
else if (part == "lid") lid_print();
else if (part == "inlay") inlay();
else if (part == "assembled") { box(); preview_inlay(); color("orange", 0.6) lid(); }
else {
    box();
    preview_inlay();
    // put the lid beside the box's long side, for a squarer footprint
    translate(long_x ? [0, W + gap, 0] : [L + gap, 0, 0]) lid_print();
}
