// Drawing through cadaclysm_view.h: by default the GPU window on Windows (where its library is
// found, else the terminal) and the terminal elsewhere (else the GPU window); the GPU window with
// View.useWgpu(), a host's window with View.inWindow, or offscreen with View.offscreen.
//
//     View.useWgpu();
//     try (Blacksmith.Solid part = Blacksmith.Solid.cuboid(20, 20, 20)) {
//         part.show();                                    // blocks until the window is closed
//     }
//     try (View v = View.offscreen(800, 600)) {           // no display needed
//         v.showSolid(part); v.standard("iso"); v.frame(); v.save(Path.of("part.png"));
//     }
//
// Compile it with Cad.java and Blacksmith.java: each refers to the others. Solids and scenes
// are shown by handle, read in place; an Item holds the object it shows. show() blocks on a
// window library and prints a still on the terminal; view() returns the camera it was left at.
// View is AutoCloseable; a cleaner also destroys a view nobody holds (a view with a window of
// its own only on the thread that made it -- elsewhere the library keeps it, with the reason).
// A view belongs to the thread that made it: every call from another thread is refused, and a
// scene a live view of another thread still shows cannot be closed (it stays open, with the reason).
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.lang.foreign.Arena;
import java.lang.foreign.FunctionDescriptor;
import java.lang.foreign.Linker;
import java.lang.foreign.MemoryLayout;
import java.lang.foreign.MemorySegment;
import java.lang.foreign.StructLayout;
import java.lang.foreign.SymbolLookup;
import java.lang.foreign.ValueLayout;
import java.lang.invoke.MethodHandle;
import java.lang.ref.Cleaner;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.OptionalLong;
import java.util.WeakHashMap;
import java.util.function.Predicate;
import java.util.zip.CRC32;
import java.util.zip.Deflater;

public final class View implements AutoCloseable {

    /** What a view library refused, in its own words. */
    public static final class ViewException extends RuntimeException {
        private static final long serialVersionUID = 1L;
        /** Where the search looked, when it found no library (the default's fallback); else null. */
        transient String searched;

        public ViewException(String message) {
            super(message);
        }
    }

    static final int ABI_MAJOR = 1;
    /**
     * 1.6: text -- {@code cadaclysm_view_show_text}, {@code _set_text}, {@code _load_font} and the text layer.
     * 1.7: the machining and timeline calls ({@code showMachining}, {@link Machining}, the transport).
     * 1.8: the pick's {@code clicks} and {@code point}, {@code cadaclysm_view_set_double_click_frames},
     * {@code _focus}, {@code _navigation}.
     * 1.9: {@code cadaclysm_view_set_lighting} and {@code _lighting} (headlight or studio).
     * 1.10: the viewport cameras (bound; Java's own API for them comes later).
     * 1.11: {@code cadaclysm_view_show_points}.
     * 1.13: {@code cadaclysm_view_set_occluded}.
     * 1.18: {@code cadaclysm_view_set_finish}.
     * 1.20: {@code cadaclysm_view_set_occluded_style} and {@code _occluded_style}.
     * 1.21: {@code cadaclysm_view_show_solid_faces} (a solid in a material and an opacity, all or some faces).
     * 1.22: snapping -- {@code cadaclysm_view_set_snap}, {@code _request_snap_in}, {@code _snap_result},
     * {@code _clear_snap}, {@code _set_work_plane}, {@code _clear_work_plane}.
     * 1.23: {@code cadaclysm_view_set_line_colour}, {@code _line_colour} and {@code _set_item_line_colour}.
     * 1.24: overlays -- {@code cadaclysm_view_show_overlay}, {@code _show_overlay_image}, {@code _move_overlay},
     * screen text and the pick's overlay flag.
     * 1.25: {@code cadaclysm_view_stats} (frames drawn, the last frame's CPU and GPU time, triangles, draw calls).
     * 1.26: {@code cadaclysm_view_next_event} and {@code cadaclysm_view_close} -- the own window's input events
     * ({@link #nextEvent()}, {@link #run(Predicate)}) and {@link #closeWindow()}.
     * 1.27: animations on the timeline -- {@code cadaclysm_view_play_animation}, {@code _timeline_remove},
     * {@code _set_item_visible}, {@code _set_node_ghosts} ({@link #playAnimation}, {@link #removeTrack},
     * {@link Item#setVisible}, {@link Item#setNodeGhosts}) -- and the {@link TimelineEvent}.
     * 1.28: the drafting styles and the pick's viewport label.
     * 1.29: live geometry ({@link Item#setLines}, {@link Item#setCurves}, {@link Item#setPoints},
     * {@link Item#setMeshPositions}) and {@link #showGlyphs}.
     * 1.30: picking and snapping -- {@link #setPickAperture}, {@link #pickRect}, {@link Item#setSnapPoints},
     * {@link #setSnapBase}, the pick's segment, the snap's label, lock and guides, and the input event's tail.
     * 1.31: clip planes -- {@link #setClipPlane(int, ClipPlane)}, {@link #clearClipPlane} and {@link #clipPlane}.
     * 1.32: clip sets -- the plane's outline, {@link #setClipMode}, {@link #clipMode} and viewports' own sets
     * ({@link #setViewportClipPlane}, {@link #clearViewportClipPlane}, {@link #viewportClipPlane},
     * {@link #setViewportClipMode}, {@link #viewportClipMode}).
     * 1.33: {@link #setTextures} and {@link #textures}.
     * 1.34: {@code cadaclysm_view_image_of} (C only for now).
     * 1.35: a read scene's PMI -- {@link Item#showPmi}, {@link Item#hidePmi}, {@link #pmiAt} and
     * {@link Item#setPmiHighlight}.
     * 1.36: {@link #showNurbs} and a pickable {@link #showProfiles} ({@link Pick#t()} the curve parameter at a hit).
     * 1.37: {@link #itemCount}, {@link #items} and {@link #setGrid}.
     * 1.38: no call (a camera animation). 1.39: the Android and UIKit window kinds.
     * 1.40: instanced items, looks and decals -- {@link #showInstances}, {@link Item#setInstances},
     * {@link Item#instanceCount}, {@link Item#setLook} (and showMesh's material and opacity) and {@link #showDecal}.
     * 1.41: compiled materials and averaged stills -- {@link Item#setMaterial}, {@link Item#setMaterialValue},
     * {@link Item#setMaterialTexture}, {@link #setSamples} and {@link #samples}.
     * 1.42: line widths -- {@link Item#setLineWidth}.
     * 1.43: an XR host's frame -- {@code cadaclysm_view_create_on_native} and the rest (C only for now).
     * 1.44: a world point's pixel -- {@link #project} -- a colour a vertex in showMesh's {@code colours}, and
     * {@link #clear}: every item taken away in one call.
     * 1.45: finite-element meshes -- {@link #showFeMesh} (a mesh's outer faces coloured by a value a node or an element
     * through a ramp, a {@link FeMesh} carrying the range used), {@link #rampColour}, {@link #showColourScale} and
     * {@link #showFeVectors} (an arrow a point, coloured by its magnitude); {@link FeMesh#pick}: a pick's element and
     * nearest node; {@link #showViewCube}, {@link #showTrihedron} and {@link #aimCubeFace(CubeFace)}: the view cube and
     * the axes over the window, and the camera square into a cube face.
     */
    static final int ABI_MINOR = 45;
    /** Finite-element kinds by name (CADACLYSM_VIEW_FE_*, view ABI 1.45), nodes numbered as VTK's linear
     * cells, or the quadratic tri6 .. pyramid13, numbered as VTK's quadratic cells, drawn curved. */
    static final Map<String, Integer> FE_KINDS = Map.ofEntries(
        Map.entry("tri3", 0), Map.entry("quad4", 1), Map.entry("tet4", 2), Map.entry("hex8", 3), Map.entry("wedge6", 4),
        Map.entry("pyramid5", 5), Map.entry("tri6", 6), Map.entry("quad8", 7), Map.entry("tet10", 8), Map.entry("hex20", 9),
        Map.entry("wedge15", 10), Map.entry("pyramid13", 11));
    /** Each FE kind's node count, by its code. */
    static final int[] FE_NODES = {3, 4, 4, 8, 6, 5, 6, 8, 10, 20, 15, 13};
    /** Colour ramps by name (CADACLYSM_VIEW_RAMP_*, view ABI 1.45); "cool_warm" is read as "cool-warm". */
    static final Map<String, Integer> RAMPS = Map.of("rainbow", 0, "viridis", 1, "grey", 2, "gray", 2, "cool-warm", 3);
    /**
     * CADACLYSM_VIEW_PMI_NONE (UINT32_MAX, view ABI 1.35): no PMI item -- what clears a highlight, and what show_pmi
     * and pmi_at answer for none.
     */
    public static final int PMI_NONE = -1;
    /** CADACLYSM_VIEW_NAVIGATION_FLY (ORBIT is 0). */
    static final int NAVIGATION_FLY = 1;
    static final int OPEN = 1;
    static final int CLOSED = 2;
    public static final int WINDOW_WIN32 = 1;
    public static final int WINDOW_XLIB = 2;
    public static final int WINDOW_XCB = 3;
    public static final int WINDOW_WAYLAND = 4;
    public static final int WINDOW_APPKIT = 5;
    /** 1.17: a Linux display through KMS; windowId the connector, display an int* DRM fd or NULL. */
    public static final int WINDOW_KMS = 6;
    static final Map<String, Integer> STANDARD = Map.of("top", 0, "front", 1, "right", 2, "iso", 3);
    static final Map<String, Integer> LAYERS = Map.of("surfaces", 0, "edges", 1, "curves", 2, "isocurves", 3, "grid", 4,
            "text", 5);
    /** cadaclysm_view.h's CADACLYSM_VIEW_ALIGN_*: where the anchor sits on the text ("center" is "centre"). */
    static final Map<String, Integer> ALIGN = Map.of("top-left", 0, "top", 1, "top-right", 2, "left", 3, "centre", 4,
            "center", 4, "right", 5, "bottom-left", 6, "bottom", 7, "bottom-right", 8);
    static final Map<String, Integer> OCCLUDED = Map.of("off", 0, "solid", 1, "dashed", 2);
    static final Map<String, Integer> FINISHES = Map.of("gloss", 0, "satin", 1, "matte", 2);
    /** A shown solid's material (CADACLYSM_VIEW_MATERIAL_*, 1.21). */
    static final Map<String, Integer> MATERIALS = Map.of("default", 0, "plastic", 1, "metal", 2, "matte", 3, "paint", 4,
            "brushed", 5, "glass", 6);
    /** A decal's projection (CADACLYSM_VIEW_DECAL_PLANAR, _CYLINDRICAL, 1.40). */
    static final Map<String, Integer> DECAL_PROJECTIONS = Map.of("planar", 0, "cylindrical", 1);
    /** A decal's mode (CADACLYSM_VIEW_DECAL_OVERLAY, _REPLACE, 1.40). */
    static final Map<String, Integer> DECAL_MODES = Map.of("overlay", 0, "replace", 1);
    /**
     * The CADACLYSM_VIEW_SNAP_* bits by the names setSnap takes and Snap.kind reports (1.22; 1.30 added "end",
     * "intersection", "point" and "alignment"); "all" is every one, "default" the library's default (all but END,
     * INTERSECTION and ALIGNMENT, which are opt-in).
     */
    static final Map<String, Integer> SNAP_KINDS = Map.ofEntries(Map.entry("vertex", 1), Map.entry("midpoint", 2),
            Map.entry("centre", 4), Map.entry("quadrant", 8), Map.entry("edge", 16), Map.entry("face", 32), Map.entry("grid", 64),
            Map.entry("plane", 128), Map.entry("end", 1 << 8), Map.entry("intersection", 1 << 9), Map.entry("point", 1 << 10),
            Map.entry("alignment", 1 << 11), Map.entry("all", 0xFFF), Map.entry("default", 0x4FF));
    /** The CADACLYSM_VIEW_HIT_* kinds of a {@link RectHit} by name (1.30). */
    static final Map<String, Integer> HIT_KINDS = Map.of("face", 1, "node", 2, "segment", 3, "edge", 4, "point", 5);
    /** CadaclysmViewSnap.edge where the snap is on no edge. */
    static final int SNAP_NO_EDGE = 0xFFFFFFFF;
    static final Map<String, Integer> TEXT_MODES = Map.of("label", 0, "world", 1);
    static final Map<String, Integer> EVENTS = Map.of("pointer_down", 1, "pointer_move", 2, "pointer_up", 3,
            "pointer_cancel", 4, "wheel", 5, "key", 6);
    static final Map<String, Integer> GRIDS = Map.of("none", 0, "top", 1, "front", 2, "right", 3);
    static final Map<String, Integer> LOD_MOTION = Map.of("detailed", 0, "smooth", 1);
    static final Map<String, Integer> SURFACES = Map.of("exact", 0, "triangles", 1);
    static final Map<String, Integer> GRID_FITS = Map.of("steady", 0, "follow", 1, "hold", 2);
    static final Map<String, Integer> LIGHTING = Map.of("headlight", 0, "studio", 1);
    static final int INPUT_CLOSE = 1;
    static final Map<String, Integer> POINTERS = Map.of("mouse", 0, "touch", 1, "pen", 2);
    static final Map<String, double[]> VIEWS = Map.of(   // (azimuth, elevation), radians
            "front", new double[]{-Math.PI / 2, 0}, "back", new double[]{Math.PI / 2, 0}, "left", new double[]{Math.PI, 0},
            "right", new double[]{0, 0}, "top", new double[]{-Math.PI / 2, Math.PI / 2},
            "bottom", new double[]{-Math.PI / 2, -Math.PI / 2}, "iso", new double[]{Math.toRadians(-50), Math.toRadians(28)});
    static final double ORBIT_PER_PIXEL = 0.01;
    static final double ZOOM_PER_STEP = 0.9;

    // ---- the ABI's structs, one field per line (tests/bindings.rs reads them) -------------

    static final MemoryLayout WINDOW = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("kind"),
            ValueLayout.ADDRESS.withName("window"),
            ValueLayout.JAVA_LONG.withName("window_id"),
            ValueLayout.ADDRESS.withName("display"),
            ValueLayout.JAVA_INT.withName("width"),
            ValueLayout.JAVA_INT.withName("height"));
    static final MemoryLayout OPTIONS = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("surfaces"),
            ValueLayout.JAVA_INT.withName("backend"),
            ValueLayout.JAVA_INT.withName("y_up"),
            ValueLayout.ADDRESS.withName("title"),
            ValueLayout.JAVA_INT.withName("width"),
            ValueLayout.JAVA_INT.withName("height"),
            ValueLayout.JAVA_INT.withName("offscreen"),
            MemoryLayout.paddingLayout(4));
    static final MemoryLayout CAMERA = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("eye"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("target"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("up"),
            ValueLayout.JAVA_INT.withName("orthographic"));
    static final MemoryLayout PICK = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("item"),
            ValueLayout.JAVA_INT.withName("node"),
            ValueLayout.JAVA_INT.withName("face"),
            ValueLayout.JAVA_INT.withName("clicks"),
            ValueLayout.JAVA_INT.withName("has_point"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("point"),
            ValueLayout.JAVA_INT.withName("overlay"),
            ValueLayout.JAVA_INT.withName("viewport_label"),
            ValueLayout.JAVA_INT.withName("segment"),
            ValueLayout.JAVA_FLOAT.withName("distance_px"),
            ValueLayout.JAVA_INT.withName("has_t"),
            ValueLayout.JAVA_DOUBLE.withName("t"));
    /** CadaclysmViewEventPick: the pick inside an input event, CadaclysmViewPick as 1.26 laid the event out (40 bytes). */
    static final MemoryLayout EVENT_PICK = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("item"),
            ValueLayout.JAVA_INT.withName("node"),
            ValueLayout.JAVA_INT.withName("face"),
            ValueLayout.JAVA_INT.withName("clicks"),
            ValueLayout.JAVA_INT.withName("has_point"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("point"),
            ValueLayout.JAVA_INT.withName("overlay"));
    static final MemoryLayout LOD = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("min_triangles"),
            ValueLayout.JAVA_INT.withName("motion"));
    static final StructLayout OCCLUDED_STYLE = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"), ValueLayout.JAVA_FLOAT.withName("dash"), ValueLayout.JAVA_FLOAT.withName("gap"),
            ValueLayout.JAVA_FLOAT.withName("dim"), ValueLayout.JAVA_INT.withName("has_colour"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("colour"));
    /** CadaclysmViewClipPlane (1.40): 128 bytes, no padding (1.31's 96, 1.32's outline, 1.40's cap alpha). */
    static final StructLayout CLIP_PLANE = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("cap"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_DOUBLE).withName("point"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_DOUBLE).withName("normal"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("cap_colour"),
            ValueLayout.JAVA_INT.withName("hatch"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("hatch_colour"),
            ValueLayout.JAVA_FLOAT.withName("hatch_angle"),
            ValueLayout.JAVA_FLOAT.withName("hatch_spacing"),
            ValueLayout.JAVA_FLOAT.withName("hatch_width"),
            ValueLayout.JAVA_INT.withName("outline"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("outline_colour"),
            ValueLayout.JAVA_FLOAT.withName("outline_width"),
            ValueLayout.JAVA_INT.withName("reserved"),
            ValueLayout.JAVA_FLOAT.withName("cap_alpha"),
            ValueLayout.JAVA_INT.withName("reserved_1_40"));
    /** The number of clip-plane slots (CADACLYSM_VIEW_CLIP_PLANES, 1.31). */
    public static final int CLIP_PLANES = 6;
    static final MemoryLayout SNAP_SETTINGS = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("kinds"),
            ValueLayout.JAVA_FLOAT.withName("aperture_px"),
            ValueLayout.JAVA_INT.withName("marker"));
    static final MemoryLayout SNAP = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("kind"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_DOUBLE).withName("point"),
            ValueLayout.JAVA_INT.withName("item"),
            ValueLayout.JAVA_INT.withName("node"),
            ValueLayout.JAVA_INT.withName("face"),
            ValueLayout.JAVA_INT.withName("edge"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("tangent"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("axis"),
            ValueLayout.JAVA_DOUBLE.withName("radius"),
            ValueLayout.JAVA_FLOAT.withName("distance_px"),
            ValueLayout.JAVA_INT.withName("clicks"),
            MemoryLayout.sequenceLayout(32, ValueLayout.JAVA_BYTE).withName("label"),
            ValueLayout.JAVA_INT.withName("locked"),
            ValueLayout.JAVA_FLOAT.withName("locked_angle"),
            ValueLayout.JAVA_INT.withName("guide_count"),
            ValueLayout.JAVA_INT.withName("pad0"),
            MemoryLayout.sequenceLayout(12, ValueLayout.JAVA_DOUBLE).withName("guides"));
    /** CadaclysmViewEventSnap: the snap inside an input event, CadaclysmViewSnap as 1.22 laid it out (88 bytes). */
    static final MemoryLayout EVENT_SNAP = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("kind"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_DOUBLE).withName("point"),
            ValueLayout.JAVA_INT.withName("item"),
            ValueLayout.JAVA_INT.withName("node"),
            ValueLayout.JAVA_INT.withName("face"),
            ValueLayout.JAVA_INT.withName("edge"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("tangent"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("axis"),
            ValueLayout.JAVA_DOUBLE.withName("radius"),
            ValueLayout.JAVA_FLOAT.withName("distance_px"),
            ValueLayout.JAVA_INT.withName("clicks"));
    /** CadaclysmViewRectHit (1.30): one thing in a rectangle, an array element with no size. */
    static final MemoryLayout RECT_HIT = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("item"),
            ValueLayout.JAVA_INT.withName("kind"),
            ValueLayout.JAVA_INT.withName("index"));

    /** CADACLYSM_VIEW_LAYER_EDGES, _CURVES and _ISOCURVES: the layers the line colours take. */
    static final int LAYER_EDGES = 1, LAYER_CURVES = 2, LAYER_ISOCURVES = 3;

    /** The colour every edge, curve or isocurve draws in ({@link View#setEdgeColour()} and its siblings): {@code colour} (3 numbers in 0..1), or each part's own colour where {@code fromPart}. */
    public record LineColour(float[] colour, boolean fromPart) {
    }

    /** How every "dashed" item's hidden lines and points look: dash and gap in points, the coverage kept (0..1, above 0), an optional colour (3 numbers in 0..1). */
    public record OccludedStyle(float dash, float gap, float dim, float[] colour) {
        public static final OccludedStyle DEFAULT = new OccludedStyle(6f, 4f, 0.5f, null);
    }

    /**
     * A clip plane (view ABI 1.31, {@link View#setClipPlane(int, ClipPlane)}): what lies on the side {@code normal}
     * points to is hidden. {@code cap} (3 numbers in 0..1, or null) fills the cut of every body; {@code hatch} (likewise,
     * only with a cap) lines it at {@code hatchAngle} radians from the plane's first axis, {@code hatchSpacing} apart in
     * model units (0: automatic, a fiftieth of the scene's size), each {@code hatchWidth} points wide.
     * {@link View#clipPlane} answers the normal of unit length, and these defaults where there is no hatch. 1.32:
     * {@code outline} (3 numbers in 0..1, or null) draws the cut as a line {@code outlineWidth} points wide (0: 1; 1
     * where there is no outline). 1.40: {@code capAlpha} (0..1) the cap's opacity, below 1 a screen-door translucent
     * cap, the cut body's inside showing through it; a cap of four numbers [r, g, b, a] gives it where capAlpha is 1.
     * {@link View#clipPlane} answers three cap numbers and the opacity here (1 for an opaque cap or none).
     */
    public record ClipPlane(double[] point, double[] normal, float[] cap, float[] hatch, float hatchAngle, float hatchSpacing,
            float hatchWidth, float[] outline, float outlineWidth, float capAlpha) {
        /** A plane with an opaque cap (1.32's fields). */
        public ClipPlane(double[] point, double[] normal, float[] cap, float[] hatch, float hatchAngle, float hatchSpacing,
                float hatchWidth, float[] outline, float outlineWidth) {
            this(point, normal, cap, hatch, hatchAngle, hatchSpacing, hatchWidth, outline, outlineWidth, 1f);
        }
        /** A plane with no outline (1.31's fields). */
        public ClipPlane(double[] point, double[] normal, float[] cap, float[] hatch, float hatchAngle, float hatchSpacing, float hatchWidth) {
            this(point, normal, cap, hatch, hatchAngle, hatchSpacing, hatchWidth, null, 1f);
        }
        /** This plane with the outline {@code outline} (or none, null), {@code outlineWidth} points wide. */
        public ClipPlane withOutline(float[] outline, float outlineWidth) {
            return new ClipPlane(point, normal, cap, hatch, hatchAngle, hatchSpacing, hatchWidth, outline, outlineWidth, capAlpha);
        }
        /** This plane with the cap's opacity {@code capAlpha} (0..1, view ABI 1.40). */
        public ClipPlane withCapAlpha(float capAlpha) {
            return new ClipPlane(point, normal, cap, hatch, hatchAngle, hatchSpacing, hatchWidth, outline, outlineWidth, capAlpha);
        }
        /** A bare plane: no cap, no hatch. */
        public ClipPlane(double[] point, double[] normal) { this(point, normal, null, null); }
        /** A capped plane, no hatch. */
        public ClipPlane(double[] point, double[] normal, float[] cap) { this(point, normal, cap, null); }
        /** A plane with a cap and a hatch at π/4 (45 degrees), spaced automatically, 1 point wide. */
        public ClipPlane(double[] point, double[] normal, float[] cap, float[] hatch) { this(point, normal, cap, hatch, (float) (Math.PI / 4), 0f, 1f); }
    }

    static final MemoryLayout VIEWPORT = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            MemoryLayout.sequenceLayout(4, ValueLayout.JAVA_INT).withName("rect"),
            MemoryLayout.sequenceLayout(16, ValueLayout.JAVA_FLOAT).withName("view"),
            MemoryLayout.sequenceLayout(16, ValueLayout.JAVA_FLOAT).withName("projection"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("eye"),
            ValueLayout.JAVA_INT.withName("grid"),
            ValueLayout.JAVA_INT.withName("layer_mask"));
    static final MemoryLayout EVENT = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("kind"),
            ValueLayout.JAVA_INT.withName("pointer_id"),
            ValueLayout.JAVA_INT.withName("pointer"),
            ValueLayout.JAVA_INT.withName("button"),
            ValueLayout.JAVA_INT.withName("shift"),
            ValueLayout.JAVA_FLOAT.withName("x"),
            ValueLayout.JAVA_FLOAT.withName("y"),
            ValueLayout.JAVA_FLOAT.withName("wheel_y"),
            MemoryLayout.paddingLayout(4),
            ValueLayout.ADDRESS.withName("key"),
            ValueLayout.JAVA_INT.withName("key_down"),
            MemoryLayout.paddingLayout(4),
            ValueLayout.JAVA_DOUBLE.withName("time_ms"),
            ValueLayout.JAVA_INT.withName("alt"),
            MemoryLayout.paddingLayout(4));
    static final MemoryLayout DECAL = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            MemoryLayout.paddingLayout(4),
            ValueLayout.ADDRESS.withName("image"),
            ValueLayout.JAVA_INT.withName("image_len"),
            ValueLayout.JAVA_INT.withName("projection"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_DOUBLE).withName("centre"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_DOUBLE).withName("right"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_DOUBLE).withName("up"),
            ValueLayout.JAVA_DOUBLE.withName("width"),
            ValueLayout.JAVA_DOUBLE.withName("height"),
            ValueLayout.JAVA_DOUBLE.withName("depth"),
            ValueLayout.JAVA_INT.withName("mode"),
            MemoryLayout.sequenceLayout(2, ValueLayout.JAVA_FLOAT).withName("repeat"),
            MemoryLayout.paddingLayout(4),
            ValueLayout.ADDRESS.withName("faces"),
            ValueLayout.JAVA_INT.withName("face_count"),
            MemoryLayout.paddingLayout(4));
    static final MemoryLayout MESH = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            MemoryLayout.paddingLayout(4),
            ValueLayout.ADDRESS.withName("positions"),
            ValueLayout.JAVA_INT.withName("vertex_count"),
            MemoryLayout.paddingLayout(4),
            ValueLayout.ADDRESS.withName("normals"),
            ValueLayout.ADDRESS.withName("indices"),
            ValueLayout.JAVA_INT.withName("index_count"),
            MemoryLayout.paddingLayout(4),
            ValueLayout.ADDRESS.withName("edges"),
            ValueLayout.JAVA_INT.withName("edge_count"),
            MemoryLayout.paddingLayout(4),
            ValueLayout.ADDRESS.withName("rgb"),
            ValueLayout.ADDRESS.withName("colours"));
    static final MemoryLayout PROGRAM = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("tool_number"),
            ValueLayout.JAVA_INT.withName("tool_shape"),
            MemoryLayout.paddingLayout(4),
            ValueLayout.JAVA_DOUBLE.withName("tool_diameter"),
            ValueLayout.JAVA_DOUBLE.withName("tool_flute_length"),
            ValueLayout.JAVA_DOUBLE.withName("tool_angle"),
            ValueLayout.JAVA_DOUBLE.withName("tool_corner_radius"),
            ValueLayout.ADDRESS.withName("gcode"));
    static final MemoryLayout MACHINING = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("program_count"),
            ValueLayout.ADDRESS.withName("programs"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_DOUBLE).withName("stock_min"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_DOUBLE).withName("stock_max"),
            ValueLayout.ADDRESS.withName("part_positions"),
            ValueLayout.ADDRESS.withName("part_indices"),
            ValueLayout.JAVA_INT.withName("part_vertex_count"),
            ValueLayout.JAVA_INT.withName("part_index_count"),
            ValueLayout.JAVA_DOUBLE.withName("cell"),
            ValueLayout.JAVA_DOUBLE.withName("tolerance"),
            ValueLayout.JAVA_DOUBLE.withName("skin"),
            ValueLayout.JAVA_DOUBLE.withName("rapid_rate"),
            ValueLayout.JAVA_INT.withName("skin_set"),
            MemoryLayout.paddingLayout(4));
    static final MemoryLayout MACHINING_INFO = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("moves"),
            ValueLayout.JAVA_INT.withName("move"),
            ValueLayout.JAVA_INT.withName("nx"),
            ValueLayout.JAVA_INT.withName("ny"),
            ValueLayout.JAVA_FLOAT.withName("cell"),
            MemoryLayout.sequenceLayout(2, ValueLayout.JAVA_FLOAT).withName("min"),
            ValueLayout.JAVA_DOUBLE.withName("cycle_time"));
    /** CadaclysmViewStats, 1.25: 40 bytes, padded explicitly. */
    static final MemoryLayout STATS = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("pad0"),
            ValueLayout.JAVA_LONG.withName("frames_drawn"),
            ValueLayout.JAVA_FLOAT.withName("last_frame_ms"),
            ValueLayout.JAVA_FLOAT.withName("last_gpu_ms"),
            ValueLayout.JAVA_LONG.withName("triangles"),
            ValueLayout.JAVA_INT.withName("draw_calls"),
            ValueLayout.JAVA_INT.withName("pad1"));
    /** CadaclysmViewAnimationBinding, 1.27: the target's name, the item and the node (ALL_NODES: the item itself); 16 bytes on 64 bits. */
    static final MemoryLayout ANIMATION_BINDING = MemoryLayout.structLayout(
            ValueLayout.ADDRESS.withName("target"),
            ValueLayout.JAVA_INT.withName("item"),
            ValueLayout.JAVA_INT.withName("node"));
    /** CADACLYSM_VIEW_ALL_NODES (UINT32_MAX): a binding to the item itself. */
    static final int ALL_NODES = -1;
    /**
     * CadaclysmViewInputEvent, 1.26: 272 bytes, padded explicitly, the pick, snap and camera nested whole; 1.30 grew its
     * tail to 424 bytes (its snap frozen as the 1.22 EVENT_SNAP, so the camera stays at 224).
     */
    static final MemoryLayout INPUT_EVENT = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("kind"),
            ValueLayout.JAVA_DOUBLE.withName("time_ms"),
            ValueLayout.JAVA_FLOAT.withName("x"),
            ValueLayout.JAVA_FLOAT.withName("y"),
            ValueLayout.JAVA_FLOAT.withName("wheel_y"),
            ValueLayout.JAVA_INT.withName("button"),
            ValueLayout.JAVA_INT.withName("modifiers"),
            ValueLayout.JAVA_INT.withName("pointer"),
            ValueLayout.JAVA_INT.withName("pointer_id"),
            ValueLayout.JAVA_INT.withName("width"),
            ValueLayout.JAVA_INT.withName("height"),
            ValueLayout.JAVA_INT.withName("repeat"),
            ValueLayout.JAVA_INT.withName("dropped"),
            ValueLayout.JAVA_INT.withName("pad0"),
            MemoryLayout.sequenceLayout(32, ValueLayout.JAVA_BYTE).withName("key"),
            EVENT_PICK.withName("pick"),
            EVENT_SNAP.withName("snap"),
            CAMERA.withName("camera"),
            ValueLayout.JAVA_INT.withName("pick_viewport_label"),
            ValueLayout.JAVA_INT.withName("pick_segment"),
            ValueLayout.JAVA_FLOAT.withName("pick_distance_px"),
            MemoryLayout.sequenceLayout(32, ValueLayout.JAVA_BYTE).withName("snap_label"),
            ValueLayout.JAVA_INT.withName("snap_locked"),
            ValueLayout.JAVA_FLOAT.withName("snap_locked_angle"),
            ValueLayout.JAVA_INT.withName("snap_guide_count"),
            ValueLayout.JAVA_INT.withName("pad1"),
            MemoryLayout.sequenceLayout(12, ValueLayout.JAVA_DOUBLE).withName("snap_guides"),
            ValueLayout.JAVA_INT.withName("pick_has_t"),
            ValueLayout.JAVA_INT.withName("pad2"),
            ValueLayout.JAVA_DOUBLE.withName("pick_t"));
    /** The CADACLYSM_VIEW_INPUT_EVENT_* kinds (1.26; TIMELINE 1.27). */
    static final int INPUT_EVENT_POINTER_DOWN = 1, INPUT_EVENT_POINTER_MOVE = 2, INPUT_EVENT_POINTER_UP = 3, INPUT_EVENT_WHEEL = 4,
            INPUT_EVENT_KEY_DOWN = 5, INPUT_EVENT_KEY_UP = 6, INPUT_EVENT_RESIZE = 7, INPUT_EVENT_PICK = 8, INPUT_EVENT_SNAP = 9,
            INPUT_EVENT_CLOSE = 10, INPUT_EVENT_TIMELINE = 11;
    /** The CADACLYSM_VIEW_MOD_* bits (1.26). */
    static final int MOD_SHIFT = 1, MOD_CTRL = 2, MOD_ALT = 4, MOD_META = 8;
    /** CADACLYSM_VIEW_TOOL_FLAT .. _BULLNOSE, in order. */
    static final List<String> TOOL_SHAPES = List.of("flat", "ball", "drill", "vbit", "bullnose");
    /** The machining's colour modes, in CADACLYSM_VIEW_MACHINING_COLOUR_* order. */
    static final List<String> COLOUR_BY = List.of("height", "tool", "deviation");
    static final MemoryLayout IMAGE = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            MemoryLayout.sequenceLayout(12, ValueLayout.JAVA_FLOAT).withName("corners"),
            MemoryLayout.paddingLayout(4),
            ValueLayout.ADDRESS.withName("rgba"),
            ValueLayout.JAVA_INT.withName("width"),
            ValueLayout.JAVA_INT.withName("height"),
            ValueLayout.JAVA_FLOAT.withName("opacity"),
            ValueLayout.JAVA_INT.withName("flip_x"),
            ValueLayout.JAVA_INT.withName("flip_y"),
            MemoryLayout.paddingLayout(4));
    static final MemoryLayout TEXT = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            MemoryLayout.paddingLayout(4),
            ValueLayout.ADDRESS.withName("text"),
            ValueLayout.JAVA_INT.withName("mode"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("at"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("right"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("up"),
            ValueLayout.JAVA_FLOAT.withName("height"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("rgb"),
            ValueLayout.JAVA_INT.withName("align"),
            MemoryLayout.sequenceLayout(2, ValueLayout.JAVA_FLOAT).withName("offset"),
            MemoryLayout.sequenceLayout(4, ValueLayout.JAVA_FLOAT).withName("box_rgba"),
            ValueLayout.JAVA_FLOAT.withName("box_padding"),
            ValueLayout.JAVA_INT.withName("on_top"),
            ValueLayout.JAVA_INT.withName("font"),
            ValueLayout.JAVA_INT.withName("order"),
            MemoryLayout.paddingLayout(4));
    /** CADACLYSM_VIEW_TEXT_SCREEN (1.24): an overlay's text, hung from a window anchor. */
    static final int TEXT_SCREEN = 2;
    static final MemoryLayout OVERLAY = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("anchor"),
            ValueLayout.ADDRESS.withName("beziers"),
            ValueLayout.JAVA_INT.withName("curve_count"),
            ValueLayout.JAVA_INT.withName("order"),
            MemoryLayout.sequenceLayout(2, ValueLayout.JAVA_FLOAT).withName("offset"),
            ValueLayout.JAVA_INT.withName("has_fill"),
            MemoryLayout.sequenceLayout(4, ValueLayout.JAVA_FLOAT).withName("fill_rgba"),
            ValueLayout.JAVA_INT.withName("has_stroke"),
            MemoryLayout.sequenceLayout(4, ValueLayout.JAVA_FLOAT).withName("stroke_rgba"),
            ValueLayout.JAVA_FLOAT.withName("stroke_width"),
            MemoryLayout.paddingLayout(4));
    static final MemoryLayout OVERLAY_IMAGE = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("anchor"),
            ValueLayout.ADDRESS.withName("rgba"),
            ValueLayout.JAVA_INT.withName("width"),
            ValueLayout.JAVA_INT.withName("height"),
            MemoryLayout.sequenceLayout(2, ValueLayout.JAVA_FLOAT).withName("offset"),
            MemoryLayout.sequenceLayout(2, ValueLayout.JAVA_FLOAT).withName("extent"),
            ValueLayout.JAVA_FLOAT.withName("opacity"),
            ValueLayout.JAVA_INT.withName("order"));
    static final MemoryLayout FE_MESH = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("node_count"),
            ValueLayout.ADDRESS.withName("nodes"),
            ValueLayout.ADDRESS.withName("elements"),
            ValueLayout.JAVA_INT.withName("element_count"),
            ValueLayout.JAVA_INT.withName("element_kind"),
            ValueLayout.ADDRESS.withName("element_kinds"),
            ValueLayout.ADDRESS.withName("values"),
            ValueLayout.ADDRESS.withName("element_values"),
            ValueLayout.JAVA_INT.withName("ramp"),
            ValueLayout.JAVA_INT.withName("edges"),
            MemoryLayout.sequenceLayout(2, ValueLayout.JAVA_FLOAT).withName("range"),
            ValueLayout.ADDRESS.withName("displacements"),
            ValueLayout.JAVA_FLOAT.withName("deform_scale"),
            ValueLayout.JAVA_INT.withName("bands"));
    static final MemoryLayout FE_VECTORS = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("point_count"),
            ValueLayout.ADDRESS.withName("points"),
            ValueLayout.ADDRESS.withName("vectors"),
            ValueLayout.JAVA_INT.withName("ramp"),
            ValueLayout.JAVA_INT.withName("has_rgb"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("rgb"),
            ValueLayout.JAVA_FLOAT.withName("scale"),
            MemoryLayout.sequenceLayout(2, ValueLayout.JAVA_FLOAT).withName("range"));
    static final MemoryLayout FE_PICK = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("element"),
            ValueLayout.JAVA_INT.withName("node"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("node_point"),
            ValueLayout.JAVA_FLOAT.withName("distance"));
    static final MemoryLayout COLOUR_SCALE = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("ramp"),
            MemoryLayout.sequenceLayout(2, ValueLayout.JAVA_FLOAT).withName("range"),
            ValueLayout.JAVA_INT.withName("anchor"),
            ValueLayout.JAVA_INT.withName("labels"),
            MemoryLayout.sequenceLayout(2, ValueLayout.JAVA_FLOAT).withName("offset"),
            MemoryLayout.sequenceLayout(2, ValueLayout.JAVA_FLOAT).withName("bar"),
            ValueLayout.JAVA_FLOAT.withName("text_height"),
            ValueLayout.JAVA_INT.withName("order"),
            ValueLayout.ADDRESS.withName("title"),
            ValueLayout.JAVA_INT.withName("bands"),
            MemoryLayout.paddingLayout(4));
    static final MemoryLayout ORIENTATION = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("anchor"),
            MemoryLayout.sequenceLayout(2, ValueLayout.JAVA_FLOAT).withName("offset"),
            ValueLayout.JAVA_FLOAT.withName("side"),
            ValueLayout.JAVA_INT.withName("order"));
    static final MemoryLayout VIEWPORT_CAMERA = MemoryLayout.structLayout(
            ValueLayout.JAVA_INT.withName("size"),
            ValueLayout.JAVA_INT.withName("kind"),
            MemoryLayout.sequenceLayout(4, ValueLayout.JAVA_INT).withName("rect"),
            MemoryLayout.sequenceLayout(16, ValueLayout.JAVA_FLOAT).withName("view"),
            MemoryLayout.sequenceLayout(16, ValueLayout.JAVA_FLOAT).withName("projection"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("eye"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("target"),
            ValueLayout.JAVA_FLOAT.withName("distance"),
            ValueLayout.JAVA_FLOAT.withName("yaw"),
            ValueLayout.JAVA_FLOAT.withName("pitch"),
            ValueLayout.JAVA_INT.withName("orthographic"),
            ValueLayout.JAVA_FLOAT.withName("speed"),
            ValueLayout.JAVA_FLOAT.withName("radius"),
            ValueLayout.JAVA_FLOAT.withName("height"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("axis_view"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("axis_right"),
            MemoryLayout.sequenceLayout(3, ValueLayout.JAVA_FLOAT).withName("axis_up"));

    static long off(MemoryLayout layout, String field) {
        return layout.byteOffset(MemoryLayout.PathElement.groupElement(field));
    }

    @FunctionalInterface
    interface Invocation<T> {
        T run() throws Throwable;
    }

    static <T> T call(Invocation<T> body) {
        try {
            return body.run();
        } catch (RuntimeException e) {
            throw e;
        } catch (Throwable t) {
            throw new ViewException(t.toString());
        }
    }

    @SuppressWarnings("restricted") // downcallHandle: the library this file binds.
    private static MethodHandle bind(Linker linker, SymbolLookup lib, String name, FunctionDescriptor fd) {
        MemorySegment symbol = lib.find(name).orElseThrow(() -> new ViewException("not a view library (no " + name + ")"));
        return linker.downcallHandle(symbol, fd);
    }

    @SuppressWarnings("restricted") // reinterpret: a NUL-terminated string the library owns.
    static String text(MemorySegment p) {
        return p.address() == 0 ? "" : p.reinterpret(Long.MAX_VALUE).getString(0);
    }

    /** The library's own reason, bare; Python's fallback when it gave none (cadaclysm_view.py's _error). */
    static String reason(String lastError) {
        return lastError.isEmpty() ? "the view library failed" : lastError;
    }

    // ---- the library ------------------------------------------------------------------

    /** One loaded view library, every call of the header bound. The handles are replaceable so a test can wrap one. */
    public static final class Library {
        private final String name;
        private final String path;
        MethodHandle lastError, create, destroy, pump, run, resize, needsDraw, draw, show, remove, itemCount, items, setGridStyle, setSurfaces,
                surfaces, orbit, pan, zoom, frame, standard, setOrthographic, setLayer, setItemLayer, setUserLayer, setBackground, setNodeVisible,
                setNodeColor, setNodeHighlight, setViewports, requestPick, requestPickIn, pickResult, frameNode, look,
                dolly, input, showMesh, showLines, showPoints, showCurves, showNurbs, showProfiles, showImage, setColour, setXray, setOccluded, setFinish, setFaceColours,
                setPlacement, showSolid, showSolidFaces, image, size, setLod, wakeMs, setNodeTransforms, parseColour, loadFont, showText,
                setText, setDoubleClickFrames, focus, navigation, setLighting, lighting, setTextures, textures, setOccludedStyle, occludedStyle,
                setLineColour, lineColour, setItemLineColour, showOverlay, showOverlayImage, moveOverlay, stats, nextEvent, closeWindow,
                setSnap, requestSnapIn, snapResult, clearSnap, setWorkPlane, clearWorkPlane, viewportCamera,
                setViewportCamera, setViewportRects, aim, setPivot, setTap, orbitIn, panIn, zoomIn, lookIn, dollyIn,
                frameIn, standardIn, showMachining, machiningSeek, machiningColourBy, machiningOverlays, machiningInfo,
                machiningHeights, timelinePlay, timelinePause, timelineSeek, timelineSetLoop, timelineTime,
                timelineDuration, timelinePlaying, timelineStatus, playAnimation, timelineRemove, setItemVisible, setNodeGhosts,
                setLineStyle, setPointStyle, setPointStates, setPointStateColours, setViewportLabel, setViewportBorder, setOnTop,
                setLines, setCurves, setPoints, setMeshPositions, showGlyphs, setPickAperture, pickRect, setSnapPoints, setSnapBase,
                setClipPlane, clipPlane, setClipMode, clipMode, setViewportClipPlane, viewportClipPlane, setViewportClipMode,
                viewportClipMode, showPmi, hidePmi, pmiAt, setPmiHighlight, showInstances, setInstances, instanceCount, setLook,
                showDecal, lookAt, lookingAt,
                setMaterial, setMaterialValue, setMaterialTexture, setSamples, samples, setLineWidth, projectIn, clear,
                showFeMesh, rampColour, showColourScale, showFeVectors, fePick, showViewCube, showTrihedron, aimCubeFace;

        @SuppressWarnings("restricted") // libraryLookup: the view library chosen.
        Library(Path file) {
            path = file.toString();
            SymbolLookup lib;
            try {
                lib = SymbolLookup.libraryLookup(file, Cad.Loader.ARENA);
            } catch (IllegalArgumentException e) {
                throw new ViewException(path + ": could not load the view library: " + e.getMessage());
            }
            Linker linker = Linker.nativeLinker();
            final ValueLayout I = ValueLayout.JAVA_INT, F = ValueLayout.JAVA_FLOAT, A = ValueLayout.ADDRESS;
            final ValueLayout B = ValueLayout.JAVA_BOOLEAN, D = ValueLayout.JAVA_DOUBLE, L = ValueLayout.JAVA_LONG;
            MethodHandle abi = bind(linker, lib, "cadaclysm_view_abi_version", FunctionDescriptor.of(I));
            int version = View.<Integer>call(() -> (int) abi.invoke());
            String refusal = abiRefusal(path, version);
            if (refusal != null) throw new ViewException(refusal);
            MethodHandle nameFn = bind(linker, lib, "cadaclysm_view_name", FunctionDescriptor.of(A));
            lastError = bind(linker, lib, "cadaclysm_view_last_error", FunctionDescriptor.of(A));
            parseColour = bind(linker, lib, "cadaclysm_view_parse_colour", FunctionDescriptor.of(B, A, A));
            create = bind(linker, lib, "cadaclysm_view_create", FunctionDescriptor.of(A, A, A));
            destroy = bind(linker, lib, "cadaclysm_view_destroy", FunctionDescriptor.ofVoid(A));
            pump = bind(linker, lib, "cadaclysm_view_pump", FunctionDescriptor.of(I, A, I));
            run = bind(linker, lib, "cadaclysm_view_run", FunctionDescriptor.of(B, A, A, A));
            resize = bind(linker, lib, "cadaclysm_view_resize", FunctionDescriptor.of(B, A, I, I));
            needsDraw = bind(linker, lib, "cadaclysm_view_needs_draw", FunctionDescriptor.of(B, A));
            draw = bind(linker, lib, "cadaclysm_view_draw", FunctionDescriptor.of(B, A));
            show = bind(linker, lib, "cadaclysm_view_show", FunctionDescriptor.of(I, A, A));
            remove = bind(linker, lib, "cadaclysm_view_remove", FunctionDescriptor.of(B, A, I));
            itemCount = bind(linker, lib, "cadaclysm_view_item_count", FunctionDescriptor.of(I, A));
            items = bind(linker, lib, "cadaclysm_view_items", FunctionDescriptor.of(I, A, A, I));
            setGridStyle = bind(linker, lib, "cadaclysm_view_set_grid_style", FunctionDescriptor.of(B, A, I, D, D, I));
            setSurfaces = bind(linker, lib, "cadaclysm_view_set_surfaces", FunctionDescriptor.of(B, A, I));
            surfaces = bind(linker, lib, "cadaclysm_view_surfaces", FunctionDescriptor.of(I, A));
            orbit = bind(linker, lib, "cadaclysm_view_orbit", FunctionDescriptor.ofVoid(A, F, F));
            pan = bind(linker, lib, "cadaclysm_view_pan", FunctionDescriptor.ofVoid(A, F, F));
            zoom = bind(linker, lib, "cadaclysm_view_zoom", FunctionDescriptor.ofVoid(A, F));
            frame = bind(linker, lib, "cadaclysm_view_frame", FunctionDescriptor.of(B, A, I));
            standard = bind(linker, lib, "cadaclysm_view_standard", FunctionDescriptor.of(B, A, I));
            setOrthographic = bind(linker, lib, "cadaclysm_view_set_orthographic", FunctionDescriptor.ofVoid(A, B));
            setLayer = bind(linker, lib, "cadaclysm_view_set_layer", FunctionDescriptor.of(B, A, I, B));
            setItemLayer = bind(linker, lib, "cadaclysm_view_set_item_layer", FunctionDescriptor.of(B, A, I, I));
            setUserLayer = bind(linker, lib, "cadaclysm_view_set_user_layer", FunctionDescriptor.of(B, A, I, B));
            setBackground = bind(linker, lib, "cadaclysm_view_set_background", FunctionDescriptor.ofVoid(A, A));
            setLod = bind(linker, lib, "cadaclysm_view_set_lod", FunctionDescriptor.of(B, A, A));
            wakeMs = bind(linker, lib, "cadaclysm_view_wake_ms", FunctionDescriptor.of(I, A));
            setNodeVisible = bind(linker, lib, "cadaclysm_view_set_node_visible", FunctionDescriptor.of(B, A, I, I, B));
            setNodeColor = bind(linker, lib, "cadaclysm_view_set_node_color", FunctionDescriptor.of(B, A, I, I, A));
            setNodeHighlight = bind(linker, lib, "cadaclysm_view_set_node_highlight", FunctionDescriptor.of(B, A, I, I, A));
            setViewports = bind(linker, lib, "cadaclysm_view_set_viewports", FunctionDescriptor.of(B, A, A, I));
            requestPick = bind(linker, lib, "cadaclysm_view_request_pick", FunctionDescriptor.ofVoid(A, I, I));
            requestPickIn = bind(linker, lib, "cadaclysm_view_request_pick_in", FunctionDescriptor.ofVoid(A, I, I, I));
            pickResult = bind(linker, lib, "cadaclysm_view_pick_result", FunctionDescriptor.of(B, A, A));
            frameNode = bind(linker, lib, "cadaclysm_view_frame_node", FunctionDescriptor.of(B, A, I, I));
            look = bind(linker, lib, "cadaclysm_view_look", FunctionDescriptor.ofVoid(A, F, F));
            dolly = bind(linker, lib, "cadaclysm_view_dolly", FunctionDescriptor.ofVoid(A, F));
            input = bind(linker, lib, "cadaclysm_view_input", FunctionDescriptor.of(I, A, A));
            showMesh = bind(linker, lib, "cadaclysm_view_show_mesh", FunctionDescriptor.of(I, A, A));
            showLines = bind(linker, lib, "cadaclysm_view_show_lines", FunctionDescriptor.of(I, A, A, I, A));
            showPoints = bind(linker, lib, "cadaclysm_view_show_points", FunctionDescriptor.of(I, A, A, I, A, F));
            showCurves = bind(linker, lib, "cadaclysm_view_show_curves", FunctionDescriptor.of(I, A, A, I, A));
            showNurbs = bind(linker, lib, "cadaclysm_view_show_nurbs", FunctionDescriptor.of(I, A, A, A, I, A, A, A));
            showProfiles = bind(linker, lib, "cadaclysm_view_show_profiles", FunctionDescriptor.of(I, A, A, I, A, A, I, A));
            showImage = bind(linker, lib, "cadaclysm_view_show_image", FunctionDescriptor.of(I, A, A));
            setColour = bind(linker, lib, "cadaclysm_view_set_colour", FunctionDescriptor.of(B, A, I, A));
            setXray = bind(linker, lib, "cadaclysm_view_set_xray", FunctionDescriptor.of(B, A, I, B));
            setOccluded = bind(linker, lib, "cadaclysm_view_set_occluded", FunctionDescriptor.of(B, A, I, I));
            setLineStyle = bind(linker, lib, "cadaclysm_view_set_line_style", FunctionDescriptor.of(B, A, I, F, F));
            setPointStyle = bind(linker, lib, "cadaclysm_view_set_point_style", FunctionDescriptor.of(B, A, I, I, B));
            setPointStates = bind(linker, lib, "cadaclysm_view_set_point_states", FunctionDescriptor.of(B, A, I, A, L));
            setPointStateColours = bind(linker, lib, "cadaclysm_view_set_point_state_colours", FunctionDescriptor.ofVoid(A, A, A, A));
            setViewportLabel = bind(linker, lib, "cadaclysm_view_set_viewport_label", FunctionDescriptor.of(B, A, I, A, A));
            setViewportBorder = bind(linker, lib, "cadaclysm_view_set_viewport_border", FunctionDescriptor.of(B, A, I, A));
            setOnTop = bind(linker, lib, "cadaclysm_view_set_on_top", FunctionDescriptor.of(B, A, I, B));
            setLines = bind(linker, lib, "cadaclysm_view_set_lines", FunctionDescriptor.of(B, A, I, A, L));
            setCurves = bind(linker, lib, "cadaclysm_view_set_curves", FunctionDescriptor.of(B, A, I, A, L));
            setPoints = bind(linker, lib, "cadaclysm_view_set_points", FunctionDescriptor.of(B, A, I, A, L));
            setMeshPositions = bind(linker, lib, "cadaclysm_view_set_mesh_positions", FunctionDescriptor.of(B, A, I, A, A, L));
            showGlyphs = bind(linker, lib, "cadaclysm_view_show_glyphs", FunctionDescriptor.of(I, A, A, A, L, I, F, A));
            // 1.30: picking and snapping.
            setPickAperture = bind(linker, lib, "cadaclysm_view_set_pick_aperture", FunctionDescriptor.of(B, A, F));
            pickRect = bind(linker, lib, "cadaclysm_view_pick_rect", FunctionDescriptor.of(L, A, I, F, F, F, F, B, A, L));
            setSnapPoints = bind(linker, lib, "cadaclysm_view_set_snap_points", FunctionDescriptor.of(B, A, I, A, L, A));
            setSnapBase = bind(linker, lib, "cadaclysm_view_set_snap_base", FunctionDescriptor.of(B, A, A, F));
            // 1.31: clip planes.
            setClipPlane = bind(linker, lib, "cadaclysm_view_set_clip_plane", FunctionDescriptor.of(B, A, I, A));
            clipPlane = bind(linker, lib, "cadaclysm_view_clip_plane", FunctionDescriptor.of(B, A, I, A));
            // 1.32: clip sets.
            setClipMode = bind(linker, lib, "cadaclysm_view_set_clip_mode", FunctionDescriptor.of(B, A, I));
            clipMode = bind(linker, lib, "cadaclysm_view_clip_mode", FunctionDescriptor.of(I, A));
            setViewportClipPlane = bind(linker, lib, "cadaclysm_view_set_viewport_clip_plane", FunctionDescriptor.of(B, A, I, I, A));
            viewportClipPlane = bind(linker, lib, "cadaclysm_view_viewport_clip_plane", FunctionDescriptor.of(B, A, I, I, A));
            setViewportClipMode = bind(linker, lib, "cadaclysm_view_set_viewport_clip_mode", FunctionDescriptor.of(B, A, I, I));
            viewportClipMode = bind(linker, lib, "cadaclysm_view_viewport_clip_mode", FunctionDescriptor.of(I, A, I));
            setFinish = bind(linker, lib, "cadaclysm_view_set_finish", FunctionDescriptor.of(B, A, I, I));
            setFaceColours = bind(linker, lib, "cadaclysm_view_set_face_colours", FunctionDescriptor.of(B, A, I, A, A, I));
            setPlacement = bind(linker, lib, "cadaclysm_view_set_placement", FunctionDescriptor.of(B, A, I, A));
            setNodeTransforms = bind(linker, lib, "cadaclysm_view_set_node_transforms", FunctionDescriptor.of(B, A, I, A, I));
            showSolid = bind(linker, lib, "cadaclysm_view_show_solid", FunctionDescriptor.of(I, A, A, D, A));
            showSolidFaces = bind(linker, lib, "cadaclysm_view_show_solid_faces", FunctionDescriptor.of(I, A, A, D, A, I, F, A, I));
            image = bind(linker, lib, "cadaclysm_view_image", FunctionDescriptor.of(B, A, A, L));
            size = bind(linker, lib, "cadaclysm_view_size", FunctionDescriptor.of(B, A, A, A));
            loadFont = bind(linker, lib, "cadaclysm_view_load_font", FunctionDescriptor.of(I, A, L));
            showText = bind(linker, lib, "cadaclysm_view_show_text", FunctionDescriptor.of(I, A, A));
            setText = bind(linker, lib, "cadaclysm_view_set_text", FunctionDescriptor.of(B, A, I, A));
            setDoubleClickFrames = bind(linker, lib, "cadaclysm_view_set_double_click_frames", FunctionDescriptor.ofVoid(A, B));
            focus = bind(linker, lib, "cadaclysm_view_focus", FunctionDescriptor.of(B, A, A));
            navigation = bind(linker, lib, "cadaclysm_view_navigation", FunctionDescriptor.of(I, A));
            setLighting = bind(linker, lib, "cadaclysm_view_set_lighting", FunctionDescriptor.of(B, A, I));
            lighting = bind(linker, lib, "cadaclysm_view_lighting", FunctionDescriptor.of(I, A));
            setTextures = bind(linker, lib, "cadaclysm_view_set_textures", FunctionDescriptor.of(B, A, B));
            textures = bind(linker, lib, "cadaclysm_view_textures", FunctionDescriptor.of(B, A));
            // 1.35: a read scene's PMI.
            showPmi = bind(linker, lib, "cadaclysm_view_show_pmi", FunctionDescriptor.of(I, A, I, A));
            hidePmi = bind(linker, lib, "cadaclysm_view_hide_pmi", FunctionDescriptor.of(B, A, I));
            pmiAt = bind(linker, lib, "cadaclysm_view_pmi_at", FunctionDescriptor.of(I, A, I, I, A));
            setPmiHighlight = bind(linker, lib, "cadaclysm_view_set_pmi_highlight", FunctionDescriptor.of(B, A, I, I, A));
            // 1.40: instanced items, looks and decals.
            showInstances = bind(linker, lib, "cadaclysm_view_show_instances", FunctionDescriptor.of(I, A, I, A, I, A));
            setInstances = bind(linker, lib, "cadaclysm_view_set_instances", FunctionDescriptor.of(B, A, I, A, I, A));
            instanceCount = bind(linker, lib, "cadaclysm_view_instance_count", FunctionDescriptor.of(L, A, I));
            setLook = bind(linker, lib, "cadaclysm_view_set_look", FunctionDescriptor.of(B, A, I, I, F));
            showDecal = bind(linker, lib, "cadaclysm_view_show_decal", FunctionDescriptor.of(I, A, I, A));
            // 1.41: compiled materials and averaged stills.
            setMaterial = bind(linker, lib, "cadaclysm_view_set_material", FunctionDescriptor.of(B, A, I, A, A, A));
            setMaterialValue = bind(linker, lib, "cadaclysm_view_set_material_value", FunctionDescriptor.of(B, A, I, A, A, I));
            setMaterialTexture = bind(linker, lib, "cadaclysm_view_set_material_texture", FunctionDescriptor.of(B, A, I, A, A, L));
            setSamples = bind(linker, lib, "cadaclysm_view_set_samples", FunctionDescriptor.of(B, A, I));
            samples = bind(linker, lib, "cadaclysm_view_samples", FunctionDescriptor.of(I, A));
            setLineWidth = bind(linker, lib, "cadaclysm_view_set_line_width", FunctionDescriptor.of(B, A, I, F));
            projectIn = bind(linker, lib, "cadaclysm_view_project_in", FunctionDescriptor.of(B, A, I, A, A));
            clear = bind(linker, lib, "cadaclysm_view_clear", FunctionDescriptor.of(B, A));
            // 1.45: finite-element meshes, the ramps and the colour scale.
            showFeMesh = bind(linker, lib, "cadaclysm_view_show_fe_mesh", FunctionDescriptor.of(I, A, A, A));
            rampColour = bind(linker, lib, "cadaclysm_view_ramp_colour", FunctionDescriptor.of(B, I, F, F, F, A));
            showColourScale = bind(linker, lib, "cadaclysm_view_show_colour_scale", FunctionDescriptor.of(I, A, A));
            showFeVectors = bind(linker, lib, "cadaclysm_view_show_fe_vectors", FunctionDescriptor.of(I, A, A, A));
            fePick = bind(linker, lib, "cadaclysm_view_fe_pick", FunctionDescriptor.of(B, A, I, A, A));
            // 1.45: the view cube and the axes.
            showViewCube = bind(linker, lib, "cadaclysm_view_show_view_cube", FunctionDescriptor.of(I, A, A));
            showTrihedron = bind(linker, lib, "cadaclysm_view_show_trihedron", FunctionDescriptor.of(I, A, A));
            aimCubeFace = bind(linker, lib, "cadaclysm_view_aim_cube_face", FunctionDescriptor.of(B, A, I));
            setOccludedStyle = bind(linker, lib, "cadaclysm_view_set_occluded_style", FunctionDescriptor.of(B, A, A));
            occludedStyle = bind(linker, lib, "cadaclysm_view_occluded_style", FunctionDescriptor.of(B, A, A));
            setLineColour = bind(linker, lib, "cadaclysm_view_set_line_colour", FunctionDescriptor.of(B, A, I, A, I));
            lineColour = bind(linker, lib, "cadaclysm_view_line_colour", FunctionDescriptor.of(B, A, I, A, A));
            setItemLineColour = bind(linker, lib, "cadaclysm_view_set_item_line_colour", FunctionDescriptor.of(B, A, I, I, A));
            // 1.24: overlays -- shapes, images and (show_text, SCREEN) text over the whole window.
            showOverlay = bind(linker, lib, "cadaclysm_view_show_overlay", FunctionDescriptor.of(I, A, A));
            showOverlayImage = bind(linker, lib, "cadaclysm_view_show_overlay_image", FunctionDescriptor.of(I, A, A));
            moveOverlay = bind(linker, lib, "cadaclysm_view_move_overlay", FunctionDescriptor.of(B, A, I, I, ValueLayout.JAVA_FLOAT, ValueLayout.JAVA_FLOAT));
            // 1.25: frame statistics.
            stats = bind(linker, lib, "cadaclysm_view_stats", FunctionDescriptor.of(B, A, A));
            // 1.26: the own window's input events, and closing it as its close button does.
            nextEvent = bind(linker, lib, "cadaclysm_view_next_event", FunctionDescriptor.of(B, A, A));
            closeWindow = bind(linker, lib, "cadaclysm_view_close", FunctionDescriptor.of(B, A));
            // 1.27: animations on the timeline, an item's visibility and a node's ghost.
            playAnimation = bind(linker, lib, "cadaclysm_view_play_animation", FunctionDescriptor.of(I, A, A, A, I));
            timelineRemove = bind(linker, lib, "cadaclysm_view_timeline_remove", FunctionDescriptor.of(B, A, I));
            setItemVisible = bind(linker, lib, "cadaclysm_view_set_item_visible", FunctionDescriptor.of(B, A, I, B));
            setNodeGhosts = bind(linker, lib, "cadaclysm_view_set_node_ghosts", FunctionDescriptor.of(B, A, I, A, I));
            setSnap = bind(linker, lib, "cadaclysm_view_set_snap", FunctionDescriptor.of(B, A, A));
            requestSnapIn = bind(linker, lib, "cadaclysm_view_request_snap_in", FunctionDescriptor.ofVoid(A, I, I, I));
            snapResult = bind(linker, lib, "cadaclysm_view_snap_result", FunctionDescriptor.of(B, A, A));
            clearSnap = bind(linker, lib, "cadaclysm_view_clear_snap", FunctionDescriptor.ofVoid(A));
            setWorkPlane = bind(linker, lib, "cadaclysm_view_set_work_plane", FunctionDescriptor.of(B, A, A, A, A, D));
            clearWorkPlane = bind(linker, lib, "cadaclysm_view_clear_work_plane", FunctionDescriptor.of(B, A));
            // 1.10: bound only; the viewport cameras get a Java API in a later wrappers plan.
            viewportCamera = bind(linker, lib, "cadaclysm_view_viewport_camera", FunctionDescriptor.of(B, A, I, A));
            setViewportCamera = bind(linker, lib, "cadaclysm_view_set_viewport_camera", FunctionDescriptor.of(B, A, I, A));
            setViewportRects = bind(linker, lib, "cadaclysm_view_set_viewport_rects", FunctionDescriptor.of(B, A, A, I));
            aim = bind(linker, lib, "cadaclysm_view_aim", FunctionDescriptor.of(B, A, I, A, A));
            // 1.40: the camera at an eye looking at a target, and read back so.
            lookAt = bind(linker, lib, "cadaclysm_view_look_at", FunctionDescriptor.of(B, A, I, A, A, A));
            lookingAt = bind(linker, lib, "cadaclysm_view_looking_at", FunctionDescriptor.of(B, A, I, A, A, A));
            setPivot = bind(linker, lib, "cadaclysm_view_set_pivot", FunctionDescriptor.of(B, A, I, A));
            setTap = bind(linker, lib, "cadaclysm_view_set_tap", FunctionDescriptor.of(B, A, F, D));
            orbitIn = bind(linker, lib, "cadaclysm_view_orbit_in", FunctionDescriptor.ofVoid(A, I, F, F));
            panIn = bind(linker, lib, "cadaclysm_view_pan_in", FunctionDescriptor.ofVoid(A, I, F, F));
            zoomIn = bind(linker, lib, "cadaclysm_view_zoom_in", FunctionDescriptor.ofVoid(A, I, F));
            lookIn = bind(linker, lib, "cadaclysm_view_look_in", FunctionDescriptor.ofVoid(A, I, F, F));
            dollyIn = bind(linker, lib, "cadaclysm_view_dolly_in", FunctionDescriptor.ofVoid(A, I, F));
            frameIn = bind(linker, lib, "cadaclysm_view_frame_in", FunctionDescriptor.of(B, A, I, I));
            standardIn = bind(linker, lib, "cadaclysm_view_standard_in", FunctionDescriptor.of(B, A, I, I));
            showMachining = bind(linker, lib, "cadaclysm_view_show_machining", FunctionDescriptor.of(I, A, A));
            machiningSeek = bind(linker, lib, "cadaclysm_view_machining_seek", FunctionDescriptor.of(B, A, I, I));
            machiningColourBy = bind(linker, lib, "cadaclysm_view_machining_colour_by", FunctionDescriptor.of(B, A, I, I));
            machiningOverlays = bind(linker, lib, "cadaclysm_view_machining_overlays", FunctionDescriptor.of(B, A, I, B, B));
            machiningInfo = bind(linker, lib, "cadaclysm_view_machining_info", FunctionDescriptor.of(B, A, I, A));
            machiningHeights = bind(linker, lib, "cadaclysm_view_machining_heights", FunctionDescriptor.of(B, A, I, A, L));
            timelinePlay = bind(linker, lib, "cadaclysm_view_timeline_play", FunctionDescriptor.of(B, A, D));
            timelinePause = bind(linker, lib, "cadaclysm_view_timeline_pause", FunctionDescriptor.of(B, A));
            timelineSeek = bind(linker, lib, "cadaclysm_view_timeline_seek", FunctionDescriptor.of(B, A, D));
            timelineSetLoop = bind(linker, lib, "cadaclysm_view_timeline_set_loop", FunctionDescriptor.of(B, A, B));
            timelineTime = bind(linker, lib, "cadaclysm_view_timeline_time", FunctionDescriptor.of(D, A));
            timelineDuration = bind(linker, lib, "cadaclysm_view_timeline_duration", FunctionDescriptor.of(D, A));
            timelinePlaying = bind(linker, lib, "cadaclysm_view_timeline_playing", FunctionDescriptor.of(B, A));
            timelineStatus = bind(linker, lib, "cadaclysm_view_timeline_status", FunctionDescriptor.of(L, A, A, L));
            name = text(View.<MemorySegment>call(() -> (MemorySegment) nameFn.invoke()));
        }

        public String name() {
            return name;
        }

        public String path() {
            return path;
        }

        /** "wgpu" (cadaclysm_view), "terminal" (cadaclysm_terminal), or "other" -- Python's Library.kind. */
        public String kind() {
            return name.startsWith("cadaclysm-view ") ? "wgpu" : name.startsWith("cadaclysm-terminal ") ? "terminal" : "other";
        }

        String lastErrorText() {
            return text(View.<MemorySegment>call(() -> (MemorySegment) lastError.invoke()));
        }

        /**
         * A colour's text as r, g, b in 0..1 -- {@code "#rgb"}, {@code "#rrggbb"} (the {@code #}
         * optional) or one of the 148 CSS colour names, any case -- read by the library's own
         * {@code cadaclysm_view_parse_colour} (Python's {@code _colour}), so every wrapper takes the
         * same forms; null stays null. A ViewException with the library's message for text that
         * is no colour. Needs no view.
         */
        public float[] colour(String text) {
            if (text == null) return null;
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment t = arena.allocateFrom(text), out = arena.allocate(ValueLayout.JAVA_FLOAT, 3);
                boolean ok = View.<Boolean>call(() -> (boolean) parseColour.invoke(t, out));
                if (!ok) {
                    String why = lastErrorText();
                    throw new ViewException(why.isEmpty() ? "colour '" + text + "'" : why);
                }
                return out.toArray(ValueLayout.JAVA_FLOAT);
            }
        }

        /** A TTF/OTF font for every view of this library; its id (0 is the bundled font, never returned). */
        public int loadFont(byte[] bytes) {
            if (bytes == null) throw new ViewException("loadFont: font bytes, not null");
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment b = arena.allocateFrom(ValueLayout.JAVA_BYTE, bytes);
                long length = bytes.length;
                int id = View.<Integer>call(() -> (int) loadFont.invoke(b, length));
                if (id == 0) throw failure("loadFont");
                return id;
            }
        }

        /** The library's own reason, bare (Python's _error); {@code what} names the call for the reader of the code only. */
        ViewException failure(String what) {
            return new ViewException(reason(lastErrorText()));
        }
    }

    private static Library current;

    private static String fileName(String base) {
        String os = System.getProperty("os.name", "").toLowerCase();
        return os.contains("win") ? base + ".dll" : os.contains("mac") ? "lib" + base + ".dylib" : "lib" + base + ".so";
    }

    /** {@code variable} (a file or a directory), then beside this class, then lib/ and target/{release,debug} above it. */
    static Path find(String base, String variable) {
        Path start = Cad.Loader.codeLocation();
        return find(base, variable, System.getenv(variable), start == null || Files.isDirectory(start) ? start : start.getParent());
    }

    /** {@link #find(String, String)} with the variable's value and this class's folder given (tests). */
    static Path find(String base, String variable, String override, Path here) {
        String name = fileName(base);
        boolean terminal = base.endsWith("_terminal");
        if (override != null && !override.isEmpty()) {
            Path candidate = Path.of(override);
            boolean directory = Files.isDirectory(candidate);
            if (directory) candidate = candidate.resolve(name);
            if (Files.exists(candidate)) return candidate;
            // Python's words: the terminal's variable also says which file a directory lacks.
            throw new ViewException(variable + "=" + override + " names nothing that exists"
                + (terminal && directory ? " (no " + name + " in that directory)" : ""));
        }
        List<Path> ancestors = new ArrayList<>();
        for (Path at = here; at != null; at = at.getParent()) ancestors.add(at);
        List<Path> searched = new ArrayList<>();
        if (here != null) searched.add(here.resolve(name));
        for (Path at : ancestors) searched.add(at.resolve("lib").resolve(name));
        for (Path at : ancestors) {
            searched.add(at.resolve("target").resolve("release").resolve(name));
            searched.add(at.resolve("target").resolve("debug").resolve(name));
        }
        for (Path candidate : searched) if (Files.exists(candidate)) return candidate;
        String where = String.join(", ", searched.stream().map(Path::toString).toList());
        ViewException missing = new ViewException(terminal
            ? "no view library: the terminal library was not found (searched: " + where + ") "
                + "-- reinstall cadaclysm, set CADACLYSM_TERMINAL_LIBRARY to the library, or set CADACLYSM_VIEW"
            : "no view library: " + name + " was not found (searched: " + where + ") "
                + "-- reinstall cadaclysm, set " + variable + " to it, or View.useTerminal()");
        missing.searched = where;   // not found by the search: the default may fall back
        throw missing;
    }

    /**
     * The default library's path, when nothing was chosen and CADACLYSM_VIEW is unset: on Windows the GPU
     * window library where it is found, else the terminal; elsewhere the terminal, else the GPU window
     * library. Only a library the search did not find falls back: CADACLYSM_VIEW_LIBRARY or
     * CADACLYSM_TERMINAL_LIBRARY naming nothing is its own error. {@code windows} and {@code find}
     * ("terminal" or "wgpu" to its path) stand in for the platform and {@link #find(String, String)} (tests).
     */
    static Path findDefault(boolean windows, java.util.function.Function<String, Path> find) {
        List<String> searched = new ArrayList<>();
        for (String which : windows ? List.of("wgpu", "terminal") : List.of("terminal", "wgpu")) {
            try {
                return find.apply(which);
            } catch (ViewException e) {
                if (e.searched == null) throw e;
                searched.add(e.searched);
            }
        }
        throw new ViewException("no view library: neither " + fileName("cadaclysm" + "_view")
            + " nor the terminal library was found (searched: " + String.join("; ", searched) + ") "
            + "-- reinstall cadaclysm, set CADACLYSM_VIEW_LIBRARY or CADACLYSM_TERMINAL_LIBRARY to a library, "
            + "or set CADACLYSM_VIEW");
    }

    private static Path findDefault() {
        return findDefault(System.getProperty("os.name", "").toLowerCase().contains("win"), which -> "wgpu".equals(which)
            ? find("cadaclysm" + "_view", "CADACLYSM_VIEW_LIBRARY") : find("cadaclysm" + "_terminal", "CADACLYSM_TERMINAL_LIBRARY"));
    }

    /** Draw with the terminal library (the default off Windows) from now on. */
    public static synchronized Library useTerminal() {
        return current = new Library(find("cadaclysm" + "_terminal", "CADACLYSM_TERMINAL_LIBRARY"));
    }

    /** Draw with the GPU window library, cadaclysm_view, from now on. */
    public static synchronized Library useWgpu() {
        return current = new Library(find("cadaclysm" + "_view", "CADACLYSM_VIEW_LIBRARY"));
    }

    /**
     * A TTF/OTF font for every view of the library in use; its id for {@link TextOptions#font} (0 is the bundled font).
     * Choose the library first ({@link #useWgpu}, {@link #useTerminal}, {@link #use}): a font id belongs to the library
     * that loaded it, and means nothing -- or another font -- to a library chosen afterwards.
     */
    public static int loadFont(byte[] bytes) {
        if (bytes == null) throw new ViewException("loadFont: font bytes, not null");
        return current().loadFont(bytes);
    }

    /** {@link #loadFont(byte[])} from a file; a file that cannot be read is a ViewException naming it and why. */
    public static int loadFont(Path path) {
        if (path == null) throw new ViewException("loadFont: a font path, not null");
        byte[] bytes;
        try {
            bytes = Files.readAllBytes(path);
        } catch (IOException | SecurityException e) {
            String detail = e.getMessage();
            String why = e.getClass().getSimpleName() + (detail == null || detail.equals(path.toString()) ? "" : ": " + detail);
            throw new ViewException(path + ": the font could not be read (" + why + ")");
        }
        return loadFont(bytes);
    }

    /** Draw with the view library at {@code path} from now on. */
    public static synchronized Library use(String path) {
        return current = new Library(Path.of(path));
    }

    /**
     * The library in use: the last use*(), else CADACLYSM_VIEW (terminal, wgpu or a path), else on Windows the GPU
     * window library where it is found, else the terminal; elsewhere the terminal, else the GPU window library.
     */
    public static synchronized Library current() {
        if (current != null) return current;
        String chosen = System.getenv("CADACLYSM_VIEW");
        if ("wgpu".equals(chosen)) return useWgpu();
        if ("terminal".equals(chosen)) return useTerminal();
        if (chosen == null || chosen.isEmpty()) return current = new Library(findDefault());
        return use(chosen);
    }

    // ---- the plain records the calls take and give ------------------------------------

    /** Own-window and offscreen options. */
    public static final class Options {
        String title;
        int width;
        int height;
        String surfaces = "exact";
        String up = "z";
        int backend;

        public Options title(String value) { title = value; return this; }
        public Options width(int value) { width = value; return this; }
        public Options height(int value) { height = value; return this; }
        public Options surfaces(String value) { surfaces = value; return this; }
        public Options up(String value) { up = value; return this; }
        public Options backend(int value) { backend = value; return this; }
    }

    /**
     * What show() and view() on a solid, scene, node or pose take: Rust's ViewOptions fields.
     * {@code up} null is the scene's own up axis ("z" for a solid); {@code tolerance} null is
     * 0.05 for a solid and refused for a document, which is drawn at the tolerance it was read with.
     */
    public static final class ShowOptions {
        String view = "iso";
        Double azimuth;
        Double elevation;
        Double zoom;
        String up;
        boolean edges = true;
        int width;
        int height;
        String title;
        Double tolerance;
        float[] rgb;
        String rgbText;

        /** front, back, left, right, top, bottom or iso; null is the default, iso (Python's view=None). */
        public ShowOptions view(String value) { view = value == null ? "iso" : value; return this; }
        /** Radians about the up axis from +X (-π/2 looks from -Y, the front), overriding the view's. */
        public ShowOptions azimuth(double value) { azimuth = value; return this; }
        /** Radians above the horizon, overriding the view's. */
        public ShowOptions elevation(double value) { elevation = value; return this; }
        public ShowOptions zoom(double value) { zoom = value; return this; }
        public ShowOptions up(String value) { up = value; return this; }
        public ShowOptions edges(boolean value) { edges = value; return this; }
        public ShowOptions width(int value) { width = value; return this; }
        public ShowOptions height(int value) { height = value; return this; }
        public ShowOptions title(String value) { title = value; return this; }
        public ShowOptions tolerance(double value) { tolerance = value; return this; }
        public ShowOptions rgb(float[] value) { rgb = value; rgbText = null; return this; }
        /** The colour as text: {@code "#rgb"}, {@code "#rrggbb"} or a CSS colour name, read by the view library. */
        public ShowOptions rgb(String value) { rgbText = value; rgb = null; return this; }
    }

    /** showText's options: a white 12 px label, bottom-left on its anchor, by default. */
    public static final class TextOptions {
        /** "label" (pixels, facing the camera) or "world" (model units, in the plane of right and up). */
        public String mode = "label";
        /** The text's height: pixels for a label, model units for world text. */
        public float size = 12f;
        /** The glyphs' colour as text ("#rgb", "#rrggbb", a CSS name); it wins over {@link #colour} when both are set, as
         *  ShowOptions' text colour is read first. */
        public String colourText;
        /** The glyphs' colour, three numbers, used when {@link #colourText} is null; both null is white. */
        public float[] colour;
        /** top-left, top, top-right, left, centre (or center), right, bottom-left, bottom or bottom-right. */
        public String align = "bottom-left";
        /** A label's shift from its anchor in pixels, two numbers; null is none. */
        public float[] offset;
        /** The label's box as text (alpha 1); it wins over {@link #box} (3 or 4 numbers) when both are set; none by default. */
        public String boxText;
        public float[] box;
        /** Pixels between a label's text and the edge of its box. */
        public float padding = 4f;
        /** Drawn over the model instead of hidden by it. */
        public boolean onTop;
        /** 0 is the bundled font; else an id from {@link View#loadFont(byte[])}. */
        public int font;
        /** World text's baseline and up directions, three numbers each; null is +X and +Y. */
        public float[] right;
        public float[] up;
    }

    /**
     * An image laid on an item's faces by {@link View#showDecal(Item, byte[], DecalOptions)} (view ABI 1.40), in the
     * item's own coordinates (before its placement). {@link #projection} "planar" -- straight along right x up onto the
     * faces looking towards it; {@link #centre} the image's centre, {@link #right} its x, {@link #up} its y (made square
     * to right) -- or "cylindrical": wrapped round the axis through centre, {@link #right} the axis (the image's y along
     * it, {@link #axis}) and {@link #up} from the axis towards the image's centre ({@link #towards}). {@link #width} and
     * {@link #height} in model units (cylindrical: the width is the arc length at the surface); a planar {@link #depth}
     * keeps it to the surface within depth / 2 of its plane (0: any). {@link #mode} "overlay" (printed over the faces, by
     * its alpha) or "replace" (in place of the triangles it covers, the image repeating, a texel under half alpha a
     * hole). {@link #repeat}: how often the image repeats across and up. {@link #faces}: the face numbers (as a pick
     * answers) that take it; null, every face.
     */
    public static final class DecalOptions {
        public String projection = "planar";
        public double[] centre = new double[3];
        public double[] right;
        public double[] up;
        public double width;
        public double height;
        public double depth;
        public String mode = "overlay";
        public float[] repeat = {1f, 1f};
        public int[] faces;

        /** Cylindrical: the axis -- {@link #right} by another name. */
        public DecalOptions axis(double... axis) {
            right = axis;
            return this;
        }

        /** Cylindrical: from the axis towards the image's centre -- {@link #up} by another name. */
        public DecalOptions towards(double... towards) {
            up = towards;
            return this;
        }
    }

    /**
     * How {@link View#showFeMesh(float[], int[], String, FeMeshOptions)} draws a finite-element mesh (view ABI 1.45):
     * {@link #kinds} one kind an element for a mesh of mixed kinds (null: every element the call's kind);
     * {@link #values} one a node (the colour smooth between nodes) or {@link #elementValues} one an element (each
     * element flat), not both -- neither, the default colour; NaN draws grey. {@link #ramp} "rainbow", "viridis",
     * "grey" or "cool-warm"; {@link #range} the values at the ramp's start and end, the smaller first (null: the
     * values' own); {@link #edges} each outer face's own edges drawn. {@link #displacements} three floats a node (null:
     * none): the mesh drawn deformed (OCCT's MeshVS_DeformedDataSource), each node moved by its displacement times
     * {@link #deformScale} (0: the largest displacement a tenth of the nodes' bounding box diagonal; not negative).
     * {@link #bands} (0: smooth; up to 256): banded contours, the range cut into that many even bands, each face split
     * where a band ends and each piece flat in its band's middle colour.
     */
    public static final class FeMeshOptions {
        public String[] kinds;
        public float[] values;
        public float[] elementValues;
        public String ramp = "rainbow";
        public float[] range;
        public boolean edges;
        public float[] displacements;
        public float deformScale;
        public int bands;
    }

    /**
     * How {@link View#showFeVectors(float[], float[], FeVectorsOptions)} draws its arrows (view ABI 1.45): {@link #ramp}
     * "rainbow", "viridis", "grey" or "cool-warm" over {@link #range}, the magnitudes at the ramp's start and end, the
     * smaller first (null: the magnitudes' own) -- or every arrow in {@link #colour} (three numbers in 0..1) or
     * {@link #colourName} ({@code "#rgb"}, {@code "#rrggbb"} or a CSS colour name), not both; {@link #scale} model
     * units an arrow is long a unit of magnitude (0: the longest arrow a tenth of the points' bounding box diagonal).
     */
    public static final class FeVectorsOptions {
        public String ramp = "rainbow";
        public float[] colour;
        public String colourName;
        public float scale;
        public float[] range;
    }

    /**
     * How {@link View#showColourScale(float[], Anchor, float, float, ColourScaleOptions)} draws a ramp's legend (view
     * ABI 1.45): {@link #ramp}, {@link #title} over the bar (null: none), {@link #labels} values beside it (2 to 64;
     * 0: 5, or a value at each step's end with {@link #bands}), {@link #bar} its width and height and
     * {@link #textSize} the text's height in pixels, {@link #order} as an overlay's; {@link #bands} the bar drawn in
     * that many even steps (up to 256), as a banded {@link View#showFeMesh}'s (0: smooth).
     */
    public static final class ColourScaleOptions {
        public String ramp = "rainbow";
        public String title;
        public int labels;
        public float[] bar = {18f, 200f};
        public float textSize = 12f;
        public int order;
        public int bands;
    }

    /** A host's window: a {@code WINDOW_*} kind, the handle, an Xlib/XCB id, the display, its size in physical pixels. */
    public record Window(int kind, long window, long windowId, long display, int width, int height) {
    }

    /**
     * One forwarded event: type is pointer_down, pointer_move, pointer_up, pointer_cancel,
     * wheel or key; pointer is mouse, touch or pen (null: mouse); timeMs 0 means now.
     */
    public record Event(String type, float x, float y, int button, boolean shift, int pointerId, String pointer,
                        float wheelY, String key, boolean keyDown, double timeMs) {
    }

    /**
     * One viewport: rect is x, y, w, h in physical pixels, the matrices column-major, grid none, top, front or right;
     * layerMask the user layers drawn in it, bit n for layer n ({@link Item#userLayer}), -1 (every layer) unless given.
     */
    public record Viewport(int[] rect, float[] view, float[] projection, float[] eye, String grid, int layerMask) {
        /** Every user layer. */
        public Viewport(int[] rect, float[] view, float[] projection, float[] eye, String grid) {
            this(rect, view, projection, eye, grid, -1);
        }
    }

    /** A CAM tool: {@code shape} is flat, ball, drill, vbit or bullnose; the flute length, a V-bit's included angle (radians) and a bull-nose's corner radius are 0 where they mean nothing. */
    public record MachiningTool(int number, String shape, double diameter, double fluteLength, double angle, double cornerRadius) {
    }

    /** One program of a job: the tool that runs it and its G-code. */
    public record MachiningProgram(MachiningTool tool, String gcode) {
    }

    /** The finished part, for colouring by deviation: x y z floats a vertex, three indices a triangle. */
    public record MachiningPart(float[] positions, int[] indices) {
    }

    /** The library's own defaults for any null. {@code skin}, once given, is used even at 0. */
    public record MachiningOptions(Double cell, Double tolerance, Double skin, Double rapidRate) {
    }

    /**
     * What a view has drawn ({@link #stats()}, 1.25): the frames drawn so far -- each frame drawn to the
     * window, and each {@link #image()} rendered; a pump or draw that owes nothing adds none -- and the
     * last frame's CPU time, GPU time (-1 where it cannot be measured), triangles and draw calls.
     */
    public record Stats(long framesDrawn, float lastFrameMs, float lastGpuMs, long triangles, int drawCalls) {
    }

    /**
     * One input event a view's own window handled (view ABI 1.26, {@link #nextEvent()} and {@link #run(Predicate)}):
     * the window still orbits, zooms and closes by itself -- events report, they do not intercept. Match on the
     * record: {@link PointerEvent}, {@link WheelEvent}, {@link KeyEvent}, {@link ResizeEvent}, {@link PickEvent},
     * {@link SnapEvent}, {@link CloseEvent}, {@link TimelineEvent}. {@code timeMs} is the library's own clock (only differences mean
     * anything); {@code dropped}, how many events a full queue (1024) dropped just before this one, the oldest
     * pointer moves first.
     */
    public sealed interface InputEvent permits PointerEvent, WheelEvent, KeyEvent, ResizeEvent, PickEvent, SnapEvent, CloseEvent, TimelineEvent {
        double timeMs();

        int dropped();
    }

    /**
     * A button went down, the pointer moved or a button went up: {@code type} "down", "move" or "up"; x, y in
     * physical pixels; {@code button} 0 left, 1 middle, 2 right (0 for a move); the modifiers held;
     * {@code pointer} "mouse", "touch" or "pen", and the touch's {@code pointerId}.
     */
    public record PointerEvent(String type, float x, float y, int button, boolean shift, boolean ctrl, boolean alt, boolean meta,
                               String pointer, int pointerId, double timeMs, int dropped) implements InputEvent {
    }

    /** The wheel turned at x, y: {@code wheelY} a DOM deltaY, negative forward (about 100 a notch); the modifiers held. */
    public record WheelEvent(float x, float y, float wheelY, boolean shift, boolean ctrl, boolean alt, boolean meta,
                             double timeMs, int dropped) implements InputEvent {
    }

    /**
     * A key went down ({@code down}) or up: {@code key} is its DOM code -- "KeyR", "Digit1", "Space", "Escape",
     * "ArrowUp", "ShiftLeft", "F5" -- every key, the ones the view binds too; {@code repeat} for the system's auto-repeat.
     */
    public record KeyEvent(String key, boolean down, boolean shift, boolean ctrl, boolean alt, boolean meta, boolean repeat,
                           double timeMs, int dropped) implements InputEvent {
    }

    /** The window's drawing area is now width x height physical pixels. */
    public record ResizeEvent(int width, int height, double timeMs, int dropped) implements InputEvent {
    }

    /** A click's pick has landed: what it hit, or null for nothing. {@link View#lastPick()} gets the same answer. */
    public record PickEvent(Pick pick, double timeMs, int dropped) implements InputEvent {
    }

    /**
     * With snapping on, a hover's or click's snap has landed ({@code clicks} 0 for a hover): the snap, or null for
     * none. {@link View#lastSnap()} gets the same answer.
     */
    public record SnapEvent(Snap snap, double timeMs, int dropped) implements InputEvent {
    }

    /**
     * The window closed (Escape, its close button, {@link View#closeWindow()}): the last event, with the camera it
     * closed on, as {@link View#run()} returns it (its pick null).
     */
    public record CloseEvent(Camera camera, double timeMs, int dropped) implements InputEvent {
    }

    /**
     * The timeline's clock moved in a drawn frame (view ABI 1.27: playing, or a seek, play or pause since the last
     * frame), at most one a frame. No fields beyond the stamp; {@link View#time()} reads where the clock is.
     */
    public record TimelineEvent(double timeMs, int dropped) implements InputEvent {
    }

    /**
     * One binding of an animation's target ({@link View#playAnimation}): the target's name, the item and the node
     * of the item it moves (null: the item itself, CADACLYSM_VIEW_ALL_NODES). A solid is one node.
     */
    public record AnimationBinding(String target, int item, Integer node) {
        public AnimationBinding(String target, int item) {
            this(target, item, null);
        }

        public AnimationBinding(String target, Item item) {
            this(target, item.id(), null);
        }

        public AnimationBinding(String target, Item item, int node) {
            this(target, item.id(), node);
        }
    }

    /** {@link Machining#info()}: the move the timeline is at of the job's moves, the height grid and the cycle time. */
    public record MachiningInfo(int moves, int move, int nx, int ny, float cell, float[] min, double cycleTime) {
    }

    /**
     * {@link FeMesh#pick(float[])} (view ABI 1.45): the element whose drawn faces lie nearest the point, that element's
     * node nearest it (both numbered as given), the node where it is drawn (deformed and placed as the item is), and the
     * distance to the faces.
     */
    public record FePick(int element, int node, float[] nodePoint, float distance) {
    }

    /**
     * A pick answer: the item, node and face hit; {@code clicks} 2 for a double click, else 1;
     * {@code point} where the ray met the model (x, y, z, in the coordinates the items were shown
     * in), or null where the library read no depth (a machining stock, the terminal library);
     * {@code overlay} (1.24) true where the item is an overlay: it was over the pixel, so nothing of
     * the scene beneath it was picked ({@code face} is a text overlay's line, else 0);
     * {@code viewportLabel} (1.28) the viewport whose label was under the pixel, else -1 (none);
     * {@code segment} (1.30) a lines item's segment, a curves item's Bezier, a kernel solid's or read scene's kernel
     * edge index -- null for a face, a point, a glyph, a label or an overlay; {@code distancePx}, how far the cursor
     * was from the wire (0 for a face); {@code t} (1.36) the curve parameter at the hit on a {@link #showNurbs} item,
     * else null.
     */
    public record Pick(int item, int node, int face, int clicks, float[] point, boolean overlay, int viewportLabel,
                       Integer segment, float distancePx, Double t) {
        /** A pick of the scene: no overlay, no viewport label, no segment. */
        public Pick(int item, int node, int face, int clicks, float[] point) {
            this(item, node, face, clicks, point, false, -1, null, 0f, null);
        }

        /** A pick with no viewport label and no segment. */
        public Pick(int item, int node, int face, int clicks, float[] point, boolean overlay) {
            this(item, node, face, clicks, point, overlay, -1, null, 0f, null);
        }

        /** A pick with no segment. */
        public Pick(int item, int node, int face, int clicks, float[] point, boolean overlay, int viewportLabel) {
            this(item, node, face, clicks, point, overlay, viewportLabel, null, 0f, null);
        }

        /** A pick with no curve parameter. */
        public Pick(int item, int node, int face, int clicks, float[] point, boolean overlay, int viewportLabel,
                    Integer segment, float distancePx) {
            this(item, node, face, clicks, point, overlay, viewportLabel, segment, distancePx, null);
        }
    }

    /**
     * One thing in a rectangle (view ABI 1.30, {@link View#pickRect}): its item, its kind -- "face" (numbered as a pick
     * numbers it), "node" (an item with no face ranges), "segment" (a lines item's segment or a curves item's Bezier),
     * "edge" (a kernel solid's or read scene's kernel edge index) or "point" (a point's or glyph's index) -- and that index.
     */
    public record RectHit(int item, String kind, int index) {
    }

    /** A guide a snap answer drew (view ABI 1.30): from a trail point or the lock's base to the snapped point, world coordinates. */
    public record SnapGuide(double[] from, double[] to) {
    }

    /**
     * How a clip set's planes combine (view ABI 1.32, {@code CADACLYSM_VIEW_CLIP_*}): INTERSECTION (the default) draws
     * where every plane keeps, CUTAWAY hides only where every plane hides; INHERIT is a viewport's: no set of its own,
     * the view-wide one.
     */
    public enum ClipMode {
        INTERSECTION(0), CUTAWAY(1), INHERIT(2);

        final int code;

        ClipMode(int code) {
            this.code = code;
        }

        /** The header's CADACLYSM_VIEW_CLIP_* value. */
        public int code() {
            return code;
        }

        static ClipMode of(int code) {
            for (ClipMode m : values()) if (m.code == code) return m;
            throw new ViewException("the view library answered clip mode " + code);
        }
    }

    /** A face of the view cube (CADACLYSM_VIEW_CUBE_*, view ABI 1.45): what a pick over the cube answers in {@code face}. */
    public enum CubeFace {
        TOP(1), BOTTOM(2), FRONT(3), BACK(4), RIGHT(5), LEFT(6);

        final int code;

        CubeFace(int code) {
            this.code = code;
        }

        /** The header's CADACLYSM_VIEW_CUBE_* value. */
        public int code() {
            return code;
        }
    }

    public enum Anchor {
        TOP_LEFT(0), TOP(1), TOP_RIGHT(2), LEFT(3), CENTRE(4), RIGHT(5), BOTTOM_LEFT(6), BOTTOM(7), BOTTOM_RIGHT(8);

        final int code;

        Anchor(int code) {
            this.code = code;
        }

        /** The header's CADACLYSM_VIEW_ALIGN_* value. */
        public int code() {
            return code;
        }
    }

    /**
     * How {@link View#showOverlay(Blacksmith.Profile, Anchor, float, float, OverlayStyle)} draws a shape.
     * A profile is a sketch, so it draws as its outline by default. The stroke: {@link #strokeText} or
     * {@link #stroke} where set ("none" for no stroke), else the profile's own colour
     * ({@code Profile.coloured}), else white, {@link #strokeWidth} pixels wide. The fill only where
     * {@link #fillText} or {@link #fill} is set ("none" for no fill): a panel needs one. Fill only is a
     * fill and {@code stroke("none")}; neither a fill nor a stroke is refused.
     */
    public static final class OverlayStyle {
        /** The fill as text ("#rgb", "#rrggbb", a CSS name, or "none"); it wins over {@link #fill}. */
        public String fillText;
        /** The fill as 3 or 4 numbers in 0..1 (alpha 1 where 3). */
        public float[] fill;
        /** The stroke as text ("#rgb", "#rrggbb", a CSS name, or "none"); it wins over {@link #stroke}. */
        public String strokeText;
        /** The stroke as 3 or 4 numbers in 0..1 (alpha 1 where 3). */
        public float[] stroke;
        /** The stroke's width in pixels. */
        public float strokeWidth = 1f;
        /** Lower draws first; equal orders in show order. Shapes, text and images share it. */
        public int order;

        public OverlayStyle fill(String value) { fillText = value; fill = null; return this; }
        public OverlayStyle fill(float[] value) { fill = value; fillText = null; return this; }
        public OverlayStyle stroke(String value) { strokeText = value; stroke = null; return this; }
        public OverlayStyle stroke(float[] value) { stroke = value; strokeText = null; return this; }
        public OverlayStyle strokeWidth(float value) { strokeWidth = value; return this; }
        public OverlayStyle order(int value) { order = value; return this; }
    }

    /** A CadaclysmViewPick as the answer: null for no item; the point only where has_point is set (Python's _pick_dict). */
    static Pick pickOf(MemorySegment raw) {
        return pickOf(raw, raw.get(ValueLayout.JAVA_INT, off(PICK, "viewport_label")), raw.get(ValueLayout.JAVA_INT, off(PICK, "segment")),
                raw.get(ValueLayout.JAVA_FLOAT, off(PICK, "distance_px")), tOf(raw, off(PICK, "has_t"), off(PICK, "t")));
    }

    /** The curve parameter a pick carries: {@code t} where the {@code has_t} flag at {@code hasAt} is set, else null. */
    static Double tOf(MemorySegment raw, long hasAt, long tAt) {
        return raw.get(ValueLayout.JAVA_INT, hasAt) != 0 ? raw.get(ValueLayout.JAVA_DOUBLE, tAt) : null;
    }

    /**
     * As {@link #pickOf(MemorySegment)} for a pick whose label, segment and distance lie elsewhere (the event's 40-byte
     * pick: its tail carries them).
     */
    static Pick pickOf(MemorySegment raw, int viewportLabel, int segment, float distancePx, Double t) {
        return raw.get(ValueLayout.JAVA_INT, off(PICK, "item")) == 0 && viewportLabel < 0 ? null
                : answerOf(raw, viewportLabel, segment, distancePx, t);
    }

    /** A CadaclysmViewPick as it was answered, item 0 (nothing hit) included. */
    static Pick answerOf(MemorySegment raw) {
        return answerOf(raw, raw.get(ValueLayout.JAVA_INT, off(PICK, "viewport_label")), raw.get(ValueLayout.JAVA_INT, off(PICK, "segment")),
                raw.get(ValueLayout.JAVA_FLOAT, off(PICK, "distance_px")), tOf(raw, off(PICK, "has_t"), off(PICK, "t")));
    }

    static Pick answerOf(MemorySegment raw, int viewportLabel, int segment, float distancePx, Double t) {
        float[] point = raw.get(ValueLayout.JAVA_INT, off(PICK, "has_point")) != 0
                ? raw.asSlice(off(PICK, "point"), 12).toArray(ValueLayout.JAVA_FLOAT) : null;
        return new Pick(raw.get(ValueLayout.JAVA_INT, off(PICK, "item")), raw.get(ValueLayout.JAVA_INT, off(PICK, "node")),
                raw.get(ValueLayout.JAVA_INT, off(PICK, "face")), raw.get(ValueLayout.JAVA_INT, off(PICK, "clicks")), point,
                raw.get(ValueLayout.JAVA_INT, off(PICK, "overlay")) != 0, viewportLabel, segment == SNAP_NO_EDGE ? null : segment,
                distancePx, t);
    }

    /**
     * A snap answer (1.22): its {@code kind} ("vertex", "midpoint", "centre", "quadrant", "edge", "face",
     * "grid" or "plane"; "none" from {@link #lastSnap()} for a snap that found nothing), the {@code point}
     * snapped to, in the coordinates the items were shown in, the item, node and face it lies on (0 for a
     * grid or plane snap), its {@code edge} (null for a face, grid or plane snap), the edge's unit
     * {@code tangent} there, a circular edge's unit {@code axis} and {@code radius} (centre and quadrant),
     * how many pixels the cursor was from it, and {@code clicks}: 0 for {@link #snap(int, int, int)} and a
     * hover, 1 for a click's snap, 2 for a double click's. 1.30: the kinds "end", "intersection", "point" and
     * "alignment" too; {@code edge} is a lines item's segment, a curves item's Bezier or a kernel solid's kernel edge
     * index; {@code label}, the point's label for a "point" snap, else the kind's name; {@code lockedAngle}, the angle
     * in radians (0..2π) where the lock ({@link #setSnapBase}) turned the point, else null; and {@code guides}, the 0-2 guides
     * drawn (an alignment's, or the lock's ray).
     */
    public record Snap(String kind, double[] point, int item, int node, int face, Integer edge, float[] tangent,
                       float[] axis, double radius, float distancePx, int clicks, String label, Float lockedAngle,
                       List<SnapGuide> guides) {
    }

    /** A CadaclysmViewSnap as the answer: null for kind 0 (nothing snapped) (Python's _snap_dict). */
    static Snap snapOf(MemorySegment raw) {
        return raw.get(ValueLayout.JAVA_INT, off(SNAP, "kind")) == 0 ? null : snapAnswerOf(raw);
    }

    /** A CadaclysmViewSnap as it was answered, kind 0 ("none": nothing snapped) included; edge null where it is on none. */
    static Snap snapAnswerOf(MemorySegment raw) {
        return snapAnswerOf(raw, raw.asSlice(off(SNAP, "label"), 32), raw.get(ValueLayout.JAVA_INT, off(SNAP, "locked")),
                raw.get(ValueLayout.JAVA_FLOAT, off(SNAP, "locked_angle")), raw.get(ValueLayout.JAVA_INT, off(SNAP, "guide_count")),
                raw.asSlice(off(SNAP, "guides"), 96));
    }

    /** An input event's snap: the frozen 1.22 fields, and the 1.30 ones from the event's own tail; null for kind 0. */
    static Snap eventSnapOf(MemorySegment event) {
        MemorySegment raw = event.asSlice(off(INPUT_EVENT, "snap"), EVENT_SNAP.byteSize());
        if (raw.get(ValueLayout.JAVA_INT, off(EVENT_SNAP, "kind")) == 0) return null;
        return snapAnswerOf(raw, event.asSlice(off(INPUT_EVENT, "snap_label"), 32), event.get(ValueLayout.JAVA_INT, off(INPUT_EVENT, "snap_locked")),
                event.get(ValueLayout.JAVA_FLOAT, off(INPUT_EVENT, "snap_locked_angle")),
                event.get(ValueLayout.JAVA_INT, off(INPUT_EVENT, "snap_guide_count")), event.asSlice(off(INPUT_EVENT, "snap_guides"), 96));
    }

    /** The 1.22 fields read from {@code raw} (a snap or an event's frozen snap), the 1.30 ones as given. */
    static Snap snapAnswerOf(MemorySegment raw, MemorySegment label, int locked, float lockedAngle, int guideCount, MemorySegment guides) {
        int kind = raw.get(ValueLayout.JAVA_INT, off(EVENT_SNAP, "kind")), edge = raw.get(ValueLayout.JAVA_INT, off(EVENT_SNAP, "edge"));
        String name = kind == 0 ? "none" : SNAP_KINDS.entrySet().stream()
                .filter(e -> e.getValue() == kind && !"all".equals(e.getKey()) && !"default".equals(e.getKey()))
                .map(Map.Entry::getKey).findFirst().orElse(Integer.toString(kind));
        byte[] text = label.toArray(ValueLayout.JAVA_BYTE);
        int n = 0;
        while (n < text.length && text[n] != 0) n++;
        double[] g = guides.toArray(ValueLayout.JAVA_DOUBLE);
        List<SnapGuide> drawn = new ArrayList<>();
        for (int k = 0; k < Math.min(Integer.toUnsignedLong(guideCount), 2L); k++) {
            drawn.add(new SnapGuide(java.util.Arrays.copyOfRange(g, 6 * k, 6 * k + 3), java.util.Arrays.copyOfRange(g, 6 * k + 3, 6 * k + 6)));
        }
        return new Snap(name, raw.asSlice(off(EVENT_SNAP, "point"), 24).toArray(ValueLayout.JAVA_DOUBLE),
                raw.get(ValueLayout.JAVA_INT, off(EVENT_SNAP, "item")), raw.get(ValueLayout.JAVA_INT, off(EVENT_SNAP, "node")),
                raw.get(ValueLayout.JAVA_INT, off(EVENT_SNAP, "face")), edge == SNAP_NO_EDGE ? null : edge,
                raw.asSlice(off(EVENT_SNAP, "tangent"), 12).toArray(ValueLayout.JAVA_FLOAT),
                raw.asSlice(off(EVENT_SNAP, "axis"), 12).toArray(ValueLayout.JAVA_FLOAT),
                raw.get(ValueLayout.JAVA_DOUBLE, off(EVENT_SNAP, "radius")), raw.get(ValueLayout.JAVA_FLOAT, off(EVENT_SNAP, "distance_px")),
                raw.get(ValueLayout.JAVA_INT, off(EVENT_SNAP, "clicks")), new String(text, 0, n, java.nio.charset.StandardCharsets.UTF_8),
                locked != 0 ? lockedAngle : null, List.copyOf(drawn));
    }

    /**
     * Why the library at {@code path}, answering {@code version} from cadaclysm_view_abi_version,
     * is refused -- null when this wrapper takes it (1.30 or a later 1.x).
     */
    static String abiRefusal(String path, int version) {
        int major = version >>> 16, minor = version & 0xFFFF;
        if (major == ABI_MAJOR && minor >= ABI_MINOR) return null;
        return path + ": view ABI " + major + "." + minor + ", this wrapper needs " + ABI_MAJOR + "." + ABI_MINOR
                + " or a later " + ABI_MAJOR + ".x";
    }

    public record Camera(float[] eye, float[] target, float[] up, boolean orthographic, double azimuth,
                         double elevation, Pick pick) {
    }

    /** RGBA8, rows from the top. */
    public record Image(int width, int height, byte[] rgba) {
    }

    // ---- checks on what is handed to C ---------------------------------------------------

    /** A ramp's CADACLYSM_VIEW_RAMP_* code by name ({@link #RAMPS}; "cool_warm" read as "cool-warm"). */
    static int rampOf(String ramp, String what) {
        return named(RAMPS, ramp == null ? null : ramp.replace('_', '-'), what + ": ramp");
    }

    /** {@link #rampColour(float, float, float, String)} on the rainbow ramp. */
    public static float[] rampColour(float value, float low, float high) {
        return rampColour(value, low, high, "rainbow");
    }

    /**
     * The colour (r, g, b in 0..1) {@code value} takes on {@code ramp} ("rainbow", "viridis", "grey", "cool-warm") from
     * {@code low}, the ramp's start, to {@code high}, its end (view ABI 1.45) -- what {@link #showFeMesh} paints a node
     * of that value. Past the range clamped, NaN grey, {@code low == high} the ramp's middle. No view needed: the library
     * in use answers. An unknown ramp, or a range not finite or reversed, is refused.
     */
    public static float[] rampColour(float value, float low, float high, String ramp) {
        int code = rampOf(ramp, "rampColour");
        Library lib = current();
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment out = arena.allocate(ValueLayout.JAVA_FLOAT, 3);
            boolean done = View.<Boolean>call(() -> (boolean) lib.rampColour.invoke(code, low, high, value, out));
            if (!done) throw lib.failure("rampColour");
            return out.toArray(ValueLayout.JAVA_FLOAT);
        }
    }

    static int named(Map<String, Integer> table, String value, String what) {
        Integer found = value == null ? null : table.get(value);
        if (found == null) {
            throw new ViewException(what + " " + (value == null ? "null" : "\"" + value + "\"") + ": one of "
                    + new java.util.TreeSet<>(table.keySet()));
        }
        return found;
    }

    /** Exactly {@code n} numbers, or null: C reads that many. */
    static float[] exact(float[] values, int n, String what) {
        if (values != null && values.length != n) throw new ViewException(what + ": " + n + " numbers, not " + values.length);
        return values;
    }

    static int[] exact(int[] values, int n, String what) {
        if (values != null && values.length != n) throw new ViewException(what + ": " + n + " numbers, not " + values.length);
        return values;
    }

    static double[] exact(double[] values, int n, String what) {
        if (values != null && values.length != n) throw new ViewException(what + ": " + n + " numbers, not " + values.length);
        return values;
    }

    /** Colour text as four floats, alpha 1 (text carries none); null stays null. */
    static float[] rgba(Library lib, String text) {
        float[] c = lib.colour(text);
        return c == null ? null : new float[]{c[0], c[1], c[2], 1};
    }

    /** Three or four numbers as four floats (alpha 1 where only three were given); null stays null. */
    static float[] rgba(float[] values, String what) {
        if (values == null) return null;
        if (values.length != 3 && values.length != 4) throw new ViewException(what + ": 3 or 4 numbers, not " + values.length);
        return new float[]{values[0], values[1], values[2], values.length > 3 ? values[3] : 1};
    }

    /** A whole number of {@code unit}-float records: segments, curves. */
    static float[] records(float[] values, int unit, String what, String noun) {
        if (values.length % unit != 0) throw new ViewException(what + ": " + unit + " numbers a " + noun + ", not " + values.length);
        return values;
    }

    /** width x height x 4 bytes in long arithmetic: a size nobody can allocate is the wrapper's error. */
    static long pixelBytes(long width, long height, String what) {
        if (width < 0 || height < 0) throw new ViewException(what + ": a size of " + width + " x " + height + " pixels");
        try {
            return Math.multiplyExact(Math.multiplyExact(width, height), 4L);
        } catch (ArithmeticException e) {
            throw new ViewException(what + ": " + width + " x " + height + " pixels is too large");
        }
    }

    // ---- the view -------------------------------------------------------------------

    /** The cleaner, made on first use: Cad.Scene.close() reaches release without starting its thread. */
    private static final class Cleaning {
        static final Cleaner CLEANER = Cleaner.create();
    }

    private static final List<View> OPEN_VIEWS = new ArrayList<>();
    /** Every live view, weakly: release walks it when a scene closes. */
    private static final Map<View, Boolean> LIVE = Collections.synchronizedMap(new WeakHashMap<>());

    /** The pointer and the call that frees it: what the cleaner runs, never the View itself. */
    private static final class Handle implements Runnable {
        private final MethodHandle destroy;
        long address;
        /** The arena of every scene an item shows, one per item: held here, by what the cleaner
         *  runs, so a scene dropped with its view stays open until the view is destroyed --
         *  the order cadaclysm_view.h requires. */
        final List<Object> scenes = Collections.synchronizedList(new ArrayList<>());

        Handle(MethodHandle destroy, MemorySegment raw) {
            this.destroy = destroy;
            this.address = raw.address();
        }

        @Override
        public void run() {
            long a = address;
            address = 0;
            if (a == 0) return;
            MemorySegment p = MemorySegment.ofAddress(a);
            call(() -> {
                destroy.invoke(p);
                return null;
            });
            scenes.clear();
        }
    }

    private final Library lib;
    private final Handle handle;
    private final Cleaner.Cleanable cleanable;
    private final boolean own;
    private final boolean yUp;
    private boolean windowClosed;
    private boolean drawn;
    private final Thread thread = Thread.currentThread();
    final Map<Integer, Item> items = new LinkedHashMap<>();

    /** A window of the library's own. */
    public View(Options options) {
        this(options, null, false, options.width, options.height);
    }

    public View() {
        this(new Options());
    }

    /** A view with no window and no display. */
    public static View offscreen(int width, int height, Options options) {
        return new View(options, null, true, width, height);
    }

    public static View offscreen(int width, int height) {
        return offscreen(width, height, new Options());
    }

    /** A view drawing into a host's window; the host forwards input and resizes and calls draw. */
    public static View inWindow(Window window, Options options) {
        if (window.width() <= 0 || window.height() <= 0) {
            throw new ViewException("a host's window needs width and height: its client size in physical pixels");
        }
        if (window.kind() < WINDOW_WIN32 || window.kind() > WINDOW_KMS) {
            throw new ViewException("kind " + window.kind() + ": one of WINDOW_WIN32 .. WINDOW_KMS (1 to 6)");
        }
        if (window.kind() >= WINDOW_XLIB && window.kind() <= WINDOW_WAYLAND && window.display() == 0) {
            throw new ViewException("kind " + window.kind() + " needs display (the Display*, xcb_connection_t* or wl_display*)");
        }
        return new View(options, window, false, window.width(), window.height());
    }

    private View(Options o, Window window, boolean offscreen, int w, int h) {
        String up = o.up == null ? "z" : o.up.toLowerCase();
        if (!up.equals("y") && !up.equals("z")) throw new ViewException("up \"" + o.up + "\": 'y' or 'z'");
        int surfaces = named(SURFACES, o.surfaces, "surfaces");
        if (w < 0 || h < 0) {
            throw new ViewException("width=" + w + ", height=" + h + ": a size is pixels, 0 or more (0 = the library decides)");
        }
        lib = current();
        yUp = up.equals("y");
        MemorySegment raw;
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment opts = arena.allocate(OPTIONS);
            opts.set(ValueLayout.JAVA_INT, off(OPTIONS, "size"), (int) OPTIONS.byteSize());
            opts.set(ValueLayout.JAVA_INT, off(OPTIONS, "surfaces"), surfaces);
            opts.set(ValueLayout.JAVA_INT, off(OPTIONS, "backend"), o.backend);
            opts.set(ValueLayout.JAVA_INT, off(OPTIONS, "y_up"), yUp ? 1 : 0);
            opts.set(ValueLayout.ADDRESS, off(OPTIONS, "title"), o.title == null ? MemorySegment.NULL : arena.allocateFrom(o.title));
            opts.set(ValueLayout.JAVA_INT, off(OPTIONS, "width"), w);
            opts.set(ValueLayout.JAVA_INT, off(OPTIONS, "height"), h);
            opts.set(ValueLayout.JAVA_INT, off(OPTIONS, "offscreen"), offscreen ? 1 : 0);
            MemorySegment win = MemorySegment.NULL;
            if (window != null) {
                win = arena.allocate(WINDOW);
                win.set(ValueLayout.JAVA_INT, off(WINDOW, "size"), (int) WINDOW.byteSize());
                win.set(ValueLayout.JAVA_INT, off(WINDOW, "kind"), window.kind());
                win.set(ValueLayout.ADDRESS, off(WINDOW, "window"), MemorySegment.ofAddress(window.window()));
                win.set(ValueLayout.JAVA_LONG, off(WINDOW, "window_id"), window.windowId());
                win.set(ValueLayout.ADDRESS, off(WINDOW, "display"), MemorySegment.ofAddress(window.display()));
                win.set(ValueLayout.JAVA_INT, off(WINDOW, "width"), window.width());
                win.set(ValueLayout.JAVA_INT, off(WINDOW, "height"), window.height());
            }
            final MemorySegment winArg = win;
            raw = call(() -> (MemorySegment) lib.create.invoke(winArg, opts));
        }
        if (raw.address() == 0) {
            String why = lib.lastErrorText();
            if (why.isEmpty()) why = "the view library failed";
            if (why.contains("no display")) why += " -- draw without a display with View.offscreen(width, height), or the terminal (View.useTerminal())";
            throw new ViewException(why);
        }
        handle = new Handle(lib.destroy, raw);
        cleanable = Cleaning.CLEANER.register(this, handle);
        own = window == null && !offscreen;
        LIVE.put(this, Boolean.TRUE);
        if (own && "wgpu".equals(lib.kind())) {
            synchronized (View.class) {
                OPEN_VIEWS.add(this);
            }
        }
    }

    /** The live pointer for the C call {@code call}, refusing another thread's, a closed view and a closed window. */
    MemorySegment live(String call) {
        if (Thread.currentThread() != thread) throw new ViewException(call + ": a view belongs to the thread that made it");
        if (handle.address == 0) throw new ViewException(call + ": the view is closed");
        if (windowClosed) throw new ViewException(call + ": the window is closed");
        return MemorySegment.ofAddress(handle.address);
    }

    private static String c(String call) {
        return "cadaclysm_view_" + call;
    }

    private void ok(boolean done, String what) {
        if (!done) throw lib.failure(what);
    }

    /** A call with no result: a refusal is the library's last error (Python's _void). */
    private void voidCall(String call, MethodHandle target, Object... args) {
        MemorySegment p = live(c(call));
        Object[] all = new Object[args.length + 1];
        all[0] = p;
        System.arraycopy(args, 0, all, 1, args.length);
        call(() -> target.invokeWithArguments(all));
        String why = lib.lastErrorText();
        if (!why.isEmpty()) throw new ViewException(why);
    }

    private Item item(int id, Object shown, String what) {
        if (id == 0) throw lib.failure(what);
        Item item = new Item(this, id, shown);
        items.put(id, item);
        Cad.Scene scene = sceneOf(shown);
        if (scene != null) handle.scenes.add(scene.lifetime());
        return item;
    }

    public boolean closed() {
        return handle.address == 0 || windowClosed;
    }

    // -- showing

    /** A Blacksmith.Solid, a Blacksmith.Profile, a Cad.Scene or a Cad.Node, by handle. */
    public Item show(Object obj) {
        return show(obj, (float[]) null, 0.05);
    }

    /** {@link #show(Object, float[], double)} with the colour as text ({@code "#rgb"}, {@code "#rrggbb"}, a CSS name). */
    public Item show(Object obj, String rgb, double tolerance) {
        return show(obj, lib.colour(rgb), tolerance);
    }

    public Item show(Object obj, float[] rgb, double tolerance) {
        if (obj instanceof Blacksmith.Solid solid) return showSolid(solid, tolerance, rgb);
        if (obj instanceof Blacksmith.Profile profile) return showProfiles(profile, rgb);
        if (obj instanceof Blacksmith.NurbsCurve curve) return showNurbs(curve, rgb);
        if (obj instanceof java.util.List<?> list && !list.isEmpty() && list.stream().allMatch(e -> e instanceof Blacksmith.NurbsCurve)) {
            @SuppressWarnings("unchecked") java.util.List<Blacksmith.NurbsCurve> curves = (java.util.List<Blacksmith.NurbsCurve>) list;
            return showNurbs(curves, rgb);
        }
        if (obj instanceof Cad.Scene scene) return showScene(scene);
        if (obj instanceof Cad.Node node) return showNode(node);
        throw new ViewException("show: a Blacksmith.Solid, Blacksmith.Profile, Blacksmith.NurbsCurve, Cad.Scene or Cad.Node, not " + obj);
    }

    public Item showSolid(Blacksmith.Solid solid) {
        return showSolid(solid, 0.05, (float[]) null);
    }

    /** {@link #showSolid(Blacksmith.Solid, double, float[])} with the colour as text. */
    public Item showSolid(Blacksmith.Solid solid, double tolerance, String rgb) {
        return showSolid(solid, tolerance, lib.colour(rgb));
    }

    public Item showSolid(Blacksmith.Solid solid, double tolerance, float[] rgb) {
        return showSolid(solid, tolerance, rgb, null, null, null);
    }

    /** {@link #showSolid(Blacksmith.Solid, double, float[], String, Float, int[])} with the colour as text. */
    public Item showSolid(Blacksmith.Solid solid, double tolerance, String rgb, String material, Float opacity, int[] faces) {
        return showSolid(solid, tolerance, lib.colour(rgb), material, opacity, faces);
    }

    /**
     * A blacksmith solid by handle, read in place. {@code material} (1.21) "default", "plastic",
     * "metal", "matte", "paint", "brushed" or "glass"; {@code opacity} 0..1 (1 opaque); {@code faces}
     * the solid's face numbers to show alone, with no edges -- a trim's ghost (null: every face).
     * All three null: the 1.4 call. The item's faces are numbered as the solid numbers them.
     */
    public Item showSolid(Blacksmith.Solid solid, double tolerance, float[] rgb, String material, Float opacity, int[] faces) {
        exact(rgb, 3, "showSolid rgb");
        int m = material == null ? 0 : materialOf(material);
        boolean plain = material == null && opacity == null && faces == null;
        MemorySegment p = live(c(plain ? "show_solid" : "show_solid_faces"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment colour = floats(arena, rgb);
            MemorySegment h = solid.handle();
            if (plain) return item(call(() -> (int) lib.showSolid.invoke(p, h, tolerance, colour)), solid, "showSolid");
            MemorySegment f = faces == null ? MemorySegment.NULL
                    : arena.allocateFrom(ValueLayout.JAVA_INT, faces.length == 0 ? new int[1] : faces);
            int n = faces == null ? 0 : faces.length;
            int look = m;
            float o = opacity == null ? 1f : opacity;
            return item(call(() -> (int) lib.showSolidFaces.invoke(p, h, tolerance, colour, look, o, f, n)), solid, "showSolid");
        }
    }

    public Item showScene(Cad.Scene scene) {
        return showScene(scene, scene);
    }

    private Item showScene(Cad.Scene scene, Object shown) {
        MemorySegment p = live(c("show"));
        MemorySegment h = scene.handle();
        return item(call(() -> (int) lib.show.invoke(p, h)), shown, "showScene");
    }

    /** The node's scene by handle, every node outside this one hidden. */
    public Item showNode(Cad.Node node) {
        Item item = showScene(node.scene(), node);
        List<Cad.Node> chain = new ArrayList<>();
        for (Cad.Node at = node; at != null; at = at.parent()) chain.add(0, at);
        List<Cad.Node> level = node.scene().roots();
        for (Cad.Node on : chain) {
            for (Cad.Node other : level) if (other.index() != on.index()) item.setNodeVisible(other.index(), false);
            level = on.children();
        }
        return item;
    }

    /** {@link #showMesh(float[], int[], float[], float[], float[])} in the default colour. */
    public Item showMesh(float[] positions, int[] indices, float[] normals, float[] edges) {
        return showMesh(positions, indices, normals, edges, (float[]) null);
    }

    /** {@link #showMesh(float[], int[], float[], float[], float[])} with the colour as text. */
    public Item showMesh(float[] positions, int[] indices, float[] normals, float[] edges, String rgb) {
        return showMesh(positions, indices, normals, edges, lib.colour(rgb));
    }

    /** A material's CADACLYSM_VIEW_MATERIAL_* number, or a ViewException naming the seven. */
    static int materialOf(String material) {
        Integer m = material == null ? null : MATERIALS.get(material);
        if (m == null) {
            throw new ViewException("material: '" + material + "' is not 'default', 'plastic', 'metal', 'matte', 'paint', 'brushed' or 'glass'");
        }
        return m;
    }

    /** {@link #showMesh(float[], int[], float[], float[], float[], String, Float)} with the colour as text. */
    public Item showMesh(float[] positions, int[] indices, float[] normals, float[] edges, String rgb, String material, Float opacity) {
        return showMesh(positions, indices, normals, edges, lib.colour(rgb), material, opacity);
    }

    /**
     * {@link #showMesh(float[], int[], float[], float[], float[])} shaded (view ABI 1.40): {@code material} "default",
     * "plastic", "metal", "matte", "paint", "brushed" or "glass" and {@code opacity} 0..1 -- either non-null,
     * {@link Item#setLook(String, float)} right after the show (null material: "default", null opacity: 1); a refusal
     * there removes the item and is thrown. Another material name is refused before anything is shown.
     */
    public Item showMesh(float[] positions, int[] indices, float[] normals, float[] edges, float[] rgb, String material, Float opacity) {
        return showMesh(positions, indices, normals, edges, rgb, material, opacity, null);
    }

    /** {@link #showMesh(float[], int[], float[], float[], float[], String, Float, float[])} with the colour as text. */
    public Item showMesh(float[] positions, int[] indices, float[] normals, float[] edges, String rgb, String material, Float opacity,
            float[] colours) {
        return showMesh(positions, indices, normals, edges, lib.colour(rgb), material, opacity, colours);
    }

    /**
     * {@link #showMesh(float[], int[], float[], float[], float[], String, Float)} with {@code colours} (view ABI 1.44): null,
     * or three floats (RGB, 0..1) a vertex, painted over {@code rgb}, which stays the item's colour for a pick or a hover.
     * A component not finite is the library's refusal.
     */
    public Item showMesh(float[] positions, int[] indices, float[] normals, float[] edges, float[] rgb, String material, Float opacity,
            float[] colours) {
        if (material != null) materialOf(material);
        Item item = showMeshOnly(positions, indices, normals, edges, rgb, colours);
        if (material == null && opacity == null) return item;
        try {
            item.setLook(material == null ? "default" : material, opacity == null ? 1f : opacity);
        } catch (ViewException e) {
            try {
                item.remove();
            } catch (ViewException ignored) {
                // the look's refusal is the one to report
            }
            throw e;
        }
        return item;
    }

    /** Three floats a vertex, three indices a triangle; normals (one a position) and edges (six floats a segment) may be null. */
    public Item showMesh(float[] positions, int[] indices, float[] normals, float[] edges, float[] rgb) {
        return showMeshOnly(positions, indices, normals, edges, rgb, null);
    }

    private Item showMeshOnly(float[] positions, int[] indices, float[] normals, float[] edges, float[] rgb, float[] colours) {
        if (positions == null || indices == null) throw new ViewException("showMesh: positions and indices are required");
        if (normals != null && normals.length != positions.length) {
            throw new ViewException("showMesh: " + positions.length / 3 + " positions but " + normals.length / 3 + " normals");
        }
        if (edges != null && edges.length % 6 != 0) {
            throw new ViewException("showMesh: edges are two points a segment (6 numbers), not " + edges.length);
        }
        if (colours != null && colours.length != positions.length) {
            throw new ViewException("showMesh: " + positions.length / 3 + " positions but " + colours.length
                    + " colour numbers, not three a vertex");
        }
        exact(rgb, 3, "showMesh rgb");
        MemorySegment p = live(c("show_mesh"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment m = arena.allocate(MESH);
            m.set(ValueLayout.JAVA_INT, off(MESH, "size"), (int) MESH.byteSize());
            m.set(ValueLayout.ADDRESS, off(MESH, "positions"), floats(arena, positions));
            m.set(ValueLayout.JAVA_INT, off(MESH, "vertex_count"), positions.length / 3);
            m.set(ValueLayout.ADDRESS, off(MESH, "normals"), floats(arena, normals));
            m.set(ValueLayout.ADDRESS, off(MESH, "indices"), arena.allocateFrom(ValueLayout.JAVA_INT, indices));
            m.set(ValueLayout.JAVA_INT, off(MESH, "index_count"), indices.length);
            m.set(ValueLayout.ADDRESS, off(MESH, "edges"), floats(arena, edges));
            m.set(ValueLayout.JAVA_INT, off(MESH, "edge_count"), edges == null ? 0 : edges.length / 6);
            m.set(ValueLayout.ADDRESS, off(MESH, "rgb"), floats(arena, rgb));
            m.set(ValueLayout.ADDRESS, off(MESH, "colours"), floats(arena, colours));
            return item(call(() -> (int) lib.showMesh.invoke(p, m)), null, "showMesh");
        }
    }

    /** Placements (16 doubles each) flattened, checked: what the instance calls read. */
    static double[] placementsOf(List<double[]> placements) {
        if (placements == null) throw new ViewException("instances: the placements, not null");
        double[] flat = new double[16 * placements.size()];
        for (int k = 0; k < placements.size(); k++) {
            double[] m = placements.get(k);
            if (m == null) throw new ViewException("placement " + k + ": 16 numbers, not null");
            exact(m, 16, "placement " + k);
            System.arraycopy(m, 0, flat, 16 * k, 16);
        }
        return flat;
    }

    /** Colours, three floats an instance, a negative first one where an instance has none of its own; null for none. */
    static float[] instanceColoursOf(List<float[]> colours, int count) {
        if (colours == null) return null;
        if (colours.size() != count) {
            throw new ViewException(colours.size() + " colours for " + count + " placements: one an instance, or none");
        }
        float[] rgb = new float[3 * count];
        for (int k = 0; k < count; k++) {
            float[] c = exact(colours.get(k), 3, "instance " + k + " colour");
            if (c == null) {
                rgb[3 * k] = -1f;
            } else {
                System.arraycopy(c, 0, rgb, 3 * k, 3);
            }
        }
        return rgb;
    }

    /** {@link #showInstances(Item, List, List)} with no colours of the instances' own. */
    public Item showInstances(Item source, List<double[]> placements) {
        return showInstances(source.id(), placements, null);
    }

    /**
     * Item {@code source}'s triangles drawn at each placement as one new item, uploaded once (view ABI 1.40). A
     * placement is sixteen doubles, a column-major 4x4, world from the source's own coordinates (the source's placement
     * is not applied: the identity draws an instance where the source was shown). {@code colours}: null, or one an
     * instance -- three numbers in 0..1, or null for none of its own (the item's colour, {@link Item#setColour(float[])},
     * else the source's). The source's material and opacity are the instances' ({@link Item#setLook(String, float)}).
     * The new item draws triangles only; the source stays shown -- hide or remove it if only the instances should draw.
     * The library refuses a source with no triangles (an overlay, an image, a text, points, an instanced item), a
     * placement not finite or not invertible, and (the terminal and the render view library) instances at all.
     */
    public Item showInstances(Item source, List<double[]> placements, List<float[]> colours) {
        return showInstances(source.id(), placements, colours);
    }

    /** {@link #showInstances(Item, List, List)} by the source's id. */
    public Item showInstances(int source, List<double[]> placements, List<float[]> colours) {
        double[] flat = placementsOf(placements);
        float[] rgb = instanceColoursOf(colours, placements.size());
        int n = placements.size();
        MemorySegment p = live(c("show_instances"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment m = arena.allocateFrom(ValueLayout.JAVA_DOUBLE, flat.length == 0 ? new double[1] : flat);
            MemorySegment c = floats(arena, rgb);
            return item(call(() -> (int) lib.showInstances.invoke(p, source, m, n, c)), null, "showInstances");
        }
    }

    /**
     * {@code image} -- the bytes of a PNG, JPEG, WebP or KTX2 file -- laid on item {@code target}'s faces as a new item
     * (view ABI 1.40; see {@link DecalOptions}), in the target's material: it takes the target's placement, visibility
     * and layer, and goes when the target goes. A projection or mode name other than DecalOptions' is refused before the
     * call; the library refuses a target with no surface, an empty or unreadable image, a size or axis that makes no
     * rectangle, nothing of the target under it, and (the terminal and the render view library) decals at all.
     */
    public Item showDecal(Item target, byte[] image, DecalOptions options) {
        return showDecal(target.id(), image, options);
    }

    /** {@link #showDecal(Item, byte[], DecalOptions)} by the target's id. */
    public Item showDecal(int target, byte[] image, DecalOptions options) {
        if (image == null) throw new ViewException("showDecal: the image's bytes, not null");
        if (options == null) throw new ViewException("showDecal: the options, not null");
        Integer projection = options.projection == null ? null : DECAL_PROJECTIONS.get(options.projection);
        if (projection == null) throw new ViewException("projection: '" + options.projection + "' is not 'planar' or 'cylindrical'");
        Integer mode = options.mode == null ? null : DECAL_MODES.get(options.mode);
        if (mode == null) throw new ViewException("mode: '" + options.mode + "' is not 'overlay' or 'replace'");
        double[] centre = exact(options.centre, 3, "decal centre");
        double[] right = exact(options.right, 3, "decal right");
        double[] up = exact(options.up, 3, "decal up");
        if (centre == null || right == null || up == null) throw new ViewException("showDecal: centre, right and up are required");
        float[] repeat = options.repeat == null ? new float[]{1f, 1f} : exact(options.repeat, 2, "decal repeat");
        MemorySegment p = live(c("show_decal"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment d = arena.allocate(DECAL);
            d.set(ValueLayout.JAVA_INT, off(DECAL, "size"), (int) DECAL.byteSize());
            d.set(ValueLayout.ADDRESS, off(DECAL, "image"), arena.allocateFrom(ValueLayout.JAVA_BYTE, image.length == 0 ? new byte[1] : image));
            d.set(ValueLayout.JAVA_INT, off(DECAL, "image_len"), image.length);
            d.set(ValueLayout.JAVA_INT, off(DECAL, "projection"), projection);
            MemorySegment.copy(centre, 0, d, ValueLayout.JAVA_DOUBLE, off(DECAL, "centre"), 3);
            MemorySegment.copy(right, 0, d, ValueLayout.JAVA_DOUBLE, off(DECAL, "right"), 3);
            MemorySegment.copy(up, 0, d, ValueLayout.JAVA_DOUBLE, off(DECAL, "up"), 3);
            d.set(ValueLayout.JAVA_DOUBLE, off(DECAL, "width"), options.width);
            d.set(ValueLayout.JAVA_DOUBLE, off(DECAL, "height"), options.height);
            d.set(ValueLayout.JAVA_DOUBLE, off(DECAL, "depth"), options.depth);
            d.set(ValueLayout.JAVA_INT, off(DECAL, "mode"), mode);
            MemorySegment.copy(repeat, 0, d, ValueLayout.JAVA_FLOAT, off(DECAL, "repeat"), 2);
            int[] faces = options.faces;
            d.set(ValueLayout.ADDRESS, off(DECAL, "faces"), faces == null ? MemorySegment.NULL
                    : arena.allocateFrom(ValueLayout.JAVA_INT, faces.length == 0 ? new int[1] : faces));
            d.set(ValueLayout.JAVA_INT, off(DECAL, "face_count"), faces == null ? 0 : faces.length);
            return item(call(() -> (int) lib.showDecal.invoke(p, target, d)), null, "showDecal");
        }
    }

    /** {@link #showLines(float[], float[])} in the default colour. */
    public Item showLines(float[] segments) {
        return showLines(segments, (float[]) null);
    }

    /** {@link #showLines(float[], float[])} with the colour as text. */
    public Item showLines(float[] segments, String rgb) {
        return showLines(segments, lib.colour(rgb));
    }

    /** Six floats a segment. */
    public Item showLines(float[] segments, float[] rgb) {
        records(segments, 6, "showLines", "segment");
        exact(rgb, 3, "showLines rgb");
        MemorySegment p = live(c("show_lines"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment s = floats(arena, segments), col = floats(arena, rgb);
            return item(call(() -> (int) lib.showLines.invoke(p, s, segments.length / 6, col)), null, "showLines");
        }
    }

    /** {@link #showPoints(float[], float[], float)} in the default colour, 8 pixels across. */
    public Item showPoints(float[] positions) {
        return showPoints(positions, (float[]) null, 8f);
    }

    /** {@link #showPoints(float[], float[], float)} with the colour as text, 8 pixels across. */
    public Item showPoints(float[] positions, String rgb) {
        return showPoints(positions, rgb, 8f);
    }

    /** {@link #showPoints(float[], float[], float)} with the colour as text. */
    public Item showPoints(float[] positions, String rgb, float sizePx) {
        return showPoints(positions, lib.colour(rgb), sizePx);
    }

    /** {@link #showPoints(float[], float[], float)} 8 pixels across. */
    public Item showPoints(float[] positions, float[] rgb) {
        return showPoints(positions, rgb, 8f);
    }

    /**
     * Points as three floats each: a disc {@code sizePx} device pixels across (1 to 64) at each,
     * in {@code rgb} (null: the edge colour), as one item. A point does not pick. The library
     * refuses a number that is not finite and a size outside 1..64.
     */
    public Item showPoints(float[] positions, float[] rgb, float sizePx) {
        if (positions.length % 3 != 0) throw new ViewException("showPoints: three numbers a point, not " + positions.length);
        exact(rgb, 3, "showPoints rgb");
        MemorySegment p = live(c("show_points"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment s = floats(arena, positions), col = floats(arena, rgb);
            return item(call(() -> (int) lib.showPoints.invoke(p, s, positions.length / 3, col, sizePx)), null, "showPoints");
        }
    }

    private static double[] finite(double[] values, int n, String what) {
        if (values == null || values.length != n) throw new ViewException(what + ": " + n + " finite numbers, not " + (values == null ? "null" : values.length));
        for (double d : values) if (!Double.isFinite(d)) throw new ViewException(what + ": " + n + " finite numbers");
        return values;
    }

    private static double option(Double value, String what) {
        if (value == null) return 0;
        if (!Double.isFinite(value)) throw new ViewException("showMachining " + what + ": a finite number, not " + value);
        return value;
    }

    /** {@link #showMachining(List, double[], double[], MachiningPart, MachiningOptions)} with no part and the library's defaults. */
    public Machining showMachining(List<MachiningProgram> programs, double[] stockMin, double[] stockMax) {
        return showMachining(programs, stockMin, stockMax, null, null);
    }

    /** {@link #showMachining(List, double[], double[], MachiningPart, MachiningOptions)} with the library's defaults. */
    public Machining showMachining(List<MachiningProgram> programs, double[] stockMin, double[] stockMax, MachiningPart part) {
        return showMachining(programs, stockMin, stockMax, part, null);
    }

    /**
     * A CAM job on a stock, paused at its start: {@code programs} in run order, the stock's two corners, the finished
     * {@code part} (null: none; {@code colourBy("deviation")} needs it) and the options (null, or a null in them: the
     * library's defaults). Play it with {@link #play()}. A tool number is not negative, a shape one of flat, ball,
     * drill, vbit, bullnose, a part's positions are x y z triples and its indices whole triangles inside them.
     */
    public Machining showMachining(List<MachiningProgram> programs, double[] stockMin, double[] stockMax, MachiningPart part, MachiningOptions options) {
        if (programs == null) throw new ViewException("showMachining: programs, not null");
        for (MachiningProgram program : programs) {
            MachiningTool tool = program == null ? null : program.tool();
            if (tool == null || tool.shape() == null) throw new ViewException("showMachining: tool needs number, shape and diameter");
            if (tool.number() < 0) throw new ViewException("showMachining: tool number " + tool.number() + " is negative");
            if (!TOOL_SHAPES.contains(tool.shape())) {
                throw new ViewException("showMachining: shape '" + tool.shape() + "': one of " + String.join(", ", TOOL_SHAPES));
            }
            if (program.gcode() == null) throw new ViewException("showMachining: a program needs its gcode, not null");
            finite(new double[]{tool.diameter(), tool.fluteLength(), tool.angle(), tool.cornerRadius()}, 4, "showMachining tool");
        }
        finite(stockMin, 3, "showMachining stock min");
        finite(stockMax, 3, "showMachining stock max");
        MachiningOptions o = options == null ? new MachiningOptions(null, null, null, null) : options;
        double cell = option(o.cell(), "cell"), tolerance = option(o.tolerance(), "tolerance"),
                skin = option(o.skin(), "skin"), rapidRate = option(o.rapidRate(), "rapidRate");
        float[] pos = new float[0];
        int[] idx = new int[0];
        if (part != null) {
            if (part.positions() != null) pos = part.positions();
            if (part.indices() != null) idx = part.indices();
            if (pos.length % 3 != 0) throw new ViewException("showMachining: part positions: " + pos.length + " numbers is not a whole number of x y z triples");
            int top = -1;
            for (int k : idx) {
                if (k < 0) throw new ViewException("showMachining: part indices must not be negative");
                if (k > top) top = k;
            }
            if (idx.length % 3 != 0) throw new ViewException("showMachining: part indices: " + idx.length + " is not a whole number of triangles");
            if (top >= pos.length / 3) throw new ViewException("showMachining: part indices: " + top + " is past the last of " + pos.length / 3 + " vertices");
        }
        final float[] partPositions = pos;
        final int[] partIndices = idx;
        MemorySegment p = live(c("show_machining"));
        try (Arena arena = Arena.ofConfined()) {
            int n = programs.size();
            MemorySegment list = n == 0 ? MemorySegment.NULL : arena.allocate(PROGRAM.byteSize() * n, 8);
            for (int k = 0; k < n; k++) {
                MachiningProgram program = programs.get(k);
                MachiningTool tool = program.tool();
                MemorySegment at = list.asSlice(PROGRAM.byteSize() * k, PROGRAM.byteSize());
                at.set(ValueLayout.JAVA_INT, off(PROGRAM, "size"), (int) PROGRAM.byteSize());
                at.set(ValueLayout.JAVA_INT, off(PROGRAM, "tool_number"), tool.number());
                at.set(ValueLayout.JAVA_INT, off(PROGRAM, "tool_shape"), TOOL_SHAPES.indexOf(tool.shape()));
                at.set(ValueLayout.JAVA_DOUBLE, off(PROGRAM, "tool_diameter"), tool.diameter());
                at.set(ValueLayout.JAVA_DOUBLE, off(PROGRAM, "tool_flute_length"), tool.fluteLength());
                at.set(ValueLayout.JAVA_DOUBLE, off(PROGRAM, "tool_angle"), tool.angle());
                at.set(ValueLayout.JAVA_DOUBLE, off(PROGRAM, "tool_corner_radius"), tool.cornerRadius());
                at.set(ValueLayout.ADDRESS, off(PROGRAM, "gcode"), arena.allocateFrom(program.gcode()));
            }
            MemorySegment raw = arena.allocate(MACHINING);
            raw.set(ValueLayout.JAVA_INT, off(MACHINING, "size"), (int) MACHINING.byteSize());
            raw.set(ValueLayout.JAVA_INT, off(MACHINING, "program_count"), n);
            raw.set(ValueLayout.ADDRESS, off(MACHINING, "programs"), list);
            MemorySegment.copy(stockMin, 0, raw, ValueLayout.JAVA_DOUBLE, off(MACHINING, "stock_min"), 3);
            MemorySegment.copy(stockMax, 0, raw, ValueLayout.JAVA_DOUBLE, off(MACHINING, "stock_max"), 3);
            if (part != null) {
                raw.set(ValueLayout.ADDRESS, off(MACHINING, "part_positions"), arena.allocateFrom(ValueLayout.JAVA_FLOAT, partPositions));
                raw.set(ValueLayout.ADDRESS, off(MACHINING, "part_indices"), arena.allocateFrom(ValueLayout.JAVA_INT, partIndices));
                raw.set(ValueLayout.JAVA_INT, off(MACHINING, "part_vertex_count"), partPositions.length / 3);
                raw.set(ValueLayout.JAVA_INT, off(MACHINING, "part_index_count"), partIndices.length);
            }
            raw.set(ValueLayout.JAVA_DOUBLE, off(MACHINING, "cell"), cell);
            raw.set(ValueLayout.JAVA_DOUBLE, off(MACHINING, "tolerance"), tolerance);
            raw.set(ValueLayout.JAVA_DOUBLE, off(MACHINING, "skin"), skin);
            raw.set(ValueLayout.JAVA_DOUBLE, off(MACHINING, "rapid_rate"), rapidRate);
            raw.set(ValueLayout.JAVA_INT, off(MACHINING, "skin_set"), o.skin() == null ? 0 : 1);
            int id = call(() -> (int) lib.showMachining.invoke(p, raw));
            if (id == 0) throw lib.failure("showMachining");
            Machining shown = new Machining(this, id);
            items.put(id, shown);
            return shown;
        }
    }

    /** {@link #showCurves(float[], float[])} in the default colour. */
    public Item showCurves(float[] beziers) {
        return showCurves(beziers, (float[]) null);
    }

    /** {@link #showCurves(float[], float[])} with the colour as text. */
    public Item showCurves(float[] beziers, String rgb) {
        return showCurves(beziers, lib.colour(rgb));
    }

    /** Sixteen floats a rational cubic: four control points as x, y, z, w. */
    public Item showCurves(float[] beziers, float[] rgb) {
        records(beziers, 16, "showCurves", "curve");
        exact(rgb, 3, "showCurves rgb");
        MemorySegment p = live(c("show_curves"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment b = floats(arena, beziers), col = floats(arena, rgb);
            return item(call(() -> (int) lib.showCurves.invoke(p, b, beziers.length / 16, col)), null, "showCurves");
        }
    }

    /**
     * Profiles drawn exact as their curves in their plane at z = 0: one item in {@code rgb} (null: the curve colour).
     * Pickable (view ABI 1.36): profile i is node i, a pick's {@code segment} the profile's own segment hit.
     */
    public Item showProfiles(java.util.List<Blacksmith.Profile> profiles, float[] rgb) {
        if (profiles == null || profiles.isEmpty()) throw new ViewException("showProfiles: no profiles");
        exact(rgb, 3, "showProfiles rgb");
        java.util.ArrayList<double[]> parts = new java.util.ArrayList<>();
        java.util.ArrayList<int[]> segs = new java.util.ArrayList<>();
        int n = 0, s = 0;
        for (Blacksmith.Profile p : profiles) {
            if (p == null) throw new ViewException("showProfiles: a profile, not null");
            double[] b = p.beziers();
            int[] g = p.bezierSegments();
            parts.add(b);
            segs.add(g);
            n += b.length;
            s += g.length;
        }
        double[] beziers = new double[n];
        int[] segments = new int[s], counts = new int[parts.size()];
        int i = 0, j = 0, k = 0;
        for (double[] b : parts) { System.arraycopy(b, 0, beziers, i, b.length); i += b.length; counts[k++] = b.length / 16; }
        for (int[] g : segs) { System.arraycopy(g, 0, segments, j, g.length); j += g.length; }
        MemorySegment p = live(c("show_profiles"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment b = arena.allocateFrom(ValueLayout.JAVA_DOUBLE, n == 0 ? new double[1] : beziers),
                    sg = arena.allocateFrom(ValueLayout.JAVA_INT, s == 0 ? new int[1] : segments),
                    ct = arena.allocateFrom(ValueLayout.JAVA_INT, counts), col = floats(arena, rgb);
            return item(call(() -> (int) lib.showProfiles.invoke(p, b, segments.length, sg, ct, counts.length, col)), null, "showProfiles");
        }
    }

    /** One NURBS curve, drawn exact: {@link #showNurbs(java.util.List, float[])}. */
    public Item showNurbs(Blacksmith.NurbsCurve curve) {
        return showNurbs(curves(curve), (float[]) null);
    }

    /** One NURBS curve in {@code rgb} (null: the curve colour). */
    public Item showNurbs(Blacksmith.NurbsCurve curve, float[] rgb) {
        return showNurbs(curves(curve), rgb);
    }

    /** One NURBS curve with the colour as text. */
    public Item showNurbs(Blacksmith.NurbsCurve curve, String rgb) {
        return showNurbs(curves(curve), lib.colour(rgb));
    }

    /** {@link #showNurbs(java.util.List, float[])} in the default colour. */
    public Item showNurbs(java.util.List<Blacksmith.NurbsCurve> curves) {
        return showNurbs(curves, (float[]) null);
    }

    /** {@link #showNurbs(java.util.List, float[])} with the colour as text. */
    public Item showNurbs(java.util.List<Blacksmith.NurbsCurve> curves, String rgb) {
        return showNurbs(curves, lib.colour(rgb));
    }

    private static java.util.List<Blacksmith.NurbsCurve> curves(Blacksmith.NurbsCurve curve) {
        if (curve == null) throw new ViewException("showNurbs takes NURBS curves");
        return java.util.List.of(curve);
    }

    /**
     * NURBS curves drawn exact (view ABI 1.36): one item in {@code rgb} (null: the curve colour). Curve i is node i;
     * a pick's {@code segment} is the Bezier piece hit and {@code t} the curve parameter there.
     */
    public Item showNurbs(java.util.List<Blacksmith.NurbsCurve> curves, float[] rgb) {
        if (curves == null || curves.isEmpty()) throw new ViewException("showNurbs: no curves");
        for (Blacksmith.NurbsCurve c : curves) if (c == null) throw new ViewException("showNurbs takes NURBS curves");
        exact(rgb, 3, "showNurbs rgb");
        int m = curves.size();
        int[] degrees = new int[m], counts = new int[m];
        java.util.ArrayList<Double> controls = new java.util.ArrayList<>(), knots = new java.util.ArrayList<>();
        for (int i = 0; i < m; i++) {
            Blacksmith.NurbsCurve c = curves.get(i);
            double[][] pts = c.controlPoints();
            double[] w = c.weights();
            degrees[i] = c.degree();
            counts[i] = pts.length;
            for (int q = 0; q < pts.length; q++) { controls.add(pts[q][0]); controls.add(pts[q][1]); controls.add(pts[q][2]); controls.add(w[q]); }
            for (double k : c.knots()) knots.add(k);
        }
        double[] cs = controls.stream().mapToDouble(Double::doubleValue).toArray(), ks = knots.stream().mapToDouble(Double::doubleValue).toArray();
        MemorySegment p = live(c("show_nurbs"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment d = arena.allocateFrom(ValueLayout.JAVA_INT, degrees), n = arena.allocateFrom(ValueLayout.JAVA_INT, counts),
                    cp = arena.allocateFrom(ValueLayout.JAVA_DOUBLE, cs.length == 0 ? new double[1] : cs),
                    kn = arena.allocateFrom(ValueLayout.JAVA_DOUBLE, ks.length == 0 ? new double[1] : ks), col = floats(arena, rgb);
            return item(call(() -> (int) lib.showNurbs.invoke(p, d, n, m, cp, kn, col)), null, "showNurbs");
        }
    }

    /** {@link #showProfiles(java.util.List, float[])} in the default colour. */
    public Item showProfiles(java.util.List<Blacksmith.Profile> profiles) {
        return showProfiles(profiles, (float[]) null);
    }

    /** {@link #showProfiles(java.util.List, float[])} with the colour as text. */
    public Item showProfiles(java.util.List<Blacksmith.Profile> profiles, String rgb) {
        return showProfiles(profiles, lib.colour(rgb));
    }

    private static java.util.List<Blacksmith.Profile> one(Blacksmith.Profile profile) {
        if (profile == null) throw new ViewException("showProfiles: a profile, not null");
        return java.util.List.of(profile);
    }

    /** One profile: {@link #showProfiles(java.util.List, float[])}. */
    public Item showProfiles(Blacksmith.Profile profile) {
        return showProfiles(one(profile));
    }

    public Item showProfiles(Blacksmith.Profile profile, String rgb) {
        return showProfiles(one(profile), rgb);
    }

    public Item showProfiles(Blacksmith.Profile profile, float[] rgb) {
        return showProfiles(one(profile), rgb);
    }

    /** The glyph kinds, in the header's order (CADACLYSM_VIEW_GLYPH_*). */
    public static final List<String> GLYPH_KINDS = List.of("arrow", "tick", "cross", "square", "triangle", "parallel",
            "perpendicular", "coincident", "tangent", "fixed", "horizontal", "vertical");

    /** The dir the last {@link #showGlyphs} handed the library (a testing hook: NULL when there was none). */
    static MemorySegment lastGlyphDir = MemorySegment.NULL;

    /** {@link #showGlyphs(float[], String, float, String, float[])}: 12 points across, the edge colour, unturned. */
    public Item showGlyphs(float[] at, String kind) {
        return showGlyphs(at, kind, 12f, null, null);
    }

    /**
     * Drafting symbols of one {@code kind} ({@link #GLYPH_KINDS}) at the points {@code at} (three floats each),
     * {@code sizePt} points across at any zoom, in {@code colour} (null: the edge colour), turned to
     * {@code dir} (three floats a point, as projected on the screen; null: unturned). Glyph i is node i.
     */
    public Item showGlyphs(float[] at, String kind, float sizePt, String colour, float[] dir) {
        int code = GLYPH_KINDS.indexOf(kind);
        if (code < 0) throw new ViewException("show glyphs: '" + kind + "' is not a glyph kind (" + String.join(", ", GLYPH_KINDS) + ")");
        if (at.length % 3 != 0) throw new ViewException("showGlyphs takes 3 numbers each, not " + at.length);
        if (dir != null && dir.length != at.length) {
            throw new ViewException("showGlyphs has " + at.length / 3 + " points but " + dir.length / 3 + " directions");
        }
        float[] rgb = lib.colour(colour);
        exact(rgb, 3, "showGlyphs colour");
        MemorySegment p = live(c("show_glyphs"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment a = floats(arena, at), d = floats(arena, dir), col = floats(arena, rgb);
            lastGlyphDir = d;
            return item(call(() -> (int) lib.showGlyphs.invoke(p, a, d, (long) (at.length / 3), code, sizePt, col)), null, "showGlyphs");
        }
    }

    /** corners: twelve floats, bottom-left, bottom-right, top-right, top-left; rgba rows from the top, w * h * 4 bytes. */
    public Item showImage(float[] corners, byte[] rgba, int w, int h, float opacity) {
        if (corners == null || corners.length != 12) {
            throw new ViewException("showImage: corners are 12 numbers, not " + (corners == null ? 0 : corners.length));
        }
        long need = pixelBytes(w, h, "showImage");
        if (need != rgba.length) {
            throw new ViewException("showImage: " + w + " x " + h + " pixels need " + need + " bytes (w * h * 4), not " + rgba.length);
        }
        MemorySegment p = live(c("show_image"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment img = arena.allocate(IMAGE);
            img.set(ValueLayout.JAVA_INT, off(IMAGE, "size"), (int) IMAGE.byteSize());
            MemorySegment.copy(corners, 0, img, ValueLayout.JAVA_FLOAT, off(IMAGE, "corners"), 12);
            img.set(ValueLayout.ADDRESS, off(IMAGE, "rgba"), arena.allocateFrom(ValueLayout.JAVA_BYTE, rgba));
            img.set(ValueLayout.JAVA_INT, off(IMAGE, "width"), w);
            img.set(ValueLayout.JAVA_INT, off(IMAGE, "height"), h);
            img.set(ValueLayout.JAVA_FLOAT, off(IMAGE, "opacity"), opacity);
            return item(call(() -> (int) lib.showImage.invoke(p, img)), null, "showImage");
        }
    }

    // ---- overlays (1.24): a HUD over the whole window

    private Overlay overlay(int id, Object shown, Anchor anchor, String what) {
        if (id == 0) throw lib.failure(what);
        Overlay item = new Overlay(this, id, shown, anchor);
        items.put(id, item);
        return item;
    }

    static Anchor anchorOf(Anchor anchor, String what) {
        if (anchor == null) throw new ViewException(what + ": an anchor, not null");
        return anchor;
    }

    /** {@link #showOverlay(Blacksmith.Profile, Anchor, float, float, OverlayStyle)} in the default style. */
    public Overlay showOverlay(Blacksmith.Profile shape, Anchor anchor, float x, float y) {
        return showOverlay(shape, anchor, x, y, null);
    }

    /**
     * A 2D shape over the window: {@code shape} in pixels (one profile unit a pixel, y up), its origin
     * hung {@code x}, {@code y} pixels inward from {@code anchor} -- stroked, in its own colour or white,
     * and its closed loops filled (holes cut, even-odd) only where the style gives a fill
     * ({@link OverlayStyle}). Drawn after everything else, never
     * moved by the camera, kept in place as the window resizes; a click on it picks it
     * ({@link Pick#overlay()}) and nothing beneath.
     */
    public Overlay showOverlay(Blacksmith.Profile shape, Anchor anchor, float x, float y, OverlayStyle style) {
        if (shape == null) throw new ViewException("showOverlay: a profile, not null");
        return showOverlay(List.of(shape), anchor, x, y, style);
    }

    /** {@link #showOverlay(List, Anchor, float, float, OverlayStyle)} in the default style. */
    public Overlay showOverlay(List<Blacksmith.Profile> shapes, Anchor anchor, float x, float y) {
        return showOverlay(shapes, anchor, x, y, null);
    }

    /**
     * Several profiles as one overlay -- a crosshair's two strokes, a frame's two loops: their fills
     * together by the even-odd rule. The stroke falls back on the first coloured profile's colour.
     */
    public Overlay showOverlay(List<Blacksmith.Profile> shapes, Anchor anchor, float x, float y, OverlayStyle style) {
        if (shapes == null) throw new ViewException("showOverlay: shapes, not null");
        if (shapes.isEmpty()) throw new ViewException("showOverlay: at least one profile");
        List<double[]> parts = new ArrayList<>();
        float[] own = null;
        int n = 0;
        for (Blacksmith.Profile p : shapes) {
            if (p == null) throw new ViewException("showOverlay: a profile, not null");
            double[] b = p.beziers();
            parts.add(b);
            n += b.length;
            if (own == null) {
                double[] c = p.colour();
                if (c != null) own = new float[]{(float) c[0], (float) c[1], (float) c[2], 1f};
            }
        }
        float[] beziers = new float[n];
        int k = 0;
        for (double[] b : parts) for (double v : b) beziers[k++] = (float) v;
        return showOverlayCurves(beziers, own, anchor, x, y, style, shapes.size() == 1 ? shapes.get(0) : shapes);
    }

    /** {@link #showOverlay(float[], Anchor, float, float, OverlayStyle)} in the default style. */
    public Overlay showOverlay(float[] beziers, Anchor anchor, float x, float y) {
        return showOverlay(beziers, anchor, x, y, null);
    }

    /**
     * Rational cubic Beziers, sixteen floats each (x, y, z, w per control point, z not read: a
     * profile's {@code beziers()}), in pixels, as one overlay: loops split where a curve does not
     * start where the last ended, closed where one ends where it started.
     */
    public Overlay showOverlay(float[] beziers, Anchor anchor, float x, float y, OverlayStyle style) {
        return showOverlayCurves(beziers, null, anchor, x, y, style, null);
    }

    private Overlay showOverlayCurves(float[] beziers, float[] own, Anchor anchor, float x, float y, OverlayStyle style, Object shown) {
        if (beziers == null || beziers.length == 0 || beziers.length % 16 != 0) {
            throw new ViewException("showOverlay: 16 numbers a curve, at least one, not " + (beziers == null ? 0 : beziers.length));
        }
        Anchor a = anchorOf(anchor, "showOverlay");
        OverlayStyle s = style == null ? new OverlayStyle() : style;
        float[] stroke;
        if (s.strokeText != null) {
            stroke = s.strokeText.trim().equalsIgnoreCase("none") ? null : rgba(lib, s.strokeText);
        } else {
            stroke = rgba(s.stroke, "showOverlay stroke");
            if (stroke == null) stroke = own != null ? own : new float[]{1, 1, 1, 1};
        }
        float[] fill;
        if (s.fillText != null) {
            fill = s.fillText.trim().equalsIgnoreCase("none") ? null : rgba(lib, s.fillText);
        } else {
            fill = rgba(s.fill, "showOverlay fill");
        }
        if (fill == null && stroke == null) throw new ViewException("showOverlay: neither a fill nor a stroke");
        MemorySegment p = live(c("show_overlay"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment o = arena.allocate(OVERLAY);
            o.set(ValueLayout.JAVA_INT, off(OVERLAY, "size"), (int) OVERLAY.byteSize());
            o.set(ValueLayout.JAVA_INT, off(OVERLAY, "anchor"), a.code);
            o.set(ValueLayout.ADDRESS, off(OVERLAY, "beziers"), arena.allocateFrom(ValueLayout.JAVA_FLOAT, beziers));
            o.set(ValueLayout.JAVA_INT, off(OVERLAY, "curve_count"), beziers.length / 16);
            o.set(ValueLayout.JAVA_INT, off(OVERLAY, "order"), s.order);
            MemorySegment.copy(new float[]{x, y}, 0, o, ValueLayout.JAVA_FLOAT, off(OVERLAY, "offset"), 2);
            o.set(ValueLayout.JAVA_INT, off(OVERLAY, "has_fill"), fill == null ? 0 : 1);
            if (fill != null) MemorySegment.copy(fill, 0, o, ValueLayout.JAVA_FLOAT, off(OVERLAY, "fill_rgba"), 4);
            o.set(ValueLayout.JAVA_INT, off(OVERLAY, "has_stroke"), stroke == null ? 0 : 1);
            if (stroke != null) MemorySegment.copy(stroke, 0, o, ValueLayout.JAVA_FLOAT, off(OVERLAY, "stroke_rgba"), 4);
            o.set(ValueLayout.JAVA_FLOAT, off(OVERLAY, "stroke_width"), s.strokeWidth);
            return overlay(call(() -> (int) lib.showOverlay.invoke(p, o)), shown, a, "showOverlay");
        }
    }

    /** {@link #showOverlayText(String, Anchor, float, float, TextOptions, int)} with the default options, order 0. */
    public Overlay showOverlayText(String text, Anchor anchor, float x, float y) {
        return showOverlayText(text, anchor, x, y, null, 0);
    }

    /** {@link #showOverlayText(String, Anchor, float, float, TextOptions, int)} at order 0. */
    public Overlay showOverlayText(String text, Anchor anchor, float x, float y, TextOptions options) {
        return showOverlayText(text, anchor, x, y, options, 0);
    }

    /**
     * Text over the window: its box hangs from {@code anchor} by the same point (its top-right corner
     * for TOP_RIGHT), {@code x}, {@code y} pixels inward -- the box's padding included where it has
     * one. {@code options} as {@link #showText}'s, in pixels; its mode, align, onTop, right, up and
     * offset are not read. {@link Item#setText(String)} changes it cheaply (a frame counter).
     */
    public Overlay showOverlayText(String text, Anchor anchor, float x, float y, TextOptions options, int order) {
        TextOptions o = options == null ? new TextOptions() : options;
        String shown = textOf(text);
        Anchor a = anchorOf(anchor, "showOverlayText");
        float[] rgb = exact(o.colourText != null ? lib.colour(o.colourText) : o.colour != null ? o.colour : lib.colour("white"), 3, "showOverlayText colour");
        float[] box = o.boxText != null ? rgba(lib, o.boxText) : rgba(o.box, "showOverlayText box");
        MemorySegment p = live(c("show_text"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment t = arena.allocate(TEXT);
            t.set(ValueLayout.JAVA_INT, off(TEXT, "size"), (int) TEXT.byteSize());
            t.set(ValueLayout.ADDRESS, off(TEXT, "text"), arena.allocateFrom(shown));
            t.set(ValueLayout.JAVA_INT, off(TEXT, "mode"), TEXT_SCREEN);
            t.set(ValueLayout.JAVA_FLOAT, off(TEXT, "height"), o.size);
            put(t, "rgb", rgb);
            t.set(ValueLayout.JAVA_INT, off(TEXT, "align"), a.code);
            put(t, "offset", new float[]{x, y});
            if (box != null) put(t, "box_rgba", box);
            t.set(ValueLayout.JAVA_FLOAT, off(TEXT, "box_padding"), o.padding);
            t.set(ValueLayout.JAVA_INT, off(TEXT, "on_top"), 1);
            t.set(ValueLayout.JAVA_INT, off(TEXT, "font"), o.font);
            t.set(ValueLayout.JAVA_INT, off(TEXT, "order"), order);
            return overlay(call(() -> (int) lib.showText.invoke(p, t)), text, a, "showOverlayText");
        }
    }

    /** {@link #showOverlayImage(byte[], int, int, Anchor, float, float, float, float, float, int)} at its own size, opaque, order 0. */
    public Overlay showOverlayImage(byte[] rgba, int width, int height, Anchor anchor, float x, float y) {
        return showOverlayImage(rgba, width, height, anchor, x, y, 0, 0, 1, 0);
    }

    /**
     * An image over the window: {@code rgba} (width x height x 4 bytes, rows from the top, straight
     * alpha), its box hanging from {@code anchor} by the same point, {@code x}, {@code y} pixels
     * inward, drawn {@code drawWidth} x {@code drawHeight} pixels (0: its own size) at {@code opacity}.
     */
    public Overlay showOverlayImage(byte[] rgba, int width, int height, Anchor anchor, float x, float y,
                                    float drawWidth, float drawHeight, float opacity, int order) {
        long need = pixelBytes(width, height, "showOverlayImage");
        if (rgba == null || need != rgba.length) {
            throw new ViewException("showOverlayImage: " + width + " x " + height + " pixels need " + need + " bytes (w * h * 4), not "
                    + (rgba == null ? 0 : rgba.length));
        }
        if (!(opacity > 0)) throw new ViewException("showOverlayImage: opacity " + opacity + ": more than 0, at most 1 (0 would be the library's 1)");
        Anchor a = anchorOf(anchor, "showOverlayImage");
        MemorySegment p = live(c("show_overlay_image"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment img = arena.allocate(OVERLAY_IMAGE);
            img.set(ValueLayout.JAVA_INT, off(OVERLAY_IMAGE, "size"), (int) OVERLAY_IMAGE.byteSize());
            img.set(ValueLayout.JAVA_INT, off(OVERLAY_IMAGE, "anchor"), a.code);
            img.set(ValueLayout.ADDRESS, off(OVERLAY_IMAGE, "rgba"), arena.allocateFrom(ValueLayout.JAVA_BYTE, rgba));
            img.set(ValueLayout.JAVA_INT, off(OVERLAY_IMAGE, "width"), width);
            img.set(ValueLayout.JAVA_INT, off(OVERLAY_IMAGE, "height"), height);
            MemorySegment.copy(new float[]{x, y}, 0, img, ValueLayout.JAVA_FLOAT, off(OVERLAY_IMAGE, "offset"), 2);
            MemorySegment.copy(new float[]{drawWidth, drawHeight}, 0, img, ValueLayout.JAVA_FLOAT, off(OVERLAY_IMAGE, "extent"), 2);
            img.set(ValueLayout.JAVA_FLOAT, off(OVERLAY_IMAGE, "opacity"), opacity);
            img.set(ValueLayout.JAVA_INT, off(OVERLAY_IMAGE, "order"), order);
            return overlay(call(() -> (int) lib.showOverlayImage.invoke(p, img)), null, a, "showOverlayImage");
        }
    }

    /** A material string as the C call takes it (view ABI 1.41): a NUL inside is refused. */
    static String materialText(String text, String what) {
        if (text.indexOf('\0') >= 0) throw new ViewException(what + ": a NUL character cannot be passed (the C string ends there)");
        return text;
    }

    /**
     * A compiled material's values as cadaclysm_view_set_material reads them (view ABI 1.41): a JSON object of uniform
     * names to arrays of numbers, in name order; null for none. A value not finite (JSON has no NaN) is refused before
     * the call.
     */
    static String materialValuesJson(Map<String, float[]> values) {
        if (values == null || values.isEmpty()) return null;
        StringBuilder out = new StringBuilder("{");
        for (Map.Entry<String, float[]> e : new java.util.TreeMap<>(values).entrySet()) {
            if (out.length() > 1) out.append(',');
            out.append('"');
            for (char ch : e.getKey().toCharArray()) {
                if (ch == '"' || ch == '\\') out.append('\\').append(ch);
                else if (ch < 0x20) out.append(String.format("\\u%04x", (int) ch));
                else out.append(ch);
            }
            out.append("\":[");
            float[] numbers = e.getValue() == null ? new float[0] : e.getValue();
            for (int i = 0; i < numbers.length; i++) {
                if (!Float.isFinite(numbers[i])) throw new ViewException("material value '" + e.getKey() + "': not a finite number");
                if (i > 0) out.append(',');
                out.append(numbers[i]);
            }
            out.append(']');
        }
        return out.append('}').toString();
    }

    /** The text, or a ViewException for null or for one holding a NUL (the C string would end there). */
    static String textOf(String text) {
        if (text == null) throw new ViewException("text: a string, not null");
        if (text.indexOf('\0') >= 0) {
            throw new ViewException("text \"" + text + "\": a NUL character cannot be shown (the C string ends there)");
        }
        return text;
    }

    /** {@link #showText(String, float[], TextOptions)} with the default options: a white 12 px label. */
    public Item showText(String text, float[] at) {
        return showText(text, at, new TextOptions());
    }

    /** Text shown as one item (cadaclysm_view_show_text): a label anchored to {@code at}, or world text; null options are the defaults. */
    public Item showText(String text, float[] at, TextOptions options) {
        TextOptions o = options == null ? new TextOptions() : options;
        String shown = textOf(text);
        int mode = named(TEXT_MODES, o.mode, "mode"), align = named(ALIGN, o.align, "align");
        if (at == null || at.length != 3) throw new ViewException("showText at: 3 numbers, not " + (at == null ? 0 : at.length));
        float[] rgb = exact(o.colourText != null ? lib.colour(o.colourText) : o.colour != null ? o.colour : lib.colour("white"), 3, "showText colour");
        float[] right = exact(o.right, 3, "showText right");
        float[] up = exact(o.up, 3, "showText up");
        float[] offset = exact(o.offset, 2, "showText offset");
        float[] box = o.boxText != null ? rgba(lib, o.boxText) : rgba(o.box, "showText box");
        MemorySegment p = live(c("show_text"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment t = arena.allocate(TEXT);   // zeroed: right, up, offset and box_rgba absent are all zero
            t.set(ValueLayout.JAVA_INT, off(TEXT, "size"), (int) TEXT.byteSize());
            t.set(ValueLayout.ADDRESS, off(TEXT, "text"), arena.allocateFrom(shown));
            t.set(ValueLayout.JAVA_INT, off(TEXT, "mode"), mode);
            put(t, "at", at);
            if (right != null) put(t, "right", right);
            if (up != null) put(t, "up", up);
            t.set(ValueLayout.JAVA_FLOAT, off(TEXT, "height"), o.size);
            put(t, "rgb", rgb);
            t.set(ValueLayout.JAVA_INT, off(TEXT, "align"), align);
            if (offset != null) put(t, "offset", offset);
            if (box != null) put(t, "box_rgba", box);
            t.set(ValueLayout.JAVA_FLOAT, off(TEXT, "box_padding"), o.padding);
            t.set(ValueLayout.JAVA_INT, off(TEXT, "on_top"), o.onTop ? 1 : 0);
            t.set(ValueLayout.JAVA_INT, off(TEXT, "font"), o.font);
            return item(call(() -> (int) lib.showText.invoke(p, t)), null, "showText");
        }
    }

    /** {@code values} (already length-checked) into TEXT's float array {@code field}. */
    private static void put(MemorySegment t, String field, float[] values) {
        MemorySegment.copy(values, 0, t, ValueLayout.JAVA_FLOAT, off(TEXT, field), values.length);
    }

    static MemorySegment floats(Arena arena, float[] values) {
        return values == null ? MemorySegment.NULL : arena.allocateFrom(ValueLayout.JAVA_FLOAT, values);
    }

    // -- the camera

    public void orbit(float dx, float dy) {
        voidCall("orbit", lib.orbit, dx, dy);
    }

    public void pan(float dx, float dy) {
        voidCall("pan", lib.pan, dx, dy);
    }

    public void zoom(float steps) {
        voidCall("zoom", lib.zoom, steps);
    }

    public void look(float dx, float dy) {
        voidCall("look", lib.look, dx, dy);
    }

    public void dolly(float ratio) {
        voidCall("dolly", lib.dolly, ratio);
    }

    /** top, front, right or iso. */
    public void standard(String name) {
        int which = named(STANDARD, name, "standard view");
        MemorySegment p = live(c("standard"));
        ok(call(() -> (boolean) lib.standard.invoke(p, which)), "standard");
    }

    /** Fit the camera to everything shown. */
    public void frame() {
        MemorySegment p = live(c("frame"));
        ok(call(() -> (boolean) lib.frame.invoke(p, 0)), "frame");
    }

    public void setOrthographic(boolean on) {
        voidCall("set_orthographic", lib.setOrthographic, on);
    }

    /**
     * Whether a double click frames what it hit (off by default: it is a pick answered with
     * {@code clicks} 2 and the camera stays). Applies where the view takes the pick itself (its own
     * window, pump, run); a host reading picks frames if it chooses.
     */
    public void setDoubleClickFrames(boolean on) {
        voidCall("set_double_click_frames", lib.setDoubleClickFrames, on);
    }

    /**
     * Moves the orbit point to {@code point} (x, y, z, as a pick's point): the eye keeps its
     * direction and distance from it, so the camera moves sideways and does not turn. Leaves fly
     * mode. Other than three numbers is refused before the call; the library refuses a point that
     * is not finite, or while viewports are set, with its own reason.
     */
    public void focus(float[] point) {
        if (point == null) throw new ViewException("focus: 3 numbers, not null");
        exact(point, 3, "focus");
        MemorySegment p = live(c("focus"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment at = arena.allocateFrom(ValueLayout.JAVA_FLOAT, point);
            ok(call(() -> (boolean) lib.focus.invoke(p, at)), "focus");
        }
    }

    /**
     * How a left drag moves the camera: "orbit" (about the target) or "fly" (the view turns about
     * the eye). A fly key (W, A, S, D, E, Q) sent through input enters fly mode and it stays after
     * the key is let go; Tab toggles it; frame, standard and focus leave it.
     */
    public String navigation() {
        MemorySegment p = live(c("navigation"));
        return View.<Integer>call(() -> (int) lib.navigation.invoke(p)) == NAVIGATION_FLY ? "fly" : "orbit";
    }

    /** A viewport's camera in {@link #setCamera}'s words (view ABI 1.40): its eye and what it looks at (world) and its screen up (unit). */
    public record CameraLook(double[] eye, double[] target, float[] up) { }

    /** {@link #setCamera(double[], double[], float[], int)} on viewport 0, the up the scene's. */
    public void setCamera(double[] eye, double[] target) { setCamera(eye, target, null, 0); }

    /** {@link #setCamera(double[], double[], float[], int)} on viewport 0. */
    public void setCamera(double[] eye, double[] target, float[] up) { setCamera(eye, target, up, 0); }

    /**
     * Puts viewport {@code viewport}'s camera at {@code eye} looking at {@code target} (3 numbers each, world; view ABI
     * 1.40), keeping its kind and projection: an orbit camera orbits {@code target} at the eye's distance, a fly camera
     * stands at {@code eye}, an ortho camera turns square to the view, centred on {@code target}, {@code up} its screen
     * up (null: +Y for a look along Z, else +Z; read only by an ortho camera). Other than three numbers is refused before
     * the call; the library refuses a value not finite, {@code eye} on {@code target}, a fixed camera and no such
     * viewport, in its own words; the render view library refuses it.
     */
    public void setCamera(double[] eye, double[] target, float[] up, int viewport) {
        if (eye == null || target == null) throw new ViewException("setCamera: an eye and a target, not null");
        exact(eye, 3, "setCamera eye");
        exact(target, 3, "setCamera target");
        exact(up, 3, "setCamera up");
        MemorySegment p = live(c("look_at"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment e = arena.allocateFrom(ValueLayout.JAVA_DOUBLE, eye);
            MemorySegment t = arena.allocateFrom(ValueLayout.JAVA_DOUBLE, target);
            MemorySegment u = up == null ? MemorySegment.NULL : arena.allocateFrom(ValueLayout.JAVA_FLOAT, up);
            ok(call(() -> (boolean) lib.lookAt.invoke(p, viewport, e, t, u)), "setCamera");
        }
    }

    /** {@link #camera(int)} of viewport 0. */
    public CameraLook camera() { return camera(0); }

    /**
     * Viewport {@code viewport}'s camera in {@link #setCamera}'s words (view ABI 1.40): its eye, what it looks at and its
     * screen up. The library refuses a viewport past the last, in its own words.
     */
    public CameraLook camera(int viewport) {
        MemorySegment p = live(c("looking_at"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment e = arena.allocate(ValueLayout.JAVA_DOUBLE, 3);
            MemorySegment t = arena.allocate(ValueLayout.JAVA_DOUBLE, 3);
            MemorySegment u = arena.allocate(ValueLayout.JAVA_FLOAT, 3);
            ok(call(() -> (boolean) lib.lookingAt.invoke(p, viewport, e, t, u)), "camera");
            return new CameraLook(e.toArray(ValueLayout.JAVA_DOUBLE), t.toArray(ValueLayout.JAVA_DOUBLE), u.toArray(ValueLayout.JAVA_FLOAT));
        }
    }

    /** {@link #project(double[], int)} on viewport 0. */
    public double[] project(double[] point) { return project(point, 0); }

    /**
     * Where world point {@code point} is on viewport {@code viewport} (view ABI 1.44): its pixel {x, y} in physical pixels
     * from the viewport's top left, y down -- the pixel {@link #pick(int, int, int)} reads at the point -- as the next frame
     * draws it. Not clipped to the viewport; null behind the eye. The library refuses a viewport past the last or a point
     * not finite, in its own words.
     */
    public double[] project(double[] point, int viewport) {
        if (point == null) throw new ViewException("project point: 3 numbers, not null");
        exact(point, 3, "project point");
        MemorySegment p = live(c("project_in"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment at = arena.allocateFrom(ValueLayout.JAVA_DOUBLE, point);
            MemorySegment out = arena.allocate(ValueLayout.JAVA_DOUBLE, 2);
            ok(call(() -> (boolean) lib.projectIn.invoke(p, viewport, at, out)), "project");
            double[] pixel = out.toArray(ValueLayout.JAVA_DOUBLE);
            return Double.isNaN(pixel[0]) || Double.isNaN(pixel[1]) ? null : pixel;
        }
    }

    /** {@link #showFeMesh(float[], int[], String, FeMeshOptions)} uncoloured, with no edges. */
    public FeMesh showFeMesh(float[] nodes, int[] elements, String kind) {
        return showFeMesh(nodes, elements, kind, null);
    }

    /**
     * A finite-element mesh (view ABI 1.45, OCCT's MeshVS): {@code nodes} three floats a node, {@code elements} its
     * elements' node numbers, element after element, of {@code kind} ("tri3", "quad4", "tet4", "hex8", "wedge6",
     * "pyramid5", numbered as VTK's linear cells, or the quadratic tri6 .. pyramid13, numbered as VTK's quadratic cells,
     * drawn curved) -- or
     * {@link FeMeshOptions#kinds}, one an element. Its outer faces are
     * drawn (a volume element's where no other element shares them), coloured as {@code options} says. A {@link FeMesh}
     * whose {@link FeMesh#range} is the range used, for {@link #showColourScale} to match. The library refuses where it
     * draws no vertex colours (the render view library) and a node number past the last, in its own words.
     */
    public FeMesh showFeMesh(float[] nodes, int[] elements, String kind, FeMeshOptions options) {
        FeMeshOptions o = options == null ? new FeMeshOptions() : options;
        String what = "showFeMesh";
        if (o.values != null && o.elementValues != null) throw new ViewException(what + ": give values a node or elementValues, not both");
        if (nodes == null || nodes.length == 0 || nodes.length % 3 != 0) {
            throw new ViewException(what + ": nodes is three numbers a node, not " + (nodes == null ? 0 : nodes.length));
        }
        if (elements == null) throw new ViewException(what + ": elements, not null");
        int nodeCount = nodes.length / 3;
        int ramp = rampOf(o.ramp, what);
        int elementCount;
        int elementKind = 0;
        int[] kinds = null;
        if (o.kinds != null) {
            kinds = new int[o.kinds.length];
            for (int i = 0; i < kinds.length; i++) kinds[i] = named(FE_KINDS, o.kinds[i], what + ": element kind");
            elementCount = kinds.length;
        } else {
            elementKind = named(FE_KINDS, kind, what + ": element kind");
            int per = FE_NODES[elementKind];
            if (elements.length == 0 || elements.length % per != 0) {
                throw new ViewException(what + ": " + elements.length + " node numbers are no whole " + kind + " elements of " + per);
            }
            elementCount = elements.length / per;
        }
        if (o.values != null && o.values.length != nodeCount) {
            throw new ViewException(what + ": " + o.values.length + " values for " + nodeCount + " nodes");
        }
        if (o.elementValues != null && o.elementValues.length != elementCount) {
            throw new ViewException(what + ": " + o.elementValues.length + " element values for " + elementCount + " elements");
        }
        if (o.range != null) {
            exact(o.range, 2, what + " range");
            if (!(o.range[0] < o.range[1])) throw new ViewException(what + ": range " + o.range[0] + ".." + o.range[1] + ": the smaller first, not equal");
        }
        if (o.displacements != null && o.displacements.length != nodes.length) {
            throw new ViewException(what + ": " + o.displacements.length + " displacement numbers for " + nodeCount + " nodes, not three a node");
        }
        if (!(o.deformScale >= 0) || Float.isInfinite(o.deformScale)) {
            throw new ViewException(what + ": deformScale " + o.deformScale + ": 0 (auto) or more, not negative");
        }
        if (o.bands < 0 || o.bands > 256) throw new ViewException(what + ": " + o.bands + " bands: 0 (smooth) to 256");
        MemorySegment p = live(c("show_fe_mesh"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment m = arena.allocate(FE_MESH);
            m.set(ValueLayout.JAVA_INT, off(FE_MESH, "size"), (int) FE_MESH.byteSize());
            m.set(ValueLayout.JAVA_INT, off(FE_MESH, "node_count"), nodeCount);
            m.set(ValueLayout.ADDRESS, off(FE_MESH, "nodes"), floats(arena, nodes));
            m.set(ValueLayout.ADDRESS, off(FE_MESH, "elements"), elements.length == 0 ? MemorySegment.NULL : arena.allocateFrom(ValueLayout.JAVA_INT, elements));
            m.set(ValueLayout.JAVA_INT, off(FE_MESH, "element_count"), elementCount);
            m.set(ValueLayout.JAVA_INT, off(FE_MESH, "element_kind"), elementKind);
            if (kinds != null && kinds.length > 0) m.set(ValueLayout.ADDRESS, off(FE_MESH, "element_kinds"), arena.allocateFrom(ValueLayout.JAVA_INT, kinds));
            m.set(ValueLayout.ADDRESS, off(FE_MESH, "values"), floats(arena, o.values));
            m.set(ValueLayout.ADDRESS, off(FE_MESH, "element_values"), floats(arena, o.elementValues));
            m.set(ValueLayout.JAVA_INT, off(FE_MESH, "ramp"), ramp);
            m.set(ValueLayout.JAVA_INT, off(FE_MESH, "edges"), o.edges ? 1 : 0);
            if (o.range != null) MemorySegment.copy(o.range, 0, m, ValueLayout.JAVA_FLOAT, off(FE_MESH, "range"), 2);
            m.set(ValueLayout.ADDRESS, off(FE_MESH, "displacements"), floats(arena, o.displacements));
            m.set(ValueLayout.JAVA_FLOAT, off(FE_MESH, "deform_scale"), o.deformScale);
            m.set(ValueLayout.JAVA_INT, off(FE_MESH, "bands"), o.bands);
            MemorySegment out = arena.allocate(ValueLayout.JAVA_FLOAT, 2);
            int id = call(() -> (int) lib.showFeMesh.invoke(p, m, out));
            if (id == 0) throw lib.failure(what);
            FeMesh item = new FeMesh(this, id, out.toArray(ValueLayout.JAVA_FLOAT));
            items.put(id, item);
            return item;
        }
    }

    /** {@link #showFeVectors(float[], float[], FeVectorsOptions)} rainbow over the magnitudes' own range, scaled to fit. */
    public FeMesh showFeVectors(float[] points, float[] vectors) {
        return showFeVectors(points, vectors, null);
    }

    /**
     * A vector a point as arrows (view ABI 1.45, OCCT's MeshVS_VectorPrsBuilder): from each of {@code points} (three
     * floats a point) along its one of {@code vectors} (as many), {@code |v| * scale} long, each in the colour its
     * magnitude takes on the ramp -- or all in one colour -- as {@code options} says. A zero or NaN vector draws
     * nothing. A {@link FeMesh} whose {@link FeMesh#range} is the magnitudes' range used, for {@link #showColourScale}
     * to match. The library refuses where it draws no vertex colours (the render view library), in its own words.
     */
    public FeMesh showFeVectors(float[] points, float[] vectors, FeVectorsOptions options) {
        FeVectorsOptions o = options == null ? new FeVectorsOptions() : options;
        String what = "showFeVectors";
        if (points == null || points.length == 0 || points.length % 3 != 0) {
            throw new ViewException(what + ": points is three numbers a point, not " + (points == null ? 0 : points.length));
        }
        int n = vectors == null ? 0 : vectors.length;
        if (n != points.length) throw new ViewException(what + ": " + n / 3 + " vectors for " + points.length / 3 + " points");
        int ramp = rampOf(o.ramp, what);
        if (o.colour != null && o.colourName != null) throw new ViewException(what + ": give colour or colourName, not both");
        float[] rgb = o.colourName != null ? lib.colour(o.colourName) : exact(o.colour, 3, what + " colour");
        if (!(o.scale >= 0) || Float.isInfinite(o.scale)) throw new ViewException(what + ": scale " + o.scale + ": 0 (auto) or more, not negative");
        if (o.range != null) {
            exact(o.range, 2, what + " range");
            if (!(o.range[0] < o.range[1])) throw new ViewException(what + ": range " + o.range[0] + ".." + o.range[1] + ": the smaller first, not equal");
        }
        MemorySegment p = live(c("show_fe_vectors"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment m = arena.allocate(FE_VECTORS);
            m.set(ValueLayout.JAVA_INT, off(FE_VECTORS, "size"), (int) FE_VECTORS.byteSize());
            m.set(ValueLayout.JAVA_INT, off(FE_VECTORS, "point_count"), points.length / 3);
            m.set(ValueLayout.ADDRESS, off(FE_VECTORS, "points"), floats(arena, points));
            m.set(ValueLayout.ADDRESS, off(FE_VECTORS, "vectors"), floats(arena, vectors));
            m.set(ValueLayout.JAVA_INT, off(FE_VECTORS, "ramp"), ramp);
            if (rgb != null) {
                m.set(ValueLayout.JAVA_INT, off(FE_VECTORS, "has_rgb"), 1);
                MemorySegment.copy(rgb, 0, m, ValueLayout.JAVA_FLOAT, off(FE_VECTORS, "rgb"), 3);
            }
            m.set(ValueLayout.JAVA_FLOAT, off(FE_VECTORS, "scale"), o.scale);
            if (o.range != null) MemorySegment.copy(o.range, 0, m, ValueLayout.JAVA_FLOAT, off(FE_VECTORS, "range"), 2);
            MemorySegment out = arena.allocate(ValueLayout.JAVA_FLOAT, 2);
            int id = call(() -> (int) lib.showFeVectors.invoke(p, m, out));
            if (id == 0) throw lib.failure(what);
            FeMesh item = new FeMesh(this, id, out.toArray(ValueLayout.JAVA_FLOAT));
            items.put(id, item);
            return item;
        }
    }

    /** {@link #showColourScale(float[], Anchor, float, float, ColourScaleOptions)} at the window's top right, rainbow. */
    public Overlay showColourScale(float[] range) {
        return showColourScale(range, Anchor.TOP_RIGHT, 0, 0, null);
    }

    /** {@link #showColourScale(float[], Anchor, float, float, ColourScaleOptions)} with the default options. */
    public Overlay showColourScale(float[] range, Anchor anchor, float x, float y) {
        return showColourScale(range, anchor, x, y, null);
    }

    /**
     * A colour scale over the window (view ABI 1.45, OCCT's AIS_ColorScale): the ramp's bar, {@code range[0]} at its
     * bottom and {@code range[1]} at its top (a {@link FeMesh#range}), values beside it and a title over it, white on a
     * dark box hung {@code x}, {@code y} pixels inward from {@code anchor}. An {@link Overlay}: moved and removed as one.
     * The library refuses where it draws no overlay images (the terminal and render view libraries).
     */
    public Overlay showColourScale(float[] range, Anchor anchor, float x, float y, ColourScaleOptions options) {
        ColourScaleOptions o = options == null ? new ColourScaleOptions() : options;
        String what = "showColourScale";
        if (range == null) throw new ViewException(what + " range: 2 numbers, not null");
        exact(range, 2, what + " range");
        exact(o.bar, 2, what + " bar");
        Anchor a = anchorOf(anchor, what);
        int ramp = rampOf(o.ramp, what);
        if (o.title != null && o.title.indexOf('\0') >= 0) throw new ViewException(what + ": a NUL character cannot be shown (the C string ends there)");
        MemorySegment p = live(c("show_colour_scale"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment s = arena.allocate(COLOUR_SCALE);
            s.set(ValueLayout.JAVA_INT, off(COLOUR_SCALE, "size"), (int) COLOUR_SCALE.byteSize());
            s.set(ValueLayout.JAVA_INT, off(COLOUR_SCALE, "ramp"), ramp);
            MemorySegment.copy(range, 0, s, ValueLayout.JAVA_FLOAT, off(COLOUR_SCALE, "range"), 2);
            s.set(ValueLayout.JAVA_INT, off(COLOUR_SCALE, "anchor"), a.code);
            s.set(ValueLayout.JAVA_INT, off(COLOUR_SCALE, "labels"), o.labels);
            MemorySegment.copy(new float[]{x, y}, 0, s, ValueLayout.JAVA_FLOAT, off(COLOUR_SCALE, "offset"), 2);
            if (o.bar != null) MemorySegment.copy(o.bar, 0, s, ValueLayout.JAVA_FLOAT, off(COLOUR_SCALE, "bar"), 2);
            s.set(ValueLayout.JAVA_FLOAT, off(COLOUR_SCALE, "text_height"), o.textSize);
            s.set(ValueLayout.JAVA_INT, off(COLOUR_SCALE, "order"), o.order);
            s.set(ValueLayout.ADDRESS, off(COLOUR_SCALE, "title"), o.title == null ? MemorySegment.NULL : arena.allocateFrom(o.title));
            s.set(ValueLayout.JAVA_INT, off(COLOUR_SCALE, "bands"), o.bands);
            return overlay(call(() -> (int) lib.showColourScale.invoke(p, s)), null, a, what);
        }
    }

    /** The view cube's faces by name (CADACLYSM_VIEW_CUBE_*, 1.45). */
    static final Map<String, Integer> CUBE_FACES = Map.of("top", 1, "bottom", 2, "front", 3, "back", 4, "right", 5, "left", 6);

    private Overlay showOrientation(String what, Anchor anchor, float x, float y, float side, int order) {
        Anchor a = anchorOf(anchor, what);
        boolean cube = what.equals("showViewCube");
        MemorySegment p = live(c(cube ? "show_view_cube" : "show_trihedron"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment s = arena.allocate(ORIENTATION);
            s.set(ValueLayout.JAVA_INT, off(ORIENTATION, "size"), (int) ORIENTATION.byteSize());
            s.set(ValueLayout.JAVA_INT, off(ORIENTATION, "anchor"), a.code);
            MemorySegment.copy(new float[]{x, y}, 0, s, ValueLayout.JAVA_FLOAT, off(ORIENTATION, "offset"), 2);
            s.set(ValueLayout.JAVA_FLOAT, off(ORIENTATION, "side"), side);
            s.set(ValueLayout.JAVA_INT, off(ORIENTATION, "order"), order);
            return overlay(call(() -> (int) (cube ? lib.showViewCube : lib.showTrihedron).invoke(p, s)), null, a, what);
        }
    }

    /** {@link #showViewCube(Anchor, float, float, float, int)} at the window's top right, the library's 96 pixels. */
    public Overlay showViewCube() {
        return showViewCube(Anchor.TOP_RIGHT, 0, 0, 0, 0);
    }

    /**
     * A view cube over the window (view ABI 1.45, OCCT's AIS_ViewCube): a cube in the world's axes, each face named,
     * turning with the camera, {@code side} pixels square (0: 96) hung {@code x}, {@code y} pixels inward from
     * {@code anchor}, in {@code order}. A pick over one of its faces answers the cube's id with {@code overlay} true and
     * {@code face} the face (a {@link CubeFace} code; pass it to {@link #aimCubeFace(int)}); beside its faces a pick goes
     * through. An {@link Overlay}: moved and removed as one. The library refuses where it draws no overlay images (the
     * terminal and render view libraries).
     */
    public Overlay showViewCube(Anchor anchor, float x, float y, float side, int order) {
        return showOrientation("showViewCube", anchor, x, y, side, order);
    }

    /** {@link #showTrihedron(Anchor, float, float, float, int)} at the window's bottom left, the library's 80 pixels. */
    public Overlay showTrihedron() {
        return showTrihedron(Anchor.BOTTOM_LEFT, 0, 0, 0, 0);
    }

    /**
     * The world's axes over the window (view ABI 1.45, OCCT's AIS_Trihedron as a corner widget): X red, Y green, Z blue,
     * turning with the camera, {@code side} pixels square (0: 80) hung {@code x}, {@code y} pixels inward from
     * {@code anchor}. A pick goes through it. An {@link Overlay}. The library refuses where it draws no overlay images.
     */
    public Overlay showTrihedron(Anchor anchor, float x, float y, float side, int order) {
        return showOrientation("showTrihedron", anchor, x, y, side, order);
    }

    /** Viewport 0's camera turned to look square into view cube face {@code face} (view ABI 1.45). */
    public void aimCubeFace(CubeFace face) {
        if (face == null) throw new ViewException("aimCubeFace: face is null");
        aimCubeFace(face.code);
    }

    /**
     * As {@link #aimCubeFace(CubeFace)} with the number a pick over the cube answered in {@code face}; a number past the
     * six, or a camera that cannot be aimed (a fixed one), is the library's refusal.
     */
    public void aimCubeFace(int face) {
        MemorySegment p = live(c("aim_cube_face"));
        ok(call(() -> (boolean) lib.aimCubeFace.invoke(p, face)), "aimCubeFace");
    }

    /** As {@link #aimCubeFace(CubeFace)} with the face's name ("top", "front", ...); an unknown name is refused here. */
    public void aimCubeFace(String name) {
        aimCubeFace(named(CUBE_FACES, name, "aimCubeFace: face"));
    }

    public void setViewports(List<Viewport> list) {
        List<Integer> grids = new ArrayList<>();
        for (Viewport v : list) {
            exact(v.rect(), 4, "viewport rect");
            exact(v.view(), 16, "viewport view");
            exact(v.projection(), 16, "viewport projection");
            exact(v.eye(), 3, "viewport eye");
            grids.add(named(GRIDS, v.grid() == null ? "none" : v.grid(), "grid"));
        }
        MemorySegment p = live(c("set_viewports"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment all = arena.allocate(VIEWPORT, list.size());
            for (int i = 0; i < list.size(); i++) {
                Viewport v = list.get(i);
                MemorySegment one = all.asSlice(i * VIEWPORT.byteSize(), VIEWPORT.byteSize());
                one.set(ValueLayout.JAVA_INT, off(VIEWPORT, "size"), (int) VIEWPORT.byteSize());
                MemorySegment.copy(v.rect(), 0, one, ValueLayout.JAVA_INT, off(VIEWPORT, "rect"), 4);
                MemorySegment.copy(v.view(), 0, one, ValueLayout.JAVA_FLOAT, off(VIEWPORT, "view"), 16);
                MemorySegment.copy(v.projection(), 0, one, ValueLayout.JAVA_FLOAT, off(VIEWPORT, "projection"), 16);
                MemorySegment.copy(v.eye(), 0, one, ValueLayout.JAVA_FLOAT, off(VIEWPORT, "eye"), 3);
                one.set(ValueLayout.JAVA_INT, off(VIEWPORT, "grid"), grids.get(i));
                one.set(ValueLayout.JAVA_INT, off(VIEWPORT, "layer_mask"), v.layerMask());
            }
            ok(call(() -> (boolean) lib.setViewports.invoke(p, all, list.size())), "viewports");
        }
    }

    /** surfaces, edges, curves, isocurves, grid or text. */
    public void setLayer(String name, boolean on) {
        int which = named(LAYERS, name, "layer");
        MemorySegment p = live(c("set_layer"));
        ok(call(() -> (boolean) lib.setLayer.invoke(p, which, on)), "layer");
    }

    /** User layer {@code layer}, 0..31, on or off in every viewport (all start on); see {@link Item#userLayer}. A layer past 31 is refused. */
    public void setUserLayer(int layer, boolean on) {
        MemorySegment p = live(c("set_user_layer"));
        ok(call(() -> (boolean) lib.setUserLayer.invoke(p, layer, on)), "userLayer");
    }

    /** The clear colour as text: {@code "#rgb"}, {@code "#rrggbb"} or a CSS colour name. */
    public void setBackground(String rgb) {
        if (rgb == null) throw new ViewException("background: 3 numbers, not none");
        setBackground(lib.colour(rgb));
    }

    /** Three numbers, the clear colour. */
    public void setBackground(float[] rgb) {
        if (rgb == null) throw new ViewException("background: 3 numbers, not none");
        exact(rgb, 3, "background");
        MemorySegment p = live(c("set_background"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment colour = floats(arena, rgb);
            call(() -> lib.setBackground.invoke(p, colour));
            String why = lib.lastErrorText();
            if (!why.isEmpty()) throw new ViewException(why);
        }
    }

    public String surfaces() {
        MemorySegment p = live(c("surfaces"));
        return call(() -> (int) lib.surfaces.invoke(p)) == 1 ? "triangles" : "exact";
    }

    public void setSurfaces(String name) {
        int which = named(SURFACES, name, "surfaces");
        MemorySegment p = live(c("set_surfaces"));
        ok(call(() -> (boolean) lib.setSurfaces.invoke(p, which)), "surfaces");
    }

    /** How plain parts are lit, as Python's View.lighting: "headlight" (the default) or "studio". */
    public String lighting() {
        MemorySegment p = live(c("lighting"));
        return call(() -> (int) lib.lighting.invoke(p)) == 1 ? "studio" : "headlight";
    }

    /**
     * "headlight" -- whatever faces the camera is bright -- or "studio", a key light fixed above the
     * scene with an ambient and a camera fill. Another name is refused before the library is called.
     */
    public void setLighting(String name) {
        int which = named(LIGHTING, name, "lighting");
        MemorySegment p = live(c("set_lighting"));
        ok(call(() -> (boolean) lib.setLighting.invoke(p, which)), "lighting");
    }

    /** Whether a textured material draws its texture (view ABI 1.33), as Python's View.textures: true by default. */
    public boolean textures() {
        MemorySegment p = live(c("textures"));
        return call(() -> (boolean) lib.textures.invoke(p));
    }

    /**
     * Draw each textured material's texture ({@code true}, the default) or each part in its colour. The terminal
     * and render-view libraries take it and draw colours either way.
     */
    public void setTextures(boolean on) {
        MemorySegment p = live(c("set_textures"));
        ok(call(() -> (boolean) lib.setTextures.invoke(p, on)), "textures");
    }

    /** The frames {@link #setSamples(int)} set (view ABI 1.41; 0: automatic). */
    public int samples() {
        MemorySegment p = live(c("samples"));
        return call(() -> (int) lib.samples.invoke(p));
    }

    /**
     * How many frames a resting view and an image average, at most 256 (view ABI 1.41): translucency (a hashed alpha
     * test) converges to the exact blend and the edges are anti-aliased. 0, the default: 16 where something is
     * translucent, one where nothing is. The terminal and render view libraries refuse it.
     */
    public void setSamples(int samples) {
        MemorySegment p = live(c("set_samples"));
        ok(call(() -> (boolean) lib.setSamples.invoke(p, samples)), "samples");
    }

    /**
     * The colour every edge draws in: {@code rgb} ({@code "#rgb"}, {@code "#rrggbb"} or a CSS colour
     * name), or with {@code fromPart} each part's own colour, brightened so an edge reads over its
     * faces. An item's {@link Item#setEdgeColour(String)} draws over it.
     */
    public void setEdgeColour(String rgb, boolean fromPart) { setLineColour(LAYER_EDGES, "setEdgeColour", rgb, fromPart); }
    /** {@link #setEdgeColour(String, boolean)}, not each part's own colour. */
    public void setEdgeColour(String rgb) { setEdgeColour(rgb, false); }
    /** {@link #setEdgeColour(String, boolean)} with three numbers in 0..1. */
    public void setEdgeColour(float[] rgb, boolean fromPart) { setLineColour(LAYER_EDGES, "setEdgeColour", rgb, fromPart); }
    /** The edges' colour in use. */
    public LineColour edgeColour() { return lineColourOf(LAYER_EDGES); }

    /** The colour every curve (a curves or lines item's) draws in: {@code rgb}, or with {@code fromPart} each part's own colour -- the default. */
    public void setCurveColour(String rgb, boolean fromPart) { setLineColour(LAYER_CURVES, "setCurveColour", rgb, fromPart); }
    /** {@link #setCurveColour(String, boolean)}, not each part's own colour. */
    public void setCurveColour(String rgb) { setCurveColour(rgb, false); }
    /** {@link #setCurveColour(String, boolean)} with three numbers in 0..1. */
    public void setCurveColour(float[] rgb, boolean fromPart) { setLineColour(LAYER_CURVES, "setCurveColour", rgb, fromPart); }
    /** The curves' colour in use. */
    public LineColour curveColour() { return lineColourOf(LAYER_CURVES); }

    /** The colour every isocurve draws in: {@code rgb}, or with {@code fromPart} each part's own colour. */
    public void setIsocurveColour(String rgb, boolean fromPart) { setLineColour(LAYER_ISOCURVES, "setIsocurveColour", rgb, fromPart); }
    /** {@link #setIsocurveColour(String, boolean)}, not each part's own colour. */
    public void setIsocurveColour(String rgb) { setIsocurveColour(rgb, false); }
    /** {@link #setIsocurveColour(String, boolean)} with three numbers in 0..1. */
    public void setIsocurveColour(float[] rgb, boolean fromPart) { setLineColour(LAYER_ISOCURVES, "setIsocurveColour", rgb, fromPart); }
    /** The isocurves' colour in use. */
    public LineColour isocurveColour() { return lineColourOf(LAYER_ISOCURVES); }

    private void setLineColour(int layer, String what, String rgb, boolean fromPart) {
        if (rgb == null) throw new ViewException(what + ": a colour, not none");
        setLineColour(layer, what, lib.colour(rgb), fromPart);
    }

    private void setLineColour(int layer, String what, float[] rgb, boolean fromPart) {
        if (rgb == null) throw new ViewException(what + ": 3 numbers, not none");
        exact(rgb, 3, what);
        MemorySegment p = live(c("set_line_colour"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment colour = floats(arena, rgb);
            ok(call(() -> (boolean) lib.setLineColour.invoke(p, layer, colour, fromPart ? 1 : 0)), what);
        }
    }

    private LineColour lineColourOf(int layer) {
        MemorySegment p = live(c("line_colour"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment colour = arena.allocate(ValueLayout.JAVA_FLOAT, 3);
            MemorySegment fromPart = arena.allocate(ValueLayout.JAVA_INT);
            ok(call(() -> (boolean) lib.lineColour.invoke(p, layer, colour, fromPart)), "lineColour");
            return new LineColour(colour.toArray(ValueLayout.JAVA_FLOAT), fromPart.get(ValueLayout.JAVA_INT, 0) != 0);
        }
    }

    /** The view-wide occluded style; "solid" and "off" items never use it. */
    public void setOccludedStyle(OccludedStyle style) {
        if (style.colour() != null && style.colour().length != 3) throw new ViewException("occludedStyle: colour is 3 numbers in 0..1");
        MemorySegment p = live(c("set_occluded_style"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment raw = arena.allocate(OCCLUDED_STYLE);
            raw.set(ValueLayout.JAVA_INT, off(OCCLUDED_STYLE, "size"), (int) OCCLUDED_STYLE.byteSize());
            raw.set(ValueLayout.JAVA_FLOAT, off(OCCLUDED_STYLE, "dash"), style.dash());
            raw.set(ValueLayout.JAVA_FLOAT, off(OCCLUDED_STYLE, "gap"), style.gap());
            raw.set(ValueLayout.JAVA_FLOAT, off(OCCLUDED_STYLE, "dim"), style.dim());
            raw.set(ValueLayout.JAVA_INT, off(OCCLUDED_STYLE, "has_colour"), style.colour() == null ? 0 : 1);
            if (style.colour() != null) {
                for (int i = 0; i < 3; i++) raw.set(ValueLayout.JAVA_FLOAT, off(OCCLUDED_STYLE, "colour") + 4L * i, style.colour()[i]);
            }
            ok(call(() -> (boolean) lib.setOccludedStyle.invoke(p, raw)), "occludedStyle");
        }
    }

    /** {@link #setPointStateColours(float[], float[], float[])}: every state's default. */
    public void setPointStateColours() { setPointStateColours((float[]) null, null, null); }

    /**
     * {@link #setPointStateColours(float[], float[], float[])} with colour text ({@code "#rgb"},
     * {@code "#rrggbb"} or a CSS colour name); null restores that state's default.
     */
    public void setPointStateColours(String hover, String selected, String first) {
        setPointStateColours(lib.colour(hover), lib.colour(selected), lib.colour(first));
    }

    /** The colours hover, selected and first points draw in, three numbers 0..1 each; null restores that state's default. */
    public void setPointStateColours(float[] hover, float[] selected, float[] first) {
        exact(hover, 3, "pointStateColours hover");
        exact(selected, 3, "pointStateColours selected");
        exact(first, 3, "pointStateColours first");
        try (Arena arena = Arena.ofConfined()) {
            voidCall("set_point_state_colours", lib.setPointStateColours, floats(arena, hover), floats(arena, selected), floats(arena, first));
        }
    }

    /** {@link #setViewportLabel(int, String, float[])} in the default colour (white). */
    public void setViewportLabel(int viewport, String text) { setViewportLabel(viewport, text, (float[]) null); }

    /**
     * {@link #setViewportLabel(int, String, float[])} with colour text ({@code "#rgb"},
     * {@code "#rrggbb"} or a CSS colour name); null is white.
     */
    public void setViewportLabel(int viewport, String text, String colour) {
        if (text != null && text.indexOf('\0') >= 0) throw nulLabel(text);
        setViewportLabel(viewport, text, lib.colour(colour));
    }

    private static ViewException nulLabel(String text) {
        return new ViewException("viewport label \"" + text + "\": a NUL character cannot be shown (the C string ends there)");
    }

    /** Names viewport {@code viewport} top left inside it in {@code colour} (three numbers 0..1; null: white); null text clears it. */
    public void setViewportLabel(int viewport, String text, float[] colour) {
        if (text != null && text.indexOf('\0') >= 0) throw nulLabel(text);
        exact(colour, 3, "viewportLabel colour");
        MemorySegment p = live(c("set_viewport_label"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment t = text == null ? MemorySegment.NULL : arena.allocateFrom(text);
            MemorySegment col = floats(arena, colour);
            ok(call(() -> (boolean) lib.setViewportLabel.invoke(p, viewport, t, col)), "viewportLabel");
        }
    }

    /**
     * {@link #setViewportBorder(int, float[])} with colour text ({@code "#rgb"}, {@code "#rrggbb"}
     * or a CSS colour name); null clears it.
     */
    public void setViewportBorder(int viewport, String colour) { setViewportBorder(viewport, lib.colour(colour)); }

    /** Frames viewport {@code viewport} one point inside its edge in {@code colour} (three numbers 0..1); null clears it. */
    public void setViewportBorder(int viewport, float[] colour) {
        exact(colour, 3, "viewportBorder colour");
        MemorySegment p = live(c("set_viewport_border"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment col = floats(arena, colour);
            ok(call(() -> (boolean) lib.setViewportBorder.invoke(p, viewport, col)), "viewportBorder");
        }
    }

    /** The view's occluded style, the defaults as their values. */
    public OccludedStyle occludedStyle() {
        MemorySegment p = live(c("occluded_style"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment raw = arena.allocate(OCCLUDED_STYLE);
            raw.set(ValueLayout.JAVA_INT, off(OCCLUDED_STYLE, "size"), (int) OCCLUDED_STYLE.byteSize());
            ok(call(() -> (boolean) lib.occludedStyle.invoke(p, raw)), "occludedStyle");
            float[] colour = null;
            if (raw.get(ValueLayout.JAVA_INT, off(OCCLUDED_STYLE, "has_colour")) != 0) {
                colour = new float[3];
                for (int i = 0; i < 3; i++) colour[i] = raw.get(ValueLayout.JAVA_FLOAT, off(OCCLUDED_STYLE, "colour") + 4L * i);
            }
            return new OccludedStyle(raw.get(ValueLayout.JAVA_FLOAT, off(OCCLUDED_STYLE, "dash")),
                    raw.get(ValueLayout.JAVA_FLOAT, off(OCCLUDED_STYLE, "gap")), raw.get(ValueLayout.JAVA_FLOAT, off(OCCLUDED_STYLE, "dim")), colour);
        }
    }

    // -- the timeline (1.7): one per view, shared by whatever it shows

    /** {@link #play(double)} at normal speed. */
    public void play() {
        play(1.0);
    }

    /** Play the timeline at {@code speed} times real time, from where it is (from the start once it has ended). */
    public void play(double speed) {
        MemorySegment p = live(c("timeline_play"));
        ok(call(() -> (boolean) lib.timelinePlay.invoke(p, speed)), "play");
    }

    public void pause() {
        MemorySegment p = live(c("timeline_pause"));
        ok(call(() -> (boolean) lib.timelinePause.invoke(p)), "pause");
    }

    /** Jump to {@code seconds} into the timeline (clamped to its length); the next draw shows it. */
    public void seek(double seconds) {
        MemorySegment p = live(c("timeline_seek"));
        ok(call(() -> (boolean) lib.timelineSeek.invoke(p, seconds)), "seek");
    }

    /**
     * Plays {@code animation} on the timeline: each binding gives a target of the animation the item (and node) it
     * moves. Returns the track's id (1 or more). The view plays its own copy, so the animation may be closed at
     * once. Refused as the library words it: no such item or node, a target bound twice, a scaled node. Seek and
     * draw to see it; {@link #removeTrack} puts back what it moved.
     */
    public int playAnimation(Blacksmith.Animation animation, List<AnimationBinding> bindings) {
        Objects.requireNonNull(bindings, "bindings");
        int n = bindings.size();
        MemorySegment p = live(c("play_animation"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment array = MemorySegment.NULL;
            if (n > 0) {
                array = arena.allocate(ANIMATION_BINDING, n);
                for (int k = 0; k < n; k++) {
                    AnimationBinding b = bindings.get(k);
                    if (b == null) throw new ViewException("binding " + k + ": is null");
                    if (b.target() == null || b.target().indexOf('\0') >= 0) {
                        throw new ViewException("binding " + k + ": the target is not a name without a NUL");
                    }
                    if (b.item() < 0) throw new ViewException("binding " + k + ": item " + Integer.toUnsignedString(b.item()) + " is not a view item");
                    if (b.node() != null && b.node() < 0) throw new ViewException("binding " + k + ": node " + b.node() + " is not a node");
                    MemorySegment slot = array.asSlice(k * ANIMATION_BINDING.byteSize(), ANIMATION_BINDING.byteSize());
                    slot.set(ValueLayout.ADDRESS, off(ANIMATION_BINDING, "target"), arena.allocateFrom(b.target()));
                    slot.set(ValueLayout.JAVA_INT, off(ANIMATION_BINDING, "item"), b.item());
                    slot.set(ValueLayout.JAVA_INT, off(ANIMATION_BINDING, "node"), b.node() == null ? ALL_NODES : b.node());
                }
            }
            MemorySegment a = animation == null ? MemorySegment.NULL : animation.handle();
            MemorySegment bs = array;
            int track = call(() -> (int) lib.playAnimation.invoke(p, a, bs, n));
            if (track == 0) throw lib.failure("playAnimation");
            return track;
        }
    }

    /** Takes the track {@link #playAnimation} returned off the timeline, putting back what it moved; a track already gone is refused. */
    public void removeTrack(int track) {
        MemorySegment p = live(c("timeline_remove"));
        ok(call(() -> (boolean) lib.timelineRemove.invoke(p, track)), "removeTrack");
    }

    /** {@link #setLoop(boolean)} on. */
    public void setLoop() {
        setLoop(true);
    }

    /** Whether the timeline starts over at its end. */
    public void setLoop(boolean on) {
        MemorySegment p = live(c("timeline_set_loop"));
        ok(call(() -> (boolean) lib.timelineSetLoop.invoke(p, on)), "loop");
    }

    /** Seconds into the timeline, as of the last draw. */
    public double time() {
        MemorySegment p = live(c("timeline_time"));
        return call(() -> (double) lib.timelineTime.invoke(p));
    }

    /** The timeline's length in seconds; 0 with nothing to play. */
    public double duration() {
        MemorySegment p = live(c("timeline_duration"));
        return call(() -> (double) lib.timelineDuration.invoke(p));
    }

    public boolean playing() {
        MemorySegment p = live(c("timeline_playing"));
        return call(() -> (boolean) lib.timelinePlaying.invoke(p));
    }

    /** What the timeline is doing, one line a track (for example "move 3 of 9 ..."); empty with no tracks. */
    public List<String> status() {
        MemorySegment p = live(c("timeline_status"));
        try (Arena arena = Arena.ofConfined()) {
            long n = call(() -> (long) lib.timelineStatus.invoke(p, MemorySegment.NULL, 0L));
            while (n != 0) {
                long capacity = n + 1;
                MemorySegment buf = arena.allocate(capacity);
                long got = call(() -> (long) lib.timelineStatus.invoke(p, buf, capacity));
                if (got < capacity) return got == 0 ? List.of() : List.of(buf.getString(0).split("\n", -1));
                n = got;   // the line grew between the calls: ask again with the new length
            }
            return List.of();
        }
    }

    public boolean needsDraw() {
        MemorySegment p = live(c("needs_draw"));
        return call(() -> (boolean) lib.needsDraw.invoke(p));
    }

    /** What the view has drawn (cadaclysm_view_stats, 1.25): an FPS counter read from it stays right while the scene is still. */
    public Stats stats() {
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment out = arena.allocate(STATS);
            out.set(ValueLayout.JAVA_INT, off(STATS, "size"), (int) STATS.byteSize());
            MemorySegment p = live(c("stats"));
            ok(call(() -> (boolean) lib.stats.invoke(p, out)), "stats");
            return new Stats(out.get(ValueLayout.JAVA_LONG, off(STATS, "frames_drawn")), out.get(ValueLayout.JAVA_FLOAT, off(STATS, "last_frame_ms")),
                    out.get(ValueLayout.JAVA_FLOAT, off(STATS, "last_gpu_ms")), out.get(ValueLayout.JAVA_LONG, off(STATS, "triangles")),
                    out.get(ValueLayout.JAVA_INT, off(STATS, "draw_calls")));
        }
    }

    // -- the rest

    /**
     * What is under pixel (x, y) of {@code viewport}, or null for nothing. A view never drawn
     * is drawn first: the library answers a pick from the frame it has drawn. A failure other
     * than "no answer yet" throws at once with the library's own message.
     */
    public Pick pick(int x, int y, int viewport) {
        if (!drawn) draw();
        MemorySegment p = live(c("request_pick_in"));
        voidCall("request_pick_in", lib.requestPickIn, viewport, x, y);
        String waiting = "";
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment out = arena.allocate(PICK);
            out.set(ValueLayout.JAVA_INT, off(PICK, "size"), (int) PICK.byteSize());
            out.set(ValueLayout.JAVA_INT, off(PICK, "viewport_label"), -1);
            out.set(ValueLayout.JAVA_INT, off(PICK, "segment"), SNAP_NO_EDGE);
            for (int i = 0; i < 200; i++) {
                draw();
                if (call(() -> (boolean) lib.pickResult.invoke(p, out))) return pickOf(out);
                waiting = lib.lastErrorText();
                if (!waiting.isEmpty() && !waiting.endsWith("no pick result")) throw new ViewException(waiting);
                sleep(10);
            }
        }
        throw new ViewException("pick: the answer never landed (" + (waiting.isEmpty() ? "no error reported" : waiting) + ")");
    }

    /**
     * The PMI item a pick landed on (view ABI 1.35, {@link #pmiAt}): the scene's {@link Item} and the item's
     * {@code index}, as the reader's PMI calls number it and {@link Item#setPmiHighlight} takes it.
     */
    public record PmiHit(Item scene, int index) {
    }

    /**
     * The PMI item {@code pick} landed on (view ABI 1.35): a segment of a scene's PMI lines, its label, or what lights it
     * each name that PMI item; null for anything else (a null pick too).
     */
    public PmiHit pmiAt(Pick pick) {
        MemorySegment p = live(c("pmi_at"));
        if (pick == null) return null;
        int segment = pick.segment() == null ? SNAP_NO_EDGE : pick.segment();
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment scene = arena.allocate(ValueLayout.JAVA_INT);
            int index = call(() -> (int) lib.pmiAt.invoke(p, pick.item(), segment, scene));
            int id = scene.get(ValueLayout.JAVA_INT, 0);
            if (index == PMI_NONE || id == 0) return null;
            Item item = items.get(id);
            return new PmiHit(item != null ? item : new Item(this, id, null), index);
        }
    }

    /**
     * The newest pick answer that has landed, without asking or waiting (Python's
     * {@code last_pick}): a click or tap in the view's own window ({@code pump} lands them as it
     * draws), a double click's ({@code clicks} 2), or one an {@code input} asked for, landed by the
     * draws after it. Empty while none has; a click on nothing is a Pick of item 0 (node and face
     * 0, no point); else the pick hit. Each answer is read once, and a newer one replaces one not
     * read yet. A failure other than "no answer yet" throws the library's own message.
     */
    public Optional<Pick> lastPick() {
        MemorySegment p = live(c("pick_result"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment out = arena.allocate(PICK);
            out.set(ValueLayout.JAVA_INT, off(PICK, "size"), (int) PICK.byteSize());
            out.set(ValueLayout.JAVA_INT, off(PICK, "viewport_label"), -1);
            out.set(ValueLayout.JAVA_INT, off(PICK, "segment"), SNAP_NO_EDGE);
            if (call(() -> (boolean) lib.pickResult.invoke(p, out))) return Optional.of(answerOf(out));
        }
        String waiting = lib.lastErrorText();
        if (!waiting.isEmpty() && !waiting.endsWith("no pick result")) throw new ViewException(waiting);
        return Optional.empty();
    }

    /**
     * How far a pick reaches for lines, curves, points and glyphs (view ABI 1.30), in points (times the screen density):
     * 0 restores the default, 4; others clamp to 1..32. Faces are always the pixel's. The library refuses a negative
     * size or one that is not finite, in its own words. The terminal and render view libraries keep it, but their picks
     * are face picks.
     */
    public void setPickAperture(float points) {
        MemorySegment p = live(c("set_pick_aperture"));
        ok(call(() -> (boolean) lib.setPickAperture.invoke(p, points)), "setPickAperture");
    }

    /**
     * Sets clip-plane slot {@code slot} (0..5, view ABI 1.31; see {@link ClipPlane}): what lies on the side the normal
     * points to is hidden, in every viewport; a point is drawn only where every set plane keeps it. Clips the surfaces,
     * edges, curves, lines, points, glyphs, picks and snaps; not the grid, text, images, overlays or the machining stock.
     * Other than three numbers for the point, normal or a colour is refused before the call; the library refuses a slot
     * past the last, a zero or not finite normal, a colour outside 0..1, a hatch without a cap, a negative spacing and a
     * width above 100 points, in its own words. The terminal and render view libraries draw no clip planes and refuse
     * every plane. 1.40: a cap below {@code capAlpha} 1 is screen-door translucent (0 reads as 1; the library refuses
     * one outside 0..1).
     */
    public void setClipPlane(int slot, ClipPlane plane) {
        checkPlane(plane, "setClipPlane");
        MemorySegment p = live(c("set_clip_plane"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment raw = rawPlane(arena, plane);
            ok(call(() -> (boolean) lib.setClipPlane.invoke(p, slot, raw)), "setClipPlane");
        }
    }

    private static void checkPlane(ClipPlane plane, String call) {
        if (plane == null) throw new ViewException(call + ": a plane, not null (" + (call.equals("setClipPlane") ? "clearClipPlane" : "clearViewportClipPlane") + " empties a slot)");
        if (plane.point() == null || plane.normal() == null) throw new ViewException(call + ": a point and a normal, not null");
        exact(plane.point(), 3, call + " point");
        exact(plane.normal(), 3, call + " normal");
        if (plane.cap() != null && plane.cap().length != 3 && plane.cap().length != 4)
            throw new ViewException(call + " cap: 3 or 4 numbers, not " + plane.cap().length);
        exact(plane.hatch(), 3, call + " hatch");
        exact(plane.outline(), 3, call + " outline");
    }

    private static MemorySegment rawPlane(Arena arena, ClipPlane plane) {
        MemorySegment raw = arena.allocate(CLIP_PLANE);
        raw.set(ValueLayout.JAVA_INT, off(CLIP_PLANE, "size"), (int) CLIP_PLANE.byteSize());
        raw.set(ValueLayout.JAVA_INT, off(CLIP_PLANE, "cap"), plane.cap() == null ? 0 : 1);
        raw.set(ValueLayout.JAVA_INT, off(CLIP_PLANE, "hatch"), plane.hatch() == null ? 0 : 1);
        raw.set(ValueLayout.JAVA_INT, off(CLIP_PLANE, "outline"), plane.outline() == null ? 0 : 1);
        for (int i = 0; i < 3; i++) {
            raw.set(ValueLayout.JAVA_DOUBLE, off(CLIP_PLANE, "point") + 8L * i, plane.point()[i]);
            raw.set(ValueLayout.JAVA_DOUBLE, off(CLIP_PLANE, "normal") + 8L * i, plane.normal()[i]);
            if (plane.cap() != null) raw.set(ValueLayout.JAVA_FLOAT, off(CLIP_PLANE, "cap_colour") + 4L * i, plane.cap()[i]);
            if (plane.hatch() != null) raw.set(ValueLayout.JAVA_FLOAT, off(CLIP_PLANE, "hatch_colour") + 4L * i, plane.hatch()[i]);
            if (plane.outline() != null) raw.set(ValueLayout.JAVA_FLOAT, off(CLIP_PLANE, "outline_colour") + 4L * i, plane.outline()[i]);
        }
        raw.set(ValueLayout.JAVA_FLOAT, off(CLIP_PLANE, "hatch_angle"), plane.hatchAngle());
        raw.set(ValueLayout.JAVA_FLOAT, off(CLIP_PLANE, "hatch_spacing"), plane.hatchSpacing());
        raw.set(ValueLayout.JAVA_FLOAT, off(CLIP_PLANE, "hatch_width"), plane.hatchWidth());
        raw.set(ValueLayout.JAVA_FLOAT, off(CLIP_PLANE, "outline_width"), plane.outlineWidth());
        float alpha = plane.cap() != null && plane.cap().length == 4 && plane.capAlpha() == 1f ? plane.cap()[3] : plane.capAlpha();
        raw.set(ValueLayout.JAVA_FLOAT, off(CLIP_PLANE, "cap_alpha"), alpha);
        return raw;
    }

    private static ClipPlane planeOf(MemorySegment raw) {
        double[] point = new double[3], normal = new double[3];
        for (int i = 0; i < 3; i++) {
            point[i] = raw.get(ValueLayout.JAVA_DOUBLE, off(CLIP_PLANE, "point") + 8L * i);
            normal[i] = raw.get(ValueLayout.JAVA_DOUBLE, off(CLIP_PLANE, "normal") + 8L * i);
        }
        float[] cap = raw.get(ValueLayout.JAVA_INT, off(CLIP_PLANE, "cap")) != 0 ? floatsAt(raw, off(CLIP_PLANE, "cap_colour")) : null;
        boolean hasOutline = raw.get(ValueLayout.JAVA_INT, off(CLIP_PLANE, "outline")) != 0;
        float[] outline = hasOutline ? floatsAt(raw, off(CLIP_PLANE, "outline_colour")) : null;
        float outlineWidth = hasOutline ? raw.get(ValueLayout.JAVA_FLOAT, off(CLIP_PLANE, "outline_width")) : 1f;
        float capAlpha = raw.get(ValueLayout.JAVA_FLOAT, off(CLIP_PLANE, "cap_alpha"));
        if (raw.get(ValueLayout.JAVA_INT, off(CLIP_PLANE, "hatch")) == 0) {
            return new ClipPlane(point, normal, cap, null, (float) (Math.PI / 4), 0f, 1f, outline, outlineWidth, capAlpha);
        }
        return new ClipPlane(point, normal, cap, floatsAt(raw, off(CLIP_PLANE, "hatch_colour")),
                raw.get(ValueLayout.JAVA_FLOAT, off(CLIP_PLANE, "hatch_angle")), raw.get(ValueLayout.JAVA_FLOAT, off(CLIP_PLANE, "hatch_spacing")),
                raw.get(ValueLayout.JAVA_FLOAT, off(CLIP_PLANE, "hatch_width")), outline, outlineWidth, capAlpha);
    }

    /** {@link #setClipPlane(int, ClipPlane)} with a bare plane: no cap, no hatch. */
    public void setClipPlane(int slot, double[] point, double[] normal) {
        setClipPlane(slot, new ClipPlane(point, normal));
    }

    /**
     * {@link #setClipPlane(int, ClipPlane)} with a cap of colour text ("#rgb", "#rrggbb" or a CSS name, read by the
     * library) at opacity {@code capAlpha} (0..1, view ABI 1.40), no hatch.
     */
    public void setClipPlane(int slot, double[] point, double[] normal, String cap, float capAlpha) {
        if (cap == null) throw new ViewException("setClipPlane cap: a colour, not null");
        setClipPlane(slot, new ClipPlane(point, normal, lib.colour(cap)).withCapAlpha(capAlpha));
    }

    /** Empties clip-plane slot {@code slot} (view ABI 1.31); an empty slot stays so. Every view library takes it. */
    public void clearClipPlane(int slot) {
        MemorySegment p = live(c("set_clip_plane"));
        ok(call(() -> (boolean) lib.setClipPlane.invoke(p, slot, MemorySegment.NULL)), "clearClipPlane");
    }

    /**
     * Clip-plane slot {@code slot} (view ABI 1.31) as set, the normal of unit length; empty for an empty slot (always, on
     * the terminal and render view libraries). The library refuses a slot past the last, in its own words.
     */
    public Optional<ClipPlane> clipPlane(int slot) {
        MemorySegment p = live(c("clip_plane"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment raw = arena.allocate(CLIP_PLANE);
            raw.set(ValueLayout.JAVA_INT, off(CLIP_PLANE, "size"), (int) CLIP_PLANE.byteSize());
            boolean got = call(() -> (boolean) lib.clipPlane.invoke(p, slot, raw));
            if (!got) {
                if (lib.lastErrorText().endsWith("is empty")) return Optional.empty();
                throw lib.failure("clipPlane");
            }
            return Optional.of(planeOf(raw));
        }
    }

    /**
     * Sets how the view-wide clip planes combine (view ABI 1.32): {@link ClipMode#INTERSECTION} (the default) or
     * {@link ClipMode#CUTAWAY}. The library refuses INHERIT (a viewport's), in its own words; the terminal and render
     * view libraries refuse a cutaway.
     */
    public void setClipMode(ClipMode mode) {
        if (mode == null) throw new ViewException("setClipMode: a mode, not null");
        MemorySegment p = live(c("set_clip_mode"));
        ok(call(() -> (boolean) lib.setClipMode.invoke(p, mode.code())), "setClipMode");
    }

    /** How the view-wide clip planes combine (view ABI 1.32). */
    public ClipMode clipMode() {
        MemorySegment p = live(c("clip_mode"));
        return ClipMode.of(call(() -> (int) lib.clipMode.invoke(p)));
    }

    /**
     * Sets slot {@code slot} of viewport {@code viewport}'s own clip set (view ABI 1.32), as
     * {@link #setClipPlane(int, ClipPlane)} sets the view-wide one, in that viewport only: the first gives it a set of
     * its own (every other slot empty, mode intersection), which it then draws, picks and snaps with instead of the
     * view-wide planes. With no viewports set, viewport 0 is the window. The library refuses what setClipPlane refuses, a
     * viewport past the last and one past 7, in its own words.
     */
    public void setViewportClipPlane(int viewport, int slot, ClipPlane plane) {
        checkPlane(plane, "setViewportClipPlane");
        MemorySegment p = live(c("set_viewport_clip_plane"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment raw = rawPlane(arena, plane);
            ok(call(() -> (boolean) lib.setViewportClipPlane.invoke(p, viewport, slot, raw)), "setViewportClipPlane");
        }
    }

    /** {@link #setViewportClipPlane(int, int, ClipPlane)} with a bare plane: no cap, no hatch, no outline. */
    public void setViewportClipPlane(int viewport, int slot, double[] point, double[] normal) {
        setViewportClipPlane(viewport, slot, new ClipPlane(point, normal));
    }

    /**
     * Empties slot {@code slot} of viewport {@code viewport}'s own clip set (view ABI 1.32); the viewport keeps a set of its
     * own ({@link #setViewportClipMode} with INHERIT drops it).
     */
    public void clearViewportClipPlane(int viewport, int slot) {
        MemorySegment p = live(c("set_viewport_clip_plane"));
        ok(call(() -> (boolean) lib.setViewportClipPlane.invoke(p, viewport, slot, MemorySegment.NULL)), "clearViewportClipPlane");
    }

    /**
     * Slot {@code slot} of viewport {@code viewport}'s own clip set (view ABI 1.32), as {@link #clipPlane} answers the
     * view-wide one; empty for an empty slot or where the viewport has no set of its own (it draws with the view-wide
     * planes).
     */
    public Optional<ClipPlane> viewportClipPlane(int viewport, int slot) {
        MemorySegment p = live(c("viewport_clip_plane"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment raw = arena.allocate(CLIP_PLANE);
            raw.set(ValueLayout.JAVA_INT, off(CLIP_PLANE, "size"), (int) CLIP_PLANE.byteSize());
            boolean got = call(() -> (boolean) lib.viewportClipPlane.invoke(p, viewport, slot, raw));
            if (!got) {
                String why = lib.lastErrorText();
                if (why.endsWith("is empty") || why.endsWith("has no clip planes of its own")) return Optional.empty();
                throw lib.failure("viewportClipPlane");
            }
            return Optional.of(planeOf(raw));
        }
    }

    /**
     * Sets viewport {@code viewport}'s clip mode (view ABI 1.32): INTERSECTION or CUTAWAY sets its own set's mode, giving
     * it a set of its own if it had none; INHERIT drops its set, back to the view-wide one. The library refuses a viewport
     * past the last (past 7 for INHERIT), in its own words.
     */
    public void setViewportClipMode(int viewport, ClipMode mode) {
        if (mode == null) throw new ViewException("setViewportClipMode: a mode, not null (INHERIT drops the viewport's set)");
        MemorySegment p = live(c("set_viewport_clip_mode"));
        ok(call(() -> (boolean) lib.setViewportClipMode.invoke(p, viewport, mode.code())), "setViewportClipMode");
    }

    /** Viewport {@code viewport}'s clip mode (view ABI 1.32): its own set's, or INHERIT where it has none. */
    public ClipMode viewportClipMode(int viewport) {
        MemorySegment p = live(c("viewport_clip_mode"));
        return ClipMode.of(call(() -> (int) lib.viewportClipMode.invoke(p, viewport)));
    }

    private static float[] floatsAt(MemorySegment raw, long at) {
        return new float[] {raw.get(ValueLayout.JAVA_FLOAT, at), raw.get(ValueLayout.JAVA_FLOAT, at + 4), raw.get(ValueLayout.JAVA_FLOAT, at + 8)};
    }

    /** {@link #pickRect(float, float, float, float, boolean, int)} crossing, in viewport 0. */
    public List<RectHit> pickRect(float x, float y, float w, float h) {
        return pickRect(x, y, w, h, true, 0);
    }

    /**
     * What lies in a rectangle of {@code viewport} (view ABI 1.30; device pixels from its top left, a negative {@code w}
     * or {@code h} flipping it), CPU only: with {@code crossing}, everything with a visible part inside, else what lies
     * wholly inside and is visible. Hidden things come only drawn x-ray or on top; text, images, overlays, viewport
     * labels, machining stocks and isocurves are left out. Every hit, sorted by item, kind and index (see
     * {@link RectHit}); an exact item shown with no mesh has edges here, no faces. A rectangle wholly off the viewport,
     * and a lost device, answer none. The library refuses a rectangle that is not finite and an unknown viewport in its
     * own words; the render view library refuses the call.
     */
    public List<RectHit> pickRect(float x, float y, float w, float h, boolean crossing, int viewport) {
        MemorySegment p = live(c("pick_rect"));
        try (Arena arena = Arena.ofConfined()) {
            long capacity = 64;
            MemorySegment buf = arena.allocate(RECT_HIT, capacity);
            long first = call(() -> (long) lib.pickRect.invoke(p, viewport, x, y, w, h, crossing, buf, capacity));
            long n = first;
            MemorySegment hits = buf;
            if (n == 0) {
                String why = lib.lastErrorText();   // this call's own refusal: the library cleared the error first
                if (!why.isEmpty()) throw new ViewException(why);
            }
            if (n > capacity) {
                // The count rule: asked again with a buffer of the total, never a cut list.
                MemorySegment all = arena.allocate(RECT_HIT, first);
                n = call(() -> (long) lib.pickRect.invoke(p, viewport, x, y, w, h, crossing, all, first));
                hits = all;
            }
            long kept = Math.min(n, hits.byteSize() / RECT_HIT.byteSize());
            List<RectHit> out = new ArrayList<>((int) kept);
            for (long i = 0; i < kept; i++) {
                MemorySegment r = hits.asSlice(i * RECT_HIT.byteSize(), RECT_HIT.byteSize());
                int kind = r.get(ValueLayout.JAVA_INT, off(RECT_HIT, "kind"));
                String name = HIT_KINDS.entrySet().stream().filter(e -> e.getValue() == kind).map(Map.Entry::getKey).findFirst()
                        .orElse(Integer.toString(kind));
                out.add(new RectHit(r.get(ValueLayout.JAVA_INT, off(RECT_HIT, "item")), name, r.get(ValueLayout.JAVA_INT, off(RECT_HIT, "index"))));
            }
            return List.copyOf(out);
        }
    }

    /**
     * The angle lock (view ABI 1.30): snaps that land on no point kind turn about {@code point} (world, three numbers)
     * onto the nearest multiple of {@code step}, in radians (0 &lt; step &lt;= π; 15 degrees is 0.2618), in the work plane's directions or the plane
     * facing the eye; the answer is kind "plane" with its lockedAngle and the lock's ray as its guide. Null clears it
     * (a NULL point goes to the library, the step ignored). Other than three numbers is refused before the call; the
     * library refuses a point that is not finite and a step out of range in its own words. The terminal and render view
     * libraries refuse it.
     */
    public void setSnapBase(double[] point, float step) {
        MemorySegment p = live(c("set_snap_base"));
        if (point == null) {
            ok(call(() -> (boolean) lib.setSnapBase.invoke(p, MemorySegment.NULL, step)), "setSnapBase");
            return;
        }
        exact(point, 3, "setSnapBase point");
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment xyz = arena.allocateFrom(ValueLayout.JAVA_FLOAT, (float) point[0], (float) point[1], (float) point[2]);
            ok(call(() -> (boolean) lib.setSnapBase.invoke(p, xyz, step)), "setSnapBase");
        }
    }

    /** {@link #setSnapBase(double[], float)} at 15 degree steps (0.2618 rad); null clears it. */
    public void setSnapBase(double[] point) {
        setSnapBase(point, (float) Math.toRadians(15));
    }

    /** {@link #setSnap(String[], float, boolean)} with the library's default aperture and the marker drawn. */
    public void setSnap(String... kinds) {
        setSnap(kinds, 0f, true);
    }

    /**
     * What a snap may land on: "default", "all", or any of "vertex", "midpoint", "centre" (a circular edge's),
     * "quadrant", "edge", "face", "grid", "plane", and (1.30) "end", "intersection", "point" (the points
     * {@link Item#setSnapPoints} gave) and "alignment"; no names is "default" (the first eight and "point"), and null
     * switches snapping off, as a view starts. {@code aperturePx} is how far from the cursor a point kind may lie (0: the library's default,
     * 10 points; otherwise 2..32), {@code marker} whether the view draws the marker at the snap. Once on, a
     * mouse hovering over a view in its own window snaps, and so does a click ({@link #lastSnap()} reads
     * them); {@link #snap(int, int, int)} asks one at any pixel. Where kinds compete, a corner beats the face
     * it sits on. An unknown name is refused before the call; the library refuses an aperture that is
     * negative or not finite, in its own words.
     */
    public void setSnap(String[] kinds, float aperturePx, boolean marker) {
        int bits = 0;
        if (kinds != null && kinds.length == 0) bits = SNAP_KINDS.get("default");
        if (kinds != null) for (String name : kinds) bits |= named(SNAP_KINDS, name, "snap kind");
        MemorySegment p = live(c("set_snap"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment raw = arena.allocate(SNAP_SETTINGS);
            raw.set(ValueLayout.JAVA_INT, off(SNAP_SETTINGS, "size"), (int) SNAP_SETTINGS.byteSize());
            raw.set(ValueLayout.JAVA_INT, off(SNAP_SETTINGS, "kinds"), bits);
            raw.set(ValueLayout.JAVA_FLOAT, off(SNAP_SETTINGS, "aperture_px"), aperturePx);
            raw.set(ValueLayout.JAVA_INT, off(SNAP_SETTINGS, "marker"), marker ? 1 : 0);
            ok(call(() -> (boolean) lib.setSnap.invoke(p, raw)), "setSnap");
        }
    }

    /**
     * The snap under pixel (x, y) of {@code viewport} (see {@link Snap}), or null where nothing in the kinds
     * {@code setSnap} chose lies there -- and always null while snapping is off. Draws until the answer
     * lands, as {@link #pick(int, int, int)} does, a never-drawn view first. A failure other than "no answer
     * yet" throws at once with the library's own message.
     */
    public Snap snap(int x, int y, int viewport) {
        if (!drawn) draw();
        MemorySegment p = live(c("request_snap_in"));
        voidCall("request_snap_in", lib.requestSnapIn, viewport, x, y);
        String waiting = "";
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment out = arena.allocate(SNAP);
            out.set(ValueLayout.JAVA_INT, off(SNAP, "size"), (int) SNAP.byteSize());
            for (int i = 0; i < 200; i++) {
                draw();
                if (call(() -> (boolean) lib.snapResult.invoke(p, out))) return snapOf(out);
                waiting = lib.lastErrorText();
                if (!waiting.isEmpty() && !waiting.endsWith("no snap result")) throw new ViewException(waiting);
                sleep(10);
            }
        }
        throw new ViewException("snap: the answer never landed (" + (waiting.isEmpty() ? "no error reported" : waiting) + ")");
    }

    public Snap snap(int x, int y) {
        return snap(x, y, 0);
    }

    /**
     * The newest snap answer that has landed, without asking or waiting (Python's {@code last_snap}): a
     * hover or click in the view's own window ({@code pump} lands them as it draws), or one asked with
     * snap's request. Empty while none has; a snap that found nothing is a Snap of kind "none"; else the
     * snap. Each answer is read once; a hover's never replaces a click's not read yet. A failure other than
     * "no answer yet" throws the library's own message.
     */
    public Optional<Snap> lastSnap() {
        MemorySegment p = live(c("snap_result"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment out = arena.allocate(SNAP);
            out.set(ValueLayout.JAVA_INT, off(SNAP, "size"), (int) SNAP.byteSize());
            if (call(() -> (boolean) lib.snapResult.invoke(p, out))) return Optional.of(snapAnswerOf(out));
        }
        String waiting = lib.lastErrorText();
        if (!waiting.isEmpty() && !waiting.endsWith("no snap result")) throw new ViewException(waiting);
        return Optional.empty();
    }

    /** Hides the snap marker and drops any snap asked or answered and not yet read. */
    public void clearSnap() {
        voidCall("clear_snap", lib.clearSnap);
    }

    /**
     * How many items are shown (view ABI 1.37): meshes, scenes, solids, lines, curves, points, text, images, stocks
     * and overlays, whatever {@link Item#remove} takes. What a scene's PMI draws is not counted.
     */
    public int itemCount() {
        MemorySegment p = live(c("item_count"));
        return call(() -> (int) lib.itemCount.invoke(p));
    }

    /**
     * The shown items in drawing order (view ABI 1.37): the scene's items as they were shown, then the overlays. An
     * item this wrapper made is the object it returned; one it has no object for is an {@link Item} made from the id.
     */
    public List<Item> items() {
        MemorySegment p = live(c("items"));
        try (Arena arena = Arena.ofConfined()) {
            for (;;) {
                int total = call(() -> (int) lib.items.invoke(p, MemorySegment.NULL, 0));
                MemorySegment buf = arena.allocate(ValueLayout.JAVA_INT, Math.max(total, 1));
                int got = call(() -> (int) lib.items.invoke(p, buf, total));
                if (got > total) continue;   // items came between the calls: ask again
                List<Item> out = new ArrayList<>(got);
                for (int i = 0; i < got; i++) {
                    int id = buf.getAtIndex(ValueLayout.JAVA_INT, i);
                    Item known = items.get(id);
                    out.add(known != null ? known : new Item(this, id, null));
                }
                return out;
            }
        }
    }

    /**
     * Takes every item away in one call (view ABI 1.44), overlays too: a fresh start -- the next item shown is framed as a
     * new view's first. The camera, style, lighting and viewports stay.
     */
    public void clear() {
        MemorySegment p = live(c("clear"));
        ok(call(() -> (boolean) lib.clear.invoke(p)), "clear");
        for (Item i : items.values()) i.shown = null;
        items.clear();
        handle.scenes.clear();
    }

    /** {@link #setGrid(boolean, Double, Double, String)} with the defaults: no axes, automatic step and extent, "steady". */
    public void setGrid() {
        setGrid(false, null, null, "steady");
    }

    /**
     * The ground grid's look (view ABI 1.37): {@code axes} marks the two lines through the world origin, {@code step} is the line
     * spacing and {@code extent} its half-size in world units (null: automatic, from the scene), and {@code fit} is
     * how automatic values follow the scene: "steady" (null too), "follow" (laid again as items come and go) or
     * "hold" (kept as first laid). An unknown fit and a step or extent that is not finite are refused before the
     * call; the library refuses a negative one. The render view library refuses the call.
     */
    public void setGrid(boolean axes, Double step, Double extent, String fit) {
        int code = named(GRID_FITS, fit == null ? "steady" : fit, "setGrid fit");
        double s = gridNumber(step, "setGrid step"), e = gridNumber(extent, "setGrid extent");
        MemorySegment p = live(c("set_grid_style"));
        ok(call(() -> (boolean) lib.setGridStyle.invoke(p, axes ? 1 : 0, s, e, code)), "setGrid");
    }

    private static double gridNumber(Double value, String what) {
        if (value == null) return 0;
        if (!Double.isFinite(value)) throw new ViewException(what + ": a finite number, not " + value);
        return value;
    }

    /** {@link #setWorkPlane(double[], double[], double[], double)} along x, square to z, at the ground grid's spacing; null puts the ground grid back. */
    public void setWorkPlane(double[] origin) {
        setWorkPlane(origin, null, null, 0);
    }

    /**
     * The plane "grid" and "plane" snaps land on, in place of the ground grid: through {@code origin}, its
     * grid lines along {@code xAxis} (null: 1, 0, 0) and across it, {@code step} apart (0: the ground grid's
     * spacing), square to {@code normal} (null: 0, 0, 1). The axes need not be unit length, but must not be
     * parallel. A null {@code origin} puts the ground grid back. Other than three numbers is refused before
     * the call; the library refuses a value that is not finite, a negative step and parallel or zero axes.
     */
    public void setWorkPlane(double[] origin, double[] xAxis, double[] normal, double step) {
        if (origin == null) {
            MemorySegment p = live(c("clear_work_plane"));
            ok(call(() -> (boolean) lib.clearWorkPlane.invoke(p)), "setWorkPlane");
            return;
        }
        double[] o = exact(origin, 3, "setWorkPlane origin");
        double[] x = exact(xAxis == null ? new double[]{1, 0, 0} : xAxis, 3, "setWorkPlane xAxis");
        double[] n = exact(normal == null ? new double[]{0, 0, 1} : normal, 3, "setWorkPlane normal");
        MemorySegment p = live(c("set_work_plane"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment so = arena.allocateFrom(ValueLayout.JAVA_DOUBLE, o), sx = arena.allocateFrom(ValueLayout.JAVA_DOUBLE, x),
                    sn = arena.allocateFrom(ValueLayout.JAVA_DOUBLE, n);
            ok(call(() -> (boolean) lib.setWorkPlane.invoke(p, so, sx, sn, step)), "setWorkPlane");
        }
    }

    private static void sleep(long ms) {
        if (ms <= 0) return;
        try {
            Thread.sleep(ms);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }

    public Pick pick(int x, int y) {
        return pick(x, y, 0);
    }

    public void draw() {
        MemorySegment p = live(c("draw"));
        ok(call(() -> (boolean) lib.draw.invoke(p)), "draw");
        drawn = true;
    }

    /** Blocks until the window is closed; the camera it ended on and the last pick. */
    public Camera run() {
        MemorySegment p = live(c("run"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment cam = arena.allocate(CAMERA);
            cam.set(ValueLayout.JAVA_INT, 0, (int) CAMERA.byteSize());
            MemorySegment pick = arena.allocate(PICK);
            pick.set(ValueLayout.JAVA_INT, 0, (int) PICK.byteSize());
            pick.set(ValueLayout.JAVA_INT, off(PICK, "viewport_label"), -1);
            pick.set(ValueLayout.JAVA_INT, off(PICK, "segment"), SNAP_NO_EDGE);
            ok(call(() -> (boolean) lib.run.invoke(p, cam, pick)), "run");
            markClosed();
            float[] eye = cam.asSlice(off(CAMERA, "eye"), 12).toArray(ValueLayout.JAVA_FLOAT);
            float[] target = cam.asSlice(off(CAMERA, "target"), 12).toArray(ValueLayout.JAVA_FLOAT);
            float[] up = cam.asSlice(off(CAMERA, "up"), 12).toArray(ValueLayout.JAVA_FLOAT);
            boolean ortho = cam.get(ValueLayout.JAVA_INT, off(CAMERA, "orthographic")) != 0;
            return camera(eye, target, up, ortho, pickOf(pick), yUp);
        }
    }

    /**
     * The oldest input event the view's own window handled and not handed out yet (view ABI 1.26), without
     * waiting: empty while none waits. Read between {@link #pump(int)}s, or let {@link #run(Predicate)} hand
     * them over. A view in a host's window, or offscreen, queues nothing. Still answers once the window has
     * closed. A failure other than "no event" throws the library's own message.
     */
    public Optional<InputEvent> nextEvent() {
        String call = c("next_event");
        // Not live(): the queue is read after the window has closed (its CLOSE event last).
        if (Thread.currentThread() != thread) throw new ViewException(call + ": a view belongs to the thread that made it");
        if (handle.address == 0) throw new ViewException(call + ": the view is closed");
        MemorySegment p = MemorySegment.ofAddress(handle.address);
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment out = newInputEvent(arena);
            if (call(() -> (boolean) lib.nextEvent.invoke(p, out))) return Optional.of(eventOf(out, yUp));
        }
        String why = lib.lastErrorText();
        if (!why.isEmpty() && !why.endsWith("no event")) throw new ViewException(why);
        return Optional.empty();
    }

    /**
     * Closes the view's own window as its close button does (view ABI 1.26): {@link #closed()} turns true, a
     * {@link CloseEvent} is queued and a loop around {@link #pump(int)} ends; {@link #close()} still owes the
     * destroy. Nothing for a window already closed; a view in a host's window, or offscreen, has none to close.
     */
    public void closeWindow() {
        if (handle.address != 0 && windowClosed) return;
        MemorySegment p = live(c("close"));
        ok(call(() -> (boolean) lib.closeWindow.invoke(p)), "closeWindow");
        markClosed();
    }

    /**
     * Runs the window on this thread, handing each input event to {@code onEvent} as the window handles it
     * (view ABI 1.26); returning false closes the window and ends the run. The callback may change the scene or
     * the camera: it is called between pumps, never from inside the library. The {@link CloseEvent} is handed
     * over last when the window closes by itself (Escape, its close button). Returns the camera the window
     * closed on and the last pick, as {@link #run()} does.
     */
    public Camera run(Predicate<InputEvent> onEvent) {
        Objects.requireNonNull(onEvent, "onEvent");
        Camera closedOn = null;
        Pick picked = null;
        boolean stopping = false;
        while (closedOn == null) {
            int state;
            if (windowClosed) {
                state = CLOSED;
            } else {
                MemorySegment p = live(c("pump"));
                state = call(() -> (int) lib.pump.invoke(p, 16));
            }
            if (state != OPEN && state != CLOSED) throw lib.failure("pump");
            while (closedOn == null) {
                Optional<InputEvent> next = nextEvent();
                if (next.isEmpty()) break;
                InputEvent e = next.get();
                if (e instanceof PickEvent pe) picked = pe.pick();
                if (e instanceof CloseEvent ce) {
                    closedOn = ce.camera();
                    if (!stopping) onEvent.test(e);
                } else if (!stopping && !onEvent.test(e)) {
                    stopping = true;
                    closeWindow();
                }
            }
            if (state == CLOSED && closedOn == null) {
                markClosed();
                throw new ViewException("run: the window closed with no close event");
            }
        }
        // The answer the last click left for lastPick, taken as run() takes it; else the last pick event's.
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment out = arena.allocate(PICK);
            out.set(ValueLayout.JAVA_INT, off(PICK, "size"), (int) PICK.byteSize());
            out.set(ValueLayout.JAVA_INT, off(PICK, "viewport_label"), -1);
            out.set(ValueLayout.JAVA_INT, off(PICK, "segment"), SNAP_NO_EDGE);
            MemorySegment p = MemorySegment.ofAddress(handle.address);
            if (call(() -> (boolean) lib.pickResult.invoke(p, out))) picked = pickOf(out);
        }
        markClosed();
        return new Camera(closedOn.eye(), closedOn.target(), closedOn.up(), closedOn.orthographic(), closedOn.azimuth(),
                closedOn.elevation(), picked);
    }

    /**
     * The buffer next_event fills: its size, and the tail at the none values (no viewport label, no segment), which is
     * what an older library that leaves the tail alone answers.
     */
    static MemorySegment newInputEvent(Arena arena) {
        MemorySegment out = arena.allocate(INPUT_EVENT);
        out.set(ValueLayout.JAVA_INT, off(INPUT_EVENT, "size"), (int) INPUT_EVENT.byteSize());
        out.set(ValueLayout.JAVA_INT, off(INPUT_EVENT, "pick_viewport_label"), -1);
        out.set(ValueLayout.JAVA_INT, off(INPUT_EVENT, "pick_segment"), SNAP_NO_EDGE);
        return out;
    }

    /** A CadaclysmViewInputEvent as its record. */
    static InputEvent eventOf(MemorySegment raw, boolean yUp) {
        int kind = raw.get(ValueLayout.JAVA_INT, off(INPUT_EVENT, "kind"));
        int mods = raw.get(ValueLayout.JAVA_INT, off(INPUT_EVENT, "modifiers"));
        boolean shift = (mods & MOD_SHIFT) != 0, ctrl = (mods & MOD_CTRL) != 0, alt = (mods & MOD_ALT) != 0, meta = (mods & MOD_META) != 0;
        double t = raw.get(ValueLayout.JAVA_DOUBLE, off(INPUT_EVENT, "time_ms"));
        int dropped = raw.get(ValueLayout.JAVA_INT, off(INPUT_EVENT, "dropped"));
        float x = raw.get(ValueLayout.JAVA_FLOAT, off(INPUT_EVENT, "x")), y = raw.get(ValueLayout.JAVA_FLOAT, off(INPUT_EVENT, "y"));
        return switch (kind) {
            case INPUT_EVENT_POINTER_DOWN, INPUT_EVENT_POINTER_MOVE, INPUT_EVENT_POINTER_UP -> {
                int code = raw.get(ValueLayout.JAVA_INT, off(INPUT_EVENT, "pointer"));
                String pointer = POINTERS.entrySet().stream().filter(e -> e.getValue() == code).map(Map.Entry::getKey)
                        .findFirst().orElse(Integer.toString(code));
                yield new PointerEvent(kind == INPUT_EVENT_POINTER_DOWN ? "down" : kind == INPUT_EVENT_POINTER_MOVE ? "move" : "up", x, y,
                        raw.get(ValueLayout.JAVA_INT, off(INPUT_EVENT, "button")), shift, ctrl, alt, meta, pointer,
                        raw.get(ValueLayout.JAVA_INT, off(INPUT_EVENT, "pointer_id")), t, dropped);
            }
            case INPUT_EVENT_WHEEL -> new WheelEvent(x, y, raw.get(ValueLayout.JAVA_FLOAT, off(INPUT_EVENT, "wheel_y")), shift, ctrl, alt, meta,
                    t, dropped);
            case INPUT_EVENT_KEY_DOWN, INPUT_EVENT_KEY_UP -> new KeyEvent(keyName(raw), kind == INPUT_EVENT_KEY_DOWN, shift, ctrl, alt, meta,
                    raw.get(ValueLayout.JAVA_INT, off(INPUT_EVENT, "repeat")) != 0, t, dropped);
            case INPUT_EVENT_RESIZE -> new ResizeEvent(raw.get(ValueLayout.JAVA_INT, off(INPUT_EVENT, "width")),
                    raw.get(ValueLayout.JAVA_INT, off(INPUT_EVENT, "height")), t, dropped);
            case INPUT_EVENT_PICK -> new PickEvent(pickOf(raw.asSlice(off(INPUT_EVENT, "pick"), EVENT_PICK.byteSize()),
                    raw.get(ValueLayout.JAVA_INT, off(INPUT_EVENT, "pick_viewport_label")),
                    raw.get(ValueLayout.JAVA_INT, off(INPUT_EVENT, "pick_segment")),
                    raw.get(ValueLayout.JAVA_FLOAT, off(INPUT_EVENT, "pick_distance_px")),
                    tOf(raw, off(INPUT_EVENT, "pick_has_t"), off(INPUT_EVENT, "pick_t"))), t, dropped);
            case INPUT_EVENT_SNAP -> new SnapEvent(eventSnapOf(raw), t, dropped);
            case INPUT_EVENT_TIMELINE -> new TimelineEvent(t, dropped);
            case INPUT_EVENT_CLOSE -> {
                MemorySegment cam = raw.asSlice(off(INPUT_EVENT, "camera"), CAMERA.byteSize());
                yield new CloseEvent(camera(cam.asSlice(off(CAMERA, "eye"), 12).toArray(ValueLayout.JAVA_FLOAT),
                        cam.asSlice(off(CAMERA, "target"), 12).toArray(ValueLayout.JAVA_FLOAT),
                        cam.asSlice(off(CAMERA, "up"), 12).toArray(ValueLayout.JAVA_FLOAT),
                        cam.get(ValueLayout.JAVA_INT, off(CAMERA, "orthographic")) != 0, null, yUp), t, dropped);
            }
            default -> throw new ViewException("next_event: kind " + kind + " is not a CADACLYSM_VIEW_INPUT_EVENT_* this SDK knows");
        };
    }

    /** The event's key name: UTF-8 up to its NUL, at most 32 bytes. */
    private static String keyName(MemorySegment raw) {
        byte[] key = raw.asSlice(off(INPUT_EVENT, "key"), 32).toArray(ValueLayout.JAVA_BYTE);
        int n = 0;
        while (n < key.length && key[n] != 0) n++;
        return new String(key, 0, n, java.nio.charset.StandardCharsets.UTF_8);
    }

    /** One frame read back, RGBA8, rows from the top. */
    public Image image() {
        MemorySegment p = live(c("image"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment ws = arena.allocate(ValueLayout.JAVA_INT), hs = arena.allocate(ValueLayout.JAVA_INT);
            ok(call(() -> (boolean) lib.size.invoke(p, ws, hs)), "image");   // the size the next frame is drawn at
            long w = Integer.toUnsignedLong(ws.get(ValueLayout.JAVA_INT, 0));
            long h = Integer.toUnsignedLong(hs.get(ValueLayout.JAVA_INT, 0));
            long n = pixelBytes(w, h, "image");
            if (n > Integer.MAX_VALUE - 8) {
                throw new ViewException("image: " + w + " x " + h + " pixels (" + n + " bytes) is too large to read back");
            }
            MemorySegment buffer = arena.allocate(n);
            ok(call(() -> (boolean) lib.image.invoke(p, buffer, n)), "image");
            return new Image((int) w, (int) h, buffer.toArray(ValueLayout.JAVA_BYTE));
        }
    }

    /** The frame as a PNG, through java.util.zip -- no imaging library. */
    public void save(Path file) throws IOException {
        Image img = image();
        int stride = img.width() * 4;
        byte[] raw = new byte[(stride + 1) * img.height()];
        for (int y = 0; y < img.height(); y++) System.arraycopy(img.rgba(), y * stride, raw, y * (stride + 1) + 1, stride);
        Deflater deflater = new Deflater();
        deflater.setInput(raw);
        deflater.finish();
        ByteArrayOutputStream z = new ByteArrayOutputStream();
        byte[] chunk = new byte[65536];
        while (!deflater.finished()) z.write(chunk, 0, deflater.deflate(chunk));
        deflater.end();
        ByteArrayOutputStream png = new ByteArrayOutputStream();
        png.write(new byte[]{(byte) 137, 80, 78, 71, 13, 10, 26, 10});
        byte[] ihdr = new byte[13];
        be32(ihdr, 0, img.width());
        be32(ihdr, 4, img.height());
        ihdr[8] = 8;
        ihdr[9] = 6;
        pngChunk(png, "IHDR", ihdr);
        pngChunk(png, "IDAT", z.toByteArray());
        pngChunk(png, "IEND", new byte[0]);
        Files.write(file, png.toByteArray());
    }

    private static void be32(byte[] out, int at, long v) {
        out[at] = (byte) (v >>> 24);
        out[at + 1] = (byte) (v >>> 16);
        out[at + 2] = (byte) (v >>> 8);
        out[at + 3] = (byte) v;
    }

    private static void pngChunk(ByteArrayOutputStream out, String type, byte[] data) {
        byte[] head = new byte[4];
        be32(head, 0, data.length);
        out.writeBytes(head);
        byte[] body = new byte[4 + data.length];
        System.arraycopy(type.getBytes(java.nio.charset.StandardCharsets.US_ASCII), 0, body, 0, 4);
        System.arraycopy(data, 0, body, 4, data.length);
        out.writeBytes(body);
        CRC32 crc = new CRC32();
        crc.update(body);
        byte[] tail = new byte[4];
        be32(tail, 0, crc.getValue());
        out.writeBytes(tail);
    }

    /** Hands the gesture handler one event; the INPUT_* bits it asks of the host. */
    public int input(Event event) {
        int kind = named(EVENTS, event.type(), "event type");
        int pointer = named(POINTERS, event.pointer() == null ? "mouse" : event.pointer(), "pointer");
        MemorySegment p = live(c("input"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment e = arena.allocate(EVENT);
            e.set(ValueLayout.JAVA_INT, off(EVENT, "size"), (int) EVENT.byteSize());
            e.set(ValueLayout.JAVA_INT, off(EVENT, "kind"), kind);
            e.set(ValueLayout.JAVA_INT, off(EVENT, "pointer_id"), event.pointerId());
            e.set(ValueLayout.JAVA_INT, off(EVENT, "pointer"), pointer);
            e.set(ValueLayout.JAVA_INT, off(EVENT, "button"), event.button());
            e.set(ValueLayout.JAVA_INT, off(EVENT, "shift"), event.shift() ? 1 : 0);
            e.set(ValueLayout.JAVA_FLOAT, off(EVENT, "x"), event.x());
            e.set(ValueLayout.JAVA_FLOAT, off(EVENT, "y"), event.y());
            e.set(ValueLayout.JAVA_FLOAT, off(EVENT, "wheel_y"), event.wheelY());
            e.set(ValueLayout.ADDRESS, off(EVENT, "key"), event.key() == null ? MemorySegment.NULL : arena.allocateFrom(event.key()));
            e.set(ValueLayout.JAVA_INT, off(EVENT, "key_down"), event.keyDown() ? 1 : 0);
            e.set(ValueLayout.JAVA_DOUBLE, off(EVENT, "time_ms"), event.timeMs() == 0 ? System.nanoTime() / 1e6 : event.timeMs());
            int bits = call(() -> (int) lib.input.invoke(p, e));
            if (bits == 0 && !lib.lastErrorText().isEmpty()) throw lib.failure("input");
            // Escape on a window of the view's own ends it as the user closing it does; close() still owes the destroy.
            if ((bits & INPUT_CLOSE) != 0 && own) markClosed();
            return bits;
        }
    }

    public void resize(int w, int h) {
        MemorySegment p = live(c("resize"));
        ok(call(() -> (boolean) lib.resize.invoke(p, w, h)), "resize");
    }

    /** {width, height}: what image() reads, in physical pixels. */
    public int[] size() {
        MemorySegment p = live(c("size"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment ws = arena.allocate(ValueLayout.JAVA_INT), hs = arena.allocate(ValueLayout.JAVA_INT);
            ok(call(() -> (boolean) lib.size.invoke(p, ws, hs)), "size");
            return new int[]{ws.get(ValueLayout.JAVA_INT, 0), hs.get(ValueLayout.JAVA_INT, 0)};
        }
    }

    /**
     * Levels of detail: parts of {@code minTriangles} or more (0: the library's 2,048) get
     * coarser levels, built in the background after each show; a moving frame draws as
     * {@code motion} says -- "detailed" or "smooth" (refines once the camera rests, see
     * {@link #wakeMs()}). {@code motion} null turns levels off.
     */
    public void setLod(String motion, int minTriangles) {
        if (motion == null) {
            MemorySegment p = live(c("set_lod"));
            ok(call(() -> (boolean) lib.setLod.invoke(p, MemorySegment.NULL)), "lod");
            return;
        }
        int m = named(LOD_MOTION, motion, "motion");
        if (minTriangles < 0) throw new ViewException("lod: minTriangles is a count of 0 or more, not " + minTriangles);
        MemorySegment p = live(c("set_lod"));
        try (Arena arena = Arena.ofConfined()) {
            MemorySegment lod = arena.allocate(LOD);
            lod.set(ValueLayout.JAVA_INT, off(LOD, "size"), (int) LOD.byteSize());
            lod.set(ValueLayout.JAVA_INT, off(LOD, "min_triangles"), minTriangles);
            lod.set(ValueLayout.JAVA_INT, off(LOD, "motion"), m);
            ok(call(() -> (boolean) lib.setLod.invoke(p, lod)), "lod");
        }
    }

    public void setLod(String motion) {
        setLod(motion, 0);
    }

    /** Milliseconds until needsDraw turns true by itself; 0 when a draw is owed now, null when none is coming. */
    public Integer wakeMs() {
        MemorySegment p = live(c("wake_ms"));
        int ms = call(() -> (int) lib.wakeMs.invoke(p));
        return ms == -1 ? null : Integer.valueOf(ms);   // UINT32_MAX: none coming
    }

    /** The window closed (its close button, Escape, the end of run): calls now throw "the window is closed". */
    private void markClosed() {
        windowClosed = true;
        synchronized (View.class) {
            OPEN_VIEWS.remove(this);
        }
    }

    /**
     * Removes every item that shows {@code obj} (a Cad.Scene, directly or through one of its
     * nodes) from every live view, before obj's handle is freed: cadaclysm_view.h requires a
     * shown scene to stay open until its item is removed or the view destroyed. Cad.Scene.close()
     * calls it first. A view of this thread whose window the user closed is destroyed instead,
     * which drops all its items. A view made on another thread cannot be called from this one:
     * when one still shows obj, this throws after this thread's views are done, and the caller
     * keeps obj open (it leaks rather than crashes) -- Python's rule.
     */
    static void release(Object obj) {
        List<View> views;
        synchronized (LIVE) {
            views = new ArrayList<>(LIVE.keySet());
        }
        int foreign = 0;
        for (View v : views) {
            if (v.handle.address == 0) continue;
            List<Item> showing = new ArrayList<>();
            for (Item i : new ArrayList<>(v.items.values())) {
                if (i.shown == obj || (i.shown instanceof Cad.Node n && n.scene() == obj)) showing.add(i);
            }
            if (showing.isEmpty()) continue;
            if (v.thread != Thread.currentThread()) {
                foreign++;
            } else if (v.windowClosed) {
                v.close();
            } else {
                for (Item i : showing) i.remove();
            }
        }
        if (foreign > 0) {
            throw new ViewException(foreign + " view(s) made on another thread still show this -- close them from their own "
                    + "thread first; it stays open until then");
        }
    }

    /** Destroy the view and its window. Idempotent. */
    @Override
    public void close() {
        if (handle.address != 0 && Thread.currentThread() != thread) {
            throw new ViewException("close: a view belongs to the thread that made it");
        }
        synchronized (View.class) {
            OPEN_VIEWS.remove(this);
        }
        LIVE.remove(this);
        cleanable.clean();   // destroy first: the library lets go of what it shows, then the items drop it
        for (Item i : items.values()) i.shown = null;
        items.clear();
    }

    /**
     * Handles every open window's events of this thread, draws what is owed, waits at most
     * {@code timeoutMs} (on the first window), and answers how many windows are still open --
     * for a program's own loop. With no window of this thread's own it just waits, so a loop
     * around it does not spin. Every window's state is taken before a refusal is thrown.
     */
    public static int pump(int timeoutMs) {
        timeoutMs = Math.max(0, timeoutMs);   // a negative wait is none, as Python's
        List<View> alive = new ArrayList<>();
        synchronized (View.class) {
            for (View v : OPEN_VIEWS) {
                if (v.handle.address != 0 && !v.windowClosed && v.thread == Thread.currentThread()) alive.add(v);
            }
        }
        if (alive.isEmpty()) {
            sleep(timeoutMs);
        } else {
            int wait = timeoutMs;
            ViewException first = null;
            for (View v : alive) {
                MemorySegment p = MemorySegment.ofAddress(v.handle.address);
                int w = wait;
                int answer = call(() -> (int) v.lib.pump.invoke(p, w));
                wait = 0;
                if (answer == CLOSED) v.markClosed();
                else if (answer != OPEN && first == null) first = v.lib.failure("pump");
            }
            if (first != null) throw first;
        }
        synchronized (View.class) {
            return (int) OPEN_VIEWS.stream().filter(v -> !v.windowClosed).count();
        }
    }

    // ---- the item ---------------------------------------------------------------------

    /** One thing a view shows. It holds the object it shows. */
    public static class Item {
        final View view;
        final int id;
        Object shown;

        Item(View view, int id, Object shown) {
            this.view = view;
            this.id = id;
            this.shown = shown;
        }

        public int id() {
            return id;
        }

        public Object shown() {
            return shown;
        }

        public View view() {
            return view;
        }

        public void remove() {
            MemorySegment p = view.live(c("remove"));
            view.ok(call(() -> (boolean) view.lib.remove.invoke(p, id)), "remove");
            view.items.remove(id);
            Cad.Scene scene = sceneOf(shown);
            if (scene != null) view.handle.scenes.remove(scene.lifetime());
            shown = null;
        }

        /**
         * Poses a shown scene: one world transform per node (sixteen doubles each, column-major,
         * Pose.rawTransform's layout -- every node of the scene, in index order), drawn in place
         * of each node's rest transform. null restores the rest pose.
         */
        public void setNodeTransforms(double[][] transforms) {
            if (transforms == null) {
                MemorySegment p = view.live(c("set_node_transforms"));
                view.ok(call(() -> (boolean) view.lib.setNodeTransforms.invoke(p, id, MemorySegment.NULL, 0)), "nodeTransforms");
                return;
            }
            double[] flat = new double[16 * transforms.length];
            for (int k = 0; k < transforms.length; k++) {
                exact(transforms[k], 16, "transform " + k);
                System.arraycopy(transforms[k], 0, flat, 16 * k, 16);
            }
            MemorySegment p = view.live(c("set_node_transforms"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment m = arena.allocateFrom(ValueLayout.JAVA_DOUBLE, flat);
                int n = transforms.length;
                view.ok(call(() -> (boolean) view.lib.setNodeTransforms.invoke(p, id, m, n)), "nodeTransforms");
            }
        }

        /** Recolours the item: {@code "#rgb"}, {@code "#rrggbb"} or a CSS colour name, any case. */
        public void setColour(String rgb) {
            if (rgb == null) throw new ViewException("colour: 3 numbers, not none");
            setColour(view.lib.colour(rgb));
        }

        public void setColour(float[] rgb) {
            if (rgb == null) throw new ViewException("colour: 3 numbers, not none");
            exact(rgb, 3, "colour");
            MemorySegment p = view.live(c("set_colour"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment colour = floats(arena, rgb);
                view.ok(call(() -> (boolean) view.lib.setColour.invoke(p, id, colour)), "colour");
            }
        }

        /** The text item's string replaced, nothing else changed (cadaclysm_view_set_text). */
        public void setText(String text) {
            String replaced = textOf(text);
            MemorySegment p = view.live(c("set_text"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment s = arena.allocateFrom(replaced);
                view.ok(call(() -> (boolean) view.lib.setText.invoke(p, id, s)), "setText");
            }
        }

        /** Sixteen doubles, column-major; null puts it back. */
        public void setPlacement(double[] matrix) {
            exact(matrix, 16, "placement");
            MemorySegment p = view.live(c("set_placement"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment m = matrix == null ? MemorySegment.NULL : arena.allocateFrom(ValueLayout.JAVA_DOUBLE, matrix);
                view.ok(call(() -> (boolean) view.lib.setPlacement.invoke(p, id, m)), "placement");
            }
        }

        /** {@code faces} (pick numbers) coloured by {@code colours}, one text a face (alpha 1); faces null clears every one. */
        public void setFaceColours(int[] faces, String[] colours) {
            if (faces == null) {
                setFaceColours(null, (float[]) null);
                return;
            }
            float[] rgba = new float[4 * (colours == null ? 0 : colours.length)];
            for (int k = 0; colours != null && k < colours.length; k++) {
                float[] c = rgba(view.lib, colours[k]);
                if (c == null) throw new ViewException("faceColours: colour " + k + " is null");
                System.arraycopy(c, 0, rgba, 4 * k, 4);
            }
            setFaceColours(faces, rgba);
        }

        /** {@code faces} (pick numbers) in {@code rgba} (four floats a face); faces null clears every one. */
        public void setFaceColours(int[] faces, float[] rgba) {
            if (faces != null && (rgba == null || rgba.length != 4 * faces.length)) {
                throw new ViewException("faceColours: " + 4 * faces.length + " numbers (rgba, 4 a face), not "
                        + (rgba == null ? 0 : rgba.length));
            }
            MemorySegment p = view.live(c("set_face_colours"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment f = faces == null ? MemorySegment.NULL : arena.allocateFrom(ValueLayout.JAVA_INT, faces);
                MemorySegment col = faces == null ? MemorySegment.NULL : floats(arena, rgba);
                int n = faces == null ? 0 : faces.length;
                view.ok(call(() -> (boolean) view.lib.setFaceColours.invoke(p, id, f, col, n)), "faceColours");
            }
        }

        public void frame() {
            MemorySegment p = view.live(c("frame"));
            view.ok(call(() -> (boolean) view.lib.frame.invoke(p, id)), "frame");
        }

        public void setXray(boolean on) {
            MemorySegment p = view.live(c("set_xray"));
            view.ok(call(() -> (boolean) view.lib.setXray.invoke(p, id, on)), "xray");
        }

        /** How the item's lines and points draw where a surface hides them: "off" (not drawn, the default), "solid" (drawn through) or "dashed" (dashed and dimmed). */
        public void setOccluded(String mode) {
            Integer m = mode == null ? null : OCCLUDED.get(mode);
            if (m == null) throw new ViewException("occluded: '" + mode + "' is not 'off', 'solid' or 'dashed'");
            MemorySegment p = view.live(c("set_occluded"));
            view.ok(call(() -> (boolean) view.lib.setOccluded.invoke(p, id, (int) m)), "occluded");
        }

        static final java.util.List<String> SHAPES = java.util.List.of("disc", "ring", "square", "diamond");
        static final java.util.List<String> STATES = java.util.List.of("normal", "hover", "selected", "first");

        /** Draws the item's lines in its own dash: {@code dash} points on, {@code gap} off; 0 is solid. */
        public void setLineStyle(float dash, float gap) {
            MemorySegment p = view.live(c("set_line_style"));
            view.ok(call(() -> (boolean) view.lib.setLineStyle.invoke(p, id, dash, gap)), "lineStyle");
        }

        /**
         * 1.42: a lines or curves item's lines {@code width} points wide, scaled like a point's size; 0 is the
         * default, 1, at most 64. Wider than a point, a lines item's segments are round-capped, and a pick reaches
         * the whole width. A negative, NaN or infinite width, one past 64, or an item of another kind is refused in
         * the library's words.
         */
        public void setLineWidth(float width) {
            MemorySegment p = view.live(c("set_line_width"));
            view.ok(call(() -> (boolean) view.lib.setLineWidth.invoke(p, id, width)), "lineWidth");
        }

        /** A points item's marker: "disc", "ring", "square" or "diamond", filled or hollow. */
        public void setPointStyle(String shape, boolean hollow) {
            int s = SHAPES.indexOf(shape);
            if (s < 0) throw new ViewException("point style: '" + shape + "' is not 'disc', 'ring', 'square' or 'diamond'");
            MemorySegment p = view.live(c("set_point_style"));
            view.ok(call(() -> (boolean) view.lib.setPointStyle.invoke(p, id, s, hollow)), "pointStyle");
        }

        /** One state a point: "normal", "hover", "selected" or "first". */
        public void setPointStates(String... states) {
            byte[] codes = new byte[states.length];
            for (int i = 0; i < states.length; i++) {
                int c = STATES.indexOf(states[i]);
                if (c < 0) throw new ViewException("point states: '" + states[i] + "' is not 'normal', 'hover', 'selected' or 'first'");
                codes[i] = (byte) c;
            }
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment raw = codes.length == 0 ? MemorySegment.NULL : arena.allocateFrom(ValueLayout.JAVA_BYTE, codes);
                MemorySegment p = view.live(c("set_point_states"));
                view.ok(call(() -> (boolean) view.lib.setPointStates.invoke(p, id, raw, (long) codes.length)), "pointStates");
            }
        }

        private static float[] units(float[] values, int per, String what) {
            if (values.length % per != 0) throw new ViewException(what + " takes " + per + " numbers each, not " + values.length);
            return values;
        }

        /** Replaces a showLines item's segments (six floats each) under the same id: colour, layer, dash, placement and on top kept. */
        public void setLines(float[] segments) {
            units(segments, 6, "setLines");
            MemorySegment p = view.live(c("set_lines"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment s = floats(arena, segments);
                view.ok(call(() -> (boolean) view.lib.setLines.invoke(p, id, s, (long) (segments.length / 6))), "setLines");
            }
        }

        /** Replaces a curves item's curves (sixteen floats each: four control points as x, y, z, w). */
        public void setCurves(float[] beziers) {
            units(beziers, 16, "setCurves");
            MemorySegment p = view.live(c("set_curves"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment b = floats(arena, beziers);
                view.ok(call(() -> (boolean) view.lib.setCurves.invoke(p, id, b, (long) (beziers.length / 16))), "setCurves");
            }
        }

        /** Replaces a points item's points (three floats each); a new count keeps the point states by index. */
        public void setPoints(float[] positions) {
            units(positions, 3, "setPoints");
            MemorySegment p = view.live(c("set_points"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment s = floats(arena, positions);
                view.ok(call(() -> (boolean) view.lib.setPoints.invoke(p, id, s, (long) (positions.length / 3))), "setPoints");
            }
        }

        /** Moves a showMesh item's vertices (as many as it was shown with); {@code normals} the same length, or null to recompute. */
        public void setMeshPositions(float[] positions, float[] normals) {
            units(positions, 3, "setMeshPositions");
            if (normals != null && normals.length != positions.length) {
                throw new ViewException("setMeshPositions has " + positions.length / 3 + " positions but " + normals.length / 3 + " normals");
            }
            MemorySegment p = view.live(c("set_mesh_positions"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment s = floats(arena, positions), n = floats(arena, normals);
                view.ok(call(() -> (boolean) view.lib.setMeshPositions.invoke(p, id, s, n, (long) (positions.length / 3))), "setMeshPositions");
            }
        }

        /**
         * Points a "point" snap lands on (view ABI 1.30): three numbers each, in the coordinates the item was shown in,
         * moving with its node 0, each answering {@code label} (at most 31 bytes of UTF-8; null or "": "point"). No
         * points clear them; they also go with the item's removal. A null label goes to the library as NULL, never as
         * "". A count not a multiple of three and a label holding a NUL are refused before the call; the library
         * refuses text, glyph, image and machining items, a label past 31 bytes and a value that is not finite, in its
         * own words. The terminal and render view libraries refuse it.
         */
        public void setSnapPoints(double[] xyz, String label) {
            if (xyz == null) throw new ViewException("setSnapPoints: points, not null (none clears them)");
            if (xyz.length % 3 != 0) throw new ViewException("setSnapPoints takes 3 numbers each, not " + xyz.length);
            if (label != null && label.indexOf('\0') >= 0) {
                throw new ViewException("snap point label \"" + label + "\": a NUL character cannot be shown (the C string ends there)");
            }
            float[] points = new float[xyz.length];
            for (int i = 0; i < xyz.length; i++) points[i] = (float) xyz[i];
            MemorySegment p = view.live(c("set_snap_points"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment s = points.length == 0 ? MemorySegment.NULL : arena.allocateFrom(ValueLayout.JAVA_FLOAT, points);
                MemorySegment l = label == null ? MemorySegment.NULL : arena.allocateFrom(label);
                view.ok(call(() -> (boolean) view.lib.setSnapPoints.invoke(p, id, s, (long) (points.length / 3), l)), "setSnapPoints");
            }
        }

        /** {@link #setSnapPoints(double[], String)} answering "point". */
        public void setSnapPoints(double[] xyz) {
            setSnapPoints(xyz, null);
        }

        /** Draws the item after every other, depth testing off; picked ahead of what is under it. */
        public void setOnTop(boolean on) {
            MemorySegment p = view.live(c("set_on_top"));
            view.ok(call(() -> (boolean) view.lib.setOnTop.invoke(p, id, on)), "onTop");
        }

        /**
         * The item's finish: "gloss" (an item shows with this until it is set) -- under the showroom
         * lighting a clear coat mirroring the room, silver at a grazing angle -- "satin" (a weaker,
         * blurred coat) or "matte" (no mirror, a faint sheen: rubber, cloth). Uploads the scene again,
         * as a show does: set it as each item is shown rather than over a finished scene item by item.
         */
        public void setFinish(String finish) {
            Integer f = finish == null ? null : FINISHES.get(finish);
            if (f == null) throw new ViewException("finish: '" + finish + "' is not 'gloss', 'satin' or 'matte'");
            MemorySegment p = view.live(c("set_finish"));
            view.ok(call(() -> (boolean) view.lib.setFinish.invoke(p, id, (int) f)), "finish");
        }

        /** {@link #setLook(String, float)} opaque. */
        public void setLook(String material) {
            setLook(material, 1f);
        }

        /** {@link #setLook(String, float)} in the default material, opaque. */
        public void setLook() {
            setLook("default", 1f);
        }

        /**
         * The item shaded in {@code material} (view ABI 1.40) -- "default", "plastic", "metal", "matte", "paint",
         * "brushed" or "glass", as showSolid names them -- at {@code opacity} (0..1, 1 opaque): any shaded item, a mesh
         * (whose show takes no material of its own), a scene, a solid, an instanced item. The opacity scales the alphas
         * the item was shown with. Uploads again, as a show does. Another material name is refused before the call; the
         * library refuses an overlay, an image, a text or points, an opacity outside 0..1, and (the render view library)
         * all but the default material at full opacity, with its own reason.
         */
        public void setLook(String material, float opacity) {
            int m = materialOf(material);
            MemorySegment p = view.live(c("set_look"));
            view.ok(call(() -> (boolean) view.lib.setLook.invoke(p, id, m, opacity)), "setLook");
        }

        /** {@link #setMaterial(String, String, Map, Map)} with no values and no textures; a null {@code wgsl} clears. */
        public void setMaterial(String wgsl, String reflection) {
            setMaterial(wgsl, reflection, null, null);
        }

        /** The item's own shading again (view ABI 1.41): {@link #setMaterial(String, String, Map, Map)} with no material. */
        public void clearMaterial() {
            setMaterial(null, null, null, null);
        }

        /**
         * The item drawn through a compiled (shadewire) material (view ABI 1.41), in place of its own colour and finish:
         * {@code wgsl} and {@code reflection} as shadewire writes them for the WGSL target, {@code values} its uniforms by
         * name (a colour3 three numbers, a float one; null for none), then each of {@code textures} (the reflection's
         * {@code file} for it, or its index as "0", to an encoded PNG, JPEG, WebP or KTX2; null for none) given in its own
         * {@link #setMaterialTexture(String, byte[])}, in name order; until then they sample white. A null {@code wgsl}
         * draws the item as before. The library refuses a reflection or a value that does not fit, a contract version it
         * does not read, and (the terminal and render view libraries) every material, with its own reason.
         */
        public void setMaterial(String wgsl, String reflection, Map<String, float[]> values, Map<String, byte[]> textures) {
            MemorySegment p = view.live(c("set_material"));
            if (wgsl == null) {
                view.ok(call(() -> (boolean) view.lib.setMaterial.invoke(p, id, MemorySegment.NULL, MemorySegment.NULL, MemorySegment.NULL)), "setMaterial");
                return;
            }
            String code = materialText(wgsl, "material"), shape = materialText(reflection == null ? "" : reflection, "material");
            String json = materialValuesJson(values);
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment w = arena.allocateFrom(code), r = arena.allocateFrom(shape);
                MemorySegment v = json == null ? MemorySegment.NULL : arena.allocateFrom(json);
                view.ok(call(() -> (boolean) view.lib.setMaterial.invoke(p, id, w, r, v)), "setMaterial");
            }
            if (textures == null) return;
            for (Map.Entry<String, byte[]> t : new java.util.TreeMap<>(textures).entrySet()) setMaterialTexture(t.getKey(), t.getValue());
        }

        /**
         * One uniform of the item's material set (view ABI 1.41): a float one number, a colour3 three -- the pipeline
         * kept, only its block written, what a slider drives. The library refuses an item with no material and a name the
         * material has not (naming those it has).
         */
        public void setMaterialValue(String name, float... value) {
            String n = materialText(Objects.requireNonNull(name, "name"), "material value '" + name + "'");
            float[] v = value == null ? new float[0] : value;
            MemorySegment p = view.live(c("set_material_value"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment s = arena.allocateFrom(n);
                MemorySegment f = arena.allocateFrom(ValueLayout.JAVA_FLOAT, v.length == 0 ? new float[1] : v);
                view.ok(call(() -> (boolean) view.lib.setMaterialValue.invoke(p, id, s, f, v.length)), "setMaterialValue");
            }
        }

        /**
         * One texture of the item's material given an encoded image (PNG, JPEG, WebP or KTX2) (view ABI 1.41), by the
         * reflection's {@code file} for it or its index as "0", replacing one given before.
         */
        public void setMaterialTexture(String name, byte[] image) {
            String n = materialText(Objects.requireNonNull(name, "name"), "material texture '" + name + "'");
            byte[] b = image == null ? new byte[0] : image;
            MemorySegment p = view.live(c("set_material_texture"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment s = arena.allocateFrom(n);
                MemorySegment bytes = arena.allocateFrom(ValueLayout.JAVA_BYTE, b.length == 0 ? new byte[1] : b);
                view.ok(call(() -> (boolean) view.lib.setMaterialTexture.invoke(p, id, s, bytes, (long) b.length)), "setMaterialTexture");
            }
        }

        /** {@link #setInstances(List, List)} with no colours of the instances' own. */
        public void setInstances(List<double[]> placements) {
            setInstances(placements, null);
        }

        /**
         * An instanced item's ({@link View#showInstances(Item, List, List)}) placements and colours replaced, as
         * showInstances takes them (view ABI 1.40): the mesh kept, only the instances written. The library refuses an
         * item that is not an instanced item and a placement that does not fit.
         */
        public void setInstances(List<double[]> placements, List<float[]> colours) {
            double[] flat = placementsOf(placements);
            float[] rgb = instanceColoursOf(colours, placements.size());
            int n = placements.size();
            MemorySegment p = view.live(c("set_instances"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment m = arena.allocateFrom(ValueLayout.JAVA_DOUBLE, flat.length == 0 ? new double[1] : flat);
                MemorySegment cs = floats(arena, rgb);
                view.ok(call(() -> (boolean) view.lib.setInstances.invoke(p, id, m, n, cs)), "setInstances");
            }
        }

        /** How many instances the item draws (view ABI 1.40); empty where it is not an instanced item. */
        public OptionalLong instanceCount() {
            MemorySegment p = view.live(c("instance_count"));
            long n = call(() -> (long) view.lib.instanceCount.invoke(p, id));
            return n < 0 ? OptionalLong.empty() : OptionalLong.of(n);
        }

        /**
         * Draws the item's edges in {@code rgb} ({@code "#rgb"}, {@code "#rrggbb"} or a CSS colour name),
         * over the view's {@link View#setEdgeColour(String, boolean)}, the item's colour and a solid's own
         * edge paint; null takes the view's colour again.
         */
        public void setEdgeColour(String rgb) { lineColourOf(LAYER_EDGES, rgb == null ? null : view.lib.colour(rgb)); }
        /** {@link #setEdgeColour(String)} with three numbers in 0..1. */
        public void setEdgeColour(float r, float g, float b) { lineColourOf(LAYER_EDGES, new float[]{r, g, b}); }
        /** The item's curves in {@code rgb}, over the view's curve colour and the item's colour; null takes the view's colour again. */
        public void setCurveColour(String rgb) { lineColourOf(LAYER_CURVES, rgb == null ? null : view.lib.colour(rgb)); }
        /** {@link #setCurveColour(String)} with three numbers in 0..1. */
        public void setCurveColour(float r, float g, float b) { lineColourOf(LAYER_CURVES, new float[]{r, g, b}); }
        /** The item's isocurves in {@code rgb}, over the view's isocurve colour and the item's colour; null takes the view's colour again. */
        public void setIsocurveColour(String rgb) { lineColourOf(LAYER_ISOCURVES, rgb == null ? null : view.lib.colour(rgb)); }
        /** {@link #setIsocurveColour(String)} with three numbers in 0..1. */
        public void setIsocurveColour(float r, float g, float b) { lineColourOf(LAYER_ISOCURVES, new float[]{r, g, b}); }

        private void lineColourOf(int layer, float[] rgb) {
            MemorySegment p = view.live(c("set_item_line_colour"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment colour = rgb == null ? MemorySegment.NULL : floats(arena, rgb);
                view.ok(call(() -> (boolean) view.lib.setItemLineColour.invoke(p, id, layer, colour)), "lineColour");
            }
        }

        /**
         * The user layer the item is on, 0..31 (every item starts on 0): it draws while the layer is on
         * ({@link View#userLayer}) and in the viewports whose {@code layerMask} has its bit. A layer past 31 is refused.
         */
        public void setUserLayer(int layer) {
            MemorySegment p = view.live(c("set_item_layer"));
            view.ok(call(() -> (boolean) view.lib.setItemLayer.invoke(p, id, layer)), "userLayer");
        }

        /** Hides the item (false) or shows it again: a hidden item draws nothing, is not picked and is left out of what the camera frames. */
        public void setVisible(boolean visible) {
            MemorySegment p = view.live(c("set_item_visible"));
            view.ok(call(() -> (boolean) view.lib.setItemVisible.invoke(p, id, visible)), "visible");
        }

        /** Draws {@code nodes} of the item as ghosts (x-ray), replacing the ones ghosted before; null or empty clears them. */
        public void setNodeGhosts(int[] nodes) {
            MemorySegment p = view.live(c("set_node_ghosts"));
            try (Arena arena = Arena.ofConfined()) {
                int n = nodes == null ? 0 : nodes.length;
                MemorySegment list = nodes == null ? MemorySegment.NULL
                        : arena.allocateFrom(ValueLayout.JAVA_INT, n == 0 ? new int[1] : nodes);
                view.ok(call(() -> (boolean) view.lib.setNodeGhosts.invoke(p, id, list, n)), "nodeGhosts");
            }
        }

        public void setNodeVisible(int node, boolean on) {
            MemorySegment p = view.live(c("set_node_visible"));
            view.ok(call(() -> (boolean) view.lib.setNodeVisible.invoke(p, id, node, on)), "nodeVisible");
        }

        /** {@link #setNodeColour(int, float[])} with the colour as text (alpha 1); null clears. */
        public void setNodeColour(int node, String rgba) {
            setNodeColour(node, rgba(view.lib, rgba));
        }

        /** Three or four numbers (alpha 1 when three); null clears. */
        public void setNodeColour(int node, float[] rgba) {
            float[] four = rgba(rgba, "nodeColour");
            MemorySegment p = view.live(c("set_node_color"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment col = floats(arena, four);
                view.ok(call(() -> (boolean) view.lib.setNodeColor.invoke(p, id, node, col)), "nodeColour");
            }
        }

        /** {@link #setNodeHighlight(int, float[])} with the colour as text: alpha 1, the colour itself; null clears. */
        public void setNodeHighlight(int node, String rgba) {
            setNodeHighlight(node, rgba(view.lib, rgba));
        }

        /** Tint {@code node} toward rgba's colour by its alpha; null clears. */
        public void setNodeHighlight(int node, float[] rgba) {
            float[] four = rgba(rgba, "nodeHighlight");
            MemorySegment p = view.live(c("set_node_highlight"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment col = floats(arena, four);
                view.ok(call(() -> (boolean) view.lib.setNodeHighlight.invoke(p, id, node, col)), "nodeHighlight");
            }
        }

        public void frameNode(int node) {
            MemorySegment p = view.live(c("frame_node"));
            view.ok(call(() -> (boolean) view.lib.frameNode.invoke(p, id, node)), "frameNode");
        }

        /** {@link #showPmi(float[])} in the default drafting blue. */
        public int showPmi() {
            return showPmi((float[]) null);
        }

        /** {@link #showPmi(float[])} with the colour as text ({@code "#rgb"}, {@code "#rrggbb"}, a CSS name); null is the default blue. */
        public int showPmi(String rgb) {
            return showPmi(rgb == null ? null : view.lib.colour(rgb));
        }

        /**
         * Draws the PMI of this item, a scene {@link View#show} showed (view ABI 1.35): every PMI item's presentation
         * polylines as one line item in {@code rgb} (null: a drafting blue), on top of the parts, and every item's callout
         * as a label, in the document's coordinates as the scene was shown. Showing it again replaces what was drawn (a
         * new colour); removing the item takes it away too. The number of PMI items the scene has (0 for a file with none,
         * where nothing is drawn). Other than three numbers is refused before the call; the library refuses an item that
         * is not a shown scene, a colour that is not finite and a reader older than PMI in its own words.
         */
        public int showPmi(float[] rgb) {
            exact(rgb, 3, "PMI colour");
            MemorySegment p = view.live(c("show_pmi"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment colour = floats(arena, rgb);
                int n = call(() -> (int) view.lib.showPmi.invoke(p, id, colour));
                if (n == PMI_NONE) throw view.lib.failure("showPmi");
                return n;
            }
        }

        /** Takes away the PMI {@link #showPmi} drew for this item, and its highlight (view ABI 1.35): false where none is drawn. */
        public boolean hidePmi() {
            MemorySegment p = view.live(c("hide_pmi"));
            return call(() -> (boolean) view.lib.hidePmi.invoke(p, id));
        }

        /** {@link #setPmiHighlight(Integer, float[])} in the default orange; a null {@code index} clears it. */
        public void setPmiHighlight(Integer index) {
            setPmiHighlight(index, (float[]) null);
        }

        /** {@link #setPmiHighlight(Integer, float[])} with the colour as text; null is the default orange. */
        public void setPmiHighlight(Integer index, String rgb) {
            setPmiHighlight(index, rgb == null ? null : view.lib.colour(rgb));
        }

        /**
         * Lights PMI item {@code index} of this scene (view ABI 1.35; numbered as the reader's PMI calls number it) in
         * {@code rgb} (null: orange): the faces and edges it targets drawn over the part, its own polylines and its label.
         * One item of a scene is lit at a time: this replaces the last; a null {@code index} clears it. Targets a reader
         * cannot place are left unlit. Other than three numbers is refused before the call; the library refuses an item
         * whose PMI is not drawn, an index past the last and a colour that is not finite in its own words.
         */
        public void setPmiHighlight(Integer index, float[] rgb) {
            exact(rgb, 3, "PMI highlight colour");
            int pmi = index == null ? PMI_NONE : index;
            MemorySegment p = view.live(c("set_pmi_highlight"));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment colour = floats(arena, rgb);
                view.ok(call(() -> (boolean) view.lib.setPmiHighlight.invoke(p, id, pmi, colour)), "pmiHighlight");
            }
        }
    }

    /**
     * A finite-element mesh shown ({@link View#showFeMesh}, view ABI 1.45): a mesh item, with {@link #range} the
     * (low, high) its values were coloured over -- the given one, or the values' own -- for
     * {@link View#showColourScale} to match.
     */
    public static final class FeMesh extends Item {
        private final float[] range;

        FeMesh(View view, int id, float[] range) {
            super(view, id, null);
            this.range = range;
        }

        /** The (low, high) the values were coloured over: a copy. */
        public float[] range() {
            return range.clone();
        }

        /**
         * Where world {@code point} (three floats, a {@link Pick}'s point) falls on this mesh (view ABI 1.45, OCCT's
         * MeshVS node and element selection): the element whose drawn faces lie nearest it, that element's node nearest
         * it, the node's drawn position and the distance to the faces. The library refuses a point not finite, or
         * where it shows no finite-element meshes, in its own words.
         */
        public FePick pick(float[] point) {
            if (point == null || point.length != 3) throw new ViewException("pick: point is 3 numbers, not " + (point == null ? 0 : point.length));
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment out = arena.allocate(FE_PICK);
                out.set(ValueLayout.JAVA_INT, off(FE_PICK, "size"), (int) FE_PICK.byteSize());
                MemorySegment at = floats(arena, point);
                MemorySegment p = view.live(c("fe_pick"));
                view.ok(call(() -> (boolean) view.lib.fePick.invoke(p, id, at, out)), "pick");
                long n = off(FE_PICK, "node_point");
                return new FePick(out.get(ValueLayout.JAVA_INT, off(FE_PICK, "element")), out.get(ValueLayout.JAVA_INT, off(FE_PICK, "node")),
                        new float[] {out.get(ValueLayout.JAVA_FLOAT, n), out.get(ValueLayout.JAVA_FLOAT, n + 4), out.get(ValueLayout.JAVA_FLOAT, n + 8)},
                        out.get(ValueLayout.JAVA_FLOAT, off(FE_PICK, "distance")));
            }
        }
    }

    /**
     * An overlay shown (view ABI 1.24): a shape, text or an image hung from an anchor of the window,
     * drawn over everything, untouched by the camera. remove, userLayer, colour (a shape's fill and
     * stroke, or text's glyphs, in place) and, for text, text work as on any item; the item calls that
     * mean nothing for an overlay (colour on an image, placement, xray, frame, ...) throw, saying it is
     * an overlay.
     */
    public static final class Overlay extends Item {
        private Anchor anchor;

        Overlay(View view, int id, Object shown, Anchor anchor) {
            super(view, id, shown);
            this.anchor = anchor;
        }

        /** The anchor it hangs from now. */
        public Anchor anchor() {
            return anchor;
        }

        /** Moved to {@code x}, {@code y} pixels inward from its anchor (cadaclysm_view_move_overlay): cheap, for a HUD element that moves every frame. */
        public void moveTo(float x, float y) {
            moveTo(anchor, x, y);
        }

        /** Hung from {@code anchor} instead, {@code x}, {@code y} pixels inward from it. */
        public void moveTo(Anchor anchor, float x, float y) {
            Anchor a = anchorOf(anchor, "moveTo");
            MemorySegment p = view.live(c("move_overlay"));
            view.ok(call(() -> (boolean) view.lib.moveOverlay.invoke(p, id, a.code, x, y)), "moveTo");
            this.anchor = a;
        }
    }

    /** A CAM job shown in a View ({@link View#showMachining}): the stock is this item; the view's timeline plays it. */
    public static final class Machining extends Item {
        Machining(View view, int id) {
            super(view, id, null);
        }

        /** Jump the timeline to the end of move {@code move} (0: the untouched stock). */
        public void seekMove(int move) {
            if (move < 0) throw new ViewException("seekMove: move " + move + " is negative");
            MemorySegment p = view.live(c("machining_seek"));
            view.ok(call(() -> (boolean) view.lib.machiningSeek.invoke(p, id, move)), "seekMove");
        }

        /** "height", "tool" or "deviation" (needs the part given to showMachining). */
        public void setColourBy(String mode) {
            int m = mode == null ? -1 : COLOUR_BY.indexOf(mode);
            if (m < 0) throw new ViewException("mode '" + mode + "': one of " + String.join(", ", COLOUR_BY));
            MemorySegment p = view.live(c("machining_colour_by"));
            view.ok(call(() -> (boolean) view.lib.machiningColourBy.invoke(p, id, m)), "colourBy");
        }

        /** {@link #setOverlays(boolean, boolean)} with both on. */
        public void setOverlays() {
            setOverlays(true, true);
        }

        /** The toolpath and the tool, each on or off. */
        public void setOverlays(boolean path, boolean tool) {
            MemorySegment p = view.live(c("machining_overlays"));
            view.ok(call(() -> (boolean) view.lib.machiningOverlays.invoke(p, id, path, tool)), "overlays");
        }

        public MachiningInfo info() {
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment out = arena.allocate(MACHINING_INFO);
                out.set(ValueLayout.JAVA_INT, off(MACHINING_INFO, "size"), (int) MACHINING_INFO.byteSize());
                MemorySegment p = view.live(c("machining_info"));
                view.ok(call(() -> (boolean) view.lib.machiningInfo.invoke(p, id, out)), "info");
                long min = off(MACHINING_INFO, "min");
                return new MachiningInfo(out.get(ValueLayout.JAVA_INT, off(MACHINING_INFO, "moves")), out.get(ValueLayout.JAVA_INT, off(MACHINING_INFO, "move")),
                        out.get(ValueLayout.JAVA_INT, off(MACHINING_INFO, "nx")), out.get(ValueLayout.JAVA_INT, off(MACHINING_INFO, "ny")),
                        out.get(ValueLayout.JAVA_FLOAT, off(MACHINING_INFO, "cell")),
                        new float[]{out.get(ValueLayout.JAVA_FLOAT, min), out.get(ValueLayout.JAVA_FLOAT, min + 4)},
                        out.get(ValueLayout.JAVA_DOUBLE, off(MACHINING_INFO, "cycle_time")));
            }
        }

        /** The stock's heights now, nx * ny floats, row y then x; waits for the GPU. */
        public float[] heights() {
            MachiningInfo i = info();
            long n = (long) i.nx() * i.ny();
            try (Arena arena = Arena.ofConfined()) {
                MemorySegment z = arena.allocate(ValueLayout.JAVA_FLOAT, Math.max(n, 1));
                MemorySegment p = view.live(c("machining_heights"));
                view.ok(call(() -> (boolean) view.lib.machiningHeights.invoke(p, id, z, n)), "heights");
                return z.asSlice(0, 4 * n).toArray(ValueLayout.JAVA_FLOAT);
            }
        }
    }

    // ---- show() and view() on the objects ---------------------------------------------

    /** cadaclysm_view.py's _camera: azimuth and elevation, in radians, as show() takes them. */
    static Camera camera(float[] eye, float[] target, float[] up, boolean ortho, Pick pick, boolean yUp) {
        double[] d = {eye[0] - target[0], eye[1] - target[1], eye[2] - target[2]};
        double[] u = {up[0], up[1], up[2]};
        if (yUp) {
            d = new double[]{d[0], -d[2], d[1]};
            u = new double[]{u[0], -u[2], u[1]};
        }
        double length = Math.sqrt(d[0] * d[0] + d[1] * d[1] + d[2] * d[2]);
        if (length == 0) length = 1;
        for (int i = 0; i < 3; i++) d[i] /= length;
        double azimuth;
        if (Math.hypot(d[0], d[1]) < 1e-4) {
            double sign = d[2] < 0 ? -1 : 1;
            azimuth = Math.atan2(-sign * u[1], -sign * u[0]);
        } else {
            azimuth = Math.atan2(d[1], d[0]);
        }
        double elevation = Math.asin(Math.max(-1, Math.min(1, d[2])));
        return new Camera(eye, target, up, ortho, azimuth, elevation, pick);
    }

    /**
     * The camera the options ask for, as Python's _aim and _zoom: the top view straight down,
     * any other angle an orbit from the front, then frame(0), then {@code fit} (a node's
     * frameNode), and only then the zoom, since framing resets the distance a zoom sets. The
     * camera calls are not checked, as Python's are; {@code fit}'s own refusals are.
     */
    void aim(ShowOptions o, Runnable fit) {
        double[] base = VIEWS.get(o.view);
        double az = o.azimuth != null ? o.azimuth : base[0];
        double el = o.elevation != null ? o.elevation : base[1];
        MemorySegment p = live(c("standard"));
        call(() -> {
            if (el >= Math.PI / 2 - 1e-9 && Math.abs(az + Math.PI / 2) < 1e-9) {
                lib.standard.invoke(p, STANDARD.get("top"));
            } else {
                lib.standard.invoke(p, STANDARD.get("front"));
                float dx = (float) (-(az + Math.PI / 2) / ORBIT_PER_PIXEL);
                float dy = (float) (el / ORBIT_PER_PIXEL);
                if (dx != 0 || dy != 0) lib.orbit.invoke(p, dx, dy);
            }
            lib.frame.invoke(p, 0);
            return null;
        });
        fit.run();
        if (o.zoom != null && o.zoom > 0) {
            float steps = (float) (Math.log(o.zoom) / -Math.log(ZOOM_PER_STEP));
            call(() -> lib.zoom.invoke(p, steps));
        }
    }

    private static Cad.Scene sceneOf(Object obj) {
        return obj instanceof Cad.Scene scene ? scene : obj instanceof Cad.Node node ? node.scene() : null;
    }

    /** The scene's file name (a node is titled by its scene, as Python's present is); "Solid" for a solid. */
    static String titleOf(Object obj) {
        Cad.Scene scene = sceneOf(obj);
        return scene != null ? Path.of(scene.path()).getFileName().toString() : "Solid";
    }

    /**
     * obj.show() ({@code orbit} false) and obj.view() (true): a fresh view; on a window library
     * it runs until the window is closed, on the terminal show() prints a still.
     */
    static Camera present(Object obj, ShowOptions o, boolean orbit) {
        return present(obj, o, orbit, null);
    }

    /** {@code transforms}, for a scene: one posed world transform per node (Pose.show), set on its item before drawing. */
    static Camera present(Object obj, ShowOptions o, boolean orbit, double[][] transforms) {
        String kind = transforms != null ? "Pose" : obj instanceof Cad.Scene ? "Scene" : obj instanceof Cad.Node ? "Node" : "Solid";
        if (o.tolerance != null && !kind.equals("Solid")) {
            throw new ViewException(kind + "." + (orbit ? "view" : "show") + " takes no tolerance: a document is drawn at the "
                    + "tolerance it was read with");
        }
        if (!VIEWS.containsKey(o.view)) throw new ViewException("view \"" + o.view + "\": one of " + new java.util.TreeSet<>(VIEWS.keySet()));
        Cad.Scene scene = sceneOf(obj);
        String up = (o.up != null ? o.up : scene != null ? scene.defaultUp() : "z").toLowerCase();
        if (!up.equals("y") && !up.equals("z")) throw new ViewException("up \"" + o.up + "\": 'y' or 'z'");
        if (o.width < 0 || o.height < 0) {
            throw new ViewException("width=" + o.width + ", height=" + o.height + ": a size is pixels, 0 or more (0 = the library decides)");
        }
        Library library = current();
        Options vo = new Options().title(o.title != null ? o.title : titleOf(obj)).width(o.width).height(o.height).up(up);
        // What the program printed goes out before the library writes a still (or a window's
        // messages) to the same output, as Python's present flushes.
        System.out.flush();
        System.err.flush();
        try (View v = new View(vo)) {
            double tolerance = o.tolerance != null ? o.tolerance : 0.05;
            Item item = o.rgbText != null ? v.show(obj, o.rgbText, tolerance) : v.show(obj, o.rgb, tolerance);
            if (transforms != null) item.setNodeTransforms(transforms);
            v.setLayer("edges", o.edges);
            v.aim(o, obj instanceof Cad.Node node ? () -> item.frameNode(node.index()) : () -> { });
            if (!orbit && !"wgpu".equals(library.kind())) {
                v.draw();
                return null;
            }
            Camera camera = v.run();
            return orbit ? camera : null;
        }
    }
}
