// The ellipsoid, the Hermite spline, torsion, rotation-minimising frames and the mesh measure over
// the release library: Python's curve and mesh extras test, its hand-computed figures.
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

private func near(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ tol: Double, file: StaticString = #filePath, line: UInt = #line) {
    for i in 0..<3 { XCTAssertEqual(a[i], b[i], accuracy: tol, "component \(i): \(a) vs \(b)", file: file, line: line) }
}

/// The twisted cubic (t, t^2, t^3) on [0, 1] as a Hermite spline.
private func twistedCubic() throws -> NurbsCurve {
    try NurbsCurve.hermite([SIMD3(0, 0, 0), SIMD3(1, 1, 1)], [SIMD3(1, 0, 0), SIMD3(1, 2, 3)])
}

final class BlacksmithCurveMeshExtrasTests: XCTestCase {
    func testEllipsoid() throws {
        let e = try Solid.ellipsoid(1, 2, 3)
        XCTAssertEqual(try e.faceCount, 1)
        let mass: Mass = try e.mass()
        let volume = mass.volume
        XCTAssertEqual(volume, 8 * Double.pi, accuracy: 1e-6)
        check("ellipsoid: ") { _ = try Solid.ellipsoid(1, 0, 1) }
    }

    func testHermiteAndTorsion() throws {
        let c = try twistedCubic()
        near(try c.point(0.5), SIMD3(0.5, 0.25, 0.125), 1e-12)
        XCTAssertEqual(try c.torsion(0), 3, accuracy: 1e-12)
        XCTAssertEqual(try c.torsion(1), 3.0 / 19.0, accuracy: 1e-12)
        check("nurbs_curve_torsion: ") { _ = try c.torsion(2) }
        check("nurbs_curve_hermite: ") { _ = try NurbsCurve.hermite([SIMD3(0, 0, 0)], [SIMD3(1, 0, 0)]) }
        check("nurbs_curve_hermite: ") { _ = try NurbsCurve.hermite([SIMD3(0, 0, 0), SIMD3(1, 1, 1)], [SIMD3(1, 0, 0)]) }
    }

    func testPerpendicularFrames() throws {
        let c = try twistedCubic()
        let frames = try c.perpendicularFrames([0, 0.3, 0.9])
        XCTAssertEqual(frames.count, 3)
        near(frames[1].origin, try c.point(0.3), 1e-12)
        near(frames[2].y, try c.perpendicularFrames([0.9])[0].y, 1e-9)
        check("nurbs_curve_perpendicular_frames: ") { _ = try c.perpendicularFrames([1.5]) }
        XCTAssertEqual(try c.perpendicularFrames([]).count, 0)
    }

    func testMeshMeasure() throws {
        var points: [SIMD3<Double>] = []
        for k in 0..<8 {
            let x = Double(10 + (k & 1)), y = Double(20 + ((k >> 1) & 1)), z = Double(30 + ((k >> 2) & 1))
            points.append(SIMD3(x, y, z))
        }
        let quads: [(UInt32, UInt32, UInt32, UInt32)] = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
        let triangles = quads.flatMap { q in [(q.0, q.1, q.2), (q.0, q.2, q.3)] }
        let m = try TriangleMesh(points, triangles).measure()
        XCTAssertEqual(m.area, 6, accuracy: 1e-12)
        XCTAssertEqual(m.volume, 1, accuracy: 1e-12)
        near(m.centroid, SIMD3(10.5, 20.5, 30.5), 1e-12)

        let t = try TriangleMesh([SIMD3(0, 0, 0), SIMD3(3, 0, 0), SIMD3(0, 3, 0)], [(0, 1, 2)]).measure()
        XCTAssertEqual(t.area, 4.5, accuracy: 1e-12)
        XCTAssertEqual(t.volume, 0, accuracy: 1e-12)
        near(t.centroid, SIMD3(1, 1, 0), 1e-12)
    }
}
