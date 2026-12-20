// Cancelling kernel calls: `Cancel` around sync calls, the `...Async` twins under a `Task`.
import Blacksmith
import Foundation
import XCTest

final class BlacksmithCancelTests: XCTestCase {
    private func spheres() throws -> (Solid, Solid) {
        (try Solid.sphere(10), try Solid.sphere(10).translate(8, 0, 0))
    }

    private func volumes(_ solids: Solid...) throws -> [Double] {
        try solids.map { try volume($0) }
    }

    private func volume(_ solid: Solid) throws -> Double {
        let mass: Mass = try solid.mass(1e-4)
        return mass.volume
    }

    func testATokenTriggeredFromProgressCancelsTheBooleanItReports() throws {
        let doc = try Document("mm")
        _ = try doc.apply(#"{"op": "add", "node": {"id": "a", "kind": "solid.sphere", "r": 10}}"#)
        _ = try doc.apply(#"{"op": "add", "node": {"id": "b", "kind": "solid.sphere", "r": 10, "at": [8, 0, 0]}}"#)
        _ = try doc.apply(#"{"op": "add", "node": {"id": "j", "kind": "solid.join", "solids": ["a", "b"]}}"#)
        let cancel = try Cancel()
        var reports = 0
        XCTAssertThrowsError(try cancel.run {
            try doc.evaluateWith { _, _, _, _ in
                reports += 1
                cancel.trigger()
            }
        }) { XCTAssertTrue($0 is CancellationError, "\($0)") }
        XCTAssertTrue(cancel.triggered)
        XCTAssertGreaterThan(reports, 0)
        // A later evaluation, not cancelled, resumes and builds the join.
        XCTAssertFalse(try doc.evaluate().contains("\"error\""))
    }

    func testATriggeredTokenCancelsAJoinAndLeavesTheInputs() throws {
        let (a, b) = try spheres()
        let before = try volumes(a, b)
        let cancel = try Cancel()
        cancel.trigger()
        XCTAssertThrowsError(try cancel.run { try a.join(b) }) { XCTAssertTrue($0 is CancellationError, "\($0)") }
        XCTAssertTrue(Cancel.lastErrorCancelled)
        XCTAssertEqual(try volumes(a, b), before)
        // The thread is disarmed after: the same join, no token, succeeds.
        XCTAssertGreaterThan(try volume(try a.join(b)), before[0])
    }

    func testAnUntriggeredTokenGivesTheSameResult() throws {
        let (a, b) = try spheres()
        let plain = try volume(try a.join(b))
        let cancel = try Cancel()
        XCTAssertEqual(try volume(try cancel.run { try a.join(b) }), plain)
        XCTAssertFalse(cancel.triggered)
    }

    func testATimeoutTriggersTheToken() throws {
        let cancel = try Cancel(timeout: 0.01)
        Thread.sleep(forTimeInterval: 0.05)
        XCTAssertTrue(cancel.triggered)
    }

    func testCancellingTheTaskCancelsTheJoin() async throws {
        let (a, b) = try spheres()
        let before = try volumes(a, b)
        let task = Task { try await a.joinAsync(b) }
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("the cancelled join returned a solid")
        } catch {
            XCTAssertTrue(error is CancellationError, "\(error)")
        }
        XCTAssertEqual(try volumes(a, b), before)
    }

    func testAnAsyncJoinNotCancelledGivesTheSameResult() async throws {
        let (a, b) = try spheres()
        let plain = try volume(try a.join(b))
        let joined = try await a.joinAsync(b)
        XCTAssertEqual(try volume(joined), plain)
        let mass: Mass = try await a.massAsync(1e-4)
        XCTAssertEqual(mass.volume, try volume(a))
        let mesh = try await a.meshAsync()
        XCTAssertGreaterThan(mesh.triangleCount, 0)
    }
}
