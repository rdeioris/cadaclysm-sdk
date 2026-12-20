// evaluate_part -- a part document evaluated as a part in one call -- at parity with the Rust
// SDK's tests/part.rs and the Python reference's evaluate_part: the bodies with their solids and
// the rest as JSON; a configuration, params laid over and read back; the refusals in the kernel's
// words. Needs the kernel library; the exit code is the verdict.
//
//     cadaclysm_part_evaluate_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cmath>
#include <cstdio>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;

static int failures = 0;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

static const char* const CABINET = R"cab({"format": "cadaclysm-blacksmith", "version": 7, "units": "mm", "params": {"w": 600, "n": 3, "finish": "grey"},
  "nodes": [
    {"id": "case", "kind": "solid.cuboid", "x": "=w", "y": 400, "z": 20, "anchor": "base"},
    {"id": "shelf", "kind": "solid.cuboid", "x": "=w - 40", "y": 380, "z": 5, "anchor": "base", "at": "=zip(range(n) * 0, range(n) * 0, 100 + range(n) * 200)"},
    {"id": "door", "kind": "solid.cuboid", "x": "=w", "y": 10, "z": 800, "anchor": "base", "at": [0, -205, 0]},
    {"id": "case_body", "kind": "part.body", "body": "='case|' + finish", "solids": ["case", "shelf"]},
    {"id": "door_body", "kind": "part.body", "body": "door|white", "solids": ["door"]},
    {"id": "hinge", "kind": "frame.xy", "origin": ["=w / 2", -210, 0]},
    {"id": "j", "kind": "part.joint", "joint": "door", "type": "revolute", "parent": "case_body", "child": "door_body", "frame": "hinge", "range": ["0 deg", "100 deg"]},
    {"id": "top", "kind": "frame.xy", "origin": [0, 0, 20]},
    {"id": "ports", "kind": "part.connector", "connector": "ports", "type": "power", "body": "case_body", "frames": ["top"], "depth": 0, "length": 0}
  ],
  "configurations": [{"name": "frame only", "params": {}, "suppressed": {"door": true, "door_body": true, "j": true}}],
  "meta": {"dc": {"name": "Cabinet {w}"}},
  "commits": [{"id": "c0", "parents": [], "ops": [], "inverses": []}], "branches": {"main": "c0"}, "branch": "main", "head": "c0"})cab";

using Shape = std::vector<std::pair<std::string, std::size_t>>;

static Shape shape(const bs::PartEvaluation& e) {
    Shape out;
    for (const bs::PartBody& b : e.bodies) out.emplace_back(b.name, b.solids.size());
    return out;
}

static std::string shown(const Shape& s) {
    std::string out;
    for (const auto& [name, n] : s) out += (out.empty() ? "" : ", ") + name + " x" + std::to_string(n);
    return out;
}

static bool contains(const std::string& s, const std::string& part) { return s.find(part) != std::string::npos; }

// 1
static Result<void> bodies_with_their_solids_and_the_rest_as_json() {
    CADACLYSM_TRY(e, bs::evaluate_part(CABINET));
    Shape want{{"case|grey", 4}, {"door|white", 1}};
    check(shape(e) == want, "bodies: " + shown(shape(e)));
    if (e.bodies.size() == 2 && e.bodies[1].solids.size() == 1) {
        CADACLYSM_TRY(box, e.bodies[1].solids[0].bounds());
        check(std::fabs(box.second[2] - box.first[2] - 800.0) < 1e-3, "the door is 800 tall");
    }
    check(contains(e.json, R"("connectors": [{"name": "ports", "frame": [0, 0, 20, 1, 0, 0, 0, 1, 0, 0, 0, 1]}])"), "connectors: " + e.json);
    check(contains(e.json, R"("joints": [{"child": "door|white", "type": "revolute", "frame": [300, -210, 0, )"), "joints: " + e.json);
    const std::string tail = R"("params": {}, "meta": {"dc": {"name": "Cabinet {w}"}}, "errors": []})";
    check(e.json.size() >= tail.size() && e.json.compare(e.json.size() - tail.size(), tail.size(), tail) == 0, "tail: " + e.json);
    return {};
}

// 2
static Result<void> configuration_params_and_read_back() {
    CADACLYSM_TRY(e, bs::evaluate_part(CABINET, "frame only", R"({"w": 800, "n": 5, "finish": "='black'"})", {"w", "finish"}));
    Shape want{{"case|black", 6}};
    check(shape(e) == want, "bodies: " + shown(shape(e)));
    check(contains(e.json, R"("joints": [], "params": {"w": 800, "finish": "black"})"), "params: " + e.json);
    return {};
}

// 3
static Result<void> refusals_in_the_kernels_words() {
    auto huge = bs::evaluate_part(CABINET, "huge");
    check(!huge && huge.error().message.rfind("part_evaluate: ", 0) == 0, "unknown configuration: " + (huge ? std::string("ok") : huge.error().message));
    auto list = bs::evaluate_part(CABINET, std::nullopt, "[1]");
    check(!list && list.error().message == "part_evaluate: params: not a JSON object", "params a list: " + (list ? std::string("ok") : list.error().message));
    auto nope = bs::evaluate_part(CABINET, std::nullopt, std::nullopt, {"nope"});
    check(!nope && contains(nope.error().message, "`nope` is not a param"), "unknown read: " + (nope ? std::string("ok") : nope.error().message));
    return {};
}

int main(int argc, char** argv) {
    if (argc > 1) {
        Result<void> loaded = bs::license(argv[1]);
        if (!loaded) {
            std::fprintf(stderr, "FAIL: license: %s\n", loaded.error().message.c_str());
            return 1;
        }
    }
    struct Test {
        const char* name;
        Result<void> (*run)();
    };
    const Test tests[] = {
        {"bodies_with_their_solids_and_the_rest_as_json", bodies_with_their_solids_and_the_rest_as_json},
        {"configuration_params_and_read_back", configuration_params_and_read_back},
        {"refusals_in_the_kernels_words", refusals_in_the_kernels_words},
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
    std::printf("part_evaluate: ok\n");
    return 0;
}
