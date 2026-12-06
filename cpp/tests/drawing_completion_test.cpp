// Drawing sheets -- Page::set_paper, set_layer, add_annotation, add_table, add_parts_list, pdf
// and pages_pdf -- at parity with the Python reference's test
// test_drawing_sheets_paper_annotations_parts_list_and_pdf: a 40 x 20 x 10 block with two 6 mm
// holes on an A4 sheet with a title block, a note, a GD&T frame, a revision table and a parts
// list, every figure a closed form written out here. Needs the kernel library and a license;
// the exit code is the verdict.
//
//     cadaclysm_drawing_completion_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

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

static void must_void(Result<void> r, const std::string& what) {
    if (!r) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
}

static bool has(const std::string& text, const std::string& part) { return text.find(part) != std::string::npos; }

static std::string text_of(const std::vector<std::uint8_t>& bytes) { return std::string(bytes.begin(), bytes.end()); }

// 40 x 20 x 10, cut by two 6 mm holes through z at x = -10 and 10.
static Solid drawing_block() {
    Solid block = must(Solid::cuboid(40, 20, 10), "cuboid");
    for (double x : {-10.0, 10.0}) {
        Solid hole = must(must(Solid::cylinder(3, 20), "cylinder").translate(x, 0, -10), "translate");
        block = must(block.cut(hole, 1e-3), "cut");
    }
    return block;
}

static Result<void> drawing_completion() {
    Solid block = must(drawing_block().with_property("name", "Bracket"), "name");
    block = must(block.with_property("part_number", "BR-7"), "part_number");
    std::vector<Solid> b;
    b.push_back(std::move(block));  // Solid is move-only: b[0] is the block from here on
    bs::Page page = must(bs::Page::make(bs::PageUnits::millimetres), "Page::make");
    must_void(page.set_paper(R"({"size":"iso-a4","title_block":{"fields":{"revision":"B"}}})"), "set_paper");
    must_void(page.set_layer("visible", R"({"colour":[0,0,1],"weight":0.35})"), "set_layer");
    int v = must(page.add_model_view(b, R"({"view":"top","at":[120,140],"scale":2,"tolerance":1e-4,"centre_marks":true})"), "top view");
    check(v == 0, "the first view is number 0");
    check(must(page.add_annotation(v, "note", R"({"text":"2 HOLES THRU","leader":{"point":[10,3,5]}})"), "note") == 1, "a note is 1");
    check(must(page.add_annotation(v, "gdt",
                                   R"({"characteristic":"position","tolerance":0.1,"diameter":true,"datums":["A"],"leader":{"point":[-10,3,5]}})"),
                "gdt") == 1,
          "a GD&T frame is 1");
    check(must(page.add_table("revision", R"({"rows":[{"rev":"B","description":"Holes moved","date":"2026-11-30","by":"RD"}]})"),
               "revision table") == 1,
          "the revision table has 1 row");
    std::string info = must(page.info(), "info");
    check(has(info, "\"title\":\"Bracket\""), "the title block's title is Bracket: " + info);
    check(has(info, "\"number\":\"BR-7\""), "the title block's number is BR-7");
    check(has(info, "\"revision\":\"B\""), "the title block's revision is B");
    check(has(info, "\"scale\":\"2:1\""), "the title block's scale is 2:1");
    // The annotation kinds in order: two centre marks, the note, the GD&T frame.
    // Each entry is {kind, view, text}: no array inside, so the list ends at the first ']'.
    std::vector<std::string> kinds;
    std::size_t at = info.find("\"annotations\":[");
    std::size_t close = at == std::string::npos ? at : info.find(']', at);
    for (std::size_t k = info.find("\"kind\":\"", at); at != std::string::npos && k < close; k = info.find("\"kind\":\"", k + 1)) {
        std::size_t q = info.find('"', k + 8);
        kinds.push_back(info.substr(k + 8, q - (k + 8)));
    }
    check(kinds == std::vector<std::string>{"centre_mark", "centre_mark", "note", "gdt"}, "the annotation kinds are centre_mark x2, note, gdt");

    bs::Assembly asm_top = must(bs::Assembly::create("top"), "Assembly::create");
    bs::Frame identity = must(bs::Frame::xy(), "Frame::xy");
    must(asm_top.place_solid(b[0], identity), "place_solid");
    check(must(page.add_parts_list(asm_top, R"({"balloons":0,"columns":["part_number","name"]})"), "parts list") == 1,
          "the parts list has 1 row");
    info = must(page.info(), "info");
    std::size_t balloons = info.find("\"balloons\":[");
    check(balloons != std::string::npos && info.find("\"item\":\"1\"", balloons) != std::string::npos, "the first balloon is item 1");
    check(has(info, "[\"1\",\"1\",\"BR-7\",\"Bracket\"]"), "the parts list row is 1, 1, BR-7, Bracket");
    std::string svg = must(page.svg(), "svg");
    check(has(svg, "viewBox=\"0 0 297 210\""), "the SVG is A4 landscape");
    check(has(svg, "2 HOLES THRU"), "the SVG holds the note");

    std::string one = text_of(must(page.pdf(), "pdf"));
    check(one.rfind("%PDF-1.7", 0) == 0, "the PDF starts %PDF-1.7");
    check(has(one, "/MediaBox [0 0 841.8898 595.2756]"), "the PDF page is A4 landscape in points");
    bs::Page second = must(bs::Page::make(bs::PageUnits::millimetres), "Page::make");
    must_void(second.set_paper(R"({"size":"ansi-b"})"), "set_paper ansi-b");
    std::string two = text_of(must(bs::pages_pdf({&page, &second}), "pages_pdf"));
    check(has(two, "/Count 2"), "the two-page PDF counts 2 pages");
    check(has(two, "/MediaBox [0 0 1224 792]"), "the second page is ANSI B in points");

    Result<void> a9 = page.set_paper(R"({"size":"A9"})");
    check(!a9 && a9.error().message.rfind("page_set_paper: size", 0) == 0, "A9 paper is refused as page_set_paper: size");
    Result<std::int32_t> stray = page.add_annotation(5, "note", R"({"text":"x"})");
    check(!stray.ok() && has(stray.error().message, "no view 5"), "an annotation on view 5 is refused as no view 5");
    Result<std::vector<std::uint8_t>> none = bs::pages_pdf({});
    check(!none.ok() && has(none.error().message, "no pages"), "no pages is refused as no pages");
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
    int before = failures;
    Result<void> outcome = drawing_completion();
    if (!outcome) {
        std::fprintf(stderr, "FAIL: drawing_completion: %s\n", outcome.error().message.c_str());
        ++failures;
    }
    std::printf("%s drawing_completion\n", failures == before ? "ok  " : "FAIL");
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("drawing_completion: ok\n");
    return 0;
}
