/* Copyright Blitter S.r.l. 2026 All Rights Reserved. */
/* cadaclysm - one C ABI over the whole project. Generated; do not edit. */

#ifndef CADACLYSM_H
#define CADACLYSM_H



#include <stdarg.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>

/**
 * Returned where a part has no parent, and by any lookup that found nothing.
 */
#define CADACLYSM_NONE UINT32_MAX

/**
 * The face count above which a convex hull cannot be a Unity `MeshCollider`.
 *
 * Named rather than clamped to -- see [`cadaclysm_node_collision`].
 *
 * Spelled as a literal because cbindgen cannot fold a path expression into the
 * header, and a constant the header refers to but never defines is one a C caller
 * cannot use. The assertion below is what keeps the literal honest.
 */
#define CADACLYSM_UNITY_HULL_LIMIT 255

/**
 * How many coarser levels [`cadaclysm_node_mesh_lod`] can give.
 *
 * A constant of the library rather than a property of a scene, so a caller can
 * size its buffers before opening anything.
 */
#define CADACLYSM_LOD_LEVELS 3

/**
 * The host has no window, and wants an unparented dialog -- see
 * [`CadaclysmWindow`] for what that costs.
 */
#define CADACLYSM_WINDOW_NONE 0

/**
 * An X11 window id.
 */
#define CADACLYSM_WINDOW_X11 1

/**
 * A Wayland `wl_surface`.
 */
#define CADACLYSM_WINDOW_WAYLAND 2

/**
 * A Win32 `HWND`.
 */
#define CADACLYSM_WINDOW_WIN32 3

/**
 * An AppKit window -- passed as its `NSView`, not its `NSWindow`; see
 * [`CadaclysmWindow`].
 */
#define CADACLYSM_WINDOW_APPKIT 4

/**
 * `CadaclysmSvgOptions::background`'s "none" value: no `<rect>` behind the
 * drawing, the page left to whatever the viewer composites it onto. Any other
 * `background` is `0xRRGGBB`, opaque.
 */
#define CADACLYSM_SVG_TRANSPARENT UINT32_MAX

/**
 * A bit of `CadaclysmSvgOptions::flags`: draw each shape's feature edges --
 * the exact curves `cadaclysm_node_edges`'s polylines are flattened from.
 */
#define CADACLYSM_SVG_EDGES 1

/**
 * A bit of `flags`: draw each shape's free curves -- the ones that are not
 * the edge of any face, as `cadaclysm_node_curves` hands out, here exact
 * rather than flattened.
 */
#define CADACLYSM_SVG_CURVES 2

/**
 * A bit of `flags`: draw each shape's isocurves -- the constant-parameter
 * lines across a curved face, as `cadaclysm_node_isocurves` hands out, here
 * exact rather than flattened.
 */
#define CADACLYSM_SVG_ISOCURVES 4

/**
 * A bit of `flags`: write every line as straight segments that stay within
 * `tolerance` of the curve on the page, instead of being fitted back to
 * cubic Béziers -- for a consumer that reads no curves. Combined with the
 * line-set bits above, not a replacement for them -- it changes how a set is
 * drawn, not which set.
 */
#define CADACLYSM_SVG_POLYLINES 8

/**
 * Also draw each body's silhouettes -- the curves where its surfaces turn
 * away from the eye, which no edge of the body lies on, so a sphere gains an
 * outline it otherwise has none of.
 *
 * A line set in its own right: combine it with `EDGES`, `CURVES` or
 * `ISOCURVES` to draw an outline over them, or set it alone for an
 * outline-only drawing. Only naming *nothing* is refused. The silhouettes are
 * solved against the
 * same eye the drawing uses, at the page tolerance converted to the model's
 * units, and land in their own group after that placement's lines.
 *
 * It does change the camera of a *single node's* drawing under perspective,
 * which is the price of that shared eye. Without the flag the node path hands
 * the writer a view and lets it grow its own camera from the lines' Bézier
 * control points; with the flag the camera is pinned from the same box the
 * query measures, which is built from edge samples. Control points of an arc
 * lie outside it by up to about 16%, so `{fov: 45, EDGES}` and
 * `{fov: 45, EDGES|SILHOUETTES}` draw the same edges at slightly different
 * eye distances, and so with slightly different foreshortening. Orthographic
 * drawings are unaffected (the box plays no part in a parallel eye), and the
 * whole-scene path does not move its camera either way.
 *
 * On a scene, each placement's eye is carried into that placement's own frame
 * by the inverse of its transform, and that is exact for **any** invertible
 * placement -- a non-uniform scale, a shear and a mirror included. The one
 * case with no answer is a *singular* placement, one whose transform flattens
 * space: it has no frame to carry an eye into, so it contributes no silhouette
 * group while the rest of the drawing is unaffected.
 */
#define CADACLYSM_SVG_SILHOUETTES 16

/**
 * One of the six directions an axis can land on, for
 * [`CadaclysmConventionSpec`]. Spelled the way the header spells its other
 * constants, for the same reason [`CadaclysmConvention`] is.
 */
typedef enum CadaclysmAxis {
  CADACLYSM_AXIS_X = 0,
  CADACLYSM_AXIS_Y = 1,
  CADACLYSM_AXIS_Z = 2,
  CADACLYSM_AXIS_NEG_X = 3,
  CADACLYSM_AXIS_NEG_Y = 4,
  CADACLYSM_AXIS_NEG_Z = 5,
} CadaclysmAxis;

/**
 * Which way round the target's renderer wants a front-facing triangle wound,
 * **about the outward normal, in the target's own coordinates** -- the
 * cross-product sense, not the on-screen one. In a left-handed world the
 * two disagree: Unity's manual says clockwise, meaning on the screen, and
 * its mirrored view makes that counter-clockwise here; Unreal's manual says
 * the same word and means clockwise here. Read the engine's rule off which
 * way `(b - a) x (c - a)` points on a front face, never off the word.
 */
typedef enum CadaclysmWinding {
  /**
   * OpenGL, Vulkan, WebGPU, Unity -- and what this library produces unchanged.
   */
  CADACLYSM_WINDING_COUNTER_CLOCKWISE = 0,
  /**
   * Unreal.
   */
  CADACLYSM_WINDING_CLOCKWISE = 1,
} CadaclysmWinding;

/**
 * What kind of value an attribute holds.
 */
typedef enum CadaclysmValueKind {
  /**
   * The attribute was not there.
   */
  CadaclysmValueNone = 0,
  CadaclysmValueText = 1,
  CadaclysmValueInteger = 2,
  CadaclysmValueReal = 3,
  CadaclysmValueBoolean = 4,
  /**
   * A list of values. The flat C struct cannot hold the elements, so `text`
   * carries a `[a, b, c]` rendering of them.
   */
  CadaclysmValueList = 5,
  /**
   * A reference to another entity, with `text` carrying the id the file gave
   * (`#4`). Distinct from [`CadaclysmValueText`](Self::CadaclysmValueText) so a
   * consumer can follow it to the part it names rather than showing the id as
   * prose.
   */
  CadaclysmValueReference = 6,
} CadaclysmValueKind;

/**
 * A target coordinate space, named the way [`cadaclysm::Convention`]'s
 * presets are — [`cadaclysm_open`] and [`cadaclysm_open_memory`] take one of
 * these as a `uint32_t`, optionally OR'd with [`CADACLYSM_FILE_UNITS`].
 *
 * `#[allow(non_camel_case_types)]`: the variants are spelled the way the rest
 * of this header spells a constant (`CADACLYSM_NONE`, `CADACLYSM_FILE_UNITS`),
 * because that is the name a C caller writes, and cbindgen carries a Rust
 * enum's variant spelling straight into the header unchanged.
 */
typedef enum CadaclysmConvention {
  CADACLYSM_NATIVE = 0,
  CADACLYSM_UNREAL = 1,
  CADACLYSM_UNITY = 2,
  CADACLYSM_Y_UP = 3,
  CADACLYSM_BLENDER = 4,
} CadaclysmConvention;

/**
 * Whether meshes carry texture coordinates, and of what kind.
 *
 * Off by default and deliberately: a `(u, v)` is eight bytes a vertex, and on a
 * ten-million-triangle assembly that is not a cost to impose on a caller who
 * never asked. What world scale is good for, and what it is not, is on
 * [`CadaclysmMesh::uvs`].
 */
typedef enum CadaclysmMeshUvs {
  CADACLYSM_UV_NONE = 0,
  /**
   * The surface's own parameters, scaled so one unit is one world unit.
   */
  CADACLYSM_UV_WORLD_SCALE = 1,
} CadaclysmMeshUvs;

/**
 * Whether meshes carry a colour per vertex.
 *
 * Off by default for the reason [`CadaclysmMeshUvs`] is — a colour is sixteen
 * bytes a vertex — and worth turning on for one thing a node's single colour
 * cannot say. STEP paints a face at a time with `OVER_RIDING_STYLED_ITEM`:
 * `io1-ec-214.stp` bores a red hole through a yellow flange as one solid, and a
 * body drawn whole has to pick whichever colour covers most of its faces.
 *
 * See [`CadaclysmMesh::colors`] for when an array actually arrives.
 */
typedef enum CadaclysmMeshColors {
  CADACLYSM_COLORS_NONE = 0,
  CADACLYSM_COLORS_PER_FACE = 1,
} CadaclysmMeshColors;

/**
 * How a material's alpha is used: the values of [`CadaclysmMaterial::alpha_mode`].
 */
typedef enum CadaclysmAlphaMode {
  /**
   * Alpha is ignored: opaque.
   */
  CADACLYSM_ALPHA_OPAQUE = 0,
  /**
   * A fragment whose alpha is below [`CadaclysmMaterial::alpha_cutoff`] is not drawn.
   */
  CADACLYSM_ALPHA_MASK = 1,
  /**
   * Translucent by its alpha.
   */
  CADACLYSM_ALPHA_BLEND = 2,
} CadaclysmAlphaMode;

/**
 * How a texture coordinate outside 0..1 reads the image: the values of
 * [`CadaclysmMaterial::wrap_u`] and `wrap_v`.
 */
typedef enum CadaclysmWrap {
  CADACLYSM_WRAP_REPEAT = 0,
  CADACLYSM_WRAP_MIRRORED_REPEAT = 1,
  CADACLYSM_WRAP_CLAMP_TO_EDGE = 2,
} CadaclysmWrap;

/**
 * How an image is filtered: the values of [`CadaclysmMaterial::mag_filter`] and
 * `min_filter`.
 */
typedef enum CadaclysmFilter {
  /**
   * Linear between texels (and between mip levels, minified).
   */
  CADACLYSM_FILTER_LINEAR = 0,
  CADACLYSM_FILTER_NEAREST = 1,
} CadaclysmFilter;

/**
 * A [`cadaclysm::PairKind`] value, for [`cadaclysm_joint_pair_kind`]. Struct fields and
 * returns carry this as a `uint32_t` rather than the enum itself -- the module doc's
 * note on [`CadaclysmConvention`] gives the reason -- so this exists to be documented
 * and named from C, not to appear in any signature.
 */
typedef enum CadaclysmPairKind {
  CADACLYSM_PAIR_REVOLUTE = 0,
  CADACLYSM_PAIR_PRISMATIC = 1,
  CADACLYSM_PAIR_CYLINDRICAL = 2,
  CADACLYSM_PAIR_SPHERICAL = 3,
  CADACLYSM_PAIR_SPHERICAL_WITH_PIN = 4,
  CADACLYSM_PAIR_PLANAR = 5,
  CADACLYSM_PAIR_UNIVERSAL = 6,
  CADACLYSM_PAIR_HOMOKINETIC = 7,
  CADACLYSM_PAIR_SCREW = 8,
  CADACLYSM_PAIR_FULLY_CONSTRAINED = 9,
  CADACLYSM_PAIR_UNCONSTRAINED = 10,
  CADACLYSM_PAIR_LOW_ORDER = 11,
  CADACLYSM_PAIR_OTHER = 12,
} CadaclysmPairKind;

/**
 * A [`cadaclysm::Motion`] value, for [`CadaclysmFreedom::motion`]. Carried as a
 * `uint32_t`, as [`CadaclysmPairKind`] is.
 */
typedef enum CadaclysmMotion {
  CADACLYSM_MOTION_ROTATION = 0,
  CADACLYSM_MOTION_TRANSLATION = 1,
} CadaclysmMotion;

/**
 * A [`cadaclysm::FreedomAxis`] value, for [`CadaclysmFreedom::axis`]. Carried as a
 * `uint32_t`, as [`CadaclysmPairKind`] is.
 */
typedef enum CadaclysmFreedomAxis {
  CADACLYSM_FREEDOM_X = 0,
  CADACLYSM_FREEDOM_Y = 1,
  CADACLYSM_FREEDOM_Z = 2,
} CadaclysmFreedomAxis;

/**
 * A [`cadaclysm::Interpolation`] value, for [`cadaclysm_sequence_segment`]'s
 * `interpolation`. Carried as a `uint32_t`, as [`CadaclysmMotion`] is.
 */
typedef enum CadaclysmInterpolation {
  CADACLYSM_INTERPOLATION_UNDEFINED = 0,
  CADACLYSM_INTERPOLATION_DISCONTINUOUS = 1,
  CADACLYSM_INTERPOLATION_SYNCHRONOUS = 2,
  CADACLYSM_INTERPOLATION_LINEAR = 3,
} CadaclysmInterpolation;

/**
 * A [`cadaclysm::ScheduleKind`] value, for [`cadaclysm_schedule_kind`]. Carried as a
 * `uint32_t`. `CADACLYSM_SCHEDULE_OTHER`'s text is [`cadaclysm_schedule_kind_name`].
 */
typedef enum CadaclysmScheduleKind {
  CADACLYSM_SCHEDULE_PLANNED = 0,
  CADACLYSM_SCHEDULE_ACTUAL = 1,
  CADACLYSM_SCHEDULE_BASELINE = 2,
  CADACLYSM_SCHEDULE_NOTDEFINED = 3,
  CADACLYSM_SCHEDULE_OTHER = 4,
} CadaclysmScheduleKind;

/**
 * A [`cadaclysm::TaskKind`] value, for [`cadaclysm_task_kind`]. Carried as a `uint32_t`.
 * `CADACLYSM_TASK_OTHER`'s text is [`cadaclysm_task_kind_name`].
 */
typedef enum CadaclysmTaskKind {
  CADACLYSM_TASK_ATTENDANCE = 0,
  CADACLYSM_TASK_CONSTRUCTION = 1,
  CADACLYSM_TASK_DEMOLITION = 2,
  CADACLYSM_TASK_DISMANTLE = 3,
  CADACLYSM_TASK_DISPOSAL = 4,
  CADACLYSM_TASK_INSTALLATION = 5,
  CADACLYSM_TASK_LOGISTIC = 6,
  CADACLYSM_TASK_MAINTENANCE = 7,
  CADACLYSM_TASK_MOVE = 8,
  CADACLYSM_TASK_OPERATION = 9,
  CADACLYSM_TASK_REMOVAL = 10,
  CADACLYSM_TASK_RENOVATION = 11,
  CADACLYSM_TASK_NOTDEFINED = 12,
  CADACLYSM_TASK_OTHER = 13,
} CadaclysmTaskKind;

/**
 * A [`cadaclysm::LinkKind`] value, for [`cadaclysm_task_link`]. Carried as a `uint32_t`.
 * `CADACLYSM_LINK_OTHER`'s text is [`cadaclysm_task_link_kind_name`].
 */
typedef enum CadaclysmLinkKind {
  CADACLYSM_LINK_FINISH_START = 0,
  CADACLYSM_LINK_START_START = 1,
  CADACLYSM_LINK_FINISH_FINISH = 2,
  CADACLYSM_LINK_START_FINISH = 3,
  CADACLYSM_LINK_NOTDEFINED = 4,
  CADACLYSM_LINK_OTHER = 5,
} CadaclysmLinkKind;

/**
 * Which dates [`cadaclysm_schedule_at`] plays. Carried as a `uint32_t`.
 */
typedef enum CadaclysmDates {
  CADACLYSM_DATES_SCHEDULED = 0,
  CADACLYSM_DATES_ACTUAL = 1,
} CadaclysmDates;

/**
 * What an element is doing on a date: [`CadaclysmElementState`]'s `phase`, a `uint32_t`.
 */
typedef enum CadaclysmPhase {
  CADACLYSM_PHASE_UNBUILT = 0,
  CADACLYSM_PHASE_BUILDING = 1,
  CADACLYSM_PHASE_BUILT = 2,
  CADACLYSM_PHASE_DEMOLISHING = 3,
  CADACLYSM_PHASE_DEMOLISHED = 4,
} CadaclysmPhase;

/**
 * A [`cadaclysm::CalendarKind`] value, for [`cadaclysm_calendar_kind`]. Carried as a
 * `uint32_t`. `CADACLYSM_CALENDAR_OTHER`'s text is [`cadaclysm_calendar_kind_name`].
 */
typedef enum CadaclysmCalendarKind {
  CADACLYSM_CALENDAR_FIRSTSHIFT = 0,
  CADACLYSM_CALENDAR_SECONDSHIFT = 1,
  CADACLYSM_CALENDAR_THIRDSHIFT = 2,
  CADACLYSM_CALENDAR_NOTDEFINED = 3,
  CADACLYSM_CALENDAR_OTHER = 4,
} CadaclysmCalendarKind;

/**
 * A [`cadaclysm::RecurrenceKind`] value, in `IfcRecurrenceTypeEnum`'s order: the `kind`
 * of a [`CadaclysmWorkTime`]'s pattern. Carried as a `uint32_t`.
 */
typedef enum CadaclysmRecurrenceKind {
  CADACLYSM_RECURRENCE_DAILY = 0,
  CADACLYSM_RECURRENCE_WEEKLY = 1,
  CADACLYSM_RECURRENCE_MONTHLY_BY_DAY_OF_MONTH = 2,
  CADACLYSM_RECURRENCE_MONTHLY_BY_POSITION = 3,
  CADACLYSM_RECURRENCE_BY_DAY_COUNT = 4,
  CADACLYSM_RECURRENCE_BY_WEEKDAY_COUNT = 5,
  CADACLYSM_RECURRENCE_YEARLY_BY_DAY_OF_MONTH = 6,
  CADACLYSM_RECURRENCE_YEARLY_BY_POSITION = 7,
} CadaclysmRecurrenceKind;

/**
 * A [`cadaclysm::DurationKind`] value, for [`cadaclysm_task_duration_kind`]: whether a
 * task's duration is elapsed or working time. `CADACLYSM_DURATION_UNSET` where the file
 * gives none. Carried as a `uint32_t`.
 */
typedef enum CadaclysmDurationKind {
  CADACLYSM_DURATION_ELAPSED = 0,
  CADACLYSM_DURATION_WORK = 1,
  CADACLYSM_DURATION_NOTDEFINED = 2,
  CADACLYSM_DURATION_UNSET = 3,
} CadaclysmDurationKind;

/**
 * What a working-time query on a calendar returns: [`cadaclysm_calendar_working_periods`],
 * [`cadaclysm_calendar_working_seconds`] and [`cadaclysm_calendar_add_work`]. Carried as a
 * `uint32_t`; [`cadaclysm_calendar_error_message`] gives each one's text.
 */
typedef enum CadaclysmCalendarStatus {
  CADACLYSM_CALENDAR_STATUS_OK = 0,
  CADACLYSM_CALENDAR_STATUS_NOT_FINITE = 1,
  CADACLYSM_CALENDAR_STATUS_REVERSED = 2,
  CADACLYSM_CALENDAR_STATUS_NO_WORKING_TIME = 3,
  CADACLYSM_CALENDAR_STATUS_NO_SUCH_CALENDAR = 4,
  /**
   * [`cadaclysm_calendar_working_periods`] and [`cadaclysm_calendar_working_seconds`]
   * only: `from` and `to` lie more than 100 years apart.
   */
  CADACLYSM_CALENDAR_STATUS_TOO_LONG = 5,
} CadaclysmCalendarStatus;

/**
 * A [`cadaclysm::PmiKind`] value, for [`cadaclysm_pmi_kind`]. Returned as an `int32_t`
 * rather than the enum itself, as [`CadaclysmPairKind`](crate::CadaclysmPairKind) is, so this exists to be
 * documented and named from C, not to appear in any signature.
 */
typedef enum CadaclysmPmiKind {
  /**
   * A datum feature: [`cadaclysm_pmi_label`] is its letter.
   */
  CADACLYSM_PMI_DATUM = 0,
  /**
   * A datum target: [`cadaclysm_pmi_label`] is its id (`"A1"`).
   */
  CADACLYSM_PMI_DATUM_TARGET = 1,
  /**
   * A dimension: a size or a location, with its nominal and its bounds.
   */
  CADACLYSM_PMI_DIMENSION = 2,
  /**
   * A geometric tolerance: its zone, modifiers and datum reference frame.
   */
  CADACLYSM_PMI_TOLERANCE = 3,
  /**
   * A note: [`cadaclysm_pmi_text`] is what it says.
   */
  CADACLYSM_PMI_NOTE = 4,
  /**
   * A surface texture symbol.
   */
  CADACLYSM_PMI_SURFACE_FINISH = 5,
  /**
   * Drawn presentation that presents no semantic item the reader read.
   */
  CADACLYSM_PMI_GRAPHICAL = 6,
} CadaclysmPmiKind;

/**
 * What a PMI target names in its node's B-rep, for [`cadaclysm_pmi_target`]'s
 * `element_kind`. Written as a `uint32_t`, as [`CadaclysmPmiKind`] is returned as an
 * `int32_t`.
 */
typedef enum CadaclysmPmiElement {
  /**
   * A face: the index is its position among the B-rep's faces
   * ([`cadaclysm_node_brep`](crate::cadaclysm_node_brep)'s face order).
   */
  CADACLYSM_PMI_ELEMENT_FACE = 0,
  /**
   * An edge: the index is the B-rep's id for it, the id
   * [`cadaclysm_brep_edge_tolerance`](crate::cadaclysm_brep_edge_tolerance) takes.
   */
  CADACLYSM_PMI_ELEMENT_EDGE = 1,
  /**
   * The node's body as a whole: the index is 0.
   */
  CADACLYSM_PMI_ELEMENT_BODY = 2,
} CadaclysmPmiElement;

/**
 * An imported body's exact B-rep -- the trimmed surfaces its mesh is cut from --
 * opaque, and shared with the scene rather than copied. Made by
 * [`cadaclysm_node_brep`], given back with [`cadaclysm_brep_release`]. It is
 * for `cadaclysm_blacksmith_from_brep`, and for [`cadaclysm_brep_manifold`].
 */
typedef struct CadaclysmBrep CadaclysmBrep;

/**
 * One body meshed for a solver: opaque, owned, and freed with
 * [`cadaclysm_fem_mesh_free`].
 *
 * Made by [`cadaclysm_node_fem_mesh`]. Every pointer any accessor here writes is borrowed
 * from this handle and dies with it.
 */
typedef struct CadaclysmFemMesh CadaclysmFemMesh;

/**
 * A heal report and the healed body: owned, opaque, independent of the brep it was made
 * from (it stays good after [`cadaclysm_brep_release`](crate::cadaclysm_brep_release)).
 * Made by [`cadaclysm_brep_healed`], freed with [`cadaclysm_brep_heal_free`].
 */
typedef struct CadaclysmHeal CadaclysmHeal;

/**
 * A health report: owned data, opaque, independent of the brep it was made from
 * (it stays good after [`cadaclysm_brep_release`](crate::cadaclysm_brep_release)).
 * Made by [`cadaclysm_brep_health`], freed with [`cadaclysm_brep_health_free`].
 */
typedef struct CadaclysmHealth CadaclysmHealth;

/**
 * A mesh split into meshlets, and the coarser levels above them.
 *
 * Held as owned meshlets -- each its own positions, normals and indices -- because that is
 * what every accessor here copies out, and a caller across the ABI has no vertex buffer of
 * the crate's to index.
 */
typedef struct CadaclysmMeshlets CadaclysmMeshlets;

/**
 * A posed mechanism, made by [`cadaclysm_pose`], [`cadaclysm_pose_state`] or
 * [`cadaclysm_pose_sequence`] and freed by
 * [`cadaclysm_pose_free`]. Opaque to C. Owns a copy of the core's pose, so it outlives
 * neither more nor less than the caller wants: closing the scene does not invalidate it.
 */
typedef struct CadaclysmPose CadaclysmPose;

/**
 * A recognition report and the recognised body: owned, opaque, independent of the brep it was
 * made from (it stays good after [`cadaclysm_brep_release`](crate::cadaclysm_brep_release)).
 * Made by [`cadaclysm_brep_recognized`], freed with [`cadaclysm_brep_recognize_free`].
 */
typedef struct CadaclysmRecognize CadaclysmRecognize;

/**
 * A file, read. Opaque to C; `cadaclysm_close` frees it.
 *
 * Every accessor may be called concurrently through a `*const` — the document's
 * geometry cache fills through `&self` and is `Send + Sync`, and the string
 * cache is `OnceLock`. Only `cadaclysm_close` needs exclusive access.
 */
typedef struct CadaclysmScene CadaclysmScene;

/**
 * A target space spelled out in full, for a host none of the presets names.
 *
 * Everything [`cadaclysm::Convention`] carries, so a caller can describe a
 * renderer this library has never heard of rather than waiting for a preset.
 * Passed to [`cadaclysm_open_custom`] and
 * [`cadaclysm_open_memory_custom`]; the preset entry points are unchanged and
 * remain the shorter way to say one of the five common answers.
 *
 * `x`, `y` and `z` say where the *source's* own axes land, which is the same
 * thing the presets state, so a spec can be read off one of them and edited.
 */
typedef struct CadaclysmConventionSpec {
  enum CadaclysmAxis x;
  enum CadaclysmAxis y;
  enum CadaclysmAxis z;
  /**
   * Metres per unit in the target space: 1.0 for metres, 100.0 for Unreal's
   * centimetres. Ignored when `file_units` is true.
   */
  double units_per_metre;
  /**
   * Keep the file's own units rather than scaling to `units_per_metre` --
   * the same opt-out [`CADACLYSM_FILE_UNITS`] gives a preset.
   */
  bool file_units;
  enum CadaclysmWinding winding;
} CadaclysmConventionSpec;

/**
 * One member of a zip that this build has a reader for, as offered to a
 * [`CadaclysmPick`]. Both strings are valid only for the duration of the call.
 */
typedef struct CadaclysmCandidate {
  /**
   * As named in the archive, with forward slashes: `parts/bracket.step`.
   */
  const char *name;
  /**
   * The extension the reader is registered under: `step`.
   */
  const char *format;
  /**
   * Directories above it; 0 at the top.
   */
  size_t depth;
} CadaclysmCandidate;

/**
 * A caller's say in which member of a zip opens. Called once, with every
 * readable member in archive order; returns the index to open. **Anything
 * `>= count` declines the archive**, and the open fails with that reason.
 */
typedef size_t (*CadaclysmPick)(const struct CadaclysmCandidate *candidates,
                                size_t count,
                                void *user);

/**
 * Everything an open takes beyond where the bytes come from.
 *
 * Zero it, set `size`, then set what you care about — `cadaclysm_open_options_init`
 * does the first two. A null pointer where one of these is expected means every
 * default, so `cadaclysm_open("part.step", NULL)` is the short way in.
 *
 * **`size` is how this struct grows.** Set it to `sizeof(CadaclysmOpenOptions)`
 * as *your* header declares it. The library reads the fields that fit inside it
 * and defaults the rest, so a caller built against an older header works with a
 * newer library, and a caller built against a newer one works with an older
 * library that stops reading at the end of what it knows. The rule that makes
 * that hold, and the only one: fields are appended, never reordered and never
 * removed.
 *
 * This replaced ten entry points. They were one function per combination of
 * three independent choices — where the bytes come from, how the schema is
 * named, and how the target space is — which is an eighteen-cell grid that had
 * ten of its cells filled, and anything that fitted none of them was being
 * packed into spare bits of the convention word instead.
 */
typedef struct CadaclysmOpenOptions {
  /**
   * `sizeof(CadaclysmOpenOptions)`. Zero, or anything shorter than the first
   * published struct, is refused rather than defaulted: that is uninitialised
   * memory rather than an old caller, and reading it as defaults would take a
   * garbage convention for `CADACLYSM_NATIVE`.
   */
  size_t size;
  /**
   * One of [`CadaclysmConvention`]'s values. A `u32` rather than the enum
   * itself, for the reason this header's own note on that type gives: C can
   * hand over a number no variant names, and reading that back as a Rust
   * enum would be undefined. It is range-checked instead, and an unknown
   * value is refused rather than quietly read as `CADACLYSM_NATIVE`.
   */
  uint32_t convention;
  /**
   * Not null spells the target space out in full and `convention` is ignored.
   */
  const struct CadaclysmConventionSpec *spec;
  /**
   * Keep the file's own units rather than the preset's scale.
   */
  bool file_units;
  /**
   * One of [`CadaclysmMeshUvs`]'s values, range-checked as `convention` is.
   */
  uint32_t uvs;
  /**
   * One of [`CadaclysmMeshColors`]'s values, range-checked as `convention` is.
   */
  uint32_t colors;
  /**
   * What one of the file's own units is worth in metres, for a format that
   * states none — OpenSCAD is the case, being unitless. `0` means "not said";
   * anything negative or not finite is refused rather than ignored, because a
   * caller who passed a scale meant something by it.
   */
  double source_meters_per_unit;
  /**
   * Zero or more `.exp` files or directories to read EXPRESS schemas from,
   * **on top of the built-in ones**: every schema the project ships (the IFC
   * releases, the STEP application protocols) is compiled into the library,
   * so STEP and IFC open with none given. One given here adds to that set --
   * a house schema, a newer IFC -- and replaces a built-in of the same name.
   * Null with a non-zero `schema_count` is refused.
   */
  const char *const *schemas;
  size_t schema_count;
  /**
   * EXPRESS text already in memory, for a caller with no path to give: a
   * schema downloaded, decompressed, or linked into their own binary. Must
   * be UTF-8, and is tried before `schemas`.
   */
  const uint8_t *schema_text;
  size_t schema_length;
  /**
   * Which member of a zip to open. Null means the shallowest member, ties to
   * archive order -- a top-level `main.scad` over `lib/utils.scad`. Ignored
   * for anything that is not a `.zip`.
   */
  CadaclysmPick pick;
  /**
   * Handed back to `pick` untouched.
   */
  void *pick_user;
  /**
   * Pack a lightmap atlas for a texture this many texels on a side: a second,
   * non-overlapping set of texture coordinates in 0..1, one chart per B-rep face,
   * read back through [`cadaclysm_node_mesh_lightmap_uvs`]. `0` (what
   * [`cadaclysm_open_options_init`] sets) is off; under 16 is taken as 16.
   * Independent of `uvs`. A B-rep body whose charts do not fit at this
   * resolution hands back null, and [`cadaclysm_geometry_diagnostic`] says so
   * once the body is meshed. Appended, so a caller built before it passes a struct
   * whose `size` stops short of it and is read as off.
   */
  uint32_t lightmap_resolution;
  /**
   * Recognize every B-rep body this scene hands out (`cadaclysm_node_brep`) at this
   * tolerance: a NURBS, revolution, extrusion or sum face that is a plane, cylinder, cone,
   * sphere or torus within it, and an edge curve that is a line, circle or ellipse, comes
   * back as that exact shape -- what [`cadaclysm_brep_recognized`] does, done for every body
   * on first ask and kept. Meshes are the reader's and unchanged. `0` (what
   * [`cadaclysm_open_options_init`] sets) is off; `1e-6` is the usual ask. Negative, NaN
   * or infinite is refused. Last, so a caller built before it passes a struct whose `size`
   * stops short of it and is read as off.
   */
  double recognize_tolerance;
  /**
   * Heal every B-rep body this scene hands out (`cadaclysm_node_brep`) through this pipeline
   * (OCCT's `DE_ShapeFixParameters`): JSON, a list of steps or an object with a `name` and a
   * `steps` list, each step an object whose `op` is one of `sew`, `heal`, `recognize`,
   * `convert_to_nurbs`, `convert_to_revolution` and `restrict_bsplines`, beside that operator's
   * parameters -- the same records as
   * the kernel's `cadaclysm_blacksmith_solid_process`. Done for every body on first ask and
   * kept, after `recognize_tolerance`'s recognition where both are set; meshes are the
   * reader's and unchanged. A body a step refuses is handed out as read, and the refusal is
   * among [`cadaclysm_geometry_diagnostic`]'s lines. NULL or empty (what
   * [`cadaclysm_open_options_init`] sets) is off; text that does not parse, an unknown
   * operator or parameter is refused when the file is opened. Last, so a caller built before
   * it passes a struct whose `size` stops short of it and is read as off.
   */
  const char *heal;
} CadaclysmOpenOptions;

/**
 * An axis-aligned box, or all zeros where there is nothing to bound.
 */
typedef struct CadaclysmBounds {
  float min[3];
  float max[3];
} CadaclysmBounds;

/**
 * [`CadaclysmBounds`] in `double`: the same box, unnarrowed. All zeros where there is
 * nothing to bound.
 */
typedef struct CadaclysmBounds64 {
  double min[3];
  double max[3];
} CadaclysmBounds64;

/**
 * One thing a file said about a part.
 *
 * `kind` says which of the fields below it means; the rest are zero. `text`
 * borrows from the scene like every other string here.
 */
typedef struct CadaclysmAttribute {
  const char *name;
  enum CadaclysmValueKind kind;
  const char *text;
  int64_t integer;
  double real;
  bool boolean;
} CadaclysmAttribute;

/**
 * A part's triangles. All five pointers borrow from the scene.
 *
 * `positions` and `normals` each hold `vertex_count * 3` floats, `uvs` holds
 * `vertex_count * 2`, `colors` holds `vertex_count * 4`, and `indices` holds
 * `index_count` of them, three to a triangle. A part with no geometry gives
 * all-null and all-zero. `normals`, `uvs` and `colors` are each handed over only
 * when they hold exactly that many floats for `positions`' own vertex count;
 * empty or mismatched both read as "not there" (null), so a caller reading
 * `vertex_count` entries from a non-null pointer never reads past what is
 * actually there — the same rule [`CadaclysmMesh64`] uses for its own fields.
 *
 * `uvs` is present for either of two reasons, and **they do not mean the same
 * thing**:
 *
 * - **The file carried them.** A `.3dm` stores texture coordinates per vertex
 *   and this hands them straight through, whatever the scene was opened with.
 *   They mean whatever their author intended — a layout, a scale, an atlas —
 *   and nothing here normalises them.
 * - **They were generated**, because the scene was opened with
 *   `CADACLYSM_UV_WORLD` and the part's surfaces have a parameterisation to
 *   scale. Then one unit of `u` or `v` is one world unit, so a texture holds
 *   its size across faces whose parameters mean different things. Faces do not
 *   share an origin and their charts overlap, which suits a tiling material and
 *   rules out a lightmap.
 *
 * Null when none of that applies. Three ways that happens, and the third is the
 * one worth knowing:
 *
 * - No flag, and the file carried nothing.
 * - The part has no surfaces to parameterise: a constructive solid meshes
 *   straight to triangles and has none, in any format.
 * - **The reader does not honour the flag.** Only STEP generates coordinates
 *   today. IFC, IGES, BREP and OpenSCAD ignore `CADACLYSM_UV_WORLD` silently,
 *   and 3dm ignores it too — what a `.3dm` returns is its own stored
 *   coordinates, present with or without the flag.
 *
 * This ABI does not say which of the two you got. A caller who needs to know
 * knows it from the format it opened.
 */
typedef struct CadaclysmMesh {
  const float *positions;
  const float *normals;
  const float *uvs;
  /**
   * Four floats a vertex, RGBA in 0..1 — or null, which is the common case.
   *
   * Non-null only where all three hold: `CADACLYSM_COLORS_PER_FACE` was
   * asked for, a STEP reader read the body, and that body's faces carry more
   * than one colour between them. A body painted a single colour reports it
   * through [`cadaclysm_node_color`] and spends nothing here, and a body
   * painted none reports nothing either way. Also null on a mismatch: handed
   * over only when it holds exactly `vertex_count * 4` floats.
   *
   * Borrowed from the document exactly as `positions` is, and valid for as
   * long.
   */
  const float *colors;
  const uint32_t *indices;
  uint32_t vertex_count;
  uint32_t index_count;
} CadaclysmMesh;

/**
 * [`CadaclysmMesh`] in `double`: the document's own mesh, **lent as it is**, where
 * [`cadaclysm_node_mesh`] hands a `float` copy of it. The same triangles and indices; the
 * `float` positions are exactly these narrowed. For a caller that uses the mesh as
 * geometry (an exporter, a measurement, a solver) and wants the file's own coordinates,
 * which `float` cannot hold far from the origin.
 *
 * Colours stay `float` (RGBA in 0..1 needs no more). Null where [`CadaclysmMesh`]'s field
 * would be: `normals`, `uvs` and `colors` are handed over only when each is the same
 * length as `positions` (empty or mismatched both read as "not there"), so a caller
 * reading `vertex_count` entries from a non-null pointer never reads past what is
 * actually there.
 *
 * **A forget drops it.** The pointers borrow the document's mesh, which
 * [`cadaclysm_forget_meshes`] frees: read none of them after a forget; ask again, and the
 * mesh is built again. (The `float` mesh's pointers survive a forget, its copy being kept.)
 */
typedef struct CadaclysmMesh64 {
  const double *positions;
  const double *normals;
  const double *uvs;
  const float *colors;
  const uint32_t *indices;
  uint32_t vertex_count;
  uint32_t index_count;
} CadaclysmMesh64;

/**
 * What a node turned out to be, and the body an engine can simulate for it.
 *
 * `half_extent` and `frame` are **always** the true oriented box and are always
 * usable, whatever `shape` says, so a consumer that only wants boxes can ignore
 * `shape` entirely. The fields a given `shape` does not use are written zero
 * rather than left as the caller had them.
 */
typedef struct CadaclysmCollision {
  /**
   * `sizeof(CadaclysmCollision)` as the **caller** compiled it. Set this before
   * calling; nothing is written past it. It is what lets this struct gain a
   * field without breaking a binary compiled against an older header.
   */
  uint32_t size;
  /**
   * 0 none, 1 box, 2 sphere, 3 capsule, 4 cylinder, 5 hull.
   */
  uint32_t shape;
  /**
   * 0 fitted to the triangles, 1 read from the geometry itself.
   */
  uint32_t confidence;
  /**
   * Which of the frame's three axes the primitive runs along.
   */
  uint32_t axis;
  /**
   * Rotation and centre in the node's own local space, 16 doubles column-major
   * -- deliberately the same convention as [`cadaclysm_node_transform`], so a
   * consumer that parses one parses the other.
   */
  double frame[16];
  double half_extent[3];
  double radius;
  /**
   * For a capsule the **cylindrical span, excluding the two caps** -- Unreal's
   * `FKSphylElem::Length` means the same, and Unity's `CapsuleCollider.height`
   * includes them, so a Unity consumer adds `2 * radius`. For a cylinder, the
   * full height.
   */
  double height;
  /**
   * How far the real geometry deviates from the shape, relative to the node's
   * own size. Zero where the shape was read from the geometry rather than fitted.
   */
  double error;
  uint32_t hull_vertex_count;
  uint32_t hull_index_count;
} CadaclysmCollision;

/**
 * A node's convex hull, borrowed from the scene.
 */
typedef struct CadaclysmCollisionHull {
  /**
   * Three `f32` to a vertex, in the node's own local space, or null.
   */
  const float *positions;
  /**
   * Three to a triangle, outward-wound, or null.
   */
  const uint32_t *indices;
  uint32_t vertex_count;
  uint32_t index_count;
} CadaclysmCollisionHull;

/**
 * One of a pair's degrees of freedom: which motion, about or along which contact-frame
 * axis, and its optional range.
 */
typedef struct CadaclysmFreedom {
  /**
   * One of [`CadaclysmMotion`]'s values.
   */
  uint32_t motion;
  /**
   * One of [`CadaclysmFreedomAxis`]'s values.
   */
  uint32_t axis;
  bool has_lower;
  /**
   * Radians for a rotation, a length for a translation, in the scene's convention.
   * Meaningless when `has_lower` is false.
   */
  double lower;
  bool has_upper;
  double upper;
} CadaclysmFreedom;

/**
 * Every date pair of a task, in seconds since 1970-01-01T00:00; each `has_*` says
 * whether its value is given. `duration` is in seconds.
 */
typedef struct CadaclysmTaskTime {
  bool has_schedule_start;
  double schedule_start;
  bool has_schedule_finish;
  double schedule_finish;
  bool has_early_start;
  double early_start;
  bool has_early_finish;
  double early_finish;
  bool has_late_start;
  double late_start;
  bool has_late_finish;
  double late_finish;
  bool has_actual_start;
  double actual_start;
  bool has_actual_finish;
  double actual_finish;
  bool has_duration;
  double duration;
} CadaclysmTaskTime;

/**
 * One element's state on a date, from [`cadaclysm_schedule_at`]: the node, its `phase` (a
 * [`CadaclysmPhase`]), `progress` 0..1 through the window that governs the phase, and
 * `variance` -- seconds late (positive) or early (negative) -- where `has_variance`.
 */
typedef struct CadaclysmElementState {
  uint32_t node;
  uint32_t phase;
  double progress;
  bool has_variance;
  double variance;
} CadaclysmElementState;

/**
 * One work time of a calendar, from [`cadaclysm_calendar_work_time`]. Dates are midnight
 * of the day, in seconds since 1970-01-01T00:00; each `has_*` says whether its value is
 * given. Without a pattern (`has_pattern` false) the work time covers every day of its
 * validity, all day, and the fields after `has_pattern` are 0. `kind` is a
 * [`CadaclysmRecurrenceKind`]. The pattern's lists come from
 * [`cadaclysm_calendar_work_time_days`], `_weekdays`, `_months` and `_periods`.
 */
typedef struct CadaclysmWorkTime {
  bool has_start;
  double start;
  bool has_finish;
  double finish;
  bool has_pattern;
  uint32_t kind;
  bool has_position;
  int32_t position;
  bool has_interval;
  uint32_t interval;
  bool has_occurrences;
  uint32_t occurrences;
} CadaclysmWorkTime;

/**
 * A set of polylines. Both pointers borrow from the scene.
 *
 * `positions` holds `vertex_count * 3` floats, run together end to end;
 * `counts` holds `polyline_count` vertex counts -- **how many points each run
 * has**, not where it ends, so a body of twelve two-point edges reads
 * `2, 2, 2, ...` and a caller walks the runs by adding them up.
 * A part with none gives all-null and all-zero.
 */
typedef struct CadaclysmPolylines {
  const float *positions;
  const uint32_t *counts;
  uint32_t polyline_count;
  uint32_t vertex_count;
} CadaclysmPolylines;

/**
 * A part's per-polyline edge colours: four floats per polyline of the matching
 * [`CadaclysmPolylines`] (`cadaclysm_node_edges` / `cadaclysm_node_surface_edges`), in
 * its order, `-1, -1, -1, -1` for an edge the file does not style. `{NULL, 0}` when
 * nothing on the part is styled. Borrows from the scene.
 */
typedef struct CadaclysmEdgeColors {
  const float *rgba;
  uint32_t count;
} CadaclysmEdgeColors;

/**
 * A set of rational cubic Bézier segments. Both pointers borrow from the scene.
 *
 * `points` holds `count * 4 * 3` floats — four control points to a segment,
 * three floats to a point — and `weights` holds `count * 4` beside them. A
 * part with no curves of this kind gives all-null and zero.
 *
 * **This is the curve itself, not a drawing of it.** The polyline entry points
 * beside these flatten at the tolerance the *mesh* was built at, which is the
 * right tolerance for an overlay that must sit on the triangles and the wrong
 * one for a curve a viewer will zoom into: a circle flattened for a mesh looks
 * like a polygon from close up, and no amount of zooming recovers it, because
 * the points it might have had were discarded at load. Given the segments, a
 * caller flattens at whatever tolerance it currently needs, as often as it
 * likes.
 *
 * A rational cubic: `point(t)` is the de Casteljau interpolation of the four
 * weighted control points, divided back by the interpolated weight. That is
 * what makes a circle exact rather than approximated -- the weights are not
 * decoration and a caller that ignores them draws the wrong curve for every
 * conic in the file.
 */
typedef struct CadaclysmBeziers {
  const float *points;
  const float *weights;
  uint32_t count;
} CadaclysmBeziers;

/**
 * [`CadaclysmBeziers`] in `double`: four control points (xyz) and four weights a
 * segment. The same segments, in the same order; the `float` ones are these narrowed.
 */
typedef struct CadaclysmBeziers64 {
  const double *points;
  const double *weights;
  uint32_t count;
} CadaclysmBeziers64;

/**
 * One trimmed face as the surface it actually is, for a caller that evaluates surfaces
 * rather than triangles.
 *
 * **A cylinder stays a cylinder:** a frame, a radius, and a `(u, v)` window. That costs
 * the caller an evaluator with a branch per `kind`, and buys the trims — because the
 * loops are in the surface's own `(u, v)`, which is the space they were computed in, so
 * testing a point against them is a point-in-polygon at coordinates the evaluator
 * already has.
 *
 * `kind` numbers the surface: 0 plane, 1 cylinder, 2 cone, 3 sphere, 4 torus,
 * 5 revolution, 6 extrusion, 7 NURBS, 8 sum. They are the same numbers this project's
 * own GPU viewer uses, deliberately, so a shader written against one works against the
 * other.
 *
 * `origin`, `ax`, `ay`, `az` are the surface's frame (`xyz` used, `w` spare) and carry
 * the quadrics entirely. `scalars` is kind-dependent: radius for a cylinder or sphere;
 * radius and half-angle for a cone; major and minor for a torus; a revolution's
 * `(spin_param.0, spin_param.1, spin_radians.0, spin_radians.1)`; an extrusion's
 * direction. A NURBS surface keeps its control net in `nurbs` instead, at `nurbs_start`.
 *
 * `domain` is `(u_min, v_min, u_max, v_max)` — the window the trims occupy, not the
 * surface's whole parameter range, so a small window cut from a large surface grids only
 * the window.
 */
typedef struct CadaclysmFace {
  uint32_t kind;
  /**
   * The face sense: non-zero where the surface normal points into the solid, so a
   * caller flips it. The CPU mesher already applied this to the triangles it built.
   */
  uint32_t reversed;
  /**
   * A revolution whose `u` is the profile and `v` the spin, rather than the other way.
   */
  uint32_t transposed;
  /**
   * Flags. Bit 0 (`1`): the face meets itself along a **crease**, not a seam -- it names
   * an edge twice (a closed face's wrap line) and is not smooth across it, like a closed
   * wall whose profile kinks where it starts. A renderer that leaves out the trim spans
   * along a closed face's seam should draw the line on such a face, once: its spans on
   * the two sides of the domain are the same line (the D3D12/Vulkan/Metal renderers draw
   * the low side's). Bits 1-4 (`2`, `4`, `8`,
   * `16`): the side `u = u_min`, `v = v_min`, `u = u_max`, `v = v_max` of `domain` is an
   * **apex** -- the surface closes to a point along it and its normal there turns with
   * the direction it is approached from, as at a cone's tip. A renderer that grids the
   * face gives the grid corners on such a side a zero normal and normalizes the
   * interpolated normal per pixel; one normal there bends each cell toward one meridian
   * and the cone draws in bands. Every other bit is zero.
   */
  uint32_t reserved;
  float origin[4];
  float ax[4];
  float ay[4];
  float az[4];
  float domain[4];
  float scalars[4];
  /**
   * This face's slice of [`CadaclysmSurfaces::loops`]. The first is the outer loop and
   * the rest are holes, though the even-odd test does not care which is which.
   */
  uint32_t loop_start;
  uint32_t loop_count;
  /**
   * A swept surface's profile samples, as a slice of [`CadaclysmSurfaces::profiles`].
   * Empty for a quadric, which needs none.
   */
  uint32_t profile_start;
  uint32_t profile_count;
  /**
   * A sum surface's *second* curve, in the same buffer. A sum is one curve slid along
   * another and is the only kind with two, because a surface has two parameters and a
   * third curve would want a third. Empty for every other kind.
   */
  uint32_t profile2_start;
  uint32_t profile2_count;
  /**
   * A NURBS surface's packed net, as a slice of [`CadaclysmSurfaces::nurbs`]. Empty
   * for every other kind.
   */
  uint32_t nurbs_start;
  uint32_t nurbs_count;
} CadaclysmFace;

/**
 * Every face of one part as surfaces and trims — see [`CadaclysmFace`].
 *
 * Five borrowed arrays the faces share: a face names a slice of each rather than
 * carrying its own copy, which keeps a part with two hundred faces to one allocation
 * apiece.
 *
 * **In the file's own frame and units, not the convention the document was opened
 * with.** This is the one product that is: meshes and polylines arrive already
 * converted. [`cadaclysm_surface_matrix`] is what puts these in step with them, and a
 * caller that ignores it draws its surfaces in a different space from its meshes.
 *
 * Empty where the part has none this path can express. That is
 * all-or-nothing per part: one face it cannot express and the whole part falls back to
 * triangles, so a part is drawn one way or the other and never half.
 */
typedef struct CadaclysmSurfaces {
  const struct CadaclysmFace *faces;
  uint32_t face_count;
  /**
   * Two `u32` a loop: the start and length of its run in `points`.
   */
  const uint32_t *loops;
  uint32_t loop_count;
  /**
   * Two floats a point: `(u, v)` on the face, the polygon of the even-odd test. Each
   * loop closes implicitly, its last point joining its first.
   */
  const float *points;
  uint32_t point_count;
  /**
   * Four floats a sample: `(x, y, z, parameter)` along a swept surface's profile, for
   * a caller to interpolate at a given distance along. **Sampled, not exact** — the
   * one place this product is, and the same sampling this project's viewer uses.
   */
  const float *profiles;
  uint32_t profile_count;
  /**
   * A NURBS surface's net and knots, flat: `[degree_u, degree_v, n_u, n_v, knots_u...,
   * knots_v..., net as (x·w, y·w, z·w, w)...]`, the counts riding as floats because
   * they are small integers and exact. Premultiplied, so a de Boor lerps and divides.
   */
  const float *nurbs;
  uint32_t nurbs_count;
  /**
   * One bit a point: whether the trim segment that *starts* at that point lies on an
   * edge this body shares with another face. Bit `i` is `shared[i / 32] >> (i % 32)`,
   * indexed as `points` is.
   *
   * **Which trims a renderer may draw past, and which it may not.** A face's trim is
   * two things wearing one shape: an edge where this face meets another, and a
   * boundary where the body ends -- a hole's rim, a sheet's edge, the outline of a
   * letter. A renderer that clips the trim per pixel from an interpolated distance
   * clips a hair short of the true edge, and where two faces meeting at an edge both
   * clip short, the pixel between them shows whatever is behind. Drawing a hair *past*
   * every trim closes that, and draws outside the body at every boundary. With this, a
   * renderer widens where two faces are meant to meet and nowhere else.
   *
   * `null` with `shared_count` zero where nothing is known to be shared -- a builder
   * that could not attribute the loops to edges, a hand-made face.
   */
  const uint32_t *shared;
  uint32_t shared_count;
  /**
   * One bit a point, laid out as `shared`: whether the trim segment that starts at
   * that point is the *second* copy of a shared edge -- an earlier face of this body
   * (a lower index in `faces`) runs along the same edge and its copy is the one to
   * draw.
   *
   * **A shared edge is one line, and each face that meets there carries a copy of it
   * in its trim.** A renderer that outlines every face from its trim draws the edge
   * twice, the two copies evaluated through two surfaces a rounding apart, and which
   * one wins the depth test is the GPU's call: the same revolved body picked one face
   * along its seam on one vendor and the other face on another. Skipping the segments
   * marked here draws each edge once, from the lowest-indexed face that names it -- a
   * choice made from the topology, so it holds from every view and on every GPU.
   *
   * Always a subset of `shared`. `null` with `duplicate_count` zero where no segment
   * is a second copy, and wherever `shared` is `null`.
   */
  const uint32_t *duplicate;
  uint32_t duplicate_count;
} CadaclysmSurfaces;

/**
 * A part's exact faces packed for a GPU surface evaluator, and its exact edges -- see
 * [`cadaclysm_node_gpu_surfaces`]. Every array's length is in its own scalars (`u32` or
 * `float`): `faces` is `face_count` records ([`CadaclysmFace`]); `loops` two words a loop;
 * `points` two floats a point; `profiles` four a sample; `tiles` two words a face (the
 * tile grid `nu, nv`); `tile_domains` four floats a tile; `tile_samples` the density
 * samples, three floats a point; `tile_boxes` six floats a tile; `edges` sixteen floats a
 * rational cubic (four xyz points, four weights). Positions are about `about`; `bounds`
 * (min xyz, max xyz) alone is in the part's own coordinates. `surface_count` is the faces
 * packed, one colour slot each.
 */
typedef struct CadaclysmGpuSurfaces {
  const struct CadaclysmFace *faces;
  uint32_t face_count;
  uint32_t surface_count;
  const uint32_t *loops;
  uint32_t loops_len;
  const float *points;
  uint32_t points_len;
  const float *profiles;
  uint32_t profiles_len;
  const float *nurbs;
  uint32_t nurbs_len;
  const uint32_t *shared;
  uint32_t shared_len;
  const uint32_t *tiles;
  uint32_t tiles_len;
  const float *tile_domains;
  uint32_t tile_domains_len;
  const float *tile_samples;
  uint32_t tile_samples_len;
  const float *tile_boxes;
  uint32_t tile_boxes_len;
  const float *edges;
  uint32_t edges_len;
  double bounds[6];
  double about[3];
} CadaclysmGpuSurfaces;

/**
 * [`CadaclysmPolylines`] in `double`: the same polylines, unnarrowed, for geometry far from
 * the origin. `positions` holds `vertex_count * 3` doubles; `counts` says how many points
 * each run has, as in [`CadaclysmPolylines`]. A part with none gives all-null and all-zero.
 */
typedef struct CadaclysmPolylines64 {
  const double *positions;
  const uint32_t *counts;
  uint32_t polyline_count;
  uint32_t vertex_count;
} CadaclysmPolylines64;

/**
 * The host window a dialog should belong to. `kind` is one of the
 * `CADACLYSM_WINDOW_*` constants, saying which of `handle`/`display`'s
 * platform types apply.
 *
 * Those constants are part of the ABI: hosts compile the numbers in, so they
 * must never be renumbered.
 *
 * Pass `NULL`, or `kind = CADACLYSM_WINDOW_NONE`, for no parent -- but expect
 * what that means: a dialog that can open behind the application, that is not
 * modal to it, and that on Wayland cannot be positioned at all.
 *
 * A `kind` this build does not recognise, or that names a windowing system
 * foreign to it (a Wayland handle reaching a Windows build, say), fails the
 * pick with an error rather than silently falling back to unparented: that
 * combination is a host integration bug, and hiding it behind a dialog that
 * merely looks a little wrong would make it harder to find, not easier.
 *
 * `display` is needed on X11 (optional) and Wayland (required) and ignored on
 * Windows and macOS. For `CADACLYSM_WINDOW_APPKIT`, `handle` is the **`NSView`**,
 * not the `NSWindow`.
 */
typedef struct CadaclysmWindow {
  uint32_t kind;
  void *handle;
  void *display;
} CadaclysmWindow;

/**
 * A PBR metallic-roughness material, as glTF 2.0 defines one -- see
 * [`cadaclysm_node_material`].
 *
 * `base_color` is the base colour factor, RGBA, in **linear** light (glTF's own space):
 * the texel, decoded from sRGB, is multiplied by it. The part's colour
 * ([`cadaclysm_node_color`]) is the same factor in display space, which is what a caller
 * drawing no texture draws.
 *
 * `base_color_image` is the image the base colour texture reads ([`cadaclysm_image`]),
 * or [`CADACLYSM_NONE`] for an untextured material (and for a texture whose image this
 * library does not read, such as AVIF: it falls back to the factor). The texture reads
 * texture coordinates set `base_color_uv_set` (0 the mesh's `uvs`, 1 its lightmap
 * coordinates, [`cadaclysm_node_mesh_lightmap_uvs`]) through `KHR_texture_transform`:
 * `uv' = offset + R(rotation) * (scale * uv)`, `R` the extension's
 * `[cos, sin; -sin, cos]`; the identity is offset 0, rotation 0, scale 1.
 */
typedef struct CadaclysmMaterial {
  /**
   * The material's name, never null (empty where unnamed). Borrowed from the scene.
   */
  const char *name;
  float base_color[4];
  float metallic;
  float roughness;
  /**
   * A [`CadaclysmAlphaMode`].
   */
  uint32_t alpha_mode;
  /**
   * The mask's threshold; 0.5 where the file gave none. Meaningful under
   * `CADACLYSM_ALPHA_MASK` only.
   */
  float alpha_cutoff;
  /**
   * Whether the back is drawn as well as the front.
   */
  bool double_sided;
  uint32_t base_color_image;
  uint32_t base_color_uv_set;
  float uv_offset[2];
  float uv_rotation;
  float uv_scale[2];
  /**
   * [`CadaclysmWrap`]s.
   */
  uint32_t wrap_u;
  uint32_t wrap_v;
  /**
   * [`CadaclysmFilter`]s.
   */
  uint32_t mag_filter;
  uint32_t min_filter;
} CadaclysmMaterial;

/**
 * An image a material names, **encoded** as the file held it -- see [`cadaclysm_image`].
 */
typedef struct CadaclysmImage {
  /**
   * The encoded bytes (PNG, JPEG, WebP or KTX2), `size` of them. Borrowed from the scene.
   */
  const uint8_t *bytes;
  size_t size;
  /**
   * `"image/png"` or `"image/jpeg"`; for an image this library does not read, what the
   * file declared (and `size` 0 where it could not be read at all). Never null.
   */
  const char *mime;
  /**
   * The image's name in the file, never null (empty where unnamed).
   */
  const char *name;
} CadaclysmImage;

/**
 * How a drawing is made: the camera in the viewer's words, the page, the
 * pen and which line sets. `size` is `sizeof(CadaclysmSvgOptions)`, the
 * struct's growth room, as in [`CadaclysmOpenOptions`](crate::CadaclysmOpenOptions).
 * Fill it with [`cadaclysm_svg_options_init`] and change what you need.
 */
typedef struct CadaclysmSvgOptions {
  uint32_t size;
  /**
   * 0 = Z up, 1 = Y up.
   */
  uint32_t up;
  /**
   * Radians about the up axis from +X: -π/2 looks from -Y, the front. Default -50° (-0.8727).
   */
  double azimuth;
  /**
   * Radians above the horizon. Default 28° (0.4887) -- with -50°, the viewer's `iso`.
   */
  double elevation;
  /**
   * Vertical field of view in radians; 0 (the default) is orthographic.
   */
  double fov;
  /**
   * viewBox width and height; 0 is 1000.
   */
  double width;
  double height;
  /**
   * Fraction of the content's extent left each side. Default 0.05.
   */
  double margin;
  /**
   * How far a written curve may stray, in page units. Default 0.1.
   */
  double tolerance;
  /**
   * Page units. Default 1.
   */
  double stroke_width;
  /**
   * 0xRRGGBB. Default black.
   */
  uint32_t stroke;
  /**
   * 0xRRGGBB, or `CADACLYSM_SVG_TRANSPARENT` (the default) for none.
   */
  uint32_t background;
  /**
   * `CADACLYSM_SVG_EDGES` | `CURVES` | `ISOCURVES` | `POLYLINES` |
   * `SILHOUETTES`, with `EDGES | SILHOUETTES` the default. The three
   * line-set bits combine freely -- any one, any two or all three, exactly
   * the sets named and no other. `SILHOUETTES` is a line set in its own
   * right (so it may be set alone, for an outline-only drawing); only
   * naming nothing at all is refused.
   *
   * It is on by default because a line set alone cannot draw every body: a
   * sphere's and a torus's only curves are their seams, which are not edges
   * and are never drawn, so `EDGES` alone gave those two a blank page.
   * Clear the bit for lines and nothing else.
   */
  uint32_t flags;
} CadaclysmSvgOptions;

/**
 * What a FEM mesh is meshed to.
 *
 * Zero it, set `size`, then set what you care about -- [`cadaclysm_fem_options_init`] does
 * the first two. A **null** pointer where one of these is expected means every default, so
 * `cadaclysm_node_fem_mesh(scene, node, NULL, NULL)` is the short way in.
 *
 * **`size` is how this struct grows**, by `CadaclysmOpenOptions`'s rule and not
 * `CadaclysmSvgOptions`'s: set it to `sizeof(CadaclysmFemOptions)` as **your** header declares
 * it, and the library reads the fields that fit inside it and defaults the rest. A caller
 * built against an older header works with a newer library, and one built against a newer
 * header works with an older library that stops reading at the end of what it knows. The
 * rule that makes that hold, and the only one: fields are appended, never reordered and
 * never removed. The spec expects this struct to grow a quality stage, which is the case
 * that rule exists for.
 */
typedef struct CadaclysmFemOptions {
  /**
   * `sizeof(CadaclysmFemOptions)`. Zero, or anything shorter than the first published
   * struct, is refused rather than defaulted: that is uninitialised memory rather than an
   * old caller, and defaulting it would take whatever garbage sits in `tolerance` for the
   * figure [`cadaclysm_fem_options_init`] would have written there.
   */
  size_t size;
  /**
   * Chordal tolerance, model units: finite and above zero. **This alone governs how
   * closely the mesh follows the geometry.** Anything else is refused, with
   * [`cadaclysm_last_error`](crate::cadaclysm_last_error) saying so.
   */
  double tolerance;
  /**
   * A size ceiling, model units: finite and zero or more. `0` is no ceiling (curvature
   * alone). **It bounds the boundary and targets the interior**, which is not the same
   * thing as a longest element edge: it adds boundary nodes and does not refine boundary
   * geometry, and `CadaclysmFemMeshView::longest_edge` is what the mesh actually came to --
   * the only figure that bounds the whole of it.
   */
  double max_size;
} CadaclysmFemOptions;

/**
 * The flat arrays of one FEM mesh, and its summary.
 *
 * Every pointer is **borrowed from the handle** and good until
 * [`cadaclysm_fem_mesh_free`]; none of them is a copy, and none of them is built by the call
 * that hands it over.
 *
 * The crossings -- triangles passing through each other -- are read through
 * `cadaclysm_fem_mesh_crossing_count` and `cadaclysm_fem_mesh_crossing`, not a member here:
 * callers allocate this struct, so it cannot grow.
 */
typedef struct CadaclysmFemMeshView {
  /**
   * Three doubles a node, placed, in `f64`.
   */
  const double *nodes;
  uint32_t node_count;
  /**
   * Three node indices a triangle, wound outward.
   */
  const uint32_t *triangles;
  uint32_t triangle_count;
  /**
   * The brep face each triangle lies on: one per triangle.
   */
  const uint32_t *triangle_face;
  /**
   * What each node lies on: `0` a vertex, `1` an edge, `2` a face. One per node.
   */
  const uint32_t *node_kind;
  /**
   * Which vertex, edge or face that is -- an index into this mesh's vertices, its edges or
   * the body's faces, by the matching `node_kind`. One per node.
   */
  const uint32_t *node_entity;
  /**
   * The body's faces; `triangle_face` and a `node_kind` of 2 index them. **The same faces
   * [`cadaclysm_node_surfaces`](crate::cadaclysm_node_surfaces) hands over**, in the same
   * order and numbered the same way -- measured over `as1-ac-214.stp` nodes 1, 3 and 5, where
   * this count and that list's own length agree at 18, 16 and 16, both in the file's own
   * frame. So a caller reads a triangle's surface, and its trims, from there.
   */
  uint32_t face_count;
  /**
   * The B-rep edges [`cadaclysm_fem_mesh_edge`] describes; a `node_kind` of 1 indexes them.
   * Zero for a mesh-only body.
   *
   * **This is the mesh's own edge numbering, not the body's**: a densely renumbered subset of
   * the body's edges, ascending by edge id. `CadaclysmFemEdge::id` carries the body's own id
   * for each of them, and is the only bridge back to the topology the file wrote.
   */
  uint32_t edge_count;
  /**
   * The B-rep vertices [`cadaclysm_fem_mesh_vertex`] describes; a `node_kind` of 0 indexes
   * them. Zero for a mesh-only body.
   */
  uint32_t vertex_count;
  /**
   * The cracks [`cadaclysm_fem_mesh_open_edge`] describes.
   */
  uint32_t open_edge_count;
  /**
   * The folds [`cadaclysm_fem_mesh_folded_edge`] describes.
   *
   * **A caller checking only `open_edge_count` calls a folded body sound.** The closure
   * census's own pinned rows are folds, not open cracks: a directed mesh edge used by more
   * than one triangle is a solid no thicker than a line, and it leaves no hole for an open
   * edge to find.
   */
  uint32_t folded_edge_count;
  /**
   * The welded mesh closes -- and, for a B-rep body, so does the topology behind it.
   *
   * **Which of those two this says depends on `from_mesh`, and so does what an empty
   * census beside it means.**
   *
   * * `from_mesh` false (a B-rep body): this is false for **every** body whose topology
   *   is not closed, whose mesh is then not asked about at all -- such a body reports
   *   this false with `open_edge_count` and `folded_edge_count` both zero, and *that
   *   trio together* says "not asked", not "nothing found".
   * * `from_mesh` true (the scene's own mesh): there is no topology to ask of, so the
   *   census always runs over the welded triangles and this says only that they close.
   *   A closed render mesh reports this **true** with no topology behind it at all, and
   *   an open one reports it false with its cracks in `open_edge_count` -- where an
   *   empty census really does mean "nothing found".
   */
  bool watertight;
  /**
   * This came from the scene's mesh rather than from a brep: one face, every node on face
   * 0, no edges and no vertices -- and **in the scene's convention rather than the file's
   * own units and axes**, which is the whole of why this flag is here. See
   * [`cadaclysm_node_fem_mesh`].
   *
   * It also says which of two things `watertight` and the two censuses are reporting: a
   * bare mesh carries no topology to ask of, so its census always runs and speaks from
   * the triangles alone. Read `watertight` for the pair of contracts.
   */
  bool from_mesh;
  /**
   * The smallest interior angle of any triangle, in radians.
   */
  double min_angle;
  /**
   * The triangle with that angle.
   */
  uint32_t worst_triangle;
  /**
   * The longest triangle edge, placed.
   *
   * **The figure to check against `CadaclysmFemOptions::max_size`, and the only one that
   * says what the mesh actually is**: `max_size` bounds the boundary segments and merely
   * targets the interior, and a `max_size` small enough to hit the mesher's own piece and
   * station ceilings is not honoured at all. A caller that asked for an element size reads
   * this to find out whether it got one.
   */
  double longest_edge;
} CadaclysmFemMeshView;

/**
 * One B-rep edge of a FEM mesh: the chain of nodes along it, and where that chain breaks.
 */
typedef struct CadaclysmFemEdge {
  /**
   * Which B-rep edge this is, by the **body's own** edge id -- `LoopTrim::edge` on the brep
   * [`cadaclysm_node_brep`](crate::cadaclysm_node_brep) hands over, which is the number the
   * file gave the edge.
   *
   * **Not this mesh's edge index, and on a read body rarely equal to it.** The FEM edge list
   * is a densely renumbered *subset* of the body's edges -- ascending by id, with every edge
   * collapsed to a point left out -- so edge 0 of a STEP body's mesh routinely reports an id
   * in the hundreds. Everything else here that names an edge means the **index**: a
   * `node_kind` of 1 read through `node_entity`, the third `uint32_t` of an open or folded
   * census row, and the `edge_<i>` physical group of the `.msh` text. This is the one field
   * that leads from any of those back to the body's own topology, and without it a caller
   * holding `edge_7` out of a solver deck has no way to say which edge of the file that is.
   *
   * Saturating at `UINT32_MAX`, as every count in this ABI does, so an id past that would
   * read as [`CADACLYSM_NONE`]; unreachable, an id being an index into the brep's own edge
   * table and a brep of 4e9 edges being terabytes of topology.
   */
  uint32_t id;
  /**
   * The edge's nodes in order along it, its end vertices included; a closed edge repeats
   * no node. Borrowed from the handle.
   */
  const uint32_t *nodes;
  uint32_t node_count;
  /**
   * Where each connected run of `nodes` begins: `[0]` for one chain along the whole edge.
   *
   * **Read `nodes[runs[i] .. runs[i + 1]]` (the last run to the end) as one polyline and
   * join nothing across a boundary.** The two ends either side of one are two points of
   * the edge with no mesh edge between them -- a crack along the edge, or a stretch of it
   * the mesher sampled on one face only. One run is the ordinary answer; a caller reading
   * `nodes` as one polyline without looking here silently jumps the gap.
   */
  const uint32_t *runs;
  uint32_t run_count;
  /**
   * A face it bounds.
   */
  uint32_t face_a;
  /**
   * The other, or [`CADACLYSM_NONE`] on an open body's rim. **`0` is a face, not a
   * sentinel**: an edge whose second face is face 0 reads `face_b == 0`.
   *
   * A non-manifold edge's third and further faces are not here; the manifold report is
   * where the whole list of them is read.
   */
  uint32_t face_b;
  /**
   * A B-rep vertex its chain ends at, as [`cadaclysm_fem_mesh_vertex`] indexes them.
   */
  uint32_t end_a;
  /**
   * The other, or [`CADACLYSM_NONE`] where both ends are one vertex -- a closed edge, a
   * circle's rim, a full-turn seam. **`0` is a vertex, not a sentinel.**
   *
   * **Which end is `end_a` is the first trim's direction, and means nothing else.** The
   * pair bounds the edge; it does not orient it.
   */
  uint32_t end_b;
  /**
   * The nodes make one loop. False wherever `run_count` is more than one.
   */
  bool closed;
  /**
   * Bounded twice by one face: a closed surface's seam, not a real boundary. `face_a` and
   * `face_b` are then the same face.
   */
  bool seam;
} CadaclysmFemEdge;

/**
 * One B-rep vertex of a FEM mesh: the node the mesh put there, if any, and where the
 * topology says it is, if that is known.
 *
 * One struct rather than three out-parameters: it matches the fill-an-out-struct-return-
 * `bool` shape of every sibling accessor here, it gives the header and every wrapper a named
 * type to pin a layout against, and it puts `node`'s sentinel beside `has_position` where a
 * caller reads both at once.
 */
typedef struct CadaclysmFemVertex {
  /**
   * The mesh node at this vertex, or [`CADACLYSM_NONE`] where the mesh has none there.
   *
   * **A sentinel here is ordinary, not a fault.** The analysis rebuilds a vertex wherever
   * two trims meet, and a pole's polyline runs give a sphere 48 of them where the mesh has
   * 2 points; a caller walking these skips the sentinel rather than treating it as a gap.
   */
  uint32_t node;
  /**
   * Where the vertex is, in the same space and under the same placement as the view's
   * `nodes`. **Meaningless unless `has_position`** -- it is left zeroed in that case, and
   * a caller that reads it anyway reads a point no geometry has.
   *
   * The file's own vertex, not a mesh node: the two can differ by the reader's rounding.
   */
  double point[3];
  /**
   * `point` was placed. False where every trim meeting at this vertex is a curve with no
   * geometry to read an end off -- then there is **no position at all**, reported as this
   * flag rather than as a plausible-looking `(0, 0, 0)` that a solver would take for a
   * node at the origin.
   */
  bool has_position;
} CadaclysmFemVertex;

#ifdef __cplusplus
extern "C" {
#endif // __cplusplus

/**
 * Why the last call failed, or null if none has.
 *
 * Borrowed, and good until the next call on this thread.
 *
 * # Safety
 * The returned pointer must not be freed or kept past the next call.
 */
const char *cadaclysm_last_error(void);

/**
 * The library's version, as `"0.1.0"`. Static; never freed.
 */
const char *cadaclysm_version(void);

/**
 * A colour's text as r, g, b in 0..1, into `out[0..3]`: `"#rgb"`, `"#rrggbb"`
 * (the `#` optional) or one of the 148 CSS colour names, any case. The one
 * parser every wrapper hands colour text to, so the forms are the same in each.
 * False, with [`cadaclysm_last_error`] saying why, for anything else.
 *
 * # Safety
 * `text` a NUL-terminated string; `out` room for three doubles.
 */
bool cadaclysm_parse_colour(const char *text, double *out);

/**
 * Open a CAD file, or a `.zip`, `.stpZ` or `.gz` holding one.
 *
 * `path` names the model. `schema` names the EXPRESS schema (`.exp`) it
 * conforms to, which only STEP and IFC need — they name one and cannot be
 * read without it. An IGES file, a `.brep` and a `.3dm` all say what they mean
 * in themselves, so pass null for those.
 *
 * **A `.zip` opens its shallowest readable member**, or the one
 * `options->pick` names, with the rest of the archive standing in for the
 * file's own directory — an `include <lib/box.scad>` inside the archive
 * finds the archive's own `lib/box.scad`. [`cadaclysm_source_name`] says
 * which member was chosen. A `.stpZ` (STEP-Z: the STEP file, zipped) is a
 * zip.
 *
 * **A `.gz` is read as the format named before it**: `part.step.gz` is
 * decompressed in memory and read as `.step`, with the `.gz`'s own directory
 * as its home; `bundle.zip.gz` opens as a zip. A bare `model.gz` is refused,
 * since it does not say what it holds.
 *
 * **An OpenSCAD program's `include <…>` and `use <…>` are resolved beside
 * it**: the reader is handed the file's own directory, so a library next to
 * the program is found the way OpenSCAD itself finds it (`OPENSCADPATH` is
 * searched after). A name nothing answers to is not fatal -- the rest of the
 * program still runs, as in the real tool -- but it is no longer silent
 * either: it appears at [`cadaclysm_diagnostic`] as `include not found: …`.
 * [`cadaclysm_open_memory`] has no directory to offer and resolves nothing,
 * reporting the same way.
 *
 * `options` says everything else — the coordinate space, the schemas, the
 * texture coordinates and colours. Pass null for every default, which keeps the
 * file's own axes and units and asks for nothing extra.
 *
 * Returns null on failure, with the reason at [`cadaclysm_last_error`].
 *
 * # Safety
 * `path` must be null or a valid null-terminated string, and `options` null or
 * a [`CadaclysmOpenOptions`] whose `size` it fills honestly. The returned handle
 * must be given back to [`cadaclysm_close`] exactly once.
 */
struct CadaclysmScene *cadaclysm_open(const char *path, const struct CadaclysmOpenOptions *options);

/**
 * Open a CAD file already in memory, or a `.zip`, `.stpZ` or `.gz` holding one.
 *
 * `format` names the kind as an extension would — `"step"`, `"ifc"`, `"igs"`,
 * `"brep"`, `"3dm"`, `"scad"`, `"sat"`, `"zip"`, `"stpz"`, `"step.gz"` — since
 * there is no file name to take it from. A leading dot is allowed and ignored.
 *
 * Those are examples rather than the whole list, which depends on the readers
 * this build was compiled with: [`cadaclysm_format_extensions`] is what it
 * actually reads, and the error returned when `format` is missing names every
 * one of them. Prefer either to a list written out by hand — this doc comment
 * carried one for a while that had gone stale.
 *
 * **`"zip"` opens its shallowest readable member**, or the one
 * `options->pick` names, with the rest of the archive standing in for the
 * missing directory a plain buffer would have none of.
 * [`cadaclysm_source_name`] says which member was chosen. `"stpz"` (STEP-Z,
 * the STEP file zipped) is a zip.
 *
 * **A gzip stream is named by what it holds, then `.gz`** — `"step.gz"` —
 * and is decompressed in memory and read as that; `"zip.gz"` opens a
 * gzipped zip. A bare `"gz"` is refused, since it does not say what it holds.
 *
 * `options` is as [`cadaclysm_open`] takes it, null included.
 *
 * # Safety
 * `bytes` must point to at least `length` readable bytes, `format` must be null
 * or a valid null-terminated string, and `options` null or a
 * [`CadaclysmOpenOptions`] whose `size` it fills honestly. The returned handle
 * must be given back to [`cadaclysm_close`] exactly once.
 */
struct CadaclysmScene *cadaclysm_open_memory(const uint8_t *bytes,
                                             size_t length,
                                             const char *format,
                                             const struct CadaclysmOpenOptions *options);

/**
 * Fill `options` with its `size` and every default.
 *
 * The alternative is a caller zeroing the struct themselves and setting `size`
 * by hand, which works and is one more thing to get wrong.
 *
 * **This is the one call the size rule does not protect.** [`cadaclysm_open`]
 * and [`cadaclysm_open_memory`] read only the fields `size` says are there, so
 * a caller built against an older header is safe against a newer library. This
 * function has no such input to read: it writes `sizeof(CadaclysmOpenOptions)`
 * bytes as *this library* knows that type, and a caller compiled against an
 * older, shorter header has only that many bytes of stack local to receive
 * them into. Its header must be at least as new as the library it links --
 * never call it after linking a newer library without rebuilding against its
 * header first. `unreal/Cadaclysm/build-rust.ps1` is what keeps the vendored
 * Unreal copy of the header in step with this crate's, for exactly this reason.
 *
 * # Safety
 * `options` must point at writable storage of at least
 * `sizeof(CadaclysmOpenOptions)` bytes, `sizeof` taken from a header at least
 * as new as this library -- see above.
 */
void cadaclysm_open_options_init(struct CadaclysmOpenOptions *options);

/**
 * Give a scene back. Null is accepted and does nothing.
 *
 * Everything borrowed from it — names, meshes, attribute text — is invalid
 * afterwards.
 *
 * # Safety
 * The handle must have come from [`cadaclysm_open`] or
 * [`cadaclysm_open_memory`] and not been closed already, and no accessor may
 * still be running on another thread.
 */
void cadaclysm_close(struct CadaclysmScene *scene);

/**
 * The archive member a scene was read from, or null for a plain file.
 *
 * What a viewer titles its window with: `cadaclysm_open` on a zip chose one
 * member, and this is the only way to learn which. Borrowed from the scene,
 * valid until [`cadaclysm_close`].
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`] or
 * [`cadaclysm_open_memory`].
 */
const char *cadaclysm_source_name(const struct CadaclysmScene *scene);

/**
 * How many parts it has, geometry or not.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_node_count(const struct CadaclysmScene *scene);

/**
 * How many parts nothing else contains.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_root_count(const struct CadaclysmScene *scene);

/**
 * One of them, or [`CADACLYSM_NONE`] past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_root(const struct CadaclysmScene *scene, uint32_t index);

/**
 * The schema the file named, or `""` for a format that names none.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; the result borrows
 * from it.
 */
const char *cadaclysm_schema(const struct CadaclysmScene *scene);

/**
 * What one length in the file is worth in metres, or 1 where it did not say.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 * The schema the file was actually read with, which is not always the one it named.
 *
 * A file declaring `IFC4X3_RC2` reads under `IFC4X3_ADD2` where that is what is
 * registered: a release candidate and the finished schema of the same version are the
 * same schema, and refusing the file over the suffix would lose a readable model. A
 * file whose declared schema nobody registered reads under whichever registered one
 * defines the entity types it actually contains, and only when it defines nearly all
 * of them.
 *
 * [`cadaclysm_schema`] keeps saying what the file said. The two differ exactly when a
 * substitution happened, so comparing them is how a caller finds out — and a caller
 * that wants to refuse substituted files has what it needs to.
 *
 * Null where the reader recorded none, which is every format that names no schema.
 * The pointer lives as long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_schema_read(const struct CadaclysmScene *scene);

/**
 * What one length unit in the file is worth in metres; `1` where the file did not say.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
double cadaclysm_metres_per_unit(const struct CadaclysmScene *scene);

/**
 * What the file declares about its own precision: its absolute tolerance (a length in the
 * file's own unit, beside [`cadaclysm_metres_per_unit`], whatever convention the scene was
 * opened into) into `*absolute` and its angular one (radians) into `*angular`, NaN for one it
 * does not declare -- a 3dm's units and tolerances, STEP's uncertainty, SAT's `resabs`, IGES's
 * resolution; other formats declare nothing. Each body read from the file carries a copy, which
 * the kernel's verbs given a tolerance of 0 or NaN work from. Either pointer may be null. False,
 * with nothing written, for a null scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `absolute` and `angular` each null
 * or room for one double.
 */
bool cadaclysm_tolerances(const struct CadaclysmScene *scene, double *absolute, double *angular);

/**
 * Everything the model covers, **in world coordinates**.
 *
 * The one figure here that is not in a part's own frame, because a bounding box
 * over the whole model has no other frame to be in. It is the union of exactly
 * what iterating the parts would draw: every part [`cadaclysm_node_can_mesh`]
 * answers true for, its extent carried through its own transform — the eight
 * corners, since a rotated box's corners are what reach furthest.
 *
 * **This meshes all of it**, being the only way to know how far it reaches.
 * A caller that has not the time should frame from the parts it has built.
 *
 * It meshes them the same way [`cadaclysm_realize_all`] does — across every
 * core — rather than one after another as reading the loop below would. The
 * loop is what asks for each node's bounds, and asking is what meshes it, so
 * left to itself it is a single-threaded realize wearing a different name: on
 * a 7,900-body assembly that was 50 seconds against the 5 the same work takes
 * threaded. Realizing up front costs nothing where a caller has already done
 * it, every node's mesh being cached behind a `OnceLock`.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmBounds cadaclysm_bounds(const struct CadaclysmScene *scene);

/**
 * [`cadaclysm_bounds`] in `double`: the same union box, unnarrowed.
 *
 * **This meshes all of it**, being the only way to know how far it reaches. A caller
 * that has not the time should frame from the parts it has built.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmBounds64 cadaclysm_bounds64(const struct CadaclysmScene *scene);

/**
 * The part containing this one, or [`CADACLYSM_NONE`] for a root.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_node_parent(const struct CadaclysmScene *scene, uint32_t node);

/**
 * How many parts this one contains directly.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_node_child_count(const struct CadaclysmScene *scene, uint32_t node);

/**
 * One of them, or [`CADACLYSM_NONE`] past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_node_child(const struct CadaclysmScene *scene, uint32_t node, uint32_t index);

/**
 * How far down the tree it sits, a root being zero. For indenting.
 *
 * Walked from the parent chain rather than stored — `CadDocument` keeps the
 * links and not the depth, and the answer is the same. The step count is
 * bounded by the node count, so a malformed cycle cannot spin here.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_node_depth(const struct CadaclysmScene *scene, uint32_t node);

/**
 * Its name, or null past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; the result borrows
 * from it.
 */
const char *cadaclysm_node_name(const struct CadaclysmScene *scene, uint32_t node);

/**
 * What the file calls it — an IFC type, an openNURBS class, a shape kind. Null
 * past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; the result borrows
 * from it.
 */
const char *cadaclysm_node_kind(const struct CadaclysmScene *scene, uint32_t node);

/**
 * What the file calls it — a STEP `#N`, an IFC GlobalId, a Rhino UUID — or its
 * position for a format with no such notion. Null past the end.
 *
 * A string rather than a number, because that is what the formats carry: a
 * `.3dm` object is named by a UUID and an IFC product by a 22-character
 * GlobalId, neither of which fits in a `uint64_t`. A caller matching ids
 * compares the text.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; the result borrows
 * from it.
 */
const char *cadaclysm_node_id(const struct CadaclysmScene *scene, uint32_t node);

/**
 * Its colour into `rgba`, returning whether the file gave one.
 *
 * Where it did not, `rgba` is left alone and the caller should use its own —
 * which is the honest answer, most STEP files carrying no colour at all.
 *
 * Its own colour where it has one, and the colour of the shape it draws
 * otherwise. Both halves matter: an occurrence that overrides its shape's
 * colour — the same window type in white on one storey and grey on the next —
 * must keep the override, while one that says nothing about colour should be
 * drawn in the colour of the geometry it actually puts on screen rather than
 * falling back to the caller's default beside identical parts that are
 * coloured. This is the same [`CadaclysmScene::shape_of`] hop
 * [`cadaclysm_node_mesh`] follows.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`], and `rgba` must be
 * null or point to four writable floats.
 */
bool cadaclysm_node_color(const struct CadaclysmScene *scene, uint32_t node, float *rgba);

/**
 * This node's **own** colour, and nothing inherited: true only where the node itself
 * carries one. [`cadaclysm_node_color`] answers "own, else the shape's" -- the colour to
 * draw -- and so cannot say which of the two it was. A renderer that treats a part with
 * no colour of its own differently (a mesh's per-vertex alpha is honoured only there)
 * asks this.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`], and `rgba` must be null or
 * point to four writable floats.
 */
bool cadaclysm_node_own_color(const struct CadaclysmScene *scene, uint32_t node, float *rgba);

/**
 * Where this part's geometry sits, as a 4x4 column-major matrix.
 *
 * A mesh is in its part's own frame; this carries it to world. Doubles, while
 * the mesh is floats, on purpose: a building at UTM coordinates baked into f32
 * world positions loses millimetres, where an f32 mesh about its own origin
 * under an f64 transform does not. It is also what lets one mesh be drawn at
 * many placements instead of being copied per placement.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out` must have
 * room for sixteen doubles. Writes the identity for a bad index.
 */
void cadaclysm_node_transform(const struct CadaclysmScene *scene, uint32_t node, double *out);

/**
 * How many drawings this document asks for.
 *
 * **Not the part count, and the difference is the point.** Most parts are structure and
 * draw nothing; a part that places a block draws everything inside that block; and a
 * block's members draw once per placement of it rather than once on their own account.
 * A caller that walks parts and asks each for a mesh draws a Rhino block's contents once,
 * at the definition's frame, and every placement of it not at all -- which is what
 * `instances.3dm` looked like: one tube where the file has six.
 *
 * So a renderer walks these, and asks [`cadaclysm_placement_geometry`] which part's mesh
 * each one draws and [`cadaclysm_placement_transform`] where to put it. Parts remain what
 * a *tree* is built from -- names, properties, hierarchy, selection.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_placement_count(const struct CadaclysmScene *scene);

/**
 * Which part's geometry this drawing draws.
 *
 * Ask that part for its mesh, edges or curves as usual. Two drawings of one shape name
 * the same part and so hand back the same pointers, which is what lets a caller upload it
 * once and draw it at both transforms.
 *
 * `CADACLYSM_NONE` for an index past [`cadaclysm_placement_count`].
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_placement_geometry(const struct CadaclysmScene *scene, uint32_t placement);

/**
 * What a click on this drawing should select.
 *
 * The placement rather than the shape it draws: the shape is somewhere else and is shared
 * with every sibling copy, so selecting it would light them all up.
 *
 * `CADACLYSM_NONE` for an index past [`cadaclysm_placement_count`].
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_placement_select(const struct CadaclysmScene *scene, uint32_t placement);

/**
 * Where this drawing sits, as a 4x4 column-major matrix.
 *
 * Already composed through every frame between the document's root and the drawing, so a
 * caller multiplies nothing itself. Doubles for the reason
 * [`cadaclysm_node_transform`] gives.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out` must have room for
 * sixteen doubles. Writes the identity for a bad index.
 */
void cadaclysm_placement_transform(const struct CadaclysmScene *scene,
                                   uint32_t placement,
                                   double *out);

/**
 * How many things the file said about this part.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_node_attribute_count(const struct CadaclysmScene *scene, uint32_t node);

/**
 * One of them, or an all-zero one past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; the strings in the
 * result borrow from it.
 */
struct CadaclysmAttribute cadaclysm_node_attribute(const struct CadaclysmScene *scene,
                                                   uint32_t node,
                                                   uint32_t index);

/**
 * The nodes matching `filter`, as indices into the scene's node list.
 *
 * The filter is a boolean expression over one node — `class == ON_Brep and
 * within(class == ON_Layer and name == Walls)`. Nine reserved words name the
 * node itself (`class`, `name`, `id`, `visible`, `geometry`, `index`, `depth`,
 * `children`, `instanced`); any other bare word is a property. Compare with
 * `== != < <= > >=`, `in (a, b, c)` or a case-insensitive regex with `~=`;
 * combine with `and`, `or`, `not` and parentheses; test the tree with
 * `within(e)`, `child_of(e)`, `has(e)`, `has_child(e)`, `instance_of(e)` and
 * `instanced_by(e)`, each taking a full expression of its own. Text comparison
 * folds case throughout. The full grammar and worked examples live in the
 * `query` module of the `cadaclysm-utils` Rust crate this links against.
 *
 * Returns the **total** number of matches and writes up to `capacity` of them
 * into `out`. Call once with `capacity = 0` and a null `out` to learn the size,
 * then again to fill a buffer. A filter that will not parse returns `0` with the
 * reason at [`cadaclysm_last_error`].
 *
 * **A `0` is ambiguous unless you check the error, errno-style.** Zero matches is
 * the common, legitimate outcome of a search — a typo'd filter must not look the
 * same as a filter that correctly found nothing, which is the one failure mode
 * this function exists to avoid. So this call — and only this one, not every
 * entry point in this library — clears [`cadaclysm_last_error`] to null before it
 * does anything else. With a valid `scene`, a `0` return paired with a null error
 * is a real empty result, and a `0` paired with a non-null error is a parse
 * failure. A null `scene` is the one case that does not fit this: like every
 * other accessor here, it is silently neutral rather than an error, so it too
 * returns `0` with a null error — that reflects a null handle, not a filter that
 * matched nothing, and is the caller's own bug to find rather than this
 * function's to report.
 *
 * The filter is compiled on every call. Parsing a short string is nothing beside
 * walking the tree, and a cache would need a lock, which the rule that every
 * accessor takes a `const` handle does not allow.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `filter` must be a
 * NUL-terminated UTF-8 string; `out` must be null or point to `capacity`
 * writable `u32`s.
 */
uint32_t cadaclysm_query(const struct CadaclysmScene *scene,
                         const char *filter,
                         uint32_t *out,
                         uint32_t capacity);

/**
 * Whether this part is drawn — whether it has geometry of its own to show.
 *
 * Asks for nothing to be built, and says nothing about whether it has been.
 * Most parts of a model are structure — an assembly, a storey, a layer — and
 * answer false.
 *
 * Geometry, not triangles: a part drawn as a *curve* — a `.3dm` curve object, a
 * STEP geometrically-bounded curve — answers true and gives an empty
 * [`cadaclysm_node_mesh`], having no surface to triangulate. A caller drawing
 * solids alone can pass over an empty mesh; one that wants the wireframe reads
 * `cadaclysm_node_curves`.
 *
 * True for a part that carries geometry of its own **and** for one that
 * instances a part that does: a shared shape is drawn at each of its
 * occurrences, and each occurrence is a part here. False for the shared shape
 * itself, which is drawn wherever its occurrences put it rather than at its own
 * frame. A caller that would rather upload each shape once and draw it at many
 * transforms asks `cadaclysm_node_instance_of` which parts share one.
 *
 * **A Rhino block instance is not currently drawn at its placements.** A
 * `.3dm` instance reference points at an `ON_InstanceDefinition`, which holds
 * its geometry in member nodes rather than carrying any of its own, and the
 * resolution here is a single hop — so it lands on the definition, finds no
 * geometry, and answers false. The block's members are still parts and are
 * still drawn, but once each and at the definition's own frame rather than at
 * every place the block was put. In `cube.3dm` that is seven placements drawn
 * nowhere. Every other instancing this ABI meets — an IFC occurrence of a
 * shared representation, a STEP component — resolves in that one hop and is
 * drawn at each placement.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
bool cadaclysm_node_can_mesh(const struct CadaclysmScene *scene, uint32_t node);

/**
 * Whether the file says this node should be shown when it is opened.
 *
 * **The file's opening state, not a live switch.** A caller that wants to open
 * a document the way its author left it hides what this reports false for; from
 * then on, what is shown is the caller's business. Nothing here changes, and
 * nothing else in this ABI consults it -- a hidden node still meshes, still has
 * bounds, and is still drawn by anything that ignores this.
 *
 * True where the format says nothing, which is most of them. Today only IGES
 * (an entity's blank status) and Rhino `.3dm` (an object or a layer switched
 * off) report otherwise; STEP's `invisibility` and IFC's
 * `IfcPresentationLayerWithStyle.LayerOn` are not read yet, so their documents
 * answer true throughout.
 *
 * **Not inherited.** A layer and its members each carry their own state, so a
 * caller hiding a subtree hides its root the way a scene graph already does.
 * Turning a layer back on then restores exactly the members the file had left
 * visible, which a flag folded together could not.
 *
 * True for a node index that does not exist, since a caller iterating past the
 * end should not be told the document is hiding things from it.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
bool cadaclysm_node_visible(const struct CadaclysmScene *scene, uint32_t node);

/**
 * Its triangles, **in their own frame** and **built now if they have not been**.
 *
 * [`cadaclysm_node_transform`] says where that frame sits in the world, and it
 * is always *this* part's transform — the one that places the triangles below.
 *
 * Where the part instances another, these are the instanced part's triangles,
 * in the instanced part's frame. Two occurrences of one shape therefore hand
 * back the **same pointers** and two different transforms, which is what lets a
 * caller upload the mesh once. Asking the shared shape itself for its mesh
 * gives the same answer again.
 *
 * The pointers borrow from the scene and are good until it is closed; asking
 * twice costs nothing the second time.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]. The pointers in
 * the result must not be freed, nor read past the counts beside them, nor used
 * after [`cadaclysm_close`].
 */
struct CadaclysmMesh cadaclysm_node_mesh(const struct CadaclysmScene *scene, uint32_t node);

/**
 * This part's lightmap coordinates: two floats a vertex, in 0..1, aligned with
 * [`cadaclysm_node_mesh`]'s vertices -- the same count, the same order, the same
 * instancing (two occurrences of one shape hand back the same pointer). A second
 * texture coordinate set for baking light: one chart per B-rep face, packed without
 * overlap, two texels apart at the resolution asked for.
 *
 * Null, with `*out_vertex_count` set to 0, unless the scene was opened with a
 * non-zero `CadaclysmOpenOptions.lightmap_resolution` *and* this part's mesh came
 * from a B-rep the reader charts (STEP today); a part that arrived as triangles has
 * no faces to chart. Null for a B-rep part means its charts did not fit at that
 * resolution. `out_vertex_count` may be null.
 *
 * Not a field of [`CadaclysmMesh`] because that struct is returned by value: a field
 * added to it moves its layout under every caller already compiled.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out_vertex_count` null or
 * writable. The pointer is good until [`cadaclysm_close`] and must not be freed.
 */
const float *cadaclysm_node_mesh_lightmap_uvs(const struct CadaclysmScene *scene,
                                              uint32_t node,
                                              uint32_t *out_vertex_count);

/**
 * [`cadaclysm_node_mesh`], with its positions taken about a point near the part rather
 * than about the file's origin, and that point written to `out_anchor` as three doubles.
 *
 * **A position far from the origin does not survive `float`.** The float's step is 0.06
 * at a million and a quarter of a unit at a survey grid's 2.6 million, so a building on
 * its site in metres, handed over in file coordinates, arrives with every vertex snapped
 * to that grid. Taken about a point near the part the same triangles round at the part's
 * own size instead: each position is the mesh's less the anchor, subtracted in `double`
 * before it is rounded. Normals, texture coordinates, colours and indices are not
 * positions and are exactly [`cadaclysm_node_mesh`]'s; the coarser index lists over
 * these same vertices come from [`cadaclysm_node_mesh_lod_anchored`].
 *
 * The anchor is the centre of the mesh's own box, in the same frame as the triangles
 * (the instanced part's, where the part instances another), so a caller puts it back as
 * a translation composed in `double` -- the part's point is `anchor + p` -- and what
 * reaches the GPU stays small. Two occurrences of one shape hand back the same pointers
 * and the same anchor.
 *
 * Empty, and writing three zeros, exactly where [`cadaclysm_node_mesh`] is empty.
 * `out_anchor` may be null. Built and kept on its own the first time it is asked for, so
 * a caller wanting only this form never pays for the other.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out_anchor` must be null or
 * point to space for three doubles. The pointers in the result are good until
 * [`cadaclysm_close`], as with [`cadaclysm_node_mesh`].
 */
struct CadaclysmMesh cadaclysm_node_mesh_anchored(const struct CadaclysmScene *scene,
                                                  uint32_t node,
                                                  double *out_anchor);

/**
 * This part's triangles in `double`: [`cadaclysm_node_mesh`]'s own mesh, lent rather
 * than narrowed -- see [`CadaclysmMesh64`], and its note on forgetting. In the part's own
 * frame, built now if it has not been; an instance lends the mesh of the shape it
 * instances, the same pointers. All-null for a part with nothing to mesh.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]. The pointers must not be
 * freed, nor read past the counts, nor used after [`cadaclysm_close`] or
 * [`cadaclysm_forget_meshes`].
 */
struct CadaclysmMesh64 cadaclysm_node_mesh64(const struct CadaclysmScene *scene, uint32_t node);

/**
 * About how many triangles [`cadaclysm_node_mesh`] would give for this part,
 * **without building it** -- for a caller sizing a budget before it meshes:
 * what to skip, what to take at a coarser level, how much memory a scene
 * will want. Follows the same [`CadaclysmScene::shape_of`] hop the mesh
 * does, so an instance answers for what it draws.
 *
 * **An estimate, from the reader's own knowledge of the part.** A b-rep
 * (STEP, ACIS, OCCT `.brep`, an IGES trimmed surface, a Rhino brep
 * without a render mesh) is counted the way its mesher will count it -- the
 * same trims, the same grid stations -- and lands within a few tens of
 * percent of the mesh; an untrimmed IGES patch is its grid, exact; a stored
 * or already-evaluated mesh (a `.brep` file's triangulation, a Rhino mesh or
 * render mesh, an OpenSCAD model, a mesh built by an earlier call) is exact;
 * an IFC product is exact for its extrusions and within a weld for its
 * faceted parts. `-1` where the reader cannot say without doing the work --
 * a Rhino extrusion or SubD -- and for a node that draws nothing. A caller
 * summing a document treats `-1` as unknown, not as zero.
 *
 * Cheap next to meshing but not free: a STEP body is built as a b-rep to be
 * counted, a tenth or so of meshing it.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
int64_t cadaclysm_node_triangle_estimate(const struct CadaclysmScene *scene, uint32_t node);

/**
 * A coarse mesh over this part's surfaces, for the things that need triangles and not a
 * picture. All five pointers borrow from the scene.
 *
 * **What it is for.** A part drawn from its surfaces -- see [`cadaclysm_realize_meshes`]
 * -- has no triangles, and under ray tracing it is simply absent: it casts no traced
 * shadow, does not occlude or bounce Lumen's light, and has no distance field. Everything
 * that traces wants triangles, and nothing that traces wants *good* ones. This grids each
 * face `cells` by `cells` over its trim window, keeps a cell whose centre lies inside the
 * trims, and lays two triangles across it -- no welding, no chord error, a hole smaller
 * than a cell vanishes. Never drawn; a consumer feeds it to its acceleration structure and
 * its distance field and leaves the picture to [`cadaclysm_node_surfaces`].
 *
 * In the space everything else is in, like [`cadaclysm_node_mesh`] -- a mesh converts like
 * any other, where the surfaces it came from do not.
 *
 * **Built once per part, at the first `cells` asked for.** A later call with another
 * `cells` hands back what was built; a consumer that wants two densities wants two scenes.
 * Empty for a part with no surfaces, or for `cells` of zero.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmMesh cadaclysm_node_surface_proxy_mesh(const struct CadaclysmScene *scene,
                                                       uint32_t node,
                                                       uint32_t cells);

/**
 * The extent of the geometry this part draws, **in that geometry's own
 * frame**, building it if it has not been built. Carry it through
 * [`cadaclysm_node_transform`] for world coordinates, exactly as with the mesh
 * it bounds — and through the same indirection, so a part that instances
 * another is bounded by what it actually draws.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmBounds cadaclysm_node_bounds(const struct CadaclysmScene *scene, uint32_t node);

/**
 * [`cadaclysm_node_bounds`] in `double`.
 *
 * # Safety
 * As [`cadaclysm_node_bounds`].
 */
struct CadaclysmBounds64 cadaclysm_node_bounds64(const struct CadaclysmScene *scene, uint32_t node);

/**
 * The extent of what this part draws **under a placement**, for a part drawn from
 * its surfaces: every sample the bounds are taken from is carried through the
 * document's convention and then `placement` -- sixteen doubles, column-major, as
 * [`cadaclysm_placement_transform`] writes them -- before it is boxed. The box of the
 * placed surfaces, in the placement's target frame: the same space the placed mesh
 * would be in, the convention included, since the surfaces alone are handed over
 * unconverted (see [`cadaclysm_surface_matrix`]) and a placement acts on converted
 * points.
 *
 * **Not the placed box of the surfaces.** A caller with only [`cadaclysm_node_bounds`]
 * carries its eight corners through the placement, and the box of a rotated box is
 * bigger than the box of the rotated points: by 8% on an assembly of rotated parts,
 * with the centre off by 4% of the diagonal, against the box the mesh path finds
 * from its placed vertices. This closes that gap for the surface path.
 *
 * Builds the surfaces if they are not built, which a part drawn from them already
 * has. All zeros for a part with no surfaces -- a caller then places the corners of
 * [`cadaclysm_node_bounds`] as before.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `placement` must be null
 * (the identity) or point at sixteen doubles.
 */
struct CadaclysmBounds cadaclysm_node_bounds_placed(const struct CadaclysmScene *scene,
                                                    uint32_t node,
                                                    const double *placement);

/**
 * [`cadaclysm_node_bounds_placed`] in `double`.
 *
 * # Safety
 * As [`cadaclysm_node_bounds_placed`].
 */
struct CadaclysmBounds64 cadaclysm_node_bounds_placed64(const struct CadaclysmScene *scene,
                                                        uint32_t node,
                                                        const double *placement);

/**
 * The collision body for what this node draws, **building its mesh if it has not
 * been built** -- the same cost [`cadaclysm_node_bounds`] already carries.
 *
 * `hull_budget` is the most triangles a hull may have; zero asks for
 * `CADACLYSM_UNITY_HULL_LIMIT`. It is **not** clamped to it: how closely a hull
 * should follow its part is a trade against simulation cost and belongs to
 * whoever is building the game -- Unreal's `FKConvexElem` has no cap at all. A
 * hull above the limit cannot be used as a Unity convex `MeshCollider`, which
 * hard-fails there.
 *
 * Set `out->size` to `sizeof(CadaclysmCollision)` before calling. Returns false,
 * writing nothing, for a null scene, an unknown node, one that draws nothing, or
 * an `out` too small to hold the fields this build writes.
 *
 * The body is cached per node and per budget, so asking twice costs one fit.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out` must be null or
 * point to at least `out->size` writable bytes.
 */
bool cadaclysm_node_collision(const struct CadaclysmScene *scene,
                              uint32_t node,
                              uint32_t hull_budget,
                              struct CadaclysmCollision *out);

/**
 * The convex hull for what this node draws, or all nulls where its shape is not
 * a hull. Builds the node's mesh if it has not been built.
 *
 * The pointers borrow from the scene and are good until it is closed **or until
 * this node is asked for a different `hull_budget`**, which refits it and frees
 * what the previous call returned. A caller that holds hulls should hold one
 * budget.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]. The pointers must not
 * be freed, nor read past the counts beside them, nor used after
 * [`cadaclysm_close`].
 */
struct CadaclysmCollisionHull cadaclysm_node_collision_hull(const struct CadaclysmScene *scene,
                                                            uint32_t node,
                                                            uint32_t hull_budget);

/**
 * The part whose geometry this one is a placement of, or `CADACLYSM_NONE`.
 *
 * The point of handing meshes over in their own frame: a shell placed seventy-
 * four times is one mesh and seventy-four transforms, and this is how a caller
 * knows to upload the buffer once.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_node_instance_of(const struct CadaclysmScene *scene, uint32_t node);

/**
 * What a click on this part's geometry should select — itself, usually.
 *
 * A format that hangs geometry on a child of the object it belongs to (IFC: a
 * representation item under its product) points the child back at the object,
 * so picking the shape selects the thing while the shape stays a part of its
 * own to inspect.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_node_select_as(const struct CadaclysmScene *scene, uint32_t node);

/**
 * What this part's geometry was before it was triangles — `"brep"`, `"mesh"`,
 * `"csg"`. A `.3dm` holds several kinds side by side and a native mesh calling
 * itself a brep is a plain lie, so this is per part rather than per file.
 *
 * Follows the same [`CadaclysmScene::shape_of`] hop [`cadaclysm_node_mesh`]
 * does, and describes the geometry actually handed back: an occurrence carries
 * none of its own, so asking it directly gets the document-wide default rather
 * than the truth. On `LargeBuilding.ifc` that was wrong for 58 of the 85
 * occurrences — one said `"brep"` over an `"extrusion"`.
 *
 * Null for a part that draws nothing, since there is then no geometry to have
 * come from anything, exactly as [`cadaclysm_node_mesh`] is empty there.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; the string borrows
 * from it.
 */
const char *cadaclysm_node_generator(const struct CadaclysmScene *scene, uint32_t node);

/**
 * The same, as a function, for a caller that binds to symbols rather than to a
 * header.
 */
uint32_t cadaclysm_lod_levels(void);

/**
 * A part's triangles at a coarser level of detail.
 *
 * `level` 0 is the mesh itself and gives exactly what [`cadaclysm_node_mesh`]
 * does; 1 up to [`CADACLYSM_LOD_LEVELS`] are progressively coarser, each about
 * a quarter of the triangles of the one before. Past that is an empty mesh.
 *
 * **Every level shares the level-0 vertices.** `positions`, `normals` and
 * `uvs` are the same pointers and the same `vertex_count` at every level --
 * only `indices` and `index_count` differ. A caller uploads the vertices once
 * and switches level by drawing a different range, which is what the levels
 * are built the way they are to allow: see `cadaclysm-lod`, which collapses
 * each edge onto an endpoint it already had rather than to a new point.
 *
 * `vertex_count` is therefore *not* how many vertices this level uses. It is
 * how many the buffer holds. A coarse level uses a subset and names them by
 * their original index.
 *
 * Simplifying a body costs about what meshing it did, and happens on the first
 * ask for that part. A caller wanting the whole document coarsened should ask
 * across threads, as it would mesh it.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmMesh cadaclysm_node_mesh_lod(const struct CadaclysmScene *scene,
                                             uint32_t node,
                                             uint32_t level);

/**
 * [`cadaclysm_node_mesh_lod`] over the vertices of [`cadaclysm_node_mesh_anchored`]: the
 * same index lists, addressing positions taken about a point near the part, and that
 * point written to `out_anchor` as three doubles. Level 0 is
 * [`cadaclysm_node_mesh_anchored`] itself.
 *
 * **For a caller that draws the anchored vertices and switches level by index range.**
 * Asking the plain [`cadaclysm_node_mesh_lod`] for the index lists would narrow the
 * file-frame positions as well, only to hand back a pointer to them the caller never
 * reads -- a second copy of every vertex, held until the scene closes.
 *
 * Empty, and writing three zeros, wherever [`cadaclysm_node_mesh_lod`] is empty.
 * `out_anchor` may be null.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out_anchor` must be null or
 * point to space for three doubles.
 */
struct CadaclysmMesh cadaclysm_node_mesh_lod_anchored(const struct CadaclysmScene *scene,
                                                      uint32_t node,
                                                      uint32_t level,
                                                      double *out_anchor);

/**
 * How far a level moved the surface, in the scene's own units — 0 at level 0,
 * and 0 for a level that does not exist.
 *
 * **This is what a renderer should choose levels by**, rather than by how large
 * a part is on screen. Size says nothing about whether coarsening would show: a
 * smooth cylinder loses three quarters of its triangles without moving its
 * surface a thousandth of its radius, and a part covered in small features
 * cannot lose one without it being visible. Projected through the view, this
 * number is how many pixels wrong the level would look — which is the question
 * actually being asked.
 *
 * Measured on a radius-10 sphere: 0.027 at the first level, 0.203 at the
 * second, 1.606 at the third.
 *
 * Building the levels is what measures this, so the first call for a part pays
 * for them exactly as [`cadaclysm_node_mesh_lod`] does.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
float cadaclysm_node_lod_error(const struct CadaclysmScene *scene, uint32_t node, uint32_t level);

/**
 * How many things this file held that the reader could not build.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_diagnostic_count(const struct CadaclysmScene *scene);

/**
 * One of them, or null past the end. Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_diagnostic(const struct CadaclysmScene *scene, uint32_t index);

/**
 * The diagnostics as structured JSON: `[{"level", "code", "message", "faces",
 * "edges", "nodes"}]`, one object per [`cadaclysm_diagnostic`] in the same order,
 * its `message` that line unchanged. The readers write their lines as prose, so
 * `level` (`"info"` or `"warning"`; a reader that fails gives no scene) and `code`
 * are read off the words: `"assumed_unit"`, `"unread"`, `"dropped"`, `"unbuilt"`,
 * `"schema"`, `"assumed"` or `"note"` (see `cadaclysm::diagnostics::classify`).
 * `faces`, `edges` and `nodes` are empty. Null for a null scene; otherwise
 * borrowed from the scene, built on the first call.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_diagnostics_json(const struct CadaclysmScene *scene);

/**
 * How many things **meshing** has complained about so far.
 *
 * [`cadaclysm_diagnostic`] answers for the *parse*: a fixed list, settled the
 * moment the file was read, of what the reader could not build. This answers
 * for the tessellation, which is a different question asked of a different
 * stage — a face whose boundary encloses no region is perfectly well parsed
 * and simply cannot be meshed.
 *
 * **It reports on what has been meshed, and meshing is lazy**, so this is
 * empty until something has asked for geometry and grows as more is asked
 * for. Call it after [`cadaclysm_realize_all`], or after meshing whatever
 * parts matter; calling it straight after [`cadaclysm_open`] is asking what
 * meshing found before any has happened, and the honest answer to that is
 * none.
 *
 * Each call takes a fresh reading. **That invalidates every pointer the last
 * one handed out** through [`cadaclysm_geometry_diagnostic`] — the only place
 * in this ABI where a borrow ends before the scene does, and it is why the
 * count is what refreshes rather than some separate call a caller could
 * forget stands between them. Read the count, then read the strings, then
 * stop using them before asking again.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_geometry_diagnostic_count(const struct CadaclysmScene *scene);

/**
 * One of them, or null past the end.
 *
 * Borrows from the scene, and only until the next
 * [`cadaclysm_geometry_diagnostic_count`] — see there.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_geometry_diagnostic(const struct CadaclysmScene *scene, uint32_t index);

/**
 * How many kinematic links the file describes: rigid bodies of a mechanism, each moving
 * the nodes [`cadaclysm_link_node`] lists. 0 for a file that records no mechanism, which
 * is every format but STEP today.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_link_count(const struct CadaclysmScene *scene);

/**
 * A link's name as the file gives it, or null past the end. Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_link_name(const struct CadaclysmScene *scene, uint32_t link);

/**
 * How many nodes a link moves: the topmost node of each subtree it owns, so moving
 * them moves everything under them. 0 past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_link_node_count(const struct CadaclysmScene *scene, uint32_t link);

/**
 * One of them, in ascending node order, or [`CADACLYSM_NONE`] past either end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_link_node(const struct CadaclysmScene *scene, uint32_t link, uint32_t index);

/**
 * How many joints the file's mechanism has: connections between two links. Topology
 * only; how a joint moves is not read yet.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_joint_count(const struct CadaclysmScene *scene);

/**
 * A joint's name as the file gives it, or null past the end. Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_joint_name(const struct CadaclysmScene *scene, uint32_t joint);

/**
 * The link a joint starts at, as an index for [`cadaclysm_link_name`] and
 * [`cadaclysm_link_node`], or [`CADACLYSM_NONE`] past the end. The file's order, not
 * parent and child: a mechanism may be a network with loops.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_joint_start(const struct CadaclysmScene *scene, uint32_t joint);

/**
 * The link a joint ends at, as [`cadaclysm_joint_start`] gives its other end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_joint_end(const struct CadaclysmScene *scene, uint32_t joint);

/**
 * The joint's pair kind (a [`CadaclysmPairKind`] value), or -1 when the joint has no
 * pair or the index is out of range.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
int32_t cadaclysm_joint_pair_kind(const struct CadaclysmScene *scene, uint32_t joint);

/**
 * For [`CadaclysmPairKind::CADACLYSM_PAIR_OTHER`]: the pair's entity type name
 * (`"CAM_PAIR"`; `"GEAR_PAIR"` and `"RACK_AND_PINION_PAIR"` for a gear and a rack and
 * pinion, which read as other here -- [`cadaclysm_joint_pair_kind_name`] tells them
 * apart by name); null otherwise. Borrowed, lives as long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_joint_pair_type(const struct CadaclysmScene *scene, uint32_t joint);

/**
 * The pair's kind by name, the kind table's own (`"revolute"`, ..., `"gear"`,
 * `"rack_and_pinion"`; `"low_order"` and `"other"` for the two kinds with no table
 * name): finer than [`cadaclysm_joint_pair_kind`], which reads a gear and a rack and
 * pinion as `CADACLYSM_PAIR_OTHER` and is unchanged. Null when the joint has no pair
 * or the index is out of range. Borrowed, lives as long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_joint_pair_kind_name(const struct CadaclysmScene *scene, uint32_t joint);

/**
 * The pair's own parameters, in the order `pair_with` takes them: `screw` its
 * pitch (1 value), `rack_and_pinion` its pinion radius (1), `gear` its first radius,
 * second radius, signed ratio (second over first), bevel and helical angle (always
 * 5, the last two 0 where `pair_with` was given only the first three); no other kind
 * has any. Returns how many the pair has -- 0 for a joint with no pair
 * or a bad index -- and writes at most `capacity` of them to `out`, so a capacity of
 * 0 (with `out` null) just asks the count.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out` null or room for
 * `capacity` doubles.
 */
size_t cadaclysm_joint_pair_parameters(const struct CadaclysmScene *scene,
                                       uint32_t joint,
                                       double *out,
                                       size_t capacity);

/**
 * For [`CadaclysmPairKind::CADACLYSM_PAIR_SCREW`]: its pitch (length per revolution,
 * in the scene's units); NaN otherwise.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
double cadaclysm_joint_pair_pitch(const struct CadaclysmScene *scene, uint32_t joint);

/**
 * The pair's two contact frames as sixteen column-major doubles each
 * ([`cadaclysm_node_transform`]'s layout). False, writing nothing, when the joint has
 * no pair. Either out pointer may be null.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out_start` and
 * `out_end`, where not null, must have room for sixteen doubles each.
 */
bool cadaclysm_joint_pair_frames(const struct CadaclysmScene *scene,
                                 uint32_t joint,
                                 double *out_start,
                                 double *out_end);

/**
 * How many degrees of freedom the joint's pair has. 0 for a joint with no pair.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_joint_freedom_count(const struct CadaclysmScene *scene, uint32_t joint);

/**
 * One of a pair's freedoms, in the reader's per-kind order. False when `out` is null
 * or the index is out of range.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null,
 * must point to a writable [`CadaclysmFreedom`].
 */
bool cadaclysm_joint_freedom(const struct CadaclysmScene *scene,
                             uint32_t joint,
                             uint32_t index,
                             struct CadaclysmFreedom *out);

/**
 * How many named mechanism states the file records. 0 for a file with no mechanism.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_state_count(const struct CadaclysmScene *scene);

/**
 * A state's name as the file gives it, or null past the end. Borrowed, lives as long
 * as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_state_name(const struct CadaclysmScene *scene, uint32_t state);

/**
 * How many rows (joints set) the state has.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_state_value_count(const struct CadaclysmScene *scene, uint32_t state);

/**
 * Row `row` of state `state`: writes its joint index to `*joint`
 * ([`CADACLYSM_NONE`] out of range), writes up to `capacity` values to `values`, and
 * returns how many values the row has. Pass capacity 0 to ask the count.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `joint`, where not null,
 * must be writable; `values`, where not null, must have room for `capacity` doubles.
 */
uint32_t cadaclysm_state_value(const struct CadaclysmScene *scene,
                               uint32_t state,
                               uint32_t row,
                               uint32_t *joint,
                               double *values,
                               uint32_t capacity);

/**
 * How many motion sequences (`INTERPOLATED_CONFIGURATION_SEQUENCE`) the file records.
 * 0 for a file with none.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_sequence_count(const struct CadaclysmScene *scene);

/**
 * A sequence's name -- its representation's, `name #2` and on for a representation's
 * further sequences -- or null past the end. Borrowed, lives as long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_sequence_name(const struct CadaclysmScene *scene, uint32_t sequence);

/**
 * Whether the sequence returns to its first segment (its last segment is not
 * discontinuous). False past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
bool cadaclysm_sequence_closed(const struct CadaclysmScene *scene, uint32_t sequence);

/**
 * Seconds per unit of the sequence's parameter where the file states a time unit;
 * 0 where it states none (read the parameter as seconds) and past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
double cadaclysm_sequence_seconds_per_unit(const struct CadaclysmScene *scene, uint32_t sequence);

/**
 * How many segments the sequence has (at least two). 0 past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_sequence_segment_count(const struct CadaclysmScene *scene, uint32_t sequence);

/**
 * Segment `segment` of sequence `sequence`: its state's index into the scene's states,
 * its parameter, and how the motion leaves it (a [`CadaclysmInterpolation`]). Each out
 * pointer may be null. False, with nothing written, past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; each out pointer, where not
 * null, must be writable.
 */
bool cadaclysm_sequence_segment(const struct CadaclysmScene *scene,
                                uint32_t sequence,
                                uint32_t segment,
                                uint32_t *state,
                                double *t,
                                uint32_t *interpolation);

/**
 * How many work schedules (`IfcWorkSchedule`) the file records. 0 for a file with none.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_schedule_count(const struct CadaclysmScene *scene);

/**
 * A schedule's name (else its identification, else `schedule #k`), or null past the end.
 * Borrowed, lives as long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_schedule_name(const struct CadaclysmScene *scene, uint32_t s);

/**
 * A schedule's identification ("" where none), or null past the end. Borrowed, lives as
 * long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_schedule_identification(const struct CadaclysmScene *scene, uint32_t s);

/**
 * A schedule's kind, a [`CadaclysmScheduleKind`]. `CADACLYSM_SCHEDULE_NOTDEFINED` past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_schedule_kind(const struct CadaclysmScene *scene, uint32_t s);

/**
 * The text of a user-defined schedule kind (`CADACLYSM_SCHEDULE_OTHER`); "" for every
 * other kind; null past the end. Borrowed, lives as long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_schedule_kind_name(const struct CadaclysmScene *scene, uint32_t s);

/**
 * The schedule's start, in seconds since 1970-01-01T00:00, written to `out`. False, with
 * nothing written, where the file gives none or past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable.
 */
bool cadaclysm_schedule_start(const struct CadaclysmScene *scene, uint32_t s, double *out);

/**
 * The schedule's finish, as [`cadaclysm_schedule_start`].
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable.
 */
bool cadaclysm_schedule_finish(const struct CadaclysmScene *scene, uint32_t s, double *out);

/**
 * How many tasks schedule `s` has, in file order. 0 past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_task_count(const struct CadaclysmScene *scene, uint32_t s);

/**
 * A task's name, or null past the end. Borrowed, lives as long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_task_name(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

/**
 * A task's identification ("" where none), or null past the end. Borrowed, lives as long
 * as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_task_identification(const struct CadaclysmScene *scene,
                                          uint32_t s,
                                          uint32_t t);

/**
 * A task's kind, a [`CadaclysmTaskKind`]. `CADACLYSM_TASK_NOTDEFINED` past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_task_kind(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

/**
 * The text of a user-defined task kind (`CADACLYSM_TASK_OTHER`); "" for every other kind;
 * null past the end. Borrowed, lives as long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_task_kind_name(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

/**
 * A task's status as the file writes it ("" where none), or null past the end. Borrowed,
 * lives as long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_task_status(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

/**
 * Whether the task is a milestone. False past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
bool cadaclysm_task_milestone(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

/**
 * The summary task nesting task `t`, an index into the same schedule's tasks, written to
 * `out`. False, with nothing written, for a top-level task or past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable.
 */
bool cadaclysm_task_parent(const struct CadaclysmScene *scene,
                           uint32_t s,
                           uint32_t t,
                           uint32_t *out);

/**
 * Every date of a task. False, with nothing written, past the end; nothing written when
 * `out` is NULL.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable.
 */
bool cadaclysm_task_time(const struct CadaclysmScene *scene,
                         uint32_t s,
                         uint32_t t,
                         struct CadaclysmTaskTime *out);

/**
 * How many nodes task `t` builds or removes. 0 past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_task_node_count(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

/**
 * The nodes task `t` builds or removes (sorted, no repeats), written to `out`. Returns the
 * full count; writes `min(count, capacity)` of them, and nothing when `out` is NULL. 0
 * past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable for `capacity` values.
 */
uint32_t cadaclysm_task_nodes(const struct CadaclysmScene *scene,
                              uint32_t s,
                              uint32_t t,
                              uint32_t *out,
                              uint32_t capacity);

/**
 * How many task links (`IfcRelSequence`) schedule `s` has, in file order. 0 past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_task_link_count(const struct CadaclysmScene *scene, uint32_t s);

/**
 * Link `l` of schedule `s`: the predecessor and successor (indices into the schedule's
 * tasks), its kind (a [`CadaclysmLinkKind`]) and its time lag in seconds, `has_lag` saying
 * whether the file gives one. Each out pointer may be null. False, with nothing written,
 * past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; each out pointer, where not
 * null, must be writable.
 */
bool cadaclysm_task_link(const struct CadaclysmScene *scene,
                         uint32_t s,
                         uint32_t l,
                         uint32_t *from,
                         uint32_t *to,
                         uint32_t *kind,
                         double *lag,
                         bool *has_lag);

/**
 * The text of a user-defined link kind (`CADACLYSM_LINK_OTHER`); "" for every other kind;
 * null past the end. Borrowed, lives as long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_task_link_kind_name(const struct CadaclysmScene *scene,
                                          uint32_t s,
                                          uint32_t l);

/**
 * What each element schedule `s` names is doing on `date` (seconds since
 * 1970-01-01T00:00) under `dates` (a [`CadaclysmDates`]), in node order. Returns the full
 * count; writes `min(count, capacity)` states, and nothing when `out` is NULL. Returns -1,
 * with [`cadaclysm_last_error`] set, for no such schedule, a `date` that is not finite or
 * any other `dates`.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable for `capacity` states.
 */
int64_t cadaclysm_schedule_at(const struct CadaclysmScene *scene,
                              uint32_t s,
                              double date,
                              uint32_t dates,
                              struct CadaclysmElementState *out,
                              uint32_t capacity);

/**
 * How many work calendars (`IfcWorkCalendar`) the file records, in file order. 0 for a
 * file with none.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_calendar_count(const struct CadaclysmScene *scene);

/**
 * A calendar's name (else its identification, else `calendar #k`), or null past the end.
 * Borrowed, lives as long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_calendar_name(const struct CadaclysmScene *scene, uint32_t c);

/**
 * A calendar's identification ("" where none), or null past the end. Borrowed, lives as
 * long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_calendar_identification(const struct CadaclysmScene *scene, uint32_t c);

/**
 * A calendar's kind, a [`CadaclysmCalendarKind`]. `CADACLYSM_CALENDAR_NOTDEFINED` past the
 * end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_calendar_kind(const struct CadaclysmScene *scene, uint32_t c);

/**
 * The text of a user-defined calendar kind (`CADACLYSM_CALENDAR_OTHER`, the calendar's
 * ObjectType); "" for every other kind; null past the end. Borrowed, lives as long as the
 * scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_calendar_kind_name(const struct CadaclysmScene *scene, uint32_t c);

/**
 * How many working times calendar `c` has, in file order. 0 past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_calendar_working_count(const struct CadaclysmScene *scene, uint32_t c);

/**
 * How many exception (non-working) times calendar `c` has, in file order. 0 past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_calendar_exception_count(const struct CadaclysmScene *scene, uint32_t c);

/**
 * Work time `w` of calendar `c`: one of its exceptions when `exception`, else one of its
 * working times. False, with nothing written, past the end; nothing written when `out` is
 * NULL.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable.
 */
bool cadaclysm_calendar_work_time(const struct CadaclysmScene *scene,
                                  uint32_t c,
                                  bool exception,
                                  uint32_t w,
                                  struct CadaclysmWorkTime *out);

/**
 * A work time's name ("" where none), or null past the end. `exception` picks the list as
 * [`cadaclysm_calendar_work_time`] does. Borrowed, lives as long as the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
const char *cadaclysm_calendar_work_time_name(const struct CadaclysmScene *scene,
                                              uint32_t c,
                                              bool exception,
                                              uint32_t w);

/**
 * A work time's pattern's days of the month (1..=31, sorted), written to `out`. Returns
 * the full count; writes `min(count, capacity)` of them, and nothing when `out` is NULL. 0
 * past the end or without a pattern.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable for `capacity` values.
 */
uint32_t cadaclysm_calendar_work_time_days(const struct CadaclysmScene *scene,
                                           uint32_t c,
                                           bool exception,
                                           uint32_t w,
                                           uint8_t *out,
                                           uint32_t capacity);

/**
 * A work time's pattern's weekdays (1 = Monday ..= 7 = Sunday, sorted), as
 * [`cadaclysm_calendar_work_time_days`].
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable for `capacity` values.
 */
uint32_t cadaclysm_calendar_work_time_weekdays(const struct CadaclysmScene *scene,
                                               uint32_t c,
                                               bool exception,
                                               uint32_t w,
                                               uint8_t *out,
                                               uint32_t capacity);

/**
 * A work time's pattern's months (1..=12, sorted), as [`cadaclysm_calendar_work_time_days`].
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable for `capacity` values.
 */
uint32_t cadaclysm_calendar_work_time_months(const struct CadaclysmScene *scene,
                                             uint32_t c,
                                             bool exception,
                                             uint32_t w,
                                             uint8_t *out,
                                             uint32_t capacity);

/**
 * A work time's pattern's time periods, each a (start, end) pair in seconds after
 * midnight, in file order, written to `out` as `[start0, end0, start1, ...]`. Returns the
 * full count of pairs; writes `min(count, capacity)` pairs, and nothing when `out` is
 * NULL. 0 past the end, without a pattern, or for an all-day pattern.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable for `2 * capacity` doubles.
 */
uint32_t cadaclysm_calendar_work_time_periods(const struct CadaclysmScene *scene,
                                              uint32_t c,
                                              bool exception,
                                              uint32_t w,
                                              double *out,
                                              uint32_t capacity);

/**
 * The work calendar task `t` works on, an index for the `cadaclysm_calendar_*` calls,
 * written to `out`. False, with nothing written, for a task with no calendar or past the
 * end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable.
 */
bool cadaclysm_task_calendar(const struct CadaclysmScene *scene,
                             uint32_t s,
                             uint32_t t,
                             uint32_t *out);

/**
 * Whether a task's duration is elapsed or working time, a [`CadaclysmDurationKind`].
 * `CADACLYSM_DURATION_UNSET` where the file gives none, and past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_task_duration_kind(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

/**
 * A task's duration in working time: `days` working days, then `seconds` of working time.
 * Each out pointer may be null. False, with nothing written, where the task has none (an
 * IFC2X3 task, or no duration) or past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; each out pointer, where not
 * null, must be writable.
 */
bool cadaclysm_task_work_duration(const struct CadaclysmScene *scene,
                                  uint32_t s,
                                  uint32_t t,
                                  double *days,
                                  double *seconds);

/**
 * Calendar `c`'s working periods overlapping `from` ..= `to` (seconds since
 * 1970-01-01T00:00), clipped to it, sorted and merged, written to `out` as
 * `[start0, end0, start1, ...]`. Writes `min(count, capacity)` pairs (nothing when `out`
 * is NULL) and the full count of pairs to `count`, where not null. Returns a
 * [`CadaclysmCalendarStatus`]: `_OK`, `_NOT_FINITE`, `_REVERSED` (`from` after `to`),
 * `_TOO_LONG` (more than 100 years apart) or `_NO_SUCH_CALENDAR` (a null scene, or past
 * the end); nothing is written unless `_OK`.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable for `2 * capacity` doubles; `count`, where not null, must be writable.
 */
uint32_t cadaclysm_calendar_working_periods(const struct CadaclysmScene *scene,
                                            uint32_t c,
                                            double from,
                                            double to,
                                            double *out,
                                            uint32_t capacity,
                                            uint32_t *count);

/**
 * Calendar `c`'s working seconds in `from` ..= `to`, written to `out` where not null.
 * Returns a [`CadaclysmCalendarStatus`] as [`cadaclysm_calendar_working_periods`] does.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable.
 */
uint32_t cadaclysm_calendar_working_seconds(const struct CadaclysmScene *scene,
                                            uint32_t c,
                                            double from,
                                            double to,
                                            double *out);

/**
 * The date `days` working days and then `seconds` of working time after `from` (before
 * it, when negative) on calendar `c`, written to `out` where not null. A forward result
 * at the start of a working day is reported as the end of the previous one; `days` = 0
 * adds working seconds alone. Returns a [`CadaclysmCalendarStatus`]: `_OK`,
 * `_NOT_FINITE`, `_NO_WORKING_TIME` (none within 100 years) or `_NO_SUCH_CALENDAR`.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out`, where not null, must be
 * writable.
 */
uint32_t cadaclysm_calendar_add_work(const struct CadaclysmScene *scene,
                                     uint32_t c,
                                     double from,
                                     double days,
                                     double seconds,
                                     double *out);

/**
 * The text of a [`CadaclysmCalendarStatus`]: "from and to must be finite", "from must
 * not be after to", "no working time within 100 years", "no such calendar", "from and to
 * must lie within 100 years of each other", and "" for
 * `_OK` or a value no status names. Static: never null, never freed.
 */
const char *cadaclysm_calendar_error_message(uint32_t status);

/**
 * The mechanism posed by `row_count` rows: row `i` sets joint `joints[i]` to `counts[i]`
 * values, taken consecutively from `values` (so `values` holds the sum of `counts`).
 * `ground`: a link index, or [`CADACLYSM_NONE`] for the default ground. NULL on error, with
 * the reason on [`cadaclysm_last_error`]: a null scene, a null `joints`/`counts` with
 * `row_count` > 0, a null `values` with a non-zero sum of counts, or any `PoseError` (its
 * `Display` text). Free with [`cadaclysm_pose_free`].
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]. When `row_count > 0`, `joints`
 * and `counts` must each be readable for `row_count` elements. When the counts sum above
 * zero, `values` must be readable for that many elements.
 */
struct CadaclysmPose *cadaclysm_pose(const struct CadaclysmScene *scene,
                                     const uint32_t *joints,
                                     const uint32_t *counts,
                                     const double *values,
                                     uint32_t row_count,
                                     uint32_t ground);

/**
 * The mechanism posed by the scene's state `state`. NULL on error, as [`cadaclysm_pose`].
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmPose *cadaclysm_pose_state(const struct CadaclysmScene *scene,
                                           uint32_t state,
                                           uint32_t ground);

/**
 * The mechanism posed by sequence `sequence` at parameter `t` (the file's own
 * parameter; see [`cadaclysm_sequence_seconds_per_unit`] for seconds). NULL on error --
 * no such sequence, a `t` that is not finite -- as [`cadaclysm_pose`].
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmPose *cadaclysm_pose_sequence(const struct CadaclysmScene *scene,
                                              uint32_t sequence,
                                              double t,
                                              uint32_t ground);

/**
 * Frees a pose made by [`cadaclysm_pose`], [`cadaclysm_pose_state`] or
 * [`cadaclysm_pose_sequence`]. Null is fine.
 *
 * # Safety
 * `pose`, if not null, must be a handle from [`cadaclysm_pose`], [`cadaclysm_pose_state`]
 * or [`cadaclysm_pose_sequence`] not already freed.
 */
void cadaclysm_pose_free(struct CadaclysmPose *pose);

/**
 * The link held fixed; [`CADACLYSM_NONE`] for a null pose.
 *
 * # Safety
 * `pose` must be null or a handle from [`cadaclysm_pose`], [`cadaclysm_pose_state`] or
 * [`cadaclysm_pose_sequence`].
 */
uint32_t cadaclysm_pose_ground(const struct CadaclysmPose *pose);

/**
 * How many node transforms the pose holds (the scene's node count); 0 for a null pose.
 *
 * # Safety
 * `pose` must be null or a handle from [`cadaclysm_pose`], [`cadaclysm_pose_state`] or
 * [`cadaclysm_pose_sequence`].
 */
uint32_t cadaclysm_pose_node_count(const struct CadaclysmPose *pose);

/**
 * 16 column-major doubles, [`cadaclysm_node_transform`]'s layout; the identity for a null
 * pose or a bad index; nothing written when `out` is NULL.
 *
 * # Safety
 * `pose` must be null or a handle from [`cadaclysm_pose`], [`cadaclysm_pose_state`] or
 * [`cadaclysm_pose_sequence`]; `out`,
 * where not null, must be writable for 16 doubles.
 */
void cadaclysm_pose_node_transform(const struct CadaclysmPose *pose, uint32_t node, double *out);

/**
 * How many joints close a loop and were not honoured; 0 for a null pose.
 *
 * # Safety
 * `pose` must be null or a handle from [`cadaclysm_pose`], [`cadaclysm_pose_state`] or
 * [`cadaclysm_pose_sequence`].
 */
uint32_t cadaclysm_pose_unsolved_count(const struct CadaclysmPose *pose);

/**
 * The `index`-th loop-closing joint not honoured; [`CADACLYSM_NONE`] out of range.
 *
 * # Safety
 * `pose` must be null or a handle from [`cadaclysm_pose`], [`cadaclysm_pose_state`] or
 * [`cadaclysm_pose_sequence`].
 */
uint32_t cadaclysm_pose_unsolved(const struct CadaclysmPose *pose, uint32_t index);

/**
 * How many things the pose's couplings could not solve, or found disagreeing, in file
 * order (drives spec §12a); 0 for a null pose. Each reads, word for word:
 * - `coupling '<name>': both '<a>' and '<b>' are given and disagree by <d>`;
 * - `coupling '<name>' cannot be solved: <why>`.
 *
 * # Safety
 * `pose` must be null or a handle from [`cadaclysm_pose`], [`cadaclysm_pose_state`] or
 * [`cadaclysm_pose_sequence`].
 */
uint32_t cadaclysm_pose_diagnostic_count(const struct CadaclysmPose *pose);

/**
 * The `index`-th of them, UTF-8; null for a null pose or out of range. Borrowed, lives as
 * long as the pose.
 *
 * # Safety
 * `pose` must be null or a handle from [`cadaclysm_pose`], [`cadaclysm_pose_state`] or
 * [`cadaclysm_pose_sequence`].
 */
const char *cadaclysm_pose_diagnostic(const struct CadaclysmPose *pose, uint32_t index);

/**
 * How many given values fell outside their freedom's range; 0 for a null pose.
 *
 * # Safety
 * `pose` must be null or a handle from [`cadaclysm_pose`], [`cadaclysm_pose_state`] or
 * [`cadaclysm_pose_sequence`].
 */
uint32_t cadaclysm_pose_out_of_range_count(const struct CadaclysmPose *pose);

/**
 * The `index`-th value used outside its freedom's range. False, writing nothing, out of
 * range. Each out pointer may be NULL.
 *
 * # Safety
 * `pose` must be null or a handle from [`cadaclysm_pose`], [`cadaclysm_pose_state`] or
 * [`cadaclysm_pose_sequence`];
 * `joint`, `freedom` and `value`, where not null, must each be writable.
 */
bool cadaclysm_pose_out_of_range(const struct CadaclysmPose *pose,
                                 uint32_t index,
                                 uint32_t *joint,
                                 uint32_t *freedom,
                                 double *value);

/**
 * The link the file declares as the mechanism's base; [`CADACLYSM_NONE`] when it declares
 * none or the scene is null.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_kinematics_base(const struct CadaclysmScene *scene);

/**
 * This part's feature edges, as polylines to draw an overlay from.
 *
 * Flattened by the document at the part's own scale — capi does not choose a
 * tolerance, here or anywhere. Built on first ask and kept; both pointers
 * borrow from the scene.
 *
 * Where the part instances another, these are the instanced part's edges, the
 * same indirection [`cadaclysm_node_mesh`] follows — an occurrence carries no
 * geometry of its own, so its edges are the shape's it instances.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmPolylines cadaclysm_node_edges(const struct CadaclysmScene *scene, uint32_t node);

/**
 * This part's edge colours, one per polyline of [`cadaclysm_node_edges`] -- see
 * [`CadaclysmEdgeColors`]. Built with the edges, in the same cache.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmEdgeColors cadaclysm_node_edge_colors(const struct CadaclysmScene *scene,
                                                      uint32_t node);

/**
 * This part's face boundaries, taken from its trimmed surfaces. Both pointers borrow from
 * the scene.
 *
 * **The outline that costs no tessellation, and the reason it exists.** Both other edge
 * products mesh the part: [`cadaclysm_node_edges`] hands back the chords the mesher walked,
 * and [`cadaclysm_node_edge_beziers`] resolves the mesh too, because a B-rep reader gives
 * one builder that produces triangles and edges together. So a caller that carefully
 * skipped meshing a body -- see [`cadaclysm_realize_meshes`] -- gets every triangle back
 * the moment it draws an outline, and the memory with them.
 *
 * These are the same trim loops [`cadaclysm_node_surfaces`] hands to a shader, evaluated
 * through their surfaces, so the outline sits on the surface actually being drawn. Against
 * triangles it is the wrong product and [`cadaclysm_node_edges`] is the right one: the
 * surface is not where the triangles are, and an outline drawn on it z-fights them. That
 * is the choice, and it belongs to whoever knows which of the two is on screen.
 *
 * In the surfaces' own frame, like [`cadaclysm_node_surfaces`] -- see
 * [`cadaclysm_surface_matrix`].
 *
 * Empty for a part with no surfaces. A shared edge appears once, from the first face that
 * names it -- the same face whose copy [`CadaclysmSurfaces::duplicate`] leaves unmarked --
 * where the builder tied the loops to edges; a loop it could not is drawn whole, so an edge
 * on two such faces still appears twice.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmPolylines cadaclysm_node_surface_edges(const struct CadaclysmScene *scene,
                                                       uint32_t node);

/**
 * This part's edges as the exact curves, **where the reader has them without meshing** --
 * and empty everywhere else, so a caller drawing from surfaces tries this first and falls
 * back to [`cadaclysm_node_surface_edges`]. Borrowed from the scene until it is closed.
 *
 * **Why the trims are not always the answer.** [`cadaclysm_node_surface_edges`] exists
 * because a B-rep reader's exact edges come out of the mesher, so asking
 * [`cadaclysm_node_edge_beziers`] for them meshes the body a surface-drawn caller skipped
 * meshing. But the trims are thinned to the mesh tolerance, so on the exact surface they
 * cut chords across a crest the surface rounds -- on `curve.3dm`'s corrugated sheet, at
 * 0.46% of the profile, plainly. A part whose edges are simply the curves the reader read
 * -- a Rhino extrusion's rims are its profile, carried to either end -- has them for
 * nothing, and hands them over here.
 *
 * When not empty, the same segments [`cadaclysm_node_edge_beziers`] returns, in the same
 * convention -- **not** the surfaces' own frame the trims are in, so they take no
 * [`cadaclysm_surface_matrix`]. Asking never meshes the part.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmBeziers cadaclysm_node_surface_edge_beziers(const struct CadaclysmScene *scene,
                                                            uint32_t node);

/**
 * This part's surface edge colours, one per polyline of [`cadaclysm_node_surface_edges`] --
 * see [`CadaclysmEdgeColors`]. Built with the surface edges, in the same cache.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmEdgeColors cadaclysm_node_surface_edge_colors(const struct CadaclysmScene *scene,
                                                              uint32_t node);

/**
 * This part's isocurves, taken from its trimmed surfaces and clipped to the trims. Both
 * pointers borrow from the scene.
 *
 * **The companion to [`cadaclysm_node_surface_edges`], and the other half of drawing a
 * part's wireframe without meshing it.** [`cadaclysm_node_isocurves`] slices the mesh along
 * its axes, so drawing those tessellates the body -- which on `ufi.stp` was the single
 * remaining hold on the mesher once the outline came from the trims.
 *
 * These are the surface's own isoparametric curves: lines at its bend lines where it has
 * them -- a NURBS's interior knots, a swept profile's breakpoints -- and an even spread
 * where it has none, so a cylinder is not left blank. A **flat face gets none**: an
 * isocurve across a plane says nothing its boundary has not.
 *
 * Each line is broken wherever it leaves the trims, so a line crossing a hole comes back
 * as two runs rather than one line straight over it.
 *
 * In the surfaces' own frame, like [`cadaclysm_node_surfaces`] -- see
 * [`cadaclysm_surface_matrix`]. Empty for a part with no surfaces.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmPolylines cadaclysm_node_surface_isocurves(const struct CadaclysmScene *scene,
                                                           uint32_t node);

/**
 * This part's feature edges as Bézier segments — the exact curves the polylines
 * from [`cadaclysm_node_edges`] were flattened from.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmBeziers cadaclysm_node_edge_beziers(const struct CadaclysmScene *scene,
                                                    uint32_t node);

/**
 * [`cadaclysm_node_edge_beziers`] in `double`: the same segments, unnarrowed -- see
 * [`CadaclysmBeziers64`]. Borrowed from the scene until it is closed.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmBeziers64 cadaclysm_node_edge_beziers64(const struct CadaclysmScene *scene,
                                                        uint32_t node);

/**
 * This part's faces as surfaces and trims — see [`CadaclysmSurfaces`].
 *
 * **The parametric product, and the trimmed one.** A face carries the surface it sits
 * on and the loops that cut it, both in that surface's own `(u, v)`, so a caller
 * evaluates the surface at whatever density its view needs and tests the point it
 * already has against the loops. Nothing here was flattened to triangles.
 *
 * In the file's own frame — see [`cadaclysm_surface_matrix`].
 *
 * Empty for a part with no surfaces, which is every mesh-only format, and for a part
 * holding one face this path cannot express, which sends the whole part down the
 * mesh path instead. Where the part instances another these are the instanced part's
 * faces, the same indirection [`cadaclysm_node_mesh`] follows.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmSurfaces cadaclysm_node_surfaces(const struct CadaclysmScene *scene, uint32_t node);

/**
 * This part's exact faces packed for a GPU surface evaluator, and its exact edges: the
 * records a viewer uploads to draw the part from its surfaces rather than its triangles,
 * positions about the faces' own centre. `tolerance` (model units, positive) sets the
 * trims and the edges -- a viewer takes it from the part's size.
 *
 * **Owned by the caller**, unlike the borrowed arrays elsewhere here: free it with
 * [`cadaclysm_gpu_surfaces_free`]. It is built on every call, because the answer depends
 * on the tolerance. Where the part instances another, these are the instanced part's
 * faces, the same indirection [`cadaclysm_node_mesh`] follows.
 *
 * NULL, with the reason at [`cadaclysm_last_error`], for a null scene, a node out of
 * range, a tolerance that is not a positive finite number, or a part with no exact faces
 * (every mesh-only format, and a B-rep this path cannot express).
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmGpuSurfaces *cadaclysm_node_gpu_surfaces(const struct CadaclysmScene *scene,
                                                         uint32_t node,
                                                         double tolerance);

/**
 * Frees what [`cadaclysm_node_gpu_surfaces`] handed out. NULL is allowed.
 *
 * # Safety
 * `surfaces` must be null or a result of [`cadaclysm_node_gpu_surfaces`] not yet freed.
 */
void cadaclysm_gpu_surfaces_free(struct CadaclysmGpuSurfaces *surfaces);

/**
 * [`cadaclysm_node_surfaces`], packed about a point near the part rather than about the
 * file's origin, and that point written to `out_anchor` as three doubles.
 *
 * **A position far from the origin does not survive `float`.** The float's step is 0.06
 * at a million and a quarter of a unit at a survey grid's 2.6 million, so a building on
 * its site in metres, handed over in file coordinates, arrives with every frame origin
 * and control point snapped to that grid: a lopsided dome, crumpled column caps, a
 * leaning tower. Taken about a point near the part the same data rounds at the part's own
 * size instead. Every position -- a frame's origin, a revolution's axis point, a sum's
 * base, a swept profile's samples, a NURBS net -- is the file's position less the anchor,
 * subtracted in `double` before it is rounded; directions, radii, angles and the trims'
 * `(u, v)` are not positions and are as [`cadaclysm_node_surfaces`] gives them.
 *
 * The anchor is the centre of the part's surface bounds, in the same frame as the faces
 * (the file's -- see [`cadaclysm_surface_matrix`]), so a caller puts it back as a
 * translation composed in `double`: the file's point is `anchor + p`, and what reaches
 * the GPU stays small. A caller that draws a far part this way loses nothing it had.
 *
 * Empty, and writing three zeros, exactly where [`cadaclysm_node_surfaces`] is empty.
 * `out_anchor` may be null.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out_anchor` must be null or
 * point to space for three doubles.
 */
struct CadaclysmSurfaces cadaclysm_node_surfaces_anchored(const struct CadaclysmScene *scene,
                                                          uint32_t node,
                                                          double *out_anchor);

/**
 * Where a segment first meets one part's surfaces, written to `out_point` as three
 * doubles. False, writing nothing, where it meets none — or for a null scene, an unknown
 * node, or a part with no surfaces.
 *
 * **Why a caller wants this at all.** A part drawn from its surfaces has no triangles to
 * trace against, because [`cadaclysm_realize_meshes`] never built them. And a part that
 * does have them is traced only as accurately as it was meshed, so the rim of a hole picks
 * to the mesher's chord error. This answers from the surface itself and tests the trims at
 * the answer's own `(u, v)`, which is exact.
 *
 * **In the surfaces' own frame**, like [`cadaclysm_node_surfaces`] and for the same reason
 * — see [`cadaclysm_surface_matrix`]. A caller holding a ray in the space everything else
 * is in carries it through that matrix's inverse first. That is deliberately its job
 * rather than this function's: a renderer drawing these already built the matrix to draw
 * them with, and a pick that agrees with the picture must use the very same one rather
 * than a second copy composed here.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]. `from` and `to` must each
 * point to three readable doubles, and `out_point` to three writable ones.
 */
bool cadaclysm_node_surface_pick(const struct CadaclysmScene *scene,
                                 uint32_t node,
                                 const double *from,
                                 const double *to,
                                 double *out_point);

/**
 * The matrix that takes [`cadaclysm_node_surfaces`] into the space everything else is
 * already in, written to `out` as sixteen floats, column-major.
 *
 * **Only the surfaces need it.** Meshes, polylines and Bézier curves arrive in the
 * convention the document was opened with; the surfaces do not, because converting a
 * surface means converting its parameter space too — a cylinder's `v` is a length and
 * scales, a sphere's is an angle and does not — and getting that wrong moves the trim
 * loops off the face they trim. Handing over the matrix leaves the one product that is
 * unconverted plainly unconverted, rather than converted in a way that is wrong for two
 * of the eight kinds.
 *
 * Compose it on the left of a node's placement. For a document opened `NATIVE` at the
 * file's own units this is the identity, and a caller may skip it.
 *
 * Writes nothing where `scene` or `out` is null.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out` must be null or point
 * to space for sixteen floats.
 */
void cadaclysm_surface_matrix(const struct CadaclysmScene *scene, float *out);

/**
 * This part's free curves as Bézier segments — see
 * [`cadaclysm_node_edge_beziers`].
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmBeziers cadaclysm_node_curve_beziers(const struct CadaclysmScene *scene,
                                                     uint32_t node);

/**
 * [`cadaclysm_node_edge_beziers64`] for this part's free curves -- see
 * [`cadaclysm_node_curve_beziers`].
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmBeziers64 cadaclysm_node_curve_beziers64(const struct CadaclysmScene *scene,
                                                         uint32_t node);

/**
 * This part's isocurves as Bézier segments — see
 * [`cadaclysm_node_edge_beziers`], and [`cadaclysm_node_isocurves`] for what an
 * isocurve is.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmBeziers cadaclysm_node_isocurve_beziers(const struct CadaclysmScene *scene,
                                                        uint32_t node);

/**
 * [`cadaclysm_node_edge_beziers64`] for this part's isocurves -- see
 * [`cadaclysm_node_isocurve_beziers`].
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmBeziers64 cadaclysm_node_isocurve_beziers64(const struct CadaclysmScene *scene,
                                                            uint32_t node);

/**
 * This part's free curves, as polylines — see [`cadaclysm_node_edges`], which
 * this differs from only in which document method it asks.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmPolylines cadaclysm_node_curves(const struct CadaclysmScene *scene, uint32_t node);

/**
 * This part's isocurves, as polylines — see [`cadaclysm_node_edges`], which
 * this differs from only in which document method it asks.
 *
 * An isocurve is one of the interior isoparametric lines across a curved
 * face — a cylinder's mid-height ring, a sphere's meridian — not its
 * boundary. A flat face has none of its own, but where the source format
 * gives no isocurves directly, the document falls back to slicing them from
 * the mesh, and that fallback draws a flat face's own outline rather than
 * nothing — so an empty result here is not guaranteed just because a face
 * is planar.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmPolylines cadaclysm_node_isocurves(const struct CadaclysmScene *scene,
                                                   uint32_t node);

/**
 * [`cadaclysm_node_surface_edges`] in `double`: the outline drawn from the trims, without
 * its per-edge colours (see [`cadaclysm_node_surface_edge_colors`], which are the same
 * runs in the same order). Borrowed from the scene.
 *
 * **For a caller drawing a far part's outline.** A site on its survey grid, handed over in
 * `float`, has its outline snapped to a quarter unit there: the edges wander off faces the
 * surface path draws exactly. In `double` a caller takes them about a point near the part
 * first, as it does the faces (see [`cadaclysm_node_surfaces_anchored`]).
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmPolylines64 cadaclysm_node_surface_edges64(const struct CadaclysmScene *scene,
                                                           uint32_t node);

/**
 * [`cadaclysm_node_surface_edge_beziers`] in `double`: the same exact edges, unnarrowed --
 * see [`CadaclysmBeziers64`], and [`cadaclysm_node_surface_edges64`] for why. Empty where
 * [`cadaclysm_node_surface_edge_beziers`] is. Borrowed from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmBeziers64 cadaclysm_node_surface_edge_beziers64(const struct CadaclysmScene *scene,
                                                                uint32_t node);

/**
 * [`cadaclysm_node_surface_isocurves`] in `double` -- see [`cadaclysm_node_surface_edges64`]
 * for why. Borrowed from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmPolylines64 cadaclysm_node_surface_isocurves64(const struct CadaclysmScene *scene,
                                                               uint32_t node);

/**
 * [`cadaclysm_node_edges`] in `double`. The document's feature edges exactly as it
 * flattens them for drawing (`get_edges_as_polylines`), without their per-edge colours --
 * see [`cadaclysm_node_edge_colors`] for those. Borrowed from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmPolylines64 cadaclysm_node_edges64(const struct CadaclysmScene *scene,
                                                   uint32_t node);

/**
 * The B-rep edge each polyline of [`cadaclysm_node_edges`] (and of
 * [`cadaclysm_node_edges64`]) draws: one id per polyline, in their order, the id the
 * part's B-rep gives the edge -- the one [`cadaclysm_pmi_target`](crate::cadaclysm_pmi_target)
 * names an edge target by and [`cadaclysm_brep_edge_tolerance`](crate::cadaclysm_brep_edge_tolerance)
 * takes. [`CADACLYSM_NONE`] for a polyline that lies on no one edge. The polyline count is
 * written to `count`.
 *
 * NULL, with `*count` 0, where the reader does not tie its polylines to edges: a mesh, a
 * curve, a format without a B-rep, edges the document flattened itself. Instances answer for
 * the shape they instance. Borrows from the scene.
 *
 * # Safety
 * `scene` null or a live scene; `count` null or writable.
 */
const uint32_t *cadaclysm_node_edge_ids(const struct CadaclysmScene *scene,
                                        uint32_t node,
                                        uint32_t *count);

/**
 * [`cadaclysm_node_curves`] in `double`. Borrowed from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmPolylines64 cadaclysm_node_curves64(const struct CadaclysmScene *scene,
                                                    uint32_t node);

/**
 * [`cadaclysm_node_isocurves`] in `double`. Borrowed from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
struct CadaclysmPolylines64 cadaclysm_node_isocurves64(const struct CadaclysmScene *scene,
                                                       uint32_t node);

/**
 * Drop every mesh built so far, keeping the document and its node tree.
 *
 * **For a caller that is done with the geometry but not with the file.** Names,
 * properties, the shape of the assembly and [`cadaclysm_query`] all keep working
 * afterwards; what goes is the built geometry this library was holding beside the
 * copy the caller has already taken. A viewer that has uploaded its meshes to the
 * GPU, or an engine plugin that has copied them into its own buffers, is otherwise
 * paying for two of everything for as long as it keeps the scene open to ask
 * questions of it.
 *
 * **Nothing breaks.** A node asked for again simply meshes again -- the cache is an
 * optimisation, and this trades time later for memory now. Bounds are kept, being a
 * box per node against a mesh of millions of triangles, and re-deriving one would
 * mean building that mesh again just to cull it. The one exception: the pointers
 * [`cadaclysm_node_mesh64`] handed out are the document's own mesh (see
 * [`CadaclysmMesh64`]), and are freed by this call along with it; the float mesh's
 * pointers and the f64 Béziers' survive, each a separate cache this call does not touch.
 *
 * **It frees the cache, which on some formats is not all of it.** A reader whose
 * builder captured a finished mesh still holds that mesh; one whose builder keeps a
 * handle to the source and meshes on demand does not. The large assemblies where
 * this matters -- STEP, IFC, 3dm -- are the second kind.
 *
 * Takes the handle **mutably**, unlike every accessor here, because it is not one:
 * it changes what the scene holds. That is also why it cannot be called while
 * another thread is reading the same scene, which the `const` accessors otherwise
 * allow.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`], and no other thread may
 * be using it for the duration of this call.
 */
void cadaclysm_forget_meshes(struct CadaclysmScene *scene);

/**
 * Build every mesh in the document now, rather than as each is asked for.
 *
 * Reading is lazy so a caller can put the tree on screen while the shapes are
 * still to come. A caller that would rather pay it all up front — one honest
 * progress bar, or an exporter that needs the lot anyway — calls this. Returns
 * how many parts were realized.
 *
 * Threaded inside. Call it on one thread and watch it with
 * [`cadaclysm_realized`] from another, or stop it with [`cadaclysm_cancel`].
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_realize_all(const struct CadaclysmScene *scene);

/**
 * As [`cadaclysm_realize_all`], leaving alone every node that carries surfaces where
 * `skip_surfaced` is non-zero.
 *
 * **What makes surfaces cheaper rather than dearer.** A body's mesh is built on demand and
 * cached, so a caller who never asks for it never pays -- but `cadaclysm_realize_all` asks
 * for every node, which is right when triangles are what will be drawn and exactly wrong
 * when they are not. A renderer drawing a part from its surfaces passes a one here, takes
 * that part's bounds from `cadaclysm_node_bounds` (which falls back to the surfaces), and
 * never asks for its mesh at all.
 *
 * Nodes without surfaces are realized as usual: a part the reader could not express is
 * drawn from triangles and still needs them.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_realize_meshes(const struct CadaclysmScene *scene, uint32_t skip_surfaced);

/**
 * Whether this part's mesh has been built and is held, by [`cadaclysm_realize_all`],
 * by an ask for it, or by anything else that needed it -- the edge overlay, say. A
 * consumer drawing the part from its surfaces, and meaning never to pay for its
 * triangles, checks it did not. False for a null scene or an unknown part; through the
 * same indirection as the mesh, so a part that instances another answers for what it
 * draws.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
bool cadaclysm_node_is_meshed(const struct CadaclysmScene *scene, uint32_t node);

/**
 * How many parts [`cadaclysm_realize_all`] has finished with. Safe to read
 * from another thread while it runs.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_realized(const struct CadaclysmScene *scene);

/**
 * How many there will be in all — zero until [`cadaclysm_realize_all`] starts.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_realize_total(const struct CadaclysmScene *scene);

/**
 * Ask a running [`cadaclysm_realize_all`] to stop.
 *
 * It stops between parts, so this is prompt without abandoning half a mesh.
 * What was already built is kept, and the scene still answers one part at a
 * time afterwards — cancelling gives up on the batch, not on the document.
 *
 * **One-way, and for the life of the scene.** Nothing clears the flag, so
 * every later [`cadaclysm_realize_all`] on this scene returns 0 at once. A UI
 * that offers "Cancel" and then "Load anyway" cannot do the second on the same
 * handle: it must close the scene and open the file again. (Clearing the flag
 * when `realize_all` starts is not the fix — it would race a cancel arriving
 * from another thread just as the batch begins, and swallow it.) Meshes stay
 * available one part at a time either way, so a caller that only wants the
 * model on screen need not reopen.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
void cadaclysm_cancel(const struct CadaclysmScene *scene);

/**
 * Write the whole scene -- every placement of every shape, named and placed
 * as the document's tree is, with a material per colour -- to `path` as glTF,
 * OBJ, OpenUSD, 3MF, PLY, an OCCT `.brep` or a Rhino `.3dm`. False on failure, with
 * [`cadaclysm_last_error`] saying why.
 *
 * `format` is `"glb"` (binary, one file), `"gltf"` (JSON with the vertex
 * buffer embedded, also one file) or `"obj"` (Wavefront text, every placement
 * baked to its own named object, with a `.mtl` written beside it under the
 * same stem when anything has a colour). `"usda"` is an OpenUSD text layer:
 * each shape's triangles once, every placement a prim referencing them with its
 * world matrix, a `UsdPreviewSurface` per colour, and a node's MaterialX or MDL
 * material (its `ExternalStyle.*` or `MaterialReference.*` properties) bound in
 * its own format -- `cadaclysm_usd` says exactly what it carries. The layer's
 * `upAxis` and `metersPerUnit` are the space the scene was opened into.
 * `"3mf"` is a 3MF package: each shape an object once, every placement a
 * build item with its world matrix, a colour per object from the placing
 * node or its shape (`cadaclysm_3mf::to_document_3mf_with`). `"ply"` (binary
 * little-endian) and `"ply-ascii"` write PLY, which has no tree: every
 * placement baked through its world matrix into one body, a colour a vertex
 * where anything has one (`cadaclysm_ply::to_document_ply_with`). These hold a scene where the
 * [`cadaclysm_mesh_format`] rows write one node's mesh; the same names there
 * are the one-mesh forms. `"brep"` writes what the readers kept of the exact
 * geometry rather than the mesh: every face's surface whole, bounded by the
 * polylines its trims were flattened to, each body once with a location for
 * each place it stands (`cadaclysm_brep_file::write_document` says exactly
 * what that carries). A scene with no exact geometry at all -- an STL, a
 * mesh-only file -- is refused as such. `"3dm"` writes a Rhino file (version
 * 8, which Rhino 8 and 9 open): each body as its exact brep where the reader
 * kept one and as its mesh otherwise, curves and points as themselves; a shape
 * drawn in several places once, as a block with a reference at each, and a
 * `.3dm`'s own blocks kept as they were; a `.3dm`'s own layers, or for any
 * other file layers named after the assemblies above each object; names,
 * colours, visibility and text or number properties as user text
 * (`cadaclysm_rhino3dm::write::write_scene` says exactly what it carries). It
 * is written in the file's own units and axes, so it needs a scene opened
 * `CADACLYSM_NATIVE` and refuses one opened into another space. On success,
 * [`cadaclysm_last_error`] lists what was written as a mesh or left out, one
 * line each, or is null where nothing was. Any other name is refused.
 *
 * A mechanism goes into a USD layer as UsdPhysics: a rigid body per link, with
 * its mass and inertia from its parts' declared densities (water's where none
 * is declared) and convex colliders, and a joint prim per pair, for a simulator
 * (Isaac Sim, Omniverse).
 *
 * `"glb-skinned"`, `"gltf-skinned"` and `"usda-skinned"` write the same
 * containers with the scene's mechanism as a skin (in USD a UsdSkel skeleton): one bone per link, each moving link's bone on
 * its joint, every vertex weighted wholly to its own link's bone -- for an
 * engine that moves skeletal meshes only. The plain forms hang each moving
 * link under a pivot node on its joint instead; both write the joints' ranges
 * and the named states as glTF `extras`.
 *
 * Coordinates are the scene's own, in the space it was opened into: a scene
 * opened as `CADACLYSM_Y_UP` writes the Y-up metres glTF specifies, and one
 * opened `CADACLYSM_NATIVE` writes the file's own axes and units. Winding is
 * turned for a clockwise convention, as [`cadaclysm_node_save_mesh`] turns
 * it, and for the same reason: a file is not a frame.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `path` and
 * `format` must be null or valid C strings.
 */
bool cadaclysm_scene_save(const struct CadaclysmScene *scene,
                          const char *path,
                          const char *format);

/**
 * How many formats [`cadaclysm_node_save_mesh`] accepts.
 *
 * A caller builds its export menu from this and its neighbours --
 * [`cadaclysm_mesh_format_label`] for what to show, [`cadaclysm_mesh_format`]
 * for what to pass back -- rather than from a list of its own, so a format
 * added to the library appears in every client that already asks.
 */
uint32_t cadaclysm_mesh_format_count(void);

/**
 * The name of one format, or null past the end.
 *
 * **An identifier, not display text**: this is the exact string
 * [`cadaclysm_node_save_mesh`]'s `format` parameter accepts back (`"stl"`,
 * `"stl-ascii"`, `"msh"`) -- it would read poorly in a menu, which is what
 * [`cadaclysm_mesh_format_label`] is for. The pointer is static and stays
 * valid for the life of the process.
 */
const char *cadaclysm_mesh_format(uint32_t index);

/**
 * The file extension one format should be written with, without the dot, or
 * null past the end.
 *
 * Not the format name: `stl-ascii` writes a `.stl`. A client naming an output
 * file asks for this rather than deriving it, which is the difference between
 * a format whose name and extension differ working everywhere and working
 * nowhere.
 *
 * The pointer is static and stays valid for the life of the process.
 */
const char *cadaclysm_mesh_format_extension(uint32_t index);

/**
 * The name a person should see for one format in a save dialog or export
 * menu -- `"STL (binary)"`, `"STL (ASCII)"`, `"Gmsh"` -- or null past the end.
 *
 * **Display text, not an identifier**: unlike [`cadaclysm_mesh_format`], the
 * string this returns cannot be passed back into
 * [`cadaclysm_node_save_mesh`]'s `format` parameter -- pass the value from
 * [`cadaclysm_mesh_format`] at the same `index` for that. The two exist
 * side by side because they answer different questions ("what do I show?"
 * vs. "what do I pass back?"), the same split [`cadaclysm_format_name`] and
 * [`cadaclysm_format_extensions`] have on the read side.
 *
 * The pointer is static and stays valid for the life of the process.
 */
const char *cadaclysm_mesh_format_label(uint32_t index);

/**
 * How many input formats this build can read.
 *
 * The counterpart to [`cadaclysm_mesh_format_count`], which answers for writing.
 * A host builds a file dialog, an import menu or a drag-and-drop test from these
 * rather than hardcoding extensions, so adding a reader updates it for free.
 *
 * This is what the build can read, and with the schemas built in it is also
 * what opens: a STEP or IFC file needs an extra schema only where it names
 * one the project does not ship.
 */
uint32_t cadaclysm_format_count(void);

/**
 * The name of one input format -- `"STEP"`, `"Rhino 3DM"`. Static; never freed.
 * Null if `index` is past the end.
 *
 * **Display text, not an identifier**: this is for showing to a person, the
 * same kind of string [`cadaclysm_mesh_format_label`] returns on the write
 * side -- unlike [`cadaclysm_mesh_format`], nothing accepts this string back
 * as input. A reader is chosen by file extension, not by this name, which is
 * why there is no read-side counterpart to `format` in
 * [`cadaclysm_node_save_mesh`].
 */
const char *cadaclysm_format_name(uint32_t index);

/**
 * That format's extensions, semicolon-separated and without dots -- `"step;stp"`.
 *
 * Semicolons because that is the separator every platform dialog wants, and
 * because a caller who needs them apart can split more easily than one holding
 * an array can join.
 *
 * These are exactly the strings [`cadaclysm_open_memory`]'s `format` argument
 * accepts, split on `;` -- a host that recognises `.step` from this list
 * already knows the value to pass there.
 */
const char *cadaclysm_format_extensions(uint32_t index);

/**
 * Write one node's mesh to `path` in the named format. False on failure, with
 * [`cadaclysm_last_error`] saying why.
 *
 * `format` is one of the names [`cadaclysm_mesh_format`] reports. A node that
 * draws nothing -- an assembly, a layer, an empty definition -- is a failure
 * rather than an empty file, since a caller asking to export it has almost
 * certainly clicked the wrong row.
 *
 * The mesh is the node's own, in the space the scene was opened into, and
 * carries no placement: a node instanced six times exports once, where it is
 * defined. Exporting where a *drawing* sits is a different question and this
 * is not it.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `path` and
 * `format` must be null or valid C strings.
 */
bool cadaclysm_node_save_mesh(const struct CadaclysmScene *scene,
                              uint32_t node,
                              const char *path,
                              const char *format);

/**
 * Ask the user for a file to open, filtered to what this build can read.
 *
 * **Blocks** the calling thread until the user picks or cancels -- what a
 * modal dialog is. On macOS, call it from the **main thread**: a non-windowed
 * process cannot open a dialog off it at all, and the symptom is a hang, not
 * an error.
 *
 * Returns a UTF-8 path that must not be freed and must not be kept past the
 * next picker call on this thread -- the same rule as [`cadaclysm_last_error`].
 * Copy it if it needs to outlive that. `NULL` means the user cancelled, no
 * dialog was available, or this build has no picker; the reason is at
 * [`cadaclysm_last_error`] for the last two, and nothing for the first.
 *
 * # Safety
 * `parent` must be null, or point to a valid [`CadaclysmWindow`] whose
 * `handle` (and `display`, where the kind needs one) are live pointers to a
 * window of the kind its `kind` names, valid for the whole call. Ignored
 * entirely -- any value is accepted -- when this build has no picker.
 *
 * One function item, not two behind opposite `#[cfg]`s: cbindgen parses this
 * file's syntax without evaluating `--cfg` itself, so two same-named
 * `#[no_mangle]` items gated on opposite features would both survive into
 * the generated header as a duplicate declaration. Gating only the *body*
 * keeps the signature -- and so the header -- identical whichever way this
 * crate was built, which is the actual requirement: the C ABI does not vary
 * by build flag.
 */
const char *cadaclysm_pick_file(const struct CadaclysmWindow *parent);

/**
 * Ask the user where to save, offering the formats this build can write.
 *
 * Same blocking, threading and lifetime rules as [`cadaclysm_pick_file`].
 *
 * # Safety
 * As [`cadaclysm_pick_file`]; `suggested_name` must be null or a valid,
 * null-terminated C string. Neither is read when this build has no picker.
 */
const char *cadaclysm_pick_save(const struct CadaclysmWindow *parent, const char *suggested_name);

/**
 * A part's PBR material, written to `out`: true where it has one, false (and `out`
 * untouched) where it has none, which is every part of every format but glTF.
 *
 * Asked of a part or of a placement of it, as [`cadaclysm_node_color`] is: the node's
 * own material, else its shape's. Unchanged by the scene's convention: a material holds
 * no length.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out` null (only the answer
 * is wanted) or writable. `out->name` borrows from the scene.
 */
bool cadaclysm_node_material(const struct CadaclysmScene *scene,
                             uint32_t node,
                             struct CadaclysmMaterial *out);

/**
 * How many images the scene's materials name: valid indices for [`cadaclysm_image`] are
 * `0..count`. Zero for every format but glTF, and for a null scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`].
 */
uint32_t cadaclysm_image_count(const struct CadaclysmScene *scene);

/**
 * Image `image`, written to `out`: its encoded bytes, MIME type and name. False past the
 * last one (`out` untouched). The bytes are as the file held them -- this library decodes
 * nothing; the View decodes PNG, JPEG, WebP and KTX2 (Basis Universal) itself.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`]; `out` null or writable. Every
 * pointer written borrows from the scene.
 */
bool cadaclysm_image(const struct CadaclysmScene *scene,
                     uint32_t image,
                     struct CadaclysmImage *out);

/**
 * Load a license from `text_or_path`: the certificate text itself, or the
 * path of a file holding it. Replaces the one in use. Null forgets the one in
 * use, so the next call resolves from the environment and the search paths
 * again. Returns false without changing anything when the text does not
 * verify, with the reason at [`cadaclysm_last_error`].
 *
 * # Safety
 * `text_or_path` must be null or a valid null-terminated string.
 */
bool cadaclysm_license_set(const char *text_or_path);

/**
 * The license in use, as one line -- `customer=Acme Ltd expiry=2027-09-15
 * scope=server plan=startup servers=1` -- or, without one, `unlicensed`
 * (`unlicensed -- <reason>` when a license was found but did not verify).
 * Never null. Borrowed, and good until the next call on this thread.
 */
const char *cadaclysm_license_info(void);

/**
 * How many unlicensed notices this library has printed in this process; an
 * application can show its own banner instead of the stderr line.
 */
uint64_t cadaclysm_license_notice_count(void);

/**
 * The date this library was built, `"YYYY-MM-DD"`. A paid license is good for
 * every build dated on or before the day its updates end. Static; never freed.
 */
const char *cadaclysm_build_date(void);

/**
 * This library's brep layout: the compiler, target, profile and source it was
 * built from, as one string. Pass it beside a brep to
 * `cadaclysm_blacksmith_from_brep`, which refuses a brep laid out by any other
 * build. Static; never freed.
 */
const char *cadaclysm_brep_layout_id(void);

/**
 * The part's exact brep, for the blacksmith library to operate on
 * (`cadaclysm_blacksmith_from_brep`): **a reference of the caller's own on the
 * scene's brep, not a copy**, given back with [`cadaclysm_brep_release`]. Good
 * past [`cadaclysm_close`](crate::cadaclysm_close): the brep lives until its
 * last holder lets go. Asking twice gives the same pointer and two references.
 *
 * In the part's own frame, as [`cadaclysm_node_mesh`](crate::cadaclysm_node_mesh)
 * is -- [`cadaclysm_node_transform`](crate::cadaclysm_node_transform) places it
 * -- and following the same hop from an instance to the shape it draws. In the
 * **file's own units and axes**, whatever convention the scene was opened
 * with, as `cadaclysm_node_surfaces` is: a convention converts what is drawn,
 * and converting a brep would mean rebuilding it.
 *
 * Null, with [`cadaclysm_last_error`](crate::cadaclysm_last_error) saying why,
 * where the part is not a B-rep: a mesh, a curve, a CSG or tessellated body, a
 * mesh-only part (an open OpenSCAD polyhedron, or an OpenSCAD file read without the
 * kernel). The B-rep readers are STEP (AP203/214/242), ACIS, Parasolid, Rhino, OCCT
 * `.brep`, IGES (each surface a one-face sheet), IFC (a product's solids,
 * openings cut, as one brep) and OpenSCAD (each region's solid, where the
 * kernel is linked). Built on first ask where the reader had not built it
 * already (STEP, IGES, IFC).
 *
 * **The blacksmith library must come from the same release as this one**, and
 * both must allocate from the process heap -- see
 * `cadaclysm_blacksmith_from_brep`, which checks the first and documents the
 * second.
 *
 * # Safety
 * `scene` must be null or a live handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
const struct CadaclysmBrep *cadaclysm_node_brep(const struct CadaclysmScene *scene, uint32_t node);

/**
 * Give back a reference [`cadaclysm_node_brep`] handed out. The last holder's
 * release frees the brep. Null is a no-op.
 *
 * # Safety
 * `brep` must be null or from [`cadaclysm_node_brep`] or [`cadaclysm_brep_sew`], and released once.
 */
void cadaclysm_brep_release(const struct CadaclysmBrep *brep);

/**
 * Whether the brep's faces make a manifold, read off its topology -- the edges
 * and loops the file gave it -- rather than a mesh: nothing is tessellated.
 * Eight counts into `out`, in order: faces, edges, vertices, boundary edges
 * (bordered by one face), non-manifold edges (by three or more), non-manifold
 * vertices (where the faces round a point make more than one fan: two solids
 * touching at a corner), then `1` if it is a manifold (no non-manifold edge or
 * vertex) and `1` if it is also closed (no boundary edge: it encloses a
 * solid), else `0`.
 *
 * The answer is about the topology the file wrote. Faces that name no shared
 * edge -- an IGES body, each surface its own sheet; an IFC face given as one
 * closed polygon; STEP `CURVE_BOUNDED_SURFACE`s -- read as open,
 * every edge a boundary, however well they meet in space. Orientation is not
 * asked. `false` (and [`cadaclysm_last_error`](crate::cadaclysm_last_error))
 * on a null argument.
 *
 * # Safety
 * `brep` null or from [`cadaclysm_node_brep`] and not yet released; `out`
 * eight `uint32_t`.
 */
bool cadaclysm_brep_manifold(const struct CadaclysmBrep *brep, uint32_t *out);

/**
 * The brep with its free edges sewn: every pair of free edges whose two ends coincide
 * within `vertex` and whose curves lie within `tolerance` of each other becomes one
 * shared edge (`TrimmedBrep::sewed`). A new brep, released with
 * [`cadaclysm_brep_release`]; `brep` itself is untouched. Nothing moves: only which
 * faces share an edge, and how loose an edge is said to be, change.
 *
 * `NaN` for either tolerance takes its default: `vertex` the rounding
 * [`cadaclysm_brep_manifold`] merges vertices at, `tolerance` equal to `vertex`, so
 * only edges that are one curve to a rounding are sewn. A value outside the legal
 * range takes the default too (`vertex` not finite or not positive, `tolerance`
 * negative; `+inf` tolerance is legal), and the figures in `gaps` show what was used. Four counts into `out` --
 * edges joined, free edges before, free edges after, groups refused (two or more free
 * edges between the same two vertices left free: too far apart, or more than two) --
 * and three figures into `gaps`: the widest gap sewn, then the tolerance and vertex
 * used. Either may be NULL. NULL (and [`cadaclysm_last_error`](crate::cadaclysm_last_error))
 * for a NULL `brep`.
 *
 * # Safety
 * `brep` null or from [`cadaclysm_node_brep`] or this function and not yet released;
 * `out` null or four `uint32_t`; `gaps` null or three `double`.
 */
const struct CadaclysmBrep *cadaclysm_brep_sew(const struct CadaclysmBrep *brep,
                                               double tolerance,
                                               double vertex,
                                               uint32_t *out,
                                               double *gaps);

/**
 * Diagnose a brep: its free edges and the wires they chain into, the features
 * smaller than `tolerance`, what a dry-run sew would do, and (with `mesh`) the
 * cracks of its mesh. `brep` is left as it was. `NaN` or `tolerance <= 0` takes
 * the default, `1e-4` times the diagonal of the body's edge points; the report's
 * `sizes[0]` says what was used. With `mesh` the body is also meshed at that
 * tolerance, which costs time on a large body.
 *
 * A report handle, read with the `cadaclysm_brep_health_*` accessors and freed
 * with [`cadaclysm_brep_health_free`]; null (and
 * [`cadaclysm_last_error`](crate::cadaclysm_last_error)) on a null `brep` or a panic
 * inside the diagnosis (the message starts `panicked:`).
 *
 * # Safety
 * `brep` null or from [`cadaclysm_node_brep`](crate::cadaclysm_node_brep) or
 * [`cadaclysm_brep_sew`](crate::cadaclysm_brep_sew) and not yet released.
 */
struct CadaclysmHealth *cadaclysm_brep_health(const struct CadaclysmBrep *brep,
                                              double tolerance,
                                              bool mesh);

/**
 * Free a report. Null is a no-op.
 *
 * # Safety
 * `health` null or from [`cadaclysm_brep_health`], and freed once.
 */
void cadaclysm_brep_health_free(struct CadaclysmHealth *health);

/**
 * The report's figures. `counts`, eighteen `uint32_t`, in order: free edges,
 * wires, closed wires, small features, short edges, collapsed edges, sliver
 * faces, tiny faces, tiny body, loose edges, sew pairs, sew refused, meshed,
 * watertight, open, folded, crossings, crack edges (the last six are 0 unless
 * the report was made with `mesh`, and `meshed` is 1 then). `sizes`, eight
 * `double`: tolerance used, rounding, extent, worst free-edge gap (largest
 * finite, 0 if none), worst loose edge, sew worst gap, shortest edge, narrowest
 * face (0 if none). Either output may be null; not both. `false` (and
 * [`cadaclysm_last_error`](crate::cadaclysm_last_error)) on a null `health` or
 * both outputs null.
 *
 * # Safety
 * `health` null or live from [`cadaclysm_brep_health`]; `counts` null or
 * eighteen `uint32_t`; `sizes` null or eight `double`.
 */
bool cadaclysm_brep_health_summary(const struct CadaclysmHealth *health,
                                   uint32_t *counts,
                                   double *sizes);

/**
 * The free edges (the sides one face bounds), one row each: `ids`, six
 * `uint32_t` per edge -- trim, edge, face, wire, partner, shared ends (edge and
 * partner are `UINT32_MAX` where there is none); `sizes`, two `double` per edge
 * -- length, gap to its partner (`+inf` with none). Returns the count; with
 * both buffers null it writes nothing, so call it twice: once to size the
 * buffers, once to fill them. A non-null buffer must hold the whole count.
 * Zero (and [`cadaclysm_last_error`](crate::cadaclysm_last_error)) on a null
 * `health`.
 *
 * # Safety
 * `health` null or live from [`cadaclysm_brep_health`]; `ids` null or `6 n`
 * `uint32_t`, `sizes` null or `2 n` `double`, for `n` the count.
 */
uint32_t cadaclysm_brep_health_free_edges(const struct CadaclysmHealth *health,
                                          uint32_t *ids,
                                          double *sizes);

/**
 * The free wires (the free edges chained end to end), one row each: `runs`,
 * three `uint32_t` per wire -- first, count, closed (the free-edge rows it
 * covers); `sizes`, two `double` -- length, widest gap. Returns the count,
 * with the two-call convention of [`cadaclysm_brep_health_free_edges`].
 *
 * # Safety
 * `health` null or live; `runs` null or `3 n` `uint32_t`, `sizes` null or
 * `2 n` `double`.
 */
uint32_t cadaclysm_brep_health_wires(const struct CadaclysmHealth *health,
                                     uint32_t *runs,
                                     double *sizes);

/**
 * The features below the tolerance, one row each: `items`, two `uint32_t` --
 * kind (0 short edge, 1 collapsed edge, 2 sliver face, 3 tiny face, 4 tiny
 * body, 5 small hole), index (a hole's is its loop); `sizes`, one `double` -- its size. Returns the count, with the
 * two-call convention of [`cadaclysm_brep_health_free_edges`].
 *
 * # Safety
 * `health` null or live; `items` null or `2 n` `uint32_t`, `sizes` null or
 * `n` `double`.
 */
uint32_t cadaclysm_brep_health_small(const struct CadaclysmHealth *health,
                                     uint32_t *items,
                                     double *sizes);

/**
 * The edge ids the mesh cracks along (none unless the report was made with
 * `mesh`). Returns the count, with the two-call convention of
 * [`cadaclysm_brep_health_free_edges`].
 *
 * # Safety
 * `health` null or live; `ids` null or `n` `uint32_t`.
 */
uint32_t cadaclysm_brep_health_crack_edges(const struct CadaclysmHealth *health, uint32_t *ids);

/**
 * Remove the features smaller than `tolerance` that
 * [`cadaclysm_brep_health`](crate::cadaclysm_brep_health) lists as small: short and
 * collapsed edges, sliver and tiny faces, small holes. Every fix is a vertex merge; each
 * edge moved records how far as its tolerance
 * ([`cadaclysm_brep_edge_tolerance`]). A guard compares the result's health with the
 * input's and refuses fixes that made it worse (the summary's `guarded`). `brep` is left
 * as it was. `NaN` or `tolerance <= 0` takes the default, `1e-4` times the diagonal of the
 * body's edge points; the summary's `sizes[0]` says what was used. `flags` picks what is
 * fixed: 1 edges, 2 faces, 4 holes, 7 all; a kind switched off is refused as toggled.
 *
 * A report handle, read with the `cadaclysm_brep_heal_*` accessors and freed with
 * [`cadaclysm_brep_heal_free`]; null (and
 * [`cadaclysm_last_error`](crate::cadaclysm_last_error)) on a null `brep` or a flag bit
 * other than those three, or a panic inside the heal (the message starts `panicked:`).
 *
 * # Safety
 * `brep` null or from [`cadaclysm_node_brep`](crate::cadaclysm_node_brep),
 * [`cadaclysm_brep_sew`](crate::cadaclysm_brep_sew) or [`cadaclysm_brep_heal_body`] and
 * not yet released.
 */
struct CadaclysmHeal *cadaclysm_brep_healed(const struct CadaclysmBrep *brep,
                                            double tolerance,
                                            uint32_t flags);

/**
 * The healed body: a new reference the caller releases with
 * [`cadaclysm_brep_release`](crate::cadaclysm_brep_release). It outlives the report. Null
 * (and [`cadaclysm_last_error`](crate::cadaclysm_last_error)) on a null `h`.
 *
 * # Safety
 * `h` null or live from [`cadaclysm_brep_healed`].
 */
const struct CadaclysmBrep *cadaclysm_brep_heal_body(const struct CadaclysmHeal *h);

/**
 * Free a report. Null is a no-op. A body taken with [`cadaclysm_brep_heal_body`] stays
 * good.
 *
 * # Safety
 * `h` null or from [`cadaclysm_brep_healed`], and freed once.
 */
void cadaclysm_brep_heal_free(struct CadaclysmHeal *h);

/**
 * The report's figures. `counts`, eleven `uint32_t`, in order: fixes, refused, guarded,
 * small before, small after, free edges before, free edges after, closed before, closed
 * after, non-manifold edges before, non-manifold edges after (before and after are the
 * input's and the result's health at the tolerance used). `sizes`, two `double`: the
 * tolerance used, the furthest any trim moved. Either output may be null; not both.
 * `false` (and [`cadaclysm_last_error`](crate::cadaclysm_last_error)) on a null `h` or
 * both outputs null.
 *
 * # Safety
 * `h` null or live from [`cadaclysm_brep_healed`]; `counts` null or eleven `uint32_t`;
 * `sizes` null or two `double`.
 */
bool cadaclysm_brep_heal_summary(const struct CadaclysmHeal *h, uint32_t *counts, double *sizes);

/**
 * The features removed, in the order they were, one row each: `items`, two `uint32_t` --
 * kind (0 short edge, 1 collapsed edge, 2 sliver face, 3 tiny face, 4 tiny body, 5 small
 * hole), index (as in [`cadaclysm_brep_health_small`](crate::cadaclysm_brep_health_small),
 * of the input); `sizes`, two `double` -- its size, the furthest a vertex it merged moved.
 * Returns the count; with both buffers null it writes nothing, so call it twice: once to
 * size the buffers, once to fill them. A non-null buffer must hold the whole count. Zero
 * (and [`cadaclysm_last_error`](crate::cadaclysm_last_error)) on a null `h`.
 *
 * # Safety
 * `h` null or live from [`cadaclysm_brep_healed`]; `items` null or `2 n` `uint32_t`,
 * `sizes` null or `2 n` `double`, for `n` the count.
 */
uint32_t cadaclysm_brep_heal_fixes(const struct CadaclysmHeal *h, uint32_t *items, double *sizes);

/**
 * The small features left, one row each: `items`, three `uint32_t` -- kind (as in
 * [`cadaclysm_brep_heal_fixes`]), index, why (0 would empty its loop, 1 closed, 2 seam,
 * 3 chain wider than the tolerance, 4 a sliver's neighbours part, 5 uneven sliver sides,
 * 6 non-manifold, 7 has holes, 8 the body guard, 9 toggled off by `flags`, 10
 * unsupported); `sizes`, one `double` -- the why's figure (a chain's width, the
 * neighbours' gap, else 0). Returns the count, with the two-call convention of
 * [`cadaclysm_brep_heal_fixes`].
 *
 * # Safety
 * `h` null or live; `items` null or `3 n` `uint32_t`, `sizes` null or `n` `double`.
 */
uint32_t cadaclysm_brep_heal_refused(const struct CadaclysmHeal *h, uint32_t *items, double *sizes);

/**
 * How far edge `edge` may lie off its curve: 0 for an exact edge, the distance healing
 * (or sewing) moved it where that is recorded, `NaN` when no trim of a face's loop names
 * the id (an edge healing removed), `brep` is null or the lookup panicked (with
 * [`cadaclysm_last_error`](crate::cadaclysm_last_error) set). The edges' map is built on
 * the first call for a brep and kept while the same brep is asked about, so walking a
 * body's edges is one pass over its trims, not one per call.
 *
 * # Safety
 * `brep` null or a live brep handle (see [`cadaclysm_brep_healed`]).
 */
double cadaclysm_brep_edge_tolerance(const struct CadaclysmBrep *brep, uint32_t edge);

/**
 * Give the brep's free-form surfaces and edge curves their analytic kind: a NURBS (or
 * revolved, extruded or swept) surface that is a plane, cylinder, cone, sphere or torus within
 * `tolerance` of every sample of its faces and every point of their edges becomes exactly
 * that, and an edge curve that is a line, circle or ellipse within it likewise, over the same
 * stretch run the same way -- so a file that stored its analytic faces as NURBS (a `.3dm`
 * especially) comes back as they were made. Faces and edges keep their numbers. `brep` is left
 * as it was. `NaN` or `tolerance <= 0` takes the default, `1e-6` times the body's extent --
 * not the file's declared tolerance, at which a fillet's blend reads as a torus; the summary's
 * `sizes[0]` says what was used.
 *
 * A report handle, read with the `cadaclysm_brep_recognize_*` accessors and freed with
 * [`cadaclysm_brep_recognize_free`]; null (and
 * [`cadaclysm_last_error`](crate::cadaclysm_last_error)) on a null `brep` or a panic inside
 * recognition (the message starts `panicked:`).
 *
 * # Safety
 * `brep` null or from [`cadaclysm_node_brep`](crate::cadaclysm_node_brep),
 * [`cadaclysm_brep_sew`](crate::cadaclysm_brep_sew), [`cadaclysm_brep_heal_body`](crate::cadaclysm_brep_heal_body)
 * or [`cadaclysm_brep_recognize_body`] and not yet released.
 */
struct CadaclysmRecognize *cadaclysm_brep_recognized(const struct CadaclysmBrep *brep,
                                                     double tolerance);

/**
 * The recognised body: a new reference the caller releases with
 * [`cadaclysm_brep_release`](crate::cadaclysm_brep_release). It outlives the report. Null
 * (and [`cadaclysm_last_error`](crate::cadaclysm_last_error)) on a null `r`.
 *
 * # Safety
 * `r` null or live from [`cadaclysm_brep_recognized`].
 */
const struct CadaclysmBrep *cadaclysm_brep_recognize_body(const struct CadaclysmRecognize *r);

/**
 * Free a report. Null is a no-op. A body taken with [`cadaclysm_brep_recognize_body`] stays
 * good.
 *
 * # Safety
 * `r` null or from [`cadaclysm_brep_recognized`], and freed once.
 */
void cadaclysm_brep_recognize_free(struct CadaclysmRecognize *r);

/**
 * The report's figures. `counts`, ten `uint32_t`, in order: faces taken as planes, cylinders,
 * cones, spheres, tori; faces left free-form; edges taken as lines, circles, ellipses; edges
 * left free-form. `sizes`, three `double`: the tolerance used, the worst face deviation, the
 * worst edge deviation (0 where none was taken). Either output may be null; not both. `false`
 * (and [`cadaclysm_last_error`](crate::cadaclysm_last_error)) on a null `r` or both outputs
 * null.
 *
 * # Safety
 * `r` null or live from [`cadaclysm_brep_recognized`]; `counts` null or ten `uint32_t`;
 * `sizes` null or three `double`.
 */
bool cadaclysm_brep_recognize_summary(const struct CadaclysmRecognize *r,
                                      uint32_t *counts,
                                      double *sizes);

/**
 * The faces taken, one row each: `items`, two `uint32_t` -- the face's index (unchanged by
 * recognition), its kind (0 plane, 1 cylinder, 2 cone, 3 sphere, 4 torus); `sizes`, one
 * `double` -- the furthest any sample of it lies from the analytic surface. Returns the count;
 * with both buffers null it writes nothing, so call it twice: once to size the buffers, once
 * to fill them. A non-null buffer must hold the whole count. Zero (and
 * [`cadaclysm_last_error`](crate::cadaclysm_last_error)) on a null `r`.
 *
 * # Safety
 * `r` null or live from [`cadaclysm_brep_recognized`]; `items` null or `2 n` `uint32_t`,
 * `sizes` null or `n` `double`, for `n` the count.
 */
uint32_t cadaclysm_brep_recognize_faces(const struct CadaclysmRecognize *r,
                                        uint32_t *items,
                                        double *sizes);

/**
 * The free-form faces left, one row each: `items`, two `uint32_t` -- the face's index, why
 * (0 no kind fits within the tolerance, 1 its normals point both ways, 2 a parameter trim
 * cannot be lifted, 3 too few samples); `sizes`, one `double` -- for "no kind", the closest
 * kind's deviation, else `NaN`. Returns the count, with the two-call convention of
 * [`cadaclysm_brep_recognize_faces`].
 *
 * # Safety
 * `r` null or live; `items` null or `2 n` `uint32_t`, `sizes` null or `n` `double`.
 */
uint32_t cadaclysm_brep_recognize_refused(const struct CadaclysmRecognize *r,
                                          uint32_t *items,
                                          double *sizes);

/**
 * The edges whose curve was taken, one row each, in edge order: `items`, two `uint32_t` --
 * the brep edge id (as [`cadaclysm_brep_edge_tolerance`](crate::cadaclysm_brep_edge_tolerance)
 * takes one), its kind (0 line, 1 circle, 2 ellipse); `sizes`, one `double` -- the furthest
 * any point of the curve or its edges lies from the analytic curve. Returns the count, with
 * the two-call convention of [`cadaclysm_brep_recognize_faces`].
 *
 * # Safety
 * `r` null or live; `items` null or `2 n` `uint32_t`, `sizes` null or `n` `double`.
 */
uint32_t cadaclysm_brep_recognize_edges(const struct CadaclysmRecognize *r,
                                        uint32_t *items,
                                        double *sizes);

/**
 * The defaults: the viewer's `iso`, orthographic, a 1000-square page, black
 * edges one unit wide on nothing, and each body's outline beside them.
 *
 * # Safety
 * `options` must be null or writable.
 */
void cadaclysm_svg_options_init(struct CadaclysmSvgOptions *options);

/**
 * The scene's drawing: every visible placement of every shape, a `<g>` per
 * placement (`id="placement-<i>"`, `data-node`, `data-name`), the line sets
 * `flags` name, from the camera the words describe. A placement whose node,
 * or any ancestor of it, the file marks hidden (`cadaclysm_node_visible`) is
 * left out, as a viewer leaves it out; `i` counts every placement, hidden
 * ones too, so an id names the same placement whatever is shown. The text
 * belongs to the scene and is replaced by the next `cadaclysm_scene_svg_text`
 * or `cadaclysm_node_svg_text` on it; null and
 * [`cadaclysm_last_error`](crate::cadaclysm_last_error) on a refused option or
 * no scene given.
 *
 * The pointer's lifetime is the scene's, not the calling thread's -- unlike
 * `cadaclysm_last_error`, which is per thread. Two threads calling
 * `*_svg_text` on one scene free each other's text: callers sharing a scene
 * across threads serialise their `svg_text` calls (and the reads of what
 * they return) themselves, or write files with `cadaclysm_scene_svg`, which
 * never touches the slot.
 *
 * A scene with nothing to draw is not an error: a placement whose shape has
 * no curves in the line sets `flags` names gets no group at all (there is
 * nothing to fit a camera to, let alone draw), and a scene where every
 * placement is like that still returns a valid `<svg>` with no groups in it
 * -- an empty page, not a null pointer.
 *
 * # Safety
 * `scene` null or from `cadaclysm_open`; `options` null or a struct filled by
 * [`cadaclysm_svg_options_init`].
 */
const char *cadaclysm_scene_svg_text(const struct CadaclysmScene *scene,
                                     const struct CadaclysmSvgOptions *options);

/**
 * [`cadaclysm_scene_svg_text`]'s drawing written to `path`, replacing any
 * file there -- straight to the file, leaving the scene's `svg_text` text
 * (and any pointer to it) alone. False and `last_error` on failure, the
 * file's included.
 *
 * # Safety
 * As `cadaclysm_scene_svg_text`; `path` null or a C string.
 */
bool cadaclysm_scene_svg(const struct CadaclysmScene *scene,
                         const char *path,
                         const struct CadaclysmSvgOptions *options);

/**
 * One shape in its own frame, no placement: one `<g id="node-<index>">`.
 * Otherwise as [`cadaclysm_scene_svg_text`], the text in the same per-scene
 * slot with the same lifetime -- one slot serves both entry points, so the
 * same serialising applies to callers sharing a scene across threads.
 *
 * # Safety
 * As `cadaclysm_scene_svg_text`.
 */
const char *cadaclysm_node_svg_text(const struct CadaclysmScene *scene,
                                    uint32_t node,
                                    const struct CadaclysmSvgOptions *options);

/**
 * [`cadaclysm_node_svg_text`]'s drawing written to `path`, as
 * [`cadaclysm_scene_svg`] -- the scene's `svg_text` slot untouched.
 *
 * # Safety
 * As `cadaclysm_scene_svg`.
 */
bool cadaclysm_node_svg(const struct CadaclysmScene *scene,
                        uint32_t node,
                        const char *path,
                        const struct CadaclysmSvgOptions *options);

/**
 * This part's silhouette curves as Bézier segments -- the curves where its
 * surfaces turn away from the eye, which no edge of the body lies on.
 *
 * The eye is the options' own view words (`up`, `azimuth`, `elevation`,
 * `fov`), so the same options that draw a picture ask about the same eye.
 * `tolerance` and `width` are read together, as a page tolerance turned into
 * a world one (`width` is how the page fraction `tolerance / width` is
 * read off, so it is read, not ignored, despite naming a page dimension).
 * `size` is checked (as every struct here is) but names no camera word.
 * `height`, `margin`, `stroke*`, `background` and `flags` are unread --
 * `flags` in particular: a silhouette query asks for an eye and a
 * tolerance, never a line set, so `flags = 0` (no line set at all, which a
 * drawing refuses) is accepted here same as any other value of it.
 *
 * The arrays borrow from the scene and are **valid until the next silhouette
 * call on this scene**, like `cadaclysm_node_svg_text`'s string and unlike the
 * edge accessors, which can cache per node because they take no eye -- one
 * slot serves every node, so a different node's call replaces this one's too.
 * A refused call leaves the slot, and any pointer a caller already holds from
 * it, untouched. Two threads calling this on one scene free each other's
 * arrays: callers sharing a scene across threads serialise their silhouette
 * calls (and the reads of what they return) themselves, the same contract
 * `cadaclysm_scene_svg_text` documents for `svg_text`.
 *
 * A body with no silhouette (no exact B-rep, or no face of it that this eye
 * turns away from -- every face planar, like a cube's, which no eye does) gives
 * all-null and count 0, which is not an error and sets no `last_error` of its
 * own; the call clears the thread's error slot at entry, as the next paragraph
 * says.
 *
 * A body this call cannot *measure* is a different answer: one with neither
 * sampled space edges nor a declared bounding box gives no box to derive the
 * eye's distance and the world tolerance from, and is **refused** with
 * `last_error` set, rather than answered for. Check `last_error` to tell that
 * apart from the empty answer above: this call **clears the thread's error at
 * entry**, so after a call that returned count 0, `last_error` is null for the
 * empty answer and holds the reason for a refusal, whatever an earlier,
 * unrelated call left there. (Both answers return the same all-null struct, so
 * `last_error` is the only thing that tells them apart -- which is why the
 * clear is needed: it is the same rule `cadaclysm_query` follows at its own
 * entry. Without it a host following the documented rule would read someone
 * else's stale failure as why this body has no silhouette.) A whole-scene
 * drawing can still draw such a body's silhouette, because it frames the
 * scene rather than the body.
 *
 * # Safety
 * `scene` null or from `cadaclysm_open`; `options` null or a struct filled by
 * [`cadaclysm_svg_options_init`].
 */
struct CadaclysmBeziers64 cadaclysm_node_silhouette_beziers(const struct CadaclysmScene *scene,
                                                            uint32_t node,
                                                            const struct CadaclysmSvgOptions *options);

/**
 * Split a mesh into meshlets, optionally with the coarser levels above them.
 *
 * `positions` and `normals` are three floats a vertex; `normals` may be null. `indices` is
 * three per triangle.
 *
 * `max_triangles` and `max_vertices` are **the consumer's own limits, and there is no
 * default**, because a meshlet built for one consumer cannot be handed to another: Nanite
 * packs a triangle count in 7 bits and a vertex count in 8, so its limits are 128 and 256,
 * while a mesh-shader pipeline caps at 124 and 64. The vertex cap is the one that bites,
 * since vertices are shared and a meshlet can sit well under its triangle limit while
 * walking past its vertex limit.
 *
 * With `levels` zero the result is one level of meshlets. With it non-zero, each level is
 * grouped, simplified with its outer boundary held, and split again, until one meshlet is
 * left; `cadaclysm_meshlet_level` and `cadaclysm_meshlet_children` say which is which.
 *
 * Null on failure, with `cadaclysm_last_error` saying why. Free with
 * [`cadaclysm_meshlets_free`].
 *
 * # Safety
 *
 * The three arrays must hold what their counts say.
 */
struct CadaclysmMeshlets *cadaclysm_meshlets_build(const float *positions,
                                                   const float *normals,
                                                   size_t vertex_count,
                                                   const uint32_t *indices,
                                                   size_t index_count,
                                                   uint32_t max_triangles,
                                                   uint32_t max_vertices,
                                                   int32_t levels);

/**
 * How many meshlets a build came to, over every level.
 *
 * # Safety
 *
 * The handle must be one [`cadaclysm_meshlets_build`] returned, or null.
 */
uint32_t cadaclysm_meshlets_count(const struct CadaclysmMeshlets *handle);

/**
 * How many triangles one meshlet holds.
 *
 * # Safety
 *
 * As [`cadaclysm_meshlets_count`].
 */
uint32_t cadaclysm_meshlet_triangle_count(const struct CadaclysmMeshlets *handle, uint32_t index);

/**
 * How many vertices one meshlet holds.
 *
 * # Safety
 *
 * As [`cadaclysm_meshlets_count`].
 */
uint32_t cadaclysm_meshlet_vertex_count(const struct CadaclysmMeshlets *handle, uint32_t index);

/**
 * Which level a meshlet belongs to; 0 is full detail.
 *
 * # Safety
 *
 * As [`cadaclysm_meshlets_count`].
 */
uint32_t cadaclysm_meshlet_level(const struct CadaclysmMeshlets *handle, uint32_t index);

/**
 * Which group of its level a meshlet belongs to.
 *
 * Groups are simplified together, and the boundary between them is what must not move.
 *
 * # Safety
 *
 * As [`cadaclysm_meshlets_count`].
 */
uint32_t cadaclysm_meshlet_group(const struct CadaclysmMeshlets *handle, uint32_t index);

/**
 * How far a meshlet's geometry may sit from the original, in the mesh's own units.
 *
 * # Safety
 *
 * As [`cadaclysm_meshlets_count`].
 */
float cadaclysm_meshlet_error(const struct CadaclysmMeshlets *handle, uint32_t index);

/**
 * How many meshlets one stands in for. Zero at level 0.
 *
 * # Safety
 *
 * As [`cadaclysm_meshlets_count`].
 */
uint32_t cadaclysm_meshlet_child_count(const struct CadaclysmMeshlets *handle, uint32_t index);

/**
 * Three floats a vertex.
 *
 * # Safety
 *
 * `out` must have room for `3 * cadaclysm_meshlet_vertex_count` floats.
 */
void cadaclysm_meshlet_positions(const struct CadaclysmMeshlets *handle,
                                 uint32_t index,
                                 float *out);

/**
 * Three floats a vertex, or nothing where the mesh carried no normals.
 *
 * # Safety
 *
 * `out` must have room for `3 * cadaclysm_meshlet_vertex_count` floats.
 */
void cadaclysm_meshlet_normals(const struct CadaclysmMeshlets *handle, uint32_t index, float *out);

/**
 * Three indices a triangle, into this meshlet's own vertices.
 *
 * # Safety
 *
 * `out` must have room for `3 * cadaclysm_meshlet_triangle_count` indices.
 */
void cadaclysm_meshlet_indices(const struct CadaclysmMeshlets *handle,
                               uint32_t index,
                               uint32_t *out);

/**
 * The meshlets this one stands in for, as indices into the same build.
 *
 * # Safety
 *
 * `out` must have room for `cadaclysm_meshlet_child_count` indices.
 */
void cadaclysm_meshlet_children(const struct CadaclysmMeshlets *handle,
                                uint32_t index,
                                uint32_t *out);

/**
 * Release a build.
 *
 * # Safety
 *
 * The handle must have come from [`cadaclysm_meshlets_build`] and not been freed.
 */
void cadaclysm_meshlets_free(struct CadaclysmMeshlets *handle);

/**
 * Fill `options` with `size` set and every default in place: a chordal tolerance and no size
 * ceiling, exactly as `FemOptions::default()` states them -- the numbers are not restated
 * here, so the two cannot drift.
 *
 * **This is the one call the size rule does not protect.** [`cadaclysm_node_fem_mesh`] reads
 * only the fields `size` says are there, so a caller built against an older header is safe
 * against a newer library. This function has no such input to read: it writes
 * `sizeof(CadaclysmFemOptions)` bytes as **this library** knows that type, and a caller
 * compiled against an older, shorter header has only that many bytes of stack local to
 * receive them into. Its header must be at least as new as the library it links.
 *
 * # Safety
 * `options` must be null, or point at writable storage of at least
 * `sizeof(CadaclysmFemOptions)` bytes, `sizeof` taken from a header at least as new as this
 * library -- see above.
 */
void cadaclysm_fem_options_init(struct CadaclysmFemOptions *options);

/**
 * One node's mesh for a solver: nodes welded by bits, triangles wound outward, each node
 * tagged with the lowest-dimension B-rep entity it lies on, and every crack reported rather
 * than closed.
 *
 * `placement` is null (the identity) or sixteen doubles, column-major, as
 * [`cadaclysm_node_bounds_placed`](crate::cadaclysm_node_bounds_placed) takes them; it is
 * applied in `f64` throughout. `options` is null (every default) or a struct filled by
 * [`cadaclysm_fem_options_init`] -- whose **`max_size` bounds the boundary segments and merely
 * targets the interior**, and one small enough beside the body to reach the mesher's own piece
 * and station ceilings is not honoured at all: `CadaclysmFemMeshView::longest_edge` is what the
 * mesh actually came to, and the figure a caller that asked for an element size checks to find
 * out whether it got one. `tolerance` alone decides how closely the boundary follows the
 * geometry. (Also on `CadaclysmFemOptions::max_size` and `CadaclysmFemMeshView::longest_edge`,
 * and stated here because a C reader meets a struct member's own comment nowhere but the header
 * itself -- the docs pages carry a struct as its declaration alone.)
 *
 * **The space is the body's, not the scene's, for a B-rep -- and the scene's for a mesh.**
 * A B-rep body's FEM mesh is in the **file's own units and axes**, whatever convention the
 * scene was opened with, because it is taken off the brep
 * [`cadaclysm_node_brep`](crate::cadaclysm_node_brep) hands over and that brep is in the
 * file's own units and axes for the reason stated there: a convention converts what is
 * drawn, and converting a brep would mean rebuilding it. A node with no brep falls back to
 * the scene's own mesh, which **is** converted, so it comes back in the scene's convention.
 * **`CadaclysmFemMeshView::from_mesh` is the flag that says which one a caller got**, and
 * under a non-NATIVE convention the two are different spaces: a caller mixing these nodes
 * with [`cadaclysm_node_transform`](crate::cadaclysm_node_transform) on a Y-up scene gets a
 * rotated part unless it reads that flag.
 *
 * The mesh fallback is wound counter-clockwise about the outward normal first, as
 * [`cadaclysm_node_save_mesh`](crate::cadaclysm_node_save_mesh) winds it and for the same
 * reason: a solver mesh is a file, not a frame, and a clockwise-convention scene's mesh
 * handed over as it stands reads inside out.
 *
 * In the part's own frame and following the same hop from an instance to the shape it draws
 * that [`cadaclysm_node_mesh`](crate::cadaclysm_node_mesh) follows: a node instanced six
 * times meshes once, where it is defined.
 *
 * **A cracked body is not a failure.** It comes back with `watertight` false and its cracks
 * in `open_edges` / `folded_edges`; nothing is welded shut to make it look sound. Null, with
 * [`cadaclysm_last_error`](crate::cadaclysm_last_error) saying why, for a bad tolerance or
 * size, a non-finite or singular placement, a node with neither a brep nor a mesh, and a
 * body that meshes to no triangles at all.
 *
 * Free it with [`cadaclysm_fem_mesh_free`].
 *
 * # Safety
 * `scene` must be null or a live handle from [`cadaclysm_open`](crate::cadaclysm_open);
 * `placement` null or sixteen readable doubles; `options` null or a struct whose `size`
 * bytes are readable.
 */
struct CadaclysmFemMesh *cadaclysm_node_fem_mesh(const struct CadaclysmScene *scene,
                                                 uint32_t node,
                                                 const double *placement,
                                                 const struct CadaclysmFemOptions *options);

/**
 * The flat arrays and the summary of one FEM mesh, into `out`.
 *
 * `false`, with [`cadaclysm_last_error`](crate::cadaclysm_last_error), for a null handle or
 * a null `out`; nothing is written in that case.
 *
 * # Safety
 * `m` must be null or a handle from [`cadaclysm_node_fem_mesh`] that has not been freed;
 * `out` must be null or point at writable storage for one `CadaclysmFemMeshView`.
 */
bool cadaclysm_fem_mesh_view(const struct CadaclysmFemMesh *m, struct CadaclysmFemMeshView *out);

/**
 * B-rep edge `i` of a FEM mesh, into `out`.
 *
 * `false`, with [`cadaclysm_last_error`](crate::cadaclysm_last_error), for a null handle, a
 * null `out`, or an `i` at or past `CadaclysmFemMeshView::edge_count`; nothing is written in
 * that case.
 *
 * # Safety
 * As [`cadaclysm_fem_mesh_view`], with `out` a `CadaclysmFemEdge`.
 */
bool cadaclysm_fem_mesh_edge(const struct CadaclysmFemMesh *m,
                             uint32_t i,
                             struct CadaclysmFemEdge *out);

/**
 * B-rep vertex `i` of a FEM mesh, into `out`.
 *
 * `false`, with [`cadaclysm_last_error`](crate::cadaclysm_last_error), for a null handle, a
 * null `out`, or an `i` at or past `CadaclysmFemMeshView::vertex_count`; nothing is written
 * in that case. A vertex with no node and no position is **not** a failure: it comes back
 * `true` with `node == CADACLYSM_NONE` and `has_position == false`.
 *
 * # Safety
 * As [`cadaclysm_fem_mesh_view`], with `out` a `CadaclysmFemVertex`.
 */
bool cadaclysm_fem_mesh_vertex(const struct CadaclysmFemMesh *m,
                               uint32_t i,
                               struct CadaclysmFemVertex *out);

/**
 * Crack `i`: a directed mesh edge `(a, b)` with no `(b, a)`, and the B-rep edge both nodes
 * lie on or [`CADACLYSM_NONE`] where they share none.
 *
 * `false`, with [`cadaclysm_last_error`](crate::cadaclysm_last_error), for a null handle, a
 * null out-pointer, or an `i` at or past `CadaclysmFemMeshView::open_edge_count`.
 *
 * **Empty unless the body's topology is closed -- for a B-rep body.** A mesh-only body
 * (`CadaclysmFemMeshView::from_mesh`) carries no topology to say whether it ought to close,
 * so its census always runs over the welded triangles, and an empty one there really does
 * mean "nothing found". `CadaclysmFemMeshView::watertight` states both contracts and which
 * of them a caller is holding.
 *
 * # Safety
 * `m` as [`cadaclysm_fem_mesh_view`]; `a`, `b` and `brep_edge` each null or a writable
 * `uint32_t`.
 */
bool cadaclysm_fem_mesh_open_edge(const struct CadaclysmFemMesh *m,
                                  uint32_t i,
                                  uint32_t *a,
                                  uint32_t *b,
                                  uint32_t *brep_edge);

/**
 * Fold `i`: a directed mesh edge used by more than one triangle, with its B-rep edge as
 * [`cadaclysm_fem_mesh_open_edge`] reports one.
 *
 * **A body can be folded without being open**, and the closure census's own pinned rows are
 * folds: a caller that checks only `open_edge_count` calls such a body sound. `false`, with
 * [`cadaclysm_last_error`](crate::cadaclysm_last_error), for a null handle, a null
 * out-pointer, or an `i` at or past `CadaclysmFemMeshView::folded_edge_count`.
 *
 * # Safety
 * As [`cadaclysm_fem_mesh_open_edge`].
 */
bool cadaclysm_fem_mesh_folded_edge(const struct CadaclysmFemMesh *m,
                                    uint32_t i,
                                    uint32_t *a,
                                    uint32_t *b,
                                    uint32_t *brep_edge);

/**
 * How many pairs of this mesh's triangles pass through each other: the rows
 * [`cadaclysm_fem_mesh_crossing`] reads. 0, with [`cadaclysm_last_error`](crate::cadaclysm_last_error),
 * for a null handle.
 *
 * **In its own function because `CadaclysmFemMeshView` cannot grow**: callers allocate the
 * view, and a new member would have this library write past the end of every v0.7 caller's.
 *
 * A mesh is ready for a volume mesher when `CadaclysmFemMeshView::watertight` is true **and**
 * this is 0: the census the view reports is topological, and cannot see a surface passing
 * through itself.
 *
 * # Safety
 * `m` as [`cadaclysm_fem_mesh_view`].
 */
uint32_t cadaclysm_fem_mesh_crossing_count(const struct CadaclysmFemMesh *m);

/**
 * Crossing `i`: the triangles `a < b` that pass through each other -- an edge of one through
 * the other's interior. Their B-rep faces are `triangle_face[a]` and `triangle_face[b]`.
 *
 * `false`, with [`cadaclysm_last_error`](crate::cadaclysm_last_error), for a null handle, a
 * null out-pointer, or an `i` at or past [`cadaclysm_fem_mesh_crossing_count`]; nothing is
 * written then.
 *
 * # Safety
 * `m` as [`cadaclysm_fem_mesh_view`]; `a` and `b` each null or a writable `uint32_t`.
 */
bool cadaclysm_fem_mesh_crossing(const struct CadaclysmFemMesh *m,
                                 uint32_t i,
                                 uint32_t *a,
                                 uint32_t *b);

/**
 * Write the mesh to `path` as a Gmsh 4.1 ASCII `.msh`: an entity per B-rep vertex, edge and
 * face, a volume where the body closes, and a physical group naming each.
 *
 * The same bytes [`cadaclysm_fem_mesh_msh_text`] returns, from the same writer -- the text
 * goes straight to the file rather than through the handle's slot, so a `_msh_text` call on
 * the same handle from another thread cannot free it under the write.
 *
 * `false`, with [`cadaclysm_last_error`](crate::cadaclysm_last_error), for a null handle, no
 * path, a mesh the writer refuses, or a file it cannot write.
 *
 * # Safety
 * `m` as [`cadaclysm_fem_mesh_view`]; `path` must be null or a valid C string.
 */
bool cadaclysm_fem_mesh_save_msh(const struct CadaclysmFemMesh *m, const char *path);

/**
 * The mesh as Gmsh 4.1 ASCII `.msh` text, borrowed from the handle.
 *
 * The text belongs to the handle and is replaced by the next call on it: the previous text
 * is freed under the lock, so the pointer that dies is the one a **previous** call returned,
 * never one this call hands out. It dies for good with
 * [`cadaclysm_fem_mesh_free`]. A caller that wants to keep it copies it.
 *
 * One handle, one slot -- not one per scene as `cadaclysm_scene_svg_text`'s is, so two
 * threads working on two handles never free each other's text. Two calls on **one** handle
 * still race, as any two writes to one slot do: a caller that asks twice reads the first
 * answer before it asks again, or writes files with [`cadaclysm_fem_mesh_save_msh`], which
 * never touches the slot.
 *
 * Null, with [`cadaclysm_last_error`](crate::cadaclysm_last_error), for a null handle or a
 * mesh the writer refuses -- the writer states a field it cannot honour, and that refusal
 * arrives here as a message, not as a crash.
 *
 * # Safety
 * `m` must be null or a handle from [`cadaclysm_node_fem_mesh`] that has not been freed.
 */
const char *cadaclysm_fem_mesh_msh_text(const struct CadaclysmFemMesh *m);

/**
 * Release a FEM mesh, and with it every pointer any accessor handed out and the `.msh` text.
 * Null is a no-op.
 *
 * # Safety
 * `m` must have come from [`cadaclysm_node_fem_mesh`] and not been freed.
 */
void cadaclysm_fem_mesh_free(struct CadaclysmFemMesh *m);

/**
 * One B-rep face index per triangle of [`cadaclysm_node_mesh`](crate::cadaclysm_node_mesh),
 * numbered as [`cadaclysm_node_surfaces`](crate::cadaclysm_node_surfaces) numbers faces
 * (face `f` is `surfaces.faces[f]`), and the triangle count written to `count`.
 *
 * A triangle whose face has no entry in `surfaces.faces` -- a zero-area face the surface
 * build skips, so the list is packed and the faces after it move down one -- holds
 * [`CADACLYSM_NONE`](crate::CADACLYSM_NONE) (`UINT32_MAX`) instead of a face number. Every
 * other entry is below `surfaces.face_count`.
 *
 * NULL, with `*count` 0, for a part with no B-rep behind its triangles: a mesh the file
 * carried, a CSG body, a reader that does not track faces. Meshes the part if it has not
 * been. The pointer borrows from the scene like the mesh's own and is good until the scene
 * is closed or [`cadaclysm_forget_meshes`](crate::cadaclysm_forget_meshes) is called.
 * Instances answer for the shape they instance, as `cadaclysm_node_mesh` does.
 *
 * # Safety
 * `scene` null or a live scene; `count` null or writable.
 */
const uint32_t *cadaclysm_node_mesh_faces(const struct CadaclysmScene *scene,
                                          uint32_t node,
                                          uint32_t *count);

/**
 * One B-rep face index per triangle of [`cadaclysm_node_mesh`](crate::cadaclysm_node_mesh),
 * in the B-rep's own face order -- the index a PMI target names
 * ([`cadaclysm_pmi_target`](crate::cadaclysm_pmi_target)) -- and the triangle count written to
 * `count`. [`cadaclysm_node_mesh_faces`] numbers the same faces as the packed surface list
 * does, which differs where a zero-area face is skipped there: from that face on, its numbers
 * are one lower, and the skipped face's own triangles hold `CADACLYSM_NONE`. Here every
 * triangle names its face.
 *
 * NULL, with `*count` 0, where `cadaclysm_node_mesh_faces` is NULL. Meshes the part if it has
 * not been; borrowed from the scene the same way and for as long. Instances answer for the
 * shape they instance.
 *
 * # Safety
 * `scene` null or a live scene; `count` null or writable.
 */
const uint32_t *cadaclysm_node_mesh_brep_faces(const struct CadaclysmScene *scene,
                                               uint32_t node,
                                               uint32_t *count);

/**
 * The worst distance, in the part's own frame and units, from this part's display mesh to
 * the exact surfaces it was meshed from: measured once, against the face
 * [`cadaclysm_node_mesh_faces`] names for each triangle, and kept. Negative
 * when it cannot be known -- no B-rep, no face list. What a ray tracer offsets a ray by when it
 * starts on an exact surface and tests against these triangles.
 *
 * Closed form on the analytic faces (planes, cylinders, cones, spheres, tori), at every
 * triangle's three edge midpoints and its centroid (a flat triangle on a doubly curved face
 * sags deepest inside); exact on spheres, where the deepest point of the triangle is used.
 * Where any triangle is on a freeform face (NURBS, revolutions, extrusions), or names no face,
 * the figure is no less than the mesher's own sag at default quality, the part's largest
 * bounding-box axis over 217 -- an overstatement, the safe side for a ray offset.
 *
 * # Safety
 * `scene` null or a live scene.
 */
double cadaclysm_node_mesh_deviation(const struct CadaclysmScene *scene, uint32_t node);

/**
 * How many PMI items the file carries: its datums, datum targets, dimensions, geometric
 * tolerances, notes and surface finishes, and the drawn presentation that presents none of
 * them. Indexed 0 to count - 1 in the reader's order. 0 for a file with none, which is
 * most files: a STEP AP242 file is the one that usually has some.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
uint32_t cadaclysm_pmi_count(const struct CadaclysmScene *scene);

/**
 * What the item is, a [`CadaclysmPmiKind`] value, or -1 past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
int32_t cadaclysm_pmi_kind(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * What the item is, as the lower-case word every wrapper uses: `"datum"`,
 * `"datum_target"`, `"dimension"`, `"tolerance"`, `"note"`, `"surface_finish"` or
 * `"graphical"`. Null past the end. Static: it outlives the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
const char *cadaclysm_pmi_kind_name(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * A tolerance's class (`"flatness"`, `"position"`, `"surface_profile"`, ...) or a
 * dimension's (`"diameter"`, `"radius"`, `"linear_distance"`, `"angular_location"`, ...);
 * `""` where the kind has no subtype. Null past the end. Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
const char *cadaclysm_pmi_type(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * The file's own name for the item, `""` where it gives none. Null past the end.
 * Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
const char *cadaclysm_pmi_name(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * A datum's letter (`"A"`) or a datum target's id (`"A1"`); `""` for every other kind.
 * Null past the end. Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
const char *cadaclysm_pmi_label(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * A note's text, or anything else the file says about the item in words; `""` where it
 * says nothing. Null past the end. Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
const char *cadaclysm_pmi_text(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * The item as a drawing writes it, in UTF-8 with the standard symbols: a tolerance's
 * feature control frame (`"⌖ ⌀0.2 Ⓜ | A | B | C"`), a dimension's text (`"⌀12.7 ±0.1"`,
 * `"60° ±0.5°"`), a datum's letter, a note's text, presentation's name. Built from the
 * item's fields, so it reads the same whichever format the item came from. Null past the
 * end. Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
const char *cadaclysm_pmi_callout(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * A dimension's nominal or a tolerance's zone, in document length units (angles in
 * radians: a dimension whose type is `"angular_location"` or `"angular_size"`). NaN where
 * the file gives none, and past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
double cadaclysm_pmi_value(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * A dimension's lower deviation from its nominal, signed (`-0.1`), in the units of
 * [`cadaclysm_pmi_value`]. NaN where the file gives none, and past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
double cadaclysm_pmi_lower(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * A dimension's upper deviation from its nominal, signed (`+0.2`), as
 * [`cadaclysm_pmi_lower`] gives the lower one.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
double cadaclysm_pmi_upper(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * A dimension's limits-and-fits class (`"H7"`, `"g6"`), `""` where it has none. Null past
 * the end. Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
const char *cadaclysm_pmi_fit(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * How many modifiers the item has. 0 past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
uint32_t cadaclysm_pmi_modifier_count(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * One modifier: the ISO 1101 / ASME Y14.5 letters for the material and zone modifiers
 * (`"M"`, `"L"`, `"F"`, `"P"`, `"T"`, `"U"`, `"ST"`, `"CZ"`, ...) and words for the rest
 * (`"all_around"`, `"basic"`, `"diameter_zone"` for a zone written with ⌀, ...). Null past
 * either end. Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
const char *cadaclysm_pmi_modifier(const struct CadaclysmScene *scene,
                                   uint32_t item_index,
                                   uint32_t modifier);

/**
 * How many datums a tolerance's datum reference frame has, in compartment order. 0 for
 * every other kind, and past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
uint32_t cadaclysm_pmi_datum_count(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * One datum of the frame: its letter (`"A"`), or a common datum's (`"A-B"`). Null past
 * either end. Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
const char *cadaclysm_pmi_datum_label(const struct CadaclysmScene *scene,
                                      uint32_t item_index,
                                      uint32_t datum);

/**
 * That datum's modifiers, comma-joined (`"M"`, `"M,P"`), `""` where it has none. Null
 * past either end. Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
const char *cadaclysm_pmi_datum_modifiers(const struct CadaclysmScene *scene,
                                          uint32_t item_index,
                                          uint32_t datum);

/**
 * How many elements the item annotates. 0 for an item the file ties to no geometry, and
 * past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
uint32_t cadaclysm_pmi_target_count(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * One element the item annotates, sorted and without repeats: writes the node
 * (an index for [`cadaclysm_node_name`](crate::cadaclysm_node_name) and the other node calls), the element's
 * kind (a [`CadaclysmPmiElement`] value), its index -- for a face its position among
 * the node's B-rep faces, for an edge the B-rep's id for it (the one
 * [`cadaclysm_brep_edge_tolerance`](crate::cadaclysm_brep_edge_tolerance) takes), 0 for the body -- and its side: 0, or 1
 * for the second side of a location dimension, which runs from side 0 to side 1. Returns
 * true; false past either end, with every out-parameter set to [`CADACLYSM_NONE`]. Any
 * out-parameter may be null.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open); each
 * out-parameter null or a writable `uint32_t`.
 */
bool cadaclysm_pmi_target(const struct CadaclysmScene *scene,
                          uint32_t item_index,
                          uint32_t target,
                          uint32_t *node,
                          uint32_t *element_kind,
                          uint32_t *index,
                          uint32_t *side);

/**
 * A per-unit tolerance's unit, in document length units: the length its zone holds over
 * (per unit length), or, per unit area, a square's side, a rectangle's first side, a
 * circle's diameter (see [`cadaclysm_pmi_unit_area`]). NaN for a zone over the whole
 * feature, and past the end. The callout writes it after the zone: `"⏥ 0.05/25×25"`.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
double cadaclysm_pmi_unit_size(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * A rectangular unit area's second side, in document length units; NaN otherwise, and
 * past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
double cadaclysm_pmi_unit_second_size(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * A per-unit tolerance's unit area: `"square"`, `"rectangular"` or `"circular"`; `""`
 * for a unit length or no unit. Null past the end. Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
const char *cadaclysm_pmi_unit_area(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * How many saved views the file carries: named cameras, each showing some of the PMI
 * items (a STEP AP242 file's `DRAUGHTING_MODEL`s holding a `CAMERA_MODEL_D3`, or a
 * `.3dm` file's named views, which show no items). Indexed 0 to count - 1 in the file's
 * order. 0 for a file with none.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
uint32_t cadaclysm_pmi_view_count(const struct CadaclysmScene *scene);

/**
 * A saved view's name (`"MBD_A"`, `"Front"`), `""` where the file gives none. Null past
 * the end. Borrows from the scene.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
const char *cadaclysm_pmi_view_name(const struct CadaclysmScene *scene, uint32_t view_index);

/**
 * A saved view's camera, as 14 doubles written to `out`: the eye (x, y, z) in document
 * coordinates; the unit direction it looks in (x, y, z); the unit up direction (x, y, z);
 * the distance from the eye to the view plane; the view window's width and height on
 * that plane; the front and back clipping planes' distances from the eye (NaN where the
 * view does not clip). Lengths in document units. Returns true; false past the end,
 * writing nothing.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open);
 * `out` null or room for 14 doubles.
 */
bool cadaclysm_pmi_view_camera(const struct CadaclysmScene *scene,
                               uint32_t view_index,
                               double *out);

/**
 * 1 for a saved view with a perspective (central) projection, 0 for a parallel one, -1
 * past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
int32_t cadaclysm_pmi_view_perspective(const struct CadaclysmScene *scene, uint32_t view_index);

/**
 * How many PMI items a saved view shows. 0 past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
uint32_t cadaclysm_pmi_view_item_count(const struct CadaclysmScene *scene, uint32_t view_index);

/**
 * One item a saved view shows, as the index [`cadaclysm_pmi_kind`] and the other item
 * calls take; ascending. [`CADACLYSM_NONE`] past either end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
uint32_t cadaclysm_pmi_view_item(const struct CadaclysmScene *scene,
                                 uint32_t view_index,
                                 uint32_t item);

/**
 * How many section planes a saved view cuts the model with (a STEP AP242
 * `CAMERA_MODEL_D3_MULTI_CLIPPING`'s planes): the model is shown only where it lies
 * behind every one of them. 0 for a view that does not cut, and past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
uint32_t cadaclysm_pmi_view_clip_plane_count(const struct CadaclysmScene *scene,
                                             uint32_t view_index);

/**
 * One of a saved view's section planes, as 6 doubles written to `out`: a point on the
 * plane (x, y, z) in document coordinates, then its unit normal (x, y, z). The view keeps
 * the model on the side the normal points away from and cuts off the side it points to.
 * Returns true; false past either end, writing nothing.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open);
 * `out` null or room for 6 doubles.
 */
bool cadaclysm_pmi_view_clip_plane(const struct CadaclysmScene *scene,
                                   uint32_t view_index,
                                   uint32_t plane,
                                   double *out);

/**
 * How many polylines draw the item: its presentation as the file drew it (the frame's
 * box and text strokes, the leader, the dimension and extension lines). 0 for an item
 * the file does not draw, and past the end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open).
 */
uint32_t cadaclysm_pmi_polyline_count(const struct CadaclysmScene *scene, uint32_t item_index);

/**
 * One of those polylines. Returns its point count, and when `capacity` (in points) is at
 * least that, writes the points to `points_out` as x, y, z doubles, in the document's
 * coordinates (the space node transforms place parts in). So a capacity of 0, with
 * `points_out` null, asks the count. 0 past either end.
 *
 * # Safety
 * `scene` must be null or a handle from [`cadaclysm_open`](crate::cadaclysm_open);
 * `points_out` null or room for `3 * capacity` doubles.
 */
uint32_t cadaclysm_pmi_polyline(const struct CadaclysmScene *scene,
                                uint32_t item_index,
                                uint32_t polyline,
                                double *points_out,
                                uint32_t capacity);

#ifdef __cplusplus
}  // extern "C"
#endif  // __cplusplus

#endif  /* CADACLYSM_H */
