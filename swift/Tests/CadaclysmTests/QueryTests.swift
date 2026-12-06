// Queries: the shared cross-wrapper fixture (crates/cadaclysm-blacksmith-capi/tests/query_fixture.json,
// written against a bracket) run through the builder, its canonical JSON and the ids the library
// picks, the terminals' words, and the verbs that take a query where they take ids; then the
// builder alone (number text, every step through the text, operators, refusals).
import Blacksmith
import Foundation
import XCTest

/// The library's message for what `body` refused, or "(no error)" when it did not throw a BuildError.
private func refused(_ body: () throws -> Void) -> String {
    do {
        try body()
    } catch let error as BuildError {
        return error.message
    } catch {
        return "not a BuildError: \(error)"
    }
    return "(no error)"
}

private func json(_ q: Query) -> String {
    do {
        return try q.toJSON()
    } catch let error as BuildError {
        return error.message
    } catch {
        return "\(error)"
    }
}

private func volume(_ s: Solid) throws -> Double {
    let m: Mass = try s.mass()
    return m.volume
}

/// A 40 x 20 x 10 block, a radius-3 bore through it at (10, 0), its four vertical outside edges
/// rounded 2: the solid query_fixture.json is written against.
private func bracket() throws -> Solid {
    let block = try Solid.cuboid(40, 20, 10)
    let bore = try Solid.cylinder(3, 20).translate(10, 0, -10)
    let holed = try block.cut(bore, tolerance: 0.01)
    let rows = try holed.edgeRows
    let outside = try holed.edges().linear().parallel(.z).all().filter { i in
        let first = rows[i].segments[0].start
        return abs(first.x) > 19.9 && abs(first.y) > 9.9
    }
    XCTAssertEqual(outside.count, 4, "the block's four vertical outside edges")
    return try holed.fillet(outside, 2.0, tolerance: 0.01)
}

/// The fixture's cases by name: the chain each one's `chain` text spells.
private func chains() -> [String: Query] {
    let top = Query.faces().planar().facing(.z).max(.z)
    let bore = Query.faces().cylindrical().radius(3.0)
    return [
        "planar faces": Query.faces().planar(),
        "tops": Query.faces().planar().facing(.z),
        "bore wall": bore,
        "vertical faces": Query.faces().parallel(.z),
        "horizontal faces": Query.faces().perpendicular(.z),
        "bore rims": Query.edges().circular().radius(3.0),
        "convex edges": Query.edges().convex(),
        "edges of the top": Query.edges().of(top),
        "neighbours of the top that are curved": Query.faces().adjacent(top).not(Filter.planar()),
        "edges between bore and top": Query.edges().between(bore, top),
        "vertices of the top": Query.vertices().of(top),
        "highest faces": Query.faces().max(.z),
        "horizontal faces furthest along X (a tie)": Query.faces().perpendicular(.z).max(.x),
        "planar or cylindrical": Query.faces().planar() | Query.faces().cylindrical(),
    ]
}

final class QueryTests: XCTestCase {
    func testNumbersAreWrittenTheWayTheLibraryWritesThem() {
        let tenth = 0.1, fifth = 0.2
        let wants: [(Double, String)] = [
            // the kernel pin tests (query/ast.rs): the whole table
            (0.0, "0"), (-0.0, "0"), (0.5, "0.5"), (1e-6, "1e-6"), (3.0, "3"), (-2.0, "-2"),
            (1e16, "1e+16"), (1.25e20, "1.25e+20"), (pow(2.0, 60), "1.152921504606847e+18"),
            (pow(2.0, -24), "5.960464477539063e-8"), (pow(2.0, -25), "2.9802322387695312e-8"), (988106180615617.25, "988106180615617.2"), (5e-324, "5e-324"), (0.00001, "0.00001"),
            (9.5e15, "9500000000000000.0"), (tenth + fifth, "0.30000000000000004"),
            // and more
            (1.5e-7, "1.5e-7"), (-1e-7, "-1e-7"), (123.456, "123.456"), (0.001, "0.001"), (2.5e-5, "0.000025"),
            (1e15 + 0.5, "1000000000000000.5"), (9e15, "9000000000000000.0"), (9.5367431640625e-7, "9.5367431640625e-7"),
            (pow(2.0, -20), "9.5367431640625e-7"), (pow(2.0, -30), "9.313225746154785e-10"), (pow(2.0, -1074), "5e-324"),
        ]
        for (x, want) in wants {
            XCTAssertEqual(json(Query.faces().radius(x)), "{\"faces\":[{\"radius\":{\"eq\":\(want)}}]}", "number \(want)")
        }
    }

    func testAQueryWritesItsCanonicalJSONAndReadsItBack() throws {
        let top = Query.faces().planar().facing(.z).max(.z)
        let q = Query.edges().of(top).convex()
        let text = try q.toJSON()
        XCTAssertEqual(text, "{\"edges\":[{\"of\":{\"faces\":[{\"kind\":\"plane\"},{\"facing\":{\"dir\":[0,0,1]}},{\"max\":{\"dir\":[0,0,1]}}]}},{\"convexity\":\"convex\"}]}")
        XCTAssertEqual(try Query.fromJSON(text).toJSON(), text)
        // a value: a method returns a new query, the base is not changed
        let base = Query.faces()
        let longer = base.planar()
        XCTAssertEqual(json(base), "{\"faces\":[]}")
        XCTAssertEqual(json(longer), "{\"faces\":[{\"kind\":\"plane\"}]}")
    }

    func testEveryStepSurvivesTheText() throws {
        let faceRef: [Double] = [1, 0, 0, 5, 0, 0, 1, 2.5]
        let edgeRef: [Double] = [0, 1, 0, 0, 0, 0, 1, 3, 0, 0, 1, 1, 0, 0, 0.5]
        let rich = Query.faces()
            .kind("plane", "cone")
            .radius(1.0)
            .radius(Cmp.eq(2, tol: 0.1))
            .radius(Cmp.atMost(5))
            .area(Cmp.atLeast(1))
            .facing(.z, angle: 0.1)
            .parallel(.x)
            .perpendicular(.y)
            .ref(faceRef)
            .and(Filter.planar(), Filter.radius(1.0))
            .or(Filter.cylindrical(), Filter.conical())
            .not(Filter.radius(Cmp.between(1, 2)))
            .max(.z, tol: 0.01)
            .min(.x)
            .largest(tol: 1e-6)
            .smallest()
            .nearest(SIMD3(0, 0, 0), tol: 0.5)
        let text = try rich.toJSON()
        XCTAssertEqual(try Query.fromJSON(text).toJSON(), text, "a rich face query survives the text")
        let edges = Query.edges().linear().length(2.0).length(Cmp.between(1, 3)).concave(angle: 0.2).smooth().ref(edgeRef)
            .between(Query.faces(), Query.faces())
        let edgeText = try edges.toJSON()
        XCTAssertEqual(try Query.fromJSON(edgeText).toJSON(), edgeText, "a rich edge query survives the text")
        XCTAssertEqual(json(Query.vertices().ref([1, 2, 3])), "{\"vertices\":[{\"ref\":{\"at\":[1,2,3]}}]}")
        XCTAssertEqual(json(Query.faces().ref(faceRef)), "{\"faces\":[{\"ref\":{\"surface\":1,\"at\":[0,0,5],\"normal\":[0,0,1],\"extent\":2.5}}]}")
        let tenth = 0.1, fifth = 0.2
        XCTAssertEqual(json(Query.faces().radius(1e-6).radius(1e-5).radius(tenth + fifth)),
                       "{\"faces\":[{\"radius\":{\"eq\":1e-6}},{\"radius\":{\"eq\":0.00001}},{\"radius\":{\"eq\":0.30000000000000004}}]}")
        XCTAssertEqual(json(Query.faces().facing(-SIMD3<Double>.z)), "{\"faces\":[{\"facing\":{\"dir\":[0,0,-1]}}]}", "a negated direction")
        XCTAssertEqual(json(Query.faces().radius(Cmp.between(1, 2)).area(10.0).length(Cmp.atMost(3))),
                       "{\"faces\":[{\"radius\":{\"lo\":1,\"hi\":2}},{\"area\":{\"eq\":10}},{\"length\":{\"hi\":3}}]}", "comparisons")
        XCTAssertEqual(json(Query.faces().kind("plane").or(Filter.cylindrical().radius(3.0))),
                       "{\"faces\":[{\"kind\":\"plane\"},{\"or\":[[{\"kind\":\"cylinder\"},{\"radius\":{\"eq\":3}}]]}]}", "a free filter chain")
        XCTAssertEqual(json(Query.faces().not(Query.faces().planar().filter)), "{\"faces\":[{\"not\":[{\"kind\":\"plane\"}]}]}", "a query as a filter")
    }

    func testOperatorsLowerToAndAndOr() {
        let both = Query.faces().planar() & Query.faces().facing(.z)
        XCTAssertEqual(json(both), "{\"faces\":[{\"and\":[[{\"kind\":\"plane\"}],[{\"facing\":{\"dir\":[0,0,1]}}]]}]}")
        let either = Query.faces().planar() | Query.faces().cylindrical()
        XCTAssertEqual(json(either), "{\"faces\":[{\"or\":[[{\"kind\":\"plane\"}],[{\"kind\":\"cylinder\"}]]}]}")
    }

    func testAnOperatorRefusesTwoEntitiesWhenWrittenNotWhenBuilt() throws {
        let want = "query: `|` needs two queries of the same entity, not faces and edges"
        let q = Query.faces() | Query.edges()   // building it does not fail
        XCTAssertEqual(refused { _ = try q.toJSON() }, want)
        XCTAssertEqual(refused { _ = try (Query.faces() & Query.edges()).toJSON() }, want.replacingOccurrences(of: "|", with: "&"))
        // the refusal survives being nested
        XCTAssertEqual(refused { _ = try Query.vertices().of(q).toJSON() }, want, "nested")
        let s = try Solid.cuboid(1, 1, 1)
        XCTAssertEqual(refused { _ = try q.all(on: s) }, want)
        XCTAssertEqual(refused { _ = try q.one(on: s) }, want)
        XCTAssertEqual(refused { _ = try q.first(on: s) }, want)
        XCTAssertEqual(refused { _ = s.faces().planar() | s.edges() }, "(no error)", "building it on bound queries does not throw")
        XCTAssertEqual(refused { _ = try (s.faces() | s.edges()).all() }, want, "a bound mixed query refuses at its terminal")
    }

    func testABadQueryIsRefusedWhenWritten() {
        XCTAssertEqual(json(Query.faces().radius(Double.nan)), "query: radius eq must be a finite number")
        XCTAssertEqual(json(Query.faces().facing(SIMD3(1, .infinity, 0))), "query: facing dir must be a finite number")
        XCTAssertEqual(json(Query.faces().radius(Cmp.between(1, -.infinity))), "query: radius hi must be a finite number")
        XCTAssertTrue(json(Query.faces().ref([1, 2])).hasPrefix("query: ref: a reference for a face query is 8 numbers"))
        XCTAssertEqual(json(Query.faces().appending(.kind([]))), "query: kind: needs at least one kind")
        XCTAssertEqual(json(Query.faces().max(.z, tol: .nan)), "query: max tol must be a finite number")
    }

    func testFromJSONRefusesWhatIsNotAQuery() throws {
        func bad(_ text: String) -> String { refused { _ = try Query.fromJSON(text) } }
        XCTAssertTrue(bad("{\"faces\":[{\"radius\":{\"eq\":NaN}}]}").contains("not a JSON number"))
        XCTAssertTrue(bad("{").hasPrefix("query: not valid JSON"))
        XCTAssertEqual(bad("{\"faces\":[{\"nope\":1}]}"), "query: faces[0]: unknown step `nope`")
        XCTAssertEqual(bad("{\"faces\":[{\"facing\":{\"dir\":[1,2]}}]}"), "query: faces[0].facing: \"dir\" must be 3 numbers")
        XCTAssertEqual(bad("{\"faces\":[{\"radius\":{}}]}"), "query: faces[0].radius: needs \"eq\", or \"lo\" and/or \"hi\"")
        XCTAssertEqual(bad("{\"faces\":[{\"facing\":{\"dir\":[0,0,0]}}]}"), "query: faces[0].facing: \"dir\" must not be zero")
        XCTAssertEqual(bad("{\"faces\":[{\"facing\":{\"dir\":[0,0,1],\"angle\":2}}]}"), "query: faces[0].facing: \"angle\" must be below pi/2")
        XCTAssertEqual(bad("{\"edges\":[{\"convexity\":\"convex\",\"angle\":2}]}"), "query: edges[0].convexity: \"angle\" must be below pi/2")
        XCTAssertEqual(bad("{\"solids\":[]}"), "query: the query: the root is faces, edges or vertices, not `solids`")
        XCTAssertEqual(bad("{\"faces\":[{\"kind\":\"plane\",\"area\":{\"eq\":1}}]}"), "query: faces[0]: a step has one key")
        XCTAssertEqual(bad("{\"faces\":[{\"radius\":{\"lo\":3,\"hi\":1}}]}"), "query: faces[0].radius: \"lo\" must not exceed \"hi\"")
        XCTAssertEqual(bad("{\"faces\":[{\"radius\":{\"eq\":\"3 mm\"}}]}"), "query: faces[0].radius: \"eq\" must be a number")
        XCTAssertEqual(bad("{\"faces\":[] } x"), "query: not valid JSON (trailing text at byte 14)")
        XCTAssertEqual(bad("{\"faces\":[{\"convexity\":\"flat\"}]}"),
                       "query: faces[0].convexity: `flat` is not a convexity (convex, concave, smooth, mixed, open)")
        XCTAssertTrue(bad("{\"faces\":[{\"radius\":{\"eq\":01}}]}").hasPrefix("query: not valid JSON"), "a leading zero")
        XCTAssertTrue(bad("{\"faces\":[{\"radius\":{\"eq\":1e999}}]}").hasPrefix("query: not valid JSON"), "an overflowing number")
        XCTAssertEqual(json(try Query.fromJSON("{\"faces\":[{\"kind\":[\"plane\",\"cone\"]}]}")), "{\"faces\":[{\"kind\":[\"plane\",\"cone\"]}]}", "a kind list")
        XCTAssertEqual(json(try Query.fromJSON("{\"faces\":[{\"radius\":{\"eq\":1,\"eq\":2}}]}")), "{\"faces\":[{\"radius\":{\"eq\":2}}]}", "a repeated key keeps its last value")
        XCTAssertEqual(json(try Query.fromJSON("{\"faces\":[{\"kind\":\"pl\\u0061ne\"}]}")), "{\"faces\":[{\"kind\":\"plane\"}]}", "a unicode escape")
    }

    func testTheFixtureGivesItsJSONAndItsIds() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../../../cadaclysm-blacksmith-capi/tests/query_fixture.json").standardizedFileURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            if ProcessInfo.processInfo.environment["CADACLYSM_SAMPLES_OPTIONAL"] != nil { throw XCTSkip("the fixture is not here") }
            return XCTFail("\(url.path) is missing: run from a source checkout")
        }
        let fixture = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let cases = try XCTUnwrap(fixture["cases"] as? [[String: Any]])
        XCTAssertEqual(fixture["solid"] as? String, "bracket")
        let byName = chains()
        XCTAssertEqual(cases.count, 14)
        XCTAssertEqual(byName.count, 14)
        let s = try bracket()
        for c in cases {
            let name = try XCTUnwrap(c["name"] as? String)
            let want = try XCTUnwrap(c["ids"] as? [Int])
            let text = try XCTUnwrap(c["json"] as? String)
            guard let q = byName[name] else { XCTFail("no chain for the case '\(name)'"); continue }
            XCTAssertEqual(try q.toJSON(), text, "\(name): json")
            XCTAssertEqual(q.entity.word, c["entity"] as? String, "\(name): entity")
            XCTAssertEqual(try q.all(on: s), want, "\(name): ids")
            let back = try Query.fromJSON(text)
            XCTAssertEqual(try back.toJSON(), text, "\(name): fromJSON round trip")
            XCTAssertEqual(try back.all(on: s), want, "\(name): the parsed query picks the same ids")
        }
    }

    func testAnEmptyQueryIsEveryEntity() throws {
        let s = try bracket()
        XCTAssertEqual(try s.faces().all(), Array(0..<(try s.faceCount)))
        XCTAssertEqual(try s.edges().all(), Array(0..<(try s.edgeRows.count)))
        XCTAssertEqual(try s.vertices().all(), Array(0..<(try s.vertexCount)))
    }

    func testAQueryRunsOnTheSolidItIsBoundToOrGiven() throws {
        let s = try bracket(), other = try Solid.cuboid(2, 2, 2)
        XCTAssertEqual(try s.faces().planar().all(), [1, 2, 3, 4, 5, 6], "bound")
        XCTAssertEqual(try Query.faces().planar().all(on: s), [1, 2, 3, 4, 5, 6], "unbound, given the solid")
        XCTAssertEqual(try s.faces().planar().all(on: other), [0, 1, 2, 3, 4, 5], "a bound query given another solid runs on that one")
        XCTAssertEqual(try other.faces().planar().facing(.z).one(), try other.faces().max(.z).one(), "the top")
        let unbound = refused { _ = try Query.faces().all() }
        XCTAssertTrue(unbound.hasPrefix("query: ") && unbound.contains("holds no solid"), unbound)
        let library = refused { _ = try Query.fromJSON("{\"faces\":[{\"convexity\":\"convex\"}]}").all(on: s) }
        XCTAssertTrue(library.hasPrefix("query_faces: "), library)
    }

    func testOneAndFirstSayWhatTheyFound() throws {
        let s = try bracket()
        XCTAssertEqual(refused { _ = try s.faces().planar().one() }, "query: matched 6 faces: 1, 2, 3, 4, 5, 6")
        XCTAssertEqual(refused { _ = try s.faces().kind("sphere").one() }, "query: matched no faces")
        XCTAssertEqual(refused { _ = try s.edges().kind("hyperbola").first() }, "query: matched no edges")
        XCTAssertTrue(refused { _ = try s.vertices().kind("plane").one() }.hasPrefix("query_vertices: "))
        XCTAssertEqual(try s.faces().planar().first(), 1, "first is the lowest")
        XCTAssertEqual(try s.faces().planar().facing(.z).one(), 2, "the top")
        XCTAssertEqual(try s.faces().cylindrical().radius(3.0).one(), 0, "the bore")
        XCTAssertEqual(try s.faces().kind("sphere").all(), [], "all() does not fail on an empty result")
    }

    func testVerbsTakeQueriesWhereTheyTakeIds() throws {
        let red = SIMD3<Double>(1, 0, 0), blue = SIMD3<Double>(0, 0, 1)
        let plane = try Frame.xy(SIMD3(0, 0, -1))
        let s = try bracket()
        let top = s.faces().planar().facing(.z)
        let rim = s.edges().of(top)
        let byQuery = try s.fillet(rim, 0.5, tolerance: 0.01), byIds = try s.fillet(try rim.all(), 0.5, tolerance: 0.01)
        XCTAssertEqual(try byQuery.faceCount, try byIds.faceCount, "fillet: a query and its ids give the same faces")
        XCTAssertEqual(try volume(byQuery), try volume(byIds), accuracy: 1e-6, "fillet: the same volume")
        XCTAssertEqual(try s.chamfer(rim, 0.5, tolerance: 0.01).faceCount, try s.chamfer(try rim.all(), 0.5, tolerance: 0.01).faceCount, "chamfer")
        XCTAssertEqual(try s.filletChord(rim, 0.5, tolerance: 0.01).faceCount, try s.filletChord(try rim.all(), 0.5, tolerance: 0.01).faceCount, "fillet_chord")
        XCTAssertGreaterThan(try s.fillet(rim, 0.5, tolerance: 0.01, radiusEnd: 0.5).faceCount, 0, "fillet with a radius end")
        XCTAssertEqual(refused { _ = try s.filletLaw(s.faces(), [(0, 0.5)], tolerance: 0.01) }, "fillet_law: needs a query of edges, not faces")
        let hollow = try s.shell(2.0, open: top, tolerance: 0.01), byIdsShell = try s.shell(2.0, open: try top.all(), tolerance: 0.01)
        XCTAssertTrue(try volume(hollow) < volume(s) && hollow.faceCount > s.faceCount, "shell opens the top")
        XCTAssertEqual(try volume(hollow), try volume(byIdsShell), accuracy: 1e-6, "shell: a query and its ids")
        // the entity is checked, naming the verb
        XCTAssertEqual(refused { _ = try s.shell(2.0, open: s.edges(), tolerance: 0.01) }, "shell: needs a query of faces, not edges")
        XCTAssertEqual(refused { _ = try s.fillet(s.faces(), 1.0, tolerance: 0.01) }, "fillet: needs a query of edges, not faces")
        XCTAssertEqual(refused { _ = try s.hole(SIMD3(0, 0, 5), 1.0, extent: .toFace, face: s.edges()) }, "hole: needs a query of faces, not edges")
        // a single id: the query must pick one face
        XCTAssertEqual(try s.faceFrame(top), try s.faceFrame(try top.one()), "face_frame")
        XCTAssertEqual(refused { _ = try s.faceFrame(s.edges().linear()) }, "face_frame: needs a query of faces, not edges")
        XCTAssertTrue(refused { _ = try s.faceFrame(s.faces().planar()) }.hasPrefix("query: matched 6 faces"))
        XCTAssertEqual(try s.coloured(red, face: top).faceColour(2), red, "coloured by a query")
        XCTAssertEqual(try s.coloured(red, face: 2).faceColour(2), red, "coloured by an id")
        XCTAssertEqual(try s.coloured("#f00", face: top).faceColour(2), red, "coloured by a name and a query")
        let first = try rim.first()
        XCTAssertEqual(try s.edgesColoured(blue, edges: rim).edgeColour(first), blue, "edges_coloured by a query")
        XCTAssertEqual(try s.edgesColoured(blue, edges: try rim.all()).edgeColour(first), blue, "edges_coloured by ids")
        XCTAssertEqual(try s.edgesColoured("#00f", edges: rim).edgeColour(first), blue, "edges_coloured by a name and a query")
        XCTAssertEqual(try s.dropFaces(top).faceCount, try s.dropFaces(try top.all()).faceCount, "drop_faces")
        XCTAssertEqual(try s.offsetFace(top, distance: 1.0).faceCount, try s.offsetFace(2, distance: 1.0).faceCount, "offset_face")
        let cube = try Solid.cuboid(2, 2, 2)
        let lid = cube.faces().max(.z)
        XCTAssertEqual(try volume(try cube.pushPull(lid, 1.0, tolerance: 0.01)), 12.0, accuracy: 1e-6, "push_pull by a query")
        XCTAssertEqual(try volume(try cube.pushPull(try lid.one(), 1.0, tolerance: 0.01)), 12.0, accuracy: 1e-6, "push_pull by an id")
        XCTAssertEqual(try cube.pushPullFaces(lid, 1.0, tolerance: 0.01).faceCount, try cube.pushPull([try lid.one()], 1.0, tolerance: 0.01).faceCount, "push_pull_faces")
        let side = cube.faces().parallel(.z).max(.x)
        let da = try cube.draft(side, plane, 0.05), db = try cube.draft([try side.one()], plane, 0.05)
        XCTAssertEqual(try volume(da), try volume(db), accuracy: 1e-9, "draft by a query")
        XCTAssertNotEqual(try volume(da), try volume(cube))
        XCTAssertEqual(try volume(try cube.draftTwoSided(side, plane, above: 0.05, below: 0.05)),
                       try volume(try cube.draftTwoSided([try side.one()], plane, above: 0.05, below: 0.05)), accuracy: 1e-9, "draft_two_sided by a query")
        let drafted = try cube.bodyDraft(cube.edges().perpendicular(.z).of(cube.faces().min(.z)), pull: .z, above: 0.05, below: 0.05)
        XCTAssertGreaterThan(try drafted.faceCount, 0, "body_draft by a query")
        let cubeTop = cube.faces().max(.z), cubeRim = cube.edges().of(cubeTop)
        let a = try cube.filletAsymmetric(cubeRim, cubeTop, 0.2, 0.4, tolerance: 0.01)
        let b = try cube.filletAsymmetric(try cubeRim.all(), try cubeTop.one(), 0.2, 0.4, tolerance: 0.01)
        let c = try cube.filletAsymmetric(try cubeRim.all(), cubeTop, 0.2, 0.4, tolerance: 0.01)
        let d = try cube.filletAsymmetric(cubeRim, try cubeTop.one(), 0.2, 0.4, tolerance: 0.01)
        XCTAssertTrue(try a.faceCount == b.faceCount && b.faceCount == c.faceCount && c.faceCount == d.faceCount && a.faceCount > 6, "fillet_asymmetric takes queries")
        XCTAssertEqual(refused { _ = try cube.filletAsymmetric(cubeRim, cube.edges(), 0.2, 0.4, tolerance: 0.01) },
                       "fillet_asymmetric: needs a query of faces, not edges")
        // a hole that ends on a face named by a query
        let block = try Solid.cuboid(20, 20, 20)
        let at = SIMD3<Double>(0, 0, 10)
        let bottom = block.faces().min(.z)
        let ha = try block.hole(at, 4.0, extent: .toFace, face: bottom).solid
        let hb = try block.hole(at, 4.0, extent: .toFace, face: try bottom.one()).solid
        XCTAssertEqual(try ha.faceCount, try hb.faceCount, "hole by a query")
        XCTAssertEqual(try block.holeTool(at, 4.0, extent: .toFace, face: bottom).faceCount,
                       try block.holeTool(at, 4.0, extent: .toFace, face: try bottom.one()).faceCount, "hole_tool by a query")
        XCTAssertEqual(refused { _ = try block.holeTool(at, 4.0, extent: .toFace, face: block.edges()) }, "hole_tool: needs a query of faces, not edges")
        // PMI targets
        let noted = try s.withNote(top, rim, "top"), byIdsNote = try s.withNote(try top.all(), try rim.all(), "top")
        let mixed1 = try s.withNote(top, try rim.all(), "top"), mixed2 = try s.withNote(try top.all(), rim, "top")
        let want = try byIdsNote.pmi.first?.targets
        XCTAssertEqual(try noted.pmi.count, 1)
        XCTAssertEqual(try noted.pmi.first?.targets, want, "with_note: a query and its ids give the same targets")
        XCTAssertEqual(try mixed1.pmi.first?.targets, want, "with_note: a query for one list only")
        XCTAssertEqual(try mixed2.pmi.first?.targets, want, "with_note: a query for the other list only")
        XCTAssertEqual(try s.withDimension("radius", s.faces().cylindrical().radius(3.0), [Int](), value: 3.0).pmi.count, 1, "with_dimension takes a query")
        XCTAssertEqual(try s.withDimension("radius", [Int](), s.edges().circular().radius(3.0), value: 3.0).pmi.count, 1, "with_dimension takes an edge query")
        XCTAssertEqual(try s.withTolerance("flatness", top, [Int](), value: 0.05).pmi.count, 1, "with_tolerance takes a query")
        XCTAssertEqual(try s.withDatum(top, "A").pmi.count, 1, "with_datum takes a query")
    }

    func testACylinderTakesAThreadByAQuery() throws {
        let rod = try Solid.cylinder(4, 20)
        let wall = rod.faces().cylindrical()
        XCTAssertEqual(try rod.cosmeticThread(wall, "M8").faceCount, try rod.cosmeticThread(try wall.one(), "M8").faceCount, "cosmetic_thread: a query and its id")
        XCTAssertTrue(refused { _ = try rod.cosmeticThread(rod.faces().planar(), "M8") }.hasPrefix("query: matched 2 faces"))
        XCTAssertEqual(refused { _ = try rod.threadTool(rod.edges(), "M8") }, "thread_tool: needs a query of faces, not edges")
        XCTAssertEqual(refused { _ = try rod.thread(rod.edges(), "M8") }, "thread: needs a query of faces, not edges")
        XCTAssertGreaterThan(try rod.threadTool(wall, "M8").faceCount, 0, "thread_tool takes a query")
    }

    func testTheAccessorsAreRenamedAndTheQueryRootsReplaceThem() throws {
        let cube = try Solid.cuboid(2, 2, 2)
        XCTAssertEqual(try cube.faceCount, 6)
        XCTAssertEqual(try cube.edgeRows.count, 12)
        XCTAssertEqual(try cube.edges().convex().all(), Array(0..<12), "every edge of a cube is convex")
        XCTAssertEqual(try cube.edges().concave().all(), [], "no edge of a cube is concave")
        XCTAssertEqual(try cube.vertices().all().count, 8, "a cube has 8 vertices")
    }
}
