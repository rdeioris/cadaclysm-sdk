// Curve and mesh extras -- Solid::ellipsoid, NurbsCurve::hermite, torsion and
// perpendicular_frames, TriangleMesh::measure -- at parity with the Python reference's
// TestCurveMeshExtras, every figure computed by hand: an ellipsoid of semi-axes 1, 2, 3, the
// twisted cubic (t, t^2, t^3) as a Hermite spline, a unit cube mesh from (10, 20, 30) and one flat
// triangle. The kernel's own correctness is the kernel's tests' job. Needs the kernel library and a
// license; the exit code is the verdict.
//
//     cadaclysm_curve_mesh_extras_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <string>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::NurbsCurve;
using bs::Solid;
using bs::TriangleMesh;
using bs::Vec3;

static int failures = 0;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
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

static bool near(double a, double b, double tol) { return std::fabs(a - b) <= tol; }

static bool near3(const Vec3& a, const Vec3& b, double tol) {
    return near(a[0], b[0], tol) && near(a[1], b[1], tol) && near(a[2], b[2], tol);
}

static std::string str3(const Vec3& v) {
    return "(" + std::to_string(v[0]) + ", " + std::to_string(v[1]) + ", " + std::to_string(v[2]) + ")";
}

// The twisted cubic (t, t^2, t^3) on [0, 1].
static Result<NurbsCurve> twisted_cubic() {
    return NurbsCurve::hermite({Vec3{0, 0, 0}, Vec3{1, 1, 1}}, {Vec3{1, 0, 0}, Vec3{1, 2, 3}});
}

static Result<void> ellipsoid() {
    CADACLYSM_TRY(e, Solid::ellipsoid(1, 2, 3));
    check(e.face_count() == 1, "ellipsoid: " + std::to_string(e.face_count()) + " faces, not 1");
    CADACLYSM_TRY(m, e.mass());
    check(near(m.volume, 8 * std::acos(-1.0), 1e-6), "ellipsoid volume 8 pi: " + std::to_string(m.volume));
    refused(Solid::ellipsoid(1, 0, 1), "ellipsoid: ", "a zero radius");
    return {};
}

static Result<void> hermite_and_torsion() {
    CADACLYSM_TRY(c, twisted_cubic());
    CADACLYSM_TRY(p, c.point(0.5));
    check(near3(p, {0.5, 0.25, 0.125}, 1e-12), "point at 0.5: " + str3(p));
    CADACLYSM_TRY(t0, c.torsion(0.0));
    check(near(t0, 3.0, 1e-12), "torsion at 0 is 3: " + std::to_string(t0));
    CADACLYSM_TRY(t1, c.torsion(1.0));
    check(near(t1, 3.0 / 19.0, 1e-12), "torsion at 1 is 3/19: " + std::to_string(t1));
    refused(c.torsion(2.0), "nurbs_curve_torsion: ", "torsion outside the domain");
    refused(NurbsCurve::hermite({Vec3{0, 0, 0}}, {Vec3{1, 0, 0}}), "nurbs_curve_hermite: ", "one point");
    refused(NurbsCurve::hermite({Vec3{0, 0, 0}, Vec3{1, 1, 1}}, {Vec3{1, 0, 0}}), "nurbs_curve_hermite: 2 points need 2 tangents, got 1",
            "a missing tangent");
    return {};
}

static Result<void> perpendicular_frames() {
    CADACLYSM_TRY(c, twisted_cubic());
    CADACLYSM_TRY(frames, c.perpendicular_frames({0.0, 0.3, 0.9}));
    check(frames.size() == 3, std::to_string(frames.size()) + " frames, not 3");
    if (frames.size() == 3) {
        CADACLYSM_TRY(at, c.point(0.3));
        check(near3(frames[1].origin(), at, 1e-12), "frame 1's origin " + str3(frames[1].origin()) + " is the point at 0.3 " + str3(at));
        CADACLYSM_TRY(alone, c.perpendicular_frames({0.9}));
        check(alone.size() == 1 && near3(frames[2].y(), alone[0].y(), 1e-9), "frame 2's y is the same asked alone");
    }
    refused(c.perpendicular_frames({1.5}), "nurbs_curve_perpendicular_frames: ", "a parameter outside the domain");
    CADACLYSM_TRY(none, c.perpendicular_frames({}));
    check(none.empty(), "no parameters, no frames");
    return {};
}

static Result<void> mesh_measure() {
    std::vector<Vec3> positions;
    for (int k = 0; k < 8; ++k) positions.push_back(Vec3{10.0 + (k & 1), 20.0 + ((k >> 1) & 1), 30.0 + ((k >> 2) & 1)});
    const std::uint32_t quads[6][4] = {{0, 2, 3, 1}, {4, 5, 7, 6}, {0, 1, 5, 4}, {2, 6, 7, 3}, {0, 4, 6, 2}, {1, 3, 7, 5}};
    std::vector<std::array<std::uint32_t, 3>> triangles;
    for (const auto& q : quads) {
        triangles.push_back({q[0], q[1], q[2]});
        triangles.push_back({q[0], q[2], q[3]});
    }
    CADACLYSM_TRY(cube, TriangleMesh::make(positions, triangles));
    CADACLYSM_TRY(m, cube.measure());
    check(near(m.area, 6, 1e-12), "cube area 6: " + std::to_string(m.area));
    check(near(m.volume, 1, 1e-12), "cube volume 1: " + std::to_string(m.volume));
    check(near3(m.centroid, {10.5, 20.5, 30.5}, 1e-12), "cube centroid: " + str3(m.centroid));
    CADACLYSM_TRY(tri, TriangleMesh::make({Vec3{0, 0, 0}, Vec3{3, 0, 0}, Vec3{0, 3, 0}}, {{0, 1, 2}}));
    CADACLYSM_TRY(f, tri.measure());
    check(near(f.area, 4.5, 1e-12), "triangle area 4.5: " + std::to_string(f.area));
    check(near(f.volume, 0, 1e-12), "triangle volume 0: " + std::to_string(f.volume));
    check(near3(f.centroid, {1, 1, 0}, 1e-12), "triangle centroid: " + str3(f.centroid));
    return {};
}

int main(int argc, char** argv) {
    if (argc > 1) {
        Result<void> loaded = bs::license(argv[1]);
        if (!loaded) {
            std::fprintf(stderr, "license: %s\n", loaded.error().message.c_str());
            return 1;
        }
    }
    struct Test {
        const char* name;
        Result<void> (*run)();
    };
    const Test tests[] = {
        {"ellipsoid", ellipsoid},
        {"hermite_and_torsion", hermite_and_torsion},
        {"perpendicular_frames", perpendicular_frames},
        {"mesh_measure", mesh_measure},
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
    std::printf("curve_mesh_extras: ok\n");
    return 0;
}
