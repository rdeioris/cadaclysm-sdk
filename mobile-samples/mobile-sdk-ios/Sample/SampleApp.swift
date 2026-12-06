// The release package's sample: the View filling the screen, showing a STEP file read with the
// reader. Logs one line -- `ok flavour=... nodes=... triangles=...` -- for whoever watches.
import Cadaclysm
import CadaclysmView
import SwiftUI

/// What the app shows: a bundled STEP file, read once.
enum Sample {
    static func open() throws -> Cadaclysm.Scene {
        guard let path = Bundle.main.path(forResource: "mechanism-solid", ofType: "stp") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Cadaclysm.open(path)
    }

    /// `nodes=N triangles=T` over every node of the scene.
    static func census(_ scene: Cadaclysm.Scene) -> String {
        let nodes = scene.walk()
        let triangles = nodes.reduce(0) { $0 + $1.mesh.triangleCount }
        return "nodes=\(nodes.count) triangles=\(triangles)"
    }
}

struct ViewerView: UIViewRepresentable {
    let scene: Cadaclysm.Scene

    func makeUIView(context: Context) -> ViewUIView {
        let host = ViewUIView(frame: .zero)
        host.onView = { view in
            do { try view.showScene(scene).frame() } catch { print("cadaclysm-sample: error \(error)") }
        }
        return host
    }

    func updateUIView(_ uiView: ViewUIView, context: Context) {}
}

@main
struct SampleApp: App {
    let scene: Cadaclysm.Scene? = {
        do {
            let scene = try Sample.open()
            print("cadaclysm-sample: ok flavour=\(Cadaclysm.flavour()) version=\(Cadaclysm.version()) \(Sample.census(scene))")
            return scene
        } catch {
            print("cadaclysm-sample: error \(error)")
            return nil
        }
    }()

    var body: some SwiftUI.Scene {
        WindowGroup {
            if let scene { ViewerView(scene: scene).ignoresSafeArea() } else { Text("could not open the sample") }
        }
    }
}
