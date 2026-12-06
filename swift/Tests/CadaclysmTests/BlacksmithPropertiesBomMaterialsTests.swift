// Part properties, the bill of materials and physical materials, as Python's
// test_part_properties / test_bom / test_materials / test_document_materials check them, on
// hand-computed figures.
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

final class BlacksmithPropertiesBomMaterialsTests: XCTestCase {
    func testPartPropertiesOnASolid() throws {
        let cube = try Solid.cuboid(10, 10, 10)
        let s = try cube.withProperty("part_number", "BRKT-001").withProperty("qty", 2)
        XCTAssertEqual(try s.properties, ["part_number": .text("BRKT-001"), "qty": .number(2)])
        XCTAssertEqual(try s.withoutProperty("qty").properties, ["part_number": .text("BRKT-001")])
        XCTAssertEqual(try cube.properties, [:])
        let dated = try cube.withProperty("released", .date("2026-11-29"))
        XCTAssertEqual(try dated.properties, ["released": .date("2026-11-29")])
        XCTAssertEqual(try cube.withPropertyJson("released", #"{"date": "2026-11-29"}"#).properties,
                       ["released": .date("2026-11-29")])
        let bad = refusal { _ = try cube.withProperty("released", .date("2026-02-30")) }
        XCTAssertTrue(bad?.hasPrefix("with_property") ?? false, "said \(bad ?? "nothing")")
        let empty = refusal { _ = try cube.withProperty("", "x") }
        XCTAssertTrue(empty?.hasPrefix("with_property") ?? false, "said \(empty ?? "nothing")")
    }

    func testBomOfAnAssemblyWithPartProperties() throws {
        let steel = try Solid.cuboid(10, 10, 10).withProperty("part_number", "P-1").withProperty("material", "Steel S235")
        let top = try Assembly("top")
        try top.place(steel, try Frame.xy())
        try top.place(steel, try Frame.xy(SIMD3(20, 0, 0)))
        try top.setProperty("part_number", "ASM-1")
        XCTAssertEqual(try top.properties, ["part_number": .text("ASM-1")])
        try top.setProperty("revision", "B")
        try top.removeProperty("revision")
        XCTAssertEqual(try top.properties, ["part_number": .text("ASM-1")])
        let bom = try top.bom("parts")
        XCTAssertEqual(bom.rows.count, 1)
        XCTAssertEqual(bom.rows[0].quantity, 2)
        XCTAssertTrue(rel(bom.rows[0].unitMass ?? 0, 7.85e-3, 1e-6), "\(String(describing: bom.rows[0].unitMass))")
        XCTAssertEqual(bom.rows[0].properties["part_number"], .text("P-1"))
        let csv = try top.bomCsv("top", columns: ["part_number"])
        XCTAssertTrue(csv.hasPrefix("item,quantity,part_number,unit_mass,total_mass\r\n"), csv)
        XCTAssertTrue(csv.hasSuffix("\r\n"), csv)
        let said = refusal { _ = try top.bom("sideways") }
        XCTAssertTrue(said?.contains("bom") ?? false, "said \(said ?? "nothing")")
    }

    func testPhysicalMaterialsBuiltInAndUserDefined() throws {
        let all = try materials()
        XCTAssertGreaterThanOrEqual(all.count, 20)
        XCTAssertEqual(all.first?.name, "Steel S235")
        XCTAssertEqual(try material("steel").density, 7850)
        try defineMaterial("Test alloy swift", density: 5000, poissonRatio: 0.33)
        let m = try material("test alloy swift")
        XCTAssertEqual(m.density, 5000)
        XCTAssertEqual(m.poissonRatio, 0.33)
        XCTAssertNil(m.youngsModulus)
        XCTAssertTrue(try forgetMaterial("Test alloy swift"))
        XCTAssertFalse(try forgetMaterial("Test alloy swift"))
        let unknown = refusal { _ = try material("test alloy swift") }
        XCTAssertTrue(unknown?.hasPrefix("material") ?? false, "said \(unknown ?? "nothing")")
        let bad = refusal { try defineMaterial("Bad", density: -1) }
        XCTAssertTrue(bad?.hasPrefix("define_material") ?? false, "said \(bad ?? "nothing")")
    }

    func testDocumentMaterialsByTheMaterialOp() throws {
        let doc = try Document("mm")
        XCTAssertEqual(try doc.materials(), [:])
        try doc.apply(#"{"op": "material", "name": "Mystery", "material": {"density": 5000}}"#)
        XCTAssertEqual(try doc.materials()["Mystery"]?.density, 5000)
        XCTAssertTrue(try doc.undo())
        XCTAssertEqual(try doc.materials(), [:])
    }
}
