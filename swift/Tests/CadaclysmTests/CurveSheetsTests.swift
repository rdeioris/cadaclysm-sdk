// The sheets made from curves over the release library: Python's test_cadaclysm_blacksmith.py,
// "surfaces from curves are sheets", "a curve trims a hole and an island and they join back", "an
// open curve keeps its left or right", "six sheets join into a box ...", "join sheets sews a T
// junction", "trim by curve and join refuse by name", "continuity match and blend", "n sided patch
// fills a pentagon of strips", "fillet surfaces rolls a ball between two sheets" and "fillet rounds a
// spline edge at a constant and a varying radius", "a flange turns a hole under and carries it inward",
// "a liner runs a hole down to a tilted floor" and "flange and extrude to refuse by name", every
// assert, plus the wrapper's own refusals, the `sheetError` / `patchReport` precedent and the
// rails outliving the sheets. The kernel's own correctness is the kernel's tests' and refcheck's
// job.
@testable import Blacksmith
import Foundation
import XCTest

private typealias P = SIMD3<Double>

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

private func line(_ a: P, _ b: P) throws -> NurbsCurve { try NurbsCurve([a, b], degree: 1) }

/// A `w` by `h` rectangle centred at `origin` in the plane of `x`, `y`, facing `x cross y`.
private func rectSheet(_ origin: P, _ x: P, _ y: P, _ w: Double, _ h: Double) throws -> Solid {
    let z = P(x.y * y.z - x.z * y.y, x.z * y.x - x.x * y.z, x.x * y.y - x.y * y.x)
    return try Solid.face(Profile.rect(w, h), Frame(origin, x, y, z))
}

/// The circle of radius `r` about `centre` in its z plane: nine rational quadratic points.
private func exactCircle(_ centre: P, _ r: Double) throws -> NurbsCurve {
    let s = 0.5.squareRoot()
    let offsets: [(Double, Double)] = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1), (1, 0)]
    let pts = offsets.map { P(centre.x + r * $0.0, centre.y + r * $0.1, centre.z) }
    return try NurbsCurve(pts, degree: 2, weights: [1, s, 1, s, 1, s, 1, s, 1],
                          knots: [0, 0, 0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1, 1, 1])
}

private func massOf(_ s: Solid, _ accuracy: Double = 0) throws -> Mass { try s.mass(accuracy) }

private func area(_ s: Solid, _ accuracy: Double = 0) throws -> Double { try massOf(s, accuracy).area }

private func dist(_ a: P, _ b: P) -> Double {
    let d = a - b
    return (d * d).sum().squareRoot()
}

/// The 20 x 20 square in z = 0 facing +z with a round hole of radius 5 about (1, -2), and the
/// hole's rim edges.
private func holedSheet() throws -> (Solid, [Edge]) {
    let sheet = try rectSheet(P(0, 0, 0), P(1, 0, 0), P(0, 1, 0), 20, 20)
    let holed = try sheet.trimByCurve(exactCircle(P(1, -2, 0), 5), keep: "outside", direction: P(0, 0, -1), tolerance: 0.01)
    let rim = try holed.edgeRows.filter { e in
        e.faces.count == 1 && e.segments.allSatisfy { abs(hypot($0.start.x - 1, $0.start.y + 2) - 5) < 1e-6 }
    }
    XCTAssertFalse(rim.isEmpty)
    return (holed, rim)
}

/// Two bicubic patches -- a fender's top and a door's side -- sharing the crease row, joined.
private func fenderAndDoor() throws -> Solid {
    let length = 400.0
    var aRows: [NurbsCurve] = [], bRows: [NurbsCurve] = []
    for y in [0.0, length / 3, 2 * length / 3, length] {
        let s = sin(Double.pi * y / length)
        let c = P(150.0 + 8.0 * s, y, 6.0 * s)
        aRows.append(try NurbsCurve([P(0, y, 10), P(50, y, 14), P(100, y, 12), c], degree: 3))
        bRows.append(try NurbsCurve([c, P(c.x + 14, y, c.z - 60), P(c.x + 10, y, c.z - 130), P(c.x - 4, y, c.z - 200)], degree: 3))
    }
    let a = try Solid.loftCurves(aRows, degree: 3, loose: true)
    let b = try Solid.loftCurves(bRows, degree: 3, loose: true)
    let (shell, report) = try Solid.joinSheets([a, b], tolerance: 1e-6)
    XCTAssertEqual(report.sewn, 1)
    return shell
}

final class CurveSheetsTests: XCTestCase {
    func testSurfacesFromCurvesAreSheets() throws {
        let c: [P] = [P(-1, -1, 1), P(1, -1, -1), P(1, 1, 1), P(-1, 1, -1)]
        let coons = try Solid.edgeSurface([line(c[0], c[1]), line(c[1], c[2]), line(c[2], c[3]), line(c[3], c[0])], tolerance: 1e-9)
        XCTAssertEqual(try coons.faceCount, 1)
        XCTAssertEqual(coons.sheetError, 0.0)
        let loft = try Solid.loftCurves([line(P(0, 0, 0), P(2, 0, 0)), line(P(0, 1, 1), P(2, 1, -1))])
        XCTAssertEqual(try loft.faceCount, 1)
        XCTAssertNil(loft.sheetError)
        XCTAssertNil(loft.patchReport)
        let ring = (0..<8).map { i -> P in
            let t = 2 * Double.pi * Double(i) / 8
            return P(cos(t), sin(t), 0)
        }
        let circle = try NurbsCurve.through(ring, closed: true)
        let tube = try Solid.sweepRail(line(P(0, 0, 0), P(0, 0, 4)), [circle], tolerance: 1e-5)
        XCTAssertEqual(try tube.faceCount, 1)
        XCTAssertTrue(try XCTUnwrap(tube.sheetError) >= 0 && tube.sheetError! <= 1e-5)
        let upright = try Solid.sweepRail(line(P(0, 0, 0), P(0, 0, 4)), [circle], frame: "fixed", up: P(0, 1, 0), tolerance: 1e-5)
        XCTAssertEqual(try upright.faceCount, 1)
        XCTAssertNotNil(upright.sheetError)
        let band = try Solid.sweepTwoRails(line(P(-1, 0, 0), P(-1, 5, 0)), line(P(1, 0, 0), P(1, 5, 0)),
                                           [line(P(-1, 0, 0), P(1, 0, 0))], tolerance: 1e-6)
        XCTAssertEqual(try band.faceCount, 1)
        XCTAssertNotNil(band.sheetError)
        let net = try Solid.networkSurface([-1.0, 0.2, 1.0].map { try line(P(-1, $0, -$0), P(1, $0, $0)) },
                                           [-1.0, 0.3, 1.0].map { try line(P($0, -1, -$0), P($0, 1, $0)) }, tolerance: 1e-9)
        XCTAssertEqual(try net.faceCount, 1)
        XCTAssertLessThanOrEqual(try XCTUnwrap(net.sheetError), 1e-9)
        XCTAssertNil(try Solid.cuboid(1, 1, 1).sheetError)
        XCTAssertNil(try Solid.cuboid(1, 1, 1).patchReport)

        XCTAssertEqual(refusal { _ = try Solid.loftCurves([circle]) }?.hasPrefix("loft_curves: "), true)
        XCTAssertEqual(refusal { _ = try Solid.edgeSurface([line(P(0, 0, 0), P(1, 0, 0))]) }?.hasPrefix("edge_surface: "), true)
        XCTAssertEqual(refusal { _ = try Solid.networkSurface([line(P(0, 0, 0), P(1, 0, 0))], [line(P(0, 0, 0), P(0, 1, 0))]) }?
            .hasPrefix("network_surface: "), true)
    }

    func testACurveTrimsAHoleAndAnIslandAndTheyJoinBack() throws {
        let sheet = try rectSheet(P(0, 0, 0), P(1, 0, 0), P(0, 1, 0), 20, 20)
        let ring = try exactCircle(P(1, -2, 0), 5)
        let holed = try sheet.trimByCurve(ring, keep: "outside", direction: P(0, 0, -1), tolerance: 0.01)
        let island = try sheet.trimByCurve(ring, keep: "inside", tolerance: 0.01)
        XCTAssertLessThan(abs(try area(island) - 25 * Double.pi), 1e-6)
        XCTAssertLessThan(abs(try area(holed) - (400 - 25 * Double.pi)), 1e-6)
        let split = try sheet.splitByCurve(ring, tolerance: 0.01)
        XCTAssertEqual(try split.faceCount, 2)
        let (back, report) = try Solid.joinSheets([holed, island])
        XCTAssertGreaterThanOrEqual(report.sewn, 1)
        XCTAssertEqual(report.nakedAfter, report.nakedBefore - 2 * report.sewn)
        XCTAssertFalse(report.closed)
        XCTAssertEqual(try back.faceCount, 2)
        XCTAssertTrue(report.description.hasPrefix("JoinReport(sewn="))
    }

    func testAnOpenCurveKeepsItsLeftOrRight() throws {
        let sheet = try rectSheet(P(0, 0, 0), P(1, 0, 0), P(0, 1, 0), 20, 20)
        let open = try NurbsCurve.through([P(-5, 1, 0), P(5, 1, 0)], degree: 1)
        let left = try sheet.trimByCurve(open, keep: "left", direction: P(0, 0, 1), tolerance: 0.01)
        let right = try sheet.trimByCurve(open, keep: "right", direction: P(0, 0, 1), tolerance: 0.01)
        XCTAssertLessThan(abs(try area(left) - 180), 1e-9)
        XCTAssertLessThan(abs(try area(right) - 220), 1e-9)
        XCTAssertLessThan(abs(try area(sheet.trimByCurve(open, keep: "inside", direction: P(0, 0, -1), tolerance: 0.01)) - 220), 1e-9)
    }

    func testSixSheetsJoinIntoABoxTheKernelMeasuresCutsAndWrites() throws {
        let x = P(1, 0, 0), y = P(0, 1, 0), z = P(0, 0, 1)
        let faces = [try rectSheet(P(5, 10, 0), x, y, 10, 20), try rectSheet(P(5, 10, 30), x, y, 10, 20),
                     try rectSheet(P(0, 10, 15), y, z, 20, 30), try rectSheet(P(10, 10, 15), y, z, 20, 30),
                     try rectSheet(P(5, 0, 15), z, x, 30, 10), try rectSheet(P(5, 20, 15), x, z, 10, 30)]
        let (box, report) = try Solid.joinSheets(faces)
        XCTAssertEqual([report.sewn, report.nakedBefore, report.nakedAfter, report.turned], [12, 24, 0, 4])
        XCTAssertTrue(report.closed)
        let m = try massOf(box)
        XCTAssertTrue(m.closed)
        XCTAssertLessThan(abs(m.volume - 6000), 1e-6)
        let bored = try box.cut(Solid.cylinder(2, 50).translate(5, 10, -10), tolerance: 0.01)
        XCTAssertLessThan(abs(try massOf(bored).volume - (6000 - Double.pi * 4 * 30)), 0.05)
        XCTAssertTrue(try box.stepText().contains("CLOSED_SHELL"))
        // Two of the faces, one moved a thousandth away: sewn only at a tolerance that covers it.
        let moved = try faces[3].translate(0, 0, 1e-3)
        let (_, apart) = try Solid.joinSheets([faces[1], moved])
        let (_, loose) = try Solid.joinSheets([faces[1], moved], tolerance: 2e-3)
        XCTAssertEqual(apart.sewn, 0)
        XCTAssertEqual(loose.sewn, 1)
        XCTAssertLessThan(abs(loose.worstGap - 1e-3), 1e-9)
    }

    func testJoinSheetsSewsATJunction() throws {
        func rect(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) throws -> Solid {
            let c: [P] = [P(x0, y0, 0), P(x1, y0, 0), P(x1, y1, 0), P(x0, y1, 0)]
            return try Solid.edgeSurface([line(c[0], c[1]), line(c[1], c[2]), line(c[2], c[3]), line(c[3], c[0])])
        }
        // Two unit squares on a 2 x 1 rectangle's long edge: it is cut where they meet on it.
        let big = try rect(0, 0, 2, 1), a = try rect(0, 1, 1, 2), b = try rect(1, 1, 2, 2)
        let (_, exact) = try Solid.joinSheets([big, a, b])
        XCTAssertEqual(exact.sewn, 1)
        let (shell, report) = try Solid.joinSheets([big, a, b], tolerance: 1e-3)
        XCTAssertEqual([report.sewn, report.nakedBefore, report.nakedAfter], [3, 13, 7])
        XCTAssertFalse(report.closed)
        XCTAssertEqual(try shell.faceCount, 3)
    }

    func testRecessSetsASquareWindowIntoAFlatSheet() throws {
        let sheet = try rectSheet(P(0, 0, 0), P(1, 0, 0), P(0, 1, 0), 20, 20)
        let square = try NurbsCurve.through([P(-5, -5, 0), P(5, -5, 0), P(5, 5, 0), P(-5, 5, 0), P(-5, -5, 0)], degree: 1)
        let (window, faces) = try sheet.recess(square, depth: 3, draft: 0, fillet: 0, pane: true, tolerance: 0.01)
        XCTAssertTrue(faces == (1, 0, 4, 1), "\(faces)")
        XCTAssertEqual(try window.faceCount, 6)
    }

    func testMirrorJoinSquaresAHalfRoofToItsMirror() throws {
        // Half a roof domed both ways, lofted out from the centre plane y = 0, leaning as it
        // leaves the plane: mirrored as it is, the seam is a crease; squared first, it is smooth.
        func section(_ y: Double) throws -> NurbsCurve {
            try NurbsCurve.through((0...8).map { i -> SIMD3<Double> in
                let x = 10.0 * Double(i)
                return P(x, y, 20 * sin(Double.pi * x / 80) - 0.01 * y * y + 0.05 * y + 0.002 * x * y)
            })
        }
        let half = try Solid.loftCurves([0.0, 10, 20, 30].map(section))
        let plane = try Frame(P(0, 0, 0), P(1, 0, 0), P(0, 0, -1), P(0, 1, 0))
        let (creased, r) = try half.mirrorJoin(plane, tolerance: 0.01)
        XCTAssertTrue(try creased.faceCount == 2 && r.seams == 1 && r.squared == 0 && r.moved == 0, "\(r)")
        XCTAssertTrue(r.gap < 1e-9 && r.angle > 5 * Double.pi / 180 && r.curvature > 1e-4, "\(r)")
        let (smooth, s) = try half.mirrorJoin(plane, snap: 0.5, tolerance: 0.01)
        XCTAssertTrue(try smooth.faceCount == 2 && s.seams == 1 && s.squared == 1 && s.naked == 6, "\(s)")
        XCTAssertTrue(s.moved > 0 && s.gap < 1e-9 && s.angle < 1e-9 && s.curvature < 1e-9, "\(s)")
        // Only the first two rows moved: the body is near twice the half.
        let body: Mass = try smooth.mass(), one: Mass = try half.mass()
        XCTAssertLessThan(abs(body.area - 2 * one.area), 0.01 * one.area)
        XCTAssertEqual(refusal { _ = try smooth.mirrorJoin(plane) }?.hasPrefix("mirror_join: the half lies on both sides of the plane"), true)
    }

    func testARingOnASquareOffsetsSplitsAndPartsWithAPanelGap() throws {
        let sq = try rectSheet(P(0, 0, 0), P(1, 0, 0), P(0, 1, 0), 40, 40)
        let pts = (0..<48).map { i -> P in let a = 2 * Double.pi * Double(i) / 48; return P(8 * cos(a), 8 * sin(a), 0) }
        let ring = try NurbsCurve.through(pts, degree: 3, closed: true)
        let inner = try ring.offsetOnSheet(sq, distance: 2, tolerance: 1e-3)
        let p0 = try inner.point(inner.domain.lo)
        XCTAssertLessThanOrEqual(inner.fitError ?? 1, 1e-3)
        XCTAssertEqual((p0.x * p0.x + p0.y * p0.y).squareRoot(), 6, accuracy: 1e-3)
        XCTAssertEqual(try sq.splitAlongCurve(ring, tolerance: 1e-3).faceCount, 2)
        let (island, rest) = try sq.panelGap(ring, gap: 4, flange: -10, tolerance: 1e-3)
        XCTAssertEqual(try island.faceCount, 3)
        XCTAssertEqual(try rest.faceCount, 3)
    }

    func testCurvesOnASpherePushUpPullBackAndTakeTheShortPath() throws {
        func dist(_ a: P, _ b: P) -> Double { ((a - b) * (a - b)).sum().squareRoot() }
        let sphere = try Solid.sphere(3)
        let uv = try NurbsCurve([P(0.1, 0.2, 0), P(0.7, 0.5, 0), P(1.3, 0.1, 0), P(1.9, -0.3, 0)], degree: 3)
        let up = try uv.pushUp(sphere, 0, tolerance: 1e-4)
        let back = try up.pullBack(sphere, 0, tolerance: 1e-4)
        let (lo, hi) = try up.domain
        for k in 0...20 {
            let t = lo + (hi - lo) * Double(k) / 20
            XCTAssertEqual(dist(try up.point(t), P(0, 0, 0)), 3, accuracy: 1e-4, "pushed up off the sphere at \(t)")
            let p = try back.point(t), q = try uv.point(t)
            XCTAssertLessThanOrEqual(dist(p, q), 1e-3, "uv at \(t): \(p) vs \(q)")
            XCTAssertEqual(p.z, 0)
        }
        // the sphere's point at (u, v) is 3 (cos v cos u, cos v sin u, sin v)
        func on(_ u: Double, _ v: Double) -> P { P(3 * cos(v) * cos(u), 3 * cos(v) * sin(u), 3 * sin(v)) }
        let path = try NurbsCurve.shortPath(sphere, 0, from: SIMD2(0, 0.3), to: SIMD2(1.2, -0.4), tolerance: 1e-4)
        let (plo, phi) = try path.domain
        let pts = try (0...2000).map { try path.point(plo + (phi - plo) * Double($0) / 2000) }
        let length = (0..<2000).reduce(0.0) { $0 + dist(pts[$1 + 1], pts[$1]) }
        let angle = acos(cos(0.3) * cos(-0.4) * cos(1.2) + sin(0.3) * sin(-0.4))
        XCTAssertLessThanOrEqual(dist(pts[0], on(0, 0.3)), 1e-4)
        XCTAssertLessThanOrEqual(dist(pts[2000], on(1.2, -0.4)), 1e-4)
        XCTAssertEqual(length, 3 * angle, accuracy: 1e-4)
        let same = try XCTUnwrap(refusal { _ = try NurbsCurve.shortPath(sphere, 0, from: SIMD2(0, 0.3), to: SIMD2(0, 0.3), tolerance: 1e-4) })
        XCTAssertTrue(same.hasPrefix("nurbs_curve_short_path_on_face: "), same)
    }

    /// A curve fitted to a face's own parameter: a slanted line projected across a cylinder of
    /// radius 3 along -x, parametrised by the side's height.
    func testACurveFitsToAFacesOwnParameter() throws {
        func dist(_ a: P, _ b: P) -> Double { ((a - b) * (a - b)).sum().squareRoot() }
        let cyl = try Solid.cylinder(3, 5)
        let line = try NurbsCurve([P(4, 1, 5), P(4, -1, 0)], degree: 1)
        var side = -1
        var found: NurbsCurve?
        for f in 0..<3 where found == nil {
            if let got = try? line.fitToFace(cyl, f, direction: P(-1, 0, 0), knots: [1.25, 2.5], tolerance: 1e-4) {
                found = got
                side = f
            }
        }
        let fit = try XCTUnwrap(found, "no face of the cylinder took the line")
        XCTAssertLessThanOrEqual(try XCTUnwrap(fit.fitError), 1e-4)
        let (lo, hi) = try fit.domain
        XCTAssertEqual(lo, 0)
        XCTAssertEqual(hi, 5)
        let knots = try fit.knots
        XCTAssertTrue(knots.contains(1.25) && knots.contains(2.5), "\(knots)")
        for t in [0.0, 1.3, 3.7, 5.0] {
            let y = -1 + 2 * t / 5
            XCTAssertLessThanOrEqual(dist(try fit.point(t), P((9 - y * y).squareRoot(), y, t)), 1e-4, "at \(t)")
        }
        let short = try NurbsCurve([P(3, 0, 1), P(3, 0, 4)], degree: 1)
        let said = try XCTUnwrap(refusal { _ = try short.fitToFace(cyl, side) })
        XCTAssertTrue(said.contains("has to cross the face"), said)
    }

    /// rail_revolve scales a tube round an elliptic rail; a box spins to a rectangle exactly.
    func testRailRevolveAndSpunProfile() throws {
        func circle(_ c: P, _ x: P, _ y: P, _ r: Double) throws -> NurbsCurve {
            let h = 0.5.squareRoot()
            let rows: [(Double, Double, Double)] = [(1, 0, 1), (1, 1, h), (0, 1, 1), (-1, 1, h), (-1, 0, 1), (-1, -1, h), (0, -1, 1), (1, -1, h), (1, 0, 1)]
            let pts = rows.map { c + r * ($0.0 * x + $0.1 * y) }
            return try NurbsCurve(pts, degree: 2, weights: rows.map { $0.2 }, knots: [0, 0, 0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1, 1, 1])
        }
        let zAxis = (origin: P(0, 0, 0), direction: P(0, 0, 1))
        let tube = try circle(P(3, 0, 0), P(1, 0, 0), P(0, 0, 1), 1)
        let rail = try circle(P(0, 0, 0), P(1, 0, 0), P(0, 1, 0), 6)
        let surface = try NurbsSurface.railRevolve(tube, rail, zAxis)
        XCTAssertNil(surface.fitError)
        let sheet = try Solid.railRevolve(tube, rail, zAxis)
        let body = try Solid.railRevolve(tube, rail, zAxis, solid: true)
        // The torus 3 / 1 scaled 1.5 across the axis: 1.5^2 of 2 pi^2 R r^2.
        let want = 2 * Double.pi * Double.pi * 3 * 2.25
        XCTAssertEqual(try massOf(body).volume, want, accuracy: 1e-6 * want)
        XCTAssertEqual(try sheet.faceCount, 1)
        let open = try line(P(4, 0, -1), P(4, 0, 1))
        var said = try XCTUnwrap(refusal { _ = try Solid.railRevolve(open, rail, zAxis, solid: true) })
        XCTAssertTrue(said.hasPrefix("rail_revolve: a solid wants a closed profile"), said)
        said = try XCTUnwrap(refusal { _ = try NurbsSurface.railRevolve(tube, rail, (origin: P(0, 0, 0), direction: P(0, 0, 0))) })
        XCTAssertTrue(said.hasPrefix("nurbs_surface_rail_revolve: "), said)

        let box = try Solid.cuboid(1, 1, 1).translate(1.5, 0, 0.5)
        let spun = try spunProfile([box], zAxis, toward: P(1, 0, 0))
        XCTAssertEqual(spun.profiles.count, 1)
        XCTAssertEqual(spun.fitted, 0)
        XCTAssertEqual(spun.deviation, 0)
        XCTAssertEqual(try spun.profiles[0].areaProperties().area, 4.25.squareRoot() - 1, accuracy: 1e-10)
        said = try XCTUnwrap(refusal { _ = try spunProfile([box], zAxis, toward: P(0, 0, 3)) })
        XCTAssertTrue(said.hasPrefix("spun_profile: the direction runs along the axis"), said)
        said = try XCTUnwrap(refusal { _ = try spunProfile([], zAxis, toward: P(1, 0, 0)) })
        XCTAssertTrue(said.hasPrefix("spun_profile: no solids"), said)
    }

    /// Offsets (spec section 8): a line and an arc exactly, a wavy bicubic within its tolerance,
    /// an arc on a quarter wall along and across it, a cube and its top face.
    func testOffsetsOfCurvesSurfacesAndSolids() throws {
        func dist(_ a: P, _ b: P) -> Double { ((a - b) * (a - b)).sum().squareRoot() }
        let z = P(0, 0, 1)
        let ten = try line(P(0, 0, 0), P(10, 0, 0))
        let o = try ten.offset(2, direction: z)
        let (lo, hi) = try o.domain
        XCTAssertEqual(o.fitError, 0)
        XCTAssertLessThanOrEqual(dist(try o.point(lo), P(0, -2, 0)), 1e-12)
        XCTAssertLessThanOrEqual(dist(try o.point(hi), P(10, -2, 0)), 1e-12)
        let h = 0.5.squareRoot()
        let arc = try NurbsCurve([P(2, 0, 0), P(2, 2, 0), P(0, 2, 0)], degree: 2, weights: [1, h, 1])
        let out = try arc.offset(1, direction: z, tolerance: 1e-6)
        XCTAssertEqual(out.fitError, 0)
        XCTAssertEqual(dist(try out.point(0.5), P(0, 0, 0)), 3, accuracy: 1e-12)
        let said = try XCTUnwrap(refusal { _ = try arc.offset(-2, direction: z, tolerance: 1e-6) })
        XCTAssertTrue(said.hasPrefix("nurbs_curve_offset: "), said)

        var wavy: [P] = []
        for i in 0..<4 {
            for j in 0..<4 { wavy.append(P(Double(i), Double(j), sin(Double(i)) * cos(Double(j)) / 4)) }
        }
        let k: [Double] = [0, 0, 0, 0, 3, 3, 3, 3]
        let s = try NurbsSurface(wavy, counts: (4, 4), degreeU: 3, degreeV: 3, knotsU: k, knotsV: k)
        XCTAssertNil(s.fitError)
        let so = try s.offset(0.2, tolerance: 1e-6)
        let soError = try XCTUnwrap(so.fitError)
        XCTAssertTrue(soError >= 0 && soError <= 1e-6, "\(soError)")
        let p = try s.pointAt(1.5, 1.5), n = try s.normalAt(1.5, 1.5)
        XCTAssertLessThanOrEqual(dist(try so.pointAt(1.5, 1.5), p + 0.2 * n), 1e-6)

        let wall = try NurbsSurface([P(2, 0, 0), P(2, 0, 5), P(2, 2, 0), P(2, 2, 5), P(0, 2, 0), P(0, 2, 5)], counts: (3, 2),
                                    degreeU: 2, degreeV: 1, weights: [1, 1, h, h, 1, 1], knotsU: [0, 0, 0, 1, 1, 1],
                                    knotsV: [0, 0, 1, 1]).toSheet()
        let onWall = try NurbsCurve([P(2, 0, 2), P(2, 2, 2), P(0, 2, 2)], degree: 2, weights: [1, h, 1])
        let up = try onWall.offsetNormalToSheet(wall, distance: 1, tolerance: 1e-6)
        let along = try onWall.offsetTangentToSheet(wall, distance: 1, tolerance: 1e-6)
        for (c, r, height) in [(up, 3.0, 2.0), (along, 2.0, 3.0)] {
            XCTAssertLessThanOrEqual(try XCTUnwrap(c.fitError), 1e-6)
            let (a, b) = try c.domain
            for i in 0...20 {
                let q = try c.point(a + (b - a) * Double(i) / 20)
                XCTAssertEqual((q.x * q.x + q.y * q.y).squareRoot(), r, accuracy: 2e-6, "\(q)")
                XCTAssertEqual(q.z, height, accuracy: 2e-6, "\(q)")
            }
        }

        let cube = try Solid.cuboid(10, 10, 10)
        let grown: Mass = try cube.offset(1, tolerance: 1e-6).mass()
        let shrunk: Mass = try cube.offset(-1, tolerance: 1e-6).mass()
        XCTAssertEqual(grown.volume, 1728, accuracy: 1e-6)
        XCTAssertEqual(shrunk.volume, 512, accuracy: 1e-6)
        let top = try cube.offsetFace(1, distance: 1, tolerance: 1e-6)
        let topMass: Mass = try top.mass()
        XCTAssertEqual(try top.faceCount, 1)
        XCTAssertEqual(topMass.area, 100, accuracy: 1e-6)
        let box = try top.bounds64
        XCTAssertEqual(box.min.z, 6, accuracy: 1e-9)
        XCTAssertEqual(box.max.z, 6, accuracy: 1e-9)
        let zero = try XCTUnwrap(refusal { _ = try cube.offset(0) })
        XCTAssertTrue(zero.hasPrefix("solid_offset: "), zero)
        let zeroFace = try XCTUnwrap(refusal { _ = try cube.offsetFace(1, distance: 0) })
        XCTAssertTrue(zeroFace.hasPrefix("solid_offset_face: "), zeroFace)
    }

    /// Face split: a box's top split by a line across it, on its face and on every face it lies
    /// on; a sphere along its silhouette.
    func testFacesSplitAlongCurvesAndSilhouettes() throws {
        let cube = try Solid.cuboid(10, 10, 10)
        let across = try line(P(-8, -2, 5), P(8, 3, 5))
        for faces: [Int?]? in [nil, [1], [nil]] {
            let out = try cube.splitFaces([across], faces: faces)
            XCTAssertEqual(try out.faceCount, 7)
            let m: Mass = try out.mass()
            XCTAssertTrue(m.closed)
            XCTAssertEqual(m.volume, 1000, accuracy: 1e-6)
            XCTAssertEqual(m.area, 600, accuracy: 1e-6)
            let tops = try (0..<out.faceCount).filter { abs(try out.faceInnerPoint($0).point.z - 5) < 1e-9 }
            XCTAssertEqual(tops.count, 2)
        }
        let none = try XCTUnwrap(refusal { _ = try cube.splitFaces([]) })
        XCTAssertTrue(none.hasPrefix("split_faces: "), none)
        let two = try XCTUnwrap(refusal { _ = try cube.splitFaces([across], faces: [1, 2]) })
        XCTAssertTrue(two.hasPrefix("split_faces: "), two)
        let r = 5.0
        let halves = try Solid.sphere(r).splitAlongSilhouette(P(0, 0, 1))
        XCTAssertEqual(try halves.faceCount, 2)
        let hm: Mass = try halves.mass()
        XCTAssertTrue(hm.closed)
        XCTAssertEqual(hm.area, 4 * Double.pi * r * r, accuracy: 1e-6 * hm.area)
        let boxSeen = try XCTUnwrap(refusal { _ = try cube.splitAlongSilhouette(P(0, 0, 1)) })
        XCTAssertTrue(boxSeen.hasPrefix("split_along_silhouette: "), boxSeen)
    }

    /// Surface edits: untrim, unstitch, ruled faces off edges, a seam moved, sheets and surfaces
    /// merged, and tweens; paint and ids follow the face each result face comes from.
    func testSurfaceEditsKeepPaintAndIds() throws {
        let red = P(1, 0, 0)
        func patch(_ x0: Double, _ x1: Double, _ z: Double = 0) throws -> NurbsSurface {
            try NurbsSurface([P(x0, 0, z), P(x0, 1, z), P(x1, 0, z), P(x1, 1, z)], counts: (2, 2), degreeU: 1, degreeV: 1)
        }
        let plain = try Solid.cuboid(10, 10, 10)
        let cube = try plain.coloured(P(0, 0, 1)).coloured(red, face: 1).track()
        for which in Untrim.allCases {
            let out = try cube.untrim(1, which)
            let m: Mass = try out.mass()
            XCTAssertEqual(try out.faceCount, 6)
            XCTAssertTrue(m.closed)
            XCTAssertEqual(m.volume, 1000, accuracy: 1e-6)
            XCTAssertEqual(try out.faceColour(1), red)
            XCTAssertEqual(try out.faceId(1), try cube.faceId(1))
        }
        let bored = try cube.cut(try Solid.cylinder(2, 20).translate(0, 0, -10))
        let top = try XCTUnwrap(try (0..<bored.faceCount).first { abs(try bored.faceInnerPoint($0).point.z - 5) < 1e-9 })
        let open = try bored.untrim(top, .holes)
        XCTAssertEqual(try open.faceCount, try bored.faceCount)
        XCTAssertFalse((try open.mass() as Mass).closed)
        XCTAssertEqual((try open.faceSheet(top).mass() as Mass).area, 100, accuracy: 1e-6)

        let sheets = try cube.unstitch()
        XCTAssertEqual(sheets.count, 6)
        for s in sheets {
            XCTAssertEqual(try s.faceCount, 1)
            XCTAssertEqual((try s.mass() as Mass).area, 100, accuracy: 1e-6)
        }
        let alone = try cube.unstitch([1])
        XCTAssertEqual(try alone.map { try $0.faceCount }, [1, 5])
        XCTAssertEqual(try alone[0].faceColour(0), red)
        let together = try cube.unstitch([1, 2], together: true)
        XCTAssertEqual(try together.map { try $0.faceCount }, [2, 4])

        let edge = try XCTUnwrap(try cube.edgeRows.first { $0.faces.contains(1) })
        let ruled = try cube.ruledFromEdges([edge], ruling: .normal, distance: 2)
        XCTAssertEqual(try ruled.faceCount, 1)
        XCTAssertEqual((try ruled.mass() as Mass).area, 20, accuracy: 1e-6)
        let other = try cube.ruledFromEdges([edge.index], ruling: .normal, distance: 2, alternateFace: true)
        XCTAssertNotEqual(try ruled.faceColour(0) == red, try other.faceColour(0) == red)
        let up = try cube.ruledFromEdges([edge.index], ruling: .direction, distance: 3, direction: P(0, 0, 1))
        XCTAssertEqual((try up.mass() as Mass).area, 30, accuracy: 1e-6)

        let r = 2.0, h = 5.0
        let can = try Solid.cylinder(r, h)
        let wall = try XCTUnwrap(try (0..<can.faceCount).first {
            let p = try can.faceInnerPoint($0).point
            return abs((p.x * p.x + p.y * p.y).squareRoot() - r) < 1e-9 && p.z > 0 && p.z < h
        })
        let painted = try can.coloured(red, face: wall).track()
        let reseamed = try painted.changeSeam(wall, 1.0)
        XCTAssertEqual(try reseamed.faceCount, try can.faceCount)
        XCTAssertEqual((try reseamed.mass() as Mass).volume, Double.pi * r * r * h, accuracy: 1e-9 * Double.pi * r * r * h)
        XCTAssertEqual(try reseamed.faceColour(wall), red)
        XCTAssertEqual(try reseamed.faceId(wall), try painted.faceId(wall))

        let left = try patch(0, 1), right = try patch(1, 2)
        let merged = try left.merge(right)
        let d = try merged.domain
        let corner = try merged.pointAt(d.u.t1, d.v.t1)
        XCTAssertEqual(corner.x, 2, accuracy: 1e-12)
        XCTAssertEqual(corner.y, 1, accuracy: 1e-12)
        XCTAssertEqual(corner.z, 0, accuracy: 1e-12)
        let sheet = try left.toSheet().coloured(red).mergeSurfaces(try right.toSheet().coloured(P(0, 0, 1)))
        XCTAssertEqual(try sheet.faceCount, 1)
        XCTAssertEqual((try sheet.mass() as Mass).area, 2, accuracy: 1e-9)
        XCTAssertEqual(try sheet.faceColour(0), red)
        let tweens = try left.tween(try patch(0, 1, 4), 3)
        XCTAssertEqual(tweens.count, 3)
        for (i, t) in tweens.enumerated() {
            XCTAssertEqual(try t.pointAt(0.5, 0.5).z, Double(i + 1), accuracy: 1e-12)
        }

        let far = try patch(5, 6)
        let calls: [(() throws -> Void, String)] = [
            ({ _ = try plain.untrim(99) }, "untrim"),
            ({ _ = try plain.unstitch([99]) }, "unstitch"),
            ({ _ = try plain.unstitch([1, 1]) }, "unstitch"),
            ({ _ = try plain.ruledFromEdges([Int](), ruling: .normal) }, "ruled_from_edges"),
            ({ _ = try plain.ruledFromEdges([999], ruling: .normal) }, "ruled_from_edges"),
            ({ _ = try plain.ruledFromEdges([0], ruling: .normal, distance: 0) }, "ruled_from_edges"),
            ({ _ = try plain.ruledFromEdges([0], ruling: .direction, direction: P(0, 0, 0)) }, "ruled_from_edges"),
            ({ _ = try plain.ruledFromEdges([0], ruling: .direction) }, "ruled_from_edges"),
            ({ _ = try plain.changeSeam(99, 1.0) }, "change_seam"),
            ({ _ = try plain.changeSeam(1, 1.0) }, "change_seam"),
            ({ _ = try plain.mergeSurfaces(try left.toSheet()) }, "merge_surfaces"),
            ({ _ = try left.toSheet().mergeSurfaces(try far.toSheet()) }, "merge_surfaces"),
            ({ _ = try left.merge(far) }, "nurbs_surface_merge"),
            ({ _ = try left.tween(far, 0) }, "nurbs_surface_tween"),
        ]
        for (call, name) in calls {
            let said = try XCTUnwrap(refusal(call), name)
            XCTAssertTrue(said.hasPrefix(name + ": "), said)
        }
    }

    /// The pinned case every wrapper repeats: `a` flat at z = 0, `b` a twisted net above it (z 4,
    /// 5, 6, 8 at its corners), `bRaw` that net with u and v swapped; `corner` is the point at
    /// (u end, v start).
    func testSurfaceTweenWithLinesUpAndSamples() throws {
        let a = try NurbsSurface([P(0, 0, 0), P(0, 1, 0), P(1, 0, 0), P(1, 1, 0)], counts: (2, 2), degreeU: 1, degreeV: 1)
        let b = try NurbsSurface([P(0, 0, 4), P(0, 1, 5), P(1, 0, 6), P(1, 1, 8)], counts: (2, 2), degreeU: 1, degreeV: 1)
        let bRaw = try NurbsSurface([P(0, 0, 4), P(1, 0, 6), P(0, 1, 5), P(1, 1, 8)], counts: (2, 2), degreeU: 1, degreeV: 1)
        func corner(_ s: NurbsSurface) throws -> SIMD3<Double> {
            let d = try s.domain
            return try s.pointAt(d.u.t1, d.v.t0)
        }
        func near(_ p: SIMD3<Double>, _ q: SIMD3<Double>, _ why: String) {
            XCTAssertLessThanOrEqual(((p - q) * (p - q)).sum().squareRoot(), 1e-9, "\(why): \(p)")
        }
        let (lined, orientation) = try bRaw.linedUpWith(a)
        XCTAssertEqual(orientation, 4)
        near(try corner(lined), P(1, 0, 6), "lined up")
        XCTAssertEqual(try b.linedUpWith(a).orientation, 0)
        for (method, samples) in [("plain", nil), ("matching", nil), ("sampling", 4), ("arc_length", 4)] as [(String, Int?)] {
            let aligned = try a.tween(bRaw, 3, method: method, samples: samples, align: true)
            XCTAssertEqual(aligned.count, 3)
            near(try corner(aligned[1]), P(1, 0, 3), "\(method) aligned")
            let given = try a.tween(bRaw, 3, method: method, samples: samples)
            near(try corner(given[1]), P(0.5, 0.5, 2.5), "\(method) as given")
        }
        let few = try XCTUnwrap(refusal { _ = try a.tween(b, 1, method: "sampling", samples: 2) })
        XCTAssertTrue(few.hasPrefix("nurbs_surface_tween_with: ") && few.contains("at least 3 samples"), few)
        let none = try XCTUnwrap(refusal { _ = try a.tween(b, 0, align: true) })
        XCTAssertTrue(none.hasPrefix("nurbs_surface_tween_with: "), none)
        XCTAssertNotNil(refusal { _ = try a.tween(b, 1, method: "rigid") })
        XCTAssertNotNil(refusal { _ = try a.tween(b, 1, method: "sampling") })
        XCTAssertNotNil(refusal { _ = try a.tween(b, 1, samples: 4) })
    }

    /// Shape healing: faces divided, small solids healed away, sub-shapes reshaped; paint
    /// follows the face each piece comes from.
    func testFacesDividedSmallSolidsHealedAndReshaped() throws {
        let red = P(1, 0, 0)
        let r = 2.0, h = 5.0
        let can = try Solid.cylinder(r, h)
        let wall = try XCTUnwrap(try (0..<can.faceCount).first {
            let p = try can.faceInnerPoint($0).point
            return abs((p.x * p.x + p.y * p.y).squareRoot() - r) < 1e-9 && p.z > 0 && p.z < h
        })
        let painted = try can.coloured(red, face: wall)
        let canFaces = try can.faceCount
        let want = Double.pi * r * r * h
        let quarters = try painted.divideFaces(.closed, 4)
        let qm: Mass = try quarters.mass()
        XCTAssertEqual(try quarters.faceCount, canFaces + 3)
        XCTAssertTrue(qm.closed)
        XCTAssertEqual(qm.volume, want, accuracy: 1e-9 * want)
        var reds = 0
        for f in 0..<(try quarters.faceCount) {
            let c: P? = try quarters.faceColour(f)
            if c == red { reds += 1 }
        }
        XCTAssertEqual(reds, 4)
        XCTAssertEqual(try painted.divideFaces(.closed).faceCount, canFaces + 1)
        XCTAssertEqual(try can.divideFaces(.angle, Double.pi / 3).faceCount, canFaces + 5)
        let cube = try Solid.cuboid(10, 10, 10)
        let areas = try cube.divideFaces(.area, 50)
        XCTAssertEqual(try areas.faceCount, 12)
        XCTAssertEqual((try areas.mass() as Mass).volume, 1000, accuracy: 1e-6)
        XCTAssertEqual(try cube.divideFaces(.continuity).faceCount, 6)

        let crumb = try Solid.cuboid(1, 1, 1).translate(20, 0, 0)
        let two = try cube.join(crumb)
        XCTAssertEqual(try two.lumps().count, 2)
        let gone = try two.healSmallSolids(volume: 2, mode: .remove)
        XCTAssertEqual([gone.removed, gone.merged, gone.kept], [1, 0, 0])
        XCTAssertEqual(try gone.solid.faceCount, 6)
        XCTAssertEqual((try gone.solid.mass() as Mass).volume, 1000, accuracy: 1e-6)
        let kept = try two.healSmallSolids(width: 0.5, mode: .merge)
        XCTAssertEqual([kept.removed, kept.merged, kept.kept], [0, 0, 1])
        XCTAssertEqual(try kept.solid.faceCount, 12)
        let either = try two.healSmallSolids(volume: 2)
        XCTAssertEqual(either.removed, 1)
        XCTAssertEqual(try either.solid.faceCount, 6)

        let open = try cube.reshape(removeFaces: [1])
        XCTAssertEqual(try open.faceCount, 5)
        XCTAssertFalse((try open.mass() as Mass).closed)
        let lid = try Solid.cuboid(10, 10, 10).coloured(red).faceSheet(1)
        let closed = try cube.reshape(replaceFaces: [(1, lid)])
        let cm: Mass = try closed.mass()
        XCTAssertEqual(try closed.faceCount, 6)
        XCTAssertTrue(cm.closed)
        XCTAssertEqual(cm.volume, 1000, accuracy: 1e-6)

        let edgeLine = try line(P(-5, -5, 5), P(5, -5, 5))
        let calls: [(() throws -> Void, String)] = [
            ({ _ = try cube.divideFaces(.closed, 1) }, "divide_faces"),
            ({ _ = try cube.divideFaces(.closed, 65) }, "divide_faces"),
            ({ _ = try cube.divideFaces(.area, -1) }, "divide_faces"),
            ({ _ = try cube.divideFaces(.angle) }, "divide_faces"),
            ({ _ = try cube.healSmallSolids() }, "heal_small_solids"),
            ({ _ = try two.healSmallSolids(volume: 1e6) }, "heal_small_solids"),
            ({ _ = try cube.reshape() }, "reshape"),
            ({ _ = try cube.reshape(removeFaces: [1, 1]) }, "reshape"),
            ({ _ = try cube.reshape(removeFaces: [99]) }, "reshape"),
            ({ _ = try cube.reshape(removeEdges: [999]) }, "reshape"),
            ({ _ = try cube.reshape(replaceEdges: [(999, edgeLine)]) }, "reshape"),
            ({ _ = try cube.reshape(removeVertices: [999]) }, "reshape"),
            ({ _ = try cube.reshape(replaceVertices: [(999, P(0, 0, 0))]) }, "reshape"),
        ]
        for (call, name) in calls {
            let said = try XCTUnwrap(refusal(call), name)
            XCTAssertTrue(said.hasPrefix(name + ": "), said)
        }
    }

    // Replace faces: the 10-cube's top replaced by a 2-cube's top raised to z = 8 is a 10 x 10 x
    // 13 box, the new face last in the replaced face's paint; extend faces to connect and replace
    // faces name their refusals.
    func testReplaceFacesRaisesACubeTop() throws {
        let red = P(1, 0, 0)
        let cube = try Solid.cuboid(10, 10, 10).coloured(P(0, 0, 1)).coloured(red, face: 1)
        let block = try Solid.cuboid(2, 2, 2).translate(0, 0, 7)
        let out = try cube.replaceFaces([1], block, targetFace: 1)
        let m: Mass = try out.mass()
        XCTAssertEqual(try out.faceCount, 6)
        XCTAssertTrue(m.closed)
        XCTAssertEqual(m.volume, 1300, accuracy: 1e-6 * 1300)
        XCTAssertEqual(try out.faceColour(5), red)

        let plain = try Solid.cuboid(10, 10, 10)
        let calls: [(() throws -> Void, String)] = [
            ({ _ = try plain.replaceFaces([], block, targetFace: 1) }, "replace_faces"),
            ({ _ = try plain.replaceFaces([99], block, targetFace: 1) }, "replace_faces"),
            ({ _ = try plain.replaceFaces([1], block, targetFace: 99) }, "replace_faces"),
            ({ _ = try plain.extendFacesToConnect(0, 0) }, "extend_faces_to_connect"),
            ({ _ = try plain.extendFacesToConnect(0, 99) }, "extend_faces_to_connect"),
        ]
        for (call, name) in calls {
            let said = try XCTUnwrap(refusal(call), name)
            XCTAssertTrue(said.hasPrefix(name + ": "), said)
        }
    }

    func testTrimByCurveAndJoinRefuseByName() throws {
        let sheet = try rectSheet(P(0, 0, 0), P(1, 0, 0), P(0, 1, 0), 20, 20)
        let ring = try exactCircle(P(0, 0, 0), 5)
        XCTAssertEqual(refusal { _ = try sheet.trimByCurve(ring, keep: "middle") },
                       "trim_by_curve: keep must be 'outside', 'inside', 'left' or 'right', not 'middle'")
        let nothing = try XCTUnwrap(refusal { _ = try sheet.trimByCurve(exactCircle(P(100, 0, 0), 5), keep: "inside") })
        XCTAssertTrue(nothing.hasPrefix("trim_by_curve: ") && nothing.contains("nothing of the sheet lies inside"), nothing)
        let zero = try XCTUnwrap(refusal { _ = try sheet.splitByCurve(ring, direction: P(0, 0, 0)) })
        XCTAssertTrue(zero.hasPrefix("split_by_curve: ") && zero.contains("direction is zero"), zero)
        XCTAssertEqual(refusal { _ = try Solid.joinSheets([]) }?.hasPrefix("join_sheets: no sheets"), true)
        let neg = try XCTUnwrap(refusal { _ = try Solid.joinSheets([sheet], tolerance: -1) })
        XCTAssertTrue(neg.hasPrefix("join_sheets: ") && neg.contains("tolerance"), neg)
    }

    func testAFlangeTurnsAHoleUnderAndCarriesItInward() throws {
        let (holed, rim) = try holedSheet()
        let under = try line(P(0, 0, 0), P(0, -3, 0))
        // Turned under 3 along the face's normal (+z): the hole's own cylinder, 3 deep, below the sheet.
        let wall = try holed.flange(rim, section: under, tolerance: 1e-3, join: false)
        XCTAssertEqual(try wall.faceCount, rim.count)
        XCTAssertLessThanOrEqual(try XCTUnwrap(wall.sheetError), 1e-3)
        XCTAssertLessThan(abs(try area(wall) - 2 * Double.pi * 5 * 3), 0.05)
        let (lo, hi) = try wall.bounds
        XCTAssertLessThan(abs(lo.z + 3), 1e-3)
        XCTAssertLessThan(abs(hi.z), 1e-3)
        XCTAssertLessThan(abs(lo.x - (1 - 5)), 1e-2)
        XCTAssertLessThan(abs(hi.x - (1 + 5)), 1e-2)
        // Carried on outward from the face 2: into the hole, an annulus from radius 5 in to 3.
        let ring = try holed.flange(rim.map { $0.index }, section: line(P(0, 0, 0), P(2, 0, 0)), join: false)
        XCTAssertLessThan(abs(try area(ring) - Double.pi * (25 - 9)), 0.05)
        // Joined, the sheet's faces come first and the flange is sewn on.
        let joined = try holed.flange(rim, section: under)
        XCTAssertEqual(try joined.faceCount, try holed.faceCount + rim.count)
        XCTAssertLessThan(abs(try area(joined) - (try area(holed) + 2 * Double.pi * 5 * 3)), 0.05)
        // The rim is sewn all the way round: every edge on the hole's circle borders the sheet and the flange.
        let onRim = try joined.edgeRows.filter { e in
            e.segments.allSatisfy { abs(hypot($0.start.x - 1, $0.start.y + 2) - 5) < 1e-3 && abs($0.start.z) < 1e-6 }
        }
        XCTAssertFalse(onRim.isEmpty)
        for e in onRim { XCTAssertEqual(e.faces.sorted(), [0, 1], "\(e)") }
    }

    func testALinerRunsAHoleDownToATiltedFloor() throws {
        let (holed, rim) = try holedSheet()
        // The floor z = -7 + 0.1 x, wide enough to catch every point: the wall is 7 - 0.1 x deep,
        // 6.9 on average round a hole centred at x = 1.
        let floor = try Solid.edgeSurface([line(P(-20, -20, -9), P(20, -20, -5)), line(P(20, -20, -5), P(20, 20, -5)),
                                           line(P(20, 20, -5), P(-20, 20, -9)), line(P(-20, 20, -9), P(-20, -20, -9))])
        let wall = try holed.extrudeTo(rim, direction: P(0, 0, -1), target: floor, tolerance: 1e-3, join: false)
        XCTAssertEqual(try wall.faceCount, rim.count)
        XCTAssertLessThanOrEqual(try XCTUnwrap(wall.sheetError), 1e-3)
        XCTAssertLessThan(abs(try area(wall) - 2 * Double.pi * 5 * 6.9), 0.05)
        let (lo, hi) = try wall.bounds
        let deepest: Double = -7.0 + 0.1 * (1.0 - 5.0)
        XCTAssertLessThan(abs(lo.z - deepest), 1e-2)
        XCTAssertLessThan(abs(hi.z), 1e-6)
        let joined = try holed.extrudeTo(rim, direction: P(0, 0, -1), target: floor)
        XCTAssertEqual(try joined.faceCount, try holed.faceCount + rim.count)
        XCTAssertTrue(try joined.stepText().contains("SURFACE_OF_LINEAR_EXTRUSION"))
    }

    func testFlangeAndExtrudeToRefuseByName() throws {
        let (holed, rim) = try holedSheet()
        let under = try line(P(0, 0, 0), P(0, -3, 0))
        func check(_ message: String?, _ prefix: String, _ contains: String = "") {
            XCTAssertTrue(message?.hasPrefix(prefix) == true && (contains.isEmpty || message!.contains(contains)), message ?? "did not throw")
        }
        check(refusal { _ = try holed.flange(rim, section: line(P(1, 0, 0), P(1, -3, 0))) }, "flange: the section starts at")
        check(refusal { _ = try holed.flange([Int](), section: under) }, "flange: no edges given")
        check(refusal { _ = try holed.flange([999], section: under) }, "flange: no edge 999")
        check(refusal { _ = try Solid.cuboid(10, 10, 10).flange([0], section: under) }, "flange: edge 0 borders 2 faces")
        let floor = try rectSheet(P(0, 0, -7), P(1, 0, 0), P(0, 1, 0), 40, 40)
        check(refusal { _ = try holed.extrudeTo(rim, direction: P(0, 0, 1), target: floor) }, "extrude_to: edge ", "misses the target")
        check(refusal { _ = try holed.extrudeTo(rim, direction: P(0, 0, 0), target: floor) }, "extrude_to: the direction has no length")
    }

    func testContinuityMatchAndBlend() throws {
        let a = try Solid.loftCurves([line(P(-1, 0, 0), P(0, 0, 0)), line(P(-1, 1, 0), P(0, 1, 0))], degree: 1)
        let b = try Solid.loftCurves([line(P(0, 0, 0), P(0, 0, 1)), line(P(0, 1, 0), P(0, 1, 1))], degree: 1)
        var r = try a.continuity("u1", b, "u0", samples: 32)
        XCTAssertLessThanOrEqual(r.gap, 1e-12)
        XCTAssertLessThanOrEqual(abs(r.angle - Double.pi / 2), 1e-9)
        XCTAssertGreaterThanOrEqual(r.samples, 33)
        let m = try a.match("u1", b, "u0", level: 1)
        r = try m.continuity("u1", b, "u0")
        XCTAssertLessThanOrEqual(r.gap, 1e-10)
        XCTAssertLessThanOrEqual(r.angle, 1e-8)
        let blend = try Solid.blendSides(a, "u0", b, "u1", level: 2)
        r = try blend.continuity("v0", a, "u0")
        XCTAssertLessThanOrEqual(r.gap, 1e-10)
        XCTAssertLessThanOrEqual(r.angle, 1e-8)
        XCTAssertLessThanOrEqual(r.curvature, 1e-6)
        XCTAssertEqual(refusal { _ = try a.continuity("w2", b, "u0") }, "a side is 'u0', 'u1', 'v0' or 'v1', not 'w2'")
        XCTAssertEqual(refusal { _ = try a.match("u1", b, "u0", level: 3) }?.hasPrefix("match_side: "), true)
    }

    /// The positions a continuity reports, apart from each other and from the figures they go with.
    func testContinuityReadsEveryFieldInItsPlace() throws {
        let a = try Solid.loftCurves([line(P(-1, 0, 0), P(0, 0, 0)), line(P(-1, 1, 0), P(0, 1, 0))], degree: 1)
        let b = try Solid.loftCurves([line(P(0, 0, 0), P(0, 0, 1)), line(P(0, 1, 0), P(0, 1, 1))], degree: 1)
        let r = try a.continuity("u1", b, "u0", samples: 32)
        // The sides are the line x = 0, z = 0, y in 0...1: every position is on it.
        for at in [r.gapAt, r.angleAt, r.curvatureAt] {
            XCTAssertLessThan(abs(at.x), 1e-9)
            XCTAssertLessThan(abs(at.z), 1e-9)
            XCTAssertTrue(at.y > -1e-9 && at.y < 1 + 1e-9)
        }
        // The angle was found where the worst normal angle is: a right angle everywhere, so any
        // sample; the gap is zero everywhere. Pin the figures to their own names.
        XCTAssertLessThan(r.gap, 1e-12)
        XCTAssertGreaterThan(r.angle, 1.5)
        XCTAssertTrue(r.description.hasPrefix("Continuity(gap="))
    }

    /// Each figure is read with its own position: a gap that grows along the side, and a normal
    /// angle that tilts, are found at different places.
    func testContinuityPositionsBelongToTheirFigures() throws {
        let a = try Solid.loftCurves([line(P(-1, 0, 0), P(0, 0, 0)), line(P(-1, 1, 0), P(0, 1, 0))], degree: 1)
        let b = try Solid.loftCurves([line(P(0, 0, 0), P(0, 0, 1)), line(P(0, 1, 0.2), P(0, 1, 1.2))], degree: 1)
        let r = try a.continuity("u1", b, "u0", samples: 32)
        // The gap opens to a fifth by the far end; the right angle is first found at the near one.
        XCTAssertTrue(r.gap > 0.19 && r.gap <= 0.2 + 1e-9, "\(r)")
        XCTAssertGreaterThan(r.gapAt.y, 0.99, "\(r)")
        XCTAssertLessThan(r.angleAt.y, 0.01, "\(r)")
        XCTAssertLessThan(abs(r.angle - Double.pi / 2), 1e-9, "\(r)")
        XCTAssertLessThan(r.curvature, 1e-9, "\(r)")
        XCTAssertEqual(r.samples, 33, "\(r)")
    }

    func testNSidedPatchFillsAPentagonOfStrips() throws {
        // Five flat strips round a pentagon in z = 0, each lofted from a side outward: the hole's
        // side is each loft's "v0".
        let corners = (0..<5).map { k -> P in
            let a = 2 * Double.pi * Double(k) / 5 + 0.1 * sin(3 * Double(k))
            return P(cos(a), sin(a), 0)
        }
        func out(_ p: P) -> P { P(1.6 * p.x, 1.6 * p.y, 0) }
        let strips = try (0..<5).map { i in
            try Solid.loftCurves([line(corners[i], corners[(i + 1) % 5]), line(out(corners[i]), out(corners[(i + 1) % 5]))], degree: 1)
        }
        let edge = try line(corners[3], corners[4])
        let boundaries: [PatchBoundary] = [
            .side(strips[0], "v0"), .side(strips[1], "v0", level: 1), .side(strips[2], "v0", from: 1, to: 0),
            .curve(edge), .side(strips[4], "v0", level: 2, face: 0),
        ]
        let fill = try Solid.nSidedPatch(boundaries, tolerance: 1e-6)
        let r = try XCTUnwrap(fill.patchReport)
        XCTAssertEqual(try fill.faceCount, 5, "\(r)")
        XCTAssertEqual(r.faces, 5, "\(r)")
        XCTAssertLessThanOrEqual(r.boundary.gap, 1e-9, "\(r)")
        XCTAssertLessThanOrEqual(r.boundary.angle, 1e-6, "\(r)")
        XCTAssertLessThanOrEqual(r.internal.angle, 1e-6, "\(r)")
        XCTAssertLessThanOrEqual(r.cornerAngle, 1e-9, "\(r)")
        // Face 0 meets strip 0's second half along its v0 side, face 4 the first half along u1.
        for (face, side) in [(0, "v0"), (4, "u1")] {
            let k = try fill.continuity(side, strips[0], "v0", face: face)
            XCTAssertLessThanOrEqual(k.gap, 1e-9, "face \(face): \(k)")
            XCTAssertLessThanOrEqual(k.angle, 1e-6, "face \(face): \(k)")
        }
        // Into the ring: watertight round the hole but where the curve stood in for strip 3.
        let (_, report) = try Solid.joinSheets(Array(strips[..<3]) + [strips[4], fill], tolerance: 1e-6)
        // Naked: the four strips' outer sides, the two radial sides beside the gap, the curve's two halves.
        XCTAssertEqual(report.refused, 0, "\(report)")
        XCTAssertEqual(report.nakedAfter, 4 + 2 + 2, "\(report)")
        XCTAssertEqual(refusal { _ = try Solid.nSidedPatch(Array(boundaries[..<2])) }?.hasPrefix("n_sided_patch: "), true)
        // Every boundary a sheet's side: the curve's place taken by strip 3, the same five faces.
        let whole = try Solid.nSidedPatch(strips.map { .side($0, "v0") }, tolerance: 1e-6)
        XCTAssertEqual(try whole.faceCount, 5)
        XCTAssertLessThanOrEqual(try XCTUnwrap(whole.patchReport).boundary.angle, 1e-6)
        XCTAssertGreaterThan(try XCTUnwrap(whole.patchReport).boundary.samples, 0)
        // A level of 3 on one side of an otherwise good ring is the level's refusal, not the ring's.
        var ring: [PatchBoundary] = strips.map { .side($0, "v0") }
        ring[1] = .side(strips[1], "v0", level: 3)
        let badLevel = try XCTUnwrap(refusal { _ = try Solid.nSidedPatch(ring, tolerance: 1e-6) })
        XCTAssertTrue(badLevel.hasPrefix("n_sided_patch: "), badLevel)
        XCTAssertEqual(refusal { _ = try Solid.nSidedPatch(Array(repeating: .side(strips[0], "x"), count: 3)) },
                       "a side is 'u0', 'u1', 'v0' or 'v1', not 'x'")
    }

    /// The pentagon of strips `testNSidedPatchFillsAPentagonOfStrips` fills.
    private func pentagonStrips() throws -> [Solid] {
        let corners = (0..<5).map { k -> P in
            let a = 2 * Double.pi * Double(k) / 5 + 0.1 * sin(3 * Double(k))
            return P(cos(a), sin(a), 0)
        }
        func out(_ p: P) -> P { P(1.6 * p.x, 1.6 * p.y, 0) }
        return try (0..<5).map { i in
            try Solid.loftCurves([line(corners[i], corners[(i + 1) % 5]), line(out(corners[i]), out(corners[(i + 1) % 5]))], degree: 1)
        }
    }

    private func faceOfKind(_ solid: Solid, _ kind: String) throws -> Int {
        try XCTUnwrap((0..<(try solid.faceCount)).first { (try? solid.faceKind($0)) == kind }, kind)
    }

    /// `r` about the z axis at height `z`, `sweep` radians from +x: 25 points through.
    private func arc(_ r: Double, _ z: Double, _ sweep: Double) throws -> NurbsCurve {
        try NurbsCurve.through((0...24).map { i -> P in
            let a = sweep * Double(i) / 24
            return P(r * cos(a), r * sin(a), z)
        })
    }

    func testNSidedPatchGuidedPassesThroughAPointAndACurve() throws {
        let boundaries: [PatchBoundary] = try pentagonStrips().map { .side($0, "v0", level: 1) }
        let top = P(0, 0, 0.2)
        let fill = try Solid.nSidedPatchGuided(boundaries, points: [top], tolerance: 1e-6)
        let r = try XCTUnwrap(fill.patchReport)
        XCTAssertEqual(try fill.faceCount, 5, "\(r)")
        XCTAssertEqual(r.faces, 5, "\(r)")
        XCTAssertLessThan(r.guides, 1e-3, "\(r)")
        XCTAssertLessThan(r.boundary.angle, 0.1 * Double.pi / 180, "\(r)")
        let nearest = try (0..<5).map { try fill.pointsDeviation($0, [top], tolerance: 1e-3).max }.min()!
        XCTAssertLessThan(nearest, 1e-3)
        let guide = try NurbsCurve.through([P(-0.5, -0.1, 0.05), P(0, 0, 0.2), P(0.5, 0.1, 0.05)], degree: 2)
        let fill2 = try Solid.nSidedPatchGuided(boundaries, guides: [guide], tolerance: 1e-6)
        XCTAssertLessThan(try XCTUnwrap(fill2.patchReport).guides, 1e-3)
        // No guides: the plain patch, its report's `guides` 0.
        XCTAssertEqual(try XCTUnwrap(Solid.nSidedPatchGuided(boundaries, tolerance: 1e-6).patchReport).guides, 0)
        XCTAssertEqual(try XCTUnwrap(Solid.nSidedPatch(boundaries, tolerance: 1e-6).patchReport).guides, 0)
        let bad = try XCTUnwrap(refusal { _ = try Solid.nSidedPatchGuided(boundaries, points: [P(.nan, 0, 0)], tolerance: 1e-6) })
        XCTAssertTrue(bad.hasPrefix("n_sided_patch_guided: "), bad)
    }

    func testALoftMatchedToASphereMeetsItAtG2() throws {
        let ball = try Solid.sphere(50)
        let face = try faceOfKind(ball, "sphere")
        let lat = Double.pi / 6, sweep = 2 * Double.pi / 3
        let sections = try [arc(50 * cos(lat), 50 * sin(lat), sweep), arc(28, 62, sweep), arc(16, 85, sweep)]
        for level in [1, 2] {
            let sheet = try Solid.loftMatched(sections, start: FaceMatch(ball, face: face, level: level))
            let report = try XCTUnwrap(sheet.matchReport)
            XCTAssertEqual(report.count, 2)
            let (start, end) = (report[0], report[1])
            XCTAssertLessThan(start.gap, 0.01, "\(start)")
            XCTAssertLessThan(start.angle, 0.1 * Double.pi / 180, "\(start)")
            if level == 2 { XCTAssertLessThan(start.curvature, 0.1 / 50, "\(start)") }
            XCTAssertEqual(end.samples, 0, "\(end)")
            XCTAssertEqual(end.gap, 0, "\(end)")
        }
        let free = try Solid.loftMatched(sections)
        XCTAssertTrue(try XCTUnwrap(free.matchReport).allSatisfy { $0.samples == 0 })
        let bad = try XCTUnwrap(refusal { _ = try Solid.loftMatched(sections, start: FaceMatch(ball, face: 99)) })
        XCTAssertTrue(bad.hasPrefix("loft_matched: "), bad)
    }

    func testANetworkMatchedToACylinderMeetsIt() throws {
        let r = 40.0
        let can = try Solid.cylinder(r, 100)
        let face = try faceOfKind(can, "cylinder")
        func x(_ y: Double) -> Double { (r * r - y * y).squareRoot() }
        let heights = [10.0, 50, 90]
        let vCurves = try heights.map { h in try NurbsCurve.through((0...8).map { i in P(x(25 * Double(i) / 8), 25 * Double(i) / 8, h) }) }
        let uCurves = try [0.0, 12.5, 25].map { y in try NurbsCurve.through(heights.map { P(x(y), y, $0) }, degree: 2) }
        let sheet = try Solid.networkSurfaceMatched(uCurves, vCurves, sides: [FaceMatch(can, face: face, level: 2)], tolerance: 1e-6)
        let report = try XCTUnwrap(sheet.matchReport)
        XCTAssertEqual(report.count, 4)
        XCTAssertLessThan(report[0].gap, 0.01, "\(report[0])")
        XCTAssertLessThan(report[0].angle, 0.1 * Double.pi / 180, "\(report[0])")
        XCTAssertLessThan(report[0].curvature, 0.1 / r, "\(report[0])")
        XCTAssertTrue(report[1...].allSatisfy { $0.samples == 0 })
        XCTAssertLessThan(try XCTUnwrap(sheet.sheetError), 0.01)
        XCTAssertEqual(refusal { _ = try Solid.networkSurfaceMatched(uCurves, vCurves, sides: Array(repeating: nil, count: 5)) }?
            .hasPrefix("network_surface_matched: at most four"), true)
    }

    func testFaceCurvatureIsExactOnATorusAndACylinder() throws {
        let (big, small) = (40.0, 10.0)
        let ring = try Solid.torus(big, small)
        let face = try faceOfKind(ring, "torus")
        let outer = try ring.faceCurvatureAt(face, P(60, 0, 0))
        XCTAssertLessThan(abs(outer.max - 1 / small), 1e-9, "\(outer)")
        XCTAssertLessThan(abs(outer.min - 1 / (big + small)), 1e-9, "\(outer)")
        XCTAssertLessThan(abs(outer.gaussian - 1 / (small * (big + small))), 1e-12, "\(outer)")
        XCTAssertLessThan(abs(outer.normal.x - 1), 1e-9, "\(outer)")
        let inner = try ring.faceCurvatureAt(face, P(0, 25, 0))
        XCTAssertLessThan(abs(inner.min + 1 / (big - small)), 1e-9, "\(inner)")
        XCTAssertLessThan(inner.gaussian, 0, "\(inner)")
        let m = try ring.faceCurvatureMap(face, samples: 48)
        XCTAssertGreaterThan(m.samples, 1000, "\(m)")
        XCTAssertLessThan(abs(m.max.min - 1 / small), 1e-9, "\(m)")
        XCTAssertLessThan(abs(m.max.max - 1 / small), 1e-9, "\(m)")
        XCTAssertLessThan(abs(m.radius - small), 1e-9, "\(m)")
        XCTAssertTrue(m.gaussian.min < 0 && 0 < m.gaussian.max, "\(m)")
        // A cylinder r = 10: one principal curvature 1/10, the other 0, the nearest point on the wall.
        let can = try Solid.cylinder(10, 30)
        let wall = try faceOfKind(can, "cylinder")
        let c = try can.faceCurvatureAt(wall, P(20, 0, 12))
        XCTAssertLessThan(abs(c.max - 0.1), 1e-9, "\(c)")
        XCTAssertLessThan(abs(c.min), 1e-9, "\(c)")
        XCTAssertLessThan(abs(c.mean - 0.05), 1e-9, "\(c)")
        XCTAssertLessThan(abs(c.point.x - 10), 1e-9, "\(c)")
        let cm = try can.faceCurvatureMap(wall, samples: 0)
        XCTAssertLessThan(abs(cm.max.min - 0.1), 1e-9, "\(cm)")
        XCTAssertLessThan(abs(cm.max.max - 0.1), 1e-9, "\(cm)")
        XCTAssertLessThan(abs(cm.radius - 10), 1e-9, "\(cm)")
        let bad = try XCTUnwrap(refusal { _ = try ring.faceCurvatureAt(99, P(0, 0, 0)) })
        XCTAssertTrue(bad.hasPrefix("face_curvature_at: "), bad)
    }

    func testFaceSlopeDeviationAndTangentPlaneOnACylinder() throws {
        let r = 10.0
        let can = try Solid.cylinder(r, 30)
        let wall = try faceOfKind(can, "cylinder")
        let s = try can.faceSlope(wall, P(0, 0, 1), samples: 8)
        XCTAssertLessThan(abs(s.angle.min - Double.pi / 2), 1e-9, "\(s)")
        XCTAssertLessThan(abs(s.angle.max - Double.pi / 2), 1e-9, "\(s)")
        XCTAssertGreaterThan(s.samples, 0, "\(s)")
        let d = try can.pointsDeviation(wall, [P(r + 0.5, 0, 5), P(0, r - 0.5, 10)], tolerance: 0.1)
        XCTAssertEqual(d.count, 2, "\(d)")
        XCTAssertEqual(d.within, 0, "\(d)")
        XCTAssertLessThan(abs(d.high - 0.5), 1e-9, "\(d)")
        XCTAssertLessThan(abs(d.low + 0.5), 1e-9, "\(d)")
        let wider = try Solid.cylinder(r + 0.25, 30)
        let g = try can.facesDeviation(wall, wider, try faceOfKind(wider, "cylinder"), samples: 8)
        XCTAssertLessThan(abs(g.max - 0.25), 1e-9, "\(g)")
        XCTAssertLessThan(abs(g.high + 0.25), 1e-9, "\(g)")
        XCTAssertLessThan(g.angle, 1e-9, "\(g)")
        let planes = try can.edgeRows.compactMap { try? can.faceTangentPlaneAtEdge(wall, $0, t: 0.5) }
        let p = try XCTUnwrap(planes.first, "a rim of the wall")
        XCTAssertLessThan(abs(p.normal.z), 1e-9, "\(p)")
        XCTAssertLessThan(abs(p.tangent.z), 1e-9, "\(p)")
        XCTAssertLessThan(abs(abs(p.inward.z) - 1), 1e-9, "\(p)")
        XCTAssertEqual(refusal { _ = try can.faceSlope(wall, P(0, 0, 0)) }?.hasPrefix("face_slope: "), true)
        XCTAssertEqual(refusal { _ = try can.pointsDeviation(wall, []) }?.hasPrefix("points_deviation: "), true)
    }

    func testCurvatureRateAndAG3Blend() throws {
        // y = x^2 as a Bezier: dk/ds at t = 0.75 (x = 0.5) is -24x / (1 + 4x^2)^3 = -1.5.
        let parabola = try NurbsCurve([P(-1, 1, 0), P(0, -1, 0), P(1, 1, 0)], degree: 2)
        XCTAssertLessThan(abs(try parabola.curvatureDerivative(0.75) + 1.5), 1e-9)
        let a = try NurbsCurve.through([P(0, 0, 0), P(2, 0.5, 0.2), P(4, 1.5, 1.0), P(5, 3, 2)])
        let b = try NurbsCurve.through([P(9, 6, 1), P(9.5, 8, 0), P(11, 9, -1.5), P(13, 9.5, -1)])
        let g = try NurbsCurve.blend(a, true, b, false, continuity: 3)
        XCTAssertEqual(g.degree, 7)
        let da = try a.curvatureDerivative(a.domain.hi), dg = try g.curvatureDerivative(g.domain.lo)
        XCTAssertLessThan(abs(da - dg), 1e-9 * max(abs(da), 1e-6), "\(da) \(dg)")
        let ta = try a.torsion(a.domain.hi)
        XCTAssertLessThan(abs(ta - (try g.torsion(g.domain.lo))), 1e-9 * max(abs(ta), 1e-6))
        let bad = try XCTUnwrap(refusal { _ = try a.curvatureDerivative(99) })
        XCTAssertTrue(bad.hasPrefix("nurbs_curve_curvature_derivative: "), bad)
    }

    func testFilletSurfacesRollsABallBetweenTwoSheets() throws {
        let floor = try Solid.loftCurves([line(P(0, 0, 0), P(4, 0, 0)), line(P(0, 3, 0), P(4, 3, 0))], degree: 1)
        let wall = try Solid.loftCurves([line(P(0, 0, 0), P(0, 3, 0)), line(P(0, 0, 4), P(0, 3, 4))], degree: 1)
        var found: (sheet: Solid, railA: NurbsCurve, railB: NurbsCurve)?
        for (fa, fb) in [(false, false), (true, false), (false, true), (true, true)] {
            guard let got = try? Solid.filletSurfaces(floor, wall, 1.0, flipA: fa, flipB: fb, tolerance: 1e-4) else { continue }
            let p = try got.railA.point(got.railA.domain.lo)
            if p.x > 0 && abs(p.z) <= 1e-9 {
                found = got
                break
            }
        }
        let (sheet, ra, rb) = try XCTUnwrap(found)
        XCTAssertEqual(try sheet.faceCount, 1)
        XCTAssertTrue(try XCTUnwrap(sheet.sheetError) >= 0 && sheet.sheetError! <= 1e-4)
        XCTAssertLessThanOrEqual(abs(try ra.point(ra.domain.lo).x - 1.0), 1e-4)
        XCTAssertLessThanOrEqual(abs(try rb.point(rb.domain.lo).z - 1.0), 1e-4)
        // The rails are the caller's: they outlive the sheets they were made on.
        sheet.close()
        floor.close()
        wall.close()
        XCTAssertLessThanOrEqual(abs(try ra.point(ra.domain.lo).x - 1.0), 1e-4)
        XCTAssertLessThanOrEqual(abs(try rb.point(rb.domain.lo).z - 1.0), 1e-4)
        XCTAssertGreaterThan(try ra.length().length, 1)
        let floor2 = try Solid.loftCurves([line(P(0, 0, 0), P(4, 0, 0)), line(P(0, 3, 0), P(4, 3, 0))], degree: 1)
        let wall2 = try Solid.loftCurves([line(P(0, 0, 0), P(0, 3, 0)), line(P(0, 0, 4), P(0, 3, 4))], degree: 1)
        XCTAssertEqual(refusal { _ = try Solid.filletSurfaces(floor2, wall2, 0.0) }?.hasPrefix("fillet_surfaces: "), true)
    }

    /// Python's "face blend rolls across a set along a law" and "blends labelled and made again in
    /// the other order": a floor of two patches (x -2 to 1.25 and 1.25 to 4, y 0 to 10) joined
    /// into one body and a wall x = 0 (z -2 to 4); then two apart rounds (3 and 1) on a 30x20x12
    /// block labelled and made again in the other order.
    func testFaceBlendsRollAcrossASetAndBlendsAreLabelledAndReordered() throws {
        let halves = try [(-2.0, 1.25), (1.25, 4.0)].map { x0, x1 in
            try Solid.loftCurves([line(P(x0, 0, 0), P(x0, 10, 0)), line(P(x1, 0, 0), P(x1, 10, 0))], degree: 1)
        }
        let (floor, report) = try Solid.joinSheets(halves, tolerance: 1e-6)
        XCTAssertEqual(report.sewn, 1)
        let wall = try Solid.loftCurves([line(P(0, 0, -2), P(0, 10, -2)), line(P(0, 0, 4), P(0, 10, 4))], degree: 1)
        var found: (Bool, Bool)?
        for (fa, fb) in [(false, false), (true, false), (false, true), (true, true)] {
            guard let got = try? Solid.faceBlend(floor, [0, 1], wall, [0], 1.0, flipA: fa, flipB: fb, tolerance: 1e-3) else { continue }
            if try got.railA.point(got.railA.domain.lo).x > 0 && got.railB.point(got.railB.domain.lo).z > 0 {
                found = (fa, fb)
                break
            }
        }
        let (fa, fb) = try XCTUnwrap(found)
        // A radius from 1 to 1.5: the rail on the floor runs 1 to 1.5 from the wall, past the patches' seam at 1.25.
        let law = try Solid.faceBlend(floor, [0, 1], wall, [0], law: [(0, 1), (1, 1.5)], flipA: fa, flipB: fb, tolerance: 1e-3)
        let xs = try [law.railA.domain.lo, law.railA.domain.hi].map { try law.railA.point($0).x }.sorted()
        XCTAssertEqual(xs[0], 1.0, accuracy: 1e-3)
        XCTAssertEqual(xs[1], 1.5, accuracy: 1e-3)
        let e = try XCTUnwrap(law.sheet.sheetError)
        XCTAssertTrue(e >= 0 && e <= 1e-3, "\(e)")
        // A hold line on the floor at x = 1.5 sets the radius: 1.5.
        let hold = try line(P(1.5, 1, 0), P(1.5, 9, 0))
        let held = try Solid.holdLineBlend(floor, [0, 1], hold, wall, [0], flipA: fa, flipB: fb, tolerance: 1e-3)
        for t in try [held.railB.domain.lo, held.railB.domain.hi] { XCTAssertEqual(try held.railB.point(t).z, 1.5, accuracy: 1e-3) }
        // The styled blend between two hold lines leaves each face along it.
        let other = try line(P(0, 1, 1.5), P(0, 9, 1.5))
        XCTAssertEqual(try Solid.styledBlend(floor, [0, 1], hold, wall, [0], other, level: 2).faceCount, 1)
        XCTAssertEqual(refusal { _ = try Solid.styledBlend(floor, [0, 1], hold, wall, [0], other, level: 3) }?.hasPrefix("styled_blend: "), true)
        XCTAssertEqual(refusal { _ = try Solid.faceBlend(floor, [0, 1], wall, [0], law: [(0, 1), (0, 2)]) }?.hasPrefix("face_blend: "), true)

        // Two apart rounds labelled, then made again in the other order.
        func lineEdge(_ solid: Solid, _ position: P, _ direction: P) throws -> Int {
            for e in 0..<(try solid.edgeRows.count) {
                guard let ax = try? solid.axisOfEdge(e) else { continue }
                let on = (0..<3).allSatisfy { position[$0].isNaN || abs(ax.position[$0] - position[$0]) < 1e-9 }
                let d = ax.direction
                if on && abs(abs(d.x * direction.x + d.y * direction.y + d.z * direction.z) - 1) < 1e-9 { return e }
            }
            XCTFail("no such edge")
            return -1
        }
        let nan = Double.nan
        let block = try Solid.cuboid(30, 20, 12)
        let rounded = try block.fillet([lineEdge(block, P(nan, -10, 6), P(1, 0, 0))], 3)
        let two = try rounded.fillet([lineEdge(rounded, P(nan, 10, -6), P(1, 0, 0))], 1)
        var rounds: [Int] = []
        for f in 0..<(try two.faceCount) where try two.faceKind(f) == "cylinder" { rounds.append(f) }
        XCTAssertEqual(rounds.count, 2)
        let labelled = try two.labelBlends()
        XCTAssertEqual(try rounds.map { try labelled.faceAttribute($0, "blend") }, ["round", "round"])
        let sizes = try rounds.map { try Double(XCTUnwrap(labelled.faceAttribute($0, "blend_size")))! }.sorted()
        XCTAssertEqual(sizes[0], 1, accuracy: 1e-9)
        XCTAssertEqual(sizes[1], 3, accuracy: 1e-9)
        for f in 0..<(try two.faceCount) where !rounds.contains(f) { XCTAssertNil(try labelled.faceAttribute(f, "blend")) }
        XCTAssertNil(try two.labelBlends([.chamfer]).faceAttribute(rounds[0], "blend"))
        XCTAssertNil(try two.labelBlends([.notch]).faceAttribute(rounds[0], "blend"))
        XCTAssertEqual(refusal { _ = try two.labelBlends([.hole]) }?.hasPrefix("label_blends: "), true)
        // The notch kind: the C ABI's bit 32, and detectFeatures takes it.
        XCTAssertEqual(FeatureKind.notch.rawValue, 32)
        XCTAssertEqual(FeatureKind(rawValue: 32), .notch)
        XCTAssertTrue(try two.detectFeatures([.notch]).isEmpty)
        let swapped = try two.reorderBlends(rounds[0], rounds[1])
        XCTAssertTrue(try swapped.isWatertight())
        XCTAssertEqual(try swapped.faceCount, try two.faceCount)
        let m0: Mass = try two.mass(), m1: Mass = try swapped.mass()
        let v0 = m0.volume, v1 = m1.volume
        XCTAssertEqual(v1, v0, accuracy: 1e-9 * v0)
        XCTAssertEqual(refusal { _ = try two.reorderBlends(rounds[0], rounds[0]) }?.hasPrefix("reorder_blends: "), true)
    }

    func testFilletRoundsASplineEdgeAtAConstantAndAVaryingRadius() throws {
        let shell = try fenderAndDoor()
        let crease = try shell.edgeRows.filter { $0.faces.count == 2 }
        XCTAssertEqual(crease.count, 1)
        XCTAssertEqual(crease[0].kind, "nurbs")
        let constant = try shell.fillet(crease, 12.0, tolerance: 1e-3)
        let varying = try shell.fillet(crease, 8.0, tolerance: 1e-3, radiusEnd: 20.0)
        XCTAssertEqual(try constant.faceCount, 3)
        XCTAssertEqual(try varying.faceCount, 3)
        // The fillet cuts the corner off: less area than the sharp shell, and more taken by the
        // larger ball on average (8 to 20 against 12 all along).
        let areaVarying = try area(varying, 1e-6), areaConstant = try area(constant, 1e-6), areaShell = try area(shell, 1e-6)
        XCTAssertLessThan(areaVarying, areaConstant)
        XCTAssertLessThan(areaConstant, areaShell)
        // radius_end equal to radius is the constant fillet.
        let same = try shell.fillet(crease, 12.0, tolerance: 1e-3, radiusEnd: 12.0)
        XCTAssertEqual(try same.faceCount, 3)
        XCTAssertLessThan(abs(try area(same, 1e-6) - areaConstant), 1e-6 * areaConstant)
        // A straight edge takes a varying radius too, on the general rolling ball.
        XCTAssertLessThan(try massOf(Solid.cuboid(10, 10, 10).fillet([0], 1.0, radiusEnd: 2.0), 1e-6).volume, 1000)
    }

    func testFilletLawWithStationsAtTheEndsIsTheVaryingFillet() throws {
        let shell = try fenderAndDoor()
        let crease = try shell.edgeRows.filter { $0.faces.count == 2 }
        let varying = try shell.fillet(crease, 8.0, tolerance: 1e-3, radiusEnd: 20.0)
        let lawed = try shell.filletLaw(crease, [(0.0, 8.0), (1.0, 20.0)], tolerance: 1e-3)
        XCTAssertEqual(try lawed.faceCount, 3)
        XCTAssertLessThan(abs(try area(lawed, 1e-6) - area(varying, 1e-6)), 1e-3)
        // A swell in the middle takes more than 8 all along and less than 20 all along.
        let swell = try area(shell.filletLaw(crease.map { $0.index }, [(0.0, 8.0), (0.5, 20.0), (1.0, 8.0)], tolerance: 1e-3), 1e-6)
        XCTAssertLessThan(swell, try area(shell.fillet(crease, 8.0, tolerance: 1e-3), 1e-6))
        XCTAssertGreaterThan(swell, try area(shell.fillet(crease, 20.0, tolerance: 1e-3), 1e-6))
        let none = try XCTUnwrap(refusal { _ = try shell.filletLaw(crease, [], tolerance: 1e-3) })
        XCTAssertTrue(none.contains("at least one station"), none)
        // A straight edge takes a law on the general rolling ball.
        XCTAssertLessThan(try massOf(Solid.cuboid(10, 10, 10).filletLaw([0], [(0.0, 1.0), (1.0, 2.0)]), 1e-6).volume, 1000)
    }

    func testFilletChordAndFilletAsymmetricRoundABoxEdge() throws {
        let box = try Solid.cuboid(40, 30, 20)
        let edge = try XCTUnwrap(try box.edgeRows.first { $0.kind == "line" && $0.faces.count == 2 })
        let length = try box.edgeLength(edge.index, 1e-9).length
        let quarter = 1 - Double.pi / 4, r = 4 / 2.0.squareRoot()
        let chordMass: Mass = try box.filletChord([edge], 4.0).mass(1e-6)
        let chorded = chordMass.volume
        let wantChord = 24000 - length * r * r * quarter
        XCTAssertLessThanOrEqual(abs(chorded - wantChord), 1e-6 * wantChord)
        let asymMass: Mass = try box.filletAsymmetric([edge.index], edge.faces[0], 6.0, 2.0).mass(1e-6)
        let asym = asymMass.volume
        let wantAsym = 24000 - length * 6 * 2 * quarter
        XCTAssertLessThanOrEqual(abs(asym - wantAsym), 1e-6 * wantAsym)
        let zero = try XCTUnwrap(refusal { _ = try box.filletChord([edge], 0.0) })
        XCTAssertTrue(zero.contains("the chord must be positive"), zero)
        let flat = try XCTUnwrap(refusal { _ = try box.filletAsymmetric([edge], edge.faces[0], 6.0, 0.0) })
        XCTAssertTrue(flat.contains("distances must be positive"), flat)
        // A conic of the quarter circle's rho is the round itself.
        let roundMass: Mass = try box.fillet([edge], 4.0).mass(1e-6)
        let rho = 0.5.squareRoot() / (1 + 0.5.squareRoot())
        let conicMass: Mass = try box.filletShaped([edge], 4.0, shape: .conic, rho: rho, tolerance: 1e-5).mass(1e-6)
        XCTAssertLessThanOrEqual(abs(conicMass.volume - roundMass.volume), 1e-6 * roundMass.volume)
        let past = try XCTUnwrap(refusal { _ = try box.filletShaped([edge], 4.0, shape: .conic, rho: 1.5) })
        XCTAssertTrue(past.contains("rho"), past)
        // Every edge with each corner set back 5; one edge rounded from 5 past its start to 8 short of its end.
        XCTAssertEqual(try box.filletSetback(try box.edgeRows, 2.0, 5.0).faceCount, 66)
        XCTAssertEqual(try box.filletPartial([edge], 2.0, 5.0, 8.0).faceCount, 9)
        // An ellipse 6 by 2 across the right angle; a radius law "2 + 2 s" along the edge.
        let ellipseMass: Mass = try box.filletElliptical([edge], edge.faces[0], 6.0, 2.0).mass(1e-6)
        XCTAssertLessThanOrEqual(abs(ellipseMass.volume - wantAsym), 1e-6 * wantAsym)
        let lawMass: Mass = try box.filletLawExpr([edge], "=2 + 2 * s").mass(1e-6)
        let wantLaw = 24000 - length * quarter * 28 / 3
        // The ball's envelope leans out of the sections by the square of the law's slope: to 1e-5.
        XCTAssertLessThanOrEqual(abs(lawMass.volume - wantLaw), 1e-5 * wantLaw)
        let zeroLaw = try XCTUnwrap(refusal { _ = try box.filletLawExpr([edge], "=2 - 4 * s") })
        XCTAssertTrue(zeroLaw.contains("a radius must be positive"), zeroLaw)
        // A run-out: 2 short of the start and 3 of the end, each over 4 -- the smoothstep's 13/35 there.
        let runMass: Mass = try box.filletRunOut([edge], 2.0, 2.0, 3.0, 4.0, tolerance: 1e-4).mass(1e-6)
        let wantRun = 24000 - quarter * 4 * (length - 13 + 8 * 13 / 35)
        XCTAssertLessThanOrEqual(abs(runMass.volume - wantRun), 1e-6 * wantRun)
        // Chamfers on the edge at y = -15, z = 10: varying 2 to 6, the same by a law, by face offset, a corner, two faces.
        let front = try XCTUnwrap(try box.edgeRows.first { e in
            e.kind == "line" && e.segments.allSatisfy { s in [s.start, s.end].allSatisfy { abs($0.y + 15) < 1e-9 && abs($0.z - 10) < 1e-9 } }
        })
        let varying = try massOf(box.chamferVarying([front], 2.0, 6.0), 1e-6).volume
        let wantVarying = 24000 - 40 * (4 + 12 + 36) / 6.0
        XCTAssertLessThanOrEqual(abs(varying - wantVarying), 1e-4 * wantVarying)
        let law = try massOf(box.chamferLaw([front], [(0.0, 2.0), (1.0, 6.0)]), 1e-6).volume
        XCTAssertLessThanOrEqual(abs(law - varying), 1e-6 * varying)
        let offset = try massOf(box.chamferOffset(try box.edgeRows, 2.0), 1e-6).volume
        let even = try massOf(box.chamfer(try box.edgeRows, 2.0), 1e-6).volume
        XCTAssertLessThanOrEqual(abs(offset - even), 1e-9)
        let corner = try XCTUnwrap(try box.findVertex([20, 15, 10], tolerance: 1e-6))
        let cut = try massOf(box.chamferVertex(corner, [2, 3, 4]), 1e-6).volume
        XCTAssertLessThanOrEqual(abs(cut - 23996), 1e-7)
        let faces = try massOf(box.chamferFaces(front.faces[0], front.faces[1], 6.0, 2.0), 1e-6).volume
        XCTAssertLessThanOrEqual(abs(faces - 23760), 1e-6 * 23760)
    }

    func testFilletFullRoundAndFilletRuleRoundByFaces() throws {
        let rib = try Solid.cuboid(40, 6, 12)
        let top = try rib.faces().planar().facing(.z).one()
        let front = try rib.faces().planar().facing(SIMD3(0, -1, 0)).one()
        let back = try rib.faces().planar().facing(.y).one()
        let roundedMass: Mass = try rib.filletFullRound(front, top, back).mass(1e-6)
        let want = 40.0 * 6 * 12 - 40 * 9 * (2 - Double.pi / 2)
        XCTAssertLessThanOrEqual(abs(roundedMass.volume - want), 1e-3 * want)
        let ribFaces = try rib.faceCount
        let past = try XCTUnwrap(refusal { _ = try rib.filletFullRound(front, ribFaces + 3, back) })
        XCTAssertTrue(past.contains("no such face"), past)
        let body = try Solid.cuboid(40, 30, 5).join(try Solid.cylinder(6, 8).translate(0, 0, 2.5))
        let beforeMass: Mass = try body.mass(1e-6)
        let ridgedMass: Mass = try body.filletRule(Array(0..<(try body.faceCount)), 1.0, rule: .convex, tolerance: 0.05).mass(1e-6)
        XCTAssertLessThan(ridgedMass.volume, beforeMass.volume)
        let valleys = try XCTUnwrap(refusal { _ = try rib.filletRule([0, 1, 2, 3, 4, 5], 1.0, rule: .concave) })
        XCTAssertTrue(valleys.contains("no edge between the faces matches the rule"), valleys)
    }

    func testAWobblyLoftFairedTurnsNoCurvatureOver() throws {
        // Eleven lines across a shallow arch, each lifted or dropped by 0.4 in turn: a loft
        // through them ripples between every pair.
        let lines = try (0..<11).map { k -> NurbsCurve in
            let x = 10.0 * Double(k)
            let z = -0.01 * (x - 50) * (x - 50) + (k % 2 == 0 ? 0.4 : -0.4)
            return try line(P(x, 0, z), P(x, 40, z))
        }
        let loft = try Solid.loftCurves(lines, degree: 3)
        let t = try loft.curvatureTurns(samples: 32)
        XCTAssertEqual(t.samples, 32, "\(t)")
        XCTAssertTrue(t.meanTurns.count > 0 && t.meanPositive + t.meanNegative > 1, "\(t)")
        for a in t.meanTurns {
            XCTAssertLessThan(abs((a.tangent * a.tangent).sum().squareRoot() - 1), 1e-9, "\(a)")
            XCTAssertTrue(a.point.x >= 0 && a.point.x <= 100 && a.point.z > -26 && a.point.z < 1, "\(a)")
        }
        // The lines run along u, the loft's v across them: the end lines kept, held along v.
        let faired = try loft.faired(tolerance: 1.0, keep: [nil, nil, 0, 0], noInflection: "v")
        let e = try XCTUnwrap(faired.sheetError)
        XCTAssertTrue(e >= 0 && e <= 1.05, "\(e)")
        let f = try faired.curvatureTurns(samples: 32)
        XCTAssertTrue(f.meanTurns.isEmpty && f.meanPositive + f.meanNegative == 1, "\(f)")
        let coarse = try loft.faired(tolerance: 1.0, controls: (6, 8), keep: [nil, nil, 0, 0], noInflection: "v")
        XCTAssertLessThanOrEqual(try XCTUnwrap(coarse.sheetError), 1.05)
        XCTAssertTrue(try coarse.curvatureTurns().meanTurns.isEmpty)
        let low = try XCTUnwrap(refusal { _ = try loft.faired(tolerance: 1.0, degree: 2) })
        XCTAssertTrue(low.hasPrefix("surface_faired: ") && low.contains("degree 2"), low)
        let tight = try XCTUnwrap(refusal { _ = try loft.faired(tolerance: 0.01, keep: [nil, nil, 0, 0], noInflection: "v") })
        XCTAssertTrue(tight.hasPrefix("surface_faired: ") && tight.contains("no fair free of inflections"), tight)
        XCTAssertEqual(refusal { _ = try loft.faired(keep: [0, 0]) }, "keep takes 4 levels (u0, u1, v0, v1), not 2")
        XCTAssertEqual(refusal { _ = try loft.faired(noInflection: "w") }, "no_inflection is 'u', 'v', 'uv' or nil, not 'w'")
        let bad = try XCTUnwrap(refusal { _ = try loft.curvatureTurns(face: 7) })
        XCTAssertTrue(bad.hasPrefix("curvature_turns: "), bad)
    }

    func testHighlightKinkRunsStraightAcrossPlanesAndKinksAtAFilletSeam() throws {
        let block = try Solid.cuboid(2, 2, 2)
        let k = try block.highlightKink(0, samples: 16)
        XCTAssertLessThan(k.angle, 1e-9, "\(k)")
        XCTAssertEqual(k.samples, 17)
        let rounded = try block.fillet([0], 0.5)
        var worst = 0.0
        for e in try rounded.edgeRows {
            guard let kink = try? rounded.highlightKink(e) else { continue }   // an edge of one face
            worst = max(worst, kink.angle)
        }
        // Where the fillet's curvature meets a flat face's, the highlight lines break.
        XCTAssertGreaterThan(worst, Double.pi / 4)
        let bad = try XCTUnwrap(refusal { _ = try block.highlightKink(999) })
        XCTAssertTrue(bad.hasPrefix("highlight_kink: "), bad)
    }

    func testTheWrappersOwnRefusalsSpellTheCallsWords() throws {
        let circle = try exactCircle(P(0, 0, 0), 1)
        XCTAssertEqual(refusal { _ = try Solid.sweepRail(line(P(0, 0, 0), P(0, 0, 4)), [circle], frame: "twisty") },
                       "sweep_rail: frame is 'rmf' or 'fixed', not 'twisty'")
        let sheet = try rectSheet(P(0, 0, 0), P(1, 0, 0), P(0, 1, 0), 20, 20)
        XCTAssertEqual(refusal { _ = try sheet.trimByCurve(circle, keep: "x") },
                       "trim_by_curve: keep must be 'outside', 'inside', 'left' or 'right', not 'x'")
        XCTAssertEqual(refusal { _ = try sheet.continuity("x", sheet, "u0") }, "a side is 'u0', 'u1', 'v0' or 'v1', not 'x'")
        XCTAssertEqual(refusal { _ = try sheet.match("u0", sheet, "y") }, "a side is 'u0', 'u1', 'v0' or 'v1', not 'y'")
        XCTAssertEqual(refusal { _ = try Solid.blendSides(sheet, "z", sheet, "u0") }, "a side is 'u0', 'u1', 'v0' or 'v1', not 'z'")
    }

    func testHolesRibsWebsAndPatternsAgainstTheirClosedForms() throws {
        let pi = Double.pi
        // A through hole down the top of a 40 x 30 x 20 block with its corner at the origin.
        let blk = try Solid.cuboid(40, 30, 20).translate(20, 15, 10)
        let (drilled, hr) = try blk.hole(P(10, 15, 20), 4)
        let drilledVolume: Double = 24000 - 80 * pi
        XCTAssertEqual(try massOf(drilled).volume, drilledVolume, accuracy: 1e-6 * drilledVolume)
        XCTAssertEqual(try drilled.faceCount, 7)
        XCTAssertEqual(hr.holes, 1)
        XCTAssertEqual(hr.facesAdded, 1)
        XCTAssertEqual(hr.bottoms.count, 1)
        XCTAssertEqual(hr.bottoms[0], 20, accuracy: 1e-9)
        let holeTool = try blk.holeTool(P(10, 15, 20), 4)
        XCTAssertGreaterThan(try massOf(holeTool).volume, 80 * pi)

        // A 4 x 3 grid of pins cut from a plate: twelve copies, one boolean.
        let plate = try Solid.cuboid(100, 60, 10).translate(50, 30, 5)
        let pin = try Solid.cylinder(3, 30).translate(10, 10, -10)
        let grid = try Pattern.rectangular(P(1, 0, 0), 4, 20, P(0, 1, 0), 3, 20)
        XCTAssertEqual(grid.count, 12)
        let (pierced, pr) = try plate.patternFeature(pin, .cut, grid)
        let piercedVolume: Double = 60000 - 1080 * pi
        XCTAssertEqual(try massOf(pierced).volume, piercedVolume, accuracy: 1e-6 * piercedVolume)
        XCTAssertEqual(pr.instances, 12)
        XCTAssertEqual(pr.booleans, 1)
        XCTAssertEqual(pr.missed, 0)

        // Placements: instance 0 the identity, the next one 10 along x, row-major.
        let row = try Pattern.rectangular(P(1, 0, 0), 3, 10)
        XCTAssertEqual(row.count, 3)
        XCTAssertEqual(row[0].rows, [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1])
        XCTAssertEqual(row[1].rows, [1, 0, 0, 10, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1])
        // Two blocks 8 apart overlap: one join.
        let (two, tr) = try blk.pattern(Array(try Pattern.rectangular(P(1, 0, 0), 2, 8).prefix(2)))
        XCTAssertEqual(tr.instances, 2)
        XCTAssertEqual(tr.booleans, 1)
        let twoVolume: Double = 28800
        XCTAssertEqual(try massOf(two).volume, twoVolume, accuracy: 1e-6 * twoVolume)
        let turn = try Pattern.circular(P(0, 0, 0), P(0, 0, 1), 6)
        XCTAssertEqual(turn.count, 6)
        XCTAssertEqual(turn[1].rows[0], 0.5, accuracy: 1e-12)
        let along = try Pattern.along(line(P(0, 0, 0), P(30, 0, 0)), 4)
        XCTAssertEqual(along.count, 4)
        XCTAssertEqual(along[3].rows[3], 30, accuracy: 1e-9)
        let at5 = try Frame(P(5, 0, 0), P(0, 1, 0), P(0, 0, 1), P(1, 0, 0))   // the YZ plane at x = 5
        let pair = try Pattern.mirror(at5)
        XCTAssertEqual(pair.count, 2)
        XCTAssertEqual(pair[0].rows, Transform.identity.rows)
        let image = pair[1].point(P(7, 1, 2))
        XCTAssertEqual(image.x, 3, accuracy: 1e-12)
        XCTAssertEqual(image.y, 1, accuracy: 1e-12)
        XCTAssertEqual(image.z, 2, accuracy: 1e-12)
        let yz = try Frame(P(0, 0, 0), P(0, 1, 0), P(0, 0, 1), P(1, 0, 0))
        XCTAssertEqual(try Pattern.mirror(yz)[1].rows, try Transform.mirror(yz).rows)
        let flat = try XCTUnwrap(refusal { _ = try Pattern.mirror(raw: [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0]) })
        XCTAssertTrue(flat.hasPrefix("pattern_mirror: the plane's normal is zero"), flat)

        // A rib across the inside corner of an L, in the L's middle plane y = 15.
        let foot = try Solid.cuboid(40, 30, 5).translate(20, 15, 2.5)
        let upright = try Solid.cuboid(5, 30, 40).translate(2.5, 15, 20)
        let l = try foot.join(upright, tolerance: nil)
        let lVolume: Double = 11250
        XCTAssertEqual(try massOf(l).volume, lVolume, accuracy: 1e-6 * lVolume)
        let diag = try line(P(30, 15, 5), P(5, 15, 30))
        let plane = try Frame(P(0, 15, 0), P(1, 0, 0), P(0, 0, 1), P(0, -1, 0))
        let ribbedVolume: Double = 11250 + 1250
        XCTAssertEqual(try massOf(l.rib(diag, plane, 4)).volume, ribbedVolume, accuracy: 1e-6 * ribbedVolume)
        let slabVolume: Double = 1250
        XCTAssertEqual(try massOf(l.ribTool(diag, plane, 4, side: .front)).volume, slabVolume, accuracy: 1e-6 * slabVolume)

        // A revolved rib on a hub: a 30-degree gusset between the flange and the boss (Pappus).
        let hub = try Solid.cylinder(20, 10).join(Solid.cylinder(5, 30), tolerance: nil)
        let flank = try line(P(15, 0, 10), P(5, 0, 25))
        let gusset: Double = 75 * 25 / 3 * Double.pi / 6
        let swungIn = try massOf(hub.ribRevolved(flank, P(0, 0, 0), P(0, 0, 1), Double.pi / 6)).volume - massOf(hub).volume
        XCTAssertEqual(swungIn, gusset, accuracy: 1e-3 * gusset)
        XCTAssertEqual(try massOf(hub.ribRevolvedTool(flank, P(0, 0, 0), P(0, 0, 1), Double.pi / 6)).volume, gusset,
                       accuracy: 1e-3 * gusset)
        XCTAssertEqual(refusal { _ = try hub.ribRevolved(flank, P(0, 0, 0), P(0, 0, 1), 0) }?
            .hasPrefix("rib_revolved: angle 0 is not in (0, 2 pi)"), true)

        // A web across a tray, run down from the rim to the floor.
        let tray = try Solid.cuboid(60, 40, 20).translate(30, 20, 10).cut(Solid.cuboid(56, 36, 18).translate(30, 20, 11))
        let down = try Frame(P(0, 0, 10), P(1, 0, 0), P(0, -1, 0), P(0, 0, -1))
        let alongX = try line(P(10, 20, 10), P(50, 20, 10))
        let webVolume: Double = 1344   // 56 x 3 x 8
        let added = try massOf(tray.web([alongX], down, 3)).volume - massOf(tray).volume
        XCTAssertEqual(added, webVolume, accuracy: 1e-6 * webVolume)
        XCTAssertGreaterThan(try massOf(tray.webTool(alongX, down, 3, depth: 6)).volume, 0)

        XCTAssertEqual(refusal { _ = try blk.hole(P(10, 15, 20), 0) }?.hasPrefix("hole: diameter 0 is not positive and finite"), true)
        XCTAssertEqual(refusal { _ = try Pattern.rectangular(P(1, 0, 0), 0, 10) }?.hasPrefix("pattern_rectangular: count1 is 0"), true)
    }

    func testThreadsTheTableARodATappedHoleAndACosmeticRecord() throws {
        // The literals Python's suite pins (P1's analytic grooves), measured to 1e-4.
        let sizes = try threadSizes()
        XCTAssertEqual(sizes.count, 128)
        XCTAssertEqual(sizes.first?.designation, "M1")
        XCTAssertEqual(sizes[107].designation, "1-1/2-12 UNF")
        XCTAssertEqual(sizes[107].size, "1-1/2")
        XCTAssertEqual(sizes[107].family, .unf)
        let inch: Double = 25.4
        XCTAssertEqual(sizes[107].clearance["medium"] ?? 0, 1.5312 * inch, accuracy: 1e-9)
        XCTAssertEqual(sizes.last?.designation, "R2")
        XCTAssertEqual(sizes.last?.family, .bspt)
        XCTAssertEqual(sizes.last?.clearance, [:])
        XCTAssertEqual(try threadSize("1/2 NPT").family, .npt)
        let m10 = try threadSize("M10")
        XCTAssertEqual(m10.family, .isoMetricCoarse)
        XCTAssertEqual(m10.designation, "M10")
        XCTAssertEqual(m10.size, "M10")
        XCTAssertEqual(m10.major, 10)
        XCTAssertEqual(m10.pitch, 1.5)
        XCTAssertEqual(m10.tapDrill, 8.5)
        XCTAssertEqual(m10.minor, 10 - 1.25 * 3.0.squareRoot() / 2 * 1.5, accuracy: 1e-12)
        XCTAssertEqual(m10.clearance, ["fine": 10.5, "medium": 11, "coarse": 12])
        XCTAssertEqual(try threadSize("1/4-20").designation, "1/4-20 UNC")
        XCTAssertEqual(try threadSize("m10 x 1.25").designation, "M10x1.25")
        XCTAssertEqual(refusal { _ = try threadSize("M7x9") }, "thread_size_find: \"M7x9\" is not a size in the table")

        let rod = try Solid.cylinder(5, 12)
        var cyl = 0
        while try rod.faceKind(cyl) != "cylinder" { cyl += 1 }
        let (threaded, tr) = try rod.thread(cyl, "M10")
        let removed = Double.pi * 25 * 12 - (try massOf(threaded, 1e-4).volume)
        XCTAssertEqual(removed, 160.77942917686894, accuracy: 1e-4 * 160.77942917686894)
        XCTAssertFalse(tr.internal)
        XCTAssertEqual(tr.major, 10)
        XCTAssertEqual(tr.pitch, 1.5)
        XCTAssertEqual(tr.length, 12, accuracy: 1e-9)
        XCTAssertEqual(tr.turns, 10, accuracy: 1e-9)
        XCTAssertEqual(tr.start.z, 0, accuracy: 1e-9)
        XCTAssertEqual(tr.direction.z, 1, accuracy: 1e-9)
        XCTAssertGreaterThan(tr.facesAdded, 0)
        XCTAssertGreaterThan(try massOf(try rod.threadTool(cyl, m10.designation)).volume, 0)

        let blk = try Solid.cuboid(40, 30, 20).translate(20, 15, 10)
        let (tapped, hr) = try blk.hole(P(10, 15, 20), 0, thread: "M8")
        XCTAssertEqual(24000 - (try massOf(tapped, 1e-4).volume), 833.1391195130168, accuracy: 1e-4 * 833.1391195130168)
        XCTAssertEqual(hr.holes, 1)
        XCTAssertEqual(hr.threadDepths.count, 1)
        XCTAssertEqual(hr.threadDepths[0], 20, accuracy: 1e-9)
        let (bare, _) = try blk.hole(P(10, 15, 20), 0, thread: try threadSize("M8").designation, threadModelled: false)
        let recs = try bare.threadRecords()
        XCTAssertEqual(recs.count, 1)
        XCTAssertEqual(recs[0].record.designation, "M8")
        XCTAssertEqual(recs[0].record.major, 8)
        XCTAssertEqual(recs[0].record.pitch, 1.25)
        XCTAssertTrue(recs[0].record.internal)
        XCTAssertFalse(recs[0].record.leftHanded)
        XCTAssertEqual(recs[0].record.length, 20, accuracy: 1e-9)
        XCTAssertGreaterThan(try massOf(try blk.holeTool(P(10, 15, 20), 0, thread: "M8")).volume, 0)
        XCTAssertEqual(refusal { _ = try blk.hole(P(10, 15, 20), 9, thread: "M8") },
                       "hole_threaded: the diameter 9 is not in the thread's band [6.491, 7.188]")

        let marked = try rod.cosmeticThread(cyl, "m10", length: 8, offset: 1, reverse: true, leftHanded: true)
        XCTAssertEqual(try marked.faceCount, try rod.faceCount)
        XCTAssertEqual(try marked.threadRecord(cyl),
                       ThreadRecord(designation: "M10", major: 10, pitch: 1.5, length: 8, offset: 1, internal: false, leftHanded: true, reverse: true))
        XCTAssertEqual(try marked.threadRecords().map { $0.face }, [cyl])
        XCTAssertNil(try rod.threadRecord(cyl))
        XCTAssertEqual(refusal { _ = try rod.threadRecord(3) }, "thread_record: face 3 is not one of the solid's 3")
        XCTAssertEqual(refusal { _ = try rod.thread(cyl) }, "thread: neither a size nor a pitch is given")
        XCTAssertEqual(refusal { _ = try rod.threadTool(cyl, "M10", length: 6, offset: 8) },
                       "thread_tool: offset 8 and length 6 run past the face's length 12")
    }

    /// Python's "sweep along, pipe along and loft along": hand-computed volumes and faces.
    func testSweepAlong() throws {
        let rail = try line(P(0, 0, 0), P(0, 0, 10))
        let square = try NurbsCurve([P(1, 1, 0), P(-1, 1, 0), P(-1, -1, 0), P(1, -1, 0), P(1, 1, 0)], degree: 1,
                                    knots: [0, 0, 0.25, 0.5, 0.75, 1, 1])

        let twisted = try Solid.sweepAlong(rail, [square], options: #"{"twist": 1.5707963267948966}"#)
        XCTAssertEqual(try twisted.faceCount, 3)
        XCTAssertEqual(try massOf(twisted).volume, 40, accuracy: 1e-6 * 40)
        XCTAssertNotNil(twisted.sheetError)
        let scaled = try Solid.sweepAlong(rail, [square], options: #"{"scale": 2}"#, tolerance: 1e-6)
        XCTAssertEqual(try massOf(scaled).volume, 280.0 / 3, accuracy: 1e-6 * (280.0 / 3))
        XCTAssertEqual(try Solid.sweepAlong(rail, [square], options: #"{"solid": false}"#).faceCount, 1)
        let pipe = try Solid.pipeAlong(rail, 1, thickness: 0.25, options: #"{"section": "square"}"#)
        XCTAssertEqual(try pipe.faceCount, 4)
        XCTAssertEqual(try massOf(pipe).volume, 17.5, accuracy: 1e-6 * 17.5)
        let cone = try Solid.loftAlong([square], options: #"{"degree": 1, "end": {"condition": "point", "point": [0, 0, 3]}}"#)
        XCTAssertEqual(try cone.faceCount, 2)
        XCTAssertEqual(cone.sheetError, 0.0)
        XCTAssertEqual(try massOf(cone).volume, 4, accuracy: 1e-6 * 4)

        XCTAssertEqual(refusal { _ = try Solid.sweepAlong(rail, [square], options: #"{"frame": "frenet"}"#) }?.hasPrefix("sweep_along: "), true)
        XCTAssertEqual(refusal { _ = try Solid.pipeAlong(rail, 1, thickness: 1) }?.hasPrefix("pipe_along: "), true)
        XCTAssertEqual(refusal { _ = try Solid.loftAlong([square], options: #"{"closed": true, "end": "normal"}"#) }?
            .hasPrefix("loft_along: "), true)
    }

    /// A sketch re-solved along a path: hand-computed volumes and the station that fails.
    func testVarsweep() throws {
        func rect(_ width: String, _ h: Int) -> String {
            #"{"entities": [{"id": "p0", "point": [0, 0]}, {"id": "p1", "point": [2, 0]}, {"id": "p2", "point": [2, 1]}, {"id": "p3", "point": [0, 1]}, "#
                + #"{"id": "l4", "line": ["p0", "p1"]}, {"id": "l5", "line": ["p1", "p2"]}, {"id": "l6", "line": ["p2", "p3"]}, {"id": "l7", "line": ["p3", "p0"]}], "#
                + #""constraints": [{"kind": "fix", "entity": "p0"}, {"kind": "horizontal", "a": "p0", "b": "p1"}, {"kind": "horizontal", "a": "p3", "b": "p2"}, "#
                + #"{"kind": "vertical", "a": "p1", "b": "p2"}, {"kind": "vertical", "a": "p0", "b": "p3"}, "# + width
                + #"{"kind": "vertical_distance", "a": "p1", "b": "p2", "value": \#(h)}]}"#
        }
        let path = try line(P(0, 0, 0), P(0, 0, 10))
        let grown = try Solid.varsweep(path, rect(#"{"kind": "horizontal_distance", "a": "p0", "b": "p1", "value": "=2 + 2 * s"}, "#, 2),
                                       tolerance: 1e-6)
        XCTAssertEqual(try grown.faceCount, 3)
        XCTAssertEqual(try massOf(grown).volume, 60, accuracy: 1e-6 * 60)
        let guide = try line(P(2, 0, 0), P(4, 0, 10))
        let guided = try Solid.varsweep(path, rect("", 1), guides: [guide], options: #"{"guide_points": ["p1"]}"#, tolerance: 1e-6)
        XCTAssertEqual(try massOf(guided).volume, 30, accuracy: 1e-6 * 30)
        let circle = #"{"entities": [{"id": "p0", "point": [0, 0]}, {"id": "c1", "circle": ["p0", 1]}], "constraints": [{"kind": "fix", "entity": "p0"}, {"kind": "radius", "circle": "c1", "value": "=1 - 2 * s"}]}"#
        XCTAssertEqual(refusal { _ = try Solid.varsweep(path, circle) }?.hasPrefix("varsweep: at s = "), true)
    }
}
