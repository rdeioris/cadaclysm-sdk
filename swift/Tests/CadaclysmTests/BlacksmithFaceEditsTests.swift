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
        XCTAssertEqual(try volume(part.resizeFaces(hole, 3)), 4000 - 90 * Double.pi, accuracy: 1e-9 * 4000)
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

    func testRefusalsNameTheCall() throws {
        let cube = try Solid.cuboid(10, 10, 10)
        let said = try XCTUnwrap(refusal { _ = try cube.deleteFaces([1]) })
        XCTAssertTrue(said.hasPrefix("delete_faces: "), said)
        let none = try XCTUnwrap(refusal { _ = try cube.deleteFaces([]) })
        XCTAssertTrue(none.hasPrefix("delete_faces: "), none)
    }
}
