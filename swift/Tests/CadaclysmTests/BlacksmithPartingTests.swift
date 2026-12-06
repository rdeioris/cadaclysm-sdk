// The parting-line tools over the release library: Python's test_cadaclysm_blacksmith.py "the
// parting-line tools" -- a face's exact area, curvature rates against finite differences, split
// edges, isoclines of a ball and a box's body draft to the frustum, every figure a closed form
// written out here. The kernel's own correctness is the kernel's tests' job.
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

private func refuses(_ prefix: String, _ body: () throws -> Void, file: StaticString = #filePath, line: UInt = #line) {
    let message = refusal(body)
    XCTAssertTrue(message?.hasPrefix(prefix) ?? false, "expected \(prefix)..., got \(String(describing: message))", file: file, line: line)
}

/// The edges of `solid` whose every segment point lies at height `z`.
private func edgesAt(_ solid: Solid, _ z: Double) throws -> [Int] {
    try solid.edgeRows.filter { e in e.segments.allSatisfy { abs($0.start.z - z) < 1e-9 && abs($0.end.z - z) < 1e-9 } }.map(\.index)
}

private func length(_ v: SIMD3<Double>) -> Double { (v * v).sum().squareRoot() }

private func dot(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { (a * b).sum() }

private let fiveDegrees: Double = 5 * Double.pi / 180

final class BlacksmithPartingTests: XCTestCase {
    func testFaceAreaReadsEachFaceExactly() throws {
        let block = try Solid.cuboid(40, 30, 20)
        let rows = try (0..<(try block.faceCount)).map { try block.faceArea($0) }
        XCTAssertTrue(rows.allSatisfy { $0.accuracyMet && !$0.fromMesh }, "\(rows)")
        let want: [Double] = [600, 600, 800, 800, 1200, 1200]
        for (got, w) in zip(rows.map(\.area).sorted(), want) { XCTAssertEqual(got, w, accuracy: 1e-9) }
        let can = try Solid.cylinder(5, 8)
        let areas = try (0..<(try can.faceCount)).map { try can.faceArea($0, 1e-12).area }.sorted()
        let pi = Double.pi
        let wantCan: [Double] = [25 * pi, 25 * pi, 80 * pi]
        XCTAssertEqual(areas.count, 3)
        for (got, w) in zip(areas, wantCan) { XCTAssertEqual(got, w, accuracy: 1e-10 * w) }
        refuses("face_area: face 6 of 6") { _ = try block.faceArea(6) }
        refuses("face_area: ") { _ = try block.faceArea(0, .nan) }
    }

    func testATorusSurfaceReadsItsCurvatureRates() throws {
        let s = try Solid.torus(10, 3).faceSurface(0)
        let d = try s.domain
        let (u0, u1, v0, v1) = (d.u.t0, d.u.t1, d.v.t0, d.v.t1)
        let u = u0 + 0.37 * (u1 - u0), v = v0 + 0.21 * (v1 - v0)
        let d3 = try s.thirdDerivatives(u, v)
        XCTAssertEqual(d3.count, 10)
        let d2 = try s.secondDerivatives(u, v)
        for (got, w) in zip(d3[0..<6], [d2.s, d2.su, d2.sv, d2.suu, d2.suv, d2.svv]) {
            XCTAssertLessThan(length(got - w), 1e-9)
        }
        var most = 0.0
        let steps: [(Double, Double)] = [(1e-5 * (u1 - u0), 0), (0, 1e-5 * (v1 - v0))]
        for (k, (du, dv)) in steps.enumerated() {
            let along = d3[1 + k]
            let n = length(along)
            let c = try s.curvatureDerivative(u, v, along)
            XCTAssertFalse(c.umbilic)
            XCTAssertLessThan(length(c.direction - along / n), 1e-12)
            let h = du + dv
            let lo = try s.curvature(u - du, v - dv), hi = try s.curvature(u + du, v + dv)
            let fdG = (hi.gaussian - lo.gaussian) / (2 * h * n)
            let fdM = (hi.mean - lo.mean) / (2 * h * n)
            XCTAssertEqual(c.dGaussian, fdG, accuracy: 1e-5 * (1e-3 + abs(fdG)))
            XCTAssertEqual(c.dMean, fdM, accuracy: 1e-5 * (1e-3 + abs(fdM)))
            XCTAssertEqual(dot(c.gradGaussian, c.direction), c.dGaussian, accuracy: 1e-9 * (1 + abs(c.dGaussian)))
            XCTAssertEqual(dot(c.gradMean, c.direction), c.dMean, accuracy: 1e-9 * (1 + abs(c.dMean)))
            most = max(most, abs(c.dGaussian))
        }
        XCTAssertGreaterThan(most, 1e-4)
        let normal = try s.normalAt(u, v)
        refuses("nurbs_surface_curvature_derivative: ") { _ = try s.curvatureDerivative(u, v, normal) }
        refuses("nurbs_surface_third_derivatives: ") { _ = try s.thirdDerivatives(u1 + 1, v) }
    }

    func testASphereIsUmbilicEverywhere() throws {
        let s = try Solid.sphere(4).faceSurface(0)
        let d = try s.domain
        let c = try s.curvatureDerivative((d.u.t0 + d.u.t1) / 2, d.v.t0 + 0.3 * (d.v.t1 - d.v.t0), SIMD3(1, 1, 1))
        XCTAssertTrue(c.umbilic)
        XCTAssertEqual(abs(c.k1), 0.25, accuracy: 1e-9)
        XCTAssertEqual(c.k1, c.k2, accuracy: 1e-9)
        XCTAssertLessThan([c.dK1, c.dK2, c.dGaussian, c.dMean].map(abs).max()!, 1e-9)
    }

    func testSplitEdgeCutsABoxEdgeIntoThree() throws {
        let block = try Solid.cuboid(40, 30, 20)
        let long = try block.edgeRows.first { abs(try block.edgeLength($0.index).length - 40) < 1e-9 }!
        let out = try block.splitEdge(long, [0.75, 0.25])
        XCTAssertEqual(try out.edgeRows.count, 14)
        XCTAssertEqual(try out.faceCount, 6)
        let mass: Mass = try out.mass()
        XCTAssertEqual(mass.volume, 24000, accuracy: 24000 * 1e-12)
        let lengths = try (0..<14).map { try out.edgeLength($0).length }
        XCTAssertEqual(lengths.filter { abs($0 - 10) < 1e-9 }.count, 2)
        XCTAssertEqual(try block.splitEdge(long.index, [0.5]).edgeRows.count, 13)
        refuses("split_edge: edge 12 of 12") { _ = try block.splitEdge(12, [0.5]) }
        refuses("split_edge: no fractions") { _ = try block.splitEdge(0, []) }
        refuses("split_edge: the fraction 0.5 is given twice") { _ = try block.splitEdge(0, [0.5, 0.5]) }
    }

    func testIsoclinesOfABallAndTheSplitAlongThem() throws {
        let ball = try Solid.sphere(10)
        let up = SIMD3<Double>(0, 0, 1)
        let thirty: Double = Double.pi / 6
        let curves = try ball.isoclines(up, thirty)
        XCTAssertFalse(curves.isEmpty)
        let faces = try ball.faceCount
        for c in curves {
            XCTAssertTrue(c.exact)
            XCTAssertEqual(c.error, 0)
            XCTAssertLessThan(Int(c.face), faces)
            let d = try c.curve.domain
            for k in 0...8 {
                let p = try c.curve.point(d.lo + (d.hi - d.lo) * Double(k) / 8)
                XCTAssertEqual(length(p), 10, accuracy: 1e-9)
                XCTAssertEqual(p.z, 5, accuracy: 1e-9)
            }
        }
        let split = try ball.splitAlongIsocline(up, thirty)
        XCTAssertGreaterThan(try split.faceCount, faces)
        let before: Mass = try ball.mass(), after: Mass = try split.mass()
        XCTAssertEqual(after.volume, before.volume, accuracy: 1e-8 * before.volume)
        refuses("isoclines: ") { _ = try ball.isoclines(SIMD3(0, 0, 0), 0.1) }
        refuses("isoclines: ") { _ = try ball.isoclines(up, Double.pi / 2) }
        refuses("split_along_isocline: ") { _ = try ball.splitAlongIsocline(up, .nan) }
    }

    func testBodyDraftOfABoxIsTheFrustum() throws {
        let block = try Solid.cuboid(40, 30, 20)
        let bottom = try edgesAt(block, -10)
        XCTAssertEqual(bottom.count, 4)
        let up = SIMD3<Double>(0, 0, 1)
        let out = try block.bodyDraft(bottom, pull: up, above: fiveDegrees, below: fiveDegrees)
        let t: Double = 20 * tan(fiveDegrees)
        let base: Double = 40 * 30, middle: Double = 4 * (40 - t) * (30 - t), top: Double = (40 - 2 * t) * (30 - 2 * t)
        let want: Double = 20.0 / 6.0 * (base + middle + top)
        XCTAssertEqual(try out.faceCount, 6)
        let mass: Mass = try out.mass()
        XCTAssertEqual(mass.volume, want, accuracy: 1e-8 * want)
        let edges = try block.edgeRows
        let byRecord: Mass = try block.bodyDraft(bottom.map { edges[$0] }, pull: up, above: fiveDegrees, below: fiveDegrees).mass()
        XCTAssertEqual(byRecord.volume, want, accuracy: 1e-8 * want)
        refuses("body_draft: no parting edges") { _ = try block.bodyDraft([Int](), pull: up, above: fiveDegrees, below: fiveDegrees) }
        let topEdge = try edgesAt(block, 10)[0]
        refuses("body_draft: the parting edges do not lie in one plane") {
            _ = try block.bodyDraft([bottom[0], topEdge], pull: up, above: fiveDegrees, below: fiveDegrees)
        }
    }
}
