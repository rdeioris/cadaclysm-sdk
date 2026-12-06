// Point, edge and face queries -- at parity with the Python reference's tests in
// test_cadaclysm_blacksmith.py (test_a_point_on_a_face_reads_inside_boundary_or_off ..
// test_area_properties_of_a_plate_with_a_hole), every figure a closed form written out here: a
// cube's faces and edges, a bored cube's hole and wall, a pocketed block's concave edges, a
// filleted cube's one tangent group, angles between faces, edges and points, and a plate's area
// properties, with the refusals. Needs the kernel library and a license; the exit code is the
// verdict.
//
//     cadaclysm_inspect_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <limits>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Vec3;
using Indices = std::vector<std::uint32_t>;

static int failures = 0;
static const double PI = 3.14159265358979323846;
static const double HALF_PI = PI / 2.0;
static const double INF_VALUE = std::numeric_limits<double>::infinity();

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

// The call must have been refused with a message that starts with `want`.
template <class T>
static void refused(const Result<T>& r, const std::string& want, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& got = r.error().message;
    check(got.compare(0, want.size(), want) == 0, what + ": refused with \"" + got + "\", wanted \"" + want + "...\"");
}

static std::string show(const bs::FacePoint& f) {
    return "FacePoint(" + std::to_string(f.point[0]) + ", " + std::to_string(f.point[1]) + ", " + std::to_string(f.point[2]) + ", distance " +
           std::to_string(f.distance) + ", " + f.where + ")";
}

static std::string list(const Indices& v) {
    std::string out;
    for (std::uint32_t i : v) out += (out.empty() ? "" : ", ") + std::to_string(i);
    return "[" + out + "]";
}

static bs::Solid cube() { return must(bs::Solid::cuboid(2, 2, 2), "cuboid"); }

// The face of `solid` whose inner point is highest.
static std::uint32_t top_face(const bs::Solid& solid) {
    std::uint32_t best = 0;
    double highest = -INF_VALUE;
    for (std::uint32_t f = 0; f < solid.face_count(); ++f) {
        double z = must(solid.face_inner_point(f), "face_inner_point").point[2];
        if (z > highest) {
            highest = z;
            best = f;
        }
    }
    return best;
}

// The 2 x 2 x 2 cube about the origin with a bore of radius 0.5 along z through it.
static bs::Solid bored_cube() {
    bs::Solid rod = must(must(bs::Solid::cylinder(0.5, 4), "cylinder").translate(0, 0, -2), "translate");
    return must(cube().cut(rod, std::nullopt), "cut");
}

// The first face whose smallest radius is finite.
static std::uint32_t curved_face(const bs::Solid& solid) {
    for (std::uint32_t f = 0; f < solid.face_count(); ++f) {
        if (must(solid.face_minimum_radius(f), "face_minimum_radius").radius < INF_VALUE) return f;
    }
    std::fprintf(stderr, "FAIL: no curved face\n");
    std::exit(1);
}

static Result<void> a_point_on_a_face_reads_inside_boundary_or_off() {
    bs::Solid box = cube();
    std::uint32_t top = top_face(box);
    CADACLYSM_TRY(inner, box.face_inner_point(top));
    check(inner.where == "inside" && inner.distance < 1e-12, "inner point: " + show(inner));
    CADACLYSM_TRY(in, box.face_point(top, Vec3{0.2, 0.1, 1.0}));
    check(in.where == "inside", "on the top face: " + show(in));
    CADACLYSM_TRY(rim, box.face_point(top, Vec3{1.0, 0.1, 1.0}, 1e-6));
    check(rim.where == "boundary", "on its edge: " + show(rim));
    CADACLYSM_TRY(off, box.face_point(top, Vec3{0.2, 0.1, 1.5}));
    check(off.where == "off" && within(off.distance, 0.5, 1e-12) && within(off.point[2], 1.0, 1e-12), "above it: " + show(off));
    // 1e-3 above the face: off at 1e-4, on at 1e-2.
    CADACLYSM_TRY(tight, box.face_point(top, Vec3{0.2, 0.1, 1.001}, 1e-4));
    check(tight.where == "off", "1e-3 above at 1e-4: " + show(tight));
    CADACLYSM_TRY(loose, box.face_point(top, Vec3{0.2, 0.1, 1.001}, 1e-2));
    check(loose.where == "inside", "1e-3 above at 1e-2: " + show(loose));
    CADACLYSM_TRY(size, box.face_size(top));
    check(within(size[0], 2, 1e-9) && within(size[1], 2, 1e-9), "face_size " + std::to_string(size[0]) + " x " + std::to_string(size[1]));
    // The bored cube's top face: a point in the hole is on the plane but off the face.
    bs::Solid bored = bored_cube();
    std::uint32_t lid = top_face(bored);
    CADACLYSM_TRY(hole, bored.face_point(lid, Vec3{0.0, 0.0, 1.0}));
    check(hole.where == "off", "in the hole: " + show(hole));
    CADACLYSM_TRY(lip, bored.face_point(lid, Vec3{0.5, 0.0, 1.0}, 1e-6));
    check(lip.where == "boundary", "on the hole's rim: " + show(lip));
    refused(box.face_point(99, Vec3{0, 0, 0}), "face_point: face 99 of ", "face_point past the end");
    refused(box.face_point(0, Vec3{0, 0, 0}, -1.0), "face_point: tolerance must be positive and finite", "face_point at -1");
    refused(box.face_inner_point(6), "face_inner_point: face 6 of 6", "face_inner_point past the end");
    refused(box.face_size(6), "face_size: face 6 of 6", "face_size past the end");
    return {};
}

static Result<void> a_point_on_an_edge_and_its_parameter() {
    bs::Solid box = cube();
    CADACLYSM_TRY(mid, box.edge_inner_point(0));
    check(mid.on && mid.distance == 0.0, "edge_inner_point on, at 0");
    CADACLYSM_TRY(again, box.edge_point(0, mid.point));
    check(again.on, "the inner point is on its edge");
    Vec3 far = {3 * mid.point[0] + 1, 3 * mid.point[1] + 1, 3 * mid.point[2] + 1};
    CADACLYSM_TRY(e, box.edge_point(0, far));
    check(!e.on && e.distance > 0.5, "a far point is off the edge");
    CADACLYSM_TRY(foot, box.edge_closest_point(0, far));
    check(e.t == foot.t && e.point == foot.point && e.distance == foot.distance, "edge_point agrees with edge_closest_point");
    refused(box.edge_point(12, far), "edge_point: edge 12 of 12", "edge_point past the end");
    refused(box.edge_inner_point(12), "edge_inner_point: edge 12 of 12", "edge_inner_point past the end");
    return {};
}

static Result<void> edge_convexity_on_a_box_and_a_pocket() {
    bs::Solid box = cube();
    CADACLYSM_TRY(kinds, box.edges_convexity());
    check(kinds == std::vector<std::string>(12, "convex"), "a cube's 12 edges are convex");
    CADACLYSM_TRY(convex, box.edges().convex().all());
    Indices all;
    for (std::uint32_t i = 0; i < 12; ++i) all.push_back(i);
    check(convex == all, "edges().convex() " + list(convex));
    CADACLYSM_TRY(concave, box.edges().concave().all());
    check(concave.empty(), "edges().concave() " + list(concave));
    CADACLYSM_TRY(c, box.edge_convexity(3, 0.0));
    check(c.kind == "convex" && c.samples == 16, "edge 3: " + c.kind + " at " + std::to_string(c.samples));
    check(within(c.angle_min, HALF_PI, 1e-12) && within(c.angle_max, HALF_PI, 1e-12),
          "edge 3 turns " + std::to_string(c.angle_min) + " .. " + std::to_string(c.angle_max));
    // A pocket's floor edges and its inside corners are concave: four and four.
    bs::Solid block = must(must(bs::Solid::cuboid(40, 30, 10), "block").translate(0, 0, 5), "translate");
    bs::Solid pocket = must(must(bs::Solid::cuboid(20, 10, 8), "pocket").translate(0, 0, 6), "translate");
    bs::Solid pocketed = must(block.cut(pocket, std::nullopt), "cut");
    CADACLYSM_TRY(inside, pocketed.edges().concave().all());
    check(inside.size() == 8, "a pocket's concave edges " + list(inside));
    refused(box.edges_convexity(-0.1), "edges_convexity: the angular tolerance -0.1 is not in [0, pi/2)", "edges_convexity at -0.1");
    refused(box.edge_convexity(12), "edge_convexity: edge 12 of 12", "edge_convexity past the end");
    return {};
}

static Result<void> tangent_chains_split_a_box_and_join_a_filleted_one() {
    bs::Solid box = cube();
    CADACLYSM_TRY(groups, box.tangent_face_groups());
    bool alone = groups.size() == 6;
    for (std::size_t g = 0; alone && g < groups.size(); ++g) alone = groups[g] == Indices{static_cast<std::uint32_t>(g)};
    check(alone, "a cube's six faces are six groups");
    CADACLYSM_TRY(faces, box.tangent_faces(2));
    check(faces == Indices{2}, "tangent_faces(2) " + list(faces));
    CADACLYSM_TRY(edges, box.tangent_edges(4));
    check(edges == Indices{4}, "tangent_edges(4) " + list(edges));
    Indices all;
    for (std::uint32_t i = 0; i < 12; ++i) all.push_back(i);
    CADACLYSM_TRY(rounded, box.fillet(all, 0.3));
    std::uint32_t n = rounded.face_count();
    Indices every;
    for (std::uint32_t f = 0; f < n; ++f) every.push_back(f);
    CADACLYSM_TRY(one, rounded.tangent_face_groups());
    check(one.size() == 1 && one[0] == every, "a filleted cube is one group of " + std::to_string(n));
    CADACLYSM_TRY(reached, rounded.tangent_faces(0));
    check(!reached.empty() && reached[0] == 0, "tangent_faces starts at its face");
    std::sort(reached.begin(), reached.end());
    check(reached == every, "tangent_faces(0) reaches every face " + list(reached));
    refused(box.tangent_faces(6), "tangent_faces: face 6 of 6", "tangent_faces past the end");
    refused(box.tangent_edges(12), "tangent_edges: edge 12 of 12", "tangent_edges past the end");
    refused(box.tangent_face_groups(2.0), "tangent_face_groups: the angular tolerance 2 is not in [0, pi/2)", "tangent_face_groups at 2");
    return {};
}

static Result<void> angles_between_faces_edges_and_points() {
    bs::Solid box = cube();
    std::vector<double> angles;
    for (std::uint32_t f = 0; f < 6; ++f) {
        CADACLYSM_TRY(a, box.angle_to("face", 0, box, "face", f));
        angles.push_back(a.angle);
    }
    std::sort(angles.begin(), angles.end());
    const std::array<double, 6> want = {0, HALF_PI, HALF_PI, HALF_PI, HALF_PI, PI};
    for (std::size_t i = 0; i < 6; ++i) check(within(angles[i], want[i], 1e-12), "face 0's angle " + std::to_string(i) + ": " + std::to_string(angles[i]));
    CADACLYSM_TRY(same, box.angle_to("face", 0, box, "face", 0));
    check(same.kind == "planes", "two faces are planes: " + same.kind);
    CADACLYSM_TRY(edge_face, box.angle_to("edge", 0, box, "face", 0));
    check(edge_face.kind == "line_plane", "an edge and a face: " + edge_face.kind);
    // A cylinder's axis to its cap: square.
    bs::Solid rod = must(bs::Solid::cylinder(1, 3), "cylinder");
    std::uint32_t side = curved_face(rod);
    std::uint32_t cap = side == 0 ? 1 : 0;
    CADACLYSM_TRY(square, rod.angle_to("face", side, rod, "face", cap));
    check(square.kind == "line_plane" && within(square.angle, HALF_PI, 1e-12), "a cylinder's axis to its cap: " + std::to_string(square.angle));
    CADACLYSM_TRY(right, bs::angle(Vec3{1, 0, 0}, Vec3{0, 0, 0}, Vec3{0, 3, 0}));
    check(within(right, HALF_PI, 1e-15), "angle of three points, square: " + std::to_string(right));
    CADACLYSM_TRY(straight, bs::angle(Vec3{1, 0, 0}, Vec3{0, 0, 0}, Vec3{-2, 0, 0}));
    check(within(straight, PI, 1e-15), "angle of three points, straight: " + std::to_string(straight));
    refused(bs::angle(Vec3{0, 0, 0}, Vec3{0, 0, 0}, Vec3{1, 0, 0}), "angle_points: ", "an arm of no length");
    refused(box.angle_to("vertex", 0, box, "face", 0), "angle_between: a kind is 'face' or 'edge'", "a vertex");
    bs::Solid ball = must(bs::Solid::sphere(1), "sphere");
    refused(ball.angle_to("face", 0, box, "face", 0), "angle_between: face 0 is neither planar nor has an axis", "a sphere's face");
    return {};
}

static Result<void> minimum_radius_of_a_bore_and_a_plane() {
    bs::Solid bored = bored_cube();
    CADACLYSM_TRY(r, bored.face_minimum_radius(curved_face(bored)));
    check(within(r.radius, 0.5, 1e-9) && within(r.curvature, -2.0, 1e-9),
          "the bore's wall: radius " + std::to_string(r.radius) + ", curvature " + std::to_string(r.curvature));
    double length = std::sqrt(r.direction[0] * r.direction[0] + r.direction[1] * r.direction[1] + r.direction[2] * r.direction[2]);
    check(within(length, 1.0, 1e-9) && within(std::hypot(r.at[0], r.at[1]), 0.5, 1e-9), "the wall's direction is unit, its point on the bore");
    bs::Solid box = cube();
    CADACLYSM_TRY(flat, box.face_minimum_radius(0));
    check(flat.radius == INF_VALUE && flat.curvature == 0.0, "a plane: radius " + std::to_string(flat.radius));
    refused(box.face_minimum_radius(6), "face_minimum_radius: face 6 of 6", "face_minimum_radius past the end");
    return {};
}

static Result<void> area_properties_of_a_plate_with_a_hole() {
    CADACLYSM_TRY(plate, bs::Profile::rect(6, 2));
    CADACLYSM_TRY(rect, plate.area_properties());
    check(rect.accuracy_met && within(rect.area, 12, 1e-12) && within(rect.perimeter, 16, 1e-12),
          "a 6 x 2 rectangle: area " + std::to_string(rect.area) + ", perimeter " + std::to_string(rect.perimeter));
    check(within(rect.second_moments[0], 4, 1e-12) && within(rect.second_moments[1], 36, 1e-12) && within(rect.second_moments[2], 0, 1e-12),
          "its second moments " + std::to_string(rect.second_moments[0]) + ", " + std::to_string(rect.second_moments[1]) + ", " +
              std::to_string(rect.second_moments[2]));
    check(within(rect.principal_moments[0], 4, 1e-12) && within(rect.principal_moments[1], 36, 1e-12), "its principal moments");
    // Ixx (4) is the smaller: its axis is x, the second the first turned +90 degrees.
    const bs::Vec2& x = rect.principal_axes[0];
    const bs::Vec2& y = rect.principal_axes[1];
    check(within(std::fabs(x[0]), 1, 1e-12) && within(y[0], -x[1], 1e-12) && within(y[1], x[0], 1e-12), "its principal axes");
    CADACLYSM_TRY(hole, bs::Profile::circle(0.5));
    CADACLYSM_TRY(holed_plate, plate.with_hole(hole));
    CADACLYSM_TRY(holed, holed_plate.area_properties());
    check(within(holed.area, 12 - PI / 4, 1e-9), "with a hole: area " + std::to_string(holed.area));
    check(within(holed.perimeter, 16 + PI, 1e-9), "with a hole: perimeter " + std::to_string(holed.perimeter));
    check(within(holed.second_moments[0], 4 - PI * std::pow(0.5, 4) / 4, 1e-9), "with a hole: Ixx " + std::to_string(holed.second_moments[0]));
    check(std::fabs(holed.centroid[0]) < 1e-12 && std::fabs(holed.centroid[1]) < 1e-12, "with a hole: the centroid at the origin");
    refused(plate.area_properties(2.0), "profile_area_properties: accuracy 2 is not in (0, 1)", "area_properties at 2");
    return {};
}

// Each Bezier's segment (1.36): one per Bezier, in order, a segment split into several Beziers
// repeating its index; a rectangle's four sides are 0..3, a hole's follow on.
static Result<void> bezier_segments_number_each_bezier() {
    CADACLYSM_TRY(plate, bs::Profile::rect(6, 2));
    CADACLYSM_TRY(rect_b, plate.beziers());
    CADACLYSM_TRY(rect_s, plate.bezier_segments());
    check(rect_s == (std::vector<std::uint32_t>{0, 1, 2, 3}) && rect_s.size() == rect_b.size() / 16,
          "a rectangle's segments 0..3, got " + std::to_string(rect_s.size()));
    CADACLYSM_TRY(hole, bs::Profile::circle(0.5));
    CADACLYSM_TRY(holed, plate.with_hole(hole));
    CADACLYSM_TRY(holed_b, holed.beziers());
    CADACLYSM_TRY(holed_s, holed.bezier_segments());
    check(holed_s.size() == holed_b.size() / 16 && holed_s.size() > rect_s.size(), "a holed plate: one segment index a Bezier");
    check(holed_s.back() > rect_s.back(), "the hole's segments are numbered on from the outline's");
    // A three-quarter arc is one segment in several Beziers: its index repeats.
    CADACLYSM_TRY(arc, bs::Profile::arc({0, 0}, 2, 0, 1.5 * PI));
    CADACLYSM_TRY(arc_b, arc.beziers());
    CADACLYSM_TRY(arc_s, arc.bezier_segments());
    check(arc_s.size() == arc_b.size() / 16 && arc_s.size() > 1, "an arc splits into several Beziers: " + std::to_string(arc_s.size()));
    bool repeats = false;
    for (std::size_t i = 1; i < arc_s.size(); ++i) repeats = repeats || arc_s[i] == arc_s[i - 1];
    check(repeats, "a split segment repeats its index");
    return {};
}

// The face whose outward normal (by face_frame) leans furthest along `direction`.
static std::uint32_t face_toward(const bs::Solid& solid, const Vec3& direction) {
    std::uint32_t best = 0;
    double lean = -INF_VALUE;
    for (std::uint32_t f = 0; f < solid.face_count(); ++f) {
        Vec3 z = must(solid.face_frame(f), "face_frame").z();
        double l = z[0] * direction[0] + z[1] * direction[1] + z[2] * direction[2];
        if (l > lean) {
            best = f;
            lean = l;
        }
    }
    return best;
}

// The straight edge whose axis_of_edge starts on the line through `position` (NaN: any) and runs
// along `direction` (either way).
static std::uint32_t line_edge(const bs::Solid& solid, const Vec3& position, const Vec3& direction) {
    std::vector<bs::Edge> edges = must(solid.edge_rows(), "edges");
    for (std::uint32_t e = 0; e < edges.size(); ++e) {
        Result<bs::Ray> ax = solid.axis_of_edge(e);
        if (!ax) continue;
        Vec3 p = ax->position(), d = ax->direction();
        bool on = true;
        for (int i = 0; i < 3; ++i) {
            if (!std::isnan(position[i]) && !(std::fabs(p[i] - position[i]) < 1e-9)) on = false;
        }
        if (on && std::fabs(std::fabs(d[0] * direction[0] + d[1] * direction[1] + d[2] * direction[2]) - 1) < 1e-9) return e;
    }
    std::fprintf(stderr, "FAIL: no such edge\n");
    std::exit(1);
}

static std::vector<std::string> hit_kinds(const std::vector<bs::SurfaceHit>& hits) {
    std::vector<std::string> out;
    for (const bs::SurfaceHit& h : hits) out.push_back(h.kind);
    return out;
}

static bool near3(const Vec3& a, const Vec3& b, double tol) {
    return within(a[0], b[0], tol) && within(a[1], b[1], tol) && within(a[2], b[2], tol);
}

// Python's test_face_geometry_surface_pairs_entity_distance_and_references.
static Result<void> face_geometry_references() {
    const double nan = std::nan("");
    using Kinds = std::vector<std::string>;
    // 1. A face's surface as data.
    CADACLYSM_TRY(cyl, bs::Solid::cylinder(2.5, 4));
    auto kinds_of = [](const bs::Solid& s) {
        Kinds kinds;
        for (std::uint32_t f = 0; f < s.face_count(); ++f) kinds.push_back(must(s.face_geometry(f), "face_geometry").kind);
        return kinds;
    };
    Kinds kinds = kinds_of(cyl);
    Kinds sorted = kinds;
    std::sort(sorted.begin(), sorted.end());
    check(sorted == Kinds{"cylinder", "plane", "plane"}, "cylinder face kinds");
    const std::uint32_t wall = static_cast<std::uint32_t>(std::find(kinds.begin(), kinds.end(), "cylinder") - kinds.begin());
    const std::uint32_t flat = static_cast<std::uint32_t>(std::find(kinds.begin(), kinds.end(), "plane") - kinds.begin());
    CADACLYSM_TRY(g, cyl.face_geometry(wall));
    check(g.radius && within(*g.radius, 2.5, 1e-12), "wall radius");
    check(g.frame && within(std::fabs(g.frame->z()[2]), 1, 1e-12) && !g.half_angle, "wall frame");
    CADACLYSM_TRY(ax, cyl.axis_of_face(wall));
    check(within(ax.position()[0], 0, 1e-12) && within(ax.position()[1], 0, 1e-12) && within(std::fabs(ax.direction()[2]), 1, 1e-12),
          "wall axis");
    check(g.axis().has_value() && !must(cyl.face_geometry(flat), "face_geometry").axis().has_value(), "axes of the wall and a plane");
    refused(cyl.face_geometry(99), "face_geometry: ", "face_geometry(99)");
    refused(cyl.axis_of_face(flat), "axis_of_face: ", "axis_of_face(plane)");

    // 2. Exact surface pairs.
    CADACLYSM_TRY(xy, bs::Frame::xy());
    CADACLYSM_TRY(xz, bs::Frame::xz());
    const double c45 = std::cos(PI / 4);
    CADACLYSM_TRY(hits, bs::Surface::plane(xy).intersect(bs::Surface::plane(xz), 1e-9));
    check(hit_kinds(hits) == Kinds{"line"}, "plane-plane: one line");
    if (hits.size() == 1) {
        check(within(std::fabs((*hits[0].direction)[0]), 1, 1e-12) && near3(*hits[0].point, {0, 0, 0}, 1e-9) && hits[0].curve.has_value(),
              "plane-plane line");
    }
    CADACLYSM_TRY(tilted, bs::Frame::make({0, 0, 0}, {1, 0, 0}, {0, c45, c45}, {0, -c45, c45}));
    CADACLYSM_TRY(ellipse, bs::Surface::plane(tilted).intersect(bs::Surface::cylinder(xy, 2), 1e-9));
    check(hit_kinds(ellipse) == Kinds{"ellipse"}, "tilted plane-cylinder: one ellipse");
    if (ellipse.size() == 1) {
        double r1 = *ellipse[0].r1, r2 = *ellipse[0].r2;
        check(within((std::max)(r1, r2), 2 / c45, 1e-9) && within((std::min)(r1, r2), 2, 1e-9), "ellipse radii");
    }
    bs::Surface ball = bs::Surface::sphere(xy, 5);
    CADACLYSM_TRY(z3, bs::Frame::xy({0, 0, 3}));
    CADACLYSM_TRY(circle, bs::Surface::plane(z3).intersect(ball, 1e-9));
    check(hit_kinds(circle) == Kinds{"circle"} && within(*circle[0].radius, 4, 1e-9) && within(circle[0].frame->origin()[2], 3, 1e-9),
          "plane-sphere circle");
    CADACLYSM_TRY(z5, bs::Frame::xy({0, 0, 5}));
    CADACLYSM_TRY(touch, bs::Surface::plane(z5).intersect(ball, 1e-9));
    check(hit_kinds(touch) == Kinds{"point"} && near3(*touch[0].point, {0, 0, 5}, 1e-6) && touch[0].tangent, "plane-sphere touch");
    CADACLYSM_TRY(z6, bs::Frame::xy({0, 0, 6}));
    CADACLYSM_TRY(miss, bs::Surface::plane(z6).intersect(ball, 1e-9));
    check(miss.empty(), "plane past the sphere: no hits");
    CADACLYSM_TRY(spheres, ball.intersect(bs::Surface::sphere(z6, 5), 1e-9));
    check(hit_kinds(spheres) == Kinds{"circle"} && within(*spheres[0].radius, 4, 1e-9), "sphere-sphere circle");
    CADACLYSM_TRY(same, bs::Surface::plane(xy).intersect(bs::Surface::plane(xy), 1e-9));
    check(hit_kinds(same) == Kinds{"coincident"}, "plane-plane coincident");
    refused(bs::Surface::sphere(xy, -1).intersect(ball, 1e-9), "surface_intersect: ", "a negative sphere");

    // 3. Distance between chosen faces, edges and vertices.
    CADACLYSM_TRY(a, bs::Solid::cuboid(2, 2, 2));
    CADACLYSM_TRY(b, a.translate(5, 0, 0));
    const std::uint32_t fa = face_toward(a, {1, 0, 0}), fb = face_toward(b, {-1, 0, 0});
    CADACLYSM_TRY(d, a.entity_distance("face", fa, b, "face", fb, 1e-6));
    check(within(d.distance, 3, 1e-6) && within(d.point_a[0], 1, 1e-9) && within(d.point_b[0], 4, 1e-9), "face-face distance");
    check(!std::isnan(d.parameters_a[0]) && d.refined, "face-face parameters and refined");
    CADACLYSM_TRY(own, a.entity_distance("face", fa, a, "face", face_toward(a, {-1, 0, 0}), 1e-6));
    check(within(own.distance, 2, 1e-6), "own faces");
    const std::uint32_t side = line_edge(a, {1, nan, nan}, {0, 0, 1});
    CADACLYSM_TRY(de, a.entity_distance("edge", side, b, "face", fb, 1e-6));
    check(within(de.distance, 3, 1e-9) && !std::isnan(de.parameters_a[0]), "edge-face distance");
    CADACLYSM_TRY(db, a.entity_distance("body", 0, b, "body", 0, 1e-6));
    check(within(db.distance, 3, 1e-6), "body-body distance");
    refused(a.entity_distance("face", 99, b, "body", 0), "entity_distance: ", "entity_distance face 99");

    // 4. Reference planes, axes and points off a cube.
    const bs::Solid& cube = a;
    const std::uint32_t top = face_toward(a, {0, 0, 1});
    const std::uint32_t e = line_edge(cube, {nan, 1, 1}, {1, 0, 0});
    CADACLYSM_TRY(f0, cube.frame_at_angle(e, 0, top));
    check(near3(f0.z(), {0, 0, 1}, 1e-12), "frame_at_angle 0");
    CADACLYSM_TRY(f90, cube.frame_at_angle(e, HALF_PI, top));
    check(within(std::fabs(f90.z()[1]), 1, 1e-12) && within(f90.origin()[1], 1, 1e-12), "frame_at_angle 90");
    CADACLYSM_TRY(t, cube.frame_tangent(top, {0.3, 0.2, 5}));
    check(within(t.origin()[2], 1, 1e-12) && near3(t.z(), {0, 0, 1}, 1e-12), "frame_tangent");
    const std::uint32_t other = line_edge(cube, {nan, -1, 1}, {1, 0, 0});
    CADACLYSM_TRY(through, cube.frame_through_edges(e, other));
    check(within(std::fabs(through.z()[2]), 1, 1e-12) && within(through.origin()[2], 1, 1e-12), "frame_through_edges");
    CADACLYSM_TRY(normal, cube.frame_normal_to_edge(e, 0.5));
    check(within(std::fabs(normal.z()[0]), 1, 1e-12), "frame_normal_to_edge");
    CADACLYSM_TRY(z1, bs::Frame::xy({0, 0, 1}));
    CADACLYSM_TRY(y2, bs::Frame::xz({0, 2, 0}));
    CADACLYSM_TRY(meet, bs::Frame::axis_of_planes(z1, y2));
    check(within(meet.position()[1], 2, 1e-12) && within(meet.position()[2], 1, 1e-12) && within(std::fabs(meet.direction()[0]), 1, 1e-12),
          "axis_of_planes");
    refused(bs::Frame::axis_of_planes(xy, z1), "axis_of_planes: ", "parallel planes");
    CADACLYSM_TRY(up, cube.axis_normal(top, {0.1, 0.1, 9}));
    check(within(up.direction()[2], 1, 1e-12), "axis_normal");
    CADACLYSM_TRY(x2, bs::Frame::yz({2, 0, 0}));
    CADACLYSM_TRY(y3, bs::Frame::xz({0, 3, 0}));
    CADACLYSM_TRY(p, bs::Frame::point_three_planes(z1, x2, y3));
    check(near3(p, {2, 3, 1}, 1e-12), "point_three_planes");
    CADACLYSM_TRY(quarter, bs::Frame::yz({0.25, 0, 0}));
    CADACLYSM_TRY(pe, cube.point_edge_plane(e, quarter));
    check(near3(pe, {0.25, 1, 1}, 1e-12), "point_edge_plane");
    const std::uint32_t across = line_edge(cube, {1, nan, 1}, {0, 1, 0});
    CADACLYSM_TRY(corner, cube.point_edge_edge(e, across, 1e-9));
    check(near3(corner, {1, 1, 1}, 1e-12), "point_edge_edge");
    Result<Vec3> parallel = cube.point_edge_edge(e, other, 1e-9);
    check(!parallel && parallel.error().message.find("parallel") != std::string::npos, "point_edge_edge of parallel edges");
    CADACLYSM_TRY(tube, bs::Solid::cylinder(2, 3));
    std::vector<bs::Edge> tube_edges = must(tube.edge_rows(), "edges");
    std::uint32_t ring = 0;
    while (ring < tube_edges.size() && tube_edges[ring].kind != "circle") ++ring;
    check(ring < tube_edges.size(), "the tube has a circle edge");
    CADACLYSM_TRY(centre, tube.point_centre(ring));
    check(within(centre[0], 0, 1e-12) && within(centre[1], 0, 1e-12), "point_centre");
    CADACLYSM_TRY(ring_axis, tube.axis_of_edge(ring));
    check(within(std::fabs(ring_axis.direction()[2]), 1, 1e-12), "axis_of_edge of a circle");
    Kinds tube_kinds = kinds_of(tube);
    const std::uint32_t tw = static_cast<std::uint32_t>(std::find(tube_kinds.begin(), tube_kinds.end(), "cylinder") - tube_kinds.begin());
    CADACLYSM_TRY(tt, tube.frame_tangent(tw, {5, 0, 1}));
    check(within(tt.origin()[0], 2, 1e-9) && near3(tt.z(), {1, 0, 0}, 1e-9), "frame_tangent on the tube");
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
        {"a_point_on_a_face_reads_inside_boundary_or_off", a_point_on_a_face_reads_inside_boundary_or_off},
        {"a_point_on_an_edge_and_its_parameter", a_point_on_an_edge_and_its_parameter},
        {"edge_convexity_on_a_box_and_a_pocket", edge_convexity_on_a_box_and_a_pocket},
        {"tangent_chains_split_a_box_and_join_a_filleted_one", tangent_chains_split_a_box_and_join_a_filleted_one},
        {"angles_between_faces_edges_and_points", angles_between_faces_edges_and_points},
        {"minimum_radius_of_a_bore_and_a_plane", minimum_radius_of_a_bore_and_a_plane},
        {"area_properties_of_a_plate_with_a_hole", area_properties_of_a_plate_with_a_hole},
        {"bezier_segments_number_each_bezier", bezier_segments_number_each_bezier},
        {"face_geometry_references", face_geometry_references},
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
    std::printf("point, edge and face queries: ok\n");
    return 0;
}
