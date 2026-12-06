// Pin-slot joints, joint inference and exploded views -- the pin_slot pair kind,
// infer_joints, Assembly::pair_candidate, explode_step, explode_step_count,
// exploded_placements, explode_trail, explode_trails and explode_animation -- at parity with
// the Python reference's tests test_a_pin_slot_pair_slides_along_x_then_turns_about_z,
// test_a_shaft_in_a_plate_infers_a_cylindrical_joint_and_applies_it,
// test_an_explode_lifts_then_turns_the_lid_and_plays_as_an_animation and
// test_explodes_refuse_in_their_own_words in test_cadaclysm_blacksmith.py, every figure
// hand-computed there. Needs the kernel library and a license; the exit code is the verdict.
//
//     cadaclysm_mechanisms_plus_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <optional>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::Assembly;
using bs::ExplodeKind;
using bs::Frame;
using bs::JointCandidate;
using bs::JointPick;
using bs::Solid;
using bs::Vec3;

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

static void must_do(Result<void> r, const std::string& what) {
    if (!r.ok()) {
        std::fprintf(stderr, "FAIL: %s: %s\n", what.c_str(), r.error().message.c_str());
        std::exit(1);
    }
}

// The call must have been refused with exactly `message`.
template <class T>
static void refused(const Result<T>& r, const std::string& message, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    check(r.error().message == message, what + ": refused with \"" + r.error().message + "\", not \"" + message + "\"");
}

// The world axes moved to (x, y, z).
static Frame at(double x, double y, double z) { return must(Frame::xy({x, y, z}), "Frame::xy"); }

// Whether got and want agree within abs, number for number.
template <std::size_t N>
static bool near_all(const std::array<double, N>& got, const std::vector<double>& want, double abs) {
    if (want.size() > N) return false;
    for (std::size_t i = 0; i < want.size(); ++i) {
        if (!(std::fabs(got[i] - want[i]) <= abs)) return false;
    }
    return true;
}

static std::string show(const std::array<double, 12>& f) {
    std::string s;
    for (double v : f) s += num(v) + " ";
    return s;
}

static void a_pin_slot_pair_slides_along_x_then_turns_about_z() {
    Solid cube = must(Solid::cuboid(1, 1, 1), "cuboid");
    Assembly a = must(Assembly::create("arm"), "assembly");
    must(a.place_solid(cube, at(0, 0, 0), std::string_view("g")), "place g");
    must(a.place_solid(cube, at(2, 0, 0), std::string_view("m")), "place m");
    must_do(a.link("ground", {"g"}), "link ground");
    must_do(a.link("moving", {"m"}), "link moving");
    must_do(a.joint("j", "ground", "moving"), "joint");
    bs::PairOptions options;
    options.ranges = std::vector<bs::Range>{bs::Range{-10.0, 10.0}, bs::Range{}};
    must_do(a.pair("j", "pin_slot", at(0, 0, 0), options), "pair pin_slot");
    must(a.pose({bs::StateRow{"j", {5.0, PI / 2}}}), "pose within range");
    refused(a.pose({bs::StateRow{"j", {11.0, 0.0}}}), "posed: value 0 of joint 'j' is 11, outside its range", "pose out of range");
}

static void a_shaft_in_a_plate_infers_a_cylindrical_joint_and_applies_it() {
    Solid plate = must(must(Solid::cuboid(40, 40, 10), "plate").translate(0, 0, 5), "translate plate");
    Solid hole = must(must(Solid::cylinder(5, 30), "hole").translate(0, 0, -10), "translate hole");
    Solid holed = must(plate.cut(hole), "cut");
    Solid shaft = must(Solid::cylinder(5, 30), "shaft");
    Frame below = at(0, 0, -10);
    std::vector<JointCandidate> found = must(bs::infer_joints(shaft, holed, below), "infer_joints");
    const std::vector<std::pair<std::string, double>> want = {{"cylindrical", 0.9}, {"revolute", 0.9},    {"revolute", 0.9},
                                                              {"revolute", 0.8},    {"cylindrical", 0.7}, {"cylindrical", 0.7}};
    const double zs[] = {5, 0, 10, 5, 0, 10};
    check(found.size() == want.size(), std::to_string(found.size()) + " candidates, not 6");
    if (found.size() != want.size()) return;
    for (std::size_t i = 0; i < want.size(); ++i) {
        check(found[i].kind == want[i].first && found[i].score == want[i].second,
              "candidate " + std::to_string(i) + " is " + found[i].kind + " " + num(found[i].score));
        check(std::fabs(found[i].frame.raw()[2] - zs[i]) <= 1e-9, "candidate " + std::to_string(i) + " at z " + num(found[i].frame.raw()[2]));
    }
    check(found[1].edge_b.has_value() && !found[1].face_b.has_value(), "the 2nd rests on the rim edge");
    const std::string sliding = "held from sliding";
    const std::string& r3 = found[3].reason;
    check(r3.size() >= sliding.size() && r3.compare(r3.size() - sliding.size(), sliding.size(), sliding) == 0, "4th reason: " + r3);
    const JointCandidate& best = found[0];
    check(best.reason.rfind("concentric cylinders", 0) == 0, "best reason: " + best.reason);
    check(near_all(best.frame.raw(), {0, 0, 5}, 1e-9) && std::fabs(std::fabs(best.frame.raw()[11]) - 1) <= 1e-12,
          "best frame " + show(best.frame.raw()));
    check(best.face_a && best.face_b && !best.edge_a && !best.edge_b, "best rests on two faces");
    if (!best.face_a || !best.face_b) return;
    std::vector<JointCandidate> same = must(bs::infer_joints(shaft, holed, below, std::nullopt, JointPick::face(*best.face_a)), "pick_a");
    bool equal = same.size() == found.size();
    for (std::size_t i = 0; equal && i < same.size(); ++i) {
        equal = same[i].kind == found[i].kind && same[i].frame == found[i].frame && same[i].score == found[i].score &&
                same[i].reason == found[i].reason && same[i].face_a == found[i].face_a && same[i].face_b == found[i].face_b &&
                same[i].edge_a == found[i].edge_a && same[i].edge_b == found[i].edge_b;
    }
    check(equal, "picked to the shaft's face, the same six");
    std::vector<JointCandidate> wall =
        must(bs::infer_joints(shaft, holed, below, std::nullopt, std::nullopt, JointPick::face(*best.face_b)), "pick_b");
    check(wall.size() == 2 && wall[0].kind == "cylindrical" && wall[1].kind == "revolute",
          "picked to the hole's wall: " + std::to_string(wall.size()) + " candidates");
    Assembly rig = must(Assembly::create("rig"), "rig");
    must(rig.place_solid(holed, at(0, 0, 0), std::string_view("plate")), "place plate");
    must(rig.place_solid(shaft, below, std::string_view("shaft")), "place shaft");
    must_do(rig.link("ground", {"plate"}), "link ground");
    must_do(rig.link("moving", {"shaft"}), "link moving");
    must_do(rig.joint("j", "ground", "moving"), "joint");
    must_do(rig.pair_candidate("j", best), "pair_candidate");
    must(rig.pose({bs::StateRow{"j", {3.0, 0.0}}}), "pose the applied candidate");
    refused(bs::infer_joints(shaft, holed, std::nullopt, std::nullopt, JointPick::face(50)), "infer_joints: face 50 of 3 on a",
            "a face pick past the last");
}

static void an_explode_lifts_then_turns_the_lid_and_plays_as_an_animation() {
    Solid cube = must(Solid::cuboid(2, 2, 2), "cuboid");
    Assembly a = must(Assembly::create("box"), "assembly");
    must(a.place_solid(cube, at(0, 0, 0), std::string_view("base")), "place base");
    must(a.place_solid(cube, at(0, 0, 2), std::string_view("lid")), "place lid");
    check(must(a.explode_step("e", {"lid"}, ExplodeKind::translate, {0, 0, 1}, 10), "translate step") == 0, "translate step index");
    check(must(a.explode_step("e", {"lid"}, ExplodeKind::rotate, {0, 0, 1}, PI / 2, Vec3{-1, 0, 3}), "rotate step") == 1,
          "rotate step index");
    check(must(a.explode_step_count("e"), "explode_step_count") == 2, "two steps");
    std::vector<Frame> half = must(a.exploded_placements("e", 0.5), "exploded_placements 0.5");
    check(half.size() == 2 && near_all(half[1].raw(), {0, 0, 7}, 1e-12), "half way");
    std::vector<Frame> end = must(a.exploded_placements("e", 2), "exploded_placements 2");
    check(end.size() == 2, "two placements");
    if (end.size() != 2) return;
    check(end[0] == at(0, 0, 0), "the base stays: " + show(end[0].raw()));
    check(near_all(end[1].raw(), {-1, 1, 12, 0, 1, 0, -1, 0, 0, 0, 0, 1}, 1e-12), "the lid fully exploded: " + show(end[1].raw()));
    std::vector<std::vector<Vec3>> trails = must(a.explode_trails("e"), "explode_trails");
    check(trails.size() == 2 && trails[0].size() == 1 && trails[1].size() == 20, "trail lengths");
    if (trails.size() == 2 && trails[1].size() == 20) {
        const std::vector<Vec3>& lid = trails[1];
        check(near_all(lid[0], {0, 0, 2}, 1e-12) && near_all(lid[1], {0, 0, 12}, 1e-12) && near_all(lid[19], {-1, 1, 12}, 1e-12),
              "the lid's trail");
    }
    bs::Animation anim = must(a.explode_animation("e", 2), "explode_animation");
    std::vector<std::string> targets = must(anim.targets(), "targets");
    check(targets == std::vector<std::string>{"lid"} && anim.size() == 2, "animation targets and tracks");
    std::array<double, 16> m = must(anim.placement_at(std::string("lid"), 4), "placement_at");
    std::array<double, 3> carried = {};
    for (std::size_t i = 0; i < 3; ++i) carried[i] = m[8 + i] * 2 + m[12 + i];
    check(near_all(carried, {-1, 1, 12}, 1e-12), "the animation carries (0, 0, 2) to " + num(carried[0]) + " " + num(carried[1]) + " " +
                                                     num(carried[2]));
    must(a.place_solid(cube, at(6, 0, 0), std::string_view("side")), "place side");
    must(a.explode_step("r", {"base", "side"}, ExplodeKind::radial, {0, 0, 1}, 4, Vec3{0, 0, 0}), "radial step");
    std::vector<Frame> radial = must(a.exploded_placements("r", 1), "exploded_placements r");
    check(radial.size() == 3 && near_all(radial[0].raw(), {0, 0, 0}, 1e-12) && near_all(radial[2].raw(), {10, 0, 0}, 1e-12), "radial");
}

static void explodes_refuse_in_their_own_words() {
    Assembly a = must(Assembly::create("box"), "assembly");
    must(a.place_solid(must(Solid::cuboid(2, 2, 2), "cuboid"), at(0, 0, 0), std::string_view("lid")), "place lid");
    refused(a.explode_step("e", {"lid"}, ExplodeKind::radial, {0, 0, 1}, 1), "explode_step: a radial step needs a pivot", "radial, no pivot");
    refused(a.explode_step_count("e"), "explode_step_count: assembly 'box' has no explode named 'e'", "unknown explode");
    must(a.explode_step("e", {"lid"}, ExplodeKind::translate, {0, 0, 1}, 1), "translate step");
    refused(a.exploded_placements("e", 1.5), "exploded_placements: t is 1.5, outside [0, 1]", "t past the end");
    refused(a.explode_animation("e", 0), "explode_animation: seconds_per_step must be positive and finite", "zero seconds a step");
}

int main(int argc, char** argv) {
    if (argc > 1) must_do(bs::license(argv[1]), "license");
    a_pin_slot_pair_slides_along_x_then_turns_about_z();
    a_shaft_in_a_plate_infers_a_cylindrical_joint_and_applies_it();
    an_explode_lifts_then_turns_the_lid_and_plays_as_an_animation();
    explodes_refuse_in_their_own_words();
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("mechanisms_plus: ok\n");
    return 0;
}
