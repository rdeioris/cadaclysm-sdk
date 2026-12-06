// Composite curves and wire projection over the release library: Python's test_cadaclysm_blacksmith.py
// tests -- a chain of three lines walked as one curve, a cylinder's rim piped round, and a line
// projected onto a cube and across a cylinder's wall. The kernel's own correctness is the kernel's
// tests' job.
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

private func dist(_ a: P, _ b: P) -> Double { ((a - b) * (a - b)).sum().squareRoot() }

private func line(_ a: P, _ b: P) throws -> NurbsCurve { try NurbsCurve([a, b], degree: 1) }

final class BlacksmithCompositeCurveTests: XCTestCase {
    func testACompositeCurveWalksAChainAsOneCurve() throws {
        let a = try line(P(0, 0, 0), P(1, 0, 0))
        let b = try line(P(1, 0, 0), P(1, 2, 0))
        let c = try line(P(0, 2, 0), P(1, 2, 0))  // runs into b's end: walked reversed
        let chain = try CompositeCurve([b, c, a], tolerance: 1e-9)
        XCTAssertEqual(chain.count, 3)
        let d = try chain.domain
        XCTAssertEqual(d.lo, 0)
        XCTAssertEqual(d.hi, 3)
        let r = try chain.pieceRange(1)
        XCTAssertEqual(r.lo, 1)
        XCTAssertEqual(r.hi, 2)
        XCTAssertLessThan(dist(try chain.point(0), P(0, 0, 0)), 1e-12)
        XCTAssertLessThan(dist(try chain.point(1.5), P(1, 1, 0)), 1e-12)
        XCTAssertLessThan(dist(try chain.point(3), P(0, 2, 0)), 1e-12)
        XCTAssertFalse(chain.isClosed)
        XCTAssertEqual(try chain.length().length, 4, accuracy: 1e-9)
        let foot = try chain.closestPoint(P(1.5, 1.2, 3))
        XCTAssertEqual(foot.piece, 1, "\(foot)")
        XCTAssertEqual(foot.t, 1.6, accuracy: 1e-9)
        XCTAssertEqual(foot.distance, (0.25 + 9.0).squareRoot(), accuracy: 1e-9)
        XCTAssertLessThan(dist(try chain.derivatives(2.5, 1)[1], P(-1, 0, 0)), 1e-12)
        let joined = try chain.toNurbs()
        XCTAssertLessThan(dist(try joined.point(try joined.domain.hi), P(0, 2, 0)), 1e-12)
        XCTAssertEqual(try chain.pieces.map { $0.degree }, [1, 1, 1])
        let far = try line(P(5, 5, 5), P(6, 5, 5))
        let said = try XCTUnwrap(refusal { _ = try CompositeCurve([a, far], tolerance: 1e-6) })
        XCTAssertTrue(said.contains("composite_curve_new"), said)
    }

    func testACompositeCurveFromARimPipesRoundIt() throws {
        let cyl = try Solid.cylinder(3, 5)
        let rim = try XCTUnwrap(try cyl.edgeRows.first { $0.kind == "circle" }).index
        let ring = try CompositeCurve.fromEdges(cyl, [rim])
        XCTAssertTrue(ring.isClosed)
        XCTAssertEqual(try ring.length().length, 6 * Double.pi, accuracy: 1e-9)
        let path = try SweepPath.alongComposite(ring, tolerance: 1e-6)
        let tube = try Solid.pipe(path, 0.5)
        let mass: Mass = try tube.mass()
        let volume = mass.volume
        XCTAssertEqual(volume, Double.pi * 0.25 * 6 * Double.pi, accuracy: 1e-3 * volume)
    }

    func testAWireProjectsOntoASolidsFaces() throws {
        let cube = try Solid.cuboid(10, 10, 10)
        let wire = try CompositeCurve([try line(P(-10, -2, 20), P(10, 2, 20))])
        let down = try wire.projected(cube, along: P(0, 0, -1), tolerance: 1e-6)
        XCTAssertEqual(down.count, 2)
        for r in down {
            XCTAssertTrue(r.exact && r.error == 0, "exact \(r.exact), error \(r.error)")
            let (lo, hi) = try r.curve.domain
            let p = try r.curve.point(lo), q = try r.curve.point(hi)
            XCTAssertLessThan(dist(P(p.x, p.y, 0), P(-5, -1, 0)), 1e-9, "\(p)")
            XCTAssertLessThan(dist(P(q.x, q.y, 0), P(5, 1, 0)), 1e-9, "\(q)")
        }
        let normal = try wire.projected(cube, maxDistance: 16, tolerance: 1e-6)
        XCTAssertEqual(normal.count, 1)
        if let first = normal.first {
            XCTAssertEqual(try first.curve.point(try first.curve.domain.lo).z, 5, accuracy: 1e-9)
        }
        let cyl = try Solid.cylinder(3, 5)
        let wall = try XCTUnwrap(try (0..<cyl.faceCount).first { try cyl.faceKind($0) == "cylinder" })
        let across = try CompositeCurve([try line(P(-10, 1, 1), P(-10, -1, 4))])
        let hits = try across.projected(cyl, faces: [wall], along: P(1, 0, 0), tolerance: 1e-6)
        XCTAssertEqual(hits.count, 2)
        for r in hits {
            XCTAssertTrue(!r.exact && r.error <= 1e-6 && Int(r.face) == wall, "exact \(r.exact), error \(r.error), face \(r.face)")
            let (lo, hi) = try r.curve.domain
            for k in 0...10 {
                let p = try r.curve.point(lo + (hi - lo) * Double(k) / 10)
                XCTAssertEqual((p.x * p.x + p.y * p.y).squareRoot(), 3, accuracy: 2e-6, "\(p)")
            }
        }
        let both = try XCTUnwrap(refusal { _ = try wire.projected(cube, along: P(0, 0, 1), eye: P(0, 0, 1)) })
        XCTAssertTrue(both.contains("give `along` or `eye`"), both)
        let said = try XCTUnwrap(refusal { _ = try wire.projected(cube, faces: [99], along: P(0, 0, -1)) })
        XCTAssertTrue(said.contains("composite_curve_projected"), said)
    }
}
