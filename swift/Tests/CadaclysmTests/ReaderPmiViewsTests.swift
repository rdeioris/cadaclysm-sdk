// Saved views and per-unit tolerances over the release library: Python's
// test_ctc_01_has_its_saved_view and test_a_per_unit_flatness_reads_its_unit, on NIST CTC-02
// (views MBD_A, MBD_B, MBD_C) and CTC-03 (one per-unit flatness).
import Cadaclysm
import Foundation
import XCTest

/// A NIST PMI fixture: this checkout's `steptools-fixtures/nist-pmi`, else the main checkout's
/// a worktree's `.git` file leads to, or a skip.
func nistFixture(_ name: String) throws -> String {
    let files = FileManager.default
    var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    for _ in 0..<10 {
        let direct = dir.appendingPathComponent("steptools-fixtures/nist-pmi/\(name)").path
        if files.fileExists(atPath: direct) { return direct }
        let git = dir.appendingPathComponent(".git")
        var isDir: ObjCBool = false
        if files.fileExists(atPath: git.path, isDirectory: &isDir), !isDir.boolValue,
           let text = try? String(contentsOf: git, encoding: .utf8),
           let line = text.split(whereSeparator: \.isNewline).first(where: { $0.hasPrefix("gitdir:") }) {
            let gitdir = URL(fileURLWithPath: line.dropFirst("gitdir:".count).trimmingCharacters(in: .whitespaces),
                             relativeTo: dir)
            if let common = try? String(contentsOf: gitdir.appendingPathComponent("commondir"), encoding: .utf8) {
                let main = gitdir.appendingPathComponent(common.trimmingCharacters(in: .whitespacesAndNewlines))
                    .standardizedFileURL.deletingLastPathComponent()
                let path = main.appendingPathComponent("steptools-fixtures/nist-pmi/\(name)").path
                if files.fileExists(atPath: path) { return path }
            }
        }
        dir = dir.deletingLastPathComponent()
    }
    throw XCTSkip("\(name) is not in this checkout")
}

final class ReaderPmiViewsTests: XCTestCase {
    func testCtc02HasItsSavedViews() throws {
        let scene = try Cadaclysm.open(try nistFixture("nist_ctc_02_asme1_ap242-e2.stp"))
        defer { scene.close() }
        let views = scene.pmiViews
        XCTAssertEqual(views.map { $0.name }, ["MBD_A", "MBD_B", "MBD_C"])
        guard views.count == 3 else { return }
        let a = views[0]
        XCTAssertEqual(a.index, 0)
        XCTAssertEqual(a.direction.x, -0.654409268984157, accuracy: 1e-9)
        XCTAssertEqual(a.direction.y, 0.618304471791372, accuracy: 1e-9)
        XCTAssertEqual(a.direction.z, 0.435256348409089, accuracy: 1e-9)
        XCTAssertEqual(a.viewPlaneDistance, 1661.47497558594, accuracy: 1e-6)
        XCTAssertFalse(a.perspective)
        XCTAssertTrue(a.windowWidth > 0 && a.windowHeight > 0)
        XCTAssertEqual((a.up * a.up).sum(), 1, accuracy: 1e-9)
        XCTAssertEqual((a.direction * a.up).sum(), 0, accuracy: 1e-9)
        let pmi = scene.pmi
        let shown = views[2].items
        XCTAssertEqual(shown, shown.sorted())
        XCTAssertTrue(shown.map { pmi[$0].callout }.contains("\u{23e5} 0.05"), "MBD_C shows the flatness 0.05")
        XCTAssertTrue(pmi.allSatisfy { $0.unitSize == nil && $0.unitSecondSize == nil && $0.unitArea == "" })
        XCTAssertTrue(views.allSatisfy { $0.clipPlanes.isEmpty })
    }

    func testASectionViewReadsItsPlane() throws {
        let scene = try Cadaclysm.open(try nistFixture("nist_ftc_11_asme1_ap242-e2.stp"))
        defer { scene.close() }
        let cutting = scene.pmiViews.filter { !$0.clipPlanes.isEmpty }
        XCTAssertEqual(cutting.map { $0.name }, ["MBD_B"])
        guard let plane = cutting.first?.clipPlanes.first else { return }
        XCTAssertEqual(cutting[0].clipPlanes.count, 1)
        XCTAssertEqual(((plane.point - SIMD3(0, 0, 0)) * (plane.point - SIMD3(0, 0, 0))).sum(), 0, accuracy: 1e-18)
        XCTAssertEqual(((plane.normal - SIMD3(1, 0, 0)) * (plane.normal - SIMD3(1, 0, 0))).sum(), 0, accuracy: 1e-18)
    }

    func testAPerUnitFlatnessReadsItsUnit() throws {
        let scene = try Cadaclysm.open(try nistFixture("nist_ctc_03_asme1_ap242-e2.stp"))
        defer { scene.close() }
        let per = scene.pmi.filter { $0.unitSize != nil }
        XCTAssertEqual(per.map { $0.callout }, ["\u{23e5} 0.127/6.35\u{d7}6.35"])
        guard let item = per.first else { return }
        XCTAssertEqual(item.unitArea, "rectangular")
        XCTAssertEqual(item.unitSize ?? .nan, 6.35, accuracy: 1e-9)
        XCTAssertEqual(item.unitSecondSize ?? .nan, 6.35, accuracy: 1e-9)
    }
}
