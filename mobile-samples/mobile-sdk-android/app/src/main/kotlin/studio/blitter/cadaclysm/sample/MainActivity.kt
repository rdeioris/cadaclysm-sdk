package studio.blitter.cadaclysm.sample

import android.app.Activity
import android.os.Bundle
import android.util.Log
import studio.blitter.cadaclysm.Cadaclysm
import studio.blitter.cadaclysm.ViewSurface

const val TAG = "cadaclysm-sample"

/** The View filling the screen, showing what the flavour's [Demo] made; logs `drew` after its first frame. */
class MainActivity : Activity() {
    private lateinit var demo: Demo

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A license the app bundles, if this build carries one (assets/cadaclysm.lic).
        runCatching { assets.open("cadaclysm.lic").reader().readText() }.getOrNull()?.let { Cadaclysm.license(it) }
        val surface = object : ViewSurface(this@MainActivity) {
            private var drew = false
            override fun doFrame(frameTimeNanos: Long) {
                super.doFrame(frameTimeNanos)
                if (!drew && view != 0L) {
                    drew = true
                    Log.i(TAG, "drew")
                }
            }
        }
        surface.onError = { Log.e(TAG, "error $it") }
        setContentView(surface)
        demo = Demo(this)
        try {
            val line = demo.run(surface)
            Log.i(TAG, "ok flavour=${Cadaclysm.flavour} version=${Cadaclysm.version} $line")
        } catch (e: Exception) {
            Log.e(TAG, "error ${e.message}", e)
        }
    }

    override fun onDestroy() {
        demo.close()
        super.onDestroy()
    }
}
