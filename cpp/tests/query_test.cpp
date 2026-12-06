// Queries on the real kernel: the shared cross-wrapper fixture (query_fixture.json, written
// against a bracket) run through the builder, its canonical JSON and the ids the library picks,
// the terminals' words, the verbs that take a query where they take ids, and the removals
// (Selector, Axis, select_face, convex_edges, concave_edges, Solid::faces() as a count). Needs the
// kernel library and a license; the exit code is the verdict.
//
//     cadaclysm_query_test <query_fixture.json> [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <limits>
#include <map>
#include <sstream>
#include <string>
#include <type_traits>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Query;
using bs::Solid;

static int failures = 0;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

// A value the test cannot go on without: a refusal here is a failure of the test, not of a check.
template <class T>
static T must(Result<T> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
}

// The message of a refusal, or "(no refusal)".
template <class T>
static std::string refusal(const Result<T>& r) {
    return r.ok() ? "(no refusal)" : r.error().message;
}

static std::string list(const std::vector<std::uint32_t>& ids) {
    std::string out = "[";
    for (std::size_t i = 0; i < ids.size(); ++i) out += (i ? "," : "") + std::to_string(ids[i]);
    return out + "]";
}

static double volume_of(const Solid& s) { return must(s.mass(), "mass").volume; }

// ---- the removals: compile-time checks that the old spellings are gone ------------------------

template <class S, class = void>
struct has_select_face : std::false_type {};
template <class S>
struct has_select_face<S, std::void_t<decltype(std::declval<const S&>().select_face(0))>> : std::true_type {};
template <class S, class = void>
struct has_convex_edges : std::false_type {};
template <class S>
struct has_convex_edges<S, std::void_t<decltype(std::declval<const S&>().convex_edges())>> : std::true_type {};
template <class S, class = void>
struct has_concave_edges : std::false_type {};
template <class S>
struct has_concave_edges<S, std::void_t<decltype(std::declval<const S&>().concave_edges())>> : std::true_type {};
static_assert(!has_select_face<Solid>::value, "Solid::select_face is gone");
static_assert(!has_convex_edges<Solid>::value, "Solid::convex_edges is gone");
static_assert(!has_concave_edges<Solid>::value, "Solid::concave_edges is gone");
static_assert(std::is_same_v<decltype(std::declval<const Solid&>().faces()), bs::BoundQuery>, "Solid::faces() is a query");
static_assert(std::is_same_v<decltype(std::declval<const Solid&>().face_count()), std::uint32_t>, "face_count() is the count");

// ---- the fixture -------------------------------------------------------------------------------

// A 40 x 20 x 10 block, a radius-3 bore through it at (10, 0), its four vertical outside edges
// rounded 2: the solid query_fixture.json is written against.
static Solid bracket() {
    Solid block = must(Solid::cuboid(40, 20, 10), "cuboid");
    Solid bore = must(must(Solid::cylinder(3, 20), "cylinder").translate(10, 0, -10), "translate");
    Solid holed = must(block.cut(bore, 0.01), "cut");
    std::vector<bs::Edge> rows = must(holed.edge_rows(), "edge_rows");
    std::vector<std::uint32_t> outside;
    for (std::uint32_t i : must(holed.edges().linear().parallel(bs::Z).all(), "vertical edges")) {
        const bs::Vec3& first = rows[i].segments[0][0];
        if (std::fabs(first[0]) > 19.9 && std::fabs(first[1]) > 9.9) outside.push_back(i);
    }
    check(outside.size() == 4, "the block's four vertical outside edges: " + list(outside));
    return must(holed.fillet(outside, 2.0, 0.01), "fillet");
}

// The fixture's cases by name: the chain each one's `chain` text spells.
static std::map<std::string, Query> chains() {
    auto f = [] { return Query::faces(); };
    auto e = [] { return Query::edges(); };
    auto v = [] { return Query::vertices(); };
    Query top = f().planar().facing(bs::Z).max(bs::Z);
    Query bore = f().cylindrical().radius(3);
    return {
        {"planar faces", f().planar()},
        {"tops", f().planar().facing(bs::Z)},
        {"bore wall", bore},
        {"vertical faces", f().parallel(bs::Z)},
        {"horizontal faces", f().perpendicular(bs::Z)},
        {"bore rims", e().circular().radius(3)},
        {"convex edges", e().convex()},
        {"edges of the top", e().of(top)},
        {"neighbours of the top that are curved", f().adjacent(top).not_(bs::query::planar())},
        {"edges between bore and top", e().between(bore, top)},
        {"vertices of the top", v().of(top)},
        {"highest faces", f().max(bs::Z)},
        {"horizontal faces furthest along X (a tie)", f().perpendicular(bs::Z).max(bs::X)},
        {"planar or cylindrical", f().planar() | f().cylindrical()},
    };
}

struct Case {
    std::string name, json, entity;
    std::vector<std::uint32_t> ids;
};

// The text of the JSON string that starts at `at` (the opening quote), unescaped; `at` moves past it.
static std::string json_string(const std::string& text, std::size_t& at) {
    std::string out;
    for (++at; at < text.size() && text[at] != '"'; ++at) {
        if (text[at] == '\\' && at + 1 < text.size()) ++at;
        out += text[at];
    }
    ++at;
    return out;
}

// The fixture's cases, one per line as the file lays them out: {"name": "..", "chain": "..",
// "json": "..", "entity": "..", "ids": [..]}. A reader of this file's subset, not of JSON.
static std::vector<Case> read_fixture(const std::string& path, std::string& solid) {
    std::ifstream in(path, std::ios::binary);
    if (!in) {
        std::fprintf(stderr, "FAIL: cannot read %s\n", path.c_str());
        std::exit(1);
    }
    std::vector<Case> cases;
    std::string line;
    while (std::getline(in, line)) {
        auto value_of = [&](const char* key) {
            std::size_t at = line.find(std::string("\"") + key + "\": ");
            if (at == std::string::npos) return std::string();
            at += std::string(key).size() + 4;
            return json_string(line, at);
        };
        if (line.find("\"solid\"") != std::string::npos) solid = value_of("solid");
        if (line.find("\"chain\"") == std::string::npos) continue;
        Case c;
        c.name = value_of("name");
        c.json = value_of("json");
        c.entity = value_of("entity");
        std::size_t at = line.find("\"ids\": [");
        for (at += 8; at < line.size() && line[at] != ']';) {
            if (line[at] >= '0' && line[at] <= '9') {
                c.ids.push_back(static_cast<std::uint32_t>(std::strtoul(line.c_str() + at, nullptr, 10)));
                while (at < line.size() && line[at] >= '0' && line[at] <= '9') ++at;
            } else {
                ++at;
            }
        }
        cases.push_back(std::move(c));
    }
    return cases;
}

static Result<void> the_fixture_gives_its_json_and_its_ids(const std::string& fixture_path) {
    std::string solid_name;
    std::vector<Case> cases = read_fixture(fixture_path, solid_name);
    std::map<std::string, Query> by_name = chains();
    Solid s = bracket();
    check(solid_name == "bracket", "the fixture is written against '" + solid_name + "'");
    check(cases.size() == 14 && by_name.size() == 14, "14 cases: " + std::to_string(cases.size()) + " read, " + std::to_string(by_name.size()) + " chains");
    for (const Case& c : cases) {
        auto it = by_name.find(c.name);
        if (it == by_name.end()) {
            check(false, "no chain for the case '" + c.name + "'");
            continue;
        }
        const Query& q = it->second;
        check(must(q.to_json(), c.name + " to_json") == c.json, c.name + ": json " + refusal(q.to_json()));
        check(std::string(bs::entity_word(q.entity())) == c.entity, c.name + ": entity");
        std::vector<std::uint32_t> got = must(q.all(s), c.name + " all");
        check(got == c.ids, c.name + ": ids " + list(got) + ", want " + list(c.ids));
        Result<Query> back = Query::from_json(c.json);
        check(back.ok() && must(back.value().to_json(), "round trip") == c.json, c.name + ": from_json round trip: " + refusal(back));
        check(back.ok() && must(back.value().all(s), c.name + " parsed all") == c.ids, c.name + ": the parsed query picks the same ids");
    }
    return {};
}

static Result<void> an_empty_query_is_every_entity() {
    Solid s = bracket();
    std::vector<std::uint32_t> faces, edges, vertices;
    for (std::uint32_t i = 0; i < s.face_count(); ++i) faces.push_back(i);
    for (std::uint32_t i = 0; i < must(s.edge_rows(), "edge_rows").size(); ++i) edges.push_back(i);
    for (std::uint32_t i = 0; i < must(s.vertex_count(), "vertex_count"); ++i) vertices.push_back(i);
    check(must(s.faces().all(), "faces") == faces, "faces() is every face");
    check(must(s.edges().all(), "edges") == edges, "edges() is every edge");
    check(must(s.vertices().all(), "vertices") == vertices, "vertices() is every vertex");
    return {};
}

static Result<void> a_query_runs_on_the_solid_it_is_bound_to_or_given() {
    Solid s = bracket();
    const std::vector<std::uint32_t> planar = {1, 2, 3, 4, 5, 6};
    check(must(s.faces().planar().all(), "bound") == planar, "bound");
    check(must(Query::faces().planar().all(s), "unbound") == planar, "unbound");
    // a bound query given another solid runs on that one
    Solid other = must(Solid::cuboid(2, 2, 2), "cuboid");
    check(must(s.faces().planar().query().all(other), "given") == std::vector<std::uint32_t>({0, 1, 2, 3, 4, 5}), "a bound query on another solid");
    check(must(other.faces().planar().facing(bs::Z).one(), "one") == must((other.faces().max)(bs::Z).one(), "max"), "the top");
    // a library refusal carries its own text
    Result<Query> bad = Query::from_json(R"({"faces":[{"convexity":"convex"}]})");
    check(bad.ok(), "from_json of a well-formed query");
    std::string refused = refusal(bad.value().all(s));
    check(refused.rfind("query_faces: ", 0) == 0, "a library refusal: " + refused);
    return {};
}

static Result<void> one_and_first_say_what_they_found() {
    Solid s = bracket();
    check(refusal(s.faces().planar().one()) == "query: matched 6 faces: 1, 2, 3, 4, 5, 6", refusal(s.faces().planar().one()));
    check(refusal(s.faces().kind("sphere").one()) == "query: matched no faces", refusal(s.faces().kind("sphere").one()));
    check(refusal(s.edges().kind("hyperbola").first()) == "query: matched no edges", refusal(s.edges().kind("hyperbola").first()));
    check(refusal(s.vertices().kind("plane").one()).rfind("query_vertices: ", 0) == 0, refusal(s.vertices().kind("plane").one()));
    check(must(s.faces().planar().first(), "first") == 1, "first is the lowest");
    check(must(s.faces().planar().facing(bs::Z).one(), "one") == 2, "the top");
    check(must(s.faces().cylindrical().radius(3).one(), "one") == 0, "the bore");
    check(must(s.faces().kind("sphere").all(), "all").empty(), "all() does not fail on an empty result");
    return {};
}

static Result<void> verbs_take_queries_where_they_take_ids() {
    Solid s = bracket();
    auto top = s.faces().planar().facing(bs::Z);
    auto rim = s.edges().of(top);
    Solid by_query = must(s.fillet(rim, 0.5, 0.01), "fillet by query");
    Solid by_ids = must(s.fillet(must(rim.all(), "rim"), 0.5, 0.01), "fillet by ids");
    check(by_query.face_count() == by_ids.face_count(), "fillet: a query and its ids give the same faces");
    check(std::fabs(volume_of(by_query) - volume_of(by_ids)) < 1e-6, "fillet: the same volume");
    check(must(s.chamfer(rim, 0.5, 0.01), "chamfer by query").face_count() == must(s.chamfer(must(rim.all(), "rim"), 0.5, 0.01), "chamfer by ids").face_count(),
          "chamfer");
    check(must(s.fillet(rim, 0.5, 0.01, {}, 0.5), "fillet_varying with equal ends").face_count() == by_ids.face_count(), "fillet with radius_end");
    check(must(s.fillet_chord(rim, 0.5, 0.01), "fillet_chord by query").face_count() == must(s.fillet_chord(must(rim.all(), "rim"), 0.5, 0.01), "ids").face_count(),
          "fillet_chord");
    Solid hollow = must(s.shell(2.0, top, 0.01), "shell by query");
    check(volume_of(hollow) < volume_of(s) && hollow.face_count() > s.face_count(), "shell opens the top");
    check(std::fabs(volume_of(hollow) - volume_of(must(s.shell(2.0, must(top.all(), "top"), 0.01), "shell by ids"))) < 1e-6, "shell: a query and its ids");
    // the entity is checked, naming the verb
    check(refusal(s.shell(2.0, s.edges(), 0.01)) == "shell: needs a query of faces, not edges", refusal(s.shell(2.0, s.edges(), 0.01)));
    check(refusal(s.fillet(s.faces(), 1.0, 0.01)) == "fillet: needs a query of edges, not faces", refusal(s.fillet(s.faces(), 1.0, 0.01)));
    check(refusal(s.hole(std::vector<bs::Vec3>{{0, 0, 5}}, 1.0, [&] {
              bs::HoleOptions o;
              o.extent = bs::HoleExtent::to_face;
              o.face = s.edges();
              return o;
          }())) == "hole: needs a query of faces, not edges",
          "hole's face is checked");
    // a single id: the query must pick one face
    check(must(s.face_frame(top), "face_frame by query").origin() == must(s.face_frame(must(top.one(), "top")), "by id").origin(), "face_frame");
    check(refusal(s.face_frame(s.edges().linear())) == "face_frame: needs a query of faces, not edges", refusal(s.face_frame(s.edges().linear())));
    check(refusal(s.face_frame(s.faces().planar())).rfind("query: matched 6 faces", 0) == 0, refusal(s.face_frame(s.faces().planar())));
    const bs::Vec3 red{1, 0, 0};
    const bs::Vec3 blue{0, 0, 1};
    check(must(must(s.coloured(red, top), "coloured by query").face_colour(2), "colour") == std::optional<bs::Vec3>(red), "coloured by query");
    check(must(must(s.coloured(red, 2), "coloured by id").face_colour(2), "colour") == std::optional<bs::Vec3>(red), "coloured by id");
    std::uint32_t first = must(rim.first(), "first");
    check(must(must(s.edges_coloured(blue, bs::EdgeIds(rim)), "edges_coloured by query").edge_colour(first), "edge_colour") == std::optional<bs::Vec3>(blue),
          "edges_coloured by query");
    check(must(must(s.edges_coloured(blue, must(rim.all(), "rim")), "edges_coloured by ids").edge_colour(first), "edge_colour") == std::optional<bs::Vec3>(blue),
          "edges_coloured by ids");
    check(must(s.drop_faces(top), "drop_faces by query").face_count() == must(s.drop_faces(must(top.all(), "top")), "drop_faces by ids").face_count(), "drop_faces");
    Solid cube = must(Solid::cuboid(2, 2, 2), "cuboid");
    auto lid = cube.faces().max(bs::Z);
    check(std::fabs(volume_of(must(cube.push_pull(lid, 1.0, 0.01), "push_pull by query")) - 12.0) < 1e-6, "push_pull by a query");
    check(std::fabs(volume_of(must(cube.push_pull(must(lid.one(), "lid"), 1.0, 0.01), "push_pull by id")) - 12.0) < 1e-6, "push_pull by an id");
    check(must(s.offset_face(top, 1.0), "offset_face by query").face_count() == must(s.offset_face(2, 1.0), "offset_face by id").face_count(), "offset_face");
    const bs::Frame base = must(bs::Frame::xy({0, 0, -1}), "Frame::xy");
    Solid drafted = must(cube.draft(cube.faces().parallel(bs::Z).max(bs::X), base, 0.05), "draft by query");
    Solid drafted_ids = must(cube.draft(std::vector<std::uint32_t>{must(cube.faces().parallel(bs::Z).max(bs::X).one(), "side")}, base, 0.05), "draft by id");
    check(std::fabs(volume_of(drafted) - volume_of(drafted_ids)) < 1e-9 && volume_of(drafted) != volume_of(cube), "draft by a query");
    check(must(cube.body_draft(cube.edges().perpendicular(bs::Z).of(cube.faces().min(bs::Z)), bs::Z, 0.05, 0.05), "body_draft by query").face_count() > 0,
          "body_draft by a query");
    // a hole that ends on a face named by a query
    Solid block = must(Solid::cuboid(20, 20, 20), "cuboid");
    bs::HoleOptions ends;
    ends.extent = bs::HoleExtent::to_face;
    ends.face = block.faces().min(bs::Z);
    bs::HoleOptions with_id = ends;
    with_id.face = must(block.faces().min(bs::Z).one(), "bottom");
    std::vector<bs::Vec3> where = {{0, 0, 10}};
    check(must(block.hole(where, 4.0, ends), "hole by query").solid.face_count() == must(block.hole(where, 4.0, with_id), "hole by id").solid.face_count(), "hole");
    check(must(block.hole_tool(where, 4.0, ends), "hole_tool by query").face_count() == must(block.hole_tool(where, 4.0, with_id), "hole_tool by id").face_count(),
          "hole_tool");
    // PMI targets
    Solid noted = must(s.with_note(top, rim, "top"), "with_note by query");
    Solid noted_ids = must(s.with_note(must(top.all(), "top"), must(rim.all(), "rim"), "top"), "with_note by ids");
    check(noted.pmi().size() == 1 && noted.pmi()[0].targets == noted_ids.pmi()[0].targets, "with_note: a query and its ids give the same targets");
    check(must(s.with_dimension("radius", s.faces().cylindrical().radius(3), {}, 0, 3.0), "with_dimension").pmi().size() == 1, "with_dimension takes a query");
    check(must(s.with_tolerance("flatness", top, {}, 0.05), "with_tolerance").pmi().size() == 1, "with_tolerance takes a query");
    return {};
}

static Result<void> a_cylinder_takes_a_thread_by_a_query() {
    Solid rod = must(Solid::cylinder(4, 20), "cylinder");
    auto wall = rod.faces().cylindrical();
    Solid cosmetic = must(rod.cosmetic_thread(wall, std::string("M8")), "cosmetic_thread by query");
    Solid by_id = must(rod.cosmetic_thread(must(wall.one(), "wall"), std::string("M8")), "cosmetic_thread by id");
    check(cosmetic.face_count() == by_id.face_count(), "cosmetic_thread: a query and its id");
    check(refusal(rod.cosmetic_thread(rod.faces().planar(), std::string("M8"))).rfind("query: matched 2 faces", 0) == 0,
          refusal(rod.cosmetic_thread(rod.faces().planar(), std::string("M8"))));
    check(refusal(rod.thread_tool(rod.edges(), std::string("M8"))) == "thread_tool: needs a query of faces, not edges", "thread_tool's face is checked");
    check(refusal(rod.thread(rod.edges(), std::string("M8"))) == "thread: needs a query of faces, not edges", "thread's face is checked");
    return {};
}

static Result<void> the_accessors_are_renamed() {
    Solid cube = must(Solid::cuboid(2, 2, 2), "cuboid");
    check(cube.face_count() == 6, "face_count");
    check(must(cube.edge_rows(), "edge_rows").size() == 12, "edge_rows");
    std::vector<std::uint32_t> every;
    for (std::uint32_t i = 0; i < 12; ++i) every.push_back(i);
    check(must(cube.edges().convex().all(), "convex") == every, "every edge of a cube is convex");
    check(must(cube.edges().concave().all(), "concave").empty(), "no edge of a cube is concave");
    check(must(cube.vertices().all(), "vertices").size() == 8, "a cube has 8 vertices");
    return {};
}

// ---- the builder alone: no kernel call, so nothing here needs a solid -------------------------------

// The query's JSON, or its refusal's message.
static std::string json_of(const Query& q) {
    Result<std::string> r = q.to_json();
    return r.ok() ? r.value() : r.error().message;
}

static Result<void> numbers_are_written_the_way_the_library_writes_them() {
    const std::pair<double, const char*> wants[] = {
        {0.0, "0"},
        {-0.0, "0"},
        {3.0, "3"},
        {-2.0, "-2"},
        {0.5, "0.5"},
        {1e-6, "1e-6"},
        {1e-5, "0.00001"},
        {0.1 + 0.2, "0.30000000000000004"},
        {1.5e-7, "1.5e-7"},
        {9.5e15, "9500000000000000.0"},
        {1e16, "1e+16"},
        {1.25e20, "1.25e+20"},
        {-1e-7, "-1e-7"},
        {123.456, "123.456"},
        {0.001, "0.001"},
        {2.5e-5, "0.000025"},
        {1e15 + 0.5, "1000000000000000.5"},
        {9e15, "9000000000000000.0"},
        {5e-324, "5e-324"},
        {9.5367431640625e-7, "9.5367431640625e-7"},
        {std::ldexp(1.0, -24), "5.960464477539063e-8"},
        {std::ldexp(1.0, -30), "9.313225746154785e-10"},
        {std::ldexp(1.0, 60), "1.152921504606847e+18"},
        {std::ldexp(1.0, -1074), "5e-324"},
    };
    for (const auto& w : wants) {
        const std::string got = json_of(Query::faces().radius(w.first));
        const std::string want = std::string(R"({"faces":[{"radius":{"eq":)") + w.second + "}}]}";
        check(got == want, "number " + std::string(w.second) + ": " + got);
    }
    return {};
}

static Result<void> a_query_writes_its_canonical_json_and_reads_it_back() {
    Query top = Query::faces().planar().facing(bs::Z).max(bs::Z);
    Query q = Query::edges().of(top).convex();
    std::string text = must(q.to_json(), "to_json");
    check(text == R"({"edges":[{"of":{"faces":[{"kind":"plane"},{"facing":{"dir":[0,0,1]}},{"max":{"dir":[0,0,1]}}]}},{"convexity":"convex"}]})", text);
    check(must(must(Query::from_json(text), "from_json").to_json(), "again") == text, "from_json gives the same query back");
    // immutable: a copy is extended, the base is not
    Query base = Query::faces();
    Query longer = base.planar();
    check(json_of(base) == R"({"faces":[]})" && json_of(longer) == R"({"faces":[{"kind":"plane"}]})", "a method returns a new query");
    return {};
}

static Result<void> every_step_survives_the_text() {
    const std::vector<double> face_ref = {1, 0, 0, 5, 0, 0, 1, 2.5};
    const std::array<double, 15> edge_ref = {0, 1, 0, 0, 0, 0, 1, 3, 0, 0, 1, 1, 0, 0, 0.5};
    Query rich = Query::faces()
                     .kind({"plane", "cone"})
                     .radius(1)
                     .radius(bs::Cmp::eq(2, 0.1))
                     .radius(bs::Cmp::at_most(5))
                     .area(bs::Cmp::at_least(1))
                     .facing(bs::Z, 0.1)
                     .parallel(bs::X)
                     .perpendicular(bs::Y)
                     .ref(face_ref)
                     .and_(bs::query::planar(), bs::query::radius(1))
                     .or_({bs::query::cylindrical(), bs::query::conical()})
                     .not_(bs::query::radius(bs::Cmp::between(1, 2)))
                     .max(bs::Z, 0.01)
                     .min(bs::X)
                     .largest(1e-6)
                     .smallest()
                     .nearest({0, 0, 0}, 0.5);
    std::string text = must(rich.to_json(), "rich");
    check(must(must(Query::from_json(text), "from_json").to_json(), "again") == text, "a rich face query survives the text");
    Query edges = Query::edges()
                      .linear()
                      .length(2)
                      .length(bs::Cmp::between(1, 3))
                      .concave(0.2)
                      .smooth()
                      .ref(edge_ref)
                      .between(Query::faces(), Query::faces());
    std::string edge_text = must(edges.to_json(), "edges");
    check(must(must(Query::from_json(edge_text), "from_json").to_json(), "again") == edge_text, "a rich edge query survives the text");
    check(json_of(Query::vertices().ref(std::vector<double>{1, 2, 3})) == R"({"vertices":[{"ref":{"at":[1,2,3]}}]})", "a vertex reference");
    check(json_of(Query::faces().ref(face_ref)) == R"({"faces":[{"ref":{"surface":1,"at":[0,0,5],"normal":[0,0,1],"extent":2.5}}]})",
          json_of(Query::faces().ref(face_ref)));
    check(json_of(Query::faces().facing(-bs::Z)) == R"({"faces":[{"facing":{"dir":[0,0,-1]}}]})", "-Z is straight down");
    check(json_of(Query::faces().kind({"plane", "cone"})) == R"({"faces":[{"kind":["plane","cone"]}]})", "a list of kinds");
    check(json_of(Query::faces().radius(bs::Cmp::between(1, 2)).area(bs::Cmp::at_least(10)).length(bs::Cmp::at_most(3))) ==
              R"({"faces":[{"radius":{"lo":1,"hi":2}},{"area":{"lo":10}},{"length":{"hi":3}}]})",
          "comparisons");
    return {};
}

static Result<void> operators_lower_to_and_and_or() {
    check(json_of(Query::faces().planar() & Query::faces().facing(bs::Z)) ==
              R"({"faces":[{"and":[[{"kind":"plane"}],[{"facing":{"dir":[0,0,1]}}]]}]})",
          "&");
    check(json_of(Query::faces().planar() | Query::faces().cylindrical()) == R"({"faces":[{"or":[[{"kind":"plane"}],[{"kind":"cylinder"}]]}]})", "|");
    Solid cube = must(Solid::cuboid(2, 2, 2), "cuboid");
    check(must((cube.faces().planar() & cube.faces().facing(bs::Z)).all(), "bound &") == std::vector<std::uint32_t>({must(cube.faces().max(bs::Z).one(), "top")}),
          "a bound query's & stays bound");
    return {};
}

static Result<void> an_operator_refuses_two_entities_when_written() {
    const std::string want = "query: `|` needs two queries of the same entity, not faces and edges";
    Query q = Query::faces() | Query::edges();
    check(json_of(q) == want, json_of(q));
    std::string amp = want;
    amp[8] = '&';
    check(json_of(Query::faces() & Query::edges()) == amp, json_of(Query::faces() & Query::edges()));
    // the refusal survives being nested, and reaches the terminals
    check(json_of(Query::vertices().of(q)) == want, json_of(Query::vertices().of(q)));
    Solid cube = must(Solid::cuboid(2, 2, 2), "cuboid");
    check(refusal(q.all(cube)) == want, refusal(q.all(cube)));
    return {};
}

static Result<void> a_bad_query_is_refused_when_written() {
    const double nan = std::numeric_limits<double>::quiet_NaN();
    const double inf = std::numeric_limits<double>::infinity();
    check(json_of(Query::faces().radius(nan)) == "query: radius eq must be a finite number", json_of(Query::faces().radius(nan)));
    check(json_of(Query::faces().facing({1, inf, 0})) == "query: facing dir must be a finite number", json_of(Query::faces().facing({1, inf, 0})));
    check(json_of(Query::faces().radius(bs::Cmp::between(1, 2)).radius(bs::Cmp::eq(1, nan))) == "query: radius tol must be a finite number", "a NaN tol");
    check(json_of(Query::faces().ref(std::vector<double>{1, 2})).rfind("query: ref: a reference for a face query is 8 numbers", 0) == 0, "a short ref");
    check(json_of(Query::vertices().ref(std::vector<double>{1, 2, 3, 4})).rfind("query: ref: a reference for a vertex query is 3 numbers", 0) == 0, "a long ref");
    check(json_of(Query::faces().kind(std::vector<std::string>{})) == "query: kind: needs at least one kind", "no kind");
    Solid cube = must(Solid::cuboid(2, 2, 2), "cuboid");
    check(refusal(cube.faces().radius(nan).all()) == "query: radius eq must be a finite number", "a terminal refuses it too");
    return {};
}

static Result<void> from_json_refuses_what_is_not_a_query() {
    auto msg = [](const std::string& text) { return refusal(Query::from_json(text)); };
    check(msg(R"({"faces":[{"radius":{"eq":NaN}}]})").find("not a JSON number") != std::string::npos, msg(R"({"faces":[{"radius":{"eq":NaN}}]})"));
    check(msg("{").rfind("query: not valid JSON", 0) == 0, msg("{"));
    check(msg(R"({"faces":[{"nope":1}]})") == "query: faces[0]: unknown step `nope`", msg(R"({"faces":[{"nope":1}]})"));
    check(msg(R"({"faces":[{"facing":{"dir":[1,2]}}]})") == "query: faces[0].facing: \"dir\" must be 3 numbers", msg(R"({"faces":[{"facing":{"dir":[1,2]}}]})"));
    check(msg(R"({"faces":[{"radius":{}}]})") == "query: faces[0].radius: needs \"eq\", or \"lo\" and/or \"hi\"", msg(R"({"faces":[{"radius":{}}]})"));
    check(msg(R"({"faces":[{"facing":{"dir":[0,0,0]}}]})") == "query: faces[0].facing: \"dir\" must not be zero", "a zero dir");
    check(msg(R"({"faces":[{"facing":{"dir":[0,0,1],"angle":2}}]})") == "query: faces[0].facing: \"angle\" must be below pi/2", "an angle");
    check(msg(R"({"solids":[]})") == "query: the query: the root is faces, edges or vertices, not `solids`", msg(R"({"solids":[]})"));
    check(msg(R"({"faces":[{"kind":"plane","area":{"eq":1}}]})") == "query: faces[0]: a step has one key", "two keys");
    check(msg(R"({"faces":[{"radius":{"lo":3,"hi":1}}]})") == "query: faces[0].radius: \"lo\" must not exceed \"hi\"", "lo above hi");
    check(msg(R"({"faces":[{"radius":{"eq":"3 mm"}}]})") == "query: faces[0].radius: \"eq\" must be a number", "a unit literal");
    check(msg(R"({"faces":[]} x)") == "query: not valid JSON (trailing text at byte 13)", msg(R"({"faces":[]} x)"));
    check(msg(R"({"faces":[{"convexity":"flat"}]})").find("is not a convexity") != std::string::npos, "a convexity word");
    check(msg(R"({"faces":[{"radius":{"eq":01}}]})").rfind("query: not valid JSON", 0) == 0, "a leading zero");
    check(msg(R"({"faces":[{"radius":{"eq":1.}}]})").rfind("query: not valid JSON", 0) == 0, "a trailing point");
    check(msg(R"({"edges":[{"convexity":"convex","angle":2}]})") == "query: edges[0].convexity: \"angle\" must be below pi/2", "a convexity angle");
    // a key given twice is the last one, as the library's parser reads it
    Result<Query> twice = Query::from_json(R"({"faces":[{"radius":{"eq":1,"eq":2}},{"kind":"plane","kind":"cone"}]})");
    check(twice.ok() && must(twice.value().to_json(), "twice") == R"({"faces":[{"radius":{"eq":2}},{"kind":"cone"}]})", "duplicate keys are last-wins");
    Result<Query> root = Query::from_json(R"({"faces":[],"faces":[{"kind":"plane"}]})");
    check(root.ok() && must(root.value().to_json(), "root") == R"({"faces":[{"kind":"plane"}]})", "a duplicate root key is last-wins");
    // what it does accept: escapes, whitespace, a unicode escape in a kind word
    check(Query::from_json(" { \"faces\" : [ { \"kind\" : \"pl\\u0061ne\" } ] } ").ok(), "whitespace and a \\u escape");
    return {};
}

int main(int argc, char** argv) {
    if (argc < 2) {
        std::fprintf(stderr, "usage: cadaclysm_query_test <query_fixture.json> [cadaclysm.lic]\n");
        return 2;
    }
    const std::string fixture = argv[1];
    if (argc > 2) {
        Result<void> loaded = bs::license(argv[2]);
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
        {"an_empty_query_is_every_entity", an_empty_query_is_every_entity},
        {"a_query_runs_on_the_solid_it_is_bound_to_or_given", a_query_runs_on_the_solid_it_is_bound_to_or_given},
        {"one_and_first_say_what_they_found", one_and_first_say_what_they_found},
        {"verbs_take_queries_where_they_take_ids", verbs_take_queries_where_they_take_ids},
        {"a_cylinder_takes_a_thread_by_a_query", a_cylinder_takes_a_thread_by_a_query},
        {"the_accessors_are_renamed", the_accessors_are_renamed},
        {"numbers_are_written_the_way_the_library_writes_them", numbers_are_written_the_way_the_library_writes_them},
        {"a_query_writes_its_canonical_json_and_reads_it_back", a_query_writes_its_canonical_json_and_reads_it_back},
        {"every_step_survives_the_text", every_step_survives_the_text},
        {"operators_lower_to_and_and_or", operators_lower_to_and_and_or},
        {"an_operator_refuses_two_entities_when_written", an_operator_refuses_two_entities_when_written},
        {"a_bad_query_is_refused_when_written", a_bad_query_is_refused_when_written},
        {"from_json_refuses_what_is_not_a_query", from_json_refuses_what_is_not_a_query},
    };
    int ran = 0;
    for (const Test& t : tests) {
        int before = failures;
        Result<void> outcome = t.run();
        if (!outcome) {
            std::fprintf(stderr, "FAIL: %s: %s\n", t.name, outcome.error().message.c_str());
            ++failures;
        }
        std::printf("%s %s\n", failures == before ? "ok  " : "FAIL", t.name);
        ++ran;
    }
    {
        int before = failures;
        Result<void> outcome = the_fixture_gives_its_json_and_its_ids(fixture);
        if (!outcome) {
            std::fprintf(stderr, "FAIL: the fixture: %s\n", outcome.error().message.c_str());
            ++failures;
        }
        std::printf("%s the_fixture_gives_its_json_and_its_ids\n", failures == before ? "ok  " : "FAIL");
        ++ran;
    }
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("query: ok (%d tests)\n", ran);
    return 0;
}
