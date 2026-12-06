// Surface continuity -- n_sided_patch_guided, loft_matched, network_surface_matched, face_curvature_at,
// face_curvature_map, face_slope, points_deviation, faces_deviation, face_tangent_plane_at_edge and
// NurbsCurve::curvature_derivative, with the FaceMatch, FaceCurvature, ValueRange, FaceCurvatureMap,
// FaceSlope, FaceDeviation and EdgeTangentPlane records -- at parity with the Python reference's
// tests of the same names in test_cadaclysm_blacksmith.py, on closed forms. The kernel's own
// correctness is the kernel's tests' job. Needs the kernel library and a license; the exit code is
// the verdict.
//
//     cadaclysm_surface_continuity_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cmath>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <limits>
#include <optional>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Continuity;
using bs::EdgeTangentPlane;
using bs::FaceCurvature;
using bs::FaceCurvatureMap;
using bs::FaceDeviation;
using bs::FaceMatch;
using bs::FaceSlope;
using bs::NurbsCurve;
using bs::PatchBoundary;
using bs::Solid;
using bs::Vec3;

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

// A refusal check: the call must have returned an error whose text starts with `prefix`.
template <class T>
static void refused(const Result<T>& r, const std::string& prefix, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& got = r.error().message;
    check(got.compare(0, prefix.size(), prefix) == 0, what + ": refused with \"" + got + "\", wanted it to start \"" + prefix + "\"");
}

static std::string num(double v) { return std::to_string(v); }

static NurbsCurve line(const Vec3& a, const Vec3& b) { return must(NurbsCurve::make({a, b}, 1), "line"); }

static std::uint32_t face_of_kind(const Solid& solid, const std::string& kind) {
    for (std::uint32_t f = 0; f < solid.face_count(); ++f) {
        if (must(solid.face_kind(f), "face_kind") == kind) return f;
    }
    std::fprintf(stderr, "FAIL: no %s face\n", kind.c_str());
    std::exit(1);
}

// An arc of radius `r` in the plane z = `z` from angle 0 over `sweep`: 25 points through.
static NurbsCurve arc(double r, double z, double sweep) {
    std::vector<Vec3> points;
    for (int i = 0; i <= 24; ++i) {
        double a = sweep * i / 24.0;
        points.push_back({r * std::cos(a), r * std::sin(a), z});
    }
    return must(NurbsCurve::through(points), "arc");
}

// 1: n_sided_patch_guided_passes_through_a_point_and_a_curve
static Result<void> n_sided_patch_guided_passes_through_a_point_and_a_curve() {
    std::vector<Vec3> corners;
    for (int k = 0; k < 5; ++k) {
        double a = 2 * PI * k / 5 + 0.1 * std::sin(3.0 * k);
        corners.push_back({std::cos(a), std::sin(a), 0.0});
    }
    std::vector<Solid> strips;
    for (std::size_t i = 0; i < 5; ++i) {
        std::size_t j = (i + 1) % 5;
        std::vector<NurbsCurve> pair;
        pair.push_back(line(corners[i], corners[j]));
        pair.push_back(line({1.6 * corners[i][0], 1.6 * corners[i][1], 0.0}, {1.6 * corners[j][0], 1.6 * corners[j][1], 0.0}));
        strips.push_back(must(Solid::loft_curves(pair, 1), "strip"));
    }
    std::vector<PatchBoundary> boundaries;
    for (const Solid& s : strips) boundaries.push_back(PatchBoundary(s, "v0", 1));
    const Vec3 top = {0.0, 0.0, 0.2};
    Solid fill = must(Solid::n_sided_patch_guided(boundaries, {}, {top}, 1.0, 1e-6), "n_sided_patch_guided point");
    check(fill.patch_report().has_value(), "guided patch: a patch_report");
    if (!fill.patch_report()) return {};
    const bs::PatchReport& r = *fill.patch_report();
    check(fill.face_count() == 5 && r.faces == 5, "guided patch faces " + std::to_string(r.faces));
    check(r.guides < 1e-3 && r.boundary.angle < 0.1 * PI / 180, "guided patch: guides " + num(r.guides) + ", angle " + num(r.boundary.angle));
    double best = std::numeric_limits<double>::infinity();
    for (std::uint32_t f = 0; f < 5; ++f) best = std::fmin(best, must(fill.points_deviation(f, {top}, 1e-3), "points_deviation").max);
    check(best < 1e-3, "the guided patch passes the point: " + num(best));
    std::vector<NurbsCurve> guides;
    guides.push_back(must(NurbsCurve::through({{-0.5, -0.1, 0.05}, {0.0, 0.0, 0.2}, {0.5, 0.1, 0.05}}, 2), "guide"));
    Solid fill2 = must(Solid::n_sided_patch_guided(boundaries, guides, {}, 1.0, 1e-6), "n_sided_patch_guided curve");
    check(fill2.patch_report() && fill2.patch_report()->guides < 1e-3, "guided by a curve");
    Solid plain = must(Solid::n_sided_patch_guided(boundaries, {}, {}, 1.0, 1e-6), "n_sided_patch_guided plain");
    check(plain.patch_report() && plain.patch_report()->guides == 0.0, "no guides: guides 0");
    Solid unguided = must(Solid::n_sided_patch(boundaries, 1.0, 1e-6), "n_sided_patch");
    check(unguided.patch_report() && unguided.patch_report()->guides == 0.0, "n_sided_patch: guides 0");
    refused(Solid::n_sided_patch_guided(boundaries, {}, {{std::nan(""), 0.0, 0.0}}, 1.0, 1e-6), "n_sided_patch_guided: ", "NaN point");
    return {};
}

// 2: a_loft_matched_to_a_sphere_meets_it_at_g2 and a_network_matched_to_a_cylinder_meets_it
static Result<void> lofts_and_networks_matched_to_faces() {
    Solid ball = must(Solid::sphere(50), "sphere");
    std::uint32_t face = face_of_kind(ball, "sphere");
    double lat = 30 * PI / 180, sweep = 120 * PI / 180;
    std::vector<NurbsCurve> sections;
    sections.push_back(arc(50 * std::cos(lat), 50 * std::sin(lat), sweep));
    sections.push_back(arc(28, 62, sweep));
    sections.push_back(arc(16, 85, sweep));
    for (std::uint32_t level = 1; level <= 2; ++level) {
        Solid sheet = must(Solid::loft_matched(sections, FaceMatch(ball, face, level)), "loft_matched");
        check(sheet.match_report() && sheet.match_report()->size() == 2, "loft_matched: two figures");
        if (!sheet.match_report() || sheet.match_report()->size() != 2) continue;
        const Continuity& start = (*sheet.match_report())[0];
        const Continuity& end = (*sheet.match_report())[1];
        check(start.gap < 0.01 && start.angle < 0.1 * PI / 180, "loft_matched G" + std::to_string(level) + ": gap " + num(start.gap) +
                                                                      ", angle " + num(start.angle));
        if (level == 2) check(start.curvature < 0.1 / 50, "loft_matched G2: curvature " + num(start.curvature));
        check(end.samples == 0 && end.gap == 0.0, "loft_matched: the free end reads 0");
    }
    Solid free_loft = must(Solid::loft_matched(sections), "loft_matched free");
    check(free_loft.match_report() && (*free_loft.match_report())[0].samples == 0 && (*free_loft.match_report())[1].samples == 0,
          "loft_matched free: both ends 0");
    refused(Solid::loft_matched(sections, FaceMatch(ball, 99)), "loft_matched: ", "face out of range");

    double r = 40.0;
    Solid can = must(Solid::cylinder(r, 100), "cylinder");
    std::uint32_t wall = face_of_kind(can, "cylinder");
    const double heights[3] = {10.0, 50.0, 90.0};
    std::vector<NurbsCurve> v_curves;
    for (double h : heights) {
        std::vector<Vec3> points;
        for (int i = 0; i <= 8; ++i) {
            double y = 25.0 * i / 8;
            points.push_back({std::sqrt(r * r - y * y), y, h});
        }
        v_curves.push_back(must(NurbsCurve::through(points), "v curve"));
    }
    std::vector<NurbsCurve> u_curves;
    for (double y : {0.0, 12.5, 25.0}) {
        std::vector<Vec3> points;
        for (double h : heights) points.push_back({std::sqrt(r * r - y * y), y, h});
        u_curves.push_back(must(NurbsCurve::through(points, 2), "u curve"));
    }
    Solid sheet = must(Solid::network_surface_matched(u_curves, v_curves, {FaceMatch(can, wall, 2)}, 1e-6), "network_surface_matched");
    check(sheet.match_report() && sheet.match_report()->size() == 4, "network_surface_matched: four figures");
    if (sheet.match_report() && sheet.match_report()->size() == 4) {
        const Continuity& side = (*sheet.match_report())[0];
        check(side.gap < 0.01 && side.angle < 0.1 * PI / 180 && side.curvature < 0.1 / r,
              "network side: gap " + num(side.gap) + ", angle " + num(side.angle) + ", curvature " + num(side.curvature));
        for (std::size_t k = 1; k < 4; ++k) check((*sheet.match_report())[k].samples == 0, "network: free side " + std::to_string(k));
    }
    check(sheet.sheet_error() && *sheet.sheet_error() < 0.01, "network_surface_matched: sheet_error");
    std::vector<std::optional<FaceMatch>> five(5);
    refused(Solid::network_surface_matched(u_curves, v_curves, five), "network_surface_matched: ", "five sides");
    return {};
}

// 3: face_curvature_is_exact_on_a_torus (and the cylinder's closed forms)
static Result<void> face_curvature_is_exact() {
    Solid ring = must(Solid::torus(40, 10), "torus");
    std::uint32_t face = face_of_kind(ring, "torus");
    FaceCurvature outer = must(ring.face_curvature_at(face, {60, 0, 0}), "face_curvature_at torus");
    check(std::fabs(outer.max - 0.1) < 1e-9 && std::fabs(outer.min - 1.0 / 50) < 1e-9 && std::fabs(outer.gaussian - 1.0 / 500) < 1e-12 &&
              std::fabs(outer.normal[0] - 1) < 1e-9,
          "torus outside: max " + num(outer.max) + ", min " + num(outer.min) + ", gaussian " + num(outer.gaussian));
    FaceCurvature inner = must(ring.face_curvature_at(face, {0, 25, 0}), "face_curvature_at torus inside");
    check(std::fabs(inner.min + 1.0 / 30) < 1e-9 && inner.gaussian < 0, "torus inside: min " + num(inner.min));
    refused(ring.face_curvature_at(99, {0, 0, 0}), "face_curvature_at: ", "face out of range");

    Solid can = must(Solid::cylinder(10, 30), "cylinder");
    std::uint32_t wall = face_of_kind(can, "cylinder");
    FaceCurvature c = must(can.face_curvature_at(wall, {20, 0, 12}), "face_curvature_at cylinder");
    check(std::fabs(c.max - 0.1) < 1e-9 && std::fabs(c.min) < 1e-9 && std::fabs(c.mean - 0.05) < 1e-9 && std::fabs(c.point[0] - 10) < 1e-9,
          "cylinder: max " + num(c.max) + ", min " + num(c.min) + ", mean " + num(c.mean) + ", x " + num(c.point[0]));
    FaceCurvatureMap m = must(can.face_curvature_map(wall, 0), "face_curvature_map");
    check(m.samples > 0 && std::fabs(m.max.min - 0.1) < 1e-9 && std::fabs(m.max.max - 0.1) < 1e-9 && std::fabs(m.radius - 10) < 1e-9,
          "cylinder map: samples " + std::to_string(m.samples) + ", max " + num(m.max.min) + ".." + num(m.max.max) + ", radius " + num(m.radius));
    return {};
}

// 4: face_slope_deviation_and_tangent_plane_on_a_cylinder
static Result<void> face_slope_deviation_and_tangent_plane_on_a_cylinder() {
    double r = 10.0;
    Solid can = must(Solid::cylinder(r, 30), "cylinder");
    std::uint32_t wall = face_of_kind(can, "cylinder");
    FaceSlope s = must(can.face_slope(wall, {0, 0, 1}, 8), "face_slope");
    check(std::fabs(s.angle.min - PI / 2) < 1e-9 && std::fabs(s.angle.max - PI / 2) < 1e-9 && s.samples > 0,
          "face_slope: " + num(s.angle.min) + ".." + num(s.angle.max));
    FaceDeviation d = must(can.points_deviation(wall, {{r + 0.5, 0, 5}, {0, r - 0.5, 10}}, 0.1), "points_deviation");
    check(d.count == 2 && d.within == 0 && std::fabs(d.high - 0.5) < 1e-9 && std::fabs(d.low + 0.5) < 1e-9,
          "points_deviation: count " + std::to_string(d.count) + ", within " + std::to_string(d.within) + ", high " + num(d.high) +
              ", low " + num(d.low));
    Solid wider = must(Solid::cylinder(r + 0.25, 30), "wider");
    FaceDeviation g = must(can.faces_deviation(wall, wider, face_of_kind(wider, "cylinder"), 8), "faces_deviation");
    check(std::fabs(g.max - 0.25) < 1e-9 && std::fabs(g.high + 0.25) < 1e-9 && g.angle < 1e-9,
          "faces_deviation: max " + num(g.max) + ", high " + num(g.high) + ", angle " + num(g.angle));
    std::vector<std::uint32_t> rims = must(can.face_edges(wall), "face_edges");
    std::optional<EdgeTangentPlane> plane;
    for (std::uint32_t e : rims) {
        Result<EdgeTangentPlane> p = can.face_tangent_plane_at_edge(wall, e, 0.5);
        if (p) {
            plane = p.value();
            break;
        }
    }
    check(plane.has_value(), "a rim of the wall has a tangent plane");
    if (plane) {
        check(std::fabs(plane->normal[2]) < 1e-9 && std::fabs(plane->tangent[2]) < 1e-9 && std::fabs(std::fabs(plane->inward[2]) - 1) < 1e-9,
              "tangent plane: normal.z " + num(plane->normal[2]) + ", tangent.z " + num(plane->tangent[2]) + ", inward.z " +
                  num(plane->inward[2]));
    }
    refused(can.face_slope(wall, {0, 0, 0}), "face_slope: ", "zero direction");
    refused(can.points_deviation(wall, {}), "points_deviation: ", "no points");
    return {};
}

// 5: curvature_rate_and_a_g3_blend
static Result<void> curvature_rate_and_a_g3_blend() {
    // y = x^2 over [-1, 1]: dk/ds at t = 0.75 (x = 0.5) is -24 x / (1 + 4x^2)^3 = -1.5.
    NurbsCurve parabola = must(NurbsCurve::make({{-1, 1, 0}, {0, -1, 0}, {1, 1, 0}}, 2), "parabola");
    double rate = must(parabola.curvature_derivative(0.75), "curvature_derivative");
    check(std::fabs(rate + 1.5) < 1e-9, "parabola dk/ds " + num(rate));
    NurbsCurve a = must(NurbsCurve::through({{0, 0, 0}, {2, 0.5, 0.2}, {4, 1.5, 1.0}, {5, 3, 2}}), "a");
    NurbsCurve b = must(NurbsCurve::through({{9, 6, 1}, {9.5, 8, 0}, {11, 9, -1.5}, {13, 9.5, -1}}), "b");
    NurbsCurve g = must(NurbsCurve::blend(a, true, b, false, 3), "G3 blend");
    std::pair<double, double> da = must(a.domain(), "domain a");
    std::pair<double, double> dg = must(g.domain(), "domain g");
    double ka = must(a.curvature_derivative(da.second), "dk/ds a");
    double kg = must(g.curvature_derivative(dg.first), "dk/ds g");
    check(std::fabs(ka - kg) < 1e-9 * std::fmax(std::fabs(ka), 1e-6), "G3 blend dk/ds " + num(ka) + " vs " + num(kg));
    refused(a.curvature_derivative(99), "nurbs_curve_curvature_derivative: ", "t outside");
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
        {"n_sided_patch_guided_passes_through_a_point_and_a_curve", n_sided_patch_guided_passes_through_a_point_and_a_curve},
        {"lofts_and_networks_matched_to_faces", lofts_and_networks_matched_to_faces},
        {"face_curvature_is_exact", face_curvature_is_exact},
        {"face_slope_deviation_and_tangent_plane_on_a_cylinder", face_slope_deviation_and_tangent_plane_on_a_cylinder},
        {"curvature_rate_and_a_g3_blend", curvature_rate_and_a_g3_blend},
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
    std::printf("surface_continuity: ok\n");
    return 0;
}
