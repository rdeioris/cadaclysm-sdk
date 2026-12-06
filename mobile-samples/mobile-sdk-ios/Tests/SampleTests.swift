// The package proven inside an app: the reader opens the bundled file, and the View, made in a
// UIView of a window on the simulator, draws a frame of it with Metal.
import Cadaclysm
import CadaclysmView
import UIKit
import XCTest
@testable import CadaclysmSample

final class SampleTests: XCTestCase {
    func testTheReaderOpensTheBundledFile() throws {
        let scene = try Sample.open()
        defer { scene.close() }
        let nodes = scene.walk()
        XCTAssertFalse(nodes.isEmpty)
        XCTAssertGreaterThan(nodes.reduce(0) { $0 + $1.mesh.triangleCount }, 0)
        XCTAssertFalse(Cadaclysm.version().isEmpty)
        print("cadaclysm-sample: ok flavour=\(Cadaclysm.flavour()) \(Sample.census(scene))")
    }

    @MainActor
    func testTheViewDrawsTheSceneInAUIView() throws {
        let scene = try Sample.open()
        defer { scene.close() }
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let host = ViewUIView(frame: window.bounds)
        var errors: [String] = []
        host.onError = { errors.append($0) }
        let made = expectation(description: "the view is made")
        host.onView = { view in
            do { try view.showScene(scene).frame() } catch { errors.append("\(error)") }
            made.fulfill()
        }
        window.addSubview(host)
        window.makeKeyAndVisible()
        host.layoutIfNeeded()
        wait(for: [made], timeout: 10)
        let view = try XCTUnwrap(host.view, "no view: \(errors) window=\(host.window != nil) bounds=\(host.bounds)")
        try view.draw()
        let picture = try view.image()
        XCTAssertGreaterThan(picture.width, 0)
        XCTAssertTrue(errors.isEmpty, "\(errors)")
        print("cadaclysm-sample: drew \(picture.width)x\(picture.height)")
        window.isHidden = true
    }
}
