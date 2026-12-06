// PMI on a solid over the release library: Python's test_pmi_rides_with_a_solid_through_a_cut,
// test_pmi_refusals_name_the_call and test_from_node_keeps_the_files_pmi -- a cube, datum A on
// its bottom, flatness 0.05 on its top, a pin cut through the middle: both items still there,
// the flatness on the bored top; and samples/pmi-block.stp's three items through fromNode.
import Blacksmith
import Cadaclysm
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

/// samples/pmi-block.stp, found above this file, or a skip.
private func pmiBlock() throws -> String {
    var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    for _ in 0..<8 {
        let path = dir.appendingPathComponent("samples/pmi-block.stp").path
        if FileManager.default.fileExists(atPath: path) { return path }
        dir = dir.deletingLastPathComponent()
    }
    throw XCTSkip("no samples/pmi-block.stp above \(#filePath)")
}

private func face(_ index: Int, _ side: Int) -> PmiTarget { PmiTarget(node: 0, element: "face", index: index, side: side) }

final class BlacksmithPmiTests: XCTestCase {
    func testPmiRidesWithASolidThroughACut() throws {
        let cube = try Solid.cuboid(10, 10, 10)
        let top = try cube.faces().max(.z).one(), bottom = try cube.faces().min(.z).one()
        let marked = try cube.withDatum(bottom, "A").withTolerance("flatness", [top], [], value: 0.05)
        let cut = try marked.cut(try Solid.cylinder(2, 20).translate(0, 0, -10))
        let items = try cut.pmi
        XCTAssertEqual(items.map { $0.kind }, ["datum", "tolerance"])
        XCTAssertEqual(items.first?.label, "A")
        XCTAssertEqual(items.last?.type, "flatness")
        XCTAssertEqual(items.last?.callout, "\u{23e5} 0.05")
        XCTAssertEqual(items.first?.targets, [face(try cut.faces().min(.z).one(), 0)])
        XCTAssertEqual(items.last?.targets, [face(try cut.faces().max(.z).one(), 0)], "the flatness is on the bored top")
        XCTAssertEqual(items.last?.value, 0.05)
        XCTAssertNil(items.last?.lower)
        XCTAssertEqual(items.last?.polylines.count, 0)
        XCTAssertEqual(try cube.pmi.count, 0)
        let ends = [try cube.faces().min(.x).one(), try cube.faces().max(.x).one()]
        let noted = try cube.withDimension("linear_distance", ends, [], originCount: 1, value: 10, lower: -0.1, upper: 0.1)
            .withNote([], [3], "deburr")
        XCTAssertEqual(try noted.pmi.map { $0.callout }, ["10 \u{b1}0.1", "deburr"])
        XCTAssertEqual(try noted.pmi[0].targets, [face(ends[0], 0), face(ends[1], 1)])
        XCTAssertEqual(try noted.pmi[1].targets, [PmiTarget(node: 0, element: "edge", index: 3, side: 0)])
        XCTAssertEqual(try noted.withoutPmi(0).pmi.map { $0.kind }, ["note"])
        let framed = try marked.withTolerance("perpendicularity", [ends[0]], [], value: 0.1, datums: ["A"])
        XCTAssertEqual(try framed.pmi[2].datums, [PmiDatum(label: "A", modifiers: [])])
        XCTAssertTrue(refusal { _ = try framed.withoutPmi(0) }?.contains("remove the tolerance first") ?? false)
    }

    func testPmiRefusalsNameTheCall() throws {
        let cube = try Solid.cuboid(10, 10, 10)
        XCTAssertTrue(refusal { _ = try cube.withTolerance("wobbliness", [0], [], value: 0.05) }?.hasPrefix("with_tolerance: \"wobbliness\"") ?? false)
        XCTAssertTrue(refusal { _ = try cube.withDimension("wobbliness", [0], [], value: 1) }?.hasPrefix("with_dimension: ") ?? false)
        XCTAssertTrue(refusal { _ = try cube.withDatum(0, "A").withDatum(1, "A") }?.contains("already defined") ?? false)
        XCTAssertTrue(refusal { _ = try cube.withTolerance("flatness", [0], [], value: 0.05, datums: ["B"]) }?.contains("not defined") ?? false)
    }

    func testFromNodeKeepsTheFilesPmi() throws {
        let scene = try Cadaclysm.open(try pmiBlock())
        let theirs = scene.pmi
        let solid = try Solid.fromNode(scene, theirs[0].targets[0].node, placed: false)
        scene.close()
        let ours = try solid.pmi
        XCTAssertEqual(ours.map { $0.callout }, ["A", "\u{23e5} 0.05", "20 \u{b1}0.1"])
        for (a, b) in zip(ours, theirs) {
            XCTAssertEqual(a.targets, b.targets.map { PmiTarget(node: 0, element: $0.element, index: $0.index, side: $0.side) })
        }
    }

    // Python's test_a_tolerance_held_per_unit.
    func testAToleranceHeldPerUnit() throws {
        let cube = try Solid.cuboid(10, 10, 10)
        let flat = try cube.withTolerance("flatness", [try cube.faces().max(.z).one()], [], value: 0.05)
        let square = try flat.withPmiUnit(0, area: "square", size: 2.5)
        let item = try square.pmi[0]
        XCTAssertEqual(item.callout, "\u{23e5} 0.05/2.5\u{d7}2.5")
        XCTAssertEqual(item.unitArea, "square")
        XCTAssertEqual(item.unitSize, 2.5)
        XCTAssertNil(item.unitSecondSize)
        XCTAssertEqual(try flat.withPmiUnit(0, area: "rectangular", size: 2, second: 4).pmi[0].callout, "\u{23e5} 0.05/2\u{d7}4")
        XCTAssertEqual(try flat.withPmiUnit(0, size: 15).pmi[0].callout, "\u{23e5} 0.05/15")
        XCTAssertEqual(try flat.withPmiUnit(0, area: "circular", size: 3).pmi[0].callout, "\u{23e5} 0.05/\u{2300}3")
        let cleared = try square.withPmiUnit(0).pmi[0]
        XCTAssertEqual(cleared.callout, "\u{23e5} 0.05")
        XCTAssertNil(cleared.unitSize)
        XCTAssertEqual(cleared.unitArea, "")
        XCTAssertNil(try flat.pmi[0].unitSize)
        XCTAssertEqual(try flat.pmi[0].unitArea, "")
        XCTAssertTrue(refusal { _ = try flat.withPmiUnit(0, area: "rectangular", size: 2) }?
            .hasPrefix("with_pmi_unit: a rectangle takes a second size") ?? false)
        XCTAssertTrue(refusal { _ = try flat.withPmiUnit(1, area: "square", size: 2) }?
            .hasPrefix("with_pmi_unit: item 1 is not one of") ?? false)
    }

    func testFromNodeKeepsAPerUnitTolerance() throws {
        let scene = try Cadaclysm.open(try nistFixture("nist_ftc_10_asme1_ap242-e2.stp"))
        guard let per = scene.pmi.first(where: { $0.unitSize != nil }) else {
            scene.close()
            return XCTFail("no per-unit item")
        }
        XCTAssertEqual(per.callout, "\u{23e4} 0.2/15")
        let solid = try Solid.fromNode(scene, per.targets[0].node, placed: false)
        scene.close()
        let carried = try solid.pmi.filter { $0.unitSize != nil }
        XCTAssertEqual(carried.map { $0.callout }, ["\u{23e4} 0.2/15"])
        XCTAssertEqual(carried.map { $0.unitSize }, [15])
        XCTAssertEqual(carried.map { $0.unitArea }, [""])
    }

    private func near(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Bool { ((a - b) * (a - b)).sum() < 1e-18 }

    // Python's test_a_saved_view_rides_with_a_solid.
    func testASavedViewRidesWithASolid() throws {
        let cube = try Solid.cuboid(10, 10, 10)
        let top = try cube.faces().max(.z).one(), bottom = try cube.faces().min(.z).one()
        let marked = try cube.withDatum(bottom, "A").withTolerance("flatness", [top], [], value: 0.05)
        let viewed = try marked.withPmiView("MBD_A", eye: SIMD3(0, 0, 50), direction: SIMD3(0, 0, -1), up: SIMD3(0, 1, 0),
                                            viewPlaneDistance: 40, windowWidth: 20, windowHeight: 15, backClip: 90,
                                            clipPlanes: [PmiClipPlane(point: SIMD3(0, 0, 0), normal: SIMD3(2, 0, 0))],
                                            items: [1, 0])
        let views = try viewed.pmiViews
        XCTAssertEqual(views.count, 1)
        guard let view = views.first else { return }
        XCTAssertEqual(view.index, 0)
        XCTAssertEqual(view.name, "MBD_A")
        XCTAssertEqual(view.eye, SIMD3(0, 0, 50))
        XCTAssertEqual(view.direction, SIMD3(0, 0, -1))
        XCTAssertEqual(view.up, SIMD3(0, 1, 0))
        XCTAssertFalse(view.perspective)
        XCTAssertEqual([view.viewPlaneDistance, view.windowWidth, view.windowHeight], [40, 20, 15])
        XCTAssertNil(view.frontClip)
        XCTAssertEqual(view.backClip, 90)
        XCTAssertEqual(view.items, [0, 1])
        XCTAssertEqual(view.clipPlanes, [PmiClipPlane(point: SIMD3(0, 0, 0), normal: SIMD3(1, 0, 0))])
        XCTAssertEqual(try marked.pmiViews.count, 0)
        let moved = try viewed.translate(5, 0, 0).pmiViews[0]
        XCTAssertTrue(near(moved.eye, SIMD3(5, 0, 50)) && near(moved.clipPlanes[0].point, SIMD3(5, 0, 0)))
        XCTAssertEqual(try viewed.cut(try Solid.cylinder(2, 20).translate(0, 0, -10)).pmiViews[0].items, [0, 1])
        XCTAssertEqual(try viewed.withoutPmi(0).pmiViews[0].items, [0])
        XCTAssertEqual(try viewed.withoutPmiView(0).pmiViews.count, 0)
        XCTAssertTrue(refusal { _ = try marked.withPmiView("x", eye: SIMD3(0, 0, 1), direction: SIMD3(0, 0, -1), up: SIMD3(0, 1, 0), items: [2]) }?
            .hasPrefix("with_pmi_view: item 2 is not one of the solid's 2") ?? false)
        XCTAssertTrue(refusal { _ = try marked.withPmiView("x", eye: SIMD3(0, 0, 1), direction: SIMD3(0, 0, -1), up: SIMD3(0, 0, 2)) }?
            .hasPrefix("with_pmi_view: up lies along the direction") ?? false)
        XCTAssertTrue(refusal { _ = try marked.withoutPmiView(0) }?.hasPrefix("without_pmi_view:") ?? false)
    }

    // Python's test_a_saved_view_is_written_to_step_and_read_back.
    func testASavedViewIsWrittenToStepAndReadBack() throws {
        let cube = try Solid.cuboid(10, 10, 10)
        let viewed = try cube.withTolerance("flatness", [try cube.faces().max(.z).one()], [], value: 0.05)
            .withPmiView("Section", eye: SIMD3(30, 0, 0), direction: SIMD3(-1, 0, 0), up: SIMD3(0, 0, 1), perspective: true,
                         viewPlaneDistance: 30, windowWidth: 12, windowHeight: 12, frontClip: 1,
                         clipPlanes: [PmiClipPlane(point: SIMD3(0, 0, 0), normal: SIMD3(1, 0, 0))], items: [0])
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("cadaclysm-swift-viewed-\(getpid()).stp").path
        try viewed.step(path)
        defer { try? FileManager.default.removeItem(atPath: path) }
        let scene = try Cadaclysm.open(path)
        let views = scene.pmiViews
        XCTAssertEqual(views.count, 1)
        guard let view = views.first else { return scene.close() }
        XCTAssertEqual(view.name, "Section")
        XCTAssertTrue(view.perspective)
        XCTAssertEqual(view.frontClip, 1)
        XCTAssertNil(view.backClip)
        XCTAssertTrue(near(view.eye, SIMD3(30, 0, 0)) && near(view.direction, SIMD3(-1, 0, 0)) && near(view.up, SIMD3(0, 0, 1)))
        let pmi = scene.pmi
        XCTAssertEqual(view.items.map { pmi[$0].callout }, ["\u{23e5} 0.05"])
        XCTAssertEqual(view.clipPlanes.count, 1)
        XCTAssertTrue(near(view.clipPlanes[0].normal, SIMD3(1, 0, 0)) && abs(view.clipPlanes[0].point.x) < 1e-9)
        let back = try Solid.fromNode(scene, pmi[0].targets[0].node)
        scene.close()
        let kept = try back.pmiViews
        XCTAssertEqual(kept.map { $0.name }, ["Section"])
        XCTAssertEqual(kept.first?.items, [0])
        XCTAssertEqual(kept.first?.perspective, true)
        XCTAssertTrue(near(kept[0].eye, SIMD3(30, 0, 0)) && near(kept[0].clipPlanes[0].normal, SIMD3(1, 0, 0)))
    }

    // Python's test_from_node_keeps_the_files_views: NIST FTC-11's views on its one body, MBD_B
    // with its section plane.
    func testFromNodeKeepsTheFilesViews() throws {
        let scene = try Cadaclysm.open(try nistFixture("nist_ftc_11_asme1_ap242-e2.stp"))
        let theirs = scene.pmiViews
        let solid = try Solid.fromNode(scene, scene.pmi[0].targets[0].node, placed: false)
        scene.close()
        let ours = try solid.pmiViews
        XCTAssertEqual(ours.map { $0.name }, theirs.map { $0.name })
        guard let section = ours.first(where: { $0.name == "MBD_B" }) else { return XCTFail("no MBD_B") }
        XCTAssertEqual(section.clipPlanes.count, 1)
        XCTAssertTrue(near(section.clipPlanes.first?.normal ?? .zero, SIMD3(1, 0, 0)))
        XCTAssertGreaterThan(ours.map { $0.items.count }.reduce(0, +), 0)
    }
}
