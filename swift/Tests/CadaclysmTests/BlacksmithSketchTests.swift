// The 2D constraint sketcher over the release library: Python's test_cadaclysm_blacksmith.py,
// "Sketch: the 2D constraint sketcher", facts S1-S8 and S10-S12 ported value for value.
@testable import Blacksmith
import CCadaclysmBlacksmith
import Foundation
import XCTest

/// The refusal `body` raised: its message and ids, or nil when it did not throw a BuildError.
private func refusal(_ body: () throws -> Void) -> (message: String, ids: [UInt32])? {
    do {
        try body()
    } catch let error as BuildError {
        return (error.message, error.ids)
    } catch {
        return ("not a BuildError: \(error)", [])
    }
    return nil
}

private func near(_ p: SIMD2<Double>, _ x: Double, _ y: Double, _ tol: Double = 1e-9,
                  file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertEqual(p.x, x, accuracy: tol, file: file, line: line)
    XCTAssertEqual(p.y, y, accuracy: tol, file: file, line: line)
}

final class BlacksmithSketchTests: XCTestCase {
    private let origin = SIMD2<Double>(0, 0)

    // S1
    func testASketchDimensionsAPlateAndExtrudesIt() throws {
        let s = try Sketch()
        let (corners, sides) = try s.addRectAt(origin, SIMD2(40, 30))
        XCTAssertEqual(corners.count, 4)
        XCTAssertEqual(sides.count, 4)
        try s.fix(corners[0])
        let width = try s.length(sides[0], 60)
        try s.length(sides[1], 30)
        let hole = try s.addCircle(try s.addPoint(30, 15), 5)
        try s.radiusOf(hole, 5)
        let report = try s.solve()
        XCTAssertTrue(report.converged)
        XCTAssertEqual(report.status, "converged")
        XCTAssertEqual(report.ids, [])
        near(try s.point(corners[1]), 60, 0)
        XCTAssertEqual(try s.constraintKind(width), "length")
        XCTAssertEqual(try s.constraintValue(width), 60)
        let dof = try s.diagnose()
        XCTAssertEqual(dof.free, 2)
        XCTAssertEqual(dof.state, "under")
        let profiles = try s.profiles(tolerance: 1e-9)
        XCTAssertEqual(profiles.count, 1)
        let solid = try Solid.extrude(profiles[0], try Frame.xy(), 10)
        let mass: Mass = try solid.mass()
        XCTAssertGreaterThan(mass.volume, 0)
    }

    // S2
    func testAConflictIsRefusedWithIds() throws {
        let s = try Sketch()
        let (corners, sides) = try s.addRectAt(origin, SIMD2(40, 30))
        try s.fix(corners[0])
        try s.length(sides[0], 40)
        try s.length(sides[1], 30)
        let conflict = try XCTUnwrap(refusal { try s.distance(corners[0], corners[2], 10) })
        XCTAssertNotNil(conflict)
        XCTAssertTrue(conflict.message.hasPrefix("sketch_constrain: over-constrained"), conflict.message)
        XCTAssertEqual(conflict.ids, [0, 1, 5, 6])
        XCTAssertEqual(try s.constraints().count, 7)

        let removal = try XCTUnwrap(refusal { try s.removeEntity(corners[0]) })
        XCTAssertNotNil(removal)
        XCTAssertTrue(removal.message.hasPrefix("sketch_remove_entity: point"), removal.message)
        XCTAssertEqual(removal.ids.sorted(), [sides[0], sides[3]].sorted())

        let unknown = try XCTUnwrap(refusal { _ = try s.kind(9999) })
        XCTAssertNotNil(unknown)
        XCTAssertTrue(unknown.message.contains("sketch_kind"), unknown.message)
        XCTAssertEqual(unknown.ids, [])

        s.close()
        XCTAssertTrue(s.isClosed)
        XCTAssertEqual(refusal { _ = try s.solve() }?.message, "sketch: closed")
        s.close()
    }

    // S3
    func testDragMovesThePointItHolds() throws {
        let s = try Sketch()
        let (corners, _) = try s.addRectAt(origin, SIMD2(40, 30))
        let report = try s.drag([corners[0]: SIMD2(5, 5)])
        XCTAssertTrue(report.converged)
        XCTAssertEqual(report.ids, [])
        near(try s.point(corners[0]), 5, 5)
        XCTAssertEqual(try s.point(corners[1]).y, 5, accuracy: 1e-9)
    }

    // S4
    func testAReferenceFollowsItsSource() throws {
        let plate = try Sketch()
        let (corners, sides) = try plate.addRectAt(origin, SIMD2(40, 30))
        try plate.fix(corners[0])
        let width = try plate.length(sides[0], 40)
        try plate.length(sides[1], 30)

        let boss = try Sketch()
        let edge = try boss.reference(plate, sides[1])
        XCTAssertTrue(boss.isReference(edge))
        XCTAssertTrue(boss.isConstruction(edge))
        let o = try boss.addPoint(130, 15)
        let hole = try boss.addCircle(o, 12)
        try boss.radiusOf(hole, 12)
        try boss.pointLineDistance(o, edge, 100)
        XCTAssertEqual(try boss.point(o).x, 140, accuracy: 1e-9)
        XCTAssertEqual(try boss.profiles(tolerance: 1e-9).count, 1)

        XCTAssertTrue(try plate.setValue(width, 60).converged)
        let update = try boss.updateReference(edge, plate)
        XCTAssertTrue(update.converged)
        XCTAssertEqual(update.ids, [])
        XCTAssertEqual(try boss.point(o).x, 160, accuracy: 1e-9)

        let notRef = try XCTUnwrap(refusal { try boss.updateReference(o, plate) })
        XCTAssertTrue(notRef.message.hasPrefix("sketch_update_reference: entity"), notRef.message)
        XCTAssertEqual(notRef.ids, [])
        let selfRef = try XCTUnwrap(refusal { try boss.reference(boss, o) })
        XCTAssertTrue(selfRef.message.contains("cannot reference itself"), selfRef.message)
    }

    // S5
    func testASketchComesFromAProfileAndKeepsItsTangents() throws {
        let slot = try Profile.slot(origin, 60, 8)
        let s = try Sketch.fromProfile(slot, tolerance: 1e-9)
        let tangents = try s.constraints().filter { try s.constraintKind($0) == "tangent" }
        XCTAssertEqual(tangents.count, 4)
        for t in tangents { XCTAssertTrue(s.isJointTangent(t)) }
        XCTAssertEqual(try s.diagnose().free, 4)
    }

    // S6
    func testASketchReadsBackWhatItHolds() throws {
        let s = try Sketch()
        let a = try s.addPoint(0, 0)
        let b = try s.addPoint(10, 0)
        let line = try s.addLine(a, b)
        XCTAssertEqual(try s.kind(a), "point")
        XCTAssertEqual(try s.kind(line), "line")
        XCTAssertEqual(try s.entities(), [a, b, line].sorted())
        XCTAssertEqual(try s.ends(line), [a, b])

        let c = try s.addCircle(try s.addPoint(0, 5), 3)
        XCTAssertEqual(try s.radius(c), 3)
        try s.setRadius(c, 4)
        XCTAssertEqual(try s.radius(c), 4)
        try s.setPoint(b, 12, 0)
        near(try s.point(b), 12, 0)
        try s.setConstruction(c)
        XCTAssertTrue(s.isConstruction(c))
        XCTAssertFalse(s.isReference(c))

        let h = try s.horizontal(a, b)
        XCTAssertEqual(try s.constraintKind(h), "horizontal")
        XCTAssertEqual(try s.constraintRefs(h), [a, b])
        XCTAssertNil(try s.constraintValue(h))
        XCTAssertFalse(try s.constraintDriving(h))
        XCTAssertEqual(try s.constraintSense(h), "auto")

        let d = try s.distance(a, b, 15, driving: false)
        XCTAssertEqual(try s.constraintValue(d), 15)
        XCTAssertFalse(try s.constraintDriving(d))
        XCTAssertEqual(try s.measure(d), 12, accuracy: 1e-12)
        XCTAssertTrue(try s.setDriving(d, true).converged)
        XCTAssertTrue(try s.constraintDriving(d))
        XCTAssertEqual(try s.constraintValue(d)!, 12, accuracy: 1e-9)
        XCTAssertTrue(try s.setValue(d, 20).converged)
        XCTAssertEqual(try s.measure(d), 20, accuracy: 1e-9)

        let dragged = try s.drag([b: SIMD2(25, 5)])
        XCTAssertTrue(["converged", "conflicting", "diverged"].contains(dragged.status))

        XCTAssertEqual(try s.constraints(), [h, d].sorted())
        try s.remove(h)
        XCTAssertEqual(try s.constraints(), [d])
        XCTAssertEqual(try s.removeEntity(line), [d])
        XCTAssertFalse(try s.entities().contains(a), "its ends went with it")
        XCTAssertEqual(try s.constraints(), [])

        let bez = try s.addBezier(try s.addPoint(0, 0), SIMD2(1, 1), SIMD2(2, 1), SIMD2(3, 0))
        XCTAssertEqual(try s.kind(bez), "free_curve")
        XCTAssertEqual(try s.ends(bez).count, 4)
        XCTAssertEqual(try s.openChains(tolerance: 1e-9).count, 1)

        XCTAssertNotNil(refusal { _ = try s.kind(9999) })
        let sideways = try XCTUnwrap(refusal { try s.tangent(bez, c, sense: "sideways") })
        XCTAssertTrue(sideways.message.contains("sense"), sideways.message)
        for word in ["auto", "positive", "negative", "sideways"] {
            XCTAssertTrue(sideways.message.contains(word), sideways.message)
        }
    }

    // S7
    func testTangentAtEndReadsItsEnd() throws {
        let s = try Sketch()
        let start = try s.addPoint(0, 0)
        let bez = try s.addBezier(start, SIMD2(1, 1), SIMD2(2, 1), SIMD2(3, 0))
        let p = try s.addPoint(8, 0)
        let q = try s.addPoint(8, 4)
        let line = try s.addLine(p, q)
        let atEnd = try s.tangentAtEnd(bez, line, end: "end")
        XCTAssertEqual(try s.constraintEnd(atEnd), "end")
        let line2 = try s.addLine(try s.addPoint(20, 0), try s.addPoint(20, 4))
        let atStart = try s.tangentAtEnd(bez, line2)
        XCTAssertEqual(try s.constraintEnd(atStart), "start")
        XCTAssertEqual(try s.constraintEnd(try s.length(line, 4)), "start")
        XCTAssertEqual(refusal { _ = try s.constraintEnd(999) }?.message, "sketch_constraint_end: no constraint 999")
    }

    // S8
    func testNurbsAndFinite() throws {
        let s = try Sketch()
        let start = try s.addPoint(0, 0)
        let pts: [SIMD2<Double>] = [SIMD2(1, 2), SIMD2(3, 2), SIMD2(4, 0)]
        let knots: [Double] = [0, 0, 0, 0.5, 1, 1, 1]
        let bad = try XCTUnwrap(refusal { try s.addNurbs(start, points: pts, knots: knots, degree: 2, weights: [1, 1, 1]) })
        XCTAssertTrue(bad.message.contains("sketch_add_nurbs"), bad.message)
        let curve = try s.addNurbs(start, points: pts, knots: knots, degree: 2, weights: [1, 0.5, 0.5, 1])
        XCTAssertEqual(try s.kind(curve), "free_curve")
        XCTAssertEqual(try s.ends(curve).count, 4)
        XCTAssertEqual(try s.ends(curve).first, start)

        let t = try Sketch()
        let nan = try XCTUnwrap(refusal { try t.addPoint(.nan, 0) })
        XCTAssertEqual(nan.message, "sketch_add_point: the coordinates must be finite")
        XCTAssertEqual(try t.entities(), [])
    }

    // S10
    func testSenseSidesAndUnknownConstraintReads() throws {
        for (sense, y) in [("positive", 3.0), ("negative", -3.0)] {
            let s = try Sketch()
            let a = try s.addPoint(0, 0)
            let b = try s.addPoint(10, 0)
            let line = try s.addLine(a, b)
            try s.fix(a)
            try s.fix(b)
            let p = try s.addPoint(4, y > 0 ? 1 : -1)
            try s.pointLineDistance(p, line, 3, sense: sense)
            XCTAssertTrue(try s.solve().converged)
            XCTAssertEqual(try s.point(p).y, y, accuracy: 1e-6, sense)
        }
        let s = try Sketch()
        let vr = refusal { _ = try s.constraintValue(999) }
        XCTAssertTrue(try XCTUnwrap(vr).message.contains("999"))
        let dr = refusal { _ = try s.constraintDriving(999) }
        XCTAssertTrue(try XCTUnwrap(dr).message.contains("999"))
    }

    // S11
    func testDiagnosisListsNameRedundantAndConflicting() throws {
        let s = try Sketch()
        let (corners, sides) = try s.addRectAt(origin, SIMD2(40, 30))
        try s.fix(corners[0])
        try s.length(sides[0], 40)
        try s.length(sides[1], 30)
        let h = try s.horizontal(corners[3], corners[2])
        XCTAssertEqual(h, 7)
        let dof = try s.diagnose()
        XCTAssertEqual(dof.free, 0)
        XCTAssertEqual(dof.state, "full")
        XCTAssertEqual(dof.redundant, [7])
        XCTAssertEqual(dof.conflicting, [])
        XCTAssertEqual(dof.parts.count, 1)
        let part = dof.parts[0]
        XCTAssertEqual(part.free, 0)
        XCTAssertEqual(part.state, "full")
        XCTAssertEqual(part.redundant, [7])
        XCTAssertEqual(part.conflicting, [])
        XCTAssertEqual(part.constraints, [0, 1, 2, 3, 5, 6, 7])
    }

    // S12
    func testASetValueThatCannotConvergeIsRefusedWithItsIds() throws {
        let s = try Sketch()
        let a = try s.addPoint(0, 0)
        let b = try s.addPoint(1, 0)
        let c = try s.addPoint(0, 1)
        try s.distance(a, b, 1)
        try s.distance(b, c, 1)
        let d3 = try s.distance(a, c, 1)
        let diverged = try XCTUnwrap(refusal { _ = try s.setValue(d3, 10) })
        XCTAssertTrue(diverged.message.hasPrefix("sketch_set_value: the solve did not converge"), diverged.message)
        XCTAssertEqual(diverged.ids, [2, 0, 1])
        XCTAssertTrue(try s.solve().converged)
    }

    // The drag rule: ascending ids, whatever order the dictionary walks its keys in.
    func testDragSendsItsPointIdsAscending() throws {
        var moves: [UInt32: SIMD2<Double>] = [:]
        let ids: [UInt32] = [40, 7, 1000, 3, 21, 512, 0, 99, 64, 8]
        for id in ids { moves[id] = SIMD2(Double(id), 0) }
        XCTAssertEqual(sketchDragIDs(moves), ids.sorted())
        let s = try Sketch()
        let (corners, _) = try s.addRectAt(origin, SIMD2(40, 30))
        let report = try s.drag([corners[2]: SIMD2(41, 31), corners[0]: SIMD2(-1, -1), corners[1]: SIMD2(41, -1)])
        XCTAssertTrue(report.converged)
    }

    // Counts and codes arrive as doubles: whole, in i32 range, or the call is refused naming itself.
    func testReportNumbersAreConvertedExactly() throws {
        XCTAssertEqual(try sketchWhole(3, "sketch_solve"), 3)
        XCTAssertEqual(try sketchWhole(Double(Int32.max), "sketch_solve"), Int(Int32.max))
        for bad in [Double.nan, .infinity, 2.5, -1, Double(Int32.max) + 1] {
            let refused = refusal { _ = try sketchWhole(bad, "sketch_diagnose") }
            XCTAssertTrue(try XCTUnwrap(refused).message.hasPrefix("sketch_diagnose: the library answered"), "\(bad)")
        }
    }

    // Every constraint method on geometry of its own, so none is refused: each reads back its
    // kind and refs (and value), and the wrapper's kind table matches the header's codes.
    func testEveryConstraintMethodAddsItsKind() throws {
        let headerCodes: [(Int32, String)] = [
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_COINCIDENT, "coincident"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_POINT_ON_LINE, "point_on_line"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_POINT_ON_CIRCLE, "point_on_circle"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_HORIZONTAL, "horizontal"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_VERTICAL, "vertical"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_PARALLEL, "parallel"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_PERPENDICULAR, "perpendicular"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_COLLINEAR, "collinear"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_TANGENT, "tangent"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_TANGENT_AT_END, "tangent_at_end"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_CONCENTRIC, "concentric"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_EQUAL_LENGTH, "equal_length"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_EQUAL_RADIUS, "equal_radius"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_MIDPOINT, "midpoint"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_SYMMETRIC, "symmetric"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_FIX, "fix"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_DISTANCE, "distance"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_POINT_LINE_DISTANCE, "point_line_distance"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_LINE_DISTANCE, "line_distance"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_CIRCLE_LINE_DISTANCE, "circle_line_distance"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_CIRCLE_DISTANCE, "circle_distance"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_HORIZONTAL_DISTANCE, "horizontal_distance"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_VERTICAL_DISTANCE, "vertical_distance"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_LENGTH, "length"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_ANGLE, "angle"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_RADIUS, "radius"),
            (CADACLYSM_BLACKSMITH_SKETCH_CONSTRAINT_DIAMETER, "diameter"),
        ]
        XCTAssertEqual(headerCodes.count, 27)
        for (code, name) in headerCodes {
            XCTAssertEqual(sketchConstraintKinds[Int(code)], name, "the wrapper's table at the header's code for \(name)")
        }

        let s = try Sketch()
        var ox: Double = 0
        func place() { ox += 100 }
        func pt(_ x: Double, _ y: Double) throws -> UInt32 { try s.addPoint(ox + x, y) }
        func line(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) throws -> UInt32 {
            try s.addLine(try pt(x0, y0), try pt(x1, y1))
        }
        func circle(_ x: Double, _ y: Double, _ r: Double) throws -> UInt32 { try s.addCircle(try pt(x, y), r) }
        func readBack(_ kind: String, _ refs: [UInt32], _ id: UInt32, value: Double? = nil, sense: String? = nil) throws {
            XCTAssertEqual(try s.constraintKind(id), kind)
            XCTAssertEqual(try s.constraintRefs(id), refs, kind)
            XCTAssertEqual(try s.constraintValue(id), value, kind)
            if let sense { XCTAssertEqual(try s.constraintSense(id), sense, kind) }
            XCTAssertTrue(try s.solve().converged, kind)
        }

        place()
        var r: [UInt32] = [try pt(0, 0), try pt(1, 1)]
        try readBack("coincident", r, try s.coincident(r[0], r[1]))
        place()
        r = [try pt(3, 2), try line(0, 0, 10, 0)]
        try readBack("point_on_line", r, try s.pointOnLine(r[0], r[1]))
        place()
        r = [try pt(6, 1), try circle(0, 0, 5)]
        try readBack("point_on_circle", r, try s.pointOnCircle(r[0], r[1]))
        place()
        r = [try pt(0, 0), try pt(5, 1)]
        try readBack("horizontal", r, try s.horizontal(r[0], r[1]))
        XCTAssertEqual(try s.point(r[0]).y, try s.point(r[1]).y, accuracy: 1e-9)
        place()
        r = [try pt(0, 0), try pt(1, 5)]
        try readBack("vertical", r, try s.vertical(r[0], r[1]))
        XCTAssertEqual(try s.point(r[0]).x, try s.point(r[1]).x, accuracy: 1e-9)
        place()
        r = [try line(0, 0, 10, 0), try line(0, 5, 10, 7)]
        try readBack("parallel", r, try s.parallel(r[0], r[1]))
        place()
        r = [try line(0, 0, 10, 0), try line(3, 5, 4, 15)]
        try readBack("perpendicular", r, try s.perpendicular(r[0], r[1]))
        place()
        r = [try line(0, 0, 10, 0), try line(12, 1, 20, 2)]
        try readBack("collinear", r, try s.collinear(r[0], r[1]))
        place()
        r = [try circle(0, 5, 3), try line(-10, 0, 10, 0)]
        try readBack("tangent", r, try s.tangent(r[0], r[1]))
        place()
        r = [try circle(0, 0, 3), try circle(7, 0, 3)]
        try readBack("tangent", r, try s.tangent(r[0], r[1], sense: "positive"), sense: "positive")
        place()
        let ln = try line(0, 0, 4, 0)
        let bez = try s.addBezier(try s.ends(ln)[1], SIMD2(ox + 5, 0), SIMD2(ox + 6, 1), SIMD2(ox + 7, 1))
        let atEnd = try s.tangentAtEnd(bez, ln, end: "end")
        try readBack("tangent_at_end", [bez, ln], atEnd)
        XCTAssertEqual(try s.constraintEnd(atEnd), "end")
        place()
        r = [try circle(0, 0, 3), try circle(1, 1, 5)]
        try readBack("concentric", r, try s.concentric(r[0], r[1]))
        place()
        r = [try line(0, 0, 10, 0), try line(0, 5, 7, 5)]
        try readBack("equal_length", r, try s.equalLength(r[0], r[1]))
        place()
        r = [try circle(0, 0, 3), try circle(9, 0, 5)]
        try readBack("equal_radius", r, try s.equalRadius(r[0], r[1]))
        place()
        r = [try pt(4, 1), try line(0, 0, 10, 0)]
        try readBack("midpoint", r, try s.midpoint(r[0], r[1]))
        place()
        r = [try pt(-3, 2), try pt(4, 3), try line(0, 0, 0, 10)]
        try readBack("symmetric", r, try s.symmetric(r[0], r[1], r[2]))
        place()
        r = [try pt(2, 2)]
        try readBack("fix", r, try s.fix(r[0]))
        place()
        r = [try pt(0, 0), try pt(5, 1)]
        try readBack("distance", r, try s.distance(r[0], r[1], 7), value: 7)
        place()
        r = [try pt(3, 2), try line(0, 0, 10, 0)]
        try readBack("point_line_distance", r, try s.pointLineDistance(r[0], r[1], 3), value: 3)
        place()
        r = [try line(0, 0, 10, 0), try line(0, 5, 10, 5)]
        try readBack("line_distance", r, try s.lineDistance(r[0], r[1], 4), value: 4)
        place()
        r = [try circle(0, 10, 2), try line(-10, 0, 10, 0)]
        try readBack("circle_line_distance", r, try s.circleLineDistance(r[0], r[1], 3), value: 3)
        place()
        r = [try circle(0, 0, 2), try circle(10, 0, 3)]
        try readBack("circle_distance", r, try s.circleDistance(r[0], r[1], 3), value: 3)
        place()
        r = [try pt(0, 0), try pt(5, 1)]
        try readBack("horizontal_distance", r, try s.horizontalDistance(r[0], r[1], 6), value: 6)
        XCTAssertEqual(try s.point(r[1]).x - s.point(r[0]).x, 6, accuracy: 1e-9)
        place()
        r = [try pt(0, 0), try pt(5, 1)]
        try readBack("vertical_distance", r, try s.verticalDistance(r[0], r[1], 6), value: 6)
        XCTAssertEqual(try s.point(r[1]).y - s.point(r[0]).y, 6, accuracy: 1e-9)
        place()
        r = [try line(0, 0, 10, 0)]
        try readBack("length", r, try s.length(r[0], 12), value: 12)
        place()
        r = [try line(0, 0, 10, 0), try line(0, 5, 10, 7)]
        try readBack("angle", r, try s.angle(r[0], r[1], 0.5), value: 0.5)
        place()
        r = [try circle(0, 0, 3)]
        try readBack("radius", r, try s.radiusOf(r[0], 4), value: 4)
        XCTAssertEqual(try s.radius(r[0]), 4, accuracy: 1e-9)
        place()
        r = [try circle(0, 0, 3)]
        try readBack("diameter", r, try s.diameter(r[0], 9), value: 9)
        XCTAssertEqual(try s.radius(r[0]), 4.5, accuracy: 1e-9)
        XCTAssertEqual(try s.constraints().count, 28)

        let arc = try s.addArcAt(SIMD2(0, -30), SIMD2(5, -30), SIMD2(0, -25)).arc
        let conic = try s.addConic(try s.addPoint(0, -60), SIMD2(1, -58), SIMD2(3, -60), weight: 0.7)
        XCTAssertEqual(try s.kind(arc), "arc")
        XCTAssertEqual(try s.kind(conic), "free_curve")
    }

    // Sketch expressions: the four cases every wrapper runs; radii read through radius(_:).
    private func twoCircles() throws -> (Sketch, UInt32, UInt32, UInt32, UInt32) {
        let sk = try Sketch()
        try sk.setParam("r", 5)
        let a = try sk.addCircleAt(origin, 5).circle
        let b = try sk.addCircleAt(SIMD2(40, 0), 10).circle
        let d1 = try sk.radiusOf(a, "=r", name: "d1")
        let d2 = try sk.radiusOf(b, "=2 * d1")
        return (sk, a, b, d1, d2)
    }

    func testSketchExpressionsTwoCirclesFollowAParam() throws {
        let (sk, a, b, _, _) = try twoCircles()
        try sk.setParam("r", 8)
        XCTAssertEqual(try sk.radius(a), 8, accuracy: 1e-6)
        XCTAssertEqual(try sk.radius(b), 16, accuracy: 1e-6)
        try sk.setParam("s", "=r * 2")
        XCTAssertEqual(try sk.params(), #"{"r": 8, "s": "=r * 2"}"#)
    }

    func testSketchExpressionsACycleIsRefused() throws {
        let (sk, a, _, d1, d2) = try twoCircles()
        try sk.setDimensionName(d2, "d2")
        let cycle = refusal { _ = try sk.setExpression(d1, "=d2 / 2") }
        XCTAssertEqual(cycle?.message, "sketch_set_expression: `d1` and `d2` read each other")
        XCTAssertEqual(cycle?.ids, [])
        XCTAssertEqual(try sk.radius(a), 5, accuracy: 1e-6)
        let before = try sk.constraints().count
        XCTAssertNotNil(refusal { _ = try sk.radiusOf(a, "=nope") })
        XCTAssertEqual(try sk.constraints().count, before, "a refused text verb leaves no constraint")
    }

    func testSketchExpressionsSaveAndLoad() throws {
        let (sk, a, b, _, _) = try twoCircles()
        let back = try Sketch.load(try sk.save())
        try back.setParam("r", 3)
        XCTAssertEqual(try back.radius(a), 3, accuracy: 1e-6)
        XCTAssertEqual(try back.radius(b), 6, accuracy: 1e-6)
        XCTAssertTrue(refusal { _ = try Sketch.load("{") }?.message.hasPrefix("sketch_from_json: ") ?? false)
    }

    func testSketchExpressionsNamesAndRename() throws {
        let (sk, a, _, d1, d2) = try twoCircles()
        let plain = try sk.diameter(a, 10, driving: false)
        XCTAssertNil(try sk.dimensionName(d2))
        XCTAssertNil(try sk.expression(plain))
        XCTAssertEqual(try sk.dimensionName(d1), "d1")
        try sk.rename("d1", "small")
        XCTAssertEqual(try sk.expression(d2), "2 * small")
    }

    // Sketch count expressions: Python's _flange, driven by holes, radius and bore.
    private func flange(_ holes: Double, _ radius: Double, _ bore: Double) throws -> (Sketch, UInt32, SketchPattern) {
        let sk = try Sketch()
        try sk.setParam("holes", holes)
        try sk.setParam("radius", radius)
        try sk.setParam("bore", bore)
        let c = try sk.addPoint(0, 0)
        try sk.fix(c)
        try sk.radiusOf(try sk.addCircle(c, radius), "=radius")
        try sk.radiusOf(try sk.addCircle(c, bore), "=bore")
        let p = try sk.addPoint((radius + bore) / 2, 0)
        try sk.distance(c, p, "=(radius + bore) / 2")
        let hole = try sk.addCircle(p, (radius - bore) / 8)
        try sk.radiusOf(hole, "=(radius - bore) / 8")
        let pattern = try sk.patternCircular([hole], c, "=holes", "=deg(360) / holes")
        return (sk, hole, pattern)
    }

    private func patternOf(_ sk: Sketch, _ feature: UInt32, file: StaticString = #filePath, line: UInt = #line) throws -> SketchPattern {
        guard case .pattern(let p) = try sk.feature(feature) else {
            XCTFail("feature \(feature) is not a pattern", file: file, line: line)
            throw BuildError("not a pattern")
        }
        return p
    }

    private func polygonOf(_ sk: Sketch, _ feature: UInt32, file: StaticString = #filePath, line: UInt = #line) throws -> Blacksmith.Polygon {
        guard case .polygon(let p) = try sk.feature(feature) else {
            XCTFail("feature \(feature) is not a polygon", file: file, line: line)
            throw BuildError("not a polygon")
        }
        return p
    }

    func testSketchCountsFlangeFollowsItsThreeParameters() throws {
        let (sk, hole, pattern) = try flange(4, 55, 15)
        let f = pattern.feature
        XCTAssertEqual(try sk.features(), [f])
        XCTAssertEqual(try sk.featureKind(f), "circular")
        XCTAssertEqual(try sk.countExpression(f), "holes")
        XCTAssertEqual(try sk.expression(pattern.dimensions[0]), "deg(360) / holes")
        let tau = 2 * Double.pi
        let variants: [(Double, Double, Double)] = [(4, 55, 15), (6, 70, 28), (8, 85, 40), (5, 62, 12), (10, 90, 52), (12, 80, 30)]
        for (holes, radius, bore) in variants {
            try sk.setParam("holes", holes)
            try sk.setParam("radius", radius)
            try sk.setParam("bore", bore)
            let now = try patternOf(sk, f)
            XCTAssertEqual(now.copies.count, Int(holes) - 1, "\(holes) holes")
            XCTAssertEqual(try sk.count(f), UInt32(holes))
            let circles = [hole] + now.copies.map { $0[0] }
            var angles: [Double] = []
            for circle in circles {
                let at = try sk.point(try sk.centre(circle))
                XCTAssertEqual((at.x * at.x + at.y * at.y).squareRoot(), (radius + bore) / 2, accuracy: 1e-7, "\(holes) holes")
                angles.append(atan2(at.y, at.x))
            }
            for i in 1..<angles.count {
                var turn = (angles[i] - angles[i - 1]).truncatingRemainder(dividingBy: tau)
                if turn < 0 { turn += tau }
                XCTAssertEqual(turn, tau / holes, accuracy: 1e-7, "\(holes) holes")
            }
        }
        try sk.setCount(f, 0, 7)
        XCTAssertNil(try sk.countExpression(f))
        XCTAssertEqual(try patternOf(sk, f).copies.count, 6)
        XCTAssertTrue(refusal { _ = try sk.setCount(f, 0, "=1") }?.message.contains("circular pattern 0") ?? false)
        XCTAssertTrue(refusal { _ = try sk.setCount(f, 0, 1) }?.message.contains("circular pattern 0") ?? false)
        XCTAssertEqual(try sk.count(f), 7)
        try sk.setCount(f, 0, "=holes")
        let back = try Sketch.load(try sk.save())
        let features = try back.features()
        XCTAssertEqual(features.count, 1)
        XCTAssertEqual(try back.countExpression(features[0]), "holes")
        try back.setParam("holes", 7)
        XCTAssertEqual(try patternOf(back, features[0]).copies.count, 6)
    }

    func testSketchCountsPolygonRectangularAndSetCount() throws {
        let sk = try Sketch()
        try sk.setParam("n", 6)
        let hexagon = try sk.addPolygonAt(origin, SIMD2(5, 0), "=n")
        XCTAssertEqual(hexagon.sides.count, 6)
        XCTAssertEqual(try sk.featureKind(hexagon.feature), "polygon")
        try sk.setParam("n", 8)
        let octagon = try polygonOf(sk, hexagon.feature)
        XCTAssertEqual(octagon.corners.count, 8)
        XCTAssertEqual(octagon.sides[0], hexagon.sides[0])
        try sk.setCount(hexagon.feature, 0, 5)
        XCTAssertNil(try sk.countExpression(hexagon.feature))
        XCTAssertEqual(try polygonOf(sk, hexagon.feature).sides.count, 5)
        let dot = try sk.addCircle(try sk.addPoint(20, 0), 1)
        let grid = try sk.patternRectangular([dot], SIMD2(4, 0), "=n - 3", SIMD2(0, 4), .number(2))
        XCTAssertEqual(grid.copies.count, 2 * 5 - 1)
        XCTAssertEqual(try sk.count(grid.feature, 1), 2)
        try sk.setCount(grid.feature, 1, "=n - 4")
        XCTAssertEqual(try patternOf(sk, grid.feature).copies.count, 5 * 4 - 1)
        XCTAssertTrue(refusal { _ = try sk.setParam("n", 3.5) }?.message.contains("rectangular pattern 1") ?? false)
        XCTAssertTrue(refusal { _ = try sk.setCount(hexagon.feature, 0, 2) }?.message.contains("polygon 0") ?? false)
        XCTAssertTrue(refusal { _ = try sk.count(hexagon.feature, 1) }?.message.hasPrefix("sketch_count: ") ?? false)
        XCTAssertTrue(refusal { _ = try sk.featureKind(9) }?.message.hasPrefix("sketch_feature_kind: no feature 9") ?? false)
        let plain = try sk.patternCircular([dot], try sk.addPoint(0, 0), 3, Double.pi / 2)
        XCTAssertEqual(plain.feature, 2)
    }

    func testCircleAndArcAtMakeTheirPoints() throws {
        let s = try Sketch()
        let (centre, circle) = try s.addCircleAt(SIMD2(3, 4), 2.5)
        XCTAssertEqual(try s.kind(centre), "point")
        XCTAssertEqual(try s.kind(circle), "circle")
        near(try s.point(centre), 3, 4)
        XCTAssertEqual(try s.radius(circle), 2.5, accuracy: 1e-9)
        let arc = try s.addArcAt(origin, SIMD2(5, 0), SIMD2(0, 5))
        for p in [arc.centre, arc.start, arc.end] {
            XCTAssertEqual(try s.kind(p), "point")
        }
        XCTAssertEqual(try s.kind(arc.arc), "arc")
        near(try s.point(arc.end), 0, 5)
        XCTAssertEqual(try s.entities().count, 6)
        for r in [0.0, -1.0] {
            let bad = try XCTUnwrap(refusal { try s.addCircleAt(origin, r) })
            XCTAssertTrue(bad.message.hasPrefix("sketch_add_circle_at: "), bad.message)
        }
        let same = try XCTUnwrap(refusal { try s.addArcAt(origin, origin, SIMD2(0, 5)) })
        XCTAssertTrue(same.message.hasPrefix("sketch_add_arc_at: "), same.message)
        XCTAssertEqual(try s.entities().count, 6)
    }

    func testEllipsesAndTheirRadiusDimensions() throws {
        let s = try Sketch()
        let e = try s.addEllipseAt(origin, SIMD2(5, 0), 2)
        XCTAssertEqual(try s.kind(e.ellipse), "ellipse")
        let arc = try s.addEllipticalArcAt(SIMD2(20, 0), SIMD2(24, 0), 1, SIMD2(24, 0), SIMD2(20, 1))
        XCTAssertEqual(try s.kind(arc.arc), "elliptical_arc")
        try s.fix(e.centre)
        let dim = try s.majorRadius(e.ellipse, 7)
        XCTAssertEqual(try s.constraintKind(dim), "major_radius")
        XCTAssertTrue(try s.solve().converged)
        let d = try s.point(e.major) - (try s.point(e.centre))
        XCTAssertEqual((d * d).sum().squareRoot(), 7, accuracy: 1e-6)
        XCTAssertEqual(try s.constraintKind(try s.minorRadius(arc.arc, 0.5)), "minor_radius")
    }

    func testFittedSplineHandles() throws {
        let s = try Sketch()
        let sp = try s.addFittedSplineAt([origin, SIMD2(5, 3), SIMD2(10, 0)], startHandle: SIMD2(1, 2))
        XCTAssertEqual(try s.kind(sp.spline), "fitted_spline")
        XCTAssertEqual(sp.points.count, 3)
        let start = try XCTUnwrap(sp.startHandle)
        XCTAssertNil(sp.endHandle)
        let handles = try s.splineHandles(sp.spline)
        XCTAssertEqual(handles.start, start)
        XCTAssertNil(handles.end)
        near(try s.point(start), 1, 2)
        let again = try s.addFittedSpline(sp.points, endHandle: start)
        XCTAssertEqual(try s.splineHandles(again).end, start)
    }

    func testTextRoundTripsAndJoinsTheProfiles() throws {
        let s = try Sketch()
        try s.addCircleAt(SIMD2(-20, 0), 2)
        let before = try s.profiles(tolerance: 1e-9).count
        let t = try s.addTextAt(origin, 5, "HI")
        XCTAssertEqual(try s.kind(t.text), "text")
        XCTAssertEqual(try s.text(t.text), "HI")
        try s.setText(t.text, "HIT")
        XCTAssertEqual(try s.text(t.text), "HIT")
        XCTAssertEqual(try s.textFont(t.text), "")
        XCTAssertGreaterThan(try s.profiles(tolerance: 1e-9).count, before)
        let id = try s.addText(try s.addPoint(0, 20), try s.addPoint(0, 25), "O")
        XCTAssertEqual(try s.kind(id), "text")
    }

    func testSlotsAndArcSlots() throws {
        let s = try Sketch()
        let slot = try s.addSlotAt(origin, SIMD2(10, 0), 4)
        XCTAssertEqual(slot.centres.count, 2)
        for c in slot.centres { XCTAssertEqual(try s.kind(c), "point") }
        for a in slot.arcs { XCTAssertEqual(try s.kind(a), "arc") }
        for l in slot.sides { XCTAssertEqual(try s.kind(l), "line") }
        try s.addSlotCentreAt(SIMD2(0, 20), SIMD2(5, 20), 2)
        try s.addSlotOverallAt(SIMD2(0, 40), SIMD2(10, 40), 2)
        let a = try s.addArcSlotAt(SIMD2(50, 0), SIMD2(60, 0), SIMD2(50, 10), 2)
        let ids = [a.centre] + a.ends + [a.centreline, a.outer, a.inner] + a.caps
        XCTAssertEqual(Set(ids).count, 8)
        try s.addArcSlotThroughAt(SIMD2(80, 0), SIMD2(85, 5), SIMD2(90, 0), 1)
    }

    func testTangentCircles() throws {
        let s = try Sketch()
        let lx = try s.addLine(try s.addPoint(0, 0), try s.addPoint(10, 0))
        let ly = try s.addLine(try s.addPoint(0, 0), try s.addPoint(0, 10))
        try s.fix(lx)
        try s.fix(ly)
        let tc = try s.addCircleTwoTangents(lx, ly, 2, SIMD2(3, 3))
        XCTAssertEqual(tc.tangents.count, 2)
        XCTAssertNotNil(tc.radius)
        XCTAssertTrue(try s.solve().converged)
        near(try s.point(tc.centre), 2, 2, 1e-6)
        let s3 = try Sketch()
        let l1 = try s3.addLine(try s3.addPoint(0, 0), try s3.addPoint(10, 0))
        let l2 = try s3.addLine(try s3.addPoint(10, 0), try s3.addPoint(0, 10))
        let l3 = try s3.addLine(try s3.addPoint(0, 10), try s3.addPoint(0, 0))
        let three = try s3.addCircleThreeTangents(l1, l2, l3, SIMD2(2, 2))
        XCTAssertEqual(three.tangents.count, 3)
        XCTAssertNil(three.radius)
    }

    func testSplitBreakTrimExtendOffset() throws {
        let s = try Sketch()
        let line = try s.addLine(try s.addPoint(0, 0), try s.addPoint(10, 0))
        let cut = try s.split(line, SIMD2(4, 0))
        near(try s.point(cut.point), 4, 0, 1e-6)
        XCTAssertEqual(try s.kind(cut.second), "line")

        let s2 = try Sketch()
        let base = try s2.addLine(try s2.addPoint(0, 0), try s2.addPoint(20, 0))
        try s2.addLine(try s2.addPoint(5, -5), try s2.addPoint(5, 5))
        let far = try s2.addLine(try s2.addPoint(15, -5), try s2.addPoint(15, 5))
        let pieces = try s2.breakCurve(base, SIMD2(10, 0))
        XCTAssertEqual(pieces.count, 3)
        XCTAssertEqual(try s2.trim(pieces[1], SIMD2(10, 0)), [])
        let short = try s2.addLine(try s2.addPoint(10, 3), try s2.addPoint(12, 3))
        XCTAssertEqual(try s2.extend(short).target, far)

        let s3 = try Sketch()
        let rect = try s3.addRectAt(origin, SIMD2(10, 6))
        let off = try s3.offset(rect.sides, -1)
        XCTAssertEqual(off.copies.count, 1)
        XCTAssertEqual(off.copies.first?.count, 4)
        XCTAssertEqual(try s3.dimensionName(try XCTUnwrap(off.dimensions.first)), "offset1")
    }

    func testASlotRefusalNamesItsCall() throws {
        let s = try Sketch()
        let bad = try XCTUnwrap(refusal { try s.addSlotAt(origin, SIMD2(10, 0), 0) })
        XCTAssertTrue(bad.message.hasPrefix("sketch_add_slot_at: "), bad.message)
        XCTAssertEqual(try s.entities().count, 0)
    }

    // Model edges into a sketch: a 10 x 6 x 4 block seen from 20 below.
    private func below() throws -> Frame { try Frame(values: [0, 0, -20, 1, 0, 0, 0, 1, 0, 0, 0, 1]) }

    func testProjectingABlocksTopFaceGivesFourFixedLinesBoundingOneProfile() throws {
        let block = try Solid.cuboid(10, 6, 4)
        let top = try block.faces().max(.z).one()
        let s = try Sketch()
        let ids = try s.projectFaces(block, [top], try below())
        XCTAssertEqual(ids.count, 4)
        for id in ids {
            XCTAssertTrue(s.isReference(id))
            XCTAssertFalse(s.isConstruction(id))
            XCTAssertEqual(try s.kind(id), "line")
        }
        XCTAssertEqual(try s.profiles(tolerance: 1e-9).count, 1)
    }

    func testProjectingEveryEdgeSeesTheUprightsEndOnAndRefusesAMissingEdge() throws {
        let block = try Solid.cuboid(10, 6, 4)
        let edges = try block.edgeRows
        let s = try Sketch()
        let ids = try s.projectEdges(block, edges, try below(), construction: true)
        XCTAssertEqual(ids.count, edges.count)
        XCTAssertEqual(try ids.filter { try s.kind($0) == "point" }.count, 4)
        XCTAssertTrue(try s.profiles(tolerance: 1e-9).isEmpty)
        let bad = try XCTUnwrap(refusal { _ = try s.projectEdges(block, [999], try self.below()) })
        XCTAssertTrue(bad.message.contains("sketch_project_edges"), bad.message)
    }

    func testIntersectingABlockAtItsMiddleGivesFourPieces() throws {
        let block = try Solid.cuboid(10, 6, 4)
        let b = try block.bounds
        let zmid = (b.min.z + b.max.z) / 2
        let s = try Sketch()
        let ids = try s.intersectPlane(block, try Frame(values: [0, 0, zmid, 1, 0, 0, 0, 1, 0, 0, 0, 1]))
        XCTAssertEqual(ids.count, 4)
    }

    /// The C ABI test `surfaces_parabolas_text_images_and_blocks_through_the_c_abi`, through the wrapper.
    func testSurfacesParabolasTextImagesAndBlocks() throws {
        let s = try Sketch()
        let cyl = try Solid.cylinder(3, 10)
        let xz = try Frame(values: [0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0])
        XCTAssertEqual(try s.projectSilhouette(cyl, xz, construction: true).count, 2)
        var surf: UInt32 = 0
        for f in 0..<(try cyl.faceCount) {
            let id = try s.referenceFace(cyl, f, xz)
            XCTAssertEqual(try s.kind(id), "surface")
            surf = id
        }
        let p = try s.addPoint(1, 20)
        XCTAssertEqual(try s.constraintKind(try s.onSurface(p, surf)), "on_surface")
        // a parabola
        let pts = try [(0.0, 0.0), (0.0, 1.0), (2.0, 1.0), (-2.0, 1.0)].map { try s.addPoint($0.0, $0.1) }
        let par = try s.addParabola(pts[0], pts[1], pts[2], pts[3])
        XCTAssertEqual(try s.kind(par), "parabola")
        // a text box and a text on the parabola
        let a = try s.addPoint(0, 30)
        let b = try s.addPoint(40, 50)
        let tb = try s.addTextBox(a, b, "AB\nC", height: 5, halign: "centre", valign: "middle")
        XCTAssertEqual(try s.kind(tb), "text_box")
        let bad = try XCTUnwrap(refusal { _ = try s.addTextBox(a, b, "X", height: 5, halign: "middle") })
        XCTAssertTrue(bad.message.hasPrefix("sketch_add_text_box: halign must be one of"), bad.message)
        let tp = try s.addTextPath(par, "P", height: 1, fit: true)
        XCTAssertEqual(try s.kind(tp), "text_path")
        // an image 2 x 1 pixels on a bottom edge 4 long
        let px = [UInt8](repeating: 255, count: 8)
        let o = try s.addPoint(100, 0)
        let e = try s.addPoint(104, 0)
        let img = try s.addImage(o, e, px, 2, 1)
        XCTAssertEqual(try s.kind(img), "image")
        let size = try s.imageSize(img)
        XCTAssertEqual(size.width, 2)
        XCTAssertEqual(size.height, 1)
        XCTAssertEqual(try s.imageRgba(img), px)
        let xy = try Frame(values: [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1])
        XCTAssertEqual(try s.imageCorners(img, xy), [100, 0, 0, 104, 0, 0, 104, 2, 0, 100, 2, 0])
        XCTAssertNotNil(refusal { _ = try s.addImage(o, e, [0, 0, 0], 2, 1) })
        // a block of the parabola, placed once
        let blk = try s.defineBlock("par", [par], pts[0])
        let inst = try s.insertBlock(blk, 50, 0)
        XCTAssertEqual(inst.count, 3)
        XCTAssertEqual(try s.kind(inst[2]), "parabola")
        XCTAssertEqual(try s.blockInstanceCount(blk), 1)
        XCTAssertEqual(try s.blockInstance(blk, 0), inst)
        XCTAssertEqual(try s.blockDefinition(blk), [pts[0], par])
        XCTAssertEqual(try s.blocks(), [blk])
        XCTAssertEqual(try s.blockName(blk), "par")
        // svg
        XCTAssertEqual(try svgProfiles("<svg><circle r=\"2\"/></svg>").count, 1)
    }

    /// The centreline dimension is twice the distance to the axis; rho reads back.
    func testCentrelineAndRhoDimensions() throws {
        let s = try Sketch()
        let axis = try s.addLine(try s.addPoint(0, 0), try s.addPoint(10, 0))
        try s.fix(axis)
        let p = try s.addPoint(3, 4)
        let d = try s.centrelineDistance(p, axis, 20)
        XCTAssertEqual(try s.constraintKind(d), "centreline_distance")
        XCTAssertEqual(try s.point(p).y, 10, accuracy: 1e-9)
        let conic = try s.addConic(try s.addPoint(0, -20), SIMD2(5, -15), SIMD2(10, -20), weight: 0.5)
        let r = try s.rho(conic, 0.5)
        XCTAssertEqual(try s.constraintKind(r), "rho")
        XCTAssertEqual(try XCTUnwrap(try s.constraintValue(r)), 0.5, accuracy: 1e-12)
    }
}
