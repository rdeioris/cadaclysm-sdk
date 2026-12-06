// Topology (shells, loops, coedges, flags) and the B-rep builder (faces, edges and wires from
// curves, solids from faces) -- at parity with the Python reference's topology_builder test: a
// plate with a hole, a cylinder's seam, a cone's apex, a plane face with a hole made from curves,
// a cube taken apart and sewn together, wire bodies, and the query steps' JSON. Needs the kernel
// library and a license; the exit code is the verdict.
//
//     cadaclysm_topology_builder_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <algorithm>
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

static int failures = 0;
static const double PI = 3.14159265358979323846;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

static bool within(double a, double b, double tolerance) { return std::fabs(a - b) <= tolerance; }

static bool contains(const std::vector<std::uint32_t>& list, std::uint32_t v) { return std::find(list.begin(), list.end(), v) != list.end(); }

// The call must have been refused with a message containing `want`.
template <class T>
static void refused(const Result<T>& r, const std::string& want, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    check(r.error().message.find(want) != std::string::npos, what + ": refused with \"" + r.error().message + "\", wanted \"" + want + "\"");
}

static Result<bs::NurbsCurve> line(const Vec3& a, const Vec3& b) { return bs::NurbsCurve::make({a, b}, 1); }

// The standard rational quadratic circle of radius `r` about the origin, in the plane z = 0.
static Result<bs::NurbsCurve> circle(double r) {
    const double s = std::sqrt(2.0) / 2.0;
    return bs::NurbsCurve::make({{r, 0, 0}, {r, r, 0}, {0, r, 0}, {-r, r, 0}, {-r, 0, 0}, {-r, -r, 0}, {0, -r, 0}, {r, -r, 0}, {r, 0, 0}}, 2,
                                std::vector<double>{1, s, 1, s, 1, s, 1, s, 1},
                                std::vector<double>{0, 0, 0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1, 1, 1});
}

static Result<void> topology_builder() {
    const Vec3 up = {0, 0, 1};

    // 1. A plate with a hole.
    CADACLYSM_TRY(outline, bs::Profile::rect(10, 6));
    CADACLYSM_TRY(hole, bs::Profile::circle(1));
    CADACLYSM_TRY(holed, outline.with_hole(hole));
    CADACLYSM_TRY(xy, bs::Frame::xy());
    CADACLYSM_TRY(plate, bs::Solid::extrude(holed, xy, 2));
    CADACLYSM_TRY(shells, plate.shells());
    check(shells.size() == 1 && shells[0].kind == "outer" && shells[0].faces.size() == plate.face_count(), "the plate has one outer shell of every face");
    CADACLYSM_TRY(top, plate.faces().planar().max(up).one());
    CADACLYSM_TRY(loops, plate.face_loops(top));
    check(loops.size() == 2, "the top has two loops");
    const bs::Loop* inner = nullptr;
    const bs::Loop* outer = nullptr;
    for (const bs::Loop& l : loops) (l.kind == "inner" ? inner : outer) = &l;
    check(inner != nullptr && outer != nullptr, "one outer and one inner loop");
    if (inner == nullptr || outer == nullptr) return {};
    CADACLYSM_TRY(holes, plate.edges().inner_loops(bs::Query::faces().planar().max(up)).all());
    std::vector<std::uint32_t> inner_edges = inner->edges;
    std::sort(inner_edges.begin(), inner_edges.end());
    check(inner_edges == holes, "the inner loop's edges are the inner_loops query's");
    CADACLYSM_TRY(top_flags, plate.face_flags(top));
    check(top_flags.cap && *top_flags.cap == "end", "the top is the end cap");
    CADACLYSM_TRY(bottom, plate.faces().planar().min(up).one());
    CADACLYSM_TRY(bottom_flags, plate.face_flags(bottom));
    check(bottom_flags.cap && *bottom_flags.cap == "start", "the bottom is the start cap");
    CADACLYSM_TRY(caps, plate.faces().cap("any").all());
    check(caps.size() == 2, "two cap faces");
    CADACLYSM_TRY(top_shell, plate.face_shell(top));
    check(top_shell == 0, "the top is on shell 0");
    const std::size_t n = outer->coedges.size();
    for (std::size_t k = 0; k < n; ++k) {
        const bs::Coedge& c = outer->coedges[k];
        check(c.edge.has_value() && c.trim_type == "mated", "an outer coedge is mated on an edge");
        check(c.end == outer->coedges[(k + 1) % n].start, "consecutive coedges meet");
    }
    const std::uint32_t e = *outer->coedges[0].edge;
    CADACLYSM_TRY(ends, plate.edge_vertices(e));
    check(ends.size() == 2, "an edge has two vertices");
    for (std::uint32_t v : ends) {
        CADACLYSM_TRY(incident, plate.vertex_edges(v));
        check(contains(incident, e), "the vertex's edges hold the edge");
    }
    CADACLYSM_TRY(edge_flags, plate.edge_flags(e));
    check(edge_flags.faces == 2 && !edge_flags.closed && !edge_flags.degenerate, "a top edge borders two faces");

    // 2. A cylinder's side: periodic in u, with a seam.
    CADACLYSM_TRY(cyl, bs::Solid::cylinder(1, 2));
    CADACLYSM_TRY(side, cyl.faces().cylindrical().one());
    CADACLYSM_TRY(side_flags, cyl.face_flags(side));
    check(side_flags.periodic_u && side_flags.period_u && within(*side_flags.period_u, 2 * PI, 1e-12), "the side is periodic in u by 2 pi");
    check(!side_flags.periodic_v && !side_flags.period_v, "and not in v");
    CADACLYSM_TRY(side_loops, cyl.face_loops(side));
    bool seam = false;
    for (const bs::Loop& l : side_loops) {
        for (const bs::Coedge& c : l.coedges) seam = seam || c.trim_type == "seam";
    }
    check(seam, "the side has a seam coedge");

    // 3. A cone's apex.
    CADACLYSM_TRY(cone, bs::Solid::cone(1, 2));
    bool apex = false;
    for (std::uint32_t f = 0; f < cone.face_count(); ++f) {
        CADACLYSM_TRY(cone_loops, cone.face_loops(f));
        for (const bs::Loop& l : cone_loops) {
            for (const bs::Coedge& c : l.coedges) apex = apex || (c.degenerate && c.trim_type == "singular" && !c.edge);
        }
    }
    check(apex, "the cone has a singular coedge");

    // 4. A plane face with a hole, from curves.
    const double nan = std::nan("");
    const std::array<double, 14> plane = {0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, nan, nan};
    CADACLYSM_TRY(l0, line({-2, -1, 0}, {2, -1, 0}));
    CADACLYSM_TRY(l1, line({2, -1, 0}, {2, 1, 0}));
    CADACLYSM_TRY(l2, line({2, 1, 0}, {-2, 1, 0}));
    CADACLYSM_TRY(l3, line({-2, 1, 0}, {-2, -1, 0}));
    CADACLYSM_TRY(ring, circle(0.5));
    std::vector<std::vector<bs::NurbsCurve>> bounds;
    bounds.push_back({l0, l1, l2, l3});
    bounds.push_back({ring});
    CADACLYSM_TRY(face, bs::Solid::face_from_surface(0, plane, bounds));
    check(face.face_count() == 1, "one face");
    CADACLYSM_TRY(area, face.face_area(0));
    check(within(area.area, 8 - PI / 4, 1e-9 * 8), "its area is 8 - pi/4, got " + std::to_string(area.area));

    // 5. A cube taken apart and sewn together.
    CADACLYSM_TRY(box, bs::Solid::cuboid(2, 2, 2));
    std::vector<bs::Solid> pieces;
    for (std::uint32_t f = 0; f < box.face_count(); ++f) {
        CADACLYSM_TRY(box_loops, box.face_loops(f));
        std::vector<std::vector<bs::NurbsCurve>> curves;
        for (const bs::Loop& l : box_loops) {
            std::vector<bs::NurbsCurve> one;
            for (const bs::Coedge& c : l.coedges) {
                CADACLYSM_TRY(curve, box.coedge_curve(f, l.index, c.index));
                one.push_back(std::move(curve));
            }
            curves.push_back(std::move(one));
        }
        CADACLYSM_TRY(piece, bs::Solid::face_from_face(box, f, curves));
        pieces.push_back(std::move(piece));
    }
    bs::Solids sheets(pieces.begin(), pieces.end());
    CADACLYSM_TRY(rebuilt, bs::Solid::solid_from_faces(sheets));
    CADACLYSM_TRY(rebuilt_edges, rebuilt.edges().all());
    CADACLYSM_TRY(rebuilt_vertices, rebuilt.vertex_count());
    CADACLYSM_TRY(rebuilt_shells, rebuilt.shells());
    CADACLYSM_TRY(rebuilt_mass, rebuilt.mass());
    check(rebuilt.face_count() == 6 && rebuilt_edges.size() == 12 && rebuilt_vertices == 8, "six faces, twelve edges, eight vertices");
    check(rebuilt_shells.size() == 1 && rebuilt_shells[0].kind == "outer", "one outer shell");
    check(within(rebuilt_mass.volume, 8, 8e-9), "volume 8, got " + std::to_string(rebuilt_mass.volume));
    CADACLYSM_TRY(open_shell, bs::Solid::shell_from_faces(sheets));
    check(open_shell.face_count() == 6, "shell_from_faces joins the six");

    // 6. One face short.
    bs::Solids five(pieces.begin(), pieces.begin() + 5);
    refused(bs::Solid::solid_from_faces(five), "solid_from_faces: 4 edges are unpaired", "five faces");

    // 7. Wire bodies.
    CADACLYSM_TRY(w0, line({-1, 0, 0}, {0, 0, 0}));
    CADACLYSM_TRY(w1, line({0, 0, 0}, {1, 0, 0}));
    CADACLYSM_TRY(w2, line({0, 0, 0}, {0, 1, 0}));
    std::vector<bs::NurbsCurve> tee;
    tee.push_back(std::move(w0));
    tee.push_back(std::move(w1));
    tee.push_back(std::move(w2));
    CADACLYSM_TRY(wire, bs::Solid::wire_from(tee));
    CADACLYSM_TRY(wire_edges, wire.edges().all());
    CADACLYSM_TRY(wire_vertices, wire.vertex_count());
    CADACLYSM_TRY(wire_shells, wire.shells());
    CADACLYSM_TRY(wire_flags, wire.edge_flags(0));
    check(wire_edges.size() == 3 && wire_vertices == 4 && wire_shells.empty() && wire_flags.faces == 0, "a T of three edges, four vertices, no shell");
    refused(wire.join(box), "a wire body (edges, no faces) cannot take part in a boolean", "join of a wire body");
    CADACLYSM_TRY(axis, line({0, 0, 0}, {4, 0, 0}));
    CADACLYSM_TRY(piece, bs::Solid::edge_from(axis, 0.25, 0.75));
    CADACLYSM_TRY(piece_edges, piece.edges().all());
    CADACLYSM_TRY(piece_vertices, piece.vertex_count());
    check(piece_edges.size() == 1 && piece_vertices == 2, "one edge between two vertices");

    // 8. The query steps, as the kernel writes them.
    using bs::Query;
    const std::vector<std::pair<Query, std::string>> cases = {
        {Query::edges().inner_loops(Query::faces().planar()), "{\"edges\":[{\"inner_loops\":{\"faces\":[{\"kind\":\"plane\"}]}}]}"},
        {Query::vertices().outer_loop(Query::faces().planar()), "{\"vertices\":[{\"outer_loop\":{\"faces\":[{\"kind\":\"plane\"}]}}]}"},
        {Query::faces().shell("void"), "{\"faces\":[{\"shell\":\"void\"}]}"},
        {Query::faces().cap("end"), "{\"faces\":[{\"cap\":\"end\"}]}"},
        {Query::vertices().shell(0), "{\"vertices\":[{\"shell\":0}]}"},
    };
    for (const auto& c : cases) {
        CADACLYSM_TRY(json, c.first.to_json());
        check(json == c.second, "the query writes " + c.second + ", got " + json);
        CADACLYSM_TRY(back, Query::from_json(c.second));
        CADACLYSM_TRY(again, back.to_json());
        check(again == c.second, "and reads it back: " + again);
    }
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
    Result<void> outcome = topology_builder();
    if (!outcome) {
        std::fprintf(stderr, "FAIL: topology_builder: %s\n", outcome.error().message.c_str());
        ++failures;
    }
    std::printf("%s topology_builder\n", failures == 0 ? "ok  " : "FAIL");
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("topology and the B-rep builder: ok\n");
    return 0;
}
