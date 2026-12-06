// Wrap geometry and triangle mesh clash over the release library: Python's wrap / Solid.wrapped /
// mesh_clash tests, every figure a closed form (box volumes, the gap between two boxes).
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

private extension Solid {
    var vol: Double { get throws { let m: Mass = try mass(); return m.volume } }
}

/// The closed box `lo..hi` as a triangle mesh.
private func box(_ lo: P, _ hi: P) throws -> TriangleMesh {
    let points: [P] = (0..<8).map { i in
        P(i & 1 != 0 ? hi.x : lo.x, i & 2 != 0 ? hi.y : lo.y, i & 4 != 0 ? hi.z : lo.z)
    }
    let triangles: [(UInt32, UInt32, UInt32)] = [(0, 2, 1), (1, 2, 3), (4, 5, 6), (5, 7, 6), (0, 1, 4), (1, 5, 4),
                                                 (2, 6, 3), (3, 6, 7), (0, 4, 2), (2, 4, 6), (1, 3, 5), (3, 7, 5)]
    return try TriangleMesh(points, triangles)
}

final class BlacksmithWrapMeshClashTests: XCTestCase {
    func testWrapMeshClash() throws {
        let a = try Solid.cuboid(1, 1, 1)
        let b = try a.translate(3, 0, 0)
        XCTAssertEqual(try wrap([a, b]).vol, 4, accuracy: 1e-9)
        XCTAssertEqual(try wrap([a, b], offset: 0.5).vol, 20, accuracy: 1e-9)
        XCTAssertEqual(try a.wrapped(offset: 0.5).vol, 8, accuracy: 1e-9)

        let barX = try Solid.cuboid(3, 1, 1).translate(1.5, 0.5, 0.5)
        let barY = try Solid.cuboid(1, 2, 1).translate(0.5, 2, 0.5)
        XCTAssertEqual(try wrap([barX, barY]).vol, 7, accuracy: 1e-9)
        XCTAssertEqual(try wrap([barX, barY], planes: [(origin: P(0, 1, 0), normal: P(0, 1, 0))]).vol, 5, accuracy: 1e-9)

        XCTAssertTrue(refusal { _ = try wrap([]) }?.hasPrefix("wrap: no bodies") ?? false)
        XCTAssertTrue(refusal { _ = try wrap([a], offset: -1) }?.hasPrefix("wrap: offset -1") ?? false)

        let m0 = try box(P(0, 0, 0), P(1, 1, 1))
        let m1 = try box(P(0.5, 0.5, 0.5), P(1.5, 1.5, 1.5))
        var rows = try meshClash([m0, m1])
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0].a, 0)
        XCTAssertEqual(rows[0].b, 1)
        XCTAssertEqual(rows[0].kind, "penetrating")
        XCTAssertEqual(rows[0].depth, 0.5, accuracy: 1e-12)
        XCTAssertGreaterThan(rows[0].crossings, 0)

        let near = try box(P(1.2, 0, 0), P(2.2, 1, 1))
        rows = try meshClash([m0], [near], clearance: 0.5)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0].a, 0)
        XCTAssertEqual(rows[0].b, 0)
        XCTAssertEqual(rows[0].kind, "too_close")
        XCTAssertEqual(rows[0].distance, 0.2, accuracy: 1e-12)
        XCTAssertEqual(rows[0].onA.x, 1, accuracy: 1e-12)
        XCTAssertEqual(rows[0].onB.x, 1.2, accuracy: 1e-12)
        XCTAssertNotNil(rows[0].triangleA)
        XCTAssertTrue(try meshClash([m0], [near], clearance: 0.1).isEmpty)
        XCTAssertTrue(try meshClash([m0, m1], allowed: [0, 1]).isEmpty)

        rows = try meshClash([box(P(0, 0, 0), P(4, 4, 4)), box(P(1, 1, 1), P(2, 2, 2))])
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0].kind, "penetrating")
        XCTAssertEqual(rows[0].crossings, 0)
        XCTAssertEqual(rows[0].depth, 2, accuracy: 1e-12)

        XCTAssertTrue(refusal { _ = try meshClash([]) }?.hasPrefix("triangle_mesh_clash: an empty set") ?? false)
        XCTAssertTrue(refusal { _ = try meshClash([m0, m1], clearance: -1) }?.hasPrefix("triangle_mesh_clash: clearance -1") ?? false)
    }
}
