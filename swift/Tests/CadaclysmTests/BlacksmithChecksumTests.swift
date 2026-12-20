// Content checksums and memory estimates over the release library: Python's checksum tests,
// trimmed to what proves the marshalling -- the exact 64 bits of the two cross-language pins,
// equal for the same input, changed by an edit, and an estimate that grows with the model.
@testable import Blacksmith
import Foundation
import XCTest

private func hex(_ c: UInt64) -> String { String(format: "%016llx", c) }

final class BlacksmithChecksumTests: XCTestCase {
    func testSolidChecksumPinAndEdits() throws {
        let a = try Solid.cuboid(10, 20, 30)
        XCTAssertEqual(hex(try a.checksum()), "415cebe0585515b8")
        XCTAssertEqual(try Solid.cuboid(10, 20, 30).checksum(), try a.checksum())
        XCTAssertNotEqual(try a.translate(0, 0, 1e-9).checksum(), try a.checksum())
        XCTAssertEqual(try a.withAttribute("material", "steel").checksum(), try a.checksum())
        XCTAssertGreaterThan(try a.memoryEstimate(), 0)
    }

    func testTriangleMeshChecksumPin() throws {
        let positions: [SIMD3<Double>] = [SIMD3(0, 0, 0), SIMD3(1, 0, 0), SIMD3(0, 1, 0), SIMD3(0, 0, 1)]
        let triangles: [(UInt32, UInt32, UInt32)] = [(0, 2, 1), (0, 1, 3), (0, 3, 2), (1, 2, 3)]
        let tet = try TriangleMesh(positions, triangles)
        XCTAssertEqual(hex(try tet.checksum()), "25f336327969b5b8")
        XCTAssertEqual(try TriangleMesh(positions, triangles).checksum(), try tet.checksum())
        XCTAssertGreaterThan(try tet.memoryEstimate(), 0)
    }

    func testCurveAndSurfaceChecksumAndEstimate() throws {
        let pts: [SIMD3<Double>] = [SIMD3(0, 0, 0), SIMD3(1, 2, 0), SIMD3(3, 1, 0), SIMD3(4, 3, 1)]
        let curve = try NurbsCurve(pts, degree: 3)
        XCTAssertEqual(try NurbsCurve(pts, degree: 3).checksum(), curve.checksum())
        var moved = pts
        moved[2].z = 0.5
        XCTAssertNotEqual(try NurbsCurve(moved, degree: 3).checksum(), curve.checksum())
        let line = try NurbsCurve([SIMD3(0, 0, 0), SIMD3(1, 0, 0)], degree: 1)
        let long = (0..<40).map { SIMD3<Double>(Double($0), sin(Double($0) * 0.3), 0) }
        let big = try NurbsCurve(long, degree: 3)
        XCTAssertGreaterThan(line.memoryEstimate(), 0)
        XCTAssertGreaterThan(big.memoryEstimate(), line.memoryEstimate())

        let net: [SIMD3<Double>] = [SIMD3(0, 0, 0), SIMD3(0, 1, 0), SIMD3(1, 0, 0), SIMD3(1, 1, 1)]
        let surface = try NurbsSurface(net, counts: (2, 2), degreeU: 1, degreeV: 1)
        XCTAssertEqual(try NurbsSurface(net, counts: (2, 2), degreeU: 1, degreeV: 1).checksum(), try surface.checksum())
        var bent = net
        bent[3].z = 2
        XCTAssertNotEqual(try NurbsSurface(bent, counts: (2, 2), degreeU: 1, degreeV: 1).checksum(), try surface.checksum())
        XCTAssertGreaterThan(try surface.memoryEstimate(), 0)
    }
}
