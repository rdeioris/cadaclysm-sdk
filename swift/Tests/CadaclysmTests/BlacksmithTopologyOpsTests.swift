// Glue, compsolid, cells, curves against a solid, periodic, mixed solid x sheet booleans and the
// fuzzy value over the release library: Python's test_cadaclysm_blacksmith.py topology ops, every
// figure a closed form written out here. The kernel's own correctness is the kernel's tests' job.
@testable import Blacksmith
import Foundation
import XCTest

/// The library's message for what `body` refused, or nil when it did not throw a BuildError.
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

private func check(_ prefix: String, file: StaticString = #filePath, line: UInt = #line, _ body: () throws -> Void) {
    let message = refusal(body) ?? "no error, wanted \(prefix)"
    XCTAssertTrue(message.hasPrefix(prefix), message, file: file, line: line)
}

private func mass(_ solid: Solid) throws -> Mass {
    let m: Mass = try solid.mass()
    return m
}

private func volume(_ solid: Solid) throws -> Double { try mass(solid).volume }

/// The unit-section box from `x0` to `x1` along x, from 0 to 1 along y and z.
private func box(_ x0: Double, _ x1: Double) throws -> Solid {
    try Solid.cuboid(x1 - x0, 1, 1).translate((x0 + x1) / 2, 0.5, 0.5)
}

final class BlacksmithTopologyOpsTests: XCTestCase {
    func testGlueAndCompsolidShareTheWallFace() throws {
        let a = try box(0, 1), b = try box(1, 3)
        let glued = try Solid.glue([a, b], tolerance: 1e-7)
        XCTAssertEqual(try glued.faceCount, 10)
        XCTAssertEqual(try volume(glued), 3, accuracy: 1e-9)
        XCTAssertEqual(try glued.cellCount(), 1)

        let comp = try Solid.compsolid([a, b], tolerance: 1e-7)
        XCTAssertEqual(try comp.faceCount, 11)
        XCTAssertEqual(try comp.cellCount(), 2)
        let volumes = try comp.cells().map { try volume($0) }.sorted()
        XCTAssertEqual(volumes.count, 2)
        XCTAssertEqual(volumes[0], 1, accuracy: 1e-9)
        XCTAssertEqual(volumes[1], 2, accuracy: 1e-9)
        check("cell: ") { _ = try comp.cell(2) }

        let message = refusal { _ = try Solid.glue([a, try box(5, 6)]) } ?? "no error"
        XCTAssertTrue(message.contains("share no whole face"), message)
    }

    func testCompoundKeepsDisjointAndTouchingBodies() throws {
        let whole = try Solid.compound([try box(0, 1), try box(1, 3), try box(10, 11)])
        XCTAssertEqual(try whole.faceCount, 18)
        XCTAssertEqual(try whole.lumps().count, 3, "the touching pair stays two bodies")
        XCTAssertEqual(try volume(whole), 4, accuracy: 1e-9)
        check("compound: no solids") { _ = try Solid.compound([]) }
    }

    func testCurvesBooleanKeepsThePiecesInsideOrOutside() throws {
        let cube = try Solid.cuboid(2, 2, 2)
        let line = try NurbsCurve([SIMD3(-3, 0, 0), SIMD3(3, 0, 0)], degree: 1)
        let inside = try cube.curvesBoolean([line], op: .common, tolerance: 1e-7)
        XCTAssertEqual(inside.count, 1)
        XCTAssertEqual(try inside[0].length().length, 2, accuracy: 1e-6)
        let outside = try cube.curvesBoolean([line], op: .cut, tolerance: 1e-7)
        XCTAssertEqual(try outside.map { try $0.length().length }.reduce(0, +), 4, accuracy: 1e-6)
    }

    func testMakePeriodicTrimsOnePeriodAndRepeatGluesItBack() throws {
        let bar = try Solid.cuboid(6, 1, 1)
        let cell = try bar.makePeriodic(SIMD3(2, 0, 0), first: SIMD3(0, 0, 0), tolerance: 1e-6)
        XCTAssertEqual(try volume(cell), 2, accuracy: 1e-9)
        let row = try cell.repeat(SIMD3(2, 0, 0), counts: (3, 1, 1), tolerance: 1e-6)
        XCTAssertEqual(try row.faceCount, 14)
        XCTAssertEqual(try volume(row), 6, accuracy: 1e-9)
        check("make_periodic: ") { _ = try bar.makePeriodic(SIMD3(0, 0, 0)) }
    }

    func testASolidAndASheetGoThroughJoinCutCommon() throws {
        let sheet = try Solid.face(try Profile.rect(4, 4), try Frame.xy())
        let cube = try Solid.cuboid(2, 2, 2)
        XCTAssertEqual(try mass(try cube.common(sheet, tolerance: 1e-6)).area, 4, accuracy: 1e-6)
        let halves = try cube.cut(sheet, tolerance: 1e-6).lumps()
        XCTAssertEqual(halves.count, 2)
        for half in halves { XCTAssertEqual(try volume(half), 4, accuracy: 1e-6) }
    }

    func testTheFuzzyValueJoinsBoxesAGapApart() throws {
        try setOption("boolean.fuzzy_value", 1e-3)
        defer { try? setOption("boolean.fuzzy_value", 0) }
        XCTAssertEqual(try box(0, 1).join(try box(1 + 1e-4, 2), tolerance: 1e-6).lumps().count, 1)
        try setOption("boolean.fuzzy_value", 0)
        XCTAssertEqual(try box(0, 1).join(try box(1 + 1e-4, 2), tolerance: 1e-6).lumps().count, 2)
    }
}
