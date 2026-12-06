// Planar constructions over the release library -- the 2D spline through and fitted to points,
// the medial axis, the draft sheet and the evolved solid: Python's test_profile_through_and_fit,
// test_profile_medial_axis and test_draft_sheet_and_evolved, their figures exactly.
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

private typealias Q = SIMD2<Double>

private func nearRel(_ got: Double, _ want: Double, _ rel: Double, _ what: String) {
    XCTAssertEqual(got, want, accuracy: rel * abs(want), what)
}

private func mass(_ s: Solid) throws -> Mass { try s.mass() as Mass }

final class BlacksmithPlanarConstructionsTests: XCTestCase {
    func testProfileThroughAndFit() throws {
        let p = try Profile.through([Q(0, 0), Q(1, 2), Q(3, 3), Q(5, 1), Q(6, 4)], degree: 3, startTangent: Q(1, 0), endTangent: Q(0, 1))
        let start = try p.pointAtLength(0).point
        XCTAssertEqual(start.x, 0, accuracy: 1e-12)
        XCTAssertEqual(start.y, 0, accuracy: 1e-12)
        let ring = try Profile.through([Q(0, 0), Q(4, 0), Q(4, 3), Q(0, 3)], degree: 3, closed: true)
        XCTAssertGreaterThan(try ring.areaProperties().area, 10)
        let tangent = try XCTUnwrap(refusal { _ = try Profile.through([Q(0, 0), Q(4, 0), Q(4, 3)], degree: 3, closed: true, startTangent: Q(1, 0)) })
        XCTAssertTrue(tangent.hasPrefix("profile_through: "), tangent)

        let wave = (0...60).map { i in Q(Double(i) * 0.1, sin(Double(i) * 0.1) + 0.002 * sin(Double(i) * 1.7)) }
        let (_, error) = try Profile.fit(wave, degree: 3, tolerance: 0.01)
        XCTAssertTrue(error > 0 && error <= 0.01, "fit error \(error)")
        let zero = try XCTUnwrap(refusal { _ = try Profile.fit(wave, degree: 3, tolerance: 0) })
        XCTAssertTrue(zero.hasPrefix("profile_fit: "), zero)
    }

    func testProfileMedialAxis() throws {
        let axis = try Profile.rect(10, 4).medialAxis(tolerance: 1e-4)
        XCTAssertEqual(axis.count, 5)
        func has(_ at: Q, _ r: Double) -> Bool {
            axis.contains { b in
                [0, b.points.count - 1].contains { i in
                    ((b.points[i] - at) * (b.points[i] - at)).sum().squareRoot() < 1e-9 && abs(b.radii[i] - r) < 1e-9
                }
            }
        }
        XCTAssertTrue(has(Q(-3, 0), 2) && has(Q(3, 0), 2), "the spine's ends at (+-3, 0), radius 2")
        for corner in [Q(-5, -2), Q(5, -2), Q(5, 2), Q(-5, 2)] { XCTAssertTrue(has(corner, 0), "an end at \(corner)") }
        for b in axis {
            XCTAssertTrue(b.error <= 1e-4 && !b.closed, "branch error \(b.error)")
            XCTAssertEqual(b.points.count, b.radii.count)
        }
        let ring = try Profile.fromLoops([try Profile.circle(10), try Profile.circle(4)]).medialAxis(tolerance: 1e-4)
        XCTAssertEqual(ring.count, 1)
        XCTAssertTrue(ring[0].closed)
        for (q, r) in zip(ring[0].points, ring[0].radii) {
            XCTAssertEqual((q * q).sum().squareRoot(), 7, accuracy: 1e-9)
            XCTAssertEqual(r, 3, accuracy: 1e-9)
        }
        let bad = try XCTUnwrap(refusal { _ = try Profile.rect(1, 1).medialAxis(tolerance: -1) })
        XCTAssertTrue(bad.hasPrefix("profile_medial_axis: "), bad)
    }

    func testDraftSheetAndEvolved() throws {
        let xy = try Frame.xy()
        let sq = try Profile.rect(10, 10)
        let a = 10 * Double.pi / 180
        let sheet = try Solid.draftSheet(sq, xy, a, length: 5)
        nearRel(try mass(sheet).area, 4 * 0.5 * (10 + 10 + 10 * tan(a)) * 5 / cos(a), 1e-6, "draft sheet area")
        let slab = try Solid.cuboid(100, 100, 1).translate(0, 0, 3.5)
        let stopped = try Solid.draftSheet(sq, xy, a, length: 1, stop: slab)
        nearRel(try mass(stopped).area, 4 * 0.5 * (10 + 10 + 6 * tan(a)) * 3 / cos(a), 1e-4, "stopped draft sheet area")
        let flat = try XCTUnwrap(refusal { _ = try Solid.draftSheet(sq, xy, a, length: 0) })
        XCTAssertTrue(flat.hasPrefix("draft_sheet: "), flat)

        let band = try Profile.polyline([Q(0, 0), Q(1, 0), Q(1, 2), Q(0, 2)], closed: true)
        nearRel(try mass(Solid.evolved(sq, xy, band)).volume, 88, 1e-6, "evolved band")
        let chamfer = try Profile.polyline([Q(0, 0), Q(1, 0), Q(0, 1)], closed: true)
        nearRel(try mass(Solid.evolved(sq, xy, chamfer, closed: true)).volume, 20 + 4.0 / 3, 1e-6, "evolved chamfer")
        let outside = try Profile.polyline([Q(1, 0), Q(2, 0), Q(2, 3), Q(1, 3)], closed: true)
        nearRel(try mass(Solid.evolved(sq, xy, outside, join: .round)).volume, (40 + 3 * Double.pi) * 3, 1e-4, "evolved round")
        let round = try XCTUnwrap(refusal { _ = try Solid.evolved(sq, xy, chamfer, join: .round) })
        XCTAssertTrue(round.hasPrefix("evolved: round joins"), round)
    }
}
