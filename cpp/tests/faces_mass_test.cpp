// A face set's and an edge set's mass properties -- Solid::faces_mass with the AreaMass record and
// Solid::edges_mass with LengthMass -- at parity with the Python reference's "faces_mass" tests in
// test_cadaclysm_blacksmith.py: a radius 5, height 8 cylinder's wall as a thin shell and its two
// rims as a wire, every figure a closed form written out here. The kernel's own correctness is the
// kernel's tests' job. Needs the kernel library and a license; the exit code is the verdict.
//
//     cadaclysm_faces_mass_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Solid;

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

template <class T>
static T must(Result<T> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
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

// `got` within `rel` of `want`, relatively.
static void near(double got, double want, double rel, const std::string& what) {
    check(std::fabs(got - want) <= rel * std::fabs(want), what + " " + num(got) + ", not " + num(want));
}

// 1: faces_mass_reads_a_cylinder_wall_and_its_rims
static Result<void> faces_mass_reads_a_cylinder_wall_and_its_rims() {
    Solid can = must(Solid::cylinder(5, 8), "cylinder");
    std::vector<std::uint32_t> wall;
    for (std::uint32_t f = 0; f < can.face_count(); ++f) {
        if (std::fabs(must(can.face_area(f, 1e-12), "face_area").area - 80 * PI) < 1e-6) wall.push_back(f);
    }
    check(wall.size() == 1, "one wall face, not " + std::to_string(wall.size()));
    bs::AreaMass shell = must(can.faces_mass(wall, 1e-9), "faces_mass");
    check(shell.accuracy_met, "the wall's shell meets its accuracy");
    near(shell.area, 80 * PI, 1e-9, "wall area");
    const double side = 80 * PI * (12.5 + 64.0 / 12);
    near(shell.principal_moments[0], side, 1e-8, "wall moment 0");
    near(shell.principal_moments[1], side, 1e-8, "wall moment 1");
    near(shell.principal_moments[2], 80 * PI * 25, 1e-8, "wall moment 2");
    near(shell.radii[2], 5, 1e-8, "wall radius of gyration 2");

    std::vector<bs::Edge> rims;
    for (const bs::Edge& e : must(can.edge_rows(), "edges")) {
        if (std::fabs(must(can.edge_length(e.index, 1e-12), "edge_length").length - 10 * PI) < 1e-6) rims.push_back(e);
    }
    check(rims.size() == 2, "two rims, not " + std::to_string(rims.size()));
    bs::LengthMass wire = must(can.edges_mass(rims, 1e-9), "edges_mass");
    near(wire.length, 20 * PI, 1e-9, "rim length");
    near(wire.principal_moments[0], 20 * PI * 25, 1e-9, "rim moment 0");
    near(wire.principal_moments[1], 20 * PI * 28.5, 1e-9, "rim moment 1");
    near(wire.principal_moments[2], 20 * PI * 28.5, 1e-9, "rim moment 2");

    refused(can.faces_mass({}), "faces_mass: no faces to measure", "faces_mass of no faces");
    refused(can.faces_mass({0, 0}), "faces_mass: face 0 named twice", "faces_mass of face 0 twice");
    refused(can.edges_mass(std::vector<std::uint32_t>{99}), "edges_mass: edge 99 of ", "edges_mass of edge 99");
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
        {"faces_mass_reads_a_cylinder_wall_and_its_rims", faces_mass_reads_a_cylinder_wall_and_its_rims},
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
    std::printf("faces_mass: ok\n");
    return 0;
}
