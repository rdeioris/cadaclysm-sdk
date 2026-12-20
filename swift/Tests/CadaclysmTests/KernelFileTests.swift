// Solids from files: the kernel over the reader -- Solid.fromNode, open, openAll, toScene --
// as Python's test_cadaclysm_blacksmith.py tests them.
import Blacksmith
import CCadaclysmBlacksmith
import Cadaclysm
import Foundation
import XCTest

private let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../../../../../../crates/cadaclysm-acis/tests/fixtures/rhino").standardizedFileURL

private func plate() throws -> Solid {
    let outline = try Profile.rect(80, 40).withHole(try Profile.circle(4)).withHole(try Profile.slot([25, 0], 24, 5))
    return try Solid.extrude(outline, try Frame.xy(), 6)
}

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

private func assertSameBounds(_ a: Solid, _ b: Solid, file: StaticString = #filePath, line: UInt = #line) throws {
    let (alo, ahi) = try a.bounds, (blo, bhi) = try b.bounds
    for (p, q) in [(alo, blo), (ahi, bhi)] {
        let d = p - q
        XCTAssertLessThanOrEqual(Swift.max(abs(d.x), abs(d.y), abs(d.z)), 1e-6, "\(p) vs \(q)", file: file, line: line)
    }
}

final class KernelFileTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("kernel-files-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    /// The plate written as STEP, and where.
    private func writtenPlate() throws -> (Solid, String) {
        let solid = try plate()
        let path = directory.appendingPathComponent("plate.stp").path
        try solid.step(path)
        return (solid, path)
    }

    func testAReadBodyIsASolidSharedWithTheScene() throws {
        let (original, path) = try writtenPlate()
        let scene = try Cadaclysm.open(path)
        let node = try XCTUnwrap(scene.placements.map { $0.geometry }.first { $0.brep != nil })
        let part = try Solid.fromNode(scene, node)
        XCTAssertEqual(try part.faceCount, try original.faceCount)
        try assertSameBounds(part, original)
        XCTAssertEqual(try Solid.fromNode(scene, node, placed: false).faceCount, try original.faceCount)
        // The same body by index, and the scene can go first: the brep lives on.
        let again = try Solid.fromNode(scene, node.index)
        scene.close()
        XCTAssertEqual(try again.faceCount, try original.faceCount)
        try assertSameBounds(again, original)
        XCTAssertTrue(try again.isWatertight() && again.manifold.isClosed)
        // A solid like any other: cut it, and write it back out.
        let cut = try part.cut(try Solid.cylinder(2, 20).translate(-30, 0, -5))
        XCTAssertGreaterThan(try cut.faceCount, try part.faceCount)
        XCTAssertTrue(try cut.stepText().hasPrefix("ISO-10303-21;"))
    }

    func testFromNodeKeepsTheNodesNameAndColour() throws {
        let plate = try Solid.cuboid(40, 20, 6).named("bracket").coloured(SIMD3(0.75, 0.125, 0.25))
        let path = directory.appendingPathComponent("bracket.stp").path
        try plate.step(path)
        defer { try? FileManager.default.removeItem(atPath: path) }
        let scene = try Cadaclysm.open(path)
        defer { scene.close() }
        let node = try XCTUnwrap(scene.placements.map { $0.geometry }.first { $0.brep != nil })
        XCTAssertEqual(node.name, "bracket")
        let colour = try XCTUnwrap(node.colour, "the node has no colour")
        var part: Solid?
        for placed in [true, false] {
            let solid = try Solid.fromNode(scene, node, placed: placed)
            XCTAssertEqual(try solid.name, "bracket", "placed: \(placed)")
            let got = try XCTUnwrap(try solid.colour, "placed: \(placed): the solid has no colour")
            for i in 0..<3 {
                XCTAssertEqual(got[i], Double(colour[i]), accuracy: 1e-6, "placed: \(placed)")
            }
            part = solid
        }
        // An assembly of it names the product after the file's part, not "part".
        let rig = try Assembly("rig")
        XCTAssertEqual(try rig.place(try XCTUnwrap(part), try Frame.xy()), "bracket")
    }

    func testANodeWithNoBrepOrNoSuchIndexIsRefused() throws {
        // A flat OpenSCAD sheet is drawn as a mesh, and has no brep.
        let scene = try Cadaclysm.openMemory(Array("square(10);".utf8), format: "scad")
        defer { scene.close() }
        let empty = try XCTUnwrap(scene.nodes.first { $0.brep == nil })
        let message = refusal { _ = try Solid.fromNode(scene, empty) } ?? ""
        XCTAssertTrue(message.hasPrefix("from_node: node \(empty.index) ("), message)
        XCTAssertTrue(message.contains("has no brep"), message)
        XCTAssertEqual(refusal { _ = try Solid.fromNode(scene, 9999) },
                       "from_node: no node 9999 -- the scene has \(scene.nodes.count)")
    }

    func testTheBrepLayoutIsCheckedBeforeTheBrepIsRead() throws {
        let (_, path) = try writtenPlate()
        let scene = try Cadaclysm.open(path)
        defer { scene.close() }
        let node = try XCTUnwrap(scene.placements.map { $0.geometry }.first { $0.brep != nil })
        let brep = try XCTUnwrap(node.brep)
        defer { brep.release() }
        XCTAssertNil(cadaclysm_blacksmith_from_brep(brep.pointer, "cadaclysm-brep 0.0.0 elsewhere"))
        let reason = String(cString: cadaclysm_blacksmith_last_error())
        XCTAssertTrue(reason.hasPrefix("from_brep: ") && reason.contains("same release"), reason)
        // The real handoff checks the reader's id against its own, and they agree.
        XCTAssertEqual(Brep.layoutId(), Blacksmith.brepLayoutId())
        XCTAssertTrue(Blacksmith.brepLayoutId().hasPrefix("cadaclysm-brep "))
    }

    func testOpenReadsAPartFileAsItsSolid() throws {
        let (original, path) = try writtenPlate()
        let part = try Solid.open(path)
        XCTAssertEqual(try part.faceCount, try original.faceCount)
        try assertSameBounds(part, original)
        XCTAssertEqual(try Solid.openAll(path).map { try $0.faceCount }, [try original.faceCount])
        let missing = directory.appendingPathComponent("missing.stp").path
        XCTAssertTrue(refusal { _ = try Solid.open(missing) }?.hasPrefix("open: ") ?? false)
        // A flat OpenSCAD sheet draws no solid; a cube is one exact solid of volume 1000.
        let mesh = directory.appendingPathComponent("sheet.scad").path
        try "square(10);".write(toFile: mesh, atomically: true, encoding: .utf8)
        XCTAssertTrue(refusal { _ = try Solid.openAll(mesh) }?.hasPrefix("open: the .scad file draws no B-rep body") ?? false)
    }

    func testOpenReadsAnOpenScadFileAsAnExactSolid() throws {
        // A cube is a B-rep only where the reader library was built with the kernel
        // (`cadaclysm-capi`'s `openscad-brep`); in the Reader flavour OpenSCAD is a mesh.
        let probe = try Cadaclysm.openMemory(Array("cube(10);".utf8), format: "scad")
        defer { probe.close() }
        try XCTSkipIf(probe.nodes.first?.brep == nil, "this reader library reads OpenSCAD as a mesh")
        let path = directory.appendingPathComponent("cube.scad").path
        try "cube(10);".write(toFile: path, atomically: true, encoding: .utf8)
        XCTAssertEqual(try Solid.openAll(path).count, 1)
        let mass: Mass = try Solid.open(path).mass()
        XCTAssertEqual(mass.volume, 1000, accuracy: 1e-6)
    }

    func testAFileOfSeveralBodiesNeedsTheBodyNamed() throws {
        let one = try plate()
        let two = try Solid.cuboid(10, 10, 10).translate(200, 0, 0)
        let path = directory.appendingPathComponent("two.stp").path
        try Blacksmith.writeStep(path, [one, two])
        let solids = try Solid.openAll(path)
        XCTAssertEqual(solids.count, 2)
        let whole = try Solid.open(path)
        XCTAssertEqual(try whole.lumps().count, 2, "several bodies open as their compound")
        XCTAssertEqual(try whole.faceCount, try one.faceCount + 6)
        XCTAssertEqual(refusal { _ = try Solid.open(path, body: 99) }, "open: two.stp has no body 99: it holds 2")
        let second = try Solid.open(path, body: 1)
        try assertSameBounds(second, two)
        XCTAssertEqual(try second.faceCount, 6)
        // By index is the same node as by `Node`, body for body.
        let scene = try Cadaclysm.open(path)
        defer { scene.close() }
        let bodies = scene.nodes.filter { $0.brep != nil }
        XCTAssertGreaterThanOrEqual(bodies.count, 2)
        var faces: Set<Int> = []
        for node in bodies {
            let byIndex = try Solid.fromNode(scene, node.index)
            try assertSameBounds(byIndex, try Solid.fromNode(scene, node))
            faces.insert(try byIndex.faceCount)
        }
        XCTAssertEqual(faces, [try one.faceCount, 6])
    }

    func testEveryBodyIsWhereTheFileDrawsIt() throws {
        // One block placed four times -- as defined, rotated, scaled, mirrored -- which Rhino's
        // SAT export bakes into four bodies; the .3dm keeps the placements.
        let sat = fixtures.appendingPathComponent("block-instances.sat").path
        let rhino = fixtures.appendingPathComponent("block-instances.3dm").path
        guard FileManager.default.fileExists(atPath: sat), FileManager.default.fileExists(atPath: rhino) else {
            throw XCTSkip("block-instances fixtures are not to hand")
        }
        let solids = try Solid.openAll(sat)
        XCTAssertEqual(solids.count, 4)
        let centres = Set(try solids.map { s -> [Double] in
            let (lo, hi) = try s.bounds
            let sums: [Double] = [lo.x + hi.x, lo.y + hi.y, lo.z + hi.z]
            return sums.map { (v: Double) -> Double in (v / 2 * 1e6).rounded() / 1e6 }
        })
        XCTAssertEqual(centres.count, 4, "each body where it is drawn")
        XCTAssertEqual(try Solid.open(sat).lumps().count, 4, "several bodies open as their compound")
        try assertSameBounds(try Solid.open(sat, body: 1), solids[1])
        // The scale is baked into the body (`BRepTools_PurgeLocations`): each of the .3dm's four
        // bodies comes out where Rhino's SAT export baked it, with its volume.
        let rounded = { (s: Solid) throws -> Double in ((try s.mass() as Mass).volume * 1e3).rounded() / 1e3 }
        let placed = try Solid.openAll(rhino)
        XCTAssertEqual(placed.count, 4)
        XCTAssertEqual(try placed.map(rounded).sorted(), try solids.map(rounded).sorted())
        let satBounds = try solids.map { s -> [Double] in
            let (lo, hi) = try s.bounds
            return [lo.x, lo.y, lo.z, hi.x, hi.y, hi.z]
        }
        for s in placed {
            let (lo, hi) = try s.bounds
            let b = [lo.x, lo.y, lo.z, hi.x, hi.y, hi.z]
            XCTAssertTrue(satBounds.contains { sb in zip(sb, b).allSatisfy { abs($0 - $1) <= 1e-3 } }, "\(b)")
        }
        // Opened in another convention, a moved node's transform is not in the brep's axes.
        let step = fixtures.appendingPathComponent("block-instances.stp").path
        guard FileManager.default.fileExists(atPath: step) else { throw XCTSkip("block-instances.stp is not to hand") }
        let scene = try Cadaclysm.open(step, convention: .yUp)
        defer { scene.close() }
        let moved = try XCTUnwrap(scene.nodes.first { node in
            node.brep != nil && node.transform != (0..<4).map { i in (0..<4).map { j in i == j ? 1.0 : 0.0 } }
        })
        XCTAssertEqual(refusal { _ = try Solid.fromNode(scene, moved) }?.hasPrefix("from_node: placed=True needs"), true)
        XCTAssertGreaterThan(try Solid.fromNode(scene, moved, placed: false).faceCount, 0)
    }

    /// Crossings through the kernel's own open of a file: `samples/dented-box.stp` is a closed
    /// B-rep box whose top dips through its own floor, 296 pairs measured 2026-09-26 -- the same
    /// number `ReaderTests.testFemCensusWiring` reads through the reader over the same file,
    /// which must agree with it.
    func testFemMeshCrossingsThroughTheKernelsOpenOfAFile() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../../../../samples/dented-box.stp").standardizedFileURL
        guard FileManager.default.fileExists(atPath: root.path) else { throw XCTSkip("samples/dented-box.stp is not to hand") }
        let solid = try Solid.open(root.path)
        let mesh = try solid.femMesh()
        defer { mesh.free() }
        XCTAssertTrue(mesh.watertight)
        let crossings = try mesh.crossings
        XCTAssertEqual(crossings.count, 296)
        XCTAssertLessThan(crossings[0].0, crossings[0].1, "the first pair is not a < b")
    }

    func testASolidGoesToTheReaderAsAScene() throws {
        let original = try plate()
        let scene = try original.toScene()
        defer { scene.close() }
        let node = try XCTUnwrap(scene.nodes.first { $0.brep != nil })
        XCTAssertTrue(node.canMesh)
        let back = try Solid.fromNode(scene, node)
        XCTAssertEqual(try back.faceCount, try original.faceCount)
        try assertSameBounds(back, original)
        let named = try original.toScene(schema: try Blacksmith.defaultSchema())
        defer { named.close() }
        XCTAssertTrue(named.nodes.contains { $0.canMesh })
    }
}
