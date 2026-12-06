// Parametric rounded box with slip-on lid, for FDM printing
// Open in OpenSCAD, change values in the Customizer (Window > Customizer),
// press F6 to render, then File > Export > STL.

/* [Inside size (mm) - usable space with lid on] */
inner_l = 80;
inner_w = 60;
inner_h = 40;

/* [Walls] */
wall      = 2;    // side wall thickness
floor_t   = 2;    // floor thickness (also lid top thickness)
r         = 4;    // outer corner/edge radius

/* [Lid] */
lid_h     = 12;   // outer height of the lid piece
lip_h     = 6;    // how far the lid's lip reaches down into the box
lip_t     = 0.9;  // lip thickness; box wall there is wall - lip_t - clearance
clearance = 0.2;  // gap between lip and box wall; raise if too tight
min_rim   = 0.8;  // thinnest allowed box wall where the lip slides in

/* [Floor ridges - keep envelopes from sliding] */
ridges      = true;
ridge_h     = 2;    // peak-to-trough height (mm)
ridge_pitch = 4;    // wavelength (mm); ridges run parallel to the short side

/* [Bottom engraving] */
engrave_text  = "oxe 2026"; // leave empty for none
engrave_size  = 2;    // letter height (mm)
engrave_inset = 6;    // distance from the outer edges to the text (keep > r)
engrave_depth = 0.6;  // how deep into the floor
engrave_font  = "Liberation Sans:style=Bold";

/* [Output] */
part = "both"; // [both, box, lid, assembled]
gap  = 10;     // spacing between parts on the bed

/* [Quality - higher is smoother but slower] */
smooth      = 48;  // segments per full circle (corners, edges, text)
ridge_steps = 16;  // points per ridge wavelength

/* [Hidden] */
$fn = smooth;
L  = inner_l + 2*wall;
W  = inner_w + 2*wall;
H  = inner_h + 2*floor_t;       // total closed height
ri = max(r - wall, 0.5);        // inner corner radius
body_h = H - lid_h;             // height of the box piece
e = 0.01;

assert(H >= 2*r, "Box too short for this radius");
assert(inner_h >= 2*ri, "Inside too short for this radius");
assert(body_h - lip_h >= floor_t + ri, "Lid/lip too tall for this box");
assert(lid_h > floor_t, "Lid must be taller than its top thickness");
assert(engrave_depth < floor_t, "Engraving would cut through the floor");
assert(wall - lip_t - clearance >= min_rim,
       "Lip + clearance leave the box rim too thin; increase wall or reduce lip_t");

// Solid box, every edge and corner rounded with radius rr
module rbox(l, w, h, rr) {
    hull()
        for (x = [-1, 1], y = [-1, 1], z = [rr, h - rr])
            translate([x*(l/2 - rr), y*(w/2 - rr), z]) sphere(rr);
}

// 2D rounded rectangle
module rrect(l, w, rr) {
    rr2 = max(rr, e);
    offset(r = rr2) square([l - 2*rr2, w - 2*rr2], center = true);
}

module outer()  { rbox(L, W, H, r); }
module cavity() { translate([0, 0, floor_t]) rbox(inner_l, inner_w, inner_h, ri); }
module shell()  { difference() { outer(); cavity(); } }

module below(z) { translate([-L, -W, -e]) cube([2*L, 2*W, z + e]); }
module above(z) { translate([-L, -W, z])  cube([2*L, 2*W, H]); }

// Box: top of the wall is thinned on the inside (a rebate) so the lid's lip
// can sit in it flush with the inner wall.
module box() {
    t = lip_t + clearance;
    union() {
        difference() {
            intersection() { shell(); below(body_h); }
            // rebate is clearance deeper than the lip, so the lid seats on the rim
            translate([0, 0, body_h - lip_h - clearance])
                linear_extrude(lip_h + clearance + 1)
                    rrect(inner_l + 2*t, inner_w + 2*t, ri + t);
            engraving();
        }
        if (ridges) floor_ridges();
    }
}

// Sine-wave ridges on the inside floor, running parallel to the short side
// of the box, so envelope bottom edges settle into the troughs. A trough
// sits at the center so the pattern is symmetric. Clipped to the cavity so
// the ridges follow the rounded floor edges.
module floor_ridges() {
    long  = max(inner_l, inner_w);
    short = min(inner_l, inner_w);
    n     = ceil(long / (ridge_pitch / ridge_steps));
    prof  = concat(
        [[-long/2, -1]],
        [for (i = [0:n]) let(x = -long/2 + i*long/n)
            [x, ridge_h/2 * (1 - cos(360 * x / ridge_pitch))]],
        [[long/2, -1]]);
    intersection() {
        translate([0, 0, -e]) cavity();
        translate([0, 0, floor_t])
            rotate([0, 0, inner_l >= inner_w ? 0 : 90])
                rotate([90, 0, 0])
                    linear_extrude(short + 1, center = true)
                        polygon(prof);
    }
}

// Text cut into the outside bottom, in the bottom-right corner as seen
// when the box is turned over. Laid out in that upside-down view, then
// mirrored into model coordinates.
module engraving() {
    if (engrave_text != "")
        translate([0, 0, -e])
            linear_extrude(engrave_depth + e)
                mirror([1, 0, 0])
                    translate([L/2 - engrave_inset, -W/2 + engrave_inset])
                        text(engrave_text, size = engrave_size, font = engrave_font,
                             halign = "right", valign = "bottom");
}

// Lid in its assembled (closed) position. The lip's inner face lines up
// with the box's inner wall, so the inside is smooth when closed.
module lid() {
    union() {
        intersection() { shell(); above(body_h); }
        translate([0, 0, body_h - lip_h])
            linear_extrude(lip_h + e)
                difference() {
                    rrect(inner_l + 2*lip_t, inner_w + 2*lip_t, ri + lip_t);
                    rrect(inner_l, inner_w, ri);
                }
    }
}

// Lid flipped top-down for printing, sitting on z = 0
module lid_print() {
    translate([0, 0, H]) rotate([180, 0, 0]) lid();
}

if (part == "box") box();
else if (part == "lid") lid_print();
else if (part == "assembled") { box(); color("orange", 0.6) lid(); }
else {
    box();
    // put the lid beside the box's long side, for a squarer footprint
    translate(L >= W ? [0, W + gap, 0] : [L + gap, 0, 0]) lid_print();
}
