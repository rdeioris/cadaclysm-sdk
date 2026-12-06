// Emboss, wrap, indent, hole stacks and multi-start threads over the release library: Python's
// test_text_embossed_on_a_cylinder_and_a_curve_wrapped_back, test_a_ball_indents_a_plate,
// test_an_advanced_hole_with_a_far_side_counterbore and test_a_two_start_thread_and_its_record,
// their figures checked to the same tolerances.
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

private func volume(_ s: Solid, _ accuracy: Double = 0) throws -> Double { (try s.mass(accuracy) as Mass).volume }

private func cylinderFace(_ s: Solid) throws -> Int {
    var f = 0
    while try s.faceKind(f) != "cylinder" { f += 1 }
    return f
}

final class BlacksmithEmbossTests: XCTestCase {
    func testATwoStartThreadAndItsRecord() throws {
        let rod = try Solid.cylinder(5, 12)
        let f = try cylinderFace(rod)
        let (out, _) = try rod.thread(f, "M10", starts: 2)
        let full: Double = Double.pi * 25 * 12
        let removed = full - (try volume(out, 1e-4))
        let want: Double = 160.78
        XCTAssertEqual(removed, want, accuracy: 0.02 * want)
        let rec = try rod.cosmeticThread(f, "M10", starts: 3).threadRecord(f)
        XCTAssertEqual(rec?.starts, 3)
        XCTAssertEqual(rec?.taper, 0)
        XCTAssertEqual(try rod.cosmeticThread(f, "M10").threadRecord(f)?.starts, 1)
        XCTAssertEqual(refusal { _ = try rod.thread(f, "M10", starts: 0) }, "thread: starts 0 is not a whole number from 1 to 255")
    }

    func testTextEmbossedOnACylinderAndACurveWrappedBack() throws {
        let can = try Solid.cylinder(10, 30)
        let f = try cylinderFace(can)
        let square = try Profile.rect(12, 8)
        let anchor = SIMD3<Double>(0, 10, 15)
        let base = try volume(can)
        let (raised, r) = try can.emboss(f, [square], height: 1.5, anchor: anchor)
        XCTAssertEqual(r.kind, .exact)
        XCTAssertEqual(r.stretch, SIMD3<Double>(1, 1, 1))
        XCTAssertGreaterThanOrEqual(r.facesAdded, 5)
        let h: Double = 1.5
        let gain: Double = 12 * 8 * (h + h * h / 20)
        XCTAssertEqual(try volume(raised) - base, gain, accuracy: 2e-3 * gain)
        let (sunk, _) = try can.emboss(f, [square], height: -1.5, anchor: anchor)
        let loss: Double = 12 * 8 * (h - h * h / 20)
        XCTAssertEqual(base - (try volume(sunk)), loss, accuracy: 2e-3 * loss)

        let line = try NurbsCurve.through([SIMD3(-12, -6, 0), SIMD3(14, 9, 0)], degree: 1)
        let (wrapped, w) = try can.wrapCurve(f, line, anchor: anchor)
        XCTAssertEqual(w.kind, .exact)
        let length: Double = (26.0 * 26.0 + 15.0 * 15.0).squareRoot()
        XCTAssertEqual(try wrapped.length().length, length, accuracy: 1e-4 * length)

        let ring = try NurbsCurve.through([SIMD3(-5, -3, 0), SIMD3(5, -3, 0), SIMD3(5, 3, 0), SIMD3(-5, 3, 0), SIMD3(-5, -3, 0)], degree: 1)
        let (scribed, _) = try can.scribe(f, [ring], anchor: anchor)
        XCTAssertEqual(try scribed.faceCount, try can.faceCount + 1)
        let (sheet, sr) = try can.wrapProfiles(f, [square], anchor: anchor)
        XCTAssertEqual(try sheet.faceCount, 1)
        XCTAssertEqual(sr.kind, .exact)

        let plane = try Frame(SIMD3(30, 0, 15), SIMD3(0, 1, 0), SIMD3(0, 0, 1), SIMD3(1, 0, 0))
        let (_, p) = try can.embossTool(f, [square], height: 1.0, plane: plane, direction: SIMD3(-1, 0, 0))
        XCTAssertEqual(p.kind, .projected)
        XCTAssertTrue(refusal { _ = try can.emboss(f, [square], height: 1.0, anchor: anchor, plane: plane) }?.contains("anchor") ?? false)
        XCTAssertTrue(refusal { _ = try can.emboss(f, [square], height: 0.0) }?.hasPrefix("emboss: height 0 is not a length") ?? false)
        // a query picks the face as its id does
        let (byQuery, _) = try can.emboss(can.faces().cylindrical(), [square], height: 1.5, anchor: anchor)
        XCTAssertEqual(try volume(byQuery), try volume(raised), accuracy: 1e-6)
    }

    func testABallIndentsAPlate() throws {
        let plate = try Solid.cuboid(40, 40, 2).translate(0, 0, 1)
        let ball = try Solid.sphere(5).translate(0, 0, 4)
        let (out, r) = try plate.indent(ball, clearance: 0.5, thickness: 1.0, direction: SIMD3(0, 0, -1))
        XCTAssertEqual(r.bulges, 1)
        XCTAssertEqual(r.dropped, 1)
        XCTAssertEqual(r.direction.z, -1, accuracy: 1e-12)
        func cap(_ rr: Double, _ hh: Double) -> Double { Double.pi * hh * hh * (3 * rr - hh) / 3 }
        let want: Double = 3200 - (cap(5.5, 3.5) - cap(5.5, 1.5)) + (cap(6.5, 2.5) - cap(5.5, 1.5))
        XCTAssertEqual(try volume(out), want, accuracy: 2e-3 * want)
    }

    func testAnAdvancedHoleWithAFarSideCounterbore() throws {
        let plate = try Solid.cuboid(40, 40, 20).translate(0, 0, -10)
        let near = [HoleElement.bore(12, depth: 5), HoleElement.bore(6.6)]
        let far = [HoleElement.bore(10, depth: 3)]
        let down = SIMD3<Double>(0, 0, -1)
        let (out, r) = try plate.holeStack(SIMD3(0, 0, 0), near: near, far: far, direction: down)
        XCTAssertEqual(r.holes, 1)
        XCTAssertEqual(r.exits.count, 1)
        XCTAssertEqual(r.exits[0], 20, accuracy: 1e-9)
        let rr: Double = 3.3 * 3.3
        let removed: Double = Double.pi * (36 * 5 + rr * 12 + 25 * 3)
        XCTAssertEqual(try volume(plate) - (try volume(out)), removed, accuracy: 1e-6 * removed)
        XCTAssertGreaterThan(try volume(try plate.holeStackTool(SIMD3(0, 0, 0), near: near, far: far, direction: down)), 0)
        let (tapped, _) = try plate.holeStack(SIMD3(0, 0, 0), near: [try HoleElement.tapped("M8", depth: 8), HoleElement.bore(6)],
                                              far: [try HoleElement.tapped("1/8-27 NPT", depth: 6)], direction: down)
        XCTAssertLessThan(try volume(tapped), try volume(plate))
        XCTAssertEqual(HoleElement.countersink(10).numbers[3], Double.pi / 2)
        XCTAssertEqual(try HoleElement.tapped("M8", leftHanded: true, starts: 2).numbers[6], 2 * 256 + 1)
        XCTAssertTrue(refusal { _ = try plate.holeStack(SIMD3(0, 0, 0), near: [HoleElement.bore(6)], far: far, direction: down,
                                                        extent: .blind, depth: 5) }?
            .hasPrefix("hole_stack: a blind hole has no far side") ?? false)
        XCTAssertTrue(refusal { _ = try HoleElement.tapped("M7x9") }?.contains("M7x9") ?? false)
    }
}
