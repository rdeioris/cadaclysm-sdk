import type { Scene, Node } from './cadaclysm.js';
import type { Solid, Profile, Animation } from './cadaclysm_blacksmith.js';

export interface LoadOptions {
  /** 'auto' (default): native in Node when the platform library is found, else wasm. */
  backend?: 'auto' | 'native' | 'wasm';
  /** A wasm package's module (`await import('@cadaclysm/wasm-kernel')`); Node only: defaults to `@cadaclysm/wasm`; a browser must pass it. */
  wasm?: object;
  /** The license's text, a path (Node) or a URL. */
  license?: string | URL;
  /** Node: a directory or file holding the native library, searched first. */
  library?: string;
  /** Browser: the files paths name, by base name; writes land here too. */
  files?: Map<string, Uint8Array | string>;
}
export class LoadError extends Error {}
/** Bind the backend. Call once, and await it, before anything else. */
export function load(options?: LoadOptions): Promise<{ kind: 'native' | 'wasm' }>;

export class ViewError extends Error {}
/** What an animation target moves (view ABI 1.27): `item` an Item or its id, `node` a Node or its index (absent: the item itself). */
export interface AnimationBinding { target: string; item: Item | number; node?: Node | number | null; }
/** A colour: text -- '#rgb', '#rrggbb' (the '#' optional) or one of the 148 CSS colour names, any case,
 *  read by the view library's own `cadaclysm_view_parse_colour` -- or three numbers in 0..1. */
export type Colour = string | ArrayLike<number>;
/** A colour where an alpha is taken: text (alpha 1), or three or four numbers in 0..1. */
export type ColourAlpha = string | ArrayLike<number>;
export class Library {
  readonly name: string;
  readonly path: string | null;
  readonly kind: 'wgpu' | 'terminal' | 'other';
  readonly fn: Record<string, (...args: any[]) => any>;
}
export function useTerminal(): Library;
export function useWgpu(): Library;
export function use(library: string | Record<string, (...args: any[]) => any>): Library;
export function current(): Library;
export function pump(timeoutMs?: number): number;
export type TextAlign = 'top-left' | 'top' | 'top-right' | 'left' | 'centre' | 'center' | 'right' | 'bottom-left' | 'bottom' | 'bottom-right';
/** showText's options; every field optional (a white 12 px label, bottom-left on its anchor). */
/** `View.showSolid`'s options (view ABI 1.21). */
export interface SolidOptions { material?: 'default' | 'plastic' | 'metal' | 'matte' | 'paint' | 'brushed' | 'glass' | null; opacity?: number | null; faces?: ArrayLike<number> | null; }
export interface TextOptions { mode?: 'label' | 'world'; size?: number; colour?: Colour; align?: TextAlign; offset?: ArrayLike<number>; box?: ColourAlpha | null; padding?: number; onTop?: boolean; font?: number; right?: ArrayLike<number>; up?: ArrayLike<number>; }
/**
 * A TTF/OTF font for every view of the library in use (bytes or a path); its id for TextOptions.font.
 * Choose the library first (useWgpu/useTerminal/use): a font id belongs to the library that loaded it.
 */
export function loadFont(font: Uint8Array | ArrayBuffer | string): number;
export function _release(obj: unknown): void;
export function _reset(): void;
export const _GLYPH_KINDS: readonly GlyphKind[];
export const OPEN: 1;
export const CLOSED: 2;
/** The number of clip-plane slots (view ABI 1.31, CADACLYSM_VIEW_CLIP_PLANES). */
export const CLIP_PLANES: 6;
/** The viewports that may have a clip set of their own (view ABI 1.32, CADACLYSM_VIEW_CLIP_VIEWPORTS). */
export const CLIP_VIEWPORTS: 8;
/** No PMI item (view ABI 1.35, CADACLYSM_VIEW_PMI_NONE): the C calls' none; the JS calls take and answer null instead. */
export const PMI_NONE: 0xFFFFFFFF;
/** A finite-element kind (view ABI 1.45, CADACLYSM_VIEW_FE_*): nodes numbered as VTK's linear cells,
 * or the quadratic tri6 .. pyramid13, numbered as VTK's quadratic cells, drawn curved. */
export type FeKind = 'tri3' | 'quad4' | 'tet4' | 'hex8' | 'wedge6' | 'pyramid5'
  | 'tri6' | 'quad8' | 'tet10' | 'hex20' | 'wedge15' | 'pyramid13';
/** A colour ramp (view ABI 1.45, CADACLYSM_VIEW_RAMP_*); 'cool_warm' is taken too. */
export type Ramp = 'rainbow' | 'viridis' | 'grey' | 'gray' | 'cool-warm' | 'cool_warm';
/** The finite-element kinds' codes (CADACLYSM_VIEW_FE_*). */
export const FE_KINDS: Readonly<Record<FeKind, number>>;
/** The ramps' codes (CADACLYSM_VIEW_RAMP_*). */
export const RAMPS: Readonly<Record<'rainbow' | 'viridis' | 'grey' | 'gray' | 'cool-warm', number>>;
/** A view cube face (view ABI 1.45, CADACLYSM_VIEW_CUBE_*). */
export type CubeFace = 'top' | 'bottom' | 'front' | 'back' | 'right' | 'left';
/** The view cube faces' numbers (CADACLYSM_VIEW_CUBE_*): a pick over the cube answers one in `face`. */
export const CUBE_FACES: Readonly<Record<CubeFace, number>>;
/**
 * 1.45: the colour `[r, g, b]` (0..1) `value` takes on `ramp` ('rainbow') from `low`, the ramp's start, to `high`, its
 * end -- what `View.showFeMesh` paints a node of that value. Past the range clamped, NaN grey, `low == high` the
 * ramp's middle. Throws for an unknown ramp or a range not finite or reversed.
 */
export function rampColour(value: number, low: number, high: number, ramp?: Ramp): [number, number, number];
/** `View.showFeMesh`'s options (view ABI 1.45). */
export interface FeMeshOptions {
  /** One kind an element, for a mesh of mixed kinds (`kind` is not read then). */
  kinds?: ArrayLike<FeKind> | null;
  /** One value a node: the colour runs smoothly between nodes. Not with `elementValues`. */
  values?: ArrayLike<number> | null;
  /** One value an element: each element's faces in one colour. Not with `values`. */
  elementValues?: ArrayLike<number> | null;
  /** The ramp the values are coloured through ('rainbow'). */
  ramp?: Ramp;
  /** The values at the ramp's start and end, the smaller first; null: the values' own range. */
  range?: [number, number] | ArrayLike<number> | null;
  /** Each outer face's own edges drawn. */
  edges?: boolean;
  /** Three numbers a node (flat or [x, y, z] rows): the mesh drawn deformed, each node moved by its displacement times `deformScale`. */
  displacements?: ArrayLike<number> | ArrayLike<ArrayLike<number>> | null;
  /** Model units a unit of displacement; null or 0: the largest displacement a tenth of the nodes' bounding box diagonal. Not negative. */
  deformScale?: number | null;
  /** Banded contours: the range cut into this many even bands (up to 256), each face split where a band ends and each piece flat in its band's middle colour; 0 or null: smooth. */
  bands?: number | null;
}
/** `View.showFeVectors`'s options (view ABI 1.45). */
export interface FeVectorsOptions {
  /** The ramp the arrows' magnitudes are coloured through ('rainbow'); not read with `colour`. */
  ramp?: Ramp;
  /** Every arrow in this colour instead of its magnitude's. */
  colour?: Colour | null;
  /** Model units an arrow is long a unit of magnitude; null or 0: the longest arrow a tenth of the points' bounding box diagonal. */
  scale?: number | null;
  /** The magnitudes at the ramp's start and end, the smaller first; null: the magnitudes' own range. */
  range?: [number, number] | ArrayLike<number> | null;
}
/** `View.showViewCube`'s and `View.showTrihedron`'s options (view ABI 1.45). */
export interface OrientationOptions {
  /** Its square's side in pixels, at most 1024; null: 96 for the cube, 80 for the axes. */
  side?: number | null;
  /** As an overlay's order. */
  order?: number;
}
/** `View.showColourScale`'s options (view ABI 1.45). */
export interface ColourScaleOptions {
  /** The bar's ramp ('rainbow'). */
  ramp?: Ramp;
  /** Written over the bar: the quantity and its unit. */
  title?: string | null;
  /** Values written beside the bar, evenly from top to bottom: 2 to 64; null: 5, or a value at each step's end with `bands`. */
  labels?: number | null;
  /** The bar's [width, height] in pixels ([18, 200]). */
  bar?: [number, number] | ArrayLike<number>;
  /** The text's height in pixels (12). */
  textSize?: number;
  /** As an overlay's order. */
  order?: number;
  /** The bar drawn in this many even steps (up to 256), as a banded `showFeMesh`'s; 0: smooth. */
  bands?: number;
}
/** A host's GPU texture for `View.drawInto` (view ABI 1.43): the 40 bytes of a compushady resource's `export_native()`, or an object that gives them. */
export type NativeTextureLike = Uint8Array | ArrayBuffer | { exportNative(): Uint8Array | ArrayBuffer; width?: number; height?: number; format?: number };
/** `View.drawInto`'s options (view ABI 1.43). */
export interface DrawIntoOptions {
  /** Where the texture is and stays ('common'). */
  state?: 'common' | 'render_target';
  /** A D32_FLOAT texture of the same size given the picture's depth, reversed. */
  depth?: NativeTextureLike | null;
  /** The array layer drawn into (0). */
  layer?: number;
  /** The clear colour (the view's own by default). */
  background?: Colour | null;
  /** Draw through this camera (column-major, depth 0 near 1 far) instead of the view's own. */
  camera?: { view: ArrayLike<number>; projection: ArrayLike<number>; eye: ArrayLike<number> } | null;
  /** The texture's size and DXGI format, where `texture` does not carry them. */
  width?: number;
  height?: number;
  format?: number;
}
/** 1.35: the PMI item a pick landed on -- the scene's Item and the PMI index as the reader numbers it. */
export interface PmiHit { item: Item; index: number; }
/** How a clip set's planes combine (view ABI 1.32): drawn where every plane keeps, or hidden only where every plane hides. */
export type ClipMode = 'intersection' | 'cutaway';

export interface ViewOptions { title?: string; width?: number; height?: number; surfaces?: 'exact' | 'triangles'; up?: 'z' | 'y'; backend?: number; }
export interface NativeWindow { kind: 'win32' | 'xlib' | 'xcb' | 'wayland' | 'appkit'; window?: unknown; windowId?: number | bigint; display?: unknown; width: number; height: number; }
export type ViewName = 'front' | 'back' | 'left' | 'right' | 'top' | 'bottom' | 'iso';
/** `azimuth`, `elevation` and a `view` pair are radians (front `[-π/2, 0]`, iso -50° and 28°). */
export interface ShowOptions { view?: ViewName | [azimuth: number, elevation: number]; azimuth?: number; elevation?: number; zoom?: number; up?: 'z' | 'y'; edges?: boolean; width?: number; height?: number; title?: string; tolerance?: number; rgb?: Colour; }
/** A pick answer: `clicks` 2 for a double click, else 1; `point` where the ray met the model, null where no depth was read. */
export interface Pick { item: number; node: number; face: number; clicks: number; point: [number, number, number] | null; /** 1.24: the item is an overlay, picked before anything beneath it. */ overlay: boolean; /** 1.28: the viewport whose label was under the pixel (item is 0 then), or -1 for none. */ viewportLabel: number; /** 1.30: the wire hit's segment (a lines item's segment, a curves item's Bezier, a kernel solid's edge index), null for a face, a point, a glyph or a label. */ segment: number | null; /** 1.30: from the cursor to the hit in device pixels; 0 for a face. */ distancePx: number; /** 1.36: the curve parameter at the hit on a `showNurbs` item, else null. */ t: number | null; }
/** 1.36: what `showNurbs` reads of a kernel NurbsCurve (its getters), so this module need not import the kernel's. */
export interface NurbsCurveLike { readonly degree: number; readonly controlPoints: ArrayLike<ArrayLike<number>>; readonly weights: ArrayLike<number>; readonly knots: ArrayLike<number>; }
/** 1.30: what `View.pickRect` found: its item, what it is ('face' as the pick numbers it, 'node' of an item with no face ranges, 'segment' of a lines or curves item, 'edge' of a kernel solid or read scene, 'point' of a points or glyphs item) and its index. */
export interface RectHit { item: number; /** A kind a later library adds comes as its number, in text ('6'). */ kind: 'face' | 'node' | 'segment' | 'edge' | 'point' | (string & {}); index: number; }
/** Where an overlay hangs in the window (view ABI 1.24); its offset is measured inward from it. */
export type PointShape = 'disc' | 'ring' | 'square' | 'diamond';
export type PointState = 'normal' | 'hover' | 'selected' | 'first';
/** 1.29: a glyph's kind (`View.showGlyphs`), numbered 0..11 as the header's CADACLYSM_VIEW_GLYPH_*. */
export type GlyphKind = 'arrow' | 'tick' | 'cross' | 'square' | 'triangle' | 'parallel' | 'perpendicular' | 'coincident' | 'tangent' | 'fixed' | 'horizontal' | 'vertical';
export type Anchor = 'top-left' | 'top' | 'top-right' | 'left' | 'centre' | 'center' | 'right' | 'bottom-left' | 'bottom' | 'bottom-right';
/** `View.showOverlay`'s style: an outline by default -- `stroke` a colour or 'none' (unset: the profile's own colour, else white); `fill` only where given, a colour or 'none'. Neither is refused. */
export interface OverlayStyle { fill?: ColourAlpha | 'none' | null; stroke?: ColourAlpha | 'none' | null; strokeWidth?: number; order?: number; }
/** `View.showOverlayText`'s options: showText's, in pixels, plus the overlay order. */
export interface OverlayTextOptions { size?: number; colour?: Colour; box?: ColourAlpha | null; padding?: number; font?: number; order?: number; }
/** `View.showOverlayImage`'s options: the size drawn (0: its own), the opacity, the overlay order. */
export interface OverlayImageOptions { drawWidth?: number; drawHeight?: number; opacity?: number; order?: number; }
/** What a snap lands on (view ABI 1.22; 1.30 added 'end', 'intersection', 'point' and 'alignment'). */
export type SnapKind = 'vertex' | 'midpoint' | 'centre' | 'quadrant' | 'edge' | 'face' | 'grid' | 'plane' | 'end' | 'intersection' | 'point' | 'alignment';
/** A snap answer: the point snapped to, in the coordinates the items were shown in; `edge` null for a face, grid or plane snap; `clicks` 0 for snap() and a hover, 1 or 2 for a click's. */
export interface Snap { kind: SnapKind; point: [number, number, number]; item: number; node: number; face: number; edge: number | null; tangent: [number, number, number]; axis: [number, number, number]; radius: number; distancePx: number; clicks: number; /** 1.30: a 'point' snap's label, else the kind's name. */ label: string; /** 1.30: the lock's angle in radians (0..2π) where `setSnapBase` turned the point, else null. */ lockedAngle: number | null; /** 1.30: 0 to 2 guides, each `[from, to]` in world coordinates: alignment guides or the lock's ray. */ guides: Array<[[number, number, number], [number, number, number]]>; }
export interface Camera { eye: number[]; target: number[]; up: number[]; orthographic: boolean; azimuth: number; elevation: number; pick: Pick | null; }
/** What every input event carries (view ABI 1.26): the library's own clock (only differences mean anything), and how many events a full queue (1024) dropped just before this one. */
interface InputEventBase { timeMs: number; dropped: number; }
/** The modifiers held during a pointer, wheel or key event. */
interface Modifiers { shift: boolean; ctrl: boolean; alt: boolean; meta: boolean; }
/** A button went down, the pointer moved or a button went up: x, y in physical pixels; button 0 left, 1 middle, 2 right (0 for a move); the touch's pointerId. */
export interface PointerInputEvent extends InputEventBase, Modifiers { type: 'pointer_down' | 'pointer_move' | 'pointer_up'; x: number; y: number; button: number; pointer: 'mouse' | 'touch' | 'pen'; pointerId: number; }
/** The wheel turned at x, y: wheelY a DOM deltaY, negative forward (about 100 a notch). */
export interface WheelInputEvent extends InputEventBase, Modifiers { type: 'wheel'; x: number; y: number; wheelY: number; }
/** A key went down or up: key is its DOM code ('KeyR', 'Digit1', 'Space', 'Escape', 'ArrowUp', 'ShiftLeft', 'F5'), every key; repeat for the system's auto-repeat. */
export interface KeyInputEvent extends InputEventBase, Modifiers { type: 'key_down' | 'key_up'; key: string; repeat: boolean; }
/** The window's drawing area is now width x height physical pixels. */
export interface ResizeInputEvent extends InputEventBase { type: 'resize'; width: number; height: number; }
/** A click's pick has landed: what it hit, or null for nothing; `lastPick` gets the same answer. */
export interface PickInputEvent extends InputEventBase { type: 'pick'; pick: Pick | null; }
/** With snapping on, a hover's or click's snap has landed (clicks 0 for a hover), or null for none; `lastSnap` gets the same answer. */
export interface SnapInputEvent extends InputEventBase { type: 'snap'; snap: Snap | null; }
/** The window closed (Escape, its close button, `closeWindow`): the last event, with the camera it closed on (its pick null). */
export interface CloseInputEvent extends InputEventBase { type: 'close'; camera: Camera; }
/** The clock moved (view ABI 1.27): a draw after the timeline played, or after a seek, play or pause; no fields beyond the stamp, read `View.time`. */
export interface TimelineInputEvent extends InputEventBase { type: 'timeline'; }
/** One input event a view's own window handled (`View.nextEvent`, `View.run(onEvent)`, view ABI 1.26), told apart by `type`. */
export type InputEvent = PointerInputEvent | WheelInputEvent | KeyInputEvent | ResizeInputEvent | PickInputEvent | SnapInputEvent | CloseInputEvent | TimelineInputEvent;
export interface Image { width: number; height: number; rgba: Uint8Array; }
export interface ViewEvent { type: 'pointer_down' | 'pointer_move' | 'pointer_up' | 'pointer_cancel' | 'wheel' | 'key'; x?: number; y?: number; button?: number; shift?: boolean; alt?: boolean; pointerId?: number; pointer?: 'mouse' | 'touch' | 'pen'; wheelY?: number; key?: string; keyDown?: boolean; timeMs?: number; }
/** `layerMask`: the user layers drawn here, bit n for layer n (`Item.setUserLayer`); every layer when absent. */
export interface Viewport { rect: number[]; view: ArrayLike<number>; projection: ArrayLike<number>; eye: ArrayLike<number>; grid?: 'none' | 'top' | 'front' | 'right'; layerMask?: number; }
/**
 * A compiled (shadewire) material for `View.setMaterial` (view ABI 1.41), as `materials.compile` makes it: `wgsl` and
 * `reflection` (its JSON text, or the parsed object) as shadewire writes them for WGSL; `values` uniform names to a
 * number or an array of numbers; `textures` a texture's reflection `file` (or its index) to its encoded image.
 */
export interface CompiledMaterial {
  wgsl: string;
  reflection: string | Record<string, unknown>;
  values?: Record<string, number | ArrayLike<number>> | null;
  textures?: Record<string, Uint8Array | ArrayBuffer> | null;
}
/** `materials.compile`'s options: the source format ('mtlx'), the document's material by name (null: its only one), the values handed on. */
export interface CompileOptions { format?: 'mtlx'; material?: string | null; values?: Record<string, number | ArrayLike<number>> | null; }
/**
 * 1.41: MaterialX made into what `View.setMaterial` takes, by shadewire_capi through koffi (loaded at the first
 * compile; SHADEWIRE_CAPI names it). `source` the document's text, its bytes, or `{ path }`. A LoadError where
 * shadewire is not found; a ViewError in shadewire's words where it refuses the document.
 */
export const materials: {
  readonly MODELS: readonly string[];
  readonly GROUP: number;
  compile(source: string | Uint8Array | { path: string }, options?: CompileOptions): { wgsl: string; reflection: string; values: Record<string, number | ArrayLike<number>> | null };
};
/** A shaded item's material (`showSolid`'s, `Item.setLook`'s and `MeshData.material`). */
export type Material = 'default' | 'plastic' | 'metal' | 'matte' | 'paint' | 'brushed' | 'glass';
/** `View.showMesh`'s mesh; `material` and `opacity` (view ABI 1.40, 0..1): where either is given the mesh is shaded so as it is shown (`Item.setLook`). `colours` (1.44): three floats (RGB, 0..1) a vertex, painted over `rgb`. */
export interface MeshData { positions: ArrayLike<number>; indices: ArrayLike<number>; normals?: ArrayLike<number> | null; edges?: ArrayLike<number> | null; rgb?: Colour | null; material?: Material | null; opacity?: number | null; colours?: ArrayLike<number> | null; }
/**
 * `View.showDecal`'s options (view ABI 1.40), in the target's own coordinates. Planar: the image centred at `centre`,
 * its x along `right`, its y along `up`, `width` by `height` model units, only surface within `depth / 2` of its
 * plane taking it (0: any). Cylindrical: `centre` on the axis level with the image, `axis` (the image's y) and
 * `towards` (from the axis to the image's centre; `right` and `up` are taken in their place), `width` the arc length.
 */
export interface DecalOptions {
  projection?: 'planar' | 'cylindrical';
  centre: ArrayLike<number>;
  right?: ArrayLike<number>;
  up?: ArrayLike<number>;
  axis?: ArrayLike<number>;
  towards?: ArrayLike<number>;
  width: number;
  height: number;
  depth?: number;
  /** 'overlay' (printed over the faces, the default) or 'replace' (in place of the triangles it covers, a texel under half alpha a hole). */
  mode?: 'overlay' | 'replace';
  /** How often the image repeats across and up its rectangle (default [1, 1]). */
  repeat?: ArrayLike<number>;
  /** The face numbers that take it; null: every face. */
  faces?: ArrayLike<number> | null;
}

/** What `View.create` takes for a canvas: an HTMLCanvasElement or OffscreenCanvas (anything with `getContext`, as the runtime checks). */
export interface CanvasTarget { getContext(...args: any[]): unknown; }
/** `View.create(canvas, options)`'s options in the browser. */
export interface BrowserViewOptions {
  surfaces?: 'exact' | 'triangles';
  background?: Colour;
  lighting?: 'headlight' | 'studio' | 'showroom';
  /** The GPU API: WebGPU where the browser has it, else WebGL2, by default. */
  backend?: 'webgpu' | 'webgl2';
  /** Mouse, touch and keys on the canvas (default true for a page's canvas, false for an OffscreenCanvas). */
  controls?: boolean;
}
/**
 * The View in the browser (`View.create(canvas)`): Node's View, with `pick`, `snap` and `image`
 * answering Promises (the GPU is read back later), and `resize` taking the device ratio.
 * `run`, `nextEvent`, `closeWindow` and `save` throw there; `showMachining` is not in the
 * browser yet; `showNode` and the node calls on `Item` need the reader, not loaded in the
 * browser yet. `showScene` takes a Scene the wasm module read (its `open(bytes, format)`).
 */
export type BrowserView = Omit<View, 'pick' | 'snap' | 'image' | 'resize' | 'setCamera' | 'camera'> & {
  /** The camera at `eye` looking at `target` (world), keeping its projection: an orbit camera orbits `target` at the eye's distance, its up the scene's; `up` is read by an ortho viewport only. */
  setCamera(eye: ArrayLike<number>, target: ArrayLike<number>, up?: ArrayLike<number> | null): void;
  /** The camera as `setCamera` takes it, world. */
  camera(): { eye: number[]; target: number[]; up: number[] };
  pick(x: number, y: number, viewport?: number): Promise<Pick | null>;
  snap(x: number, y: number, viewport?: number): Promise<Snap | null>;
  image(): Promise<Image>;
  /** The canvas's CSS size and the device ratio. */
  resize(width: number, height: number, ratio?: number): void;
};
export class Item {
  readonly id: number;
  readonly view: View;
  readonly shown: Solid | Scene | Node | null;
  remove(): void;
  setNodeTransforms(transforms: ArrayLike<number>[] | null): void;
  setColour(rgb: Colour): void;
  setText(text: string): void;
  setPlacement(matrix: ArrayLike<number> | null): void;
  /** One colour a face (text, or 3 or 4 numbers), or four numbers a face, flat. */
  setFaceColours(faces: ArrayLike<number> | null, rgba?: ArrayLike<number> | ReadonlyArray<ColourAlpha>): void;
  frame(): void;
  setXray(on: boolean): void;
  /** 1.28: draws the item's lines in its own dash and gap, in points; null (or a dash of 0) is solid. A gap of 0 with a dash is refused. */
  setLineStyle(style: { dash: number; gap: number } | null): void;
  /** 1.42: a lines or curves item's lines `width` points wide, scaled like a point's size; 0 (or none) is the default, 1, at most 64. Wider than a point, a lines item's segments are round-capped and a pick reaches the whole width. A negative, NaN or infinite width, one past 64, or another kind of item is refused. */
  setLineWidth(width?: number | null): void;
  /** 1.28: a points item's marker. */
  setPointStyle(style?: { shape?: PointShape; hollow?: boolean }): void;
  /** 1.28: one state a point, by name or by number 0..3; one entry per point. */
  setPointStates(states: Iterable<PointState | number>): void;
  /** 1.29: replaces a lines item's segments (six numbers each) in place; an empty list empties it. */
  setLines(segments: ArrayLike<number>): void;
  /** 1.29: replaces a curves item's Beziers (sixteen numbers each) in place. */
  setCurves(beziers: ArrayLike<number>): void;
  /** 1.29: replaces a points item's positions (three numbers each); the point states stay by index. */
  setPoints(positions: ArrayLike<number>): void;
  /** 1.29: moves a mesh item's vertices in place (same count); null normals are recomputed. */
  setMeshPositions(positions: ArrayLike<number>, normals?: ArrayLike<number> | null): void;
  /** 1.30: points a 'point' snap lands on (`[[x, y, z], ...]` or flat), each answering `label` (at most 31 bytes; null or '': 'point'); none clears them. */
  setSnapPoints(points: ArrayLike<number> | ReadonlyArray<ArrayLike<number>>, label?: string | null): void;
  /** 1.28: draws the item after every other with depth testing off, picked ahead of what is under it (refused for overlays, text, images, exact-surface and curve items). */
  setOnTop(on?: boolean): void;
  /** How its lines and points draw where a surface hides them: 'off' (an item shows with it until set), 'solid' or 'dashed'. */
  setOccluded(mode: 'off' | 'solid' | 'dashed'): void;
  /** Its finish under the lighting: 'gloss' (an item shows with it until set; under the showroom lighting a clear coat), 'satin' (a weaker, blurred coat) or 'matte' (no mirror). */
  setFinish(finish: 'gloss' | 'satin' | 'matte'): void;
  /** 1.40: shaded in `material` at `opacity` 0..1 (1 opaque) -- any shaded item, a mesh included; the opacity scales the alphas it was shown with. */
  setLook(material?: Material, opacity?: number): void;
  /** 1.40: this instanced item's placements (sixteen numbers each, column-major) and colours (one, or null for none of its own, a placement) replaced, its mesh kept. */
  setInstances(placements: ReadonlyArray<ArrayLike<number>>, colours?: ReadonlyArray<Colour | null> | null): void;
  /** 1.40: how many instances this item draws; null where it is not an instanced item. */
  instanceCount(): number | null;
  /** Its edges in `rgb` (view ABI 1.23), over the view's `setEdgeColour`, its colour and a solid's own edge paint; null takes the view's colour again. */
  setEdgeColour(rgb: Colour | null): void;
  /** Its curves in `rgb` (view ABI 1.23), over the view's `setCurveColour` and its colour; null takes the view's colour again. */
  setCurveColour(rgb: Colour | null): void;
  /** Its isocurves in `rgb` (view ABI 1.23), over the view's `setIsocurveColour` and its colour; null takes the view's colour again. */
  setIsocurveColour(rgb: Colour | null): void;
  /** The user layer it is on, 0..31 (every item starts on 0): drawn while the layer is on (`View.setUserLayer`) and in viewports whose `layerMask` has its bit. */
  setUserLayer(layer: number): void;
  /** Shown or hidden (view ABI 1.27): a hidden item draws nothing, is never picked or snapped and is left out of `frame`; it shows only while its layer is on too. */
  setVisible(visible: boolean): void;
  /** The nodes drawn as ghosts (x-ray), each an index or a Node (view ABI 1.27); the set replaces the previous ghosts, null or an empty list clears them. */
  setNodeGhosts(nodes: Iterable<number | Node> | null): void;
  setNodeVisible(node: number, on: boolean): void;
  setNodeColour(node: number, rgba: ColourAlpha | null): void;
  setNodeHighlight(node: number, rgba: ColourAlpha | null): void;
  frameNode(node: number): void;
  /** 1.35: draws a shown scene's PMI (polylines in `rgb`, null: a drafting blue; callouts as labels); the scene's PMI item count, 0 for none. Again replaces it. */
  showPmi(rgb?: Colour | null): number;
  /** 1.35: takes away the PMI `showPmi` drew, and its highlight; false where none is drawn. */
  hidePmi(): boolean;
  /** 1.35: lights PMI item `index` (its targets, lines and label) in `rgb` (null: orange); null clears. Refused where no PMI is drawn or `index` is past the last. */
  setPmiHighlight(index: number | null, rgb?: Colour | null): void;
}

export interface MachiningTool { number: number; shape: 'flat' | 'ball' | 'drill' | 'vbit' | 'bullnose'; diameter: number; flute_length?: number; angle?: number; corner_radius?: number; }
export type MachiningProgram = [MachiningTool, string] | { tool: MachiningTool; gcode: string };
/** What a view has drawn (View.stats, view ABI 1.25). */
export interface ViewStats {
  /** Frames drawn: every frame drawn to the window and every image() rendered; a pump or draw that owes nothing adds none. */
  framesDrawn: number;
  /** The last frame's CPU time, ms. */
  lastFrameMs: number;
  /** The last frame's GPU time, ms; -1 where it cannot be measured. */
  lastGpuMs: number;
  /** Triangles the last frame drew. */
  triangles: number;
  /** Draw calls the last frame recorded. */
  drawCalls: number;
}
export interface MachiningInfo { moves: number; move: number; nx: number; ny: number; cell: number; min: [number, number]; cycleTime: number; }

/** A CAM job shown in a View (`View.showMachining`): the stock is this item; the view's timeline plays it. */
/** An overlay shown (view ABI 1.24): a shape, text or an image hung from an anchor of the window. */
export class Overlay extends Item {
  /** The anchor it hangs from now. */
  readonly anchor: Anchor;
  /** Moved to `x`, `y` pixels inward from its anchor, or hung from `anchor` instead. */
  moveTo(x: number, y: number, anchor?: Anchor): void;
}
/** Where a point falls on a finite-element mesh (`FeMesh.pick`, view ABI 1.45). */
export interface FePick {
  /** The element whose drawn faces lie nearest the point, numbered as given (0 first). */
  element: number;
  /** That element's node nearest the point, numbered as given. */
  node: number;
  /** The node where it is drawn: deformed where the mesh is, and placed as the item is. */
  nodePoint: [number, number, number];
  /** From the point to the nearest drawn face, in the mesh's own units. */
  distance: number;
}
/** A finite-element mesh shown (`View.showFeMesh`, view ABI 1.45): a mesh item. */
export class FeMesh extends Item {
  /** The `[low, high]` its values were coloured over -- the given one, or the values' own -- for `View.showColourScale`. */
  readonly range: [number, number];
  /** 1.45: where world `point` -- a pick's `point` -- falls on this mesh: the nearest element, its nearest node, the node's drawn position and the distance to the faces (OCCT's MeshVS selection). */
  pick(point: [number, number, number] | ArrayLike<number>): FePick;
}
export class Machining extends Item {
  /** Jump the timeline to the end of move `move` (0: the untouched stock). */
  seekMove(move: number): void;
  /** 'deviation' needs a part. */
  setColourBy(mode: 'height' | 'tool' | 'deviation'): void;
  /** The toolpath and the tool, on or off. */
  setOverlays(path?: boolean, tool?: boolean): void;
  info(): MachiningInfo;
  /** The stock's heights now, `nx * ny` floats, row y then x; waits for the GPU. */
  heights(): Float32Array;
}

export interface OccludedStyle { dash: number; gap: number; dim: number; colour: [number, number, number] | null; }
/** A clip plane as `View.setClipPlane` takes it (view ABI 1.31): absent keys take their defaults (no cap, no hatch, angle π/4 radians, spacing 0 = automatic, width 1). */
export interface ClipPlaneOptions {
  point: ArrayLike<number>;
  normal: ArrayLike<number>;
  /** Text (`#hex`, a CSS name), [r, g, b] or [r, g, b, a]: the alpha its opacity, as `capAlpha`. */
  cap?: Colour | null;
  /** The cap's opacity in (0, 1] over `cap`'s alpha (1, opaque): below 1 a screen-door translucent cap, the cut body's inside showing through (view ABI 1.40; an older library draws it opaque). */
  capAlpha?: number;
  hatch?: Colour | null;
  hatchAngle?: number;
  hatchSpacing?: number;
  hatchWidth?: number;
  /** 1.32: a colour drawing the cut as a line, capped or not (none by default). */
  outline?: Colour | null;
  /** 1.32: the outline's width in points (1; 0 reads back 1; at most 100). */
  outlineWidth?: number;
}
/** A clip plane as `View.clipPlane` reads it back: the normal of unit length, a zero width resolved to 1; with no hatch the angle, spacing and width are the defaults; with no outline its width is 1. */
export interface ClipPlane {
  point: [number, number, number];
  normal: [number, number, number];
  cap: [number, number, number] | null;
  /** The cap's opacity (1 for an opaque cap or none). */
  capAlpha: number;
  hatch: [number, number, number] | null;
  hatchAngle: number;
  hatchSpacing: number;
  hatchWidth: number;
  outline: [number, number, number] | null;
  outlineWidth: number;
}
/** The colour every edge, curve or isocurve draws in: one colour, or each part's own where `fromPart`. */
export interface LineColour { colour: [number, number, number]; fromPart: boolean; }
export class View {
  /** Node only: throws in the browser. */
  constructor(options?: ViewOptions);
  /** Node only: throws in the browser. */
  static inWindow(window: NativeWindow, options?: ViewOptions): View;
  /** Node only: throws in the browser. */
  static offscreen(width: number, height: number, options?: ViewOptions): View;
  /** 1.43: a view on a host's own GPU device (compushady's `Device.export_native()` 104 bytes, or an object whose `exportNative()` gives them), drawing with `drawInto`. Node only: throws in the browser. */
  static onNative(device: Uint8Array | ArrayBuffer | { exportNative(): Uint8Array | ArrayBuffer }, width: number, height: number, options?: ViewOptions): View;
  /** Browser: a View on `canvas` (an HTMLCanvasElement or OffscreenCanvas), after `load({ backend: 'wasm', wasm })` with a build that has the View (`@cadaclysm/wasm`). */
  static create(canvas: CanvasTarget, options?: BrowserViewOptions): Promise<BrowserView>;
  /** Node: a View in its own window, as `new View(options)`. */
  static create(options?: ViewOptions): Promise<View>;
  readonly closed: boolean;
  readonly needsDraw: boolean;
  /** What the view has drawn (view ABI 1.25): an FPS counter read from it stays right while the scene is still. */
  stats(): ViewStats;
  readonly size: [number, number];
  readonly wakeMs: number | null;
  surfaces: 'exact' | 'triangles';
  /** How plain parts are lit (view ABI 1.9): 'headlight' (the default) or 'studio'. */
  lighting: 'headlight' | 'studio';
  /** Whether parts whose material has a base-colour texture (a glTF's) draw it -- true, the default -- or their colour (view ABI 1.33). */
  textures: boolean;
  /** Browser: fast shading (also `View.create`'s `fastShading`) -- the opaque parts no clip plane reaches
   *  drawn through a lean shader, a textured or fabric part in its plain colour, for a GPU that cannot fill
   *  its screen with the full one. Off by default. */
  fastShading?: boolean;
  /** How every 'dashed' item's hidden lines and points look, view-wide (view ABI 1.20): dash and gap in points (6, 4), dim the coverage kept (0.5), one colour or null. Set a partial style (unset keys take the default) or null for the defaults. */
  get occludedStyle(): OccludedStyle;
  set occludedStyle(style: Partial<Omit<OccludedStyle, 'colour'>> & { colour?: Colour | null } | null);
  /** The colour every edge draws in (view ABI 1.23): `rgb`, or with `fromPart` each part's own colour, brightened. An item's `setEdgeColour` draws over it. */
  setEdgeColour(rgb: Colour, fromPart?: boolean): void;
  /** The edges' colour in use. */
  edgeColour(): LineColour;
  /** The colour every curve draws in (view ABI 1.23): `rgb`, or with `fromPart` each part's own colour (the default). */
  setCurveColour(rgb: Colour, fromPart?: boolean): void;
  /** The curves' colour in use. */
  curveColour(): LineColour;
  /** The colour every isocurve draws in (view ABI 1.23): `rgb`, or with `fromPart` each part's own colour. */
  setIsocurveColour(rgb: Colour, fromPart?: boolean): void;
  /** The isocurves' colour in use. */
  isocurveColour(): LineColour;
  setLod(motion?: 'detailed' | 'smooth' | null, minTriangles?: number): void;
  show(obj: Solid | Scene | Node | Profile | Profile[] | NurbsCurveLike | NurbsCurveLike[], rgb?: Colour | null, tolerance?: number): Item;
  /** A kernel solid, read in place; `options` (view ABI 1.21) a material, an opacity 0..1 (1 opaque) and the solid's face numbers to show alone, with no edges (null: every face). */
  showSolid(solid: Solid, tolerance?: number, rgb?: Colour | null, options?: SolidOptions): Item;
  showScene(scene: Scene): Item;
  showNode(node: Node): Item;
  showMesh(mesh: MeshData): Item;
  /** 1.40: item `source`'s triangles drawn at each placement (sixteen numbers, column-major, world from the source's own coordinates) as one new item, uploaded once; `colours` one a placement (null: none of its own). */
  showInstances(source: Item | number, placements: ReadonlyArray<ArrayLike<number>>, colours?: ReadonlyArray<Colour | null> | null): Item;
  /** 1.40: an encoded image (PNG, JPEG, WebP or KTX2) laid on item `target`'s faces as a new item that follows the target. */
  showDecal(target: Item | number, image: Uint8Array | ArrayBuffer, options: DecalOptions): Item;
  /** 1.41: item `item`'s triangles drawn through a compiled material (`materials.compile`'s), its textures given after; null: its own shading again. */
  setMaterial(item: Item | number, material: CompiledMaterial | null): void;
  /** 1.41: one uniform of item `item`'s material: a number, or an array of numbers (3 for a colour3). */
  setMaterialValue(item: Item | number, name: string, value: number | ArrayLike<number>): void;
  /** 1.41: one texture of item `item`'s material, an encoded image, by its reflection `file` or its index. */
  setMaterialTexture(item: Item | number, name: string | number, image: Uint8Array | ArrayBuffer): void;
  /** 1.41: how many frames a resting view and an image average, at most 256 (0: 16 where something is translucent, else one). */
  /** Browser: the device pixels the on-page canvas takes a CSS pixel, in place of `devicePixelRatio`
   *  (also `View.create`'s `pixelRatio` option); `null` or 0 follows the page again. Below the page's
   *  ratio the canvas draws fewer pixels and the browser scales them up. */
  setPixelRatio?(ratio: number | null): void;
  setSamples(samples: number): void;
  /** 1.41: the frames `setSamples` set (0: automatic). */
  samples(): number;
  showText(text: string, at: ArrayLike<number>, options?: TextOptions): Item;
  showLines(segments: ArrayLike<number>, rgb?: Colour | null): Item;
  /** Points, three numbers each (a flat run, or `[x, y, z]` a point): a disc `sizePx` device pixels across (1 to 64, 8 by default) at each, in `colour` (null: the edge colour), as one item. */
  showPoints(positions: ArrayLike<number> | ArrayLike<number>[], colour?: Colour | null, sizePx?: number): Item;
  /** A CAM job on a stock, paused at its start; play it with `play()`. `stock` is `[[minX, minY, minZ], [maxX, maxY, maxZ]]`. */
  showMachining(programs: MachiningProgram[], stock: [ArrayLike<number>, ArrayLike<number>], part?: { positions: ArrayLike<number>; indices: ArrayLike<number> } | null, options?: { cell?: number; tolerance?: number; skin?: number; rapidRate?: number }): Machining;
  /** Play the timeline at `speed` times real time. */
  play(speed?: number): void;
  pause(): void;
  /** Set the clock, clamped to [0, duration]. */
  seek(seconds: number): void;
  setLoop(on?: boolean): void;
  /**
   * Plays the kernel `animation` on the timeline (view ABI 1.27); the track's id (1 or more). Each binding is
   * `{ target, item, node? }` or `[target, item, node?]`. The view plays its own copy: the animation may be closed at once.
   */
  playAnimation(animation: Animation, bindings: Iterable<AnimationBinding | [string, Item | number] | [string, Item | number, Node | number | null | undefined]>): number;
  /** Removes the track `playAnimation` returned and restores what it moved (view ABI 1.27). */
  removeTrack(track: number): void;
  readonly time: number;
  readonly duration: number;
  readonly playing: boolean;
  /** One line per track at the clock's time. */
  status(): string[];
  showCurves(beziers: ArrayLike<number>, rgb?: Colour | null): Item;
  /** One profile or a list, drawn exact as their curves in their plane at z = 0: one item in `rgb` (else the curve colour). */
  showProfiles(profiles: Profile | Profile[], rgb?: Colour | null): Item;
  /** 1.36: one kernel NurbsCurve or a list, drawn exact: one item in `rgb` (else the curve colour). Curve i is node i; a pick's `segment` is the Bezier piece hit and `t` the curve parameter there. */
  showNurbs(curves: NurbsCurveLike | NurbsCurveLike[], rgb?: Colour | null): Item;
  /** 1.29: drafting glyphs of one `kind` at each of `at` (three numbers each), `sizePt` points across (1 to 128, default 12), in `colour` (null: the edge colour), turned to `dir` (three numbers a glyph as projected on the screen; null: unturned). Glyph i picks as node i. */
  showGlyphs(at: ArrayLike<number>, options: { kind: GlyphKind; sizePt?: number; colour?: Colour | null; dir?: ArrayLike<number> | null }): Item;
  /** A 2D shape over the window (view ABI 1.24): a profile, profiles, or Beziers (16 numbers each), in pixels, hung `x`, `y` pixels inward from `anchor`. */
  showOverlay(shape: Profile | Profile[] | ArrayLike<number>, anchor: Anchor, x: number, y: number, style?: OverlayStyle): Overlay;
  /** Text over the window (view ABI 1.24): its box hangs from `anchor` by the same point, `x`, `y` pixels inward. */
  showOverlayText(text: string, anchor: Anchor, x: number, y: number, options?: OverlayTextOptions): Overlay;
  /** An image over the window (view ABI 1.24): `rgba` rows from the top, its box hanging from `anchor`, `x`, `y` pixels inward. */
  showOverlayImage(rgba: Uint8Array, width: number, height: number, anchor: Anchor, x: number, y: number, options?: OverlayImageOptions): Overlay;
  /**
   * 1.45: a finite-element mesh (OCCT's MeshVS): `nodes` three numbers a node (flat or rows), `elements` its elements'
   * node numbers (flat or one array an element) of `kind` ('tri3'), or `options.kinds` one an element. Its outer faces
   * drawn, coloured by `options.values` (a node) or `options.elementValues` (an element) through `options.ramp` over
   * `options.range`; `options.edges` draws each face's edges. Refused where the library draws no vertex colours.
   */
  showFeMesh(nodes: ArrayLike<number> | ArrayLike<ArrayLike<number>>, elements: ArrayLike<number> | ArrayLike<ArrayLike<number>>, kind?: FeKind, options?: FeMeshOptions): FeMesh;
  /**
   * 1.45: a vector a point as arrows (OCCT's MeshVS_VectorPrsBuilder): from each of `points` (flat or rows) along its
   * one of `vectors`, `|v| * options.scale` long, coloured by magnitude through `options.ramp` over `options.range`, or
   * all in `options.colour`. A `FeMesh` whose `range` is the magnitudes' range used. Refused where the library draws no
   * vertex colours.
   */
  showFeVectors(points: ArrayLike<number> | ArrayLike<ArrayLike<number>>, vectors: ArrayLike<number> | ArrayLike<ArrayLike<number>>, options?: FeVectorsOptions): FeMesh;
  /** 1.45: a colour scale (OCCT's AIS_ColorScale), `range[0]` at the bar's bottom and `range[1]` at its top, hung `x`, `y` pixels inward from `anchor` ('top-right'). Refused where the library draws no overlay images. */
  showColourScale(range: [number, number] | ArrayLike<number>, anchor?: Anchor, x?: number, y?: number, options?: ColourScaleOptions): Overlay;
  /** 1.45: a view cube (OCCT's AIS_ViewCube) hung `x`, `y` pixels inward from `anchor` ('top-right'); a pick over a face answers its id, `overlay` true and `face` (CUBE_FACES). Refused where the library draws no overlay images. */
  showViewCube(anchor?: Anchor, x?: number, y?: number, options?: OrientationOptions): Overlay;
  /** 1.45: the world's axes (OCCT's AIS_Trihedron as a corner widget) hung from `anchor` ('bottom-left'); a pick goes through it. Refused where the library draws no overlay images. */
  showTrihedron(anchor?: Anchor, x?: number, y?: number, options?: OrientationOptions): Overlay;
  /** 1.45: viewport 0's camera square into view cube face `face`: a name, or the number a pick over the cube answered. */
  aimCubeFace(face: CubeFace | number): void;
  /** 1.43: the view drawn into `rect` ([x, y, width, height]; the whole texture by default) of a host's texture on the device `onNative` was given, with no copy. Node only. */
  drawInto(texture: NativeTextureLike, rect?: ArrayLike<number> | null, options?: DrawIntoOptions): void;
  showImage(corners: ArrayLike<number>, rgba: Uint8Array, width: number, height: number, opacity?: number): Item;
  orbit(dx: number, dy: number): void;
  pan(dx: number, dy: number): void;
  zoom(steps: number): void;
  look(dx: number, dy: number): void;
  dolly(ratio: number): void;
  standard(name: 'top' | 'front' | 'right' | 'iso'): void;
  frame(): void;
  /**
   * View ABI 1.40: the camera of viewport `viewport` (0) at `eye` looking at `target` (world),
   * keeping its projection: an orbit camera orbits `target` at the eye's distance, its up the
   * scene's; a fly camera stands at `eye`; `up` (null: the scene's) is read by an ortho viewport
   * only. Throws for `eye` on `target`, a value not finite, a fixed camera or no such viewport.
   * The browser View takes viewport 0 only.
   */
  setCamera(eye: ArrayLike<number>, target: ArrayLike<number>, up?: ArrayLike<number> | null, viewport?: number): void;
  /** View ABI 1.40: viewport `viewport`'s (0) camera as `setCamera` takes it, world, `up` of unit length. The browser View reads viewport 0 only. */
  camera(viewport?: number): { eye: number[]; target: number[]; up: number[] };
  /** View ABI 1.44: where world point `point` is on viewport `viewport` (0): `[x, y]` in physical pixels from its top left, y down -- the pixel `pick` reads at the point; null behind the eye. Not clipped to the viewport. */
  project(point: ArrayLike<number>, viewport?: number): [number, number] | null;
  setOrthographic(on: boolean): void;
  /** Whether a double click frames what it hit (off by default: a pick answered with clicks 2). */
  setDoubleClickFrames(on: boolean): void;
  /** Moves the orbit point to `point` (a pick's point): the eye keeps its direction and distance; leaves fly mode. */
  focus(point: ArrayLike<number>): void;
  /** How a left drag moves the camera: 'orbit' or 'fly' (after a fly key; Tab toggles it). */
  readonly navigation: 'orbit' | 'fly';
  setViewports(list: Viewport[]): void;
  /** 1.28: the colours hover, selected and first points draw in; a missing one restores its default. */
  setPointStateColours(colours?: { hover?: Colour | null; selected?: Colour | null; first?: Colour | null }): void;
  /** 1.28: names viewport `i` top left inside it; null clears it. */
  setViewportLabel(i: number, text: string | null, options?: { colour?: Colour | null }): void;
  /** 1.28: frames viewport `i` one point inside its edge; null clears it. */
  setViewportBorder(i: number, colour: Colour | null): void;
  setLayer(name: 'surfaces' | 'edges' | 'curves' | 'isocurves' | 'grid' | 'text', on: boolean): void;
  /** User layer `layer`, 0..31, on or off in every viewport (all start on). */
  setUserLayer(layer: number, on: boolean): void;
  setBackground(rgb: Colour): void;
  pick(x: number, y: number, viewport?: number): Pick | null;
  /** The newest pick answer that landed (a click, a double click), without waiting: undefined while none has, null for a click on nothing; each read once. */
  lastPick(): Pick | null | undefined;
  /** What a snap may land on (view ABI 1.22): 'default' (the default: the first eight and 'point'), 'all', one kind, several, or null to switch snapping off. A view starts with snapping off. */
  setSnap(kinds?: 'default' | 'all' | SnapKind | SnapKind[] | null, options?: { aperturePx?: number; marker?: boolean }): void;
  /** The snap under pixel (x, y) of `viewport`, drawing until it lands; null where nothing snaps (always, while snapping is off). */
  snap(x: number, y: number, viewport?: number): Snap | null;
  /** The newest snap that landed (a hover, a click), without waiting: undefined while none has, null for one that found nothing; each read once. */
  lastSnap(): Snap | null | undefined;
  /** Hides the snap marker and drops any snap asked or answered and not yet read. */
  clearSnap(): void;
  /** 1.37: how many items are shown (meshes, scenes, solids, lines, curves, points, text, images, stocks and overlays); what `showPmi` draws is not counted. */
  itemCount(): number;
  /** 1.37: the shown items in drawing order (the scene's, then the overlays): the objects this wrapper returned, or an `Item` made from the id. */
  items(): Item[];
  /** View ABI 1.44: every item taken away in one call, overlays too; the next item shown is framed as a new view's first. The camera, style, lighting and viewports stay. */
  clear(): void;
  /** 1.37: the ground grid's look: `axes` marks the two lines through the world origin; `step` and `extent` (half-size) in world units, absent or null for automatic; `fit` how automatic values follow the scene ('steady' by default). A negative or non-finite number and an unknown `fit` throw. */
  setGrid(options?: { axes?: boolean; step?: number | null; extent?: number | null; fit?: 'steady' | 'follow' | 'hold' }): void;
  /** The plane 'grid' and 'plane' snaps land on, in place of the ground grid; null puts the ground grid back. */
  setWorkPlane(origin: ArrayLike<number> | null, xAxis?: ArrayLike<number>, normal?: ArrayLike<number>, step?: number): void;
  /** 1.30: the angle lock: snaps on no point kind turn about `point` onto multiples of `step` radians (default 15°, 0.2618; 0 < step <= π); null clears it. */
  setSnapBase(point: ArrayLike<number> | null, step?: number): void;
  /** 1.30: how far a pick reaches for lines, curves, points and glyphs, in points; 0 restores the default, 4. */
  setPickAperture(points: number): void;
  /** 1.30: what lies in a rectangle of `viewport` (device pixels), crossing by default; every hit, sorted by item, kind and index. */
  pickRect(x: number, y: number, w: number, h: number, options?: { crossing?: boolean; viewport?: number }): RectHit[];
  /** 1.35: the PMI item a pick landed on (its lines, label or highlight), or null for anything else and a null pick. */
  pmiAt(pick: Pick | { item: number; segment: number | null } | null): PmiHit | null;
  /** 1.31: sets clip-plane slot `slot` (0..5), view-wide: the side `normal` points to is hidden; an optional cap fills the cut, hatched where `hatch`. null clears. */
  setClipPlane(slot: number, plane: ClipPlaneOptions | null): void;
  /** 1.31: clears clip-plane slot `slot`. */
  clearClipPlane(slot: number): void;
  /** 1.31: clip-plane slot `slot` as set, or null for an empty slot. */
  clipPlane(slot: number): ClipPlane | null;
  /** 1.32: how the view-wide planes combine; 'intersection' by default. */
  clipMode: ClipMode;
  /** 1.32: sets slot `slot` of viewport `viewport`'s own clip set (the first plane gives it a set of its own). null clears the slot. */
  setViewportClipPlane(viewport: number, slot: number, plane: ClipPlaneOptions | null): void;
  /** 1.32: clears slot `slot` of viewport `viewport`'s own clip set; the set stays its own. */
  clearViewportClipPlane(viewport: number, slot: number): void;
  /** 1.32: slot `slot` of viewport `viewport`'s own clip set, or null for an empty slot or a viewport with no set of its own. */
  viewportClipPlane(viewport: number, slot: number): ClipPlane | null;
  /** 1.32: viewport `viewport`'s own set's mode; null (or 'inherit') drops its set, back to the view-wide one. */
  setViewportClipMode(viewport: number, mode: ClipMode | 'inherit' | null): void;
  /** 1.32: viewport `viewport`'s own set's mode, or null where it inherits the view-wide set. */
  viewportClipMode(viewport: number): ClipMode | null;
  draw(): void;
  /** Blocks until the window is closed; the camera it ended on and the last pick. Node only: throws in the browser. */
  run(): Camera;
  /**
   * The window run on this thread, each input event handed to `onEvent` between pumps as the window handles it
   * (view ABI 1.26): returning `false` closes the window and ends the run; the 'close' event is handed over last
   * when the window closes by itself. The camera it closed on and the last pick. Node only: throws in the browser.
   */
  run(onEvent: (event: InputEvent) => boolean | void): Camera;
  /** The oldest input event the own window handled and has not handed out yet, without waiting; null while none waits (view ABI 1.26). A view in a host's window, or offscreen, queues nothing. Node only: throws in the browser. */
  nextEvent(): InputEvent | null;
  /** Closes the own window as its close button does (view ABI 1.26): `closed` turns true and a 'close' event is queued; `close()` still owes the destroy. Refused for a view in a host's window or offscreen. Node only: throws in the browser. */
  closeWindow(): void;
  image(): Image;
  /** Node only: throws in the browser. */
  save(path: string): void;
  input(event: ViewEvent): number;
  resize(width: number, height: number): void;
  close(): void;
}
