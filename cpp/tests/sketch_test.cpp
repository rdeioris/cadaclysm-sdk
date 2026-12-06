// The 2D constraint sketcher -- Sketch, SketchRect, SolveReport, Dof and PartDof over the
// cadaclysm_blacksmith_sketch_* calls -- at parity with the Python reference's test_a_sketch_*
// tests in test_cadaclysm_blacksmith.py: facts S1-S8 and S10-S12 of the sketch-constraints
// plan, the same values. Every type is spelled out (no `auto`). Needs the kernel library and a
// license; the exit code is the verdict.
//
//     cadaclysm_sketch_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <limits>
#include <map>
#include <optional>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Error;
using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Vec2;

typedef std::vector<std::uint32_t> Ids;

static int failures = 0;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

// A value the test cannot go on without: a refusal ends the run.
template <class T>
static T take(Result<T> r, const std::string& what) {
    if (!r) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
    return std::move(r).value();
}

static void take_void(const Result<void>& r, const std::string& what) {
    if (!r) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
}

// Error stays an aggregate: it brace-initialises with and without `ids`, from a return
// statement too, and ids start empty. (Designated initialisers are C++20; checked separately.)
static Error aggregate_error() { return {"x", cadaclysm::Origin::kernel}; }
static void error_is_an_aggregate() {
    Error one{"one"};
    Error two{"two", cadaclysm::Origin::view};
    Error three{"three", cadaclysm::Origin::kernel, Ids({1, 2})};
    check(one.ids.empty() && two.ids.empty() && aggregate_error().ids.empty(), "Error ids start empty");
    check(two.origin == cadaclysm::Origin::view && three.ids == Ids({1, 2}), "Error brace-init keeps its fields");
}

static Ids sorted(Ids ids) {
    std::sort(ids.begin(), ids.end());
    return ids;
}

static bool near(double got, double want, double tol) { return std::fabs(got - want) <= tol; }

enum class Match { starts, contains };

// A refusal check that fails when nothing was refused: the call must have returned an error
// whose text matches. Returns the ids the refusal carried.
template <class T>
static Ids refused(const Result<T>& r, Match how, const std::string& want, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return Ids{};
    }
    const std::string& got = r.error().message;
    bool ok = how == Match::starts ? got.compare(0, want.size(), want) == 0 : got.find(want) != std::string::npos;
    check(ok, what + ": refused with \"" + got + "\", wanted \"" + want + "\"");
    return r.error().ids;
}

static bs::Sketch fresh() { return take(bs::Sketch::create(), "Sketch::create"); }

static Vec2 point_of(const bs::Sketch& s, std::uint32_t id) { return take(s.point(id), "point"); }

// S1
static void dimensions_a_plate_and_extrudes_it() {
    bs::Sketch s = fresh();
    bs::SketchRect rect = take(s.add_rect_at({0, 0}, {40, 30}), "add_rect_at");
    check(rect.corners.size() == 4 && rect.sides.size() == 4, "S1: a rect has 4 corners and 4 sides");
    take(s.fix(rect.corners[0]), "fix");
    std::uint32_t width = take(s.length(rect.sides[0], 60), "length width");
    take(s.length(rect.sides[1], 30), "length height");
    std::uint32_t centre = take(s.add_point(30, 15), "add_point");
    std::uint32_t hole = take(s.add_circle(centre, 5), "add_circle");
    take(s.radius_of(hole, 5), "radius_of");
    bs::SolveReport report = take(s.solve(), "solve");
    check(report.converged() && report.status == "converged", "S1: solve converged");
    check(report.ids.empty(), "S1: a converged solve names no ids");
    Vec2 corner = point_of(s, rect.corners[1]);
    check(near(corner[0], 60.0, 1e-9) && near(corner[1], 0.0, 1e-9), "S1: corner 1 is at (60, 0)");
    check(take(s.constraint_kind(width), "constraint_kind") == "length", "S1: the width is a length");
    std::optional<double> value = take(s.constraint_value(width), "constraint_value");
    check(value.has_value() && *value == 60.0, "S1: the width reads 60");
    bs::Dof dof = take(s.diagnose(), "diagnose");
    check(dof.free == 2 && dof.state == "under", "S1: free 2, under");
    std::vector<bs::Profile> profiles = take(s.profiles(1e-9), "profiles");
    check(profiles.size() == 1, "S1: one profile");
    if (profiles.size() != 1) return;
    bs::Solid body = take(bs::Solid::extrude(profiles[0], take(bs::Frame::xy(), "Frame::xy"), 10), "extrude");
    check(take(body.mass(), "mass").volume > 0.0, "S1: the extrusion has volume");
}

// S2
static void refuses_a_conflict_with_ids() {
    bs::Sketch s = fresh();
    bs::SketchRect rect = take(s.add_rect_at({0, 0}, {40, 30}), "add_rect_at");
    take(s.fix(rect.corners[0]), "fix");
    take(s.length(rect.sides[0], 40), "length");
    take(s.length(rect.sides[1], 30), "length");
    Ids over = refused(s.distance(rect.corners[0], rect.corners[2], 10), Match::starts, "sketch_constrain: over-constrained",
                       "S2 distance");
    check(over == Ids({0, 1, 5, 6}), "S2: the conflict names constraints 0, 1, 5, 6");
    check(take(s.constraints(), "constraints").size() == 7, "S2: a refused constraint leaves 7");
    Ids holders =
        refused(s.remove_entity(rect.corners[0]), Match::starts, "sketch_remove_entity: point", "S2 remove_entity");
    check(sorted(holders) == sorted(Ids({rect.sides[0], rect.sides[3]})), "S2: the sides holding the corner are named");
    Ids none = refused(s.kind(9999), Match::contains, "sketch_kind", "S2 kind(9999)");
    check(none.empty(), "S2: kind(9999) carries no ids");
    s.close();
    refused(s.solve(), Match::starts, "sketch: closed", "S2 solve after close");
    check(s.closed(), "S2: closed() after close()");
    s.close();  // a second close is a no-op
}

// S3
static void drag_moves_the_point_it_holds() {
    bs::Sketch s = fresh();
    bs::SketchRect rect = take(s.add_rect_at({0, 0}, {40, 30}), "add_rect_at");
    std::vector<std::pair<std::uint32_t, Vec2>> moves;
    moves.push_back(std::make_pair(rect.corners[0], Vec2{5.0, 5.0}));
    bs::SolveReport r = take(s.drag(moves), "drag");
    check(r.converged() && r.ids.empty(), "S3: the drag converged with no ids");
    Vec2 p = point_of(s, rect.corners[0]);
    check(near(p[0], 5.0, 1e-9) && near(p[1], 5.0, 1e-9), "S3: the corner is at (5, 5)");
    check(near(point_of(s, rect.corners[1])[1], 5.0, 1e-9), "S3: the side stays level");
}

// S4
static void reference_follows_its_source() {
    bs::Sketch plate = fresh();
    bs::Sketch boss = fresh();
    bs::SketchRect rect = take(plate.add_rect_at({0, 0}, {40, 30}), "add_rect_at");
    take(plate.fix(rect.corners[0]), "fix");
    std::uint32_t width = take(plate.length(rect.sides[0], 40), "length");
    take(plate.length(rect.sides[1], 30), "length");
    std::uint32_t edge = take(boss.reference(plate, rect.sides[1]), "reference");
    check(take(boss.is_reference(edge), "is_reference") && take(boss.is_construction(edge), "is_construction"),
          "S4: the edge is a reference and construction");
    std::uint32_t o = take(boss.add_point(130, 15), "add_point");
    std::uint32_t hole = take(boss.add_circle(o, 12), "add_circle");
    take(boss.radius_of(hole, 12), "radius_of");
    take(boss.point_line_distance(o, edge, 100), "point_line_distance");
    check(near(point_of(boss, o)[0], 140.0, 1e-9), "S4: o.x is 140");
    check(take(boss.profiles(1e-9), "profiles").size() == 1, "S4: the reference is not part of a profile");
    check(take(plate.set_value(width, 60), "set_value").converged(), "S4: the plate re-solves");
    bs::SolveReport r = take(boss.update_reference(edge, plate), "update_reference");
    check(r.converged() && r.ids.empty(), "S4: update_reference converged with no ids");
    check(near(point_of(boss, o)[0], 160.0, 1e-9), "S4: o.x follows the plate to 160");
    Ids none = refused(boss.update_reference(o, plate), Match::starts, "sketch_update_reference: entity",
                       "S4 update_reference(o)");
    check(none.empty(), "S4: that refusal carries no ids");
    refused(boss.reference(boss, o), Match::contains, "cannot reference itself", "S4 reference(self)");
}

// S5
static void comes_from_a_profile_and_keeps_its_tangents() {
    bs::Profile slot = take(bs::Profile::slot({0, 0}, 60, 8), "Profile::slot");
    bs::Sketch s = take(bs::Sketch::from_profile(slot, true, 1e-9), "from_profile");
    int tangents = 0;
    bool joints = true;
    for (std::uint32_t c : take(s.constraints(), "constraints")) {
        if (take(s.constraint_kind(c), "constraint_kind") != "tangent") continue;
        ++tangents;
        joints = joints && take(s.is_joint_tangent(c), "is_joint_tangent");
    }
    check(tangents == 4 && joints, "S5: four tangent constraints, all joints");
    check(take(s.diagnose(), "diagnose").free == 4, "S5: free is 4");
}

// S6 and S7
static void reads_back_what_it_holds() {
    bs::Sketch s = fresh();
    std::uint32_t a = take(s.add_point(0, 0), "add_point a");
    std::uint32_t b = take(s.add_point(10, 0), "add_point b");
    std::uint32_t line = take(s.add_line(a, b), "add_line");
    check(take(s.kind(a), "kind") == "point" && take(s.kind(line), "kind") == "line", "S6: point and line kinds");
    check(take(s.entities(), "entities") == sorted(Ids({a, b, line})), "S6: entities are sorted a, b, line");
    check(take(s.ends(line), "ends") == Ids({a, b}), "S6: the line's ends are a, b");
    std::uint32_t c = take(s.add_circle(take(s.add_point(0, 20), "add_point"), 3), "add_circle");
    check(take(s.kind(c), "kind") == "circle", "S6: circle kind");
    check(take(s.radius(c), "radius") == 3.0, "S6: radius 3");
    check(take(s.kind(take(s.centre(c), "centre")), "kind") == "point", "S6: the centre is a point");
    take_void(s.set_radius(c, 4), "set_radius");
    check(take(s.radius(c), "radius") == 4.0, "S6: radius 4");
    take_void(s.set_point(b, 12, 0), "set_point");
    check(point_of(s, b) == Vec2({12.0, 0.0}), "S6: b is (12, 0)");
    take_void(s.set_construction(c), "set_construction");
    check(take(s.is_construction(c), "is_construction") && !take(s.is_reference(c), "is_reference"),
          "S6: c is construction, not a reference");
    std::uint32_t h = take(s.horizontal(a, b), "horizontal");
    check(take(s.constraint_kind(h), "constraint_kind") == "horizontal", "S6: horizontal kind");
    check(take(s.constraint_refs(h), "constraint_refs") == Ids({a, b}), "S6: horizontal refs a, b");
    check(!take(s.constraint_value(h), "constraint_value").has_value(), "S6: horizontal has no value");
    check(!take(s.constraint_driving(h), "constraint_driving"), "S6: horizontal is not driving");
    check(take(s.constraint_sense(h), "constraint_sense") == "auto", "S6: sense auto");
    std::uint32_t d = take(s.distance(a, b, 15, false), "distance");
    std::optional<double> dv = take(s.constraint_value(d), "constraint_value");
    check(dv.has_value() && *dv == 15.0 && !take(s.constraint_driving(d), "constraint_driving"),
          "S6: a reporting distance reads 15, not driving");
    check(near(take(s.measure(d), "measure"), 12.0, 1e-12), "S6: it measures 12");
    bs::SolveReport r = take(s.set_driving(d, true), "set_driving");
    dv = take(s.constraint_value(d), "constraint_value");
    check(r.converged() && take(s.constraint_driving(d), "constraint_driving") && dv.has_value() && *dv == 12.0,
          "S6: a distance made driving takes what it measures");
    r = take(s.set_value(d, 20), "set_value");
    check(r.converged() && near(take(s.measure(d), "measure"), 20.0, 1e-9), "S6: set_value 20 measures 20");
    std::vector<std::pair<std::uint32_t, Vec2>> moves;
    moves.push_back(std::make_pair(b, Vec2{25.0, 5.0}));
    r = take(s.drag(moves), "drag");
    check(r.status == "converged" || r.status == "conflicting" || r.status == "diverged", "S6: drag returns a report");
    check(take(s.constraints(), "constraints") == sorted(Ids({h, d})), "S6: constraints are h, d");
    take_void(s.remove(h), "remove");
    check(take(s.constraints(), "constraints") == Ids({d}), "S6: only d remains");
    check(take(s.remove_entity(line), "remove_entity") == Ids({d}), "S6: removing the line removes d");
    std::vector<std::uint32_t> left = take(s.entities(), "entities");
    check(std::find(left.begin(), left.end(), a) == left.end(), "S6: a went with the line");
    check(take(s.constraints(), "constraints").empty(), "S6: no constraints left");
    std::uint32_t bez = take(s.add_bezier(take(s.add_point(0, 0), "add_point"), {1, 1}, {2, 1}, {3, 0}), "add_bezier");
    check(take(s.kind(bez), "kind") == "free_curve" && take(s.ends(bez), "ends").size() == 4,
          "S6: a bezier is a free curve with 4 ends");
    check(take(s.open_chains(1e-9), "open_chains").size() == 1, "S6: one open chain");
    refused(s.kind(9999), Match::contains, "sketch_kind", "S6 kind(9999)");
    refused(s.tangent(bez, c, "sideways"), Match::contains, "sense", "S6 tangent sideways");
    Result<std::uint32_t> bad = s.tangent(bez, c, "sideways");
    check(!bad && bad.error().message ==
                      "tangent: sense must be one of 'auto', 'positive', 'negative', not 'sideways'",
          "S6: the sense text names the call, the parameter and the choices");
    refused(s.tangent_at_end(bez, c, "middle"), Match::contains, "end must be one of 'start', 'end'",
            "S6 tangent_at_end middle");

    // S7: tangent_at_end reads back its end
    std::uint32_t p = take(s.add_point(0, 0), "add_point");
    std::uint32_t q = take(s.add_point(4, 0), "add_point");
    std::uint32_t seg = take(s.add_line(p, q), "add_line");
    std::uint32_t curve = take(s.add_bezier(q, {5, 0}, {6, 1}, {7, 1}), "add_bezier");
    std::uint32_t at_end = take(s.tangent_at_end(curve, seg, "end"), "tangent_at_end");
    check(take(s.constraint_end(at_end), "constraint_end") == "end", "S7: end reads back end");
    check(take(s.constraint_end(take(s.tangent_at_end(curve, seg), "tangent_at_end")), "constraint_end") == "start",
          "S7: the default reads start");
    check(take(s.constraint_end(take(s.length(seg, 4), "length")), "constraint_end") == "start",
          "S7: a kind without an end reads start");
    refused(s.constraint_end(999), Match::starts, "sketch_constraint_end: no constraint 999", "S7 constraint_end(999)");
}

// S8
static void nurbs_and_finite() {
    bs::Sketch s = fresh();
    std::uint32_t start = take(s.add_point(0, 0), "add_point");
    std::vector<Vec2> points;
    points.push_back(Vec2{1, 2});
    points.push_back(Vec2{3, 2});
    points.push_back(Vec2{4, 0});
    std::vector<double> knots;
    for (double k : {0.0, 0.0, 0.0, 0.5, 1.0, 1.0, 1.0}) knots.push_back(k);
    std::vector<double> few;
    for (double w : {1.0, 1.0, 1.0}) few.push_back(w);
    refused(s.add_nurbs(start, points, knots, 2, few), Match::contains, "sketch_add_nurbs", "S8 one weight too few");
    Result<std::uint32_t> short_list = s.add_nurbs(start, points, knots, 2, few);
    check(!short_list && short_list.error().message ==
                                 "sketch_add_nurbs: 3 weights for 4 control points (the start and 3 given); give one per point",
          "S8: the weight text matches Python's");
    std::vector<double> weights;
    for (double w : {1.0, 0.5, 0.5, 1.0}) weights.push_back(w);
    std::uint32_t curve = take(s.add_nurbs(start, points, knots, 2, weights), "add_nurbs");
    Ids ends = take(s.ends(curve), "ends");
    check(take(s.kind(curve), "kind") == "free_curve" && ends.size() == 4 && ends[0] == start,
          "S8: a free curve with 4 ends, the first the start");
    std::uint32_t plain = take(s.add_nurbs(start, points, knots, 2), "add_nurbs without weights");
    check(take(s.kind(plain), "kind") == "free_curve", "S8: a plain B-spline is a free curve");

    bs::Sketch t = fresh();
    refused(t.add_point(std::numeric_limits<double>::quiet_NaN(), 0), Match::starts,
            "sketch_add_point: the coordinates must be finite", "S8 add_point(NaN)");
    check(take(t.entities(), "entities").empty(), "S8: entities() still empty");
}

// S10
static void sense_sides_and_unknown_reads() {
    const std::array<std::string, 2> senses = {"positive", "negative"};
    const std::array<double, 2> sides = {3.0, -3.0};
    for (std::size_t i = 0; i < senses.size(); ++i) {
        bs::Sketch s = fresh();
        std::uint32_t a = take(s.add_point(0, 0), "add_point");
        std::uint32_t b = take(s.add_point(10, 0), "add_point");
        std::uint32_t line = take(s.add_line(a, b), "add_line");
        take(s.fix(a), "fix");
        take(s.fix(b), "fix");
        std::uint32_t p = take(s.add_point(4, sides[i] > 0 ? 1.0 : -1.0), "add_point");
        std::uint32_t d = take(s.point_line_distance(p, line, 3, true, senses[i]), "point_line_distance");
        check(take(s.solve(), "solve").converged(), "S10: " + senses[i] + " converged");
        check(near(point_of(s, p)[1], sides[i], 1e-6), "S10: " + senses[i] + " puts the point on its side");
        check(take(s.constraint_sense(d), "constraint_sense") == senses[i], "S10: the sense reads back " + senses[i]);
    }
    bs::Sketch s = fresh();
    refused(s.constraint_value(999), Match::contains, "999", "S10 constraint_value(999)");
    refused(s.constraint_driving(999), Match::contains, "999", "S10 constraint_driving(999)");
    refused(s.radius(999), Match::contains, "sketch_radius", "S10 radius(999)");
    refused(s.measure(999), Match::contains, "sketch_measure", "S10 measure(999)");
}

// S11
static void diagnosis_lists_name_redundant_and_conflicting() {
    bs::Sketch s = fresh();
    bs::SketchRect rect = take(s.add_rect_at({0, 0}, {40, 30}), "add_rect_at");
    take(s.fix(rect.corners[0]), "fix");
    take(s.length(rect.sides[0], 40), "length");
    take(s.length(rect.sides[1], 30), "length");
    std::uint32_t h = take(s.horizontal(rect.corners[3], rect.corners[2]), "horizontal");
    check(h == 7, "S11: the extra horizontal is constraint 7");
    bs::Dof dof = take(s.diagnose(), "diagnose");
    check(dof.free == 0 && dof.state == "full", "S11: free 0, full");
    check(dof.redundant == Ids({7}), "S11: redundant [7]");
    check(dof.conflicting.empty(), "S11: conflicting []");
    check(dof.parts.size() == 1, "S11: one part");
    if (dof.parts.size() != 1) return;
    const bs::PartDof& part = dof.parts[0];
    check(part.free == 0 && part.state == "full", "S11: the part is full, free 0");
    check(part.redundant == Ids({7}), "S11: part redundant [7]");
    check(part.conflicting.empty(), "S11: part conflicting []");
    check(part.constraints == Ids({0, 1, 2, 3, 5, 6, 7}), "S11: part constraints 0, 1, 2, 3, 5, 6, 7");
}

// S12
static void a_set_value_that_cannot_converge_is_refused_with_its_ids() {
    bs::Sketch s = fresh();
    std::uint32_t a = take(s.add_point(0, 0), "add_point");
    std::uint32_t b = take(s.add_point(1, 0), "add_point");
    std::uint32_t c = take(s.add_point(0, 1), "add_point");
    take(s.distance(a, b, 1), "distance");
    take(s.distance(b, c, 1), "distance");
    std::uint32_t d3 = take(s.distance(a, c, 1), "distance");
    Ids ids = refused(s.set_value(d3, 10), Match::starts, "sketch_set_value: the solve did not converge", "S12 set_value");
    check(ids == Ids({2, 0, 1}), "S12: the refusal names constraints 2, 0, 1 in the library's order");
    check(take(s.solve(), "solve").converged(), "S12: the refused edit was reverted");
}

// One place per constraint along x, so none fights another and none is refused.
struct Bench {
    bs::Sketch& s;
    double ox = 0;
    void place() { ox += 100; }
    std::uint32_t pt(double x, double y) { return take(s.add_point(ox + x, y), "add_point"); }
    std::uint32_t line(double x0, double y0, double x1, double y1) {
        std::uint32_t a = pt(x0, y0);
        std::uint32_t b = pt(x1, y1);
        return take(s.add_line(a, b), "add_line");
    }
    std::uint32_t circle(double x, double y, double r) { return take(s.add_circle(pt(x, y), r), "add_circle"); }
    // Reads the constraint `id` made on `refs` back: its kind, refs in order, value, sense and a clean solve.
    void read_back(const std::string& kind, const Ids& refs, std::uint32_t id, const std::optional<double>& value,
                   const std::string& sense = "") {
        check(take(s.constraint_kind(id), "constraint_kind") == kind, kind + ": kind reads back");
        check(take(s.constraint_refs(id), "constraint_refs") == refs, kind + ": refs read back in order");
        std::optional<double> got = take(s.constraint_value(id), "constraint_value");
        check(got.has_value() == value.has_value() && (!value || *got == *value), kind + ": value reads back");
        if (!sense.empty()) check(take(s.constraint_sense(id), "constraint_sense") == sense, kind + ": sense reads back");
        check(take(s.solve(), "solve").converged(), kind + ": solves");
    }
};

// Every constraint method on geometry of its own: none is refused, each reads back its kind and refs.
static void every_constraint_method_adds_its_kind() {
    // The name round-trips through the wrapper's own table, so pin the table to the header's codes.
    const std::pair<std::uint32_t, const char*> header_codes[30] = {
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_COINCIDENT, "coincident"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_POINT_ON_LINE, "point_on_line"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_POINT_ON_CIRCLE, "point_on_circle"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_HORIZONTAL, "horizontal"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_VERTICAL, "vertical"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_PARALLEL, "parallel"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_PERPENDICULAR, "perpendicular"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_COLLINEAR, "collinear"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_TANGENT, "tangent"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_TANGENT_AT_END, "tangent_at_end"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_CONCENTRIC, "concentric"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_EQUAL_LENGTH, "equal_length"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_EQUAL_RADIUS, "equal_radius"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_MIDPOINT, "midpoint"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_SYMMETRIC, "symmetric"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_FIX, "fix"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_DISTANCE, "distance"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_POINT_LINE_DISTANCE, "point_line_distance"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_LINE_DISTANCE, "line_distance"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_CIRCLE_LINE_DISTANCE, "circle_line_distance"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_CIRCLE_DISTANCE, "circle_distance"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_HORIZONTAL_DISTANCE, "horizontal_distance"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_VERTICAL_DISTANCE, "vertical_distance"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_LENGTH, "length"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_ANGLE, "angle"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_RADIUS, "radius"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_DIAMETER, "diameter"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_CONCENTRIC_DISTANCE, "concentric_distance"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_MAJOR_RADIUS, "major_radius"},
        {CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_MINOR_RADIUS, "minor_radius"},
    };
    for (const std::pair<std::uint32_t, const char*>& entry : header_codes) {
        check(entry.first < bs::detail::SKETCH_CONSTRAINT_KINDS.size() && std::string(bs::detail::SKETCH_CONSTRAINT_KINDS[entry.first]) == entry.second,
              std::string("the wrapper's table puts ") + entry.second + " at the header's code");
    }

    bs::Sketch s = fresh();
    Bench w{s};
    typedef std::optional<double> Val;
    w.place();
    {
        Ids r = {w.pt(0, 0), w.pt(1, 1)};
        w.read_back("coincident", r, take(s.coincident(r[0], r[1]), "coincident"), Val());
    }
    w.place();
    {
        Ids r = {w.pt(3, 2), w.line(0, 0, 10, 0)};
        w.read_back("point_on_line", r, take(s.point_on_line(r[0], r[1]), "point_on_line"), Val());
    }
    w.place();
    {
        Ids r = {w.pt(6, 1), w.circle(0, 0, 5)};
        w.read_back("point_on_circle", r, take(s.point_on_circle(r[0], r[1]), "point_on_circle"), Val());
    }
    w.place();
    {
        Ids r = {w.pt(0, 0), w.pt(5, 1)};
        w.read_back("horizontal", r, take(s.horizontal(r[0], r[1]), "horizontal"), Val());
        check(near(point_of(s, r[0])[1], point_of(s, r[1])[1], 1e-9), "horizontal levels the points");
    }
    w.place();
    {
        Ids r = {w.pt(0, 0), w.pt(1, 5)};
        w.read_back("vertical", r, take(s.vertical(r[0], r[1]), "vertical"), Val());
        check(near(point_of(s, r[0])[0], point_of(s, r[1])[0], 1e-9), "vertical stacks the points");
    }
    w.place();
    {
        Ids r = {w.line(0, 0, 10, 0), w.line(0, 5, 10, 7)};
        w.read_back("parallel", r, take(s.parallel(r[0], r[1]), "parallel"), Val());
    }
    w.place();
    {
        Ids r = {w.line(0, 0, 10, 0), w.line(3, 5, 4, 15)};
        w.read_back("perpendicular", r, take(s.perpendicular(r[0], r[1]), "perpendicular"), Val());
    }
    w.place();
    {
        Ids r = {w.line(0, 0, 10, 0), w.line(12, 1, 20, 2)};
        w.read_back("collinear", r, take(s.collinear(r[0], r[1]), "collinear"), Val());
    }
    w.place();
    {
        Ids r = {w.circle(0, 5, 3), w.line(-10, 0, 10, 0)};
        w.read_back("tangent", r, take(s.tangent(r[0], r[1]), "tangent"), Val());
    }
    w.place();
    {
        Ids r = {w.circle(0, 0, 3), w.circle(7, 0, 3)};
        w.read_back("tangent", r, take(s.tangent(r[0], r[1], "positive"), "tangent positive"), Val(), "positive");
    }
    w.place();
    {
        std::uint32_t ln = w.line(0, 0, 4, 0);
        std::uint32_t end = take(s.ends(ln), "ends")[1];
        std::uint32_t bez = take(s.add_bezier(end, {w.ox + 5, 0}, {w.ox + 6, 1}, {w.ox + 7, 1}), "add_bezier");
        Ids r = {bez, ln};
        std::uint32_t id = take(s.tangent_at_end(bez, ln, "end"), "tangent_at_end");
        w.read_back("tangent_at_end", r, id, Val());
        check(take(s.constraint_end(id), "constraint_end") == "end", "tangent_at_end reads back its end");
    }
    w.place();
    {
        Ids r = {w.circle(0, 0, 3), w.circle(1, 1, 5)};
        w.read_back("concentric", r, take(s.concentric(r[0], r[1]), "concentric"), Val());
    }
    w.place();
    {
        Ids r = {w.line(0, 0, 10, 0), w.line(0, 5, 7, 5)};
        w.read_back("equal_length", r, take(s.equal_length(r[0], r[1]), "equal_length"), Val());
    }
    w.place();
    {
        Ids r = {w.circle(0, 0, 3), w.circle(9, 0, 5)};
        w.read_back("equal_radius", r, take(s.equal_radius(r[0], r[1]), "equal_radius"), Val());
    }
    w.place();
    {
        Ids r = {w.pt(4, 1), w.line(0, 0, 10, 0)};
        w.read_back("midpoint", r, take(s.midpoint(r[0], r[1]), "midpoint"), Val());
    }
    w.place();
    {
        Ids r = {w.pt(-3, 2), w.pt(4, 3), w.line(0, 0, 0, 10)};
        w.read_back("symmetric", r, take(s.symmetric(r[0], r[1], r[2]), "symmetric"), Val());
    }
    w.place();
    {
        Ids r = {w.pt(2, 2)};
        w.read_back("fix", r, take(s.fix(r[0]), "fix"), Val());
    }
    w.place();
    {
        Ids r = {w.pt(0, 0), w.pt(5, 1)};
        w.read_back("distance", r, take(s.distance(r[0], r[1], 7), "distance"), Val(7.0));
    }
    w.place();
    {
        Ids r = {w.pt(3, 2), w.line(0, 0, 10, 0)};
        w.read_back("point_line_distance", r, take(s.point_line_distance(r[0], r[1], 3), "point_line_distance"), Val(3.0));
    }
    w.place();
    {
        Ids r = {w.line(0, 0, 10, 0), w.line(0, 5, 10, 5)};
        w.read_back("line_distance", r, take(s.line_distance(r[0], r[1], 4), "line_distance"), Val(4.0));
    }
    w.place();
    {
        Ids r = {w.circle(0, 10, 2), w.line(-10, 0, 10, 0)};
        w.read_back("circle_line_distance", r, take(s.circle_line_distance(r[0], r[1], 3), "circle_line_distance"),
                    Val(3.0));
    }
    w.place();
    {
        Ids r = {w.circle(0, 0, 2), w.circle(10, 0, 3)};
        w.read_back("circle_distance", r, take(s.circle_distance(r[0], r[1], 3), "circle_distance"), Val(3.0));
    }
    w.place();
    {
        Ids r = {w.pt(0, 0), w.pt(5, 1)};
        w.read_back("horizontal_distance", r, take(s.horizontal_distance(r[0], r[1], 6), "horizontal_distance"), Val(6.0));
        check(near(point_of(s, r[1])[0] - point_of(s, r[0])[0], 6, 1e-9), "horizontal_distance moves x");
    }
    w.place();
    {
        Ids r = {w.pt(0, 0), w.pt(5, 1)};
        w.read_back("vertical_distance", r, take(s.vertical_distance(r[0], r[1], 6), "vertical_distance"), Val(6.0));
        check(near(point_of(s, r[1])[1] - point_of(s, r[0])[1], 6, 1e-9), "vertical_distance moves y");
    }
    w.place();
    {
        Ids r = {w.line(0, 0, 10, 0)};
        w.read_back("length", r, take(s.length(r[0], 12), "length"), Val(12.0));
    }
    w.place();
    {
        Ids r = {w.line(0, 0, 10, 0), w.line(0, 5, 10, 7)};
        w.read_back("angle", r, take(s.angle(r[0], r[1], 0.5), "angle"), Val(0.5));
    }
    w.place();
    {
        Ids r = {w.circle(0, 0, 3)};
        std::uint32_t id = take(s.radius_of(r[0], 4), "radius_of");
        w.read_back("radius", r, id, Val(4.0));
        check(near(take(s.radius(r[0]), "radius"), 4, 1e-9), "radius_of sizes the circle");
    }
    w.place();
    {
        Ids r = {w.circle(0, 0, 3)};
        std::uint32_t id = take(s.diameter(r[0], 9), "diameter");
        w.read_back("diameter", r, id, Val(9.0));
        check(near(take(s.radius(r[0]), "radius"), 4.5, 1e-9), "diameter sizes the circle");
    }
    check(take(s.constraints(), "constraints").size() == 28, "28 constraints, none refused");
    std::uint32_t arc_centre = take(s.add_point(0, -30), "add_point");
    std::uint32_t arc_start = take(s.add_point(5, -30), "add_point");
    std::uint32_t arc_end = take(s.add_point(0, -25), "add_point");
    std::uint32_t arc = take(s.add_arc(arc_centre, arc_start, arc_end), "add_arc");
    std::uint32_t conic = take(s.add_conic(take(s.add_point(0, -60), "add_point"), {1, -58}, {3, -60}, 0.7), "add_conic");
    check(take(s.kind(arc), "kind") == "arc", "an arc is an arc");
    check(take(s.kind(conic), "kind") == "free_curve", "a conic is a free curve");
}

// The drag rule: ascending ids sent whatever order they were given in; a repeated id is refused.
static void drag_sends_ascending_ids_and_refuses_a_repeat() {
    typedef std::pair<std::uint32_t, Vec2> Move;
    std::vector<Move> given = {Move(40, Vec2{1, 2}), Move(7, Vec2{3, 4}), Move(1000, Vec2{5, 6}), Move(0, Vec2{7, 8})};
    Result<std::vector<Move>> ordered = bs::detail::sketch_drag_order(given);
    check(ordered.ok(), "four distinct ids are ordered");
    if (ordered.ok()) {
        Ids ids;
        for (const Move& m : ordered.value()) ids.push_back(m.first);
        check(ids == Ids({0, 7, 40, 1000}), "the ids are sent in ascending order");
        check(ordered.value()[1].second == Vec2({3, 4}), "a target stays with its id");
    }
    std::vector<Move> twice = {Move(5, Vec2{0, 0}), Move(2, Vec2{1, 1}), Move(5, Vec2{2, 2})};
    refused(bs::detail::sketch_drag_order(twice), Match::starts, "sketch_drag: point 5 given twice", "a repeated id");
    bs::Sketch s = fresh();
    bs::SketchRect rect = take(s.add_rect_at({0, 0}, {40, 30}), "add_rect_at");
    Ids none = refused(s.drag(twice), Match::starts, "sketch_drag: point 5 given twice", "drag with a repeat");
    check(none.empty(), "the repeat refusal carries no ids");
    std::vector<Move> three = {Move(rect.corners[2], Vec2{41, 31}), Move(rect.corners[0], Vec2{-1, -1}),
                               Move(rect.corners[1], Vec2{41, -1})};
    check(take(s.drag(three), "drag").converged(), "an out-of-order drag solves");
}

// The owner: moves, closes, and answers a closed sketch with the library's wording.
static void handle_closes_and_moves() {
    bs::Sketch s = fresh();
    take(s.add_point(1, 2), "add_point");
    bs::Sketch moved = std::move(s);
    check(s.closed() && !moved.closed(), "a move leaves the source closed and the target open");  // NOLINT
    refused(s.add_point(0, 0), Match::starts, "sketch: closed", "add_point on a moved-from sketch");
    refused(s.entities(), Match::starts, "sketch: closed", "entities on a moved-from sketch");
    refused(s.diagnose(), Match::starts, "sketch: closed", "diagnose on a moved-from sketch");
    refused(s.drag(std::vector<std::pair<std::uint32_t, Vec2>>()), Match::starts, "sketch: closed",
            "drag on a moved-from sketch");
    bs::Sketch other = fresh();
    refused(other.reference(s, 0), Match::starts, "sketch: closed", "reference of a closed sketch");
    refused(other.update_reference(0, s), Match::starts, "sketch: closed", "update_reference from a closed sketch");
    bs::Profile rect = take(bs::Profile::rect(2, 2), "Profile::rect");
    bs::Sketch built = take(bs::Sketch::from_profile(rect), "from_profile with the defaults");
    check(!take(built.entities(), "entities").empty(), "a rect profile makes entities");
    moved.close();
    check(moved.closed(), "close() closes");
}

// Sketch expressions: the four cases every wrapper runs. Radii are read through radius(), the
// solve's own geometry, never through the call that set them.
struct TwoCircles {
    bs::Sketch sketch;
    std::uint32_t a;
    std::uint32_t b;
    std::uint32_t d1;
    std::uint32_t d2;
};
static TwoCircles two_circles() {
    bs::Sketch s = take(bs::Sketch::create(), "create");
    take(s.set_param("r", 5.0), "set_param r");
    std::uint32_t a = take(s.add_circle(take(s.add_point(0, 0), "add_point"), 5), "add_circle a");
    std::uint32_t b = take(s.add_circle(take(s.add_point(40, 0), "add_point"), 10), "add_circle b");
    std::uint32_t d1 = take(s.radius_of(a, std::string("=r"), std::optional<std::string>("d1")), "radius_of =r");
    std::uint32_t d2 = take(s.radius_of(b, std::string("=2 * d1")), "radius_of =2 * d1");
    return TwoCircles{std::move(s), a, b, d1, d2};
}
static bool near6(double got, double want) { return std::fabs(got - want) < 1e-6; }

static void expressions_two_circles_follow_a_param() {
    TwoCircles t = two_circles();
    take(t.sketch.set_param("r", 8.0), "set_param r = 8");
    double ra = take(t.sketch.radius(t.a), "radius a");
    double rb = take(t.sketch.radius(t.b), "radius b");
    check(near6(ra, 8) && near6(rb, 16), "two circles: radii " + std::to_string(ra) + " " + std::to_string(rb) + ", not 8 and 16");
    take(t.sketch.set_param("s", "=r * 2"), "set_param s");
    std::string params = take(t.sketch.params(), "params");
    check(params == "{\"r\": 8, \"s\": \"=r * 2\"}", "params reads " + params);
}

static void expressions_a_cycle_is_refused() {
    TwoCircles t = two_circles();
    take_void(t.sketch.set_dimension_name(t.d2, std::optional<std::string>("d2")), "name d2");
    Result<bs::SolveReport> cycle = t.sketch.set_expression(t.d1, std::optional<std::string>("=d2 / 2"));
    check(!cycle && cycle.error().message == "sketch_set_expression: `d1` and `d2` read each other" && cycle.error().ids.empty(),
          "a cycle is refused with its words and no ids");
    check(near6(take(t.sketch.radius(t.a), "radius a"), 5), "a refused cycle leaves the circle");
    std::size_t before = take(t.sketch.constraints(), "constraints").size();
    check(!t.sketch.radius_of(t.a, std::string("=nope")), "an unknown name is refused");
    check(take(t.sketch.constraints(), "constraints").size() == before, "a refused text verb leaves no constraint");
}

static void expressions_save_and_load() {
    TwoCircles t = two_circles();
    std::string text = take(t.sketch.save(), "save");
    bs::Sketch back = take(bs::Sketch::load(text), "load");
    take(back.set_param("r", 3.0), "set_param r = 3");
    double ra = take(back.radius(t.a), "radius a");
    double rb = take(back.radius(t.b), "radius b");
    check(near6(ra, 3) && near6(rb, 6), "loaded radii " + std::to_string(ra) + " " + std::to_string(rb));
    Result<bs::Sketch> bad = bs::Sketch::load("{");
    check(!bad && bad.error().message.rfind("sketch_from_json: ", 0) == 0, "load('{') is refused by name");
}

static void expressions_names_and_rename() {
    TwoCircles t = two_circles();
    std::uint32_t plain = take(t.sketch.diameter(t.a, 10.0, false), "diameter");
    check(!take(t.sketch.dimension_name(t.d2), "dimension_name d2"), "an unnamed dimension has no name");
    check(!take(t.sketch.expression(plain), "expression plain"), "a plain dimension holds no expression");
    std::optional<std::string> d1 = take(t.sketch.dimension_name(t.d1), "dimension_name d1");
    check(d1 && *d1 == "d1", "d1 is named d1");
    take_void(t.sketch.rename("d1", "small"), "rename");
    std::optional<std::string> e = take(t.sketch.expression(t.d2), "expression d2");
    check(e && *e == "2 * small", "rename rewrites what reads it");
}

// Sketch count expressions: the flange (Python's _flange), driven by holes, radius and bore.
struct Flange {
    bs::Sketch sketch;
    std::uint32_t hole;
    bs::SketchPattern pattern;
};
static Flange flange(double holes, double radius, double bore) {
    bs::Sketch s = take(bs::Sketch::create(), "create");
    take(s.set_param("holes", holes), "set_param holes");
    take(s.set_param("radius", radius), "set_param radius");
    take(s.set_param("bore", bore), "set_param bore");
    std::uint32_t c = take(s.add_point(0, 0), "add_point centre");
    take(s.fix(c), "fix centre");
    take(s.radius_of(take(s.add_circle(c, radius), "rim"), std::string("=radius")), "radius_of rim");
    take(s.radius_of(take(s.add_circle(c, bore), "bore"), std::string("=bore")), "radius_of bore");
    std::uint32_t p = take(s.add_point((radius + bore) / 2, 0), "add_point hole centre");
    take(s.distance(c, p, std::string("=(radius + bore) / 2")), "distance hole centre");
    std::uint32_t hole = take(s.add_circle(p, (radius - bore) / 8), "add_circle hole");
    take(s.radius_of(hole, std::string("=(radius - bore) / 8")), "radius_of hole");
    bs::SketchPattern pattern = take(s.pattern_circular({hole}, c, "=holes", "=deg(360) / holes"), "pattern_circular");
    return Flange{std::move(s), hole, std::move(pattern)};
}

static bs::SketchPattern pattern_of(const bs::Sketch& s, std::uint32_t feature) {
    bs::SketchFeature f = take(s.feature(feature), "feature");
    check(std::holds_alternative<bs::SketchPattern>(f), "the feature is a pattern");
    return std::holds_alternative<bs::SketchPattern>(f) ? std::get<bs::SketchPattern>(f) : bs::SketchPattern();
}

static bs::SketchPolygon polygon_of(const bs::Sketch& s, std::uint32_t feature) {
    bs::SketchFeature f = take(s.feature(feature), "feature");
    check(std::holds_alternative<bs::SketchPolygon>(f), "the feature is a polygon");
    return std::holds_alternative<bs::SketchPolygon>(f) ? std::get<bs::SketchPolygon>(f) : bs::SketchPolygon();
}

static void counts_flange_follows_its_three_parameters() {
    Flange fl = flange(4, 55, 15);
    bs::Sketch& s = fl.sketch;
    std::uint32_t f = fl.pattern.feature;
    check(take(s.features(), "features") == Ids({f}), "features lists the pattern");
    check(take(s.feature_kind(f), "feature_kind") == "circular", "the flange pattern is circular");
    std::optional<std::string> held = take(s.count_expression(f), "count_expression");
    check(held && *held == "holes", "the count holds =holes");
    std::optional<std::string> step = take(s.expression(fl.pattern.dimensions[0]), "expression step");
    check(step && *step == "deg(360) / holes", "the step holds =deg(360) / holes");
    const double pi = 3.14159265358979323846;
    const std::array<std::array<double, 3>, 6> variants = {{{4, 55, 15}, {6, 70, 28}, {8, 85, 40}, {5, 62, 12}, {10, 90, 52}, {12, 80, 30}}};
    for (const std::array<double, 3>& v : variants) {
        double holes = v[0], radius = v[1], bore = v[2];
        take(s.set_param("holes", holes), "set_param holes");
        take(s.set_param("radius", radius), "set_param radius");
        take(s.set_param("bore", bore), "set_param bore");
        std::string tag = " (" + std::to_string(static_cast<int>(holes)) + " holes)";
        bs::SketchPattern now = pattern_of(s, f);
        check(now.copies.size() == static_cast<std::size_t>(holes) - 1, "copies == holes - 1" + tag);
        check(take(s.count(f), "count") == static_cast<std::uint32_t>(holes), "count == holes" + tag);
        std::vector<std::uint32_t> circles = {fl.hole};
        for (const std::vector<std::uint32_t>& copy : now.copies) circles.push_back(copy[0]);
        std::vector<double> angles;
        for (std::uint32_t circle : circles) {
            Vec2 at = point_of(s, take(s.centre(circle), "centre"));
            check(near(std::hypot(at[0], at[1]), (radius + bore) / 2, 1e-7), "a hole centre sits on the bolt circle" + tag);
            angles.push_back(std::atan2(at[1], at[0]));
        }
        for (std::size_t i = 1; i < angles.size(); ++i) {
            double turn = std::fmod(angles[i] - angles[i - 1] + 4 * pi, 2 * pi);
            check(near(turn, 2 * pi / holes, 1e-7), "neighbours are deg(360) / holes apart" + tag);
        }
    }
    take(s.set_count(f, 0, 7), "set_count 7");
    check(!take(s.count_expression(f), "count_expression after set_count"), "a number count holds no expression");
    check(pattern_of(s, f).copies.size() == 6, "set_count 7 makes 6 copies");
    refused(s.set_count(f, 0, "=1"), Match::contains, "circular pattern 0", "set_count =1");
    refused(s.set_count(f, 0, 1), Match::contains, "circular pattern 0", "set_count 1");
    check(take(s.count(f), "count after refusals") == 7, "a refused count leaves the count");
    refused(s.set_count(f, 0, -1), Match::starts, "sketch_set_count: a count must not be negative", "set_count -1");
    // save/load keeps the count expression
    take(s.set_count(f, 0, "=holes"), "set_count =holes");
    std::string text = take(s.save(), "save");
    bs::Sketch back = take(bs::Sketch::load(text), "load");
    std::vector<std::uint32_t> features = take(back.features(), "features after load");
    check(features.size() == 1, "load keeps the feature");
    if (features.size() == 1) {
        std::optional<std::string> kept = take(back.count_expression(features[0]), "count_expression after load");
        check(kept && *kept == "holes", "load keeps the count expression");
        take(back.set_param("holes", 7.0), "set_param holes after load");
        check(pattern_of(back, features[0]).copies.size() == 6, "a loaded flange follows holes");
    }
}

static void counts_polygon_rectangular_and_set_count() {
    bs::Sketch s = fresh();
    take(s.set_param("n", 6.0), "set_param n");
    bs::SketchPolygon hexagon = take(s.add_polygon_at({0, 0}, {5, 0}, "=n"), "add_polygon_at =n");
    check(hexagon.sides.size() == 6 && hexagon.corners.size() == 6, "=n makes 6 sides");
    check(take(s.feature_kind(hexagon.feature), "feature_kind") == "polygon", "the polygon feature is a polygon");
    take(s.set_param("n", 8.0), "set_param n = 8");
    bs::SketchPolygon octagon = polygon_of(s, hexagon.feature);
    check(octagon.corners.size() == 8 && octagon.sides[0] == hexagon.sides[0], "n = 8 makes 8 sides, side 0 kept");
    take(s.set_count(hexagon.feature, 0, 5), "set_count 5");
    check(!take(s.count_expression(hexagon.feature), "count_expression") && polygon_of(s, hexagon.feature).sides.size() == 5,
          "set_count 5 makes 5 sides and no expression");
    std::uint32_t dot = take(s.add_circle(take(s.add_point(20, 0), "add_point"), 1), "add_circle");
    bs::SketchPattern grid = take(s.pattern_rectangular({dot}, {4, 0}, "=n - 3", {0, 4}, 2), "pattern_rectangular");
    check(grid.copies.size() == 2 * 5 - 1 && take(s.count(grid.feature, 1), "count n2") == 2, "a 5 by 2 grid");
    take(s.set_count(grid.feature, 1, "=n - 4"), "set_count n2");
    check(pattern_of(s, grid.feature).copies.size() == 5 * 4 - 1, "a 5 by 4 grid");
    refused(s.set_param("n", 3.5), Match::contains, "rectangular pattern 1", "n = 3.5");
    refused(s.set_count(hexagon.feature, 0, 2), Match::contains, "polygon 0", "set_count 2");
    refused(s.count(hexagon.feature, 1), Match::starts, "sketch_count: ", "count which 1 of a polygon");
    refused(s.feature_kind(9), Match::starts, "sketch_feature_kind: no feature 9", "feature_kind 9");
    // the plain verbs make features too
    bs::SketchPattern plain = take(s.pattern_circular({dot}, take(s.add_point(0, 0), "add_point"), 3, 3.14159265358979323846 / 2),
                                   "plain pattern_circular");
    check(plain.feature == 2, "the plain verb returns its feature id");
}

// The coordinate shortcuts: add_circle_at makes its centre point, add_arc_at its three points;
// a bad radius is refused by name and leaves the sketch as it was.
static void circle_at_and_arc_at_make_their_points() {
    bs::Sketch s = fresh();
    bs::SketchCircleAt circle = take(s.add_circle_at({3, 4}, 5), "add_circle_at");
    check(take(s.kind(circle.centre), "kind") == "point" && take(s.kind(circle.circle), "kind") == "circle",
          "circle_at: a point and a circle");
    check(take(s.centre(circle.circle), "centre") == circle.centre, "circle_at: the circle is about its point");
    check(take(s.radius(circle.circle), "radius") == 5.0, "circle_at: radius 5");
    Vec2 c = point_of(s, circle.centre);
    check(c[0] == 3.0 && c[1] == 4.0, "circle_at: the centre at (3, 4)");
    bs::SketchArcAt arc = take(s.add_arc_at({0, 0}, {5, 0}, {0, 5}), "add_arc_at");
    check(take(s.kind(arc.arc), "kind") == "arc", "arc_at: an arc");
    check(take(s.kind(arc.centre), "kind") == "point" && take(s.kind(arc.start), "kind") == "point" &&
              take(s.kind(arc.end), "kind") == "point",
          "arc_at: three points");
    check(take(s.ends(arc.arc), "ends") == Ids({arc.start, arc.end}), "arc_at: the arc runs start to end");
    check(take(s.entities(), "entities").size() == 6, "circle_at + arc_at: 6 entities");
    refused(s.add_circle_at({0, 0}, 0), Match::starts, "sketch_add_circle_at: ", "add_circle_at r = 0");
    refused(s.add_circle_at({0, 0}, -1), Match::starts, "sketch_add_circle_at: ", "add_circle_at r = -1");
    refused(s.add_arc_at({0, 0}, {0, 0}, {0, 5}), Match::starts, "sketch_add_arc_at: ", "add_arc_at start on the centre");
    check(take(s.entities(), "entities").size() == 6, "a refused shortcut leaves the sketch unchanged");
}

// Ellipses: the _at forms make their points, kinds read back, and a major_radius dimension
// moves the major point; the id forms and a concentric distance too.
static void ellipse_and_elliptical_arc_with_a_major_radius() {
    bs::Sketch s = fresh();
    bs::SketchEllipseAt e = take(s.add_ellipse_at({0, 0}, {5, 0}, 2), "add_ellipse_at");
    check(take(s.kind(e.ellipse), "kind") == "ellipse", "ellipse_at: an ellipse");
    check(take(s.ends(e.ellipse), "ends") == Ids({e.centre, e.major, e.minor}), "ellipse ends: centre, major, minor");
    take(s.fix(e.centre), "fix");
    std::uint32_t d = take(s.major_radius(e.ellipse, 4), "major_radius");
    check(take(s.constraint_kind(d), "constraint_kind") == "major_radius", "the major radius kind");
    check(take(s.solve(), "solve").converged(), "the major radius solves");
    Vec2 m = point_of(s, e.major);
    check(near(m[0], 4, 1e-9) && near(m[1], 0, 1e-9), "the major point moved in to (4, 0)");
    check(take(s.constraint_kind(take(s.minor_radius(e.ellipse, 1.5), "minor_radius")), "kind") == "minor_radius",
          "the minor radius kind");
    bs::SketchEllipticalArcAt a = take(s.add_elliptical_arc_at({20, 0}, {25, 0}, 2, {25, 0}, {20, 2}), "add_elliptical_arc_at");
    check(take(s.kind(a.arc), "kind") == "elliptical_arc", "elliptical_arc_at: an elliptical arc");
    check(take(s.ends(a.arc), "ends") == Ids({a.centre, a.major, a.minor, a.start, a.end}), "elliptical arc ends");
    std::uint32_t p0 = take(s.add_point(40, 0), "p"), p1 = take(s.add_point(43, 0), "p"), p2 = take(s.add_point(40, 1), "p");
    check(take(s.kind(take(s.add_ellipse(p0, p1, p2), "add_ellipse")), "kind") == "ellipse", "add_ellipse");
    std::uint32_t q1 = take(s.add_point(43, 0), "p"), q2 = take(s.add_point(40, 1), "p");
    check(take(s.kind(take(s.add_elliptical_arc(p0, p1, p2, q1, q2), "add_elliptical_arc")), "kind") == "elliptical_arc",
          "add_elliptical_arc");
    bs::SketchCircleAt inner = take(s.add_circle_at({0, 30}, 5), "add_circle_at");
    std::uint32_t outer = take(s.add_circle(inner.centre, 7), "add_circle");
    take(s.radius_of(inner.circle, 5), "radius_of");
    std::uint32_t cd = take(s.concentric_distance(inner.circle, outer, 2.5), "concentric_distance");
    check(take(s.constraint_kind(cd), "kind") == "concentric_distance", "the concentric distance kind");
    take(s.solve(), "solve");
    check(near(take(s.radius(outer), "radius"), 7.5, 1e-9), "the outer circle at 5 + 2.5");
}

// A fitted spline through three points with a start handle: the handles read back.
static void fitted_spline_with_a_start_handle() {
    bs::Sketch s = fresh();
    bs::SketchFittedSplineAt f = take(s.add_fitted_spline_at({{0, 0}, {3, 2}, {6, 0}}, Vec2{1, 1}), "add_fitted_spline_at");
    check(take(s.kind(f.spline), "kind") == "fitted_spline", "fitted_spline_at: a fitted spline");
    check(f.points.size() == 3 && f.start_handle.has_value() && !f.end_handle.has_value(), "three points, a start handle only");
    std::pair<std::optional<std::uint32_t>, std::optional<std::uint32_t>> hs = take(s.spline_handles(f.spline), "spline_handles");
    check(hs.first == f.start_handle && !hs.second.has_value(), "spline_handles: start set, end none");
    check(take(s.ends(f.spline), "ends") == f.points, "a fitted spline's ends are its through points");
    Vec2 mid = point_of(s, f.points[1]);
    check(mid[0] == 3.0 && mid[1] == 2.0, "the middle point at (3, 2)");
    std::uint32_t a = take(s.add_point(10, 0), "p"), b = take(s.add_point(12, 1), "p");
    std::uint32_t plain = take(s.add_fitted_spline({a, b}), "add_fitted_spline");
    std::pair<std::optional<std::uint32_t>, std::optional<std::uint32_t>> none = take(s.spline_handles(plain), "spline_handles");
    check(!none.first && !none.second, "no handles");
    refused(s.add_fitted_spline_at(std::vector<Vec2>{Vec2{0, 0}}), Match::starts, "sketch_add_fitted_spline_at: ", "a one-point spline");
}

// Text: the string and font round-trip, and its glyphs become profiles.
static void text_round_trips_and_adds_profiles() {
    bs::Sketch s = fresh();
    std::size_t before = take(s.profiles(1e-9), "profiles").size();
    bs::SketchTextAt t = take(s.add_text_at({0, 0}, 10, "O"), "add_text_at");
    check(take(s.kind(t.text), "kind") == "text", "text_at: a text");
    check(take(s.ends(t.text), "ends") == Ids({t.anchor, t.top}), "a text's ends: anchor, top");
    Vec2 top = point_of(s, t.top);
    check(near(top[0], 0, 1e-9) && near(top[1], 10, 1e-9), "the top point 10 above the anchor");
    check(take(s.text(t.text), "text") == "O", "text reads back");
    check(take(s.text_font(t.text), "text_font").empty(), "the built-in font reads back as \"\"");
    check(take(s.profiles(1e-9), "profiles").size() > before, "the glyph is a closed loop");
    take_void(s.set_text(t.text, "I"), "set_text");
    check(take(s.text(t.text), "text") == "I", "set_text replaced it");
    std::uint32_t p = take(s.add_point(20, 0), "p"), q = take(s.add_point(20, 5), "p");
    check(take(s.text(take(s.add_text(p, q, "Hi"), "add_text")), "text") == "Hi", "add_text");
    refused(s.add_text_at({0, 0}, 0, "A"), Match::starts, "sketch_add_text_at: ", "a zero size");
}

// Slots: a straight slot's parts, and an arc slot's eight distinct ids.
static void straight_and_arc_slots() {
    bs::Sketch s = fresh();
    bs::SketchSlot slot = take(s.add_slot_at({0, 0}, {10, 0}, 4), "add_slot_at");
    check(take(s.kind(slot.arcs[0]), "kind") == "arc" && take(s.kind(slot.arcs[1]), "kind") == "arc", "two arcs");
    check(take(s.kind(slot.sides[0]), "kind") == "line" && take(s.kind(slot.sides[1]), "kind") == "line", "two sides");
    check(take(s.kind(slot.centres[0]), "kind") == "point" && slot.centres[0] != slot.centres[1], "two centres");
    check(take(s.is_construction(slot.centreline), "is_construction"), "the centreline is construction");
    check(take(s.profiles(1e-9), "profiles").size() == 1, "a slot is one profile");
    check(take(s.add_slot_centre_at({5, 20}, {9, 20}, 2), "add_slot_centre_at").points.size() == 1, "a centre slot's centre point");
    check(take(s.add_slot_overall_at({0, 40}, {10, 40}, 2), "add_slot_overall_at").points.size() == 2, "an overall slot's tips");
    bs::SketchArcSlot a = take(s.add_arc_slot_at({0, 60}, {10, 60}, {0, 70}, 2), "add_arc_slot_at");
    Ids all = sorted({a.centre, a.ends[0], a.ends[1], a.centreline, a.outer, a.inner, a.caps[0], a.caps[1]});
    check(std::adjacent_find(all.begin(), all.end()) == all.end(), "an arc slot's eight ids are distinct");
    check(take(s.kind(a.outer), "kind") == "arc", "the outer arc");
    bs::SketchArcSlot t = take(s.add_arc_slot_through_at({30, 60}, {35, 65}, {40, 60}, 1), "add_arc_slot_through_at");
    check(take(s.kind(t.inner), "kind") == "arc", "the through slot's inner arc");
}

// A circle tangent to the x and y axes, radius 2, solves to (2, 2); three tangents make a
// triangle's incircle.
static void tangent_circles() {
    bs::Sketch s = fresh();
    std::uint32_t x = take(s.add_line(take(s.add_point(0, 0), "p"), take(s.add_point(10, 0), "p")), "x axis");
    std::uint32_t y = take(s.add_line(take(s.add_point(0, 0), "p"), take(s.add_point(0, 10), "p")), "y axis");
    bs::SketchTangentCircle c = take(s.add_circle_two_tangents(x, y, 2, {3, 3}), "add_circle_two_tangents");
    check(c.tangents.size() == 2 && c.radius.has_value(), "two tangents and a radius");
    check(take(s.constraint_kind(*c.radius), "kind") == "radius", "the radius dimension");
    Vec2 centre = point_of(s, c.centre);
    check(near(centre[0], 2, 1e-9) && near(centre[1], 2, 1e-9), "the centre at (2, 2)");
    bs::Sketch u = fresh();
    std::uint32_t a = take(u.add_line(take(u.add_point(0, 0), "p"), take(u.add_point(4, 0), "p")), "a");
    std::uint32_t b = take(u.add_line(take(u.add_point(4, 0), "p"), take(u.add_point(0, 3), "p")), "b");
    std::uint32_t d = take(u.add_line(take(u.add_point(0, 3), "p"), take(u.add_point(0, 0), "p")), "d");
    bs::SketchTangentCircle three = take(u.add_circle_three_tangents(a, b, d, {1.2, 0.9}), "add_circle_three_tangents");
    check(three.tangents.size() == 3 && !three.radius.has_value(), "three tangents, no radius");
    check(near(take(u.radius(three.circle), "radius"), 1, 1e-9), "the 3-4-5 incircle has radius 1");
}

// Split, break, trim, extend and offset.
static void split_break_trim_extend_and_offset() {
    bs::Sketch s = fresh();
    std::uint32_t l = take(s.add_line(take(s.add_point(0, 0), "p"), take(s.add_point(10, 0), "p")), "line");
    bs::SketchSplit sp = take(s.split(l, {4, 0}), "split");
    Vec2 j = point_of(s, sp.point);
    check(near(j[0], 4, 1e-9) && near(j[1], 0, 1e-9), "the joint at (4, 0)");
    check(take(s.kind(sp.second), "kind") == "line", "the second piece is a line");
    std::uint32_t m = take(s.add_line(take(s.add_point(0, 10), "p"), take(s.add_point(10, 10), "p")), "m");
    take(s.add_line(take(s.add_point(3, 5), "p"), take(s.add_point(3, 15), "p")), "cutter 3");
    take(s.add_line(take(s.add_point(7, 5), "p"), take(s.add_point(7, 15), "p")), "cutter 7");
    check(take(s.break_curve(m, {5, 10}), "break_curve").size() == 3, "break: three pieces");
    std::uint32_t n = take(s.add_line(take(s.add_point(0, 12), "p"), take(s.add_point(10, 12), "p")), "n");
    check(take(s.trim(n, {9, 12}), "trim") == Ids({n}), "trim: the end piece goes, the line stays");
    std::uint32_t lone = take(s.add_line(take(s.add_point(50, 0), "p"), take(s.add_point(60, 0), "p")), "lone");
    check(take(s.trim(lone, {55, 0}), "trim").empty(), "trim a lone line: nothing left");
    std::uint32_t e = take(s.add_line(take(s.add_point(0, 30), "p"), take(s.add_point(3, 31), "p")), "e");
    std::uint32_t wall = take(s.add_line(take(s.add_point(6, 25), "p"), take(s.add_point(6, 35), "p")), "wall");
    bs::SketchExtend x = take(s.extend(e), "extend");
    check(x.target == wall, "extend reaches the wall");
    Vec2 reached = point_of(s, x.point);
    check(near(reached[0], 6, 1e-9) && near(reached[1], 32, 1e-9), "the end at (6, 32)");
    bs::Sketch r = fresh();
    bs::SketchRect rect = take(r.add_rect_at({0, 0}, {10, 6}), "add_rect_at");
    bs::SketchOffset o = take(r.offset(Ids(rect.sides.begin(), rect.sides.end()), -1), "offset");
    check(o.copies.size() == 1 && o.copies[0].size() == 4, "one side of four copies");
    check(o.connectors.empty(), "a closed chain has no connectors");
    check(take(r.dimension_name(o.dimensions[0]), "dimension_name") == std::optional<std::string>("offset1"),
          "the offset dimension is named offset1");
}

// A refusal names its call.
static void a_new_entity_refusal_names_its_call() {
    bs::Sketch s = fresh();
    refused(s.add_slot_at({0, 0}, {10, 0}, 0), Match::contains, "sketch_add_slot_at", "a zero-width slot");
    refused(s.extend(0, "middle"), Match::starts, "sketch_extend: end must be one of", "an unknown end");
    std::uint32_t lone = take(s.add_line(take(s.add_point(0, 0), "p"), take(s.add_point(1, 0), "p")), "lone");
    refused(s.break_curve(lone, {0.5, 0}), Match::starts, "sketch_break: ", "break with nothing crossing");
    check(take(s.entities(), "entities").size() == 3, "the refusals left the sketch as it was");
}

// Model edges into a sketch: a 10 x 6 x 4 block seen from 20 below.
static const std::array<double, 12> below = {0, 0, -20, 1, 0, 0, 0, 1, 0, 0, 0, 1};

static void projecting_a_top_face_gives_four_fixed_lines_bounding_one_profile() {
    bs::Solid block = take(bs::Solid::cuboid(10, 6, 4), "cuboid");
    std::uint32_t top = take(block.faces().max(bs::Z).one(), "top");
    bs::Sketch s = fresh();
    Ids ids = take(s.project_faces(block, Ids{top}, below), "project_faces");
    check(ids.size() == 4, "four projected sides, got " + std::to_string(ids.size()));
    for (std::uint32_t id : ids) {
        check(take(s.is_reference(id), "is_reference"), "a projected side is a reference");
        check(!take(s.is_construction(id), "is_construction"), "a projected side is not construction");
        check(take(s.kind(id), "kind") == "line", "a projected side is a line");
    }
    check(take(s.profiles(1e-9), "profiles").size() == 1, "the projected sides bound one profile");
}

static void projecting_every_edge_sees_the_uprights_end_on() {
    bs::Solid block = take(bs::Solid::cuboid(10, 6, 4), "cuboid");
    std::vector<bs::Edge> edges = take(block.edge_rows(), "edges");
    Ids all;
    for (const bs::Edge& e : edges) all.push_back(e.index);
    bs::Sketch s = fresh();
    Ids ids = take(s.project_edges(block, all, below, true), "project_edges");
    check(ids.size() == all.size(), "one id an edge, got " + std::to_string(ids.size()));
    std::size_t points = 0;
    for (std::uint32_t id : ids) points += take(s.kind(id), "kind") == "point" ? 1 : 0;
    check(points == 4, "the four uprights project to points, got " + std::to_string(points));
    check(take(s.profiles(1e-9), "profiles").empty(), "construction bounds no profile");
    refused(s.project_edges(block, Ids{999}, below), Match::contains, "sketch_project_edges", "an edge past the end");
}

static void intersecting_a_block_at_its_middle_gives_four_pieces() {
    bs::Solid block = take(bs::Solid::cuboid(10, 6, 4), "cuboid");
    std::pair<bs::Vec3, bs::Vec3> b = take(block.bounds(), "bounds");
    double zmid = (b.first[2] + b.second[2]) / 2;
    bs::Sketch s = fresh();
    Ids ids = take(s.intersect_plane(block, std::array<double, 12>{0, 0, zmid, 1, 0, 0, 0, 1, 0, 0, 0, 1}), "intersect_plane");
    check(ids.size() == 4, "four section pieces, got " + std::to_string(ids.size()));
}

// Surfaces, parabolas, text boxes and paths, images, blocks and SVG: the C ABI test
// surfaces_parabolas_text_images_and_blocks_through_the_c_abi, through the wrapper.
static void surfaces_parabolas_text_images_and_blocks() {
    bs::Sketch s = fresh();
    bs::Solid cyl = take(bs::Solid::cylinder(3, 10), "cylinder");
    const std::array<double, 12> xz = {0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0};
    Ids sil = take(s.project_silhouette(cyl, xz, Ids{}, true), "project_silhouette");
    check(sil.size() == 2, "a cylinder seen side on has 2 silhouette lines, got " + std::to_string(sil.size()));
    std::uint32_t surf = bs::NONE;
    for (std::uint32_t f = 0; f < cyl.face_count(); ++f) {
        std::uint32_t id = take(s.reference_face(cyl, f, xz), "reference_face");
        check(take(s.kind(id), "kind") == "surface", "a referenced face is a surface");
        surf = id;
    }
    std::uint32_t p = take(s.add_point(1, 20), "p");
    std::uint32_t on = take(s.on_surface(p, surf), "on_surface");
    check(take(s.constraint_kind(on), "constraint_kind") == "on_surface", "on_surface reads back its kind");
    // a parabola
    Ids pts;
    for (const Vec2& q : std::vector<Vec2>{{0, 0}, {0, 1}, {2, 1}, {-2, 1}}) pts.push_back(take(s.add_point(q[0], q[1]), "p"));
    std::uint32_t par = take(s.add_parabola(pts[0], pts[1], pts[2], pts[3]), "add_parabola");
    check(take(s.kind(par), "kind") == "parabola", "a parabola");
    // a text box and a text on the parabola
    std::uint32_t a = take(s.add_point(0, 30), "p"), b = take(s.add_point(40, 50), "p");
    std::uint32_t tb = take(s.add_text_box(a, b, "AB\nC", std::nullopt, 5, "centre", "middle"), "add_text_box");
    check(take(s.kind(tb), "kind") == "text_box", "a text box");
    refused(s.add_text_box(a, b, "X", std::nullopt, 5, "middle"), Match::starts, "sketch_add_text_box: halign must be one of",
            "a bad halign");
    std::uint32_t tp = take(s.add_text_path(par, "P", std::nullopt, 1, true), "add_text_path");
    check(take(s.kind(tp), "kind") == "text_path", "a text path");
    // an image 2 x 1 pixels on a bottom edge 4 long
    const std::vector<std::uint8_t> px(8, 255);
    std::uint32_t o = take(s.add_point(100, 0), "p"), e = take(s.add_point(104, 0), "p");
    std::uint32_t img = take(s.add_image(o, e, px, 2, 1), "add_image");
    check(take(s.kind(img), "kind") == "image", "an image");
    check(take(s.image_size(img), "image_size") == std::make_pair(std::uint32_t(2), std::uint32_t(1)), "image size 2 x 1");
    check(take(s.image_rgba(img), "image_rgba") == px, "the pixels back");
    const std::array<double, 12> xy = {0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1};
    const std::array<double, 12> want = {100, 0, 0, 104, 0, 0, 104, 2, 0, 100, 2, 0};
    check(take(s.image_corners(img, xy), "image_corners") == want, "the image's corners");
    refused(s.add_image(o, e, std::vector<std::uint8_t>(7, 0), 2, 1), Match::starts, "sketch_add_image: ", "a short rgba");
    // a block of the parabola, placed once
    std::uint32_t blk = take(s.define_block("par", Ids{par}, pts[0]), "define_block");
    Ids inst = take(s.insert_block(blk, 50, 0), "insert_block");
    check(inst.size() == 3, "an instance: at, dir and one copy, got " + std::to_string(inst.size()));
    if (inst.size() == 3) check(take(s.kind(inst[2]), "kind") == "parabola", "the copy is a parabola");
    check(take(s.block_instance_count(blk), "block_instance_count") == 1, "one instance");
    check(take(s.block_instance(blk, 0), "block_instance") == inst, "the instance reads back");
    check(take(s.block_definition(blk), "block_definition") == Ids({pts[0], par}), "the definition: base, entities");
    check(take(s.blocks(), "blocks") == Ids({blk}), "one block");
    check(take(s.block_name(blk), "block_name") == "par", "the block's name");
    // svg
    check(take(bs::svg_profiles("<svg><circle r=\"2\"/></svg>"), "svg_profiles").size() == 1, "an svg circle is one profile");
}

// The centreline dimension is twice the distance to the axis; rho reads back.
static void centreline_and_rho_dimensions() {
    bs::Sketch s = fresh();
    std::uint32_t axis = take(s.add_line(take(s.add_point(0, 0), "p"), take(s.add_point(10, 0), "p")), "axis");
    take(s.fix(axis), "fix");
    std::uint32_t p = take(s.add_point(3, 4), "p");
    std::uint32_t d = take(s.centreline_distance(p, axis, 20), "centreline_distance");
    check(take(s.constraint_kind(d), "constraint_kind") == "centreline_distance", "centreline_distance kind");
    check(near(point_of(s, p)[1], 10, 1e-9), "the point moves to y = 10");
    std::uint32_t conic = take(s.add_conic(take(s.add_point(0, -20), "p"), {5, -15}, {10, -20}, 0.5), "add_conic");
    std::uint32_t r = take(s.rho(conic, 0.5), "rho");
    check(take(s.constraint_kind(r), "constraint_kind") == "rho", "rho kind");
    std::optional<double> v = take(s.constraint_value(r), "constraint_value");
    check(v.has_value() && near(*v, 0.5, 1e-12), "rho reads back 0.5");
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
        void (*run)();
    };
    const Test tests[] = {
        {"dimensions_a_plate_and_extrudes_it", dimensions_a_plate_and_extrudes_it},
        {"refuses_a_conflict_with_ids", refuses_a_conflict_with_ids},
        {"drag_moves_the_point_it_holds", drag_moves_the_point_it_holds},
        {"reference_follows_its_source", reference_follows_its_source},
        {"comes_from_a_profile_and_keeps_its_tangents", comes_from_a_profile_and_keeps_its_tangents},
        {"reads_back_what_it_holds", reads_back_what_it_holds},
        {"nurbs_and_finite", nurbs_and_finite},
        {"sense_sides_and_unknown_reads", sense_sides_and_unknown_reads},
        {"diagnosis_lists_name_redundant_and_conflicting", diagnosis_lists_name_redundant_and_conflicting},
        {"a_set_value_that_cannot_converge_is_refused_with_its_ids", a_set_value_that_cannot_converge_is_refused_with_its_ids},
        {"every_constraint_method_adds_its_kind", every_constraint_method_adds_its_kind},
        {"drag_sends_ascending_ids_and_refuses_a_repeat", drag_sends_ascending_ids_and_refuses_a_repeat},
        {"handle_closes_and_moves", handle_closes_and_moves},
        {"error_is_an_aggregate", error_is_an_aggregate},
        {"expressions_two_circles_follow_a_param", expressions_two_circles_follow_a_param},
        {"expressions_a_cycle_is_refused", expressions_a_cycle_is_refused},
        {"expressions_save_and_load", expressions_save_and_load},
        {"expressions_names_and_rename", expressions_names_and_rename},
        {"counts_flange_follows_its_three_parameters", counts_flange_follows_its_three_parameters},
        {"counts_polygon_rectangular_and_set_count", counts_polygon_rectangular_and_set_count},
        {"circle_at_and_arc_at_make_their_points", circle_at_and_arc_at_make_their_points},
        {"ellipse_and_elliptical_arc_with_a_major_radius", ellipse_and_elliptical_arc_with_a_major_radius},
        {"fitted_spline_with_a_start_handle", fitted_spline_with_a_start_handle},
        {"text_round_trips_and_adds_profiles", text_round_trips_and_adds_profiles},
        {"straight_and_arc_slots", straight_and_arc_slots},
        {"tangent_circles", tangent_circles},
        {"split_break_trim_extend_and_offset", split_break_trim_extend_and_offset},
        {"a_new_entity_refusal_names_its_call", a_new_entity_refusal_names_its_call},
        {"projecting_a_top_face_gives_four_fixed_lines_bounding_one_profile", projecting_a_top_face_gives_four_fixed_lines_bounding_one_profile},
        {"projecting_every_edge_sees_the_uprights_end_on", projecting_every_edge_sees_the_uprights_end_on},
        {"intersecting_a_block_at_its_middle_gives_four_pieces", intersecting_a_block_at_its_middle_gives_four_pieces},
        {"surfaces_parabolas_text_images_and_blocks", surfaces_parabolas_text_images_and_blocks},
        {"centreline_and_rho_dimensions", centreline_and_rho_dimensions},
    };
    for (const Test& t : tests) {
        int before = failures;
        t.run();
        std::printf("%s %s\n", failures == before ? "ok  " : "FAIL", t.name);
    }
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("sketch: ok\n");
    return 0;
}
