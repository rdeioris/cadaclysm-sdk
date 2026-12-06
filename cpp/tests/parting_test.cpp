// The parting-line tools -- Solid::face_area, NurbsSurface::third_derivatives and
// curvature_derivative, Solid::split_edge, isoclines, split_along_isocline and body_draft, with the
// FaceArea, SurfaceThirdDerivatives, CurvatureDerivative and Isocline records -- at parity with the
// Python reference's "parting-line tools" tests in test_cadaclysm_blacksmith.py, every figure a
// closed form written out here: a 40 x 30 x 20 box drafted 5 degrees about its bottom is the
// frustum 20/6 (A0 + 4 Am + A1). The kernel's own correctness is the kernel's tests' job. Needs the
// kernel library and a license; the exit code is the verdict.
//
//     cadaclysm_parting_test [cadaclysm.lic]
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

static std::string num(double v) {
    char buf[64];
    std::snprintf(buf, sizeof buf, "%.17g", v);
    return buf;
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

static bool near(double a, double b, double tol) { return std::fabs(a - b) <= tol; }
static double dot(const Vec3& a, const Vec3& b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
static double norm(const Vec3& a) { return std::sqrt(dot(a, a)); }

// The indices of the edges of `s` whose every segment point lies at height `z`.
static std::vector<std::uint32_t> edges_at_z(const Solid& s, double z) {
    std::vector<bs::Edge> edges = must(s.edge_rows(), "edges");
    std::vector<std::uint32_t> out;
    for (const bs::Edge& e : edges) {
        bool all = !e.segments.empty();
        for (const std::array<Vec3, 2>& seg : e.segments) {
            if (!near(seg[0][2], z, 1e-9) || !near(seg[1][2], z, 1e-9)) all = false;
        }
        if (all) out.push_back(e.index);
    }
    return out;
}

// 1: face_area_reads_each_face_exactly
static Result<void> face_area_reads_each_face_exactly() {
    Solid block = must(Solid::cuboid(40, 30, 20), "cuboid");
    std::vector<double> areas;
    for (std::uint32_t f = 0; f < block.face_count(); ++f) {
        bs::FaceArea a = must(block.face_area(f), "face_area");
        check(a.accuracy_met && !a.from_mesh, "box face " + std::to_string(f) + " is exact and meets its accuracy");
        areas.push_back(a.area);
    }
    std::sort(areas.begin(), areas.end());
    const double want[] = {600, 600, 800, 800, 1200, 1200};
    check(areas.size() == 6, "six box faces, not " + std::to_string(areas.size()));
    for (std::size_t i = 0; i < areas.size() && i < 6; ++i) check(near(areas[i], want[i], 1e-9), "box area " + num(areas[i]) + ", not " + num(want[i]));
    Solid can = must(Solid::cylinder(5, 8), "cylinder");
    std::vector<double> can_areas;
    double sum = 0.0;
    for (std::uint32_t f = 0; f < can.face_count(); ++f) {
        double a = must(can.face_area(f, 1e-12), "face_area of the cylinder").area;
        can_areas.push_back(a);
        sum += a;
    }
    std::sort(can_areas.begin(), can_areas.end());
    const double want_can[] = {25 * PI, 25 * PI, 80 * PI};
    check(can_areas.size() == 3, "three cylinder faces, not " + std::to_string(can_areas.size()));
    for (std::size_t i = 0; i < can_areas.size() && i < 3; ++i) {
        check(near(can_areas[i], want_can[i], 1e-10 * want_can[i]), "cylinder area " + num(can_areas[i]) + ", not " + num(want_can[i]));
    }
    double whole = must(can.mass(), "mass").area;
    check(near(sum, whole, 1e-9 * whole), "the cylinder's face areas add up to its area: " + num(sum) + " vs " + num(whole));
    refused(block.face_area(6), "face_area: face 6 of 6", "face_area of face 6");
    refused(block.face_area(0, std::nan("")), "face_area: ", "face_area at a NaN accuracy");
    return {};
}

// 2: a_torus_surface_reads_its_curvature_rates
static Result<void> a_torus_surface_reads_its_curvature_rates() {
    Solid ring = must(Solid::torus(10, 3), "torus");
    NurbsSurface s = must(ring.face_surface(0), "face_surface");
    std::pair<std::pair<double, double>, std::pair<double, double>> dom = must(s.domain(), "domain");
    double u0 = dom.first.first, u1 = dom.first.second, v0 = dom.second.first, v1 = dom.second.second;
    double u = u0 + 0.37 * (u1 - u0);
    double v = v0 + 0.21 * (v1 - v0);
    bs::SurfaceThirdDerivatives d3 = must(s.third_derivatives(u, v), "third_derivatives");
    bs::SurfaceDerivatives d2 = must(s.second_derivatives(u, v), "second_derivatives");
    const Vec3 a3[] = {d3.point, d3.du, d3.dv, d3.duu, d3.duv, d3.dvv};
    const Vec3 a2[] = {d2.point, d2.du, d2.dv, d2.duu, d2.duv, d2.dvv};
    for (std::size_t i = 0; i < 6; ++i) {
        for (std::size_t k = 0; k < 3; ++k) {
            check(near(a3[i][k], a2[i][k], 1e-9), "third_derivatives row " + std::to_string(i) + " is second_derivatives'");
        }
    }
    double most = 0.0;
    // Along dS/du and along dS/dv: one runs round the tube, where the curvature changes.
    for (int k = 0; k < 2; ++k) {
        Vec3 along = k == 0 ? d3.du : d3.dv;
        double du = k == 0 ? 1e-5 * (u1 - u0) : 0.0;
        double dv = k == 0 ? 0.0 : 1e-5 * (v1 - v0);
        double h = du + dv;
        double n = norm(along);
        std::string which = k == 0 ? "along u" : "along v";
        bs::CurvatureDerivative c = must(s.curvature_derivative(u, v, along), "curvature_derivative " + which);
        check(!c.umbilic, which + ": not umbilic");
        for (std::size_t i = 0; i < 3; ++i) check(near(c.direction[i], along[i] / n, 1e-12), which + ": direction is the unit tangent asked");
        bs::SurfaceCurvature lo = must(s.curvature(u - du, v - dv), "curvature -h");
        bs::SurfaceCurvature hi = must(s.curvature(u + du, v + dv), "curvature +h");
        double fd_g = (hi.gaussian - lo.gaussian) / (2 * h * n);
        double fd_m = (hi.mean - lo.mean) / (2 * h * n);
        check(near(c.d_gaussian, fd_g, 1e-5 * (1e-3 + std::fabs(fd_g))), which + ": d_gaussian " + num(c.d_gaussian) + " vs " + num(fd_g));
        check(near(c.d_mean, fd_m, 1e-5 * (1e-3 + std::fabs(fd_m))), which + ": d_mean " + num(c.d_mean) + " vs " + num(fd_m));
        double gg = dot(c.grad_gaussian, c.direction);
        double gm = dot(c.grad_mean, c.direction);
        check(near(gg, c.d_gaussian, 1e-9 * (1.0 + std::fabs(c.d_gaussian))), which + ": grad_gaussian . direction " + num(gg));
        check(near(gm, c.d_mean, 1e-9 * (1.0 + std::fabs(c.d_mean))), which + ": grad_mean . direction " + num(gm));
        most = std::max(most, std::fabs(c.d_gaussian));
    }
    check(most > 1e-4, "the Gaussian curvature changes along one of the two: " + num(most));
    Vec3 normal = must(s.normal_at(u, v), "normal_at");
    refused(s.curvature_derivative(u, v, normal), "nurbs_surface_curvature_derivative: ", "a direction along the normal");
    refused(s.third_derivatives(u1 + 1, v), "nurbs_surface_third_derivatives: ", "third_derivatives off the domain");
    return {};
}

// 3: a_sphere_is_umbilic_everywhere
static Result<void> a_sphere_is_umbilic_everywhere() {
    Solid ball = must(Solid::sphere(4), "sphere");
    NurbsSurface s = must(ball.face_surface(0), "face_surface");
    std::pair<std::pair<double, double>, std::pair<double, double>> dom = must(s.domain(), "domain");
    double u = (dom.first.first + dom.first.second) / 2;
    double v = dom.second.first + 0.3 * (dom.second.second - dom.second.first);
    bs::CurvatureDerivative c = must(s.curvature_derivative(u, v, {1, 1, 1}), "curvature_derivative");
    check(c.umbilic, "the sphere is umbilic");
    check(near(std::fabs(c.k1), 0.25, 1e-9) && near(c.k1, c.k2, 1e-9), "k1 = k2 = 1/4: " + num(c.k1) + " " + num(c.k2));
    double worst = std::max(std::max(std::fabs(c.d_k1), std::fabs(c.d_k2)), std::max(std::fabs(c.d_gaussian), std::fabs(c.d_mean)));
    check(worst < 1e-9, "the sphere's curvature does not change: " + num(worst));
    return {};
}

// 4: split_edge_cuts_a_box_edge_into_three
static Result<void> split_edge_cuts_a_box_edge_into_three() {
    Solid block = must(Solid::cuboid(40, 30, 20), "cuboid");
    std::vector<bs::Edge> edges = must(block.edge_rows(), "edges");
    std::optional<bs::Edge> long_edge;
    for (const bs::Edge& e : edges) {
        if (near(must(block.edge_length(e.index), "edge_length").length, 40, 1e-9)) {
            long_edge = e;
            break;
        }
    }
    check(long_edge.has_value(), "the box has an edge 40 long");
    if (!long_edge) return {};
    Solid out = must(block.split_edge(*long_edge, {0.75, 0.25}), "split_edge");
    std::vector<bs::Edge> out_edges = must(out.edge_rows(), "edges");
    check(out_edges.size() == 14 && out.face_count() == 6, "14 edges and 6 faces, not " + std::to_string(out_edges.size()) + " and " + std::to_string(out.face_count()));
    double vol = must(out.mass(), "mass").volume;
    check(near(vol, 24000, 1e-12 * 24000), "the split box's volume " + num(vol));
    int tens = 0;
    for (std::uint32_t e = 0; e < out_edges.size(); ++e) {
        if (near(must(out.edge_length(e), "edge_length").length, 10, 1e-9)) ++tens;
    }
    check(tens == 2, "exactly two edges 10 long, not " + std::to_string(tens));
    Solid half = must(block.split_edge(long_edge->index, {0.5}), "split_edge at a half");
    check(must(half.edge_rows(), "edges").size() == 13, "one fraction gives 13 edges");
    refused(block.split_edge(12, {0.5}), "split_edge: edge 12 of 12", "split_edge of edge 12");
    refused(block.split_edge(0, {}), "split_edge: no fractions", "split_edge with no fractions");
    refused(block.split_edge(0, {0.5, 0.5}), "split_edge: the fraction 0.5 is given twice", "split_edge at 0.5 twice");
    return {};
}

// 5: isoclines_of_a_ball_and_the_split_along_them
static Result<void> isoclines_of_a_ball_and_the_split_along_them() {
    Solid ball = must(Solid::sphere(10), "sphere");
    double a = 30.0 * PI / 180.0;
    std::vector<bs::Isocline> curves = must(ball.isoclines({0, 0, 1}, a), "isoclines");
    check(!curves.empty(), "the ball has an isocline at 30 degrees");
    for (const bs::Isocline& c : curves) {
        check(c.exact && c.error == 0.0, "the isocline is exact");
        check(c.face < ball.face_count(), "the isocline's face " + std::to_string(c.face) + " is the ball's");
        std::pair<double, double> d = must(c.curve.domain(), "curve domain");
        for (int k = 0; k <= 8; ++k) {
            Vec3 p = must(c.curve.point(d.first + (d.second - d.first) * k / 8.0), "curve point");
            check(near(norm(p), 10, 1e-9) && near(p[2], 5, 1e-9), "isocline point on the ball at z = 5: " + num(norm(p)) + " " + num(p[2]));
        }
    }
    Solid split = must(ball.split_along_isocline({0, 0, 1}, a), "split_along_isocline");
    check(split.face_count() > ball.face_count(), "the split ball has more faces");
    double v0 = must(ball.mass(), "mass").volume;
    double v1 = must(split.mass(), "mass").volume;
    check(near(v1, v0, 1e-8 * v0), "the split ball's volume " + num(v1) + " vs " + num(v0));
    refused(ball.isoclines({0, 0, 0}, 0.1), "isoclines: ", "isoclines along no direction");
    refused(ball.isoclines({0, 0, 1}, PI / 2), "isoclines: ", "isoclines at 90 degrees");
    refused(ball.split_along_isocline({0, 0, 1}, std::nan("")), "split_along_isocline: ", "split_along_isocline at a NaN angle");
    return {};
}

// 6: body_draft_of_a_box_is_the_frustum
static Result<void> body_draft_of_a_box_is_the_frustum() {
    Solid block = must(Solid::cuboid(40, 30, 20), "cuboid");
    std::vector<std::uint32_t> bottom = edges_at_z(block, -10);
    check(bottom.size() == 4, "four bottom edges, not " + std::to_string(bottom.size()));
    double a = 5.0 * PI / 180.0;
    Solid out = must(block.body_draft(bottom, {0, 0, 1}, a, a), "body_draft");
    double t = 20 * std::tan(a);
    double want = 20.0 / 6.0 * (40 * 30 + 4 * (40 - t) * (30 - t) + (40 - 2 * t) * (30 - 2 * t));
    double got = must(out.mass(), "mass").volume;
    check(out.face_count() == 6, "the drafted box has 6 faces, not " + std::to_string(out.face_count()));
    check(near(got, want, 1e-8 * want), "the drafted box's volume " + num(got) + ", not " + num(want));
    refused(block.body_draft({}, {0, 0, 1}, a, a), "body_draft: no parting edges", "body_draft with no edges");
    std::vector<std::uint32_t> top = edges_at_z(block, 10);
    check(!top.empty(), "the box has top edges");
    if (!bottom.empty() && !top.empty()) {
        refused(block.body_draft({bottom[0], top[0]}, {0, 0, 1}, a, a), "body_draft: the parting edges do not lie in one plane",
                "body_draft about a bottom and a top edge");
    }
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
        {"face_area_reads_each_face_exactly", face_area_reads_each_face_exactly},
        {"a_torus_surface_reads_its_curvature_rates", a_torus_surface_reads_its_curvature_rates},
        {"a_sphere_is_umbilic_everywhere", a_sphere_is_umbilic_everywhere},
        {"split_edge_cuts_a_box_edge_into_three", split_edge_cuts_a_box_edge_into_three},
        {"isoclines_of_a_ball_and_the_split_along_them", isoclines_of_a_ball_and_the_split_along_them},
        {"body_draft_of_a_box_is_the_frustum", body_draft_of_a_box_is_the_frustum},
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
    std::printf("parting: ok\n");
    return 0;
}
