// Content checksums and memory estimates (Rhino's DataCRC and MemoryEstimate) on Solid,
// NurbsCurve, NurbsSurface and TriangleMesh, at parity with the Python reference's checksum
// tests: the two cross-language pins as 16 lowercase hex digits, equal for the same input,
// different after an edit, and a bigger model estimated bigger. Needs the kernel library; the
// exit code is the verdict.
//
//     cadaclysm_checksum_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cinttypes>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::NurbsCurve;
using bs::NurbsSurface;
using bs::Solid;
using bs::TriangleMesh;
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

static std::string hex(std::uint64_t c) {
    char out[17];
    std::snprintf(out, sizeof out, "%016" PRIx64, c);
    return out;
}

static void solids() {
    Solid box = must(Solid::cuboid(10, 20, 30), "cuboid");
    const std::uint64_t sum = box.checksum();
    check(hex(sum) == "415cebe0585515b8", "cuboid(10, 20, 30) checksum " + hex(sum) + ", pinned 415cebe0585515b8");
    check(must(Solid::cuboid(10, 20, 30), "second cuboid").checksum() == sum, "a second cuboid has the same checksum");
    check(must(box.translate(0, 0, 1e-9), "translate").checksum() != sum, "a cuboid moved 1e-9 has another checksum");
    check(box.memory_estimate() > 0, "a cuboid's memory estimate is positive");
}

static void meshes() {
    TriangleMesh tet = must(TriangleMesh::make({{0, 0, 0}, {1, 0, 0}, {0, 1, 0}, {0, 0, 1}}, {{0, 2, 1}, {0, 1, 3}, {0, 3, 2}, {1, 2, 3}}),
                            "tetrahedron");
    const std::uint64_t sum = must(tet.checksum(), "mesh checksum");
    check(hex(sum) == "25f336327969b5b8", "tetrahedron checksum " + hex(sum) + ", pinned 25f336327969b5b8");
    check(must(tet.memory_estimate(), "mesh memory estimate") > 0, "a mesh's memory estimate is positive");
    tet.close();
    check(!tet.checksum(), "a closed mesh's checksum is refused");
}

static void curves() {
    std::vector<Vec3> pts, moved;
    for (int i = 0; i < 40; ++i) {
        pts.push_back({double(i), std::sin(double(i)), 0});
        moved.push_back({double(i), std::sin(double(i)), i == 7 ? 0.5 : 0});
    }
    NurbsCurve line = must(NurbsCurve::make({{0, 0, 0}, {1, 0, 0}}, 1), "line");
    NurbsCurve curve = must(NurbsCurve::make(pts, 3), "curve");
    check(must(NurbsCurve::make(pts, 3), "same curve").checksum() == curve.checksum(), "the same curve has the same checksum");
    check(must(NurbsCurve::make(moved, 3), "moved curve").checksum() != curve.checksum(), "a moved point changes the curve's checksum");
    check(line.memory_estimate() > 0, "a line's memory estimate is positive");
    check(curve.memory_estimate() > line.memory_estimate(), "40 points outweigh 2");
}

static void surfaces() {
    const std::vector<Vec3> net{{0, 0, 0}, {0, 1, 0}, {1, 0, 0}, {1, 1, 0}};
    NurbsSurface surface = must(NurbsSurface::make(net, {2, 2}, 1, 1), "surface");
    const std::uint64_t sum = must(surface.checksum(), "surface checksum");
    check(must(must(NurbsSurface::make(net, {2, 2}, 1, 1), "same surface").checksum(), "same checksum") == sum,
          "the same surface has the same checksum");
    check(must(must(NurbsSurface::make({{0, 0, 0}, {0, 1, 0}, {1, 0, 0}, {1, 1, 0.25}}, {2, 2}, 1, 1), "moved surface").checksum(),
               "moved checksum") != sum,
          "a moved point changes the surface's checksum");
    check(must(surface.memory_estimate(), "surface memory estimate") > 0, "a surface's memory estimate is positive");
}

int main(int argc, char** argv) {
    if (argc > 1) {
        Result<void> loaded = bs::license(argv[1]);
        if (!loaded) {
            std::fprintf(stderr, "FAIL: license: %s\n", loaded.error().message.c_str());
            return 1;
        }
    }
    solids();
    meshes();
    curves();
    surfaces();
    if (failures) {
        std::fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    std::printf("checksum: ok\n");
    return 0;
}
