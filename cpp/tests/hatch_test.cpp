// Hatches as values -- Profile::hatch, Hatch (segments, curves_3d, explode, transform,
// area_properties, profile, frame, info, pattern_pat, pat_names, count_3dm, read_3dm),
// Page::add_hatch_value and the sketch's region and boundary hatches -- at parity with the
// Python reference's hatch pins: a 100 x 60 plate with a radius-10 hole hatched ANSI31 and with
// a custom .pat pattern, moved and scaled, the Rhino hatches.3dm sample (read from the
// repository, which the SDK does not carry: skipped there), sketch hatches and a page's DXF.
// Needs the kernel library and a license; the exit code is the verdict.
//
//     cadaclysm_hatch_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iterator>
#include <sstream>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Hatch;
using bs::Profile;
using bs::Vec3;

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

// Within 1e-9 relative (absolute under 1).
static void near(double got, double want, const std::string& what) {
    double tol = 1e-9 * std::fmax(1.0, std::fabs(want));
    check(std::fabs(got - want) <= tol, what + ": got " + num(got) + ", want " + num(want));
}

template <class T>
static T must(Result<T> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
}

static void must_ok(const Result<void>& r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
}

// The call must have been refused with a message starting `prefix` (and holding `holds`).
template <class T>
static void refused(const Result<T>& r, const std::string& prefix, const std::string& what, const std::string& holds = "") {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& m = r.error().message;
    check(m.rfind(prefix, 0) == 0 && (holds.empty() || m.find(holds) != std::string::npos), what + ": refused with \"" + m + "\"");
}

static double total(const std::vector<std::pair<Vec3, Vec3>>& segments) {
    double s = 0;
    for (const auto& seg : segments) {
        double dx = seg.second[0] - seg.first[0], dy = seg.second[1] - seg.first[1], dz = seg.second[2] - seg.first[2];
        s += std::sqrt(dx * dx + dy * dy + dz * dz);
    }
    return s;
}

static Profile plate() {
    Profile outer = must(must(Profile::rect(100, 60), "rect").translate(50, 30), "translate");
    Profile hole = must(must(Profile::circle(10), "circle").translate(30, 30), "translate hole");
    return must(outer.with_hole(hole), "with_hole");
}

static const char* MINE = "*MINE, dash dot\n0, 0,0, 0,4, 6,-2,0,-2\n90, 1,0, 0,8\n";

static void plate_hatch() {
    Hatch hatch = must(plate().hatch("ANSI31"), "hatch");
    auto segments = must(hatch.segments(), "segments");
    check(segments.size() == 43, "segments: " + std::to_string(segments.size()) + ", want 43");
    near(total(segments), 1789.8485299343522, "total length");
    bs::AreaProperties ap = must(hatch.area_properties(), "area_properties");
    near(ap.area, 5685.84073464102, "area");
    near(ap.centroid[0], 51.10505826673956, "centroid x");
    near(ap.centroid[1], 30.0, "centroid y");
    near(ap.perimeter, 382.8318530717958, "perimeter");
    check(must(hatch.curves_3d(), "curves_3d").size() == 2, "curves_3d: want 2");
    check(must(hatch.explode(), "explode").size() == 45, "explode: want 45");
    std::string info = must(hatch.info(), "info");
    for (const char* want : {"\"pattern\":\"ANSI31\"", "\"loops\":2", "\"outer_loops\":1", "\"segments\":43", "\"solid\":false"}) {
        check(info.find(want) != std::string::npos, std::string("info holds ") + want + ": " + info);
    }
    near(must(must(hatch.profile(), "profile").area_properties(), "region area").area, 5685.84073464102, "region area");
    std::array<double, 12> frame = must(hatch.frame(), "frame").raw();
    const std::array<double, 12> xy = {0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1};
    check(frame == xy, "frame: the world XY");
}

static void custom_pattern() {
    std::vector<std::string> names = must(Hatch::pat_names(MINE), "pat_names");
    check(names == std::vector<std::string>{"MINE"}, "pat_names: want [MINE]");
    Hatch mine = must(plate().hatch("MINE", 0.5, 2.0, std::string(MINE)), "hatch MINE");
    auto segments = must(mine.segments(), "MINE segments");
    check(segments.size() == 89, "MINE segments: " + std::to_string(segments.size()) + ", want 89");
    near(total(segments), 783.5973511041998, "MINE total length");
    check(must(mine.pattern_pat(), "pattern_pat") == "*MINE, dash dot\n0, 0,0, 0,4, 6, -2, 0, -2\n90, 1,0, 0,8\n", "pattern_pat");
}

static void transforms() {
    Hatch hatch = must(plate().hatch("ANSI31"), "hatch");
    Hatch moved = must(hatch.transform(std::array<double, 16>{1, 0, 0, 10, 0, 1, 0, 20, 0, 0, 1, 5, 0, 0, 0, 1}), "moved");
    auto segments = must(moved.segments(), "moved segments");
    check(segments.size() == 43, "moved segments: want 43");
    near(total(segments), 1789.8485299343522, "moved total");
    const std::array<double, 12> want = {10, 20, 5, 1, 0, 0, 0, 1, 0, 0, 0, 1};
    check(must(moved.frame(), "moved frame").raw() == want, "moved frame");
    Hatch doubled = must(hatch.transform(std::array<double, 16>{2, 0, 0, 0, 0, 2, 0, 0, 0, 0, 2, 0, 0, 0, 0, 1}), "doubled");
    auto twice = must(doubled.segments(), "doubled segments");
    check(twice.size() == 43, "doubled segments: want 43");
    near(total(twice), 3579.6970598687044, "doubled total");
    near(must(doubled.area_properties(), "doubled area").area, 4 * 5685.84073464102, "doubled area");
}

static void refusals() {
    refused(plate().hatch("BRICK"), "hatch_new: ", "BRICK", "BRICK");
    refused(plate().hatch("ANSI31", 0.0, 0.0), "hatch_new: ", "scale 0");
}

static void rhino_sample() {
    std::ifstream in(CADACLYSM_HATCHES_3DM, std::ios::binary);
    if (!in) {
        std::ifstream manifest(CADACLYSM_REPO_MANIFEST);
        if (manifest) {
            check(false, std::string("cannot open ") + CADACLYSM_HATCHES_3DM);
        } else {
            std::printf("hatches.3dm: skipped, not a repository checkout\n");
        }
        return;
    }
    std::string data((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
    check(must(Hatch::count_3dm(data), "count_3dm") == 6, "count_3dm: want 6");
    bs::AreaProperties p = must(must(Hatch::read_3dm(data, 0), "read_3dm 0").area_properties(), "plate area");
    near(p.area, 5293.141652942297, "Rhino plate area");
    near(p.centroid[0], 50, "Rhino plate centroid x");
    near(p.centroid[1], 30, "Rhino plate centroid y");
    near(must(must(Hatch::read_3dm(data, 5), "read_3dm 5").area_properties(), "dashes area").area, 3000, "dashes area");
    refused(Hatch::read_3dm(data, 99), "hatch_read_3dm: ", "index 99");
}

static void sketch_hatches() {
    bs::Sketch s = must(bs::Sketch::create(), "sketch");
    std::uint32_t p[4];
    const double xy[4][2] = {{0, 0}, {100, 0}, {100, 60}, {0, 60}};
    for (int i = 0; i < 4; ++i) p[i] = must(s.add_point(xy[i][0], xy[i][1]), "point");
    for (int i = 0; i < 4; ++i) must(s.add_line(p[i], p[(i + 1) % 4]), "line");
    std::uint32_t circle = must(s.add_circle(must(s.add_point(30, 30), "centre"), 10), "circle");
    check(must(s.add_region_hatch({80, 30}, "ANSI31"), "add_region_hatch") == 0, "add_region_hatch: want 0");
    Hatch region = must(s.hatch(0), "sketch hatch 0");
    auto segments = must(region.segments(), "region segments");
    check(segments.size() == 43, "region segments: want 43");
    near(total(segments), 1789.8485299343522, "region total");
    check(must(s.add_boundary_hatch({circle}, "ANSI37", 0.0, 2.0), "add_boundary_hatch") == 1, "add_boundary_hatch: want 1");
    near(must(must(s.hatch(1), "sketch hatch 1").area_properties(), "boundary area").area, 314.1592653589793, "boundary area");
    check(must(s.hatch_count(), "hatch_count") == 2, "hatch_count: want 2");
    must_ok(s.remove_hatch(0), "remove_hatch");
    check(must(s.hatch_count(), "hatch_count after") == 1, "hatch_count after remove: want 1");
    refused(s.hatch(5), "sketch_hatch: ", "hatch 5");
}

static void page_dxf() {
    Hatch mine = must(plate().hatch("MINE", 0.5, 2.0, std::string(MINE)), "hatch MINE");
    bs::Page page = must(bs::Page::make(), "page");
    must_ok(page.add_hatch_value(mine), "add_hatch_value");
    std::string dxf = must(page.dxf(), "dxf");
    std::vector<std::string> lines;
    std::istringstream read(dxf);
    for (std::string line; std::getline(read, line);) {
        std::size_t a = line.find_first_not_of(" \t\r"), b = line.find_last_not_of(" \t\r");
        lines.push_back(a == std::string::npos ? std::string() : line.substr(a, b - a + 1));
    }
    long named = -1, custom = -1;
    for (std::size_t i = 0; i + 1 < lines.size(); i += 2) {
        if (named < 0 && lines[i] == "2" && lines[i + 1] == "MINE") {
            named = static_cast<long>(i);
        } else if (named >= 0 && lines[i] == "76" && lines[i + 1] == "2") {
            custom = static_cast<long>(i);
            break;
        }
    }
    check(named >= 0 && custom > named, "the HATCH names MINE and marks it custom");
}

int main(int argc, char** argv) {
    if (argc > 1) {
        Result<void> loaded = bs::license(argv[1]);
        if (!loaded) {
            std::fprintf(stderr, "license: %s\n", loaded.error().message.c_str());
            return 1;
        }
    }
    plate_hatch();
    custom_pattern();
    transforms();
    refusals();
    rhino_sample();
    sketch_hatches();
    page_dxf();
    if (failures) {
        std::fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    std::printf("hatch: ok\n");
    return 0;
}
