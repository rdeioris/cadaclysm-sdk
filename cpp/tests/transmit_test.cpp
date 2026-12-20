// A transmit file opened by path: the one node it draws, with its name, its colour and its
// triangles, from the committed named-box.x_b.
//
//     cadaclysm_transmit_test named-box.x_b      ("-" skips: no crates/ tree)
#include <array>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <optional>
#include <string>
#include <vector>

#include <cadaclysm/cadaclysm.hpp>

using cadaclysm::Result;

static int failures = 0;

#define CHECK(condition, ...)              \
    do {                                   \
        if (!(condition)) {                \
            std::printf("FAIL: ");         \
            std::printf(__VA_ARGS__);      \
            std::printf("\n");             \
            ++failures;                    \
        }                                  \
    } while (0)

static Result<int> run(const std::string& path) {
    CADACLYSM_TRY(scene, cadaclysm::open(path));
    std::vector<cadaclysm::Node> drawn;
    for (const cadaclysm::Node& node : scene.nodes()) {
        if (node.can_mesh()) drawn.push_back(node);
    }
    CHECK(drawn.size() == 1, "the box draws %zu nodes, not 1", drawn.size());
    if (drawn.size() != 1) return 1;
    const cadaclysm::Node& node = drawn[0];
    // "Tr", U+00E4 as UTF-8, "ger": the literal is cut so the escape cannot swallow the g.
    CHECK(node.name() == std::string("Tr\xc3\xa4"
                                     "ger"),
          "name \"%s\"", node.name().c_str());
    std::optional<std::array<float, 4>> rgba = node.colour();
    CHECK(rgba.has_value(), "the box is painted");
    if (rgba) {
        const float want[4] = {0.2f, 0.4f, 0.6f, 1.0f};
        for (int i = 0; i < 4; ++i) {
            CHECK(std::fabs((*rgba)[i] - want[i]) < 1e-6f, "colour[%d] = %g, not %g", i, (*rgba)[i], want[i]);
        }
    }
    CHECK(node.mesh().triangle_count() > 0, "no triangles");
    return failures == 0 ? 0 : 1;
}

int main(int argc, char** argv) {
    if (argc < 2 || std::strcmp(argv[1], "-") == 0) {
        std::puts("skipped: no transmit-file fixture");
        return 0;
    }
    Result<int> outcome = run(argv[1]);
    if (!outcome) {
        std::fprintf(stderr, "FAIL: %s\n", outcome.error().message.c_str());
        return 1;
    }
    return *outcome;
}
