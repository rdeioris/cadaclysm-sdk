// Equation surfaces and solids, implicit fields and lattice infill -- NurbsSurface::from_equation
// and from_height, Solid::from_equation, from_height and from_implicit,
// TriangleMesh::from_implicit and file, Solid::lattice_infill_mesh and lattice_infill -- at parity with
// the Python reference's tests in test_cadaclysm_blacksmith.py: a torus and a sphere against
// their closed forms, a thickened sheet, height fields, an implicit sphere, a cube cut from a
// box, a gyroid half, a lattice infill, and the refusals in the library's words. Needs the
// kernel library and a license; the exit code is the verdict.
//
//     cadaclysm_equation_solids_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <utility>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::EquationSurfaceReport;
using bs::ImplicitReport;
using bs::NurbsSurface;
using bs::Solid;
using bs::TriangleMesh;

static const double kPi = 3.14159265358979323846;
static int failures = 0;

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
    check(std::fabs(got - want) <= tol, what + ": got " + num(got) + ", want " + num(want) + " within " + num(tol));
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

static double volume(const Solid& s, const std::string& what) { return must(s.mass(), what + " mass").volume; }

static void equation_solids() {
    const std::string torus = R"({"R": 10, "r": 3})";
    const std::string tx = "(R + r * cos(v)) * cos(u)", ty = "(R + r * cos(v)) * sin(u)", tz = "r * sin(v)";
    auto sheet = must(NurbsSurface::from_equation(tx, ty, tz, {0, 2 * kPi}, {0, 2 * kPi}, torus, 1e-4), "torus sheet");
    const EquationSurfaceReport& fit = sheet.second;
    check(fit.closed == std::make_pair(true, true), "torus closed both ways");
    check(fit.periodic == std::make_pair(true, true), "torus periodic both ways");
    check(fit.error <= 1e-4, "torus fit error <= 1e-4: got " + num(fit.error));
    check(fit.samples > 100, "torus samples > 100");
    check(sheet.first.fit_error() && *sheet.first.fit_error() == fit.error, "the sheet's fit_error is the report's");

    auto body = must(Solid::from_equation(tx, ty, tz, {0, 2 * kPi}, {0, 2 * kPi}, torus, 1e-4), "torus solid");
    const double torus_volume = 2 * kPi * kPi * 10 * 9;
    near(volume(body.first, "torus"), torus_volume, 1e-4 * torus_volume, "torus volume");
    check(body.first.fit_error() && *body.first.fit_error() == body.second.error, "the solid's fit_error is the report's");

    auto ball = must(Solid::from_equation("4 * sin(v) * cos(u)", "4 * sin(v) * sin(u)", "4 * cos(v)", {0, 2 * kPi}, {0, kPi}), "sphere");
    check(ball.second.poles == std::array<bool, 4>{false, false, true, true}, "sphere poles at v0 and v1");
    const double ball_volume = 4.0 / 3.0 * kPi * 64;
    near(volume(ball.first, "sphere"), ball_volume, 1e-3 * ball_volume, "sphere volume");

    refused(Solid::from_equation("u", "v", "u * v / 4", {0, 4}, {0, 3}),
            "solid_from_equation: the surface is open along u and v: give a thickness", "an open surface with no thickness");
    auto plate = must(Solid::from_equation("u", "v", "u * v / 4", {0, 4}, {0, 3}, "", 1e-3, 3, {}, 0, std::nullopt, {"u", "v"}, 0.5),
                      "thickened plate");
    // to first order in the thickness, the sheet's area (a midpoint sum of
    // |r_u x r_v| = sqrt(1 + (u/4)^2 + (v/4)^2)) times the thickness
    double area = 0.0;
    for (int i = 0; i < 400; ++i) {
        for (int j = 0; j < 400; ++j) {
            const double a = (i + 0.5) / 400, b = (j + 0.5) * 0.75 / 400;
            area += std::sqrt(1 + a * a + b * b);
        }
    }
    area *= 12.0 / 160000.0;
    near(volume(plate.first, "plate"), area * 0.5, 0.02 * area * 0.5, "plate volume");

    auto field = must(NurbsSurface::from_height("x^2 + x * y - y^3 / 4", {-1, 2}, {0, 1}), "height field");
    check(field.second.error < 1e-9, "height field fit error < 1e-9: got " + num(field.second.error));
    check(field.second.closed == std::make_pair(false, false), "a height field is open");
    auto block = must(Solid::from_height("3 + x * y / 10 + sin(x) * sin(y)", {0, kPi}, {0, kPi}, "", 1e-5), "height block");
    const double half = kPi * kPi / 2;
    near(volume(block.first, "block"), 3 * kPi * kPi + half * half / 10 + 4, 1e-3, "height block volume");
    refused(Solid::from_height("sin(x)", {0, 6}), "solid_from_height: the surface reaches the base z = 0", "a field reaching the base");
    refused(NurbsSurface::from_equation("u", "sqrt(0.5 - v)"), "nurbs_surface_from_equation: ", "sqrt of a negative number");
}

static void implicit_fields() {
    auto sphere = must(TriangleMesh::from_implicit("sqrt(x^2 + y^2 + z^2) - r", {-12, -12, -12, 12, 12, 12}, 1.0, R"({"r": 10})"),
                       "implicit sphere");
    const ImplicitReport& r = sphere.second;
    check(r.closed, "implicit sphere closed");
    check(r.deviation < 0.1, "implicit sphere deviation < 0.1: got " + num(r.deviation));
    check(r.triangles > 1000 && r.samples > 1000, "implicit sphere triangles and samples > 1000");
    const double ball = 4.0 / 3.0 * kPi * 1000;
    near(r.volume, ball, 1e-2 * ball, "implicit sphere volume");
    check(must(sphere.first.triangle_count(), "triangle_count") == r.triangles, "the report counts the mesh's triangles");
    // The mesh written out: binary STL, fifty bytes a triangle after the 84-byte head; a 3MF zip.
    const std::vector<std::uint8_t> stl = must(sphere.first.file("stl"), "implicit sphere as STL");
    check(stl.size() == 84 + 50 * static_cast<std::size_t>(r.triangles), "implicit sphere STL size");
    const std::vector<std::uint8_t> threemf = must(sphere.first.file("3mf", "ball"), "implicit sphere as 3MF");
    check(threemf.size() > 4 && threemf[0] == 'P' && threemf[1] == 'K', "implicit sphere 3MF is a zip");
    refused(sphere.first.file("step"), "triangle_mesh_file: format \"step\"", "a mesh file format it does not write");

    auto cube = must(Solid::from_implicit("-1", {0, 0, 0, 8, 6, 4}, 0.7, "", 0, bs::FromMeshMode::planes), "implicit cube");
    check(cube.first.face_count() == 6, "the cube in planes has 6 faces: got " + std::to_string(cube.first.face_count()));
    near(cube.second.volume, 192, 1e-6, "cube volume");

    auto half = must(Solid::from_implicit("gyroid(x, y, z, 10)", {-10, -10, -10, 10, 10, 10}, 0.8), "gyroid half");
    near(half.second.volume / 8000, 0.5, 5e-3, "the gyroid fills half its box");

    refused(TriangleMesh::from_implicit("-1", {0, 0, 0, 100, 100, 100}, 0.01, "", 1000), "triangle_mesh_from_implicit: ",
            "a grid over max_voxels");

    Solid box = must(Solid::cuboid(20, 20, 20), "cuboid");
    auto infill = must(box.lattice_infill_mesh(1.5, 8, 1, 0.8), "lattice_infill_mesh");
    check(infill.second.closed, "the infill mesh is closed");
    check(infill.second.volume > 2000 && infill.second.volume < 8000, "infill volume in (2000, 8000): got " + num(infill.second.volume));
    auto solid = must(box.lattice_infill(1.5, 8, 1, 0.8, bs::Lattice::diamond), "lattice_infill");
    check(solid.second.closed, "the diamond infill is closed");
    near(volume(solid.first, "infill"), solid.second.volume, 1e-6 * solid.second.volume, "infill solid volume");
    refused(box.lattice_infill_mesh(0, 8, 1, 0.8), "triangle_mesh_lattice_infill: wall 0 is not a positive length", "a zero wall");
}

int main(int argc, char** argv) {
    if (argc > 1) {
        Result<void> loaded = bs::license(argv[1]);
        if (!loaded) {
            std::fprintf(stderr, "license: %s\n", loaded.error().message.c_str());
            return 1;
        }
    }
    equation_solids();
    implicit_fields();
    if (failures) {
        std::fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    std::printf("equation_solids: ok\n");
    return 0;
}
