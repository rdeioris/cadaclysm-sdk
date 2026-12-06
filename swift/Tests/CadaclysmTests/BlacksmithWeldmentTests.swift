// Frames and weldments over the release library: Python's test_cadaclysm_blacksmith.py
// "the section table draws its sections", "a table top frame matches a hand calculation" and
// "a frame's joints, caps, gussets and welds" -- an 800 x 500 table top of SHS 40x40x3, mitred,
// with an RHS 40x20x2 stretcher across the middle; every figure is a closed form written out
// here. The kernel's own correctness is the kernel's tests' job.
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

/// A hollow section's area as EN 10219 rounds its corners (outer radius 2t, inner t).
private func hollow(_ h: Double, _ b: Double, _ t: Double) -> Double {
    2 * t * (h + b - 2 * t) - (4 - Double.pi) * ((2 * t) * (2 * t) - t * t)
}

private func volume(_ solid: Solid) throws -> Double {
    let mass: Mass = try solid.mass()
    return mass.volume
}

/// The table top: four mitred SHS rails (members 0-3) and the stretcher (member 4).
private func topFrame() throws -> Weldment {
    let c: [SIMD3<Double>] = [[0, 0, 0], [800, 0, 0], [800, 500, 0], [0, 500, 0]]
    let w = try Weldment()
    XCTAssertEqual(try w.add(try Profile.section("SHS 40x40x3"), (0..<4).map { (c[$0], c[($0 + 1) % 4]) }), 0)
    XCTAssertEqual(try w.add(try Profile.section("RHS 40x20x2"), [([400, 0, 0], [400, 500, 0])]), 4)
    return w
}

final class BlacksmithWeldmentTests: XCTestCase {
    func testTheSectionTableDrawsItsSections() throws {
        let names = try sectionNames()
        XCTAssertGreaterThan(names.count, 40)
        XCTAssertTrue(names.contains("SHS 40x40x3"))
        let s = try section("shs40x40x3")
        XCTAssertEqual(s.kind, .squareTube)
        XCTAssertEqual(s.h, 40)
        XCTAssertEqual(s.b, 40)
        XCTAssertEqual(s.t, 3)
        XCTAssertEqual(s.r1, 6)
        let area = try Profile.section("SHS 40x40x3").areaProperties().area
        XCTAssertEqual(area, hollow(40, 40, 3), accuracy: 1e-9 * area)
        let custom = try Profile.sectionCustom(.squareTube, 40, 40, 3, r1: 6, r2: 3)
        XCTAssertEqual(try custom.areaProperties().area, area, accuracy: 1e-9 * area)
        let missing = refusal { _ = try section("SHS 1x1x1") }
        XCTAssertTrue(missing?.hasPrefix("section_dimensions: ") ?? false, missing ?? "no refusal")
        let profile = refusal { _ = try Profile.section("nothing") }
        XCTAssertTrue(profile?.hasPrefix("section_profile: ") ?? false, profile ?? "no refusal")
    }

    func testATableTopFrameMatchesAHandCalculation() throws {
        let w = try topFrame()
        let m = try w.members()
        XCTAssertEqual(try w.count, 5)
        XCTAssertEqual(m.count, 5)
        // Mitred corners: each rail runs long point to long point, the span plus 2 x 20.
        for (i, span) in [800.0, 500, 800, 500].enumerated() {
            XCTAssertEqual(m[i].length, span + 40, accuracy: 1e-9, "\(i)")
            XCTAssertEqual(m[i].angles.start, Double.pi / 4, accuracy: 1e-12, "\(i)")
            XCTAssertEqual(m[i].angles.end, Double.pi / 4, accuracy: 1e-12, "\(i)")
            XCTAssertNil(m[i].restsOn.start)
            XCTAssertNil(m[i].restsOn.end)
            XCTAssertEqual(m[i].group, 0)
            let want = hollow(40, 40, 3) * span
            XCTAssertEqual(try volume(try w.member(i)), want, accuracy: 1e-7 * want, "\(i)")
        }
        // The stretcher stops on the long rails' inner faces, 20 in from each line.
        let s = m[4]
        XCTAssertEqual(s.length, 460, accuracy: 1e-9)
        XCTAssertEqual(s.angles.start, 0)
        XCTAssertEqual(s.angles.end, 0)
        XCTAssertEqual(s.restsOn.start, 0)
        XCTAssertEqual(s.restsOn.end, 2)
        XCTAssertEqual(s.group, 1)
        XCTAssertEqual(s.start, [400, 0, 0])
        XCTAssertEqual(s.end, [400, 500, 0])
        for (k, v) in [0.0, 0, 1, 0, 1, 0].enumerated() {
            XCTAssertEqual(s.frame.values[6 + k], v, accuracy: 1e-12, "y up, z along the member: \(k)")
        }
        let stretcher = hollow(40, 20, 2) * 460
        XCTAssertEqual(try volume(try w.member(4)), stretcher, accuracy: 1e-7 * stretcher)

        // The cut list: two long rails, two short ones, the stretcher.
        let solids = try w.solids()
        let cl = try cutList(solids, tags: Array(repeating: "rail", count: 4) + ["stretcher"])
        XCTAssertEqual(cl.groups.count, 3)
        let by = Dictionary(uniqueKeysWithValues: cl.groups.map { ($0.bodies, $0) })
        XCTAssertEqual(Set(by.keys), [[0, 2], [1, 3], [4]])
        let long = try XCTUnwrap(by[[0, 2]]), short = try XCTUnwrap(by[[1, 3]]), cross = try XCTUnwrap(by[[4]])
        XCTAssertEqual(long.length, 840, accuracy: 1e-6)
        XCTAssertEqual(long.angles.low, Double.pi / 4, accuracy: 1e-9)
        XCTAssertEqual(long.angles.high, Double.pi / 4, accuracy: 1e-9)
        XCTAssertEqual(short.length, 540, accuracy: 1e-6)
        XCTAssertEqual(short.tag, "rail")
        XCTAssertEqual(cross.length, 460, accuracy: 1e-6)
        XCTAssertEqual(cross.angles.low, 0, accuracy: 1e-9)
        XCTAssertEqual(cross.angles.high, 0, accuracy: 1e-9)
        XCTAssertEqual(cross.tag, "stretcher")
        let lines = cl.csv.split(separator: "\n")
        XCTAssertEqual(lines.first, "item,quantity,tag,length,angle1,angle2,volume,bodies")
        XCTAssertEqual(lines.count, 4)
        let tags = refusal { _ = try cutList(solids, tags: ["a"]) }
        XCTAssertTrue(tags?.contains("tags") ?? false, tags ?? "no refusal")

        // Body matching: the far long rail is the near one turned half round.
        XCTAssertNotNil(try solids[0].coincidenceTransform(solids[2]))
        XCTAssertNil(try solids[0].coincidenceTransform(solids[1]))
    }

    func testAFramesJointsCapsGussetsAndWelds() throws {
        let w = try topFrame()
        // The stretcher's end weld on rail 0: round the RHS 40x20x2 outline (corner radius 4).
        let straight = 2.0 * (40 - 8) + 2 * (20 - 8)
        let weld = try w.weld(0, 4, size: 3)
        let want = straight + 2 * Double.pi * 4
        XCTAssertEqual(weld.length, want, accuracy: 1e-9 * want)
        let bad = refusal { _ = try w.weld(1, 4, size: 3) }
        XCTAssertTrue(bad?.hasPrefix("weldment_weld: ") ?? false, bad ?? "no refusal")
        // A gusset in the corner of rail 0 and the stretcher.
        let g = try w.gusset(0, 4, legA: 100, legB: 100, thickness: 4, chamfer: 10)
        let plate = (5000.0 - 50) * 4
        XCTAssertEqual(try volume(g), plate, accuracy: 1e-9 * plate)
        // Butt the first corner: rail 0 runs through, rail 3 stops on it.
        try w.trim(0, 3, .butt)
        let m = try w.members()
        XCTAssertEqual(m[0].angles.start, 0)
        XCTAssertEqual(m[3].restsOn.end, 0)
    }
}
