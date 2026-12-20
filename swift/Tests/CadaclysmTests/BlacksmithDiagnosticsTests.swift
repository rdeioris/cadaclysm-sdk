// Structured diagnostics from the kernel: `Solid.checkDiagnostics` and `Document.diagnostics`,
// as Python's test_check_diagnostics_* and test_document_diagnostics_* and the C ABI's
// diagnostics_abi.rs check them.
import Blacksmith
import Cadaclysm
import Foundation
import XCTest

final class BlacksmithDiagnosticsTests: XCTestCase {
    func testAThinSlabsCheckGivesItsSliversAsWarningsWithTheirFaces() throws {
        let thin = try Solid.cuboid(4, 4, 0.01)
        let found = try thin.check(tolerance: 0.05)
        let report = try thin.checkDiagnostics(tolerance: 0.05)
        XCTAssertEqual(report.count, found.count)
        let slivers = zip(report, found).filter { $0.0.code == "sliver_face" }
        XCTAssertEqual(slivers.count, 4, "\(report)")
        for (d, f) in slivers {
            XCTAssertEqual(d.level, "warning")
            XCTAssertEqual(f.kind, "sliver_face")
            XCTAssertEqual(d.faces, [f.index!])
            XCTAssertEqual(d.edges, [])
            XCTAssertEqual(d.nodes, [])
            XCTAssertTrue(d.message.hasPrefix("sliver_face: the first solid, face \(f.index!)"), d.message)
        }
        XCTAssertEqual(Set(slivers.map { $0.0.faces[0] }).count, 4, "four distinct faces")
        // The JSON is the same entries.
        XCTAssertEqual(try Diagnostic.decode(report.json), report.entries)
        XCTAssertThrowsError(try thin.checkDiagnostics(tolerance: -1)) {
            XCTAssertEqual(($0 as? BuildError)?.message, "check: tolerance must be positive and finite")
        }
    }

    func testAFailedDocumentNodeIsAnErrorEntryNamingIt() throws {
        let doc = try Document("mm")
        _ = try doc.apply(#"{"op": "add", "node": {"id": "fine", "kind": "solid.sphere", "r": 10}}"#)
        _ = try doc.apply(#"{"op": "param", "name": "k", "value": -1}"#)
        _ = try doc.apply(#"{"op": "add", "node": {"id": "bad", "kind": "solid.sphere", "r": "=k"}}"#)
        XCTAssertEqual(try doc.diagnostics().count, 0, "not evaluated yet")
        try doc.evaluate()
        let report = try doc.diagnostics()
        XCTAssertEqual(report.map { [$0.level, $0.code] }, [["error", "node_error"]])
        XCTAssertEqual(report[0].nodes, ["bad"])
        XCTAssertFalse(report[0].message.isEmpty)
        let errors = try JSONSerialization.jsonObject(with: Data(try doc.errors().utf8)) as? [[String: Any]]
        XCTAssertEqual(errors?.first?["message"] as? String, report[0].message)
        XCTAssertEqual(try Diagnostic.decode(report.json), report.entries)
        XCTAssertTrue(report.json.contains(#""nodes":["bad"]"#), report.json)
    }
}
