// The expression language on its own over the release library: Python's
// test_expression_values_names_and_spans -- a value with an environment, the unit, the names,
// each error's span (and one with none), the handle's lifetime.
@testable import Blacksmith
import Foundation
import XCTest

final class BlacksmithExpressionTests: XCTestCase {
    func testValuesUnitsAndNames() throws {
        let x = try Expression("w + 600 mm")
        XCTAssertEqual(try x.evaluate(#"{"w": 400}"#), "1000")
        x.close()
        XCTAssertEqual(try Expression("1 m").evaluate(), "1000", "no environment, lengths in mm")
        XCTAssertEqual(try Expression.parse("1 m", unit: "m").evaluate(""), "1")
        XCTAssertEqual(try Expression("racks.kw").evaluate(#"{"racks": [{"kw": 40}, {"kw": 12}]}"#), "[40, 12]")
        let rack = try Expression("u * 44.45 mm + base")
        XCTAssertEqual(try rack.names(), ["u", "base"])
        let values = try (0..<3).map { try rack.evaluate(#"{"u": \#($0), "base": 100}"#) }
        XCTAssertEqual(values, ["100", "144.45", "188.9"])
    }

    func testErrorsCarryTheirSpan() throws {
        func refused(_ body: () throws -> Void) -> ExpressionError? {
            do { try body() } catch let e as ExpressionError { return e } catch { XCTFail("not an ExpressionError: \(error)") }
            return nil
        }
        var e = refused { _ = try Expression("1 + * 2") }
        XCTAssertEqual(e?.message, "expression_parse: expected a value, found `*`")
        XCTAssertEqual(e?.start, 4)
        XCTAssertEqual(e?.end, 5)
        XCTAssertEqual(e?.span, 4..<5)
        e = refused { _ = try Expression("a + b * 2").evaluate(#"{"a": 1}"#) }
        XCTAssertEqual(e?.message, "expression_evaluate: unknown name `b`")
        XCTAssertEqual(e?.span, 4..<5)
        e = refused { _ = try Expression("1 / 0").evaluate() }
        XCTAssertEqual(e?.message, "expression_evaluate: division by zero")
        XCTAssertNil(e?.start)
        XCTAssertNil(e?.end)
        XCTAssertNil(e?.span)

        let x = try Expression("a * 2")
        x.close()
        x.close()
        XCTAssertTrue(x.isClosed)
        XCTAssertThrowsError(try x.evaluate()) { XCTAssertEqual(($0 as? BuildError)?.message, "expression: closed") }
        XCTAssertThrowsError(try x.names()) { XCTAssertEqual(($0 as? BuildError)?.message, "expression: closed") }
        for _ in 0..<2000 {   // no leak: each parse and value is freed as it goes
            let y = try Expression("a * 2")
            XCTAssertEqual(try y.evaluate(#"{"a": 1}"#), "2")
            y.close()
        }
    }
}
