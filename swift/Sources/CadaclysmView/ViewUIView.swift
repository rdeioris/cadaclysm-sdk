// The View in an iOS app: a UIView whose Metal layer the view draws into (1.39's
// CADACLYSM_VIEW_WINDOW_UIKIT), its touches fed to the view's gestures -- one finger turns,
// two pan and pinch -- and a display link drawing whenever the view owes a frame.
#if canImport(UIKit)
import CCadaclysmView
import QuartzCore
import UIKit

/// A UIView the cadaclysm View draws into with Metal. Everything runs on the main thread.
/// The view is made once this view has a window and a size; `onView` hears of it, and
/// `view` is it from then on.
///
///     let host = ViewUIView(frame: bounds)
///     host.onView = { view in try? view.showScene(scene).frame() }
open class ViewUIView: UIView {
    override open class var layerClass: AnyClass { CAMetalLayer.self }

    /// The View, once this view is in a window with a size.
    public private(set) var view: View?
    /// Called on the main thread when the view is made.
    public var onView: ((View) -> Void)?
    /// Called when a call into the view fails, with the reason.
    public var onError: (String) -> Void = { print("cadaclysm: \($0)") }

    private var link: CADisplayLink?
    private var touchIDs: [ObjectIdentifier: UInt32] = [:]
    private var nextTouch: UInt32 = 1

    override public init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        isMultipleTouchEnabled = true
    }

    private var pixels: (UInt32, UInt32) {
        let scale = window?.screen.scale ?? UIScreen.main.scale
        contentScaleFactor = scale
        return (UInt32(max(1, bounds.width * scale)), UInt32(max(1, bounds.height * scale)))
    }

    override open func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            link?.invalidate()
            link = nil
            return
        }
        if link == nil {
            let l = CADisplayLink(target: self, selector: #selector(tick))
            l.add(to: .main, forMode: .common)
            link = l
        }
        makeView()
    }

    override open func layoutSubviews() {
        super.layoutSubviews()
        guard let view else { return makeView() }
        let (w, h) = pixels
        do { try view.resize(width: w, height: h) } catch { onError("\(error)") }
    }

    private func makeView() {
        guard view == nil, window != nil, bounds.width > 0, bounds.height > 0 else { return }
        let (w, h) = pixels
        do {
            let made = try View.inWindow(View.Window(kind: UInt32(CADACLYSM_VIEW_WINDOW_UIKIT),
                                                     handle: Unmanaged.passUnretained(self).toOpaque(),
                                                     width: w, height: h))
            view = made
            onView?(made)
        } catch {
            onError("\(error)")
        }
    }

    @objc private func tick() {
        guard let view else { return }
        do {
            if try view.needsDraw() { try view.draw() }
        } catch {
            onError("\(error)")
        }
    }

    private func send(_ touches: Set<UITouch>, _ kind: Int32) {
        guard let view else { return }
        let scale = contentScaleFactor
        for t in touches {
            let key = ObjectIdentifier(t)
            let id: UInt32
            if let known = touchIDs[key] {
                id = known
            } else {
                id = nextTouch
                nextTouch &+= 1
                touchIDs[key] = id
            }
            let p = t.location(in: self)
            _ = try? view.input(kind: UInt32(kind), x: Float(p.x * scale), y: Float(p.y * scale),
                                button: UInt32(CADACLYSM_VIEW_BUTTON_LEFT), pointerID: id,
                                pointer: UInt32(CADACLYSM_VIEW_POINTER_TOUCH), timeMS: t.timestamp * 1000)
            if kind == CADACLYSM_VIEW_EVENT_UP || kind == CADACLYSM_VIEW_EVENT_CANCEL { touchIDs[key] = nil }
        }
    }

    override open func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { send(touches, CADACLYSM_VIEW_EVENT_DOWN) }
    override open func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { send(touches, CADACLYSM_VIEW_EVENT_MOVE) }
    override open func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { send(touches, CADACLYSM_VIEW_EVENT_UP) }
    override open func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        send(touches, CADACLYSM_VIEW_EVENT_CANCEL)
    }
}
#endif
