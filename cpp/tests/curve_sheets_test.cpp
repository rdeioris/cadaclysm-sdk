// Sheets from curves -- loft_curves, sweep_rail, sweep_two_rails, sweep_along, pipe_along, loft_along, edge_surface, network_surface,
// continuity, matched, blend_sides, n_sided_patch, fillet_surfaces, face_blend, hold_line_blend, styled_blend,
// label_blends, reorder_blends, the varying-radius fillet,
// split_by_curve, trim_by_curve, join_sheets, flange, extrude_to, faired, curvature_turns and
// highlight_kink, dome, fill_pattern, hole_series, half_space, point_cloud, edge_deviations, mid_surface, middle_path, contiguous_edges and the intersection queries, with the Continuity, PatchReport, JoinReport, CurvatureTurns and HighlightKink records -- at parity with the Python reference's tests of the same names in
// test_cadaclysm_blacksmith.py. The kernel's own correctness is the kernel's tests' job. Needs the
// kernel library and a license; the exit code is the verdict.
//
//     cadaclysm_curve_sheets_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <optional>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Continuity;
using bs::Drilled;
using bs::FeatureOp;
using bs::Frame;
using bs::HoleReport;
using bs::JoinedSheets;
using bs::Mirrored;
using bs::NurbsCurve;
using bs::NurbsSurface;
using bs::PatchBoundary;
using bs::Pattern;
using bs::Patterned;
using bs::Profile;
using bs::Panels;
using bs::Recessed;
using bs::RibSide;
using bs::Solid;
using bs::Solids;
using bs::SurfaceFillet;
using bs::SymmetryReport;
using bs::Transform;
using bs::Vec3;
using bs::WebSide;

static int failures = 0;
static const double PI = 3.14159265358979323846;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

// A value the test cannot go on without: a refusal here is a failure of the test, not of a check.
template <class T>
static T must(Result<T> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
}

// A refusal check that fails when nothing was refused: the call must have returned an error
// whose text starts with `prefix` and, if given, contains `inside`.
template <class T>
static void refused(const Result<T>& r, const std::string& prefix, const std::string& inside, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& got = r.error().message;
    check(got.compare(0, prefix.size(), prefix) == 0, what + ": refused with \"" + got + "\", wanted it to start \"" + prefix + "\"");
    check(inside.empty() || got.find(inside) != std::string::npos,
          what + ": refused with \"" + got + "\", wanted it to contain \"" + inside + "\"");
}

static std::string num(double v) { return std::to_string(v); }

static NurbsCurve line(const Vec3& a, const Vec3& b) { return must(NurbsCurve::make({a, b}, 1), "line"); }

// The curves as a vector, moved in.
template <class... C>
static std::vector<NurbsCurve> many(C... curves) {
    std::vector<NurbsCurve> out;
    out.reserve(sizeof...(curves));
    (out.push_back(std::move(curves)), ...);
    return out;
}

static double area_of(const Solid& s) { return must(s.mass(), "mass").area; }

static Vec3 cross(const Vec3& a, const Vec3& b) {
    return {a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]};
}

// A `w` by `h` rectangle centred at `origin` in the plane of `x`, `y`, facing `x cross y`.
static Solid rect_sheet(const Vec3& origin, const Vec3& x, const Vec3& y, double w, double h) {
    Frame frame = must(Frame::make(origin, x, y, cross(x, y)), "frame");
    return must(Solid::face(must(Profile::rect(w, h), "rect"), frame), "rect sheet");
}

// The circle of radius `r` about `centre` in its z plane: nine rational quadratic points.
static NurbsCurve exact_circle(const Vec3& centre, double r) {
    double h = std::sqrt(0.5);
    const double ab[9][2] = {{1, 0}, {1, 1}, {0, 1}, {-1, 1}, {-1, 0}, {-1, -1}, {0, -1}, {1, -1}, {1, 0}};
    std::vector<Vec3> points;
    for (int i = 0; i < 9; ++i) points.push_back({centre[0] + r * ab[i][0], centre[1] + r * ab[i][1], centre[2]});
    return must(NurbsCurve::make(points, 2, std::vector<double>{1, h, 1, h, 1, h, 1, h, 1},
                                 std::vector<double>{0, 0, 0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1, 1, 1}),
                "exact circle");
}

static double first_point(const NurbsCurve& c, int axis) {
    std::pair<double, double> d = must(c.domain(), "domain");
    return must(c.point(d.first), "point")[static_cast<std::size_t>(axis)];
}

// 1: surfaces_from_curves_are_sheets
static Result<void> surfaces_from_curves_are_sheets() {
    std::vector<Vec3> c = {{-1, -1, 1}, {1, -1, -1}, {1, 1, 1}, {-1, 1, -1}};
    Solid coons = must(Solid::edge_surface(many(line(c[0], c[1]), line(c[1], c[2]), line(c[2], c[3]), line(c[3], c[0])), 1e-9), "coons");
    check(coons.face_count() == 1 && coons.sheet_error() && *coons.sheet_error() == 0.0, "edge_surface: one face, sheet_error 0");
    Solid loft = must(Solid::loft_curves(many(line({0, 0, 0}, {2, 0, 0}), line({0, 1, 1}, {2, 1, -1}))), "loft");
    check(loft.face_count() == 1 && !loft.sheet_error(), "loft_curves: one face, no sheet_error");
    check(!loft.patch_report(), "loft_curves: no patch_report");
    std::vector<Vec3> ring;
    for (int i = 0; i < 8; ++i) {
        double t = 2 * PI * i / 8;
        ring.push_back({std::cos(t), std::sin(t), 0});
    }
    NurbsCurve circle = must(NurbsCurve::through(ring, 3, true), "circle");
    NurbsCurve rail = line({0, 0, 0}, {0, 0, 4});
    Solid tube = must(Solid::sweep_rail(rail, many(circle), "rmf", std::nullopt, 1e-5), "sweep_rail");
    check(tube.face_count() == 1 && tube.sheet_error() && *tube.sheet_error() >= 0 && *tube.sheet_error() <= 1e-5,
          "sweep_rail: one face, sheet_error within the tolerance");
    Solid upright = must(Solid::sweep_rail(rail, many(circle), "fixed", Vec3{0, 1, 0}, 1e-5), "sweep_rail fixed");
    check(upright.face_count() == 1, "sweep_rail fixed: one face");
    Solid band = must(Solid::sweep_two_rails(line({-1, 0, 0}, {-1, 5, 0}), line({1, 0, 0}, {1, 5, 0}), many(line({-1, 0, 0}, {1, 0, 0})), 1e-6),
                      "sweep_two_rails");
    check(band.face_count() == 1 && band.sheet_error().has_value(), "sweep_two_rails: one face, sheet_error set");
    std::vector<NurbsCurve> us, vs;
    for (double y : {-1.0, 0.2, 1.0}) us.push_back(line({-1, y, -y}, {1, y, y}));
    for (double x : {-1.0, 0.3, 1.0}) vs.push_back(line({x, -1, -x}, {x, 1, x}));
    Solid net = must(Solid::network_surface(us, vs, 1e-9), "network_surface");
    check(net.face_count() == 1 && net.sheet_error() && *net.sheet_error() <= 1e-9, "network_surface: one face, sheet_error within the tolerance");
    // the sheet_error stays through a move
    Solid moved = std::move(net);
    check(moved.sheet_error().has_value(), "sheet_error survives a move");
    // On a rail that bends out of its first plane the rotation-minimising frame and the upright one part.
    NurbsCurve bent = must(NurbsCurve::through({{0, 0, 0}, {0, 1, 2}, {2, 2, 3}, {4, 2, 3.5}}, 3), "bent rail");
    Solid rmf = must(Solid::sweep_rail(bent, many(line({-1, 0, 0}, {1, 0, 0})), "rmf", std::nullopt, 1e-4), "rmf");
    Solid fixed = must(Solid::sweep_rail(bent, many(line({-1, 0, 0}, {1, 0, 0})), "fixed", Vec3{0, 0, 1}, 1e-4), "fixed");
    check(std::fabs(area_of(rmf) - area_of(fixed)) > 0.1, "rmf and fixed part on a bent rail: " + num(area_of(rmf)) + " vs " + num(area_of(fixed)));
    refused(Solid::loft_curves(many(circle)), "loft_curves: ", "", "loft of one section");
    refused(Solid::edge_surface(many(line({0, 0, 0}, {1, 0, 0}))), "edge_surface: ", "", "edge_surface of one curve");
    refused(Solid::network_surface(many(line({0, 0, 0}, {1, 0, 0})), many(line({0, 0, 0}, {0, 1, 0}))), "network_surface: ", "",
            "network_surface of one pair");
    refused(Solid::sweep_rail(rail, many(circle), "twisty"), "sweep_rail: frame is 'rmf' or 'fixed', not 'twisty'", "", "sweep_rail frame");
    refused(Solid::loft_curves({}), "loft_curves: ", "", "loft of no sections");
    return {};
}

// 2: a_curve_trims_a_hole_and_an_island_and_they_join_back
static Result<void> a_curve_trims_a_hole_and_an_island_and_they_join_back() {
    Solid sheet = rect_sheet({0, 0, 0}, {1, 0, 0}, {0, 1, 0}, 20, 20);
    NurbsCurve ring = exact_circle({1, -2, 0}, 5);
    Solid holed = must(sheet.trim_by_curve(ring, "outside", Vec3{0, 0, -1}, 0.01), "hole");
    Solid island = must(sheet.trim_by_curve(ring, "inside", std::nullopt, 0.01), "island");
    check(std::fabs(area_of(island) - 25 * PI) < 1e-6, "island area " + num(area_of(island)));
    check(std::fabs(area_of(holed) - (400 - 25 * PI)) < 1e-6, "holed area " + num(area_of(holed)));
    Solid split = must(sheet.split_by_curve(ring, std::nullopt, 0.01), "split");
    check(split.face_count() == 2, "split_by_curve: two faces");
    JoinedSheets back = must(Solid::join_sheets(Solids{holed, island}), "join back");
    const bs::JoinReport& r = back.report;
    check(r.sewn >= 1 && r.naked_after == r.naked_before - 2 * r.sewn && !r.closed, "join back: report");
    check(back.solid.face_count() == 2, "join back: two faces");
    check(!holed.sheet_error() && !holed.patch_report(), "trim_by_curve: no sheet_error, no patch_report");
    return {};
}

// 3: an_open_curve_keeps_its_left_or_right
static Result<void> an_open_curve_keeps_its_left_or_right() {
    Solid sheet = rect_sheet({0, 0, 0}, {1, 0, 0}, {0, 1, 0}, 20, 20);
    NurbsCurve open = must(NurbsCurve::through({{-5, 1, 0}, {5, 1, 0}}, 1), "open curve");
    Solid left = must(sheet.trim_by_curve(open, "left", Vec3{0, 0, 1}, 0.01), "left");
    Solid right = must(sheet.trim_by_curve(open, "right", Vec3{0, 0, 1}, 0.01), "right");
    check(std::fabs(area_of(left) - 180) < 1e-9 && std::fabs(area_of(right) - 220) < 1e-9,
          "left " + num(area_of(left)) + ", right " + num(area_of(right)));
    Solid inside = must(sheet.trim_by_curve(open, "inside", Vec3{0, 0, -1}, 0.01), "inside");
    check(std::fabs(area_of(inside) - 220) < 1e-9, "inside, direction down, is the right side: " + num(area_of(inside)));
    Solid outside = must(sheet.trim_by_curve(open, "outside", Vec3{0, 0, 1}, 0.01), "outside");
    check(std::fabs(area_of(outside) - 220) < 1e-9, "outside is the right side: " + num(area_of(outside)));
    return {};
}

// 4: six_sheets_join_into_a_box_the_kernel_measures_cuts_and_writes
static Result<void> six_sheets_join_into_a_box() {
    Vec3 x = {1, 0, 0}, y = {0, 1, 0}, z = {0, 0, 1};
    std::vector<Solid> faces;
    faces.push_back(rect_sheet({5, 10, 0}, x, y, 10, 20));
    faces.push_back(rect_sheet({5, 10, 30}, x, y, 10, 20));
    faces.push_back(rect_sheet({0, 10, 15}, y, z, 20, 30));
    faces.push_back(rect_sheet({10, 10, 15}, y, z, 20, 30));
    faces.push_back(rect_sheet({5, 0, 15}, z, x, 30, 10));
    faces.push_back(rect_sheet({5, 20, 15}, x, z, 10, 30));
    Solids all;
    for (const Solid& f : faces) all.push_back(f);
    JoinedSheets joined = must(Solid::join_sheets(all), "join the box");
    const bs::JoinReport& r = joined.report;
    check(r.sewn == 12 && r.naked_before == 24 && r.naked_after == 0 && r.turned == 4 && r.closed,
          "box report: sewn " + std::to_string(r.sewn) + ", naked " + std::to_string(r.naked_before) + " -> " +
              std::to_string(r.naked_after) + ", turned " + std::to_string(r.turned));
    Solid& box = joined.solid;
    bs::Mass m = must(box.mass(), "mass");
    check(m.closed && std::fabs(m.volume - 6000) < 1e-6, "box volume " + num(m.volume));
    Solid drill = must(must(Solid::cylinder(2, 50), "cylinder").translate(5, 10, -10), "translate");
    Solid bored = must(box.cut(drill, 0.01), "cut");
    check(std::fabs(must(bored.mass(), "bored mass").volume - (6000 - PI * 4 * 30)) < 0.05, "bored volume");
    std::string step = must(box.step_text(), "step_text");
    check(step.find("CLOSED_SHELL") != std::string::npos, "the box writes a CLOSED_SHELL");
    // Two of the faces, one moved a thousandth away: sewn only at a tolerance that covers it.
    Solid moved = must(faces[3].translate(0, 0, 1e-3), "moved");
    JoinedSheets apart = must(Solid::join_sheets(Solids{faces[1], moved}), "apart");
    JoinedSheets loose = must(Solid::join_sheets(Solids{faces[1], moved}, 2e-3), "loose");
    check(apart.report.sewn == 0 && loose.report.sewn == 1 && std::fabs(loose.report.worst_gap - 1e-3) < 1e-9,
          "a thousandth apart: sewn only at 2e-3, worst_gap " + num(loose.report.worst_gap));
    return {};
}

static Solid rect_of_lines(double x0, double y0, double x1, double y1) {
    std::vector<Vec3> c = {{x0, y0, 0}, {x1, y0, 0}, {x1, y1, 0}, {x0, y1, 0}};
    return must(Solid::edge_surface(many(line(c[0], c[1]), line(c[1], c[2]), line(c[2], c[3]), line(c[3], c[0]))), "rect of lines");
}

// 5: join_sheets_sews_a_t_junction
static Result<void> join_sheets_sews_a_t_junction() {
    // Two unit squares on a 2 x 1 rectangle's long edge: it is cut where they meet on it.
    Solid big = rect_of_lines(0, 0, 2, 1), a = rect_of_lines(0, 1, 1, 2), b = rect_of_lines(1, 1, 2, 2);
    JoinedSheets exact = must(Solid::join_sheets(Solids{big, a, b}), "exact");
    check(exact.report.sewn == 1, "exact: one edge sewn");
    JoinedSheets shell = must(Solid::join_sheets(Solids{big, a, b}, 1e-3), "t junction");
    const bs::JoinReport& r = shell.report;
    check(r.sewn == 3 && r.naked_before == 13 && r.naked_after == 7 && !r.closed,
          "t junction report: sewn " + std::to_string(r.sewn) + ", naked " + std::to_string(r.naked_before) + " -> " +
              std::to_string(r.naked_after));
    check(shell.solid.face_count() == 3, "t junction: three faces");
    return {};
}

// 6: trim_by_curve_and_join_refuse_by_name
static Result<void> trim_by_curve_and_join_refuse_by_name() {
    Solid sheet = rect_sheet({0, 0, 0}, {1, 0, 0}, {0, 1, 0}, 20, 20);
    NurbsCurve ring = exact_circle({0, 0, 0}, 5);
    refused(sheet.trim_by_curve(ring, "middle"), "trim_by_curve: keep must be 'outside', 'inside', 'left' or 'right', not 'middle'", "",
            "trim keep");
    refused(sheet.trim_by_curve(exact_circle({100, 0, 0}, 5), "inside"), "trim_by_curve: ", "nothing of the sheet lies inside",
            "trim nothing inside");
    refused(sheet.split_by_curve(ring, Vec3{0, 0, 0}), "split_by_curve: ", "direction is zero", "split zero direction");
    refused(Solid::join_sheets(Solids{}), "join_sheets: no sheets", "", "join none");
    refused(Solid::join_sheets(Solids{sheet}, -1.0), "join_sheets: ", "tolerance", "join negative tolerance");
    return {};
}

// 6b: a square window recessed into a flat sheet
static Result<void> recess_sets_a_square_window_into_a_flat_sheet() {
    Solid sheet = rect_sheet({0, 0, 0}, {1, 0, 0}, {0, 1, 0}, 20, 20);
    NurbsCurve square = must(NurbsCurve::through({{-5, -5, 0}, {5, -5, 0}, {5, 5, 0}, {-5, 5, 0}, {-5, -5, 0}}, 1), "square");
    Recessed r = must(sheet.recess(square, 3, 0, 0, true, 0.01), "recess");
    check(r.sheet == 1 && r.fillet == 0 && r.walls == 4 && r.pane == 1 && r.solid.face_count() == 6,
          "recess: faces " + std::to_string(r.sheet) + "/" + std::to_string(r.fillet) + "/" + std::to_string(r.walls) + "/" +
              std::to_string(r.pane) + ", " + std::to_string(r.solid.face_count()) + " in all");
    return {};
}

// 6b': half a roof domed both ways, lofted out from the centre plane y = 0, leaning as it leaves
// the plane: mirrored as it is, the seam is a crease; squared first, it is smooth
static Result<void> mirror_join_squares_a_half_roof_to_its_mirror() {
    std::vector<NurbsCurve> sections;
    for (double y : {0.0, 10.0, 20.0, 30.0}) {
        std::vector<Vec3> row;
        for (int i = 0; i <= 8; ++i) {
            double x = 10.0 * i;
            row.push_back({x, y, 20 * std::sin(PI * x / 80) - 0.01 * y * y + 0.05 * y + 0.002 * x * y});
        }
        sections.push_back(must(NurbsCurve::through(row), "section"));
    }
    Solid half = must(Solid::loft_curves(sections), "half");
    Frame plane = must(Frame::make({0, 0, 0}, {1, 0, 0}, {0, 0, -1}, {0, 1, 0}), "plane");
    Mirrored creased = must(half.mirror_join(plane, 0, 0.01), "mirror_join as it is");
    SymmetryReport r = creased.report;
    check(creased.solid.face_count() == 2 && r.seams == 1 && r.squared == 0 && r.moved == 0,
          "mirror_join as it is: seams " + std::to_string(r.seams) + ", squared " + std::to_string(r.squared) + ", moved " + num(r.moved));
    check(r.gap < 1e-9 && r.angle > 5 * PI / 180 && r.curvature > 1e-4,
          "mirror_join crease: gap " + num(r.gap) + ", angle " + num(r.angle) + ", curvature " + num(r.curvature));
    Mirrored smooth = must(half.mirror_join(plane, 0.5, 0.01), "mirror_join squared");
    r = smooth.report;
    check(smooth.solid.face_count() == 2 && r.seams == 1 && r.squared == 1 && r.naked == 6,
          "mirror_join squared: seams " + std::to_string(r.seams) + ", squared " + std::to_string(r.squared) + ", naked " + std::to_string(r.naked));
    check(r.moved > 0 && r.gap < 1e-9 && r.angle < 1e-9 && r.curvature < 1e-9,
          "mirror_join smooth: moved " + num(r.moved) + ", gap " + num(r.gap) + ", angle " + num(r.angle) + ", curvature " + num(r.curvature));
    double body = area_of(smooth.solid), one = area_of(half);
    check(std::abs(body - 2 * one) < 0.01 * one, "mirror_join: area " + num(body) + " against " + num(one));
    refused(smooth.solid.mirror_join(plane), "mirror_join: the half lies on both sides of the plane", "", "mirror_join a whole body");
    return {};
}

static double volume_of(const Solid& s) { return must(s.mass(), "mass").volume; }

static bool near(double got, double want, double rel) { return std::abs(got - want) <= rel * std::abs(want); }

// A `w` by `d` by `h` block centred at (x, y, z).
static Solid block(double w, double d, double h, double x, double y, double z) {
    return must(must(Solid::cuboid(w, d, h), "cuboid").translate(x, y, z), "translate");
}

// 6b'': holes, ribs and webs, patterns -- the literals Python's suite pins
static Result<void> holes_ribs_webs_and_patterns() {
    Solid blk = block(40, 30, 20, 20, 15, 10);
    Drilled drilled = must(blk.hole({{10, 15, 20}}, 4), "hole");
    check(near(volume_of(drilled.solid), 24000 - 80 * PI, 1e-6) && drilled.solid.face_count() == 7,
          "hole: volume " + num(volume_of(drilled.solid)) + ", faces " + std::to_string(drilled.solid.face_count()));
    HoleReport hr = drilled.report;
    check(hr.holes == 1 && hr.faces_added == 1 && hr.bottoms.size() == 1 && std::abs(hr.bottoms[0] - 20) < 1e-9,
          "hole report: holes " + std::to_string(hr.holes) + ", faces_added " + std::to_string(hr.faces_added));
    refused(blk.hole({{10, 15, 20}}, 0), "hole: diameter 0 is not positive and finite", "", "hole of diameter 0");
    Solid bit = must(blk.hole_tool({{10, 15, 20}}, 4), "hole_tool");
    check(volume_of(bit) > 80 * PI, "hole_tool volume " + num(volume_of(bit)));

    Solid plate = block(100, 60, 10, 50, 30, 5);
    Solid tool = must(must(Solid::cylinder(3, 30), "cylinder").translate(10, 10, -10), "tool");
    std::vector<Transform> grid = must(Pattern::rectangular({1, 0, 0}, 4, 20, Vec3{0, 1, 0}, 3, 20), "grid");
    check(grid.size() == 12, "pattern_rectangular: " + std::to_string(grid.size()) + " placements");
    Patterned holed = must(plate.pattern_feature(tool, FeatureOp::cut, grid), "pattern_feature");
    check(near(volume_of(holed.solid), 60000 - 1080 * PI, 1e-6), "pattern_feature volume " + num(volume_of(holed.solid)));
    check(holed.report.instances == 12 && holed.report.booleans == 1 && holed.report.missed == 0,
          "pattern_feature report: " + std::to_string(holed.report.instances) + ", " + std::to_string(holed.report.booleans) + ", " +
              std::to_string(holed.report.missed));

    std::vector<Transform> row = must(Pattern::rectangular({1, 0, 0}, 3, 10), "row");
    const std::array<double, 16> identity = {1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1};
    const std::array<double, 16> step = {1, 0, 0, 10, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1};
    check(row.size() == 3 && row[0].rows() == identity && row[1].rows() == step, "pattern_rectangular row");
    refused(Pattern::rectangular({1, 0, 0}, 0, 10), "pattern_rectangular: count1 is 0", "", "pattern_rectangular of none");
    std::vector<Transform> pair = must(Pattern::rectangular({1, 0, 0}, 2, 8), "pair");
    Patterned bodies = must(blk.pattern({pair[0], pair[1]}), "pattern");
    check(bodies.report.instances == 2 && bodies.report.booleans == 1 && near(volume_of(bodies.solid), 28800, 1e-6),
          "pattern: instances " + std::to_string(bodies.report.instances) + ", volume " + num(volume_of(bodies.solid)));

    std::vector<Transform> ring = must(Pattern::circular({0, 0, 0}, {0, 0, 1}, 6), "circular");
    check(ring.size() == 6 && std::abs(ring[1].rows()[0] - 0.5) < 1e-12, "pattern_circular: " + std::to_string(ring.size()));
    std::vector<Transform> along = must(Pattern::along(line({0, 0, 0}, {30, 0, 0}), 4), "along");
    check(along.size() == 4 && std::abs(along[3].rows()[3] - 30) < 1e-9, "pattern_along: " + std::to_string(along.size()));
    Frame at5 = must(Frame::make({5, 0, 0}, {0, 1, 0}, {0, 0, 1}, {1, 0, 0}), "YZ plane at x = 5");
    std::vector<Transform> mirrored = must(Pattern::mirror(at5), "pattern_mirror");
    check(mirrored.size() == 2 && mirrored[0].rows() == identity, "pattern_mirror: " + std::to_string(mirrored.size()) + ", the identity first");
    if (mirrored.size() == 2) {
        Vec3 image = mirrored[1].point({7, 1, 2});
        check(std::abs(image[0] - 3) < 1e-12 && std::abs(image[1] - 1) < 1e-12 && std::abs(image[2] - 2) < 1e-12,
              "pattern_mirror maps (7, 1, 2) to (" + num(image[0]) + ", " + num(image[1]) + ", " + num(image[2]) + ")");
    }
    const std::array<double, 12> flat = {0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0};
    refused(Pattern::mirror(flat), "pattern_mirror: the plane's normal is zero", "", "pattern_mirror of a zero normal");

    Solid l = must(block(40, 30, 5, 20, 15, 2.5).join(block(5, 30, 40, 2.5, 15, 20)), "L");
    check(near(volume_of(l), 11250, 1e-6), "L volume " + num(volume_of(l)));
    NurbsCurve diag = line({30, 15, 5}, {5, 15, 30});
    Frame side = must(Frame::make({0, 15, 0}, {1, 0, 0}, {0, 0, 1}, {0, -1, 0}), "rib plane");
    Solid ribbed = must(l.rib(diag, side, 4), "rib");
    check(near(volume_of(ribbed), 11250 + 1250, 1e-6), "rib volume " + num(volume_of(ribbed)));
    Solid slab = must(l.rib_tool(diag, side, 4, RibSide::front), "rib_tool");
    check(near(volume_of(slab), 1250, 1e-6), "rib_tool volume " + num(volume_of(slab)));

    Solid hub = must(must(Solid::cylinder(20, 10), "flange").join(must(Solid::cylinder(5, 30), "boss")), "hub");
    NurbsCurve flank = line({15, 0, 10}, {5, 0, 25});
    const double gusset = 75 * 25.0 / 3 * PI / 6;
    Solid swung = must(hub.rib_revolved(flank, {0, 0, 0}, {0, 0, 1}, PI / 6), "rib_revolved");
    check(near(volume_of(swung) - volume_of(hub), gusset, 1e-3), "rib_revolved added " + num(volume_of(swung) - volume_of(hub)));
    Solid wedge = must(hub.rib_revolved_tool(flank, {0, 0, 0}, {0, 0, 1}, PI / 6), "rib_revolved_tool");
    check(near(volume_of(wedge), gusset, 1e-3), "rib_revolved_tool volume " + num(volume_of(wedge)));
    refused(hub.rib_revolved(flank, {0, 0, 0}, {0, 0, 1}, 0), "rib_revolved: angle 0 is not in (0, 2 pi)", "", "rib_revolved of angle 0");

    Solid tray = must(block(60, 40, 20, 30, 20, 10).cut(block(56, 36, 18, 30, 20, 11)), "tray");
    Frame top = must(Frame::make({0, 0, 10}, {1, 0, 0}, {0, -1, 0}, {0, 0, -1}), "web plane");
    Solid webbed = must(tray.web(many(line({10, 20, 10}, {50, 20, 10})), top, 3), "web");
    check(near(volume_of(webbed) - volume_of(tray), 1344, 1e-6), "web added " + num(volume_of(webbed) - volume_of(tray)));
    Solid walls = must(tray.web_tool(many(line({10, 20, 10}, {50, 20, 10})), top, 3, WebSide::both, 6.0), "web_tool");
    check(volume_of(walls) > 0, "web_tool volume " + num(volume_of(walls)));
    return {};
}

// 6c: a ring on a square offset along it, split along it, parted by a panel gap
static Result<void> a_ring_on_a_square_offsets_splits_and_parts_with_a_panel_gap() {
    Solid sq = rect_sheet({0, 0, 0}, {1, 0, 0}, {0, 1, 0}, 40, 40);
    std::vector<Vec3> pts;
    for (int i = 0; i < 48; ++i) {
        double a = 2 * 3.14159265358979323846 * i / 48;
        pts.push_back({8 * std::cos(a), 8 * std::sin(a), 0});
    }
    NurbsCurve ring = must(NurbsCurve::through(pts, 3, true), "ring");
    NurbsCurve inner = must(ring.offset_on_sheet(sq, 2.0, 1e-3), "offset_on_sheet");
    std::pair<double, double> domain = must(inner.domain(), "domain");
    Vec3 p0 = must(inner.point(domain.first), "point");
    check(inner.fit_error() && *inner.fit_error() <= 1e-3 && std::abs(std::hypot(p0[0], p0[1]) - 6) < 1e-3, "offset_on_sheet");
    Solid halves = must(sq.split_along_curve(ring, 1e-3), "split_along_curve");
    check(halves.face_count() == 2, "split_along_curve: " + std::to_string(halves.face_count()) + " faces");
    Panels panels = must(sq.panel_gap(ring, 4.0, -10.0, 1e-3), "panel_gap");
    check(panels.left.face_count() == 3 && panels.right.face_count() == 3,
          "panel_gap: " + std::to_string(panels.left.face_count()) + "/" + std::to_string(panels.right.face_count()) + " faces");
    return {};
}

// 6d: curves on a surface -- a uv curve pushed up onto a sphere of radius 3 and pulled back, the
// shortest path between two uv points a great-circle arc
static double dist3(const Vec3& a, const Vec3& b) {
    return std::sqrt((a[0] - b[0]) * (a[0] - b[0]) + (a[1] - b[1]) * (a[1] - b[1]) + (a[2] - b[2]) * (a[2] - b[2]));
}

static Result<void> curves_on_a_sphere_push_up_pull_back_and_take_the_short_path() {
    Solid sphere = must(Solid::sphere(3.0), "sphere");
    NurbsCurve uv = must(NurbsCurve::make({{0.1, 0.2, 0}, {0.7, 0.5, 0}, {1.3, 0.1, 0}, {1.9, -0.3, 0}}, 3), "uv curve");
    NurbsCurve up = must(uv.push_up(sphere, 0, 1e-4), "push_up");
    NurbsCurve back = must(up.pull_back(sphere, 0, 1e-4), "pull_back");
    // the C ABI's own figures, read through the raw calls: the wrapper must hand back the same
    // nonzero errors, not the zeros it held before the calls wrote them
    double raw_up_error = 0.0;
    CadaclysmBlacksmithNurbsCurve* raw_up = ::cadaclysm_blacksmith_nurbs_curve_pushed_up(uv.handle(), sphere.handle(), 0, 1e-4, &raw_up_error);
    check(raw_up != nullptr && raw_up_error > 0, "push_up: the raw call reports a nonzero error");
    ::cadaclysm_blacksmith_nurbs_curve_free(raw_up);
    check(up.fit_error().has_value() && *up.fit_error() == raw_up_error, "push_up: fit_error is the C ABI's own error");
    double raw_back_error = 0.0;
    CadaclysmBlacksmithNurbsCurve* raw_back = ::cadaclysm_blacksmith_nurbs_curve_pulled_back(up.handle(), sphere.handle(), 0, 1e-4, &raw_back_error);
    check(raw_back != nullptr && raw_back_error > 0, "pull_back: the raw call reports a nonzero error");
    ::cadaclysm_blacksmith_nurbs_curve_free(raw_back);
    check(back.fit_error().has_value() && *back.fit_error() == raw_back_error, "pull_back: fit_error is the C ABI's own error");
    std::pair<double, double> domain = must(up.domain(), "domain");
    const Vec3 origin = {0, 0, 0};
    for (int k = 0; k <= 20; ++k) {
        double t = domain.first + (domain.second - domain.first) * k / 20.0;
        check(std::abs(dist3(must(up.point(t), "point"), origin) - 3) <= 1e-4, "push_up: off the sphere at " + std::to_string(t));
        Vec3 p = must(back.point(t), "point");
        Vec3 q = must(uv.point(t), "point");
        check(dist3(p, q) <= 1e-3 && p[2] == 0, "pull_back: the uv curve strays at " + std::to_string(t));
    }
    // the sphere's point at (u, v) is 3 (cos v cos u, cos v sin u, sin v)
    const Vec3 pa = {3 * std::cos(0.3), 0, 3 * std::sin(0.3)};
    const Vec3 pb = {3 * std::cos(-0.4) * std::cos(1.2), 3 * std::cos(-0.4) * std::sin(1.2), 3 * std::sin(-0.4)};
    NurbsCurve path = must(NurbsCurve::short_path(sphere, 0, bs::Vec2{0, 0.3}, bs::Vec2{1.2, -0.4}, 1e-4), "short_path");
    std::pair<double, double> pd = must(path.domain(), "domain");
    double length = 0;
    Vec3 prev = must(path.point(pd.first), "point");
    for (int k = 1; k <= 2000; ++k) {
        Vec3 next = must(path.point(pd.first + (pd.second - pd.first) * k / 2000.0), "point");
        length += dist3(prev, next);
        prev = next;
    }
    double angle = std::acos(std::cos(0.3) * std::cos(-0.4) * std::cos(1.2) + std::sin(0.3) * std::sin(-0.4));
    check(dist3(must(path.point(pd.first), "point"), pa) <= 1e-4 && dist3(must(path.point(pd.second), "point"), pb) <= 1e-4,
          "short_path: the ends are not the two uv points");
    check(std::abs(length - 3 * angle) <= 1e-4, "short_path: length " + std::to_string(length) + " vs " + std::to_string(3 * angle));
    refused(NurbsCurve::short_path(sphere, 0, bs::Vec2{0, 0.3}, bs::Vec2{0, 0.3}, 1e-4), "nurbs_curve_short_path_on_face: ", "",
            "short_path with a == b");
    return {};
}

// 6e: a curve fitted to a face's own parameter -- a slanted line projected across a cylinder of
// radius 3 along -x, parametrised by the side's height
static Result<void> a_curve_fits_to_a_faces_own_parameter() {
    Solid cyl = must(Solid::cylinder(3.0, 5.0), "cylinder");
    NurbsCurve line = must(NurbsCurve::make({{4, 1, 5}, {4, -1, 0}}, 1), "line");
    std::uint32_t side = 0;
    std::optional<NurbsCurve> found;
    for (std::uint32_t f = 0; f < 3 && !found; ++f) {
        Result<NurbsCurve> tried = line.fit_to_face(cyl, f, Vec3{-1, 0, 0}, std::vector<double>{1.25, 2.5}, 1e-4);
        if (tried.ok()) {
            found.emplace(std::move(tried).value());
            side = f;
        }
    }
    if (!found) {
        check(false, "fit_to_face: no face of the cylinder took the line");
        return {};
    }
    const NurbsCurve& fit = *found;
    check(fit.fit_error() && *fit.fit_error() <= 1e-4, "fit_to_face: fit error");
    std::pair<double, double> domain = must(fit.domain(), "domain");
    check(domain.first == 0.0 && domain.second == 5.0, "fit_to_face: domain " + num(domain.first) + ".." + num(domain.second));
    std::vector<double> knots = must(fit.knots(), "knots");
    check(std::find(knots.begin(), knots.end(), 1.25) != knots.end() && std::find(knots.begin(), knots.end(), 2.5) != knots.end(),
          "fit_to_face: the knots miss 1.25 or 2.5");
    for (double t : {0.0, 1.3, 3.7, 5.0}) {
        double y = -1 + 2 * t / 5;
        check(dist3(must(fit.point(t), "point"), Vec3{std::sqrt(9 - y * y), y, t}) <= 1e-4, "fit_to_face: off the trace at " + num(t));
    }
    NurbsCurve short_line = must(NurbsCurve::make({{3, 0, 1}, {3, 0, 4}}, 1), "short line");
    refused(short_line.fit_to_face(cyl, side), "nurbs_curve_fitted_to_face: ", "has to cross the face", "fit_to_face of a short line");
    return {};
}

// 6f: offsets (spec section 8) -- a line and an arc exactly, a wavy bicubic within its
// tolerance, an arc on a quarter wall along and across it, a cube and its top face
static Result<void> offsets_of_curves_surfaces_and_solids() {
    const Vec3 z{0, 0, 1};
    NurbsCurve ten = line({0, 0, 0}, {10, 0, 0});
    NurbsCurve moved = must(ten.offset(2, z), "offset of the line");
    std::pair<double, double> span = must(moved.domain(), "domain");
    check(moved.fit_error() && *moved.fit_error() == 0.0, "offset: the line's fit error");
    check(dist3(must(moved.point(span.first), "point"), Vec3{0, -2, 0}) <= 1e-12 &&
              dist3(must(moved.point(span.second), "point"), Vec3{10, -2, 0}) <= 1e-12,
          "offset: the line's ends");
    const double h = std::sqrt(0.5);
    NurbsCurve arc = must(NurbsCurve::make({{2, 0, 0}, {2, 2, 0}, {0, 2, 0}}, 2, std::vector<double>{1, h, 1}), "arc");
    NurbsCurve out = must(arc.offset(1, z, 1e-6), "offset of the arc");
    check(out.fit_error() && *out.fit_error() == 0.0, "offset: the arc's fit error");
    check(std::abs(dist3(must(out.point(0.5), "point"), Vec3{0, 0, 0}) - 3) <= 1e-12, "offset: the arc's mid point is not at r 3");
    refused(arc.offset(-2, z, 1e-6), "nurbs_curve_offset: ", "", "offset of an arc used up");

    std::vector<Vec3> wavy;
    for (int i = 0; i < 4; ++i) {
        for (int j = 0; j < 4; ++j) wavy.push_back(Vec3{double(i), double(j), std::sin(double(i)) * std::cos(double(j)) / 4});
    }
    const std::vector<double> k{0, 0, 0, 0, 3, 3, 3, 3};
    NurbsSurface s = must(NurbsSurface::make(wavy, {4, 4}, 3, 3, std::nullopt, k, k), "bicubic");
    check(!s.fit_error(), "offset: a built surface carries a fit error");
    NurbsSurface so = must(s.offset(0.2, 1e-6), "offset of the bicubic");
    check(so.fit_error() && *so.fit_error() >= 0.0 && *so.fit_error() <= 1e-6, "offset: the bicubic's fit error");
    Vec3 p = must(s.point_at(1.5, 1.5), "point_at");
    Vec3 n = must(s.normal_at(1.5, 1.5), "normal_at");
    check(dist3(must(so.point_at(1.5, 1.5), "point_at"), Vec3{p[0] + 0.2 * n[0], p[1] + 0.2 * n[1], p[2] + 0.2 * n[2]}) <= 1e-6,
          "offset: the bicubic at (1.5, 1.5)");

    NurbsSurface quarter = must(NurbsSurface::make({{2, 0, 0}, {2, 0, 5}, {2, 2, 0}, {2, 2, 5}, {0, 2, 0}, {0, 2, 5}}, {3, 2}, 2, 1,
                                                   std::vector<double>{1, 1, h, h, 1, 1}, std::vector<double>{0, 0, 0, 1, 1, 1},
                                                   std::vector<double>{0, 0, 1, 1}),
                                "quarter wall");
    Solid wall = must(quarter.to_sheet(), "to_sheet");
    NurbsCurve on_wall = must(NurbsCurve::make({{2, 0, 2}, {2, 2, 2}, {0, 2, 2}}, 2, std::vector<double>{1, h, 1}), "arc on the wall");
    NurbsCurve up = must(on_wall.offset_normal_to_sheet(wall, 1, 1e-6), "offset_normal_to_sheet");
    NurbsCurve along = must(on_wall.offset_tangent_to_sheet(wall, 1, 1e-6), "offset_tangent_to_sheet");
    check(up.fit_error() && *up.fit_error() <= 1e-6 && along.fit_error() && *along.fit_error() <= 1e-6, "offset: the wall's fit errors");
    std::pair<double, double> up_span = must(up.domain(), "domain");
    std::pair<double, double> along_span = must(along.domain(), "domain");
    for (int i = 0; i <= 20; ++i) {
        Vec3 q = must(up.point(up_span.first + (up_span.second - up_span.first) * i / 20), "point");
        check(std::abs(std::hypot(q[0], q[1]) - 3) <= 2e-6 && std::abs(q[2] - 2) <= 2e-6, "offset_normal_to_sheet: off r 3, z 2 at " + num(i));
        q = must(along.point(along_span.first + (along_span.second - along_span.first) * i / 20), "point");
        check(std::abs(std::hypot(q[0], q[1]) - 2) <= 2e-6 && std::abs(q[2] - 3) <= 2e-6, "offset_tangent_to_sheet: off r 2, z 3 at " + num(i));
    }

    Solid cube = must(Solid::cuboid(10, 10, 10), "cuboid");
    double grown = must(must(cube.offset(1, 1e-6), "offset +1").mass(), "mass").volume;
    double shrunk = must(must(cube.offset(-1, 1e-6), "offset -1").mass(), "mass").volume;
    check(std::abs(grown - 1728) <= 1e-6, "offset: the grown cube's volume " + num(grown));
    check(std::abs(shrunk - 512) <= 1e-6, "offset: the shrunk cube's volume " + num(shrunk));
    Solid top = must(cube.offset_face(1, 1, 1e-6), "offset_face");
    std::pair<Vec3, Vec3> box = must(top.bounds64(), "bounds64");
    check(top.face_count() == 1 && std::abs(area_of(top) - 100) <= 1e-6, "offset_face: area " + num(area_of(top)));
    check(std::abs(box.first[2] - 6) <= 1e-9 && std::abs(box.second[2] - 6) <= 1e-9, "offset_face: z " + num(box.first[2]) + ".." + num(box.second[2]));
    refused(cube.offset(0), "solid_offset: ", "", "offset by 0");
    refused(cube.offset_face(1, 0), "solid_offset_face: ", "", "offset_face by 0");
    return {};
}

// 6g: face split (docs/superpowers/specs/2026-11-20-face-split-design.md) -- a box's top split by
// a line across it, on its face and on every face it lies on; a sphere along its silhouette
static Result<void> faces_split_along_curves_and_silhouettes() {
    Solid cube = must(Solid::cuboid(10, 10, 10), "cuboid");
    const std::vector<NurbsCurve> across = many(line({-8, -2, 5}, {8, 3, 5}));
    for (const std::vector<std::optional<std::uint32_t>>& faces :
         {std::vector<std::optional<std::uint32_t>>{}, std::vector<std::optional<std::uint32_t>>{1u},
          std::vector<std::optional<std::uint32_t>>{std::nullopt}}) {
        Solid out = must(cube.split_faces(across, faces), "split_faces");
        check(out.face_count() == 7, "split_faces: " + num(out.face_count()) + " faces");
        bs::Mass m = must(out.mass(), "mass");
        check(m.closed && std::abs(m.volume - 1000) <= 1e-6 && std::abs(m.area - 600) <= 1e-6, "split_faces: volume " + num(m.volume));
        int tops = 0;
        for (std::uint32_t f = 0; f < out.face_count(); ++f) {
            if (std::abs(must(out.face_inner_point(f), "face_inner_point").point[2] - 5) <= 1e-9) ++tops;
        }
        check(tops == 2, "split_faces: " + num(tops) + " faces on the top");
    }
    refused(cube.split_faces(std::vector<NurbsCurve>{}), "split_faces: ", "", "split_faces with no curves");
    refused(cube.split_faces(across, {1u, 2u}), "split_faces: ", "", "split_faces with two faces for one curve");
    const double r = 5;
    Solid ball = must(must(Solid::sphere(r), "sphere").split_along_silhouette({0, 0, 1}), "split_along_silhouette");
    bs::Mass m = must(ball.mass(), "mass");
    check(ball.face_count() == 2 && m.closed, "split_along_silhouette: " + num(ball.face_count()) + " faces");
    check(std::abs(m.area - 4 * 3.14159265358979323846 * r * r) <= 1e-6 * m.area, "split_along_silhouette: area " + num(m.area));
    refused(cube.split_along_silhouette({0, 0, 1}), "split_along_silhouette: ", "", "a box seen along an axis");
    return {};
}

// 6g2: a curved sheet as a tool -- Python's test_a_curved_sheet_splits_trims_and_imprints: the open
// wall of a cylinder of radius 1.2 about x = 1, z from -2 to 2, through the box [-1, 1]^3 by its
// faces y = -1 and y = 1
static Result<void> a_curved_sheet_splits_trims_and_imprints() {
    const double r = 1.2;
    Solid tube = must(must(Solid::cylinder(r, 4), "cylinder").translate(1, 0, -2), "translate");
    std::uint32_t side = tube.face_count();
    for (std::uint32_t f = 0; f < tube.face_count(); ++f) {
        if (std::abs(must(tube.face_frame(f), "face_frame").raw()[11]) < 0.5) side = f;
    }
    check(side < tube.face_count(), "the tube has no side wall");
    Solid wall = must(tube.face_sheet(side), "face_sheet");
    Solid box = must(Solid::cuboid(2, 2, 2), "cuboid");
    std::vector<Solid> pieces = must(box.split_by_sheet(wall), "split_by_sheet");
    check(pieces.size() == 2, "split_by_sheet: " + num(static_cast<double>(pieces.size())) + " pieces");
    const double inside = 2 * (std::sqrt(0.44) + r * r * std::asin(1 / r));
    double sum = 0;
    bool found = false;
    for (const Solid& p : pieces) {
        double v = volume_of(p);
        sum += v;
        found = found || near(v, inside, 1e-5);
    }
    check(near(sum, 8, 1e-6), "split_by_sheet: volumes sum to " + num(sum));
    check(found, "split_by_sheet: no piece of volume " + num(inside));
    refused(box.split_by_sheet(must(wall.translate(10, 0, 0), "translate")), "split_by_sheet: ", "extend", "split_by_sheet by a sheet that misses");
    Solid split = must(box.split_faces_by_sheet(wall), "split_faces_by_sheet");
    check(must(split.lumps(), "lumps").size() == 1 && split.face_count() > 6, "split_faces_by_sheet: " + num(split.face_count()) + " faces");
    check(near(volume_of(split), 8, 1e-9), "split_faces_by_sheet: volume " + num(volume_of(split)));
    Solid planed = must(box.split_faces_by_plane(must(Frame::xy({0, 0, 0.25}), "frame")), "split_faces_by_plane");
    check(planed.face_count() == 10, "split_faces_by_plane: " + num(planed.face_count()) + " faces");
    std::pair<Solid, Solid> imprinted = must(box.imprint_bodies(must(box.translate(1, 0.5, 0.25), "translate")), "imprint_bodies");
    check(imprinted.first.face_count() > 6 && imprinted.second.face_count() > 6,
          "imprint_bodies: " + num(imprinted.first.face_count()) + "/" + num(imprinted.second.face_count()) + " faces");
    check(near(volume_of(imprinted.first), 8, 1e-9), "imprint_bodies: volume " + num(volume_of(imprinted.first)));
    // A square 6 across at z = 0 trimmed by the wall: the disc inside, or the rest.
    Solid square = rect_sheet({0, 0, 0}, {1, 0, 0}, {0, 1, 0}, 6, 6);
    Solid disc = must(square.trim_by_sheet(wall, "front", Vec3{1, 0, 0}), "trim_by_sheet at a point");
    check(near(area_of(disc), PI * r * r, 1e-5), "trim_by_sheet: the disc's area is " + num(area_of(disc)));
    double front = area_of(must(square.trim_by_sheet(wall, "front"), "trim_by_sheet front"));
    double back = area_of(must(square.trim_by_sheet(wall, "back"), "trim_by_sheet back"));
    check(near(front + back, 36, 1e-6), "trim_by_sheet: front and back sum to " + num(front + back));
    refused(square.trim_by_sheet(wall, "up"), "trim_by_sheet: keep", "", "trim_by_sheet keep up");
    std::pair<Solid, Solid> trimmed = must(square.mutual_trim(wall, "front", Vec3{1, 0, 0}, "front", Vec3{1, 1, 1.5}), "mutual_trim");
    check(near(area_of(trimmed.first), PI * r * r, 1e-5), "mutual_trim: this one's area is " + num(area_of(trimmed.first)));
    check(near(area_of(trimmed.second), 4 * PI * r, 1e-5), "mutual_trim: the other's area is " + num(area_of(trimmed.second)));
    return {};
}

// 6h: surface edits (docs/superpowers/specs/2026-11-22-surface-edits-design.md) -- untrim,
// unstitch, ruled faces off edges, a seam moved, sheets and surfaces merged, and tweens; paint
// and ids follow the face each result face comes from
static NurbsSurface patch(double x0, double x1, double z = 0.0) {
    return must(NurbsSurface::make({{x0, 0, z}, {x0, 1, z}, {x1, 0, z}, {x1, 1, z}}, {2, 2}, 1, 1), "patch");
}

static Result<void> surface_edits_keep_paint_and_ids() {
    const Vec3 red{1, 0, 0};
    const Vec3 blue{0, 0, 1};
    Solid cube = must(must(must(must(Solid::cuboid(10, 10, 10), "cuboid").coloured(blue), "coloured").coloured(red, 1u), "coloured top").track(),
                      "track");
    for (bs::Untrim which : {bs::Untrim::holes, bs::Untrim::outer, bs::Untrim::all}) {
        Solid out = must(cube.untrim(1, which), "untrim");
        bs::Mass m = must(out.mass(), "mass");
        check(out.face_count() == 6 && m.closed && std::abs(m.volume - 1000) <= 1e-6, "untrim: " + num(out.face_count()) + " faces, volume " + num(m.volume));
        check(must(out.face_colour(1), "face_colour") == std::optional<Vec3>(red), "untrim: the top lost its red");
        check(must(out.face_id(1), "face_id") == must(cube.face_id(1), "face_id"), "untrim: the top lost its id");
    }
    Solid bored = must(cube.cut(must(must(Solid::cylinder(2, 20), "cylinder").translate(0, 0, -10), "translate")), "cut");
    std::uint32_t top = 0;
    for (std::uint32_t f = 0; f < bored.face_count(); ++f) {
        if (std::abs(must(bored.face_inner_point(f), "face_inner_point").point[2] - 5) < 1e-9) top = f;
    }
    Solid open = must(bored.untrim(top, bs::Untrim::holes), "untrim holes");
    check(open.face_count() == bored.face_count() && !must(open.mass(), "mass").closed, "untrim holes: " + num(open.face_count()) + " faces");
    check(std::abs(area_of(must(open.face_sheet(top), "face_sheet")) - 100) <= 1e-6, "untrim holes: the top is not the whole square");

    std::vector<Solid> sheets = must(cube.unstitch(), "unstitch");
    check(sheets.size() == 6, "unstitch: " + num(static_cast<double>(sheets.size())) + " sheets");
    for (const Solid& s : sheets) check(s.face_count() == 1 && std::abs(area_of(s) - 100) <= 1e-6, "unstitch: a sheet not one 10 x 10 face");
    std::vector<Solid> alone = must(cube.unstitch({1u}), "unstitch top");
    check(alone.size() == 2 && alone[0].face_count() == 1 && alone[1].face_count() == 5, "unstitch top: not the top, then the other five");
    check(must(alone[0].face_colour(0), "face_colour") == std::optional<Vec3>(red), "unstitch top: the top lost its red");
    std::vector<Solid> two = must(cube.unstitch({1u, 2u}, true), "unstitch together");
    check(two.size() == 2 && two[0].face_count() == 2 && two[1].face_count() == 4, "unstitch together: not two faces, then four");

    std::uint32_t edge = 0;
    for (const bs::Edge& e : must(cube.edge_rows(), "edges")) {
        if (std::find(e.faces.begin(), e.faces.end(), 1u) != e.faces.end()) {
            edge = e.index;
            break;
        }
    }
    Solid ruled = must(cube.ruled_from_edges({edge}, bs::Ruling::normal, 2), "ruled_from_edges");
    check(ruled.face_count() == 1 && std::abs(area_of(ruled) - 20) <= 1e-6, "ruled_from_edges: area " + num(area_of(ruled)));
    Solid other = must(cube.ruled_from_edges({edge}, bs::Ruling::normal, 2, 0, std::nullopt, true), "ruled_from_edges alternate");
    check(must(ruled.face_colour(0), "face_colour") != must(other.face_colour(0), "face_colour"),
          "ruled_from_edges: both faces took one colour");
    Solid up = must(cube.ruled_from_edges({edge}, bs::Ruling::direction, 3, 0, Vec3{0, 0, 1}), "ruled_from_edges direction");
    check(std::abs(area_of(up) - 30) <= 1e-6, "ruled_from_edges direction: area " + num(area_of(up)));

    const double r = 2;
    const double h = 5;
    Solid can = must(Solid::cylinder(r, h), "cylinder");
    std::uint32_t wall = 0;
    for (std::uint32_t f = 0; f < can.face_count(); ++f) {
        Vec3 p = must(can.face_inner_point(f), "face_inner_point").point;
        if (std::abs(std::hypot(p[0], p[1]) - r) < 1e-9 && p[2] > 0 && p[2] < h) wall = f;
    }
    Solid painted = must(must(can.coloured(red, wall), "coloured").track(), "track");
    Solid reseamed = must(painted.change_seam(wall, 1.0), "change_seam");
    check(reseamed.face_count() == can.face_count() && std::abs(must(reseamed.mass(), "mass").volume - PI * r * r * h) <= 1e-9 * PI * r * r * h,
          "change_seam: the shape changed");
    check(must(reseamed.face_colour(wall), "face_colour") == std::optional<Vec3>(red), "change_seam: the wall lost its red");
    check(must(reseamed.face_id(wall), "face_id") == must(painted.face_id(wall), "face_id"), "change_seam: the wall lost its id");

    NurbsSurface left = patch(0, 1);
    NurbsSurface right = patch(1, 2);
    NurbsSurface merged = must(left.merge(right), "merge");
    std::pair<std::pair<double, double>, std::pair<double, double>> d = must(merged.domain(), "domain");
    Vec3 corner = must(merged.point_at(d.first.second, d.second.second), "point_at");
    check(std::abs(corner[0] - 2) <= 1e-12 && std::abs(corner[1] - 1) <= 1e-12 && std::abs(corner[2]) <= 1e-12, "merge: the far corner is not (2, 1, 0)");
    Solid sheet = must(must(must(left.to_sheet(), "to_sheet").coloured(red), "coloured")
                           .merge_surfaces(must(must(right.to_sheet(), "to_sheet").coloured(blue), "coloured")),
                       "merge_surfaces");
    check(sheet.face_count() == 1 && std::abs(area_of(sheet) - 2) <= 1e-9, "merge_surfaces: area " + num(area_of(sheet)));
    check(must(sheet.face_colour(0), "face_colour") == std::optional<Vec3>(red), "merge_surfaces: not this sheet's red");
    std::vector<NurbsSurface> tweens = must(left.tween(patch(0, 1, 4), 3), "tween");
    check(tweens.size() == 3, "tween: " + num(static_cast<double>(tweens.size())) + " surfaces");
    for (std::size_t i = 0; i < tweens.size(); ++i) {
        double z = must(tweens[i].point_at(0.5, 0.5), "point_at")[2];
        check(std::abs(z - static_cast<double>(i + 1)) <= 1e-12, "tween: surface " + num(static_cast<double>(i)) + " at z " + num(z));
    }

    Solid plain = must(Solid::cuboid(10, 10, 10), "cuboid");
    refused(plain.untrim(99), "untrim: ", "", "untrim a face out of range");
    refused(plain.unstitch({99u}), "unstitch: ", "", "unstitch a face out of range");
    refused(plain.unstitch({1u, 1u}), "unstitch: ", "", "unstitch a face twice");
    refused(plain.ruled_from_edges({}, bs::Ruling::normal), "ruled_from_edges: ", "", "ruled_from_edges with no edges");
    refused(plain.ruled_from_edges({999u}, bs::Ruling::normal), "ruled_from_edges: ", "", "ruled_from_edges an edge out of range");
    refused(plain.ruled_from_edges({0u}, bs::Ruling::normal, 0), "ruled_from_edges: ", "", "ruled_from_edges a distance 0");
    refused(plain.ruled_from_edges({0u}, bs::Ruling::direction, 1, 0, Vec3{0, 0, 0}), "ruled_from_edges: ", "", "a zero direction");
    refused(plain.ruled_from_edges({0u}, bs::Ruling::direction), "ruled_from_edges: ", "", "ruling direction with no direction");
    refused(plain.ruled_from_edges({0u}, bs::Ruling::normal, 1, 0, Vec3{0, 0, 1}), "ruled_from_edges: ", "", "a direction not read");
    refused(plain.change_seam(99, 1.0), "change_seam: ", "", "change_seam a face out of range");
    refused(plain.change_seam(1, 1.0), "change_seam: ", "", "change_seam a plane");
    refused(plain.merge_surfaces(must(patch(0, 1).to_sheet(), "to_sheet")), "merge_surfaces: ", "", "merge_surfaces a box");
    refused(patch(0, 1).merge(patch(5, 6)), "nurbs_surface_merge: ", "", "merge with no side shared");
    refused(patch(0, 1).tween(patch(5, 6), 0), "nurbs_surface_tween: ", "", "tween a count of 0");
    return {};
}

// 6h': the pinned surface tween every wrapper repeats: `a` flat at z = 0, `b` a twisted net above
// it (z 4, 5, 6, 8 at its corners), `b_raw` that net with u and v swapped; `corner` is the point at
// (u end, v start)
static Vec3 corner_of(const NurbsSurface& s) {
    std::pair<std::pair<double, double>, std::pair<double, double>> d = must(s.domain(), "domain");
    return must(s.point_at(d.first.second, d.second.first), "point_at");
}

static bool near3(const Vec3& p, const Vec3& q) {
    return std::sqrt((p[0] - q[0]) * (p[0] - q[0]) + (p[1] - q[1]) * (p[1] - q[1]) + (p[2] - q[2]) * (p[2] - q[2])) <= 1e-9;
}

static Result<void> surface_tween_with_lines_up_and_samples() {
    NurbsSurface a = patch(0, 1);
    NurbsSurface b = must(NurbsSurface::make({{0, 0, 4}, {0, 1, 5}, {1, 0, 6}, {1, 1, 8}}, {2, 2}, 1, 1), "b");
    NurbsSurface b_raw = must(NurbsSurface::make({{0, 0, 4}, {1, 0, 6}, {0, 1, 5}, {1, 1, 8}}, {2, 2}, 1, 1), "b_raw");
    std::pair<NurbsSurface, std::uint32_t> lined = must(b_raw.lined_up_with(a), "lined_up_with");
    check(lined.second == 4, "lined_up_with: orientation " + num(lined.second) + ", wanted 4");
    check(near3(corner_of(lined.first), {1, 0, 6}), "lined_up_with: the corner is not (1, 0, 6)");
    check(must(b.lined_up_with(a), "lined_up_with").second == 0, "lined_up_with: b is not as given");
    const std::pair<std::string, std::optional<std::uint32_t>> methods[] = {
        {"plain", std::nullopt}, {"matching", std::nullopt}, {"sampling", 4u}, {"arc_length", 4u}};
    for (const auto& m : methods) {
        std::vector<NurbsSurface> aligned = must(a.tween(b_raw, 3, m.first, m.second, true), "tween aligned");
        check(aligned.size() == 3 && near3(corner_of(aligned[1]), {1, 0, 3}), "tween " + m.first + " aligned: the corner is not (1, 0, 3)");
        std::vector<NurbsSurface> given = must(a.tween(b_raw, 3, m.first, m.second), "tween as given");
        check(near3(corner_of(given[1]), {0.5, 0.5, 2.5}), "tween " + m.first + " as given: the corner is not (0.5, 0.5, 2.5)");
    }
    refused(a.tween(b, 1, "sampling", 2u), "nurbs_surface_tween_with: ", "at least 3 samples", "tween two samples");
    refused(a.tween(b, 0, "matching", std::nullopt, true), "nurbs_surface_tween_with: ", "", "tween_with a count of 0");
    refused(a.tween(b, 1, "rigid"), "nurbs_surface_tween_with: ", "method must be one of", "tween an unknown method");
    refused(a.tween(b, 1, "sampling"), "nurbs_surface_tween_with: ", "needs samples", "tween sampling without samples");
    refused(a.tween(b, 1, "matching", 4u), "nurbs_surface_tween_with: ", "samples is read only", "tween matching with samples");
    return {};
}

// 6i: shape healing (OCCT's ShapeUpgrade_ShapeDivide*, ShapeFix_FixSmallSolid, BRepTools_ReShape)
// -- faces divided, small solids healed away, sub-shapes reshaped; paint follows each piece's face
static Result<void> faces_divided_small_solids_healed_and_reshaped() {
    const Vec3 red{1, 0, 0};
    const double r = 2;
    const double h = 5;
    Solid can = must(Solid::cylinder(r, h), "cylinder");
    std::uint32_t wall = 0;
    for (std::uint32_t f = 0; f < can.face_count(); ++f) {
        Vec3 p = must(can.face_inner_point(f), "face_inner_point").point;
        if (std::abs(std::hypot(p[0], p[1]) - r) < 1e-9 && p[2] > 0 && p[2] < h) wall = f;
    }
    Solid painted = must(can.coloured(red, wall), "coloured");
    const double want = PI * r * r * h;
    Solid quarters = must(painted.divide_faces(bs::Divide::closed, 4), "divide_faces closed");
    bs::Mass qm = must(quarters.mass(), "mass");
    check(quarters.face_count() == can.face_count() + 3 && qm.closed && std::abs(qm.volume - want) <= 1e-9 * want,
          "divide_faces closed: " + num(quarters.face_count()) + " faces, volume " + num(qm.volume));
    std::uint32_t reds = 0;
    for (std::uint32_t f = 0; f < quarters.face_count(); ++f) {
        if (must(quarters.face_colour(f), "face_colour") == std::optional<Vec3>(red)) ++reds;
    }
    check(reds == 4, "divide_faces closed: " + num(reds) + " red pieces");
    check(must(painted.divide_faces(bs::Divide::closed), "divide_faces halves").face_count() == can.face_count() + 1, "divide_faces closed: not halves");
    check(must(can.divide_faces(bs::Divide::angle, PI / 3), "divide_faces angle").face_count() == can.face_count() + 5, "divide_faces angle: not sixths");
    Solid cube = must(Solid::cuboid(10, 10, 10), "cuboid");
    Solid halves = must(cube.divide_faces(bs::Divide::area, 50), "divide_faces area");
    check(halves.face_count() == 12 && std::abs(must(halves.mass(), "mass").volume - 1000) <= 1e-6, "divide_faces area: " + num(halves.face_count()) + " faces");
    check(must(cube.divide_faces(bs::Divide::continuity), "divide_faces continuity").face_count() == 6, "divide_faces continuity: a box divided");

    Solid crumb = must(must(Solid::cuboid(1, 1, 1), "cuboid").translate(20, 0, 0), "translate");
    Solid two = must(cube.join(crumb), "join");
    check(must(two.lumps(), "lumps").size() == 2, "heal_small_solids: the crumb is not a solid of its own");
    bs::SmallSolidsHealed gone = must(two.heal_small_solids(2.0, std::nullopt, bs::SmallSolidMode::remove), "heal_small_solids remove");
    check(gone.removed == 1 && gone.merged == 0 && gone.kept == 0, "heal_small_solids remove: counts " + num(gone.removed) + " " + num(gone.merged) + " " + num(gone.kept));
    check(gone.solid.face_count() == 6 && std::abs(volume_of(gone.solid) - 1000) <= 1e-6, "heal_small_solids remove: volume " + num(volume_of(gone.solid)));
    bs::SmallSolidsHealed kept = must(two.heal_small_solids(std::nullopt, 0.5, bs::SmallSolidMode::merge), "heal_small_solids merge");
    check(kept.removed == 0 && kept.merged == 0 && kept.kept == 1 && kept.solid.face_count() == 12, "heal_small_solids merge: the crumb not kept");
    bs::SmallSolidsHealed either = must(two.heal_small_solids(2.0), "heal_small_solids merge_else_remove");
    check(either.removed == 1 && either.solid.face_count() == 6, "heal_small_solids merge_else_remove: the crumb not removed");

    bs::Reshape topless;
    topless.remove_faces = {1u};
    Solid open = must(cube.reshape(topless), "reshape remove");
    check(open.face_count() == 5 && !must(open.mass(), "mass").closed, "reshape remove: " + num(open.face_count()) + " faces");
    Solid lid = must(must(must(Solid::cuboid(10, 10, 10), "cuboid").coloured(red), "coloured").face_sheet(1), "face_sheet");
    bs::Reshape relid;
    relid.replace_faces.push_back({1u, std::cref(lid)});
    Solid closed = must(cube.reshape(relid), "reshape replace");
    bs::Mass cm = must(closed.mass(), "mass");
    check(closed.face_count() == 6 && cm.closed && std::abs(cm.volume - 1000) <= 1e-6, "reshape replace: " + num(closed.face_count()) + " faces, volume " + num(cm.volume));

    refused(cube.divide_faces(bs::Divide::closed, 1), "divide_faces: ", "", "divide_faces into one piece");
    refused(cube.divide_faces(bs::Divide::closed, 65), "divide_faces: ", "", "divide_faces into 65 pieces");
    refused(cube.divide_faces(bs::Divide::area, -1), "divide_faces: ", "", "divide_faces a negative area");
    refused(cube.divide_faces(bs::Divide::angle), "divide_faces: ", "", "divide_faces angle with no figure");
    refused(cube.heal_small_solids(std::nullopt), "heal_small_solids: ", "", "heal_small_solids with no threshold");
    refused(two.heal_small_solids(1e6), "heal_small_solids: ", "", "heal_small_solids with every solid small");
    NurbsCurve edge_line = line({-5, -5, 5}, {5, -5, 5});
    bs::Reshape nothing;
    bs::Reshape twice;
    twice.remove_faces = {1u, 1u};
    bs::Reshape far_face;
    far_face.remove_faces = {99u};
    bs::Reshape far_edge;
    far_edge.remove_edges = {999u};
    bs::Reshape far_curve;
    far_curve.replace_edges.push_back({999u, std::cref(edge_line)});
    bs::Reshape far_vertex;
    far_vertex.remove_vertices = {999u};
    bs::Reshape far_point;
    far_point.replace_vertices.push_back({999u, Vec3{0, 0, 0}});
    refused(cube.reshape(nothing), "reshape: ", "", "reshape asked nothing");
    refused(cube.reshape(twice), "reshape: ", "", "reshape a face twice");
    refused(cube.reshape(far_face), "reshape: ", "", "reshape a face out of range");
    refused(cube.reshape(far_edge), "reshape: ", "", "reshape an edge out of range");
    refused(cube.reshape(far_curve), "reshape: ", "", "reshape a curve onto an edge out of range");
    refused(cube.reshape(far_vertex), "reshape: ", "", "reshape a vertex out of range");
    refused(cube.reshape(far_point), "reshape: ", "", "reshape a point onto a vertex out of range");
    return {};
}

// The full circle of radius `r` about `centre` in the plane of `x`, `y`: nine rational quadratic
// points.
static NurbsCurve rational_circle(const Vec3& centre, const Vec3& x, const Vec3& y, double r) {
    double h = std::sqrt(0.5);
    const double ab[9][2] = {{1, 0}, {1, 1}, {0, 1}, {-1, 1}, {-1, 0}, {-1, -1}, {0, -1}, {1, -1}, {1, 0}};
    std::vector<Vec3> points;
    for (int i = 0; i < 9; ++i) {
        Vec3 p{};
        for (int k = 0; k < 3; ++k) p[k] = centre[k] + r * (ab[i][0] * x[k] + ab[i][1] * y[k]);
        points.push_back(p);
    }
    return must(NurbsCurve::make(points, 2, std::vector<double>{1, h, 1, h, 1, h, 1, h, 1},
                                 std::vector<double>{0, 0, 0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1, 1, 1}),
                "rational circle");
}

// 6g: rail_revolve scales a tube round an elliptic rail; a box spins to a rectangle exactly
static Result<void> rail_revolve_and_spun_profile() {
    NurbsCurve tube = rational_circle({3, 0, 0}, {1, 0, 0}, {0, 0, 1}, 1);
    NurbsCurve rail = rational_circle({0, 0, 0}, {1, 0, 0}, {0, 1, 0}, 6);
    const bs::AxisLine z_axis{Vec3{0, 0, 0}, Vec3{0, 0, 1}};
    NurbsSurface surface = must(NurbsSurface::rail_revolve(tube, rail, z_axis), "NurbsSurface::rail_revolve");
    check(!surface.fit_error(), "rail_revolve: an exact surface carries a fit error");
    Solid sheet = must(Solid::rail_revolve(tube, rail, z_axis), "Solid::rail_revolve sheet");
    Solid body = must(Solid::rail_revolve(tube, rail, z_axis, false, true), "Solid::rail_revolve solid");
    // The torus 3 / 1 scaled 1.5 across the axis: 1.5^2 of 2 pi^2 R r^2.
    double volume = must(body.mass(), "mass").volume;
    double want = 2 * PI * PI * 3 * 2.25;
    check(std::abs(volume - want) <= 1e-6 * want, "rail_revolve: the body's volume " + num(volume));
    check(sheet.face_count() == 1, "rail_revolve: the sheet's faces");
    refused(Solid::rail_revolve(line({4, 0, -1}, {4, 0, 1}), rail, z_axis, false, true), "rail_revolve: a solid wants a closed profile", "",
            "rail_revolve of an open profile");
    refused(NurbsSurface::rail_revolve(tube, rail, bs::AxisLine{Vec3{0, 0, 0}, Vec3{0, 0, 0}}), "nurbs_surface_rail_revolve: ", "",
            "rail_revolve about no direction");

    Solid box = must(must(Solid::cuboid(1, 1, 1), "cuboid").translate(1.5, 0, 0.5), "translate");
    Solids one{std::cref(box)};
    bs::SpunProfile spun = must(bs::spun_profile(one, z_axis, Vec3{1, 0, 0}), "spun_profile");
    check(spun.profiles.size() == 1 && spun.fitted == 0 && spun.deviation == 0.0,
          "spun_profile: " + std::to_string(spun.profiles.size()) + " profiles, " + std::to_string(spun.fitted) + " fitted");
    double area = must(spun.profiles[0].area_properties(), "area_properties").area;
    check(std::abs(area - (std::sqrt(4.25) - 1)) <= 1e-10, "spun_profile: the rectangle's area " + num(area));
    refused(bs::spun_profile(one, z_axis, Vec3{0, 0, 3}), "spun_profile: the direction runs along the axis", "", "spun_profile along the axis");
    refused(bs::spun_profile(Solids{}, z_axis, Vec3{1, 0, 0}), "spun_profile: no solids", "", "spun_profile of nothing");
    return {};
}

// 6i: replace faces -- the 10-cube's top replaced by a 2-cube's top raised to z = 8 is a 10 x 10 x
// 13 box, the new face last in the replaced face's paint; extend faces to connect and replace
// faces name their refusals
static Result<void> replace_faces_raises_a_cube_top() {
    const Vec3 red{1, 0, 0};
    const Vec3 blue{0, 0, 1};
    Solid cube = must(must(must(Solid::cuboid(10, 10, 10), "cuboid").coloured(blue), "coloured").coloured(red, 1u), "coloured top");
    Solid block = must(must(Solid::cuboid(2, 2, 2), "cuboid").translate(0, 0, 7), "translate");
    Solid out = must(cube.replace_faces({1u}, block, 1), "replace_faces");
    bs::Mass m = must(out.mass(), "mass");
    check(out.face_count() == 6 && m.closed && std::abs(m.volume - 1300) <= 1e-6 * 1300,
          "replace_faces: " + num(out.face_count()) + " faces, volume " + num(m.volume));
    check(must(out.face_colour(5), "face_colour") == std::optional<Vec3>(red), "replace_faces: the new face is not last in red");

    Solid plain = must(Solid::cuboid(10, 10, 10), "cuboid");
    refused(plain.replace_faces({}, block, 1), "replace_faces: ", "", "replace_faces with no faces");
    refused(plain.replace_faces({99u}, block, 1), "replace_faces: ", "", "replace_faces a face out of range");
    refused(plain.replace_faces({1u}, block, 99), "replace_faces: ", "", "replace_faces a target face out of range");
    refused(plain.extend_faces_to_connect(0, 0), "extend_faces_to_connect: ", "", "extend_faces_to_connect the same face");
    refused(plain.extend_faces_to_connect(0, 99), "extend_faces_to_connect: ", "", "extend_faces_to_connect a face out of range");
    return {};
}

// 7: continuity_match_and_blend
static Result<void> continuity_match_and_blend() {
    Solid a = must(Solid::loft_curves(many(line({-1, 0, 0}, {0, 0, 0}), line({-1, 1, 0}, {0, 1, 0})), 1), "a");
    Solid b = must(Solid::loft_curves(many(line({0, 0, 0}, {0, 0, 1}), line({0, 1, 0}, {0, 1, 1})), 1), "b");
    Continuity r = must(a.continuity("u1", b, "u0", 0, 0, 32), "continuity");
    check(r.gap <= 1e-12 && std::fabs(r.angle - PI / 2) <= 1e-9 && r.samples >= 33, "a meets b square: angle " + num(r.angle));
    Solid m = must(a.match("u1", b, "u0", 1), "matched");
    r = must(m.continuity("u1", b, "u0"), "matched continuity");
    check(r.gap <= 1e-10 && r.angle <= 1e-8, "matched at G1: gap " + num(r.gap) + ", angle " + num(r.angle));
    Solid blend = must(Solid::blend_sides(a, "u0", b, "u1", 2), "blend_sides");
    r = must(blend.continuity("v0", a, "u0"), "blend continuity");
    check(r.gap <= 1e-10 && r.angle <= 1e-8 && r.curvature <= 1e-6, "blend at G2: " + num(r.gap) + ", " + num(r.angle) + ", " + num(r.curvature));
    refused(a.continuity("w2", b, "u0"), "a side is 'u0', 'u1', 'v0' or 'v1', not 'w2'", "", "continuity side");
    refused(a.match("u1", b, "u0", 3), "match_side: ", "", "match_side level 3");
    return {};
}

// 8: n_sided_patch_fills_a_pentagon_of_strips
static Result<void> n_sided_patch_fills_a_pentagon_of_strips() {
    // Five flat strips round a pentagon in z = 0, each lofted from a side outward: the hole's
    // side is each loft's "v0". Given every way the wrapper takes a boundary.
    std::vector<Vec3> corners;
    for (int k = 0; k < 5; ++k) {
        double a = 2 * PI * k / 5 + 0.1 * std::sin(3.0 * k);
        corners.push_back({std::cos(a), std::sin(a), 0.0});
    }
    std::vector<Vec3> outer;
    for (const Vec3& p : corners) outer.push_back({1.6 * p[0], 1.6 * p[1], 0.0});
    std::vector<Solid> strips;
    for (std::size_t i = 0; i < 5; ++i) {
        std::size_t j = (i + 1) % 5;
        strips.push_back(must(Solid::loft_curves(many(line(corners[i], corners[j]), line(outer[i], outer[j])), 1), "strip"));
    }
    NurbsCurve edge = line(corners[3], corners[4]);
    std::vector<PatchBoundary> boundaries = {PatchBoundary(strips[0], "v0"), PatchBoundary(strips[1], "v0", 1),
                                             PatchBoundary(strips[2], "v0", 2, 0, 1.0, 0.0), PatchBoundary(edge),
                                             PatchBoundary(strips[4], "v0", 2, 0)};
    Solid fill = must(Solid::n_sided_patch(boundaries, 1.0, 1e-6), "n_sided_patch");
    check(fill.patch_report().has_value() && !fill.sheet_error(), "the patch has a patch_report and no sheet_error");
    if (!fill.patch_report()) return {};
    const bs::PatchReport& r = *fill.patch_report();
    check(fill.face_count() == 5 && r.faces == 5, "pentagon patch faces " + std::to_string(r.faces));
    check(r.boundary.gap <= 1e-9 && r.boundary.angle <= 1e-6 && r.internal.angle <= 1e-6 && r.corner_angle <= 1e-9,
          "patch report: gap " + num(r.boundary.gap) + ", angle " + num(r.boundary.angle) + ", internal " + num(r.internal.angle) +
              ", corner " + num(r.corner_angle));
    // Face 0 meets strip 0's second half along its v0 side, face 4 the first half along u1.
    const std::pair<std::uint32_t, const char*> sides[2] = {{0, "v0"}, {4, "u1"}};
    for (const std::pair<std::uint32_t, const char*>& fs : sides) {
        Continuity k = must(fill.continuity(fs.second, strips[0], "v0", fs.first), "patch continuity");
        check(k.gap <= 1e-9 && k.angle <= 1e-6, "patch face " + std::to_string(fs.first) + " meets strip 0: gap " + num(k.gap) + ", angle " + num(k.angle));
    }
    // Into the ring: watertight round the hole but where the curve stood in for strip 3.
    JoinedSheets joined = must(Solid::join_sheets(Solids{strips[0], strips[1], strips[2], strips[4], fill}, 1e-6), "ring");
    check(joined.report.refused == 0 && joined.report.naked_after == 4 + 2 + 2,
          "ring: refused " + std::to_string(joined.report.refused) + ", naked_after " + std::to_string(joined.report.naked_after));
    // Every boundary a sheet's side: the curve's place taken by strip 3, the same five faces.
    std::vector<PatchBoundary> whole;
    for (const Solid& s : strips) whole.push_back(PatchBoundary(s, "v0"));
    Solid all = must(Solid::n_sided_patch(whole, 1.0, 1e-6), "whole");
    check(all.face_count() == 5 && all.patch_report() && all.patch_report()->boundary.angle <= 1e-6, "patch of five sheet sides");
    check(r.boundary.samples > 0 && r.internal.samples > 0, "the reports carry their samples");
    // A level is honoured: strips rising off the hole's plane are met with a kink at G0, tangent at G1.
    std::vector<Solid> raised;
    for (std::size_t i = 0; i < 5; ++i) {
        std::size_t j = (i + 1) % 5;
        raised.push_back(must(Solid::loft_curves(many(line(corners[i], corners[j]), line({outer[i][0], outer[i][1], 0.8}, {outer[j][0], outer[j][1], 0.8})), 1),
                              "raised strip"));
    }
    double cap_area[2] = {0.0, 0.0};
    const std::uint32_t levels[2] = {0, 1};
    for (int k = 0; k < 2; ++k) {
        std::vector<PatchBoundary> ring;
        for (const Solid& s : raised) ring.push_back(PatchBoundary(s, "v0", levels[k]));
        Solid cap = must(Solid::n_sided_patch(ring, 1.0, 1e-6), "raised patch");
        cap_area[k] = area_of(cap);
    }
    check(cap_area[1] - cap_area[0] > 0.1, "G0 leaves the cap flat (" + num(cap_area[0]) + "), G1 lifts it with the strips (" + num(cap_area[1]) + ")");
    refused(Solid::n_sided_patch(std::vector<PatchBoundary>(boundaries.begin(), boundaries.begin() + 2)), "n_sided_patch: ", "",
            "two boundaries");
    refused(Solid::n_sided_patch({PatchBoundary(strips[0], "x0"), PatchBoundary(strips[1], "v0"), PatchBoundary(strips[2], "v0")}),
            "a side is 'u0', 'u1', 'v0' or 'v1', not 'x0'", "", "patch side");
    refused(Solid::n_sided_patch({PatchBoundary(strips[0], "v0", 3), PatchBoundary(strips[1], "v0", 3), PatchBoundary(strips[2], "v0", 3)}),
            "n_sided_patch: ", "", "patch level 3");
    return {};
}

// 9: fillet_surfaces_rolls_a_ball_between_two_sheets
static Result<void> fillet_surfaces_rolls_a_ball_between_two_sheets() {
    std::optional<NurbsCurve> rail_a, rail_b;
    double error = -1.0;
    std::size_t sheet_faces = 0;
    {
        Solid floor = must(Solid::loft_curves(many(line({0, 0, 0}, {4, 0, 0}), line({0, 3, 0}, {4, 3, 0})), 1), "floor");
        Solid wall = must(Solid::loft_curves(many(line({0, 0, 0}, {0, 3, 0}), line({0, 0, 4}, {0, 3, 4})), 1), "wall");
        bool found = false;
        const bool flips[4][2] = {{false, false}, {true, false}, {false, true}, {true, true}};
        for (int i = 0; i < 4; ++i) {
            const bool* f = flips[i];
            Result<SurfaceFillet> got = Solid::fillet_surfaces(floor, wall, 1.0, std::nullopt, f[0], f[1], 1e-4);
            if (!got) continue;
            SurfaceFillet fil = std::move(got).value();
            double px = first_point(fil.rail_a, 0);
            double pz = first_point(fil.rail_a, 2);
            if (px > 0 && std::fabs(pz) <= 1e-9) {
                found = true;
                check(fil.sheet.sheet_error().has_value(), "fillet_surfaces: sheet_error set");
                error = fil.sheet.sheet_error().value_or(-1.0);
                sheet_faces = fil.sheet.face_count();
                rail_a = std::move(fil.rail_a);
                rail_b = std::move(fil.rail_b);
                break;
            }
        }
        check(found, "a flip choice rolls the ball inside the corner");
        refused(Solid::fillet_surfaces(floor, wall, 0.0), "fillet_surfaces: ", "", "fillet_surfaces radius 0");
    }
    // The two sheets are gone; the rails are the caller's.
    if (!rail_a || !rail_b) return {};
    check(sheet_faces == 1 && error >= 0 && error <= 1e-4, "fillet sheet: one face, error " + num(error));
    check(std::fabs(first_point(*rail_a, 0) - 1.0) <= 1e-4, "rail on the floor starts at x = 1");
    check(std::fabs(first_point(*rail_b, 2) - 1.0) <= 1e-4, "rail on the wall starts at z = 1");
    return {};
}

// A floor in two patches (x from -2 to 1.25 and 1.25 to 4, y 0 to 10) joined into one body, and a
// wall x = 0 (z from -2 to 4) crossing it.
static std::pair<Solid, Solid> blend_floor_and_wall() {
    std::vector<Solid> halves;
    const double xs[2][2] = {{-2, 1.25}, {1.25, 4}};
    for (const auto& x : xs)
        halves.push_back(must(Solid::loft_curves(many(line({x[0], 0, 0}, {x[0], 10, 0}), line({x[1], 0, 0}, {x[1], 10, 0})), 1), "half"));
    JoinedSheets floor = must(Solid::join_sheets(Solids{halves[0], halves[1]}, 1e-6), "floor");
    check(floor.report.sewn == 1, "blend floor: one seam sewn");
    Solid wall = must(Solid::loft_curves(many(line({0, 0, -2}, {0, 10, -2}), line({0, 0, 4}, {0, 10, 4})), 1), "wall");
    return {std::move(floor.solid), std::move(wall)};
}

// face_blend_rolls_across_a_set_along_a_law
static Result<void> face_blend_rolls_across_a_set_along_a_law() {
    auto [floor, wall] = blend_floor_and_wall();
    const std::vector<std::uint32_t> both = {0, 1}, one = {0};
    std::optional<std::pair<bool, bool>> found;
    const bool flips[4][2] = {{false, false}, {true, false}, {false, true}, {true, true}};
    for (const auto& f : flips) {
        Result<SurfaceFillet> got = Solid::face_blend(floor, both, wall, one, 1.0, f[0], f[1], std::nullopt, std::nullopt, 1e-3);
        if (!got) continue;
        SurfaceFillet blend = std::move(got).value();
        if (first_point(blend.rail_a, 0) > 0 && first_point(blend.rail_b, 2) > 0) {
            found = std::make_pair(f[0], f[1]);
            break;
        }
    }
    check(found.has_value(), "face_blend: a flip choice rolls the ball inside the corner");
    if (!found) return {};
    auto [fa, fb] = *found;
    // a radius from 1 to 1.5: the rail on the floor runs 1 to 1.5 from the wall, past the patches' seam at 1.25
    SurfaceFillet law = must(Solid::face_blend(floor, both, wall, one, std::vector<std::pair<double, double>>{{0.0, 1.0}, {1.0, 1.5}}, fa, fb,
                                               std::nullopt, std::nullopt, 1e-3),
                             "face_blend law");
    std::pair<double, double> d = must(law.rail_a.domain(), "domain");
    double x0 = must(law.rail_a.point(d.first), "point")[0], x1 = must(law.rail_a.point(d.second), "point")[0];
    if (x0 > x1) std::swap(x0, x1);
    check(std::fabs(x0 - 1.0) <= 1e-3 && std::fabs(x1 - 1.5) <= 1e-3, "face_blend law: rail from " + num(x0) + " to " + num(x1));
    double error = law.sheet.sheet_error().value_or(-1.0);
    check(error >= 0 && error <= 1e-3, "face_blend law: sheet_error " + num(error));
    // a hold line on the floor at x = 1.5 sets the radius: 1.5
    NurbsCurve hold = line({1.5, 1, 0}, {1.5, 9, 0});
    SurfaceFillet held = must(Solid::hold_line_blend(floor, both, hold, wall, one, fa, fb, 1e-3), "hold_line_blend");
    std::pair<double, double> e = must(held.rail_b.domain(), "domain");
    check(std::fabs(must(held.rail_b.point(e.first), "point")[2] - 1.5) <= 1e-3 &&
              std::fabs(must(held.rail_b.point(e.second), "point")[2] - 1.5) <= 1e-3,
          "hold_line_blend: the wall rail at z = 1.5");
    // the styled blend between two hold lines leaves each face along it
    NurbsCurve other = line({0, 1, 1.5}, {0, 9, 1.5});
    Solid styled = must(Solid::styled_blend(floor, both, hold, wall, one, other, 2), "styled_blend");
    check(styled.face_count() == 1, "styled_blend: one face");
    refused(Solid::styled_blend(floor, both, hold, wall, one, other, 3), "styled_blend: ", "", "styled_blend level 3");
    refused(Solid::face_blend(floor, both, wall, one, std::vector<std::pair<double, double>>{{0.0, 1.0}, {0.0, 2.0}}), "face_blend: ", "",
            "face_blend law out of order");
    refused(Solid::face_blend(floor, both, wall, one, 1.0, false, false, 0x80000000u), "face_blend: ", "out of range", "face_blend cliff edge");
    return {};
}

// The straight edge whose axis_of_edge starts on the line through `position` (NaN: any) and runs
// along `direction` (either way).
static std::uint32_t line_edge(const Solid& solid, const Vec3& position, const Vec3& direction) {
    std::vector<bs::Edge> edges = must(solid.edge_rows(), "edges");
    for (std::uint32_t e = 0; e < edges.size(); ++e) {
        Result<bs::Ray> ax = solid.axis_of_edge(e);
        if (!ax) continue;
        Vec3 p = ax->position(), d = ax->direction();
        bool on = true;
        for (int i = 0; i < 3; ++i) {
            if (!std::isnan(position[i]) && !(std::fabs(p[i] - position[i]) < 1e-9)) on = false;
        }
        if (on && std::fabs(std::fabs(d[0] * direction[0] + d[1] * direction[1] + d[2] * direction[2]) - 1) < 1e-9) return e;
    }
    std::fprintf(stderr, "FAIL: no such edge\n");
    std::exit(1);
}

// blends_labelled_and_made_again_in_the_other_order, and notch as a feature kind
static Result<void> blends_labelled_and_made_again_in_the_other_order() {
    double nan = std::nan("");
    Solid block = must(Solid::cuboid(30, 20, 12), "block");
    Solid rounded = must(block.fillet({line_edge(block, {nan, -10, 6}, {1, 0, 0})}, 3), "round 3");
    Solid two = must(rounded.fillet({line_edge(rounded, {nan, 10, -6}, {1, 0, 0})}, 1), "round 1");
    std::vector<std::uint32_t> rounds;
    for (std::uint32_t f = 0; f < two.face_count(); ++f)
        if (must(two.face_kind(f), "face_kind") == "cylinder") rounds.push_back(f);
    check(rounds.size() == 2, "two rounds");
    if (rounds.size() != 2) return {};
    Solid labelled = must(two.label_blends(), "label_blends");
    std::vector<double> sizes;
    for (std::uint32_t f : rounds) {
        check(must(labelled.face_attribute(f, "blend"), "blend") == std::optional<std::string>("round"), "label_blends: blend round");
        sizes.push_back(std::stod(must(labelled.face_attribute(f, "blend_size"), "blend_size").value_or("nan")));
    }
    std::sort(sizes.begin(), sizes.end());
    check(std::fabs(sizes[0] - 1.0) <= 1e-9 && std::fabs(sizes[1] - 3.0) <= 1e-9, "label_blends: sizes 1 and 3");
    for (std::uint32_t f = 0; f < two.face_count(); ++f)
        if (f != rounds[0] && f != rounds[1]) check(!must(labelled.face_attribute(f, "blend"), "blend"), "label_blends: no label off the rounds");
    check(!must(must(two.label_blends({bs::FeatureKind::chamfer}), "chamfers").face_attribute(rounds[0], "blend"), "blend"),
          "label_blends chamfer: a round unlabelled");
    check(!must(must(two.label_blends({bs::FeatureKind::notch}), "notches").face_attribute(rounds[0], "blend"), "blend"),
          "label_blends notch: a round unlabelled");
    check(must(two.detect_features({bs::FeatureKind::notch}), "detect notches").empty(), "detect_features notch: none on convex rounds");
    check(static_cast<std::uint32_t>(bs::FeatureKind::notch) == 32, "notch is bit 32");
    refused(two.label_blends({bs::FeatureKind::hole}), "label_blends: ", "", "label_blends hole");
    Solid swapped = must(two.reorder_blends(rounds[0], rounds[1]), "reorder_blends");
    check(must(swapped.is_watertight(), "watertight") && swapped.face_count() == two.face_count(), "reorder_blends: watertight, same faces");
    double v = volume_of(two);
    check(std::fabs(volume_of(swapped) - v) <= 1e-9 * v, "reorder_blends: volume " + num(volume_of(swapped)) + " vs " + num(v));
    refused(two.reorder_blends(rounds[0], rounds[0]), "reorder_blends: ", "", "reorder_blends same round");
    return {};
}

// Two bicubic patches -- a fender's top and a door's side -- sharing the crease row, joined.
static Solid fender_and_door() {
    double length = 400.0;
    std::vector<NurbsCurve> a_rows, b_rows;
    const double ys[4] = {0.0, length / 3, 2 * length / 3, length};
    for (double y : ys) {
        double s = std::sin(PI * y / length);
        Vec3 c = {150.0 + 8.0 * s, y, 6.0 * s};
        a_rows.push_back(must(NurbsCurve::make({{0.0, y, 10.0}, {50.0, y, 14.0}, {100.0, y, 12.0}, c}, 3), "a row"));
        b_rows.push_back(must(NurbsCurve::make({c, {c[0] + 14, y, c[2] - 60}, {c[0] + 10, y, c[2] - 130}, {c[0] - 4, y, c[2] - 200}}, 3), "b row"));
    }
    Solid a = must(Solid::loft_curves(a_rows, 3, true), "fender");
    Solid b = must(Solid::loft_curves(b_rows, 3, true), "door");
    JoinedSheets joined = must(Solid::join_sheets(Solids{a, b}, 1e-6), "fender and door");
    check(joined.report.sewn == 1, "fender and door: one crease sewn");
    return std::move(joined.solid);
}

// 10: fillet_rounds_a_spline_edge_at_a_constant_and_a_varying_radius
static Result<void> fillet_rounds_a_spline_edge_at_a_constant_and_a_varying_radius() {
    Solid shell = fender_and_door();
    std::vector<std::uint32_t> crease;
    std::string kind;
    for (const bs::Edge& e : must(shell.edge_rows(), "edges")) {
        if (e.faces.size() == 2) {
            crease.push_back(e.index);
            kind = e.kind;
        }
    }
    check(crease.size() == 1 && kind == "nurbs", "one nurbs crease");
    Solid constant = must(shell.fillet(crease, 12.0, 1e-3), "constant");
    Solid varying = must(shell.fillet(crease, 8.0, 1e-3, {}, 20.0), "varying");
    check(constant.face_count() == 3 && varying.face_count() == 3, "both fillets add a face");
    double sharp = must(shell.mass(1e-6), "mass").area, c = must(constant.mass(1e-6), "mass").area, v = must(varying.mass(1e-6), "mass").area;
    check(v < c && c < sharp, "areas: varying " + num(v) + " < constant " + num(c) + " < sharp " + num(sharp));
    // radius_end equal to the radius is the constant fillet.
    Solid same = must(shell.fillet(crease, 12.0, 1e-3, {}, 12.0), "radius_end = radius");
    check(std::fabs(must(same.mass(1e-6), "mass").area - c) < 1e-6, "radius_end equal to radius is the constant fillet");
    // A straight edge takes a varying radius too, on the general rolling ball.
    Solid box_varying = must(must(Solid::cuboid(10, 10, 10), "cuboid").fillet({0}, 1.0, 1e-6, {}, 2.0), "varying radius on a box");
    check(must(box_varying.mass(1e-6), "mass").volume < 1000.0, "a varying radius on a box takes material");
    return {};
}

// 10b: fillet_law with stations at the chain's ends is the varying fillet
static Result<void> fillet_law_with_stations_at_the_ends_is_the_varying_fillet() {
    Solid shell = fender_and_door();
    std::vector<std::uint32_t> crease;
    for (const bs::Edge& e : must(shell.edge_rows(), "edges")) {
        if (e.faces.size() == 2) crease.push_back(e.index);
    }
    Solid varying = must(shell.fillet(crease, 8.0, 1e-3, {}, 20.0), "varying");
    Solid lawed = must(shell.fillet_law(crease, {{0.0, 8.0}, {1.0, 20.0}}, 1e-3), "fillet_law");
    double v = must(varying.mass(1e-6), "mass").area, l = must(lawed.mass(1e-6), "mass").area;
    check(lawed.face_count() == 3 && std::fabs(l - v) < 1e-3, "fillet_law " + num(l) + " against the varying fillet's " + num(v));
    // A swell in the middle takes more than 8 all along and less than 20 all along.
    double swell = must(must(shell.fillet_law(crease, {{0.0, 8.0}, {0.5, 20.0}, {1.0, 8.0}}, 1e-3), "swell").mass(1e-6), "mass").area;
    double low = must(must(shell.fillet(crease, 8.0, 1e-3), "8").mass(1e-6), "mass").area;
    double high = must(must(shell.fillet(crease, 20.0, 1e-3), "20").mass(1e-6), "mass").area;
    check(swell < low && swell > high, "the swell's area " + num(swell) + " between " + num(low) + " and " + num(high));
    refused(shell.fillet_law(crease, {}, 1e-3), "", "at least one station", "no stations");
    // A straight edge takes a law on the general rolling ball.
    Solid box_law = must(must(Solid::cuboid(10, 10, 10), "cuboid").fillet_law({0}, {{0.0, 1.0}, {1.0, 2.0}}), "radius law on a box");
    check(must(box_law.mass(1e-6), "mass").volume < 1000.0, "a radius law on a box takes material");
    return {};
}

// 10c: fillet_chord and fillet_asymmetric round a box edge to their closed forms
static Result<void> fillet_chord_and_fillet_asymmetric_round_a_box_edge() {
    Solid box = must(Solid::cuboid(40, 30, 20), "cuboid");
    std::uint32_t edge = 0, face = 0;
    bool found = false;
    for (const bs::Edge& e : must(box.edge_rows(), "edges")) {
        if (e.kind == "line" && e.faces.size() == 2) {
            edge = e.index;
            face = e.faces[0];
            found = true;
            break;
        }
    }
    check(found, "a box has a line edge");
    double length = must(box.edge_length(edge, 1e-9), "edge_length").length;
    double quarter = 1.0 - std::acos(-1.0) / 4.0, r = 4.0 / std::sqrt(2.0);
    double chorded = volume_of(must(box.fillet_chord({edge}, 4.0), "fillet_chord"));
    double want_chord = 24000.0 - length * r * r * quarter;
    check(std::fabs(chorded - want_chord) <= 1e-6 * want_chord, "fillet_chord's volume " + num(chorded) + " against " + num(want_chord));
    double asym = volume_of(must(box.fillet_asymmetric({edge}, face, 6.0, 2.0), "fillet_asymmetric"));
    double want_asym = 24000.0 - length * 6.0 * 2.0 * quarter;
    check(std::fabs(asym - want_asym) <= 1e-6 * want_asym, "fillet_asymmetric's volume " + num(asym) + " against " + num(want_asym));
    refused(box.fillet_chord({edge}, 0.0), "", "the chord must be positive", "a zero chord");
    refused(box.fillet_asymmetric({edge}, face, 6.0, 0.0), "", "distances must be positive", "a zero distance");
    // A conic of the quarter circle's rho is the round itself.
    double round_ = volume_of(must(box.fillet({edge}, 4.0), "fillet"));
    double rho = std::sqrt(0.5) / (1.0 + std::sqrt(0.5));
    double conic = volume_of(must(box.fillet_shaped({edge}, 4.0, bs::FilletShape::conic, rho, 1e-5), "fillet_shaped"));
    check(std::fabs(conic - round_) <= 1e-6 * round_, "fillet_shaped's conic volume " + num(conic) + " against " + num(round_));
    refused(box.fillet_shaped({edge}, 4.0, bs::FilletShape::conic, 1.5), "", "rho", "a rho past 1");
    // Every edge with each corner set back 5; one edge rounded from 5 past its start to 8 short of its end.
    std::vector<std::uint32_t> every;
    for (const bs::Edge& e : must(box.edge_rows(), "edges")) every.push_back(e.index);
    std::uint32_t set_back = must(box.fillet_setback(every, 2.0, 5.0), "fillet_setback").face_count();
    check(set_back == 66, "fillet_setback gave " + num(set_back) + " faces, want 66");
    std::uint32_t partial = must(box.fillet_partial({edge}, 2.0, 5.0, 8.0), "fillet_partial").face_count();
    check(partial == 9, "fillet_partial gave " + num(partial) + " faces, want 9");
    // An ellipse 6 by 2 across the right angle; a radius law "2 + 2 s" along the edge.
    double ellipse = volume_of(must(box.fillet_elliptical({edge}, face, 6.0, 2.0), "fillet_elliptical"));
    check(std::fabs(ellipse - want_asym) <= 1e-6 * want_asym, "fillet_elliptical's volume " + num(ellipse) + " against " + num(want_asym));
    double law = volume_of(must(box.fillet_law_expr({edge}, "=2 + 2 * s"), "fillet_law_expr"));
    double want_law = 24000.0 - length * quarter * 28.0 / 3.0;
    // The ball's envelope leans out of the sections by the square of the law's slope: to 1e-5.
    check(std::fabs(law - want_law) <= 1e-5 * want_law, "fillet_law_expr's volume " + num(law) + " against " + num(want_law));
    refused(box.fillet_law_expr({edge}, "=2 - 4 * s"), "", "a radius must be positive", "a law through zero");
    // A run-out: 2 short of the start and 3 of the end, each over 4 -- the smoothstep's 13/35 there.
    double run_out = volume_of(must(box.fillet_run_out({edge}, 2.0, 2.0, 3.0, 4.0, 1e-4), "fillet_run_out"));
    double want_run = 24000.0 - quarter * 4.0 * (length - 13.0 + 8.0 * 13.0 / 35.0);
    check(std::fabs(run_out - want_run) <= 1e-6 * want_run, "fillet_run_out's volume " + num(run_out) + " against " + num(want_run));
    // Chamfers on the edge at y = -15, z = 10: varying 2 to 6, the same by a law, by face offset, a corner, two faces.
    auto volume6 = [](Result<Solid> made, const std::string& what) { return must(must(std::move(made), what).mass(1e-6), "mass").volume; };
    std::optional<bs::Edge> front;
    for (const bs::Edge& e : must(box.edge_rows(), "edges")) {
        bool at = e.is_line();
        for (const std::array<bs::Vec3, 2>& seg : e.segments)
            for (const bs::Vec3& p : seg) at = at && std::fabs(p[1] + 15.0) < 1e-9 && std::fabs(p[2] - 10.0) < 1e-9;
        if (at) {
            front = e;
            break;
        }
    }
    check(front.has_value(), "a box has an edge at y = -15, z = 10");
    double varying = volume6(box.chamfer_varying({front->index}, 2.0, 6.0), "chamfer_varying");
    double want_varying = 24000.0 - 40.0 * (4.0 + 12.0 + 36.0) / 6.0;
    check(std::fabs(varying - want_varying) <= 1e-4 * want_varying, "chamfer_varying's volume " + num(varying) + " against " + num(want_varying));
    double claw = volume6(box.chamfer_law({front->index}, {{0.0, 2.0}, {1.0, 6.0}}), "chamfer_law");
    check(std::fabs(claw - varying) <= 1e-6 * varying, "chamfer_law's volume " + num(claw) + " against " + num(varying));
    double offset = volume6(box.chamfer_offset(every, 2.0), "chamfer_offset"), even = volume6(box.chamfer(every, 2.0), "chamfer");
    check(std::fabs(offset - even) <= 1e-9, "chamfer_offset's volume " + num(offset) + " against " + num(even));
    std::optional<std::uint32_t> corner = must(box.find_vertex({20.0, 15.0, 10.0}, 1e-6), "find_vertex");
    check(corner.has_value(), "a box has a vertex at (20, 15, 10)");
    double cut = volume6(box.chamfer_vertex(corner.value_or(0), {2.0, 3.0, 4.0}), "chamfer_vertex");
    check(std::fabs(cut - 23996.0) <= 1e-7, "chamfer_vertex's volume " + num(cut));
    double faces = volume6(box.chamfer_faces(front->faces[0], front->faces[1], 6.0, 2.0), "chamfer_faces");
    check(std::fabs(faces - 23760.0) <= 1e-6 * 23760.0, "chamfer_faces's volume " + num(faces));
    return {};
}

// 10d: fillet_full_round rounds a box's top into a half cylinder; fillet_rule rounds a plate and
// boss's ridges
static Result<void> fillet_full_round_and_fillet_rule_round_by_faces() {
    Solid box = must(Solid::cuboid(40, 6, 12), "cuboid");
    std::uint32_t top = must(box.faces().planar().facing(bs::Z).one(), "top");
    std::uint32_t front = must(box.faces().planar().facing(-bs::Y).one(), "front");
    std::uint32_t back = must(box.faces().planar().facing(bs::Y).one(), "back");
    double rounded = volume_of(must(box.fillet_full_round(front, top, back), "fillet_full_round"));
    double want = 40.0 * 6.0 * 12.0 - 40.0 * 9.0 * (2.0 - std::acos(-1.0) / 2.0);
    check(std::fabs(rounded - want) <= 1e-3 * want, "fillet_full_round's volume " + num(rounded) + " against " + num(want));
    refused(box.fillet_full_round(front, box.face_count() + 3, back), "", "no such face", "a face past the last");
    Solid body = must(must(Solid::cuboid(40, 30, 5), "plate").join(must(must(Solid::cylinder(6, 8), "boss").translate(0, 0, 2.5), "translate")),
                      "join");
    std::vector<std::uint32_t> faces;
    for (std::uint32_t f = 0; f < body.face_count(); ++f) faces.push_back(f);
    double before = volume_of(body);
    double ridged = volume_of(must(body.fillet_rule(faces, 1.0, {}, bs::EdgeRule::convex, 0.05), "fillet_rule"));
    check(ridged < before, "fillet_rule convex: volume " + num(ridged) + " not below " + num(before));
    refused(box.fillet_rule({0, 1, 2, 3, 4, 5}, 1.0, {}, bs::EdgeRule::concave), "", "no edge between the faces matches the rule",
            "a box has no valley");
    return {};
}

// 11: the sheet_error / patch_report fields and the rest of the wrapper-side refusals
static Result<void> sheet_error_and_patch_report_are_set_where_made() {
    Solid box = must(Solid::cuboid(1, 1, 1), "cuboid");
    check(!box.sheet_error() && !box.patch_report(), "a plain solid has neither");
    Solid copy = must(box.translate(1, 0, 0), "translate");
    check(!copy.sheet_error() && !copy.patch_report(), "a transformed solid has neither");
    Solid net = must(Solid::edge_surface(many(line({0, 0, 0}, {1, 0, 0}), line({1, 0, 0}, {1, 1, 0}), line({1, 1, 0}, {0, 1, 0}),
                                            line({0, 1, 0}, {0, 0, 0}))),
                     "edge_surface");
    check(net.sheet_error().has_value() && !net.patch_report(), "edge_surface sets sheet_error only");
    Solid plain = must(Solid::loft_curves(many(line({0, 0, 0}, {1, 0, 0}), line({0, 1, 0}, {1, 1, 0}))), "loft");
    check(!plain.sheet_error(), "loft_curves leaves sheet_error unset");
    // A closed solid refuses a sheet verb by name, not by crashing.
    refused(box.continuity("u0", box, "u0"), "continuity: ", "", "continuity of a box");
    refused(plain.trim_by_curve(line({0, 0, 0}, {1, 0, 0}), "sideways"), "trim_by_curve: keep must be", "", "keep sideways");
    return {};
}

// 12: continuity reports where the worst gap and the worst angle are, each its own point
static Result<void> continuity_says_where() {
    Solid a = must(Solid::loft_curves(many(line({-1, 0, 0}, {0, 0, 0}), line({-1, 1, 0}, {0, 1, 0})), 1), "a");
    // b leaves a's edge at one end and drifts 0.3 off it at the other.
    Solid b = must(Solid::loft_curves(many(line({0, 0, 0}, {0, 0, 1}), line({0, 1, 0.3}, {0, 1, 1.3})), 1), "b");
    Continuity r = must(a.continuity("u1", b, "u0", 0, 0, 33), "continuity");
    // The sides run (0, y, 0) for y in 0..1: the gap grows with y, the angle is the same all along.
    check(std::fabs(r.gap - 0.3) < 0.02 && std::fabs(r.gap_at[0]) < 1e-9 && std::fabs(r.gap_at[1] - 1.0) < 1e-9 && std::fabs(r.gap_at[2]) < 1e-9,
          "the worst gap is at the far end: " + num(r.gap) + " at y = " + num(r.gap_at[1]));
    check(std::fabs(r.angle - PI / 2) < 1e-9 && std::fabs(r.angle_at[1]) < 1e-9,
          "the first sample holds the worst angle: " + num(r.angle) + " at y = " + num(r.angle_at[1]));
    check(r.curvature <= 1e-9 && r.samples >= 33, "two planes differ in no curvature");
    return {};
}

// Every segment start of `e` within `tol` of the circle of radius 5 about (1, -2) (and, with
// `flat`, in z = 0).
static bool on_hole_circle(const bs::Edge& e, double tol, bool flat) {
    for (const std::array<Vec3, 2>& seg : e.segments) {
        const Vec3& a = seg[0];
        if (std::fabs(std::hypot(a[0] - 1, a[1] + 2) - 5) >= tol) return false;
        if (flat && std::fabs(a[2]) >= 1e-6) return false;
    }
    return true;
}

// The 20 x 20 square in z = 0 facing +z with a round hole of radius 5 about (1, -2), and the
// hole's rim edges.
static std::pair<Solid, std::vector<std::uint32_t>> holed_sheet() {
    Solid sheet = rect_sheet({0, 0, 0}, {1, 0, 0}, {0, 1, 0}, 20, 20);
    Solid holed = must(sheet.trim_by_curve(exact_circle({1, -2, 0}, 5), "outside", Vec3{0, 0, -1}, 0.01), "hole");
    std::vector<std::uint32_t> rim;
    for (const bs::Edge& e : must(holed.edge_rows(), "edges")) {
        if (e.faces.size() == 1 && on_hole_circle(e, 1e-6, false)) rim.push_back(e.index);
    }
    if (rim.empty()) {
        std::fprintf(stderr, "FAIL: holed sheet: no rim edges\n");
        std::exit(1);
    }
    return {std::move(holed), std::move(rim)};
}

// 13: a_flange_turns_a_hole_under_and_carries_it_inward
static Result<void> a_flange_turns_a_hole_under_and_carries_it_inward() {
    std::pair<Solid, std::vector<std::uint32_t>> h = holed_sheet();
    const Solid& holed = h.first;
    const std::vector<std::uint32_t>& rim = h.second;
    NurbsCurve under = line({0, 0, 0}, {0, -3, 0});
    // Turned under 3 along the face's normal (+z): the hole's own cylinder, 3 deep, below the sheet.
    Solid wall = must(holed.flange(rim, under, 1e-3, false), "flange under");
    check(wall.face_count() == rim.size() && wall.sheet_error().has_value() && *wall.sheet_error() <= 1e-3,
          "flange: one face per rim edge, sheet_error within the tolerance");
    check(std::fabs(area_of(wall) - 2 * PI * 5 * 3) < 0.05, "flange area " + num(area_of(wall)));
    std::pair<Vec3, Vec3> b = must(wall.bounds(), "bounds");
    check(std::fabs(b.first[2] + 3) < 1e-3 && std::fabs(b.second[2]) < 1e-3 && std::fabs(b.first[0] - (1 - 5)) < 1e-2 &&
              std::fabs(b.second[0] - (1 + 5)) < 1e-2,
          "flange bounds");
    // Carried on outward from the face 2: into the hole, an annulus from radius 5 in to 3.
    Solid ring = must(holed.flange(rim, line({0, 0, 0}, {2, 0, 0}), 1e-3, false), "flange on");
    check(std::fabs(area_of(ring) - PI * (25 - 9)) < 0.05, "annulus area " + num(area_of(ring)));
    // Joined, the sheet's faces come first and the flange is sewn on.
    Solid joined = must(holed.flange(rim, under), "flange joined");
    check(joined.face_count() == holed.face_count() + rim.size(), "joined: the sheet's faces and one per rim edge");
    check(std::fabs(area_of(joined) - (area_of(holed) + 2 * PI * 5 * 3)) < 0.05, "joined area " + num(area_of(joined)));
    // The rim is sewn all the way round: every edge on the hole's circle borders the sheet and the flange.
    std::size_t on_rim = 0;
    bool sewn = true;
    for (const bs::Edge& e : must(joined.edge_rows(), "edges")) {
        if (!on_hole_circle(e, 1e-3, true)) continue;
        ++on_rim;
        std::vector<std::uint32_t> f = e.faces;
        std::sort(f.begin(), f.end());
        if (f != std::vector<std::uint32_t>{0, 1}) sewn = false;
    }
    check(on_rim > 0 && sewn, "every rim edge borders faces 0 and 1");
    return {};
}

// 14: a_liner_runs_a_hole_down_to_a_tilted_floor
static Result<void> a_liner_runs_a_hole_down_to_a_tilted_floor() {
    std::pair<Solid, std::vector<std::uint32_t>> h = holed_sheet();
    const Solid& holed = h.first;
    const std::vector<std::uint32_t>& rim = h.second;
    // The floor z = -7 + 0.1 x, wide enough to catch every point: the wall is 7 - 0.1 x deep,
    // 6.9 on average round a hole centred at x = 1.
    Solid floor = must(Solid::edge_surface(many(line({-20, -20, -9}, {20, -20, -5}), line({20, -20, -5}, {20, 20, -5}),
                                                line({20, 20, -5}, {-20, 20, -9}), line({-20, 20, -9}, {-20, -20, -9}))),
                       "floor");
    Solid wall = must(holed.extrude_to(rim, {0, 0, -1}, floor, 1e-3, false), "liner");
    check(wall.face_count() == rim.size() && wall.sheet_error().has_value() && *wall.sheet_error() <= 1e-3,
          "extrude_to: one face per rim edge, sheet_error within the tolerance");
    check(std::fabs(area_of(wall) - 2 * PI * 5 * 6.9) < 0.05, "liner area " + num(area_of(wall)));
    std::pair<Vec3, Vec3> b = must(wall.bounds(), "bounds");
    check(std::fabs(b.first[2] - (-7 + 0.1 * (1 - 5))) < 1e-2 && std::fabs(b.second[2]) < 1e-6, "liner bounds");
    Solid joined = must(holed.extrude_to(rim, {0, 0, -1}, floor), "liner joined");
    check(joined.face_count() == holed.face_count() + rim.size(), "joined: the sheet's faces and one per rim edge");
    std::string step = must(joined.step_text(), "step_text");
    check(step.find("SURFACE_OF_LINEAR_EXTRUSION") != std::string::npos, "the liner writes a SURFACE_OF_LINEAR_EXTRUSION");
    return {};
}

// 15: flange_and_extrude_to_refuse_by_name
static Result<void> flange_and_extrude_to_refuse_by_name() {
    std::pair<Solid, std::vector<std::uint32_t>> h = holed_sheet();
    const Solid& holed = h.first;
    const std::vector<std::uint32_t>& rim = h.second;
    NurbsCurve under = line({0, 0, 0}, {0, -3, 0});
    refused(holed.flange(rim, line({1, 0, 0}, {1, -3, 0})), "flange: the section starts at", "", "flange section off the origin");
    refused(holed.flange({}, under), "flange: no edges given", "", "flange of no edges");
    refused(holed.flange({999}, under), "flange: no edge 999", "", "flange of edge 999");
    Solid box = must(Solid::cuboid(10, 10, 10), "cuboid");
    refused(box.flange({0}, under), "flange: edge 0 borders 2 faces", "", "flange of a box edge");
    Solid floor = rect_sheet({0, 0, -7}, {1, 0, 0}, {0, 1, 0}, 40, 40);
    refused(holed.extrude_to(rim, {0, 0, 1}, floor), "extrude_to: edge ", "misses the target", "extrude_to away from the target");
    refused(holed.extrude_to(rim, {0, 0, 0}, floor), "extrude_to: the direction has no length", "", "extrude_to no direction");
    return {};
}

// 16: a_wobbly_loft_faired_turns_no_curvature_over
static Result<void> a_wobbly_loft_faired_turns_no_curvature_over() {
    // Eleven lines across a shallow arch, each lifted or dropped by 0.4 in turn: a loft through
    // them ripples between every pair.
    std::vector<NurbsCurve> lines;
    for (int k = 0; k < 11; ++k) {
        double x = 10.0 * k;
        double z = -0.01 * (x - 50.0) * (x - 50.0) + (k % 2 == 0 ? 0.4 : -0.4);
        lines.push_back(line({x, 0, z}, {x, 40, z}));
    }
    Solid loft = must(Solid::loft_curves(lines, 3), "loft_curves");
    bs::CurvatureTurns t = must(loft.curvature_turns(0, 32), "curvature_turns");
    check(t.samples == 32 && !t.mean_turns.empty() && t.mean_positive + t.mean_negative > 1,
          "the wobbly loft's mean curvature turns over between several areas");
    for (const bs::At& a : t.mean_turns) {
        double n = std::sqrt(a.tangent[0] * a.tangent[0] + a.tangent[1] * a.tangent[1] + a.tangent[2] * a.tangent[2]);
        check(std::abs(n - 1.0) < 1e-9 && a.point[0] >= 0 && a.point[0] <= 100 && a.point[2] > -26 && a.point[2] < 1,
              "a mean turn is on the sheet with a unit normal");
    }
    // The lines run along u, the loft's v across them: the end lines kept, held along v.
    std::vector<std::optional<std::int32_t>> ends_kept = {std::nullopt, std::nullopt, 0, 0};
    Solid faired = must(loft.faired(1.0, 3, std::nullopt, ends_kept, "v"), "faired");
    check(faired.sheet_error().has_value() && *faired.sheet_error() >= 0 && *faired.sheet_error() <= 1.05,
          "the faired sheet is within its tolerance: " + num(faired.sheet_error().value_or(-1)));
    bs::CurvatureTurns f = must(faired.curvature_turns(0, 32), "faired curvature_turns");
    check(f.mean_turns.empty() && f.mean_positive + f.mean_negative == 1, "the faired sheet's mean curvature keeps one sign");
    Solid coarse = must(loft.faired(1.0, 3, std::make_pair(std::uint32_t(6), std::uint32_t(8)), ends_kept, "v"), "faired on 6 x 8");
    check(*coarse.sheet_error() <= 1.05 && must(coarse.curvature_turns(), "coarse curvature_turns").mean_turns.empty(),
          "the fair on a 6 x 8 net is within its tolerance and turns no curvature over");
    refused(loft.faired(1.0, 2), "surface_faired: ", "degree 2", "faired at degree 2");
    refused(loft.faired(0.01, 3, std::nullopt, ends_kept, "v"), "surface_faired: ", "no fair free of inflections", "faired too tight");
    refused(loft.faired(1.0, 3, std::nullopt, {0, 0}), "keep takes 4 levels (u0, u1, v0, v1), not 2", "", "faired with 2 levels");
    refused(loft.faired(1.0, 3, std::nullopt, {2}, "w"), "no_inflection is 'u', 'v', 'uv' or empty, not 'w'", "", "faired along w");
    refused(loft.curvature_turns(7), "curvature_turns: ", "", "curvature_turns of face 7");
    return {};
}

// 17: highlight_kink_runs_straight_across_planes_and_kinks_at_a_fillet_seam
static Result<void> highlight_kink_runs_straight_across_planes_and_kinks_at_a_fillet_seam() {
    Solid block = must(Solid::cuboid(2, 2, 2), "cuboid");
    bs::HighlightKink k = must(block.highlight_kink(0, 16), "highlight_kink");
    check(k.angle < 1e-9 && k.samples == 17, "the highlight lines run straight across a box's edge, 17 samples");
    Solid rounded = must(block.fillet({0}, 0.5), "fillet");
    std::size_t edges = must(rounded.edge_rows(), "edges").size();
    double worst = 0.0;
    for (std::uint32_t e = 0; e < edges; ++e) {
        Result<bs::HighlightKink> kink = rounded.highlight_kink(e);
        if (!kink) continue;   // an edge of one face
        worst = std::max(worst, kink->angle);
    }
    // Where the fillet's curvature meets a flat face's, the highlight lines break.
    check(worst > PI / 4, "a fillet seam kinks the highlight lines past 45 degrees: " + num(worst));
    refused(block.highlight_kink(999), "highlight_kink: ", "", "highlight_kink of edge 999");
    return {};
}

// The face of `s` whose inner point stands highest: a block's or a cylinder's top.
static std::uint32_t top_face(const Solid& s) {
    std::uint32_t best = 0;
    double z = -1e300;
    for (std::uint32_t f = 0; f < s.face_count(); ++f) {
        Vec3 p = must(s.face_inner_point(f), "face_inner_point").point;
        if (p[2] > z) {
            z = p[2];
            best = f;
        }
    }
    return best;
}

// dome, fill_pattern, hole_series, half_space, point_cloud and edge_deviations, at parity with the
// Python reference's test_dome_fill_series_half_space_cloud_and_edge_rows.
static Result<void> dome_fill_series_half_space_cloud_and_edge_rows() {
    Solid puck = must(Solid::cylinder(10, 5), "cylinder");
    const std::uint32_t top = top_face(puck);
    const double rho = (100.0 + 16.0) / 8.0;
    const double cap = PI * 16 * (3 * rho - 4) / 3;
    double v = volume_of(must(puck.dome(top, 4, bs::DomeShape::spherical, false, 1e-3), "dome"));
    check(near(v, PI * 500 + cap, 1e-6), "dome spherical: volume " + num(v));
    v = volume_of(must(puck.dome(top, 3, bs::DomeShape::elliptical, true, 1e-3), "dome elliptical"));
    check(near(v, PI * 500 - 2.0 / 3.0 * PI * 300, 1e-6), "dome elliptical inward: volume " + num(v));

    Solid plate = must(Solid::cuboid(40, 20, 5), "cuboid");
    Solid peg = must(must(Solid::cylinder(2, 10), "cylinder").translate(-15, -5, -5), "translate");
    bs::Filled filled = must(plate.fill_pattern(top_face(plate), peg, FeatureOp::cut, 10, bs::FillLayout::square, 1, 0,
                                                Vec3{-15, -5, 2.5}, 1e-3),
                             "fill_pattern");
    const bs::FillReport& r = filled.report;
    check(r.instances == 8 && r.skipped == 0 && r.missed == 0 && r.booleans >= 1,
          "fill_pattern report: " + num(r.instances) + " " + num(r.skipped) + " " + num(r.booleans) + " " + num(r.missed));
    v = volume_of(filled.solid);
    check(near(v, 4000 - 8 * PI * 4 * 5, 1e-6), "fill_pattern: volume " + num(v));

    Solid s1 = block(20, 20, 5, 0, 0, 2.5);
    Solid aside = block(4, 4, 4, 40, 0, 0);
    Solid s2 = block(20, 20, 5, 0, 0, 12.5);
    Solid s3 = block(20, 20, 5, 0, 0, 7.5);
    bs::HoleSeriesOptions series;
    series.end_depth = 3.0;
    series.tip_angle = PI;
    series.tolerance = 1e-3;
    bs::HoleSeriesResult res = must(bs::hole_series(Solids{std::cref(s1), std::cref(aside), std::cref(s2), std::cref(s3)}, Vec3{0, 0, 15},
                                                    Vec3{0, 0, -1}, 6, 6, 4, series),
                                    "hole_series");
    check(res.bodies.size() == 4 && res.roles.size() == 4 && res.entries.size() == 4, "hole_series: four bodies back");
    check(res.roles == std::vector<bs::SeriesRole>{bs::SeriesRole::end, bs::SeriesRole::missed, bs::SeriesRole::start, bs::SeriesRole::middle},
          "hole_series: roles");
    check(std::isnan(res.entries[1]) && std::abs(res.entries[0] - 10) < 1e-9, "hole_series: entries " + num(res.entries[0]));
    v = volume_of(res.bodies[0]);
    check(near(v, 2000 - PI * 4 * 3, 1e-6), "hole_series end: volume " + num(v));
    v = volume_of(res.bodies[3]);
    check(near(v, 2000 - PI * 9 * 5, 1e-6), "hole_series middle: volume " + num(v));
    refused(Solid::hole_series(Solids{std::cref(s1), std::cref(aside)}, Vec3{0, 0, 15}, Vec3{0, 0, -1}, 6, 6, 4), "hole_series: ",
            "enters 1 of the 2 bodies", "hole_series on one body");

    Solid reach = must(Solid::cuboid(10, 10, 10), "cuboid");
    Solid small = must(Solid::cuboid(2, 2, 2), "cuboid");
    Solid above = must(small.half_space(top_face(small), Vec3{0, 0, 5}, reach, 1e-3), "half_space");
    v = volume_of(must(reach.cut(above, 1e-3), "cut"));
    check(near(v, 600, 1e-9), "half_space: the cut keeps " + num(v));
    refused(small.half_space(top_face(small), Vec3{7, 7, 1}, reach), "half_space: ", "names no side", "half_space beside the plane");

    std::vector<bs::CloudPoint> cloud = must(small.point_cloud(600u, std::nullopt, 7, 1e-5), "point_cloud");
    std::vector<bs::CloudPoint> again = must(small.point_cloud(600u, std::nullopt, 7, 1e-5), "point_cloud again");
    check(cloud.size() == 600 && cloud == again, "point_cloud: " + std::to_string(cloud.size()) + " points, not repeatable");
    for (const bs::CloudPoint& c : cloud) {
        const double m = std::max(std::abs(c.point[0]), std::max(std::abs(c.point[1]), std::abs(c.point[2])));
        const double dot = c.point[0] * c.normal[0] + c.point[1] * c.normal[1] + c.point[2] * c.normal[2];
        if (std::abs(m - 1) >= 1e-12 || std::abs(dot - 1) >= 1e-12 || c.face >= small.face_count()) {
            check(false, "point_cloud: a point off its face");
            break;
        }
    }
    check(must(small.point_cloud(std::nullopt, 10.0, 1, 1e-5), "point_cloud density").size() == 240, "point_cloud density: not 240");
    refused(small.point_cloud(10u, 1.0), "point_cloud: give a count or a density", "", "point_cloud with both");
    refused(small.point_cloud(std::nullopt), "point_cloud: give a count or a density", "", "point_cloud with neither");

    std::vector<bs::EdgeDeviation> rows = must(small.edge_deviations(), "edge_deviations");
    bool tight = true;
    for (const bs::EdgeDeviation& e : rows) tight = tight && e.deviation < 1e-9;
    check(rows.size() == 24 && tight, "edge_deviations: " + std::to_string(rows.size()) + " rows");
    return {};
}

// The face of `s` whose inner point stands lowest: a block's bottom.
static std::uint32_t bottom_face(const Solid& s) {
    std::uint32_t best = 0;
    double z = 1e300;
    for (std::uint32_t f = 0; f < s.face_count(); ++f) {
        Vec3 p = must(s.face_inner_point(f), "face_inner_point").point;
        if (p[2] < z) {
            z = p[2];
            best = f;
        }
    }
    return best;
}

// The volumes of an Assembly::mass_properties JSON's "parts", in order.
static std::vector<double> part_volumes(const std::string& json) {
    std::vector<double> out;
    std::size_t at = json.find("\"parts\"");
    while (at != std::string::npos && (at = json.find("\"volume\"", at)) != std::string::npos) {
        at = json.find(':', at);
        out.push_back(std::strtod(json.c_str() + at + 1, nullptr));
    }
    return out;
}

// The face of `s` whose inner point is furthest along (or, `least`, least along) coordinate `axis`.
static std::uint32_t extreme_face(const Solid& s, int axis, bool least) {
    std::uint32_t best = 0;
    double v = least ? 1e300 : -1e300;
    for (std::uint32_t f = 0; f < s.face_count(); ++f) {
        double c = must(s.face_inner_point(f), "face_inner_point").point[axis];
        if (least ? c < v : c > v) {
            v = c;
            best = f;
        }
    }
    return best;
}

// Profile::coil_section, Solid::coil_shaped, Solid::dome_with, the tapped Solid::hole_series,
// Assembly::hole_series, Solid::slot, slot_through and groove, at parity with the Python
// reference's test_coil_spiral_taper_and_sections, test_continuous_and_curved_domes,
// test_hole_series_tapped_end_and_through_an_assembly and test_slots_and_grooves.
static Result<void> primitives_rows() {
    // Coils.
    Profile square = must(Profile::coil_section(bs::CoilSection::square, 2, 30, bs::CoilPlacement::on), "coil_section");
    const bs::AxisLine axis{Vec3{0, 0, 0}, Vec3{0, 0, 1}};
    double v = volume_of(must(Solid::coil(square, axis, 4, 2), "coil"));
    check(near(v, 240 * PI, 1e-4), "coil square: volume " + num(v));
    Solid flat = must(Solid::coil_shaped(square, axis, 0, 2, 0, 4), "coil_shaped spiral");
    check(must(flat.is_watertight(), "is_watertight"), "coil_shaped spiral: watertight");
    v = volume_of(flat);
    check(near(v, 304 * PI, 1e-4), "coil_shaped spiral: volume " + num(v));
    v = volume_of(must(Solid::coil_shaped(square, axis, 4, 2, std::atan(0.25), 0), "coil_shaped taper"));
    check(near(v, 256 * PI, 1e-4), "coil_shaped taper: volume " + num(v));
    v = volume_of(must(Solid::coil_shaped(square, axis, 4, 2, -std::atan(0.25), 0), "coil_shaped negative taper"));
    check(near(v, 224 * PI, 1e-4), "coil_shaped negative taper: volume " + num(v));
    refused(Solid::coil_shaped(square, axis, 4, 2, PI / 2, 0), "coil_shaped: the taper must be finite and inside", "", "coil_shaped taper pi/2");
    refused(Profile::coil_section(bs::CoilSection::circle, 4, 3, bs::CoilPlacement::inside), "profile_coil_section: the section would reach the axis",
            "", "coil_section reaching the axis");

    // Domes.
    Solid blk = must(Solid::cuboid(20, 20, 10), "cuboid");
    std::uint32_t top = 0;
    for (std::uint32_t f = 0; f < blk.face_count(); ++f) {
        if (must(blk.face_inner_point(f), "face_inner_point").point[2] > 5 - 1e-9) top = f;
    }
    v = volume_of(must(blk.dome_with(top, 3, bs::DomeShape::elliptical, false, true, 1e-3), "dome_with continuous"));
    check(near(v, 4800, 1e-6), "dome_with continuous: volume " + num(v));
    Solid puck = must(Solid::cylinder(10, 5), "cylinder");
    std::uint32_t side = 0;
    for (std::uint32_t f = 0; f < puck.face_count(); ++f) {
        if (must(puck.face_kind(f), "face_kind") == "cylinder") side = f;
    }
    v = volume_of(must(puck.dome(side, 1.5, bs::DomeShape::elliptical), "dome of a cylinder's side"));
    check(near(v, 500 * PI + (PI * 5 * 1.5 / 4) * 2 * PI * (10 + 4 * 1.5 / (3 * PI)), 1e-6), "dome of a side: volume " + num(v));

    // A tapped hole series.
    Solid s1 = block(20, 20, 5, 0, 0, 12.5), s2 = block(20, 20, 5, 0, 0, 7.5), s3 = block(20, 20, 5, 0, 0, 2.5);
    bs::HoleSeriesOptions tapped;
    tapped.thread = "M5";
    tapped.thread_modelled = false;
    tapped.tolerance = 1e-3;
    bs::HoleSeriesResult res = must(bs::hole_series(Solids{std::cref(s1), std::cref(s2), std::cref(s3)}, Vec3{0, 0, 15}, Vec3{0, 0, -1},
                                                    5.5, 5.5, 0, tapped),
                                    "hole_series tapped");
    check(res.roles == std::vector<bs::SeriesRole>{bs::SeriesRole::start, bs::SeriesRole::middle, bs::SeriesRole::end},
          "hole_series tapped: roles");
    v = volume_of(res.bodies[2]);
    check(near(v, 2000 - PI * 2.1 * 2.1 * 5, 1e-6), "hole_series tapped end: volume " + num(v));
    check(res.thread_depths.size() == 3 && std::abs(res.thread_depths[2] - 5) < 1e-9 && std::isnan(res.thread_depths[0]),
          "hole_series tapped: thread depths");

    // A hole series through an assembly.
    Solid plate = must(Solid::cuboid(20, 20, 5), "cuboid");
    Solid spacer = must(Solid::cuboid(16, 16, 5), "cuboid");
    CADACLYSM_TRY(stack, bs::Assembly::create("stack"));
    CADACLYSM_TRY(at_top, Frame::make({0, 0, 10}, {0, 1, 0}, {-1, 0, 0}, {0, 0, 1}));
    CADACLYSM_TRY(at_middle, Frame::xy({0, 0, 5}));
    CADACLYSM_TRY(at_bottom, Frame::xy({0, 0, 0}));
    CADACLYSM_TRY(top_name, stack.place_solid(plate, at_top, "top"));
    CADACLYSM_TRY(middle_name, stack.place_solid(spacer, at_middle, "middle"));
    CADACLYSM_TRY(bottom_name, stack.place_solid(plate, at_bottom, "bottom"));
    (void)top_name, (void)middle_name, (void)bottom_name;
    bs::HoleSeriesOptions through;
    through.tolerance = 1e-3;
    bs::AssemblySeriesResult out = must(stack.hole_series(Vec3{4, 0, 20}, Vec3{0, 0, -1}, 3, 3, 2, through), "assembly hole_series");
    check(out.parts == std::vector<std::string>{"top", "middle", "bottom"}, "assembly hole_series: parts");
    check(out.roles == std::vector<bs::SeriesRole>{bs::SeriesRole::start, bs::SeriesRole::middle, bs::SeriesRole::end},
          "assembly hole_series: roles");
    check(std::abs(out.entries[0] - 7.5) < 1e-9 && std::abs(out.entries[2] - 17.5) < 1e-9,
          "assembly hole_series: entries " + num(out.entries[0]) + " " + num(out.entries[2]));
    CADACLYSM_TRY(json, stack.mass_properties());
    std::vector<double> vols = part_volumes(json);
    check(vols.size() == 3, "assembly mass: three parts");
    if (vols.size() == 3) {
        const double drilled = 2000 - PI * (1.5 * 1.5 + 1) * 5;
        check(near(vols[0], drilled, 1e-6) && near(vols[2], drilled, 1e-6) && near(vols[1], 1280 - PI * 1.5 * 1.5 * 5, 1e-6),
              "assembly hole_series: volumes " + num(vols[0]) + " " + num(vols[1]) + " " + num(vols[2]));
    }

    // Slots and grooves.
    Solid wide = must(Solid::cuboid(80, 40, 20), "cuboid");
    std::uint32_t wtop = top_face(wide);
    v = volume_of(must(wide.slot(wtop, Vec3{0, 0, 10}, Vec3{1, 0, 0}, 40, bs::SlotKind::rectangular, {6, 4}, 1e-3), "slot"));
    check(near(v, 64000 - 24 * 34 - 36 * PI, 1e-6), "slot rectangular: volume " + num(v));
    Solid tee = must(wide.slot_through(wtop, Vec3{0, 5, 10}, Vec3{1, 0, 0}, extreme_face(wide, 0, true), extreme_face(wide, 0, false),
                                       bs::SlotKind::t, {4, 3, 10, 4}, 1e-3),
                     "slot_through");
    v = volume_of(tee);
    check(must(tee.is_watertight(), "is_watertight") && near(v, 64000 - 52 * 80, 1e-6), "slot_through t: volume " + num(v));
    Solid shaft = must(Solid::cylinder(20, 30), "cylinder");
    std::uint32_t shaft_side = 0;
    for (std::uint32_t f = 0; f < shaft.face_count(); ++f) {
        if (must(shaft.face_kind(f), "face_kind") == "cylinder") shaft_side = f;
    }
    v = volume_of(must(shaft.groove(shaft_side, Vec3{0, 0, 15}, bs::SlotKind::rectangular, {4, 2}, 1e-3), "groove"));
    check(near(v, 12000 * PI - 304 * PI, 1e-6), "groove rectangular: volume " + num(v));
    refused(wide.slot(wtop, Vec3{0, 0, 10}, Vec3{1, 0, 0}, 5, bs::SlotKind::rectangular, {6, 4}),
            "slot: the length 5 is no longer than the width 6", "", "slot shorter than its width");
    return {};
}

// mid_surface, middle_path and contiguous_edges, at parity with the Python reference's
// test_mid_surface.
static Result<void> mid_surface() {
    Solid block = must(Solid::cuboid(100, 60, 40), "cuboid");
    Solid tray = must(block.shell(2, {top_face(block)}, 1e-3), "shell");
    bs::MidSurface m = must(tray.mid_surface(std::nullopt, 1e-3), "mid_surface");
    check(m.patches.size() == 5 && m.unmatched.empty(),
          "mid_surface: " + std::to_string(m.patches.size()) + " patches, " + std::to_string(m.unmatched.size()) + " unmatched");
    double area = 0.0;
    for (const bs::MidPatch& p : m.patches) {
        check(std::abs(p.thickness - 2) <= 1e-9, "mid_surface: thickness " + num(p.thickness));
        area += p.area;
    }
    const double want = 98.0 * 58 + 2 * (98.0 + 58) * 39;
    check(std::abs(area - want) <= 1e-9 * want, "mid_surface: area " + num(area));
    check(m.sheet.face_count() == 5, "mid_surface: sheet has " + std::to_string(m.sheet.face_count()) + " faces");
    refused(must(Solid::cuboid(10, 10, 10), "cuboid").mid_surface(2.0), "mid_surface: ", "", "mid_surface of a solid cube");

    Solid prism = must(Solid::cuboid(10, 6, 80), "cuboid");
    const std::uint32_t bottom = bottom_face(prism);
    NurbsCurve spine = must(prism.middle_path(bottom, top_face(prism), 1e-3), "middle_path");
    std::pair<double, double> range = must(spine.domain(), "domain");
    const Vec3 lo = must(spine.point(range.first), "point");
    const Vec3 hi = must(spine.point(range.second), "point");
    for (int k = 0; k < 3; ++k) {
        check(std::abs(lo[k] - (k == 2 ? -40.0 : 0.0)) <= 1e-9, "middle_path: start coordinate " + num(lo[k]));
        check(std::abs(hi[k] - (k == 2 ? 40.0 : 0.0)) <= 1e-9, "middle_path: end coordinate " + num(hi[k]));
    }
    check(spine.fit_error() && *spine.fit_error() < 1e-9, "middle_path: fit error");
    refused(prism.middle_path(bottom, bottom), "middle_path: ", "", "middle_path from a face to itself");

    Solid cube = must(Solid::cuboid(2, 2, 2), "cuboid");
    std::vector<Solid> faces = must(cube.unstitch(), "unstitch");
    Solids refs;
    for (const Solid& f : faces) refs.push_back(std::cref(f));
    std::vector<bs::ContiguousPair> pairs = must(bs::contiguous_edges(refs, 1e-6), "contiguous_edges");
    check(pairs.size() == 12, "contiguous_edges: " + std::to_string(pairs.size()) + " pairs");
    for (const bs::ContiguousPair& p : pairs) {
        check(p.full && p.gap < 1e-12 && std::abs(p.overlap - 2) < 1e-9,
              "contiguous_edges: pair gap " + num(p.gap) + " overlap " + num(p.overlap));
    }
    check(must(bs::contiguous_edges(Solids{std::cref(cube)}, 1e-6), "contiguous_edges closed").empty(),
          "contiguous_edges: a closed cube has pairs");
    return {};
}

// sweep_along, pipe_along and loft_along, at parity with the Python reference's
// test_sweep_along_pipe_along_and_loft_along_close_into_solids.
static Result<void> sweep_along() {
    auto square = [] {
        return must(NurbsCurve::make({{1, 1, 0}, {-1, 1, 0}, {-1, -1, 0}, {1, -1, 0}, {1, 1, 0}}, 1, std::nullopt,
                                     std::vector<double>{0, 0, 0.25, 0.5, 0.75, 1, 1}),
                    "square");
    };
    NurbsCurve rail = line({0, 0, 0}, {0, 0, 10});
    Solid twisted = must(Solid::sweep_along(rail, many(square()), nullptr, R"({"twist": 1.5707963267948966})"), "twisted");
    check(twisted.face_count() == 3 && near(volume_of(twisted), 40, 1e-6), "sweep_along twist: 3 faces, volume 40: " + num(volume_of(twisted)));
    Solid flared = must(Solid::sweep_along(rail, many(square()), nullptr, R"({"scale": 2})", 1e-6), "flared");
    check(near(volume_of(flared), 280.0 / 3, 1e-6), "sweep_along scale: volume 280/3: " + num(volume_of(flared)));
    Solid open_wall = must(Solid::sweep_along(rail, many(square()), nullptr, R"({"solid": false})"), "open wall");
    check(open_wall.face_count() == 1, "sweep_along solid false: 1 face");
    Solid hollow = must(Solid::pipe_along(rail, 1.0, 0.25, R"({"section": "square"})"), "hollow");
    check(hollow.face_count() == 4 && near(volume_of(hollow), 17.5, 1e-6), "pipe_along square: 4 faces, volume 17.5: " + num(volume_of(hollow)));
    Solid pyramid = must(Solid::loft_along(many(square()), {}, nullptr, R"({"degree": 1, "end": {"condition": "point", "point": [0, 0, 3]}})"),
                         "pyramid");
    check(pyramid.face_count() == 2 && pyramid.sheet_error() && *pyramid.sheet_error() == 0.0 && near(volume_of(pyramid), 4, 1e-6),
          "loft_along to a point: 2 faces, sheet_error 0, volume 4: " + num(volume_of(pyramid)));
    refused(Solid::sweep_along(rail, many(square()), nullptr, R"({"frame": "frenet"})"), "sweep_along: ", "", "frenet on a straight rail");
    refused(Solid::pipe_along(rail, 1.0, 1.0), "pipe_along: ", "", "a wall as thick as the radius");
    refused(Solid::loft_along(many(square()), {}, nullptr, R"({"closed": true, "end": "normal"})"), "loft_along: ", "", "closed with an end");
    return {};
}

// A 2 x `height` rectangle sketch; `width` is a constraint object followed by a comma, or "".
static std::string varsweep_rect(const std::string& width, int height) {
    return R"({"entities": [{"id": "p0", "point": [0, 0]}, {"id": "p1", "point": [2, 0]}, {"id": "p2", "point": [2, 1]}, {"id": "p3", "point": [0, 1]},
  {"id": "l4", "line": ["p0", "p1"]}, {"id": "l5", "line": ["p1", "p2"]}, {"id": "l6", "line": ["p2", "p3"]}, {"id": "l7", "line": ["p3", "p0"]}],
 "constraints": [{"kind": "fix", "entity": "p0"}, {"kind": "horizontal", "a": "p0", "b": "p1"}, {"kind": "horizontal", "a": "p3", "b": "p2"},
  {"kind": "vertical", "a": "p1", "b": "p2"}, {"kind": "vertical", "a": "p0", "b": "p3"}, )" +
           width + R"({"kind": "vertical_distance", "a": "p1", "b": "p2", "value": )" + std::to_string(height) + "}]}";
}

// varsweep: a sketch re-solved along a path, by hand-computed volumes.
static Result<void> varsweep() {
    NurbsCurve path = line({0, 0, 0}, {0, 0, 10});
    Solid widening = must(Solid::varsweep(path, varsweep_rect(R"({"kind": "horizontal_distance", "a": "p0", "b": "p1", "value": "=2 + 2 * s"}, )", 2),
                                          {}, "", 1e-6),
                          "widening");
    check(widening.face_count() == 3 && widening.sheet_error() && near(volume_of(widening), 60, 1e-6),
          "varsweep widening: 3 faces, volume 60: " + num(volume_of(widening)));
    Solid guided = must(Solid::varsweep(path, varsweep_rect("", 1), many(line({2, 0, 0}, {4, 0, 10})), R"({"guide_points": ["p1"]})", 1e-6),
                        "guided");
    check(near(volume_of(guided), 30, 1e-6), "varsweep guided: volume 30: " + num(volume_of(guided)));
    refused(Solid::varsweep(path,
                            R"({"entities": [{"id": "p0", "point": [0, 0]}, {"id": "c1", "circle": ["p0", 1]}], "constraints": [{"kind": "fix", "entity": "p0"}, {"kind": "radius", "circle": "c1", "value": "=1 - 2 * s"}]})",
                            {}, "", 1e-6),
            "varsweep: at s = ", "", "a radius running through zero");
    return {};
}

// The total length of a polyline.
static double polyline_length(const std::vector<Vec3>& p) {
    double total = 0.0;
    for (std::size_t i = 1; i < p.size(); ++i) {
        total += std::sqrt((p[i][0] - p[i - 1][0]) * (p[i][0] - p[i - 1][0]) + (p[i][1] - p[i - 1][1]) * (p[i][1] - p[i - 1][1]) +
                           (p[i][2] - p[i - 1][2]) * (p[i][2] - p[i - 1][2]));
    }
    return total;
}

static bool close_to(const Vec3& a, const Vec3& b, double tol) {
    return std::abs(a[0] - b[0]) < tol && std::abs(a[1] - b[1]) < tol && std::abs(a[2] - b[2]) < tol;
}

// curve_hits, deviation, Solid::curve_hits / ray_hits / point_inside, ray_shoot,
// NurbsSurface::intersect and TriangleMesh::line_hits / polyline_hits / plane_section / contains,
// at parity with the Python reference's test_intersection_queries.
static Result<void> intersection_queries() {
    const double TOL = 1e-6;
    // 1. curves
    NurbsCurve a = line({0, 0, 0}, {4, 0, 0});
    std::vector<bs::CurveCurveHit> hits = must(a.curve_hits(line({1, 0, 0}, {3, 0, 0}), TOL), "curve_hits overlap");
    check(hits.size() == 1, "curve_hits overlap: " + std::to_string(hits.size()) + " hits");
    if (hits.size() == 1) {
        const bs::CurveCurveHit& h = hits[0];
        check(h.overlap && std::abs(h.a0 - 0.25) < 1e-8 && std::abs(h.a1 - 0.75) < 1e-8 && std::abs(h.b0) < 1e-8 && std::abs(h.b1 - 1) < 1e-8,
              "curve_hits overlap: a " + num(h.a0) + ".." + num(h.a1) + " b " + num(h.b0) + ".." + num(h.b1));
    }
    hits = must(a.curve_hits(line({1, -1, 0}, {1, 1, 0}), TOL), "curve_hits cross");
    check(hits.size() == 1, "curve_hits cross: " + std::to_string(hits.size()) + " hits");
    if (hits.size() == 1) {
        const bs::CurveCurveHit& h = hits[0];
        check(!h.overlap && std::abs(h.a0 - 0.25) < 1e-9 && std::abs(h.b0 - 0.5) < 1e-9 && close_to(h.point_a0, {1, 0, 0}, 1e-9),
              "curve_hits cross: a0 " + num(h.a0) + " b0 " + num(h.b0));
    }
    check(must(a.curve_hits(line({1, -1, 1}, {1, 1, 1}), TOL), "curve_hits miss").empty(), "curve_hits miss: hits");
    refused(a.curve_hits(line({1, -1, 0}, {1, 1, 0}), -1.0), "nurbs_curve_curve_hits: ", "", "curve_hits tolerance -1");
    bs::CurveDeviation d = must(line({0, 0, 0}, {1, 0, 0}).deviation(line({0, 1, 0}, {1, 2, 0}), 1e-9), "deviation");
    check(std::abs(d.max_distance - 2) < 1e-9 && std::abs(d.max_t_a - 1) < 1e-6 && std::abs(d.max_t_b - 1) < 1e-6,
          "deviation max: " + num(d.max_distance) + " at " + num(d.max_t_a) + ", " + num(d.max_t_b));
    check(std::abs(d.min_distance - 1) < 1e-9 && std::abs(d.min_t_a) < 1e-6 && std::abs(d.min_t_b) < 1e-6,
          "deviation min: " + num(d.min_distance) + " at " + num(d.min_t_a) + ", " + num(d.min_t_b));

    // 2. solids
    Solid cube = must(Solid::cuboid(2, 2, 2), "cuboid");
    NurbsCurve through = line({-3, 0.3, 0.2}, {3, 0.3, 0.2});
    std::vector<bs::FaceHit> fh = must(cube.curve_hits(through, TOL), "solid curve_hits");
    check(fh.size() == 2, "solid curve_hits: " + std::to_string(fh.size()) + " hits");
    if (fh.size() == 2) {
        check(fh[0].kind == "cross" && fh[1].kind == "cross", "solid curve_hits: kinds " + fh[0].kind + ", " + fh[1].kind);
        check(std::abs(fh[0].t0 - 1.0 / 3.0) < 1e-9 && std::abs(fh[1].t0 - 2.0 / 3.0) < 1e-9,
              "solid curve_hits: t0 " + num(fh[0].t0) + ", " + num(fh[1].t0));
        check(close_to(fh[0].normal, {-1, 0, 0}, 1e-9), "solid curve_hits: first normal");
        check(must(cube.curve_hits(through, TOL, fh[0].face), "solid curve_hits face").size() == 1, "solid curve_hits face: not 1 hit");
    }
    refused(cube.curve_hits(through, TOL, 99u), "solid_curve_hits: ", "", "solid curve_hits face 99");
    fh = must(cube.ray_hits({0.3, 0.2, 5}, {0, 0, -1}, TOL), "ray_hits");
    check(fh.size() == 2 && std::abs(fh[0].t0 - 4) < 1e-9 && std::abs(fh[1].t0 - 6) < 1e-9, "ray_hits: " + std::to_string(fh.size()) + " hits");
    check(must(cube.ray_hits({0.3, 0.2, 5}, {0, 0, 1}, TOL), "ray_hits away").empty(), "ray_hits away: hits");
    Solid left = must(cube.translate(-10, 0, 0), "translate");
    std::vector<bs::RayBounce> bounces = must(bs::ray_shoot(Solids{std::cref(cube), std::cref(left)}, {-5, 0, 0}, {1, 0, 0}, 3, TOL), "ray_shoot");
    check(bounces.size() == 3, "ray_shoot: " + std::to_string(bounces.size()) + " bounces");
    if (bounces.size() == 3) {
        check(std::abs(bounces[0].point[0] + 1) < 1e-8 && std::abs(bounces[1].point[0] + 9) < 1e-8 && std::abs(bounces[2].point[0] + 1) < 1e-8,
              "ray_shoot: x " + num(bounces[0].point[0]) + " " + num(bounces[1].point[0]) + " " + num(bounces[2].point[0]));
        check(bounces[0].body == 0 && bounces[1].body == 1 && bounces[2].body == 0, "ray_shoot: bodies");
    }
    refused(bs::ray_shoot(Solids{std::cref(cube), std::cref(left)}, {-5, 0, 0}, {0, 0, 0}, 3, TOL), "ray_shoot: ", "", "ray_shoot zero direction");
    Vec3 inside = must(cube.point_inside(), "point_inside");
    check(must(cube.contains(inside), "contains") == "inside", "point_inside: not inside");

    // 3. surfaces
    NurbsSurface flat = must(NurbsSurface::make({{-1, -1, 0}, {1, -1, 0}, {-1, 1, 0}, {1, 1, 0}}, {2, 2}, 1, 1), "flat");
    NurbsSurface wall = must(NurbsSurface::make({{0, -1, -1}, {0, 1, -1}, {0, -1, 1}, {0, 1, 1}}, {2, 2}, 1, 1), "wall");
    bs::Intersection meet = must(flat.intersect(wall, TOL), "nurbs_surface intersect");
    double total = 0.0;
    for (const bs::Chain& c : meet.chains) total += polyline_length(c.points);
    check(!meet.chains.empty() && meet.overlaps.empty() && std::abs(total - 2) < 1e-6,
          "nurbs_surface intersect: " + std::to_string(meet.chains.size()) + " chains, length " + num(total));

    // 4. mesh
    bs::TriangleMesh mesh = must(bs::TriangleMesh::make({{0, 0, 0}, {1, 0, 0}, {1, 1, 0}, {0, 1, 0}, {0, 0, 1}, {1, 0, 1}, {1, 1, 1}, {0, 1, 1}},
                                                        {{0, 2, 1}, {0, 3, 2}, {4, 5, 6}, {4, 6, 7}, {0, 1, 5}, {0, 5, 4},
                                                         {1, 2, 6}, {1, 6, 5}, {2, 3, 7}, {2, 7, 6}, {3, 0, 4}, {3, 4, 7}}),
                                 "triangle mesh");
    std::vector<bs::MeshHit> mh = must(mesh.line_hits({0.25, 0.6, 5}, {0, 0, -1}), "line_hits");
    check(mh.size() == 2 && std::abs(mh[0].t - 4) < 1e-12 && std::abs(mh[1].t - 5) < 1e-12, "line_hits: " + std::to_string(mh.size()) + " hits");
    mh = must(mesh.polyline_hits({{0.25, 0.6, 2}, {0.25, 0.6, 0.5}, {2, 0.6, 0.5}}), "polyline_hits");
    check(mh.size() == 2 && std::abs(mh[0].t - 1 / 1.5) < 1e-12 && std::abs(mh[1].t - (1 + 0.75 / 1.75)) < 1e-12,
          "polyline_hits: " + std::to_string(mh.size()) + " hits");
    std::vector<bs::MeshSection> sections = must(mesh.plane_section({0, 0, 0.5}, {0, 0, 1}), "plane_section");
    check(sections.size() == 1 && sections[0].closed && std::abs(polyline_length(sections[0].points) - 4) < 1e-9,
          "plane_section: " + std::to_string(sections.size()) + " sections");
    check(must(mesh.plane_section({0, 0, 2}, {0, 0, 1}), "plane_section above").empty(), "plane_section above: sections");
    refused(mesh.plane_section({0, 0, 0.5}, {0, 0, 0}), "triangle_mesh_plane_section: ", "", "plane_section zero normal");
    check(must(mesh.contains({0.5, 0.4, 0.3}), "mesh contains") == "inside", "mesh contains: not inside");
    check(must(mesh.contains({1.5, 0.4, 0.3}), "mesh contains") == "outside", "mesh contains: not outside");
    check(must(mesh.contains({1, 0.4, 0.3}, 1e-9), "mesh contains") == "on", "mesh contains: not on");
    return {};
}

// Face edits: delete (heal, patch, open), move, offset and resize faces, features found and
// removed, a feature's faces patterned -- at parity with the Python reference's TestFaceEdits.
static Result<void> face_edits() {
    Solid block = must(Solid::cuboid(20, 20, 10), "cuboid");
    Solid drill = must(must(Solid::cylinder(2, 20), "cylinder").translate(-4, 5, -10), "translate");
    Solid part = must(block.cut(drill), "cut");
    std::vector<std::uint32_t> hole;
    for (std::uint32_t f = 0; f < part.face_count(); ++f) {
        if (must(part.face_kind(f), "face_kind") == "cylinder") hole.push_back(f);
    }
    check(!hole.empty(), "the drilled block has a cylinder face");
    check(near(volume_of(part), 4000 - 40 * PI, 1e-9), "drilled volume " + num(volume_of(part)));

    Solid healed = must(part.delete_faces(hole), "delete_faces heal");
    check(healed.face_count() == 6, "healed: " + std::to_string(healed.face_count()) + " faces");
    check(near(volume_of(healed), 4000, 1e-9), "healed volume " + num(volume_of(healed)));
    Solid patched = must(part.delete_faces(hole, bs::DeleteMode::patch), "delete_faces patch");
    check(near(volume_of(patched), 4000, 1e-9), "patched volume " + num(volume_of(patched)));
    Solid opened = must(part.delete_faces(hole, bs::DeleteMode::open), "delete_faces open");
    check(!must(opened.mass(), "open mass").closed, "open: the body is not closed");

    Transform slide = must(Transform::translation({7, -3, 0}), "translation");
    Solid moved = must(part.move_faces(hole, slide), "move_faces");
    check(near(volume_of(moved), 4000 - 40 * PI, 1e-9), "moved volume " + num(volume_of(moved)));
    Transform grow = must(Transform::scale({-4, 5, 0}, 1.5), "scale");
    check(near(volume_of(must(part.scale_faces(hole, grow), "scale_faces")), 4000 - 90 * PI, 1e-9), "scaled volume");
    {
        Solid cube = must(Solid::cuboid(20, 20, 10), "cuboid");
        std::uint32_t top = cube.face_count();
        for (std::uint32_t f = 0; f < cube.face_count(); ++f) {
            if (must(cube.face_inner_point(f), "face_inner_point").point[2] > 5 - 1e-9) top = f;
        }
        check(top < cube.face_count(), "face_poles: the cube has a top face");
        auto counts = must(must(cube.face_poles(top, 2, 2, 1, 1), "face_poles").counts(), "face_poles counts");
        check(counts.first == 3 && counts.second == 3,
              "face_poles counts " + std::to_string(counts.first) + "x" + std::to_string(counts.second));
        Solid dome = must(cube.move_face_poles(top, {bs::PoleMove{1u, 1u, {0, 0, 6}, std::nullopt}}, 2, 2, 1, 1), "move_face_poles");
        check(near(volume_of(dome), 4000 + 400.0 * 6 / 9, 1e-9), "move_face_poles volume " + num(volume_of(dome)));
        refused(cube.move_face_poles(top, {bs::PoleMove{0u, 1u, {0, 0, 6}, std::nullopt}}, 2, 2, 1, 1),
                "move_face_poles: pole (0, 1) is held", "", "move_face_poles held pole");
    }
    check(near(volume_of(must(part.resize_faces(hole, 3), "resize_faces")), 4000 - 90 * PI, 1e-9), "resized volume");
    check(near(volume_of(must(part.offset_faces(hole, 0.5), "offset_faces")), 4000 - 22.5 * PI, 1e-9), "offset volume");

    std::vector<bs::DetectedFeature> found = must(part.detect_features(), "detect_features");
    check(found.size() == 1 && found[0].kind == bs::FeatureKind::hole && found[0].faces == hole && std::fabs(found[0].size - 4.0) < 1e-6,
          "detect_features: " + std::to_string(found.size()) + " found");
    check(must(part.detect_features({bs::FeatureKind::hole}, 3.0), "detect small").empty(), "no hole of size 3 or less");
    check(must(part.detect_features({bs::FeatureKind::round}), "detect rounds").empty(), "no rounds");
    Solid plain = must(part.remove_features({bs::FeatureKind::hole}), "remove_features");
    check(near(volume_of(plain), 4000, 1e-9), "remove_features volume " + num(volume_of(plain)));
    check(must(part.remove_features({bs::FeatureKind::hole}, 3.0), "remove small").face_count() == part.face_count(),
          "remove_features of a size none has leaves the faces");

    std::vector<Transform> shifts = {must(Transform::translation({8, 0, 0}), "t1"), must(Transform::translation({8, -10, 0}), "t2")};
    Solid copies = must(part.pattern_faces(hole, shifts), "pattern_faces");
    check(near(volume_of(copies), 4000 - 120 * PI, 1e-9), "pattern_faces volume " + num(volume_of(copies)));

    Solid cube = must(Solid::cuboid(10, 10, 10), "cube");
    refused(cube.delete_faces({1}), "delete_faces: ", "", "delete_faces on a cube's top");
    return {};
}

// Faces made related and dimensions that drive faces, on the block with box bosses A (x 0..4,
// y -6..0, z 5..8) and B (x 0..6, y 3..7, z 5..10) -- at parity with the Python reference's
// test_faces_related and test_dimensions_drive_faces.
static Result<void> faces_related_and_dimensions_drive_faces() {
    Solid part = must(must(must(Solid::cuboid(20, 20, 10), "cuboid")
                                .join(must(must(Solid::cuboid(4, 6, 3), "boss A").translate(2, -3, 6.5), "translate A")),
                           "join A")
                          .join(must(must(Solid::cuboid(6, 4, 5), "boss B").translate(3, 5, 7.5), "translate B")),
                      "join B");
    auto at = [&](auto test, const char* what) {
        std::vector<std::uint32_t> found;
        for (std::uint32_t f = 0; f < part.face_count(); ++f) {
            if (must(part.face_kind(f), "face_kind") == "plane" && test(must(part.face_inner_point(f), "face_inner_point").point)) {
                found.push_back(f);
            }
        }
        check(found.size() == 1, std::string(what) + ": " + std::to_string(found.size()) + " faces found");
        return found.empty() ? 0u : found[0];
    };
    const double v0 = 4000 + 72 + 120;
    std::uint32_t a_right = at([](const Vec3& p) { return std::abs(p[0] - 4) < 1e-6 && p[1] < 0; }, "A's +x side");
    std::uint32_t b_right = at([](const Vec3& p) { return std::abs(p[0] - 6) < 1e-6 && p[1] > 0; }, "B's +x side");
    std::uint32_t a_left = at([](const Vec3& p) { return std::abs(p[0]) < 1e-6 && p[1] < 0 && p[2] > 5; }, "A's -x side");
    std::uint32_t a_top = at([](const Vec3& p) { return std::abs(p[2] - 8) < 1e-6; }, "A's top");
    std::uint32_t b_top = at([](const Vec3& p) { return std::abs(p[2] - 10) < 1e-6; }, "B's top");
    std::uint32_t top = at([](const Vec3& p) { return std::abs(p[2] - 5) < 1e-6; }, "the block's top");

    check(near(volume_of(must(part.relate_faces({a_right}, b_right, bs::FaceRelation::coplanar), "coplanar sides")), v0 + 36, 1e-9),
          "relate_faces coplanar sides");
    check(near(volume_of(must(part.relate_faces({a_top}, b_top, bs::FaceRelation::coplanar), "coplanar tops")), v0 + 48, 1e-9),
          "relate_faces coplanar tops");
    check(near(volume_of(must(part.relate_faces({a_top}, top, bs::FaceRelation::parallel, 7.0), "parallel at 7")), v0 + 96, 1e-9),
          "relate_faces parallel at a distance");
    Frame mid = must(Frame::make({5.5, 0, 0}, {0, 1, 0}, {0, 0, 1}, {1, 0, 0}), "mid plane");
    check(near(volume_of(must(part.relate_faces({a_right}, b_right, bs::FaceRelation::symmetric, std::nullopt, mid), "symmetric")),
               v0 + 18, 1e-9),
          "relate_faces symmetric");
    refused(part.relate_faces({a_top}, b_top, bs::FaceRelation::coplanar, 1.0), "relate_faces: only parallel takes a distance", "",
            "relate_faces coplanar with a distance");

    check(near(must(part.face_dimension(bs::DimensionKind::linear, a_top, top), "linear"), 3, 1e-12), "face_dimension linear");
    check(near(must(part.face_dimension(bs::DimensionKind::angular, a_top, a_right), "angular"), PI / 2, 1e-12),
          "face_dimension angular");
    refused(part.face_dimension(bs::DimensionKind::radial, a_top), "face_dimension: ", "has no radius", "face_dimension radial on a plane");

    Solid taller = must(part.drive_dimension(bs::DimensionKind::linear, {a_top}, {top}, 7), "drive linear");
    check(near(volume_of(taller), v0 + 96, 1e-9), "drive_dimension linear volume " + num(volume_of(taller)));
    check(near(must(taller.face_dimension(bs::DimensionKind::linear, a_top, top), "driven linear"), 7, 1e-12), "driven to 7");
    Solid wider = must(part.drive_dimension(bs::DimensionKind::linear, {a_right}, {a_left}, 6, bs::DimensionSide::both), "drive both");
    check(near(volume_of(wider), v0 + 36, 1e-9), "drive_dimension both volume " + num(volume_of(wider)));
    Solid turned = must(part.drive_dimension(bs::DimensionKind::angular, {a_top}, {a_right}, PI / 2 + 0.2), "drive angular");
    check(near(volume_of(turned), v0 - 48 * std::tan(0.2), 1e-9), "drive_dimension angular volume " + num(volume_of(turned)));
    refused(part.drive_dimension(bs::DimensionKind::linear, {a_top}, {a_right}, 2), "drive_dimension: ", "not parallel",
            "drive_dimension linear across square faces");
    return {};
}

int main(int argc, char** argv) {
    if (argc > 1) {
        Result<void> loaded = bs::license(argv[1]);
        if (!loaded) {
            std::fprintf(stderr, "FAIL: license: %s\n", loaded.error().message.c_str());
            return 1;
        }
    }
    struct Test {
        const char* name;
        Result<void> (*run)();
    };
    const Test tests[] = {
        {"surfaces_from_curves_are_sheets", surfaces_from_curves_are_sheets},
        {"a_curve_trims_a_hole_and_an_island_and_they_join_back", a_curve_trims_a_hole_and_an_island_and_they_join_back},
        {"an_open_curve_keeps_its_left_or_right", an_open_curve_keeps_its_left_or_right},
        {"six_sheets_join_into_a_box", six_sheets_join_into_a_box},
        {"join_sheets_sews_a_t_junction", join_sheets_sews_a_t_junction},
        {"trim_by_curve_and_join_refuse_by_name", trim_by_curve_and_join_refuse_by_name},
        {"recess_sets_a_square_window_into_a_flat_sheet", recess_sets_a_square_window_into_a_flat_sheet},
        {"mirror_join_squares_a_half_roof_to_its_mirror", mirror_join_squares_a_half_roof_to_its_mirror},
        {"holes_ribs_webs_and_patterns", holes_ribs_webs_and_patterns},
        {"a_ring_on_a_square_offsets_splits_and_parts_with_a_panel_gap", a_ring_on_a_square_offsets_splits_and_parts_with_a_panel_gap},
        {"curves_on_a_sphere_push_up_pull_back_and_take_the_short_path", curves_on_a_sphere_push_up_pull_back_and_take_the_short_path},
        {"a_curve_fits_to_a_faces_own_parameter", a_curve_fits_to_a_faces_own_parameter},
        {"offsets_of_curves_surfaces_and_solids", offsets_of_curves_surfaces_and_solids},
        {"rail_revolve_and_spun_profile", rail_revolve_and_spun_profile},
        {"faces_split_along_curves_and_silhouettes", faces_split_along_curves_and_silhouettes},
        {"a_curved_sheet_splits_trims_and_imprints", a_curved_sheet_splits_trims_and_imprints},
        {"surface_edits_keep_paint_and_ids", surface_edits_keep_paint_and_ids},
        {"surface_tween_with_lines_up_and_samples", surface_tween_with_lines_up_and_samples},
        {"faces_divided_small_solids_healed_and_reshaped", faces_divided_small_solids_healed_and_reshaped},
        {"replace_faces_raises_a_cube_top", replace_faces_raises_a_cube_top},
        {"continuity_match_and_blend", continuity_match_and_blend},
        {"n_sided_patch_fills_a_pentagon_of_strips", n_sided_patch_fills_a_pentagon_of_strips},
        {"fillet_surfaces_rolls_a_ball_between_two_sheets", fillet_surfaces_rolls_a_ball_between_two_sheets},
        {"face_blend_rolls_across_a_set_along_a_law", face_blend_rolls_across_a_set_along_a_law},
        {"blends_labelled_and_made_again_in_the_other_order", blends_labelled_and_made_again_in_the_other_order},
        {"fillet_rounds_a_spline_edge_at_a_constant_and_a_varying_radius", fillet_rounds_a_spline_edge_at_a_constant_and_a_varying_radius},
        {"fillet_law_with_stations_at_the_ends_is_the_varying_fillet", fillet_law_with_stations_at_the_ends_is_the_varying_fillet},
        {"fillet_chord_and_fillet_asymmetric_round_a_box_edge", fillet_chord_and_fillet_asymmetric_round_a_box_edge},
        {"fillet_full_round_and_fillet_rule_round_by_faces", fillet_full_round_and_fillet_rule_round_by_faces},
        {"sheet_error_and_patch_report_are_set_where_made", sheet_error_and_patch_report_are_set_where_made},
        {"continuity_says_where", continuity_says_where},
        {"a_flange_turns_a_hole_under_and_carries_it_inward", a_flange_turns_a_hole_under_and_carries_it_inward},
        {"a_liner_runs_a_hole_down_to_a_tilted_floor", a_liner_runs_a_hole_down_to_a_tilted_floor},
        {"flange_and_extrude_to_refuse_by_name", flange_and_extrude_to_refuse_by_name},
        {"a_wobbly_loft_faired_turns_no_curvature_over", a_wobbly_loft_faired_turns_no_curvature_over},
        {"highlight_kink_runs_straight_across_planes_and_kinks_at_a_fillet_seam",
         highlight_kink_runs_straight_across_planes_and_kinks_at_a_fillet_seam},
        {"dome_fill_series_half_space_cloud_and_edge_rows", dome_fill_series_half_space_cloud_and_edge_rows},
        {"primitives_rows", primitives_rows},
        {"mid_surface", mid_surface},
        {"sweep_along", sweep_along},
        {"varsweep", varsweep},
        {"intersection_queries", intersection_queries},
        {"face_edits", face_edits},
        {"faces_related_and_dimensions_drive_faces", faces_related_and_dimensions_drive_faces},
    };
    for (const Test& t : tests) {
        int before = failures;
        Result<void> outcome = t.run();
        if (!outcome) {
            std::fprintf(stderr, "FAIL: %s: %s\n", t.name, outcome.error().message.c_str());
            ++failures;
        }
        std::printf("%s %s\n", failures == before ? "ok  " : "FAIL", t.name);
    }
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("curve_sheets: ok\n");
    return 0;
}
