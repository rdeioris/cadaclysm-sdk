// Structure systems, 2D nesting and mesh silhouettes -- StructureSystem (add_points,
// add_sketch_line, add_edge, add_planes, info, members, tag, source, corner, corners,
// set_corner, bodies, cut_list), nest() and TriangleMesh::silhouette / silhouette_from -- at
// parity with the Python reference's tests test_a_structure_systems_corner_table_matches_a_hand_calculation,
// test_a_structure_systems_butt_square_and_end_cap_rules, test_nesting_packs_rectangles_by_hand_count,
// test_nesting_drops_a_small_part_into_a_hole_and_follows_priority and
// test_a_mesh_silhouette_outlines_a_cube_and_an_open_sheet in test_cadaclysm_blacksmith.py, every
// figure a closed form written out here: a portal frame of SHS 40x40x3 (two 800 columns, a 1500
// beam), 100 x 50 rectangles on a 420 x 220 sheet, the unit cube seen along its long diagonal.
// hollow(h, b, t) is EN 10219's area of a hollow section, 2t(h + b - 2t) - (4 - pi)((2t)^2 - t^2).
// The kernel's own correctness is the kernel's tests' job. Needs the kernel library and a
// license; the exit code is the verdict.
//
//     cadaclysm_structure_nest_silhouette_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <optional>
#include <set>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Frame;
using bs::Profile;
using bs::Solid;
using bs::StructurePlace;
using bs::StructureRule;
using bs::StructureSource;
using bs::Vec3;

static int failures = 0;
static const double PI = 3.14159265358979323846;

static bool check(bool ok, const std::string& what) {
    if (ok) return true;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
    return false;
}

static std::string num(double v) {
    char buf[64];
    std::snprintf(buf, sizeof buf, "%.17g", v);
    return buf;
}

static bool near(double got, double want, double rel) { return std::fabs(got - want) <= rel * std::fabs(want); }
static bool close_to(double got, double want, double abs) { return std::fabs(got - want) <= abs; }
static bool same_point(const Vec3& a, const Vec3& b, double abs) {
    return close_to(a[0], b[0], abs) && close_to(a[1], b[1], abs) && close_to(a[2], b[2], abs);
}

template <class T>
static T must(Result<T> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
}

static void must_do(Result<void> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
}

// The call must have been refused with a message starting `prefix`.
template <class T>
static void refused(const Result<T>& r, const std::string& prefix, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& got = r.error().message;
    check(got.compare(0, prefix.size(), prefix) == 0, what + ": refused with \"" + got + "\", wanted \"" + prefix + "...\"");
}

static double hollow(double h, double b, double t) { return 2 * t * (h + b - 2 * t) - (4 - PI) * ((2 * t) * (2 * t) - t * t); }

static double volume(const Solid& s) { return must(s.mass(), "mass").volume; }

static const char* rule_name(StructureRule r) {
    switch (r) {
        case StructureRule::open: return "open";
        case StructureRule::miter: return "miter";
        case StructureRule::butt: return "butt";
        case StructureRule::square: return "square";
        case StructureRule::end_cap: return "end_cap";
    }
    return "?";
}

// A portal frame of SHS 40x40x3, each member given a different way: the left column by two
// points, the beam by a sketch line laid in the XZ plane, the right column along a block's
// vertical edge at (1500, 0).
static bs::StructureSystem portal_system() {
    Profile shs = must(Profile::section("SHS 40x40x3"), "section SHS");
    bs::StructureSystem s = must(bs::StructureSystem::make(), "StructureSystem::make");
    std::uint32_t column = must(s.add_points(shs, {0, 0, 0}, {0, 0, 800}, bs::WeldAnchor::centre, {0.0, 0.0}, 0.0, false,
                                             Vec3{0, 1, 0}, std::string("column")),
                                "add_points column");
    check(column == 0, "the column is member " + std::to_string(column) + ", not 0");
    bs::Sketch sk = must(bs::Sketch::create(), "Sketch::create");
    std::uint32_t a = must(sk.add_point(0, 800), "add_point");
    std::uint32_t b = must(sk.add_point(1500, 800), "add_point");
    std::uint32_t line = must(sk.add_line(a, b), "add_line");
    // The sketch point (u, v) at (u, 0, v).
    Frame xz = must(Frame::of({0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0}), "Frame xz");
    std::uint32_t beam = must(s.add_sketch_line(shs, sk, line, xz, bs::WeldAnchor::centre, {0.0, 0.0}, 0.0, false, std::nullopt,
                                                std::string("beam")),
                              "add_sketch_line beam");
    check(beam == 1, "the beam is member " + std::to_string(beam) + ", not 1");
    Frame at = must(Frame::of({1495, 5, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1}), "Frame block");
    Solid block = must(Solid::extrude(must(Profile::rect(10, 10), "rect"), at, 800), "extrude block");
    std::optional<std::uint32_t> edge;
    for (const bs::Edge& e : must(block.edge_rows(), "edges")) {
        if (!e.is_line() || e.segments.empty()) continue;
        const Vec3& p = e.segments[0][0];
        const Vec3& q = e.segments[0][1];
        bool up = same_point(p, {1500, 0, 0}, 1e-9) && same_point(q, {1500, 0, 800}, 1e-9);
        bool down = same_point(q, {1500, 0, 0}, 1e-9) && same_point(p, {1500, 0, 800}, 1e-9);
        if (up || down) edge = e.index;
    }
    if (!check(edge.has_value(), "the block has a vertical edge at (1500, 0)")) std::exit(1);
    std::uint32_t right = must(s.add_edge(shs, block, *edge, bs::WeldAnchor::centre, {0.0, 0.0}, 0.0, false, Vec3{0, 1, 0},
                                          std::string("column")),
                               "add_edge column");
    check(right == 2, "the right column is member " + std::to_string(right) + ", not 2");
    return s;
}

static std::uint32_t corner_at(const bs::StructureSystem& s, const Vec3& point) {
    std::vector<bs::StructureCorner> corners = must(s.corners(), "corners");
    for (std::uint32_t i = 0; i < corners.size(); ++i) {
        if (same_point(corners[i].point, point, 1e-9)) return i;
    }
    check(false, "no corner at (" + num(point[0]) + ", " + num(point[1]) + ", " + num(point[2]) + ")");
    std::exit(1);
}

// 1: a_structure_systems_corner_table_matches_a_hand_calculation
static void a_structure_systems_corner_table_matches_a_hand_calculation() {
    bs::StructureSystem s = portal_system();
    check(s.member_count() == 3, "3 members, not " + std::to_string(s.member_count()));
    const StructureSource sources[3] = {StructureSource::points, StructureSource::sketch_line, StructureSource::edge};
    const char* tags[3] = {"column", "beam", "column"};
    for (std::uint32_t i = 0; i < 3; ++i) {
        check(must(s.source(i), "source") == sources[i], "member " + std::to_string(i) + "'s source");
        std::string t = must(s.tag(i), "tag");
        check(t == tags[i], "member " + std::to_string(i) + "'s tag \"" + t + "\", not \"" + tags[i] + "\"");
    }
    std::vector<bs::StructureCorner> corners = must(s.corners(), "corners");
    // Two free feet (open) and two knees where two ends meet (mitred).
    std::vector<std::string> rules;
    for (const bs::StructureCorner& c : corners) rules.push_back(rule_name(c.rule));
    std::sort(rules.begin(), rules.end());
    check(rules == std::vector<std::string>({"miter", "miter", "open", "open"}), "the rules are two miters and two opens");
    bs::StructureCorner knee = corners[corner_at(s, {0, 0, 800})];
    std::vector<std::pair<std::uint32_t, StructurePlace>> km = knee.members;
    std::sort(km.begin(), km.end());
    check(km == std::vector<std::pair<std::uint32_t, StructurePlace>>({{0, StructurePlace::end}, {1, StructurePlace::start}}),
          "the knee holds member 0's end and member 1's start");
    check(!knee.top && !knee.cap, "a mitred knee has no top and no cap");
    std::vector<bs::Member> m = must(s.members(), "members");
    if (!check(m.size() == 3, "members() has 3 rows")) return;
    // Mitred knees: long point to long point, the span plus half the 40 width at each knee.
    check(close_to(m[0].length, 820, 1e-9) && close_to(m[2].length, 820, 1e-9),
          "the columns are " + num(m[0].length) + " and " + num(m[2].length) + " long, not 820");
    check(close_to(m[1].length, 1540, 1e-9), "the beam is " + num(m[1].length) + " long, not 1540");
    check(close_to(m[1].angles[0], PI / 4, 1e-12) && close_to(m[1].angles[1], PI / 4, 1e-12),
          "the beam's angles " + num(m[1].angles[0]) + ", " + num(m[1].angles[1]) + ", not pi/4");
    check(m[1].group == 1, "each member is its own group");
    // A mitred prism's volume is its section times its centre line.
    double v = volume(must(s.member(1), "member 1"));
    check(near(v, hollow(40, 40, 3) * 1500, 1e-7), "the beam's volume " + num(v) + ", not " + num(hollow(40, 40, 3) * 1500));
    bs::CutList cl = must(s.cut_list(), "cut_list");
    std::vector<std::pair<std::vector<std::uint32_t>, std::string>> groups;
    for (const bs::CutGroup& g : cl.groups) {
        std::vector<std::uint32_t> b = g.bodies;
        std::sort(b.begin(), b.end());
        groups.push_back({b, g.tag});
    }
    std::sort(groups.begin(), groups.end());
    std::vector<std::pair<std::vector<std::uint32_t>, std::string>> want = {{{0, 2}, "column"}, {{1}, "beam"}};
    check(groups == want, "the cut list is {0, 2} column and {1} beam (" + std::to_string(groups.size()) + " groups)");
}

// 2: a_structure_systems_butt_square_and_end_cap_rules
static void a_structure_systems_butt_square_and_end_cap_rules() {
    bs::StructureSystem s = portal_system();
    std::uint32_t knee = corner_at(s, {0, 0, 800});
    std::uint32_t foot = corner_at(s, {0, 0, 0});
    std::uint32_t other = corner_at(s, {1500, 0, 800});
    // The beam on top: it runs on to the column's far face, the column stops under it.
    must_do(s.set_corner(knee, StructureRule::butt, 1u), "set_corner butt");
    std::vector<bs::Member> m = must(s.members(), "members");
    check(close_to(m[0].length, 780, 1e-9), "the butted column is " + num(m[0].length) + " long, not 780");
    check(m[0].rests_on[1] == std::optional<std::uint32_t>(1u), "the column's end rests on member 1");
    check(close_to(m[1].length, 1540, 1e-9) && close_to(m[1].angles[0], 0, 1e-12),
          "the beam is " + num(m[1].length) + " long, start angle " + num(m[1].angles[0]) + ", not 1540 and square");
    bs::StructureCorner k = must(s.corner(knee), "corner knee");
    check(k.rule == StructureRule::butt && k.top == std::optional<std::uint32_t>(1u), "the knee is a butt with member 1 on top");
    // Square at the other knee: both stop square on the corner point.
    must_do(s.set_corner(other, StructureRule::square), "set_corner square");
    double beam = must(s.info(1), "info 1").length;
    double right = must(s.info(2), "info 2").length;
    check(close_to(beam, 1520, 1e-9) && close_to(right, 800, 1e-9), "square: " + num(beam) + " and " + num(right) + ", not 1520 and 800");
    // A 6-thick cap under the left foot: the section's outline (outer radius 6) times 6.
    must_do(s.set_corner(foot, StructureRule::end_cap, std::nullopt, 6.0), "set_corner end_cap");
    bs::StructureCorner f = must(s.corner(foot), "corner foot");
    check(f.cap.has_value() && f.cap->thickness == 6.0 && f.cap->offset == 0.0 && !f.cap->inward && !f.top,
          "the foot's cap is (6, 0, outside)");
    std::vector<Solid> bodies = must(s.bodies(), "bodies");
    if (check(bodies.size() == 4, "4 bodies, not " + std::to_string(bodies.size()))) {
        double cap = volume(bodies[3]);
        double want = 6 * (40 * 40 - (4 - PI) * 36);
        check(near(cap, want, 1e-7), "the cap's volume " + num(cap) + ", not " + num(want));
    }
    bool capped = false;
    for (const bs::CutGroup& g : must(s.cut_list(), "cut_list").groups) {
        if (g.tag == "end cap" && g.bodies == std::vector<std::uint32_t>({3})) capped = true;
    }
    check(capped, "the cut list holds the end cap as body 3");
    // Refusals leave the system as it was.
    refused(s.set_corner(knee, StructureRule::end_cap, std::nullopt, 6.0), "structure_set_corner: ", "an end cap on a knee");
    refused(s.set_corner(foot, StructureRule::miter), "structure_set_corner: ", "a miter on a free end");
    refused(s.add_points(must(Profile::section("SHS 40x40x3"), "section"), {5, 5, 5}, {5, 5, 5}), "structure_add_points: ",
            "a member of no length");
    bs::StructurePlane z = {{0, 0, 0}, {0, 0, 1}};
    bs::StructurePlane z9 = {{0, 0, 9}, {0, 0, -1}};
    refused(s.add_planes(must(Profile::section("SHS 40x40x3"), "section"), z, z9, z, z), "structure_add_planes: ", "two parallel planes");
    check(s.member_count() == 3 && must(s.bodies(), "bodies").size() == 4, "the refusals left 3 members and 4 bodies");
    refused(s.member(7), "structure_member: ", "member 7");
}

// Each placed w x h rectangle (centred on its own origin) as its sheet box: sheet, x0, y0, x1, y1.
static std::vector<std::array<double, 5>> boxes(const std::vector<bs::NestPlacement>& placements, double w, double h) {
    std::vector<std::array<double, 5>> out;
    for (const bs::NestPlacement& p : placements) {
        const std::array<double, 6>& t = p.transform;
        double x0 = 1e300, y0 = 1e300, x1 = -1e300, y1 = -1e300;
        for (double x : {-w / 2, w / 2}) {
            for (double y : {-h / 2, h / 2}) {
                double sx = t[0] * x + t[1] * y + t[2];
                double sy = t[3] * x + t[4] * y + t[5];
                x0 = (std::min)(x0, sx);
                y0 = (std::min)(y0, sy);
                x1 = (std::max)(x1, sx);
                y1 = (std::max)(y1, sy);
            }
        }
        out.push_back({static_cast<double>(p.sheet), x0, y0, x1, y1});
    }
    return out;
}

// Two sheet boxes at least `gap` apart along x or y (or on different sheets).
static bool apart(const std::array<double, 5>& a, const std::array<double, 5>& b, double gap) {
    return a[0] != b[0] || a[3] <= b[1] - gap + 1e-9 || b[3] <= a[1] - gap + 1e-9 || a[4] <= b[2] - gap + 1e-9 || b[4] <= a[2] - gap + 1e-9;
}

// 3: nesting_packs_rectangles_by_hand_count
static void nesting_packs_rectangles_by_hand_count() {
    Profile rect = must(Profile::rect(100, 50), "rect");
    bs::NestOptions one;
    one.quantities = {20};
    one.max_sheets = 1;
    one.rotations = 1;
    one.resolution = 1.0;
    // On a grid of 1, a 100 x 50 part takes 101 x 51 cells: four across 420, four up 220.
    bs::Nest n = must(bs::nest({rect}, 420, 220, one), "nest");
    check(n.placements.size() == 16 && n.sheets == 1, std::to_string(n.placements.size()) + " placed on " + std::to_string(n.sheets) + " sheets");
    std::vector<std::array<std::uint32_t, 2>> left = {{0, 16}, {0, 17}, {0, 18}, {0, 19}};
    check(n.unplaced == left, "copies 16..19 are unplaced");
    double want = 16.0 * 5000.0 / (420.0 * 220.0);
    check(near(n.utilisation, want, 1e-9), "utilisation " + num(n.utilisation) + ", not " + num(want));
    check(n.sheet_utilisation.size() == 1 && near(n.sheet_utilisation[0], n.utilisation, 1e-12), "the one sheet's utilisation is the whole's");
    std::vector<std::array<double, 5>> bx = boxes(n.placements, 100, 50);
    for (const std::array<double, 5>& b : bx) {
        check(b[0] == 0 && b[1] >= -1e-9 && b[2] >= -1e-9 && b[3] <= 420 + 1e-9 && b[4] <= 220 + 1e-9, "a box inside the sheet");
    }
    for (std::size_t i = 0; i < bx.size(); ++i) {
        for (std::size_t j = 0; j < i; ++j) check(apart(bx[i], bx[j], 0), "boxes " + std::to_string(i) + " and " + std::to_string(j) + " overlap");
    }
    // The same answer every run.
    check(must(bs::nest({rect}, 420, 220, one), "nest again") == n, "the same answer twice");
    // Spacing and margin: with 10 apart and 10 in, three fit across, three up.
    bs::NestOptions spaced = one;
    spaced.spacing = 10;
    spaced.margin = 10;
    bs::Nest sp = must(bs::nest({rect}, 420, 220, spaced), "nest spaced");
    check(sp.placements.size() == 9, std::to_string(sp.placements.size()) + " placed spaced, not 9");
    bx = boxes(sp.placements, 100, 50);
    for (const std::array<double, 5>& b : bx) {
        check(b[1] >= 10 - 1e-9 && b[2] >= 10 - 1e-9 && b[3] <= 410 + 1e-9 && b[4] <= 210 + 1e-9, "a spaced box inside the margin");
    }
    for (std::size_t i = 0; i < bx.size(); ++i) {
        for (std::size_t j = 0; j < i; ++j) check(apart(bx[i], bx[j], 10), "spaced boxes " + std::to_string(i) + " and " + std::to_string(j) + " too near");
    }
    // No sheet limit: the rest open a second sheet.
    bs::NestOptions open = one;
    open.max_sheets = 0;
    bs::Nest two = must(bs::nest({rect}, 420, 220, open), "nest unlimited");
    check(two.sheets == 2 && two.unplaced.empty() && two.placements.size() == 20,
          "unlimited: " + std::to_string(two.placements.size()) + " placed on " + std::to_string(two.sheets) + " sheets");
}

// 4: nesting_drops_a_small_part_into_a_hole_and_follows_priority
static void nesting_drops_a_small_part_into_a_hole_and_follows_priority() {
    Profile ring = must(must(Profile::rect(200, 200), "rect").with_hole(must(Profile::rect(150, 150), "rect")), "with_hole");
    Profile square = must(Profile::rect(40, 40), "rect");
    bs::NestOptions o;
    o.max_sheets = 1;
    o.rotations = 1;
    o.resolution = 1.0;
    // A 205 sheet holds the ring alone; the square fits only in its hole.
    bs::Nest n = must(bs::nest({square, ring}, 205, 205, o), "nest ring");
    if (check(n.placements.size() == 2 && n.unplaced.empty(), "both parts placed")) {
        check(n.placements[0].part == 1 && n.placements[1].part == 0, "the larger ring first");
        const std::array<double, 6>& r = n.placements[0].transform;
        const std::array<double, 6>& q = n.placements[1].transform;
        check(std::fabs(q[2] - r[2]) <= 55 + 1e-9 && std::fabs(q[5] - r[5]) <= 55 + 1e-9, "the square sits in the ring's hole");
    }
    // Priority before area: the square first, and the ring no longer fits.
    bs::NestOptions first = o;
    first.priorities = {1, 0};
    bs::Nest pf = must(bs::nest({square, ring}, 205, 205, first), "nest priority");
    std::vector<std::array<std::uint32_t, 2>> left = {{1, 0}};
    check(!pf.placements.empty() && pf.placements[0].part == 0 && pf.unplaced == left, "the square first, the ring unplaced");
    bs::NestOptions none;
    none.rotations = 0;
    refused(bs::nest({square}, 100, 100, none), "nest: ", "rotations 0");
    bs::NestOptions wide;
    wide.margin = 60;
    refused(bs::nest({square}, 100, 100, wide), "nest: ", "a margin leaving no room");
    bs::NestOptions two;
    two.quantities = {1, 2};
    refused(bs::nest({square}, 100, 100, two), "nest: ", "two quantities for one profile");
}

// 5: a_mesh_silhouette_outlines_a_cube_and_an_open_sheet
static void a_mesh_silhouette_outlines_a_cube_and_an_open_sheet() {
    std::vector<Vec3> corners;
    for (double x : {0.0, 1.0}) {
        for (double y : {0.0, 1.0}) {
            for (double z : {0.0, 1.0}) corners.push_back({x, y, z});
        }
    }
    std::vector<std::array<std::uint32_t, 3>> triangles = {{0, 1, 3}, {0, 3, 2}, {4, 6, 7}, {4, 7, 5}, {0, 4, 5}, {0, 5, 1},
                                                           {2, 3, 7}, {2, 7, 6}, {0, 2, 6}, {0, 6, 4}, {1, 5, 7}, {1, 7, 3}};
    bs::TriangleMesh cube = must(bs::TriangleMesh::make(corners, triangles), "cube mesh");
    // Along the long diagonal: the hexagon through the six corners off the diagonal.
    std::vector<bs::Silhouette> rings = must(cube.silhouette({1, 1, 1}), "silhouette (1, 1, 1)");
    if (check(rings.size() == 1 && rings[0].closed, "one closed ring along (1, 1, 1)")) {
        const std::vector<Vec3>& pts = rings[0].points;
        if (check(pts.size() == 7 && pts.front() == pts.back(), std::to_string(pts.size()) + " points, first repeated")) {
            std::set<Vec3> got(pts.begin(), pts.end());
            std::set<Vec3> want(corners.begin(), corners.end());
            want.erase(Vec3{0, 0, 0});
            want.erase(Vec3{1, 1, 1});
            check(got == want, "the ring passes the six corners off the diagonal");
        }
        check(must(rings[0].curve.control_points(), "control_points") == pts, "the curve runs through the points");
        check(rings[0].curve.degree() == 1, "the curve is degree 1");
    }
    // Projected onto the plane through the origin square to the view: a regular hexagon of
    // circumradius sqrt(2/3).
    std::vector<bs::Silhouette> flat = must(cube.silhouette({1, 1, 1}, true, std::pair<Vec3, Vec3>({0, 0, 0}, {1, 1, 1})), "silhouette onto a plane");
    if (check(flat.size() == 1, "one projected ring")) {
        for (const Vec3& p : flat[0].points) {
            check(close_to(p[0] + p[1] + p[2], 0, 1e-12), "a projected point on the plane");
            check(close_to(std::sqrt(p[0] * p[0] + p[1] * p[1] + p[2] * p[2]), std::sqrt(2.0 / 3.0), 1e-12), "a projected point at sqrt(2/3)");
        }
    }
    // From an eye above the top face: the top square (the sides lean away).
    std::vector<bs::Silhouette> top = must(cube.silhouette_from({0.5, 0.5, 10}), "silhouette_from");
    if (check(top.size() == 1, "one ring from above")) {
        for (const Vec3& p : top[0].points) check(p[2] == 1.0, "a point of the top square");
    }
    // An open sheet (one square, two triangles) seen face on: its rim, or nothing without it.
    bs::TriangleMesh sheet = must(bs::TriangleMesh::make({{0, 0, 0}, {1, 0, 0}, {1, 1, 0}, {0, 1, 0}}, {{0, 1, 2}, {0, 2, 3}}), "sheet mesh");
    std::vector<bs::Silhouette> rim = must(sheet.silhouette({0, 0, -1}), "silhouette sheet");
    check(rim.size() == 1 && rim[0].closed && rim[0].points.size() == 5, "the sheet's rim is one closed ring of 5 points");
    check(must(sheet.silhouette({0, 0, -1}, false), "silhouette sheet no boundary").empty(), "no rim without the boundary");
    refused(cube.silhouette({0, 0, 0}), "mesh_silhouette: ", "a zero direction");
    refused(cube.silhouette({1, 0, 0}, true, std::pair<Vec3, Vec3>({0, 0, 0}, {0, 0, 1})), "mesh_silhouette: ", "a view in the plane");
}

int main(int argc, char** argv) {
    if (argc > 1) must_do(bs::license(argv[1]), "license");
    a_structure_systems_corner_table_matches_a_hand_calculation();
    a_structure_systems_butt_square_and_end_cap_rules();
    nesting_packs_rectangles_by_hand_count();
    nesting_drops_a_small_part_into_a_hole_and_follows_priority();
    a_mesh_silhouette_outlines_a_cube_and_an_open_sheet();
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("structure_nest_silhouette: ok\n");
    return 0;
}
