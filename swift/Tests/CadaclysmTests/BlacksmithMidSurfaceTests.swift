// Mid-surface, middle path and contiguous edges over the release library: the Python reference's
// figures exactly.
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

/// The face whose inner point stands highest (`sign` 1) or lowest (`sign` -1).
private func extremeFace(_ s: Solid, _ sign: Double) throws -> Int {
    var best = -1, z = -Double.infinity
    for f in 0..<(try s.faceCount) {
        let p = sign * (try s.faceInnerPoint(f).point.z)
        if p > z { best = f; z = p }
    }
    return best
}

private func near(_ got: SIMD3<Double>, _ want: SIMD3<Double>, _ what: String) {
    for k in 0..<3 { XCTAssertEqual(got[k], want[k], accuracy: 1e-9, what) }
}

final class BlacksmithMidSurfaceTests: XCTestCase {
    func testMidSurfaceMiddlePathAndContiguousEdges() throws {
        let block = try Solid.cuboid(100, 60, 40)
        let tray = try block.shell(2, open: [try extremeFace(block, 1)], tolerance: 1e-3)
        let m = try tray.midSurface(tolerance: 1e-3)
        XCTAssertEqual(m.patches.count, 5)
        XCTAssertTrue(m.unmatched.isEmpty, "\(m.unmatched)")
        for p in m.patches { XCTAssertEqual(p.thickness, 2, accuracy: 1e-9) }
        let want = 98.0 * 58 + 2 * (98 + 58) * 39
        XCTAssertEqual(m.patches.reduce(0) { $0 + $1.area }, want, accuracy: 1e-9 * want)
        XCTAssertEqual(try m.sheet.faceCount, 5)
        let solidCube = try XCTUnwrap(refusal { _ = try Solid.cuboid(10, 10, 10).midSurface(2) })
        XCTAssertTrue(solidCube.hasPrefix("mid_surface: "), solidCube)

        let prism = try Solid.cuboid(10, 6, 80)
        let bottom = try extremeFace(prism, -1), top = try extremeFace(prism, 1)
        let c = try prism.middlePath(bottom, top, tolerance: 1e-3)
        let (lo, hi) = try c.domain
        near(try c.point(lo), SIMD3(0, 0, -40), "middle_path start")
        near(try c.point(hi), SIMD3(0, 0, 40), "middle_path end")
        XCTAssertLessThan(try XCTUnwrap(c.fitError), 1e-9)
        let twice = try XCTUnwrap(refusal { _ = try prism.middlePath(bottom, bottom) })
        XCTAssertTrue(twice.hasPrefix("middle_path: "), twice)

        let faces = try Solid.cuboid(2, 2, 2).unstitch()
        XCTAssertEqual(faces.count, 6)
        let pairs = try contiguousEdges(faces, tolerance: 1e-6)
        XCTAssertEqual(pairs.count, 12)
        for p in pairs {
            XCTAssertTrue(p.full, "\(p)")
            XCTAssertLessThan(p.gap, 1e-12)
            XCTAssertEqual(p.overlap, 2, accuracy: 1e-9)
        }
        XCTAssertTrue(try contiguousEdges([try Solid.cuboid(2, 2, 2)], tolerance: 1e-6).isEmpty)
    }
}
