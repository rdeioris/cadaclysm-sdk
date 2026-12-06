// Solid part properties, Assembly properties and bill of materials, the materials table and
// Document::materials, over cadaclysm_blacksmith.py's test_part_properties_*,
// test_assembly_properties_and_bom, test_materials_table_and_user_materials and
// test_document_materials_* (the figures worked out by hand). Properties, a bill of materials and
// materials are JSON text: the checks read what they need out of it.
// Needs the kernel library and a license; the exit code is the verdict.
//
//     cadaclysm_properties_bom_materials_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cmath>
#include <cstdio>
#include <cstdlib>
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
    while (at < text.size() && text[at] == ' ') ++at;
    return std::strtod(text.c_str() + at, nullptr);
}

static std::size_t count(const std::string& text, const std::string& needle) {
    std::size_t n = 0;
    for (std::size_t p = text.find(needle); p != std::string::npos; p = text.find(needle, p + 1)) ++n;
    return n;
}

static Result<void> properties() {
    CADACLYSM_TRY(box, bs::Solid::cuboid(10, 10, 10));
    CADACLYSM_TRY(none, box.properties());
    check(none == "{}", "a new solid's properties are " + none);
    CADACLYSM_TRY(numbered, box.with_property("part_number", "BRKT-001"));
    CADACLYSM_TRY(part, numbered.with_property("qty", 2.0));
    CADACLYSM_TRY(props, part.properties());
    check(has(props, "\"part_number\":\"BRKT-001\"") && number_after(props, "qty") == 2 && count(props, "\":") == 2,
          "the properties are " + props);
    CADACLYSM_TRY(less, part.without_property("qty"));
    CADACLYSM_TRY(less_props, less.properties());
    check(less_props == "{\"part_number\":\"BRKT-001\"}", "without qty the properties are " + less_props);
    CADACLYSM_TRY(dated, part.with_property_json("released", R"({"date": "2026-11-29"})"));
    CADACLYSM_TRY(dated_props, dated.properties());
    check(has(dated_props, "\"released\":{\"date\":\"2026-11-29\"}"), "the date reads back as " + dated_props);
    CADACLYSM_TRY(cyl, bs::Solid::cylinder(2, 30));
    CADACLYSM_TRY(cut, part.cut(cyl));
    CADACLYSM_TRY(cut_props, cut.properties());
    check(has(cut_props, "BRKT-001"), "a boolean lost its first operand's properties: " + cut_props);
    CADACLYSM_TRY(filed, box.with_file_properties({{"part:vendor", "Acme"}, {"colour", "red"}}));
    CADACLYSM_TRY(filed_props, filed.properties());
    check(filed_props == "{\"vendor\":\"Acme\"}", "the file properties are " + filed_props);
    Result<bs::Solid> bad_date = box.with_property_json("d", R"({"date": "2026-02-30"})");
    check(!bad_date && bad_date.error().message.rfind("with_property", 0) == 0, "2026-02-30 was taken as a date");
    Result<bs::Solid> empty_key = box.with_property("", "x");
    check(!empty_key && empty_key.error().message.rfind("with_property", 0) == 0, "an empty key was taken");
    return {};
}

static Result<void> bom() {
    CADACLYSM_TRY(cuboid, bs::Solid::cuboid(10, 10, 10));
    CADACLYSM_TRY(numbered, cuboid.with_property("part_number", "P-1"));
    CADACLYSM_TRY(steel, numbered.with_property("material", "Steel S235"));
    CADACLYSM_TRY(top, bs::Assembly::create("top"));
    CADACLYSM_TRY(xy, bs::Frame::xy());
    CADACLYSM_TRY(along, bs::Frame::xy({20, 0, 0}));
    CADACLYSM_TRY(a, top.place_solid(steel, xy));
    CADACLYSM_TRY(b, top.place_solid(steel, along));
    (void)a;
    (void)b;
    CADACLYSM_TRY_VOID(top.set_property("part_number", "ASM-1"));
    CADACLYSM_TRY(props, top.properties());
    check(props == "{\"part_number\":\"ASM-1\"}", "the assembly's properties are " + props);
    CADACLYSM_TRY_VOID(top.set_property("revision", "A"));
    CADACLYSM_TRY_VOID(top.remove_property("revision"));
    CADACLYSM_TRY(again, top.properties());
    check(again == "{\"part_number\":\"ASM-1\"}", "remove_property left " + again);
    CADACLYSM_TRY(flat, top.bom("parts"));
    std::size_t rows = flat.find("\"rows\":");
    check(count(flat.substr(rows), "\"item\":") == 1, "the parts list has not one row: " + flat);
    check(number_after(flat, "quantity", rows) == 2, "the row's quantity is not 2: " + flat);
    // 1000 mm^3 x 7.85e-6 kg/mm^3
    check(near(number_after(flat, "unit_mass", rows), 7.85e-3, 1e-6), "the unit mass is not 7.85e-3: " + flat);
    CADACLYSM_TRY(csv, top.bom_csv("top", std::nullopt, std::vector<std::string>{"part_number"}));
    check(csv.substr(0, csv.find("\r\n")) == "item,quantity,part_number,unit_mass,total_mass", "the CSV header is off: " + csv);
    check(csv.size() >= 2 && csv.substr(csv.size() - 2) == "\r\n", "the CSV does not end CRLF");
    Result<std::string> sideways = top.bom("sideways");
    check(!sideways && has(sideways.error().message, "bom"), "mode sideways was taken");
    Result<void> empty_key = top.set_property("", "x");
    check(!empty_key && empty_key.error().message.rfind("assembly_set_property", 0) == 0, "an empty assembly key was taken");
    return {};
}

static Result<void> materials() {
    CADACLYSM_TRY(table, bs::materials());
    std::size_t first = table.find("\"name\":\"");
    check(first != std::string::npos && table.compare(first + 8, 11, "Steel S235\"") == 0, "the first material is not Steel S235: " + table);
    check(count(table, "\"name\":") >= 20, "the table has fewer than 20 materials");
    CADACLYSM_TRY(steel, bs::material("steel"));
    check(number_after(steel, "density") == 7850, "steel's density is not 7850: " + steel);
    CADACLYSM_TRY_VOID(bs::define_material("Test alloy cpp", 5000, 1e11));
    Result<std::string> mine = bs::material("test alloy cpp");
    check(mine && number_after(*mine, "density") == 5000 && number_after(*mine, "youngs_modulus") == 1e11,
          "the user material does not read back");
    check(bs::forget_material("Test alloy cpp"), "forget_material found no user material");
    check(!bs::forget_material("Test alloy cpp"), "forget_material forgot it twice");
    Result<std::string> gone = bs::material("Test alloy cpp");
    check(!gone && gone.error().message.rfind("material: no material", 0) == 0, "a forgotten material is still there");
    Result<void> bad = bs::define_material("Bad", -1);
    check(!bad && has(bad.error().message, "define_material"), "a negative density was taken");
    return {};
}

static Result<void> document() {
    CADACLYSM_TRY(doc, bs::Document::make("mm"));
    CADACLYSM_TRY(none, doc.materials());
    check(none == "{}", "a new document has materials: " + none);
    CADACLYSM_TRY(set, doc.apply(R"({"op": "material", "name": "Mystery", "material": {"density": 5000}})"));
    (void)set;
    CADACLYSM_TRY(mine, doc.materials());
    std::size_t at = mine.find("\"Mystery\":");
    check(at != std::string::npos && number_after(mine, "density", at) == 5000, "Mystery's density is not 5000: " + mine);
    CADACLYSM_TRY(undone, doc.undo());
    check(undone, "undo took nothing back");
    CADACLYSM_TRY(after, doc.materials());
    check(after == "{}", "undo left materials: " + after);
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
    Result<void> (*const parts[])() = {properties, bom, materials, document};
    for (auto part : parts) {
        Result<void> outcome = part();
        if (!outcome) {
            std::fprintf(stderr, "FAIL: %s\n", outcome.error().message.c_str());
            return 1;
        }
    }
    if (failures) {
        std::fprintf(stderr, "%d properties/bom/materials check(s) failed\n", failures);
        return 1;
    }
    std::puts("properties_bom_materials: OK");
    return 0;
}
