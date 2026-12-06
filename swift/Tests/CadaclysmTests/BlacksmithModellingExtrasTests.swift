// Flip, two-distance and angle chamfers, tolerance reset, booleans over lists and the minimal box
// over the release library: Python's modelling extras test, its hand-computed figures.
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

/// The plain-data mass (`Solid` has two `mass` overloads).
private func mass(_ solid: Solid) throws -> Mass { try solid.mass() }

final class BlacksmithModellingExtrasTests: XCTestCase {
    func testModellingExtras() throws {
        // flip
        let cube = try Solid.cuboid(2, 2, 2)
        XCTAssertTrue(try mass(try cube.flip()).inverted)
        let back = try cube.flip().flip()
        XCTAssertEqual(try mass(back).volume, 8, accuracy: 1e-9)
        XCTAssertFalse(try mass(back).inverted)
        check("flip: face 9 of 6") { _ = try cube.flip([9]) }

        // chamfers
        let c = try Solid.cuboid(10, 10, 10)
        let face = try c.edgeRows[0].faces[0]
        let two = try c.chamferTwoDistances([0], face, 1, 2)
        XCTAssertEqual(try two.faceCount, 7)
        XCTAssertEqual(try mass(two).volume, 990, accuracy: 1e-6)
        XCTAssertEqual(try mass(try c.chamferTwoDistances([0], face, 2, 1)).volume, 990, accuracy: 1e-6)
        XCTAssertEqual(try mass(try c.chamferAngle([0], face, 1, atan(2.0))).volume, 990, accuracy: 1e-6)
        check("chamfer: ") { _ = try c.chamferAngle([0], face, 1, 3.0) }

        // tolerances
        XCTAssertFalse(try cube.isTolerant(0))
        XCTAssertFalse(try cube.resetTolerances().isTolerant(0))
        check("edge_is_tolerant: edge 99 of ") { _ = try cube.isTolerant(99) }

        // booleans over lists
        let plate = try Solid.cuboid(10, 10, 1)
        var pegs: [Solid] = []
        for x in [-2.5, 2.5] {
            for y in [-2.5, 2.5] { pegs.append(try Solid.cylinder(1, 3).translate(x, y, -1.5)) }
        }
        let cut = try Solid.booleanMany([plate], pegs, op: .cut, tolerance: 1e-5)
        XCTAssertEqual(cut.count, 1)
        XCTAssertEqual(try mass(cut[0]).volume, 100 - 4 * Double.pi, accuracy: 1e-6)
        let cubes = try (0..<4).map { try Solid.cuboid(1, 1, 1).translate(Double($0), 0, 0) }
        let joined = try Solid.booleanMany(cubes, [], op: .join, tolerance: 1e-5)
        XCTAssertEqual(joined.count, 1)
        XCTAssertEqual(try mass(joined[0]).volume, 4, accuracy: 1e-9)
        let far = try Solid.cuboid(1, 1, 1).translate(50, 50, 50)
        check("boolean_many: target 1: ") { _ = try Solid.booleanMany([cubes[0], far], [cubes[0]], op: .common, tolerance: 1e-5) }
        check("boolean_many: no targets") { _ = try Solid.booleanMany([], cubes, op: .cut) }

        // minimal box
        let n = sqrt(14.0)
        let block = try Solid.cuboid(6, 4, 2).rotate((origin: SIMD3(0, 0, 0), direction: SIMD3(1 / n, 2 / n, 3 / n)), 0.7)
        let m = try block.minimalBox(1e-6)
        XCTAssertEqual(8 * m.half.x * m.half.y * m.half.z / 48, 1, accuracy: 1e-3)
        XCTAssertGreaterThanOrEqual(m.half.x, m.half.y)
        XCTAssertGreaterThanOrEqual(m.half.y, m.half.z)
        check("minimal_box: ") { _ = try block.minimalBox(.nan) }
    }
}
