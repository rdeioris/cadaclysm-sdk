// Mesh repair -- at parity with the other wrappers' tests: the unit cube missing its top checked
// (one hole of four edges, oriented), its hole filled (closed, volume 1), the filled cube repaired
// (nothing to do), shelled inward by 0.1 (two components, volume 1 - 0.8^3) with no
// self-intersection, smoothed, two crossing triangles' one crossing in closed form, the vertex and
// index arrays read back, and the refusals; and the mesh toolbox (primitives, booleans, editing,
// evaluation, unwrap) at parity with the Python reference's test_mesh_toolbox; and vertex colours from an image
// (test_triangle_mesh_colours_from_an_image). Needs the kernel library and a license; the exit code
// is the verdict.
//
//     cadaclysm_mesh_repair_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Vec3;
using Triangles = std::vector<std::array<std::uint32_t, 3>>;

static int failures = 0;

// The unit cube missing its top: 8 vertices, 10 triangles, wound outward.
static const std::vector<Vec3> CUBE = {Vec3{0, 0, 0}, Vec3{1, 0, 0}, Vec3{1, 1, 0}, Vec3{0, 1, 0},
                                       Vec3{0, 0, 1}, Vec3{1, 0, 1}, Vec3{1, 1, 1}, Vec3{0, 1, 1}};
static const Triangles OPEN_CUBE = {{0, 2, 1}, {0, 3, 2}, {0, 1, 5}, {0, 5, 4}, {3, 7, 6},
                                    {3, 6, 2}, {0, 4, 7}, {0, 7, 3}, {1, 2, 6}, {1, 6, 5}};

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

static bool within(double a, double b, double tolerance) { return std::fabs(a - b) <= tolerance; }

template <class T>
static T must(Result<T> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
}

// The call must have been refused with exactly `want`.
template <class T>
static void refused(const Result<T>& r, const std::string& want, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& got = r.error().message;
    check(got == want, what + ": refused with \"" + got + "\", wanted \"" + want + "\"");
}

// The signed volume the mesh's triangles enclose (the divergence theorem), read back through
// positions() and indices().
static double volume(const bs::TriangleMesh& mesh) {
    std::vector<Vec3> p = must(mesh.positions(), "positions");
    Triangles t = must(mesh.indices(), "indices");
    double v = 0.0;
    for (const std::array<std::uint32_t, 3>& tri : t) {
        const Vec3& a = p[tri[0]];
        const Vec3& b = p[tri[1]];
        const Vec3& c = p[tri[2]];
        v += a[0] * (b[1] * c[2] - b[2] * c[1]) - a[1] * (b[0] * c[2] - b[2] * c[0]) + a[2] * (b[0] * c[1] - b[1] * c[0]);
    }
    return v / 6.0;
}

static bs::TriangleMesh open_cube() { return must(bs::TriangleMesh::make(CUBE, OPEN_CUBE), "open cube"); }

// 1. the open cube's check and its arrays read back as given
static Result<void> the_open_cube_checks() {
    bs::TriangleMesh mesh = open_cube();
    bs::MeshCheck c = must(mesh.check(), "check");
    check(c.vertices == 8 && c.triangles == 10, "8 vertices, 10 triangles");
    check(c.unused_vertices == 0 && c.degenerate_triangles == 0 && c.duplicate_triangles == 0, "no unused, degenerate or duplicate");
    check(c.boundary_edges == 4, std::to_string(c.boundary_edges) + " boundary edges, wanted 4");
    check(c.boundary_loops == 1, std::to_string(c.boundary_loops) + " boundary loops, wanted 1");
    check(c.non_manifold_edges == 0 && c.disoriented_edges == 0 && c.components == 1, "manifold, oriented, one component");
    check(!c.closed && c.oriented, "open and oriented");
    std::vector<Vec3> p = must(mesh.positions(), "positions");
    check(p == CUBE, "positions read back");
    check(must(mesh.indices(), "indices") == OPEN_CUBE, "indices read back");
    return {};
}

// 2. the hole filled: closed, volume 1; the closed cube repaired: nothing to do, 12 triangles
static Result<void> fill_and_repair() {
    bs::TriangleMesh mesh = open_cube();
    bs::HolesFilled filled = must(mesh.holes_filled(), "holes_filled");
    check(filled.filled == 1, std::to_string(filled.filled) + " holes filled, wanted 1");
    bs::MeshCheck c = must(filled.mesh.check(), "check filled");
    check(c.closed && c.oriented && c.boundary_edges == 0, "the filled cube is closed");
    double v = volume(filled.mesh);
    check(within(v, 1.0, 1e-9), "filled volume " + std::to_string(v) + ", wanted 1");
    bs::RepairedMesh repaired = must(filled.mesh.repaired(), "repaired");
    const bs::MeshRepairReport& r = repaired.report;
    check(r.welded_vertices == 0 && r.unused_vertices == 0 && r.degenerate_triangles == 0 && r.duplicate_triangles == 0 &&
              r.flipped_triangles == 0,
          "nothing to repair");
    check(must(filled.mesh.triangle_count(), "count") == 12, "the filled cube has 12 triangles");
    check(must(repaired.mesh.triangle_count(), "count") == 12, "12 triangles repaired");
    check(must(mesh.triangle_count(), "count") == 10, "the input is unchanged");
    return {};
}

// 3. the closed cube shelled inward by 0.1: closed, two components, volume 1 - 0.8^3, no
// self-intersection; smoothed by Taubin
static Result<void> shell_and_smooth() {
    bs::TriangleMesh cube = must(open_cube().holes_filled(), "holes_filled").mesh;
    bs::TriangleMesh shell = must(cube.shelled(0.1, bs::ShellDirection::inside), "shelled");
    bs::MeshCheck c = must(shell.check(), "check shell");
    check(c.closed, "the shell is closed");
    check(c.components == 2, std::to_string(c.components) + " components, wanted 2");
    double v = volume(shell);
    check(within(v, 1.0 - 0.8 * 0.8 * 0.8, 1e-9), "shell volume " + std::to_string(v) + ", wanted 0.488");
    check(must(shell.self_intersections(), "self_intersections").empty(), "the shell does not cross itself");
    bs::TriangleMesh smooth = must(cube.smoothed(2, 0.5, bs::SmoothMethod::taubin, false), "smoothed");
    check(must(smooth.vertex_count(), "count") == must(cube.vertex_count(), "count"), "smoothing keeps the vertices");
    return {};
}

// 4. two crossing triangles: one crossing, 0 and 1, the segment (0.5, 0.5, 0)-(1, 1, 0)
static Result<void> two_crossing_triangles() {
    bs::TriangleMesh mesh = must(bs::TriangleMesh::make({Vec3{0, 0, 0}, Vec3{2, 0, 0}, Vec3{0, 2, 0}, Vec3{0.5, 0.5, -1}, Vec3{0.5, 0.5, 1},
                                                         Vec3{1.5, 1.5, 0}},
                                                        Triangles{{0, 1, 2}, {3, 4, 5}}),
                                 "crossing");
    std::vector<bs::MeshCrossing> x = must(mesh.self_intersections(), "self_intersections");
    check(x.size() == 1, std::to_string(x.size()) + " crossings, wanted 1");
    if (x.size() != 1) return {};
    check(x[0].a == 0 && x[0].b == 1 && !x[0].overlap, "triangles 0 and 1 cross");
    // The segment's ends in either order.
    const Vec3 lo = {0.5, 0.5, 0}, hi = {1, 1, 0};
    bool forward = within(x[0].p[0], lo[0], 1e-9) && within(x[0].p[1], lo[1], 1e-9) && within(x[0].p[2], lo[2], 1e-9) &&
                   within(x[0].q[0], hi[0], 1e-9) && within(x[0].q[1], hi[1], 1e-9) && within(x[0].q[2], hi[2], 1e-9);
    bool backward = within(x[0].q[0], lo[0], 1e-9) && within(x[0].q[1], lo[1], 1e-9) && within(x[0].q[2], lo[2], 1e-9) &&
                    within(x[0].p[0], hi[0], 1e-9) && within(x[0].p[1], hi[1], 1e-9) && within(x[0].p[2], hi[2], 1e-9);
    check(forward || backward, "the crossing segment");
    return {};
}

// 5. the refusals, word for word, and a closed handle
static Result<void> the_refusals() {
    bs::TriangleMesh mesh = open_cube();
    refused(mesh.smoothed(1, 0.5, static_cast<bs::SmoothMethod>(7), true), "triangle_mesh_smooth: method 7 is neither 0 (Laplacian) nor 1 (Taubin)",
            "method 7");
    refused(mesh.shelled(0.0, bs::ShellDirection::inside), "triangle_mesh_shell: thickness is not positive and finite", "thickness 0");
    refused(mesh.repaired(-1.0), "triangle_mesh_repair: weld_tolerance is negative or infinite", "weld -1");
    mesh.close();
    refused(mesh.check(), "triangle_mesh: closed", "a closed mesh");
    refused(mesh.self_intersections(), "triangle_mesh: closed", "a closed mesh");
    return {};
}

// The call must have been refused with a message starting `prefix`.
template <class T>
static void refused_with(const Result<T>& r, const std::string& prefix, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& got = r.error().message;
    check(got.rfind(prefix, 0) == 0, what + ": refused with \"" + got + "\", wanted it to start \"" + prefix + "\"");
}

// The summed area of the mesh's triangles.
static double area(const bs::TriangleMesh& mesh) {
    std::vector<Vec3> p = must(mesh.positions(), "positions");
    double sum = 0.0;
    for (const std::array<std::uint32_t, 3>& tri : must(mesh.indices(), "indices")) {
        const Vec3& a = p[tri[0]];
        const Vec3& b = p[tri[1]];
        const Vec3& c = p[tri[2]];
        const Vec3 u = {b[0] - a[0], b[1] - a[1], b[2] - a[2]};
        const Vec3 v = {c[0] - a[0], c[1] - a[1], c[2] - a[2]};
        const Vec3 x = {u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]};
        sum += std::sqrt(x[0] * x[0] + x[1] * x[1] + x[2] * x[2]) / 2.0;
    }
    return sum;
}

// 6. the mesh toolbox, figures exact
static Result<void> mesh_toolbox() {
    using M = bs::TriangleMesh;
    auto near = [](double got, double want, double tol, const std::string& what) {
        check(within(got, want, tol), what + ": " + std::to_string(got) + ", wanted " + std::to_string(want));
    };
    // 1. booleans and split of two overlapping boxes
    M a = must(M::box({0, 0, 0}, {1, 1, 1}), "box a");
    M b = must(M::box({0.5, 0.5, 0.5}, {1.5, 1.5, 1.5}), "box b");
    near(volume(must(a.union_(b), "union")), 1.875, 1e-9, "union volume");
    near(volume(must(a.difference(b), "difference")), 0.875, 1e-9, "difference volume");
    near(volume(must(a.intersection(b), "intersection")), 0.125, 1e-9, "intersection volume");
    bs::MeshSplit parts = must(a.split(b), "split");
    check(parts.outside && parts.inside, "split: both parts");
    if (parts.outside) near(volume(*parts.outside), 0.875, 1e-9, "split outside");
    if (parts.inside) near(volume(*parts.inside), 0.125, 1e-9, "split inside");
    // 2. boxes apart
    M far = must(M::box({5, 5, 5}, {6, 6, 6}), "box far");
    bs::MeshSplit apart = must(a.split(far), "split apart");
    check(apart.outside && !apart.inside, "split apart: an outside and no inside");
    if (apart.outside) near(volume(*apart.outside), 1.0, 1e-9, "split apart outside");
    refused_with(a.intersection(far), "triangle_mesh_boolean: the result is empty", "intersection apart");
    // 3. containment
    check(must(a.contains({0.5, 0.5, 0.5}), "contains") == "inside", "the box contains its centre");
    check(must(a.contains({1.5, 0.5, 0.5}), "contains") == "outside", "the box does not contain a point beside it");
    // 4. primitives
    std::uint32_t n = must(must(M::ico_sphere({0, 0, 0}, 1, 2), "ico_sphere").triangle_count(), "count");
    check(n == 320, "ico_sphere: " + std::to_string(n) + " triangles");
    n = must(must(M::quad_sphere({0, 0, 0}, 1, 3), "quad_sphere").triangle_count(), "count");
    check(n == 108, "quad_sphere: " + std::to_string(n) + " triangles");
    near(volume(must(M::cylinder({0, 0, 0}, {0, 0, 2}, 1, 8), "cylinder")), 8 * std::sqrt(0.5), 1e-9, "cylinder volume");
    // 5. a square with a square hole
    M region = must(M::from_polylines({Vec3{0, 0, 0}, Vec3{1, 0, 0}, Vec3{1, 1, 0}, Vec3{0, 1, 0}},
                                      {{Vec3{0.25, 0.25, 0}, Vec3{0.25, 0.75, 0}, Vec3{0.75, 0.75, 0}, Vec3{0.75, 0.25, 0}}}),
                    "from_polylines");
    check(must(region.vertex_count(), "count") == 8 && must(region.triangle_count(), "count") == 8, "from_polylines: 8 vertices, 8 triangles");
    near(area(region), 0.75, 1e-12, "from_polylines area");
    // 6. a pipe along a straight line
    bs::NurbsCurve line = must(bs::NurbsCurve::make({Vec3{0, 0, 0}, Vec3{0, 0, 4}}, 1), "line");
    near(volume(must(M::pipe(line, 1, 8), "pipe")), 16 * std::sqrt(0.5), 1e-9, "pipe volume");
    // 7. editing, evaluation and unwrap on a cube
    M cube = must(M::box({0, 0, 0}, {2, 2, 2}), "cube");
    M sub = must(cube.subdivided(1, false), "subdivided");
    check(must(sub.triangle_count(), "count") == 48, "subdivided: 48 triangles");
    near(volume(sub), 8, 1e-9, "subdivided volume");
    check(must(must(cube.unwelded(), "unwelded").vertex_count(), "count") == 36, "unwelded: 36 vertices");
    check(must(cube.collapsed_short_edges(0.1), "collapsed_short_edges").collapsed == 0, "collapsed_short_edges: none");
    check(must(cube.naked_edges_healed(0.1), "naked_edges_healed").healed == 0, "naked_edges_healed: none");
    const Vec3 first = must(cube.positions(), "positions")[must(cube.indices(), "indices")[0][0]];
    check(must(cube.point_at(0, {1, 0, 0}), "point_at") == first, "point_at: triangle 0's first vertex");
    const Vec3 nv = must(cube.normal_at(0, {1, 1, 1}), "normal_at");
    near(std::sqrt(nv[0] * nv[0] + nv[1] * nv[1] + nv[2] * nv[2]), 1, 1e-12, "normal_at length");
    bs::MeshUnwrap u = must(cube.unwrapped(), "unwrapped");
    check(u.chart_count == 6 && u.charts.size() == 12 && u.uvs.size() == 12,
          "unwrapped: " + std::to_string(u.chart_count) + " charts, " + std::to_string(u.charts.size()) + " chart entries");
    for (std::uint32_t c : u.charts) check(c < 6, "unwrapped: chart " + std::to_string(c));
    for (const std::array<bs::Vec2, 3>& tri : u.uvs) {
        for (const bs::Vec2& uv : tri) check(uv[0] >= 0 && uv[0] <= 1 && uv[1] >= 0 && uv[1] <= 1, "unwrapped: a uv outside the unit square");
    }
    // 8. a zero offset is refused
    refused_with(cube.offset(0), "triangle_mesh_offset: ", "offset 0");
    return {};
}

// A PNG of `width` x `height` 8-bit RGB pixels, rows top first, in stored (uncompressed) deflate
// blocks: no imaging library.
static std::vector<std::uint8_t> png(std::uint32_t width, std::uint32_t height, const std::vector<std::uint8_t>& rgb) {
    auto crc32 = [](const std::uint8_t* data, std::size_t n, std::uint32_t c = 0xffffffffu) {
        for (std::size_t i = 0; i < n; ++i) {
            c ^= data[i];
            for (int k = 0; k < 8; ++k) c = (c >> 1) ^ (0xedb88320u & (0u - (c & 1u)));
        }
        return c;
    };
    auto be32 = [](std::vector<std::uint8_t>& out, std::uint32_t v) {
        for (int shift = 24; shift >= 0; shift -= 8) out.push_back(static_cast<std::uint8_t>(v >> shift));
    };
    std::vector<std::uint8_t> raw;  // each row behind filter byte 0
    for (std::uint32_t y = 0; y < height; ++y) {
        raw.push_back(0);
        raw.insert(raw.end(), rgb.begin() + 3 * width * y, rgb.begin() + 3 * width * (y + 1));
    }
    std::vector<std::uint8_t> z = {0x78, 0x01, 0x01};  // zlib header, one final stored block
    const std::uint16_t len = static_cast<std::uint16_t>(raw.size());
    z.insert(z.end(), {static_cast<std::uint8_t>(len), static_cast<std::uint8_t>(len >> 8), static_cast<std::uint8_t>(~len),
                       static_cast<std::uint8_t>(~len >> 8)});
    z.insert(z.end(), raw.begin(), raw.end());
    std::uint32_t a = 1, b = 0;
    for (std::uint8_t byte : raw) {
        a = (a + byte) % 65521;
        b = (b + a) % 65521;
    }
    be32(z, (b << 16) | a);
    std::vector<std::uint8_t> out = {0x89, 'P', 'N', 'G', '\r', '\n', 0x1a, '\n'};
    auto chunk = [&](const char* type, const std::vector<std::uint8_t>& body) {
        be32(out, static_cast<std::uint32_t>(body.size()));
        const std::size_t start = out.size();
        out.insert(out.end(), type, type + 4);
        out.insert(out.end(), body.begin(), body.end());
        be32(out, ~crc32(out.data() + start, out.size() - start));
    };
    std::vector<std::uint8_t> header;
    be32(header, width);
    be32(header, height);
    header.insert(header.end(), {8, 2, 0, 0, 0});  // 8 bits, RGB
    chunk("IHDR", header);
    chunk("IDAT", z);
    chunk("IEND", {});
    return out;
}

// 7. texture coordinates and vertex colours from an image, at parity with the Python reference's
// test_triangle_mesh_colours_from_an_image: a 2 x 2 PNG (top row red, green; bottom row blue,
// white) over the unit square, planar.
static Result<void> colours_from_an_image() {
    using M = bs::TriangleMesh;
    const std::vector<std::uint8_t> image = png(2, 2, {255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 255});
    M sq = must(M::plane({0, 0, 0}, {1, 0, 0}, {0, 1, 0}), "plane");
    const std::vector<Vec3> positions = must(sq.positions(), "positions");
    const std::vector<std::array<std::uint32_t, 3>> indices = must(sq.indices(), "indices");
    const std::vector<std::array<bs::Vec2, 3>> uvs = must(sq.projected_uvs(), "projected_uvs");
    check(uvs.size() == indices.size(), "projected_uvs: one entry a triangle");
    for (std::size_t t = 0; t < uvs.size(); ++t) {
        for (std::size_t k = 0; k < 3; ++k) {
            const Vec3& p = positions[indices[t][k]];
            check(within(uvs[t][k][0], p[0], 1e-12) && within(uvs[t][k][1], p[1], 1e-12), "projected_uvs: a corner's uv is its (x, y)");
        }
    }
    // (x > 0.5, y > 0.5) -> the texel's colour, v = 0 the bottom row.
    auto want = [](bool right, bool up) -> std::array<double, 4> {
        if (!right && !up) return {0, 0, 1, 1};
        if (right && !up) return {1, 1, 1, 1};
        if (!right && up) return {1, 0, 0, 1};
        return {0, 1, 0, 1};
    };
    auto same = [](const std::array<double, 4>& a, const std::array<double, 4>& b) {
        for (int i = 0; i < 4; ++i) {
            if (!within(a[i], b[i], 1e-9)) return false;
        }
        return true;
    };
    const std::vector<std::array<double, 4>> got =
        must(sq.vertex_colours(image, uvs, bs::TextureFilter::nearest, bs::TextureWrap::clamp), "vertex_colours");
    check(got.size() == positions.size(), "vertex_colours: one colour a vertex");
    for (std::size_t i = 0; i < got.size(); ++i) {
        check(same(got[i], want(positions[i][0] > 0.5, positions[i][1] > 0.5)), "vertex_colours: nearest, bottom origin, vertex " + std::to_string(i));
    }
    // Top origin: the rows swap.
    const std::vector<std::array<double, 4>> top =
        must(sq.vertex_colours(image, uvs, bs::TextureFilter::nearest, bs::TextureWrap::clamp, bs::TextureOrigin::top), "vertex_colours top");
    for (std::size_t i = 0; i < top.size(); ++i) {
        check(same(top[i], want(positions[i][0] > 0.5, positions[i][1] <= 0.5)), "vertex_colours: top origin, vertex " + std::to_string(i));
    }
    // One coordinate a vertex: the centre of the image blends all four texels equally.
    const std::vector<bs::Vec2> centre(positions.size(), bs::Vec2{0.5, 0.5});
    for (const std::array<double, 4>& c : must(sq.vertex_colours(image, centre), "vertex_colours per vertex")) {
        check(same(c, {0.5, 0.5, 0.5, 1}), "vertex_colours: the centre blends to (0.5, 0.5, 0.5, 1)");
    }
    const std::vector<std::uint8_t> ply = must(sq.coloured_file(got, "ply-ascii"), "coloured_file");
    check(std::string(ply.begin(), ply.end()).find("property uchar red") != std::string::npos, "coloured_file: a coloured PLY");
    refused_with(sq.projected_uvs(static_cast<bs::UvProjection>(7)), "triangle_mesh_project_uvs: projection 7", "projection 7");
    const std::string junk = "not a png";
    refused_with(sq.vertex_colours(std::vector<std::uint8_t>(junk.begin(), junk.end()), uvs),
                 "triangle_mesh_vertex_colours: the image could not be decoded", "not a png");
    refused_with(sq.coloured_file({got[0]}, "ply"), "triangle_mesh_coloured_file: ", "one colour for four vertices");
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
        {"the_open_cube_checks", the_open_cube_checks},
        {"fill_and_repair", fill_and_repair},
        {"shell_and_smooth", shell_and_smooth},
        {"two_crossing_triangles", two_crossing_triangles},
        {"the_refusals", the_refusals},
        {"mesh_toolbox", mesh_toolbox},
        {"colours_from_an_image", colours_from_an_image},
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
    std::printf("mesh repair: ok\n");
    return 0;
}
