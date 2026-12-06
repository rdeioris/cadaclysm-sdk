// A kernel solid in a View of one's own (CadaclysmView), by handle.
import CadaclysmView

extension View {
    /// A kernel solid by handle, exact where its surfaces draw, triangles at `tolerance`
    /// otherwise; `rgb` (numbers or text, see Colour) nil keeps its paint. The item keeps the
    /// solid alive until it is removed or the view closed. `material` (view ABI 1.21) how it is
    /// lit; `opacity` 0...1 (1 opaque); `faces` the solid's face numbers to show alone, with no
    /// edges -- a trim's ghost (nil: every face). Without any of the three, the 1.4 call. The
    /// item's faces are numbered as the solid numbers them.
    @discardableResult
    public func showSolid(_ solid: Solid, tolerance: Double = 0.05, rgb: (any Colour)? = nil,
                          material: View.Material? = nil, opacity: Float? = nil, faces: [UInt32]? = nil) throws -> Item {
        try showHandle(solid: solid.h(), scene: nil, tolerance: tolerance, rgb: rgb, owner: solid,
                       material: material, opacity: opacity, faces: faces)
    }

    /// Plays `animation` on the view's timeline (view ABI 1.27), its targets bound as `bindings`
    /// say; the view plays a copy, so the animation may be closed at once. The track's id, for
    /// `removeTrack`. A closed animation is refused as the kernel refuses it.
    @discardableResult
    public func playAnimation(_ animation: Animation, _ bindings: [AnimationBinding]) throws -> UInt32 {
        try playAnimationHandle(try animation.h(), bindings)
    }

    /// A 2D shape over the window (view ABI 1.24): `shape` in pixels (one profile unit a pixel,
    /// y up), its origin hung `x`, `y` pixels inward from `anchor` -- stroked, in its own colour
    /// or white, and its closed loops filled (holes cut, even-odd) only where `style` gives a
    /// fill (see OverlayStyle). Drawn after
    /// everything else, never moved by the camera, kept in place as the window resizes; a
    /// click on it picks it (`ViewPick.overlay`) and nothing beneath.
    @discardableResult
    public func showOverlay(_ shape: Profile, anchor: Anchor, x: Float, y: Float,
                            style: OverlayStyle = OverlayStyle()) throws -> Overlay {
        try showOverlay([shape], anchor: anchor, x: x, y: y, style: style)
    }
    /// Several profiles as one overlay -- a crosshair's two strokes, a frame's two loops: their
    /// fills together by the even-odd rule. The stroke falls back on the first coloured profile's
    /// colour.
    @discardableResult
    public func showOverlay(_ shapes: [Profile], anchor: Anchor, x: Float, y: Float,
                            style: OverlayStyle = OverlayStyle()) throws -> Overlay {
        if shapes.isEmpty { throw ViewError("show_overlay: at least one profile") }
        var beziers: [Float] = []
        var own: [Float]?
        for p in shapes {
            beziers += try p.beziers().map { Float($0) }
            if own == nil, let c = try p.colour { own = [Float(c.x), Float(c.y), Float(c.z), 1] }
        }
        return try showOverlayCurves(beziers, own: own, anchor: anchor, x: x, y: y, style: style)
    }

    /// Profiles drawn exact as their curves in their plane at z = 0: one item in `rgb` (nil: the curve colour).
    public func showProfiles(_ profiles: [Profile], rgb: (any Colour)? = nil) throws -> Item {
        if profiles.isEmpty { throw ViewError("show_profiles: no profiles") }
        var beziers: [Double] = [], segments: [UInt32] = [], counts: [UInt32] = []
        for p in profiles {
            let b = try p.beziers()
            beziers += b
            segments += try p.bezierSegments()
            counts.append(UInt32(b.count / 16))
        }
        return try showProfiles(beziers: beziers, segments: segments, profileBezierCounts: counts, rgb: rgb)
    }

    /// NURBS curves drawn exact as one item in `rgb` (nil: the curve colour); curve i is node i.
    public func showNurbs(_ curves: [NurbsCurve], rgb: (any Colour)? = nil) throws -> Item {
        if curves.isEmpty { throw ViewError("show_nurbs: no curves") }
        var degrees: [UInt32] = [], counts: [UInt32] = [], controls: [Double] = [], knots: [Double] = []
        for c in curves {
            let pts = try c.controlPoints, w = try c.weights
            degrees.append(UInt32(c.degree))
            counts.append(UInt32(pts.count))
            for (i, p) in pts.enumerated() { controls += [p.x, p.y, p.z, w[i]] }
            knots += try c.knots
        }
        return try showNurbs(degrees: degrees, counts: counts, controls: controls, knots: knots, rgb: rgb)
    }

    public func showNurbs(_ curve: NurbsCurve, rgb: (any Colour)? = nil) throws -> Item {
        try showNurbs([curve], rgb: rgb)
    }

    public func showProfiles(_ profile: Profile, rgb: (any Colour)? = nil) throws -> Item {
        try showProfiles([profile], rgb: rgb)
    }
}
