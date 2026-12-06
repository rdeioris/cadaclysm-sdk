// Topology operations -- Solid::glue, compsolid, cell_count, cell and cells, curves_boolean,
// make_periodic and repeat, the mixed solid x sheet booleans and the boolean.fuzzy_value option --
// at parity with the Python reference's tests, every figure computed by hand: unit-section boxes
// side by side, a line through a 2-cube, a 6-long bar cut to a 2-long periodic cell. The kernel's
// own correctness is the kernel's tests' job. Needs the kernel library and a license; the exit
// code is the verdict.
//
//     cadaclysm_topology_ops_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <utility>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;
using bs::CurvesOp;
using bs::NurbsCurve;
using bs::Profile;
using bs::Solid;
using bs::Vec3;

static int failures = 0;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

// The call must have been refused with a message starting `prefix`.
template <class T>
static void refused(const Result<T>& r, const std::string& prefix, const std::string& what) {
    if (r.ok()) {
        check(false, what + ": expected a refusal, but the call succeeded");
        return;
    }
    const std::string& got = r.error().message;
    check(got.compare(0, prefix.size(), prefix) == 0, what + ": refused with \"" + got + "\", wanted \"" + prefix + "...\"");
}

static bool near(double a, double b, double tol) { return std::fabs(a - b) <= tol; }

// The unit-section box from x0 to x1: cuboid(x1 - x0, 1, 1) moved to ((x0 + x1) / 2, .5, .5).
static Result<Solid> box(double x0, double x1) {
    CADACLYSM_TRY(c, Solid::cuboid(x1 - x0, 1, 1));
    return c.translate((x0 + x1) / 2, 0.5, 0.5);
}

static Result<double> volume(const Solid& s) {
    CADACLYSM_TRY(m, s.mass());
    return m.volume;
}

static Result<void> glue_and_compsolid() {
    CADACLYSM_TRY(a, box(0, 1));
    CADACLYSM_TRY(b, box(1, 3));
    CADACLYSM_TRY(glued, Solid::glue(bs::Solids{a, b}, 1e-7));
    check(glued.face_count() == 10, "glue: " + std::to_string(glued.face_count()) + " faces, not 10");
    CADACLYSM_TRY(gv, volume(glued));
    check(near(gv, 3, 1e-9), "glue: volume " + std::to_string(gv));
    CADACLYSM_TRY(gn, glued.cell_count());
    check(gn == 1, "glue: " + std::to_string(gn) + " cells, not 1");

    CADACLYSM_TRY(comp, Solid::compsolid(bs::Solids{a, b}, 1e-7));
    check(comp.face_count() == 11, "compsolid: " + std::to_string(comp.face_count()) + " faces, not 11");
    CADACLYSM_TRY(cn, comp.cell_count());
    check(cn == 2, "compsolid: " + std::to_string(cn) + " cells, not 2");
    CADACLYSM_TRY(cells, comp.cells());
    std::vector<double> vols;
    for (const Solid& c : cells) {
        CADACLYSM_TRY(v, volume(c));
        vols.push_back(v);
    }
    std::sort(vols.begin(), vols.end());
    check(vols.size() == 2 && near(vols[0], 1, 1e-9) && near(vols[1], 2, 1e-9), "compsolid: cell volumes");
    refused(comp.cell(2), "cell: ", "cell 2 of 2");

    CADACLYSM_TRY(apart, box(5, 6));
    Result<Solid> none = Solid::glue(bs::Solids{a, apart});
    check(!none.ok() && none.error().message.find("share no whole face") != std::string::npos,
          "glue of boxes apart: " + (none.ok() ? std::string("succeeded") : none.error().message));
    return {};
}

static Result<void> a_compound_keeps_its_bodies() {
    CADACLYSM_TRY(a, box(0, 1));
    CADACLYSM_TRY(b, box(1, 3));
    CADACLYSM_TRY(c, box(10, 11));
    CADACLYSM_TRY(whole, Solid::compound(bs::Solids{a, b, c}));
    check(whole.face_count() == 18, "compound: " + std::to_string(whole.face_count()) + " faces, not 18");
    CADACLYSM_TRY(bodies, whole.lumps());
    check(bodies.size() == 3, "compound: " + std::to_string(bodies.size()) + " bodies, not 3");
    CADACLYSM_TRY(v, volume(whole));
    check(near(v, 4, 1e-9), "compound: volume " + std::to_string(v));
    refused(Solid::compound(bs::Solids{}), "compound: no solids", "compound of nothing");
    return {};
}

static Result<void> curves_against_a_box() {
    CADACLYSM_TRY(cube, Solid::cuboid(2, 2, 2));
    CADACLYSM_TRY(line, NurbsCurve::make({Vec3{-3, 0, 0}, Vec3{3, 0, 0}}, 1));
    std::vector<NurbsCurve> lines;
    lines.push_back(std::move(line));
    CADACLYSM_TRY(inside, cube.curves_boolean(lines, CurvesOp::common, 1e-7));
    check(inside.size() == 1, "common: " + std::to_string(inside.size()) + " curves, not 1");
    if (!inside.empty()) {
        CADACLYSM_TRY(l, inside[0].length());
        check(near(l.length, 2, 1e-6), "common: length " + std::to_string(l.length));
    }
    CADACLYSM_TRY(outside, cube.curves_boolean(lines, CurvesOp::cut, 1e-7));
    double total = 0;
    for (const NurbsCurve& c : outside) {
        CADACLYSM_TRY(l, c.length());
        total += l.length;
    }
    check(near(total, 4, 1e-6), "cut: total length " + std::to_string(total));
    return {};
}

static Result<void> a_periodic_cell_repeated() {
    CADACLYSM_TRY(bar, Solid::cuboid(6, 1, 1));
    CADACLYSM_TRY(cell, bar.make_periodic({2, 0, 0}, {0, 0, 0}, 1e-6));
    CADACLYSM_TRY(cv, volume(cell));
    check(near(cv, 2, 1e-9), "make_periodic: volume " + std::to_string(cv));
    CADACLYSM_TRY(row, cell.repeat({2, 0, 0}, {3, 1, 1}, 1e-6));
    check(row.face_count() == 14, "repeat: " + std::to_string(row.face_count()) + " faces, not 14");
    CADACLYSM_TRY(rv, volume(row));
    check(near(rv, 6, 1e-9), "repeat: volume " + std::to_string(rv));
    refused(bar.make_periodic({0, 0, 0}), "make_periodic: ", "no period");
    return {};
}

static Result<void> a_box_against_a_sheet() {
    CADACLYSM_TRY(square, Profile::rect(4, 4));
    CADACLYSM_TRY(xy, bs::Frame::xy());
    CADACLYSM_TRY(sheet, Solid::face(square, xy));
    CADACLYSM_TRY(cube, Solid::cuboid(2, 2, 2));
    CADACLYSM_TRY(patch, cube.common(sheet, 1e-6));
    CADACLYSM_TRY(pm, patch.mass());
    check(near(pm.area, 4, 1e-6), "common with a sheet: area " + std::to_string(pm.area));
    CADACLYSM_TRY(halves, cube.cut(sheet, 1e-6));
    CADACLYSM_TRY(lumps, halves.lumps());
    check(lumps.size() == 2, "cut by a sheet: " + std::to_string(lumps.size()) + " lumps, not 2");
    for (const Solid& l : lumps) {
        CADACLYSM_TRY(v, volume(l));
        check(near(v, 4, 1e-6), "cut by a sheet: half of volume " + std::to_string(v));
    }
    return {};
}

static Result<void> the_fuzzy_value_closes_a_gap() {
    CADACLYSM_TRY(a, box(0, 1));
    CADACLYSM_TRY(b, box(1 + 1e-4, 2));
    CADACLYSM_TRY_VOID(bs::set_option("boolean.fuzzy_value", 1e-3));
    Result<Solid> fuzzy = a.join(b, 1e-6);
    Result<void> reset = bs::set_option("boolean.fuzzy_value", 0.0);  // before any early return
    if (!fuzzy) return fuzzy.error();
    if (!reset) return reset.error();
    CADACLYSM_TRY(one, fuzzy->lumps());
    check(one.size() == 1, "fuzzy join: " + std::to_string(one.size()) + " lumps, not 1");
    CADACLYSM_TRY(plain, a.join(b, 1e-6));
    CADACLYSM_TRY(two, plain.lumps());
    check(two.size() == 2, "join with the fuzzy value off: " + std::to_string(two.size()) + " lumps, not 2");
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
        {"glue_and_compsolid", glue_and_compsolid},
        {"a_compound_keeps_its_bodies", a_compound_keeps_its_bodies},
        {"curves_against_a_box", curves_against_a_box},
        {"a_periodic_cell_repeated", a_periodic_cell_repeated},
        {"a_box_against_a_sheet", a_box_against_a_sheet},
        {"the_fuzzy_value_closes_a_gap", the_fuzzy_value_closes_a_gap},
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
    std::printf("topology_ops: ok\n");
    return 0;
}
