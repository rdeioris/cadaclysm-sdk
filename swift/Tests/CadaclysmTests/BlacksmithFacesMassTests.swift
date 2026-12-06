// A face set's and an edge set's mass properties over the release library: a cylinder's wall as
// a thin shell and its two rims as a wire, against the hand-computed figures every other wrapper
// pins (Python's test_cadaclysm_blacksmith.py "faces_mass").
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

private func near(_ got: Double, _ want: Double, _ rel: Double, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertEqual(got, want, accuracy: rel * abs(want), file: file, line: line)
}

final class BlacksmithFacesMassTests: XCTestCase {
    func testFacesMassReadsACylinderWallAndItsRims() throws {
        let pi = Double.pi
        let can = try Solid.cylinder(5, 8)
        let walls = try (0..<(try can.faceCount)).filter { abs(try can.faceArea($0, 1e-12).area - 80 * pi) < 1e-6 }
        XCTAssertEqual(walls.count, 1)
        let shell = try can.facesMass(walls, 1e-9)
        XCTAssertTrue(shell.accuracyMet, "\(shell)")
        near(shell.area, 80 * pi, 1e-9)
        let side = 80 * pi * (12.5 + 64.0 / 12)
        near(shell.principalMoments.x, side, 1e-8)
        near(shell.principalMoments.y, side, 1e-8)
        near(shell.principalMoments.z, 80 * pi * 25, 1e-8)
        near(shell.radii.z, 5, 1e-8)

        let rims = try can.edgeRows.filter { abs(try can.edgeLength($0.index, 1e-12).length - 10 * pi) < 1e-6 }
        XCTAssertEqual(rims.count, 2)
        let wire = try can.edgesMass(rims, 1e-9)
        near(wire.length, 20 * pi, 1e-9)
        near(wire.principalMoments.x, 20 * pi * 25, 1e-9)
        near(wire.principalMoments.y, 20 * pi * 28.5, 1e-9)
        near(wire.principalMoments.z, 20 * pi * 28.5, 1e-9)
        XCTAssertEqual(try can.edgesMass(rims.map(\.index), 1e-9), wire)

        refuses("faces_mass: no faces to measure") { _ = try can.facesMass([]) }
        refuses("faces_mass: face 0 named twice") { _ = try can.facesMass([0, 0]) }
        refuses("edges_mass: edge 99 of ") { _ = try can.edgesMass([99]) }
    }
}
