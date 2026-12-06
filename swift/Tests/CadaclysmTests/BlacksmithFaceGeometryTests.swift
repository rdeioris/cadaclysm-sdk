// A face's surface as data, exact surface pairs, distance between chosen sub-entities and
// reference planes, axes and points over the release library: Python's
// face_geometry_surface_pairs_entity_distance_and_references test, its figures exactly.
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

private func near(_ got: P, _ want: P, _ tol: Double, _ what: String) {
    XCTAssertLessThanOrEqual(Swift.max(abs(got.x - want.x), abs(got.y - want.y), abs(got.z - want.z)), tol, "\(what): \(got)")
}

/// The face whose outward normal (by `faceFrame`) leans furthest along `direction`.
private func faceToward(_ solid: Solid, _ direction: P) throws -> Int {
    var best = 0, lean = -Double.infinity
    for f in 0..<(try solid.faceCount) {
        let fr = try solid.faceFrame(f)
        let l = fr[9] * direction.x + fr[10] * direction.y + fr[11] * direction.z
        if l > lean { best = f; lean = l }
    }
    return best
}

/// The straight edge whose `axisOfEdge` starts on the line through `position` (NaN: any) and runs
/// along `direction` (either way).
private func lineEdge(_ solid: Solid, _ position: P, _ direction: P) throws -> Int {
    for e in 0..<(try solid.edgeRows.count) {
        guard let ax = try? solid.axisOfEdge(e) else { continue }
        let on = (0..<3).allSatisfy { position[$0].isNaN || abs(ax.position[$0] - position[$0]) < 1e-9 }
        let d = ax.direction
        if on && abs(abs(d.x * direction.x + d.y * direction.y + d.z * direction.z) - 1) < 1e-9 { return e }
    }
    XCTFail("no such edge")
    return -1
}

final class BlacksmithFaceGeometryTests: XCTestCase {
    func testFaceGeometryReferences() throws {
        let nan = Double.nan
        // 1. A face's surface as data.
        let cyl = try Solid.cylinder(2.5, 4)
        let kinds = try (0..<(try cyl.faceCount)).map { try cyl.faceGeometry($0).kind }
        XCTAssertEqual(kinds.sorted(), ["cylinder", "plane", "plane"])
        let wall = try XCTUnwrap(kinds.firstIndex(of: "cylinder"))
        let plane = try XCTUnwrap(kinds.firstIndex(of: "plane"))
        let g = try cyl.faceGeometry(wall)
        XCTAssertEqual(try XCTUnwrap(g.radius), 2.5, accuracy: 1e-12)
        XCTAssertEqual(abs(try XCTUnwrap(g.frame).z.z), 1, accuracy: 1e-12)
        XCTAssertNil(g.halfAngle)
        var ax = try cyl.axisOfFace(wall)
        XCTAssertEqual(ax.position.x, 0, accuracy: 1e-12)
        XCTAssertEqual(ax.position.y, 0, accuracy: 1e-12)
        XCTAssertEqual(abs(ax.direction.z), 1, accuracy: 1e-12)
        XCTAssertNotNil(g.axis)
        XCTAssertNil(try cyl.faceGeometry(plane).axis)
        let badFace = try XCTUnwrap(refusal { _ = try cyl.faceGeometry(99) })
        XCTAssertTrue(badFace.hasPrefix("face_geometry: "), badFace)
        let notAxial = try XCTUnwrap(refusal { _ = try cyl.axisOfFace(plane) })
        XCTAssertTrue(notAxial.hasPrefix("axis_of_face: "), notAxial)

        // 2. Exact surface pairs.
        let xy = try Frame.xy(), c45 = cos(Double.pi / 4)
        var hits = try Surface.plane(xy).intersect(Surface.plane(try Frame.xz()), tolerance: 1e-9)
        XCTAssertEqual(hits.map(\.kind), ["line"])
        XCTAssertEqual(abs(try XCTUnwrap(hits[0].direction).x), 1, accuracy: 1e-12)
        near(try XCTUnwrap(hits[0].point), P(0, 0, 0), 1e-9, "plane-plane point")
        XCTAssertNotNil(hits[0].curve)
        let tilted = try Frame(P(0, 0, 0), P(1, 0, 0), P(0, c45, c45), P(0, -c45, c45))
        hits = try Surface.plane(tilted).intersect(Surface.cylinder(xy, 2), tolerance: 1e-9)
        XCTAssertEqual(hits.map(\.kind), ["ellipse"])
        let r1 = try XCTUnwrap(hits[0].r1), r2 = try XCTUnwrap(hits[0].r2)
        XCTAssertEqual(Swift.max(r1, r2), 2 / c45, accuracy: 1e-9)
        XCTAssertEqual(Swift.min(r1, r2), 2, accuracy: 1e-9)
        let ball = Surface.sphere(xy, 5)
        hits = try Surface.plane(try Frame.xy(P(0, 0, 3))).intersect(ball, tolerance: 1e-9)
        XCTAssertEqual(hits.map(\.kind), ["circle"])
        XCTAssertEqual(try XCTUnwrap(hits[0].radius), 4, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(hits[0].frame).origin.z, 3, accuracy: 1e-9)
        hits = try Surface.plane(try Frame.xy(P(0, 0, 5))).intersect(ball, tolerance: 1e-9)
        XCTAssertEqual(hits.map(\.kind), ["point"])
        near(try XCTUnwrap(hits[0].point), P(0, 0, 5), 1e-6, "tangent point")
        XCTAssertTrue(hits[0].tangent)
        XCTAssertTrue(try Surface.plane(try Frame.xy(P(0, 0, 6))).intersect(ball, tolerance: 1e-9).isEmpty)
        hits = try ball.intersect(Surface.sphere(try Frame.xy(P(0, 0, 6)), 5), tolerance: 1e-9)
        XCTAssertEqual(hits.map(\.kind), ["circle"])
        XCTAssertEqual(try XCTUnwrap(hits[0].radius), 4, accuracy: 1e-9)
        XCTAssertEqual(try Surface.plane(xy).intersect(Surface.plane(xy), tolerance: 1e-9).map(\.kind), ["coincident"])
        let badSphere = try XCTUnwrap(refusal { _ = try Surface.sphere(xy, -1).intersect(ball, tolerance: 1e-9) })
        XCTAssertTrue(badSphere.hasPrefix("surface_intersect: "), badSphere)

        // 3. Distance between chosen faces, edges and vertices.
        let a = try Solid.cuboid(2, 2, 2)
        let b = try a.translate(5, 0, 0)
        let fa = try faceToward(a, P(1, 0, 0)), fb = try faceToward(b, P(-1, 0, 0))
        var d = try a.entityDistance(.face, fa, b, .face, fb, tolerance: 1e-6)
        XCTAssertEqual(d.distance, 3, accuracy: 1e-6)
        XCTAssertEqual(d.pointA.x, 1, accuracy: 1e-9)
        XCTAssertEqual(d.pointB.x, 4, accuracy: 1e-9)
        XCTAssertFalse(d.parametersA[0].isNaN)
        XCTAssertTrue(d.refined)
        XCTAssertEqual(try a.entityDistance(.face, fa, a, .face, try faceToward(a, P(-1, 0, 0)), tolerance: 1e-6).distance, 2, accuracy: 1e-6)
        let side = try lineEdge(a, P(1, nan, nan), P(0, 0, 1))
        d = try a.entityDistance(.edge, side, b, .face, fb, tolerance: 1e-6)
        XCTAssertEqual(d.distance, 3, accuracy: 1e-9)
        XCTAssertFalse(d.parametersA[0].isNaN)
        XCTAssertEqual(try a.entityDistance(.body, 0, b, .body, 0, tolerance: 1e-6).distance, 3, accuracy: 1e-6)
        let badDistance = try XCTUnwrap(refusal { _ = try a.entityDistance(.face, 99, b, .body, 0) })
        XCTAssertTrue(badDistance.hasPrefix("entity_distance: "), badDistance)

        // 4. Reference planes, axes and points off a cube.
        let cube = a, top = try faceToward(a, P(0, 0, 1))
        let e = try lineEdge(cube, P(nan, 1, 1), P(1, 0, 0))
        var f = try cube.frameAtAngle(e, 0, face: top)
        near(f.z, P(0, 0, 1), 1e-12, "frame_at_angle 0")
        f = try cube.frameAtAngle(e, Double.pi / 2, face: top)
        XCTAssertEqual(abs(f.z.y), 1, accuracy: 1e-12)
        XCTAssertEqual(f.origin.y, 1, accuracy: 1e-12)
        var t = try cube.frameTangent(top, P(0.3, 0.2, 5))
        XCTAssertEqual(t.origin.z, 1, accuracy: 1e-12)
        near(t.z, P(0, 0, 1), 1e-12, "frame_tangent top")
        let other = try lineEdge(cube, P(nan, -1, 1), P(1, 0, 0))
        f = try cube.frameThroughEdges(e, other)
        XCTAssertEqual(abs(f.z.z), 1, accuracy: 1e-12)
        XCTAssertEqual(f.origin.z, 1, accuracy: 1e-12)
        XCTAssertEqual(abs(try cube.frameNormalToEdge(e, 0.5).z.x), 1, accuracy: 1e-12)
        ax = try Frame.axisOfPlanes(try Frame.xy(P(0, 0, 1)), try Frame.xz(P(0, 2, 0)))
        XCTAssertEqual(ax.position.y, 2, accuracy: 1e-12)
        XCTAssertEqual(ax.position.z, 1, accuracy: 1e-12)
        XCTAssertEqual(abs(ax.direction.x), 1, accuracy: 1e-12)
        let parallel = try XCTUnwrap(refusal { _ = try Frame.axisOfPlanes(xy, try Frame.xy(P(0, 0, 1))) })
        XCTAssertTrue(parallel.hasPrefix("axis_of_planes: "), parallel)
        XCTAssertEqual(try cube.axisNormal(top, P(0.1, 0.1, 9)).direction.z, 1, accuracy: 1e-12)
        let p = try Frame.pointThreePlanes(try Frame.xy(P(0, 0, 1)), try Frame.yz(P(2, 0, 0)), try Frame.xz(P(0, 3, 0)))
        near(p, P(2, 3, 1), 1e-12, "point_three_planes")
        near(try cube.pointEdgePlane(e, try Frame.yz(P(0.25, 0, 0))), P(0.25, 1, 1), 1e-12, "point_edge_plane")
        let across = try lineEdge(cube, P(1, nan, 1), P(0, 1, 0))
        near(try cube.pointEdgeEdge(e, across, tolerance: 1e-9), P(1, 1, 1), 1e-12, "point_edge_edge")
        let skew = try XCTUnwrap(refusal { _ = try cube.pointEdgeEdge(e, other, tolerance: 1e-9) })
        XCTAssertTrue(skew.contains("parallel"), skew)
        let tube = try Solid.cylinder(2, 3)
        let circle = try XCTUnwrap(try tube.edgeRows.first { $0.kind == "circle" }).index
        let centre = try tube.pointCentre(circle)
        XCTAssertEqual(centre.x, 0, accuracy: 1e-12)
        XCTAssertEqual(centre.y, 0, accuracy: 1e-12)
        XCTAssertEqual(abs(try tube.axisOfEdge(circle).direction.z), 1, accuracy: 1e-12)
        let tw = try XCTUnwrap(try (0..<(try tube.faceCount)).map { try tube.faceGeometry($0).kind }.firstIndex(of: "cylinder"))
        t = try tube.frameTangent(tw, P(5, 0, 1))
        XCTAssertEqual(t.origin.x, 2, accuracy: 1e-9)
        near(t.z, P(1, 0, 0), 1e-9, "frame_tangent wall")
    }
}
