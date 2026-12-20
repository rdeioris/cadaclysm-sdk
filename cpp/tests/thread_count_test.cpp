// The kernel's thread count, at parity with the Python reference's thread-count tests:
// set_thread_count / thread_count read back what was set, and the same model built on one
// thread and on every core has the same checksum and volume. Needs the kernel library; the exit
// code is the verdict.
//
//     cadaclysm_thread_count_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <utility>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Solid;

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
        bs::set_thread_count(0);
        std::exit(1);
    }
    return std::move(r).value();
}

// A cuboid joined with a sphere, then cut by a cylinder: a boolean the kernel spreads over threads.
static Solid model() {
    Solid box = must(Solid::cuboid(10, 10, 10), "cuboid");
    Solid ball = must(must(Solid::sphere(6), "sphere").translate(5, 5, 10), "translate sphere");
    Solid pin = must(must(Solid::cylinder(2, 30), "cylinder").translate(5, 5, -5), "translate cylinder");
    return must(must(box.join(ball), "join").cut(pin), "cut");
}

int main(int argc, char** argv) {
    if (argc > 1) {
        Result<void> loaded = bs::license(argv[1]);
        if (!loaded) {
            std::fprintf(stderr, "FAIL: license: %s\n", loaded.error().message.c_str());
            return 1;
        }
    }
    bs::set_thread_count(1);
    check(bs::thread_count() == 1, "set_thread_count(1) reads " + std::to_string(bs::thread_count()));
    Solid one = model();
    const std::uint64_t one_sum = one.checksum();
    const double one_volume = must(one.mass(), "mass on one thread").volume;
    bs::set_thread_count(3);
    check(bs::thread_count() == 3, "set_thread_count(3) reads " + std::to_string(bs::thread_count()));
    bs::set_thread_count(0);
    check(bs::thread_count() >= 1, "set_thread_count(0) reads " + std::to_string(bs::thread_count()));
    Solid every = model();
    check(every.checksum() == one_sum, "the checksum on every core differs from one thread's");
    const double every_volume = must(every.mass(), "mass on every core").volume;
    check(every_volume == one_volume, "the volume on every core " + std::to_string(every_volume) + " differs from one thread's "
        + std::to_string(one_volume));
    bs::set_thread_count(0);
    if (failures) {
        std::fprintf(stderr, "%d check(s) failed\n", failures);
        return 1;
    }
    std::printf("thread count: ok\n");
    return 0;
}
