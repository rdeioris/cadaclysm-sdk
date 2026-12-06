package studio.blitter.cadaclysm.sample

import android.app.Activity
import studio.blitter.cadaclysm.Cadaclysm
import studio.blitter.cadaclysm.Native
import studio.blitter.cadaclysm.Node
import studio.blitter.cadaclysm.Scene
import studio.blitter.cadaclysm.ViewSurface
import studio.blitter.cadaclysm.show

/** The full flavour: a STEP file read and shown, and a part modelled with the kernel. */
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

        val cylinder = Native.cadaclysm_blacksmith_cylinder(10.0, 20.0)
        if (cylinder == 0L) throw IllegalStateException("cylinder: ${Cadaclysm.lastError()}")
        val faces = Native.cadaclysm_blacksmith_face_count(cylinder)
        Native.cadaclysm_blacksmith_solid_free(cylinder)
        return "nodes=$nodes triangles=$triangles cylinder_faces=$faces"
    }

    override fun close() {
        scene?.close()
    }
}
