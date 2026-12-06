// Feature extents -- Solid::extrude_feature, revolve_feature and sweep_feature with FeatureSpec
// and FeatureBound: up to next, thin mid-plane walls, up to a face, to a vertex, to a plane and a
// refusal -- at parity with the Python reference's test_feature_extents in
// test_cadaclysm_blacksmith.py, every figure a closed form written out here. The kernel's own
// correctness is the kernel's tests' job. Needs the kernel library and a license; the exit code is
// the verdict.
//
//     cadaclysm_feature_extents_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <utility>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::FeatureBound;
using bs::FeatureOperation;
using bs::FeatureSpec;
using bs::Frame;
using bs::Profile;
using bs::Solid;
using bs::SweepPath;
using bs::Vec2;
using bs::Vec3;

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

static void near_rel(double got, double want, double rel, const std::string& what) {
    check(std::fabs(got - want) <= rel * std::fabs(want), what + ": got " + num(got) + ", want " + num(want));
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

static double volume(const Solid& s) { return must(s.mass(), "mass").volume; }

static void feature_extents() {
    Frame xy = must(Frame::xy(), "xy");
    // A plate z in [0, 10]: a 10 x 10 pocket cut down from its top up to next goes through it.
    Profile rect = must(Profile::rect(10, 10), "rect");
    Solid plate = must(must(Solid::cuboid(40, 40, 10), "cuboid").translate(0, 0, 5), "translate");
    Frame down = must(Frame::make(Vec3{0, 0, 10}, Vec3{1, 0, 0}, Vec3{0, -1, 0}, Vec3{0, 0, -1}), "down");
    Solid cut = must(Solid::extrude_feature(rect, down, FeatureSpec(FeatureBound::to_next(), FeatureOperation::cut), &plate,
                                            nullptr, 1e-3),
                     "extrude_feature to next");
    near_rel(volume(cut), 16000 - 1000, 1e-9, "cut up to next: volume");
    // Thin mid-plane walls, 1 in and 2 out, 3 each side of the sketch.
    FeatureSpec thin_spec = FeatureSpec::symmetric(6);
    thin_spec.thin_inside = 1;
    thin_spec.thin_outside = 2;
    Solid thin = must(Solid::extrude_feature(rect, xy, thin_spec), "extrude_feature thin");
    near_rel(volume(thin), (196 - 64) * 6, 1e-9, "thin symmetric: volume");
    // Up to the underside of a lid z in [12, 20], 2 short of it.
    Solid lid = must(must(Solid::cuboid(60, 60, 8), "cuboid").translate(0, 0, 16), "translate");
    std::uint32_t under = 0;
    double low = HUGE_VAL;
    for (std::uint32_t f = 0; f < lid.face_count(); ++f) {
        double z = must(lid.face_inner_point(f), "face_inner_point").point[2];
        if (z < low) {
            low = z;
            under = f;
        }
    }
    Solid boss = must(Solid::extrude_feature(rect, xy, FeatureSpec(FeatureBound::to_face(under, -2)), nullptr, &lid, 1e-3),
                      "extrude_feature to face");
    near_rel(volume(boss), 1000, 1e-9, "to face: volume");
    // A quarter revolution to a vertex: +x turns toward -z about +y.
    Profile square = must(Profile::rect(2, 2), "rect");
    Solid quarter = must(Solid::revolve_feature(square, xy, Vec2{-6, 0}, Vec2{-6, 1},
                                                FeatureSpec(FeatureBound::to_point(Vec3{-6, 5, -3}))),
                         "revolve_feature to point");
    near_rel(volume(quarter), 12 * PI, 1e-6, "revolve to point: volume");
    // A sweep up a line to the plane z = 7.
    SweepPath path = SweepPath::at(Vec3{0, 0, 0}).line_to(Vec3{0, 0, 20});
    Solid swept = must(Solid::sweep_feature(square, xy, path,
                                            FeatureSpec(FeatureBound::to_plane(Vec3{0, 0, 7}, Vec3{0, 0, 1}))),
                       "sweep_feature to plane");
    near_rel(volume(swept), 28, 1e-9, "sweep to plane: volume");
    refused(Solid::extrude_feature(rect, xy, FeatureSpec(FeatureBound::distance(1), FeatureOperation::join)),
            "extrude_feature: a join, cut or intersect needs a target body", "join without a target");
}

int main(int argc, char** argv) {
    if (argc > 1) {
        Result<void> loaded = bs::license(argv[1]);
        if (!loaded) {
            std::fprintf(stderr, "license: %s\n", loaded.error().message.c_str());
            return 1;
        }
    }
    feature_extents();
    if (failures) {
        std::fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    std::printf("feature extents: ok\n");
    return 0;
}
