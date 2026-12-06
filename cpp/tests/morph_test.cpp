// Morph (space morphs) -- at parity with the Python reference's test_morph_* in
// test_cadaclysm_blacksmith.py, trimmed to what proves the marshalling: the twist's closed form,
// every kind, a bent rod's fit_error, a stretched box's exact volume, a mesh refined or not, the
// refusals' words. The kernel's own correctness is the kernel's tests' job. Needs the kernel
// library; the exit code is the verdict.
//
//     cadaclysm_morph_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <map>
#include <optional>
#include <string>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Frame;
using bs::Morph;
using bs::MorphedMesh;
using bs::NurbsCurve;
using bs::NurbsSurface;
using bs::Solid;
using bs::Vec3;

static int failures = 0;
static const double PI = 3.14159265358979323846;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

static bool near3(const Vec3& a, const Vec3& b, double tolerance) {
    return std::fabs(a[0] - b[0]) <= tolerance && std::fabs(a[1] - b[1]) <= tolerance && std::fabs(a[2] - b[2]) <= tolerance;
}

static std::string show(const Vec3& p) {
    return "(" + std::to_string(p[0]) + ", " + std::to_string(p[1]) + ", " + std::to_string(p[2]) + ")";
}

template <class T>
static bool ok(const Result<T>& r, const std::string& what) {
    if (r.ok()) return true;
    check(false, what + ": " + r.error().message);
    return false;
}

template <class T>
static void refused(const Result<T>& r, const std::string& words, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& got = r.error().message;
    check(got.find(words) != std::string::npos, what + ": refused with \"" + got + "\", wanted \"" + words + "\"");
}

static void twist_closed_form() {
    Result<Morph> m = Morph::twist({0, 0, 0}, {0, 0, 10}, PI / 2);
    if (!ok(m, "twist")) return;
    Result<std::string> kind = m->kind();
    check(kind.ok() && kind.value() == "twist", "twist kind");
    double a = PI / 4;
    Result<Vec3> p = m->point({1, 0, 5});
    check(p.ok() && near3(p.value(), {std::cos(a), std::sin(a), 5}, 1e-14), "twist (1,0,5)" + (p.ok() ? show(p.value()) : std::string()));
    Result<Vec3> top = m->point({1, 1, 10});
    check(top.ok() && near3(top.value(), {-1, 1, 10}, 1e-14), "twist (1,1,10)");
    Result<std::vector<Vec3>> below = m->points({{2, 0, -1}});
    check(below.ok() && below.value().size() == 1 && below.value()[0] == Vec3{2, 0, -1}, "twist below start stays");
    Result<Morph> endless = Morph::twist({0, 0, 0}, {0, 0, 1}, 0.5, true);
    if (ok(endless, "infinite twist")) {
        Result<Vec3> q = endless->point({1, 0, 3});
        check(q.ok() && near3(q.value(), {std::cos(1.5), std::sin(1.5), 3}, 1e-12), "infinite twist (1,0,3)");
    }
}

static void kinds() {
    Result<NurbsCurve> line = NurbsCurve::make({{0, 0, 0}, {1, 0, 0}}, 1);
    Result<NurbsCurve> other = NurbsCurve::make({{0, 0, 0}, {0, 2, 0}}, 1);
    Result<NurbsSurface> s0 = NurbsSurface::make({{0, 0, 0}, {0, 1, 0}, {1, 0, 0}, {1, 1, 0}}, {2, 2}, 1, 1);
    Result<NurbsSurface> s1 = NurbsSurface::make({{0, 0, 1}, {0, 1, 1}, {1, 0, 1}, {1, 1, 1}}, {2, 2}, 1, 1);
    Result<Frame> xy = Frame::xy();
    if (!ok(line, "line") || !ok(other, "other") || !ok(s0, "s0") || !ok(s1, "s1") || !ok(xy, "xy")) return;
    std::map<std::string, Result<Morph>> made;
    made.emplace("bend", Morph::bend({0, 0, 0}, {0, 0, 1}, {1, 0, 0}, 0.5));
    made.emplace("taper", Morph::taper({0, 0, 0}, {0, 0, 1}, 1, 2));
    made.emplace("stretch", Morph::stretch({0, 0, 0}, {0, 0, 1}, 2));
    made.emplace("flow", Morph::flow(line.value(), other.value()));
    made.emplace("splop", Morph::splop(xy.value(), s1.value(), 0.5, 0.5));
    made.emplace("sporph", Morph::sporph(s0.value(), s1.value()));
    made.emplace("maelstrom", Morph::maelstrom(xy.value(), 1, 2, 1));
    for (std::map<std::string, Result<Morph>>::const_iterator it = made.begin(); it != made.end(); ++it) {
        if (!ok(it->second, it->first)) continue;
        Result<std::string> kind = it->second->kind();
        check(kind.ok() && kind.value() == it->first, it->first + " kind");
        Result<Morph> quick = it->second->with_options(1e-3, true);
        if (ok(quick, it->first + " with_options")) {
            Result<std::string> again = quick->kind();
            check(again.ok() && again.value() == it->first, it->first + " with_options kind");
        }
    }
    const Result<Morph>& sporph = made.at("sporph");
    if (sporph.ok()) {
        Result<Vec3> p = sporph->point({0.25, 0.5, 0.1});
        check(p.ok() && near3(p.value(), {0.25, 0.5, 1.1}, 1e-9), "sporph point");
    }
}

static void bent_rod() {
    Result<Morph> bend = Morph::bend({0, 0, 0}, {10, 0, 0}, {0, 1, 0}, PI / 2);
    if (!ok(bend, "bend")) return;
    Result<Morph> tight = bend->with_options(1e-6);
    Result<NurbsCurve> straight = NurbsCurve::make({{0, 0, 0}, {10, 0, 0}}, 1);
    if (!ok(tight, "bend with_options") || !ok(straight, "rod")) return;
    Result<NurbsCurve> rod = tight->curve(straight.value());
    if (!ok(rod, "bent rod")) return;
    const std::optional<double>& error = rod->fit_error();
    check(error.has_value() && *error > 0 && *error <= 1e-6, "bent rod fit_error in (0, 1e-6]");
    double r = 10 / (PI / 2);
    Result<Vec3> end = rod->point(1.0);
    check(end.ok() && near3(end.value(), {r, r, 0}, 1e-12), "bent rod end" + (end.ok() ? show(end.value()) : std::string()));
}

static void stretched_box() {
    Result<Morph> stretch = Morph::stretch({0, 0, -5}, {0, 0, 5}, 20);
    Result<Solid> cube = Solid::cuboid(2, 2, 2);
    if (!ok(stretch, "stretch") || !ok(cube, "cuboid")) return;
    Result<Solid> box = stretch->solid(cube.value());
    if (!ok(box, "stretched box")) return;
    check(box->fit_error().has_value() && *box->fit_error() == 0.0, "stretched box fit_error 0");
    Result<bs::Mass> mass = box->mass();
    check(mass.ok() && std::fabs(mass.value().volume - 16.0) <= 1e-9, "stretched box volume 16");
}

static void mesh_refined_unless_quick() {
    std::vector<Vec3> positions = {{-1, 0, 0}, {1, 0, 0}, {1, 0, 10}, {-1, 0, 10}};
    std::vector<std::array<std::uint32_t, 3>> triangles = {{0, 1, 2}, {0, 2, 3}};
    Result<Morph> twist = Morph::twist({0, 0, 0}, {0, 0, 10}, PI);
    if (!ok(twist, "twist")) return;
    Result<Morph> quick = twist->with_options(0.01, true);
    Result<Morph> fine = twist->with_options(0.01);
    if (!ok(quick, "quick") || !ok(fine, "fine")) return;
    Result<MorphedMesh> q = quick->mesh(positions, triangles);
    if (ok(q, "quick mesh")) {
        check(q->triangles == triangles, "quick mesh keeps its 2 triangles");
        check(q->positions.size() == 4 && near3(q->positions[2], {-1, 0, 10}, 1e-12), "quick mesh vertex 2");
    }
    Result<MorphedMesh> f = fine->mesh(positions, triangles);
    if (ok(f, "fine mesh")) {
        check(f->triangles.size() > 100, "fine mesh refines past 100 triangles: " + std::to_string(f->triangles.size()));
        bool inside = true;
        for (const std::array<std::uint32_t, 3>& t : f->triangles) {
            for (std::uint32_t i : t) inside = inside && i < f->positions.size();
        }
        check(inside, "fine mesh indices inside its vertices");
    }
}

static void refusals() {
    refused(Morph::twist({0, 0, 0}, {0, 0, 0}, 1), "morph_twist: the axis start and end are the same point", "twist");
    refused(Morph::stretch({0, 0, 0}, {1, 0, 0}, -1), "morph_stretch: the new length must be positive", "stretch");
    Result<Morph> m = Morph::twist({0, 0, 0}, {0, 0, 1}, 1);
    if (!ok(m, "twist")) return;
    refused(m->with_options(-1.0), "morph_with_options: the tolerance must be 0", "with_options");
    refused(m->mesh({{0, 0, 0}}, {{0, 1, 2}}), "morph_mesh: a triangle index is past", "mesh");
    Morph closed = std::move(m.value());
    closed.close();
    refused(closed.kind(), "morph: closed", "closed");
}

int main(int argc, char** argv) {
    if (argc > 1) {
        Result<void> licensed = bs::license(argv[1]);
        if (!licensed) {
            std::fprintf(stderr, "license: %s\n", licensed.error().message.c_str());
            return 1;
        }
    }
    twist_closed_form();
    kinds();
    bent_rod();
    stretched_box();
    mesh_refined_unless_quick();
    refusals();
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("morph: ok\n");
    return 0;
}
