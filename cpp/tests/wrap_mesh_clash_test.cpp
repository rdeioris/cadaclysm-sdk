// wrap(), Solid::wrapped and mesh_clash() -- at parity with the Python reference's wrap and mesh
// clash tests in test_cadaclysm_blacksmith.py, trimmed to what proves the marshalling: the
// solids and planes passed, every MeshClash field read, the two sets, `allowed`, and each
// refusal's prefix. The kernel's own correctness is the kernel's tests' job. Needs the kernel
// library; the exit code is the verdict.
//
//     cadaclysm_wrap_mesh_clash_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <functional>
#include <optional>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Vec3;

static int failures = 0;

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

static bool within(double a, double b, double tolerance) { return std::fabs(a - b) <= tolerance; }

// The call must have returned an error whose text starts with `prefix`.
template <class T>
static void refused(const Result<T>& r, const std::string& prefix, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& got = r.error().message;
    check(got.compare(0, prefix.size(), prefix) == 0, what + ": refused with \"" + got + "\", wanted it to start \"" + prefix + "\"");
}

static void volume_is(const Result<bs::Solid>& s, double want, const std::string& what) {
    if (!s) {
        check(false, what + ": " + s.error().message);
        return;
    }
    bs::Mass mass = must(s.value().mass(), "mass");
    check(within(mass.volume, want, 1e-9), what + ": volume " + std::to_string(mass.volume) + ", wanted " + std::to_string(want));
}

static void wrap_hulls_bodies_offset_and_split() {
    bs::Solid a = must(bs::Solid::cuboid(1, 1, 1), "cuboid");
    bs::Solid b = must(a.translate(3, 0, 0), "translate");
    volume_is(bs::wrap({a, b}), 4.0, "wrap([a, b])");
    volume_is(bs::wrap({a, b}, 0.5), 20.0, "wrap([a, b], 0.5)");
    volume_is(a.wrapped(0.5), 8.0, "a.wrapped(0.5)");

    bs::Solid bar_x = must(must(bs::Solid::cuboid(3, 1, 1), "cuboid").translate(1.5, 0.5, 0.5), "translate");
    bs::Solid bar_y = must(must(bs::Solid::cuboid(1, 2, 1), "cuboid").translate(0.5, 2, 0.5), "translate");
    volume_is(bs::wrap({bar_x, bar_y}), 7.0, "wrap of the L");
    volume_is(bs::wrap({bar_x, bar_y}, 0.0, std::nullopt, {{Vec3{0, 1, 0}, Vec3{0, 1, 0}}}), 5.0, "wrap of the L split at y = 1");

    refused(bs::wrap({}), "wrap: no bodies", "wrap of nothing");
    refused(bs::wrap({a}, -1), "wrap: offset -1", "a negative offset");
}

static bs::TriangleMesh box(const Vec3& lo, const Vec3& hi) {
    std::vector<Vec3> points;
    for (int i = 0; i < 8; ++i) points.push_back(Vec3{(i & 1) ? hi[0] : lo[0], (i & 2) ? hi[1] : lo[1], (i & 4) ? hi[2] : lo[2]});
    const std::vector<std::array<std::uint32_t, 3>> triangles = {{0, 2, 1}, {1, 2, 3}, {4, 5, 6}, {5, 7, 6}, {0, 1, 4}, {1, 5, 4},
                                                                 {2, 6, 3}, {3, 6, 7}, {0, 4, 2}, {2, 4, 6}, {1, 3, 5}, {3, 7, 5}};
    return must(bs::TriangleMesh::make(points, triangles), "mesh");
}

static void mesh_clash_reads_every_field() {
    bs::TriangleMesh m0 = box({0, 0, 0}, {1, 1, 1});
    bs::TriangleMesh m1 = box({0.5, 0.5, 0.5}, {1.5, 1.5, 1.5});
    std::vector<bs::MeshClash> rows = must(bs::mesh_clash({m0, m1}), "mesh_clash");
    check(rows.size() == 1, "two overlapping boxes: " + std::to_string(rows.size()) + " rows");
    if (rows.size() == 1) {
        const bs::MeshClash& r = rows[0];
        check(r.a == 0 && r.b == 1 && r.kind == "penetrating", "the overlap row reads " + std::to_string(r.a) + ", " + std::to_string(r.b) + ", " + r.kind);
        check(within(r.depth, 0.5, 1e-12), "the overlap's depth is " + std::to_string(r.depth));
        check(r.crossings > 0, "the overlap crosses no triangles");
    }

    bs::TriangleMesh near = box({1.2, 0, 0}, {2.2, 1, 1});
    std::vector<std::reference_wrapper<const bs::TriangleMesh>> others{std::cref(near)};
    rows = must(bs::mesh_clash({m0}, others, 0.5), "mesh_clash two sets");
    check(rows.size() == 1, "within the clearance: " + std::to_string(rows.size()) + " rows");
    if (rows.size() == 1) {
        const bs::MeshClash& r = rows[0];
        check(r.a == 0 && r.b == 0 && r.kind == "too_close", "the near row reads " + std::to_string(r.a) + ", " + std::to_string(r.b) + ", " + r.kind);
        check(within(r.distance, 0.2, 1e-12), "the gap is " + std::to_string(r.distance));
        check(within(r.on_a[0], 1.0, 1e-12) && within(r.on_b[0], 1.2, 1e-12),
              "the closest pair's x are " + std::to_string(r.on_a[0]) + ", " + std::to_string(r.on_b[0]));
        check(r.triangle_a.has_value(), "the near row has no triangle on a");
    }
    check(must(bs::mesh_clash({m0}, others, 0.1), "mesh_clash small clearance").empty(), "outside a 0.1 clearance is not empty");
    check(must(bs::mesh_clash({m0, m1}, std::nullopt, 0.0, std::nullopt, {{0, 1}}), "mesh_clash allowed").empty(),
          "an allowed pair is still reported");

    bs::TriangleMesh outer = box({0, 0, 0}, {4, 4, 4});
    bs::TriangleMesh inner = box({1, 1, 1}, {2, 2, 2});
    rows = must(bs::mesh_clash({outer, inner}), "mesh_clash containment");
    check(rows.size() == 1, "containment: " + std::to_string(rows.size()) + " rows");
    if (rows.size() == 1) {
        const bs::MeshClash& r = rows[0];
        check(r.kind == "penetrating" && r.crossings == 0 && within(r.depth, 2.0, 1e-12),
              "containment reads " + r.kind + ", crossings " + std::to_string(r.crossings) + ", depth " + std::to_string(r.depth));
    }

    refused(bs::mesh_clash({}), "triangle_mesh_clash: an empty set", "an empty set");
    refused(bs::mesh_clash({m0, m1}, std::nullopt, -1), "triangle_mesh_clash: clearance -1", "a negative clearance");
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
        void (*run)();
    };
    const Test tests[] = {
        {"wrap_hulls_bodies_offset_and_split", wrap_hulls_bodies_offset_and_split},
        {"mesh_clash_reads_every_field", mesh_clash_reads_every_field},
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
    std::printf("wrap_mesh_clash: ok\n");
    return 0;
}
