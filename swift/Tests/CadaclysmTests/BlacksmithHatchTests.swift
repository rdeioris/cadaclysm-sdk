// Hatches as values over the release library: Python's hatch pins -- a 100 x 60 plate with a
// radius-10 hole hatched ANSI31 and with a custom .pat pattern, moved and scaled, the Rhino
// hatches.3dm sample, sketch region and boundary hatches and a page's DXF.
@testable import Blacksmith
import Foundation
import XCTest

private let models = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../../../../../../crates/cadaclysm-rhino3dm/tests/models").standardizedFileURL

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

private func near(_ a: Double, _ b: Double, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertEqual(a, b, accuracy: 1e-9 * max(1, abs(b)), what, file: file, line: line)
}

private func total(_ segments: [(start: SIMD3<Double>, end: SIMD3<Double>)]) -> Double {
    segments.reduce(0) { s, seg in
        let d = seg.end - seg.start
        return s + (d * d).sum().squareRoot()
    }
}

private func plate() throws -> Profile {
    try Profile.rect(100, 60).translate(50, 30).withHole(try Profile.circle(10).translate(30, 30))
}

private let mineText = "*MINE, dash dot\n0, 0,0, 0,4, 6,-2,0,-2\n90, 1,0, 0,8\n"

final class BlacksmithHatchTests: XCTestCase {
    func testAPlateHatchHasItsSegmentsAreaLoopsAndFacts() throws {
        let hatch = try plate().hatch("ANSI31")
        let segments = try hatch.segments()
        XCTAssertEqual(segments.count, 43)
        near(total(segments), 1789.8485299343522, "total length")
        let ap = try hatch.areaProperties()
        near(ap.area, 5685.84073464102, "area")
        near(ap.centroid.x, 51.10505826673956, "centroid x")
        near(ap.centroid.y, 30.0, "centroid y")
        near(ap.perimeter, 382.8318530717958, "perimeter")
        XCTAssertEqual(try hatch.curves3d().count, 2)
        XCTAssertEqual(try hatch.explode().count, 45)
        let info = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(try hatch.info().utf8)) as? [String: Any])
        XCTAssertEqual(info["pattern"] as? String, "ANSI31")
        XCTAssertEqual(info["loops"] as? Int, 2)
        XCTAssertEqual(info["outer_loops"] as? Int, 1)
        XCTAssertEqual(info["segments"] as? Int, 43)
        XCTAssertEqual(info["solid"] as? Bool, false)
        near(try hatch.profile().areaProperties().area, 5685.84073464102, "the region's area")
        XCTAssertEqual(try hatch.frame(), [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1])
    }

    func testACustomPatPatternReadsBackBitForBit() throws {
        XCTAssertEqual(try Hatch.patNames(mineText), ["MINE"])
        let mine = try plate().hatch("MINE", angle: 0.5, scale: 2.0, pat: mineText)
        let segments = try mine.segments()
        XCTAssertEqual(segments.count, 89)
        near(total(segments), 783.5973511041998, "total length")
        XCTAssertEqual(try mine.patternPat(), "*MINE, dash dot\n0, 0,0, 0,4, 6, -2, 0, -2\n90, 1,0, 0,8\n")
    }

    func testATransformedHatchMovesItsPlaneAndScalesItsPattern() throws {
        let hatch = try plate().hatch("ANSI31")
        let moved = try hatch.transform([1, 0, 0, 10, 0, 1, 0, 20, 0, 0, 1, 5, 0, 0, 0, 1])
        XCTAssertEqual(try moved.segments().count, 43)
        near(total(try moved.segments()), 1789.8485299343522, "moved total")
        XCTAssertEqual(try moved.frame(), [10, 20, 5, 1, 0, 0, 0, 1, 0, 0, 0, 1])
        let doubled = try hatch.transform([2, 0, 0, 0, 0, 2, 0, 0, 0, 0, 2, 0, 0, 0, 0, 1])
        XCTAssertEqual(try doubled.segments().count, 43)
        near(total(try doubled.segments()), 3579.6970598687044, "doubled total")
        near(try doubled.areaProperties().area, 4 * 5685.84073464102, "doubled area")
    }

    func testAnUnknownPatternOrAZeroScaleIsRefused() throws {
        let brick = refusal { _ = try plate().hatch("BRICK") }
        XCTAssertTrue(brick?.hasPrefix("hatch_new: ") == true && brick?.contains("BRICK") == true, brick ?? "no refusal")
        let zero = refusal { _ = try plate().hatch("ANSI31", scale: 0) }
        XCTAssertTrue(zero?.hasPrefix("hatch_new: ") == true, zero ?? "no refusal")
    }

    func testTheRhinoSampleHatchesRead() throws {
        let data = [UInt8](try Data(contentsOf: models.appendingPathComponent("hatches.3dm")))
        XCTAssertEqual(try Hatch.count3dm(data), 6)
        let plate = try Hatch.read3dm(data, 0).areaProperties()
        near(plate.area, 5293.141652942297, "Rhino plate area")
        XCTAssertEqual(plate.centroid.x, 50, accuracy: 1e-9)
        XCTAssertEqual(plate.centroid.y, 30, accuracy: 1e-9)
        near(try Hatch.read3dm(data, 5).areaProperties().area, 3000, "dashes area")
        let past = refusal { _ = try Hatch.read3dm(data, 99) }
        XCTAssertTrue(past?.hasPrefix("hatch_read_3dm: ") == true, past ?? "no refusal")
    }

    func testSketchRegionAndBoundaryHatches() throws {
        let s = try Sketch()
        let p = try [(0.0, 0.0), (100, 0), (100, 60), (0, 60)].map { try s.addPoint($0.0, $0.1) }
        for i in 0..<4 { try s.addLine(p[i], p[(i + 1) % 4]) }
        let circle = try s.addCircle(try s.addPoint(30, 30), 10)
        XCTAssertEqual(try s.addRegionHatch(SIMD2(80, 30), pattern: "ANSI31"), 0)
        let region = try s.hatch(0)
        XCTAssertEqual(try region.segments().count, 43)
        near(total(try region.segments()), 1789.8485299343522, "region total")
        XCTAssertEqual(try s.addBoundaryHatch([circle], pattern: "ANSI37", angle: 0, scale: 2), 1)
        near(try s.hatch(1).areaProperties().area, 314.1592653589793, "boundary area")
        XCTAssertEqual(try s.hatchCount(), 2)
        try s.removeHatch(0)
        XCTAssertEqual(try s.hatchCount(), 1)
        let past = refusal { _ = try s.hatch(5) }
        XCTAssertTrue(past?.hasPrefix("sketch_hatch: ") == true, past ?? "no refusal")
    }

    func testAPageWritesACustomPatternToDxf() throws {
        let mine = try plate().hatch("MINE", angle: 0.5, scale: 2.0, pat: mineText)
        let page = try Page(units: "mm")
        XCTAssertTrue(try page.addHatchValue(mine) === page)
        let lines = try page.dxf().split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        var named = -1, custom = -1
        var i = 0
        while i + 1 < lines.count {
            if named < 0 && lines[i] == "2" && lines[i + 1] == "MINE" {
                named = i
            } else if named >= 0 && lines[i] == "76" && lines[i + 1] == "2" {
                custom = i
                break
            }
            i += 2
        }
        XCTAssertTrue(named >= 0 && custom > named, "the HATCH names MINE and marks it custom")
    }
}
