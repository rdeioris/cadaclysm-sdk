// Equation-driven curves over the release library: NurbsCurve.fromEquation, Profile.equation and
// Sketch.addEquationCurveAt at parity with the Python reference's tests -- a helix, a parabola, a
// circle in degrees, a framed curve, an ellipse profile, a sketch curve, and the refusals in the
// library's words.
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

private func assertNear(_ got: SIMD3<Double>, _ want: SIMD3<Double>, _ tol: Double, _ what: String,
                        file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(abs(got.x - want.x) <= tol && abs(got.y - want.y) <= tol && abs(got.z - want.z) <= tol,
                  "\(what): got \(got), want \(want)", file: file, line: line)
}

final class BlacksmithEquationCurvesTests: XCTestCase {
    func testEquationCurves() throws {
        let helix = try NurbsCurve.fromEquation("r * cos(2 * pi * t)", "r * sin(2 * pi * t)", "pitch * t", t: (0, 2),
                                                paramsJSON: #"{"r": 5, "pitch": 3}"#)
        XCTAssertLessThanOrEqual(try XCTUnwrap(helix.fitError), 1e-4)
        XCTAssertGreaterThan(try XCTUnwrap(helix.samples), 100)
        let domain = try helix.domain
        XCTAssertEqual(domain.lo, 0)
        XCTAssertEqual(domain.hi, 2)
        assertNear(try helix.point(0.25), SIMD3(0, 5, 0.75), 1e-4, "helix point(0.25)")
        let want = 63.11768183667508
        XCTAssertEqual(try helix.length(1e-9).length, want, accuracy: 1e-6 * want)
        XCTAssertEqual(try helix.copy().samples, helix.samples)

        let parabola = try NurbsCurve.fromEquation("t", "t^2", t: (-1, 2))
        XCTAssertLessThan(try XCTUnwrap(parabola.fitError), 1e-12)
        assertNear(try parabola.point(1.5), SIMD3(1.5, 2.25, 0), 1e-12, "parabola point(1.5)")

        let circle = try NurbsCurve.fromEquation("4 * cos(deg(t))", "4 * sin(deg(t))", t: (0, 360))
        assertNear(try circle.point(90), SIMD3(0, 4, 0), 1e-4, "circle point(90)")
        assertNear(try circle.point(0), try circle.point(360), 1e-12, "circle seam")

        let frame = try Frame.of([10, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0])
        let framed = try NurbsCurve.fromEquation("t", "t^2", t: (0, 2), frame: frame)
        assertNear(try framed.point(2), SIMD3(10, 2, 4), 1e-12, "framed point(2)")

        XCTAssertNil(try NurbsCurve.fit([SIMD3(0, 0, 0), SIMD3(1, 1, 0), SIMD3(2, 0, 0)], degree: 2).samples)
    }

    func testEquationProfile() throws {
        let (ellipse, error) = try Profile.equation("2 * cos(deg(t))", "sin(deg(t))", t: (0, 360))
        XCTAssertLessThanOrEqual(error, 1e-4)
        XCTAssertEqual(try ellipse.areaProperties().area, 2 * Double.pi, accuracy: 1e-3)
    }

    func testEquationSketchCurve() throws {
        let s = try Sketch()
        let c = try s.addEquationCurveAt("r * cos(pi * t)", "r * sin(pi * t)", t: (0, 1), paramsJSON: #"{"r": 5}"#)
        XCTAssertEqual(Set([c.start, c.end, c.curve]).count, 3)
        XCTAssertEqual(try s.kind(c.curve), "equation_curve")
        XCTAssertTrue(try s.solve().converged)
        let p = try s.point(c.start)
        XCTAssertEqual(p.x, 5, accuracy: 1e-6)
        XCTAssertEqual(p.y, 0, accuracy: 1e-6)
    }

    func testEquationRefusals() throws {
        XCTAssertEqual(refusal { _ = try NurbsCurve.fromEquation("t", "sqrt(0.5 - t)", t: (0, 1)) },
                       "nurbs_curve_from_equation: y at t = 0.5: sqrt of a negative number")
        XCTAssertEqual(refusal { _ = try NurbsCurve.fromEquation("30 deg", "t", t: (0, 1)) },
                       "nurbs_curve_from_equation: x at t = 0: expected a length, got an angle")
        let profile = refusal { _ = try Profile.equation("t", "sqrt(t - 1)", t: (0, 2)) } ?? ""
        XCTAssertTrue(profile.hasPrefix("profile_equation: y at t = 0: "), profile)
    }
}
