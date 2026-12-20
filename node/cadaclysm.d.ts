/// <reference types="node" />
import type { ShowOptions, Camera } from './cadaclysm_view.js';
/** The cadaclysm C ABI for Node.js. See cadaclysm.js for the semantics. */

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

// `Symbol.dispose` (explicit resource management) is TS >= 5.2 and needs the
// `esnext.disposable` lib; this shim lets `[Symbol.dispose]` type-check under
// a plain `--target es2022` without requiring callers to change their `lib`.
declare global { interface SymbolConstructor { readonly dispose: unique symbol } }

export class CadaclysmError extends Error {}
export const NONE: number;

export declare const Convention: {
  readonly NATIVE: 0; readonly UNREAL: 1; readonly UNITY: 2; readonly Y_UP: 3; readonly BLENDER: 4;
  readonly FILE_UNITS: 0x100; readonly UV_WORLD: 0x200;
  parse(text: string): number;
};
export type ValueKind = 0 | 1 | 2 | 3 | 4 | 5 | 6;
/** What a file declares about its own precision: `absolute`, in the file's own unit, and `angular`, radians -- null where it said nothing. */
export interface Tolerances { readonly absolute: number | null; readonly angular: number | null }
/** One of `Scene.diagnosticEntries()`: a reader diagnostic line, structured. */
export interface DiagnosticEntry {
  level: 'info' | 'warning' | 'error';
  code: string;
  message: string;
  faces: number[];
  edges: number[];
  nodes: string[];
}
export declare const ValueKind: { readonly NONE: 0; readonly TEXT: 1; readonly INTEGER: 2; readonly REAL: 3; readonly BOOLEAN: 4; readonly LIST: 5; readonly REFERENCE: 6 };

/** front back left right top bottom iso, `[azimuth, elevation]` radians each. */
export type SvgViewName = 'front' | 'back' | 'left' | 'right' | 'top' | 'bottom' | 'iso';
export declare const SvgView: Readonly<Record<SvgViewName, readonly [number, number]>>;

/** How an SVG drawing is made -- see `svgOptionsDefaults` for the defaults every field falls back to. */
export interface SvgOptions {
  /** Fills `azimuth`/`elevation` unless they are set directly. Default 'iso'. */
  view?: SvgViewName;
  /** Radians about the up axis from +X, overriding `view`'s. -π/2 looks from -Y, the front. */
  azimuth?: number | null;
  /** Radians above the horizon, overriding `view`'s. */
  elevation?: number | null;
  /** 'y' or 'z'; null keeps the scene's own convention (`Convention.UNITY`/`Convention.Y_UP` give 'y', every other 'z'). */
  up?: 'y' | 'z' | null;
  /** Vertical field of view in radians; 0 (the default) is orthographic. */
  fov?: number;
  /** The page's viewBox, page units; 0 is 1000. */
  width?: number;
  height?: number;
  /** Fraction of the content's extent left each side. Default 0.05. */
  margin?: number;
  /** How far a written curve may stray, in page units. Default 0.1. */
  tolerance?: number;
  /** `'#rgb'`, `'#rrggbb'`, a CSS colour name or `[r, g, b]` in 0..255. Default '#000000'. */
  stroke?: string | ArrayLike<number>;
  /** The pen's width, page units. Default 1. */
  strokeWidth?: number;
  /** As `stroke`, or null (the default) for no `<rect>` behind the drawing. */
  background?: string | ArrayLike<number> | null;
  /** Each shape's feature edges. Default true. */
  edges?: boolean;
  /** Each shape's free curves. Default false. */
  curves?: boolean;
  /** Each shape's isocurves. Default false. */
  isocurves?: boolean;
  /** Straight segments within `tolerance` instead of fitted Béziers. Default false. */
  polylines?: boolean;
  /**
   * Also draw where each body's surfaces turn away from the eye -- the outline a
   * sphere has no edge for. Default true: a sphere's and a torus's only curves are
   * the seams where their one face meets itself, which are not edges of the body
   * and are never drawn, so without it those two draw a blank page. A line set in
   * its own right, so `silhouettes` with `edges: false` draws the outline alone.
   */
  silhouettes?: boolean;
}
/** `SvgOptions`'s own defaults, as `cadaclysm_svg_options_init` fills them. */
export function svgOptionsDefaults(): Required<Pick<SvgOptions, 'view' | 'fov' | 'width' | 'height' | 'margin' | 'tolerance' | 'stroke' | 'strokeWidth' | 'edges' | 'curves' | 'isocurves' | 'polylines' | 'silhouettes'>>
  & Pick<SvgOptions, 'azimuth' | 'elevation' | 'up' | 'background'>;

export function libraryPath(): string;
/** Which library this is: `'full'`, `'kernel'` or `'formats'`; `'reader'` for the separate `cadaclysm_capi` of earlier releases. */
export function flavour(): string;
/** The features the library was built with, comma-separated; `''` for the separate `cadaclysm_capi`. */
export function features(): string;
export function version(): string;
export function buildDate(): string;
export function license(textOrPath: string): void;
export function licenseInfo(): string;
export function licenseNoticeCount(): number;
export function meshFormats(): [name: string, extension: string, label: string][];
export function formats(): [name: string, extensions: string[]][];
export function lodLevels(): number;
export function pickFile(): string | null;
export function pickSave(suggestedName?: string): string | null;
export function declaredSchema(model: string): string;
export function resolveSchema(model: string, schema: string | null | undefined): { chosen: string | null; fallbacks: string[] };

export interface OpenOptions {
  /** An `.exp` file, or a directory of them matched against the file's FILE_SCHEMA. */
  schema?: string | null;
  /** A `Convention` value, OR'd with `Convention.FILE_UNITS` / `Convention.UV_WORLD`. */
  convention?: number;
  colors?: boolean;
  sourceMetersPerUnit?: number;
  /** 0 (the default) for none; a lightmap atlas that many texels on a side, read back as `Node.lightmapUvs`. */
  lightmapResolution?: number;
  /** Recognize every B-rep body (`Node.brep`) at this tolerance, as `Brep.recognize` would; 0 (the default) is off, 1e-6 the usual ask. Meshes are unchanged. */
  recognizeTolerance?: number;
  /** Heal every B-rep body (`Node.brep`) through this pipeline -- the kernel's `Solid.process` steps, as JSON text or arrays and objects; null (the default) is off. Bad steps refuse the open; a body a step refuses is handed out as read. Meshes are unchanged. */
  heal?: string | object[] | { name?: string; steps: object[] } | null;
}
export interface OpenMemoryOptions extends OpenOptions { name?: string }
export type Bytes = Buffer | Uint8Array | ArrayBuffer | string;

export function open(path: string, options?: OpenOptions): Scene;
export function openMemory(bytes: Bytes, format: string, options?: OpenMemoryOptions): Scene;
export function openAsync(path: string, options?: OpenOptions): Promise<Scene>;
export function openMemoryAsync(bytes: Bytes, format: string, options?: OpenMemoryOptions): Promise<Scene>;

export class Bounds {
  private constructor();
  min: Float32Array; max: Float32Array;
  readonly isEmpty: boolean; readonly size: number[]; readonly centre: number[];
}
/** `Bounds` in `double`: the same box, unnarrowed -- exact far from the origin. */
export class Bounds64 {
  private constructor();
  min: Float64Array; max: Float64Array;
  readonly isEmpty: boolean; readonly size: number[]; readonly centre: number[];
}
export class Attribute {
  private constructor();
  name: string; kind: ValueKind; value: string | number | boolean | null;
  readonly text: string;
}
export class Mesh {
  private constructor();
  positions: Float32Array; normals: Float32Array | null; uvs: Float32Array | null; colors: Float32Array | null;
  indices: Uint32Array; vertexCount: number; indexCount: number;
  readonly triangleCount: number;
}
/** `Mesh` in `double`: the document's own mesh, copied out at call time as `mesh()`'s copy is -- positions/normals/uvs the exact f64 values `mesh()`'s `float` ones are narrowed from, colors stay `Float32Array`. */
export class Mesh64 {
  private constructor();
  positions: Float64Array; normals: Float64Array | null; uvs: Float64Array | null; colors: Float32Array | null;
  indices: Uint32Array; vertexCount: number; indexCount: number;
  readonly triangleCount: number;
}
export class Polylines {
  private constructor();
  positions: Float32Array; counts: Uint32Array; polylineCount: number; vertexCount: number;
  segmentIndices(): Uint32Array;
  segments(): Float32Array;
}
export class Beziers { private constructor(); points: Float32Array; weights: Float32Array; count: number }
/** `Beziers` in `double`: the same segments, unnarrowed. */
export class Beziers64 { private constructor(); points: Float64Array; weights: Float64Array; count: number }
export class Face {
  private constructor();
  kind: number; reversed: boolean; transposed: boolean;
  origin: Float32Array; ax: Float32Array; ay: Float32Array; az: Float32Array;
  domain: Float32Array; scalars: Float32Array;
  loops: Float32Array[]; profile: Float32Array; profile2: Float32Array; nurbs: Float32Array;
}
export class Surfaces implements Iterable<Face> {
  private constructor();
  faces: Face[];
  readonly length: number;
  [Symbol.iterator](): Iterator<Face>;
}
export class Collision {
  private constructor();
  shape: number; confidence: number; axis: number;
  frame: Float64Array; halfExtent: Float64Array;
  radius: number; height: number; error: number;
  hullVertexCount: number; hullIndexCount: number;
  readonly shapeName: string;
}
export class CollisionHull { private constructor(); positions: Float32Array; indices: Uint32Array; vertexCount: number; indexCount: number }
/** A part's PBR metallic-roughness material, as glTF 2.0 defines one (`Node.material`); plain data, copied out. */
export class Material {
  private constructor();
  name: string;
  /** The base colour factor, RGBA in linear light. */
  baseColor: number[];
  metallic: number; roughness: number;
  alphaMode: 'opaque' | 'mask' | 'blend' | string; alphaCutoff: number;
  doubleSided: boolean;
  /** The `Scene.image` index the base colour texture reads, or null for an untextured material. */
  baseColorImage: number | null;
  baseColorUvSet: number;
  /** `KHR_texture_transform`: offset, rotation (radians), scale. */
  uvOffset: number[]; uvRotation: number; uvScale: number[];
  wrapU: 'repeat' | 'mirrored_repeat' | 'clamp_to_edge' | string;
  wrapV: 'repeat' | 'mirrored_repeat' | 'clamp_to_edge' | string;
  magFilter: 'linear' | 'nearest' | string; minFilter: 'linear' | 'nearest' | string;
}
/** An image a material names (`Scene.image`), encoded as the file held it. */
export class Image {
  private constructor();
  /** The PNG, JPEG, WebP or KTX2 bytes, copied out. */
  data: Buffer;
  mime: string; name: string;
}

/** A body's exact B-rep, shared with the scene; for `Solid.fromNode`. `release()` gives the reference back. */
export class Brep {
  private constructor();
  readonly pointer: unknown;
  readonly released: boolean;
  static layoutId(): string;
  readonly manifold: Manifold;
  /** This brep with its free edges sewn, and what was sewn; this one is left as it was. Release the new brep. */
  sew(options?: { tolerance?: number; vertex?: number }): { brep: Brep; report: SewReport };
  /** What is wrong with this brep: free edges and wires, small features, loose edges, what sewing would do, and, asked for, the mesh's cracks. Nothing moves. */
  health(options?: HealthOptions): HealthReport;
  /** This brep with its small features removed, and what was done; this one is left as it was. Release the new brep. */
  heal(options?: HealOptions): { brep: Brep; report: HealReport };
  /** How far brep edge `edge` may lie off its curve: 0 exact, the distance healing or sewing moved it, null when no trim names the id. */
  edgeTolerance(edge: number): number | null;
  /** This brep with its free-form surfaces and edge curves given their analytic kind, and what was taken; this one is left as it was. Release the new brep. */
  recognize(options?: RecognizeOptions): { brep: Brep; report: RecognizeReport };
  release(): void;
}

/** What `Brep.sew` did: the edges joined, the free edges before and after, the groups left free, the widest gap sewed, and the two tolerances used. */
export interface SewReport {
  pairs: number; freeBefore: number; freeAfter: number; refused: number;
  worstGap: number; tolerance: number; vertex: number;
}

/** What a small feature is: a `SmallFeature`'s, `HealFix`'s or `HealRefusal`'s `kind`. */
export type SmallFeatureKind = 'short_edge' | 'collapsed_edge' | 'sliver_face' | 'tiny_face' | 'tiny_body' | 'small_hole';
/** Why `heal` left a small feature: a `HealRefusal`'s `why`. */
export type HealWhy = 'would_empty_loop' | 'closed' | 'seam' | 'chain' | 'neighbours_part' | 'uneven' | 'non_manifold'
  | 'has_holes' | 'body_guard' | 'toggled' | 'unsupported';
/** One free edge: a side only one face bounds, with its nearest partner (a row of `freeEdges`) and the gap to it (`Infinity` without one). */
export class FreeEdge {
  constructor(trim: number, edge: number | null, face: number, wire: number, partner: number | null, sharedEnds: number, length: number, gap: number);
  trim: number;
  /** The edge it lies on; null for a side that has no edge. */
  edge: number | null;
  face: number;
  wire: number;
  /** The nearest free edge across the gap, as an index into `freeEdges`; null if there is none. */
  partner: number | null;
  sharedEnds: number;
  length: number;
  gap: number;
}
/** A chain of free edges end to end: the rows `first` to `first + count` of `freeEdges`. */
export class FreeWire {
  constructor(first: number, count: number, closed: boolean, length: number, widestGap: number);
  first: number; count: number; closed: boolean; length: number; widestGap: number;
}
/** Something below the tolerance: its kind, its edge, face, body or loop number, and how small. */
export class SmallFeature {
  constructor(kind: SmallFeatureKind, index: number, size: number);
  kind: SmallFeatureKind; index: number; size: number;
}
/** What a mesh of the body shows (`health({ mesh: true })`); only a closed body's cracks are counted. */
export class Cracks {
  constructor(watertight: boolean, open: number, folded: number, crossings: number, edges: number[]);
  watertight: boolean; open: number; folded: number; crossings: number; edges: number[];
}
/** What is wrong with a body, as plain data (`health`); nothing in it moves the body. */
export class HealthReport {
  constructor(tolerance: number, rounding: number, extent: number, freeEdges: FreeEdge[], wires: FreeWire[], small: SmallFeature[],
    looseEdges: number, worstLoose: number, sewPairs: number, sewRefused: number, sewWorstGap: number, cracks: Cracks | null, worstGap: number);
  tolerance: number; rounding: number; extent: number;
  freeEdges: FreeEdge[]; wires: FreeWire[]; small: SmallFeature[];
  looseEdges: number; worstLoose: number;
  sewPairs: number; sewRefused: number; sewWorstGap: number;
  /** Where the mesh cracks; null unless the call asked for the mesh. */
  cracks: Cracks | null;
  /** The widest gap between a free edge and its partner. */
  worstGap: number;
  /** The free edges of wire number `wire`, in order. */
  wireEdges(wire: number): FreeEdge[];
}
/** One small feature `heal` removed: what it was, its number in the input, its size, and how far the vertices it merged moved. */
export class HealFix {
  constructor(kind: SmallFeatureKind, index: number, size: number, moved: number);
  kind: SmallFeatureKind; index: number; size: number; moved: number;
}
/** One small feature `heal` left, and why; `figure` the chain's width or the neighbours' gap, else 0. */
export class HealRefusal {
  constructor(kind: SmallFeatureKind, index: number, why: HealWhy, figure: number);
  kind: SmallFeatureKind; index: number; why: HealWhy; figure: number;
}
/** What `heal` did: the fixes, the features left and why, and the body's health before and after. */
export class HealReport {
  constructor(tolerance: number, moved: number, guarded: boolean, fixes: HealFix[], refused: HealRefusal[], smallBefore: number, smallAfter: number,
    freeBefore: number, freeAfter: number, closedBefore: boolean, closedAfter: boolean, nonmanifoldBefore: number, nonmanifoldAfter: number);
  tolerance: number; moved: number; guarded: boolean;
  fixes: HealFix[]; refused: HealRefusal[];
  smallBefore: number; smallAfter: number;
  freeBefore: number; freeAfter: number;
  closedBefore: boolean; closedAfter: boolean;
  nonmanifoldBefore: number; nonmanifoldAfter: number;
}
/** `health`'s options: `tolerance` (omitted takes the default, `1e-4` times the diagonal) and `mesh` (also mesh the body and report its cracks). */
export interface HealthOptions { tolerance?: number; mesh?: boolean }
/** `heal`'s options: `tolerance` as `health`'s, and the three kinds of fix, each on unless `false`. */
export interface HealOptions { tolerance?: number; edges?: boolean; faces?: boolean; holes?: boolean }
/** A face's analytic kind as `recognize` gives it: a `RecognizedFace`'s `kind`. */
export type RecognizedFaceKind = 'plane' | 'cylinder' | 'cone' | 'sphere' | 'torus';
/** An edge curve's analytic kind as `recognize` gives it: a `RecognizedEdge`'s `kind`. */
export type RecognizedEdgeKind = 'line' | 'circle' | 'ellipse';
/** Why `recognize` left a face free-form: a `RecognizeRefusal`'s `why`. */
export type RecognizeWhy = 'no_kind' | 'mixed_normals' | 'parameter_trims' | 'too_few_samples';
/** One face `recognize` gave an analytic kind: its face number (unchanged), its kind, and how far any sample of it lies from the analytic surface. */
export class RecognizedFace {
  constructor(face: number, kind: RecognizedFaceKind, deviation: number);
  face: number; kind: RecognizedFaceKind; deviation: number;
}
/** One face `recognize` left free-form, and why; `closest` the nearest kind's deviation for `no_kind`, else null. */
export class RecognizeRefusal {
  constructor(face: number, why: RecognizeWhy, closest: number | null);
  face: number; why: RecognizeWhy; closest: number | null;
}
/** One edge whose curve `recognize` gave an analytic kind: its brep edge id (as `edgeTolerance` takes one), its kind, and how far it lies from the analytic curve. */
export class RecognizedEdge {
  constructor(edge: number, kind: RecognizedEdgeKind, deviation: number);
  edge: number; kind: RecognizedEdgeKind; deviation: number;
}
/** What `recognize` did: the faces and edges given an analytic kind, the faces left and why, and the tolerance it fitted to. */
export class RecognizeReport {
  constructor(tolerance: number, faces: RecognizedFace[], refused: RecognizeRefusal[], edges: RecognizedEdge[], edgesLeft: number, worstFace: number, worstEdge: number);
  tolerance: number; faces: RecognizedFace[]; refused: RecognizeRefusal[]; edges: RecognizedEdge[];
  edgesLeft: number; worstFace: number; worstEdge: number;
}
/** `recognize`'s options: `tolerance` (omitted, or not finite and positive, takes the default, `1e-6` of the body's extent). */
export interface RecognizeOptions { tolerance?: number }
/** Whether a brep's faces make a manifold, read off its topology (`Brep.manifold`). */
export interface Manifold {
  faces: number; edges: number; vertices: number;
  boundaryEdges: number; nonManifoldEdges: number; nonManifoldVertices: number;
  isManifold: boolean; isClosed: boolean;
}

export class Placement {
  private constructor();
  scene: Scene; index: number;
  readonly geometry: Node; readonly select: Node;
  readonly rawTransform: Float64Array; readonly transform: number[][];
}

/** A rigid body of the file's mechanism: the nodes that move together when a joint moves it. */
export class Link {
  private constructor();
  scene: Scene; index: number;
  equals(other: unknown): boolean;
  readonly name: string;
  nodes(): Node[];
}

/** A connection between two links of the file's mechanism. */
export class Joint {
  private constructor();
  scene: Scene; index: number;
  equals(other: unknown): boolean;
  readonly name: string;
  readonly start: Link; readonly end: Link;
  /** How this joint moves: the kinematic pair naming it, or null when the file gives it none. */
  readonly pair: Pair | null;
}

/** One of the thirteen `Pair.kind` names. */
export type PairKind = 'revolute' | 'prismatic' | 'cylindrical' | 'spherical' | 'spherical_with_pin'
  | 'planar' | 'universal' | 'homokinetic' | 'screw' | 'fully_constrained' | 'unconstrained' | 'low_order' | 'other';
/** `Freedom.motion`. */
export type Motion = 'rotation' | 'translation';
/** `Freedom.axis`: the contact frames' axis the motion is about or along. */
export type FreedomAxis = 'x' | 'y' | 'z';

/** One degree of freedom of a `Pair`: which motion, about or along which contact-frame axis, and its optional range. */
export class Freedom {
  private constructor();
  motion: Motion; axis: FreedomAxis;
  lower: number | null; upper: number | null;
}

/** A kinematic pair: the kind of relative motion a joint allows between its two links. From `Joint.pair`. */
export class Pair {
  private constructor();
  kind: PairKind;
  typeName: string | null;
  pitch: number | null;
  /** The kind by name, finer than `kind`: `gear` and `rack_and_pinion` where `kind` reads `other`. */
  kindName: string;
  /** The pair's own numbers: `screw` `[pitch]`, `rack_and_pinion` `[pinion_radius]`, `gear` five; `[]` otherwise. */
  parameters: number[];
  frameStart: number[][]; frameEnd: number[][];
  rawFrameStart: Float64Array; rawFrameEnd: Float64Array;
  freedoms(): Freedom[];
}

/** One row of a `State`: the joint it sets, and the values it sets it to. */
export class StateValue {
  private constructor();
  joint: Joint | null; values: number[];
}

/** A named pose of the file's mechanism, e.g. STEP's `MECHANISM_STATE_REPRESENTATION`. From `Scene.states()`. */
export class State {
  private constructor();
  index: number; name: string; values: StateValue[];
}

/** One step of a `Sequence`: the `State` it reaches, its parameter, and how the motion leaves it. */
export class Segment {
  private constructor();
  state: State; t: number; interpolation: Interpolation;
}

/** How a `Segment`'s motion leaves it for the next. */
export type Interpolation = 'undefined' | 'discontinuous' | 'synchronous' | 'linear';

/** A motion the file records: an `INTERPOLATED_CONFIGURATION_SEQUENCE`. From `Scene.sequences()`. */
export class Sequence {
  private constructor();
  index: number; name: string; closed: boolean;
  /** Seconds per unit of the parameter, or null where the file states no time unit. */
  secondsPerUnit: number | null;
  segments: Segment[];
  start: number; end: number;
  /** The mechanism posed at parameter `t`, with `ground` held fixed. Throws for a `t` that is not finite. */
  pose(t: number, ground?: Link | null): Pose;
}

/** What one element is doing on a date: `WorkSchedule.at()`'s rows. */
export class ElementState {
  private constructor();
  node: Node;
  phase: 'unbuilt' | 'building' | 'built' | 'demolishing' | 'demolished';
  /** 0..1 through the window that governs the phase. */
  progress: number;
  /** Seconds late (positive) or early (negative) against the schedule, or null. */
  variance: number | null;
}

/**
 * Every date pair a task gives: seconds since 1970-01-01T00:00, no zone
 * (`new Date(seconds * 1000)`, read with `toISOString()` or the `getUTC*` accessors), or null
 * where the file gives none. `duration` is in seconds.
 */
export class TaskTime {
  private constructor();
  scheduleStart: number | null; scheduleFinish: number | null;
  earlyStart: number | null; earlyFinish: number | null;
  lateStart: number | null; lateFinish: number | null;
  actualStart: number | null; actualFinish: number | null;
  duration: number | null;
  /** `'ELAPSEDTIME'`, `'WORKTIME'` or `'NOTDEFINED'`; null where the file gives none. */
  durationKind: DurationKind | null;
  /** The duration in working time: that many working days, then that many seconds of working time; null where there is none. */
  workDuration: { days: number; seconds: number } | null;
}

export type DurationKind = 'ELAPSEDTIME' | 'WORKTIME' | 'NOTDEFINED';
export type CalendarKind = 'FIRSTSHIFT' | 'SECONDSHIFT' | 'THIRDSHIFT' | 'NOTDEFINED' | 'USERDEFINED';
export type RecurrenceKind = 'DAILY' | 'WEEKLY' | 'MONTHLY_BY_DAY_OF_MONTH' | 'MONTHLY_BY_POSITION' | 'BY_DAY_COUNT' | 'BY_WEEKDAY_COUNT' | 'YEARLY_BY_DAY_OF_MONTH' | 'YEARLY_BY_POSITION';
export type TaskKind = 'attendance' | 'construction' | 'demolition' | 'dismantle' | 'disposal' | 'installation' | 'logistic' | 'maintenance' | 'move' | 'operation' | 'removal' | 'renovation' | 'notdefined' | 'other';
export type TaskLinkKind = 'finish_start' | 'start_start' | 'finish_finish' | 'start_finish' | 'notdefined' | 'other';
export type ScheduleKind = 'planned' | 'actual' | 'baseline' | 'notdefined' | 'other';

/** A sequence between two tasks of one schedule. From `WorkSchedule.links`. */
export class TaskLink {
  private constructor();
  /** The predecessor. */ from: Task;
  /** The successor. */ to: Task;
  kind: TaskLinkKind;
  /** The text of a user-defined kind (`kind === 'other'`); `''` otherwise. */
  readonly kindName: string;
  /** The time lag in seconds, or null where the file gives none. */
  lag: number | null;
}

/** One task of a `WorkSchedule`. From `WorkSchedule.tasks`. */
export class Task {
  private constructor();
  schedule: WorkSchedule; index: number;
  equals(other: Task): boolean;
  /** The index of the work schedule this task belongs to (`scene.schedules()[i]`). */
  readonly scheduleIndex: number;
  readonly name: string;
  /** `''` where none. */
  readonly identification: string;
  readonly kind: TaskKind;
  /** The text of a user-defined kind (`kind === 'other'`); `''` otherwise. */
  readonly kindName: string;
  /** Its status as the file writes it, `''` where none. */
  readonly status: string;
  readonly milestone: boolean;
  /** The summary task nesting it, or null at the top. */
  readonly parent: Task | null;
  readonly time: TaskTime;
  /** The index of the work calendar this task works on (`scene.calendars()[i]`), or null. */
  readonly calendarIndex: number | null;
  /** The work calendar this task works on, or null. */
  readonly calendar: WorkCalendar | null;
  /** The nodes it builds or removes. */
  readonly nodes: Node[];
}

/** A repeating set of days (and times of day) in a `WorkTime`'s pattern. */
export class Recurrence {
  private constructor();
  kind: RecurrenceKind;
  /** 1..31, sorted. */ days: number[];
  /** 1 = Monday .. 7 = Sunday, sorted. */ weekdays: number[];
  /** 1..12, sorted. */ months: number[];
  position: number | null; interval: number | null; occurrences: number | null;
  /** `[start, end]` pairs in seconds after midnight; empty for all day. */
  periods: [number, number][];
}

/** A repeating set of working (or, among a calendar's `exceptions`, non-working) periods. */
export class WorkTime {
  private constructor();
  name: string;
  /** Midnight of its first day, seconds since 1970-01-01T00:00, or null for an open end. */
  start: number | null;
  /** Midnight of its last day (included), or null for an open end. */
  finish: number | null;
  /** Null for every day of the range, all day. */
  pattern: Recurrence | null;
}

/** One item of the file's PMI: a datum, datum target, dimension, geometric tolerance, note
 *  or surface finish, or drawn presentation. From `Scene.pmi()`; outlives the scene. */
export class Pmi {
  private constructor();
  readonly index: number;
  readonly kind: 'datum' | 'datum_target' | 'dimension' | 'tolerance' | 'note' | 'surface_finish' | 'graphical';
  readonly type: string; readonly name: string; readonly label: string; readonly text: string; readonly callout: string;
  readonly value: number | null; readonly lower: number | null; readonly upper: number | null;
  readonly fit: string;
  readonly modifiers: string[];
  readonly datums: [string, string[]][];
  readonly targets: [number, 'face' | 'edge' | 'body', number, number][];
  readonly polylines: [number, number, number][][];
  /** A per-unit tolerance's unit: a length, a square's side, a rectangle's first side or a
   *  circle's diameter; null for a zone over the whole feature. */
  readonly unitSize: number | null;
  /** A rectangular unit area's second side; null otherwise. */
  readonly unitSecondSize: number | null;
  /** `''` per unit length (or no unit), else the unit area's shape. */
  readonly unitArea: '' | 'square' | 'rectangular' | 'circular';
}

/** One saved view of the file: a named camera and the PMI items it shows. From
 *  `Scene.pmiViews()`; outlives the scene. Lengths in document units. */
export class PmiView {
  private constructor();
  readonly index: number;
  readonly name: string;
  readonly eye: [number, number, number];
  /** The unit vector the camera looks along. */
  readonly direction: [number, number, number];
  /** The unit vector up on the screen. */
  readonly up: [number, number, number];
  /** True for a central projection, false for a parallel one. */
  readonly perspective: boolean;
  readonly viewPlaneDistance: number;
  readonly windowWidth: number;
  readonly windowHeight: number;
  /** The clipping planes' distances from the eye; null where the view does not clip. */
  readonly frontClip: number | null;
  readonly backClip: number | null;
  /** The section planes the view cuts the model with, each a point on it and its unit normal:
   *  the model is shown only behind every one, on the side each normal points away from. */
  readonly clipPlanes: { point: [number, number, number]; normal: [number, number, number] }[];
  /** Indices into `Scene.pmi()` of the items the view shows, ascending. */
  readonly items: number[];
}

/** When work happens (`IfcWorkCalendar`). From `Scene.calendars()` or `Task.calendar`. */
export class WorkCalendar {
  private constructor();
  index: number;
  equals(other: WorkCalendar): boolean;
  readonly name: string;
  readonly identification: string;
  readonly kind: CalendarKind;
  /** The text of a user-defined kind; `''` otherwise. */
  readonly kindName: string;
  readonly working: WorkTime[];
  readonly exceptions: WorkTime[];
  /** The working periods overlapping `from`..`to` (seconds since 1970-01-01T00:00), clipped, sorted and merged. Throws for a non-finite date or `from` after `to`. */
  workingPeriods(from: number, to: number): [number, number][];
  /** The working seconds in `from`..`to`. */
  workingSeconds(from: number, to: number): number;
  /** The date `days` working days, then `seconds` of working time, after `from` (before it, when negative). Throws when no working time lies within 100 years. */
  addWork(from: number, days: number, seconds?: number): number;
}

/** A building's programme: an `IfcWorkSchedule` and the tasks it controls. From `Scene.schedules()`. */
export class WorkSchedule {
  private constructor();
  index: number;
  equals(other: WorkSchedule): boolean;
  readonly name: string;
  readonly identification: string;
  readonly kind: ScheduleKind;
  readonly kindName: string;
  /** Seconds since 1970-01-01T00:00, or null where the file gives none. */
  readonly start: number | null;
  readonly finish: number | null;
  readonly tasks: Task[];
  readonly links: TaskLink[];
  /**
   * What each element the schedule names is doing on `date` (seconds since 1970-01-01T00:00),
   * in node order. `dates` is `'scheduled'` (default) or `'actual'`. Throws for any other
   * `dates` and for a `date` that is not finite.
   */
  at(date: number, dates?: 'scheduled' | 'actual'): ElementState[];
}

/** A posed mechanism: `Scene.pose()` or `Scene.poseState()`'s answer. Copied eagerly out of the C handle; holds no C pointer. */
export class Pose {
  private constructor();
  readonly ground: Link;
  readonly unsolved: Joint[];
  readonly outOfRange: [Joint, number, number][];
  /** What the couplings could not solve, or found disagreeing, in the kernel's words. */
  readonly diagnostics: string[];
  transform(node: Node): number[][];
  rawTransform(node: Node): Float64Array;
  /** Draw with the view library in use: the shared window (returns) or a still. */
  show(options?: ShowOptions): void;
  /** Orbit until the window is closed; the camera it was left at and the last pick. */
  view(options?: ShowOptions): Camera;
}

export class Node {
  private constructor();
  scene: Scene; index: number;
  equals(other: unknown): boolean;
  /** Draw with the view library in use: the shared window (returns) or a still. */
  show(options?: ShowOptions): void;
  /** Orbit until the window is closed; the camera it was left at and the last pick. */
  view(options?: ShowOptions): Camera;
  readonly name: string; readonly id: string; readonly kind: string; readonly label: string;
  readonly depth: number; readonly generator: string;
  readonly visible: boolean; readonly visibleNow: boolean; readonly locked: boolean; readonly canMesh: boolean;
  readonly parent: Node | null; readonly instanceOf: Node | null; readonly selectAs: Node;
  children(): Node[];
  walk(): IterableIterator<Node>;
  attributes(): Attribute[];
  readonly color: number[] | null;
  /** This part's PBR material (a glTF primitive's), or null -- every part of every other format. */
  readonly material: Material | null;
  readonly rawTransform: Float64Array; readonly transform: number[][];
  readonly bounds: Bounds;
  /** `bounds` in `double`: exact far from the origin. */
  readonly bounds64: Bounds64;
  mesh(): Mesh;
  /** `mesh()` in `double`, copied at call time -- null with nothing to mesh; survives `Scene.forgetMeshes()` and `Scene.close()` as `mesh()`'s copy does. */
  mesh64(): Mesh64 | null;
  /** Two floats a vertex in `mesh()`'s order, inside the unit square; null when not asked for at open or not fitted. A copy. */
  readonly lightmapUvs: Float32Array | null;
  meshLod(level: number): Mesh;
  lodError(level: number): number;
  /**
   * This node's body meshed for a solver, as a `FemMesh` **owned by the caller**:
   * `free()` it, or `using` it. `tolerance` and `maxSize` default to
   * `FemOptions::default()`'s own **0.01 and 0**, not `mesh()`'s 0.05; `placement` is
   * 16 numbers, column-major, as `boundsPlaced` takes them, where the kernel's
   * `Solid.femMesh` takes twelve. Prints the unlicensed notice once, here.
   */
  femMesh(tolerance?: number, maxSize?: number, placement?: ArrayLike<number> | null): FemMesh;
  meshAsync(): Promise<Mesh>;
  meshAsync64(): Promise<Mesh64 | null>;
  meshLodAsync(level: number): Promise<Mesh>;
  surfaces(): Surfaces;
  readonly brep: Brep | null;
  edges(): Polylines; curves(): Polylines; isocurves(): Polylines;
  edgeColours(): (number[] | null)[];
  edgeBeziers(): Beziers; curveBeziers(): Beziers; isocurveBeziers(): Beziers;
  edgeBeziers64(): Beziers64; curveBeziers64(): Beziers64; isocurveBeziers64(): Beziers64;
  /** Where this node's surfaces turn away from the eye (the camera `options` describes), as rational cubic Beziers: `points` is twelve numbers a curve, `weights` four. A copy -- a later silhouette call on the scene leaves it alone. `count` 0 for a body with no silhouette (not an error); throws for a refused option. */
  silhouetteBeziers(options?: SvgOptions): Beziers64;
  collision(hullBudget?: number): Collision | null;
  collisionHull(hullBudget?: number): CollisionHull;
  boundsPlaced(placement?: ArrayLike<number> | null): Bounds;
  boundsPlaced64(placement?: ArrayLike<number> | null): Bounds64;
  readonly isMeshed: boolean;
  surfaceEdges(): Polylines; surfaceEdgeBeziers(): Beziers; surfaceIsocurves(): Polylines;
  surfaceEdgeColours(): (number[] | null)[];
  surfacePick(from: ArrayLike<number>, to: ArrayLike<number>): number[] | null;
  surfaceProxyMesh(cells: number): Mesh;
  readonly triangleEstimate: number;
  saveMesh(path: string, format?: string): void;
  saveMeshAsync(path: string, format?: string): Promise<void>;
  svgText(options?: SvgOptions): string;
  svg(path: string, options?: SvgOptions): void;
  svgAsync(options?: SvgOptions): Promise<string>;
}

export class Scene {
  private constructor();
  path: string; schemaPath: string | null; convention: number;
  readonly closed: boolean;
  close(): void;
  /** Draw with the view library in use: the shared window (returns) or a still. */
  show(options?: ShowOptions): void;
  /** Orbit until the window is closed; the camera it was left at and the last pick. */
  view(options?: ShowOptions): Camera;
  [Symbol.dispose](): void;
  readonly version: string; readonly schema: string; readonly schemaRead: string; readonly substituted: boolean;
  readonly sourceName: string | null;
  readonly metresPerUnit: number; readonly tolerances: Tolerances; readonly bounds: Bounds; readonly bounds64: Bounds64; readonly surfaceMatrix: Float32Array;
  diagnostics(): string[]; geometryDiagnostics(): string[];
  /** `diagnostics()` structured: one entry per line, in order, `message` the line unchanged; `level` and `code` read off its words. */
  diagnosticEntries(): DiagnosticEntry[];
  readonly nodeCount: number;
  node(index: number): Node; nodes(): Node[]; roots(): Node[];
  /** How many images the scene's materials name; 0 for every format but glTF. */
  readonly imageCount: number;
  /** Image `index`, encoded as the file held it; throws `CadaclysmError` past the last. */
  image(index: number): Image;
  walk(): IterableIterator<Node>;
  query(filter: string): number[];
  placements(): Placement[];
  links(): Link[]; joints(): Joint[]; states(): State[];
  /** The file's motion sequences, in file order. */
  sequences(): Sequence[];
  /** The file's IFC work schedules, in file order. Empty for a file that records none. */
  schedules(): WorkSchedule[];
  /** The file's IFC work calendars, in file order. Empty for a file that records none. */
  calendars(): WorkCalendar[];
  pmi(): Pmi[];
  /** The file's saved views, in file order; empty for a file that carries none. */
  pmiViews(): PmiView[];
  /** The link the file declares as the mechanism's base, or null when it declares none. */
  readonly base: Link | null;
  /** The mechanism posed by `values` ([Joint, sequence of numbers] rows, or `StateValue`s), with `ground` held fixed. */
  pose(values?: Iterable<StateValue | [Joint, ArrayLike<number>]>, ground?: Link | null): Pose;
  poseState(state: State, ground?: Link | null): Pose;
  realizeAll(): number;
  realizeAllAsync(): Promise<number>;
  realizeMeshes(skipSurfaced?: boolean): number;
  readonly realized: number; readonly realizeTotal: number;
  cancel(): void;
  forgetMeshes(): void;
  /** `format`: `'glb'` (the default), `'gltf'`, `'obj'`, `'usda'`, `'3mf'`, `'ply'` (binary) or `'ply-ascii'`. */
  save(path: string, format?: string): void;
  saveAsync(path: string, format?: string): Promise<void>;
  svgText(options?: SvgOptions): string;
  svg(path: string, options?: SvgOptions): void;
  svgAsync(options?: SvgOptions): Promise<string>;
}

export interface Meshlet {
  index: number; level: number; group: number; error: number;
  vertexCount: number; triangleCount: number;
  positions: Float32Array; normals: Float32Array; indices: Uint32Array; children: Uint32Array;
}
export class Meshlets {
  private constructor();
  static build(positions: ArrayLike<number>, normals: ArrayLike<number> | null, indices: ArrayLike<number>, limits: { maxTriangles: number; maxVertices: number; levels?: number }): Meshlets;
  readonly count: number;
  triangleCount(i: number): number; vertexCount(i: number): number; level(i: number): number; group(i: number): number; error(i: number): number; childCount(i: number): number;
  meshlet(i: number): Meshlet;
  free(): void;
  [Symbol.dispose](): void;
}

/**
 * One B-rep edge of a `FemMesh`: `nodes` in order along the edge, `runs` saying where
 * the chain breaks (`chains()` cuts it), `faces` and `ends` (`[a, b]`, the second
 * `NONE` where there is none -- `0` is a real face and a real vertex), `closed`, `seam`,
 * and `id`, the **body's own** edge id rather than this mesh's index.
 */
export class FemEdge {
  private constructor();
  id: number;
  nodes: Uint32Array; runs: Uint32Array;
  faces: [number, number]; ends: [number, number];
  closed: boolean; seam: boolean;
  /** `nodes` cut into one polyline per run, as views into it; nothing joined across a run boundary. */
  chains(): Uint32Array[];
}
/**
 * One B-rep vertex of a `FemMesh`: `node` is the mesh node there or `NONE` (ordinary,
 * not a fault), `point` where the topology says it is -- **meaningless unless
 * `hasPosition`**, when it is all zeros.
 */
export class FemVertex {
  private constructor();
  node: number;
  point: Float64Array;
  hasPosition: boolean;
}
/**
 * One body meshed for a solver: what `Node.femMesh` returns, **owned by the caller**.
 * Every array is a fresh copy decoded at call time, as `Node.mesh()`'s typed arrays are
 * -- so one in hand survives `free()`, `Scene.close()` and the collector, and nothing of
 * the library's is left in it to go stale. A call on a freed handle throws.
 */
export class FemMesh {
  private constructor();
  readonly freed: boolean;
  free(): void;
  [Symbol.dispose](): void;
  nodes(): Float64Array;
  triangles(): Uint32Array;
  triangleFace(): Uint32Array;
  nodeKind(): Uint32Array;
  nodeEntity(): Uint32Array;
  readonly faceCount: number;
  edges(): FemEdge[];
  vertices(): FemVertex[];
  /** Every crack, as `[a, b, brepEdge]`; `brepEdge` is `NONE` where the two nodes share none. */
  openEdges(): [number, number, number][];
  /** Every fold, as `openEdges` reports a crack. A body can be folded without being open. */
  foldedEdges(): [number, number, number][];
  /** Every pair of triangles that pass through each other, as `[a, b]` with `a < b`. Computed for every body, open or closed. */
  crossings(): [number, number][];
  readonly watertight: boolean;
  readonly fromMesh: boolean;
  readonly minAngle: number;
  readonly worstTriangle: number;
  readonly longestEdge: number;
  /** Gmsh 4.1 ASCII `.msh` text. The library's is borrowed from the handle here; koffi copies it out, so this string is yours. No unlicensed notice -- `Node.femMesh` gave it. */
  mshText(): string;
  saveMsh(path: string): void;
}
