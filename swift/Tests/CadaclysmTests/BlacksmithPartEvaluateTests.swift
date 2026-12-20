// A part document evaluated as a part in one call over the release library: the same cabinet and
// figures as the Rust SDK's tests/part.rs -- its bodies with their solids, a configuration with
// params laid over and read back, and the kernel's refusals.
@testable import Blacksmith
import Foundation
import XCTest

private let cabinet = #"""
{"format": "cadaclysm-blacksmith", "version": 7, "units": "mm", "params": {"w": 600, "n": 3, "finish": "grey"},
  "nodes": [
    {"id": "case", "kind": "solid.cuboid", "x": "=w", "y": 400, "z": 20, "anchor": "base"},
    {"id": "shelf", "kind": "solid.cuboid", "x": "=w - 40", "y": 380, "z": 5, "anchor": "base", "at": "=zip(range(n) * 0, range(n) * 0, 100 + range(n) * 200)"},
    {"id": "door", "kind": "solid.cuboid", "x": "=w", "y": 10, "z": 800, "anchor": "base", "at": [0, -205, 0]},
    {"id": "case_body", "kind": "part.body", "body": "='case|' + finish", "solids": ["case", "shelf"]},
    {"id": "door_body", "kind": "part.body", "body": "door|white", "solids": ["door"]},
    {"id": "hinge", "kind": "frame.xy", "origin": ["=w / 2", -210, 0]},
    {"id": "j", "kind": "part.joint", "joint": "door", "type": "revolute", "parent": "case_body", "child": "door_body", "frame": "hinge", "range": ["0 deg", "100 deg"]},
    {"id": "top", "kind": "frame.xy", "origin": [0, 0, 20]},
    {"id": "ports", "kind": "part.connector", "connector": "ports", "type": "power", "body": "case_body", "frames": ["top"], "depth": 0, "length": 0}
  ],
  "configurations": [{"name": "frame only", "params": {}, "suppressed": {"door": true, "door_body": true, "j": true}}],
  "meta": {"dc": {"name": "Cabinet {w}"}},
  "commits": [{"id": "c0", "parents": [], "ops": [], "inverses": []}], "branches": {"main": "c0"}, "branch": "main", "head": "c0"}
"""#

final class BlacksmithPartEvaluateTests: XCTestCase {
    private func counts(_ e: PartEvaluation) -> [String] {
        e.bodies.map { "\($0.name):\($0.solids.count)" }
    }

    func testBodiesWithTheirSolidsAndTheRestAsJson() throws {
        let e = try evaluatePart(cabinet)
        XCTAssertEqual(counts(e), ["case|grey:4", "door|white:1"])
        let (lo, hi) = try e.bodies[1].solids[0].bounds
        XCTAssertEqual(hi.z - lo.z, 800, accuracy: 1e-3)
        XCTAssertTrue(e.json.contains(#""connectors": [{"name": "ports", "frame": [0, 0, 20, 1, 0, 0, 0, 1, 0, 0, 0, 1]}]"#), e.json)
        XCTAssertTrue(e.json.contains(#""joints": [{"child": "door|white", "type": "revolute", "frame": [300, -210, 0, "#), e.json)
        XCTAssertTrue(e.json.hasSuffix(#""params": {}, "meta": {"dc": {"name": "Cabinet {w}"}}, "errors": []}"#), e.json)
    }

    func testConfigurationParamsAndReadBack() throws {
        let e = try evaluatePart(cabinet, configuration: "frame only", params: #"{"w": 800, "n": 5, "finish": "='black'"}"#,
                                 read: ["w", "finish"])
        XCTAssertEqual(counts(e), ["case|black:6"])
        XCTAssertTrue(e.json.contains(#""joints": [], "params": {"w": 800, "finish": "black"}"#), e.json)
    }

    func testRefusalsInTheKernelsWords() throws {
        func message(_ body: () throws -> Void) -> String {
            do { try body() } catch let e as BuildError { return e.message } catch { XCTFail("not a BuildError: \(error)") }
            XCTFail("no error")
            return ""
        }
        XCTAssertTrue(message { _ = try evaluatePart(cabinet, configuration: "huge") }.hasPrefix("part_evaluate: "))
        XCTAssertEqual(message { _ = try evaluatePart(cabinet, params: "[1]") }, "part_evaluate: params: not a JSON object")
        let m = message { _ = try evaluatePart(cabinet, read: ["nope"]) }
        XCTAssertTrue(m.contains("`nope` is not a param"), m)
    }
}
