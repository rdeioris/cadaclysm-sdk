// Composite curves and wire projection -- at parity with the Python reference's tests in
// test_cadaclysm_blacksmith.py: test_a_composite_curve_walks_a_chain_as_one_curve,
// test_a_composite_curve_from_a_rim_pipes_round_it and test_a_wire_projects_onto_a_solids_faces.
// The kernel's own correctness is the kernel's tests' job. Needs the kernel library and a
// license; the exit code is the verdict.
//
//     cadaclysm_composite_curve_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <optional>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::CompositeCurve;
using bs::CompositeFoot;
using bs::NurbsCurve;
using bs::ProjectedCurve;
using bs::Solid;
using bs::SweepPath;
using bs::Vec3;

static int failures = 0;
static const double kPi = 3.14159265358979323846;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

static double dist3(const Vec3& a, const Vec3& b) { return std::hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]); }

// A value the test cannot go on without: a refusal here is a failure of the test, not of a check.
template <class T>
static T must(Result<T> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
}

// A refusal whose message starts with `prefix` and holds `holds`.
template <class T>
static void refused(const Result<T>& r, const std::string& prefix, const std::string& holds, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& got = r.error().message;
    check(got.compare(0, prefix.size(), prefix) == 0 && got.find(holds) != std::string::npos,
          what + ": refused with \"" + got + "\", wanted \"" + prefix + "...\" holding \"" + holds + "\"");
}

static NurbsCurve segment(const Vec3& a, const Vec3& b) { return must(NurbsCurve::make({a, b}, 1), "line"); }

// 1: three lines given out of order, one reversed, walked as one curve.
static Result<void> a_chain_walks_as_one_curve() {
    NurbsCurve a = segment({0, 0, 0}, {1, 0, 0});
    NurbsCurve b = segment({1, 0, 0}, {1, 2, 0});
    NurbsCurve c = segment({0, 2, 0}, {1, 2, 0});  // runs into b's end: walked reversed
    CompositeCurve chain = must(CompositeCurve::make({b, c, a}, 1e-9), "chain");
    check(chain.count() == 3, "three pieces, got " + std::to_string(chain.count()));
    std::pair<double, double> dom = must(chain.domain(), "domain");
    check(dom.first == 0.0 && dom.second == 3.0, "domain (0, 3)");
    std::pair<double, double> range = must(chain.piece_range(1), "piece_range");
    check(range.first == 1.0 && range.second == 2.0, "piece 1 over (1, 2)");
    check(dist3(must(chain.point(0.0), "point 0"), Vec3{0, 0, 0}) < 1e-12, "point(0) is (0, 0, 0)");
    check(dist3(must(chain.point(1.5), "point 1.5"), Vec3{1, 1, 0}) < 1e-12, "point(1.5) is (1, 1, 0)");
    check(dist3(must(chain.point(3.0), "point 3"), Vec3{0, 2, 0}) < 1e-12, "point(3) is (0, 2, 0)");
    check(!chain.is_closed(), "an open chain reads open");
    check(std::fabs(must(chain.length(), "length").length - 4.0) < 1e-9, "length 4");
    CompositeFoot foot = must(chain.closest_point(Vec3{1.5, 1.2, 3.0}), "closest_point");
    check(foot.piece == 1 && std::fabs(foot.t - 1.6) < 1e-9 && std::fabs(foot.distance - std::hypot(0.5, 3.0)) < 1e-9,
          "closest point on piece 1 at 1.6, got piece " + std::to_string(foot.piece) + " at " + std::to_string(foot.t));
    check(dist3(must(chain.derivatives(2.5, 1), "derivatives")[1], Vec3{-1, 0, 0}) < 1e-12, "the derivative at 2.5 is (-1, 0, 0)");
    NurbsCurve joined = must(chain.to_nurbs(), "to_nurbs");
    check(dist3(must(joined.point(must(joined.domain(), "joined domain").second), "joined end"), Vec3{0, 2, 0}) < 1e-12,
          "to_nurbs ends at (0, 2, 0)");
    std::vector<NurbsCurve> pieces = must(chain.pieces(), "pieces");
    check(pieces.size() == 3, "three pieces read back");
    for (const NurbsCurve& p : pieces) check(p.degree() == 1, "every piece a line");
    NurbsCurve far = segment({5, 5, 5}, {6, 5, 5});
    refused(CompositeCurve::make({a, far}, 1e-6), "composite_curve_new: ", "curve 1 is", "a far curve");
    return {};
}

// 2: a cylinder's rim, piped round.
static Result<void> a_rim_pipes_round() {
    Solid cyl = must(Solid::cylinder(3, 5), "cylinder");
    std::optional<std::uint32_t> rim;
    for (const bs::Edge& e : must(cyl.edge_rows(), "edges")) {
        if (e.kind == "circle") {
            rim = e.index;
            break;
        }
    }
    if (!rim) {
        check(false, "the cylinder has no circle edge");
        return {};
    }
    CompositeCurve ring = must(CompositeCurve::from_edges(cyl, {*rim}), "from_edges");
    check(ring.is_closed(), "the rim is closed");
    check(std::fabs(must(ring.length(), "rim length").length - 6 * kPi) < 1e-9, "the rim's length is 6 pi");
    SweepPath path = SweepPath::along_composite(ring, 1e-6);
    check(path.err() == nullptr, "along_composite: " + (path.err() ? path.err()->message : std::string()));
    Solid tube = must(Solid::pipe(path, 0.5), "pipe");
    double volume = must(tube.mass(), "mass").volume;
    check(std::fabs(volume - kPi * 0.25 * 6 * kPi) < 1e-3 * volume, "the piped rim's volume, got " + std::to_string(volume));
    return {};
}

// 3: a line projected onto a box, along -z and along the normals, and across a cylinder's wall.
static Result<void> a_wire_projects_onto_faces() {
    Solid box = must(Solid::cuboid(10, 10, 10), "cuboid");
    CompositeCurve line = must(CompositeCurve::make({segment({-10, -2, 20}, {10, 2, 20})}), "line");
    std::vector<ProjectedCurve> down = must(line.projected_along(box, Vec3{0, 0, -1}, {}, 1e-6), "projected along");
    check(down.size() == 2, "along -z gives two curves, got " + std::to_string(down.size()));
    for (const ProjectedCurve& r : down) {
        check(r.exact && r.error == 0.0, "onto a plane is exact");
        std::pair<double, double> d = must(r.curve.domain(), "domain");
        Vec3 p0 = must(r.curve.point(d.first), "start");
        Vec3 p1 = must(r.curve.point(d.second), "end");
        check(std::hypot(p0[0] + 5, p0[1] + 1) < 1e-9 && std::hypot(p1[0] - 5, p1[1] - 1) < 1e-9, "each runs (-5, -1) to (5, 1)");
    }
    std::vector<ProjectedCurve> normal = must(line.projected_normal(box, {}, 16.0, 1e-6), "projected normal");
    check(normal.size() == 1, "along the normals within 16 gives one curve, got " + std::to_string(normal.size()));
    if (normal.size() == 1) {
        Vec3 p = must(normal[0].curve.point(must(normal[0].curve.domain(), "domain").first), "start");
        check(std::fabs(p[2] - 5) < 1e-9, "it lies on the top at z = 5");
    }
    refused(line.projected_along(box, Vec3{0, 0, -1}, {99}), "composite_curve_projected: ", "face 99 of 6", "face 99");

    Solid cyl = must(Solid::cylinder(3, 5), "cylinder");
    std::uint32_t wall = 0;
    while (wall < cyl.face_count() && must(cyl.face_kind(wall), "face_kind") != "cylinder") ++wall;
    CompositeCurve across = must(CompositeCurve::make({segment({-10, 1, 1}, {-10, -1, 4})}), "across");
    std::vector<ProjectedCurve> hits = must(across.projected_along(cyl, Vec3{1, 0, 0}, {wall}, 1e-6), "projected across");
    check(hits.size() == 2, "across the wall gives two curves, got " + std::to_string(hits.size()));
    for (const ProjectedCurve& r : hits) {
        check(!r.exact && r.error <= 1e-6 && r.face == wall, "fitted onto the wall within 1e-6");
        std::pair<double, double> d = must(r.curve.domain(), "domain");
        for (int k = 0; k <= 10; ++k) {
            Vec3 p = must(r.curve.point(d.first + (d.second - d.first) * k / 10), "point");
            check(std::fabs(std::hypot(p[0], p[1]) - 3) < 2e-6, "on the wall at radius 3");
        }
    }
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
        {"a_chain_walks_as_one_curve", a_chain_walks_as_one_curve},
        {"a_rim_pipes_round", a_rim_pipes_round},
        {"a_wire_projects_onto_faces", a_wire_projects_onto_faces},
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
    std::printf("composite_curve: ok\n");
    return 0;
}
