/// <reference types="node" />
/** The cadaclysm_blacksmith C ABI for Node.js. See cadaclysm_blacksmith.js for the semantics. */
import type { Node, Scene } from './cadaclysm.js';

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

/** One PMI item on a solid, from `Solid.pmi()`: the reader's `Pmi` fields but for the node
 *  (a target is `[element, index, side]`) and with no polylines. */
export class Pmi {
  private constructor();
  readonly index: number;
  readonly kind: 'datum' | 'datum_target' | 'dimension' | 'tolerance' | 'note' | 'surface_finish' | 'graphical';
  readonly type: string; readonly name: string; readonly label: string; readonly text: string; readonly callout: string;
  readonly value: number | null; readonly lower: number | null; readonly upper: number | null;
  readonly fit: string;
  readonly modifiers: string[];
  readonly datums: [string, string[]][];
  readonly targets: ['face' | 'edge' | 'body', number, number][];
  readonly polylines: [number, number, number][][];
  /** A per-unit tolerance's unit (`Solid.withPmiUnit`); null for a zone over the whole feature. */
  readonly unitSize: number | null;
  /** A rectangular unit area's second side; null otherwise. */
  readonly unitSecondSize: number | null;
  /** `''` per unit length (or no unit), else the unit area's shape. */
  readonly unitArea: '' | 'square' | 'rectangular' | 'circular';
}
/** One saved view on a solid, from `Solid.pmiViews()`: the reader's `PmiView` fields, in the
 *  solid's own frame and units, its `items` indices into `Solid.pmi()`. */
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
  /** Section planes: the model is shown only behind every one, on the side each normal points away from. */
  readonly clipPlanes: { point: [number, number, number]; normal: [number, number, number] }[];
  /** Indices into `Solid.pmi()` of the items the view shows, ascending. */
  readonly items: number[];
}
/** What `Solid.withPmiView` takes beside the name and the camera's eye, direction and up. */
export interface PmiViewOptions {
  perspective?: boolean;
  viewPlaneDistance?: number;
  windowWidth?: number;
  windowHeight?: number;
  frontClip?: number | null;
  backClip?: number | null;
  clipPlanes?: Iterable<[Iterable<number>, Iterable<number>] | { point: Iterable<number>; normal: Iterable<number> }>;
  items?: Iterable<number>;
}
import type { ShowOptions, Camera } from './cadaclysm_view.js';

export class BuildError extends Error {
  constructor(message: string, ids?: number[]);
  /** The sketch ids a `Sketch` refusal names; empty for every other refusal. */
  ids: number[];
}

/** What `Solid.silhouetteBeziers` answers: `points` twelve numbers a curve, `weights` four. */
export interface SilhouetteCurves { points: Float64Array; weights: Float64Array; count: number }
export const NONE: number;
export const UNITS: { readonly m: 0; readonly mm: 1; readonly in: 2 };
export type Unit = keyof typeof UNITS;

/** front back left right top bottom iso, `[azimuth, elevation]` radians each. */
export type SvgViewName = 'front' | 'back' | 'left' | 'right' | 'top' | 'bottom' | 'iso';
export declare const SvgView: Readonly<Record<SvgViewName, readonly [number, number]>>;

/** How an SVG drawing is made -- see `svgOptionsDefaults` for the defaults every field falls back to. No scene here, so `up` defaults to 'z': a solid carries no convention of its own. */
export interface SvgOptions {
  /** Fills `azimuth`/`elevation` unless they are set directly. Default 'iso'. */
  view?: SvgViewName;
  /** Radians about the up axis from +X, overriding `view`'s. -pi/2 looks from -Y, the front. */
  azimuth?: number | null;
  /** Radians above the horizon, overriding `view`'s. */
  elevation?: number | null;
  /** 'y' or 'z'; default 'z'. */
  up?: 'y' | 'z' | null;
  /** Vertical field of view in radians (1 to 179 degrees); 0 (the default) is orthographic. */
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
  /** A solid has no free curves of its own; ignored. Default false. */
  curves?: boolean;
  /** A solid has no isocurves of its own; ignored. Default false. */
  isocurves?: boolean;
  /** Straight segments within `tolerance` instead of fitted Béziers. Default false. */
  polylines?: boolean;
  /**
   * Also draw where each solid's surfaces turn away from the eye -- the
   * outline a sphere has no edge for. Default true: a sphere's and a torus's
   * only curves are their seams, which are not edges of the body and are
   * never drawn, so without it those two draw a blank page. A line set in its
   * own right, so `silhouettes` with `edges: false` draws the outline alone.
   */
  silhouettes?: boolean;
  /**
   * Hidden lines: null (the default) draws every line; `'removed'` draws only what is seen of
   * each solid, the solids hiding one another; `'dashed'` adds the hidden lines, dashed, in a
   * `solid-<i>-hidden` group.
   */
  hidden?: 'removed' | 'dashed' | null;
}
/** `SvgOptions`'s own defaults, as `cadaclysm_blacksmith_svg_options_init` fills them. */
export function svgOptionsDefaults(): SvgOptions;

/** A `Frame`, twelve numbers (origin, x, y, z) or four triples. */
export type FrameLike = Frame | ArrayLike<number> | [ArrayLike<number>, ArrayLike<number>, ArrayLike<number>, ArrayLike<number>];
/** Six numbers (point, direction) or two triples. */
export type AxisLine = ArrayLike<number> | [ArrayLike<number>, ArrayLike<number>];
export type Point2 = [number, number] | ArrayLike<number>;
export type Point3 = [number, number, number] | ArrayLike<number>;
export type Progress = (phase: string, done: number, total: number) => void;
/**
 * What a call that hears progress takes in its `progress` slot besides the callback itself.
 * `signal`: aborting it cancels the call, which throws (or rejects with) a `DOMException` named
 * `AbortError`, `cause` the signal's `reason`; one already aborted throws before the call. A
 * synchronous call runs on this thread, so in-process the abort can only come from `progress`
 * itself; the `*Async` twins and the kernel in a worker are cancelled from this thread while they
 * run. `cancel`: a `Cancel` to arm instead of a fresh token. `timeout`: seconds, the call cancelled
 * once they pass -- in the web build (the wasm) at its next progress report, not between them.
 */
export interface CallOptions {
  progress?: Progress | null;
  signal?: AbortSignal | null;
  cancel?: Cancel | null;
  timeout?: number | null;
}
/** Only the cancelling half of `CallOptions`, for the calls that hear no progress. */
export type CancelOptions = Omit<CallOptions, 'progress'>;
/**
 * A kernel cancel token: pass it as `{ cancel }`, `trigger()` it from anywhere (a progress
 * callback, a timer, another thread). Sticky: make a new one per call. `timeout` in seconds: in
 * the web build (the wasm has no clock) the deadline is checked at each progress report of the
 * call it is armed for, and before and after it, so it takes effect at the next progress report,
 * not between them.
 */
export class Cancel {
  constructor(timeout?: number);
  trigger(): void;
  readonly triggered: boolean;
  readonly closed: boolean;
  close(): void;
  [Symbol.dispose](): void;
}
/** A document evaluation's progress: the id of the node being built, then as `Progress`. */
export type DocumentProgress = (node: string, phase: string, done: number, total: number) => void;

export function libraryPath(): string;
/** Which library this is: `'full'` or `'kernel'`; `'kernel'` for the separate `cadaclysm_blacksmith`, `'wasm'` in the browser. */
export function flavour(): string;
/** The features the library was built with, comma-separated; `''` for the separate `cadaclysm_blacksmith` and in the browser. */
export function features(): string;
/**
 * `schemas/ap203.exp`, found by walking up from this file.
 *
 * The `ap203.exp` file this finds is no longer needed: the kernel writes against its
 * built-in AP203 when no schema is given. This function stays for compatibility and the
 * parity gates; nothing here calls it to write STEP any more.
 */
export function defaultSchema(): string;
export function version(): string;
export function buildDate(): string;
/** The library's build: the commit and branch it was built from (`"unknown"` built from no checkout), when, its version and build date. */
export function build(): { branch: string; commit: string; date: string; time: string; version: string };
export function license(textOrPath: string): void;
export function licenseInfo(): string;
export function licenseNoticeCount(): number;
/**
 * Set a kernel option, by its name, for the whole process from the next call on:
 * `boolean.mesh_budget`, `boolean.finest_tolerance`, `profile_boolean.point_budget`,
 * `measure.default_accuracy`, `step.validation_properties`, `step.validation_accuracy`,
 * `tolerance.relative`, `tolerance.angular`, `intersect.free_form_exact`, `boolean.free_form_exact`, `boolean.fuzzy_value` or `document.nested_budget`.
 * Throws `BuildError` -- and changes nothing -- for a name that
 * is not an option or a value it does not take. The step pair stamps a written STEP part file
 * with each body's measured area, volume and centroid, there for the kernel that reads the
 * file to check the transfer against; off by default, since it measures every body in the
 * file at `step.validation_accuracy` (1e-5).
 * `intersect.free_form_exact` (0 or 1, default 0) makes Solid.intersect's exact route take
 * free-form faces too (NURBS, extrusion, revolution and sum faces, held exactly) rather
 * than send them to the mesh route; off by default, since an exact answer there costs
 * several times the mesh route's.
 * `boolean.free_form_exact` (0 or 1, default 0) does the same for join, cut, common and split:
 * their exact route takes free-form faces too, and where it cannot certify a step it
 * refuses and the mesh route answers, as with it off; off by default, since the attempt
 * costs time on a free-form body.
 * `boolean.fuzzy_value` (a length, default 0: off) is OpenCascade's fuzzy value: join, cut, common and
 * section work at the larger of their tolerance and it, so faces, edges and vertices
 * within it of one another are taken as one.
 * `document.nested_budget` (a whole number of evaluations, default 100000, or infinity for no limit)
 * caps the nested evaluations one evaluation of a blacksmith document runs: component
 * instances, derives and jig instances at any depth. Past it the instance that would run
 * one more fails in words, naming the instances it sits in, and the document stays open.
 */
export function setOption(name: string, value: number): void;
/** A kernel option's value, by its name: what `setOption` last set, else its default. Throws `BuildError` for a name that is not an option. */
export function option(name: string): number;
/** Set how many threads the kernel may work on, for the whole process: 0 (or null) for every core (the default), 1 for the calling thread only, `n` for at most `n`. A running call keeps the count it started with; the answers are the same on any count. Accepted in the browser, where every call runs on one thread. Throws `RangeError` for a negative count. */
export function setThreadCount(count?: number | null): void;
/** How many threads the kernel may work on now: the count `setThreadCount` set, or every core where it set none. Always 1 in the browser. */
export function threadCount(): number;
/** One unit word `Units.list()` gives: `si` how many of its quantity's SI unit (metres, radians, kilograms, seconds, newtons, pascals, joules, watts) one is. */
export interface UnitInfo { name: string; quantity: string; si: number }
/**
 * Unit conversion, unit expressions and formatting, with no document: the parser `Document.eval`
 * reads `3 in` with, on its own. A unit text is unit words -- lengths `mm cm m in ft um km yd`, angles
 * `deg rad`, masses `mg g kg t lb oz`, times `ms s min h`, forces `N kN lbf`, pressures `Pa kPa MPa GPa
 * bar psi`, energies `J kJ`, powers `W kW` -- each with an optional integer power, joined by `*` or `/`,
 * brackets grouping (`'mm^2'`, `'kg/m^3'`, `'mm/(s*s)'`). Failures throw `BuildError`.
 */
export class Units {
  /** `value` in `from` as a number in `to` (`convert(1, 'in', 'mm')` is 25.4); throws (`convert: ...`) for an unknown unit or two dimensions. */
  static convert(value: number, from: string, to: string): number;
  /** A unit expression with no names (`'1 in + 3 mm'`) as a number in `unit`; a bare number is in `unit` already. Throws (`evaluate: ...`). */
  static evaluate(text: string, unit: string): number;
  /** `value` (in `unit`) with `precision` decimals (default 3) and the unit: `'12.700 mm'`; a negative precision: the shortest text that reads back. */
  static format(value: number, unit: string, precision?: number): string;
  /** The unit words, `[{name: 'mm', quantity: 'length', si: 0.001}, ...]`: lengths and angles first, then masses, times, forces, pressures, energies, powers. */
  static list(): UnitInfo[];
  /** `unit` written plainly, each word once with its power (`'mm*mm/s'` is `'mm^2/s'`), `'1'` where nothing is left; throws (`simplify: ...`). */
  static simplify(unit: string): string;
  /** A `Quantity` read from `text`: a number then a unit keeps that unit simplified (`'3 N*m/m'` is `3 N`), another expression comes back in base units (`'1 in + 3 mm'` is `28.4 mm`); throws (`parse: ...`). */
  static parse(text: string): Quantity;
}
/** A number with its unit (FeatureScript's `ValueWithUnits`); `add`/`sub` keep this unit, `mul`/`div` combine the units, a plain number scales. Frozen. */
export class Quantity {
  constructor(value: number, unit?: string);
  readonly value: number;
  /** The unit, simplified (`Units.simplify`). */
  readonly unit: string;
  /** This quantity in `unit`; throws (`convert: ...`) across dimensions. */
  to(unit: string): Quantity;
  /** The number this quantity is in `unit`. */
  inUnit(unit: string): number;
  /** Whether `other`, converted to this unit, is within `tolerance` (1e-9 by default) of this value. */
  closeTo(other: Quantity | number, tolerance?: number): boolean;
  /** `Units.format` with this value and unit (the shortest text by default). */
  format(precision?: number): string;
  add(other: Quantity | number): Quantity;
  sub(other: Quantity | number): Quantity;
  mul(other: Quantity | number): Quantity;
  div(other: Quantity | number): Quantity;
  neg(): Quantity;
  /** Whether `other` is a `Quantity` of the same value and unit text. */
  equals(other: unknown): boolean;
  /** `12.5 mm`. */
  toString(): string;
}
/** A part property's value: text, a number, or a date (read back as a `Date` at UTC midnight; given as a `Date` or `{date: 'YYYY-MM-DD'}`). */
export type PropertyValue = string | number | Date;
/** What `withProperty` / `setProperty` take: a `PropertyValue` or `{date: 'YYYY-MM-DD'}`. */
export type PropertyInput = PropertyValue | { date: string };
/** A physical material: density in kg/m^3, the moduli in Pa, the expansion in 1/K; null where unknown. */
export interface Material {
  name: string; density: number; youngs_modulus: number | null; poisson_ratio: number | null;
  yield_strength: number | null; thermal_expansion: number | null;
}
/** Every physical material: the built-in table less any a user one shadows, then the user materials in definition order. */
export function materials(): Material[];

/** One feature-tree item: a node (`id`, `kind`) or a folder (`folder`, `collapsed`, `entries`); `suppressed` on both. */
export type FeatureTreeItem =
  | { id: string; kind: string; suppressed: boolean }
  | { folder: string; collapsed: boolean; suppressed: boolean; entries: FeatureTreeItem[] };
/** The physical material `name` (any case; `steel`, `aluminium`, ... name a representative built-in). Throws `BuildError` (`material: ...`) for an unknown name. */
export function material(name: string): Material;
/** Define (or redefine) a user material, process-wide (`density` kg/m^3). Throws `BuildError` (`define_material: ...`) for a figure out of range. */
export function defineMaterial(name: string, density: number, options?: { youngsModulus?: number | null; poissonRatio?: number | null; yieldStrength?: number | null; thermalExpansion?: number | null }): void;
/** Remove the user material `name`; whether there was one. */
export function forgetMaterial(name: string): boolean;
/** One row of `Assembly.bom`: `kind` `part` or `assembly`; a mass null where unknown (a line in `notes`). */
export interface BomRow {
  item: string; level: number; quantity: number; kind: string;
  properties: { [key: string]: string | number | { date: string } }; unit_mass: number | null; total_mass: number | null;
}
/** `Assembly.bom`'s answer. */
export interface Bom { mode: string; columns: string[]; rows: BomRow[]; notes: string[] }
/** What a solid declares about its own precision: `absolute`, a length, and `angular`, radians -- null where nothing declared it. */
export interface Tolerances { readonly absolute: number | null; readonly angular: number | null }
/** The tolerance a verb given a null (or 0) `tolerance` works at over `solids` (0 for none). */
export function effectiveTolerance(...solids: Solid[]): number;
/** The angle at `vertex` between the arms to `a` and to `b`, in radians 0 to pi. Throws `BuildError` (`angle_points: ...`) for an arm of no length. */
export function angle(a: Point3, vertex: Point3, b: Point3): number;

export class Profile {
  private constructor();
  static rect(w: number, h: number): Profile;
  static circle(r: number): Profile;
  /** The section table's `designation` (see `sectionNames`) as an exact profile centred on its box, `h` along y; throws `section_profile: ...`. */
  static section(designation: string): Profile;
  /** A section of `kind` from its dimensions, laid out as `section`'s (a radius 0: the kind's own); throws `section_custom: ...`. */
  static sectionCustom(kind: SectionKind, h: number, b: number, t: number, tf?: number, r1?: number, r2?: number): Profile;
  static slot(centre: Point2, length: number, r: number): Profile;
  /** Fusion's coil section, drawn as `Solid.coil` reads a profile (x from the axis, y along it): `size` a circle's diameter or the side of the square or equilateral triangle (pointing out or in), placed inside, on or outside the coil's `diameter`; throws `profile_coil_section: ...`. */
  static coilSection(kind: CoilSection, size: number, diameter: number, placement?: CoilPlacement): Profile;
  static polygon(points: Point2[]): Profile;
  static regularPolygon(centre: Point2, radius: number, sides: number, angle?: number): Profile;
  /**
   * A regular polygon of `sides` sides (at least 3) whose sides touch the circle of `radius` about
   * `centre` (the polygon across flats): its corners on the circle of `radius / cos(pi / sides)`,
   * on the same rays as `regularPolygon`'s for the same `angle`. `sides` a whole number from 0 to 4294967295.
   */
  static circumscribedPolygon(centre: Point2, radius: number, sides: number, angle?: number): Profile;
  static star(centre: Point2, outer: number, inner: number, points: number, angle?: number): Profile;
  static spline(points: Point2[], degree?: number, weights?: ArrayLike<number> | null, closed?: boolean): Profile;
  /** The planar curve of `degree` (1 to 7) through `points` in order (OCCT's Geom2dAPI_Interpolate): closed and periodic, or open with optional end tangents. */
  static through(points: Point2[], degree?: number, closed?: boolean, startTangent?: Point2 | null, endTangent?: Point2 | null): Profile;
  /** A planar curve of `degree` within `tolerance` of every point, through the first and the last (OCCT's Geom2dAPI_PointsToBSpline), and the largest distance from a point to it. */
  static fit(points: Point2[], degree?: number, tolerance?: number): [Profile, number];
  /** The planar curve of the formulas `x(t)`, `y(t)` (text, angles in radians) as a one-segment profile, closed where its ends meet, and the fit's largest deviation from the formulas. */
  static equation(x: string, y?: string, options?: EquationOptions): [Profile, number];
  static path(start: Point2): Path;
  static parabola(vertex: Point2, axis: Point2, focal: number, from: number, to: number): Path;
  static chain(pieces: Iterable<Profile>, tolerance?: number | null): Profile;
  /** A polyline through `points` (at least two), open, or `closed` with a side back to the first. */
  static polyline(points: Point2[], closed?: boolean): Profile;
  /** The arc of radius `r` about `centre` from angle `a0` counter-clockwise to `a1` (radians); equal angles are the whole circle. */
  static arc(centre: Point2, r: number, a0: number, a1: number): Profile;
  /** The arc from `start` through `through` to `end`; throws when the three are in a line. */
  static arcThrough(start: Point2, through: Point2, end: Point2): Profile;
  /** The ellipse about `centre` with semi-axes `rx` along x and `ry` along y, closed. */
  static ellipse(centre: Point2, rx: number, ry: number): Profile;
  /** An involute spur gear of `teeth` teeth of `module`, tooth 0 centred on +x; each option undefined or null is the library's default. Throws `BuildError` for fewer than 4 teeth, a module not positive, a pressure angle outside (0, pi/4), a pointed tooth or a root fillet that does not fit. */
  static gearInvolute(module: number, teeth: number, options?: GearInvoluteOptions): GearProfile;
  /** A cycloidal clock wheel of `teeth` teeth of `module` driving a pinion of `pinionLeaves`, tooth 0 centred on +x; each option undefined or null is the library's default. */
  static gearWheelCycloidal(module: number, teeth: number, pinionLeaves: number, options?: GearWheelCycloidalOptions): GearProfile;
  /** A cycloidal clock pinion of `leaves` leaves of `module` driven by a wheel of `wheelTeeth`, leaf 0 centred on +x; each option undefined or null is the library's default, `tip` `'round'`. */
  static gearPinionCycloidal(module: number, leaves: number, wheelTeeth: number, options?: GearPinionCycloidalOptions): GearProfile;
  /** Rational cubic Béziers end to end (sixteen numbers each, `x y z w` per control point) as one open profile; `recognise` turns straight ones into lines and circular ones into arcs. */
  static fromBeziers(beziers: ArrayLike<number>, recognise?: boolean): Profile;
  /** This profile as rational cubic Béziers, sixteen numbers each, on the sketch plane or carried onto `frame` (twelve numbers). */
  beziers(frame?: ArrayLike<number> | null): Float64Array;
  /** Each Bezier `beziers()` hands back, its segment within the profile (an arc split into several Beziers repeats its index). */
  bezierSegments(): Uint32Array;
  /** A profile from piece definitions in `curve.polycurve`'s `pieces` grammar (objects or their JSON text), chained and joined within `tolerance`; closed where the ends meet or `closed` asks. */
  static fromPieces(pieces: string | Iterable<Record<string, unknown>>, closed?: boolean, tolerance?: number | null): Profile;
  /** The outline as piece definitions, one per segment: lines, arcs through their middle, cubic `spline` pieces for the rest. */
  piecesJson(): Array<Record<string, any>>;
  /** A sketch fillet between two open profiles meeting at an end (lines, arcs or splines): both cut back to the tangent points, and the arc. */
  static filletCorner(a: Profile, b: Profile, radius: number, tolerance?: number | null): { a: Array<Record<string, any>>; b: Array<Record<string, any>>; arc: Record<string, any> };
  /** The exact box `[minX, minY, maxX, maxY]` in the sketch, from the curves' own extremes. */
  bounds(): [number, number, number, number];
  /** This profile walked the other way; twice is the profile. */
  reversed(): Profile;
  /** The closed loops among `pieces`: each the pieces' indices in the order it runs. */
  static loops(pieces: Iterable<Profile>, tolerance?: number | null): number[][];
  /** The order `chain` takes `pieces` in: per piece its index and whether it was turned round. */
  static chainOrder(pieces: Iterable<Profile>, tolerance?: number | null): Array<[number, boolean]>;
  static fromLoops(loops: Iterable<Profile>): Profile;
  closeLoop(): Profile;
  /** This curve cut where the cutters cross it -- the sketch trim's pieces, in order along the curve. */
  pieces(cutters: Iterable<Profile>, tolerance?: number | null): Profile[];
  /** This curve with piece `piece` of `pieces` taken away: what is left, as open profiles. */
  trim(cutters: Iterable<Profile>, piece: number, tolerance?: number | null): Profile[];
  withHole(hole: Profile): Profile;
  /** The perimeter of the outer loop -- holes are not counted -- measured to the relative `accuracy` (0: the default). */
  length(accuracy?: number): Length;
  /** The region's area properties in the profile's own plane (holes subtracted whatever their winding); `accuracy` (relative, in (0, 1)) undefined or null is 1e-9. Fusion's `Profile.areaProperties`. */
  areaProperties(accuracy?: number | null): AreaProperties;
  /** The medial axis of this closed region, holes allowed (OCCT's BRepMAT2d), as branches between junctions and ends, each point with its distance to the boundary. */
  medialAxis(tolerance?: number | null): MedialBranch[];
  /** The point `s` along the outer loop from its start; `segment` is the side. */
  pointAtLength(s: number, accuracy?: number): At;
  /** The outer loop in `n` (1 to 1,000,000) pieces of equal arc length: `n` samples (a profile's outer loop is closed). */
  divideByCount(n: number, accuracy?: number): At[];
  /** The outer loop every `step` of arc length; the short last piece is kept. */
  divideByLength(step: number, accuracy?: number): At[];
  /** The outline, then each hole, as x, y, z runs at z = 0 within `tolerance` (0.05 by default). */
  polylines(tolerance?: number | null): Float32Array[];
  /** Every free-form side as lines and arcs within `tolerance` (0.01 by default). */
  toArcs(tolerance?: number | null): Profile;
  /** Grown by `distance` (shrunk where negative), as zero or more line-and-arc profiles; `corner` styles the corners where the moved sides part ('round' by default). */
  offset(distance: number, tolerance?: number | null, corner?: OffsetCorner): Profile[];
  /** Read as an open chain and offset: `end` 'none' one-sided (to the right of travel for a positive distance), 'flat' / 'round' the capped outline both sides at `|distance|`. */
  offsetOpen(distance: number, tolerance?: number | null, corner?: OffsetCorner, end?: OffsetEnd): Profile[];
  hits(other: Profile, tolerance?: number | null): Hit[];
  common(other: Profile, tolerance?: number | null): Profile[];
  /** The region this profile or `other` covers, exact (Rhino's `CreateBooleanUnion`). */
  union(other: Profile, tolerance?: number | null): Profile[];
  /** The region of this profile that `other` does not cover, exact. */
  difference(other: Profile, tolerance?: number | null): Profile[];
  /** Every region the closed `profiles` split the plane into, each once (Rhino's `CreateBooleanRegions`). */
  static regions(profiles: Iterable<Profile>, tolerance?: number | null): Profile[];
  /** The segments a pattern hatch draws (OCCT's Hatch_Hatcher): `pattern` ('ANSI31' by default, 'ANSI37', 'ANSI32' / 'STEEL') turned `angle` radians, spacing times `scale`; each `[[x0, y0], [x1, y1]]`. Throws `profile_hatch_lines: ...`. */
  hatchLines(pattern?: string, angle?: number, scale?: number): [[number, number], [number, number]][];
  /** This profile hatched as a value (Rhino's Hatch.Create): `pattern` a built-in ('SOLID', 'ANSI31', 'ANSI37', 'ANSI32' / 'STEEL') or, with `pat` (`.pat` text), the pattern of that name in it, turned `angle` radians, spacing times `scale`, on `frame` (null: world XY). Throws `hatch_new: ...`. */
  hatch(pattern?: string, angle?: number, scale?: number, pat?: string | null, frame?: FrameLike | null): Hatch;
  /** Where `point` lies against this closed profile: 'on' within `tolerance` of a loop, else 'inside' or 'outside' (even-odd). */
  contains(point: Point2, tolerance?: number | null): ProfileContainment;
  /** How this closed profile's region stands to `other`'s (Rhino's `PlanarClosedCurveRelationship`, touching and overlapping told apart). */
  relationship(other: Profile, tolerance?: number | null): ProfileRelation;
  /** The largest and smallest distance between the two outlines, both ways round (Rhino's `GetDistancesBetweenCurves`). */
  deviation(other: Profile, tolerance?: number | null): Deviation;
  /** Runs of straight segments simplified by Douglas-Peucker within `tolerance` (Rhino's `Polyline.ReduceSegments`). */
  reduceSegments(tolerance?: number | null, open?: boolean): Profile;
  /** Neighbouring segments that are one curve made one: lines turning less than `angleTolerance`, arcs on one circle. */
  mergeColinear(angleTolerance?: number, open?: boolean, includeSeam?: boolean): Profile;
  /** The outer loop cut into open pieces where the travel turns by more than `angle` radians. */
  breakAtKinks(angle: number, open?: boolean): Profile[];
  /** Whether this closed profile is convex; `strict` also refuses a joint between two lines that does not turn. */
  isConvex(strict?: boolean): boolean;
  /** This open chain closed by moving its end onto its start within `tolerance` (Rhino's `MakeClosed`). */
  makeClosed(tolerance?: number | null): Profile;
  /** This closed profile with its outer loop restarted at its point nearest `point` (Rhino's `ChangeClosedCurveSeam`). */
  withSeam(point: Point2): Profile;
  static text(text: string, size?: number, font?: string, halign?: 'left' | 'center' | 'right', valign?: 'baseline' | 'bottom' | 'center' | 'top', spacing?: number, direction?: 'ltr' | 'rtl', fontBytes?: Uint8Array | ArrayBuffer | null): Profile[];
  translate(dx: number, dy: number): Profile;
  /** This outline turned `radians` (counter-clockwise) about `centre`. */
  rotate(centre: Point2, radians: number): Profile;
  /** This outline scaled by `sx`, `sy` about `centre`; an arc becomes exact conics where the two differ, a zero factor throws. */
  scale(centre: Point2, sx: number, sy: number): Profile;
  /** This outline reflected across the line through `point` along `direction`. */
  mirror(point: Point2, direction: Point2): Profile;
  /** This outline under the 2D affine map `m`, six numbers row-major: `x' = m0 x + m1 y + m2`, `y' = m3 x + m4 y + m5`. */
  transform2d(m: ArrayLike<number>): Profile;
  /** This outline coloured -- '#rgb', '#rrggbb', a CSS colour name or [r, g, b] in 0..1: how it is drawn.
   *  The verbs that make a profile from one carry it; a solid made from it takes nothing. */
  coloured(colour: string | Iterable<number>): Profile;
  readonly colour: [number, number, number] | null;
  /** This profile as a `Document`'s `profile.path` node holds it, parsed: `{start, segments, holes, colour}`, its exact segments never flattened. What `Document.addProfile` puts in a document. */
  documentPath(): { [key: string]: any };
  /** Corners rounded by `radius` -- between lines, arcs and splines alike, each cut back and an exact tangent arc put between; a corner the two run straight on through is no corner (a picked one throws). */
  round(radius: number, corners?: Iterable<number> | null, open?: boolean): Profile;
  /** This profile's own loops as SVG text, from directly above by default (`view: 'top'`) -- a sketch lies in z = 0, so its own plane already is the page. */
  svgText(options?: SvgOptions): string;
  svgAsync(options?: SvgOptions): Promise<string>;
  /** `svgText` written to `path` by the library itself. */
  svg(path: string, options?: SvgOptions): void;
}
export class Path {
  constructor(start: Point2);
  lineTo(x: number, y: number): this;
  arcTo(x: number, y: number, centre: Point2, ccw?: boolean): this;
  bezierTo(c1: Point2, c2: Point2, to: Point2): this;
  conicTo(x: number, y: number, control: Point2, weight: number): Path;
  parabolaTo(x: number, y: number, control: Point2): Path;
  hyperbolaTo(x: number, y: number, control: Point2, weight: number): Path;
  parabolaByVertex(x: number, y: number, vertex: Point2): Path;
  parabolaByFocus(x: number, y: number, focus: Point2): Path;
  nurbsTo(control: Point2[], knots: ArrayLike<number>, degree: number, weights?: ArrayLike<number> | null): this;
  end(): Profile;
  endOpen(): Profile;
}
export class SweepPath {
  constructor(at: Point3);
  static at(point: Point3): SweepPath;
  static along(curve: Profile, frame: FrameLike, tolerance?: number | null, open?: boolean): SweepPath;
  /** The path a `CompositeCurve` runs along: lines, exact arcs, and 3D biarcs within `tolerance` (null: the chain's). */
  static alongComposite(chain: CompositeCurve, tolerance?: number | null): SweepPath;
  lineTo(point: Point3): this;
  arc(centre: Point3, axis: Point3, angle: number): this;
  close(): void;
  [Symbol.dispose](): void;
}

/** A plane read as a height over the sketch plane: `at + grad . (x, y)`. */
/** An origin and three unit, square, right-handed axes; iterates as twelve numbers, so it goes wherever a frame does. */
export class Frame implements Iterable<number> {
  constructor(origin: Point3, x: Point3, y: Point3, z: Point3);
  static of(frame: FrameLike): Frame;
  /** The plane midway between the planes of `a` and `b`. */
  static midplane(a: FrameLike, b: FrameLike): Frame;
  /** The plane through three points: origin `p`, x towards `q`, z the normal they turn about counter-clockwise. */
  static through(p: Point3, q: Point3, r: Point3): Frame;
  static xy(origin?: Point3): Frame;
  static xz(origin?: Point3): Frame;
  static yz(origin?: Point3): Frame;
  static at(origin: Point3, normal: Point3, x?: Point3 | null): Frame;
  /** The line the planes of `a` and `b` meet on: its point nearest the world origin, its unit direction `a.z x b.z`. Throws `BuildError` (`axis_of_planes: ...`) for parallel planes. */
  static axisOfPlanes(a: FrameLike, b: FrameLike): Ray;
  /** The point the planes of `a`, `b` and `c` share. Throws `BuildError` (`point_three_planes: ...`) for planes that meet in no single point. */
  static pointThreePlanes(a: FrameLike, b: FrameLike, c: FrameLike): number[];
  readonly origin: number[];
  readonly x: number[];
  readonly y: number[];
  readonly z: number[];
  translate(dx: number, dy: number, dz: number): Frame;
  offset(distance: number): Frame;
  /** The same plane facing the other way: x and y swapped, z reversed. */
  flip(): Frame;
  /** This frame turned `radians` about `axis` through its origin. */
  rotate(radians: number, axis: Point3): Frame;
  /** `p` in this frame's coordinates. */
  toLocal(p: Point3): number[];
  /** `p` dropped onto the plane along z. */
  closestPoint(p: Point3): number[];
  /** How far `p` sits above the plane, along z (negative below). */
  distanceTo(p: Point3): number;
  /** The least-squares plane through `points`, and the largest distance any point sits off it. */
  static fit(points: Iterable<Point3>): { frame: Frame; deviation: number };
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** Sixteen numbers row-major, or four rows of four. */
export type MatrixLike = ArrayLike<number> | [ArrayLike<number>, ArrayLike<number>, ArrayLike<number>, ArrayLike<number>];
/** `Solid.convertToNurbs`'s level. */
export type NurbsLevel = 'procedural' | 'analytic' | 'all';

/** An affine map of space: 16 numbers, row-major, the bottom row `0 0 0 1`. Immutable; `a.compose(b)` is `a` after `b`. */
export class Transform implements Iterable<number> {
  constructor(rows?: MatrixLike);
  static fromRows(rows: MatrixLike): Transform;
  static identity(): Transform;
  static translation(v: Point3): Transform;
  static rotation(point: Point3, direction: Point3, radians: number): Transform;
  static mirror(plane: FrameLike): Transform;
  static scale(centre: Point3, k: number): Transform;
  static scaleXyz(frame: FrameLike, sx: number, sy: number, sz: number): Transform;
  static shear(plane: FrameLike, direction: Point3, factor: number): Transform;
  static planeToPlane(a: FrameLike, b: FrameLike): Transform;
  static changeBasis(from: FrameLike, to: FrameLike): Transform;
  static planarProjection(plane: FrameLike): Transform;
  static projectAlong(plane: FrameLike, direction: Point3): Transform;
  /** The 16 numbers, row-major (a copy). */
  readonly rows: number[];
  point(p: Point3): [number, number, number];
  /** This map after `other`. */
  compose(other: Transform): Transform;
  inverse(): Transform;
  isRigid(tolerance?: number): boolean;
  /** The scale `k`, or null for a map that is not a similarity. */
  isSimilarity(tolerance?: number): number | null;
  decomposeRigid(tolerance?: number): { translation: number[]; orthogonal: Transform } | null;
  decomposeSimilarity(tolerance?: number): { translation: number[]; orthogonal: Transform; k: number } | null;
  /** The polar split: the linear part is `rotation · axes · diag(stretch) · axesᵀ`; null for a singular map. */
  decomposeAffine(): { translation: number[]; rotation: Transform; axes: Transform; stretch: number[] } | null;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** A rotation as `w + xi + yj + zk`. Immutable; `a.multiply(b)` turns by `b`, then `a`. */
export class Quaternion implements Iterable<number> {
  constructor(w?: number, x?: number, y?: number, z?: number);
  static fromAxisAngle(direction: Point3, radians: number): Quaternion;
  static fromTransform(t: Transform | MatrixLike): Quaternion;
  static slerp(a: Quaternion, b: Quaternion, s: number): Quaternion;
  toTransform(centre?: Point3): Transform;
  readonly w: number;
  readonly x: number;
  readonly y: number;
  readonly z: number;
  readonly length: number;
  /** The turn, in `[0, 2π]`. */
  readonly angle: number;
  /** The turn's axis, null for the identity. */
  readonly axis: [number, number, number] | null;
  conjugate(): Quaternion;
  normalize(): Quaternion;
  multiply(o: Quaternion): Quaternion;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** An `Interval`, or two numbers. */
export type IntervalLike = Interval | ArrayLike<number> | Iterable<number>;
/** A parameter range `t0..t1`, in either order: the set operations answer increasing. Immutable; iterates as `[t0, t1]`. */
export class Interval implements Iterable<number> {
  constructor(t0: number, t1: number);
  /** An `Interval`, or two numbers, as an `Interval`. */
  static of(value: IntervalLike): Interval;
  readonly t0: number;
  readonly t1: number;
  /** `t1 - t0`: negative for a decreasing interval. */
  readonly length: number;
  readonly mid: number;
  readonly min: number;
  readonly max: number;
  readonly isIncreasing: boolean;
  readonly isSingleton: boolean;
  swap(): Interval;
  grown(t: number): Interval;
  union(o: IntervalLike): Interval;
  /** The increasing overlap; null where the two are apart. */
  intersect(o: IntervalLike): Interval | null;
  contains(t: number): boolean;
  parameterAt(s: number): number;
  /** Null for a singleton. */
  normalizedParameterAt(t: number): number | null;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** The closest point of a curve value; `unique` false where it is a fixed pick among equals. */
export class CurveFoot {
  constructor(t: number, point: number[], unique: boolean);
  readonly t: number;
  readonly point: number[];
  readonly unique: boolean;
}
/** The closest point of a surface value; `unique` false where it is a fixed pick among equals. */
export class SurfaceFoot {
  constructor(u: number, v: number, point: number[], unique: boolean);
  readonly u: number;
  readonly v: number;
  readonly point: number[];
  readonly unique: boolean;
}

/** What `Curve.value` gives. */
export type CurveValue = Line | Circle | Arc | Ellipse;

/** The segment from `start` to `end`; its parameter runs 0..1. Immutable, nothing to free. */
export class Line implements Iterable<number> {
  constructor(start: Point3, end: Point3);
  /** From the six numbers `values` gives, checked as the constructor checks. */
  static fromValues(values: ArrayLike<number>): Line;
  readonly start: number[];
  readonly end: number[];
  /** The canonical numbers (a copy). */
  readonly values: number[];
  pointAt(t: number): number[];
  tangentAt(t: number): number[];
  length(): number;
  closestPoint(p: Point3): CurveFoot;
  distanceTo(p: Point3): number;
  /** `[min, max]`. */
  bounds(): [number[], number[]];
  transform(t: Transform | MatrixLike): Line;
  /** The exact NURBS form. */
  toNurbs(): NurbsCurve;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** The circle of `radius` about the frame's origin in its x-y plane. Immutable, nothing to free. */
export class Circle implements Iterable<number> {
  constructor(frame: FrameLike, radius: number);
  static fromValues(values: ArrayLike<number>): Circle;
  static through(a: Point3, b: Point3, c: Point3): Circle;
  readonly frame: Frame;
  readonly radius: number;
  readonly values: number[];
  pointAt(t: number): number[];
  tangentAt(t: number): number[];
  length(): number;
  closestPoint(p: Point3): CurveFoot;
  distanceTo(p: Point3): number;
  bounds(): [number[], number[]];
  transform(t: Transform | MatrixLike): Circle;
  /** The exact NURBS form. */
  toNurbs(): NurbsCurve;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** The part of a circle over `angle`, increasing by at most a full turn. Immutable, nothing to free. */
export class Arc implements Iterable<number> {
  constructor(frame: FrameLike, radius: number, angle: IntervalLike);
  static fromValues(values: ArrayLike<number>): Arc;
  static through(a: Point3, b: Point3, c: Point3): Arc;
  static fromStartTangentEnd(a: Point3, tangent: Point3, c: Point3): Arc;
  readonly frame: Frame;
  readonly radius: number;
  readonly angle: Interval;
  readonly start: number[];
  readonly end: number[];
  readonly mid: number[];
  readonly values: number[];
  pointAt(t: number): number[];
  tangentAt(t: number): number[];
  length(): number;
  closestPoint(p: Point3): CurveFoot;
  distanceTo(p: Point3): number;
  bounds(): [number[], number[]];
  transform(t: Transform | MatrixLike): Arc;
  /** The exact NURBS form. */
  toNurbs(): NurbsCurve;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** The ellipse of radius `r1` along the frame's x and `r2` along its y. Immutable, nothing to free. */
export class Ellipse implements Iterable<number> {
  constructor(frame: FrameLike, r1: number, r2: number);
  static fromValues(values: ArrayLike<number>): Ellipse;
  static fromCircle(circle: Circle): Ellipse;
  readonly frame: Frame;
  readonly r1: number;
  readonly r2: number;
  readonly values: number[];
  pointAt(t: number): number[];
  tangentAt(t: number): number[];
  length(): number;
  closestPoint(p: Point3): CurveFoot;
  distanceTo(p: Point3): number;
  bounds(): [number[], number[]];
  transform(t: Transform | MatrixLike): Ellipse;
  /** The exact NURBS form. */
  toNurbs(): NurbsCurve;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** The sphere of `radius` about the frame's origin. Immutable, nothing to free. */
export class Sphere implements Iterable<number> {
  constructor(frame: FrameLike, radius: number);
  static fromValues(values: ArrayLike<number>): Sphere;
  readonly frame: Frame;
  readonly radius: number;
  readonly values: number[];
  pointAt(u: number, v: number): number[];
  normalAt(u: number, v: number): number[];
  closestPoint(p: Point3): SurfaceFoot;
  distanceTo(p: Point3): number;
  domain(): [Interval, Interval];
  toNurbsSheet(): Solid;
  contains(p: Point3, tolerance?: number): boolean;
  area(): number;
  volume(): number;
  toSolid(): Solid;
  bounds(): [number[], number[]];
  transform(t: Transform | MatrixLike): Sphere;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** The capped cylinder of `radius` about the frame's z over `height`. Immutable, nothing to free. */
export class Cylinder implements Iterable<number> {
  constructor(frame: FrameLike, radius: number, height: IntervalLike);
  static fromValues(values: ArrayLike<number>): Cylinder;
  readonly frame: Frame;
  readonly radius: number;
  readonly height: Interval;
  readonly values: number[];
  pointAt(u: number, v: number): number[];
  normalAt(u: number, v: number): number[];
  closestPoint(p: Point3): SurfaceFoot;
  distanceTo(p: Point3): number;
  domain(): [Interval, Interval];
  toNurbsSheet(): Solid;
  contains(p: Point3, tolerance?: number): boolean;
  area(): number;
  volume(): number;
  toSolid(): Solid;
  bounds(): [number[], number[]];
  transform(t: Transform | MatrixLike): Cylinder;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** The capped cone of base `radius`, its apex `height` up the frame's z. Immutable, nothing to free. */
export class Cone implements Iterable<number> {
  constructor(frame: FrameLike, radius: number, height: number);
  static fromValues(values: ArrayLike<number>): Cone;
  readonly frame: Frame;
  readonly radius: number;
  readonly height: number;
  readonly values: number[];
  pointAt(u: number, v: number): number[];
  normalAt(u: number, v: number): number[];
  closestPoint(p: Point3): SurfaceFoot;
  distanceTo(p: Point3): number;
  domain(): [Interval, Interval];
  toNurbsSheet(): Solid;
  contains(p: Point3, tolerance?: number): boolean;
  area(): number;
  volume(): number;
  toSolid(): Solid;
  bounds(): [number[], number[]];
  transform(t: Transform | MatrixLike): Cone;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** The torus of `major` radius about the frame's z and `minor` radius about that circle. Immutable, nothing to free. */
export class Torus implements Iterable<number> {
  constructor(frame: FrameLike, major: number, minor: number);
  static fromValues(values: ArrayLike<number>): Torus;
  readonly frame: Frame;
  readonly major: number;
  readonly minor: number;
  readonly values: number[];
  pointAt(u: number, v: number): number[];
  normalAt(u: number, v: number): number[];
  closestPoint(p: Point3): SurfaceFoot;
  distanceTo(p: Point3): number;
  domain(): [Interval, Interval];
  toNurbsSheet(): Solid;
  contains(p: Point3, tolerance?: number): boolean;
  area(): number;
  volume(): number;
  toSolid(): Solid;
  bounds(): [number[], number[]];
  transform(t: Transform | MatrixLike): Torus;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** The box over `x`, `y`, `z` along its frame's axes. Immutable, nothing to free. */
export class Cuboid implements Iterable<number> {
  constructor(frame: FrameLike, x: IntervalLike, y: IntervalLike, z: IntervalLike);
  static fromValues(values: ArrayLike<number>): Cuboid;
  static fromBounds(min: Point3, max: Point3): Cuboid;
  static around(frame: FrameLike, points: Iterable<Point3>): Cuboid;
  readonly frame: Frame;
  readonly x: Interval;
  readonly y: Interval;
  readonly z: Interval;
  readonly values: number[];
  /** The eight corners, the `z0` face then the `z1` face. */
  corners(): number[][];
  pointAt(sx: number, sy: number, sz: number): number[];
  closestPoint(p: Point3): number[];
  contains(p: Point3, tolerance?: number): boolean;
  area(): number;
  volume(): number;
  toSolid(): Solid;
  bounds(): [number[], number[]];
  transform(t: Transform | MatrixLike): Cuboid;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/**
 * The rectangle over `x` and `y` in its frame's x-y plane. As a curve it is its boundary: `t` runs
 * 0..4, one unit a side from corner `(x0, y0)` counter-clockwise about the frame's z. Immutable,
 * nothing to free.
 */
export class Rectangle implements Iterable<number> {
  constructor(frame: FrameLike, x: IntervalLike, y: IntervalLike);
  static fromValues(values: ArrayLike<number>): Rectangle;
  readonly frame: Frame;
  readonly x: Interval;
  readonly y: Interval;
  readonly values: number[];
  /** The four corners: `(x0, y0)`, `(x1, y0)`, `(x1, y1)`, `(x0, y1)`. */
  corners(): number[][];
  area(): number;
  pointAt(t: number): number[];
  tangentAt(t: number): number[];
  length(): number;
  closestPoint(p: Point3): CurveFoot;
  distanceTo(p: Point3): number;
  closestPointIn(p: Point3, includeInterior?: boolean): number[];
  /** `'inside'`, `'outside'` or `'on'`; a null (or NaN) tolerance is the rectangle's own effective one, 0 exact. */
  contains(p: Point3, tolerance?: number | null): 'inside' | 'outside' | 'on';
  toSheet(): Solid;
  /** The boundary as its exact closed degree-1 curve, a knot at each corner, so its parameter is `t`. */
  toNurbs(): NurbsCurve;
  bounds(): [number[], number[]];
  transform(t: Transform | MatrixLike): Rectangle;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** The triangle `a`, `b`, `c`. Immutable, nothing to free. */
export class Triangle implements Iterable<number> {
  constructor(a: Point3, b: Point3, c: Point3);
  static fromValues(values: ArrayLike<number>): Triangle;
  readonly a: number[];
  readonly b: number[];
  readonly c: number[];
  readonly values: number[];
  area(): number;
  perimeter(): number;
  centroid(): number[];
  circumcircle(): Circle;
  pointAt(wa: number, wb: number, wc: number): number[];
  barycentric(p: Point3): number[];
  closestPoint(p: Point3): number[];
  distanceTo(p: Point3): number;
  edge(i: number): Line;
  toSheet(): Solid;
  bounds(): [number[], number[]];
  transform(t: Transform | MatrixLike): Triangle;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

/** The half-line from `position` along `direction` (kept as given). Immutable, nothing to free. */
export class Ray implements Iterable<number> {
  constructor(position: Point3, direction: Point3);
  static fromValues(values: ArrayLike<number>): Ray;
  readonly position: number[];
  readonly direction: number[];
  readonly values: number[];
  pointAt(t: number): number[];
  closestPoint(p: Point3): CurveFoot;
  distanceTo(p: Point3): number;
  /** A ray has no box: this throws. */
  bounds(): [number[], number[]];
  transform(t: Transform | MatrixLike): Ray;
  equals(other: unknown): boolean;
  [Symbol.iterator](): Iterator<number>;
}

export class Slant {
  constructor(at: number, grad?: Point2);
  readonly at: number;
  readonly grad: readonly [number, number];
  static flat(at: number): Slant;
  static ofPlane(frame: FrameLike, point: Point3, normal: Point3): Slant;
}
/** A `Slant`, or a bare number for `Slant.flat(number)`. */
export type SlantLike = Slant | number;

/** Where one side of a feature ends: a `FeatureBound`'s `kind`. */
export type FeatureBoundKind = 'none' | 'distance' | 'through_all' | 'to_next' | 'to_face' | 'to_body' | 'to_point' | 'to_plane';
/** How a feature meets its target: a `FeatureSpec`'s `operation`. */
export type FeatureOperation = 'new_body' | 'join' | 'cut' | 'intersect';
/** Where a feature starts: a `FeatureSpec`'s `start`. */
export type FeatureStart = 'profile' | 'offset' | 'face';
/** Where one side of a feature ends (`Solid.extrudeFeature`, `revolveFeature`, `sweepFeature`); `new FeatureBound()` is none. Frozen. */
export class FeatureBound {
  constructor(kind?: FeatureBoundKind, value?: number, face?: number | null, point?: Point3, normal?: Point3, offset?: number);
  readonly kind: FeatureBoundKind;
  readonly value: number;
  readonly face: number | null;
  readonly point: readonly [number, number, number];
  readonly normal: readonly [number, number, number];
  readonly offset: number;
  static distance(value: number): FeatureBound;
  static throughAll(): FeatureBound;
  static toNext(): FeatureBound;
  static toFace(face: number, offset?: number): FeatureBound;
  static toBody(offset?: number): FeatureBound;
  static toPoint(point: Point3, offset?: number): FeatureBound;
  static toPlane(point: Point3, normal: Point3, offset?: number): FeatureBound;
}
/** A `FeatureSpec`'s options past `side1`: side two (none), the operation (`'new_body'`), the start (`'profile'`), thin walls (0). */
export interface FeatureSpecOptions {
  side2?: FeatureBound;
  operation?: FeatureOperation;
  start?: FeatureStart;
  startOffset?: number;
  startFace?: number | null;
  thinInside?: number;
  thinOutside?: number;
}
/** One feature: where each side ends, how it meets the target, where it starts, its thin walls. Frozen. */
export class FeatureSpec {
  constructor(side1: FeatureBound, options?: FeatureSpecOptions);
  readonly side1: FeatureBound;
  readonly side2: FeatureBound;
  readonly operation: FeatureOperation;
  readonly start: FeatureStart;
  readonly startOffset: number;
  readonly startFace: number | null;
  readonly thinInside: number;
  readonly thinOutside: number;
  /** Mid-plane: `total` split evenly either side of the profile. */
  static symmetric(total: number, options?: Omit<FeatureSpecOptions, 'side2'>): FeatureSpec;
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
/** How far `Solid.fromMesh` groups the triangles: one face each (`'faceted'`), coplanar ones merged (`'planes'`), or planes merged and curved regions fitted with cylinders, cones, spheres and tori (`'prismatic'`, the default). */
export type FromMeshMode = 'faceted' | 'planes' | 'prismatic';
/** `Solid.fromMesh`'s options: each tolerance 0 or NaN for its default (weld 1e-6 x the box diagonal, angle one degree in radians, distance 1e-5 x the diagonal); `mode` (default `'prismatic'`) how far the triangles are grouped. */
export interface FromMeshOptions { weldTolerance?: number; angleTolerance?: number; distanceTolerance?: number; mode?: FromMeshMode }
/** What `Solid.fromMesh` made of a triangle mesh: `closed` a solid, else an open shell and `holes`, `boundaryEdges`, `nonManifoldEdges` say why; the B-rep's counts; the triangles `flipped` and degenerate ones `dropped`; the merged plane faces (of more than one triangle) and the faces fitted with each curved surface (`'prismatic'` only). */
export interface FromMeshReport {
  readonly closed: boolean;
  readonly faces: number;
  readonly edges: number;
  readonly vertices: number;
  readonly holes: number;
  readonly boundaryEdges: number;
  readonly nonManifoldEdges: number;
  readonly flipped: number;
  readonly dropped: number;
  readonly planes: number;
  readonly cylinders: number;
  readonly cones: number;
  readonly spheres: number;
  readonly tori: number;
}
/** `NurbsSurface.fromEquation`'s and `Solid.fromEquation`'s options: the ranges `u`, `v` (default [0, 1]), the names the formulas read, the fit's tolerance (1e-3), degree (3), `closed` (one for both directions or a pair; null: where the opposite sides meet), the most grid samples (null or 0: 250000), the frame the coordinates are read in and the variables' names (['u', 'v']). */
export interface EquationSurfaceOptions {
  u?: [number, number];
  v?: [number, number];
  params?: Record<string, number> | Map<string, number> | null;
  tolerance?: number | null;
  degree?: number;
  closed?: boolean | null | [boolean | null, boolean | null];
  maxPoints?: number | null;
  frame?: ArrayLike<number> | Frame | null;
  vars?: [string, string];
}
/** `NurbsSurface.fromHeight`'s and `Solid.fromHeight`'s options: the rectangle `x`, `y` (default [0, 1]) and the rest as `EquationSurfaceOptions`'. */
export interface HeightOptions {
  x?: [number, number];
  y?: [number, number];
  params?: Record<string, number> | Map<string, number> | null;
  tolerance?: number | null;
  degree?: number;
  maxPoints?: number | null;
}
/** How a surface from formulas was fitted: the largest deviation found between the surface and the formulas (`error`), the grid points evaluated (`samples`), whether it closes along `[u, v]` (`closed`) and is smooth across that seam (`periodic`), and which sides collapse to a point, `[u0, u1, v0, v1]` (`poles`: a sphere's ends). */
export interface EquationSurfaceReport {
  readonly error: number;
  readonly samples: number;
  readonly closed: [boolean, boolean];
  readonly periodic: [boolean, boolean];
  readonly poles: [boolean, boolean, boolean, boolean];
}
/** How an implicit field was meshed: the mesh's enclosed `volume`, the largest first-order distance `|f| / |grad f|` from its vertices and triangle centres to the field's surface (`deviation`), the grid points evaluated (`samples`), its `triangles`, and whether it is watertight (`closed`). */
export interface ImplicitReport {
  readonly volume: number;
  readonly deviation: number;
  readonly samples: number;
  readonly triangles: number;
  readonly closed: boolean;
}
/** A lattice infill's triply periodic surface: the gyroid, Schwarz's P or Schwarz's D (diamond). */
export type Lattice = 'gyroid' | 'schwarz_p' | 'diamond';
/** `Solid.latticeInfill`'s lattices by name: their C codes (`CADACLYSM_BLACKSMITH_LATTICE_*`). */
export const LATTICES: Readonly<{ gyroid: 0; schwarz_p: 1; diamond: 2 }>;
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
/** Whether a solid's faces make a manifold, read off its topology (`Solid.manifold`). */
export interface Manifold {
  faces: number; edges: number; vertices: number;
  boundaryEdges: number; nonManifoldEdges: number; nonManifoldVertices: number;
  isManifold: boolean; isClosed: boolean;
}
/**
 * What a solid measures, per unit density, each figure beside a bound on its own error.
 *
 * Per unit density is the primitive: a body's weight is `density * volume` and its inertia scales
 * the same way, so `weight` is the only figure that takes one. `volume`, `centroid`, `inertia` and
 * `principalMoments` mean something only where `closed`; where `accuracyMet` is false the
 * refinement stopped early and the figures are honest but less certain, which the errors say.
 */
export interface Mass {
  /** Closed, so the volume-side figures mean something. */
  closed: boolean;
  /** Every face pointed inward; the figures are given as if they had not. */
  inverted: boolean;
  /** Every error came under the accuracy asked for. */
  accuracyMet: boolean;
  /** Measured on a mesh rather than exact surfaces, so the errors are the rounding floor. */
  fromMesh: boolean;
  /** The surface area. */
  area: number;
  /** A bound on `area`'s own error. */
  areaError: number;
  /** The volume enclosed, where `closed`. */
  volume: number;
  /** A bound on `volume`'s own error. */
  volumeError: number;
  /** The volume's centroid, where `closed`. */
  centroid: number[];
  /** A bound on the distance from `centroid` to the true centroid. */
  centroidError: number;
  /** Three rows of three about the centroid, products of inertia negated. */
  inertia: number[][];
  /** A bound on every entry of `inertia`. */
  inertiaError: number;
  /** Ascending. */
  principalMoments: number[];
  /** Unit, orthogonal, right-handed; row `i` belongs to moment `i`. */
  principalAxes: number[][];
  /** `density * volume`, in whatever units the model and the density agree on. */
  weight(density: number): number;
}
/**
 * A closed solid's box on its principal axes (`Solid.orientedBox`). Not the minimal box in
 * general, and with equal moments the axes are a free choice.
 */
/** `Solid.booleanMany`'s operation. */
export type BooleanManyOp = 'join' | 'cut' | 'common';
/** A bare mesh's measures (`TriangleMesh.measure`). */
export interface MeshMeasure {
  /** The triangles' total area. */
  area: number;
  /** The volume they enclose, signed by the winding; meaningful only for a closed mesh. */
  volume: number;
  /** That volume's centroid, or the triangles' area centroid where the volume is zero (an open or flat mesh). */
  centroid: number[];
}
export interface OrientedBox {
  /** The box's middle, not the body's centroid. */
  readonly centre: number[];
  /** The three unit axes, one row each: orthonormal and right-handed. */
  readonly axes: number[][];
  /** The half-extent along each axis: the body's exact extent, grown by a billionth of the box's diagonal. */
  readonly half: number[];
}
/** A measured length (`Solid.edgeLength`, `Profile.length`) beside an estimate of its error. */
export interface Length {
  /** The length. */
  readonly length: number;
  /** An estimate of how far `length` is from the true length. */
  readonly error: number;
  /** The error came under the accuracy asked for. */
  readonly accuracyMet: boolean;
  /** The curve was a sampled polyline: exact for its points, not for what they were sampled from. */
  readonly fromPolyline: boolean;
}
/** A point at an arc length (`Solid.edgePointAtLength`, `Profile.pointAtLength`, a divide's samples). */
export interface At {
  readonly point: number[];
  /** The unit tangent. */
  readonly tangent: number[];
  /** The curve's parameter; on a profile, that side's own. */
  readonly parameter: number;
  /** The profile side the point is on; null on a solid's edge. */
  readonly segment: number | null;
  /** An estimate of how far the arc length is from the true one. */
  readonly error: number;
  /** The curve was a sampled polyline. */
  readonly fromPolyline: boolean;
}
/** Where a point is relative to a closed solid's boundary. */
export type Containment = 'outside' | 'inside' | 'on';
/**
 * The closest points between two solids' boundaries (`Solid.closest`), side `a` the solid asked
 * and side `b` the other.
 */
export interface Closest {
  /** The distance between the two points. */
  readonly distance: number;
  /** The point on side `a`. */
  readonly onA: number[];
  /** The point on side `b`. */
  readonly onB: number[];
  /** What side `a`'s point lies on. */
  readonly kindA: 'face' | 'edge' | 'vertex';
  /** The kernel's id for side `a`'s feature. */
  readonly indexA: number;
  /** The index `fillet` and `Solid.edges` use for side `a`'s edge; null for a face, a vertex, or an edge the fillet table does not hold. */
  readonly edgeA: number | null;
  /** What side `b`'s point lies on. */
  readonly kindB: 'face' | 'edge' | 'vertex';
  /** The kernel's id for side `b`'s feature. */
  readonly indexB: number;
  /** The index `fillet` and `Solid.edges` use for side `b`'s edge, or null. */
  readonly edgeB: number | null;
  /** The answer was refined on the exact surfaces; false is the mesh's answer, within the tolerance. */
  readonly refined: boolean;
}
/**
 * The nearest point of a solid (or of one face) to a query point (`Solid.closestPoint`,
 * `Projector.closestPoint`, `Solid.faceClosestPoint`). What the point lies on is named as
 * `Closest` names each side.
 */
export class PointFoot {
  private constructor();
  /** The nearest point, on the body's boundary (a query inside a closed body is answered by its nearest boundary point). */
  readonly point: number[];
  /** From the query point to `point`. */
  readonly distance: number;
  /** What the point lies on. */
  readonly kind: 'face' | 'edge' | 'vertex';
  /** The kernel's id for the face, edge or vertex. */
  readonly index: number;
  /** The index `Solid.edges` uses (what `edgeLength`, `fillet` and `edgeClosestPoint` take) for an edge foot; null for a face, a vertex, and an edge the fillet table does not hold. Read this, not `index`. */
  readonly edge: number | null;
  /** The face parameter of a foot inside a face; null for an edge or a vertex foot. */
  readonly uv: [number, number] | null;
  /** Unit: a face foot's outward normal; an edge or vertex foot's direction from the foot to the query point; on the body the mean of the adjacent faces' outward normals. */
  readonly normal: number[];
  /** Refined onto the exact geometry; false is the mesh's answer, within `[d - 2/3 tolerance, d + tolerance]` of the true distance `d`. */
  readonly refined: boolean;
}
/** The nearest point of one edge to a query point (`Solid.edgeClosestPoint`): `t` the edge curve's own parameter. */
export interface EdgeFoot {
  readonly t: number;
  readonly point: number[];
  readonly distance: number;
}
/** The nearest points of two curves (`NurbsCurve.closestPoints`, a `NearestObject`'s answer for a curve): side `a` on the curve asked, side `b` on the other. Exact. */
export class CurvePair {
  private constructor();
  /** From `pointA` to `pointB`; 0 where the curves cross. */
  readonly distance: number;
  /** The parameter of `pointA` on the curve asked. */
  readonly tA: number;
  readonly pointA: number[];
  /** The parameter of `pointB` on the other curve. */
  readonly tB: number;
  readonly pointB: number[];
}
/** The nearest points of a curve and a solid's boundary (`Solid.curveClosestPoints`, `Projector.curveClosestPoints`, a `NearestObject`'s answer for a solid or a projector). The body's side is named as `PointFoot` names its point. */
export class CurveBodyFoot {
  private constructor();
  /** From `pointOnCurve` to `pointOnBody`. */
  readonly distance: number;
  /** The curve's parameter at `pointOnCurve`. */
  readonly t: number;
  readonly pointOnCurve: number[];
  readonly pointOnBody: number[];
  /** What the body's point lies on. */
  readonly kind: 'face' | 'edge' | 'vertex';
  /** The kernel's id for the face, edge or vertex. */
  readonly index: number;
  /** The public edge number (what `edgeLength` and `edgeClosestPoint` take) for an edge foot; null otherwise. Read this, not `index`. */
  readonly edge: number | null;
  /** The face parameter of a foot inside a face; null for an edge or a vertex foot. */
  readonly uv: [number, number] | null;
  /** Unit, as `PointFoot.normal`. */
  readonly normal: number[];
  /** Refined onto the exact geometry; false is the mesh's answer, within `[d - 2/3 tolerance, d + tolerance]` of the true distance `d`. */
  readonly refined: boolean;
  /** The curve passes through the boundary: `distance` is exactly 0 and the earliest crossing in `t` answers. */
  readonly crossing: boolean;
}
/** The nearest of a list of things to a curve (`NurbsCurve.closestObject`). An answer kind the library names and this wrapper does not know throws. */
export class NearestObject {
  private constructor();
  /** The item's index in the list asked. */
  readonly which: number;
  /** From `pointOnCurve` to `pointOnItem`. */
  readonly distance: number;
  /** The curve's parameter at `pointOnCurve`. */
  readonly t: number;
  readonly pointOnCurve: number[];
  readonly pointOnItem: number[];
  /** A solid's or a projector's answer; null for a curve, a mesh, a surface or a point. */
  readonly body: CurveBodyFoot | null;
  /** A curve's answer, side `a` the curve asked; null for a solid, a projector, a mesh, a surface or a point. */
  readonly pair: CurvePair | null;
  /** A `TriangleMesh`'s answer; null for any other item. */
  readonly mesh: CurveMeshFoot | null;
  /** A `NurbsSurface`'s answer; null for any other item. */
  readonly surface: CurveSurfaceFoot | null;
}
/** The nearest point of a `NurbsSurface` to a query point (`NurbsSurface.closestPoint`). Exact: no tolerance, no `refined` figure. */
export class SurfacePoint {
  private constructor();
  /** The point on the surface. */
  readonly point: number[];
  /** From the query point to `point`. */
  readonly distance: number;
  /** The surface's `u` parameter at `point`: among equal distances the lower `u`, then the lower `v`, answers. */
  readonly u: number;
  /** The surface's `v` parameter at `point`. */
  readonly v: number;
  /** The surface's unit normal at `(u, v)` (`dS/du x dS/dv`), or `[0, 0, 0]` where it has none: a pole, where the partials are parallel. */
  readonly normal: number[];
  /** True where `point` lies on an edge of the patch (`u` or `v` at an end of the domain) and the way to the query point is not along the normal: the edge, not the interior, is what is nearest. */
  readonly boundary: boolean;
}
/** The nearest points of a curve and a `NurbsSurface` (`NurbsSurface.curveClosestPoints`, a `NearestObject`'s answer for a surface). The surface's side is named as `SurfacePoint` names its point, flat. Exact. */
export class CurveSurfaceFoot {
  private constructor();
  /** From `pointOnCurve` to `pointOnSurface`. */
  readonly distance: number;
  /** The curve's parameter at `pointOnCurve`. */
  readonly t: number;
  readonly pointOnCurve: number[];
  readonly pointOnSurface: number[];
  /** The surface's `u` parameter at `pointOnSurface`. */
  readonly u: number;
  /** The surface's `v` parameter at `pointOnSurface`. */
  readonly v: number;
  /** The surface's unit normal at `(u, v)`, or `[0, 0, 0]` at a pole. */
  readonly normal: number[];
  /** True where `pointOnSurface` lies on an edge of the patch and the way to the curve is not along the normal. */
  readonly boundary: boolean;
  /** The curve passes through the surface: `distance` is exactly 0, at the earliest crossing in `t`. A curve that touches without passing through is distance 0 and false. */
  readonly crossing: boolean;
}
/** The nearest point of a `TriangleMesh` to a query point (`TriangleMesh.closestPoint`). Exact: no tolerance, no `refined` figure. */
export class MeshPoint {
  private constructor();
  /** The point on the mesh. */
  readonly point: number[];
  /** From the query point to `point`. */
  readonly distance: number;
  /** The lowest-numbered triangle holding the point: on an edge or a vertex several triangles share, the lower triangle answers. */
  readonly triangle: number;
  /** The point's three weights on `triangle`'s corners, in index order, summing to 1. */
  readonly barycentric: number[];
  /** What the point lies on: 'face' (inside `triangle`), 'edge' or 'vertex'. */
  readonly kind: 'face' | 'edge' | 'vertex';
  /** What `kind` names: an edge's two vertex indices ascending, a vertex's one, none for a face. */
  readonly vertices: number[];
}
/** The nearest points of a curve and a `TriangleMesh` (`TriangleMesh.curveClosestPoints`, a `NearestObject`'s answer for a mesh). The mesh's side is named as `MeshPoint` names its point, flat. Exact. */
export class CurveMeshFoot {
  private constructor();
  /** From `pointOnCurve` to `pointOnMesh`. */
  readonly distance: number;
  /** The curve's parameter at `pointOnCurve`. */
  readonly t: number;
  readonly pointOnCurve: number[];
  readonly pointOnMesh: number[];
  /** The lowest-numbered triangle holding `pointOnMesh`. */
  readonly triangle: number;
  /** `pointOnMesh`'s three weights on `triangle`'s corners, in index order, summing to 1. */
  readonly barycentric: number[];
  /** What `pointOnMesh` lies on. */
  readonly kind: 'face' | 'edge' | 'vertex';
  /** What `kind` names: an edge's two vertex indices ascending, a vertex's one, none for a face. */
  readonly vertices: number[];
  /** The curve passes through a triangle: `distance` is exactly 0, at the earliest crossing in `t`. A curve that touches without passing through is distance 0 and false. */
  readonly crossing: boolean;
}
export interface SolidMesh { positions: Float32Array; normals: Float32Array; indices: Uint32Array; vertexCount: number; indexCount: number }
/** `SolidMesh` in `double`: the same tessellation's own unnarrowed positions/normals. */
export interface SolidMesh64 { positions: Float64Array; normals: Float64Array; indices: Uint32Array; vertexCount: number; indexCount: number }

export class Solid {
  private constructor();
  readonly closed: boolean;
  close(): void;
  [Symbol.dispose](): void;
  /** Draw with the view library in use: the shared window (returns) or a still. */
  show(options?: ShowOptions): void;
  /** Orbit until the window is closed; the camera it was left at and the last pick. */
  view(options?: ShowOptions): Camera;
  static cuboid(x: number, y: number, z: number): Solid;
  static cylinder(r: number, h: number): Solid;
  static cone(r: number, h: number): Solid;
  static sphere(r: number): Solid;
  /** An ellipsoid of semi-axes `rx`, `ry`, `rz` along x, y and z about the origin, exact (one rational NURBS face); throws `ellipsoid: ...` for a radius not positive and finite. */
  static ellipsoid(rx: number, ry: number, rz: number): Solid;
  static torus(major: number, minor: number): Solid;
  static wedge(x: number, y: number, z: number, topX: number): Solid;
  /** A right pyramid of `sides` sides (at least 3): its base the regular polygon of circumradius `r` on z=0, its first corner on +x, its tip at (0, 0, `h`). */
  static pyramid(sides: number, r: number, h: number): Solid;
  /** The base flange: `profile` as a flat sheet under `frame` (null: the world's xy), its top in the frame's plane, the sheet `rule.thickness` below it; throws `sheet_base: ...`. */
  static sheetBase(profile: Profile, rule: SheetRule, frame?: FrameLike | null, tolerance?: number | null): Solid;
  /** A contour flange: the open path `path` in `frame`'s plane (the sheet seen from its side), `width` deep along the frame's z, each corner a bend of `rule`'s radius. */
  static sheetContour(path: Iterable<Point2>, width: number, rule: SheetRule, frame?: FrameLike | null, tolerance?: number | null): Solid;
  /** A lofted flange between the open polylines `a` and `b` (at least two points each), the sheet's top face: facets between them, every crease a bend of `rule`'s radius, so it unfolds like any part; the sheet lies under the facets' normal, along a x towards b; throws `sheet_lofted_flange: ...`. */
  static sheetLoftedFlange(a: Iterable<Point3>, b: Iterable<Point3>, rule: SheetRule, tolerance?: number | null): Solid;
  /** A flat outline folded: `profile` under `frame`, each of `bends` a bend -- a `FlatPattern`'s outline and bends, edited and folded again. */
  static foldFlat(profile: Profile, bends: Iterable<Bend>, rule: SheetRule, frame?: FrameLike | null, tolerance?: number | null): Solid;
  /** The sheet lofted through the section curves, `degree` across them; `loose` shapes it by them, `closed` makes it periodic across them. */
  static loftCurves(sections: Iterable<NurbsCurve>, degree?: number, loose?: boolean, closed?: boolean): Solid;
  /** The surface of `NurbsSurface.railRevolve` as a one-face sheet, or with `solid` a closed body (the profile closed; an open rail capped by a plane at each end). */
  static railRevolve(profile: NurbsCurve, rail: NurbsCurve, axis: AxisLine, scaleHeight?: boolean, solid?: boolean): Solid;
  /** `sections` swept along `rail`; `frame` `'rmf'` rotation-minimising or `'fixed'` keeping `up` upright. The sheet's `sheetError` says how close the fit is. */
  static sweepRail(rail: NurbsCurve, sections: Iterable<NurbsCurve>, frame?: SweepFrame, up?: Point3 | null, tolerance?: number | null): Solid;
  /** `sections` swept along `rail` (OCCT's `MakePipeShell`): a trihedron by `options.frame`, twist and scale laws, blended between; `guide` steers the `'spine'` / `'guide'` frames. `sheetError` says how close the fit is; throws `sweep_along: ...`. */
  static sweepAlong(rail: NurbsCurve, sections: Iterable<NurbsCurve>, guide?: NurbsCurve | null, options?: SweepAlongOptions | null, tolerance?: number | null): Solid;
  /** A sketch (its JSON, or the `Sketch`) swept along `path` and solved again at every station (dimensions may be expressions of `s`); `guides[i]` pins the point `options.guidePoints[i]` names. `sheetError` says how close the skin is; throws `varsweep: ...`. */
  static varsweep(path: NurbsCurve, section: string | Sketch, guides?: Iterable<NurbsCurve> | null, options?: VarsweepOptions | null, tolerance?: number | null): Solid;
  /** A pipe along `rail`: a circle of `radius` (or a square / triangle whose sides lie `radius` from it), hollow with walls `thickness` thick where above zero; throws `pipe_along: ...`. */
  static pipeAlong(rail: NurbsCurve, radius: number, thickness?: number, options?: PipeAlongOptions | null, tolerance?: number | null): Solid;
  /** `sections` lofted, ruled or smooth, through `rails` or round `centreline`; `sheetError` is the steered fit's error (0 unsteered); throws `loft_along: ...`. */
  static loftAlong(sections: Iterable<NurbsCurve>, rails?: Iterable<NurbsCurve> | null, centreline?: NurbsCurve | null, options?: LoftAlongOptions | null, tolerance?: number | null): Solid;
  /** `sections` swept between two rails. */
  static sweepTwoRails(railA: NurbsCurve, railB: NurbsCurve, sections: Iterable<NurbsCurve>, tolerance?: number | null): Solid;
  /** The Coons sheet of 2, 3 or 4 boundary curves meeting end to end. */
  static edgeSurface(curves: Iterable<NurbsCurve>, tolerance?: number | null): Solid;
  /** The Gordon sheet of a curve network. */
  static networkSurface(uCurves: Iterable<NurbsCurve>, vCurves: Iterable<NurbsCurve>, tolerance?: number | null): Solid;
  /** The rolling-ball fillet between two faces: `[sheet, railA, railB]`, the rails `NurbsCurve`s the caller owns. */
  static filletSurfaces(a: Solid, b: Solid, radius: number, radiusEnd?: number | null, flipA?: boolean, flipB?: boolean, tolerance?: number | null, faceA?: number, faceB?: number): [Solid, NurbsCurve, NurbsCurve];
  /** The rolling-ball blend between face sets (NX's face blend): `radius` a number or `[share, radius]` stations; `cliffEdge` an edge of `a` holding that side; `help` the point picking where the ball sits. `[sheet, railA, railB]`. */
  static faceBlend(a: Solid, facesA: Iterable<number>, b: Solid, facesB: Iterable<number>, radius: number | Iterable<readonly [number, number] | ArrayLike<number>>, flipA?: boolean, flipB?: boolean, cliffEdge?: number | null, help?: Point3 | null, tolerance?: number | null): [Solid, NurbsCurve, NurbsCurve];
  /** The hold-line blend (ACIS's holdline blend): the ball touching `a`'s faces along `hold`, its radius whatever puts it there. `[sheet, railA, railB]`, `railA` the hold line. */
  static holdLineBlend(a: Solid, facesA: Iterable<number>, hold: NurbsCurve, b: Solid, facesB: Iterable<number>, flipA?: boolean, flipB?: boolean, tolerance?: number | null): [Solid, NurbsCurve, NurbsCurve];
  /** The styled blend between two tangent hold-lines (NX's styled blend), G`level` (1 or 2) to each face; its `sheetError` set. */
  static styledBlend(a: Solid, facesA: Iterable<number>, holdA: NurbsCurve, b: Solid, facesB: Iterable<number>, holdB: NurbsCurve, level?: number, bulge?: number, tolerance?: number | null): Solid;
  /** A sheet spanning from `a`'s side to `b`'s, meeting each at G`level` (1 or 2). */
  static blendSides(a: Solid, sideA: SheetSide, b: Solid, sideB: SheetSide, level?: number, bulge?: number, faceA?: number, faceB?: number): Solid;
  /** The sheet filling a hole of 3 or more sides; its `patchReport` holds the worst continuity. */
  static nSidedPatch(boundaries: Iterable<PatchBoundary>, bulge?: number, tolerance?: number | null): Solid;
  /** `nSidedPatch` passing through interior `guides` and `points` too; `patchReport.guides` is the largest distance from the guides to the patch. */
  static nSidedPatchGuided(boundaries: Iterable<PatchBoundary>, guides?: Iterable<NurbsCurve>, points?: Iterable<Point3>, bulge?: number, tolerance?: number | null): Solid;
  /** The loft through `sections` with its first section meeting `start`'s face and its last `end`'s (null: free); `matchReport` is [start, end]. */
  static loftMatched(sections: Iterable<NurbsCurve>, start?: FaceMatch | null, end?: FaceMatch | null, degree?: number): Solid;
  /** `networkSurface` with up to four sides (first u, last u, first v, last v; null free) meeting faces; `sheetError` and `matchReport` (four `Continuity`s). */
  static networkSurfaceMatched(uCurves: Iterable<NurbsCurve>, vCurves: Iterable<NurbsCurve>, sides?: Iterable<FaceMatch | null>, tolerance?: number | null): Solid;
  /** The sheets joined into one body, and what the join did. */
  static joinSheets(sheets: Iterable<Solid>, tolerance?: number | null): [Solid, JoinReport];
  /** `joinSheets` under the builders' name: the sheets sewn into a shell or a solid, `[solid, report]`. */
  static shellFromFaces(sheets: Iterable<Solid>, tolerance?: number | null): [Solid, JoinReport];
  /**
   * A one-face sheet on the analytic surface `kind` (`'plane'`, `'cylinder'`, `'cone'`, `'sphere'`, `'torus'` or its code 0 to 4), given as
   * fourteen numbers (a frame -- origin, x, y, z -- then `a` and `b`), bounded by `loops` (lists of `NurbsCurve`, the outer loop first).
   * `tolerance` null: the effective one. Throws `BuildError` (`face_from: ...`, `face_from_surface: ...`).
   */
  static faceFromSurface(kind: SurfaceKind | number, surface: Iterable<number>, loops: Iterable<Iterable<NurbsCurve>>, tolerance?: number | null): Solid;
  /** `faceFromSurface` on a `NurbsSurface`: the loops are curves in space on it. */
  static faceFromNurbs(surface: NurbsSurface, loops: Iterable<Iterable<NurbsCurve>>, tolerance?: number | null): Solid;
  /** `faceFromSurface` on the surface face `face` of `solid` lies on, whatever its kind; the new face is bounded by `loops`. */
  static faceFromFace(solid: Solid, face: FaceQuery, loops: Iterable<Iterable<NurbsCurve>>, tolerance?: number | null): Solid;
  /** A wire body of one edge: `curve` from parameter `t0` to `t1` (either order). */
  static edgeFrom(curve: NurbsCurve, t0: number, t1: number): Solid;
  /** A wire body of `curves`, one edge each; ends within `tolerance` are welded. It may branch. */
  static wireFrom(curves: Iterable<NurbsCurve>, tolerance?: number | null): Solid;
  /** The `sheets` sewn into one closed solid; throws `BuildError` (`solid_from_faces: 4 edges are unpaired: ...`) where the result does not close. */
  static solidFromFaces(sheets: Iterable<Solid>, tolerance?: number | null): Solid;
  /** Solids from bounding sheets: the closed cells `bodies` bound, those holding a point of `points` (null: every cell), side by side or `fuse`d into one. */
  static fillCells(bodies: Iterable<Solid>, points?: Iterable<Point3> | null, fuse?: boolean, tolerance?: number | null): Solid;
  static extrude(profile: Profile, frame: FrameLike, height: number): Solid;
  static extrudeOpen(profile: Profile, frame: FrameLike, height: number): Solid;
  static extrudeTapered(profile: Profile, frame: FrameLike, height: number, taper: number): Solid;
  static extrudeOpenTapered(profile: Profile, frame: FrameLike, height: number, taper: number): Solid;
  /** The draft sheet of `profile` on `frame` (OCCT's BRepOffsetAPI_MakeDraft): walls along z leaning `angle` radians, `length` long or up to the `stop` body. */
  static draftSheet(profile: Profile, frame: FrameLike, angle: number, length?: number, stop?: Solid | null, tolerance?: number | null): Solid;
  /** `spine` (a closed profile on `frame`) evolved by `profile` (OCCT's BRepOffsetAPI_MakeEvolved): x the offset from the spine, y the height; closed solid or shell. */
  static evolved(spine: Profile, frame: FrameLike, profile: Profile, closed?: boolean, join?: EvolvedJoin, tolerance?: number | null): Solid;
  static extrudeBetween(profile: Profile, frame: FrameLike, bottom: SlantLike, top: SlantLike): Solid;
  static extrudeOpenBetween(profile: Profile, frame: FrameLike, bottom: SlantLike, top: SlantLike): Solid;
  static loft(a: Profile, frameA: FrameLike, b: Profile, frameB: FrameLike): Solid;
  static loftOpen(a: Profile, frameA: FrameLike, b: Profile, frameB: FrameLike): Solid;
  static loftThrough(sections: Iterable<[Profile, FrameLike]>): Solid;
  static loftThroughOpen(sections: Iterable<[Profile, FrameLike]>): Solid;
  static revolve(profile: Profile, axis: AxisLine, angle: number): Solid;
  static revolveOpen(profile: Profile, axis: AxisLine, angle: number): Solid;
  /** `profile` coiled about `axis`; `taper` (radians, inside +-pi/2) and `spiral` (a radial step a turn, negative: in) make a conical helix, or with a `pitch` of 0 a flat spiral (`coil_shaped: ...`). */
  static coil(profile: Profile, axis: AxisLine, pitch: number, turns: number, taper?: number, spiral?: number): Solid;
  static revolveInPlane(profile: Profile, frame: FrameLike, a: Point2, b: Point2, angle: number): Solid;
  static revolveOpenInPlane(profile: Profile, frame: FrameLike, a: Point2, b: Point2, angle: number): Solid;
  static sweep(profile: Profile, frame: FrameLike, path: SweepPath): Solid;
  static sweepOpen(profile: Profile, frame: FrameLike, path: SweepPath): Solid;
  /** `profile` on `frame` extruded as a CAD feature: each side of `spec` to a distance, through all, up to next, a face, a body, a vertex or a plane, joined, cut or intersected with `target`; faces and bodies read off `bound` (null: the target). */
  static extrudeFeature(profile: Profile, frame: FrameLike, spec: FeatureSpec, target?: Solid | null, bound?: Solid | null, tolerance?: number | null): Solid;
  /** `profile` on `frame` revolved as a feature about the axis through the sketch points `a` and `b`; distances are angles in radians. */
  static revolveFeature(profile: Profile, frame: FrameLike, a: Point2, b: Point2, spec: FeatureSpec, target?: Solid | null, bound?: Solid | null, tolerance?: number | null): Solid;
  /** `profile` on `frame` swept along `path` as a feature: side one none for the whole path, or up to a face, a body, the next change or a plane. */
  static sweepFeature(profile: Profile, frame: FrameLike, path: SweepPath, spec: FeatureSpec, target?: Solid | null, bound?: Solid | null, tolerance?: number | null): Solid;
  static pipe(path: SweepPath, radius: number, thickness?: number): Solid;
  extrudeFaces(height: number): Solid;
  static face(profile: Profile, frame: FrameLike): Solid;
  faceSheet(face: number): Solid;
  /** This solid offset by `distance` along its faces' outward normals, sharp joins; each face keeps its source face's colour, id and attributes; edges are matched by position. */
  offset(distance: number, tolerance?: number | null): Solid;
  /** This body's wrap (NX's wrap geometry): `wrap` of this one solid; throws `wrap: ...`. */
  wrapped(offset?: number, tolerance?: number | null, planes?: Iterable<[Point3, Point3]> | null): Solid;
  /** Face `face` alone, as an open sheet moved `distance` along its outward normal. */
  offsetFace(face: FaceQuery, distance: number, tolerance?: number | null): Solid;
  /** This solid with its faces split along `curves`, in place: one body with more faces (OCCT's BRepFeat_SplitShape); `faces[i]` (null: every face) is where curve `i` lies. */
  splitFaces(curves: NurbsCurve | Iterable<NurbsCurve>, faces?: Iterable<number | null> | null, tolerance?: number | null): Solid;
  /** This solid with its faces split along its silhouette seen along `direction`, in place (Fusion's silhouette split). */
  splitAlongSilhouette(direction: Point3, tolerance?: number | null): Solid;
  /** This solid with edge `edge` split at each of `fractions` of its length (Onshape's opSplitEdges): one edge more per fraction, every face as it was; throws `split_edge: ...`. */
  splitEdge(edge: Edge | number, fractions: number | Iterable<number>, tolerance?: number | null): Solid;
  /** The curves on this body's faces where the draft angle against the pull `direction` is `angle` (radians, inside (-pi/2, pi/2); Onshape's opCreateIsocline), one `Isocline` each; throws `isoclines: ...`. */
  isoclines(direction: Point3, angle: number, tolerance?: number | null): Isocline[];
  /** This solid with its faces split along its `isoclines` against `direction` at `angle` (Onshape's opSplitByIsocline); throws `split_along_isocline: ...`. */
  splitAlongIsocline(direction: Point3, angle: number, tolerance?: number | null): Solid;
  /** This solid with face `face` untrimmed: its holes, its outer boundary (made the surface's natural one) or both (Fusion's UntrimFeatures, Rhino's RemoveHoles and Untrim). */
  untrim(face: number, which?: Untrim, tolerance?: number | null): Solid;
  /** This solid taken apart along its edges into bodies, listed faces first (Fusion's UnstitchFeatures, Rhino's UnjoinEdges); `faces` null: every face a sheet of its own. */
  unstitch(faces?: Iterable<number> | null, together?: boolean): Solid[];
  /** A sheet of ruled faces, one off each of `edges`, `distance` along their ruling turned by `angle` (Fusion's RuledSurfaceFeatures); `direction` with ruling 'direction' only. */
  ruledFromEdges(edges: Iterable<Edge | number>, ruling?: Ruling, distance?: number, angle?: number, direction?: Point3 | null, alternateFace?: boolean, tolerance?: number | null): Solid;
  /** This solid with face `face`'s seam moved to `parameter` along `u` (`alongU`) or `v` (Rhino's Brep.ChangeSeam). */
  changeSeam(face: number, parameter: number, alongU?: boolean, tolerance?: number | null): Solid;
  /** This one-face sheet and `other` merged along a side they share into one one-face sheet (Rhino's Brep.MergeSurfaces). */
  mergeSurfaces(other: Solid, tolerance?: number | null): Solid;
  /** This solid with its faces divided along their own isolines: closed faces into `figure` pieces (default 2), by turn (`figure` radians), by area or at C0 knots (OCCT's ShapeUpgrade_ShapeDivide*). */
  divideFaces(how: DivideFaces, figure?: number | null, tolerance?: number | null): Solid;
  /** This solid with its lumps under `volume` or narrower than `width` removed or merged into the solid they touch (OCCT's ShapeFix_FixSmallSolid), and how many were removed, merged and kept. */
  healSmallSolids(volume?: number | null, width?: number | null, mode?: SmallSolidMode, tolerance?: number | null): SmallSolidsHealed;
  /** This solid rebuilt with faces, edges and vertices replaced or removed, the shared topology kept one (OCCT's BRepTools_ReShape). */
  reshape(changes?: ReshapeChanges, tolerance?: number | null): Solid;
  /** This solid with the faces at `faces` replaced by face `targetFace` of `target`, its surface trimmed to fit (Fusion's ReplaceFaceFeatures); the new face is the last. */
  replaceFaces(faces: Iterable<number>, target: Solid, targetFace?: number, tolerance?: number | null): Solid;
  /** This solid with the faces at `faces` deleted, the gap closed by `mode` (`'heal'` by default: the faces beside them grown to meet; `'patch'`: a new face; `'open'`: left open). */
  deleteFaces(faces: Iterable<number>, mode?: DeleteMode, tolerance?: number | null): Solid;
  /** This solid with the faces at `faces` moved rigidly by `transform`, the faces beside them grown or cut back to follow. */
  moveFaces(faces: Iterable<number>, transform: Transform | MatrixLike, tolerance?: number | null): Solid;
  /** This solid with the faces at `faces` scaled in place by `transform` (a scale about a point, uniform or per axis), the faces beside them grown or cut back to follow. */
  scaleFaces(faces: Iterable<number>, transform: Transform | MatrixLike, tolerance?: number | null): Solid;
  /** This solid with face `face` edited by its control points: the face read as its exact NURBS over its own edges, raised and split by the grid (`degreeU`, `degreeV`, `spansU`, `spansV`; 0 leaves one as it is), each pole `[i, j]` of `poles` (null, -1 or `NONE` for a whole row or column) moved by its `offsets` entry (or to it, `absolute`), its weight set where `weights` gives one (null keeps it). Poles whose basis reaches an edge are held (edges and neighbours unchanged, the body stays closed) unless `free`, when the faces round it follow. Refusals name the pole, the edge, the face across it and how far. */
  moveFacePoles(face: number, poles: Iterable<Iterable<number | null>>, offsets: Iterable<Point3>, options?: { weights?: Iterable<number | null> | null; degreeU?: number; degreeV?: number; spansU?: number; spansV?: number; free?: boolean; absolute?: boolean; tolerance?: number | null }): Solid;
  /** This solid with `faces` moved so that the first of them stands in `relation` to the face `reference`, the faces round them following; `distance` only with `'parallel'`, `plane` (the mirror frame, z the normal) only with `'symmetric'`. */
  relateFaces(faces: Iterable<number>, reference: number, relation: RelateRelation, distance?: number | null, plane?: FrameLike | null, tolerance?: number | null): Solid;
  /** The dimension `kind` between faces `a` and `b` (`b` left out for `'radial'`): a distance, an angle in radians, or a radius. */
  faceDimension(kind: DimensionKind, a: number, b?: number | null): number;
  /** This solid with the dimension `kind` between faces `a` and faces `b` set to `value`, the faces of `side` moving to make it so (`b` null for `'radial'`). */
  driveDimension(kind: DimensionKind, a: number | Iterable<number>, b: number | Iterable<number> | null, value: number, side?: DimensionSide, tolerance?: number | null): Solid;
  /** This solid with the faces at `faces` offset along their normals by `distance`, the faces beside them grown or cut back to follow. */
  offsetFaces(faces: Iterable<number>, distance: number, tolerance?: number | null): Solid;
  /** This solid with the round faces at `faces` (cylinders, cones, spheres, tori) given the radius `radius`. */
  resizeFaces(faces: Iterable<number>, radius: number, tolerance?: number | null): Solid;
  /** The holes, rounds, chamfers, bosses, pockets and notch blends of this solid (`kinds` null: all; `maxSize` 0: any size). */
  detectFeatures(kinds?: Iterable<FeatureKind> | FeatureKind | null, maxSize?: number): DetectedFeature[];
  /** This solid with the features `detectFeatures` finds of `kinds` (null: all) and no larger than `maxSize` (0: any) removed. */
  removeFeatures(kinds?: Iterable<FeatureKind> | FeatureKind | null, maxSize?: number, tolerance?: number | null): Solid;
  /** This solid with its rounds, chamfers and notch blends of `kinds` (null: all three) no larger than `maxSize` (0: any) labelled with the face attributes `blend` and `blend_size` (NX's label chamfer and label notch blend). */
  labelBlends(kinds?: Iterable<'round' | 'chamfer' | 'notch'> | 'round' | 'chamfer' | 'notch' | null, maxSize?: number): Solid;
  /** This solid with the faces at `faces` copied to each of `transforms` (rigid), the faces around them grown or cut to take the copies. */
  patternFaces(faces: Iterable<number>, transforms: Iterable<Transform | MatrixLike>, tolerance?: number | null): Solid;
  /** This body with faces `faceA` and `faceB` extended -- or cut back -- until they meet (Rhino's Brep.ExtendBrepFacesToConnect). */
  extendFacesToConnect(faceA: number, faceB: number, tolerance?: number | null): Solid;
  dropFaces(faces: FaceIds): Solid;
  /** What is wrong with this solid: free edges and wires, small features, loose edges, what sewing would do, and, asked for, the mesh's cracks. Nothing moves. */
  health(options?: HealthOptions): HealthReport;
  /** This solid with its small features removed, and what was done; this one is left as it was. */
  heal(options?: HealOptions): { solid: Solid; report: HealReport };
  /** How far brep edge `edge` may lie off its curve: 0 exact, the distance healing or sewing moved it, null when no trim names the id. */
  edgeTolerance(edge: number): number | null;
  /** This solid with its free-form surfaces and edge curves given their analytic kind, and what was taken; this one is left as it was. */
  recognize(options?: RecognizeOptions): { solid: Solid; report: RecognizeReport };
  /** This solid's content checksum (Rhino's `DataCRC`): a 64-bit FNV-1a hash of its geometry and topology (names, colours, ids, attributes, properties and declared tolerances do not count), as a `BigInt` -- the same on every platform, in the web build and at any thread count; equal for a copy, changed by any edit. */
  checksum(): bigint;
  /** About how many bytes this solid holds (Rhino's `MemoryEstimate`): the solid and its whole brep, counted in full even where a copy shares it. */
  memoryEstimate(): number;
  /** What this solid declares about its own precision; null in a field nothing declared. */
  readonly tolerances: Tolerances;
  /** This solid declaring `absolute` and `angular` (radians); null (or 0) declares nothing. */
  withTolerances(absolute?: number | null, angular?: number | null): Solid;
  /** The recorded tolerance of the vertex at `point`, or null. */
  vertexTolerance(point: ArrayLike<number>): number | null;
  trim(tool: Solid, keep?: 'outside' | 'inside', tolerance?: number | null, progress?: Progress | CallOptions | null): Solid;
  trimAsync(tool: Solid, keep?: 'outside' | 'inside', tolerance?: number | null, progress?: Progress | CallOptions | null): Promise<Solid>;
  place(frame: FrameLike): Solid;
  /** The closed outlines where the plane `Z = z` cuts this solid, as profiles with holes. */
  section(z: number, tolerance?: number | null): Profile[];
  /** This solid cut by the plane through `origin` square to `normal`, as curves in space (exact where the crossing is a line, circle, ellipse or NURBS); none for a plane missing it. `tolerance` 0 or null: the solid's effective tolerance. */
  sectionCurves(origin: Point3, normal: Point3, tolerance?: number | null): SectionCurve[];
  /** This solid cut by the planes square to `end - start` through `start` and every `interval` on towards `end`: every plane's curves in plane order, each one's `plane` its index. */
  contourCurves(start: Point3, end: Point3, interval: number, tolerance?: number | null): SectionCurve[];
  /** The `[start, end]` intervals of the swept parameter along which face `face`'s isocurve lies inside its trims, ascending. */
  faceIsoIntervals(face: number, alongU: boolean, at: number): [number, number][];
  translate(dx: number, dy: number, dz: number): Solid;
  /** This solid scaled by `factor` about the origin: every length times `factor`, exactly. */
  scale(factor: number): Solid;
  rotate(axis: AxisLine, radians: number): Solid;
  mirror(plane: FrameLike): Solid;
  /** Through the affine map `t` -- a `Transform` or 16 numbers -- exactly, colours and name kept. */
  transform(t: Transform | MatrixLike): Solid;
  /** Its surfaces rewritten as their exact NURBS, `'all'` by default. */
  convertToNurbs(level?: NurbsLevel): Solid;
  /** The trims the `transform` / `convertToNurbs` call that made this solid lost; 0 otherwise. */
  readonly inexactTrims: number;
  /** Every NURBS face and edge curve outside the caps refitted within them (OCCT's ShapeCustom_BSplineRestriction): degree, spans either way (null: no cap) and continuity (0 C0, 1 C1, 2 C2), within `tolerance` (null: 1e-4 of the diagonal); and what it did. */
  restrictBsplines(maxDegree?: number | null, maxSegments?: number | null, continuity?: number, tolerance?: number | null): RestrictBsplines;
  /** Every cylinder, cone, sphere and torus rewritten as the exact surface of revolution it is (OCCT's ShapeCustom_ConvertToRevolution); the result's `converted` counts them. */
  convertToRevolution(): Solid;
  /** The surfaces the `convertToRevolution` call that made this solid converted; 0 otherwise. */
  readonly converted: number;
  /** Through a healing pipeline (OCCT's ShapeProcess): `steps` as JSON text, a list of steps or `{ name, steps }`; the healed solid and one parsed report record a step. */
  process(steps: string | ProcessStep[] | { name?: string; steps: ProcessStep[] }): Processed;
  /** Placed by `t` made rigid (OCCT's BRepTools_PurgeLocations): the scale, shear or mirror of `t` baked into the solid, and its proper rigid rest. */
  purgePlacement(t: Transform | MatrixLike): PurgedPlacement;
  /** On a fitted sheet (`sweepRail`, `sweepTwoRails`, `edgeSurface`, `networkSurface`, `filletSurfaces`, `flange`, `extrudeTo`, `faired`) how far its fit is from what was asked; null elsewhere. */
  readonly sheetError: number | null;
  /** On a solid a `Morph` made, how far it strayed from the true morph (0 where exact); on one from `fromEquation` or `fromHeight`, the fit's largest deviation from the formulas; null otherwise. */
  readonly fitError: number | null;
  /** On the sheet from `nSidedPatch`, its report; null elsewhere. */
  readonly patchReport: PatchReport | null;
  /** On the sheet from `loftMatched` (start, end) or `networkSurfaceMatched` (four sides), each side's continuity against its face; null elsewhere. */
  readonly matchReport: readonly Continuity[] | null;
  /** How well this face's side meets `other`'s along `otherSide`. */
  continuity(side: SheetSide, other: Solid, otherSide: SheetSide, face?: number, otherFace?: number, samples?: number): Continuity;
  /** How well the two faces of edge `edge` meet along it (a square crease reads an angle of pi/2). */
  edgeContinuity(edge: Edge | number, samples?: number): Continuity;
  /** Face `face` faired within `tolerance` as a sheet of its own (its `sheetError` set): `controls` null on its own net raised to `degree`, `[nU, nV]` a uniform net; `keep` one level for every side or per side (null free, 0 position, 1 tangent, 2 curvature); `noInflection` holds those isocurves from turning over. */
  faired(tolerance?: number | null, degree?: number, controls?: [number, number] | null, keep?: SheetKeep, noInflection?: 'u' | 'v' | 'uv' | null, face?: number): Solid;
  /** Where face `face`'s Gaussian and mean curvature change sign, on a `samples`-step grid each way. */
  curvatureTurns(face?: number, samples?: number): CurvatureTurns;
  /** The worst kink of the highlight lines crossing edge `edge`, at `samples` points along it. */
  highlightKink(edge: Edge | number, samples?: number): HighlightKink;
  /** Faces `faces` drafted to `angle` (radians, the new draft angle, positive where a face looks partly along the pull) against `plane`'s z about the neutral plane through its origin; throws `draft: ...`. */
  draft(faces: FaceIds | number, plane: FrameLike, angle: number, tolerance?: number | null, progress?: Progress | CallOptions | null): Solid;
  /** Faces `faces` drafted both ways from the neutral plane `plane`: above it to `above` against +z, below it to `below` against -z. */
  draftTwoSided(faces: FaceIds | number, plane: FrameLike, above: number, below: number, tolerance?: number | null, progress?: Progress | CallOptions | null): Solid;
  /** The whole body drafted about the planar parting line through `edges` (square to `pull`; Onshape's opBodyDraft): walls above it to `above` against +pull, below it to `below` against -pull (radians); throws `body_draft: ...`. */
  bodyDraft(edges: EdgeIds, pull: Point3, above: number, below: number, tolerance?: number | null): Solid;
  /** The point of face `face` nearest `point` and the draft angle there against `pull`. */
  draftAngleAt(face: number, point: Point3, pull: Point3): DraftPoint;
  /** Every face's draft against `pull`, one `FaceDraft` per face in face order; `threshold` in radians (1 degree by default). */
  draftAnalysis(pull: Point3, threshold?: number, tolerance?: number | null): FaceDraft[];
  /** Edge flanges on `edges` of a sheet body's broad face, each turned `angle` (> 0 up) and `length` high, bent at `rule`'s radius; `offsets` `[start, end]` in from the edge's ends (null: full length); throws `sheet_flange: ...`. */
  sheetFlange(edges: Iterable<Edge | number>, angle: number, length: number, rule: SheetRule, offsets?: [number, number] | null, tolerance?: number | null): Solid;
  /** Hems on `edges`: `length` the lip (unused by a rope hem), `gap` the gap inside (0: the thickness; a rope hem's rod), `angle` a rolled hem's turn (0: 1.5 pi); throws `sheet_hem: ...`. */
  sheetHem(edges: Iterable<Edge | number>, kind: HemKind, length: number, rule: SheetRule, gap?: number, angle?: number, tolerance?: number | null): Solid;
  /** A bend on the line through two points `line` across flat broad face `face`, the material on the line's left turned `angle`; throws `sheet_fold: ...`. */
  sheetFold(face: number, line: [Point3, Point3] | ArrayLike<number>, angle: number, rule: SheetRule, tolerance?: number | null): Solid;
  /** Rips along sharp wall edges: a slot `gap` wide (0: a tenth of the wall), so `sheetConvert` can lay it flat; throws `sheet_rip: ...`. */
  sheetRip(edges: Iterable<Edge | number>, gap?: number, tolerance?: number | null): Solid;
  /** A shelled solid of constant thickness made sheet metal from `fixedFace`, every sharp edge a bend of `rule`'s radius; throws `sheet_convert: ...`. */
  sheetConvert(fixedFace: number, rule: SheetRule, tolerance?: number | null): Solid;
  /** `rule`'s corner relief cut at every corner where two bend zones end close together. */
  sheetCornerRelief(rule: SheetRule, tolerance?: number | null): Solid;
  /** A rip from `a` to `b` on flat broad face `face`: a slot `gap` wide (0: a tenth of the thickness) through that wall only, an end on the outline breaking through; throws `sheet_rip_points: ...`. */
  sheetRipPoints(face: number, a: Point3, b: Point3, gap?: number, tolerance?: number | null): Solid;
  /** The wall under broad face `face` (flat or a bend) removed through the thickness; throws `sheet_rip_face: ...`. */
  sheetRipFace(face: number, tolerance?: number | null): Solid;
  /** Two walls joined by a bend of `rule`'s radius at outline edges `edgeA` and `edgeB` (a wall's broad face meeting its square end), outer mould line kept; throws `sheet_join: ...`. */
  sheetJoin(edgeA: Edge | number, edgeB: Edge | number, rule: SheetRule, tolerance?: number | null): Solid;
  /** Rounds of `radius` on thickness `edges`, laid into the flat pattern (cut on a convex corner, filled on a concave one); throws `sheet_fillet: ...`. */
  sheetFillet(edges: Iterable<Edge | number>, radius: number, rule: SheetRule, tolerance?: number | null): Solid;
  /** Chamfers `distance` along both sides on thickness `edges`, as `sheetFillet`; throws `sheet_chamfer: ...`. */
  sheetChamfer(edges: Iterable<Edge | number>, distance: number, rule: SheetRule, tolerance?: number | null): Solid;
  /** A jog on flat broad face `face` along the line through two points `line`: the far material set `offset` off by two bends of `rule`'s radius turned `angle` (0: a right angle) and back; `dimension` what the offset measures; with `fixedLength` the far end stays and the flat grows; throws `sheet_jog: ...`. */
  sheetJog(face: number, line: [Point3, Point3] | ArrayLike<number>, offset: number, rule: SheetRule, angle?: number, dimension?: JogDimension,
    fixedLength?: boolean, tolerance?: number | null): Solid;
  /** Closed corners where two right-angle flanges off one wall meet square, as `closure` says, `gap` apart (0: the rule's miter gap); no `faces`: every corner; throws `sheet_close_corners: ...`. */
  sheetCloseCorners(rule: SheetRule, closure?: SheetClosure, faces?: Iterable<number>, gap?: number, tolerance?: number | null): Solid;
  /** A formed feature `kind` pressed into flat broad face `face` at `point`, its length along `direction`; `depth` > 0 out of the face, < 0 into it; throws `sheet_form: ...`. */
  sheetForm(face: number, point: Point3, direction: Point3, kind: Exclude<FormKind, 'gusset' | 'punch'>, rule: SheetRule, width: number, depth: number,
    length?: number, radius?: number, tolerance?: number | null): Solid;
  /** Stiffening gussets across the bend whose face is `face` (either cylinder): the first `at` along the bend's line, then `count - 1` more every `spacing`, each `width` across its foot pushing the bend's outside corner in by `depth`, its sides leaning `draft` (radians) or with `rounded` a half-round crest; throws `sheet_gusset: ...`. */
  sheetGusset(face: number, at: number, rule: SheetRule, width: number, depth: number, draft?: number, rounded?: boolean, count?: number, spacing?: number,
    tolerance?: number | null): Solid;
  /** A form punched into flat broad face `face` by the tool body `tool` standing on it, the tool's faces in `removal` cut open; `FlatPattern.forms` lists it as a `'punch'`; throws `sheet_punch: ...`. */
  sheetPunch(face: number, tool: Solid, rule: SheetRule, removal?: Iterable<number>, tolerance?: number | null): Solid;
  /** Whether the body is sheet metal: two broad sides of constant thickness, flat faces and cylindrical bends. */
  isSheetMetal(tolerance?: number | null): boolean;
  /** The faces of every bend, two a bend; throws for a body that is not sheet metal. */
  sheetBendFaces(tolerance?: number | null): number[];
  /** The body read as sheet metal from `fixedFace` (null: its largest flat broad face); throws `sheet_info: ...`. */
  sheetInfo(fixedFace?: number | null, tolerance?: number | null): SheetInfo;
  /** The body unfolded from flat broad face `fixedFace` under `rule`, every bend laid flat at its allowance -- or at the bend table's value (`bendTable`, else the rule's), each bend's own `overrides` over both; throws `flat_pattern: ...` (`flat_pattern_with: ...` with a table or overrides). */
  flatPattern(fixedFace: number, rule: SheetRule, tolerance?: number | null, bendTable?: BendTable | null, overrides?: Iterable<BendOverride>): FlatPattern;
  /** A cosmetic fillet weld of leg `size` along concave edge `edge` (a line or a circle), and its length; throws `weld_bead: ...`. */
  weldBead(edge: Edge | number, size: number): WeldBead;
  /** The rigid motion carrying this body onto `other` as twelve numbers (a frame), or null when they are not the same body within `tolerance`. */
  coincidenceTransform(other: Solid, tolerance?: number | null): number[] | null;
  /** Faces `faces` (null: all) laid flat in the xy plane, `curves` and `points` following; throws `unroll: ...`. */
  unroll(faces?: Iterable<number> | null, curves?: Iterable<NurbsCurve>, points?: Iterable<Point3>, explode?: boolean, tolerance?: number | null): Unrolled;
  /** Faces `faces` (null: all) laid flat in the xy plane with the least distortion, developable or not, `curves` and `points` following; throws `squish: ...`. */
  squish(faces?: Iterable<number> | null, curves?: Iterable<NurbsCurve>, points?: Iterable<Point3>, explode?: boolean, deformation?: SquishDeformation,
    preserveBoundary?: boolean, tolerance?: number | null): Squished;
  /** Where `p` lies against face `face`: its nearest point of the face and `where` -- inside, on the boundary (within `tolerance` of an edge or vertex) or off. `tolerance` undefined or null: the solid's effective tolerance. Fusion's `isPointOnFace`, Rhino's `IsPointOnFace`. */
  facePoint(face: number, p: Point3, tolerance?: number | null): FacePoint;
  /** A point strictly inside face `face`'s trims, on its surface -- Fusion's `pointOnFace`. */
  faceInnerPoint(face: number): FacePoint;
  /** The nearest point to `p` of edge `edge` on its own curve over its range, `on` where it is within `tolerance` (undefined or null: the solid's effective tolerance). */
  edgePoint(edge: Edge | number, p: Point3, tolerance?: number | null): EdgePoint;
  /** A point on edge `edge`: its curve at the middle of its range -- Fusion's `pointOnEdge`. */
  edgeInnerPoint(edge: Edge | number): EdgePoint;
  /** `[width, height]` of the rectangle face `face` would flatten to (Rhino's `GetSurfaceSize`). */
  faceSize(face: number): [number, number];
  /** How edge `edge`'s two faces meet along it, at `samples` points (16 at fewest); `angularTolerance` undefined or null: the solid's declared angle, else the option `tolerance.angular`. */
  edgeConvexity(edge: Edge | number, angularTolerance?: number | null, samples?: number): EdgeConvexity;
  /** Every edge's convexity kind, in `edges()`' order. */
  edgesConvexity(angularTolerance?: number | null): Convexity[];
  /** Face `face` and every face reached from it across smooth edges, breadth first (Fusion's `tangentiallyConnectedFaces`). */
  tangentFaces(face: number, angularTolerance?: number | null): number[];
  /** Edge `edge` and every edge reached from it through vertices where the curves run on with the same tangent, in the order found (Fusion's `tangentiallyConnectedEdges`). */
  tangentEdges(edge: Edge | number, angularTolerance?: number | null): number[];
  /** The faces in groups joined smoothly, each ascending, the groups in the order of their lowest face (Rhino's `GetTangentConnectedComponents`). */
  tangentFaceGroups(angularTolerance?: number | null): number[][];
  /** The angle between this solid's `kind` `index` and `other`'s `otherKind` `otherIndex` (`other` may be this solid). Fusion's `measureAngle`. */
  angleTo(kind: AngleEntity, index: Edge | number, other: Solid, otherKind: AngleEntity, otherIndex: Edge | number): Angle;
  /** Face `face`'s smallest radius of curvature (Infinity for a plane), signed curvature, where and its direction; a grid of `samples` steps each way where no closed form answers. Fusion's `MinimumRadiusAnalyses`. */
  faceMinimumRadius(face: number, samples?: number): MinimumRadius;
  /** Face `face`'s exact curvature at its nearest point to `point`, signed about the outward normal (a ball's outside positive). */
  faceCurvatureAt(face: number, point: Point3): FaceCurvature;
  /** Face `face`'s curvature over a `samples` x `samples` grid inside its trims (0: 32). */
  faceCurvatureMap(face: number, samples?: number): FaceCurvatureMap;
  /** Face `face`'s slope against `direction`: the range of the angle (radians) between its outward normal and the direction. */
  faceSlope(face: number, direction: Point3, samples?: number): FaceSlope;
  /** How far `points` stand off face `face`, signed by its outward normal; `within` counts those within `tolerance` (null: effective). */
  pointsDeviation(face: number, points: Iterable<Point3>, tolerance?: number | null): FaceDeviation;
  /** How far face `face` stands off `other`'s face `otherFace`, and the largest angle between their normals. */
  facesDeviation(face: number, other: Solid, otherFace: number, samples?: number, tolerance?: number | null): FaceDeviation;
  /** Face `face`'s tangent plane at `t` (0 to 1) along its edge `edge`. */
  faceTangentPlaneAtEdge(face: number, edge: Edge | number, t?: number): EdgeTangentPlane;
  /** The face as a sheet of its own, its side bent to meet `other`'s at G`level` (0, 1 or 2). */
  match(side: SheetSide, other: Solid, otherSide: SheetSide, level?: number, face?: number, otherFace?: number): Solid;
  /** This sheet cut along `curve`, nothing removed. */
  splitByCurve(curve: NurbsCurve, direction?: Point3 | null, tolerance?: number | null): Solid;
  /** This sheet cut along `curve` and one side thrown away. */
  trimByCurve(curve: NurbsCurve, keep?: TrimKeep, direction?: Point3 | null, tolerance?: number | null): Solid;
  /** `section` (a curve in z = 0 from the origin) swept along naked `edges` on the face's frame: x outward, y along the normal; sewn on with `join`. */
  flange(edges: Iterable<Edge | number>, section: NurbsCurve, tolerance?: number | null, join?: boolean): Solid;
  /** Naked `edges` slid along `direction` to their first hits on `target`: one wall per edge, sewn on with `join`. */
  extrudeTo(edges: Iterable<Edge | number>, direction: Point3, target: Solid, tolerance?: number | null, join?: boolean): Solid;
  /** This sheet cut along `curve`, a curve lying on it, with no direction: in each face's own parameters. */
  splitAlongCurve(curve: NurbsCurve, tolerance?: number | null): Solid;
  /** This sheet parted along `curve` into two flanged panels `gap` apart: `[left, right]`. */
  panelGap(curve: NurbsCurve, gap?: number, flange?: number, tolerance?: number | null): [Solid, Solid];
  /** This sheet with an opening recessed into it along the closed `outline`, and its face counts `[sheet, fillet, walls, pane]`. */
  recess(outline: NurbsCurve, depth: number, draft?: number, fillet?: number, pane?: boolean, tolerance?: number | null): [Solid, [number, number, number, number]];
  /** This half and its reflection across `plane` joined into one symmetric body, the half's faces first, and how well the seam meets. */
  mirrorJoin(plane: FrameLike, snap?: number, tolerance?: number | null): [Solid, SymmetryReport];
  /** This body and its copies at `transforms` (typically from `Pattern`) as one body, and what it did. */
  pattern(transforms: Iterable<Transform | MatrixLike>, tolerance?: number | null): [Solid, PatternReport];
  /** `tool` placed at each of `transforms` and cut from or joined to this body, and what it did. */
  patternFeature(tool: Solid, op: FeatureOp, transforms: Iterable<Transform | MatrixLike>, tolerance?: number | null): [Solid, PatternReport];
  /** This body drilled at `points` (one point or several), and what it did. */
  hole(points: Point3 | Iterable<Point3>, diameter: number, options?: HoleOptions): [Solid, HoleReport];
  /** The tool `hole` cuts with, from the same arguments. */
  holeTool(points: Point3 | Iterable<Point3>, diameter: number, options?: HoleOptions): Solid;
  /** This body with a dome `height` high on planar face `face` (SOLIDWORKS' InsertDome): spherical or elliptical, joined or, `inward`, cut as a dish. */
  dome(face: number, height: number, shape?: DomeShape, inward?: boolean, tolerance?: number | null, continuous?: boolean): Solid;
  /** This body with a slot (NX's slot) cut into planar face `face`: section `kind` with `dims` (one to four numbers) along a line through `centre` in `direction`, `length` long overall; throws `slot: ...`. */
  slot(face: number, centre: Point3, direction: Point3, length: number, kind: SlotKind, dims: readonly number[], tolerance?: number | null): Solid;
  /** `slot` run from where its line crosses planar face `startFace` to where it crosses `endFace` (NX's thru slot). */
  slotThrough(face: number, centre: Point3, direction: Point3, startFace: number, endFace: number, kind: SlotKind, dims: readonly number[], tolerance?: number | null): Solid;
  /** This body with a groove (NX's groove) turned round cylindrical face `face`, centred on the station `at`: section `kind` and `dims` as `slot`'s; throws `groove: ...`. */
  groove(face: number, at: Point3, kind: SlotKind, dims: readonly number[], tolerance?: number | null): Solid;
  /** `tool` copied over planar face `face` on a grid, as many copies as fit, and cut or joined (SOLIDWORKS' fill pattern), and what it did. */
  fillPattern(face: number, tool: Solid, op: FeatureOp, spacing: number, options?: FillPatternOptions): [Solid, FillReport];
  /** The solid on `point`'s side of face `face`'s whole surface, bounded to cover `reach` (OCCT's BRepPrimAPI_MakeHalfSpace). */
  halfSpace(face: number, point: Point3, reach: Solid, tolerance?: number | null): Solid;
  /** This body's faces sampled as `count` points, or `density` points per unit area, each with its face's outward normal (OCCT's BRepLib_PointCloudShape); the same seed gives the same points. */
  pointCloud(count?: number | null, density?: number | null, seed?: number | bigint, tolerance?: number | null): CloudPoint[];
  /** How far each edge's exact curve strays from each face it bounds (OCCT's BRepLib_CheckCurveOnSurface), one row an edge and face. */
  edgeDeviations(): EdgeDeviation[];
  /** The mid-surface of this thin body (SOLIDWORKS' mid-surface): the sheet halfway between its paired opposite faces, each patch's thickness, and the faces it could not match. */
  midSurface(maxThickness?: number | null, tolerance?: number | null): MidSurface;
  /** The spine of this pipe-like body from planar face `start` to planar face `end` (OCCT's BRepOffsetAPI_MiddlePath); its `fitError` is the largest distance to a section centroid. */
  middlePath(start: number, end: number, tolerance?: number | null): NurbsCurve;
  /** Where `curve` meets this solid's faces (only face `face` when given; Rhino's Intersection.CurveBrep), exact, in order along the curve; throws `solid_curve_hits: ...`. */
  curveHits(curve: NurbsCurve, tolerance?: number | null, face?: number | null): FaceHit[];
  /** Where the ray from `origin` along `direction` meets this solid's faces, `t` in units of the direction's length; throws `solid_ray_hits: ...`. */
  rayHits(origin: Point3, direction: Point3, tolerance?: number | null): FaceHit[];
  /** A point strictly inside this closed solid (Rhino's Brep.GetPointInside); throws `solid_point_inside: ...` for an open body. */
  pointInside(tolerance?: number | null): number[];
  /** This body with a screw thread cut into cylindrical face `face`, and what it did. */
  thread(face: FaceQuery, size?: string | ThreadSize | null, options?: ThreadOptions): [Solid, ThreadReport];
  /** The cutter `thread` cuts with, from the same arguments: one closed coil a start. */
  threadTool(face: FaceQuery, size?: string | ThreadSize | null, options?: ThreadOptions): Solid;
  /** This body unchanged but for a cosmetic thread recorded on face `face`. */
  cosmeticThread(face: number, size?: string | ThreadSize | null, options?: CosmeticThreadOptions): Solid;
  /** Face `face`'s cosmetic thread record, or null where it has no complete one. */
  threadRecord(face: number): ThreadRecord | null;
  /** Every face's cosmetic thread record, as `[face, record]` in face order. */
  threadRecords(): [number, ThreadRecord][];
  /** `curve`, drawn flat, laid onto face `face` (length-true, or projected from a `plane`), and what the map did. */
  wrapCurve(face: FaceQuery, curve: NurbsCurve, options?: WrapOptions): [NurbsCurve, WrapReport];
  /** `profiles`, drawn flat, laid onto face `face` as one sheet, mapped as `wrapCurve` maps. */
  wrapProfiles(face: FaceQuery, profiles: Profile | Iterable<Profile>, options?: WrapOptions): [Solid, WrapReport];
  /** This body with face `face` split along `curves`, drawn flat and laid onto it as `wrapCurve` lays them. */
  scribe(face: FaceQuery, curves: NurbsCurve | Iterable<NurbsCurve>, options?: WrapOptions): [Solid, WrapReport];
  /** This body with `profiles` embossed onto face `face`: raised `height` and joined, or recessed (`height` < 0) and cut. */
  emboss(face: FaceQuery, profiles: Profile | Iterable<Profile>, height: number, options?: EmbossOptions): [Solid, EmbossReport];
  /** The tool `emboss` joins or cuts, from the same arguments. */
  embossTool(face: FaceQuery, profiles: Profile | Iterable<Profile>, height: number, options?: EmbossOptions): [Solid, WrapReport];
  /** This body indented by `tool`: the tool offset by `clearance` cut out, a wall `thickness` thick joined where it pushes through. */
  indent(tool: Solid, clearance: number, thickness: number, options?: IndentOptions): [Solid, IndentReport];
  /** This body drilled at `points` with an advanced hole: the `near` elements from the point, the `far` ones back from the far face. */
  holeStack(points: Point3 | Iterable<Point3>, near: Iterable<HoleElement>, far?: Iterable<HoleElement>, options?: HoleStackOptions): [Solid, StackReport];
  /** The tool `holeStack` cuts with, from the same arguments. */
  holeStackTool(points: Point3 | Iterable<Point3>, near: Iterable<HoleElement>, far?: Iterable<HoleElement>, options?: HoleStackOptions): Solid;
  /** This body with a rib along `curve`, an open curve in `plane`, thickened `thickness`. */
  rib(curve: NurbsCurve, plane: FrameLike, thickness: number, options?: RibOptions): Solid;
  /** The slab `rib` joins, alone, from the same arguments. */
  ribTool(curve: NurbsCurve, plane: FrameLike, thickness: number, options?: RibOptions): Solid;
  /** This body with a revolved rib: the region `rib` would fill in the plane of the axis and `curve`, swung `angle` radians about the axis. */
  ribRevolved(curve: NurbsCurve, axisPoint: Point3, axisDirection: Point3, angle: number, options?: RibRevolvedOptions): Solid;
  /** The solid `ribRevolved` joins, alone, from the same arguments. */
  ribRevolvedTool(curve: NurbsCurve, axisPoint: Point3, axisDirection: Point3, angle: number, options?: RibRevolvedOptions): Solid;
  /** This body with a web along each of `curves` (open curves in `plane`), `thickness` thick. */
  web(curves: NurbsCurve | Iterable<NurbsCurve>, plane: FrameLike, thickness: number, options?: WebOptions): Solid;
  /** The walls `web` joins, alone, from the same arguments. */
  webTool(curves: NurbsCurve | Iterable<NurbsCurve>, plane: FrameLike, thickness: number, options?: WebOptions): Solid;
  join(other: Solid, tolerance?: number | null, progress?: Progress | CallOptions | null, merge?: boolean): Solid;
  cut(other: Solid, tolerance?: number | null, progress?: Progress | CallOptions | null, merge?: boolean): Solid;
  common(other: Solid, tolerance?: number | null, progress?: Progress | CallOptions | null, merge?: boolean): Solid;
  joinAsync(other: Solid, tolerance?: number | null, progress?: Progress | CallOptions | null): Promise<Solid>;
  cutAsync(other: Solid, tolerance?: number | null, progress?: Progress | CallOptions | null): Promise<Solid>;
  commonAsync(other: Solid, tolerance?: number | null, progress?: Progress | CallOptions | null): Promise<Solid>;
  splitSheet(tool: Solid, tolerance?: number | null, progress?: Progress | CallOptions | null): Solid;
  /**
   * This solid and `other` as one non-manifold body that keeps every piece: its regions are this
   * solid less `other`, the two together and `other` less this one. The manifold verbs refuse it;
   * take its cells with `regions` and `regionSolid`.
   */
  merge(other: Solid, tolerance?: number | null, progress?: Progress | CallOptions | null): Solid;
  /** The regions of space this solid's faces bound, region 0 the infinite one. */
  regions(): Region[];
  /** Finite region `region` (an index into `regions()`, a whole number from 0 to 4294967295) as a closed solid of its own. */
  regionSolid(region: number): Solid;
  /** `solids` glued into one with no boolean run (OCCT's BOPAlgo_GlueFull): the whole faces they share dropped; throws `glue: ...`. */
  static glue(solids: Iterable<Solid>, tolerance?: number | null): Solid;
  /** `targets` combined with `tools` in one kernel call: a join gives one body, a cut or common one per target; throws `boolean_many: ...` naming every failed body. */
  static booleanMany(targets: Iterable<Solid>, tools?: Iterable<Solid>, op?: BooleanManyOp, tolerance?: number | null): Solid[];
  /** `solids` side by side as one solid, no boolean and nothing compared (OCCT's TopoDS_Compound): its bodies are its `lumps()`, its volume the sum; throws `compound: ...`. */
  static compound(solids: Iterable<Solid>): Solid;
  /** `solids` as one compsolid (OCCT's TopoDS_CompSolid): each shared face kept once as the wall between two cells; throws `compsolid: ...`. */
  static compsolid(solids: Iterable<Solid>, tolerance?: number | null): Solid;
  /** How many cells this body holds: 1 for an ordinary solid, one per solid of a compsolid, one per cell of a merge. */
  cellCount(): number;
  /** Cell `index` (`0 .. cellCount()`) as a closed solid of its own; throws `cell: ...` past the count. */
  cell(index: number): Solid;
  /** Every cell, as `cell(i)` for each `i`. */
  cells(): Solid[];
  /** The pieces of `curves` inside (`'common'`) or outside (`'cut'`, `'join'`) this closed solid; throws `curves_boolean: ...`. */
  curvesBoolean(curves: Iterable<NurbsCurve>, op?: 'join' | 'cut' | 'common', tolerance?: number | null): NurbsCurve[];
  /** This solid made periodic (OCCT's BOPAlgo_MakePeriodic, trimmed) along each axis whose `period` is above 0, one period from `first`; throws `make_periodic: ...`. */
  makePeriodic(period: Point3, first?: Point3, tolerance?: number | null): Solid;
  /** `counts[k]` copies of this solid `period[k]` apart along x, y and z, glued where they share whole faces; throws `repeat: ...`. */
  repeat(period: Point3, counts: [number, number, number], tolerance?: number | null): Solid;
  /**
   * Where this solid's faces cross or coincide with `other`'s: chains along the curves the faces
   * meet on (one per face pair per branch -- join them by matching ends) and overlaps where a face
   * pair coincides. Neither solid is changed; no crossing is an empty result.
   */
  intersect(other: Solid, tolerance?: number | null, progress?: Progress | CallOptions | null): Intersection;
  /**
   * Where this solid passes through itself, at `tolerance`: `intersect`'s result with this solid
   * on both sides, never along its own edges and vertices (a clean solid is an empty result). A
   * chain on one face is that face folding through itself, with no curve.
   */
  selfIntersections(tolerance?: number | null, progress?: Progress | CallOptions | null): Intersection;
  /**
   * What is wrong with this solid (and `other`, if given) as the arguments of `operation`, at
   * `tolerance` -- OCCT's `BRepAlgoAPI_Check`. Each argument is checked alone (no faces, features
   * smaller than `tolerance`, loose edges, where it passes through itself); `operation` adds what
   * that verb refuses each argument for (a boolean wants both closed, a split or trim its tool, a
   * merge closed manifolds of analytic faces); with `other`, the sub-shapes of the two a boolean
   * would merge or struggle with come too (`merge_vertex`, `merge_edge`, `merge_face`,
   * `tangent_face`). An empty array is a valid pair; nothing is changed. `progress` hears
   * `health`, `curve_on_surface` and `continuity`, then `mesh`, `cull`, `cross`, `snap` and
   * `curve`; with `other`, `pairs`. Throws for an unknown operation or a `tolerance` not
   * positive and finite.
   */
  check(other?: Solid | null, operation?: CheckOperation | null, tolerance?: number | null, progress?: Progress | CallOptions | null): Finding[];
  /**
   * `check` as `Diagnostics`: one entry per finding, in order, its `code` the finding's kind
   * (`open`, `self_intersection` and the other refusals errors, the rest warnings), `faces` and
   * `edges` those the finding names. Same arguments and refusals as `check`.
   */
  checkDiagnostics(other?: Solid | null, operation?: CheckOperation | null, tolerance?: number | null, progress?: Progress | CallOptions | null): Diagnostics;
  /**
   * Where `profile`, placed on `frame`, pierces this solid's faces, and the pieces its loops cut
   * into, as a `SolidHits`. Neither is changed.
   *
   * A point hit lies within `tolerance` of the segment's exact curve and of the face's exact
   * surface, inside the face's trim; its profile spot (`aStart`: loop, segment, t) and face spot
   * (`bStart`: face, u, v) evaluate to the point within `tolerance`; `touch` where the curve's
   * tangent lies within 1e-3 (sine) of the surface's tangent plane there (a graze), false at a
   * crossing. A run is a stretch of one segment lying within `tolerance` of one face and inside
   * it, longer than `tolerance`. Hits within `tolerance` of each other merge (a hit at a segment
   * join reported once, as `(k, t = 1)`; a closed loop's closing join reads `(0, 0)`).
   * Every point is in world space (the frame applied).
   *
   * Pieces only for a closed body -- an open body has none -- in loop order, covering every loop
   * exactly; a piece's spots read a segment join as the next segment's start `(k + 1, 0)`, and an
   * open chain runs from `(0, 0)` to `(n - 1, 1)`; a loop no hit cuts is one closed piece.
   * `inside` by the piece middle's winding number over the body's mesh; a piece lying on the
   * surface is inside. Known limit: a segment passing within `tolerance` of a face without
   * crossing its mesh can be missed (near-tangent grazes).
   *
   * `progress(phase, done, total)` hears `mesh`, `cull`, `hits` and `pieces`. Throws
   * `BuildError` for a `tolerance` not positive and finite, a solid with no faces or that meshes
   * to nothing, a profile with no segments, or a free-form segment that is not an evaluable
   * NURBS curve.
   */
  hits(profile: Profile, frame: FrameLike, tolerance?: number | null, progress?: Progress | CallOptions | null): SolidHits;
  splitSheetAsync(tool: Solid, tolerance?: number | null, progress?: Progress | CallOptions | null): Promise<Solid>;
  /** How many faces this solid has: the ids `faces()` and the face calls run over. */
  readonly faceCount: number;
  /** Every face, as a `Query` bound to this solid. */
  faces(): Query;
  /** Every edge (the `fillet` table's ids), as a `Query` bound to this solid. */
  edges(): Query;
  /** Every vertex (`vertexRef`'s ids), as a `Query` bound to this solid. */
  vertices(): Query;
  faceKind(face: number): string;
  /** The solid's exact box, in `double`, with no mesh: its edges' and curved faces' own extremes, tight (`boundsAt` is a mesh's box). */
  readonly bounds: [number[], number[]];
  /** `bounds` in `double`: exact far from the origin. */
  readonly bounds64: [number[], number[]];
  boundsAt(tolerance: number): [number[], number[]];
  /** `boundsAt` in `double`, from the same tessellation's own unnarrowed positions. */
  boundsAt64(tolerance: number): [number[], number[]];
  leakedEdges(tolerance?: number | null): number;
  unpairedEdges(tolerance?: number | null): number;
  isWatertight(tolerance?: number | null): boolean;
  readonly manifold: Manifold;
  /** The radius of the round face `face` belongs to (a fillet's face `unfillet` can take back), 0 where it is none; throws for a face the solid does not have. */
  faceRoundRadius(face: number): number;
  /** The distance of the chamfer face `face` belongs to (a bevel `unchamfer` can take back), 0 where it is none; throws for a face the solid does not have. */
  faceChamferDistance(face: number): number;
  /** The edges as rational cubic Béziers, sixteen numbers each (`x y z w` per control point): exact where the curve has a Bézier form, flattened within `tolerance` elsewhere (null: the effective tolerance). */
  edgeBeziers(tolerance?: number | null): Float64Array;
  /** The curved faces' isoparametric curves as rational cubic Béziers, sixteen numbers each, `density` interior lines each way; a flat face draws none. */
  isocurveBeziers(density?: number, tolerance?: number | null): Float64Array;
  /**
   * What this solid measures, per unit density, each figure beside a bound on its own error.
   * `accuracy` is relative and 0 asks for the library's default.
   */
  mass(accuracy?: number, options?: CancelOptions | null): Mass;
  /** This closed solid's box on its principal axes; `accuracy` 0 or less asks for the box's own default, 1e-5. */
  orientedBox(accuracy?: number): OrientedBox;
  /** The box of least volume found holding this body, in any orientation (open bodies too), as an `OrientedBox`, largest extent first; `accuracy` 0 or less: 1e-4 of the diagonal; throws `minimal_box: ...`. */
  minimalBox(accuracy?: number): OrientedBox;
  /** The length of edge `edge` (an index into `edges()`), measured to the relative `accuracy` (0: the default). */
  edgeLength(edge: number, accuracy?: number): Length;
  /** Face `face`'s exact area to the relative `accuracy` (0: the default), measured as `mass` measures a body, so the faces' areas add up to the body's. */
  faceArea(face: number, accuracy?: number): FaceArea;
  /** The faces `faces` as one thin shell of unit areal density, to the relative `accuracy` (0: the default): area, centroid, inertia, principal moments, axes and radii, each beside its error. Throws for no faces, a face past the end or named twice. */
  facesMass(faces: Iterable<number>, accuracy?: number): AreaMass;
  /** The edges `edges` (`Edge` objects or indices) as one wire of unit length density, each over its own curve range, to the relative `accuracy` (0: the default): `NurbsCurve.mass`'s figures for a set of edges. Throws for no edges, an edge past the end or named twice, an edge with no exact curve. */
  edgesMass(edges: Iterable<Edge | number>, accuracy?: number): LengthMass;
  /** The point of edge `edge` `s` along it from the start of its curve range; `accuracy` 0 or less asks for the default. */
  edgePointAtLength(edge: number, s: number, accuracy?: number): At;
  /** Edge `edge` in `n` (1 to 1,000,000) pieces of equal arc length: `n + 1` samples, or `n` for a closed edge. */
  edgeDivideByCount(edge: number, n: number, accuracy?: number): At[];
  /** Edge `edge` every `step` of arc length; the short last piece is kept. */
  edgeDivideByLength(edge: number, step: number, accuracy?: number): At[];
  /** Where `point` is: inside, outside, or on within `tolerance` (0.05 by default) of the boundary. Meshes every call. */
  contains(point: Point3, tolerance?: number | null): Containment;
  /** A `Classifier` for this closed solid at `tolerance` (0.05 by default): meshed once, asked point after point. */
  classifier(tolerance?: number | null): Classifier;
  /** The closest points between this solid's boundary and `other`'s, to `tolerance` (0.05 by default); this solid is side `a`. `progress` hears 'meshing', 'pruning' and 'refining'; over the wasm it is never called. */
  closest(other: Solid, tolerance?: number | null, progress?: Progress | CallOptions | null): Closest;
  /** The nearest point of this solid's boundary to `p`, or null beyond `maxDistance` (undefined, null, NaN or Infinity: no limit). `tolerance` undefined, null, 0 or NaN is unset (the solid's effective tolerance); it sizes the mesh search only: a `refined` false answer is within `[d - 2/3 tolerance, d + tolerance]` of the true distance `d`. Meshes every call. */
  closestPoint(p: Point3, maxDistance?: number | null, tolerance?: number | null): PointFoot | null;
  /** A `Projector` for this solid at `tolerance` (undefined, null, 0 or NaN: unset): meshed once, asked point after point. */
  projector(tolerance?: number | null): Projector;
  /** This solid's measuring tessellation as a `TriangleMesh` (within a third of `tolerance` of the surface; undefined, null, 0 or NaN: unset): answers against it are exact for the mesh, not for the body. A copy: it answers on after this solid is closed. */
  triangleMesh(tolerance?: number | null): TriangleMesh;
  /** Face `face`'s surface, its trims ignored, as an exact `NurbsSurface`: a NURBS face as it is (clamped if it came unclamped); a cylinder, cone, sphere or torus in its exact rational form over a range that covers the face; a plane as the bilinear patch over the rectangle its trims span. `(u, v)` are the NURBS's own parameters. A copy: it answers on after this solid is closed. Throws for a face out of range or a surface with no exact NURBS form. */
  faceSurface(face: number): NurbsSurface;
  /** The net `moveFacePoles` moves on face `face` with the same grid: the face read as its exact NURBS over its own edges' parameter box, its degree raised to at least `degreeU`, `degreeV` and its spans split to at least `spansU`, `spansV` (0 leaves one as it is). Pole `(i, j)` is control point `i * countV + j`. Throws for a face out of range, a surface with no exact NURBS form, a degree above 9 or more than 256 spans. */
  facePoles(face: number, degreeU?: number, degreeV?: number, spansU?: number, spansV?: number): NurbsSurface;
  /** The nearest point to `p` of face `face` alone, inside its trims or on its boundary: exact, always `refined`. */
  faceClosestPoint(face: number, p: Point3): PointFoot;
  /** The nearest point to `p` of edge `edge` (an index into `edges()`, or the `Edge`) on its own curve over its range. Exact. */
  edgeClosestPoint(edge: number | Edge, p: Point3): EdgeFoot;
  /** The nearest points of `curve` and this solid's boundary (`crossing` true, distance 0, where the curve passes through it: the earliest crossing in `t`), or null beyond `maxDistance` (undefined, null, NaN or Infinity: no limit). `tolerance` undefined, null, 0 or NaN is unset (the solid's effective tolerance); a `refined` false answer is within `[d - 2/3 tolerance, d + tolerance]` of the true distance `d`. Meshes every call. */
  curveClosestPoints(curve: NurbsCurve, maxDistance?: number | null, tolerance?: number | null): CurveBodyFoot | null;
  /** This solid's box at `tolerance`: its boolean mesh, padded by twice that -- the
   *  broad phase's own bound (`Collider` builds one per part at construction). */
  boundsBox(tolerance?: number | null): Box;
  /** One thickness for face `face` of this solid alone, on a `ThicknessGauge` meshed at `tolerance` (0.01 by default), used once and freed; null where nothing is found. `maximum` has no default. */
  thicknessAtFace(face: number, options: ThicknessAtFaceOptions & { tolerance?: number | null }): FaceThickness | null;
  mesh(tolerance?: number | null, options?: CancelOptions | null): SolidMesh;
  /** `mesh` in `double`, from the same tessellation cache -- unnarrowed positions/normals. */
  mesh64(tolerance?: number | null): SolidMesh64;
  meshAsync(tolerance?: number | null): Promise<SolidMesh>;
  meshAsync64(tolerance?: number | null): Promise<SolidMesh64>;
  edgePolylines(tolerance?: number | null): Float32Array[];
  /** A colour per polyline of `edgePolylines(tolerance)`, as drawn: [r, g, b], or null for a polyline
   *  on no coloured edge; an empty array where the solid has no edge paint at all. Fills the solid's
   *  cache at `tolerance`, as `edgePolylines` does. */
  edgePolylineColours(tolerance?: number | null): Array<[number, number, number] | null>;
  /**
   * This solid meshed for a solver, as a `FemMesh` **owned by the caller**: `free()`
   * it, or `using` it. `tolerance` and `maxSize` default to `FemOptions::default()`'s
   * own **0.01 and 0**, not the 0.05 every other tolerance here takes; `placement` is a
   * `Frame` or **twelve** numbers, where the reader's `Node.femMesh` takes sixteen
   * column-major. `progress` hears `'meshing'` and `'welding'`. No unlicensed notice
   * here -- `FemMesh.mshText` and `FemMesh.saveMsh` print it.
   */
  femMesh(tolerance?: number, maxSize?: number, placement?: FrameLike | null, progress?: Progress | CallOptions | null): FemMesh;
  /**
   * `schema`: null/undefined (the kernel's built-in AP203); the path of a schema file
   * (no newline in it, naming an existing file), read and sent as EXPRESS text; the
   * bare name of a built-in schema (case-insensitive, e.g.
   * `"AP242_MANAGED_MODEL_BASED_3D_ENGINEERING_MIM_LF"` -- an unknown name throws
   * `BuildError`); or a custom schema's own EXPRESS text.
   */
  stepText(schema?: string | null, unit?: Unit): string;
  stepAsync(schema?: string | null, unit?: Unit): Promise<string>;
  step(path: string, schema?: string | null, unit?: Unit): void;
  /** The solid as ACIS SAT text: analytic surfaces as their own records, splines and swept surfaces as exact NURBS. */
  satText(unit?: Unit): string;
  satAsync(unit?: Unit): Promise<string>;
  /** `satText` written to `path` by the library itself. */
  sat(path: string, unit?: Unit): void;
  /** The solid as a Rhino `.3dm`'s bytes: its exact brep, named and coloured as the solid is; see `rhino3dmBytes`. */
  rhino3dmBytes(unit?: Unit): Buffer;
  /** `rhino3dmBytes` written to `path` by the library itself. */
  write3dm(path: string, unit?: Unit): void;
  /** This solid as OCCT `.brep` text: exact surfaces and curves, a curve in
   *  each face's own parameters for every edge, no unit declared. */
  brepText(): string;
  /** `brepText()` written to `path` by the library itself. */
  brep(path: string): void;
  /** This solid's own wireframe as SVG text, from the camera `options` describes. */
  svgText(options?: SvgOptions): string;
  svgAsync(options?: SvgOptions): Promise<string>;
  /** `svgText` written to `path` by the library itself. */
  svg(path: string, options?: SvgOptions): void;
  /**
   * Where this solid's surfaces turn away from the eye (the camera `options` describes), as rational
   * cubic Beziers in `double`: `points` is twelve numbers a curve (four control points, x y z),
   * `weights` four. Copied out of the library's own block, which is released before this returns.
   * `count` 0 with empty arrays for a body with no silhouette (not an error); `BuildError` for a
   * refused option or a body with no measurable geometry.
   */
  silhouetteBeziers(options?: SvgOptions): SilhouetteCurves;
  /** An `RTree` over this solid's faces: one entry per face, its id the face index, its box holding the face (grown by a thousandth of the solid's extent). The tree outlives the solid. */
  faceTree(): RTree;
  faceFrame(face: FaceQuery): number[];
  /** The solid's shells (sets of faces joined through shared edges): `kind`, `faces`. A wire body has none. */
  readonly shells: Shell[];
  /** The shell face `face` is on (an index into `shells`). */
  faceShell(face: FaceQuery): number;
  /** The loops bounding face `face`, in the brep's order, with their coedges and edges. */
  faceLoops(face: FaceQuery): Loop[];
  /** The vertices on edge `edge` in order along it. */
  edgeVertices(edge: number | Edge | Query): number[];
  /** The edges with vertex `vertex` on them, ascending. */
  vertexEdges(vertex: number | Query): number[];
  faceFlags(face: FaceQuery): FaceFlags;
  edgeFlags(edge: number | Edge | Query): EdgeFlags;
  /** The edges bounding face `face`, ascending (Rhino's `BrepFace.AdjacentEdges`). */
  faceEdges(face: FaceQuery): number[];
  /** The faces sharing an edge with face `face`, ascending, the face itself left out. */
  faceAdjacentFaces(face: FaceQuery): number[];
  /** The faces with vertex `vertex` on one of their edges, ascending. */
  vertexFaces(vertex: number | Query): number[];
  /** The coedges on the same edge as a coedge (a `Coedge`, or its face, loop and coedge index), as `[face, loop, coedge]`. */
  coedgePartners(coedge: Coedge): CoedgeAddress[];
  coedgePartners(face: FaceQuery, loop: number, coedge: number): CoedgeAddress[];
  /** Every `what` under `under` numbered `index` (OCCT's `TopExp::MapShapes`): a number each, `[face, loop]` for a loop, `[face, loop, coedge]` for a coedge. */
  topologyCollect(what: 'loop' | 4, under: TopoKind | number, index?: number): [number, number][];
  topologyCollect(what: 'coedge' | 5, under: TopoKind | number, index?: number): CoedgeAddress[];
  topologyCollect(what: TopoKind | number, under: TopoKind | number, index?: number): number[];
  /** Whether face `face` and face `otherFace` of `other` lie on the same surface, overlapping or not. */
  facesSameSurface(face: FaceQuery, other: Solid, otherFace: FaceQuery): boolean;
  /** Whether face `face` and face `otherFace` of `other` are coincident: on the same surface and overlapping over some area. */
  facesCoincident(face: FaceQuery, other: Solid, otherFace: FaceQuery): boolean;
  /** How edge `edge`'s faces meet at parameter `t` of its curve's range (Rhino's `BrepEdge.ConcavityAt`): `[kind, signed angle]`; `angularTolerance` null: the solid's declared angle. */
  edgeConvexityAt(edge: number | Edge | Query, t: number, angularTolerance?: number | null): [Convexity, number];
  /** Whether edge `edge` is between exactly two faces and smooth all along (Rhino's `BrepEdge.IsSmoothManifoldEdge`). */
  edgeIsSmoothManifold(edge: number | Edge | Query, angularTolerance?: number | null): boolean;
  /** Face `face`'s surface as data (Fusion's `BRepFace.geometry`): kind, frame, radii, a swept face's profile, a NURBS face's surface. Throws `BuildError` (`face_geometry: ...`). */
  faceGeometry(face: number): Surface;
  /** The least distance between a chosen entity of this solid and one of `other` (this solid again for two of its own); each side a kind and its index (ignored for a body). `tolerance` null: the effective tolerance. Throws `BuildError` (`entity_distance: ...`). */
  entityDistance(kindA: EntityKind | number, indexA: number | Edge, other: Solid, kindB: EntityKind | number, indexB: number | Edge, tolerance?: number | null): EntityDistance;
  /** The plane through straight edge `edge` at `angle` radians to flat face `face`'s plane (null: the first flat face on the edge); origin the edge's start, x along it. */
  frameAtAngle(edge: number | Edge, angle: number, face?: number | null): Frame;
  /** The plane tangent to face `face` where it comes nearest `point`, z the outward normal. */
  frameTangent(face: number, point: Point3): Frame;
  /** The plane through two straight edges that cross or run parallel; origin `edgeA`'s start, x along it. */
  frameThroughEdges(edgeA: number | Edge, edgeB: number | Edge): Frame;
  /** The plane square to edge `edge` at arc length `length` from its start, z the tangent. */
  frameNormalToEdge(edge: number | Edge, length: number): Frame;
  /** The axis of a cylinder, cone, torus or revolution face. Throws `BuildError` (`axis_of_face: ...`) for any other kind. */
  axisOfFace(face: number): Ray;
  /** A straight edge's line, or a circular or elliptical edge's axis through its centre. */
  axisOfEdge(edge: number | Edge): Ray;
  /** The outward normal of face `face` where it comes nearest `point`. */
  axisNormal(face: number, point: Point3): Ray;
  /** Where two edges meet (straight edges: their infinite lines, within `tolerance`; null: the effective tolerance). Throws `BuildError` (`point_edge_edge: ...`) for parallel lines and edges that do not meet. */
  pointEdgeEdge(edgeA: number | Edge, edgeB: number | Edge, tolerance?: number | null): number[];
  /** Where edge `edge` crosses the plane of `frame`. */
  pointEdgePlane(edge: number | Edge, frame: FrameLike): number[];
  /** The centre of a circular or elliptical edge. */
  pointCentre(edge: number | Edge): number[];
  /** Face `face` by what it is, eight numbers (kind, point x y z, normal x y z, extent): what a feature made on the face keeps, to find the face again with `findFace` on a rebuilt solid. */
  faceRef(face: number): number[];
  /** The face `faceRef` refers to, `hint` the index it had; null where it is gone. */
  findFace(faceRef: Iterable<number>, hint?: number | null, tolerance?: number | null): number | null;
  /** Edge `edge` by what it is, fifteen numbers (kind, midpoint x y z, tangent x y z, length, the two faces' normals, span): `faceRef`'s twin, found again with `findEdge`. */
  edgeRef(edge: number): number[];
  /** The edge `edgeRef` refers to; null where it is gone. Throws for a reference that is not fifteen finite numbers. */
  findEdge(edgeRef: Iterable<number>, tolerance?: number | null): number | null;
  /** How many vertices this solid has: its edges' ends, welded. */
  readonly vertexCount: number;
  /** Vertex `vertex` by where it is: `[x, y, z]`. */
  vertexRef(vertex: number): number[];
  /** The vertex nearest `vertexRef` within `tolerance`; null where none is that near. */
  findVertex(vertexRef: Iterable<number>, tolerance?: number | null): number | null;
  /** This solid tracked: faces numbered 1..n, edges 1..m, each its own origin; tracking rides on through every verb. */
  track(): Solid;
  /** Whether this solid carries face and edge ids. */
  readonly isTracked: boolean;
  /** Face `face`'s id, null where this solid is untracked. Ids are numbers (they count up from 1 per solid). */
  faceId(face: number): number | null;
  /** The face whose id is `id`, null where no face has it. */
  faceWithId(id: number | bigint): number | null;
  /** The input faces face `face` came from, as `[operand, id]` pairs; empty for a generated face or an untracked solid. */
  faceOrigins(face: number): Origin[];
  /** Edge `edge`'s id, as `faceId`. */
  edgeId(edge: number): number | null;
  /** The edge whose id is `id`, null where no edge has it. */
  edgeWithId(id: number | bigint): number | null;
  /** The input edge edge `edge` lies on: one `[operand, id]`, or none for a new edge. */
  edgeOrigins(edge: number): Origin[];
  /** What the verb that made this solid did to the faces of `inputs`, passed in its operand order. */
  history(...inputs: Solid[]): History;
  /** `history` for the edges, by edge id. */
  edgeHistory(...inputs: Solid[]): History;
  /** This solid's attributes, read-only, in key order; written to STEP as user-defined attributes. */
  readonly attributes: ReadonlyMap<string, string>;
  /** Attribute `key`, null where this solid has none. */
  attribute(key: string): string | null;
  /** This solid with attribute `key` set to `value` (text or a typed `AttributeValue`): a new solid, tracked if this one was not. */
  withAttribute(key: string, value: string | AttributeValue): Solid;
  /** Attribute `key` as an `AttributeValue`, null where this solid has none. */
  attributeValue(key: string): AttributeValue | null;
  /** Face `face`'s attribute `key` as an `AttributeValue`, null where it has none. */
  faceAttributeValue(face: FaceQuery, key: string): AttributeValue | null;
  /** Edge `edge`'s attribute `key` as an `AttributeValue`, null where it has none. */
  edgeAttribute(edge: number | Edge | Query, key: string): AttributeValue | null;
  /** Vertex `vertex`'s attribute `key` as an `AttributeValue`, null where it has none. */
  vertexAttribute(vertex: number | Query, key: string): AttributeValue | null;
  /** Edge `edge`'s attributes, read-only, in key order; they follow the edge through verbs. */
  edgeAttributes(edge: number | Edge | Query): ReadonlyMap<string, AttributeValue>;
  /** Vertex `vertex`'s attributes, read-only, in key order. */
  vertexAttributes(vertex: number | Query): ReadonlyMap<string, AttributeValue>;
  /** This solid with edge `edge`'s attribute `key` set to `value` (text or an `AttributeValue`). */
  withEdgeAttribute(edge: number | Edge | Query, key: string, value: string | AttributeValue): Solid;
  /** This solid with vertex `vertex`'s attribute `key` set to `value` (text or an `AttributeValue`). */
  withVertexAttribute(vertex: number | Query, key: string, value: string | AttributeValue): Solid;
  /** This solid without edge `edge`'s attribute `key`. */
  withoutEdgeAttribute(edge: number | Edge | Query, key: string): Solid;
  /** This solid without vertex `vertex`'s attribute `key`. */
  withoutVertexAttribute(vertex: number | Query, key: string): Solid;
  /** This solid with every attribute given set, in key order. */
  withAttributes(attributes: Attributes): Solid;
  /** This solid without attribute `key`. */
  withoutAttribute(key: string): Solid;
  /** This solid's part properties, read-only, in key order; written to STEP on the part's product and to `.3dm` as user text. */
  readonly properties: ReadonlyMap<string, PropertyValue>;
  /** This solid with part property `key` set to `value`: a new solid. Throws `BuildError` (`with_property: ...`) for an empty key or a malformed date. */
  withProperty(key: string, value: PropertyInput): Solid;
  /** This solid with every property given set, in key order. */
  withProperties(properties: Map<string, PropertyInput> | Iterable<[string, PropertyInput]> | { [key: string]: PropertyInput }): Solid;
  /** This solid without part property `key`. */
  withoutProperty(key: string): Solid;
  /** This solid with the `part:<key>` ones of a file node's `[name, text]` attributes as properties. */
  withFileProperties(pairs: Iterable<[string, string]>): Solid;
  /** Face `face`'s attributes, read-only, in key order; they stay in memory. */
  faceAttributes(face: number): ReadonlyMap<string, string>;
  /** Face `face`'s attribute `key`, null where it has none. */
  faceAttribute(face: number, key: string): string | null;
  /** This solid with face `face`'s attribute `key` set to `value` (text or an `AttributeValue`). */
  withFaceAttribute(face: number, key: string, value: string | AttributeValue): Solid;
  /** This solid with every attribute given set on face `face`, in key order. */
  withFaceAttributes(face: number, attributes: Attributes): Solid;
  /** This solid without face `face`'s attribute `key`. */
  withoutFaceAttribute(face: number, key: string): Solid;
  /** This solid's PMI: datums, dimensions, tolerances and notes on its faces and edges, carried through every verb. */
  pmi(): Pmi[];
  /** This solid with datum `label` (capital letters) on face `face`. */
  withDatum(face: number, label: string): Solid;
  /** This solid with a dimension of class `type` on `faces` and `edges`; `lower`/`upper` null: no bound. */
  withDimension(type: string, faces: FaceIds, edges: EdgeIds, originCount: number, value: number, lower?: number | null, upper?: number | null): Solid;
  /** This solid with a geometric tolerance of class `type` on `faces` and `edges`, its datum reference frame and modifiers. */
  withTolerance(type: string, faces: FaceIds, edges: EdgeIds, value: number, datums?: Iterable<string>, modifiers?: Iterable<string>): Solid;
  /** This solid with a note on `faces` and `edges`, or on the solid as a whole with neither. */
  withNote(faces: FaceIds, edges: EdgeIds, text: string): Solid;
  /** This solid with tolerance `index`'s zone held per unit: per unit length for `area` `''`, else
   *  per unit area (`'square'`, `'rectangular'` -- `size` by `second` -- or `'circular'`); `size` null clears it. */
  withPmiUnit(index: number, area?: '' | 'square' | 'rectangular' | 'circular', size?: number | null, second?: number | null): Solid;
  /** This solid without PMI item `index`. */
  withoutPmi(index: number): Solid;
  /** This solid's saved views: named cameras showing some of `pmi()`, carried through every verb. */
  pmiViews(): PmiView[];
  /** This solid with a saved view added: a camera `name` at `eye` looking along `direction`, `up` up, in the solid's frame. */
  withPmiView(name: string, eye: Iterable<number>, direction: Iterable<number>, up: Iterable<number>, options?: PmiViewOptions): Solid;
  /** This solid without saved view `index`. */
  withoutPmiView(index: number): Solid;
  /** This solid, named `name`. The name rides through a one-source operation (`place`, `coloured`, ...),
   *  dropped by a two-source one (`join`, `cut`, `common`, ...) or a fresh primitive; see `name`. */
  named(name: string): Solid;
  /** This solid's name, or null if it has none -- what `named` set, kept or dropped by whatever built this solid. */
  readonly name: string | null;
  /** This solid made of `material`, written to STEP as its product's MATERIAL_DESIGNATION; kept by
   *  operations as its colour is (a boolean's result takes its first solid's). Refused when blank. */
  withMaterial(material: string): Solid;
  /** What this solid is made of, or null. */
  readonly material: string | null;
  /** This solid drawn in a style defined outside the file (`identification` in the library at
   *  `location`: a MaterialX or MDL file), written to STEP as an EXTERNALLY_DEFINED_STYLE beside
   *  its colour. Either may be null, not both. */
  style(location?: string | null, identification?: string | null): Solid;
  /** Where this solid's outside style lives, or null. */
  readonly styleLocation: string | null;
  /** This solid's outside style's name in its library, or null. */
  readonly styleIdentification: string | null;
  coloured(colour: string | Iterable<number>, face?: FaceQuery | null): Solid;
  readonly colour: [number, number, number] | null;
  faceColour(face: number): [number, number, number] | null;
  /** This solid with its edges coloured: every edge, or with `edges` (`Edge` objects or indices,
   *  as `fillet` takes them) just those, whose colour then wins over the all-edges one. An empty
   *  list colours no edge. Inherited as face colours are: a move keeps every one, a boolean or a
   *  fillet gives each edge the colour of the input edge it lies on, a new edge the all-edges one. */
  edgesColoured(colour: string | Iterable<number>, edges?: EdgeIds | null): Solid;
  /** Edge `edge`'s (an `Edge` or its index) colour as drawn -- its own, else the solid's edge colour -- or null. */
  edgeColour(edge: Edge | number): [number, number, number] | null;
  /** This solid as a `Document`'s `solid.body` node holds it, parsed: the kernel's own B-rep as a record of its tables, and its colours. What `Document.addSolid` puts in a document. */
  documentBody(): { [key: string]: any };
  /** The edges a fillet indexes, as `Edge` records (copied; safe to keep): row `i` is edge `i`. */
  readonly edgeRows: Edge[];
  /** A `radiusEnd` other than `radius` runs the radius along a spline edge (the varying fillet). */
  fillet(edges: EdgeIds, radius: number, tolerance?: number | null, progress?: Progress | CallOptions | null, radiusEnd?: number | null): Solid;
  /** A chain of spline edges rounded with the radius following a law of `[share, radius]` stations along it (share: 0 to 1 of the chain's arc length). */
  filletLaw(edges: EdgeIds, law: Iterable<[number, number]>, tolerance?: number | null): Solid;
  /** `fillet` sized by the chord between the two lines where the round meets its faces, instead of the radius. */
  filletChord(edges: EdgeIds, chord: number, tolerance?: number | null): Solid;
  /** `fillet` with the cross-section's shape chosen: circular, a conic of `rho` (strictly between 0 and 1) or curvature-continuous (G2); the setbacks stay the rolling ball's of `radius`. */
  filletShaped(edges: EdgeIds, radius: number, shape?: FilletShape, rho?: number, tolerance?: number | null): Solid;
  /** `fillet` with every corner set back: each fillet stops `setback` short of a corner where three or more picked edges meet, one N-sided patch filling the corner. */
  filletSetback(edges: EdgeIds, radius: number, setback: number, tolerance?: number | null): Solid;
  /** `fillet` over part of each picked edge: from `startOffset` past the edge's start to `endOffset` short of its end, a positive offset ending the fillet against a flat cap. */
  filletPartial(edges: EdgeIds, radius: number, startOffset: number, endOffset: number, tolerance?: number | null): Solid;
  /** `filletPartial` with run-out ends: at each positive offset the fillet runs out over `runOut` of the edge before the stop, tapering smoothly to nothing where its rails meet the edge. */
  filletRunOut(edges: EdgeIds, radius: number, startOffset: number, endOffset: number, runOut: number, tolerance?: number | null): Solid;
  /** `fillet` with an elliptical section: cut back `distance` along `face` and `distanceOther` along the other face, the band the ellipse tangent to both (the quarter ellipse across a right angle). */
  filletElliptical(edges: EdgeIds, face: FaceQuery, distance: number, distanceOther: number, tolerance?: number | null): Solid;
  /** `filletLaw` with the radius an expression of `s`, the share of the chain's arc length: `'=2 + 2 * s'`; round a closed chain it must come back to itself. */
  filletLawExpr(edges: EdgeIds, expression: string, tolerance?: number | null): Solid;
  /** `fillet` with two set-backs: `distance` along `face`, `distanceOther` along each edge's other face, the band a conic. */
  filletAsymmetric(edges: EdgeIds, face: FaceQuery, distance: number, distanceOther: number, tolerance?: number | null): Solid;
  /** A full round: face `centre` replaced by a round tangent to faces `side` and `otherSide` either side of it, its radius solved from the three. */
  filletFullRound(side: number, centre: number, otherSide: number, tolerance?: number | null): Solid;
  /** `fillet` at `radius` of the edges `rule` picks among those of `faces` (or between `faces` and `between`). */
  filletRule(faces: Iterable<number>, radius: number, between?: Iterable<number> | null, rule?: EdgeRule, tolerance?: number | null): Solid;
  chamfer(edges: EdgeIds, distance: number, tolerance?: number | null): Solid;
  /** `chamfer` with two set-backs: `distance` along face `face` (which every edge borders), `distanceOther` along the other face; throws `chamfer: ...`. */
  chamferTwoDistances(edges: Iterable<Edge | number>, face: number, distance: number, distanceOther: number, tolerance?: number | null): Solid;
  /** `chamferTwoDistances` by a distance along face `face` and the bevel's `angle` (radians, in (0, pi)) off it; throws `chamfer: ...`. */
  chamferAngle(edges: Iterable<Edge | number>, face: number, distance: number, angle: number, tolerance?: number | null): Solid;
  /** `chamfer` with the distance running linearly along each edge from `distanceStart` at its curve's start to `distanceEnd` at its end; throws `chamfer: ...`. */
  chamferVarying(edges: EdgeIds, distanceStart: number, distanceEnd: number, tolerance?: number | null): Solid;
  /** `chamfer` with the distance following a law of `[share, distance]` stations along one run of edges (share: 0 to 1 of the run's arc length); throws `chamfer: ...`. */
  chamferLaw(edges: EdgeIds, law: Iterable<[number, number]>, tolerance?: number | null): Solid;
  /** `chamfer` measured by offsetting both faces `offset` into the material: `offset * cot(theta / 2)` back from the edge (`offset` on a box); throws `chamfer: ...`. */
  chamferOffset(edges: EdgeIds, offset: number, tolerance?: number | null): Solid;
  /** The corner at vertex `vertex` cut off flat through the points `distances` (one for all three edges, or three) along its edges; throws `chamfer: ...`. */
  chamferVertex(vertex: number, distances: number | Iterable<number>, tolerance?: number | null): Solid;
  /** A bevel between faces `faceA` and `faceB`, `distanceA` back across `faceA` and `distanceB` across `faceB` from where they meet; throws `chamfer: ...`. */
  chamferFaces(faceA: number, faceB: number, distanceA: number, distanceB: number, tolerance?: number | null): Solid;
  /** This body with faces `faces` turned the other side out (every face when null or empty); throws `flip: ...`. */
  flip(faces?: Iterable<number> | null): Solid;
  /** This body with every edge's and vertex's tolerance worked out from its geometry. */
  resetTolerances(): Solid;
  /** Whether edge `edge` carries a recorded tolerance above `threshold` (0 or less: the body's effective tolerance); throws `edge_is_tolerant: ...`. */
  isTolerant(edge: Edge | number, threshold?: number): boolean;
  pushPull(face: FaceIds | number, distance: number, tolerance?: number | null, progress?: Progress | CallOptions | null): Solid;
  mergeFlush(): Solid;
  refillet(face: number, radius: number, tolerance?: number | null): Solid;
  unfillet(face: number): Solid;
  /** Two rounds made again in the other order (NX's reorder blends): `first` a face of the round made first, `second` one of the round made after it. */
  reorderBlends(first: number, second: number, tolerance?: number | null): Solid;
  rechamfer(face: number, distance: number, tolerance?: number | null): Solid;
  unchamfer(face: number): Solid;
  split(tool: Solid, tolerance?: number | null, progress?: Progress | CallOptions | null): Solid[];
  splitByPlane(plane: FrameLike, tolerance?: number | null, progress?: Progress | CallOptions | null): Solid[];
  /** This solid split by the open `sheet` (flat or curved) into every piece it cuts it into; `extend` runs a one-face sheet on past the solid first. */
  splitBySheet(sheet: Solid, extend?: boolean, tolerance?: number | null): Solid[];
  /** This sheet trimmed by the open sheet `tool`: the pieces in front of (`'front'`) or behind (`'back'`) its faces kept, or those on `point`'s side. */
  trimBySheet(tool: Solid, keep?: SheetTrimKeep, point?: Point3 | null, extend?: boolean, tolerance?: number | null): Solid;
  /** This sheet and `other` trimmed against each other, each read as `trimBySheet` reads it: `[this, other]`. */
  mutualTrim(other: Solid, keep?: SheetTrimKeep, point?: Point3 | null, otherKeep?: SheetTrimKeep, otherPoint?: Point3 | null, tolerance?: number | null): [Solid, Solid];
  /** This body with its faces split where `tool` (an open sheet or a closed body) crosses them, nothing taken away. */
  splitFacesBySheet(tool: Solid, tolerance?: number | null): Solid;
  /** This body with its faces split along the plane through `plane`'s origin square to its z, nothing taken away. */
  splitFacesByPlane(plane: FrameLike, tolerance?: number | null): Solid;
  /** This body and `other` imprinted on each other, neither fused: `[this, other]`. */
  imprintBodies(other: Solid, tolerance?: number | null): [Solid, Solid];
  splitByProfile(profile: Profile, frame: FrameLike, tolerance?: number | null, progress?: Progress | CallOptions | null): Solid[];
  lumps(): Solid[];
  shell(thickness: number, open?: FaceIds, tolerance?: number | null, progress?: Progress | CallOptions | null): Solid;
  /** `shell` with walls of more than one thickness: face `faces[i]` gets wall `thicknesses[i]`, every other face `thickness`. */
  shellVaried(thickness: number, open?: FaceIds, faces?: FaceIds, thicknesses?: Iterable<number>, tolerance?: number | null, progress?: Progress | CallOptions | null): Solid;
  thicken(thickness: number, tolerance?: number | null, progress?: Progress | CallOptions | null): Solid;
  filletAsync(edges: Iterable<Edge | number>, radius: number, tolerance?: number | null, progress?: Progress | CallOptions | null): Promise<Solid>;
  chamferAsync(edges: Iterable<Edge | number>, distance: number, tolerance?: number | null): Promise<Solid>;
  shellAsync(thickness: number, open?: FaceIds, tolerance?: number | null, progress?: Progress | CallOptions | null): Promise<Solid>;
  thickenAsync(thickness: number, tolerance?: number | null, progress?: Progress | CallOptions | null): Promise<Solid>;
  /**
   * `schema` as `stepText` takes it; the reader is given the schema's path only when
   * it names an existing file, since it carries every built-in schema itself.
   */
  toScene(schema?: string | null): Scene;
  /** A triangle mesh (`[x, y, z]` triples or flat numbers; three vertex indices a triangle) made a B-rep, and a `FromMeshReport` of what it became; throws `from_mesh: ...`. */
  static fromMesh(positions: Iterable<Point3> | Iterable<number> | Float64Array, indices: Iterable<[number, number, number] | number[]> | Iterable<number> | Uint32Array,
    options?: FromMeshOptions): { solid: Solid; report: FromMeshReport };
  /** `fromMesh` over a reader node's `mesh64()`, in the node's own frame (not placed). */
  static fromMeshNode(node: Node, options?: FromMeshOptions): { solid: Solid; report: FromMeshReport };
  /** The solid the formulas' surface bounds (NX's body by equation; angles in radians): a surface closed both ways (a torus), or closed one way with poles at the other's ends (a sphere), is its whole boundary; an open one is thickened by `thickness` along its normal. Its `fitError` is the report's `error`; throws `solid_from_equation: ...`. */
  static fromEquation(x: string, y?: string | null, z?: string | null, options?: EquationSurfaceOptions & { thickness?: number }): { solid: Solid; report: EquationSurfaceReport };
  /** The solid between the height field `z = f(x, y)` and the plane `z = base` (default 0): the surface, four walls and a floor; throws `solid_from_height: ...`. */
  static fromHeight(z: string, options?: HeightOptions & { base?: number }): { solid: Solid; report: EquationSurfaceReport };
  /** The solid inside the implicit field `f(x, y, z) < 0` within `bounds` (six numbers or two corners), meshed at `voxel` and made a B-rep in `mode` (default `'faceted'`); throws `solid_from_implicit: ...`, a bad `mode` `TypeError`. */
  static fromImplicit(f: string, bounds: ArrayLike<number> | [Point3, Point3], voxel: number,
    options?: { params?: Record<string, number> | Map<string, number> | null; maxVoxels?: number | null; mode?: FromMeshMode }): { solid: Solid; report: ImplicitReport };
  /** This solid as a skin `wall` thick filled with a `lattice` (default `'gyroid'`), one period every `cell`, its sheet `thickness` thick, meshed watertight at `voxel`; throws `triangle_mesh_lattice_infill: ...`, a bad `lattice` `TypeError`. */
  latticeInfillMesh(wall: number, cell: number, thickness: number, voxel: number, options?: { lattice?: Lattice; maxVoxels?: number | null }): { mesh: TriangleMesh; report: ImplicitReport };
  /** `latticeInfillMesh`'s mesh made a solid in `mode` (default `'faceted'`); throws `solid_lattice_infill: ...`, a bad `lattice` or `mode` `TypeError`. */
  latticeInfill(wall: number, cell: number, thickness: number, voxel: number, options?: { lattice?: Lattice; maxVoxels?: number | null; mode?: FromMeshMode }): { solid: Solid; report: ImplicitReport };
  /**
   * The body `node` of a reader `Scene` draws, as a solid sharing the reader's brep; `placed` (default true) puts it where the node's `transform` does.
   * It is named the node's name and coloured its colour where the file gives them (a face's own colour still wins), so an assembly built from
   * such solids writes each product under the file's name rather than "part".
   */
  static fromNode(scene: Scene, node: Node | number, placed?: boolean): Solid;
  /** The body a CAD file draws (several: their compound; `body` picks one), each named and coloured as its node is where the file gives them, as `fromNode` does. */
  static open(path: string, body?: number | null): Solid;
  /** Every body a CAD file draws, one solid per placement, named and coloured as `open`'s. */
  static openAll(path: string): Solid[];
}
export function brepLayoutId(): string;
/** The pair kind `kind`'s freedom count (`spherical` 3, `revolute` 1, `fully_constrained` 0, and 0 for an unknown name). */
export function pairFreedomCount(kind: string): number;

/** One freedom's range for `Assembly.pair`'s `ranges`: `null` (unbounded) or a `[lower, upper]` pair with either side `null`. */
export type PairRange = [number | null, number | null] | null;
export interface PairOptions {
  endFrame?: FrameLike | null;
  ranges?: Iterable<PairRange> | null;
  pitch?: number | null;
}

/** A joint (or state) key: a path string, or an array of names that `pose` escapes and joins. */
export type JointKey = string | Iterable<string>;
export type PosedValues = Map<JointKey, number | Iterable<number>> | Iterable<[JointKey, number | Iterable<number>]> | { [joint: string]: number | Iterable<number> };
export interface PosedOptions {
  /** A state's path, applied first and overridden row by row. */
  state?: JointKey | null;
  /** One of the assembly's own links, held fixed. */
  ground?: string | null;
}
/** `Assembly.sweptClash`'s options. */
export interface AssemblySweptClashOptions {
  /** How close counts as a clash, 0 by default. */
  clearance?: number;
  /** The meshing tolerance, 0.05 by default. */
  tolerance?: number;
  /** How closely an interval's end is found, in (0, 1], 1e-3 by default. */
  resolution?: number;
  /** The pose-wise tests one pair may take, 100000 by default. */
  maxSteps?: number;
  /** Pairs of part indices never tested, flattened: `[a0, b0, a1, b1, ...]`. */
  allowed?: ArrayLike<number>;
  /** One of this assembly's links held fixed; null for its default. */
  ground?: string | null;
  /** Test pairs on two links a joint joins too. */
  joined?: boolean;
}

export interface PairWithOptions {
  endFrame?: FrameLike | null;
  ranges?: Iterable<PairRange> | null;
  params?: Iterable<number>;
}

/**
 * A mutable tree of placements: a name, and zero or more solids or other assemblies placed in
 * it at a frame. Unlike `Solid`, placing shares rather than copies. `close()` frees this
 * handle; it does not free what was placed in it if that is still reachable elsewhere.
 */
/** One placement `Assembly.massProperties` weighed: its path, its solid's name (null for none), density, mass, volume and placed centroid. */
export interface AssemblyMassPart {
  path: string; name: string | null; density: number; mass: number; volume: number; centroid: [number, number, number];
}
/**
 * An assembly's mass properties at rest, each figure beside a first-order bound on its error:
 * `inertia` about the centroid, `inertiaOrigin` about the assembly's origin (rows, products of
 * inertia negated), `principalMoments` ascending with `principalAxes` row `i` belonging to moment `i`.
 */
export interface AssemblyMass {
  mass: number; massError: number; volume: number; volumeError: number; area: number; areaError: number;
  centroid: [number, number, number]; centroidError: number;
  inertia: number[][]; inertiaError: number; inertiaOrigin: number[][]; inertiaOriginError: number;
  principalMoments: [number, number, number]; principalAxes: number[][];
  accuracyMet: boolean; fromMesh: boolean; parts: AssemblyMassPart[];
}
export class Assembly {
  constructor(name: string);
  readonly closed: boolean;
  close(): void;
  [Symbol.dispose](): void;
  readonly name: string;
  /**
   * Place `thing` (a `Solid` or another `Assembly`) at `frame` in this assembly, called `name`
   * -- or, left null, `thing`'s own name (`Solid.name`, `"part"` for an unnamed solid, or the
   * placed assembly's own `name`), numbered past any already taken here (`"bolt"`, `"bolt 2"`,
   * ...). Throws for a duplicate explicit name or a cycle. Returns the placement's name.
   */
  place(thing: Solid | Assembly, frame: FrameLike, name?: string | null): string;
  /**
   * Declare a rigid link called `name` over `placements` (names of placements of this
   * assembly itself). Throws for an empty name, a name taken by another link here, no
   * placements, a placement named twice, one this assembly does not have, or one already
   * in another link. A bare string for `placements` throws a `TypeError` before any call.
   */
  link(name: string, placements: Iterable<string>): void;
  /**
   * Connect this assembly's links `start` and `end` (kept in that order) as a joint called
   * `name`. Throws for an empty name, a name taken by another joint here, a link this
   * assembly does not have, a link joined to itself, or a (start, end) pair already joined.
   */
  joint(name: string, start: string, end: string): void;
  /**
   * Give joint `joint` its pair: `kind` (`revolute`, `prismatic`, `cylindrical`, `screw`,
   * `spherical`, `spherical_with_pin`, `planar`, `universal`, `homokinetic`,
   * `fully_constrained` or `unconstrained`), the contact `frame` at rest, and `options`.
   * Throws the kernel's own text when a rule refuses it; the assembly is then unchanged.
   */
  pair(joint: string, kind: string, frame: FrameLike, options?: PairOptions): void;
  /**
   * `pair` with the kind's own numbers in place of the pitch, for the coupled pairs: `kind` any
   * name `pair` takes, or `gear` or `rack_and_pinion`; `params` `[pitch]` for a screw,
   * `[pinionRadius]` for a rack and pinion, `[radiusFirst, radiusSecond, ratio]` or those plus
   * `[bevel, helicalAngle]` (radians) for a gear -- the ratio the second link's rotation over the
   * first's, signed -- and none for any other kind. Throws the kernel's own text when a rule
   * refuses it (a wrong number of parameters among them); the assembly is then unchanged.
   */
  pairWith(joint: string, kind: string, frame: FrameLike, options?: PairWithOptions): void;
  /**
   * Add a named state to this assembly: `rows` is a `Map` or an iterable of `[joint, values]`
   * pairs, each joint's values in its pair's freedom order. Throws the kernel's own text when
   * a rule refuses it; the assembly is then unchanged.
   */
  state(name: string, rows: Map<string, Iterable<number>> | Iterable<[string, Iterable<number>]>): void;
  /**
   * This assembly with its mechanism posed, as a NEW `Assembly` the caller owns (`close()` it);
   * this one is unchanged either way. `values` maps joint keys to values: a key a path of
   * placement names then the joint's name joined by "/" (a "/" or backslash inside a name escaped
   * with a backslash), or an array of the names, which this escapes and joins; a value one number
   * for a one-freedom joint, else a list in the pair's freedom order. Throws the kernel's own text
   * when it refuses (an ambiguous name, a value out of range, an unknown state).
   */
  pose(values?: PosedValues | null, options?: PosedOptions): Assembly;
  /**
   * The placement path of every solid under this assembly, at any depth: depth first,
   * placements in order, names joined by "/" with a "/" or backslash inside a name escaped with
   * a backslash (as `pose`'s keys). The index `sweptClash`'s rows use.
   */
  parts(): string[];
  /** A hole series through this assembly's placed parts (the axis in the assembly's coordinates), as `holeSeries` drills bodies; each part drilled in its own coordinates in every placement; throws `assembly_hole_series: ...` and leaves the assembly unchanged. */
  holeSeries(point: Point3, direction: Point3, startDiameter: number, middleDiameter: number, endDiameter: number, options?: HoleSeriesOptions): AssemblySeriesResult;
  /** Expand compound parts into sub-assemblies (OCCT's XCAFDoc_Editor::Expand): `placement` one of this assembly's, null every compound part in the tree; how many were expanded. */
  expand(placement?: string | null): number;
  /** Every length in this assembly and the assemblies under it times `factor`, about the origin (OCCT's XCAFDoc_Editor::RescaleGeometry); angles kept. */
  rescale(factor: number): void;
  /**
   * The mass properties at rest: every solid under it weighed by `densities` (by placement path, an
   * ancestor's path or the solid's name) else `density` (default 1), summed by the parallel-axis
   * theorem, each body measured to the relative `accuracy` (0: the default). Throws `BuildError`
   * (`assembly_mass: ...`) for an empty assembly, a bad density or key, an open part, or zero mass.
   */
  /** This assembly's own part properties, a read-only snapshot in key order. */
  readonly properties: ReadonlyMap<string, PropertyValue>;
  /** Set this assembly's own part property `key`; null removes it. Throws `BuildError` (`assembly_set_property: ...`). */
  setProperty(key: string, value: PropertyInput | null): void;
  /** Remove this assembly's own part property `key`. */
  removeProperty(key: string): void;
  /**
   * The bill of materials: `mode` `top`, `indented` or `parts`; rows grouped by identity or by
   * property `groupBy`; `columns` the property keys a CSV shows. Throws `BuildError` (`bom: ...`).
   */
  bom(mode?: 'top' | 'indented' | 'parts' | string, groupBy?: string | null, columns?: Iterable<string> | null): Bom;
  /** `bom` as CSV: header `item,quantity,<columns>,unit_mass,total_mass`, CRLF line ends. */
  bomCsv(mode?: 'top' | 'indented' | 'parts' | string, groupBy?: string | null, columns?: Iterable<string> | null): string;
  massProperties(options?: { density?: number; densities?: { [key: string]: number } | Map<string, number> | null; accuracy?: number }): AssemblyMass;
  /**
   * Every solid's world placement, in `parts()` order: 12 numbers a part (origin, x axis,
   * y axis, z axis), flat, its placement frames composed from the top down.
   */
  partPlacements(): Float64Array;
  /**
   * Every solid's world placement with the mechanism posed: `pose(values, options)` then
   * `partPlacements()`, number for number, without making the posed assembly -- the
   * per-frame call of an animation. Throws `BuildError` in `posed_placements:` words.
   */
  posedPlacements(values?: PosedValues | null, options?: PosedOptions): Float64Array;
  /** Give joint `joint` the pair `candidate` (from `inferJoints`) proposes: its kind at its frame; `ranges` as `pair`'s. */
  pairCandidate(joint: string, candidate: JointCandidate, options?: { ranges?: Iterable<PairRange> | null }): void;
  /**
   * Append a step to the exploded view `explode` (its first step makes it); returns the step's
   * index. `components` placement paths as `parts()` spells them. `'translate'` moves them
   * `amount` along `direction`, `'rotate'` turns them `amount` radians about `direction` through
   * `pivot`, `'radial'` moves each part `amount` away from the axis `direction` through `pivot`.
   * Throws `BuildError` in `explode_step:` words.
   */
  explodeStep(explode: string, components: string | Iterable<string>, kind?: ExplodeKind, direction?: Point3, amount?: number, pivot?: Point3 | null): number;
  /** How many steps the exploded view `explode` has; throws `BuildError` for an unknown one. */
  explodeStepCount(explode: string): number;
  /** Every solid's world placement at `t` (0 assembled, the step count fully exploded) of the exploded view `explode`, as `partPlacements()`: 12 numbers a part, flat. */
  explodedPlacements(explode: string, t: number): Float64Array;
  /** Solid `part`'s explode line (`parts()` index): its reference point from assembled to fully exploded. */
  explodeTrail(explode: string, part: number): [number, number, number][];
  /** `explodeTrail` for every solid, in `parts()` order. */
  explodeTrails(explode: string): [number, number, number][][];
  /** The exploded view `explode` as an `Animation`, step `k` over `[k, k+1] * secondsPerStep` (1 by default). */
  explodeAnimation(explode: string, secondsPerStep?: number): Animation;
  /**
   * Every pair of this assembly's solids (indexed as `parts()` lists them) that penetrates,
   * touches or comes within `clearance` (0 by default) of the other anywhere while this
   * assembly's own mechanism moves through `keyframes`, as `SweptClash` rows. Each keyframe is
   * `pose`'s `values`, and every keyframe names the same joints with as many values each (the
   * first fixes their order); keyframe `k` is at time `k`. Between two keyframes each joint value
   * moves linearly, so a link swinging about a joint goes round its arc. Only this assembly's own
   * joints move: a sub-assembly rides the link its placement is in. `ground` one of this
   * assembly's links held fixed; pairs on two links a joint joins are tested only when `joined`;
   * `allowed` flattened pairs of part indices never tested. `tolerance` (0.05) meshes the parts;
   * `resolution` (1e-3) and `maxSteps` (100000) as `Collider.sweptClash`. Throws in the
   * kernel's `swept_clash:` words.
   */
  sweptClash(keyframes: Iterable<PosedValues>, options?: AssemblySweptClashOptions): SweptClash[];
  /**
   * Add a named motion sequence over this assembly's states: `segments` are `[state, t,
   * interpolation]` rows, the interpolation `'undefined'`, `'discontinuous'`, `'synchronous'` or
   * `'linear'`; `seconds` writes the parameter's unit as the second. Closed unless the last
   * segment is `'discontinuous'`. Throws the kernel's own text when a rule refuses it.
   */
  sequence(name: string, segments: Iterable<[string, number, 'undefined' | 'discontinuous' | 'synchronous' | 'linear']>, seconds?: boolean): void;
  /** Declare this assembly's base link. Throws the kernel's own text when a rule refuses it. */
  base(link: string): void;
  stepText(schema?: string | null, unit?: Unit): string;
  step(path: string, schema?: string | null, unit?: Unit): void;
  /**
   * This assembly, and everything placed under it, as one Rhino `.3dm`: each distinct part a
   * block holding its body, each sub-assembly a block of references to what it places, and
   * this assembly's own placements references at the top of the file, on a layer named after
   * it. `unit` and the warnings as `rhino3dmBytes`; throws, as `stepText` does, for an
   * assembly reachable from this one that places nothing.
   */
  rhino3dmBytes(unit?: Unit): Buffer;
  /** `rhino3dmBytes` written to `path` by the library itself. */
  write3dm(path: string, unit?: Unit): void;
  /** This assembly as a reader `Scene`, through STEP text; see `Solid.toScene`. */
  toScene(schema?: string | null): Scene;
}

/** A direction as a frozen `[x, y, z]` array. */
export type Direction = readonly [number, number, number];
/** The world's X, Y and Z directions, frozen. `neg(Z)` is the opposite. Anywhere a query takes a direction, any array of 3 numbers does too. */
export declare const X: Direction;
export declare const Y: Direction;
export declare const Z: Direction;
/** The direction opposite `direction` (frozen). */
export declare function neg(direction: Iterable<number>): Direction;
/** A comparison: `radius(3)`, `radius(3, { tol: 0.1 })` or `radius({ lo: 1, hi: 5 })`. */
export interface QueryCompare { eq?: number; lo?: number; hi?: number; tol?: number }
/** Face ids, or a query over faces: what a verb takes where it takes a list of faces. */
export type FaceIds = Iterable<number> | Query;
/** Edge objects, edge ids, or a query over edges. */
export type EdgeIds = Iterable<Edge | number> | Query;
/** One face: an id, or a query that must pick exactly one. */
export type FaceQuery = number | Query;
/** The steps a `Query` and a `Filter` share. Each method returns a new object. */
declare abstract class QuerySteps<Self> {
  /** Keep the faces whose surface kind, or the edges whose curve kind, is one of `words`. */
  kind(...words: string[]): Self;
  kind(words: Iterable<string>): Self;
  planar(): Self; cylindrical(): Self; conical(): Self; spherical(): Self; toroidal(): Self; linear(): Self; circular(): Self;
  /** `radius(3)`, `radius(3, { tol })` or `radius({ lo, hi })`. */
  radius(eq: number | QueryCompare, options?: QueryCompare): Self;
  area(eq: number | QueryCompare, options?: QueryCompare): Self;
  length(eq: number | QueryCompare, options?: QueryCompare): Self;
  /** The planar faces whose outward normal is within `angle` (radians) of `dir`. */
  facing(dir: Iterable<number>, angle?: number | null): Self;
  parallel(dir: Iterable<number>, angle?: number | null): Self;
  perpendicular(dir: Iterable<number>, angle?: number | null): Self;
  convex(angle?: number | null): Self; concave(angle?: number | null): Self; smooth(angle?: number | null): Self;
  /** The entities incident to some entity of `q` (a query of another kind). */
  of(q: Query): Self;
  /** The entities sharing a boundary with some entity of `q` (the same kind), not in it. */
  adjacent(q: Query): Self;
  /** The faces, edges or vertices on a shell: a kind (`'outer'`, `'void'`, `'open'`) or a shell's index. */
  shell(which: ShellKind | number): Self;
  /** The edges and vertices on the outer loop of some face of `q` (a faces query). */
  outerLoop(q: Query): Self;
  /** The edges and vertices on an inner loop (a hole) of some face of `q` (a faces query). */
  innerLoops(q: Query): Self;
  /** The faces capping a sweep: `'start'`, `'end'` or `'any'` (the default). */
  cap(which?: CapWord): Self;
  /** The entities within `radius` (not negative) of the point `to`. */
  within(to: Iterable<number>, radius: number): Self;
  /** The entities the point `p` lies on: `within(p, 0)`. */
  containsPoint(p: Iterable<number>): Self;
  /** The entities the infinite line through `origin` along `dir` (not zero) meets, within `tol`. */
  intersectsLine(origin: Iterable<number>, dir: Iterable<number>, tol?: number | null): Self;
  /** The entities lying on the axis through `origin` along `dir`. */
  onAxis(origin: Iterable<number>, dir: Iterable<number>, tol?: number | null): Self;
  /** The entities the plane through `origin` with `normal` (not zero) cuts or touches. */
  intersectsPlane(origin: Iterable<number>, normal: Iterable<number>, tol?: number | null): Self;
  /** The entities lying in the plane through `origin` with `normal`. */
  onPlane(origin: Iterable<number>, normal: Iterable<number>, tol?: number | null): Self;
  /** The entities wholly on the side of the plane that `normal` points to. */
  inFrontOf(origin: Iterable<number>, normal: Iterable<number>, tol?: number | null): Self;
  /** The entities `q` (a query of the same kind) picks. */
  matching(q: Query): Self;
  /** The entities with attribute `key`; with `value`, only those whose value equals it. */
  hasAttribute(key: string, value?: string | number | Iterable<number> | AttributeValue | null): Self;
  /** The entities whose attribute `key`'s text form matches the glob `pattern` (`*`, `?`). */
  hasAttributeMatching(key: string, pattern: string): Self;
  /** The edges with one face in `q1` and another in `q2`. */
  between(q1: Query, q2: Query): Self;
  /** The entity a recorded reference (`faceRef`, `edgeRef`, `vertexRef`'s numbers) finds. */
  ref(r: Iterable<number> | { [key: string]: any }): Self;
  not(f: Filter): Self;
  and(...fs: Filter[]): Self;
  or(...fs: Filter[]): Self;
  max(dir: Iterable<number>, tol?: number | null): Self;
  min(dir: Iterable<number>, tol?: number | null): Self;
  largest(tol?: number | null): Self;
  smallest(tol?: number | null): Self;
  nearest(point: Iterable<number>, tol?: number | null): Self;
}
/** Bare steps with no entity yet: what `not`, `and` and `or` take. `planar()`, `radius(3)` and the other free functions return one. */
export declare class Filter extends QuerySteps<Filter> {
  constructor(steps?: readonly unknown[]);
  /** The steps as JSON text. */
  toJSON(): string;
}
/**
 * Which faces, edges or vertices of a solid: a rule, not a set of ids. Immutable. `Query.faces()` is
 * unbound (`all(solid)`); `solid.faces()` is bound to its solid. `all()` gives ascending ids (maybe
 * none), `one()` throws for none or several, `first()` for none.
 */
export declare class Query extends QuerySteps<Query> {
  constructor(entity: 'faces' | 'edges' | 'vertices', steps?: readonly unknown[], solid?: Solid | null);
  static faces(): Query;
  static edges(): Query;
  static vertices(): Query;
  readonly entity: 'faces' | 'edges' | 'vertices';
  /** The canonical JSON text the library reads; `JSON.stringify(q)` writes it as a string. */
  toJSON(): string;
  /** A query from its JSON text, or from the object it parses to. */
  static fromJSON(text: string | { [key: string]: any }): Query;
  /** Whether `other` is the same query (the same canonical JSON). */
  equals(other: Query): boolean;
  all(solid?: Solid): number[];
  one(solid?: Solid): number;
  first(solid?: Solid): number;
}
export declare function kind(...words: string[]): Filter;
export declare function planar(): Filter;
export declare function cylindrical(): Filter;
export declare function conical(): Filter;
export declare function spherical(): Filter;
export declare function toroidal(): Filter;
export declare function linear(): Filter;
export declare function circular(): Filter;
export declare function radius(eq: number | QueryCompare, options?: QueryCompare): Filter;
export declare function area(eq: number | QueryCompare, options?: QueryCompare): Filter;
export declare function length(eq: number | QueryCompare, options?: QueryCompare): Filter;
export declare function facing(dir: Iterable<number>, angle?: number | null): Filter;
export declare function parallel(dir: Iterable<number>, angle?: number | null): Filter;
export declare function perpendicular(dir: Iterable<number>, angle?: number | null): Filter;
export declare function convex(angle?: number | null): Filter;
export declare function concave(angle?: number | null): Filter;
export declare function smooth(angle?: number | null): Filter;
export declare function shell(which: ShellKind | number): Filter;
export declare function cap(which?: CapWord): Filter;
export declare function within(to: Iterable<number>, radius: number): Filter;
export declare function containsPoint(p: Iterable<number>): Filter;
export declare function intersectsLine(origin: Iterable<number>, dir: Iterable<number>, tol?: number | null): Filter;
export declare function onAxis(origin: Iterable<number>, dir: Iterable<number>, tol?: number | null): Filter;
export declare function intersectsPlane(origin: Iterable<number>, normal: Iterable<number>, tol?: number | null): Filter;
export declare function onPlane(origin: Iterable<number>, normal: Iterable<number>, tol?: number | null): Filter;
export declare function inFrontOf(origin: Iterable<number>, normal: Iterable<number>, tol?: number | null): Filter;
export declare function hasAttribute(key: string, value?: string | number | Iterable<number> | AttributeValue | null): Filter;
export declare function hasAttributeMatching(key: string, pattern: string): Filter;
/**
 * One edge's exact curve, as plain data (`Edge.curve`): `kind` is `line`, `circle`, `ellipse`, `parabola`, `hyperbola` or `nurbs`.
 *
 * `t0..t1` is the edge's parameter range on its own curve: a line's fraction (0..1 over
 * `origin -> origin + x`, where `x` is the full `to - from`, NOT unit -- so `point(t) = origin + x*t`);
 * a circle's or ellipse's angle in radians about `origin` in the `x, y` plane
 * (`point(t) = origin + x*radius*cos(t) + y*radius2*sin(t)`, `radius2 = radius` for a circle);
 * a NURBS's knot parameter (`knots[degree] <= t0 < t1 <= knots[n]`). Frame vectors `x, y, z` are
 * unit for conics; for a line `x` is the direction with length = the line's length and `y, z` are zero.
 *
 * For a NURBS the frame is zero and so are the radii; for a conic or a line `degree` is 0 and
 * `knots`, `poles` are empty. `knots.length === poles.length + degree + 1`; `weights` is one per
 * pole, or null for a non-rational (plain B-spline) curve, a conic or a line.
 */
export class Curve {
  private constructor();
  kind: string;
  origin: number[]; x: number[]; y: number[]; z: number[];
  radius: number; radius2: number; t0: number; t1: number;
  degree: number; knots: number[]; poles: number[][]; weights: number[] | null;
  /** This curve as a value: a `Line`, a `Circle` (a full turn), an `Arc` or an `Ellipse`; null for any other kind. */
  readonly value: CurveValue | null;
}
/** An input face (or edge) a result's face came from: `[operand, id]`, the operand its input's index in the verb's operand order. */
export type Origin = readonly [number, number];
/** Attributes to set: a `Map`, `[key, value]` pairs, or an object. */
export type Attributes = ReadonlyMap<string, string> | Iterable<readonly [string, string]> | Readonly<Record<string, string>>;
/** What a verb did to its inputs' faces (or edges): `Solid.history`, `Solid.edgeHistory`. Frozen. */
export class History {
  private constructor();
  /** The inputs that became exactly one output and kept their id: `[input, outId]`. */
  readonly kept: readonly (readonly [Origin, number])[];
  /** The inputs split, merged or renumbered: `[input, outIds]`, a split's id-keeping piece first. */
  readonly modified: readonly (readonly [Origin, readonly number[]])[];
  /** The outputs with no origin, in id order. */
  readonly generated: readonly number[];
  /** The inputs no output names. */
  readonly deleted: readonly Origin[];
  /** `History(kept=6, modified=1, generated=0, deleted=2)`. */
  toString(): string;
}
/** What `Solid.hits` found: `hits` (a on the profile, b on the solid's faces) and `pieces` (empty for an open body). */
export class SolidHits {
  private constructor();
  hits: Hit[];
  pieces: Piece[];
}
/**
 * One stretch of a profile loop between two cuts: `inside` (a piece lying on the surface is
 * inside), `start`/`end` profile spots, and `profile`, the piece's own open chain.
 */
export class Piece {
  private constructor();
  inside: boolean;
  start: Spot; end: Spot;
  profile: Profile;
}
/**
 * What `Solid.intersect` found: `chains` (one per face pair per branch) and `overlaps` (one per
 * coincident face pair). Both empty where the solids do not meet.
 */
export class Intersection {
  private constructor();
  chains: Chain[];
  overlaps: Overlap[];
}
/**
 * One branch of one face pair's crossing: `points` in walk order (a closed chain does not repeat
 * its first point), `closed`, `faces` (`[face in a, face in b]`), `tangent` (the surfaces
 * near-tangent along it, or the snap unsettled) and `curve`, its exact curve over the chain's own
 * `t0..t1`, or null where the kernel found none. A chain may stop at a face boundary or a closed
 * curve's seam and continue as another: join chains by matching ends.
 */
export class Chain {
  private constructor();
  points: number[][];
  closed: boolean;
  faces: [number, number];
  tangent: boolean;
  curve: Curve | null;
}
/**
 * A coincident face pair: `faces` (`[face in a, face in b]`) and `loops`, the shared region's rings
 * (outer first, holes after; each ring closed without repeating its first point) -- empty for a
 * partial overlap of curved faces whose outlines cross.
 */
export class Overlap {
  private constructor();
  faces: [number, number];
  loops: number[][][];
}
/** The verbs `Solid.check` can check a pair for. */
export type CheckOperation = 'join' | 'cut' | 'common' | 'split_sheet' | 'trim' | 'merge' | 'intersect';
/** What `Solid.check` can find wrong with an argument. */
export type FindingKind = 'no_faces' | 'open' | 'region_wall' | 'non_manifold' | 'face_kind' | 'short_edge' | 'collapsed_edge'
  | 'sliver_face' | 'tiny_face' | 'tiny_body' | 'small_hole' | 'loose_edge' | 'curve_on_surface' | 'c0_inside'
  | 'self_intersection' | 'self_overlap' | 'unmeshable';
/**
 * One thing wrong with one argument (`Solid.check`): `kind` names it, `argument` is 0 for the
 * solid checked and 1 for `other`, and `index`, `other` and `size` are what the kind gives (null,
 * null and 0 where it gives none): `open` -- the edge (null for a trim naming none), its face, its
 * length; `face_kind` -- the face; `short_edge` -- the edge, its length; `collapsed_edge` -- the
 * trim; `sliver_face` -- the face, its width; `tiny_face` -- the face, its area; `tiny_body` --
 * its diagonal; `small_hole` -- the loop, its area or width; `loose_edge` -- the edge, how far its
 * sides part; `curve_on_surface` -- the edge (the trim, for a trim naming none), the face it
 * leaves, the largest deviation; `c0_inside` -- the face alone for a crease inside it, or the edge
 * and the lowest-numbered face it bounds for a kink along its curve, the angle in radians;
 * `self_intersection` -- the two faces (one face twice for a fold), the crossing's length;
 * `self_overlap` -- the two faces.
 * On the pair (`argument` 0, the index in the solid checked, other in `other`):
 * `merge_vertex` -- the two vertices, their distance; `merge_edge` -- the two edges, the
 * largest gap; `merge_face` -- the two faces, the largest separation; `tangent_face` -- the
 * two faces, the tangent stretch's length.
 */
export class Finding {
  private constructor();
  kind: FindingKind;
  argument: number;
  index: number | null;
  other: number | null;
  size: number;
}
/**
 * One entry of `Diagnostics`: `level`, `code` (a stable short snake_case name to match on),
 * `message` (for people), and the `faces`, `edges` and document `nodes` it is about. Frozen.
 */
export class Diagnostic {
  private constructor();
  readonly level: 'info' | 'warning' | 'error';
  readonly code: string;
  readonly message: string;
  readonly faces: readonly number[];
  readonly edges: readonly number[];
  readonly nodes: readonly string[];
}
/**
 * Structured diagnostics (`Solid.checkDiagnostics`, `Document.diagnostics`): the entries in their
 * source's order, and `json`, the library's own JSON text. Frozen; holds no library handle.
 */
export class Diagnostics implements Iterable<Diagnostic> {
  private constructor();
  readonly entries: readonly Diagnostic[];
  /** `[{"level", "code", "message", "faces", "edges", "nodes"}]`, as the library wrote it. */
  readonly json: string;
  readonly length: number;
  /** Entry `i` (negative counts from the end), or undefined. */
  at(i: number): Diagnostic | undefined;
  [Symbol.iterator](): Iterator<Diagnostic>;
}
/** An axis-aligned box: `lo` and `hi`, three-tuples. The broad phase's own shape
 *  (`Solid.boundsBox`, `Collider`'s own boxes). */
export class Box {
  lo: [number, number, number];
  hi: [number, number, number];
  constructor(lo: ArrayLike<number>, hi: ArrayLike<number>);
  /** This box moved by `frame` (rigid), boxed again on the world axes. */
  move(frame: FrameLike): Box;
  /** Whether this box and `other` share a point (touching counts). */
  overlaps(other: Box): boolean;
}
/**
 * True only if box `a` at `frameA` and box `b` at `frameB` cannot touch -- a separating axis
 * among the boxes' face normals and edge-direction crosses; touching is not apart. Sharper than
 * moving each box and asking `overlaps`, which boxes the *result* on the world axes again.
 */
export function boxesApart(a: Box, frameA: FrameLike, b: Box, frameB: FrameLike): boolean;
/** Counts of one `Collider.check` call -- see `CadaclysmBlacksmithColliderStats`'s own doc. */
export interface ColliderStats {
  considered: number;
  worldBoxes: number;
  orientedBoxes: number;
  skippedShare: number;
  cached: number;
  closedForm: number;
  meshed: number;
  refused: number;
  confirmed: number;
}
/**
 * One pair `Collider.check` found overlapping (`kind === 'overlap'`), or could not decide
 * (`kind === 'refused'`, `text` says why): `depth` the thinnest side of the overlap's world box (0
 * for a refused pair), `positions`/`normals` world xyz triples (three per triangle, unwelded) and
 * `indices` into them -- all empty for a refused pair.
 */
export class CollisionHit {
  private constructor();
  a: number;
  b: number;
  kind: 'overlap' | 'refused';
  depth: number;
  text: string;
  positions: Float64Array;
  normals: Float64Array;
  indices: Uint32Array;
  /** The exact overlap of this pair at the frames it was found at, as a new solid. Throws for a
   *  refused pair, or a collisions handle already closed some other way. */
  solid(): Solid;
}
/** What a clash row found: the parts' interiors overlap, their boundaries lie within the
 *  tolerance of each other, they are apart by less than the clearance, or the pair could not be
 *  decided. */
export type ClashKind = 'penetrating' | 'touching' | 'too_close' | 'refused';
/**
 * One pair `Collider.clash` or `clash` found: `a`, `b` the part indices (for one set or a collider
 * `a < b`; for two sets `a` indexes the first and `b` the second), `kind` (see `ClashKind`;
 * `text` says why for a refused pair). `distance` is the gap between the two boundaries (0 for a
 * penetrating or refused pair); `onA`/`onB` world points -- the closest pair, or for a
 * penetrating pair the centre of the overlap's world box. `kindA`, `indexA`, `edgeA` (and `B`)
 * say what each point lies on as `Solid.closest` does; for a penetrating or refused pair the
 * kinds are `'none'` and the indices and edges null. `refined` is true where the distance is
 * measured on the exact surfaces; `depth` the thinnest side of a penetrating pair's overlap box
 * (0 otherwise). Every row of one call keeps that call's handle alive until the last of them is
 * unreachable.
 */
export class Clash {
  private constructor();
  a: number;
  b: number;
  kind: ClashKind;
  distance: number;
  onA: number[];
  onB: number[];
  kindA: 'face' | 'edge' | 'vertex' | 'none';
  /** The kernel's id for side `a`'s feature; null for kind `'none'`. */
  indexA: number | null;
  /** The index `fillet` and `Solid.edges` use for side `a`'s edge; null for a face, a vertex, an edge the fillet table does not hold, or kind `'none'`. */
  edgeA: number | null;
  kindB: 'face' | 'edge' | 'vertex' | 'none';
  indexB: number | null;
  edgeB: number | null;
  refined: boolean;
  depth: number;
  text: string;
  /** The exact shared volume of this penetrating pair at the placement it was found at, as a new
   *  solid. Throws for a pair that is not penetrating. */
  solid(): Solid;
  /** Where this pair's two parts cross or coincide at the placement it was found at, as
   *  `Solid.intersect` reports it (a touching pair's shared face is an `Overlap`). Throws for a
   *  refused pair. */
  intersect(): Intersection;
}
/**
 * One pair `Collider.sweptClash` or `sweptClash` found: `a`, `b` the part indices (for one set or
 * a collider `a < b`; for two sets `a` indexes the first and `b` the second). `firstTime` is the
 * first time the pair came within the clearance, in pose units (pose `k` at time `k`; for a
 * refused pair the time it was refused at), and `first` the `Clash` there, at the frames the
 * motion places the parts at that time, so `first.solid()` and `first.intersect()` rebuild the
 * contact there. `intervals` are the time ranges the pair stays in clash, `[start, end]` pairs,
 * ascending and disjoint (none for a refused pair).
 */
export class SweptClash {
  private constructor();
  a: number;
  b: number;
  firstTime: number;
  first: Clash;
  intervals: [number, number][];
}
/**
 * A closed solid meshed once and asked where point after point lies (`Solid.classifier`). It keeps
 * its own reference to the body, so it answers on after that solid is closed. `close()` frees this
 * handle; so does leaving a `using` block or the garbage collector.
 */
export class Classifier {
  constructor(solid: Solid, tolerance?: number | null);
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** Where `point` is: inside, outside, or on within the tolerance of the boundary. */
  contains(point: Point3): Containment;
}
/**
 * A solid meshed once and asked for its nearest point to point after point (`Solid.projector`).
 * It keeps its own reference to the body, so it answers on after that solid is closed. `close()`
 * frees this handle; so does leaving a `using` block or the garbage collector.
 */
export class Projector {
  constructor(solid: Solid, tolerance?: number | null);
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** `Solid.closestPoint`'s answer at the projector's tolerance; null beyond `maxDistance` (undefined, null, NaN or Infinity: no limit). */
  closestPoint(p: Point3, maxDistance?: number | null): PointFoot | null;
  /** `Solid.curveClosestPoints`' answer at the projector's tolerance; null beyond `maxDistance` (undefined, null, NaN or Infinity: no limit). The projector's lock is held for the whole curve query. */
  curveClosestPoints(curve: NurbsCurve, maxDistance?: number | null): CurveBodyFoot | null;
}
/**
 * A triangle mesh and its search tree, built once and immutable: nearest points and nearest
 * points to a curve, answered exactly against it. `positions` and `indices` are `[x, y, z]`
 * triples, one flat list of numbers, or a typed array; both are copied. A zero-area triangle
 * answers as its longest edge. `close()` frees this handle; so does leaving a `using` block or
 * the garbage collector. Throws for no triangles, an index past the vertex count or a coordinate
 * that is not finite.
 */
export class TriangleMesh {
  constructor(positions: Iterable<Point3> | Iterable<number> | Float64Array, indices: Iterable<[number, number, number] | number[]> | Iterable<number> | Uint32Array);
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  readonly vertexCount: number;
  /** This mesh's content checksum (Rhino's `DataCRC`): a 64-bit FNV-1a hash of its positions, then its triangles, as a `BigInt` -- the same on every platform, in the web build and at any thread count; equal for a copy, changed by any edit. */
  checksum(): bigint;
  /** About how many bytes this mesh holds (Rhino's `MemoryEstimate`): positions, triangles and its search tree. */
  memoryEstimate(): number;
  readonly triangleCount: number;
  /** The box of every vertex as `[min, max]`. */
  readonly bounds: [number[], number[]];
  /** The triangles' area, the volume they enclose (signed by the winding) and its centroid (the area's for an open or flat mesh). */
  measure(): MeshMeasure;
  /** The silhouette seen along `direction` (and, with `boundary`, true by default, an open mesh's rim), chained into polylines, projected onto `plane` if given; throws `mesh_silhouette: ...`. */
  silhouette(direction: Point3, options?: SilhouetteOptions): Silhouette[];
  /** The silhouette seen from the point `eye` (a perspective view), as `silhouette`; throws `mesh_silhouette: ...`. */
  silhouetteFrom(eye: Point3, options?: SilhouetteOptions): Silhouette[];
  /** `count` points spread at random over the triangles by area, the same for the same `seed` (0 by default); throws `triangle_mesh_sample_points: ...` for a mesh with no area. */
  samplePoints(count: number, seed?: number): MeshSample[];
  /** Where the line `origin + t direction`, `t` in `[t0, t1]` (a ray by default), passes through the triangles, in increasing `t`; throws `triangle_mesh_line_hits: ...`. */
  lineHits(origin: Point3, direction: Point3, t0?: number, t1?: number): MeshHit[];
  /** Where the polyline through `points` passes through the triangles, `t` the segment index plus the fraction; throws `triangle_mesh_polyline_hits: ...`. */
  polylineHits(points: Iterable<Point3>): MeshHit[];
  /** The mesh cut by the plane through `origin` with `normal` (Rhino's Intersection.MeshPlane); throws `triangle_mesh_plane_section: ...` for a zero normal. */
  planeSection(origin: Point3, normal: Point3): MeshSection[];
  /** Where `point` lies against the mesh (Rhino's Mesh.IsPointInside): on within `tolerance` (null: to rounding), else by the winding number. */
  contains(point: Point3, tolerance?: number | null): Containment;
  /** The nearest point of the mesh to `p` (the lower triangle where several share it), or null beyond `maxDistance` (undefined, null, NaN or Infinity: no limit; a point on the mesh is within 0). Exact. */
  closestPoint(p: Point3, maxDistance?: number | null): MeshPoint | null;
  /** The nearest points of `curve` and the mesh (`crossing` true, distance 0, at the earliest crossing in `t`), or null beyond `maxDistance` (undefined, null, NaN or Infinity: no limit). A mesh has no inside. Exact. */
  curveClosestPoints(curve: NurbsCurve, maxDistance?: number | null): CurveMeshFoot | null;
  /** The vertices as `[x, y, z]` triples, in index order: what the constructor takes. */
  readonly positions: number[][];
  /** The triangles as `[i, j, k]` vertex-index triples: what the constructor takes. */
  readonly indices: number[][];
  /** The mesh as one file's bytes in `format`, any `meshFile` writes: the file's one body, uncoloured (a light grey in a glTF), 3MF in millimetres. `name` the body's (null or empty: `Mesh`). */
  file(format?: 'stl' | 'stl-ascii' | 'obj' | 'glb' | 'gltf' | '3mf' | 'ply' | 'ply-ascii', name?: string | null): Buffer;
  /** The mesh's defects (Rhino's `Mesh.Check`), counted on its own vertex indices -- nothing is welded first. */
  check(): MeshCheck;
  /** The topological vertices (Rhino's `Mesh.TopologyVertices`) as `[x, y, z]`: mesh vertices at one position are one. */
  topologyVertices(): number[][];
  /** The topological vertex of each mesh vertex, in mesh-vertex order. */
  topologyVertexOf(): number[];
  /** The topological edges, in the order first met, as `[a, b, triangles]` (1 naked, 2 manifold, more non-manifold). */
  topologyEdges(): [number, number, number][];
  /** The triangles round topological edge `edge`, ascending. */
  edgeTriangles(edge: number): number[];
  /** The naked topological edges (one triangle each), ascending; a closed mesh has none. */
  nakedEdges(): number[];
  /** How many disjoint pieces the mesh is (Rhino's `DisjointMeshCount`). */
  disjointCount(): number;
  /** The mesh repaired (Rhino's `Weld`, `CullDegenerateFaces`, `CullUnusedVertices`, `UnifyNormals`; Fusion's mesh repair "rebuild"): points within `weldTolerance` welded (undefined, null, 0 or NaN: a millionth of the box diagonal), degenerate and duplicate triangles and unused vertices dropped, each component oriented and each closed one pointed outward. Non-manifold edges are kept. Throws for a negative or infinite tolerance or a mesh left with no triangle. */
  repaired(weldTolerance?: number | null): { mesh: TriangleMesh; report: MeshRepairReport };
  /** The mesh with each boundary loop of at most `maxEdges` edges (undefined, null or 0: every loop) closed by a fair patch (Rhino's `FillHoles`, Fusion's "close holes"); `filled` the loops closed. Weld an STL mesh first (`repaired`). */
  holesFilled(maxEdges?: number | null): { mesh: TriangleMesh; filled: number };
  /** The mesh smoothed (Rhino's `Mesh.Smooth`) by `iterations` passes of `method` (default 'taubin', which does not shrink), `factor` in (0, 1]. With `keepBoundary` (default false) boundary points stay put; otherwise they move along the boundary only. */
  smoothed(iterations: number, factor: number, method?: MeshSmoothMethod, keepBoundary?: boolean): TriangleMesh;
  /** The mesh made a wall `thickness` thick (Fusion's mesh shell), grown 'inside' (the default: the mesh is the outer face), 'outside' or 'both' (half each way). An open mesh's rims are joined, so a sheet comes back closed. Orient it first (`repaired`). */
  shelled(thickness: number, direction?: MeshShellDirection): TriangleMesh;
  /** Every pair of triangles that cross or overlap (Rhino's `Mesh.GetSelfIntersections`), ascending. */
  selfIntersections(): MeshSelfIntersection[];
  /** A closed box from `min` to `max` (Rhino's `Mesh.CreateFromBox`), each face a grid of `divisions` (`[x, y, z]`, default `[1, 1, 1]`) cells, facing outward; throws `triangle_mesh_box: ...`. */
  static box(min: Point3, max: Point3, divisions?: [number, number, number] | ArrayLike<number>): TriangleMesh;
  /** The implicit field `f(x, y, z)` (inside where negative; with `gyroid`, `schwarz_p`, `diamond`, `smin`, `smax`, `metaballs`) over `bounds` (six numbers or two corners), meshed watertight by dual contouring at `voxel`; `maxVoxels` null or 0: 256^3. Throws `triangle_mesh_from_implicit: ...`. */
  static fromImplicit(f: string, bounds: ArrayLike<number> | [Point3, Point3], voxel: number,
    options?: { params?: Record<string, number> | Map<string, number> | null; maxVoxels?: number | null }): { mesh: TriangleMesh; report: ImplicitReport };
  /** An open grid of `divisions` (default `[1, 1]`) cells over `origin + s xAxis + t yAxis`, `s`, `t` in [0, 1], facing `xAxis x yAxis` (Rhino's `Mesh.CreateFromPlane`). */
  static plane(origin: Point3, xAxis: Point3, yAxis: Point3, divisions?: [number, number] | ArrayLike<number>): TriangleMesh;
  /** A UV sphere (Rhino's `Mesh.CreateFromSphere`): `segments` (default 32) round the z axis, `rings` (default 16) pole to pole. */
  static sphere(centre: Point3, radius: number, segments?: number, rings?: number): TriangleMesh;
  /** An icosphere (Rhino's `Mesh.CreateIcoSphere`), `20 * 4**subdivisions` triangles (default 3). */
  static icoSphere(centre: Point3, radius: number, subdivisions?: number): TriangleMesh;
  /** A quad sphere (Rhino's `Mesh.CreateQuadSphere`), `12 * subdivisions**2` triangles (default 8). */
  static quadSphere(centre: Point3, radius: number, subdivisions?: number): TriangleMesh;
  /** A cylinder from `base` to `top` (Rhino's `Mesh.CreateFromCylinder`), `segments` (default 32) round, capped where `caps` (default true). */
  static cylinder(base: Point3, top: Point3, radius: number, segments?: number, caps?: boolean): TriangleMesh;
  /** A cone from the circle round `base` to `apex` (Rhino's `Mesh.CreateFromCone`), `segments` (default 32) round, its base capped where `cap` (default true). */
  static cone(base: Point3, apex: Point3, radius: number, segments?: number, cap?: boolean): TriangleMesh;
  /** A torus round `axis` through `centre` (Rhino's `Mesh.CreateFromTorus`): core radius `major`, tube radius `minor`, `segments` (default 48) and `tubeSegments` (default 24) round. */
  static torus(centre: Point3, axis: Point3, major: number, minor: number, segments?: number, tubeSegments?: number): TriangleMesh;
  /** The planar region inside the closed polyline `outline`, less its `holes` (Rhino's `Mesh.CreateFromClosedPolyline`), a constrained Delaunay triangulation with no point added. */
  static fromPolylines(outline: Iterable<Point3>, holes?: Iterable<Iterable<Point3>>): TriangleMesh;
  /** A tube of `radius` along `curve` (Rhino's `Mesh.CreateFromCurvePipe`), `segments` (default 16) round, at stations within `tolerance` (null: a thousandth of its box diagonal); an open curve's tube capped where `caps` (default true). */
  static pipe(curve: NurbsCurve, radius: number, segments?: number, tolerance?: number | null, caps?: boolean): TriangleMesh;
  /** The open strip `curve` sweeps moved by `direction` (Rhino's `Mesh.CreateFromCurveExtrusion`), at the pipe's stations. */
  static extrusion(curve: NurbsCurve, direction: Point3, tolerance?: number | null): TriangleMesh;
  /** Everything inside this mesh or `other` (Rhino's `Mesh.CreateBooleanUnion`); both closed. */
  union(other: TriangleMesh): TriangleMesh;
  /** Everything inside this mesh and outside `other` (Rhino's `Mesh.CreateBooleanDifference`); throws for an empty result. */
  difference(other: TriangleMesh): TriangleMesh;
  /** Everything inside both meshes (Rhino's `Mesh.CreateBooleanIntersection`); throws `triangle_mesh_boolean: the result is empty` for meshes apart. */
  intersection(other: TriangleMesh): TriangleMesh;
  /** This mesh split by `other` (Rhino's `Mesh.CreateBooleanSplit`) as `[outside, inside]`, each closed by `other`'s surface, null where empty. */
  split(other: TriangleMesh): [TriangleMesh | null, TriangleMesh | null];
  /** This mesh subdivided `levels` times (default 1), each triangle into four (Loop where `smooth`, default true). */
  subdivided(levels?: number, smooth?: boolean): TriangleMesh;
  /** This mesh reduced to at most `targetTriangles` (Rhino's `Mesh.Reduce`) by quadric edge collapse. */
  reduced(targetTriangles: number): TriangleMesh;
  /** This mesh with every edge shorter than `minLength` collapsed (Rhino's `CollapseFacesByEdgeLength`); `collapsed` the collapses. */
  collapsedShortEdges(minLength: number): { mesh: TriangleMesh; collapsed: number };
  /** The lone offset surface `distance` along the normals (Rhino's `Mesh.Offset` without solidify); throws `triangle_mesh_offset: ...` for 0. */
  offset(distance: number): TriangleMesh;
  /** This mesh with naked edges within `distance` welded or split onto each other (Rhino's `HealNakedEdges`); `healed` the naked edges closed. */
  nakedEdgesHealed(distance: number): { mesh: TriangleMesh; healed: number };
  /** This mesh unwelded (Rhino's `Mesh.Unweld`) across edges whose normals are at least `angle` radians (default 0: every edge) apart. */
  unwelded(angle?: number): TriangleMesh;
  /** The point at `barycentric` on `triangle` (Rhino's `Mesh.PointAt`). */
  pointAt(triangle: number, barycentric: Point3): number[];
  /** The unit normal at `barycentric` on `triangle` (Rhino's `Mesh.NormalAt`). */
  normalAt(triangle: number, barycentric: Point3): number[];
  /** This mesh unwrapped (Rhino's `MeshUnwrapper`, LSCM), charts within `maxAngle` radians (null: 60 degrees), packed in 0..1. */
  unwrapped(maxAngle?: number | null): MeshUnwrap;
  /** Texture coordinates by projection (Rhino's plane, box, cylinder and sphere mappings): three `[u, v]` pairs a triangle, corners in index order; the frame `origin`, `zAxis`, `xAxis`, one repeat `size` along its x, y, z. */
  projectedUvs(projection?: 'planar' | 'box' | 'cylindrical' | 'spherical' | number, origin?: Point3, zAxis?: Point3, xAxis?: Point3, size?: Point3): [number, number][][];
  /** A colour per vertex, `[r, g, b, a]` in 0..1, sampled from `image` (PNG or JPEG bytes, or its path) at `uvs` (three pairs a triangle, nested or flat, or one a vertex; Rhino's `Mesh.CreateVertexColorsFromBitmap`). */
  vertexColours(image: Uint8Array | ArrayLike<number> | string, uvs: Iterable<ArrayLike<number> | ArrayLike<ArrayLike<number>>>, filter?: 'bilinear' | 'nearest', wrap?: 'repeat' | 'clamp', vOrigin?: 'bottom' | 'top'): number[][];
  /** `file` with a colour per vertex (`[r, g, b, a]` in 0..1, as `vertexColours` gives): PLY and OBJ per vertex, glTF `COLOR_0`, 3MF a colour group; STL uncoloured. */
  colouredFile(colours: Iterable<ArrayLike<number>>, format?: 'stl' | 'stl-ascii' | 'obj' | 'glb' | 'gltf' | '3mf' | 'ply' | 'ply-ascii', name?: string | null): Buffer;
}
/** A `TriangleMesh` unwrapped (`TriangleMesh.unwrapped`): each triangle's three corner `[u, v]`s, each triangle's chart, and how many charts. Frozen. */
export class MeshUnwrap {
  private constructor();
  readonly uvs: readonly (readonly (readonly [number, number])[])[];
  readonly charts: readonly number[];
  readonly chartCount: number;
}
/** `TriangleMesh.smoothed`'s method: Laplacian (shrinks) or Taubin (a Laplacian pass, then one back; does not shrink). */
export type MeshSmoothMethod = 'laplacian' | 'taubin';
/** `TriangleMesh.shelled`'s direction: the mesh is the outer face ('inside'), the inner one ('outside'), or half each way ('both'). */
export type MeshShellDirection = 'inside' | 'outside' | 'both';
/** A `TriangleMesh`'s defects (`TriangleMesh.check`), counted on its own vertex indices. Frozen. */
export interface MeshCheck {
  readonly vertices: number;
  readonly triangles: number;
  /** Vertices no triangle uses. */
  readonly unusedVertices: number;
  /** Triangles repeating a vertex or of no area. */
  readonly degenerateTriangles: number;
  /** Triangles with the same three vertices as an earlier one. */
  readonly duplicateTriangles: number;
  /** Edges of one triangle. */
  readonly boundaryEdges: number;
  /** The holes the boundary edges ring. */
  readonly boundaryLoops: number;
  /** Edges of three or more triangles. */
  readonly nonManifoldEdges: number;
  /** Edges two triangles walk the same way. */
  readonly disorientedEdges: number;
  /** Edge-connected components. */
  readonly components: number;
  /** No boundary, non-manifold, degenerate or duplicate, and oriented. */
  readonly closed: boolean;
  /** No disoriented edge. */
  readonly oriented: boolean;
}
/** What `TriangleMesh.repaired` did. Frozen. */
export interface MeshRepairReport {
  readonly weldedVertices: number;
  readonly unusedVertices: number;
  readonly degenerateTriangles: number;
  readonly duplicateTriangles: number;
  /** Triangles turned over to orient their component. */
  readonly flippedTriangles: number;
}
/** Two triangles of a `TriangleMesh` that cross or overlap (`TriangleMesh.selfIntersections`). Frozen. */
export interface MeshSelfIntersection {
  /** The lower triangle. */
  readonly a: number;
  /** The higher triangle. */
  readonly b: number;
  /** True where they lie in one plane over each other, false where they cross. */
  readonly overlap: boolean;
  /** The crossing segment's ends, or two far-apart points of the overlap. */
  readonly p: number[];
  readonly q: number[];
}
/** A hidden-line line's kind, `HLR_KINDS[code]`. */
export type HlrKind = 'sharp' | 'smooth' | 'outline' | 'iso' | 'boundary';
/** `HlrLine.kind` by its `CADACLYSM_BLACKSMITH_HLR_*` code. */
export const HLR_KINDS: readonly HlrKind[];
/** `new Page(units)`: the DXF unit codes. */
export const PAGE_UNITS: Readonly<{ unitless: 0; in: 1; ft: 2; mm: 4; cm: 5; m: 6 }>;
/**
 * How `hlr`, `hlrMesh` and `projectedOutline` see the solids: `direction` (from the eye toward
 * the model; default `[0, 1, 0]`, the front) and `up` (default `[0, 0, 1]`) for a parallel view,
 * or `eye` and `target` for a perspective (not both `direction` and `eye`); `tolerance` null or
 * 0 the inputs' effective tolerance; `iso` isocurves each way on every face (solids);
 * `smoothAngle` radians, default one degree (solids); `featureAngle` radians, default thirty
 * degrees (meshes).
 */
export interface HlrOptions {
  direction?: Point3 | null;
  up?: Point3 | null;
  eye?: Point3 | null;
  target?: Point3 | null;
  tolerance?: number | null;
  iso?: number | null;
  smoothAngle?: number | null;
  featureAngle?: number | null;
}
/** One line of a hidden-line view: its Béziers on the view plane (z 0) and in space, the same spans. */
export class HlrLine {
  readonly kind: HlrKind;
  readonly visible: boolean;
  /** Which of the solids (or meshes) given it belongs to. */
  readonly solid: number;
  /** `['edge', id]`, `['face', index]` or `['mesh_edge', a, b]`. */
  readonly source: readonly ['edge' | 'face', number] | readonly ['mesh_edge', number, number];
  readonly beziers2d: SilhouetteCurves;
  readonly beziers3d: SilhouetteCurves;
  readonly length2d: number;
  readonly length3d: number;
}
/** What a hidden-line removal did. */
export interface HlrReport {
  readonly candidates: number; readonly segments: number; readonly crossings: number; readonly pieces: number;
  readonly degenerate: number; readonly rays: number; readonly meshHits: number; readonly rejected: number;
  readonly grazes: number; readonly unsettled: number; readonly meshOnly: number; readonly fallbackEdges: number;
  readonly failedSolids: number; readonly candidateLength: number; readonly degenerateLength: number;
}
/**
 * A hidden-line view of solids or meshes: its lines, what the removal did and the tolerance it
 * worked at. Placed on a drawing with `Page.addView`. `close()` frees its handle; so does leaving
 * a `using` block or the garbage collector.
 */
export class Hlr {
  private constructor();
  readonly lines: readonly HlrLine[];
  readonly report: HlrReport;
  readonly tolerance: number;
  readonly length: number;
  visible(): HlrLine[];
  hidden(): HlrLine[];
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
}
/**
 * Hidden-line removal of `solids`, each where it stands, every solid hiding the others. View
 * coordinates are the camera's (x right, y up). Throws for no solids and refused words.
 */
export function hlr(solids: Iterable<Solid>, options?: HlrOptions): Hlr;
/** `hlr` of triangle meshes: feature edges, boundaries and outlines; each `source` a `mesh_edge`. */
export function hlrMesh(meshes: Iterable<TriangleMesh>, options?: HlrOptions): Hlr;
/** The boundary of the union of the solids' projections, as closed profiles in view coordinates; a through hole seen along its axis is a hole. */
export function projectedOutline(solids: Iterable<Solid>, options?: HlrOptions): Profile[];
/** What `spunProfile` gives: the closed profiles, the worst distance of a fitted piece from the exact outline (0 when none was fitted) and how many pieces were fitted. */
export class SpunProfile {
  private constructor();
  readonly profiles: Profile[];
  readonly deviation: number;
  readonly fitted: number;
}
/** The spun profile of the solids about `axis` (Fusion's createSpunProfile), cut by the half plane toward `toward`: profile x the distance from the axis, y the height along it; free-form folds fitted within `tolerance` (null: a millionth of the outline's size). */
export function spunProfile(solids: Iterable<Solid>, axis: AxisLine, toward: Point3, tolerance?: number | null): SpunProfile;
/**
 * A flat drawing page: hidden-line views, profiles, hatches and text, written as SVG or DXF
 * R2000. Each `add*` changes the page and returns it. `close()` frees its handle; so does leaving
 * a `using` block or the garbage collector.
 */
export class Page {
  constructor(units?: keyof typeof PAGE_UNITS);
  readonly entityCount: number;
  /** `view`'s lines, a view point `p` landing at `at + scale * p`, on the layers `visible`, `outline`, `smooth`, `iso` and `hidden`. */
  addView(view: Hlr, at?: [number, number], scale?: number): this;
  /** `profile` on `layer` (null: `0`), moved by `at`. */
  addProfile(profile: Profile, at?: [number, number], layer?: string | null): this;
  /** `profile` hatched (`SOLID`, `ANSI31`, `ANSI37`, `ANSI32`/`STEEL`) on `layer` (null: `hatch`), moved by `at`. */
  addHatch(profile: Profile, pattern?: string, angle?: number, scale?: number, at?: [number, number], layer?: string | null): this;
  /** The `Hatch` `hatch` on `layer` (null: `hatch`), its plane taken as the page, moved by `at`; a pattern not built in goes to DXF with its definition. */
  addHatchValue(hatch: Hatch, at?: [number, number], layer?: string | null): this;
  /** One line of text on `layer` (null: `text`). */
  addText(text: string, at: [number, number], height: number, angle?: number, halign?: 'left' | 'center' | 'right',
    valign?: 'baseline' | 'bottom' | 'middle' | 'top', layer?: string | null): this;
  /** The page as SVG, one group per layer. */
  svg(): string;
  /** The page as DXF R2000 (`AC1015`) text. */
  dxf(): string;
  /** `flat`'s flat pattern at `at`: the outline on `OUTLINE`, bend lines on `BEND_UP`/`BEND_DOWN`; `extents` the zones' edges on `BEND_EXTENT`, `table` a ruled bend table on `BEND_TABLE`, `labels` a label on each line, `notes` a bend note under each on `BEND_NOTE`, `dimensions` the overall width and height on `DIMENSION`, `folded` the folded part's front view beside the flat on `FOLDED`/`FOLDED_HIDDEN`. */
  addFlatPattern(flat: FlatPattern, at?: [number, number], extents?: boolean, table?: boolean, labels?: boolean, notes?: boolean,
    dimensions?: boolean, folded?: boolean): this;
  /** A model view of `solids`: `options` (`view`, `at`, `scale`, `tolerance`, ...). The view's number. */
  addModelView(solids: Solid[], options?: Record<string, unknown> | null): number;
  /** A view derived from `parent`: `kind` `'projected'`, `'auxiliary'`, `'section'` or `'detail'`. The view's number. */
  addDerivedView(parent: number, kind: string, options?: Record<string, unknown> | null): number;
  /** A break on `view` between `start` and `end` along `axis`, `gap` wide on the paper. The band's number. */
  addViewBreak(view: number, start: number, end: number, axis?: string, gap?: number): number;
  /** A dimension (or the `'auto'` set) on `view`. How many were added. */
  addDimension(view: number, kind: string, options?: Record<string, unknown> | null): number;
  /** `sketch`'s dimensional constraints on `view`. How many were added. */
  addSketchDimensions(view: number, sketch: Sketch, options?: Record<string, unknown> | null): number;
  /** A hole table for `view`. How many holes it lists. */
  addHoleTable(view: number, options?: Record<string, unknown> | null): number;
  /** The page as a sheet of paper (`size`, `orientation`, `margin`, `border`, `zones`, `projection`, `titleBlock`), replacing any it had. */
  setPaper(options?: Record<string, unknown> | null): this;
  /** Defines or restyles layer `name` (`colour`, `weight`, `linetype`). */
  setLayer(name: string, options?: Record<string, unknown> | null): this;
  /** Annotations of `kind` on `view` (-1: loose on the sheet). How many were added. */
  addAnnotation(view: number, kind: string, options?: Record<string, unknown> | null): number;
  /** A `'revision'` or `'general'` table of `rows`. Its row count. */
  addTable(kind?: string, rows?: Iterable<unknown> | null, options?: Record<string, unknown> | null): number;
  /** A parts list from `assembly`'s bill of materials (`columns`, `mode`, `groupBy`, `at`, `balloons`). Its row count. */
  addPartsList(assembly: Assembly, options?: Record<string, unknown> | null): number;
  /** The page as a one-page PDF. */
  pdf(): Buffer;
  /** The page's views, dimensions, tables, paper, annotations, balloons and layers. */
  info(): {
    views: Array<Record<string, any>>; dimensions: Array<Record<string, any>>; tables: Array<Record<string, any>>;
    paper: { size: string; width: number; height: number; fields: Record<string, string> } | null;
    annotations: Array<{ kind: string; view: number | null; text: string }>;
    balloons: Array<{ item: string; view: number }>;
    layers: Array<{ name: string; colour: [number, number, number]; weight: number | null; linetype: string }>;
  };
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
}
/** `pages` as one PDF, a page each in order; each title block's `sheet` reads `n / count`. */
export function pagesPdf(pages: Iterable<Page>): Buffer;
/** A DXF file's closed loops as profiles, holes nested; `tolerance` null the effective tolerance over the drawing's extents. */
export function dxfProfiles(text: string, tolerance?: number | null): Profile[];
/** An SVG file's closed shapes as profiles, chained and nested as `dxfProfiles` does. */
export function svgProfiles(text: string, tolerance?: number | null): Profile[];
/**
 * A drawing file read whole: a DXF file (text or binary) or a .dwg file (reads .dwg files from R2000 to
 * 2018), the reader chosen from the bytes, not the file name. Model space is drawn as
 * it is read: frozen and off layers hidden, paper space left to the layouts; each layout draws as its sheet.
 * Throws `BuildError` for a file neither reader reads. `close()` frees it, so does leaving a `using` block or
 * the garbage collector.
 */
export class DrawingFile {
  private constructor();
  /** Reads a drawing file's bytes. */
  static fromBytes(data: Uint8Array | ArrayLike<number>): DrawingFile;
  /** Reads the drawing file at `filePath` (.dxf or .dwg; the bytes decide which). */
  static read(filePath: string): DrawingFile;
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** The entities model space draws. */
  readonly entityCount: number;
  /** The layers' names, in the file's order (`0` first). */
  readonly layers: string[];
  /** What model space's read left out, by name (`POINT (not drawn)`, ...), with how many of each. */
  readonly skipped: Map<string, number>;
  /** The layouts' names in tab order, `Model` first. */
  readonly layouts: string[];
  /** Each raster image's file as the drawing names it, `""` where it names none. Images are not drawn. */
  readonly images: string[];
  /** The drawing of `layout` (any case) as SVG: model space for null or `"Model"`. Throws `BuildError` for a name that is not a layout. */
  svg(layout?: string | null): string;
  /** The drawing of `layout`, as `svg` chooses it, as DXF R2000 text. */
  dxf(layout?: string | null): string;
  /** Model space's closed loops as profiles, chained and nested as `dxfProfiles` does. */
  profiles(tolerance?: number | null): Profile[];
}
/**
 * An untrimmed NURBS surface, immutable: nearest points and nearest points to a curve, answered
 * exactly against it. `points` is the control net of `counts = [nU, nV]` points, rows along `u`
 * (point `i * nV + j` is row `i`, column `j`): `[x, y, z]` triples, one flat list of numbers, or a
 * typed array. Degrees 1 to 7 (3 by default); `weights` one per point (positive and finite) or
 * null for a plain B-spline; `knotsU`/`knotsV` the full clamped knot vectors (`n + degree + 1`
 * each) or null for clamped and uniform over [0, 1]. Everything is copied. `close()` frees this
 * handle; so does leaving a `using` block or the garbage collector. Throws for a degree out of
 * range, too few points for a degree, a point that is not finite, a bad weight, bad knots, or a
 * net that is not its counts' points.
 */
export class NurbsSurface {
  constructor(points: Iterable<Point3> | Iterable<number> | Float64Array, counts: Iterable<number> | [number, number], degreeU?: number, degreeV?: number,
    weights?: Iterable<number> | Float64Array | null, knotsU?: Iterable<number> | Float64Array | null, knotsV?: Iterable<number> | Float64Array | null);
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** The fit's bound on the distance from the exact surface: set only by `offset`, `fromEquation` and `fromHeight`, else null. */
  readonly fitError: number | null;
  /** The surface of the formulas `x(u, v)`, `y(u, v)`, `z(u, v)` (text in the expression language, angles in radians) over `u` and `v`, fitted in the formulas' own parameters (its domain is the rectangle); `fitError` the report's `error`. Throws `nurbs_surface_from_equation: ...`. */
  static fromEquation(x: string, y?: string | null, z?: string | null, options?: EquationSurfaceOptions): { surface: NurbsSurface; report: EquationSurfaceReport };
  /** The height field `z = f(x, y)` over the rectangle `x`, `y` as a surface over that rectangle (never closed). Throws `nurbs_surface_from_height: ...`. */
  static fromHeight(z: string, options?: HeightOptions): { surface: NurbsSurface; report: EquationSurfaceReport };
  /** This surface's content checksum (Rhino's `DataCRC`): a 64-bit FNV-1a hash of its degrees, control counts, control net, weights and knots, as a `BigInt` -- the same on every platform, in the web build and at any thread count; equal for a copy, changed by any edit. */
  checksum(): bigint;
  /** About how many bytes this surface holds (Rhino's `MemoryEstimate`): its control net, weights and knots, and its kept Bezier patches. */
  memoryEstimate(): number;
  /** The degree along `u`. */
  readonly degreeU: number;
  /** The degree along `v`. */
  readonly degreeV: number;
  /** The control net's size, `[nU, nV]`. */
  readonly counts: [number, number];
  /** The parameter domain, `[[u0, u1], [v0, v1]]`. */
  readonly domain: [[number, number], [number, number]];
  /** The point at `(u, v)`. Throws for a parameter outside the domain or not finite. */
  pointAt(u: number, v: number): number[];
  /** The unit normal at `(u, v)` (`dS/du x dS/dv`, normalised). Throws for a parameter outside the domain or not finite, or at a pole. */
  normalAt(u: number, v: number): number[];
  /** The whole surface as an open one-face sheet. The sheet's face is this surface reparametrised over [0, 1] x [0, 1]: its `Solid.faceSurface` has domain [0, 1]^2, not this one's. */
  toSheet(): Solid;
  /** Where this untrimmed surface and `other` meet (Rhino's Intersection.SurfaceSurface): both as sheets, intersected as `Solid.intersect` (every chain's faces 0). */
  intersect(other: NurbsSurface, tolerance?: number | null, progress?: Progress | CallOptions | null): Intersection;
  /** The nearest point of the surface to `p` (the lower `u`, then `v`, among equal distances), or null beyond `maxDistance` (undefined, null, NaN or Infinity: no limit; a point on the surface is within 0). Exact. */
  closestPoint(p: Point3, maxDistance?: number | null): SurfacePoint | null;
  /** The nearest points of `curve` and the surface (`crossing` true, distance 0, at the earliest crossing in `t`), or null beyond `maxDistance` (undefined, null, NaN or Infinity: no limit). Exact. */
  curveClosestPoints(curve: NurbsCurve, maxDistance?: number | null): CurveSurfaceFoot | null;
  /** The control net, `nU * nV` `[x, y, z]` points, rows along `u` (point `i * nV + j` is row `i`, column `j`). */
  controlPoints(): number[][];
  /** The weights, one per control point in the net's order (all 1 for a plain B-spline). */
  weights(): number[];
  /** The full knot vector along `direction`: `n + degree + 1` values. */
  knots(direction: SurfaceDirection): number[];
  /** The same surface raised `by` degrees along `direction` (to at most 12) -- exactly. */
  elevate(direction: SurfaceDirection, by?: number): NurbsSurface;
  /** The knot `t` (strictly inside the domain) inserted `times` times along `direction` -- the same surface, exactly. */
  insertKnot(direction: SurfaceDirection, t: number, times?: number): NurbsSurface;
  /** All of `knots` (non-decreasing, each strictly inside the domain) inserted along `direction` -- the same surface, exactly. */
  refineKnots(direction: SurfaceDirection, knots: Iterable<number>): NurbsSurface;
  /** Up to `times` copies of the inner knot `t` along `direction` removed while every row stays within `tolerance` (undefined or null: the net's effective tolerance); `removed` how many went. */
  removeKnot(direction: SurfaceDirection, t: number, times?: number, tolerance?: number | null): { surface: NurbsSurface; removed: number };
  /** The surface continued `length` past `side` along its own end polynomials: curvature-continuous, every old `(u, v)` keeping its point. */
  extend(side: SurfaceSide, length: number): NurbsSurface;
  /** This surface moved `distance` along its normal (Rhino's Surface.Offset), refitted within `tolerance`; `fitError` is the fit's bound, 0 for a plane. */
  offset(distance: number, tolerance?: number | null): NurbsSurface;
  /** This surface lowered to `degree` along `direction` within `tolerance` (null: effective; OCCT's BSplSLib degree reduction): non-rational, same domain, the other direction untouched; `fitError` bounds the distance at equal (u, v). Throws `nurbs_surface_reduce_degree: ...`. */
  reduceDegree(direction: SurfaceDirection, degree: number, tolerance?: number | null): NurbsSurface;
  /** `profile` revolved once about `axis` while `rail` scales it (Rhino's CreateRailRevolvedSurface); with `scaleHeight` its heights along the axis scale too. Exact. */
  static railRevolve(profile: NurbsCurve, rail: NurbsCurve, axis: AxisLine, scaleHeight?: boolean): NurbsSurface;
  /** This surface and `other` joined along a side they share into one surface (Rhino's MergeSurfaces); `tolerance` defaults to 1e-6, null the nets' effective tolerance. */
  merge(other: NurbsSurface, tolerance?: number | null): NurbsSurface;
  /** `count` surfaces evenly between this surface and `other`, surface `i` at `(i + 1) / (count + 1)` (Rhino's CreateTweenSurfaces family), by `'matching'` unless `method` says otherwise; `samples` is required by `'sampling'` and `'arc_length'` and refused otherwise; `align` lays `other` over this surface first. */
  tween(other: NurbsSurface, count: number, method?: SurfaceTweenMethod, samples?: number | null, align?: boolean, tolerance?: number | null): NurbsSurface[];
  /** This surface laid over `other` (the nearest of its eight orientations, a shared seam lined up too); `orientation` is 1 u reversed, 2 v reversed, 4 swapped, 0 as given. Throws `nurbs_surface_lined_up: ...`. */
  linedUpWith(other: NurbsSurface, tolerance?: number | null): { surface: NurbsSurface; orientation: number };
  /** The point and its partials to second order at `(u, v)`: `[S, Su, Sv, Suu, Suv, Svv]`, three numbers each. */
  secondDerivatives(u: number, v: number): [number[], number[], number[], number[], number[], number[]];
  /** The principal, Gaussian and mean curvatures and the principal directions at `(u, v)`. Throws at a pole. */
  curvature(u: number, v: number): SurfaceCurvature;
  /** The point and its partials to third order at `(u, v)`: `[S, Su, Sv, Suu, Suv, Svv, Suuu, Suuv, Suvv, Svvv]`, three numbers each. */
  thirdDerivatives(u: number, v: number): number[][];
  /** How the principal, Gaussian and mean curvatures change at `(u, v)` along `direction` (not along the normal; Onshape's evFaceCurvatureDerivative). Throws at a pole. */
  curvatureDerivative(u: number, v: number, direction: Point3): CurvatureDerivative;
  /** The bicubic Hermite surface through a `u.length` x `v.length` grid: each node's point, `dS/du`, `dS/dv` and twist (node `(i, j)` at `i * v.length + j`). */
  static hermite(u: Iterable<number>, v: Iterable<number>, points: Iterable<Point3> | Iterable<number> | Float64Array, du: Iterable<Point3> | Iterable<number> | Float64Array,
    dv: Iterable<Point3> | Iterable<number> | Float64Array, twists: Iterable<Point3> | Iterable<number> | Float64Array): NurbsSurface;
}
/** A `NurbsSurface`'s parameter direction. */
export type SurfaceDirection = 'u' | 'v';
/** A `NurbsSurface`'s side, for `extend`. */
export type SurfaceSide = 'u_start' | 'u_end' | 'v_start' | 'v_end';
/** What `Solid.untrim` takes off a face. */
export type Untrim = 'holes' | 'outer' | 'all';
/** How `Solid.ruledFromEdges` rules off each edge. */
export type Ruling = 'tangent' | 'normal' | 'direction';
/** How `Solid.divideFaces` divides faces. */
export type DivideFaces = 'closed' | 'angle' | 'area' | 'continuity';
/** What `Solid.healSmallSolids` does with a small solid. */
export type SmallSolidMode = 'remove' | 'merge' | 'merge_else_remove';
/** What `Solid.healSmallSolids` did: the healed solid, and how many small solids it removed, merged into a neighbour and kept. */
export interface SmallSolidsHealed { solid: Solid; removed: number; merged: number; kept: number }
/** What `Solid.restrictBsplines` did: the tolerance used, the surfaces and edge curves refitted, the furthest a refit moved, and how many were outside a cap and left. */
export interface RestrictReport { tolerance: number; surfaces: number; curves: number; maxDeviation: number; refused: number }
/** `Solid.restrictBsplines`' answer: the restricted solid and its report. */
export interface RestrictBsplines { solid: Solid; report: RestrictReport }
/** One step of `Solid.process` (and of the reader's `heal` open option): `op` one of `sew`, `heal`, `recognize`, `convert_to_nurbs`, `convert_to_revolution`, `restrict_bsplines`, an optional `name`, and the operator's parameters. */
export interface ProcessStep { op: string; name?: string; [parameter: string]: unknown }
/** One record of `Solid.process`' report: the step's `op`, its `name` where given, what it `changed`, and the operator's own figures. */
export interface ProcessRecord { op: string; name?: string; changed: number; [figure: string]: unknown }
/** `Solid.process`' answer: the healed solid and one record a step. */
export interface Processed { solid: Solid; report: ProcessRecord[] }
/** `Solid.purgePlacement`'s answer: the solid with the non-rigid part baked in, and the rigid rest to place it by. */
export interface PurgedPlacement { solid: Solid; rigid: Transform }
/** What `Solid.reshape` changes: faces by index, edges as Edges or indices into `edges()`, vertices by index into `vertexRef`'s list. */
export interface ReshapeChanges {
  removeFaces?: Iterable<number>;
  replaceFaces?: Iterable<[number, Solid]>;
  removeEdges?: Iterable<Edge | number>;
  replaceEdges?: Iterable<[Edge | number, NurbsCurve]>;
  removeVertices?: Iterable<number>;
  replaceVertices?: Iterable<[number, Point3]>;
}
/**
 * A surface's bending at a point (`NurbsSurface.curvature`), signed about `normal` (`dS/du x dS/dv`,
 * unit): positive where the surface bends toward the normal. `k1 >= k2` are the principal curvatures,
 * `dir1` and `dir2` their unit directions, `gaussian = k1 * k2`, `mean = (k1 + k2) / 2`. Frozen.
 */
export class SurfaceCurvature {
  private constructor();
  readonly k1: number;
  readonly k2: number;
  readonly dir1: number[];
  readonly dir2: number[];
  readonly gaussian: number;
  readonly mean: number;
  readonly normal: number[];
}
/**
 * How a surface's bending changes at a point along `direction` (`NurbsSurface.curvatureDerivative`):
 * the principal curvatures, the unit direction the rates are taken along, each curvature's rate per
 * unit length along it and its gradient on the surface. `umbilic` where k1 == k2 (every point of a
 * sphere): the rates and gradients are then the mean curvature's. Frozen.
 */
export class CurvatureDerivative {
  private constructor();
  readonly k1: number;
  readonly k2: number;
  readonly direction: number[];
  readonly dK1: number;
  readonly dK2: number;
  readonly dGaussian: number;
  readonly dMean: number;
  readonly gradK1: number[];
  readonly gradK2: number[];
  readonly gradGaussian: number[];
  readonly gradMean: number[];
  readonly umbilic: boolean;
}
/**
 * Parts meshed once, asked pose after pose which of them interfere. `close()` frees this handle;
 * so does leaving a `using` block or the garbage collector.
 */
export class Collider {
  /**
   * `solids` at rest, meshed at `tolerance`; `groups` one group index per solid (omitted: each
   * solid its own group -- `check` then takes one frame per solid), `allowed` pairs of part
   * indices never tested (designed contacts, flattened: `[a0, b0, a1, b1, ...]`).
   */
  constructor(solids: Solid[], tolerance?: number | null, groups?: ArrayLike<number> | null, allowed?: ArrayLike<number>);
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** How many groups this collider has -- the highest group index past the constructor, plus one. */
  readonly groupCount: number;
  readonly stats: ColliderStats;
  /**
   * The pairs that interfere, or could not be decided, with each group placed at its matching
   * frame in `frames` (one per group, in group order). `share`: omitted, every pair past the box
   * filters is decided now; `[k, n]`, only those whose index is `k` modulo `n`. `[k, 0]` is the
   * same as omitted: the C ABI reads `n` 0 as every pair.
   */
  check(frames: FrameLike[], share?: [number, number] | null): CollisionHit[];
  /**
   * Every pair of parts that penetrates, touches or lies within `clearance` (0 by default; zero
   * or more) of the other, as `Clash` rows in pair order, with each group placed at its matching
   * frame in `frames` (as for `check`); `share` as for `check`. The collider keeps each measured
   * part's closest mesh for its lifetime. Throws for a negative or non-finite `clearance`, the
   * wrong number of frames or a bad `share`.
   */
  clash(frames: FrameLike[], clearance?: number, share?: [number, number] | null): Clash[];
  /**
   * Every pair of parts that penetrates, touches or comes within `clearance` (0 by default) of
   * the other anywhere on the path through `poses` -- not only at the poses -- as `SweptClash`
   * rows in pair order. `poses` is two or more poses, each the `frames` `clash` takes. Between
   * two poses each group moves rigidly about the centre of its rest box (straight line, steady
   * shorter-way rotation); time runs in pose units. `resolution` (1e-3 by default, in (0, 1]) is
   * how closely an interval's end is found; `maxSteps` (100000 by default) the pose-wise tests
   * one pair may take -- past it the pair is a `'refused'` row. `share` as for `check`, over the
   * pairs whose swept boxes meet. Throws for fewer than two poses, the wrong number of frames in
   * a pose, a bad frame, `clearance`, `resolution` or `share`, or `maxSteps` 0.
   */
  sweptClash(poses: Iterable<Iterable<FrameLike>>, clearance?: number, resolution?: number, maxSteps?: number, share?: [number, number] | null): SweptClash[];
}
/** An R-tree box: `[min, max]` (two triples), a `Box`, `{ min, max }`, or 6 numbers `[minx, miny, minz, maxx, maxy, maxz]`; a point (3 numbers) stands for a zero box. */
export type RTreeBox = [ArrayLike<number>, ArrayLike<number>] | Box | { min: ArrayLike<number>; max: ArrayLike<number> } | ArrayLike<number>;
/** One `within` / `nearest` answer: `[id, distance]`, the distance from the point to the entry's box (0 inside it). */
export type RTreeHit = [number, number];
/** One overlapping pair of entry ids, `[a, b]`. */
export type RTreePair = [number, number];
/**
 * A spatial index over boxes with ids (an R*-tree). Ids are whole numbers from 0 to 4294967295,
 * the caller's own, and may repeat. Answers come in a fixed order: `search` ids ascending,
 * `within` / `nearest` by distance then id, pairs ascending. The tree changes in place;
 * `close()` frees it; so does leaving a `using` block or the garbage collector.
 */
export class RTree {
  /** An empty tree. */
  constructor();
  /** A tree over `[id, box]` pairs at once, packed: fuller and faster to query than inserting them one by one. */
  static fromBoxes(entries: Iterable<[number, RTreeBox]>): RTree;
  /** A tree over `points`, each a zero box whose id is its index. */
  static fromPoints(points: Iterable<Point3>): RTree;
  /** A tree over a mesh's triangles (three indices into `positions` each), one entry per triangle, its id the triangle's index, its box its three corners' box. */
  static fromTriangles(positions: Iterable<Point3>, triangles: Iterable<ArrayLike<number>>): RTree;
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** How many entries the tree holds. */
  readonly count: number;
  /** The union of every entry's box as `[min, max]`, or null for an empty tree. */
  readonly bounds: [number[], number[]] | null;
  /** Add the entry `[id, box]`, `box` a box or a point. */
  insert(id: number, box: RTreeBox): void;
  /** Take out one entry equal to `[id, box]` (the box it was inserted with); false when there is none. */
  remove(id: number, box: RTreeBox): boolean;
  /** The ids of every entry whose box meets `box` (touching counts), ascending. */
  search(box: RTreeBox): number[];
  /** Every entry whose box is within `r` of `point`, by distance then id. */
  within(point: Point3, r: number): RTreeHit[];
  /** The `k` (0 to 1,000,000) entries nearest `point`, by distance then id; all of them when `k` is over the count. */
  nearest(point: Point3, k: number): RTreeHit[];
  /** Every entry whose box the ray `origin + t * direction`, `0 <= t <= maxT` (Infinity by default), meets, as `[id, t]` by `t` then id, `t` where the ray enters the box (0 inside it). */
  ray(origin: Point3, direction: Point3, maxT?: number): RTreeHit[];
  /** Every pair `[a, b]`, `a` an entry of this tree and `b` one of `other`, at most `slack` (0 by default) apart, ascending. */
  overlaps(other: RTree, slack?: number): RTreePair[];
  /** Every unordered pair of distinct entries at most `slack` apart, once each as `[smaller id, larger id]`, ascending. */
  selfOverlaps(slack?: number): RTreePair[];
}
/** For each of `needles`, the indices of the `hay` points within `limit` of it, by distance then index. */
export function closestPoints(hay: Iterable<Point3>, needles: Iterable<Point3>, limit: number): number[][];
/** For each of `needles`, the indices of the `k` (0 to 1,000,000) nearest `hay` points, by distance then index. */
export function kNeighbors(hay: Iterable<Point3>, needles: Iterable<Point3>, k: number): number[][];
/** How `PolygonSet.buffer` joins the corners that open up. */
export type PolygonJoin = 'round' | 'mitre' | 'miter' | 'bevel';
/** How `PolygonSet.bufferPolyline` caps a polyline's ends. */
export type PolygonCap = 'round' | 'flat' | 'square';
/**
 * Any number of straight-sided polygons in the plane, each an outer ring and holes: the 2D
 * geometry of a floor plan, with booleans, the buffer, measures and point/polyline questions.
 * Immutable: every verb returns a new set. Native library only for now (not over the wasm).
 */
export class PolygonSet {
  /** The empty set. */
  constructor();
  /** A set of `[outer, holes]` polygons, kept as written (either winding) and not re-cut. */
  static fromPolygons(polygons: Iterable<[Iterable<Point2>, Iterable<Iterable<Point2>>?]>): PolygonSet;
  /** One polygon: `outer` and its `holes`. */
  static fromRings(outer: Iterable<Point2>, holes?: Iterable<Iterable<Point2>>): PolygonSet;
  /** `profile` flattened to a set, its sides walked within `tolerance` (null, the default: the profile's effective tolerance). */
  static fromProfile(profile: Profile, tolerance?: number | null): PolygonSet;
  /** Everything in any of `sets`, merged in one pass. */
  static unionAll(sets: Iterable<PolygonSet>): PolygonSet;
  /** The region within `distance` (> 0) of the polyline `points`; `quadSegs` 16, `join` 'round', `mitreLimit` 5 and `cap` 'round' by default. */
  static bufferPolyline(points: Iterable<Point2>, distance: number,
    options?: { quadSegs?: number; join?: PolygonJoin; mitreLimit?: number; cap?: PolygonCap }): PolygonSet;
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** `[[outer, [hole, ...]], ...]`, rings as `[x, y]` lists, no closing point repeated. */
  readonly polygons: [number[][], number[][][]][];
  /** Whether the set has no polygons. */
  readonly isEmpty: boolean;
  /** How many polygons. */
  readonly count: number;
  /** Re-cut into valid polygons: crossings resolved, overlaps merged. */
  cleaned(): PolygonSet;
  union(other: PolygonSet): PolygonSet;
  intersection(other: PolygonSet): PolygonSet;
  difference(other: PolygonSet): PolygonSet;
  symmetricDifference(other: PolygonSet): PolygonSet;
  /** `intersection(other).area`, without building the intersection. */
  intersectionArea(other: PolygonSet): number;
  /** `difference(other).area`, without building the difference. */
  differenceArea(other: PolygonSet): number;
  /** The set grown by `distance` (shrunk where negative; 0 cleans it); `quadSegs` 16, `join` 'round' and `mitreLimit` 5 by default. */
  buffer(distance: number, options?: { quadSegs?: number; join?: PolygonJoin; mitreLimit?: number }): PolygonSet;
  /** Every corner mapped by `x' = a x + b y + xoff`, `y' = d x + e y + yoff`. */
  transformed(a: number, b: number, d: number, e: number, xoff?: number, yoff?: number): PolygonSet;
  /** The area, holes taken off. */
  readonly area: number;
  /** The length of every ring, holes included. */
  readonly perimeter: number;
  /** `[min x, min y, max x, max y]`, or null for the empty set. */
  readonly bounds: [number, number, number, number] | null;
  /** The centre of area `[x, y]`, or null for a set with no area. */
  readonly centroid: [number, number] | null;
  /** Where each point is: 1 inside, 0 on the outline, -1 outside. */
  locate(points: Iterable<Point2>): number[];
  /** Whether `point` is strictly inside (on the outline is not). */
  containsPoint(point: Point2): boolean;
  /** Whether `other` lies in this set (flush against the outline counts; an empty set is in nothing). */
  contains(other: PolygonSet): boolean;
  /** Whether the two share any point, outlines included. */
  intersects(other: PolygonSet): boolean;
  /** Whether the polyline lies in the set, some of it strictly inside. */
  containsPolyline(points: Iterable<Point2>): boolean;
  /** Whether the polyline meets the set anywhere, outline included. */
  intersectsPolyline(points: Iterable<Point2>): boolean;
  /** The least distance between the two sets (0 where they meet). */
  distance(other: PolygonSet): number;
  /** The least distance to the polyline (one point is a polyline too); 0 where they meet. */
  distanceToPolyline(points: Iterable<Point2>): number;
  /** The least distance to `point` (0 inside or on the set). */
  distanceToPoint(point: Point2): number;
  /** The least distance from the outline to `point`, inside or out. */
  boundaryDistance(point: Point2): number;
  /** Each polygon as a straight-sided `Profile` with its holes; `arcTolerance` (0 or omitted: straight sides) turns each run of 3+ sides on one circle within it into one exact arc. */
  toProfiles(arcTolerance?: number): Profile[];
  /** The parts of the polyline in the set, outline included, in the line's own order. */
  clipPolyline(points: Iterable<Point2>): number[][][];
}
/**
 * Every pair of `parts` -- or, with `others`, every part of `parts` against every part of
 * `others` -- that penetrates, touches or lies within `clearance` (0 by default) of the other,
 * as `Clash` rows, the solids as they stand, meshed at `tolerance` (0.05 by default). `allowed`
 * pairs never tested, flattened as `Collider`'s (`[a0, b0, a1, b1, ...]`; with `others` an index
 * in `parts` then one in `others`). Throws for an empty `others`, an `allowed` of odd length or
 * with an entry that is not a whole number from 0 to 4294967295 or out of range, a bad
 * `clearance` or `tolerance`, or a part that is not a closed solid.
 */
export function clash(parts: Iterable<Solid>, others?: Iterable<Solid> | null, clearance?: number, tolerance?: number | null, allowed?: ArrayLike<number>): Clash[];
/**
 * Every pair of `parts` -- or, with `others`, every part of `parts` against every part of
 * `others` -- that penetrates, touches or comes within `clearance` (0 by default) of the other
 * anywhere on a path, as `SweptClash` rows. Each part is its own group: pose `k` of `poses` is one
 * frame per part of `parts`, pose `k` of `otherPoses` one per part of `others` (the two go
 * together, and have as many poses). The motion, `resolution` and `maxSteps` are
 * `Collider.sweptClash`'s; `tolerance` the meshing tolerance (0.05 by default); `allowed` as
 * `clash`'s. Throws as `Collider.sweptClash` does, and for `others` without `otherPoses` (or the
 * other way round), pose counts that differ, a pose with the wrong number of frames, an empty
 * `others`, an `allowed` `clash` refuses, or a part that is not a closed solid.
 */
export function sweptClash(parts: Iterable<Solid>, poses: Iterable<Iterable<FrameLike>>, others?: Iterable<Solid> | null, otherPoses?: Iterable<Iterable<FrameLike>> | null, clearance?: number, tolerance?: number | null, resolution?: number, maxSteps?: number, allowed?: ArrayLike<number>): SweptClash[];
/**
 * One wall-thickness reading on a solid (`ThicknessGauge.thickness` / `.thicknessAt`, `thickness`).
 * `point` lies on face `face` of body `body` (the body's index in the gauge): at vertex `vertex` of
 * that body's measuring mesh (`ThicknessGauge.mesh`), or `vertex` null for a reading at a point.
 * `thickness` is the nearest-opposing-wall rule on the measuring mesh, to `opposite` on face
 * `oppositeFace` of body `oppositeBody`; `knife` marks a knife edge (thickness 0, `opposite` ==
 * `point`). `exactOpposite` is `opposite` moved onto its exact face where its foot lies within the
 * tolerance and inside the face's trims, `exactThickness` the distance to it. `sphere` is the
 * diameter of the largest ball tangent at `point` that holds none of the surfaces, null where none
 * under the maximum does (0 on a knife edge).
 */
export class Thickness {
  private constructor();
  body: number;
  vertex: number | null;
  face: number;
  point: number[];
  thickness: number;
  opposite: number[];
  oppositeBody: number;
  oppositeFace: number;
  knife: boolean;
  exactThickness: number;
  exactOpposite: number[];
  sphere: number | null;
}
/** A face's thickness, found: `thickness` the median of the face's vertex readings (or the reading at `at`), `min` and `max` their extremes, `uniform` whether `max - min` is within the gauge's tolerance. */
export class FaceThickness {
  private constructor();
  thickness: number;
  min: number;
  max: number;
  uniform: boolean;
}
/** A body's measuring mesh, copied out of the gauge: `positions` and `normals` (unit, outward) one `[x, y, z]` per vertex (a reading's `vertex` indexes them), `triangles` three vertex indices each, `faces` the B-rep face of each triangle. */
export class ThicknessMesh {
  private constructor();
  positions: number[][];
  normals: number[][];
  triangles: number[][];
  faces: number[];
}
/** One reading on a plain mesh (`meshThickness`): vertex `vertex` of mesh `mesh`, at `point`, reads `thickness` to `opposite` on triangle `oppositeTriangle` of mesh `oppositeMesh`. `knife`: a knife edge, thickness 0 and `opposite` == `point`. */
export class MeshThickness {
  private constructor();
  mesh: number;
  vertex: number;
  thickness: number;
  point: number[];
  opposite: number[];
  oppositeMesh: number;
  oppositeTriangle: number;
  knife: boolean;
}
/** The options of a face-thickness call: `at` a point whose foot on the face is measured (omitted or null: over the face's vertices), `maximum` the limit (positive and finite; no default). */
export interface ThicknessAtFaceOptions { at?: Point3 | null; maximum: number }
/**
 * Wall thickness (the nearest-opposing-wall rule) over `solids`, measured against each other: each
 * solid meshed once at `tolerance` -- absolute, in model units (0.01 by default) -- then asked as
 * often as needed. A reading's `body` is the solid's index in `solids`. The gauge keeps its own
 * reference to the bodies, so it answers on after the solids are closed. `close()` frees this
 * handle; so does leaving a `using` block or the garbage collector. Throws for a `tolerance` not
 * positive and finite.
 */
export class ThicknessGauge {
  constructor(solids: Iterable<Solid>, tolerance?: number | null);
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** How many bodies the gauge measures. */
  readonly bodyCount: number;
  /** The tolerance the gauge meshed its bodies at. */
  readonly tolerance: number;
  /** One reading per measuring-mesh vertex that has one within `maximum` (positive and finite), by body then vertex; vertices whose interior angle is under `sharpAngle` radians (0 by default) are knife edges. */
  thickness(maximum: number, sharpAngle?: number): Thickness[];
  /** The reading at `point`'s foot on face `face` of body `body` (its `vertex` null), or null where the foot lies off the face or the wall is thicker than `maximum`. */
  thicknessAt(body: number, face: number, point: Point3, maximum: number, sharpAngle?: number): Thickness | null;
  /** One thickness for face `face` of body `body`, at `at`'s foot or over the face's vertices; null where nothing is found. The `maximum` has no default. */
  thicknessAtFace(body: number, face: number, options: ThicknessAtFaceOptions): FaceThickness | null;
  /** Body `body`'s measuring mesh, copied out (it outlives the gauge). */
  mesh(body: number): ThicknessMesh;
}
/** `new ThicknessGauge(solids, tolerance).thickness(maximum, sharpAngle)` on a gauge used once and freed: every reading within `maximum` on the solids, measured against each other. */
export function thickness(solids: Iterable<Solid>, maximum: number, sharpAngle?: number, tolerance?: number | null): Thickness[];
/** A plain mesh for `meshThickness`: `{ positions, triangles }` or a `[positions, triangles]` pair, `[x, y, z]` points and triples of indices into its own points. */
export type ThicknessMeshInput = { positions: Iterable<ArrayLike<number>>; triangles: Iterable<ArrayLike<number>> } | [Iterable<ArrayLike<number>>, Iterable<ArrayLike<number>>];
/** The nearest-opposing-wall rule on plain meshes measured against each other: one reading per vertex that has one within `maximum`, by mesh then vertex. `sharpAngle` as for `ThicknessGauge.thickness`. */
export function meshThickness(meshes: Iterable<ThicknessMeshInput>, maximum: number, sharpAngle?: number): MeshThickness[];
/** One side of one face bounding a region: `sense` +1 where the region is the side the face's normal points to, -1 the other. */
export interface FaceSide { readonly face: number; readonly sense: 1 | -1 }
/**
 * One region of space a solid's faces bound (`Solid.regions`): its `index` (0 the infinite region,
 * whose `finite` is false), the `box` round its faces, its `sides` ascending by face then sense,
 * and its `shells` -- 1, plus one per void inside it. A plain frozen object.
 */
export interface Region {
  readonly index: number;
  readonly finite: boolean;
  readonly box: Box;
  readonly sides: readonly FaceSide[];
  readonly shells: number;
}
/** An interpolator's mode, by Python's names; `'linear'` is the default. */
export type InterpolatorMode = 'nearest' | 'linear' | 'cosine' | 'cubic' | 'catmull_rom';
/**
 * A list of samples read at a fractional index, as Rhino's `Interpolator`: `t = 2.5` is halfway
 * between samples 2 and 3. Samples are numbers (answered as numbers) or equal-length arrays of
 * numbers (answered as arrays). An open list clamps `t` to its ends; a `cyclic` one wraps it.
 * It never changes once made; `close()` frees it, so does leaving a `using` block or the garbage collector.
 */
/** What `Morph.mesh` returns: the morphed vertices and the triangles over them. */
export interface MorphedMesh {
  positions: number[][];
  triangles: number[][];
}

/**
 * A space morph, as Rhino's `Rhino.Geometry.Morphs`: a map of space applied to points, a triangle
 * mesh, a `NurbsCurve`, a `NurbsSurface` or a `Solid`. Points and mesh vertices map exactly; a
 * curve, surface or solid is refitted within the tolerance, its `fitError` the deviation (0 where
 * the morph is affine over it and the result is exact). Immutable; `close()` frees it.
 */
export class Morph {
  private constructor();
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** Space turned about `start -> end` by 0 at `start` and `angle` radians at `end`; `infinite` keeps turning past both ends. */
  static twist(start: Point3, end: Point3, angle: number, infinite?: boolean): Morph;
  /** The spine `start -> end` bent through `point` (`angle` 0) or toward it by `angle`, keeping its length. */
  static bend(start: Point3, end: Point3, point: Point3, angle?: number, straight?: boolean, symmetric?: boolean): Morph;
  /** Space across `start -> end` scaled from 1 to `endRadius / startRadius`; `flat` a one-way direction (null round). */
  static taper(start: Point3, end: Point3, startRadius: number, endRadius: number, flat?: Point3 | null, infinite?: boolean): Morph;
  /** The span `start -> end` stretched to `newLength`. */
  static stretch(start: Point3, end: Point3, newLength: number): Morph;
  /** Space along `source` carried to `target`. */
  static flow(source: NurbsCurve, target: NurbsCurve, preventStretching?: boolean): Morph;
  /** The neighbourhood of `plane` laid on `surface` at `(u, v)`. */
  static splop(plane: FrameLike, surface: NurbsSurface, u: number, v: number, scale?: number, angle?: number): Morph;
  /** Space near `source` carried to `target`. */
  static sporph(source: NurbsSurface, target: NurbsSurface): Morph;
  /** A whirlpool about `plane`'s normal: `angle` within `radius0`, none from `radius1`. */
  static maelstrom(plane: FrameLike, radius0: number, radius1: number, angle: number): Morph;
  /** A copy with `tolerance` (null or 0 automatic), `quickPreview` and `preserveStructure`. */
  withOptions(tolerance?: number | null, quickPreview?: boolean, preserveStructure?: boolean): Morph;
  readonly kind: 'twist' | 'bend' | 'taper' | 'stretch' | 'flow' | 'splop' | 'sporph' | 'maelstrom';
  point(p: Point3): number[];
  points(points: Iterable<Point3>): number[][];
  mesh(positions: Iterable<Point3>, triangles: Iterable<ArrayLike<number>>): MorphedMesh;
  curve(curve: NurbsCurve): NurbsCurve;
  surface(surface: NurbsSurface): NurbsSurface;
  solid(solid: Solid): Solid;
}

export class Interpolator {
  constructor(samples: Iterable<number> | Iterable<ArrayLike<number>>, cyclic?: boolean);
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** How many samples. */
  readonly count: number;
  /** How many numbers per sample: 1 answers numbers, more answers arrays. */
  readonly dimension: number;
  /** Whether `t` wraps round the list (else it is clamped to the ends). */
  readonly cyclic: boolean;
  /** The value at the fractional index `t` by `mode` (`'linear'` by default): a number at dimension 1, an array otherwise. */
  at(t: number, mode?: InterpolatorMode): number | number[];
  /** The values at every `t` of `ts` by `mode`, as `at` reads each, in one call. */
  sample(ts: Iterable<number>, mode?: InterpolatorMode): (number | number[])[];
  nearest(t: number): number | number[];
  linear(t: number): number | number[];
  cosine(t: number): number | number[];
  cubic(t: number): number | number[];
  catmullRom(t: number): number | number[];
}
/**
 * An `Expression` refused: the library's words and the place in the text it is about, as
 * character (Unicode scalar) indices; both null where the error has no place.
 */
export class ExpressionError extends BuildError {
  constructor(message: string, start?: number | null, end?: number | null);
  readonly start: number | null;
  readonly end: number | null;
  /** `[start, end]`, or null where the error has no place. */
  readonly span: [number, number] | null;
}
/**
 * A text in the kernel's expression language, parsed once with lengths in `unit` (`'mm'` by
 * default) and evaluated against many environments; values come back as JSON text.
 */
export class Expression {
  constructor(text: string, unit?: string);
  static parse(text: string, unit?: string): Expression;
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** The value against `env` (JSON text of an object, an object, or nothing) as JSON text. */
  evaluate(env?: string | Record<string, unknown> | null): string;
  /** The names the expression reads, each once, in the order the text first reads them. */
  names(): string[];
}
/** A body of an evaluated part (`evaluatePart`): its name and its solids, each the caller's own to close. */
export class PartBody {
  constructor(name: string, solids: Solid[]);
  readonly name: string;
  readonly solids: Solid[];
}
/**
 * A part document evaluated (`evaluatePart`): its bodies, in the part's order, and the evaluation
 * as JSON text (`{"bodies", "connectors", "joints", "params", "meta", "errors"}`).
 */
export class PartEvaluation {
  constructor(bodies: PartBody[], json: string);
  readonly bodies: PartBody[];
  readonly json: string;
}
/**
 * Part document `text` evaluated as a part in one call: under `configuration` (null: the active
 * one), with `params` (an object or its JSON text, as a `component.instance`'s) laid over its own,
 * reading back the params `read` names. Throws `BuildError` (`part_evaluate: ...`).
 */
export function evaluatePart(text: string, configuration?: string | null, params?: string | Record<string, unknown> | null, read?: Iterable<string> | null): PartEvaluation;
/** A curve's length mass properties (`NurbsCurve.mass`), per unit length density, each figure beside its error. */
export interface LengthMass {
  readonly length: number;
  readonly lengthError: number;
  readonly centroid: number[];
  readonly centroidError: number;
  /** About the centroid, 3x3 rows, the products negated. */
  readonly inertia: number[][];
  readonly inertiaError: number;
  /** Ascending. */
  readonly principalMoments: number[];
  /** Row `i` the unit axis of moment `i`, right-handed. */
  readonly principalAxes: number[][];
  /** The radii of gyration about the principal axes. */
  readonly radii: number[];
  readonly accuracyMet: boolean;
  readonly fromPolyline: boolean;
}
/** A face set's mass properties as a thin shell of unit areal density (`Solid.facesMass`), each figure beside its error: `LengthMass`'s with the area for the length and no `fromPolyline`. */
export interface AreaMass {
  readonly area: number;
  readonly areaError: number;
  readonly centroid: number[];
  readonly centroidError: number;
  /** About the centroid, 3x3 rows, the products negated. */
  readonly inertia: number[][];
  readonly inertiaError: number;
  /** Ascending. */
  readonly principalMoments: number[];
  /** Row `i` the unit axis of moment `i`, right-handed. */
  readonly principalAxes: number[][];
  /** The radii of gyration about the principal axes. */
  readonly radii: number[];
  readonly accuracyMet: boolean;
}
/** One curve of a solid's section or contours (`Solid.sectionCurves`, `Solid.contourCurves`). Frozen. */
export class SectionCurve {
  private constructor();
  readonly curve: NurbsCurve;
  /** The contour plane it lies in; 0 for a single section. */
  readonly plane: number;
  /** It comes back to its start. */
  readonly closed: boolean;
  /** Every piece of it was an exact curve. */
  readonly exact: boolean;
  /** Its fit error; 0 where exact. */
  readonly error: number;
}
/** `TriangleMesh.silhouette`'s options. */
export interface SilhouetteOptions {
  /** Include an open mesh's rim edges; true by default. */
  boundary?: boolean;
  /** Project every point onto this plane (`[point, normal]` or six numbers) along the view; null (the default) none. */
  plane?: [Point3, Point3] | ArrayLike<number> | null;
}
/** One chain of `TriangleMesh.silhouette`: the degree-1 `curve` through its `points`, `closed` where the first point is repeated last. Frozen. */
export class Silhouette {
  private constructor();
  readonly curve: NurbsCurve;
  readonly points: readonly number[][];
  readonly closed: boolean;
}
/** One curve of `Solid.isoclines`. Frozen. */
export class Isocline {
  private constructor();
  readonly curve: NurbsCurve;
  /** The face it lies on. */
  readonly face: number;
  /** It comes back to its start. */
  readonly closed: boolean;
  /** It is the surface's exact answer (a circle or line on a sphere, cylinder or cone). */
  readonly exact: boolean;
  /** Its fit error; 0 where exact. */
  readonly error: number;
}
/** One face's exact area (`Solid.faceArea`) beside an estimate of its error. Frozen. */
export class FaceArea {
  private constructor();
  readonly area: number;
  /** An estimate of how far `area` is from the true area. */
  readonly areaError: number;
  /** The error came under the accuracy asked for. */
  readonly accuracyMet: boolean;
  /** The face had no exact surface form and its mesh was measured. */
  readonly fromMesh: boolean;
}
/** One stretch of `CompositeCurve.projected`. Frozen. */
export class ProjectedCurve {
  private constructor();
  /** The curve (owned); its `fitError` is `error`. */
  readonly curve: NurbsCurve;
  /** The face it lies on. */
  readonly face: number;
  /** It comes back to its start. */
  readonly closed: boolean;
  /** It is the wire's exact image (onto a plane). */
  readonly exact: boolean;
  /** How far a fitted one stands off the exact image; 0 where exact. */
  readonly error: number;
}
/** The nearest point of a `CompositeCurve` (`CompositeCurve.closestPoint`). Frozen. */
export class CompositeFoot {
  private constructor();
  /** The chain's parameter there. */
  readonly t: number;
  readonly point: number[];
  readonly distance: number;
  /** The piece it lies on. */
  readonly piece: number;
}
/** `CompositeCurve.projected`'s options: `along` (cylindrical) or `eye` (conical), else along the faces' normals within `maxDistance`. */
export interface ProjectionOptions {
  /** The faces to project onto; null or absent: every face. */
  faces?: Iterable<number> | null;
  along?: Point3 | null;
  eye?: Point3 | null;
  maxDistance?: number | null;
  tolerance?: number | null;
}
/**
 * A chain of curves walked as one curve (OpenCascade's `BRepAdaptor_CompCurve`, Fusion's `Path`):
 * piece `i` occupies `[start_i, start_i + its own span]` of one parameter starting at 0. Immutable.
 */
export class CompositeCurve {
  /** `curves` laid end to end, in whatever order and direction makes their ends meet within `tolerance` (null: their effective tolerance). */
  constructor(curves: Iterable<NurbsCurve>, tolerance?: number | null);
  /** Edges `edges` of `solid` laid end to end into one chain, each edge's exact curve over its range. */
  static fromEdges(solid: Solid, edges: Iterable<Edge | number>, tolerance?: number | null): CompositeCurve;
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** How many pieces. */
  readonly count: number;
  /** The pieces in chain order, each running the way the chain does (owned). */
  readonly pieces: NurbsCurve[];
  /** The range piece `i` occupies in the chain's parameter. */
  pieceRange(i: number): [number, number];
  /** `[0, total]`. */
  readonly domain: [number, number];
  /** The chain's end comes back to its start. */
  readonly isClosed: boolean;
  /** The point at the chain's parameter `t` (clamped to the domain). */
  point(t: number): number[];
  /** `[C, C', C'', ...]` at `t` up to `order` (at most 8). */
  derivatives(t: number, order?: number): number[][];
  /** The chain's length, to the relative `accuracy` (0: the default). */
  length(accuracy?: number): Length;
  /** The nearest point of the chain to `p`. */
  closestPoint(p: Point3): CompositeFoot;
  /** The chain joined into one curve (C0 at the joints, exact). */
  toNurbs(): NurbsCurve;
  /** The chain projected onto faces of `solid`: along a direction, from an eye, or along the faces' normals. */
  projected(solid: Solid, options?: ProjectionOptions): ProjectedCurve[];
}
/** A curve's bending at a parameter (`NurbsCurve.curvature`). Frozen. */
export class Curvature {
  private constructor();
  /** 1 / radius. */
  readonly kappa: number;
  readonly tangent: number[];
  /** The unit normal toward the centre; zero on a straight piece. */
  readonly normal: number[];
  /** `tangent x normal`; zero on a straight piece. */
  readonly binormal: number[];
  /** The centre of the osculating circle; null on a straight piece. */
  readonly centre: number[] | null;
}
/** A side of a sheet's face: a boundary isocurve of its NURBS surface. */
export type SheetSide = 'u0' | 'u1' | 'v0' | 'v1';
export type SweepFrame = 'rmf' | 'fixed';
/** A law along a sweep, `s` the fraction of the rail's length. */
export type SweepLaw =
  | { law: 'constant'; value: number }
  | { law: 'linear' | 's'; start: number; end: number }
  | { law: 'interpolated'; values: Iterable<[number, number]>; smooth?: boolean };
/** `Solid.sweepAlong`'s trihedron. */
export type SweepAlongFrame = 'corrected_frenet' | 'frenet' | 'fixed' | 'binormal' | 'spine' | 'guide';
/** `Solid.pipeAlong`'s options (every field optional). */
export interface PipeAlongOptions {
  section?: 'circle' | 'square' | 'triangle';
  caps?: 'flat' | 'none';
  frame?: Exclude<SweepAlongFrame, 'spine' | 'guide'>;
  up?: Point3 | null;
  /** Radians by the rail's end, or a law. */
  twist?: number | SweepLaw | null;
  /** The end's scale, or a law. */
  scale?: number | SweepLaw | null;
  /** Radians the rim leans out (instead of `scale`). */
  taper?: number | null;
}
/** `Solid.varsweep`'s options (every field optional). */
export interface VarsweepOptions {
  frame?: 'corrected_frenet' | 'frenet' | 'fixed' | 'binormal';
  up?: Point3 | null;
  xAxis?: Point3 | null;
  /** Sketch point ids, one per guide. */
  guidePoints?: string[] | null;
  /** 2 to 2048. */
  stations?: number | null;
  solid?: boolean | null;
}
/** `Solid.sweepAlong`'s options (every field optional). */
export interface SweepAlongOptions {
  frame?: SweepAlongFrame;
  up?: Point3 | null;
  curvilinear?: boolean | null;
  guideScaling?: 'none' | 'scale' | 'stretch' | null;
  twist?: number | SweepLaw | null;
  scale?: number | SweepLaw | null;
  taper?: number | null;
  blend?: 'linear' | 'smooth';
  solid?: boolean | null;
}
/** A loft end: `'free'`, `'normal'`, or a condition with its figures. */
export type LoftEnd = 'free' | 'normal' | {
  condition: 'free' | 'normal' | 'direction' | 'point';
  weight?: number;
  direction?: Point3;
  point?: Point3;
  tangent?: boolean;
  axis?: Point3;
};
/** `Solid.loftAlong`'s options (every field optional). */
export interface LoftAlongOptions {
  /** 1..7, default 3. */
  degree?: number;
  closed?: boolean;
  start?: LoftEnd;
  end?: LoftEnd;
  solid?: boolean | null;
}
export type TrimKeep = 'outside' | 'inside' | 'left' | 'right';
/** Which side of a trimming sheet's faces a sheet trim keeps: in front (where their normals point) or behind. */
export type SheetTrimKeep = 'front' | 'back';
/** One side of an N-sided patch's hole: a curve (met at G0), `[sheet, side, level?]` or an object. */
export type PatchBoundary = NurbsCurve | [Solid, SheetSide] | [Solid, SheetSide, number]
  | { sheet: Solid; side: SheetSide; level?: number; face?: number; range?: [number, number] };
/** How well two faces meet along their sides (`Solid.continuity`). Frozen. */
export class Continuity {
  private constructor();
  readonly gap: number;
  readonly gapAt: number[];
  readonly angle: number;
  readonly angleAt: number[];
  readonly curvature: number;
  readonly curvatureAt: number[];
  readonly samples: number;
}
/** How smoothly a curve runs through its own knots (`NurbsCurve.knotContinuity`). Frozen. */
export class KnotContinuity {
  private constructor();
  readonly angle: number;
  readonly angleParameter: number;
  readonly angleAt: number[];
  readonly curvature: number;
  readonly curvatureParameter: number;
  readonly curvatureAt: number[];
}
/** A fair's span free of inflections: off (null/false), the whole curve (true), or `[from, to]` with null an open end. */
export type NoInflection = boolean | null | [number | null, number | null];
/** What `Solid.faired` keeps of each side: one level for all four, per side by name, or a 4-array `[u0, u1, v0, v1]`; null free to move, 0 position, 1 tangent plane, 2 curvature. */
export type SheetKeep = number | null | Partial<Record<SheetSide, number | null>> | [number | null, number | null, number | null, number | null];
/** Where a face's curvatures change sign (`Solid.curvatureTurns`). Frozen. */
export class CurvatureTurns {
  private constructor();
  readonly gaussianPositive: number;
  readonly gaussianNegative: number;
  /** The points between opposite Gaussian signs: `tangent` the face's unit normal, `parameter` its `u`. */
  readonly gaussianTurns: At[];
  readonly meanPositive: number;
  readonly meanNegative: number;
  /** The points between opposite mean-curvature signs. */
  readonly meanTurns: At[];
  readonly samples: number;
}
/** The worst kink of the highlight lines crossing an edge (`Solid.highlightKink`): `angle` in radians, where, and the light tube that shows it. Frozen. */
export class HighlightKink {
  private constructor();
  readonly angle: number;
  readonly at: number[];
  readonly lightPoint: number[];
  readonly lightDirection: number[];
  readonly samples: number;
}
/** A point of a face and the draft angle there (`Solid.draftAngleAt`): `uv` null where there are none, `angle` in radians. Frozen. */
export class DraftPoint {
  private constructor();
  readonly point: number[];
  readonly uv: number[] | null;
  readonly normal: number[];
  readonly angle: number;
}
/** What a face's draft is (`FaceDraft.kind`). */
export type DraftKind = 'positive' | 'negative' | 'vertical' | 'mixed' | 'undercut';
/** One face's draft over a body (`Solid.draftAnalysis`): angles in radians, areas the measuring mesh's. Frozen. */
/** `Solid.evolved`'s corner joins: mitred, or rounded where the offset pulls corners apart. */
export type EvolvedJoin = 'sharp' | 'round';
/** One branch of `Profile.medialAxis`: its points end to end with their radii, a cubic spline through them and its error; `closed` for a branch closing on itself. Frozen. */
export class MedialBranch {
  private constructor();
  readonly points: readonly (readonly [number, number])[];
  readonly radii: readonly number[];
  readonly curve: Profile;
  readonly error: number;
  readonly closed: boolean;
}
export class FaceDraft {
  private constructor();
  readonly face: number;
  readonly min: number;
  readonly max: number;
  readonly area: number;
  readonly positive: number;
  readonly negative: number;
  readonly vertical: number;
  readonly undercut: number;
  readonly kind: DraftKind;
}
/** A sheet-metal bend relief (`SheetRule.relief`). */
export type SheetRelief = 'none' | 'rectangular' | 'round' | 'tear';
/** A sheet-metal corner relief (`SheetRule.corner`). */
export type SheetCorner = 'none' | 'square' | 'round' | 'tear';
/** A hem's kind (`Solid.sheetHem`). */
export type HemKind = 'flat' | 'open' | 'rolled' | 'teardrop' | 'rope' | 'double';
/** What a jog's offset measures (`Solid.sheetJog`): face to face, the clear gap, outside to outside. */
export type JogDimension = 'faces' | 'inside' | 'overall';
/** How closed corners meet (`Solid.sheetCloseCorners`). */
export type SheetClosure = 'butt' | 'overlap' | 'underlap';
/** How a flat's convex corners are broken (`FlatPattern.trim`). */
export type CornerBreak = 'none' | 'fillet' | 'chamfer';
/** A formed feature's kind: `Solid.sheetForm`'s five tools, then `Solid.sheetGusset`'s and `Solid.sheetPunch`'s forms. */
export type FormKind = 'louvre' | 'dimple' | 'emboss' | 'lance' | 'rib' | 'gusset' | 'punch';
/** The formed features' kinds, in their C codes' order (`Solid.sheetForm` takes the first five). */
export const FORM_KINDS: readonly ['louvre', 'dimple', 'emboss', 'lance', 'rib', 'gusset', 'punch'];
/** `Solid.filletRule`'s rule: the convex and concave edges, the concave ones only, the convex ones only. */
export type EdgeRule = 'all' | 'concave' | 'convex';

/** `SheetRule`'s options, every size 0 for the one from the thickness. */
export interface SheetRuleOptions {
  /** The bends' inner radius; null (the default) the thickness, 0 a hundredth of it. */
  bendRadius?: number | null;
  /** The neutral layer `K T` past the inner face, in [0, 1]; 0.44 by default. */
  kFactor?: number;
  relief?: SheetRelief;
  reliefWidth?: number;
  reliefDepth?: number;
  corner?: SheetCorner;
  cornerSize?: number;
  miterGap?: number;
  /** Where set, `Solid.flatPattern` lays each bend at the table's value instead of `kFactor`; null by default. */
  bendTable?: BendTable | null;
}
/** A bend table's and a bend override's kind. */
export type BendKind = 'allowance' | 'deduction' | 'k_factor';
/** The bend kinds, in their C codes' order. */
export const BEND_KINDS: readonly ['allowance', 'deduction', 'k_factor'];
/** One bend's own value for `Solid.flatPattern`: `face` either of the bend's faces (`BendInfo.aFace`/`bFace`). */
export type BendOverride = readonly [face: number, kind: BendKind, value: number];
/** A bend table (CSV or JSON text): a bend's allowance, deduction or K-factor by thickness, inner radius and angle; throws `bend_table_kind: ...` for text that does not read. Frozen. */
export class BendTable {
  constructor(text: string);
  readonly text: string;
  readonly kind: BendKind;
  /** A table of `kind` from `[thickness, radius, angle (radians), value]` rows. */
  static fromRows(kind: BendKind, rows: Iterable<readonly [number, number, number, number]>): BendTable;
  /** `[allowance, deduction, kFactor]` for a bend turned `angle` (radians) at inner `radius` in sheet `thickness` thick; throws `bend_table_lookup: ...` past the table. */
  lookup(thickness: number, radius: number, angle: number): [number, number, number];
}
/** A material's gauge table: a built-in material (`'steel'`, `'stainless'`, `'aluminium'`) or CSV/JSON text; throws `gauge_count: ...` for one that does not read. Frozen. */
export class GaugeTable {
  constructor(table: string);
  readonly table: string;
  /** The gauges, in the table's order. */
  readonly names: readonly string[];
  /** The rule for gauge `gauge` (`'16'`, `'16ga'`, `'16 gauge'`), then `changes`; throws `gauge_rule: ...`. */
  rule(gauge: string, changes?: SheetRuleOptions): SheetRule;
}
/** How a sheet-metal part is made: its `thickness`, bends and reliefs. Frozen. */
export class SheetRule {
  constructor(thickness: number, options?: SheetRuleOptions);
  /** The rule for gauge `gauge` of `table` (`GaugeTable(table).rule(gauge, changes)`); throws `gauge_count: ...` / `gauge_rule: ...`. */
  static gauge(table: string, gauge: string, changes?: SheetRuleOptions): SheetRule;
  readonly bendTable: BendTable | null;
  readonly thickness: number;
  readonly bendRadius: number | null;
  readonly kFactor: number;
  readonly relief: SheetRelief;
  readonly reliefWidth: number;
  readonly reliefDepth: number;
  readonly corner: SheetCorner;
  readonly cornerSize: number;
  readonly miterGap: number;
}
/** One bend of a sheet body (`Solid.sheetInfo`): `angle` signed, > 0 up from the fixed side; `axis` a point and a unit direction; `line` two points on the mid-thickness surface. Frozen. */
export class BendInfo {
  private constructor();
  readonly aFace: number;
  readonly bFace: number;
  readonly radius: number;
  readonly angle: number;
  readonly axis: [number[], number[]];
  readonly line: [number[], number[]];
}
/** A body read as sheet metal (`Solid.sheetInfo`). Frozen. */
export class SheetInfo {
  private constructor();
  readonly thickness: number;
  readonly fixedFace: number;
  readonly bends: readonly BendInfo[];
}
/** One bend zone of a flat pattern, in the flat's own plane: each line two `[x, y]` points. Frozen. */
export class FlatBend {
  private constructor();
  readonly centre: [number[], number[]];
  readonly start: [number[], number[]];
  readonly end: [number[], number[]];
  readonly angle: number;
  readonly radius: number;
  readonly kFactor: number;
  readonly up: boolean;
  readonly allowance: number;
  readonly deduction: number;
}
/** A formed feature of a flat pattern: its `kind`, `centre` and footprint `outline` (a closed ring of `[x, y]` points) in the flat's plane; `lanced` where the press cuts the sheet. Frozen. */
export class FlatForm {
  private constructor();
  readonly kind: FormKind;
  readonly centre: [number, number];
  readonly outline: [number, number][];
  readonly lanced: boolean;
}
/** A bend to fold (`Solid.foldFlat`): its `line` across the flat, the signed `angle` (> 0 up), inner `radius` and `kFactor`. Frozen. */
export class Bend {
  constructor(line: [Point2, Point2], angle: number, radius: number, kFactor: number);
  readonly line: [number[], number[]];
  readonly angle: number;
  readonly radius: number;
  readonly kFactor: number;
}
/** A sheet body laid flat (`Solid.flatPattern`). `close()` frees its handle; so does leaving a `using` block or the garbage collector. */
export class FlatPattern {
  private constructor();
  /** Twelve numbers: origin, x, y, z; the sheet lies below its plane. */
  readonly frame: number[];
  readonly bends: FlatBend[];
  readonly foldBends: Bend[];
  /** The formed features' footprints. */
  readonly forms: FlatForm[];
  /** The flat body, a new solid. */
  readonly body: Solid;
  /** The flat's outline in the frame's plane, a new profile. */
  readonly profile: Profile;
  /** The flat trimmed for the blank, a new flat pattern: corner reliefs where two bend zones end, convex corners broken; throws `flat_pattern_trim: ...`. */
  trim(relief?: SheetCorner, reliefSize?: number, cornerBreak?: CornerBreak, breakSize?: number, tolerance?: number | null): FlatPattern;
  /** The flat blank with formed features left standing, a new solid: `forms` indices into `forms` (null: every form but the gussets); throws `flat_pattern_formed_body: ...`. */
  formedBody(forms?: Iterable<number> | null, tolerance?: number | null): Solid;
  /** The flat pattern alone as DXF R2000 text in `units`. */
  dxf(units?: keyof typeof PAGE_UNITS, extents?: boolean, table?: boolean, labels?: boolean, notes?: boolean, dimensions?: boolean,
    folded?: boolean): string;
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
}
/** Faces of a solid laid flat (`Solid.unroll`), read at once: `points` null where a point is on no face laid flat, `cuts` pairs of source faces. */
export class Unrolled {
  private constructor();
  readonly sheet: Solid;
  readonly faces: number[];
  readonly curves: NurbsCurve[][];
  readonly points: (number[] | null)[];
  readonly notDevelopable: number[];
  readonly cuts: [number, number][];
}
/** How `Solid.squish` may deform, read from the flat pattern to the shape: stretch is flat lengths shorter than their 3D lengths, compress longer; `_only` holds it in every triangle. */
export type SquishDeformation = 'free' | 'stretch_mostly' | 'stretch_only' | 'compress_mostly' | 'compress_only';
/** One squished face's distortion: flat over 3D area per mesh triangle and length per mesh edge, each min, max and mean. */
export interface SquishDistortion {
  readonly areaMin: number;
  readonly areaMax: number;
  readonly areaMean: number;
  readonly lengthMin: number;
  readonly lengthMax: number;
  readonly lengthMean: number;
}
/** Faces of a solid squished flat (`Solid.squish`), read at once: `distortion` a record a sheet face, `exact` the source faces laid exactly, `points` null where a point is on no squished face. */
export class Squished {
  private constructor();
  readonly sheet: Solid;
  readonly faces: number[];
  readonly distortion: SquishDistortion[];
  readonly exact: number[];
  readonly curves: NurbsCurve[][];
  readonly points: (number[] | null)[];
}
/** A section kind (`Profile.sectionCustom`, `Section.kind`), in `CADACLYSM_BLACKSMITH_SECTION_*` code order. */
export type SectionKind = 'square_tube' | 'rect_tube' | 'round_tube' | 'angle' | 'channel' | 'i_beam';
/** The profile's point laid on a weldment member's line (`Weldment.add`). */
export type WeldAnchor = 'origin' | 'centre' | 'bottom_left' | 'bottom' | 'bottom_right' | 'left' | 'right' | 'top_left' | 'top' | 'top_right' | 'centroid';
/** How two members of one weldment group meeting end to end are trimmed (`Weldment.add`). */
export type WeldCorner = 'miter' | 'butt' | 'square';
/** How a joint is trimmed (`Weldment.trim`). */
export type WeldTrim = 'miter' | 'butt' | 'trim_to_member' | 'square';
/** `Profile.sectionCustom`'s kinds, in their C code order. */
export const SECTION_KINDS: readonly SectionKind[];
/** `Weldment.add`'s anchors by name: their C codes. */
export const WELD_ANCHORS: Readonly<Record<WeldAnchor, number>>;
/** `Weldment.add`'s group corners by name: their C codes. */
export const WELD_CORNERS: Readonly<Record<WeldCorner, number>>;
/** `Weldment.trim`'s joint trims by name: their C codes. */
export const WELD_TRIMS: Readonly<Record<WeldTrim, number>>;
/** One row of the section table (`section`): depth `h`, width `b`, wall or web `t`, flange `tf`, root radius `r1`, toe or outer radius `r2`. Frozen. */
export class Section {
  private constructor();
  readonly designation: string;
  readonly kind: SectionKind;
  readonly h: number;
  readonly b: number;
  readonly t: number;
  readonly tf: number;
  readonly r1: number;
  readonly r2: number;
}
/** The section table's designations, in table order (`SHS`, `RHS`, `CHS`, `L`, `UPE`, `IPE`). */
export function sectionNames(): string[];
/** The table's section `designation` (matched ignoring case and spaces) as its dimensions; throws `section_dimensions: ...` for a name not in the table. */
export function section(designation: string): Section;
/** One structure member (`Weldment.members`): its line, `frame` (twelve numbers, z along the member), stock `length`, end cut `angles` (radians from square), `group` and the member each end stops on (`restsOn`, null for none). Frozen. */
export class Member {
  private constructor();
  readonly start: number[];
  readonly end: number[];
  readonly frame: number[];
  readonly length: number;
  readonly angles: readonly [number, number];
  readonly group: number;
  readonly restsOn: readonly [number | null, number | null];
}
/** `Weldment.add`'s options. */
export interface WeldmentAddOptions {
  /** The profile's point laid on the line; `'centre'` by default. */
  anchor?: WeldAnchor;
  /** The profile moved by `[x, y]` after it is anchored, turned and mirrored. */
  offset?: Point2;
  /** Radians the profile is turned. */
  rotation?: number;
  /** Mirror the profile about its y axis. */
  mirror?: boolean;
  /** Where the profile's y points; null (the default) +Z. */
  up?: Point3 | null;
  /** How the group's members meeting end to end are trimmed; `'miter'` by default. */
  corner?: WeldCorner;
}
/** A weld bead and its length (`Weldment.weld`, `Solid.weldBead`). */
export interface WeldBead {
  readonly bead: Solid;
  readonly length: number;
}
/** A frame of structure members: profiles swept along lines in groups, their joints, end caps, gussets and joint welds. `close()` frees its handle. */
export class Weldment {
  /** `tolerance`: how near two line ends must be to meet (null: 1e-6 of the lines' extent). */
  constructor(tolerance?: number | null);
  /** A group of members, `profile` swept along each `[start, end]` line; returns the first new member's index; throws `weldment_add: ...`. */
  add(profile: Profile, lines: Iterable<[Point3, Point3] | Iterable<Point3>>, options?: WeldmentAddOptions): number;
  /** The joint where members `a` and `b` meet, cut as `kind` (`'butt'` by default); throws `weldment_trim: ...`. */
  trim(a: number, b: number, kind?: WeldTrim): this;
  /** How many members. */
  readonly count: number;
  /** Member `i`'s solid; throws `weldment_member: ...`. */
  member(i: number): Solid;
  /** Member `i`'s line, frame, length, end angles, group and rests. */
  info(i: number): Member;
  /** Every member's `info`, in order. */
  members(): Member[];
  /** Every member's solid, in order. */
  solids(): Solid[];
  /** A plate of `thickness` closing member `member`'s end `end` (0 start, 1 end), inset `offset`, inside the bore if `inward`; throws `weldment_end_cap: ...`. */
  endCap(member: number, end: number, thickness: number, offset?: number, inward?: boolean): Solid;
  /** A triangular plate in the corner of members `a` and `b`, legs `legA` and `legB`, its inner corner chamfered `chamfer`, moved `offset` off their plane; throws `weldment_gusset: ...`. */
  gusset(a: number, b: number, legA: number, legB: number, thickness: number, chamfer?: number, offset?: number): Solid;
  /** The fillet weld of leg `size` all round member `b`'s end where it stops on member `a`; throws `weldment_weld: ...`. */
  weld(a: number, b: number, size: number): WeldBead;
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
}
/** One line of a cut list: the identical `bodies`, their `tag`, the stock `length`, the end cut `angles` (`[low, high]`, radians from square) and one body's `volume`. Frozen. */
export class CutGroup {
  private constructor();
  readonly bodies: readonly number[];
  readonly tag: string;
  readonly length: number;
  readonly angles: readonly [number, number];
  readonly volume: number;
}
/** Bodies grouped where they are the same body up to a rigid motion, and the list as CSV (`item,quantity,tag,length,angle1,angle2,volume,bodies`). Frozen. */
export class CutList {
  private constructor();
  readonly groups: readonly CutGroup[];
  readonly csv: string;
}
/** `solids` grouped into identical bodies (mirror images apart), `tags` one per solid (null: none); throws `cut_list: ...`. */
export function cutList(solids: Iterable<Solid>, tags?: Iterable<string> | null, tolerance?: number | null): CutList;
/** An exploded view step's kind (`Assembly.explodeStep`). */
export type ExplodeKind = 'translate' | 'rotate' | 'radial';
/** A joint `inferJoints` proposes: its `kind` (a name `Assembly.pair` takes), contact `frame` (twelve numbers), `score` in (0, 1], one-line `reason`, and the faces and edge-table edges of each solid it rests on (null: none). Frozen. */
export class JointCandidate {
  private constructor();
  readonly kind: string;
  readonly frame: readonly number[];
  readonly score: number;
  readonly reason: string;
  readonly faceA: number | null;
  readonly faceB: number | null;
  readonly edgeA: number | null;
  readonly edgeB: number | null;
}
/** A face or edge-table edge to keep `inferJoints`' candidates to: a face index, `['face', i]` or `['edge', i]`. */
export type JointPick = number | ['face' | 'edge', number];
/** `inferJoints`' options. */
export interface InferJointsOptions {
  /** Where `a` is placed (null: where it is). */
  frameA?: FrameLike | null;
  /** Where `b` is placed (null: where it is). */
  frameB?: FrameLike | null;
  /** Keep the candidates resting on this face or edge of `a`. */
  pickA?: JointPick | null;
  /** Keep the candidates resting on this face or edge of `b`. */
  pickB?: JointPick | null;
  /** null: the inputs' effective tolerance. */
  tolerance?: number | null;
}
/** The joints `a` and `b` suggest, best first (empty where nothing fits); throws `infer_joints: ...`. */
export function inferJoints(a: Solid, b: Solid, options?: InferJointsOptions): JointCandidate[];
/** A structure system corner's trim rule (`StructureSystem.setCorner`). */
export type StructureRule = 'open' | 'miter' | 'butt' | 'square' | 'end_cap';
/** Which of a member is at a corner. */
export type StructurePlace = 'start' | 'end' | 'through';
/** How a structure member's path was given. */
export type StructureSource = 'points' | 'planes' | 'edge' | 'sketch_line';
/** `StructureSystem.setCorner`'s rules by name: their C codes. */
export const STRUCTURE_RULES: Readonly<Record<StructureRule, number>>;
/** A corner member's places, in their C code order. */
export const STRUCTURE_PLACES: readonly StructurePlace[];
/** A member's sources, in their C code order. */
export const STRUCTURE_SOURCES: readonly StructureSource[];
/** A plane as `[point, normal]` or six numbers. */
export type PlaneLike = [Point3, Point3] | ArrayLike<number>;
/** How a structure member is laid (`StructureSystem.addPoints` and its siblings). */
export interface StructureMemberOptions {
  /** The profile's point laid on the line; `'centre'` by default. */
  anchor?: WeldAnchor;
  /** The profile moved by `[x, y]` after it is anchored, turned and mirrored. */
  offset?: Point2;
  /** Radians the profile is turned. */
  rotation?: number;
  /** Mirror the profile about its y axis. */
  mirror?: boolean;
  /** Where the profile's y points; null (the default) +Z. */
  up?: Point3 | null;
  /** The member's cut-list tag; null (the default) none. */
  tag?: string | null;
}
/** `StructureSystem.setCorner`'s options. */
export interface StructureCornerOptions {
  /** The member on top of a butt; null (the default) none. */
  top?: number | null;
  /** An end cap's plate thickness. */
  thickness?: number;
  /** An end cap's inset. */
  offset?: number;
  /** An end cap set into the bore. */
  inward?: boolean;
}
/** An end cap at a structure corner. */
export interface StructureCap {
  readonly thickness: number;
  readonly offset: number;
  readonly inward: boolean;
}
/** One row of a structure system's corner table: its `point`, its `members` as `[member, place]` pairs, its `rule`, the member on `top` of a butt (null otherwise) and an end cap's `cap` (null otherwise). Frozen. */
export class StructureCorner {
  private constructor();
  readonly point: readonly number[];
  readonly members: readonly (readonly [number, StructurePlace])[];
  readonly rule: StructureRule;
  readonly top: number | null;
  readonly cap: StructureCap | null;
}
/** A structure system: straight members laid four ways and a corner table of trim rules found where their ends meet; the bodies give a cut list. `close()` frees its handle. */
export class StructureSystem {
  /** `tolerance`: how near two member ends must be to meet (null: 1e-6 of the lines' extent). */
  constructor(tolerance?: number | null);
  /** A member from `start` to `end`; returns its index; throws `structure_add_points: ...`. */
  addPoints(profile: Profile, start: Point3, end: Point3, options?: StructureMemberOptions): number;
  /** A member where planes `a` and `b` meet, from plane `start` to plane `end`; throws `structure_add_planes: ...`. */
  addPlanes(profile: Profile, a: PlaneLike, b: PlaneLike, start: PlaneLike, end: PlaneLike, options?: StructureMemberOptions): number;
  /** A member along `solid`'s straight edge `edge`; throws `structure_add_edge: ...`. */
  addEdge(profile: Profile, solid: Solid, edge: Edge | number, options?: StructureMemberOptions): number;
  /** A member along `sketch`'s line entity `line`, the sketch laid in space by `frame`; throws `structure_add_sketch_line: ...`. */
  addSketchLine(profile: Profile, sketch: Sketch, line: number, frame: FrameLike, options?: StructureMemberOptions): number;
  /** How many members. */
  readonly count: number;
  /** Member `i`'s solid; throws `structure_member: ...`. */
  member(i: number): Solid;
  /** Member `i`'s line, frame, length, end angles, group (its own index) and rests. */
  info(i: number): Member;
  /** Every member's `info`, in order. */
  members(): Member[];
  /** Member `i`'s cut-list tag (`''` for none). */
  tag(i: number): string;
  /** How member `i`'s path was given. */
  source(i: number): StructureSource;
  /** Corner `i`'s record. */
  corner(i: number): StructureCorner;
  /** The corner table, in order. */
  corners(): StructureCorner[];
  /** Corner `i`'s rule (rebuilds); throws `structure_set_corner: ...` for a rule that does not fit the corner. */
  setCorner(i: number, rule: StructureRule, options?: StructureCornerOptions): this;
  /** Every body: the members, then the end caps in corner order. */
  bodies(): Solid[];
  /** The bodies' cut list, members tagged with their tags and end caps `'end cap'`. */
  cutList(tolerance?: number | null): CutList;
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
}
/** One placed copy of a nesting: `transform` `[a, b, c, d, e, f]` takes the part's `(x, y)` to `(a x + b y + c, d x + e y + f)` on its sheet. Frozen. */
export class NestPlacement {
  private constructor();
  readonly part: number;
  readonly copy: number;
  readonly sheet: number;
  readonly angle: number;
  readonly transform: readonly number[];
}
/** A nesting's answer: placements in placing order, the unplaced `[part, copy]` pairs, the sheets used and their utilisation. Frozen. */
export class Nest {
  private constructor();
  readonly placements: readonly NestPlacement[];
  readonly unplaced: readonly (readonly [number, number])[];
  readonly sheets: number;
  readonly sheetUtilisation: readonly number[];
  readonly utilisation: number;
}
/** `nest`'s options. */
export interface NestOptions {
  /** Copies of each profile; null (the default) one each. */
  quantities?: Iterable<number> | null;
  /** Higher placed first; null (the default) 0 each. */
  priorities?: Iterable<number> | null;
  /** At most this many sheets; 0 (the default) as many as needed. */
  maxSheets?: number;
  /** The least gap between parts. */
  spacing?: number;
  /** The least gap to the sheet's edges. */
  margin?: number;
  /** Equal turning steps; 4 (the default) every 90 degrees, 1 none. */
  rotations?: number;
  /** The grid cell; null (the default) the larger sheet side / 400. */
  resolution?: number | null;
  /** The chord tolerance for curved sides; null (the default) resolution / 10. */
  tolerance?: number | null;
}
/** 2D true-shape nesting of closed `profiles` (holes kept) onto `sheetWidth` x `sheetHeight` sheets; deterministic; throws `nest: ...`. */
export function nest(profiles: Iterable<Profile>, sheetWidth: number, sheetHeight: number, options?: NestOptions): Nest;
/** Where a point lies against a face. */
export type FaceRelation = 'inside' | 'boundary' | 'off';
/** How an edge's two faces meet. */
export type Convexity = 'smooth' | 'convex' | 'concave' | 'mixed' | 'open';
/** What `Solid.angleTo` reads: a face or an edge. */
export type AngleEntity = 'face' | 'edge';
/** Where a point lies against a face (`Solid.facePoint`, `Solid.faceInnerPoint`): the nearest point of the face, its uv, the distance and `where`. Frozen. */
export class FacePoint {
  private constructor();
  readonly point: number[];
  readonly uv: number[];
  readonly distance: number;
  readonly where: FaceRelation;
}
/** The nearest point of an edge's curve (`Solid.edgePoint`, `Solid.edgeInnerPoint`): the point, the curve's parameter `t`, the distance and `on`. Frozen. */
export class EdgePoint {
  private constructor();
  readonly point: number[];
  readonly t: number;
  readonly distance: number;
  readonly on: boolean;
}
/** How an edge's two faces meet (`Solid.edgeConvexity`): the kind, the smallest and largest signed turn (radians, negative concave) and where, the points asked. Frozen. */
export class EdgeConvexity {
  private constructor();
  readonly kind: Convexity;
  readonly angleMin: number;
  readonly angleMax: number;
  readonly atMin: number[];
  readonly atMax: number[];
  readonly samples: number;
}
/** The angle between two faces or edges (`Solid.angleTo`), a point on each and what they were read as. Frozen. */
export class Angle {
  private constructor();
  readonly angle: number;
  readonly atA: number[];
  readonly atB: number[];
  readonly kind: 'planes' | 'lines' | 'line_plane';
}
/** A face's smallest radius of curvature (`Solid.faceMinimumRadius`). Frozen. */
export class MinimumRadius {
  private constructor();
  readonly radius: number;
  readonly curvature: number;
  readonly at: number[];
  readonly uv: number[];
  readonly direction: number[];
  readonly samples: number;
}
/** A profile's area properties in its own plane (`Profile.areaProperties`): `secondMoments` `[Ixx, Iyy, Ixy]` about the centroid (`Ixy` not negated), principal moments ascending and their unit axes. Frozen. */
/** `Profile.offset`'s and `offsetOpen`'s corner styles. */
export type OffsetCorner = 'round' | 'sharp' | 'smooth' | 'chamfer';
/** `Profile.offsetOpen`'s end styles. */
export type OffsetEnd = 'none' | 'flat' | 'round';
/** `Profile.contains`' answers. */
export type ProfileContainment = 'inside' | 'outside' | 'on';
/** `Profile.relationship`'s answers. */
export type ProfileRelation = 'disjoint' | 'touching' | 'overlapping' | 'a_inside_b' | 'b_inside_a' | 'equal';
/** How far apart two profiles' outlines run (`Profile.deviation`): the largest distance between `maxA` (on the profile asked) and `maxB`, the smallest between `minA` and `minB`. Points are `[x, y]`. Frozen. */
export class Deviation {
  private constructor();
  readonly maxDistance: number;
  readonly maxA: [number, number];
  readonly maxB: [number, number];
  readonly minDistance: number;
  readonly minA: [number, number];
  readonly minB: [number, number];
}
/** A hatch as a value (Rhino's Hatch): boundary loops on a plane and the pattern that fills them. Immutable; `close()` frees it. */
export class Hatch {
  private constructor();
  /** How many hatch objects the `.3dm` file bytes hold; throws `hatch_count_3dm: ...`. */
  static count3dm(data: Uint8Array | ArrayLike<number>): number;
  /** Hatch object `index` (file order) of the `.3dm` file bytes; throws `hatch_read_3dm: ...`. */
  static read3dm(data: Uint8Array | ArrayLike<number>, index: number): Hatch;
  /** The names of the patterns in `.pat` text, in its order; throws `hatch_pat_names: ...`. */
  static patNames(pat: string): string[];
  readonly closed: boolean;
  close(): void;
  [Symbol.dispose](): void;
  /** The pattern's segments clipped to the boundary, in the world, each `[[x0, y0, z0], [x1, y1, z1]]`. */
  segments(): [number[], number[]][];
  /** The boundary loops as closed curves in the world, outer loops first (Rhino's Get3dCurves). */
  curves3d(): NurbsCurve[];
  /** Each pattern segment as a straight curve, then the boundary loops (Rhino's Explode). */
  explode(): NurbsCurve[];
  /** This hatch carried by `t`; throws `hatch_transform: ...` for a map that flattens the plane. */
  transform(t: Transform | MatrixLike): Hatch;
  /** The region's area properties in the hatch's plane; `accuracy` null is 1e-9 relative. */
  areaProperties(accuracy?: number | null): AreaProperties;
  /** The region as a profile in the hatch's plane; throws `hatch_profile: ...` for more than one outer loop. */
  profile(): Profile;
  /** The hatch's plane: twelve numbers, origin, x, y, z. */
  frame(): number[];
  /** The hatch's facts: `pattern`, `description`, `solid`, `angle`, `scale`, `base`, `loops`, `outer_loops`, `segments`, `lines`. */
  info(): HatchInfo;
  /** The pattern as `.pat` text, its numbers in their shortest exact form. */
  patternPat(): string;
}
/** `Hatch.info()`: the pattern's name and facts, the loop counts and the pattern's line families as defined. */
export interface HatchInfo {
  pattern: string; description: string; solid: boolean; angle: number; scale: number; base: number[];
  loops: number; outer_loops: number; segments: number;
  lines: { angle: number; base: number[]; offset: number[]; dashes: number[] }[];
}
export class AreaProperties {
  private constructor();
  readonly area: number;
  readonly areaError: number;
  readonly perimeter: number;
  readonly centroid: number[];
  readonly centroidError: number;
  readonly secondMoments: number[];
  readonly momentsError: number;
  readonly principalMoments: number[];
  readonly principalAxes: number[][];
  readonly accuracyMet: boolean;
}
/** `Profile.gearInvolute`'s options: radians for the angle, factors of the module for `addendum` and `dedendum`, lengths for the rest. */
export interface GearInvoluteOptions {
  pressureAngle?: number | null; shift?: number | null; addendum?: number | null; dedendum?: number | null;
  rootFillet?: number | null; backlash?: number | null; tolerance?: number | null;
}
/** `Profile.gearWheelCycloidal`'s options. */
export interface GearWheelCycloidalOptions {
  thickness?: number | null; addendum?: number | null; dedendum?: number | null; rootFillet?: number | null; tolerance?: number | null;
}
/** A cycloidal pinion's tip: a semicircle of half the leaf thickness, or the epicycloid truncated at `0.855 * module`. */
export type GearTip = 'round' | 'ogive';
/** `Profile.gearPinionCycloidal`'s options. */
export interface GearPinionCycloidalOptions {
  thickness?: number | null; tip?: GearTip; clearance?: number | null; rootFillet?: number | null; tolerance?: number | null;
}
/** A gear's profile and its report: `baseRadius` null for cycloidal gearing; `tipRadius` and `rootRadius` the largest and smallest radii on the profile; `thickness` the tooth (leaf) thickness on the pitch circle as an arc length; `undercut` (involute only) whether undercut would occur, not drawn. Frozen. */
export class GearProfile {
  private constructor();
  readonly profile: Profile;
  readonly pitchRadius: number;
  readonly baseRadius: number | null;
  readonly tipRadius: number;
  readonly rootRadius: number;
  readonly thickness: number;
  readonly undercut: boolean;
}
/** `gearCentreDistanceInvolute`'s options: the two shifts (0) and the pressure angle (20 degrees, radians). */
export interface GearCentreDistanceOptions { shiftFirst?: number | null; shiftSecond?: number | null; pressureAngle?: number | null }
/** The centre distance of two involute gears of `module` in mesh without backlash. Throws `BuildError` for a module not positive, fewer than 4 teeth, a pressure angle outside (0, pi/4) or shifts that leave no working angle. */
export function gearCentreDistanceInvolute(module: number, teethFirst: number, teethSecond: number, options?: GearCentreDistanceOptions): number;
/** A NACA 4- or 5-digit airfoil by its numbers, fractions of the chord: `series` 4 or 5, a 4-digit section's maximum `camber` at `position`, a 5-digit one's design `lift` coefficient, `position` and `reflex`. The leading edge is at the origin, the chord along +x, the upper surface toward +y; every curve runs from the upper trailing edge round the leading edge to the lower one. `closedTe` closes the trailing edge on `[chord, 0]`. Frozen. */
export class Naca {
  private constructor();
  readonly series: 4 | 5;
  readonly camber: number;
  readonly lift: number;
  readonly position: number;
  readonly thickness: number;
  readonly reflex: boolean;
  /** The airfoil a 4- or 5-digit code names ('0012', '2412', '23012'). Throws `BuildError` (`naca_parse: ...`). */
  static parse(code: string): Naca;
  /** A 4-digit section: maximum `camber` at `position`, `thickness` (fractions). */
  static four(camber: number, position: number, thickness: number): Naca;
  /** A 5-digit section: design `lift` coefficient, maximum camber at `position` (0.05 to 0.25 by 0.05), `thickness`, the camber line `reflex`ed or not. */
  static five(lift: number, position: number, thickness: number, reflex?: boolean): Naca;
  /** `count` (odd, 7 to 100 000) exact points `[x, y]` at `chord`, cosine-spaced on each surface, the leading edge `[0, 0]` the middle one. Throws `BuildError` (`naca_points: ...`). */
  points(chord: number, count?: number, closedTe?: boolean): [number, number][];
  /** The `controls` (8 to 200) control points of an open clamped cubic on uniform knots fitted to the airfoil, and its largest distance from it. Throws `BuildError` (`naca_spline: ...`). */
  spline(chord: number, controls?: number, closedTe?: boolean): { controls: [number, number][]; error: number };
  /** A closed profile: one cubic NURBS within `tolerance` (null: `1e-5 * chord`), a line closing an open trailing edge; and the largest distance found from the airfoil. Throws `BuildError` (`profile_naca: ...`). */
  profile(chord: number, closedTe?: boolean, tolerance?: number | null): { profile: Profile; error: number };
}
/** Where a `Settle` touches: the midpoint of the closest pair, the unit contact normal from the driver toward the follower, and each profile's touching `[loop, segment]` -- loop 0 the outer, 1.. the holes in order. Frozen. */
export class SettleContact {
  private constructor();
  readonly point: readonly [number, number];
  readonly normal: readonly [number, number];
  readonly driver: readonly [number, number];
  readonly follower: readonly [number, number];
}
/** Where the follower came to rest (`contactSettle`): its angle `value` (never penetrating), the `contact` (null stopped at the limit), whether it `recoiled` out of a starting penetration, and the gap evaluations spent (`steps`). Frozen. */
export class Settle {
  private constructor();
  readonly value: number;
  readonly contact: SettleContact | null;
  readonly recoiled: boolean;
  readonly steps: number;
}
/** `contactSettle`'s options: `limit` an absolute follower angle (one full turn from `previous` along `direction`), `tolerance` the gap allowed in contact (`1e-9` times the larger bounding-box diagonal of the two placed profiles). */
export interface ContactSettleOptions { limit?: number | null; tolerance?: number | null }
/** Where the follower comes to rest: `driver` held at `driverAngle` about `driverPivot`, `follower` from `previous` about `followerPivot`, urged along `direction` (+1 counter-clockwise, -1 clockwise) to first contact or `limit`; a penetrating start recoils. Radians. Throws `BuildError` (`contact_settle: ...`) for a profile with no segments, a pivot, angle or `previous` not finite, a `direction` other than +1 or -1, a `limit` infinite or not strictly along `direction`, a negative or infinite tolerance, a follower that cannot clear by turning, or no convergence. */
export function contactSettle(driver: Profile, driverPivot: Point2, driverAngle: number, follower: Profile, followerPivot: Point2, previous: number, direction: number, options?: ContactSettleOptions): Settle;
/** How well an N-sided patch meets (`Solid.patchReport`). Frozen. */
export class PatchReport {
  private constructor();
  readonly faces: number;
  readonly boundary: Continuity;
  readonly internal: Continuity;
  readonly cornerAngle: number;
  /** The largest distance from the guides to the patch (`Solid.nSidedPatchGuided`); 0 for a patch with none. */
  readonly guides: number;
}
/** A face a matched loft's end or network's side meets: `[solid, face]` (G1), `[solid, face, level]` (0, 1 or 2) or an object (`weight` how fast the sheet leaves the face, 1 by default). */
export type FaceMatch = [Solid, number] | [Solid, number, number] | { solid: Solid; face?: number; level?: number; weight?: number };
/** A face's bending at one point (`Solid.faceCurvatureAt`), signed about its outward normal. Frozen. */
export class FaceCurvature {
  private constructor();
  readonly point: number[];
  readonly uv: number[];
  readonly normal: number[];
  readonly max: number;
  readonly min: number;
  readonly maxDirection: number[];
  readonly minDirection: number[];
  readonly gaussian: number;
  readonly mean: number;
}
/** The least and greatest of one figure over a face, and where each is. Frozen. */
export class ValueRange {
  private constructor();
  readonly min: number;
  readonly max: number;
  readonly minAt: number[];
  readonly maxAt: number[];
}
/** A face's curvature over all of it (`Solid.faceCurvatureMap`). Frozen. */
export class FaceCurvatureMap {
  private constructor();
  readonly samples: number;
  readonly gaussian: ValueRange;
  readonly mean: ValueRange;
  readonly max: ValueRange;
  readonly min: ValueRange;
  readonly radius: number;
  readonly radiusAt: number[];
}
/** A face's slope against a direction (`Solid.faceSlope`), radians. Frozen. */
export class FaceSlope {
  private constructor();
  readonly samples: number;
  readonly angle: ValueRange;
}
/** How far points or another face stand off a face (`Solid.pointsDeviation`, `Solid.facesDeviation`). Frozen. */
export class FaceDeviation {
  private constructor();
  readonly count: number;
  readonly within: number;
  readonly max: number;
  readonly maxAt: number[];
  readonly mean: number;
  readonly rms: number;
  readonly low: number;
  readonly high: number;
  readonly angle: number;
  readonly angleAt: number[];
}
/** A face's tangent plane at a point of one of its edges (`Solid.faceTangentPlaneAtEdge`). Frozen. */
export class EdgeTangentPlane {
  private constructor();
  readonly point: number[];
  readonly normal: number[];
  readonly tangent: number[];
  readonly inward: number[];
}
/** What `Solid.joinSheets` did. Frozen. */
export class JoinReport {
  private constructor();
  readonly sewn: number;
  readonly worstGap: number;
  readonly nakedBefore: number;
  readonly nakedAfter: number;
  readonly refused: number;
  readonly turned: number;
  readonly closed: boolean;
}
/** What `Solid.mirrorJoin` did. Frozen. */
export class SymmetryReport {
  private constructor();
  readonly seams: number;
  readonly squared: number;
  readonly moved: number;
  readonly gap: number;
  readonly angle: number;
  readonly curvature: number;
  readonly naked: number;
}
/** How `Solid.patternFeature` applies the tool. */
export type FeatureOp = 'cut' | 'join';
/** How far `Solid.hole` drills. */
export type HoleExtent = 'through' | 'blind' | 'to_face' | 'to_next';
/** `Solid.hole`'s head: none (`'simple'` or null), a counterbore or a countersink. */
export type HoleHead = 'simple' | 'counterbore' | 'countersink';
/** Which side of the plane `Solid.rib` thickens. */
export type RibSide = 'both' | 'front' | 'back';
/** Which side of the curve `Solid.web` thickens. */
export type WebSide = 'both' | 'left' | 'right';
/** How `Pattern.along` turns its copies: translated only, or by the curve's frame too. */
export type PatternOrient = 'fixed' | 'path';
/** `Solid.hole`'s options; angles in radians (`tipAngle` 118 degrees, `headAngle` 90 by default). */
export interface HoleOptions {
  direction?: Point3 | null;
  extent?: HoleExtent;
  depth?: number | null;
  tipAngle?: number;
  face?: FaceQuery | null;
  head?: HoleHead | null;
  headDiameter?: number;
  headDepth?: number;
  headAngle?: number;
  /** A tapped hole's size: a designation or a `ThreadSize`. */
  thread?: string | ThreadSize | null;
  threadDepth?: number | null;
  threadModelled?: boolean;
  leftHanded?: boolean;
  tolerance?: number | null;
}
/** `Solid.cosmeticThread`'s options: an explicit form, the span, the hand. */
export interface CosmeticThreadOptions {
  pitch?: number | null;
  diameter?: number | null;
  length?: number | null;
  offset?: number;
  reverse?: boolean;
  leftHanded?: boolean;
  /** Threads side by side, a pitch apart (1 to 255; 1 by default). */
  starts?: number;
  tolerance?: number | null;
}
/** `Solid.thread`'s options; `angle` the included flank angle, radians (null: the size's, 60 degrees, a BSPT row's 55). */
export interface ThreadOptions extends CosmeticThreadOptions { angle?: number | null }
/** A thread size table row's family. */
export type ThreadFamily = 'iso_metric_coarse' | 'iso_metric_fine' | 'unc' | 'unf' | 'npt' | 'bspt';
/** One row of the thread size table; millimetres. Frozen. */
export class ThreadSize {
  private constructor();
  readonly family: ThreadFamily;
  readonly designation: string;
  readonly size: string;
  readonly major: number;
  readonly pitch: number;
  readonly minor: number;
  readonly pitchDiameter: number;
  readonly tapDrill: number;
  readonly clearance: Readonly<{ fine?: number; medium?: number; coarse?: number }>;
}
/** What `Solid.thread` did. Frozen. */
export class ThreadReport {
  private constructor();
  readonly internal: boolean;
  readonly major: number;
  readonly minor: number;
  readonly pitch: number;
  readonly start: readonly [number, number, number];
  readonly direction: readonly [number, number, number];
  readonly length: number;
  readonly turns: number;
  readonly facesAdded: number;
}
/** A cosmetic thread as a face carries it. Frozen. */
export class ThreadRecord {
  private constructor();
  readonly designation: string;
  readonly major: number;
  readonly pitch: number;
  readonly length: number;
  readonly offset: number;
  readonly internal: boolean;
  readonly leftHanded: boolean;
  readonly reverse: boolean;
  /** Threads side by side (1 for an ordinary thread). */
  readonly starts: number;
  /** The radius grown per unit along the span (0: parallel). */
  readonly taper: number;
}
/** A wrap's mapping: `anchor` (length-true), or `plane` and `direction` (projected); an anchor and a plane together are refused. */
export interface WrapOptions {
  anchor?: Point3 | null;
  plane?: FrameLike | null;
  direction?: Point3 | null;
  tolerance?: number | null;
}
/** `Solid.emboss`'s options: `draft` the walls' lean, radians (0 to 60 degrees). */
export interface EmbossOptions extends WrapOptions { draft?: number }
/** `Solid.indent`'s options: `direction` null presses from the tool's centre to the body's. */
export interface IndentOptions { direction?: Point3 | null; tolerance?: number | null }
/** `Solid.holeStack`'s options, as `hole`'s (`tipAngle` 118 degrees by default). */
export interface HoleStackOptions {
  direction?: Point3 | null;
  extent?: HoleExtent;
  depth?: number | null;
  face?: FaceQuery | null;
  tipAngle?: number;
  tolerance?: number | null;
}
/** A wrap's map: exact (planes, cylinders, cones), developed, projected, or a best fit. */
export type WrapKind = 'exact' | 'developed' | 'projected' | 'best_fit';
/** What a wrap did. Frozen. */
export class WrapReport {
  protected constructor();
  readonly kind: WrapKind;
  readonly deviation: number;
  /** min, max, mean (1 where exact). */
  readonly stretch: readonly [number, number, number];
}
/** What `Solid.emboss` did. Frozen. */
export class EmbossReport extends WrapReport {
  private constructor();
  readonly facesAdded: number;
}
/** What `Solid.indent` did. Frozen. */
export class IndentReport {
  private constructor();
  readonly bulges: number;
  readonly dropped: number;
  readonly direction: readonly [number, number, number];
}
/** What `Solid.holeStack` did. Frozen. */
export class StackReport {
  private constructor();
  readonly holes: number;
  readonly facesAdded: number;
  /** Each hole's far face along its axis, one a point. */
  readonly exits: readonly number[];
}
/** `HoleElement.tapped`'s options. */
export interface TappedOptions {
  diameter?: number;
  threadLength?: number | null;
  leftHanded?: boolean;
  starts?: number;
  modelled?: boolean;
}
/** One element of `Solid.holeStack`'s near or far stack. Frozen. */
export class HoleElement {
  constructor(numbers: ArrayLike<number>);
  readonly numbers: readonly number[];
  static bore(diameter: number, depth?: number | null): HoleElement;
  static countersink(diameter: number, angle?: number): HoleElement;
  static taper(diameter: number, angle: number, depth: number): HoleElement;
  static tapped(size: string | ThreadSize, depth?: number | null, options?: TappedOptions): HoleElement;
}
/** The whole thread size table. */
export function threadSizes(): ThreadSize[];
/** The row `designation` names (forgiving: case, spaces, coarse by default, UN by TPI). */
export function threadSize(designation: string): ThreadSize;
/** `Solid.rib`'s options. */
export interface RibOptions { side?: RibSide; toward?: Point3 | null; tolerance?: number | null }
/** `Solid.ribRevolved`'s options. */
export interface RibRevolvedOptions { toward?: Point3 | null; tolerance?: number | null }
/** `Solid.web`'s options; `bothWays` false by default. */
export interface WebOptions { side?: WebSide; depth?: number | null; bothWays?: boolean; tolerance?: number | null }
/** What `Solid.pattern` or `Solid.patternFeature` did. Frozen. */
export class PatternReport {
  private constructor();
  readonly instances: number;
  readonly booleans: number;
  readonly missed: number;
}
/** How `Solid.deleteFaces` closes the gap. */
export type DeleteMode = 'heal' | 'patch' | 'open';
/** How `Solid.relateFaces` relates the moved faces to the reference face. */
export type RelateRelation = 'coplanar' | 'parallel' | 'perpendicular' | 'coaxial' | 'tangent' | 'symmetric' | 'equal_radius';
/** The kind of dimension `Solid.faceDimension` measures and `Solid.driveDimension` sets. */
export type DimensionKind = 'linear' | 'angular' | 'radial';
/** Which side's faces `Solid.driveDimension` moves: the first, the second, or each half the change. */
export type DimensionSide = 'first' | 'second' | 'both';
/** A kind of feature `Solid.detectFeatures` and `Solid.removeFeatures` look for. */
export type FeatureKind = 'hole' | 'round' | 'chamfer' | 'boss' | 'pocket' | 'notch';
/** One feature `Solid.detectFeatures` found. Frozen. */
export class DetectedFeature {
  private constructor();
  readonly kind: FeatureKind;
  /** Its face indices, ascending. */
  readonly faces: readonly number[];
  readonly size: number;
}
/** `Profile.coilSection`'s section. */
export type CoilSection = 'circle' | 'square' | 'triangle_out' | 'triangle_in';
/** `Profile.coilSection`'s placement about the coil's diameter. */
export type CoilPlacement = 'inside' | 'on' | 'outside';
/** `Solid.slot`'s and `Solid.groove`'s section: dims are width and depth (`rectangular`), ball diameter and depth (`ball_end`), width, depth and corner radius (`u`), top width, top depth, bottom width and bottom depth (`t`), width, depth and the flanks' angle in radians (`dovetail`). */
export type SlotKind = 'rectangular' | 'ball_end' | 'u' | 't' | 'dovetail';
/** `Solid.dome`'s shape. */
export type DomeShape = 'spherical' | 'elliptical';
/** `Solid.filletShaped`'s cross-section. */
export type FilletShape = 'circular' | 'conic' | 'curvature';
/** `Solid.fillPattern`'s grid. */
export type FillLayout = 'square' | 'hexagonal' | 'circular';
/** `Solid.fillPattern`'s options: the grid (`'square'` by default) through `origin` (null: the face's boundary centroid) turned `angle` radians, kept `margin` clear of the edges. */
export interface FillPatternOptions { layout?: FillLayout; margin?: number; angle?: number; origin?: Point3 | null; tolerance?: number | null }
/** What `Solid.fillPattern` did. Frozen. */
export class FillReport {
  private constructor();
  readonly instances: number;
  readonly skipped: number;
  readonly booleans: number;
  readonly missed: number;
}
/** A body's role in a hole series. */
export type SeriesRole = 'missed' | 'start' | 'middle' | 'end';
/** `holeSeries`' options; angles in radians (`headAngle` 90 degrees, `tipAngle` 118 by default), `endDepth` null for through. */
export interface HoleSeriesOptions {
  head?: HoleHead | null;
  headDiameter?: number;
  headDepth?: number;
  headAngle?: number;
  endDepth?: number | null;
  tipAngle?: number;
  tolerance?: number | null;
  /** The end's tapped size: a designation or a `ThreadSize` (the result is then a `TappedSeriesResult`). */
  thread?: string | ThreadSize | null;
  threadDepth?: number | null;
  /** `holeSeries` only (an assembly's is always modelled). */
  threadModelled?: boolean;
  leftHanded?: boolean;
}
/** What `holeSeries` did: the bodies in the order given, each one's role and entry distance (NaN for a body missed). Frozen. */
export class HoleSeriesResult {
  private constructor();
  readonly bodies: readonly Solid[];
  readonly roles: readonly SeriesRole[];
  readonly entries: readonly number[];
}
/** What `holeSeries` with a `thread` did: `HoleSeriesResult`'s three and each body's thread length (NaN but for the end). Frozen. */
export class TappedSeriesResult {
  private constructor();
  readonly bodies: readonly Solid[];
  readonly roles: readonly SeriesRole[];
  readonly entries: readonly number[];
  readonly threadDepths: readonly number[];
}
/** What `Assembly.holeSeries` did, per part in `parts()` order: its path, role and entry distance (NaN for a part missed). Frozen. */
export class AssemblySeriesResult {
  private constructor();
  readonly parts: readonly string[];
  readonly roles: readonly SeriesRole[];
  readonly entries: readonly number[];
}
/** The bodies drilled along one axis by one hole series (SOLIDWORKS' hole series): start (with the head), middles, end (through or blind); with `options.thread` the end is tapped. */
export function holeSeries(bodies: Iterable<Solid>, point: Point3, direction: Point3, startDiameter: number, middleDiameter: number, endDiameter: number, options: HoleSeriesOptions & { thread: string | ThreadSize }): TappedSeriesResult;
export function holeSeries(bodies: Iterable<Solid>, point: Point3, direction: Point3, startDiameter: number, middleDiameter: number, endDiameter: number, options?: HoleSeriesOptions): HoleSeriesResult;
/** A point of `Solid.pointCloud`, with its face's outward unit normal. Frozen. */
export class CloudPoint {
  private constructor();
  readonly point: readonly [number, number, number];
  readonly normal: readonly [number, number, number];
  readonly face: number;
}
/** A row of `Solid.edgeDeviations`: the worst deviation of edge `edge` from face `face`, the curve's parameter there and the pcurve's (NaN: no pcurve). Frozen. */
export class EdgeDeviation {
  private constructor();
  readonly edge: number;
  readonly face: number;
  readonly deviation: number;
  readonly parameter: number;
  readonly pcurveParameter: number;
}
/** A patch of `Solid.midSurface`'s sheet: its face of the sheet, the body face `source` offset to make it, the `partner` face across the wall, the wall `thickness` and the patch's `area`. Frozen. */
export class MidPatch {
  private constructor();
  readonly face: number;
  readonly source: number;
  readonly partner: number;
  readonly thickness: number;
  readonly area: number;
}
/** What `Solid.midSurface` made of a thin body: the `sheet`, one `MidPatch` per face of it, and the body faces it could not match (`unmatched`). Frozen. */
export class MidSurface {
  private constructor();
  readonly sheet: Solid;
  readonly patches: readonly MidPatch[];
  readonly unmatched: readonly number[];
}
/** Two free edges running along one another (`contiguousEdges`): each edge's body, edge and face, the widest `gap`, the shared stretch's length (`overlap`), and `full` where each lies along the whole of the other. Frozen. */
export class ContiguousPair {
  private constructor();
  readonly bodyA: number;
  readonly edgeA: number;
  readonly faceA: number;
  readonly bodyB: number;
  readonly edgeB: number;
  readonly faceB: number;
  readonly gap: number;
  readonly overlap: number;
  readonly full: boolean;
}
/** The free edges of `solids` that run along one another within `tolerance` (OCCT's BRepOffsetAPI_FindContigousEdges), whole pairs first; nothing is changed. */
export function contiguousEdges(solids: Iterable<Solid>, tolerance?: number | null): ContiguousPair[];
/** One place two curves meet (`NurbsCurve.curveHits`): a point or an overlap (`a0..a1` on the curve asked along `b0..b1` on the other), `touch` where tangent. Frozen. */
export class CurveCurveHit {
  private constructor();
  readonly overlap: boolean;
  readonly touch: boolean;
  readonly a0: number;
  readonly a1: number;
  readonly b0: number;
  readonly b1: number;
  readonly pointA0: readonly [number, number, number];
  readonly pointA1: readonly [number, number, number];
  readonly pointB0: readonly [number, number, number];
  readonly pointB1: readonly [number, number, number];
  readonly distance: number;
}
/** `NurbsCurve.extendKind`'s kinds: the end polynomial (G2), the tangent line (G1) or a circular arc. */
export type CurveExtendKind = 'smooth' | 'line' | 'arc';
/** How a curve meets what an extension added: the joint's parameter `at`, the `gap`, the tangents' `angle` (radians), the curvature vector's jump and the continuity `level` (0, 1 G1, 2 G2). Frozen. */
export class CurveJoint {
  private constructor();
  readonly at: number;
  readonly gap: number;
  readonly angle: number;
  readonly curvature: number;
  readonly level: number;
}
/** What `NurbsCurve.extendTo` met: its `kind` and `index` in that list, the `point`, the result's parameter `at` there and the `length` added. Frozen. */
export class CurveReach {
  private constructor();
  readonly kind: 'curve' | 'surface' | 'solid';
  readonly index: number;
  readonly point: readonly [number, number, number];
  readonly at: number;
  readonly length: number;
}
/** How far apart two curves run (`NurbsCurve.deviation`): the largest distance and where, the smallest and where. Frozen. */
export class CurveDeviation {
  private constructor();
  readonly maxDistance: number;
  readonly maxTA: number;
  readonly maxTB: number;
  readonly maxA: readonly [number, number, number];
  readonly maxB: readonly [number, number, number];
  readonly minDistance: number;
  readonly minTA: number;
  readonly minTB: number;
  readonly minA: readonly [number, number, number];
  readonly minB: readonly [number, number, number];
}
/** A `FaceHit`'s kind. */
export type FaceHitKind = 'cross' | 'touch' | 'overlap';
/** One place a curve or a ray meets a solid's face (`Solid.curveHits`, `Solid.rayHits`); `uv0`/`uv1` null where the foot lies on the face's boundary. Frozen. */
export class FaceHit {
  private constructor();
  readonly kind: FaceHitKind;
  readonly face: number;
  readonly t0: number;
  readonly t1: number;
  readonly point0: readonly [number, number, number];
  readonly point1: readonly [number, number, number];
  readonly uv0: readonly [number, number] | null;
  readonly uv1: readonly [number, number] | null;
  readonly distance: number;
  readonly normal: readonly [number, number, number];
}
/** A shell's kind: closed enclosing positive volume, closed enclosing a cavity, or open (a sheet, a skin with a hole). */
export type ShellKind = 'outer' | 'void' | 'open';
export type CapWord = 'start' | 'end' | 'any';
export type TrimType = 'unknown' | 'boundary' | 'mated' | 'seam' | 'singular';
export type CoedgeIso = 'none' | 'u_iso' | 'v_iso' | 'west' | 'south' | 'east' | 'north';
export const SHELL_KINDS: readonly ShellKind[];
export const LOOP_KINDS: readonly ('outer' | 'inner')[];
export const TRIM_TYPES: readonly TrimType[];
export const ISO_KINDS: readonly CoedgeIso[];
export const CAP_KINDS: readonly (null | 'start' | 'end')[];
/** The topology kinds `Solid.topologyCollect` takes, by their C codes (0 solid .. 7 vertex). */
export type TopoKind = 'solid' | 'lump' | 'shell' | 'face' | 'loop' | 'coedge' | 'edge' | 'vertex';
export const TOPO_KINDS: readonly TopoKind[];
/** A typed attribute's kind. */
export type AttributeKind = 'text' | 'number' | 'point' | 'vector';
/**
 * A typed attribute value on a solid, face, edge or vertex: `text` its text form (what the string readers and the
 * STEP and 3dm writers use: `2.5`, `[1,2,3]`), `number` a number's value (else null), `numbers` a point's or
 * vector's three (else null). Frozen.
 */
export class AttributeValue {
  readonly kind: AttributeKind;
  readonly text: string;
  readonly number: number | null;
  readonly numbers: readonly number[] | null;
  static text(text: string): AttributeValue;
  static number(x: number): AttributeValue;
  static point(p: Iterable<number>): AttributeValue;
  static vector(v: Iterable<number>): AttributeValue;
  toString(): string;
  /** The same kind with the same text form. */
  equals(other: AttributeValue): boolean;
}
/** A coedge's address: `[face, loop, coedge]`. */
export type CoedgeAddress = [number, number, number];
/** One shell of a solid (`Solid.shells`). Frozen. */
export class Shell {
  readonly index: number;
  readonly kind: ShellKind;
  readonly faces: readonly number[];
}
/** One coedge of a face's loop: the edge row it lies on (null: none), its sense along the edge, its end vertices, its trim type and where it lies in the face's parameter box. Frozen. */
export class Coedge {
  readonly face: number;
  readonly loop: number;
  readonly index: number;
  readonly edge: number | null;
  readonly sense: boolean;
  readonly start: number | null;
  readonly end: number | null;
  readonly degenerate: boolean;
  readonly trimType: TrimType;
  readonly iso: CoedgeIso;
  /** The coedge as a curve in its face's surface parameters (u, v as x and y); the caller owns it. */
  pcurve(): NurbsCurve;
  /** The coedge's piece of curve in space, in its direction; the caller owns it. */
  curve(): NurbsCurve;
}
/** One loop of a face (`Solid.faceLoops`). Frozen. */
export class Loop {
  readonly face: number;
  readonly index: number;
  readonly kind: 'outer' | 'inner';
  readonly coedges: readonly Coedge[];
  readonly edges: readonly number[];
}
/** A face's flags (`Solid.faceFlags`); `periodU` and `periodV` null where not periodic. Frozen. */
export class FaceFlags {
  readonly periodicU: boolean;
  readonly periodU: number | null;
  readonly periodicV: boolean;
  readonly periodV: number | null;
  readonly reversed: boolean;
  readonly cap: 'start' | 'end' | null;
  readonly singularU: boolean;
  readonly singularV: boolean;
}
/** An edge's flags (`Solid.edgeFlags`): `faces` is how many faces it borders (0 a wire edge). Frozen. */
export class EdgeFlags {
  readonly closed: boolean;
  readonly seam: boolean;
  readonly faces: number;
  readonly degenerate: boolean;
}
/** The kinds `Surface.kind` reads, in the order of their C codes. */
export type SurfaceKind = 'plane' | 'cylinder' | 'cone' | 'sphere' | 'torus' | 'nurbs' | 'revolution' | 'extrusion' | 'other';
export const SURFACE_KINDS: readonly SurfaceKind[];
/** What `Solid.entityDistance` measures between, in the order of their C codes. */
export type EntityKind = 'body' | 'face' | 'edge' | 'vertex';
export const ENTITY_KINDS: readonly EntityKind[];
/** A `SurfaceHit`'s kind. */
export type SurfaceHitKind = 'line' | 'circle' | 'ellipse' | 'point' | 'coincident' | 'curve';
/**
 * A surface as data, unbounded: what `Solid.faceGeometry` reads off a face, or an analytic one made here to
 * intersect. Fields a kind does not use are null (`frame` too, for a NURBS or other face). Frozen.
 */
export class Surface {
  /** An analytic surface: `kind` plane, cylinder, cone, sphere or torus; `a`, `b` the figures the static constructors name. */
  constructor(kind: SurfaceKind, frame: FrameLike, a?: number, b?: number);
  static plane(frame: FrameLike): Surface;
  static cylinder(frame: FrameLike, radius: number): Surface;
  /** The cone of `radius` on the frame's x-y plane, widening by `tan(halfAngle)` per unit along its z. */
  static cone(frame: FrameLike, radius: number, halfAngle: number): Surface;
  static sphere(frame: FrameLike, radius: number): Surface;
  static torus(frame: FrameLike, major: number, minor: number): Surface;
  readonly kind: SurfaceKind;
  readonly frame: Frame | null;
  readonly radius: number | null;
  readonly halfAngle: number | null;
  readonly major: number | null;
  readonly minor: number | null;
  /** The face's outward side is against the surface's own normal. */
  readonly reversed: boolean;
  /** A revolution's or an extrusion's profile, world coordinates. */
  readonly profile: NurbsCurve | null;
  /** An extrusion's vector, its length included. */
  readonly direction: readonly [number, number, number] | null;
  /** A NURBS face's surface. */
  readonly nurbs: NurbsSurface | null;
  /** A cylinder's, cone's, torus's or revolution's axis, null for any other kind. */
  readonly axis: Ray | null;
  /** Where this analytic surface and `other` meet; empty: they do not. `tolerance` null: the effective tolerance. Throws `BuildError` (`surface_intersect: ...`) for a NURBS, revolution or extrusion side. */
  intersect(other: Surface, tolerance?: number | null): SurfaceHit[];
}
/** One meeting of two surfaces (`Surface.intersect`); fields its kind does not use are null, `curve` null for a point or a coincident pair. Frozen. */
export class SurfaceHit {
  private constructor();
  readonly kind: SurfaceHitKind;
  readonly tangent: boolean;
  readonly point: readonly [number, number, number] | null;
  readonly direction: readonly [number, number, number] | null;
  readonly frame: Frame | null;
  readonly radius: number | null;
  readonly r1: number | null;
  readonly r2: number | null;
  readonly separation: number | null;
  readonly curve: NurbsCurve | null;
}
/** The least distance between two chosen entities (`Solid.entityDistance`); a vertex's or a body's parameters NaN, an edge's second NaN. Frozen. */
export class EntityDistance {
  private constructor();
  readonly distance: number;
  readonly pointA: readonly [number, number, number];
  readonly pointB: readonly [number, number, number];
  readonly parametersA: readonly [number, number];
  readonly parametersB: readonly [number, number];
  /** How far `distance` may lie above the true least distance. */
  readonly error: number;
  /** False where the search fell back to the mesh's answer. */
  readonly refined: boolean;
}
/** One strike of `rayShoot`: the point, the body (index into the solids given) and face struck, the face's outward normal. Frozen. */
export class RayBounce {
  private constructor();
  readonly point: readonly [number, number, number];
  readonly body: number;
  readonly face: number;
  readonly normal: readonly [number, number, number];
}
/** One place a line or polyline passes through a triangle mesh: its parameter, the triangle, the barycentric weights, the point. Frozen. */
export class MeshHit {
  private constructor();
  readonly t: number;
  readonly triangle: number;
  readonly barycentric: readonly [number, number, number];
  readonly point: readonly [number, number, number];
}
/** One polyline of `TriangleMesh.planeSection`: the degree-1 `curve` through its `points`, `closed` where the first point is repeated last. Frozen. */
export class MeshSection {
  private constructor();
  readonly curve: NurbsCurve;
  readonly points: readonly number[][];
  readonly closed: boolean;
}
/** A ray shot from `origin` along `direction` through `solids`, reflected off each face it strikes (Rhino's Intersection.RayShoot), at most `maxReflections` (10 by default) strikes. */
export function rayShoot(solids: Iterable<Solid>, origin: Point3, direction: Point3, maxReflections?: number, tolerance?: number | null): RayBounce[];
/** One hit of `projectPointsToSolids`/`projectPointsToMeshes`: the point's `index`, the body's or mesh's `target` index, the face or triangle `element`, the signed `t` (`point + t direction`), the hit `point`. Frozen. */
export class ProjectedPoint {
  private constructor();
  readonly index: number;
  readonly target: number;
  readonly element: number;
  readonly t: number;
  readonly point: readonly [number, number, number];
}
/** Points projected onto bodies along `direction`, the whole line ahead and behind (Rhino's Intersection.ProjectPointsToBreps), by point then by `t`; throws `project_points_to_solids: ...`. */
export function projectPointsToSolids(solids: Iterable<Solid>, points: Iterable<Point3>, direction: Point3, tolerance?: number | null): ProjectedPoint[];
/** Points projected onto triangle meshes along `direction` (Rhino's Intersection.ProjectPointsToMeshes), by point then by `t`; throws `project_points_to_meshes: ...`. */
export function projectPointsToMeshes(meshes: Iterable<TriangleMesh>, points: Iterable<Point3>, direction: Point3): ProjectedPoint[];
/** One point of `TriangleMesh.samplePoints`: the `point` and the `triangle` it lies on. Frozen. */
export class MeshSample {
  private constructor();
  readonly point: readonly [number, number, number];
  readonly triangle: number;
}
/** `NurbsCurve.recognize`'s kinds, by C's code. */
export const RECOGNIZED_KINDS: readonly ['none', 'line', 'circle', 'arc', 'ellipse', 'elliptic_arc'];
export type RecognizedKind = 'none' | 'line' | 'circle' | 'arc' | 'ellipse' | 'elliptic_arc';
/** What `NurbsCurve.recognize` found: the kind, worst deviation (null for none), centre, x axis, normal, radii, the angles from `xAxis`, the ends, and the plane it lies in (or null). Frozen. */
export class CurveRecognition {
  private constructor();
  readonly kind: RecognizedKind;
  readonly deviation: number | null;
  readonly center: readonly [number, number, number];
  readonly xAxis: readonly [number, number, number];
  readonly normal: readonly [number, number, number];
  readonly radius: number;
  readonly minorRadius: number;
  readonly angles: readonly [number, number];
  readonly start: readonly [number, number, number];
  readonly end: readonly [number, number, number];
  readonly plane: readonly [readonly [number, number, number], readonly [number, number, number]] | null;
}
/**
 * The convex solid enclosing `solids`, its faces pushed out by `offset` (NX's wrap geometry); curved bodies followed by their mesh at `tolerance`
 * (null: the bodies' effective tolerance). `planes`, each `[origin, normal]`, at most 8, split the geometry first, each side wrapped on its own and
 * the wraps united. Throws `BuildError` (`wrap: ...`) for no solids, a negative `offset`, a zero plane normal, more than 8 planes, no volume.
 */
export function wrap(solids: Iterable<Solid>, offset?: number, tolerance?: number | null, planes?: Iterable<[Point3, Point3]> | null): Solid;
/** What a `MeshClash` row found: the meshes overlap, their boundaries lie within the tolerance, or within the clearance. */
export type MeshClashKind = 'penetrating' | 'touching' | 'too_close';
/** One pair `meshClash` found: the mesh indices, the kind, the gap, the closest pair and their triangles (null where a vertex stands for its mesh), the depth, the crossing triangle pairs. Frozen. */
export class MeshClash {
  private constructor();
  readonly a: number;
  readonly b: number;
  readonly kind: MeshClashKind;
  readonly distance: number;
  readonly onA: readonly [number, number, number];
  readonly onB: readonly [number, number, number];
  readonly triangleA: number | null;
  readonly triangleB: number | null;
  readonly depth: number;
  readonly crossings: number;
}
/**
 * Every pair of `meshes` -- or, with `others`, every mesh against every one of `others` -- that penetrates, touches or comes within `clearance`
 * (Rhino's MeshClash / MeshInterference), as `MeshClash` rows in pair order. `tolerance` null: rounding. `allowed` flat index pairs never asked.
 * Throws `BuildError` (`triangle_mesh_clash: ...`) for an empty set, an `allowed` pair out of range, a `clearance` negative or not finite.
 */
export function meshClash(meshes: Iterable<TriangleMesh>, others?: Iterable<TriangleMesh> | null, clearance?: number, tolerance?: number | null, allowed?: ArrayLike<number>): MeshClash[];
/** What `Solid.hole` did. Frozen. */
export class HoleReport {
  private constructor();
  readonly holes: number;
  readonly bottoms: readonly number[];
  readonly facesAdded: number;
  readonly threadDepths: readonly number[];
}
/** Placements for `Solid.pattern` and `Solid.patternFeature`: rigid `Transform`s, instance 0 the identity. Angles in radians. */
export class Pattern {
  private constructor();
  static rectangular(direction1: Point3, count1: number, spacing1: number, direction2?: Point3 | null, count2?: number, spacing2?: number,
    symmetric?: boolean, skip?: Iterable<number>): Transform[];
  static circular(axisPoint: Point3, axisDirection: Point3, count: number, angle?: number, symmetric?: boolean, skip?: Iterable<number>): Transform[];
  /** The identity and the reflection across `plane` (its z the normal), as `Transform.mirror`. */
  static mirror(plane: FrameLike): Transform[];
  static along(curve: NurbsCurve, count: number, spacing?: number | null, orient?: PatternOrient, skip?: Iterable<number>): Transform[];
}
/** How `NurbsCurve.tween` blends: control point by control point, after making the curves compatible, through arc-length samples, or through them after searching `other`'s start and direction (`'corresponded'`; `'rigid'` also turns and scales each piece). */
/** How `NurbsSurface.tween` blends: control point by control point, after making the nets compatible, or through a grid sampled evenly in parameter or by arc length. */
export type SurfaceTweenMethod = 'plain' | 'matching' | 'sampling' | 'arc_length';
export type TweenMethod = 'plain' | 'matching' | 'sampling' | 'corresponded' | 'rigid';
/** `NurbsCurve.conicType`'s answer (null: no conic). */
export type ConicType = 'circle' | 'ellipse' | 'hyperbola' | 'parabola';
/** `NurbsCurve.conicType`'s answers by the C ABI's number: null (none), then the four conics. */
export const CONIC_TYPES: readonly [null, 'circle', 'ellipse', 'hyperbola', 'parabola'];
/**
 * A curve in space -- always a NURBS, so a line, an arc or a conic is an exact rational one.
 * Immutable; every edit returns a new curve. `close()` frees it, so does leaving a `using` block
 * or the garbage collector. A face here is its whole surface: its trims are ignored.
 */
export class NurbsCurve {
  /** Control points of `degree` (1 to 7), `weights` one per point or null, the full `knots` vector or null for clamped and uniform. */
  constructor(points: Iterable<Point3>, degree?: number, weights?: Iterable<number> | null, knots?: Iterable<number> | null);
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** The largest distance from the fitted points; null unless made by `fit`, `fair`, `faired`, `projectToFace`, `pullToFace` or `fromEquation`. */
  readonly fitError: number | null;
  /** How many samples `fromEquation` took; null for every other constructor. */
  readonly samples: number | null;
  /** How an extension meets this curve; null unless made by `extendKind`, `extendTo` or `extendOnFace`. */
  readonly joint: CurveJoint | null;
  /** What `extendTo` met; null for every other constructor. */
  readonly reached: CurveReach | null;
  static through(points: Iterable<Point3>, degree?: number, closed?: boolean, startTangent?: Point3 | null, endTangent?: Point3 | null): NurbsCurve;
  /** The cubic Hermite spline through `points` with first derivatives `tangents` there (one per point), the parameter 0, 1, 2, ... point to point; throws `nurbs_curve_hermite: ...`. */
  static hermite(points: Iterable<Point3>, tangents: Iterable<Point3>): NurbsCurve;
  static fit(points: Iterable<Point3>, degree?: number, tolerance?: number | null): NurbsCurve;
  /** The smoothest curve of `degree` (3 to 7) within `tolerance` of the points; `noInflection` true holds the whole curve, `[i, j]` (point indices, null an open end) a span, free of inflections. */
  static fair(points: Iterable<Point3>, degree?: number, tolerance?: number | null, noInflection?: NoInflection): NurbsCurve;
  static fromEdge(solid: Solid, edge: Edge | number): NurbsCurve;
  static isocurve(solid: Solid, face: number, alongU: boolean, at: number): NurbsCurve;
  /** A helix or spiral about `axis` (six numbers, or a point and a direction) from `start`; `endRadius` null: a helix. Its `fitError` is its largest distance from the exact spiral. */
  static spiral(axis: ArrayLike<number> | [Point3, Point3], start: Point3, pitch: number, turns: number, endRadius?: number | null): NurbsCurve;
  /** The curve of the formulas `x(t)`, `y(t)`, `z(t)` (text in the expression language, angles in radians) over `t`, fitted in `t` (its domain is `t`); `fitError` the largest deviation, `samples` how many samples it took. */
  /** The curve of the formulas, fitted within `tolerance` (1e-4). The default fit targets position: on a helix its curvature is 2.3% off and its torsion 4%; for curvature or torsion work ask for `{ degree: 5, tolerance: 1e-6 }` (0.02% and 0.14%, 37 control points against 31, about twice the time). */
  static fromEquation(x: string, y?: string | null, z?: string | null, options?: EquationOptions & { frame?: ArrayLike<number> | Frame | null }): NurbsCurve;
  /** The pieces of face `face`'s isocurve inside its trims, in order along it; each one's `fitError` 0 where exact. */
  /** The space curve whose projections along `directionA` and `directionB` are `a` and `b` (FeatureScript's `projectCurves`). */
  static fromTwoViews(a: NurbsCurve, directionA: Point3, b: NurbsCurve, directionB: Point3, tolerance?: number | null): SectionCurve[];
  static faceIsocurves(solid: Solid, face: number, alongU: boolean, at: number, tolerance?: number | null): NurbsCurve[];
  static blend(a: NurbsCurve, aEnd: boolean, b: NurbsCurve, bEnd: boolean, continuity?: number, bulge?: number): NurbsCurve;
  static join(curves: Iterable<NurbsCurve>, tolerance?: number): NurbsCurve;
  /** Where this curve and `other` meet within `tolerance` (Rhino's Intersection.CurveCurve): crossings, touches and overlaps in order along this curve; throws `nurbs_curve_curve_hits: ...`. */
  curveHits(other: NurbsCurve, tolerance?: number | null): CurveCurveHit[];
  /** How far apart this curve and `other` run (Rhino's Curve.GetDistancesBetweenCurves): the largest distance within `tolerance`, the smallest exact. */
  deviation(other: NurbsCurve, tolerance?: number | null): CurveDeviation;
  /** `count` curves blending from this one to `other`, by `'rigid'` unless `method` says otherwise; `samples` is required by `'sampling'` and `'corresponded'`, optional for `'rigid'` (null: 64, and matching's tweens where rigid cannot make them -- curves of no length), and refused otherwise. */
  tween(other: NurbsCurve, count: number, method?: TweenMethod, samples?: number | null, align?: boolean, tolerance?: number | null): NurbsCurve[];
  projectToPlane(origin: Point3, normal: Point3, direction?: Point3 | null): NurbsCurve;
  projectToFace(solid: Solid, face: number, direction: Point3, tolerance?: number | null): NurbsCurve;
  pullToFace(solid: Solid, face: number, tolerance?: number | null): NurbsCurve;
  /** This curve, lying on face `face` of `solid`, read back into the surface's parameters: a uv curve in the z = 0 plane (x is u, y is v); past a pole its parameter no longer pairs with this curve's. */
  pullBack(solid: Solid, face: number, tolerance?: number | null): NurbsCurve;
  /** This uv curve (in the z = 0 plane: x is u, y is v) carried out through face `face`'s surface of `solid`. */
  pushUp(solid: Solid, face: number, tolerance?: number | null): NurbsCurve;
  /** This curve carried onto face `face` of `solid` (along `direction`, or pulled where that is null) and fitted to the surface parameter it crosses (Rhino's FitCurveToSurface): its parameter is that surface parameter, its knots the surface's in that direction plus `knots`; `fitError` bounds the distance from the exact trace. */
  fitToFace(solid: Solid, face: number, direction?: Point3 | null, knots?: Iterable<number>, tolerance?: number | null): NurbsCurve;
  /** A smooth curve through `points` lying on face `face` of `solid`, interpolated in the surface's parameters. */
  static throughOnFace(solid: Solid, face: number, points: Iterable<Point3>, closed?: boolean, tolerance?: number | null): NurbsCurve;
  /** A smooth curve through surface parameters `uvs` (`[u, v]` each) of face `face` of `solid`. */
  static throughUvOnFace(solid: Solid, face: number, uvs: Iterable<[number, number]>, closed?: boolean, tolerance?: number | null): NurbsCurve;
  /** The shortest path (a geodesic) on face `face`'s surface of `solid` from surface parameters `a` to `b`. */
  static shortPath(solid: Solid, face: number, a: [number, number], b: [number, number], tolerance?: number | null): NurbsCurve;
  /** This curve, lying on the sheet `solid`, offset `distance` along it (positive: left of its run seen from the outward side). */
  offsetOnSheet(solid: Solid, distance: number, tolerance?: number | null): NurbsCurve;
  /** This curve moved `distance` in space, square to its tangent and to `direction` (Rhino's Curve.Offset; positive: right of its run seen from the tip of `direction`); `fitError` 0 for a line or an arc square to `direction`, else the fit's bound. Distance 0 is a copy. */
  offset(distance: number, direction: Point3, tolerance?: number | null): NurbsCurve;
  /** This curve, lying on the sheet `solid`, moved `distance` along the sheet's normal (Rhino's OffsetNormalToSurface); `fitError` is the fit's bound. */
  offsetNormalToSheet(solid: Solid, distance: number, tolerance?: number | null): NurbsCurve;
  /** This curve, lying on the sheet `solid`, moved `distance` in the sheet's tangent plane, square to the curve (Rhino's OffsetTangentToSurface); `fitError` is the fit's bound. */
  offsetTangentToSheet(solid: Solid, distance: number, tolerance?: number | null): NurbsCurve;
  reverse(): NurbsCurve;
  trim(t0: number, t1: number): NurbsCurve;
  extend(length: number, atStart?: boolean): NurbsCurve;
  /** This curve cut at every parameter of `params` (each strictly inside the domain), the pieces in order along it, joining back exactly; throws `nurbs_curve_split: ...` for a parameter outside the domain. */
  split(params: Iterable<number>): NurbsCurve[];
  /** This curve carried on past its end (or start) as `kind` says, by `length` or to `toParameter` (one of the two): `smooth` its own end polynomial (G2), `line` the tangent line (G1), `arc` an arc at `radius` (G1) or the osculating circle (G2, `radius` null). The result's `joint` says how it meets. */
  extendKind(kind?: CurveExtendKind, length?: number | null, options?: { atStart?: boolean; radius?: number | null; toParameter?: number | null }): NurbsCurve;
  /** This curve carried on (as `extendKind`) until it first meets one of `curves`, the untrimmed `surfaces` or `solids` (a solid, all its faces; `[solid, face]`, that face), no farther than `maxLength`; the result's `reached` says what, its `joint` how it meets. Throws `nurbs_curve_extended_to: ...` when nothing is met. */
  extendTo(options: { curves?: Iterable<NurbsCurve>; surfaces?: Iterable<NurbsSurface>; solids?: Iterable<Solid | readonly [Solid, number]>; maxLength: number; kind?: CurveExtendKind; radius?: number | null; atStart?: boolean; tolerance?: number | null }): NurbsCurve;
  /** This curve cut wherever `curves`, the untrimmed `surfaces` or `solids` (as `extendTo`) cross it, the pieces in order; `picks` (a piece's place, or a point: the piece nearest it) keeps only those, or with `keep` false every other piece. Throws `nurbs_curve_trimmed_by: ...` when nothing cuts it or a pick is past the pieces. */
  trimBy(options: { curves?: Iterable<NurbsCurve>; surfaces?: Iterable<NurbsSurface>; solids?: Iterable<Solid | readonly [Solid, number]>; picks?: Iterable<number | Point3>; keep?: boolean; tolerance?: number | null }): NurbsCurve[];
  /** This curve, lying on face `face` of `solid`, carried on `length` along the surface past its end (or start), its uv trace extended as `kind` says (an arc's `radius` in uv units); `fitError` is its deviation from the surface, `joint` the joint. Throws `nurbs_curve_extended_on_face: ...` for a curve off the surface. */
  extendOnFace(solid: Solid, face: number, length: number, options?: { kind?: CurveExtendKind; radius?: number | null; atStart?: boolean; tolerance?: number | null }): NurbsCurve;
  elevate(by?: number): NurbsCurve;
  transform(t: Transform | MatrixLike): NurbsCurve;
  clone(): NurbsCurve;
  /** This curve with the knot `t` (strictly inside the domain) inserted `times` times -- the same curve, exactly. */
  insertKnot(t: number, times?: number): NurbsCurve;
  /** This curve with all of `knots` (non-decreasing, each strictly inside the domain) inserted -- the same curve, exactly. */
  refineKnots(knots: Iterable<number>): NurbsCurve;
  /** Up to `times` copies of the inner knot `t` removed while the curve stays within `tolerance` (undefined or null: its effective tolerance); `removed` how many went. */
  removeKnot(t: number, times?: number, tolerance?: number | null): { curve: NurbsCurve; removed: number };
  /** `curves` made compatible: one degree, one knot vector over [0, 1], one control-point count -- each still the same point set. */
  static makeCompatible(curves: Iterable<NurbsCurve>): NurbsCurve[];
  /** The same curve over the domain `[lo, hi]`, the parameter mapped affinely. */
  reparametrize(lo: number, hi: number): NurbsCurve;
  /** The control points and weights over evenly spaced knots on the domain; the shape moves unless the knots were uniform already. */
  makeUniform(): NurbsCurve;
  /** Every weight 1, the control points where they were. */
  nonRational(): NurbsCurve;
  /** The Greville abscissae: each control point's parameter. */
  grevilleParameters(): number[];
  /** The curve's points at its Greville abscissae, one per control point. */
  grevillePoints(): number[][];
  /** A periodic curve of the same degree: through its Greville points on [0, 1] (`smooth`, the default), or its control polygon wrapped over uniform knots on `[0, m]`. */
  periodic(smooth?: boolean): NurbsCurve;
  /** The curve halfway between this one and `other` (`other` lined up first); two arcs about one centre give the arc of the mean radius. */
  mean(other: NurbsCurve, tolerance?: number | null): NurbsCurve;
  /** This curve turned (a closed one's seam moved) to run with `other` -- the same point set. */
  linedUpWith(other: NurbsCurve, tolerance?: number | null): NurbsCurve;
  /** Whether `other` runs the same way as this curve. */
  directionsMatch(other: NurbsCurve, tolerance?: number | null): boolean;
  /** Which conic this curve is within `tolerance` (undefined or null: its effective tolerance), or null for none. */
  conicType(tolerance?: number | null): ConicType | null;
  /** This curve's content checksum (Rhino's `DataCRC`): a 64-bit FNV-1a hash of its degree, control points, weights and knots, as a `BigInt` -- the same on every platform, in the web build and at any thread count; equal for a copy, changed by any edit. */
  checksum(): bigint;
  /** About how many bytes this curve holds (Rhino's `MemoryEstimate`): its control points, weights and knots. */
  memoryEstimate(): number;
  readonly degree: number;
  readonly controlPoints: number[][];
  readonly weights: number[];
  readonly knots: number[];
  readonly domain: [number, number];
  readonly isRational: boolean;
  readonly isClosed: boolean;
  point(t: number): number[];
  /** The nearest point of the curve to `p` over its whole domain; `unique` false where another point is as near (a circle's axis). Exact. */
  closestPoint(p: Point3): CurveFoot;
  /** The same, or null where that point lies beyond `maxDistance` (undefined, null, NaN or Infinity: no limit, the same answer as with none). */
  closestPoint(p: Point3, maxDistance: number | null | undefined): CurveFoot | null;
  /** The nearest points of this curve and `other` (side `a` this curve; distance 0 where they cross), or null where they lie farther apart than `maxDistance` (undefined, null, NaN or Infinity: no limit). Exact. */
  closestPoints(other: NurbsCurve, maxDistance?: number | null): CurvePair | null;
  /** The item of `items` nearest to this curve -- each a `Solid`, a `NurbsCurve`, a `Projector`, a `TriangleMesh`, a `NurbsSurface` or a point -- or null where none lies within `maxDistance` (undefined, null, NaN or Infinity: no limit) or the list is empty. Equal distances go to the earlier item. `tolerance` (undefined, null, 0 or NaN: each solid's effective tolerance) sizes each solid's search; a projector keeps its own. */
  closestObject(items: Iterable<Solid | NurbsCurve | Projector | TriangleMesh | NurbsSurface | Point3>, maxDistance?: number | null, tolerance?: number | null): NearestObject | null;
  /** The point and its derivatives up to `order` (at most 8): `order + 1` points. */
  derivatives(t: number, order?: number): number[][];
  curvature(t: number): Curvature;
  /** This curve as a line, circle or arc, ellipse or elliptic arc within `tolerance` (null: effective), with its plane (Rhino's TryGetArc/TryGetPlane). */
  recognize(tolerance?: number | null): CurveRecognition;
  /** This curve lowered to `degree` within `tolerance` (null: effective); its `fitError` the deviation. Throws `nurbs_curve_reduce_degree: ...`. */
  reduceDegree(degree: number, tolerance?: number | null): NurbsCurve;
  /** This curve with one end set (Rhino's NurbsCurve.SetEndCondition): moved to `point`, with `tangent` its tangent turned that way, with `curvature` too its curvature vector made that; the other end never changes. Throws `nurbs_curve_set_end_condition: ...`. */
  setEndCondition(end: 'start' | 'end', point: Point3, tangent?: Point3 | null, curvature?: Point3 | null): NurbsCurve;
  /** The torsion at `t`, positive for a right-handed helix, 0 where straight or planar; throws `nurbs_curve_torsion: ...`. */
  torsion(t: number): number;
  /** The rate of change of curvature per unit length at `t` (dk/ds); throws `nurbs_curve_curvature_derivative: ...`. */
  curvatureDerivative(t: number): number;
  /** Rotation-minimising frames at the parameters `ts` (x the unit tangent), each the same whichever others are asked for; throws `nurbs_curve_perpendicular_frames: ...`. */
  perpendicularFrames(ts: Iterable<number>): Frame[];
  length(accuracy?: number): Length;
  pointAtLength(s: number, accuracy?: number): At;
  /** The length over `[t0, t1]` of the curve's parameter. */
  lengthBetween(t0: number, t1: number, accuracy?: number): Length;
  /** The point at the fraction `f` (0 to 1) of the curve's length. */
  pointAtNormalizedLength(f: number, accuracy?: number): At;
  /** The points at each fraction (0 to 1) of the curve's length, in the order given. */
  pointsAtNormalizedLengths(fs: Iterable<number>, accuracy?: number): At[];
  /** Points each `distance` in a straight line from the one before, from the start. */
  divideEquidistant(distance: number): At[];
  /** Where the curve crosses the planes square to `end - start` every `interval` from `start`. */
  divideAsContour(start: Point3, end: Point3, interval: number): At[];
  mass(accuracy?: number): LengthMass;
  /** `['u', v]` along u with v held, `['v', u]` along v with u held, or null. */
  isIsoparametric(solid: Solid, face: number, tolerance?: number | null): ['u' | 'v', number] | null;
  divideByCount(n: number, accuracy?: number): At[];
  divideByLength(step: number, accuracy?: number): At[];
  planeHits(origin: Point3, normal: Point3): At[];
  faceHits(solid: Solid, face: number, tolerance?: number | null): At[];
  /** This curve faired, as `fair` makes one from points; `noInflection`'s pair is this curve's own parameters. */
  faired(degree?: number, tolerance?: number | null, noInflection?: NoInflection): NurbsCurve;
  /** Where the curvature turns from one side to the other, in parameter order (`error` zero). */
  inflections(): At[];
  /** The largest turn of the tangent and jump of the curvature at the curve's knots. */
  knotContinuity(): KnotContinuity;
  /** `n + 1` pairs `[point, point - scale * kappa * normal]` along the domain. */
  comb(n?: number, scale?: number): [number[], number[]][];
}
/** An animation channel's name; `'visible'` and `'ghost'` always hold, as `'nearest'`. */
export type AnimationChannel = 'translate' | 'rotate' | 'scale' | 'visible' | 'colour' | 'ghost' | 'value' | 'eye' | 'look';
/** A camera at a time, as `Animation.cameraAt` reads it: where it stands and the point it looks at. */
export interface AnimationCamera { eye: number[]; look: number[] }
/** One key of a track: `[time, value]`, the time in seconds, the value a number or an array of numbers. */
export type AnimationKey = readonly [number, number | ArrayLike<number>];
/**
 * One track of an `Animation`, read back as it was given. `mode` is the mode as asked, `values` numbers
 * at `dimension` 1 and one array of `dimension` numbers a key otherwise, `pivot` and `axis` the origin
 * and +Z unless set. Frozen, and equal by value.
 */
export class AnimationTrack {
  private constructor();
  readonly target: string;
  readonly channel: AnimationChannel;
  readonly mode: InterpolatorMode;
  readonly times: readonly number[];
  readonly values: readonly number[] | readonly (readonly number[])[];
  readonly dimension: number;
  readonly pivot: readonly number[];
  readonly axis: readonly number[];
}
/**
 * Keyframe tracks over named targets: what moves, turns, scales, shows, tints or ghosts, and when. A host
 * asks, at a time `t` in seconds, for each target's `placementAt` and each track's `valueAt`. An unknown
 * channel or mode name, key values of unequal length and a pivot or axis that is not 3 numbers throw a
 * `TypeError`; the library's refusals throw `BuildError`. `close()` frees it, so does leaving a `using`
 * block or the garbage collector.
 */
export class Animation {
  constructor();
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** An independent copy. */
  clone(): Animation;
  /** How many tracks. */
  readonly count: number;
  /** The latest key time over all tracks, in seconds; 0 with none. */
  readonly duration: number;
  /** The target names, in order of first appearance. */
  readonly targets: string[];
  /** Adds a track; answers its index. */
  addTrack(target: string, channel: AnimationChannel, keys: Iterable<AnimationKey>, mode?: InterpolatorMode): number;
  /** Sets the point a rotate or scale track works about, and a rotate's axis (+Z by default). */
  setPivot(track: number, pivot: ArrayLike<number>, axis?: ArrayLike<number>): void;
  translate(target: string, keys: Iterable<AnimationKey>, mode?: InterpolatorMode): number;
  /** Keys are radians; `pivot` the origin and `axis` +Z by default. */
  rotate(target: string, keys: Iterable<AnimationKey>, options?: { pivot?: ArrayLike<number>; axis?: ArrayLike<number>; mode?: InterpolatorMode }): number;
  scale(target: string, keys: Iterable<AnimationKey>, options?: { pivot?: ArrayLike<number>; mode?: InterpolatorMode }): number;
  /** Always `'nearest'`. */
  visible(target: string, keys: Iterable<AnimationKey>): number;
  colour(target: string, keys: Iterable<AnimationKey>, mode?: InterpolatorMode): number;
  /** Always `'nearest'`. */
  ghost(target: string, keys: Iterable<AnimationKey>): number;
  value(target: string, keys: Iterable<AnimationKey>, mode?: InterpolatorMode): number;
  /** A camera eye track: keys `[time, [x, y, z]]`, where the camera stands. */
  eye(target: string, keys: Iterable<AnimationKey>, mode?: InterpolatorMode): number;
  /** A camera look track: keys `[time, [x, y, z]]`, the point it looks at; one key holds it. */
  look(target: string, keys: Iterable<AnimationKey>, mode?: InterpolatorMode): number;
  /** The camera at `t`: the first target keying both an eye and a look track; null for none. */
  cameraAt(t: number): AnimationCamera | null;
  /** Keys a camera along `curve` from `start` to `end` seconds: `count` eye keys at even arc length, a look track `lookAhead` (a fraction of the length, 0 for none) further along; answers the eye track's index (the look's is the next). */
  cameraPath(target: string, curve: NurbsCurve, start: number, end: number, count: number, lookAhead?: number, mode?: InterpolatorMode): number;
  /** Track `i` as it was given. */
  track(i: number): AnimationTrack;
  /** Track `track`'s value at `t` seconds: a number at dimension 1, an array otherwise. */
  valueAt(track: number, t: number): number | number[];
  /** Every track's value at `t`, in track order, shaped as `valueAt` shapes each. */
  valuesAt(t: number): (number | number[])[];
  /** A target's placement at `t`, by name or index: 4 columns of 4, `m[col][row]`. */
  placementAt(target: string | number, t: number): number[][];
}
export class Edge {
  private constructor();
  index: number; kind: string; faces: number[]; segments: [number[], number[]][];
  /** The edge's exact curve, or null for an edge with none (kind `other`). */
  curve: Curve | null;
  readonly isLine: boolean;
  readonly direction: number[] | null;
}
/** Where a hit lands on one side: a profile's loop, segment and t (face NONE), or a solid's face at (u, v). */
export class Spot {
  private constructor();
  loopIndex: number; segment: number; t: number; face: number; u: number; v: number;
}
/** A cage edge: two vertex ids. */
export type SubdEdge = [number, number];
/** A mirror plane's axis. */
export type SubdAxis = 'x' | 'y' | 'z';
/** What an edit touched, or what `transform` moves: vertex or face ids, or edges as `[a, b]` pairs. */
export type SubdSelection = { kind: 'vertices' | 'faces'; ids: number[] } | { kind: 'edges'; ids: SubdEdge[] };
/** A mirrored half's plane: its axis and how far from it a vertex counts as on it. */
export interface SubdSymmetry { axis: SubdAxis; tolerance: number; }
/** Cage positions in: a flat run of three numbers a vertex, or `[x, y, z]` each. */
export type SubdPoints = ArrayLike<number> | ArrayLike<number>[];
/**
 * One level of a cage's smooth surface, copied out of the cage so it outlives it: `positions` and
 * `normals` 3n doubles, `indices` three vertex ids a triangle, `triangleFace` the full cage's face
 * each triangle lies on.
 */
export class SubdMesh {
  private constructor();
  positions: Float64Array;
  normals: Float64Array;
  indices: Uint32Array;
  triangleFace: Uint32Array;
}
/**
 * What `Subd.toSolid` did and how close it came, with the world points it measured at; the
 * solid's `faces` and how many of them (`packedFaces`) hold more than one patch merged into one
 * surface (0 with packing off).
 */
export class SubdReport {
  private constructor();
  regular: number;
  refined: number;
  steps: number;
  levels: number;
  deviation: number;
  /** The largest tangent break across an uncreased side, in radians. */
  g1Angle: number;
  deviationAt: [number, number, number];
  g1At: [number, number, number];
  faces: number;
  packedFaces: number;
}
/**
 * A Catmull-Clark control cage, immutable: every edit returns a new `Subd` whose `selection`
 * names what the edit touched. `close()` frees this handle; so does leaving a `using` block or
 * the garbage collector.
 */
export class Subd {
  private constructor();
  static cuboid(size?: Point3, segments?: ArrayLike<number>): Subd;
  /** `creasedRims` is true by default, which is what converts. */
  static cylinder(radius?: number, height?: number, sides?: number, rings?: number, creasedRims?: boolean): Subd;
  static sphere(radius?: number, segments?: number): Subd;
  static torus(major?: number, minor?: number, around?: number, tube?: number): Subd;
  static fromParts(positions: SubdPoints, faces: ArrayLike<number>[], creases?: SubdEdge[], pins?: ArrayLike<number>, symmetry?: SubdSymmetry | null): Subd;
  close(): void;
  readonly closed: boolean;
  [Symbol.dispose](): void;
  /** Copies, every one. */
  readonly positions: Float64Array;
  readonly faces: number[][];
  readonly creases: SubdEdge[];
  readonly pins: number[];
  readonly symmetry: SubdSymmetry | null;
  readonly selection: SubdSelection | null;
  /** `matrix`: sixteen numbers column-major, or a 4x4 of rows (row-major). */
  transform(selection: SubdSelection, matrix: ArrayLike<number> | ArrayLike<number>[]): Subd;
  crease(edges: SubdEdge[], on?: boolean): Subd;
  pin(vertices: ArrayLike<number>, on?: boolean): Subd;
  extrude(faces: ArrayLike<number>, distance: number): Subd;
  inset(faces: ArrayLike<number>, amount: number, individual?: boolean): Subd;
  /** A new cage with `faces` subdivided once by the Catmull-Clark rules (the whole cage when no faces are given): each face becomes quads round a new point, and an unpicked face beside them takes the new edge points as corners. The whole cage keeps its smooth surface exactly. The new cage selects the new faces. */
  subdivide(faces?: ArrayLike<number>): Subd;
  insertLoop(edge: SubdEdge, at?: number): Subd;
  /** Empty when `edge` is not an edge of the cage. */
  edgeLoop(edge: SubdEdge): SubdEdge[];
  mirrorOn(axis: SubdAxis): Subd;
  mirrorOff(): Subd;
  full(): Subd;
  /** `levels` 1 to 6, 3 by default. */
  smoothMesh(levels?: number): SubdMesh;
  /** Null when nothing is near (not an error); a point that is not finite throws. */
  pick(point: Point3, kind: 'vertex' | 'face'): number | null;
  pick(point: Point3, kind: 'edge'): SubdEdge | null;
  /** `g1Angle` in radians, 0.1 degrees by default; `maxLevels` 2 to 7, 7 by default; `pack` true by default (a box cage is six faces). */
  toSolid(tolerance?: number, g1Angle?: number, maxLevels?: number, pack?: boolean): { solid: Solid; report: SubdReport };
}
export type SketchEntityKind = 'point' | 'line' | 'circle' | 'arc' | 'free_curve' | 'ellipse' | 'elliptical_arc' | 'fitted_spline' | 'text' | 'equation_curve'
  | 'parabola' | 'surface' | 'text_box' | 'text_path' | 'image';
/** A text box's alignment across (`Sketch.addTextBox`). */
export type SketchHAlign = 'left' | 'centre' | 'right';
/** A text box's alignment up (`Sketch.addTextBox`). */
export type SketchVAlign = 'top' | 'middle' | 'bottom';
/** `NurbsCurve.fromEquation`'s and `Profile.equation`'s options: the range `t` (default [0, 1]), the names the formulas read, the fit's tolerance (1e-4), degree (3), `closed` (null: where the ends meet), the most samples (null or 0: 5000) and the variable's name ('t'). */
export interface EquationOptions {
  t?: [number, number];
  params?: Record<string, number> | Map<string, number> | null;
  tolerance?: number | null;
  degree?: number;
  closed?: boolean | null;
  maxPoints?: number | null;
  var?: string;
}
export type SketchConstraintKind =
  | 'coincident' | 'point_on_line' | 'point_on_circle' | 'horizontal' | 'vertical' | 'parallel' | 'perpendicular'
  | 'collinear' | 'tangent' | 'tangent_at_end' | 'concentric' | 'equal_length' | 'equal_radius' | 'midpoint'
  | 'symmetric' | 'fix' | 'distance' | 'point_line_distance' | 'line_distance' | 'circle_line_distance'
  | 'circle_distance' | 'horizontal_distance' | 'vertical_distance' | 'length' | 'angle' | 'radius' | 'diameter'
  | 'smooth' | 'translated' | 'rotated' | 'concentric_distance' | 'major_radius' | 'minor_radius'
  | 'on_surface' | 'parallel_to_surface' | 'perpendicular_to_surface' | 'surface_distance' | 'centreline_distance'
  | 'rho' | 'tangent_distance' | 'placed';
/** A regular polygon (`Sketch.addPolygonAt`): side `k` runs corner `k` to corner `k + 1`; `feature` its feature id (`Sketch.feature`, `setCount`). */
export interface SketchPolygon { centre: number; circumcircle: number; incircle: number; corners: number[]; sides: number[]; feature: number; }
/** A chamfer (`Sketch.chamfer`, `chamferAngle`): the new `line`, its end `points` (on `a`, on `b`), the old `corner`, the two driving `dimensions`. */
export interface SketchChamfer { line: number; points: [number, number]; corner: number; dimensions: [number, number]; }
/** A fillet (`Sketch.fillet`): the new `arc`, its tangent `points` (on `a`, on `b`), its `centre`, the old `corner`, the two `tangents` holding the arc at its joints and the driving `radius` dimension. */
export interface SketchFillet { arc: number; points: [number, number]; centre: number; corner: number; tangents: [number, number]; radius: number; }
/** A sketch pattern: `copies[j]` is copy j's entity ids in the order given, `steps` the construction step lines, `dimensions` the driving ones, `feature` its feature id (`Sketch.feature`, `setCount`). */
export interface SketchPattern { copies: number[][]; steps: number[]; dimensions: number[]; feature: number; }
/** A sketch feature's kind (`Sketch.featureKind`). */
export type SketchFeatureKind = 'circular' | 'rectangular' | 'polygon';
/** `Sketch.mirror`'s answer: one copy per source entity, in order, and the constraints holding them. */
export interface SketchMirror { copies: number[]; constraints: number[]; }
/** A straight slot (`Sketch.addSlotAt`, `addSlotCentreAt`, `addSlotOverallAt`): its two arc `centres`, the construction `centreline`, the two cap `arcs` (about centre 0, then 1), the two `sides`, and its other `points`. */
export interface SketchSlot { centres: [number, number]; centreline: number; arcs: [number, number]; sides: [number, number]; points: number[]; }
/** An arc slot (`Sketch.addArcSlotAt`, `addArcSlotThroughAt`): its `centre`, the centreline's `ends`, the construction `centreline` arc, the `outer` and `inner` arcs and the two `caps` (start, end). */
export interface SketchArcSlot { centre: number; ends: [number, number]; centreline: number; outer: number; inner: number; caps: [number, number]; }
/** A circle tangent to curves (`Sketch.addCircleTwoTangents`, `addCircleThreeTangents`): one tangent per curve, in order; `radius` the driving dimension for two tangents, null for three. */
export interface SketchTangentCircle { centre: number; circle: number; tangents: number[]; radius: number | null; }
/** An offset (`Sketch.offset`): `copies[k][i]` is side k's copy of curve i (the positive side first), the construction `connectors`, the offset `dimensions` (the first named `offsetN` and driving). */
export interface SketchOffset { copies: number[][]; connectors: number[]; dimensions: number[]; }
export type SketchSense = 'auto' | 'positive' | 'negative';
export type SketchEnd = 'start' | 'end';
export type SketchStatus = 'converged' | 'conflicting' | 'diverged';
export type SketchState = 'under' | 'full' | 'over';
/** What a solve did; `ids` the constraints a conflict ran into, or the worst of a diverged solve (empty when it converged). */
export class SolveReport {
  private constructor();
  status: SketchStatus; iterations: number; maxResidual: number; ids: number[];
  readonly converged: boolean;
}
/** One independent part of a diagnosed sketch. */
export class PartDof {
  private constructor();
  params: number; free: number; state: SketchState;
  constraints: number[]; redundant: number[]; conflicting: number[]; freeEntities: number[];
}
/** A sketch's degrees of freedom (`Sketch.diagnose`), whole and per independent part. */
export class Dof {
  private constructor();
  free: number; state: SketchState;
  redundant: number[]; conflicting: number[]; freeEntities: number[]; parts: PartDof[];
}
/**
 * A 2D sketch of points, lines, circles, arcs and free curves held by geometric constraints and
 * dimensions, solved on request. Ids are numbers; a refusal throws `BuildError` whose `ids` name
 * what it ran into. `close()` frees it; so does a `using` block or the garbage collector.
 */
export class Sketch {
  constructor();
  static fromProfile(profile: Profile, infer?: boolean, tolerance?: number): Sketch;
  readonly closed: boolean;
  close(): void;
  [Symbol.dispose](): void;
  addPoint(x: number, y: number): number;
  addLine(a: number, b: number): number;
  addCircle(centre: number, r: number): number;
  addArc(centre: number, start: number, end: number): number;
  addBezier(start: number, c1: Point2, c2: Point2, to: Point2): number;
  addConic(start: number, control: Point2, to: Point2, weight: number): number;
  /** `weights` null for a plain B-spline, or one per control point counting the start. */
  addNurbs(start: number, points: Iterable<Point2>, knots: ArrayLike<number>, degree?: number, weights?: ArrayLike<number> | null): number;
  /** `[corners, sides]`, four ids each. */
  addRectAt(a: Point2, b: Point2): [number[], number[]];
  /** A circle of radius `r` about a new centre point: `[centre, circle]`. */
  addCircleAt(centre: Point2, r: number): [number, number];
  /** A counter-clockwise arc about a new centre point between two new points: `[centre, start, end, arc]`. */
  addArcAt(centre: Point2, start: Point2, end: Point2): [number, number, number, number];
  /** An ellipse about the point `centre`, its major radius to the point `major`, its minor to the point `minor`. */
  addEllipse(centre: number, major: number, minor: number): number;
  /** Counter-clockwise from the point `start` to the point `end` on the ellipse of `centre`, `major`, `minor`. */
  addEllipticalArc(centre: number, major: number, minor: number, start: number, end: number): number;
  /** Through the points `points` (at least 2); a handle null for a natural end. */
  addFittedSpline(points: Iterable<number>, startHandle?: number | null, endHandle?: number | null): number;
  /** From the point `anchor` with the point `top` above it; `font` null for the built-in one. */
  addText(anchor: number, top: number, text: string, font?: string | null): number;
  /** A piece of the parabola with vertex `vertex` and focus `focus` from the point `start` to the point `end` (kind 'parabola'). */
  addParabola(vertex: number, focus: number, start: number, end: number): number;
  /** `text` in lines inside the box with corners at the points `corner` and `opposite`, `height` (default 1) a capital's height (kind 'text_box'). */
  addTextBox(corner: number, opposite: number, text: string, font?: string | null, height?: number, halign?: SketchHAlign, valign?: SketchVAlign): number;
  /** `text` along the sketch curve `curve`, on its left; `fit` spreads it over the whole curve (kind 'text_path'). */
  addTextPath(curve: number, text: string, font?: string | null, height?: number, fit?: boolean): number;
  /** A reference image `width` x `height` pixels (`rgba` four bytes a pixel, rows top first) with its bottom edge from the point `origin` to the point `along` (kind 'image'). */
  addImage(origin: number, along: number, rgba: Uint8Array | ArrayLike<number>, width: number, height: number): number;
  /** The image's `[width, height]` in pixels. */
  imageSize(id: number): [number, number];
  /** The image's pixels, rows top first. */
  imageRgba(id: number): Buffer;
  /** The image's corners in space on the plane of `frame`: bottom-left, bottom-right, top-right, top-left, 12 numbers. */
  imageCorners(id: number, frame: FrameLike): number[];
  /** `[centre, major, minor, ellipse]`. */
  addEllipseAt(centre: Point2, major: Point2, minor: number): [number, number, number, number];
  /** `[centre, major, minor, start, end, arc]`. */
  addEllipticalArcAt(centre: Point2, major: Point2, minor: number, start: Point2, end: Point2): [number, number, number, number, number, number];
  /** `[spline, startHandle, endHandle, points]`, a handle null where absent. */
  addFittedSplineAt(points: Iterable<Point2>, startHandle?: Point2 | null, endHandle?: Point2 | null): [number, number | null, number | null, number[]];
  /** `angle` in radians: `[anchor, top, text]`. */
  addTextAt(anchor: Point2, size: number, text: string, angle?: number, font?: string | null): [number, number, number];
  /** A rigid curve from the formulas `x`, `y` (angles in radians) over `t`: `[start, end, curve]`. `params` numbers or `"=expression"` text over the sketch's parameters. */
  addEquationCurveAt(x: string, y: string, options?: { t?: [number, number]; params?: Record<string, number | string> | Map<string, number | string> | null; var?: string; tolerance?: number }): [number, number, number];
  /** `[start, end]`, null where the spline has none. */
  splineHandles(id: number): [number | null, number | null];
  text(id: number): string;
  /** '' for the built-in font. */
  textFont(id: number): string;
  setText(id: number, text: string): void;
  addSlotAt(a: Point2, b: Point2, width: number): SketchSlot;
  addSlotCentreAt(centre: Point2, end: Point2, width: number): SketchSlot;
  addSlotOverallAt(a: Point2, b: Point2, width: number): SketchSlot;
  addArcSlotAt(centre: Point2, start: Point2, end: Point2, width: number): SketchArcSlot;
  addArcSlotThroughAt(start: Point2, through: Point2, end: Point2, width: number): SketchArcSlot;
  addCircleTwoTangents(a: number, b: number, r: number, hint: Point2): SketchTangentCircle;
  addCircleThreeTangents(a: number, b: number, c: number, hint: Point2): SketchTangentCircle;
  /** `[point, second]`: the new joint point and the new piece. */
  split(curve: number, at: Point2): [number, number];
  /** The pieces, in order (C's `sketch_break`). */
  breakCurve(curve: number, near: Point2): number[];
  /** The pieces left, in order (maybe none). */
  trim(curve: number, near: Point2): number[];
  /** `[point, target, constraint]`. */
  extend(curve: number, end?: SketchEnd): [number, number, number];
  offset(curves: Iterable<number>, distance: number, twoSided?: boolean): SketchOffset;
  /** A regular polygon of `sides` (3 to 1024, or an `'=expression'`), corner 0 at `vertex`. */
  addPolygonAt(centre: Point2, vertex: Point2, sides: number | string): SketchPolygon;
  chamfer(a: number, b: number, da: number, db: number): SketchChamfer;
  /** `angle` in radians. */
  chamferAngle(a: number, b: number, da: number, angle: number): SketchChamfer;
  /** `radius` a number or an `'=expression'`. */
  fillet(a: number, b: number, radius: number | string): SketchFillet;
  /** Each count a number or an `'=expression'`. */
  patternRectangular(entities: Iterable<number>, d1: Point2, n1: number | string, d2?: Point2, n2?: number | string): SketchPattern;
  /** `count` a number or an `'=expression'`; `step` a number in radians or an `'=expression'` in radians too. */
  patternCircular(entities: Iterable<number>, centre: number, count: number | string, step: number | string): SketchPattern;
  /** The live feature ids (patterns and polygons), in the order they were made. */
  features(): number[];
  featureKind(feature: number): SketchFeatureKind;
  /** The feature as it is now, as its verb returned it. */
  feature(feature: number): SketchPolygon | SketchPattern;
  /** `which` 0 (circular count, polygon sides, rectangular n1) or 1 (rectangular n2). */
  count(feature: number, which?: number): number;
  /** Without its `=`; null for a number. */
  countExpression(feature: number, which?: number): string | null;
  /** `value` a number or an `'=expression'`; a change rebuilds the copies with new ids. */
  setCount(feature: number, which: number, value: number | string): SolveReport;
  mirror(entities: Iterable<number>, line: number): SketchMirror;
  /** The new constraint ids. */
  autoConstrain(tolerance?: number, dimensions?: boolean): number[];
  kind(id: number): SketchEntityKind;
  entities(): number[];
  point(id: number): [number, number];
  setPoint(id: number, x: number, y: number): void;
  radius(id: number): number;
  setRadius(id: number, r: number): void;
  centre(id: number): number;
  ends(id: number): number[];
  setConstruction(id: number, on?: boolean): void;
  isConstruction(id: number): boolean;
  isReference(id: number): boolean;
  removeEntity(id: number): number[];
  reference(other: Sketch, entity: number): number;
  updateReference(id: number, other: Sketch): SolveReport;
  /** `solid`'s `edges` projected onto the plane of `frame` as fixed geometry: one entity id an edge. */
  projectEdges(solid: Solid, edges: Iterable<number | Edge>, frame: FrameLike, construction?: boolean): number[];
  /** Every boundary edge of `solid`'s `faces` projected as `projectEdges`. */
  projectFaces(solid: Solid, faces: Iterable<number>, frame: FrameLike, construction?: boolean): number[];
  /** Where the plane of `frame` cuts `solid`, as fixed geometry. */
  intersectPlane(solid: Solid, frame: FrameLike, construction?: boolean, tolerance?: number | null): number[];
  /** `solid`'s face `face` as a fixed surface entity (kind 'surface') in the plane of `frame`. */
  referenceFace(solid: Solid, face: number, frame: FrameLike): number;
  /** The outline of `solid`'s `faces` (null: every face) seen along the normal of `frame`, as fixed geometry. */
  projectSilhouette(solid: Solid, frame: FrameLike, faces?: Iterable<number> | null, construction?: boolean, tolerance?: number | null): number[];
  /** Where `solid`'s `edges` pierce the plane of `frame`, as fixed points. */
  pierceEdges(solid: Solid, edges: Iterable<number | Edge>, frame: FrameLike): number[];
  /** A block named `name` of `entities` about the point `base`: its id. */
  defineBlock(name: string, entities: Iterable<number>, base: number): number;
  /** An instance of `block` at (`x`, `y`) turned by `angle` radians: `[at, dir, copies...]`. */
  insertBlock(block: number, x: number, y: number, angle?: number): number[];
  blocks(): number[];
  blockName(block: number): string;
  /** `[base, entities...]`. */
  blockDefinition(block: number): number[];
  blockInstanceCount(block: number): number;
  /** `[at, dir, copies...]`. */
  blockInstance(block: number, index: number): number[];
  coincident(a: number, b: number): number;
  pointOnLine(point: number, line: number): number;
  pointOnCircle(point: number, circle: number): number;
  horizontal(a: number, b: number): number;
  vertical(a: number, b: number): number;
  parallel(a: number, b: number): number;
  perpendicular(a: number, b: number): number;
  collinear(a: number, b: number): number;
  tangent(a: number, b: number, sense?: SketchSense): number;
  tangentAtEnd(curve: number, other: number, end?: SketchEnd): number;
  concentric(a: number, b: number): number;
  equalLength(a: number, b: number): number;
  equalRadius(a: number, b: number): number;
  midpoint(point: number, line: number): number;
  symmetric(a: number, b: number, about: number): number;
  fix(entity: number): number;
  smooth(a: number, b: number): number;
  translated(a: number, b: number, from: number, to: number): number;
  rotated(a: number, b: number, centre: number, from: number, to: number): number;
  /** A point, or a line on a planar face, on the surface entity `surface`. */
  onSurface(entity: number, surface: number): number;
  parallelToSurface(line: number, surface: number): number;
  perpendicularToSurface(line: number, surface: number): number;
  /** A block's hold: `b = at + R(a - base)`. */
  placed(a: number, b: number, base: number, at: number, dir: number): number;
  /** `value` a number, or an `'=expression'` evaluated before every solve; `name` names the dimension. */
  distance(a: number, b: number, value: number | string, driving?: boolean, name?: string | null): number;
  pointLineDistance(point: number, line: number, value: number | string, driving?: boolean, sense?: SketchSense, name?: string | null): number;
  lineDistance(a: number, b: number, value: number | string, driving?: boolean, sense?: SketchSense, name?: string | null): number;
  circleLineDistance(circle: number, line: number, value: number | string, driving?: boolean, sense?: SketchSense, name?: string | null): number;
  circleDistance(a: number, b: number, value: number | string, driving?: boolean, name?: string | null): number;
  horizontalDistance(a: number, b: number, value: number | string, driving?: boolean, name?: string | null): number;
  verticalDistance(a: number, b: number, value: number | string, driving?: boolean, name?: string | null): number;
  length(line: number, value: number | string, driving?: boolean, name?: string | null): number;
  /** A number in radians, or an `'=expression'` in radians too. */
  angle(a: number, b: number, value: number | string, driving?: boolean, name?: string | null): number;
  /** The RADIUS dimension (kind 'radius'); `radius(id)` reads a radius. */
  radiusOf(circle: number, value: number | string, driving?: boolean, name?: string | null): number;
  diameter(circle: number, value: number | string, driving?: boolean, name?: string | null): number;
  /** `b`'s radius less `a`'s (signed), the two held concentric. */
  concentricDistance(a: number, b: number, value: number | string, driving?: boolean, name?: string | null): number;
  majorRadius(ellipse: number, value: number | string, driving?: boolean, name?: string | null): number;
  minorRadius(ellipse: number, value: number | string, driving?: boolean, name?: string | null): number;
  surfaceDistance(entity: number, surface: number, value: number | string, driving?: boolean, sense?: SketchSense, name?: string | null): number;
  /** Twice the point's distance from the line `axis`: a revolve's diameter. */
  centrelineDistance(point: number, axis: number, value: number | string, driving?: boolean, sense?: SketchSense, name?: string | null): number;
  /** A conic free curve's rho, between 0 and 1. */
  rho(conic: number, value: number | string, driving?: boolean, name?: string | null): number;
  /** To the circle's near (`sense` 'positive', the default) or far ('negative') tangent. */
  tangentDistance(entity: number, circle: number, value: number | string, driving?: boolean, sense?: SketchSense, name?: string | null): number;
  constraints(): number[];
  constraintKind(id: number): SketchConstraintKind;
  constraintRefs(id: number): number[];
  /** Null for a constraint that is not a dimension. */
  constraintValue(id: number): number | null;
  constraintDriving(id: number): boolean;
  constraintSense(id: number): SketchSense;
  constraintEnd(id: number): SketchEnd;
  isJointTangent(id: number): boolean;
  remove(id: number): void;
  setValue(id: number, value: number): SolveReport;
  setDriving(id: number, driving: boolean): SolveReport;
  measure(id: number): number;
  setDimensionName(id: number, name: string | null): void;
  /** Null when the dimension has none (or `id` is not a dimension). */
  dimensionName(id: number): string | null;
  /** `=` optional; null clears it. */
  setExpression(id: number, text: string | null): SolveReport;
  /** Without its `=`; null when it has none. */
  expression(id: number): string | null;
  setParam(name: string, value: number | string): SolveReport;
  removeParam(name: string): void;
  /** Each a number, or an expression's text with its `=`. */
  params(): Record<string, number | string>;
  rename(from: string, to: string): void;
  save(): string;
  static load(text: string): Sketch;
  solve(): SolveReport;
  /** `moves` a `Map` or a plain object of point id to its `[x, y]` target. */
  drag(moves: Map<number, Point2> | Record<number, Point2>): SolveReport;
  diagnose(): Dof;
  profiles(tolerance?: number): Profile[];
  openChains(tolerance?: number): Profile[];
  /** Hatches the closed region round the point `at` (SOLIDWORKS' CreateRegionHatch), found again whenever it is read; its index. Throws `sketch_add_region_hatch: ...`. */
  addRegionHatch(at: Point2, pattern?: string, angle?: number, scale?: number, pat?: string | null): number;
  /** Hatches the region the closed loops of the curves `curves` make (SOLIDWORKS' CreateBoundaryHatch); its index. Throws `sketch_add_boundary_hatch: ...`. */
  addBoundaryHatch(curves: Iterable<number>, pattern?: string, angle?: number, scale?: number, pat?: string | null): number;
  /** How many hatches this sketch holds. */
  hatchCount(): number;
  /** Hatch `index` as it stands now, in the sketch plane, curves joined within `tolerance` (null: the sketch's own); throws `sketch_hatch: ...`. */
  hatch(index: number, tolerance?: number | null): Hatch;
  /** Takes hatch `index` away; the ones after it move down one. */
  removeHatch(index: number): void;
}
/** One place two curves meet: a point (start equals end; touch where tangent) or a run from start to end. */
export class Hit {
  private constructor();
  run: boolean; touch: boolean; start: number[]; end: number[];
  aStart: Spot; aEnd: Spot; bStart: Spot; bEnd: Spot;
}

// ---- the document: a node graph of constructive verbs, with parameters and a history --------

/** What an edit changed: the ids added, changed and removed, and the parameter names touched. */
export interface ChangedSet { added: string[]; changed: string[]; removed: string[]; params: string[]; [key: string]: any }
/** One node's status after an evaluation. */
export interface NodeStatus { id: string; state: 'ok' | 'error' | 'blocked' | 'pending' | 'rolled_back'; [key: string]: any }
/** A linked component or jig against its source file: `checkLinks`' entries (`updateLinks` adds `updated`). */
export interface LinkStatus { name: string; what: 'component' | 'jig'; path: string; auto_update: boolean; status: 'up_to_date' | 'changed' | 'missing' | 'unreadable'; hash: string; source_hash?: string; message?: string; version?: string; source_version?: string; updated?: boolean; at?: string[]; resolved?: string }
/** What `updateLinks` did: the check entries after the update, and the changed set, as `apply` returns it. */
export interface LinksUpdate { links: LinkStatus[]; changed: Record<string, any> }
/** A node the evaluation left in error or blocked. */
export interface NodeError { id: string; state: string; message: string; [key: string]: any }
/** One node kind: its `name`, `inputs`, `output`, `cost` and `help`. */
export interface NodeKind { name: string; [key: string]: any }
/** A node's fields for `Document.add`/`set`: numbers, `"=expressions"`, other nodes' ids, lists and records; `id`, `name` and `message` (the commit's, not a field) as the methods say. */
export type NodeFields = { [field: string]: any };
/** A custom table's cell: a number (document units), text, a boolean or a point's numbers. */
export type TableCell = number | string | boolean | number[];
/** A custom table as the model filled it (`Document.table`): its title, its column names (`qty` last where it groups) and one array of cells per row, in column order. */
export interface Table { title: string; columns: string[]; rows: TableCell[][] }
/** `Document.addTable`'s rows and layout: `solids` (one row per node), or `rows` (a selection's name, or a `Query`, its JSON text or object, run on `body`); `title`, `group` (identical rows merged, a `qty` column appended), `sort` (a column name). */
export interface TableOptions extends NodeFields { solids?: string | string[]; rows?: string | Query | object; body?: string; title?: string; group?: boolean; sort?: string }
/** The synchronous body of `Document.batch`/`preview`: the ops it applies are the scope's; what it returns is returned. */
export type DocumentBody = () => any;

/** One commit of a `Document`'s history. Frozen. */
export class Commit {
  private constructor();
  /** Its id; `c0` is the root. */
  readonly id: string;
  /** The ids of the commits it follows. */
  readonly parents: readonly string[];
  /** The message it was recorded with; null when not set. */
  readonly message: string | null;
  /** Who recorded it; null when not set. */
  readonly author: string | null;
  /** When it was recorded; null when not set. */
  readonly time: string | null;
  /** The ops it applied, each as the record that was sent. */
  readonly ops: readonly { [key: string]: any }[];
}

/** `Document.params`: the parameters, name to value (a number, or an `"=expression"`), shaped like a `Map`. Each read asks the document. */
export class DocumentParams {
  private constructor();
  /** The parameter's value, or undefined when there is none of that name. */
  get(name: string): number | string | undefined;
  has(name: string): boolean;
  /** Sets (or adds) a parameter: a `param` op, one commit. Null is refused: `delete` it instead. */
  set(name: string, value: number | string): this;
  /** Removes a parameter, one commit: false when there was none; a parameter a node reads is refused. */
  delete(name: string): boolean;
  keys(): string[];
  readonly size: number;
  /** Every parameter as a plain object, name to value. */
  toObject(): { [name: string]: number | string };
}

/**
 * A model as data: a graph of nodes, each a blacksmith verb reading other nodes by id, with
 * named parameters, evaluated incrementally, and edited by ops that are undoable and branch.
 * Saves as JSON text and loads back to the same document. A refused op throws `BuildError` with
 * the reason, and the document is unchanged. `close()` frees it; so does leaving a `using` block
 * or the garbage collector. One thread at a time.
 */
export class Document {
  /** An empty document counting lengths in `units` (`mm`, `cm`, `m`, `in` or `ft`). */
  constructor(units?: string);
  /** The document `save` wrote as `text`. */
  static load(text: string): Document;
  /** The document saved in the file at `path`. */
  static open(path: string): Document;
  /** Every node kind the library knows. */
  static kinds(): NodeKind[];
  /** An empty building document: the blacksmith kinds and the `bim.*` ones, with a hidden `bim.project` node. */
  static newBim(units?: string): Document;
  /** A saved building document, opened with the `bim.*` kinds. */
  static loadBim(text: string): Document;
  /** The building document saved in the file at `path`. */
  static openBim(path: string): Document;
  /** Every node kind a building document knows. */
  static bimKinds(): NodeKind[];
  /**
   * The building as IFC text; with `path`, also written to that file. `timestamp` (Unix seconds)
   * defaults to now. A refusal throws `BuildError` (one `node: reason` a line) with `refusals`,
   * `[node | null, reason]` pairs, and writes no file.
   */
  exportIfc(path?: string | null, options?: { schema?: string; geometry?: string; timestamp?: number | null; name?: string }): string;
  readonly closed: boolean;
  close(): void;
  [Symbol.dispose](): void;
  /** `Document(closed)`, or the branch and head. */
  toString(): string;
  /** The document as JSON text; with `path`, also written to that file. */
  save(path?: string | null): string;
  /** Applies one op (a record or its JSON text), one commit with `message`; the changed set. */
  apply(op: string | { [key: string]: any }, message?: string | null): ChangedSet;
  /** A new node of `kind` with `fields`, one commit; its id. */
  add(kind: string, fields?: NodeFields): string;
  /** A `solid.body` (`sheet.body` with `sheet`) node holding `solid` exactly; its id. */
  addSolid(solid: Solid, fields?: NodeFields & { sheet?: boolean }): string;
  /** A `profile.path` node holding `profile` exactly; its id. */
  addProfile(profile: Profile, fields?: NodeFields): string;
  /** A named selection: a `selection` node `name` holding `query` (a `Query`, its JSON text or the object it parses to) on node `body`. A face, edge or vertex field of a feature written as `name` takes the query, resolved afresh on that feature's solid, which must be `body` or built from it. Its id (`name`). */
  addSelection(name: string, body: string, query: Query | string | object, fields?: NodeFields): string;
  /** The faces, edges or vertices selection `name` picks on its body, by index, ascending (empty where it picks none). Evaluates first. */
  selection(name: string): number[];
  /** A custom table: a `table` node `name` the model fills and rebuilds, `columns` (an object in key order, a `Map` or `[name, value]` pairs) each an `'=expression'` of the row's values, a number or text. Its id (`name`). */
  addTable(name: string, columns: { [column: string]: string | number } | Map<string, string | number> | [string, string | number][], options?: TableOptions): string;
  /** Table `name` as the model filled it. Evaluates first; throws `BuildError` for a node with no value or one that is no table. */
  table(name: string): Table;
  /** Table `name` as CSV, each line ended `\r\n`. Evaluates first; throws `BuildError` (`document_table_csv: ...`) for a node with no value or one that is no table. */
  tableCsv(name: string): string;
  /** Sets `fields` of node `id`, one commit (`message` is the commit's); the changed set. */
  set(id: string, fields: NodeFields): ChangedSet;
  /** Removes node `id`; refused while another node reads it, unless `cascade`. */
  remove(id: string, options?: { cascade?: boolean; message?: string | null }): ChangedSet;
  /** Gives node `id` the display name `name` (null clears it). */
  rename(id: string, name: string | null, message?: string | null): ChangedSet;
  readonly params: DocumentParams;
  /** The ops `body` applies are recorded as one commit; an error rolls them back and is thrown on. `body` is synchronous; its result is returned. */
  batch(message: string | null | undefined, body: DocumentBody): any;
  batch(body: DocumentBody): any;
  /** The ops `body` applies evaluate but are never recorded, and are taken back on leaving. */
  preview(body: DocumentBody): any;
  /** One drag frame: `op` applied unrecorded after taking back the last frame; the changed set relative to before the drag. */
  previewFrame(op: string | { [key: string]: any }): ChangedSet;
  /** Takes back an open drag (or preview); the changed set of doing so. */
  endPreview(): ChangedSet;
  /** Takes back the head commit; false when there was nothing to take back. */
  undo(): boolean;
  /** Puts back the commit `undo` took back; false when there was nothing to put back. */
  redo(): boolean;
  readonly canUndo: boolean;
  readonly canRedo: boolean;
  /** The current branch's name, or null when the head is detached. */
  readonly branch: string | null;
  /** Every branch, name to the id of its tip commit. */
  readonly branches: { [name: string]: string };
  /** A new branch; without `at` it starts at the head and the document switches onto it. */
  branchNew(name: string, at?: string | null): void;
  /** Moves the head to the branch of that name, else to the commit of that id. */
  switch(nameOrCommitId: string): void;
  branchRename(old: string, name: string): void;
  branchDelete(name: string): void;
  tips(): Commit[];
  log(branch?: string | null): Commit[];
  readonly head: Commit;
  evaluate(options?: { cheapOnly?: boolean } & CancelOptions): NodeStatus[];
  /** `evaluate`, every kernel call's progress heard as `(node, phase, done, total)`: `node` the id of the node being built. */
  evaluateWith(progress: DocumentProgress | null, options?: { cheapOnly?: boolean } & CancelOptions): NodeStatus[];
  errors(): NodeError[];
  /**
   * The last evaluation as `Diagnostics`, in document order, each naming its node: `node_error`,
   * `node_blocked` and `cancelled` errors, `node_suppressed` and `node_rolled_back` info. Does not
   * evaluate: a document never evaluated has none.
   */
  diagnostics(): Diagnostics;
  /** Node `id`'s value, parsed; throws `BuildError` for a node with none. */
  value(id: string): any;
  /** `text` (an expression, its `=` optional) evaluated against the document as it is, parsed; `params` overrides parameters for this call only. Throws `BuildError` (`document_eval: ...`). */
  eval(text: string, params?: { [name: string]: unknown } | string | null): any;
  /** What node `id` evaluated to, by its kind: a `Solid`, a `Profile`, an array of `Profile`, a `NurbsCurve`, a `Subd`, an array of these, or a value; null for no such node or one that failed. */
  result(id: string): any;
  /** A counter that moves with every change to the document's state, never with an evaluation, a save or a read; 1 for a new or loaded document. */
  readonly revision: number;
  /** The rollback marker: the nodes before this position are evaluated, the rest `rolled_back`; null for no marker. */
  readonly rollback: number | null;
  /** Moves the rollback marker to position `at`, or just after node `after`; with neither, takes it away. One undoable commit, as `apply`. */
  rollTo(at?: number | null, options?: { after?: string | null; message?: string | null }): ChangedSet;
  /** The nodes as `save` writes them: all in document order, or those `ids` names, in that order. */
  nodes(ids?: Iterable<string> | null): Array<Record<string, any>>;
  /** The ids node `id` reads (with `transitive`, however far), in document order. */
  inputs(id: string, transitive?: boolean): string[];
  /** The ids of the nodes that read node `id` (with `transitive`, however far). */
  readers(id: string, transitive?: boolean): string[];
  /** Node `id`'s sketch curve or profiles as rational cubic Béziers, sixteen numbers each, optionally carried onto `frame`. */
  resultBeziers(id: string, frame?: ArrayLike<number> | null): Float64Array;
  /** App `app`'s own data about the document, or null when it keeps none. */
  meta(app: string): any;
  /** Every configuration (name, params overrides, suppressed and hidden nodes, material, label, ...), in document order. */
  configurations(): Array<Record<string, any>>;
  /** The document's own physical materials by name, as the `material` ops set them. */
  materials(): { [name: string]: { name?: string; density: number; [figure: string]: any } };
  /** Feature-tree folder `name`, made if new, holding the nodes `entries` besides those it holds (each leaves the folder it was in), inside folder `parent` when given. Organisation only; one commit. */
  addFolder(name: string, entries?: string | Iterable<string>, parent?: string | null, message?: string | null): ChangedSet;
  /** Suppresses folder `name` (or, `suppressed` false, brings it back): evaluation leaves out every node in it and in its folders; the nodes' own flags are untouched. */
  suppressFolder(name: string, suppressed?: boolean, message?: string | null): ChangedSet;
  /** Marks folder `name` shown closed (or open): a flag for the application, never read by evaluation. */
  collapseFolder(name: string, collapsed?: boolean, message?: string | null): ChangedSet;
  /** Removes folder `name`; its nodes and folders go to the folder it sat in. */
  removeFolder(name: string, message?: string | null): ChangedSet;
  /** Moves node `id` before node `before`, after node `after`, or to position `at` (give one). Throws a `BuildError` naming the dependency when it would go above something it reads or below a node reading it. */
  move(id: string, options?: { before?: string | null; after?: string | null; at?: number | null; message?: string | null }): ChangedSet;
  /** The feature tree in document order: nodes and folders (a folder has `folder`, not `id`). */
  tree(): FeatureTreeItem[];
  /** The document as the active configuration makes it. */
  configuration(): { name: string | null; params: Record<string, any>; suppressed: string[]; hidden: string[]; material: any; label: any };
  /** Every linked component against its source file (paths relative to `baseDir`, null: the current folder), in name order. */
  checkLinks(baseDir?: string | null): LinkStatus[];
  /** Replaces linked copies from their source files, one commit: `name`'s link only (throws when its source is missing), or every changed link; `autoOnly`: only links with `auto_update`. */
  updateLinks(baseDir?: string | null, name?: string | null, autoOnly?: boolean, message?: string | null): LinksUpdate;
  /** `checkLinks` with the sources handed in: `{path: text or null}` (or its JSON text). */
  checkLinksFrom(sources: string | Record<string, string | null>): LinkStatus[];
  /** `updateLinks` with the sources handed in, as `checkLinksFrom` takes them. */
  updateLinksFrom(sources: string | Record<string, string | null>, name?: string | null, autoOnly?: boolean, message?: string | null): LinksUpdate;
  /** `updateLinks` through nested components too, bottom up, one commit; a cycle throws. Nested entries carry `at` and `resolved`. */
  updateLinksDeep(baseDir?: string | null, name?: string | null, autoOnly?: boolean, message?: string | null): LinksUpdate;
  /** `updateLinksDeep` with the sources handed in: a nested link's keyed by its `resolved` path. */
  updateLinksDeepFrom(sources: string | Record<string, string | null>, name?: string | null, autoOnly?: boolean, message?: string | null): LinksUpdate;
  /** Node `id` as the last evaluation left it: health, state, parents, children, bodies, `traced`, and its `faces`/`edges` provenance. Throws for an id that is no node. */
  feature(id: string): Record<string, any>;
  /** Which node made each face and edge of node `id`'s result: `{faces: [{created, modified}], edges: [...]}`. Throws until evaluated. */
  owners(id: string): { faces: Array<{ created: string; modified: string }>; edges: Array<{ created: string; modified: string }> };
  /** Node `id`'s definition: `{id, kind, ..., args: [{name, role, type, written, value}]}`. */
  definition(id: string): { id: string; kind: string; args: Array<Record<string, any>>; [key: string]: any };
  /** Writes node `id`'s arguments back, one commit: `{name: value | null}` (or JSON text), the definition's `args` list, or the whole definition. Throws for an argument the kind lacks. */
  setDefinition(id: string, args: string | Record<string, any> | Array<Record<string, any>>, message?: string | null): ChangedSet;
  /** `op` tried on a scratch copy, the nodes `ids` names evaluated; their results are the probe's until `end()`. With `body`, ended on leaving and `body`'s return returned. */
  probe(op: string | Record<string, unknown>, ids: Iterable<string>): { statuses: NodeStatus[]; end(): void };
  probe<T>(op: string | Record<string, unknown>, ids: Iterable<string>, body: (statuses: NodeStatus[]) => T): T;
}

// ---- CAM: tools, stock and a job -------------------------------------------------------

/** A cutter: Grbl tool `number` (1 to 255, the `T` word), `diameter` and `fluteLength` in
 * mm, `feed` and `plunge` in mm/min, `rpm` its spindle speed, ramping into its cuts at
 * `rampAngle` radians. Immutable; a job keeps its own copy. */
export class Tool {
  private constructor();
  /** The library's own ramp angle, 3 degrees in radians (0.05235987755982988). */
  static readonly DEFAULT_RAMP_ANGLE: number;
  /** A flat end mill. Throws for a `number` outside 1..255, a size, feed or speed not
   * positive and finite, or a `rampAngle` (radians; default `DEFAULT_RAMP_ANGLE`) outside (0, pi/2]. */
  static flat(number: number, diameter: number, fluteLength: number, feed: number, plunge: number, rpm: number, rampAngle?: number): Tool;
  /** A ball end mill, as `flat` but its tip a half sphere of the diameter; in 2.5D it cuts
   * where a flat does, `bottom` being the tip. */
  static ball(number: number, diameter: number, fluteLength: number, feed: number, plunge: number, rpm: number, rampAngle?: number): Tool;
  /** A drill, plunging at `feed`. A job takes it for `Job.drill` or `Job.machine`'s own
   * holes. */
  static drill(number: number, diameter: number, fluteLength: number, feed: number, rpm: number): Tool;
  /** A V-bit (a chamfer mill), its tip a cone of full included `angle` radians, in (0, pi);
   * a job takes it for `Job.chamfer` only. */
  static vbit(number: number, diameter: number, angle: number, fluteLength: number, feed: number, plunge: number, rpm: number, rampAngle?: number): Tool;
  /** The Grbl tool number, 1 to 255 (the `T` word). */
  readonly number: number;
  /** The cutting end. */
  readonly shape: 'flat' | 'ball' | 'drill' | 'vbit' | 'bullnose';
  /** The cutting diameter, in mm. */
  readonly diameter: number;
  /** How far up the cutting edge reaches from the tip, in mm. */
  readonly fluteLength: number;
  /** A V-bit's included angle, in radians; `null` for every other shape. */
  readonly angle: number | null;
  /** A bull-nose's corner radius, in mm; `null` for every other shape. */
  readonly cornerRadius: number | null;
}

/** The block of material a job cuts, an axis-aligned box. Immutable; a job keeps its own
 * copy. */
export class Stock {
  private constructor();
  /** The box from `min` (x, y, z) to `max`. Throws unless every min is below its max and
   * all six are finite. */
  static box(min: Point3, max: Point3): Stock;
  /** `solid`'s bounds grown by `margin` in -X, +X, -Y, +Y and +Z; the bottom stays at the
   * solid's lowest Z. Throws for a `margin` negative or not finite. */
  static around(solid: Solid, margin?: number): Stock;
}

/** One file a job wrote: a Grbl program (`tool` its `T` number, `name` `<job name>-T<n>`,
 * or `<job name>-<k>-T<n>` for a repeated tool) or, from `Job.writeCamotics`, a simulation
 * copy or the CAMotics project (`tool` 0). Read-only. */
export class Program {
  private constructor();
  readonly tool: number; readonly name: string; readonly text: string;
}

/** One operation of a `Job`, read back by `Job.operations()`: `kind` ("face", "contour",
 * "pocket", "drill" or "chamfer"), `tool` (its Grbl T number) and `params` -- a plain object, in the
 * kind-specific order the operation stores. In `params`: `side` reads as
 * `"outside"`/`"inside"`/`"on"`; `climb` and `open` as `boolean`; `points` as an integer; a
 * `NaN` `peck` as `null`; every other value stays a number. Read-only. */
export class Operation {
  private constructor();
  readonly kind: string; readonly tool: number;
  readonly params: Record<string, number | string | boolean | null>;
}

/** One operation's figures in a `MachiningTime`, for a setup sheet: `kind`, `tool` (its Grbl
 * T number) and `figures` -- a plain object in a fixed order: `diameter` (mm), `rpm`, `feed`
 * and `plunge` (mm/min, capped at the machine's), `cutting_length` and `rapid_length` (mm),
 * `cutting_seconds`, `rapid_seconds`, `change_seconds` (tool change and spindle dwell) and
 * `seconds` (all of them). Each figure also reads as a camelCase property. Read-only. */
export class OperationTime {
  private constructor();
  readonly kind: string; readonly tool: number;
  readonly figures: Readonly<Record<'diameter' | 'rpm' | 'feed' | 'plunge' | 'cutting_length' | 'rapid_length' | 'cutting_seconds' | 'rapid_seconds' | 'change_seconds' | 'seconds', number>>;
  readonly diameter: number; readonly rpm: number; readonly feed: number; readonly plunge: number;
  readonly cuttingLength: number; readonly rapidLength: number;
  readonly cuttingSeconds: number; readonly rapidSeconds: number; readonly changeSeconds: number; readonly seconds: number;
}

/** A job's estimated machining time, read by `Job.machiningTime()`: `operations` (an
 * `OperationTime` per operation, in job order), `total` seconds, how many `toolChanges` it
 * counts, and `sheet` -- the kernel's setup sheet, one line per operation then the total,
 * which `toString()` also gives. Read-only. */
export class MachiningTime {
  private constructor();
  readonly operations: readonly OperationTime[];
  readonly total: number; readonly toolChanges: number; readonly sheet: string;
  toString(): string;
}

/** Cutting data keyed by stock material and tool material (`"hss"` or `"carbide"`): a
 * surface speed `Vc` in m/min and a chip load per tooth `fz` in mm. A tool of diameter `D`
 * with `z` flutes spins at `rpm = Vc * 1000 / (pi * D)` and feeds at `rpm * fz * z`, the
 * speed capped at `maxRpm` first and the feed, from the capped speed, at `maxFeed`.
 * `new CuttingTable()` holds starting values for `"aluminium"`, `"mild_steel"`,
 * `"stainless"`, `"brass"`, `"plastic"` and `"wood"` (to tune on the machine, not handbook
 * data); `new CuttingTable(false)` is empty. Mutable. */
export class CuttingTable {
  constructor(starter?: boolean);
  readonly closed: boolean;
  close(): void;
  [Symbol.dispose](): void;
  /** Add or replace the row for `material` and `toolMaterial`: `surfaceSpeed` in m/min,
   * `chipLoad` per tooth in mm. */
  set(material: string, toolMaterial: string, surfaceSpeed: number, chipLoad: number): void;
  /** The spindle speed, in rev/min, for a tool of `diameter` mm, capped at `maxRpm`. */
  rpm(material: string, toolMaterial: string, diameter: number, maxRpm?: number | null): number;
  /** The feed, in mm/min, for a tool of `diameter` mm with `flutes` teeth, capped at `maxFeed`. */
  feed(material: string, toolMaterial: string, diameter: number, flutes: number, maxRpm?: number | null, maxFeed?: number | null): number;
  /** A new `Tool`: `tool` with its spindle speed and feed from the table for its own
   * diameter, and its plunge half the feed (a drill's is its feed). */
  tool(tool: Tool, material: string, toolMaterial: string, flutes: number, maxRpm?: number | null, maxFeed?: number | null): Tool;
}

/** One thing `Job.machine()` left uncut: `kind` (`"corner"`, `"hole"`, `"slope"`,
 * `"undercut"`, `"too_deep"` or `"relief"`), `at` (`[x, y, z]`), `size` (its meaning per
 * `kind`; for a relief, how far the notch reaches into each wall, in mm), `reason` (one sentence naming the tool involved), `region` (its XY area, as a list
 * of `Profile`), and `top` and `bottom` (the highest and lowest Z it stands at, from the
 * band's top down to its floor). Read-only. */
export class ReportItem {
  private constructor();
  readonly kind: string; readonly at: number[]; readonly size: number; readonly reason: string;
  readonly region: Profile[]; readonly top: number; readonly bottom: number;
}
/** What `Job.machine()` could not make, read eagerly when it returns: a plain array of
 * `ReportItem`, in order, with a non-enumerable `text` (the kernel's own report text, one
 * line per item or "nothing left uncut") and a matching `toString()`. */
export interface Report extends ReadonlyArray<ReportItem> {
  readonly text: string;
}

/**
 * A machining job on a `Stock`: operations kept in the order they are added, written as
 * one Grbl 1.1 program per run of operations sharing a tool. Mutable -- each operation is
 * added in place, and a refused one leaves the job as it was. `safeZ` is the absolute Z of
 * rapids between operations and at a program's start and end, above the stock's top;
 * `clearance` is how far an operation enters and leaves its passes above its top;
 * `tolerance` fits free-form sides and offsets; `name` names the programs (`<name>-T<n>`);
 * every program waits `spindleDwell` seconds after starting the spindle; `resolution` is
 * the CAMotics project's voxel size in mm. Throws for a `safeZ` not above the stock, or a
 * setting the job refuses. `close()` frees this handle.
 */
export class Job {
  constructor(stock: Stock, safeZ: number, clearance?: number, tolerance?: number, name?: string, spindleDwell?: number, resolution?: number);
  readonly closed: boolean;
  close(): void;
  [Symbol.dispose](): void;
  /** The stock's box as the job holds it, `[[minX, minY, minZ], [maxX, maxY, maxZ]]`. */
  readonly stock: [[number, number, number], [number, number, number]];
  /** The tools this job was given -- by `face`, `contour`, `pocket`, `drill` and `machine`
   * (its end mill and each drill it used) -- by Grbl number. A refused call adds none; the
   * later of two tools with one number wins. A new `Map` each time. */
  readonly tools: Map<number, Tool>;
  /** Face the stock's top down to `z`, in zigzag rows along X `stepover` apart and passes
   * at most `stepdown` deep, with `tool`. Added to the job in place. */
  face(tool: Tool, z: number, stepover: number, stepdown: number): void;
  /** Cut along `profile` from `top` to `bottom` in passes at most `stepdown` deep, with
   * `tool`: `side` "outside" the profile, "inside" it, or "on" its line; `climb` for climb
   * milling, else conventional; `open` to cut the outline as an open chain. Throws for any
   * other `side`. */
  contour(tool: Tool, profile: Profile, top: number, bottom: number, side?: 'outside' | 'inside' | 'on', stepdown?: number, climb?: boolean, open?: boolean): void;
  /** Bevel `profile`'s top edge at `top` with the V-bit `tool`: a 2D chamfer `width` wide,
   * the tip `tipOffset` below the bevel; `side` "outside" bevels a part inside the profile,
   * "inside" the rim of a hole or pocket it bounds; `open` reads the outline as an open
   * chain with the part on its left. Throws for any other `side`. */
  chamfer(tool: Tool, profile: Profile, top: number, width: number, tipOffset?: number, side?: 'outside' | 'inside', stepdown?: number, climb?: boolean, open?: boolean): void;
  /** Clear `profile` -- its holes left standing as islands -- from `top` to `bottom`, in
   * rings `stepover` apart (at most the tool's radius) and passes at most `stepdown` deep,
   * with `tool`. */
  pocket(tool: Tool, profile: Profile, top: number, bottom: number, stepover: number, stepdown: number): void;
  /** Drill a hole at each (x, y) of `points` from `top` to `bottom` with `tool`, pecking
   * `peck` deep at a time (retracting between pecks), or straight to depth for `null`. */
  drill(tool: Tool, points: Iterable<Point2>, top: number, bottom: number, peck?: number | null): void;
  /**
   * Recognise `part` and append the operations that make it: faced, contoured and
   * pocketed with `endMill` -- or with several end mills, largest first, given as an
   * array: each later one cleans what the earlier ones left, and the report lists only
   * what none of them reached -- its holes drilled with whichever of `drills` fits each --
   * a tool per required diameter. `drills` may be one `Tool` as well as an array of them.
   * With `cornerRelief` true, each inside corner the smallest end mill leaves is relieved with a
   * dog-bone and reported as a `relief` item in place of the corner item.
   * Returns the machining's `Report` of what could not be cut.
   */
  machine(part: Solid, endMill: Tool | (Tool | null)[], drills?: Tool | Iterable<Tool>, stepover?: number | null, stepdown?: number | null, skin?: number, peck?: number | null, cornerRelief?: boolean): Report;
  /** Every operation added to this job so far, in order -- whether added by
   * `face`/`contour`/`pocket`/`drill`/`chamfer` or by `machine`. */
  operations(): Operation[];
  /** How long the job takes, per operation and in all, on a machine rapiding at `rapidRate`
   * mm/min whose tool changes take `toolChange` seconds, with feeds capped at `maxFeed`
   * mm/min, the spindle at `maxRpm` and axes accelerating at `acceleration` mm/s^2 -- each
   * `null` for none. */
  machiningTime(rapidRate: number, maxFeed?: number | null, maxRpm?: number | null, toolChange?: number, acceleration?: number | null): MachiningTime;
  /** The job as Grbl 1.1 programs, one per run of consecutive operations sharing a tool
   * (T1, T2, T1 gives three), each named `<name>-T<n>` (or `<name>-<k>-T<n>` for run `k`
   * of a repeated tool); an array of length 0 for a job with no operations. */
  gcode(): Program[];
  /**
   * A CAMotics project at `filePath` and its files beside it, named after the project's
   * file stem (`out/part.camotics` writes `out/part-T1.nc`), not the job's name: each
   * program, a simulation copy of it (`.sim.nc`, which the project lists), and the project
   * last. Creates the directory. Returns the paths written, the project last.
   */
  writeCamotics(filePath: string): string[];
}

/**
 * `schema`: null/undefined (the kernel's built-in AP203); the path of a schema file
 * (no newline in it, naming an existing file), read and sent as EXPRESS text; the bare
 * name of a built-in schema (case-insensitive, e.g.
 * `"AP242_MANAGED_MODEL_BASED_3D_ENGINEERING_MIM_LF"` -- an unknown name throws
 * `BuildError`); or a custom schema's own EXPRESS text.
 */
export function writeStepText(solids: Iterable<Solid>, schema?: string | null, unit?: Unit): string;
export function writeStep(path: string, solids: Iterable<Solid>, schema?: string | null, unit?: Unit): void;
/** Several solids as one ACIS SAT file, each its own body. */
export function writeSatText(solids: Iterable<Solid>, unit?: Unit): string;
export function writeSat(path: string, solids: Iterable<Solid>, unit?: Unit): void;
/**
 * Several solids as one Rhino `.3dm` (version 8), one object each: its exact brep, or its
 * mesh where a body has no exact form there, with a `process.emitWarning` ("3dm: ...") saying
 * so. Named, coloured and with the solid's attributes as user text.
 */
export function rhino3dmBytes(solids: Iterable<Solid>, unit?: Unit): Buffer;
/** Several solids meshed as one file's bytes: `'stl'`, `'stl-ascii'`, `'obj'`, `'glb'`, `'gltf'`, `'3mf'`, `'ply'` (binary) or `'ply-ascii'` (3MF and PLY carry the painted colours); `names` one a solid, `looks` six linear numbers a solid (`r g b a metallic roughness`, glTF only). */
export function meshFile(solids: Iterable<Solid>, format?: 'stl' | 'stl-ascii' | 'obj' | 'glb' | 'gltf' | '3mf' | 'ply' | 'ply-ascii', names?: Iterable<string> | null, looks?: Iterable<ArrayLike<number>> | null, tolerance?: number | null): Buffer;
export function write3dm(path: string, solids: Iterable<Solid>, unit?: Unit): void;
/** Several solids as one `.brep`, each its own solid under one compound. */
export function writeBrepText(solids: Iterable<Solid>): string;
export function writeBrep(path: string, solids: Iterable<Solid>): void;
/**
 * One B-rep edge of a `FemMesh`: `nodes` in order along the edge, `runs` saying where
 * the chain breaks (`chains()` cuts it), `faces` and `ends` (`[a, b]`, the second
 * `NONE` where there is none -- `0` is a real face and a real vertex), `closed`, `seam`,
 * and `id`, the **solid's own** edge id rather than this mesh's index or a row of
 * `Solid.edges()`.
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
 * One solid meshed for a solver: what `Solid.femMesh` returns, **owned by the caller**.
 * Every array is a fresh copy decoded at call time, as `Solid.mesh`'s typed arrays are
 * -- so one in hand survives `free()`, `Solid.close()` and the collector, and neither
 * closing the solid nor meshing it again at another tolerance touches this handle. A
 * call on a freed handle throws.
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
  /** Every crack, as `[a, b, brepEdge]`; `brepEdge` is `NONE` where the two nodes share none. Empty unless the solid's topology is closed. */
  openEdges(): [number, number, number][];
  /** Every fold, as `openEdges` reports a crack. A solid can be folded without being open. */
  foldedEdges(): [number, number, number][];
  /** Every pair of triangles that pass through each other, as `[a, b]` with `a < b`. Computed for every solid, open or closed. */
  crossings(): [number, number][];
  readonly watertight: boolean;
  /** Always false here: a `Solid` always has a B-rep, so this library has no mesh-only body. */
  readonly fromMesh: boolean;
  /** The smallest interior angle of any triangle, in radians. */
  readonly minAngle: number;
  readonly worstTriangle: number;
  readonly longestEdge: number;
  /** Gmsh 4.1 ASCII `.msh` text. **Owned** on this side of the ABI and released by this wrapper, where the reader's is borrowed from its handle; prints the unlicensed notice. */
  mshText(): string;
  saveMsh(path: string): void;
}
/** A `Solid` or a `Profile`: what `writeSvgText`/`writeSvg` draw, split by type before the call. */
export type Drawable = Solid | Profile;
/**
 * The solids and profiles in `things` (any mix of `Solid` and `Profile`, in any order) as
 * one SVG drawing -- a `<g id="solid-<i>">` per solid then a `<g id="profile-<i>">` per
 * profile, from the camera `options` describes. A list of solids alone draws exactly as
 * it always did.
 */
export function writeSvgText(things: Iterable<Drawable>, options?: SvgOptions): string;
export function writeSvg(path: string, things: Iterable<Drawable>, options?: SvgOptions): void;
