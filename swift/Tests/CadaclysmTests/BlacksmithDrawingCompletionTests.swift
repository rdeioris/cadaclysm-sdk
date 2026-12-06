// Drawing sheets -- paper, layers, annotations, tables, the parts list and PDF -- at parity with
// the Python reference's test_drawing_sheets_paper_annotations_parts_list_and_pdf.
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

private func block() throws -> Solid {
    var b = try Solid.cuboid(40, 20, 10)
    for x in [-10.0, 10.0] {
        b = try b.cut(try Solid.cylinder(3, 20).translate(x, 0, -10), tolerance: 1e-3)
    }
    return try b.withProperty("name", "Bracket").withProperty("part_number", "BR-7")
}

private func text(_ bytes: [UInt8]) -> String { String(decoding: bytes, as: UTF8.self) }

final class BlacksmithDrawingCompletionTests: XCTestCase {
    func testDrawingCompletion() throws {
        let b = try block()
        let page = try Page(units: "mm")
        try page.setPaper(#"{"size":"iso-a4","title_block":{"fields":{"revision":"B"}}}"#)
        try page.setLayer("visible", options: #"{"colour":[0,0,1],"weight":0.35}"#)
        let v = try page.addModelView([b], options: #"{"view":"top","at":[120,140],"scale":2,"tolerance":1e-4,"centre_marks":true}"#)
        XCTAssertEqual(v, 0)
        XCTAssertEqual(try page.addAnnotation(v, "note", options: #"{"text":"2 HOLES THRU","leader":{"point":[10,3,5]}}"#), 1)
        XCTAssertEqual(try page.addAnnotation(v, "gdt", options:
            #"{"characteristic":"position","tolerance":0.1,"diameter":true,"datums":["A"],"leader":{"point":[-10,3,5]}}"#), 1)
        XCTAssertEqual(try page.addTable("revision", options:
            #"{"rows":[{"rev":"B","description":"Holes moved","date":"2026-11-30","by":"RD"}]}"#), 1)

        var i = try info(page)
        let fields = try XCTUnwrap((i["paper"] as? [String: Any])?["fields"] as? [String: Any])
        XCTAssertEqual(fields["title"] as? String, "Bracket")
        XCTAssertEqual(fields["number"] as? String, "BR-7")
        XCTAssertEqual(fields["revision"] as? String, "B")
        XCTAssertEqual(fields["scale"] as? String, "2:1")
        let annotations = try XCTUnwrap(i["annotations"] as? [[String: Any]])
        XCTAssertEqual(annotations.compactMap { $0["kind"] as? String }, ["centre_mark", "centre_mark", "note", "gdt"])

        let asm = try Assembly("top")
        try asm.place(b, try Frame(values: [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]))
        XCTAssertEqual(try page.addPartsList(asm, options: #"{"balloons":0,"columns":["part_number","name"]}"#), 1)
        i = try info(page)
        let balloons = try XCTUnwrap(i["balloons"] as? [[String: Any]])
        XCTAssertEqual(balloons.first?["item"] as? String, "1")
        let tables = try XCTUnwrap(i["tables"] as? [[String: Any]])
        let rows = try XCTUnwrap(tables[1]["rows"] as? [[String]])
        XCTAssertEqual(rows[1], ["1", "1", "BR-7", "Bracket"])

        let svg = try page.svg()
        XCTAssertTrue(svg.contains(#"viewBox="0 0 297 210""#))
        XCTAssertTrue(svg.contains("2 HOLES THRU"))

        let one = text(try page.pdf())
        XCTAssertTrue(one.hasPrefix("%PDF-1.7"))
        XCTAssertTrue(one.contains("/MediaBox [0 0 841.8898 595.2756]"))
        let second = try Page(units: "mm")
        try second.setPaper(#"{"size":"ansi-b"}"#)
        let two = text(try Page.pagesPdf([page, second]))
        XCTAssertTrue(two.contains("/Count 2"))
        XCTAssertTrue(two.contains("/MediaBox [0 0 1224 792]"))

        XCTAssertTrue(refusal { try page.setPaper(#"{"size":"A9"}"#) }?.hasPrefix("page_set_paper: size") ?? false)
        XCTAssertTrue(refusal { _ = try page.addAnnotation(5, "note", options: #"{"text":"x"}"#) }?
            .contains("no view 5") ?? false)
        XCTAssertTrue(refusal { _ = try Page.pagesPdf([]) }?.contains("no pages") ?? false)
    }
}
