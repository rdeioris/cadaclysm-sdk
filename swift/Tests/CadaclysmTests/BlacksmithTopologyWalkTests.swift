// Typed attributes on every holder, the topology walks and collections, edge concavity at a
// parameter, face coincidence, mesh topology and the query steps that go with them: the kernel
// ABI's topology_walk_abi.rs.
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

private func top(_ s: Solid) throws -> Int { try s.faces().planar().max(.z).one() }

final class BlacksmithTopologyWalkTests: XCTestCase {
    func testTypedAttributesOnEveryHolder() throws {
        let b = try Solid.cuboid(1, 2, 3)
        let s1 = try b.withAttribute("mass", .number(2.5))
        XCTAssertEqual(try s1.attribute("mass"), "2.5", "the string reader reads the text form")
        XCTAssertEqual(try s1.attributeValue("mass"), .number(2.5))
        let s2 = try s1.withEdgeAttribute(11, "role", .text("datum"))
        let s3 = try s2.withVertexAttribute(7, "at", .point(SIMD3(1, 2, 3)))
        let s4 = try s3.withFaceAttribute(2, "normal", .vector(SIMD3(0, 0, 1)))
        XCTAssertEqual(try s4.edgeAttribute(11, "role"), .text("datum"))
        XCTAssertEqual(try s4.vertexAttribute(7, "at"), .point(SIMD3(1, 2, 3)))
        XCTAssertEqual(try s4.vertexAttribute(7, "at")?.textForm, "[1,2,3]")
        XCTAssertEqual(try s4.faceAttributeValue(2, "normal"), .vector(SIMD3(0, 0, 1)))
        XCTAssertEqual(try s4.faceAttribute(2, "normal"), "[0,0,1]")
        XCTAssertNil(try s4.edgeAttribute(0, "role"), "none is no error")
        XCTAssertEqual(try s4.edgeAttributes(11), ["role": .text("datum")])
        XCTAssertEqual(try s4.vertexAttributes(7), ["at": .point(SIMD3(1, 2, 3))])
        XCTAssertEqual(try s4.edgeAttributes(10), [:])
        XCTAssertEqual(try s4.attributeValue("mass"), .number(2.5), "the solid's own rides along")
        XCTAssertEqual(AttributeValue.number(2.5).textForm, "2.5")
        XCTAssertEqual(AttributeValue.number(3).textForm, "3")
        XCTAssertNotEqual(AttributeValue.point(SIMD3(0, 0, 1)), .vector(SIMD3(0, 0, 1)))
        // The queries read them.
        XCTAssertEqual(try s4.edges().hasAttribute("role").all(), [11])
        XCTAssertEqual(try s4.edges().hasAttribute("role", .text("datum")).all(), [11])
        XCTAssertEqual(try s4.edges().hasAttribute("role", matching: "dat*").all(), [11])
        XCTAssertEqual(try s4.edges().hasAttribute("role", .text("other")).all(), [])
        XCTAssertEqual(try s4.vertices().hasAttribute("at", .point(SIMD3(1, 2, 3))).all(), [7])
        // Removed.
        XCTAssertEqual(try s4.withoutEdgeAttribute(11, "role").edgeAttributes(11), [:])
        XCTAssertNil(try s4.withoutVertexAttribute(7, "at").vertexAttribute(7, "at"))
        // Text through the typed setter keeps the old call.
        XCTAssertEqual(try b.withAttribute("name", AttributeValue.text("plate")).attribute("name"), "plate")
        // Refusals by name.
        XCTAssertEqual(refusal { _ = try b.withEdgeAttribute(12, "role", .text("datum")) },
                       "with_entity_attribute: edge 12 is not one of the solid's 12")
        XCTAssertEqual(refusal { _ = try b.withAttribute("role", .number(.nan)) }, "with_entity_attribute: the number NaN is not finite")
        XCTAssertEqual(refusal { _ = try b.vertexAttributes(8) }, "entity_attribute_count: vertex 8 is not one of the solid's 8")
        XCTAssertEqual(refusal { _ = try b.edgeAttribute(-1, "role") }, "entity_attribute: index -1 is out of range")
    }

    func testWalksAndCollectionsRoundABox() throws {
        let b = try Solid.cuboid(2, 3, 4)
        let t = try top(b)
        XCTAssertEqual(try b.faceAdjacentFaces(t).count, 4)
        XCTAssertEqual(try b.faceEdges(t).count, 4)
        XCTAssertEqual(try b.vertexFaces(0).count, 3)
        let partners = try b.coedgePartners(t, 0, 0)
        XCTAssertEqual(partners.count, 1)
        XCTAssertNotEqual(partners[0].face, t)
        let p = partners[0]
        XCTAssertEqual(try b.coedgePartners(p.face, p.loop, p.coedge), [CoedgeAddress(face: t, loop: 0, coedge: 0)])
        XCTAssertEqual(try b.topologyCollect(.edge, under: .solid).count, 12, "the solid's edges")
        XCTAssertEqual(try b.topologyCollect(.vertex, under: .face, t).count, 4, "the top's vertices")
        let coedges = try b.topologyCollect(.coedge, under: .shell, 0)
        XCTAssertEqual(coedges.count, 24, "the shell's coedges")
        XCTAssertEqual(coedges[0].count, 3)
        XCTAssertEqual(try b.topologyCollect(.loop, under: .lump, 0), (0..<6).map { [$0, 0] }, "the lump's loops")
        XCTAssertEqual(refusal { _ = try b.topologyCollect(.face, under: .edge, 0) }, "topology_collect: topology: an edge holds no faces")
        XCTAssertEqual(refusal { _ = try b.topologyCollect(9, under: 0) }, "topology_collect: 9 is not a topology kind (0 solid .. 7 vertex)")
        XCTAssertEqual(refusal { _ = try b.faceEdges(6) }, "face_edges: topology: no face 6 -- the solid has 6")
        // Coincidence: the same box moved half along x shares its top's plane and overlaps it; moved
        // past it, shares the plane only.
        let half = try b.translate(1, 0, 0)
        let far = try b.translate(10, 0, 0)
        let up = try b.translate(0, 0, 1)
        XCTAssertTrue(try b.facesCoincident(t, half, try top(half)))
        XCTAssertTrue(try b.facesSameSurface(t, far, try top(far)))
        XCTAssertFalse(try b.facesCoincident(t, far, try top(far)))
        XCTAssertFalse(try b.facesSameSurface(t, up, try top(up)))
        XCTAssertEqual(refusal { _ = try b.facesCoincident(6, half, 0) }, "faces_coincident: the first face 6 is not one of the solid's 6")
        // Concavity at a parameter: every box edge is convex, a right angle.
        let curve = try XCTUnwrap(try b.edgeRows[0].curve)
        let at = try b.edgeConvexityAt(0, 0.5 * (curve.t0 + curve.t1))
        XCTAssertEqual(at.kind, "convex")
        XCTAssertEqual(at.angle, Double.pi / 2, accuracy: 1e-6)
        XCTAssertFalse(try b.edgeIsSmoothManifold(0))
        XCTAssertEqual(refusal { _ = try b.edgeIsSmoothManifold(12) }, "edge_is_smooth_manifold: edge 12 of 12")
        // The new query steps on the box.
        XCTAssertEqual(try b.faces().matching(b.faces().planar().max(.z)).all(), [t])
        XCTAssertEqual(try b.faces().not(Filter.matching(Query.faces().planar().max(.z))).all().count, 5)
    }

    func testMeshTopologyOfAnUnweldedSquareAndALoneTriangle() throws {
        let m = try TriangleMesh([SIMD3(0, 0, 0), SIMD3(1, 0, 0), SIMD3(1, 1, 0), SIMD3(1, 1, 0), SIMD3(0, 1, 0), SIMD3(0, 0, 0),
                                  SIMD3(5, 0, 0), SIMD3(6, 0, 0), SIMD3(5, 1, 0)], [(0, 1, 2), (3, 4, 5), (6, 7, 8)])
        XCTAssertEqual(try m.topologyVertices().count, 7)
        let of = try m.topologyVertexOf()
        XCTAssertEqual(of.count, 9)
        XCTAssertEqual(of[2], of[3])
        XCTAssertEqual(of[5], of[0])
        let edges = try m.topologyEdges()
        XCTAssertEqual(edges.count, 8)
        XCTAssertTrue(edges.allSatisfy { $0.a < $0.b })
        let diagonal = try XCTUnwrap(edges.firstIndex { $0.triangles == 2 })
        XCTAssertEqual(try m.edgeTriangles(diagonal), [0, 1])
        XCTAssertEqual(try m.nakedEdges().count, 7)
        XCTAssertEqual(try m.disjointCount(), 2)
        XCTAssertEqual(refusal { _ = try m.edgeTriangles(8) }, "triangle_mesh_edge_triangles: edge 8 of 8")
    }

    func testQueryStepsWithinLinesPlanesMatchingAttributes() throws {
        let o = SIMD3<Double>(0, 0, 0)
        let cases: [(Query, String)] = [
            (Query.faces().within(SIMD3(1, 2, 3), radius: 0.5), #"{"faces":[{"within":{"to":[1,2,3],"radius":0.5}}]}"#),
            (Query.vertices().containsPoint(SIMD3(1, 0, 0)), #"{"vertices":[{"within":{"to":[1,0,0],"radius":0}}]}"#),
            (Query.edges().intersectsLine(o, .z), #"{"edges":[{"intersects_line":{"origin":[0,0,0],"dir":[0,0,1]}}]}"#),
            (Query.edges().intersectsLine(o, .z, tol: 0.01), #"{"edges":[{"intersects_line":{"origin":[0,0,0],"dir":[0,0,1],"tol":0.01}}]}"#),
            (Query.faces().onAxis(SIMD3(1, 2, 0), .z), #"{"faces":[{"on_axis":{"origin":[1,2,0],"dir":[0,0,1]}}]}"#),
            (Query.faces().intersectsPlane(o, .z), #"{"faces":[{"intersects_plane":{"origin":[0,0,0],"normal":[0,0,1]}}]}"#),
            (Query.faces().onPlane(o, .z, tol: 0.001), #"{"faces":[{"on_plane":{"origin":[0,0,0],"normal":[0,0,1],"tol":0.001}}]}"#),
            (Query.edges().inFrontOf(SIMD3(0, 0, 1.5), -.z), #"{"edges":[{"in_front_of":{"origin":[0,0,1.5],"normal":[0,0,-1]}}]}"#),
            (Query.faces().matching(Query.faces().planar()), #"{"faces":[{"matching":{"faces":[{"kind":"plane"}]}}]}"#),
            (Query.edges().hasAttribute("role"), #"{"edges":[{"has_attribute":{"key":"role"}}]}"#),
            (Query.edges().hasAttribute("role", .text("datum")), #"{"edges":[{"has_attribute":{"key":"role","value":"datum"}}]}"#),
            (Query.faces().hasAttribute("mass", .number(2.5)), #"{"faces":[{"has_attribute":{"key":"mass","value":2.5}}]}"#),
            (Query.vertices().hasAttribute("at", .point(SIMD3(1, 2, 3))), #"{"vertices":[{"has_attribute":{"key":"at","value":[1,2,3]}}]}"#),
            (Query.edges().hasAttribute("role", matching: "dat*"), #"{"edges":[{"has_attribute":{"key":"role","pattern":"dat*"}}]}"#),
            (Query.faces().not(Filter.within(o, radius: 1).hasAttribute("k")),
             #"{"faces":[{"not":[{"within":{"to":[0,0,0],"radius":1}},{"has_attribute":{"key":"k"}}]}]}"#),
        ]
        for (q, want) in cases {
            let got = try q.toJSON()
            XCTAssertEqual(got, want)
            XCTAssertEqual(try Query.fromJSON(got).toJSON(), got, "round trip")
        }
        let built: [(Query, String)] = [
            (Query.faces().matching(Query.edges()), "query: matching: needs a query of faces, not edges"),
            (Query.faces().within(o, radius: -1), #"query: within: "radius" must not be negative"#),
            (Query.edges().intersectsLine(o, o), #"query: intersects_line: "dir" must not be zero"#),
            (Query.faces().onPlane(o, o), #"query: on_plane: "normal" must not be zero"#),
            (Query.faces().onPlane(o, .z, tol: -1), #"query: on_plane: "tol" must not be negative"#),
            (Query.edges().hasAttribute(""), #"query: has_attribute: "key" must not be empty"#),
            (Query.faces().within(SIMD3(.nan, 0, 0), radius: 1), "query: within to must be a finite number"),
        ]
        for (q, want) in built {
            XCTAssertEqual(refusal { _ = try q.toJSON() }, want)
        }
        let texts: [(String, String)] = [
            (#"{"edges":[{"has_attribute":{"key":"k","value":1,"pattern":"x"}}]}"#, #"query: edges[0].has_attribute: takes "value" or "pattern", not both"#),
            (#"{"edges":[{"has_attribute":{"key":""}}]}"#, #"query: edges[0].has_attribute: "key" must not be empty"#),
            (#"{"edges":[{"has_attribute":{"key":"k","value":[1,2]}}]}"#, #"query: edges[0].has_attribute: "value" must be text, a number or 3 numbers"#),
            (#"{"faces":[{"within":{"to":[0,0,0]}}]}"#, #"query: faces[0].within: "radius" is missing"#),
            (#"{"faces":[{"within":{"to":[0,0,0],"radius":-1}}]}"#, #"query: faces[0].within: "radius" must not be negative"#),
            (#"{"faces":[{"on_axis":{"origin":[0,0,0],"dir":[0,0,0]}}]}"#, #"query: faces[0].on_axis: "dir" must not be zero"#),
            (#"{"faces":[{"on_plane":{"origin":[0,0,0],"dir":[0,0,1]}}]}"#, "query: faces[0].on_plane: has an unknown key `dir`"),
            (#"{"faces":[{"matching":{"edges":[]}}]}"#, "query: faces[0].matching: needs a query of faces, not edges"),
        ]
        for (text, want) in texts {
            XCTAssertEqual(refusal { _ = try Query.fromJSON(text) }, want, text)
        }
    }
}
