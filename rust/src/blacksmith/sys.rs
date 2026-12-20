//! The kernel's raw C ABI: the structs of `include/cadaclysm_blacksmith.h` in Rust's
//! layout, and every entry point as a function pointer read out of
//! `cadaclysm_blacksmith` when it is loaded -- the kernel's twin of [`crate::sys`].
//!
//! The structs are transcribed by hand and pinned against the header, field by field,
//! by `cadaclysm-capi/tests/bindings.rs`. Everything here is `unsafe` and checks
//! nothing; the safe API is [`crate::blacksmith`].

use std::ffi::{c_char, c_void};
use std::path::{Path, PathBuf};

use crate::loader::entry_points;
#[cfg(not(target_arch = "wasm32"))]
use crate::loader::{Half, Loader};

/// What the kernel returns for "none": no face selected, a count it could not take.
pub const CADACLYSM_BLACKSMITH_NONE: u32 = u32::MAX;

/// `cadaclysm_blacksmith_solid_convert_to_nurbs`'s levels: the procedural surfaces only.
pub const CADACLYSM_BLACKSMITH_NURBS_PROCEDURAL: u32 = 0;
/// Those and the analytic quadrics.
pub const CADACLYSM_BLACKSMITH_NURBS_ANALYTIC: u32 = 1;
/// Every surface and edge curve.
pub const CADACLYSM_BLACKSMITH_NURBS_ALL: u32 = 2;

/// `cadaclysm_blacksmith_fillet_rule`'s rules: convex and concave edges both.
pub const CADACLYSM_BLACKSMITH_EDGE_RULE_ALL: u32 = 0;
/// The concave edges only (valleys).
pub const CADACLYSM_BLACKSMITH_EDGE_RULE_CONCAVE: u32 = 1;
/// The convex edges only (ridges).
pub const CADACLYSM_BLACKSMITH_EDGE_RULE_CONVEX: u32 = 2;

/// `cadaclysm_blacksmith_hole`'s extents: through everything ahead of the point.
pub const CADACLYSM_BLACKSMITH_HOLE_THROUGH: u32 = 0;
/// `depth` of full bore, then a drill point of `tip_angle`.
pub const CADACLYSM_BLACKSMITH_HOLE_BLIND: u32 = 1;
/// Until the axis first meets face `face`.
pub const CADACLYSM_BLACKSMITH_HOLE_TO_FACE: u32 = 2;
/// Until the bore first leaves the material.
pub const CADACLYSM_BLACKSMITH_HOLE_TO_NEXT: u32 = 3;
/// `cadaclysm_blacksmith_hole`'s heads: none.
pub const CADACLYSM_BLACKSMITH_HOLE_SIMPLE: u32 = 0;
/// A wider bore `head_diameter` across and `head_depth` deep.
pub const CADACLYSM_BLACKSMITH_HOLE_COUNTERBORE: u32 = 1;
/// A cone `head_diameter` across at the point, included angle `head_angle`.
pub const CADACLYSM_BLACKSMITH_HOLE_COUNTERSINK: u32 = 2;
/// `cadaclysm_blacksmith_pattern_feature`'s ops: cut the tool from the body.
pub const CADACLYSM_BLACKSMITH_FEATURE_CUT: u32 = 0;
/// Join the tool to the body.
pub const CADACLYSM_BLACKSMITH_FEATURE_JOIN: u32 = 1;
/// `cadaclysm_blacksmith_extrude_feature`'s spec: its length in doubles.
pub const CADACLYSM_BLACKSMITH_FEATURE_SPEC_LEN: usize = 26;
/// A feature's operations: a new body.
pub const CADACLYSM_BLACKSMITH_FEATURE_NEW_BODY: u32 = 0;
/// Joined to the target.
pub const CADACLYSM_BLACKSMITH_FEATURE_JOIN_BODY: u32 = 1;
/// Cut from the target.
pub const CADACLYSM_BLACKSMITH_FEATURE_CUT_BODY: u32 = 2;
/// Intersected with the target.
pub const CADACLYSM_BLACKSMITH_FEATURE_INTERSECT_BODY: u32 = 3;
/// A feature's starts: on the profile.
pub const CADACLYSM_BLACKSMITH_FEATURE_START_PROFILE: u32 = 0;
/// The start offset along the sweep.
pub const CADACLYSM_BLACKSMITH_FEATURE_START_OFFSET: u32 = 1;
/// On the bound body's start face.
pub const CADACLYSM_BLACKSMITH_FEATURE_START_FACE: u32 = 2;
/// A feature side's ends: none (no second side; a sweep's whole path).
pub const CADACLYSM_BLACKSMITH_BOUND_NONE: u32 = 0;
/// A distance along the sweep (an angle for a revolution).
pub const CADACLYSM_BLACKSMITH_BOUND_DISTANCE: u32 = 1;
/// Past the bound body's box (a revolution's full turn).
pub const CADACLYSM_BLACKSMITH_BOUND_THROUGH_ALL: u32 = 2;
/// Up to the next change between air and material.
pub const CADACLYSM_BLACKSMITH_BOUND_TO_NEXT: u32 = 3;
/// Up to the bound body's face.
pub const CADACLYSM_BLACKSMITH_BOUND_TO_FACE: u32 = 4;
/// Up to the bound body.
pub const CADACLYSM_BLACKSMITH_BOUND_TO_BODY: u32 = 5;
/// Up to the plane through a point square to the sweep.
pub const CADACLYSM_BLACKSMITH_BOUND_TO_POINT: u32 = 6;
/// Up to a plane through a point square to a normal.
pub const CADACLYSM_BLACKSMITH_BOUND_TO_PLANE: u32 = 7;
/// `cadaclysm_blacksmith_rib`'s sides: half the thickness each side of the plane.
pub const CADACLYSM_BLACKSMITH_RIB_BOTH: u32 = 0;
/// The thickness on the plane's +z side.
pub const CADACLYSM_BLACKSMITH_RIB_FRONT: u32 = 1;
/// The thickness on the plane's -z side.
pub const CADACLYSM_BLACKSMITH_RIB_BACK: u32 = 2;
/// `cadaclysm_blacksmith_web`'s sides: half the thickness each side of the curve.
pub const CADACLYSM_BLACKSMITH_WEB_BOTH: u32 = 0;
/// The thickness left of the curve's run, the plane's normal up.
pub const CADACLYSM_BLACKSMITH_WEB_LEFT: u32 = 1;
/// The thickness right of the curve's run.
pub const CADACLYSM_BLACKSMITH_WEB_RIGHT: u32 = 2;
/// `cadaclysm_blacksmith_pattern_along`'s orients: copies translated only.
pub const CADACLYSM_BLACKSMITH_ORIENT_FIXED: u32 = 0;
/// Copies also turned by the curve's rotation-minimising frame.
pub const CADACLYSM_BLACKSMITH_ORIENT_PATH: u32 = 1;
/// A thread size table row's family: ISO metric coarse (ISO 261 / 262).
pub const CADACLYSM_BLACKSMITH_THREAD_ISO_METRIC_COARSE: u32 = 0;
/// ISO metric fine (ISO 261's usual fine pitches).
pub const CADACLYSM_BLACKSMITH_THREAD_ISO_METRIC_FINE: u32 = 1;
/// UNC (ASME B1.1).
pub const CADACLYSM_BLACKSMITH_THREAD_UNC: u32 = 2;
/// UNF (ASME B1.1).
pub const CADACLYSM_BLACKSMITH_THREAD_UNF: u32 = 3;
/// NPT (ASME B1.20.1), a tapered pipe thread.
pub const CADACLYSM_BLACKSMITH_THREAD_NPT: u32 = 4;
/// BSPT (ISO 7-1), a tapered pipe thread.
pub const CADACLYSM_BLACKSMITH_THREAD_BSPT: u32 = 5;
/// Thread `flags`: a left-handed thread.
pub const CADACLYSM_BLACKSMITH_THREAD_LEFT_HANDED: u32 = 1;
/// `flags`: the span starts from the face's other end.
pub const CADACLYSM_BLACKSMITH_THREAD_REVERSE: u32 = 2;
/// `flags`, `cadaclysm_blacksmith_hole_threaded`'s only: the bore alone, a cosmetic record on it.
pub const CADACLYSM_BLACKSMITH_THREAD_COSMETIC: u32 = 4;
/// `flags` bits 8 to 15: the thread's starts (0 and 1: one).
pub const CADACLYSM_BLACKSMITH_THREAD_STARTS_SHIFT: u32 = 8;
/// A wrap's mapping: length-true, the face's development inverted.
pub const CADACLYSM_BLACKSMITH_WRAP_LENGTH_TRUE: u32 = 0;
/// A wrap's mapping: projected from a plane along a direction.
pub const CADACLYSM_BLACKSMITH_WRAP_PROJECTED: u32 = 1;
/// A hole stack element's kind: a straight bore.
pub const CADACLYSM_BLACKSMITH_ELEMENT_BORE: u32 = 0;
/// A cone down to the next element's diameter.
pub const CADACLYSM_BLACKSMITH_ELEMENT_COUNTERSINK: u32 = 1;
/// A cone narrowing by a half angle over a depth.
pub const CADACLYSM_BLACKSMITH_ELEMENT_TAPER: u32 = 2;
/// A tapped bore.
pub const CADACLYSM_BLACKSMITH_ELEMENT_TAPPED: u32 = 3;

/// The kinds a value array is tagged with (`cadaclysm_blacksmith_value_size` gives each
/// one's length): a line, `from[3] to[3]`.
pub const CADACLYSM_BLACKSMITH_VALUE_LINE: u32 = 0;
/// A circle, `frame[12] radius`.
pub const CADACLYSM_BLACKSMITH_VALUE_CIRCLE: u32 = 1;
/// An arc, `frame[12] radius t0 t1`.
pub const CADACLYSM_BLACKSMITH_VALUE_ARC: u32 = 2;
/// An ellipse, `frame[12] r1 r2`.
pub const CADACLYSM_BLACKSMITH_VALUE_ELLIPSE: u32 = 3;
/// A sphere, `frame[12] radius`.
pub const CADACLYSM_BLACKSMITH_VALUE_SPHERE: u32 = 4;
/// A capped cylinder, `frame[12] radius h0 h1`.
pub const CADACLYSM_BLACKSMITH_VALUE_CYLINDER: u32 = 5;
/// A capped cone, `frame[12] radius height`.
pub const CADACLYSM_BLACKSMITH_VALUE_CONE: u32 = 6;
/// A torus, `frame[12] major minor`.
pub const CADACLYSM_BLACKSMITH_VALUE_TORUS: u32 = 7;
/// A box, `frame[12] x0 x1 y0 y1 z0 z1`.
pub const CADACLYSM_BLACKSMITH_VALUE_CUBOID: u32 = 8;
/// A rectangle, `frame[12] x0 x1 y0 y1`; as a curve its boundary, `t` in 0..4.
pub const CADACLYSM_BLACKSMITH_VALUE_RECTANGLE: u32 = 9;
/// A triangle, `a[3] b[3] c[3]`.
pub const CADACLYSM_BLACKSMITH_VALUE_TRIANGLE: u32 = 10;
/// A ray, `position[3] direction[3]`.
pub const CADACLYSM_BLACKSMITH_VALUE_RAY: u32 = 11;

/// `cadaclysm_blacksmith_face_geometry`'s kinds, the codes `face_kind` already uses.
pub const CADACLYSM_BLACKSMITH_SURFACE_PLANE: i32 = 0;
pub const CADACLYSM_BLACKSMITH_SURFACE_CYLINDER: i32 = 1;
pub const CADACLYSM_BLACKSMITH_SURFACE_CONE: i32 = 2;
pub const CADACLYSM_BLACKSMITH_SURFACE_SPHERE: i32 = 3;
pub const CADACLYSM_BLACKSMITH_SURFACE_TORUS: i32 = 4;
pub const CADACLYSM_BLACKSMITH_SURFACE_NURBS: i32 = 5;
pub const CADACLYSM_BLACKSMITH_SURFACE_REVOLUTION: i32 = 6;
pub const CADACLYSM_BLACKSMITH_SURFACE_EXTRUSION: i32 = 7;
pub const CADACLYSM_BLACKSMITH_SURFACE_OTHER: i32 = 8;

/// The kind of a `cadaclysm_blacksmith_surface_intersect` row.
pub const CADACLYSM_BLACKSMITH_SURFACE_HIT_LINE: u32 = 0;
pub const CADACLYSM_BLACKSMITH_SURFACE_HIT_CIRCLE: u32 = 1;
pub const CADACLYSM_BLACKSMITH_SURFACE_HIT_ELLIPSE: u32 = 2;
pub const CADACLYSM_BLACKSMITH_SURFACE_HIT_POINT: u32 = 3;
pub const CADACLYSM_BLACKSMITH_SURFACE_HIT_COINCIDENT: u32 = 4;
pub const CADACLYSM_BLACKSMITH_SURFACE_HIT_CURVE: u32 = 5;

/// What `cadaclysm_blacksmith_entity_distance` measures between.
pub const CADACLYSM_BLACKSMITH_ENTITY_BODY: u32 = 0;
pub const CADACLYSM_BLACKSMITH_ENTITY_FACE: u32 = 1;
pub const CADACLYSM_BLACKSMITH_ENTITY_EDGE: u32 = 2;
pub const CADACLYSM_BLACKSMITH_ENTITY_VERTEX: u32 = 3;

/// How many `u32`s `cadaclysm_blacksmith_from_mesh` writes to its `report`: closed (1 or 0),
/// faces, edges, vertices, holes, boundary edges, non-manifold edges, flipped, dropped, planes,
/// cylinders, cones, spheres, tori.
pub const CADACLYSM_BLACKSMITH_FROM_MESH_REPORT_LEN: usize = 14;

// From mesh (`cadaclysm_blacksmith_from_mesh`'s `mode`).
/// One planar face per triangle (level 1).
pub const CADACLYSM_BLACKSMITH_FROM_MESH_MODE_FACETED: u32 = 0;
/// Coplanar neighbouring triangles merged into one planar face (level 2).
pub const CADACLYSM_BLACKSMITH_FROM_MESH_MODE_PLANES: u32 = 1;
/// Planes merged as level 2, and curved regions fitted with cylinders, cones, spheres and tori
/// (level 3, the recommended mode).
pub const CADACLYSM_BLACKSMITH_FROM_MESH_MODE_PRISMATIC: u32 = 2;

/// How many doubles an equation surface's `report` is: the largest deviation found, the grid
/// samples, closed along u, periodic along u, closed along v, periodic along v, and the poles
/// (a bitmask: 1 the u0 side, 2 u1, 4 v0, 8 v1).
pub const CADACLYSM_BLACKSMITH_EQUATION_SURFACE_REPORT_LEN: usize = 7;
/// How many doubles an implicit mesh's `report` is: the mesh's volume, its deviation, the grid
/// samples, the triangles, and closed (1 or 0).
pub const CADACLYSM_BLACKSMITH_IMPLICIT_REPORT_LEN: usize = 5;
// Lattice infill (`cadaclysm_blacksmith_triangle_mesh_lattice_infill`'s `lattice`).
/// The gyroid.
pub const CADACLYSM_BLACKSMITH_LATTICE_GYROID: u32 = 0;
/// Schwarz's P surface.
pub const CADACLYSM_BLACKSMITH_LATTICE_SCHWARZ_P: u32 = 1;
/// Schwarz's D (diamond) surface.
pub const CADACLYSM_BLACKSMITH_LATTICE_DIAMOND: u32 = 2;

// Squish (`cadaclysm_blacksmith_squish`'s `deformation`).
/// No preference for stretching or compressing.
pub const CADACLYSM_BLACKSMITH_SQUISH_FREE: u32 = 0;
/// A strong bias for flat lengths shorter than their 3D lengths (the pattern stretches over the
/// shape).
pub const CADACLYSM_BLACKSMITH_SQUISH_STRETCH_MOSTLY: u32 = 1;
/// Every flat length at most its 3D length.
pub const CADACLYSM_BLACKSMITH_SQUISH_STRETCH_ONLY: u32 = 2;
/// A strong bias for flat lengths longer than their 3D lengths (the pattern compresses onto the
/// shape).
pub const CADACLYSM_BLACKSMITH_SQUISH_COMPRESS_MOSTLY: u32 = 3;
/// Every flat length at least its 3D length.
pub const CADACLYSM_BLACKSMITH_SQUISH_COMPRESS_ONLY: u32 = 4;

// Surface edits (`cadaclysm_blacksmith_solid_untrim`'s `which`,
// `cadaclysm_blacksmith_solid_ruled_from_edges`'s `kind`).
/// Untrim: the face's holes go.
pub const CADACLYSM_BLACKSMITH_UNTRIM_HOLES: u32 = 0;
/// Untrim: the outer boundary becomes the surface's natural one; the holes stay.
pub const CADACLYSM_BLACKSMITH_UNTRIM_OUTER: u32 = 1;
/// Untrim: both.
pub const CADACLYSM_BLACKSMITH_UNTRIM_ALL: u32 = 2;
/// Ruling square to the edge in its face's tangent plane, away from the face.
pub const CADACLYSM_BLACKSMITH_RULING_TANGENT: u32 = 0;
/// Ruling along the face's outward normal.
pub const CADACLYSM_BLACKSMITH_RULING_NORMAL: u32 = 1;
/// Ruling along a given direction.
pub const CADACLYSM_BLACKSMITH_RULING_DIRECTION: u32 = 2;

// Face divide and small solids (`cadaclysm_blacksmith_solid_divide_faces`'s `how`,
// `cadaclysm_blacksmith_solid_heal_small_solids`'s `mode`).
/// Divide: closed faces cut at their seams into pieces.
pub const CADACLYSM_BLACKSMITH_DIVIDE_CLOSED: u32 = 0;
/// Divide: faces turning further than an angle round their axis cut into equal turns.
pub const CADACLYSM_BLACKSMITH_DIVIDE_ANGLE: u32 = 1;
/// Divide: faces larger than an area cut into pieces no larger.
pub const CADACLYSM_BLACKSMITH_DIVIDE_AREA: u32 = 2;
/// Divide: faces whose surface is only C0 inside them cut at those knots.
pub const CADACLYSM_BLACKSMITH_DIVIDE_CONTINUITY: u32 = 3;
/// Small solids: every one removed.
pub const CADACLYSM_BLACKSMITH_SMALL_SOLIDS_REMOVE: u32 = 0;
/// Small solids: every one merged into the solid it touches, kept where it touches none.
pub const CADACLYSM_BLACKSMITH_SMALL_SOLIDS_MERGE: u32 = 1;
/// Small solids: merged where one touches a solid, else removed.
pub const CADACLYSM_BLACKSMITH_SMALL_SOLIDS_MERGE_ELSE_REMOVE: u32 = 2;

// Dome, fill pattern and hole series (`cadaclysm_blacksmith_dome`'s `shape`,
// `cadaclysm_blacksmith_fill_pattern`'s `layout`, `cadaclysm_blacksmith_hole_series`' roles).
/// Dome: the sphere through the face's furthest point, `height` above its centre.
pub const CADACLYSM_BLACKSMITH_DOME_SPHERICAL: u32 = 0;
/// Dome: the half ellipsoid of revolution, the reach across and `height` up.
pub const CADACLYSM_BLACKSMITH_DOME_ELLIPTICAL: u32 = 1;
/// Coil section: a circle, `size` its diameter.
pub const CADACLYSM_BLACKSMITH_COIL_CIRCLE: u32 = 0;
/// Coil section: a square, `size` its side.
pub const CADACLYSM_BLACKSMITH_COIL_SQUARE: u32 = 1;
/// Coil section: a triangle pointing out from the axis.
pub const CADACLYSM_BLACKSMITH_COIL_TRIANGLE_OUT: u32 = 2;
/// Coil section: a triangle pointing in towards the axis.
pub const CADACLYSM_BLACKSMITH_COIL_TRIANGLE_IN: u32 = 3;
/// Coil section placement: its outer edge on the diameter.
pub const CADACLYSM_BLACKSMITH_COIL_INSIDE: u32 = 0;
/// Coil section placement: centred on the diameter.
pub const CADACLYSM_BLACKSMITH_COIL_ON: u32 = 1;
/// Coil section placement: its inner edge on the diameter.
pub const CADACLYSM_BLACKSMITH_COIL_OUTSIDE: u32 = 2;
/// Slot section: rectangular (width, depth).
pub const CADACLYSM_BLACKSMITH_SLOT_RECTANGULAR: u32 = 0;
/// Slot section: ball end (diameter, depth).
pub const CADACLYSM_BLACKSMITH_SLOT_BALL_END: u32 = 1;
/// Slot section: U (width, depth, radius).
pub const CADACLYSM_BLACKSMITH_SLOT_U: u32 = 2;
/// Slot section: T (top width, top depth, bottom width, bottom depth).
pub const CADACLYSM_BLACKSMITH_SLOT_T: u32 = 3;
/// Slot section: dovetail (width, depth, angle).
pub const CADACLYSM_BLACKSMITH_SLOT_DOVETAIL: u32 = 4;
/// Fill pattern: rows and columns `spacing` apart.
pub const CADACLYSM_BLACKSMITH_FILL_SQUARE: u32 = 0;
/// Fill pattern: each copy `spacing` from its six neighbours.
pub const CADACLYSM_BLACKSMITH_FILL_HEXAGONAL: u32 = 1;
/// Fill pattern: rings `spacing` apart round the origin.
pub const CADACLYSM_BLACKSMITH_FILL_CIRCULAR: u32 = 2;
/// Hole series: a body the axis misses, as it was.
pub const CADACLYSM_BLACKSMITH_SERIES_MISSED: u32 = 0;
/// Hole series: the first body on the axis, with the head.
pub const CADACLYSM_BLACKSMITH_SERIES_START: u32 = 1;
/// Hole series: a body between the start and the end.
pub const CADACLYSM_BLACKSMITH_SERIES_MIDDLE: u32 = 2;
/// Hole series: the last body on the axis.
pub const CADACLYSM_BLACKSMITH_SERIES_END: u32 = 3;

// Evolved solids (`cadaclysm_blacksmith_evolved`'s `join`).
/// Evolved: the spine's corners mitred at every offset.
pub const CADACLYSM_BLACKSMITH_EVOLVED_SHARP: u32 = 0;
/// Evolved: the corners the offset pulls apart rounded.
pub const CADACLYSM_BLACKSMITH_EVOLVED_ROUND: u32 = 1;

// Sheet metal (`CadaclysmBlacksmithSheetRule`, `cadaclysm_blacksmith_sheet_hem`,
// `cadaclysm_blacksmith_flat_pattern_dxf`).
/// `CadaclysmBlacksmithSheetRule::relief`: no bend relief.
pub const CADACLYSM_BLACKSMITH_RELIEF_NONE: u32 = 0;
/// A rectangular bend relief.
pub const CADACLYSM_BLACKSMITH_RELIEF_RECTANGULAR: u32 = 1;
/// An obround bend relief: a rectangle with a round end.
pub const CADACLYSM_BLACKSMITH_RELIEF_ROUND: u32 = 2;
/// A small circle where the bend zone meets the base.
pub const CADACLYSM_BLACKSMITH_RELIEF_TEAR: u32 = 3;
/// `CadaclysmBlacksmithSheetRule::corner`: no corner relief.
pub const CADACLYSM_BLACKSMITH_CORNER_NONE: u32 = 0;
/// A square corner relief.
pub const CADACLYSM_BLACKSMITH_CORNER_SQUARE: u32 = 1;
/// A round corner relief.
pub const CADACLYSM_BLACKSMITH_CORNER_ROUND: u32 = 2;
/// A tear-drop corner relief.
pub const CADACLYSM_BLACKSMITH_CORNER_TEAR: u32 = 3;
/// `cadaclysm_blacksmith_sheet_hem`'s `kind`: the lip folded flat on the sheet.
pub const CADACLYSM_BLACKSMITH_HEM_FLAT: u32 = 0;
/// The lip folded back with a gap.
pub const CADACLYSM_BLACKSMITH_HEM_OPEN: u32 = 1;
/// The edge rolled round through an angle.
pub const CADACLYSM_BLACKSMITH_HEM_ROLLED: u32 = 2;
/// A tear drop: rolled, its lip back on the sheet.
pub const CADACLYSM_BLACKSMITH_HEM_TEARDROP: u32 = 3;
/// A rope hem: curled round a rod `gap` across until it comes back down to the sheet.
pub const CADACLYSM_BLACKSMITH_HEM_ROPE: u32 = 4;
/// A double hem: folded twice and pressed flat, three layers.
pub const CADACLYSM_BLACKSMITH_HEM_DOUBLE: u32 = 5;
/// `cadaclysm_blacksmith_solid_delete_faces`'s `mode`: grow the faces round the gap until they close it.
pub const CADACLYSM_BLACKSMITH_DELETE_HEAL: u32 = 0;
/// Fill each ring of edges round the gap with a flat face.
pub const CADACLYSM_BLACKSMITH_DELETE_PATCH: u32 = 1;
/// Leave the gap open, a sheet.
pub const CADACLYSM_BLACKSMITH_DELETE_OPEN: u32 = 2;
/// `cadaclysm_blacksmith_solid_detect_features`'s `kinds` bits: round holes.
pub const CADACLYSM_BLACKSMITH_FEATURE_HOLE: u32 = 1;
/// Rounds (fillets).
pub const CADACLYSM_BLACKSMITH_FEATURE_ROUND: u32 = 2;
/// Chamfers.
pub const CADACLYSM_BLACKSMITH_FEATURE_CHAMFER: u32 = 4;
/// Bosses.
pub const CADACLYSM_BLACKSMITH_FEATURE_BOSS: u32 = 8;
/// Pockets.
pub const CADACLYSM_BLACKSMITH_FEATURE_POCKET: u32 = 16;
/// Notch blends.
pub const CADACLYSM_BLACKSMITH_FEATURE_NOTCH: u32 = 32;
/// `page_add_flat_pattern`'s and `flat_pattern_dxf`'s `flags`: each bend zone's two edges.
pub const CADACLYSM_BLACKSMITH_FLAT_EXTENTS: u32 = 1;
/// A ruled table of the bends under the outline.
pub const CADACLYSM_BLACKSMITH_FLAT_TABLE: u32 = 2;
/// A label on each bend line: its number, direction and angle.
pub const CADACLYSM_BLACKSMITH_FLAT_LABELS: u32 = 4;
/// A bend note along each bend line: direction, angle and inner radius.
pub const CADACLYSM_BLACKSMITH_FLAT_NOTES: u32 = 8;
/// The flat's overall width and height dimensioned.
pub const CADACLYSM_BLACKSMITH_FLAT_DIMENSIONS: u32 = 16;
/// The folded part's front view right of the flat, at the flat's scale.
pub const CADACLYSM_BLACKSMITH_FLAT_FOLDED: u32 = 32;
/// `cadaclysm_blacksmith_sheet_jog`'s `dimension`: the offset top face to top face.
pub const CADACLYSM_BLACKSMITH_JOG_FACES: u32 = 0;
/// The jog's offset is the clear gap between the two walls.
pub const CADACLYSM_BLACKSMITH_JOG_INSIDE: u32 = 1;
/// The jog's offset is overall, outside face to outside face.
pub const CADACLYSM_BLACKSMITH_JOG_OVERALL: u32 = 2;
/// `cadaclysm_blacksmith_sheet_close_corners`'s `closure`: each wall runs on to the other's inner face.
pub const CADACLYSM_BLACKSMITH_CLOSURE_BUTT: u32 = 0;
/// The first wall runs on to the other's outer face, covering its end.
pub const CADACLYSM_BLACKSMITH_CLOSURE_OVERLAP: u32 = 1;
/// The second wall covers the first's end.
pub const CADACLYSM_BLACKSMITH_CLOSURE_UNDERLAP: u32 = 2;
/// `cadaclysm_blacksmith_flat_pattern_trim`'s `corner_break`: the outline's corners left sharp.
pub const CADACLYSM_BLACKSMITH_BREAK_NONE: u32 = 0;
/// The outline's corners rounded.
pub const CADACLYSM_BLACKSMITH_BREAK_FILLET: u32 = 1;
/// The outline's corners chamfered.
pub const CADACLYSM_BLACKSMITH_BREAK_CHAMFER: u32 = 2;
/// `cadaclysm_blacksmith_sheet_form`'s `kind`: a louvre, a hood lanced along one long side.
pub const CADACLYSM_BLACKSMITH_FORM_LOUVRE: u32 = 0;
/// A dimple, a spherical cap.
pub const CADACLYSM_BLACKSMITH_FORM_DIMPLE: u32 = 1;
/// An emboss, a rounded rectangle raised or sunk with square walls.
pub const CADACLYSM_BLACKSMITH_FORM_EMBOSS: u32 = 2;
/// A lance, a bridge lanced along both long sides.
pub const CADACLYSM_BLACKSMITH_FORM_LANCE: u32 = 3;
/// A rib, a round bead along a straight run, its ends rounded.
pub const CADACLYSM_BLACKSMITH_FORM_RIB: u32 = 4;
/// A flat pattern's outline of a gusset pressed across a bend (`cadaclysm_blacksmith_sheet_gusset`);
/// no tool of `sheet_form`.
pub const CADACLYSM_BLACKSMITH_FORM_GUSSET: u32 = 5;
/// A form punched by a tool body (`cadaclysm_blacksmith_sheet_punch`); no tool of `sheet_form`.
pub const CADACLYSM_BLACKSMITH_FORM_PUNCH: u32 = 6;

// Bend tables and per-bend overrides (`cadaclysm_blacksmith_bend_table_kind`,
// `CadaclysmBlacksmithBendOverride::kind`).
/// The bend allowance, the neutral layer's length through the bend.
pub const CADACLYSM_BLACKSMITH_BEND_ALLOWANCE: u32 = 0;
/// The bend deduction: the two outer set-backs less the allowance.
pub const CADACLYSM_BLACKSMITH_BEND_DEDUCTION: u32 = 1;
/// The K-factor itself.
pub const CADACLYSM_BLACKSMITH_BEND_K_FACTOR: u32 = 2;

// The profile toolkit (`cadaclysm_blacksmith_profile_contains`, `_relationship`,
// `_offset_corner`, `_offset_open`).
/// `cadaclysm_blacksmith_profile_contains`: the point lies outside the profile.
pub const CADACLYSM_BLACKSMITH_CONTAINS_OUTSIDE: i32 = 0;
/// The point lies inside.
pub const CADACLYSM_BLACKSMITH_CONTAINS_INSIDE: i32 = 1;
/// The point lies on a loop, within the tolerance.
pub const CADACLYSM_BLACKSMITH_CONTAINS_ON: i32 = 2;
/// `cadaclysm_blacksmith_profile_relationship`: no point in common.
pub const CADACLYSM_BLACKSMITH_RELATION_DISJOINT: i32 = 0;
/// The boundaries meet; the interiors do not overlap.
pub const CADACLYSM_BLACKSMITH_RELATION_TOUCHING: i32 = 1;
/// The interiors overlap and neither region holds the other.
pub const CADACLYSM_BLACKSMITH_RELATION_OVERLAPPING: i32 = 2;
/// The first region lies in the second.
pub const CADACLYSM_BLACKSMITH_RELATION_A_INSIDE_B: i32 = 3;
/// The second region lies in the first.
pub const CADACLYSM_BLACKSMITH_RELATION_B_INSIDE_A: i32 = 4;
/// One region, to the tolerance.
pub const CADACLYSM_BLACKSMITH_RELATION_EQUAL: i32 = 5;
/// Offset corner style: an arc of radius `|distance|` about the corner.
pub const CADACLYSM_BLACKSMITH_OFFSET_ROUND: u32 = 0;
/// The sides drawn on along their tangents to meet (chamfered past a miter of 100 `|distance|`).
pub const CADACLYSM_BLACKSMITH_OFFSET_SHARP: u32 = 1;
/// The parabola tangent to both sides.
pub const CADACLYSM_BLACKSMITH_OFFSET_SMOOTH: u32 = 2;
/// A straight line across.
pub const CADACLYSM_BLACKSMITH_OFFSET_CHAMFER: u32 = 3;
/// Open offset end style: the one-sided offset, open chains.
pub const CADACLYSM_BLACKSMITH_OFFSET_END_NONE: u32 = 0;
/// The outline round both sides, a line across each end.
pub const CADACLYSM_BLACKSMITH_OFFSET_END_FLAT: u32 = 1;
/// The outline round both sides, a half circle about each end.
pub const CADACLYSM_BLACKSMITH_OFFSET_END_ROUND: u32 = 2;
/// How many doubles `cadaclysm_blacksmith_solid_restrict_bsplines` writes to `report_out`: the
/// tolerance used, surfaces refitted, edge curves refitted, the furthest a refit moved, and how
/// many were outside a cap and left.
pub const CADACLYSM_BLACKSMITH_RESTRICT_REPORT: usize = 5;
/// A cycloidal pinion's tip: a semicircle of half the leaf thickness.
pub const CADACLYSM_BLACKSMITH_GEAR_TIP_ROUND: u32 = 0;
/// A cycloidal pinion's tip: the epicycloid, truncated at 0.855 module.
pub const CADACLYSM_BLACKSMITH_GEAR_TIP_OGIVE: u32 = 1;

/// A solid (or open sheet). Opaque; freed with `cadaclysm_blacksmith_solid_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithSolid {
    _private: [u8; 0],
}

/// A mutable tree of placements -- a name, and zero or more solids or other assemblies
/// placed in it at a frame. Opaque; freed with `cadaclysm_blacksmith_assembly_free`, which
/// does not free what was placed in it if that is still reachable from somewhere else, as
/// placing shares the placed handle's data rather than copying it.
#[repr(C)]
pub struct CadaclysmBlacksmithAssembly {
    _private: [u8; 0],
}

/// A closed outline with holes, or an open chain. Opaque.
#[repr(C)]
pub struct CadaclysmBlacksmithProfile {
    _private: [u8; 0],
}

/// A 2D outline being drawn. Opaque.
#[repr(C)]
pub struct CadaclysmBlacksmithPath {
    _private: [u8; 0],
}

/// A 3D path a profile is swept along. Opaque.
#[repr(C)]
pub struct CadaclysmBlacksmithSweepPath {
    _private: [u8; 0],
}

#[repr(C)]
pub struct CadaclysmBlacksmithMesh {
    pub positions: *const f32,
    pub normals: *const f32,
    pub indices: *const u32,
    pub vertex_count: u32,
    pub index_count: u32,
}

/// `CadaclysmBlacksmithMesh` in `double`: the same tessellation (the index pointer is
/// the very one `cadaclysm_blacksmith_mesh` gives), positions and normals unnarrowed.
#[repr(C)]
pub struct CadaclysmBlacksmithMesh64 {
    pub positions: *const f64,
    pub normals: *const f64,
    pub indices: *const u32,
    pub vertex_count: u32,
    pub index_count: u32,
}

/// A body's mass properties, per unit density, each figure beside a bound on its own error.
///
/// `closed`, `inverted`, `accuracy_met` and `from_mesh` are 1 or 0. The volume, the centroid and the
/// inertia mean something only where `closed` is 1, and are zero otherwise; the area is measured
/// either way. `inertia` is row-major about the centroid with the products of inertia negated,
/// `principal_moments` ascend, and `principal_axes` is row-major, unit and right-handed.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithMassProperties {
    pub closed: i32,
    pub inverted: i32,
    pub accuracy_met: i32,
    pub from_mesh: i32,
    pub area: f64,
    pub area_error: f64,
    pub volume: f64,
    pub volume_error: f64,
    pub centroid: [f64; 3],
    pub centroid_error: f64,
    pub inertia: [f64; 9],
    pub inertia_error: f64,
    pub principal_moments: [f64; 3],
    pub principal_axes: [f64; 9],
}

/// A solid's box on its principal axes (`cadaclysm_blacksmith_oriented_box`). `axes` is
/// row-major, row `i` the direction of the extent `half[i]`.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithOrientedBox {
    pub centre: [f64; 3],
    pub axes: [f64; 9],
    pub half: [f64; 3],
}

/// A measured length beside its error; the two ints are 1 or 0.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithLength {
    pub length: f64,
    pub error: f64,
    pub accuracy_met: i32,
    pub from_polyline: i32,
}

/// One face's exact area beside a bound on its own error (`cadaclysm_blacksmith_face_area`);
/// the two ints are 1 or 0.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithFaceArea {
    pub area: f64,
    pub area_error: f64,
    pub accuracy_met: i32,
    pub from_mesh: i32,
}

/// The closest points between two solids' boundaries. `kind_*` are static strings the library
/// owns (never freed); `edge_*` is `u32::MAX` where there is no fillet-table edge.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithClosest {
    pub distance: f64,
    pub on_a: [f64; 3],
    pub on_b: [f64; 3],
    pub kind_a: *const c_char,
    pub index_a: u32,
    pub edge_a: u32,
    pub kind_b: *const c_char,
    pub index_b: u32,
    pub edge_b: u32,
    pub refined: i32,
}

/// The nearest point of a solid (or of one face) to a query point. `kind` is a static string the
/// library owns (never freed); `edge` is `u32::MAX` where there is no edge-table row; `uv` is NaN
/// off a face.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithPointFoot {
    pub distance: f64,
    pub point: [f64; 3],
    pub kind: *const c_char,
    pub index: u32,
    pub edge: u32,
    pub uv: [f64; 2],
    pub normal: [f64; 3],
    pub refined: i32,
}

/// The nearest points of two curves: side `a` the curve asked, side `b` the other.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithCurvePair {
    pub distance: f64,
    pub t_a: f64,
    pub point_a: [f64; 3],
    pub t_b: f64,
    pub point_b: [f64; 3],
}

/// The nearest points of a curve and a solid's boundary: the curve's side, then the body's as a
/// point foot; `crossing` 1 where the curve passes through the boundary.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithCurveBodyFoot {
    pub distance: f64,
    pub t: f64,
    pub point_on_curve: [f64; 3],
    pub body: CadaclysmBlacksmithPointFoot,
    pub crossing: i32,
}

/// The nearest point of a triangle mesh: `kind` 0 face, 1 edge, 2 vertex; an unused `vertices`
/// slot is `u32::MAX`.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithMeshPoint {
    pub point: [f64; 3],
    pub distance: f64,
    pub triangle: u32,
    pub kind: u32,
    pub barycentric: [f64; 3],
    pub vertices: [u32; 2],
}

/// The nearest points of a curve and a triangle mesh: the curve's side, then the mesh's as a mesh
/// point; `crossing` 1 where the curve passes through the mesh.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithCurveMeshFoot {
    pub distance: f64,
    pub t: f64,
    pub point_on_curve: [f64; 3],
    pub mesh: CadaclysmBlacksmithMeshPoint,
    pub crossing: i32,
}

/// The nearest point of an untrimmed NURBS surface: `normal` all zeros at a pole; `boundary` 1
/// where the point is on the patch's edge and the way to the query is not along the normal.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithSurfacePoint {
    pub point: [f64; 3],
    pub distance: f64,
    pub u: f64,
    pub v: f64,
    pub normal: [f64; 3],
    pub boundary: i32,
}

/// The nearest points of a curve and an untrimmed NURBS surface: the curve's side, then the
/// surface's as a surface point; `crossing` 1 where the curve passes through the surface.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithCurveSurfaceFoot {
    pub distance: f64,
    pub t: f64,
    pub point_on_curve: [f64; 3],
    pub surface: CadaclysmBlacksmithSurfacePoint,
    pub crossing: i32,
}

/// A surface's bending at a point (`cadaclysm_blacksmith_nurbs_surface_curvature`), signed about
/// `normal` (`dS/du x dS/dv`, unit): `k1 >= k2` the principal curvatures, `dir1`, `dir2` their
/// unit directions, `gaussian = k1 * k2`, `mean = (k1 + k2) / 2`.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithSurfaceCurvature {
    pub k1: f64,
    pub k2: f64,
    pub dir1: [f64; 3],
    pub dir2: [f64; 3],
    pub gaussian: f64,
    pub mean: f64,
    pub normal: [f64; 3],
}

/// How a surface's bending changes at a point along a direction
/// (`cadaclysm_blacksmith_nurbs_surface_curvature_derivative`): the principal curvatures, the
/// unit tangent the rates are taken along, each curvature's rate along it and its gradient on
/// the surface; `umbilic` 1 or 0.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithCurvatureDerivative {
    pub k1: f64,
    pub k2: f64,
    pub direction: [f64; 3],
    pub d_k1: f64,
    pub d_k2: f64,
    pub d_gaussian: f64,
    pub d_mean: f64,
    pub grad_k1: [f64; 3],
    pub grad_k2: [f64; 3],
    pub grad_gaussian: [f64; 3],
    pub grad_mean: [f64; 3],
    pub umbilic: i32,
}

/// The nearest item of a set to a curve. Only the member `answer_kind` names is filled (0
/// `body`, 1 `pair`, 2 neither, 3 `mesh`, 4 `surface`); every byte of the others is zero, a
/// `kind` null. C writes the whole struct, `mesh` and `surface` included.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithNearestObject {
    pub which: u32,
    pub answer_kind: i32,
    pub distance: f64,
    pub t: f64,
    pub point_on_curve: [f64; 3],
    pub point_on_item: [f64; 3],
    pub body: CadaclysmBlacksmithCurveBodyFoot,
    pub pair: CadaclysmBlacksmithCurvePair,
    pub mesh: CadaclysmBlacksmithCurveMeshFoot,
    pub surface: CadaclysmBlacksmithCurveSurfaceFoot,
}

/// One sample of an arc-length read (`cadaclysm_blacksmith_edge_point_at_length` and the
/// divides); `segment` is `u32::MAX` on a solid's edge.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithAt {
    pub point: [f64; 3],
    pub tangent: [f64; 3],
    pub parameter: f64,
    pub segment: u32,
    pub error: f64,
    pub from_polyline: i32,
}

/// A set of faces' mass properties as a thin shell of unit areal density
/// (`cadaclysm_blacksmith_faces_mass`), each figure beside its error estimate: the layout of
/// `CadaclysmBlacksmithLengthMass` with the area for the length and no `from_polyline`.
/// `inertia` and `principal_axes` are row-major.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithAreaMass {
    pub area: f64,
    pub area_error: f64,
    pub centroid: [f64; 3],
    pub centroid_error: f64,
    pub inertia: [f64; 9],
    pub inertia_error: f64,
    pub principal_moments: [f64; 3],
    pub principal_axes: [f64; 9],
    pub radii: [f64; 3],
    pub accuracy_met: i32,
}

/// A curve's length mass properties (`cadaclysm_blacksmith_nurbs_curve_mass`), per unit length
/// density, each figure beside its error estimate. `inertia` and `principal_axes` are row-major.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithLengthMass {
    pub length: f64,
    pub length_error: f64,
    pub centroid: [f64; 3],
    pub centroid_error: f64,
    pub inertia: [f64; 9],
    pub inertia_error: f64,
    pub principal_moments: [f64; 3],
    pub principal_axes: [f64; 9],
    pub radii: [f64; 3],
    pub accuracy_met: i32,
    pub from_polyline: i32,
}

/// The facts beside a curve of a `CadaclysmBlacksmithCurveList`: its contour `plane`, `closed`
/// and `exact` (1 or 0), and its fit `error`.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithCurveInfo {
    pub plane: u32,
    pub closed: i32,
    pub exact: i32,
    pub error: f64,
}

/// A curve's bending at a parameter (`cadaclysm_blacksmith_nurbs_curve_curvature`): `kappa`
/// (1 / radius), the unit tangent, the unit normal toward the centre, the binormal and the
/// centre of the osculating circle. On a straight piece `kappa` is 0, `normal` and `binormal`
/// are zero and `has_centre` is 0.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithCurvature {
    pub kappa: f64,
    pub tangent: [f64; 3],
    pub normal: [f64; 3],
    pub binormal: [f64; 3],
    pub centre: [f64; 3],
    pub has_centre: i32,
}

/// How well two faces meet along their sides (`cadaclysm_blacksmith_continuity`): the largest
/// gap, the largest angle between the normals and the largest curvature difference, each with
/// where it was found, and how many points were asked.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithContinuity {
    pub gap: f64,
    pub gap_at: [f64; 3],
    pub angle: f64,
    pub angle_at: [f64; 3],
    pub curvature: f64,
    pub curvature_at: [f64; 3],
    pub samples: u32,
}

/// How smoothly a curve runs through its own knots (`cadaclysm_blacksmith_nurbs_curve_knot_continuity`):
/// the largest turn of its tangent in radians and jump of its curvature vector, each with the
/// parameter and the point it was found at.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithKnotContinuity {
    pub angle: f64,
    pub angle_parameter: f64,
    pub angle_at: [f64; 3],
    pub curvature: f64,
    pub curvature_parameter: f64,
    pub curvature_at: [f64; 3],
}

/// Where a face's Gaussian and mean curvature change sign (`cadaclysm_blacksmith_curvature_turns`):
/// how many separate areas of each sign the sample grid finds for each, how many points it found
/// between opposite signs, and the grid's steps each way.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithCurvatureTurns {
    pub gaussian_positive: u32,
    pub gaussian_negative: u32,
    pub gaussian_turns: u32,
    pub mean_positive: u32,
    pub mean_negative: u32,
    pub mean_turns: u32,
    pub samples: u32,
}

/// The worst kink of the highlight lines crossing an edge (`cadaclysm_blacksmith_highlight_kink`):
/// the angle, where along the edge, the light tube that shows it and how many points were read.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithHighlightKink {
    pub angle: f64,
    pub at: [f64; 3],
    pub light_point: [f64; 3],
    pub light_direction: [f64; 3],
    pub samples: u32,
}

/// A point of a face and the draft angle there (`cadaclysm_blacksmith_draft_angle_at`): the point,
/// its surface parameters (NaN where there are none), the outward unit normal there, the angle.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithDraftPoint {
    pub point: [f64; 3],
    pub uv: [f64; 2],
    pub normal: [f64; 3],
    pub angle: f64,
}

/// One face's draft over a body (`cadaclysm_blacksmith_draft_analysis_face`): the face, its angle
/// band, its areas by band and undercut, and its kind (a `CADACLYSM_BLACKSMITH_DRAFT_*`).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithFaceDraft {
    pub face: u32,
    pub min: f64,
    pub max: f64,
    pub area: f64,
    pub positive: f64,
    pub negative: f64,
    pub vertical: f64,
    pub undercut: f64,
    pub kind: u32,
}

/// How a sheet-metal part is made (`cadaclysm_blacksmith_sheet_rule_default` fills one): the
/// thickness, inner bend radius, K-factor, the bend relief (a `CADACLYSM_BLACKSMITH_RELIEF_*`)
/// and its width and depth, the corner relief (a `CADACLYSM_BLACKSMITH_CORNER_*`) and its size,
/// and the gap between two flanges meeting at a corner.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithSheetRule {
    pub thickness: f64,
    pub bend_radius: f64,
    pub k_factor: f64,
    pub relief: u32,
    pub relief_width: f64,
    pub relief_depth: f64,
    pub corner: u32,
    pub corner_size: f64,
    pub miter_gap: f64,
}

/// A sheet body as `cadaclysm_blacksmith_sheet_info` reads it: its thickness, the flat face it
/// is laid from, and how many bends it has.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithSheetInfo {
    pub thickness: f64,
    pub fixed_face: u32,
    pub bend_count: u32,
}

/// One bend of a sheet body (`cadaclysm_blacksmith_sheet_bends`): its two faces, inner radius,
/// signed angle, axis (a point and a unit direction) and line (two points).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithBendInfo {
    pub a_face: u32,
    pub b_face: u32,
    pub radius: f64,
    pub angle: f64,
    pub axis: [f64; 6],
    pub line: [f64; 6],
}

/// One bend's own allowance, deduction or K-factor for `cadaclysm_blacksmith_flat_pattern_with`:
/// `face` either cylinder face of the bend, `kind` a `CADACLYSM_BLACKSMITH_BEND_*` code, `value`
/// the number. 16 bytes.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithBendOverride {
    pub face: u32,
    pub kind: u32,
    pub value: f64,
}

/// One bend zone of a flat pattern (`cadaclysm_blacksmith_flat_pattern_bend`): its centre,
/// start and end lines (x0, y0, x1, y1 each), signed angle, inner radius, K-factor, `up` (1 when
/// it bends up), allowance and deduction.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithFlatBend {
    pub centre: [f64; 4],
    pub start: [f64; 4],
    pub end: [f64; 4],
    pub angle: f64,
    pub radius: f64,
    pub k_factor: f64,
    pub up: u32,
    pub allowance: f64,
    pub deduction: f64,
}

/// One formed feature of a flat pattern (`cadaclysm_blacksmith_flat_pattern_form`): its `kind`
/// (a `CADACLYSM_BLACKSMITH_FORM_*`), `lanced` (1 when the press cuts the sheet there) and its
/// `centre` in the flat's plane.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithFlatForm {
    pub kind: u32,
    pub lanced: u32,
    pub centre: [f64; 2],
}

/// A bend to fold (`cadaclysm_blacksmith_fold_flat`): its line across the flat (x0, y0, x1,
/// y1), signed angle, inner radius and K-factor.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithBend {
    pub line: [f64; 4],
    pub angle: f64,
    pub radius: f64,
    pub k_factor: f64,
}

/// Where a point lies against a face (`cadaclysm_blacksmith_face_point`): its nearest point of
/// the face, that point's `uv`, the distance to it and `where` 0 inside, 1 boundary, 2 off.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithFacePoint {
    pub point: [f64; 3],
    pub uv: [f64; 2],
    pub distance: f64,
    pub r#where: u32,
}

/// The nearest point of an edge's curve over its range (`cadaclysm_blacksmith_edge_point`):
/// the point, the curve's parameter there, the distance to it and whether it is within the
/// tolerance.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithEdgePoint {
    pub point: [f64; 3],
    pub t: f64,
    pub distance: f64,
    pub on: bool,
}

/// How an edge's two faces meet (`cadaclysm_blacksmith_edge_convexity`): `kind` 0 smooth,
/// 1 convex, 2 concave, 3 mixed, 4 open; the smallest and largest signed turn and where; the
/// points asked.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithEdgeConvexity {
    pub kind: u32,
    pub angle_min: f64,
    pub angle_max: f64,
    pub at_min: [f64; 3],
    pub at_max: [f64; 3],
    pub samples: u32,
}

/// The angle between two entities (`cadaclysm_blacksmith_angle_between`), a point on each and
/// `kind` 0 planes, 1 lines, 2 a line and a plane.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithAngle {
    pub angle: f64,
    pub at_a: [f64; 3],
    pub at_b: [f64; 3],
    pub kind: u32,
}

/// A face's smallest radius of curvature (`cadaclysm_blacksmith_face_minimum_radius`).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithMinimumRadius {
    pub radius: f64,
    pub curvature: f64,
    pub at: [f64; 3],
    pub uv: [f64; 2],
    pub direction: [f64; 3],
    pub samples: u32,
}

/// A profile's area properties in its own plane (`cadaclysm_blacksmith_profile_area_properties`).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithAreaProperties {
    pub area: f64,
    pub area_error: f64,
    pub perimeter: f64,
    pub centroid: [f64; 2],
    pub centroid_error: f64,
    pub second_moments: [f64; 3],
    pub moments_error: f64,
    pub principal_moments: [f64; 2],
    pub principal_axes: [f64; 4],
    pub accuracy_met: bool,
}

/// A gear's key circles and thickness, written by the `cadaclysm_blacksmith_profile_gear_*`
/// calls on success only; `base_radius` NaN for cycloidal gearing.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithGearReport {
    pub pitch_radius: f64,
    pub base_radius: f64,
    pub tip_radius: f64,
    pub root_radius: f64,
    pub thickness: f64,
    pub undercut: bool,
}

/// Where `cadaclysm_blacksmith_contact_settle` left the follower, written on success only: the
/// point, normal and touching segments NaN / `u32::MAX` without `contact`.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithSettle {
    pub value: f64,
    pub contact: bool,
    pub recoiled: bool,
    pub point_x: f64,
    pub point_y: f64,
    pub normal_x: f64,
    pub normal_y: f64,
    pub driver_loop: u32,
    pub driver_segment: u32,
    pub follower_loop: u32,
    pub follower_segment: u32,
    pub steps: u32,
}

/// One side of the hole `cadaclysm_blacksmith_n_sided_patch` fills: a sheet's side, or (where
/// `sheet` is NULL) a curve met at G0.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithPatchBoundary {
    pub sheet: *const CadaclysmBlacksmithSolid,
    pub face: u32,
    pub side: u32,
    pub from: f64,
    pub to: f64,
    pub level: u32,
    pub curve: *const CadaclysmBlacksmithNurbsCurve,
}

/// How well an N-sided patch meets (`cadaclysm_blacksmith_n_sided_patch`'s `report_out`).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithPatchReport {
    pub faces: u32,
    pub boundary: CadaclysmBlacksmithContinuity,
    pub internal: CadaclysmBlacksmithContinuity,
    pub corner_angle: f64,
}

/// A face a matched loft's end or a matched network's side meets
/// (`cadaclysm_blacksmith_loft_matched`, `cadaclysm_blacksmith_network_surface_matched`): face
/// `face` of `solid` at G`level` (0, 1 or 2), the surface leaving it `weight` times as fast as
/// it would unmatched (0 or NaN: 1). A NULL `solid` leaves the end or side free.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithFaceMatch {
    pub solid: *const CadaclysmBlacksmithSolid,
    pub face: u32,
    pub level: u32,
    pub weight: f64,
}

/// A face's curvature at one point (`cadaclysm_blacksmith_face_curvature_at`), signed about its
/// outward normal.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithFaceCurvature {
    pub point: [f64; 3],
    pub uv: [f64; 2],
    pub normal: [f64; 3],
    pub max: f64,
    pub min: f64,
    pub max_direction: [f64; 3],
    pub min_direction: [f64; 3],
    pub gaussian: f64,
    pub mean: f64,
}

/// The least and greatest of one figure over a face, and where each is.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithRange {
    pub min: f64,
    pub max: f64,
    pub min_at: [f64; 3],
    pub max_at: [f64; 3],
}

/// A face's curvature over all of it (`cadaclysm_blacksmith_face_curvature_map`).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithFaceCurvatureMap {
    pub samples: u32,
    pub gaussian: CadaclysmBlacksmithRange,
    pub mean: CadaclysmBlacksmithRange,
    pub max: CadaclysmBlacksmithRange,
    pub min: CadaclysmBlacksmithRange,
    pub radius: f64,
    pub radius_at: [f64; 3],
}

/// A face's slope against a direction (`cadaclysm_blacksmith_face_slope`), in radians.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithFaceSlope {
    pub samples: u32,
    pub angle: CadaclysmBlacksmithRange,
}

/// How far points or another face stand off a face (`cadaclysm_blacksmith_points_deviation`,
/// `cadaclysm_blacksmith_faces_deviation`).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithDeviation {
    pub count: u32,
    pub within: u32,
    pub max: f64,
    pub max_at: [f64; 3],
    pub mean: f64,
    pub rms: f64,
    pub low: f64,
    pub high: f64,
    pub angle: f64,
    pub angle_at: [f64; 3],
}

/// A face's tangent plane at a point of one of its edges
/// (`cadaclysm_blacksmith_face_tangent_plane_at_edge`).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithEdgeTangentPlane {
    pub point: [f64; 3],
    pub normal: [f64; 3],
    pub tangent: [f64; 3],
    pub inward: [f64; 3],
}

/// What `cadaclysm_blacksmith_join_sheets` did.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithJoinReport {
    pub sewn: u32,
    pub naked_before: u32,
    pub naked_after: u32,
    pub refused: u32,
    pub turned: u32,
    pub worst_gap: f64,
    pub closed: i32,
}

/// A curve in space, always a NURBS. Opaque, immutable; freed with
/// `cadaclysm_blacksmith_nurbs_curve_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithNurbsCurve {
    _private: [u8; 0],
}

/// An owned list of curves with their facts (face isocurves, section and contour curves).
/// Opaque; read with `cadaclysm_blacksmith_curve_list_*`, freed with
/// `cadaclysm_blacksmith_curve_list_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithCurveList {
    _private: [u8; 0],
}

/// A hatch: boundary loops on a plane and the pattern that fills them. Immutable; opaque,
/// freed with `cadaclysm_blacksmith_hatch_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithHatch {
    _private: [u8; 0],
}

/// A chain of curves walked as one curve. Opaque; freed with
/// `cadaclysm_blacksmith_composite_curve_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithCompositeCurve {
    _private: [u8; 0],
}

/// The samples of one divide call. Opaque; read with `cadaclysm_blacksmith_samples_at`,
/// freed with `cadaclysm_blacksmith_samples_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithSamples {
    _private: [u8; 0],
}

/// A reusable point-in-body classifier. Opaque; freed with `cadaclysm_blacksmith_classifier_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithClassifier {
    _private: [u8; 0],
}

/// A reusable nearest-point search. Opaque; freed with `cadaclysm_blacksmith_projector_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithProjector {
    _private: [u8; 0],
}

/// An exact triangle mesh and its search tree. Opaque; freed with
/// `cadaclysm_blacksmith_triangle_mesh_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithTriangleMesh {
    _private: [u8; 0],
}

/// An exact untrimmed NURBS surface. Opaque; freed with `cadaclysm_blacksmith_nurbs_surface_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithNurbsSurface {
    _private: [u8; 0],
}

/// A hidden-line view of solids or meshes, from `cadaclysm_blacksmith_hlr` /
/// `cadaclysm_blacksmith_hlr_mesh`. Opaque; freed with `cadaclysm_blacksmith_hlr_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithHlr {
    _private: [u8; 0],
}

/// A flat drawing page, from `cadaclysm_blacksmith_page_new`. Opaque; freed with
/// `cadaclysm_blacksmith_page_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithPage {
    _private: [u8; 0],
}

/// How the solids are seen and what is drawn (`cadaclysm_blacksmith_hlr_options_init` fills
/// it). `projection` 0 parallel (`direction`, `up`), 1 perspective (`eye`, `target`, `up`).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct CadaclysmBlacksmithHlrOptions {
    pub size: u32,
    pub projection: u32,
    pub direction: [f64; 3],
    pub up: [f64; 3],
    pub eye: [f64; 3],
    pub target: [f64; 3],
    pub tolerance: f64,
    pub smooth_angle: f64,
    pub feature_angle: f64,
    pub iso: u32,
    pub reserved: u32,
}

/// One line of a hidden-line view (`cadaclysm_blacksmith_hlr_line`): its kind, whether it is
/// seen, its solid, what it is a span of, and how many Béziers draw it.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct CadaclysmBlacksmithHlrLine {
    pub kind: u32,
    pub visible: u32,
    pub solid: u32,
    pub source_kind: u32,
    pub source: u32,
    pub source2: u32,
    pub bezier_count: u32,
    pub reserved: u32,
    pub length2d: f64,
    pub length3d: f64,
}

/// What a view's hidden-line removal did (`cadaclysm_blacksmith_hlr_report`).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct CadaclysmBlacksmithHlrReport {
    pub candidates: u32,
    pub segments: u32,
    pub crossings: u32,
    pub pieces: u32,
    pub degenerate: u32,
    pub rays: u32,
    pub mesh_hits: u32,
    pub rejected: u32,
    pub grazes: u32,
    pub unsettled: u32,
    pub mesh_only: u32,
    pub fallback_edges: u32,
    pub failed_solids: u32,
    pub reserved: u32,
    pub candidate_length: f64,
    pub degenerate_length: f64,
    pub tolerance: f64,
}

/// One answer of an R-tree search, `within` or `nearest`: the entry's id and the distance from
/// the query point to its box (0 inside it, and 0 for every search hit).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithRTreeHit {
    pub id: u32,
    pub distance: f64,
}

/// One overlapping pair of R-tree entry ids (`a` from the first tree for `rtree_overlaps`,
/// `a <= b` for `rtree_self_overlaps`).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithRTreePair {
    pub a: u32,
    pub b: u32,
}

/// An R*-tree over boxes with ids. Opaque; freed with `cadaclysm_blacksmith_rtree_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithRTree {
    _private: [u8; 0],
}

/// The hits of one R-tree query. Opaque; read with `cadaclysm_blacksmith_rtree_hits_at`, freed
/// with `cadaclysm_blacksmith_rtree_hits_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithRTreeHits {
    _private: [u8; 0],
}

/// The pairs of one R-tree overlap query. Opaque; read with `cadaclysm_blacksmith_rtree_pairs_at`,
/// freed with `cadaclysm_blacksmith_rtree_pairs_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithRTreePairs {
    _private: [u8; 0],
}

/// The interpolator modes, `CADACLYSM_BLACKSMITH_INTERPOLATE_*`: the sample at `floor(t + 1/2)`.
pub const CADACLYSM_BLACKSMITH_INTERPOLATE_NEAREST: u32 = 0;
/// Straight between neighbouring samples.
pub const CADACLYSM_BLACKSMITH_INTERPOLATE_LINEAR: u32 = 1;
/// Linear on a cosine ease, flat at every sample.
pub const CADACLYSM_BLACKSMITH_INTERPOLATE_COSINE: u32 = 2;
/// Bourke's cubic through every sample.
pub const CADACLYSM_BLACKSMITH_INTERPOLATE_CUBIC: u32 = 3;
/// Catmull-Rom: through every sample, C1.
pub const CADACLYSM_BLACKSMITH_INTERPOLATE_CATMULL_ROM: u32 = 4;

/// What `cadaclysm_blacksmith_nurbs_curve_conic_type` reads a curve as, `CADACLYSM_BLACKSMITH_CONIC_*`: not a conic.
pub const CADACLYSM_BLACKSMITH_CONIC_NONE: i32 = 0;
/// A circle.
pub const CADACLYSM_BLACKSMITH_CONIC_CIRCLE: i32 = 1;
/// An ellipse (not a circle).
pub const CADACLYSM_BLACKSMITH_CONIC_ELLIPSE: i32 = 2;
/// A hyperbola.
pub const CADACLYSM_BLACKSMITH_CONIC_HYPERBOLA: i32 = 3;
/// A parabola.
pub const CADACLYSM_BLACKSMITH_CONIC_PARABOLA: i32 = 4;

/// The animation channels, `CADACLYSM_BLACKSMITH_CHANNEL_*`: an offset, 3 numbers a key.
pub const CADACLYSM_BLACKSMITH_CHANNEL_TRANSLATE: u32 = 0;
/// Radians about the track's axis through its pivot (right-handed): 1 number a key.
pub const CADACLYSM_BLACKSMITH_CHANNEL_ROTATE: u32 = 1;
/// Factors along x, y, z about the track's pivot: 3 numbers a key.
pub const CADACLYSM_BLACKSMITH_CHANNEL_SCALE: u32 = 2;
/// Shown when above 0.5: 1 number a key, always a step-hold.
pub const CADACLYSM_BLACKSMITH_CHANNEL_VISIBLE: u32 = 3;
/// Red, green, blue: 3 numbers a key.
pub const CADACLYSM_BLACKSMITH_CHANNEL_COLOUR: u32 = 4;
/// Drawn see-through when above 0.5: 1 number a key, always a step-hold.
pub const CADACLYSM_BLACKSMITH_CHANNEL_GHOST: u32 = 5;
/// A number or vector the host reads as it likes: any dimension of at least 1.
pub const CADACLYSM_BLACKSMITH_CHANNEL_VALUE: u32 = 6;
/// Where a camera stands: 3 numbers a key. With a look track on the same target, a camera.
pub const CADACLYSM_BLACKSMITH_CHANNEL_EYE: u32 = 7;
/// The point a camera looks at: 3 numbers a key.
pub const CADACLYSM_BLACKSMITH_CHANNEL_LOOK: u32 = 8;

/// `cadaclysm_blacksmith_section_custom`'s kinds: a square hollow section.
pub const CADACLYSM_BLACKSMITH_SECTION_SQUARE_TUBE: u32 = 0;
/// A rectangular hollow section.
pub const CADACLYSM_BLACKSMITH_SECTION_RECT_TUBE: u32 = 1;
/// A circular hollow section.
pub const CADACLYSM_BLACKSMITH_SECTION_ROUND_TUBE: u32 = 2;
/// An angle.
pub const CADACLYSM_BLACKSMITH_SECTION_ANGLE: u32 = 3;
/// A parallel-flange channel.
pub const CADACLYSM_BLACKSMITH_SECTION_CHANNEL: u32 = 4;
/// An I-beam.
pub const CADACLYSM_BLACKSMITH_SECTION_I_BEAM: u32 = 5;
/// `cadaclysm_blacksmith_weldment_add`'s anchors: the profile's own origin.
pub const CADACLYSM_BLACKSMITH_ANCHOR_ORIGIN: u32 = 0;
/// The centre of the profile's bounding box.
pub const CADACLYSM_BLACKSMITH_ANCHOR_CENTRE: u32 = 1;
/// The bounding box's bottom left corner.
pub const CADACLYSM_BLACKSMITH_ANCHOR_BOTTOM_LEFT: u32 = 2;
/// The middle of its bottom side.
pub const CADACLYSM_BLACKSMITH_ANCHOR_BOTTOM: u32 = 3;
/// Its bottom right corner.
pub const CADACLYSM_BLACKSMITH_ANCHOR_BOTTOM_RIGHT: u32 = 4;
/// The middle of its left side.
pub const CADACLYSM_BLACKSMITH_ANCHOR_LEFT: u32 = 5;
/// The middle of its right side.
pub const CADACLYSM_BLACKSMITH_ANCHOR_RIGHT: u32 = 6;
/// Its top left corner.
pub const CADACLYSM_BLACKSMITH_ANCHOR_TOP_LEFT: u32 = 7;
/// The middle of its top side.
pub const CADACLYSM_BLACKSMITH_ANCHOR_TOP: u32 = 8;
/// Its top right corner.
pub const CADACLYSM_BLACKSMITH_ANCHOR_TOP_RIGHT: u32 = 9;
/// The centroid of the profile's area.
pub const CADACLYSM_BLACKSMITH_ANCHOR_CENTROID: u32 = 10;
/// `cadaclysm_blacksmith_weldment_add`'s corners: two members meeting end to end are mitred.
pub const CADACLYSM_BLACKSMITH_FRAME_MITER: u32 = 0;
/// The earlier member runs on to the later's far face, the later stops on its near face.
pub const CADACLYSM_BLACKSMITH_FRAME_BUTT: u32 = 1;
/// Both end square at the corner's point.
pub const CADACLYSM_BLACKSMITH_FRAME_SQUARE: u32 = 2;
/// `cadaclysm_blacksmith_weldment_trim`'s kinds: both members end on the bisecting plane.
pub const CADACLYSM_BLACKSMITH_JOINT_MITER: u32 = 0;
/// The first member runs on to the others' far faces, they stop on its near faces.
pub const CADACLYSM_BLACKSMITH_JOINT_BUTT: u32 = 1;
/// The others stop on the first member's near faces, the first ends square where it is.
pub const CADACLYSM_BLACKSMITH_JOINT_TRIM_TO_MEMBER: u32 = 2;
/// Every member ends square at the joint's point.
pub const CADACLYSM_BLACKSMITH_JOINT_SQUARE: u32 = 3;
/// `cadaclysm_blacksmith_assembly_explode_step`'s kinds: move the components along the direction.
pub const CADACLYSM_BLACKSMITH_EXPLODE_TRANSLATE: u32 = 0;
/// Turn the components about the direction through the pivot.
pub const CADACLYSM_BLACKSMITH_EXPLODE_ROTATE: u32 = 1;
/// Move each component straight away from the axis (the direction through the pivot).
pub const CADACLYSM_BLACKSMITH_EXPLODE_RADIAL: u32 = 2;
/// `cadaclysm_blacksmith_structure_set_corner`'s `rule`: a free end, left square.
pub const CADACLYSM_BLACKSMITH_STRUCTURE_OPEN: u32 = 0;
/// Two member ends cut on the bisecting plane.
pub const CADACLYSM_BLACKSMITH_STRUCTURE_MITER: u32 = 1;
/// The member `top` runs on to the others' far faces; the others stop on its near face.
pub const CADACLYSM_BLACKSMITH_STRUCTURE_BUTT: u32 = 2;
/// Every member ends square at the corner's point.
pub const CADACLYSM_BLACKSMITH_STRUCTURE_SQUARE: u32 = 3;
/// A free end closed by a plate (thickness, outline inset, outside or inward).
pub const CADACLYSM_BLACKSMITH_STRUCTURE_END_CAP: u32 = 4;
/// `cadaclysm_blacksmith_structure_corner_members`' end code: the member's start is here.
pub const CADACLYSM_BLACKSMITH_STRUCTURE_START: u32 = 0;
/// The member's end is here.
pub const CADACLYSM_BLACKSMITH_STRUCTURE_END: u32 = 1;
/// The member passes through here (another member's end stands on it).
pub const CADACLYSM_BLACKSMITH_STRUCTURE_THROUGH: u32 = 2;

/// A drawing file read whole (reads .dxf and .dwg files). Opaque; freed with `cadaclysm_blacksmith_drawing_file_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithDrawingFile {
    _private: [u8; 0],
}

/// Keyframe tracks over named targets. Opaque; freed with `cadaclysm_blacksmith_animation_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithAnimation {
    _private: [u8; 0],
}

/// A cancel token: armed on a thread around a call, triggered from any thread. Opaque;
/// freed with `cadaclysm_blacksmith_cancel_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithCancel {
    _private: [u8; 0],
}

/// Samples read at a fractional index. Opaque and immutable; freed with
/// `cadaclysm_blacksmith_interpolator_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithInterpolator {
    _private: [u8; 0],
}

/// An expression parsed once, evaluated against JSON environments. Opaque and immutable; freed
/// with `cadaclysm_blacksmith_expression_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithExpression {
    _private: [u8; 0],
}

/// A part document evaluated as a part. Opaque and immutable; freed with
/// `cadaclysm_blacksmith_part_evaluation_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithPartEvaluation {
    _private: [u8; 0],
}

/// A space morph. Opaque and immutable; freed with `cadaclysm_blacksmith_morph_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithMorph {
    _private: [u8; 0],
}

/// Every face's draft over a body. Opaque and immutable; read with
/// `cadaclysm_blacksmith_draft_analysis_face`, freed with `cadaclysm_blacksmith_draft_analysis_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithDraftAnalysis {
    _private: [u8; 0],
}

/// A region's medial axis. Opaque and immutable; read with `cadaclysm_blacksmith_medial_axis_*`,
/// freed with `cadaclysm_blacksmith_medial_axis_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithMedialAxis {
    _private: [u8; 0],
}

/// A sheet body laid flat. Opaque and immutable; read with `cadaclysm_blacksmith_flat_pattern_*`,
/// freed with `cadaclysm_blacksmith_flat_pattern_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithFlatPattern {
    _private: [u8; 0],
}

/// Faces of a solid laid flat. Opaque and immutable; read with `cadaclysm_blacksmith_unrolled_*`,
/// freed with `cadaclysm_blacksmith_unrolled_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithUnrolled {
    _private: [u8; 0],
}

/// Faces of a solid squished flat. Opaque and immutable; read with
/// `cadaclysm_blacksmith_squished_*`, freed with `cadaclysm_blacksmith_squished_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithSquished {
    _private: [u8; 0],
}

/// A solid's regions, region 0 first. Opaque and immutable; read with
/// `cadaclysm_blacksmith_regions_at` / `_side_at`, freed with `cadaclysm_blacksmith_regions_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithRegions {
    _private: [u8; 0],
}

/// One region of a solid: `finite` 0 for region 0, the infinite one, 1 for every other; `min` /
/// `max` the box round the faces bounding it; `sides` how many face sides bound it; `shells` 1
/// plus one per void inside it.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithRegion {
    pub finite: i32,
    pub min: [f64; 3],
    pub max: [f64; 3],
    pub sides: u32,
    pub shells: u32,
}

/// One side of one face bounding a region: the face's index and `sense` +1 where the region is
/// the side the face's normal points to, -1 the other.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithFaceSide {
    pub face: u32,
    pub sense: i32,
}

#[repr(C)]
pub struct CadaclysmBlacksmithPolylines {
    pub points: *const f32,
    /// `polyline_count + 1` entries; the last equals `point_count`.
    pub offsets: *const u32,
    pub point_count: u32,
    pub polyline_count: u32,
}

/// One colour per edge polyline (`cadaclysm_blacksmith_edge_polyline_colours`): three
/// doubles each, `-1` where the polyline is on no coloured edge; `rgb` null and `count` 0
/// where the solid has no edge paint.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithColours {
    pub rgb: *const f64,
    pub count: u32,
}

/// Triangles per face, in face order, over the mesh at the same tolerance.
#[repr(C)]
pub struct CadaclysmBlacksmithFaceTriangles {
    pub counts: *const u32,
    pub face_count: u32,
}

#[repr(C)]
pub struct CadaclysmBlacksmithEdge {
    pub kind: *const c_char,
    pub faces: *const u32,
    pub face_count: u32,
    /// Six doubles a segment: its two ends.
    pub segments: *const f64,
    pub segment_count: u32,
}

#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithPoint {
    pub x: f64,
    pub y: f64,
    pub z: f64,
}

/// On a profile: `loop_index`, `segment` and `t`, with `face` NONE. On a solid's face:
/// `face` and its (`u`, `v`), with `loop_index` and `segment` NONE.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithSpot {
    pub loop_index: u32,
    pub segment: u32,
    pub t: f64,
    pub face: u32,
    pub u: f64,
    pub v: f64,
}

/// One hit, copied out by `cadaclysm_blacksmith_hit`.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithHit {
    pub run: bool,
    pub touch: bool,
    pub start: CadaclysmBlacksmithPoint,
    pub end: CadaclysmBlacksmithPoint,
    pub a_start: CadaclysmBlacksmithSpot,
    pub a_end: CadaclysmBlacksmithSpot,
    pub b_start: CadaclysmBlacksmithSpot,
    pub b_end: CadaclysmBlacksmithSpot,
}

/// One edge's exact curve, borrowed from its solid (`cadaclysm_blacksmith_edge_curve`):
/// `knots`/`poles`/`weights` are null with zero counts where the kind has none.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithCurve {
    pub kind: *const c_char,
    pub origin: CadaclysmBlacksmithPoint,
    pub x: CadaclysmBlacksmithPoint,
    pub y: CadaclysmBlacksmithPoint,
    pub z: CadaclysmBlacksmithPoint,
    pub radius: f64,
    pub radius2: f64,
    pub t0: f64,
    pub t1: f64,
    pub degree: u32,
    pub knots: *const f64,
    pub knot_count: u32,
    /// Three doubles a control point.
    pub poles: *const f64,
    pub pole_count: u32,
    pub weights: *const f64,
}

impl Default for CadaclysmBlacksmithCurve {
    fn default() -> Self {
        CadaclysmBlacksmithCurve {
            kind: std::ptr::null(),
            origin: Default::default(),
            x: Default::default(),
            y: Default::default(),
            z: Default::default(),
            radius: 0.0,
            radius2: 0.0,
            t0: 0.0,
            t1: 0.0,
            degree: 0,
            knots: std::ptr::null(),
            knot_count: 0,
            poles: std::ptr::null(),
            pole_count: 0,
            weights: std::ptr::null(),
        }
    }
}

/// One branch of one face pair's crossing, borrowed from an intersection result
/// (`cadaclysm_blacksmith_intersection_chain`): `points` is `point_count` xyz triples.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithChain {
    pub points: *const f64,
    pub point_count: u32,
    pub face_a: u32,
    pub face_b: u32,
    pub closed: bool,
    pub tangent: bool,
    pub has_curve: bool,
}

impl Default for CadaclysmBlacksmithChain {
    fn default() -> Self {
        CadaclysmBlacksmithChain { points: std::ptr::null(), point_count: 0, face_a: 0, face_b: 0, closed: false, tangent: false, has_curve: false }
    }
}

/// A coincident face pair's shared region, borrowed from an intersection result
/// (`cadaclysm_blacksmith_intersection_overlap`): `points` is `point_count` xyz triples,
/// every ring back to back; `loop_offsets` is `loop_count` ring starts counted in points.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithOverlap {
    pub face_a: u32,
    pub face_b: u32,
    pub points: *const f64,
    pub loop_offsets: *const u32,
    pub point_count: u32,
    pub loop_count: u32,
}

impl Default for CadaclysmBlacksmithOverlap {
    fn default() -> Self {
        CadaclysmBlacksmithOverlap { face_a: 0, face_b: 0, points: std::ptr::null(), loop_offsets: std::ptr::null(), point_count: 0, loop_count: 0 }
    }
}

/// One thing wrong with one argument, copied out of a check result
/// (`cadaclysm_blacksmith_check_finding`): `kind` a static string, `argument` 0 or 1, and
/// `index`/`other` `CADACLYSM_BLACKSMITH_NONE` and `size` 0 where the kind gives none.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithFinding {
    pub kind: *const c_char,
    pub argument: u32,
    pub index: u32,
    pub other: u32,
    pub size: f64,
}

impl Default for CadaclysmBlacksmithFinding {
    fn default() -> Self {
        CadaclysmBlacksmithFinding { kind: std::ptr::null(), argument: 0, index: 0, other: 0, size: 0.0 }
    }
}

/// The crossing of two solids, from `cadaclysm_blacksmith_intersect`. Opaque; freed with
/// `cadaclysm_blacksmith_intersection_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithIntersection {
    _private: [u8; 0],
}

/// An argument check's findings, from `cadaclysm_blacksmith_check`. Opaque; freed with
/// `cadaclysm_blacksmith_check_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithCheck {
    _private: [u8; 0],
}

/// Structured diagnostics (a check's findings, a document's last evaluation), read one
/// entry at a time. Opaque and immutable; freed with `cadaclysm_blacksmith_diagnostics_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithDiagnostics {
    _private: [u8; 0],
}

/// Parts meshed once, asked pose after pose which of them interfere. Opaque; freed
/// with `cadaclysm_blacksmith_collider_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithCollider {
    _private: [u8; 0],
}

/// One `cadaclysm_blacksmith_collider_check` call's answer, read one pair at a time
/// (`cadaclysm_blacksmith_collisions_hit`) or rebuilt exactly
/// (`cadaclysm_blacksmith_collisions_solid`). Opaque; freed with
/// `cadaclysm_blacksmith_collisions_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithCollisions {
    _private: [u8; 0],
}

/// One `cadaclysm_blacksmith_collider_clash` or `cadaclysm_blacksmith_clash` call's answer,
/// read one pair at a time (`cadaclysm_blacksmith_clashes_at`) or rebuilt
/// (`cadaclysm_blacksmith_clashes_solid`, `cadaclysm_blacksmith_clashes_intersect`). Opaque,
/// immutable; freed with `cadaclysm_blacksmith_clashes_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithClashes {
    _private: [u8; 0],
}

/// One `cadaclysm_blacksmith_collider_swept_clash` or `cadaclysm_blacksmith_swept_clash`
/// call's answer, read one pair at a time (`cadaclysm_blacksmith_swept_clashes_at`,
/// `cadaclysm_blacksmith_swept_clashes_interval`), its first rows a clashes list of their own
/// (`cadaclysm_blacksmith_swept_clashes_firsts`). Opaque, immutable; freed with
/// `cadaclysm_blacksmith_swept_clashes_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithSweptClashes {
    _private: [u8; 0],
}

/// Solids meshed once for wall thickness (`cadaclysm_blacksmith_thickness_gauge_new`). Opaque;
/// freed with `cadaclysm_blacksmith_thickness_gauge_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithThicknessGauge {
    _private: [u8; 0],
}

/// The readings one gauge call made (`cadaclysm_blacksmith_thickness_gauge_measure`, `_at`).
/// Opaque, immutable; freed with `cadaclysm_blacksmith_thicknesses_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithThicknesses {
    _private: [u8; 0],
}

/// The readings one `cadaclysm_blacksmith_mesh_thickness` call made. Opaque, immutable; freed
/// with `cadaclysm_blacksmith_mesh_thicknesses_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithMeshThicknesses {
    _private: [u8; 0],
}

/// A solid's health report (`cadaclysm_blacksmith_health`): owned rows, independent of the
/// solid. Opaque; freed with `cadaclysm_blacksmith_health_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithHealth {
    _private: [u8; 0],
}

/// A heal report and the healed solid (`cadaclysm_blacksmith_healed`): owned, independent of
/// the solid. Opaque; freed with `cadaclysm_blacksmith_heal_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithHeal {
    _private: [u8; 0],
}

/// A recognition report and the recognised solid (`cadaclysm_blacksmith_recognized`): owned,
/// independent of the solid. Opaque; freed with `cadaclysm_blacksmith_recognize_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithRecognize {
    _private: [u8; 0],
}

/// What a verb did to its inputs' faces (or edges), read off the result's ids alone
/// (`cadaclysm_blacksmith_history`). Opaque; freed with `cadaclysm_blacksmith_history_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithHistory {
    _private: [u8; 0],
}

/// A SubD control cage. Opaque; freed with `cadaclysm_blacksmith_subd_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithSubd {
    _private: [u8; 0],
}

/// A 2D constraint sketch. Opaque; freed with `cadaclysm_blacksmith_sketch_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithSketch {
    _private: [u8; 0],
}

/// A cage's parts, as views into its handle: valid until the handle is freed.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithSubdParts {
    pub positions: *const f64,
    pub vertex_count: u32,
    pub face_sizes: *const u32,
    pub face_count: u32,
    pub face_indices: *const u32,
    pub index_count: u32,
    pub creases: *const u32,
    pub crease_count: u32,
    pub pins: *const u32,
    pub pin_count: u32,
    pub symmetry_axis: i32,
    pub symmetry_tolerance: f64,
    pub selection_kind: u32,
    pub selection: *const u32,
    pub selection_count: u32,
}

impl Default for CadaclysmBlacksmithSubdParts {
    fn default() -> Self {
        let none = std::ptr::null();
        CadaclysmBlacksmithSubdParts {
            positions: none as *const f64,
            vertex_count: 0,
            face_sizes: none,
            face_count: 0,
            face_indices: none,
            index_count: 0,
            creases: none,
            crease_count: 0,
            pins: none,
            pin_count: 0,
            symmetry_axis: -1,
            symmetry_tolerance: 0.0,
            selection_kind: 3,
            selection: none,
            selection_count: 0,
        }
    }
}

/// A cage's smooth surface at one level, as views valid until the handle is freed.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithSubdMesh {
    pub positions: *const f64,
    pub vertex_count: u32,
    pub normals: *const f64,
    pub indices: *const u32,
    pub index_count: u32,
    pub triangle_face: *const u32,
}

impl Default for CadaclysmBlacksmithSubdMesh {
    fn default() -> Self {
        CadaclysmBlacksmithSubdMesh {
            positions: std::ptr::null(),
            vertex_count: 0,
            normals: std::ptr::null(),
            indices: std::ptr::null(),
            index_count: 0,
            triangle_face: std::ptr::null(),
        }
    }
}

/// What `cadaclysm_blacksmith_subd_to_solid` did and how close it came.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithSubdReport {
    pub regular: u32,
    pub refined: u32,
    pub steps: u32,
    pub levels: u32,
    pub deviation: f64,
    pub g1_angle: f64,
    pub deviation_at: [f64; 3],
    pub g1_at: [f64; 3],
}

/// How `cadaclysm_blacksmith_subd_to_solid_with` packed the patches: the solid's `faces`,
/// and how many of them (`packed_faces`) hold more than one patch merged into one surface.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithSubdPacking {
    pub faces: u32,
    pub packed_faces: u32,
}

/// An axis-aligned box: `lo` and `hi`, three doubles each.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithBox {
    pub lo: [f64; 3],
    pub hi: [f64; 3],
}

/// Counts of one `cadaclysm_blacksmith_collider_check` call: the candidate pairs
/// `considered`, how many the world boxes and the oriented boxes cleared, how many
/// the share left to another call, how the rest were answered (`cached`,
/// `closed_form`, `meshed`), and how many were `refused`. `confirmed` is the subset
/// of `meshed` that were thin mesh-path overlaps sent to `common` for a final answer.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithColliderStats {
    pub considered: u32,
    pub world_boxes: u32,
    pub oriented_boxes: u32,
    pub skipped_share: u32,
    pub cached: u32,
    pub closed_form: u32,
    pub meshed: u32,
    pub refused: u32,
    pub confirmed: u32,
}

/// A pair that interferes (`overlap` true), or could not be decided (`overlap`
/// false; `text` says why, empty for an overlap). `positions` and `normals` are
/// `vertex_count` world xyz triples, three per triangle (unwelded); `indices` is
/// `index_count` entries; all empty (null, counts 0) for a refused pair. `depth` is
/// the thinnest side of the overlap's world box, 0 for a refused pair.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithCollisionHit {
    pub a: u32,
    pub b: u32,
    pub overlap: bool,
    pub depth: f64,
    pub positions: *const f64,
    pub normals: *const f64,
    pub indices: *const u32,
    pub vertex_count: u32,
    pub index_count: u32,
    pub text: *const c_char,
}

impl Default for CadaclysmBlacksmithCollisionHit {
    fn default() -> Self {
        CadaclysmBlacksmithCollisionHit {
            a: 0,
            b: 0,
            overlap: false,
            depth: 0.0,
            positions: std::ptr::null(),
            normals: std::ptr::null(),
            indices: std::ptr::null(),
            vertex_count: 0,
            index_count: 0,
            text: std::ptr::null(),
        }
    }
}

/// A pair that penetrates, touches, lies within the clearance, or could not be decided. Every
/// string borrows from the clashes handle (valid until it is freed); `kind_*` read as
/// [`CadaclysmBlacksmithClosest`]'s, `"none"` (index 0, edge `u32::MAX`) for a penetrating or
/// refused pair; `edge_*` is `u32::MAX` where there is no fillet-table edge.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithClash {
    pub a: u32,
    pub b: u32,
    pub kind: *const c_char,
    pub distance: f64,
    pub on_a: [f64; 3],
    pub on_b: [f64; 3],
    pub kind_a: *const c_char,
    pub index_a: u32,
    pub edge_a: u32,
    pub kind_b: *const c_char,
    pub index_b: u32,
    pub edge_b: u32,
    pub refined: i32,
    pub depth: f64,
    pub text: *const c_char,
}

impl Default for CadaclysmBlacksmithClash {
    fn default() -> Self {
        CadaclysmBlacksmithClash {
            a: 0,
            b: 0,
            kind: std::ptr::null(),
            distance: 0.0,
            on_a: [0.0; 3],
            on_b: [0.0; 3],
            kind_a: std::ptr::null(),
            index_a: 0,
            edge_a: u32::MAX,
            kind_b: std::ptr::null(),
            index_b: 0,
            edge_b: u32::MAX,
            refined: 0,
            depth: 0.0,
            text: std::ptr::null(),
        }
    }
}

/// One pair a swept clash call found: `a`, `b` the part indices (as [`CadaclysmBlacksmithClash`]'s),
/// `first_time` the first time the pair came within the clearance, in pose units (for a
/// refused pair, the time it was refused at), `interval_count` how many time ranges it stays
/// in clash (0 for a refused pair). The pose-wise row at `first_time` is row `i` of
/// `cadaclysm_blacksmith_swept_clashes_firsts`.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithSweptClash {
    pub a: u32,
    pub b: u32,
    pub first_time: f64,
    pub interval_count: u32,
}

/// `CadaclysmBlacksmithThickness`: one wall-thickness reading on a solid. `vertex` is
/// [`CADACLYSM_BLACKSMITH_NONE`] for a reading at a point; `sphere` is NaN for none.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithThickness {
    pub body: u32,
    pub vertex: u32,
    pub face: u32,
    pub point: [f64; 3],
    pub thickness: f64,
    pub opposite: [f64; 3],
    pub opposite_body: u32,
    pub opposite_face: u32,
    pub knife: bool,
    pub exact_thickness: f64,
    pub exact_opposite: [f64; 3],
    pub sphere: f64,
}

/// `CadaclysmBlacksmithMeshThickness`: one reading on a plain mesh.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithMeshThickness {
    pub mesh: u32,
    pub vertex: u32,
    pub thickness: f64,
    pub point: [f64; 3],
    pub opposite: [f64; 3],
    pub opposite_mesh: u32,
    pub opposite_triangle: u32,
    pub knife: bool,
}

/// `CadaclysmBlacksmithFaceThickness`: one thickness for a face. `found` false: the numbers
/// are NaN.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithFaceThickness {
    pub found: bool,
    pub thickness: f64,
    pub min: f64,
    pub max: f64,
    pub uniform: bool,
}

/// `CadaclysmBlacksmithThicknessMesh`: a gauge body's measuring mesh. Every pointer borrows
/// from the gauge (valid until it is freed); copy out before then.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct CadaclysmBlacksmithThicknessMesh {
    pub positions: *const f64,
    pub normals: *const f64,
    pub indices: *const u32,
    pub faces: *const u32,
    pub vertex_count: u32,
    pub triangle_count: u32,
}

impl Default for CadaclysmBlacksmithThicknessMesh {
    fn default() -> Self {
        CadaclysmBlacksmithThicknessMesh {
            positions: std::ptr::null(),
            normals: std::ptr::null(),
            indices: std::ptr::null(),
            faces: std::ptr::null(),
            vertex_count: 0,
            triangle_count: 0,
        }
    }
}

/// `CadaclysmBlacksmithSvgOptions`. `size` is the struct's growth room, as
/// `CadaclysmOpenOptions` on the reader library -- this crate fills it by calling
/// `cadaclysm_blacksmith_svg_options_init` first, then overrides the fields
/// [`crate::blacksmith::SvgOptions`] carries.
#[repr(C)]
pub struct CadaclysmBlacksmithSvgOptions {
    pub size: u32,
    pub up: u32,
    pub azimuth: f64,
    pub elevation: f64,
    pub fov: f64,
    pub width: f64,
    pub height: f64,
    pub margin: f64,
    pub tolerance: f64,
    pub stroke_width: f64,
    pub stroke: u32,
    pub background: u32,
    pub flags: u32,
}

/// The hits of one `cadaclysm_blacksmith_profile_hits` call. Opaque; freed with
/// `cadaclysm_blacksmith_hits_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithHits {
    _private: [u8; 0],
}

/// The profiles of one `cadaclysm_blacksmith_profile_common` call. Opaque; read with
/// `cadaclysm_blacksmith_profile_list_get`, freed with `cadaclysm_blacksmith_profile_list_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithProfileList {
    _private: [u8; 0],
}

/// A cutter. Opaque; freed with `cadaclysm_blacksmith_tool_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithTool {
    _private: [u8; 0],
}

/// A block of material a job cuts. Opaque; freed with `cadaclysm_blacksmith_stock_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithStock {
    _private: [u8; 0],
}

/// A machining job on a stock. Opaque; freed with `cadaclysm_blacksmith_job_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithJob {
    _private: [u8; 0],
}

/// The files of one `cadaclysm_blacksmith_job_gcode`/`cadaclysm_blacksmith_job_camotics` call.
/// Opaque; read with the `cadaclysm_blacksmith_programs_*` accessors, freed with
/// `cadaclysm_blacksmith_programs_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithPrograms {
    _private: [u8; 0],
}

/// What one `cadaclysm_blacksmith_job_machine` call left uncut. Opaque; read with the
/// `cadaclysm_blacksmith_report_*` accessors, freed with `cadaclysm_blacksmith_report_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithReport {
    _private: [u8; 0],
}

/// Every operation added to a job, from `cadaclysm_blacksmith_job_operations`. Opaque; read
/// with the `cadaclysm_blacksmith_operations_*` accessors, freed with
/// `cadaclysm_blacksmith_operations_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithOperations {
    _private: [u8; 0],
}

/// Cutting data keyed by stock material and tool material, from
/// `cadaclysm_blacksmith_cutting_table_new`. Opaque; freed with
/// `cadaclysm_blacksmith_cutting_table_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithCuttingTable {
    _private: [u8; 0],
}

/// A job's estimated machining time, from `cadaclysm_blacksmith_job_machining_time`. Opaque;
/// read with the `cadaclysm_blacksmith_machining_time_*` accessors, freed with
/// `cadaclysm_blacksmith_machining_time_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithMachiningTime {
    _private: [u8; 0],
}

/// One meshed tessellation of a solid, held independently of it. Opaque: owned, made with
/// `cadaclysm_blacksmith_tessellation`, freed with `cadaclysm_blacksmith_tessellation_free`.
/// The accessors' pointers borrow from **this handle**, not the solid, and stay valid until
/// it is freed -- whatever happens to the solid meanwhile: re-meshed at any tolerance,
/// freed itself. The Rust SDK's own API stays borrow-checked (`&mut self`); this struct and
/// its six entry points exist only so `sys.rs` matches the header for the parity gate.
#[repr(C)]
pub struct CadaclysmBlacksmithTessellation {
    _private: [u8; 0],
}

/// One solid meshed for a solver. Opaque: owned, and freed with
/// `cadaclysm_blacksmith_fem_mesh_free`. Every pointer any accessor writes is borrowed
/// from it -- **except** the `.msh` text, which is the caller's and is released with
/// `cadaclysm_blacksmith_string_free`, where the reader library's is a borrowed slot on
/// its own handle.
#[repr(C)]
pub struct CadaclysmBlacksmithFemMesh {
    _private: [u8; 0],
}

/// `CadaclysmBlacksmithFemOptions`, the kernel's twin of `CadaclysmFemOptions`: `size` is
/// the struct's growth room, filled by `cadaclysm_blacksmith_fem_options_init` as
/// `CadaclysmBlacksmithSvgOptions` is filled by its own init.
#[repr(C)]
pub struct CadaclysmBlacksmithFemOptions {
    pub size: usize,
    pub tolerance: f64,
    pub max_size: f64,
}

/// A set of straight-sided polygons in the plane. Opaque; freed with
/// `cadaclysm_blacksmith_polygon_set_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithPolygonSet {
    _private: [u8; 0],
}

/// The pieces of a polyline a polygon set clipped. Opaque; read with
/// `cadaclysm_blacksmith_polygon_set_lines_view`, freed with
/// `cadaclysm_blacksmith_polygon_set_lines_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithPolygonSetLines {
    _private: [u8; 0],
}

/// `CadaclysmBlacksmithPolygonSetView`: a polygon set as flat rings -- the points, the
/// points in each ring, the rings in each polygon (outer first) -- borrowed from the set.
#[repr(C)]
#[derive(Clone, Copy)]
pub struct CadaclysmBlacksmithPolygonSetView {
    pub xy: *const f64,
    pub point_count: u32,
    pub ring_sizes: *const u32,
    pub ring_count: u32,
    pub polygon_rings: *const u32,
    pub polygon_count: u32,
}

/// `CadaclysmBlacksmithPolygonSetLinesView`: clipped polylines as flat points and the points
/// in each, borrowed from the handle.
#[repr(C)]
#[derive(Clone, Copy)]
pub struct CadaclysmBlacksmithPolygonSetLinesView {
    pub xy: *const f64,
    pub point_count: u32,
    pub sizes: *const u32,
    pub count: u32,
}

/// `CadaclysmBlacksmithFemMeshView`: the flat arrays of one FEM mesh and its summary, every
/// pointer borrowed from the handle and read once when it is made.
#[repr(C)]
#[derive(Clone, Copy)]
pub struct CadaclysmBlacksmithFemMeshView {
    pub nodes: *const f64,
    pub node_count: u32,
    pub triangles: *const u32,
    pub triangle_count: u32,
    pub triangle_face: *const u32,
    pub node_kind: *const u32,
    pub node_entity: *const u32,
    pub face_count: u32,
    pub edge_count: u32,
    pub vertex_count: u32,
    pub open_edge_count: u32,
    pub folded_edge_count: u32,
    pub watertight: bool,
    pub from_mesh: bool,
    pub min_angle: f64,
    pub worst_triangle: u32,
    pub longest_edge: f64,
}

/// `CadaclysmBlacksmithFemEdge`: one B-rep edge of a FEM mesh. `id` is the **solid's own**
/// edge id; `face_b` and `end_b` are [`CADACLYSM_BLACKSMITH_NONE`] where there is none, and
/// `0` is a real face and a real vertex.
#[repr(C)]
#[derive(Clone, Copy)]
pub struct CadaclysmBlacksmithFemEdge {
    pub id: u32,
    pub nodes: *const u32,
    pub node_count: u32,
    pub runs: *const u32,
    pub run_count: u32,
    pub face_a: u32,
    pub face_b: u32,
    pub end_a: u32,
    pub end_b: u32,
    pub closed: bool,
    pub seam: bool,
}

/// `CadaclysmBlacksmithFemVertex`: one B-rep vertex of a FEM mesh. `point` is zeroed and
/// meaningless unless `has_position`.
#[repr(C)]
#[derive(Clone, Copy)]
pub struct CadaclysmBlacksmithFemVertex {
    pub node: u32,
    pub point: [f64; 3],
    pub has_position: bool,
}

/// A blacksmith document: nodes, parameters, history, branches and an evaluation cache.
/// Opaque, mutable, one thread at a time; freed with `cadaclysm_blacksmith_document_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithDocument {
    _private: [u8; 0],
}

/// A frame of structure members. Opaque, mutable; freed with `cadaclysm_blacksmith_weldment_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithWeldment {
    _private: [u8; 0],
}

/// Bodies grouped into a cut list. Opaque and immutable; read with
/// `cadaclysm_blacksmith_cut_list_*`, freed with `cadaclysm_blacksmith_cut_list_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithCutList {
    _private: [u8; 0],
}

/// One structure member (`cadaclysm_blacksmith_weldment_member_info`): its line, frame
/// (origin, x, y, z), stock length, end cut angles, group and the member each end stops on
/// (-1 none).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithMemberInfo {
    pub start: [f64; 3],
    pub end: [f64; 3],
    pub frame: [f64; 12],
    pub length: f64,
    pub angle_start: f64,
    pub angle_end: f64,
    pub group: u32,
    pub rests_start: i32,
    pub rests_end: i32,
}

/// One group of a cut list (`cadaclysm_blacksmith_cut_list_group`): one body's stock length,
/// its end angles from square (NaN for an end that is no plane), its volume and how many.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithCutGroup {
    pub length: f64,
    pub angle_low: f64,
    pub angle_high: f64,
    pub volume: f64,
    pub count: u32,
}

/// The candidates `cadaclysm_blacksmith_infer_joints` found, best first. Opaque; read with
/// `cadaclysm_blacksmith_joint_candidate*`, freed with `cadaclysm_blacksmith_joint_candidates_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithJointCandidates {
    _private: [u8; 0],
}

/// One proposed joint (`cadaclysm_blacksmith_joint_candidate`): the contact frame (origin, x,
/// y, z), its score in (0, 1], and the faces and edge-table edges of each solid it rests on
/// (-1 none). 120 bytes.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithJointCandidate {
    pub frame: [f64; 12],
    pub score: f64,
    pub face_a: i32,
    pub face_b: i32,
    pub edge_a: i32,
    pub edge_b: i32,
}

/// A nesting's answer (`cadaclysm_blacksmith_nest`). Opaque and immutable; freed with
/// `cadaclysm_blacksmith_nest_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithNest {
    _private: [u8; 0],
}

/// A structure system (`cadaclysm_blacksmith_structure_new`). Opaque, mutable; freed with
/// `cadaclysm_blacksmith_structure_free`.
#[repr(C)]
pub struct CadaclysmBlacksmithStructure {
    _private: [u8; 0],
}

/// One placed copy (`cadaclysm_blacksmith_nest_placement`): `transform` `[a, b, c, d, e, f]`
/// takes the part's own `(x, y)` to `(a x + b y + c, d x + e y + f)` on its sheet, `angle` the
/// rotation in radians, `part` the profile's index, `copy` which of its copies, `sheet` the
/// sheet's index.
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithNestPlacement {
    pub transform: [f64; 6],
    pub angle: f64,
    pub part: u32,
    pub copy: u32,
    pub sheet: u32,
}

/// One record of a structure system's corner table (`cadaclysm_blacksmith_structure_corner`):
/// its `point`, an end cap's `cap_thickness` and `cap_offset`, how many members meet there,
/// its `rule`, the member on `top` of a butt (-1 otherwise) and `cap_inward` (1 set into the
/// bore).
#[repr(C)]
#[derive(Clone, Copy, Debug, Default)]
pub struct CadaclysmBlacksmithStructureCorner {
    pub point: [f64; 3],
    pub cap_thickness: f64,
    pub cap_offset: f64,
    pub member_count: u32,
    pub rule: u32,
    pub top: i32,
    pub cap_inward: i32,
}

/// `CadaclysmBlacksmithProgress`: `(phase, done, total, user)`, or null for none.
pub type CadaclysmBlacksmithProgress = Option<unsafe extern "C" fn(*const c_char, usize, usize, *mut c_void)>;

/// `CadaclysmBlacksmithDocumentProgress`: `(node, phase, done, total, user)`, or null for none.
pub type CadaclysmBlacksmithDocumentProgress = Option<unsafe extern "C" fn(*const c_char, *const c_char, usize, usize, *mut c_void)>;

type Solid = CadaclysmBlacksmithSolid;
type Assembly = CadaclysmBlacksmithAssembly;
type Profile = CadaclysmBlacksmithProfile;
type Path2 = CadaclysmBlacksmithPath;
type SweepPath = CadaclysmBlacksmithSweepPath;
type Progress = CadaclysmBlacksmithProgress;
type DocumentProgress = CadaclysmBlacksmithDocumentProgress;
type Hits = CadaclysmBlacksmithHits;
type Samples = CadaclysmBlacksmithSamples;
type CurveList = CadaclysmBlacksmithCurveList;
type CompositeCurve = CadaclysmBlacksmithCompositeCurve;
type NurbsCurve = CadaclysmBlacksmithNurbsCurve;
type Intersection = CadaclysmBlacksmithIntersection;
type Check = CadaclysmBlacksmithCheck;
type Diagnostics = CadaclysmBlacksmithDiagnostics;
type ProfileList = CadaclysmBlacksmithProfileList;
type PolygonSet = CadaclysmBlacksmithPolygonSet;
type PolygonSetLines = CadaclysmBlacksmithPolygonSetLines;
type Tool = CadaclysmBlacksmithTool;
type Stock = CadaclysmBlacksmithStock;
type Job = CadaclysmBlacksmithJob;
type Programs = CadaclysmBlacksmithPrograms;
type Report = CadaclysmBlacksmithReport;
type Operations = CadaclysmBlacksmithOperations;
type CuttingTable = CadaclysmBlacksmithCuttingTable;
type MachiningTime = CadaclysmBlacksmithMachiningTime;
type Fem = CadaclysmBlacksmithFemMesh;
type Collider = CadaclysmBlacksmithCollider;
type Classifier = CadaclysmBlacksmithClassifier;
type Projector = CadaclysmBlacksmithProjector;
type TriangleMesh = CadaclysmBlacksmithTriangleMesh;
type NurbsSurface = CadaclysmBlacksmithNurbsSurface;
type Hlr = CadaclysmBlacksmithHlr;
type Page = CadaclysmBlacksmithPage;
type RTree = CadaclysmBlacksmithRTree;
type RTreeHits = CadaclysmBlacksmithRTreeHits;
type RTreePairs = CadaclysmBlacksmithRTreePairs;
type Interpolator = CadaclysmBlacksmithInterpolator;
type Expression = CadaclysmBlacksmithExpression;
type PartEvaluation = CadaclysmBlacksmithPartEvaluation;
type Morph = CadaclysmBlacksmithMorph;
type Animation = CadaclysmBlacksmithAnimation;
type Cancel = CadaclysmBlacksmithCancel;
type DrawingFile = CadaclysmBlacksmithDrawingFile;
type Regions = CadaclysmBlacksmithRegions;
type DraftAnalysis = CadaclysmBlacksmithDraftAnalysis;
type MedialAxis = CadaclysmBlacksmithMedialAxis;
type FlatPattern = CadaclysmBlacksmithFlatPattern;
type Unrolled = CadaclysmBlacksmithUnrolled;
type Squished = CadaclysmBlacksmithSquished;
type Collisions = CadaclysmBlacksmithCollisions;
type Clashes = CadaclysmBlacksmithClashes;
type SweptClashes = CadaclysmBlacksmithSweptClashes;
type ThicknessGauge = CadaclysmBlacksmithThicknessGauge;
type Thicknesses = CadaclysmBlacksmithThicknesses;
type MeshThicknesses = CadaclysmBlacksmithMeshThicknesses;
type Health = CadaclysmBlacksmithHealth;
type Heal = CadaclysmBlacksmithHeal;
type Recognize = CadaclysmBlacksmithRecognize;
type History = CadaclysmBlacksmithHistory;
type Subd = CadaclysmBlacksmithSubd;
type Sketch = CadaclysmBlacksmithSketch;
type BoxShape = CadaclysmBlacksmithBox;
type Tessellation = CadaclysmBlacksmithTessellation;
type Document = CadaclysmBlacksmithDocument;
type Weldment = CadaclysmBlacksmithWeldment;
type CutList = CadaclysmBlacksmithCutList;
type JointCandidates = CadaclysmBlacksmithJointCandidates;
type Nest = CadaclysmBlacksmithNest;
type Structure = CadaclysmBlacksmithStructure;
type Hatch = CadaclysmBlacksmithHatch;

entry_points! {
    web; Api, ENTRY_POINTS;
    fn cadaclysm_blacksmith_last_error() -> *const c_char;
    fn cadaclysm_blacksmith_last_error_cancelled() -> bool;
    fn cadaclysm_blacksmith_cancel_new(timeout_seconds: f64) -> *mut Cancel;
    fn cadaclysm_blacksmith_cancel_trigger(cancel: *const Cancel);
    fn cadaclysm_blacksmith_cancel_triggered(cancel: *const Cancel) -> bool;
    fn cadaclysm_blacksmith_cancel_free(cancel: *mut Cancel);
    fn cadaclysm_blacksmith_cancel_arm(cancel: *const Cancel);
    fn cadaclysm_blacksmith_cancel_disarm();
    fn cadaclysm_blacksmith_set_thread_count(count: u32);
    fn cadaclysm_blacksmith_thread_count() -> u32;
    fn cadaclysm_blacksmith_version() -> *const c_char;
    fn cadaclysm_blacksmith_build_date() -> *const c_char;
    fn cadaclysm_blacksmith_build() -> *const c_char;
    fn cadaclysm_blacksmith_license_set(text_or_path: *const c_char) -> bool;
    fn cadaclysm_blacksmith_license_info() -> *const c_char;
    fn cadaclysm_blacksmith_license_notice_count() -> u64;
    fn cadaclysm_blacksmith_brep_layout_id() -> *const c_char;
    fn cadaclysm_blacksmith_from_brep(brep: *const c_void, layout_id: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_free(solid: *mut Solid);
    fn cadaclysm_blacksmith_profile_free(profile: *mut Profile);
    fn cadaclysm_blacksmith_string_free(s: *mut c_char);

    fn cadaclysm_blacksmith_profile_rect(w: f64, h: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_circle(r: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_slot(cx: f64, cy: f64, length: f64, r: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_polygon(xy: *const f64, count: usize) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_regular_polygon(cx: f64, cy: f64, radius: f64, sides: u32, angle: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_circumscribed_polygon(cx: f64, cy: f64, radius: f64, sides: u32, angle: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_star(cx: f64, cy: f64, outer: f64, inner: f64, points: u32, angle: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_spline(
        xy: *const f64,
        count: usize,
        degree: u32,
        weights: *const f64,
        closed: bool
    ) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_round(
        profile: *const Profile,
        radius: f64,
        corners: *const u32,
        count: usize,
        open: bool
    ) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_chain(pieces: *const *const Profile, count: usize, tolerance: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_polyline(xy: *const f64, count: usize, closed: bool) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_arc(cx: f64, cy: f64, r: f64, a0: f64, a1: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_arc_through(x0: f64, y0: f64, xm: f64, ym: f64, x1: f64, y1: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_ellipse(cx: f64, cy: f64, rx: f64, ry: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_gear_involute(
        module: f64,
        teeth: u32,
        pressure_angle: f64,
        shift: f64,
        addendum: f64,
        dedendum: f64,
        root_fillet: f64,
        backlash: f64,
        tolerance: f64,
        report_out: *mut CadaclysmBlacksmithGearReport
    ) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_gear_wheel_cycloidal(
        module: f64,
        teeth: u32,
        pinion_leaves: u32,
        thickness: f64,
        addendum: f64,
        dedendum: f64,
        root_fillet: f64,
        tolerance: f64,
        report_out: *mut CadaclysmBlacksmithGearReport
    ) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_gear_pinion_cycloidal(
        module: f64,
        leaves: u32,
        wheel_teeth: u32,
        thickness: f64,
        tip: u32,
        clearance: f64,
        root_fillet: f64,
        tolerance: f64,
        report_out: *mut CadaclysmBlacksmithGearReport
    ) -> *mut Profile;
    fn cadaclysm_blacksmith_gear_centre_distance_involute(module: f64, teeth_first: u32, teeth_second: u32, shift_first: f64, shift_second: f64, pressure_angle: f64) -> f64;
    fn cadaclysm_blacksmith_naca_parse(code: *const c_char, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_naca_points(airfoil: *const f64, chord: f64, count: u32, closed_te: bool, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_naca_spline(airfoil: *const f64, chord: f64, controls: u32, closed_te: bool, out: *mut f64, error_out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_profile_naca(airfoil: *const f64, chord: f64, closed_te: bool, tolerance: f64, error_out: *mut f64) -> *mut Profile;
    fn cadaclysm_blacksmith_contact_settle(
        driver: *const Profile,
        driver_pivot_x: f64,
        driver_pivot_y: f64,
        driver_angle: f64,
        follower: *const Profile,
        follower_pivot_x: f64,
        follower_pivot_y: f64,
        previous: f64,
        direction: i32,
        limit: f64,
        tolerance: f64,
        out: *mut CadaclysmBlacksmithSettle
    ) -> bool;
    fn cadaclysm_blacksmith_profile_from_beziers(beziers: *const f64, count: usize, recognise: bool) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_bezier_count(profile: *const Profile) -> u32;
    fn cadaclysm_blacksmith_profile_beziers(profile: *const Profile, frame: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_profile_bezier_segments(profile: *const Profile, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_profile_loops(pieces: *const *const Profile, count: usize, tolerance: f64, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_profile_chain_order(pieces: *const *const Profile, count: usize, tolerance: f64, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_profile_from_pieces(json: *const c_char, closed: bool, tolerance: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_pieces_json(profile: *const Profile) -> *mut c_char;
    fn cadaclysm_blacksmith_profile_fillet_corner(a: *const Profile, b: *const Profile, radius: f64, tolerance: f64) -> *mut c_char;
    fn cadaclysm_blacksmith_profile_bounds(profile: *const Profile, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_profile_reversed(profile: *const Profile) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_from_loops(loops: *const *const Profile, count: usize) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_close_loop(profile: *const Profile) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_piece_count(profile: *const Profile, cutters: *const *const Profile, count: usize, tolerance: f64) -> u32;
    fn cadaclysm_blacksmith_profile_piece(profile: *const Profile, cutters: *const *const Profile, count: usize, index: u32, tolerance: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_trim_count(profile: *const Profile, cutters: *const *const Profile, count: usize, piece: u32, tolerance: f64) -> u32;
    fn cadaclysm_blacksmith_profile_trim_chain(profile: *const Profile, cutters: *const *const Profile, count: usize, piece: u32, index: u32, tolerance: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_polylines(profile: *const Profile, tolerance: f64) -> CadaclysmBlacksmithPolylines;
    fn cadaclysm_blacksmith_profile_coloured(profile: *const Profile, r: f64, g: f64, b: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_colour(profile: *const Profile, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_profile_with_hole(outer: *const Profile, hole: *const Profile) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_hits(a: *const Profile, b: *const Profile, tolerance: f64) -> *mut Hits;
    fn cadaclysm_blacksmith_hits_free(hits: *mut Hits);
    fn cadaclysm_blacksmith_hit_count(hits: *const Hits) -> u32;
    fn cadaclysm_blacksmith_hit(hits: *const Hits, i: u32, out: *mut CadaclysmBlacksmithHit) -> bool;
    fn cadaclysm_blacksmith_solid_profile_hits(solid: *const Solid, profile: *const Profile, frame: *const f64, tolerance: f64, progress: Progress, user: *mut c_void) -> *mut Hits;
    fn cadaclysm_blacksmith_hits_piece_count(hits: *const Hits) -> u32;
    fn cadaclysm_blacksmith_hits_piece(hits: *const Hits, i: u32, inside: *mut bool, start: *mut CadaclysmBlacksmithSpot, end: *mut CadaclysmBlacksmithSpot) -> bool;
    fn cadaclysm_blacksmith_hits_piece_profile(hits: *const Hits, i: u32) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_common(a: *const Profile, b: *const Profile, tolerance: f64) -> *mut ProfileList;
    fn cadaclysm_blacksmith_profile_text(
        text: *const c_char,
        size: f64,
        font: *const c_char,
        font_bytes: *const u8,
        font_len: usize,
        halign: *const c_char,
        valign: *const c_char,
        spacing: f64,
        direction: *const c_char
    ) -> *mut ProfileList;
    fn cadaclysm_blacksmith_profile_list_count(list: *const ProfileList) -> u32;
    fn cadaclysm_blacksmith_profile_list_get(list: *const ProfileList, i: u32) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_list_free(list: *mut ProfileList);
    fn cadaclysm_blacksmith_translate_profile(profile: *const Profile, dx: f64, dy: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_rotate(profile: *const Profile, cx: f64, cy: f64, radians: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_scale(profile: *const Profile, cx: f64, cy: f64, sx: f64, sy: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_mirror(profile: *const Profile, px: f64, py: f64, dx: f64, dy: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_transform2d(profile: *const Profile, m: *const f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_to_arcs(profile: *const Profile, tolerance: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_offset(profile: *const Profile, distance: f64, tolerance: f64) -> *mut ProfileList;
    fn cadaclysm_blacksmith_profile_union(a: *const Profile, b: *const Profile, tolerance: f64) -> *mut ProfileList;
    fn cadaclysm_blacksmith_profile_difference(a: *const Profile, b: *const Profile, tolerance: f64) -> *mut ProfileList;
    fn cadaclysm_blacksmith_profile_regions(profiles: *const *const Profile, count: usize, tolerance: f64) -> *mut ProfileList;
    fn cadaclysm_blacksmith_profile_contains(p: *const Profile, x: f64, y: f64, tolerance: f64) -> i32;
    fn cadaclysm_blacksmith_polygon_set_from_rings(
        xy: *const f64,
        ring_sizes: *const u32,
        ring_count: u32,
        polygon_rings: *const u32,
        polygon_count: u32
    ) -> *mut PolygonSet;
    fn cadaclysm_blacksmith_polygon_set_free(set: *mut PolygonSet);
    fn cadaclysm_blacksmith_polygon_set_view(set: *const PolygonSet, out: *mut CadaclysmBlacksmithPolygonSetView) -> bool;
    fn cadaclysm_blacksmith_polygon_set_clean(set: *const PolygonSet) -> *mut PolygonSet;
    fn cadaclysm_blacksmith_polygon_set_union(a: *const PolygonSet, b: *const PolygonSet) -> *mut PolygonSet;
    fn cadaclysm_blacksmith_polygon_set_intersection(a: *const PolygonSet, b: *const PolygonSet) -> *mut PolygonSet;
    fn cadaclysm_blacksmith_polygon_set_difference(a: *const PolygonSet, b: *const PolygonSet) -> *mut PolygonSet;
    fn cadaclysm_blacksmith_polygon_set_symmetric_difference(a: *const PolygonSet, b: *const PolygonSet) -> *mut PolygonSet;
    fn cadaclysm_blacksmith_polygon_set_union_all(sets: *const *const PolygonSet, count: u32) -> *mut PolygonSet;
    fn cadaclysm_blacksmith_polygon_set_intersection_area(a: *const PolygonSet, b: *const PolygonSet) -> f64;
    fn cadaclysm_blacksmith_polygon_set_difference_area(a: *const PolygonSet, b: *const PolygonSet) -> f64;
    fn cadaclysm_blacksmith_polygon_set_buffer(set: *const PolygonSet, distance: f64, quad_segs: u32, join: u32, mitre_limit: f64) -> *mut PolygonSet;
    fn cadaclysm_blacksmith_polygon_set_buffer_polyline(
        xy: *const f64,
        point_count: u32,
        distance: f64,
        quad_segs: u32,
        join: u32,
        mitre_limit: f64,
        cap: u32
    ) -> *mut PolygonSet;
    fn cadaclysm_blacksmith_polygon_set_transform(set: *const PolygonSet, m: *const f64) -> *mut PolygonSet;
    fn cadaclysm_blacksmith_polygon_set_area(set: *const PolygonSet) -> f64;
    fn cadaclysm_blacksmith_polygon_set_perimeter(set: *const PolygonSet) -> f64;
    fn cadaclysm_blacksmith_polygon_set_bounds(set: *const PolygonSet, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_polygon_set_centroid(set: *const PolygonSet, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_polygon_set_locate(set: *const PolygonSet, xy: *const f64, point_count: u32, out: *mut i32) -> bool;
    fn cadaclysm_blacksmith_polygon_set_contains(a: *const PolygonSet, b: *const PolygonSet) -> i32;
    fn cadaclysm_blacksmith_polygon_set_intersects(a: *const PolygonSet, b: *const PolygonSet) -> i32;
    fn cadaclysm_blacksmith_polygon_set_contains_polyline(set: *const PolygonSet, xy: *const f64, point_count: u32) -> i32;
    fn cadaclysm_blacksmith_polygon_set_intersects_polyline(set: *const PolygonSet, xy: *const f64, point_count: u32) -> i32;
    fn cadaclysm_blacksmith_polygon_set_distance(a: *const PolygonSet, b: *const PolygonSet) -> f64;
    fn cadaclysm_blacksmith_polygon_set_distance_to_polyline(set: *const PolygonSet, xy: *const f64, point_count: u32) -> f64;
    fn cadaclysm_blacksmith_polygon_set_boundary_distance(set: *const PolygonSet, x: f64, y: f64) -> f64;
    fn cadaclysm_blacksmith_polygon_set_clip_polyline(set: *const PolygonSet, xy: *const f64, point_count: u32) -> *mut PolygonSetLines;
    fn cadaclysm_blacksmith_polygon_set_lines_view(lines: *const PolygonSetLines, out: *mut CadaclysmBlacksmithPolygonSetLinesView) -> bool;
    fn cadaclysm_blacksmith_polygon_set_lines_free(lines: *mut PolygonSetLines);
    fn cadaclysm_blacksmith_profile_polygon_set(profile: *const Profile, tolerance: f64) -> *mut PolygonSet;
    fn cadaclysm_blacksmith_polygon_set_profiles(set: *const PolygonSet) -> *mut ProfileList;
    fn cadaclysm_blacksmith_polygon_set_profiles_arcs(set: *const PolygonSet, arc_tolerance: f64) -> *mut ProfileList;
    fn cadaclysm_blacksmith_profile_relationship(a: *const Profile, b: *const Profile, tolerance: f64) -> i32;
    fn cadaclysm_blacksmith_profile_deviation(a: *const Profile, b: *const Profile, tolerance: f64, out10: *mut f64) -> bool;
    fn cadaclysm_blacksmith_profile_offset_corner(p: *const Profile, distance: f64, tolerance: f64, corner: u32) -> *mut ProfileList;
    fn cadaclysm_blacksmith_profile_offset_open(p: *const Profile, distance: f64, tolerance: f64, corner: u32, end: u32) -> *mut ProfileList;
    fn cadaclysm_blacksmith_profile_reduce_segments(p: *const Profile, tolerance: f64, open: bool) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_merge_colinear(p: *const Profile, angle_tolerance: f64, open: bool, include_seam: bool) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_break_at_kinks(p: *const Profile, angle: f64, open: bool) -> *mut ProfileList;
    fn cadaclysm_blacksmith_profile_is_convex(p: *const Profile, strict: bool) -> i32;
    fn cadaclysm_blacksmith_profile_make_closed(p: *const Profile, tolerance: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_with_seam(p: *const Profile, x: f64, y: f64) -> *mut Profile;

    fn cadaclysm_blacksmith_path_begin(x: f64, y: f64) -> *mut Path2;
    fn cadaclysm_blacksmith_path_line_to(p: *mut Path2, x: f64, y: f64) -> bool;
    fn cadaclysm_blacksmith_path_arc_to(p: *mut Path2, x: f64, y: f64, cx: f64, cy: f64, ccw: bool) -> bool;
    fn cadaclysm_blacksmith_path_bezier_to(p: *mut Path2, c1x: f64, c1y: f64, c2x: f64, c2y: f64, x: f64, y: f64) -> bool;
    fn cadaclysm_blacksmith_path_conic_to(p: *mut Path2, x: f64, y: f64, cx: f64, cy: f64, weight: f64) -> bool;
    fn cadaclysm_blacksmith_path_parabola_by_vertex(p: *mut Path2, x: f64, y: f64, vx: f64, vy: f64) -> bool;
    fn cadaclysm_blacksmith_path_parabola_by_focus(p: *mut Path2, x: f64, y: f64, fx: f64, fy: f64) -> bool;
    fn cadaclysm_blacksmith_path_parabola(vx: f64, vy: f64, ax: f64, ay: f64, focal: f64, from: f64, to: f64) -> *mut Path2;
    fn cadaclysm_blacksmith_path_nurbs_to(
        p: *mut Path2,
        control_xy: *const f64,
        control_count: usize,
        weights: *const f64,
        knots: *const f64,
        knot_count: usize,
        degree: u32
    ) -> bool;
    fn cadaclysm_blacksmith_path_end(p: *mut Path2) -> *mut Profile;
    fn cadaclysm_blacksmith_path_end_open(p: *mut Path2) -> *mut Profile;
    fn cadaclysm_blacksmith_path_free(p: *mut Path2);

    fn cadaclysm_blacksmith_sweep_path_begin(x: f64, y: f64, z: f64) -> *mut SweepPath;
    fn cadaclysm_blacksmith_sweep_path_line_to(p: *mut SweepPath, x: f64, y: f64, z: f64) -> bool;
    fn cadaclysm_blacksmith_sweep_path_arc(
        p: *mut SweepPath,
        cx: f64,
        cy: f64,
        cz: f64,
        ax: f64,
        ay: f64,
        az: f64,
        angle: f64
    ) -> bool;
    fn cadaclysm_blacksmith_sweep_path_along(curve: *const Profile, frame: *const f64, tolerance: f64, open: bool) -> *mut SweepPath;
    fn cadaclysm_blacksmith_sweep_path_free(p: *mut SweepPath);

    fn cadaclysm_blacksmith_cuboid(x: f64, y: f64, z: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_cylinder(r: f64, h: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_cone(r: f64, h: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_sphere(r: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_ellipsoid(rx: f64, ry: f64, rz: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_torus(major: f64, minor: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_wedge(x: f64, y: f64, z: f64, top_x: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_pyramid(sides: u32, r: f64, h: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_extrude(profile: *const Profile, frame: *const f64, height: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_extrude_open(profile: *const Profile, frame: *const f64, height: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_extrude_tapered(profile: *const Profile, frame: *const f64, height: f64, taper: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_extrude_open_tapered(profile: *const Profile, frame: *const f64, height: f64, taper: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_extrude_between(profile: *const Profile, frame: *const f64, bottom: *const f64, top: *const f64) -> *mut Solid;
    fn cadaclysm_blacksmith_extrude_open_between(profile: *const Profile, frame: *const f64, bottom: *const f64, top: *const f64) -> *mut Solid;
    fn cadaclysm_blacksmith_slant_of_plane(frame: *const f64, point: *const f64, normal: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_frame_midplane(a: *const f64, b: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_frame_through(p: *const f64, q: *const f64, r: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_loft(a: *const Profile, frame_a: *const f64, b: *const Profile, frame_b: *const f64) -> *mut Solid;
    fn cadaclysm_blacksmith_loft_open(a: *const Profile, frame_a: *const f64, b: *const Profile, frame_b: *const f64) -> *mut Solid;
    fn cadaclysm_blacksmith_loft_through(profiles: *const *const Profile, frames: *const f64, count: usize) -> *mut Solid;
    fn cadaclysm_blacksmith_loft_through_open(profiles: *const *const Profile, frames: *const f64, count: usize) -> *mut Solid;
    fn cadaclysm_blacksmith_revolve(profile: *const Profile, axis: *const f64, angle: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_revolve_open(profile: *const Profile, axis: *const f64, angle: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_coil(profile: *const Profile, axis: *const f64, pitch: f64, turns: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_profile_coil_section(kind: u32, size: f64, diameter: f64, placement: u32) -> *mut Profile;
    fn cadaclysm_blacksmith_coil_shaped(profile: *const Profile, axis: *const f64, pitch: f64, turns: f64, taper: f64, spiral: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_revolve_in_plane(profile: *const Profile, frame: *const f64, axis: *const f64, angle: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_revolve_open_in_plane(profile: *const Profile, frame: *const f64, axis: *const f64, angle: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_sweep(profile: *const Profile, frame: *const f64, path: *const SweepPath) -> *mut Solid;
    fn cadaclysm_blacksmith_sweep_open(profile: *const Profile, frame: *const f64, path: *const SweepPath) -> *mut Solid;
    fn cadaclysm_blacksmith_pipe(path: *const SweepPath, radius: f64, thickness: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_face(profile: *const Profile, frame: *const f64) -> *mut Solid;

    fn cadaclysm_blacksmith_extrude_faces(sheet: *const Solid, height: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_face_sheet(solid: *const Solid, face: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_drop_faces(solid: *const Solid, faces: *const u32, count: usize) -> *mut Solid;
    fn cadaclysm_blacksmith_place(solid: *const Solid, frame: *const f64) -> *mut Solid;
    fn cadaclysm_blacksmith_translate(solid: *const Solid, dx: f64, dy: f64, dz: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_scaled(solid: *const Solid, factor: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_rotate(solid: *const Solid, axis: *const f64, radians: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_mirror(solid: *const Solid, plane: *const f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_transform(solid: *const Solid, matrix: *const f64, inexact_out: *mut u32) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_convert_to_nurbs(solid: *const Solid, level: u32, inexact_out: *mut u32) -> *mut Solid;

    fn cadaclysm_blacksmith_transform_translation(v: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_rotation(axis: *const f64, radians: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_mirror(plane: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_scale(centre: *const f64, k: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_scale_xyz(frame: *const f64, sx: f64, sy: f64, sz: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_shear(plane: *const f64, dir: *const f64, factor: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_plane_to_plane(a: *const f64, b: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_change_basis(from: *const f64, to: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_planar_projection(plane: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_project_along(plane: *const f64, dir: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_compose(a: *const f64, b: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_inverse(m: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_is_rigid(m: *const f64, tolerance: f64) -> u32;
    fn cadaclysm_blacksmith_transform_is_similarity(m: *const f64, tolerance: f64) -> f64;
    fn cadaclysm_blacksmith_transform_decompose_rigid(m: *const f64, tolerance: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_decompose_similarity(m: *const f64, tolerance: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_transform_decompose_affine(m: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_quaternion_from_axis_angle(dir: *const f64, radians: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_quaternion_from_transform(m: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_quaternion_to_transform(q: *const f64, centre: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_quaternion_slerp(a: *const f64, b: *const f64, s: f64, out: *mut f64) -> bool;

    // Value geometry: every value a flat array of doubles tagged with a kind
    // (`CADACLYSM_BLACKSMITH_VALUE_*`).
    fn cadaclysm_blacksmith_value_size(kind: u32) -> u32;
    fn cadaclysm_blacksmith_value_check(kind: u32, value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_value_bounds(kind: u32, value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_value_transform(kind: u32, value: *const f64, matrix: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_curve_value_point_at(kind: u32, value: *const f64, t: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_curve_value_tangent_at(kind: u32, value: *const f64, t: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_curve_value_length(kind: u32, value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_curve_value_closest_point(kind: u32, value: *const f64, point: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_curve_value_to_nurbs(kind: u32, value: *const f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_circle_through(a: *const f64, b: *const f64, c: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_arc_through(a: *const f64, b: *const f64, c: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_arc_from_start_tangent_end(a: *const f64, tangent: *const f64, c: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_ellipse_from_circle(value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_surface_value_point_at(kind: u32, value: *const f64, u: f64, v: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_surface_value_normal_at(kind: u32, value: *const f64, u: f64, v: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_surface_value_closest_point(kind: u32, value: *const f64, point: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_surface_value_domain(kind: u32, value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_surface_value_nurbs_sheet(kind: u32, value: *const f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_value_contains(kind: u32, value: *const f64, point: *const f64, tolerance: f64) -> u32;
    fn cadaclysm_blacksmith_solid_value_area(kind: u32, value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_solid_value_volume(kind: u32, value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_solid_value_to_solid(kind: u32, value: *const f64) -> *mut Solid;
    fn cadaclysm_blacksmith_cuboid_from_bounds(min: *const f64, max: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_cuboid_around(frame: *const f64, xyz: *const f64, count: usize, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_cuboid_corners(value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_cuboid_point_at(value: *const f64, sx: f64, sy: f64, sz: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_cuboid_closest_point(value: *const f64, point: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_frame_fit(xyz: *const f64, count: usize, out: *mut f64, deviation_out: *mut f64) -> bool;
    // The rectangle, the triangle and the ray (value kinds 9-11, plan B4).
    fn cadaclysm_blacksmith_rectangle_corners(value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_rectangle_area(value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_rectangle_closest_point(value: *const f64, point: *const f64, include_interior: bool, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_rectangle_contains(value: *const f64, point: *const f64, tolerance: f64) -> u32;
    fn cadaclysm_blacksmith_rectangle_to_sheet(value: *const f64) -> *mut Solid;
    fn cadaclysm_blacksmith_triangle_area(value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_perimeter(value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_centroid(value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_circumcircle(value: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_point_at(value: *const f64, wa: f64, wb: f64, wc: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_barycentric(value: *const f64, point: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_closest_point(value: *const f64, point: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_edge(value: *const f64, index: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_to_sheet(value: *const f64) -> *mut Solid;
    fn cadaclysm_blacksmith_ray_point_at(value: *const f64, t: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_ray_closest_point(value: *const f64, point: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_coloured(solid: *const Solid, face: u32, r: f64, g: f64, b: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_edges_coloured(solid: *const Solid, edges: *const u32, count: usize, r: f64, g: f64, b: f64) -> *mut Solid;

    fn cadaclysm_blacksmith_solid_section(solid: *const Solid, z: f64, tolerance: f64) -> *mut ProfileList;
    fn cadaclysm_blacksmith_join(a: *const Solid, b: *const Solid, tolerance: f64, progress: Progress, user: *mut c_void) -> *mut Solid;
    fn cadaclysm_blacksmith_merge(a: *const Solid, b: *const Solid, tolerance: f64, progress: Progress, user: *mut c_void) -> *mut Solid;
    fn cadaclysm_blacksmith_regions(solid: *const Solid) -> *mut Regions;
    fn cadaclysm_blacksmith_regions_count(regions: *const Regions) -> u32;
    fn cadaclysm_blacksmith_regions_at(regions: *const Regions, i: u32, out: *mut CadaclysmBlacksmithRegion) -> bool;
    fn cadaclysm_blacksmith_regions_side_at(regions: *const Regions, i: u32, k: u32, out: *mut CadaclysmBlacksmithFaceSide) -> bool;
    fn cadaclysm_blacksmith_regions_free(regions: *mut Regions);
    fn cadaclysm_blacksmith_region_solid(solid: *const Solid, region: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_fill_cells(bodies: *const *const Solid, count: usize, points: *const f64, point_count: usize, fuse: bool, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_glue(solids: *const *const Solid, count: usize, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_compsolid(solids: *const *const Solid, count: usize, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_compound(solids: *const *const Solid, count: usize) -> *mut Solid;
    fn cadaclysm_blacksmith_cell_count(solid: *const Solid) -> u32;
    fn cadaclysm_blacksmith_cell(solid: *const Solid, index: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_curves_boolean(solid: *const Solid, curves: *const *const NurbsCurve, count: usize, op: u32, tolerance: f64) -> *mut CurveList;
    fn cadaclysm_blacksmith_make_periodic(solid: *const Solid, period: *const f64, first: *const f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_repeat(solid: *const Solid, period: *const f64, counts: *const u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_cut(a: *const Solid, b: *const Solid, tolerance: f64, progress: Progress, user: *mut c_void) -> *mut Solid;
    fn cadaclysm_blacksmith_common(a: *const Solid, b: *const Solid, tolerance: f64, progress: Progress, user: *mut c_void) -> *mut Solid;
    fn cadaclysm_blacksmith_split_sheet(
        sheet: *const Solid,
        tool: *const Solid,
        tolerance: f64,
        progress: Progress,
        user: *mut c_void
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_trim(
        sheet: *const Solid,
        tool: *const Solid,
        keep_inside: bool,
        tolerance: f64,
        progress: Progress,
        user: *mut c_void
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_fillet(
        solid: *const Solid,
        edges: *const u32,
        count: usize,
        radius: f64,
        tolerance: f64,
        progress: Progress,
        user: *mut c_void
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_chamfer(solid: *const Solid, edges: *const u32, count: usize, distance: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_chamfer_two_distances(solid: *const Solid, edges: *const u32, count: usize, face: u32, distance: f64, distance_other: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_chamfer_angle(solid: *const Solid, edges: *const u32, count: usize, face: u32, distance: f64, angle: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_chamfer_varying(solid: *const Solid, edges: *const u32, count: usize, distance_start: f64, distance_end: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_chamfer_law(solid: *const Solid, edges: *const u32, count: usize, shares: *const f64, distances: *const f64, station_count: usize, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_chamfer_offset(solid: *const Solid, edges: *const u32, count: usize, offset: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_chamfer_vertex(solid: *const Solid, vertex: u32, distances: *const f64, distance_count: usize, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_chamfer_faces(solid: *const Solid, face_a: u32, face_b: u32, distance_a: f64, distance_b: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_flip_faces(solid: *const Solid, faces: *const u32, count: usize) -> *mut Solid;
    fn cadaclysm_blacksmith_reset_tolerances(solid: *const Solid) -> *mut Solid;
    fn cadaclysm_blacksmith_edge_is_tolerant(solid: *const Solid, edge: u32, threshold: f64) -> i32;
    fn cadaclysm_blacksmith_boolean_many(targets: *const *const Solid, target_count: usize, tools: *const *const Solid, tool_count: usize, op: u32, tolerance: f64, out: *mut *mut Solid) -> u32;
    fn cadaclysm_blacksmith_minimal_box(solid: *const Solid, accuracy: f64, out: *mut CadaclysmBlacksmithOrientedBox) -> bool;
    fn cadaclysm_blacksmith_push_pull(
        solid: *const Solid,
        face: u32,
        distance: f64,
        tolerance: f64,
        progress: Progress,
        user: *mut c_void
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_push_pull_faces(
        solid: *const Solid,
        faces: *const u32,
        count: usize,
        distance: f64,
        tolerance: f64,
        progress: Progress,
        user: *mut c_void
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_split(solid: *const Solid, tool: *const Solid, tolerance: f64, progress: Progress, user: *mut c_void) -> *mut Solid;
    fn cadaclysm_blacksmith_split_by_plane(
        solid: *const Solid,
        plane: *const f64,
        tolerance: f64,
        progress: Progress,
        user: *mut c_void
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_split_by_profile(
        solid: *const Solid,
        profile: *const Profile,
        frame: *const f64,
        tolerance: f64,
        progress: Progress,
        user: *mut c_void
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_shell(
        solid: *const Solid,
        thickness: f64,
        open_faces: *const u32,
        count: usize,
        tolerance: f64,
        progress: Progress,
        user: *mut c_void
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_shell_varied(
        solid: *const Solid,
        thickness: f64,
        open_faces: *const u32,
        open_count: usize,
        faces: *const u32,
        thicknesses: *const f64,
        count: usize,
        tolerance: f64,
        progress: Progress,
        user: *mut c_void
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_thicken(solid: *const Solid, thickness: f64, tolerance: f64, progress: Progress, user: *mut c_void) -> *mut Solid;
    fn cadaclysm_blacksmith_merge_flush(solid: *const Solid) -> *mut Solid;
    fn cadaclysm_blacksmith_refillet(solid: *const Solid, face: u32, radius: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_unfillet(solid: *const Solid, face: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_reorder_blends(solid: *const Solid, first: u32, second: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_rechamfer(solid: *const Solid, face: u32, distance: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_unchamfer(solid: *const Solid, face: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_lump_count(solid: *const Solid) -> u32;
    fn cadaclysm_blacksmith_lump(solid: *const Solid, index: u32) -> *mut Solid;

    fn cadaclysm_blacksmith_face_count(solid: *const Solid) -> u32;
    fn cadaclysm_blacksmith_query_faces(solid: *const Solid, query: *const c_char, out: *mut u32) -> i32;
    fn cadaclysm_blacksmith_query_edges(solid: *const Solid, query: *const c_char, out: *mut u32) -> i32;
    fn cadaclysm_blacksmith_query_vertices(solid: *const Solid, query: *const c_char, out: *mut u32) -> i32;
    fn cadaclysm_blacksmith_face_frame(solid: *const Solid, face: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_face_ref(solid: *const Solid, face: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_find_face(solid: *const Solid, face_ref: *const f64, hint: i32, tolerance: f64) -> i32;
    fn cadaclysm_blacksmith_edge_ref(solid: *const Solid, edge: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_find_edge(solid: *const Solid, edge_ref: *const f64, tolerance: f64) -> i32;
    fn cadaclysm_blacksmith_vertex_count(solid: *const Solid) -> u32;
    fn cadaclysm_blacksmith_vertex_ref(solid: *const Solid, vertex: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_find_vertex(solid: *const Solid, vertex_ref: *const f64, tolerance: f64) -> i32;
    fn cadaclysm_blacksmith_solid_tracked(solid: *const Solid) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_is_tracked(solid: *const Solid) -> bool;
    fn cadaclysm_blacksmith_face_id(solid: *const Solid, face: u32) -> u64;
    fn cadaclysm_blacksmith_solid_checksum(solid: *const Solid) -> u64;
    fn cadaclysm_blacksmith_solid_memory_estimate(solid: *const Solid) -> u64;
    fn cadaclysm_blacksmith_face_with_id(solid: *const Solid, id: u64) -> u32;
    fn cadaclysm_blacksmith_face_origin_count(solid: *const Solid, face: u32) -> u32;
    fn cadaclysm_blacksmith_face_origin_at(solid: *const Solid, face: u32, i: u32, operand: *mut u32, id: *mut u64) -> bool;
    fn cadaclysm_blacksmith_edge_id(solid: *const Solid, edge: u32) -> u64;
    fn cadaclysm_blacksmith_edge_with_id(solid: *const Solid, id: u64) -> u32;
    fn cadaclysm_blacksmith_edge_origin_count(solid: *const Solid, edge: u32) -> u32;
    fn cadaclysm_blacksmith_edge_origin_at(solid: *const Solid, edge: u32, i: u32, operand: *mut u32, id: *mut u64) -> bool;
    fn cadaclysm_blacksmith_origins_through(out: *const Solid, via: *const Solid) -> *mut Solid;
    fn cadaclysm_blacksmith_with_attribute(solid: *const Solid, key: *const c_char, value: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_with_property(solid: *const Solid, key: *const c_char, value_json: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_without_property(solid: *const Solid, key: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_properties(solid: *const Solid) -> *mut c_char;
    fn cadaclysm_blacksmith_solid_with_file_properties(solid: *const Solid, pairs_json: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_without_attribute(solid: *const Solid, key: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_attribute(solid: *const Solid, key: *const c_char) -> *const c_char;
    fn cadaclysm_blacksmith_attribute_count(solid: *const Solid) -> u32;
    fn cadaclysm_blacksmith_attribute_key_at(solid: *const Solid, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_attribute_value_at(solid: *const Solid, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_with_face_attribute(solid: *const Solid, face: u32, key: *const c_char, value: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_without_face_attribute(solid: *const Solid, face: u32, key: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_face_attribute(solid: *const Solid, face: u32, key: *const c_char) -> *const c_char;
    fn cadaclysm_blacksmith_face_attribute_count(solid: *const Solid, face: u32) -> u32;
    fn cadaclysm_blacksmith_face_attribute_key_at(solid: *const Solid, face: u32, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_face_attribute_value_at(solid: *const Solid, face: u32, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_with_datum(solid: *const Solid, face: u32, label: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_with_dimension(solid: *const Solid, type_name: *const c_char, faces: *const u32, face_count: usize, edges: *const u32, edge_count: usize, origin_count: usize, value: f64, lower: f64, upper: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_with_tolerance(solid: *const Solid, type_name: *const c_char, faces: *const u32, face_count: usize, edges: *const u32, edge_count: usize, value: f64, datums: *const c_char, modifiers: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_with_note(solid: *const Solid, faces: *const u32, face_count: usize, edges: *const u32, edge_count: usize, text: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_without_pmi(solid: *const Solid, index: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_with_pmi_item(solid: *const Solid, kind: *const c_char, type_name: *const c_char, name: *const c_char, label: *const c_char, text: *const c_char, value: f64, lower: f64, upper: f64, fit: *const c_char, modifiers: *const c_char, datums: *const c_char, targets: *const u32, target_count: usize) -> *mut Solid;
    fn cadaclysm_blacksmith_pmi_count(solid: *const Solid) -> u32;
    fn cadaclysm_blacksmith_pmi_kind(solid: *const Solid, item: u32) -> i32;
    fn cadaclysm_blacksmith_pmi_kind_name(solid: *const Solid, item: u32) -> *const c_char;
    fn cadaclysm_blacksmith_pmi_type(solid: *const Solid, item: u32) -> *const c_char;
    fn cadaclysm_blacksmith_pmi_name(solid: *const Solid, item: u32) -> *const c_char;
    fn cadaclysm_blacksmith_pmi_label(solid: *const Solid, item: u32) -> *const c_char;
    fn cadaclysm_blacksmith_pmi_text(solid: *const Solid, item: u32) -> *const c_char;
    fn cadaclysm_blacksmith_pmi_callout(solid: *const Solid, item: u32) -> *const c_char;
    fn cadaclysm_blacksmith_pmi_value(solid: *const Solid, item: u32) -> f64;
    fn cadaclysm_blacksmith_pmi_lower(solid: *const Solid, item: u32) -> f64;
    fn cadaclysm_blacksmith_pmi_upper(solid: *const Solid, item: u32) -> f64;
    fn cadaclysm_blacksmith_pmi_fit(solid: *const Solid, item: u32) -> *const c_char;
    fn cadaclysm_blacksmith_pmi_modifier_count(solid: *const Solid, item: u32) -> u32;
    fn cadaclysm_blacksmith_pmi_modifier(solid: *const Solid, item: u32, modifier: u32) -> *const c_char;
    fn cadaclysm_blacksmith_pmi_datum_count(solid: *const Solid, item: u32) -> u32;
    fn cadaclysm_blacksmith_pmi_datum_label(solid: *const Solid, item: u32, datum: u32) -> *const c_char;
    fn cadaclysm_blacksmith_pmi_datum_modifiers(solid: *const Solid, item: u32, datum: u32) -> *const c_char;
    fn cadaclysm_blacksmith_pmi_target_count(solid: *const Solid, item: u32) -> u32;
    fn cadaclysm_blacksmith_pmi_target(solid: *const Solid, item: u32, target: u32, element_kind: *mut u32, index: *mut u32, side: *mut u32) -> bool;
    fn cadaclysm_blacksmith_with_pmi_unit(solid: *const Solid, index: u32, area: *const c_char, size: f64, second: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_pmi_unit_size(solid: *const Solid, item: u32) -> f64;
    fn cadaclysm_blacksmith_pmi_unit_second_size(solid: *const Solid, item: u32) -> f64;
    fn cadaclysm_blacksmith_pmi_unit_area(solid: *const Solid, item: u32) -> *const c_char;
    fn cadaclysm_blacksmith_with_pmi_view(solid: *const Solid, name: *const c_char, camera: *const f64, perspective: bool, planes: *const f64, plane_count: usize, items: *const u32, item_count: usize) -> *mut Solid;
    fn cadaclysm_blacksmith_without_pmi_view(solid: *const Solid, index: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_pmi_view_count(solid: *const Solid) -> u32;
    fn cadaclysm_blacksmith_pmi_view_name(solid: *const Solid, view_index: u32) -> *const c_char;
    fn cadaclysm_blacksmith_pmi_view_camera(solid: *const Solid, view_index: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_pmi_view_perspective(solid: *const Solid, view_index: u32) -> i32;
    fn cadaclysm_blacksmith_pmi_view_item_count(solid: *const Solid, view_index: u32) -> u32;
    fn cadaclysm_blacksmith_pmi_view_item(solid: *const Solid, view_index: u32, item: u32) -> u32;
    fn cadaclysm_blacksmith_pmi_view_clip_plane_count(solid: *const Solid, view_index: u32) -> u32;
    fn cadaclysm_blacksmith_pmi_view_clip_plane(solid: *const Solid, view_index: u32, plane: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_history(out: *const Solid, inputs: *const *const Solid, count: usize) -> *mut History;
    fn cadaclysm_blacksmith_edge_history(out: *const Solid, inputs: *const *const Solid, count: usize) -> *mut History;
    fn cadaclysm_blacksmith_history_free(history: *mut History);
    fn cadaclysm_blacksmith_history_kept_count(history: *const History) -> u32;
    fn cadaclysm_blacksmith_history_kept_at(history: *const History, i: u32, operand: *mut u32, id: *mut u64, out_id: *mut u64) -> bool;
    fn cadaclysm_blacksmith_history_modified_count(history: *const History) -> u32;
    fn cadaclysm_blacksmith_history_modified_at(history: *const History, i: u32, operand: *mut u32, id: *mut u64) -> bool;
    fn cadaclysm_blacksmith_history_modified_output_count(history: *const History, i: u32) -> u32;
    fn cadaclysm_blacksmith_history_modified_output_at(history: *const History, i: u32, j: u32) -> u64;
    fn cadaclysm_blacksmith_history_generated_count(history: *const History) -> u32;
    fn cadaclysm_blacksmith_history_generated_at(history: *const History, i: u32) -> u64;
    fn cadaclysm_blacksmith_history_deleted_count(history: *const History) -> u32;
    fn cadaclysm_blacksmith_history_deleted_at(history: *const History, i: u32, operand: *mut u32, id: *mut u64) -> bool;
    fn cadaclysm_blacksmith_colour(solid: *const Solid, face: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_edge_colour(solid: *const Solid, edge: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_parse_colour(text: *const c_char, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_option_set(name: *const c_char, value: f64) -> bool;
    fn cadaclysm_blacksmith_option_get(name: *const c_char, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_units_convert(value: f64, from: *const c_char, to: *const c_char, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_units_evaluate(text: *const c_char, unit: *const c_char, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_units_format(value: f64, unit: *const c_char, precision: i32) -> *mut c_char;
    fn cadaclysm_blacksmith_units_list() -> *mut c_char;
    fn cadaclysm_blacksmith_units_simplify(unit: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_units_parse_value(text: *const c_char, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_units_parse_unit(text: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_materials() -> *mut c_char;
    fn cadaclysm_blacksmith_material(name: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_define_material(material_json: *const c_char) -> bool;
    fn cadaclysm_blacksmith_forget_material(name: *const c_char) -> bool;
    fn cadaclysm_blacksmith_face_kind(solid: *const Solid, face: u32) -> *const c_char;
    fn cadaclysm_blacksmith_edge_count(solid: *const Solid) -> u32;
    fn cadaclysm_blacksmith_edge(solid: *const Solid, i: u32, out: *mut CadaclysmBlacksmithEdge) -> bool;
    fn cadaclysm_blacksmith_edge_curve(solid: *const Solid, i: u32, out: *mut CadaclysmBlacksmithCurve) -> bool;
    fn cadaclysm_blacksmith_intersect(a: *const Solid, b: *const Solid, tolerance: f64, progress: Progress, user: *mut c_void) -> *mut Intersection;
    fn cadaclysm_blacksmith_self_intersect(solid: *const Solid, tolerance: f64, progress: Progress, user: *mut c_void) -> *mut Intersection;
    fn cadaclysm_blacksmith_intersection_free(intersection: *mut Intersection);
    fn cadaclysm_blacksmith_intersection_chain_count(intersection: *const Intersection) -> u32;
    fn cadaclysm_blacksmith_intersection_chain(intersection: *const Intersection, i: u32, out: *mut CadaclysmBlacksmithChain) -> bool;
    fn cadaclysm_blacksmith_intersection_curve(intersection: *const Intersection, i: u32, out: *mut CadaclysmBlacksmithCurve) -> bool;
    fn cadaclysm_blacksmith_intersection_overlap_count(intersection: *const Intersection) -> u32;
    fn cadaclysm_blacksmith_intersection_overlap(intersection: *const Intersection, i: u32, out: *mut CadaclysmBlacksmithOverlap) -> bool;
    fn cadaclysm_blacksmith_check(a: *const Solid, b: *const Solid, operation: *const c_char, tolerance: f64, progress: Progress, user: *mut c_void) -> *mut Check;
    fn cadaclysm_blacksmith_check_free(check: *mut Check);
    fn cadaclysm_blacksmith_check_count(check: *const Check) -> u32;
    fn cadaclysm_blacksmith_check_finding(check: *const Check, i: u32, out: *mut CadaclysmBlacksmithFinding) -> bool;
    fn cadaclysm_blacksmith_check_diagnostics(check: *const Check) -> *mut Diagnostics;
    fn cadaclysm_blacksmith_document_diagnostics(doc: *const Document) -> *mut Diagnostics;
    fn cadaclysm_blacksmith_diagnostics_free(diagnostics: *mut Diagnostics);
    fn cadaclysm_blacksmith_diagnostics_count(diagnostics: *const Diagnostics) -> u32;
    fn cadaclysm_blacksmith_diagnostics_level(diagnostics: *const Diagnostics, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_diagnostics_code(diagnostics: *const Diagnostics, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_diagnostics_message(diagnostics: *const Diagnostics, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_diagnostics_faces(diagnostics: *const Diagnostics, i: u32, out: *mut u32) -> u32;
    fn cadaclysm_blacksmith_diagnostics_edges(diagnostics: *const Diagnostics, i: u32, out: *mut u32) -> u32;
    fn cadaclysm_blacksmith_diagnostics_node_count(diagnostics: *const Diagnostics, i: u32) -> u32;
    fn cadaclysm_blacksmith_diagnostics_node(diagnostics: *const Diagnostics, i: u32, k: u32) -> *const c_char;
    fn cadaclysm_blacksmith_diagnostics_json(diagnostics: *const Diagnostics) -> *mut c_char;
    fn cadaclysm_blacksmith_leaked_edges(solid: *const Solid, tolerance: f64) -> u32;
    fn cadaclysm_blacksmith_unpaired_edges(solid: *const Solid, tolerance: f64) -> u32;
    fn cadaclysm_blacksmith_manifold(solid: *const Solid, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_face_round_radius(solid: *const Solid, face: u32) -> f64;
    fn cadaclysm_blacksmith_face_chamfer_distance(solid: *const Solid, face: u32) -> f64;
    fn cadaclysm_blacksmith_edge_bezier_count(solid: *const Solid, tolerance: f64) -> u32;
    fn cadaclysm_blacksmith_edge_beziers(solid: *const Solid, tolerance: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_isocurve_bezier_count(solid: *const Solid, density: u32, tolerance: f64) -> u32;
    fn cadaclysm_blacksmith_isocurve_beziers(solid: *const Solid, density: u32, tolerance: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_health(solid: *const Solid, tolerance: f64, mesh: bool) -> *mut Health;
    fn cadaclysm_blacksmith_health_free(health: *mut Health);
    fn cadaclysm_blacksmith_health_summary(health: *const Health, counts: *mut u32, sizes: *mut f64) -> bool;
    fn cadaclysm_blacksmith_health_free_edges(health: *const Health, ids: *mut u32, sizes: *mut f64) -> u32;
    fn cadaclysm_blacksmith_health_wires(health: *const Health, runs: *mut u32, sizes: *mut f64) -> u32;
    fn cadaclysm_blacksmith_health_small(health: *const Health, items: *mut u32, sizes: *mut f64) -> u32;
    fn cadaclysm_blacksmith_health_crack_edges(health: *const Health, ids: *mut u32) -> u32;
    fn cadaclysm_blacksmith_healed(solid: *const Solid, tolerance: f64, flags: u32) -> *mut Heal;
    fn cadaclysm_blacksmith_heal_body(h: *const Heal) -> *mut Solid;
    fn cadaclysm_blacksmith_heal_free(h: *mut Heal);
    fn cadaclysm_blacksmith_heal_summary(h: *const Heal, counts: *mut u32, sizes: *mut f64) -> bool;
    fn cadaclysm_blacksmith_heal_fixes(h: *const Heal, items: *mut u32, sizes: *mut f64) -> u32;
    fn cadaclysm_blacksmith_heal_refused(h: *const Heal, items: *mut u32, sizes: *mut f64) -> u32;
    fn cadaclysm_blacksmith_edge_tolerance(solid: *const Solid, edge: u32) -> f64;
    fn cadaclysm_blacksmith_recognized(solid: *const Solid, tolerance: f64) -> *mut Recognize;
    fn cadaclysm_blacksmith_recognize_body(r: *const Recognize) -> *mut Solid;
    fn cadaclysm_blacksmith_recognize_free(r: *mut Recognize);
    fn cadaclysm_blacksmith_recognize_summary(r: *const Recognize, counts: *mut u32, sizes: *mut f64) -> bool;
    fn cadaclysm_blacksmith_recognize_faces(r: *const Recognize, items: *mut u32, sizes: *mut f64) -> u32;
    fn cadaclysm_blacksmith_recognize_refused(r: *const Recognize, items: *mut u32, sizes: *mut f64) -> u32;
    fn cadaclysm_blacksmith_recognize_edges(r: *const Recognize, items: *mut u32, sizes: *mut f64) -> u32;
    fn cadaclysm_blacksmith_effective_tolerance(solids: *const *const Solid, count: usize) -> f64;
    fn cadaclysm_blacksmith_solid_tolerances(solid: *const Solid, absolute: *mut f64, angular: *mut f64) -> bool;
    fn cadaclysm_blacksmith_solid_with_tolerances(solid: *const Solid, absolute: f64, angular: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_vertex_tolerance(solid: *const Solid, x: f64, y: f64, z: f64) -> f64;
    fn cadaclysm_blacksmith_mass_properties(solid: *const Solid, accuracy: f64,
                                           out: *mut CadaclysmBlacksmithMassProperties) -> bool;
    fn cadaclysm_blacksmith_oriented_box(solid: *const Solid, accuracy: f64, out: *mut CadaclysmBlacksmithOrientedBox) -> bool;
    fn cadaclysm_blacksmith_edge_length(solid: *const Solid, edge: u32, accuracy: f64, out: *mut CadaclysmBlacksmithLength) -> bool;
    fn cadaclysm_blacksmith_face_area(solid: *const Solid, face: u32, accuracy: f64, out: *mut CadaclysmBlacksmithFaceArea) -> bool;
    fn cadaclysm_blacksmith_faces_mass(solid: *const Solid, faces: *const u32, count: usize, accuracy: f64, out: *mut CadaclysmBlacksmithAreaMass) -> bool;
    fn cadaclysm_blacksmith_edges_mass(solid: *const Solid, edges: *const u32, count: usize, accuracy: f64, out: *mut CadaclysmBlacksmithLengthMass) -> bool;
    fn cadaclysm_blacksmith_profile_length(profile: *const Profile, accuracy: f64, out: *mut CadaclysmBlacksmithLength) -> bool;
    fn cadaclysm_blacksmith_edge_point_at_length(solid: *const Solid, edge: u32, s: f64, accuracy: f64, out: *mut CadaclysmBlacksmithAt) -> bool;
    fn cadaclysm_blacksmith_edge_divide_by_count(solid: *const Solid, edge: u32, n: u32, accuracy: f64) -> *mut Samples;
    fn cadaclysm_blacksmith_edge_divide_by_length(solid: *const Solid, edge: u32, step: f64, accuracy: f64) -> *mut Samples;
    fn cadaclysm_blacksmith_profile_point_at_length(profile: *const Profile, s: f64, accuracy: f64, out: *mut CadaclysmBlacksmithAt) -> bool;
    fn cadaclysm_blacksmith_profile_divide_by_count(profile: *const Profile, n: u32, accuracy: f64) -> *mut Samples;
    fn cadaclysm_blacksmith_profile_divide_by_length(profile: *const Profile, step: f64, accuracy: f64) -> *mut Samples;
    fn cadaclysm_blacksmith_samples_count(samples: *const Samples) -> u32;
    fn cadaclysm_blacksmith_samples_at(samples: *const Samples, i: u32, out: *mut CadaclysmBlacksmithAt) -> bool;
    fn cadaclysm_blacksmith_samples_free(samples: *mut Samples);

    // NurbsCurve: curves in space.
    fn cadaclysm_blacksmith_nurbs_curve_new(xyz: *const f64, count: usize, weights: *const f64, degree: u32, knots: *const f64, knot_count: usize) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_through(xyz: *const f64, count: usize, degree: u32, closed: bool, start: *const f64, end: *const f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_hermite(points: *const f64, tangents: *const f64, count: usize) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_fit(xyz: *const f64, count: usize, degree: u32, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_from_equation(
        x: *const c_char,
        y: *const c_char,
        z: *const c_char,
        var: *const c_char,
        t0: f64,
        t1: f64,
        params_json: *const c_char,
        tolerance: f64,
        degree: u32,
        closed: i32,
        max_points: u32,
        frame: *const f64,
        error_out: *mut f64,
        samples_out: *mut u32
    ) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_fair(
        xyz: *const f64,
        count: usize,
        degree: u32,
        tolerance: f64,
        no_inflection: bool,
        span_from: f64,
        span_to: f64,
        error_out: *mut f64
    ) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_faired(
        curve: *const NurbsCurve,
        degree: u32,
        tolerance: f64,
        no_inflection: bool,
        span_from: f64,
        span_to: f64,
        error_out: *mut f64
    ) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_from_edge(solid: *const Solid, edge: u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_from_face_isocurve(solid: *const Solid, face: u32, along_u: bool, at: f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_blend(a: *const NurbsCurve, a_end: bool, b: *const NurbsCurve, b_end: bool, continuity: u32, bulge: f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_projected_to_plane(curve: *const NurbsCurve, origin: *const f64, normal: *const f64, direction: *const f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_projected_to_face(curve: *const NurbsCurve, solid: *const Solid, face: u32, direction: *const f64, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_offset_on_sheet(curve: *const NurbsCurve, solid: *const Solid, distance: f64, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_offset(curve: *const NurbsCurve, distance: f64, direction: *const f64, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_offset_normal_to_sheet(curve: *const NurbsCurve, solid: *const Solid, distance: f64, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_offset_tangent_to_sheet(curve: *const NurbsCurve, solid: *const Solid, distance: f64, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_surface_offset(surface: *const NurbsSurface, distance: f64, tolerance: f64, error_out: *mut f64) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_nurbs_surface_reduce_degree(surface: *const NurbsSurface, dir: u32, degree: u32, tolerance: f64, deviation_out: *mut f64) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_nurbs_surface_from_equation(
        x: *const c_char,
        y: *const c_char,
        z: *const c_char,
        u_var: *const c_char,
        v_var: *const c_char,
        u0: f64,
        u1: f64,
        v0: f64,
        v1: f64,
        params_json: *const c_char,
        tolerance: f64,
        degree: u32,
        closed_u: i32,
        closed_v: i32,
        max_points: u32,
        frame: *const f64,
        report: *mut f64
    ) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_nurbs_surface_from_height(
        z: *const c_char,
        x0: f64,
        x1: f64,
        y0: f64,
        y1: f64,
        params_json: *const c_char,
        tolerance: f64,
        degree: u32,
        max_points: u32,
        report: *mut f64
    ) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_solid_from_equation(
        x: *const c_char,
        y: *const c_char,
        z: *const c_char,
        u_var: *const c_char,
        v_var: *const c_char,
        u0: f64,
        u1: f64,
        v0: f64,
        v1: f64,
        params_json: *const c_char,
        tolerance: f64,
        degree: u32,
        closed_u: i32,
        closed_v: i32,
        max_points: u32,
        frame: *const f64,
        thickness: f64,
        report: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_from_height(
        z: *const c_char,
        x0: f64,
        x1: f64,
        y0: f64,
        y1: f64,
        params_json: *const c_char,
        tolerance: f64,
        degree: u32,
        max_points: u32,
        base: f64,
        report: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_triangle_mesh_from_implicit(f: *const c_char, params_json: *const c_char, bounds: *const f64, voxel: f64, max_voxels: u32, report: *mut f64) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_solid_from_implicit(
        f: *const c_char,
        params_json: *const c_char,
        bounds: *const f64,
        voxel: f64,
        max_voxels: u32,
        mode: u32,
        report: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_triangle_mesh_lattice_infill(
        solid: *const Solid,
        wall: f64,
        lattice: u32,
        cell: f64,
        thickness: f64,
        voxel: f64,
        max_voxels: u32,
        report: *mut f64
    ) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_solid_lattice_infill(
        solid: *const Solid,
        wall: f64,
        lattice: u32,
        cell: f64,
        thickness: f64,
        voxel: f64,
        max_voxels: u32,
        mode: u32,
        report: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_nurbs_surface_rail_revolve(profile: *const NurbsCurve, rail: *const NurbsCurve, axis: *const f64, scale_height: bool) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_solid_offset(solid: *const Solid, distance: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_offset_face(solid: *const Solid, face: u32, distance: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_split_faces(solid: *const Solid, faces: *const u32, curves: *const *const NurbsCurve, count: usize, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_split_along_silhouette(solid: *const Solid, x: f64, y: f64, z: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_split_edge(solid: *const Solid, edge: u32, fractions: *const f64, count: usize, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_isoclines(solid: *const Solid, direction: *const f64, angle: f64, tolerance: f64) -> *mut CurveList;
    fn cadaclysm_blacksmith_split_along_isocline(solid: *const Solid, direction: *const f64, angle: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_untrim(solid: *const Solid, face: u32, which: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_unstitch(solid: *const Solid, faces: *const u32, count: usize, together: bool) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_ruled_from_edges(solid: *const Solid, edges: *const u32, count: usize, kind: u32, x: f64, y: f64, z: f64, distance: f64, angle: f64, alternate: bool, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_change_seam(solid: *const Solid, face: u32, along_u: bool, parameter: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_merge_surfaces(a: *const Solid, b: *const Solid, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_dome(solid: *const Solid, face: u32, height: f64, shape: u32, inward: bool, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_dome_with(solid: *const Solid, face: u32, height: f64, shape: u32, inward: bool, continuous: bool, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_slot(solid: *const Solid, face: u32, centre: *const f64, direction: *const f64, length: f64, start_face: u32, end_face: u32, kind: u32, dims: *const f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_groove(solid: *const Solid, face: u32, at: *const f64, kind: u32, dims: *const f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_fill_pattern(solid: *const Solid, face: u32, tool: *const Solid, op: u32, layout: u32, spacing: f64, margin: f64, angle: f64, origin: *const f64, tolerance: f64, counts_out: *mut u32) -> *mut Solid;
    fn cadaclysm_blacksmith_hole_series(solids: *const *const Solid, count: usize, point: *const f64, direction: *const f64, start_diameter: f64, head: u32, head_diameter: f64, head_depth: f64, head_angle: f64, middle_diameter: f64, end_diameter: f64, end_depth: f64, tip_angle: f64, tolerance: f64, out: *mut *mut Solid, roles_out: *mut u32, entries_out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_hole_series_threaded(solids: *const *const Solid, count: usize, point: *const f64, direction: *const f64, start_diameter: f64, head: u32, head_diameter: f64, head_depth: f64, head_angle: f64, middle_diameter: f64, end_diameter: f64, end_depth: f64, tip_angle: f64, designation: *const c_char, thread_depth: f64, flags: u32, tolerance: f64, out: *mut *mut Solid, roles_out: *mut u32, entries_out: *mut f64, thread_depths_out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_assembly_hole_series(assembly: *mut Assembly, point: *const f64, direction: *const f64, start_diameter: f64, head: u32, head_diameter: f64, head_depth: f64, head_angle: f64, middle_diameter: f64, end_diameter: f64, end_depth: f64, tip_angle: f64, designation: *const c_char, thread_depth: f64, flags: u32, tolerance: f64, roles_out: *mut u32, entries_out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_half_space(solid: *const Solid, face: u32, point: *const f64, reach: *const Solid, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_point_cloud(solid: *const Solid, count: u32, density: f64, seed: u64, tolerance: f64, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_solid_edge_deviations(solid: *const Solid, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_solid_mid_surface(solid: *const Solid, max_thickness: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_mid_surface_patches(solid: *const Solid, max_thickness: f64, tolerance: f64, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_solid_middle_path(solid: *const Solid, start: u32, end: u32, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_contiguous_edges(solids: *const *const Solid, count: usize, tolerance: f64, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_extrude_feature(profile: *const Profile, frame: *const f64, spec: *const f64, target: *const Solid, bound: *const Solid, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_revolve_feature(profile: *const Profile, frame: *const f64, axis: *const f64, spec: *const f64, target: *const Solid, bound: *const Solid, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_sweep_feature(profile: *const Profile, frame: *const f64, path: *const SweepPath, spec: *const f64, target: *const Solid, bound: *const Solid, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_divide_faces(solid: *const Solid, how: u32, figure: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_heal_small_solids(solid: *const Solid, volume: f64, width: f64, mode: u32, tolerance: f64, counts: *mut u32) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_restrict_bsplines(solid: *const Solid, max_degree: u32, max_segments: u32, continuity: u32, tolerance: f64, report_out: *mut f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_convert_to_revolution(solid: *const Solid, converted_out: *mut u32) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_process(solid: *const Solid, steps: *const c_char, report_out: *mut *mut c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_purge_placement(solid: *const Solid, matrix: *const f64, rigid_out: *mut f64, inexact_out: *mut u32) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_reshape(solid: *const Solid, remove_faces: *const u32, remove_face_count: usize, replace_faces: *const u32, sheets: *const *const Solid, replace_face_count: usize, remove_edges: *const u32, remove_edge_count: usize, replace_edges: *const u32, curves: *const *const NurbsCurve, replace_edge_count: usize, remove_vertices: *const u32, remove_vertex_count: usize, replace_vertices: *const u32, points: *const f64, replace_vertex_count: usize, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_replace_faces(solid: *const Solid, faces: *const u32, count: usize, target: *const Solid, target_face: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_delete_faces(solid: *const Solid, faces: *const u32, count: usize, mode: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_move_faces(solid: *const Solid, faces: *const u32, count: usize, matrix: *const f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_scale_faces(solid: *const Solid, faces: *const u32, count: usize, matrix: *const f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_move_face_poles(solid: *const Solid, face: u32, degree_u: u32, degree_v: u32, spans_u: u32, spans_v: u32, poles: *const u32, offsets: *const f64, weights: *const f64, count: usize, flags: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_relate_faces(solid: *const Solid, faces: *const u32, count: usize, reference: u32, relation: u32, distance: f64, plane: *const f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_face_dimension(solid: *const Solid, kind: u32, a: u32, b: u32) -> f64;
    fn cadaclysm_blacksmith_solid_drive_dimension(solid: *const Solid, kind: u32, faces_a: *const u32, count_a: usize, faces_b: *const u32, count_b: usize, value: f64, side: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_offset_faces(solid: *const Solid, faces: *const u32, count: usize, distance: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_resize_faces(solid: *const Solid, faces: *const u32, count: usize, radius: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_detect_features(solid: *const Solid, kinds: u32, max_size: f64, face_feature: *mut u32, feature_kinds: *mut u32, feature_sizes: *mut f64) -> i32;
    fn cadaclysm_blacksmith_solid_remove_features(solid: *const Solid, kinds: u32, max_size: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_label_blends(solid: *const Solid, kinds: u32, max_size: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_pattern_faces(solid: *const Solid, faces: *const u32, count: usize, transforms: *const f64, transform_count: usize, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_extend_faces_to_connect(solid: *const Solid, face_a: u32, face_b: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_nurbs_surface_merge(a: *const NurbsSurface, b: *const NurbsSurface, tolerance: f64) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_nurbs_surface_tween(a: *const NurbsSurface, b: *const NurbsSurface, count: u32, out: *mut *mut NurbsSurface) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_tween_with(a: *const NurbsSurface, b: *const NurbsSurface, count: u32, method: u32, samples: u32, align: bool, tolerance: f64, out: *mut *mut NurbsSurface) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_lined_up(a: *const NurbsSurface, b: *const NurbsSurface, tolerance: f64, orientation_out: *mut u32) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_nurbs_curve_pulled_to_face(curve: *const NurbsCurve, solid: *const Solid, face: u32, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_pulled_back(curve: *const NurbsCurve, solid: *const Solid, face: u32, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_pushed_up(uv: *const NurbsCurve, solid: *const Solid, face: u32, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_fitted_to_face(curve: *const NurbsCurve, solid: *const Solid, face: u32, direction: *const f64, knots: *const f64, knot_count: usize, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_through_on_face(solid: *const Solid, face: u32, xyz: *const f64, count: usize, closed: bool, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_through_uv_on_face(solid: *const Solid, face: u32, uv: *const f64, count: usize, closed: bool, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_short_path_on_face(solid: *const Solid, face: u32, a: *const f64, b: *const f64, tolerance: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_reversed(curve: *const NurbsCurve) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_trimmed(curve: *const NurbsCurve, t0: f64, t1: f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_extended(curve: *const NurbsCurve, at_start: bool, length: f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_split(curve: *const NurbsCurve, params: *const f64, count: usize) -> *mut CurveList;
    fn cadaclysm_blacksmith_nurbs_curve_extended_kind(curve: *const NurbsCurve, at_start: bool, kind: u32, radius: f64, length: f64, parameter: f64, joint_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_extended_to(curve: *const NurbsCurve, at_start: bool, kind: u32, radius: f64, curves: *const *const NurbsCurve, curve_count: usize, surfaces: *const *const NurbsSurface, surface_count: usize, solids: *const *const Solid, faces: *const i32, solid_count: usize, max_length: f64, tolerance: f64, reached_out: *mut f64, joint_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_trimmed_by(curve: *const NurbsCurve, curves: *const *const NurbsCurve, curve_count: usize, surfaces: *const *const NurbsSurface, surface_count: usize, solids: *const *const Solid, faces: *const i32, solid_count: usize, tolerance: f64, pick_points: *const f64, pick_point_count: usize, pick_indices: *const u32, pick_index_count: usize, keep: bool) -> *mut CurveList;
    fn cadaclysm_blacksmith_nurbs_curve_extended_on_face(curve: *const NurbsCurve, solid: *const Solid, face: u32, at_start: bool, kind: u32, radius: f64, length: f64, tolerance: f64, joint_out: *mut f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_elevated(curve: *const NurbsCurve, by: u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_joined(curves: *const *const NurbsCurve, count: usize, tolerance: f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_tween(a: *const NurbsCurve, b: *const NurbsCurve, count: u32, method: u32, samples: u32, align: bool, tolerance: f64, out: *mut *mut NurbsCurve) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_transformed(curve: *const NurbsCurve, matrix: *const f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_clone(curve: *const NurbsCurve) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_free(curve: *mut NurbsCurve);
    fn cadaclysm_blacksmith_nurbs_curve_degree(curve: *const NurbsCurve) -> u32;
    fn cadaclysm_blacksmith_nurbs_curve_checksum(curve: *const NurbsCurve) -> u64;
    fn cadaclysm_blacksmith_nurbs_curve_memory_estimate(curve: *const NurbsCurve) -> u64;
    fn cadaclysm_blacksmith_nurbs_curve_control_count(curve: *const NurbsCurve) -> u32;
    fn cadaclysm_blacksmith_nurbs_curve_knot_count(curve: *const NurbsCurve) -> u32;
    fn cadaclysm_blacksmith_nurbs_curve_control_points(curve: *const NurbsCurve, xyz: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_weights(curve: *const NurbsCurve, w: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_knots(curve: *const NurbsCurve, k: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_is_rational(curve: *const NurbsCurve) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_is_closed(curve: *const NurbsCurve) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_domain(curve: *const NurbsCurve, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_point(curve: *const NurbsCurve, t: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_derivatives(curve: *const NurbsCurve, t: f64, order: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_curvature(curve: *const NurbsCurve, t: f64, out: *mut CadaclysmBlacksmithCurvature) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_torsion(curve: *const NurbsCurve, t: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_curvature_derivative(curve: *const NurbsCurve, t: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_recognize(curve: *const NurbsCurve, tolerance: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_reduce_degree(curve: *const NurbsCurve, degree: u32, tolerance: f64, deviation_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_set_end_condition(curve: *const NurbsCurve, end: u32, values: *const f64, count: u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_perpendicular_frames(curve: *const NurbsCurve, ts: *const f64, count: usize, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_length(curve: *const NurbsCurve, accuracy: f64, out: *mut CadaclysmBlacksmithLength) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_point_at_length(curve: *const NurbsCurve, s: f64, accuracy: f64, out: *mut CadaclysmBlacksmithAt) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_divide_by_count(curve: *const NurbsCurve, n: u32, accuracy: f64) -> *mut Samples;
    fn cadaclysm_blacksmith_nurbs_curve_divide_by_length(curve: *const NurbsCurve, step: f64, accuracy: f64) -> *mut Samples;
    fn cadaclysm_blacksmith_nurbs_curve_plane_hits(curve: *const NurbsCurve, origin: *const f64, normal: *const f64) -> *mut Samples;
    fn cadaclysm_blacksmith_nurbs_curve_face_hits(curve: *const NurbsCurve, solid: *const Solid, face: u32, tolerance: f64) -> *mut Samples;
    fn cadaclysm_blacksmith_nurbs_curve_inflections(curve: *const NurbsCurve) -> *mut Samples;
    fn cadaclysm_blacksmith_nurbs_curve_knot_continuity(curve: *const NurbsCurve, out: *mut CadaclysmBlacksmithKnotContinuity) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_spiral(axis: *const f64, start: *const f64, pitch: f64, turns: f64, end_radius: f64, error_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_length_between(curve: *const NurbsCurve, t0: f64, t1: f64, accuracy: f64, out: *mut CadaclysmBlacksmithLength) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_point_at_normalized_length(curve: *const NurbsCurve, f: f64, accuracy: f64, out: *mut CadaclysmBlacksmithAt) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_points_at_normalized_lengths(curve: *const NurbsCurve, f: *const f64, n: u32, accuracy: f64) -> *mut Samples;
    fn cadaclysm_blacksmith_nurbs_curve_divide_equidistant(curve: *const NurbsCurve, distance: f64) -> *mut Samples;
    fn cadaclysm_blacksmith_nurbs_curve_divide_as_contour(curve: *const NurbsCurve, from: *const f64, to: *const f64, interval: f64) -> *mut Samples;
    fn cadaclysm_blacksmith_nurbs_curve_mass(curve: *const NurbsCurve, accuracy: f64, out: *mut CadaclysmBlacksmithLengthMass) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_face_isocurves(solid: *const Solid, face: u32, along_u: bool, at: f64, tolerance: f64) -> *mut CurveList;
    fn cadaclysm_blacksmith_nurbs_curve_from_two_views(a: *const NurbsCurve, direction_a: *const f64, b: *const NurbsCurve, direction_b: *const f64, tolerance: f64) -> *mut CurveList;
    fn cadaclysm_blacksmith_face_iso_intervals(solid: *const Solid, face: u32, along_u: bool, at: f64, out: *mut f64, capacity: u32) -> u32;
    fn cadaclysm_blacksmith_nurbs_curve_is_isoparametric(curve: *const NurbsCurve, solid: *const Solid, face: u32, tolerance: f64, at_out: *mut f64) -> i32;
    fn cadaclysm_blacksmith_solid_section_curves(solid: *const Solid, origin: *const f64, normal: *const f64, tolerance: f64) -> *mut CurveList;
    fn cadaclysm_blacksmith_solid_contour_curves(solid: *const Solid, from: *const f64, to: *const f64, interval: f64, tolerance: f64) -> *mut CurveList;
    fn cadaclysm_blacksmith_curve_list_count(list: *const CurveList) -> u32;
    fn cadaclysm_blacksmith_curve_list_curve(list: *const CurveList, i: u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_curve_list_info(list: *const CurveList, i: u32, out: *mut CadaclysmBlacksmithCurveInfo) -> bool;
    fn cadaclysm_blacksmith_curve_list_free(list: *mut CurveList);
    fn cadaclysm_blacksmith_composite_curve_new(curves: *const *const NurbsCurve, count: usize, tolerance: f64) -> *mut CompositeCurve;
    fn cadaclysm_blacksmith_composite_curve_from_edges(solid: *const Solid, edges: *const u32, count: usize, tolerance: f64) -> *mut CompositeCurve;
    fn cadaclysm_blacksmith_composite_curve_free(curve: *mut CompositeCurve);
    fn cadaclysm_blacksmith_composite_curve_piece_count(curve: *const CompositeCurve) -> u32;
    fn cadaclysm_blacksmith_composite_curve_piece(curve: *const CompositeCurve, i: u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_composite_curve_piece_range(curve: *const CompositeCurve, i: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_composite_curve_domain(curve: *const CompositeCurve, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_composite_curve_is_closed(curve: *const CompositeCurve) -> bool;
    fn cadaclysm_blacksmith_composite_curve_point(curve: *const CompositeCurve, t: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_composite_curve_derivatives(curve: *const CompositeCurve, t: f64, order: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_composite_curve_length(curve: *const CompositeCurve, accuracy: f64, out: *mut CadaclysmBlacksmithLength) -> bool;
    fn cadaclysm_blacksmith_composite_curve_closest_point(curve: *const CompositeCurve, p: *const f64, out: *mut f64) -> i32;
    fn cadaclysm_blacksmith_composite_curve_to_nurbs(curve: *const CompositeCurve) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_sweep_path_along_composite(curve: *const CompositeCurve, tolerance: f64) -> *mut SweepPath;
    fn cadaclysm_blacksmith_composite_curve_projected(curve: *const CompositeCurve, solid: *const Solid, faces: *const u32, face_count: usize, mode: u32, vector: *const f64, max_distance: f64, tolerance: f64) -> *mut CurveList;
    fn cadaclysm_blacksmith_nurbs_curve_knot_inserted(curve: *const NurbsCurve, t: f64, times: u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_knots_refined(curve: *const NurbsCurve, knots: *const f64, count: u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_knot_removed(curve: *const NurbsCurve, t: f64, times: u32, tolerance: f64, removed: *mut u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_compatible(curves: *const *const NurbsCurve, count: usize, out: *mut *mut NurbsCurve) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_reparametrized(curve: *const NurbsCurve, lo: f64, hi: f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_uniform(curve: *const NurbsCurve) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_non_rational(curve: *const NurbsCurve) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_greville(curve: *const NurbsCurve, params: *mut f64, xyz: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_curve_periodic(curve: *const NurbsCurve, smooth: bool) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_mean(a: *const NurbsCurve, b: *const NurbsCurve, tolerance: f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_lined_up(a: *const NurbsCurve, b: *const NurbsCurve, tolerance: f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_nurbs_curve_directions_match(a: *const NurbsCurve, b: *const NurbsCurve, tolerance: f64) -> i32;
    fn cadaclysm_blacksmith_nurbs_curve_conic_type(curve: *const NurbsCurve, tolerance: f64) -> i32;
    fn cadaclysm_blacksmith_loft_curves(sections: *const *const NurbsCurve, count: usize, degree: u32, loose: bool, closed: bool) -> *mut Solid;
    fn cadaclysm_blacksmith_rail_revolve(profile: *const NurbsCurve, rail: *const NurbsCurve, axis: *const f64, scale_height: bool, solid: bool) -> *mut Solid;
    fn cadaclysm_blacksmith_sweep_rail(
        rail: *const NurbsCurve,
        sections: *const *const NurbsCurve,
        count: usize,
        frame: u32,
        up: *const f64,
        tolerance: f64,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sweep_along(
        rail: *const NurbsCurve,
        sections: *const *const NurbsCurve,
        count: usize,
        guide: *const NurbsCurve,
        options_json: *const c_char,
        tolerance: f64,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_varsweep(
        path: *const NurbsCurve,
        section_json: *const c_char,
        guides: *const *const NurbsCurve,
        guide_count: usize,
        options_json: *const c_char,
        tolerance: f64,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_pipe_along(
        rail: *const NurbsCurve,
        radius: f64,
        thickness: f64,
        options_json: *const c_char,
        tolerance: f64,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_loft_along(
        sections: *const *const NurbsCurve,
        count: usize,
        rails: *const *const NurbsCurve,
        rail_count: usize,
        centreline: *const NurbsCurve,
        options_json: *const c_char,
        tolerance: f64,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sweep_two_rails(
        rail_a: *const NurbsCurve,
        rail_b: *const NurbsCurve,
        sections: *const *const NurbsCurve,
        count: usize,
        tolerance: f64,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_edge_surface(curves: *const *const NurbsCurve, count: usize, tolerance: f64, error_out: *mut f64) -> *mut Solid;
    fn cadaclysm_blacksmith_network_surface(
        u_curves: *const *const NurbsCurve,
        u_count: usize,
        v_curves: *const *const NurbsCurve,
        v_count: usize,
        tolerance: f64,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_continuity(
        a: *const Solid,
        face_a: u32,
        side_a: u32,
        b: *const Solid,
        face_b: u32,
        side_b: u32,
        samples: u32,
        out: *mut CadaclysmBlacksmithContinuity
    ) -> bool;
    fn cadaclysm_blacksmith_edge_continuity(solid: *const Solid, edge: u32, samples: u32, out: *mut CadaclysmBlacksmithContinuity) -> bool;
    fn cadaclysm_blacksmith_surface_faired(
        solid: *const Solid,
        face: u32,
        tolerance: f64,
        degree: u32,
        controls_u: u32,
        controls_v: u32,
        keep: *const i32,
        no_inflection: u32,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_curvature_turns(solid: *const Solid, face: u32, samples: u32, out: *mut CadaclysmBlacksmithCurvatureTurns) -> bool;
    fn cadaclysm_blacksmith_curvature_turn_points(solid: *const Solid, face: u32, samples: u32, mean: bool) -> *mut Samples;
    fn cadaclysm_blacksmith_highlight_kink(solid: *const Solid, edge: u32, samples: u32, out: *mut CadaclysmBlacksmithHighlightKink) -> bool;
    fn cadaclysm_blacksmith_draft(
        solid: *const Solid,
        faces: *const u32,
        count: usize,
        plane: *const f64,
        angle: f64,
        tolerance: f64,
        progress: Progress,
        user: *mut c_void
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_draft_two_sided(
        solid: *const Solid,
        faces: *const u32,
        count: usize,
        plane: *const f64,
        above: f64,
        below: f64,
        tolerance: f64,
        progress: Progress,
        user: *mut c_void
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_draft_angle_at(solid: *const Solid, face: u32, point: *const f64, pull: *const f64, out: *mut CadaclysmBlacksmithDraftPoint) -> bool;
    fn cadaclysm_blacksmith_body_draft(
        solid: *const Solid,
        edges: *const u32,
        count: usize,
        pull: *const f64,
        above: f64,
        below: f64,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_draft_analysis(solid: *const Solid, pull: *const f64, threshold: f64, tolerance: f64) -> *mut DraftAnalysis;
    fn cadaclysm_blacksmith_draft_analysis_count(analysis: *const DraftAnalysis) -> u32;
    fn cadaclysm_blacksmith_draft_analysis_face(analysis: *const DraftAnalysis, i: u32, out: *mut CadaclysmBlacksmithFaceDraft) -> bool;
    fn cadaclysm_blacksmith_draft_analysis_free(analysis: *mut DraftAnalysis);
    fn cadaclysm_blacksmith_profile_through(xy: *const f64, count: usize, degree: u32, closed: bool, start: *const f64, end: *const f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_fit(xy: *const f64, count: usize, degree: u32, tolerance: f64, out_error: *mut f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_equation(x: *const c_char, y: *const c_char, var: *const c_char, t0: f64, t1: f64, params_json: *const c_char, tolerance: f64, degree: u32, closed: i32, max_points: u32, error_out: *mut f64) -> *mut Profile;
    fn cadaclysm_blacksmith_profile_medial_axis(profile: *const Profile, tolerance: f64) -> *mut MedialAxis;
    fn cadaclysm_blacksmith_medial_axis_count(axis: *const MedialAxis) -> u32;
    fn cadaclysm_blacksmith_medial_axis_branch_points(axis: *const MedialAxis, branch: u32, out: *mut f64, capacity: u32) -> i32;
    fn cadaclysm_blacksmith_medial_axis_branch_curve(axis: *const MedialAxis, branch: u32, out_error: *mut f64) -> *mut Profile;
    fn cadaclysm_blacksmith_medial_axis_free(axis: *mut MedialAxis);
    fn cadaclysm_blacksmith_draft_sheet(profile: *const Profile, frame: *const f64, angle: f64, length: f64, stop: *const Solid, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_evolved(spine: *const Profile, frame: *const f64, profile: *const Profile, closed: bool, join: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_rule_default(thickness: f64, out: *mut CadaclysmBlacksmithSheetRule) -> bool;
    fn cadaclysm_blacksmith_sheet_base(profile: *const Profile, frame: *const f64, rule: *const CadaclysmBlacksmithSheetRule, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_contour(
        path: *const f64,
        point_count: usize,
        frame: *const f64,
        width: f64,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_lofted_flange(
        a: *const f64,
        a_count: usize,
        b: *const f64,
        b_count: usize,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_flange(

        solid: *const Solid,
        edges: *const u32,
        count: usize,
        angle: f64,
        length: f64,
        offsets: *const f64,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_hem(
        solid: *const Solid,
        edges: *const u32,
        count: usize,
        kind: u32,
        length: f64,
        gap: f64,
        angle: f64,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_fold(
        solid: *const Solid,
        face: u32,
        line: *const f64,
        angle: f64,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_rip(solid: *const Solid, edges: *const u32, count: usize, gap: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_convert(solid: *const Solid, fixed_face: u32, rule: *const CadaclysmBlacksmithSheetRule, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_corner_relief(solid: *const Solid, rule: *const CadaclysmBlacksmithSheetRule, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_rip_points(solid: *const Solid, face: u32, points: *const f64, gap: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_rip_face(solid: *const Solid, face: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_join(
        solid: *const Solid,
        edge_a: u32,
        edge_b: u32,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_fillet(
        solid: *const Solid,
        edges: *const u32,
        count: usize,
        radius: f64,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_chamfer(
        solid: *const Solid,
        edges: *const u32,
        count: usize,
        distance: f64,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_jog(
        solid: *const Solid,
        face: u32,
        line: *const f64,
        offset: f64,
        angle: f64,
        dimension: u32,
        fixed_length: bool,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_close_corners(
        solid: *const Solid,
        faces: *const u32,
        count: usize,
        closure: u32,
        gap: f64,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_form(
        solid: *const Solid,
        face: u32,
        point: *const f64,
        direction: *const f64,
        kind: u32,
        length: f64,
        width: f64,
        depth: f64,
        radius: f64,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_gusset(
        solid: *const Solid,
        face: u32,
        at: f64,
        width: f64,
        depth: f64,
        draft: f64,
        rounded: bool,
        count: u32,
        spacing: f64,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_sheet_punch(
        solid: *const Solid,
        face: u32,
        tool: *const Solid,
        removal: *const u32,
        count: usize,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_is_sheet_metal(solid: *const Solid, tolerance: f64) -> bool;
    fn cadaclysm_blacksmith_sheet_bend_faces(solid: *const Solid, tolerance: f64, out: *mut u32) -> i32;
    fn cadaclysm_blacksmith_sheet_info(solid: *const Solid, fixed_face: u32, tolerance: f64, out: *mut CadaclysmBlacksmithSheetInfo) -> bool;
    fn cadaclysm_blacksmith_sheet_bends(solid: *const Solid, fixed_face: u32, tolerance: f64, out: *mut CadaclysmBlacksmithBendInfo) -> i32;
    fn cadaclysm_blacksmith_flat_pattern(solid: *const Solid, fixed_face: u32, rule: *const CadaclysmBlacksmithSheetRule, tolerance: f64) -> *mut FlatPattern;
    fn cadaclysm_blacksmith_flat_pattern_with(
        solid: *const Solid,
        fixed_face: u32,
        rule: *const CadaclysmBlacksmithSheetRule,
        bend_table: *const c_char,
        overrides: *const CadaclysmBlacksmithBendOverride,
        count: usize,
        tolerance: f64
    ) -> *mut FlatPattern;
    fn cadaclysm_blacksmith_bend_table_kind(table: *const c_char) -> i32;
    fn cadaclysm_blacksmith_bend_table_lookup(table: *const c_char, thickness: f64, radius: f64, angle: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_gauge_count(table: *const c_char) -> i32;
    fn cadaclysm_blacksmith_gauge_name(table: *const c_char, index: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_gauge_rule(table: *const c_char, gauge: *const c_char, out: *mut CadaclysmBlacksmithSheetRule) -> bool;
    fn cadaclysm_blacksmith_flat_pattern_body(fp: *const FlatPattern) -> *mut Solid;
    fn cadaclysm_blacksmith_flat_pattern_formed_body(fp: *const FlatPattern, forms: *const u32, count: usize, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_flat_pattern_profile(fp: *const FlatPattern) -> *mut Profile;
    fn cadaclysm_blacksmith_flat_pattern_frame(fp: *const FlatPattern, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_flat_pattern_bend_count(fp: *const FlatPattern) -> u32;
    fn cadaclysm_blacksmith_flat_pattern_bend(fp: *const FlatPattern, i: u32, out: *mut CadaclysmBlacksmithFlatBend) -> bool;
    fn cadaclysm_blacksmith_flat_pattern_fold_bend_count(fp: *const FlatPattern) -> u32;
    fn cadaclysm_blacksmith_flat_pattern_fold_bend(fp: *const FlatPattern, i: u32, out: *mut CadaclysmBlacksmithBend) -> bool;
    fn cadaclysm_blacksmith_flat_pattern_form_count(fp: *const FlatPattern) -> u32;
    fn cadaclysm_blacksmith_flat_pattern_form(fp: *const FlatPattern, i: u32, out: *mut CadaclysmBlacksmithFlatForm) -> bool;
    fn cadaclysm_blacksmith_flat_pattern_form_point_count(fp: *const FlatPattern, i: u32) -> u32;
    fn cadaclysm_blacksmith_flat_pattern_form_outline(fp: *const FlatPattern, i: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_flat_pattern_trim(
        fp: *const FlatPattern,
        relief: u32,
        relief_size: f64,
        corner_break: u32,
        break_size: f64,
        tolerance: f64
    ) -> *mut FlatPattern;
    fn cadaclysm_blacksmith_flat_pattern_dxf(fp: *const FlatPattern, units: u32, flags: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_flat_pattern_free(fp: *mut FlatPattern);
    fn cadaclysm_blacksmith_fold_flat(
        profile: *const Profile,
        frame: *const f64,
        bends: *const CadaclysmBlacksmithBend,
        count: usize,
        rule: *const CadaclysmBlacksmithSheetRule,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_page_add_flat_pattern(page: *mut Page, fp: *const FlatPattern, x: f64, y: f64, flags: u32) -> i32;
    fn cadaclysm_blacksmith_page_add_model_view(page: *mut Page, solids: *const *const Solid, count: usize, options_json: *const c_char) -> i32;
    fn cadaclysm_blacksmith_page_add_derived_view(page: *mut Page, parent: i32, options_json: *const c_char) -> i32;
    fn cadaclysm_blacksmith_page_add_view_break(page: *mut Page, view: i32, options_json: *const c_char) -> i32;
    fn cadaclysm_blacksmith_page_add_dimension(page: *mut Page, view: i32, options_json: *const c_char) -> i32;
    fn cadaclysm_blacksmith_page_add_sketch_dimensions(page: *mut Page, view: i32, sketch: *const Sketch, options_json: *const c_char) -> i32;
    fn cadaclysm_blacksmith_page_add_hole_table(page: *mut Page, view: i32, options_json: *const c_char) -> i32;
    fn cadaclysm_blacksmith_page_info_json(page: *const Page) -> *mut c_char;
    fn cadaclysm_blacksmith_page_set_paper(page: *mut Page, options_json: *const c_char) -> bool;
    fn cadaclysm_blacksmith_page_set_layer(page: *mut Page, options_json: *const c_char) -> bool;
    fn cadaclysm_blacksmith_page_add_annotation(page: *mut Page, view: i32, options_json: *const c_char) -> i32;
    fn cadaclysm_blacksmith_page_add_table(page: *mut Page, options_json: *const c_char) -> i32;
    fn cadaclysm_blacksmith_page_add_parts_list(page: *mut Page, assembly: *const Assembly, options_json: *const c_char) -> i32;
    // The page as a PDF: OWNED bytes, `*len` of them, freed with `bytes_free`.
    fn cadaclysm_blacksmith_page_pdf(page: *const Page, len: *mut usize) -> *mut u8;
    fn cadaclysm_blacksmith_pages_pdf(pages: *const *const Page, count: usize, len: *mut usize) -> *mut u8;
    fn cadaclysm_blacksmith_unroll(
        solid: *const Solid,
        faces: *const u32,
        face_count: usize,
        curves: *const *const NurbsCurve,
        curve_count: usize,
        points: *const f64,
        point_count: usize,
        explode: bool,
        tolerance: f64
    ) -> *mut Unrolled;
    fn cadaclysm_blacksmith_unrolled_sheet(u: *const Unrolled) -> *mut Solid;
    fn cadaclysm_blacksmith_unrolled_face_count(u: *const Unrolled) -> u32;
    fn cadaclysm_blacksmith_unrolled_faces(u: *const Unrolled, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_unrolled_curve_piece_count(u: *const Unrolled, curve: u32) -> u32;
    fn cadaclysm_blacksmith_unrolled_curve_piece(u: *const Unrolled, curve: u32, piece: u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_unrolled_point(u: *const Unrolled, i: u32, out: *mut f64) -> i32;
    fn cadaclysm_blacksmith_unrolled_not_developable_count(u: *const Unrolled) -> u32;
    fn cadaclysm_blacksmith_unrolled_not_developable(u: *const Unrolled, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_unrolled_cut_count(u: *const Unrolled) -> u32;
    fn cadaclysm_blacksmith_unrolled_cuts(u: *const Unrolled, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_unrolled_free(u: *mut Unrolled);
    fn cadaclysm_blacksmith_section_names() -> *mut c_char;
    fn cadaclysm_blacksmith_section_dimensions(designation: *const c_char, kind: *mut u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_section_profile(designation: *const c_char) -> *mut Profile;
    fn cadaclysm_blacksmith_section_custom(kind: u32, h: f64, b: f64, t: f64, tf: f64, r1: f64, r2: f64) -> *mut Profile;
    fn cadaclysm_blacksmith_weldment_new(tolerance: f64) -> *mut Weldment;
    fn cadaclysm_blacksmith_weldment_free(w: *mut Weldment);
    fn cadaclysm_blacksmith_weldment_add(w: *mut Weldment, profile: *const Profile, lines: *const f64, count: usize, anchor: u32, offset_x: f64, offset_y: f64, rotation: f64, mirror: bool, up: *const f64, corner: u32) -> i32;
    fn cadaclysm_blacksmith_weldment_trim(w: *mut Weldment, a: u32, b: u32, kind: u32) -> bool;
    fn cadaclysm_blacksmith_weldment_member_count(w: *const Weldment) -> u32;
    fn cadaclysm_blacksmith_weldment_member(w: *const Weldment, i: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_weldment_member_info(w: *const Weldment, i: u32, out: *mut CadaclysmBlacksmithMemberInfo) -> bool;
    fn cadaclysm_blacksmith_weldment_end_cap(w: *const Weldment, member: u32, end: u32, thickness: f64, offset: f64, inward: bool) -> *mut Solid;
    fn cadaclysm_blacksmith_weldment_gusset(w: *const Weldment, a: u32, b: u32, leg_a: f64, leg_b: f64, thickness: f64, chamfer: f64, offset: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_weldment_weld(w: *const Weldment, a: u32, b: u32, size: f64, out_length: *mut f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_weld_bead(solid: *const Solid, edge: u32, size: f64, out_length: *mut f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_coincidence_transform(a: *const Solid, b: *const Solid, tolerance: f64, out: *mut f64) -> i32;
    fn cadaclysm_blacksmith_cut_list(solids: *const *const Solid, count: usize, tags: *const *const c_char, tolerance: f64) -> *mut CutList;
    fn cadaclysm_blacksmith_cut_list_group_count(l: *const CutList) -> u32;
    fn cadaclysm_blacksmith_cut_list_group(l: *const CutList, g: u32, out: *mut CadaclysmBlacksmithCutGroup) -> bool;
    fn cadaclysm_blacksmith_cut_list_group_bodies(l: *const CutList, g: u32, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_cut_list_group_tag(l: *const CutList, g: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_cut_list_csv(l: *const CutList) -> *mut c_char;
    fn cadaclysm_blacksmith_cut_list_free(l: *mut CutList);
    fn cadaclysm_blacksmith_mesh_silhouette(mesh: *const TriangleMesh, perspective: bool, v: *const f64, boundary: bool, plane: *const f64) -> *mut CurveList;
    fn cadaclysm_blacksmith_nurbs_curve_curve_hits(a: *const NurbsCurve, b: *const NurbsCurve, tolerance: f64, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_nurbs_curve_deviation(a: *const NurbsCurve, b: *const NurbsCurve, tolerance: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_solid_curve_hits(solid: *const Solid, curve: *const NurbsCurve, face: i32, tolerance: f64, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_solid_ray_hits(solid: *const Solid, origin: *const f64, direction: *const f64, tolerance: f64, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_ray_shoot(solids: *const *const Solid, count: usize, origin: *const f64, direction: *const f64, max_reflections: u32, tolerance: f64, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_project_points_to_solids(solids: *const *const Solid, count: usize, points: *const f64, point_count: usize, direction: *const f64, tolerance: f64, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_project_points_to_meshes(meshes: *const *const TriangleMesh, count: usize, points: *const f64, point_count: usize, direction: *const f64, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_triangle_mesh_sample_points(mesh: *const TriangleMesh, count: u32, seed: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_profile_hatch_lines(profile: *const Profile, pattern: *const c_char, angle: f64, scale: f64, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_nurbs_surface_intersect(a: *const NurbsSurface, b: *const NurbsSurface, tolerance: f64, progress: Progress, user: *mut c_void) -> *mut Intersection;
    fn cadaclysm_blacksmith_triangle_mesh_line_hits(mesh: *const TriangleMesh, origin: *const f64, direction: *const f64, t0: f64, t1: f64, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_triangle_mesh_polyline_hits(mesh: *const TriangleMesh, points: *const f64, count: usize, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_triangle_mesh_plane_section(mesh: *const TriangleMesh, plane: *const f64) -> *mut CurveList;
    fn cadaclysm_blacksmith_triangle_mesh_contains(mesh: *const TriangleMesh, point: *const f64, tolerance: f64, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_solid_point_inside(solid: *const Solid, tolerance: f64, out: *mut f64) -> bool;
    // Face geometry, surface pairs, entity distance and reference geometry (2026-11-29).
    fn cadaclysm_blacksmith_face_geometry(solid: *const Solid, face: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_face_geometry_profile(solid: *const Solid, face: u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_surface_intersect(kind_a: i32, a: *const f64, kind_b: i32, b: *const f64, tolerance: f64, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_surface_intersect_curve(kind_a: i32, a: *const f64, kind_b: i32, b: *const f64, tolerance: f64, index: u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_entity_distance(a: *const Solid, kind_a: u32, index_a: u32, b: *const Solid, kind_b: u32, index_b: u32, tolerance: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_frame_at_angle(solid: *const Solid, edge: u32, angle: f64, face: i32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_frame_tangent(solid: *const Solid, face: u32, point: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_frame_through_edges(solid: *const Solid, edge_a: u32, edge_b: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_frame_normal_to_edge(solid: *const Solid, edge: u32, length: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_axis_of_face(solid: *const Solid, face: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_axis_of_edge(solid: *const Solid, edge: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_axis_of_planes(a: *const f64, b: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_axis_normal(solid: *const Solid, face: u32, point: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_point_edge_edge(solid: *const Solid, edge_a: u32, edge_b: u32, tolerance: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_point_edge_plane(solid: *const Solid, edge: u32, frame: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_point_three_planes(a: *const f64, b: *const f64, c: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_point_centre(solid: *const Solid, edge: u32, out: *mut f64) -> bool;
    // Topology and the B-rep builder (2026-11-30).
    fn cadaclysm_blacksmith_solid_shell_count(solid: *const Solid) -> u32;
    fn cadaclysm_blacksmith_solid_shell(solid: *const Solid, shell: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_solid_shell_faces(solid: *const Solid, shell: u32, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_face_shell(solid: *const Solid, face: u32) -> u32;
    fn cadaclysm_blacksmith_face_loop_count(solid: *const Solid, face: u32) -> u32;
    fn cadaclysm_blacksmith_face_loop(solid: *const Solid, face: u32, loop_index: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_loop_coedges(solid: *const Solid, face: u32, loop_index: u32, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_loop_edges(solid: *const Solid, face: u32, loop_index: u32, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_coedge_pcurve(solid: *const Solid, face: u32, loop_index: u32, coedge: u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_coedge_curve(solid: *const Solid, face: u32, loop_index: u32, coedge: u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_edge_vertices(solid: *const Solid, edge: u32, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_vertex_edges(solid: *const Solid, vertex: u32, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_face_flags(solid: *const Solid, face: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_edge_flags(solid: *const Solid, edge: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_face_from_surface(kind: i32, surface: *const f64, loops: *const *const NurbsCurve, loop_sizes: *const u32, loop_count: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_face_from_nurbs(surface: *const NurbsSurface, loops: *const *const NurbsCurve, loop_sizes: *const u32, loop_count: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_face_from_face(solid: *const Solid, face: u32, loops: *const *const NurbsCurve, loop_sizes: *const u32, loop_count: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_edge_from(curve: *const NurbsCurve, t0: f64, t1: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_wire_from(curves: *const *const NurbsCurve, count: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_from_faces(sheets: *const *const Solid, count: u32, tolerance: f64) -> *mut Solid;
    // Typed entity attributes, topology walks and collections, concavity at t, face
    // coincidence and mesh topology (2026-12-01).
    fn cadaclysm_blacksmith_with_entity_attribute(solid: *const Solid, kind: u32, index: u32, key: *const c_char, value_type: u32, text: *const c_char, numbers: *const f64) -> *mut Solid;
    fn cadaclysm_blacksmith_without_entity_attribute(solid: *const Solid, kind: u32, index: u32, key: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_entity_attribute_count(solid: *const Solid, kind: u32, index: u32) -> u32;
    fn cadaclysm_blacksmith_entity_attribute_key_at(solid: *const Solid, kind: u32, index: u32, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_entity_attribute(solid: *const Solid, kind: u32, index: u32, key: *const c_char, value_type: *mut u32, numbers: *mut f64) -> bool;
    fn cadaclysm_blacksmith_entity_attribute_text(solid: *const Solid, kind: u32, index: u32, key: *const c_char) -> *const c_char;
    fn cadaclysm_blacksmith_face_edges(solid: *const Solid, face: u32, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_face_adjacent_faces(solid: *const Solid, face: u32, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_vertex_faces(solid: *const Solid, vertex: u32, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_coedge_partners(solid: *const Solid, face: u32, loop_index: u32, coedge: u32, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_topology_collect(solid: *const Solid, what: u32, under: u32, index: u32, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_faces_same_surface(a: *const Solid, face_a: u32, b: *const Solid, face_b: u32) -> i32;
    fn cadaclysm_blacksmith_faces_coincident(a: *const Solid, face_a: u32, b: *const Solid, face_b: u32) -> i32;
    fn cadaclysm_blacksmith_edge_convexity_at(solid: *const Solid, edge: u32, t: f64, angular_tolerance: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_edge_is_smooth_manifold(solid: *const Solid, edge: u32, angular_tolerance: f64) -> i32;
    fn cadaclysm_blacksmith_triangle_mesh_topology_vertices(mesh: *const TriangleMesh, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_triangle_mesh_topology_vertex_of(mesh: *const TriangleMesh, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_triangle_mesh_topology_edges(mesh: *const TriangleMesh, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_triangle_mesh_edge_triangles(mesh: *const TriangleMesh, edge: u32, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_triangle_mesh_naked_edges(mesh: *const TriangleMesh, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_triangle_mesh_disjoint_count(mesh: *const TriangleMesh) -> u32;
    fn cadaclysm_blacksmith_wrap(solids: *const *const Solid, count: u32, offset: f64, tolerance: f64, planes: *const f64, plane_count: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_triangle_mesh_clash(
        a: *const *const TriangleMesh,
        a_count: u32,
        b: *const *const TriangleMesh,
        b_count: u32,
        clearance: f64,
        tolerance: f64,
        allowed: *const u32,
        allowed_count: u32,
        out: *mut f64
    ) -> u32;
    fn cadaclysm_blacksmith_nest(
        profiles: *const *const Profile,
        count: usize,
        quantities: *const u32,
        priorities: *const i32,
        sheet_width: f64,
        sheet_height: f64,
        max_sheets: u32,
        spacing: f64,
        margin: f64,
        rotations: u32,
        resolution: f64,
        tolerance: f64
    ) -> *mut Nest;
    fn cadaclysm_blacksmith_nest_placement_count(n: *const Nest) -> u32;
    fn cadaclysm_blacksmith_nest_placement(n: *const Nest, i: u32, out: *mut CadaclysmBlacksmithNestPlacement) -> bool;
    fn cadaclysm_blacksmith_nest_unplaced_count(n: *const Nest) -> u32;
    fn cadaclysm_blacksmith_nest_unplaced(n: *const Nest, i: u32, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_nest_sheet_count(n: *const Nest) -> u32;
    fn cadaclysm_blacksmith_nest_sheet_utilisation(n: *const Nest, sheet: u32) -> f64;
    fn cadaclysm_blacksmith_nest_utilisation(n: *const Nest) -> f64;
    fn cadaclysm_blacksmith_nest_free(n: *mut Nest);
    fn cadaclysm_blacksmith_structure_new(tolerance: f64) -> *mut Structure;
    fn cadaclysm_blacksmith_structure_free(s: *mut Structure);
    fn cadaclysm_blacksmith_structure_add_points(s: *mut Structure, profile: *const Profile, line: *const f64, anchor: u32, offset_x: f64, offset_y: f64, rotation: f64, mirror: bool, up: *const f64, tag: *const c_char) -> i32;
    fn cadaclysm_blacksmith_structure_add_planes(s: *mut Structure, profile: *const Profile, planes: *const f64, anchor: u32, offset_x: f64, offset_y: f64, rotation: f64, mirror: bool, up: *const f64, tag: *const c_char) -> i32;
    fn cadaclysm_blacksmith_structure_add_edge(s: *mut Structure, profile: *const Profile, solid: *const Solid, edge: u32, anchor: u32, offset_x: f64, offset_y: f64, rotation: f64, mirror: bool, up: *const f64, tag: *const c_char) -> i32;
    fn cadaclysm_blacksmith_structure_add_sketch_line(
        s: *mut Structure,
        profile: *const Profile,
        sketch: *const Sketch,
        line: u32,
        frame: *const f64,
        anchor: u32,
        offset_x: f64,
        offset_y: f64,
        rotation: f64,
        mirror: bool,
        up: *const f64,
        tag: *const c_char
    ) -> i32;
    fn cadaclysm_blacksmith_structure_member_count(s: *const Structure) -> u32;
    fn cadaclysm_blacksmith_structure_member(s: *const Structure, i: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_structure_member_info(s: *const Structure, i: u32, out: *mut CadaclysmBlacksmithMemberInfo) -> bool;
    fn cadaclysm_blacksmith_structure_member_tag(s: *const Structure, i: u32, source: *mut u32) -> *mut c_char;
    fn cadaclysm_blacksmith_structure_corner_count(s: *const Structure) -> u32;
    fn cadaclysm_blacksmith_structure_corner(s: *const Structure, i: u32, out: *mut CadaclysmBlacksmithStructureCorner) -> bool;
    fn cadaclysm_blacksmith_structure_corner_members(s: *const Structure, i: u32, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_structure_set_corner(s: *mut Structure, i: u32, rule: u32, top: i32, thickness: f64, offset: f64, inward: bool) -> bool;
    fn cadaclysm_blacksmith_structure_body_count(s: *const Structure) -> u32;
    fn cadaclysm_blacksmith_structure_body(s: *const Structure, i: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_structure_cut_list(s: *const Structure, tolerance: f64) -> *mut CutList;
    fn cadaclysm_blacksmith_squish(
        solid: *const Solid,
        faces: *const u32,
        face_count: usize,
        curves: *const *const NurbsCurve,
        curve_count: usize,
        points: *const f64,
        point_count: usize,
        explode: bool,
        deformation: u32,
        preserve_boundary: bool,
        tolerance: f64
    ) -> *mut Squished;
    fn cadaclysm_blacksmith_squished_sheet(q: *const Squished) -> *mut Solid;
    fn cadaclysm_blacksmith_squished_face_count(q: *const Squished) -> u32;
    fn cadaclysm_blacksmith_squished_faces(q: *const Squished, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_squished_distortion(q: *const Squished, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_squished_exact_count(q: *const Squished) -> u32;
    fn cadaclysm_blacksmith_squished_exact(q: *const Squished, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_squished_curve_piece_count(q: *const Squished, curve: u32) -> u32;
    fn cadaclysm_blacksmith_squished_curve_piece(q: *const Squished, curve: u32, piece: u32) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_squished_point(q: *const Squished, i: u32, out: *mut f64) -> i32;
    fn cadaclysm_blacksmith_squished_free(q: *mut Squished);
    fn cadaclysm_blacksmith_face_point(solid: *const Solid, face: u32, p: *const f64, tolerance: f64, out: *mut CadaclysmBlacksmithFacePoint) -> i32;
    fn cadaclysm_blacksmith_face_inner_point(solid: *const Solid, face: u32, out: *mut CadaclysmBlacksmithFacePoint) -> bool;
    fn cadaclysm_blacksmith_edge_point(solid: *const Solid, edge: u32, p: *const f64, tolerance: f64, out: *mut CadaclysmBlacksmithEdgePoint) -> i32;
    fn cadaclysm_blacksmith_edge_inner_point(solid: *const Solid, edge: u32, out: *mut CadaclysmBlacksmithEdgePoint) -> bool;
    fn cadaclysm_blacksmith_face_size(solid: *const Solid, face: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_edge_convexity(
        solid: *const Solid,
        edge: u32,
        angular_tolerance: f64,
        samples: u32,
        out: *mut CadaclysmBlacksmithEdgeConvexity
    ) -> bool;
    fn cadaclysm_blacksmith_edges_convexity(solid: *const Solid, angular_tolerance: f64, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_tangent_faces(solid: *const Solid, face: u32, angular_tolerance: f64, out: *mut u32) -> i32;
    fn cadaclysm_blacksmith_tangent_edges(solid: *const Solid, edge: u32, angular_tolerance: f64, out: *mut u32) -> i32;
    fn cadaclysm_blacksmith_tangent_face_groups(solid: *const Solid, angular_tolerance: f64, out: *mut u32) -> i32;
    fn cadaclysm_blacksmith_angle_points(a: *const f64, vertex: *const f64, b: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_angle_between(
        a: *const Solid,
        kind_a: u32,
        index_a: u32,
        b: *const Solid,
        kind_b: u32,
        index_b: u32,
        out: *mut CadaclysmBlacksmithAngle
    ) -> bool;
    fn cadaclysm_blacksmith_face_minimum_radius(solid: *const Solid, face: u32, samples: u32, out: *mut CadaclysmBlacksmithMinimumRadius) -> bool;
    fn cadaclysm_blacksmith_profile_area_properties(profile: *const Profile, accuracy: f64, out: *mut CadaclysmBlacksmithAreaProperties) -> bool;
    fn cadaclysm_blacksmith_match_side(a: *const Solid, face_a: u32, side_a: u32, b: *const Solid, face_b: u32, side_b: u32, level: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_blend_sides(
        a: *const Solid,
        face_a: u32,
        side_a: u32,
        b: *const Solid,
        face_b: u32,
        side_b: u32,
        level: u32,
        bulge: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_n_sided_patch(
        boundaries: *const CadaclysmBlacksmithPatchBoundary,
        count: usize,
        bulge: f64,
        tolerance: f64,
        report_out: *mut CadaclysmBlacksmithPatchReport
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_n_sided_patch_guided(
        boundaries: *const CadaclysmBlacksmithPatchBoundary,
        count: usize,
        guides: *const *const NurbsCurve,
        guide_count: usize,
        points: *const f64,
        point_count: usize,
        bulge: f64,
        tolerance: f64,
        report_out: *mut CadaclysmBlacksmithPatchReport,
        guide_deviation_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_loft_matched(
        sections: *const *const NurbsCurve,
        count: usize,
        degree: u32,
        start: *const CadaclysmBlacksmithFaceMatch,
        end: *const CadaclysmBlacksmithFaceMatch,
        start_out: *mut CadaclysmBlacksmithContinuity,
        end_out: *mut CadaclysmBlacksmithContinuity
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_network_surface_matched(
        u_curves: *const *const NurbsCurve,
        u_count: usize,
        v_curves: *const *const NurbsCurve,
        v_count: usize,
        sides: *const CadaclysmBlacksmithFaceMatch,
        tolerance: f64,
        error_out: *mut f64,
        sides_out: *mut CadaclysmBlacksmithContinuity
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_face_curvature_at(solid: *const Solid, face: u32, point: *const f64, out: *mut CadaclysmBlacksmithFaceCurvature) -> bool;
    fn cadaclysm_blacksmith_face_curvature_map(solid: *const Solid, face: u32, samples: u32, out: *mut CadaclysmBlacksmithFaceCurvatureMap) -> bool;
    fn cadaclysm_blacksmith_face_slope(solid: *const Solid, face: u32, direction: *const f64, samples: u32, out: *mut CadaclysmBlacksmithFaceSlope) -> bool;
    fn cadaclysm_blacksmith_points_deviation(
        solid: *const Solid,
        face: u32,
        points: *const f64,
        count: usize,
        tolerance: f64,
        out: *mut CadaclysmBlacksmithDeviation
    ) -> bool;
    fn cadaclysm_blacksmith_faces_deviation(
        a: *const Solid,
        face_a: u32,
        b: *const Solid,
        face_b: u32,
        samples: u32,
        tolerance: f64,
        out: *mut CadaclysmBlacksmithDeviation
    ) -> bool;
    fn cadaclysm_blacksmith_face_tangent_plane_at_edge(solid: *const Solid, face: u32, edge: u32, t: f64, out: *mut CadaclysmBlacksmithEdgeTangentPlane) -> bool;
    fn cadaclysm_blacksmith_fillet_surfaces(
        a: *const Solid,
        face_a: u32,
        b: *const Solid,
        face_b: u32,
        radius_start: f64,
        radius_end: f64,
        flip_a: bool,
        flip_b: bool,
        tolerance: f64,
        rail_a: *mut *mut NurbsCurve,
        rail_b: *mut *mut NurbsCurve,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_face_blend(
        a: *const Solid,
        faces_a: *const u32,
        face_count_a: usize,
        flip_a: bool,
        b: *const Solid,
        faces_b: *const u32,
        face_count_b: usize,
        flip_b: bool,
        shares: *const f64,
        radii: *const f64,
        station_count: usize,
        cliff_edge: i32,
        help: *const f64,
        tolerance: f64,
        rail_a: *mut *mut NurbsCurve,
        rail_b: *mut *mut NurbsCurve,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_hold_line_blend(
        a: *const Solid,
        faces_a: *const u32,
        face_count_a: usize,
        flip_a: bool,
        hold: *const NurbsCurve,
        b: *const Solid,
        faces_b: *const u32,
        face_count_b: usize,
        flip_b: bool,
        tolerance: f64,
        rail_a: *mut *mut NurbsCurve,
        rail_b: *mut *mut NurbsCurve,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_styled_blend(
        a: *const Solid,
        faces_a: *const u32,
        face_count_a: usize,
        hold_a: *const NurbsCurve,
        b: *const Solid,
        faces_b: *const u32,
        face_count_b: usize,
        hold_b: *const NurbsCurve,
        level: u32,
        bulge: f64,
        tolerance: f64,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_fillet_varying(solid: *const Solid, edges: *const u32, count: usize, radius_start: f64, radius_end: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_fillet_law(solid: *const Solid, edges: *const u32, count: usize, shares: *const f64, radii: *const f64, station_count: usize, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_fillet_law_expr(solid: *const Solid, edges: *const u32, count: usize, expression: *const c_char, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_fillet_chord(solid: *const Solid, edges: *const u32, count: usize, chord: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_fillet_shaped(solid: *const Solid, edges: *const u32, count: usize, radius: f64, shape: u32, rho: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_fillet_setback(solid: *const Solid, edges: *const u32, count: usize, radius: f64, setback: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_fillet_partial(solid: *const Solid, edges: *const u32, count: usize, radius: f64, start_offset: f64, end_offset: f64, tolerance: f64) -> *mut Solid;

    fn cadaclysm_blacksmith_fillet_run_out(solid: *const Solid, edges: *const u32, count: usize, radius: f64, start_offset: f64, end_offset: f64, run_out: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_fillet_elliptical(solid: *const Solid, edges: *const u32, count: usize, face: u32, distance: f64, distance_other: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_fillet_asymmetric(solid: *const Solid, edges: *const u32, count: usize, face: u32, distance: f64, distance_other: f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_fillet_full_round(solid: *const Solid, side: u32, centre: u32, other_side: u32, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_fillet_rule(
        solid: *const Solid,
        faces: *const u32,
        face_count: usize,
        between: *const u32,
        between_count: usize,
        rule: u32,
        radius: f64,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_split_by_curve(sheet: *const Solid, curve: *const NurbsCurve, direction: *const f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_trim_by_curve(sheet: *const Solid, curve: *const NurbsCurve, direction: *const f64, keep_inside: bool, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_join_sheets(sheets: *const *const Solid, count: usize, tolerance: f64, report: *mut CadaclysmBlacksmithJoinReport) -> *mut Solid;
    fn cadaclysm_blacksmith_split_along_curve(sheet: *const Solid, curve: *const NurbsCurve, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_panel_gap(sheet: *const Solid, curve: *const NurbsCurve, gap: f64, flange: f64, tolerance: f64, out: *mut *mut Solid) -> bool;
    fn cadaclysm_blacksmith_split_by_sheet(solid: *const Solid, sheet: *const Solid, extend: bool, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_trim_by_sheet(sheet: *const Solid, tool: *const Solid, side: i32, point: *const f64, extend: bool, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_mutual_trim(
        a: *const Solid,
        b: *const Solid,
        side_a: i32,
        point_a: *const f64,
        side_b: i32,
        point_b: *const f64,
        tolerance: f64,
        out: *mut *mut Solid
    ) -> bool;
    fn cadaclysm_blacksmith_split_faces_by_sheet(solid: *const Solid, tool: *const Solid, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_split_faces_by_plane(solid: *const Solid, plane: *const f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_imprint_bodies(a: *const Solid, b: *const Solid, tolerance: f64, out: *mut *mut Solid) -> bool;
    fn cadaclysm_blacksmith_flange(
        sheet: *const Solid,
        edges: *const u32,
        count: usize,
        section: *const NurbsCurve,
        tolerance: f64,
        join: bool,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_extrude_to(
        sheet: *const Solid,
        edges: *const u32,
        count: usize,
        direction: *const f64,
        target: *const Solid,
        tolerance: f64,
        join: bool,
        error_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_recess(sheet: *const Solid, outline: *const NurbsCurve, depth: f64, draft: f64, fillet: f64, pane: bool, tolerance: f64, faces_out: *mut u32) -> *mut Solid;
    fn cadaclysm_blacksmith_mirror_join(half: *const Solid, plane: *const f64, snap: f64, tolerance: f64, report_out: *mut f64) -> *mut Solid;
    fn cadaclysm_blacksmith_pattern_rectangular(
        direction1: *const f64,
        count1: u32,
        spacing1: f64,
        direction2: *const f64,
        count2: u32,
        spacing2: f64,
        symmetric: bool,
        skip: *const u32,
        skip_count: u32,
        out: *mut f64
    ) -> u32;
    fn cadaclysm_blacksmith_pattern_circular(axis: *const f64, count: u32, angle: f64, symmetric: bool, skip: *const u32, skip_count: u32, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_pattern_mirror(plane: *const f64, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_pattern_along(curve: *const NurbsCurve, count: u32, spacing: f64, orient: u32, skip: *const u32, skip_count: u32, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_pattern(solid: *const Solid, transforms: *const f64, count: u32, tolerance: f64, report_out: *mut f64) -> *mut Solid;
    fn cadaclysm_blacksmith_pattern_feature(solid: *const Solid, tool: *const Solid, op: u32, transforms: *const f64, count: u32, tolerance: f64, report_out: *mut f64) -> *mut Solid;
    fn cadaclysm_blacksmith_hole(
        solid: *const Solid,
        points: *const f64,
        count: u32,
        diameter: f64,
        direction: *const f64,
        extent: u32,
        depth: f64,
        tip_angle: f64,
        face: u32,
        head: u32,
        head_diameter: f64,
        head_depth: f64,
        head_angle: f64,
        tolerance: f64,
        report_out: *mut f64,
        bottoms_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_hole_tool(
        solid: *const Solid,
        points: *const f64,
        count: u32,
        diameter: f64,
        direction: *const f64,
        extent: u32,
        depth: f64,
        tip_angle: f64,
        face: u32,
        head: u32,
        head_diameter: f64,
        head_depth: f64,
        head_angle: f64,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_hole_threaded(
        solid: *const Solid,
        points: *const f64,
        count: u32,
        diameter: f64,
        direction: *const f64,
        extent: u32,
        depth: f64,
        tip_angle: f64,
        face: u32,
        head: u32,
        head_diameter: f64,
        head_depth: f64,
        head_angle: f64,
        designation: *const c_char,
        thread_depth: f64,
        flags: u32,
        tolerance: f64,
        report_out: *mut f64,
        bottoms_out: *mut f64,
        thread_depths_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_hole_threaded_tool(
        solid: *const Solid,
        points: *const f64,
        count: u32,
        diameter: f64,
        direction: *const f64,
        extent: u32,
        depth: f64,
        tip_angle: f64,
        face: u32,
        head: u32,
        head_diameter: f64,
        head_depth: f64,
        head_angle: f64,
        designation: *const c_char,
        thread_depth: f64,
        flags: u32,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_thread_size_count() -> u32;
    fn cadaclysm_blacksmith_thread_size_at(index: u32, out: *mut f64) -> *const c_char;
    fn cadaclysm_blacksmith_thread_size_size(index: u32) -> *const c_char;
    fn cadaclysm_blacksmith_thread_size_find(designation: *const c_char) -> i32;
    fn cadaclysm_blacksmith_thread(
        solid: *const Solid,
        face: u32,
        designation: *const c_char,
        pitch: f64,
        diameter: f64,
        angle: f64,
        length: f64,
        offset: f64,
        flags: u32,
        tolerance: f64,
        report_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_thread_tool(
        solid: *const Solid,
        face: u32,
        designation: *const c_char,
        pitch: f64,
        diameter: f64,
        angle: f64,
        length: f64,
        offset: f64,
        flags: u32,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_cosmetic_thread(
        solid: *const Solid,
        face: u32,
        designation: *const c_char,
        pitch: f64,
        diameter: f64,
        length: f64,
        offset: f64,
        flags: u32,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_thread_record(solid: *const Solid, face: u32, out: *mut f64, designation_out: *mut *const c_char) -> bool;
    fn cadaclysm_blacksmith_thread_record_form(solid: *const Solid, face: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_wrap_curve(
        solid: *const Solid,
        face: u32,
        curve: *const NurbsCurve,
        mode: u32,
        anchor: *const f64,
        plane: *const f64,
        direction: *const f64,
        tolerance: f64,
        report_out: *mut f64
    ) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_wrap_profiles(
        solid: *const Solid,
        face: u32,
        profiles: *const *const Profile,
        count: u32,
        mode: u32,
        anchor: *const f64,
        plane: *const f64,
        direction: *const f64,
        tolerance: f64,
        report_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_scribe(
        solid: *const Solid,
        face: u32,
        curves: *const *const NurbsCurve,
        count: u32,
        mode: u32,
        anchor: *const f64,
        plane: *const f64,
        direction: *const f64,
        tolerance: f64,
        report_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_emboss(
        solid: *const Solid,
        face: u32,
        profiles: *const *const Profile,
        count: u32,
        height: f64,
        draft: f64,
        mode: u32,
        anchor: *const f64,
        plane: *const f64,
        direction: *const f64,
        tolerance: f64,
        report_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_emboss_tool(
        solid: *const Solid,
        face: u32,
        profiles: *const *const Profile,
        count: u32,
        height: f64,
        draft: f64,
        mode: u32,
        anchor: *const f64,
        plane: *const f64,
        direction: *const f64,
        tolerance: f64,
        report_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_indent(
        target: *const Solid,
        tool: *const Solid,
        clearance: f64,
        thickness: f64,
        direction: *const f64,
        tolerance: f64,
        report_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_hole_stack(
        solid: *const Solid,
        points: *const f64,
        count: u32,
        direction: *const f64,
        extent: u32,
        depth: f64,
        face: u32,
        tip_angle: f64,
        near: *const f64,
        near_count: u32,
        far: *const f64,
        far_count: u32,
        tolerance: f64,
        report_out: *mut f64,
        exits_out: *mut f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_hole_stack_tool(
        solid: *const Solid,
        points: *const f64,
        count: u32,
        direction: *const f64,
        extent: u32,
        depth: f64,
        face: u32,
        tip_angle: f64,
        near: *const f64,
        near_count: u32,
        far: *const f64,
        far_count: u32,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_rib(solid: *const Solid, curve: *const NurbsCurve, plane: *const f64, thickness: f64, side: u32, toward: *const f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_rib_tool(solid: *const Solid, curve: *const NurbsCurve, plane: *const f64, thickness: f64, side: u32, toward: *const f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_rib_revolved(solid: *const Solid, curve: *const NurbsCurve, axis: *const f64, angle: f64, toward: *const f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_rib_revolved_tool(solid: *const Solid, curve: *const NurbsCurve, axis: *const f64, angle: f64, toward: *const f64, tolerance: f64) -> *mut Solid;
    fn cadaclysm_blacksmith_web(
        solid: *const Solid,
        curves: *const *const NurbsCurve,
        count: u32,
        plane: *const f64,
        thickness: f64,
        side: u32,
        depth: f64,
        both_ways: bool,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_web_tool(
        solid: *const Solid,
        curves: *const *const NurbsCurve,
        count: u32,
        plane: *const f64,
        thickness: f64,
        side: u32,
        depth: f64,
        both_ways: bool,
        tolerance: f64
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_classifier_new(solid: *const Solid, tolerance: f64) -> *mut Classifier;
    fn cadaclysm_blacksmith_classifier_contains(classifier: *const Classifier, point: *const f64, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_classifier_free(classifier: *mut Classifier);
    fn cadaclysm_blacksmith_rtree_new() -> *mut RTree;
    fn cadaclysm_blacksmith_rtree_from_boxes(ids: *const u32, boxes: *const f64, n: u32) -> *mut RTree;
    fn cadaclysm_blacksmith_rtree_from_points(xyz: *const f64, n: u32) -> *mut RTree;
    fn cadaclysm_blacksmith_rtree_from_triangles(xyz: *const f64, n_points: u32, indices: *const u32, n_triangles: u32) -> *mut RTree;
    fn cadaclysm_blacksmith_solid_face_tree(solid: *const Solid) -> *mut RTree;
    fn cadaclysm_blacksmith_rtree_insert(tree: *mut RTree, id: u32, box_: *const f64) -> bool;
    fn cadaclysm_blacksmith_rtree_insert_point(tree: *mut RTree, id: u32, p: *const f64) -> bool;
    fn cadaclysm_blacksmith_rtree_remove(tree: *mut RTree, id: u32, box_: *const f64) -> bool;
    fn cadaclysm_blacksmith_rtree_count(tree: *const RTree) -> u32;
    fn cadaclysm_blacksmith_rtree_bounds(tree: *const RTree, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_rtree_free(tree: *mut RTree);
    fn cadaclysm_blacksmith_rtree_search(tree: *const RTree, box_: *const f64) -> *mut RTreeHits;
    fn cadaclysm_blacksmith_rtree_within(tree: *const RTree, p: *const f64, r: f64) -> *mut RTreeHits;
    fn cadaclysm_blacksmith_rtree_nearest(tree: *const RTree, p: *const f64, k: u32) -> *mut RTreeHits;
    fn cadaclysm_blacksmith_rtree_ray(tree: *const RTree, origin: *const f64, direction: *const f64, max_t: f64) -> *mut RTreeHits;
    fn cadaclysm_blacksmith_rtree_hits_count(hits: *const RTreeHits) -> u32;
    fn cadaclysm_blacksmith_rtree_hits_at(hits: *const RTreeHits, i: u32, out: *mut CadaclysmBlacksmithRTreeHit) -> bool;
    fn cadaclysm_blacksmith_rtree_hits_free(hits: *mut RTreeHits);
    fn cadaclysm_blacksmith_rtree_overlaps(a: *const RTree, b: *const RTree, slack: f64) -> *mut RTreePairs;
    fn cadaclysm_blacksmith_rtree_self_overlaps(tree: *const RTree, slack: f64) -> *mut RTreePairs;
    fn cadaclysm_blacksmith_rtree_pairs_count(pairs: *const RTreePairs) -> u32;
    fn cadaclysm_blacksmith_rtree_pairs_at(pairs: *const RTreePairs, i: u32, out: *mut CadaclysmBlacksmithRTreePair) -> bool;
    fn cadaclysm_blacksmith_rtree_pairs_free(pairs: *mut RTreePairs);
    fn cadaclysm_blacksmith_interpolator_new(samples: *const f64, count: u32, dimension: u32, cyclic: bool) -> *mut Interpolator;
    fn cadaclysm_blacksmith_interpolator_count(interpolator: *const Interpolator) -> u32;
    fn cadaclysm_blacksmith_interpolator_dimension(interpolator: *const Interpolator) -> u32;
    fn cadaclysm_blacksmith_interpolator_cyclic(interpolator: *const Interpolator) -> bool;
    fn cadaclysm_blacksmith_interpolator_at(interpolator: *const Interpolator, t: f64, mode: u32, out: *mut f64, out_len: u32) -> bool;
    fn cadaclysm_blacksmith_interpolator_sample(interpolator: *const Interpolator, ts: *const f64, n: u32, mode: u32, out: *mut f64, out_len: u32) -> bool;
    fn cadaclysm_blacksmith_interpolator_free(interpolator: *mut Interpolator);
    fn cadaclysm_blacksmith_expression_parse(text: *const c_char, unit: *const c_char, at: *mut u32) -> *mut Expression;
    fn cadaclysm_blacksmith_expression_evaluate(expression: *const Expression, env: *const c_char, at: *mut u32) -> *mut c_char;
    fn cadaclysm_blacksmith_expression_names(expression: *const Expression) -> *mut c_char;
    fn cadaclysm_blacksmith_expression_free(expression: *mut Expression);
    fn cadaclysm_blacksmith_part_evaluate(text: *const c_char, configuration: *const c_char, params: *const c_char, read: *const c_char) -> *mut PartEvaluation;
    fn cadaclysm_blacksmith_part_evaluation_json(evaluation: *const PartEvaluation) -> *mut c_char;
    fn cadaclysm_blacksmith_part_evaluation_body_count(evaluation: *const PartEvaluation) -> u32;
    fn cadaclysm_blacksmith_part_evaluation_body_name(evaluation: *const PartEvaluation, body: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_part_evaluation_solid_count(evaluation: *const PartEvaluation, body: u32) -> u32;
    fn cadaclysm_blacksmith_part_evaluation_solid(evaluation: *const PartEvaluation, body: u32, i: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_part_evaluation_free(evaluation: *mut PartEvaluation);
    fn cadaclysm_blacksmith_morph_twist(start: *const f64, end: *const f64, angle: f64, infinite: bool) -> *mut Morph;
    fn cadaclysm_blacksmith_morph_bend(start: *const f64, end: *const f64, point: *const f64, angle: f64, straight: bool, symmetric: bool) -> *mut Morph;
    fn cadaclysm_blacksmith_morph_taper(start: *const f64, end: *const f64, start_radius: f64, end_radius: f64, flat: *const f64, infinite: bool) -> *mut Morph;
    fn cadaclysm_blacksmith_morph_stretch(start: *const f64, end: *const f64, new_length: f64) -> *mut Morph;
    fn cadaclysm_blacksmith_morph_flow(from: *const NurbsCurve, to: *const NurbsCurve, prevent_stretching: bool) -> *mut Morph;
    fn cadaclysm_blacksmith_morph_splop(plane: *const f64, surface: *const NurbsSurface, u: f64, v: f64, scale: f64, angle: f64) -> *mut Morph;
    fn cadaclysm_blacksmith_morph_sporph(from: *const NurbsSurface, to: *const NurbsSurface) -> *mut Morph;
    fn cadaclysm_blacksmith_morph_maelstrom(plane: *const f64, radius0: f64, radius1: f64, angle: f64) -> *mut Morph;
    fn cadaclysm_blacksmith_morph_with_options(morph: *const Morph, tolerance: f64, quick_preview: bool, preserve_structure: bool) -> *mut Morph;
    fn cadaclysm_blacksmith_morph_kind(morph: *const Morph) -> *const c_char;
    fn cadaclysm_blacksmith_morph_points(morph: *const Morph, xyz: *const f64, count: usize, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_morph_mesh(morph: *const Morph, positions: *const f64, position_count: usize, indices: *const u32, index_count: usize, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_morph_mesh_indices(morph: *const Morph, positions: *const f64, position_count: usize, indices: *const u32, index_count: usize, out: *mut u32) -> u32;
    fn cadaclysm_blacksmith_morph_curve(morph: *const Morph, curve: *const NurbsCurve, deviation_out: *mut f64) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_morph_surface(morph: *const Morph, surface: *const NurbsSurface, deviation_out: *mut f64) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_morph_solid(morph: *const Morph, solid: *const Solid, deviation_out: *mut f64) -> *mut Solid;
    fn cadaclysm_blacksmith_morph_free(morph: *mut Morph);
    fn cadaclysm_blacksmith_animation_new() -> *mut Animation;
    fn cadaclysm_blacksmith_animation_clone(animation: *const Animation) -> *mut Animation;
    fn cadaclysm_blacksmith_animation_add_track(
        animation: *mut Animation,
        target: *const c_char,
        channel: u32,
        mode: u32,
        times: *const f64,
        values: *const f64,
        count: u32,
        dimension: u32
    ) -> i32;
    fn cadaclysm_blacksmith_animation_set_pivot(animation: *mut Animation, track: u32, pivot3: *const f64, axis3: *const f64) -> bool;
    fn cadaclysm_blacksmith_animation_track_count(animation: *const Animation) -> u32;
    fn cadaclysm_blacksmith_animation_target_count(animation: *const Animation) -> u32;
    fn cadaclysm_blacksmith_animation_duration(animation: *const Animation) -> f64;
    fn cadaclysm_blacksmith_animation_target(animation: *const Animation, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_animation_track_target(animation: *const Animation, track: u32) -> *const c_char;
    fn cadaclysm_blacksmith_animation_track_channel(animation: *const Animation, track: u32) -> u32;
    fn cadaclysm_blacksmith_animation_track_mode(animation: *const Animation, track: u32) -> u32;
    fn cadaclysm_blacksmith_animation_track_count_keys(animation: *const Animation, track: u32) -> u32;
    fn cadaclysm_blacksmith_animation_track_dimension(animation: *const Animation, track: u32) -> u32;
    fn cadaclysm_blacksmith_animation_track_pivot(animation: *const Animation, track: u32, out6: *mut f64) -> bool;
    fn cadaclysm_blacksmith_animation_track_keys(
        animation: *const Animation,
        track: u32,
        times: *mut f64,
        times_len: u32,
        values: *mut f64,
        values_len: u32
    ) -> bool;
    fn cadaclysm_blacksmith_animation_track_value_at(animation: *const Animation, track: u32, t: f64, out: *mut f64, out_len: u32) -> bool;
    fn cadaclysm_blacksmith_animation_values_size(animation: *const Animation) -> u32;
    fn cadaclysm_blacksmith_animation_values_at(animation: *const Animation, t: f64, out: *mut f64, out_len: u32) -> bool;
    fn cadaclysm_blacksmith_animation_placement_at(animation: *const Animation, target: u32, t: f64, out16: *mut f64) -> bool;
    fn cadaclysm_blacksmith_animation_camera_at(animation: *const Animation, t: f64, out6: *mut f64) -> bool;
    fn cadaclysm_blacksmith_animation_add_camera_path(
        animation: *mut Animation,
        target: *const c_char,
        curve: *const NurbsCurve,
        start: f64,
        end: f64,
        keys: u32,
        look_ahead: f64,
        mode: u32
    ) -> i32;
    fn cadaclysm_blacksmith_animation_free(animation: *mut Animation);
    fn cadaclysm_blacksmith_contains(solid: *const Solid, point: *const f64, tolerance: f64, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_closest(a: *const Solid, b: *const Solid, tolerance: f64, progress: Progress, user: *mut c_void, out: *mut CadaclysmBlacksmithClosest) -> bool;
    fn cadaclysm_blacksmith_closest_point(solid: *const Solid, p: *const f64, max_distance: f64, tolerance: f64, out: *mut CadaclysmBlacksmithPointFoot) -> i32;
    fn cadaclysm_blacksmith_projector_new(solid: *const Solid, tolerance: f64) -> *mut Projector;
    fn cadaclysm_blacksmith_projector_closest_point(projector: *const Projector, p: *const f64, max_distance: f64, out: *mut CadaclysmBlacksmithPointFoot) -> i32;
    fn cadaclysm_blacksmith_projector_free(projector: *mut Projector);
    fn cadaclysm_blacksmith_face_closest_point(solid: *const Solid, face: u32, p: *const f64, out: *mut CadaclysmBlacksmithPointFoot) -> i32;
    fn cadaclysm_blacksmith_edge_closest_point(solid: *const Solid, edge: u32, p: *const f64, out: *mut f64) -> i32;
    fn cadaclysm_blacksmith_nurbs_curve_closest_point(curve: *const NurbsCurve, p: *const f64, out: *mut f64) -> i32;
    fn cadaclysm_blacksmith_nurbs_curve_closest_point_within(curve: *const NurbsCurve, p: *const f64, max_distance: f64, out: *mut f64) -> i32;
    fn cadaclysm_blacksmith_nurbs_curve_closest_points(a: *const NurbsCurve, b: *const NurbsCurve, max_distance: f64, out: *mut CadaclysmBlacksmithCurvePair) -> i32;
    fn cadaclysm_blacksmith_curve_closest_points(solid: *const Solid, curve: *const NurbsCurve, max_distance: f64, tolerance: f64, out: *mut CadaclysmBlacksmithCurveBodyFoot) -> i32;
    fn cadaclysm_blacksmith_projector_curve_closest_points(projector: *const Projector, curve: *const NurbsCurve, max_distance: f64, out: *mut CadaclysmBlacksmithCurveBodyFoot) -> i32;
    fn cadaclysm_blacksmith_nurbs_curve_closest_object(curve: *const NurbsCurve, kinds: *const u8, count: u32, solids: *const *const Solid, n_solids: u32, curves: *const *const NurbsCurve, n_curves: u32, points: *const f64, n_points: u32, projectors: *const *const Projector, n_projectors: u32, meshes: *const *const TriangleMesh, n_meshes: u32, surfaces: *const *const NurbsSurface, n_surfaces: u32, max_distance: f64, tolerance: f64, out: *mut CadaclysmBlacksmithNearestObject) -> i32;
    fn cadaclysm_blacksmith_triangle_mesh_new(positions: *const f64, vertex_count: u32, indices: *const u32, triangle_count: u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_from_mesh(
        positions: *const f64,
        vertex_count: u32,
        indices: *const u32,
        triangle_count: u32,
        weld_tolerance: f64,
        angle_tolerance: f64,
        distance_tolerance: f64,
        mode: u32,
        report: *mut u32
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_triangle_mesh(solid: *const Solid, tolerance: f64) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_free(mesh: *mut TriangleMesh);
    fn cadaclysm_blacksmith_triangle_mesh_vertex_count(mesh: *const TriangleMesh) -> u32;
    fn cadaclysm_blacksmith_triangle_mesh_checksum(mesh: *const TriangleMesh) -> u64;
    fn cadaclysm_blacksmith_triangle_mesh_memory_estimate(mesh: *const TriangleMesh) -> u64;
    fn cadaclysm_blacksmith_triangle_mesh_triangle_count(mesh: *const TriangleMesh) -> u32;
    fn cadaclysm_blacksmith_triangle_mesh_bounds(mesh: *const TriangleMesh, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_mesh_measure(mesh: *const TriangleMesh, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_mesh_closest_point(mesh: *const TriangleMesh, p: *const f64, max_distance: f64, out: *mut CadaclysmBlacksmithMeshPoint) -> i32;
    fn cadaclysm_blacksmith_triangle_mesh_curve_closest_points(mesh: *const TriangleMesh, curve: *const NurbsCurve, max_distance: f64, out: *mut CadaclysmBlacksmithCurveMeshFoot) -> i32;
    fn cadaclysm_blacksmith_triangle_mesh_positions(mesh: *const TriangleMesh, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_mesh_indices(mesh: *const TriangleMesh, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_triangle_mesh_check(mesh: *const TriangleMesh, counts: *mut u32) -> bool;
    fn cadaclysm_blacksmith_triangle_mesh_repair(mesh: *const TriangleMesh, weld_tolerance: f64, report: *mut u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_fill_holes(mesh: *const TriangleMesh, max_edges: u32, filled: *mut u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_smooth(mesh: *const TriangleMesh, iterations: u32, factor: f64, method: u32, keep_boundary: bool) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_shell(mesh: *const TriangleMesh, thickness: f64, direction: u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_self_intersections(mesh: *const TriangleMesh, pairs: *mut u32, points: *mut f64, capacity: u32) -> i64;
    fn cadaclysm_blacksmith_triangle_mesh_box(min: *const f64, max: *const f64, nx: u32, ny: u32, nz: u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_plane(origin: *const f64, x_axis: *const f64, y_axis: *const f64, nx: u32, ny: u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_sphere(centre: *const f64, radius: f64, segments: u32, rings: u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_ico_sphere(centre: *const f64, radius: f64, subdivisions: u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_quad_sphere(centre: *const f64, radius: f64, subdivisions: u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_cylinder(base: *const f64, top: *const f64, radius: f64, segments: u32, caps: bool) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_cone(base: *const f64, apex: *const f64, radius: f64, segments: u32, cap: bool) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_torus(centre: *const f64, axis: *const f64, major: f64, minor: f64, segments: u32, tube_segments: u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_from_polylines(points: *const f64, loop_counts: *const u32, loop_count: usize) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_pipe(curve: *const NurbsCurve, radius: f64, segments: u32, tolerance: f64, caps: bool) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_extrusion(curve: *const NurbsCurve, direction: *const f64, tolerance: f64) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_boolean(mesh: *const TriangleMesh, other: *const TriangleMesh, op: u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_split(mesh: *const TriangleMesh, other: *const TriangleMesh, outside: *mut *mut TriangleMesh, inside: *mut *mut TriangleMesh) -> bool;
    fn cadaclysm_blacksmith_triangle_mesh_subdivide(mesh: *const TriangleMesh, levels: u32, smooth: bool) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_reduce(mesh: *const TriangleMesh, target_triangles: u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_collapse_short_edges(mesh: *const TriangleMesh, min_length: f64, collapsed: *mut u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_offset(mesh: *const TriangleMesh, distance: f64) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_heal_naked_edges(mesh: *const TriangleMesh, distance: f64, healed: *mut u32) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_unweld(mesh: *const TriangleMesh, angle: f64) -> *mut TriangleMesh;
    fn cadaclysm_blacksmith_triangle_mesh_point_at(mesh: *const TriangleMesh, triangle: u32, barycentric: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_mesh_normal_at(mesh: *const TriangleMesh, triangle: u32, barycentric: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_mesh_unwrap(mesh: *const TriangleMesh, max_angle: f64, uvs: *mut f64, charts: *mut u32, chart_count: *mut u32) -> bool;
    // Texture coordinates by projection (0 planar, 1 box, 2 cylindrical, 3 spherical): six doubles a
    // triangle into `uvs`. Colours from a PNG or JPEG at `uv_count` (u, v) pairs, per corner or per
    // vertex: four doubles (RGBA 0..1) a vertex into `colours`.
    fn cadaclysm_blacksmith_triangle_mesh_project_uvs(mesh: *const TriangleMesh, projection: u32, origin: *const f64, z_axis: *const f64, x_axis: *const f64, size: *const f64, uvs: *mut f64) -> bool;
    fn cadaclysm_blacksmith_triangle_mesh_vertex_colours(mesh: *const TriangleMesh, image: *const u8, image_len: usize, uvs: *const f64, uv_count: usize, filter: u32, wrap: u32, v_origin: u32, colours: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_new(points: *const f64, n_u: u32, n_v: u32, degree_u: u32, degree_v: u32, weights: *const f64, knots_u: *const f64, n_knots_u: u32, knots_v: *const f64, n_knots_v: u32) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_solid_face_surface(solid: *const Solid, face: u32) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_solid_face_poles(solid: *const Solid, face: u32, degree_u: u32, degree_v: u32, spans_u: u32, spans_v: u32) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_nurbs_surface_free(surface: *mut NurbsSurface);
    fn cadaclysm_blacksmith_nurbs_surface_degrees(surface: *const NurbsSurface, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_counts(surface: *const NurbsSurface, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_checksum(surface: *const NurbsSurface) -> u64;
    fn cadaclysm_blacksmith_nurbs_surface_memory_estimate(surface: *const NurbsSurface) -> u64;
    fn cadaclysm_blacksmith_nurbs_surface_domain(surface: *const NurbsSurface, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_point_at(surface: *const NurbsSurface, u: f64, v: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_normal_at(surface: *const NurbsSurface, u: f64, v: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_to_sheet(surface: *const NurbsSurface) -> *mut Solid;
    fn cadaclysm_blacksmith_nurbs_surface_closest_point(surface: *const NurbsSurface, p: *const f64, max_distance: f64, out: *mut CadaclysmBlacksmithSurfacePoint) -> i32;
    fn cadaclysm_blacksmith_nurbs_surface_curve_closest_points(surface: *const NurbsSurface, curve: *const NurbsCurve, max_distance: f64, out: *mut CadaclysmBlacksmithCurveSurfaceFoot) -> i32;
    fn cadaclysm_blacksmith_nurbs_surface_control_points(surface: *const NurbsSurface, xyz: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_weights(surface: *const NurbsSurface, w: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_knots(surface: *const NurbsSurface, dir: u32, k: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_elevated(surface: *const NurbsSurface, dir: u32, by: u32) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_nurbs_surface_knot_inserted(surface: *const NurbsSurface, dir: u32, t: f64, times: u32) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_nurbs_surface_knots_refined(surface: *const NurbsSurface, dir: u32, knots: *const f64, count: u32) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_nurbs_surface_knot_removed(surface: *const NurbsSurface, dir: u32, t: f64, times: u32, tolerance: f64, removed: *mut u32) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_nurbs_surface_extended(surface: *const NurbsSurface, side: u32, length: f64) -> *mut NurbsSurface;
    fn cadaclysm_blacksmith_nurbs_surface_second_derivatives(surface: *const NurbsSurface, u: f64, v: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_curvature(surface: *const NurbsSurface, u: f64, v: f64, out: *mut CadaclysmBlacksmithSurfaceCurvature) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_third_derivatives(surface: *const NurbsSurface, u: f64, v: f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_curvature_derivative(
        surface: *const NurbsSurface,
        u: f64,
        v: f64,
        direction: *const f64,
        out: *mut CadaclysmBlacksmithCurvatureDerivative
    ) -> bool;
    fn cadaclysm_blacksmith_nurbs_surface_hermite(u: *const f64, n_u: u32, v: *const f64, n_v: u32, points: *const f64, du: *const f64, dv: *const f64, twists: *const f64) -> *mut NurbsSurface;
    // Mechanical drawings: hidden-line removal, the projected outline, the page and DXF profiles.
    fn cadaclysm_blacksmith_hlr_options_init(options: *mut CadaclysmBlacksmithHlrOptions);
    fn cadaclysm_blacksmith_hlr(solids: *const *const Solid, count: usize, options: *const CadaclysmBlacksmithHlrOptions) -> *mut Hlr;
    fn cadaclysm_blacksmith_hlr_mesh(meshes: *const *const TriangleMesh, count: usize, options: *const CadaclysmBlacksmithHlrOptions) -> *mut Hlr;
    fn cadaclysm_blacksmith_hlr_line_count(hlr: *const Hlr) -> u32;
    fn cadaclysm_blacksmith_hlr_line(hlr: *const Hlr, i: u32, out: *mut CadaclysmBlacksmithHlrLine) -> bool;
    fn cadaclysm_blacksmith_hlr_line_beziers2d(hlr: *const Hlr, i: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_hlr_line_beziers3d(hlr: *const Hlr, i: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_hlr_report(hlr: *const Hlr, out: *mut CadaclysmBlacksmithHlrReport) -> bool;
    fn cadaclysm_blacksmith_hlr_free(hlr: *mut Hlr);
    fn cadaclysm_blacksmith_projected_outline(solids: *const *const Solid, count: usize, options: *const CadaclysmBlacksmithHlrOptions) -> *mut ProfileList;
    fn cadaclysm_blacksmith_spun_profile(
        solids: *const *const Solid,
        count: usize,
        axis: *const f64,
        toward: *const f64,
        tolerance: f64,
        deviation_out: *mut f64,
        fitted_out: *mut u32
    ) -> *mut ProfileList;
    fn cadaclysm_blacksmith_page_new(units: u32) -> *mut Page;
    fn cadaclysm_blacksmith_page_add_view(page: *mut Page, hlr: *const Hlr, x: f64, y: f64, scale: f64) -> bool;
    fn cadaclysm_blacksmith_page_add_profile(page: *mut Page, profile: *const Profile, layer: *const c_char, x: f64, y: f64) -> bool;
    fn cadaclysm_blacksmith_page_add_hatch(page: *mut Page, profile: *const Profile, layer: *const c_char, pattern: *const c_char, angle: f64, scale: f64, x: f64, y: f64) -> bool;
    fn cadaclysm_blacksmith_page_add_text(page: *mut Page, text: *const c_char, layer: *const c_char, x: f64, y: f64, height: f64, angle: f64, halign: *const c_char, valign: *const c_char) -> bool;
    fn cadaclysm_blacksmith_page_entity_count(page: *const Page) -> u32;
    fn cadaclysm_blacksmith_page_svg_text(page: *const Page) -> *mut c_char;
    fn cadaclysm_blacksmith_page_dxf_text(page: *const Page) -> *mut c_char;
    fn cadaclysm_blacksmith_page_free(page: *mut Page);
    fn cadaclysm_blacksmith_dxf_profiles(text: *const c_char, tolerance: f64) -> *mut ProfileList;
    fn cadaclysm_blacksmith_svg_profiles(text: *const c_char, tolerance: f64) -> *mut ProfileList;
    fn cadaclysm_blacksmith_drawing_file_read(bytes: *const u8, len: usize) -> *mut DrawingFile;
    fn cadaclysm_blacksmith_drawing_file_free(f: *mut DrawingFile);
    fn cadaclysm_blacksmith_drawing_file_entity_count(f: *const DrawingFile) -> u32;
    fn cadaclysm_blacksmith_drawing_file_layer_count(f: *const DrawingFile) -> u32;
    fn cadaclysm_blacksmith_drawing_file_layer_name(f: *const DrawingFile, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_drawing_file_skipped_count(f: *const DrawingFile) -> u32;
    fn cadaclysm_blacksmith_drawing_file_skipped_name(f: *const DrawingFile, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_drawing_file_skipped_number(f: *const DrawingFile, i: u32) -> u32;
    fn cadaclysm_blacksmith_drawing_file_layout_count(f: *const DrawingFile) -> u32;
    fn cadaclysm_blacksmith_drawing_file_layout_name(f: *const DrawingFile, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_drawing_file_svg(f: *const DrawingFile, layout: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_drawing_file_dxf(f: *const DrawingFile, layout: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_drawing_file_profiles(f: *const DrawingFile, tolerance: f64) -> *mut ProfileList;
    fn cadaclysm_blacksmith_drawing_file_image_count(f: *const DrawingFile) -> u32;
    fn cadaclysm_blacksmith_drawing_file_image_path(f: *const DrawingFile, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_mesh(solid: *const Solid, tolerance: f64) -> CadaclysmBlacksmithMesh;
    fn cadaclysm_blacksmith_mesh64(solid: *const Solid, tolerance: f64) -> CadaclysmBlacksmithMesh64;
    fn cadaclysm_blacksmith_mesh_face_triangles(solid: *const Solid, tolerance: f64) -> CadaclysmBlacksmithFaceTriangles;
    fn cadaclysm_blacksmith_edge_polylines(solid: *const Solid, tolerance: f64) -> CadaclysmBlacksmithPolylines;
    fn cadaclysm_blacksmith_edge_polyline_colours(solid: *const Solid, tolerance: f64) -> CadaclysmBlacksmithColours;
    // A held tessellation: declared to match the header for parity, unused by the SDK's
    // own borrow-checked API (`crate::blacksmith`), which keeps `&mut self` views borrowed
    // from the solid instead.
    fn cadaclysm_blacksmith_tessellation(solid: *const Solid, tolerance: f64) -> *mut Tessellation;
    fn cadaclysm_blacksmith_tessellation_free(tessellation: *mut Tessellation);
    fn cadaclysm_blacksmith_tessellation_mesh(tessellation: *const Tessellation) -> CadaclysmBlacksmithMesh;
    fn cadaclysm_blacksmith_tessellation_mesh64(tessellation: *const Tessellation) -> CadaclysmBlacksmithMesh64;
    fn cadaclysm_blacksmith_tessellation_face_triangles(tessellation: *const Tessellation) -> CadaclysmBlacksmithFaceTriangles;
    fn cadaclysm_blacksmith_tessellation_edge_polylines(tessellation: *const Tessellation) -> CadaclysmBlacksmithPolylines;
    fn cadaclysm_blacksmith_bounds(solid: *const Solid, tolerance: f64, min: *mut f64, max: *mut f64) -> bool;
    fn cadaclysm_blacksmith_bounds64(solid: *const Solid, tolerance: f64, min: *mut f64, max: *mut f64) -> bool;
    fn cadaclysm_blacksmith_box(solid: *const Solid, min: *mut f64, max: *mut f64) -> bool;
    fn cadaclysm_blacksmith_step(solids: *const *const Solid, count: usize, schema: *const c_char, unit: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_sat_text(solids: *const *const Solid, count: usize, unit: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_sat(solids: *const *const Solid, count: usize, path: *const c_char, unit: u32) -> bool;
    // A `.3dm`: OWNED bytes, `*len` of them, freed with `bytes_free` and that same length --
    // never `string_free`. On success a non-null `last_error` holds the writer's notes.
    fn cadaclysm_blacksmith_3dm_bytes(solids: *const *const Solid, count: usize, unit: u32, len: *mut usize) -> *mut u8;
    // The solids' meshes as one STL, OBJ or glTF file: OWNED bytes, freed with `bytes_free`.
    // `names` NULL or `count` strings; `looks` NULL or six doubles a solid.
    fn cadaclysm_blacksmith_mesh_file(
        solids: *const *const Solid,
        count: usize,
        format: *const c_char,
        names: *const *const c_char,
        looks: *const f64,
        tolerance: f64,
        len: *mut usize
    ) -> *mut u8;
    // A triangle mesh as one file in any format `mesh_file` writes: OWNED bytes, freed with
    // `bytes_free`. `name` NULL or empty for `Mesh`.
    fn cadaclysm_blacksmith_triangle_mesh_file(mesh: *const TriangleMesh, format: *const c_char, name: *const c_char, len: *mut usize) -> *mut u8;
    // `triangle_mesh_file` with a colour per vertex (`colour_count` doubles, four a vertex): OWNED
    // bytes, freed with `bytes_free`.
    fn cadaclysm_blacksmith_triangle_mesh_coloured_file(mesh: *const TriangleMesh, colours: *const f64, colour_count: usize, format: *const c_char, name: *const c_char, len: *mut usize) -> *mut u8;
    fn cadaclysm_blacksmith_3dm(solids: *const *const Solid, count: usize, path: *const c_char, unit: u32) -> bool;
    fn cadaclysm_blacksmith_assembly_3dm_bytes(assembly: *const Assembly, unit: u32, len: *mut usize) -> *mut u8;
    fn cadaclysm_blacksmith_assembly_3dm(assembly: *const Assembly, path: *const c_char, unit: u32) -> bool;
    fn cadaclysm_blacksmith_bytes_free(bytes: *mut u8, len: usize);
    fn cadaclysm_blacksmith_brep_text(solids: *const *const Solid, count: usize) -> *mut c_char;
    fn cadaclysm_blacksmith_brep(solids: *const *const Solid, count: usize, path: *const c_char) -> bool;
    fn cadaclysm_blacksmith_svg_options_init(options: *mut CadaclysmBlacksmithSvgOptions);
    fn cadaclysm_blacksmith_svg_text(solids: *const *const Solid, count: usize, options: *const CadaclysmBlacksmithSvgOptions) -> *mut c_char;
    fn cadaclysm_blacksmith_svg(solids: *const *const Solid, count: usize, path: *const c_char, options: *const CadaclysmBlacksmithSvgOptions) -> bool;
    // A solid's silhouette, an OWNED block of `count * 16` doubles (a segment's four control
    // points' x, y, z, then its four weights), freed with the `_free` beside it, handing back
    // the `count` the call wrote. See `Solid::silhouette_beziers`, which does both.
    fn cadaclysm_blacksmith_silhouette_beziers(solid: *const Solid, options: *const CadaclysmBlacksmithSvgOptions, count: *mut u32) -> *mut f64;
    fn cadaclysm_blacksmith_silhouette_beziers_free(data: *mut f64, count: u32);
    fn cadaclysm_blacksmith_fem_options_init(options: *mut CadaclysmBlacksmithFemOptions);
    fn cadaclysm_blacksmith_fem_mesh(
        solid: *const Solid,
        placement: *const f64,
        options: *const CadaclysmBlacksmithFemOptions,
        progress: Progress,
        user: *mut c_void
    ) -> *mut Fem;
    fn cadaclysm_blacksmith_fem_mesh_view(m: *const Fem, out: *mut CadaclysmBlacksmithFemMeshView) -> bool;
    fn cadaclysm_blacksmith_fem_mesh_edge(m: *const Fem, i: u32, out: *mut CadaclysmBlacksmithFemEdge) -> bool;
    fn cadaclysm_blacksmith_fem_mesh_vertex(m: *const Fem, i: u32, out: *mut CadaclysmBlacksmithFemVertex) -> bool;
    fn cadaclysm_blacksmith_fem_mesh_open_edge(m: *const Fem, i: u32, a: *mut u32, b: *mut u32, brep_edge: *mut u32) -> bool;
    fn cadaclysm_blacksmith_fem_mesh_folded_edge(m: *const Fem, i: u32, a: *mut u32, b: *mut u32, brep_edge: *mut u32) -> bool;
    fn cadaclysm_blacksmith_fem_mesh_crossing_count(m: *const Fem) -> u32;
    fn cadaclysm_blacksmith_fem_mesh_crossing(m: *const Fem, i: u32, a: *mut u32, b: *mut u32) -> bool;
    fn cadaclysm_blacksmith_fem_mesh_msh_text(m: *const Fem) -> *mut c_char;
    fn cadaclysm_blacksmith_fem_mesh_save_msh(m: *const Fem, path: *const c_char) -> bool;
    fn cadaclysm_blacksmith_fem_mesh_free(m: *mut Fem);
    // The additive pair a drawing takes solids and profiles together through -- see
    // `crate::blacksmith::svg_text_of`/`svg_of`.
    fn cadaclysm_blacksmith_drawing_svg_text(
        solids: *const *const Solid,
        solid_count: usize,
        profiles: *const *const Profile,
        profile_count: usize,
        options: *const CadaclysmBlacksmithSvgOptions
    ) -> *mut c_char;
    fn cadaclysm_blacksmith_drawing_svg(
        solids: *const *const Solid,
        solid_count: usize,
        profiles: *const *const Profile,
        profile_count: usize,
        path: *const c_char,
        options: *const CadaclysmBlacksmithSvgOptions
    ) -> bool;

    fn cadaclysm_blacksmith_named(solid: *const Solid, name: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_name(solid: *const Solid) -> *const c_char;
    fn cadaclysm_blacksmith_with_material(solid: *const Solid, material: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_material(solid: *const Solid) -> *const c_char;
    fn cadaclysm_blacksmith_styled(solid: *const Solid, location: *const c_char, identification: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_solid_style_location(solid: *const Solid) -> *const c_char;
    fn cadaclysm_blacksmith_solid_style_identification(solid: *const Solid) -> *const c_char;
    fn cadaclysm_blacksmith_assembly_new(name: *const c_char) -> *mut Assembly;
    fn cadaclysm_blacksmith_assembly_free(assembly: *mut Assembly);
    fn cadaclysm_blacksmith_assembly_name(assembly: *const Assembly) -> *const c_char;
    fn cadaclysm_blacksmith_assembly_place_solid(
        assembly: *mut Assembly,
        solid: *const Solid,
        frame: *const f64,
        name: *const c_char
    ) -> *mut c_char;
    fn cadaclysm_blacksmith_assembly_place_assembly(
        assembly: *mut Assembly,
        placed: *const Assembly,
        frame: *const f64,
        name: *const c_char
    ) -> *mut c_char;
    fn cadaclysm_blacksmith_assembly_step(assembly: *const Assembly, schema: *const c_char, unit: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_assembly_link(
        assembly: *mut Assembly,
        name: *const c_char,
        placements: *const *const c_char,
        placement_count: usize
    ) -> bool;
    fn cadaclysm_blacksmith_assembly_joint(assembly: *mut Assembly, name: *const c_char, start: *const c_char, end: *const c_char) -> bool;
    // Blacksmith pairs: a joint's pair, a named mechanism state, and an assembly's base link.
    fn cadaclysm_blacksmith_assembly_pair(
        assembly: *mut Assembly,
        joint: *const c_char,
        kind: *const c_char,
        frame: *const f64,
        end_frame: *const f64,
        lower: *const f64,
        upper: *const f64,
        has_lower: *const bool,
        has_upper: *const bool,
        freedom_count: usize,
        pitch: f64
    ) -> bool;
    fn cadaclysm_blacksmith_assembly_pair_with(
        assembly: *mut Assembly,
        joint: *const c_char,
        kind: *const c_char,
        frame: *const f64,
        end_frame: *const f64,
        lower: *const f64,
        upper: *const f64,
        has_lower: *const bool,
        has_upper: *const bool,
        freedom_count: usize,
        params: *const f64,
        param_count: usize
    ) -> bool;
    fn cadaclysm_blacksmith_assembly_state(
        assembly: *mut Assembly,
        name: *const c_char,
        joints: *const *const c_char,
        counts: *const u32,
        values: *const f64,
        row_count: usize
    ) -> bool;
    fn cadaclysm_blacksmith_assembly_posed(
        assembly: *const Assembly,
        joints: *const *const c_char,
        counts: *const u32,
        values: *const f64,
        row_count: usize,
        state: *const c_char,
        ground: *const c_char
    ) -> *mut Assembly;
    fn cadaclysm_blacksmith_assembly_part_count(assembly: *const Assembly) -> u32;
    fn cadaclysm_blacksmith_assembly_part_path(assembly: *const Assembly, i: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_assembly_mass_properties(assembly: *const Assembly, density: f64, densities_json: *const c_char, accuracy: f64) -> *mut c_char;
    fn cadaclysm_blacksmith_assembly_set_property(assembly: *const Assembly, key: *const c_char, value_json: *const c_char) -> bool;
    fn cadaclysm_blacksmith_assembly_properties(assembly: *const Assembly) -> *mut c_char;
    fn cadaclysm_blacksmith_assembly_bom(assembly: *const Assembly, mode: *const c_char, group_by: *const c_char, columns_json: *const c_char, csv: bool) -> *mut c_char;
    fn cadaclysm_blacksmith_assembly_swept_clash(
        assembly: *const Assembly,
        joints: *const *const c_char,
        counts: *const u32,
        joint_count: usize,
        values: *const f64,
        key_count: u32,
        ground: *const c_char,
        tolerance: f64,
        clearance: f64,
        resolution: f64,
        max_steps: u32,
        allowed: *const u32,
        allowed_count: u32,
        joined: bool
    ) -> *mut SweptClashes;
    fn cadaclysm_blacksmith_assembly_sequence(
        assembly: *mut Assembly,
        name: *const c_char,
        states: *const *const c_char,
        ts: *const f64,
        interpolations: *const *const c_char,
        count: usize,
        seconds: bool
    ) -> bool;
    fn cadaclysm_blacksmith_assembly_base(assembly: *mut Assembly, link: *const c_char) -> bool;
    fn cadaclysm_blacksmith_assembly_expand(assembly: *mut Assembly, placement: *const c_char) -> i32;
    fn cadaclysm_blacksmith_assembly_rescale(assembly: *mut Assembly, factor: f64) -> bool;
    fn cadaclysm_blacksmith_pair_freedom_count(kind: *const c_char) -> u32;
    fn cadaclysm_blacksmith_assembly_explode_step(
        assembly: *mut Assembly,
        explode: *const c_char,
        components: *const *const c_char,
        count: usize,
        kind: u32,
        direction3: *const f64,
        pivot3: *const f64,
        amount: f64
    ) -> i32;
    fn cadaclysm_blacksmith_assembly_explode_step_count(assembly: *const Assembly, explode: *const c_char) -> u32;
    fn cadaclysm_blacksmith_assembly_exploded_placements(assembly: *const Assembly, explode: *const c_char, t: f64, out: *mut f64, out_len: usize) -> bool;
    fn cadaclysm_blacksmith_assembly_explode_trail(assembly: *const Assembly, explode: *const c_char, part: u32, out: *mut f64, out_len: usize) -> usize;
    fn cadaclysm_blacksmith_assembly_explode_animation(assembly: *const Assembly, explode: *const c_char, seconds_per_step: f64) -> *mut Animation;
    fn cadaclysm_blacksmith_infer_joints(
        a: *const Solid,
        frame_a12: *const f64,
        pick_a: i32,
        pick_a_edge: bool,
        b: *const Solid,
        frame_b12: *const f64,
        pick_b: i32,
        pick_b_edge: bool,
        tolerance: f64
    ) -> *mut JointCandidates;
    fn cadaclysm_blacksmith_joint_candidates_count(l: *const JointCandidates) -> u32;
    fn cadaclysm_blacksmith_joint_candidate(l: *const JointCandidates, i: u32, out: *mut CadaclysmBlacksmithJointCandidate) -> bool;
    fn cadaclysm_blacksmith_joint_candidate_kind(l: *const JointCandidates, i: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_joint_candidate_reason(l: *const JointCandidates, i: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_joint_candidates_free(l: *mut JointCandidates);

    fn cadaclysm_blacksmith_solid_bounds_box(solid: *const Solid, tolerance: f64, out: *mut BoxShape) -> bool;
    fn cadaclysm_blacksmith_box_moved(box_: *const BoxShape, frame: *const f64, out: *mut BoxShape) -> bool;
    fn cadaclysm_blacksmith_box_overlaps(a: *const BoxShape, b: *const BoxShape) -> bool;
    fn cadaclysm_blacksmith_boxes_apart(a: *const BoxShape, frame_a: *const f64, b: *const BoxShape, frame_b: *const f64, apart: *mut bool) -> bool;
    fn cadaclysm_blacksmith_collider_new(
        solids: *const *const Solid,
        count: u32,
        tolerance: f64,
        groups: *const u32,
        allowed: *const u32,
        allowed_count: u32
    ) -> *mut Collider;
    fn cadaclysm_blacksmith_collider_free(collider: *mut Collider);
    fn cadaclysm_blacksmith_collider_group_count(collider: *const Collider) -> u32;
    fn cadaclysm_blacksmith_collider_stats(collider: *const Collider, out: *mut CadaclysmBlacksmithColliderStats) -> bool;
    fn cadaclysm_blacksmith_collider_check(
        collider: *mut Collider,
        frames: *const f64,
        frame_count: u32,
        share_k: u32,
        share_n: u32
    ) -> *mut Collisions;
    fn cadaclysm_blacksmith_collisions_free(collisions: *mut Collisions);
    fn cadaclysm_blacksmith_collisions_count(collisions: *const Collisions) -> u32;
    fn cadaclysm_blacksmith_collisions_hit(collisions: *const Collisions, i: u32, out: *mut CadaclysmBlacksmithCollisionHit) -> bool;
    fn cadaclysm_blacksmith_collisions_solid(collisions: *const Collisions, i: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_collider_clash(
        collider: *mut Collider,
        frames: *const f64,
        frame_count: u32,
        clearance: f64,
        share_k: u32,
        share_n: u32
    ) -> *mut Clashes;
    fn cadaclysm_blacksmith_clash(
        a: *const *const Solid,
        a_count: u32,
        b: *const *const Solid,
        b_count: u32,
        tolerance: f64,
        clearance: f64,
        allowed: *const u32,
        allowed_count: u32
    ) -> *mut Clashes;
    fn cadaclysm_blacksmith_clashes_free(clashes: *mut Clashes);
    fn cadaclysm_blacksmith_clashes_count(clashes: *const Clashes) -> u32;
    fn cadaclysm_blacksmith_clashes_at(clashes: *const Clashes, i: u32, out: *mut CadaclysmBlacksmithClash) -> bool;
    fn cadaclysm_blacksmith_clashes_solid(clashes: *const Clashes, i: u32) -> *mut Solid;
    fn cadaclysm_blacksmith_clashes_intersect(clashes: *const Clashes, i: u32) -> *mut Intersection;
    fn cadaclysm_blacksmith_collider_swept_clash(
        collider: *mut Collider,
        poses: *const f64,
        pose_count: u32,
        frame_count: u32,
        clearance: f64,
        resolution: f64,
        max_steps: u32,
        share_k: u32,
        share_n: u32
    ) -> *mut SweptClashes;
    fn cadaclysm_blacksmith_swept_clash(
        a: *const *const Solid,
        a_count: u32,
        poses_a: *const f64,
        b: *const *const Solid,
        b_count: u32,
        poses_b: *const f64,
        pose_count: u32,
        tolerance: f64,
        clearance: f64,
        resolution: f64,
        max_steps: u32,
        allowed: *const u32,
        allowed_count: u32
    ) -> *mut SweptClashes;
    fn cadaclysm_blacksmith_swept_clashes_free(swept: *mut SweptClashes);
    fn cadaclysm_blacksmith_swept_clashes_count(swept: *const SweptClashes) -> u32;
    fn cadaclysm_blacksmith_swept_clashes_at(swept: *const SweptClashes, i: u32, out: *mut CadaclysmBlacksmithSweptClash) -> bool;
    fn cadaclysm_blacksmith_swept_clashes_interval(swept: *const SweptClashes, i: u32, k: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_swept_clashes_firsts(swept: *const SweptClashes) -> *mut Clashes;

    fn cadaclysm_blacksmith_thickness_gauge_new(solids: *const *const Solid, count: u32, tolerance: f64) -> *mut ThicknessGauge;
    fn cadaclysm_blacksmith_thickness_gauge_free(gauge: *mut ThicknessGauge);
    fn cadaclysm_blacksmith_thickness_gauge_body_count(gauge: *const ThicknessGauge) -> u32;
    fn cadaclysm_blacksmith_thickness_gauge_tolerance(gauge: *const ThicknessGauge) -> f64;
    fn cadaclysm_blacksmith_thickness_gauge_mesh(gauge: *const ThicknessGauge, body: u32, out: *mut CadaclysmBlacksmithThicknessMesh) -> bool;
    fn cadaclysm_blacksmith_thickness_gauge_measure(gauge: *const ThicknessGauge, maximum: f64, sharp_angle: f64) -> *mut Thicknesses;
    fn cadaclysm_blacksmith_thickness_gauge_at(
        gauge: *const ThicknessGauge,
        body: u32,
        face: u32,
        point: *const f64,
        maximum: f64,
        sharp_angle: f64
    ) -> *mut Thicknesses;
    fn cadaclysm_blacksmith_thickness_gauge_face(
        gauge: *const ThicknessGauge,
        body: u32,
        face: u32,
        at: *const f64,
        maximum: f64,
        out: *mut CadaclysmBlacksmithFaceThickness
    ) -> bool;
    fn cadaclysm_blacksmith_thicknesses_free(list: *mut Thicknesses);
    fn cadaclysm_blacksmith_thicknesses_count(list: *const Thicknesses) -> u32;
    fn cadaclysm_blacksmith_thicknesses_at(list: *const Thicknesses, i: u32, out: *mut CadaclysmBlacksmithThickness) -> bool;
    fn cadaclysm_blacksmith_mesh_thickness(
        positions: *const f64,
        vertex_counts: *const u32,
        indices: *const u32,
        triangle_counts: *const u32,
        mesh_count: u32,
        maximum: f64,
        sharp_angle: f64
    ) -> *mut MeshThicknesses;
    fn cadaclysm_blacksmith_mesh_thicknesses_free(list: *mut MeshThicknesses);
    fn cadaclysm_blacksmith_mesh_thicknesses_count(list: *const MeshThicknesses) -> u32;
    fn cadaclysm_blacksmith_mesh_thicknesses_at(list: *const MeshThicknesses, i: u32, out: *mut CadaclysmBlacksmithMeshThickness) -> bool;

    fn cadaclysm_blacksmith_subd_cuboid(sx: f64, sy: f64, sz: f64, nx: u32, ny: u32, nz: u32) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_cylinder(radius: f64, height: f64, sides: u32, rings: u32, creased_rims: bool) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_sphere(radius: f64, segments: u32) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_torus(major: f64, minor: f64, around: u32, tube: u32) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_from_parts(
        positions: *const f64,
        vertex_count: u32,
        face_sizes: *const u32,
        face_count: u32,
        face_indices: *const u32,
        index_count: u32,
        creases: *const u32,
        crease_count: u32,
        pins: *const u32,
        pin_count: u32,
        symmetry_axis: i32,
        symmetry_tolerance: f64
    ) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_parts(subd: *const Subd, out: *mut CadaclysmBlacksmithSubdParts) -> bool;
    fn cadaclysm_blacksmith_subd_free(subd: *mut Subd);
    fn cadaclysm_blacksmith_subd_transform(subd: *const Subd, kind: u32, ids: *const u32, id_count: u32, matrix: *const f64) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_set_crease(subd: *const Subd, edges: *const u32, edge_count: u32, on: bool) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_set_pin(subd: *const Subd, vertices: *const u32, vertex_count: u32, on: bool) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_extrude(subd: *const Subd, faces: *const u32, face_count: u32, distance: f64) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_inset(subd: *const Subd, faces: *const u32, face_count: u32, amount: f64, individual: bool) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_subdivide(subd: *const Subd, faces: *const u32, face_count: u32) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_insert_loop(subd: *const Subd, a: u32, b: u32, at: f64) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_mirror_on(subd: *const Subd, axis: u32) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_mirror_off(subd: *const Subd) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_full(subd: *const Subd) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_edge_loop(subd: *const Subd, a: u32, b: u32) -> *mut Subd;
    fn cadaclysm_blacksmith_subd_smooth_mesh(subd: *const Subd, levels: u32, out: *mut CadaclysmBlacksmithSubdMesh) -> bool;
    fn cadaclysm_blacksmith_subd_pick(subd: *const Subd, point: *const f64, kind: u32, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_subd_to_solid(
        subd: *const Subd,
        tolerance: f64,
        g1_angle: f64,
        max_levels: u32,
        report: *mut CadaclysmBlacksmithSubdReport
    ) -> *mut Solid;
    fn cadaclysm_blacksmith_subd_to_solid_with(
        subd: *const Subd,
        tolerance: f64,
        g1_angle: f64,
        max_levels: u32,
        pack: bool,
        report: *mut CadaclysmBlacksmithSubdReport,
        packing: *mut CadaclysmBlacksmithSubdPacking
    ) -> *mut Solid;

    fn cadaclysm_blacksmith_sketch_new() -> *mut Sketch;
    fn cadaclysm_blacksmith_sketch_free(s: *mut Sketch);
    fn cadaclysm_blacksmith_sketch_from_profile(profile: *const Profile, infer: bool, tolerance: f64) -> *mut Sketch;
    fn cadaclysm_blacksmith_sketch_add_point(s: *mut Sketch, x: f64, y: f64) -> u32;
    fn cadaclysm_blacksmith_sketch_add_line(s: *mut Sketch, a: u32, b: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_add_circle(s: *mut Sketch, centre: u32, r: f64) -> u32;
    fn cadaclysm_blacksmith_sketch_add_arc(s: *mut Sketch, centre: u32, start: u32, end: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_add_bezier(s: *mut Sketch, start: u32, c1x: f64, c1y: f64, c2x: f64, c2y: f64, x: f64, y: f64) -> u32;
    fn cadaclysm_blacksmith_sketch_add_conic(s: *mut Sketch, start: u32, cx: f64, cy: f64, x: f64, y: f64, weight: f64) -> u32;
    fn cadaclysm_blacksmith_sketch_add_nurbs(s: *mut Sketch, start: u32, degree: u32, xy: *const f64, count: usize, weights: *const f64, knots: *const f64, knot_count: usize) -> u32;
    fn cadaclysm_blacksmith_sketch_add_rect_at(s: *mut Sketch, x0: f64, y0: f64, x1: f64, y1: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_circle_at(s: *mut Sketch, cx: f64, cy: f64, r: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_arc_at(s: *mut Sketch, cx: f64, cy: f64, sx: f64, sy: f64, ex: f64, ey: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_polygon_at(s: *mut Sketch, cx: f64, cy: f64, vx: f64, vy: f64, sides: u32, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_chamfer(s: *mut Sketch, a: u32, b: u32, da: f64, db: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_chamfer_angle(s: *mut Sketch, a: u32, b: u32, da: f64, angle: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_fillet(s: *mut Sketch, a: u32, b: u32, radius: f64, radius_expr: *const c_char, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_pattern_rectangular(s: *mut Sketch, ids: *const u32, n: usize, d1x: f64, d1y: f64, n1: u32, d2x: f64, d2y: f64, n2: u32, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_pattern_circular(s: *mut Sketch, ids: *const u32, n: usize, centre: u32, count: u32, step: f64, out_count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_mirror(s: *mut Sketch, ids: *const u32, n: usize, line: u32, out_count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_ellipse(s: *mut Sketch, centre: u32, major: u32, minor: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_add_elliptical_arc(s: *mut Sketch, centre: u32, major: u32, minor: u32, start: u32, end: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_add_fitted_spline(s: *mut Sketch, points: *const u32, n: usize, start_handle: u32, end_handle: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_add_text(s: *mut Sketch, anchor: u32, top: u32, text: *const c_char, font: *const c_char) -> u32;
    fn cadaclysm_blacksmith_sketch_add_ellipse_at(s: *mut Sketch, cx: f64, cy: f64, mx: f64, my: f64, minor: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_elliptical_arc_at(s: *mut Sketch, cx: f64, cy: f64, mx: f64, my: f64, minor: f64, sx: f64, sy: f64, ex: f64, ey: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_fitted_spline_at(s: *mut Sketch, xy: *const f64, n: usize, shx: f64, shy: f64, ehx: f64, ehy: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_text_at(s: *mut Sketch, x: f64, y: f64, size: f64, angle: f64, text: *const c_char, font: *const c_char, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_equation_curve_at(s: *mut Sketch, x: *const c_char, y: *const c_char, var: *const c_char, t0: f64, t1: f64, params_json: *const c_char, tolerance: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_spline_handles(s: *mut Sketch, id: u32, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_text(s: *const Sketch, id: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_sketch_text_font(s: *const Sketch, id: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_sketch_set_text(s: *mut Sketch, id: u32, text: *const c_char) -> bool;
    fn cadaclysm_blacksmith_sketch_add_slot_at(s: *mut Sketch, ax: f64, ay: f64, bx: f64, by: f64, width: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_slot_centre_at(s: *mut Sketch, cx: f64, cy: f64, ex: f64, ey: f64, width: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_slot_overall_at(s: *mut Sketch, ax: f64, ay: f64, bx: f64, by: f64, width: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_arc_slot_at(s: *mut Sketch, cx: f64, cy: f64, sx: f64, sy: f64, ex: f64, ey: f64, width: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_arc_slot_through_at(s: *mut Sketch, sx: f64, sy: f64, mx: f64, my: f64, ex: f64, ey: f64, width: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_circle_two_tangents(s: *mut Sketch, a: u32, b: u32, r: f64, hx: f64, hy: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_circle_three_tangents(s: *mut Sketch, a: u32, b: u32, c: u32, hx: f64, hy: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_split(s: *mut Sketch, curve: u32, x: f64, y: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_break(s: *mut Sketch, curve: u32, x: f64, y: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_trim(s: *mut Sketch, curve: u32, x: f64, y: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_extend(s: *mut Sketch, curve: u32, end: u32, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_offset(s: *mut Sketch, curves: *const u32, n: usize, distance: f64, two_sided: bool, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_auto_constrain(s: *mut Sketch, tolerance: f64, dimensions: bool, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_kind(s: *const Sketch, id: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_entities(s: *mut Sketch, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_point(s: *const Sketch, id: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_sketch_set_point(s: *mut Sketch, id: u32, x: f64, y: f64) -> bool;
    fn cadaclysm_blacksmith_sketch_radius(s: *const Sketch, id: u32) -> f64;
    fn cadaclysm_blacksmith_sketch_set_radius(s: *mut Sketch, id: u32, r: f64) -> bool;
    fn cadaclysm_blacksmith_sketch_centre(s: *const Sketch, id: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_ends(s: *mut Sketch, id: u32, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_set_construction(s: *mut Sketch, id: u32, on: bool) -> bool;
    fn cadaclysm_blacksmith_sketch_is_construction(s: *const Sketch, id: u32) -> bool;
    fn cadaclysm_blacksmith_sketch_is_reference(s: *const Sketch, id: u32) -> bool;
    fn cadaclysm_blacksmith_sketch_remove_entity(s: *mut Sketch, id: u32, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_reference(s: *mut Sketch, other: *const Sketch, entity: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_update_reference(s: *mut Sketch, id: u32, other: *const Sketch, report: *mut f64) -> bool;
    fn cadaclysm_blacksmith_sketch_project_edges(s: *mut Sketch, solid: *const Solid, edges: *const u32, n: usize, frame: *const f64, construction: bool, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_project_faces(s: *mut Sketch, solid: *const Solid, faces: *const u32, n: usize, frame: *const f64, construction: bool, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_intersect_plane(s: *mut Sketch, solid: *const Solid, frame: *const f64, construction: bool, tolerance: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_reference_face(s: *mut Sketch, solid: *const Solid, face: u32, frame: *const f64) -> u32;
    fn cadaclysm_blacksmith_sketch_project_silhouette(s: *mut Sketch, solid: *const Solid, faces: *const u32, n: usize, frame: *const f64, construction: bool, tolerance: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_pierce_edges(s: *mut Sketch, solid: *const Solid, edges: *const u32, n: usize, frame: *const f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_add_parabola(s: *mut Sketch, vertex: u32, focus: u32, start: u32, end: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_add_text_box(s: *mut Sketch, corner: u32, opposite: u32, text: *const c_char, font: *const c_char, height: f64, halign: u32, valign: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_add_text_path(s: *mut Sketch, curve: u32, text: *const c_char, font: *const c_char, height: f64, fit: bool) -> u32;
    fn cadaclysm_blacksmith_sketch_add_image(s: *mut Sketch, origin: u32, along: u32, rgba: *const u8, width: u32, height: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_image_size(s: *const Sketch, id: u32, out: *mut u32) -> bool;
    fn cadaclysm_blacksmith_sketch_image_rgba(s: *const Sketch, id: u32, len: *mut usize) -> *mut u8;
    fn cadaclysm_blacksmith_sketch_image_corners(s: *const Sketch, id: u32, frame: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_sketch_define_block(s: *mut Sketch, name: *const c_char, entities: *const u32, n: usize, base: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_insert_block(s: *mut Sketch, block: u32, x: f64, y: f64, angle: f64, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_blocks(s: *mut Sketch, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_block_name(s: *const Sketch, block: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_sketch_block_definition(s: *mut Sketch, block: u32, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_block_instance_count(s: *const Sketch, block: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_block_instance(s: *mut Sketch, block: u32, index: u32, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_constrain(s: *mut Sketch, kind: u32, refs: *const u32, ref_count: usize, value: f64, driving: bool, sense: u32, end: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_constraints(s: *mut Sketch, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_constraint_kind(s: *const Sketch, id: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_constraint_refs(s: *mut Sketch, id: u32, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_constraint_value(s: *const Sketch, id: u32) -> f64;
    fn cadaclysm_blacksmith_sketch_constraint_driving(s: *const Sketch, id: u32) -> bool;
    fn cadaclysm_blacksmith_sketch_constraint_sense(s: *const Sketch, id: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_constraint_end(s: *const Sketch, id: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_is_joint_tangent(s: *const Sketch, id: u32) -> bool;
    fn cadaclysm_blacksmith_sketch_remove(s: *mut Sketch, id: u32) -> bool;
    fn cadaclysm_blacksmith_sketch_set_value(s: *mut Sketch, id: u32, value: f64, report: *mut f64) -> bool;
    fn cadaclysm_blacksmith_sketch_set_driving(s: *mut Sketch, id: u32, driving: bool, report: *mut f64) -> bool;
    fn cadaclysm_blacksmith_sketch_measure(s: *const Sketch, id: u32) -> f64;
    fn cadaclysm_blacksmith_sketch_solve(s: *mut Sketch, report: *mut f64) -> bool;
    fn cadaclysm_blacksmith_sketch_drag(s: *mut Sketch, points: *const u32, xy: *const f64, count: usize, report: *mut f64) -> bool;
    fn cadaclysm_blacksmith_sketch_report_ids(s: *const Sketch, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_diagnose(s: *mut Sketch, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_sketch_dof_list(s: *mut Sketch, which: u32, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_dof_part(s: *const Sketch, part: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_sketch_dof_part_list(s: *mut Sketch, part: u32, which: u32, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_profiles(s: *const Sketch, tolerance: f64) -> *mut ProfileList;
    fn cadaclysm_blacksmith_sketch_open_chains(s: *const Sketch, tolerance: f64) -> *mut ProfileList;
    fn cadaclysm_blacksmith_sketch_set_dimension_name(s: *mut Sketch, id: u32, name: *const c_char) -> bool;
    fn cadaclysm_blacksmith_sketch_dimension_name(s: *const Sketch, id: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_sketch_set_expression(s: *mut Sketch, id: u32, text: *const c_char, report: *mut f64) -> bool;
    fn cadaclysm_blacksmith_sketch_expression(s: *const Sketch, id: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_sketch_param_set(s: *mut Sketch, name: *const c_char, value: f64, expression: *const c_char, report: *mut f64) -> bool;
    fn cadaclysm_blacksmith_sketch_param_remove(s: *mut Sketch, name: *const c_char) -> bool;
    fn cadaclysm_blacksmith_sketch_params(s: *const Sketch) -> *mut c_char;
    fn cadaclysm_blacksmith_sketch_rename(s: *mut Sketch, from: *const c_char, to: *const c_char) -> bool;
    fn cadaclysm_blacksmith_sketch_to_json(s: *const Sketch) -> *mut c_char;
    fn cadaclysm_blacksmith_sketch_from_json(text: *const c_char) -> *mut Sketch;
    fn cadaclysm_blacksmith_sketch_add_polygon_at_expr(s: *mut Sketch, cx: f64, cy: f64, vx: f64, vy: f64, sides: u32, sides_expr: *const c_char, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_pattern_rectangular_expr(s: *mut Sketch, ids: *const u32, n: usize, d1x: f64, d1y: f64, n1: u32, n1_expr: *const c_char, d2x: f64, d2y: f64, n2: u32, n2_expr: *const c_char, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_pattern_circular_expr(s: *mut Sketch, ids: *const u32, n: usize, centre: u32, count: u32, count_expr: *const c_char, step: f64, step_expr: *const c_char, out_count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_features(s: *mut Sketch, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_feature_kind(s: *const Sketch, feature: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_feature_ids(s: *mut Sketch, feature: u32, count: *mut usize) -> *const u32;
    fn cadaclysm_blacksmith_sketch_count(s: *const Sketch, feature: u32, which: u32) -> u32;
    fn cadaclysm_blacksmith_sketch_count_expression(s: *const Sketch, feature: u32, which: u32) -> *mut c_char;
    fn cadaclysm_blacksmith_sketch_set_count(s: *mut Sketch, feature: u32, which: u32, value: u32, expression: *const c_char, report: *mut f64) -> bool;

    fn cadaclysm_blacksmith_tool_flat(number: u32, diameter: f64, flute_length: f64, feed: f64, plunge: f64, rpm: f64) -> *mut Tool;
    fn cadaclysm_blacksmith_tool_ball(number: u32, diameter: f64, flute_length: f64, feed: f64, plunge: f64, rpm: f64) -> *mut Tool;
    fn cadaclysm_blacksmith_tool_drill(number: u32, diameter: f64, flute_length: f64, feed: f64, rpm: f64) -> *mut Tool;
    fn cadaclysm_blacksmith_tool_vbit(number: u32, diameter: f64, angle: f64, flute_length: f64, feed: f64, plunge: f64, rpm: f64) -> *mut Tool;
    fn cadaclysm_blacksmith_tool_with_ramp_angle(t: *const Tool, angle: f64) -> *mut Tool;
    fn cadaclysm_blacksmith_tool_free(t: *mut Tool);

    fn cadaclysm_blacksmith_stock_box(min_x: f64, min_y: f64, min_z: f64, max_x: f64, max_y: f64, max_z: f64) -> *mut Stock;
    fn cadaclysm_blacksmith_stock_around(solid: *const Solid, margin: f64) -> *mut Stock;
    fn cadaclysm_blacksmith_stock_free(s: *mut Stock);

    fn cadaclysm_blacksmith_job_new(stock: *const Stock, safe_z: f64) -> *mut Job;
    fn cadaclysm_blacksmith_job_set_clearance(j: *mut Job, clearance: f64) -> bool;
    fn cadaclysm_blacksmith_job_set_tolerance(j: *mut Job, tolerance: f64) -> bool;
    fn cadaclysm_blacksmith_job_set_spindle_dwell(j: *mut Job, seconds: f64) -> bool;
    fn cadaclysm_blacksmith_job_set_name(j: *mut Job, name: *const c_char) -> bool;
    fn cadaclysm_blacksmith_job_set_resolution(j: *mut Job, resolution: f64) -> bool;
    fn cadaclysm_blacksmith_job_face(j: *mut Job, t: *const Tool, z: f64, stepover: f64, stepdown: f64) -> bool;
    fn cadaclysm_blacksmith_job_contour(
        j: *mut Job,
        t: *const Tool,
        p: *const Profile,
        top: f64,
        bottom: f64,
        side: u32,
        stepdown: f64,
        climb: bool,
        open: bool
    ) -> bool;
    fn cadaclysm_blacksmith_job_chamfer(
        j: *mut Job,
        t: *const Tool,
        p: *const Profile,
        top: f64,
        width: f64,
        tip_offset: f64,
        side: u32,
        stepdown: f64,
        climb: bool,
        open: bool
    ) -> bool;
    fn cadaclysm_blacksmith_job_pocket(j: *mut Job, t: *const Tool, p: *const Profile, top: f64, bottom: f64, stepover: f64, stepdown: f64) -> bool;
    fn cadaclysm_blacksmith_job_drill(j: *mut Job, t: *const Tool, xy: *const f64, count: usize, top: f64, bottom: f64, peck: f64) -> bool;
    fn cadaclysm_blacksmith_job_gcode(j: *const Job) -> *mut Programs;
    fn cadaclysm_blacksmith_job_camotics(j: *const Job, stem: *const c_char) -> *mut Programs;
    fn cadaclysm_blacksmith_job_free(j: *mut Job);

    fn cadaclysm_blacksmith_programs_count(l: *const Programs) -> u32;
    fn cadaclysm_blacksmith_programs_tool(l: *const Programs, i: u32) -> u32;
    fn cadaclysm_blacksmith_programs_name(l: *const Programs, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_programs_text(l: *const Programs, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_programs_free(l: *mut Programs);

    fn cadaclysm_blacksmith_job_machine(
        j: *mut Job,
        part: *const Solid,
        end_mill: *const Tool,
        drills: *const *const Tool,
        drill_count: usize,
        stepover: f64,
        stepdown: f64,
        skin: f64,
        peck: f64
    ) -> *mut Report;
    fn cadaclysm_blacksmith_job_machine_with(
        j: *mut Job,
        part: *const Solid,
        end_mills: *const *const Tool,
        end_mill_count: usize,
        drills: *const *const Tool,
        drill_count: usize,
        stepover: f64,
        stepdown: f64,
        skin: f64,
        peck: f64
    ) -> *mut Report;
    fn cadaclysm_blacksmith_job_machine_relieved(
        j: *mut Job,
        part: *const Solid,
        end_mills: *const *const Tool,
        end_mill_count: usize,
        drills: *const *const Tool,
        drill_count: usize,
        stepover: f64,
        stepdown: f64,
        skin: f64,
        peck: f64,
        corner_relief: bool
    ) -> *mut Report;
    fn cadaclysm_blacksmith_report_top(r: *const Report, i: u32) -> f64;
    fn cadaclysm_blacksmith_report_bottom(r: *const Report, i: u32) -> f64;
    fn cadaclysm_blacksmith_report_count(r: *const Report) -> u32;
    fn cadaclysm_blacksmith_report_kind(r: *const Report, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_report_at(r: *const Report, i: u32, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_report_size(r: *const Report, i: u32) -> f64;
    fn cadaclysm_blacksmith_report_reason(r: *const Report, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_report_region(r: *const Report, i: u32) -> *mut ProfileList;
    fn cadaclysm_blacksmith_report_text(r: *const Report) -> *const c_char;
    fn cadaclysm_blacksmith_report_free(r: *mut Report);

    fn cadaclysm_blacksmith_job_operations(j: *const Job) -> *mut Operations;
    fn cadaclysm_blacksmith_operations_count(l: *const Operations) -> u32;
    fn cadaclysm_blacksmith_operations_kind(l: *const Operations, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_operations_tool(l: *const Operations, i: u32) -> u32;
    fn cadaclysm_blacksmith_operations_param_count(l: *const Operations, i: u32) -> u32;
    fn cadaclysm_blacksmith_operations_param_name(l: *const Operations, i: u32, k: u32) -> *const c_char;
    fn cadaclysm_blacksmith_operations_param_value(l: *const Operations, i: u32, k: u32) -> f64;
    fn cadaclysm_blacksmith_operations_free(l: *mut Operations);

    fn cadaclysm_blacksmith_cutting_table_new(starter: bool) -> *mut CuttingTable;
    fn cadaclysm_blacksmith_cutting_table_set(t: *mut CuttingTable, material: *const c_char, tool_material: *const c_char, surface_speed: f64, chip_load: f64) -> bool;
    fn cadaclysm_blacksmith_cutting_table_rpm(t: *const CuttingTable, material: *const c_char, tool_material: *const c_char, diameter: f64, max_rpm: f64) -> f64;
    fn cadaclysm_blacksmith_cutting_table_feed(
        t: *const CuttingTable,
        material: *const c_char,
        tool_material: *const c_char,
        diameter: f64,
        flutes: u32,
        max_rpm: f64,
        max_feed: f64
    ) -> f64;
    fn cadaclysm_blacksmith_cutting_table_tool(
        t: *const CuttingTable,
        tool: *const Tool,
        material: *const c_char,
        tool_material: *const c_char,
        flutes: u32,
        max_rpm: f64,
        max_feed: f64
    ) -> *mut Tool;
    fn cadaclysm_blacksmith_cutting_table_free(t: *mut CuttingTable);
    fn cadaclysm_blacksmith_job_machining_time(j: *const Job, rapid_rate: f64, max_feed: f64, max_rpm: f64, tool_change: f64, acceleration: f64) -> *mut MachiningTime;
    fn cadaclysm_blacksmith_machining_time_count(l: *const MachiningTime) -> u32;
    fn cadaclysm_blacksmith_machining_time_kind(l: *const MachiningTime, i: u32) -> *const c_char;
    fn cadaclysm_blacksmith_machining_time_tool(l: *const MachiningTime, i: u32) -> u32;
    fn cadaclysm_blacksmith_machining_time_figure_count(l: *const MachiningTime, i: u32) -> u32;
    fn cadaclysm_blacksmith_machining_time_figure_name(l: *const MachiningTime, i: u32, k: u32) -> *const c_char;
    fn cadaclysm_blacksmith_machining_time_figure_value(l: *const MachiningTime, i: u32, k: u32) -> f64;
    fn cadaclysm_blacksmith_machining_time_total(l: *const MachiningTime) -> f64;
    fn cadaclysm_blacksmith_machining_time_tool_changes(l: *const MachiningTime) -> u32;
    fn cadaclysm_blacksmith_machining_time_sheet(l: *const MachiningTime) -> *const c_char;
    fn cadaclysm_blacksmith_machining_time_free(l: *mut MachiningTime);

    fn cadaclysm_blacksmith_document_new(units: *const c_char) -> *mut Document;
    fn cadaclysm_blacksmith_document_load(text: *const c_char) -> *mut Document;
    fn cadaclysm_blacksmith_document_free(doc: *mut Document);
    fn cadaclysm_blacksmith_document_save(doc: *const Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_apply(doc: *mut Document, op: *const c_char, message: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_undo(doc: *mut Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_redo(doc: *mut Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_params(doc: *const Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_evaluate(doc: *mut Document, cheap_only: bool) -> *mut c_char;
    fn cadaclysm_blacksmith_document_evaluate_with(doc: *mut Document, cheap_only: bool, progress: DocumentProgress, user: *mut c_void) -> *mut c_char;
    fn cadaclysm_blacksmith_document_result_kind(doc: *const Document, id: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_result_solid(doc: *const Document, id: *const c_char) -> *mut Solid;
    fn cadaclysm_blacksmith_document_result_profile(doc: *const Document, id: *const c_char) -> *mut Profile;
    fn cadaclysm_blacksmith_document_result_profile_count(doc: *const Document, id: *const c_char) -> u32;
    fn cadaclysm_blacksmith_document_result_profile_at(doc: *const Document, id: *const c_char, i: u32) -> *mut Profile;
    fn cadaclysm_blacksmith_document_value(doc: *const Document, id: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_table_csv(doc: *const Document, id: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_eval(doc: *const Document, text: *const c_char, params: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_revision(doc: *const Document) -> u64;
    fn cadaclysm_blacksmith_document_set_author(doc: *mut Document, author: *const c_char) -> bool;
    fn cadaclysm_blacksmith_document_save_state(doc: *const Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_provide_blob(doc: *mut Document, hash: *const c_char, text: *const c_char) -> bool;
    fn cadaclysm_blacksmith_document_missing_blobs(doc: *const Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_rollback(doc: *const Document) -> i64;
    fn cadaclysm_blacksmith_document_materials(doc: *const Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_tree(doc: *const Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_nodes(doc: *const Document, ids: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_inputs(doc: *const Document, id: *const c_char, transitive: bool) -> *mut c_char;
    fn cadaclysm_blacksmith_document_readers(doc: *const Document, id: *const c_char, transitive: bool) -> *mut c_char;
    fn cadaclysm_blacksmith_document_probe(doc: *mut Document, op: *const c_char, ids: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_probe_end(doc: *mut Document);
    fn cadaclysm_blacksmith_document_result_bezier_count(doc: *const Document, id: *const c_char) -> u32;
    fn cadaclysm_blacksmith_document_result_beziers(doc: *const Document, id: *const c_char, frame: *const f64, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_document_meta(doc: *const Document, app: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_configurations(doc: *const Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_configuration(doc: *const Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_feature(doc: *mut Document, id: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_owners(doc: *mut Document, id: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_definition(doc: *const Document, id: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_set_definition(doc: *mut Document, id: *const c_char, args: *const c_char, message: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_check_links(doc: *const Document, base_dir: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_update_links(doc: *mut Document, base_dir: *const c_char, name: *const c_char, auto_only: bool, message: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_check_links_from(doc: *const Document, sources: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_update_links_from(doc: *mut Document, sources: *const c_char, name: *const c_char, auto_only: bool, message: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_update_links_deep(doc: *mut Document, base_dir: *const c_char, name: *const c_char, auto_only: bool, deep: bool, message: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_update_links_deep_from(doc: *mut Document, sources: *const c_char, name: *const c_char, auto_only: bool, deep: bool, message: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_errors(doc: *const Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_kinds() -> *mut c_char;
    fn cadaclysm_blacksmith_document_solid_body(solid: *const Solid) -> *mut c_char;
    fn cadaclysm_blacksmith_document_profile_path(profile: *const Profile) -> *mut c_char;
    fn cadaclysm_blacksmith_document_preview(doc: *mut Document, op: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_preview_begin(doc: *mut Document) -> bool;
    fn cadaclysm_blacksmith_document_end_preview(doc: *mut Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_batch_begin(doc: *mut Document, message: *const c_char) -> bool;
    fn cadaclysm_blacksmith_document_batch_end(doc: *mut Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_batch_abort(doc: *mut Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_result_nurbs_curve(doc: *const Document, id: *const c_char) -> *mut NurbsCurve;
    fn cadaclysm_blacksmith_document_result_subd(doc: *const Document, id: *const c_char) -> *mut Subd;
    fn cadaclysm_blacksmith_document_branch_new(doc: *mut Document, name: *const c_char, at: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_branch_switch(doc: *mut Document, name_or_commit_id: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_document_tips(doc: *const Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_branch_rename(doc: *mut Document, old: *const c_char, new_: *const c_char) -> bool;
    fn cadaclysm_blacksmith_document_branch_delete(doc: *mut Document, name: *const c_char) -> bool;
    fn cadaclysm_blacksmith_document_branch_list(doc: *const Document) -> *mut c_char;
    fn cadaclysm_blacksmith_document_log(doc: *const Document, branch: *const c_char) -> *mut c_char;
    fn cadaclysm_bim_document_new(units: *const c_char) -> *mut Document;
    fn cadaclysm_bim_document_load(text: *const c_char) -> *mut Document;
    fn cadaclysm_bim_kinds() -> *mut c_char;
    fn cadaclysm_bim_document_export_ifc(doc: *mut Document, options_json: *const c_char) -> *mut c_char;
    // Hatches as values (2026-12-18).
    fn cadaclysm_blacksmith_hatch_new(profile: *const Profile, pattern: *const c_char, pat: *const c_char, angle: f64, scale: f64, frame: *const f64) -> *mut Hatch;
    fn cadaclysm_blacksmith_hatch_free(hatch: *mut Hatch);
    fn cadaclysm_blacksmith_hatch_segments(hatch: *const Hatch, out: *mut f64) -> u32;
    fn cadaclysm_blacksmith_hatch_curves_3d(hatch: *const Hatch) -> *mut CurveList;
    fn cadaclysm_blacksmith_hatch_explode(hatch: *const Hatch) -> *mut CurveList;
    fn cadaclysm_blacksmith_hatch_transform(hatch: *const Hatch, matrix: *const f64) -> *mut Hatch;
    fn cadaclysm_blacksmith_hatch_area_properties(hatch: *const Hatch, accuracy: f64, out: *mut CadaclysmBlacksmithAreaProperties) -> bool;
    fn cadaclysm_blacksmith_hatch_profile(hatch: *const Hatch) -> *mut Profile;
    fn cadaclysm_blacksmith_hatch_frame(hatch: *const Hatch, out: *mut f64) -> bool;
    fn cadaclysm_blacksmith_hatch_info(hatch: *const Hatch) -> *mut c_char;
    fn cadaclysm_blacksmith_hatch_pattern_pat(hatch: *const Hatch) -> *mut c_char;
    fn cadaclysm_blacksmith_hatch_pat_names(pat: *const c_char) -> *mut c_char;
    fn cadaclysm_blacksmith_hatch_count_3dm(bytes: *const u8, len: usize) -> u32;
    fn cadaclysm_blacksmith_hatch_read_3dm(bytes: *const u8, len: usize, index: u32) -> *mut Hatch;
    fn cadaclysm_blacksmith_page_add_hatch_value(page: *mut Page, hatch: *const Hatch, layer: *const c_char, x: f64, y: f64) -> bool;
    fn cadaclysm_blacksmith_sketch_add_region_hatch(s: *mut Sketch, x: f64, y: f64, pattern: *const c_char, pat: *const c_char, angle: f64, scale: f64) -> u32;
    fn cadaclysm_blacksmith_sketch_add_boundary_hatch(s: *mut Sketch, curves: *const u32, count: usize, pattern: *const c_char, pat: *const c_char, angle: f64, scale: f64) -> u32;
    fn cadaclysm_blacksmith_sketch_hatch_count(s: *const Sketch) -> u32;
    fn cadaclysm_blacksmith_sketch_hatch(s: *const Sketch, index: u32, tolerance: f64) -> *mut Hatch;
    fn cadaclysm_blacksmith_sketch_remove_hatch(s: *mut Sketch, index: u32) -> bool;
}

// ---- loading --------------------------------------------------------------------

/// The libraries that carry the kernel, in the order they are looked for: the single
/// library's flavours that hold it, then the separate library of earlier releases. As
/// `cadaclysm-capi-rt`'s `KERNEL_STEMS`.
pub const LIBRARY_STEMS: &[&str] = &["cadaclysm", "cadaclysm_kernel", "cadaclysm_kernel_reader", "cadaclysm_blacksmith"];

#[cfg(not(target_arch = "wasm32"))]
static LIBRARY: Loader<Api> = Loader::new(
    LIBRARY_STEMS,
    &["CADACLYSM_BLACKSMITH_LIBRARY", "CADACLYSM_LIBRARY"],
    Half { feature: "kernel", what: "kernel", instead: "cadaclysm or cadaclysm_kernel" },
    Api::bind,
    ENTRY_POINTS,
);

/// The kernel library's file names on this platform, in the order they are looked for.
pub fn library_names() -> Vec<String> {
    LIBRARY_STEMS.iter().map(|stem| crate::loader::file_name(stem)).collect()
}

/// The first of [`library_names`]: the full flavour's file name on this platform.
pub fn library_name() -> String {
    library_names().remove(0)
}

/// Where the kernel library would be loaded from, without loading it: the reader's
/// search ([`crate::sys::find_library`]) for [`library_names`], under
/// `CADACLYSM_BLACKSMITH_LIBRARY` (the separate kernel library's variable) and then
/// `CADACLYSM_LIBRARY` (one library of any flavour). `CADACLYSM_LIBRARY` naming the
/// separate reader library, or a directory with none of the kernel's names, is passed
/// over, as it was the reader's alone before the single library.
///
/// A copy the process already holds comes first, ahead of all of these, when the library
/// is loaded ([`load`] without a path): see [`use_loaded`].
#[cfg(not(target_arch = "wasm32"))]
pub fn find_library() -> Result<PathBuf, String> {
    LIBRARY.find()
}

/// Load the kernel library at `path` once. Without a `path`, the copy the process already
/// holds (found by file name, as the View finds it) is bound if there is one, and only
/// otherwise is one loaded from where [`find_library`] finds it.
#[cfg(not(target_arch = "wasm32"))]
pub fn load(path: Option<&Path>) -> Result<&'static Api, String> {
    LIBRARY.load(path)
}

/// Bind the kernel library the process already holds -- an embedded Python's
/// `cadaclysm_blacksmith`, say -- and never load one: an error where none is held, or
/// where this crate already bound another copy.
#[cfg(not(target_arch = "wasm32"))]
pub fn use_loaded() -> Result<&'static Api, String> {
    LIBRARY.use_loaded()
}

/// The path the kernel library was loaded from, or `None` before anything loaded it.
#[cfg(not(target_arch = "wasm32"))]
pub fn loaded_path() -> Option<&'static Path> {
    LIBRARY.loaded_path()
}

/// The bound function table, loading the library on first use.
#[cfg(not(target_arch = "wasm32"))]
pub fn api() -> Result<&'static Api, String> {
    load(None)
}

// In the browser the table is the web package's, bound by `crate::web::load`: there is no
// file to find or load.

/// No file holds the kernel in the browser: the web package does ([`crate::web::load`]).
#[cfg(target_arch = "wasm32")]
pub fn find_library() -> Result<PathBuf, String> {
    Err(format!("{} is not a file in the browser: the kernel comes from the web package (cadaclysm_sdk::web::load)", library_name()))
}

/// The table over the web package once [`crate::web::load`] bound it; a path means nothing
/// in the browser and is refused.
#[cfg(target_arch = "wasm32")]
pub fn load(path: Option<&Path>) -> Result<&'static Api, String> {
    match path {
        Some(path) => Err(format!("{}: no library file can be loaded in the browser; use cadaclysm_sdk::web::load", path.display())),
        None => api(),
    }
}

/// The table over the web package once [`crate::web::load`] bound it.
#[cfg(target_arch = "wasm32")]
pub fn use_loaded() -> Result<&'static Api, String> {
    api()
}

/// Always `None` in the browser: the kernel is the web package, not a file.
#[cfg(target_arch = "wasm32")]
pub fn loaded_path() -> Option<&'static Path> {
    None
}

/// The table over the web package: an error until [`crate::web::load`] (or
/// [`crate::web::bind`]) bound one.
#[cfg(target_arch = "wasm32")]
pub fn api() -> Result<&'static Api, String> {
    crate::web::kernel_api()
}
