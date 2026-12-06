// Emboss, wrap, indent, hole stacks and multi-start threads -- Solid::emboss, emboss_tool,
// wrap_curve, scribe, indent, hole_stack, hole_stack_tool, ThreadOptions::starts and
// ThreadRecord's starts and taper -- at parity with the Python reference's tests in
// test_cadaclysm_blacksmith.py (test_text_embossed_on_a_cylinder_and_a_curve_wrapped_back,
// test_a_ball_indents_a_plate, test_an_advanced_hole_with_a_far_side_counterbore,
// test_a_two_start_thread_and_its_record). Needs the kernel library and a license; the exit code
// is the verdict.
//
//     cadaclysm_emboss_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <array>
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
using bs::Solid;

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

// The call must have been refused with a message containing `part`.
template <class T>
static void refused(const Result<T>& r, const std::string& part, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& got = r.error().message;
    check(got.find(part) != std::string::npos, what + ": refused with \"" + got + "\", wanted \"..." + part + "...\"");
}

static double volume_of(const Solid& s, double accuracy = 0.0) { return must(s.mass(accuracy), "mass").volume; }

static bool near_rel(double got, double want, double rel) { return std::abs(got - want) <= rel * std::abs(want); }

static std::uint32_t cylinder_face(const Solid& s) {
    std::uint32_t f = 0;
    while (must(s.face_kind(f), "face_kind") != "cylinder") ++f;
    return f;
}

// 1: text_embossed_on_a_cylinder_and_a_curve_wrapped_back
static Result<void> text_embossed_on_a_cylinder_and_a_curve_wrapped_back() {
    Solid can = must(Solid::cylinder(10, 30), "cylinder");
    const std::uint32_t f = cylinder_face(can);
    bs::Profile square = must(bs::Profile::rect(12, 8), "rect");
    bs::WrapOptions at;
    at.anchor = bs::Vec3{0, 10, 15};

    bs::Embossed raised = must(can.emboss(f, {square}, 1.5, at), "emboss");
    check(raised.report.kind == bs::WrapKind::exact && raised.report.stretch == std::array<double, 3>{1.0, 1.0, 1.0} &&
              raised.report.faces_added >= 5,
          "emboss report: faces_added " + std::to_string(raised.report.faces_added));
    const double gain = volume_of(raised.solid) - volume_of(can);
    check(near_rel(gain, 12 * 8 * (1.5 + 1.5 * 1.5 / 20), 2e-3), "emboss gain " + num(gain));
    bs::Embossed sunk = must(can.emboss(f, {square}, -1.5, at), "emboss -1.5");
    const double loss = volume_of(can) - volume_of(sunk.solid);
    check(near_rel(loss, 12 * 8 * (1.5 - 1.5 * 1.5 / 20), 2e-3), "emboss loss " + num(loss));

    bs::NurbsCurve line = must(bs::NurbsCurve::through({{-12, -6, 0}, {14, 9, 0}}, 1), "line");
    bs::WrappedCurve wrapped = must(can.wrap_curve(f, line, at), "wrap_curve");
    const double length = must(wrapped.curve.length(), "length").length;
    check(wrapped.report.kind == bs::WrapKind::exact && near_rel(length, std::hypot(26.0, 15.0), 1e-4), "wrap_curve length " + num(length));

    bs::NurbsCurve loop = must(bs::NurbsCurve::through({{-5, -3, 0}, {5, -3, 0}, {5, 3, 0}, {-5, 3, 0}, {-5, -3, 0}}, 1), "loop");
    bs::Wrapped scribed = must(can.scribe(f, {loop}, at), "scribe");
    check(scribed.solid.face_count() == can.face_count() + 1, "scribe: " + std::to_string(scribed.solid.face_count()) + " faces");

    bs::WrapOptions projected;
    projected.plane = std::array<double, 12>{30, 0, 15, 0, 1, 0, 0, 0, 1, 1, 0, 0};
    projected.direction = bs::Vec3{-1, 0, 0};
    bs::Wrapped tool = must(can.emboss_tool(f, {square}, 1.0, projected), "emboss_tool");
    check(tool.report.kind == bs::WrapKind::projected, "emboss_tool: the projected kind");

    bs::WrapOptions both = projected;
    both.anchor = bs::Vec3{0, 10, 15};
    refused(can.emboss(f, {square}, 1.0, both), "emboss: an anchor", "emboss with an anchor and a plane");
    refused(can.emboss(f, {square}, 0.0), "emboss: height 0 is not a length", "emboss of height 0");
    return {};
}

static double cap(double r, double h) { return PI * h * h * (3 * r - h) / 3; }

// 2: a_ball_indents_a_plate
static Result<void> a_ball_indents_a_plate() {
    Solid plate = must(must(Solid::cuboid(40, 40, 2), "cuboid").translate(0, 0, 1), "translate");
    Solid ball = must(must(Solid::sphere(5), "sphere").translate(0, 0, 4), "translate");
    bs::Indented out = must(plate.indent(ball, 0.5, 1.0, bs::Vec3{0, 0, -1}), "indent");
    check(out.report.bulges == 1 && out.report.dropped == 1 && std::abs(out.report.direction[2] + 1) < 1e-9,
          "indent report: bulges " + std::to_string(out.report.bulges) + ", dropped " + std::to_string(out.report.dropped));
    const double want = 3200 - (cap(5.5, 3.5) - cap(5.5, 1.5)) + (cap(6.5, 2.5) - cap(5.5, 1.5));
    check(near_rel(volume_of(out.solid), want, 2e-3), "indent volume " + num(volume_of(out.solid)) + ", not " + num(want));
    return {};
}

// 3: an_advanced_hole_with_a_far_side_counterbore
static Result<void> an_advanced_hole_with_a_far_side_counterbore() {
    Solid plate = must(must(Solid::cuboid(40, 40, 20), "cuboid").translate(0, 0, -10), "translate");
    bs::HoleStackOptions down;
    down.direction = bs::Vec3{0, 0, -1};
    const std::vector<bs::HoleElement> near_stack = {bs::HoleElement::bore(12, 5.0), bs::HoleElement::bore(6.6)};
    const std::vector<bs::HoleElement> far_stack = {bs::HoleElement::bore(10, 3.0)};
    bs::Stacked out = must(plate.hole_stack({{0, 0, 0}}, near_stack, far_stack, down), "hole_stack");
    check(out.report.holes == 1 && out.report.exits.size() == 1 && std::abs(out.report.exits[0] - 20) < 1e-9, "hole_stack report");
    const double removed = volume_of(plate) - volume_of(out.solid);
    check(near_rel(removed, PI * (36 * 5 + 3.3 * 3.3 * 12 + 25 * 3), 1e-6), "hole_stack removed " + num(removed));
    Solid tool = must(plate.hole_stack_tool({{0, 0, 0}}, near_stack, far_stack, down), "hole_stack_tool");
    check(volume_of(tool) > 0, "hole_stack_tool volume");

    const std::vector<bs::HoleElement> tapped = {must(bs::HoleElement::tapped("M8", 8.0), "tapped M8"), bs::HoleElement::bore(6)};
    const std::vector<bs::HoleElement> pipe = {must(bs::HoleElement::tapped("1/8-27 NPT", 6.0), "tapped NPT")};
    bs::Stacked t = must(plate.hole_stack({{0, 0, 0}}, tapped, pipe, down), "tapped hole_stack");
    check(volume_of(t.solid) < volume_of(plate), "tapped hole_stack removes material");
    refused(bs::HoleElement::tapped("M7x9"), "M7x9", "tapped of a size not in the table");
    refused(bs::HoleElement::tapped("M8", std::nullopt, 0.0, std::nullopt, false, 0), "hole_stack: starts 0", "tapped of starts 0");

    bs::HoleStackOptions blind = down;
    blind.extent = bs::HoleExtent::blind;
    blind.depth = 5.0;
    refused(plate.hole_stack({{0, 0, 0}}, {bs::HoleElement::bore(6)}, far_stack, blind), "hole_stack: a blind hole has no far side",
            "hole_stack of a far stack on a blind hole");
    return {};
}

// 4: a_two_start_thread_and_its_record
static Result<void> a_two_start_thread_and_its_record() {
    Solid rod = must(Solid::cylinder(5, 12), "cylinder");
    const std::uint32_t f = cylinder_face(rod);
    bs::ThreadOptions two;
    two.starts = 2;
    bs::Threaded out = must(rod.thread(f, std::string("M10"), two), "thread starts 2");
    const double removed = PI * 25 * 12 - volume_of(out.solid, 1e-4);
    check(near_rel(removed, 160.78, 0.02), "two-start removed " + num(removed));
    check(near_rel(out.report.turns, 4.0 + 1.0 / 3.0 * 2, 0.2), "two-start turns " + num(out.report.turns));

    bs::ThreadOptions three;
    three.starts = 3;
    std::optional<bs::ThreadRecord> rec = must(must(rod.cosmetic_thread(f, std::string("M10"), three), "cosmetic").thread_record(f), "record");
    check(rec && rec->starts == 3 && rec->taper == 0.0, "cosmetic starts 3 record");
    std::optional<bs::ThreadRecord> one = must(must(rod.cosmetic_thread(f, std::string("M10")), "cosmetic").thread_record(f), "record");
    check(one && one->starts == 1, "cosmetic starts 1 record");

    bs::ThreadOptions none;
    none.starts = 0;
    refused(rod.thread(f, std::string("M10"), none), "thread: starts 0", "thread of starts 0");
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
        {"text_embossed_on_a_cylinder_and_a_curve_wrapped_back", text_embossed_on_a_cylinder_and_a_curve_wrapped_back},
        {"a_ball_indents_a_plate", a_ball_indents_a_plate},
        {"an_advanced_hole_with_a_far_side_counterbore", an_advanced_hole_with_a_far_side_counterbore},
        {"a_two_start_thread_and_its_record", a_two_start_thread_and_its_record},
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
    std::printf("emboss: ok\n");
    return 0;
}
