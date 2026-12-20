// PMI on a solid -- at parity with the Python reference's test_pmi_rides_with_a_solid_through_a_cut,
// test_pmi_refusals_name_the_call, test_a_tolerance_held_per_unit and
// test_from_node_keeps_the_files_pmi, and the saved views' test_a_saved_view_rides_with_a_solid,
// test_a_saved_view_is_written_to_step_and_read_back and test_from_node_keeps_the_files_views
// (NIST FTC-11, where the checkout or the main checkout a worktree's .git file leads to has
// steptools-fixtures): a cube, datum A on its
// bottom, flatness 0.05 on its top, a pin cut through the middle -- both items still there, the
// flatness on the bored top; the refusals' prefixes; and samples/pmi-block.stp's three items
// through Solid::from_node, on the reader's faces. The exit code is the verdict.
//
//     cadaclysm_solid_pmi_test samples/cube.scad [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <filesystem>
#include <fstream>
#include <optional>
#include <string>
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
static T must(Result<T> r, const char* what) {
    if (!r) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what, r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
}

template <class T>
static bool refused_starting(const Result<T>& r, const std::string& prefix) {
    return !r.ok() && r.error().message.compare(0, prefix.size(), prefix) == 0;
}

template <class T>
static bool refused_containing(const Result<T>& r, const std::string& part) {
    return !r.ok() && r.error().message.find(part) != std::string::npos;
}

static cadaclysm::PmiTarget face(std::uint32_t index, std::uint32_t side) { return cadaclysm::PmiTarget{0, "face", index, side}; }

static void through_a_cut() {
    Solid cube = must(Solid::cuboid(10, 10, 10), "cuboid");
    std::uint32_t top = must((cube.faces().max)(bs::Z).one(), "top");
    std::uint32_t bottom = must((cube.faces().min)(bs::Z).one(), "bottom");
    Solid with_a = must(cube.with_datum(bottom, "A"), "with_datum");
    Solid marked = must(with_a.with_tolerance("flatness", {top}, {}, 0.05), "with_tolerance");
    Solid rod = must(Solid::cylinder(2, 20), "cylinder");
    Solid pin = must(rod.translate(0, 0, -10), "translate");
    Solid cut = must(marked.cut(pin), "cut");
    std::vector<cadaclysm::Pmi> items = cut.pmi();
    check(items.size() == 2, "the cut solid has " + std::to_string(items.size()) + " items, not 2");
    if (items.size() != 2) return;
    check(items[0].kind == "datum" && items[0].label == "A", "item 0 is " + items[0].kind + " " + items[0].label);
    check(items[1].kind == "tolerance" && items[1].type == "flatness" && items[1].callout == "\xE2\x8F\xA5 0.05",
          "item 1 is " + items[1].kind + " " + items[1].type + " " + items[1].callout);
    check(items[0].targets == std::vector<cadaclysm::PmiTarget>{face(must((cut.faces().min)(bs::Z).one(), "bottom"), 0)},
          "datum A is not on the bottom");
    check(items[1].targets == std::vector<cadaclysm::PmiTarget>{face(must((cut.faces().max)(bs::Z).one(), "top"), 0)},
          "the flatness is not on the bored top");
    check(items[1].value && *items[1].value == 0.05 && !items[1].lower && items[1].polylines.empty() && items[1].datums.empty(),
          "the flatness's zone reads wrong");
    check(cube.pmi().empty(), "a plain cuboid has PMI");

    std::vector<std::uint32_t> ends = {must((cube.faces().min)(bs::X).one(), "-x"), must((cube.faces().max)(bs::X).one(), "+x")};
    Solid sized = must(cube.with_dimension("linear_distance", ends, {}, 1, 10, -0.1, 0.1), "with_dimension");
    Solid noted = must(sized.with_note({}, {3}, "deburr"), "with_note");
    std::vector<cadaclysm::Pmi> read = noted.pmi();
    check(read.size() == 2 && read[0].callout == "10 \xC2\xB1" "0.1" && read[1].callout == "deburr", "the dimension and note read wrong");
    if (read.size() == 2) {
        check(read[0].targets == std::vector<cadaclysm::PmiTarget>{face(ends[0], 0), face(ends[1], 1)}, "the dimension's ends");
        check(read[1].targets == std::vector<cadaclysm::PmiTarget>{cadaclysm::PmiTarget{0, "edge", 3, 0}}, "the note is not on edge 3");
    }
    Solid unsized = must(noted.without_pmi(0), "without_pmi");
    check(unsized.pmi().size() == 1 && unsized.pmi()[0].kind == "note", "without_pmi left the wrong item");
    Solid framed = must(marked.with_tolerance("perpendicularity", {ends[0]}, {}, 0.1, {"A"}), "a frame on A");
    std::vector<cadaclysm::Pmi> frame = framed.pmi();
    check(frame.size() == 3 && frame[2].datums.size() == 1 && frame[2].datums[0].label == "A", "the frame lost A");
    check(refused_containing(framed.without_pmi(0), "remove the tolerance first"), "a named datum was removed");
}

static void refusals() {
    Solid cube = must(Solid::cuboid(10, 10, 10), "cuboid");
    check(refused_starting(cube.with_tolerance("wobbliness", {0}, {}, 0.05), "with_tolerance: \"wobbliness\""), "an unknown tolerance class");
    check(refused_starting(cube.with_dimension("wobbliness", {0}, {}, 0, 1.0), "with_dimension: "), "an unknown dimension class");
    Solid with_a = must(cube.with_datum(0, "A"), "with_datum");
    check(refused_containing(with_a.with_datum(1, "A"), "already defined"), "a second A");
    check(refused_containing(cube.with_tolerance("flatness", {0}, {}, 0.05, {"B"}), "not defined"), "an undefined datum");
}

static void per_unit() {
    Solid cube = must(Solid::cuboid(10, 10, 10), "cuboid");
    std::uint32_t top = must((cube.faces().max)(bs::Z).one(), "top");
    Solid flat = must(cube.with_tolerance("flatness", {top}, {}, 0.05), "with_tolerance");
    Solid square = must(flat.with_pmi_unit(0, "square", 2.5), "with_pmi_unit square");
    std::vector<cadaclysm::Pmi> items = square.pmi();
    check(items.size() == 1 && items[0].callout == "\xE2\x8F\xA5 0.05/2.5\xC3\x97" "2.5" && items[0].unit_area == "square" &&
              items[0].unit_size && *items[0].unit_size == 2.5 && !items[0].unit_second_size,
          "the square unit reads wrong");
    Solid rectangle = must(flat.with_pmi_unit(0, "rectangular", 2, 4), "with_pmi_unit rectangular");
    check(rectangle.pmi()[0].callout == "\xE2\x8F\xA5 0.05/2\xC3\x97" "4", "the rectangular unit's callout");
    check(must(flat.with_pmi_unit(0, "", 15), "with_pmi_unit length").pmi()[0].callout == "\xE2\x8F\xA5 0.05/15", "the unit length's callout");
    std::vector<cadaclysm::Pmi> cleared = must(square.with_pmi_unit(0), "with_pmi_unit clear").pmi();
    check(cleared[0].callout == "\xE2\x8F\xA5 0.05" && !cleared[0].unit_size && cleared[0].unit_area.empty(), "the cleared unit");
    check(!flat.pmi()[0].unit_size && flat.pmi()[0].unit_area.empty(), "a plain flatness has a unit");
    check(refused_starting(flat.with_pmi_unit(0, "rectangular", 2), "with_pmi_unit: a rectangle takes a second size"),
          "a rectangle without its second size");
    check(refused_starting(flat.with_pmi_unit(1, "square", 2), "with_pmi_unit: item 1 is not one of"), "an item past the solid's");
}

static void from_a_file(const std::string& sample) {
    std::filesystem::path block = cadaclysm::detail::fs_path(sample).parent_path() / "pmi-block.stp";
    cadaclysm::Scene scene = must(cadaclysm::open(cadaclysm::detail::utf8(block)), "open pmi-block.stp");
    std::vector<cadaclysm::Pmi> theirs = scene.pmi();
    if (theirs.size() != 3) {
        check(false, "pmi-block.stp has " + std::to_string(theirs.size()) + " items");
        return;
    }
    std::optional<cadaclysm::Node> node = scene.node(theirs[0].targets[0].node);
    check(node.has_value(), "the targets' node");
    if (!node) return;
    Solid solid = must(Solid::from_node(*node, false), "from_node");
    std::vector<cadaclysm::Pmi> ours = solid.pmi();
    check(ours.size() == 3, "from_node kept " + std::to_string(ours.size()) + " items, not 3");
    if (ours.size() != 3) return;
    check(ours[0].callout == "A" && ours[1].callout == "\xE2\x8F\xA5 0.05" && ours[2].callout == "20 \xC2\xB1" "0.1", "from_node's callouts");
    for (std::size_t i = 0; i < 3; ++i) {
        std::vector<cadaclysm::PmiTarget> want;
        for (const cadaclysm::PmiTarget& t : theirs[i].targets) want.push_back(cadaclysm::PmiTarget{0, t.element, t.index, t.side});
        check(ours[i].targets == want, "from_node's item " + std::to_string(i) + " is on other faces");
    }
}

static bool near3(const bs::Vec3& a, const bs::Vec3& b) {
    return std::fabs(a[0] - b[0]) < 1e-9 && std::fabs(a[1] - b[1]) < 1e-9 && std::fabs(a[2] - b[2]) < 1e-9;
}

static void saved_views() {
    Solid cube = must(Solid::cuboid(10, 10, 10), "cuboid");
    std::uint32_t top = must((cube.faces().max)(bs::Z).one(), "top");
    std::uint32_t bottom = must((cube.faces().min)(bs::Z).one(), "bottom");
    Solid with_a = must(cube.with_datum(bottom, "A"), "with_datum");
    Solid marked = must(with_a.with_tolerance("flatness", {top}, {}, 0.05), "with_tolerance");
    std::vector<cadaclysm::PmiClipPlane> planes = {cadaclysm::PmiClipPlane{{0, 0, 0}, {2, 0, 0}}};
    Solid viewed = must(marked.with_pmi_view("MBD_A", {0, 0, 50}, {0, 0, -1}, {0, 1, 0}, false, 40, 20, 15, std::nullopt, 90.0, planes, {1, 0}),
                        "with_pmi_view");
    std::vector<cadaclysm::PmiView> views = viewed.pmi_views();
    check(views.size() == 1, "the viewed solid has " + std::to_string(views.size()) + " views");
    if (views.size() != 1) return;
    const cadaclysm::PmiView& v = views[0];
    check(v.index == 0 && v.name == "MBD_A" && v.eye == bs::Vec3{0, 0, 50} && v.direction == bs::Vec3{0, 0, -1} && v.up == bs::Vec3{0, 1, 0},
          "the camera reads wrong");
    check(!v.perspective && v.view_plane_distance == 40 && v.window_width == 20 && v.window_height == 15 && !v.front_clip &&
              v.back_clip && *v.back_clip == 90,
          "the view volume reads wrong");
    check(v.items == std::vector<std::uint32_t>{0, 1}, "the items are not 0, 1");
    check(v.clip_planes.size() == 1 && v.clip_planes[0].point == bs::Vec3{0, 0, 0} && v.clip_planes[0].normal == bs::Vec3{1, 0, 0},
          "the plane is not the origin, normal +x");
    check(marked.pmi_views().empty(), "the unviewed solid has views");
    Solid moved = must(viewed.translate(5, 0, 0), "translate");
    std::vector<cadaclysm::PmiView> m = moved.pmi_views();
    check(m.size() == 1 && near3(m[0].eye, {5, 0, 50}) && near3(m[0].clip_planes[0].point, {5, 0, 0}), "the move left the view behind");
    Solid rod = must(Solid::cylinder(2, 20), "cylinder");
    Solid pin = must(rod.translate(0, 0, -10), "translate");
    Solid cut = must(viewed.cut(pin), "cut");
    check(cut.pmi_views().size() == 1 && cut.pmi_views()[0].items == std::vector<std::uint32_t>{0, 1}, "the cut view's items");
    Solid without = must(viewed.without_pmi(0), "without_pmi");
    check(without.pmi_views()[0].items == std::vector<std::uint32_t>{0}, "without A the view does not show the flatness alone");
    Solid gone = must(viewed.without_pmi_view(0), "without_pmi_view");
    check(gone.pmi_views().empty(), "without_pmi_view left a view");
    check(refused_starting(marked.with_pmi_view("x", {0, 0, 1}, {0, 0, -1}, {0, 1, 0}, false, 0, 0, 0, std::nullopt, std::nullopt, {}, {2}),
                           "with_pmi_view: item 2 is not one of the solid's 2"),
          "an item past the solid's");
    check(refused_starting(marked.with_pmi_view("x", {0, 0, 1}, {0, 0, -1}, {0, 0, 2}), "with_pmi_view: up lies along the direction"),
          "up along the direction");
    check(refused_starting(marked.without_pmi_view(0), "without_pmi_view:"), "a view past the solid's");
}

static void saved_view_written() {
    Solid cube = must(Solid::cuboid(10, 10, 10), "cuboid");
    std::uint32_t top = must((cube.faces().max)(bs::Z).one(), "top");
    Solid flat = must(cube.with_tolerance("flatness", {top}, {}, 0.05), "with_tolerance");
    std::vector<cadaclysm::PmiClipPlane> planes = {cadaclysm::PmiClipPlane{{0, 0, 0}, {1, 0, 0}}};
    Solid viewed = must(flat.with_pmi_view("Section", {30, 0, 0}, {-1, 0, 0}, {0, 0, 1}, true, 30, 12, 12, 1.0, std::nullopt, planes, {0}),
                        "with_pmi_view");
    std::filesystem::path path = std::filesystem::temp_directory_path() / "cadaclysm_solid_pmi_view_test.stp";
    Result<void> wrote = viewed.step(cadaclysm::detail::utf8(path));
    check(wrote.ok(), "step: " + (wrote ? std::string() : wrote.error().message));
    if (!wrote) return;
    cadaclysm::Scene scene = must(cadaclysm::open(cadaclysm::detail::utf8(path)), "open the written file");
    std::vector<cadaclysm::PmiView> views = scene.pmi_views();
    check(views.size() == 1, "the written file reads " + std::to_string(views.size()) + " views");
    if (views.size() != 1) return;
    const cadaclysm::PmiView& v = views[0];
    check(v.name == "Section" && v.perspective && v.front_clip && std::fabs(*v.front_clip - 1) < 1e-9 && !v.back_clip,
          "the written view's volume");
    check(near3(v.eye, {30, 0, 0}) && near3(v.direction, {-1, 0, 0}) && near3(v.up, {0, 0, 1}) && std::fabs(v.window_width - 12) < 1e-9,
          "the written view's camera");
    std::vector<cadaclysm::Pmi> pmi = scene.pmi();
    check(v.items.size() == 1 && v.items[0] < pmi.size() && pmi[v.items[0]].callout == "\xE2\x8F\xA5 0.05", "the written view's items");
    check(v.clip_planes.size() == 1 && near3(v.clip_planes[0].normal, {1, 0, 0}) && std::fabs(v.clip_planes[0].point[0]) < 1e-9,
          "the written view's plane");
    if (pmi.empty() || pmi[0].targets.empty()) return;
    std::optional<cadaclysm::Node> node = scene.node(pmi[0].targets[0].node);
    if (!node) return;
    Solid back = must(Solid::from_node(*node, true), "from_node");
    std::vector<cadaclysm::PmiView> kept = back.pmi_views();
    check(kept.size() == 1 && kept[0].name == "Section" && kept[0].items == std::vector<std::uint32_t>{0} && kept[0].perspective &&
              near3(kept[0].eye, {30, 0, 0}) && near3(kept[0].clip_planes[0].normal, {1, 0, 0}),
          "from_node did not keep the written view");
}

static std::string trimmed(std::string s) {
    while (!s.empty() && (s.back() == '\n' || s.back() == '\r' || s.back() == ' ')) s.pop_back();
    std::size_t at = s.find_first_not_of(' ');
    return at == std::string::npos ? std::string() : s.substr(at);
}

static std::string first_line(const std::filesystem::path& path) {
    std::ifstream in(path);
    std::string line;
    std::getline(in, line);
    return trimmed(line);
}

// steptools-fixtures/nist-pmi of this checkout, else of the main checkout a worktree's .git
// file leads to; empty where neither has it.
static std::filesystem::path nist_pmi(const std::filesystem::path& repo) {
    namespace fs = std::filesystem;
    fs::path root = repo;
    std::error_code ec;
    if (!fs::exists(root / "steptools-fixtures", ec) && fs::is_regular_file(repo / ".git", ec)) {
        std::string gitdir = first_line(repo / ".git");
        if (gitdir.rfind("gitdir:", 0) == 0) {
            fs::path dir = repo / trimmed(gitdir.substr(7));
            fs::path common = dir / first_line(dir / "commondir");
            root = fs::weakly_canonical(common, ec).parent_path();
        }
    }
    fs::path out = root / "steptools-fixtures" / "nist-pmi";
    return fs::exists(out, ec) ? out : fs::path();
}

static void files_views(const std::string& sample) {
    std::filesystem::path repo = std::filesystem::absolute(cadaclysm::detail::fs_path(sample)).parent_path().parent_path();
    std::filesystem::path dir = nist_pmi(repo);
    if (dir.empty()) {
        std::puts("solid pmi: the NIST fixtures are not in this checkout, skipping the file's views");
        return;
    }
    cadaclysm::Scene scene = must(cadaclysm::open(cadaclysm::detail::utf8(dir / "nist_ftc_11_asme1_ap242-e2.stp")), "open FTC-11");
    std::vector<cadaclysm::PmiView> theirs = scene.pmi_views();
    std::vector<cadaclysm::Pmi> pmi = scene.pmi();
    if (pmi.empty() || pmi[0].targets.empty()) {
        check(false, "FTC-11 has no targeted PMI");
        return;
    }
    std::optional<cadaclysm::Node> node = scene.node(pmi[0].targets[0].node);
    if (!node) return;
    Solid solid = must(Solid::from_node(*node, false), "from_node FTC-11");
    std::vector<cadaclysm::PmiView> ours = solid.pmi_views();
    check(ours.size() == theirs.size(), "from_node kept " + std::to_string(ours.size()) + " of FTC-11's " + std::to_string(theirs.size()) + " views");
    std::size_t shown = 0;
    for (std::size_t k = 0; k < ours.size() && k < theirs.size(); ++k) {
        check(ours[k].name == theirs[k].name, "view " + std::to_string(k) + " is " + ours[k].name);
        shown += ours[k].items.size();
        if (ours[k].name == "MBD_B") {
            check(ours[k].clip_planes.size() == 1 && near3(ours[k].clip_planes[0].normal, {1, 0, 0}), "MBD_B's section plane");
        }
    }
    check(shown > 0, "no kept view shows an item");
}

// A named, coloured plate written to STEP and read back: from_node carries the node's name and
// colour, placed or not, and an assembly placement defaults to the name -- at parity with the
// Python reference's test_from_node_keeps_the_nodes_name_and_colour.
static void node_look() {
    Solid plate = must(must(must(Solid::cuboid(40, 20, 6), "cuboid").named("bracket"), "named").coloured({0.75, 0.125, 0.25}), "coloured");
    std::filesystem::path path = std::filesystem::temp_directory_path() / "cadaclysm_solid_pmi_bracket_test.stp";
    Result<void> wrote = plate.step(cadaclysm::detail::utf8(path));
    check(wrote.ok(), "step the bracket: " + (wrote ? std::string() : wrote.error().message));
    if (!wrote) return;
    {
        cadaclysm::Scene scene = must(cadaclysm::open(cadaclysm::detail::utf8(path)), "open the bracket");
        std::optional<cadaclysm::Node> node;
        for (const cadaclysm::Placement& p : scene.placements()) {
            cadaclysm::Node g = p.geometry();
            if (g.brep()) {
                node = g;
                break;
            }
        }
        check(node.has_value(), "the bracket has no body");
        if (node) {
            std::optional<std::array<float, 4>> colour = node->colour();
            check(node->name() == "bracket" && colour.has_value(), "the bracket's node is named " + node->name() + (colour ? "" : ", no colour"));
            std::optional<Solid> part;
            for (bool placed : {true, false}) {
                Solid solid = must(Solid::from_node(*node, placed), "from_node bracket");
                check(solid.name() == std::optional<std::string>("bracket"), "from_node's solid is named " + solid.name().value_or("(none)"));
                std::optional<bs::Vec3> got = must(solid.colour(), "colour");
                check(got && colour && std::fabs((*got)[0] - (*colour)[0]) <= 1e-6 && std::fabs((*got)[1] - (*colour)[1]) <= 1e-6 &&
                          std::fabs((*got)[2] - (*colour)[2]) <= 1e-6,
                      "from_node's solid is not coloured as the node");
                part.emplace(std::move(solid));
            }
            // An assembly of it names the product after the file's part, not "part".
            bs::Assembly rig = must(bs::Assembly::create("rig"), "assembly");
            std::string name = must(rig.place_solid(*part, must(bs::Frame::xy(), "frame")), "place_solid");
            check(name == "bracket", "the placement is named " + name);
        }
    }
    std::error_code ignored;
    std::filesystem::remove(path, ignored);
}

int main(int argc, char** argv) {
    if (argc < 2) {
        std::fprintf(stderr, "usage: cadaclysm_solid_pmi_test <sample beside pmi-block.stp> [cadaclysm.lic]\n");
        return 2;
    }
    if (argc > 2) {
        Result<void> loaded = bs::license(argv[2]);
        if (!loaded) {
            std::fprintf(stderr, "FAIL: license: %s\n", loaded.error().message.c_str());
            return 1;
        }
    }
    through_a_cut();
    refusals();
    per_unit();
    from_a_file(argv[1]);
    saved_views();
    saved_view_written();
    files_views(argv[1]);
    node_look();
    if (failures == 0) std::printf("solid pmi: ok\n");
    return failures == 0 ? 0 : 1;
}
