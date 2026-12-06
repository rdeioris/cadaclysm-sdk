// Shell with a thickness per face -- Solid::shell_varied -- at parity with the Python reference's
// shell_varied test in test_cadaclysm_blacksmith.py: a 20 x 20 x 10 block opened at the top, its
// floor 4 thick and every other wall 2 (volume 4000 - 16*16*6), and the refusals of an open face
// given a wall and of faces and thicknesses of different lengths. Needs the kernel library and a
// license; the exit code is the verdict.
//
//     cadaclysm_shell_varied_test [cadaclysm.lic]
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

// The call must have been refused with a message containing `part`.
template <class T>
static void refused(const Result<T>& r, const std::string& part, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& got = r.error().message;
    check(got.find(part) != std::string::npos, what + ": refused with \"" + got + "\", wanted \"..." + part + "...\"");
}

static double volume_of(const Solid& s) { return must(s.mass(), "mass").volume; }

// 1: shell_varied_gives_the_floor_its_own_wall
static Result<void> shell_varied_gives_the_floor_its_own_wall() {
    Solid block = must(Solid::cuboid(20, 20, 10), "cuboid");
    const bs::Dir down{0.0, 0.0, -1.0};
    std::uint32_t top = must(block.faces().facing(bs::Z).one(), "top");
    std::uint32_t floor = must(block.faces().facing(down).one(), "floor");

    Solid tray = must(block.shell_varied(2.0, {top}, {floor}, {4.0}), "shell_varied");
    const double want = 4000.0 - 16 * 16 * 6;
    check(std::fabs(volume_of(tray) - want) <= 0.002 * want, "tray volume " + num(volume_of(tray)) + ", not " + num(want));
    Solid by_query = must(block.shell_varied(2.0, block.faces().facing(bs::Z), block.faces().facing(down), {4.0}),
                          "shell_varied by queries");
    check(std::fabs(volume_of(by_query) - volume_of(tray)) < 1e-6, "shell_varied: a query and its ids");

    refused(block.shell_varied(2.0, {top}, {top}, {3.0}), "an open face has no wall", "shell_varied of an open face");
    refused(block.shell_varied(2.0, {top}, {floor}, {4.0, 5.0}), "thicknesses", "shell_varied of 1 face and 2 thicknesses");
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
        {"shell_varied_gives_the_floor_its_own_wall", shell_varied_gives_the_floor_its_own_wall},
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
    std::printf("shell_varied: ok\n");
    return 0;
}
