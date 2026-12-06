// Unit quantities, curve recognition and degree reduction, point projection, mesh sampling and
// hatch lines, as Python's test_units_mass_time_and_quantities,
// test_nurbs_curve_recognize_and_reduce_degree, test_points_projected_onto_solids_and_meshes and
// test_mesh_sample_points_and_profile_hatch_lines check them.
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

/// The unit square in z = 0 as two triangles.
private func square() throws -> TriangleMesh {
    try TriangleMesh([SIMD3(0, 0, 0), SIMD3(1, 0, 0), SIMD3(1, 1, 0), SIMD3(0, 1, 0)], [(0, 1, 2), (0, 2, 3)])
}

final class BlacksmithQuantitiesProjectionTests: XCTestCase {
    func testUnitsMassTimeAndQuantities() throws {
        XCTAssertEqual(try Units.convert(1, "kg", "g"), 1000, accuracy: 1e-9)
        XCTAssertEqual(try Units.convert(1, "h", "s"), 3600, accuracy: 1e-9)
        XCTAssertEqual(try Units.simplify("mm*mm/s"), "mm^2/s")
        XCTAssertEqual(try Units.simplify("(N*m)/(N)"), "m")
        let q = try Units.parse("3 N*m/m")
        XCTAssertEqual(q, Quantity(3, "N"))
        let sum = try Units.parse("1 in + 3 mm")
        XCTAssertEqual(sum.value, 28.4, accuracy: 1e-9)
        XCTAssertEqual(sum.unit, "mm")
        XCTAssertEqual(try Quantity(1, "in").inUnit("mm"), 25.4, accuracy: 1e-12)
        let said = refusal { _ = try Units.parse("w + 1") }
        XCTAssertTrue(said?.contains("parse") ?? false, "said \(said ?? "nothing")")
    }

    func testNurbsCurveRecognizeAndReduceDegree() throws {
        let h = 0.5.squareRoot()
        let arc = try NurbsCurve([SIMD3(2, 0, 0), SIMD3(2, 2, 0), SIMD3(0, 2, 0)], degree: 2, weights: [1, h, 1])
        let r = try arc.recognize(tolerance: 1e-9)
        XCTAssertEqual(r.kind, .arc)
        XCTAssertEqual(r.radius, 2, accuracy: 1e-9)
        XCTAssertEqual(r.normal.z, 1, accuracy: 1e-9)
        XCTAssertEqual(r.angles.1 - r.angles.0, Double.pi / 2, accuracy: 1e-9)
        XCTAssertNotNil(r.plane)
        let line = try NurbsCurve([SIMD3(0, 0, 0), SIMD3(1, 0, 0), SIMD3(2, 0, 0), SIMD3(3, 0, 0)], degree: 3)
        let l = try line.recognize(tolerance: 1e-9)
        XCTAssertEqual(l.kind, .line)
        XCTAssertEqual(l.radius, 3, accuracy: 1e-9)
        let free = try NurbsCurve([SIMD3(0, 0, 0), SIMD3(1, 2, 0), SIMD3(2, -1, 1), SIMD3(3, 0, 0)], degree: 3)
        let f = try free.recognize(tolerance: 1e-6)
        XCTAssertEqual(f.kind, CurveKind.none)
        XCTAssertNil(f.deviation)
        XCTAssertNil(f.plane)
        let third = 1.0 / 3.0
        let cubic = try NurbsCurve([SIMD3(0, 0, 0), SIMD3(2 * third, 4 * third, 0), SIMD3(5 * third, 4 * third, third), SIMD3(3, 0, 1)],
                                   degree: 3)
        let q = try cubic.reduceDegree(2, tolerance: 1e-9)
        XCTAssertEqual(q.degree, 2)
        XCTAssertNotNil(q.fitError)
        XCTAssertLessThan(q.fitError ?? 1, 1e-9)
        let said = refusal { _ = try cubic.reduceDegree(3, tolerance: 1e-9) }
        XCTAssertTrue(said?.contains("nurbs_curve_reduce_degree") ?? false, "said \(said ?? "nothing")")
    }

    func testPointsProjectedOntoSolidsAndMeshes() throws {
        let cube = try Solid.cuboid(2, 2, 2)
        let hits = try projectPointsToSolids([cube], [SIMD3(0, 0, 10), SIMD3(5, 5, 10)], SIMD3(0, 0, -1))
        XCTAssertEqual(hits.map(\.index), [0, 0])
        XCTAssertEqual(hits[0].t, 9, accuracy: 1e-9)
        XCTAssertEqual(hits[0].point.z, 1, accuracy: 1e-9)
        XCTAssertEqual(hits[1].t, 11, accuracy: 1e-9)
        XCTAssertEqual(hits[1].point.z, -1, accuracy: 1e-9)
        let said = refusal { _ = try projectPointsToSolids([cube], [SIMD3(0, 0, 10)], SIMD3(0, 0, 0)) }
        XCTAssertTrue(said?.contains("project_points_to_solids") ?? false, "said \(said ?? "nothing")")
        let onMesh = try projectPointsToMeshes([try square()], [SIMD3(0.25, 0.5, 5)], SIMD3(0, 0, 1))
        XCTAssertEqual(onMesh.count, 1)
        XCTAssertEqual(onMesh[0].target, 0)
        XCTAssertEqual(onMesh[0].t, -5, accuracy: 1e-9)
    }

    func testMeshSamplePointsAndProfileHatchLines() throws {
        let mesh = try square()
        let points = try mesh.samplePoints(50, seed: 7)
        XCTAssertEqual(points.count, 50)
        XCTAssertEqual(points, try mesh.samplePoints(50, seed: 7))
        XCTAssertTrue(points.allSatisfy { p in
            p.point.x >= 0 && p.point.x <= 1 && p.point.y >= 0 && p.point.y <= 1 && (p.triangle == 0 || p.triangle == 1)
        })
        let lines = try Profile.rect(10, 10).hatchLines("ANSI31")
        XCTAssertGreaterThan(lines.count, 3)
        let said = refusal { _ = try Profile.rect(10, 10).hatchLines("NOPE") }
        XCTAssertTrue(said?.contains("profile_hatch_lines") ?? false, "said \(said ?? "nothing")")
    }
}
