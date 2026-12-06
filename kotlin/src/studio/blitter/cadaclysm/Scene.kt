// The reader (the full and formats flavours): a file opened as a scene of nodes and meshes.
package studio.blitter.cadaclysm

import java.nio.ByteOrder
import java.nio.FloatBuffer
import java.nio.IntBuffer

/**
 * An open file. Close it (`use { }`); everything read from it -- a [Mesh]'s buffers above all --
 * points into its memory and dies with it.
 *
 *     Scene.open(path).use { scene ->
 *         for (root in scene.roots) walk(root)
 *     }
 */
class Scene private constructor(handle: Long) : AutoCloseable {
    /** The `CadaclysmScene*`, for the raw calls of [Native]; 0 once closed. */
    var handle: Long = handle
        private set

    companion object {
        /** Opens the file at [path] (any format the flavour reads, by its extension). */
        @JvmStatic
        fun open(path: String): Scene {
            val h = Native.cadaclysm_open(path, 0)
            if (h == 0L) Cadaclysm.fail("open $path")
            return Scene(h)
        }

        /**
         * Opens a file's [bytes] -- an asset, a download -- naming its [format] the way its
         * extension would (`"step"`, `"stl"`, `"glb"` ...).
         */
        @JvmStatic
        fun open(bytes: ByteArray, format: String): Scene {
            val mem = Native.alloc(bytes.size.toLong())
            try {
                Native.putBytes(mem, bytes)
                val h = Native.cadaclysm_open_memory(mem, bytes.size.toLong(), format, 0)
                if (h == 0L) Cadaclysm.fail("open ($format, ${bytes.size} bytes)")
                return Scene(h)
            } finally {
                Native.free(mem)
            }
        }
    }

    private fun live(): Long {
        check(handle != 0L) { "the scene is closed" }
        return handle
    }

    /** Every node of the scene. */
    val nodeCount: Int get() = Native.cadaclysm_node_count(live())

    /** The top-level nodes. */
    val roots: List<Node>
        get() {
            val h = live()
            return List(Native.cadaclysm_root_count(h)) { Node(this, Native.cadaclysm_root(h, it)) }
        }

    override fun close() {
        if (handle != 0L) {
            Native.cadaclysm_close(handle)
            handle = 0
        }
    }
}

/** One node of a [Scene]: an assembly, a part, a body. */
class Node internal constructor(val scene: Scene, val index: Int) {
    private val h: Long get() = scene.handle.also { check(it != 0L) { "the scene is closed" } }

    val name: String get() = Native.cadaclysm_node_name(h, index) ?: ""
    val kind: String get() = Native.cadaclysm_node_kind(h, index) ?: ""
    val children: List<Node>
        get() = List(Native.cadaclysm_node_child_count(h, index)) { Node(scene, Native.cadaclysm_node_child(h, index, it)) }

    /** The node's placement relative to its parent: 16 doubles, column-major. */
    val transform: DoubleArray
        get() {
            val out = Native.alloc(16 * 8)
            try {
                Native.cadaclysm_node_transform(h, index, out)
                return Native.doubles(out, 16)
            } finally {
                Native.free(out)
            }
        }

    /** The node's own triangles, or null for a node without any (an assembly). */
    val mesh: Mesh?
        get() {
            val copy = Native.cadaclysm_node_mesh(h, index)
            if (copy == 0L) return null
            try {
                val l = Layout.CadaclysmMesh
                val vertices = Native.getInt(copy, l.vertex_count.toLong())
                val indices = Native.getInt(copy, l.index_count.toLong())
                if (vertices == 0 || indices == 0) return null
                return Mesh(
                    vertices, indices,
                    floats(Native.getPointer(copy, l.positions.toLong()), vertices * 3)!!,
                    floats(Native.getPointer(copy, l.normals.toLong()), vertices * 3),
                    ints(Native.getPointer(copy, l.indices.toLong()), indices)!!,
                )
            } finally {
                Native.free(copy)
            }
        }

    override fun toString() = "Node($index, $kind, $name)"

    private fun floats(ptr: Long, n: Int): FloatBuffer? =
        if (ptr == 0L) null else Native.buffer(ptr, n * 4L)!!.order(ByteOrder.nativeOrder()).asFloatBuffer()

    private fun ints(ptr: Long, n: Int): IntBuffer? =
        if (ptr == 0L) null else Native.buffer(ptr, n * 4L)!!.order(ByteOrder.nativeOrder()).asIntBuffer()
}

/**
 * A node's triangles, as views over the scene's own memory (no copy): read them, or upload
 * them, before the scene closes.
 */
class Mesh internal constructor(
    val vertexCount: Int,
    val indexCount: Int,
    /** Three floats a vertex. */
    val positions: FloatBuffer,
    /** Three floats a vertex, or null. */
    val normals: FloatBuffer?,
    /** Three a triangle, into the vertices. */
    val indices: IntBuffer,
) {
    val triangleCount: Int get() = indexCount / 3
}

/** Shows the scene in the view, framed, once there is a view. The scene must stay open while shown. */
fun ViewSurface.show(scene: Scene) = showScene(scene.handle)
