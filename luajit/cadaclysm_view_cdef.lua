-- Generated from crates/cadaclysm-view-capi/include/cadaclysm_view.h by gen_cdef.py. Do not edit; rerun the script.
return [[
typedef struct CadaclysmBlacksmithAnimation CadaclysmBlacksmithAnimation;

static const uint32_t CADACLYSM_VIEW_ABI_MAJOR = 1;

static const uint32_t CADACLYSM_VIEW_ABI_MINOR = 45;

static const uint32_t CADACLYSM_VIEW_FE_TRI3 = 0;

static const uint32_t CADACLYSM_VIEW_FE_QUAD4 = 1;

static const uint32_t CADACLYSM_VIEW_FE_TET4 = 2;

static const uint32_t CADACLYSM_VIEW_FE_HEX8 = 3;

static const uint32_t CADACLYSM_VIEW_FE_WEDGE6 = 4;

static const uint32_t CADACLYSM_VIEW_FE_PYRAMID5 = 5;

static const uint32_t CADACLYSM_VIEW_FE_TRI6 = 6;

static const uint32_t CADACLYSM_VIEW_FE_QUAD8 = 7;

static const uint32_t CADACLYSM_VIEW_FE_TET10 = 8;

static const uint32_t CADACLYSM_VIEW_FE_HEX20 = 9;

static const uint32_t CADACLYSM_VIEW_FE_WEDGE15 = 10;

static const uint32_t CADACLYSM_VIEW_FE_PYRAMID13 = 11;

static const uint32_t CADACLYSM_VIEW_RAMP_RAINBOW = 0;

static const uint32_t CADACLYSM_VIEW_RAMP_VIRIDIS = 1;

static const uint32_t CADACLYSM_VIEW_RAMP_GREY = 2;

static const uint32_t CADACLYSM_VIEW_RAMP_COOL_WARM = 3;

static const uint32_t CADACLYSM_VIEW_DECAL_PLANAR = 0;

static const uint32_t CADACLYSM_VIEW_DECAL_CYLINDRICAL = 1;

static const uint32_t CADACLYSM_VIEW_DECAL_OVERLAY = 0;

static const uint32_t CADACLYSM_VIEW_DECAL_REPLACE = 1;

static const uint32_t CADACLYSM_VIEW_PMI_NONE = 0xffffffff;

static const uint32_t CADACLYSM_VIEW_WINDOW_WIN32 = 1;

static const uint32_t CADACLYSM_VIEW_WINDOW_XLIB = 2;

static const uint32_t CADACLYSM_VIEW_WINDOW_XCB = 3;

static const uint32_t CADACLYSM_VIEW_WINDOW_WAYLAND = 4;

static const uint32_t CADACLYSM_VIEW_WINDOW_APPKIT = 5;

static const uint32_t CADACLYSM_VIEW_WINDOW_KMS = 6;

static const uint32_t CADACLYSM_VIEW_WINDOW_ANDROID = 7;

static const uint32_t CADACLYSM_VIEW_WINDOW_UIKIT = 8;

static const uint32_t CADACLYSM_VIEW_KMS_GBM = 1;

static const uint32_t CADACLYSM_VIEW_KMS_GPU = 2;

static const uint32_t CADACLYSM_VIEW_KMS_COPY = 3;

static const uint32_t CADACLYSM_VIEW_SURFACES_EXACT = 0;

static const uint32_t CADACLYSM_VIEW_SURFACES_TRIANGLES = 1;

static const uint32_t CADACLYSM_VIEW_GRID_FIT_STEADY = 0;

static const uint32_t CADACLYSM_VIEW_GRID_FIT_FOLLOW = 1;

static const uint32_t CADACLYSM_VIEW_GRID_FIT_HOLD = 2;

static const uint32_t CADACLYSM_VIEW_LIGHTING_HEADLIGHT = 0;

static const uint32_t CADACLYSM_VIEW_LIGHTING_STUDIO = 1;

static const uint32_t CADACLYSM_VIEW_LIGHTING_SHOWROOM = 2;

static const uint32_t CADACLYSM_VIEW_FINISH_GLOSS = 0;

static const uint32_t CADACLYSM_VIEW_FINISH_SATIN = 1;

static const uint32_t CADACLYSM_VIEW_FINISH_MATTE = 2;

static const uint32_t CADACLYSM_VIEW_MATERIAL_DEFAULT = 0;

static const uint32_t CADACLYSM_VIEW_MATERIAL_PLASTIC = 1;

static const uint32_t CADACLYSM_VIEW_MATERIAL_METAL = 2;

static const uint32_t CADACLYSM_VIEW_MATERIAL_MATTE = 3;

static const uint32_t CADACLYSM_VIEW_MATERIAL_PAINT = 4;

static const uint32_t CADACLYSM_VIEW_MATERIAL_BRUSHED = 5;

static const uint32_t CADACLYSM_VIEW_MATERIAL_GLASS = 6;

static const uint32_t CADACLYSM_VIEW_SNAP_VERTEX = 1;

static const uint32_t CADACLYSM_VIEW_SNAP_MIDPOINT = 2;

static const uint32_t CADACLYSM_VIEW_SNAP_CENTRE = 4;

static const uint32_t CADACLYSM_VIEW_SNAP_QUADRANT = 8;

static const uint32_t CADACLYSM_VIEW_SNAP_EDGE = 16;

static const uint32_t CADACLYSM_VIEW_SNAP_FACE = 32;

static const uint32_t CADACLYSM_VIEW_SNAP_GRID = 64;

static const uint32_t CADACLYSM_VIEW_SNAP_PLANE = 128;

static const uint32_t CADACLYSM_VIEW_SNAP_END = 256;

static const uint32_t CADACLYSM_VIEW_SNAP_INTERSECTION = 512;

static const uint32_t CADACLYSM_VIEW_SNAP_POINT = 1024;

static const uint32_t CADACLYSM_VIEW_SNAP_ALIGNMENT = 2048;

static const uint32_t CADACLYSM_VIEW_SNAP_ALL = 4095;

static const uint32_t CADACLYSM_VIEW_SNAP_DEFAULT = 1279;

static const uint32_t CADACLYSM_VIEW_HIT_FACE = 1;

static const uint32_t CADACLYSM_VIEW_HIT_NODE = 2;

static const uint32_t CADACLYSM_VIEW_HIT_SEGMENT = 3;

static const uint32_t CADACLYSM_VIEW_HIT_EDGE = 4;

static const uint32_t CADACLYSM_VIEW_HIT_POINT = 5;

static const uint32_t CADACLYSM_VIEW_ANALYSIS_NONE = 0;

static const uint32_t CADACLYSM_VIEW_ANALYSIS_ZEBRA = 1;

static const uint32_t CADACLYSM_VIEW_ANALYSIS_ISOPHOTES = 2;

static const uint32_t CADACLYSM_VIEW_ANALYSIS_GAUSSIAN = 3;

static const uint32_t CADACLYSM_VIEW_ANALYSIS_MEAN = 4;

static const uint32_t CADACLYSM_VIEW_ANALYSIS_MIN = 5;

static const uint32_t CADACLYSM_VIEW_ANALYSIS_MAX = 6;

static const uint32_t CADACLYSM_VIEW_CLIP_PLANES = 6;

static const uint32_t CADACLYSM_VIEW_CLIP_INTERSECTION = 0;

static const uint32_t CADACLYSM_VIEW_CLIP_CUTAWAY = 1;

static const uint32_t CADACLYSM_VIEW_CLIP_INHERIT = 2;

static const uint32_t CADACLYSM_VIEW_CLIP_VIEWPORTS = 8;

static const uint32_t CADACLYSM_VIEW_BACKEND_ANY = 0;

static const uint32_t CADACLYSM_VIEW_BACKEND_VULKAN = 1;

static const uint32_t CADACLYSM_VIEW_BACKEND_D3D12 = 2;

static const uint32_t CADACLYSM_VIEW_BACKEND_METAL = 3;

static const uint32_t CADACLYSM_VIEW_STANDARD_TOP = 0;

static const uint32_t CADACLYSM_VIEW_STANDARD_FRONT = 1;

static const uint32_t CADACLYSM_VIEW_STANDARD_RIGHT = 2;

static const uint32_t CADACLYSM_VIEW_STANDARD_ISO = 3;

static const uint32_t CADACLYSM_VIEW_LAYER_SURFACES = 0;

static const uint32_t CADACLYSM_VIEW_LAYER_EDGES = 1;

static const uint32_t CADACLYSM_VIEW_LAYER_CURVES = 2;

static const uint32_t CADACLYSM_VIEW_LAYER_ISOCURVES = 3;

static const uint32_t CADACLYSM_VIEW_LAYER_GRID = 4;

static const uint32_t CADACLYSM_VIEW_LAYER_TEXT = 5;

static const uint32_t CADACLYSM_VIEW_TEXT_LABEL = 0;

static const uint32_t CADACLYSM_VIEW_TEXT_WORLD = 1;

static const uint32_t CADACLYSM_VIEW_TEXT_SCREEN = 2;

static const uint32_t CADACLYSM_VIEW_OCCLUDED_OFF = 0;

static const uint32_t CADACLYSM_VIEW_OCCLUDED_SOLID = 1;

static const uint32_t CADACLYSM_VIEW_OCCLUDED_DASHED = 2;

static const uint32_t CADACLYSM_VIEW_POINT_DISC = 0;

static const uint32_t CADACLYSM_VIEW_POINT_RING = 1;

static const uint32_t CADACLYSM_VIEW_POINT_SQUARE = 2;

static const uint32_t CADACLYSM_VIEW_POINT_DIAMOND = 3;

static const uint32_t CADACLYSM_VIEW_POINT_STATE_NORMAL = 0;

static const uint32_t CADACLYSM_VIEW_POINT_STATE_HOVER = 1;

static const uint32_t CADACLYSM_VIEW_POINT_STATE_SELECTED = 2;

static const uint32_t CADACLYSM_VIEW_POINT_STATE_FIRST = 3;

static const uint32_t CADACLYSM_VIEW_GLYPH_ARROW = 0;

static const uint32_t CADACLYSM_VIEW_GLYPH_TICK = 1;

static const uint32_t CADACLYSM_VIEW_GLYPH_CROSS = 2;

static const uint32_t CADACLYSM_VIEW_GLYPH_SQUARE = 3;

static const uint32_t CADACLYSM_VIEW_GLYPH_TRIANGLE = 4;

static const uint32_t CADACLYSM_VIEW_GLYPH_PARALLEL = 5;

static const uint32_t CADACLYSM_VIEW_GLYPH_PERPENDICULAR = 6;

static const uint32_t CADACLYSM_VIEW_GLYPH_COINCIDENT = 7;

static const uint32_t CADACLYSM_VIEW_GLYPH_TANGENT = 8;

static const uint32_t CADACLYSM_VIEW_GLYPH_FIXED = 9;

static const uint32_t CADACLYSM_VIEW_GLYPH_HORIZONTAL = 10;

static const uint32_t CADACLYSM_VIEW_GLYPH_VERTICAL = 11;

static const uint32_t CADACLYSM_VIEW_ALIGN_TOP_LEFT = 0;

static const uint32_t CADACLYSM_VIEW_ALIGN_TOP = 1;

static const uint32_t CADACLYSM_VIEW_ALIGN_TOP_RIGHT = 2;

static const uint32_t CADACLYSM_VIEW_ALIGN_LEFT = 3;

static const uint32_t CADACLYSM_VIEW_ALIGN_CENTRE = 4;

static const uint32_t CADACLYSM_VIEW_ALIGN_RIGHT = 5;

static const uint32_t CADACLYSM_VIEW_ALIGN_BOTTOM_LEFT = 6;

static const uint32_t CADACLYSM_VIEW_ALIGN_BOTTOM = 7;

static const uint32_t CADACLYSM_VIEW_ALIGN_BOTTOM_RIGHT = 8;

static const uint32_t CADACLYSM_VIEW_CAMERA_ORBIT = 0;

static const uint32_t CADACLYSM_VIEW_CAMERA_FLY = 1;

static const uint32_t CADACLYSM_VIEW_CAMERA_ORTHO = 2;

static const uint32_t CADACLYSM_VIEW_CAMERA_FIXED = 3;

static const uint32_t CADACLYSM_VIEW_GRID_NONE = 0;

static const uint32_t CADACLYSM_VIEW_GRID_TOP = 1;

static const uint32_t CADACLYSM_VIEW_GRID_FRONT = 2;

static const uint32_t CADACLYSM_VIEW_GRID_RIGHT = 3;

static const uint32_t CADACLYSM_VIEW_EVENT_DOWN = 1;

static const uint32_t CADACLYSM_VIEW_EVENT_MOVE = 2;

static const uint32_t CADACLYSM_VIEW_EVENT_UP = 3;

static const uint32_t CADACLYSM_VIEW_EVENT_CANCEL = 4;

static const uint32_t CADACLYSM_VIEW_EVENT_WHEEL = 5;

static const uint32_t CADACLYSM_VIEW_EVENT_KEY = 6;

static const uint32_t CADACLYSM_VIEW_POINTER_MOUSE = 0;

static const uint32_t CADACLYSM_VIEW_POINTER_TOUCH = 1;

static const uint32_t CADACLYSM_VIEW_POINTER_PEN = 2;

static const uint32_t CADACLYSM_VIEW_BUTTON_LEFT = 0;

static const uint32_t CADACLYSM_VIEW_BUTTON_MIDDLE = 1;

static const uint32_t CADACLYSM_VIEW_BUTTON_RIGHT = 2;

static const uint32_t CADACLYSM_VIEW_INPUT_CLOSE = 1;

static const uint32_t CADACLYSM_VIEW_INPUT_PICKED = 2;

static const uint32_t CADACLYSM_VIEW_NAVIGATION_ORBIT = 0;

static const uint32_t CADACLYSM_VIEW_NAVIGATION_FLY = 1;

static const uint32_t CADACLYSM_VIEW_OPEN = 1;

static const uint32_t CADACLYSM_VIEW_CLOSED = 2;

static const uint32_t CADACLYSM_VIEW_LOD_DETAILED = 0;

static const uint32_t CADACLYSM_VIEW_LOD_SMOOTH = 1;

static const uint32_t CADACLYSM_VIEW_TOOL_FLAT = 0;

static const uint32_t CADACLYSM_VIEW_TOOL_BALL = 1;

static const uint32_t CADACLYSM_VIEW_TOOL_DRILL = 2;

static const uint32_t CADACLYSM_VIEW_TOOL_VBIT = 3;

static const uint32_t CADACLYSM_VIEW_TOOL_BULLNOSE = 4;

static const uint32_t CADACLYSM_VIEW_COLOUR_BY_HEIGHT = 0;

static const uint32_t CADACLYSM_VIEW_COLOUR_BY_TOOL = 1;

static const uint32_t CADACLYSM_VIEW_COLOUR_BY_DEVIATION = 2;

static const uint32_t CADACLYSM_VIEW_INPUT_EVENT_POINTER_DOWN = 1;

static const uint32_t CADACLYSM_VIEW_INPUT_EVENT_POINTER_MOVE = 2;

static const uint32_t CADACLYSM_VIEW_INPUT_EVENT_POINTER_UP = 3;

static const uint32_t CADACLYSM_VIEW_INPUT_EVENT_WHEEL = 4;

static const uint32_t CADACLYSM_VIEW_INPUT_EVENT_KEY_DOWN = 5;

static const uint32_t CADACLYSM_VIEW_INPUT_EVENT_KEY_UP = 6;

static const uint32_t CADACLYSM_VIEW_INPUT_EVENT_RESIZE = 7;

static const uint32_t CADACLYSM_VIEW_INPUT_EVENT_PICK = 8;

static const uint32_t CADACLYSM_VIEW_INPUT_EVENT_SNAP = 9;

static const uint32_t CADACLYSM_VIEW_INPUT_EVENT_CLOSE = 10;

static const uint32_t CADACLYSM_VIEW_INPUT_EVENT_TIMELINE = 11;

static const uint32_t CADACLYSM_VIEW_MOD_SHIFT = 1;

static const uint32_t CADACLYSM_VIEW_MOD_CTRL = 2;

static const uint32_t CADACLYSM_VIEW_MOD_ALT = 4;

static const uint32_t CADACLYSM_VIEW_MOD_META = 8;

static const uint32_t CADACLYSM_VIEW_ALL_NODES = 0xffffffff;

static const uint32_t CADACLYSM_VIEW_USER_LAYERS = 32;

static const uint32_t CADACLYSM_VIEW_API_D3D12 = 1;

static const uint32_t CADACLYSM_VIEW_API_VULKAN = 2;

static const uint32_t CADACLYSM_VIEW_API_METAL = 3;

static const uint32_t CADACLYSM_VIEW_API_D3D11 = 4;

static const uint32_t CADACLYSM_VIEW_DEVICE_WGPU = 1;

static const uint32_t CADACLYSM_VIEW_SHARED_HOST_SEMAPHORES = 1;

static const uint32_t CADACLYSM_VIEW_TEXTURE_VULKAN_IMAGE = 1;

static const uint32_t CADACLYSM_VIEW_TEXTURE_METAL_TEXTURE = 2;

static const uint32_t CADACLYSM_VIEW_TEXTURE_WIN32_HANDLE = 3;

static const uint32_t CADACLYSM_VIEW_TEXTURE_POSIX_FD = 4;

static const uint32_t CADACLYSM_VIEW_TEXTURE_IOSURFACE = 5;

static const uint32_t CADACLYSM_VIEW_TEXTURE_METAL_SHARED = 6;

static const uint32_t CADACLYSM_VIEW_TEXTURE_D3D12_RESOURCE = 7;

static const uint32_t CADACLYSM_VIEW_NATIVE_VERSION = 1;

static const uint32_t CADACLYSM_VIEW_NATIVE_VULKAN = 1;

static const uint32_t CADACLYSM_VIEW_NATIVE_D3D12 = 2;

static const uint32_t CADACLYSM_VIEW_NATIVE_METAL = 3;

static const uint32_t CADACLYSM_VIEW_NATIVE_STATE_COMMON = 0;

static const uint32_t CADACLYSM_VIEW_NATIVE_STATE_RENDER_TARGET = 1;

static const uint32_t CADACLYSM_VIEW_NATIVE_STATE_DEPTH_WRITE = 2;

static const uint32_t CADACLYSM_VIEW_FORMAT_RGBA8_UNORM = 28;

static const uint32_t CADACLYSM_VIEW_FORMAT_RGBA8_SRGB = 29;

static const uint32_t CADACLYSM_VIEW_FORMAT_BGRA8_UNORM = 87;

static const uint32_t CADACLYSM_VIEW_FORMAT_BGRA8_SRGB = 91;

static const uint32_t CADACLYSM_VIEW_FORMAT_RGBA16_FLOAT = 10;

static const uint32_t CADACLYSM_VIEW_FORMAT_RGB10A2_UNORM = 24;

static const uint32_t CADACLYSM_VIEW_FORMAT_D32_FLOAT = 40;

static const uint32_t CADACLYSM_VIEW_NO_PARENT = 0xffffffff;

static const uint32_t CADACLYSM_VIEW_CUBE_TOP = 1;

static const uint32_t CADACLYSM_VIEW_CUBE_BOTTOM = 2;

static const uint32_t CADACLYSM_VIEW_CUBE_FRONT = 3;

static const uint32_t CADACLYSM_VIEW_CUBE_BACK = 4;

static const uint32_t CADACLYSM_VIEW_CUBE_RIGHT = 5;

static const uint32_t CADACLYSM_VIEW_CUBE_LEFT = 6;

typedef struct CadaclysmView CadaclysmView;

typedef struct CadaclysmViewWindow {

  uint32_t size;

  uint32_t kind;

  void *window;

  uint64_t window_id;

  void *display;

  uint32_t width;
  uint32_t height;
} CadaclysmViewWindow;

typedef struct CadaclysmViewOptions {

  uint32_t size;

  uint32_t surfaces;

  uint32_t backend;

  uint32_t y_up;

  const char *title;

  uint32_t width;
  uint32_t height;

  uint32_t offscreen;
} CadaclysmViewOptions;

typedef struct CadaclysmViewCamera {

  uint32_t size;
  float eye[3];
  float target[3];
  float up[3];

  uint32_t orthographic;
} CadaclysmViewCamera;

typedef struct CadaclysmViewPick {

  uint32_t size;

  uint32_t item;

  uint32_t node;

  uint32_t face;

  uint32_t clicks;

  uint32_t has_point;

  float point[3];

  uint32_t overlay;

  int32_t viewport_label;

  uint32_t segment;

  float distance_px;

  uint32_t has_t;

  double t;
} CadaclysmViewPick;

typedef struct CadaclysmViewAnalysis {

  uint32_t size;

  uint32_t mode;

  uint32_t count;

  float angle;

  float width;

  float light[3];

  double range;
} CadaclysmViewAnalysis;

typedef struct CadaclysmViewOccludedStyle {

  uint32_t size;

  float dash;

  float gap;

  float dim;

  uint32_t has_colour;

  float colour[3];
} CadaclysmViewOccludedStyle;

typedef struct CadaclysmViewLod {

  uint32_t size;

  uint32_t min_triangles;

  uint32_t motion;
} CadaclysmViewLod;

typedef struct CadaclysmViewViewport {

  uint32_t size;

  uint32_t rect[4];

  float view[16];

  float projection[16];
  float eye[3];

  uint32_t grid;

  uint32_t layer_mask;
} CadaclysmViewViewport;

typedef struct CadaclysmViewEvent {

  uint32_t size;

  uint32_t kind;
  uint32_t pointer_id;

  uint32_t pointer;

  uint32_t button;

  uint32_t shift;

  float x;
  float y;

  float wheel_y;

  const char *key;

  uint32_t key_down;

  double time_ms;

  uint32_t alt;
} CadaclysmViewEvent;

typedef struct CadaclysmViewMesh {

  uint32_t size;

  const float *positions;
  uint32_t vertex_count;

  const float *normals;

  const uint32_t *indices;
  uint32_t index_count;

  const float *edges;
  uint32_t edge_count;

  const float *rgb;

  const float *colours;
} CadaclysmViewMesh;

typedef struct CadaclysmViewImage {

  uint32_t size;

  float corners[12];

  const uint8_t *rgba;
  uint32_t width;
  uint32_t height;

  float opacity;
  uint32_t flip_x;
  uint32_t flip_y;
} CadaclysmViewImage;

typedef struct CadaclysmViewProgram {

  uint32_t size;

  uint32_t tool_number;

  uint32_t tool_shape;

  double tool_diameter;

  double tool_flute_length;

  double tool_angle;

  double tool_corner_radius;

  const char *gcode;
} CadaclysmViewProgram;

typedef struct CadaclysmViewMachining {

  uint32_t size;

  uint32_t program_count;

  const struct CadaclysmViewProgram *programs;

  double stock_min[3];

  double stock_max[3];

  const float *part_positions;

  const uint32_t *part_indices;
  uint32_t part_vertex_count;
  uint32_t part_index_count;

  double cell;

  double tolerance;

  double skin;

  double rapid_rate;

  uint32_t skin_set;
} CadaclysmViewMachining;

typedef struct CadaclysmViewMachiningInfo {

  uint32_t size;

  uint32_t moves;

  uint32_t move;

  uint32_t nx;
  uint32_t ny;

  float cell;

  float min[2];

  double cycle_time;
} CadaclysmViewMachiningInfo;

typedef struct CadaclysmViewAnimationBinding {

  const char *target;

  uint32_t item;

  uint32_t node;
} CadaclysmViewAnimationBinding;

typedef struct CadaclysmViewText {

  uint32_t size;

  const char *text;

  uint32_t mode;

  float at[3];

  float right[3];

  float up[3];

  float height;

  float rgb[3];

  uint32_t align;

  float offset[2];

  float box_rgba[4];

  float box_padding;

  uint32_t on_top;

  uint32_t font;

  int32_t order;
} CadaclysmViewText;

typedef struct CadaclysmViewViewportCamera {

  uint32_t size;

  uint32_t kind;

  uint32_t rect[4];

  float view[16];

  float projection[16];

  float eye[3];

  float target[3];

  float distance;

  float yaw;

  float pitch;

  uint32_t orthographic;

  float speed;

  float radius;

  float height;

  float axis_view[3];

  float axis_right[3];

  float axis_up[3];
} CadaclysmViewViewportCamera;

typedef struct CadaclysmViewDevice {

  uint32_t size;

  uint32_t api;

  uint32_t flags;

  void *device;

  void *queue;

  void *instance;

  void *physical_device;

  uint32_t queue_family;

  uint32_t queue_index;

  uint32_t api_version;

  const char *const *instance_extensions;
  uint32_t instance_extension_count;

  const char *const *extensions;
  uint32_t extension_count;

  const void *enabled_features;

  uint32_t width;
  uint32_t height;
} CadaclysmViewDevice;

typedef struct CadaclysmViewShared {

  uint32_t size;

  uint32_t api;

  uint8_t adapter_luid[8];

  uint8_t device_uuid[16];

  uint8_t driver_uuid[16];

  uint64_t registry_id;

  uint32_t flags;

  uint32_t width;
  uint32_t height;
} CadaclysmViewShared;

typedef struct CadaclysmViewTexture {

  uint32_t size;

  uint32_t kind;

  void *texture;

  int32_t fd;

  uint64_t memory_size;

  uint32_t width;
  uint32_t height;

  uint32_t state;

  uint32_t slot;

  uint32_t slot_count;

  uint32_t drawn;

  uint64_t generation;

  void *ready_fence;

  void *release_fence;

  int32_t ready_fence_fd;

  int32_t release_fence_fd;

  uint64_t ready_value;

  uint64_t release_value;
} CadaclysmViewTexture;

typedef struct CadaclysmViewKmsInfo {

  uint32_t size;

  uint32_t path;

  uint64_t modifier;

  uint32_t connector;

  uint32_t width;
  uint32_t height;
  uint32_t refresh;

  uint32_t fourcc;

  char connector_name[32];

  char card[64];

  char adapter[128];
} CadaclysmViewKmsInfo;

typedef struct CadaclysmViewSnapSettings {

  uint32_t size;

  uint32_t kinds;

  float aperture_px;

  uint32_t marker;
} CadaclysmViewSnapSettings;

typedef struct CadaclysmViewSnap {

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

  char label[32];

  uint32_t locked;

  float locked_angle;

  uint32_t guide_count;

  uint32_t pad0;

  double guides[12];
} CadaclysmViewSnap;

typedef struct CadaclysmViewOverlay {

  uint32_t size;

  uint32_t anchor;

  const float *beziers;
  uint32_t curve_count;

  int32_t order;

  float offset[2];

  uint32_t has_fill;

  float fill_rgba[4];

  uint32_t has_stroke;
  float stroke_rgba[4];

  float stroke_width;
} CadaclysmViewOverlay;

typedef struct CadaclysmViewOverlayImage {

  uint32_t size;

  uint32_t anchor;

  const uint8_t *rgba;
  uint32_t width;
  uint32_t height;

  float offset[2];

  float extent[2];

  float opacity;

  int32_t order;
} CadaclysmViewOverlayImage;

typedef struct CadaclysmViewStats {

  uint32_t size;

  uint32_t pad0;

  uint64_t frames_drawn;

  float last_frame_ms;

  float last_gpu_ms;

  uint64_t triangles;

  uint32_t draw_calls;

  uint32_t pad1;
} CadaclysmViewStats;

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

typedef struct CadaclysmViewInputEvent {

  uint32_t size;

  uint32_t kind;

  double time_ms;

  float x;
  float y;

  float wheel_y;

  uint32_t button;

  uint32_t modifiers;

  uint32_t pointer;

  uint32_t pointer_id;

  uint32_t width;
  uint32_t height;

  uint32_t repeat;

  uint32_t dropped;

  uint32_t pad0;

  char key[32];

  struct CadaclysmViewEventPick pick;

  struct CadaclysmViewEventSnap snap;

  struct CadaclysmViewCamera camera;

  int32_t pick_viewport_label;

  uint32_t pick_segment;

  float pick_distance_px;

  char snap_label[32];

  uint32_t snap_locked;

  float snap_locked_angle;

  uint32_t snap_guide_count;

  uint32_t pad1;

  double snap_guides[12];

  uint32_t pick_has_t;

  uint32_t pad2;

  double pick_t;
} CadaclysmViewInputEvent;

typedef struct CadaclysmViewRectHit {
  uint32_t item;
  uint32_t kind;
  uint32_t index;
} CadaclysmViewRectHit;

typedef struct CadaclysmViewClipPlane {

  uint32_t size;

  uint32_t cap;

  double point[3];

  double normal[3];

  float cap_colour[3];

  uint32_t hatch;

  float hatch_colour[3];

  float hatch_angle;

  float hatch_spacing;

  float hatch_width;

  uint32_t outline;

  float outline_colour[3];

  float outline_width;

  uint32_t reserved;

  float cap_alpha;

  uint32_t reserved_1_40;
} CadaclysmViewClipPlane;

typedef struct CadaclysmViewDecal {

  uint32_t size;

  const uint8_t *image;
  uint32_t image_len;

  uint32_t projection;

  double centre[3];

  double right[3];

  double up[3];

  double width;
  double height;

  double depth;

  uint32_t mode;

  float repeat[2];

  const uint32_t *faces;
  uint32_t face_count;
} CadaclysmViewDecal;

typedef struct CadaclysmViewNativeLock {
  const void *ctx;
  void (*lock)(const void*);
  void (*unlock)(const void*);
} CadaclysmViewNativeLock;

typedef struct CadaclysmViewNativeDevice {

  uint32_t version;

  uint32_t backend;
  uint64_t handles[8];
  uint64_t features;
  struct CadaclysmViewNativeLock queue_lock;
} CadaclysmViewNativeDevice;

typedef struct CadaclysmViewNativeTexture {

  uint32_t version;

  uint32_t state;
  uint64_t handles[2];

  uint64_t offset;
  uint32_t width;
  uint32_t height;

  uint32_t layers;

  uint32_t format;
} CadaclysmViewNativeTexture;

typedef struct CadaclysmViewTargetShot {

  uint32_t size;

  uint32_t layer;

  struct CadaclysmViewNativeTexture colour;

  struct CadaclysmViewNativeTexture depth;

  uint32_t rect[4];

  float view[16];

  float projection[16];

  float eye[3];

  uint32_t layer_mask;

  uint32_t has_background;
  float background[3];
} CadaclysmViewTargetShot;

typedef struct CadaclysmViewParts {

  uint32_t size;
  uint32_t vertex_count;

  const float *positions;

  const float *normals;

  const float *colours;

  const uint32_t *indices;
  uint32_t index_count;

  uint32_t node_count;

  const uint32_t *triangle_nodes;

  const uint32_t *face_triangles;
  uint32_t face_count;

  uint32_t edge_point_count;

  const float *edge_points;

  const uint32_t *edge_polylines;

  const uint32_t *edge_nodes;
  uint32_t edge_polyline_count;
  uint32_t reserved;

  const float *node_colours;

  const uint32_t *node_parents;

  const double *node_transforms;
} CadaclysmViewParts;

typedef struct CadaclysmViewLodStatus {

  uint32_t size;

  uint32_t owed;

  uint64_t generation;

  uint32_t building;

  uint32_t adopted;

  uint64_t levelled_parts;
} CadaclysmViewLodStatus;

typedef struct CadaclysmViewFeMesh {

  uint32_t size;
  uint32_t node_count;

  const float *nodes;

  const uint32_t *elements;
  uint32_t element_count;

  uint32_t element_kind;

  const uint32_t *element_kinds;

  const float *values;

  const float *element_values;

  uint32_t ramp;

  uint32_t edges;

  float range[2];

  const float *displacements;

  float deform_scale;

  uint32_t bands;
} CadaclysmViewFeMesh;

typedef struct CadaclysmViewFePick {

  uint32_t size;

  uint32_t element;

  uint32_t node;

  float node_point[3];

  float distance;
} CadaclysmViewFePick;

typedef struct CadaclysmViewFeVectors {

  uint32_t size;
  uint32_t point_count;

  const float *points;

  const float *vectors;

  uint32_t ramp;

  uint32_t has_rgb;
  float rgb[3];

  float scale;

  float range[2];
} CadaclysmViewFeVectors;

typedef struct CadaclysmViewColourScale {

  uint32_t size;

  uint32_t ramp;

  float range[2];

  uint32_t anchor;

  uint32_t labels;

  float offset[2];

  float bar[2];

  float text_height;

  int32_t order;

  const char *title;

  uint32_t bands;
} CadaclysmViewColourScale;

typedef struct CadaclysmViewOrientation {

  uint32_t size;

  uint32_t anchor;

  float offset[2];

  float side;

  int32_t order;
} CadaclysmViewOrientation;

uint32_t cadaclysm_view_abi_version(void);

const char *cadaclysm_view_last_error(void);

const char *cadaclysm_view_name(void);

bool cadaclysm_view_parse_colour(const char *text, float *out);

struct CadaclysmView *cadaclysm_view_create(const struct CadaclysmViewWindow *window,
                                            const struct CadaclysmViewOptions *options);

void cadaclysm_view_destroy(struct CadaclysmView *view);

uint32_t cadaclysm_view_pump(struct CadaclysmView *view, uint32_t timeout_ms);

bool cadaclysm_view_run(struct CadaclysmView *view,
                        struct CadaclysmViewCamera *camera_out,
                        struct CadaclysmViewPick *pick_out);

bool cadaclysm_view_resize(struct CadaclysmView *view, uint32_t width, uint32_t height);

bool cadaclysm_view_needs_draw(const struct CadaclysmView *view);

bool cadaclysm_view_draw(struct CadaclysmView *view);

bool cadaclysm_view_size(struct CadaclysmView *view, uint32_t *width, uint32_t *height);

bool cadaclysm_view_image(struct CadaclysmView *view, uint8_t *rgba, size_t capacity);

uint32_t cadaclysm_view_show(struct CadaclysmView *view, const void *scene);

bool cadaclysm_view_remove(struct CadaclysmView *view, uint32_t item);

bool cadaclysm_view_clear(struct CadaclysmView *view);

uint32_t cadaclysm_view_item_count(const struct CadaclysmView *view);

uint32_t cadaclysm_view_items(const struct CadaclysmView *view, uint32_t *out, uint32_t capacity);

bool cadaclysm_view_set_grid_style(struct CadaclysmView *view,
                                   uint32_t axes,
                                   double step,
                                   double extent,
                                   uint32_t fit);

bool cadaclysm_view_set_surfaces(struct CadaclysmView *view, uint32_t surfaces);

uint32_t cadaclysm_view_surfaces(const struct CadaclysmView *view);

void cadaclysm_view_orbit(struct CadaclysmView *view, float dx, float dy);

void cadaclysm_view_pan(struct CadaclysmView *view, float dx, float dy);

void cadaclysm_view_zoom(struct CadaclysmView *view, float steps);

bool cadaclysm_view_frame(struct CadaclysmView *view, uint32_t item);

bool cadaclysm_view_standard(struct CadaclysmView *view, uint32_t which);

void cadaclysm_view_set_orthographic(struct CadaclysmView *view, bool on);

bool cadaclysm_view_set_layer(struct CadaclysmView *view, uint32_t layer, bool on);

bool cadaclysm_view_set_item_layer(struct CadaclysmView *view, uint32_t item, uint32_t layer);

bool cadaclysm_view_set_user_layer(struct CadaclysmView *view, uint32_t layer, bool on);

void cadaclysm_view_set_background(struct CadaclysmView *view, const float *rgb);

bool cadaclysm_view_set_lighting(struct CadaclysmView *view, uint32_t lighting);

uint32_t cadaclysm_view_lighting(const struct CadaclysmView *view);

bool cadaclysm_view_set_textures(struct CadaclysmView *view, bool on);

bool cadaclysm_view_textures(const struct CadaclysmView *view);

bool cadaclysm_view_set_analysis(struct CadaclysmView *view,
                                 const struct CadaclysmViewAnalysis *analysis);

bool cadaclysm_view_analysis(const struct CadaclysmView *view, struct CadaclysmViewAnalysis *out);

bool cadaclysm_view_set_occluded_style(struct CadaclysmView *view,
                                       const struct CadaclysmViewOccludedStyle *style);

bool cadaclysm_view_occluded_style(const struct CadaclysmView *view,
                                   struct CadaclysmViewOccludedStyle *out);

bool cadaclysm_view_set_line_colour(struct CadaclysmView *view,
                                    uint32_t layer,
                                    const float *rgb,
                                    uint32_t from_part);

bool cadaclysm_view_line_colour(const struct CadaclysmView *view,
                                uint32_t layer,
                                float *out_rgb,
                                uint32_t *out_from_part);

void cadaclysm_view_set_point_state_colours(struct CadaclysmView *view,
                                            const float *hover,
                                            const float *selected,
                                            const float *first);

bool cadaclysm_view_set_lod(struct CadaclysmView *view, const struct CadaclysmViewLod *lod);

uint32_t cadaclysm_view_wake_ms(const struct CadaclysmView *view);

bool cadaclysm_view_set_node_visible(struct CadaclysmView *view,
                                     uint32_t item,
                                     uint32_t node,
                                     bool visible);

bool cadaclysm_view_set_node_color(struct CadaclysmView *view,
                                   uint32_t item,
                                   uint32_t node,
                                   const float *rgba);

bool cadaclysm_view_set_node_highlight(struct CadaclysmView *view,
                                       uint32_t item,
                                       uint32_t node,
                                       const float *rgba);

bool cadaclysm_view_set_viewports(struct CadaclysmView *view,
                                  const struct CadaclysmViewViewport *viewports,
                                  uint32_t count);

void cadaclysm_view_request_pick(struct CadaclysmView *view,
                                 uint32_t x,
                                 uint32_t y);

void cadaclysm_view_request_pick_in(struct CadaclysmView *view,
                                    uint32_t viewport,
                                    uint32_t x,
                                    uint32_t y);

bool cadaclysm_view_pick_result(struct CadaclysmView *view,
                                struct CadaclysmViewPick *out);

bool cadaclysm_view_frame_node(struct CadaclysmView *view, uint32_t item, uint32_t node);

void cadaclysm_view_set_double_click_frames(struct CadaclysmView *view, bool on);

bool cadaclysm_view_focus(struct CadaclysmView *view, const float *point);

uint32_t cadaclysm_view_navigation(struct CadaclysmView *view);

void cadaclysm_view_look(struct CadaclysmView *view, float dx, float dy);

void cadaclysm_view_dolly(struct CadaclysmView *view, float ratio);

uint32_t cadaclysm_view_input(struct CadaclysmView *view, const struct CadaclysmViewEvent *event);

uint32_t cadaclysm_view_show_mesh(struct CadaclysmView *view, const struct CadaclysmViewMesh *mesh);

uint32_t cadaclysm_view_show_lines(struct CadaclysmView *view,
                                   const float *segments,
                                   uint32_t segment_count,
                                   const float *rgb);

uint32_t cadaclysm_view_show_points(struct CadaclysmView *view,
                                    const float *positions,
                                    uint32_t point_count,
                                    const float *rgb,
                                    float size_px);

uint32_t cadaclysm_view_show_curves(struct CadaclysmView *view,
                                    const float *beziers,
                                    uint32_t curve_count,
                                    const float *rgb);

uint32_t cadaclysm_view_show_nurbs(struct CadaclysmView *view,
                                   const uint32_t *degrees,
                                   const uint32_t *control_counts,
                                   uint32_t curve_count,
                                   const double *controls,
                                   const double *knots,
                                   const float *rgb);

uint32_t cadaclysm_view_show_profiles(struct CadaclysmView *view,
                                      const double *beziers,
                                      uint32_t bezier_count,
                                      const uint32_t *segments,
                                      const uint32_t *profile_bezier_counts,
                                      uint32_t profile_count,
                                      const float *rgb);

uint32_t cadaclysm_view_show_image(struct CadaclysmView *view,
                                   const struct CadaclysmViewImage *image);

bool cadaclysm_view_set_colour(struct CadaclysmView *view, uint32_t item, const float *rgb);

bool cadaclysm_view_set_xray(struct CadaclysmView *view, uint32_t item, bool on);

bool cadaclysm_view_set_occluded(struct CadaclysmView *view, uint32_t item, uint32_t mode);

bool cadaclysm_view_set_item_line_colour(struct CadaclysmView *view,
                                         uint32_t item,
                                         uint32_t layer,
                                         const float *rgb);

bool cadaclysm_view_set_finish(struct CadaclysmView *view, uint32_t item, uint32_t finish);

bool cadaclysm_view_set_face_colours(struct CadaclysmView *view,
                                     uint32_t item,
                                     const uint32_t *faces,
                                     const float *rgba,
                                     uint32_t count);

bool cadaclysm_view_set_placement(struct CadaclysmView *view, uint32_t item, const double *matrix);

bool cadaclysm_view_set_node_transforms(struct CadaclysmView *view,
                                        uint32_t item,
                                        const double *transforms,
                                        uint32_t count);

bool cadaclysm_view_set_item_visible(struct CadaclysmView *view, uint32_t item, bool visible);

bool cadaclysm_view_set_node_ghosts(struct CadaclysmView *view,
                                    uint32_t item,
                                    const uint32_t *nodes,
                                    uint32_t count);

bool cadaclysm_view_set_line_style(struct CadaclysmView *view,
                                   uint32_t item,
                                   float dash_pt,
                                   float gap_pt);

bool cadaclysm_view_set_point_style(struct CadaclysmView *view,
                                    uint32_t item,
                                    uint32_t shape,
                                    bool hollow);

bool cadaclysm_view_set_point_states(struct CadaclysmView *view,
                                     uint32_t item,
                                     const uint8_t *states,
                                     size_t count);

bool cadaclysm_view_set_on_top(struct CadaclysmView *view, uint32_t item, bool on);

bool cadaclysm_view_set_lines(struct CadaclysmView *view,
                              uint32_t item,
                              const float *segments,
                              size_t count);

bool cadaclysm_view_set_curves(struct CadaclysmView *view,
                               uint32_t item,
                               const float *beziers,
                               size_t count);

bool cadaclysm_view_set_points(struct CadaclysmView *view,
                               uint32_t item,
                               const float *positions,
                               size_t count);

bool cadaclysm_view_set_mesh_positions(struct CadaclysmView *view,
                                       uint32_t item,
                                       const float *positions,
                                       const float *normals,
                                       size_t count);

uint32_t cadaclysm_view_show_glyphs(struct CadaclysmView *view,
                                    const float *at,
                                    const float *dir,
                                    size_t count,
                                    uint32_t kind,
                                    float size_pt,
                                    const float *colour);

uint32_t cadaclysm_view_show_machining(struct CadaclysmView *view,
                                       const struct CadaclysmViewMachining *machining);

bool cadaclysm_view_machining_seek(struct CadaclysmView *view, uint32_t item, uint32_t to);

bool cadaclysm_view_machining_colour_by(struct CadaclysmView *view, uint32_t item, uint32_t mode);

bool cadaclysm_view_machining_overlays(struct CadaclysmView *view,
                                       uint32_t item,
                                       bool path,
                                       bool tool);

bool cadaclysm_view_machining_info(struct CadaclysmView *view,
                                   uint32_t item,
                                   struct CadaclysmViewMachiningInfo *out);

bool cadaclysm_view_machining_heights(struct CadaclysmView *view,
                                      uint32_t item,
                                      float *heights,
                                      size_t capacity);

bool cadaclysm_view_timeline_play(struct CadaclysmView *view, double speed);

bool cadaclysm_view_timeline_pause(struct CadaclysmView *view);

bool cadaclysm_view_timeline_seek(struct CadaclysmView *view, double seconds);

bool cadaclysm_view_timeline_set_loop(struct CadaclysmView *view, bool on);

double cadaclysm_view_timeline_time(const struct CadaclysmView *view);

double cadaclysm_view_timeline_duration(const struct CadaclysmView *view);

bool cadaclysm_view_timeline_playing(const struct CadaclysmView *view);

size_t cadaclysm_view_timeline_status(const struct CadaclysmView *view,
                                      char *text,
                                      size_t capacity);

uint32_t cadaclysm_view_play_animation(struct CadaclysmView *view,
                                       const CadaclysmBlacksmithAnimation *animation,
                                       const struct CadaclysmViewAnimationBinding *bindings,
                                       uint32_t count);

bool cadaclysm_view_timeline_remove(struct CadaclysmView *view, uint32_t track);

uint32_t cadaclysm_view_show_solid(struct CadaclysmView *view,
                                   const void *solid,
                                   double tolerance,
                                   const float *rgb);

uint32_t cadaclysm_view_show_solid_faces(struct CadaclysmView *view,
                                         const void *solid,
                                         double tolerance,
                                         const float *rgb,
                                         uint32_t material,
                                         float opacity,
                                         const uint32_t *faces,
                                         uint32_t face_count);

uint32_t cadaclysm_view_load_font(const uint8_t *bytes, size_t length);

uint32_t cadaclysm_view_show_text(struct CadaclysmView *view, const struct CadaclysmViewText *text);

bool cadaclysm_view_set_text(struct CadaclysmView *view, uint32_t item, const char *text);

bool cadaclysm_view_viewport_camera(const struct CadaclysmView *view,
                                    uint32_t viewport,
                                    struct CadaclysmViewViewportCamera *out);

bool cadaclysm_view_set_viewport_camera(struct CadaclysmView *view,
                                        uint32_t viewport,
                                        const struct CadaclysmViewViewportCamera *camera);

bool cadaclysm_view_set_viewport_rects(struct CadaclysmView *view,
                                       const uint32_t *rects,
                                       uint32_t count);

bool cadaclysm_view_set_viewport_label(struct CadaclysmView *view,
                                       uint32_t viewport,
                                       const char *text,
                                       const float *colour);

bool cadaclysm_view_set_viewport_border(struct CadaclysmView *view,
                                        uint32_t viewport,
                                        const float *colour);

bool cadaclysm_view_aim(struct CadaclysmView *view,
                        uint32_t viewport,
                        const float *direction,
                        const float *up);

bool cadaclysm_view_look_at(struct CadaclysmView *view,
                            uint32_t viewport,
                            const double *eye,
                            const double *target,
                            const float *up);

bool cadaclysm_view_looking_at(const struct CadaclysmView *view,
                               uint32_t viewport,
                               double *eye_out,
                               double *target_out,
                               float *up_out);

bool cadaclysm_view_project_in(const struct CadaclysmView *view,
                               uint32_t viewport,
                               const double *point,
                               double *out);

bool cadaclysm_view_set_pivot(struct CadaclysmView *view, uint32_t viewport, const float *point);

bool cadaclysm_view_set_tap(struct CadaclysmView *view, float px, double ms);

void cadaclysm_view_orbit_in(struct CadaclysmView *view, uint32_t viewport, float dx, float dy);

void cadaclysm_view_pan_in(struct CadaclysmView *view, uint32_t viewport, float dx, float dy);

void cadaclysm_view_zoom_in(struct CadaclysmView *view, uint32_t viewport, float steps);

void cadaclysm_view_look_in(struct CadaclysmView *view, uint32_t viewport, float dx, float dy);

void cadaclysm_view_dolly_in(struct CadaclysmView *view, uint32_t viewport, float ratio);

bool cadaclysm_view_frame_in(struct CadaclysmView *view, uint32_t viewport, uint32_t item);

bool cadaclysm_view_standard_in(struct CadaclysmView *view, uint32_t viewport, uint32_t which);

struct CadaclysmView *cadaclysm_view_create_on_device(const struct CadaclysmViewDevice *device,
                                                      const struct CadaclysmViewOptions *options);

struct CadaclysmView *cadaclysm_view_create_shared(const struct CadaclysmViewShared *shared,
                                                   const struct CadaclysmViewOptions *options);

bool cadaclysm_view_texture(struct CadaclysmView *view, struct CadaclysmViewTexture *out);

bool cadaclysm_view_release(struct CadaclysmView *view, uint64_t release_value);

bool cadaclysm_view_kms_info(const struct CadaclysmView *view, struct CadaclysmViewKmsInfo *out);

bool cadaclysm_view_kms_probe(const struct CadaclysmViewWindow *window,
                              struct CadaclysmViewKmsInfo *out);

bool cadaclysm_view_set_snap(struct CadaclysmView *view,
                             const struct CadaclysmViewSnapSettings *settings);

void cadaclysm_view_request_snap_in(struct CadaclysmView *view,
                                    uint32_t viewport,
                                    uint32_t x,
                                    uint32_t y);

bool cadaclysm_view_snap_result(struct CadaclysmView *view, struct CadaclysmViewSnap *out);

void cadaclysm_view_clear_snap(struct CadaclysmView *view);

bool cadaclysm_view_set_work_plane(struct CadaclysmView *view,
                                   const double *origin,
                                   const double *x_axis,
                                   const double *normal,
                                   double step);

bool cadaclysm_view_clear_work_plane(struct CadaclysmView *view);

bool cadaclysm_view_set_snap_points(struct CadaclysmView *view,
                                    uint32_t item,
                                    const float *xyz,
                                    size_t count,
                                    const char *label);

bool cadaclysm_view_set_snap_base(struct CadaclysmView *view,
                                  const float *xyz,
                                  float step);

uint32_t cadaclysm_view_show_overlay(struct CadaclysmView *view,
                                     const struct CadaclysmViewOverlay *shape);

uint32_t cadaclysm_view_show_overlay_image(struct CadaclysmView *view,
                                           const struct CadaclysmViewOverlayImage *image);

bool cadaclysm_view_move_overlay(struct CadaclysmView *view,
                                 uint32_t item,
                                 uint32_t anchor,
                                 float x,
                                 float y);

bool cadaclysm_view_stats(struct CadaclysmView *view, struct CadaclysmViewStats *out);

bool cadaclysm_view_next_event(struct CadaclysmView *view, struct CadaclysmViewInputEvent *out);

bool cadaclysm_view_close(struct CadaclysmView *view);

bool cadaclysm_view_set_pick_aperture(struct CadaclysmView *view, float aperture_pt);

size_t cadaclysm_view_pick_rect(struct CadaclysmView *view,
                                uint32_t viewport,
                                float x,
                                float y,
                                float w,
                                float h,
                                bool crossing,
                                struct CadaclysmViewRectHit *out,
                                size_t capacity);

bool cadaclysm_view_set_clip_plane(struct CadaclysmView *view,
                                   uint32_t slot,
                                   const struct CadaclysmViewClipPlane *plane);

bool cadaclysm_view_clip_plane(const struct CadaclysmView *view,
                               uint32_t slot,
                               struct CadaclysmViewClipPlane *out);

bool cadaclysm_view_set_clip_mode(struct CadaclysmView *view, uint32_t mode);

uint32_t cadaclysm_view_clip_mode(const struct CadaclysmView *view);

bool cadaclysm_view_set_viewport_clip_plane(struct CadaclysmView *view,
                                            uint32_t viewport,
                                            uint32_t slot,
                                            const struct CadaclysmViewClipPlane *plane);

bool cadaclysm_view_viewport_clip_plane(const struct CadaclysmView *view,
                                        uint32_t viewport,
                                        uint32_t slot,
                                        struct CadaclysmViewClipPlane *out);

bool cadaclysm_view_set_viewport_clip_mode(struct CadaclysmView *view,
                                           uint32_t viewport,
                                           uint32_t mode);

uint32_t cadaclysm_view_viewport_clip_mode(const struct CadaclysmView *view, uint32_t viewport);

uint32_t cadaclysm_view_show_pmi(struct CadaclysmView *view, uint32_t item, const float *rgb);

bool cadaclysm_view_hide_pmi(struct CadaclysmView *view, uint32_t item);

uint32_t cadaclysm_view_pmi_at(const struct CadaclysmView *view,
                               uint32_t picked,
                               uint32_t segment,
                               uint32_t *scene);

bool cadaclysm_view_set_pmi_highlight(struct CadaclysmView *view,
                                      uint32_t item,
                                      uint32_t pmi,
                                      const float *rgb);

bool cadaclysm_view_image_of(struct CadaclysmView *view,
                             const struct CadaclysmViewViewportCamera *camera,
                             uint32_t width,
                             uint32_t height,
                             uint32_t layer_mask,
                             const float *background,
                             uint8_t *rgba,
                             size_t capacity);

uint32_t cadaclysm_view_show_instances(struct CadaclysmView *view,
                                       uint32_t source,
                                       const double *placements,
                                       uint32_t count,
                                       const float *rgb);

bool cadaclysm_view_set_instances(struct CadaclysmView *view,
                                  uint32_t item,
                                  const double *placements,
                                  uint32_t count,
                                  const float *rgb);

int64_t cadaclysm_view_instance_count(const struct CadaclysmView *view, uint32_t item);

bool cadaclysm_view_set_look(struct CadaclysmView *view,
                             uint32_t item,
                             uint32_t material,
                             float opacity);

uint32_t cadaclysm_view_show_decal(struct CadaclysmView *view,
                                   uint32_t target,
                                   const struct CadaclysmViewDecal *decal);

bool cadaclysm_view_set_material(struct CadaclysmView *view,
                                 uint32_t item,
                                 const char *wgsl,
                                 const char *reflection,
                                 const char *values);

bool cadaclysm_view_set_material_value(struct CadaclysmView *view,
                                       uint32_t item,
                                       const char *name,
                                       const float *value,
                                       uint32_t count);

bool cadaclysm_view_set_material_texture(struct CadaclysmView *view,
                                         uint32_t item,
                                         const char *name,
                                         const uint8_t *bytes,
                                         size_t len);

bool cadaclysm_view_set_samples(struct CadaclysmView *view, uint32_t samples);

uint32_t cadaclysm_view_samples(const struct CadaclysmView *view);

bool cadaclysm_view_set_line_width(struct CadaclysmView *view, uint32_t item, float width);

struct CadaclysmView *cadaclysm_view_create_on_native(const struct CadaclysmViewNativeDevice *device,
                                                      uint32_t width,
                                                      uint32_t height,
                                                      const struct CadaclysmViewOptions *options);

bool cadaclysm_view_draw_into_native(struct CadaclysmView *view,
                                     const struct CadaclysmViewTargetShot *shots,
                                     uint32_t count);

bool cadaclysm_view_set_multiview(struct CadaclysmView *view, bool on);

uint64_t cadaclysm_view_stereo_frames(const struct CadaclysmView *view);

uint32_t cadaclysm_view_show_parts(struct CadaclysmView *view,
                                   const struct CadaclysmViewParts *parts);

bool cadaclysm_view_set_node_highlights(struct CadaclysmView *view,
                                        uint32_t item,
                                        const uint32_t *nodes,
                                        uint32_t count,
                                        const float *rgba);

bool cadaclysm_view_set_hidden_nodes(struct CadaclysmView *view,
                                     uint32_t item,
                                     const uint32_t *nodes,
                                     uint32_t count);

bool cadaclysm_view_set_hidden_faces(struct CadaclysmView *view,
                                     uint32_t item,
                                     const uint32_t *faces,
                                     uint32_t count);

bool cadaclysm_view_lod_status(const struct CadaclysmView *view,
                               struct CadaclysmViewLodStatus *out);

uint32_t cadaclysm_view_show_fe_mesh(struct CadaclysmView *view,
                                     const struct CadaclysmViewFeMesh *mesh,
                                     float *range_out);

bool cadaclysm_view_fe_pick(const struct CadaclysmView *view,
                            uint32_t item,
                            const float *point,
                            struct CadaclysmViewFePick *out);

uint32_t cadaclysm_view_show_fe_vectors(struct CadaclysmView *view,
                                        const struct CadaclysmViewFeVectors *vectors,
                                        float *range_out);

bool cadaclysm_view_ramp_colour(uint32_t ramp, float min, float max, float value, float *rgb);

uint32_t cadaclysm_view_show_colour_scale(struct CadaclysmView *view,
                                          const struct CadaclysmViewColourScale *scale);

uint32_t cadaclysm_view_show_view_cube(struct CadaclysmView *view,
                                       const struct CadaclysmViewOrientation *spec);

uint32_t cadaclysm_view_show_trihedron(struct CadaclysmView *view,
                                       const struct CadaclysmViewOrientation *spec);

bool cadaclysm_view_aim_cube_face(struct CadaclysmView *view, uint32_t face);
]]
