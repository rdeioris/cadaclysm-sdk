// The View (cadaclysm_view) in an Android app: a SurfaceView it draws into with Vulkan.
package studio.blitter.cadaclysm

import android.annotation.SuppressLint
import android.content.Context
import android.os.Handler
import android.os.HandlerThread
import android.util.AttributeSet
import android.view.Choreographer
import android.view.MotionEvent
import android.view.SurfaceHolder
import android.view.SurfaceView
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * A SurfaceView the cadaclysm View draws into (`CADACLYSM_VIEW_WINDOW_ANDROID`).
 *
 * The View lives on a thread of its own, `cadaclysm-view`: it is made there when the surface
 * is (its first frame builds the GPU pipelines, seconds on some devices, which the UI thread
 * must not wait for), resized with it, drawn on the display's frame whenever it needs to be,
 * and fed this view's touches -- one finger turns, two pan and pinch. A view is used from one
 * thread only: every `Native.cadaclysm_view_*` call on [view] belongs on that thread, so make
 * them in [post] (or in [onViewCreated], which runs there).
 *
 * Show what was opened before or after the surface exists; it is shown once there is a view.
 */
open class ViewSurface @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
) : SurfaceView(context, attrs), SurfaceHolder.Callback, Choreographer.FrameCallback {

    /** The `CadaclysmView*`, 0 while there is none. Use it on the view's thread ([post]). */
    @Volatile
    var view: Long = 0
        private set

    /** Called on the view's thread once the view exists (each time the surface is made again). */
    var onViewCreated: ((ViewSurface) -> Unit)? = null

    /** Called (on the view's thread) when a call into the view fails, with the reason; logs by default. */
    var onError: (String) -> Unit = { android.util.Log.e("cadaclysm", it) }

    private val thread = HandlerThread("cadaclysm-view").also { it.start() }
    private val handler = Handler(thread.looper)
    private var window: Long = 0  // the view thread's
    private var event: Long = 0  // the view thread's
    private var posted = false  // the view thread's
    private val pending = mutableListOf<Long>()  // the view thread's

    init {
        holder.addCallback(this)
    }

    /** Runs [block] on the view's thread, where every call on [view] belongs. */
    fun post(block: (ViewSurface) -> Unit) {
        handler.post { block(this) }
    }

    private fun viewError(what: String) = onError("$what: ${Native.cadaclysm_view_last_error() ?: "failed"}")

    /**
     * Shows a scene (a `CadaclysmScene*`) framed, once there is a view. The scene must stay
     * open while it is shown. Call from any thread.
     */
    fun showScene(scene: Long) = post {
        if (view == 0L) {
            pending += scene
        } else {
            val item = Native.cadaclysm_view_show(view, scene)
            if (item == 0) viewError("show") else Native.cadaclysm_view_frame(view, item)
            requestDraw()
        }
    }

    /** Asks for a draw on the next frame. Call from the view's thread ([post]). */
    fun requestDraw() {
        if (view != 0L && !posted) {
            posted = true
            Choreographer.getInstance().postFrameCallback(this)
        }
    }

    /** The view's thread, on the display's frame: draws when the view owes a frame. */
    override fun doFrame(frameTimeNanos: Long) {
        posted = false
        if (view == 0L) return
        if (Native.cadaclysm_view_needs_draw(view) && !Native.cadaclysm_view_draw(view)) viewError("draw")
        // Animations, picks and level builds keep asking; a resting view stops here.
        if (Native.cadaclysm_view_needs_draw(view)) requestDraw()
    }

    override fun surfaceCreated(holder: SurfaceHolder) {}

    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
        val surface = holder.surface
        post {
            if (view != 0L) {
                if (!Native.cadaclysm_view_resize(view, width, height)) viewError("resize")
                requestDraw()
                return@post
            }
            create(surface, width, height)
        }
    }

    private fun create(surface: android.view.Surface, width: Int, height: Int) {
        window = Native.windowOf(surface)
        if (window == 0L) return onError("no ANativeWindow for the surface")
        val l = Layout.CadaclysmViewWindow
        val w = Native.alloc(l.SIZE.toLong())
        try {
            Native.putInt(w, l.size.toLong(), l.SIZE)
            Native.putInt(w, l.kind.toLong(), CADACLYSM_VIEW_WINDOW_ANDROID)
            Native.putPointer(w, l.window.toLong(), window)
            Native.putInt(w, l.width.toLong(), width)
            Native.putInt(w, l.height.toLong(), height)
            view = Native.cadaclysm_view_create(w, 0)
        } finally {
            Native.free(w)
        }
        if (view == 0L) {
            Native.releaseWindow(window)
            window = 0
            return viewError("create")
        }
        if (event == 0L) event = Native.alloc(Layout.CadaclysmViewEvent.SIZE.toLong())
        val shows = pending.toList()
        pending.clear()
        for (scene in shows) {
            val item = Native.cadaclysm_view_show(view, scene)
            if (item == 0) viewError("show") else Native.cadaclysm_view_frame(view, item)
        }
        onViewCreated?.invoke(this)
        requestDraw()
    }

    /** The surface goes: the view is destroyed on its thread before this returns, as Android asks. */
    override fun surfaceDestroyed(holder: SurfaceHolder) {
        val done = CountDownLatch(1)
        post {
            if (view != 0L) Native.cadaclysm_view_destroy(view)
            view = 0
            if (window != 0L) Native.releaseWindow(window)
            window = 0
            done.countDown()
        }
        done.await(5, TimeUnit.SECONDS)
    }

    override fun onDetachedFromWindow() {
        super.onDetachedFromWindow()
        post {
            if (event != 0L) Native.free(event)
            event = 0
            thread.quitSafely()
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(e: MotionEvent): Boolean {
        val kind = when (e.actionMasked) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_POINTER_DOWN -> CADACLYSM_VIEW_EVENT_DOWN
            MotionEvent.ACTION_UP, MotionEvent.ACTION_POINTER_UP -> CADACLYSM_VIEW_EVENT_UP
            MotionEvent.ACTION_CANCEL -> CADACLYSM_VIEW_EVENT_CANCEL
            MotionEvent.ACTION_MOVE -> CADACLYSM_VIEW_EVENT_MOVE
            else -> return super.onTouchEvent(e)
        }
        // Copied here: the MotionEvent is recycled once this returns.
        val one = kind == CADACLYSM_VIEW_EVENT_DOWN || kind == CADACLYSM_VIEW_EVENT_UP
        val indices = if (one) listOf(e.actionIndex) else (0 until e.pointerCount).toList()
        val touches = indices.map { Touch(e.getPointerId(it), e.getX(it), e.getY(it)) }
        val time = e.eventTime.toDouble()
        post {
            if (view != 0L && event != 0L) {
                for (t in touches) send(kind, t, time)
                requestDraw()
            }
        }
        return true
    }

    private class Touch(val id: Int, val x: Float, val y: Float)

    private fun send(kind: Int, t: Touch, time: Double) {
        val l = Layout.CadaclysmViewEvent
        val p = event
        Native.putInt(p, l.size.toLong(), l.SIZE)
        Native.putInt(p, l.kind.toLong(), kind)
        Native.putInt(p, l.pointer_id.toLong(), t.id)
        Native.putInt(p, l.pointer.toLong(), CADACLYSM_VIEW_POINTER_TOUCH)
        Native.putInt(p, l.button.toLong(), CADACLYSM_VIEW_BUTTON_LEFT)
        Native.putFloat(p, l.x.toLong(), t.x)
        Native.putFloat(p, l.y.toLong(), t.y)
        Native.putDouble(p, l.time_ms.toLong(), time)
        Native.cadaclysm_view_input(view, p)
    }

    companion object {
        const val CADACLYSM_VIEW_WINDOW_ANDROID = 7
        const val CADACLYSM_VIEW_EVENT_DOWN = 1
        const val CADACLYSM_VIEW_EVENT_MOVE = 2
        const val CADACLYSM_VIEW_EVENT_UP = 3
        const val CADACLYSM_VIEW_EVENT_CANCEL = 4
        const val CADACLYSM_VIEW_POINTER_TOUCH = 1
        const val CADACLYSM_VIEW_BUTTON_LEFT = 0
    }
}
