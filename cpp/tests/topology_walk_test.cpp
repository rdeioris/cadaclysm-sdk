// Typed attributes on every holder, topology walks and collections, edge concavity at a parameter,
// face coincidence and mesh topology -- at parity with the C ABI test (topology_walk_abi.rs): a
// box's attributes read through the typed and the string readers and the has_attribute query, the
// walks round a 2x3x4 box, coincidence on translated boxes, the mesh topology of an unwelded
// square beside a lone triangle, and the new query steps' JSON. Needs the kernel library and a
// license; the exit code is the verdict.
//
//     cadaclysm_topology_walk_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cmath>
#include <cstdint>
#include <cstdio>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::AttributeValue;
using bs::TopoKind;
using bs::Vec3;

static int failures = 0;
static const double PI = 3.14159265358979323846;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

// The call must have been refused with a message containing `want`.
template <class T>
static void refused(const Result<T>& r, const std::string& want, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    check(r.error().message.find(want) != std::string::npos, what + ": refused with \"" + r.error().message + "\", wanted \"" + want + "\"");
}

static Result<std::uint32_t> top_of(const bs::Solid& s) { return s.faces().planar().max(Vec3{0, 0, 1}).one(); }

static Result<void> typed_attributes() {
    CADACLYSM_TRY(b, bs::Solid::cuboid(1, 2, 3));
    CADACLYSM_TRY(s1, b.with_attribute("mass", AttributeValue::number(2.5)));
    CADACLYSM_TRY(mass_text, s1.attribute("mass"));
    check(mass_text && *mass_text == "2.5", "the string reader reads the text form");
    CADACLYSM_TRY(mass, s1.attribute_value("mass"));
    check(mass && mass->kind == AttributeValue::Kind::number && mass->value == 2.5, "the typed reader reads the number");
    CADACLYSM_TRY(s2, s1.with_edge_attribute(11, "role", "datum"));
    CADACLYSM_TRY(s3, s2.with_vertex_attribute(7, "at", AttributeValue::point({1, 2, 3})));
    CADACLYSM_TRY(s4, s3.with_face_attribute(2, "normal", AttributeValue::vector({0, 0, 1})));
    CADACLYSM_TRY(role, s4.edge_attribute(11, "role"));
    check(role && *role == AttributeValue::text("datum"), "the edge's text value");
    CADACLYSM_TRY(at, s4.vertex_attribute(7, "at"));
    check(at && *at == AttributeValue::point({1, 2, 3}) && at->text_form == "[1,2,3]", "the vertex's point value");
    check(at && *at != AttributeValue::vector({1, 2, 3}), "a point is not a vector");
    CADACLYSM_TRY(normal, s4.face_attribute_value(2, "normal"));
    check(normal && *normal == AttributeValue::vector({0, 0, 1}), "the face's vector value");
    CADACLYSM_TRY(normal_text, s4.face_attribute(2, "normal"));
    check(normal_text && *normal_text == "[0,0,1]", "the face's string reader reads the text form");
    CADACLYSM_TRY(none, s4.edge_attribute(0, "role"));
    check(!none, "no value is no error");
    CADACLYSM_TRY(edge_all, s4.edge_attributes(11));
    check(edge_all.size() == 1 && edge_all.count("role") == 1, "the edge's attributes by key");
    CADACLYSM_TRY(vertex_all, s4.vertex_attributes(7));
    check(vertex_all.size() == 1 && vertex_all.at("at") == AttributeValue::point({1, 2, 3}), "the vertex's attributes by key");
    CADACLYSM_TRY(tagged, b.with_face_attribute(3, "tag", AttributeValue::text("x")));
    CADACLYSM_TRY(tag, tagged.face_attribute(3, "tag"));
    check(tag && *tag == "x", "a text value through the string call");
    // The queries read them.
    CADACLYSM_TRY(with_role, s4.edges().has_attribute("role").all());
    check(with_role == std::vector<std::uint32_t>{11}, "has_attribute picks edge 11");
    CADACLYSM_TRY(datum, s4.edges().has_attribute("role", "datum").all());
    check(datum == std::vector<std::uint32_t>{11}, "has_attribute with a value picks edge 11");
    CADACLYSM_TRY(other, s4.edges().has_attribute("role", "other").all());
    check(other.empty(), "has_attribute with another value picks none");
    CADACLYSM_TRY(glob, s4.edges().has_attribute_matching("role", "da*").all());
    check(glob == std::vector<std::uint32_t>{11}, "has_attribute_matching picks edge 11");
    CADACLYSM_TRY(at_point, s4.vertices().has_attribute("at", Vec3{1, 2, 3}).all());
    check(at_point == std::vector<std::uint32_t>{7}, "has_attribute with a point picks vertex 7");
    // Removed.
    CADACLYSM_TRY(s5a, s4.without_edge_attribute(11, "role"));
    CADACLYSM_TRY(s5, s5a.without_vertex_attribute(7, "at"));
    CADACLYSM_TRY(gone, s5.edge_attribute(11, "role"));
    CADACLYSM_TRY(gone_v, s5.vertex_attribute(7, "at"));
    check(!gone && !gone_v, "removed");
    // Refusals by name.
    refused(b.with_edge_attribute(12, "role", "datum"), "with_entity_attribute: edge 12 is not one of the solid's 12", "edge 12");
    refused(b.with_attribute("m", AttributeValue::number(std::nan(""))), "with_entity_attribute: the number NaN is not finite", "NaN");
    refused(b.vertex_attributes(8), "entity_attribute_count: vertex 8 is not one of the solid's 8", "vertex 8");
    return {};
}

static Result<void> walks_round_a_box() {
    CADACLYSM_TRY(b, bs::Solid::cuboid(2, 3, 4));
    CADACLYSM_TRY(top, top_of(b));
    CADACLYSM_TRY(adjacent, b.face_adjacent_faces(top));
    check(adjacent.size() == 4, "the top has four neighbours");
    CADACLYSM_TRY(edges, b.face_edges(top));
    check(edges.size() == 4, "the top has four edges");
    CADACLYSM_TRY(corner, b.vertex_faces(0));
    check(corner.size() == 3, "three faces meet at a corner");
    CADACLYSM_TRY(partners, b.coedge_partners(top, 0, 0));
    check(partners.size() == 1 && partners[0].face != top, "one partner on another face");
    if (partners.size() == 1) {
        CADACLYSM_TRY(back, b.coedge_partners(partners[0].face, partners[0].loop, partners[0].coedge));
        check(back.size() == 1 && back[0] == bs::CoedgeAddress{top, 0, 0}, "whose partner is back");
    }
    CADACLYSM_TRY(all_edges, b.topology_collect(TopoKind::edge, TopoKind::solid));
    check(all_edges.size() == 12, "the solid's edges");
    CADACLYSM_TRY(top_vertices, b.topology_collect(TopoKind::vertex, TopoKind::face, top));
    check(top_vertices.size() == 4, "the top's vertices");
    CADACLYSM_TRY(coedges, b.topology_collect_coedges(TopoKind::shell, 0));
    check(coedges.size() == 24, "the shell's coedges");
    CADACLYSM_TRY(loops, b.topology_collect_loops(TopoKind::lump, 0));
    bool every = loops.size() == 6;
    for (std::size_t i = 0; every && i < loops.size(); ++i) every = loops[i] == bs::LoopAddress{static_cast<std::uint32_t>(i), 0};
    check(every, "the lump's loops: one per face");
    refused(b.topology_collect(TopoKind::face, TopoKind::edge), "topology_collect: topology: an edge holds no faces", "faces under an edge");
    refused(b.topology_collect(static_cast<TopoKind>(9), TopoKind::solid), "topology_collect: 9 is not a topology kind (0 solid .. 7 vertex)", "kind 9");
    refused(b.face_edges(6), "face_edges: topology: no face 6 -- the solid has 6", "face 6");

    // Coincidence: the box moved half along x shares its top's plane and overlaps it; moved past
    // it, shares the plane only; moved up, neither.
    CADACLYSM_TRY(half, b.translate(1, 0, 0));
    CADACLYSM_TRY(far, b.translate(10, 0, 0));
    CADACLYSM_TRY(up, b.translate(0, 0, 1));
    CADACLYSM_TRY(half_top, top_of(half));
    CADACLYSM_TRY(far_top, top_of(far));
    CADACLYSM_TRY(up_top, top_of(up));
    CADACLYSM_TRY(c1, b.faces_coincident(top, half, half_top));
    check(c1, "half overlap is coincident");
    CADACLYSM_TRY(s1, b.faces_same_surface(top, far, far_top));
    check(s1, "far is the same surface");
    CADACLYSM_TRY(c2, b.faces_coincident(top, far, far_top));
    check(!c2, "far is not coincident");
    CADACLYSM_TRY(s2, b.faces_same_surface(top, up, up_top));
    check(!s2, "moved up is not the same surface");
    refused(b.faces_coincident(6, half, 0), "faces_coincident: the first face 6 is not one of the solid's 6", "face 6 coincident");

    // Concavity at a parameter: every box edge is convex, a right angle.
    CADACLYSM_TRY(rows, b.edge_rows());
    check(!rows.empty() && rows[0].curve.has_value(), "edge 0 has a curve");
    if (!rows.empty() && rows[0].curve) {
        const double t = 0.5 * (rows[0].curve->t0 + rows[0].curve->t1);
        CADACLYSM_TRY(at, b.edge_convexity_at(0, t));
        check(at.kind == "convex" && std::fabs(at.angle - PI / 2) < 1e-6, "edge 0 is convex, pi/2, got " + at.kind + " " + std::to_string(at.angle));
    }
    CADACLYSM_TRY(smooth, b.edge_is_smooth_manifold(0));
    check(!smooth, "a box edge is not smooth");
    refused(b.edge_is_smooth_manifold(12), "edge_is_smooth_manifold: edge 12 of 12", "edge 12 smooth");
    return {};
}

static Result<void> mesh_topology() {
    CADACLYSM_TRY(m, bs::TriangleMesh::make({{0, 0, 0}, {1, 0, 0}, {1, 1, 0}, {1, 1, 0}, {0, 1, 0}, {0, 0, 0}, {5, 0, 0}, {6, 0, 0}, {5, 1, 0}},
                                            {{0, 1, 2}, {3, 4, 5}, {6, 7, 8}}));
    CADACLYSM_TRY(vertices, m.topology_vertices());
    check(vertices.size() == 7, "seven topology vertices");
    CADACLYSM_TRY(of, m.topology_vertex_of());
    check(of.size() == 9 && of[2] == of[3] && of[5] == of[0], "the welded corners share topology vertices");
    CADACLYSM_TRY(edges, m.topology_edges());
    check(edges.size() == 8, "eight topology edges");
    std::uint32_t diagonal = 0;
    for (std::size_t i = 0; i < edges.size(); ++i) {
        if (edges[i].triangle_count == 2) diagonal = static_cast<std::uint32_t>(i);
    }
    CADACLYSM_TRY(tris, m.edge_triangles(diagonal));
    check(tris == std::vector<std::uint32_t>{0, 1}, "the diagonal borders triangles 0 and 1");
    CADACLYSM_TRY(naked, m.naked_edges());
    check(naked.size() == 7, "seven naked edges");
    CADACLYSM_TRY(pieces, m.disjoint_count());
    check(pieces == 2, "two pieces");
    refused(m.edge_triangles(8), "triangle_mesh_edge_triangles: edge 8 of 8", "edge 8");
    return {};
}

static Result<void> query_steps() {
    using bs::Query;
    const std::vector<std::pair<Query, std::string>> cases = {
        {Query::faces().within({1, 2, 3}, 0.5), "{\"faces\":[{\"within\":{\"to\":[1,2,3],\"radius\":0.5}}]}"},
        {Query::vertices().contains_point({0, 0, 0}), "{\"vertices\":[{\"within\":{\"to\":[0,0,0],\"radius\":0}}]}"},
        {Query::edges().intersects_line({0, 0, 0}, {0, 0, 1}), "{\"edges\":[{\"intersects_line\":{\"origin\":[0,0,0],\"dir\":[0,0,1]}}]}"},
        {Query::faces().on_axis({0, 0, 0}, {0, 0, 1}, 0.01), "{\"faces\":[{\"on_axis\":{\"origin\":[0,0,0],\"dir\":[0,0,1],\"tol\":0.01}}]}"},
        {Query::faces().intersects_plane({0, 0, 1}, {0, 0, 1}), "{\"faces\":[{\"intersects_plane\":{\"origin\":[0,0,1],\"normal\":[0,0,1]}}]}"},
        {Query::edges().on_plane({0, 0, 0}, {1, 0, 0}, 0.5), "{\"edges\":[{\"on_plane\":{\"origin\":[0,0,0],\"normal\":[1,0,0],\"tol\":0.5}}]}"},
        {Query::vertices().in_front_of({0, 0, 0}, {0, 1, 0}), "{\"vertices\":[{\"in_front_of\":{\"origin\":[0,0,0],\"normal\":[0,1,0]}}]}"},
        {Query::faces().matching(Query::faces().planar()), "{\"faces\":[{\"matching\":{\"faces\":[{\"kind\":\"plane\"}]}}]}"},
        {Query::edges().has_attribute("role"), "{\"edges\":[{\"has_attribute\":{\"key\":\"role\"}}]}"},
        {Query::edges().has_attribute("role", "datum"), "{\"edges\":[{\"has_attribute\":{\"key\":\"role\",\"value\":\"datum\"}}]}"},
        {Query::faces().has_attribute("mass", 2.5), "{\"faces\":[{\"has_attribute\":{\"key\":\"mass\",\"value\":2.5}}]}"},
        {Query::vertices().has_attribute("at", AttributeValue::point({1, 2, 3})),
         "{\"vertices\":[{\"has_attribute\":{\"key\":\"at\",\"value\":[1,2,3]}}]}"},
        {Query::edges().has_attribute_matching("role", "d*"), "{\"edges\":[{\"has_attribute\":{\"key\":\"role\",\"pattern\":\"d*\"}}]}"},
    };
    for (const auto& c : cases) {
        CADACLYSM_TRY(json, c.first.to_json());
        check(json == c.second, "the query writes " + c.second + ", got " + json);
        CADACLYSM_TRY(back, Query::from_json(c.second));
        CADACLYSM_TRY(again, back.to_json());
        check(again == c.second, "and reads it back: " + again);
    }
    refused(Query::faces().within({0, 0, 0}, -1).to_json(), "radius must not be negative", "a negative radius");
    refused(Query::faces().on_plane({0, 0, 0}, {0, 0, 0}).to_json(), "normal must not be zero", "a zero normal");
    refused(Query::faces().matching(Query::edges()).to_json(), "needs a query of faces, not edges", "matching edges from faces");
    refused(Query::from_json("{\"faces\":[{\"matching\":{\"edges\":[]}}]}"), "needs a query of faces, not edges", "parsed matching");
    refused(Query::from_json("{\"edges\":[{\"has_attribute\":{\"key\":\"a\",\"value\":\"x\",\"pattern\":\"y\"}}]}"), "not both", "value and pattern");
    refused(Query::from_json("{\"edges\":[{\"intersects_line\":{\"origin\":[0,0,0],\"dir\":[0,0,0]}}]}"), "\"dir\" must not be zero", "a zero dir");
    // The steps run.
    CADACLYSM_TRY(b, bs::Solid::cuboid(2, 2, 2));
    CADACLYSM_TRY(crossed, b.faces().intersects_line({0.5, 0.5, 0}, {0, 0, 1}).all());
    check(crossed.size() == 2, "a vertical line through the box crosses its top and bottom");
    CADACLYSM_TRY(same, b.faces().matching(Query::faces().planar().max(Vec3{0, 0, 1})).all());
    check(same.size() == 1, "matching the top picks the top");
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
    const std::pair<const char*, Result<void> (*)()> tests[] = {
        {"typed attributes on every holder", typed_attributes},
        {"walks and collections round a box", walks_round_a_box},
        {"mesh topology", mesh_topology},
        {"query steps", query_steps},
    };
    for (const auto& t : tests) {
        const int before = failures;
        Result<void> outcome = t.second();
        if (!outcome) {
            std::fprintf(stderr, "FAIL: %s: %s\n", t.first, outcome.error().message.c_str());
            ++failures;
        }
        std::printf("%s %s\n", failures == before ? "ok  " : "FAIL", t.first);
    }
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("typed attributes, topology walks and mesh topology: ok\n");
    return 0;
}
