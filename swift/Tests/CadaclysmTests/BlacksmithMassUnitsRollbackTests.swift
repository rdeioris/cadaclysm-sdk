// Assembly mass properties, the unit API and the document rollback marker, as Python's
// test_assembly_mass_properties_by_the_parallel_axis_theorem, test_units_convert_evaluate_format_and_list
// and test_document_rollback_marker check them, on hand-computed figures.
import Blacksmith
import Foundation
import XCTest

/// The library's message for what `body` refused, or nil when it threw nothing.
private func refusal(_ body: () throws -> Void) -> String? {
    do {
        try body()
    } catch let error as BuildError {
        return error.message
    } catch {
        return "not a BuildError: \(error)"
    }
    return nil
}

private func rel(_ a: Double, _ b: Double, _ tol: Double) -> Bool { abs(a - b) <= tol * abs(b) }

private func states(_ status: String) throws -> [String: String] {
    let rows = try JSONSerialization.jsonObject(with: Data(status.utf8)) as? [[String: Any]] ?? []
    var out: [String: String] = [:]
    for row in rows { out[row["id"] as? String ?? "?"] = row["state"] as? String ?? "?" }
    return out
}

final class BlacksmithMassUnitsRollbackTests: XCTestCase {
    func testAssemblyMassPropertiesByTheParallelAxisTheorem() throws {
        let cube = try Solid.cuboid(2, 2, 2)
        let pair = try Assembly("pair")
        try pair.place(cube, try Frame.xy(), name: "a")
        try pair.place(cube, try Frame.xy(SIMD3(10, 0, 0)), name: "b")
        let m = try pair.massProperties(density: 2.7, densities: ["a": 7.85])
        XCTAssertTrue(rel(m.mass, 8 * (7.85 + 2.7), 1e-9), "\(m.mass)")
        XCTAssertTrue(rel(m.centroid[0], 10 * 2.7 / (7.85 + 2.7), 1e-9), "\(m.centroid)")
        XCTAssertEqual(m.parts.count, 2)
        XCTAssertEqual(m.parts[0].path, "a")
        XCTAssertEqual(m.parts[0].density, 7.85, accuracy: 1e-12)
        XCTAssertEqual(m.parts[1].density, 2.7, accuracy: 1e-12)
        XCTAssertTrue(m.principalMoments[0] <= m.principalMoments[1] && m.principalMoments[1] <= m.principalMoments[2])
        let said = refusal { _ = try pair.massProperties(densities: ["c": 1]) }
        XCTAssertTrue(said?.contains("'c' names no placement or part") ?? false, "said \(said ?? "nothing")")
    }

    func testUnitsConvertEvaluateFormatAndList() throws {
        XCTAssertEqual(try Units.convert(1, "in", "mm"), 25.4, accuracy: 1e-12)
        let said = refusal { _ = try Units.convert(1, "mm^2", "in") }
        XCTAssertTrue(said?.contains("convert: `mm^2` is an area, `in` a length") ?? false, "said \(said ?? "nothing")")
        XCTAssertEqual(try Units.evaluate("1 in + 3 mm", "mm"), 28.4, accuracy: 1e-12)
        XCTAssertEqual(try Units.format(12.7, "mm", precision: 2), "12.70 mm")
        let rows = try Units.list()
        XCTAssertGreaterThanOrEqual(rows.count, 7)
        let names = rows.map(\.name)
        XCTAssertEqual(Array(names.prefix(7)), ["mm", "cm", "m", "in", "ft", "deg", "rad"])
        XCTAssertTrue(["kg", "s", "N"].allSatisfy { names.contains($0) }, "\(names)")
        XCTAssertEqual(rows.first?.name, "mm")
        XCTAssertEqual(rows.first?.quantity, "length")
    }

    func testDocumentRollbackMarker() throws {
        let doc = try Document("mm")
        try doc.apply(#"{"op": "add", "node": {"id": "a", "kind": "solid.cuboid", "x": 1, "y": 1, "z": 1}}"#)
        try doc.apply(#"{"op": "add", "node": {"id": "b", "kind": "solid.cuboid", "x": 2, "y": 2, "z": 2}}"#)
        XCTAssertNil(try doc.rollback())
        try doc.apply(#"{"op": "rollback", "at": 1}"#)
        XCTAssertEqual(try doc.rollback(), 1)
        XCTAssertEqual(try states(try doc.evaluate()), ["a": "ok", "b": "rolled_back"])
        XCTAssertTrue(try doc.undo())
        XCTAssertNil(try doc.rollback())
        try doc.rollTo(after: "a")
        XCTAssertEqual(try doc.rollback(), 1)
        try doc.rollTo()
        XCTAssertNil(try doc.rollback())
    }
}
