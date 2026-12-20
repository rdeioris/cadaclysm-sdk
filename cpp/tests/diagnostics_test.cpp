// Structured diagnostics: blacksmith::Solid::check_diagnostics and Document::diagnostics
// (cadaclysm_blacksmith_check_diagnostics, _document_diagnostics and the per-entry readers)
// and the reader's Scene::diagnostic_entries (cadaclysm_diagnostics_json), as Python's
// test_check_diagnostics_*, test_document_diagnostics_* and test_diagnostic_entries_* check
// them. Needs a license, no sample file. The exit code is the verdict.
//
//     cadaclysm_diagnostics_test [cadaclysm.lic]
#include <cadaclysm/cadaclysm_blacksmith.hpp>

#include <cstdio>
#include <set>
#include <string>
#include <vector>

using cadaclysm::Diagnostic;
using cadaclysm::Result;
namespace bs = cadaclysm::blacksmith;

static int failures = 0;

static void check(bool ok, const std::string& what) {
    if (ok) return;
    std::fprintf(stderr, "FAIL: %s\n", what.c_str());
    ++failures;
}

static Result<void> slab() {
    CADACLYSM_TRY(thin, bs::Solid::cuboid(4, 4, 0.01));
    CADACLYSM_TRY(found, thin.check(0.05));
    CADACLYSM_TRY(report, thin.check_diagnostics(0.05));
    check(report.size() == found.size(), "one entry per finding");
    std::set<std::uint32_t> faces;
    std::size_t slivers = 0;
    for (std::size_t i = 0; i < report.size() && i < found.size(); ++i) {
        const Diagnostic& d = report[i];
        if (d.code != "sliver_face") continue;
        ++slivers;
        check(d.level == "warning", "a sliver is a warning, not " + d.level);
        check(found[i].kind == "sliver_face", "the finding beside it is a sliver too");
        check(found[i].index && d.faces == std::vector<std::uint32_t>{*found[i].index}, "a sliver names its one face");
        check(d.edges.empty() && d.nodes.empty(), "a sliver names no edge and no node");
        const std::string head = "sliver_face: the first solid, face " + std::to_string(found[i].index.value_or(0));
        check(d.message.compare(0, head.size(), head) == 0, "the message: " + d.message);
        if (!d.faces.empty()) faces.insert(d.faces[0]);
    }
    check(slivers == 4, "the four 0.01-wide sides, got " + std::to_string(slivers));
    check(faces.size() == 4, "four distinct faces");
    CADACLYSM_TRY(again, cadaclysm::parse_diagnostics(report.json));
    check(again == report.entries, "the JSON reads back to the same entries");
    Result<bs::Diagnostics> refused = thin.check_diagnostics(-1.0);
    check(!refused.ok() && refused.error().message == "check: tolerance must be positive and finite",
          "a bad tolerance is refused as check() refuses it");
    return {};
}

static Result<void> document() {
    CADACLYSM_TRY(doc, bs::Document::make("mm"));
    CADACLYSM_TRY_VOID(doc.apply(R"({"op": "add", "node": {"id": "fine", "kind": "solid.sphere", "r": 10}})"));
    CADACLYSM_TRY_VOID(doc.apply(R"({"op": "param", "name": "k", "value": -1})"));
    CADACLYSM_TRY_VOID(doc.apply(R"({"op": "add", "node": {"id": "bad", "kind": "solid.sphere", "r": "=k"}})"));
    CADACLYSM_TRY(before, doc.diagnostics());
    check(before.empty(), "not evaluated yet");
    CADACLYSM_TRY_VOID(doc.evaluate());
    CADACLYSM_TRY(report, doc.diagnostics());
    check(report.size() == 1, "one entry, got " + std::to_string(report.size()));
    if (report.size() == 1) {
        check(report[0].level == "error" && report[0].code == "node_error", "an error node_error, got " + report[0].level + " " + report[0].code);
        check(report[0].nodes == std::vector<std::string>{"bad"}, "it names the failed node");
        check(!report[0].message.empty(), "it says why");
    }
    check(report.json.find(R"("nodes":["bad"])") != std::string::npos, "the JSON names the node: " + report.json);
    CADACLYSM_TRY(again, cadaclysm::parse_diagnostics(report.json));
    check(again == report.entries, "the JSON reads back to the same entries");
    return {};
}

static Result<void> reader() {
    const std::string ply =
        "ply\nformat ascii 1.0\nelement vertex 3\nproperty float x\nproperty float y\nproperty float z\n"
        "element face 2\nproperty list uchar int vertex_indices\nelement tristrips 1\nproperty list int int vertex_indices\n"
        "end_header\n0 0 0\n1 0 0\n0 1 0\n3 0 1 2\n3 0 1 9\n3 0 1 2\n";
    CADACLYSM_TRY(scene, cadaclysm::open_memory(ply.data(), ply.size(), "ply"));
    std::vector<std::string> lines = scene.diagnostics();
    CADACLYSM_TRY(entries, scene.diagnostic_entries());
    check(lines.size() >= 2, "the PLY has at least two diagnostics");
    check(entries.size() == lines.size(), "one entry per line");
    std::set<std::string> codes;
    for (std::size_t i = 0; i < entries.size() && i < lines.size(); ++i) {
        check(entries[i].message == lines[i], "entry " + std::to_string(i) + " is its line: " + entries[i].message);
        check(entries[i].level == "info" || entries[i].level == "warning", "level " + entries[i].level);
        check(entries[i].faces.empty() && entries[i].edges.empty() && entries[i].nodes.empty(), "a reader entry names nothing");
        codes.insert(entries[i].code);
    }
    check(codes.count("unread") && codes.count("dropped"), "unread and dropped among the codes");
    CADACLYSM_TRY(again, cadaclysm::parse_diagnostics(scene.diagnostics_json()));
    check(again == entries, "diagnostics_json is the same entries");
    check(!cadaclysm::parse_diagnostics("[{\"level\": ").ok(), "a truncated text is refused");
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
    for (Result<void> (*part)() : {slab, document, reader}) {
        Result<void> outcome = part();
        if (!outcome) {
            std::fprintf(stderr, "FAIL: %s\n", outcome.error().message.c_str());
            return 1;
        }
    }
    if (failures) {
        std::fprintf(stderr, "%d failure(s)\n", failures);
        return 1;
    }
    std::printf("diagnostics: ok\n");
    return 0;
}
