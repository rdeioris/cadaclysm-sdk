// Frames and weldments -- section_names, section, Profile::section, Profile::section_custom,
// Weldment (add, trim, member, info, members, solids, end_cap, gusset, weld), cut_list,
// Solid::coincidence_transform and Solid::weld_bead -- at parity with the Python reference's
// tests test_the_section_table_draws_its_sections, test_a_table_top_frame_matches_a_hand_calculation
// and test_a_frames_joints_caps_gussets_and_welds in test_cadaclysm_blacksmith.py, every figure a
// closed form written out here: an 800 x 500 table top of SHS 40x40x3 mitred at its corners, an
// RHS 40x20x2 stretcher across its middle. hollow(h, b, t) is EN 10219's area of a hollow section,
// 2t(h + b - 2t) - (4 - pi)((2t)^2 - t^2). The kernel's own correctness is the kernel's tests'
// job. Needs the kernel library and a license; the exit code is the verdict.
//
//     cadaclysm_weldment_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <algorithm>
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
using bs::Frame;
using bs::Profile;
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

static bool near(double got, double want, double rel) { return std::fabs(got - want) <= rel * std::fabs(want); }
static bool close_to(double got, double want, double abs) { return std::fabs(got - want) <= abs; }

template <class T>
static T must(Result<T> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
}

static void must_do(Result<void> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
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

static double hollow(double h, double b, double t) { return 2 * t * (h + b - 2 * t) - (4 - PI) * ((2 * t) * (2 * t) - t * t); }

static double volume(const Solid& s) { return must(s.mass(), "mass").volume; }

static std::string rest_text(const std::optional<std::uint32_t>& r) { return r ? std::to_string(*r) : std::string("none"); }

// The table top: four SHS 40x40x3 rails mitred round an 800 x 500 rectangle, then an RHS 40x20x2
// stretcher across the middle, its ends inside the long rails' lines (T joints).
static bs::Weldment top_frame() {
    const Vec3 c[4] = {{0, 0, 0}, {800, 0, 0}, {800, 500, 0}, {0, 500, 0}};
    bs::Weldment w = must(bs::Weldment::make(), "Weldment::make");
    std::vector<bs::WeldLine> rails;
    for (int i = 0; i < 4; ++i) rails.push_back(bs::WeldLine(c[i], c[(i + 1) % 4]));
    std::uint32_t first = must(w.add(must(Profile::section("SHS 40x40x3"), "section SHS"), rails), "add the rails");
    check(first == 0, "the rails start at member " + std::to_string(first) + ", not 0");
    std::vector<bs::WeldLine> stretcher = {bs::WeldLine({400, 0, 0}, {400, 500, 0})};
    std::uint32_t s = must(w.add(must(Profile::section("rhs 40 x 20 x 2"), "section RHS"), stretcher), "add the stretcher");
    check(s == 4, "the stretcher is member " + std::to_string(s) + ", not 4");
    return w;
}

// 1: the_section_table_draws_its_sections
static void the_section_table_draws_its_sections() {
    std::vector<std::string> names = must(bs::section_names(), "section_names");
    check(names.size() > 40, "the table has " + std::to_string(names.size()) + " sections, not more than 40");
    check(std::find(names.begin(), names.end(), "SHS 40x40x3") != names.end(), "the table holds SHS 40x40x3");
    check(std::find(names.begin(), names.end(), "IPE 100") != names.end(), "the table holds IPE 100");
    bs::SectionSize s = must(bs::section("shs40x40x3"), "section");
    check(s.kind == bs::SectionKind::square_tube, "shs40x40x3 is a square tube");
    check(s.h == 40 && s.b == 40 && s.t == 3 && s.r1 == 6,
          "shs40x40x3 is " + num(s.h) + " x " + num(s.b) + " x " + num(s.t) + " r1 " + num(s.r1) + ", not 40 x 40 x 3 r1 6");
    double area = must(must(Profile::section("SHS 40x40x3"), "Profile::section").area_properties(), "area_properties").area;
    check(near(area, hollow(40, 40, 3), 1e-9), "SHS 40x40x3's area " + num(area) + ", not " + num(hollow(40, 40, 3)));
    double ipe = must(must(Profile::section("IPE 100"), "IPE 100").area_properties(), "area_properties").area;
    check(close_to(ipe, 1032.3, 0.5), "IPE 100's area " + num(ipe) + ", not 1032.3");
    double custom = must(must(Profile::section_custom(bs::SectionKind::square_tube, 40, 40, 3, 0, 6, 3), "section_custom")
                             .area_properties(),
                         "area_properties")
                        .area;
    check(near(custom, area, 1e-9), "the custom tube's area " + num(custom) + ", not " + num(area));
    refused(bs::section("SHS 1x1x1"), "section_dimensions: ", "section SHS 1x1x1");
    refused(Profile::section("nothing"), "section_profile: ", "Profile::section nothing");
    refused(Profile::section_custom(bs::SectionKind::square_tube, 1, 1, 0.6), "section_custom: ", "a wall too thick");
}

// 2: a_table_top_frame_matches_a_hand_calculation
static void a_table_top_frame_matches_a_hand_calculation() {
    bs::Weldment w = top_frame();
    std::vector<bs::Member> m = must(w.members(), "members");
    check(w.member_count() == 5 && m.size() == 5, "5 members, not " + std::to_string(m.size()));
    // Mitred corners: each rail runs long point to long point, the span plus 2 x 20.
    const double spans[4] = {800, 500, 800, 500};
    for (std::uint32_t i = 0; i < 4; ++i) {
        std::string at = "rail " + std::to_string(i);
        check(close_to(m[i].length, spans[i] + 40, 1e-9), at + " length " + num(m[i].length) + ", not " + num(spans[i] + 40));
        check(close_to(m[i].angles[0], PI / 4, 1e-12) && close_to(m[i].angles[1], PI / 4, 1e-12),
              at + " angles " + num(m[i].angles[0]) + ", " + num(m[i].angles[1]) + ", not pi/4");
        check(!m[i].rests_on[0] && !m[i].rests_on[1] && m[i].group == 0,
              at + " rests on " + rest_text(m[i].rests_on[0]) + ", " + rest_text(m[i].rests_on[1]) + " group " + std::to_string(m[i].group));
        // A mitred prism's volume is its section times its centre line.
        double v = volume(must(w.member(i), "member"));
        check(near(v, hollow(40, 40, 3) * spans[i], 1e-7), at + " volume " + num(v) + ", not " + num(hollow(40, 40, 3) * spans[i]));
    }
    // The stretcher stops on the long rails' inner faces, 20 in from each line.
    const bs::Member& s = m[4];
    check(close_to(s.length, 460, 1e-9), "the stretcher's length " + num(s.length) + ", not 460");
    check(s.angles[0] == 0.0 && s.angles[1] == 0.0, "the stretcher's ends are square");
    check(s.rests_on[0] == std::optional<std::uint32_t>(0) && s.rests_on[1] == std::optional<std::uint32_t>(2) && s.group == 1,
          "the stretcher rests on " + rest_text(s.rests_on[0]) + ", " + rest_text(s.rests_on[1]) + " group " + std::to_string(s.group) +
              ", not 0, 2 group 1");
    check(s.start == Vec3{400, 0, 0} && s.end == Vec3{400, 500, 0}, "the stretcher's line");
    const std::array<double, 12>& fr = s.frame.raw();
    check(close_to(fr[9], 0, 1e-12) && close_to(fr[10], 1, 1e-12) && close_to(fr[11], 0, 1e-12), "the stretcher's z runs along it");
    check(close_to(fr[6], 0, 1e-12) && close_to(fr[7], 0, 1e-12) && close_to(fr[8], 1, 1e-12), "the stretcher's y is up");
    double sv = volume(must(w.member(4), "member 4"));
    check(near(sv, hollow(40, 20, 2) * 460, 1e-7), "the stretcher's volume " + num(sv) + ", not " + num(hollow(40, 20, 2) * 460));

    // The cut list: two long rails, two short ones, the stretcher.
    std::vector<Solid> solids = must(w.solids(), "solids");
    bs::Solids refs(solids.begin(), solids.end());
    std::vector<std::string> tags = {"rail", "rail", "rail", "rail", "stretcher"};
    bs::CutList cl = must(bs::cut_list(refs, tags), "cut_list");
    check(cl.groups.size() == 3, "3 cut groups, not " + std::to_string(cl.groups.size()));
    bool seen[3] = {false, false, false};
    for (const bs::CutGroup& g : cl.groups) {
        if (g.bodies == std::vector<std::uint32_t>{0, 2}) {
            seen[0] = true;
            check(close_to(g.length, 840, 1e-6), "the long rails' length " + num(g.length) + ", not 840");
            check(close_to(g.angles[0], PI / 4, 1e-9) && close_to(g.angles[1], PI / 4, 1e-9), "the long rails are mitred");
        } else if (g.bodies == std::vector<std::uint32_t>{1, 3}) {
            seen[1] = true;
            check(close_to(g.length, 540, 1e-6), "the short rails' length " + num(g.length) + ", not 540");
            check(g.tag == "rail", "the short rails' tag \"" + g.tag + "\", not rail");
        } else if (g.bodies == std::vector<std::uint32_t>{4}) {
            seen[2] = true;
            check(close_to(g.length, 460, 1e-6), "the stretcher's cut length " + num(g.length) + ", not 460");
            check(close_to(g.angles[0], 0, 1e-9) && close_to(g.angles[1], 0, 1e-9), "the stretcher is cut square");
            check(g.tag == "stretcher", "the stretcher's tag \"" + g.tag + "\", not stretcher");
        } else {
            check(false, "an unexpected cut group of " + std::to_string(g.bodies.size()) + " bodies");
        }
    }
    check(seen[0] && seen[1] && seen[2], "the groups are {0, 2}, {1, 3} and {4}");
    std::vector<std::string> lines;
    std::size_t at = 0;
    while (at < cl.csv.size()) {
        std::size_t end = cl.csv.find('\n', at);
        if (end == std::string::npos) end = cl.csv.size();
        lines.push_back(cl.csv.substr(at, end - at));
        at = end + 1;
    }
    check(lines.size() == 4, "the CSV has " + std::to_string(lines.size()) + " lines, not 4");
    check(!lines.empty() && lines[0] == "item,quantity,tag,length,angle1,angle2,volume,bodies", "the CSV's header");
    refused(bs::cut_list(refs, std::vector<std::string>{"a"}), "cut_list: ", "one tag for five solids");

    // Body matching: the far long rail is the near one turned half round.
    std::optional<Frame> f = must(solids[0].coincidence_transform(solids[2]), "coincidence_transform 0 2");
    check(f.has_value(), "rail 0 moves onto rail 2");
    if (f) {
        const std::array<double, 12>& r = f->raw();
        Vec3 c = must(solids[0].mass(), "mass 0").centroid;
        Vec3 want = must(solids[2].mass(), "mass 2").centroid;
        bool landed = want[1] > 500;
        for (int k = 0; k < 3; ++k) {
            double moved = r[k] + r[3 + k] * c[0] + r[6 + k] * c[1] + r[9 + k] * c[2];
            landed = landed && close_to(moved, want[k], 1e-6);
        }
        check(landed, "rail 0's centroid lands on rail 2's");
    }
    std::optional<Frame> none = must(solids[0].coincidence_transform(solids[1]), "coincidence_transform 0 1");
    check(!none.has_value(), "rail 0 is not rail 1 moved");
}

// 3: a_frames_joints_caps_gussets_and_welds
static void a_frames_joints_caps_gussets_and_welds() {
    bs::Weldment w = top_frame();
    // The stretcher's end weld on rail 0: round the RHS 40x20x2 outline (corner radius 4).
    double straight = 2 * (40 - 8) + 2 * (20 - 8);
    std::pair<Solid, double> weld = must(w.weld(0, 4, 3), "weld");
    check(near(weld.second, straight + 2 * PI * 4, 1e-9), "the weld is " + num(weld.second) + " long, not " + num(straight + 2 * PI * 4));
    double bead = volume(weld.first);
    check(near(bead, 4.5 * (straight + 2 * PI * 5), 1e-6), "the weld's volume " + num(bead) + ", not " + num(4.5 * (straight + 2 * PI * 5)));
    refused(w.weld(1, 4, 3), "weldment_weld: ", "a weld where the stretcher does not stop");
    // A gusset in the corner of rail 0 and the stretcher.
    double g = volume(must(w.gusset(0, 4, 100, 100, 4, 10), "gusset"));
    check(near(g, (5000 - 50) * 4, 1e-9), "the gusset's volume " + num(g) + ", not " + num((5000 - 50) * 4));
    // Butt the first corner: rail 0 runs through to rail 3's far face, rail 3 stops on it.
    must_do(w.trim(0, 3, bs::WeldTrim::butt), "trim butt");
    std::vector<bs::Member> m = must(w.members(), "members");
    check(close_to(m[0].length, 840, 1e-9), "rail 0 is " + num(m[0].length) + " long, not 840");
    check(m[0].angles[0] == 0.0, "rail 0's start is square, not " + num(m[0].angles[0]));
    check(m[3].rests_on[1] == std::optional<std::uint32_t>(0), "rail 3's end rests on " + rest_text(m[3].rests_on[1]) + ", not 0");
    check(close_to(m[3].length, 500, 1e-9), "rail 3 is " + num(m[3].length) + " long, not 500");
    // A square end takes an end cap; a mitred one does not.
    must_do(w.trim(1, 2, bs::WeldTrim::square), "trim square");
    double cap = volume(must(w.end_cap(1, 1, 5), "end_cap"));
    double cap_want = 5 * (40 * 40 - (4 - PI) * 36);
    check(near(cap, cap_want, 1e-7), "the end cap's volume " + num(cap) + ", not " + num(cap_want));
    refused(w.end_cap(2, 1, 5), "weldment_end_cap: ", "an end cap on a mitred end");
    refused(w.trim(0, 0, bs::WeldTrim::butt), "weldment_trim: ", "a member trimmed to itself");
    refused(w.member(9), "weldment_member: ", "member 9");
    std::vector<bs::WeldLine> zero = {bs::WeldLine({0, 0, 0}, {0, 0, 0})};
    refused(w.add(must(Profile::section("SHS 20x20x2"), "SHS 20"), zero), "weldment_add: ", "a line of no length");
}

// 4: a_weld_bead_runs_along_a_concave_edge -- a 20 x 20 x 20 block on a plate: each of its four
// foot edges is a concave corner 20 long, the bead's section 4 x 4 / 2.
static void a_weld_bead_runs_along_a_concave_edge() {
    Frame xy = must(Frame::make({0, 0, 0}, {1, 0, 0}, {0, 1, 0}, {0, 0, 1}), "xy");
    Frame up = must(Frame::make({0, 0, 10}, {1, 0, 0}, {0, 1, 0}, {0, 0, 1}), "up");
    Solid plate = must(Solid::extrude(must(Profile::rect(100, 100), "rect 100"), xy, 10), "plate");
    Solid block = must(Solid::extrude(must(Profile::rect(20, 20), "rect 20"), up, 20), "block");
    Solid body = must(plate.join(block), "join");
    std::vector<std::string> kinds = must(body.edges_convexity(), "edges_convexity");
    std::vector<std::uint32_t> concave;
    for (std::uint32_t e = 0; e < kinds.size(); ++e) {
        if (kinds[e] == "concave") concave.push_back(e);
    }
    check(concave.size() == 4, std::to_string(concave.size()) + " concave edges, not 4");
    if (concave.empty()) return;
    std::pair<Solid, double> bead = must(body.weld_bead(concave[0], 4), "weld_bead");
    check(near(bead.second, 20, 1e-9), "the bead is " + num(bead.second) + " long, not 20");
    double v = volume(bead.first);
    check(near(v, 8 * 20, 1e-6), "the bead's volume " + num(v) + ", not 160");
    refused(plate.weld_bead(0, 4), "weld_bead: ", "a bead on a convex edge");
}

int main(int argc, char** argv) {
    if (argc > 1) must_do(bs::license(argv[1]), "license");
    the_section_table_draws_its_sections();
    a_table_top_frame_matches_a_hand_calculation();
    a_frames_joints_caps_gussets_and_welds();
    a_weld_bead_runs_along_a_concave_edge();
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("weldment: ok\n");
    return 0;
}
