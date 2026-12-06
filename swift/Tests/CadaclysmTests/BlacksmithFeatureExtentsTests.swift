// Feature extents -- extrude, revolve and sweep features ending up to next, on a face, at a vertex
// and on a plane, thin walls, a refusal -- over the release library: the Python reference's
// figures exactly (test_feature_extents).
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

private func volume(_ s: Solid) throws -> Double {
    let m: Mass = try s.mass()
    return m.volume
}

final class BlacksmithFeatureExtentsTests: XCTestCase {
    func testFeatureExtents() throws {
        let xy = try Frame.xy()
        // A plate z in [0, 10]: a 10 x 10 pocket cut down from its top up to next goes through it.
        let rect = try Profile.rect(10, 10)
        let plate = try Solid.cuboid(40, 40, 10).translate(0, 0, 5)
        let down = try Frame(SIMD3(0, 0, 10), SIMD3(1, 0, 0), SIMD3(0, -1, 0), SIMD3(0, 0, -1))
        let cut = try Solid.extrudeFeature(rect, down, FeatureSpec(.toNext(), operation: .cut), target: plate, tolerance: 1e-3)
        XCTAssertEqual(try volume(cut), 15000, accuracy: 1e-9 * 15000)
        // Thin mid-plane walls, 1 in and 2 out, 3 each side of the sketch.
        var thinSpec = FeatureSpec.symmetric(6)
        thinSpec.thinInside = 1
        thinSpec.thinOutside = 2
        let thin = try Solid.extrudeFeature(rect, xy, thinSpec)
        XCTAssertEqual(try volume(thin), 792, accuracy: 1e-9 * 792)
        // Up to the underside of a lid z in [12, 20], 2 short of it.
        let lid = try Solid.cuboid(60, 60, 8).translate(0, 0, 16)
        var under = -1, low = Double.infinity
        for f in 0..<(try lid.faceCount) {
            let z = try lid.faceInnerPoint(f).point.z
            if z < low { under = f; low = z }
        }
        let boss = try Solid.extrudeFeature(rect, xy, FeatureSpec(.toFace(under, offset: -2)), bound: lid, tolerance: 1e-3)
        XCTAssertEqual(try volume(boss), 1000, accuracy: 1e-9 * 1000)
        // A quarter revolution to a vertex: +x turns toward -z about +y.
        let square = try Profile.rect(2, 2)
        let quarter = try Solid.revolveFeature(square, xy, SIMD2(-6, 0), SIMD2(-6, 1), FeatureSpec(.toPoint(SIMD3(-6, 5, -3))))
        XCTAssertEqual(try volume(quarter), 12 * Double.pi, accuracy: 1e-6 * 12 * Double.pi)
        // A sweep up a line to the plane z = 7.
        let path = try SweepPath.at(SIMD3(0, 0, 0)).lineTo(SIMD3(0, 0, 20))
        let swept = try Solid.sweepFeature(square, xy, path, FeatureSpec(.toPlane(SIMD3(0, 0, 7), SIMD3(0, 0, 1))))
        XCTAssertEqual(try volume(swept), 28, accuracy: 1e-9 * 28)
        let noTarget = try XCTUnwrap(refusal {
            _ = try Solid.extrudeFeature(rect, xy, FeatureSpec(.distance(1), operation: .join))
        })
        XCTAssertTrue(noTarget.hasPrefix("extrude_feature: a join, cut or intersect needs a target body"), noTarget)
    }
}
