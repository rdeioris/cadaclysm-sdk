// Dome, fill pattern, hole series, half-space, point cloud and edge deviations over the release
// library: Python's test_dome_fill_series_half_space_cloud_and_edge_rows, its figures exactly.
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

/// The face whose inner point stands highest: a cylinder's or a box's top.
private func topFace(_ s: Solid) throws -> Int {
    var best = -1, z = -Double.infinity
    for f in 0..<(try s.faceCount) {
        let p = try s.faceInnerPoint(f).point
        if p.z > z { best = f; z = p.z }
    }
    return best
}

private func volume(_ s: Solid) throws -> Double { (try s.mass() as Mass).volume }

private func nearRel(_ got: Double, _ want: Double, _ rel: Double, _ what: String) {
    XCTAssertEqual(got, want, accuracy: rel * abs(want), what)
}

final class BlacksmithDomeFillTests: XCTestCase {
    func testDomeFillSeriesHalfSpaceCloudAndEdgeRows() throws {
        let puck = try Solid.cylinder(10, 5)
        let top = try topFace(puck)
        let rho = (100.0 + 16) / 8
        let cap = Double.pi * 16 * (3 * rho - 4) / 3
        nearRel(try volume(puck.dome(top, 4, tolerance: 1e-3)), Double.pi * 500 + cap, 1e-6, "dome spherical")
        nearRel(try volume(puck.dome(top, 3, shape: .elliptical, inward: true, tolerance: 1e-3)),
                Double.pi * 500 - 2.0 / 3 * Double.pi * 300, 1e-6, "dome elliptical inward")

        let plate = try Solid.cuboid(40, 20, 5)
        let peg = try Solid.cylinder(2, 10).translate(-15, -5, -5)
        let (filled, r) = try plate.fillPattern(try topFace(plate), peg, .cut, 10, margin: 1, origin: P(-15, -5, 2.5), tolerance: 1e-3)
        XCTAssertEqual([r.instances, r.skipped, r.missed], [8, 0, 0], "\(r)")
        XCTAssertGreaterThanOrEqual(r.booleans, 1)
        nearRel(try volume(filled), 4000 - 8 * Double.pi * 4 * 5, 1e-6, "fill_pattern")

        func slab(_ z: Double) throws -> Solid { try Solid.cuboid(20, 20, 5).translate(0, 0, z) }
        let aside = try Solid.cuboid(4, 4, 4).translate(40, 0, 0)
        let res = try holeSeries([try slab(2.5), aside, try slab(12.5), try slab(7.5)], P(0, 0, 15), P(0, 0, -1), 6, 6, 4,
                                 endDepth: 3, tipAngle: Double.pi, tolerance: 1e-3)
        XCTAssertEqual(res.roles, [.end, .missed, .start, .middle])
        XCTAssertTrue(res.entries[1].isNaN)
        XCTAssertEqual(res.entries[0], 10, accuracy: 1e-9)
        nearRel(try volume(res.bodies[0]), 2000 - Double.pi * 4 * 3, 1e-6, "hole_series end")
        nearRel(try volume(res.bodies[3]), 2000 - Double.pi * 9 * 5, 1e-6, "hole_series middle")
        let lone = try XCTUnwrap(refusal { _ = try holeSeries([try slab(2.5), aside], P(0, 0, 15), P(0, 0, -1), 6, 6, 4) })
        XCTAssertTrue(lone.hasPrefix("hole_series: ") && lone.contains("enters 1 of the 2 bodies"), lone)

        let reach = try Solid.cuboid(10, 10, 10)
        let small = try Solid.cuboid(2, 2, 2)
        let above = try small.halfSpace(try topFace(small), P(0, 0, 5), reach, tolerance: 1e-3)
        nearRel(try volume(reach.cut(above, tolerance: 1e-3)), 600, 1e-9, "half_space")
        let side = try XCTUnwrap(refusal { _ = try small.halfSpace(try topFace(small), P(7, 7, 1), reach) })
        XCTAssertTrue(side.hasPrefix("half_space: ") && side.contains("names no side"), side)

        let cloud = try small.pointCloud(count: 600, seed: 7, tolerance: 1e-5)
        XCTAssertEqual(cloud.count, 600)
        XCTAssertEqual(cloud, try small.pointCloud(count: 600, seed: 7, tolerance: 1e-5))
        let faces = try small.faceCount
        for c in cloud {
            let m = Swift.max(abs(c.point.x), abs(c.point.y), abs(c.point.z))
            XCTAssertEqual(m, 1, accuracy: 1e-12)
            XCTAssertEqual((c.point * c.normal).sum(), 1, accuracy: 1e-12)
            XCTAssertTrue(c.face >= 0 && c.face < faces)
        }
        XCTAssertEqual(try small.pointCloud(density: 10, seed: 1, tolerance: 1e-5).count, 240)
        let both = try XCTUnwrap(refusal { _ = try small.pointCloud(count: 10, density: 1) })
        XCTAssertTrue(both.hasPrefix("point_cloud: give a count or a density"), both)

        let rows = try small.edgeDeviations()
        XCTAssertEqual(rows.count, 24)
        XCTAssertTrue(rows.allSatisfy { $0.deviation < 1e-9 })
    }
}
