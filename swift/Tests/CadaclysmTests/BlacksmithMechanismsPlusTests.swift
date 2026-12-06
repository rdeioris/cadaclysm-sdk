// Pin-slot joints, joint inference and exploded views over the release library: Python's
// test_cadaclysm_blacksmith.py "a pin-slot pair slides along x then turns about z", "a shaft in
// a plate infers a cylindrical joint and applies it", "an explode lifts then turns the lid and
// plays as an animation" and "explodes refuse in their own words"; every figure is hand-computed.
// The kernel's own correctness is the kernel's tests' job.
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

/// The frame at (x, y, z) on the world's axes.
private func at(_ x: Double, _ y: Double, _ z: Double) throws -> Frame {
    try Frame(SIMD3(x, y, z), SIMD3(1, 0, 0), SIMD3(0, 1, 0), SIMD3(0, 0, 1))
}

private func assertClose(_ got: [Double], _ want: [Double], _ eps: Double, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertEqual(got.count, want.count, file: file, line: line)
    for (g, w) in zip(got, want) { XCTAssertEqual(g, w, accuracy: eps, "\(got) vs \(want)", file: file, line: line) }
}

private func assertClose(_ got: SIMD3<Double>, _ want: SIMD3<Double>, _ eps: Double, file: StaticString = #filePath, line: UInt = #line) {
    assertClose([got.x, got.y, got.z], [want.x, want.y, want.z], eps, file: file, line: line)
}

final class BlacksmithMechanismsPlusTests: XCTestCase {
    func testAPinSlotPairSlidesAlongXThenTurnsAboutZ() throws {
        let cube = try Solid.cuboid(1, 1, 1)
        let arm = try Assembly("arm")
        try arm.place(cube, try at(0, 0, 0), name: "g")
        try arm.place(cube, try at(2, 0, 0), name: "m")
        try arm.link("ground", ["g"])
        try arm.link("moving", ["m"])
        try arm.joint("j", "ground", "moving")
        try arm.pair("j", "pin_slot", try at(0, 0, 0), ranges: [(-10, 10), (nil, nil)])
        _ = try arm.pose([("j", [5, Double.pi / 2])])
        XCTAssertEqual(refusal { _ = try arm.pose([("j", [11, 0])]) }, "posed: value 0 of joint 'j' is 11, outside its range")
    }

    func testAShaftInAPlateInfersACylindricalJointAndAppliesIt() throws {
        let plate = try Solid.cuboid(40, 40, 10).translate(0, 0, 5)
        let holed = try plate.cut(try Solid.cylinder(5, 30).translate(0, 0, -10))
        let shaft = try Solid.cylinder(5, 30)
        let found = try inferJoints(shaft, holed, frameA: try at(0, 0, -10))
        XCTAssertEqual(found.map { $0.kind }, ["cylindrical", "revolute", "revolute", "revolute", "cylindrical", "cylindrical"])
        assertClose(found.map { $0.score }, [0.9, 0.9, 0.9, 0.8, 0.7, 0.7], 1e-12)
        assertClose(found.map { $0.frame.values[2] }, [5, 0, 10, 5, 0, 10], 1e-9)
        for i in [1, 2, 4, 5] {
            XCTAssertNotNil(found[i].edgeB, "\(found[i])")
            XCTAssertNil(found[i].faceB, "\(found[i])")
        }
        XCTAssertTrue(found[3].reason.hasSuffix("held from sliding"), found[3].reason)
        let best = found[0]
        XCTAssertTrue(best.reason.hasPrefix("concentric cylinders"), best.reason)
        assertClose(Array(best.frame.values[0..<3]), [0, 0, 5], 1e-9)
        XCTAssertEqual(abs(best.frame.values[11]), 1, accuracy: 1e-12)
        XCTAssertNotNil(best.faceA)
        XCTAssertNotNil(best.faceB)
        XCTAssertNil(best.edgeA)
        XCTAssertNil(best.edgeB)

        let pickedA = try inferJoints(shaft, holed, frameA: try at(0, 0, -10), pickA: .face(best.faceA!))
        XCTAssertEqual(pickedA.map { $0.kind }, found.map { $0.kind })
        let pickedB = try inferJoints(shaft, holed, frameA: try at(0, 0, -10), pickB: .face(best.faceB!))
        XCTAssertEqual(pickedB.map { $0.kind }, ["cylindrical", "revolute"])

        let rig = try Assembly("rig")
        try rig.place(holed, try at(0, 0, 0), name: "plate")
        try rig.place(shaft, try at(0, 0, -10), name: "shaft")
        try rig.link("ground", ["plate"])
        try rig.link("moving", ["shaft"])
        try rig.joint("j", "ground", "moving")
        try rig.pairCandidate("j", best)
        _ = try rig.pose([("j", [3, 0])])

        XCTAssertEqual(refusal { _ = try inferJoints(shaft, holed, pickA: .face(50)) }, "infer_joints: face 50 of 3 on a")
    }

    func testAnExplodeLiftsThenTurnsTheLidAndPlaysAsAnAnimation() throws {
        let cube = try Solid.cuboid(2, 2, 2)
        let box = try Assembly("box")
        let base = try box.place(cube, try at(0, 0, 0), name: "base")
        let lid = try box.place(cube, try at(0, 0, 2), name: "lid")
        XCTAssertEqual(try box.explodeStep("e", [lid], .translate, direction: SIMD3(0, 0, 1), amount: 10), 0)
        XCTAssertEqual(try box.explodeStep("e", [lid], .rotate, direction: SIMD3(0, 0, 1), amount: Double.pi / 2,
                                           pivot: SIMD3(-1, 0, 3)), 1)
        XCTAssertEqual(try box.explodeStepCount("e"), 2)
        assertClose(Array(try box.explodedPlacements("e", 0.5)[1][0..<3]), [0, 0, 7], 1e-12)
        let full = try box.explodedPlacements("e", 2)
        assertClose(full[0], try at(0, 0, 0).values, 1e-12)
        assertClose(full[1], [-1, 1, 12, 0, 1, 0, -1, 0, 0, 0, 0, 1], 1e-12)

        let trails = try box.explodeTrails("e")
        XCTAssertEqual(trails.map { $0.count }, [1, 20])
        assertClose(trails[1][0], SIMD3(0, 0, 2), 1e-12)
        assertClose(trails[1][1], SIMD3(0, 0, 12), 1e-12)
        assertClose(trails[1].last!, SIMD3(-1, 1, 12), 1e-12)
        XCTAssertEqual(try box.explodeTrail("e", 1).count, 20)

        let animation = try box.explodeAnimation("e", secondsPerStep: 2)
        XCTAssertEqual(try animation.targets, ["lid"])
        XCTAssertEqual(try animation.count, 2)
        let m = try animation.placementAt("lid", 4)   // column-major: m[col * 4 + row]
        let carried = (0..<3).map { m[8 + $0] * 2 + m[12 + $0] }
        assertClose(carried, [-1, 1, 12], 1e-9)

        try box.place(cube, try at(6, 0, 0), name: "side")
        try box.explodeStep("r", [base, "side"], .radial, direction: SIMD3(0, 0, 1), amount: 4, pivot: SIMD3(0, 0, 0))
        let radial = try box.explodedPlacements("r", 1)
        assertClose(Array(radial[0][0..<3]), [0, 0, 0], 1e-12)
        assertClose(Array(radial[2][0..<3]), [10, 0, 0], 1e-12)
    }

    func testExplodesRefuseInTheirOwnWords() throws {
        let cube = try Solid.cuboid(2, 2, 2)
        let box = try Assembly("box")
        try box.place(cube, try at(0, 0, 0), name: "base")
        let lid = try box.place(cube, try at(0, 0, 2), name: "lid")
        XCTAssertEqual(refusal { try box.explodeStep("r", [lid], .radial, direction: SIMD3(0, 0, 1), amount: 1) },
                       "explode_step: a radial step needs a pivot")
        XCTAssertEqual(refusal { _ = try box.explodeStepCount("e") }, "explode_step_count: assembly 'box' has no explode named 'e'")
        try box.explodeStep("e", [lid], .translate, direction: SIMD3(0, 0, 1), amount: 1)
        XCTAssertEqual(refusal { _ = try box.explodedPlacements("e", 1.5) }, "exploded_placements: t is 1.5, outside [0, 1]")
        XCTAssertEqual(refusal { _ = try box.explodeAnimation("e", secondsPerStep: 0) },
                       "explode_animation: seconds_per_step must be positive and finite")
    }
}
