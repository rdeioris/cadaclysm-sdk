// Assembly::mass_properties, Units and Document::rollback/roll_to, over cadaclysm_blacksmith.py's
// test_assembly_mass_properties_by_the_parallel_axis_theorem, test_units_convert_evaluate_format_and_list
// and test_document_rollback_marker (the figures worked out by hand). The mass report and the unit
// list are JSON text: the checks read the numbers they need out of it.
// Needs the kernel library and a license; the exit code is the verdict.
//
//     cadaclysm_mass_units_rollback_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <optional>
#include <string>
#include <vector>

using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;

static int failures = 0;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

static bool near(double got, double want, double rel) { return std::fabs(got - want) <= rel * std::fabs(want); }

static bool has(const std::string& text, const std::string& needle) { return text.find(needle) != std::string::npos; }

// The number after the first `"key":` at or after `from` in `text` (NaN when there is none).
static double number_after(const std::string& text, const std::string& key, std::size_t from = 0) {
    std::size_t at = text.find("\"" + key + "\":", from);
    if (at == std::string::npos) return std::nan("");
    at += key.size() + 3;
    while (at < text.size() && (text[at] == ' ' || text[at] == '[')) ++at;
    return std::strtod(text.c_str() + at, nullptr);
}

// The mass report with its "parts" list cut off: what is left is the top-level figures.
static std::string top_level(const std::string& report) {
    std::size_t at = report.find("\"parts\":");
    if (at == std::string::npos) return report;
    std::size_t open = report.find('[', at), depth = 0, end = open;
    for (; end < report.size(); ++end) {
        if (report[end] == '[') ++depth;
        if (report[end] == ']' && --depth == 0) break;
    }
    return report.substr(0, at) + report.substr(end + 1);
}

static Result<void> mass() {
    CADACLYSM_TRY(cuboid, bs::Solid::cuboid(2, 2, 2));
    CADACLYSM_TRY(cube, cuboid.named("brick"));
    CADACLYSM_TRY(pair, bs::Assembly::create("pair"));
    CADACLYSM_TRY(xy, bs::Frame::xy());
    CADACLYSM_TRY(along, bs::Frame::xy({10, 0, 0}));
    CADACLYSM_TRY(a, pair.place_solid(cube, xy, "a"));
    CADACLYSM_TRY(b, pair.place_solid(cube, along, "b"));
    check(a == "a" && b == "b", "the placements are '" + a + "' and '" + b + "'");

    CADACLYSM_TRY(m, pair.mass_properties(2.7, {{"a", 7.85}}));
    std::string top = top_level(m);
    double total = number_after(top, "mass");
    check(near(total, 8 * (7.85 + 2.7), 1e-9), "the mass is " + std::to_string(total) + ", not 84.4");
    double cx = number_after(top, "centroid");
    check(near(cx, 10 * 2.7 / (7.85 + 2.7), 1e-9), "the centroid's x is " + std::to_string(cx));
    // A 2 mm cube's own moment is m * 8 / 12; about y at the origin, b's offset adds m d^2.
    double ma = 8 * 7.85, mb = 8 * 2.7;
    std::size_t origin = top.find("\"inertia_origin\":");
    // inertia_origin's row 1, column 1: the fifth number of the three rows.
    std::size_t at = top.find('[', origin);
    std::vector<double> rows;
    while (rows.size() < 9 && at != std::string::npos) {
        while (at < top.size() && (top[at] == '[' || top[at] == ' ' || top[at] == ',' || top[at] == ']')) ++at;
        char* end = nullptr;
        rows.push_back(std::strtod(top.c_str() + at, &end));
        at = static_cast<std::size_t>(end - top.c_str());
    }
    check(rows.size() == 9 && near(rows[4], (ma + mb) * 8 / 12 + mb * 100, 1e-9), "inertia_origin[1][1] is off");
    check(has(m, "\"accuracy_met\": true"), "accuracy is not met: " + m);

    std::size_t parts = m.find("\"parts\":");
    std::size_t paths = 0;
    for (std::size_t p = m.find("\"path\":", parts); p != std::string::npos; p = m.find("\"path\":", p + 1)) ++paths;
    check(paths == 2, "the report lists " + std::to_string(paths) + " parts, not 2");
    check(near(number_after(m, "density", parts), 7.85, 1e-12), "the first part's density is not 7.85");
    check(has(m.substr(parts), "\"name\": \"brick\""), "the parts are not named brick");

    CADACLYSM_TRY(by_name, pair.mass_properties(1.0, {{"brick", 1.0}}));
    check(near(number_after(top_level(by_name), "mass"), 16, 1e-9), "by the solid's name the mass is not 16");

    Result<std::string> stray = pair.mass_properties(1.0, {{"c", 1.0}});
    check(!stray && has(stray.error().message, "assembly_mass: 'c' names no placement or part"),
          "a key naming nothing was not refused as it should be");
    CADACLYSM_TRY(empty, bs::Assembly::create("empty"));
    Result<std::string> none = empty.mass_properties();
    check(!none && has(none.error().message, "assembly_mass: the assembly has no parts"), "an empty assembly was weighed");
    return {};
}

static Result<void> units() {
    CADACLYSM_TRY(inch, bs::Units::convert(1, "in", "mm"));
    check(near(inch, 25.4, 1e-12), "1 in is " + std::to_string(inch) + " mm");
    CADACLYSM_TRY(area, bs::Units::convert(1, "cm^2", "mm^2"));
    check(near(area, 100, 1e-12), "1 cm^2 is " + std::to_string(area) + " mm^2");
    Result<double> mixed = bs::Units::convert(1, "mm^2", "in");
    check(!mixed && has(mixed.error().message, "convert: `mm^2` is an area, `in` a length"), "an area converted to a length");
    CADACLYSM_TRY(sum, bs::Units::evaluate("1 in + 3 mm", "mm"));
    check(near(sum, 28.4, 1e-12), "1 in + 3 mm is " + std::to_string(sum) + " mm");
    CADACLYSM_TRY(bare, bs::Units::evaluate("2 + 1 in", "in"));
    check(near(bare, 3, 1e-12), "2 + 1 in is " + std::to_string(bare) + " in");
    Result<double> named = bs::Units::evaluate("w + 1", "mm");
    check(!named && has(named.error().message, "evaluate: unknown name `w`"), "a name evaluated");
    CADACLYSM_TRY(two, bs::Units::format(12.7, "mm", 2));
    check(two == "12.70 mm", "format(12.7, mm, 2) is '" + two + "'");
    CADACLYSM_TRY(three, bs::Units::format(12.7, "mm"));
    check(three == "12.700 mm", "format(12.7, mm) is '" + three + "'");
    CADACLYSM_TRY(list, bs::Units::list());
    std::vector<std::string> names;
    for (std::size_t p = list.find("\"name\": \""); p != std::string::npos; p = list.find("\"name\": \"", p + 1)) {
        std::size_t start = p + 9;
        names.push_back(list.substr(start, list.find('"', start) - start));
    }
    const std::vector<std::string> first = {"mm", "cm", "m", "in", "ft", "deg", "rad"};
    check(names.size() >= 7 && std::equal(first.begin(), first.end(), names.begin()), "the unit list does not start mm cm m in ft deg rad: " + list);
    for (const char* want : {"kg", "s", "N"}) {
        check(std::find(names.begin(), names.end(), want) != names.end(), std::string("the unit list has no ") + want + ": " + list);
    }
    // mass, time and force; simplify and parse
    CADACLYSM_TRY(kg, bs::Units::convert(1, "kg", "g"));
    check(near(kg, 1000, 1e-12), "1 kg is " + std::to_string(kg) + " g");
    CADACLYSM_TRY(plain, bs::Units::simplify("mm*mm/s"));
    check(plain == "mm^2/s", "simplify(mm*mm/s) is '" + plain + "'");
    Result<std::string> bad = bs::Units::simplify("bogus");
    check(!bad && has(bad.error().message, "simplify: "), "an unreadable unit simplified");
    CADACLYSM_TRY(q, bs::Units::parse("3 N*m/m"));
    check(q.value == 3.0 && q.unit == "N", "parse(3 N*m/m) is " + std::to_string(q.value) + " " + q.unit);
    CADACLYSM_TRY(sum_q, bs::Units::parse("1 in + 3 mm"));
    check(near(sum_q.value, 28.4, 1e-12) && sum_q.unit == "mm", "parse(1 in + 3 mm) is " + std::to_string(sum_q.value) + " " + sum_q.unit);
    Result<bs::Quantity> unparsed = bs::Units::parse("w + 1");
    check(!unparsed && has(unparsed.error().message, "parse: "), "a name parsed");
    return {};
}

static Result<void> rollback() {
    CADACLYSM_TRY(doc, bs::Document::make("mm"));
    CADACLYSM_TRY(added_a, doc.apply(R"({"op": "add", "node": {"id": "a", "kind": "solid.cuboid", "x": 1, "y": 1, "z": 1}})"));
    CADACLYSM_TRY(added_b, doc.apply(R"({"op": "add", "node": {"id": "b", "kind": "solid.cuboid", "x": 2, "y": 2, "z": 2}})"));
    (void)added_a;
    (void)added_b;
    CADACLYSM_TRY(none, doc.rollback());
    check(!none, "a new document has a rollback marker");
    CADACLYSM_TRY(moved, doc.apply(R"({"op": "rollback", "at": 1})"));
    (void)moved;
    CADACLYSM_TRY(one, doc.rollback());
    check(one && *one == 1, "the marker is not at 1");
    CADACLYSM_TRY(status, doc.evaluate());
    check(has(status, R"({"id": "a", "state": "ok")") && has(status, R"({"id": "b", "state": "rolled_back")"),
          "b is not rolled back: " + status);
    CADACLYSM_TRY(undone, doc.undo());
    check(undone, "undo took nothing back");
    CADACLYSM_TRY(gone, doc.rollback());
    check(!gone, "undo left the marker");
    // roll_to: a position, just after a node, and none
    CADACLYSM_TRY(r1, doc.roll_to(1));
    (void)r1;
    CADACLYSM_TRY(at1, doc.rollback());
    check(at1 && *at1 == 1, "roll_to(1) did not put the marker at 1");
    CADACLYSM_TRY(r2, doc.roll_to(std::nullopt, std::string("b")));
    (void)r2;
    CADACLYSM_TRY(at_end, doc.rollback());
    check(!at_end, "a marker at the end is none");
    CADACLYSM_TRY(r3, doc.roll_to(0));
    (void)r3;
    CADACLYSM_TRY(at0, doc.rollback());
    check(at0 && *at0 == 0, "roll_to(0) did not put the marker at 0");
    CADACLYSM_TRY(r4, doc.roll_to());
    (void)r4;
    CADACLYSM_TRY(cleared, doc.rollback());
    check(!cleared, "roll_to() did not take the marker away");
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
    Result<void> (*const parts[])() = {mass, units, rollback};
    for (auto part : parts) {
        Result<void> outcome = part();
        if (!outcome) {
            std::fprintf(stderr, "FAIL: %s\n", outcome.error().message.c_str());
            return 1;
        }
    }
    if (failures) {
        std::fprintf(stderr, "%d mass/units/rollback check(s) failed\n", failures);
        return 1;
    }
    std::puts("mass_units_rollback: OK");
    return 0;
}
