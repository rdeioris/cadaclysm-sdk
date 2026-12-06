// Sheet metal and unroll over the release library: Python's test_cadaclysm_blacksmith.py
// "sheet metal: a tray reads, unfolds and folds back", "unroll a cylinder with points" and
// "sheet metal refusals are named" -- a 60 x 40 plate 1 thick flanged 15 up on all four sides, its
// flat pattern's volume a closed form written out here. The kernel's own correctness is the
// kernel's tests' and refcheck's job.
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

/// The face of `solid` whose outward normal is `n` and whose frame origin has z `z`.
private func face(_ solid: Solid, facing n: SIMD3<Double>, atZ z: Double) throws -> Int {
    for f in 0..<(try solid.faceCount) {
        let fr = try solid.faceFrame(f)
        if abs(fr[9] - n.x) < 1e-9 && abs(fr[10] - n.y) < 1e-9 && abs(fr[11] - n.z) < 1e-9 && abs(fr[2] - z) < 1e-9 { return f }
    }
    throw BuildError("no face facing \(n) at z \(z)")
}

private func volume(_ solid: Solid) throws -> Double {
    let mass: Mass = try solid.mass()
    return mass.volume
}

final class BlacksmithSheetMetalTests: XCTestCase {
    func testATrayReadsUnfoldsAndFoldsBack() throws {
        let rule = SheetRule(1.0)
        let full = try SheetRule.libraryDefault(1.0)
        XCTAssertEqual(full, SheetRule(1.0, bendRadius: 1, reliefWidth: 1, reliefDepth: 0.5, cornerSize: 2, miterGap: 0.1))
        let plate = try Solid.sheetBase(try Profile.rect(60, 40), rule)
        XCTAssertEqual(try volume(plate), 2400, accuracy: 1e-12 * 2400)
        let top = try face(plate, facing: [0, 0, 1], atZ: 0)
        let edges = try plate.edgeRows.filter { $0.faces.contains(top) }
        XCTAssertEqual(edges.count, 4)
        let tray = try plate.sheetFlange(edges, Double.pi / 2, 15, rule)

        XCTAssertTrue(try tray.isSheetMetal())
        XCTAssertFalse(try Solid.cuboid(10, 10, 10).isSheetMetal())
        let info = try tray.sheetInfo()
        XCTAssertEqual(info.thickness, 1, accuracy: 1e-12)
        XCTAssertEqual(info.bends.count, 4)
        for b in info.bends {
            XCTAssertEqual(b.radius, 1, accuracy: 1e-9, "\(b)")
            XCTAssertEqual(abs(b.angle), Double.pi / 2, accuracy: 1e-9, "\(b)")
        }
        XCTAssertEqual(try tray.sheetBendFaces().count, 8)

        let flat = try tray.flatPattern(try face(tray, facing: [0, 0, 1], atZ: 0), rule)
        let allowance = Double.pi / 2 * (1 + 0.44)
        XCTAssertEqual(flat.bends.count, 4)
        for b in flat.bends {
            XCTAssertTrue(b.up, "\(b)")
            XCTAssertEqual(b.allowance, allowance, accuracy: 1e-9, "\(b)")
        }
        let want = 2400 - Double.pi + 2 * (58 + 38) * (15 - 2 + allowance)
        XCTAssertEqual(try volume(try flat.body), want, accuracy: 1e-6 * want)

        let text = try flat.dxf(units: "mm", extents: true, table: true, labels: true)
        for layer in ["OUTLINE", "BEND_UP", "BEND_EXTENT", "BEND_TABLE", "B4 UP 90"] {
            XCTAssertTrue(text.contains(layer), layer)
        }
        XCTAssertFalse(try flat.dxf(table: false).contains("BEND_TABLE"))

        let page = try Page(units: "mm")
        try page.addFlatPattern(flat, extents: false, labels: false)
        let plain = try page.entityCount
        XCTAssertGreaterThan(plain, 0)
        try page.addFlatPattern(flat, at: [200, 0], extents: true, labels: false)
        XCTAssertEqual(try page.entityCount - plain, plain + 8, "two zone edges a bend")

        // The drawing view: a note a bend, a ruled table (6 + 8 rules, 35 cells), two dimensions of six.
        for (notes, table, dims, more) in [(true, false, false, 4), (false, true, false, 6 + 8 + 35), (false, false, true, 12)] {
            let before = try page.entityCount
            try page.addFlatPattern(flat, at: [400, 0], extents: false, table: table, labels: false, notes: notes, dimensions: dims)
            XCTAssertEqual(try page.entityCount - before, plain + more, "the drawing view")
        }
        let drawn = try flat.dxf(notes: true, dimensions: true, folded: true)
        for layer in ["BEND_NOTE", "DIMENSION", "FOLDED", "K-FACTOR", "DEDUCTION"] {
            XCTAssertTrue(drawn.contains(layer), layer)
        }

        let again = try Solid.foldFlat(try flat.profile, flat.foldBends, rule, frame: flat.frame)
        let trayVolume = try volume(tray)
        XCTAssertEqual(try volume(again), trayVolume, accuracy: 1e-6 * trayVolume)

        flat.close()
        XCTAssertTrue(flat.isClosed)
        XCTAssertEqual(refusal { _ = try flat.body }, "flat_pattern: closed")
    }

    func testUnrollACylinderWithPoints() throws {
        let can = try Solid.cylinder(5, 10)
        let flat = try can.unroll(points: [[5, 0, 1], [50, 50, 50]])
        XCTAssertEqual(flat.faces.sorted(), [0, 1, 2])
        XCTAssertEqual(flat.notDevelopable, [])
        XCTAssertGreaterThanOrEqual(flat.cuts.count, 1)
        // The wall a 10 pi x 10 rectangle, the two discs beside it: area kept.
        let area = 2 * Double.pi * 5 * 10 + 2 * Double.pi * 25
        let mass: Mass = try flat.sheet.mass()
        XCTAssertEqual(mass.area, area, accuracy: 1e-6 * area)
        XCTAssertTrue(flat.curves.isEmpty)
        XCTAssertEqual(flat.points.count, 2)
        let spot = try XCTUnwrap(flat.points[0])
        XCTAssertEqual(spot.z, 0, accuracy: 1e-9)
        XCTAssertNil(flat.points[1])
        let exploded = try can.unroll(explode: true)
        XCTAssertGreaterThanOrEqual(exploded.cuts.count, flat.cuts.count)

        let rim = try NurbsCurve.fromEdge(can, 0)
        let traced = try can.unroll(curves: [rim])
        XCTAssertEqual(traced.curves.count, 1)
        XCTAssertGreaterThanOrEqual(traced.curves[0].count, 1)
    }

    func testSheetMetalRefusalsAreNamed() throws {
        let rule = SheetRule(1.0)
        let cube = try Solid.cuboid(10, 10, 10)
        XCTAssertTrue(refusal { _ = try cube.sheetInfo() }?.hasPrefix("sheet_info: ") ?? false)
        XCTAssertTrue(refusal { _ = try cube.flatPattern(0, rule) }?.hasPrefix("flat_pattern: ") ?? false)
        XCTAssertTrue(refusal { _ = try Solid.sheetBase(try Profile.rect(10, 10), SheetRule(-1.0)) }?.hasPrefix("sheet_base: ") ?? false)
        XCTAssertTrue(refusal { _ = try Solid.sphere(5).unroll() }?.hasPrefix("unroll: ") ?? false)
    }

    func testRopeAndDoubleHems() throws {
        let rule = SheetRule(1.0)
        let plate = try Solid.sheetBase(try Profile.rect(60, 40), rule)
        let top = try face(plate, facing: [0, 0, 1], atZ: 0)
        let edge = try XCTUnwrap(try plate.edgeRows.first { $0.faces.contains(top) })
        let rope = try plate.sheetHem([edge], .rope, 0, rule, gap: 2)
        XCTAssertEqual(try rope.sheetInfo().bends.count, 2, "a rope hem's curl in two halves")
        let twice = try plate.sheetHem([edge], .double, 8, rule)
        XCTAssertEqual(try twice.sheetInfo().bends.count, 2)
    }

    func testALoftedFlangeUnfolds() throws {
        let rule = SheetRule(1.0)
        let bottom: [SIMD3<Double>] = [[-10, -10, 0], [10, -10, 0], [10, 10, 0], [-10, 10, 0]]
        let top: [SIMD3<Double>] = [[-15, -15, 20], [15, -15, 20], [15, 15, 20], [-15, 15, 20]]
        let hopper = try Solid.sheetLoftedFlange(bottom, top, rule)
        let info = try hopper.sheetInfo()
        XCTAssertEqual(info.bends.count, 2)
        let flat = try hopper.flatPattern(info.fixedFace, rule)
        let again = try Solid.foldFlat(try flat.profile, flat.foldBends, rule, frame: flat.frame)
        XCTAssertEqual(try volume(again), try volume(hopper), accuracy: 1e-6 * (try volume(hopper)))
        XCTAssertTrue(refusal { _ = try Solid.sheetLoftedFlange([[0, 0, 0]], top, rule) }?.hasPrefix("sheet_lofted_flange: ") ?? false)
    }

    func testRipsJoinsAndCornerBreaks() throws {
        let rule = SheetRule(1.0)
        let plate = try Solid.sheetBase(try Profile.rect(60, 40), rule)
        let top = try face(plate, facing: [0, 0, 1], atZ: 0)
        let bottom = try face(plate, facing: [0, 0, -1], atZ: -1)

        let ripped = try plate.sheetRipPoints(top, [0, -20, 0], [0, 20, 0], gap: 0.5)
        XCTAssertEqual(try volume(ripped), 2400 - 20, accuracy: 1e-6 * 2380)
        XCTAssertTrue(refusal { _ = try Solid.cuboid(10, 10, 10).sheetRipFace(0) }?.hasPrefix("sheet_rip_face: ") ?? false)

        let corners = try plate.edgeRows.filter { !$0.faces.contains(top) && !$0.faces.contains(bottom) }
        XCTAssertEqual(corners.count, 4)
        let rounded = try plate.sheetFillet(corners, 3, rule)
        let roundedWant = 2400 - (4 - Double.pi) * 9
        XCTAssertEqual(try volume(rounded), roundedWant, accuracy: 1e-6 * roundedWant)
        XCTAssertTrue(try rounded.isSheetMetal())
        let chamfered = try plate.sheetChamfer(Array(corners.prefix(2)), 2, rule)
        XCTAssertEqual(try volume(chamfered), 2400 - 4, accuracy: 1e-6 * 2396)

        let e = corners[0]
        XCTAssertTrue(refusal { _ = try plate.sheetJoin(e, e, rule) }?.hasPrefix("sheet_join: ") ?? false)
    }

    func testJogsClosedCornersTrimsAndForms() throws {
        let rule = SheetRule(1.0)
        let plate = try Solid.sheetBase(try Profile.rect(60, 40), rule)
        let top = try face(plate, facing: [0, 0, 1], atZ: 0)
        let line: (SIMD3<Double>, SIMD3<Double>) = ([10, -20, 0], [10, 20, 0])

        // A jog of 5 at right angles: two bends; the flat keeps its length, or grows by what the jog
        // takes over its projected advance (2 allowances and a run of 2, against 3).
        let jog = try plate.sheetJog(top, line, 5, rule)
        XCTAssertTrue(try jog.isSheetMetal())
        let jogInfo = try jog.sheetInfo()
        XCTAssertEqual(jogInfo.bends.count, 2)
        XCTAssertEqual(try volume(try jog.flatPattern(jogInfo.fixedFace, rule).body), 2400, accuracy: 1e-9 * 2400)
        let kept = try plate.sheetJog(top, line, 5, rule, fixedLength: true)
        let grownWant = 2400 + 40 * (Double.pi * 1.44 + 2 - 3)
        XCTAssertEqual(try volume(try kept.flatPattern(try kept.sheetInfo().fixedFace, rule).body), grownWant, accuracy: 1e-9 * grownWant)
        XCTAssertTrue(refusal { _ = try plate.sheetJog(top, line, 1, rule) }?.hasPrefix("sheet_jog: ") ?? false)

        // Closed corners, butt: each wall runs on the set-back and R, less the gap (1.9), 13 high.
        let tray = try plate.sheetFlange(try plate.edgeRows.filter { $0.faces.contains(top) }, Double.pi / 2, 15, rule)
        let openFlat = try tray.flatPattern(try tray.sheetInfo().fixedFace, rule)
        let openVolume = try volume(try openFlat.body)
        let closed = try tray.sheetCloseCorners(rule)
        let closedVolume = try volume(try closed.flatPattern(try closed.sheetInfo().fixedFace, rule).body)
        XCTAssertEqual(closedVolume - openVolume, 4 * 2 * 1.9 * 13, accuracy: 1e-6 * 197.6)
        XCTAssertTrue(refusal { _ = try plate.sheetCloseCorners(rule) }?.hasPrefix("sheet_close_corners: ") ?? false)

        // The blank trimmed: the eight flange tips chamfered 2, the bends kept.
        let trimmed = try openFlat.trim(relief: .none, cornerBreak: .chamfer, breakSize: 2)
        XCTAssertEqual(try volume(try trimmed.body), openVolume - 16, accuracy: 1e-9 * openVolume)
        XCTAssertEqual(trimmed.bends.count, 4)
        XCTAssertEqual(trimmed.bends, openFlat.bends)

        // A dimple: the blank keeps the material, the flat lists the footprint.
        let dimpled = try plate.sheetForm(top, [-15, 0, 0], [1, 0, 0], .dimple, rule, width: 12, depth: 3)
        XCTAssertGreaterThan(try volume(dimpled), 2400)
        let fp = try dimpled.flatPattern(try face(dimpled, facing: [0, 0, 1], atZ: 0), rule)
        XCTAssertEqual(try volume(try fp.body), 2400, accuracy: 1e-9 * 2400)
        XCTAssertEqual(fp.forms.count, 1)
        let dimple = try XCTUnwrap(fp.forms.first)
        XCTAssertEqual(dimple.kind, .dimple)
        XCTAssertFalse(dimple.lanced)
        XCTAssertEqual(dimple.centre.x, -15, accuracy: 1e-6)
        XCTAssertEqual(dimple.centre.y, 0, accuracy: 1e-6)
        XCTAssertGreaterThan(dimple.outline.count, 2)
        for p in dimple.outline {
            XCTAssertEqual(((p.x + 15) * (p.x + 15) + p.y * p.y).squareRoot(), 6, accuracy: 1e-6, "\(p)")
        }
        let dxf = try fp.dxf(labels: true)
        XCTAssertTrue(dxf.contains("FORM") && dxf.contains("F1 DIMPLE"))
        XCTAssertTrue(refusal { _ = try plate.sheetForm(top, [29, 0, 0], [1, 0, 0], .dimple, rule, width: 12, depth: 3) }?
            .hasPrefix("sheet_form: ") ?? false)
    }

    func testGussetsPunchesAndStandingForms() throws {
        let rule = SheetRule(1.0)
        let plate = try Solid.sheetBase(try Profile.rect(60, 40), rule)
        let top = try face(plate, facing: [0, 0, 1], atZ: 0)
        let edge = try XCTUnwrap(try plate.edgeRows.first { $0.faces.contains(top) })
        let bracket = try plate.sheetFlange([edge], Double.pi / 2, 20, rule)
        let bend = try XCTUnwrap(try bracket.sheetInfo().bends.first)
        let d = bend.line.end - bend.line.start
        let length = (d * d).sum().squareRoot()

        // Two gussets 6 wide and 3 deep, 10 apart: the blank stays the plain bracket's, the flat
        // outlines both, and a gusset cannot stand on the flat.
        let g = try bracket.sheetGusset(bend.aFace, length / 2 - 5, rule, width: 6, depth: 3, count: 2, spacing: 10)
        XCTAssertTrue(try g.isSheetMetal())
        XCTAssertGreaterThan(try volume(g), try volume(bracket))
        let flat = try g.flatPattern(try face(g, facing: [0, 0, 1], atZ: 0), rule)
        let plain = try bracket.flatPattern(try face(bracket, facing: [0, 0, 1], atZ: 0), rule)
        let plainVolume = try volume(try plain.body)
        XCTAssertEqual(try volume(try flat.body), plainVolume, accuracy: 1e-9 * plainVolume)
        XCTAssertEqual(flat.forms.map(\.kind), [.gusset, .gusset])
        XCTAssertTrue(refusal { _ = try flat.formedBody([0]) }?.hasPrefix("flat_pattern_formed_body: ") ?? false)
        XCTAssertTrue(refusal { _ = try bracket.sheetGusset(bend.aFace, length / 2, rule, width: 6, depth: 0.5) }?
            .hasPrefix("sheet_gusset: ") ?? false)

        // A frustum standing on the top (radius 8 to 5, 4 high) punches its form: the blank keeps
        // the material, the flat lists a punch, and it stands on the flat when asked.
        let tool = try Solid.extrudeTapered(try Profile.circle(8), try Frame.xy(), 4, -atan(0.75))
        let p = try plate.sheetPunch(top, tool, rule)
        XCTAssertTrue(try p.isSheetMetal())
        let punched = try volume(p)
        XCTAssertGreaterThan(punched, 2400)
        let fp = try p.flatPattern(try face(p, facing: [0, 0, 1], atZ: 0), rule)
        XCTAssertEqual(try volume(try fp.body), 2400, accuracy: 1e-9 * 2400)
        XCTAssertEqual(fp.forms.map(\.kind), [.punch])
        XCTAssertEqual(try volume(try fp.formedBody()), punched, accuracy: 1e-6 * punched)
        XCTAssertEqual(try volume(try fp.formedBody([0])), punched, accuracy: 1e-6 * punched)
        XCTAssertTrue(refusal { _ = try fp.formedBody([3]) }?.hasPrefix("flat_pattern_formed_body: ") ?? false)
        XCTAssertTrue(refusal { _ = try plate.sheetPunch(top, tool, rule, removal: [99]) }?.hasPrefix("sheet_punch: ") ?? false)
    }

    func testBendTablesOverridesAndGauges() throws {
        let rule = SheetRule(1.0)
        let plate = try Solid.sheetBase(try Profile.rect(60, 40), rule)
        let top = try face(plate, facing: [0, 0, 1], atZ: 0)
        let tray = try plate.sheetFlange(try plate.edgeRows.filter { $0.faces.contains(top) }, Double.pi / 2, 15, rule)
        let inside = try face(tray, facing: [0, 0, 1], atZ: 0)
        let kAllowance = Double.pi / 2 * 1.44
        let v0 = try volume(try tray.flatPattern(inside, rule).body)

        // A deduction of 1.9 at T 1, R 1, 90 degrees: every zone 4 - 1.9 = 2.1 wide.
        let table = try BendTable("# kind: deduction\nthickness,radius,angle_deg,deduction\n1,1,90,1.9\n")
        XCTAssertEqual(table.kind, .deduction)
        let at90 = try table.lookup(1, 1, Double.pi / 2)
        XCTAssertEqual(at90.allowance, 2.1, accuracy: 1e-12)
        XCTAssertEqual(at90.deduction, 1.9, accuracy: 1e-12)
        XCTAssertEqual(at90.kFactor, 2.1 / (Double.pi / 2) - 1, accuracy: 1e-12)
        XCTAssertEqual(try table.lookup(1, 1, Double.pi / 4).allowance, 1.05, accuracy: 1e-12)
        var tabledRule = rule
        tabledRule.bendTable = table
        let tabled = try tray.flatPattern(inside, tabledRule)
        XCTAssertEqual(tabled.bends.count, 4)
        for b in tabled.bends {
            XCTAssertEqual(b.deduction, 1.9, accuracy: 1e-9, "\(b)")
            XCTAssertEqual(b.allowance, 2.1, accuracy: 1e-9, "\(b)")
        }
        let vTabled = try volume(try tabled.body)
        let want = v0 + 2 * (58 + 38) * (2.1 - kAllowance)
        XCTAssertEqual(vTabled, want, accuracy: 1e-6 * want)
        XCTAssertEqual(try volume(try tray.flatPattern(inside, rule, bendTable: table).body), vTabled)
        let rows = try BendTable.fromRows(.allowance, [(1, 1, Double.pi / 2, 2.1)])
        XCTAssertEqual(rows.kind, .allowance)
        XCTAssertEqual(try volume(try tray.flatPattern(inside, rule, bendTable: rows).body), vTabled, accuracy: 1e-12 * vTabled)

        // One bend's own allowance wins; the other three keep the K-factor.
        let bend = try XCTUnwrap(try tray.sheetInfo(fixedFace: inside).bends.first)
        let over = try tray.flatPattern(inside, rule, overrides: [BendOverride(bend.aFace, .allowance, 3.0)])
        let widths = over.bends.map(\.allowance).sorted()
        XCTAssertEqual(widths.count, 4)
        for (got, w) in zip(widths, [kAllowance, kAllowance, kAllowance, 3.0]) {
            XCTAssertEqual(got, w, accuracy: 1e-9)
        }

        // Refusals.
        XCTAssertTrue(refusal { _ = try BendTable("thickness,radius,angle\n1,1,1\n") }?.hasPrefix("bend_table_kind: ") ?? false)
        XCTAssertTrue(refusal { _ = try table.lookup(2, 1, Double.pi / 2) }?.hasPrefix("bend_table_lookup: ") ?? false)
        XCTAssertTrue(refusal { _ = try tray.flatPattern(inside, rule, overrides: [BendOverride(bend.aFace, .allowance, 0.5)]) }?
            .hasPrefix("flat_pattern_with: ") ?? false)
        XCTAssertEqual(BendKind.allCases.map(\.rawValue), [0, 1, 2])

        // Gauges: built in, and from CSV.
        let steel = try GaugeTable("steel")
        XCTAssertEqual(steel.names.count, 28)
        XCTAssertEqual(steel.names[13], "16")
        let sixteen = try steel.rule("16ga")
        XCTAssertEqual(sixteen.thickness, 0.0598 * 25.4)
        XCTAssertEqual(sixteen.bendRadius, 0.0598 * 25.4)
        XCTAssertEqual(sixteen.kFactor, 0.44)
        let brass = try GaugeTable("gauge,thickness,k_factor\nA,2,0.4\n")
        XCTAssertEqual(brass.names, ["A"])
        let a = try brass.rule("A")
        XCTAssertEqual(a.thickness, 2)
        XCTAssertEqual(a.bendRadius, 2)
        XCTAssertEqual(a.kFactor, 0.4)
        XCTAssertTrue(refusal { _ = try steel.rule("99") }?.hasPrefix("gauge_rule: ") ?? false)
        XCTAssertTrue(refusal { _ = try GaugeTable("unobtainium") }?.hasPrefix("gauge_count: ") ?? false)
        XCTAssertEqual(try SheetRule.gauge("aluminium", "10").thickness, 0.1019 * 25.4)
    }
}
