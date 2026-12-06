// Surfaces and solids from formulas, implicit fields and lattice infills over the release library:
// NurbsSurface.fromEquation/fromHeight, Solid.fromEquation/fromHeight/fromImplicit/latticeInfill and
// TriangleMesh.fromImplicit and file at parity with the Python reference's tests -- a torus, a sphere's
// poles, an open surface refused then thickened, height fields, an implicit sphere, a box's planes,
// half a gyroid, lattice infills, and the refusals in the library's words.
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

/// The solid's volume, measured to a part in a million.
private func volume(_ solid: Solid) throws -> Double {
    let mass: Mass = try solid.mass(1e-6)
    return mass.volume
}

private let twoPi: Double = 2 * Double.pi
private let torusParams = #"{"R": 10, "r": 3}"#
private let torusX = "(R + r * cos(v)) * cos(u)"
private let torusY = "(R + r * cos(v)) * sin(u)"
private let torusZ = "r * sin(v)"

final class BlacksmithEquationSolidsTests: XCTestCase {
    func testTorusSheetAndSolid() throws {
        let (sheet, fit) = try NurbsSurface.fromEquation(torusX, torusY, torusZ, u: (0, twoPi), v: (0, twoPi),
                                                         paramsJSON: torusParams, tolerance: 1e-4)
        XCTAssertTrue(fit.closedU && fit.closedV && fit.periodicU && fit.periodicV, "\(fit)")
        XCTAssertLessThanOrEqual(fit.error, 1e-4)
        XCTAssertGreaterThan(fit.samples, 100)
        XCTAssertEqual(sheet.fitError, fit.error)

        let (body, solidFit) = try Solid.fromEquation(torusX, torusY, torusZ, u: (0, twoPi), v: (0, twoPi),
                                                      paramsJSON: torusParams, tolerance: 1e-4)
        let want: Double = 2 * Double.pi * Double.pi * 10 * 9
        XCTAssertEqual(try volume(body), want, accuracy: 1e-4 * want)
        XCTAssertEqual(body.fitError, solidFit.error)
    }

    func testSpherePoles() throws {
        let (ball, fit) = try Solid.fromEquation("4 * sin(v) * cos(u)", "4 * sin(v) * sin(u)", "4 * cos(v)",
                                                 u: (0, twoPi), v: (0, Double.pi))
        XCTAssertEqual([fit.poleU0, fit.poleU1, fit.poleV0, fit.poleV1], [false, false, true, true])
        let want: Double = 4.0 / 3.0 * Double.pi * 64
        XCTAssertEqual(try volume(ball), want, accuracy: 1e-3 * want)
    }

    func testOpenSurfaceRefusedThenThickened() throws {
        let why = refusal { _ = try Solid.fromEquation("u", "v", "u * v / 4", u: (0, 4), v: (0, 3)) } ?? ""
        XCTAssertTrue(why.hasPrefix("solid_from_equation: the surface is open along u and v: give a thickness"), why)
        let (plate, _) = try Solid.fromEquation("u", "v", "u * v / 4", u: (0, 4), v: (0, 3), thickness: 0.5)
        // to first order in the thickness, the sheet's area (a midpoint sum of |r_u x r_v|) times the thickness
        var area: Double = 0
        for i in 0..<400 {
            for j in 0..<400 {
                let a: Double = (Double(i) + 0.5) / 400
                let b: Double = (Double(j) + 0.5) * 0.75 / 400
                area += (1 + a * a + b * b).squareRoot()
            }
        }
        area *= 12.0 / 160000.0
        XCTAssertEqual(try volume(plate), area * 0.5, accuracy: 0.02 * area * 0.5)
    }

    func testHeightFields() throws {
        let (_, fit) = try NurbsSurface.fromHeight("x^2 + x * y - y^3 / 4", x: (-1, 2), y: (0, 1))
        XCTAssertLessThan(fit.error, 1e-9)
        XCTAssertFalse(fit.closedU || fit.closedV)
        let (block, _) = try Solid.fromHeight("3 + x * y / 10 + sin(x) * sin(y)", x: (0, Double.pi), y: (0, Double.pi),
                                              tolerance: 1e-5)
        let half: Double = Double.pi * Double.pi / 2
        let want: Double = 3 * Double.pi * Double.pi + half * half / 10 + 4
        XCTAssertEqual(try volume(block), want, accuracy: 1e-3)
    }

    func testEquationRefusals() throws {
        let base = refusal { _ = try Solid.fromHeight("sin(x)", x: (0, 6)) } ?? ""
        XCTAssertTrue(base.hasPrefix("solid_from_height: the surface reaches the base z = 0"), base)
        let sqrt = refusal { _ = try NurbsSurface.fromEquation("u", "sqrt(0.5 - v)") } ?? ""
        XCTAssertTrue(sqrt.hasPrefix("nurbs_surface_from_equation: "), sqrt)
    }

    func testImplicitSphereBoxAndGyroid() throws {
        let (ball, r) = try TriangleMesh.fromImplicit("sqrt(x^2 + y^2 + z^2) - r", min: SIMD3(-12, -12, -12), max: SIMD3(12, 12, 12),
                                                      voxel: 1.0, paramsJSON: #"{"r": 10}"#)
        XCTAssertTrue(r.closed, "\(r)")
        XCTAssertLessThan(r.deviation, 0.1)
        XCTAssertGreaterThan(r.triangles, 1000)
        XCTAssertGreaterThan(r.samples, 1000)
        let want: Double = 4.0 / 3.0 * Double.pi * 1000
        XCTAssertEqual(r.volume, want, accuracy: 1e-2 * want)
        // Written out: binary STL, fifty bytes a triangle after the 84-byte head; a 3MF zip.
        XCTAssertEqual(try ball.file().count, 84 + 50 * Int(r.triangles))
        XCTAssertEqual(Array(try ball.file("3mf", name: "ball").prefix(2)), [0x50, 0x4B])
        let format = refusal { _ = try ball.file("step") } ?? ""
        XCTAssertTrue(format.hasPrefix("triangle_mesh_file: format \"step\""), format)

        let (cube, c) = try Solid.fromImplicit("-1", min: SIMD3(0, 0, 0), max: SIMD3(8, 6, 4), voxel: 0.7, mode: .planes)
        XCTAssertEqual(try cube.faceCount, 6)
        XCTAssertEqual(c.volume, 192, accuracy: 1e-6)

        let (_, g) = try Solid.fromImplicit("gyroid(x, y, z, 10)", min: SIMD3(-10, -10, -10), max: SIMD3(10, 10, 10), voxel: 0.8)
        XCTAssertEqual(g.volume / 8000, 0.5, accuracy: 5e-3)

        let why = refusal {
            _ = try TriangleMesh.fromImplicit("-1", min: SIMD3(0, 0, 0), max: SIMD3(100, 100, 100), voxel: 0.01, maxVoxels: 1000)
        } ?? ""
        XCTAssertTrue(why.hasPrefix("triangle_mesh_from_implicit: "), why)
    }

    func testLatticeInfill() throws {
        let box = try Solid.cuboid(20, 20, 20)
        let (_, r) = try box.latticeInfillMesh(wall: 1.5, cell: 8, thickness: 1, voxel: 0.8)
        XCTAssertTrue(r.closed, "\(r)")
        XCTAssertTrue(r.volume > 2000 && r.volume < 8000, "\(r)")
        let (solid, d) = try box.latticeInfill(wall: 1.5, cell: 8, thickness: 1, voxel: 0.8, lattice: .diamond)
        XCTAssertTrue(d.closed, "\(d)")
        XCTAssertEqual(try volume(solid), d.volume, accuracy: 1e-6 * d.volume)
        let why = refusal { _ = try box.latticeInfillMesh(wall: 0, cell: 8, thickness: 1, voxel: 0.8) } ?? ""
        XCTAssertTrue(why.hasPrefix("triangle_mesh_lattice_infill: wall 0 is not a positive length"), why)
        XCTAssertEqual(Lattice.allCases.map(\.rawValue), [0, 1, 2])
    }
}
