// Equation-driven curves -- NurbsCurve::from_equation, Profile::equation and
// Sketch::add_equation_curve_at -- at parity with the Python reference's equation-curve tests
// in test_cadaclysm_blacksmith.py: a helix, a parabola, a circle in degrees, a framed curve, an
// ellipse profile, a sketch curve, and the refusals in the library's words. Needs the kernel
// library and a license; the exit code is the verdict.
//
//     cadaclysm_equation_curves_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <utility>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::NurbsCurve;
using bs::Profile;
using bs::Vec3;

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

static void near3(const Vec3& got, const Vec3& want, double tol, const std::string& what) {
    for (int i = 0; i < 3; ++i) {
        if (std::fabs(got[i] - want[i]) > tol) {
            check(false, what + ": got (" + num(got[0]) + ", " + num(got[1]) + ", " + num(got[2]) + "), want (" + num(want[0]) +
                             ", " + num(want[1]) + ", " + num(want[2]) + ")");
            return;
        }
    }
}

template <class T>
static T must(Result<T> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
}

// The call must have been refused with exactly `message` (or, `prefix_only`, a message starting it).
template <class T>
static void refused(const Result<T>& r, const std::string& message, bool prefix_only, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& got = r.error().message;
    bool ok = prefix_only ? got.compare(0, message.size(), message) == 0 : got == message;
    check(ok, what + ": refused with \"" + got + "\", wanted \"" + message + (prefix_only ? "...\"" : "\""));
}

static void curves() {
    NurbsCurve helix = must(NurbsCurve::from_equation("r * cos(2 * pi * t)", "r * sin(2 * pi * t)", "pitch * t", {0, 2},
                                                      R"({"r": 5, "pitch": 3})"),
                            "helix");
    check(helix.fit_error() && *helix.fit_error() <= 1e-4, "helix fit error <= 1e-4");
    check(helix.samples() && *helix.samples() > 100, "helix samples > 100");
    std::pair<double, double> d = must(helix.domain(), "helix domain");
    check(d.first == 0.0 && d.second == 2.0, "helix domain (0, 2): got (" + num(d.first) + ", " + num(d.second) + ")");
    near3(must(helix.point(0.25), "helix point"), {0, 5, 0.75}, 1e-4, "helix point(0.25)");
    const double want = 63.11768183667508;
    double length = must(helix.length(1e-9), "helix length").length;
    check(std::fabs(length - want) <= 1e-6 * want, "helix length: got " + num(length) + ", want " + num(want));
    NurbsCurve copy = helix;
    check(copy.samples() == helix.samples() && must(helix.clone(), "clone").samples() == helix.samples(), "copies keep samples");

    NurbsCurve parabola = must(NurbsCurve::from_equation("t", "t^2", "0", {-1, 2}), "parabola");
    check(parabola.fit_error() && *parabola.fit_error() < 1e-12, "parabola fit error < 1e-12");
    near3(must(parabola.point(1.5), "parabola point"), {1.5, 2.25, 0}, 1e-12, "parabola point(1.5)");

    NurbsCurve circle = must(NurbsCurve::from_equation("4 * cos(deg(t))", "4 * sin(deg(t))", "0", {0, 360}), "circle");
    near3(must(circle.point(90), "circle point"), {0, 4, 0}, 1e-4, "circle point(90)");
    near3(must(circle.point(0), "circle start"), must(circle.point(360), "circle end"), 1e-12, "circle seam");

    bs::Frame frame = must(bs::Frame::of({10, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0}), "frame");
    NurbsCurve framed = must(NurbsCurve::from_equation("t", "t^2", "0", {0, 2}, "", 1e-4, 3, std::nullopt, 0, frame), "framed");
    near3(must(framed.point(2), "framed point"), {10, 2, 4}, 1e-12, "framed point(2)");

    NurbsCurve fitted = must(NurbsCurve::fit({{0, 0, 0}, {1, 1, 0}, {2, 0, 0}}, 2), "fit");
    check(!fitted.samples(), "a fitted curve has no samples");
}

static void profile() {
    bs::FittedProfile ellipse = must(Profile::equation("2 * cos(deg(t))", "sin(deg(t))", {0, 360}), "ellipse");
    check(ellipse.error <= 1e-4, "ellipse fit error <= 1e-4: got " + num(ellipse.error));
    double area = must(ellipse.profile.area_properties(), "ellipse area").area;
    check(std::fabs(area - 2 * kPi) <= 1e-3, "ellipse area: got " + num(area) + ", want 2 pi");
}

static void sketch() {
    bs::Sketch s = must(bs::Sketch::create(), "Sketch::create");
    bs::SketchEquationCurveAt c = must(s.add_equation_curve_at("r * cos(pi * t)", "r * sin(pi * t)", {0, 1}, R"({"r": 5})"),
                                       "add_equation_curve_at");
    check(c.start != c.end && c.start != c.curve && c.end != c.curve, "three distinct ids");
    check(must(s.kind(c.curve), "kind") == "equation_curve", "the curve is an equation_curve");
    check(must(s.solve(), "solve").converged(), "solve converges");
    bs::Vec2 p = must(s.point(c.start), "start point");
    check(std::fabs(p[0] - 5) <= 1e-6 && std::fabs(p[1]) <= 1e-6, "start at (5, 0): got (" + num(p[0]) + ", " + num(p[1]) + ")");
}

static void refusals() {
    refused(NurbsCurve::from_equation("t", "sqrt(0.5 - t)"), "nurbs_curve_from_equation: y at t = 0.5: sqrt of a negative number",
            false, "sqrt of a negative number");
    refused(NurbsCurve::from_equation("30 deg", "t"), "nurbs_curve_from_equation: x at t = 0: expected a length, got an angle", false,
            "an angle");
    refused(Profile::equation("t", "sqrt(t - 1)", {0, 2}), "profile_equation: y at t = 0: ", true, "profile sqrt");
}

int main(int argc, char** argv) {
    if (argc > 1) {
        Result<void> loaded = bs::license(argv[1]);
        if (!loaded) {
            std::fprintf(stderr, "license: %s\n", loaded.error().message.c_str());
            return 1;
        }
    }
    curves();
    profile();
    sketch();
    refusals();
    if (failures) {
        std::fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    std::printf("equation_curves: ok\n");
    return 0;
}
