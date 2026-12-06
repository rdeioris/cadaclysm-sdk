// Curve-curve hits and deviation, curve/ray against a solid's faces, ray shoot, point inside,
// surface-surface intersection and the triangle mesh line/polyline/plane/contains queries over the
// release library: Python's intersection_queries test, its figures exactly.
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

private typealias P = SIMD3<Double>

private func line(_ a: P, _ b: P) throws -> NurbsCurve { try NurbsCurve([a, b], degree: 1) }

private func near(_ got: P, _ want: P, _ tol: Double, _ what: String) {
    XCTAssertLessThanOrEqual(Swift.max(abs(got.x - want.x), abs(got.y - want.y), abs(got.z - want.z)), tol, "\(what): \(got)")
}

private func polylineLength(_ pts: [P]) -> Double {
    zip(pts, pts.dropFirst()).reduce(0) { s, ab in
        let d = ab.1 - ab.0
        return s + (d * d).sum().squareRoot()
    }
}

final class BlacksmithIntersectionQueriesTests: XCTestCase {
    func testIntersectionQueries() throws {
        let tol = 1e-6

        // 1. Curves.
        let a = try line(P(0, 0, 0), P(4, 0, 0))
        let over = try a.curveHits(try line(P(1, 0, 0), P(3, 0, 0)), tolerance: tol)
        XCTAssertEqual(over.count, 1)
        XCTAssertTrue(over[0].overlap)
        XCTAssertEqual(over[0].a0, 0.25, accuracy: 1e-8)
        XCTAssertEqual(over[0].a1, 0.75, accuracy: 1e-8)
        XCTAssertEqual(over[0].b0, 0, accuracy: 1e-8)
        XCTAssertEqual(over[0].b1, 1, accuracy: 1e-8)
        let cross = try a.curveHits(try line(P(1, -1, 0), P(1, 1, 0)), tolerance: tol)
        XCTAssertEqual(cross.count, 1)
        XCTAssertFalse(cross[0].overlap)
        XCTAssertEqual(cross[0].a0, 0.25, accuracy: 1e-9)
        XCTAssertEqual(cross[0].b0, 0.5, accuracy: 1e-9)
        near(cross[0].pointA0, P(1, 0, 0), 1e-9, "point_a0")
        XCTAssertTrue(try a.curveHits(try line(P(1, -1, 1), P(1, 1, 1)), tolerance: tol).isEmpty)
        let badTol = try XCTUnwrap(refusal { _ = try a.curveHits(try line(P(1, -1, 0), P(1, 1, 0)), tolerance: -1) })
        XCTAssertTrue(badTol.hasPrefix("nurbs_curve_curve_hits: "), badTol)
        let dev = try line(P(0, 0, 0), P(1, 0, 0)).deviation(try line(P(0, 1, 0), P(1, 2, 0)), tolerance: 1e-9)
        XCTAssertEqual(dev.maxDistance, 2, accuracy: 1e-9)
        XCTAssertEqual(dev.maxTA, 1, accuracy: 1e-6)
        XCTAssertEqual(dev.maxTB, 1, accuracy: 1e-6)
        XCTAssertEqual(dev.minDistance, 1, accuracy: 1e-9)
        XCTAssertEqual(dev.minTA, 0, accuracy: 1e-6)
        XCTAssertEqual(dev.minTB, 0, accuracy: 1e-6)

        // 2. Solid.
        let cube = try Solid.cuboid(2, 2, 2)
        let through = try line(P(-3, 0.3, 0.2), P(3, 0.3, 0.2))
        let hits = try cube.curveHits(through, tolerance: tol)
        XCTAssertEqual(hits.count, 2)
        XCTAssertTrue(hits.allSatisfy { $0.kind == .cross })
        XCTAssertEqual(hits[0].t0, 1.0 / 3, accuracy: 1e-9)
        XCTAssertEqual(hits[1].t0, 2.0 / 3, accuracy: 1e-9)
        near(hits[0].normal, P(-1, 0, 0), 1e-9, "first normal")
        XCTAssertEqual(try cube.curveHits(through, tolerance: tol, face: hits[0].face).count, 1)
        let face99 = try XCTUnwrap(refusal { _ = try cube.curveHits(through, tolerance: tol, face: 99) })
        XCTAssertTrue(face99.hasPrefix("solid_curve_hits: "), face99)
        let down = try cube.rayHits(P(0.3, 0.2, 5), P(0, 0, -1), tolerance: tol)
        XCTAssertEqual(down.map(\.t0).count, 2)
        XCTAssertEqual(down[0].t0, 4, accuracy: 1e-9)
        XCTAssertEqual(down[1].t0, 6, accuracy: 1e-9)
        XCTAssertTrue(try cube.rayHits(P(0.3, 0.2, 5), P(0, 0, 1), tolerance: tol).isEmpty)
        let bounces = try rayShoot([cube, try cube.translate(-10, 0, 0)], P(-5, 0, 0), P(1, 0, 0), maxReflections: 3, tolerance: tol)
        XCTAssertEqual(bounces.count, 3)
        for (b, x) in zip(bounces, [-1.0, -9, -1]) { XCTAssertEqual(b.point.x, x, accuracy: 1e-8) }
        XCTAssertEqual(bounces.map(\.body), [0, 1, 0])
        let still = try XCTUnwrap(refusal { _ = try rayShoot([cube], P(-5, 0, 0), P(0, 0, 0), maxReflections: 3) })
        XCTAssertTrue(still.hasPrefix("ray_shoot: "), still)
        XCTAssertEqual(try cube.contains(try cube.pointInside()), "inside")

        // 3. Surfaces.
        let flat = try NurbsSurface([P(-1, -1, 0), P(1, -1, 0), P(-1, 1, 0), P(1, 1, 0)], counts: (2, 2), degreeU: 1, degreeV: 1)
        let wall = try NurbsSurface([P(0, -1, -1), P(0, 1, -1), P(0, -1, 1), P(0, 1, 1)], counts: (2, 2), degreeU: 1, degreeV: 1)
        let meet = try flat.intersect(wall, tolerance: tol)
        XCTAssertFalse(meet.chains.isEmpty)
        XCTAssertTrue(meet.overlaps.isEmpty)
        XCTAssertEqual(meet.chains.reduce(0) { $0 + polylineLength($1.points) }, 2, accuracy: 1e-6)

        // 4. Mesh.
        let mesh = try TriangleMesh(
            [P(0, 0, 0), P(1, 0, 0), P(1, 1, 0), P(0, 1, 0), P(0, 0, 1), P(1, 0, 1), P(1, 1, 1), P(0, 1, 1)],
            [(0, 2, 1), (0, 3, 2), (4, 5, 6), (4, 6, 7), (0, 1, 5), (0, 5, 4), (1, 2, 6), (1, 6, 5), (2, 3, 7), (2, 7, 6), (3, 0, 4),
             (3, 4, 7)])
        let lh = try mesh.lineHits(P(0.25, 0.6, 5), P(0, 0, -1))
        XCTAssertEqual(lh.count, 2)
        XCTAssertEqual(lh[0].t, 4, accuracy: 1e-12)
        XCTAssertEqual(lh[1].t, 5, accuracy: 1e-12)
        let ph = try mesh.polylineHits([P(0.25, 0.6, 2), P(0.25, 0.6, 0.5), P(2, 0.6, 0.5)])
        XCTAssertEqual(ph.count, 2)
        XCTAssertEqual(ph[0].t, 1 / 1.5, accuracy: 1e-12)
        XCTAssertEqual(ph[1].t, 1 + 0.75 / 1.75, accuracy: 1e-12)
        let sections = try mesh.planeSection(P(0, 0, 0.5), P(0, 0, 1))
        XCTAssertEqual(sections.count, 1)
        XCTAssertTrue(sections[0].closed)
        XCTAssertEqual(polylineLength(sections[0].points), 4, accuracy: 1e-9)
        XCTAssertTrue(try mesh.planeSection(P(0, 0, 2), P(0, 0, 1)).isEmpty)
        let zero = try XCTUnwrap(refusal { _ = try mesh.planeSection(P(0, 0, 0.5), P(0, 0, 0)) })
        XCTAssertTrue(zero.hasPrefix("triangle_mesh_plane_section: "), zero)
        XCTAssertEqual(try mesh.contains(P(0.5, 0.4, 0.3)), "inside")
        XCTAssertEqual(try mesh.contains(P(1.5, 0.4, 0.3)), "outside")
        XCTAssertEqual(try mesh.contains(P(1, 0.4, 0.3), tolerance: 1e-9), "on")
    }
}
