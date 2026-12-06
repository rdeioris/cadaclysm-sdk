package studio.blitter.cadaclysm.sample

import android.app.Activity
import studio.blitter.cadaclysm.Node
import studio.blitter.cadaclysm.Scene
import studio.blitter.cadaclysm.ViewSurface
import studio.blitter.cadaclysm.show

/** The formats flavour: a STEP file read and shown. */
class Demo(private val activity: Activity) : AutoCloseable {
    private var scene: Scene? = null

    fun run(surface: ViewSurface): String {
        val bytes = activity.assets.open("mechanism-solid.stp").use { it.readBytes() }
        val scene = Scene.open(bytes, "step").also { this.scene = it }
        var nodes = 0
        var triangles = 0
        fun walk(n: Node) {
            nodes++
            triangles += n.mesh?.triangleCount ?: 0
            n.children.forEach(::walk)
        }
        scene.roots.forEach(::walk)
        surface.show(scene)
        return "nodes=$nodes triangles=$triangles"
    }

    override fun close() {
        scene?.close()
    }
}
