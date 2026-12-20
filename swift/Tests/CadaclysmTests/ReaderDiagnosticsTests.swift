// A reader scene's diagnostics as structured entries (`Scene.diagnosticEntries`), one per line
// `diagnostics` gives, as Python's test_diagnostic_entries_are_one_per_line_with_its_text.
import Cadaclysm
import Foundation
import XCTest

final class ReaderDiagnosticsTests: XCTestCase {
    func testDiagnosticEntriesAreOnePerLineWithItsText() throws {
        let ply = "ply\nformat ascii 1.0\nelement vertex 3\nproperty float x\nproperty float y\nproperty float z\n"
            + "element face 2\nproperty list uchar int vertex_indices\nelement tristrips 1\nproperty list int int vertex_indices\n"
            + "end_header\n0 0 0\n1 0 0\n0 1 0\n3 0 1 2\n3 0 1 9\n3 0 1 2\n"
        let scene = try Cadaclysm.openMemory(Array(ply.utf8), format: "ply")
        defer { scene.close() }
        let lines = scene.diagnostics
        let entries = try scene.diagnosticEntries
        XCTAssertGreaterThanOrEqual(lines.count, 2, "\(lines)")
        XCTAssertEqual(entries.map(\.message), lines)
        XCTAssertTrue(Set(["unread", "dropped"]).isSubset(of: Set(entries.map(\.code))), "\(entries)")
        for e in entries {
            XCTAssertTrue(["info", "warning"].contains(e.level), "\(e)")
            XCTAssertEqual(e.faces, [])
            XCTAssertEqual(e.edges, [])
            XCTAssertEqual(e.nodes, [])
        }
    }
}
