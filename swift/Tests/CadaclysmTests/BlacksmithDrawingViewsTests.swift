// Drawing views, dimensions and the hole table, at parity with the Python reference's
// test_drawing_views_sections_details_and_breaks and test_drawing_dimensions_and_the_hole_table.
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

private func info(_ page: Page) throws -> [String: Any] {
    let data = Data(try page.info().utf8)
    return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

private func views(_ page: Page) throws -> [[String: Any]] { try XCTUnwrap(try info(page)["views"] as? [[String: Any]]) }

private func block() throws -> Solid {
    var b = try Solid.cuboid(40, 20, 10)
    for x in [-10.0, 10.0] {
        b = try b.cut(try Solid.cylinder(3, 20).translate(x, 0, -10), tolerance: 1e-3)
    }
    return b
}

final class BlacksmithDrawingViewsTests: XCTestCase {
    func testDrawingViews() throws {
        let b = try block()
        let page = try Page(units: "mm")
        let top = try page.addModelView([b], options: #"{"view":"top","at":[100,150],"tolerance":1e-4}"#)
        XCTAssertEqual(top, 0)
        let a = try page.addDerivedView(top, "section", options: #"{"line":[[-30,0],[30,0]],"letter":"A"}"#)
        let va = try views(page)[a]
        XCTAssertEqual(try XCTUnwrap(va["hatch_area"] as? Double), 280, accuracy: 280e-6)
        XCTAssertEqual(va["label"] as? String, "SECTION A-A")
        let front = try page.addModelView([b], options: #"{"at":[300,100],"tolerance":1e-4}"#)
        let above = try page.addDerivedView(front, "projected", options: #"{"side":"above"}"#)
        let d = try page.addDerivedView(above, "detail", options: #"{"centre":[-10,0],"radius":4,"letter":"B"}"#)
        XCTAssertEqual(try views(page)[d]["label"] as? String, "DETAIL B SCALE 2:1")
        XCTAssertEqual(try page.addViewBreak(front, start: -10, end: 10), 0)
        let paper = try XCTUnwrap(try views(page)[front]["paper"] as? [Double])
        XCTAssertEqual(paper[2] - paper[0], 26, accuracy: 1e-6)
        XCTAssertTrue(try page.svg().contains("SECTION A-A"))
        XCTAssertTrue(try page.dxf().contains("SECTION A-A"))
        XCTAssertTrue(refusal { _ = try page.addDerivedView(top, "section", options: #"{"line":[[-30,0],[30,0]],"letter":"A"}"#) }?
            .contains("already used") ?? false)
        XCTAssertTrue(refusal { _ = try page.addDerivedView(top, "projected", options: #"{"sid":"above"}"#) }?
            .contains("unknown option") ?? false)

        let p2 = try Page(units: "mm")
        let f2 = try p2.addModelView([b], options: #"{"at":[100,100],"tolerance":1e-4}"#)
        let t2 = try p2.addDerivedView(f2, "projected", options: #"{"side":"above"}"#)
        XCTAssertEqual(try p2.addDimension(f2, "horizontal", options: #"{"a":[-20,-10,-5],"b":{"point":[20,-10,-5]}}"#), 1)
        XCTAssertEqual(try p2.addDimension(f2, "angular", options: #"{"vertex":[-20,-10,-5],"a":[20,-10,-5],"b":[-20,-10,5]}"#), 1)
        let dims = try XCTUnwrap(try info(p2)["dimensions"] as? [[String: Any]])
        XCTAssertEqual(dims.compactMap { $0["text"] as? String }, ["40", "90°"])
        XCTAssertEqual(try p2.addDimension(t2, "auto"), 7)
        XCTAssertEqual(try p2.addHoleTable(t2), 2)
        let tables = try XCTUnwrap(try info(p2)["tables"] as? [[String: Any]])
        let rows = try XCTUnwrap(tables[0]["rows"] as? [[String]])
        XCTAssertEqual(Array(rows[1...]), [["A1", "10", "10", "Ø6 THRU"], ["A2", "30", "10", "Ø6 THRU"]])

        let s = try Sketch()
        let p0 = try s.addPoint(-20, -10), p1 = try s.addPoint(20, -10), p2p = try s.addPoint(20, 10)
        let line = try s.addLine(p0, p1)
        try s.length(line, 40)
        try s.verticalDistance(p1, p2p, 20)
        try s.distance(p0, p2p, 44.72135955, driving: false)
        let sk = try Page(units: "mm")
        let view = try sk.addModelView([b], options: #"{"view":"top","tolerance":1e-4}"#)
        XCTAssertEqual(try sk.addSketchDimensions(view, s), 2)
        XCTAssertEqual(try sk.addSketchDimensions(view, s, options: #"{"driven":true}"#), 3)
    }
}
