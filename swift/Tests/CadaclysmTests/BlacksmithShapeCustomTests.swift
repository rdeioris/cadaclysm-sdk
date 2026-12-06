// B-spline restriction, quadrics as revolutions, the healing pipeline, placements made rigid, and
// the assembly editor (OCCT's ShapeCustom, ShapeProcess, PurgeLocations and XCAFDoc_Editor rows):
// Python's TestShapeCustom, the same figures. @testable and the C module for the assembly's
// part placements, which the wrapper does not bind.
@testable import Blacksmith
import CCadaclysmBlacksmith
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

private func assertBounds(_ solid: Solid, _ lo: Double, _ hi: Double, within: Double,
                          file: StaticString = #filePath, line: UInt = #line) throws {
    let (a, b) = try solid.bounds
    let got = [a.x, a.y, a.z, b.x, b.y, b.z]
    let want = [lo, lo, lo, hi, hi, hi]
    XCTAssertTrue(zip(got, want).allSatisfy { abs($0 - $1) <= within }, "\(got)", file: file, line: line)
}

private func identityFrame(_ x: Double) throws -> Frame {
    try Frame(values: [x, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1])
}

final class BlacksmithShapeCustomTests: XCTestCase {
    /// The five report doubles, every figure different, so a swapped column cannot read back (the
    /// sphere below refits one surface and one curve, which a swap would not show).
    func testTheRestrictDecoderReadsEveryColumnOfDistinctRows() {
        XCTAssertEqual(RestrictReport([0.5, 2, 3, 0.25, 4]),
                       RestrictReport(tolerance: 0.5, surfaces: 2, curves: 3, maxDeviation: 0.25, refused: 4))
    }

    func testASphereAsNurbsRestrictedToC1() throws {
        let ball = try Solid.sphere(3).convertToNurbs("all")
        let (out, r) = try ball.restrictBsplines(maxDegree: 3, maxSegments: 64, continuity: 1, tolerance: 1e-3)
        XCTAssertTrue(r.surfaces >= 1 && r.refused == 0, "\(r)")
        XCTAssertTrue(r.maxDeviation > 0 && r.maxDeviation <= 1e-3, "\(r)")
        XCTAssertEqual(r.tolerance, 1e-3)
        // The box, not the volume: the integrator is slow on a refit of 32 spans each way.
        try assertBounds(out, -3, 3, within: 2e-3)
        let again = try out.restrictBsplines(maxDegree: 3, maxSegments: 64, continuity: 1, tolerance: 1e-3).1
        XCTAssertEqual([again.surfaces, again.curves, again.refused], [0, 0, 0])
        let refused = refusal { _ = try ball.restrictBsplines(maxDegree: 2, continuity: 2) } ?? ""
        XCTAssertTrue(refused.hasPrefix("restrict_bsplines: the degree cap must be higher"), refused)
    }

    func testQuadricsSpunAndRecognizedBack() throws {
        let c = try Solid.cylinder(2, 5)
        let spun = try c.convertToRevolution()
        XCTAssertEqual(spun.converted, 1)
        XCTAssertEqual(try (0..<spun.faceCount).filter { try spun.faceKind($0) == "revolution" }.count, 1)
        XCTAssertEqual((try spun.mass() as Mass).volume, (try c.mass() as Mass).volume, accuracy: 1e-6)
        let (back, report) = try spun.process(#"[{"op": "recognize", "tolerance": 1e-4, "name": "elementary"}]"#)
        XCTAssertEqual(report.count, 1)
        XCTAssertEqual(report.first?["op"] as? String, "recognize")
        XCTAssertEqual(report.first?["name"] as? String, "elementary")
        XCTAssertEqual(report.first?["changed"] as? Int, 1)
        XCTAssertEqual(try (0..<back.faceCount).filter { try back.faceKind($0) == "cylinder" }.count, 1)
    }

    func testAPipelineRunsInOrderAndRefusesByStep() throws {
        let box = try Solid.cuboid(2, 2, 2)
        let (out, report) = try box.process(#"{"name": "export", "steps": [{"op": "heal"}, "#
            + #"{"op": "convert_to_nurbs", "level": "all"}, {"op": "restrict_bsplines", "max_degree": 3, "continuity": 1}]}"#)
        XCTAssertEqual(report.map { $0["op"] as? String }, ["heal", "convert_to_nurbs", "restrict_bsplines"])
        XCTAssertEqual(report[1]["changed"] as? Int, 6)
        XCTAssertEqual(report[0]["changed"] as? Int, 0)
        XCTAssertEqual(try out.faceCount, 6)
        try assertBounds(out, -1, 1, within: 1e-6)
        // The same steps as Swift arrays and dictionaries.
        let (_, again) = try box.process([["op": "heal"], ["op": "convert_to_nurbs", "level": "all"]])
        XCTAssertEqual(again.map { $0["changed"] as? Int }, [0, 6])
        let melt = refusal { _ = try box.process([["op": "heal"], ["op": "melt"]]) } ?? ""
        XCTAssertTrue(melt.hasPrefix("process: step 1: no operator `melt`"), melt)
        let size = refusal { _ = try box.process(#"[{"op": "heal", "size": 1}]"#) } ?? ""
        XCTAssertTrue(size.hasPrefix("process: step 0: `heal` has no parameter `size`"), size)
    }

    func testAScaledPlacementPurged() throws {
        let box = try Solid.cuboid(1, 2, 3)
        let (baked, rigid) = try box.purgePlacement([2, 0, 0, 1, 0, -1, 0, 1, 0, 0, 1, 1, 0, 0, 0, 1])
        XCTAssertEqual(baked.inexactTrims, 0)
        let r = rigid.rows
        let det = r[0] * (r[5] * r[10] - r[6] * r[9]) - r[1] * (r[4] * r[10] - r[6] * r[8])
            + r[2] * (r[4] * r[9] - r[5] * r[8])
        XCTAssertTrue(try rigid.isRigid())
        XCTAssertEqual(det, 1, accuracy: 1e-12)
        XCTAssertEqual((try baked.transform(rigid).mass() as Mass).volume, 12, accuracy: 1e-9)
        let (_, rest) = try box.purgePlacement(try Transform.translation(SIMD3(1, 2, 3)))
        let want: [Double] = [1, 0, 0, 1, 0, 1, 0, 2, 0, 0, 1, 3, 0, 0, 0, 1]
        XCTAssertTrue(zip(rest.rows, want).allSatisfy { abs($0 - $1) <= 1e-12 }, "\(rest.rows)")
        let singular = refusal { _ = try box.purgePlacement([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1]) } ?? ""
        XCTAssertTrue(singular.hasPrefix("purge_placement: "), singular)
    }

    func testAnAssemblyExpandsCompoundsAndRescales() throws {
        let one = try Solid.cuboid(1, 1, 1)
        let two = try one.join(try one.translate(5, 0, 0))
        let asm = try Assembly("top")
        _ = try asm.place(two, try identityFrame(10), name: "pair")
        _ = try asm.place(one, try identityFrame(0), name: "one")
        XCTAssertEqual(try asm.expand("one"), 0)
        XCTAssertEqual(try asm.expand(), 1)
        XCTAssertEqual(try asm.parts(), ["pair/pair 1", "pair/pair 2", "one"])
        XCTAssertEqual(try asm.expand(), 0)
        let nope = refusal { _ = try asm.expand("nope") } ?? ""
        XCTAssertTrue(nope.hasPrefix("expand: assembly 'top' has no placement named 'nope'"), nope)
        try asm.rescale(10)
        let count = Int(cadaclysm_blacksmith_assembly_part_count(try asm.h()))
        var frames = [Double](repeating: 0, count: 12 * count)
        XCTAssertTrue(cadaclysm_blacksmith_assembly_part_placements(try asm.h(), &frames, frames.count))
        let xs = (0..<count).map { frames[12 * $0] }
        XCTAssertEqual(xs.count, 3)
        XCTAssertTrue(zip(xs, [100.0, 100, 0]).allSatisfy { abs($0 - $1) <= 1e-9 }, "\(xs)")
        let zero = refusal { try asm.rescale(0) } ?? ""
        XCTAssertTrue(zero.hasPrefix("rescale: the factor must be positive"), zero)
    }
}
