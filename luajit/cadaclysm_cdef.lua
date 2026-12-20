-- Generated from crates/cadaclysm-capi/include/cadaclysm.h by gen_cdef.py. Do not edit; rerun the script.
return [[
static const uint32_t CADACLYSM_NONE = 0xffffffff;

static const uint32_t CADACLYSM_UNITY_HULL_LIMIT = 255;

static const uint32_t CADACLYSM_LOD_LEVELS = 3;

static const uint32_t CADACLYSM_WINDOW_NONE = 0;

static const uint32_t CADACLYSM_WINDOW_X11 = 1;

static const uint32_t CADACLYSM_WINDOW_WAYLAND = 2;

static const uint32_t CADACLYSM_WINDOW_WIN32 = 3;

static const uint32_t CADACLYSM_WINDOW_APPKIT = 4;

static const uint32_t CADACLYSM_SVG_TRANSPARENT = 0xffffffff;

static const uint32_t CADACLYSM_SVG_EDGES = 1;

static const uint32_t CADACLYSM_SVG_CURVES = 2;

static const uint32_t CADACLYSM_SVG_ISOCURVES = 4;

static const uint32_t CADACLYSM_SVG_POLYLINES = 8;

static const uint32_t CADACLYSM_SVG_SILHOUETTES = 16;

typedef enum CadaclysmAxis {
  CADACLYSM_AXIS_X = 0,
  CADACLYSM_AXIS_Y = 1,
  CADACLYSM_AXIS_Z = 2,
  CADACLYSM_AXIS_NEG_X = 3,
  CADACLYSM_AXIS_NEG_Y = 4,
  CADACLYSM_AXIS_NEG_Z = 5,
} CadaclysmAxis;

typedef enum CadaclysmWinding {

  CADACLYSM_WINDING_COUNTER_CLOCKWISE = 0,

  CADACLYSM_WINDING_CLOCKWISE = 1,
} CadaclysmWinding;

typedef enum CadaclysmValueKind {

  CadaclysmValueNone = 0,
  CadaclysmValueText = 1,
  CadaclysmValueInteger = 2,
  CadaclysmValueReal = 3,
  CadaclysmValueBoolean = 4,

  CadaclysmValueList = 5,

  CadaclysmValueReference = 6,
} CadaclysmValueKind;

typedef enum CadaclysmConvention {
  CADACLYSM_NATIVE = 0,
  CADACLYSM_UNREAL = 1,
  CADACLYSM_UNITY = 2,
  CADACLYSM_Y_UP = 3,
  CADACLYSM_BLENDER = 4,
} CadaclysmConvention;

typedef enum CadaclysmMeshUvs {
  CADACLYSM_UV_NONE = 0,

  CADACLYSM_UV_WORLD_SCALE = 1,
} CadaclysmMeshUvs;

typedef enum CadaclysmMeshColors {
  CADACLYSM_COLORS_NONE = 0,
  CADACLYSM_COLORS_PER_FACE = 1,
} CadaclysmMeshColors;

typedef enum CadaclysmAlphaMode {

  CADACLYSM_ALPHA_OPAQUE = 0,

  CADACLYSM_ALPHA_MASK = 1,

  CADACLYSM_ALPHA_BLEND = 2,
} CadaclysmAlphaMode;

typedef enum CadaclysmWrap {
  CADACLYSM_WRAP_REPEAT = 0,
  CADACLYSM_WRAP_MIRRORED_REPEAT = 1,
  CADACLYSM_WRAP_CLAMP_TO_EDGE = 2,
} CadaclysmWrap;

typedef enum CadaclysmFilter {

  CADACLYSM_FILTER_LINEAR = 0,
  CADACLYSM_FILTER_NEAREST = 1,
} CadaclysmFilter;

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

typedef enum CadaclysmMotion {
  CADACLYSM_MOTION_ROTATION = 0,
  CADACLYSM_MOTION_TRANSLATION = 1,
} CadaclysmMotion;

typedef enum CadaclysmFreedomAxis {
  CADACLYSM_FREEDOM_X = 0,
  CADACLYSM_FREEDOM_Y = 1,
  CADACLYSM_FREEDOM_Z = 2,
} CadaclysmFreedomAxis;

typedef enum CadaclysmInterpolation {
  CADACLYSM_INTERPOLATION_UNDEFINED = 0,
  CADACLYSM_INTERPOLATION_DISCONTINUOUS = 1,
  CADACLYSM_INTERPOLATION_SYNCHRONOUS = 2,
  CADACLYSM_INTERPOLATION_LINEAR = 3,
} CadaclysmInterpolation;

typedef enum CadaclysmScheduleKind {
  CADACLYSM_SCHEDULE_PLANNED = 0,
  CADACLYSM_SCHEDULE_ACTUAL = 1,
  CADACLYSM_SCHEDULE_BASELINE = 2,
  CADACLYSM_SCHEDULE_NOTDEFINED = 3,
  CADACLYSM_SCHEDULE_OTHER = 4,
} CadaclysmScheduleKind;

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

typedef enum CadaclysmLinkKind {
  CADACLYSM_LINK_FINISH_START = 0,
  CADACLYSM_LINK_START_START = 1,
  CADACLYSM_LINK_FINISH_FINISH = 2,
  CADACLYSM_LINK_START_FINISH = 3,
  CADACLYSM_LINK_NOTDEFINED = 4,
  CADACLYSM_LINK_OTHER = 5,
} CadaclysmLinkKind;

typedef enum CadaclysmDates {
  CADACLYSM_DATES_SCHEDULED = 0,
  CADACLYSM_DATES_ACTUAL = 1,
} CadaclysmDates;

typedef enum CadaclysmPhase {
  CADACLYSM_PHASE_UNBUILT = 0,
  CADACLYSM_PHASE_BUILDING = 1,
  CADACLYSM_PHASE_BUILT = 2,
  CADACLYSM_PHASE_DEMOLISHING = 3,
  CADACLYSM_PHASE_DEMOLISHED = 4,
} CadaclysmPhase;

typedef enum CadaclysmCalendarKind {
  CADACLYSM_CALENDAR_FIRSTSHIFT = 0,
  CADACLYSM_CALENDAR_SECONDSHIFT = 1,
  CADACLYSM_CALENDAR_THIRDSHIFT = 2,
  CADACLYSM_CALENDAR_NOTDEFINED = 3,
  CADACLYSM_CALENDAR_OTHER = 4,
} CadaclysmCalendarKind;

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

typedef enum CadaclysmDurationKind {
  CADACLYSM_DURATION_ELAPSED = 0,
  CADACLYSM_DURATION_WORK = 1,
  CADACLYSM_DURATION_NOTDEFINED = 2,
  CADACLYSM_DURATION_UNSET = 3,
} CadaclysmDurationKind;

typedef enum CadaclysmCalendarStatus {
  CADACLYSM_CALENDAR_STATUS_OK = 0,
  CADACLYSM_CALENDAR_STATUS_NOT_FINITE = 1,
  CADACLYSM_CALENDAR_STATUS_REVERSED = 2,
  CADACLYSM_CALENDAR_STATUS_NO_WORKING_TIME = 3,
  CADACLYSM_CALENDAR_STATUS_NO_SUCH_CALENDAR = 4,

  CADACLYSM_CALENDAR_STATUS_TOO_LONG = 5,
} CadaclysmCalendarStatus;

typedef enum CadaclysmPmiKind {

  CADACLYSM_PMI_DATUM = 0,

  CADACLYSM_PMI_DATUM_TARGET = 1,

  CADACLYSM_PMI_DIMENSION = 2,

  CADACLYSM_PMI_TOLERANCE = 3,

  CADACLYSM_PMI_NOTE = 4,

  CADACLYSM_PMI_SURFACE_FINISH = 5,

  CADACLYSM_PMI_GRAPHICAL = 6,
} CadaclysmPmiKind;

typedef enum CadaclysmPmiElement {

  CADACLYSM_PMI_ELEMENT_FACE = 0,

  CADACLYSM_PMI_ELEMENT_EDGE = 1,

  CADACLYSM_PMI_ELEMENT_BODY = 2,
} CadaclysmPmiElement;

typedef struct CadaclysmBrep CadaclysmBrep;

typedef struct CadaclysmFemMesh CadaclysmFemMesh;

typedef struct CadaclysmHeal CadaclysmHeal;

typedef struct CadaclysmHealth CadaclysmHealth;

typedef struct CadaclysmMeshlets CadaclysmMeshlets;

typedef struct CadaclysmPose CadaclysmPose;

typedef struct CadaclysmRecognize CadaclysmRecognize;

typedef struct CadaclysmScene CadaclysmScene;

typedef struct CadaclysmConventionSpec {
  enum CadaclysmAxis x;
  enum CadaclysmAxis y;
  enum CadaclysmAxis z;

  double units_per_metre;

  bool file_units;
  enum CadaclysmWinding winding;
} CadaclysmConventionSpec;

typedef struct CadaclysmCandidate {

  const char *name;

  const char *format;

  size_t depth;
} CadaclysmCandidate;

typedef size_t (*CadaclysmPick)(const struct CadaclysmCandidate *candidates,
                                size_t count,
                                void *user);

typedef struct CadaclysmOpenOptions {

  size_t size;

  uint32_t convention;

  const struct CadaclysmConventionSpec *spec;

  bool file_units;

  uint32_t uvs;

  uint32_t colors;

  double source_meters_per_unit;

  const char *const *schemas;
  size_t schema_count;

  const uint8_t *schema_text;
  size_t schema_length;

  CadaclysmPick pick;

  void *pick_user;

  uint32_t lightmap_resolution;

  double recognize_tolerance;

  const char *heal;
} CadaclysmOpenOptions;

typedef struct CadaclysmBounds {
  float min[3];
  float max[3];
} CadaclysmBounds;

typedef struct CadaclysmBounds64 {
  double min[3];
  double max[3];
} CadaclysmBounds64;

typedef struct CadaclysmAttribute {
  const char *name;
  enum CadaclysmValueKind kind;
  const char *text;
  int64_t integer;
  double real;
  bool boolean;
} CadaclysmAttribute;

typedef struct CadaclysmMesh {
  const float *positions;
  const float *normals;
  const float *uvs;

  const float *colors;
  const uint32_t *indices;
  uint32_t vertex_count;
  uint32_t index_count;
} CadaclysmMesh;

typedef struct CadaclysmMesh64 {
  const double *positions;
  const double *normals;
  const double *uvs;
  const float *colors;
  const uint32_t *indices;
  uint32_t vertex_count;
  uint32_t index_count;
} CadaclysmMesh64;

typedef struct CadaclysmCollision {

  uint32_t size;

  uint32_t shape;

  uint32_t confidence;

  uint32_t axis;

  double frame[16];
  double half_extent[3];
  double radius;

  double height;

  double error;
  uint32_t hull_vertex_count;
  uint32_t hull_index_count;
} CadaclysmCollision;

typedef struct CadaclysmCollisionHull {

  const float *positions;

  const uint32_t *indices;
  uint32_t vertex_count;
  uint32_t index_count;
} CadaclysmCollisionHull;

typedef struct CadaclysmFreedom {

  uint32_t motion;

  uint32_t axis;
  bool has_lower;

  double lower;
  bool has_upper;
  double upper;
} CadaclysmFreedom;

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

typedef struct CadaclysmElementState {
  uint32_t node;
  uint32_t phase;
  double progress;
  bool has_variance;
  double variance;
} CadaclysmElementState;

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

typedef struct CadaclysmPolylines {
  const float *positions;
  const uint32_t *counts;
  uint32_t polyline_count;
  uint32_t vertex_count;
} CadaclysmPolylines;

typedef struct CadaclysmEdgeColors {
  const float *rgba;
  uint32_t count;
} CadaclysmEdgeColors;

typedef struct CadaclysmBeziers {
  const float *points;
  const float *weights;
  uint32_t count;
} CadaclysmBeziers;

typedef struct CadaclysmBeziers64 {
  const double *points;
  const double *weights;
  uint32_t count;
} CadaclysmBeziers64;

typedef struct CadaclysmFace {
  uint32_t kind;

  uint32_t reversed;

  uint32_t transposed;

  uint32_t reserved;
  float origin[4];
  float ax[4];
  float ay[4];
  float az[4];
  float domain[4];
  float scalars[4];

  uint32_t loop_start;
  uint32_t loop_count;

  uint32_t profile_start;
  uint32_t profile_count;

  uint32_t profile2_start;
  uint32_t profile2_count;

  uint32_t nurbs_start;
  uint32_t nurbs_count;
} CadaclysmFace;

typedef struct CadaclysmSurfaces {
  const struct CadaclysmFace *faces;
  uint32_t face_count;

  const uint32_t *loops;
  uint32_t loop_count;

  const float *points;
  uint32_t point_count;

  const float *profiles;
  uint32_t profile_count;

  const float *nurbs;
  uint32_t nurbs_count;

  const uint32_t *shared;
  uint32_t shared_count;

  const uint32_t *duplicate;
  uint32_t duplicate_count;
} CadaclysmSurfaces;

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

typedef struct CadaclysmPolylines64 {
  const double *positions;
  const uint32_t *counts;
  uint32_t polyline_count;
  uint32_t vertex_count;
} CadaclysmPolylines64;

typedef struct CadaclysmWindow {
  uint32_t kind;
  void *handle;
  void *display;
} CadaclysmWindow;

typedef struct CadaclysmMaterial {

  const char *name;
  float base_color[4];
  float metallic;
  float roughness;

  uint32_t alpha_mode;

  float alpha_cutoff;

  bool double_sided;
  uint32_t base_color_image;
  uint32_t base_color_uv_set;
  float uv_offset[2];
  float uv_rotation;
  float uv_scale[2];

  uint32_t wrap_u;
  uint32_t wrap_v;

  uint32_t mag_filter;
  uint32_t min_filter;
} CadaclysmMaterial;

typedef struct CadaclysmImage {

  const uint8_t *bytes;
  size_t size;

  const char *mime;

  const char *name;
} CadaclysmImage;

typedef struct CadaclysmSvgOptions {
  uint32_t size;

  uint32_t up;

  double azimuth;

  double elevation;

  double fov;

  double width;
  double height;

  double margin;

  double tolerance;

  double stroke_width;

  uint32_t stroke;

  uint32_t background;

  uint32_t flags;
} CadaclysmSvgOptions;

typedef struct CadaclysmFemOptions {

  size_t size;

  double tolerance;

  double max_size;
} CadaclysmFemOptions;

typedef struct CadaclysmFemMeshView {

  const double *nodes;
  uint32_t node_count;

  const uint32_t *triangles;
  uint32_t triangle_count;

  const uint32_t *triangle_face;

  const uint32_t *node_kind;

  const uint32_t *node_entity;

  uint32_t face_count;

  uint32_t edge_count;

  uint32_t vertex_count;

  uint32_t open_edge_count;

  uint32_t folded_edge_count;

  bool watertight;

  bool from_mesh;

  double min_angle;

  uint32_t worst_triangle;

  double longest_edge;
} CadaclysmFemMeshView;

typedef struct CadaclysmFemEdge {

  uint32_t id;

  const uint32_t *nodes;
  uint32_t node_count;

  const uint32_t *runs;
  uint32_t run_count;

  uint32_t face_a;

  uint32_t face_b;

  uint32_t end_a;

  uint32_t end_b;

  bool closed;

  bool seam;
} CadaclysmFemEdge;

typedef struct CadaclysmFemVertex {

  uint32_t node;

  double point[3];

  bool has_position;
} CadaclysmFemVertex;

const char *cadaclysm_last_error(void);

const char *cadaclysm_version(void);

bool cadaclysm_parse_colour(const char *text, double *out);

struct CadaclysmScene *cadaclysm_open(const char *path, const struct CadaclysmOpenOptions *options);

struct CadaclysmScene *cadaclysm_open_memory(const uint8_t *bytes,
                                             size_t length,
                                             const char *format,
                                             const struct CadaclysmOpenOptions *options);

void cadaclysm_open_options_init(struct CadaclysmOpenOptions *options);

void cadaclysm_close(struct CadaclysmScene *scene);

const char *cadaclysm_source_name(const struct CadaclysmScene *scene);

uint32_t cadaclysm_node_count(const struct CadaclysmScene *scene);

uint32_t cadaclysm_root_count(const struct CadaclysmScene *scene);

uint32_t cadaclysm_root(const struct CadaclysmScene *scene, uint32_t index);

const char *cadaclysm_schema(const struct CadaclysmScene *scene);

const char *cadaclysm_schema_read(const struct CadaclysmScene *scene);

double cadaclysm_metres_per_unit(const struct CadaclysmScene *scene);

bool cadaclysm_tolerances(const struct CadaclysmScene *scene, double *absolute, double *angular);

struct CadaclysmBounds cadaclysm_bounds(const struct CadaclysmScene *scene);

struct CadaclysmBounds64 cadaclysm_bounds64(const struct CadaclysmScene *scene);

uint32_t cadaclysm_node_parent(const struct CadaclysmScene *scene, uint32_t node);

uint32_t cadaclysm_node_child_count(const struct CadaclysmScene *scene, uint32_t node);

uint32_t cadaclysm_node_child(const struct CadaclysmScene *scene, uint32_t node, uint32_t index);

uint32_t cadaclysm_node_depth(const struct CadaclysmScene *scene, uint32_t node);

const char *cadaclysm_node_name(const struct CadaclysmScene *scene, uint32_t node);

const char *cadaclysm_node_kind(const struct CadaclysmScene *scene, uint32_t node);

const char *cadaclysm_node_id(const struct CadaclysmScene *scene, uint32_t node);

bool cadaclysm_node_color(const struct CadaclysmScene *scene, uint32_t node, float *rgba);

bool cadaclysm_node_own_color(const struct CadaclysmScene *scene, uint32_t node, float *rgba);

void cadaclysm_node_transform(const struct CadaclysmScene *scene, uint32_t node, double *out);

uint32_t cadaclysm_placement_count(const struct CadaclysmScene *scene);

uint32_t cadaclysm_placement_geometry(const struct CadaclysmScene *scene, uint32_t placement);

uint32_t cadaclysm_placement_select(const struct CadaclysmScene *scene, uint32_t placement);

void cadaclysm_placement_transform(const struct CadaclysmScene *scene,
                                   uint32_t placement,
                                   double *out);

uint32_t cadaclysm_node_attribute_count(const struct CadaclysmScene *scene, uint32_t node);

struct CadaclysmAttribute cadaclysm_node_attribute(const struct CadaclysmScene *scene,
                                                   uint32_t node,
                                                   uint32_t index);

uint32_t cadaclysm_query(const struct CadaclysmScene *scene,
                         const char *filter,
                         uint32_t *out,
                         uint32_t capacity);

bool cadaclysm_node_can_mesh(const struct CadaclysmScene *scene, uint32_t node);

bool cadaclysm_node_visible(const struct CadaclysmScene *scene, uint32_t node);

struct CadaclysmMesh cadaclysm_node_mesh(const struct CadaclysmScene *scene, uint32_t node);

const float *cadaclysm_node_mesh_lightmap_uvs(const struct CadaclysmScene *scene,
                                              uint32_t node,
                                              uint32_t *out_vertex_count);

struct CadaclysmMesh cadaclysm_node_mesh_anchored(const struct CadaclysmScene *scene,
                                                  uint32_t node,
                                                  double *out_anchor);

struct CadaclysmMesh64 cadaclysm_node_mesh64(const struct CadaclysmScene *scene, uint32_t node);

int64_t cadaclysm_node_triangle_estimate(const struct CadaclysmScene *scene, uint32_t node);

struct CadaclysmMesh cadaclysm_node_surface_proxy_mesh(const struct CadaclysmScene *scene,
                                                       uint32_t node,
                                                       uint32_t cells);

struct CadaclysmBounds cadaclysm_node_bounds(const struct CadaclysmScene *scene, uint32_t node);

struct CadaclysmBounds64 cadaclysm_node_bounds64(const struct CadaclysmScene *scene, uint32_t node);

struct CadaclysmBounds cadaclysm_node_bounds_placed(const struct CadaclysmScene *scene,
                                                    uint32_t node,
                                                    const double *placement);

struct CadaclysmBounds64 cadaclysm_node_bounds_placed64(const struct CadaclysmScene *scene,
                                                        uint32_t node,
                                                        const double *placement);

bool cadaclysm_node_collision(const struct CadaclysmScene *scene,
                              uint32_t node,
                              uint32_t hull_budget,
                              struct CadaclysmCollision *out);

struct CadaclysmCollisionHull cadaclysm_node_collision_hull(const struct CadaclysmScene *scene,
                                                            uint32_t node,
                                                            uint32_t hull_budget);

uint32_t cadaclysm_node_instance_of(const struct CadaclysmScene *scene, uint32_t node);

uint32_t cadaclysm_node_select_as(const struct CadaclysmScene *scene, uint32_t node);

const char *cadaclysm_node_generator(const struct CadaclysmScene *scene, uint32_t node);

uint32_t cadaclysm_lod_levels(void);

struct CadaclysmMesh cadaclysm_node_mesh_lod(const struct CadaclysmScene *scene,
                                             uint32_t node,
                                             uint32_t level);

struct CadaclysmMesh cadaclysm_node_mesh_lod_anchored(const struct CadaclysmScene *scene,
                                                      uint32_t node,
                                                      uint32_t level,
                                                      double *out_anchor);

float cadaclysm_node_lod_error(const struct CadaclysmScene *scene, uint32_t node, uint32_t level);

uint32_t cadaclysm_diagnostic_count(const struct CadaclysmScene *scene);

const char *cadaclysm_diagnostic(const struct CadaclysmScene *scene, uint32_t index);

const char *cadaclysm_diagnostics_json(const struct CadaclysmScene *scene);

uint32_t cadaclysm_geometry_diagnostic_count(const struct CadaclysmScene *scene);

const char *cadaclysm_geometry_diagnostic(const struct CadaclysmScene *scene, uint32_t index);

uint32_t cadaclysm_link_count(const struct CadaclysmScene *scene);

const char *cadaclysm_link_name(const struct CadaclysmScene *scene, uint32_t link);

uint32_t cadaclysm_link_node_count(const struct CadaclysmScene *scene, uint32_t link);

uint32_t cadaclysm_link_node(const struct CadaclysmScene *scene, uint32_t link, uint32_t index);

uint32_t cadaclysm_joint_count(const struct CadaclysmScene *scene);

const char *cadaclysm_joint_name(const struct CadaclysmScene *scene, uint32_t joint);

uint32_t cadaclysm_joint_start(const struct CadaclysmScene *scene, uint32_t joint);

uint32_t cadaclysm_joint_end(const struct CadaclysmScene *scene, uint32_t joint);

int32_t cadaclysm_joint_pair_kind(const struct CadaclysmScene *scene, uint32_t joint);

const char *cadaclysm_joint_pair_type(const struct CadaclysmScene *scene, uint32_t joint);

const char *cadaclysm_joint_pair_kind_name(const struct CadaclysmScene *scene, uint32_t joint);

size_t cadaclysm_joint_pair_parameters(const struct CadaclysmScene *scene,
                                       uint32_t joint,
                                       double *out,
                                       size_t capacity);

double cadaclysm_joint_pair_pitch(const struct CadaclysmScene *scene, uint32_t joint);

bool cadaclysm_joint_pair_frames(const struct CadaclysmScene *scene,
                                 uint32_t joint,
                                 double *out_start,
                                 double *out_end);

uint32_t cadaclysm_joint_freedom_count(const struct CadaclysmScene *scene, uint32_t joint);

bool cadaclysm_joint_freedom(const struct CadaclysmScene *scene,
                             uint32_t joint,
                             uint32_t index,
                             struct CadaclysmFreedom *out);

uint32_t cadaclysm_state_count(const struct CadaclysmScene *scene);

const char *cadaclysm_state_name(const struct CadaclysmScene *scene, uint32_t state);

uint32_t cadaclysm_state_value_count(const struct CadaclysmScene *scene, uint32_t state);

uint32_t cadaclysm_state_value(const struct CadaclysmScene *scene,
                               uint32_t state,
                               uint32_t row,
                               uint32_t *joint,
                               double *values,
                               uint32_t capacity);

uint32_t cadaclysm_sequence_count(const struct CadaclysmScene *scene);

const char *cadaclysm_sequence_name(const struct CadaclysmScene *scene, uint32_t sequence);

bool cadaclysm_sequence_closed(const struct CadaclysmScene *scene, uint32_t sequence);

double cadaclysm_sequence_seconds_per_unit(const struct CadaclysmScene *scene, uint32_t sequence);

uint32_t cadaclysm_sequence_segment_count(const struct CadaclysmScene *scene, uint32_t sequence);

bool cadaclysm_sequence_segment(const struct CadaclysmScene *scene,
                                uint32_t sequence,
                                uint32_t segment,
                                uint32_t *state,
                                double *t,
                                uint32_t *interpolation);

uint32_t cadaclysm_schedule_count(const struct CadaclysmScene *scene);

const char *cadaclysm_schedule_name(const struct CadaclysmScene *scene, uint32_t s);

const char *cadaclysm_schedule_identification(const struct CadaclysmScene *scene, uint32_t s);

uint32_t cadaclysm_schedule_kind(const struct CadaclysmScene *scene, uint32_t s);

const char *cadaclysm_schedule_kind_name(const struct CadaclysmScene *scene, uint32_t s);

bool cadaclysm_schedule_start(const struct CadaclysmScene *scene, uint32_t s, double *out);

bool cadaclysm_schedule_finish(const struct CadaclysmScene *scene, uint32_t s, double *out);

uint32_t cadaclysm_task_count(const struct CadaclysmScene *scene, uint32_t s);

const char *cadaclysm_task_name(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

const char *cadaclysm_task_identification(const struct CadaclysmScene *scene,
                                          uint32_t s,
                                          uint32_t t);

uint32_t cadaclysm_task_kind(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

const char *cadaclysm_task_kind_name(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

const char *cadaclysm_task_status(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

bool cadaclysm_task_milestone(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

bool cadaclysm_task_parent(const struct CadaclysmScene *scene,
                           uint32_t s,
                           uint32_t t,
                           uint32_t *out);

bool cadaclysm_task_time(const struct CadaclysmScene *scene,
                         uint32_t s,
                         uint32_t t,
                         struct CadaclysmTaskTime *out);

uint32_t cadaclysm_task_node_count(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

uint32_t cadaclysm_task_nodes(const struct CadaclysmScene *scene,
                              uint32_t s,
                              uint32_t t,
                              uint32_t *out,
                              uint32_t capacity);

uint32_t cadaclysm_task_link_count(const struct CadaclysmScene *scene, uint32_t s);

bool cadaclysm_task_link(const struct CadaclysmScene *scene,
                         uint32_t s,
                         uint32_t l,
                         uint32_t *from,
                         uint32_t *to,
                         uint32_t *kind,
                         double *lag,
                         bool *has_lag);

const char *cadaclysm_task_link_kind_name(const struct CadaclysmScene *scene,
                                          uint32_t s,
                                          uint32_t l);

int64_t cadaclysm_schedule_at(const struct CadaclysmScene *scene,
                              uint32_t s,
                              double date,
                              uint32_t dates,
                              struct CadaclysmElementState *out,
                              uint32_t capacity);

uint32_t cadaclysm_calendar_count(const struct CadaclysmScene *scene);

const char *cadaclysm_calendar_name(const struct CadaclysmScene *scene, uint32_t c);

const char *cadaclysm_calendar_identification(const struct CadaclysmScene *scene, uint32_t c);

uint32_t cadaclysm_calendar_kind(const struct CadaclysmScene *scene, uint32_t c);

const char *cadaclysm_calendar_kind_name(const struct CadaclysmScene *scene, uint32_t c);

uint32_t cadaclysm_calendar_working_count(const struct CadaclysmScene *scene, uint32_t c);

uint32_t cadaclysm_calendar_exception_count(const struct CadaclysmScene *scene, uint32_t c);

bool cadaclysm_calendar_work_time(const struct CadaclysmScene *scene,
                                  uint32_t c,
                                  bool exception,
                                  uint32_t w,
                                  struct CadaclysmWorkTime *out);

const char *cadaclysm_calendar_work_time_name(const struct CadaclysmScene *scene,
                                              uint32_t c,
                                              bool exception,
                                              uint32_t w);

uint32_t cadaclysm_calendar_work_time_days(const struct CadaclysmScene *scene,
                                           uint32_t c,
                                           bool exception,
                                           uint32_t w,
                                           uint8_t *out,
                                           uint32_t capacity);

uint32_t cadaclysm_calendar_work_time_weekdays(const struct CadaclysmScene *scene,
                                               uint32_t c,
                                               bool exception,
                                               uint32_t w,
                                               uint8_t *out,
                                               uint32_t capacity);

uint32_t cadaclysm_calendar_work_time_months(const struct CadaclysmScene *scene,
                                             uint32_t c,
                                             bool exception,
                                             uint32_t w,
                                             uint8_t *out,
                                             uint32_t capacity);

uint32_t cadaclysm_calendar_work_time_periods(const struct CadaclysmScene *scene,
                                              uint32_t c,
                                              bool exception,
                                              uint32_t w,
                                              double *out,
                                              uint32_t capacity);

bool cadaclysm_task_calendar(const struct CadaclysmScene *scene,
                             uint32_t s,
                             uint32_t t,
                             uint32_t *out);

uint32_t cadaclysm_task_duration_kind(const struct CadaclysmScene *scene, uint32_t s, uint32_t t);

bool cadaclysm_task_work_duration(const struct CadaclysmScene *scene,
                                  uint32_t s,
                                  uint32_t t,
                                  double *days,
                                  double *seconds);

uint32_t cadaclysm_calendar_working_periods(const struct CadaclysmScene *scene,
                                            uint32_t c,
                                            double from,
                                            double to,
                                            double *out,
                                            uint32_t capacity,
                                            uint32_t *count);

uint32_t cadaclysm_calendar_working_seconds(const struct CadaclysmScene *scene,
                                            uint32_t c,
                                            double from,
                                            double to,
                                            double *out);

uint32_t cadaclysm_calendar_add_work(const struct CadaclysmScene *scene,
                                     uint32_t c,
                                     double from,
                                     double days,
                                     double seconds,
                                     double *out);

const char *cadaclysm_calendar_error_message(uint32_t status);

struct CadaclysmPose *cadaclysm_pose(const struct CadaclysmScene *scene,
                                     const uint32_t *joints,
                                     const uint32_t *counts,
                                     const double *values,
                                     uint32_t row_count,
                                     uint32_t ground);

struct CadaclysmPose *cadaclysm_pose_state(const struct CadaclysmScene *scene,
                                           uint32_t state,
                                           uint32_t ground);

struct CadaclysmPose *cadaclysm_pose_sequence(const struct CadaclysmScene *scene,
                                              uint32_t sequence,
                                              double t,
                                              uint32_t ground);

void cadaclysm_pose_free(struct CadaclysmPose *pose);

uint32_t cadaclysm_pose_ground(const struct CadaclysmPose *pose);

uint32_t cadaclysm_pose_node_count(const struct CadaclysmPose *pose);

void cadaclysm_pose_node_transform(const struct CadaclysmPose *pose, uint32_t node, double *out);

uint32_t cadaclysm_pose_unsolved_count(const struct CadaclysmPose *pose);

uint32_t cadaclysm_pose_unsolved(const struct CadaclysmPose *pose, uint32_t index);

uint32_t cadaclysm_pose_diagnostic_count(const struct CadaclysmPose *pose);

const char *cadaclysm_pose_diagnostic(const struct CadaclysmPose *pose, uint32_t index);

uint32_t cadaclysm_pose_out_of_range_count(const struct CadaclysmPose *pose);

bool cadaclysm_pose_out_of_range(const struct CadaclysmPose *pose,
                                 uint32_t index,
                                 uint32_t *joint,
                                 uint32_t *freedom,
                                 double *value);

uint32_t cadaclysm_kinematics_base(const struct CadaclysmScene *scene);

struct CadaclysmPolylines cadaclysm_node_edges(const struct CadaclysmScene *scene, uint32_t node);

struct CadaclysmEdgeColors cadaclysm_node_edge_colors(const struct CadaclysmScene *scene,
                                                      uint32_t node);

struct CadaclysmPolylines cadaclysm_node_surface_edges(const struct CadaclysmScene *scene,
                                                       uint32_t node);

struct CadaclysmBeziers cadaclysm_node_surface_edge_beziers(const struct CadaclysmScene *scene,
                                                            uint32_t node);

struct CadaclysmEdgeColors cadaclysm_node_surface_edge_colors(const struct CadaclysmScene *scene,
                                                              uint32_t node);

struct CadaclysmPolylines cadaclysm_node_surface_isocurves(const struct CadaclysmScene *scene,
                                                           uint32_t node);

struct CadaclysmBeziers cadaclysm_node_edge_beziers(const struct CadaclysmScene *scene,
                                                    uint32_t node);

struct CadaclysmBeziers64 cadaclysm_node_edge_beziers64(const struct CadaclysmScene *scene,
                                                        uint32_t node);

struct CadaclysmSurfaces cadaclysm_node_surfaces(const struct CadaclysmScene *scene, uint32_t node);

struct CadaclysmGpuSurfaces *cadaclysm_node_gpu_surfaces(const struct CadaclysmScene *scene,
                                                         uint32_t node,
                                                         double tolerance);

void cadaclysm_gpu_surfaces_free(struct CadaclysmGpuSurfaces *surfaces);

struct CadaclysmSurfaces cadaclysm_node_surfaces_anchored(const struct CadaclysmScene *scene,
                                                          uint32_t node,
                                                          double *out_anchor);

bool cadaclysm_node_surface_pick(const struct CadaclysmScene *scene,
                                 uint32_t node,
                                 const double *from,
                                 const double *to,
                                 double *out_point);

void cadaclysm_surface_matrix(const struct CadaclysmScene *scene, float *out);

struct CadaclysmBeziers cadaclysm_node_curve_beziers(const struct CadaclysmScene *scene,
                                                     uint32_t node);

struct CadaclysmBeziers64 cadaclysm_node_curve_beziers64(const struct CadaclysmScene *scene,
                                                         uint32_t node);

struct CadaclysmBeziers cadaclysm_node_isocurve_beziers(const struct CadaclysmScene *scene,
                                                        uint32_t node);

struct CadaclysmBeziers64 cadaclysm_node_isocurve_beziers64(const struct CadaclysmScene *scene,
                                                            uint32_t node);

struct CadaclysmPolylines cadaclysm_node_curves(const struct CadaclysmScene *scene, uint32_t node);

struct CadaclysmPolylines cadaclysm_node_isocurves(const struct CadaclysmScene *scene,
                                                   uint32_t node);

struct CadaclysmPolylines64 cadaclysm_node_surface_edges64(const struct CadaclysmScene *scene,
                                                           uint32_t node);

struct CadaclysmBeziers64 cadaclysm_node_surface_edge_beziers64(const struct CadaclysmScene *scene,
                                                                uint32_t node);

struct CadaclysmPolylines64 cadaclysm_node_surface_isocurves64(const struct CadaclysmScene *scene,
                                                               uint32_t node);

struct CadaclysmPolylines64 cadaclysm_node_edges64(const struct CadaclysmScene *scene,
                                                   uint32_t node);

const uint32_t *cadaclysm_node_edge_ids(const struct CadaclysmScene *scene,
                                        uint32_t node,
                                        uint32_t *count);

struct CadaclysmPolylines64 cadaclysm_node_curves64(const struct CadaclysmScene *scene,
                                                    uint32_t node);

struct CadaclysmPolylines64 cadaclysm_node_isocurves64(const struct CadaclysmScene *scene,
                                                       uint32_t node);

void cadaclysm_forget_meshes(struct CadaclysmScene *scene);

uint32_t cadaclysm_realize_all(const struct CadaclysmScene *scene);

uint32_t cadaclysm_realize_meshes(const struct CadaclysmScene *scene, uint32_t skip_surfaced);

bool cadaclysm_node_is_meshed(const struct CadaclysmScene *scene, uint32_t node);

uint32_t cadaclysm_realized(const struct CadaclysmScene *scene);

uint32_t cadaclysm_realize_total(const struct CadaclysmScene *scene);

void cadaclysm_cancel(const struct CadaclysmScene *scene);

bool cadaclysm_scene_save(const struct CadaclysmScene *scene,
                          const char *path,
                          const char *format);

uint32_t cadaclysm_mesh_format_count(void);

const char *cadaclysm_mesh_format(uint32_t index);

const char *cadaclysm_mesh_format_extension(uint32_t index);

const char *cadaclysm_mesh_format_label(uint32_t index);

uint32_t cadaclysm_format_count(void);

const char *cadaclysm_format_name(uint32_t index);

const char *cadaclysm_format_extensions(uint32_t index);

bool cadaclysm_node_save_mesh(const struct CadaclysmScene *scene,
                              uint32_t node,
                              const char *path,
                              const char *format);

const char *cadaclysm_pick_file(const struct CadaclysmWindow *parent);

const char *cadaclysm_pick_save(const struct CadaclysmWindow *parent, const char *suggested_name);

bool cadaclysm_node_material(const struct CadaclysmScene *scene,
                             uint32_t node,
                             struct CadaclysmMaterial *out);

uint32_t cadaclysm_image_count(const struct CadaclysmScene *scene);

bool cadaclysm_image(const struct CadaclysmScene *scene,
                     uint32_t image,
                     struct CadaclysmImage *out);

bool cadaclysm_license_set(const char *text_or_path);

const char *cadaclysm_license_info(void);

uint64_t cadaclysm_license_notice_count(void);

const char *cadaclysm_build_date(void);

const char *cadaclysm_brep_layout_id(void);

const struct CadaclysmBrep *cadaclysm_node_brep(const struct CadaclysmScene *scene, uint32_t node);

void cadaclysm_brep_release(const struct CadaclysmBrep *brep);

bool cadaclysm_brep_manifold(const struct CadaclysmBrep *brep, uint32_t *out);

const struct CadaclysmBrep *cadaclysm_brep_sew(const struct CadaclysmBrep *brep,
                                               double tolerance,
                                               double vertex,
                                               uint32_t *out,
                                               double *gaps);

struct CadaclysmHealth *cadaclysm_brep_health(const struct CadaclysmBrep *brep,
                                              double tolerance,
                                              bool mesh);

void cadaclysm_brep_health_free(struct CadaclysmHealth *health);

bool cadaclysm_brep_health_summary(const struct CadaclysmHealth *health,
                                   uint32_t *counts,
                                   double *sizes);

uint32_t cadaclysm_brep_health_free_edges(const struct CadaclysmHealth *health,
                                          uint32_t *ids,
                                          double *sizes);

uint32_t cadaclysm_brep_health_wires(const struct CadaclysmHealth *health,
                                     uint32_t *runs,
                                     double *sizes);

uint32_t cadaclysm_brep_health_small(const struct CadaclysmHealth *health,
                                     uint32_t *items,
                                     double *sizes);

uint32_t cadaclysm_brep_health_crack_edges(const struct CadaclysmHealth *health, uint32_t *ids);

struct CadaclysmHeal *cadaclysm_brep_healed(const struct CadaclysmBrep *brep,
                                            double tolerance,
                                            uint32_t flags);

const struct CadaclysmBrep *cadaclysm_brep_heal_body(const struct CadaclysmHeal *h);

void cadaclysm_brep_heal_free(struct CadaclysmHeal *h);

bool cadaclysm_brep_heal_summary(const struct CadaclysmHeal *h, uint32_t *counts, double *sizes);

uint32_t cadaclysm_brep_heal_fixes(const struct CadaclysmHeal *h, uint32_t *items, double *sizes);

uint32_t cadaclysm_brep_heal_refused(const struct CadaclysmHeal *h, uint32_t *items, double *sizes);

double cadaclysm_brep_edge_tolerance(const struct CadaclysmBrep *brep, uint32_t edge);

struct CadaclysmRecognize *cadaclysm_brep_recognized(const struct CadaclysmBrep *brep,
                                                     double tolerance);

const struct CadaclysmBrep *cadaclysm_brep_recognize_body(const struct CadaclysmRecognize *r);

void cadaclysm_brep_recognize_free(struct CadaclysmRecognize *r);

bool cadaclysm_brep_recognize_summary(const struct CadaclysmRecognize *r,
                                      uint32_t *counts,
                                      double *sizes);

uint32_t cadaclysm_brep_recognize_faces(const struct CadaclysmRecognize *r,
                                        uint32_t *items,
                                        double *sizes);

uint32_t cadaclysm_brep_recognize_refused(const struct CadaclysmRecognize *r,
                                          uint32_t *items,
                                          double *sizes);

uint32_t cadaclysm_brep_recognize_edges(const struct CadaclysmRecognize *r,
                                        uint32_t *items,
                                        double *sizes);

void cadaclysm_svg_options_init(struct CadaclysmSvgOptions *options);

const char *cadaclysm_scene_svg_text(const struct CadaclysmScene *scene,
                                     const struct CadaclysmSvgOptions *options);

bool cadaclysm_scene_svg(const struct CadaclysmScene *scene,
                         const char *path,
                         const struct CadaclysmSvgOptions *options);

const char *cadaclysm_node_svg_text(const struct CadaclysmScene *scene,
                                    uint32_t node,
                                    const struct CadaclysmSvgOptions *options);

bool cadaclysm_node_svg(const struct CadaclysmScene *scene,
                        uint32_t node,
                        const char *path,
                        const struct CadaclysmSvgOptions *options);

struct CadaclysmBeziers64 cadaclysm_node_silhouette_beziers(const struct CadaclysmScene *scene,
                                                            uint32_t node,
                                                            const struct CadaclysmSvgOptions *options);

struct CadaclysmMeshlets *cadaclysm_meshlets_build(const float *positions,
                                                   const float *normals,
                                                   size_t vertex_count,
                                                   const uint32_t *indices,
                                                   size_t index_count,
                                                   uint32_t max_triangles,
                                                   uint32_t max_vertices,
                                                   int32_t levels);

uint32_t cadaclysm_meshlets_count(const struct CadaclysmMeshlets *handle);

uint32_t cadaclysm_meshlet_triangle_count(const struct CadaclysmMeshlets *handle, uint32_t index);

uint32_t cadaclysm_meshlet_vertex_count(const struct CadaclysmMeshlets *handle, uint32_t index);

uint32_t cadaclysm_meshlet_level(const struct CadaclysmMeshlets *handle, uint32_t index);

uint32_t cadaclysm_meshlet_group(const struct CadaclysmMeshlets *handle, uint32_t index);

float cadaclysm_meshlet_error(const struct CadaclysmMeshlets *handle, uint32_t index);

uint32_t cadaclysm_meshlet_child_count(const struct CadaclysmMeshlets *handle, uint32_t index);

void cadaclysm_meshlet_positions(const struct CadaclysmMeshlets *handle,
                                 uint32_t index,
                                 float *out);

void cadaclysm_meshlet_normals(const struct CadaclysmMeshlets *handle, uint32_t index, float *out);

void cadaclysm_meshlet_indices(const struct CadaclysmMeshlets *handle,
                               uint32_t index,
                               uint32_t *out);

void cadaclysm_meshlet_children(const struct CadaclysmMeshlets *handle,
                                uint32_t index,
                                uint32_t *out);

void cadaclysm_meshlets_free(struct CadaclysmMeshlets *handle);

void cadaclysm_fem_options_init(struct CadaclysmFemOptions *options);

struct CadaclysmFemMesh *cadaclysm_node_fem_mesh(const struct CadaclysmScene *scene,
                                                 uint32_t node,
                                                 const double *placement,
                                                 const struct CadaclysmFemOptions *options);

bool cadaclysm_fem_mesh_view(const struct CadaclysmFemMesh *m, struct CadaclysmFemMeshView *out);

bool cadaclysm_fem_mesh_edge(const struct CadaclysmFemMesh *m,
                             uint32_t i,
                             struct CadaclysmFemEdge *out);

bool cadaclysm_fem_mesh_vertex(const struct CadaclysmFemMesh *m,
                               uint32_t i,
                               struct CadaclysmFemVertex *out);

bool cadaclysm_fem_mesh_open_edge(const struct CadaclysmFemMesh *m,
                                  uint32_t i,
                                  uint32_t *a,
                                  uint32_t *b,
                                  uint32_t *brep_edge);

bool cadaclysm_fem_mesh_folded_edge(const struct CadaclysmFemMesh *m,
                                    uint32_t i,
                                    uint32_t *a,
                                    uint32_t *b,
                                    uint32_t *brep_edge);

uint32_t cadaclysm_fem_mesh_crossing_count(const struct CadaclysmFemMesh *m);

bool cadaclysm_fem_mesh_crossing(const struct CadaclysmFemMesh *m,
                                 uint32_t i,
                                 uint32_t *a,
                                 uint32_t *b);

bool cadaclysm_fem_mesh_save_msh(const struct CadaclysmFemMesh *m, const char *path);

const char *cadaclysm_fem_mesh_msh_text(const struct CadaclysmFemMesh *m);

void cadaclysm_fem_mesh_free(struct CadaclysmFemMesh *m);

const uint32_t *cadaclysm_node_mesh_faces(const struct CadaclysmScene *scene,
                                          uint32_t node,
                                          uint32_t *count);

const uint32_t *cadaclysm_node_mesh_brep_faces(const struct CadaclysmScene *scene,
                                               uint32_t node,
                                               uint32_t *count);

double cadaclysm_node_mesh_deviation(const struct CadaclysmScene *scene, uint32_t node);

uint32_t cadaclysm_pmi_count(const struct CadaclysmScene *scene);

int32_t cadaclysm_pmi_kind(const struct CadaclysmScene *scene, uint32_t item_index);

const char *cadaclysm_pmi_kind_name(const struct CadaclysmScene *scene, uint32_t item_index);

const char *cadaclysm_pmi_type(const struct CadaclysmScene *scene, uint32_t item_index);

const char *cadaclysm_pmi_name(const struct CadaclysmScene *scene, uint32_t item_index);

const char *cadaclysm_pmi_label(const struct CadaclysmScene *scene, uint32_t item_index);

const char *cadaclysm_pmi_text(const struct CadaclysmScene *scene, uint32_t item_index);

const char *cadaclysm_pmi_callout(const struct CadaclysmScene *scene, uint32_t item_index);

double cadaclysm_pmi_value(const struct CadaclysmScene *scene, uint32_t item_index);

double cadaclysm_pmi_lower(const struct CadaclysmScene *scene, uint32_t item_index);

double cadaclysm_pmi_upper(const struct CadaclysmScene *scene, uint32_t item_index);

const char *cadaclysm_pmi_fit(const struct CadaclysmScene *scene, uint32_t item_index);

uint32_t cadaclysm_pmi_modifier_count(const struct CadaclysmScene *scene, uint32_t item_index);

const char *cadaclysm_pmi_modifier(const struct CadaclysmScene *scene,
                                   uint32_t item_index,
                                   uint32_t modifier);

uint32_t cadaclysm_pmi_datum_count(const struct CadaclysmScene *scene, uint32_t item_index);

const char *cadaclysm_pmi_datum_label(const struct CadaclysmScene *scene,
                                      uint32_t item_index,
                                      uint32_t datum);

const char *cadaclysm_pmi_datum_modifiers(const struct CadaclysmScene *scene,
                                          uint32_t item_index,
                                          uint32_t datum);

uint32_t cadaclysm_pmi_target_count(const struct CadaclysmScene *scene, uint32_t item_index);

bool cadaclysm_pmi_target(const struct CadaclysmScene *scene,
                          uint32_t item_index,
                          uint32_t target,
                          uint32_t *node,
                          uint32_t *element_kind,
                          uint32_t *index,
                          uint32_t *side);

double cadaclysm_pmi_unit_size(const struct CadaclysmScene *scene, uint32_t item_index);

double cadaclysm_pmi_unit_second_size(const struct CadaclysmScene *scene, uint32_t item_index);

const char *cadaclysm_pmi_unit_area(const struct CadaclysmScene *scene, uint32_t item_index);

uint32_t cadaclysm_pmi_view_count(const struct CadaclysmScene *scene);

const char *cadaclysm_pmi_view_name(const struct CadaclysmScene *scene, uint32_t view_index);

bool cadaclysm_pmi_view_camera(const struct CadaclysmScene *scene,
                               uint32_t view_index,
                               double *out);

int32_t cadaclysm_pmi_view_perspective(const struct CadaclysmScene *scene, uint32_t view_index);

uint32_t cadaclysm_pmi_view_item_count(const struct CadaclysmScene *scene, uint32_t view_index);

uint32_t cadaclysm_pmi_view_item(const struct CadaclysmScene *scene,
                                 uint32_t view_index,
                                 uint32_t item);

uint32_t cadaclysm_pmi_view_clip_plane_count(const struct CadaclysmScene *scene,
                                             uint32_t view_index);

bool cadaclysm_pmi_view_clip_plane(const struct CadaclysmScene *scene,
                                   uint32_t view_index,
                                   uint32_t plane,
                                   double *out);

uint32_t cadaclysm_pmi_polyline_count(const struct CadaclysmScene *scene, uint32_t item_index);

uint32_t cadaclysm_pmi_polyline(const struct CadaclysmScene *scene,
                                uint32_t item_index,
                                uint32_t polyline,
                                double *points_out,
                                uint32_t capacity);
]]
