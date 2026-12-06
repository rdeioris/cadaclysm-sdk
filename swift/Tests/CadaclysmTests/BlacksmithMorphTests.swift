// Space morphs over the release library: Python's test_morph_*, trimmed to what proves the
// marshalling -- the twist's closed form, every kind, a bent rod's fitError, a stretched box's
// exact volume, a mesh refined or not, the refusals' words. The kernel's own correctness is the
// kernel's tests' job.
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

private func check(_ words: String, file: StaticString = #filePath, line: UInt = #line, _ body: () throws -> Void) {
    let message = refusal(body) ?? "no error, wanted \(words)"
    XCTAssertTrue(message.contains(words), message, file: file, line: line)
}

private func near(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ eps: Double) -> Bool {
    abs(a.x - b.x) <= eps && abs(a.y - b.y) <= eps && abs(a.z - b.z) <= eps
}

private let quarter: Double = Double.pi / 2

final class BlacksmithMorphTests: XCTestCase {
    func testTwistTurnsPointsByTheClosedForm() throws {
        let m = try Morph.twist(SIMD3(0, 0, 0), SIMD3(0, 0, 10), angle: quarter)
        XCTAssertEqual(try m.kind, "twist")
        let a: Double = Double.pi / 4
        XCTAssertTrue(near(try m.point(SIMD3(1, 0, 5)), SIMD3(cos(a), sin(a), 5), 1e-14))
        XCTAssertTrue(near(try m.point(SIMD3(1, 1, 10)), SIMD3(-1, 1, 10), 1e-14))
        XCTAssertEqual(try m.points([SIMD3(2, 0, -1)]), [SIMD3(2, 0, -1)])
        let endless = try Morph.twist(SIMD3(0, 0, 0), SIMD3(0, 0, 1), angle: 0.5, infinite: true)
        XCTAssertTrue(near(try endless.point(SIMD3(1, 0, 3)), SIMD3(cos(1.5), sin(1.5), 3), 1e-12))
    }

    func testKinds() throws {
        let line = try NurbsCurve([SIMD3(0, 0, 0), SIMD3(1, 0, 0)], degree: 1)
        let other = try NurbsCurve([SIMD3(0, 0, 0), SIMD3(0, 2, 0)], degree: 1)
        let s0 = try NurbsSurface([SIMD3(0, 0, 0), SIMD3(0, 1, 0), SIMD3(1, 0, 0), SIMD3(1, 1, 0)], counts: (2, 2), degreeU: 1, degreeV: 1)
        let s1 = try NurbsSurface([SIMD3(0, 0, 1), SIMD3(0, 1, 1), SIMD3(1, 0, 1), SIMD3(1, 1, 1)], counts: (2, 2), degreeU: 1, degreeV: 1)
        let xy = try Frame.xy()
        let made: [(String, Morph)] = [
            ("bend", try Morph.bend(SIMD3(0, 0, 0), SIMD3(0, 0, 1), point: SIMD3(1, 0, 0), angle: 0.5)),
            ("taper", try Morph.taper(SIMD3(0, 0, 0), SIMD3(0, 0, 1), startRadius: 1, endRadius: 2)),
            ("stretch", try Morph.stretch(SIMD3(0, 0, 0), SIMD3(0, 0, 1), newLength: 2)),
            ("flow", try Morph.flow(line, other)),
            ("splop", try Morph.splop(xy, s1, u: 0.5, v: 0.5)),
            ("sporph", try Morph.sporph(s0, s1)),
            ("maelstrom", try Morph.maelstrom(xy, radius0: 1, radius1: 2, angle: 1)),
        ]
        for (kind, m) in made {
            XCTAssertEqual(try m.kind, kind)
            XCTAssertEqual(try m.withOptions(tolerance: 1e-3, quickPreview: true).kind, kind)
        }
        XCTAssertTrue(near(try made[5].1.point(SIMD3(0.25, 0.5, 0.1)), SIMD3(0.25, 0.5, 1.1), 1e-9))
    }

    func testBentRodKeepsItsLength() throws {
        let bend = try Morph.bend(SIMD3(0, 0, 0), SIMD3(10, 0, 0), point: SIMD3(0, 1, 0), angle: quarter).withOptions(tolerance: 1e-6)
        let rod = try bend.curve(try NurbsCurve([SIMD3(0, 0, 0), SIMD3(10, 0, 0)], degree: 1))
        let error = try XCTUnwrap(rod.fitError)
        XCTAssertTrue(error > 0 && error <= 1e-6, "\(error)")
        let r: Double = 10 / quarter
        XCTAssertTrue(near(try rod.point(1.0), SIMD3(r, r, 0), 1e-12))
    }

    func testStretchedBoxIsExact() throws {
        let box = try Morph.stretch(SIMD3(0, 0, -5), SIMD3(0, 0, 5), newLength: 20).solid(try Solid.cuboid(2, 2, 2))
        XCTAssertEqual(box.fitError, 0)
        let mass: Mass = try box.mass()
        XCTAssertEqual(mass.volume, 16, accuracy: 1e-9)
    }

    func testMeshIsRefinedUnlessQuick() throws {
        let positions: [SIMD3<Double>] = [SIMD3(-1, 0, 0), SIMD3(1, 0, 0), SIMD3(1, 0, 10), SIMD3(-1, 0, 10)]
        let triangles: [SIMD3<UInt32>] = [SIMD3(0, 1, 2), SIMD3(0, 2, 3)]
        let twist = try Morph.twist(SIMD3(0, 0, 0), SIMD3(0, 0, 10), angle: Double.pi)
        let quick = try twist.withOptions(tolerance: 0.01, quickPreview: true).mesh(positions, triangles)
        XCTAssertEqual(quick.triangles, triangles)
        XCTAssertTrue(near(quick.positions[2], SIMD3(-1, 0, 10), 1e-12))
        let fine = try twist.withOptions(tolerance: 0.01).mesh(positions, triangles)
        XCTAssertGreaterThan(fine.triangles.count, 100)
        XCTAssertTrue(fine.triangles.allSatisfy { Int($0.max()) < fine.positions.count })
    }

    func testRefusalsNameTheCall() throws {
        check("morph_twist: the axis start and end are the same point") {
            _ = try Morph.twist(SIMD3(0, 0, 0), SIMD3(0, 0, 0), angle: 1)
        }
        check("morph_stretch: the new length must be positive") {
            _ = try Morph.stretch(SIMD3(0, 0, 0), SIMD3(1, 0, 0), newLength: -1)
        }
        let m = try Morph.twist(SIMD3(0, 0, 0), SIMD3(0, 0, 1), angle: 1)
        check("morph_with_options: the tolerance must be 0") { _ = try m.withOptions(tolerance: -1) }
        check("morph_mesh: a triangle index is past") { _ = try m.mesh([SIMD3(0, 0, 0)], [SIMD3(0, 1, 2)]) }
        m.close()
        check("morph: closed") { _ = try m.kind }
    }
}
