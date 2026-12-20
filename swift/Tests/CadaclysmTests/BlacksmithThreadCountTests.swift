// The kernel's thread count: set and read process-wide, and the same answer on any count.
import Blacksmith
import XCTest

final class BlacksmithThreadCountTests: XCTestCase {
    private func model() throws -> Solid {
        try Solid.cuboid(10, 10, 10).join(Solid.sphere(6).translate(5, 5, 10))
            .cut(Solid.cylinder(2, 30).translate(5, 5, -5))
    }

    func testTheThreadCountIsSetAndReadAndTheAnswerIsTheSame() throws {
        defer { try? Blacksmith.setThreadCount(0) }
        try Blacksmith.setThreadCount(1)
        XCTAssertEqual(Blacksmith.threadCount(), 1)
        let one = try model()
        let oneMass: Mass = try one.mass()
        let oneSum = try one.checksum()
        try Blacksmith.setThreadCount(3)
        XCTAssertEqual(Blacksmith.threadCount(), 3)
        try Blacksmith.setThreadCount(0)
        XCTAssertGreaterThanOrEqual(Blacksmith.threadCount(), 1)
        let every = try model()
        XCTAssertEqual(try every.checksum(), oneSum)
        let everyMass: Mass = try every.mass()
        XCTAssertEqual(everyMass.volume, oneMass.volume)
        XCTAssertThrowsError(try Blacksmith.setThreadCount(-1)) { XCTAssertTrue($0 is BuildError, "\($0)") }
    }
}
