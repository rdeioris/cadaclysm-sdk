// The mesh toolbox (primitives, booleans, editing, evaluation, unwrap) over the release library:
// the Python reference's figures exactly.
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

private func cross(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> SIMD3<Double> {
    SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}

private func dot(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { (a * b).sum() }

private func corners(_ m: TriangleMesh) throws -> [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] {
    let p = try m.positions
    return try m.indices.map { (p[Int($0.0)], p[Int($0.1)], p[Int($0.2)]) }
}

/// Sum over the triangles of `a . (b x c) / 6`.
private func volume(_ m: TriangleMesh?) throws -> Double {
    try corners(try XCTUnwrap(m)).reduce(0) { $0 + dot($1.0, cross($1.1, $1.2)) / 6 }
}

/// Sum over the triangles of `|(b - a) x (c - a)| / 2`.
private func area(_ m: TriangleMesh) throws -> Double {
    try corners(m).reduce(0) { s, t in
        let n = cross(t.1 - t.0, t.2 - t.0)
        return s + dot(n, n).squareRoot() / 2
    }
}

final class BlacksmithMeshToolboxTests: XCTestCase {
    func testMeshToolbox() throws {
        let a = try TriangleMesh.box(SIMD3(0, 0, 0), SIMD3(1, 1, 1))
        let b = try TriangleMesh.box(SIMD3(0.5, 0.5, 0.5), SIMD3(1.5, 1.5, 1.5))
        XCTAssertEqual(try volume(a.union(b)), 1.875, accuracy: 1e-9)
        XCTAssertEqual(try volume(a.difference(b)), 0.875, accuracy: 1e-9)
        XCTAssertEqual(try volume(a.intersection(b)), 0.125, accuracy: 1e-9)
        let parts = try a.split(b)
        XCTAssertEqual(try volume(parts.outside), 0.875, accuracy: 1e-9)
        XCTAssertEqual(try volume(parts.inside), 0.125, accuracy: 1e-9)

        let far = try TriangleMesh.box(SIMD3(5, 5, 5), SIMD3(6, 6, 6))
        let apart = try a.split(far)
        XCTAssertEqual(try volume(apart.outside), 1.0, accuracy: 1e-9)
        XCTAssertNil(apart.inside)
        let empty = try XCTUnwrap(refusal { _ = try a.intersection(far) })
        XCTAssertTrue(empty.hasPrefix("triangle_mesh_boolean: the result is empty"), empty)

        XCTAssertEqual(try a.contains(SIMD3(0.5, 0.5, 0.5)), "inside")
        XCTAssertEqual(try a.contains(SIMD3(1.5, 0.5, 0.5)), "outside")

        XCTAssertEqual(try TriangleMesh.icoSphere(SIMD3(0, 0, 0), radius: 1, subdivisions: 2).triangleCount, 320)
        XCTAssertEqual(try TriangleMesh.quadSphere(SIMD3(0, 0, 0), radius: 1, subdivisions: 3).triangleCount, 108)
        let cyl = try TriangleMesh.cylinder(SIMD3(0, 0, 0), SIMD3(0, 0, 2), radius: 1, segments: 8)
        XCTAssertEqual(try volume(cyl), 8 * 0.5.squareRoot(), accuracy: 1e-9)

        let region = try TriangleMesh.fromPolylines(
            [SIMD3(0, 0, 0), SIMD3(1, 0, 0), SIMD3(1, 1, 0), SIMD3(0, 1, 0)],
            holes: [[SIMD3(0.25, 0.25, 0), SIMD3(0.25, 0.75, 0), SIMD3(0.75, 0.75, 0), SIMD3(0.75, 0.25, 0)]])
        XCTAssertEqual(try region.vertexCount, 8)
        XCTAssertEqual(try region.triangleCount, 8)
        XCTAssertEqual(try area(region), 0.75, accuracy: 1e-12)

        let line = try NurbsCurve([SIMD3(0, 0, 0), SIMD3(0, 0, 4)], degree: 1)
        XCTAssertEqual(try volume(TriangleMesh.pipe(line, radius: 1, segments: 8)), 16 * 0.5.squareRoot(), accuracy: 1e-9)

        let cube = try TriangleMesh.box(SIMD3(0, 0, 0), SIMD3(2, 2, 2))
        let fine = try cube.subdivided(1, smooth: false)
        XCTAssertEqual(try fine.triangleCount, 48)
        XCTAssertEqual(try volume(fine), 8, accuracy: 1e-9)
        XCTAssertEqual(try cube.unwelded().vertexCount, 36)
        XCTAssertEqual(try cube.collapsedShortEdges(0.1).collapsed, 0)
        XCTAssertEqual(try cube.nakedEdgesHealed(0.1).healed, 0)
        let first = try cube.positions[Int(try cube.indices[0].0)]
        XCTAssertEqual(try cube.pointAt(0, SIMD3(1, 0, 0)), first)
        let n = try cube.normalAt(0, SIMD3(1, 1, 1))
        XCTAssertEqual(dot(n, n).squareRoot(), 1, accuracy: 1e-12)
        let u = try cube.unwrapped()
        XCTAssertEqual(u.chartCount, 6)
        XCTAssertEqual(u.charts.count, 12)
        XCTAssertTrue(u.charts.allSatisfy { $0 < 6 }, "\(u.charts)")
        XCTAssertEqual(u.uvs.count, 12)
        for (p, q, r) in u.uvs {
            for c in [p.x, p.y, q.x, q.y, r.x, r.y] { XCTAssertTrue((0...1).contains(c), "\(c)") }
        }

        let offset = try XCTUnwrap(refusal { _ = try cube.offset(0) })
        XCTAssertTrue(offset.hasPrefix("triangle_mesh_offset: "), offset)
    }
}
