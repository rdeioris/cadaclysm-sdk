/**
 * Drawing through cadaclysm_view.h: by default the GPU window on Windows (where its library is
 * found, else the terminal) and the terminal elsewhere (else the GPU window); the GPU window
 * with `useWgpu()`, a host's window with `View.inWindow`, or offscreen with `View.offscreen`.
 *
 *     import * as view from 'cadaclysm/view';
 *     await view.load();
 *     view.useWgpu();
 *     const v = new view.View({ title: 'Part', width: 900, height: 600 });
 *     const item = v.showSolid(part);     // by handle: read in place, exact surfaces
 *     v.standard('iso'); v.frame();
 *     v.run();                            // blocks until the window is closed
 *
 * The library is loaded on first use, and the reader and kernel are not: a script that
 * only draws curves or meshes loads the view library alone. `solid.show()` replaces what
 * one shared window shows and returns; a 16 ms timer keeps every open window live and
 * holds the process until the last one is closed. An `Item` holds the object it shows. A
 * view nobody holds is destroyed by a `FinalizationRegistry`; `close()` does it at once.
 */
import * as host from './host.js';
import { fs, path, env, zlib, bufferConstants, platformPackageDir } from './host.js';
import { backend, loaded, viewModule, wasmModule, LoadError } from './load.js';
import { makeBrowserClasses } from './cadaclysm_view_wasm.js';
// koffi is an optional dependency, and none is there in a browser: the declarations below run
// against this stub and keep nothing, so the module still evaluates (the view is native-only).
const koffi = host.koffi ?? { struct: () => null, array: () => null, pointer: () => null, opaque: () => null, alias: () => null, proto: () => null, types: {}, disposable: () => null };
// `using x = ...` looks up Symbol.dispose: Node 22 aliases it to Symbol.for('nodejs.dispose'),
// a V8 with its own Symbol.dispose does not, so name the one this runtime uses.
const DISPOSE = typeof Symbol.dispose === 'symbol' ? Symbol.dispose : Symbol.for('nodejs.dispose');

const ABI_MAJOR = 1;
// 1.5: `cadaclysm_view_parse_colour`, which every colour argument's text goes through.
// 1.6: text -- cadaclysm_view_show_text, _set_text, _load_font and the text layer.
// 1.7: the machining and timeline calls (showMachining, Machining, the transport).
// 1.8: the pick's `clicks` and `point`, cadaclysm_view_set_double_click_frames, _focus, _navigation.
// 1.9: cadaclysm_view_set_lighting and _lighting (headlight or studio).
// 1.10: the viewport cameras (bound; Node's own API for them comes later).
// 1.11: cadaclysm_view_show_points.
// 1.13: cadaclysm_view_set_occluded.
// 1.18: cadaclysm_view_set_finish.
// 1.20: cadaclysm_view_set_occluded_style and _occluded_style (View.occludedStyle).
// 1.21: cadaclysm_view_show_solid_faces (a solid in a material and an opacity, all or some faces).
// 1.22: snapping -- cadaclysm_view_set_snap, _request_snap_in, _snap_result, _clear_snap, _set_work_plane, _clear_work_plane.
// 1.23: cadaclysm_view_set_line_colour, _line_colour (View.setEdgeColour, View.edgeColour and the curve and isocurve pairs) and _set_item_line_colour (Item.setEdgeColour, setCurveColour, setIsocurveColour).
// 1.24: overlays -- cadaclysm_view_show_overlay, _show_overlay_image, _move_overlay and screen text (View.showOverlay,
// showOverlayText, showOverlayImage, Overlay.moveTo), and the pick's `overlay` flag.
// 1.25: cadaclysm_view_stats (View.stats: frames drawn, the last frame's CPU and GPU time, triangles, draw calls).
// 1.26: cadaclysm_view_next_event and cadaclysm_view_close (View.nextEvent, View.closeWindow, View.run(onEvent):
// the own window's input events).
// 1.27: animations -- cadaclysm_view_play_animation, _timeline_remove, _set_item_visible, _set_node_ghosts
// (View.playAnimation, View.removeTrack, Item.setVisible, Item.setNodeGhosts) and the timeline input event.
// 1.28: the drafting styles and the pick's viewport label.
// 1.29: live geometry and glyphs.
// 1.30: picking and snapping -- cadaclysm_view_set_pick_aperture, _pick_rect, _set_snap_points and _set_snap_base
// (View.setPickAperture, View.pickRect, View.setSnapBase, Item.setSnapPoints), the pick's segment and distancePx, the
// snap's label, lockedAngle and guides, and the snap kinds end, intersection, point and alignment.
// 1.31: clip planes -- cadaclysm_view_set_clip_plane and _clip_plane (View.setClipPlane, View.clearClipPlane,
// View.clipPlane).
// 1.32: clip sets -- the cut's outline (CadaclysmViewClipPlane grew to 120 bytes), cadaclysm_view_set_clip_mode and
// _clip_mode (View.clipMode, the cutaway), and viewports' own sets (View.setViewportClipPlane,
// View.clearViewportClipPlane, View.viewportClipPlane, View.setViewportClipMode, View.viewportClipMode).
// 1.33: cadaclysm_view_set_textures and _textures (View.textures): a material's base-colour texture drawn.
// 1.35: a read scene's PMI -- cadaclysm_view_show_pmi, _hide_pmi, _pmi_at and _set_pmi_highlight (Item.showPmi,
// Item.hidePmi, Item.setPmiHighlight, View.pmiAt) and CADACLYSM_VIEW_PMI_NONE (PMI_NONE).
// 1.37: cadaclysm_view_item_count, _items and _set_grid_style (View.itemCount, View.items, View.setGrid).
// 1.40: instances -- cadaclysm_view_show_instances, _set_instances, _instance_count (View.showInstances,
// Item.setInstances, Item.instanceCount); cadaclysm_view_set_look (Item.setLook, showMesh's `material` and
// `opacity`); cadaclysm_view_show_decal and CadaclysmViewDecal (View.showDecal); cadaclysm_view_look_at and
// _looking_at (View.setCamera, View.camera: the browser View's names); CadaclysmViewClipPlane.cap_alpha (128 bytes).
// 1.41: compiled (shadewire) materials -- cadaclysm_view_set_material, _set_material_value, _set_material_texture
// (View.setMaterial, setMaterialValue, setMaterialTexture; `materials.compile` makes what they take) -- and averaged
// stills, cadaclysm_view_set_samples and _samples (View.setSamples, View.samples).
// 1.42: cadaclysm_view_set_line_width (Item.setLineWidth): a lines or curves item drawn wider.
// 1.44: cadaclysm_view_project_in (View.project): a world point's pixel; CadaclysmViewMesh.colours (showMesh's
// `colours`): a colour a vertex; cadaclysm_view_clear (View.clear): every item taken away in one call.
// 1.43 (bound here with 1.45): an XR host's frame -- cadaclysm_view_create_on_native and _draw_into_native
// (View.onNative, View.drawInto: drawing into a host's GPU texture with no copy); the stereo and parts calls are not bound.
// 1.45: finite-element meshes -- cadaclysm_view_show_fe_mesh with CadaclysmViewFeMesh (View.showFeMesh): a mesh's
// outer faces coloured by a value a node or an element through a ramp; _ramp_colour (rampColour) and
// _show_colour_scale with CadaclysmViewColourScale (View.showColourScale); cadaclysm_view_show_fe_vectors with
// CadaclysmViewFeVectors (View.showFeVectors): an arrow a point, coloured by its magnitude; cadaclysm_view_fe_pick
// with CadaclysmViewFePick (FeMesh.pick): a pick's element and nearest node; cadaclysm_view_show_view_cube and
// _show_trihedron with CadaclysmViewOrientation (View.showViewCube, View.showTrihedron): the view cube and the axes
// over the window; _aim_cube_face (View.aimCubeFace): the camera square into a cube face.
const ABI_MINOR = 45;
/** Finite-element kinds by name (CADACLYSM_VIEW_FE_*, 1.45), nodes numbered as VTK's linear cells,
 * or the quadratic tri6 .. pyramid13, numbered as VTK's quadratic cells, drawn curved. */
const FE_KINDS = Object.freeze({
  tri3: 0, quad4: 1, tet4: 2, hex8: 3, wedge6: 4, pyramid5: 5,
  tri6: 6, quad8: 7, tet10: 8, hex20: 9, wedge15: 10, pyramid13: 11,
});
const FE_NODES = [3, 4, 4, 8, 6, 5, 6, 8, 10, 20, 15, 13];   // each FE kind's node count
/** Colour ramps by name (CADACLYSM_VIEW_RAMP_*, 1.45). */
const RAMPS = Object.freeze({ rainbow: 0, viridis: 1, grey: 2, gray: 2, 'cool-warm': 3 });
/** The view cube's faces by name (CADACLYSM_VIEW_CUBE_*, 1.45): a pick over the cube answers one in `face`;
 * View.aimCubeFace takes one. */
const CUBE_FACES = Object.freeze({ top: 1, bottom: 2, front: 3, back: 4, right: 5, left: 6 });
const NATIVE_STATES = Object.freeze({ common: 0, render_target: 1, depth_write: 2 });   // CADACLYSM_VIEW_NATIVE_STATE_*
const NATIVE_FORMATS = [28, 29, 87, 91, 10, 24];   // CADACLYSM_VIEW_FORMAT_*: DXGI numbers
const D32_FLOAT = 40;
const NATIVE_DEVICE_BYTES = 104;   // CadaclysmViewNativeDevice: compushady's NativeDevice
const NATIVE_RESOURCE_BYTES = 40;  // compushady's NativeResource: version, handles[2], offset, state
const ADOPTED_KEPT = 17;   // the view holds the textures it drew into unreferenced: the last this many are kept alive
const PMI_NONE = 0xFFFFFFFF;   // CADACLYSM_VIEW_PMI_NONE (1.35): no PMI item -- show_pmi's failure, set_pmi_highlight's clear
const CLIP_PLANES = 6;   // CADACLYSM_VIEW_CLIP_PLANES
const CLIP_VIEWPORTS = 8;   // CADACLYSM_VIEW_CLIP_VIEWPORTS
const CLIP_MODES = { intersection: 0, cutaway: 1 };   // CADACLYSM_VIEW_CLIP_INTERSECTION, _CUTAWAY
const CLIP_INHERIT = 2;   // CADACLYSM_VIEW_CLIP_INHERIT: a viewport's
const ALL_NODES = 0xFFFFFFFF;   // CADACLYSM_VIEW_ALL_NODES: a binding to the item itself, not one of its nodes
const OPEN = 1;
const CLOSED = 2;
const SURFACES = Object.freeze({ exact: 0, triangles: 1 });
const TOOL_SHAPES = Object.freeze({ flat: 0, ball: 1, drill: 2, vbit: 3, bullnose: 4 });
const COLOUR_BY = Object.freeze({ height: 0, tool: 1, deviation: 2 });
const LIGHTING = Object.freeze({ headlight: 0, studio: 1 });
// CADACLYSM_VIEW_GRID_FIT_STEADY, _FOLLOW and _HOLD (1.37).
const GRID_FITS = Object.freeze({ steady: 0, follow: 1, hold: 2 });
const OCCLUDED = Object.freeze({ off: 0, solid: 1, dashed: 2 });
const POINT_SHAPES = ['disc', 'ring', 'square', 'diamond'];
const POINT_STATES = ['normal', 'hover', 'selected', 'first'];
const GLYPH_KINDS = ['arrow', 'tick', 'cross', 'square', 'triangle', 'parallel', 'perpendicular', 'coincident', 'tangent', 'fixed', 'horizontal', 'vertical'];
// CADACLYSM_VIEW_LAYER_EDGES, _CURVES and _ISOCURVES: the layers the line colours take.
const LINE_LAYERS = Object.freeze({ edges: 1, curves: 2, isocurves: 3 });
const FINISH = Object.freeze({ gloss: 0, satin: 1, matte: 2 });
const MATERIAL = Object.freeze({ default: 0, plastic: 1, metal: 2, matte: 3, paint: 4, brushed: 5, glass: 6 });
// CADACLYSM_VIEW_DECAL_PLANAR, _CYLINDRICAL and _OVERLAY, _REPLACE (1.40), by showDecal's names.
const DECAL_PROJECTIONS = Object.freeze({ planar: 0, cylindrical: 1 });
const DECAL_MODES = Object.freeze({ overlay: 0, replace: 1 });
// The CADACLYSM_VIEW_SNAP_* bits by the names setSnap takes and a snap's `kind` reports.
const SNAP_KINDS = Object.freeze({ vertex: 1, midpoint: 2, centre: 4, quadrant: 8, edge: 16, face: 32, grid: 64, plane: 128,
  end: 256, intersection: 512, point: 1024, alignment: 2048 });
// CADACLYSM_VIEW_SNAP_ALL and _DEFAULT (1.30): every kind, and the library's default set (the first eight and 'point').
const SNAP_SETS = Object.freeze({ all: 0xFFF, default: 0x4FF });
// CADACLYSM_VIEW_HIT_* (1.30) by the `kind` pickRect reports.
const HIT_KINDS = Object.freeze({ face: 1, node: 2, segment: 3, edge: 4, point: 5 });
const SNAP_NONE = 0xFFFFFFFF;   // CadaclysmViewSnap.edge where the snap is on no edge
const STANDARD = Object.freeze({ top: 0, front: 1, right: 2, iso: 3 });
const ALIGN = Object.freeze({ 'top-left': 0, top: 1, 'top-right': 2, left: 3, centre: 4, center: 4, right: 5,
  'bottom-left': 6, bottom: 7, 'bottom-right': 8 });
const TEXT_MODES = Object.freeze({ label: 0, world: 1 });
const TEXT_SCREEN = 2;   // CADACLYSM_VIEW_TEXT_SCREEN (1.24): an overlay's text
const LAYER = Object.freeze({ surfaces: 0, edges: 1, curves: 2, isocurves: 3, grid: 4, text: 5 });
const EVENT = Object.freeze({ pointer_down: 1, pointer_move: 2, pointer_up: 3, pointer_cancel: 4, wheel: 5, key: 6 });
const GRID = Object.freeze({ none: 0, top: 1, front: 2, right: 3 });
const LOD_MOTION = Object.freeze({ detailed: 0, smooth: 1 });
const NAVIGATION_FLY = 1;       // CADACLYSM_VIEW_NAVIGATION_FLY (ORBIT is 0)
const INPUT_CLOSE = 1;
const NONE_COMING = 0xFFFFFFFF;   // cadaclysm_view_wake_ms: no wake is coming
const POINTER = Object.freeze({ mouse: 0, touch: 1, pen: 2 });
// CADACLYSM_VIEW_INPUT_EVENT_* (1.26) by the `type` nextEvent reports.
const INPUT_EVENTS = Object.freeze({ 1: 'pointer_down', 2: 'pointer_move', 3: 'pointer_up', 4: 'wheel', 5: 'key_down', 6: 'key_up',
  7: 'resize', 8: 'pick', 9: 'snap', 10: 'close', 11: 'timeline' });
// CADACLYSM_VIEW_MOD_* (1.26).
const MODS = Object.freeze({ shift: 1, ctrl: 2, alt: 4, meta: 8 });
const WINDOW = Object.freeze({ win32: 1, xlib: 2, xcb: 3, wayland: 4, appkit: 5 });
// The named views' [azimuth, elevation], in radians (iso: -50 and 28 degrees).
const DEG = Math.PI / 180;
const VIEWS = Object.freeze({ front: [-Math.PI / 2, 0], back: [Math.PI / 2, 0], left: [Math.PI, 0], right: [0, 0], top: [-Math.PI / 2, Math.PI / 2], bottom: [-Math.PI / 2, -Math.PI / 2], iso: [-50 * DEG, 28 * DEG] });
const ORBIT_PER_PIXEL = 0.01;   // cadaclysm_view::view::ORBIT_PER_PIXEL
const ZOOM_PER_STEP = 0.9;      // cadaclysm_view::view::ZOOM_PER_STEP

/** A view library could not be found, loaded, or refused a call -- with its own reason. */
class ViewError extends Error {
  constructor(message) { super(message); this.name = 'ViewError'; }
}

// The browser's View, Item and Overlay (cadaclysm_view_wasm.js), made once from this file's own
// classes so `instanceof View` holds for them.
let _browser = null;
const _browserClasses = () => (_browser ??= makeBrowserClasses({ View, Item, Overlay, ViewError }));
const _onWasm = () => loaded() && backend().kind === 'wasm';
const _nodeOnly = (name) => { if (!host.isNode && _onWasm()) throw new ViewError(`${name} is not available in the browser: await View.create(canvas)`); };

// ---- the ABI's types: one field per line, as tests/bindings.rs reads them ----------------

koffi.opaque('CadaclysmView');
koffi.struct('CadaclysmViewWindow', {
  size: 'uint32_t',
  kind: 'uint32_t',
  window: 'void *',
  window_id: 'uint64_t',
  display: 'void *',
  width: 'uint32_t',
  height: 'uint32_t',
});
koffi.struct('CadaclysmViewOptions', {
  size: 'uint32_t',
  surfaces: 'uint32_t',
  backend: 'uint32_t',
  y_up: 'uint32_t',
  title: 'const char *',
  width: 'uint32_t',
  height: 'uint32_t',
  offscreen: 'uint32_t',
});
koffi.struct('CadaclysmViewCamera', {
  size: 'uint32_t',
  eye: koffi.array('float', 3),
  target: koffi.array('float', 3),
  up: koffi.array('float', 3),
  orthographic: 'uint32_t',
});
koffi.struct('CadaclysmViewPick', {
  size: 'uint32_t',
  item: 'uint32_t',
  node: 'uint32_t',
  face: 'uint32_t',
  clicks: 'uint32_t',
  has_point: 'uint32_t',
  point: koffi.array('float', 3),
  overlay: 'uint32_t',
  viewport_label: 'int32_t',
  segment: 'uint32_t',
  distance_px: 'float',
  has_t: 'uint32_t',
  t: 'double',
});
koffi.struct('CadaclysmViewLod', {
  size: 'uint32_t',
  min_triangles: 'uint32_t',
  motion: 'uint32_t',
});
koffi.struct('CadaclysmViewOccludedStyle', {
  size: 'uint32_t',
  dash: 'float',
  gap: 'float',
  dim: 'float',
  has_colour: 'uint32_t',
  colour: koffi.array('float', 3),
});
koffi.struct('CadaclysmViewClipPlane', {
  size: 'uint32_t',
  cap: 'uint32_t',
  point: koffi.array('double', 3),
  normal: koffi.array('double', 3),
  cap_colour: koffi.array('float', 3),
  hatch: 'uint32_t',
  hatch_colour: koffi.array('float', 3),
  hatch_angle: 'float',
  hatch_spacing: 'float',
  hatch_width: 'float',
  outline: 'uint32_t',
  outline_colour: koffi.array('float', 3),
  outline_width: 'float',
  reserved: 'uint32_t',
  cap_alpha: 'float',
  reserved_1_40: 'uint32_t',
});
koffi.struct('CadaclysmViewSnapSettings', {
  size: 'uint32_t',
  kinds: 'uint32_t',
  aperture_px: 'float',
  marker: 'uint32_t',
});
koffi.struct('CadaclysmViewSnap', {
  size: 'uint32_t',
  kind: 'uint32_t',
  point: koffi.array('double', 3),
  item: 'uint32_t',
  node: 'uint32_t',
  face: 'uint32_t',
  edge: 'uint32_t',
  tangent: koffi.array('float', 3),
  axis: koffi.array('float', 3),
  radius: 'double',
  distance_px: 'float',
  clicks: 'uint32_t',
  label: koffi.array('char', 32),
  locked: 'uint32_t',
  locked_angle: 'float',
  guide_count: 'uint32_t',
  pad0: 'uint32_t',
  guides: koffi.array('double', 12),
});
// CadaclysmViewEventSnap: the snap inside an input event, CadaclysmViewSnap as 1.22 laid it out (88 bytes);
// the 1.30 fields are the event's own snap_* tail.
koffi.struct('CadaclysmViewEventSnap', {
  size: 'uint32_t',
  kind: 'uint32_t',
  point: koffi.array('double', 3),
  item: 'uint32_t',
  node: 'uint32_t',
  face: 'uint32_t',
  edge: 'uint32_t',
  tangent: koffi.array('float', 3),
  axis: koffi.array('float', 3),
  radius: 'double',
  distance_px: 'float',
  clicks: 'uint32_t',
});
// CadaclysmViewRectHit (1.30): one thing pickRect found, an array element (no size).
koffi.struct('CadaclysmViewRectHit', {
  item: 'uint32_t',
  kind: 'uint32_t',
  index: 'uint32_t',
});
koffi.struct('CadaclysmViewViewport', {
  size: 'uint32_t',
  rect: koffi.array('uint32_t', 4),
  view: koffi.array('float', 16),
  projection: koffi.array('float', 16),
  eye: koffi.array('float', 3),
  grid: 'uint32_t',
  layer_mask: 'uint32_t',
});
koffi.struct('CadaclysmViewEvent', {
  size: 'uint32_t',
  kind: 'uint32_t',
  pointer_id: 'uint32_t',
  pointer: 'uint32_t',
  button: 'uint32_t',
  shift: 'uint32_t',
  x: 'float',
  y: 'float',
  wheel_y: 'float',
  key: 'const char *',
  key_down: 'uint32_t',
  time_ms: 'double',
  alt: 'uint32_t',
});
koffi.struct('CadaclysmViewMesh', {
  size: 'uint32_t',
  positions: 'const float *',
  vertex_count: 'uint32_t',
  normals: 'const float *',
  indices: 'const uint32_t *',
  index_count: 'uint32_t',
  edges: 'const float *',
  edge_count: 'uint32_t',
  rgb: 'const float *',
  colours: 'const float *',
});
koffi.struct('CadaclysmViewDecal', {
  size: 'uint32_t',
  image: 'const uint8_t *',
  image_len: 'uint32_t',
  projection: 'uint32_t',
  centre: koffi.array('double', 3),
  right: koffi.array('double', 3),
  up: koffi.array('double', 3),
  width: 'double',
  height: 'double',
  depth: 'double',
  mode: 'uint32_t',
  repeat: koffi.array('float', 2),
  faces: 'const uint32_t *',
  face_count: 'uint32_t',
});
koffi.struct('CadaclysmViewImage', {
  size: 'uint32_t',
  corners: koffi.array('float', 12),
  rgba: 'const uint8_t *',
  width: 'uint32_t',
  height: 'uint32_t',
  opacity: 'float',
  flip_x: 'uint32_t',
  flip_y: 'uint32_t',
});
koffi.struct('CadaclysmViewText', {
  size: 'uint32_t',
  text: 'const char *',
  mode: 'uint32_t',
  at: koffi.array('float', 3),
  right: koffi.array('float', 3),
  up: koffi.array('float', 3),
  height: 'float',
  rgb: koffi.array('float', 3),
  align: 'uint32_t',
  offset: koffi.array('float', 2),
  box_rgba: koffi.array('float', 4),
  box_padding: 'float',
  on_top: 'uint32_t',
  font: 'uint32_t',
  order: 'int32_t',
});
koffi.struct('CadaclysmViewOverlay', {
  size: 'uint32_t',
  anchor: 'uint32_t',
  beziers: 'const float *',
  curve_count: 'uint32_t',
  order: 'int32_t',
  offset: koffi.array('float', 2),
  has_fill: 'uint32_t',
  fill_rgba: koffi.array('float', 4),
  has_stroke: 'uint32_t',
  stroke_rgba: koffi.array('float', 4),
  stroke_width: 'float',
});
koffi.struct('CadaclysmViewOverlayImage', {
  size: 'uint32_t',
  anchor: 'uint32_t',
  rgba: 'const uint8_t *',
  width: 'uint32_t',
  height: 'uint32_t',
  offset: koffi.array('float', 2),
  extent: koffi.array('float', 2),
  opacity: 'float',
  order: 'int32_t',
});
koffi.struct('CadaclysmViewFeMesh', {
  size: 'uint32_t',
  node_count: 'uint32_t',
  nodes: 'const float *',
  elements: 'const uint32_t *',
  element_count: 'uint32_t',
  element_kind: 'uint32_t',
  element_kinds: 'const uint32_t *',
  values: 'const float *',
  element_values: 'const float *',
  ramp: 'uint32_t',
  edges: 'uint32_t',
  range: koffi.array('float', 2),
  displacements: 'const float *',
  deform_scale: 'float',
  bands: 'uint32_t',
});
koffi.struct('CadaclysmViewFeVectors', {
  size: 'uint32_t',
  point_count: 'uint32_t',
  points: 'const float *',
  vectors: 'const float *',
  ramp: 'uint32_t',
  has_rgb: 'uint32_t',
  rgb: koffi.array('float', 3),
  scale: 'float',
  range: koffi.array('float', 2),
});
koffi.struct('CadaclysmViewFePick', {
  size: 'uint32_t',
  element: 'uint32_t',
  node: 'uint32_t',
  node_point: koffi.array('float', 3),
  distance: 'float',
});
koffi.struct('CadaclysmViewColourScale', {
  size: 'uint32_t',
  ramp: 'uint32_t',
  range: koffi.array('float', 2),
  anchor: 'uint32_t',
  labels: 'uint32_t',
  offset: koffi.array('float', 2),
  bar: koffi.array('float', 2),
  text_height: 'float',
  order: 'int32_t',
  title: 'const char *',
  bands: 'uint32_t',
});
koffi.struct('CadaclysmViewOrientation', {
  size: 'uint32_t',
  anchor: 'uint32_t',
  offset: koffi.array('float', 2),
  side: 'float',
  order: 'int32_t',
});
koffi.struct('CadaclysmViewNativeTexture', {
  version: 'uint32_t',
  state: 'uint32_t',
  handles: koffi.array('uint64_t', 2),
  offset: 'uint64_t',
  width: 'uint32_t',
  height: 'uint32_t',
  layers: 'uint32_t',
  format: 'uint32_t',
});
koffi.struct('CadaclysmViewTargetShot', {
  size: 'uint32_t',
  layer: 'uint32_t',
  colour: 'CadaclysmViewNativeTexture',
  depth: 'CadaclysmViewNativeTexture',
  rect: koffi.array('uint32_t', 4),
  view: koffi.array('float', 16),
  projection: koffi.array('float', 16),
  eye: koffi.array('float', 3),
  layer_mask: 'uint32_t',
  has_background: 'uint32_t',
  background: koffi.array('float', 3),
});
koffi.struct('CadaclysmViewViewportCamera', {
  size: 'uint32_t',
  kind: 'uint32_t',
  rect: koffi.array('uint32_t', 4),
  view: koffi.array('float', 16),
  projection: koffi.array('float', 16),
  eye: koffi.array('float', 3),
  target: koffi.array('float', 3),
  distance: 'float',
  yaw: 'float',
  pitch: 'float',
  orthographic: 'uint32_t',
  speed: 'float',
  radius: 'float',
  height: 'float',
  axis_view: koffi.array('float', 3),
  axis_right: koffi.array('float', 3),
  axis_up: koffi.array('float', 3),
});
koffi.struct('CadaclysmViewProgram', {
  size: 'uint32_t',
  tool_number: 'uint32_t',
  tool_shape: 'uint32_t',
  tool_diameter: 'double',
  tool_flute_length: 'double',
  tool_angle: 'double',
  tool_corner_radius: 'double',
  gcode: 'const char *',
});
koffi.struct('CadaclysmViewMachining', {
  size: 'uint32_t',
  program_count: 'uint32_t',
  programs: 'const CadaclysmViewProgram *',
  stock_min: koffi.array('double', 3),
  stock_max: koffi.array('double', 3),
  part_positions: 'const float *',
  part_indices: 'const uint32_t *',
  part_vertex_count: 'uint32_t',
  part_index_count: 'uint32_t',
  cell: 'double',
  tolerance: 'double',
  skin: 'double',
  rapid_rate: 'double',
  skin_set: 'uint32_t',
});
koffi.struct('CadaclysmViewMachiningInfo', {
  size: 'uint32_t',
  moves: 'uint32_t',
  move: 'uint32_t',
  nx: 'uint32_t',
  ny: 'uint32_t',
  cell: 'float',
  min: koffi.array('float', 2),
  cycle_time: 'double',
});
// CadaclysmViewStats, 1.25: 40 bytes, padded explicitly.
koffi.struct('CadaclysmViewStats', {
  size: 'uint32_t',
  pad0: 'uint32_t',
  frames_drawn: 'uint64_t',
  last_frame_ms: 'float',
  last_gpu_ms: 'float',
  triangles: 'uint64_t',
  draw_calls: 'uint32_t',
  pad1: 'uint32_t',
});
// CadaclysmViewAnimationBinding, 1.27: a target name bound to an item (or one node of it).
koffi.struct('CadaclysmViewAnimationBinding', {
  target: 'const char *',
  item: 'uint32_t',
  node: 'uint32_t',
});
// CadaclysmViewEventPick: the pick inside an input event, CadaclysmViewPick as 1.26 laid the event
// out (40 bytes); the 1.28 label hit is the event's own pick_viewport_label.
koffi.struct('CadaclysmViewEventPick', {
  size: 'uint32_t',
  item: 'uint32_t',
  node: 'uint32_t',
  face: 'uint32_t',
  clicks: 'uint32_t',
  has_point: 'uint32_t',
  point: koffi.array('float', 3),
  overlay: 'uint32_t',
});
// CadaclysmViewInputEvent, 1.26: 272 bytes, padded explicitly; the pick, snap and camera nested whole. 1.30: 424 bytes, its
// snap frozen at 88 (camera stays at 224), the pick's and snap's new fields in a tail; 1.36: 440, the pick's t at the end.
koffi.struct('CadaclysmViewInputEvent', {
  size: 'uint32_t',
  kind: 'uint32_t',
  time_ms: 'double',
  x: 'float',
  y: 'float',
  wheel_y: 'float',
  button: 'uint32_t',
  modifiers: 'uint32_t',
  pointer: 'uint32_t',
  pointer_id: 'uint32_t',
  width: 'uint32_t',
  height: 'uint32_t',
  repeat: 'uint32_t',
  dropped: 'uint32_t',
  pad0: 'uint32_t',
  key: koffi.array('char', 32),
  pick: 'CadaclysmViewEventPick',
  snap: 'CadaclysmViewEventSnap',
  camera: 'CadaclysmViewCamera',
  pick_viewport_label: 'int32_t',
  pick_segment: 'uint32_t',
  pick_distance_px: 'float',
  snap_label: koffi.array('char', 32),
  snap_locked: 'uint32_t',
  snap_locked_angle: 'float',
  snap_guide_count: 'uint32_t',
  pad1: 'uint32_t',
  snap_guides: koffi.array('double', 12),
  pick_has_t: 'uint32_t',
  pad2: 'uint32_t',
  pick_t: 'double',
});
const SIZE = (name) => koffi.sizeof(name);

// ---- the function table: every call of the header ------------------------------------
// A scene and a solid are `const void *` here: their koffi types belong to the reader's and
// the kernel's modules, and any koffi pointer passes as `void *`.

function _bind(l) {
  const f = (proto) => l.func(proto);
  return {
    abi_version: f('uint32_t cadaclysm_view_abi_version(void)'),
    last_error: f('const char *cadaclysm_view_last_error(void)'),
    name: f('const char *cadaclysm_view_name(void)'),
    parse_colour: f('bool cadaclysm_view_parse_colour(const char *text, _Out_ float *out)'),
    create: f('CadaclysmView *cadaclysm_view_create(const CadaclysmViewWindow *window, const CadaclysmViewOptions *options)'),
    destroy: f('void cadaclysm_view_destroy(CadaclysmView *view)'),
    pump: f('uint32_t cadaclysm_view_pump(CadaclysmView *view, uint32_t timeout_ms)'),
    run: f('bool cadaclysm_view_run(CadaclysmView *view, _Inout_ CadaclysmViewCamera *camera_out, _Inout_ CadaclysmViewPick *pick_out)'),
    resize: f('bool cadaclysm_view_resize(CadaclysmView *view, uint32_t width, uint32_t height)'),
    needs_draw: f('bool cadaclysm_view_needs_draw(const CadaclysmView *view)'),
    draw: f('bool cadaclysm_view_draw(CadaclysmView *view)'),
    show: f('uint32_t cadaclysm_view_show(CadaclysmView *view, const void *scene)'),
    remove: f('bool cadaclysm_view_remove(CadaclysmView *view, uint32_t item)'),
    clear: f('bool cadaclysm_view_clear(CadaclysmView *view)'),
    item_count: f('uint32_t cadaclysm_view_item_count(const CadaclysmView *view)'),
    show_instances: f('uint32_t cadaclysm_view_show_instances(CadaclysmView *view, uint32_t source, const double *placements, uint32_t count, const float *rgb)'),
    set_instances: f('bool cadaclysm_view_set_instances(CadaclysmView *view, uint32_t item, const double *placements, uint32_t count, const float *rgb)'),
    instance_count: f('int64_t cadaclysm_view_instance_count(const CadaclysmView *view, uint32_t item)'),
    set_look: f('bool cadaclysm_view_set_look(CadaclysmView *view, uint32_t item, uint32_t material, float opacity)'),
    show_decal: f('uint32_t cadaclysm_view_show_decal(CadaclysmView *view, uint32_t target, const CadaclysmViewDecal *decal)'),
    look_at: f('bool cadaclysm_view_look_at(CadaclysmView *view, uint32_t viewport, const double *eye, const double *target, const float *up)'),
    looking_at: f('bool cadaclysm_view_looking_at(const CadaclysmView *view, uint32_t viewport, _Out_ double *eye_out, _Out_ double *target_out, _Out_ float *up_out)'),
    project_in: f('bool cadaclysm_view_project_in(const CadaclysmView *view, uint32_t viewport, const double *point, _Out_ double *out)'),
    show_fe_mesh: f('uint32_t cadaclysm_view_show_fe_mesh(CadaclysmView *view, const CadaclysmViewFeMesh *mesh, _Out_ float *range_out)'),
    fe_pick: f('bool cadaclysm_view_fe_pick(const CadaclysmView *view, uint32_t item, const float *point, _Inout_ CadaclysmViewFePick *out)'),
    show_fe_vectors: f('uint32_t cadaclysm_view_show_fe_vectors(CadaclysmView *view, const CadaclysmViewFeVectors *vectors, _Out_ float *range_out)'),
    ramp_colour: f('bool cadaclysm_view_ramp_colour(uint32_t ramp, float min, float max, float value, _Out_ float *rgb)'),
    show_colour_scale: f('uint32_t cadaclysm_view_show_colour_scale(CadaclysmView *view, const CadaclysmViewColourScale *scale)'),
    show_view_cube: f('uint32_t cadaclysm_view_show_view_cube(CadaclysmView *view, const CadaclysmViewOrientation *spec)'),
    show_trihedron: f('uint32_t cadaclysm_view_show_trihedron(CadaclysmView *view, const CadaclysmViewOrientation *spec)'),
    aim_cube_face: f('bool cadaclysm_view_aim_cube_face(CadaclysmView *view, uint32_t face)'),
    // The device as compushady's 104 bytes (CadaclysmViewNativeDevice field for field; its queue lock's function
    // pointers are the host's, passed through as they are).
    create_on_native: f('CadaclysmView *cadaclysm_view_create_on_native(const void *device, uint32_t width, uint32_t height, const CadaclysmViewOptions *options)'),
    draw_into_native: f('bool cadaclysm_view_draw_into_native(CadaclysmView *view, const CadaclysmViewTargetShot *shots, uint32_t count)'),
    set_material: f('bool cadaclysm_view_set_material(CadaclysmView *view, uint32_t item, const char *wgsl, const char *reflection, const char *values)'),
    set_material_value: f('bool cadaclysm_view_set_material_value(CadaclysmView *view, uint32_t item, const char *name, const float *value, uint32_t count)'),
    set_material_texture: f('bool cadaclysm_view_set_material_texture(CadaclysmView *view, uint32_t item, const char *name, const uint8_t *bytes, size_t len)'),
    set_samples: f('bool cadaclysm_view_set_samples(CadaclysmView *view, uint32_t samples)'),
    samples: f('uint32_t cadaclysm_view_samples(const CadaclysmView *view)'),
    set_line_width: f('bool cadaclysm_view_set_line_width(CadaclysmView *view, uint32_t item, float width)'),
    items: f('uint32_t cadaclysm_view_items(const CadaclysmView *view, uint32_t *out, uint32_t capacity)'),
    set_grid_style: f('bool cadaclysm_view_set_grid_style(CadaclysmView *view, uint32_t axes, double step, double extent, uint32_t fit)'),
    set_surfaces: f('bool cadaclysm_view_set_surfaces(CadaclysmView *view, uint32_t surfaces)'),
    surfaces: f('uint32_t cadaclysm_view_surfaces(const CadaclysmView *view)'),
    orbit: f('void cadaclysm_view_orbit(CadaclysmView *view, float dx, float dy)'),
    pan: f('void cadaclysm_view_pan(CadaclysmView *view, float dx, float dy)'),
    zoom: f('void cadaclysm_view_zoom(CadaclysmView *view, float steps)'),
    frame: f('bool cadaclysm_view_frame(CadaclysmView *view, uint32_t item)'),
    standard: f('bool cadaclysm_view_standard(CadaclysmView *view, uint32_t which)'),
    set_orthographic: f('void cadaclysm_view_set_orthographic(CadaclysmView *view, bool on)'),
    set_layer: f('bool cadaclysm_view_set_layer(CadaclysmView *view, uint32_t layer, bool on)'),
    set_item_layer: f('bool cadaclysm_view_set_item_layer(CadaclysmView *view, uint32_t item, uint32_t layer)'),
    set_user_layer: f('bool cadaclysm_view_set_user_layer(CadaclysmView *view, uint32_t layer, bool on)'),
    set_background: f('void cadaclysm_view_set_background(CadaclysmView *view, const float *rgb)'),
    set_lighting: f('bool cadaclysm_view_set_lighting(CadaclysmView *view, uint32_t lighting)'),
    lighting: f('uint32_t cadaclysm_view_lighting(const CadaclysmView *view)'),
    set_textures: f('bool cadaclysm_view_set_textures(CadaclysmView *view, bool on)'),
    textures: f('bool cadaclysm_view_textures(const CadaclysmView *view)'),
    set_occluded_style: f('bool cadaclysm_view_set_occluded_style(CadaclysmView *view, const CadaclysmViewOccludedStyle *style)'),
    occluded_style: f('bool cadaclysm_view_occluded_style(const CadaclysmView *view, _Inout_ CadaclysmViewOccludedStyle *style)'),
    set_line_colour: f('bool cadaclysm_view_set_line_colour(CadaclysmView *view, uint32_t layer, const float *rgb, uint32_t from_part)'),
    line_colour: f('bool cadaclysm_view_line_colour(const CadaclysmView *view, uint32_t layer, _Out_ float *rgb, _Out_ uint32_t *from_part)'),
    set_lod: f('bool cadaclysm_view_set_lod(CadaclysmView *view, const CadaclysmViewLod *lod)'),
    wake_ms: f('uint32_t cadaclysm_view_wake_ms(const CadaclysmView *view)'),
    set_node_visible: f('bool cadaclysm_view_set_node_visible(CadaclysmView *view, uint32_t item, uint32_t node, bool visible)'),
    set_node_color: f('bool cadaclysm_view_set_node_color(CadaclysmView *view, uint32_t item, uint32_t node, const float *rgba)'),
    set_node_highlight: f('bool cadaclysm_view_set_node_highlight(CadaclysmView *view, uint32_t item, uint32_t node, const float *rgba)'),
    set_viewports: f('bool cadaclysm_view_set_viewports(CadaclysmView *view, const CadaclysmViewViewport *viewports, uint32_t count)'),
    request_pick: f('void cadaclysm_view_request_pick(CadaclysmView *view, uint32_t x, uint32_t y)'),
    request_pick_in: f('void cadaclysm_view_request_pick_in(CadaclysmView *view, uint32_t viewport, uint32_t x, uint32_t y)'),
    pick_result: f('bool cadaclysm_view_pick_result(CadaclysmView *view, _Inout_ CadaclysmViewPick *out)'),
    set_snap: f('bool cadaclysm_view_set_snap(CadaclysmView *view, const CadaclysmViewSnapSettings *settings)'),
    request_snap_in: f('void cadaclysm_view_request_snap_in(CadaclysmView *view, uint32_t viewport, uint32_t x, uint32_t y)'),
    snap_result: f('bool cadaclysm_view_snap_result(CadaclysmView *view, _Inout_ CadaclysmViewSnap *out)'),
    clear_snap: f('void cadaclysm_view_clear_snap(CadaclysmView *view)'),
    set_work_plane: f('bool cadaclysm_view_set_work_plane(CadaclysmView *view, const double *origin, const double *x_axis, const double *normal, double step)'),
    clear_work_plane: f('bool cadaclysm_view_clear_work_plane(CadaclysmView *view)'),
    frame_node: f('bool cadaclysm_view_frame_node(CadaclysmView *view, uint32_t item, uint32_t node)'),
    look: f('void cadaclysm_view_look(CadaclysmView *view, float dx, float dy)'),
    dolly: f('void cadaclysm_view_dolly(CadaclysmView *view, float ratio)'),
    input: f('uint32_t cadaclysm_view_input(CadaclysmView *view, const CadaclysmViewEvent *event)'),
    show_mesh: f('uint32_t cadaclysm_view_show_mesh(CadaclysmView *view, const CadaclysmViewMesh *mesh)'),
    show_lines: f('uint32_t cadaclysm_view_show_lines(CadaclysmView *view, const float *segments, uint32_t segment_count, const float *rgb)'),
    show_points: f('uint32_t cadaclysm_view_show_points(CadaclysmView *view, const float *positions, uint32_t point_count, const float *rgb, float size_px)'),
    show_curves: f('uint32_t cadaclysm_view_show_curves(CadaclysmView *view, const float *beziers, uint32_t curve_count, const float *rgb)'),
    show_nurbs: f('uint32_t cadaclysm_view_show_nurbs(CadaclysmView *view, const uint32_t *degrees, const uint32_t *control_counts, uint32_t curve_count, const double *controls, const double *knots, const float *rgb)'),
    show_profiles: f('uint32_t cadaclysm_view_show_profiles(CadaclysmView *view, const double *beziers, uint32_t bezier_count, const uint32_t *segments, const uint32_t *profile_bezier_counts, uint32_t profile_count, const float *rgb)'),
    show_image: f('uint32_t cadaclysm_view_show_image(CadaclysmView *view, const CadaclysmViewImage *image)'),
    load_font: f('uint32_t cadaclysm_view_load_font(const uint8_t *bytes, size_t length)'),
    show_text: f('uint32_t cadaclysm_view_show_text(CadaclysmView *view, const CadaclysmViewText *text)'),
    set_text: f('bool cadaclysm_view_set_text(CadaclysmView *view, uint32_t item, const char *text)'),
    show_overlay: f('uint32_t cadaclysm_view_show_overlay(CadaclysmView *view, const CadaclysmViewOverlay *shape)'),
    show_overlay_image: f('uint32_t cadaclysm_view_show_overlay_image(CadaclysmView *view, const CadaclysmViewOverlayImage *image)'),
    move_overlay: f('bool cadaclysm_view_move_overlay(CadaclysmView *view, uint32_t item, uint32_t anchor, float x, float y)'),
    stats: f('bool cadaclysm_view_stats(CadaclysmView *view, _Inout_ CadaclysmViewStats *out)'),
    next_event: f('bool cadaclysm_view_next_event(CadaclysmView *view, _Inout_ CadaclysmViewInputEvent *out)'),
    close: f('bool cadaclysm_view_close(CadaclysmView *view)'),
    viewport_camera: f('bool cadaclysm_view_viewport_camera(const CadaclysmView *view, uint32_t viewport, _Inout_ CadaclysmViewViewportCamera *out)'),
    set_viewport_camera: f('bool cadaclysm_view_set_viewport_camera(CadaclysmView *view, uint32_t viewport, const CadaclysmViewViewportCamera *camera)'),
    set_viewport_rects: f('bool cadaclysm_view_set_viewport_rects(CadaclysmView *view, const uint32_t *rects, uint32_t count)'),
    aim: f('bool cadaclysm_view_aim(CadaclysmView *view, uint32_t viewport, const float *direction, const float *up)'),
    set_pivot: f('bool cadaclysm_view_set_pivot(CadaclysmView *view, uint32_t viewport, const float *point)'),
    set_tap: f('bool cadaclysm_view_set_tap(CadaclysmView *view, float px, double ms)'),
    orbit_in: f('void cadaclysm_view_orbit_in(CadaclysmView *view, uint32_t viewport, float dx, float dy)'),
    pan_in: f('void cadaclysm_view_pan_in(CadaclysmView *view, uint32_t viewport, float dx, float dy)'),
    zoom_in: f('void cadaclysm_view_zoom_in(CadaclysmView *view, uint32_t viewport, float steps)'),
    look_in: f('void cadaclysm_view_look_in(CadaclysmView *view, uint32_t viewport, float dx, float dy)'),
    dolly_in: f('void cadaclysm_view_dolly_in(CadaclysmView *view, uint32_t viewport, float ratio)'),
    frame_in: f('bool cadaclysm_view_frame_in(CadaclysmView *view, uint32_t viewport, uint32_t item)'),
    standard_in: f('bool cadaclysm_view_standard_in(CadaclysmView *view, uint32_t viewport, uint32_t which)'),
    set_colour: f('bool cadaclysm_view_set_colour(CadaclysmView *view, uint32_t item, const float *rgb)'),
    set_xray: f('bool cadaclysm_view_set_xray(CadaclysmView *view, uint32_t item, bool on)'),
    set_occluded: f('bool cadaclysm_view_set_occluded(CadaclysmView *view, uint32_t item, uint32_t mode)'),
    set_item_line_colour: f('bool cadaclysm_view_set_item_line_colour(CadaclysmView *view, uint32_t item, uint32_t layer, const float *rgb)'),
    set_finish: f('bool cadaclysm_view_set_finish(CadaclysmView *view, uint32_t item, uint32_t finish)'),
    set_face_colours: f('bool cadaclysm_view_set_face_colours(CadaclysmView *view, uint32_t item, const uint32_t *faces, const float *rgba, uint32_t count)'),
    set_placement: f('bool cadaclysm_view_set_placement(CadaclysmView *view, uint32_t item, const double *matrix)'),
    set_node_transforms: f('bool cadaclysm_view_set_node_transforms(CadaclysmView *view, uint32_t item, const double *transforms, uint32_t count)'),
    show_machining: f('uint32_t cadaclysm_view_show_machining(CadaclysmView *view, const CadaclysmViewMachining *machining)'),
    machining_seek: f('bool cadaclysm_view_machining_seek(CadaclysmView *view, uint32_t item, uint32_t to)'),
    machining_colour_by: f('bool cadaclysm_view_machining_colour_by(CadaclysmView *view, uint32_t item, uint32_t mode)'),
    machining_overlays: f('bool cadaclysm_view_machining_overlays(CadaclysmView *view, uint32_t item, bool path, bool tool)'),
    machining_info: f('bool cadaclysm_view_machining_info(CadaclysmView *view, uint32_t item, _Inout_ CadaclysmViewMachiningInfo *out)'),
    machining_heights: f('bool cadaclysm_view_machining_heights(CadaclysmView *view, uint32_t item, _Out_ float *heights, size_t capacity)'),
    timeline_play: f('bool cadaclysm_view_timeline_play(CadaclysmView *view, double speed)'),
    timeline_pause: f('bool cadaclysm_view_timeline_pause(CadaclysmView *view)'),
    timeline_seek: f('bool cadaclysm_view_timeline_seek(CadaclysmView *view, double seconds)'),
    timeline_set_loop: f('bool cadaclysm_view_timeline_set_loop(CadaclysmView *view, bool on)'),
    timeline_time: f('double cadaclysm_view_timeline_time(const CadaclysmView *view)'),
    timeline_duration: f('double cadaclysm_view_timeline_duration(const CadaclysmView *view)'),
    timeline_playing: f('bool cadaclysm_view_timeline_playing(const CadaclysmView *view)'),
    timeline_status: f('size_t cadaclysm_view_timeline_status(const CadaclysmView *view, _Out_ uint8_t *text, size_t capacity)'),
    play_animation: f('uint32_t cadaclysm_view_play_animation(CadaclysmView *view, const void *animation, const CadaclysmViewAnimationBinding *bindings, uint32_t count)'),
    timeline_remove: f('bool cadaclysm_view_timeline_remove(CadaclysmView *view, uint32_t track)'),
    set_item_visible: f('bool cadaclysm_view_set_item_visible(CadaclysmView *view, uint32_t item, bool visible)'),
    set_node_ghosts: f('bool cadaclysm_view_set_node_ghosts(CadaclysmView *view, uint32_t item, const uint32_t *nodes, uint32_t count)'),
    set_line_style: f('bool cadaclysm_view_set_line_style(CadaclysmView *view, uint32_t item, float dash_pt, float gap_pt)'),
    set_point_style: f('bool cadaclysm_view_set_point_style(CadaclysmView *view, uint32_t item, uint32_t shape, bool hollow)'),
    set_point_states: f('bool cadaclysm_view_set_point_states(CadaclysmView *view, uint32_t item, const uint8_t *states, size_t count)'),
    set_point_state_colours: f('void cadaclysm_view_set_point_state_colours(CadaclysmView *view, const float *hover, const float *selected, const float *first)'),
    set_viewport_label: f('bool cadaclysm_view_set_viewport_label(CadaclysmView *view, uint32_t viewport, const char *text, const float *colour)'),
    set_viewport_border: f('bool cadaclysm_view_set_viewport_border(CadaclysmView *view, uint32_t viewport, const float *colour)'),
    set_on_top: f('bool cadaclysm_view_set_on_top(CadaclysmView *view, uint32_t item, bool on)'),
    set_lines: f('bool cadaclysm_view_set_lines(CadaclysmView *view, uint32_t item, const float *segments, size_t count)'),
    set_curves: f('bool cadaclysm_view_set_curves(CadaclysmView *view, uint32_t item, const float *beziers, size_t count)'),
    set_points: f('bool cadaclysm_view_set_points(CadaclysmView *view, uint32_t item, const float *positions, size_t count)'),
    set_mesh_positions: f('bool cadaclysm_view_set_mesh_positions(CadaclysmView *view, uint32_t item, const float *positions, const float *normals, size_t count)'),
    show_glyphs: f('uint32_t cadaclysm_view_show_glyphs(CadaclysmView *view, const float *at, const float *dir, size_t count, uint32_t kind, float size_pt, const float *colour)'),
    show_solid: f('uint32_t cadaclysm_view_show_solid(CadaclysmView *view, const void *solid, double tolerance, const float *rgb)'),
    show_solid_faces: f('uint32_t cadaclysm_view_show_solid_faces(CadaclysmView *view, const void *solid, double tolerance, const float *rgb, uint32_t material, float opacity, const uint32_t *faces, uint32_t face_count)'),
    image: f('bool cadaclysm_view_image(CadaclysmView *view, uint8_t *rgba, size_t capacity)'),
    size: f('bool cadaclysm_view_size(CadaclysmView *view, _Out_ uint32_t *width, _Out_ uint32_t *height)'),
    set_double_click_frames: f('void cadaclysm_view_set_double_click_frames(CadaclysmView *view, bool on)'),
    focus: f('bool cadaclysm_view_focus(CadaclysmView *view, const float *point)'),
    navigation: f('uint32_t cadaclysm_view_navigation(CadaclysmView *view)'),
    set_snap_points: f('bool cadaclysm_view_set_snap_points(CadaclysmView *view, uint32_t item, const float *xyz, size_t count, const char *label)'),
    set_snap_base: f('bool cadaclysm_view_set_snap_base(CadaclysmView *view, const float *xyz, float step)'),
    set_pick_aperture: f('bool cadaclysm_view_set_pick_aperture(CadaclysmView *view, float aperture_pt)'),
    pick_rect: f('size_t cadaclysm_view_pick_rect(CadaclysmView *view, uint32_t viewport, float x, float y, float w, float h, bool crossing, _Out_ CadaclysmViewRectHit *out, size_t capacity)'),
    set_clip_plane: f('bool cadaclysm_view_set_clip_plane(CadaclysmView *view, uint32_t slot, const CadaclysmViewClipPlane *plane)'),
    clip_plane: f('bool cadaclysm_view_clip_plane(const CadaclysmView *view, uint32_t slot, _Inout_ CadaclysmViewClipPlane *out)'),
    set_clip_mode: f('bool cadaclysm_view_set_clip_mode(CadaclysmView *view, uint32_t mode)'),
    clip_mode: f('uint32_t cadaclysm_view_clip_mode(const CadaclysmView *view)'),
    set_viewport_clip_plane: f('bool cadaclysm_view_set_viewport_clip_plane(CadaclysmView *view, uint32_t viewport, uint32_t slot, const CadaclysmViewClipPlane *plane)'),
    viewport_clip_plane: f('bool cadaclysm_view_viewport_clip_plane(const CadaclysmView *view, uint32_t viewport, uint32_t slot, _Inout_ CadaclysmViewClipPlane *out)'),
    set_viewport_clip_mode: f('bool cadaclysm_view_set_viewport_clip_mode(CadaclysmView *view, uint32_t viewport, uint32_t mode)'),
    viewport_clip_mode: f('uint32_t cadaclysm_view_viewport_clip_mode(const CadaclysmView *view, uint32_t viewport)'),
    show_pmi: f('uint32_t cadaclysm_view_show_pmi(CadaclysmView *view, uint32_t item, const float *rgb)'),
    hide_pmi: f('bool cadaclysm_view_hide_pmi(CadaclysmView *view, uint32_t item)'),
    pmi_at: f('uint32_t cadaclysm_view_pmi_at(const CadaclysmView *view, uint32_t picked, uint32_t segment, _Out_ uint32_t *scene)'),
    set_pmi_highlight: f('bool cadaclysm_view_set_pmi_highlight(CadaclysmView *view, uint32_t item, uint32_t pmi, const float *rgb)'),
  };
}

// ---- the library choice --------------------------------------------------------------

function _fileName(base) {
  if (process.platform === 'win32') return `${base}.dll`;
  if (process.platform === 'darwin') return `lib${base}.dylib`;
  return `lib${base}.so`;
}

function _ancestors(dir) {
  const out = [];
  for (let d = dir; ; d = path.dirname(d)) { out.push(d); if (path.dirname(d) === d) return out; }
}

const LIBRARIES = Object.freeze({
  terminal: ['cadaclysm_terminal', 'CADACLYSM_TERMINAL_LIBRARY'],
  wgpu: ['cadaclysm_view', 'CADACLYSM_VIEW_LIBRARY'],
});

/** Where `which` ('terminal' or 'wgpu') is: `load({ library })`'s folder, its variable, the platform package,
 * beside this file, `lib/` or `target/{release,debug}` above it.
 * `override` and `here` stand in for the variable's value and this file's folder (tests). */
function _find(which, override = env[LIBRARIES[which][1]], here = host.here(import.meta.url)) {
  const [base, variable] = LIBRARIES[which];
  const name = _fileName(base);
  const chosen = loaded() ? backend().library : null;
  if (chosen && fs.existsSync(chosen)) {
    const dir = fs.statSync(chosen).isDirectory() ? chosen : path.dirname(chosen);
    if (fs.existsSync(path.join(dir, name))) return path.join(dir, name);
  }
  if (override) {
    let candidate = override;
    const isDir = fs.existsSync(candidate) && fs.statSync(candidate).isDirectory();
    if (isDir) candidate = path.join(candidate, name);
    if (fs.existsSync(candidate)) return candidate;
    // Python's words: the terminal's variable also says which file a directory lacks.
    throw new ViewError(`${variable}=${override} names nothing that exists`
      + (which === 'terminal' && isDir ? ` (no ${name} in that directory)` : ''));
  }
  const pkg = platformPackageDir();
  if (pkg && fs.existsSync(path.join(pkg, name))) return path.join(pkg, name);
  const searched = [path.join(here, name)];
  for (const a of _ancestors(here)) searched.push(path.join(a, 'lib', name));
  for (const a of _ancestors(here)) searched.push(path.join(a, 'target', 'release', name), path.join(a, 'target', 'debug', name));
  for (const candidate of searched) if (fs.existsSync(candidate)) return candidate;
  const missing = new ViewError(which === 'terminal'
    ? `no view library: the terminal library was not found (searched: ${searched.join(', ')}) `
      + '-- reinstall cadaclysm, set CADACLYSM_TERMINAL_LIBRARY to the library, or set CADACLYSM_VIEW'
    : `no view library: ${name} was not found (searched: ${searched.join(', ')}) `
      + `-- reinstall cadaclysm, set ${variable} to it, or useTerminal()`);
  missing.searched = searched;   // not found by the search (a variable naming nothing has none): the default may fall back
  throw missing;
}

/**
 * The default library's path, when nothing was chosen and CADACLYSM_VIEW is unset: on Windows
 * the GPU window library where it is found (the npm package ships it alone), else the terminal;
 * elsewhere the terminal, else the GPU window library. Only a library the search did not find
 * falls back: a CADACLYSM_VIEW_LIBRARY or CADACLYSM_TERMINAL_LIBRARY naming nothing is an error.
 * `platform` and `find` stand in for process.platform and `_find` (tests).
 */
function _findDefault(platform = process.platform, find = (which) => _find(which)) {
  const order = platform === 'win32' ? ['wgpu', 'terminal'] : ['terminal', 'wgpu'];
  const searched = [];
  for (const which of order) {
    try { return find(which); } catch (e) {
      if (!(e instanceof ViewError) || !e.searched) throw e;
      searched.push(e.searched.join(', '));
    }
  }
  throw new ViewError(`no view library: neither ${_fileName('cadaclysm_view')} nor the terminal library was found `
    + `(searched: ${searched.join('; ')}) -- reinstall cadaclysm, set CADACLYSM_VIEW_LIBRARY or `
    + 'CADACLYSM_TERMINAL_LIBRARY to a library, or set CADACLYSM_VIEW');
}

/** One loaded view library: `fn` is its function table, by the header's names less the prefix. */
class Library {
  constructor(fn, libraryPath) {
    const version = fn.abi_version();
    const major = version >>> 16, minor = version & 0xFFFF;
    if (major !== ABI_MAJOR || minor < ABI_MINOR) {
      throw new ViewError(`${libraryPath ?? 'view library'}: view ABI ${major}.${minor}, this wrapper needs ${ABI_MAJOR}.${ABI_MINOR} or a later ${ABI_MAJOR}.x`);
    }
    this.fn = fn;
    this.path = libraryPath;
    this.name = String(fn.name() ?? '');
  }
  /** 'wgpu' (cadaclysm_view), 'terminal' (cadaclysm_terminal), or 'other' (a library of your own) -- Python's `Library.kind`. */
  get kind() { return this.name.startsWith('cadaclysm-view ') ? 'wgpu' : this.name.startsWith('cadaclysm-terminal ') ? 'terminal' : 'other'; }
  lastError() { return String(this.fn.last_error() ?? ''); }
  /** The library's own reason, bare (Python's `_error`); `what` names the call for the reader of the code only. */
  failure(what) { return new ViewError(this.lastError() || 'the view library failed'); }
}

/** Throws `LoadError` before `load()`, and over the wasm (the view is native-only for now). */
function _gate() { if (backend().kind === 'wasm') viewModule(); }

function _load(libraryPath) {
  _gate();
  let l;
  try { l = koffi.load(libraryPath); } catch (e) { throw new ViewError(`${libraryPath}: could not load the view library: ${e.message}`); }
  // The ABI version before the rest, so a library missing a newer call says its version
  // rather than "no such symbol".
  let abi;
  try { abi = l.func('uint32_t cadaclysm_view_abi_version(void)'); } catch (_) {
    throw new ViewError(`${libraryPath}: not a view library (no abi version)`);
  }
  const version = abi();
  if (version >>> 16 !== ABI_MAJOR || (version & 0xFFFF) < ABI_MINOR) {
    throw new ViewError(`${libraryPath}: view ABI ${version >>> 16}.${version & 0xFFFF}, this wrapper needs ${ABI_MAJOR}.${ABI_MINOR} or a later ${ABI_MAJOR}.x`);
  }
  let fn;
  try { fn = _bind(l); } catch (e) { throw new ViewError(`${libraryPath}: not a view library: ${e.message}`); }
  return new Library(fn, libraryPath);
}

let _current = null;

/** Draw with the terminal library (the default off Windows) from now on. */
function useTerminal() { return _choose(_load(_find('terminal'))); }
// A TTF/OTF font for every view of the library in use: bytes (Uint8Array, Buffer or
// ArrayBuffer), or a file's path. Its id for showText's `font`; font 0 is the bundled Liberation Sans.
// Choose the library first (useWgpu/useTerminal/use): a font id belongs to the library that
// loaded it, and means nothing -- or another font -- to a library chosen afterwards.
function loadFont(font) {
  let bytes;
  if (typeof font === 'string') {
    try { bytes = fs.readFileSync(font); } catch (e) { throw new ViewError(`loadFont: cannot read ${JSON.stringify(font)}: ${e.code ?? e.message}`); }
  } else if (font instanceof ArrayBuffer) bytes = new Uint8Array(font);
  else if (font instanceof Uint8Array) bytes = font;
  else throw new ViewError(`loadFont: a path, a Uint8Array or an ArrayBuffer, not ${font === null ? 'null' : typeof font === 'object' ? font.constructor?.name ?? 'object' : typeof font}`);
  const lib = current();
  const id = lib.fn.load_font(bytes, bytes.length);
  if (!id) throw lib.failure('loadFont');
  return id;
}
/** Draw with the GPU window library, `cadaclysm_view`, from now on. */
function useWgpu() { return _choose(_load(_find('wgpu'))); }
/** Draw with the library at `library` -- or, for tests, a table of the header's functions by their short names. */
function use(library) {
  _gate();
  return _choose(typeof library === 'string' ? _load(library) : new Library(library, null));
}
/** The one way a library becomes the choice: any but the wgpu window's prints stills to stdout. */
function _choose(library) {
  _current = library;
  if (library.kind !== 'wgpu') _blockingStdio();
  return library;
}
/**
 * The library in use: the last `use*()`, else `CADACLYSM_VIEW` (`terminal`, `wgpu` or a path), else
 * the default: on Windows the GPU window library where found, else the terminal; elsewhere the
 * terminal, else the GPU window library.
 */
function current() {
  _gate();
  if (_current) return _current;
  const chosen = env.CADACLYSM_VIEW;
  if (chosen === 'wgpu') return useWgpu();
  if (chosen === 'terminal') return useTerminal();
  if (!chosen) return _choose(_load(_findDefault()));
  return use(chosen);
}

// ---- keeping windows live --------------------------------------------------------------

const _open = new Set();   // views with a window of the library's own, still open
let _timer = null;

/**
 * The timer's pump. A failing pump is reported once, and the window it failed on is let go
 * (closed state; its destroy is still owed to `close()`), so a persistent failure ends the
 * wait for windows as it does in Python's script-end wait instead of warning every 16 ms for
 * ever with the process held.
 */
function _tick() {
  try { pump(0); } catch (e) {
    process.emitWarning(e.message);
    for (const v of [..._open]) if (v._pumpFailed) v._markClosed();
    if (![..._open].some((v) => v._pointer !== null && !v._windowClosed) && _timer) { clearInterval(_timer); _timer = null; }
  }
}

function _watch(v) {
  _open.add(v);
  if (!_timer) {
    // ref'd on purpose: it holds the process. A pump error is warned, not thrown, from a timer.
    _timer = setInterval(_tick, 16);
  }
}

/** Blocks the thread `ms` milliseconds (pump's wait with no window of its own, pick's retry). */
function _sleep(ms) { if (ms > 0) Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms); }

/**
 * Handles every open window's events, draws what is owed, waits at most `timeoutMs` (on the
 * first window only), and answers how many windows are still open. With no window open it
 * just waits `timeoutMs`, so a loop around it does not spin (Python's `pump`). Every window's
 * state is taken (a closed one is marked closed) before a refusal is thrown. The timer calls
 * it every 16 ms; a script's own loop may too.
 */
function pump(timeoutMs = 0) {
  timeoutMs = Math.max(0, Number(timeoutMs) || 0);   // a negative wait is none, as Python's
  const alive = [..._open].filter((v) => v._pointer !== null && !v._windowClosed);
  if (alive.length === 0) {
    _sleep(timeoutMs);
    if (_timer) { clearInterval(_timer); _timer = null; }
    return 0;
  }
  const states = alive.map((v, i) => v._lib.fn.pump(v._pointer, i === 0 ? timeoutMs : 0));
  const errors = [];
  alive.forEach((v, i) => {
    if (states[i] === CLOSED) v._markClosed();
    else if (states[i] !== OPEN) { v._pumpFailed = true; errors.push(v._lib.failure('pump')); }
  });
  const open = [..._open].filter((v) => !v._windowClosed).length;
  if (open === 0 && _timer) { clearInterval(_timer); _timer = null; }
  if (errors.length) throw errors[0];
  return open;
}

// Every live view, weakly: `_release` walks it when a scene closes.
const _views = new Set();

/**
 * Removes every item that shows `obj` (a Scene -- directly, or through one of its nodes or
 * poses) from every live view, before `obj`'s handle is freed: `cadaclysm_view.h` requires a
 * shown scene to stay open until its item is removed or the view destroyed. A view whose
 * window the user closed is destroyed instead (the destroy it owed anyway), which drops every
 * item at once. `Scene.close()` calls this first. (Node runs one thread per module instance,
 * so Python's other-thread rule has nothing to guard here.)
 */
function _release(obj) {
  for (const ref of [..._views]) {
    const v = ref.deref();
    if (!v) { _views.delete(ref); continue; }
    if (v._pointer === null) continue;
    const showing = [...v._items.values()].filter((i) => i.shown === obj || i.shown?.scene === obj);
    if (showing.length === 0) continue;
    if (v._windowClosed) v.close();
    else for (const item of showing) item.remove();
  }
}

const _finalizer = new FinalizationRegistry(({ fn, pointer }) => { try { fn.destroy(pointer); } catch (_) { /* exiting */ } });

// ---- helpers ---------------------------------------------------------------------------

const _f32 = (a) => (a == null ? null : a instanceof Float32Array ? a : Float32Array.from(a));
const _u32 = (a) => (a == null ? null : a instanceof Uint32Array ? a : Uint32Array.from(a));
/**
 * A colour's numbers (Python's `_colour`): text -- '#rgb', '#rrggbb' or a CSS colour name, any
 * case -- read by the library's own `cadaclysm_view_parse_colour` (three, in 0..1; a ViewError
 * with the library's message where it is no colour), anything else as given. `lib`: the view's
 * library; none, the one in use.
 */
function _colour(value, lib = null) {
  if (typeof value === 'string') {
    const library = lib ?? current();
    const out = new Float32Array(3);
    if (!library.fn.parse_colour(value, out)) throw new ViewError(library.lastError() || `colour ${JSON.stringify(value)}`);
    return Array.from(out);
  }
  return Array.from(value);
}
/** Exactly three numbers as floats (Python's `_f32(rgb, 3)`: C reads three); text through `_colour`. */
function _rgb(rgb, what = 'rgb', lib = null) {
  if (rgb == null) return null;
  const v = _colour(rgb, lib);
  if (v.length !== 3) throw new ViewError(`${what}: 3 numbers, not ${v.length}`);
  return Float32Array.from(v);
}
/** Text, or three or four numbers, as four floats (alpha 1 where there is none). */
function _rgba(c, what = 'rgba', lib = null) {
  if (c == null) return null;
  const v = _colour(c, lib);
  if (v.length !== 3 && v.length !== 4) throw new ViewError(`${what}: 3 or 4 numbers, not ${v.length}`);
  return Float32Array.from([v[0], v[1], v[2], v.length > 3 ? v[3] : 1]);
}
/** Exactly `n` numbers as doubles (a matrix: C reads sixteen). */
function _doubles(a, n, what) {
  if (a == null) return null;
  const v = Array.from(a);
  if (v.length !== n) throw new ViewError(`${what}: ${n} numbers, not ${v.length}`);
  return Float64Array.from(v);
}
/** A material's name as its CADACLYSM_VIEW_MATERIAL_* number; a TypeError naming it (showSolid's words). */
function _material(material, what) {
  if (typeof material !== 'string' || !Object.hasOwn(MATERIAL, material)) {
    throw new TypeError(`${what}: material '${material}' is not 'default', 'plastic', 'metal', 'matte', 'paint', 'brushed' or 'glass'`);
  }
  return MATERIAL[material];
}
/**
 * showInstances' and setInstances' placements (sixteen numbers each, column-major) as one run of doubles, and
 * `colours` (null, or one colour or null a placement) as three floats each -- a negative red for none of its own.
 */
function _instances(placements, colours, what, lib) {
  const list = Array.from(placements ?? []);
  const flat = new Float64Array(16 * list.length);
  list.forEach((m, k) => {
    const v = Array.from(m ?? []);
    if (v.length !== 16) throw new ViewError(`${what}: placement ${k}: 16 numbers, not ${v.length}`);
    flat.set(v, 16 * k);
  });
  let rgb = null;
  if (colours != null) {
    const c = Array.from(colours);
    if (c.length !== list.length) throw new ViewError(`${what}: ${list.length} placements but ${c.length} colours`);
    rgb = new Float32Array(3 * c.length);
    c.forEach((e, k) => rgb.set(e == null ? [-1, 0, 0] : _rgb(e, `${what} colour ${k}`, lib), 3 * k));
  }
  return { flat, count: list.length, rgb };
}
/** Exactly three numbers as an array (showDecal's centre and axes). */
function _vec3(a, what) {
  const v = Array.from(a ?? []);
  if (v.length !== 3) throw new ViewError(`showDecal: ${what} is 3 numbers, not ${v.length}`);
  return v;
}
/** A missing argument's ViewError. */
function _need(what) { throw new ViewError(`${what}: three numbers, not nothing`); }
/** A u32 argument: a whole number in 0..4294967295, or a ViewError naming `what`. */
function _u32Of(n, what) {
  if (typeof n !== 'number' || !Number.isInteger(n) || n < 0 || n > 0xFFFFFFFF) throw new ViewError(`${what}: ${typeof n === 'number' ? n : typeof n} is not a u32`);
  return n;
}
/** One AnimationBinding as koffi's struct: `{ target, item, node }` or `[target, item, node?]`; item an Item or id, node a Node or index. */
function _binding(b, k) {
  const [target, item, node] = Array.isArray(b) ? b : [b?.target, b?.item, b?.node];
  const at = `binding ${k}`;
  if (b == null || typeof b !== 'object' || (Array.isArray(b) && (b.length < 2 || b.length > 3))) throw new ViewError(`${at}: { target, item, node? } or [target, item, node?]`);
  if (typeof target !== 'string') throw new ViewError(`${at}: target is a string, not ${typeof target}`);
  if (target.includes('\0')) throw new ViewError(`${at}: target holds a NUL`);
  return { target, item: _u32Of(item?.id ?? item, `${at}: item`), node: node == null ? ALL_NODES : _u32Of(node.index ?? node, `${at}: node`) };
}
/**
 * koffi hands an empty typed array to C as NULL, which the library reads as "none" (no
 * transforms: the rest pose; no segments: refused). Python hands it an empty array, so an empty
 * list goes as a one-element stand-in; the count passed stays 0.
 */
const _nonNull = (a) => (a.length ? a : new a.constructor(1));
/** A material uniform's value (1.41): a number, or an array of numbers. */
function _materialValue(value, name) {
  if (typeof value === 'number') return value;
  if (value != null && typeof value !== 'string' && typeof value[Symbol.iterator] === 'function') {
    const list = Array.from(value, Number);
    if (list.every(Number.isFinite)) return list;
  }
  throw new TypeError(`material value '${name}': a number or an array of numbers, not ${_kind(value)}`);
}
/**
 * The arrays `cadaclysm_view_show_profiles` reads for one profile or a list: `beziers` (all profiles end to end,
 * doubles), `segments` (per Bezier, its segment in its profile) and `counts` (Beziers per profile); a ViewError
 * for anything else or for none.
 */
function _profileArrays(profiles) {
  const list = Array.isArray(profiles) ? profiles : [profiles];
  if (!list.every((p) => typeof p?.beziers === 'function' && typeof p?.bezierSegments === 'function')) throw new ViewError('showProfiles takes profiles');
  if (list.length === 0) throw new ViewError('showProfiles: no profiles');
  const beziers = list.map((p) => Float64Array.from(p.beziers()));
  const segs = list.map((p) => Array.from(p.bezierSegments()));
  beziers.forEach((b, i) => {
    if (b.length !== 16 * segs[i].length) throw new ViewError(`showProfiles: profile ${i}: ${b.length} Bezier numbers for ${segs[i].length} segment indices`);
  });
  return { beziers: Float64Array.from(beziers.flatMap((b) => Array.from(b))),
    segments: Uint32Array.from(segs.flat()),
    counts: Uint32Array.from(beziers.map((b) => b.length / 16)) };
}
/** Whether `c` reads as a kernel NurbsCurve: its degree, control points, weights and knots (getters or methods). */
function _isNurbs(c) {
  return c != null && typeof c === 'object' && c.degree !== undefined && c.controlPoints !== undefined && c.weights !== undefined && c.knots !== undefined;
}
/** A NurbsCurve's member, whether the kernel gives it as a getter (a value) or a method. */
const _member = (c, name) => (typeof c[name] === 'function' ? c[name]() : c[name]);
/**
 * The arrays `cadaclysm_view_show_nurbs` reads for one curve or a list: `degrees`, `counts` (control points a
 * curve), `controls` (x y z w a point, curves end to end) and `knots`; a ViewError for anything else or for none.
 */
function _nurbsArrays(curves) {
  const list = Array.isArray(curves) ? curves : [curves];
  if (!list.every(_isNurbs)) throw new ViewError('showNurbs takes NURBS curves');
  if (list.length === 0) throw new ViewError('showNurbs: no curves');
  const degrees = [], counts = [], controls = [], knots = [];
  list.forEach((c, i) => {
    const pts = Array.from(_member(c, 'controlPoints')), w = Array.from(_member(c, 'weights')), ks = Array.from(_member(c, 'knots'));
    const degree = _member(c, 'degree');
    const refuse = (why) => { throw new ViewError(`showNurbs: curve ${i}: ${why}`); };
    if (!Number.isInteger(degree) || degree < 0 || degree > 0xFFFFFFFF) refuse(`degree ${degree}`);
    if (pts.length === 0) refuse('no control points');
    if (pts.some((p) => p == null || p.length < 3 || !(typeof p[0] === 'number' && typeof p[1] === 'number' && typeof p[2] === 'number'))) refuse('a control point is not 3 numbers');
    if (w.length !== pts.length) refuse(`${w.length} weights for ${pts.length} control points`);
    if (ks.length !== pts.length + degree + 1) refuse(`${ks.length} knots, not ${pts.length + degree + 1} (control points + degree + 1)`);
    degrees.push(degree);
    counts.push(pts.length);
    pts.forEach((p, j) => controls.push(p[0], p[1], p[2], w[j]));
    for (const k of ks) knots.push(k);
  });
  return { degrees: Uint32Array.from(degrees), counts: Uint32Array.from(counts), controls: Float64Array.from(controls), knots: Float64Array.from(knots) };
}
/** A whole number of `unit`-float records: segments, curves. */
function _floatsOf(a, unit, what, noun) {
  const f = _f32(a);
  if (f.length % unit) throw new ViewError(`${what}: ${unit} numbers a ${noun}, not ${f.length}`);
  return f;
}
// Text for a C string: a NUL would end it early, so it is refused rather than cut.
function _textOf(text, what) {
  if (typeof text !== 'string') throw new ViewError(`${what}: text is a string, not ${typeof text}`);
  if (text.includes('\0')) throw new ViewError(`text ${JSON.stringify(text)}: a NUL character cannot be shown (the C string ends there)`);
  return text;
}

// `n` finite numbers, as an array koffi copies into a fixed array field. Only an array or a
// typed array: a string is array-like too, and "123" would otherwise be [1, 2, 3].
function _fixed(values, n, what) {
  if (!Array.isArray(values) && !(ArrayBuffer.isView(values) && !(values instanceof DataView))) {
    throw new ViewError(`${what}: ${n} finite numbers, not ${_kind(values)}`);
  }
  const a = Array.from(values, Number);
  if (a.length !== n || !a.every(Number.isFinite)) throw new ViewError(`${what}: ${n} finite numbers`);
  return a;
}
/** A `[tool, gcode]` (or `{ tool, gcode }`) as CadaclysmViewProgram, refused as Python's `_program` refuses. */
function _program(p) {
  const [tool, gcode] = Array.isArray(p) ? p : [p?.tool, p?.gcode];
  if (tool == null || ['number', 'shape', 'diameter'].some((k) => tool[k] == null)) throw new ViewError('showMachining: tool needs number, shape and diameter');
  if (!Number.isInteger(Number(tool.number))) throw new ViewError(`showMachining: tool number ${tool.number} is not a whole number`);
  if (Math.trunc(Number(tool.number)) < 0) throw new ViewError(`showMachining: tool number ${tool.number} is negative`);
  if (!Object.hasOwn(TOOL_SHAPES, tool.shape)) throw new ViewError(`showMachining: shape '${tool.shape}': one of ${Object.keys(TOOL_SHAPES).join(', ')}`);
  return {
    size: SIZE('CadaclysmViewProgram'), tool_number: Math.trunc(Number(tool.number)), tool_shape: TOOL_SHAPES[tool.shape],
    tool_diameter: Number(tool.diameter), tool_flute_length: Number(tool.flute_length ?? 0), tool_angle: Number(tool.angle ?? 0),
    tool_corner_radius: Number(tool.corner_radius ?? 0), gcode: String(gcode),
  };
}

/** A part's `{ positions, indices }` (or `[positions, indices]`) checked as Python's `_part_arrays`. */
function _part(part) {
  const [positions, indices] = Array.isArray(part) ? part : [part?.positions, part?.indices];
  const flat = (a) => Array.from(a ?? []).flatMap((e) => (typeof e === 'number' ? [e] : Array.from(e ?? [])));
  const p = _f32(flat(positions));
  const raw = flat(indices);
  if (raw.some((k) => !Number.isInteger(Number(k)))) throw new ViewError('showMachining: part indices must be whole numbers');
  if (raw.some((k) => k < 0)) throw new ViewError('showMachining: part indices must not be negative');
  if (p.length % 3) throw new ViewError(`showMachining: part positions: ${p.length} numbers is not a whole number of x y z triples`);
  if (raw.length % 3) throw new ViewError(`showMachining: part indices: ${raw.length} is not a whole number of triangles`);
  const vertices = p.length / 3;
  let top = -1;
  for (const k of raw) if (k > top) top = k;
  if (top >= vertices) throw new ViewError(`showMachining: part indices: ${top} is past the last of ${vertices} vertices`);
  return { p, i: Uint32Array.from(raw), vertices };
}

// A number showText copies into a float field: finite, or refused naming the field.
function _finite(value, what) {
  if (typeof value !== 'number' || !Number.isFinite(value)) throw new ViewError(`${what}: a finite number, not ${_kind(value)}`);
  return value;
}
// What a refused value was, for the message.
function _kind(value) {
  if (value === null) return 'null';
  if (typeof value === 'number' || typeof value === 'string') return JSON.stringify(value) ?? String(value);
  if (typeof value === 'object') return value.constructor?.name ?? 'object';
  return typeof value;
}
// A font id from loadFont (0 = the bundled font): a whole number the u32 field holds.
function _fontId(font) {
  if (!Number.isInteger(font) || font < 0 || font > 0xFFFFFFFF) throw new ViewError(`showText font: a font id from loadFont (a whole number, 0 or more), not ${_kind(font)}`);
  return font;
}
function _name(table, value, what) {
  if (!(value in table)) throw new ViewError(`${what} ${JSON.stringify(value)}: one of ${Object.keys(table).join(', ')}`);
  return table[value];
}
/** A ramp's CADACLYSM_VIEW_RAMP_* code by name (RAMPS; 'cool_warm' spelled either way). */
function _ramp(ramp, what) {
  const key = typeof ramp === 'string' ? ramp.replace(/_/g, '-') : ramp;
  if (typeof key !== 'string' || !Object.hasOwn(RAMPS, key)) {
    throw new ViewError(`${what}: ramp ${JSON.stringify(ramp)}: one of ${Object.keys(RAMPS).filter((k) => k !== 'gray').join(', ')}`);
  }
  return RAMPS[key];
}
/**
 * 1.45: the colour (`[r, g, b]`, 0..1) `value` takes on `ramp` ('rainbow', 'viridis', 'grey', 'cool-warm') from
 * `low`, the ramp's start, to `high`, its end -- what `View.showFeMesh` paints a node of that value. Past the range
 * clamped, NaN grey, `low === high` the ramp's middle. No view needed: the library in use answers. An unknown ramp
 * or a range not finite or reversed throws.
 */
function rampColour(value, low, high, ramp = 'rainbow') {
  const code = _ramp(ramp, 'rampColour');
  const lib = current();
  const out = new Float32Array(3);
  if (!lib.fn.ramp_colour(code, Number(low), Number(high), Number(value), out)) throw new ViewError(lib.lastError() || 'rampColour: refused');
  return [out[0], out[1], out[2]];
}
/** compushady's native struct of `size` bytes: a Uint8Array/Buffer/ArrayBuffer as it is, or what `obj.exportNative()` gives. */
function _nativeBytes(obj, what, size) {
  let data = obj != null && typeof obj.exportNative === 'function' ? obj.exportNative() : obj;
  if (data instanceof ArrayBuffer) data = new Uint8Array(data);
  if (!(data instanceof Uint8Array) || data.length !== size) {
    throw new ViewError(`${what}: ${size} bytes of compushady's export_native(), or an object whose exportNative() gives them`);
  }
  return Uint8Array.from(data);
}
/** A CadaclysmViewNativeTexture of a NativeResource's 40 bytes (or an object with exportNative()), its size and format given or its own. */
function _nativeTexture(texture, what, state, width, height, format, layers = 1) {
  const raw = _nativeBytes(texture, what, NATIVE_RESOURCE_BYTES);
  const dv = new DataView(raw.buffer, raw.byteOffset, raw.byteLength);
  const w = width ?? texture?.width, h = height ?? texture?.height, f = format ?? texture?.format;
  for (const [n, x] of [['width', w], ['height', h], ['format', f]]) {
    if (!_pixels(x)) throw new ViewError(`${what}: a ${n} (given, or the texture's own), not ${_kind(x)}`);
  }
  return {
    version: dv.getUint32(0, true), state: _name(NATIVE_STATES, state, `${what} state`),
    handles: [dv.getBigUint64(8, true), dv.getBigUint64(16, true)], offset: dv.getBigUint64(24, true),
    width: w, height: h, layers, format: f,
  };
}
const _noTexture = () => ({ version: 0, state: 0, handles: [0n, 0n], offset: 0n, width: 0, height: 0, layers: 0, format: 0 });

const _CRC = (() => {
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; }
  return t;
})();
function _crc32(bytes) { let c = 0xFFFFFFFF; for (const b of bytes) c = _CRC[(c ^ b) & 0xFF] ^ (c >>> 8); return (c ^ 0xFFFFFFFF) >>> 0; }

/** RGBA8 rows from the top as a PNG: the signature, IHDR, one zlib IDAT, IEND. */
function _png(width, height, rgba) {
  const stride = width * 4;
  const raw = Buffer.alloc((stride + 1) * height);
  for (let y = 0; y < height; y++) Buffer.from(rgba.buffer, rgba.byteOffset + y * stride, stride).copy(raw, y * (stride + 1) + 1);
  const chunk = (type, data) => {
    const body = Buffer.concat([Buffer.from(type, 'ascii'), data]);
    const head = Buffer.alloc(4); head.writeUInt32BE(data.length);
    const tail = Buffer.alloc(4); tail.writeUInt32BE(_crc32(body));
    return Buffer.concat([head, body, tail]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0); ihdr.writeUInt32BE(height, 4); ihdr[8] = 8; ihdr[9] = 6;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr),
    chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}

// ---- View and Item ---------------------------------------------------------------------

/** One thing a view shows. It holds the object it shows, so a solid or scene dropped by the caller stays drawable. */
class Item {
  constructor(v, id, shown) { this.view = v; this.id = id; this.shown = shown; }
  _ok(ok, what) { if (!ok) throw this.view._lib.failure(what); }
  remove() {
    this._ok(this.view._lib.fn.remove(this.view._live('cadaclysm_view_remove'), this.id), 'remove');
    this.view._items.delete(this.id);
    this.shown = null;
  }
  /**
   * Poses a shown scene: one world transform per node (sixteen numbers each, column-major,
   * `Pose.rawTransform`'s layout -- every node of the scene, in index order), drawn in place
   * of each node's rest transform. null restores the rest pose.
   */
  setNodeTransforms(transforms) {
    if (transforms == null) { this._ok(this.view._lib.fn.set_node_transforms(this.view._live('cadaclysm_view_set_node_transforms'), this.id, null, 0), 'setNodeTransforms'); return; }
    const list = Array.from(transforms);
    const flat = new Float64Array(16 * list.length);
    list.forEach((m, k) => {
      if (m.length !== 16) throw new ViewError(`transform ${k}: 16 numbers, not ${m.length}`);
      flat.set(m, 16 * k);
    });
    this._ok(this.view._lib.fn.set_node_transforms(this.view._live('cadaclysm_view_set_node_transforms'), this.id, _nonNull(flat), list.length), 'setNodeTransforms');
  }
  setColour(rgb) {
    const c = _rgb(rgb, 'setColour', this.view._lib);
    if (!c) throw new ViewError('setColour: 3 numbers, not none');
    this._ok(this.view._lib.fn.set_colour(this.view._live('cadaclysm_view_set_colour'), this.id, c), 'setColour');
  }
  /** Sixteen numbers, column-major, or null to put it back. */
  setPlacement(matrix) {
    this._ok(this.view._lib.fn.set_placement(this.view._live('cadaclysm_view_set_placement'), this.id, _doubles(matrix, 16, 'setPlacement')), 'setPlacement');
  }
  /**
   * `faces` (pick numbers) coloured by `rgba`: one colour a face -- text, or 3 or 4 numbers (the
   * alpha is not drawn; text and 3 numbers mean alpha 1) -- or four numbers a face, flat; `faces`
   * null clears every one.
   */
  setFaceColours(faces, rgba) {
    const f = _u32(faces);
    if (f == null) { this._ok(this.view._lib.fn.set_face_colours(this.view._live('cadaclysm_view_set_face_colours'), this.id, null, null, 0), 'setFaceColours'); return; }
    const lib = this.view._lib;
    const c = _f32(Array.from(rgba ?? []).flatMap((e) => (typeof e === 'number' ? [e] : Array.from(_rgba(e, 'setFaceColours', lib)))));
    if (c.length !== 4 * f.length) throw new ViewError(`setFaceColours: ${4 * f.length} numbers (rgba, 4 a face), not ${c.length}`);
    this._ok(this.view._lib.fn.set_face_colours(this.view._live('cadaclysm_view_set_face_colours'), this.id, _nonNull(f), _nonNull(c), f.length), 'setFaceColours');
  }
  /** The text item's string replaced, nothing else changed (cadaclysm_view_set_text). */
  setText(text) {
    const t = _textOf(text, 'setText');
    this._ok(this.view._lib.fn.set_text(this.view._live('cadaclysm_view_set_text'), this.id, t), 'setText');
  }
  frame() { this._ok(this.view._lib.fn.frame(this.view._live('cadaclysm_view_frame'), this.id), 'frame'); }
  setXray(on) { this._ok(this.view._lib.fn.set_xray(this.view._live('cadaclysm_view_set_xray'), this.id, Boolean(on)), 'setXray'); }
  /** Draws the item's lines in its own dash, in points; `null` (or a dash of 0) is solid. */
  setLineStyle(style) {
    const dash = style == null ? 0 : Number(style.dash);
    const gap = style == null ? 0 : Number(style.gap);
    this._ok(this.view._lib.fn.set_line_style(this.view._live('cadaclysm_view_set_line_style'), this.id, dash, gap), 'setLineStyle');
  }
  /**
   * 1.42: a lines or curves item's lines `width` points wide, scaled like a point's size; 0 (or no width) is
   * the default, 1, at most 64. Wider than a point, a lines item's segments are round-capped, and a pick reaches
   * the whole width. A negative, NaN or infinite width, one past 64, or an item of another kind is refused.
   */
  setLineWidth(width) {
    const w = width == null ? 0 : Number(width);
    this._ok(this.view._lib.fn.set_line_width(this.view._live('cadaclysm_view_set_line_width'), this.id, w), 'setLineWidth');
  }
  /** A points item's marker: `{shape: 'disc'|'ring'|'square'|'diamond', hollow}`. */
  setPointStyle({ shape = 'disc', hollow = false } = {}) {
    const s = POINT_SHAPES.indexOf(shape);
    if (s < 0) throw new TypeError(`setPointStyle: '${shape}' is not 'disc', 'ring', 'square' or 'diamond'`);
    this._ok(this.view._lib.fn.set_point_style(this.view._live('cadaclysm_view_set_point_style'), this.id, s, Boolean(hollow)), 'setPointStyle');
  }
  /** One state a point: names ('normal', 'hover', 'selected', 'first') or numbers 0..3. */
  setPointStates(states) {
    const codes = Uint8Array.from(Array.from(states, (s) => {
      const c = typeof s === 'number' ? s : POINT_STATES.indexOf(s);
      if (!(c >= 0 && c <= 3)) throw new TypeError(`setPointStates: '${s}' is not 'normal', 'hover', 'selected' or 'first'`);
      return c;
    }));
    this._ok(this.view._lib.fn.set_point_states(this.view._live('cadaclysm_view_set_point_states'), this.id, _nonNull(codes), codes.length), 'setPointStates');
  }
  /** 1.29: replaces a lines item's segments (six numbers each) in place; an empty list empties it. */
  setLines(segments) {
    const s = _floatsOf(segments, 6, 'setLines', 'segment');
    this._ok(this.view._lib.fn.set_lines(this.view._live('cadaclysm_view_set_lines'), this.id, _nonNull(s), s.length / 6), 'setLines');
  }
  /** 1.29: replaces a curves item's Beziers (sixteen numbers each) in place. */
  setCurves(beziers) {
    const b = _floatsOf(beziers, 16, 'setCurves', 'curve');
    this._ok(this.view._lib.fn.set_curves(this.view._live('cadaclysm_view_set_curves'), this.id, _nonNull(b), b.length / 16), 'setCurves');
  }
  /** 1.29: replaces a points item's positions (three numbers each); the point states stay by index. */
  setPoints(positions) {
    const p = _floatsOf(positions, 3, 'setPoints', 'point');
    this._ok(this.view._lib.fn.set_points(this.view._live('cadaclysm_view_set_points'), this.id, _nonNull(p), p.length / 3), 'setPoints');
  }
  /** 1.29: moves a mesh item's vertices in place (same count); null normals are recomputed. */
  setMeshPositions(positions, normals = null) {
    const p = _floatsOf(positions, 3, 'setMeshPositions', 'vertex');
    const n = normals == null ? null : _floatsOf(normals, 3, 'setMeshPositions normals', 'normal');
    if (n !== null && n.length !== p.length) throw new ViewError(`setMeshPositions: ${p.length / 3} positions but ${n.length / 3} normals`);
    this._ok(this.view._lib.fn.set_mesh_positions(this.view._live('cadaclysm_view_set_mesh_positions'), this.id, _nonNull(p), n === null ? null : _nonNull(n), p.length / 3), 'setMeshPositions');
  }
  /**
   * 1.30: points a 'point' snap lands on -- `[[x, y, z], ...]` or flat, in the coordinates the item was
   * shown in, moving with its node 0 -- each answering `label` (at most 31 bytes of UTF-8; null or '':
   * 'point'). No points clear them; they also go with the item's removal. A null label goes to the
   * library as NULL, never as ''. A count not a multiple of three and a label holding a NUL are refused
   * before the call; the library refuses text, glyph, image and machining items, a label past 31
   * bytes and a value that is not finite, in its own words. The terminal library refuses it.
   */
  setSnapPoints(points, label = null) {
    const flat = ArrayBuffer.isView(points) ? points : Array.from(points ?? [], (e) => (typeof e === 'number' ? [e] : Array.from(e))).flat();
    const p = _floatsOf(flat, 3, 'setSnapPoints', 'point');
    if (label !== null && typeof label !== 'string') throw new ViewError(`setSnapPoints label: text or null, not ${_kind(label)}`);
    if (label !== null && label.includes('\0')) throw new ViewError(`snap point label ${JSON.stringify(label)}: a NUL character cannot be shown (the C string ends there)`);
    this._ok(this.view._lib.fn.set_snap_points(this.view._live('cadaclysm_view_set_snap_points'), this.id, p.length ? p : null, p.length / 3, label), 'setSnapPoints');
  }
  /** Draws the item after every other, depth testing off; picked ahead of what is under it. */
  setOnTop(on = true) {
    this._ok(this.view._lib.fn.set_on_top(this.view._live('cadaclysm_view_set_on_top'), this.id, Boolean(on)), 'setOnTop');
  }
  /** How its lines and points draw where a surface hides them: 'off' (an item shows with it until set), 'solid' or 'dashed'. */
  setOccluded(mode) {
    if (typeof mode !== 'string' || !Object.hasOwn(OCCLUDED, mode)) throw new TypeError(`setOccluded: '${mode}' is not 'off', 'solid' or 'dashed'`);
    this._ok(this.view._lib.fn.set_occluded(this.view._live('cadaclysm_view_set_occluded'), this.id, OCCLUDED[mode]), 'setOccluded');
  }
  /**
   * The item's finish: 'gloss' (an item shows with this until it is set) -- under the showroom
   * lighting a clear coat mirroring the room, silver at a grazing angle -- 'satin' (a weaker,
   * blurred coat) or 'matte' (no mirror, a faint sheen: rubber, cloth). Uploads the scene again,
   * as a show does: set it as each item is shown rather than over a finished scene item by item.
   */
  setFinish(finish) {
    if (typeof finish !== 'string' || !Object.hasOwn(FINISH, finish)) throw new TypeError(`setFinish: '${finish}' is not 'gloss', 'satin' or 'matte'`);
    this._ok(this.view._lib.fn.set_finish(this.view._live('cadaclysm_view_set_finish'), this.id, FINISH[finish]), 'setFinish');
  }
  /**
   * 1.40: shaded in `material` -- 'default', 'plastic', 'metal', 'matte', 'paint', 'brushed' or 'glass' -- at
   * `opacity` 0..1 (1 opaque): any shaded item, a mesh, a scene, a solid or an instanced item. The opacity scales
   * the alphas the item was shown with. Uploads again, as a show does. Another material is a TypeError; the
   * library refuses an item it does not shade and an opacity outside 0..1, in its own words.
   */
  setLook(material = 'default', opacity = 1) {
    const code = _material(material, 'setLook');
    this._ok(this.view._lib.fn.set_look(this.view._live('cadaclysm_view_set_look'), this.id, code, opacity), 'setLook');
  }
  /**
   * 1.40: this instanced item's (`View.showInstances`) placements and colours replaced, its mesh kept: sixteen
   * numbers a placement, column-major; `colours` null, or one colour (or null: the item's own) a placement.
   * The library refuses an item that is not instanced and a placement that does not fit.
   */
  setInstances(placements, colours = null) {
    const { flat, count, rgb } = _instances(placements, colours, 'setInstances', this.view._lib);
    this._ok(this.view._lib.fn.set_instances(this.view._live('cadaclysm_view_set_instances'), this.id, count ? flat : null, count, rgb), 'setInstances');
  }
  /** 1.40: how many instances this item draws; null where it is not an instanced item. */
  instanceCount() {
    const n = Number(this.view._lib.fn.instance_count(this.view._live('cadaclysm_view_instance_count'), this.id));
    return n < 0 ? null : n;
  }
  /**
   * Draws its edges in `rgb` (text, or three numbers in 0..1), over the view's `setEdgeColour`,
   * the item's colour and a solid's own edge paint; null takes the view's colour again.
   */
  setEdgeColour(rgb) { this._lineColour(LINE_LAYERS.edges, rgb, 'setEdgeColour'); }
  /** Its curves in `rgb`, over the view's `setCurveColour` and its colour; null clears. */
  setCurveColour(rgb) { this._lineColour(LINE_LAYERS.curves, rgb, 'setCurveColour'); }
  /** Its isocurves in `rgb`, over the view's `setIsocurveColour` and its colour; null clears. */
  setIsocurveColour(rgb) { this._lineColour(LINE_LAYERS.isocurves, rgb, 'setIsocurveColour'); }
  _lineColour(layer, rgb, what) {
    this._ok(this.view._lib.fn.set_item_line_colour(this.view._live('cadaclysm_view_set_item_line_colour'), this.id, layer, _rgb(rgb, what, this.view._lib)), what);
  }
  /**
   * The user layer it is on, 0..31 (every item starts on 0): it draws while the layer is on
   * (`View.setUserLayer`) and in the viewports whose `layerMask` has its bit. A layer past 31 is refused.
   */
  setUserLayer(layer) { this._ok(this.view._lib.fn.set_item_layer(this.view._live('cadaclysm_view_set_item_layer'), this.id, layer), 'setUserLayer'); }
  /** Shown or hidden (view ABI 1.27): a hidden item draws nothing, is never picked or snapped and is left out of `frame`; it shows only while its layer is on too. */
  setVisible(visible) { this._ok(this.view._lib.fn.set_item_visible(this.view._live('cadaclysm_view_set_item_visible'), this.id, Boolean(visible)), 'setVisible'); }
  /**
   * The nodes drawn as ghosts (x-ray), each a node index or a Node (view ABI 1.27); the set replaces the
   * item's previous ghosts, and null or an empty list clears them.
   */
  setNodeGhosts(nodes) {
    const list = nodes == null ? null : Array.from(nodes, (n, k) => _u32Of(n?.index ?? n, `setNodeGhosts: node ${k}`));
    this._ok(this.view._lib.fn.set_node_ghosts(this.view._live('cadaclysm_view_set_node_ghosts'), this.id, list === null || list.length === 0 ? null : Uint32Array.from(list), list === null ? 0 : list.length), 'setNodeGhosts');
  }
  setNodeVisible(node, on) { this._ok(this.view._lib.fn.set_node_visible(this.view._live('cadaclysm_view_set_node_visible'), this.id, node, Boolean(on)), 'setNodeVisible'); }
  setNodeColour(node, rgba) { this._ok(this.view._lib.fn.set_node_color(this.view._live('cadaclysm_view_set_node_color'), this.id, node, _rgba(rgba, 'setNodeColour', this.view._lib)), 'setNodeColour'); }
  /** Tint `node` toward `rgba`'s colour by its alpha; null clears. */
  setNodeHighlight(node, rgba) { this._ok(this.view._lib.fn.set_node_highlight(this.view._live('cadaclysm_view_set_node_highlight'), this.id, node, _rgba(rgba, 'setNodeHighlight', this.view._lib)), 'setNodeHighlight'); }
  frameNode(node) { this._ok(this.view._lib.fn.frame_node(this.view._live('cadaclysm_view_frame_node'), this.id, node), 'frameNode'); }
  /**
   * Draws this scene item's PMI (view ABI 1.35): every PMI item's presentation polylines as one line
   * item in `rgb` (null: a drafting blue), on top of the parts, and each item's callout as a label, in
   * the document's coordinates. Showing it again replaces it (a new colour); removing the item removes
   * it. The number of PMI items the scene has (0 for a file with none: nothing is drawn); the library's
   * reason is thrown where the item is no shown scene or the reader has no PMI.
   */
  showPmi(rgb = null) {
    const lib = this.view._lib;
    const n = lib.fn.show_pmi(this.view._live('cadaclysm_view_show_pmi'), this.id, _rgb(rgb, 'showPmi', lib));
    if (n === PMI_NONE) throw lib.failure('showPmi');
    return n;
  }
  /** Takes away the PMI `showPmi` drew, and its highlight (1.35): false where none is drawn. */
  hidePmi() { return Boolean(this.view._lib.fn.hide_pmi(this.view._live('cadaclysm_view_hide_pmi'), this.id)); }
  /**
   * Lights PMI item `index` (as the reader numbers it and `View.pmiAt` answers it) in `rgb` (null:
   * orange) (1.35): the faces and edges it targets, over the part, and its own lines and label. One
   * item is lit at a time; `index` null clears. Refused where no PMI is drawn (`showPmi` first) or
   * `index` is past the last.
   */
  setPmiHighlight(index, rgb = null) {
    const i = index == null ? PMI_NONE : _u32Of(index, 'setPmiHighlight: index');
    const lib = this.view._lib;
    this._ok(lib.fn.set_pmi_highlight(this.view._live('cadaclysm_view_set_pmi_highlight'), this.id, i, _rgb(rgb, 'setPmiHighlight', lib)), 'setPmiHighlight');
  }
}

/**
 * An overlay shown (view ABI 1.24): a shape, text or an image hung from an anchor of the window
 * ('top-left', 'top', 'top-right', 'left', 'centre', 'right', 'bottom-left', 'bottom' or
 * 'bottom-right'), drawn over everything, untouched by the camera. `remove`, `setUserLayer`,
 * `setColour` (a shape's fill and stroke, or text's glyphs, in place) and, for text, `setText` work
 * as on any item; the item calls that mean nothing for an overlay (`setColour` on an image,
 * `setPlacement`, `setXray`, `frame`, ...) throw, saying it is an overlay.
 */
class Overlay extends Item {
  constructor(v, id, shown, anchor) { super(v, id, shown); this.anchor = anchor; }
  /**
   * Moved to `x`, `y` pixels inward from its anchor (cadaclysm_view_move_overlay) -- cheap, for a
   * HUD element that moves every frame -- or hung from `anchor` instead where one is given.
   */
  moveTo(x, y, anchor = null) {
    const a = anchor ?? this.anchor;
    const code = _name(ALIGN, a, 'anchor');
    this._ok(this.view._lib.fn.move_overlay(this.view._live('cadaclysm_view_move_overlay'), this.id, code, _finite(x, 'moveTo x'), _finite(y, 'moveTo y')), 'moveTo');
    this.anchor = a;
  }
}

/**
 * A finite-element mesh shown (`View.showFeMesh`, view ABI 1.45): a mesh item, with `range` the `[low, high]` its
 * values were coloured over -- the given one, or the values' own -- for `View.showColourScale` to match.
 */
class FeMesh extends Item {
  constructor(v, id, range) { super(v, id, null); this.range = range; }
  /**
   * 1.45: where world `point` -- a pick's `point` -- falls on this mesh (OCCT's MeshVS node and element selection):
   * `{ element, node, nodePoint, distance }` -- the element whose drawn faces lie nearest it, that element's node
   * nearest it (both numbered as given to `showFeMesh`), the node where it is drawn (deformed and placed as the item
   * is), and the distance to the faces. ViewError for a point not finite, or a library that shows no finite-element
   * meshes.
   */
  pick(point) {
    const p = Float32Array.from(_fixed(point, 3, 'pick point'));
    const out = { size: SIZE('CadaclysmViewFePick'), element: 0, node: 0, node_point: [0, 0, 0], distance: 0 };
    this._ok(this.view._lib.fn.fe_pick(this.view._live('cadaclysm_view_fe_pick'), this.id, p, out), 'pick');
    return { element: out.element, node: out.node, nodePoint: [out.node_point[0], out.node_point[1], out.node_point[2]], distance: out.distance };
  }
}

/** A CAM job shown in a View (`View.showMachining`): the stock is this item; the view's timeline plays it. */
class Machining extends Item {
  seekMove(move) {
    if (!Number.isInteger(move) || move < 0) throw new ViewError(`seekMove: a whole number of moves, 0 or more, not ${_kind(move)}`);
    this._ok(this.view._lib.fn.machining_seek(this.view._live('cadaclysm_view_machining_seek'), this.id, move), 'seekMove');
  }
  setColourBy(mode) {
    if (!Object.hasOwn(COLOUR_BY, mode)) throw new ViewError(`mode '${mode}': one of ${Object.keys(COLOUR_BY).join(', ')}`);
    this._ok(this.view._lib.fn.machining_colour_by(this.view._live('cadaclysm_view_machining_colour_by'), this.id, COLOUR_BY[mode]), 'setColourBy');
  }
  setOverlays(path = true, tool = true) {
    this._ok(this.view._lib.fn.machining_overlays(this.view._live('cadaclysm_view_machining_overlays'), this.id, Boolean(path), Boolean(tool)), 'setOverlays');
  }
  /** `{ moves, move, nx, ny, cell, min: [x, y], cycleTime }`. */
  info() {
    const out = { size: SIZE('CadaclysmViewMachiningInfo') };
    this._ok(this.view._lib.fn.machining_info(this.view._live('cadaclysm_view_machining_info'), this.id, out), 'info');
    return { moves: out.moves, move: out.move, nx: out.nx, ny: out.ny, cell: out.cell, min: [out.min[0], out.min[1]], cycleTime: out.cycle_time };
  }
  /** The stock's heights now, `nx * ny` floats, row y then x (`z[j * nx + i]`), mm; waits for the GPU. */
  heights() {
    const { nx, ny } = this.info();
    const z = new Float32Array(nx * ny);
    this._ok(this.view._lib.fn.machining_heights(this.view._live('cadaclysm_view_machining_heights'), this.id, _nonNull(z), z.length), 'heights');
    return z;
  }
}

// Python flushes stdout before a still is printed; Node has no flush, and on POSIX a write to a
// full pipe is queued and sent later, so a still the library writes straight to the same file
// descriptor would overtake it. Blocking writes -- what Node already does for a pipe on Windows,
// and for files and terminals everywhere -- send each write before it returns. Set when a library
// that prints (the terminal, or one of your own) becomes the choice, never for the wgpu window's
// or an offscreen program. The residue: Node has no synchronous drain, so output already queued
// when that happens (more than a pipe-full written before the first terminal draw) can still
// arrive after the first still.
function _blockingStdio() {
  for (const stream of [process.stdout, process.stderr]) {
    try { stream._handle?.setBlocking?.(true); } catch { /* not a stream libuv owns: nothing queues */ }
  }
}

const _HOW = Symbol('how');
/** A whole number of pixels a uint32_t holds. */
const _pixels = (n) => Number.isInteger(n) && n >= 0 && n <= 0xFFFFFFFF;

class View {
  /** A window of the library's own: `title`, `width`, `height` (0: 1280 x 800), `surfaces` ('exact'), `up` ('z'), `backend` (0). */
  constructor(options = {}, how = null) {
    _nodeOnly('new View');
    const lib = current();
    const h = how && how[_HOW] ? how : { window: null, offscreen: false, width: options.width ?? 0, height: options.height ?? 0 };
    if (!_pixels(h.width) || !_pixels(h.height)) {
      throw new ViewError(`width=${h.width}, height=${h.height}: a size is pixels, 0 or more (0 = the library decides)`);
    }
    this._lib = lib;
    this._items = new Map();
    this._windowClosed = false;
    this._drawn = false;
    this._yUp = String(options.up ?? 'z').toLowerCase() === 'y';
    const raw = {
      size: SIZE('CadaclysmViewOptions'), surfaces: _name(SURFACES, options.surfaces ?? 'exact', 'surfaces'),
      backend: options.backend ?? 0, y_up: this._yUp ? 1 : 0, title: options.title ?? null,
      width: h.width, height: h.height, offscreen: h.offscreen ? 1 : 0,
    };
    const pointer = h.native ? lib.fn.create_on_native(h.native, h.width, h.height, raw) : lib.fn.create(h.window, raw);
    if (!pointer) {
      let why = lib.lastError() || 'the view library failed';
      if (why.includes('no display')) why += ' -- draw without a display with View.offscreen(width, height), or the terminal (useTerminal())';
      throw new ViewError(why);
    }
    this._pointer = pointer;
    this._own = !h.window && !h.offscreen && !h.native;
    this._device = h.native ? h.device : null;   // kept alive as long as the view: the device it draws on
    this._adopted = [];   // the textures drawInto drew into, kept alive while the view may hold them
    _finalizer.register(this, { fn: lib.fn, pointer }, this);
    this._ref = new WeakRef(this);
    _views.add(this._ref);
    if (this._own && lib.kind === 'wgpu') _watch(this);
  }
  /** A view drawing into a host's window: `{ kind: 'win32'|'xlib'|'xcb'|'wayland'|'appkit', window, windowId, display, width, height }`. */
  static inWindow(window, options = {}) {
    _nodeOnly('View.inWindow');
    const raw = {
      size: SIZE('CadaclysmViewWindow'), kind: _name(WINDOW, window.kind, 'window kind'),
      window: window.window ?? null, window_id: window.windowId ?? 0, display: window.display ?? null,
      width: window.width, height: window.height,
    };
    return new View(options, { [_HOW]: true, window: raw, offscreen: false, width: window.width, height: window.height });
  }
  /** A view with no window and no display, `width` x `height` pixels. */
  static offscreen(width, height, options = {}) {
    _nodeOnly('View.offscreen');
    return new View(options, { [_HOW]: true, window: null, offscreen: true, width, height });
  }
  /**
   * 1.43: a view on a host's own GPU device (cadaclysm_view_create_on_native), drawing into the host's textures with
   * `drawInto` -- no copy, no texture of its own. `device`: the 104 bytes of compushady's `Device.export_native()`
   * (CadaclysmViewNativeDevice, field for field: a Uint8Array, Buffer or ArrayBuffer), or an object whose
   * `exportNative()` gives them; it is kept referenced, and the view shares its queues. `width` x `height` is the
   * view's own size: its picks, its `image()`, the aspect its camera frames for. `options` as the constructor's
   * (`surfaces`, `up`). Needs the GPU library built with compushady (the default on Windows, macOS and Linux).
   */
  static onNative(device, width, height, options = {}) {
    _nodeOnly('View.onNative');
    const native = _nativeBytes(device, 'View.onNative: device', NATIVE_DEVICE_BYTES);
    return new View(options, { [_HOW]: true, window: null, offscreen: false, native, device, width, height });
  }
  /**
   * Browser (the wasm backend): a View drawing on `canvas` (an HTMLCanvasElement or an
   * OffscreenCanvas), Node's members over the wasm module's View. Node (native): a View in
   * its own window, `options` as the constructor's -- a canvas there is refused.
   */
  static async create(target = {}, options = {}) {
    if (!_onWasm()) {
      if (!host.isNode) backend(); // a page throws "call await load() ..." before load(); Node's native View needs no load()
      if (typeof target?.getContext === 'function') throw new LoadError("a canvas is the browser's: in Node pass window options");
      return new View(target ?? {});
    }
    const wasm = wasmModule();
    if (!wasm || typeof wasm.View?.create !== 'function') throw new LoadError('this wasm build has no View: load @cadaclysm/wasm');
    if (target === null || typeof target !== 'object') throw new ViewError('View.create takes a canvas');
    const { controls, ...rest } = options ?? {};
    const created = await wasm.View.create(target, rest);
    const w = typeof created?.then === 'function' ? await created : created;
    const isElement = typeof target?.getBoundingClientRect === 'function';
    return _browserClasses().BrowserView._make(w, target, { controls: controls ?? isElement });
  }
  /** The live pointer, refusing a closed view or a closed window. */
  _live(call = 'view') {
    if (this._pointer === null) throw new ViewError(`${call}: the view is closed`);
    if (this._windowClosed) throw new ViewError(`${call}: the window is closed`);
    return this._pointer;
  }
  _item(id, shown, what) {
    if (!id) throw this._lib.failure(what);
    const item = new Item(this, id, shown);
    this._items.set(id, item);
    return item;
  }
  _ok(ok, what) { if (!ok) throw this._lib.failure(what); }
  /** A call with no result: a refusal is the library's last error (Python's `_void`). */
  _void(name, ...args) {
    this._lib.fn[name](this._live(`cadaclysm_view_${name}`), ...args);
    const why = this._lib.lastError();
    if (why) throw new ViewError(why);
  }
  get closed() { return this._pointer === null || this._windowClosed; }
  /** Show `obj`: a blacksmith Solid, a Scene or a Node by handle, or a Profile (or a list of them) as curves. */
  show(obj, rgb = null, tolerance = 0.05) {
    const name = obj?.constructor?.name;
    if (name === 'Solid' && '_handle' in obj) return this.showSolid(obj, tolerance, rgb);
    if (name === 'Scene' && '_handle' in obj) return this.showScene(obj);
    if (name === 'Node' && obj.scene && typeof obj.index === 'number') return this.showNode(obj);
    if (name === 'NurbsCurve' && _isNurbs(obj)) return this.showNurbs(obj, rgb);
    if (Array.isArray(obj) && obj.length && obj.every((c) => c?.constructor?.name === 'NurbsCurve' && _isNurbs(c))) return this.showNurbs(obj, rgb);
    if (name === 'Profile' || (Array.isArray(obj) && obj.length && obj.every((p) => p?.constructor?.name === 'Profile'))) return this.showProfiles(obj, rgb);
    throw new ViewError(`show: a Solid, Scene, Node, Profile or NurbsCurve, not ${name ?? typeof obj}`);
  }
  /**
   * A kernel solid, read in place. `options` (view ABI 1.21): `material` 'default', 'plastic',
   * 'metal', 'matte', 'paint', 'brushed' or 'glass'; `opacity` 0..1 (1 opaque); `faces` the
   * solid's face numbers to show alone, with no edges -- a trim's ghost (null: every face).
   * Without any of them, the 1.4 call. The item's faces are numbered as the solid numbers them.
   */
  showSolid(solid, tolerance = 0.05, rgb = null, { material = null, opacity = null, faces = null } = {}) {
    if (material != null && (typeof material !== 'string' || !Object.hasOwn(MATERIAL, material))) {
      throw new TypeError(`material: '${material}' is not 'default', 'plastic', 'metal', 'matte', 'paint', 'brushed' or 'glass'`);
    }
    const colour = _rgb(rgb, 'showSolid', this._lib);
    if (material == null && opacity == null && faces == null) {
      return this._item(this._lib.fn.show_solid(this._live('cadaclysm_view_show_solid'), solid._handle, tolerance, colour), solid, 'showSolid');
    }
    const only = faces == null ? null : _u32(faces);
    return this._item(this._lib.fn.show_solid_faces(this._live('cadaclysm_view_show_solid_faces'), solid._handle, tolerance, colour,
      MATERIAL[material ?? 'default'], opacity ?? 1, only == null ? null : _nonNull(only), only == null ? 0 : only.length), solid, 'showSolid');
  }
  showScene(scene, shown = scene) {
    return this._item(this._lib.fn.show(this._live('cadaclysm_view_show'), scene._handle), shown, 'showScene');
  }
  /** The node's scene by handle, with every node outside this one hidden. */
  showNode(node) {
    const item = this.showScene(node.scene, node);
    const chain = [];
    for (let at = node; at; at = at.parent) chain.unshift(at);
    let level = node.scene.roots();
    for (const on of chain) {
      for (const other of level) if (other.index !== on.index) item.setNodeVisible(other.index, false);
      level = on.children();
    }
    return item;
  }
  /**
   * `{ positions, indices, normals?, edges?, rgb?, material?, opacity?, colours? }`: three floats a vertex, three
   * indices a triangle, six floats an edge. `material` (1.40: setLook's names) and `opacity` (0..1): where either is
   * given the mesh is shaded so (`Item.setLook`) as it is shown -- refused, the mesh is taken away again and the
   * refusal thrown. `colours` (1.44): three floats (RGB, 0..1) a vertex, painted over `rgb`, which stays the item's
   * colour for a pick or a hover; a component not finite is the library's refusal.
   */
  showMesh(mesh) {
    if (mesh == null || mesh.positions == null || mesh.indices == null) throw new ViewError('showMesh: positions and indices are required');
    if (mesh.material != null) _material(mesh.material, 'showMesh');
    const positions = _f32(mesh.positions), normals = _f32(mesh.normals), indices = _u32(mesh.indices), edges = _f32(mesh.edges);
    if (normals && normals.length !== positions.length) throw new ViewError(`showMesh: ${positions.length / 3} positions but ${normals.length / 3} normals`);
    if (edges && edges.length % 6) throw new ViewError(`showMesh: edges are two points a segment (6 numbers), not ${edges.length}`);
    const colours = _f32(mesh.colours);
    if (colours && colours.length !== positions.length) {
      throw new ViewError(`showMesh: ${positions.length / 3} positions but ${colours.length} colour numbers, not three a vertex`);
    }
    const raw = {
      size: SIZE('CadaclysmViewMesh'), positions, vertex_count: Math.floor(positions.length / 3), normals,
      indices, index_count: indices.length, edges, edge_count: edges ? edges.length / 6 : 0, rgb: _rgb(mesh.rgb, 'showMesh rgb', this._lib),
      colours,
    };
    const item = this._item(this._lib.fn.show_mesh(this._live('cadaclysm_view_show_mesh'), raw), null, 'showMesh');
    if (mesh.material != null || mesh.opacity != null) {
      try {
        item.setLook(mesh.material ?? 'default', mesh.opacity ?? 1);
      } catch (e) {
        item.remove();
        throw e;
      }
    }
    return item;
  }
  /**
   * 1.45: a finite-element mesh (OCCT's MeshVS): `nodes` three numbers a node (flat or [x, y, z] rows), `elements`
   * its elements' node numbers (flat or one array an element) of `kind` ('tri3', 'quad4', 'tet4', 'hex8', 'wedge6',
   * 'pyramid5', numbered as VTK's linear cells, or the quadratic tri6 .. pyramid13, numbered as VTK's quadratic cells,
   * drawn curved) -- or `options.kinds`, one an element, for a mesh of mixed kinds.
   * Its outer faces are drawn (a volume element's where no other element shares them), each corner in the colour
   * its node's value (`options.values`, one a node, smooth between nodes) or its element's (`options.elementValues`,
   * one an element, each element flat) takes on `options.ramp` ('rainbow') over `options.range` ([low, high]; null:
   * the values' own); NaN grey, neither the default colour. `options.edges`: each outer face's own edges drawn.
   * `options.displacements` (three numbers a node, flat or rows): the mesh drawn deformed (OCCT's
   * MeshVS_DeformedDataSource), each node moved by its displacement times `options.deformScale` (null or 0: the
   * largest displacement a tenth of the nodes' bounding box diagonal). `options.bands` (0: smooth; up to 256): banded
   * contours, the range cut into that many even bands, each face split where a band ends and each piece flat in its
   * band's middle colour.
   * A `FeMesh` item whose `range` is the one used. The library refuses where it draws no vertex colours.
   */
  showFeMesh(nodes, elements, kind = 'tri3', options = {}) {
    const o = options ?? {};
    const what = 'showFeMesh';
    if (o.values != null && o.elementValues != null) throw new ViewError(`${what}: give values a node or elementValues, not both`);
    const flat = (a) => (a == null ? [] : ArrayBuffer.isView(a) ? a : Array.from(a, (r) => (ArrayBuffer.isView(r) ? Array.from(r) : r)).flat());
    const p = Float32Array.from(flat(nodes), Number);
    if (p.length === 0 || p.length % 3) throw new ViewError(`${what}: nodes is three numbers a node, not ${p.length}`);
    const e = Uint32Array.from(flat(elements), Number);
    const raw = {
      size: SIZE('CadaclysmViewFeMesh'), node_count: p.length / 3, nodes: p, elements: _nonNull(e),
      element_count: 0, element_kind: 0, element_kinds: null, values: null, element_values: null,
      ramp: _ramp(o.ramp ?? 'rainbow', what), edges: o.edges ? 1 : 0, range: [0, 0], displacements: null, deform_scale: 0,
      bands: 0,
    };
    if (o.kinds != null) {
      const k = Uint32Array.from(Array.from(o.kinds), (x) => _name(FE_KINDS, x, `${what} element kind`));
      Object.assign(raw, { element_kinds: _nonNull(k), element_count: k.length });
    } else {
      const code = _name(FE_KINDS, kind, `${what} element kind`);
      const per = FE_NODES[code];
      if (e.length === 0 || e.length % per) throw new ViewError(`${what}: ${e.length} node numbers are no whole ${kind} elements of ${per}`);
      Object.assign(raw, { element_kind: code, element_count: e.length / per });
    }
    if (o.values != null) {
      raw.values = Float32Array.from(o.values, Number);
      if (raw.values.length !== raw.node_count) throw new ViewError(`${what}: ${raw.values.length} values for ${raw.node_count} nodes`);
    }
    if (o.elementValues != null) {
      raw.element_values = Float32Array.from(o.elementValues, Number);
      if (raw.element_values.length !== raw.element_count) {
        throw new ViewError(`${what}: ${raw.element_values.length} element values for ${raw.element_count} elements`);
      }
    }
    if (o.range != null) {
      const [low, high] = _fixed(o.range, 2, `${what} range`);
      if (!(low < high)) throw new ViewError(`${what}: range ${low}..${high}: the smaller first, not equal`);
      raw.range = [low, high];
    }
    if (o.displacements != null) {
      raw.displacements = Float32Array.from(flat(o.displacements), Number);
      if (raw.displacements.length !== p.length) {
        throw new ViewError(`${what}: ${raw.displacements.length} displacement numbers for ${raw.node_count} nodes, not three a node`);
      }
    }
    if (o.deformScale != null) {
      const k = _finite(o.deformScale, `${what} deformScale`);
      if (k < 0) throw new ViewError(`${what}: deformScale ${k}: 0 (auto) or more, not negative`);
      raw.deform_scale = k;
    }
    if (o.bands != null) {
      const n = _u32Of(o.bands, `${what} bands`);
      if (n > 256) throw new ViewError(`${what}: ${n} bands: 0 (smooth) to 256`);
      raw.bands = n;
    }
    const out = new Float32Array(2);
    const id = this._lib.fn.show_fe_mesh(this._live('cadaclysm_view_show_fe_mesh'), raw, out);
    if (!id) throw this._lib.failure(what);
    const item = new FeMesh(this, id, [out[0], out[1]]);
    this._items.set(id, item);
    return item;
  }
  /**
   * 1.45: a vector a point as arrows (OCCT's MeshVS_VectorPrsBuilder): from each of `points` (three numbers a point,
   * flat or [x, y, z] rows) along its one of `vectors` (as many), `|v| * scale` long (`options.scale`; null or 0: the
   * longest arrow a tenth of the points' bounding box diagonal), each in the colour its magnitude takes on
   * `options.ramp` ('rainbow') over `options.range` ([low, high]; null: the magnitudes' own) -- or every arrow in
   * `options.colour`. A zero or NaN vector draws nothing. A `FeMesh` item whose `range` is the magnitudes' range used.
   * The library refuses where it draws no vertex colours.
   */
  showFeVectors(points, vectors, options = {}) {
    const o = options ?? {};
    const what = 'showFeVectors';
    const flat = (a) => (a == null ? [] : ArrayBuffer.isView(a) ? a : Array.from(a, (r) => (ArrayBuffer.isView(r) ? Array.from(r) : r)).flat());
    const p = Float32Array.from(flat(points), Number);
    if (p.length === 0 || p.length % 3) throw new ViewError(`${what}: points is three numbers a point, not ${p.length}`);
    const d = Float32Array.from(flat(vectors), Number);
    if (d.length !== p.length) throw new ViewError(`${what}: ${d.length / 3} vectors for ${p.length / 3} points`);
    const raw = {
      size: SIZE('CadaclysmViewFeVectors'), point_count: p.length / 3, points: p, vectors: d,
      ramp: _ramp(o.ramp ?? 'rainbow', what), has_rgb: 0, rgb: [0, 0, 0], scale: 0, range: [0, 0],
    };
    if (o.colour != null) Object.assign(raw, { has_rgb: 1, rgb: Array.from(_rgb(o.colour, `${what} colour`, this._lib)) });
    if (o.scale != null) {
      const k = _finite(o.scale, `${what} scale`);
      if (k < 0) throw new ViewError(`${what}: scale ${k}: 0 (auto) or more, not negative`);
      raw.scale = k;
    }
    if (o.range != null) {
      const [low, high] = _fixed(o.range, 2, `${what} range`);
      if (!(low < high)) throw new ViewError(`${what}: range ${low}..${high}: the smaller first, not equal`);
      raw.range = [low, high];
    }
    const out = new Float32Array(2);
    const id = this._lib.fn.show_fe_vectors(this._live('cadaclysm_view_show_fe_vectors'), raw, out);
    if (!id) throw this._lib.failure(what);
    const item = new FeMesh(this, id, [out[0], out[1]]);
    this._items.set(id, item);
    return item;
  }
  /**
   * 1.40: item `source`'s (an Item or its id) triangles drawn at each placement as one new item, uploaded once:
   * sixteen numbers a placement, column-major, world from the source's own coordinates (the source's placement is
   * not applied). `colours` null, or one colour a placement -- null for one with no colour of its own. The
   * source's material and opacity (`Item.setLook`) are the instances'; the source stays shown. Picked, the item
   * answers the instance hit as `node`. The library refuses where it draws no instances (the terminal), the
   * source has no triangles or a placement is not invertible.
   */
  showInstances(source, placements, colours = null) {
    const { flat, count, rgb } = _instances(placements, colours, 'showInstances', this._lib);
    const id = _u32Of(source?.id ?? source, 'showInstances source');
    return this._item(this._lib.fn.show_instances(this._live('cadaclysm_view_show_instances'), id, count ? flat : null, count, rgb),
      source instanceof Item ? source : null, 'showInstances');
  }
  /**
   * 1.40: an encoded image (PNG, JPEG, WebP or KTX2 bytes: a Uint8Array, Buffer or ArrayBuffer) laid on item
   * `target`'s (an Item or its id) faces as a new item, in the target's own coordinates: it follows the target's
   * placement, visibility and layer, and goes when the target goes. `options`: `projection` 'planar' (the
   * default: the image centred at `centre`, its x along `right`, its y along `up`, `width` by `height` model
   * units; only surface within `depth / 2` of its plane takes it, 0 any) or 'cylindrical' (`centre` a point on the
   * axis level with the image, `axis` the image's y and `towards` from the axis to the image's centre -- `right`
   * and `up` are taken in their place too -- `width` the arc length at the surface); `mode` 'overlay' (the
   * default: printed over the faces) or 'replace' (in place of the triangles it covers, a texel under half alpha
   * a hole); `repeat` [across, up] (default [1, 1]); `faces` the face numbers that take it (null: every face).
   */
  showDecal(target, image, options = {}) {
    const o = options ?? {};
    const projection = o.projection ?? 'planar', mode = o.mode ?? 'overlay';
    if (typeof projection !== 'string' || !Object.hasOwn(DECAL_PROJECTIONS, projection)) throw new TypeError(`showDecal: projection '${projection}' is not 'planar' or 'cylindrical'`);
    if (typeof mode !== 'string' || !Object.hasOwn(DECAL_MODES, mode)) throw new TypeError(`showDecal: mode '${mode}' is not 'overlay' or 'replace'`);
    const bytes = image instanceof ArrayBuffer ? new Uint8Array(image) : image instanceof Uint8Array ? image : null;
    if (bytes === null) throw new ViewError(`showDecal: the image is a Uint8Array, Buffer or ArrayBuffer, not ${_kind(image)}`);
    const [x, y] = projection === 'planar' ? ['right', 'up'] : ['axis', 'towards'];
    const right = o.right ?? o.axis, up = o.up ?? o.towards;
    if (right == null || up == null) throw new ViewError(`showDecal: a ${projection} decal needs ${x} and ${y}`);
    const repeat = Array.from(o.repeat ?? [1, 1]);
    if (repeat.length !== 2) throw new ViewError(`showDecal: repeat is 2 numbers, not ${repeat.length}`);
    const faces = o.faces == null ? null : Uint32Array.from(Array.from(o.faces, (f, k) => _u32Of(f, `showDecal: face ${k}`)));
    const raw = {
      size: SIZE('CadaclysmViewDecal'), image: _nonNull(bytes), image_len: bytes.length, projection: DECAL_PROJECTIONS[projection],
      centre: _vec3(o.centre, 'centre'), right: _vec3(right, x), up: _vec3(up, y),
      width: o.width ?? 0, height: o.height ?? 0, depth: o.depth ?? 0, mode: DECAL_MODES[mode], repeat,
      faces: faces === null ? null : _nonNull(faces), face_count: faces === null ? 0 : faces.length,
    };
    const id = _u32Of(target?.id ?? target, 'showDecal target');
    return this._item(this._lib.fn.show_decal(this._live('cadaclysm_view_show_decal'), id, raw), null, 'showDecal');
  }
  /**
   * 1.41: item `item` (an Item or its id) drawn through a compiled material -- `{ wgsl, reflection, values?,
   * textures? }` as `materials.compile` makes it: `wgsl` and `reflection` (its JSON text, or the object) as
   * shadewire writes them for WGSL, `values` uniform names to a number or an array of numbers, `textures` a
   * texture's reflection `file` (or its index) to its encoded image bytes, each given after with
   * `setMaterialTexture` -- or null: the item's own shading again. A refusal (the item not shown or with no
   * triangles, a reflection or value that does not fit, a library that draws no compiled materials) throws a
   * ViewError in the library's words.
   */
  setMaterial(item, material) {
    const id = _u32Of(item?.id ?? item, 'setMaterial item');
    if (material == null) {
      this._ok(this._lib.fn.set_material(this._live('cadaclysm_view_set_material'), id, null, null, null), 'setMaterial');
      return;
    }
    const { wgsl, reflection, values = null, textures = null } = material;
    if (typeof wgsl !== 'string') throw new TypeError(`setMaterial: wgsl is the material's WGSL text, not ${_kind(wgsl)}`);
    if (reflection == null) throw new TypeError("setMaterial: a material needs its reflection (shadewire's JSON) with its wgsl");
    const text = typeof reflection === 'string' ? reflection : JSON.stringify(reflection);
    let packed = null;
    if (values != null) {
      const entries = Object.entries(values);
      if (entries.length) packed = JSON.stringify(Object.fromEntries(entries.map(([k, v]) => [k, _materialValue(v, k)])));
    }
    this._ok(this._lib.fn.set_material(this._live('cadaclysm_view_set_material'), id, wgsl, text, packed), 'setMaterial');
    for (const [name, bytes] of Object.entries(textures ?? {})) this.setMaterialTexture(id, name, bytes);
  }
  /** 1.41: one uniform of item `item`'s material set -- a number, or an array of numbers (3 for a colour3). */
  setMaterialValue(item, name, value) {
    const v = _materialValue(value, name);
    const floats = Float32Array.from(typeof v === 'number' ? [v] : v);
    this._ok(this._lib.fn.set_material_value(this._live('cadaclysm_view_set_material_value'), _u32Of(item?.id ?? item, 'setMaterialValue item'),
      String(name), _nonNull(floats), floats.length), 'setMaterialValue');
  }
  /** 1.41: one texture of item `item`'s material given an encoded image (PNG, JPEG, WebP or KTX2) by its reflection `file` or its index. */
  setMaterialTexture(item, name, image) {
    const bytes = image instanceof ArrayBuffer ? new Uint8Array(image) : image instanceof Uint8Array ? image : null;
    if (bytes === null) throw new ViewError(`setMaterialTexture: the image is a Uint8Array, Buffer or ArrayBuffer, not ${_kind(image)}`);
    this._ok(this._lib.fn.set_material_texture(this._live('cadaclysm_view_set_material_texture'), _u32Of(item?.id ?? item, 'setMaterialTexture item'),
      String(name), _nonNull(bytes), bytes.length), 'setMaterialTexture');
  }
  /** 1.41: how many frames a resting view and an image average, at most 256 (0, the default: 16 where something is translucent, else one). */
  setSamples(samples) {
    this._ok(this._lib.fn.set_samples(this._live('cadaclysm_view_set_samples'), _u32Of(samples, 'setSamples')), 'setSamples');
  }
  /** 1.41: the frames `setSamples` set (0: automatic). */
  samples() { return Number(this._lib.fn.samples(this._live('cadaclysm_view_samples'))); }
  /** Six floats a segment. */
  showLines(segments, rgb = null) {
    const s = _floatsOf(segments, 6, 'showLines', 'segment');
    return this._item(this._lib.fn.show_lines(this._live('cadaclysm_view_show_lines'), _nonNull(s), s.length / 6, _rgb(rgb, 'showLines rgb', this._lib)), null, 'showLines');
  }
  /**
   * 1.29: drafting glyphs: one of 'arrow', 'tick', 'cross', 'square', 'triangle', 'parallel',
   * 'perpendicular', 'coincident', 'tangent', 'fixed', 'horizontal', 'vertical' at each of `at`'s
   * points (three numbers each), `sizePt` points across, in `colour` (null: the edge colour),
   * turned to `dir` as projected on the screen (three numbers a glyph, or null: unturned; 'arrow' points along it). Each glyph picks as a node.
   */
  showGlyphs(at, { kind, sizePt = 12, colour = null, dir = null } = {}) {
    const k = GLYPH_KINDS.indexOf(kind);
    if (k < 0) throw new TypeError(`showGlyphs: '${kind}' is not a glyph kind (${GLYPH_KINDS.join(', ')})`);
    const a = _floatsOf(at, 3, 'showGlyphs', 'glyph');
    const d = dir == null ? null : _floatsOf(dir, 3, 'showGlyphs dir', 'direction');
    if (d !== null && d.length !== a.length) throw new ViewError(`showGlyphs: ${a.length / 3} points but ${d.length / 3} directions`);
    return this._item(this._lib.fn.show_glyphs(this._live('cadaclysm_view_show_glyphs'), _nonNull(a), d === null ? null : _nonNull(d), a.length / 3, k, Number(sizePt), _rgb(colour, 'showGlyphs rgb', this._lib)), null, 'showGlyphs');
  }
  /**
   * Points, three numbers each (a flat run, or `[x, y, z]` a point): a disc `sizePx` device
   * pixels across (1 to 64) at each, in `colour` (null: the edge colour; any colour `showLines`
   * takes), as one item. A point does not pick; the item is framed by its points' box. The
   * library refuses a number that is not finite and a size outside 1..64.
   */
  showPoints(positions, colour = null, sizePx = 8) {
    const items = ArrayBuffer.isView(positions) ? positions : Array.from(positions ?? []);
    const flat = !ArrayBuffer.isView(items) && items.length && typeof items[0] !== 'number'
      ? items.flatMap((q) => {
        const xyz = Array.from(q ?? []);
        if (xyz.length !== 3) throw new ViewError(`showPoints: three numbers a point, not ${xyz.length}`);
        return xyz;
      })
      : items;
    const p = _f32(flat);
    if (p.length % 3) throw new ViewError(`showPoints: three numbers a point, not ${p.length}`);
    const rgb = _rgb(colour, 'showPoints rgb', this._lib);
    return this._item(this._lib.fn.show_points(this._live('cadaclysm_view_show_points'), _nonNull(p), p.length / 3, rgb, Number(sizePx ?? 8)), null, 'showPoints');
  }
  /**
   * A CAM job on a stock, paused at its start: `programs` in run order as `[tool, gcode]` --
   * `tool` `{ number, shape ('flat'|'ball'|'drill'|'vbit'|'bullnose'), diameter, flute_length?, angle? (a V-bit's included angle, radians), corner_radius? }`;
   * `stock` `[[minX, minY, minZ], [maxX, maxY, maxZ]]`; `part` `{ positions, indices }` for colouring by
   * deviation; `cell`, `tolerance`, `skin` and `rapidRate` as the library's (absent: its defaults). Play it with `play()`.
   */
  showMachining(programs, stock, part = null, { cell, tolerance, skin, rapidRate } = {}) {
    const made = Array.from(programs ?? []).map(_program);
    const [lo, hi] = stock ?? [];
    if (lo == null || hi == null) throw new ViewError('showMachining: stock is [[minX, minY, minZ], [maxX, maxY, maxZ]]');
    const raw = {
      size: SIZE('CadaclysmViewMachining'), program_count: made.length, programs: made,
      stock_min: Array.from(_doubles(lo, 3, 'showMachining stock min')), stock_max: Array.from(_doubles(hi, 3, 'showMachining stock max')),
      part_positions: null, part_indices: null, part_vertex_count: 0, part_index_count: 0,
      cell: _finite(cell ?? 0, 'showMachining cell'), tolerance: _finite(tolerance ?? 0, 'showMachining tolerance'),
      skin: _finite(skin ?? 0, 'showMachining skin'), rapid_rate: _finite(rapidRate ?? 0, 'showMachining rapidRate'),
      skin_set: skin == null ? 0 : 1,
    };
    if (part != null) {
      const { p, i, vertices } = _part(part);
      Object.assign(raw, { part_positions: _nonNull(p), part_indices: _nonNull(i), part_vertex_count: vertices, part_index_count: i.length });
    }
    const id = this._lib.fn.show_machining(this._live('cadaclysm_view_show_machining'), raw);
    if (!id) throw this._lib.failure('showMachining');
    const item = new Machining(this, id, null);
    this._items.set(id, item);
    return item;
  }
  /** Sixteen floats a rational cubic: four control points as x, y, z, w. */
  showCurves(beziers, rgb = null) {
    const b = _floatsOf(beziers, 16, 'showCurves', 'curve');
    return this._item(this._lib.fn.show_curves(this._live('cadaclysm_view_show_curves'), _nonNull(b), b.length / 16, _rgb(rgb, 'showCurves rgb', this._lib)), null, 'showCurves');
  }
  /** One profile or a list, drawn exact as their curves in their plane at z = 0: one item in `rgb` (else the curve colour). */
  showProfiles(profiles, rgb = null) {
    const a = _profileArrays(profiles);
    return this._item(this._lib.fn.show_profiles(this._live('cadaclysm_view_show_profiles'), _nonNull(a.beziers), a.segments.length, _nonNull(a.segments),
      _nonNull(a.counts), a.counts.length, _rgb(rgb, 'showProfiles rgb', this._lib)), null, 'showProfiles');
  }
  /**
   * One kernel NurbsCurve or a list, drawn exact: one item in `rgb` (else the curve colour). Curve i is node i;
   * a pick's `segment` is the Bezier piece hit and `t` the curve parameter there.
   */
  showNurbs(curves, rgb = null) {
    const a = _nurbsArrays(curves);
    return this._item(this._lib.fn.show_nurbs(this._live('cadaclysm_view_show_nurbs'), a.degrees, a.counts, a.counts.length, a.controls, a.knots,
      _rgb(rgb, 'showNurbs rgb', this._lib)), null, 'showNurbs');
  }
  /** `corners`: twelve floats, bottom-left, bottom-right, top-right, top-left; `rgba` rows from the top, `width * height * 4` bytes. */
  showImage(corners, rgba, width, height, opacity = 1) {
    const c = Array.from(corners);
    if (c.length < 12) throw new ViewError(`showImage: corners are 12 numbers, not ${c.length}`);
    if (!Number.isInteger(width) || !Number.isInteger(height) || width < 0 || height < 0 || width > 0xFFFFFFFF || height > 0xFFFFFFFF) {
      throw new ViewError(`showImage: a size of ${width} x ${height} pixels`);
    }
    const pixels = rgba instanceof Uint8Array ? rgba : Uint8Array.from(rgba);
    const need = BigInt(width) * BigInt(height) * 4n;
    if (need !== BigInt(pixels.length)) throw new ViewError(`showImage: ${width} x ${height} pixels need ${need} bytes (w * h * 4), not ${pixels.length}`);
    const raw = { size: SIZE('CadaclysmViewImage'), corners: c.slice(0, 12), rgba: pixels, width, height, opacity, flip_x: 0, flip_y: 0 };
    return this._item(this._lib.fn.show_image(this._live('cadaclysm_view_show_image'), raw), null, 'showImage');
  }
  // -- the camera
  orbit(dx, dy) { this._void('orbit', dx, dy); }
  pan(dx, dy) { this._void('pan', dx, dy); }
  zoom(steps) { this._void('zoom', steps); }
  look(dx, dy) { this._void('look', dx, dy); }
  dolly(ratio) { this._void('dolly', ratio); }
  standard(name) { this._ok(this._lib.fn.standard(this._live('cadaclysm_view_standard'), _name(STANDARD, name, 'standard view')), 'standard'); }
  /** Fit the camera to everything shown. */
  frame() { this._ok(this._lib.fn.frame(this._live('cadaclysm_view_frame'), 0), 'frame'); }
  /**
   * Puts viewport `viewport`'s camera (default 0) at `eye` looking at `target` (world; view ABI
   * 1.40), keeping its projection: an orbit camera orbits `target` at the eye's distance, its up
   * the scene's; a fly camera stands at `eye`; an ortho camera turns square to the view, centred
   * on `target`, `up` ([x, y, z]; null: the scene's up) its screen up -- read by an ortho camera
   * only. Throws for other than three numbers before the call, and the library's reason for
   * `eye` on `target`, a value not finite, a fixed camera or no such viewport.
   */
  setCamera(eye, target, up = null, viewport = 0) {
    const three = (a, what) => {
      const v = a == null || typeof a === 'string' ? [] : Array.from(a, Number);
      if (v.length !== 3) throw new ViewError(`setCamera: ${what} is 3 numbers, not ${a == null || typeof a === 'string' ? _kind(a) : v.length}`);
      return v;
    };
    const e = Float64Array.from(three(eye, 'eye')), t = Float64Array.from(three(target, 'target'));
    const u = up == null ? null : Float32Array.from(three(up, 'up'));
    const vp = _u32Of(viewport, 'setCamera viewport');
    this._ok(this._lib.fn.look_at(this._live('cadaclysm_view_look_at'), vp, e, t, u), 'setCamera');
  }
  /** Viewport `viewport`'s camera (default 0) as `setCamera` takes it (1.40): `{ eye, target, up }`, world, `up` of unit length. */
  camera(viewport = 0) {
    const eye = new Float64Array(3), target = new Float64Array(3), up = new Float32Array(3);
    const vp = _u32Of(viewport, 'camera viewport');
    this._ok(this._lib.fn.looking_at(this._live('cadaclysm_view_looking_at'), vp, eye, target, up), 'camera');
    return { eye: Array.from(eye), target: Array.from(target), up: Array.from(up) };
  }
  /**
   * 1.44: where world point `point` ([x, y, z]) is on viewport `viewport` (default 0): `[x, y]` in physical pixels
   * from the viewport's top left, y down -- the pixel `pick(x, y, viewport)` reads at the point -- as the next frame
   * draws it. Not clipped to the viewport; null behind the eye. A viewport past the last or a point not finite is
   * the library's refusal.
   */
  project(point, viewport = 0) {
    const v = point == null || typeof point === 'string' ? [] : Array.from(point, Number);
    if (v.length !== 3) throw new ViewError(`project: the point is 3 numbers, not ${point == null || typeof point === 'string' ? _kind(point) : v.length}`);
    const vp = _u32Of(viewport, 'project viewport');
    const out = new Float64Array(2);
    this._ok(this._lib.fn.project_in(this._live('cadaclysm_view_project_in'), vp, Float64Array.from(v), out), 'project');
    return Number.isNaN(out[0]) || Number.isNaN(out[1]) ? null : [out[0], out[1]];
  }
  setOrthographic(on) { this._void('set_orthographic', Boolean(on)); }
  /**
   * Whether a double click frames what it hit (off by default: it is a pick answered with
   * `clicks` 2 and the camera stays). Applies where the view takes the pick itself (its own
   * window, `pump`, `run`); a host reading picks frames if it chooses.
   */
  setDoubleClickFrames(on) { this._void('set_double_click_frames', Boolean(on)); }
  /**
   * Moves the orbit point to `point` ([x, y, z], as a pick's `point`): the eye keeps its
   * direction and distance from it, so the camera moves sideways and does not turn. Leaves fly
   * mode. Throws for other than three numbers before the call, and the library's reason for a
   * point that is not finite, or while viewports are set.
   */
  focus(point) {
    const v = point == null || typeof point === 'string' ? [] : Array.from(point, Number);
    if (v.length !== 3) throw new ViewError(`focus: 3 numbers, not ${point == null || typeof point === 'string' ? _kind(point) : v.length}`);
    this._ok(this._lib.fn.focus(this._live('cadaclysm_view_focus'), Float32Array.from(v)), 'focus');
  }
  /**
   * How a left drag moves the camera: 'orbit' (about the target) or 'fly' (the view turns about
   * the eye). A fly key (W, A, S, D, E, Q) sent through `input` enters fly mode and it stays after
   * the key is let go; Tab toggles it; `frame`, `standard` and `focus` leave it.
   */
  get navigation() { return this._lib.fn.navigation(this._live('cadaclysm_view_navigation')) === NAVIGATION_FLY ? 'fly' : 'orbit'; }
  /**
   * `[{ rect: [x, y, w, h], view: 16, projection: 16, eye: 3, grid: 'none'|'top'|'front'|'right', layerMask }]`,
   * matrices column-major; `layerMask` the user layers drawn, bit n for layer n (`Item.setUserLayer`), every one when absent.
   */
  setViewports(list) {
    const exact = (a, n, what) => { const v = Array.from(a ?? []); if (v.length !== n) throw new ViewError(`viewport ${what}: ${n} numbers, not ${v.length}`); return v; };
    const raw = list.map((v) => ({ size: SIZE('CadaclysmViewViewport'), rect: exact(v.rect, 4, 'rect'), view: exact(v.view, 16, 'view'), projection: exact(v.projection, 16, 'projection'), eye: exact(v.eye, 3, 'eye'), grid: _name(GRID, v.grid ?? 'none', 'grid'), layer_mask: v.layerMask ?? 0xFFFFFFFF }));
    this._ok(this._lib.fn.set_viewports(this._live('cadaclysm_view_set_viewports'), raw, raw.length), 'setViewports');
  }
  /** The colours hover, selected and first points draw in; a missing one restores its default. */
  setPointStateColours({ hover = null, selected = null, first = null } = {}) {
    const rgb = (c) => _rgb(c, 'setPointStateColours', this._lib);
    this._void('set_point_state_colours', rgb(hover), rgb(selected), rgb(first));
  }
  /** Names viewport `i` top left inside it; `null` clears it. A pick on it answers `viewportLabel`. */
  setViewportLabel(i, text, { colour = null } = {}) {
    const t = text == null ? null : _textOf(text, 'setViewportLabel');
    this._ok(this._lib.fn.set_viewport_label(this._live('cadaclysm_view_set_viewport_label'), i, t, _rgb(colour, 'setViewportLabel', this._lib)), 'setViewportLabel');
  }
  /** Frames viewport `i` one point inside its edge; `null` clears it. */
  setViewportBorder(i, colour) {
    this._ok(this._lib.fn.set_viewport_border(this._live('cadaclysm_view_set_viewport_border'), i, _rgb(colour, 'setViewportBorder', this._lib)), 'setViewportBorder');
  }
  setLayer(name, on) { this._ok(this._lib.fn.set_layer(this._live('cadaclysm_view_set_layer'), _name(LAYER, name, 'layer'), Boolean(on)), 'setLayer'); }
  /** User layer `layer`, 0..31, on or off in every viewport (all start on); see `Item.setUserLayer`. A layer past 31 is refused. */
  setUserLayer(layer, on) { this._ok(this._lib.fn.set_user_layer(this._live('cadaclysm_view_set_user_layer'), layer, Boolean(on)), 'setUserLayer'); }
  /** The clear colour: text ('#rgb', '#rrggbb', a CSS name) or three numbers in 0..1. */
  setBackground(rgb) { this._void('set_background', _rgb(rgb ?? [], 'setBackground', this._lib)); }
  get surfaces() { return this._lib.fn.surfaces(this._live('cadaclysm_view_surfaces')) === 1 ? 'triangles' : 'exact'; }
  set surfaces(name) { this._ok(this._lib.fn.set_surfaces(this._live('cadaclysm_view_set_surfaces'), _name(SURFACES, name, 'surfaces')), 'surfaces'); }
  /**
   * The colour every edge draws in: `rgb` (text, or three numbers in 0..1), or with `fromPart`
   * each part's own colour, brightened so an edge reads over its faces. An item's
   * `setEdgeColour` draws over it.
   */
  setEdgeColour(rgb, fromPart = false) { this._setLineColour(LINE_LAYERS.edges, rgb, fromPart, 'setEdgeColour'); }
  /** The edges' colour in use: { colour: [r, g, b], fromPart }. */
  edgeColour() { return this._lineColour(LINE_LAYERS.edges); }
  /** The colour every curve (a curves or lines item's) draws in: `rgb`, or with `fromPart` each part's own colour -- the default. */
  setCurveColour(rgb, fromPart = false) { this._setLineColour(LINE_LAYERS.curves, rgb, fromPart, 'setCurveColour'); }
  /** The curves' colour in use: { colour: [r, g, b], fromPart }. */
  curveColour() { return this._lineColour(LINE_LAYERS.curves); }
  /** The colour every isocurve draws in: `rgb`, or with `fromPart` each part's own colour. */
  setIsocurveColour(rgb, fromPart = false) { this._setLineColour(LINE_LAYERS.isocurves, rgb, fromPart, 'setIsocurveColour'); }
  /** The isocurves' colour in use: { colour: [r, g, b], fromPart }. */
  isocurveColour() { return this._lineColour(LINE_LAYERS.isocurves); }
  _setLineColour(layer, rgb, fromPart, what) {
    if (rgb == null) throw new ViewError(`${what}: a colour, not none`);
    this._ok(this._lib.fn.set_line_colour(this._live('cadaclysm_view_set_line_colour'), layer, _rgb(rgb, what, this._lib), fromPart ? 1 : 0), what);
  }
  _lineColour(layer) {
    const rgb = new Float32Array(3), fromPart = [0];
    this._ok(this._lib.fn.line_colour(this._live('cadaclysm_view_line_colour'), layer, rgb, fromPart), 'lineColour');
    return { colour: Array.from(rgb), fromPart: fromPart[0] !== 0 };
  }
  /** How every 'dashed' item's hidden lines and points look, view-wide: { dash, gap } in points (6, 4), dim the coverage kept (0.5), colour [r, g, b] or null. Set null for the default; set keys are all optional. */
  get occludedStyle() {
    const out = { size: SIZE('CadaclysmViewOccludedStyle'), dash: 0, gap: 0, dim: 0, has_colour: 0, colour: [0, 0, 0] };
    this._ok(this._lib.fn.occluded_style(this._live('cadaclysm_view_occluded_style'), out), 'occludedStyle');
    return { dash: out.dash, gap: out.gap, dim: out.dim, colour: out.has_colour ? Array.from(out.colour) : null };
  }
  set occludedStyle(style) {
    if (style == null) { this._ok(this._lib.fn.set_occluded_style(this._live('cadaclysm_view_set_occluded_style'), null), 'occludedStyle'); return; }
    const colour = style.colour == null ? null : _rgb(style.colour, 'occludedStyle colour', this._lib);
    const raw = { size: SIZE('CadaclysmViewOccludedStyle'), dash: style.dash ?? 6, gap: style.gap ?? 4, dim: style.dim ?? 0.5, has_colour: colour ? 1 : 0, colour: colour ? Array.from(colour) : [0, 0, 0] };
    this._ok(this._lib.fn.set_occluded_style(this._live('cadaclysm_view_set_occluded_style'), raw), 'occludedStyle');
  }
  /**
   * Sets clip-plane slot `slot` (0..5), view-wide: what lies on the side `normal` points to is hidden from every
   * item, edge, curve, line, point, pick and snap (not the grid, text, images or overlays). A point is drawn only
   * where every set plane keeps it: two make a slab, six a box. `plane` is { point, normal } (three numbers each)
   * with, optionally, `cap` (a colour filling the cut of every closed body: text, [r, g, b] or [r, g, b, a], the alpha --
   * or `capAlpha` over it -- its opacity in (0, 1], below 1 a translucent cap from view ABI 1.40), `hatch` (a colour, needs `cap`: lines
   * over the cap), `hatchAngle` (radians from the plane's first axis, π/4), `hatchSpacing` (scene units; 0, the
   * default: a fiftieth of the scene's size), `hatchWidth` (points, 1), and (1.32) `outline` (a colour drawing the
   * cut as a line, capped or not) `outlineWidth` points wide (1; 0 reads back 1). null clears the slot. Translucent
   * items are clipped, never capped. The library's refusals (a zero normal, a hatch without a cap, a slot past the
   * last, an outline width above 100, every plane on the terminal library) throw a ViewError with its words.
   */
  setClipPlane(slot, plane) {
    const at = _u32Of(slot, 'setClipPlane slot');
    const raw = plane == null ? null : this._clipPlaneRaw(plane, 'setClipPlane');
    this._ok(this._lib.fn.set_clip_plane(this._live('cadaclysm_view_set_clip_plane'), at, raw), 'setClipPlane');
  }
  /** A CadaclysmViewClipPlane from `plane`, its errors naming `what`. */
  _clipPlaneRaw(plane, what) {
    // The cap: text, [r, g, b] or [r, g, b, a]; `capAlpha` over its alpha. A library before
    // view ABI 1.40 reads no alpha: its cap is opaque.
    const cap = plane.cap == null ? null : _rgba(plane.cap, `${what} cap`, this._lib);
    const alpha = plane.capAlpha ?? (cap ? cap[3] : 1);
    if (typeof alpha !== 'number' || !(alpha > 0 && alpha <= 1)) throw new ViewError(`${what} capAlpha: a number in (0, 1], not ${alpha}`);
    const hatch = plane.hatch == null ? null : _rgb(plane.hatch, `${what} hatch`, this._lib);
    const outline = plane.outline == null ? null : _rgb(plane.outline, `${what} outline`, this._lib);
    return {
      size: SIZE('CadaclysmViewClipPlane'), cap: cap ? 1 : 0,
      point: Array.from(_doubles(plane.point, 3, `${what} point`) ?? _need(`${what} point`)),
      normal: Array.from(_doubles(plane.normal, 3, `${what} normal`) ?? _need(`${what} normal`)),
      cap_colour: cap ? Array.from(cap.subarray(0, 3)) : [0, 0, 0], hatch: hatch ? 1 : 0, hatch_colour: hatch ? Array.from(hatch) : [0, 0, 0],
      hatch_angle: plane.hatchAngle ?? Math.PI / 4, hatch_spacing: plane.hatchSpacing ?? 0, hatch_width: plane.hatchWidth ?? 1,
      outline: outline ? 1 : 0, outline_colour: outline ? Array.from(outline) : [0, 0, 0], outline_width: plane.outlineWidth ?? 1,
      reserved: 0, cap_alpha: alpha, reserved_1_40: 0,
    };
  }
  /** The plane record of a filled CadaclysmViewClipPlane. */
  static _clipPlaneOf(out) {
    const hatch = out.hatch !== 0;
    const outline = out.outline !== 0;
    return {
      point: Array.from(out.point), normal: Array.from(out.normal),
      cap: out.cap !== 0 ? Array.from(out.cap_colour) : null, capAlpha: out.cap !== 0 && out.cap_alpha > 0 ? out.cap_alpha : 1,
      hatch: hatch ? Array.from(out.hatch_colour) : null,
      hatchAngle: hatch ? out.hatch_angle : Math.PI / 4, hatchSpacing: hatch ? out.hatch_spacing : 0, hatchWidth: hatch ? out.hatch_width : 1,
      outline: outline ? Array.from(out.outline_colour) : null, outlineWidth: outline ? out.outline_width : 1,
    };
  }
  static _clipPlaneOut() {
    return { size: SIZE('CadaclysmViewClipPlane'), cap: 0, point: [0, 0, 0], normal: [0, 0, 0], cap_colour: [0, 0, 0], hatch: 0, hatch_colour: [0, 0, 0], hatch_angle: 0, hatch_spacing: 0, hatch_width: 0, outline: 0, outline_colour: [0, 0, 0], outline_width: 0, reserved: 0, cap_alpha: 0, reserved_1_40: 0 };
  }
  /** Clears clip-plane slot `slot`; an empty slot stays empty. */
  clearClipPlane(slot) { this.setClipPlane(slot, null); }
  /**
   * Clip-plane slot `slot` as set, the normal of unit length and a zero width resolved to 1: { point, normal, cap,
   * hatch, hatchAngle, hatchSpacing, hatchWidth, outline, outlineWidth } (cap, hatch and outline [r, g, b] or null;
   * with no hatch the angle, spacing and width are the defaults 45, 0, 1; with no outline its width is 1); null for an
   * empty slot (and always on the terminal library). A slot past the last throws.
   */
  clipPlane(slot) {
    const at = _u32Of(slot, 'clipPlane slot');
    const out = View._clipPlaneOut();
    if (!this._lib.fn.clip_plane(this._live('cadaclysm_view_clip_plane'), at, out)) {
      if (at < CLIP_PLANES) return null;
      throw this._lib.failure('clipPlane');
    }
    return View._clipPlaneOf(out);
  }
  /**
   * 1.32: how the view-wide planes combine: 'intersection' (the default: drawn where every plane keeps) or 'cutaway'
   * (hidden only where every plane hides: two planes cut a quarter away). Another name throws before the library;
   * the terminal library refuses 'cutaway'.
   */
  get clipMode() { return this._lib.fn.clip_mode(this._live('cadaclysm_view_clip_mode')) === CLIP_MODES.cutaway ? 'cutaway' : 'intersection'; }
  set clipMode(mode) { this._ok(this._lib.fn.set_clip_mode(this._live('cadaclysm_view_set_clip_mode'), _name(CLIP_MODES, mode, 'clipMode')), 'clipMode'); }
  /**
   * 1.32: sets slot `slot` of viewport `viewport`'s own clip set, `plane` as setClipPlane takes it (null clears the
   * slot; the set stays its own), in that viewport only: the first plane gives the viewport a set of its own (every
   * other slot empty, mode 'intersection'), which it then draws, picks and snaps with instead of the view-wide set.
   * With no viewports set, viewport 0 is the window. A viewport past the last (or past 7) throws the library's words.
   */
  setViewportClipPlane(viewport, slot, plane) {
    const vp = _u32Of(viewport, 'setViewportClipPlane viewport');
    const at = _u32Of(slot, 'setViewportClipPlane slot');
    const raw = plane == null ? null : this._clipPlaneRaw(plane, 'setViewportClipPlane');
    this._ok(this._lib.fn.set_viewport_clip_plane(this._live('cadaclysm_view_set_viewport_clip_plane'), vp, at, raw), 'setViewportClipPlane');
  }
  /** 1.32: clears slot `slot` of viewport `viewport`'s own clip set; setViewportClipMode(viewport, null) drops the set. */
  clearViewportClipPlane(viewport, slot) { this.setViewportClipPlane(viewport, slot, null); }
  /**
   * 1.32: slot `slot` of viewport `viewport`'s own clip set, as clipPlane answers; null for an empty slot or a viewport
   * with no set of its own (it draws with the view-wide planes). A slot past the last throws.
   */
  viewportClipPlane(viewport, slot) {
    const vp = _u32Of(viewport, 'viewportClipPlane viewport');
    const at = _u32Of(slot, 'viewportClipPlane slot');
    const out = View._clipPlaneOut();
    if (!this._lib.fn.viewport_clip_plane(this._live('cadaclysm_view_viewport_clip_plane'), vp, at, out)) {
      if (at < CLIP_PLANES) return null;
      throw this._lib.failure('viewportClipPlane');
    }
    return View._clipPlaneOf(out);
  }
  /**
   * 1.32: viewport `viewport`'s clip mode: 'intersection' or 'cutaway' sets its own set's mode, giving it a set of its
   * own if it had none; null (or 'inherit') drops its set, back to the view-wide one. Another name throws.
   */
  setViewportClipMode(viewport, mode) {
    const vp = _u32Of(viewport, 'setViewportClipMode viewport');
    const code = mode == null || mode === 'inherit' ? CLIP_INHERIT : _name(CLIP_MODES, mode, 'setViewportClipMode mode');
    this._ok(this._lib.fn.set_viewport_clip_mode(this._live('cadaclysm_view_set_viewport_clip_mode'), vp, code), 'setViewportClipMode');
  }
  /** 1.32: viewport `viewport`'s own set's mode, 'intersection' or 'cutaway'; null where it inherits the view-wide set. */
  viewportClipMode(viewport) {
    const code = this._lib.fn.viewport_clip_mode(this._live('cadaclysm_view_viewport_clip_mode'), _u32Of(viewport, 'viewportClipMode viewport'));
    return code === CLIP_MODES.intersection ? 'intersection' : code === CLIP_MODES.cutaway ? 'cutaway' : null;
  }
  /** How plain parts are lit, as Python's View.lighting: 'headlight' (the default) or 'studio' (a key light fixed above the scene, an ambient and a camera fill). */
  get lighting() { return this._lib.fn.lighting(this._live('cadaclysm_view_lighting')) === 1 ? 'studio' : 'headlight'; }
  set lighting(name) { this._ok(this._lib.fn.set_lighting(this._live('cadaclysm_view_set_lighting'), _name(LIGHTING, name, 'lighting')), 'lighting'); }
  /** Whether parts whose material has a base-colour texture (a glTF's, `Node.material`) draw it -- true, the
   *  default -- or draw in their colour, as every CAD part does (1.33). The terminal and render-view libraries
   *  draw colours either way. */
  get textures() { return Boolean(this._lib.fn.textures(this._live('cadaclysm_view_textures'))); }
  set textures(on) { this._ok(this._lib.fn.set_textures(this._live('cadaclysm_view_set_textures'), Boolean(on)), 'textures'); }
  // -- the timeline --
  /** Play at `speed` times real time; it stops at its end unless `setLoop()` is on; at the end it starts again from 0. */
  play(speed = 1) { this._ok(this._lib.fn.timeline_play(this._live('cadaclysm_view_timeline_play'), Number(speed)), 'play'); }
  pause() { this._ok(this._lib.fn.timeline_pause(this._live('cadaclysm_view_timeline_pause')), 'pause'); }
  /** Set the clock, clamped to [0, duration]. */
  seek(seconds) { this._ok(this._lib.fn.timeline_seek(this._live('cadaclysm_view_timeline_seek'), Number(seconds)), 'seek'); }
  setLoop(on = true) { this._ok(this._lib.fn.timeline_set_loop(this._live('cadaclysm_view_timeline_set_loop'), Boolean(on)), 'setLoop'); }
  /**
   * Plays the kernel `animation` (a blacksmith Animation) on this view's timeline (view ABI 1.27) and
   * returns the track's id (1 or more). Each binding names an animation target and what it moves:
   * `{ target, item, node }` or `[target, item, node?]`, `item` an Item or its id, `node` a Node or its
   * index (none: the item itself). The view plays its own copy, so the animation may be closed at once.
   */
  playAnimation(animation, bindings) {
    const list = Array.from(bindings ?? [], (b, k) => _binding(b, k));
    const raw = animation == null ? null : animation._handle;
    const id = this._lib.fn.play_animation(this._live('cadaclysm_view_play_animation'), raw, list.length ? list : null, list.length);
    if (!id) throw this._lib.failure('playAnimation');
    return id;
  }
  /** Removes the animation track `track` (from `playAnimation`) and restores what it moved (view ABI 1.27). */
  removeTrack(track) { this._ok(this._lib.fn.timeline_remove(this._live('cadaclysm_view_timeline_remove'), _u32Of(track, 'removeTrack: track')), 'removeTrack'); }
  get time() { return this._lib.fn.timeline_time(this._live('cadaclysm_view_timeline_time')); }
  get duration() { return this._lib.fn.timeline_duration(this._live('cadaclysm_view_timeline_duration')); }
  get playing() { return Boolean(this._lib.fn.timeline_playing(this._live('cadaclysm_view_timeline_playing'))); }
  /** One line per track at the clock's time, e.g. "move 370 of 638 \u00b7 T1 flat 6 mm \u00b7 X12.3 Y-4.0 Z7.0". */
  status() {
    const p = this._live('cadaclysm_view_timeline_status');
    let n = Number(this._lib.fn.timeline_status(p, null, 0));
    while (n) {
      const buf = Buffer.alloc(n + 1);
      const got = Number(this._lib.fn.timeline_status(p, buf, n + 1));
      if (got < n + 1) return got ? buf.toString('utf8', 0, got).split('\n') : [];   // 0: the line emptied between the calls
      n = got;   // the line grew between the two calls: ask again with room for it
    }
    return [];
  }
  get needsDraw() { return Boolean(this._lib.fn.needs_draw(this._live('cadaclysm_view_needs_draw'))); }
  /**
   * What the view has drawn (cadaclysm_view_stats, 1.25): `{ framesDrawn, lastFrameMs, lastGpuMs, triangles, drawCalls }`.
   * `framesDrawn` counts every frame drawn to the window and every `image()` rendered -- a pump or draw that owes
   * nothing adds none, so an FPS counter read from it stays right while the scene is still; `lastGpuMs` is -1 where
   * the GPU's time cannot be measured.
   */
  stats() {
    const out = { size: SIZE('CadaclysmViewStats') };
    this._ok(this._lib.fn.stats(this._live('cadaclysm_view_stats'), out), 'stats');
    return { framesDrawn: Number(out.frames_drawn), lastFrameMs: out.last_frame_ms, lastGpuMs: out.last_gpu_ms,
      triangles: Number(out.triangles), drawCalls: out.draw_calls };
  }
  // -- the rest
  /** What is under pixel (x, y) of `viewport`: `{ item, node, face, clicks, point }`, or null for nothing. */
  // A view never drawn is drawn first: the library answers a pick from the frame it has drawn.
  // A failure other than "no answer yet" throws at once with the library's own message.
  pick(x, y, viewport = 0) {
    if (!this._drawn) this.draw();
    const p = this._live('cadaclysm_view_request_pick_in');
    this._void('request_pick_in', viewport, x, y);
    const out = _rawPick();
    let waiting = '';
    for (let i = 0; i < 200; i++) {
      this.draw();
      if (this._lib.fn.pick_result(p, out)) return _hit(out) ? _pick(out) : null;
      waiting = this._lib.lastError();
      if (waiting && !waiting.endsWith('no pick result')) throw new ViewError(waiting);
      _sleep(10);
    }
    throw new ViewError(`pick: the answer never landed (${waiting || 'no error reported'})`);
  }
  /**
   * The newest pick answer that has landed, without asking or waiting (Python's `last_pick`):
   * a click or tap in the view's own window (`pump` lands them as it draws), a double click's
   * (`clicks` 2), or one an `input` asked for, landed by the draws after it. `undefined` while
   * none has; `null` for a click on nothing; else `{ item, node, face, clicks, point }`. Each
   * answer is read once, and a newer one replaces one not read yet. A failure other than "no
   * answer yet" throws the library's own message.
   */
  lastPick() {
    const out = _rawPick();
    if (this._lib.fn.pick_result(this._live('cadaclysm_view_pick_result'), out)) return _hit(out) ? _pick(out) : null;
    const waiting = this._lib.lastError();
    if (waiting && !waiting.endsWith('no pick result')) throw new ViewError(waiting);
    return undefined;
  }
  /**
   * What a snap may land on (cadaclysm_view.py's `set_snap`): 'default' (the default: the first eight
   * and 'point'), 'all', one kind's name, an array of names, or null to switch snapping off -- 'vertex',
   * 'midpoint', 'centre' (a circular edge's), 'quadrant', 'edge', 'face', 'grid' and 'plane'; 1.30's 'end'
   * (a lines or curves item's piece ends), 'intersection' (edges crossing on screen), 'point' (an item's
   * setSnapPoints) and 'alignment' (lined up with an earlier snap). `aperturePx`: how far from the cursor
   * a point kind may lie (0: the library's default, 10 points); `marker`: whether the view draws its
   * marker at the snap. A view starts with snapping off; once on, a mouse over a view in its own
   * window snaps, and so does a click (`lastSnap` reads them); `snap` asks one at any pixel.
   */
  setSnap(kinds = 'default', options = {}) {
    const o = options ?? {};
    let bits = 0;
    if (typeof kinds === 'string' && Object.hasOwn(SNAP_SETS, kinds)) bits = SNAP_SETS[kinds];
    else if (kinds !== null) {
      for (const name of typeof kinds === 'string' ? [kinds] : Array.isArray(kinds) ? kinds : [kinds]) {
        if (!Object.hasOwn(SNAP_KINDS, name)) throw new ViewError(`snap kind ${_kind(name)}: one of ${Object.keys(SNAP_KINDS).join(', ')}`);
        bits |= SNAP_KINDS[name];
      }
    }
    const raw = { size: SIZE('CadaclysmViewSnapSettings'), kinds: bits, aperture_px: _finite(o.aperturePx ?? 0, 'setSnap aperturePx'), marker: (o.marker ?? true) ? 1 : 0 };
    this._ok(this._lib.fn.set_snap(this._live('cadaclysm_view_set_snap'), raw), 'setSnap');
  }
  /**
   * The snap under pixel (x, y) of `viewport`: `{ kind, point, item, node, face, edge, tangent, axis,
   * radius, distancePx, clicks, label, lockedAngle, guides }` (see `_snap`), or null where nothing in the kinds setSnap chose lies there --
   * always null while snapping is off. Draws until the answer lands, as `pick` does (a never-drawn
   * view first). A failure other than "no answer yet" throws at once with the library's own message.
   */
  snap(x, y, viewport = 0) {
    if (!this._drawn) this.draw();
    const p = this._live('cadaclysm_view_request_snap_in');
    this._void('request_snap_in', viewport, x, y);
    const out = _rawSnap();
    let waiting = '';
    for (let i = 0; i < 200; i++) {
      this.draw();
      if (this._lib.fn.snap_result(p, out)) return out.kind ? _snap(out) : null;
      waiting = this._lib.lastError();
      if (waiting && !waiting.endsWith('no snap result')) throw new ViewError(waiting);
      _sleep(10);
    }
    throw new ViewError(`snap: the answer never landed (${waiting || 'no error reported'})`);
  }
  /**
   * The newest snap answer that has landed, without asking or waiting (cadaclysm_view.py's
   * `last_snap`): a hover or click in the view's own window (`pump` lands them as it draws), or one
   * `snap` asked. `undefined` while none has; `null` for a snap that found nothing; else a snap.
   * Each answer is read once; a hover's never replaces a click's not read yet.
   */
  lastSnap() {
    const out = _rawSnap();
    if (this._lib.fn.snap_result(this._live('cadaclysm_view_snap_result'), out)) return out.kind ? _snap(out) : null;
    const waiting = this._lib.lastError();
    if (waiting && !waiting.endsWith('no snap result')) throw new ViewError(waiting);
    return undefined;
  }
  /** Hides the snap marker and drops any snap asked or answered and not yet read. */
  clearSnap() { this._void('clear_snap'); }
  /** 1.37: how many items are shown: meshes, scenes, solids, lines, curves, points, text, images, stocks and overlays, whatever `Item.remove` takes. What `showPmi` draws is not counted. */
  itemCount() { return this._lib.fn.item_count(this._live('cadaclysm_view_item_count')); }
  /** 1.37: the shown items in drawing order: the scene's items as they were shown, then the overlays. An item this wrapper made is the object it returned; one it has no object for is an `Item` made from the id. */
  items() {
    const view = this._live('cadaclysm_view_items');
    for (;;) {
      const total = this._lib.fn.items(view, null, 0);
      const out = new Uint32Array(Math.max(total, 1));
      const got = this._lib.fn.items(view, out, total);
      if (got <= total) return Array.from(out.subarray(0, got), (id) => this._items.get(id) ?? new Item(this, id, null));
    }
  }
  /** 1.44: every item taken away in one call, overlays too: a fresh start -- the next item shown is framed as a new view's first. The camera, style, lighting and viewports stay. */
  clear() {
    this._ok(this._lib.fn.clear(this._live('cadaclysm_view_clear')), 'clear');
    for (const item of this._items.values()) item.shown = null;
    this._items.clear();
  }
  /**
   * 1.37: the ground grid's look. `axes` marks the two lines through the world origin; `step` is the line spacing and `extent` its half-size
   * in world units (absent or null: automatic, from the scene); `fit` is how automatic values follow the scene: 'steady' (the
   * default), 'follow' (laid again as items come and go) or 'hold' (kept as first laid). A negative or non-finite `step` or
   * `extent` and an unknown `fit` throw. The render-view library refuses it.
   */
  setGrid(options = {}) {
    const { axes = false, step = null, extent = null, fit = 'steady' } = options ?? {};
    const code = _name(GRID_FITS, fit, 'setGrid fit');
    const auto = (v, what) => (v == null ? 0 : _finite(v, what));
    const s = auto(step, 'setGrid step'), e = auto(extent, 'setGrid extent');
    this._ok(this._lib.fn.set_grid_style(this._live('cadaclysm_view_set_grid_style'), axes ? 1 : 0, s, e, code), 'setGrid');
  }
  /**
   * The plane 'grid' and 'plane' snaps land on, in place of the ground grid: through `origin`, its
   * grid lines along `xAxis` and across it, `step` apart (0: the ground grid's spacing), facing
   * `normal`. `xAxis` and `normal` need not be unit length but must not be parallel. null as
   * `origin` puts the ground grid back.
   */
  setWorkPlane(origin, xAxis = [1, 0, 0], normal = [0, 0, 1], step = 0) {
    if (origin == null) { this._ok(this._lib.fn.clear_work_plane(this._live('cadaclysm_view_clear_work_plane')), 'setWorkPlane'); return; }
    const o = Float64Array.from(_fixed(origin, 3, 'setWorkPlane origin'));
    const x = Float64Array.from(_fixed(xAxis, 3, 'setWorkPlane xAxis'));
    const n = Float64Array.from(_fixed(normal, 3, 'setWorkPlane normal'));
    this._ok(this._lib.fn.set_work_plane(this._live('cadaclysm_view_set_work_plane'), o, x, n, _finite(step, 'setWorkPlane step')), 'setWorkPlane');
  }
  /**
   * The angle lock (1.30): snaps that land on no point kind turn about `point` (world, three numbers)
   * onto the nearest multiple of `step` radians (0 < step <= π; default 15°, 0.2618), in the work plane's directions or the
   * plane facing the eye; the answer is kind 'plane' with its `lockedAngle` and the lock's ray as its
   * guide. null clears it (a NULL point goes to the library, the step ignored). Other than three numbers
   * is refused before the call; the library refuses a point that is not finite and a step out of range
   * in its own words. The terminal library refuses it.
   */
  setSnapBase(point, step = 15 * DEG) {
    const p = this._live('cadaclysm_view_set_snap_base');
    let xyz = null;
    if (point != null) {
      // Any array-like of numbers (an Array, a typed array, { length, 0.. }), as the typings say; text is not one.
      const v = typeof point === 'object' && typeof point.length === 'number' ? Array.from(point, Number) : null;
      if (v === null) throw new ViewError(`setSnapBase point: 3 numbers, not ${_kind(point)}`);
      if (v.length !== 3) throw new ViewError(`setSnapBase point: 3 numbers, not ${v.length}`);
      xyz = Float32Array.from(v);
    }
    this._ok(this._lib.fn.set_snap_base(p, xyz, step), 'setSnapBase');
  }
  /**
   * How far a pick reaches for lines, curves, points and glyphs (1.30), in points (times the screen
   * density): 0 restores the default, 4; others clamp to 1..32. Faces are always the pixel's. The
   * library refuses a negative size or one that is not finite, in its own words. The terminal library
   * keeps it, but its picks are face picks.
   */
  setPickAperture(points) {
    this._ok(this._lib.fn.set_pick_aperture(this._live('cadaclysm_view_set_pick_aperture'), points), 'setPickAperture');
  }
  /**
   * What lies in a rectangle of `viewport` (1.30; device pixels from its top left, a negative `w` or `h`
   * flipping it), CPU only: with `crossing` (the default), everything with a visible part inside, else
   * what lies wholly inside and is visible. Hidden things come only drawn x-ray or on top; text, images,
   * overlays, viewport labels, machining stocks and isocurves are left out. Every hit as `{ item, kind,
   * index }`, sorted by item, kind and index: 'face' (numbered as pick numbers it), 'node' (an item with
   * no face ranges), 'segment' (a lines item's segment, a curves item's Bezier), 'edge' (a kernel
   * solid's or read scene's edge index) or 'point' (a point's or glyph's index). An exact item shown with
   * no mesh has edges here, no faces. A rectangle wholly off the viewport, and a lost device, answer [].
   * The library refuses a rectangle that is not finite and an unknown viewport in its own words.
   */
  pickRect(x, y, w, h, { crossing = true, viewport = 0 } = {}) {
    const p = this._live('cadaclysm_view_pick_rect');
    const ask = (capacity) => {
      const out = Array.from({ length: capacity }, () => ({ item: 0, kind: 0, index: 0 }));
      return [Number(this._lib.fn.pick_rect(p, viewport, x, y, w, h, Boolean(crossing), out, capacity)), out];
    };
    let [total, out] = ask(64);
    if (total === 0) {
      const why = this._lib.lastError();   // this call's own refusal: the library cleared the error first
      if (why) throw new ViewError(why);
      return [];
    }
    // The count rule: asked again with a buffer of the total, never a cut list.
    if (total > out.length) [total, out] = ask(total);
    return out.slice(0, Math.min(total, out.length)).map((r) => ({ item: r.item,
      kind: Object.keys(HIT_KINDS).find((k) => HIT_KINDS[k] === r.kind) ?? String(r.kind), index: r.index }));
  }
  /**
   * The PMI item a pick landed on (view ABI 1.35): `pick` as `pick`, `lastPick` or a pick event give it.
   * A segment of a scene's PMI lines, its label, or what its highlight lights each answer `{ item, index }`
   * -- the scene's Item and the PMI index as the reader numbers it (`setPmiHighlight` takes it); anything
   * else, and a null pick, answer null.
   */
  pmiAt(pick) {
    if (pick == null) return null;
    const segment = pick.segment == null ? PMI_NONE : pick.segment;
    const scene = [0];
    const index = this._lib.fn.pmi_at(this._live('cadaclysm_view_pmi_at'), _u32Of(pick.item, 'pmiAt: item'), _u32Of(segment, 'pmiAt: segment'), scene);
    if (index === PMI_NONE || !scene[0]) return null;
    return { item: this._items.get(scene[0]) ?? new Item(this, scene[0], null), index };
  }
  draw() { this._ok(this._lib.fn.draw(this._live('cadaclysm_view_draw')), 'draw'); this._drawn = true; }
  /**
   * The oldest input event the view's own window handled and has not handed out yet (view ABI 1.26),
   * without waiting; null while none waits. The window still orbits, zooms and closes by itself -- the
   * events report, they do not intercept. Each is `{ type, timeMs, dropped, ... }`: `timeMs` the
   * library's own clock (only differences mean anything), `dropped` how many events a full queue (1024)
   * dropped just before this one, and by `type`:
   * - 'pointer_down', 'pointer_move', 'pointer_up': `x`, `y` (physical pixels), `button` (0 left,
   *   1 middle, 2 right; 0 for a move), `pointer` ('mouse', 'touch', 'pen'), `pointerId`;
   * - 'wheel': `x`, `y`, `wheelY` (a DOM deltaY: negative forward, about 100 a notch);
   * - 'key_down', 'key_up': `key` (the DOM code: 'KeyR', 'Digit1', 'Space', 'Escape', 'ArrowUp'...), `repeat`;
   * - the pointer, wheel and key events also `shift`, `ctrl`, `alt`, `meta`;
   * - 'resize': `width`, `height`;
   * - 'pick': `pick` -- a click's answer, as `lastPick` also gives it (null for nothing);
   * - 'snap': `snap` -- a hover's or click's snap with snapping on (null for none);
   * - 'close': `camera` -- the window closed; the camera it closed on, as `run` returns it.
   * A view in a host's window, or offscreen, queues nothing. Still read after the window has closed.
   * A failure other than "no event" throws the library's own message.
   */
  nextEvent() {
    // Not _live(): the queue is read after the window has closed (its 'close' event last).
    if (this._pointer === null) throw new ViewError('cadaclysm_view_next_event: the view is closed');
    // The none values (Global (c)): a library that leaves the tail untouched reads as no label and no segment.
    const out = { size: SIZE('CadaclysmViewInputEvent'), pick_viewport_label: -1, pick_segment: SNAP_NONE };
    if (this._lib.fn.next_event(this._pointer, out)) return _event(out, this._yUp);
    const why = this._lib.lastError();
    if (why && !why.endsWith('no event')) throw new ViewError(why);
    return null;
  }
  /**
   * Closes the view's own window as its close button does (view ABI 1.26): `closed` turns true, a
   * 'close' event is queued and a loop around `pump` ends; `close()` still owes the destroy. Nothing for
   * a window already closed; a view in a host's window, or offscreen, has none to close (refused).
   */
  closeWindow() {
    if (this._pointer !== null && this._windowClosed) return;
    this._ok(this._lib.fn.close(this._live('cadaclysm_view_close')), 'closeWindow');
    this._markClosed();
  }
  /**
   * Blocks until the window is closed; the camera it ended on and the last pick.
   *
   * With `onEvent` (view ABI 1.26), each input event (`nextEvent`'s objects) is handed to it on this
   * thread as the window handles it, between pumps -- it may change the scene or the camera. Returning
   * `false` closes the window and ends the run; anything else (undefined too) goes on. The 'close' event
   * is handed over last when the window closes by itself (Escape, its close button).
   */
  run(onEvent) {
    if (onEvent != null) return this._runWith(onEvent);
    const cam = { size: SIZE('CadaclysmViewCamera'), eye: [0, 0, 0], target: [0, 0, 0], up: [0, 0, 0], orthographic: 0 };
    const pick = _rawPick();
    this._ok(this._lib.fn.run(this._live('cadaclysm_view_run'), cam, pick), 'run');
    this._markClosed();
    return _camera(cam, pick, this._yUp);
  }
  /** `run(onEvent)`: pump 16 ms, hand over what queued, until the 'close' event. */
  _runWith(onEvent) {
    if (typeof onEvent !== 'function') throw new ViewError(`run: onEvent is a function, not ${typeof onEvent}`);
    let closedOn = null, picked = null, stopping = false;
    while (closedOn === null) {
      const state = this._windowClosed ? CLOSED : this._lib.fn.pump(this._live('cadaclysm_view_pump'), 16);
      if (state !== OPEN && state !== CLOSED) throw this._lib.failure('pump');
      for (let e = this.nextEvent(); e !== null; e = closedOn === null ? this.nextEvent() : null) {
        if (e.type === 'pick') picked = e.pick;
        if (e.type === 'close') {
          closedOn = e.camera;
          if (!stopping) onEvent(e);
        } else if (!stopping && onEvent(e) === false) {
          stopping = true;
          // As closeWindow, but the view kept to drain: the shared window's _markClosed destroys it.
          this._ok(this._lib.fn.close(this._live('cadaclysm_view_close')), 'closeWindow');
          this._windowClosed = true;
          _open.delete(this);
        }
      }
      if (state === CLOSED && closedOn === null) {
        this._markClosed();
        throw new ViewError('run: the window closed with no close event');
      }
    }
    // The answer the last click left for lastPick, taken as run() takes it; else the last pick event's.
    const out = _rawPick();
    if (this._lib.fn.pick_result(this._pointer, out)) picked = _hit(out) ? _pick(out) : null;
    this._markClosed();
    return { ...closedOn, pick: picked };
  }
  /**
   * Text shown as one item: a label (pixels, anchored to `at`) or world text (`mode: 'world'`,
   * lying in the plane of `right` and `up` through `at`). See cadaclysm_view_show_text.
   */
  showText(text, at, options = {}) {
    const o = options ?? {};
    const raw = {
      size: SIZE('CadaclysmViewText'),
      text: _textOf(text, 'showText'),
      mode: _name(TEXT_MODES, o.mode ?? 'label', 'mode'),
      at: _fixed(at, 3, 'showText at'),
      right: o.right == null ? [0, 0, 0] : _fixed(o.right, 3, 'showText right'),
      up: o.up == null ? [0, 0, 0] : _fixed(o.up, 3, 'showText up'),
      height: _finite(o.size ?? 12, 'showText size'),
      rgb: Array.from(_rgb(o.colour ?? 'white', 'showText colour', this._lib)),
      align: _name(ALIGN, o.align ?? 'bottom-left', 'align'),
      offset: o.offset == null ? [0, 0] : _fixed(o.offset, 2, 'showText offset'),
      box_rgba: o.box == null ? [0, 0, 0, 0] : Array.from(_rgba(o.box, 'showText box', this._lib)),
      box_padding: _finite(o.padding ?? 4, 'showText padding'),
      on_top: o.onTop ? 1 : 0,
      font: _fontId(o.font ?? 0),
    };
    return this._item(this._lib.fn.show_text(this._live('cadaclysm_view_show_text'), raw), null, 'showText');
  }
  // -- overlays (1.24): a HUD over the whole window
  _overlay(id, shown, anchor, what) {
    if (!id) throw this._lib.failure(what);
    const item = new Overlay(this, id, shown, anchor);
    this._items.set(id, item);
    return item;
  }
  /**
   * A 2D shape over the window: `shape` -- a blacksmith Profile, an array of them (one overlay, their
   * fills together by the even-odd rule: a crosshair's two strokes, a frame's two loops), or rational
   * cubic Beziers, sixteen numbers each (a profile's `beziers()`) -- in pixels (one profile unit a
   * pixel, y up), its origin hung `x`, `y` pixels inward from `anchor`. A profile is a sketch, so it
   * draws as its outline by default: `style.stroke` a colour, or 'none'; unset, the first coloured
   * profile's own colour, else white; `style.strokeWidth` pixels (1). `style.fill` only where given (a
   * colour, or 'none'): closed loops filled, holes cut -- a panel needs one. Fill only is a `fill` and
   * `stroke: 'none'`; neither a fill nor a stroke is refused. `style.order` (lower draws first;
   * shapes, text and images share it). A click on it picks it (`pick.overlay`) and nothing beneath.
   */
  showOverlay(shape, anchor, x, y, style = {}) {
    const s = style ?? {};
    let beziers, own = null;
    const isProfile = (p) => p != null && typeof p === 'object' && typeof p.beziers === 'function';
    if (isProfile(shape) || (Array.isArray(shape) && shape.length && shape.every(isProfile))) {
      const list = isProfile(shape) ? [shape] : shape;
      beziers = Float32Array.from(list.flatMap((p) => Array.from(p.beziers())));
      const coloured = list.map((p) => p.colour).find((c) => c != null);
      if (coloured) own = Float32Array.from([coloured[0], coloured[1], coloured[2], 1]);
    } else {
      if (shape == null) throw new ViewError('showOverlay: a profile, profiles or Beziers, not null');
      beziers = _f32(shape);
    }
    if (beziers.length === 0 || beziers.length % 16) throw new ViewError(`showOverlay: 16 numbers a curve, at least one, not ${beziers.length}`);
    const code = _name(ALIGN, anchor, 'anchor');
    const none = (c) => typeof c === 'string' && c.trim().toLowerCase() === 'none';
    const stroke = none(s.stroke) ? null
      : _rgba(s.stroke, 'showOverlay stroke', this._lib) ?? own ?? Float32Array.from([1, 1, 1, 1]);
    const fill = none(s.fill) ? null : _rgba(s.fill, 'showOverlay fill', this._lib);
    if (fill == null && stroke == null) throw new ViewError('showOverlay: neither a fill nor a stroke');
    const raw = {
      size: SIZE('CadaclysmViewOverlay'), anchor: code, beziers, curve_count: beziers.length / 16,
      order: Math.trunc(_finite(s.order ?? 0, 'showOverlay order')),
      offset: [_finite(x, 'showOverlay x'), _finite(y, 'showOverlay y')],
      has_fill: fill ? 1 : 0, fill_rgba: fill ? Array.from(fill) : [0, 0, 0, 0],
      has_stroke: stroke ? 1 : 0, stroke_rgba: stroke ? Array.from(stroke) : [0, 0, 0, 0],
      stroke_width: _finite(s.strokeWidth ?? 1, 'showOverlay strokeWidth'),
    };
    return this._overlay(this._lib.fn.show_overlay(this._live('cadaclysm_view_show_overlay'), raw), shape, anchor, 'showOverlay');
  }
  /**
   * Text over the window: its box hangs from `anchor` by the same point (its top-right corner for
   * 'top-right'), `x`, `y` pixels inward -- the box's padding included where it has one. `options` as
   * showText's (`size`, `colour`, `box`, `padding`, `font`), in pixels, and `order`; its mode, align,
   * offset, onTop, right and up are not read. `setText` changes it cheaply (a frame counter).
   */
  showOverlayText(text, anchor, x, y, options = {}) {
    const o = options ?? {};
    const raw = {
      size: SIZE('CadaclysmViewText'),
      text: _textOf(text, 'showOverlayText'),
      mode: TEXT_SCREEN,
      at: [0, 0, 0], right: [0, 0, 0], up: [0, 0, 0],
      height: _finite(o.size ?? 12, 'showOverlayText size'),
      rgb: Array.from(_rgb(o.colour ?? 'white', 'showOverlayText colour', this._lib)),
      align: _name(ALIGN, anchor, 'anchor'),
      offset: [_finite(x, 'showOverlayText x'), _finite(y, 'showOverlayText y')],
      box_rgba: o.box == null ? [0, 0, 0, 0] : Array.from(_rgba(o.box, 'showOverlayText box', this._lib)),
      box_padding: _finite(o.padding ?? 4, 'showOverlayText padding'),
      on_top: 1,
      font: _fontId(o.font ?? 0),
      order: Math.trunc(_finite(o.order ?? 0, 'showOverlayText order')),
    };
    return this._overlay(this._lib.fn.show_text(this._live('cadaclysm_view_show_text'), raw), text, anchor, 'showOverlayText');
  }
  /**
   * An image over the window: `rgba` (`width * height * 4` bytes, rows from the top, straight alpha),
   * its box hanging from `anchor` by the same point, `x`, `y` pixels inward; `options.drawWidth` x
   * `options.drawHeight` pixels (0: its own size), `options.opacity` (1) and `options.order`.
   */
  showOverlayImage(rgba, width, height, anchor, x, y, options = {}) {
    const o = options ?? {};
    if (!Number.isInteger(width) || !Number.isInteger(height) || width < 0 || height < 0 || width > 0xFFFFFFFF || height > 0xFFFFFFFF) {
      throw new ViewError(`showOverlayImage: a size of ${width} x ${height} pixels`);
    }
    const pixels = rgba instanceof Uint8Array ? rgba : Uint8Array.from(rgba ?? []);
    const need = BigInt(width) * BigInt(height) * 4n;
    if (need !== BigInt(pixels.length)) throw new ViewError(`showOverlayImage: ${width} x ${height} pixels need ${need} bytes (w * h * 4), not ${pixels.length}`);
    const opacity = _finite(o.opacity ?? 1, 'showOverlayImage opacity');
    if (opacity <= 0) throw new ViewError(`showOverlayImage: opacity ${opacity}: more than 0, at most 1 (0 would be the library's 1)`);
    const raw = {
      size: SIZE('CadaclysmViewOverlayImage'), anchor: _name(ALIGN, anchor, 'anchor'), rgba: _nonNull(pixels), width, height,
      offset: [_finite(x, 'showOverlayImage x'), _finite(y, 'showOverlayImage y')],
      extent: [_finite(o.drawWidth ?? 0, 'showOverlayImage drawWidth'), _finite(o.drawHeight ?? 0, 'showOverlayImage drawHeight')],
      opacity, order: Math.trunc(_finite(o.order ?? 0, 'showOverlayImage order')),
    };
    return this._overlay(this._lib.fn.show_overlay_image(this._live('cadaclysm_view_show_overlay_image'), raw), null, anchor, 'showOverlayImage');
  }
  /**
   * 1.43: draw the view into `rect` ([x, y, width, height] from the top left; the whole texture by default) of the
   * host's `texture`, on the device `onNative` was given, with no copy (cadaclysm_view_draw_into_native).
   * `texture`: the 40 bytes of a compushady resource's `export_native()`, or an object whose `exportNative()` gives
   * them -- its `width`, `height` and `format` (a DXGI number: RGBA8 or BGRA8, plain or sRGB, RGBA16F or RGB10A2)
   * read from the object or given in `options`. `options`: `state` where the texture is and stays ('common', the
   * default, or 'render_target'); `depth` none, or a D32_FLOAT texture of the same size given the picture's depth,
   * reversed; `layer` the array layer (0); `background` the clear colour (the view's own by default); `camera`
   * `{ view, projection, eye }` (16, 16 and 3 numbers, column-major, depth 0 near 1 far) to draw through instead of
   * the view's own camera -- which is resized to the rect so it frames for the rect's aspect. Synchronous: what the
   * host submits after it runs after it.
   */
  drawInto(texture, rect = null, options = {}) {
    const o = options ?? {};
    const what = 'drawInto';
    const t = _nativeTexture(texture, `${what}: texture`, o.state ?? 'common', o.width, o.height, o.format);
    if (!NATIVE_FORMATS.includes(t.format)) throw new ViewError(`${what}: texture format ${t.format}: RGBA8 or BGRA8 (plain or sRGB), RGBA16F or RGB10A2`);
    const r = rect == null ? [0, 0, t.width, t.height] : Array.from(rect, Number);
    if (r.length !== 4 || !r.every(_pixels)) throw new ViewError(`${what}: rect is [x, y, width, height] in pixels, not ${JSON.stringify(rect)}`);
    const shot = {
      size: SIZE('CadaclysmViewTargetShot'), layer: _u32Of(o.layer ?? 0, `${what} layer`), colour: t,
      depth: o.depth == null ? _noTexture() : _nativeTexture(o.depth, `${what}: depth`, 'depth_write', t.width, t.height, D32_FLOAT),
      rect: r, layer_mask: 0, has_background: o.background == null ? 0 : 1,
      background: o.background == null ? [0, 0, 0] : Array.from(_rgb(o.background, `${what} background`, this._lib)),
    };
    if (o.camera == null) {
      const p = this._live('cadaclysm_view_draw_into_native');
      const [w, h] = this.size;
      if (w !== r[2] || h !== r[3]) this.resize(r[2], r[3]);
      const c = { size: SIZE('CadaclysmViewViewportCamera') };
      this._ok(this._lib.fn.viewport_camera(p, 0, c), what);
      Object.assign(shot, { view: Array.from(c.view), projection: Array.from(c.projection), eye: Array.from(c.eye) });
    } else {
      Object.assign(shot, {
        view: _fixed(o.camera.view, 16, `${what} camera.view`), projection: _fixed(o.camera.projection, 16, `${what} camera.projection`),
        eye: _fixed(o.camera.eye, 3, `${what} camera.eye`),
      });
    }
    this._ok(this._lib.fn.draw_into_native(this._live('cadaclysm_view_draw_into_native'), shot, 1), what);
    // The view keeps what it adopted unreferenced: keep the objects alive as long as it may.
    for (const kept of [texture, o.depth]) {
      if (kept != null && !(kept instanceof Uint8Array) && !(kept instanceof ArrayBuffer) && !this._adopted.includes(kept)) this._adopted.push(kept);
    }
    this._adopted.splice(0, Math.max(0, this._adopted.length - ADOPTED_KEPT));
  }
  /**
   * 1.45: a colour scale over the window (OCCT's AIS_ColorScale): `options.ramp`'s bar ('rainbow'), `range[0]` at its
   * bottom and `range[1]` at its top (a FeMesh's `range`), `options.labels` values beside it (2 to 64;
   * null: 5, or a value at each step's end with `options.bands`, the bar in that many even steps, up to 256, as a
   * banded showFeMesh's), `options.title` over it, white on a dark box hung `x`, `y` pixels inward from `anchor` ('top-right');
   * `options.bar` its [width, height] ([18, 200]) and `options.textSize` the text's height (12), in pixels;
   * `options.order` as an overlay's. An Overlay: moved and removed as one. The library refuses where it draws no
   * overlay images (the terminal).
   */
  showColourScale(range, anchor = 'top-right', x = 0, y = 0, options = {}) {
    const o = options ?? {};
    const what = 'showColourScale';
    const raw = {
      size: SIZE('CadaclysmViewColourScale'), ramp: _ramp(o.ramp ?? 'rainbow', what), range: _fixed(range, 2, `${what} range`),
      anchor: _name(ALIGN, anchor, 'anchor'), labels: _u32Of(o.labels ?? 0, `${what} labels`),
      offset: [_finite(x, `${what} x`), _finite(y, `${what} y`)], bar: _fixed(o.bar ?? [18, 200], 2, `${what} bar`),
      text_height: _finite(o.textSize ?? 12, `${what} textSize`), order: Math.trunc(_finite(o.order ?? 0, `${what} order`)),
      title: o.title == null ? null : _textOf(o.title, what), bands: _u32Of(o.bands ?? 0, `${what} bands`),
    };
    return this._overlay(this._lib.fn.show_colour_scale(this._live('cadaclysm_view_show_colour_scale'), raw), null, anchor, what);
  }
  /** The shared body of showViewCube and showTrihedron. */
  _orientation(entry, what, anchor, x, y, options) {
    const o = options ?? {};
    const raw = {
      size: SIZE('CadaclysmViewOrientation'), anchor: _name(ALIGN, anchor, 'anchor'),
      offset: [_finite(x, `${what} x`), _finite(y, `${what} y`)],
      side: o.side == null ? 0 : _finite(o.side, `${what} side`), order: Math.trunc(_finite(o.order ?? 0, `${what} order`)),
    };
    return this._overlay(this._lib.fn[entry](this._live(`cadaclysm_view_${entry}`), raw), null, anchor, what);
  }
  /**
   * 1.45: a view cube over the window (OCCT's AIS_ViewCube): a cube in the world's axes, each face named, turning with
   * the camera, `options.side` pixels square (null: 96) hung `x`, `y` pixels inward from `anchor` ('top-right'),
   * `options.order` as an overlay's. A pick over one of its faces answers the cube's id with `overlay` true and `face`
   * the face's number (CUBE_FACES; pass it to aimCubeFace); beside its faces a pick goes through. An Overlay: moved and
   * removed as one. The library refuses where it draws no overlay images (the terminal).
   */
  showViewCube(anchor = 'top-right', x = 0, y = 0, options = {}) {
    return this._orientation('show_view_cube', 'showViewCube', anchor, x, y, options);
  }
  /**
   * 1.45: the world's axes over the window (OCCT's AIS_Trihedron as a corner widget): X red, Y green, Z blue, turning
   * with the camera, `options.side` pixels square (null: 80) hung `x`, `y` pixels inward from `anchor` ('bottom-left').
   * A pick goes through it. An Overlay. The library refuses where it draws no overlay images.
   */
  showTrihedron(anchor = 'bottom-left', x = 0, y = 0, options = {}) {
    return this._orientation('show_trihedron', 'showTrihedron', anchor, x, y, options);
  }
  /**
   * 1.45: viewport 0's camera turned to look square into view cube face `face` -- a name of CUBE_FACES or the number a
   * pick over the cube answered. An unknown name is refused here; a number past the six or a camera that cannot be
   * aimed (a fixed one) by the library.
   */
  aimCubeFace(face) {
    let code = face;
    if (typeof face === 'string') {
      if (!Object.hasOwn(CUBE_FACES, face)) throw new ViewError(`aimCubeFace: face ${JSON.stringify(face)}: one of ${Object.keys(CUBE_FACES).join(', ')}`);
      code = CUBE_FACES[face];
    }
    this._ok(this._lib.fn.aim_cube_face(this._live('cadaclysm_view_aim_cube_face'), _u32Of(code, 'aimCubeFace face')), 'aimCubeFace');
  }
  /** One frame read back: `{ width, height, rgba }`, RGBA8, rows from the top. */
  image() {
    const p = this._live('cadaclysm_view_image');
    const w = [0], h = [0];
    if (!this._lib.fn.size(p, w, h)) throw this._lib.failure('image');   // the size the next frame is drawn at
    const need = BigInt(w[0]) * BigInt(h[0]) * 4n;
    if (need > BigInt(bufferConstants.MAX_LENGTH)) throw new ViewError(`image: ${w[0]} x ${h[0]} pixels (${need} bytes) is too large to read back`);
    const rgba = new Uint8Array(Number(need));
    if (!this._lib.fn.image(p, rgba, rgba.length)) throw this._lib.failure('image');
    return { width: w[0], height: h[0], rgba };
  }
  save(filePath) { const img = this.image(); fs.writeFileSync(filePath, _png(img.width, img.height, img.rgba)); }
  /**
   * `{ type: 'pointer_down'|'pointer_move'|'pointer_up'|'pointer_cancel'|'wheel'|'key', x, y, button,
   * shift, pointer, pointerId, wheelY, key, keyDown (default true), timeMs (default now) }` ->
   * the INPUT_* bits. On a window of the view's own, the close bit (Escape) ends it as the user
   * closing the window does: closed state, calls throw "window closed"; `close()` still owes the destroy.
   */
  input(event) {
    const raw = {
      size: SIZE('CadaclysmViewEvent'), kind: _name(EVENT, event.type, 'event type'), pointer_id: event.pointerId ?? 0,
      pointer: _name(POINTER, event.pointer ?? 'mouse', 'pointer'), button: event.button ?? 0, shift: event.shift ? 1 : 0,
      x: event.x ?? 0, y: event.y ?? 0, wheel_y: event.wheelY ?? 0, key: event.key ?? null,
      key_down: (event.keyDown ?? true) ? 1 : 0, time_ms: event.timeMs ?? performance.now(),
    };
    const bits = this._lib.fn.input(this._live('cadaclysm_view_input'), raw);
    if (!bits && this._lib.lastError()) throw this._lib.failure('input');
    if ((bits & INPUT_CLOSE) && this._own) this._markClosed();
    return bits;
  }
  resize(width, height) { this._ok(this._lib.fn.resize(this._live('cadaclysm_view_resize'), width, height), 'resize'); }
  /** `[width, height]`: what `image()` reads, in physical pixels. */
  get size() {
    const w = [0], h = [0];
    this._ok(this._lib.fn.size(this._live('cadaclysm_view_size'), w, h), 'size');
    return [w[0], h[0]];
  }
  /**
   * Levels of detail: parts of `minTriangles` or more (0: the library's 2,048) get coarser
   * levels, built in the background after each show; a moving frame draws as `motion` says --
   * 'detailed' keeps every frame whole but for levels within half a pixel, 'smooth' holds the
   * frame rate and refines once the camera rests (see `wakeMs`). `motion` null turns levels off.
   */
  setLod(motion = 'detailed', minTriangles = 0) {
    if (motion == null) { this._ok(this._lib.fn.set_lod(this._live('cadaclysm_view_set_lod'), null), 'setLod'); return; }
    if (!Number.isInteger(minTriangles) || minTriangles < 0 || minTriangles > 0xFFFFFFFF) throw new ViewError(`setLod: minTriangles is a count from 0 to 4294967295, not ${minTriangles}`);
    const raw = { size: SIZE('CadaclysmViewLod'), min_triangles: minTriangles, motion: _name(LOD_MOTION, motion, 'motion') };
    this._ok(this._lib.fn.set_lod(this._live('cadaclysm_view_set_lod'), raw), 'setLod');
  }
  /** Milliseconds until `needsDraw` turns true by itself; 0 when a draw is owed now, null when none is coming. */
  get wakeMs() { const ms = this._lib.fn.wake_ms(this._live('cadaclysm_view_wake_ms')); return ms === NONE_COMING ? null : ms; }
  /** The window closed (its close button, Escape, the end of `run`): closed state; the shared window is let go. */
  _markClosed() {
    this._windowClosed = true;
    _open.delete(this);
    if (_sharedView === this) { _sharedView = null; this.close(); }
  }
  /** Every item removed (the shared window's `show()` replaces what it shows). */
  _clear() { for (const item of [...this._items.values()]) item.remove(); }
  /** Destroy the view (and its window). Idempotent. */
  close() {
    if (this._pointer === null) return;
    const p = this._pointer;
    this._pointer = null;
    _open.delete(this);
    _finalizer.unregister(this);
    _views.delete(this._ref);
    for (const ref of [..._views]) if (ref.deref() === undefined) _views.delete(ref);   // views nobody held
    for (const item of this._items.values()) item.shown = null;
    this._items.clear();
    this._lib.fn.destroy(p);
  }
  [DISPOSE]() { this.close(); }
}

/** The camera `run` left, with `azimuth`/`elevation` (radians) as `show()` takes them (cadaclysm_view.py's `_camera`). */
function _camera(cam, pick, yUp) {
  const eye = Array.from(cam.eye), target = Array.from(cam.target), up = Array.from(cam.up);
  let d = eye.map((e, i) => e - target[i]);
  let upO = up;
  if (yUp) { d = [d[0], -d[2], d[1]]; upO = [up[0], -up[2], up[1]]; }
  const length = Math.hypot(...d) || 1;
  d = d.map((c) => c / length);
  let azimuth;
  if (Math.hypot(d[0], d[1]) < 1e-4) {
    const sign = d[2] < 0 ? -1 : 1;
    azimuth = Math.atan2(-sign * upO[1], -sign * upO[0]);
  } else azimuth = Math.atan2(d[1], d[0]);
  const elevation = Math.asin(Math.max(-1, Math.min(1, d[2])));
  return { eye, target, up, orthographic: Boolean(cam.orthographic), azimuth, elevation,
    pick: _hit(pick) ? _pick(pick) : null };
}

/** A CadaclysmViewInputEvent as the object `View.nextEvent` returns (see there); cadaclysm_view.py's `_event_dict`. */
function _event(e, yUp) {
  const type = INPUT_EVENTS[e.kind] ?? String(e.kind);
  const out = { type, timeMs: e.time_ms ?? 0, dropped: e.dropped ?? 0 };
  const m = e.modifiers ?? 0;
  const mods = { shift: Boolean(m & MODS.shift), ctrl: Boolean(m & MODS.ctrl), alt: Boolean(m & MODS.alt), meta: Boolean(m & MODS.meta) };
  if (type.startsWith('pointer_')) {
    const pointer = Object.keys(POINTER).find((k) => POINTER[k] === (e.pointer ?? 0)) ?? String(e.pointer);
    Object.assign(out, { x: e.x ?? 0, y: e.y ?? 0, button: e.button ?? 0, pointer, pointerId: e.pointer_id ?? 0, ...mods });
  } else if (type === 'wheel') {
    Object.assign(out, { x: e.x ?? 0, y: e.y ?? 0, wheelY: e.wheel_y ?? 0, ...mods });
  } else if (type === 'key_down' || type === 'key_up') {
    Object.assign(out, { key: _keyName(e.key), repeat: Boolean(e.repeat), ...mods });
  } else if (type === 'resize') {
    Object.assign(out, { width: e.width ?? 0, height: e.height ?? 0 });
  } else if (type === 'pick') {
    out.pick = _hit(e.pick, e.pick_viewport_label) ? _pick(e.pick, e.pick_viewport_label, e.pick_segment, e.pick_distance_px, e.pick_has_t, e.pick_t) : null;
  } else if (type === 'snap') {
    out.snap = e.snap?.kind ? _snap(e.snap, { label: e.snap_label, locked: e.snap_locked, locked_angle: e.snap_locked_angle,
      guide_count: e.snap_guide_count, guides: e.snap_guides }) : null;
  } else if (type === 'timeline') {
    // no fields beyond the stamp: the clock is View.time
  } else if (type === 'close') {
    const cam = e.camera ?? { eye: [0, 0, 0], target: [0, 0, 0], up: [0, 0, 0], orthographic: 0 };
    out.camera = _camera(cam, { item: 0, viewport_label: -1 }, yUp);
  } else throw new ViewError(`nextEvent: kind ${e.kind} is not a CADACLYSM_VIEW_INPUT_EVENT_* this SDK knows`);
  return out;
}

/** A `char key[32]` as koffi hands it (text, or its bytes): the name up to its NUL. */
function _keyName(key) {
  if (key == null) return '';
  if (typeof key === 'string') { const nul = key.indexOf('\0'); return nul < 0 ? key : key.slice(0, nul); }
  const bytes = Uint8Array.from(key, (b) => b & 0xFF);
  const nul = bytes.indexOf(0);
  return Buffer.from(nul < 0 ? bytes : bytes.subarray(0, nul)).toString('utf8');
}

/** A CadaclysmViewPick for the library to fill: `size` set, the none values (label -1, segment UINT32_MAX), every other field zero. */
function _rawPick() {
  return { size: SIZE('CadaclysmViewPick'), item: 0, node: 0, face: 0, clicks: 0, has_point: 0, point: [0, 0, 0], overlay: 0, viewport_label: -1,
    segment: SNAP_NONE, distance_px: 0, has_t: 0, t: 0 };
}

/**
 * A hit as every pick answer carries it (cadaclysm_view.py's `_pick_dict`): the item, node and
 * face, `clicks` (2 for a double click, else 1) and `point` -- where the ray met the model, in the
 * coordinates the items were shown in -- or null where the library read no depth (no hit to
 * place, a machining stock, the terminal library); `overlay` (1.24) true where the item is an
 * overlay: it was over the pixel, so nothing of the scene beneath it was picked (`face` is a text
 * overlay's line, else 0); `segment` (1.30) the wire hit's segment -- a lines item's segment, a
 * curves item's Bezier, a kernel solid's edge index -- or null for a face, a point, a glyph or a
 * label; `distancePx` (1.30) from the cursor to the hit in device pixels, 0 for a face; `t` (1.36) the curve
 * parameter at the hit on a showNurbs item, else null.
 */
function _pick(raw, label = raw.viewport_label, segment = raw.segment, distance = raw.distance_px, hasT = raw.has_t, t = raw.t) {
  return { item: raw.item, node: raw.node, face: raw.face, clicks: raw.clicks,
    point: raw.has_point ? Array.from(raw.point) : null, overlay: Boolean(raw.overlay), viewportLabel: label,
    segment: segment == null || segment === SNAP_NONE ? null : segment, distancePx: distance ?? 0, t: hasT ? t : null };
}

/** Whether a pick answer hit something: an item, or (1.28) a viewport's label (`viewport_label` -1 is none). */
function _hit(raw, label = raw?.viewport_label) {
  return Boolean(raw?.item) || label >= 0;
}

/** A CadaclysmViewSnap for the library to fill: `size` set, every other field zero. */
function _rawSnap() {
  return { size: SIZE('CadaclysmViewSnap'), kind: 0, point: [0, 0, 0], item: 0, node: 0, face: 0, edge: 0,
    tangent: [0, 0, 0], axis: [0, 0, 0], radius: 0, distance_px: 0, clicks: 0, label: '', locked: 0, locked_angle: 0,
    guide_count: 0, pad0: 0, guides: new Array(12).fill(0) };
}

/**
 * A snap answer as cadaclysm_view.py's `_snap_dict`, camelCase: the kind's name, the point snapped
 * to (in the coordinates the items were shown in), the item, node and face, the edge (null for a
 * face, grid or plane snap), the edge's tangent, a circle's axis and radius, the cursor's distance
 * in pixels, and clicks (0 for `snap` and a hover, 1 or 2 for a click's). 1.30: `label` (a 'point'
 * snap's label, else the kind's name), `lockedAngle` (radians in 0..2π where setSnapBase's lock turned
 * the point, else null) and `guides` (0 to 2 `[from, to]` world point pairs: alignment guides or the
 * lock's ray). `tail`: an input event's snap_* fields, which its frozen 1.22 snap lacks.
 */
function _snap(raw, tail = raw) {
  const kind = Object.keys(SNAP_KINDS).find((k) => SNAP_KINDS[k] === raw.kind) ?? String(raw.kind);
  const g = Array.from(tail.guides ?? []);
  const guides = [];
  // At most two: guide_count past 2 never reads past the 12 doubles.
  for (let k = 0; k < Math.min(tail.guide_count ?? 0, 2); k++) guides.push([g.slice(k * 6, k * 6 + 3), g.slice(k * 6 + 3, k * 6 + 6)]);
  return { kind, point: Array.from(raw.point), item: raw.item, node: raw.node, face: raw.face,
    edge: raw.edge === SNAP_NONE ? null : raw.edge, tangent: Array.from(raw.tangent), axis: Array.from(raw.axis),
    radius: raw.radius, distancePx: raw.distance_px, clicks: raw.clicks,
    label: _keyName(tail.label), lockedAngle: tail.locked ? tail.locked_angle : null, guides };
}

/** Forget the library, the shared window and the window list (tests; nothing of this module's own may leak between them). */
function _reset() {
  _current = null;
  _sharedView = null;
  _open.clear();
  if (_timer) { clearInterval(_timer); _timer = null; }
}

// ---- show() and view() on the objects --------------------------------------------------

let _sharedView = null;    // the window `show()` replaces the contents of
function _shared() {
  if (_sharedView && (_sharedView._pointer === null || _sharedView._windowClosed)) _sharedView = null;
  return _sharedView;
}

/**
 * The camera the options ask for: top straight down, any other angle an orbit from the
 * front, then `fit` -- `frame(0)`, and for a node `frameNode` -- and only then the zoom, since
 * framing resets the distance a zoom sets (cadaclysm_view.py's `_aim` and `_zoom`). The camera
 * calls are not checked, as Python's are; `fit`'s own refusals (a node's) are.
 */
function _aim(v, o, fit) {
  const fn = v._lib.fn, p = v._live('cadaclysm_view_standard');
  const [baseAz, baseEl] = Array.isArray(o.view) ? o.view : VIEWS[o.view];
  const az = o.azimuth ?? baseAz, el = o.elevation ?? baseEl;
  if (el >= Math.PI / 2 - 1e-9 && Math.abs(az + Math.PI / 2) < 1e-9) fn.standard(p, STANDARD.top);
  else {
    fn.standard(p, STANDARD.front);
    const dx = -(az + Math.PI / 2) / ORBIT_PER_PIXEL;
    const dy = el / ORBIT_PER_PIXEL;
    if (dx || dy) fn.orbit(p, dx, dy);
  }
  fn.frame(p, 0);
  fit();
  if (o.zoom != null && o.zoom > 0) fn.zoom(p, Math.log(o.zoom) / -Math.log(ZOOM_PER_STEP));
}

function _title(obj) {
  const scene = obj?.constructor?.name === 'Node' ? obj.scene : obj;
  if (scene?.constructor?.name === 'Scene') return path.basename(String(scene.path));
  return 'Solid';
}

/**
 * `obj.show()` (`mode` 'show') and `obj.view()` ('view'), by handle on every library
 * (cadaclysm_view.py's `present`). The wgpu library: `show` replaces what the shared window
 * shows, draws, and returns -- the timer keeps it live. Any other library (the terminal, one
 * of your own): `show` prints one still from a fresh view. `view` everywhere: a fresh view, run
 * until closed; the camera and last pick come back. `transforms`, for a scene: one posed world
 * transform per node (`Pose.show`), set on its item before drawing.
 */
function _present(obj, options = {}, mode = 'show', transforms = null) {
  // An option set to undefined is not given (Python's None): the default stands.
  options = Object.fromEntries(Object.entries(options ?? {}).filter(([, value]) => value !== undefined));
  const o = { view: 'iso', edges: true, tolerance: 0.05, ...options, up: options.up ?? 'z' };
  const kind = transforms ? 'Pose' : obj?.constructor?.name;
  if ('tolerance' in options && (kind === 'Scene' || kind === 'Node' || kind === 'Pose')) {
    throw new ViewError(`${kind}.${mode} takes no tolerance: a document is drawn at the tolerance it was read with`);
  }
  if (Array.isArray(o.view)) {
    if (o.view.length !== 2 || !o.view.every(Number.isFinite)) throw new ViewError(`view ${JSON.stringify(o.view)}: an [azimuth, elevation] pair, or one of ${Object.keys(VIEWS).join(', ')}`);
  } else if (!Object.hasOwn(VIEWS, o.view)) throw new ViewError(`view ${JSON.stringify(o.view)}: one of ${Object.keys(VIEWS).join(', ')}`);
  const up = String(o.up ?? 'z').toLowerCase();
  if (up !== 'y' && up !== 'z') throw new ViewError(`up ${JSON.stringify(o.up)}: 'y' or 'z'`);
  const width = o.width ?? 0, height = o.height ?? 0;
  if (!_pixels(width) || !_pixels(height)) throw new ViewError(`width=${width}, height=${height}: a size is pixels, 0 or more (0 = the library decides)`);
  const library = current();
  const shared = library.kind === 'wgpu' && mode === 'show';
  const viewOptions = { title: o.title ?? _title(obj), width, height, up };
  let v;
  if (shared) {
    v = _shared();
    if (v && v._yUp !== (up === 'y')) { v.close(); v = null; }
    if (!v) { v = new View(viewOptions); _sharedView = v; } else v._clear();
  } else v = new View(viewOptions);
  try {
    const item = v.show(obj, o.rgb ?? null, o.tolerance);
    if (transforms) item.setNodeTransforms(transforms);
    v.setLayer('edges', o.edges);
    const isNode = obj?.constructor?.name === 'Node';
    _aim(v, o, isNode ? () => item.frameNode(obj.index) : () => {});
    if (mode === 'show') { v.draw(); return undefined; }
    return v.run();
  } finally { if (!shared) v.close(); }
}

// -- compiled materials (1.41) --

/** The models the View lights, what `materials.compile` asks shadewire for, and the bind group it gives them. */
const MATERIAL_MODELS = ['open_pbr_surface', 'gltf_pbr'];
const MATERIAL_GROUP = 2;
let _shadewire = null, _swTypes = null;

/** shadewire.h's types for koffi, declared once (koffi's type names are global). */
function _shadewireTypes() {
  return _swTypes ??= {
    Ir: koffi.opaque('shadewire_ir'), Compiled: koffi.opaque('shadewire_compiled'), Err: koffi.opaque('shadewire_error'),
    MtlxOptions: koffi.struct('shadewire_mtlx_options', {
      struct_size: 'uint32_t', models: 'void *', model_count: 'size_t', working_colorspace: 'const char *',
      values_as_uniforms: 'bool', reserved: koffi.array('uint8_t', 7), resolve: 'void *', resolve_user_data: 'void *',
      distill: 'bool', reserved2: koffi.array('uint8_t', 7),
    }),
    Target: koffi.struct('shadewire_target', { kind: 'uint32_t', version: 'uint32_t' }),
    CompileOptions: koffi.struct('shadewire_compile_options', {
      struct_size: 'uint32_t', group: 'uint32_t', first_binding: 'uint32_t',
      reserve_uniform_binding: 'bool', flip_v: 'bool', optimize: 'bool', implicit_derivatives: 'bool',
    }),
  };
}

/** shadewire_capi through koffi, loaded at the first compile: SHADEWIRE_CAPI names it, else the loader finds it. */
function _loadShadewire() {
  if (_shadewire) return _shadewire;
  const fix = 'npm install koffi, and set SHADEWIRE_CAPI to the shadewire_capi library';
  if (!host.koffi) throw new LoadError(`materials.compile: shadewire needs koffi (Node) -- ${fix}`);
  const name = env.SHADEWIRE_CAPI || (process.platform === 'win32' ? 'shadewire_capi.dll' : process.platform === 'darwin' ? 'libshadewire_capi.dylib' : 'libshadewire_capi.so');
  let l;
  try { l = koffi.load(name); } catch (e) {
    throw new LoadError(`materials.compile: shadewire not found (${name}: ${e.message}) -- set SHADEWIRE_CAPI to the shadewire_capi library`);
  }
  const { Ir, Compiled, Err, MtlxOptions, Target, CompileOptions } = _shadewireTypes();
  let fn;
  try {
    fn = {
      mtlxDefaults: l.func('shadewire_mtlx_options_default', 'void', [koffi.out(koffi.pointer(MtlxOptions))]),
      compileDefaults: l.func('shadewire_compile_options_default', 'void', [koffi.out(koffi.pointer(CompileOptions))]),
      toIr: l.func('shadewire_mtlx_to_ir', 'uint32_t', ['const char *', 'size_t', 'const char *', 'const char *', koffi.pointer(MtlxOptions),
        koffi.out(koffi.pointer(koffi.pointer(Ir))), koffi.out(koffi.pointer(koffi.pointer(Err)))]),
      compile: l.func('shadewire_compile', 'uint32_t', [koffi.pointer(Ir), Target, koffi.pointer(CompileOptions),
        koffi.out(koffi.pointer(koffi.pointer(Compiled))), koffi.out(koffi.pointer(koffi.pointer(Err)))]),
      code: l.func('shadewire_compiled_code', 'const char *', [koffi.pointer(Compiled), 'void *']),
      reflection: l.func('shadewire_compiled_reflection_json', 'const char *', [koffi.pointer(Compiled), 'void *']),
      compiledFree: l.func('shadewire_compiled_free', 'void', [koffi.pointer(Compiled)]),
      irFree: l.func('shadewire_ir_free', 'void', [koffi.pointer(Ir)]),
      message: l.func('shadewire_error_message', 'const char *', [koffi.pointer(Err), 'void *']),
      errorFree: l.func('shadewire_error_free', 'void', [koffi.pointer(Err)]),
    };
  } catch (e) { throw new LoadError(`materials.compile: ${name} is not the shadewire_capi library: ${e.message}`); }
  // The models as a C array of strings, kept alive with the library (koffi.alloc'd once).
  const models = koffi.alloc('const char *', MATERIAL_MODELS.length);
  const kept = MATERIAL_MODELS.map((m) => Buffer.from(`${m}\0`, 'utf8'));
  koffi.encode(models, koffi.array('void *', MATERIAL_MODELS.length), kept.map((b) => koffi.as(b, 'void *')));
  _shadewire = { fn, models, kept, path: name };
  return _shadewire;
}

function _shadewireFailure(sw, what, err) {
  const message = sw.fn.message(err, null) || 'failed';
  sw.fn.errorFree(err);
  return new ViewError(`materials.compile: ${what}: ${message}`);
}

/**
 * `materials.compile(source, { format: 'mtlx', material, values })` (1.41): a MaterialX document -- its text, a
 * Uint8Array, or `{ path }` -- compiled by shadewire into what `View.setMaterial` takes: `{ wgsl, reflection,
 * values }`. Models open_pbr_surface and gltf_pbr, bind group 2. shadewire_capi is loaded through koffi at the
 * first compile (SHADEWIRE_CAPI names it); absent, a LoadError says so. A document shadewire refuses throws a
 * ViewError in its words.
 */
const materials = {
  MODELS: MATERIAL_MODELS,
  GROUP: MATERIAL_GROUP,
  compile(source, { format = 'mtlx', material = null, values = null } = {}) {
    if (format !== 'mtlx') throw new TypeError(`materials.compile: format '${format}' is not 'mtlx'`);
    let text = source, location = null;
    if (source != null && typeof source === 'object' && typeof source.path === 'string') {
      location = source.path;
      text = fs.readFileSync(location, 'utf8');
    } else if (source instanceof Uint8Array) text = new TextDecoder().decode(source);
    if (typeof text !== 'string') throw new TypeError(`materials.compile: the source is MaterialX text, a Uint8Array or { path }, not ${_kind(source)}`);
    const sw = _loadShadewire();
    const o = {};
    sw.fn.mtlxDefaults(o);
    Object.assign(o, { models: sw.models, model_count: MATERIAL_MODELS.length, values_as_uniforms: true });
    const data = Buffer.from(text, 'utf8');
    const ir = [null], err = [null];
    if (sw.fn.toIr(text, data.length, location, material ?? null, o, ir, err) !== 0) throw _shadewireFailure(sw, 'MaterialX', err[0]);
    const compiled = [null];
    try {
      const c = {};
      sw.fn.compileDefaults(c);
      c.group = MATERIAL_GROUP;
      if (sw.fn.compile(ir[0], { kind: 0, version: 0 }, c, compiled, err) !== 0) throw _shadewireFailure(sw, 'WGSL', err[0]);
    } finally { sw.fn.irFree(ir[0]); }
    try {
      return { wgsl: sw.fn.code(compiled[0], null), reflection: sw.fn.reflection(compiled[0], null), values: values == null ? null : { ...values } };
    } finally { sw.fn.compiledFree(compiled[0]); }
  },
};

export { load, LoadError } from './load.js';
export {
  ViewError, View, Item, Overlay, FeMesh, Machining, Library, useTerminal, useWgpu, use, current, pump, loadFont, materials,
  rampColour, FE_KINDS, RAMPS, CUBE_FACES, OPEN, CLOSED, VIEWS, CLIP_PLANES, CLIP_VIEWPORTS, PMI_NONE, _find, _findDefault, _camera, _pick, _event, _png, _reset, _open, _release, _views, _present, _aim, _shared,
  SIZE as _sizeOf, POINT_SHAPES as _POINT_SHAPES, POINT_STATES as _POINT_STATES, GLYPH_KINDS as _GLYPH_KINDS,
};
