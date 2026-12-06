// Drawing views, dimensions and the hole table -- Page::add_model_view, add_derived_view,
// add_view_break, add_dimension, add_sketch_dimensions, add_hole_table and info -- at parity
// with the Python reference's tests test_drawing_views_sections_details_and_breaks and
// test_drawing_dimensions_and_the_hole_table: a 40 x 20 x 10 block with two 6 mm holes through
// it, every figure a closed form written out here. Needs the kernel library and a license;
// the exit code is the verdict.
//
//     cadaclysm_drawing_views_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Solid;

static int failures = 0;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

template <class T>
static T must(Result<T> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
}

static bool has(const std::string& text, const std::string& part) { return text.find(part) != std::string::npos; }

// The number after the first `"key":` at or past `from` in `text`; NaN if there is none.
static double number_after(const std::string& text, const std::string& key, std::size_t from = 0) {
    std::size_t at = text.find("\"" + key + "\":", from);
    if (at == std::string::npos) return std::nan("");
    return std::strtod(text.c_str() + at + key.size() + 3, nullptr);
}

// 40 x 20 x 10, cut by two 6 mm holes through z at x = -10 and 10.
static Solid drawing_block() {
    Solid block = must(Solid::cuboid(40, 20, 10), "cuboid");
    for (double x : {-10.0, 10.0}) {
        Solid hole = must(must(Solid::cylinder(3, 20), "cylinder").translate(x, 0, -10), "translate");
        block = must(block.cut(hole, 1e-3), "cut");
    }
    return block;
}

static Result<void> drawing_views() {
    std::vector<Solid> b;
    b.push_back(drawing_block());
    bs::Page page = must(bs::Page::make(bs::PageUnits::millimetres), "Page::make");

    int top = must(page.add_model_view(b, R"({"view":"top","at":[100,150],"tolerance":1e-4})"), "top view");
    check(top == 0, "the first view is number 0");
    int a = must(page.add_derived_view(top, "section", R"({"line":[[-30,0],[30,0]],"letter":"A"})"), "section");
    std::string info = must(page.info(), "info");
    // The section's entry: the hatch area 40 x 10 - 2 x 6 x 10 = 280 inside the cut.
    std::size_t entry = info.find("SECTION A-A");
    check(entry != std::string::npos, "the section is labelled SECTION A-A");
    double hatch = number_after(info, "hatch_area", entry);
    check(std::fabs(hatch - 280.0) <= 280.0 * 1e-6, "the section's hatch area is " + std::to_string(hatch) + ", not 280");

    int front = must(page.add_model_view(b, R"({"at":[300,100],"tolerance":1e-4})"), "front view");
    int above = must(page.add_derived_view(front, "projected", R"({"side":"above"})"), "projected view");
    must(page.add_derived_view(above, "detail", R"({"centre":[-10,0],"radius":4,"letter":"B"})"), "detail");
    check(a == 1 && front == 2 && above == 3, "the views are numbered in order");
    check(must(page.add_view_break(front, -10, 10), "view break") == 0, "the first break is number 0");
    info = must(page.info(), "info");
    check(has(info, "DETAIL B SCALE 2:1"), "the detail reads DETAIL B SCALE 2:1");
    // The front view's paper box, [x0, y0, x1, y1]: 40 less the 20 broken out, plus the 6 gap = 26.
    // Paper boxes in view order: top 0, section 1, front 2.
    std::size_t p = info.find("\"views\"");
    for (int i = 0; i <= front && p != std::string::npos; ++i) p = info.find("\"paper\":[", p + 1);
    check(p != std::string::npos, "the front view has a paper box");
    if (p != std::string::npos) {
        const char* c = info.c_str() + p + 9;
        char* end = nullptr;
        double x0 = std::strtod(c, &end);
        std::strtod(end + 1, &end);
        double x1 = std::strtod(end + 1, nullptr);
        check(std::fabs((x1 - x0) - 26.0) <= 1e-6, "the broken front view is " + std::to_string(x1 - x0) + " wide, not 26");
    }

    check(has(must(page.svg(), "svg"), "SECTION A-A"), "the SVG holds SECTION A-A");
    check(has(must(page.dxf(), "dxf"), "SECTION A-A"), "the DXF holds SECTION A-A");

    Result<std::int32_t> again = page.add_derived_view(top, "section", R"({"line":[[-30,0],[30,0]],"letter":"A"})");
    check(!again.ok() && has(again.error().message, "already used"), "the same section again is refused as already used");
    Result<std::int32_t> typo = page.add_derived_view(top, "projected", R"({"sid":"above"})");
    check(!typo.ok() && has(typo.error().message, "unknown option"), "a misspelt option is refused as unknown");
    return {};
}

static Result<void> drawing_dimensions_and_the_hole_table() {
    std::vector<Solid> b;
    b.push_back(drawing_block());
    bs::Page page = must(bs::Page::make(bs::PageUnits::millimetres), "Page::make");
    int front = must(page.add_model_view(b, R"({"at":[100,100],"tolerance":1e-4})"), "front view");
    int top = must(page.add_derived_view(front, "projected", R"({"side":"above"})"), "projected view");
    check(must(page.add_dimension(front, "horizontal", R"({"a":[-20,-10,-5],"b":{"point":[20,-10,-5]}})"), "horizontal") == 1,
          "a horizontal dimension is 1");
    check(must(page.add_dimension(front, "angular", R"({"vertex":[-20,-10,-5],"a":[20,-10,-5],"b":[-20,-10,5]})"), "angular") == 1,
          "an angular dimension is 1");
    std::string info = must(page.info(), "info");
    std::size_t forty = info.find("\"text\":\"40\"");
    std::size_t right = info.find("\"text\":\"90\xC2\xB0\"");
    check(forty != std::string::npos && right != std::string::npos && forty < right, "the dimension texts are 40 and 90 degrees");
    check(must(page.add_dimension(top, "auto"), "auto") == 7, "auto dimensions the top view with 7");
    check(must(page.add_hole_table(top), "hole table") == 2, "the hole table lists 2 holes");
    info = must(page.info(), "info");
    check(has(info, "\"A1\",\"10\",\"10\",\"\xC3\x98" "6 THRU\"") && has(info, "\"A2\",\"30\",\"10\",\"\xC3\x98" "6 THRU\""),
          "the table rows are A1 and A2, 6 THRU");
    Result<std::int32_t> none = page.add_dimension(front, "horizontal", R"({"a":[-20,-10,-5],"b":[-20,-10,5]})");
    check(!none.ok() && has(none.error().message, "measures nothing"), "a dimension of two points one above the other measures nothing");

    // A sketch's driving dimensions, on the top view.
    bs::Sketch s = must(bs::Sketch::create(), "Sketch::create");
    std::uint32_t p0 = must(s.add_point(-20, -10), "p0");
    std::uint32_t p1 = must(s.add_point(20, -10), "p1");
    std::uint32_t p2 = must(s.add_point(20, 10), "p2");
    std::uint32_t line = must(s.add_line(p0, p1), "line");
    must(s.length(line, 40), "length");
    must(s.vertical_distance(p1, p2, 20), "vertical_distance");
    must(s.distance(p0, p2, 44.72135955, false), "driven distance");
    bs::Page sk = must(bs::Page::make(bs::PageUnits::millimetres), "Page::make");
    int view = must(sk.add_model_view(b, R"({"view":"top","tolerance":1e-4})"), "top view");
    check(must(sk.add_sketch_dimensions(view, s), "sketch dimensions") == 2, "the sketch's driving dimensions are 2");
    check(must(sk.add_sketch_dimensions(view, s, R"({"driven":true})"), "driven sketch dimensions") == 3, "with the driven one, 3");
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
        {"drawing_views", drawing_views},
        {"drawing_dimensions_and_the_hole_table", drawing_dimensions_and_the_hole_table},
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
    std::printf("drawing_views: ok\n");
    return 0;
}
