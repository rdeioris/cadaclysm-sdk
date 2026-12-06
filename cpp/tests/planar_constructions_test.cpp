// Planar constructions -- Profile::through, Profile::fit, Profile::medial_axis with its
// MedialBranch records, Solid::draft_sheet and Solid::evolved with EvolvedJoin -- at parity with
// the Python reference's tests test_profile_through_and_fit, test_profile_medial_axis and
// test_draft_sheet_and_evolved in test_cadaclysm_blacksmith.py, every figure a closed form written
// out here. The kernel's own correctness is the kernel's tests' job. Needs the kernel library and
// a license; the exit code is the verdict.
//
//     cadaclysm_planar_constructions_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Frame;
using bs::Profile;
using bs::Solid;
using bs::Vec2;

static int failures = 0;
static const double PI = 3.14159265358979323846;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

static std::string num(double v) {
    char buf[64];
    std::snprintf(buf, sizeof buf, "%.17g", v);
    return buf;
}

static void near(double got, double want, double tol, const std::string& what) {
    check(std::fabs(got - want) <= tol, what + ": got " + num(got) + ", want " + num(want));
}

static void near_rel(double got, double want, double rel, const std::string& what) {
    near(got, want, rel * std::fabs(want), what);
}

template <class T>
static T must(Result<T> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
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

static double area(const Profile& p) { return must(p.area_properties(), "area_properties").area; }

static void through_and_fit() {
    std::vector<Vec2> pts = {Vec2{0, 0}, Vec2{1, 2}, Vec2{3, 3}, Vec2{5, 1}, Vec2{6, 4}};
    Profile p = must(Profile::through(pts, 3, false, Vec2{1, 0}, Vec2{0, 1}), "through");
    bs::ProfilePolylines lines = must(p.polylines(1e-5), "polylines");
    check(lines.size() == 1, "through: one polyline");
    near(lines[0][0], 0, 1e-12, "through: start x");
    near(lines[0][1], 0, 1e-12, "through: start y");
    Profile ring = must(Profile::through({Vec2{0, 0}, Vec2{4, 0}, Vec2{4, 3}, Vec2{0, 3}}, 3, true), "through closed");
    check(area(ring) > 10, "through closed: area " + num(area(ring)));
    refused(Profile::through({Vec2{0, 0}, Vec2{4, 0}, Vec2{4, 3}}, 3, true, Vec2{1, 0}), "profile_through: ",
            "through closed with a tangent");

    std::vector<Vec2> wave;
    for (int i = 0; i < 61; ++i) wave.push_back(Vec2{i * 0.1, std::sin(i * 0.1) + 0.002 * std::sin(i * 1.7)});
    bs::FittedProfile fitted = must(Profile::fit(wave, 3, 0.01), "fit");
    check(fitted.error > 0 && fitted.error <= 0.01, "fit: error " + num(fitted.error));
    check(must(fitted.profile.polylines(1e-5), "fit polylines").size() == 1, "fit: one polyline");
    refused(Profile::fit(wave, 3, 0), "profile_fit: ", "fit at tolerance 0");
}

static void medial_axis() {
    std::vector<bs::MedialBranch> axis = must(must(Profile::rect(10, 4), "rect").medial_axis(1e-4), "medial_axis");
    check(axis.size() == 5, "medial_axis: " + std::to_string(axis.size()) + " branches, want 5");
    auto has = [&](double x, double y, double r) {
        for (const bs::MedialBranch& b : axis) {
            if (b.points.empty()) continue;
            for (std::size_t i : {std::size_t(0), b.points.size() - 1}) {
                if (std::hypot(b.points[i][0] - x, b.points[i][1] - y) < 1e-9 && std::fabs(b.radii[i] - r) < 1e-9) return true;
            }
        }
        return false;
    };
    check(has(-3, 0, 2) && has(3, 0, 2), "medial_axis: the spine's ends at (+-3, 0) with radius 2");
    for (const Vec2& c : {Vec2{-5, -2}, Vec2{5, -2}, Vec2{5, 2}, Vec2{-5, 2}}) {
        check(has(c[0], c[1], 0), "medial_axis: an end at the corner (" + num(c[0]) + ", " + num(c[1]) + ")");
    }
    for (const bs::MedialBranch& b : axis) {
        check(b.error <= 1e-4 && !b.closed, "medial_axis: branch error " + num(b.error));
        check(b.points.size() == b.radii.size(), "medial_axis: a radius a point");
    }

    Profile c10 = must(Profile::circle(10), "circle 10");
    Profile c4 = must(Profile::circle(4), "circle 4");
    std::vector<bs::MedialBranch> ring = must(must(Profile::from_loops({c10, c4}), "from_loops").medial_axis(1e-4), "ring medial_axis");
    check(ring.size() == 1, "ring medial_axis: " + std::to_string(ring.size()) + " branches, want 1");
    if (ring.size() == 1) {
        check(ring[0].closed, "ring medial_axis: closed");
        bool on = true;
        for (std::size_t i = 0; i < ring[0].points.size(); ++i) {
            on = on && std::fabs(std::hypot(ring[0].points[i][0], ring[0].points[i][1]) - 7) < 1e-9 &&
                 std::fabs(ring[0].radii[i] - 3) < 1e-9;
        }
        check(on, "ring medial_axis: every point at 7 with radius 3");
    }
    refused(must(Profile::rect(1, 1), "rect").medial_axis(-1), "profile_medial_axis: ", "medial_axis tolerance -1");
}

static void draft_sheet_and_evolved() {
    Frame xy = must(Frame::xy(), "xy");
    Profile sq = must(Profile::rect(10, 10), "rect");
    const double a = 10 * PI / 180;
    Solid sheet = must(Solid::draft_sheet(sq, xy, a, 5), "draft_sheet");
    const double top = 10 + 10 * std::tan(a);
    near_rel(must(sheet.mass(), "mass").area, 4 * 0.5 * (10 + top) * 5 / std::cos(a), 1e-6, "draft_sheet: area");
    Solid slab = must(must(Solid::cuboid(100, 100, 1), "cuboid").translate(0, 0, 3.5), "translate");
    Solid stopped = must(Solid::draft_sheet(sq, xy, a, 1, &slab), "draft_sheet stopped");
    near_rel(must(stopped.mass(), "mass").area, 4 * 0.5 * (10 + 10 + 6 * std::tan(a)) * 3 / std::cos(a), 1e-4,
             "draft_sheet stopped: area");
    refused(Solid::draft_sheet(sq, xy, a, 0), "draft_sheet: ", "draft_sheet of length 0");

    Profile band = must(Profile::polyline({Vec2{0, 0}, Vec2{1, 0}, Vec2{1, 2}, Vec2{0, 2}}, true), "polyline");
    near_rel(must(must(Solid::evolved(sq, xy, band), "evolved").mass(), "mass").volume, 88, 1e-6, "evolved: volume");
    Profile chamfer = must(Profile::polyline({Vec2{0, 0}, Vec2{1, 0}, Vec2{0, 1}}, true), "polyline");
    near_rel(must(must(Solid::evolved(sq, xy, chamfer, true), "evolved chamfer").mass(), "mass").volume, 20 + 4.0 / 3.0, 1e-6,
             "evolved chamfer: volume");
    Profile outside = must(Profile::polyline({Vec2{1, 0}, Vec2{2, 0}, Vec2{2, 3}, Vec2{1, 3}}, true), "polyline");
    near_rel(must(must(Solid::evolved(sq, xy, outside, true, bs::EvolvedJoin::round), "evolved round").mass(), "mass").volume,
             (40 + 3 * PI) * 3, 1e-4, "evolved round: volume");
    refused(Solid::evolved(sq, xy, chamfer, true, bs::EvolvedJoin::round), "evolved: round joins", "evolved chamfer round");
}

int main(int argc, char** argv) {
    if (argc > 1) {
        Result<void> loaded = bs::license(argv[1]);
        if (!loaded) {
            std::fprintf(stderr, "license: %s\n", loaded.error().message.c_str());
            return 1;
        }
    }
    through_and_fit();
    medial_axis();
    draft_sheet_and_evolved();
    if (failures) {
        std::fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    std::printf("planar constructions: ok\n");
    return 0;
}
