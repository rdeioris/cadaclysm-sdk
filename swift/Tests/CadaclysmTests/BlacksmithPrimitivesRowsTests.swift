// Coil sections and spirals, continuous domes, tapped and assembly hole series, slots and grooves over
// the release library: Python's test_coil_spiral_taper_and_sections, test_continuous_and_curved_domes,
// test_hole_series_tapped_end_and_through_an_assembly and test_slots_and_grooves, their figures exactly.
@testable import Blacksmith
import Foundation
import XCTest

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

private func topFace(_ s: Solid) throws -> Int {
    var best = -1, z = -Double.infinity
    for f in 0..<(try s.faceCount) {
        let p = try s.faceInnerPoint(f).point
        if p.z > z { best = f; z = p.z }
    }
    return best
}

private func volume(_ s: Solid) throws -> Double { (try s.mass() as Mass).volume }

private func nearRel(_ got: Double, _ want: Double, _ rel: Double, _ what: String) {
    XCTAssertEqual(got, want, accuracy: rel * abs(want), what)
}

final class BlacksmithPrimitivesRowsTests: XCTestCase {
    func testCoilSpiralTaperAndSections() throws {
        let sq = try Profile.coilSection(.square, 2, 30, placement: .on)
        let axis = (origin: P(0, 0, 0), direction: P(0, 0, 1))
        nearRel(try volume(Solid.coil(sq, axis, 4, 2)), 240 * Double.pi, 1e-4, "coil")
        let flat = try Solid.coilShaped(sq, axis, 0, 2, taper: 0, spiral: 4)
        nearRel(try volume(flat), 304 * Double.pi, 1e-4, "spiral")
        XCTAssertTrue(try flat.isWatertight())
        let up = try Solid.coilShaped(sq, axis, 4, 2, taper: atan(0.25))
        nearRel(try volume(up), 256 * Double.pi, 1e-4, "taper up")
        nearRel(try volume(Solid.coilShaped(sq, axis, 4, 2, taper: -atan(0.25))), 224 * Double.pi, 1e-4, "taper down")
        let bad = try XCTUnwrap(refusal { _ = try Solid.coilShaped(sq, axis, 4, 2, taper: Double.pi / 2) })
        XCTAssertTrue(bad.hasPrefix("coil_shaped: the taper must be finite and inside"), bad)
        for kind in CoilSectionKind.allCases {
            for placement in CoilPlacement.allCases {
                _ = try Profile.coilSection(kind, 2, 30, placement: placement)
            }
        }
    }

    func testContinuousDome() throws {
        let block = try Solid.cuboid(20, 20, 10)
        let dome = try block.dome(try topFace(block), 3, shape: .elliptical, inward: false, continuous: true, tolerance: 1e-3)
        nearRel(try volume(dome), 4800, 1e-6, "continuous dome")
        let puck = try Solid.cylinder(10, 5)
        var side = -1
        for f in 0..<(try puck.faceCount) where try puck.faceKind(f) == "cylinder" { side = f }
        XCTAssertGreaterThanOrEqual(side, 0)
        let barrel = try puck.dome(side, 1.5, shape: .elliptical, tolerance: 1e-3)
        nearRel(try volume(barrel), 500 * Double.pi + (Double.pi * 5 * 1.5 / 4) * 2 * Double.pi * (10 + 4 * 1.5 / (3 * Double.pi)),
                1e-6, "barrel dome")
    }

    func testHoleSeriesTappedEndAndThroughAnAssembly() throws {
        func slab(_ z: Double) throws -> Solid { try Solid.cuboid(20, 20, 5).translate(0, 0, z) }
        let res = try holeSeriesThreaded([try slab(12.5), try slab(7.5), try slab(2.5)], P(0, 0, 15), P(0, 0, -1), 5.5, 5.5, 0,
                                         thread: "M5", threadModelled: false, tolerance: 1e-3)
        XCTAssertEqual(res.roles, [.start, .middle, .end])
        nearRel(try volume(res.bodies[2]), 2000 - Double.pi * 2.1 * 2.1 * 5, 1e-6, "tapped end")
        XCTAssertEqual(res.threadDepths[2], 5, accuracy: 1e-9)
        XCTAssertTrue(res.threadDepths[0].isNaN)

        let plate = try Solid.cuboid(20, 20, 5), spacer = try Solid.cuboid(16, 16, 5)
        let asm = try Assembly("stack")
        try asm.place(plate, try Frame(P(0, 0, 10), P(0, 1, 0), P(-1, 0, 0), P(0, 0, 1)), name: "top")
        try asm.place(spacer, try Frame(P(0, 0, 5), P(1, 0, 0), P(0, 1, 0), P(0, 0, 1)), name: "middle")
        try asm.place(plate, try Frame(P(0, 0, 0), P(1, 0, 0), P(0, 1, 0), P(0, 0, 1)), name: "bottom")
        let out = try asm.holeSeries(P(4, 0, 20), P(0, 0, -1), 3, 3, 2, tolerance: 1e-3)
        XCTAssertEqual(out.parts, ["top", "middle", "bottom"])
        XCTAssertEqual(out.roles, [.start, .middle, .end])
        XCTAssertEqual(out.entries[0], 7.5, accuracy: 1e-9)
        XCTAssertEqual(out.entries[2], 17.5, accuracy: 1e-9)
        let weighed = try asm.massProperties().parts
        let drilled = 2000 - Double.pi * (1.5 * 1.5 + 1) * 5
        nearRel(weighed[0].volume, drilled, 1e-6, "top")
        nearRel(weighed[2].volume, drilled, 1e-6, "bottom")
        nearRel(weighed[1].volume, 1280 - Double.pi * 1.5 * 1.5 * 5, 1e-6, "middle")
        let miss = try XCTUnwrap(refusal { _ = try asm.holeSeries(P(40, 0, 20), P(0, 0, -1), 3, 3, 2) })
        XCTAssertTrue(miss.hasPrefix("assembly_hole_series: the axis enters 0 of the 3"), miss)
    }

    func testSlotsAndGrooves() throws {
        let block = try Solid.cuboid(80, 40, 20)
        let top = try topFace(block)
        let out = try block.slot(top, P(0, 0, 10), P(1, 0, 0), 40, .rectangular, [6, 4], tolerance: 1e-3)
        nearRel(try volume(out), 64000 - 24 * 34 - 36 * Double.pi, 1e-6, "slot")
        var left = 0, right = 0, lx = Double.infinity, rx = -Double.infinity
        for f in 0..<(try block.faceCount) {
            let x = try block.faceInnerPoint(f).point.x
            if x < lx { lx = x; left = f }
            if x > rx { rx = x; right = f }
        }
        let tee = try block.slotThrough(top, P(0, 5, 10), P(1, 0, 0), startFace: left, endFace: right, .t, [4, 3, 10, 4], tolerance: 1e-3)
        XCTAssertTrue(try tee.isWatertight())
        nearRel(try volume(tee), 64000 - 52 * 80, 1e-6, "thru slot")
        let dove = try block.slot(top, P(0, 0, 10), P(1, 0, 0), 40, .dovetail, [6, 4, Double.pi / 3], tolerance: 1e-3)
        XCTAssertTrue(try dove.isWatertight())
        XCTAssertLessThan(try volume(dove), 64000 - 24 * 34)

        let shaft = try Solid.cylinder(20, 30)
        var side = -1
        for f in 0..<(try shaft.faceCount) where try shaft.faceKind(f) == "cylinder" { side = f }
        let grooved = try shaft.groove(side, P(0, 0, 15), .rectangular, [4, 2], tolerance: 1e-3)
        nearRel(try volume(grooved), 12000 * Double.pi - 304 * Double.pi, 1e-6, "groove")
        let short = try XCTUnwrap(refusal { _ = try block.slot(top, P(0, 0, 10), P(1, 0, 0), 5, .rectangular, [6, 4]) })
        XCTAssertTrue(short.hasPrefix("slot: the length 5 is no longer than the width 6"), short)
    }
}
