// Shells, loops, coedges and flags read back; faces, edges, wires and solids built from curves; the
// query steps that use them: Python's test_topology_builder, its figures exactly.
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

private func line(_ a: SIMD3<Double>, _ b: SIMD3<Double>) throws -> NurbsCurve {
    try NurbsCurve([a, b], degree: 1)
}

final class BlacksmithTopologyBuilderTests: XCTestCase {
    func testTopologyBuilder() throws {
        // 1. A plate with a hole.
        let outline = try Profile.rect(10, 6).withHole(try Profile.circle(1))
        let plate = try Solid.extrude(outline, try Frame.xy(), 2)
        let shells = try plate.shells
        XCTAssertEqual(shells.count, 1)
        XCTAssertEqual(shells[0].kind, "outer")
        XCTAssertEqual(shells[0].faces.count, try plate.faceCount)
        let top = try plate.faces().planar().max(.z).one()
        let bottom = try plate.faces().planar().min(.z).one()
        XCTAssertEqual(try plate.faceShell(top), 0)
        let loops = try plate.faceLoops(top)
        XCTAssertEqual(loops.map { $0.kind }.sorted(), ["inner", "outer"])
        let outer = try XCTUnwrap(loops.first { $0.kind == "outer" })
        let inner = try XCTUnwrap(loops.first { $0.kind == "inner" })
        let byQuery = try plate.edges().innerLoops(Query.faces().planar().max(.z)).all()
        XCTAssertFalse(inner.edges.isEmpty)
        XCTAssertEqual(inner.edges.sorted(), byQuery.sorted())
        XCTAssertEqual(try plate.faceFlags(top).cap, "end")
        XCTAssertEqual(try plate.faceFlags(bottom).cap, "start")
        XCTAssertEqual(try plate.faces().cap("any").all().count, 2)
        let n = outer.coedges.count
        for (k, c) in outer.coedges.enumerated() {
            XCTAssertNotNil(c.edge, "outer coedge \(k)")
            XCTAssertEqual(c.trimType, "mated", "outer coedge \(k)")
            let next = outer.coedges[(k + 1) % n]
            XCTAssertNotNil(c.end)
            XCTAssertEqual(c.end, next.start, "coedge \(k) meets \(k + 1)")
        }
        let e = outer.edges[0]
        let vs = try plate.edgeVertices(e)
        XCTAssertEqual(vs.count, 2)
        for v in vs { XCTAssertTrue(try plate.vertexEdges(v).contains(e), "vertex \(v) lists edge \(e)") }
        let ef = try plate.edgeFlags(e)
        XCTAssertEqual(ef.faces, 2)
        XCTAssertFalse(ef.closed)
        XCTAssertFalse(ef.seam)

        // 2. A cylinder's side.
        let cyl = try Solid.cylinder(1, 2)
        let side = try cyl.faces().cylindrical().one()
        let ff = try cyl.faceFlags(side)
        XCTAssertTrue(ff.periodicU)
        XCTAssertEqual(try XCTUnwrap(ff.periodU), 2 * Double.pi, accuracy: 1e-12)
        XCTAssertFalse(ff.periodicV)
        XCTAssertNil(ff.periodV)
        XCTAssertTrue(try cyl.faceLoops(side).contains { $0.coedges.contains { $0.trimType == "seam" } })

        // 3. A cone's apex.
        let cone = try Solid.cone(1, 2)
        let curved = try cone.faces().conical().one()
        XCTAssertTrue(try cone.faceLoops(curved).contains {
            $0.coedges.contains { $0.degenerate && $0.trimType == "singular" && $0.edge == nil }
        })

        // 4. A plane face with a hole.
        let rim: [SIMD3<Double>] = [[-2, -1, 0], [2, -1, 0], [2, 1, 0], [-2, 1, 0]]
        let rect = try (0..<4).map { try line(rim[$0], rim[($0 + 1) % 4]) }
        let circle = try Circle(try Frame.xy(), 0.5).toNurbs()
        let frame = try Frame.xy().values
        let sheet = try Solid.faceFromSurface(0, frame + [.nan, .nan], [rect, [circle]])
        let want = 8 - Double.pi / 4
        XCTAssertEqual(try sheet.faceArea(0).area, want, accuracy: 1e-9 * want)

        // 5. A cube taken apart face by face and sewn.
        let box = try Solid.cuboid(2, 2, 2)
        var sheets: [Solid] = []
        for f in 0..<(try box.faceCount) {
            let curves = try box.faceLoops(f).map { l in try l.coedges.map { try $0.curve() } }
            sheets.append(try Solid.faceFromFace(box, f, curves))
        }
        let rebuilt = try Solid.solidFromFaces(sheets)
        XCTAssertEqual(try rebuilt.faceCount, 6)
        XCTAssertEqual(try rebuilt.edgeRows.count, 12)
        XCTAssertEqual(try rebuilt.vertexCount, 8)
        let rs = try rebuilt.shells
        XCTAssertEqual(rs.count, 1)
        XCTAssertEqual(rs[0].kind, "outer")
        let measured: Mass = try rebuilt.mass()
        XCTAssertEqual(measured.volume, 8, accuracy: 8e-9)
        XCTAssertEqual(try Solid.shellFromFaces(Array(sheets[0..<5])).faceCount, 5)

        // 6. Five faces do not close.
        XCTAssertEqual(refusal { _ = try Solid.solidFromFaces(Array(sheets[0..<5])) }?
            .hasPrefix("solid_from_faces: 4 edges are unpaired"), true)

        // 7. Wires.
        let wire = try Solid.wireFrom([
            try line([-1, 0, 0], [0, 0, 0]), try line([0, 0, 0], [1, 0, 0]), try line([0, 0, 0], [0, 1, 0]),
        ])
        XCTAssertEqual(try wire.edgeRows.count, 3)
        XCTAssertEqual(try wire.vertexCount, 4)
        XCTAssertEqual(try wire.shells.count, 0)
        XCTAssertEqual(try wire.edgeFlags(0).faces, 0)
        let joined = refusal { _ = try wire.join(box) }
        XCTAssertTrue(joined?.contains("a wire body (edges, no faces) cannot take part in a boolean") ?? false, "join: \(joined ?? "nothing")")
        let one = try Solid.edgeFrom(try line([0, 0, 0], [4, 0, 0]), 0.25, 0.75)
        XCTAssertEqual(try one.edgeRows.count, 1)
        XCTAssertEqual(try one.vertexCount, 2)
        XCTAssertNotNil(refusal { _ = try plate.faceLoops(-1) })
    }

    func testTopologyBuilderQueries() throws {
        let cases: [(Query, String)] = [
            (Query.edges().innerLoops(Query.faces().planar()), #"{"edges":[{"inner_loops":{"faces":[{"kind":"plane"}]}}]}"#),
            (Query.vertices().outerLoop(Query.faces().planar()), #"{"vertices":[{"outer_loop":{"faces":[{"kind":"plane"}]}}]}"#),
            (Query.faces().shell("void"), #"{"faces":[{"shell":"void"}]}"#),
            (Query.faces().cap("end"), #"{"faces":[{"cap":"end"}]}"#),
            (Query.vertices().shell(index: 0), #"{"vertices":[{"shell":0}]}"#),
        ]
        for (q, text) in cases {
            XCTAssertEqual(try q.toJSON(), text)
            XCTAssertEqual(try Query.fromJSON(text).toJSON(), text, "\(text) parses back equal")
        }
        XCTAssertThrowsError(try Query.fromJSON(#"{"faces":[{"cap":"middle"}]}"#))
        XCTAssertThrowsError(try Query.faces().shell("hollow").toJSON())
        XCTAssertEqual(try Query.faces().and(Filter.cap("start")).toJSON(), #"{"faces":[{"and":[[{"cap":"start"}]]}]}"#)
    }
}
