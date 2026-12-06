package studio.blitter.cadaclysm.sample

import android.app.Activity
import studio.blitter.cadaclysm.Cadaclysm
import studio.blitter.cadaclysm.Native
import studio.blitter.cadaclysm.ViewSurface

/** The kernel flavour: a part modelled with the kernel -- a cylinder less a box -- and shown. */
class Demo(@Suppress("unused") private val activity: Activity) : AutoCloseable {
    private var solid = 0L

    fun run(surface: ViewSurface): String {
        val cylinder = Native.cadaclysm_blacksmith_cylinder(10.0, 20.0)
        val box = Native.cadaclysm_blacksmith_cuboid(8.0, 8.0, 30.0)
        if (cylinder == 0L || box == 0L) throw IllegalStateException("primitives: ${Cadaclysm.lastError()}")
        solid = Native.cadaclysm_blacksmith_cut(cylinder, box, 0.0, 0, 0)
        Native.cadaclysm_blacksmith_solid_free(cylinder)
        Native.cadaclysm_blacksmith_solid_free(box)
        if (solid == 0L) throw IllegalStateException("cut: ${Cadaclysm.lastError()}")
        surface.onViewCreated = { s ->
            val item = Native.cadaclysm_view_show_solid(s.view, solid, 0.0, 0)
            if (item != 0) Native.cadaclysm_view_frame(s.view, item)
            s.requestDraw()
        }
        return "faces=${Native.cadaclysm_blacksmith_face_count(solid)}"
    }

    override fun close() {
        if (solid != 0L) Native.cadaclysm_blacksmith_solid_free(solid)
        solid = 0
    }
}
