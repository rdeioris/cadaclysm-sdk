// Shape customisation -- Solid::restrict_bsplines / convert_to_revolution / process /
// purge_placement, Assembly::expand / rescale, OpenOptions::heal and a scaled placement baked
// into the body by open_all -- at parity with the Python reference's TestShapeCustom and
// test_a_scaled_placement_is_baked_into_the_geometry in test_cadaclysm_blacksmith.py, with the
// same figures. The reader half opens box-union-sphere.3dm and block-instances.3dm/.sat from the
// ACIS crate's Rhino fixtures (the folder is the first argument) and is skipped when it is "-"
// or missing. The exit code is the verdict.
//
//     cadaclysm_shape_custom_test <rhino fixtures dir | -> [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <optional>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;

static int failures = 0;
static std::string fixtures;  // the Rhino fixtures folder, or empty: reader checks skipped
static int reader_ran = 0;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

// The value of a call the test cannot go on without; anything else ends the run.
template <class T>
static T must(Result<T> r, const char* what) {
    if (!r) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what, r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
}

// `r` refused with a message starting `prefix`.
template <class T>
static void refused(const Result<T>& r, const std::string& prefix, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": not refused");
        return;
    }
    check(r.error().message.compare(0, prefix.size(), prefix) == 0, what + ": refused with \"" + r.error().message + "\"");
}

static bool near(double a, double b, double tolerance) { return std::fabs(a - b) <= tolerance; }

static void bounds_near(const bs::Solid& s, const bs::Vec3& lo, const bs::Vec3& hi, double tolerance, const std::string& what) {
    std::pair<bs::Vec3, bs::Vec3> b = must(s.bounds(), "bounds");
    bool ok = true;
    for (int i = 0; i < 3; ++i) ok = ok && near(b.first[i], lo[i], tolerance) && near(b.second[i], hi[i], tolerance);
    check(ok, what + ": bounds (" + std::to_string(b.first[0]) + ", " + std::to_string(b.first[1]) + ", " +
                  std::to_string(b.first[2]) + ")..(" + std::to_string(b.second[0]) + ", " + std::to_string(b.second[1]) + ", " +
                  std::to_string(b.second[2]) + ")");
}

static std::size_t count_kind(const bs::Solid& s, const std::string& kind) {
    std::size_t n = 0;
    for (std::uint32_t f = 0; f < s.face_count(); ++f) n += must(s.face_kind(f), "face_kind") == kind;
    return n;
}

// The JSON report's records as text, one per top-level object of the list (no JSON reader
// here: the records are flat, so the depth-1 braces split them).
static std::vector<std::string> records(const std::string& json) {
    std::vector<std::string> out;
    int depth = 0;
    std::size_t start = 0;
    bool quoted = false;
    for (std::size_t i = 0; i < json.size(); ++i) {
        char c = json[i];
        if (quoted) {
            if (c == '\\') ++i;
            else if (c == '"') quoted = false;
            continue;
        }
        if (c == '"') quoted = true;
        else if (c == '{' && depth++ == 0) start = i;
        else if (c == '}' && --depth == 0) out.push_back(json.substr(start, i - start + 1));
    }
    return out;
}

// Field `key` of a flat JSON record as its raw text: a string without its quotes, a number as
// written. Empty when absent.
static std::string field(const std::string& record, const std::string& key) {
    std::size_t at = record.find("\"" + key + "\"");
    if (at == std::string::npos) return {};
    at = record.find(':', at + key.size() + 2);
    if (at == std::string::npos) return {};
    at = record.find_first_not_of(" \t\r\n", at + 1);
    if (at == std::string::npos) return {};
    if (record[at] == '"') {
        std::size_t end = record.find('"', at + 1);
        return record.substr(at + 1, end - at - 1);
    }
    std::size_t end = record.find_first_of(",}", at);
    std::string raw = record.substr(at, end - at);
    while (!raw.empty() && (raw.back() == ' ' || raw.back() == '\n' || raw.back() == '\r')) raw.pop_back();
    return raw;
}

static void a_sphere_as_nurbs_restricted_to_c1() {
    bs::Solid ball = must(must(bs::Solid::sphere(3), "sphere").convert_to_nurbs(bs::NurbsLevel::all), "convert_to_nurbs");
    auto [out, r] = must(ball.restrict_bsplines(3, 64, 1, 1e-3), "restrict_bsplines");
    check(r.surfaces >= 1 && r.refused == 0,
          "surfaces " + std::to_string(r.surfaces) + " >= 1, refused " + std::to_string(r.refused) + " == 0");
    check(r.max_deviation > 0 && r.max_deviation <= 1e-3, "max_deviation " + std::to_string(r.max_deviation) + " in (0, 1e-3]");
    check(r.tolerance == 1e-3, "tolerance " + std::to_string(r.tolerance) + " == 1e-3");
    // The box, not the volume: the integrator is slow on a refit of 32 spans each way.
    bounds_near(out, {-3, -3, -3}, {3, 3, 3}, 2e-3, "restricted ball");
    bs::RestrictReport again = must(out.restrict_bsplines(3, 64, 1, 1e-3), "restrict_bsplines again").second;
    check(again.surfaces == 0 && again.curves == 0 && again.refused == 0, "a second pass has nothing to do");
    refused(ball.restrict_bsplines(2, std::nullopt, 2), "restrict_bsplines: the degree cap must be higher", "degree 2 at C2");
}

static void quadrics_spun_and_recognized_back() {
    bs::Solid c = must(bs::Solid::cylinder(2, 5), "cylinder");
    bs::Solid spun = must(c.convert_to_revolution(), "convert_to_revolution");
    check(spun.converted() == 1, "converted " + std::to_string(spun.converted()) + " == 1");
    check(c.converted() == 0, "a solid convert_to_revolution did not make converted nothing");
    check(count_kind(spun, "revolution") == 1, "one revolution face");
    double v0 = must(c.mass(), "mass").volume;
    double v1 = must(spun.mass(), "mass").volume;
    check(near(v1, v0, 1e-6), "spun volume " + std::to_string(v1) + " == " + std::to_string(v0));
    auto [back, report] = must(spun.process(R"([{"op": "recognize", "tolerance": 1e-4, "name": "elementary"}])"), "process");
    std::vector<std::string> rows = records(report);
    check(rows.size() == 1, "one report record: " + report);
    if (rows.size() == 1) {
        check(field(rows[0], "op") == "recognize" && field(rows[0], "name") == "elementary" && field(rows[0], "changed") == "1",
              "recognize / elementary / changed 1: " + rows[0]);
    }
    check(count_kind(back, "cylinder") == 1, "one cylinder face back");
}

static void a_pipeline_runs_in_order_and_refuses_by_step() {
    bs::Solid box = must(bs::Solid::cuboid(2, 2, 2), "cuboid");
    auto [out, report] = must(box.process(R"({"name": "export", "steps": [{"op": "heal"}, {"op": "convert_to_nurbs", "level": "all"},)"
                                          R"( {"op": "restrict_bsplines", "max_degree": 3, "continuity": 1}]})"),
                              "process");
    std::vector<std::string> rows = records(report);
    check(rows.size() == 3, "three report records: " + report);
    if (rows.size() == 3) {
        check(field(rows[0], "op") == "heal" && field(rows[1], "op") == "convert_to_nurbs" && field(rows[2], "op") == "restrict_bsplines",
              "the ops in order: " + report);
        check(field(rows[1], "changed") == "6" && field(rows[0], "changed") == "0", "changed 0 then 6: " + report);
    }
    check(out.face_count() == 6, "six faces");
    bounds_near(out, {-1, -1, -1}, {1, 1, 1}, 1e-6, "the exported box");
    refused(box.process(R"([{"op": "heal"}, {"op": "melt"}])"), "process: step 1: no operator `melt`", "an unknown operator");
    refused(box.process(R"([{"op": "heal", "size": 1}])"), "process: step 0: `heal` has no parameter `size`", "an unknown parameter");
}

static void a_scaled_placement_purged() {
    bs::Solid box = must(bs::Solid::cuboid(1, 2, 3), "cuboid");
    const std::array<double, 16> m = {2, 0, 0, 1, 0, -1, 0, 1, 0, 0, 1, 1, 0, 0, 0, 1};
    auto [baked, rigid] = must(box.purge_placement(m), "purge_placement");
    check(baked.inexact_trims() == 0, "nothing lost");
    const std::array<double, 16>& r = rigid.rows();
    double det = r[0] * (r[5] * r[10] - r[6] * r[9]) - r[1] * (r[4] * r[10] - r[6] * r[8]) + r[2] * (r[4] * r[9] - r[5] * r[8]);
    check(must(rigid.is_rigid(), "is_rigid") && near(det, 1, 1e-9), "the rest is a rotation: det " + std::to_string(det));
    double volume = must(must(baked.transform(rigid), "transform").mass(), "mass").volume;
    check(near(volume, 12, 1e-9), "placed volume " + std::to_string(volume) + " == 12");
    bs::Transform moved = must(bs::Transform::translation({1, 2, 3}), "translation");
    bs::Transform rest = must(box.purge_placement(moved), "purge_placement").second;
    const std::array<double, 16> want = {1, 0, 0, 1, 0, 1, 0, 2, 0, 0, 1, 3, 0, 0, 0, 1};
    bool same = true;
    for (int i = 0; i < 16; ++i) same = same && near(rest.rows()[i], want[i], 1e-12);
    check(same, "a translation comes back as itself");
    refused(box.purge_placement(std::array<double, 16>{1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1}), "purge_placement: ",
            "a singular placement");
}

static void an_assembly_expands_compounds_and_rescales() {
    bs::Solid one = must(bs::Solid::cuboid(1, 1, 1), "cuboid");
    bs::Solid two = must(one.join(must(one.translate(5, 0, 0), "translate")), "join");
    bs::Assembly top = must(bs::Assembly::create("top"), "Assembly::create");
    must(top.place_solid(two, must(bs::Frame::xy({10, 0, 0}), "Frame::xy"), "pair"), "place pair");
    must(top.place_solid(one, must(bs::Frame::xy({0, 0, 0}), "Frame::xy"), "one"), "place one");
    check(must(top.expand("one"), "expand one") == 0, "a part of one body expands nothing");
    check(must(top.expand(), "expand") == 1, "one compound expanded");
    std::vector<std::string> parts = must(top.parts(), "parts");
    check(parts == std::vector<std::string>{"pair/pair 1", "pair/pair 2", "one"}, "the parts after expanding");
    check(must(top.expand(), "expand again") == 0, "nothing left to expand");
    refused(top.expand("nope"), "expand: assembly 'top' has no placement named 'nope'", "an unknown placement");
    // This wrapper reads no part placements, so the x origins after rescale(10) go unchecked.
    Result<void> scaled = top.rescale(10);
    check(scaled.ok(), "rescale(10): " + (scaled.ok() ? std::string() : scaled.error().message));
    refused(top.rescale(0), "rescale: the factor must be positive", "a zero factor");
}

// The "plane" faces a recognize of the scene's first body at 1e-6 still finds.
static std::optional<std::size_t> planes_to_take(const cadaclysm::Scene& scene) {
    for (const cadaclysm::Node& n : scene.nodes()) {
        std::optional<cadaclysm::Brep> body = n.brep();
        if (!body) continue;
        cadaclysm::RecognizeReport report = must(body->recognize(1e-6), "recognize").second;
        std::size_t planes = 0;
        for (const cadaclysm::RecognizedFace& f : report.faces) planes += f.kind == "plane";
        return planes;
    }
    return std::nullopt;
}

static void heal_on_open_runs_the_pipeline() {
    if (fixtures.empty()) return;
    std::string ball = fixtures + "/box-union-sphere.3dm";
    cadaclysm::Scene plain = must(cadaclysm::open(ball), "open box-union-sphere.3dm");
    cadaclysm::OpenOptions healed_options;
    healed_options.heal = R"([{"op": "recognize", "tolerance": 1e-6}])";
    cadaclysm::Scene healed = must(cadaclysm::open(ball, healed_options), "open box-union-sphere.3dm, healed");
    std::optional<std::size_t> p0 = planes_to_take(plain);
    std::optional<std::size_t> p1 = planes_to_take(healed);
    check(p0 && p1, "box-union-sphere.3dm has a body");
    if (p0 && p1) {
        check(*p0 == 6, "unhealed: " + std::to_string(*p0) + " planes to take, not 6");
        check(*p1 == 0, "healed: " + std::to_string(*p1) + " planes to take, not 0");
    }
    cadaclysm::OpenOptions bad;
    bad.heal = R"([{"op": "shine"}])";
    Result<cadaclysm::Scene> refused_open = cadaclysm::open(ball, bad);
    check(!refused_open.ok() && refused_open.error().message.find("heal: step 0: no operator `shine`") != std::string::npos,
          "an unknown operator fails the open: " + (refused_open.ok() ? std::string("opened") : refused_open.error().message));
    ++reader_ran;
}

static double rounded(double v) { return std::round(v * 1000.0) / 1000.0; }

static void a_scaled_placement_is_baked_into_the_geometry() {
    if (fixtures.empty()) return;
    std::string sat_path = fixtures + "/block-instances.sat";
    std::string dm_path = fixtures + "/block-instances.3dm";
    if (!std::filesystem::exists(sat_path) || !std::filesystem::exists(dm_path)) {
        std::printf("shape_custom: block-instances.3dm/.sat not to hand, SKIPPED\n");
        return;
    }
    std::vector<bs::Solid> sat = must(bs::Solid::open_all(sat_path), "open_all block-instances.sat");
    std::vector<bs::Solid> solids = must(bs::Solid::open_all(dm_path), "open_all block-instances.3dm");
    check(solids.size() == 4, "four bodies, not " + std::to_string(solids.size()));
    std::vector<double> want, got;
    for (const bs::Solid& s : sat) want.push_back(rounded(must(s.mass(), "mass").volume));
    for (const bs::Solid& s : solids) got.push_back(rounded(must(s.mass(), "mass").volume));
    std::sort(want.begin(), want.end());
    std::sort(got.begin(), got.end());
    check(got == want, "the 3dm's volumes are the sat's");
    for (const bs::Solid& s : solids) {
        std::pair<bs::Vec3, bs::Vec3> b = must(s.bounds(), "bounds");
        bool any = false;
        for (const bs::Solid& t : sat) {
            std::pair<bs::Vec3, bs::Vec3> c = must(t.bounds(), "bounds");
            bool same = true;
            for (int i = 0; i < 3; ++i) same = same && near(b.first[i], c.first[i], 1e-3) && near(b.second[i], c.second[i], 1e-3);
            any = any || same;
        }
        check(any, "a 3dm body lies where a sat body does");
    }
    ++reader_ran;
}

int main(int argc, char** argv) {
    if (argc > 1 && std::string(argv[1]) != "-") {
        if (std::filesystem::exists(std::string(argv[1]) + "/box-union-sphere.3dm")) fixtures = argv[1];
        else std::printf("shape_custom: %s holds no box-union-sphere.3dm, reader checks SKIPPED\n", argv[1]);
    } else {
        std::printf("shape_custom: no fixtures folder given, reader checks SKIPPED\n");
    }
    if (argc > 2) {
        Result<void> loaded = bs::license(argv[2]);
        if (!loaded) {
            std::fprintf(stderr, "FAIL: license: %s\n", loaded.error().message.c_str());
            return 1;
        }
    }
    struct Test {
        const char* name;
        void (*run)();
    };
    const Test tests[] = {
        {"a_sphere_as_nurbs_restricted_to_c1", a_sphere_as_nurbs_restricted_to_c1},
        {"quadrics_spun_and_recognized_back", quadrics_spun_and_recognized_back},
        {"a_pipeline_runs_in_order_and_refuses_by_step", a_pipeline_runs_in_order_and_refuses_by_step},
        {"a_scaled_placement_purged", a_scaled_placement_purged},
        {"an_assembly_expands_compounds_and_rescales", an_assembly_expands_compounds_and_rescales},
        {"heal_on_open_runs_the_pipeline", heal_on_open_runs_the_pipeline},
        {"a_scaled_placement_is_baked_into_the_geometry", a_scaled_placement_is_baked_into_the_geometry},
    };
    for (const Test& t : tests) {
        int before = failures;
        t.run();
        std::printf("%s %s\n", failures == before ? "ok  " : "FAIL", t.name);
    }
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("shape_custom: ok (reader %s)\n", reader_ran == 2 ? "ran" : "SKIPPED");
    return 0;
}
