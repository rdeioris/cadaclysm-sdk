// Structure systems, 2D nesting and mesh silhouettes over the release library: Python's
// test_cadaclysm_blacksmith.py "a structure system's corner table matches a hand calculation",
// "a structure system's butt, square and end cap rules", "nesting packs rectangles by hand count"
// and "a mesh silhouette outlines a cube and an open sheet" -- every figure a closed form written
// out here. The kernel's own correctness is the kernel's tests' job.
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

private func near(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ tol: Double = 1e-9) -> Bool {
    let d = a - b
    return abs(d.x) <= tol && abs(d.y) <= tol && abs(d.z) <= tol
}

/// A portal frame of SHS 40x40x3, each member given a different way: the left column by two
/// points, the beam by a sketch line laid in the XZ plane, the right column along a block's
/// vertical edge at (1500, 0).
private func portalSystem() throws -> StructureSystem {
    let shs = try Profile.section("SHS 40x40x3")
    let s = try StructureSystem()
    XCTAssertEqual(try s.addPoints(shs, [0, 0, 0], [0, 0, 800], up: [0, 1, 0], tag: "column"), 0)
    let sk = try Sketch()
    let line = try sk.addLine(try sk.addPoint(0, 800), try sk.addPoint(1500, 800))
    let xz = try Frame(values: [0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0])   // the sketch point (u, v) at (u, 0, v)
    XCTAssertEqual(try s.addSketchLine(shs, sk, line, frame: xz, tag: "beam"), 1)
    let block = try Solid.extrude(try Profile.rect(10, 10), try Frame(values: [1495, 5, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]), 800)
    let edge = try XCTUnwrap(try block.edgeRows.first { e in
        guard e.isLine, let seg = e.segments.first else { return false }
        let a: SIMD3<Double> = [1500, 0, 0], b: SIMD3<Double> = [1500, 0, 800]
        return (near(seg.start, a) && near(seg.end, b)) || (near(seg.start, b) && near(seg.end, a))
    })
    XCTAssertEqual(try s.addEdge(shs, block, edge.index, up: [0, 1, 0], tag: "column"), 2)
    return s
}

private func corner(_ s: StructureSystem, at point: SIMD3<Double>) throws -> Int {
    try XCTUnwrap(try s.corners().firstIndex { near($0.point, point) })
}

/// Each placed w x h rectangle (centred on its own origin) as its sheet box.
private func boxes(_ placements: [NestPlacement], _ w: Double, _ h: Double) -> [(sheet: Int, lo: SIMD2<Double>, hi: SIMD2<Double>)] {
    placements.map { p in
        let corners = [SIMD2(-w / 2, -h / 2), SIMD2(w / 2, -h / 2), SIMD2(w / 2, h / 2), SIMD2(-w / 2, h / 2)].map { p.apply($0) }
        return (p.sheet, SIMD2(corners.map(\.x).min()!, corners.map(\.y).min()!), SIMD2(corners.map(\.x).max()!, corners.map(\.y).max()!))
    }
}

private let cube: [SIMD3<Double>] = [0.0, 1.0].flatMap { x in [0.0, 1.0].flatMap { y in [0.0, 1.0].map { z in SIMD3(x, y, z) } } }
private let cubeTriangles: [(UInt32, UInt32, UInt32)] = [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1),
                                                         (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)]

final class BlacksmithStructureNestSilhouetteTests: XCTestCase {
    func testAStructureSystemsCornerTableMatchesAHandCalculation() throws {
        let s = try portalSystem()
        XCTAssertEqual(try s.count, 3)
        XCTAssertEqual(try (0..<3).map { try s.source($0) }, [.points, .sketchLine, .edge])
        XCTAssertEqual(try (0..<3).map { try s.tag($0) }, ["column", "beam", "column"])
        let corners = try s.corners()
        // Two free feet (open) and two knees where two ends meet (mitred).
        XCTAssertEqual(corners.map(\.rule.rawValue).sorted(), [StructureRule.open, .open, .miter, .miter].map(\.rawValue).sorted())
        XCTAssertEqual(corners.filter { $0.rule == .miter }.count, 2)
        let knee = corners[try corner(s, at: [0, 0, 800])]
        XCTAssertEqual(knee.rule, .miter)
        let kneeMembers = knee.members.sorted { $0.member < $1.member }
        XCTAssertEqual(kneeMembers.map(\.member), [0, 1])
        XCTAssertEqual(kneeMembers.map(\.place), [.end, .start])
        XCTAssertNil(knee.top)
        XCTAssertNil(knee.cap)
        let m = try s.members()
        // Mitred knees: long point to long point, the span plus half the 40 width at each knee.
        XCTAssertEqual(m[0].length, 820, accuracy: 1e-9)
        XCTAssertEqual(m[2].length, 820, accuracy: 1e-9)
        XCTAssertEqual(m[1].length, 1540, accuracy: 1e-9)
        XCTAssertEqual(m[1].angles.start, Double.pi / 4, accuracy: 1e-12)
        XCTAssertEqual(m[1].angles.end, Double.pi / 4, accuracy: 1e-12)
        // A mitred prism's volume is its section times its centre line.
        let beam = hollow(40, 40, 3) * 1500
        XCTAssertEqual(try volume(try s.member(1)), beam, accuracy: 1e-7 * beam)
        let groups = try s.cutList().groups.map { ($0.bodies.sorted(), $0.tag) }.sorted { $0.0.first! < $1.0.first! }
        XCTAssertEqual(groups.map(\.0), [[0, 2], [1]])
        XCTAssertEqual(groups.map(\.1), ["column", "beam"])
    }

    func testAStructureSystemsButtSquareAndEndCapRules() throws {
        let s = try portalSystem()
        let knee = try corner(s, at: [0, 0, 800]), foot = try corner(s, at: [0, 0, 0]), other = try corner(s, at: [1500, 0, 800])
        // The beam on top: it runs on to the column's far face, the column stops under it.
        try s.setCorner(knee, .butt, top: 1)
        let m = try s.members()
        XCTAssertEqual(m[0].length, 780, accuracy: 1e-9)
        XCTAssertEqual(m[0].restsOn.end, 1)
        XCTAssertEqual(m[1].length, 1540, accuracy: 1e-9)
        XCTAssertEqual(m[1].angles.start, 0, accuracy: 1e-12)
        XCTAssertEqual(try s.corner(knee).rule, .butt)
        XCTAssertEqual(try s.corner(knee).top, 1)
        // Square at the other knee: both stop square on the corner point.
        try s.setCorner(other, .square)
        XCTAssertEqual(try s.info(1).length, 1520, accuracy: 1e-9)
        XCTAssertEqual(try s.info(2).length, 800, accuracy: 1e-9)
        // A 6-thick cap under the left foot: the section's outline (outer radius 6) times 6.
        try s.setCorner(foot, .endCap, thickness: 6)
        let cap = try XCTUnwrap(try s.corner(foot).cap)
        XCTAssertEqual(cap.thickness, 6)
        XCTAssertEqual(cap.offset, 0)
        XCTAssertFalse(cap.inward)
        let bodies = try s.bodies()
        XCTAssertEqual(bodies.count, 4)
        let plate = 6 * (40 * 40 - (4 - Double.pi) * 36)
        XCTAssertEqual(try volume(bodies[3]), plate, accuracy: 1e-7 * plate)
        XCTAssertTrue(try s.cutList().groups.contains { $0.tag == "end cap" && $0.bodies == [3] })
        // Refusals leave the system as it was.
        let capOnKnee = refusal { try s.setCorner(knee, .endCap, thickness: 6) }
        XCTAssertTrue(capOnKnee?.hasPrefix("structure_set_corner: ") ?? false, capOnKnee ?? "no refusal")
        let miterOnFoot = refusal { try s.setCorner(foot, .miter) }
        XCTAssertTrue(miterOnFoot?.hasPrefix("structure_set_corner: ") ?? false, miterOnFoot ?? "no refusal")
        let point = refusal { try s.addPoints(try Profile.section("SHS 40x40x3"), [5, 5, 5], [5, 5, 5]) }
        XCTAssertTrue(point?.hasPrefix("structure_add_points: ") ?? false, point ?? "no refusal")
        let z: (point: SIMD3<Double>, normal: SIMD3<Double>) = ([0, 0, 0], [0, 0, 1])
        let parallel = refusal { try s.addPlanes(try Profile.section("SHS 40x40x3"), z, ([0, 0, 9], [0, 0, -1]), start: z, end: z) }
        XCTAssertTrue(parallel?.hasPrefix("structure_add_planes: ") ?? false, parallel ?? "no refusal")
        XCTAssertEqual(try s.count, 3)
        XCTAssertEqual(try s.bodies().count, 4)
        let past = refusal { _ = try s.member(7) }
        XCTAssertTrue(past?.hasPrefix("structure_member: ") ?? false, past ?? "no refusal")
    }

    func testNestingPacksRectanglesByHandCount() throws {
        let rect = try Profile.rect(100, 50)
        // On a grid of 1, a 100 x 50 part takes 101 x 51 cells: four across 420, four up 220.
        let n = try nest([rect], sheetWidth: 420, sheetHeight: 220, quantities: [20], maxSheets: 1, rotations: 1, resolution: 1)
        XCTAssertEqual(n.placements.count, 16)
        XCTAssertEqual(n.sheets, 1)
        XCTAssertEqual(n.unplaced.map(\.part), [0, 0, 0, 0])
        XCTAssertEqual(n.unplaced.map(\.copy), [16, 17, 18, 19])
        let want = 16 * 5000.0 / (420 * 220)
        XCTAssertEqual(n.utilisation, want, accuracy: 1e-9 * want)
        XCTAssertEqual(n.sheetUtilisation.count, 1)
        XCTAssertEqual(n.sheetUtilisation[0], n.utilisation, accuracy: 1e-12 * want)
        let b = boxes(n.placements, 100, 50)
        for box in b {
            XCTAssertEqual(box.sheet, 0)
            XCTAssertTrue(box.lo.x >= -1e-9 && box.lo.y >= -1e-9 && box.hi.x <= 420 + 1e-9 && box.hi.y <= 220 + 1e-9, "\(box)")
        }
        for i in 0..<b.count {
            for j in 0..<i {
                let apart = b[i].hi.x <= b[j].lo.x + 1e-9 || b[j].hi.x <= b[i].lo.x + 1e-9
                    || b[i].hi.y <= b[j].lo.y + 1e-9 || b[j].hi.y <= b[i].lo.y + 1e-9
                XCTAssertTrue(apart, "boxes \(i) and \(j) overlap")
            }
        }
        // The same answer every run.
        XCTAssertEqual(try nest([rect], sheetWidth: 420, sheetHeight: 220, quantities: [20], maxSheets: 1, rotations: 1, resolution: 1), n)
        // No sheet limit: the rest open a second sheet.
        let two = try nest([rect], sheetWidth: 420, sheetHeight: 220, quantities: [20], rotations: 1, resolution: 1)
        XCTAssertEqual(two.sheets, 2)
        XCTAssertTrue(two.unplaced.isEmpty)
        XCTAssertEqual(two.placements.count, 20)
        let noTurns = refusal { _ = try nest([rect], sheetWidth: 100, sheetHeight: 100, rotations: 0) }
        XCTAssertTrue(noTurns?.hasPrefix("nest: ") ?? false, noTurns ?? "no refusal")
        let counts = refusal { _ = try nest([rect], sheetWidth: 100, sheetHeight: 100, quantities: [1, 2]) }
        XCTAssertTrue(counts?.contains("quantities") ?? false, counts ?? "no refusal")
    }

    func testAMeshSilhouetteOutlinesACubeAndAnOpenSheet() throws {
        let mesh = try TriangleMesh(cube, cubeTriangles)
        // Along the long diagonal: the hexagon through the six corners off the diagonal.
        let rings = try mesh.silhouette([1, 1, 1])
        XCTAssertEqual(rings.count, 1)
        XCTAssertTrue(rings[0].closed)
        let pts = rings[0].points
        XCTAssertEqual(pts.count, 7)
        XCTAssertEqual(pts.first, pts.last)
        XCTAssertEqual(Set(pts.map { [$0.x, $0.y, $0.z] }),
                       Set(cube.filter { $0 != [0, 0, 0] && $0 != [1, 1, 1] }.map { [$0.x, $0.y, $0.z] }))
        XCTAssertEqual(try rings[0].curve.controlPoints, pts)
        // Projected onto the plane through the origin square to the view: a regular hexagon of
        // circumradius sqrt(2/3).
        let flat = try XCTUnwrap(try mesh.silhouette([1, 1, 1], plane: ([0, 0, 0], [1, 1, 1])).first).points
        for p in flat {
            XCTAssertEqual(p.x + p.y + p.z, 0, accuracy: 1e-12)
            XCTAssertEqual((p * p).sum().squareRoot(), (2.0 / 3).squareRoot(), accuracy: 1e-12)
        }
        // From an eye above the top face: the top square (the sides lean away).
        let top = try mesh.silhouette(from: [0.5, 0.5, 10])
        XCTAssertEqual(top.count, 1)
        XCTAssertEqual(Set(top[0].points.map(\.z)), [1])
        // An open sheet (one square, two triangles) seen face on: its rim, or nothing without it.
        let sheet = try TriangleMesh([[0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0]], [(0, 1, 2), (0, 2, 3)])
        let rim = try sheet.silhouette([0, 0, -1])
        XCTAssertEqual(rim.count, 1)
        XCTAssertTrue(rim[0].closed)
        XCTAssertEqual(rim[0].points.count, 5)
        XCTAssertTrue(try sheet.silhouette([0, 0, -1], boundary: false).isEmpty)
        let zero = refusal { _ = try mesh.silhouette([0, 0, 0]) }
        XCTAssertTrue(zero?.hasPrefix("mesh_silhouette: ") ?? false, zero ?? "no refusal")
        let inPlane = refusal { _ = try mesh.silhouette([1, 0, 0], plane: ([0, 0, 0], [0, 0, 1])) }
        XCTAssertTrue(inPlane?.hasPrefix("mesh_silhouette: ") ?? false, inPlane ?? "no refusal")
    }
}
