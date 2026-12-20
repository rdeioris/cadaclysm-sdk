/* cadaclysm_view - the Cadaclysm viewer in a host's window, over a C ABI. Generated; do not edit. */

#ifndef CADACLYSM_VIEW_H
#define CADACLYSM_VIEW_H



#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
typedef struct CadaclysmScene CadaclysmScene;
typedef struct CadaclysmBlacksmithSolid CadaclysmBlacksmithSolid;
typedef struct CadaclysmBlacksmithAnimation CadaclysmBlacksmithAnimation;

#define CADACLYSM_VIEW_ABI_MAJOR 1

/**
 * 1.5 appended `cadaclysm_view_parse_colour` (colour text for every colour this header takes).
 * 1.6 appended `cadaclysm_view_load_font`, `_show_text` and `_set_text` (text items) and
 * `CADACLYSM_VIEW_LAYER_TEXT`.
 * 1.7 the machining and timeline calls (`cadaclysm_view_show_machining` and the rest).
 * 1.8 grew `CadaclysmViewPick` (`clicks`, `has_point`, `point`) and appended
 * `cadaclysm_view_set_double_click_frames`, `_focus` and `_navigation`: a double click is
 * reported, and frames only when the host opts in.
 * 1.9 appended `cadaclysm_view_set_lighting` and `_lighting`: studio lighting beside the
 * headlight (`CADACLYSM_VIEW_LIGHTING_*`).
 * 1.10 appended the viewport cameras -- `cadaclysm_view_viewport_camera`,
 * `_set_viewport_camera`, `_set_viewport_rects`, `_aim`, `_set_pivot`, `_set_tap` and the
 * `_in` camera calls -- `CadaclysmViewViewportCamera` and `CadaclysmViewEvent.alt`.
 * 1.11 appended `cadaclysm_view_show_points`: a point cloud as one item, a disc a point.
 * 1.12 appended the texture targets -- `cadaclysm_view_create_on_device`, `_create_shared`,
 * `_texture` and `_release` -- and `CadaclysmViewDevice`, `CadaclysmViewShared` and
 * `CadaclysmViewTexture`: a view drawing into a texture the host samples, on the host's own
 * device or shared across devices on one GPU.
 * 1.13 appended `cadaclysm_view_set_occluded`: an item's lines and points where a surface
 * hides them -- not drawn, drawn, or dashed and dimmed.
 * 1.14 appended `cadaclysm_view_set_analysis` and `_analysis`, and `CadaclysmViewAnalysis`:
 * zebra stripes, isophotes or curvature colour over every surface, for judging it.
 * 1.15 added `CADACLYSM_VIEW_LIGHTING_SHOWROOM` to `cadaclysm_view_set_lighting`: a showroom
 * fixed in the world mirrored in a clear coat over the parts' colours.
 * 1.16 appended `CadaclysmViewViewport::layer_mask`, `cadaclysm_view_set_item_layer` and `cadaclysm_view_set_user_layer`.
 * 1.17 added `CADACLYSM_VIEW_WINDOW_KMS`: the view drawn straight onto a Linux display through
 * the kernel's mode setting, with no window system.
 * 1.18 appended `cadaclysm_view_set_finish`: an item's finish -- gloss, satin or matte -- so
 * rubber and trim draw under the showroom's lights without its clear coat.
 * 1.19 appended `cadaclysm_view_kms_info` and `cadaclysm_view_kms_probe`, and
 * `CadaclysmViewKmsInfo`: how a KMS view draws onto its display, and how one would.
 * 1.20 appended `cadaclysm_view_set_occluded_style` and `_occluded_style`, and
 * `CadaclysmViewOccludedStyle`: the dash, gap, dim and colour of every DASHED item's hidden
 * lines and points.
 * 1.21 appended `cadaclysm_view_show_solid_faces` and `CADACLYSM_VIEW_MATERIAL_*`: a solid
 * in a material and an opacity, all its faces or only some (a trim's ghost); and a shown
 * solid's faces are numbered as the solid numbers them, exact or as triangles.
 * 1.22 appended snapping: `CadaclysmViewSnapSettings`, `CadaclysmViewSnap`, the
 * `CADACLYSM_VIEW_SNAP_*` kinds and six calls -- the vertex, midpoint, arc centre, quadrant,
 * edge, face, grid or plane point under the cursor, and the marker the view draws there.
 * 1.23 appended `cadaclysm_view_set_line_colour`, `_line_colour` and `_set_item_line_colour`:
 * the colour of the edges, curves and isocurves (`CADACLYSM_VIEW_LAYER_EDGES`, `_CURVES`,
 * `_ISOCURVES`), view-wide and per item.
 * 1.24 appended overlays -- a HUD over the whole window, untouched by the camera:
 * `cadaclysm_view_show_overlay` (2D shapes as Beziers, filled and stroked),
 * `_show_overlay_image`, `_move_overlay`, `CadaclysmViewOverlay`,
 * `CadaclysmViewOverlayImage` and `CADACLYSM_VIEW_TEXT_SCREEN`; grew `CadaclysmViewText`
 * (`order`) and `CadaclysmViewPick` (`overlay`).
 * 1.25 appended `cadaclysm_view_stats` and `CadaclysmViewStats`: the frames a view has
 * drawn and the last one's CPU and GPU time, triangles and draw calls -- an FPS counter that
 * stays right while the scene is still.
 * 1.26 appended `cadaclysm_view_next_event`, `cadaclysm_view_close`,
 * `CadaclysmViewInputEvent`, the `CADACLYSM_VIEW_INPUT_EVENT_*` kinds and the
 * `CADACLYSM_VIEW_MOD_*` bits: the input a view's own window handled -- pointer, wheel, key,
 * resize, pick, snap and close -- queued for the host to read one at a time.
 * 1.27 appended `cadaclysm_view_play_animation`, `_timeline_remove`, `_set_item_visible` and
 * `_set_node_ghosts`, `CadaclysmViewAnimationBinding`, `CADACLYSM_VIEW_ALL_NODES` and
 * `CADACLYSM_VIEW_INPUT_EVENT_TIMELINE`: a kernel animation played on the view's timeline,
 * bound to shown items and nodes; an item hidden and shown whole; nodes drawn x-ray.
 * 1.28 appended cadaclysm_view_set_line_style, _set_point_style, _set_point_states, _set_point_state_colours, _set_viewport_label, _set_viewport_border and _set_on_top, the CADACLYSM_VIEW_POINT_* shapes and states, and CadaclysmViewPick.viewport_label: the View's 2D drafting styles.
 * 1.29 appended cadaclysm_view_set_lines, _set_curves, _set_points, _set_mesh_positions and _show_glyphs, and the CADACLYSM_VIEW_GLYPH_* kinds: the View's live geometry and glyphs.
 * 1.30: picking and snapping (P3): appended cadaclysm_view_set_pick_aperture, _pick_rect, _set_snap_points and _set_snap_base, CadaclysmViewRectHit, the CADACLYSM_VIEW_HIT_* kinds, and the snap kinds END, INTERSECTION, POINT and ALIGNMENT with CADACLYSM_VIEW_SNAP_DEFAULT. The pick grew (segment, distance_px), the snap grew (label, the lock, the guides), and the input event grew a tail for both, its snap frozen as CadaclysmViewEventSnap.
 * 1.31 appended `cadaclysm_view_set_clip_plane` and `_clip_plane`, `CadaclysmViewClipPlane` and
 * `CADACLYSM_VIEW_CLIP_PLANES`: six view-wide clip planes, each with an optional cap and hatch.
 * 1.32 appended `cadaclysm_view_set_clip_mode`, `_clip_mode`, `_set_viewport_clip_plane`,
 * `_viewport_clip_plane`, `_set_viewport_clip_mode` and `_viewport_clip_mode`, the
 * `CADACLYSM_VIEW_CLIP_INTERSECTION`, `_CUTAWAY` and `_INHERIT` modes and
 * `CADACLYSM_VIEW_CLIP_VIEWPORTS`, and grew `CadaclysmViewClipPlane` by the outline (120 bytes):
 * per-viewport clip sets, the cutaway and the cut's outline.
 * 1.33 appended `cadaclysm_view_set_textures` and `_textures`: a material's base-colour
 * texture (a glTF's, `cadaclysm_node_material`) drawn on its part, on by default.
 * 1.34 appended `cadaclysm_view_image_of`: one camera's picture drawn offscreen at a size of
 * its own -- no grid, no overlays, a layer mask and a background -- the web View's `image`.
 * 1.35 appended `cadaclysm_view_show_pmi`, `_hide_pmi`, `_pmi_at` and `_set_pmi_highlight`
 * and `CADACLYSM_VIEW_PMI_NONE`: a read scene's PMI drawn over it -- presentation polylines,
 * callout labels -- and a picked item's target faces and edges lit.
 * 1.36 appended `cadaclysm_view_show_nurbs` and `_show_profiles` -- NURBS curves and profiles
 * as one curves item each, a pick on them answering the curve or profile (`node`), its piece
 * or segment (`segment`) and, on a curve, its parameter (`t`) -- and grew `CadaclysmViewPick`
 * (`has_t`, `t`: 64 bytes) and `CadaclysmViewInputEvent` (`pick_has_t`, `pick_t`: 440 bytes).
 * 1.37 appended `cadaclysm_view_item_count` and `cadaclysm_view_items`: the items alive, their
 * ids in drawing order; and `cadaclysm_view_set_grid_style`: the grid's axes, step, extent and fit.
 * 1.38 appended no call: `cadaclysm_view_play_animation` plays a camera -- an animation's eye
 * and look tracks move the view's own camera, with no binding needed.
 * 1.39 appended `CADACLYSM_VIEW_WINDOW_ANDROID` and `CADACLYSM_VIEW_WINDOW_UIKIT`: a view in an
 * Android app's `ANativeWindow` (Vulkan) and in an iOS app's `UIView` (Metal).
 * 1.40 (view API gaps) appended `cadaclysm_view_look_at` and `cadaclysm_view_looking_at` -- a camera put at an eye looking at a target, and read back so -- and grew `CadaclysmViewClipPlane` by `cap_alpha` and `reserved_1_40` (128 bytes): a translucent cap; `cadaclysm_view_set_item_visible` hides and shows overlays too.
 * 1.40 also appended `cadaclysm_view_show_instances`, `_set_instances` and `_instance_count`: one
 * item's triangles drawn at many placements, uploaded once; `cadaclysm_view_set_look`: a
 * material and an opacity on any shaded item, a mesh included; and `cadaclysm_view_show_decal`
 * with `CadaclysmViewDecal` and the `CADACLYSM_VIEW_DECAL_*` constants: an image laid on an
 * item's faces.
 * 1.41 appended `cadaclysm_view_set_material`, `_set_material_value` and
 * `_set_material_texture`: a compiled (shadewire) material drawn on an item through the View's
 * physically based lighting, its uniforms and textures set by name; and
 * `cadaclysm_view_set_samples` and `_samples`: how many frames a resting view and an image
 * average -- translucency became a hashed alpha test, converging to the exact blend.
 * 1.42 appended `cadaclysm_view_set_line_width`: a lines or curves item's lines drawn wider
 * than a pixel, in points, and picked over their whole width.
 * 1.43 (an XR host's frame) appended `cadaclysm_view_create_on_native` and
 * `cadaclysm_view_draw_into_native`, `CadaclysmViewNativeDevice`, `CadaclysmViewNativeTexture`,
 * `CadaclysmViewTargetShot` and the `CADACLYSM_VIEW_NATIVE_*` and `CADACLYSM_VIEW_FORMAT_*`
 * constants: a view on a host's own GPU device (as compushady exports it), drawing a stereo
 * frame straight into the host's array texture and depth, both eyes in one multiview pass;
 * `cadaclysm_view_set_multiview` and `_stereo_frames`; `cadaclysm_view_show_parts` and
 * `CadaclysmViewParts`: a host-built model, a node a part, its triangles face by face and its
 * edges as polylines; `cadaclysm_view_set_node_highlights` and `_set_hidden_nodes` (many nodes
 * at once), `_set_hidden_faces`, and `cadaclysm_view_lod_status` with `CadaclysmViewLodStatus`.
 * 1.44 appended `cadaclysm_view_project_in` -- a world point's pixel on a viewport, the pixel
 * a pick there takes -- and `cadaclysm_view_clear`, every item taken away in one call, and
 * grew `CadaclysmViewMesh` by `colours`: a colour for every vertex.
 * 1.45 (FE mesh presentation, OCCT's `MeshVS` and `AIS_ColorScale`) appended
 * `cadaclysm_view_show_fe_mesh` with `CadaclysmViewFeMesh` and the `CADACLYSM_VIEW_FE_*`
 * element kinds -- a finite-element mesh's outer faces coloured by a value a node or an
 * element through a ramp, with its element edges --, `cadaclysm_view_ramp_colour` and the
 * `CADACLYSM_VIEW_RAMP_*` ramps, and `cadaclysm_view_show_colour_scale` with
 * `CadaclysmViewColourScale`: the ramp's legend over the window, and
 * `cadaclysm_view_show_fe_vectors` with `CadaclysmViewFeVectors`: an arrow a point, coloured
 * by its magnitude; `CadaclysmViewFeMesh.displacements`: the mesh drawn deformed; the
 * quadratic `CADACLYSM_VIEW_FE_*` kinds, drawn curved; `CadaclysmViewFeMesh.bands` and
 * `CadaclysmViewColourScale.bands`: banded contours and their stepped scale;
 * `cadaclysm_view_fe_pick` with `CadaclysmViewFePick`: a pick's element and nearest node;
 * `cadaclysm_view_show_view_cube`, `_show_trihedron` and `_aim_cube_face` with
 * `CadaclysmViewOrientation` and the `CADACLYSM_VIEW_CUBE_*` faces: the view cube and the
 * world's axes, turning with the camera.
 */
#define CADACLYSM_VIEW_ABI_MINOR 45

/**
 * A finite-element's kind (1.45, `CadaclysmViewFeMesh`), its nodes numbered as VTK numbers
 * its linear cells: a three-node triangle.
 */
#define CADACLYSM_VIEW_FE_TRI3 0

/**
 * A four-node quadrilateral, its nodes round its edge.
 */
#define CADACLYSM_VIEW_FE_QUAD4 1

/**
 * A four-node tetrahedron: nodes 0-2 counter-clockwise seen from node 3.
 */
#define CADACLYSM_VIEW_FE_TET4 2

/**
 * An eight-node hexahedron: 0-3 the bottom face counter-clockwise seen from above, 4-7 the
 * top face above them.
 */
#define CADACLYSM_VIEW_FE_HEX8 3

/**
 * A six-node wedge: 0-2 the bottom triangle turning towards the top one, 3-5 above them.
 */
#define CADACLYSM_VIEW_FE_WEDGE6 4

/**
 * A five-node pyramid: 0-3 the base turning towards the apex, 4.
 */
#define CADACLYSM_VIEW_FE_PYRAMID5 5

/**
 * The quadratic kinds, numbered as VTK numbers its quadratic cells -- the linear kind's
 * corners, then a node on each edge -- and drawn curved through those nodes: a six-node
 * triangle, corners 0-2 then edges 0-1, 1-2, 2-0.
 */
#define CADACLYSM_VIEW_FE_TRI6 6

/**
 * An eight-node quadrilateral: corners 0-3, then edges 0-1, 1-2, 2-3, 3-0.
 */
#define CADACLYSM_VIEW_FE_QUAD8 7

/**
 * A ten-node tetrahedron: corners 0-3, then edges 0-1, 1-2, 2-0, 0-3, 1-3, 2-3.
 */
#define CADACLYSM_VIEW_FE_TET10 8

/**
 * A twenty-node hexahedron: corners 0-7, then edges 0-1, 1-2, 2-3, 3-0, 4-5, 5-6, 6-7, 7-4,
 * 0-4, 1-5, 2-6, 3-7.
 */
#define CADACLYSM_VIEW_FE_HEX20 9

/**
 * A fifteen-node wedge: corners 0-5, then edges 0-1, 1-2, 2-0, 3-4, 4-5, 5-3, 0-3, 1-4, 2-5.
 */
#define CADACLYSM_VIEW_FE_WEDGE15 10

/**
 * A thirteen-node pyramid: corners 0-4, then edges 0-1, 1-2, 2-3, 3-0, 0-4, 1-4, 2-4, 3-4.
 */
#define CADACLYSM_VIEW_FE_PYRAMID13 11

/**
 * A colour ramp (1.45, `cadaclysm_view_ramp_colour`, `CadaclysmViewFeMesh::ramp`): blue
 * through cyan, green and yellow to red (hue 240 to 0 at full saturation).
 */
#define CADACLYSM_VIEW_RAMP_RAINBOW 0

/**
 * Viridis: dark violet through teal to yellow, even in lightness.
 */
#define CADACLYSM_VIEW_RAMP_VIRIDIS 1

/**
 * Black to white.
 */
#define CADACLYSM_VIEW_RAMP_GREY 2

/**
 * Blue through a light grey to red (Moreland's cool-warm), for values about a middle.
 */
#define CADACLYSM_VIEW_RAMP_COOL_WARM 3

/**
 * A decal's projection (1.40, `CadaclysmViewDecal::projection`): straight along the normal of
 * `right` x `up` onto the faces looking towards it.
 */
#define CADACLYSM_VIEW_DECAL_PLANAR 0

/**
 * Wrapped round the axis through `centre` along `right`, its centre in direction `up`.
 */
#define CADACLYSM_VIEW_DECAL_CYLINDRICAL 1

/**
 * A decal's mode (1.40, `CadaclysmViewDecal::mode`): printed over the faces, by its alpha,
 * clipped to its rectangle.
 */
#define CADACLYSM_VIEW_DECAL_OVERLAY 0

/**
 * In place of the target's triangles it covers, the image repeating over them, a texel under
 * half alpha a hole: a perforated skin, a grille.
 */
#define CADACLYSM_VIEW_DECAL_REPLACE 1

/**
 * No PMI item (1.35): what `cadaclysm_view_pmi_at` answers for a pick on anything else, what
 * `cadaclysm_view_set_pmi_highlight` takes to clear, `cadaclysm_view_show_pmi`'s failure.
 */
#define CADACLYSM_VIEW_PMI_NONE UINT32_MAX

#define CADACLYSM_VIEW_WINDOW_WIN32 1

#define CADACLYSM_VIEW_WINDOW_XLIB 2

#define CADACLYSM_VIEW_WINDOW_XCB 3

#define CADACLYSM_VIEW_WINDOW_WAYLAND 4

#define CADACLYSM_VIEW_WINDOW_APPKIT 5

/**
 * A display driven through KMS, with no X11 or Wayland (1.17): a Linux console, a Raspberry Pi,
 * a kiosk. The view takes the display over at the first draw and puts its previous picture
 * back at `cadaclysm_view_destroy`; the host feeds input (`cadaclysm_view_input`) from evdev or
 * libinput. Any Vulkan device draws it: one that imports DMA-BUFs (`VK_EXT_external_memory_dma_buf`
 * and `VK_EXT_image_drm_format_modifier`) into the display's own buffers -- GBM's
 * (`libgbm.so.1`, loaded at run time) or its own where it is the display's device -- and any
 * other, a software Vulkan included, offscreen with a copy into the display's buffers each frame
 * (`CADACLYSM_KMS_COPY=1` forces the copy). Linux only.
 */
#define CADACLYSM_VIEW_WINDOW_KMS 6

/**
 * An Android app's window (1.39): `window` is the `ANativeWindow*` of its `Surface`
 * (`ANativeWindow_fromSurface`), held by the host until `cadaclysm_view_destroy`; `display`
 * unused. Drawn with Vulkan. The host feeds touches through `cadaclysm_view_input`.
 */
#define CADACLYSM_VIEW_WINDOW_ANDROID 7

/**
 * An iOS app's view (1.39): `window` is a `UIView*` whose layer is a `CAMetalLayer` (its
 * `layerClass`); `display` unused. Drawn with Metal, on the main thread. The host feeds
 * touches through `cadaclysm_view_input`.
 */
#define CADACLYSM_VIEW_WINDOW_UIKIT 8

/**
 * `CadaclysmViewKmsInfo.path` (1.19): the display's buffers allocated by GBM on the display's
 * device and drawn into by the GPU, a second device -- a Raspberry Pi, most ARM boards. No copy.
 */
#define CADACLYSM_VIEW_KMS_GBM 1

/**
 * The GPU's own buffers, exported to the display, which is the same device -- a PC's AMD or
 * Intel GPU, virtio-gpu under Venus. No copy.
 */
#define CADACLYSM_VIEW_KMS_GPU 2

/**
 * Drawn offscreen and copied by the CPU into the display's buffers each frame: no Vulkan
 * device here imports them (a software Vulkan such as lavapipe), or `CADACLYSM_KMS_COPY=1`.
 */
#define CADACLYSM_VIEW_KMS_COPY 3

#define CADACLYSM_VIEW_SURFACES_EXACT 0

#define CADACLYSM_VIEW_SURFACES_TRIANGLES 1

/**
 * The grid keeps up with the model, except for what an animation turns (1.37, the default):
 * `cadaclysm_view_set_grid_style`'s `fit` for an automatic grid (`extent` 0).
 */
#define CADACLYSM_VIEW_GRID_FIT_STEADY 0

/**
 * The grid is laid again after every change, every frame of an animation too (1.37).
 */
#define CADACLYSM_VIEW_GRID_FIT_FOLLOW 1

/**
 * The grid is laid once, from the model when this is set, and kept (1.37).
 */
#define CADACLYSM_VIEW_GRID_FIT_HOLD 2

#define CADACLYSM_VIEW_LIGHTING_HEADLIGHT 0

#define CADACLYSM_VIEW_LIGHTING_STUDIO 1

/**
 * A showroom mirrored in a clear coat (1.15): the View's; the other renderers refuse it.
 */
#define CADACLYSM_VIEW_LIGHTING_SHOWROOM 2

/**
 * An item's finish (`cadaclysm_view_set_finish`, 1.18): gloss, the default -- under showroom
 * lighting a clear coat mirroring the room, sharp and silver at a grazing angle.
 */
#define CADACLYSM_VIEW_FINISH_GLOSS 0

/**
 * Satin: a weaker, blurred coat -- the room's lights as soft glows, not their outlines.
 */
#define CADACLYSM_VIEW_FINISH_SATIN 1

/**
 * Matte: no mirror at all, a faint grey sheen at a grazing angle -- rubber, cloth, primer.
 */
#define CADACLYSM_VIEW_FINISH_MATTE 2

/**
 * A shown solid's material (`cadaclysm_view_show_solid_faces`, 1.21): the headlight every
 * other item is drawn with.
 */
#define CADACLYSM_VIEW_MATERIAL_DEFAULT 0

/**
 * Plastic.
 */
#define CADACLYSM_VIEW_MATERIAL_PLASTIC 1

/**
 * Metal: a dimmer diffuse and a broad highlight in the body's own colour.
 */
#define CADACLYSM_VIEW_MATERIAL_METAL 2

/**
 * Matte rubber: hardly any highlight.
 */
#define CADACLYSM_VIEW_MATERIAL_MATTE 3

/**
 * Gloss paint: a small, hard white highlight.
 */
#define CADACLYSM_VIEW_MATERIAL_PAINT 4

/**
 * Brushed metal: the highlight smeared along the surface.
 */
#define CADACLYSM_VIEW_MATERIAL_BRUSHED 5

/**
 * Glass: drawn at its opacity, dithered as any translucent part is.
 */
#define CADACLYSM_VIEW_MATERIAL_GLASS 6

/**
 * What a snap may land on (`CadaclysmViewSnapSettings.kinds`, 1.22), and the one it landed on
 * (`CadaclysmViewSnap.kind`): an item's vertex.
 */
#define CADACLYSM_VIEW_SNAP_VERTEX 1

/**
 * An edge's midpoint.
 */
#define CADACLYSM_VIEW_SNAP_MIDPOINT 2

/**
 * A circular edge's centre, found by hovering the edge or the centre.
 */
#define CADACLYSM_VIEW_SNAP_CENTRE 4

/**
 * A circular edge's quadrant point: 0, 90, 180 or 270 degrees around its axis.
 */
#define CADACLYSM_VIEW_SNAP_QUADRANT 8

/**
 * The nearest point on an edge.
 */
#define CADACLYSM_VIEW_SNAP_EDGE 16

/**
 * The point on the surface under the cursor.
 */
#define CADACLYSM_VIEW_SNAP_FACE 32

/**
 * The nearest grid intersection on the work plane (`cadaclysm_view_set_work_plane`), or on the
 * viewport's grid plane.
 */
#define CADACLYSM_VIEW_SNAP_GRID 64

/**
 * The point on the work plane, or the viewport's grid plane, under the cursor.
 */
#define CADACLYSM_VIEW_SNAP_PLANE 128

/**
 * 1.30: an end of a `cadaclysm_view_show_lines` segment or a `cadaclysm_view_show_curves`
 * Bezier, the joins inside a chained run included (which `VERTEX` never reaches).
 */
#define CADACLYSM_VIEW_SNAP_END 256

/**
 * 1.30: where two edges cross on screen. An edge never intersects itself: an edge crossing
 * itself (a looping Bezier, a spiral chain) gives no intersection there.
 */
#define CADACLYSM_VIEW_SNAP_INTERSECTION 512

/**
 * 1.30: a point a host gave an item to snap to (`cadaclysm_view_set_snap_points`), answered
 * with its label.
 */
#define CADACLYSM_VIEW_SNAP_POINT 1024

/**
 * 1.30: a point lined up with an earlier snap's point, along the work plane's directions or
 * the screen's, with the guides it lies on.
 */
#define CADACLYSM_VIEW_SNAP_ALIGNMENT 2048

/**
 * Every kind: 4095 since 1.30. A 1.29 library refuses bits past 255, so a host built against
 * 1.30 that may load an older library passes 255 (the 1.22 kinds) there, after checking the
 * minor of `cadaclysm_view_abi_version()`: `CADACLYSM_VIEW_SNAP_DEFAULT` and this are for a
 * 1.30 library only.
 */
#define CADACLYSM_VIEW_SNAP_ALL 4095

/**
 * The kinds a host passes for the library's default set (1.30): 1.22's eight and `POINT`,
 * which fires only where `cadaclysm_view_set_snap_points` gave points. A view starts with
 * snapping off; a wrapper's bare `set_snap()` passes this.
 */
#define CADACLYSM_VIEW_SNAP_DEFAULT 1279

/**
 * `CadaclysmViewRectHit.kind` (1.30): a face, as the pick numbers it.
 */
#define CADACLYSM_VIEW_HIT_FACE 1

/**
 * A node of an item with no face ranges (a mesh shown with `cadaclysm_view_show_mesh`).
 */
#define CADACLYSM_VIEW_HIT_NODE 2

/**
 * A `cadaclysm_view_show_lines` segment or a `cadaclysm_view_show_curves` Bezier, by its index.
 */
#define CADACLYSM_VIEW_HIT_SEGMENT 3

/**
 * A kernel solid's or a read scene's edge, by its kernel edge index (as the pick's `segment`).
 */
#define CADACLYSM_VIEW_HIT_EDGE 4

/**
 * A point's or a glyph's index.
 */
#define CADACLYSM_VIEW_HIT_POINT 5

/**
 * `CadaclysmViewAnalysis.mode` (1.14): surfaces drawn as lit, the default.
 */
#define CADACLYSM_VIEW_ANALYSIS_NONE 0

/**
 * Zebra stripes: the surface as a mirror in a cylinder of light bands fixed to the camera.
 */
#define CADACLYSM_VIEW_ANALYSIS_ZEBRA 1

/**
 * Isophotes: dark lines of equal angle between the normal and one light.
 */
#define CADACLYSM_VIEW_ANALYSIS_ISOPHOTES 2

/**
 * Curvature as false colour, blue at `-range`, green at 0, red at `+range`: Gaussian.
 */
#define CADACLYSM_VIEW_ANALYSIS_GAUSSIAN 3

/**
 * Mean curvature.
 */
#define CADACLYSM_VIEW_ANALYSIS_MEAN 4

/**
 * The smaller principal curvature.
 */
#define CADACLYSM_VIEW_ANALYSIS_MIN 5

/**
 * The larger principal curvature.
 */
#define CADACLYSM_VIEW_ANALYSIS_MAX 6

/**
 * The number of clip-plane slots (1.31).
 */
#define CADACLYSM_VIEW_CLIP_PLANES 6

/**
 * A clip set's mode (1.32): drawn where every plane keeps (1.31's, the default).
 */
#define CADACLYSM_VIEW_CLIP_INTERSECTION 0

/**
 * A clip set's mode (1.32): hidden only where every plane hides (a cutaway).
 */
#define CADACLYSM_VIEW_CLIP_CUTAWAY 1

/**
 * A viewport's clip mode (1.32): no set of its own, the view-wide set.
 */
#define CADACLYSM_VIEW_CLIP_INHERIT 2

/**
 * The viewports that may have a clip set of their own (1.32).
 */
#define CADACLYSM_VIEW_CLIP_VIEWPORTS 8

#define CADACLYSM_VIEW_BACKEND_ANY 0

#define CADACLYSM_VIEW_BACKEND_VULKAN 1

#define CADACLYSM_VIEW_BACKEND_D3D12 2

#define CADACLYSM_VIEW_BACKEND_METAL 3

#define CADACLYSM_VIEW_STANDARD_TOP 0

#define CADACLYSM_VIEW_STANDARD_FRONT 1

#define CADACLYSM_VIEW_STANDARD_RIGHT 2

#define CADACLYSM_VIEW_STANDARD_ISO 3

#define CADACLYSM_VIEW_LAYER_SURFACES 0

#define CADACLYSM_VIEW_LAYER_EDGES 1

#define CADACLYSM_VIEW_LAYER_CURVES 2

#define CADACLYSM_VIEW_LAYER_ISOCURVES 3

#define CADACLYSM_VIEW_LAYER_GRID 4

/**
 * Every text item, labels and world text (1.6).
 */
#define CADACLYSM_VIEW_LAYER_TEXT 5

#define CADACLYSM_VIEW_TEXT_LABEL 0

#define CADACLYSM_VIEW_TEXT_WORLD 1

/**
 * An overlay's text (1.24): placed in the window, not at a point -- `align` is the anchor
 * (`CADACLYSM_VIEW_ALIGN_*`, a corner, an edge's middle or the centre of the window, and
 * the same point of the text's box), `offset` the pixels inward from it (as
 * `cadaclysm_view_move_overlay` says), `order` its place among the overlays. Drawn after
 * everything else, never hidden by the scene; `at`, `right`, `up` and `on_top` are not
 * read.
 */
#define CADACLYSM_VIEW_TEXT_SCREEN 2

/**
 * What an item's lines and points draw where a surface is in front of them
 * (`cadaclysm_view_set_occluded`, 1.13): not drawn (the default).
 */
#define CADACLYSM_VIEW_OCCLUDED_OFF 0

/**
 * Drawn through, as where they are visible.
 */
#define CADACLYSM_VIEW_OCCLUDED_SOLID 1

/**
 * Drawn through, dashed and dimmed; a point as a dimmed ring.
 */
#define CADACLYSM_VIEW_OCCLUDED_DASHED 2

/**
 * 1.28: a points item's marker (`cadaclysm_view_set_point_style`).
 */
#define CADACLYSM_VIEW_POINT_DISC 0

#define CADACLYSM_VIEW_POINT_RING 1

#define CADACLYSM_VIEW_POINT_SQUARE 2

#define CADACLYSM_VIEW_POINT_DIAMOND 3

/**
 * 1.28: one point's state (`cadaclysm_view_set_point_states`): hover and selected recolour
 * it (`cadaclysm_view_set_point_state_colours`), first rings it.
 */
#define CADACLYSM_VIEW_POINT_STATE_NORMAL 0

#define CADACLYSM_VIEW_POINT_STATE_HOVER 1

#define CADACLYSM_VIEW_POINT_STATE_SELECTED 2

#define CADACLYSM_VIEW_POINT_STATE_FIRST 3

/**
 * 1.29: a glyph's kind (`cadaclysm_view_show_glyphs`).
 * ARROW: a filled arrowhead pointing along the glyph's direction, tip at the anchor.
 */
#define CADACLYSM_VIEW_GLYPH_ARROW 0

/**
 * TICK: a 45-degree slash, a dimension tick.
 */
#define CADACLYSM_VIEW_GLYPH_TICK 1

/**
 * CROSS: a diagonal cross, an X.
 */
#define CADACLYSM_VIEW_GLYPH_CROSS 2

/**
 * SQUARE: an outlined square.
 */
#define CADACLYSM_VIEW_GLYPH_SQUARE 3

/**
 * TRIANGLE: an outlined triangle.
 */
#define CADACLYSM_VIEW_GLYPH_TRIANGLE 4

/**
 * PARALLEL: the constraint mark, two parallel slashes.
 */
#define CADACLYSM_VIEW_GLYPH_PARALLEL 5

/**
 * PERPENDICULAR: the constraint mark, an upright on a base line.
 */
#define CADACLYSM_VIEW_GLYPH_PERPENDICULAR 6

/**
 * COINCIDENT: the constraint mark, a dot in a ring.
 */
#define CADACLYSM_VIEW_GLYPH_COINCIDENT 7

/**
 * TANGENT: the constraint mark, a ring on a line.
 */
#define CADACLYSM_VIEW_GLYPH_TANGENT 8

/**
 * FIXED: the constraint mark, a ground line with hatching.
 */
#define CADACLYSM_VIEW_GLYPH_FIXED 9

/**
 * HORIZONTAL: the constraint mark, a horizontal bar.
 */
#define CADACLYSM_VIEW_GLYPH_HORIZONTAL 10

/**
 * VERTICAL: the constraint mark, a vertical bar.
 */
#define CADACLYSM_VIEW_GLYPH_VERTICAL 11

/**
 * Text alignment: which point of the text's box sits at `at` (labels: at the anchor plus
 * `offset`). The baseline is not a choice: "bottom" is the box's bottom.
 */
#define CADACLYSM_VIEW_ALIGN_TOP_LEFT 0

#define CADACLYSM_VIEW_ALIGN_TOP 1

#define CADACLYSM_VIEW_ALIGN_TOP_RIGHT 2

#define CADACLYSM_VIEW_ALIGN_LEFT 3

#define CADACLYSM_VIEW_ALIGN_CENTRE 4

#define CADACLYSM_VIEW_ALIGN_RIGHT 5

#define CADACLYSM_VIEW_ALIGN_BOTTOM_LEFT 6

#define CADACLYSM_VIEW_ALIGN_BOTTOM 7

#define CADACLYSM_VIEW_ALIGN_BOTTOM_RIGHT 8

/**
 * A viewport camera's kind (`CadaclysmViewViewportCamera.kind`, 1.10).
 */
#define CADACLYSM_VIEW_CAMERA_ORBIT 0

#define CADACLYSM_VIEW_CAMERA_FLY 1

#define CADACLYSM_VIEW_CAMERA_ORTHO 2

#define CADACLYSM_VIEW_CAMERA_FIXED 3

#define CADACLYSM_VIEW_GRID_NONE 0

#define CADACLYSM_VIEW_GRID_TOP 1

#define CADACLYSM_VIEW_GRID_FRONT 2

#define CADACLYSM_VIEW_GRID_RIGHT 3

#define CADACLYSM_VIEW_EVENT_DOWN 1

#define CADACLYSM_VIEW_EVENT_MOVE 2

#define CADACLYSM_VIEW_EVENT_UP 3

#define CADACLYSM_VIEW_EVENT_CANCEL 4

#define CADACLYSM_VIEW_EVENT_WHEEL 5

#define CADACLYSM_VIEW_EVENT_KEY 6

#define CADACLYSM_VIEW_POINTER_MOUSE 0

#define CADACLYSM_VIEW_POINTER_TOUCH 1

#define CADACLYSM_VIEW_POINTER_PEN 2

#define CADACLYSM_VIEW_BUTTON_LEFT 0

#define CADACLYSM_VIEW_BUTTON_MIDDLE 1

#define CADACLYSM_VIEW_BUTTON_RIGHT 2

/**
 * The user asked to close (Escape).
 */
#define CADACLYSM_VIEW_INPUT_CLOSE 1

/**
 * A pick was asked: its answer comes from `cadaclysm_view_pick_result`, which the host calls
 * after its draws until it answers. `cadaclysm_view_needs_draw` stays true until that call
 * takes the answer. A double click's answer says `clicks` 2; it frames what it hit, when
 * that call takes it, only after `cadaclysm_view_set_double_click_frames(view, true)`.
 */
#define CADACLYSM_VIEW_INPUT_PICKED 2

/**
 * `cadaclysm_view_navigation` (1.8): a left drag orbits about the target.
 */
#define CADACLYSM_VIEW_NAVIGATION_ORBIT 0

/**
 * `cadaclysm_view_navigation` (1.8): fly mode -- a left drag turns the view about the eye.
 * Entered by a fly key (W, A, S, D, E, Q) and kept after it is let go; Tab toggles it, and
 * framing, a standard view or `cadaclysm_view_focus` leave it.
 */
#define CADACLYSM_VIEW_NAVIGATION_FLY 1

/**
 * `cadaclysm_view_pump`: the view's own window is open.
 */
#define CADACLYSM_VIEW_OPEN 1

/**
 * `cadaclysm_view_pump`: the view's own window was closed (Escape or its close button).
 * Item and camera calls then fail with "the window is closed"; `cadaclysm_view_pick_result`
 * still answers the last pick that landed, but the camera the view ended on is only handed
 * back by `cadaclysm_view_run`. `cadaclysm_view_destroy` is still owed.
 */
#define CADACLYSM_VIEW_CLOSED 2

/**
 * `CadaclysmViewLod.motion`: every frame drawn whole, but for levels within half a pixel.
 */
#define CADACLYSM_VIEW_LOD_DETAILED 0

/**
 * `CadaclysmViewLod.motion`: the frame rate held while moving, refined at rest.
 */
#define CADACLYSM_VIEW_LOD_SMOOTH 1

/**
 * `CadaclysmViewProgram.tool_shape` (1.7): a flat end mill.
 */
#define CADACLYSM_VIEW_TOOL_FLAT 0

/**
 * `CadaclysmViewProgram.tool_shape` (1.7): a ball end mill.
 */
#define CADACLYSM_VIEW_TOOL_BALL 1

/**
 * `CadaclysmViewProgram.tool_shape` (1.7): a drill.
 */
#define CADACLYSM_VIEW_TOOL_DRILL 2

/**
 * `CadaclysmViewProgram.tool_shape` (1.7): a V-bit, its included angle in `tool_angle`.
 */
#define CADACLYSM_VIEW_TOOL_VBIT 3

/**
 * `CadaclysmViewProgram.tool_shape` (1.7): a bull-nose end mill, its corner radius in
 * `tool_corner_radius`.
 */
#define CADACLYSM_VIEW_TOOL_BULLNOSE 4

/**
 * `cadaclysm_view_machining_colour_by` (1.7): a ramp from the stock's bottom to its top, the
 * default.
 */
#define CADACLYSM_VIEW_COLOUR_BY_HEIGHT 0

/**
 * `cadaclysm_view_machining_colour_by` (1.7): by the tool whose cut is deepest in each cell.
 */
#define CADACLYSM_VIEW_COLOUR_BY_TOOL 1

/**
 * `cadaclysm_view_machining_colour_by` (1.7): by the stock's height less the part's in each
 * cell -- on target, material left, a gouge. Only for a machining shown with a part.
 */
#define CADACLYSM_VIEW_COLOUR_BY_DEVIATION 2

/**
 * `CadaclysmViewInputEvent.kind` (1.26): a button went down -- `x`, `y`, `button`,
 * `modifiers`, `pointer`, `pointer_id`.
 */
#define CADACLYSM_VIEW_INPUT_EVENT_POINTER_DOWN 1

/**
 * The pointer moved -- `x`, `y`, `modifiers`, `pointer`, `pointer_id`. Consecutive moves of
 * one pointer with the same modifiers are coalesced into the latest.
 */
#define CADACLYSM_VIEW_INPUT_EVENT_POINTER_MOVE 2

/**
 * A button went up -- as `POINTER_DOWN`.
 */
#define CADACLYSM_VIEW_INPUT_EVENT_POINTER_UP 3

/**
 * The wheel turned -- `wheel_y` (as `CadaclysmViewEvent.wheel_y`: a DOM `deltaY`, negative
 * forward), `x`, `y` (the pointer), `modifiers`.
 */
#define CADACLYSM_VIEW_INPUT_EVENT_WHEEL 4

/**
 * A key went down -- `key`, `modifiers`, `repeat` (1 for the system's auto-repeat).
 */
#define CADACLYSM_VIEW_INPUT_EVENT_KEY_DOWN 5

/**
 * A key went up -- `key`, `modifiers`.
 */
#define CADACLYSM_VIEW_INPUT_EVENT_KEY_UP 6

/**
 * The window's drawing area changed size -- `width`, `height`, physical pixels.
 */
#define CADACLYSM_VIEW_INPUT_EVENT_RESIZE 7

/**
 * A pick a click asked has landed -- `pick`, the answer `cadaclysm_view_pick_result` gives too.
 */
#define CADACLYSM_VIEW_INPUT_EVENT_PICK 8

/**
 * A snap the window's input asked (a hover, `clicks` 0, or a click) has landed -- `snap`, the
 * answer `cadaclysm_view_snap_result` gives too.
 */
#define CADACLYSM_VIEW_INPUT_EVENT_SNAP 9

/**
 * The window closed (Escape, its close button, `cadaclysm_view_close`) -- `camera`, the camera
 * it closed on: the last event.
 */
#define CADACLYSM_VIEW_INPUT_EVENT_CLOSE 10

/**
 * The view's timeline clock moved this frame (1.27): it played, or the host sought, played or
 * paused it since the last frame. At most one a drawn frame, with no fields beyond
 * `time_ms`; the host reads `cadaclysm_view_timeline_time`.
 */
#define CADACLYSM_VIEW_INPUT_EVENT_TIMELINE 11

/**
 * `CadaclysmViewInputEvent.modifiers` (1.26): Shift was held.
 */
#define CADACLYSM_VIEW_MOD_SHIFT 1

/**
 * Ctrl was held.
 */
#define CADACLYSM_VIEW_MOD_CTRL 2

/**
 * Alt (Option) was held.
 */
#define CADACLYSM_VIEW_MOD_ALT 4

/**
 * The Windows, Command or Super key was held.
 */
#define CADACLYSM_VIEW_MOD_META 8

/**
 * `CadaclysmViewAnimationBinding.node` (1.27): the binding is the item itself, not a node of it.
 */
#define CADACLYSM_VIEW_ALL_NODES UINT32_MAX

/**
 * How many user layers an item can be put on (1.16): 0 to 31.
 */
#define CADACLYSM_VIEW_USER_LAYERS 32

/**
 * `CadaclysmViewDevice.api`, `CadaclysmViewShared.api` (1.12): the host's graphics API.
 */
#define CADACLYSM_VIEW_API_D3D12 1

#define CADACLYSM_VIEW_API_VULKAN 2

#define CADACLYSM_VIEW_API_METAL 3

/**
 * Shared mode only: a D3D11 host imports the view's D3D12 textures.
 */
#define CADACLYSM_VIEW_API_D3D11 4

/**
 * `CadaclysmViewDevice.flags` (1.12): the device was created by wgpu, which enabled every core
 * feature its adapter supports and wgpu relies on; `enabled_features` may then be NULL. A wgpu
 * host (iced, egui, Slint, Bevy) sets it -- it cannot read its enabled features back anyway.
 */
#define CADACLYSM_VIEW_DEVICE_WGPU 1

/**
 * `CadaclysmViewShared.flags` (1.12): the host's Vulkan device enabled
 * `VK_KHR_external_semaphore_fd`/`_win32` and can import the fences as semaphores. Without it
 * Vulkan shared mode syncs on the CPU: no fences, `cadaclysm_view_draw` waits for its frame, the
 * host releases with `cadaclysm_view_release`. Ignored for D3D12, D3D11 and Metal.
 */
#define CADACLYSM_VIEW_SHARED_HOST_SEMAPHORES 1

/**
 * `CadaclysmViewTexture.kind` (1.12). Host device, Vulkan: `texture` is the `VkImage`.
 */
#define CADACLYSM_VIEW_TEXTURE_VULKAN_IMAGE 1

/**
 * Host device, Metal: `texture` is the `id<MTLTexture>`.
 */
#define CADACLYSM_VIEW_TEXTURE_METAL_TEXTURE 2

/**
 * Shared: `texture` is an NT handle (a D3D12 or D3D11 resource, or Vulkan memory exported
 * `OPAQUE_WIN32`).
 */
#define CADACLYSM_VIEW_TEXTURE_WIN32_HANDLE 3

/**
 * Shared: `fd` is Vulkan memory exported `OPAQUE_FD`.
 */
#define CADACLYSM_VIEW_TEXTURE_POSIX_FD 4

/**
 * Shared: an `IOSurfaceRef`. Reserved: no library produces it yet.
 */
#define CADACLYSM_VIEW_TEXTURE_IOSURFACE 5

/**
 * Shared, Metal: `texture` is an `MTLSharedTextureHandle` (`newSharedTextureWithHandle:`).
 */
#define CADACLYSM_VIEW_TEXTURE_METAL_SHARED 6

/**
 * Host device, D3D12 (libraries built with D3D12 host devices): `texture` is the
 * `ID3D12Resource*`, left in `PIXEL_SHADER_RESOURCE | NON_PIXEL_SHADER_RESOURCE`.
 */
#define CADACLYSM_VIEW_TEXTURE_D3D12_RESOURCE 7

/**
 * `CadaclysmViewNativeDevice::version` and `CadaclysmViewNativeTexture::version` (1.43): the
 * layout version of compushady's native structs these mirror.
 */
#define CADACLYSM_VIEW_NATIVE_VERSION 1

/**
 * `CadaclysmViewNativeDevice::backend` (1.43): a Vulkan device.
 */
#define CADACLYSM_VIEW_NATIVE_VULKAN 1

/**
 * A D3D12 device.
 */
#define CADACLYSM_VIEW_NATIVE_D3D12 2

/**
 * A Metal device.
 */
#define CADACLYSM_VIEW_NATIVE_METAL 3

/**
 * `CadaclysmViewNativeTexture::state` (1.43): at rest -- D3D12 COMMON, Vulkan GENERAL -- as a
 * texture another copy of compushady exports it; every draw leaves it there.
 */
#define CADACLYSM_VIEW_NATIVE_STATE_COMMON 0

/**
 * A colour render target -- D3D12 RENDER_TARGET, Vulkan COLOR_ATTACHMENT_OPTIMAL -- as an
 * OpenXR swapchain image is between acquire and release; every draw leaves it there.
 */
#define CADACLYSM_VIEW_NATIVE_STATE_RENDER_TARGET 1

/**
 * A depth target -- D3D12 DEPTH_WRITE, Vulkan DEPTH_STENCIL_ATTACHMENT_OPTIMAL.
 */
#define CADACLYSM_VIEW_NATIVE_STATE_DEPTH_WRITE 2

/**
 * `CadaclysmViewNativeTexture::format` (1.43), a `DXGI_FORMAT` number on every API: RGBA8.
 */
#define CADACLYSM_VIEW_FORMAT_RGBA8_UNORM 28

/**
 * RGBA8, sRGB-encoded.
 */
#define CADACLYSM_VIEW_FORMAT_RGBA8_SRGB 29

/**
 * BGRA8.
 */
#define CADACLYSM_VIEW_FORMAT_BGRA8_UNORM 87

/**
 * BGRA8, sRGB-encoded.
 */
#define CADACLYSM_VIEW_FORMAT_BGRA8_SRGB 91

/**
 * RGBA, a half float each.
 */
#define CADACLYSM_VIEW_FORMAT_RGBA16_FLOAT 10

/**
 * RGB 10 bits each, alpha 2.
 */
#define CADACLYSM_VIEW_FORMAT_RGB10A2_UNORM 24

/**
 * A depth texture's only format: a 32-bit float.
 */
#define CADACLYSM_VIEW_FORMAT_D32_FLOAT 40

/**
 * `CadaclysmViewParts::node_parents` (1.43): a node with no parent.
 */
#define CADACLYSM_VIEW_NO_PARENT UINT32_MAX

/**
 * A view cube face (1.45), as a pick over the cube answers it in `CadaclysmViewPick.face` and
 * `cadaclysm_view_aim_cube_face` takes it: the top (+Z).
 */
#define CADACLYSM_VIEW_CUBE_TOP 1

/**
 * The bottom (-Z).
 */
#define CADACLYSM_VIEW_CUBE_BOTTOM 2

/**
 * The front (-Y: a front view looks along +Y).
 */
#define CADACLYSM_VIEW_CUBE_FRONT 3

/**
 * The back (+Y).
 */
#define CADACLYSM_VIEW_CUBE_BACK 4

/**
 * The right (+X).
 */
#define CADACLYSM_VIEW_CUBE_RIGHT 5

/**
 * The left (-X).
 */
#define CADACLYSM_VIEW_CUBE_LEFT 6

/**
 * One view. Opaque to C. It must be used from one thread only, the one that drives its
 * window (on AppKit, the main thread).
 */
typedef struct CadaclysmView CadaclysmView;

/**
 * The host's native window. The window must outlive the view.
 */
typedef struct CadaclysmViewWindow {
  /**
   * `sizeof` the struct as the caller built it; fields past it take their defaults.
   */
  uint32_t size;
  /**
   * `CADACLYSM_VIEW_WINDOW_*`.
   */
  uint32_t kind;
  /**
   * HWND, `wl_surface*`, `NSView*`; unused for Xlib, XCB and KMS.
   */
  void *window;
  /**
   * Xlib `Window`, `xcb_window_t`; KMS: the connector's object id, 0 for the first
   * connected one; unused otherwise.
   */
  uint64_t window_id;
  /**
   * HINSTANCE, `Display*`, `xcb_connection_t*`, `wl_display*`; NULL on AppKit. KMS: an
   * `int*` naming an open DRM primary node (`/dev/dri/cardN`) the host keeps -- DRM master,
   * typically from its seat manager; the view duplicates it -- or NULL for the view to open
   * the first card with a connected display itself (master while nothing else is).
   */
  void *display;
  /**
   * The window's current client size in physical pixels (a Qt host multiplies its
   * logical size by `devicePixelRatio`). Pass the size the native window actually has
   * once it is mapped: on Qt, that is the first `paintEvent`, not `showEvent` -- at
   * `showEvent` the native window can still lag Qt's own layout, and a swapchain made
   * at a stale size is invalid on Vulkan. KMS: the display mode's size, 0 x 0 for the
   * connector's preferred mode; `cadaclysm_view_size` gives the size taken, and the view
   * keeps it (`cadaclysm_view_resize` to any other size is refused).
   */
  uint32_t width;
  uint32_t height;
} CadaclysmViewWindow;

/**
 * How the view draws, chosen at create. Zeroed fields are the defaults.
 */
typedef struct CadaclysmViewOptions {
  /**
   * `sizeof` the struct as the caller built it; fields past it take their defaults.
   */
  uint32_t size;
  /**
   * `CADACLYSM_VIEW_SURFACES_*`, default EXACT.
   */
  uint32_t surfaces;
  /**
   * `CADACLYSM_VIEW_BACKEND_*`, default ANY: ANY honours the `CADACLYSM_VIEW_BACKEND`
   * environment variable where it is set (`gl` or `vulkan`, any other value refused),
   * then `CADACLYSM_WGPU_BACKEND`, else picks the platform's best backend.
   */
  uint32_t backend;
  /**
   * 0: Z up (default), 1: Y up.
   */
  uint32_t y_up;
  /**
   * UTF-8; NULL: "Cadaclysm". The own window's title (1.2): read only when
   * `cadaclysm_view_create` is given no window.
   */
  const char *title;
  /**
   * The own window's client size in logical pixels (1.2); 0: 1280 x 800. Read only when
   * `cadaclysm_view_create` is given no window.
   */
  uint32_t width;
  uint32_t height;
  /**
   * 1.4: with `cadaclysm_view_create` given no window, 1 makes a view with no window at
   * all -- a headless renderer `width` x `height` (0: 1280 x 800), drawn and read back with
   * `cadaclysm_view_image`; no display is needed, a GPU adapter is. `run` and `pump` refuse
   * it. 0 (the default): a window of the view's own. The terminal library refuses 1.
   */
  uint32_t offscreen;
} CadaclysmViewOptions;

/**
 * The camera the view ended on when `cadaclysm_view_run` returned, 1.2.
 */
typedef struct CadaclysmViewCamera {
  /**
   * `sizeof` the struct as the caller built it; at least the 1.2 struct's.
   */
  uint32_t size;
  float eye[3];
  float target[3];
  float up[3];
  /**
   * 0 or 1.
   */
  uint32_t orthographic;
} CadaclysmViewCamera;

/**
 * A pick's answer (`cadaclysm_view_pick_result`).
 */
typedef struct CadaclysmViewPick {
  /**
   * `sizeof` the struct as the caller built it: the 1.0 struct's (16 bytes: `size` through
   * `face`) or the whole 1.8 struct. Fields past it are not written, so a size ending inside
   * `point` gets only part of the point. 1.24 grew it to 40 bytes and 1.28 to 44; a 40-byte
   * struct gets no `viewport_label`. 1.30 grew it to 52; a 44-byte struct gets no `segment`.
   * 1.36 grew it to 64; a 52-byte struct gets no `has_t` or `t`.
   */
  uint32_t size;
  /**
   * 0: nothing under the pixel.
   */
  uint32_t item;
  /**
   * What a click should select: `cadaclysm_placement_select` of the drawing hit.
   */
  uint32_t node;
  /**
   * The item's face under the pixel (its pick numbering); 0 where the item has none.
   */
  uint32_t face;
  /**
   * 1.8: 2 for a double click's pick, else 1 (a click, or a host's own
   * `cadaclysm_view_request_pick`).
   */
  uint32_t clicks;
  /**
   * 1.8: 1 where `point` is set -- a hit, on a library that reads depth; 0 for no hit, a
   * machining stock, and the terminal library.
   */
  uint32_t has_point;
  /**
   * 1.8: the point hit, in the coordinates the items were shown in (world).
   */
  float point[3];
  /**
   * 1.24: 1 where `item` is an overlay (`cadaclysm_view_show_overlay` and the rest): it was
   * over the pixel, so nothing of the scene beneath it was picked (`has_point` 0, `node` 0,
   * `face` a text overlay's line, else 0).
   */
  uint32_t overlay;
  /**
   * 1.28: the viewport whose label (`cadaclysm_view_set_viewport_label`) was over the pixel
   * -- `item` is 0 and nothing beneath it was picked -- else -1.
   */
  int32_t viewport_label;
  /**
   * 1.30: the wire hit's segment (a `show_lines` segment, a `show_curves` Bezier, a
   * solid's or scene's snap edge); `0xFFFFFFFF` for a face, a point, a glyph or none. A
   * kernel solid's edge (`cadaclysm_view_show_solid`, a read scene): its kernel edge index,
   * the place of its polyline in `cadaclysm_blacksmith_edge_polylines`, the same in either
   * surfaces mode; an edge of a mesh shown with edges but no edge order: the View's own edge
   * number.
   */
  uint32_t segment;
  /**
   * 1.30: from the cursor to the hit in device pixels; 0 for a face.
   */
  float distance_px;
  /**
   * 1.36: 1 where `t` is set -- a `show_nurbs` hit; 0 for everything else (a profile, a
   * face, none, and every pick of the render and terminal libraries, which pick faces only).
   */
  uint32_t has_t;
  /**
   * 1.36: the curve's parameter at the hit: the hit projected onto the hit Bezier piece,
   * mapped into that piece's knot span. 0 where `has_t` is 0.
   */
  double t;
} CadaclysmViewPick;

/**
 * How every surface is drawn for judging it (`cadaclysm_view_set_analysis`, 1.14). Curvature
 * is signed against the outward normal (a ball's outside is positive) and estimated from the
 * drawn normals for now.
 */
typedef struct CadaclysmViewAnalysis {
  /**
   * `sizeof` the struct as the caller built it; at least the 1.14 struct's.
   */
  uint32_t size;
  /**
   * `CADACLYSM_VIEW_ANALYSIS_*`.
   */
  uint32_t mode;
  /**
   * Zebra: black stripes round the turn (default 16); isophotes: lines over 90 degrees
   * (default 9, a line every 10). 0 the default; at most 256.
   */
  uint32_t count;
  /**
   * Zebra: the stripes' direction on screen, radians: 0 upright, π/2 lying.
   */
  float angle;
  /**
   * Zebra: the black share of a period, inside 0..1; 0 the default, 0.5.
   */
  float width;
  /**
   * Isophotes: towards the light in the camera's frame (x right, y up, z towards the
   * viewer); all zero the default, a headlight `(0, 0, 1)`.
   */
  float light[3];
  /**
   * Curvature: the value drawn full red (and, negative, full blue), in 1/length (1/length^2
   * for Gaussian); 0 automatic, `2 / radius` of the scene (squared for Gaussian).
   */
  double range;
} CadaclysmViewAnalysis;

/**
 * How every DASHED item's hidden lines and points look, view-wide
 * (`cadaclysm_view_set_occluded_style`, 1.20). Zeroes are the defaults.
 */
typedef struct CadaclysmViewOccludedStyle {
  /**
   * `sizeof` the struct as the caller built it; at least the 1.20 struct's.
   */
  uint32_t size;
  /**
   * A dash's length on screen, in points (times the view's point scale); 0: 6.
   */
  float dash;
  /**
   * The gap between dashes, in points; 0: 4.
   */
  float gap;
  /**
   * How much of an occluded dash's or ring's coverage is kept, (0, 1]; 0: 0.5.
   */
  float dim;
  /**
   * Nonzero: occluded dashes and rings take `colour` instead of their own.
   */
  uint32_t has_colour;
  /**
   * 0..1 RGB, as `cadaclysm_view_set_colour` takes it; read only where `has_colour`.
   */
  float colour[3];
} CadaclysmViewOccludedStyle;

/**
 * Levels of detail, as `cadaclysm_view_set_lod` takes them (1.4).
 */
typedef struct CadaclysmViewLod {
  /**
   * `sizeof` the struct as the caller built it; at least the 1.4 struct's.
   */
  uint32_t size;
  /**
   * Parts with fewer triangles get no levels; 0: 2048.
   */
  uint32_t min_triangles;
  /**
   * `CADACLYSM_VIEW_LOD_*`, default DETAILED.
   */
  uint32_t motion;
} CadaclysmViewLod;

/**
 * One rectangle of the window and the camera the caller computed for it
 * (`cadaclysm_view_set_viewports`).
 */
typedef struct CadaclysmViewViewport {
  /**
   * `sizeof` the struct as the caller built it; every element of the array must carry
   * the same `size`.
   */
  uint32_t size;
  /**
   * x, y, width, height in physical pixels from the top left.
   */
  uint32_t rect[4];
  /**
   * World to eye, column-major.
   */
  float view[16];
  /**
   * Eye to clip, column-major, depth 0 near 1 far.
   */
  float projection[16];
  float eye[3];
  /**
   * `CADACLYSM_VIEW_GRID_*`.
   */
  uint32_t grid;
  /**
   * Which user layers draw in this viewport (1.16): bit n shows layer n
   * (`cadaclysm_view_set_item_layer`). 0 shows every layer, as does a caller whose `size`
   * ends before it: a zero-filled struct draws as it did before 1.16. A mask therefore
   * cannot hide every user layer; `cadaclysm_view_set_user_layer` switches layers off.
   * Surfaces, edges, curves, lines, text and picking follow it; points and images follow
   * it only when this is the one viewport set, and otherwise draw in every viewport.
   * Machining stocks ignore user layers, and an image on a layer not drawn still counts
   * in bounds and framing.
   */
  uint32_t layer_mask;
} CadaclysmViewViewport;

/**
 * One raw input event (`cadaclysm_view_input`): the same gesture handler every surface
 * feeds -- the own window, the web, and a host through this ABI.
 */
typedef struct CadaclysmViewEvent {
  /**
   * `sizeof` the struct as the caller built it; fields past it take their defaults.
   */
  uint32_t size;
  /**
   * `CADACLYSM_VIEW_EVENT_*`.
   */
  uint32_t kind;
  uint32_t pointer_id;
  /**
   * `CADACLYSM_VIEW_POINTER_*`.
   */
  uint32_t pointer;
  /**
   * `CADACLYSM_VIEW_BUTTON_*`; a Down event's only.
   */
  uint32_t button;
  /**
   * A Down event's only: whether Shift was held.
   */
  uint32_t shift;
  /**
   * Physical pixels from the window's top left. A Wheel event's too: with viewports set,
   * the pane it zooms (and the point it zooms toward); a wheel at 0, 0 zooms the pane there.
   */
  float x;
  float y;
  /**
   * The wheel's deltaY: negative is forward.
   */
  float wheel_y;
  /**
   * A Key event's only: `KeyboardEvent.code`, e.g. "KeyT"; UTF-8, NUL-terminated.
   */
  const char *key;
  /**
   * A Key event's only: whether the key went down (true) or up (false).
   */
  uint32_t key_down;
  /**
   * Any monotonic clock, milliseconds: a Down or Up event's only.
   */
  double time_ms;
  /**
   * A Down event's only: whether Alt was held (1.10). Alt and the left button orbit the viewport's pivot.
   */
  uint32_t alt;
} CadaclysmViewEvent;

/**
 * A mesh of plain arrays, copied in when shown: positions, optional normals, triangles,
 * optional edge segments, an optional colour and (1.44) optional colours a vertex.
 */
typedef struct CadaclysmViewMesh {
  /**
   * `sizeof` the struct as the caller built it; fields past it take their defaults.
   */
  uint32_t size;
  /**
   * Three floats a vertex.
   */
  const float *positions;
  uint32_t vertex_count;
  /**
   * NULL, or three a vertex.
   */
  const float *normals;
  /**
   * Three a triangle.
   */
  const uint32_t *indices;
  uint32_t index_count;
  /**
   * Six floats a segment; NULL, 0 for none.
   */
  const float *edges;
  uint32_t edge_count;
  /**
   * NULL: the default colour.
   */
  const float *rgb;
  /**
   * 1.44: NULL, or three floats (RGB, each clamped into 0..1) a vertex, painted over `rgb`,
   * which stays the item's colour for a pick or a hover. A mesh without normals is drawn flat,
   * each triangle's corner in its vertex's colour. Kept by `cadaclysm_view_set_mesh_positions`;
   * `cadaclysm_view_set_colour` and the face and node colours draw over them. Refused where a
   * component is not finite. The terminal paints them through its palette; the render view
   * library refuses them.
   */
  const float *colours;
} CadaclysmViewMesh;

/**
 * A reference image on a quad, copied in when shown.
 */
typedef struct CadaclysmViewImage {
  /**
   * `sizeof` the struct as the caller built it; fields past it take their defaults.
   */
  uint32_t size;
  /**
   * bottom-left, bottom-right, top-right, top-left
   */
  float corners[12];
  /**
   * rows top first
   */
  const uint8_t *rgba;
  uint32_t width;
  uint32_t height;
  /**
   * 0..1; 0 in a zeroed struct means 1
   */
  float opacity;
  uint32_t flip_x;
  uint32_t flip_y;
} CadaclysmViewImage;

/**
 * One program of a CAM job and the tool it runs with (`CadaclysmViewMachining.programs`,
 * 1.7): an array whose stride is the first element's `size`.
 */
typedef struct CadaclysmViewProgram {
  /**
   * `sizeof` the struct as the caller built it; every element of the array must carry
   * the same `size`.
   */
  uint32_t size;
  /**
   * The tool's number: `T<number>` in the status line.
   */
  uint32_t tool_number;
  /**
   * `CADACLYSM_VIEW_TOOL_*`.
   */
  uint32_t tool_shape;
  /**
   * mm.
   */
  double tool_diameter;
  /**
   * mm; 0: not given.
   */
  double tool_flute_length;
  /**
   * A V-bit's included angle, radians, in (0, π); read only for `CADACLYSM_VIEW_TOOL_VBIT`.
   */
  double tool_angle;
  /**
   * A bull-nose's corner radius, mm; read only for `CADACLYSM_VIEW_TOOL_BULLNOSE`.
   */
  double tool_corner_radius;
  /**
   * The program's text: G-code, UTF-8, NUL-terminated.
   */
  const char *gcode;
} CadaclysmViewProgram;

/**
 * A CAM job (`cadaclysm_view_show_machining`, 1.7): its programs, the stock they cut and an
 * optional part. Zeroed fields are the defaults.
 */
typedef struct CadaclysmViewMachining {
  /**
   * `sizeof` the struct as the caller built it; fields past it take their defaults.
   */
  uint32_t size;
  /**
   * At least 1.
   */
  uint32_t program_count;
  /**
   * The programs, in the order they run.
   */
  const struct CadaclysmViewProgram *programs;
  /**
   * The blank's lowest corner, mm.
   */
  double stock_min[3];
  /**
   * The blank's highest corner, mm.
   */
  double stock_max[3];
  /**
   * The optional part, for colouring by deviation: three floats a vertex; NULL, 0 for none.
   */
  const float *part_positions;
  /**
   * Three a triangle.
   */
  const uint32_t *part_indices;
  uint32_t part_vertex_count;
  uint32_t part_index_count;
  /**
   * The stock's cell, mm; 0: the smallest tool diameter over 10, at most 0.1, raised to
   * fit the device.
   */
  double cell;
  /**
   * mm; 0: 0.05.
   */
  double tolerance;
  /**
   * mm; read only where `skin_set` is 1, else 0.3.
   */
  double skin;
  /**
   * mm/min; 0: 5000.
   */
  double rapid_rate;
  /**
   * 1: `skin` is given (0 is a valid skin).
   */
  uint32_t skin_set;
} CadaclysmViewMachining;

/**
 * A machining's facts (`cadaclysm_view_machining_info`, 1.7).
 */
typedef struct CadaclysmViewMachiningInfo {
  /**
   * `sizeof` the struct as the caller built it; at least the 1.7 struct's.
   */
  uint32_t size;
  /**
   * The reader's moves in the job.
   */
  uint32_t moves;
  /**
   * The moves done where the stock is now, as of the last draw or
   * `cadaclysm_view_machining_heights`.
   */
  uint32_t move;
  /**
   * The heights' grid, in cells.
   */
  uint32_t nx;
  uint32_t ny;
  /**
   * A cell's side, mm, after any raise to fit the device.
   */
  float cell;
  /**
   * Cell (0, 0)'s corner, mm.
   */
  float min[2];
  /**
   * The job's cycle time, seconds.
   */
  double cycle_time;
} CadaclysmViewMachiningInfo;

/**
 * One target of a kernel animation bound to a shown item, or to a node of it and the node's
 * whole subtree (`cadaclysm_view_play_animation`, 1.27). 16 bytes on a 64-bit target.
 */
typedef struct CadaclysmViewAnimationBinding {
  /**
   * The animation's target name, NUL-terminated UTF-8; read during the call only.
   */
  const char *target;
  /**
   * The item's id, as a `cadaclysm_view_show*` call returned it.
   */
  uint32_t item;
  /**
   * The node's index (the reader's node index, as `cadaclysm_view_set_node_visible`
   * takes it), or `CADACLYSM_VIEW_ALL_NODES` for the item itself.
   */
  uint32_t node;
} CadaclysmViewAnimationBinding;

/**
 * One text item (1.6): a label in screen pixels anchored to a point, or text lying in a
 * plane of the model. Fields past the caller's `size` take their defaults.
 */
typedef struct CadaclysmViewText {
  /**
   * `sizeof` the struct as the caller built it.
   */
  uint32_t size;
  /**
   * UTF-8; "\n" starts a line.
   */
  const char *text;
  /**
   * `CADACLYSM_VIEW_TEXT_LABEL`, `_WORLD` or (1.24) `_SCREEN`.
   */
  uint32_t mode;
  /**
   * Label: the point it names; world: the text's origin.
   */
  float at[3];
  /**
   * World only: the baseline's direction (all zero: +X).
   */
  float right[3];
  /**
   * World only: the glyphs' up (all zero: +Y), made perpendicular to `right`.
   */
  float up[3];
  /**
   * Label: pixels; world: model units -- one line's advance.
   */
  float height;
  /**
   * The glyphs' colour, 0..1.
   */
  float rgb[3];
  /**
   * `CADACLYSM_VIEW_ALIGN_*`.
   */
  uint32_t align;
  /**
   * Label only: pixels from the anchor, right and up.
   */
  float offset[2];
  /**
   * Label only: the background box; alpha 0 = no box.
   */
  float box_rgba[4];
  /**
   * Label only: pixels between the text and the box's edge.
   */
  float box_padding;
  /**
   * Label only: 1 always drawn; 0 hidden while its anchor is hidden.
   */
  uint32_t on_top;
  /**
   * 0: the bundled font; else from `cadaclysm_view_load_font`.
   */
  uint32_t font;
  /**
   * 1.24, screen only: its place among the overlays -- lower first, equal in show order.
   */
  int32_t order;
} CadaclysmViewText;

/**
 * One viewport's camera (1.10): `cadaclysm_view_viewport_camera` fills it,
 * `cadaclysm_view_set_viewport_camera` reads it. Read back, `rect`, `view`, `projection` and
 * `eye` are what the viewport draws with now; the rest is the kind's state. Set, `kind` and
 * its fields are read (a fixed camera reads `view`, `projection` and `eye`), `rect` never
 * (`cadaclysm_view_set_viewport_rects`). Every field 4-aligned: 240 bytes.
 */
typedef struct CadaclysmViewViewportCamera {
  /**
   * `sizeof` the struct as the caller built it.
   */
  uint32_t size;
  /**
   * `CADACLYSM_VIEW_CAMERA_*`.
   */
  uint32_t kind;
  /**
   * Read back only: x, y, width, height, physical pixels from the window's top left.
   */
  uint32_t rect[4];
  /**
   * Column-major world-to-eye matrix, as `CadaclysmViewViewport.view`; set: a fixed camera's.
   */
  float view[16];
  /**
   * Column-major eye-to-clip matrix (depth 0..1); set: a fixed camera's.
   */
  float projection[16];
  /**
   * The eye, world; set: a fixed or fly camera's.
   */
  float eye[3];
  /**
   * An orbit camera's target, a fly camera's framed point (what the wheel dollies
   * towards), an ortho camera's centre; world.
   */
  float target[3];
  /**
   * Orbit: the eye's distance from the target (set: not positive takes 1).
   */
  float distance;
  /**
   * Orbit and fly: the heading, radians.
   */
  float yaw;
  /**
   * Orbit and fly: the pitch, radians.
   */
  float pitch;
  /**
   * Orbit: 1 draws orthographic.
   */
  uint32_t orthographic;
  /**
   * Fly: the fly keys' speed, world units a second (set: not positive takes 1).
   */
  float speed;
  /**
   * Fly and ortho: the scene's radius at the last frame (near/far, the dolly's bounds; set:
   * not positive takes 1).
   */
  float radius;
  /**
   * Ortho: the visible height, world units (set: not positive takes 100).
   */
  float height;
  /**
   * Ortho: the direction looked along, unit, world.
   */
  float axis_view[3];
  /**
   * Ortho: the screen's right, unit, perpendicular to `axis_view`.
   */
  float axis_right[3];
  /**
   * Ortho: the screen's up, unit, perpendicular to both.
   */
  float axis_up[3];
} CadaclysmViewViewportCamera;

/**
 * Host-device mode (1.12): the view built on the host's own device and queue, drawing into a
 * texture on that device. The host keeps the device, queue and instance alive until the view is
 * destroyed.
 */
typedef struct CadaclysmViewDevice {
  /**
   * `sizeof` the struct as the caller built it.
   */
  uint32_t size;
  /**
   * `CADACLYSM_VIEW_API_*`: Vulkan or Metal (D3D12 where the library has D3D12 host devices).
   */
  uint32_t api;
  /**
   * `CADACLYSM_VIEW_DEVICE_*`.
   */
  uint32_t flags;
  /**
   * `VkDevice` | `id<MTLDevice>` | `ID3D12Device*`.
   */
  void *device;
  /**
   * The queue the view submits on: `VkQueue` | `id<MTLCommandQueue>` | a DIRECT
   * `ID3D12CommandQueue*`. The view submits from wherever the host calls
   * `cadaclysm_view_draw`: the host serialises that with its own submissions.
   */
  void *queue;
  /**
   * Vulkan: the `VkInstance`.
   */
  void *instance;
  /**
   * Vulkan: the `VkPhysicalDevice`.
   */
  void *physical_device;
  /**
   * Vulkan: the queue's family.
   */
  uint32_t queue_family;
  /**
   * Vulkan: the queue's index in its family.
   */
  uint32_t queue_index;
  /**
   * Vulkan: the instance's `VK_API_VERSION`.
   */
  uint32_t api_version;
  /**
   * Vulkan: the instance extensions the host enabled.
   */
  const char *const *instance_extensions;
  uint32_t instance_extension_count;
  /**
   * Vulkan: the device extensions the host enabled.
   */
  const char *const *extensions;
  uint32_t extension_count;
  /**
   * Vulkan: the `VkPhysicalDeviceFeatures2` chain the device was created with (a device
   * cannot be asked what it enabled). NULL is refused unless `flags` has
   * `CADACLYSM_VIEW_DEVICE_WGPU`. wgpu enables and relies on `robustBufferAccess`,
   * `independentBlend`, `sampleRateShading`, `imageCubeArray`, `samplerAnisotropy`,
   * `fragmentStoresAndAtomics` and `multiDrawIndirect` wherever the GPU has them, and on the
   * extension features `timelineSemaphore`, `robustImageAccess`, `robustBufferAccess2`,
   * `robustImageAccess2` and `shaderZeroInitializeWorkgroupMemory` (read from the chain's
   * Vulkan 1.2 / 1.3 structs or their extension structs): the view refuses a device lacking
   * any the GPU supports, naming it.
   */
  const void *enabled_features;
  /**
   * The first texture's size, physical pixels.
   */
  uint32_t width;
  uint32_t height;
} CadaclysmViewDevice;

/**
 * Shared mode (1.12): the view on its own queue -- and its own device, except where the OS
 * hands out one device per GPU per process (D3D12, Metal) -- on the host's GPU, exporting its
 * textures and two fences as native shared handles.
 */
typedef struct CadaclysmViewShared {
  /**
   * `sizeof` the struct as the caller built it.
   */
  uint32_t size;
  /**
   * How the host imports: `CADACLYSM_VIEW_API_D3D12`, `_D3D11`, `_VULKAN` or `_METAL`.
   */
  uint32_t api;
  /**
   * Windows: the host adapter's LUID.
   */
  uint8_t adapter_luid[8];
  /**
   * Vulkan: `VkPhysicalDeviceIDProperties.deviceUUID`.
   */
  uint8_t device_uuid[16];
  /**
   * Vulkan: `VkPhysicalDeviceIDProperties.driverUUID` -- opaque handles import only into the
   * same driver.
   */
  uint8_t driver_uuid[16];
  /**
   * Metal: `MTLDevice.registryID`.
   */
  uint64_t registry_id;
  /**
   * `CADACLYSM_VIEW_SHARED_*`.
   */
  uint32_t flags;
  /**
   * The first textures' size, physical pixels.
   */
  uint32_t width;
  uint32_t height;
} CadaclysmViewShared;

/**
 * What `cadaclysm_view_texture` hands back (1.12): the texture to sample and how to sync.
 */
typedef struct CadaclysmViewTexture {
  /**
   * The caller sets it; the library writes at most this many bytes.
   */
  uint32_t size;
  /**
   * `CADACLYSM_VIEW_TEXTURE_*`.
   */
  uint32_t kind;
  /**
   * `VkImage` | `id<MTLTexture>` | `ID3D12Resource*` | an NT handle | an
   * `MTLSharedTextureHandle`. Owned by the view, valid until the next generation or
   * `cadaclysm_view_destroy`.
   */
  void *texture;
  /**
   * `CADACLYSM_VIEW_TEXTURE_POSIX_FD`: owned by the view; the host imports a `dup()`. -1
   * otherwise.
   */
  int32_t fd;
  /**
   * The allocation size a Vulkan memory import needs; 0 otherwise.
   */
  uint64_t memory_size;
  /**
   * R8G8B8A8 holding sRGB-encoded, opaque colour; viewable as UNORM or sRGB.
   */
  uint32_t width;
  uint32_t height;
  /**
   * The state it is left in: a `VkImageLayout` (`SHADER_READ_ONLY_OPTIMAL`), or
   * `D3D12_RESOURCE_STATES`; 0 on Metal. A host that uses it other than by sampling returns
   * it to this state afterwards (the hand-back contract).
   */
  uint32_t state;
  /**
   * Which texture of the ring this is.
   */
  uint32_t slot;
  /**
   * The ring's length: 1 in host-device mode, 3 in shared mode. A host imports one texture
   * per slot per generation.
   */
  uint32_t slot_count;
  /**
   * 0: a new generation's texture not drawn yet. Adopt it now -- import it and make the
   * host's first use (to sampled) -- before the next `cadaclysm_view_draw`.
   */
  uint32_t drawn;
  /**
   * Bumps when the textures are re-created (a resize, a device loss). Host device: the view
   * keeps a past generation alive until a submission of its own made after the change has
   * completed; the host drops its wraps of it once its work using them is submitted.
   */
  uint64_t generation;
  /**
   * Shared mode: the view signals it. An NT handle (a D3D12 / D3D11 fence, a Vulkan timeline
   * semaphore exported `OPAQUE_WIN32`) or an `MTLSharedEventHandle`; NULL in host-device
   * mode and in Vulkan shared mode without `CADACLYSM_VIEW_SHARED_HOST_SEMAPHORES`.
   */
  void *ready_fence;
  /**
   * Shared mode: the host signals it. The same kinds as `ready_fence`.
   */
  void *release_fence;
  /**
   * POSIX: the ready timeline semaphore's `OPAQUE_FD` fd, owned by the view (import a
   * `dup()`); -1 otherwise.
   */
  int32_t ready_fence_fd;
  /**
   * POSIX: the release semaphore's fd, as `ready_fence_fd`.
   */
  int32_t release_fence_fd;
  /**
   * Wait until `ready_fence` reaches it before sampling.
   */
  uint64_t ready_value;
  /**
   * Signal `release_fence` to it (or pass it to `cadaclysm_view_release`) once the host's
   * sampling work is submitted.
   */
  uint64_t release_value;
} CadaclysmViewTexture;

/**
 * How a KMS view draws onto its display (`cadaclysm_view_kms_info`, `cadaclysm_view_kms_probe`,
 * 1.19). The text fields are UTF-8, NUL-terminated, cut short at a character to fit.
 */
typedef struct CadaclysmViewKmsInfo {
  /**
   * `sizeof` the struct as the caller built it; at least the 1.19 struct's.
   */
  uint32_t size;
  /**
   * `CADACLYSM_VIEW_KMS_GBM`, `_GPU` or `_COPY`.
   */
  uint32_t path;
  /**
   * The scanout buffers' DRM format modifier (`DRM_FORMAT_MOD_LINEAR`, 0, for the GPU's own
   * buffers and the copy mode's).
   */
  uint64_t modifier;
  /**
   * The connector's KMS object id.
   */
  uint32_t connector;
  /**
   * The mode, in pixels, and its refresh in Hz.
   */
  uint32_t width;
  uint32_t height;
  uint32_t refresh;
  /**
   * The scanout buffers' DRM fourcc (`XB24` or `XR24`), little-endian as `drm_fourcc.h` packs it.
   */
  uint32_t fourcc;
  /**
   * The connector's name: "HDMI-A-1", "Virtual-1".
   */
  char connector_name[32];
  /**
   * The display's device: "/dev/dri/card1", or "fd 5" for one the host passed.
   */
  char card[64];
  /**
   * The Vulkan device that draws, and its driver: "V3D 7.1.7.0 (V3DV Mesa 26.2.2)".
   */
  char adapter[128];
} CadaclysmViewKmsInfo;

/**
 * How the view snaps (`cadaclysm_view_set_snap`, 1.22). Snapping starts off.
 */
typedef struct CadaclysmViewSnapSettings {
  /**
   * `sizeof` the struct as the caller built it; at least the 1.22 struct's.
   */
  uint32_t size;
  /**
   * The `CADACLYSM_VIEW_SNAP_*` kinds a snap may land on; 0 switches snapping off.
   */
  uint32_t kinds;
  /**
   * How far from the cursor a snap reaches, in points: 0 for the default, 10; otherwise
   * clamped to 2-32. Multiplied by the screen density.
   */
  float aperture_px;
  /**
   * 1: the view draws a marker at the last snap, shaped by its kind; 0: it draws none.
   */
  uint32_t marker;
} CadaclysmViewSnapSettings;

/**
 * A snap's answer (`cadaclysm_view_snap_result`, 1.22).
 */
typedef struct CadaclysmViewSnap {
  /**
   * `sizeof` the struct as the caller built it; at least the 1.22 struct's. 1.30 grew it to
   * 232; an 88-byte struct gets no `label`, lock or guides.
   */
  uint32_t size;
  /**
   * The one `CADACLYSM_VIEW_SNAP_*` kind it landed on; 0 for none (nothing in the kinds
   * asked for within the aperture, or snapping off), the other fields then zero.
   */
  uint32_t kind;
  /**
   * The snapped point, in world coordinates, as `cadaclysm_view_project_in` takes them.
   */
  double point[3];
  /**
   * The item, as the pick names it; 0 for `GRID` and `PLANE`.
   */
  uint32_t item;
  /**
   * The assembly node, as the pick names it; 0 where there is none.
   */
  uint32_t node;
  /**
   * The face under the cursor (`FACE`), or the face the snapped edge was found beside; 0
   * where there is none (a curves item, `GRID`, `PLANE`).
   */
  uint32_t face;
  /**
   * The item's edge the snap landed on; `0xFFFFFFFF` for `FACE`, `GRID` and `PLANE`. 1.30:
   * the number the pick answers as `segment` for the same edge (P3 plan D8): a lines item's
   * segment, a curves item's Bezier, a solid's kernel edge.
   */
  uint32_t edge;
  /**
   * The edge's unit tangent at `point` (the edge kinds); zero otherwise.
   */
  float tangent[3];
  /**
   * `CENTRE` and `QUADRANT`: the arc's unit axis; zero otherwise.
   */
  float axis[3];
  /**
   * `CENTRE` and `QUADRANT`: the arc's radius; zero otherwise.
   */
  double radius;
  /**
   * From the cursor to `point`'s pixel, in physical pixels; 0 for `CENTRE` found by hovering
   * its arc, `FACE`, `GRID` and `PLANE`.
   */
  float distance_px;
  /**
   * 0 for the host's own request or a hover, 1 for a click's snap, 2 for a double click's.
   */
  uint32_t clicks;
  /**
   * 1.30: the `POINT` snap's label, else the kind's name; zero-terminated UTF-8.
   */
  char label[32];
  /**
   * 1.30: 1 where the angle lock (`cadaclysm_view_set_snap_base`) turned the point.
   */
  uint32_t locked;
  /**
   * 1.30: the lock's angle in radians, `0..2π`; 0 unlocked.
   */
  float locked_angle;
  /**
   * 1.30: how many of `guides` are set: 0, 1 (a guide or the lock's ray) or 2 (a crossing).
   */
  uint32_t guide_count;
  /**
   * Zero; keeps `guides` on its 8 bytes.
   */
  uint32_t pad0;
  /**
   * 1.30: each guide's start then end (`point`), world coordinates.
   */
  double guides[12];
} CadaclysmViewSnap;

/**
 * A 2D shape over the window (`cadaclysm_view_show_overlay`, 1.24): a blacksmith profile's
 * Beziers, in pixels, y up, its origin at the anchor plus the offset. Fields past the
 * caller's `size` take their defaults (zero).
 *
 * The curves are split into loops where one does not start where the one before it ended,
 * and a loop is closed where it ends where it started (both within a ten-thousandth of the
 * shape's extent): a profile's outline and each hole. Closed loops are filled together by
 * the even-odd rule -- a loop inside another is a hole; every loop is stroked, centred on the
 * curve, round at its joins and ends. An open loop is never filled.
 */
typedef struct CadaclysmViewOverlay {
  /**
   * `sizeof` the struct as the caller built it; at least the 1.24 struct's.
   */
  uint32_t size;
  /**
   * `CADACLYSM_VIEW_ALIGN_*`: the window's corner, edge middle or centre the shape hangs
   * from.
   */
  uint32_t anchor;
  /**
   * Rational cubic Beziers, sixteen floats each -- four control points as x, y, z, weight
   * (z is not read): a profile's `beziers`. One unit is one pixel (times the screen
   * density where the host set one).
   */
  const float *beziers;
  uint32_t curve_count;
  /**
   * Lower first; equal orders in show order. Text and images share the order.
   */
  int32_t order;
  /**
   * Pixels inward from the anchor: x away from the left edge for a left anchor and from
   * the right edge for a right one (rightward for the middle column); y down from the
   * top edge for a top anchor and up from the bottom for a bottom one (upward for the
   * middle row).
   */
  float offset[2];
  /**
   * 1: the closed loops filled in `fill_rgba`.
   */
  uint32_t has_fill;
  /**
   * Straight alpha, 0..1 (clamped).
   */
  float fill_rgba[4];
  /**
   * 1: every loop stroked in `stroke_rgba`, `stroke_width` pixels wide.
   */
  uint32_t has_stroke;
  float stroke_rgba[4];
  /**
   * Pixels; 0 or less is 1.
   */
  float stroke_width;
} CadaclysmViewOverlay;

/**
 * An image over the window (`cadaclysm_view_show_overlay_image`, 1.24), copied in when
 * shown. Its box hangs from the anchor as text's does: the anchor's own point of the box
 * (its top-right corner for a top-right anchor) sits at the anchor plus the offset.
 */
typedef struct CadaclysmViewOverlayImage {
  /**
   * `sizeof` the struct as the caller built it; at least the 1.24 struct's.
   */
  uint32_t size;
  /**
   * `CADACLYSM_VIEW_ALIGN_*`.
   */
  uint32_t anchor;
  /**
   * `width * height` pixels, four bytes each, rows top first, straight alpha.
   */
  const uint8_t *rgba;
  uint32_t width;
  uint32_t height;
  /**
   * Pixels inward from the anchor, as `CadaclysmViewOverlay::offset`.
   */
  float offset[2];
  /**
   * The pixels it is drawn across and down; 0 for its own `width` and `height`.
   */
  float extent[2];
  /**
   * 0..1 (clamped); 0 in a zeroed struct means 1, as `CadaclysmViewImage`'s.
   */
  float opacity;
  /**
   * As `CadaclysmViewOverlay::order`.
   */
  int32_t order;
} CadaclysmViewOverlayImage;

/**
 * What a view has drawn (`cadaclysm_view_stats`, 1.25). Laid out with no implicit padding:
 * 40 bytes, every field at its natural alignment.
 */
typedef struct CadaclysmViewStats {
  /**
   * `sizeof` the struct as the caller built it; at least the 1.25 struct's.
   */
  uint32_t size;
  /**
   * Zero; keeps `frames_drawn` on its 8 bytes.
   */
  uint32_t pad0;
  /**
   * The frames this view has drawn: each frame drawn to its window or texture (an own
   * window's pump, a host's draw), and each picture `cadaclysm_view_image` rendered -- an
   * offscreen view draws only there. A pump or draw that owes or draws nothing does not
   * count; nor does `cadaclysm_view_image` of a texture view, which only reads back.
   */
  uint64_t frames_drawn;
  /**
   * The CPU time of the last frame drawn, milliseconds; 0 before the first.
   */
  float last_frame_ms;
  /**
   * The GPU time of the latest frame the GPU's clock measured, milliseconds, read back
   * without waiting (a frame or two behind); -1 where it cannot be measured: a device
   * without timestamp queries, WebGL2, the terminal, a host's device, before the first.
   */
  float last_gpu_ms;
  /**
   * The triangles the last frame drew.
   */
  uint64_t triangles;
  /**
   * The draw calls the last frame recorded; 0 on the terminal, which issues none.
   */
  uint32_t draw_calls;
  /**
   * Zero; rounds the struct to its 8-byte alignment.
   */
  uint32_t pad1;
} CadaclysmViewStats;

/**
 * The pick inside a [`CadaclysmViewInputEvent`]: `CadaclysmViewPick` as it was when 1.26 laid
 * the event out (40 bytes), so the event's later fields stay where 1.26 put them. The 1.28
 * label hit is the event's own `pick_viewport_label`.
 */
typedef struct CadaclysmViewEventPick {
  uint32_t size;
  uint32_t item;
  uint32_t node;
  uint32_t face;
  uint32_t clicks;
  uint32_t has_point;
  float point[3];
  uint32_t overlay;
} CadaclysmViewEventPick;

/**
 * The snap inside a [`CadaclysmViewInputEvent`], frozen at 1.22: the snap grew in 1.30, the event's copy did not (its tail carries
 * the rest). 88 bytes, so the event's `camera` stays where 1.26 put it.
 */
typedef struct CadaclysmViewEventSnap {
  uint32_t size;
  uint32_t kind;
  double point[3];
  uint32_t item;
  uint32_t node;
  uint32_t face;
  uint32_t edge;
  float tangent[3];
  float axis[3];
  double radius;
  float distance_px;
  uint32_t clicks;
} CadaclysmViewEventSnap;

/**
 * One input event a view's own window handled (`cadaclysm_view_next_event`, 1.26). Laid out
 * with no implicit padding: 272 bytes, every field at its natural alignment. The fields a
 * kind does not use are zero. 1.30 grew it to 424 bytes at its tail: check
 * that `cadaclysm_view_abi_version()`'s minor is at least 30 before reading `pick_segment` and the `snap_*` fields; a
 * 1.29 library leaves them as the caller filled them. 1.36 grew it to 440 bytes
 * (`pick_has_t`, `pad2`, `pick_t`); a 1.35 library leaves them as the caller filled them.
 */
typedef struct CadaclysmViewInputEvent {
  /**
   * `sizeof` the struct as the caller built it; at least the 1.26 struct's.
   */
  uint32_t size;
  /**
   * `CADACLYSM_VIEW_INPUT_EVENT_*`.
   */
  uint32_t kind;
  /**
   * When the library handled it: milliseconds on its own monotonic clock (the one its
   * clicks are timed by); only differences mean anything.
   */
  double time_ms;
  /**
   * The pointer and wheel events': physical pixels from the window's top left, as
   * `cadaclysm_view_input` takes them.
   */
  float x;
  float y;
  /**
   * A wheel event's: as `CadaclysmViewEvent.wheel_y`, a DOM `deltaY` -- negative forward,
   * about 100 a notch.
   */
  float wheel_y;
  /**
   * A pointer event's: `CADACLYSM_VIEW_BUTTON_*` (a touch is `LEFT`); 0 for a move.
   */
  uint32_t button;
  /**
   * The pointer, wheel and key events': the `CADACLYSM_VIEW_MOD_*` bits held.
   */
  uint32_t modifiers;
  /**
   * A pointer event's: `CADACLYSM_VIEW_POINTER_*`.
   */
  uint32_t pointer;
  /**
   * A pointer event's: 0 for the mouse, the touch's id for a touch.
   */
  uint32_t pointer_id;
  /**
   * A resize's: the drawing area's new size, physical pixels.
   */
  uint32_t width;
  uint32_t height;
  /**
   * A key down's: 1 for the system's auto-repeat of a held key.
   */
  uint32_t repeat;
  /**
   * How many events the full queue dropped just before this one (oldest moves first).
   */
  uint32_t dropped;
  /**
   * Zero; keeps `key` on its 8 bytes.
   */
  uint32_t pad0;
  /**
   * A key event's: the key's `KeyboardEvent.code` name -- "KeyR", "Digit1", "Space",
   * "Escape", "ArrowUp", "ShiftLeft", "F5" -- UTF-8, NUL-terminated.
   */
  char key[32];
  /**
   * A pick event's answer, the 1.26 layout (its `size` 40); the 1.28 label hit is
   * `pick_viewport_label`.
   */
  struct CadaclysmViewEventPick pick;
  /**
   * A snap event's answer, the 1.22 layout (its `size` 88); the 1.30 fields are the event's
   * own `snap_*`.
   */
  struct CadaclysmViewEventSnap snap;
  /**
   * A close event's: the camera the window closed on, as `cadaclysm_view_run` fills its
   * `camera_out` (its `size` the struct's).
   */
  struct CadaclysmViewCamera camera;
  /**
   * 1.28: a pick event's `CadaclysmViewPick.viewport_label` -- the viewport whose label was
   * hit, else -1 (always -1 on events that are not picks). Was `pad1`, zero, before 1.28.
   * A host built against 1.28 that loads an older library reads 0 here -- viewport 0, not
   * "none" -- because the older library writes zero padding: check that
   * `cadaclysm_view_abi_version()`'s minor is at least 28 before reading it.
   */
  int32_t pick_viewport_label;
  /**
   * 1.30, as `CadaclysmViewPick.segment`: a pick event's wire segment; `0xFFFFFFFF` on every
   * other event.
   */
  uint32_t pick_segment;
  /**
   * 1.30, as `CadaclysmViewPick.distance_px`.
   */
  float pick_distance_px;
  /**
   * 1.30, as `CadaclysmViewSnap.label`.
   */
  char snap_label[32];
  /**
   * 1.30, as `CadaclysmViewSnap.locked`.
   */
  uint32_t snap_locked;
  /**
   * 1.30, as `CadaclysmViewSnap.locked_angle`.
   */
  float snap_locked_angle;
  /**
   * 1.30, as `CadaclysmViewSnap.guide_count`.
   */
  uint32_t snap_guide_count;
  /**
   * Zero; keeps `snap_guides` on its 8 bytes.
   */
  uint32_t pad1;
  /**
   * 1.30, as `CadaclysmViewSnap.guides`.
   */
  double snap_guides[12];
  /**
   * 1.36, as `CadaclysmViewPick.has_t`: 0 on every event that is not a pick.
   */
  uint32_t pick_has_t;
  /**
   * Zero; keeps `pick_t` on its 8 bytes.
   */
  uint32_t pad2;
  /**
   * 1.36, as `CadaclysmViewPick.t`.
   */
  double pick_t;
} CadaclysmViewInputEvent;

/**
 * One thing in a rectangle (`cadaclysm_view_pick_rect`, 1.30): its item, what it is
 * (`CADACLYSM_VIEW_HIT_*`) and its index. 12 bytes, fixed: an array element, with no `size`.
 */
typedef struct CadaclysmViewRectHit {
  uint32_t item;
  uint32_t kind;
  uint32_t index;
} CadaclysmViewRectHit;

/**
 * A clip plane, its cap and the cap's hatch (`cadaclysm_view_set_clip_plane`, 1.31).
 * 96 bytes, no padding.
 */
typedef struct CadaclysmViewClipPlane {
  /**
   * `sizeof` the struct as the caller built it; at least the 1.31 struct's.
   */
  uint32_t size;
  /**
   * Nonzero: fill the cut with `cap_colour`.
   */
  uint32_t cap;
  /**
   * A point on the plane, in the scene's units.
   */
  double point[3];
  /**
   * The plane's normal, any nonzero length: the side it points to is hidden.
   */
  double normal[3];
  /**
   * 0..1 RGB; read only where `cap`.
   */
  float cap_colour[3];
  /**
   * Nonzero: hatch the cap (needs `cap`).
   */
  uint32_t hatch;
  /**
   * 0..1 RGB; read only where `hatch`.
   */
  float hatch_colour[3];
  /**
   * The lines' angle in radians, from the plane's first axis: `normalize(cross(Z, n))`, or X
   * where `|n.z| > 0.9999` (a level plane).
   */
  float hatch_angle;
  /**
   * The distance between lines, in the scene's units; 0: a fiftieth of the scene's size.
   */
  float hatch_spacing;
  /**
   * The lines' width in points (times the view's point scale); 0: 1.
   */
  float hatch_width;
  /**
   * 1.32: nonzero: draw the cut's outline. A 96-byte (1.31) struct: none.
   */
  uint32_t outline;
  /**
   * 1.32: 0..1 RGB; read only where `outline`.
   */
  float outline_colour[3];
  /**
   * 1.32: the outline's width in points (times the view's point scale); 0: 1; at most 100.
   */
  float outline_width;
  /**
   * 1.32: ignored; write 0 (the getter does).
   */
  uint32_t reserved;
  /**
   * 1.40: the cap's opacity, in 0..1: below 1 the cap is screen-door translucent, the cut
   * body's inside showing through it. 0 -- what a zeroed struct holds -- is 1 (opaque), as
   * is a 120-byte (1.32) struct; the getter writes the opacity, 1 for an opaque cap or none.
   */
  float cap_alpha;
  /**
   * 1.40: ignored; write 0 (the getter does).
   */
  uint32_t reserved_1_40;
} CadaclysmViewClipPlane;

/**
 * A decal (1.40, `cadaclysm_view_show_decal`): an encoded image (PNG, JPEG, WebP or KTX2)
 * laid on an item's faces, in the item's own coordinates (before its placement).
 */
typedef struct CadaclysmViewDecal {
  /**
   * `sizeof` the struct as the caller built it.
   */
  uint32_t size;
  /**
   * The image's bytes, `image_len` of them.
   */
  const uint8_t *image;
  uint32_t image_len;
  /**
   * `CADACLYSM_VIEW_DECAL_PLANAR` or `_CYLINDRICAL`.
   */
  uint32_t projection;
  /**
   * The image's centre (planar), or a point on the axis level with it (cylindrical).
   */
  double centre[3];
  /**
   * Planar: the image's x. Cylindrical: the axis, the image's y along it.
   */
  double right[3];
  /**
   * Planar: the image's y (made square to `right`). Cylindrical: from the axis towards the
   * image's centre.
   */
  double up[3];
  /**
   * The image's size in model units: across (cylindrical: the arc length at the surface)
   * and up.
   */
  double width;
  double height;
  /**
   * Planar: only surface within `depth / 2` of the image's plane takes it; 0 or less, any.
   */
  double depth;
  /**
   * `CADACLYSM_VIEW_DECAL_OVERLAY` or `_REPLACE`.
   */
  uint32_t mode;
  /**
   * How often the image repeats across and up its rectangle; 0 is read as 1.
   */
  float repeat[2];
  /**
   * NULL: every face takes it; else the `face_count` face numbers (as a pick answers) that do.
   */
  const uint32_t *faces;
  uint32_t face_count;
} CadaclysmViewDecal;

/**
 * The queue lock of a native device (1.43, `CadaclysmViewNativeDevice::queue_lock`): whoever
 * calls the device's queues holds it for the call -- the host around its own submissions,
 * the view around its own. compushady's `NativeLock`, field for field.
 */
typedef struct CadaclysmViewNativeLock {
  const void *ctx;
  void (*lock)(const void*);
  void (*unlock)(const void*);
} CadaclysmViewNativeLock;

/**
 * A host's GPU device and queues as the view adopts them (1.43,
 * `cadaclysm_view_create_on_native`): compushady's `NativeDevice`, field for field, so a
 * compushady host passes what `Device::export_native` gives. `handles` per backend:
 * - D3D12: the `ID3D12Device*`, then the DIRECT, COMPUTE and COPY `ID3D12CommandQueue*`;
 * - Vulkan: `VkInstance`, `VkPhysicalDevice`, `VkDevice`, `vkGetInstanceProcAddr`, then the
 *   main, compute, copy and video queue as `family | index << 32` (`UINT64_MAX`: none);
 * - Metal: the `MTLDevice`, then the main, compute and copy `MTLCommandQueue`.
 *
 * `features`: Vulkan's, as compushady exports them (0 elsewhere). The device's owner keeps
 * it alive until `cadaclysm_view_destroy`.
 */
typedef struct CadaclysmViewNativeDevice {
  /**
   * `CADACLYSM_VIEW_NATIVE_VERSION`.
   */
  uint32_t version;
  /**
   * `CADACLYSM_VIEW_NATIVE_*`.
   */
  uint32_t backend;
  uint64_t handles[8];
  uint64_t features;
  struct CadaclysmViewNativeLock queue_lock;
} CadaclysmViewNativeDevice;

/**
 * A host's texture on the native device (1.43): compushady's `NativeResource` -- `handles`,
 * `offset` and `state` -- and what the texture is. `handles[0]`: the `ID3D12Resource*`, the
 * `VkImage` or the `MTLTexture`; `handles[1]`: Vulkan's `VkDeviceMemory` (0 allowed in a
 * render or depth target state), 0 elsewhere. A zeroed struct is no texture.
 */
typedef struct CadaclysmViewNativeTexture {
  /**
   * `CADACLYSM_VIEW_NATIVE_VERSION`.
   */
  uint32_t version;
  /**
   * `CADACLYSM_VIEW_NATIVE_STATE_*`: where it is, and where every draw leaves it.
   */
  uint32_t state;
  uint64_t handles[2];
  /**
   * Vulkan: where the image is bound in its memory; 0 elsewhere.
   */
  uint64_t offset;
  uint32_t width;
  uint32_t height;
  /**
   * Its array layers (slices): 2 for a headset's two eyes in one texture.
   */
  uint32_t layers;
  /**
   * `CADACLYSM_VIEW_FORMAT_*`.
   */
  uint32_t format;
} CadaclysmViewNativeTexture;

/**
 * One eye of a host's frame (1.43, `cadaclysm_view_draw_into_native`): drawn into `rect` of
 * array layer `layer` of `colour`, and its depth into the same layer of `depth`, by the
 * fixed camera `view`, `projection`, `eye`.
 */
typedef struct CadaclysmViewTargetShot {
  /**
   * `sizeof` the struct as the caller built it; every element of the array the same.
   */
  uint32_t size;
  /**
   * The array layer of `colour` (and `depth`) drawn into.
   */
  uint32_t layer;
  /**
   * A 2D colour texture of one sample, RGBA8 or BGRA8 (plain or sRGB), RGBA16F or RGB10A2.
   */
  struct CadaclysmViewNativeTexture colour;
  /**
   * Zeroed: none. Else a `D32_FLOAT` texture of `colour`'s size given the picture's depth,
   * reversed -- 1 at the near plane, 0 where nothing is drawn -- for the host to draw its own
   * things over the picture against the model. The shots on one layer share one.
   */
  struct CadaclysmViewNativeTexture depth;
  /**
   * x, y, width, height, pixels from the texture's top left.
   */
  uint32_t rect[4];
  /**
   * World to eye, column-major.
   */
  float view[16];
  /**
   * Eye to clip, column-major, depth 0 near 1 far (as `CadaclysmViewViewport.projection`;
   * the view reverses it itself). Asymmetric and infinite are fine: an XR runtime's field
   * of view.
   */
  float projection[16];
  /**
   * The eye, world.
   */
  float eye[3];
  /**
   * The user layers drawn, bit n for layer n; 0 is every layer.
   */
  uint32_t layer_mask;
  /**
   * Nonzero: cleared to `background` (0..1 RGB); 0: to the view's background. The shots on
   * one layer share it.
   */
  uint32_t has_background;
  float background[3];
} CadaclysmViewTargetShot;

/**
 * A model the host built (1.43, `cadaclysm_view_show_parts`): one node a part, its
 * triangles face by face, its edges as polylines, in world coordinates.
 */
typedef struct CadaclysmViewParts {
  /**
   * `sizeof` the struct as the caller built it.
   */
  uint32_t size;
  uint32_t vertex_count;
  /**
   * Three floats a vertex.
   */
  const float *positions;
  /**
   * NULL, or three floats a vertex (NULL: smooth normals from the triangles).
   */
  const float *normals;
  /**
   * NULL, or three floats 0..1 a vertex (NULL: each vertex its node's colour).
   */
  const float *colours;
  /**
   * Three a triangle.
   */
  const uint32_t *indices;
  uint32_t index_count;
  /**
   * The parts: at least 1.
   */
  uint32_t node_count;
  /**
   * NULL (every triangle node 0), or one node a triangle.
   */
  const uint32_t *triangle_nodes;
  /**
   * NULL (no faces), or each face's triangle count in turn, as `face_count` faces cover the
   * triangles in order: face `f` is what a pick names and `cadaclysm_view_set_face_colours`
   * and `_set_hidden_faces` take. A face of no triangles keeps its number.
   */
  const uint32_t *face_triangles;
  uint32_t face_count;
  /**
   * The points of every edge polyline, one after the other.
   */
  uint32_t edge_point_count;
  /**
   * Three floats a point.
   */
  const float *edge_points;
  /**
   * Each polyline's point count (at least 2), in turn.
   */
  const uint32_t *edge_polylines;
  /**
   * NULL (every polyline node 0), or one node a polyline.
   */
  const uint32_t *edge_nodes;
  uint32_t edge_polyline_count;
  uint32_t reserved;
  /**
   * NULL (a light grey each), or three floats 0..1 a node: a node's colour, and its edges'
   * where they take the part's (`cadaclysm_view_set_line_colour`'s `from_part`).
   */
  const float *node_colours;
  /**
   * NULL (every node a root), or one a node: its parent, or `CADACLYSM_VIEW_NO_PARENT`.
   * The node calls that take a subtree follow it.
   */
  const uint32_t *node_parents;
  /**
   * NULL (the identity each), or sixteen doubles a node, column-major: its rest transform,
   * the pose `cadaclysm_view_set_node_transforms` replaces. The positions are where the node
   * draws at rest.
   */
  const double *node_transforms;
} CadaclysmViewParts;

/**
 * The levels of detail's progress (1.43, `cadaclysm_view_lod_status`).
 */
typedef struct CadaclysmViewLodStatus {
  /**
   * `sizeof` the struct as the caller built it; the library writes at most this many bytes.
   */
  uint32_t size;
  /**
   * Nonzero: the last upload owes a build the next frame starts.
   */
  uint32_t owed;
  /**
   * Uploads since the view was made: the build in flight belongs to the last.
   */
  uint64_t generation;
  /**
   * Nonzero: a build is running.
   */
  uint32_t building;
  /**
   * Nonzero: the last upload's levels are in use.
   */
  uint32_t adopted;
  /**
   * How many parts the levels in use cover.
   */
  uint64_t levelled_parts;
} CadaclysmViewLodStatus;

/**
 * A finite-element mesh (1.45, `cadaclysm_view_show_fe_mesh`): nodes, elements of the
 * `CADACLYSM_VIEW_FE_*` kinds, and optionally a value a node or a value an element coloured
 * through a ramp. Zero it and set `size`; fields past the caller's `size` take their defaults.
 */
typedef struct CadaclysmViewFeMesh {
  /**
   * `sizeof` the struct as the caller built it.
   */
  uint32_t size;
  uint32_t node_count;
  /**
   * Three floats a node.
   */
  const float *nodes;
  /**
   * The elements' node numbers, element after element, as many as each one's kind has.
   */
  const uint32_t *elements;
  uint32_t element_count;
  /**
   * The kind of every element where `element_kinds` is NULL.
   */
  uint32_t element_kind;
  /**
   * NULL, or one `CADACLYSM_VIEW_FE_*` an element: a mesh of mixed kinds.
   */
  const uint32_t *element_kinds;
  /**
   * NULL, or a value a node: the colour runs smoothly between nodes. NaN draws grey.
   */
  const float *values;
  /**
   * NULL, or a value an element: each element's faces in one colour. Refused with `values`.
   */
  const float *element_values;
  /**
   * `CADACLYSM_VIEW_RAMP_*`.
   */
  uint32_t ramp;
  /**
   * Nonzero: each outer face's own edges drawn as the item's edges.
   */
  uint32_t edges;
  /**
   * The values at the ramp's start and end, the smaller first; equal (a zeroed struct): the
   * finite values' own range.
   */
  float range[2];
  /**
   * NULL, or three floats a node: the mesh drawn deformed (OCCT's
   * `MeshVS_DeformedDataSource`), each node moved by its displacement times `deform_scale`.
   */
  const float *displacements;
  /**
   * Model units a unit of displacement; 0: the largest displacement drawn a tenth of the
   * nodes' bounding box diagonal.
   */
  float deform_scale;
  /**
   * Banded contours: the range cut into this many even bands, each drawn flat in the ramp's
   * colour at its middle, the faces split where a band ends; 0: the colour smooth. At most
   * 256.
   */
  uint32_t bands;
} CadaclysmViewFeMesh;

/**
 * Where a point falls on a finite-element mesh (1.45, `cadaclysm_view_fe_pick`; OCCT's
 * `MeshVS` node and element selection): written by the library, `size` set by the caller.
 */
typedef struct CadaclysmViewFePick {
  /**
   * `sizeof` the struct as the caller built it; never written.
   */
  uint32_t size;
  /**
   * The element whose drawn faces lie nearest the point, numbered as given (0 first).
   */
  uint32_t element;
  /**
   * That element's node nearest the point, numbered as given.
   */
  uint32_t node;
  /**
   * The node where it is drawn: moved where the mesh is deformed, and by the item's
   * placement.
   */
  float node_point[3];
  /**
   * From the point to the nearest drawn face, in the mesh's own units.
   */
  float distance;
} CadaclysmViewFePick;

/**
 * A vector a point (1.45, `cadaclysm_view_show_fe_vectors`; OCCT's `MeshVS_VectorPrsBuilder`):
 * an arrow from each point along its vector, coloured by its magnitude through a ramp or in one
 * colour. Zero it and set `size`; fields past the caller's `size` take their defaults.
 */
typedef struct CadaclysmViewFeVectors {
  /**
   * `sizeof` the struct as the caller built it.
   */
  uint32_t size;
  uint32_t point_count;
  /**
   * Three floats a point: where each arrow starts (a node, an element's centre).
   */
  const float *points;
  /**
   * Three floats a point: each arrow's direction and magnitude. A zero or NaN vector draws
   * nothing.
   */
  const float *vectors;
  /**
   * `CADACLYSM_VIEW_RAMP_*`, where `has_rgb` is 0.
   */
  uint32_t ramp;
  /**
   * Nonzero: every arrow in `rgb` instead of its magnitude's colour.
   */
  uint32_t has_rgb;
  float rgb[3];
  /**
   * Model units an arrow is long a unit of magnitude; 0: the longest arrow a tenth of the
   * points' bounding box diagonal.
   */
  float scale;
  /**
   * The magnitudes at the ramp's start and end, the smaller first; equal (a zeroed struct):
   * the magnitudes' own range.
   */
  float range[2];
} CadaclysmViewFeVectors;

/**
 * A colour scale over the window (1.45, `cadaclysm_view_show_colour_scale`): a ramp's bar from
 * `range[0]` at its bottom to `range[1]` at its top, values beside it and a title over it, on
 * a dark translucent box hung from an anchor. Zero it and set `size`; a zero size, label
 * count or text height takes its default.
 */
typedef struct CadaclysmViewColourScale {
  /**
   * `sizeof` the struct as the caller built it.
   */
  uint32_t size;
  /**
   * `CADACLYSM_VIEW_RAMP_*`.
   */
  uint32_t ramp;
  /**
   * The values at the bar's bottom and top, the smaller first.
   */
  float range[2];
  /**
   * `CADACLYSM_VIEW_ALIGN_*`: the window's point the box hangs from.
   */
  uint32_t anchor;
  /**
   * Values written beside the bar, evenly from top to bottom, 2 to 64; 0: 5.
   */
  uint32_t labels;
  /**
   * Pixels inward from the anchor, as `CadaclysmViewOverlay::offset`.
   */
  float offset[2];
  /**
   * The bar's width and height in pixels; 0: 18 by 200.
   */
  float bar[2];
  /**
   * The text's height in pixels; 0: 12.
   */
  float text_height;
  /**
   * As `CadaclysmViewOverlay::order`.
   */
  int32_t order;
  /**
   * NULL, or UTF-8 written over the bar: the quantity and its unit.
   */
  const char *title;
  /**
   * The bar drawn in this many even steps, as a banded `CadaclysmViewFeMesh`'s, at most
   * 256; 0: smooth. With `labels` 0, a value is written at each step's end.
   */
  uint32_t bands;
} CadaclysmViewColourScale;

/**
 * An orientation overlay over the window (1.45, `cadaclysm_view_show_view_cube` and
 * `cadaclysm_view_show_trihedron`; OCCT's `AIS_ViewCube` and `AIS_Trihedron`): where it hangs
 * and how big it is. Zero it and set `size`.
 */
typedef struct CadaclysmViewOrientation {
  /**
   * `sizeof` the struct as the caller built it.
   */
  uint32_t size;
  /**
   * `CADACLYSM_VIEW_ALIGN_*`: the window's point it hangs from (as an overlay image's box).
   */
  uint32_t anchor;
  /**
   * Pixels inward from the anchor, as `CadaclysmViewOverlay::offset`.
   */
  float offset[2];
  /**
   * Its square's side in pixels, at most 1024; 0: 96 for the cube, 80 for the axes.
   */
  float side;
  /**
   * As `CadaclysmViewOverlay::order`.
   */
  int32_t order;
} CadaclysmViewOrientation;

#ifdef __cplusplus
extern "C" {
#endif // __cplusplus

/**
 * `(CADACLYSM_VIEW_ABI_MAJOR << 16) | CADACLYSM_VIEW_ABI_MINOR` of this library.
 */
uint32_t cadaclysm_view_abi_version(void);

/**
 * Why this thread's last call failed; "" after one that did not. Valid until this thread's
 * next call.
 */
const char *cadaclysm_view_last_error(void);

/**
 * Which library this is, and its version: "cadaclysm-view <version>" (this library, wgpu) or
 * "cadaclysm-terminal <version>" (the terminal's), so a wrapper knows what it loaded (1.3).
 * Static; never NULL.
 */
const char *cadaclysm_view_name(void);

/**
 * A colour's text as r, g, b in 0..1, into `out[0..3]` (1.5): `"#rgb"`, `"#rrggbb"` (the
 * `#` optional) or one of the 148 CSS Color Module Level 4 names, matched case-insensitively
 * -- the same forms as the reader's `cadaclysm_parse_colour`, but as floats, the type every
 * colour of this header takes, and without the reader loaded. Text carries no alpha: a
 * wrapper filling a four-float `rgba` from text sets the alpha to 1. False, with
 * `cadaclysm_view_last_error` naming the text, for anything else (`transparent`,
 * `currentcolor`, `rgb(..)`, `#rgba`, ...), and for a NULL `text` or `out`; `out` is then
 * untouched. Needs no view.
 *
 * `text` must be NULL or a NUL-terminated string; `out` NULL or room for three floats.
 */
bool cadaclysm_view_parse_colour(const char *text, float *out);

/**
 * A view drawing into `window`. A view needs no reader: a scene needs `cadaclysm_capi`
 * loaded when it is shown. NULL on failure, with the reason: no adapter of the asked backend
 * for the window, a bad struct.
 * `options` NULL: every default. On AppKit, create the view and draw it on the main thread.
 * Create it once the window is mapped at its final size: on Qt, that is the first
 * `paintEvent`, not `showEvent`.
 *
 * `window` NULL: the library opens a window of its own (1.2), titled and sized by
 * `options`, and `cadaclysm_view_pump` keeps it answering. Refused with "no display for a
 * window of the view's own" where none is reachable. On Linux with no `DISPLAY` or
 * `WAYLAND_DISPLAY` (a console) the window is the whole display instead, through KMS (1.17):
 * the first connected output at its preferred mode, `title`, `width` and `height` unused, the
 * keyboards and mice read from `/dev/input` (the user in the `input` group) and grabbed --
 * the console under it gets none of their keys -- and an arrow on the display's cursor plane.
 * Escape or Ctrl+C closes it and gives the console back. It is refused, with that phrase and
 * the console's reason, where the display has another master (a compositor) or no keyboard
 * or mouse can be read, and while another such view is open; `CADACLYSM_VIEW_CONSOLE=0`
 * keeps to the plain refusal. Refused with "own windows belong to the thread that made the
 * first one" on any thread but the one whose windowless create came first; on macOS, that is
 * the main thread.
 * Refused with "another event loop already exists in this process" where the host or
 * another library has already made the process's one window event loop.
 * The terminal library (`cadaclysm_terminal`) draws only to the process's own terminal: a
 * `window` is refused ("the terminal draws only to its own output"), and `window` NULL probes
 * the terminal once (its graphics protocol and cell size). A `width` of 0 is the terminal's
 * width; a `height` of 0 is 1280 x 800's aspect of the width, capped (the width scaled with
 * it) so the picture, its caption and a spare row fit the screen. `title` is the picture's
 * caption (NULL: "Cadaclysm"); the environment variable `CADACLYSM_TERMINAL_GRAPHICS` forces
 * `sixel`, `kitty` or `blocks`.
 *
 * With `options->offscreen` 1 (1.4) and `window` NULL: a view with no window, `width` x
 * `height` (0: 1280 x 800), needing no display -- drawn with `cadaclysm_view_draw` and read
 * with `cadaclysm_view_image`; `run` and `pump` refuse it. The terminal library refuses it.
 *
 * `window` must be NULL or point at a `CadaclysmViewWindow`; `options` must be NULL or
 * point at a `CadaclysmViewOptions`.
 */
struct CadaclysmView *cadaclysm_view_create(const struct CadaclysmViewWindow *window,
                                            const struct CadaclysmViewOptions *options);

/**
 * Frees the view, and closes its own window if it has one. NULL is allowed. A view with a
 * window of its own is freed only on the thread that made it; elsewhere it is kept, with
 * the reason.
 *
 * `view` must be NULL or from `cadaclysm_view_create`, and is not used again.
 */
void cadaclysm_view_destroy(struct CadaclysmView *view);

/**
 * Handles pending events for every open window of a view's own, draws what is owed, and
 * waits at most `timeout_ms` for events. `CADACLYSM_VIEW_OPEN`, or `CADACLYSM_VIEW_CLOSED`
 * once this view's window is closed (Escape or its close button); 0 on a refusal: only a
 * view with a window of its own is pumped, and only on the thread that made it. A closed
 * view's pump still handles the other own windows and waits, then answers CLOSED.
 *
 * The terminal library: one live picture at the bottom of the output, redrawn in place when
 * the view needs a draw -- unless something was written after it (a script's `print`, a
 * still, another view), which then keeps it and gets a fresh picture below. Raw mode and
 * mouse reporting are on only during the call, and the cursor reports it asks for are read
 * inside it, so a script's own output and `input()` between pumps behave normally; a
 * terminal that does not answer them is drawn over in place, with no mouse. The bytes read
 * go through the gesture handler. `CADACLYSM_VIEW_OPEN`, or `CADACLYSM_VIEW_CLOSED` after `q`
 * or Escape; a closed view's pump reads and writes nothing. Where stdout is not a terminal
 * (piped, CI), one still is printed and the answer is `CADACLYSM_VIEW_CLOSED`. Only a view
 * made with no window is pumped.
 *
 * Picks, the host's and the window's own clicks alike, land as the pump draws; each answer
 * waits for `cadaclysm_view_pick_result` (a newer one replaces it). A double click's answer
 * says `clicks` 2; it frames what it hit as it lands only after
 * `cadaclysm_view_set_double_click_frames(view, true)`. The thread that makes the first own
 * window must outlive them: once it has exited, own windows are unavailable for the rest of
 * the process.
 *
 * With snapping on (`cadaclysm_view_set_snap`, 1.22) the mouse hovering the window snaps, and
 * the marker follows it, as `cadaclysm_view_input` describes; each answer waits for
 * `cadaclysm_view_snap_result`.
 * A panic inside the pump (in a draw, say) is caught and reported, but leaves that window's
 * view in an unknown state. `view` must be NULL or a live view.
 */
uint32_t cadaclysm_view_pump(struct CadaclysmView *view, uint32_t timeout_ms);

/**
 * Blocks until the user closes the view's window (sharing the loop this view's window pumps
 * with every other own window), drawing on demand and waiting otherwise. Then fills
 * `camera_out` with the camera the view ended on (`eye`, `target`, `up`, `orthographic`) and
 * `pick_out` with the last pick that landed while this call ran (`item` 0, the rest 0, for
 * none), taking it -- a later `cadaclysm_view_pick_result` or `run` does not report it again.
 * A pick still in flight when the window closes (a click, then Escape before the next frame)
 * is waited for briefly -- at most a quarter of a second -- and reported if it lands.
 * With snapping on (1.22) the mouse hovering the window snaps and shows the marker, as
 * `cadaclysm_view_input` describes; the last snap answer stays for
 * `cadaclysm_view_snap_result`.
 * Either out may be NULL, and neither out's own `size` is ever changed -- only the fields
 * after it -- so a host reusing the same struct across calls (a REPL's `run` in a loop)
 * keeps reading back the size it put there. Only for a view made with no window; false with
 * the reason on a refusal, as `cadaclysm_view_pump`'s -- including "the window is closed" for
 * a view whose window closed before this call. Can be called again later in the same
 * process, also after `pump`.
 *
 * The terminal library: the alternate screen and the orbit loop, through the gesture
 * handler -- drag orbits, right or Shift drag pans, the wheel zooms, `t` `f` `r` `i` the
 * standard views, Space frames all, `o` orthographic, `e` edges, `s` saves
 * `cadaclysm-view.png`, a click picks. `q` or Escape leaves; the last still is printed into
 * the scrollback and the camera and last pick are returned. The view stays open. Where
 * stdout is not a terminal, one still is printed and the call returns true at once.
 *
 * `view` must be NULL or a live view; `camera_out` must be NULL or point at a
 * `CadaclysmViewCamera` of at least `camera_out->size` bytes; `pick_out` must be NULL or
 * point at a `CadaclysmViewPick` of at least `pick_out->size` bytes.
 */
bool cadaclysm_view_run(struct CadaclysmView *view,
                        struct CadaclysmViewCamera *camera_out,
                        struct CadaclysmViewPick *pick_out);

/**
 * The window's new size in physical pixels (a Qt host multiplies its logical size by
 * `devicePixelRatio`). False for a NULL view or a zero size.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_resize(struct CadaclysmView *view, uint32_t width, uint32_t height);

/**
 * Whether a draw is owed: a change, an upload or exact refinement still settling, a
 * pick or a snap waiting for its answer. A snap's answer that has landed and not been read
 * owes none, unlike a pick's: the draw that landed it drew its marker, and a hover's answers
 * are many and may go unread (1.22). True, too, while the device is lost or the document is
 * still owed to a rebuilt one: the next `cadaclysm_view_draw` rebuilds or re-uploads.
 * True while the view's timeline plays or a track is still catching up (1.7).
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_needs_draw(const struct CadaclysmView *view);

/**
 * Draws and presents to the window. On AppKit, call it on the main thread. False with a
 * reason where the device was lost and could not be rebuilt yet (the next draw tries
 * again), or where this draw lost the device or the GPU reported an error while drawing.
 * A loss is reported once, by the draw that finds it; the next draw rebuilds the device.
 * While the rebuild itself keeps failing, each draw returns false with the rebuild's
 * reason. A rebuild, or a retried re-upload onto a rebuilt device, drops a pick in flight
 * (`cadaclysm_view_request_pick`) -- its readback lived on the lost device and would never
 * land; the host asks again. False, too, from the third draw in a row whose window gave
 * no frame to present (usually a `cadaclysm_view_resize` size that is not the window's
 * current client size) until a frame is presented or the view is resized.
 *
 * Ticks the view's timeline by the wall clock first (1.7): a track's refusal is reported
 * once, by the draw that meets it, after the frame is drawn.
 *
 * An offscreen view (1.4): renders without presenting -- nothing is shown anywhere -- and
 * lands a pick in flight, as a window's draw does; every draw lands a snap in flight (1.22); read the frame with `cadaclysm_view_image`.
 *
 * The items shown since the last draw are merged and uploaded here, all at once (a show
 * only keeps its item, so filling a view costs each item's own work): false with the reason
 * where the GPU rejects that upload. The items stay shown and draw nothing new until a later
 * show, remove or change uploads them again.
 *
 * The terminal library: prints one still -- the picture and a caption -- into the
 * scrollback (as sixel where stdout is not a terminal).
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_draw(struct CadaclysmView *view);

/**
 * The size `cadaclysm_view_image` writes, in physical pixels: the view's drawing size, as
 * `cadaclysm_view_resize` last set it (1.4). False for a NULL out.
 *
 * `view` must be NULL or a live view; `width` and `height` NULL or writable.
 */
bool cadaclysm_view_size(struct CadaclysmView *view, uint32_t *width, uint32_t *height);

/**
 * Draws one frame at the view's size (`cadaclysm_view_size`) and writes it to `rgba`:
 * `width * height * 4` bytes, RGBA8, rows from the top (1.4). Synchronous: it waits for the
 * GPU. As `cadaclysm_view_draw`, it uploads the items shown since the last frame first, and
 * fails with the reason where the GPU rejects them.
 *
 * Every view: an offscreen one, the own window, a host's window (the frame is drawn
 * apart from what the window presents). False where `capacity` is too small (the reason says
 * how many bytes are needed) or `rgba` is NULL. The terminal library reads its picture from
 * its CPU raster.
 *
 * `view` must be NULL or a live view; `rgba` NULL or `capacity` writable bytes.
 */
bool cadaclysm_view_image(struct CadaclysmView *view, uint8_t *rgba, size_t capacity);

/**
 * Shows `scene` (from `cadaclysm_open`). The item's id, 0 on failure. Every show keeps its
 * item and leaves the upload to the next frame (`cadaclysm_view_draw`, `cadaclysm_view_image`),
 * which uploads every item shown since in one go; a show fails at once only where the items
 * with it would not fit the device's buffers, and a GPU rejecting the upload itself fails that
 * frame instead. The scene must stay
 * open until the item is removed or the view destroyed: exact parts are built from it when
 * the surfaces mode changes. Fails, with the reason, where `cadaclysm_capi` is not loaded in
 * the process or is a reader too old for this library (it lacks a call the view reads
 * through); a reader loaded later is found by the next call.
 *
 * `view` must be NULL or a live view; `scene` must be NULL or a live scene of the loaded reader.
 */
uint32_t cadaclysm_view_show(struct CadaclysmView *view, const CadaclysmScene *scene);

/**
 * Takes an item away. False where it is not shown, or where uploading what remains failed
 * (the item is gone all the same). A machining (1.7) goes with its track off the timeline.
 * An overlay (1.24) goes with no upload. What remains is merged and uploaded once at the next
 * frame, image or pick (1.44), however many items were removed since: a host taking a site's
 * parts away one call at a time pays for one merge.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_remove(struct CadaclysmView *view, uint32_t item);

/**
 * Takes every item away (1.44): each `cadaclysm_view_items` answers, as `cadaclysm_view_remove`
 * takes it -- a scene's PMI, a machining's track and an animation's hold on it with it -- and
 * every overlay. A fresh start: the next item shown is framed, as a new view's first (removing
 * the items one by one keeps the camera). The camera, style, lighting, viewports and clip
 * planes stay. True on an empty view.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_clear(struct CadaclysmView *view);

/**
 * How many items are shown (1.37): every id a `show` call returned and
 * `cadaclysm_view_remove` has not taken -- meshes, scenes, solids, lines, curves, points,
 * glyphs, texts, images, machinings and overlays. What `cadaclysm_view_show_pmi` draws is
 * its scene's, not counted. 0 for a NULL view, with the reason.
 *
 * `view` must be NULL or a live view.
 */
uint32_t cadaclysm_view_item_count(const struct CadaclysmView *view);

/**
 * The items shown (1.37), as `cadaclysm_view_item_count` counts them: their ids in drawing
 * order -- the order the view keeps them, the scene's items in show order, then the
 * overlays -- the first `capacity` of them written to `out`. Returns how many there are, so
 * a `capacity` smaller than that writes only `capacity` ids and a NULL `out` with `capacity`
 * 0 asks the count. 0 with the reason for a NULL view, or a NULL `out` with a `capacity`.
 *
 * `view` must be NULL or a live view; `out` NULL or `capacity` writable `uint32_t`s.
 */
uint32_t cadaclysm_view_items(const struct CadaclysmView *view, uint32_t *out, uint32_t capacity);

/**
 * How the ground grid is laid out (1.37). `axes` 1 marks its two lines through the world
 * origin. `step` is a fixed step between lines, in model units; 0 is the 1/2/5 step sized to
 * the model. `extent` is a fixed half-width; with one, the grid is the world's, not the
 * model's: centred on the world origin, spanning `-extent..=extent` (out to the next multiple
 * of the step), lying on the world's floor, and never moved by editing, moving or animating
 * the model. 0 is automatic: centred on the model. `fit` (`CADACLYSM_VIEW_GRID_FIT_STEADY`,
 * `_FOLLOW` or `_HOLD`) is how an automatic grid keeps up with the model; a fixed `extent`
 * ignores it. Setting the style again lays an automatic grid anew from the model as it is.
 * The grid is drawn while the `GRID` layer is on.
 *
 * False, changing nothing, with `cadaclysm_view_last_error` naming
 * `cadaclysm_view_set_grid_style`, for a NULL view, an `axes` that is not 0 or 1, a `step` or
 * `extent` that is negative, NaN, infinite or past a float, and another `fit`. The render view
 * library checks the same and then refuses: "draws a fixed grid".
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_grid_style(struct CadaclysmView *view,
                                   uint32_t axes,
                                   double step,
                                   double extent,
                                   uint32_t fit);

/**
 * `CADACLYSM_VIEW_SURFACES_EXACT` or `_TRIANGLES`. False for another value.
 *
 * The terminal library: accepted with a difference -- it has no exact pass, so
 * `CADACLYSM_VIEW_SURFACES_EXACT` is taken but `cadaclysm_view_surfaces` still reads back
 * `CADACLYSM_VIEW_SURFACES_TRIANGLES`, and every surface draws as triangles.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_surfaces(struct CadaclysmView *view, uint32_t surfaces);

/**
 * What draws: `_EXACT` only where it was asked for and the device draws it.
 * `CADACLYSM_VIEW_SURFACES_TRIANGLES` for a NULL view.
 *
 * `view` must be NULL or a live view.
 */
uint32_t cadaclysm_view_surfaces(const struct CadaclysmView *view);

/**
 * Orbits the camera by a drag of `dx`, `dy` pixels (in orthographic, pans). A non-finite
 * delta is ignored.
 * Viewport 0's: with viewports set, its camera moves (a fixed one does not).
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_orbit(struct CadaclysmView *view, float dx, float dy);

/**
 * Pans the camera by a drag of `dx`, `dy` pixels. A non-finite delta is ignored.
 * Viewport 0's: with viewports set, its camera moves (a fixed one does not).
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_pan(struct CadaclysmView *view, float dx, float dy);

/**
 * Zooms by `steps` wheel notches: positive zooms in. A non-finite value is ignored.
 * Viewport 0's: with viewports set, its camera moves (a fixed one does not).
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_zoom(struct CadaclysmView *view, float steps);

/**
 * Fits the camera to `item`, or to everything shown for 0. False where the item is not
 * shown, is an overlay (it is in screen space: there is nothing of it to fit; "everything
 * shown" leaves the overlays out too), or there is nothing to fit.
 * Viewport 0's: with viewports set, its camera moves (a fixed one does not).
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_frame(struct CadaclysmView *view, uint32_t item);

/**
 * A standard view, `CADACLYSM_VIEW_STANDARD_*`: top looks down the up axis. False for
 * another value.
 * Viewport 0's: with viewports set, its camera moves (a fixed one does not).
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_standard(struct CadaclysmView *view, uint32_t which);

/**
 * An orthographic camera (`true`) or a perspective one.
 * Viewport 0's: with viewports set, its camera moves (a fixed one does not).
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_set_orthographic(struct CadaclysmView *view, bool on);

/**
 * Switches a layer, `CADACLYSM_VIEW_LAYER_*`, on or off. False for another value.
 *
 * The terminal library: `CADACLYSM_VIEW_LAYER_EDGES` also switches `CADACLYSM_VIEW_LAYER_CURVES`
 * (an SDK's B-rep edges are drawn there as curves, so the two must move together for `on`/`off`
 * to mean "the drawing's edges"); `CADACLYSM_VIEW_LAYER_GRID` is accepted but draws nothing.
 * `CADACLYSM_VIEW_LAYER_TEXT` (1.6): every text item, labels and world text.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_layer(struct CadaclysmView *view, uint32_t layer, bool on);

/**
 * Puts item `item` on user layer `layer`, 0..31 (1.16); every item starts on 0. It draws
 * where the layer is on (`cadaclysm_view_set_user_layer`) and, with viewports set, in
 * those whose `layer_mask` has bit `layer`. False for an item not shown or a layer past 31.
 * The terminal library accepts it too: with its one viewport, a mask lacking the item's
 * layer hides it.
 *
 * An overlay too (1.24): it draws while its layer is on, in every viewport -- an overlay is
 * the window's, drawn once over them all, so no viewport's `layer_mask` applies to it.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_item_layer(struct CadaclysmView *view, uint32_t item, uint32_t layer);

/**
 * Switches user layer `layer`, 0..31, on or off in every viewport (1.16); all start on.
 * False past 31.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_user_layer(struct CadaclysmView *view, uint32_t layer, bool on);

/**
 * The colour the view is cleared to: `rgb`, three linear floats in 0..1 (clamped). A NULL
 * or non-finite colour is refused and changes nothing.
 *
 * `view` must be NULL or a live view; `rgb` must be NULL or point at 3 floats.
 */
void cadaclysm_view_set_background(struct CadaclysmView *view, const float *rgb);

/**
 * How plain parts are lit (1.9): `CADACLYSM_VIEW_LIGHTING_HEADLIGHT`, the default -- whatever
 * faces the camera is bright -- `CADACLYSM_VIEW_LIGHTING_STUDIO`, a key light fixed above
 * the model, ambient and a fill from the camera, so a top reads brighter than its sides from
 * anywhere, or (1.15) `CADACLYSM_VIEW_LIGHTING_SHOWROOM`, a showroom fixed in the world
 * mirrored in a clear coat over the colours (a terminal view draws it as studio). False,
 * changing nothing, with `cadaclysm_view_last_error` naming
 * `cadaclysm_view_set_lighting`, for another value or a NULL or closed view.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_lighting(struct CadaclysmView *view, uint32_t lighting);

/**
 * The lighting in use, `CADACLYSM_VIEW_LIGHTING_*` (1.9); the headlight for a NULL view.
 *
 * `view` must be NULL or a live view.
 */
uint32_t cadaclysm_view_lighting(const struct CadaclysmView *view);

/**
 * Whether parts whose material has a base-colour texture (1.33) -- a glTF's, opened through
 * `cadaclysm_capi` (`cadaclysm_node_material`) -- draw it: on (the default), or off, every part
 * then drawn in its colour (the material's base colour factor), as every CAD part is. A
 * texture is drawn through the part's texture coordinates and `KHR_texture_transform`, times
 * the colour, in linear light, mipped; an alpha-masked material cuts holes, a blended one is
 * translucent by its alpha. False for a NULL or closed view.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_textures(struct CadaclysmView *view, bool on);

/**
 * Whether textures are drawn (1.33, `cadaclysm_view_set_textures`); true, the default, for a
 * NULL view.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_textures(const struct CadaclysmView *view);

/**
 * Draw every surface for judging it (1.14), in place of the lighting: `analysis->mode`
 * `CADACLYSM_VIEW_ANALYSIS_ZEBRA` (zebra stripes, fixed to the camera),
 * `_ISOPHOTES` (lines of equal angle to one light), `_GAUSSIAN`, `_MEAN`, `_MIN` or `_MAX`
 * (curvature as false colour, blue negative, green zero, red positive), or `_NONE`; NULL is
 * NONE. Zeros take the defaults (see `CadaclysmViewAnalysis`). Edges, curves, the grid, text,
 * images, points and stocks are drawn as before. The terminal library accepts NONE only.
 * False, changing nothing, with `cadaclysm_view_last_error` naming the call, for a `size`
 * below the 1.14 struct's, an unknown mode or a value out of range.
 *
 * `view` must be NULL or a live view; `analysis` NULL or a `CadaclysmViewAnalysis` of
 * `analysis->size` bytes.
 */
bool cadaclysm_view_set_analysis(struct CadaclysmView *view,
                                 const struct CadaclysmViewAnalysis *analysis);

/**
 * The analysis in use (1.14), into `out` with every default filled in: only `out->size`
 * bytes are written, and `out->size` must be at least the 1.14 struct's. False for a NULL view
 * or `out`.
 *
 * `view` must be NULL or a live view; `out` NULL or a `CadaclysmViewAnalysis` of `out->size`
 * bytes.
 */
bool cadaclysm_view_analysis(const struct CadaclysmView *view, struct CadaclysmViewAnalysis *out);

/**
 * How every `CADACLYSM_VIEW_OCCLUDED_DASHED` item's hidden lines and points look (1.20):
 * the dash and gap in points, the share of coverage kept, and optionally one colour for all
 * of them, ahead of every other line colour. NULL, or a struct of zeroes, is the default: 6
 * points on, 4 off, half the coverage, each line's own colour. Never applies to SOLID or OFF.
 * Kept across uploads, removes and surface switches. No upload. The terminal library and
 * render-view keep it and draw as before (neither draws DASHED). False, changing nothing, with
 * `cadaclysm_view_last_error` naming the call and the field, for a `size` below the 1.20
 * struct's, a dash, gap or dim negative or not finite, a dim above 1, a dash or gap above
 * 1000 points, or a colour component outside 0..1 where `has_colour`.
 *
 * `view` must be NULL or a live view; `style` NULL or a `CadaclysmViewOccludedStyle` of
 * `style->size` bytes.
 */
bool cadaclysm_view_set_occluded_style(struct CadaclysmView *view,
                                       const struct CadaclysmViewOccludedStyle *style);

/**
 * The occluded style in use (1.20), resolved: the defaults as their values (6, 4, 0.5),
 * never zeroes; `has_colour` 0 or 1. Only `out->size` bytes are written, and `out->size`
 * must be at least the 1.20 struct's. False for a NULL view or `out`.
 *
 * `view` must be NULL or a live view; `out` NULL or a `CadaclysmViewOccludedStyle` of
 * `out->size` bytes.
 */
bool cadaclysm_view_occluded_style(const struct CadaclysmView *view,
                                   struct CadaclysmViewOccludedStyle *out);

/**
 * The colour of every line on `layer` (1.23): `CADACLYSM_VIEW_LAYER_EDGES` (a body's edges),
 * `_CURVES` (curves and lines items) or `_ISOCURVES`, in `rgb` -- three floats 0..1 as
 * `cadaclysm_view_set_colour` takes them (clamped) -- or, with `from_part` nonzero, in each
 * part's own colour (a body's edges brightened so they read over its faces; `rgb` is kept
 * for when it is turned off). The defaults: edges near-black, curves each part's own,
 * isocurves grey. An item's own line colour (`cadaclysm_view_set_item_line_colour`) and a
 * kernel solid's edge paint draw over it. No upload. The terminal library draws it too; the
 * render view library keeps it and reads it back but draws its lines as before. False,
 * changing nothing, with `cadaclysm_view_last_error` naming the call, for any other layer, a
 * NULL `rgb` or a component not finite.
 *
 * `view` must be NULL or a live view; `rgb` NULL or three floats.
 */
bool cadaclysm_view_set_line_colour(struct CadaclysmView *view,
                                    uint32_t layer,
                                    const float *rgb,
                                    uint32_t from_part);

/**
 * The colour of the lines on `layer` in use (1.23): its colour into `out_rgb` (three floats)
 * and whether they take each part's colour into `out_from_part` (0 or 1); either may be NULL.
 * False for a NULL view or a layer other than EDGES, CURVES and ISOCURVES.
 *
 * `view` must be NULL or a live view; `out_rgb` NULL or room for three floats,
 * `out_from_part` NULL or one `uint32_t`.
 */
bool cadaclysm_view_line_colour(const struct CadaclysmView *view,
                                uint32_t layer,
                                float *out_rgb,
                                uint32_t *out_from_part);

/**
 * The view-wide point state colours (1.28), three floats 0..1 each: what a HOVER, SELECTED and
 * FIRST point draws in (`cadaclysm_view_set_point_states`). NULL restores that state's
 * default (hover #9CD3FF, selected and first #378ADD). A colour with a value not finite
 * leaves every state as it was and sets the last error.
 *
 * `view` must be NULL or a live view; each colour NULL or three readable floats.
 */
void cadaclysm_view_set_point_state_colours(struct CadaclysmView *view,
                                            const float *hover,
                                            const float *selected,
                                            const float *first);

/**
 * The view's level-of-detail policy, for the device the host runs on (1.4). NULL -- the
 * default -- builds no levels and draws every frame whole. Otherwise the view builds coarser
 * levels for every part of `lod->min_triangles` or more, in the background after each show,
 * and draws moving frames as `lod->motion` says: `CADACLYSM_VIEW_LOD_DETAILED` keeps every
 * frame whole but for levels within half a pixel; `CADACLYSM_VIEW_LOD_SMOOTH` holds the frame
 * rate while moving and refines the picture once the camera rests -- a host drawing on demand
 * then wakes at `cadaclysm_view_wake_ms`. `min_triangles` of 0 is the default threshold
 * (2048), not "every part". The terminal library accepts it and draws every part
 * whole, as before. False, changing nothing, for a NULL view, a `size` below the 1.4 struct's
 * or an unknown motion.
 *
 * `view` must be NULL or a live view; `lod` must be NULL or point at `lod->size` bytes.
 */
bool cadaclysm_view_set_lod(struct CadaclysmView *view, const struct CadaclysmViewLod *lod);

/**
 * Milliseconds until `cadaclysm_view_needs_draw` turns true by itself, rounded up: a resting
 * frame, chiefly under `CADACLYSM_VIEW_LOD_SMOOTH`, refining the picture once the camera
 * stops -- a `CADACLYSM_VIEW_LOD_DETAILED` view with levels adopted can owe one too, when a
 * frame drew levels coarser than the scene. A host drawing on demand sets a timer for it and
 * draws if `cadaclysm_view_needs_draw` then says so. A level build running on its thread
 * owes one when it finishes, and asks to be looked in on every 100 ms until then (the view's
 * own window is woken instead): the frame that adopts its levels frees the scene it held.
 * 0 when one is owed now, and 0 while the timeline plays or a track is catching up (1.7);
 * `UINT32_MAX` when none is coming (and for a NULL view).
 *
 * `view` must be NULL or a live view.
 */
uint32_t cadaclysm_view_wake_ms(const struct CadaclysmView *view);

/**
 * Shows or hides `node` (the reader's node index) of `item` and its whole subtree. False
 * where the item is not shown or the node is out of range; an overlay, which has no nodes,
 * is refused by name, as by `cadaclysm_view_set_node_color`, `_set_node_highlight` and
 * `_frame_node`.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_node_visible(struct CadaclysmView *view,
                                     uint32_t item,
                                     uint32_t node,
                                     bool visible);

/**
 * Colours `node` of `item` and its whole subtree: `rgba` four floats in 0..1 (clamped;
 * the alpha is not used), NULL clears. A node colour wins over the node's own; a face's
 * does not change. False where the item is not shown, the node is out of range, or a
 * component is not finite.
 *
 * `view` must be NULL or a live view; `rgba` must be NULL or point at 4 floats.
 */
bool cadaclysm_view_set_node_color(struct CadaclysmView *view,
                                   uint32_t item,
                                   uint32_t node,
                                   const float *rgba);

/**
 * Highlights `node` of `item` and its whole subtree: tinted toward `rgba`'s RGB by its
 * alpha, the strength (0 leaves the colour, 1 is the tint; each clamped into 0..1), over
 * whatever colour it draws in. NULL clears. False as `cadaclysm_view_set_node_color`.
 *
 * `view` must be NULL or a live view; `rgba` must be NULL or point at 4 floats.
 */
bool cadaclysm_view_set_node_highlight(struct CadaclysmView *view,
                                       uint32_t item,
                                       uint32_t node,
                                       const float *rgba);

/**
 * Splits the window into viewports, each drawn by the matrices it carries; NULL or 0 puts
 * back the built-in camera. While set, each viewport's camera is fixed: orbit, pan, zoom,
 * look, dolly, frame and standard leave it; `cadaclysm_view_set_viewport_camera` gives a
 * viewport a camera the view moves (1.10). The array's stride is `viewports[0].size`; every
 * element carries the same `size`. False, changing nothing, for a mixed `size`, a value not
 * finite, a grid not a `CADACLYSM_VIEW_GRID_*`.
 *
 * The terminal library: refuses (false, changing nothing) more than one viewport; one
 * viewport is accepted and drawn over the whole picture.
 *
 * `view` must be NULL or a live view; `viewports` NULL or `count` elements of
 * `viewports[0].size` bytes each.
 */
bool cadaclysm_view_set_viewports(struct CadaclysmView *view,
                                  const struct CadaclysmViewViewport *viewports,
                                  uint32_t count);

/**
 * Asks what is under pixel (`x`, `y`) of viewport 0, in physical pixels from its top left
 * (a Qt host multiplies a mouse position by `devicePixelRatio`); `cadaclysm_view_request_pick_in(view, 0, x, y)`.
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_request_pick(struct CadaclysmView *view,
                                 uint32_t x,
                                 uint32_t y);

/**
 * Asks what is under pixel (`x`, `y`) of `viewport`, in physical pixels from its own top
 * left (the window's while no viewports are set, viewport 0 then being the built-in
 * camera). The answer comes on a later call to `cadaclysm_view_pick_result`, after a draw;
 * `cadaclysm_view_needs_draw` is true until it has. A pick requested before the view's
 * first draw is asked by that draw, once it has drawn the scene: it answers what that first
 * frame shows under the pixel. One naming a viewport past those set answers nothing (`item`
 * 0). A new request replaces one still pending. A device loss during a draw drops the pick (its
 * readback lived on the lost device); the host asks again.
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_request_pick_in(struct CadaclysmView *view,
                                    uint32_t viewport,
                                    uint32_t x,
                                    uint32_t y);

/**
 * The answer to the last pick asked -- by `cadaclysm_view_request_pick`,
 * `cadaclysm_view_request_pick_in`, or `cadaclysm_view_input` (a click or double click,
 * reported by `CADACLYSM_VIEW_INPUT_PICKED`) -- true once, when it has landed: `out.item` 0
 * (and `node`, `face`, `has_point` 0) for nothing under the pixel. False, with "no pick
 * result", while none has landed or none was asked, or where a device loss dropped the pick
 * in flight (the host asks again); it never waits for the GPU. `out.size` must be at least
 * the 1.0 struct's; fields past it are not written.
 *
 * 1.8: `clicks` is 2 for a double click's pick, 1 for a click's or the host's own;
 * `has_point` 1 and `point` the point hit, in the coordinates the items were shown in, for a
 * hit -- 0 for no hit, a machining stock, and on the terminal library, which reads no depth.
 *
 * 1.28: `viewport_label` is the viewport whose label (`cadaclysm_view_set_viewport_label`) was
 * under the pixel (`item` 0), else -1; a struct whose `size` ends before it does not get it.
 *
 * 1.30: a pick reaches lines, curves, points and glyphs within the pick aperture
 * (`cadaclysm_view_set_pick_aperture`, 4 points by default) of the pixel, ahead of the face
 * under it; `point` is then the nearest point on the wire. `segment` names the wire's segment
 * (`CadaclysmViewPick.segment`: a lines item's segment, a curves item's Bezier, a kernel
 * solid's edge index) and `distance_px` how far it was, in device pixels; a face, a point, a
 * glyph or nothing answers `segment` `0xFFFFFFFF`, and a face `distance_px` 0. A struct whose
 * `size` ends before `segment` does not get them. Where the view could not draw the pick (no
 * window to draw in, a pixel outside the viewport) it answers nothing: `item` 0, `segment`
 * `0xFFFFFFFF`; a lost device drops the pick, as above. The terminal and render view libraries pick faces only:
 * `segment` `0xFFFFFFFF`, `distance_px` 0.
 *
 * Until this call takes a landed answer, `cadaclysm_view_needs_draw` stays true, so a host
 * that forwards input must call it after its draws once an input returned PICKED, even
 * where it does not use the answer. With `cadaclysm_view_set_double_click_frames(view,
 * true)`, a double click's pick frames what it hit here, when this call takes the answer --
 * for a view in a host's window. A view with a window of its own frames it as the answer
 * lands, during a `cadaclysm_view_pump` or `cadaclysm_view_run`, since nothing else calls
 * this to take it. Off (the default), nothing moves: the host reads `clicks`.
 *
 * Still answers once the view's window is closed, unlike the item and camera calls: a click
 * just before Escape lands in a pump host's last pumps and is read here after the pump
 * answered `CADACLYSM_VIEW_CLOSED`.
 *
 * `view` must be NULL or a live view; `out` must be NULL or point at a `CadaclysmViewPick` of
 * `out->size` bytes.
 */
bool cadaclysm_view_pick_result(struct CadaclysmView *view,
                                struct CadaclysmViewPick *out);

/**
 * Fits the camera to `node` of `item` and its subtree. False where the item is not a shown
 * scene or the node is out of range.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_frame_node(struct CadaclysmView *view, uint32_t item, uint32_t node);

/**
 * Whether a double click frames what it hit (1.8) -- as every double click did before 1.8.
 * Off by default: a double click is then a pick answered with `clicks` 2, and the camera
 * stays where it is. A NULL view: nothing.
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_set_double_click_frames(struct CadaclysmView *view, bool on);

/**
 * The orbit point moved to `point` (1.8): three floats, in the coordinates the items were
 * shown in (a pick's `point`). The eye keeps its direction and distance from the target --
 * the camera moves sideways, the view does not turn. Leaves fly mode. False, changing
 * nothing, for a NULL view or point, a point not finite, or while viewports are set.
 *
 * `view` must be NULL or a live view; `point` NULL or three readable floats.
 */
bool cadaclysm_view_focus(struct CadaclysmView *view, const float *point);

/**
 * How a left drag moves the camera (1.8): `CADACLYSM_VIEW_NAVIGATION_ORBIT` (about the
 * target) or `_FLY` (the view turns about the eye). A fly key (W, A, S, D, E, Q) through
 * `cadaclysm_view_input` enters fly mode and it stays after the key is let go; Tab toggles
 * it; a frame, a standard view, a double click that frames and `cadaclysm_view_focus` leave
 * it. ORBIT for a NULL view.
 *
 * `view` must be NULL or a live view.
 */
uint32_t cadaclysm_view_navigation(struct CadaclysmView *view);

/**
 * Turns the camera about its eye by a drag of `dx`, `dy` pixels (fly). Non-finite: ignored.
 * Viewport 0's: with viewports set, its camera moves (a fixed one does not).
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_look(struct CadaclysmView *view, float dx, float dy);

/**
 * Scales the eye's distance by `ratio` (below 1 is closer), as a pinch does. Non-finite or
 * not positive: ignored.
 * Viewport 0's: with viewports set, its camera moves (a fixed one does not).
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_dolly(struct CadaclysmView *view, float ratio);

/**
 * Hands the view's gesture handler one event -- the same handler the own window and the web
 * use, so a host that forwards its window's events gets the same gestures: the left button
 * orbits (in fly mode, turns the view about the eye), the right (or Shift-left) pans, the
 * wheel zooms, a click picks, a double click picks with `clicks` 2, T/F/R/I standard views,
 * O orthographic, X exact/triangles, Space frames all, W/S/A/D/E/Q fly while held (and enter
 * fly mode, which stays: `cadaclysm_view_navigation`), Tab toggles fly mode, Escape asks to
 * close. Alt with the left button (`CadaclysmViewEvent.alt`, 1.10) orbits the viewport's
 * pivot (`cadaclysm_view_set_pivot`). What it asked of the host, as `CADACLYSM_VIEW_INPUT_*`
 * bits; 0 for an event that does nothing or is refused.
 *
 * With viewports set, each gesture is read by the camera under the press and moves that
 * viewport's camera: a left drag orbits an orbit camera, looks with a fly camera, pans an
 * ortho one; the wheel zooms an orbit camera, dollies a fly camera and zooms an ortho one
 * about the cursor; a fixed camera does not move. A drag stays with the viewport it started
 * in; the fly keys move the fly camera under the pointer, else the first. In fly mode
 * (`cadaclysm_view_navigation`) the orbit camera the fly keys move turns about its eye on a
 * left drag, as a fly camera does. A Wheel event's `x` and `y` name the pane it zooms (and
 * where it zooms toward): fill them with the pointer's position -- a wheel at 0, 0 zooms
 * the pane at the window's top left. A click's travel and time are
 * `cadaclysm_view_set_tap`'s.
 *
 * A click or double click asks a pick and returns `CADACLYSM_VIEW_INPUT_PICKED`: the host
 * then calls `cadaclysm_view_pick_result` after its draws until it answers.
 * `cadaclysm_view_needs_draw` stays true until that call takes the answer. A double click
 * moves nothing unless the host opted in with `cadaclysm_view_set_double_click_frames`: then
 * it frames what it hit when that call takes the answer.
 *
 * With snapping on (`cadaclysm_view_set_snap`, 1.22), a mouse move with no button down asks
 * the snap under the cursor, so the marker follows the hover. One snap is in flight at a
 * time: a move made meanwhile waits, the latest replacing the one before, and is asked when
 * that snap lands. A click asks a snap too, as well as its pick: `cadaclysm_view_snap_result`
 * then answers with `clicks` 1 (2 for a double click). A hover never replaces a click's snap,
 * in flight or answered and not read; the move waiting behind a click is dropped as the
 * click's answer lands, and the next move asks. A drag, or a touch, asks no snap. With
 * snapping off, as a view starts, input behaves exactly as at 1.19.
 *
 * The event carries no repeat flag: a host forwarding its system's key-downs drops the
 * auto-repeats of a held Tab, or fly mode flips at the repeat rate (a held fly key's
 * repeats are harmless).
 *
 * `view` must be NULL or a live view; `event` NULL or a `CadaclysmViewEvent` whose `key` is
 * NULL or UTF-8 text.
 */
uint32_t cadaclysm_view_input(struct CadaclysmView *view, const struct CadaclysmViewEvent *event);

/**
 * A mesh of the caller's arrays -- positions, optional normals, triangles, optional edge
 * segments -- in `rgb` (NULL: the default colour), and (1.44) with `colours`, three floats a
 * vertex, painted in a colour a vertex over `rgb`. The item's id, 0 on failure: a NULL or
 * undersized struct, a count that is not whole, an index past the vertices, a value that is
 * not finite. Copied in; `mesh` and its arrays are the caller's again when this returns.
 *
 * `view` must be NULL or a live view; `mesh` NULL or a `CadaclysmViewMesh` whose arrays hold
 * the counts it gives.
 */
uint32_t cadaclysm_view_show_mesh(struct CadaclysmView *view, const struct CadaclysmViewMesh *mesh);

/**
 * Straight segments, six floats each (two xyz points), drawn as one item on the curves
 * layer in `rgb` (NULL: the curves' colour). They never pick. The item's id, 0 on failure.
 *
 * `view` must be NULL or a live view; `segments` NULL or `segment_count * 6` floats; `rgb`
 * NULL or three floats.
 */
uint32_t cadaclysm_view_show_lines(struct CadaclysmView *view,
                                   const float *segments,
                                   uint32_t segment_count,
                                   const float *rgb);

/**
 * Points, three floats each (x, y, z), drawn as one item: a disc of `size_px` device
 * pixels across (1 to 64; device pixels at the host's screen density, which hosts that set
 * one -- the web View, mobile -- scale) in `rgb` (NULL: the edge colour),
 * at each. They never pick; the item is framed by its points' box. The item's id, 0 on
 * failure -- a value not finite, a size out of range.
 *
 * The terminal library: refuses (0, nothing shown) -- it has no way to draw a dot.
 *
 * `view` must be NULL or a live view; `positions` NULL or `point_count * 3` floats; `rgb`
 * NULL or three floats.
 */
uint32_t cadaclysm_view_show_points(struct CadaclysmView *view,
                                    const float *positions,
                                    uint32_t point_count,
                                    const float *rgb,
                                    float size_px);

/**
 * Rational cubic Beziers, sixteen floats each (four control points as x, y, z, weight),
 * drawn as one item on the curves layer in `rgb` (NULL: the curves' colour): exact curves
 * where the exact pass runs, sampled where it does not. They never pick. The item's id, 0
 * on failure -- a value not finite, a weight not positive.
 *
 * The terminal library: accepted with a difference -- it has no exact pass, so every curve
 * is sampled as a polyline, there or not.
 *
 * `view` must be NULL or a live view; `beziers` NULL or `curve_count * 16` floats; `rgb`
 * NULL or three floats.
 */
uint32_t cadaclysm_view_show_curves(struct CadaclysmView *view,
                                    const float *beziers,
                                    uint32_t curve_count,
                                    const float *rgb);

/**
 * NURBS curves as one curves item (1.36), in `rgb` (NULL: the curves' colour), drawn as
 * `cadaclysm_view_show_curves` draws: curve `i` has degree `degrees[i]`,
 * `control_counts[i]` control points (four doubles each, `x y z w`, curve after curve in
 * `controls`) and `control_counts[i] + degrees[i] + 1` knots (curve after curve in
 * `knots`). Each is cut into the rational cubic Beziers the core gives -- exact up to degree
 * 3, fitted cubic pieces above. A pick on it answers the curve's index as `node`, its piece
 * as `segment` and the curve's parameter at the hit as `t` (`has_t` 1; exact only for an item that is not placed or moved); `pick_rect` answers
 * each curve once, as a node; `cadaclysm_view_set_curves` refuses it. The item's id, 0 on
 * failure -- a NULL array, no curves, or a curve refused (`curve i: ...`): degree 0, fewer
 * control points than `degree + 1`, a value not finite, a weight not positive, knots that
 * decrease, a curve the core finds invalid.
 *
 * The terminal library: drawn as sampled polylines; its picks are faces only (`has_t` 0).
 *
 * `view` must be NULL or a live view; `degrees` and `control_counts` NULL or `curve_count`
 * values; `controls` and `knots` NULL or the counts above; `rgb` NULL or three floats.
 */
uint32_t cadaclysm_view_show_nurbs(struct CadaclysmView *view,
                                   const uint32_t *degrees,
                                   const uint32_t *control_counts,
                                   uint32_t curve_count,
                                   const double *controls,
                                   const double *knots,
                                   const float *rgb);

/**
 * Sketch profiles as one curves item (1.36), in `rgb` (NULL: the curves' colour), drawn as
 * `cadaclysm_view_show_curves` draws: `beziers` sixteen doubles a Bezier (`x y z w` per
 * control point), profile after profile, profile `i` owning the next
 * `profile_bezier_counts[i]` of them, Bezier `k` on its profile's segment `segments[k]`
 * (`cadaclysm_blacksmith_profile_bezier_segments`). A pick on it answers the profile's index
 * as `node` and the segment as `segment` (`has_t` 0); `pick_rect` answers each profile once,
 * as a node; `cadaclysm_view_set_curves` refuses it. The item's id, 0 on failure -- a NULL
 * array, no profiles, a profile with no Beziers, counts not summing to `bezier_count`, a
 * value not finite, a weight not positive.
 *
 * The terminal library: drawn as sampled polylines; its picks are faces only.
 *
 * `view` must be NULL or a live view; `beziers` NULL or `bezier_count * 16` doubles;
 * `segments` NULL or `bezier_count` values; `profile_bezier_counts` NULL or `profile_count`
 * values; `rgb` NULL or three floats.
 */
uint32_t cadaclysm_view_show_profiles(struct CadaclysmView *view,
                                      const double *beziers,
                                      uint32_t bezier_count,
                                      const uint32_t *segments,
                                      const uint32_t *profile_bezier_counts,
                                      uint32_t profile_count,
                                      const float *rgb);

/**
 * A reference image on a quad in the model: `corners` bottom-left, bottom-right, top-right,
 * top-left; `rgba` `width * height` pixels, rows top first; `opacity` 0..1 (0 in a zeroed
 * struct is 1). Drawn after the opaque geometry, both sides; never picks. The item's id, 0
 * on failure.
 *
 * The terminal library: refuses (0, nothing shown) -- it has no way to draw a textured quad.
 *
 * `view` must be NULL or a live view; `image` NULL or a `CadaclysmViewImage` whose `rgba`
 * holds `width * height * 4` bytes.
 */
uint32_t cadaclysm_view_show_image(struct CadaclysmView *view,
                                   const struct CadaclysmViewImage *image);

/**
 * Recolours an item in place (no upload): `rgb` three floats in 0..1. False where the item
 * is not shown or `rgb` is NULL or not finite.
 *
 * Overlay text (`CADACLYSM_VIEW_TEXT_SCREEN`) takes the colour too, its glyphs recoloured in
 * place (its box keeps its own), and so does an overlay shape: its fill where it has one and
 * its stroke where it has one, each keeping its alpha, under the same id and draw order.
 * An overlay image is refused, the reason naming it: it draws its own pixels.
 *
 * `view` must be NULL or a live view; `rgb` NULL or three floats.
 */
bool cadaclysm_view_set_colour(struct CadaclysmView *view, uint32_t item, const float *rgb);

/**
 * Draws the item's triangles after everything else, depth-tested but without writing depth, so
 * an overlay shows through the parts in front of it (`on` true) -- or normally again (false).
 * Kept across uploads, removes of other items and surface switches. Exact surfaces and face
 * picks treat the item as ordinary geometry. Since 1.30 its lines and points (its own edges
 * included) are picked (`cadaclysm_view_pick` within the aperture,
 * `cadaclysm_view_pick_rect`) and snapped through whatever covers them. The terminal
 * accepts it and draws the item as ordinary geometry. False where the item is not shown, or
 * is an overlay (it draws over everything already), the reason naming it.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_xray(struct CadaclysmView *view, uint32_t item, bool on);

/**
 * How the item's lines and points draw where a surface is in front of them (1.13): its
 * edges and isocurves, a curves item's curves, a lines item's segments, a points item's
 * points -- never its triangles (`cadaclysm_view_set_xray`). `CADACLYSM_VIEW_OCCLUDED_OFF`
 * (not drawn, the default), `_SOLID` (drawn through) or `_DASHED` (drawn through, dashed
 * and dimmed; a point as a dimmed ring). Kept across uploads, removes of other items and
 * surface switches. An x-ray item's points draw through, solid, whatever this says. The
 * terminal accepts every mode and draws it as OFF. The render view library accepts OFF and
 * refuses SOLID and DASHED: it draws no occluded lines yet. False where the item is not
 * shown, is an overlay (nothing is in front of one), `mode` is not one of the three, or the
 * render view library refuses it.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_occluded(struct CadaclysmView *view, uint32_t item, uint32_t mode);

/**
 * Draws item `item`'s lines on `layer` (1.23) -- `CADACLYSM_VIEW_LAYER_EDGES`, `_CURVES` or
 * `_ISOCURVES` -- in `rgb` (three floats 0..1, clamped), over the view-wide
 * `cadaclysm_view_set_line_colour`, the item's colour (`cadaclysm_view_set_colour`) and a
 * kernel solid's own edge paint; NULL takes the view-wide colour again. A DASHED item's
 * hidden lines still take the occluded style's colour where it has one. The exact
 * surfaces' edges and curves too. Kept across uploads, removes of other items, moves and
 * surface switches. No upload. The terminal library draws it too; the render view library
 * accepts NULL and refuses a colour: it draws no item's own line colour yet. False, with
 * `cadaclysm_view_last_error` naming the call, where the item is not shown, is an overlay
 * (it has none of those lines: an overlay shape's stroke takes `cadaclysm_view_set_colour`),
 * the layer is not one of the three, a component is not finite, or the render view library
 * refuses it.
 *
 * `view` must be NULL or a live view; `rgb` NULL or three floats.
 */
bool cadaclysm_view_set_item_line_colour(struct CadaclysmView *view,
                                         uint32_t item,
                                         uint32_t layer,
                                         const float *rgb);

/**
 * The item's finish (1.18): `CADACLYSM_VIEW_FINISH_GLOSS` (the default), `_SATIN` or
 * `_MATTE`, for its triangles and its exact faces. Under `CADACLYSM_VIEW_LIGHTING_SHOWROOM`
 * gloss is the clear coat mirroring the room, sharp and silver at a grazing angle; satin a
 * weaker, blurred coat; matte no mirror, a faint grey sheen -- a black tyre stays black.
 * Under studio lighting, which has no highlight, every finish draws as gloss; under the
 * headlight satin and matte draw a soft and a faint highlight riding the camera. Kept
 * across uploads, removes of other items and surface switches.
 * Uploads the scene again, as a show does: set it on each item as it is shown, not over a
 * finished scene item by item. The terminal accepts every finish and draws it as gloss; the
 * render view library accepts GLOSS and refuses SATIN and MATTE. False where the item is
 * not shown, is an overlay (it is not shaded), `finish` is not one of the three, or the
 * render view library refuses it.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_finish(struct CadaclysmView *view, uint32_t item, uint32_t finish);

/**
 * Colours faces of an item: `faces[i]` in `rgba[4 * i ..]` (alpha unused), `count` of
 * them; `faces` NULL clears every face colour. Face numbers are the item's pick numbers.
 * False where the item is not shown, is an overlay (it has no faces), or a value is not
 * finite.
 *
 * `view` must be NULL or a live view; `faces` NULL or `count` words; `rgba` `4 * count` floats.
 */
bool cadaclysm_view_set_face_colours(struct CadaclysmView *view,
                                     uint32_t item,
                                     const uint32_t *faces,
                                     const float *rgba,
                                     uint32_t count);

/**
 * Moves an item by `matrix`, sixteen doubles column-major (entry `4 * col + row`), kept
 * across uploads; NULL puts it back where it was shown. False where the item is not shown
 * or a number is not finite, and for an overlay, the reason naming it: an overlay hangs from
 * its anchor in screen space; `cadaclysm_view_move_overlay` moves it.
 *
 * `view` must be NULL or a live view; `matrix` NULL or sixteen doubles.
 */
bool cadaclysm_view_set_placement(struct CadaclysmView *view, uint32_t item, const double *matrix);

/**
 * Poses `item`'s scene: one world transform per node, `count` arrays of sixteen doubles
 * each, column-major (entry `4 * col + row`; `count` the scene's node count), drawn in
 * place of each node's rest transform. NULL with `count` 0 restores the rest pose. False,
 * with the reason on `cadaclysm_view_last_error`, where the item is not a shown scene, the
 * count differs from the scene's node count, or a matrix is not finite or not rigid; an
 * overlay is refused by name, as `cadaclysm_view_set_placement` refuses it.
 *
 * `view` must be NULL or a live view; `transforms` must be NULL (with `count` 0) or point
 * at `count` arrays of sixteen doubles.
 */
bool cadaclysm_view_set_node_transforms(struct CadaclysmView *view,
                                        uint32_t item,
                                        const double *transforms,
                                        uint32_t count);

/**
 * Hides an item whole (`visible` false) or shows it again (1.27): a hidden item draws
 * nothing -- triangles, lines, points, text, exact surfaces -- is never picked or snapped,
 * and is left out of `cadaclysm_view_frame` and every box the camera fits. It shows only
 * where its layer is also shown. Its node switches (`cadaclysm_view_set_node_visible`) are
 * kept underneath. True where it is shown or hidden now (already so included); false, with
 * "set_item_visible: no item N", where the item is not shown. An overlay
 * (`cadaclysm_view_show_overlay` and the rest) is hidden and shown the same way: hidden, it
 * draws nothing and is not picked (since 1.40; before, "no item N").
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_item_visible(struct CadaclysmView *view, uint32_t item, bool visible);

/**
 * Draws exactly the nodes `nodes` of `item` x-ray (1.27) -- see-through, as
 * `cadaclysm_view_set_xray` draws a whole item -- replacing the item's earlier ghosts;
 * `nodes` NULL (`count` 0) clears them all. A node is the reader's node index, as
 * `cadaclysm_view_set_node_visible` takes it, and only that node is ghosted, not its
 * subtree. A plain item (a mesh, lines, a solid) has one node, 0. Kept across uploads.
 * Face picks ignore it; since 1.30 a ghosted node's lines and points are picked through
 * what covers them, as an x-ray item's are. The terminal accepts it and draws the nodes as
 * ordinary geometry. The render view library differs: it ghosts each named node's whole
 * subtree.
 * False, with the reason, where the item is not shown ("set_node_ghosts: no item N") or a
 * node is past its nodes ("set_node_ghosts: item N has no node M (it has K)"), changing
 * nothing.
 *
 * `view` must be NULL or a live view; `nodes` NULL or `count` words.
 */
bool cadaclysm_view_set_node_ghosts(struct CadaclysmView *view,
                                    uint32_t item,
                                    const uint32_t *nodes,
                                    uint32_t count);

/**
 * Draws item `item`'s lines in its own dash (1.28): `dash_pt` points on, `gap_pt` off, laid
 * along its edges, curves, segments, isocurves and exact edges; `dash_pt` 0 is solid (the
 * default), whatever `gap_pt`. A hidden line the item draws SOLID (`cadaclysm_view_set_occluded`)
 * takes the same dash; a DASHED item's hidden stretch keeps the view-wide occluded style.
 * Kept across uploads, removes of other items and surface switches. The terminal accepts
 * any pattern and draws solid. The render view library accepts 0 and refuses a dash: it
 * draws no dashes yet. False where the item is not shown or is an overlay, a length is
 * negative, not finite or past 511.5, or a dash has no gap.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_line_style(struct CadaclysmView *view,
                                   uint32_t item,
                                   float dash_pt,
                                   float gap_pt);

/**
 * A points item's marker (1.28): `CADACLYSM_VIEW_POINT_DISC` (the default), `_RING`,
 * `_SQUARE` or `_DIAMOND`, filled or `hollow`. Kept across uploads. False where the item is
 * not shown or not a points item, or `shape` is not one of the four.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_point_style(struct CadaclysmView *view,
                                    uint32_t item,
                                    uint32_t shape,
                                    bool hollow);

/**
 * A points item's per-point states (1.28): `count` bytes, one a point in the order shown --
 * `CADACLYSM_VIEW_POINT_STATE_NORMAL`, `_HOVER`, `_SELECTED` or `_FIRST`. Hover and selected
 * draw the point in their colour (`cadaclysm_view_set_point_state_colours`); first keeps its
 * colour and draws a ring round it. Written into the drawn points in place. Kept across
 * uploads. False where the item is not shown or not a points item, `states` is NULL with a
 * `count` above 0, `count` is not the item's point count, or a state is past 3. NULL with a
 * `count` of 0 is an empty list (an item with no points takes it).
 *
 * `view` must be NULL or a live view; `states` NULL (with `count` 0) or `count` readable bytes.
 */
bool cadaclysm_view_set_point_states(struct CadaclysmView *view,
                                     uint32_t item,
                                     const uint8_t *states,
                                     size_t count);

/**
 * Draws item `item` after every other item, depth testing off (1.28): over whatever is in
 * front of it, on-top items in id order among themselves; its hidden lines draw SOLID and its
 * points draw through. Picked ahead of what is under it. Kept across uploads. The terminal
 * accepts it and draws the item in place. The render view library accepts false and refuses
 * true. False where the item is not shown, or is an overlay, text, an image, a body shown
 * with exact surfaces (a `cadaclysm_view_show_curves` item is accepted since 1.29: its exact
 * edges draw on top), or a machining stock. Glyph items (1.29) are accepted.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_on_top(struct CadaclysmView *view, uint32_t item, bool on);

/**
 * Replaces line item `item`'s segments (1.29): `segments` six floats a segment (two xyz
 * points), `count` segments, under the same id -- colour, layer, dash, placement, on top kept,
 * the camera not re-framed. Written in place, or appended to the item's own range, with no
 * merge; a view drawing half precision, and the terminal library, merge and upload instead.
 * The render view library refuses it. False where the item is not shown, is not a
 * `cadaclysm_view_show_lines` item, or a value is not finite. NULL with `count` 0 is an empty
 * list.
 *
 * `view` must be NULL or a live view; `segments` NULL (with `count` 0) or `count * 6` floats.
 */
bool cadaclysm_view_set_lines(struct CadaclysmView *view,
                              uint32_t item,
                              const float *segments,
                              size_t count);

/**
 * Replaces curves item `item`'s Beziers (1.29): `beziers` sixteen floats a curve (four control
 * points as x, y, z, weight), `count` curves, under the same id; kept as
 * `cadaclysm_view_set_lines` keeps. The sampled polyline goes as `cadaclysm_view_set_lines`
 * does; the exact curves are written in place for the same count, and another count sends the
 * exact half again. The render view library refuses it. False where the item is not shown, is
 * not a `cadaclysm_view_show_curves` item, or a value is not finite or a weight not positive.
 * NULL with `count` 0 is an empty list.
 *
 * `view` must be NULL or a live view; `beziers` NULL (with `count` 0) or `count * 16` floats.
 */
bool cadaclysm_view_set_curves(struct CadaclysmView *view,
                               uint32_t item,
                               const float *beziers,
                               size_t count);

/**
 * Replaces points item `item`'s positions (1.29): `positions` three floats a point, `count`
 * points, under the same id. The same count keeps the states and writes in place; a new count
 * sends the points again, keeping states, node colours, highlights and hidden flags by index,
 * new points normal. The render view library and the terminal library draw no points, so no
 * points item exists there. False where the item is not shown, is not a
 * `cadaclysm_view_show_points` item, or a value is not finite. NULL with `count` 0 is an empty
 * list.
 *
 * `view` must be NULL or a live view; `positions` NULL (with `count` 0) or `count * 3` floats.
 */
bool cadaclysm_view_set_points(struct CadaclysmView *view,
                               uint32_t item,
                               const float *positions,
                               size_t count);

/**
 * Replaces mesh item `item`'s vertex positions (1.29): `positions` three floats a vertex,
 * `normals` NULL or three floats a vertex, `count` vertices -- the count the item was shown
 * with (`cadaclysm_view_show_mesh`), in the same order. NULL normals are recomputed, facet for a
 * mesh shown without normals and smooth for one shown with. Written in place, the terminal
 * library included, uploaded only under half precision; colour, paint, look and placement kept.
 * It drops the mesh's simplified levels of detail until the next merge.
 * The render view library refuses it. False where the item is not shown, was not shown with
 * `cadaclysm_view_show_mesh`, was shown with edges, `count` is not its vertex count, or a value
 * is not finite.
 *
 * `view` must be NULL or a live view; `positions` and `normals` (when not NULL) `count * 3`
 * floats.
 */
bool cadaclysm_view_set_mesh_positions(struct CadaclysmView *view,
                                       uint32_t item,
                                       const float *positions,
                                       const float *normals,
                                       size_t count);

/**
 * Shows `count` glyphs of one `kind` (1.29, `CADACLYSM_VIEW_GLYPH_*`) as one item: at `at`
 * (three floats each), turned to `dir` as projected on the screen (three floats each; NULL:
 * all unturned; ARROW points along it), `size_pt` points across (1 to 128; device pixels at
 * the host's screen density, which hosts that set one -- the web View, mobile -- scale) at any
 * zoom, in `colour` (NULL: the edge colour, as `cadaclysm_view_show_points`). `kind` is one of
 * ARROW 0, TICK 1, CROSS 2, SQUARE 3, TRIANGLE 4, PARALLEL 5, PERPENDICULAR 6, COINCIDENT 7,
 * TANGENT 8, FIXED 9, HORIZONTAL 10, VERTICAL 11 (`CADACLYSM_VIEW_GLYPH_<NAME>`). Glyph `i` is node `i`:
 * it picks as the item and node `i`, and the node calls reach it. Under the curves layer;
 * hidden behind a surface at its anchor unless x-ray or on top. The item's id, 0 on failure.
 * The terminal library and the render view library draw no glyphs and refuse it.
 *
 * `view` must be NULL or a live view; `at` NULL (with `count` 0) or `count * 3` floats; `dir`
 * NULL or `count * 3` floats; `colour` NULL or three floats.
 */
uint32_t cadaclysm_view_show_glyphs(struct CadaclysmView *view,
                                    const float *at,
                                    const float *dir,
                                    size_t count,
                                    uint32_t kind,
                                    float size_pt,
                                    const float *colour);

/**
 * Shows a CAM job (1.7): `machining`'s programs, played in order on a stock of its box, with
 * its optional part for colouring by deviation; its track joins the view's timeline at time
 * 0, paused. The item's id -- the stock, an item like any other (framed, placed, coloured by
 * id); `cadaclysm_view_remove` takes the machining and its track away -- or 0 on failure: a
 * NULL or undersized struct, a programs stride off the struct's alignment, no programs, a tool
 * shape not a `CADACLYSM_VIEW_TOOL_*`, a program the G-code reader refuses (its line named), a
 * stock box that is not a box, a part index past its vertices, or what the stock refuses. Copied in; the struct, its programs and their text
 * are the caller's again when this returns.
 *
 * After a lost device the stock comes back under a new view id. Only `cadaclysm_view_remove`
 * and the `cadaclysm_view_machining_*` calls translate the id returned here to it; every other
 * call (`cadaclysm_view_frame`, `cadaclysm_view_set_colour`, ...) takes the id as given, so
 * after a loss it no longer reaches the stock.
 *
 * The terminal library refuses it: "stock: machining stocks need the GPU renderer".
 *
 * `view` must be NULL or a live view; `machining` NULL or a `CadaclysmViewMachining` whose
 * arrays and strings hold what its counts say.
 */
uint32_t cadaclysm_view_show_machining(struct CadaclysmView *view,
                                       const struct CadaclysmViewMachining *machining);

/**
 * Jumps the timeline to the end of move `to` of the machining `item` (0: the untouched stock;
 * its `moves`: the end), as the web's `Machining.seek(move)`; the stock gets there over the
 * next draws (at most 20,000 moves a draw) or at once on `cadaclysm_view_machining_heights`
 * (1.7). False for an id that is no machining, or a move past its end.
 *
 * The terminal library refuses it: it has no machining ("no machining N is shown").
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_machining_seek(struct CadaclysmView *view, uint32_t item, uint32_t to);

/**
 * Colours the machining `item`'s stock from the next draw (1.7): `CADACLYSM_VIEW_COLOUR_BY_*`.
 * False for an id that is no machining, another `mode`, or colouring by deviation a machining
 * shown with no part.
 *
 * The terminal library refuses it: it has no machining ("no machining N is shown").
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_machining_colour_by(struct CadaclysmView *view, uint32_t item, uint32_t mode);

/**
 * Turns the machining `item`'s toolpath and tool on or off (both on when shown), from the next
 * draw (1.7). False for an id that is no machining.
 *
 * The terminal library refuses it: it has no machining ("no machining N is shown").
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_machining_overlays(struct CadaclysmView *view,
                                       uint32_t item,
                                       bool path,
                                       bool tool);

/**
 * Fills `out` with the machining `item`'s facts (1.7): its `moves`, the `move` the stock is at
 * (as of the last draw or `cadaclysm_view_machining_heights`), the heights' grid `nx` x `ny`,
 * its `cell` and cell (0, 0)'s corner `min` in mm, and the job's `cycle_time` in seconds.
 * `out->size` is left as the caller set it. False for a NULL or undersized `out`, an id that
 * is no machining, or a stock lost with the GPU device and not drawn again yet.
 *
 * The terminal library refuses it: it has no machining ("no machining N is shown").
 *
 * `view` must be NULL or a live view; `out` NULL or a `CadaclysmViewMachiningInfo` of at
 * least `out->size` bytes.
 */
bool cadaclysm_view_machining_info(struct CadaclysmView *view,
                                   uint32_t item,
                                   struct CadaclysmViewMachiningInfo *out);

/**
 * Settles the machining `item`'s track at the timeline's time, with no limit on its work,
 * then reads its stock's heights back, blocking (it polls the device, at most 10 s), into
 * `heights` (1.7): `capacity` floats, at least `nx * ny` of `cadaclysm_view_machining_info`;
 * rows y then x (`z[j * nx + i]`), mm, as `Machining.heights()` on the web. False for an id
 * that is no machining, a NULL `heights`, a `capacity` too small (the reason says how many
 * floats are needed), or heights that did not land within 10 s.
 *
 * The terminal library refuses it: it has no machining ("no machining N is shown").
 *
 * `view` must be NULL or a live view; `heights` NULL or `capacity` writable floats.
 */
bool cadaclysm_view_machining_heights(struct CadaclysmView *view,
                                      uint32_t item,
                                      float *heights,
                                      size_t capacity);

/**
 * Plays the view's timeline at `speed` times real time (1.7): each `cadaclysm_view_draw` (so
 * `cadaclysm_view_pump` and `cadaclysm_view_run`) and `cadaclysm_view_image` moves it by the
 * wall-clock time since the last. At the end of a timeline that does not loop it starts
 * again from 0. False for a speed not positive and finite.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_timeline_play(struct CadaclysmView *view, double speed);

/**
 * Stops the view's timeline where it is (1.7); a track still catching up to that time
 * carries on over the next draws.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_timeline_pause(struct CadaclysmView *view);

/**
 * Sets the view's timeline to `seconds` (1.7), clamped to [0, duration], NaN as 0; every
 * track gets there over the next draws (a machining stamps at most 20,000 moves a draw),
 * playing or not: `cadaclysm_view_needs_draw` stays true until they have.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_timeline_seek(struct CadaclysmView *view, double seconds);

/**
 * Whether playing past the end of the view's timeline wraps to its start (1.7); off when the
 * view is made.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_timeline_set_loop(struct CadaclysmView *view, bool on);

/**
 * The view's timeline's clock, in seconds (1.7); 0 for a NULL view.
 *
 * `view` must be NULL or a live view.
 */
double cadaclysm_view_timeline_time(const struct CadaclysmView *view);

/**
 * The view's timeline's length in seconds (1.7): the latest end of its tracks, 0 with none
 * (always, in the terminal library) and for a NULL view.
 *
 * `view` must be NULL or a live view.
 */
double cadaclysm_view_timeline_duration(const struct CadaclysmView *view);

/**
 * Whether the view's timeline plays (1.7): it stops by itself at the end of a timeline that
 * does not loop. False for a NULL view.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_timeline_playing(const struct CadaclysmView *view);

/**
 * Where the view's timeline's tracks are (1.7), one UTF-8 line per track in the order they
 * were added, joined by a newline with none after the last ("" with no tracks); a
 * machining's reads "move 120 of 2206 · T1 flat 6 mm · X10.0 Y20.0 Z5.0", as of the last
 * draw. Returns the text's length in bytes, not counting the NUL; writes it NUL-terminated
 * into `text` only when `capacity` is more than that length, else writes nothing (`text`
 * NULL with `capacity` 0 asks the length). 0 for a NULL view.
 *
 * `view` must be NULL or a live view; `text` NULL or `capacity` writable bytes.
 */
size_t cadaclysm_view_timeline_status(const struct CadaclysmView *view,
                                      char *text,
                                      size_t capacity);

/**
 * Plays a kernel animation on the view's timeline (1.27), bound to shown items and nodes:
 * each binding names one of the animation's targets and the item it drives, or a node of the
 * item (`node`, the reader's node index) and that node's whole subtree, which move rigidly;
 * `CADACLYSM_VIEW_ALL_NODES` binds the item itself. Each frame the track writes, at the
 * timeline's time, the channels the animation keys on a bound target: translate, rotate and
 * scale composed onto the placement the target had at play (scale on an item only), visible
 * (shown above 0.5), colour, and ghost (x-ray above 0.5). A target with no binding drives
 * nothing; a value track is the host's own. An animation keying a camera (1.38) -- an eye and a
 * look track on one target, `CADACLYSM_BLACKSMITH_CHANNEL_EYE` and `_LOOK` -- also moves the
 * view's own camera, with no binding (`count` may be 0): each frame it stands at the eye
 * looking at the look point, keeping the view's up axis; the first target keying both is the
 * camera, as `cadaclysm_blacksmith_animation_camera_at` reads it. Removing the track puts back
 * the camera it had at play. The animation is copied: it is the caller's
 * again, free to change or free, when this returns. The new track's id (1 or more) -- what
 * `cadaclysm_view_timeline_remove` takes -- or 0, with the reason: a NULL animation, a
 * binding with no target, an item not shown, a node past the item's, a target bound twice to
 * one item and node, a scale on a node, two placement targets one inside the other's
 * subtree, or no kernel loaded in the process ("play_animation: the kernel is not loaded").
 * The timeline does not start playing: `cadaclysm_view_timeline_play` and `_seek` move it.
 * Each frame whose clock moved queues one `CADACLYSM_VIEW_INPUT_EVENT_TIMELINE`.
 *
 * The terminal library and the render view library refuse it: "play_animation: animations
 * need the GPU renderer's timeline".
 *
 * `view` must be NULL or a live view; `animation` NULL or a live animation of the loaded
 * kernel; `bindings` NULL (with `count` 0) or `count` bindings, each `target` NULL or a
 * NUL-terminated string.
 */
uint32_t cadaclysm_view_play_animation(struct CadaclysmView *view,
                                       const CadaclysmBlacksmithAnimation *animation,
                                       const struct CadaclysmViewAnimationBinding *bindings,
                                       uint32_t count);

/**
 * Takes animation track `track` off the view's timeline (1.27), putting back what it drove
 * as it was at play: the bound items' placements, colours, x-ray and visibility, and their
 * nodes' transforms, switches, ghosts and colours -- only the channels the animation keyed;
 * what the host set elsewhere stands. False, with "timeline_remove: no track N", for a track
 * no animation played (a machining's track is taken away with its item).
 *
 * The terminal library and the render view library play no animation: every track is
 * refused there.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_timeline_remove(struct CadaclysmView *view, uint32_t track);

/**
 * Shows a kernel solid by its handle, read in place: exact surfaces where they draw,
 * triangles at `tolerance` (0: 0.05) otherwise, its edges, its paint (or `rgb` over it).
 * The item's id, 0 on failure. The solid must stay alive until the item is removed or the
 * view destroyed. Needs `cadaclysm_blacksmith` loaded in the process; the view never links it.
 * Fails, with the reason, where the kernel is not loaded or is too old for this library (it
 * lacks a call the view reads a solid through).
 *
 * The item's faces -- what a pick reports and `cadaclysm_view_set_face_colours` takes --
 * are numbered as the solid numbers them (`cadaclysm_blacksmith_face_count`'s faces),
 * exact or as triangles.
 *
 * `view` must be NULL or a live view; `solid` NULL or a live solid of the loaded kernel;
 * `rgb` NULL or three floats.
 */
uint32_t cadaclysm_view_show_solid(struct CadaclysmView *view,
                                   const CadaclysmBlacksmithSolid *solid,
                                   double tolerance,
                                   const float *rgb);

/**
 * `cadaclysm_view_show_solid` in a material and an opacity, all the solid's faces or only
 * some (1.21): `material` one of `CADACLYSM_VIEW_MATERIAL_*`, `opacity` 0..1 (1 opaque),
 * `faces` NULL for every face, else `face_count` of the solid's face numbers to show
 * alone, with no edges -- a trim's ghost. The item's faces are numbered as the solid
 * numbers them, `faces` or not. 0 on failure: `cadaclysm_view_show_solid`'s, a material
 * not one of the seven, an opacity outside 0..1, or a face the solid does not have.
 *
 * `view` must be NULL or a live view; `solid` NULL or a live solid of the loaded kernel;
 * `rgb` NULL or three floats; `faces` NULL or `face_count` words.
 */
uint32_t cadaclysm_view_show_solid_faces(struct CadaclysmView *view,
                                         const CadaclysmBlacksmithSolid *solid,
                                         double tolerance,
                                         const float *rgb,
                                         uint32_t material,
                                         float opacity,
                                         const uint32_t *faces,
                                         uint32_t face_count);

/**
 * A font for every view of this library: TTF or OTF bytes, copied in. Font 0 is the
 * bundled one and needs no loading. The font's id; 0 on failure (bytes that are not a
 * font, an empty font, a font with no outlines), with the reason.
 *
 * `bytes` must be NULL or readable for `length` bytes.
 */
uint32_t cadaclysm_view_load_font(const uint8_t *bytes, size_t length);

/**
 * Text shown as one item (a label, world text or -- 1.24 -- an overlay's screen text, as
 * `text->mode` says); its id, 0 on failure (NULL or non-UTF-8 text, an unknown mode, align
 * or font, a height not finite and positive, a number not finite, world `right` and `up`
 * parallel), with the reason. Screen text is an overlay (`cadaclysm_view_show_overlay`):
 * hung from the window's `align` anchor, `offset` pixels inward, in `order`, picked before
 * anything beneath it, moved by `cadaclysm_view_move_overlay`.
 *
 * The terminal library: accepted with a difference -- a label is printed as terminal
 * characters over the picture, one character row a line whatever its `height`, at the
 * cell under its anchor (`offset` and `box_padding` turned into whole cells, alignment
 * counted in characters), and picked on those cells; world text draws into the picture;
 * screen text is printed as a label is, at the cell under its anchor.
 *
 * `view` must be NULL or a live view; `text` NULL or a `CadaclysmViewText` of
 * `text->size` bytes whose `text` is NULL or a NUL-terminated string.
 */
uint32_t cadaclysm_view_show_text(struct CadaclysmView *view, const struct CadaclysmViewText *text);

/**
 * The item's string replaced, nothing else changed. Overlay text's too (screen text,
 * 1.24). False for an item that is not text (an overlay shape or image is named as one), or
 * text that is NULL or not UTF-8.
 *
 * `view` must be NULL or a live view; `text` NULL or a NUL-terminated string.
 */
bool cadaclysm_view_set_text(struct CadaclysmView *view, uint32_t item, const char *text);

/**
 * Viewport `viewport`'s camera: what it draws with now (rect, view, projection, eye) and its
 * kind and state, `CADACLYSM_VIEW_CAMERA_*`. With no viewports set, viewport 0 is the
 * built-in orbit camera. False past the last viewport. `out.size` must be at least the 1.10
 * struct's. The render view library refuses a viewport other than 0: it has the one camera.
 *
 * `view` must be NULL or a live view; `out` NULL or a `CadaclysmViewViewportCamera` of
 * `out->size` bytes.
 */
bool cadaclysm_view_viewport_camera(const struct CadaclysmView *view,
                                    uint32_t viewport,
                                    struct CadaclysmViewViewportCamera *out);

/**
 * Gives viewport `viewport` a camera of `camera->kind`, from that kind's fields (its `rect`
 * is not read: `cadaclysm_view_set_viewport_rects`). With no viewports set only an orbit
 * camera fits viewport 0. A `distance`, `speed`, `radius` or `height` that is not positive
 * takes its default (1, 1, 1, 100). False, changing nothing, for a value not finite, an ortho
 * basis that is not unit and perpendicular, a kind not `CADACLYSM_VIEW_CAMERA_*`. The render
 * view library refuses a viewport other than 0, and any kind but an orbit camera.
 *
 * `view` must be NULL or a live view; `camera` NULL or a struct of `camera->size` bytes.
 */
bool cadaclysm_view_set_viewport_camera(struct CadaclysmView *view,
                                        uint32_t viewport,
                                        const struct CadaclysmViewViewportCamera *camera);

/**
 * Moves the viewports: `count` rects of four `uint32_t` (x, y, width, height, physical
 * pixels), one a viewport, their cameras untouched -- an empty rect hides a viewport and
 * keeps its camera. False unless `count` is the number of viewports set. The render view
 * library refuses it: it has one camera, so one viewport.
 *
 * `view` must be NULL or a live view; `rects` NULL or `4 * count` readable `uint32_t`s.
 */
bool cadaclysm_view_set_viewport_rects(struct CadaclysmView *view,
                                       const uint32_t *rects,
                                       uint32_t count);

/**
 * Names viewport `viewport` (1.28): `text` (UTF-8) drawn top left inside it at 12 points in
 * `colour` (three floats; NULL: the text default, white); NULL text clears it. Kept across
 * `cadaclysm_view_set_viewport_rects`, and across `cadaclysm_view_set_viewports` while the
 * index survives (NULL viewports keep viewport 0's). A pick on it answers `viewport_label`
 * (the pick's `item` 0). The terminal accepts it and prints it as characters, as it prints
 * overlays; the render view library accepts NULL text and refuses a label. False for no
 * such viewport, text not UTF-8 or a colour not finite.
 *
 * `view` must be NULL or a live view; `text` NULL or NUL-terminated; `colour` NULL or three floats.
 */
bool cadaclysm_view_set_viewport_label(struct CadaclysmView *view,
                                       uint32_t viewport,
                                       const char *text,
                                       const float *colour);

/**
 * Frames viewport `viewport` in `colour` (1.28), one point wide inside its edge; NULL
 * clears it. Kept and cleared as the label is; never picked. The terminal accepts it and
 * prints it as characters, as it prints overlays; the render view library accepts NULL and
 * refuses a border. False for no such viewport or a colour not finite.
 *
 * `view` must be NULL or a live view; `colour` NULL or three floats.
 */
bool cadaclysm_view_set_viewport_border(struct CadaclysmView *view,
                                        uint32_t viewport,
                                        const float *colour);

/**
 * Turns viewport `viewport`'s camera to look along `direction` (three floats, world): an
 * orbit camera from that side of its target, a fly camera at its pivot from where it is, an
 * ortho camera square to it with `up` (three floats) its screen up -- NULL, zero or along
 * the direction: +Y up for a look along Z, else +Z. False for a fixed camera, a zero or
 * non-finite direction, no such viewport. The render view library refuses a viewport other
 * than 0.
 *
 * `view` must be NULL or a live view; `direction`, `up` NULL or three floats each.
 */
bool cadaclysm_view_aim(struct CadaclysmView *view,
                        uint32_t viewport,
                        const float *direction,
                        const float *up);

/**
 * Puts viewport `viewport`'s camera at `eye` looking at `target` (three doubles each, world)
 * (1.40), keeping its kind and projection: an orbit camera -- viewport 0 with no viewports
 * set -- orbits `target` at the eye's distance, so orbiting, zooming and framing go on from
 * there, its screen up the scene's up axis (Z, or Y for a Y-up style) as every orbit camera's
 * is, and a view straight along that axis is held a hundredth of a radian off it; a fly camera
 * stands at `eye` and its wheel dollies towards `target`; an ortho camera turns to the plane
 * square to the view, centred on `target`, `up` (three floats; NULL, zero or along the view:
 * +Y up for a look along Z, else +Z) its screen up, its height kept. `up` is read only by an
 * ortho camera. What `cadaclysm_view_set_viewport_camera` would need yaw and pitch for, in
 * the eye-and-target words every host has. False, changing nothing, for a value not finite,
 * `eye` on `target`, a fixed camera, no such viewport, or a NULL `eye` or `target`. The render
 * view library refuses it.
 *
 * `view` must be NULL or a live view; `eye`, `target` NULL or three doubles each; `up` NULL
 * or three floats.
 */
bool cadaclysm_view_look_at(struct CadaclysmView *view,
                            uint32_t viewport,
                            const double *eye,
                            const double *target,
                            const float *up);

/**
 * Viewport `viewport`'s camera in `cadaclysm_view_look_at`'s words (1.40): its eye and what
 * it looks at (three doubles each, world) and its screen up (three floats, unit) -- an orbit
 * camera's target, a fly camera's point ahead at the distance of what its wheel dollies
 * towards, an ortho camera's centre, a fixed camera's eye plus its unit view. Each out may be
 * NULL. False past the last viewport, outs untouched. The render view library refuses it.
 *
 * `view` must be NULL or a live view; `eye_out`, `target_out` NULL or room for three doubles
 * each; `up_out` NULL or room for three floats.
 */
bool cadaclysm_view_looking_at(const struct CadaclysmView *view,
                               uint32_t viewport,
                               double *eye_out,
                               double *target_out,
                               float *up_out);

/**
 * Where world point `point` (three doubles) is on viewport `viewport` (1.44): `out` gets its
 * pixel, two doubles in physical pixels from the viewport's top left, y down -- the pixel
 * `cadaclysm_view_request_pick_in(view, viewport, x, y)` reads at the point -- as the view
 * will draw it at its next frame (a camera moved since the last draw counts). Not clipped to
 * the viewport: a point beside it has a pixel outside it. A point behind the eye has none:
 * true, `out` both NaN. Taken in doubles about the scene's origin, so a scene far from the
 * world origin keeps its digits. False, `out` untouched, past the last viewport, for a NULL
 * or non-finite point, or a NULL `out`.
 *
 * `view` must be NULL or a live view; `point` NULL or three doubles; `out` NULL or room for
 * two doubles.
 */
bool cadaclysm_view_project_in(const struct CadaclysmView *view,
                               uint32_t viewport,
                               const double *point,
                               double *out);

/**
 * The point (three floats, world) Alt and the left button orbit viewport `viewport` about;
 * NULL: its own target again. The render view library refuses it: it has a single camera
 * with no pivot.
 *
 * `view` must be NULL or a live view; `point` NULL or three floats.
 */
bool cadaclysm_view_set_pivot(struct CadaclysmView *view, uint32_t viewport, const float *point);

/**
 * A click's most travel (`px`, physical pixels) and longest press (`ms`; 0: no limit) for
 * `cadaclysm_view_input` to pick. Default 10 px, 500 ms. False, changing nothing, for a
 * negative or non-finite value.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_tap(struct CadaclysmView *view, float px, double ms);

/**
 * `cadaclysm_view_orbit` on viewport `viewport` (by its camera: a fly camera orbits its
 * pivot, an ortho one pans; a fixed one does not move). Past the last viewport: nothing.
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_orbit_in(struct CadaclysmView *view, uint32_t viewport, float dx, float dy);

/**
 * `cadaclysm_view_pan` on viewport `viewport`. Past the last viewport: nothing.
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_pan_in(struct CadaclysmView *view, uint32_t viewport, float dx, float dy);

/**
 * `cadaclysm_view_zoom` on viewport `viewport`: an ortho camera zooms about its centre, a
 * fly camera dollies. Past the last viewport: nothing.
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_zoom_in(struct CadaclysmView *view, uint32_t viewport, float steps);

/**
 * `cadaclysm_view_look` on viewport `viewport`. Past the last viewport: nothing.
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_look_in(struct CadaclysmView *view, uint32_t viewport, float dx, float dy);

/**
 * `cadaclysm_view_dolly` on viewport `viewport`. Past the last viewport: nothing.
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_dolly_in(struct CadaclysmView *view, uint32_t viewport, float ratio);

/**
 * `cadaclysm_view_frame` on viewport `viewport`: `item` 0 fits everything shown. An overlay
 * is refused, as there.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_frame_in(struct CadaclysmView *view, uint32_t viewport, uint32_t item);

/**
 * `cadaclysm_view_standard` on viewport `viewport`: an ortho camera turns to the named
 * plane (ISO refused); a fly or fixed one answers true with nothing moved. False past the
 * last viewport.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_standard_in(struct CadaclysmView *view, uint32_t viewport, uint32_t which);

/**
 * Creates a view on the host's own device and queue: it draws into a texture on that device,
 * handed back by `cadaclysm_view_texture` after each draw. NULL with the reason otherwise.
 *
 * **The host's objects.** `device` and `queue` (and for Vulkan `instance` and
 * `physical_device`) are the host's: it keeps them alive until `cadaclysm_view_destroy`, and the
 * view destroys none of them. The view submits on `queue` from wherever the host calls
 * `cadaclysm_view_draw`, so the host calls it where it submits its own work (or under its own
 * lock).
 *
 * **Sync.** Queue order: the host submits the work that samples the texture after the draw.
 * Every call on the view may submit on the host's queue or wait on it -- not only
 * `cadaclysm_view_draw`, but `cadaclysm_view_resize`, `cadaclysm_view_image`, a pick, and
 * `cadaclysm_view_destroy`, which waits until the queue is idle -- so the host makes all of them
 * where it submits its own work, or under its own queue lock.
 *
 * **Adopt first.** After a resize (and on the first frame) `cadaclysm_view_texture` reports the
 * new texture with `drawn` 0: the host makes its first use of it -- wraps it, transitions it to
 * sampled use -- before the next `cadaclysm_view_draw`.
 *
 * **Hand back.** The view leaves the texture in `state` (Vulkan `SHADER_READ_ONLY_OPTIMAL`;
 * D3D12 `PIXEL_SHADER_RESOURCE | NON_PIXEL_SHADER_RESOURCE`); a host that uses it other than by
 * sampling returns it to that state afterwards.
 *
 * **Vulkan features.** wgpu enables and relies on `robustBufferAccess`, `independentBlend`,
 * `sampleRateShading`, `imageCubeArray`, `samplerAnisotropy`, `fragmentStoresAndAtomics` and
 * `multiDrawIndirect` wherever the GPU has them, and on `timelineSemaphore`, `robustImageAccess`,
 * `robustBufferAccess2`, `robustImageAccess2` and `shaderZeroInitializeWorkgroupMemory` (in the
 * chain's `pNext`): a device lacking any of them the GPU supports is refused, naming it. `enabled_features` gives the device's features; a device wgpu made
 * passes `CADACLYSM_VIEW_DEVICE_WGPU` instead.
 *
 * D3D12 host devices need a library built with them (`dx12-host-device`); without, D3D12 is
 * refused in favour of `cadaclysm_view_create_shared`. A D3D11 device cannot host the view.
 *
 * `width` and `height` must fit the device's largest 2D texture.
 *
 * `device` must be NULL or point at a `CadaclysmViewDevice` of at least the 1.12 size;
 * `options` NULL or a `CadaclysmViewOptions`.
 */
struct CadaclysmView *cadaclysm_view_create_on_device(const struct CadaclysmViewDevice *device,
                                                      const struct CadaclysmViewOptions *options);

/**
 * Creates a view on its own queue -- and its own device, except where the OS hands out one
 * device per GPU per process (in-process D3D12 and Metal: the host's device, the view's own
 * queue) -- on the host's GPU, drawing into a ring of three textures it exports as native shared
 * handles, with a ready fence it signals and a release fence the host signals. NULL with the
 * reason otherwise.
 *
 * **The adapter** is the host's, by id: `adapter_luid` for a D3D12 or D3D11 host (a D3D12 view),
 * `device_uuid` and `driver_uuid` for a Vulkan host (OPAQUE handles import only into the same
 * driver), `registry_id` for a Metal host. Never by name.
 *
 * **The ring.** Frames are numbered from 1 and never reset: frame *n* has `ready_value` =
 * `release_value` = *n*. A draw takes a free slot -- never drawn in this generation, or released
 * by the host -- and never waits on the host: with none free, `cadaclysm_view_draw` returns false
 * ("no released texture: the host has not released a frame") and the frame stays owed.
 *
 * **Sync.** The host waits on its own queue for the ready fence to reach `ready_value` before it
 * samples, and signals the release fence to `release_value` once its sampling work is submitted
 * (D3D12 `ID3D12CommandQueue::Wait`/`Signal`, D3D11 `ID3D11DeviceContext4::Wait`/`Signal`, Metal
 * `encodeWaitForEvent`/`encodeSignalEvent`, Vulkan timeline semaphores). A Vulkan host without
 * `CADACLYSM_VIEW_SHARED_HOST_SEMAPHORES` gets no fences: `cadaclysm_view_draw` returns with its
 * frame done, and the host releases with `cadaclysm_view_release`. Vulkan images are handed over
 * in `SHADER_READ_ONLY_OPTIMAL`, released to `VK_QUEUE_FAMILY_EXTERNAL`: the host acquires each
 * from it before use and releases it back after.
 *
 * **Adopt first.** On creation and after every resize or rebuilt device (`generation` + 1) every
 * slot is new: the host imports each (`cadaclysm_view_texture` with `slot` 0, 1, 2) before the
 * next draw.
 *
 * `shared` must be NULL or point at a `CadaclysmViewShared` of at least the 1.12 size;
 * `options` NULL or a `CadaclysmViewOptions`.
 */
struct CadaclysmView *cadaclysm_view_create_shared(const struct CadaclysmViewShared *shared,
                                                   const struct CadaclysmViewOptions *options);

/**
 * The texture of the last draw -- or, on creation and right after a resize, the new texture
 * undrawn (`drawn` 0) for the host to adopt -- written to `out` up to `out->size` bytes. On a
 * host-device view: `kind` `VULKAN_IMAGE` (`texture` the `VkImage`, `state`
 * `VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL`), `METAL_TEXTURE` (the `id<MTLTexture>`, `state` 0)
 * or `D3D12_RESOURCE` (the `ID3D12Resource*`, `state` `PIXEL_SHADER_RESOURCE |
 * NON_PIXEL_SHADER_RESOURCE`); `slot` 0 of 1; no fences. Owned by the view: valid until the next
 * generation or `cadaclysm_view_destroy`. On a shared view: after a draw, the slot it filled
 * (`drawn` 1, its `ready_value` and `release_value`), whatever `out->slot` says; while the
 * generation is undrawn, the slot named by `out->slot` **on input** (`drawn` 0, values 0), so the
 * host adopts every slot of the three -- out of range refused; `kind` `WIN32_HANDLE` (an NT
 * handle in `texture`), `POSIX_FD` (`fd`; import a `dup()`) or `METAL_SHARED` (an
 * `MTLSharedTextureHandle`), the fences' handles or fds, `memory_size` for a Vulkan import,
 * `state` D3D12 `COMMON` / Vulkan `SHADER_READ_ONLY_OPTIMAL` / Metal 0. Every handle and fd is the
 * view's: valid until the next generation or `cadaclysm_view_destroy`; the host opens or imports
 * its own. False with the reason on a view that draws into a window or offscreen.
 *
 * `out->size` must reach at least `generation` (an older, shorter struct cannot carry the
 * texture): smaller is refused.
 *
 * `view` must be NULL or a live view; `out` NULL or a `CadaclysmViewTexture` whose `size` the
 * caller set.
 */
bool cadaclysm_view_texture(struct CadaclysmView *view, struct CadaclysmViewTexture *out);

/**
 * The host's release of `release_value` on the CPU, for a host that cannot signal the release
 * fence (Vulkan shared mode without `CADACLYSM_VIEW_SHARED_HOST_SEMAPHORES`), once its sampling
 * work has completed -- refused past the last frame drawn. On every other view a no-op that
 * returns true.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_release(struct CadaclysmView *view, uint64_t release_value);

/**
 * Fills `out` with how the KMS `view` draws onto its display (1.19): its buffers' `path`
 * (`CADACLYSM_VIEW_KMS_GBM`, `_GPU` or `_COPY`), their format and modifier, the connector,
 * the mode, the display's device and the Vulkan device that draws. `out->size` is left as the
 * caller set it. A view of `CADACLYSM_VIEW_WINDOW_KMS` and a window of the view's own at a
 * console answer; false, with "draws onto no KMS display", for any other view, and for a NULL
 * or undersized `out`.
 *
 * The terminal library refuses it: "KMS displays need the wgpu view library".
 *
 * `view` must be NULL or a live view; `out` NULL or a `CadaclysmViewKmsInfo` of at least
 * `out->size` bytes.
 */
bool cadaclysm_view_kms_info(const struct CadaclysmView *view, struct CadaclysmViewKmsInfo *out);

/**
 * Fills `out` with how `cadaclysm_view_create` would draw onto the display `window` names
 * (1.19), without taking the display or drawing: a window of `CADACLYSM_VIEW_WINDOW_KMS`, read
 * as `create` reads it, or NULL for the display a window of the view's own takes at a console
 * (the first connected output at its preferred mode). The same output and Vulkan device are
 * chosen as `create` would choose; for `CADACLYSM_VIEW_KMS_GBM` one buffer is made and taken by
 * the display, then freed, so its modifier is the one `create` would get. False, with the
 * reason `create` would give, where it would be refused -- the display has another master (a
 * compositor), no connected output, no Vulkan device, the host's mode is not the connector's
 * -- and for a NULL or undersized `out`. Slow: it enumerates the Vulkan devices. While a KMS
 * view of this process is open, a probe that opens the display itself finds that view its
 * master and says so; `cadaclysm_view_kms_info` answers for it.
 *
 * The terminal library refuses it: "KMS displays need the wgpu view library".
 *
 * `window` must be NULL or point at a `CadaclysmViewWindow` of at least its `size` bytes,
 * `window->display` NULL or an `int`, an open DRM fd; `out` NULL or a `CadaclysmViewKmsInfo`
 * of at least `out->size` bytes.
 */
bool cadaclysm_view_kms_probe(const struct CadaclysmViewWindow *window,
                              struct CadaclysmViewKmsInfo *out);

/**
 * How the view snaps from now on: the `CADACLYSM_VIEW_SNAP_*` kinds a snap may land on (0
 * switches snapping off, as a new view starts), how far from the cursor it reaches
 * (`aperture_px` points, 0 for the default 10, otherwise clamped to 2-32, times the screen
 * density), and whether the view draws the marker at the last snap (`marker` 1). Turning
 * snapping or the marker off hides the marker shown.
 *
 * False, changing nothing, for a NULL or undersized `settings`, `kinds` with bits past
 * `CADACLYSM_VIEW_SNAP_ALL`, an `aperture_px` that is negative or not finite, and a `marker`
 * other than 0 or 1.
 *
 * The terminal library refuses it: "snapping needs the wgpu view library".
 *
 * `view` must be NULL or a live view; `settings` NULL or a `CadaclysmViewSnapSettings` of
 * at least `settings->size` bytes.
 */
bool cadaclysm_view_set_snap(struct CadaclysmView *view,
                             const struct CadaclysmViewSnapSettings *settings);

/**
 * Asks for the snap under pixel (`x`, `y`) of `viewport`, in physical pixels from its own top
 * left, as `cadaclysm_view_request_pick_in` asks for a pick. The answer comes on a later call
 * to `cadaclysm_view_snap_result`, after a draw; `cadaclysm_view_needs_draw` is true until it
 * has landed. A new request replaces one still pending; a device loss drops it.
 *
 * A view fed `cadaclysm_view_input`, or in its own window, also asks snaps itself once
 * snapping is on: under a mouse hovering with no button down, and under each click (the
 * answer's `clicks` 1 or 2). `snap_result` answers the latest; a hover's never replaces a
 * click's not read yet.
 *
 * The terminal library refuses it: "snapping needs the wgpu view library".
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_request_snap_in(struct CadaclysmView *view,
                                    uint32_t viewport,
                                    uint32_t x,
                                    uint32_t y);

/**
 * The answer to the last snap asked -- by `cadaclysm_view_request_snap_in`, or by the mouse
 * over a view in its own window or one fed `cadaclysm_view_input` -- into `out`, once it has
 * landed (a draw lands it). `kind` 0 where nothing in the kinds set lies within the aperture,
 * or snapping is off. False, with "no snap result", while none has landed; each answer is
 * read once. Still answers once the view's window is closed, as `cadaclysm_view_pick_result`
 * does.
 *
 * 1.30: `label`, `locked`/`locked_angle` and `guides`/`guide_count` for a struct of 232 bytes;
 * with the angle lock (`cadaclysm_view_set_snap_base`) a snap that lands on no point kind
 * answers `PLANE` with `locked` 1; `kind` 0 leaves `label` empty.
 *
 * The terminal library refuses it: "snapping needs the wgpu view library".
 *
 * `view` must be NULL or a live view; `out` NULL or a `CadaclysmViewSnap` of at least
 * `out->size` bytes.
 */
bool cadaclysm_view_snap_result(struct CadaclysmView *view, struct CadaclysmViewSnap *out);

/**
 * Hides the snap marker and drops any snap asked and not yet answered, or answered and not
 * yet read. The next snap shows the marker again.
 *
 * The terminal library refuses it: "snapping needs the wgpu view library".
 *
 * `view` must be NULL or a live view.
 */
void cadaclysm_view_clear_snap(struct CadaclysmView *view);

/**
 * A work plane for `CADACLYSM_VIEW_SNAP_GRID` and `_PLANE` snaps in place of the viewport's
 * grid plane: its `origin`, its `x_axis` and its `normal`, three doubles each in world
 * coordinates (the axes need not be unit; the x axis is made square to the normal), and its
 * grid's `step`, 0 for the drawn grid's.
 *
 * False, changing nothing, for a NULL array, a value that is not finite, a negative `step`,
 * and an `x_axis` or `normal` of no length, or the two parallel.
 *
 * The terminal library refuses it: "snapping needs the wgpu view library".
 *
 * `view` must be NULL or a live view; `origin`, `x_axis` and `normal` NULL or three doubles
 * each.
 */
bool cadaclysm_view_set_work_plane(struct CadaclysmView *view,
                                   const double *origin,
                                   const double *x_axis,
                                   const double *normal,
                                   double step);

/**
 * Goes back to the viewport's grid plane for `CADACLYSM_VIEW_SNAP_GRID` and `_PLANE` snaps.
 *
 * The terminal library refuses it: "snapping needs the wgpu view library".
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_clear_work_plane(struct CadaclysmView *view);

/**
 * Points item `item` snaps to as `CADACLYSM_VIEW_SNAP_POINT`, in the coordinates it was
 * shown in (`count` points, three floats each), moving with its node 0, labelled `label`
 * (UTF-8, at most 31 bytes; NULL or an empty label answers "point"). A count of 0 clears them.
 * False for an unknown item, with no error. Text, glyph, image and machining items are
 * refused, as are a label past 31 bytes or not UTF-8, a value that is not finite, and a NULL
 * `xyz` with a nonzero count. The points go with the item's removal. The terminal and render
 * view libraries refuse it: snapping needs the wgpu view library (the render view library
 * names an unknown item first). (1.30)
 *
 * `view` must be NULL or a live view; `xyz` NULL (with `count` 0) or `count * 3` floats;
 * `label` NULL or zero-terminated.
 */
bool cadaclysm_view_set_snap_points(struct CadaclysmView *view,
                                    uint32_t item,
                                    const float *xyz,
                                    size_t count,
                                    const char *label);

/**
 * The angle lock: snaps that land on no point kind are turned about `xyz` (world) onto the
 * nearest multiple of `step`, in radians (0 < step <= π; 15° is 0.2618), in the work plane's
 * directions or the plane facing the eye; the answer is `PLANE` with `locked` 1. NULL clears
 * it (`step` then ignored). False, changing nothing, for a point that is not finite or a step out of
 * range. The terminal and render view libraries refuse it. (1.30)
 *
 * `view` must be NULL or a live view; `xyz` NULL or three floats.
 */
bool cadaclysm_view_set_snap_base(struct CadaclysmView *view,
                                  const float *xyz,
                                  float step);

/**
 * A 2D shape over the window, as one item: `shape->beziers` (a blacksmith profile's,
 * sixteen floats a curve) in pixels, y up, its origin at the anchor plus the offset --
 * closed loops filled even-odd, every loop stroked, as `has_fill` and `has_stroke` say.
 * Drawn after everything else over the whole window (once, whatever the viewports), in
 * `order`; never moved by the camera; kept where it is as the window resizes. A click on
 * its fill, or within a few pixels of its stroke, picks it (`CadaclysmViewPick.overlay`),
 * and nothing beneath it. `cadaclysm_view_move_overlay` moves it, `cadaclysm_view_remove`
 * takes it away, `cadaclysm_view_set_item_layer` puts it on a user layer. The item's id;
 * 0 on failure: no curves, a number not finite, a weight not positive, an unknown anchor,
 * with the reason.
 *
 * The terminal library: accepted with a difference -- it prints the shape as characters
 * over the picture: a cell whose centre is inside the fill a full block in the fill's
 * colour, a cell the stroke crosses a box-drawing line in the stroke's.
 *
 * `view` must be NULL or a live view; `shape` NULL or a `CadaclysmViewOverlay` of
 * `shape->size` bytes whose `beziers` holds `curve_count * 16` floats.
 */
uint32_t cadaclysm_view_show_overlay(struct CadaclysmView *view,
                                     const struct CadaclysmViewOverlay *shape);

/**
 * An image over the window, as one item: `image->rgba` copied in, drawn `extent` pixels
 * across and down (0: its own size) at `opacity`, its box hanging from the anchor as text's
 * does (its top-right corner at a top-right anchor), plus the offset. Drawn, picked, moved
 * and removed as `cadaclysm_view_show_overlay`'s shapes are. The item's id; 0 on failure: no
 * pixels, bytes that do not make the size, an extent not finite or negative, an unknown
 * anchor, with the reason.
 *
 * The terminal library: refuses (0, nothing shown), as it refuses `cadaclysm_view_show_image`.
 *
 * `view` must be NULL or a live view; `image` NULL or a `CadaclysmViewOverlayImage` of
 * `image->size` bytes whose `rgba` holds `width * height * 4` bytes.
 */
uint32_t cadaclysm_view_show_overlay_image(struct CadaclysmView *view,
                                           const struct CadaclysmViewOverlayImage *image);

/**
 * Overlay `item` -- a shape, an image or screen text -- hung from another anchor at another
 * offset (pixels inward, as `CadaclysmViewOverlay::offset`), its order kept. Cheap: a HUD
 * element may move every frame. False for an item that is no overlay, an unknown anchor or
 * an offset not finite.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_move_overlay(struct CadaclysmView *view,
                                 uint32_t item,
                                 uint32_t anchor,
                                 float x,
                                 float y);

/**
 * Fills `out` with what the view has drawn (1.25): `frames_drawn`, the frames drawn so far --
 * each frame drawn to its window or texture (an own window's pump, a host's
 * `cadaclysm_view_draw`) and each picture `cadaclysm_view_image` rendered; an offscreen view's
 * `cadaclysm_view_draw` renders nothing, so its frames are its images. A pump or draw that owes
 * or draws nothing does not count, so a still scene's count stays put. Then the last frame's
 * `last_frame_ms` (CPU), `last_gpu_ms` (the GPU's clock, the latest frame it has answered for,
 * read back without waiting; -1 where the device has no timestamp queries, on WebGL2, on a
 * host's device or before the first), `triangles` and `draw_calls`. `out->size` is left as the
 * caller set it. False for a NULL or undersized `out`.
 *
 * The terminal library: `frames_drawn` counts the pictures it rendered, `last_frame_ms` their
 * time, `triangles` those a picture showed; `last_gpu_ms` -1 and `draw_calls` 0.
 *
 * `view` must be NULL or a live view; `out` NULL or a `CadaclysmViewStats` of at least
 * `out->size` bytes.
 */
bool cadaclysm_view_stats(struct CadaclysmView *view, struct CadaclysmViewStats *out);

/**
 * Takes the oldest input event the view's own window handled and has not handed out yet
 * (1.26) into `out`: true with one, false with "no event" while the queue is empty -- as
 * `cadaclysm_view_pick_result` answers before its answer lands, never waiting. `out->size` is
 * left as the caller set it.
 *
 * An own window (and the console, and the terminal library's view) queues every input it
 * handles, in order, as well as handling it: a drag still orbits, Escape still closes, W
 * still flies -- the events report, they do not intercept. `CADACLYSM_VIEW_INPUT_EVENT_*`
 * names each kind:
 * - `POINTER_DOWN`, `_MOVE`, `_UP`: `x`, `y` in physical pixels (as
 *   `cadaclysm_view_input` takes them), `button`, `pointer`, `pointer_id`, `modifiers`.
 *   Consecutive moves of one pointer with the same modifiers are coalesced into the latest.
 *   Buttons past the middle are not reported, nor a touch the system cancels.
 * - `WHEEL`: `wheel_y` (a DOM `deltaY`: negative forward), at the pointer's `x`, `y`.
 * - `KEY_DOWN`, `KEY_UP`: `key`, the `KeyboardEvent.code` name ("KeyR", "Digit1", "Space",
 *   "Escape", "ArrowUp", "ShiftLeft", "F5"), `modifiers`, `repeat` -- every key, the ones the
 *   view binds (W, A, S, D, E, Q, Tab, Escape, ...) and the ones it does not, with Ctrl or
 *   not.
 * - `RESIZE`: `width`, `height`, the drawing area's new physical size.
 * - `PICK`: a pick a click (or double click) asked has landed: `pick`, the same answer
 *   `cadaclysm_view_pick_result` then gives -- both see it, so a host reads either. A host's
 *   own `cadaclysm_view_request_pick` is not queued. 1.30: `pick_segment` and
 *   `pick_distance_px` carry the pick's `segment` and `distance_px`; 1.36: `pick_has_t` and
 *   `pick_t` its `has_t` and `t`.
 * - `SNAP`: with snapping on, a snap the window's input asked has landed -- a hover's
 *   (`clicks` 0) or a click's: `snap`, as `cadaclysm_view_snap_result` gives it. A host's
 *   own `cadaclysm_view_request_snap_in` is not queued. 1.30: `snap` keeps its 1.22 layout
 *   (`size` 88); `snap_label`, `snap_locked`, `snap_locked_angle`, `snap_guide_count` and
 *   `snap_guides` carry the rest.
 * - `CLOSE`: the window closed (Escape, its close button, `cadaclysm_view_close`) -- the last
 *   event, with `camera` the camera it closed on, as `cadaclysm_view_run` reports it; the
 *   queue is still read after `cadaclysm_view_pump` answers `CADACLYSM_VIEW_CLOSED`.
 * - `TIMELINE` (1.27): the timeline's clock moved this frame -- it played, or the host
 *   sought, played or paused it -- at most one a drawn frame, with no fields beyond
 *   `time_ms`; the host reads `cadaclysm_view_timeline_time`.
 *
 * The queue holds 1024 events: past that, the oldest pointer move is dropped first, then
 * the oldest event of any kind; the next event read says how many went (`dropped`). A host
 * that blocks in `cadaclysm_view_run` and never reads keeps only the latest.
 *
 * A view in a host's window, and an offscreen view, queue nothing (`false` always): their
 * host has its window's events already, and what it forwards through `cadaclysm_view_input`
 * is its own. The terminal library queues the keys, clicks and wheel it reads (arrow keys
 * as keys, not the drags they make), a key's down and up together; its wheel is at the
 * picture's middle.
 *
 * `view` must be NULL or a live view (a closed one still answers); `out` NULL or a
 * `CadaclysmViewInputEvent` of at least `out->size` bytes.
 */
bool cadaclysm_view_next_event(struct CadaclysmView *view, struct CadaclysmViewInputEvent *out);

/**
 * Closes the view's own window as its close button does (1.26): hidden, a `CLOSE` event
 * queued, `cadaclysm_view_pump` answering `CADACLYSM_VIEW_CLOSED` and a `cadaclysm_view_run`
 * returning; the view stays live until `cadaclysm_view_destroy`. True, and nothing more, for
 * a window already closed. The terminal library: the live picture ends, as `q` ends it. The
 * console: as Escape. False for a view in a host's window or offscreen -- "only a view with a
 * window of its own is closed" -- and on a thread other than the own windows' one.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_close(struct CadaclysmView *view);

/**
 * How far a pick reaches for lines, points and glyphs, in points (times the screen density):
 * 0 restores the default, 4; others clamp to 1..32; negative or not finite is refused. The
 * terminal library keeps it, but its picks reach no wires. The render view library keeps it
 * too; its picks are face picks. (1.30)
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_pick_aperture(struct CadaclysmView *view, float aperture_pt);

/**
 * What lies in a rectangle of `viewport` (device pixels from its top left; a negative `w`
 * or `h` flips it), CPU only: with `crossing`, everything with a visible part inside, else
 * what lies wholly inside and is visible. Hidden things come only drawn x-ray or on top.
 * Text, images, overlays, viewport labels, machining stocks and isocurves are left out.
 * Answers how many there are, and writes at most `capacity` into `out` (NULL with 0 to
 * count), sorted by item, kind, index; 0 with the last error set on a refusal. (1.30)
 *
 * A NULL `out` with a nonzero `capacity`, a rectangle that is not finite, and an unknown
 * `viewport` are refused. The rectangle is clipped to the viewport: one wholly off it answers 0
 * with no error.
 *
 * Each hit's `kind` is a `CADACLYSM_VIEW_HIT_*`: a face (numbered as the pick numbers it), a
 * node of an item with no face ranges, a lines item's segment or a curves item's Bezier, a
 * kernel solid's or read scene's edge (its kernel edge index, as the pick's `segment`), or a
 * point's or glyph's index. An exact item shown with no mesh has no triangles, so its faces
 * are never in the answer (its edges are). On a lost device it answers 0 with no error: nothing
 * the screen shows is current there, as `cadaclysm_view_pick_result` and
 * `cadaclysm_view_snap_result` answer nothing. The render view library refuses it.
 *
 * `view` must be NULL or a live view; `out` NULL or `capacity` `CadaclysmViewRectHit`s.
 */
size_t cadaclysm_view_pick_rect(struct CadaclysmView *view,
                                uint32_t viewport,
                                float x,
                                float y,
                                float w,
                                float h,
                                bool crossing,
                                struct CadaclysmViewRectHit *out,
                                size_t capacity);

/**
 * Sets clip-plane slot `slot` (0..CADACLYSM_VIEW_CLIP_PLANES-1) (1.31): what lies on the side
 * `plane->normal` points to is hidden, and where `cap`, the cut of every body is filled, hatched
 * where `hatch`; 1.32: where `outline`, the cut is drawn as a line. NULL clears the slot. A
 * point is drawn only where every set plane keeps it -- or, in a cutaway
 * (`cadaclysm_view_set_clip_mode`), hidden only where every plane hides it. These are the
 * view-wide planes: a viewport with planes of its own (`cadaclysm_view_set_viewport_clip_plane`)
 * draws with those instead. Clips the mesh and exact surfaces, the edges, curves, lines, points
 * and glyphs, the picks and the snaps; not the grid, text, images, overlays or the machining
 * stock. Kept across uploads, removes and surface switches. No upload. False, changing nothing,
 * with `cadaclysm_view_last_error` naming the call and the field, for a NULL view, a slot past
 * the last, a `size` below the 1.31 struct's, a point or normal not finite, a zero normal, a
 * colour component outside 0..1 (where read), a `cap_alpha` outside 0..1 or not finite (1.40), a hatch without a cap, an angle not finite, a
 * spacing negative or not finite, or a hatch or outline width negative, not finite or above
 * 100 points. A 96-byte (1.31) struct draws no outline. 1.40: `cap_alpha` below 1 makes the cap
 * translucent -- dithered, the cut body's inside showing through -- and 0 is opaque.
 *
 * The terminal library and render-view draw no clip planes: false for a plane, true for NULL.
 *
 * `view` must be NULL or a live view; `plane` NULL or a `CadaclysmViewClipPlane` of
 * `plane->size` bytes.
 */
bool cadaclysm_view_set_clip_plane(struct CadaclysmView *view,
                                   uint32_t slot,
                                   const struct CadaclysmViewClipPlane *plane);

/**
 * Clip-plane slot `slot` (1.31), as set but with the normal of unit length and a zero hatch
 * or outline width resolved to 1 (a zero spacing stays 0: automatic); `cap`, `hatch` and
 * `outline` 0 or 1, and the fields of a cap, hatch or outline that is off zero. Fills `out` up
 * to `out->size` bytes (a 96-byte struct gets no outline). False for a NULL view or `out`, a
 * `size` below the 1.31 struct's, a slot past the last, or an empty slot.
 *
 * `view` must be NULL or a live view; `out` NULL or a `CadaclysmViewClipPlane` of
 * `out->size` bytes.
 */
bool cadaclysm_view_clip_plane(const struct CadaclysmView *view,
                               uint32_t slot,
                               struct CadaclysmViewClipPlane *out);

/**
 * How the view-wide planes combine (1.32): `CADACLYSM_VIEW_CLIP_INTERSECTION` (the default:
 * drawn where every plane keeps) or `CADACLYSM_VIEW_CLIP_CUTAWAY` (hidden only where every
 * plane hides: two planes cut a quarter away). Kept as the planes are. False, changing
 * nothing, for a NULL view or any other mode (INHERIT is a viewport's).
 *
 * The terminal library and render-view: true for INTERSECTION, false for CUTAWAY.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_clip_mode(struct CadaclysmView *view, uint32_t mode);

/**
 * The view-wide planes' mode (1.32); `CADACLYSM_VIEW_CLIP_INTERSECTION` for a NULL view.
 *
 * `view` must be NULL or a live view.
 */
uint32_t cadaclysm_view_clip_mode(const struct CadaclysmView *view);

/**
 * Sets slot `slot` of viewport `viewport`'s own clip set (1.32), as
 * `cadaclysm_view_set_clip_plane` sets the view-wide one, in that viewport only: the first
 * gives the viewport a set of its own (every other slot empty, mode intersection), which it
 * then draws, picks and snaps with instead of the view-wide set. With no viewports set,
 * viewport 0 is the window. Kept while the viewport index exists: `cadaclysm_view_set_viewports`
 * with fewer drops the sets past the last; NULL viewports keep viewport 0's. False, changing
 * nothing, for what `cadaclysm_view_set_clip_plane` refuses, a viewport past the last ("no
 * viewport 3 (there are 2)") or past CADACLYSM_VIEW_CLIP_VIEWPORTS - 1.
 *
 * The terminal library and render-view: false for a plane, true for NULL.
 *
 * `view` must be NULL or a live view; `plane` NULL or a `CadaclysmViewClipPlane` of
 * `plane->size` bytes.
 */
bool cadaclysm_view_set_viewport_clip_plane(struct CadaclysmView *view,
                                            uint32_t viewport,
                                            uint32_t slot,
                                            const struct CadaclysmViewClipPlane *plane);

/**
 * Slot `slot` of viewport `viewport`'s own clip set (1.32), as `cadaclysm_view_clip_plane`
 * answers the view-wide one. False also where the viewport has no set of its own (it draws
 * with the view-wide planes: read those) or is past the last.
 *
 * `view` must be NULL or a live view; `out` NULL or a `CadaclysmViewClipPlane` of
 * `out->size` bytes.
 */
bool cadaclysm_view_viewport_clip_plane(const struct CadaclysmView *view,
                                        uint32_t viewport,
                                        uint32_t slot,
                                        struct CadaclysmViewClipPlane *out);

/**
 * Viewport `viewport`'s clip mode (1.32): INTERSECTION or CUTAWAY sets its own set's mode,
 * giving it a set of its own if it had none (with no planes: that viewport is then not
 * clipped while the others are); `CADACLYSM_VIEW_CLIP_INHERIT` drops its set, back to the
 * view-wide one (true for any viewport below CADACLYSM_VIEW_CLIP_VIEWPORTS, set or not). False,
 * changing nothing, for a NULL view, another mode, or a viewport as
 * `cadaclysm_view_set_viewport_clip_plane` refuses one.
 *
 * The terminal library and render-view: true for INHERIT and INTERSECTION, false for CUTAWAY.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_viewport_clip_mode(struct CadaclysmView *view,
                                           uint32_t viewport,
                                           uint32_t mode);

/**
 * Viewport `viewport`'s clip mode (1.32): its own set's, or `CADACLYSM_VIEW_CLIP_INHERIT`
 * where it has none (and for a NULL view or a viewport past the last).
 *
 * `view` must be NULL or a live view.
 */
uint32_t cadaclysm_view_viewport_clip_mode(const struct CadaclysmView *view, uint32_t viewport);

/**
 * Draws the PMI of `item`, a scene shown by `cadaclysm_view_show`: every PMI item's
 * presentation polylines (`cadaclysm_pmi_polyline`) as one line item in `rgb` (NULL: a
 * drafting blue), drawn on top of the parts, and every item's callout
 * (`cadaclysm_pmi_callout`) but drawn presentation's (`CADACLYSM_PMI_GRAPHICAL`, whose
 * callout is its name) as a label: at the item's first polyline's first point, or -- for
 * an item the file does not draw -- at the area centre of the faces it targets (else the middle
 * of its edges, else its body's centre). An item tied to nothing and drawn by nothing has no
 * label. In the document's coordinates, as the scene was shown: a placement set on the scene
 * item afterwards (`cadaclysm_view_set_placement`) does not move its PMI. Labels draw the
 * GD&T symbols a callout is written with even where the font lacks them.
 *
 * Showing it again replaces what was drawn (a new colour). The number of PMI items the scene
 * has (0 for a file with none, where nothing is drawn); `CADACLYSM_VIEW_PMI_NONE` on failure --
 * `item` not a shown scene, a colour not finite, a reader older than PMI -- with the reason.
 *
 * `view` must be NULL or a live view; `rgb` NULL or three floats.
 */
uint32_t cadaclysm_view_show_pmi(struct CadaclysmView *view, uint32_t item, const float *rgb);

/**
 * Takes away the PMI `cadaclysm_view_show_pmi` drew for scene `item`, and its highlight. False
 * where none is drawn for it. Removing the scene item (`cadaclysm_view_remove`) does this too.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_hide_pmi(struct CadaclysmView *view, uint32_t item);

/**
 * The PMI item a pick landed on: `picked` and `segment` are a `CadaclysmViewPick`'s `item` and
 * `segment`. A segment of a scene's PMI lines, its label, or what lights it
 * (`cadaclysm_view_set_pmi_highlight`) each name that PMI item: its index (as the reader's
 * `cadaclysm_pmi_*` calls number it) is returned and the scene item is written to `scene`.
 * `CADACLYSM_VIEW_PMI_NONE`, with `*scene` 0, for anything else -- not an error, so no reason
 * is set.
 *
 * `view` must be NULL or a live view; `scene` NULL or a writable `uint32_t`.
 */
uint32_t cadaclysm_view_pmi_at(const struct CadaclysmView *view,
                               uint32_t picked,
                               uint32_t segment,
                               uint32_t *scene);

/**
 * Lights PMI item `pmi` of scene `item` (whose PMI `cadaclysm_view_show_pmi` drew) in `rgb`
 * (NULL: orange): the faces and edges it targets, drawn over the part -- the faces as their
 * triangles, through whatever is in front of them; the edges on top -- and its own polylines
 * and label. One item of a scene is lit at a time: this replaces the last.
 * `CADACLYSM_VIEW_PMI_NONE` clears it. Targets a reader cannot place are left unlit: a face
 * of a part with no B-rep behind its triangles, an edge where the reader does not tie its
 * edge polylines to edges (`cadaclysm_node_edge_ids`), a body (it lights nothing). False
 * where no PMI is drawn for `item`, `pmi` is past the last, or a colour is not finite.
 *
 * `view` must be NULL or a live view; `rgb` NULL or three floats.
 */
bool cadaclysm_view_set_pmi_highlight(struct CadaclysmView *view,
                                      uint32_t item,
                                      uint32_t pmi,
                                      const float *rgb);

/**
 * One camera's picture, drawn offscreen (1.34): `camera` (any `CADACLYSM_VIEW_CAMERA_*` kind,
 * read as `cadaclysm_view_set_viewport_camera` reads it; an orbit camera takes the view's up
 * axis) over the whole `width` x `height` picture, as one viewport of that size would draw it
 * -- the items on the user layers `layer_mask` takes (bit n for layer n; 0 is every layer, as
 * a viewport's), the view's surfaces, lighting, x-ray, occlusion and colours -- with no grid,
 * no snap marker, no overlays, no text on the screen and no viewport labels, cleared to
 * `background` (three floats, 0..1; NULL: the view's own). Writes `width * height * 4` bytes,
 * RGBA8, rows from the top. Synchronous: it waits for the GPU. The items shown since the
 * last frame are uploaded first.
 *
 * Not a frame: no viewport, camera or size of the view changes, no frame is counted
 * (`cadaclysm_view_stats`), nothing owed to the screen is cleared. The picture's size is
 * its own, not the view's. False for a `width` or `height` outside 1 to the device's
 * largest drawing size, a camera refused as `cadaclysm_view_set_viewport_camera` refuses it,
 * a background not finite, `capacity` too small (the reason says how many bytes are
 * needed), `rgba` NULL, or a lost device. The terminal and render view libraries refuse
 * it: they draw only their own camera. The web View's `image` is the same picture.
 *
 * `view` must be NULL or a live view; `camera` NULL or a struct of `camera->size` bytes;
 * `background` NULL or three readable floats; `rgba` NULL or `capacity` writable bytes.
 */
bool cadaclysm_view_image_of(struct CadaclysmView *view,
                             const struct CadaclysmViewViewportCamera *camera,
                             uint32_t width,
                             uint32_t height,
                             uint32_t layer_mask,
                             const float *background,
                             uint8_t *rgba,
                             size_t capacity);

/**
 * Item `source`'s triangles drawn at each of `count` placements as one new item: one
 * tessellation on the GPU however many instances draw it (and however many sets are made from
 * one source), each instance 60 bytes more. `placements` is 16 doubles an instance,
 * column-major, world from the source's own coordinates (the source's placement is not
 * applied: the identity draws an instance where the source was shown), an affine map with an
 * invertible linear part. `rgb` NULL, or three floats an instance: its own colour, a negative
 * first component for none (the item's colour, `cadaclysm_view_set_colour`, else the source's
 * own). The source's material and opacity are the instances' (`cadaclysm_view_set_look`).
 *
 * The item is an item: removed, hidden, put on a layer, placed (on top of every instance's own
 * placement), coloured and framed as any; picked, it answers its id, the instance hit as
 * `node` and the source's face as `face`. It draws triangles only -- not the source's edges,
 * curves or points, nor its exact surfaces -- cut by the clip planes with no cap. The source
 * stays shown: hide or remove it if only the instances should draw.
 *
 * The item's id; 0 where the view library draws no instances (the terminal and the render
 * view library), `source` is not shown or has no triangles (an overlay, an image, a text,
 * points, a stock or an instanced item), a placement is not finite or not invertible.
 *
 * `view` must be NULL or a live view; `placements` NULL or `16 * count` doubles; `rgb` NULL or
 * `3 * count` floats.
 */
uint32_t cadaclysm_view_show_instances(struct CadaclysmView *view,
                                       uint32_t source,
                                       const double *placements,
                                       uint32_t count,
                                       const float *rgb);

/**
 * Instanced item `item`'s placements and colours replaced, as `cadaclysm_view_show_instances`
 * takes them: the mesh kept, only the instances written. False where the item is not shown or
 * is not an instanced item, or a placement does not fit.
 *
 * `view` must be NULL or a live view; `placements` NULL or `16 * count` doubles; `rgb` NULL or
 * `3 * count` floats.
 */
bool cadaclysm_view_set_instances(struct CadaclysmView *view,
                                  uint32_t item,
                                  const double *placements,
                                  uint32_t count,
                                  const float *rgb);

/**
 * How many instances item `item` draws; -1 where it is not an instanced item (or not shown).
 *
 * `view` must be NULL or a live view.
 */
int64_t cadaclysm_view_instance_count(const struct CadaclysmView *view, uint32_t item);

/**
 * Item `item` shaded in `material` (`CADACLYSM_VIEW_MATERIAL_*`, as
 * `cadaclysm_view_show_solid_faces` takes one) at `opacity` (0..1): any shaded item -- a mesh
 * (`cadaclysm_view_show_mesh`, which takes no material of its own), a scene, a solid, an
 * instanced item. The opacity scales the alphas the item was shown with, whatever opacity it
 * had before. Uploads again, as a show does. False where the item is not shown, is an overlay,
 * an image, a text or points (not shaded), `material` is not one of the seven, `opacity` is
 * not in 0..1, or the view library does not shade it (the render view library refuses all but
 * the default material at full opacity).
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_look(struct CadaclysmView *view,
                             uint32_t item,
                             uint32_t material,
                             float opacity);

/**
 * `decal` laid on item `target`'s faces as a new item: its image a base-colour texture, by its
 * alpha, in the target's material -- printed over the faces (`CADACLYSM_VIEW_DECAL_OVERLAY`,
 * clipped to its rectangle and lifted a hair off them) or in place of the target's triangles
 * it covers (`_REPLACE`: the image repeating, a texel under half alpha a hole). The projection
 * is in the target's own coordinates; the decal takes the target's placement and follows it,
 * its visibility and its layer, and goes when the target goes. Built once from the target's
 * triangles as they are. Picked, it answers its own id, across its holes too.
 *
 * The decal's id; 0 where the view library draws no decals (the terminal and the render view
 * library), `target` is not shown or has no surface (an overlay, an image, a text, points, a
 * stock, an instanced item or a decal), the struct is NULL or short, the image is empty, the
 * projection or mode is not one of the constants, a size or axis does not make a rectangle in a
 * frame, `faces` is given for a target with no faces, or nothing of the target is under the
 * rectangle facing it.
 *
 * `view` must be NULL or a live view; `decal` NULL or a `CadaclysmViewDecal` whose arrays hold
 * the counts it gives.
 */
uint32_t cadaclysm_view_show_decal(struct CadaclysmView *view,
                                   uint32_t target,
                                   const struct CadaclysmViewDecal *decal);

/**
 * Draw item `item`'s triangles through a compiled material, in place of its own colour and
 * finish: `wgsl` and `reflection` as shadewire writes them for the WGSL target (the reflection
 * JSON's `contract`, version 1, is read: another version, a model the View does not light --
 * it lights `open_pbr_surface` and `gltf_pbr` -- or a host function it does not provide is
 * refused by name), `values` NULL or a JSON object of uniform names to a number or an array of
 * numbers (`{"radius": 0.3, "base_color": [0.8, 0.1, 0.05]}`). `wgsl` NULL draws the item as
 * before. Textures are given after, one call each (`cadaclysm_view_set_material_texture`);
 * until then they sample white.
 *
 * The material's opacity (its coverage) times the item's own is a hashed alpha test: a
 * perforated or cut-out material drops what it does not cover, and the pick falls through
 * there; still frames average it (`cadaclysm_view_set_samples`). A mesh shown with texture
 * coordinates gives them to the material; any other item's are a box mapping of its own
 * coordinates. `values` may also hold `"texcoord_scale"`, one or two numbers the coordinates are
 * multiplied by (a scene in millimetres tiles a texture every 100 mm at 0.01; not a uniform,
 * unless the material has one of that name; moved later with `cadaclysm_view_set_material_value`).
 * An instanced item's instances all draw it. Not drawn by the material: per-node
 * colours and hiding inside the item, x-ray, on-top, exact surfaces (their tessellation draws
 * it); its edges and curves draw as before.
 *
 * False where the item is not shown or has no triangles, the reflection or a value does not
 * fit, the device refuses the shader, or the view library draws no compiled materials (the
 * terminal and the render view library refuse by name); the item draws as before then.
 *
 * `view` must be NULL or a live view; each string NULL or NUL-terminated.
 */
bool cadaclysm_view_set_material(struct CadaclysmView *view,
                                 uint32_t item,
                                 const char *wgsl,
                                 const char *reflection,
                                 const char *values);

/**
 * One uniform of item `item`'s material set to `count` floats (as many as its type has: 1 for
 * a float, an integer or a boolean, 3 for a colour3): the material's pipeline kept, only its
 * block written -- what a slider drives. False where the item has no material, or the material
 * has no uniform `name` (the error names those it has) or takes another count.
 *
 * `view` must be NULL or a live view; `name` NUL-terminated; `value` `count` floats.
 */
bool cadaclysm_view_set_material_value(struct CadaclysmView *view,
                                       uint32_t item,
                                       const char *name,
                                       const float *value,
                                       uint32_t count);

/**
 * One texture of item `item`'s material given an encoded image (PNG, JPEG, WebP or KTX2,
 * `len` bytes), by the reflection's `file` for it or its index written as a number (`"0"`):
 * replacing an image given it before. Bound as stored (the material converts its colour space),
 * mipmapped, at most 4096 texels a side. The same bytes given to many items (or materials) are
 * decoded and uploaded once and shared. False where the item has no material, the material has
 * no such texture, or the image does not decode: the material is kept as it was.
 *
 * `view` must be NULL or a live view; `name` NUL-terminated; `bytes` `len` bytes.
 */
bool cadaclysm_view_set_material_texture(struct CadaclysmView *view,
                                         uint32_t item,
                                         const char *name,
                                         const uint8_t *bytes,
                                         size_t len);

/**
 * How many frames a resting view and an image average (at most 256): each frame draws its own
 * hashed alpha threshold and, past the first, its own sub-pixel offset, so translucency
 * converges to the exact blend and the edges are anti-aliased. 0 (the default): 16 where
 * something is translucent (a part, a cap, a material's coverage), one where nothing is. While
 * the view moves every frame is the first: a grain that rides on the surfaces. False above
 * 256, or where the view library draws no averaged stills (the terminal and the render view
 * library).
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_samples(struct CadaclysmView *view, uint32_t samples);

/**
 * The frames set by `cadaclysm_view_set_samples` (0: automatic); 0 for a NULL view.
 *
 * `view` must be NULL or a live view.
 */
uint32_t cadaclysm_view_samples(const struct CadaclysmView *view);

/**
 * Draws item `item`'s lines `width` points wide (1.42) -- a lines item's segments
 * (`cadaclysm_view_show_lines`), a curves item's curves (`_show_curves`, `_show_nurbs`,
 * `_show_profiles`) -- times the screen's pixel ratio, as a points item's size is, and never
 * thinner than the view's own lines; 0 is the default, 1. Wider than a point, a lines item's
 * segments are drawn with round caps, so a polyline's joints and a densely sampled curve draw
 * as one stroke, a curves item's pieces join along the curve, and a pick reaches anywhere the
 * line draws. Kept across uploads, removes of other items,
 * `cadaclysm_view_set_lines` and `_set_curves`, and surface switches; the same width again
 * changes nothing. The terminal accepts any width and draws every line one cell wide. The
 * render view library accepts 0 and 1 and refuses a wider line: it draws one width yet.
 * False, with the reason, where `width` is negative, not finite or past 64, the item is not
 * shown, is an overlay, or is not a lines or curves item (a solid, a mesh, points, text).
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_line_width(struct CadaclysmView *view, uint32_t item, float width);

/**
 * Creates a view on a host's own GPU device and queues (1.43), `width` x `height` (the size
 * its own picture, `cadaclysm_view_image`, and its picks have): an XR host's, drawing its eyes
 * with `cadaclysm_view_draw_into_native`. NULL with the reason otherwise.
 *
 * `device` is the host's device as compushady's `Device::export_native` gives it (a
 * `CadaclysmViewNativeDevice` is compushady's `NativeDevice`, field for field), or filled by
 * hand from a device the host made: D3D12, Vulkan or Metal. The view draws through compushady
 * on it, sharing its queues under `device->queue_lock`, which the host holds around its own
 * queue calls: what the view submits in a call runs before what the host submits after it,
 * so the host draws over or presents a texture the view drew with no wait of its own. The
 * host keeps the device alive until `cadaclysm_view_destroy`.
 *
 * `options` as `cadaclysm_view_create` reads them (`y_up`, `surfaces`), `backend` aside: the
 * device decides. Needs a library built with compushady (cadaclysm-view-capi's `compushady`
 * feature; `scripts/sdk-from-master.py` builds one): elsewhere refused, naming the call.
 *
 * `device` must be NULL or point at a `CadaclysmViewNativeDevice`; `options` NULL or a
 * `CadaclysmViewOptions`.
 */
struct CadaclysmView *cadaclysm_view_create_on_native(const struct CadaclysmViewNativeDevice *device,
                                                      uint32_t width,
                                                      uint32_t height,
                                                      const struct CadaclysmViewOptions *options);

/**
 * Draws a host's frame (1.43): each of the `count` shots -- one eye -- into its rect of its
 * layer of the host's `colour` texture, and its depth into `depth`'s, through its own fixed
 * camera. The shots on one layer share one clear (the background) and one depth. Two shots on
 * layers 0 and 1 of one texture (and one depth), at one rect and background, draw in one
 * two-view pass where the device has multiview and `cadaclysm_view_set_multiview` leaves it
 * on (`cadaclysm_view_stereo_frames` counts those frames), else one eye after the other.
 * Synchronous: submitted on the host's queue before it returns; the textures are left in
 * their `state`. Not a frame of the view's own: `cadaclysm_view_image` and the picks keep
 * the view's own camera.
 *
 * The view adopts each texture the first time it sees it and keeps it -- an OpenXR
 * swapchain's few images, each its own -- until 16 others have been seen since, or the view
 * is destroyed; a host that frees a texture it gave keeps it alive until then, or passes no
 * texture it will free (copying into the swapchain from its own, as Mindesk does).
 *
 * False, drawing nothing, with `cadaclysm_view_last_error` naming the call: a view not made by
 * `cadaclysm_view_create_on_native`; no shots or a `size` below the 1.43 struct's or mixed;
 * a texture of another version, an unknown state or format, a layer past its layers, a rect
 * outside it, a depth not `D32_FLOAT` or of another size, a matrix not finite; shots on one
 * layer with differing backgrounds or depths; and whatever the device refuses.
 *
 * `view` must be NULL or a live view; `shots` NULL or `count` structs of `shots[0].size`
 * bytes each, whose textures are the device's and alive.
 */
bool cadaclysm_view_draw_into_native(struct CadaclysmView *view,
                                     const struct CadaclysmViewTargetShot *shots,
                                     uint32_t count);

/**
 * Whether a host's two eyes may be drawn in one two-view pass (1.43,
 * `cadaclysm_view_draw_into_native`); on by default. Off, they are drawn an eye at a time, as
 * on a device without multiview -- to compare. True where set; every view takes it, and only
 * a native one draws two eyes. False for a NULL view.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_set_multiview(struct CadaclysmView *view, bool on);

/**
 * How many frames `cadaclysm_view_draw_into_native` drew both eyes of in one two-view pass
 * (1.43): a host checks multiview is in use. 0 for a NULL view and on a view that draws no
 * native frames.
 *
 * `view` must be NULL or a live view.
 */
uint64_t cadaclysm_view_stereo_frames(const struct CadaclysmView *view);

/**
 * Shows a model the host built (1.43): `parts->node_count` parts, each a node, its triangles
 * and edges in world coordinates -- one item. The item id, 0 with the reason otherwise.
 *
 * The triangles (`indices`, three a triangle) each belong to the node `triangle_nodes` gives
 * (NULL: node 0) and, where `face_triangles` is given, to the face its run covers: faces are
 * numbered in order, so a pick names them and `cadaclysm_view_set_face_colours` and
 * `_set_hidden_faces` take them. Each vertex draws in its `colours` (NULL: its node's
 * colour, `node_colours`, else a light grey) and its `normals` (NULL: smooth normals from the
 * triangles). The edges are polylines -- `edge_polylines[i]` points of `edge_points` each, in
 * turn, of node `edge_nodes[i]` (NULL: node 0) -- drawn on `CADACLYSM_VIEW_LAYER_EDGES` and
 * snapped to as edges. `node_parents` (NULL: every node a root) is the tree the node calls
 * that take a subtree follow; `node_transforms` (NULL: the identity) each node's rest pose,
 * which `cadaclysm_view_set_node_transforms` replaces.
 *
 * The node calls take its nodes as a read scene's: `cadaclysm_view_set_node_visible`,
 * `_set_node_color`, `_set_node_highlight(s)`, `_set_hidden_nodes`, `_set_node_ghosts`,
 * `_set_node_transforms`, `_frame_node`. Copied in before the call returns.
 *
 * Refused, naming the call: a NULL `parts` or one below the 1.43 struct's size; no node; an
 * array NULL that its count says is there; an index past the vertices; a count that is not
 * whole triangles; a node past `node_count`; face counts that do not add up to the triangles;
 * a polyline of fewer than two points, or counts that do not add up to `edge_point_count`; a
 * parent past the nodes or the node itself; a value not finite.
 *
 * `view` must be NULL or a live view; `parts` NULL or a `CadaclysmViewParts` of `parts->size`
 * bytes, its arrays as long as its counts say.
 */
uint32_t cadaclysm_view_show_parts(struct CadaclysmView *view,
                                   const struct CadaclysmViewParts *parts);

/**
 * Tints exactly the nodes `nodes` of `item` (1.43) -- each node, not its subtree -- toward
 * `rgba`'s RGB by its alpha, the strength (0 leaves the colour, 1 is the tint; each clamped
 * into 0..1), over whatever colour it draws in; `rgba` NULL clears their tint. The other
 * nodes' tints stay: a host changing a selection sends only the nodes whose tint changes, so a
 * hover moving from part to part rewrites two parts, not the model. `cadaclysm_view_set_node_highlight`
 * for one node and its subtree. False, changing nothing, with the reason, where the item is
 * not shown or is an overlay, a node is past its nodes, `nodes` is NULL with a count, or a
 * component is not finite.
 *
 * `view` must be NULL or a live view; `nodes` NULL or `count` words; `rgba` NULL or four floats.
 */
bool cadaclysm_view_set_node_highlights(struct CadaclysmView *view,
                                        uint32_t item,
                                        const uint32_t *nodes,
                                        uint32_t count,
                                        const float *rgba);

/**
 * Hides exactly the nodes `nodes` of `item`, each with its subtree, and shows every other
 * (1.43): every node switch the item has replaced at once -- `cadaclysm_view_set_node_visible`'s
 * one node at a time, and for a read scene the file's own hidden nodes too. `nodes` NULL with
 * `count` 0 shows them all. A hidden node draws nothing and is not picked. False, changing
 * nothing, with the reason, where the item is not shown or is an overlay, a node is past its
 * nodes, or `nodes` is NULL with a count.
 *
 * `view` must be NULL or a live view; `nodes` NULL or `count` words.
 */
bool cadaclysm_view_set_hidden_nodes(struct CadaclysmView *view,
                                     uint32_t item,
                                     const uint32_t *nodes,
                                     uint32_t count);

/**
 * Hides exactly the faces `faces` of `item` and shows every other (1.43): faces as a pick
 * numbers them -- `cadaclysm_view_show_parts`' `face_triangles`, a solid's faces. NULL with
 * `count` 0 shows them all. Written in place into the uploaded triangles, so a hover or a
 * selection hiding faces costs no upload; a hidden face draws nothing and is not picked or
 * snapped to. The item's edges stay drawn (an edge's faces are not known). Kept across
 * uploads, as face colours are. With levels of detail, an item holding a hidden face draws
 * whole. The terminal library accepts it and draws every face. False, changing nothing, with
 * the reason, where the item is not shown or is an overlay, a face is past its faces, or
 * `faces` is NULL with a count.
 *
 * `view` must be NULL or a live view; `faces` NULL or `count` words.
 */
bool cadaclysm_view_set_hidden_faces(struct CadaclysmView *view,
                                     uint32_t item,
                                     const uint32_t *faces,
                                     uint32_t count);

/**
 * Where the levels of detail stand (1.43, `cadaclysm_view_set_lod`): whether a build is owed
 * or running, whether the last upload's levels are in use, and how many parts they cover --
 * a host shows "levels: N parts" or waits for them. `out->size` is left as the caller set it.
 * False for a NULL view, a NULL `out` or one below the 1.43 struct's size.
 *
 * `view` must be NULL or a live view; `out` NULL or a `CadaclysmViewLodStatus` of `out->size`
 * bytes.
 */
bool cadaclysm_view_lod_status(const struct CadaclysmView *view,
                               struct CadaclysmViewLodStatus *out);

/**
 * A finite-element mesh shown as one mesh item: the outer faces of `mesh`'s elements -- a
 * triangle's or quadrilateral's face always, a volume element's faces where no other element
 * shares them -- as flat facets, each corner in the colour its node's value (`values`) or its
 * element's value (`element_values`, each element's faces in one colour) takes on `ramp`
 * from `range[0]` to `range[1]` (equal: the finite values' own range); a value past the range
 * clamped to its end, a NaN grey; neither array: the mesh in the default colour. With
 * `edges`, each outer face's own edges (not a quadrilateral's diagonal) as the item's edges,
 * on the edges layer. Colours interpolate in RGB across a facet, as `MeshVS`'s nodal colours
 * do. Picked, recoloured, placed, x-rayed and removed as a `cadaclysm_view_show_mesh` item.
 * Where `range_out` is not NULL, the two values the ramp ran between are written there, for a
 * colour scale to match (`cadaclysm_view_show_colour_scale`). With `displacements`, the mesh is
 * drawn deformed (OCCT's `MeshVS_DeformedDataSource`): each node moved by its displacement
 * times `deform_scale` (0: the largest displacement a tenth of the nodes' bounding box
 * diagonal), the colours still the values'; to show the undeformed shape beside it, show the
 * mesh again without them. With `bands`, banded contours: the range cut into that many even
 * bands, each face split where a band ends and each piece flat in its band's middle colour (an
 * element's value: its band's colour). The item's id; 0 on failure: a NULL or undersized
 * struct, no nodes or elements, an unknown kind or ramp, more than 256 bands, a node number past the nodes, both value arrays, a
 * coordinate or displacement not finite, a negative or non-finite scale, a range not finite or
 * reversed, with the reason. Copied in.
 *
 * The terminal library: accepted, each triangle painted in its first corner's colour through
 * its palette (no blend across a facet: a fine mesh reads as bands of elements). The render view library
 * refuses it, as it refuses a mesh's vertex colours.
 *
 * `view` must be NULL or a live view; `mesh` NULL or a `CadaclysmViewFeMesh` of `mesh->size`
 * bytes whose arrays hold what its counts say (`displacements` three floats a node);
 * `range_out` NULL or two floats.
 */
uint32_t cadaclysm_view_show_fe_mesh(struct CadaclysmView *view,
                                     const struct CadaclysmViewFeMesh *mesh,
                                     float *range_out);

/**
 * Where `point` -- three floats, a pick's point (`CadaclysmViewPick.point` where `has_point`)
 * or any world point -- falls on finite-element item `item` (`cadaclysm_view_show_fe_mesh`;
 * OCCT's `MeshVS` node and element selection): the element whose drawn faces lie nearest it,
 * that element's node nearest it, the node where it is drawn (deformed and placed as the item
 * is), and the distance to the faces, written to `out` (`out->size` left as the caller set
 * it). False on failure: a NULL view, point or `out`, an `out` below the 1.45 size, an item
 * that is no finite-element mesh, a point not finite, with the reason.
 *
 * The terminal library answers it as this one does (its picks carry no point: pass one of
 * the host's); the render view library, which shows no finite-element meshes, refuses it.
 *
 * `view` must be NULL or a live view; `point` NULL or three floats; `out` NULL or a
 * `CadaclysmViewFePick` of `out->size` bytes.
 */
bool cadaclysm_view_fe_pick(const struct CadaclysmView *view,
                            uint32_t item,
                            const float *point,
                            struct CadaclysmViewFePick *out);

/**
 * A vector a point shown as one mesh item of arrows (OCCT's `MeshVS_VectorPrsBuilder`): from
 * each of `vectors->points` along its vector, `|v| * scale` long (`scale` 0: the longest arrow
 * a tenth of the points' bounding box diagonal), a solid shaft and cone head, each arrow in the
 * colour its magnitude takes on `ramp` over `range` (equal: the magnitudes' own) -- or every
 * arrow in `rgb` with `has_rgb`. A zero or NaN vector draws nothing. Picked, placed and removed
 * as a `cadaclysm_view_show_mesh` item. Where `range_out` is not NULL, the magnitudes' range the
 * ramp ran over is written there, for a colour scale. The item's id; 0 on failure: a NULL or
 * undersized struct, no points, no vector with a length, a point, colour or scale not finite or
 * a scale negative, an unknown ramp, a range not finite or reversed, with the reason. Copied in.
 *
 * The terminal library: accepted, through its palette. The render view library refuses it, as
 * it refuses a mesh's vertex colours.
 *
 * `view` must be NULL or a live view; `vectors` NULL or a `CadaclysmViewFeVectors` of
 * `vectors->size` bytes whose `points` and `vectors` hold `point_count * 3` floats each;
 * `range_out` NULL or two floats.
 */
uint32_t cadaclysm_view_show_fe_vectors(struct CadaclysmView *view,
                                        const struct CadaclysmViewFeVectors *vectors,
                                        float *range_out);

/**
 * The colour `value` takes on `ramp` (`CADACLYSM_VIEW_RAMP_*`) from `min`, the ramp's start,
 * to `max`, its end -- what `cadaclysm_view_show_fe_mesh` paints a node of that value --
 * written to `rgb` as three floats in 0..1. A value past the range is clamped to its end, a
 * NaN is grey (0.5, 0.5, 0.5), `min == max` takes the ramp's middle. False for an unknown
 * ramp, a range not finite or reversed, or a NULL `rgb`. Needs no view.
 *
 * `rgb` must be NULL or room for three floats.
 */
bool cadaclysm_view_ramp_colour(uint32_t ramp, float min, float max, float value, float *rgb);

/**
 * A colour scale over the window, as one overlay item: `scale->ramp`'s bar, `range[0]` at its
 * bottom and `range[1]` at its top, `labels` values beside it with a tick each, the `title`
 * over it, white on a dark translucent box hung from `anchor` plus `offset` -- drawn at the
 * screen's density, picked, moved (`cadaclysm_view_move_overlay`) and removed as an overlay
 * image. The item's id; 0 on failure: a NULL or undersized struct, an unknown ramp or anchor,
 * a range not finite or reversed, labels past 2 to 64, more than 256 bands, a size not
 * positive, a title that is not UTF-8, with the reason. With `bands`, the bar steps through
 * that many even bands, as a banded mesh's (`labels` 0: a value at each band's end).
 *
 * The terminal library and the render view library refuse it, as they refuse an overlay image.
 *
 * `view` must be NULL or a live view; `scale` NULL or a `CadaclysmViewColourScale` of
 * `scale->size` bytes whose `title` is NULL or NUL-terminated.
 */
uint32_t cadaclysm_view_show_colour_scale(struct CadaclysmView *view,
                                          const struct CadaclysmViewColourScale *scale);

/**
 * A view cube over the window (OCCT's `AIS_ViewCube`): a cube in the world's axes, each face
 * named (TOP, FRONT, RIGHT, ...), seen as viewport 0's camera sees the world and drawn again
 * whenever that camera turns -- `spec->side` pixels square (0: 96) hung from `spec->anchor`
 * plus `offset`. A pick over one of its faces answers the cube's id with `overlay` 1 and
 * `face` the `CADACLYSM_VIEW_CUBE_*` face (pass it to `cadaclysm_view_aim_cube_face`); a pick
 * beside the cube's faces goes through to what is under it. Moved
 * (`cadaclysm_view_move_overlay`), layered, hidden and removed as any overlay. The item's id;
 * 0 on failure: a NULL view or spec, a spec below the 1.45 size, an unknown anchor, a side
 * past 1024 or not finite and positive, with the reason.
 *
 * The terminal library and the render view library refuse it, as they refuse an overlay image.
 *
 * `view` must be NULL or a live view; `spec` NULL or a `CadaclysmViewOrientation` of
 * `spec->size` bytes.
 */
uint32_t cadaclysm_view_show_view_cube(struct CadaclysmView *view,
                                       const struct CadaclysmViewOrientation *spec);

/**
 * The world's axes over the window (OCCT's `AIS_Trihedron` as a corner widget): X red, Y green
 * and Z blue, each an arrow with its letter, seen as viewport 0's camera sees the world and
 * drawn again whenever it turns -- `spec->side` pixels square (0: 80) hung from `spec->anchor`
 * plus `offset`. A pick goes through it to what is under it. Moved, layered, hidden and removed
 * as any overlay. The item's id; 0 on failure, as `cadaclysm_view_show_view_cube`.
 *
 * The terminal library and the render view library refuse it, as they refuse an overlay image.
 *
 * `view` must be NULL or a live view; `spec` NULL or a `CadaclysmViewOrientation` of
 * `spec->size` bytes.
 */
uint32_t cadaclysm_view_show_trihedron(struct CadaclysmView *view,
                                       const struct CadaclysmViewOrientation *spec);

/**
 * Viewport 0's camera turned to look square into view cube face `face` (a
 * `CADACLYSM_VIEW_CUBE_*`, as a pick over the cube answers it in `face`), as
 * `cadaclysm_view_aim` turns it: an orbit camera from that side of its target. False on
 * failure: a NULL view, a face that is none of the six, a camera that cannot be aimed (a fixed
 * one), with the reason.
 *
 * `view` must be NULL or a live view.
 */
bool cadaclysm_view_aim_cube_face(struct CadaclysmView *view, uint32_t face);

#ifdef __cplusplus
}  // extern "C"
#endif  // __cplusplus

#endif  /* CADACLYSM_VIEW_H */
