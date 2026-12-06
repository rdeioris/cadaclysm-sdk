// Scene::pmi() -- the PMI facts, identical in every language: samples/pmi-block.stp is a
// 20 mm block whose bottom is B-rep face 0 and top face 1 -- datum A on the bottom, flatness
// 0.05 on the top drawn as one five-point frame at z = 12, and the linear distance 20 +/-0.1
// from the bottom (side 0) to the top (side 1). The cube carries none, and no saved views.
// Scene::pmi_views() and the per-unit fields against the NIST fixtures, where the checkout
// (or the main checkout a worktree's .git file leads to) has steptools-fixtures: CTC-02's
// views MBD_A, MBD_B and MBD_C, and CTC-03's one per-unit flatness.
//
//     cadaclysm_pmi_test samples/cube.scad
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <optional>
#include <string>
#include <vector>

#include <cadaclysm/cadaclysm.hpp>

using cadaclysm::Result;

static int failures = 0;
static void expect(bool ok, const std::string& what) {
    if (!ok) {
        std::fprintf(stderr, "FAIL: %s\n", what.c_str());
        ++failures;
    }
}

static bool near(const std::optional<double>& value, double want) {
    return value.has_value() && std::abs(*value - want) < 1e-12;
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

static Result<void> nist(const std::filesystem::path& dir) {
    CADACLYSM_TRY(ctc02, cadaclysm::open(cadaclysm::detail::utf8(dir / "nist_ctc_02_asme1_ap242-e2.stp")));
    std::vector<cadaclysm::PmiView> views = ctc02.pmi_views();
    std::vector<cadaclysm::Pmi> items = ctc02.pmi();
    std::vector<std::string> names;
    for (const cadaclysm::PmiView& v : views) names.push_back(v.name);
    expect(names == std::vector<std::string>{"MBD_A", "MBD_B", "MBD_C"}, "CTC-02's views are not MBD_A, MBD_B, MBD_C");
    if (views.size() != 3) return {};
    const cadaclysm::PmiView& a = views[0];
    expect(std::abs(a.direction[0] + 0.654409268984157) < 1e-9 && std::abs(a.direction[1] - 0.618304471791372) < 1e-9 &&
               std::abs(a.direction[2] - 0.435256348409089) < 1e-9,
           "MBD_A does not look along its direction");
    expect(std::abs(a.view_plane_distance - 1661.47497558594) < 1e-6 && !a.perspective && a.index == 0,
           "MBD_A's view plane distance or projection reads wrong");
    double up = std::hypot(a.up[0], a.up[1], a.up[2]);
    double dot = a.up[0] * a.direction[0] + a.up[1] * a.direction[1] + a.up[2] * a.direction[2];
    expect(std::abs(up - 1) < 1e-9 && std::abs(dot) < 1e-9 && a.window_width > 0 && a.window_height > 0,
           "MBD_A's up is not a unit vector across the direction, or its window is empty");
    bool shown = false, ascending = true;
    for (std::size_t k = 0; k < views[2].items.size(); ++k) {
        std::uint32_t i = views[2].items[k];
        if (k && i <= views[2].items[k - 1]) ascending = false;
        if (i < items.size() && items[i].callout == "\xE2\x8F\xA5 0.05") shown = true;
    }
    expect(shown && ascending, "MBD_C does not show the flatness 0.05, ascending");
    for (const cadaclysm::PmiView& v : views) expect(v.clip_planes.empty(), "a CTC-02 view cuts: " + v.name);

    CADACLYSM_TRY(ftc11, cadaclysm::open(cadaclysm::detail::utf8(dir / "nist_ftc_11_asme1_ap242-e2.stp")));
    std::vector<std::string> cutting;
    for (const cadaclysm::PmiView& v : ftc11.pmi_views()) {
        if (v.clip_planes.empty()) continue;
        cutting.push_back(v.name);
        const cadaclysm::PmiClipPlane& p = v.clip_planes[0];
        expect(v.clip_planes.size() == 1 && std::abs(p.point[0]) < 1e-9 && std::abs(p.point[1]) < 1e-9 &&
                   std::abs(p.point[2]) < 1e-9 && std::abs(p.normal[0] - 1) < 1e-9 && std::abs(p.normal[1]) < 1e-9 &&
                   std::abs(p.normal[2]) < 1e-9,
               "FTC-11's section plane is not the origin, normal +x");
    }
    expect(cutting == std::vector<std::string>{"MBD_B"}, "FTC-11's section view is not MBD_B alone");
    for (const cadaclysm::Pmi& p : items)
        expect(!p.unit_size && !p.unit_second_size && p.unit_area.empty(), "a CTC-02 item has a unit: " + p.callout);

    CADACLYSM_TRY(ctc03, cadaclysm::open(cadaclysm::detail::utf8(dir / "nist_ctc_03_asme1_ap242-e2.stp")));
    std::vector<cadaclysm::Pmi> per;
    for (const cadaclysm::Pmi& p : ctc03.pmi())
        if (p.unit_size) per.push_back(p);
    expect(per.size() == 1, "CTC-03 has " + std::to_string(per.size()) + " per-unit items, not 1");
    if (per.size() == 1) {
        expect(per[0].callout == "\xE2\x8F\xA5 0.127/6.35\xC3\x97" "6.35" && per[0].unit_area == "rectangular" &&
                   std::abs(*per[0].unit_size - 6.35) < 1e-9 && per[0].unit_second_size &&
                   std::abs(*per[0].unit_second_size - 6.35) < 1e-9,
               "CTC-03's per-unit flatness reads " + per[0].callout + " " + per[0].unit_area);
    }
    return {};
}

static Result<void> run(const std::string& cube_path) {
    CADACLYSM_TRY(cube, cadaclysm::open(cube_path));
    expect(cube.pmi().empty(), "the cube has PMI");
    expect(cube.pmi_views().empty(), "the cube has saved views");

    std::filesystem::path repo = cadaclysm::detail::fs_path(cube_path).parent_path().parent_path();
    std::filesystem::path fixtures = nist_pmi(std::filesystem::absolute(repo));
    if (fixtures.empty()) {
        std::puts("pmi: the NIST fixtures are not in this checkout, skipping the saved views and units");
    } else {
        Result<void> checked = nist(fixtures);
        if (!checked) return checked;
    }

    // pmi-block.stp sits beside whatever sample this test was given.
    std::filesystem::path block_path = cadaclysm::detail::fs_path(cube_path).parent_path() / "pmi-block.stp";
    CADACLYSM_TRY(block, cadaclysm::open(cadaclysm::detail::utf8(block_path)));
    std::vector<cadaclysm::Pmi> pmi = block.pmi();
    expect(pmi.size() == 3, "pmi-block.stp has " + std::to_string(pmi.size()) + " items, not 3");
    if (pmi.size() != 3 || pmi[0].targets.size() != 1) return {};

    const cadaclysm::Pmi& datum = pmi[0];
    const cadaclysm::Pmi& flatness = pmi[1];
    const cadaclysm::Pmi& distance = pmi[2];
    std::uint32_t node = datum.targets[0].node;
    expect(node < block.size(), "the targets' node is no node of the scene");
    cadaclysm::PmiTarget bottom{node, "face", 0, 0};
    cadaclysm::PmiTarget top{node, "face", 1, 0};
    cadaclysm::PmiTarget top_far{node, "face", 1, 1};

    expect(datum.index == 0 && datum.kind == "datum" && datum.label == "A" && datum.callout == "A" &&
               datum.type.empty() && !datum.value && datum.polylines.empty(),
           "datum A reads kind=" + datum.kind + " label=" + datum.label + " callout=" + datum.callout);
    expect(datum.targets == std::vector<cadaclysm::PmiTarget>{bottom}, "datum A is not on the bottom face");

    expect(flatness.kind == "tolerance" && flatness.type == "flatness" && flatness.name == "Flatness.1" &&
               near(flatness.value, 0.05) && flatness.callout == "\xE2\x8F\xA5 0.05" && flatness.modifiers.empty() &&
               flatness.datums.empty() && !flatness.lower && !flatness.upper && flatness.fit.empty() &&
               !flatness.unit_size && !flatness.unit_second_size && flatness.unit_area.empty(),
           "the flatness reads type=" + flatness.type + " callout=" + flatness.callout);
    expect(flatness.targets == std::vector<cadaclysm::PmiTarget>{top}, "the flatness is not on the top face");
    std::vector<std::array<double, 3>> frame = {{-10, -10, 12}, {0, -10, 12}, {0, -5, 12}, {-10, -5, 12}, {-10, -10, 12}};
    expect(flatness.polylines.size() == 1 && flatness.polylines[0] == frame,
           "the flatness's frame is not the one polyline the file draws");

    expect(distance.kind == "dimension" && distance.type == "linear_distance" && near(distance.value, 20.0) &&
               near(distance.lower, -0.1) && near(distance.upper, 0.1) && distance.callout == "20 \xC2\xB1" "0.1",
           "the distance reads type=" + distance.type + " callout=" + distance.callout);
    expect(distance.targets == std::vector<cadaclysm::PmiTarget>{bottom, top_far},
           "the distance does not run from the bottom (side 0) to the top (side 1)");
    return {};
}

int main(int argc, char** argv) {
    std::string cube_path = argc > 1 ? argv[1] : "samples/cube.scad";
    Result<void> outcome = run(cube_path);
    if (!outcome) {
        std::fprintf(stderr, "FAIL: %s\n", outcome.error().message.c_str());
        return 1;
    }
    if (failures) return 1;
    std::puts("pmi: OK");
    return 0;
}
