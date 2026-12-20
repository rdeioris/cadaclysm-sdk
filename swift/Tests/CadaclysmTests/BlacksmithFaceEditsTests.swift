// Face edits over the release library, at parity with Python's TestFaceEdits: delete faces
// (heal, patch, open), move, offset and resize faces, features found and removed, a feature's
// faces patterned, and the refusal that names its call.
@testable import Blacksmith
import Foundation
import XCTest

private typealias P = SIMD3<Double>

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

final class BlacksmithFaceEditsTests: XCTestCase {
    /// A 20 x 20 x 10 block with a hole of radius 2 through it at (-4, 5), and the hole's faces.
    private func drilled() throws -> (Solid, [Int]) {
        let part = try Solid.cuboid(20, 20, 10).cut(Solid.cylinder(2, 20).translate(-4, 5, -10))
        var hole: [Int] = []
        for f in 0..<(try part.faceCount) where try part.faceKind(f) == "cylinder" { hole.append(f) }
        return (part, hole)
    }

    private func volume(_ s: Solid) throws -> Double {
        let m: Mass = try s.mass()
        return m.volume
    }

    func testAHoleDeletedHealedPatchedAndLeftOpen() throws {
        let (part, hole) = try drilled()
        XCTAssertFalse(hole.isEmpty)
        XCTAssertEqual(try volume(part), 4000 - 40 * Double.pi, accuracy: 1e-9 * 4000)
        let healed = try part.deleteFaces(hole)
        XCTAssertEqual(try healed.faceCount, 6)
        XCTAssertEqual(try volume(healed), 4000, accuracy: 1e-9 * 4000)
        XCTAssertEqual(try volume(part.deleteFaces(hole, .patch)), 4000, accuracy: 1e-9 * 4000)
        let sheet: Mass = try part.deleteFaces(hole, .open).mass()
        XCTAssertFalse(sheet.closed)
    }

    func testAHoleMovedOffsetAndResized() throws {
        let (part, hole) = try drilled()
        let moved = try part.moveFaces(hole, Transform.translation(P(7, -3, 0)))
        XCTAssertEqual(try volume(moved), 4000 - 40 * Double.pi, accuracy: 1e-9 * 4000)
        XCTAssertEqual(try volume(part.scaleFaces(hole, Transform.scale(P(-4, 5, 0), 1.5))), 4000 - 90 * Double.pi, accuracy: 1e-9 * 4000)
        let cube = try Solid.cuboid(20, 20, 10)
        let top = try XCTUnwrap((0..<(try cube.faceCount)).first { try cube.faceInnerPoint($0).point.z > 5 - 1e-9 })
        let net = try cube.facePoles(top, degreeU: 2, degreeV: 2, spansU: 1, spansV: 1).counts
        XCTAssertEqual(net.nU, 3)
        XCTAssertEqual(net.nV, 3)
        let domed = try cube.moveFacePoles(top, poles: [(1, 1)], offsets: [P(0, 0, 6)], degreeU: 2, degreeV: 2, spansU: 1, spansV: 1)
        let dome: Double = 4000.0 + 400.0 * 6.0 / 9.0
        XCTAssertEqual(try volume(domed), dome, accuracy: 1e-9 * dome)
        let held = refusal { _ = try cube.moveFacePoles(top, poles: [(0, 1)], offsets: [P(0, 0, 6)], degreeU: 2, degreeV: 2, spansU: 1, spansV: 1) }
        XCTAssertTrue(held?.hasPrefix("move_face_poles: pole (0, 1) is held") ?? false, held ?? "no refusal")
        XCTAssertEqual(try volume(part.resizeFaces(hole, 3)),4000 - 90 * Double.pi, accuracy: 1e-9 * 4000)
        XCTAssertEqual(try volume(part.offsetFaces(hole, 0.5)), 4000 - 22.5 * Double.pi, accuracy: 1e-9 * 4000)
    }

    func testFeaturesFoundAndRemoved() throws {
        let (part, hole) = try drilled()
        let found = try part.detectFeatures()
        XCTAssertEqual(found.count, 1)
        XCTAssertEqual(found.first?.kind, .hole)
        XCTAssertEqual(found.first?.faces, hole)
        XCTAssertEqual(try XCTUnwrap(found.first).size, 4.0, accuracy: 1e-6)
        XCTAssertTrue(try part.detectFeatures([.hole], maxSize: 3).isEmpty)
        XCTAssertTrue(try part.detectFeatures([.round]).isEmpty)
        XCTAssertEqual(try volume(part.removeFeatures([.hole])), 4000, accuracy: 1e-9 * 4000)
        XCTAssertEqual(try part.removeFeatures([.hole], maxSize: 3).faceCount, try part.faceCount)
    }

    func testAHolePatterned() throws {
        let (part, hole) = try drilled()
        let out = try part.patternFaces(hole, [Transform.translation(P(8, 0, 0)), Transform.translation(P(8, -10, 0))])
        XCTAssertEqual(try volume(out), 4000 - 120 * Double.pi, accuracy: 1e-9 * 4000)
    }

    /// The block with box bosses A (x 0..4, y -6..0, z 5..8) and B (x 0..6, y 3..7, z 5..10), and
    /// a finder for the one plane face whose inner point passes a test.
    private typealias FaceFinder = ((P) -> Bool) throws -> Int

    private func twoBosses() throws -> (Solid, FaceFinder) {
        let part = try Solid.cuboid(20, 20, 10).join(Solid.cuboid(4, 6, 3).translate(2, -3, 6.5))
            .join(Solid.cuboid(6, 4, 5).translate(3, 5, 7.5))
        let at: FaceFinder = { test in
            var found: [Int] = []
            for f in 0..<(try part.faceCount) {
                guard try part.faceKind(f) == "plane" else { continue }
                if test(try part.faceInnerPoint(f).point) { found.append(f) }
            }
            XCTAssertEqual(found.count, 1, "\(found)")
            return try XCTUnwrap(found.first)
        }
        return (part, at)
    }

    func testFacesRelated() throws {
        let (part, at) = try twoBosses()
        let v0 = 4000.0 + 72 + 120
        let aRight = try at { abs($0.x - 4) < 1e-6 && $0.y < 0 }
        let bRight = try at { abs($0.x - 6) < 1e-6 && $0.y > 0 }
        let aTop = try at { abs($0.z - 8) < 1e-6 }
        let bTop = try at { abs($0.z - 10) < 1e-6 }
        let top = try at { abs($0.z - 5) < 1e-6 }
        XCTAssertEqual(try volume(part.relateFaces([aRight], bRight, .coplanar)), v0 + 36, accuracy: 1e-9 * v0)
        XCTAssertEqual(try volume(part.relateFaces([aTop], bTop, .coplanar)), v0 + 48, accuracy: 1e-9 * v0)
        XCTAssertEqual(try volume(part.relateFaces([aTop], top, .parallel, distance: 7)), v0 + 96, accuracy: 1e-9 * v0)
        let mid = try Frame(P(5.5, 0, 0), P(0, 1, 0), P(0, 0, 1), P(1, 0, 0))
        XCTAssertEqual(try volume(part.relateFaces([aRight], bRight, .symmetric, plane: mid)), v0 + 18, accuracy: 1e-9 * v0)
        let said = try XCTUnwrap(refusal { _ = try part.relateFaces([aTop], bTop, .coplanar, distance: 1) })
        XCTAssertTrue(said.hasPrefix("relate_faces: only parallel takes a distance"), said)
    }

    func testDimensionsDriveFaces() throws {
        let (part, at) = try twoBosses()
        let v0 = 4000.0 + 72 + 120
        let aTop = try at { abs($0.z - 8) < 1e-6 }
        let top = try at { abs($0.z - 5) < 1e-6 }
        let aRight = try at { abs($0.x - 4) < 1e-6 && $0.y < 0 }
        let aLeft = try at { abs($0.x) < 1e-6 && $0.y < 0 && $0.z > 5 }
        XCTAssertEqual(try part.faceDimension(.linear, aTop, top), 3, accuracy: 1e-12 * 3)
        XCTAssertEqual(try part.faceDimension(.angular, aTop, aRight), Double.pi / 2, accuracy: 1e-12 * Double.pi)
        let taller = try part.driveDimension(.linear, [aTop], [top], 7)
        XCTAssertEqual(try volume(taller), v0 + 96, accuracy: 1e-9 * v0)
        XCTAssertEqual(try taller.faceDimension(.linear, aTop, top), 7, accuracy: 1e-12 * 7)
        XCTAssertEqual(try volume(part.driveDimension(.linear, [aRight], [aLeft], 6, side: .both)), v0 + 36, accuracy: 1e-9 * v0)
        let turned = v0 - 48 * tan(0.2)
        XCTAssertEqual(try volume(part.driveDimension(.angular, [aTop], [aRight], Double.pi / 2 + 0.2)), turned, accuracy: 1e-9 * turned)
        let said = try XCTUnwrap(refusal { _ = try part.driveDimension(.linear, [aTop], [aRight], 2) })
        XCTAssertTrue(said.hasPrefix("drive_dimension: ") && said.contains("not parallel"), said)
        let radial = try XCTUnwrap(refusal { _ = try part.faceDimension(.radial, aTop) })
        XCTAssertTrue(radial.hasPrefix("face_dimension: "), radial)
    }

    func testRefusalsNameTheCall() throws {
        let cube = try Solid.cuboid(10, 10, 10)
        let said = try XCTUnwrap(refusal { _ = try cube.deleteFaces([1]) })
        XCTAssertTrue(said.hasPrefix("delete_faces: "), said)
        let none = try XCTUnwrap(refusal { _ = try cube.deleteFaces([]) })
        XCTAssertTrue(none.hasPrefix("delete_faces: "), none)
    }
}
