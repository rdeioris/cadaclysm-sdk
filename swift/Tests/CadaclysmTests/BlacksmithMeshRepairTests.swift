// Mesh repair over the release library: the unit cube missing its top checked (one hole of four
// edges, oriented), its hole filled (closed, volume 1), repaired (nothing to do), shelled inward by
// 0.1 (two pieces, volume 1 - 0.8^3) with no self-intersection, smoothed; two crossing triangles'
// one crossing in closed form; the vertex and index arrays read back; and the refusals' words.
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

private let cube: [SIMD3<Double>] = [[0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0], [0, 0, 1], [1, 0, 1], [1, 1, 1], [0, 1, 1]]
private let openCube: [(UInt32, UInt32, UInt32)] = [(0, 2, 1), (0, 3, 2), (0, 1, 5), (0, 5, 4), (3, 7, 6), (3, 6, 2),
                                                    (0, 4, 7), (0, 7, 3), (1, 2, 6), (1, 6, 5)]

/// The signed volume the triangles enclose (the divergence theorem), read back through `positions`
/// and `indices`.
private func volume(_ mesh: TriangleMesh) throws -> Double {
    let p = try mesh.positions
    var v = 0.0
    for (i, j, k) in try mesh.indices {
        let a = p[Int(i)], b = p[Int(j)], c = p[Int(k)]
        let ab = a.x * (b.y * c.z - b.z * c.y)
        let bc = a.y * (b.x * c.z - b.z * c.x)
        let ca = a.z * (b.x * c.y - b.y * c.x)
        v += ab - bc + ca
    }
    return v / 6
}

private func near3(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Bool {
    abs(a.x - b.x) <= 1e-9 && abs(a.y - b.y) <= 1e-9 && abs(a.z - b.z) <= 1e-9
}

final class BlacksmithMeshRepairTests: XCTestCase {
    func testTheOpenCubeChecksOneHoleAndReadsItsArraysBack() throws {
        let mesh = try TriangleMesh(cube, openCube)
        let c = try mesh.check()
        XCTAssertEqual(c.vertices, 8)
        XCTAssertEqual(c.triangles, 10)
        XCTAssertEqual(c.unusedVertices + c.degenerateTriangles + c.duplicateTriangles, 0, "\(c)")
        XCTAssertEqual(c.boundaryEdges, 4)
        XCTAssertEqual(c.boundaryLoops, 1)
        XCTAssertEqual(c.nonManifoldEdges + c.disorientedEdges, 0, "\(c)")
        XCTAssertEqual(c.components, 1)
        XCTAssertFalse(c.closed)
        XCTAssertTrue(c.oriented)
        XCTAssertEqual(try mesh.positions, cube)
        let back = try mesh.indices
        XCTAssertEqual(back.count, openCube.count)
        for (x, y) in zip(back, openCube) {
            XCTAssertTrue(x.0 == y.0 && x.1 == y.1 && x.2 == y.2, "\(x) read back, wanted \(y)")
        }
    }

    func testTheHoleFilledClosesTheCubeAndRepairingItChangesNothing() throws {
        let mesh = try TriangleMesh(cube, openCube)
        let (filled, n) = try mesh.holesFilled()
        XCTAssertEqual(n, 1)
        let c = try filled.check()
        XCTAssertTrue(c.closed && c.oriented && c.boundaryEdges == 0, "\(c)")
        XCTAssertEqual(try volume(filled), 1, accuracy: 1e-9)
        let (repaired, report) = try filled.repaired()
        XCTAssertEqual(report, MeshRepairReport(weldedVertices: 0, unusedVertices: 0, degenerateTriangles: 0,
                                                duplicateTriangles: 0, flippedTriangles: 0))
        XCTAssertEqual(try filled.triangleCount, 12)
        XCTAssertEqual(try repaired.triangleCount, 12)
        XCTAssertEqual(try mesh.triangleCount, 10, "the input is unchanged")
    }

    func testTheClosedCubeShelledInwardAndSmoothed() throws {
        let closed = try TriangleMesh(cube, openCube).holesFilled(maxEdges: 0).mesh
        let shell = try closed.shelled(thickness: 0.1, direction: .inside)
        let c = try shell.check()
        XCTAssertTrue(c.closed, "\(c)")
        XCTAssertEqual(c.components, 2)
        XCTAssertEqual(try volume(shell), 1 - 0.8 * 0.8 * 0.8, accuracy: 1e-9)
        XCTAssertEqual(try shell.selfIntersections(), [])
        let smooth = try closed.smoothed(iterations: 2, factor: 0.5, method: .taubin, keepBoundary: false)
        XCTAssertEqual(try smooth.vertexCount, try closed.vertexCount)
    }

    func testTwoCrossingTrianglesCrossOnce() throws {
        let mesh = try TriangleMesh([[0, 0, 0], [2, 0, 0], [0, 2, 0], [0.5, 0.5, -1], [0.5, 0.5, 1], [1.5, 1.5, 0]],
                                    [(0, 1, 2), (3, 4, 5)])
        let x = try mesh.selfIntersections()
        XCTAssertEqual(x.count, 1)
        let first = try XCTUnwrap(x.first)
        XCTAssertEqual(first.a, 0)
        XCTAssertEqual(first.b, 1)
        XCTAssertFalse(first.overlap)
        let lo: SIMD3<Double> = [0.5, 0.5, 0], hi: SIMD3<Double> = [1, 1, 0]
        XCTAssertTrue((near3(first.p, lo) && near3(first.q, hi)) || (near3(first.p, hi) && near3(first.q, lo)), "\(first)")
    }

    func testTheRefusals() throws {
        let mesh = try TriangleMesh(cube, openCube)
        XCTAssertEqual(refusal { _ = try mesh.shelled(thickness: 0, direction: .inside) },
                       "triangle_mesh_shell: thickness is not positive and finite")
        XCTAssertEqual(refusal { _ = try mesh.repaired(weldTolerance: -1) },
                       "triangle_mesh_repair: weld_tolerance is negative or infinite")
        XCTAssertEqual(refusal { _ = try mesh.smoothed(iterations: 1, factor: 2) },
                       "triangle_mesh_smooth: factor is outside (0, 1]")
        mesh.close()
        XCTAssertEqual(refusal { _ = try mesh.check() }, "triangle_mesh: closed")
        XCTAssertEqual(refusal { _ = try mesh.positions }, "triangle_mesh: closed")
    }
}
