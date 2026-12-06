// Modelling extras -- Solid::flip, chamfer_two_distances and chamfer_angle, reset_tolerances and
// is_tolerant, boolean_many over lists and minimal_box -- at parity with the Python reference's
// tests, every figure computed by hand: a 2-cube turned inside out, a 10-cube with one edge
// bevelled, a plate drilled by four pegs at once, four unit cubes in a row, a rotated 6 x 4 x 2
// block. The kernel's own correctness is the kernel's tests' job. Needs the kernel library and a
// license; the exit code is the verdict.
//
//     cadaclysm_modelling_extras_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cmath>
#include <cstdint>
#include <cstdio>
#include <limits>
#include <string>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::BooleanManyOp;
using bs::Solid;

static int failures = 0;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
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

static bool near(double a, double b, double tol) { return std::fabs(a - b) <= tol; }

static Result<double> volume(const Solid& s) {
    CADACLYSM_TRY(m, s.mass());
    return m.volume;
}

static Result<void> flip() {
    CADACLYSM_TRY(cube, Solid::cuboid(2, 2, 2));
    CADACLYSM_TRY(flipped, cube.flip());
    CADACLYSM_TRY(fm, flipped.mass());
    check(fm.inverted, "a cube turned inside out measures inverted");
    CADACLYSM_TRY(back, flipped.flip());
    CADACLYSM_TRY(bm, back.mass());
    check(near(bm.volume, 8, 1e-9), "flipped twice, volume 8: " + std::to_string(bm.volume));
    check(!bm.inverted, "flipped twice, not inverted");
    refused(cube.flip({9}), "flip: face 9 of 6", "face 9");
    return {};
}

static Result<void> chamfers() {
    CADACLYSM_TRY(c, Solid::cuboid(10, 10, 10));
    CADACLYSM_TRY(edges, c.edge_rows());
    const std::uint32_t face = edges[0].faces[0];
    CADACLYSM_TRY(two, c.chamfer_two_distances({0}, face, 1, 2));
    check(two.face_count() == 7, "two distances: " + std::to_string(two.face_count()) + " faces, not 7");
    CADACLYSM_TRY(v12, volume(two));
    check(near(v12, 990, 1e-6), "two distances (1, 2) volume 990: " + std::to_string(v12));
    CADACLYSM_TRY(other, c.chamfer_two_distances({0}, face, 2, 1));
    CADACLYSM_TRY(v21, volume(other));
    check(near(v21, 990, 1e-6), "two distances (2, 1) volume 990: " + std::to_string(v21));
    CADACLYSM_TRY(angled, c.chamfer_angle({0}, face, 1, std::atan(2.0)));
    CADACLYSM_TRY(va, volume(angled));
    check(near(va, 990, 1e-6), "angle volume 990: " + std::to_string(va));
    refused(c.chamfer_angle({0}, face, 1, 3.0), "chamfer: ", "an angle that never meets the other face");
    return {};
}

static Result<void> tolerances() {
    CADACLYSM_TRY(cube, Solid::cuboid(2, 2, 2));
    CADACLYSM_TRY(fresh, cube.is_tolerant(0));
    check(!fresh, "a fresh cube's edge 0 is not tolerant");
    CADACLYSM_TRY(reset, cube.reset_tolerances());
    CADACLYSM_TRY(after, reset.is_tolerant(0));
    check(!after, "a reset cube's edge 0 is not tolerant");
    refused(cube.is_tolerant(99), "edge_is_tolerant: edge 99 of ", "edge 99");
    return {};
}

static Result<void> booleans_over_lists() {
    CADACLYSM_TRY(plate, Solid::cuboid(10, 10, 1));
    std::vector<Solid> pegs;
    for (double x : {-2.5, 2.5}) {
        for (double y : {-2.5, 2.5}) {
            CADACLYSM_TRY(peg, Solid::cylinder(1, 3));
            CADACLYSM_TRY(moved, peg.translate(x, y, -1.5));
            pegs.push_back(std::move(moved));
        }
    }
    CADACLYSM_TRY(holed, Solid::boolean_many({plate}, bs::Solids(pegs.begin(), pegs.end()), BooleanManyOp::cut, 1e-5));
    check(holed.size() == 1, "cut: " + std::to_string(holed.size()) + " solids, not 1");
    if (!holed.empty()) {
        CADACLYSM_TRY(vh, volume(holed[0]));
        check(near(vh, 100 - 4 * std::acos(-1.0), 1e-6), "cut volume 100 - 4 pi: " + std::to_string(vh));
    }
    std::vector<Solid> cubes;
    for (int i = 0; i < 4; ++i) {
        CADACLYSM_TRY(u, Solid::cuboid(1, 1, 1));
        CADACLYSM_TRY(moved, u.translate(i, 0, 0));
        cubes.push_back(std::move(moved));
    }
    bs::Solids row(cubes.begin(), cubes.end());
    CADACLYSM_TRY(joined, Solid::boolean_many(row, {}, BooleanManyOp::join, 1e-5));
    check(joined.size() == 1, "join: " + std::to_string(joined.size()) + " solids, not 1");
    if (!joined.empty()) {
        CADACLYSM_TRY(vj, volume(joined[0]));
        check(near(vj, 4, 1e-9), "join volume 4: " + std::to_string(vj));
    }
    CADACLYSM_TRY(u, Solid::cuboid(1, 1, 1));
    CADACLYSM_TRY(far, u.translate(50, 50, 50));
    refused(Solid::boolean_many({cubes[0], far}, {cubes[0]}, BooleanManyOp::common, 1e-5), "boolean_many: target 1: ",
            "a common with a far target");
    refused(Solid::boolean_many({}, row, BooleanManyOp::cut), "boolean_many: no targets", "no targets");
    refused(Solid::boolean_many(row, row, static_cast<BooleanManyOp>(3)), "boolean_many: op ", "an op not listed");
    return {};
}

static Result<void> minimal_box() {
    CADACLYSM_TRY(c, Solid::cuboid(6, 4, 2));
    CADACLYSM_TRY(block, c.rotate(bs::AxisLine{bs::Vec3{0, 0, 0}, bs::Vec3{1, 2, 3}}, 0.7));
    CADACLYSM_TRY(m, block.minimal_box(1e-6));
    const double hx = m.half[0], hy = m.half[1], hz = m.half[2];
    const double v = 8 * hx * hy * hz;
    check(std::fabs(v - 48) <= 1e-3 * 48, "minimal box volume 48: " + std::to_string(v));
    check(hx >= hy && hy >= hz, "half extents largest first");
    refused(block.minimal_box(std::numeric_limits<double>::quiet_NaN()), "minimal_box: ", "a NaN accuracy");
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
        {"flip", flip},
        {"chamfers", chamfers},
        {"tolerances", tolerances},
        {"booleans_over_lists", booleans_over_lists},
        {"minimal_box", minimal_box},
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
    std::printf("modelling_extras: ok\n");
    return 0;
}
